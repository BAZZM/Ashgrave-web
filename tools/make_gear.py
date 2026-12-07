#!/usr/bin/env python3
"""Write Ashgrave's own gear for the rigged characters (docs/CHAR_PROOF.md): no modelling tool, every shape is built here.

    python3 -I tools/make_gear.py [--out assets_src/rig] [--list]

Writes into assets_src/rig/ (git-ignored; tools/import_assets.py turns it into res://assets/rig/):

  ashgrave.glb   one rigid mesh per piece, each at the origin in the frame of the bone it hangs from (RigVisual places
                 it: rig_looks.gd CINDER_GEAR). UV points into the Ashgrave swatch sheet's slot of the shared atlas;
                 UV2 is a box projection in mesh units (one tile per unit) for the detail grain.
  _work/ashgrave_swatches.png   the 128 px swatch sheet (8 x 4 swatches, vertical gradients as KayKit's sheets have). Its alpha
                 holds each swatch's material class. tools/pack_characters.py puts it in slot (1, 0) of atlas.png.

Frames (KayKit's rig, rest pose): +Y up, +Z the way the figure faces, +X its left. Head pieces are in the `head` bone's
frame (origin at the neck, the KayKit head fills y 0 to 1.07, x and z about +-0.54), chest pieces in `chest` (origin 0.97
above the ground, shoulders at y 0.14, the neck at 0.27), hip pieces in `hips` (0.41 above the ground). Weapons use
KayKit's sword frame (blade along +Y, guard along X, the grip below the origin); shields KayKit's shield frame (face +Z,
up +Y).

--list prints every piece with its triangle count and bounds. Deterministic: two runs give identical files. Needs numpy
and Pillow.
"""
import argparse
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pack_characters import Out, CLASS_CODES  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SLOT = (1, 0)  # the Ashgrave sheet's slot in the 2 x 2 atlas (pack_characters.py TEXTURES)

# name: (top colour, bottom colour, class). Colours are sRGB hex from docs/ART_BIBLE.md section 2.1 where it names one.
# Emissive swatches are greys: the shader multiplies the character's fire colour by them (1.0 an eye-line or a coal, less a seam).
SWATCHES = [
    ("iron", "#A6A3AB", "#5E5C62", "plate"),
    ("iron_edge", "#C8C5CD", "#8E8B93", "plate"),
    ("iron_black", "#6E6A6E", "#3A3638", "plate"),
    ("void", "#0C0B0C", "#070607", "keep"),
    ("fire", "#FFFFFF", "#FFFFFF", "emissive"),
    ("seam", "#8C8C8C", "#8C8C8C", "emissive"),
    ("fur", "#3C342E", "#1E1A17", "keep"),
    ("fur_tip", "#5E544A", "#342D27", "keep"),
    ("cloak", "#9E9E9E", "#6E6E6E", "cloth"),
    ("char", "#1A1412", "#0B0908", "keep"),
    ("strap", "#2E2620", "#1A1512", "keep"),
    ("wood", "#3A3028", "#221C17", "keep"),
    ("mail", "#5A5A60", "#33333A", "mail"),
    ("rust", "#7A6A5E", "#3E322A", "plate"),
    ("bone", "#CFC6B4", "#8A8272", "bone"),
    ("glow", "#484848", "#484848", "emissive"),
    # The roll-out. The KayKit bodies without a sheet of their own in the atlas (Rogue, Barbarian, Mage) are moved onto
    # these (tools/pack_characters.py REMAP): skin is a grey the shader multiplies by the figure's skin tone.
    ("skin", "#B4B4B4", "#8C8C8C", "skin"),
    ("hair", "#3A332C", "#1E1A17", "keep"),
    ("leather", "#A8785C", "#6E4A38", "leather"),
    ("linen", "#6A645A", "#3E3A34", "keep"),
    ("stone", "#77726A", "#3C3936", "keep"),
    ("tarnish", "#8E8168", "#463F30", "plate"),
    ("cloth_dk", "#5C5C5C", "#3C3C3C", "cloth"),
]
SW = {s[0]: i for i, s in enumerate(SWATCHES)}


def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32)


# ---------------------------------------------------------------- the mesh kit

class Part:
    """Triangles in one swatch. `v` positions (n, 3), `f` faces (m, 3), flat or smooth shaded."""

    def __init__(self, v, f, swatch, smooth=False):
        self.v = np.asarray(v, np.float32).reshape(-1, 3)
        self.f = np.asarray(f, np.int64).reshape(-1, 3)
        self.swatch = swatch
        self.smooth = smooth

    def moved(self, dx=0.0, dy=0.0, dz=0.0):
        return Part(self.v + np.array([dx, dy, dz], np.float32), self.f, self.swatch, self.smooth)

    def scaled(self, sx=1.0, sy=1.0, sz=1.0):
        f = self.f if sx * sy * sz > 0 else self.f[:, ::-1]
        return Part(self.v * np.array([sx, sy, sz], np.float32), f, self.swatch, self.smooth)

    def turned(self, axis, deg):
        a = math.radians(deg)
        c, s = math.cos(a), math.sin(a)
        m = {"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis]
        return Part(self.v @ np.array(m, np.float32).T, self.f, self.swatch, self.smooth)

    def swatched(self, swatch):
        return Part(self.v, self.f, swatch, self.smooth)


def grid(points, swatch, smooth=True, wrap=False):
    """A sheet through points[row][col]; `wrap` joins the last column to the first."""
    p = np.asarray(points, np.float32)
    rows, cols = p.shape[0], p.shape[1]
    f = []
    for r in range(rows - 1):
        for c in range(cols if wrap else cols - 1):
            a, b = r * cols + c, r * cols + (c + 1) % cols
            f += [[a, b, a + cols], [b, b + cols, a + cols]]
    return Part(p.reshape(-1, 3), f, swatch, smooth)


def lathe(profile, seg, swatch, sx=1.0, sz=1.0, smooth=True, shape=None, arc=None):
    """Revolve profile [(radius, y), ...] (bottom to top) about Y. `shape(angle, row, r, y) -> (r, y)` bends it per angle
    (angle 0 is +Z, the front; pi the back). `arc` (from, to) in radians makes an open strip instead of a full turn."""
    a0, a1 = arc if arc else (0.0, 2 * math.pi)
    n = seg + 1 if arc else seg
    rows = []
    for i, (r, y) in enumerate(profile):
        row = []
        for k in range(n):
            a = a0 + (a1 - a0) * k / seg
            rr, yy = shape(a, i, r, y) if shape else (r, y)
            row.append([math.sin(a) * rr * sx, yy, math.cos(a) * rr * sz])
        rows.append(row)
    return grid(rows, swatch, smooth, wrap=arc is None)


def box(lo, hi, swatch):
    x0, y0, z0 = lo
    x1, y1, z1 = hi
    v = [[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0], [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]]
    f = [[0, 2, 1], [0, 3, 2], [4, 5, 6], [4, 6, 7], [0, 1, 5], [0, 5, 4], [3, 7, 6], [3, 6, 2], [0, 4, 7], [0, 7, 3], [1, 2, 6], [1, 6, 5]]
    return Part(v, f, swatch)


def prism(poly, z0, z1, swatch):
    """Extrude a polygon given in XY (star-shaped about its centroid) from z0 to z1."""
    p = np.asarray(poly, np.float32)
    n = len(p)
    c = p.mean(0)
    v = [[c[0], c[1], z0]] + [[x, y, z0] for x, y in p] + [[c[0], c[1], z1]] + [[x, y, z1] for x, y in p]
    f = []
    for i in range(n):
        j = (i + 1) % n
        f += [[0, 1 + j, 1 + i], [n + 1, n + 2 + i, n + 2 + j], [1 + i, 1 + j, n + 2 + j], [1 + i, n + 2 + j, n + 2 + i]]
    return Part(v, f, swatch)


def spike(base, tip, radius, swatch, n=5):
    base, tip = np.asarray(base, np.float32), np.asarray(tip, np.float32)
    d = tip - base
    d /= np.linalg.norm(d)
    u = np.cross(d, [0, 0, 1] if abs(d[2]) < 0.9 else [1, 0, 0])
    u /= np.linalg.norm(u)
    w = np.cross(d, u)
    v = [base + (u * math.cos(2 * math.pi * k / n) + w * math.sin(2 * math.pi * k / n)) * radius for k in range(n)] + [tip]
    return Part(v, [[k, (k + 1) % n, n] for k in range(n)], swatch)


def blade(y0, y1, tip, half_w, half_t, swatch, half_w_top=None):
    """A double-edged blade along +Y with a diamond section: from y0, straight (or flaring to half_w_top) to y1, then the point at `tip`."""
    wt = half_w if half_w_top is None else half_w_top
    v = [[-half_w, y0, 0], [0, y0, half_t], [half_w, y0, 0], [0, y0, -half_t],
         [-wt, y1, 0], [0, y1, half_t], [wt, y1, 0], [0, y1, -half_t], [0, tip, 0]]
    f = []
    for k in range(4):
        j = (k + 1) % 4
        f += [[k, j, 4 + j], [k, 4 + j, 4 + k], [4 + k, 4 + j, 8]]
    f += [[0, 2, 1], [0, 3, 2]]
    return Part(v, f, swatch)


def ball(c, r, swatch, seg=8, rings=4, sy=1.0):
    prof = [(math.sin(math.pi * i / rings) * r, -math.cos(math.pi * i / rings) * r * sy) for i in range(rings + 1)]
    return lathe(prof, seg, swatch).moved(*c)


def rod(a, b, r, swatch, n=5):
    """A thin bar from a to b."""
    a, b = np.asarray(a, np.float32), np.asarray(b, np.float32)
    d = b - a
    d /= np.linalg.norm(d)
    u = np.cross(d, [0, 0, 1] if abs(d[2]) < 0.9 else [1, 0, 0])
    u /= np.linalg.norm(u)
    w = np.cross(d, u)
    ring = [(u * math.cos(2 * math.pi * k / n) + w * math.sin(2 * math.pi * k / n)) * r for k in range(n)]
    v = [a + q for q in ring] + [b + q for q in ring]
    f = []
    for k in range(n):
        j = (k + 1) % n
        f += [[k, j, n + j], [k, n + j, n + k]]
    return Part(v, f, swatch, smooth=True)


def both(part):
    """The part and its mirror across X."""
    return [part, part.scaled(sx=-1.0)]


# ---------------------------------------------------------------- pieces

def _slit(radius_at, y, half_h, half_arc, seg=8, out=0.012, sw="fire", sx=1.0, sz=1.0):
    """A dark band holding one line of light, wrapped round the front of a helm. radius_at(y) is the helm's radius there."""
    a = half_arc
    band = lathe([(radius_at(y - half_h * 2.6) + out * 0.5, y - half_h * 2.6), (radius_at(y + half_h * 2.6) + out * 0.5, y + half_h * 2.6)],
                 seg, "void", sx, sz, arc=(-a * 1.12, a * 1.12))
    line = lathe([(radius_at(y - half_h) + out, y - half_h), (radius_at(y + half_h) + out, y + half_h)], seg, sw, sx, sz, arc=(-a, a))
    return [band, line]


def _interp(profile):
    def at(y):
        for (r0, y0), (r1, y1) in zip(profile, profile[1:]):
            if y0 <= y <= y1:
                return r0 + (r1 - r0) * (y - y0) / max(y1 - y0, 1e-6)
        return profile[-1][0]
    return at


def sallet():
    """The Plain Sallet: a round skull, a tail swept out over the neck, one eye-line. Closed, so the KayKit head is not drawn."""
    prof = [(0.46, -0.10), (0.52, 0.02), (0.60, 0.20), (0.615, 0.52), (0.585, 0.80), (0.47, 1.02), (0.26, 1.15), (0.0, 1.19)]

    def tail(a, i, r, y):
        back = max(0.0, -math.cos(a)) ** 2
        front = max(0.0, math.cos(a)) ** 6
        if i <= 2:  # the lower rim: out and down at the back
            return r * (1.0 + 0.30 * back * (1.0 if i < 2 else 0.5)), y - 0.10 * back * (1.0 if i < 2 else 0.3)
        if i in (3, 4):  # the visor comes to a blunt point at the front
            return r * (1.0 + 0.10 * front), y
        return r, y
    shell = lathe(prof, 14, "iron", sz=1.04, shape=tail)
    rim = lathe([(0.615, 0.17), (0.655, 0.21), (0.62, 0.25)], 14, "iron_edge", sz=1.04, shape=lambda a, i, r, y: (r * (1.0 + 0.10 * max(0.0, -math.cos(a)) ** 2), y))
    comb = prism([(0.55, 0.0), (0.42, 0.42), (0.0, 0.66), (-0.40, 0.50), (-0.62, 0.10), (-0.70, -0.25), (-0.40, 0.20), (0.0, 0.40), (0.30, 0.25)], -0.03, 0.03, "iron_edge").turned("y", -90).moved(dy=0.58)
    return [shell, rim, comb] + _slit(lambda y: _interp(prof)(y) * 1.07, 0.50, 0.026, 0.80, sz=1.04)


def great_helm():
    """The Watcher's Helm: a flat-topped great helm with a tall fin from brow to nape, and a T of light (eye-line and breath seam)."""
    prof = [(0.50, -0.12), (0.57, 0.0), (0.62, 0.30), (0.63, 0.62), (0.60, 0.98), (0.52, 1.14), (0.0, 1.19)]
    shell = lathe(prof, 12, "iron_black", sz=1.03, smooth=False)
    brow = lathe([(0.635, 0.60), (0.685, 0.66), (0.64, 0.72)], 12, "iron_edge", sz=1.03)
    fin = prism([(0.66, 0.66), (0.62, 1.22), (0.34, 1.50), (-0.20, 1.58), (-0.60, 1.40), (-0.78, 0.95), (-0.70, 0.40), (-0.55, 0.62), (0.0, 1.10), (0.45, 0.90)],
                -0.03, 0.03, "iron").turned("y", -90)
    at = _interp(prof)
    seam = box((-0.022, -0.02, 0.0), (0.022, 0.40, 0.012), "seam").moved(dz=at(0.2) * 1.03 + 0.004)
    return [shell, brow, fin, seam] + _slit(at, 0.52, 0.03, 1.15, sz=1.03)


def kettle_hat():
    """The Field Thrall's hat: a dented iron bowl with a wide drooping brim. The skull shows under it."""
    def dent(a, i, r, y):
        k = 1.0 + 0.10 * math.sin(a * 2.0 + 0.7) + 0.06 * math.sin(a * 5.0)
        if i <= 1:
            return r * k, y - 0.08 * math.sin(a + 2.2) - (0.05 if i == 0 else 0.0)
        return r, y
    bowl = lathe([(0.93, 0.50), (0.56, 0.62), (0.50, 0.80), (0.38, 0.98), (0.16, 1.08), (0.0, 1.10)], 12, "rust", shape=dent, smooth=False)
    under = lathe([(0.47, 0.60), (0.92, 0.49)], 12, "iron_black", shape=dent)
    # Worn pushed back off the brow, so the eyes show under the brim.
    return [q.moved(dy=0.12).turned("x", -14).moved(dz=-0.02) for q in (bowl, under)]


def _mantle_parts(rx, rz, y_top, y_low, tufts, seg=18):
    """Three shaggy tiers of fur, each hem cut into tufts and each tier turned half a tuft from the one below."""
    def tier(r_low, r_top, y0, y1, sw, phase, cut):
        def fur(a, i, r, y):
            k = (int(round(a / (2 * math.pi) * seg)) + phase) % 2
            j = math.sin(a * 7.0 + phase * 1.3) * 0.25 + 0.75
            if i == 0:
                return r * (1.0 + 0.06 * k), y - cut * k * j
            return r, y
        return lathe([(r_low, y0), ((r_low + r_top) * 0.52, (y0 + y1) * 0.5), (r_top, y1)], seg, sw, sx=rx, sz=rz, shape=fur, smooth=False)
    h = y_top - y_low
    return [tier(1.0, 0.86, y_low, y_low + h * 0.50, "fur", 0, tufts),
            tier(0.90, 0.66, y_low + h * 0.34, y_low + h * 0.80, "fur_tip", 1, tufts * 0.8),
            tier(0.72, 0.60, y_low + h * 0.68, y_top + 0.10, "fur", 0, tufts * 0.6)]


def mantle():
    """The heir's fur mantle: a wide ragged collar over both shoulders."""
    return _mantle_parts(0.66, 0.50, 0.34, 0.02, 0.13)


def warden_mantle():
    """Warden's Plate over the mantle: layered iron pauldrons with three spikes each, an ember seam under each plate, a gorget."""
    parts = _mantle_parts(0.62, 0.50, 0.34, 0.04, 0.11)
    for sgn in (1.0, -1.0):
        c = (0.60 * sgn, 0.26, 0.0)
        dome = lathe([(1.0, -0.02), (0.96, 0.06), (0.74, 0.17), (0.40, 0.24), (0.0, 0.26)], 10, "iron_black", sx=0.36, sz=0.42, smooth=False).moved(*c)
        lame = lathe([(1.0, -0.12), (0.98, -0.02)], 10, "iron", sx=0.40, sz=0.46).moved(*c)
        seam = lathe([(1.0, -0.035), (1.0, -0.005)], 10, "seam", sx=0.375, sz=0.435).moved(*c)
        parts += [dome, lame, seam]
        for k, (dx, dz) in enumerate([(0.10, 0.0), (0.02, 0.24), (0.02, -0.24)]):
            b = np.array([c[0] + dx * sgn, c[1] + 0.17, dz])
            parts.append(spike(b, b + np.array([0.20 * sgn + dx * sgn, 0.36 if k == 0 else 0.26, dz * 0.9]), 0.075, "iron_edge"))
    gorget = lathe([(0.50, 0.22), (0.56, 0.30), (0.50, 0.44)], 10, "iron_black", sx=1.0, sz=0.9, arc=(-1.2, 1.2), smooth=False)
    parts.append(gorget)
    return parts


def cloak():
    """The heir's cloak: from the shoulders to the calf, flaring, with a burnt, uneven hem. The shader sways it by height."""
    cols = 11
    hem = [-0.90, -0.80, -0.97, -0.70, -0.92, -1.02, -0.76, -0.95, -0.84, -1.00, -0.74]
    rows = []
    for r, t in enumerate([0.0, 0.2, 0.45, 0.7, 0.88, 1.0]):
        row = []
        for c in range(cols):
            u = c / (cols - 1) * 2.0 - 1.0
            half = 0.40 + 0.26 * t
            y = 0.30 + (hem[c] - 0.30) * t if t > 0.87 else 0.30 + (-0.86 - 0.30) * t
            z = -0.40 - 0.26 * t + 0.20 * u * u * (1.0 - 0.3 * t) + 0.03 * math.sin(c * 2.1) * t
            row.append([u * half, y, z])
        rows.append(row)
    p = np.asarray(rows, np.float32)
    body = grid(p[:5], "cloak")
    burnt = grid(p[4:], "char")
    return [body, burnt]


def coal_cage():
    """The coal the heir carries: a live coal in an iron cage hung at the left hip."""
    c = (0.0, -0.10, 0.0)
    parts = [ball(c, 0.085, "fire", 6, 4)]
    parts.append(lathe([(0.0, -0.17), (0.12, -0.15), (0.13, -0.11), (0.0, -0.11)], 6, "iron_black", smooth=False).moved(*c))
    parts.append(lathe([(0.0, 0.11), (0.13, 0.11), (0.11, 0.15), (0.03, 0.20), (0.0, 0.20)], 6, "iron_black", smooth=False).moved(*c))
    for k in range(6):
        a = 2 * math.pi * k / 6
        x, z = math.sin(a) * 0.125, math.cos(a) * 0.125
        parts.append(rod((x, -0.13 + c[1], z), (x, 0.13 + c[1], z), 0.016, "iron", 4))
    parts.append(rod((0.0, 0.08, 0.0), (0.0, 0.22, 0.0), 0.02, "iron", 4))
    return parts


def _shield(outline_half, y_rows, curve, face, rim_sw, depth=0.05, cols=6):
    """A curved shield: half-width per row from outline_half(y); the face, a raised rim round the edge and a flat back."""
    rows_f, rows_b = [], []
    for y in y_rows:
        w = outline_half(y)
        rf, rb = [], []
        for c in range(cols + 1):
            u = c / cols * 2.0 - 1.0
            x = u * w
            z = -curve * x * x
            rf.append([x, y, z + depth])
            rb.append([x, y, z - 0.02])
        rows_f.append(rf)
        rows_b.append(rb)
    front = grid(rows_f, face)
    back = grid([r[::-1] for r in rows_b], "strap")
    # The rim: a band along the outline, standing a little proud of the face.
    edge = [r[0] for r in rows_f] + rows_f[-1][1:-1] + [r[-1] for r in rows_f[::-1]] + rows_f[0][-2:0:-1]
    e = np.asarray(edge, np.float32)
    cen = e.mean(0)
    inner = cen + (e - cen) * np.array([0.86, 0.90, 1.0], np.float32)
    ring = []
    for k in range(len(e)):
        ring.append([list(e[k] + [0, 0, -0.07]), list(e[k] + [0, 0, 0.035]), list(inner[k] + [0, 0, 0.04]), list(inner[k] + [0, 0, 0.0])])
    rim = grid(np.asarray(ring, np.float32).transpose(1, 0, 2), rim_sw, smooth=False, wrap=True)
    return [front, back, rim]


def heater():
    """The Heater Shield: flat top, sides drawn in to a point. Boards under leather, an iron rim and boss."""
    def half(y):
        return 0.43 if y > 0.05 else 0.43 * max(0.0, 1.0 - ((0.05 - y) / 0.66) ** 1.7) + 0.01
    parts = _shield(half, [0.50, 0.30, 0.05, -0.20, -0.42, -0.61], 0.55, "wood", "iron")
    parts.append(box((-0.40, 0.14, 0.035), (0.40, 0.22, 0.06), "iron"))
    parts.append(lathe([(0.15, 0.0), (0.13, 0.05), (0.07, 0.09), (0.0, 0.10)], 8, "iron_edge", smooth=False).turned("x", 90).moved(dy=0.10, dz=0.05))
    return parts


def tower_shield():
    """The Warden's Tower Shield: tall, deeply curved, a peaked top, an ember seam down the middle, iron bands."""
    def half(y):
        if y > 0.62:
            return 0.46 * max(0.08, 1.0 - (y - 0.62) / 0.24)
        if y < -0.70:
            return 0.46 * max(0.3, 1.0 - (-0.70 - y) / 0.22)
        return 0.46
    ys = [0.84, 0.74, 0.62, 0.30, -0.05, -0.40, -0.70, -0.84]
    parts = _shield(half, ys, 1.0, "iron_black", "iron_edge", depth=0.06)
    parts.append(box((-0.028, -0.72, 0.062), (0.028, 0.66, 0.085), "seam"))
    for y in (0.40, -0.45):
        row = [[u * 0.455, y + h, -1.0 * (u * 0.455) ** 2 + 0.075] for h in (-0.045, 0.045) for u in np.linspace(-1, 1, 7)]
        parts.append(grid(np.asarray(row, np.float32).reshape(2, 7, 3), "iron"))
    return parts


def _hilt(guard_poly, grip_len, pommel):
    parts = [prism(guard_poly, -0.045, 0.045, "iron_edge"), rod((0, -grip_len, 0), (0, 0.0, 0), 0.04, "strap", 6)]
    parts += pommel
    return parts


def longsword():
    """The Iron Longsword: a plain straight blade, a bar guard, a wheel pommel."""
    parts = [blade(0.05, 1.20, 1.44, 0.085, 0.028, "iron", 0.065)]
    parts += _hilt([(-0.27, 0.0), (0.27, 0.0), (0.27, 0.07), (-0.27, 0.07)], 0.30, [ball((0, -0.33, 0), 0.07, "iron_edge", 6, 3, 0.8)])
    return parts


def wardens_brand(level):
    """The Warden's Brand: a heavy blade that widens toward a clipped point, a crescent guard and an ember seam in the fuller.
    Level 1 adds two forward prongs to the guard; level 2 a ring pommel, two barbs under the point and a full-length seam."""
    parts = [blade(0.06, 1.22, 1.52, 0.10, 0.03, "iron_black", 0.155)]
    parts.append(prism([(-0.105, 0.06), (0.105, 0.06), (0.16, 1.22), (0.0, 1.52), (-0.16, 1.22)], -0.006, 0.006, "iron_edge"))
    crescent = [(-0.34, 0.16), (-0.30, 0.02), (-0.14, -0.03), (0.14, -0.03), (0.30, 0.02), (0.34, 0.16), (0.24, 0.07), (0.0, 0.09), (-0.24, 0.07)]
    pommel = [ball((0, -0.34, 0), 0.065, "iron_edge", 6, 3)]
    seam_top = 0.62
    if level >= 1:
        for sgn in (1.0, -1.0):
            parts.append(prism([(0.20 * sgn, 0.06), (0.30 * sgn, 0.06), (0.33 * sgn, 0.42), (0.25 * sgn, 0.56), (0.24 * sgn, 0.34)][::int(sgn)], -0.03, 0.03, "iron_edge"))
        seam_top = 0.84
    if level >= 2:
        pommel = [lathe([(0.055, -0.035), (0.11, -0.035), (0.11, 0.035), (0.055, 0.035), (0.055, -0.035)], 8, "iron_edge", smooth=False).turned("x", 90).moved(dy=-0.40),
                  spike((0, -0.48, 0), (0, -0.66, 0), 0.04, "iron_edge", 4)]
        for sgn in (1.0, -1.0):
            parts.append(prism([(0.13 * sgn, 0.98), (0.30 * sgn, 0.92), (0.15 * sgn, 1.16)][::int(sgn)], -0.02, 0.02, "iron_edge"))
        seam_top = 1.18
    parts += _hilt(crescent, 0.30, pommel)
    for z in (0.031, -0.031):
        parts.append(box((-0.022, 0.12, min(z, z * 1.5)), (0.022, seam_top, max(z, z * 1.5)), "seam" if level < 2 else "fire"))
    return parts


def billhook():
    """The Field Thrall's bill: a field tool on a long haft, a hooked blade and a back spur."""
    parts = [rod((0, -0.36, 0), (0, 1.02, 0), 0.034, "wood", 5)]
    hook = [(-0.05, 0.86), (0.07, 0.84), (0.20, 0.98), (0.26, 1.20), (0.20, 1.40), (0.06, 1.50), (0.33, 1.44), (0.44, 1.22), (0.38, 0.94), (0.22, 0.74), (0.0, 0.70), (-0.05, 0.74)]
    parts.append(prism(hook[::-1], -0.02, 0.02, "rust"))
    parts.append(prism([(-0.05, 0.98), (-0.30, 1.04), (-0.05, 1.12)][::-1], -0.02, 0.02, "rust"))
    parts.append(blade(1.0, 1.26, 1.62, 0.06, 0.022, "rust", 0.045))
    return parts


# ---------------------------------------------------------------- the roll-out (docs/CHAR_PROOF.md section 6)
# Every hero item, every foe and the people of the vale. More kit first, then the pieces.

def wedge(rows, t, swatch):
    """A single-edged blade: rows of (spine x, edge x, y); the spine is 2t thick and the section runs to nothing at the edge."""
    v, f = [], []
    for sx, ex, y in rows:
        v += [[sx, y, t], [sx, y, -t], [ex, y, 0.0]]
    n = len(rows)
    for i in range(n - 1):
        a, b = 3 * i, 3 * i + 3
        for p, q in ((0, 2), (2, 1), (1, 0)):
            f += [[a + p, a + q, b + q], [a + p, b + q, b + p]]
    f += [[0, 1, 2], [3 * n - 3, 3 * n - 1, 3 * n - 2]]
    return Part(v, f, swatch)


def slab(rows, t, swatch):
    """A flat plate 2t thick: rows of (x0, x1, y)."""
    v, f = [], []
    for x0, x1, y in rows:
        v += [[x0, y, t], [x1, y, t], [x1, y, -t], [x0, y, -t]]
    n = len(rows)
    for i in range(n - 1):
        a, b = 4 * i, 4 * i + 4
        for p in range(4):
            q = (p + 1) % 4
            f += [[a + p, a + q, b + q], [a + p, b + q, b + p]]
    f += [[0, 2, 1], [0, 3, 2], [4 * n - 4, 4 * n - 3, 4 * n - 2], [4 * n - 4, 4 * n - 2, 4 * n - 1]]
    return Part(v, f, swatch)


def tube(points, radii, swatch, n=5, smooth=True):
    """A bent, tapering bar through `points` (keep it near one plane)."""
    pts = np.asarray(points, np.float32)
    if np.isscalar(radii):
        radii = [radii] * len(pts)
    rows = []
    for i, p in enumerate(pts):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        d = d / np.linalg.norm(d)
        u = np.cross(d, [0, 0, 1] if abs(d[2]) < 0.9 else [1, 0, 0])
        u /= np.linalg.norm(u)
        w = np.cross(d, u)
        rows.append([p + (u * math.cos(2 * math.pi * k / n) + w * math.sin(2 * math.pi * k / n)) * radii[i] for k in range(n)])
    return grid(rows, swatch, smooth, wrap=True)


def ring(R, r, swatch, seg=10, n=4):
    """A ring of radius R in the XY plane."""
    pts = [(math.cos(2 * math.pi * k / seg) * R, math.sin(2 * math.pi * k / seg) * R, 0.0) for k in range(seg + 1)]
    return tube(pts, r, swatch, n)


def _all(parts, **kw):
    """Move, turn or scale every part of a list: _all(parts, dy=0.1), _all(parts, turn=("x", 20)), _all(parts, k=1.2)."""
    out = []
    for p in parts:
        if "k" in kw:
            p = p.scaled(kw["k"], kw["k"], kw["k"])
        if "turn" in kw:
            p = p.turned(*kw["turn"])
        if any(a in kw for a in ("dx", "dy", "dz")):
            p = p.moved(kw.get("dx", 0.0), kw.get("dy", 0.0), kw.get("dz", 0.0))
        out.append(p)
    return out


def _seam(y0, y1, half_t, sw="seam", w=0.02):
    """A line of light down both faces of a blade."""
    return [box((-w, y0, half_t - 0.004), (w, y1, half_t + 0.012), sw), box((-w, y0, -half_t - 0.012), (w, y1, -half_t + 0.004), sw)]


# ---- the heir's weapons: each level adds a shape (docs/FIDELITY.md 1.4), and the top level a lit seam

def longsword_lv(level):
    """The Iron Longsword. Level 1: flared quillons and a rain-guard; level 2: side rings, a spiked pommel, a short seam."""
    if level == 0:
        return longsword()
    parts = [blade(0.05, 1.20, 1.44, 0.085, 0.028, "iron", 0.065)]
    guard = [(-0.33, -0.02), (-0.27, 0.0), (0.27, 0.0), (0.33, -0.02), (0.36, 0.11), (0.27, 0.07), (-0.27, 0.07), (-0.36, 0.11)]
    pommel = [ball((0, -0.33, 0), 0.07, "iron_edge", 6, 3, 0.8)]
    parts.append(box((-0.10, 0.07, -0.036), (0.10, 0.17, 0.036), "iron_edge"))
    if level >= 2:
        for sgn in (1.0, -1.0):
            parts.append(tube([(0.10 * sgn, 0.07, 0.03), (0.21 * sgn, 0.17, 0.03), (0.19 * sgn, 0.30, 0.02), (0.085 * sgn, 0.36, 0.0)], 0.02, "iron_edge", 4))
        pommel = [ball((0, -0.34, 0), 0.085, "iron_edge", 6, 3, 0.8), spike((0, -0.39, 0), (0, -0.55, 0), 0.04, "iron_edge", 4)]
        parts += _seam(0.20, 0.62, 0.028)
    parts += _hilt(guard, 0.30, pommel)
    return parts


def fang(level):
    """Twin Fangs: a short blade curved like a tooth. Level 1: a knuckle bow; level 2: three back spurs and a seam."""
    rows = [(-0.055, 0.07, 0.03), (-0.05, 0.10, 0.28), (-0.03, 0.135, 0.52), (0.03, 0.17, 0.72), (0.12, 0.215, 0.88), (0.27, 0.27, 1.02)]
    parts = [wedge(rows, 0.024, "iron")]
    parts += _hilt([(-0.10, -0.01), (0.15, -0.01), (0.15, 0.05), (-0.10, 0.05)], 0.26, [ball((0, -0.28, 0), 0.05, "iron_edge", 6, 3)])
    if level >= 1:
        parts.append(tube([(0.14, 0.02, 0), (0.20, -0.08, 0), (0.17, -0.22, 0), (0.03, -0.29, 0)], 0.018, "iron_edge", 4))
    if level >= 2:
        for y, x in ((0.30, -0.05), (0.52, -0.03), (0.72, 0.03)):
            parts.append(prism([(x, y - 0.06), (x - 0.11, y + 0.07), (x + 0.01, y + 0.07)], -0.016, 0.016, "iron_edge"))
        parts.append(box((0.0, 0.10, -0.027), (0.03, 0.62, 0.027), "seam"))
    return parts


def frostbite(level):
    """The Frostbite Pair: a stepped, icicle blade. Level 1: two crystal prongs on the guard; level 2: a split point and a lit core."""
    rows = [(-0.07, 0.07, 0.04), (-0.088, 0.088, 0.30), (-0.05, 0.05, 0.34), (-0.076, 0.076, 0.60), (-0.04, 0.04, 0.64), (-0.06, 0.06, 0.86), (0.0, 0.0, 1.10)]
    if level >= 2:
        rows = rows[:-1] + [(-0.075, 0.075, 0.98), (-0.075, -0.03, 1.16)]
    parts = [slab(rows, 0.02, "iron_edge")]
    if level >= 2:
        parts.append(prism([(0.02, 0.98), (0.075, 0.98), (0.07, 1.10)], -0.02, 0.02, "iron_edge"))
        parts += _seam(0.10, 0.84, 0.02, "fire", 0.016)
    for sgn in (1.0, -1.0):
        parts.append(spike((0.03 * sgn, 0.02, 0), (0.24 * sgn, -0.03, 0), 0.045, "iron", 4))
        if level >= 1:
            parts.append(spike((0.12 * sgn, 0.0, 0), (0.20 * sgn, 0.26, 0), 0.04, "iron_edge", 4))
    parts += [rod((0, -0.26, 0), (0, 0.02, 0), 0.036, "strap", 6), spike((0, -0.25, 0), (0, -0.40, 0), 0.05, "iron", 4)]
    return parts


def pyre_greatsword(level):
    """The Pyre Greatsword: a long flame-edged blade. Level 1: parrying lugs; level 2: a guard of four flames and a burning fuller."""
    rows = []
    for i in range(13):
        y = 0.10 + 1.62 * i / 12
        w = 0.115 + 0.03 * math.sin(i * math.pi / 1.5) - 0.02 * i / 12
        rows.append((-w, w, y))
    rows.append((0.0, 0.0, 1.98))
    parts = [slab(rows, 0.026, "iron_black")]
    parts.append(prism([(-0.40, 0.0), (0.40, 0.0), (0.44, 0.09), (-0.44, 0.09)], -0.05, 0.05, "iron_edge"))
    parts += [rod((0, -0.52, 0), (0, 0.0, 0), 0.042, "strap", 6), ball((0, -0.56, 0), 0.08, "iron_edge", 6, 3)]
    if level >= 1:
        for sgn in (1.0, -1.0):
            parts.append(prism([(0.10 * sgn, 0.26), (0.27 * sgn, 0.33), (0.10 * sgn, 0.42)][::int(sgn)], -0.022, 0.022, "iron_edge"))
    if level >= 2:
        for x, h in ((-0.42, 0.34), (-0.25, 0.24), (0.25, 0.24), (0.42, 0.34)):
            parts.append(spike((x, 0.07, 0), (x * 1.12, 0.07 + h, 0), 0.05, "iron_edge", 4))
        parts += _seam(0.16, 1.60, 0.026, "fire", 0.024)
    else:
        parts += _seam(0.16, 0.70 + 0.3 * level, 0.026, "seam", 0.022)
    return parts


def stormcleaver(level):
    """Stormcleaver: a great single-edged cleaver with a forked point. Level 1: a back spike; level 2: storm teeth and a lit seam."""
    rows = [(-0.09, 0.10, 0.08), (-0.10, 0.17, 0.50), (-0.11, 0.23, 1.15), (-0.11, 0.26, 1.58), (-0.11, 0.12, 1.76)]
    parts = [wedge(rows, 0.03, "iron")]
    parts.append(prism([(-0.11, 1.70), (-0.02, 1.72), (-0.12, 2.00)], -0.022, 0.022, "iron"))
    parts.append(prism([(-0.30, 0.0), (0.24, 0.0), (0.20, 0.08), (-0.26, 0.08)], -0.05, 0.05, "iron_edge"))
    parts += [rod((0, -0.50, 0), (0, 0.0, 0), 0.042, "strap", 6), box((-0.07, -0.60, -0.045), (0.07, -0.50, 0.045), "iron_edge")]
    if level >= 1:
        parts.append(prism([(-0.10, 1.20), (-0.34, 1.34), (-0.11, 1.46)][::-1], -0.02, 0.02, "iron_edge"))
    if level >= 2:
        for y in (0.42, 0.70, 0.96):
            parts.append(prism([(-0.10, y), (-0.24, y + 0.16), (-0.10, y + 0.18)][::-1], -0.018, 0.018, "iron_edge"))
        zig = [(0.02, 0.20), (0.07, 0.56), (0.00, 0.60), (0.08, 1.00), (0.02, 1.04), (0.10, 1.50)]
        for (x0, y0), (x1, y1) in zip(zig, zig[1:]):
            for z in (0.022, -0.022):
                parts.append(rod((x0, y0, z), (x1, y1, z * 0.8), 0.016, "fire", 3))
    return parts


# ---- helms, hoods and hats (the head bone's frame; the KayKit head fills y 0 to 1.07)

def _cowl(prof, sw, seg=12, peak=0.0, ragged=0.0, arc=None):
    def shape(a, i, r, y):
        back = max(0.0, -math.cos(a)) ** 2
        n = len(prof)
        if peak and i >= n - 3:
            return r * (1.0 + peak * back * (i - (n - 4)) * 0.6), y + 0.10 * peak * back * (i - (n - 4))
        if ragged and i == 0:
            return r * (1.0 + 0.05 * math.sin(a * 5.0)), y - ragged * (0.5 + 0.5 * math.sin(a * 7.0 + 1.0))
        return r, y
    return lathe(prof, seg, sw, sz=1.04, shape=shape, arc=arc)


def duelist_hood():
    """The Duelist's Hood: a closed cowl with a peak thrown back, a dark face and one line of light, a drape to the collar."""
    prof = [(0.52, -0.16), (0.61, 0.05), (0.65, 0.36), (0.63, 0.72), (0.52, 0.98), (0.32, 1.17), (0.0, 1.24)]
    at = _interp(prof)
    parts = [_cowl(prof, "cloth_dk", peak=0.5, ragged=0.07)]
    parts.append(lathe([(at(0.14) * 1.045, 0.14), (at(0.45) * 1.045, 0.45), (at(0.78) * 1.045, 0.78)], 8, "void", sz=1.04, arc=(-0.72, 0.72)))
    parts.append(lathe([(at(0.80) * 1.07, 0.76), (at(0.86) * 1.12, 0.84), (at(0.92) * 1.05, 0.92)], 8, "char", sz=1.04, arc=(-0.85, 0.85)))
    parts.append(lathe([(at(0.47) * 1.06, 0.47), (at(0.53) * 1.06, 0.53)], 8, "fire", sz=1.04, arc=(-0.55, 0.55)))
    return parts


def bandit_cowl():
    """A robber's cowl: a low round hood, the face in the dark behind a pointed mask."""
    prof = [(0.50, -0.10), (0.60, 0.08), (0.64, 0.40), (0.61, 0.74), (0.46, 1.02), (0.0, 1.14)]
    at = _interp(prof)
    parts = [_cowl(prof, "cloak", ragged=0.10)]
    parts.append(lathe([(at(0.30) * 1.045, 0.30), (at(0.74) * 1.045, 0.74)], 8, "void", sz=1.04, arc=(-0.70, 0.70)))
    parts.append(lathe([(0.30, -0.42), (at(0.0) * 1.05, 0.0), (at(0.34) * 1.06, 0.34)], 8, "char", sz=1.04, arc=(-0.75, 0.75),
                       shape=lambda a, i, r, y: (r * (1.0 - 0.55 * abs(a) / 0.75) if i == 0 else r, y)))
    parts.append(lathe([(at(0.50) * 1.06, 0.50), (at(0.55) * 1.06, 0.55)], 8, "glow", sz=1.04, arc=(-0.5, 0.5)))
    return parts


def open_hood():
    """A hood for the people of the vale: open at the front, so the face shows in its shadow."""
    prof = [(0.50, -0.14), (0.62, 0.06), (0.67, 0.40), (0.66, 0.74), (0.55, 1.00), (0.30, 1.17), (0.0, 1.22)]
    hood = _cowl(prof, "cloak", seg=12, peak=0.3, ragged=0.05, arc=(0.62, 2 * math.pi - 0.62))
    top = lathe([(0.56, 0.98), (0.31, 1.165), (0.0, 1.22)], 6, "cloak", sz=1.04, arc=(-0.66, 0.66))
    inside = lathe([(0.60, 0.0), (0.63, 0.9)], 8, "void", sz=1.0, arc=(1.2, 2 * math.pi - 1.2))
    return [hood, top, inside]


def wide_hat():
    """A wide-brimmed hat (the fisher, the poacher)."""
    def droop(a, i, r, y):
        return (r * (1.0 + 0.05 * math.sin(a * 3.0)), y - 0.07 * math.cos(a * 2.0) - 0.03) if i == 0 else (r, y)
    top = lathe([(1.02, 0.60), (0.63, 0.66), (0.60, 0.86), (0.44, 1.06), (0.0, 1.16)], 12, "wood", shape=droop, smooth=False)
    under = lathe([(0.60, 0.64), (1.01, 0.59)], 12, "strap", shape=lambda a, i, r, y: droop(a, 1 - i, r, y))
    band = lathe([(0.615, 0.70), (0.615, 0.78)], 12, "char")
    return [top, under, band]


def felt_cap():
    """A plain felt cap with a turned-up brim."""
    return [lathe([(0.66, 0.60), (0.63, 0.66), (0.62, 0.88), (0.46, 1.08), (0.0, 1.15)], 10, "fur_tip", sz=1.04),
            lathe([(0.63, 0.58), (0.70, 0.62), (0.70, 0.76)], 10, "strap", sz=1.04)]


def head_scarf():
    """A headscarf tied under the chin, its tail on the back."""
    prof = [(0.50, -0.04), (0.60, 0.10), (0.645, 0.42), (0.63, 0.76), (0.50, 1.02), (0.26, 1.14), (0.0, 1.17)]
    parts = [_cowl(prof, "cloak", arc=(0.80, 2 * math.pi - 0.80)), lathe([(0.52, 1.0), (0.27, 1.135), (0.0, 1.17)], 6, "cloak", sz=1.04, arc=(-0.84, 0.84))]
    parts.append(lathe([(0.52, -0.02), (0.56, 0.10)], 8, "cloak", sz=1.04, arc=(-0.85, 0.85)))
    parts.append(prism([(-0.16, 0.10), (0.16, 0.10), (0.10, -0.42), (-0.12, -0.36)], -0.66, -0.60, "cloak"))
    return parts


def shroud():
    """A grave shroud over a skull and the shoulders under it; the face shows."""
    prof = [(0.98, -0.52), (0.80, -0.20), (0.62, 0.10), (0.64, 0.50), (0.60, 0.84), (0.40, 1.08), (0.0, 1.16)]
    cloth = _cowl(prof, "linen", seg=14, ragged=0.22, arc=(0.75, 2 * math.pi - 0.75))
    top = lathe([(0.61, 0.82), (0.41, 1.07), (0.0, 1.16)], 6, "linen", sz=1.04, arc=(-0.8, 0.8))
    return [cloth, top]


def pot_helm():
    """A crude bucket of a helm: riveted plates, two eye holes."""
    prof = [(0.58, -0.08), (0.64, 0.10), (0.65, 0.92), (0.56, 1.08), (0.0, 1.13)]
    at = _interp(prof)
    parts = [lathe(prof, 8, "rust", sz=1.03, smooth=False), lathe([(0.665, 0.56), (0.69, 0.62), (0.665, 0.68)], 8, "iron_black", sz=1.03)]
    for sgn in (1.0, -1.0):
        parts.append(box((0.10 * sgn - 0.085, 0.40, at(0.45) * 1.03 * 0.93), (0.10 * sgn + 0.085, 0.50, at(0.45) * 1.03 * 0.985 + 0.02), "void").moved(dx=0.12 * sgn))
        parts.append(box((0.22 * sgn - 0.05, 0.435, at(0.45) * 1.03 * 0.95), (0.22 * sgn + 0.05, 0.465, at(0.45) * 1.03 * 0.985 + 0.03), "glow"))
    return parts


def crest_helm():
    """The Ruin Keeper's helm: a barbute with a tall fan crest set across it."""
    prof = [(0.48, -0.12), (0.56, 0.02), (0.61, 0.26), (0.62, 0.60), (0.585, 0.86), (0.45, 1.06), (0.0, 1.17)]
    at = _interp(prof)
    parts = [lathe(prof, 12, "iron", sz=1.04)]
    parts += _slit(lambda y: at(y) * 1.06, 0.50, 0.03, 0.62, sz=1.04)
    parts.append(box((-0.03, -0.04, 0.0), (0.03, 0.46, 0.012), "void").moved(dz=at(0.2) * 1.04 + 0.004))
    fan = [(-0.56, 0.86)] + [(math.cos(math.pi * k / 8) * -0.66, 1.02 + math.sin(math.pi * k / 8) * 0.56) for k in range(9)] + [(0.56, 0.86)]
    parts.append(prism(fan[::-1], -0.03, 0.03, "tarnish"))
    return parts


def horn_helm():
    """The Cinder Warden's helm: the great helm, and two horns that rise past its crown."""
    parts = great_helm()[:2]  # the shell and the brow band, without the fin
    prof = [(0.50, -0.12), (0.57, 0.0), (0.62, 0.30), (0.63, 0.62), (0.60, 0.98), (0.52, 1.14), (0.0, 1.19)]
    at = _interp(prof)
    parts.append(box((-0.022, -0.02, 0.0), (0.022, 0.40, 0.012), "seam").moved(dz=at(0.2) * 1.03 + 0.004))
    parts += _slit(at, 0.52, 0.03, 1.15, sz=1.03)
    for sgn in (1.0, -1.0):
        parts.append(tube([(0.56 * sgn, 0.80, 0.0), (0.86 * sgn, 0.92, 0.02), (1.02 * sgn, 1.22, 0.04), (0.96 * sgn, 1.62, 0.02), (0.84 * sgn, 1.86, 0.0)],
                          [0.13, 0.12, 0.095, 0.06, 0.012], "iron_edge", 5))
    return parts


def bull_helm():
    """Gravemaul's helm: a pot helm under a span of bull's horns."""
    parts = pot_helm()
    for sgn in (1.0, -1.0):
        parts.append(tube([(0.58 * sgn, 0.88, 0.0), (0.98 * sgn, 0.84, 0.03), (1.32 * sgn, 0.98, 0.08), (1.50 * sgn, 1.26, 0.12)], [0.15, 0.13, 0.09, 0.012], "bone", 5))
    parts.append(box((-0.05, 0.20, 0.64), (0.05, 0.86, 0.70), "iron_black"))
    return parts


def gate_helm():
    """The helm of the Keeper of the Grave Gate: a tall cone, a nasal bar, a mail curtain. Open: the skull looks out."""
    cone = lathe([(0.62, 0.50), (0.60, 0.72), (0.46, 1.12), (0.20, 1.50), (0.0, 1.66)], 10, "iron_black", sz=1.04, smooth=False)
    brow = lathe([(0.63, 0.48), (0.67, 0.54), (0.63, 0.60)], 10, "iron_edge", sz=1.04)
    nasal = box((-0.05, 0.14, 0.60), (0.05, 0.56, 0.66), "iron_edge")
    mail = lathe([(0.70, -0.18), (0.64, 0.10), (0.625, 0.52)], 12, "mail", sz=1.04, arc=(0.85, 2 * math.pi - 0.85),
                 shape=lambda a, i, r, y: (r, y - 0.06 * (0.5 + 0.5 * math.sin(a * 9.0))) if i == 0 else (r, y))
    return [cone, brow, nasal, mail, spike((0, 1.60, 0), (0, 1.92, 0), 0.05, "iron_edge", 4)]


def crown_helm():
    """The Hollow Regent's helm: a closed black helm with a crown of eight tall tines grown into it."""
    prof = [(0.48, -0.12), (0.57, 0.02), (0.62, 0.30), (0.625, 0.64), (0.59, 0.92), (0.46, 1.08), (0.0, 1.16)]
    at = _interp(prof)
    parts = [lathe(prof, 12, "iron_black", sz=1.03)]
    parts += _slit(lambda y: at(y) * 1.05, 0.50, 0.028, 0.95, sz=1.03)
    parts.append(lathe([(0.60, 0.84), (0.64, 0.90), (0.60, 0.98)], 12, "tarnish", sz=1.03))
    for k in range(8):
        a = 2 * math.pi * (k + 0.5) / 8
        x, z = math.sin(a) * 0.58, math.cos(a) * 0.58 * 1.03
        tall = 0.62 if k % 2 == 0 else 0.40
        parts.append(spike((x, 0.92, z), (x * 1.16, 0.92 + tall, z * 1.16), 0.085, "tarnish", 4))
    return parts


def pyre_helm():
    """The Pyre Guard's helm: a brazier for a crown. Five tongues of fire stand in an iron rim."""
    prof = [(0.50, -0.12), (0.58, 0.02), (0.63, 0.32), (0.63, 0.86), (0.58, 1.04), (0.0, 1.08)]
    at = _interp(prof)
    parts = [lathe(prof, 10, "iron_black", sz=1.03, smooth=False)]
    parts += _slit(at, 0.50, 0.03, 1.0, sz=1.03)
    parts.append(lathe([(0.56, 1.0), (0.70, 1.10), (0.72, 1.24), (0.60, 1.20)], 10, "iron", sz=1.03, smooth=False))
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        x, z = math.sin(a) * 0.34, math.cos(a) * 0.34
        parts.append(spike((x, 1.12, z), (x * 0.6, 1.50 + 0.14 * (k % 2), z * 0.6), 0.15, "fire", 4))
    parts.append(spike((0, 1.12, 0), (0.03, 1.78, 0), 0.17, "fire", 4))
    return parts


def horn_hood():
    """The Mire Hexer's hood: a closed cowl with a stag's tines."""
    prof = [(0.50, -0.14), (0.60, 0.05), (0.64, 0.38), (0.62, 0.74), (0.48, 1.02), (0.0, 1.16)]
    at = _interp(prof)
    parts = [_cowl(prof, "cloak", ragged=0.12)]
    parts.append(lathe([(at(0.12) * 1.045, 0.12), (at(0.45) * 1.045, 0.45), (at(0.76) * 1.045, 0.76)], 8, "void", sz=1.04, arc=(-0.70, 0.70)))
    parts.append(lathe([(at(0.48) * 1.06, 0.48), (at(0.53) * 1.06, 0.53)], 8, "fire", sz=1.04, arc=(-0.5, 0.5)))
    for sgn in (1.0, -1.0):
        parts.append(tube([(0.42 * sgn, 0.90, 0.0), (0.62 * sgn, 1.22, 0.0), (0.66 * sgn, 1.56, 0.02), (0.56 * sgn, 1.90, 0.0)], [0.07, 0.06, 0.045, 0.012], "bone", 4))
        parts.append(tube([(0.62 * sgn, 1.22, 0.0), (0.92 * sgn, 1.40, 0.02), (1.00 * sgn, 1.66, 0.0)], [0.05, 0.04, 0.012], "bone", 4))
        parts.append(tube([(0.66 * sgn, 1.54, 0.02), (0.84 * sgn, 1.80, 0.0)], [0.04, 0.012], "bone", 4))
    return parts


def mitre():
    """The Ruin Seer's cowl: a tall pointed hood, and a ring of pale light stood behind the head."""
    prof = [(0.50, -0.14), (0.60, 0.05), (0.64, 0.38), (0.60, 0.80), (0.42, 1.20), (0.20, 1.64), (0.0, 1.96)]
    at = _interp(prof)
    parts = [_cowl(prof, "cloak", ragged=0.08)]
    parts.append(lathe([(at(0.12) * 1.045, 0.12), (at(0.45) * 1.045, 0.45), (at(0.78) * 1.045, 0.78)], 8, "void", sz=1.04, arc=(-0.66, 0.66)))
    parts.append(lathe([(at(0.48) * 1.06, 0.48), (at(0.53) * 1.06, 0.53)], 8, "fire", sz=1.04, arc=(-0.5, 0.5)))
    parts.append(ring(0.92, 0.035, "seam", 14, 4).moved(dy=0.78, dz=-0.50))
    return parts


# ---- shoulders, capes and things worn (the chest bone's frame; shoulders at y 0.14, the neck at 0.27)

def duelist_mantle():
    """Duelist's Leathers: a high collar, one plate on the sword shoulder, a baldric across the chest."""
    parts = [lathe([(0.44, 0.20), (0.47, 0.34), (0.52, 0.50)], 10, "strap", sz=0.92, arc=(0.7, 2 * math.pi - 0.7), smooth=False)]
    c = (-0.58, 0.24, 0.0)
    parts.append(lathe([(1.0, -0.04), (0.92, 0.07), (0.60, 0.17), (0.0, 0.21)], 8, "iron", sx=0.30, sz=0.34, smooth=False).moved(*c))
    parts.append(lathe([(1.0, -0.14), (0.98, -0.04)], 8, "strap", sx=0.33, sz=0.37).moved(*c))
    for z in (0.34, -0.36):
        parts.append(slab([(-0.50, -0.40, 0.26), (0.36, 0.46, -0.42)], 0.02, "strap").moved(dz=z))
    parts.append(box((0.30, -0.50, -0.38), (0.50, -0.38, 0.38), "strap"))
    return parts


def half_cape():
    """The Duelist's half cape: off the left shoulder to the hip, cut on a slant."""
    cols, rows = 7, []
    for r, t in enumerate([0.0, 0.3, 0.65, 1.0]):
        row = []
        for c in range(cols):
            u = c / (cols - 1)
            a = math.pi * (1.02 - 0.80 * u)  # from the middle of the back round the left side to the front of the shoulder
            rad = 0.44 + 0.20 * t
            hem = -0.50 - 0.42 * (1.0 - u) - (0.06 if c % 2 else 0.0)
            y = 0.33 + (hem - 0.33) * t
            row.append([math.sin(a) * rad * 1.25 + 0.06, y, math.cos(a) * rad * 0.95 - 0.02])
        rows.append(row)
    p = np.asarray(rows, np.float32)
    return [grid(p[:3], "cloak"), grid(p[2:], "char"), lathe([(0.47, 0.28), (0.50, 0.34), (0.44, 0.40)], 8, "strap", sx=1.2, sz=0.95, arc=(0.2, math.pi + 0.1))]


def rag_cape():
    """A short ragged cape, to the small of the back."""
    cols = 7
    hem = [-0.34, -0.20, -0.42, -0.26, -0.46, -0.22, -0.36]
    rows = []
    for t in (0.0, 0.5, 1.0):
        row = []
        for c in range(cols):
            u = c / (cols - 1) * 2.0 - 1.0
            y = 0.30 + ((hem[c] if t == 1.0 else -0.30) - 0.30) * t
            row.append([u * (0.42 + 0.14 * t), y, -0.40 - 0.16 * t + 0.20 * u * u])
        rows.append(row)
    p = np.asarray(rows, np.float32)
    return [grid(p[:2], "cloak"), grid(p[1:], "char"), lathe([(0.46, 0.26), (0.50, 0.33), (0.44, 0.40)], 10, "char", sx=1.25, sz=0.95)]


def yoke():
    """The Stone Brute's yoke: a slab of quarry stone across the shoulders, a boulder on each end, a rope to hold it."""
    parts = [lathe([(1.0, 0.06), (1.04, 0.20), (0.80, 0.36), (0.42, 0.42)], 6, "stone", sx=0.80, sz=0.56, smooth=False)]
    for sgn in (1.0, -1.0):
        parts.append(lathe([(0.0, -0.24), (0.8, -0.16), (1.0, 0.02), (0.82, 0.20), (0.0, 0.28)], 6, "stone", sx=0.34, sz=0.36, smooth=False).moved(0.72 * sgn, 0.30, 0.0))
        parts.append(slab([(0.20 * sgn, 0.30 * sgn, 0.20), (0.02 * sgn, 0.12 * sgn, -0.40)], 0.02, "strap").moved(dz=0.36))
    return parts


def pauldrons():
    """Plain plate over the shoulders and a gorget: a soldier's harness, no spikes."""
    parts = []
    for sgn in (1.0, -1.0):
        c = (0.60 * sgn, 0.24, 0.0)
        parts.append(lathe([(1.0, -0.02), (0.95, 0.07), (0.70, 0.17), (0.0, 0.23)], 8, "iron", sx=0.33, sz=0.38, smooth=False).moved(*c))
        parts.append(lathe([(1.0, -0.13), (0.98, -0.02)], 8, "iron_black", sx=0.36, sz=0.41).moved(*c))
        parts.append(lathe([(1.0, -0.24), (0.98, -0.13)], 8, "iron", sx=0.34, sz=0.39).moved(*c))
    parts.append(lathe([(0.50, 0.20), (0.56, 0.30), (0.50, 0.44)], 10, "iron_black", sx=1.0, sz=0.9, smooth=False))
    return parts


def regent_mantle():
    """The Hollow Regent's mantle: fur over wide shoulders and a high iron collar standing behind the head."""
    parts = _mantle_parts(0.80, 0.56, 0.36, 0.0, 0.14)
    def flare(a, i, r, y):
        return r * (1.0 + 0.05 * i), y + (0.10 * abs(math.sin(a * 3.0)) if i == 2 else 0.0)
    parts.append(lathe([(0.50, 0.34), (0.56, 0.60), (0.60, 0.84)], 8, "iron_black", sz=0.95, arc=(1.9, 2 * math.pi - 1.9), shape=flare, smooth=False))
    parts.append(lathe([(0.51, 0.36), (0.51, 0.42)], 8, "seam", sz=0.95, arc=(1.9, 2 * math.pi - 1.9)))
    return parts


def shawl():
    """A wool shawl over the shoulders."""
    def hang(a, i, r, y):
        return (r, y - 0.10 * max(0.0, math.cos(a)) - 0.04 * math.sin(a * 6.0)) if i == 0 else (r, y)
    return [lathe([(1.0, -0.08), (0.92, 0.14), (0.66, 0.34), (0.58, 0.42)], 12, "cloak", sx=0.64, sz=0.48, shape=hang, smooth=False)]


def apron():
    """A smith's leather apron and the strap round the neck."""
    front = [[[u * (0.30 + 0.10 * t), 0.20 - 1.05 * t, 0.36 + 0.06 * math.sin(t * 2.5) - 0.20 * u * u] for u in (-1.0, -0.5, 0.0, 0.5, 1.0)] for t in (0.0, 0.35, 0.7, 1.0)]
    return [grid(np.asarray(front, np.float32), "leather", smooth=False), lathe([(0.44, 0.24), (0.46, 0.32)], 8, "strap", sx=1.0, sz=0.9)]


def bow_and_quiver():
    """The Hunter's Bow across the back, strung, and a quiver of arrows beside it."""
    stave = [(math.sin(t) * 0.26 - 0.10, math.cos(t) * -0.95, 0.0) for t in np.linspace(0.42, math.pi - 0.42, 9)]
    stave = [(-(x + 0.16), y, z) for x, y, z in stave]
    parts = [tube(stave, [0.016, 0.026, 0.032, 0.036, 0.04, 0.036, 0.032, 0.026, 0.016], "wood", 4), rod(stave[0], stave[-1], 0.006, "bone", 3)]
    q = [lathe([(0.085, -0.34), (0.10, 0.30)], 6, "strap", smooth=False), lathe([(0.0, -0.36), (0.085, -0.34)], 6, "strap")]
    for k in range(4):
        x, z = math.sin(k * 1.7) * 0.045, math.cos(k * 1.7) * 0.045
        q += [rod((x, 0.26, z), (x, 0.50, z), 0.01, "wood", 3), prism([(x - 0.035, 0.40), (x + 0.035, 0.40), (x, 0.56)], z - 0.004, z + 0.004, "bone")]
    parts = _all(parts, turn=("z", 24)) + _all(_all(q, turn=("z", -30)), dx=0.10, dy=0.08, dz=-0.03)
    return _all(parts, dz=-0.64, dy=0.02)


def back_sheath():
    """The second blade of a pair, sheathed across the back."""
    parts = [slab([(-0.07, 0.07, -0.55), (-0.085, 0.085, 0.30)], 0.03, "strap"), box((-0.10, 0.28, -0.04), (0.10, 0.34, 0.04), "iron"),
             rod((0, 0.34, 0), (0, 0.60, 0), 0.034, "strap", 5), ball((0, 0.63, 0), 0.05, "iron_edge", 6, 3), prism([(-0.13, 0.33), (0.13, 0.33), (0.13, 0.38), (-0.13, 0.38)], -0.03, 0.03, "iron_edge")]
    return _all(_all(parts, turn=("z", -32)), dz=-0.62, dx=-0.04, dy=0.02)


# ---- the belt (the hips bone's frame, 0.41 above the ground)

def knife_belt():
    """Throwing Knives: three on a belt at the right hip."""
    parts = [lathe([(1.0, 0.10), (1.0, 0.18)], 10, "strap", sx=0.45, sz=0.36)]
    for k in range(3):
        a = -0.55 - 0.42 * k
        x, z = math.sin(a) * 0.46, math.cos(a) * 0.37
        kn = [blade(-0.26, -0.06, 0.0, 0.035, 0.012, "iron_edge").scaled(1.0, -1.0, 1.0).moved(dy=-0.26), rod((0, 0.0, 0), (0, 0.13, 0), 0.02, "strap", 4)]
        parts += _all(_all(kn, turn=("y", math.degrees(a))), dx=x, dy=0.10, dz=z)
    return parts


def focus():
    """A spell focus: a light held in an iron claw at the right hip."""
    c = np.array([-0.45, 0.02, 0.12])
    parts = [ball(tuple(c), 0.075, "fire", 6, 4)]
    for k in range(3):
        a = 2 * math.pi * k / 3
        d = np.array([math.sin(a) * 0.10, 0.0, math.cos(a) * 0.10])
        parts.append(tube([c + d * 0.3 + [0, 0.14, 0], c + d + [0, 0.04, 0], c + d * 0.7 + [0, -0.08, 0]], [0.016, 0.016, 0.006], "iron_black", 3))
    parts.append(rod(tuple(c + [0, 0.12, 0]), tuple(c + [0, 0.20, 0]), 0.02, "iron_black", 4))
    return parts


def satchel():
    """A herb satchel at the right hip, on a strap."""
    return [box((-0.58, -0.16, -0.12), (-0.42, 0.10, 0.16), "leather"), box((-0.60, 0.02, -0.13), (-0.41, 0.11, 0.17), "strap"),
            lathe([(1.0, 0.12), (1.0, 0.18)], 10, "strap", sx=0.45, sz=0.36)]


# ---- shields

def buckler():
    """The Duelist's Buckler: a small round fist shield, a deep boss and a spike."""
    face = lathe([(0.28, 0.0), (0.27, 0.03), (0.13, 0.045), (0.105, 0.11), (0.05, 0.15), (0.0, 0.155)], 10, "iron", smooth=False)
    rim = lathe([(0.255, 0.025), (0.29, 0.04), (0.29, -0.01), (0.255, -0.015)], 10, "iron_edge")
    back = lathe([(0.0, -0.012), (0.28, -0.012)], 10, "strap")
    return _all(_all([face, rim, back, spike((0, 0.14, 0), (0, 0.30, 0), 0.035, "iron_edge", 4)], turn=("x", 90)), dy=0.02, dz=0.03)


def kite_shield():
    """A kite shield: a round head and a long point to the shin."""
    def half(y):
        if y > 0.30:
            return 0.40 * math.sqrt(max(0.02, 1.0 - ((y - 0.30) / 0.30) ** 2))
        return 0.40 * max(0.0, 1.0 - ((0.30 - y) / 1.22) ** 1.5) + 0.012
    parts = _shield(half, [0.59, 0.50, 0.30, 0.0, -0.30, -0.60, -0.90], 0.6, "iron", "tarnish")
    parts.append(box((-0.035, -0.80, 0.045), (0.035, 0.52, 0.07), "tarnish"))
    parts.append(box((-0.36, 0.26, 0.02), (0.36, 0.33, 0.07), "tarnish"))
    return parts


def rot_shield():
    """The Bog Wight's shield: round boards gone soft, a bite out of the rim, a rusted boss."""
    def gnawed(a, i, r, y):
        return (r * (1.0 + 0.05 * math.sin(a * 6.0)), y) if i == 0 else (r, y)
    disc = lathe([(0.45, 0.0), (0.12, 0.03), (0.0, 0.03)], 14, "wood", arc=(0.55, 2 * math.pi - 0.15), shape=gnawed, smooth=False)
    back = lathe([(0.45, -0.015), (0.0, -0.015)], 14, "strap", arc=(0.55, 2 * math.pi - 0.15), shape=gnawed)
    boss = lathe([(0.15, 0.02), (0.12, 0.08), (0.0, 0.12)], 8, "rust", smooth=False)
    band = lathe([(0.30, 0.025), (0.34, 0.035), (0.34, 0.02)], 14, "rust", arc=(0.55, 2 * math.pi - 0.15))
    return _all(_all([disc, back, boss, band], turn=("x", 90)), dy=0.02, dz=0.03)


# ---- the foes' weapons and the people's tools (KayKit's sword frame: +Y from the hand)

def falchion():
    """A robber's falchion: a broad curved blade that widens to a clipped point."""
    rows = [(-0.05, 0.06, 0.05), (-0.055, 0.10, 0.40), (-0.04, 0.16, 0.80), (0.0, 0.21, 1.05), (0.08, 0.21, 1.20), (0.20, 0.20, 1.26)]
    parts = [wedge(rows, 0.024, "rust")]
    parts += _hilt([(-0.16, -0.01), (0.20, -0.01), (0.24, 0.10), (0.16, 0.05), (-0.16, 0.05)], 0.28, [ball((0, -0.30, 0), 0.055, "iron_black", 6, 3)])
    return parts


def cleaver():
    """A grave cleaver: a short heavy blade, square at the end, notched."""
    rows = [(-0.06, 0.06, 0.05), (-0.07, 0.18, 0.16), (-0.07, 0.20, 0.50), (-0.07, 0.13, 0.54), (-0.07, 0.21, 0.60), (-0.07, 0.22, 0.92), (-0.07, 0.10, 0.98)]
    parts = [wedge(rows, 0.028, "rust")]
    parts += [rod((0, -0.30, 0), (0, 0.05, 0), 0.04, "wood", 5), box((-0.08, 0.02, -0.04), (0.08, 0.07, 0.04), "iron_black")]
    return parts


def maul():
    """The Stone Brute's maul: a block of quarry stone bound to a haft with iron."""
    parts = [rod((0, -0.50, 0), (0, 1.30, 0), 0.045, "wood", 6)]
    head = lathe([(0.0, -0.20), (0.9, -0.20), (1.0, -0.10), (1.0, 0.12), (0.84, 0.20), (0.0, 0.20)], 6, "stone", sx=0.30, sz=0.20, smooth=False)
    parts.append(head.turned("z", 90).moved(dy=1.22))
    for x in (-0.12, 0.12):
        parts.append(lathe([(1.03, -0.03), (1.03, 0.03)], 6, "iron_black", sx=0.30, sz=0.20).turned("z", 90).moved(dx=x, dy=1.22))
    return parts


def mace():
    """The Ruin Keeper's mace: six flanges and a spike."""
    parts = [rod((0, -0.34, 0), (0, 0.92, 0), 0.036, "iron_black", 6), ball((0, -0.36, 0), 0.055, "tarnish", 6, 3)]
    fl = prism([(0.03, 0.80), (0.17, 0.90), (0.19, 1.02), (0.10, 1.14), (0.03, 1.16)], -0.016, 0.016, "tarnish")
    for k in range(6):
        parts.append(fl.turned("y", 60 * k))
    parts.append(spike((0, 1.12, 0), (0, 1.36, 0), 0.04, "tarnish", 4))
    return parts


def dirk():
    """A poacher's long knife."""
    parts = [wedge([(-0.035, 0.05, 0.04), (-0.035, 0.06, 0.45), (0.0, 0.03, 0.74), (0.02, 0.02, 0.80)], 0.016, "iron")]
    parts += [rod((0, -0.22, 0), (0, 0.04, 0), 0.032, "wood", 5), box((-0.07, 0.01, -0.03), (0.09, 0.05, 0.03), "iron_black")]
    return parts


def _stave(top, bend=0.05, r=0.036, low=-0.80):
    pts = [(bend * math.sin(i * 1.3), low + (top - low) * i / 6, 0.02 * math.cos(i * 1.1)) for i in range(7)]
    return tube(pts, [r * 0.8] + [r] * 5 + [r * 0.75], "wood", 5), pts[-1]


def hex_staff():
    """The Mire Hexer's staff: a bog branch that forks round a light."""
    st, top = _stave(1.40, 0.07)
    parts = [st]
    for sgn, h in ((1.0, 0.44), (-1.0, 0.34), (0.3, 0.50)):
        parts.append(tube([top, (top[0] + 0.17 * sgn, top[1] + 0.14, 0.03 * sgn), (top[0] + 0.13 * sgn, top[1] + h, 0.0)], [0.028, 0.022, 0.008], "wood", 4))
    parts.append(ball((top[0], top[1] + 0.22, 0.0), 0.085, "fire", 6, 4))
    return parts


def seer_staff():
    """The Ruin Seer's staff: straight, shod in pale metal, a ring at its head with a light hung in it."""
    parts = [rod((0, -0.80, 0), (0, 1.36, 0), 0.032, "tarnish", 6), ring(0.19, 0.028, "tarnish", 10, 4).moved(dy=1.55),
             ball((0, 1.55, 0), 0.075, "fire", 6, 4), spike((0, 1.74, 0), (0, 1.98, 0), 0.03, "tarnish", 4)]
    return parts


def walking_staff():
    """A walking staff, as tall as its owner's shoulder. Not a weapon."""
    st, top = _stave(0.78, 0.04, 0.03, -0.92)
    return [st, ball((top[0], top[1] + 0.03, top[2]), 0.05, "wood", 5, 3)]


def spear():
    """A guard's spear."""
    return [rod((0, -0.85, 0), (0, 1.40, 0), 0.03, "wood", 5), blade(1.38, 1.62, 1.92, 0.035, 0.02, "iron", 0.085),
            lathe([(0.045, 1.30), (0.045, 1.40)], 5, "iron_black")]


def halberd():
    """The Grave Gate's halberd: an axe blade, a back hook and a long spike on a tall haft."""
    parts = [rod((0, -0.90, 0), (0, 1.50, 0), 0.034, "wood", 5), blade(1.48, 1.62, 2.10, 0.03, 0.02, "iron_edge", 0.05)]
    axe = [(0.03, 1.12), (0.20, 1.02), (0.40, 1.10), (0.46, 1.32), (0.38, 1.56), (0.18, 1.62), (0.03, 1.50)]
    parts.append(prism(axe, -0.018, 0.018, "iron_black"))
    parts.append(prism([(-0.03, 1.26), (-0.03, 1.42), (-0.30, 1.40), (-0.36, 1.18), (-0.24, 1.32)], -0.018, 0.018, "iron_black"))
    parts.append(box((0.40, 1.14, -0.006), (0.47, 1.54, 0.006), "seam"))
    return parts


def king_sword():
    """The Hollow Regent's sword: a long black blade, a guard like a fallen crown, a burning fuller."""
    parts = [blade(0.08, 1.56, 1.92, 0.11, 0.03, "iron_black", 0.085)]
    parts.append(prism([(-0.42, 0.0), (0.42, 0.0), (0.42, 0.08), (-0.42, 0.08)], -0.05, 0.05, "tarnish"))
    for x in (-0.38, -0.20, 0.20, 0.38):
        parts.append(spike((x, 0.0, 0), (x * 1.1, -0.22, 0), 0.045, "tarnish", 4))
    parts += [rod((0, -0.50, 0), (0, 0.0, 0), 0.042, "strap", 6), ball((0, -0.55, 0), 0.085, "tarnish", 6, 3)]
    parts += _seam(0.16, 1.36, 0.03, "fire", 0.022)
    return parts


def hammer():
    """A smith's hammer. A tool."""
    return [rod((0, -0.22, 0), (0, 0.46, 0), 0.03, "wood", 5), box((-0.15, 0.38, -0.06), (0.11, 0.52, 0.06), "iron_black")]


def fishing_rod():
    """A fishing rod and its line. A tool."""
    return [tube([(0, -0.30, 0), (0, 0.80, 0), (0.05, 1.70, 0), (0.22, 2.30, 0)], [0.022, 0.018, 0.012, 0.006], "wood", 4),
            rod((0.22, 2.30, 0), (0.30, 1.50, 0), 0.004, "bone", 3)]



# name -> (builder, bone it is made for). The order is the order in the file.
PIECES = {
    # the heir: helms, shoulders, cloaks, belt, shields
    "Sallet": (sallet, "head"),
    "GreatHelm": (great_helm, "head"),
    "Hood": (duelist_hood, "head"),
    "Mantle": (mantle, "chest"),
    "WardenMantle": (warden_mantle, "chest"),
    "DuelistMantle": (duelist_mantle, "chest"),
    "Cloak": (cloak, "chest"),
    "HalfCape": (half_cape, "chest"),
    "Bow": (bow_and_quiver, "chest"),
    "BackSheath": (back_sheath, "chest"),
    "CoalCage": (coal_cage, "hips"),
    "KnifeBelt": (knife_belt, "hips"),
    "Focus": (focus, "hips"),
    "Heater": (heater, "handslot.l"),
    "TowerShield": (tower_shield, "handslot.l"),
    "Buckler": (buckler, "handslot.l"),
    # the heir's six weapons at upgrade levels 0, 1, 2
    **{"Longsword%d" % i: ((lambda i=i: longsword_lv(i)), "handslot.r") for i in range(3)},
    **{"Brand%d" % i: ((lambda i=i: wardens_brand(i)), "handslot.r") for i in range(3)},
    **{"Fang%d" % i: ((lambda i=i: fang(i)), "handslot.r") for i in range(3)},
    **{"Frost%d" % i: ((lambda i=i: frostbite(i)), "handslot.r") for i in range(3)},
    **{"Pyre%d" % i: ((lambda i=i: pyre_greatsword(i)), "handslot.r") for i in range(3)},
    **{"Storm%d" % i: ((lambda i=i: stormcleaver(i)), "handslot.r") for i in range(3)},
    # foes: helms and hoods
    "KettleHat": (kettle_hat, "head"),
    "Cowl": (bandit_cowl, "head"),
    "Shroud": (shroud, "head"),
    "PotHelm": (pot_helm, "head"),
    "CrestHelm": (crest_helm, "head"),
    "HornHelm": (horn_helm, "head"),
    "BullHelm": (bull_helm, "head"),
    "GateHelm": (gate_helm, "head"),
    "CrownHelm": (crown_helm, "head"),
    "PyreHelm": (pyre_helm, "head"),
    "HornHood": (horn_hood, "head"),
    "Mitre": (mitre, "head"),
    # foes: shoulders, shields, weapons
    "RagCape": (rag_cape, "chest"),
    "Yoke": (yoke, "chest"),
    "Pauldrons": (pauldrons, "chest"),
    "RegentMantle": (regent_mantle, "chest"),
    "Kite": (kite_shield, "handslot.l"),
    "RotShield": (rot_shield, "handslot.l"),
    "Billhook": (billhook, "handslot.r"),
    "Falchion": (falchion, "handslot.r"),
    "Cleaver": (cleaver, "handslot.r"),
    "Maul": (maul, "handslot.r"),
    "Mace": (mace, "handslot.r"),
    "Dirk": (dirk, "handslot.r"),
    "HexStaff": (hex_staff, "handslot.r"),
    "SeerStaff": (seer_staff, "handslot.r"),
    "Spear": (spear, "handslot.r"),
    "Halberd": (halberd, "handslot.r"),
    "KingSword": (king_sword, "handslot.r"),
    # the people of the vale: never helmed, no swords
    "OpenHood": (open_hood, "head"),
    "WideHat": (wide_hat, "head"),
    "FeltCap": (felt_cap, "head"),
    "Scarf": (head_scarf, "head"),
    "Shawl": (shawl, "chest"),
    "Apron": (apron, "chest"),
    "Satchel": (satchel, "hips"),
    "WalkStaff": (walking_staff, "handslot.r"),
    "Hammer": (hammer, "handslot.r"),
    "Rod": (fishing_rod, "handslot.r"),
}


# ---------------------------------------------------------------- writing

def build(parts):
    """Parts -> positions, normals, uv (in the 2 x 2 atlas), uv2 (box projection), indices."""
    P, N, UV, UV2, I = [], [], [], [], []
    base = 0
    allv = np.concatenate([p.v for p in parts])
    y0, y1 = float(allv[:, 1].min()), float(allv[:, 1].max())
    for p in parts:
        v, f = p.v, p.f
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        keep = np.linalg.norm(fn, axis=1) > 1e-9
        f, fn = f[keep], fn[keep]
        if p.smooth:
            n = np.zeros_like(v)
            for k in range(3):
                np.add.at(n, f[:, k], fn)
            pos, idx = v, f
        else:
            pos = v[f].reshape(-1, 3)
            n = np.repeat(fn, 3, axis=0)
            idx = np.arange(len(pos)).reshape(-1, 3)
        n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        i = SW[p.swatch]
        col, row = i % 8, i // 8
        # Within the swatch: light at the top of the piece, dark at the bottom, two texels clear of the swatch's edge.
        t = 1.0 - (pos[:, 1] - y0) / max(y1 - y0, 1e-6)
        u = np.full(len(pos), (col + 0.5) / 8.0)
        w = (row + 0.12 + 0.76 * t) / 4.0
        uv = np.stack([(u + SLOT[0]) / 2.0, (w + SLOT[1]) / 2.0], 1)
        ax = np.argmax(np.abs(n), axis=1)
        uv2 = np.where((ax == 0)[:, None], pos[:, [2, 1]], np.where((ax == 1)[:, None], pos[:, [0, 2]], pos[:, [0, 1]]))
        P.append(pos)
        N.append(n)
        UV.append(uv)
        UV2.append(uv2)
        I.append(idx + base)
        base += len(pos)
    return [np.concatenate(a) for a in (P, N, UV, UV2, I)]


def extra_pieces():
    """Pieces kept in their own files, tools/gear_*.py (one per group of figures, so several lanes can add gear at
    once): each defines PIECES like the table above and may use every helper here (`from make_gear import *`)."""
    import importlib
    for f in sorted(Path(__file__).resolve().parent.glob("gear_*.py")):
        mod = importlib.import_module(f.stem)
        for k, v in mod.PIECES.items():
            if k in PIECES:
                raise SystemExit("%s: piece %s is already in PIECES" % (f.name, k))
            PIECES[k] = v


def worn():
    """Every piece game/data/rig.json names (the heir's tables and the figures' parts; a weapon stem stands for its levels)."""
    import json
    rig = json.loads((ROOT / "game" / "data" / "rig.json").read_text())
    names = set()

    def walk(x):
        if isinstance(x, str):
            names.add(x)
        elif isinstance(x, list):
            for i in x:
                walk(i)
        elif isinstance(x, dict):
            for v in x.values():
                walk(v)
    walk(rig["hero"])
    walk(rig["figures"])
    walk(rig.get("kits", {}))
    return {k for k in PIECES if k in names or k.rstrip("0123456789") in names}


def write_glb(path, every=False):
    extra_pieces()
    # Only what someone wears goes in the file (every vertex is download): a piece no row names any more stays in the
    # source, ready for a row that wants it again, and --all writes it too.
    keep = set(PIECES) if every else worn()
    o = Out()
    meshes, nodes, rows = [], [], []
    for name, (fn, bone) in PIECES.items():
        if name not in keep:
            continue
        pos, nor, uv, uv2, idx = build(fn())
        attrs = {"POSITION": o.add(pos, "VEC3", 5126, 34962, True), "NORMAL": o.add(nor, "VEC3", 5126, 34962),
                 "TEXCOORD_0": o.add(uv, "VEC2", 5126, 34962), "TEXCOORD_1": o.add(uv2, "VEC2", 5126, 34962)}
        ii = o.add(idx.reshape(-1, 1), "SCALAR", 5123, 34963)
        meshes.append({"name": name, "primitives": [{"attributes": attrs, "indices": ii, "material": 0}]})
        nodes.append({"name": name, "mesh": len(meshes) - 1})
        rows.append((name, bone, len(idx), len(pos), pos.min(0), pos.max(0)))
    nj = {"asset": {"version": "2.0", "generator": "ashgrave make_gear.py"}, "scene": 0,
          "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes,
          "materials": [{"name": "kaykit_shared", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.6}}]}
    o.write(nj, path)
    return rows


def write_sheet(path, px=128):
    """8 x 4 swatches, each a vertical gradient; the alpha is the class code."""
    a = np.zeros((px, px, 4), np.uint8)
    a[:, :, 3] = CLASS_CODES["keep"]
    sw, sh = px // 8, px // 4
    for i, (_n, top, bot, cls) in enumerate(SWATCHES):
        c, r = i % 8, i // 8
        t = np.linspace(0.0, 1.0, sh)[:, None]
        col = hexc(top)[None, :] * (1.0 - t) + hexc(bot)[None, :] * t
        a[r * sh:(r + 1) * sh, c * sw:(c + 1) * sw, :3] = np.round(col)[:, None, :]
        a[r * sh:(r + 1) * sh, c * sw:(c + 1) * sw, 3] = CLASS_CODES[cls]
    Image.fromarray(a, "RGBA").save(path, optimize=True)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "assets_src" / "rig"))
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--all", action="store_true", help="also the pieces no row of rig.json names")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    rows = write_glb(out / "ashgrave.glb", args.all)
    (out / "_work").mkdir(exist_ok=True)
    write_sheet(out / "_work" / "ashgrave_swatches.png")  # a folder starting with _ is not imported (tools/import_assets.py)
    print("%-22s %8d B  %d pieces, %d triangles in all" % ("ashgrave.glb", (out / "ashgrave.glb").stat().st_size, len(rows), sum(r[2] for r in rows)))
    for name, bone, tris, verts, lo, hi in rows:
        print("  %-14s %-11s %4d triangles %4d vertices  x %5.2f..%5.2f  y %5.2f..%5.2f  z %5.2f..%5.2f" % (name, bone, tris, verts, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
    return 0


if __name__ == "__main__":
    sys.exit(main())

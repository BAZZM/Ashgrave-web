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


# name -> (builder, bone it is made for). The order is the order in the file.
PIECES = {
    "Sallet": (sallet, "head"),
    "GreatHelm": (great_helm, "head"),
    "KettleHat": (kettle_hat, "head"),
    "Mantle": (mantle, "chest"),
    "WardenMantle": (warden_mantle, "chest"),
    "Cloak": (cloak, "chest"),
    "CoalCage": (coal_cage, "hips"),
    "Heater": (heater, "handslot.l"),
    "TowerShield": (tower_shield, "handslot.l"),
    "Longsword": (longsword, "handslot.r"),
    "Brand0": (lambda: wardens_brand(0), "handslot.r"),
    "Brand1": (lambda: wardens_brand(1), "handslot.r"),
    "Brand2": (lambda: wardens_brand(2), "handslot.r"),
    "Billhook": (billhook, "handslot.r"),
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


def write_glb(path):
    o = Out()
    meshes, nodes, rows = [], [], []
    for name, (fn, bone) in PIECES.items():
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
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    rows = write_glb(out / "ashgrave.glb")
    (out / "_work").mkdir(exist_ok=True)
    write_sheet(out / "_work" / "ashgrave_swatches.png")  # a folder starting with _ is not imported (tools/import_assets.py)
    print("%-22s %8d B  %d pieces, %d triangles in all" % ("ashgrave.glb", (out / "ashgrave.glb").stat().st_size, len(rows), sum(r[2] for r in rows)))
    for name, bone, tris, verts, lo, hi in rows:
        print("  %-14s %-11s %4d triangles %4d vertices  x %5.2f..%5.2f  y %5.2f..%5.2f  z %5.2f..%5.2f" % (name, bone, tris, verts, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
    return 0


if __name__ == "__main__":
    sys.exit(main())

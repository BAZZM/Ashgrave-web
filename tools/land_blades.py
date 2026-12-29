#!/usr/bin/env python3
"""The land's own named weapons and bows, drawn in Blender (29 Dec; docs/GEAR_EFFECTS.md, "How a blade shows it").

A weapon that has a name is a thing of its own: one bold idea each, taken from what it is called, at its family's size
(hall_blades.py FAMILIES), so that a fight with it reads as it did. Written to models/wpn_<item>.glb, a row each in
models/weapons.json, and named for its item in models/mod_wear.json `weapons`. The bows and the throwing knife are here too:
their rows carry no entry in `weapons`, since a bow is held only while it is drawn (docs/RANGED.md, "How a bow looks").

    pip install bpy
    python3 tools/land_blades.py [--only rook_talons,heron_bow]
    python3 tools/parts/make/build.py --look OUT.png --yaws 0 --ortho 2.4 --cz .5 --gap .6 -- models/wpn_rook_talons.glb

Grip at the origin, blade along +Y, cutting edge toward +X (the scythe's blade toward +Z, as the halls'). Materials by name,
as hall_blades.py says; each item gives them colours of its own. A bow stands up along +Y with its back toward +Z and its string toward -Z
(as models/wpn_yumi.glb), its tips where overworld_shots.gd `_limb` puts the string's ends; the material `string` is the string at rest,
which the game leaves out while its own is being drawn.
"""
import json
import math
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hall_blades import FAMILIES, OUT, Model, _lin  # noqa: E402  (Blender comes in with it)

RANGED = json.loads((OUT.parent / "game/data/items.json").read_text())["ranged"]
pi, sin, cos = math.pi, math.sin, math.cos
BASE = {"steel": "AEB6C2", "edge": "F2F5FA", "steel_dark": "39404C", "leather": "5A4030", "cloth_bone": "D8CBA8", "iron_grey": "8A8F99",
        "iron_dark": "39404C", "ember": "FF9A3A", "blood_dark": "B3342A", "bone_ivory": "EFE7D2", "shadow": "14161F", "string": "EFE7D2"}


# ---------------------------------------------------------------- shapes

class Thing(Model):
    def blade(self, rows, thick, face="steel", edge="edge", back="steel", fb=0.16, fe=0.68, z=0.0, loop=False, grind=0.0):
        """A blade as a ladder of (back point, cutting point) pairs: two flats, a ground edge and a back, thinner where it is narrow.
        `fb` and `fe` are where the flats begin and end as shares of the width; with `grind` the edge is that wide all along."""
        most = max(math.dist(b, e) for b, e in rows)
        rings = []
        for b, e in rows:
            t = thick * 0.5 * min(1.0, 0.3 + math.dist(b, e) / most)
            wide = math.dist(b, e)
            f0, f1 = (min(0.4, grind * 0.45 / wide), max(0.5, 1 - grind / wide)) if grind and wide > 1e-6 else (fb, fe)
            at = lambda f: (b[0] + (e[0] - b[0]) * f, b[1] + (e[1] - b[1]) * f)
            rings.append([self._v(*b, z), self._v(*at(f0), z + t), self._v(*at(f1), z + t), self._v(*e, z), self._v(*at(f1), z - t), self._v(*at(f0), z - t)])
        mats = [back, face, edge, edge, face, back]
        n = len(rings)
        for i in range(n if loop else n - 1):
            q, w = rings[i], rings[(i + 1) % n]
            for k in range(6):
                j = (k + 1) % 6
                self._f([q[k], q[j], w[j], w[k]], mats[k])
        if not loop:
            self._f(rings[0], face)
            self._f(rings[-1], edge)

    def curl(self, pts, widths, thick, lean=0.5, **kw):
        """A blade along a bent line of (x, y): `lean` is how much of its width lies on the back's side (the left of travel)."""
        rows = []
        n = len(pts)
        for i, p in enumerate(pts):
            a, b = pts[max(i - 1, 0)], pts[min(i + 1, n - 1)]
            d = math.hypot(b[0] - a[0], b[1] - a[1])
            nx, ny = (b[1] - a[1]) / d, -(b[0] - a[0]) / d
            w = widths[i]
            rows.append(((p[0] - nx * w * lean, p[1] - ny * w * lean), (p[0] + nx * w * (1 - lean), p[1] + ny * w * (1 - lean))))
        self.blade(rows, thick, **kw)

    def ribbon(self, pts, width, mat, thick=0.012, tip=1.0):
        """A strip of paper or cloth along (x, y, z) points, its width across x."""
        rows = []
        for i, (x, y, z) in enumerate(pts):
            a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
            d = math.hypot(b[1] - a[1], b[2] - a[2]) or 1.0
            ny, nz = -(b[2] - a[2]) / d * thick * 0.5, (b[1] - a[1]) / d * thick * 0.5
            w = width * 0.5 * (1 + (tip - 1) * i / (len(pts) - 1))
            rows.append([self._v(x - w, y + ny, z + nz), self._v(x + w, y + ny, z + nz), self._v(x + w, y - ny, z - nz), self._v(x - w, y - ny, z - nz)])
        for q, w in zip(rows, rows[1:]):
            for k in range(4):
                j = (k + 1) % 4
                self._f([q[k], q[j], w[j], w[k]], mat)
        self._f(rows[0], mat)
        self._f(rows[-1], mat)

    def ring(self, x, y, z, r, thin, mat, across="z", seg=16, tube=6):
        """A round ring; `across` is the axis it is seen as a circle along."""
        put = {"z": lambda a, b: (x + a, y + b, z), "x": lambda a, b: (x, y + a, z + b), "y": lambda a, b: (x + a, y, z + b)}[across]
        self.pipe([put(r * cos(2 * pi * i / seg), r * sin(2 * pi * i / seg)) for i in range(seg)], thin, mat, tube, 1.0, True)

    def grip(self, y0, y1, r, wrap="cloth_bone", under="leather", turns=0):
        """A handle bound with cord."""
        n = turns or max(3, int((y1 - y0) / 0.06))
        self.tube(y0, y1, r, r, under, 8)
        for i in range(n):
            y = y0 + (y1 - y0) * (i + 0.5) / n
            self.tube(y - 0.014, y + 0.014, r * 1.17, r * 1.17, wrap, 8, cap=False)

    def bolt(self, pts, width, mat, thick):
        """A drawn line lying on both flats of a blade: straight strokes, narrowing to nothing."""
        n = len(pts) - 1
        rows = []
        for i, p in enumerate(pts):
            a, b = pts[max(i - 1, 0)], pts[min(i + 1, n)]
            d = math.hypot(b[0] - a[0], b[1] - a[1])
            w = width * (1 - 0.85 * i / n) * 0.5
            nx, ny = (b[1] - a[1]) / d * w, -(b[0] - a[0]) / d * w
            rows.append(((p[0] - nx, p[1] - ny), (p[0] + nx, p[1] + ny)))
        self.blade(rows, thick, mat, mat, mat, 0.2, 0.8)


def soft(keys, n):
    """A smooth line through `keys` (tuples of any length), n + 1 points (Catmull-Rom)."""
    out = []
    for i in range(n + 1):
        t = i / n * (len(keys) - 1)
        k = min(int(t), len(keys) - 2)
        f = t - k
        p = [keys[max(k - 1, 0)], keys[k], keys[k + 1], keys[min(k + 2, len(keys) - 1)]]
        out.append(tuple(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3) for a, b, c, d in zip(*p)))
    return out


def sides(back, edge, y0=0.0):
    """The ladder of a straight blade from its two outlines, each a list of (y, x) read straight from key to key."""
    def at(keys, y):
        for (a, x0), (b, x1) in zip(keys, keys[1:]):
            if y <= b:
                return x0 + (x1 - x0) * (y - a) / max(b - a, 1e-6)
        return keys[-1][1]
    ys = sorted({k[0] for k in back} | {k[0] for k in edge})
    return [((at(back, y), y + y0), (at(edge, y), y + y0)) for y in ys]


# ---------------------------------------------------------------- the blades

def wardens_brand(m):
    """A branding iron made a sword: before the point the blade opens in a ring, and the warden's mark glows in it."""
    m.grip(-0.24, 0.0, 0.025, "blood_dark")
    m.tube(-0.29, -0.24, 0.034, 0.030, "iron_dark", 8)
    # The guard: a firebar, its ends turned up.
    m.pipe(soft([(-0.17, 0.065, 0), (-0.13, 0.012, 0), (0, 0.0, 0), (0.13, 0.012, 0), (0.17, 0.065, 0)], 10), [0.014, 0.017, 0.02, 0.021, 0.022, 0.024, 0.022, 0.021, 0.02, 0.017, 0.014], "iron_dark", 7)
    m.blade(sides([(0, -0.066), (0.40, -0.052), (0.74, -0.050), (0.80, -0.062)], [(0, 0.066), (0.40, 0.052), (0.74, 0.050), (0.80, 0.062)], 0.02), 0.03, "steel", "edge", "edge", 0.24, 0.76)
    m.blade(sides([(0, -0.016), (0.62, -0.012), (0.70, -0.002)], [(0, 0.016), (0.62, 0.012), (0.70, 0.002)], 0.04), 0.042, "ember", "ember", "ember")
    c, r0, r1 = 0.925, 0.082, 0.140
    m.blade([((r0 * cos(a), c + r0 * sin(a)), (r1 * cos(a), c + r1 * sin(a))) for a in [2 * pi * i / 24 for i in range(24)]], 0.032, "steel", "edge", "steel_dark", 0.2, 0.62, loop=True)
    m.ball(0, c, 0, 0.052, "ember", (1, 1, 0.42), 3)  # the coal it holds, on a bar across the ring
    m.pipe([(0, c - 0.09, 0), (0, c + 0.09, 0)], 0.013, "iron_dark", 6)
    m.blade(sides([(0, -0.062), (0.10, -0.040), (0.185, -0.004)], [(0, 0.062), (0.10, 0.040), (0.185, 0.004)], c + 0.120), 0.03, "steel", "edge", "edge", 0.24, 0.76)
    return 1.23, 0.29


def frostbite_pair(m):
    """A blade that has hung from a gutter all winter: icicles along its cutting edge, and rime on the guard."""
    m.grip(-0.17, 0.0, 0.023, "bone_ivory", "leather")
    m.ball(0, -0.185, 0, 0.034, "iron_grey", (1, 0.8, 1))
    for x, y, r in ((0, 0.012, 0.050), (-0.062, 0.018, 0.036), (0.066, 0.016, 0.040), (0.108, 0.005, 0.024), (-0.100, 0.006, 0.022)):
        m.ball(x, y, 0, r, "bone_ivory", (1, 0.8, 0.85))
    back = [(y, x) for y, x in soft([(0, -0.040), (0.25, -0.048), (0.50, -0.036), (0.70, -0.004), (0.80, 0.040)], 10)]
    edge = [(y, x) for y, x in soft([(0, 0.046), (0.25, 0.044), (0.50, 0.050), (0.70, 0.058), (0.80, 0.046)], 10)]
    m.blade(sides(back, edge, 0.03), 0.034, "steel", "edge", "steel_dark", 0.16, 0.66)
    for y, out, long, w in ((0.055, 0.090, 0.250, 0.062), (0.245, 0.098, 0.285, 0.064), (0.450, 0.092, 0.225, 0.054)):  # hanging toward the point
        m.curl(soft([(0.015, y), (0.050 + out * 0.45, y + 0.060), (0.050 + out * 0.80, y + long * 0.60), (0.050 + out * 0.86, y + long)], 7), [w * (1 - (i / 7) ** 1.7) + 0.003 for i in range(8)], 0.036, 0.5, back="steel", fb=0.2, fe=0.55)
    return 0.83, 0.215


def stormcleaver(m):
    """A broad cleaver that was struck: the lightning's notch in its back, and the bolt still running down to the guard."""
    m.grip(-0.42, 0.0, 0.029, "cloth_bone", "leather")
    m.tube(-0.475, -0.42, 0.028, 0.042, "iron_grey", 8)
    for x, y, r in ((0, 0.018, 0.074), (-0.098, 0.022, 0.056), (0.102, 0.022, 0.060), (0.182, 0.008, 0.040), (-0.172, 0.008, 0.036)):  # a storm cloud
        m.ball(x, y, 0, r, "iron_dark", (1, 0.86, 0.72))
    back = [(0, -0.110), (0.78, -0.150), (0.83, -0.050), (0.875, -0.082), (0.955, 0.030), (1.00, -0.158), (1.40, -0.172), (1.50, -0.150)]
    edge = [(0, 0.085), (0.12, 0.120)] + [(y, x) for y, x in soft([(0.30, 0.150), (0.7, 0.182), (1.1, 0.200), (1.45, 0.196)], 6)] + [(1.60, 0.150)]
    back.append((1.60, -0.090))
    m.blade(sides(back, edge, 0.05), 0.040, "steel", "edge", "steel_dark", grind=0.082)
    m.bolt([(0.040, 0.990), (-0.066, 0.74), (0.056, 0.69), (-0.050, 0.43), (0.052, 0.385), (-0.010, 0.12)], 0.074, "ember", 0.056)
    return 1.65, 0.475


def gravecutter(m):
    """A peat-cutter's spade made a sword: the tee handle, the tread for a boot, the long square blade and its one wing."""
    m.grip(-0.21, 0.0, 0.024, "cloth_bone", "leather")
    m.pipe([(-0.090, -0.225, 0), (-0.045, -0.232, 0), (0, -0.235, 0), (0.045, -0.232, 0), (0.090, -0.225, 0)], [0.024, 0.026, 0.028, 0.026, 0.024], "leather", 8)
    m.tube(0.0, 0.17, 0.033, 0.040, "iron_dark", 8)
    m.blade([((-0.165, 0.075), (-0.165, 0.040)), ((-0.150, 0.085), (-0.150, 0.030)), ((0.0, 0.085), (0.0, 0.030))], 0.05, "iron_dark", "iron_dark", "iron_dark", 0.25, 0.75)  # the tread
    m.blade(sides([(0, -0.030), (0.07, -0.082), (1.05, -0.074), (1.085, -0.070)], [(0, 0.030), (0.07, 0.082), (1.05, 0.074), (1.085, 0.066)], 0.13), 0.030, "steel", "edge", "edge", 0.18, 0.82)
    # The wing: what cuts the turf's other side, standing out at the foot of the blade.
    m.blade([((0.060, 0.915), (0.060, 1.212)), ((0.120, 0.965), (0.120, 1.216)), ((0.180, 1.045), (0.180, 1.222)), ((0.222, 1.135), (0.222, 1.230))], 0.026, "steel", "edge", "steel_dark", 0.14, 0.62)
    m.blade(sides([(0, -0.018), (0.55, -0.014), (0.62, -0.002)], [(0, 0.018), (0.55, 0.014), (0.62, 0.002)], 0.24), 0.042, "ember", "ember", "ember")
    return 1.23, 0.26


def oathkeeper(m):
    """A ring at its foot, cord round its hilt, and the oath itself tied to the guard, sealed in red."""
    m.grip(-0.21, 0.0, 0.024, "cloth_bone", "iron_dark", 5)
    m.ring(0, -0.262, 0, 0.050, 0.0145, "iron_grey", "z", 16, 6)
    m.blade(sides([(0, -0.118), (0.022, -0.132), (0.046, -0.118)], [(0, 0.118), (0.022, 0.132), (0.046, 0.118)], -0.005), 0.062, "iron_grey", "iron_grey", "iron_grey")
    m.blade(sides([(0, -0.084), (0.13, -0.084), (0.17, -0.066), (0.90, -0.054), (1.07, -0.034), (1.19, -0.003)], [(0, 0.084), (0.13, 0.084), (0.17, 0.066), (0.90, 0.054), (1.07, 0.034), (1.19, 0.003)], 0.04),
            0.034, "steel", "edge", "edge", 0.26, 0.74)
    for x in (-0.022, 0.022):  # two grooves
        m.blade(sides([(0, x - 0.008), (0.66, x - 0.006), (0.72, x - 0.001)], [(0, x + 0.008), (0.66, x + 0.006), (0.72, x + 0.001)], 0.10), 0.042, "steel_dark", "steel_dark", "steel_dark")
    m.ring(0, 0.075, 0, 0.092, 0.012, "blood_dark", "y", 12, 5)  # the cord it hangs by
    m.ribbon([(0.110, 0.070, 0.030), (0.150, 0.010, 0.050), (0.172, -0.070, 0.042), (0.178, -0.160, 0.058), (0.196, -0.250, 0.048), (0.206, -0.330, 0.068)], 0.092, "bone_ivory", 0.012)
    m.ball(0.186, -0.235, 0.062, 0.034, "blood_dark", (1, 1, 0.5))
    m.ball(0.112, 0.072, 0.030, 0.026, "blood_dark")
    return 1.23, 0.327


def rook_talons(m):
    """A rook's foot: a scaled shank, three long hooked claws ahead and one behind."""
    m.tube(-0.17, 0.12, 0.022, 0.024, "iron_dark", 8)
    for i in range(6):  # the shank's scales
        y = -0.15 + i * 0.045
        m.tube(y, y + 0.032, 0.029, 0.023, "leather", 8)
    m.ball(0, 0.15, 0, 0.054, "iron_dark", (1.05, 0.9, 0.8))
    m.ball(0, -0.178, 0, 0.032, "iron_dark")
    toes = [([(0.005, 0.15), (0.012, 0.27), (0.000, 0.36)], 0.0), ([(-0.03, 0.15), (-0.095, 0.24), (-0.120, 0.33)], 0.0), ([(0.03, 0.15), (0.105, 0.21), (0.140, 0.29)], 0.0)]
    ends = [[(0.000, 0.33), (-0.022, 0.50), (0.010, 0.68), (0.110, 0.815)], [(-0.120, 0.30), (-0.158, 0.44), (-0.135, 0.59), (-0.040, 0.70)], [(0.140, 0.26), (0.150, 0.38), (0.195, 0.49), (0.290, 0.565)]]
    for (toe, _), claw in zip(toes, ends):
        m.pipe([(x, y, 0) for x, y in soft(toe, 5)], [0.036, 0.031, 0.028, 0.031, 0.036, 0.024], "iron_dark", 7)
        line = soft(claw, 10)
        m.curl(line, [0.066 * (1 - (i / 10) ** 2.0) + 0.004 for i in range(11)], 0.036, 0.5, back="steel_dark", fb=0.2, fe=0.62)
    m.curl(soft([(-0.03, 0.13), (-0.095, 0.105), (-0.140, 0.045), (-0.130, -0.030)], 7), [0.046, 0.046, 0.043, 0.038, 0.030, 0.021, 0.012, 0.003], 0.032, 0.5, back="steel_dark")
    return 0.83, 0.21


def choir_needles(m):
    """A tuning fork, both tines drawn out to needles; the note is still in it."""
    m.grip(-0.17, 0.0, 0.021, "cloth_bone", "iron_dark")
    m.ball(0, -0.19, 0, 0.033, "iron_grey")
    m.tube(0.0, 0.022, 0.042, 0.050, "iron_grey", 10)
    m.tube(0.022, 0.110, 0.026, 0.021, "steel", 8)
    u = [(-0.066, 0.25, 0), (-0.064, 0.19, 0), (-0.046, 0.140, 0), (0, 0.118, 0), (0.046, 0.140, 0), (0.064, 0.19, 0), (0.066, 0.25, 0)]
    m.pipe(soft(u, 14), 0.027, "steel", 8)
    for s, top in ((-1, 0.83), (1, 0.775)):
        m.pipe([(s * 0.066, 0.24, 0), (s * 0.066, 0.44, 0), (s * 0.065, 0.60, 0), (s * 0.052, top, 0)], [0.027, 0.025, 0.021, 0.001], ["steel", "edge", "edge", "steel", "steel", "edge", "edge", "steel"], 8)
        m.tube(0.27, 0.292, 0.034, 0.034, "iron_grey", 8, s * 0.066)
    m.ball(0, 0.285, 0, 0.026, "ember")  # the note, held between them
    m.pipe([(-0.066, 0.285, 0), (0, 0.285, 0), (0.066, 0.285, 0)], [0.007, 0.007, 0.007], "ember", 5)
    return 0.83, 0.223


def barrow_cleaver(m):
    """What a field thrall had to hand: a ploughshare for a blade, and the barrow's wheel for a guard."""
    m.grip(-0.42, 0.0, 0.029, "cloth_bone", "leather")
    m.tube(-0.47, -0.42, 0.036, 0.034, "iron_dark", 8)
    c = 0.17
    m.tube(0.0, 0.32, 0.032, 0.032, "leather", 8)
    m.ring(0, c, 0, 0.158, 0.026, "leather", "z", 20, 6)
    m.ring(0, c, 0, 0.185, 0.013, "iron_dark", "z", 20, 5)
    for i in range(6):
        a = pi / 6 + i * pi / 3
        m.pipe([(0.03 * cos(a), c + 0.03 * sin(a), 0), (0.155 * cos(a), c + 0.155 * sin(a), 0)], 0.0155, "leather", 6)
    m.turn = lambda x, y, z: (x, c + z, y)
    m.tube(-0.050, 0.050, 0.046, 0.046, "iron_dark", 10)
    m.turn = None
    back = [(y, x) for y, x in soft([(0, -0.060), (0.35, -0.092), (0.8, -0.092), (1.12, -0.050), (1.30, 0.045)], 12)]
    edge = [(y, x) for y, x in soft([(0, 0.060), (0.12, 0.150), (0.38, 0.235), (0.66, 0.232), (1.0, 0.162), (1.30, 0.053)], 14)]
    m.blade(sides(back, edge, 0.345), 0.044, "steel", "edge", "steel_dark", 0.12, 0.66)
    for y in (0.47, 0.60):  # the share's two bolts
        m.turn = lambda x, y_, z, y=y: (x - 0.01, y + z, y_)
        m.tube(-0.032, 0.032, 0.024, 0.024, "iron_dark", 8)
        m.turn = None
    return 1.65, 0.47


def ashen_headsman(m):
    """The executioner's blade: straight, flat across the end, burnt dark, and not yet cold inside."""
    m.grip(-0.42, 0.0, 0.029, "blood_dark", "iron_dark")
    m.ball(0, -0.455, 0, 0.050, "iron_dark", (1, 0.85, 1))
    m.pipe([(-0.235, 0.0, 0), (-0.15, 0.012, 0), (0, 0.012, 0), (0.15, 0.012, 0), (0.235, 0.0, 0)], [0.033, 0.025, 0.029, 0.025, 0.033], "iron_dark", 8)
    m.blade(sides([(0, -0.118), (0.10, -0.130), (1.48, -0.152), (1.57, -0.146), (1.605, -0.110)], [(0, 0.118), (0.10, 0.130), (1.48, 0.152), (1.57, 0.146), (1.605, 0.110)], 0.045), 0.042, "steel_dark", "edge", "edge", 0.15, 0.85)
    t = 0.058
    main = [(0.004, 0.07), (-0.020, 0.30), (0.026, 0.52), (-0.016, 0.76), (0.022, 1.00), (-0.010, 1.22), (0.010, 1.44)]
    m.bolt(main, 0.046, "ember", t)
    for at, to, w in (((0.020, 0.50), [(0.062, 0.62), (0.058, 0.74)], 0.026), ((-0.016, 0.74), [(-0.066, 0.86), (-0.062, 1.00)], 0.026), ((0.020, 0.98), [(0.074, 1.09), (0.070, 1.22)], 0.022), ((-0.016, 0.28), [(-0.060, 0.39), (-0.056, 0.50)], 0.026)):
        m.bolt([at, *to], w, "ember", t - 0.006)
    return 1.65, 0.50


def crow_moon(m):
    """A new moon on a pole, and the crow that has come to sit where they join."""
    length, width, butt, top, thick = FAMILIES["scythe"]
    m.tube(-butt, top, 0.024, 0.021, "leather", 8)
    for y in (-butt, -0.36, 0.42, top - 0.12):
        m.tube(y, y + 0.032, 0.031, 0.031, "iron_grey", 8)
    for y in (-0.24, 0.3):
        for i in range(3):
            m.tube(y + i * 0.04, y + i * 0.04 + 0.026, 0.029, 0.029, "cloth_bone", 8, cap=False)
    m.tube(-butt - 0.07, -butt, 0.008, 0.031, "iron_dark", 8)
    m.turn = lambda x, y, z: (z, y, x)
    # The moon: two arcs through the same two horns, one behind the pole and one ahead, (z, y).
    p0, p1, n = (-0.200, 0.745), (0.948, 0.640), 28
    w = math.dist(p0, p1)
    ux, uy = (p1[0] - p0[0]) / w, (p1[1] - p0[1]) / w

    def arc(high, t):  # a circle's arc over the line between the horns, `high` at its top
        r = (w * w / 4 + high * high) / (2 * high)
        most = math.atan2(w / 2, r - high) if high < r else pi - math.asin(w / 2 / r)
        a = most * (2 * t - 1)
        along, up = w / 2 + r * sin(a), r * cos(a) - r + high
        return p0[0] + ux * along - uy * up, p0[1] + uy * along + ux * up
    rows = [(arc(0.425, i / n), arc(0.205, i / n)) for i in range(n + 1)]
    for k in (0, -1):  # the horns: not quite nothing, so that the ends are closed
        z, y = rows[k][0]
        rows[k] = ((z, y + 0.003), (z, y - 0.003))
    m.blade(rows, 0.036, "steel", "edge", "edge", 0.13, 0.68)
    m.turn = None
    point = (0.0, rows[-1][0][1], rows[-1][0][0])
    # The crow, looking down the blade.
    y = top + 0.085
    m.tube(top - 0.02, top + 0.02, 0.026, 0.03, "iron_grey", 8)
    m.pipe([(0, y + 0.040, -0.170), (0, y + 0.065, -0.085), (0, y + 0.075, 0.0), (0, y + 0.100, 0.055), (0, y + 0.140, 0.080)], [0.030, 0.062, 0.076, 0.060, 0.036], "shadow", 10)
    m.ball(0, y + 0.165, 0.092, 0.056, "shadow", (0.92, 0.95, 1.05))
    m.pipe([(0, y + 0.165, 0.130), (0, y + 0.160, 0.185), (0, y + 0.138, 0.232)], [0.026, 0.019, 0.002], "iron_grey", 6)
    m.ribbon([(0, y + 0.050, -0.130), (0, y + 0.020, -0.215), (0, y - 0.005, -0.300)], 0.052, "shadow", 0.024, 1.6)
    for s in (-1, 1):
        m.pipe([(s * 0.050, y + 0.105, 0.040), (s * 0.072, y + 0.080, -0.040), (s * 0.050, y + 0.045, -0.140), (s * 0.026, y + 0.030, -0.225)], [0.024, 0.044, 0.034, 0.004], "iron_dark", 7, 0.5)
        m.ball(s * 0.046, y + 0.176, 0.112, 0.013, "ember", fine=1)
        m.pipe([(s * 0.026, y + 0.03, 0.0), (s * 0.024, y - 0.055, 0.006)], 0.010, "iron_grey", 5)
    return top + 0.10, butt + 0.07, point, (0.0, top, 0.0)


def iron_longsword(m):
    """The first one: a plain straight blade, a bar for a guard, a wheel for a weight. Somebody made it properly."""
    m.grip(-0.21, 0.0, 0.024, "cloth_bone", "leather", 4)
    m.turn = lambda x, y, z: (x, -0.245 + z, y)
    m.tube(-0.022, 0.022, 0.044, 0.044, "iron_grey", 14)
    m.tube(-0.030, 0.030, 0.020, 0.020, "iron_dark", 8)
    m.turn = None
    m.pipe([(-0.150, 0.004, 0), (-0.09, 0.012, 0), (0, 0.014, 0), (0.09, 0.012, 0), (0.150, 0.004, 0)], [0.022, 0.018, 0.022, 0.018, 0.022], "iron_dark", 8)
    k = [(0, 0.064), (0.55, 0.058), (0.92, 0.050), (1.03, 0.038), (1.12, 0.018), (1.155, 0.003)]
    m.blade(sides([(y, -x) for y, x in k], k, 0.03), 0.032, "steel", "edge", "edge", 0.24, 0.76)
    m.blade(sides([(0, -0.013), (0.60, -0.010), (0.70, -0.001)], [(0, 0.013), (0.60, 0.010), (0.70, 0.001)], 0.05), 0.040, "steel_dark", "steel_dark", "steel_dark")
    return 1.19, 0.29


def twin_fangs(m):
    """A dog's tooth, large: thick at the root, one clean curve to the point, set in a gum of red cord."""
    m.grip(-0.17, 0.0, 0.023, "cloth_bone", "leather", 4)
    m.tube(-0.205, -0.17, 0.026, 0.032, "iron_dark", 8)
    m.pipe([(-0.066, 0.016, 0), (-0.02, 0.006, 0), (0.03, 0.006, 0), (0.078, 0.016, 0)], [0.022, 0.028, 0.028, 0.022], "blood_dark", 8)
    line = soft([(0.000, 0.02), (-0.030, 0.22), (-0.022, 0.44), (0.030, 0.63), (0.118, 0.79)], 16)
    m.curl(line, [0.132 * (1 - (i / 16) ** 1.9) + 0.004 for i in range(17)], 0.048, 0.5, back="steel_dark", fb=0.18, fe=0.62)
    m.curl([(x - 0.012, y) for x, y in line[1:11]], [0.026 * (1 - i / 9) + 0.003 for i in range(10)], 0.060, 0.5, face="steel_dark", edge="steel_dark", back="steel_dark")
    return 0.80, 0.205


def pyre_greatsword(m):
    """The pyre itself: a faggot of logs roped at the hilt, alight, and the blade is the flame's two tongues."""
    m.grip(-0.42, 0.0, 0.029, "blood_dark", "leather")
    m.tube(-0.475, -0.42, 0.024, 0.040, "iron_dark", 8)
    for i in range(6):  # logs, on end, leaning out
        a = 2 * pi * i / 6 + 0.3
        x, z = cos(a), sin(a)
        m.pipe([(0.060 * x, -0.02, 0.040 * z), (0.115 * x, 0.200 + 0.02 * (i % 2), 0.062 * z)], [0.036, 0.040], "leather", 7)
        m.pipe([(0.1135 * x, 0.194 + 0.02 * (i % 2), 0.0615 * z), (0.1165 * x, 0.212 + 0.02 * (i % 2), 0.0625 * z)], [0.030, 0.030], "cloth_bone", 7)
    m.pipe([(0.128 * cos(a), 0.085, 0.092 * sin(a)) for a in [2 * pi * k / 14 for k in range(14)]], 0.017, "cloth_bone", 5, 1.0, True)
    big = soft([(0.030, 0.14), (0.045, 0.42), (-0.030, 0.74), (0.020, 1.08), (0.075, 1.36), (0.030, 1.645)], 26)
    m.curl(big, [0.205 * (0.70 + 0.42 * sin(pi * min(i / 26 * 1.35, 1.0))) * (1 - (i / 26) ** 2.4) + 0.004 for i in range(27)], 0.046, 0.5, face="steel", edge="edge", back="edge", fb=0.22, fe=0.74)
    small = soft([(-0.075, 0.16), (-0.150, 0.40), (-0.190, 0.60), (-0.145, 0.80), (-0.175, 0.98)], 14)
    m.curl(small, [0.098 * (1 - (i / 14) ** 2.2) + 0.004 for i in range(15)], 0.036, 0.5, face="steel", edge="edge", back="edge", fb=0.24, fe=0.72, z=0.004)
    m.curl(big[1:17], [0.066 * (1 - (i / 15) ** 1.5) + 0.004 for i in range(16)], 0.062, 0.5, face="ember", edge="ember", back="ember")
    m.ball(0, 0.20, 0, 0.082, "ember", (1.0, 0.7, 0.72))
    return 1.65, 0.475


def ballad_breaker(m):
    """A lute-player's plectrum as long as a man, for use on the lute-player. It still has three strings, one of them broken."""
    m.grip(-0.42, 0.0, 0.029, "blood_dark", "iron_dark")
    m.ball(0, -0.45, 0, 0.044, "bone_ivory", (1, 0.8, 1))
    m.tube(-0.005, 0.05, 0.062, 0.048, "iron_grey", 10)
    k = soft([(0, 0.050), (0.35, 0.056), (0.75, 0.080), (1.10, 0.128), (1.38, 0.196), (1.53, 0.252)], 16)
    ys = [(y, x) for y, x in k]
    m.blade(sides([(y, -x) for y, x in ys] + [(1.565, -0.215), (1.60, -0.10)], ys + [(1.565, 0.215), (1.60, 0.10)], 0.05), 0.046, "steel", "edge", "edge", 0.13, 0.87)
    # The tuning head, set across the hilt end: two pegs a side.
    for s in (-1, 1):
        for y in (0.105, 0.205):
            m.pipe([(0, y, 0), (s * 0.095, y + 0.006, 0)], [0.012, 0.014], "iron_dark", 6)
            m.ball(s * 0.122, y + 0.008, 0, 0.031, "bone_ivory", (1.15, 0.8, 0.55))
    m.tube(0.06, 0.25, 0.040, 0.034, "iron_dark", 8)
    m.blade([((-0.105, 1.200), (-0.105, 1.235)), ((0.105, 1.200), (0.105, 1.235))], 0.078, "iron_dark", "iron_dark", "iron_dark")  # the bridge
    for z in (0.036, -0.036):
        for x0, x1 in ((-0.020, -0.075), (0.0, 0.0)):
            m.pipe([(x0, 0.22, z), (x1, 1.22, z)], 0.0075, "ember", 5)
        m.pipe(soft([(0.020, 0.22, z), (0.040, 0.60, z), (0.052, 0.72, z * 1.2), (0.105, 0.80, z * 1.7), (0.165, 0.765, z * 2.0), (0.172, 0.690, z * 1.8), (0.128, 0.675, z * 1.5)], 16), 0.0075, "ember", 5)
        m.pipe(soft([(0.075, 1.22, z), (0.066, 1.08, z * 1.2), (0.100, 1.01, z * 1.7), (0.150, 1.03, z * 1.9)], 8), 0.0075, "ember", 5)
    return 1.65, 0.485


# ---------------------------------------------------------------- the bows and the knife (drawn with the back toward -Z; `bow` turns them)

def tips(item):
    return RANGED[item].get("limbs", [0.82, 0.82])


def limb(t, side, long, bow=0.16, out=0.0):
    """A point of a limb, from the grip (0) to where the string is tied (1): overworld_shots.gd `_limb`; `out` bends it on its way."""
    return (0.0, side * long * t, -bow * sin(t * pi * 0.8) + (0.3 + (bow - 0.16) * sin(pi * 0.8)) * t * t + out * sin(t * pi * 2) * 0.5)


def string(m, up, down):
    m.pipe([limb(1, 1, up), limb(1, -1, down)], 0.006, "string", 4)


HAND = -0.045  # how far ahead of the string's line the grip stands: where the limbs are as they leave the hand


def limbs(m, item, r0, r1, mats, n=12):
    for side, long in zip((1, -1), tips(item)):
        t0 = 0.095 / long
        pts = [(0, side * 0.03, HAND)] + [limb(t0 + (1 - t0) * i / n, side, long) for i in range(n + 1)]
        m.pipe(pts, [r0] + [r0 + (r1 - r0) * i / n for i in range(n + 1)], mats, 8)


def hand(m, wrap, under, r=0.034, long=0.10):
    m.tube(-long, long, r, r, under, 8, 0, HAND)
    for i in range(5):
        y = -long + long * 2 * (i + 0.5) / 5
        m.tube(y - 0.0125, y + 0.0125, r * 1.16, r * 1.16, wrap, 8, 0, HAND)


def reed_bow(m):
    """Three reeds and some string, and one of them still has its bulrush."""
    up, down = tips("reed_bow")
    n = 10
    for k, (dx, dz) in enumerate(((0.020, 0.0), (-0.020, 0.0), (0.0, -0.030))):
        pts = [limb(i / n, 1, up) for i in range(n, 1, -1)] + [(0, 0.05, HAND), (0, 0, HAND), (0, -0.05, HAND)] + [limb(i / n, -1, down) for i in range(2, n + 1)]
        f = lambda i: 1 - (abs(i - n) / n) ** 2 * 0.75  # drawn together at the ends
        m.pipe([(p[0] + dx * f(i), p[1], p[2] + dz * f(i)) for i, p in enumerate(pts)], [0.0215 - 0.006 * abs(i - n) / n for i in range(len(pts))], ["iron_grey", "iron_dark", "iron_grey"][k], 6)
    for t in (0.42, 0.78):
        for side, long in ((1, up), (-1, down)):
            p = limb(t, side, long)
            q = limb(t + 0.05, side, long)
            r = 0.050 - 0.016 * t
            m.pipe([p, q], r, "cloth_bone", 8)
    hand(m, "cloth_bone", "leather", 0.044, 0.085)
    a = limb(1, 1, up)
    m.pipe([a, (0, a[1] + 0.05, a[2] + 0.015), (0, a[1] + 0.09, a[2] + 0.022)], 0.010, "iron_grey", 5)  # the bulrush
    m.pipe([(0, a[1] + 0.075, a[2] + 0.019), (0, a[1] + 0.095, a[2] + 0.022), (0, a[1] + 0.185, a[2] + 0.030), (0, a[1] + 0.205, a[2] + 0.031)], [0.012, 0.032, 0.032, 0.012], "leather", 8)
    m.pipe([(0, a[1] + 0.20, a[2] + 0.031), (0, a[1] + 0.25, a[2] + 0.034)], [0.007, 0.002], "iron_grey", 4)
    b = limb(0.80, 1, up)
    _leaf(m, b, (0, b[1] + 0.13, b[2] - 0.15), "iron_dark")
    string(m, up, down)
    return up, down


def _leaf(m, a, b, mat):
    mid = tuple((p + q) / 2 for p, q in zip(a, b))
    m.pipe([a, (mid[0], mid[1] + 0.025, mid[2]), b], [0.008, 0.024, 0.002], mat, 6, 0.45)


def hunters_bow(m):
    """Yew, with a stag's tines for the nocks."""
    up, down = tips("hunters_bow")
    limbs(m, "hunters_bow", 0.043, 0.022, ["leather", "leather", "cloth_bone", "cloth_bone", "cloth_bone", "leather", "leather", "leather"])
    hand(m, "blood_dark", "iron_dark", 0.045)
    for side, long in ((1, up), (-1, down)):
        x, y, z = limb(1, side, long)
        _, yb, zb = limb(0.90, side, long)
        m.pipe([(0, yb, zb), (0, y - side * 0.02, z - 0.012), (0, y + side * 0.055, z + 0.010), (0, y + side * 0.130, z - 0.030), (0, y + side * 0.170, z - 0.105)], [0.029, 0.030, 0.027, 0.018, 0.003], "bone_ivory", 7)
        m.pipe([(0, y + side * 0.050, z + 0.006), (0, y + side * 0.110, z + 0.055)], [0.018, 0.003], "bone_ivory", 6)
        for t in (0.30, 0.86):
            m.pipe([limb(t, side, long), limb(t + 0.045, side, long)], 0.047 - 0.018 * t, "blood_dark", 8)
    string(m, up, down)
    return up, down


def _crow(m, x, y, z, k, turn=1):
    """A crow's head looking toward -Z; `turn` -1 is upside down."""
    m.ball(x, y, z, 0.056 * k, "shadow", (0.85, 0.95, 1.1))
    m.pipe([(x, y - turn * 0.006 * k, z - 0.040 * k), (x, y - turn * 0.012 * k, z - 0.115 * k), (x, y - turn * 0.046 * k, z - 0.178 * k)], [0.033 * k, 0.024 * k, 0.002], "iron_grey", 7)
    for s in (-1, 1):
        m.ball(x + s * 0.043 * k, y + turn * 0.010 * k, z - 0.020 * k, 0.014 * k, "ember", fine=1)


def three_crow_bow(m):
    """Black wood grown into three crows: one at either end, and one that sits over the hand and watches the arrow go."""
    up, down = tips("three_crow_bow")
    limbs(m, "three_crow_bow", 0.045, 0.026, "shadow")
    for side, long in ((1, up), (-1, down)):
        for t, w in ((0.34, 0.16), (0.52, 0.15), (0.70, 0.125)):  # feathers, laid back along the limb
            a, b = limb(t, side, long), limb(t + 0.16, side, long)
            m.pipe(soft([a, (0, a[1] * 0.6 + b[1] * 0.4, a[2] * 0.6 + b[2] * 0.4 + 0.046), (0, b[1], b[2] + 0.082)], 5), [0.020, 0.031, 0.034, 0.029, 0.018, 0.002], "iron_dark", 6, 0.45)
        x, y, z = limb(1, side, long)
        m.pipe([limb(0.90, side, long), (0, y + side * 0.018, z - 0.004)], [0.034, 0.050], "shadow", 8)
        _crow(m, 0, y + side * 0.040, z - 0.012, 1.18, side)
    _crow(m, 0, 0.185, -0.135, 0.95)
    m.pipe([limb(0.12, 1, up), (0, 0.175, -0.110)], [0.045, 0.040], "shadow", 8)
    hand(m, "blood_dark", "iron_dark", 0.046, 0.085)
    string(m, up, down)
    return up, down


def bell_bow(m):
    """The ringer's own rope for a grip, striped as a sally is, and a bell on the lower end that knows when to be quiet."""
    up, down = tips("bell_bow")
    limbs(m, "bell_bow", 0.042, 0.024, "leather")
    n = 6
    for i in range(n):  # the sally
        y0, y1 = -0.135 + 0.27 * i / n, -0.135 + 0.27 * (i + 1) / n
        w = lambda y: 0.047 + 0.022 * cos(y / 0.135 * pi / 2)
        m.tube(y0, y1, w(y0), w(y1), ("blood_dark", "bone_ivory", "steel_dark")[i % 3], 10, 0, HAND, i in (0, n - 1))
    for side, long in ((1, up), (-1, down)):
        for t in (0.42, 0.93):
            m.pipe([limb(t, side, long), limb(t + 0.05, side, long)], 0.048 - 0.014 * t, "iron_grey", 8)
        x, y, z = limb(1, side, long)
        m.pipe([(0, y - side * 0.02, z - 0.005), (0, y + side * 0.05, z - 0.01), (0, y + side * 0.075, z - 0.055), (0, y + side * 0.045, z - 0.085)], [0.022, 0.018, 0.015, 0.011], "iron_grey", 7)
    x, y, z = limb(1, -1, down)
    y -= 0.075
    m.ring(0, y - 0.022, z - 0.055, 0.022, 0.0075, "iron_dark", "z", 10, 5)
    for (y0, r0), (y1, r1), c in (((-0.040, 0.020), (-0.052, 0.050), "iron_grey"), ((-0.052, 0.050), (-0.085, 0.062), "iron_grey"), ((-0.085, 0.062), (-0.150, 0.070), "iron_grey"), ((-0.150, 0.075), (-0.166, 0.076), "iron_dark"), ((-0.166, 0.072), (-0.205, 0.100), "iron_grey")):
        m.tube(y + y1, y + y0, r1, r0, c, 14, 0, z - 0.055)
    m.ball(0, y - 0.215, z - 0.055, 0.030, "iron_dark")
    string(m, up, down)
    return up, down + 0.31


def lantern_bow(m):
    """Red lacquer, black caps, and a paper lantern on the lower end that is lit whether it is dark or not."""
    up, down = tips("lantern_bow")
    limbs(m, "lantern_bow", 0.046, 0.024, "blood_dark")
    hand(m, "cloth_bone", "iron_dark", 0.047)
    for side, long in ((1, up), (-1, down)):
        for t in (0.17, 0.55, 0.90):
            m.pipe([limb(t, side, long), limb(t + 0.045, side, long)], 0.053 - 0.021 * t, "iron_dark", 8)
        x, y, z = limb(1, side, long)
        m.pipe([(0, y - side * 0.03, z - 0.005), (0, y + side * 0.050, z), (0, y + side * 0.090, z - 0.055), (0, y + side * 0.060, z - 0.105)], [0.025, 0.021, 0.018, 0.012], "iron_dark", 7)
    x, y, z = limb(1, -1, down)
    y, z = y - 0.060, z - 0.105
    m.pipe([(0, y, z), (0, y - 0.050, z)], 0.007, "iron_dark", 5)
    m.tube(y - 0.072, y - 0.045, 0.062, 0.048, "iron_dark", 12, 0, z)
    prof = [(-0.072, 0.056), (-0.092, 0.090), (-0.122, 0.106), (-0.152, 0.106), (-0.182, 0.090), (-0.202, 0.056)]
    for (y0, r0), (y1, r1) in zip(prof, prof[1:]):
        m.tube(y + y1, y + y0, r1, r0, "ember", 12, 0, z, False)
    for yy, r in ((-0.122, 0.105), (-0.152, 0.105)):  # its hoops
        m.ring(0, y + yy, z, r, 0.0055, "blood_dark", "y", 14, 4)
    m.tube(y - 0.228, y - 0.202, 0.046, 0.060, "iron_dark", 12, 0, z)
    m.tube(y - 0.310, y - 0.228, 0.020, 0.010, "blood_dark", 7, 0, z)
    string(m, up, down)
    return up, down + 0.37


def changeling_bow(m):
    """Two halves that were never one bow, each curled round where the other should be, and a green light looking out between."""
    up, down = tips("changeling_bow")
    n = 16
    for side, long, mat, band in ((1, up, "steel_dark", "bone_ivory"), (-1, down, "bone_ivory", "steel_dark")):
        # the two are wound round each other in the hand, and part where it ends
        turn = [(0.030 * side * cos(i / 12 * 2.5 * pi), -side * 0.115 + side * 0.23 * i / 12, HAND + 0.030 * side * sin(i / 12 * 2.5 * pi)) for i in range(13)]
        pts = turn + [limb(0.19 + 0.81 * i / n, side, long, 0.16, 0.05 * side) for i in range(n + 1)]
        m.pipe(pts, [0.024 + 0.010 * i / 12 for i in range(13)] + [0.040 - 0.018 * i / n for i in range(n + 1)], mat, 8)
        for t in (0.40, 0.66):
            m.pipe([limb(t, side, long, 0.16, 0.05 * side), limb(t + 0.035, side, long, 0.16, 0.05 * side)], 0.044 - 0.014 * t, band, 8)
        x, y, z = limb(1, side, long)
        spiral = []
        for i in range(15):  # the end curls: one forward, one back
            a, r = i / 14 * pi * 2.6, 0.085 * (1 - i / 14 * 0.80)
            spiral.append((0, y + side * r * sin(a), z + (-1 if side > 0 else 1) * (0.085 - r * cos(a))))
        m.pipe([(0, y - side * 0.03, z)] + spiral, [0.021] + [0.022 - 0.011 * i / 14 for i in range(15)], mat, 7)
        m.ball(0, spiral[-1][1], spiral[-1][2], 0.024, "ember", fine=1)
    m.ball(0, 0.0, HAND - 0.030, 0.043, "ember")
    string(m, up, down)
    return up, down


def heron_bow(m):
    """A heron asleep on its feet until it is drawn: the long limb is its neck and beak, the short one its tail."""
    up, down = tips("heron_bow")
    n = 18
    pts = [(0, 0.03, HAND)] + [limb(0.08 + 0.92 * i / n, 1, up, 0.16, -0.10) for i in range(n + 1)]
    m.pipe(pts, [0.052 - 0.024 * min(1, i / n * 1.5) for i in range(n + 2)], ["bone_ivory", "bone_ivory", "bone_ivory", "bone_ivory", "bone_ivory", "steel", "steel", "bone_ivory"], 8)
    x, y, z = pts[-1]
    m.ball(0, y + 0.020, z - 0.020, 0.052, "bone_ivory", (0.8, 0.85, 1.3))
    m.pipe([(0, y + 0.018, z - 0.070), (0, y + 0.004, z - 0.190), (0, y - 0.022, z - 0.345)], [0.030, 0.018, 0.002], "iron_grey", 7)  # the beak
    m.pipe([(0, y + 0.050, z - 0.045), (0, y + 0.062, z + 0.030), (0, y + 0.045, z + 0.120), (0, y + 0.010, z + 0.215)], [0.018, 0.024, 0.016, 0.002], "steel_dark", 6, 0.6)  # its crest
    for s in (-1, 1):
        m.ball(s * 0.037, y + 0.030, z - 0.052, 0.013, "ember", fine=1)
    pts = [(0, -0.03, HAND)] + [limb(0.14 + 0.86 * i / 10, -1, down) for i in range(11)]
    m.pipe(pts, [0.052 - 0.024 * i / 11 for i in range(12)], "steel", 8)
    for t, l in ((0.22, 0.20), (0.42, 0.21), (0.62, 0.20)):  # the wing folded along it
        a = limb(t, -1, down)
        m.pipe([a, (0, a[1] - l * 0.55, a[2] + 0.060), (0, a[1] - l * 1.15, a[2] + 0.085 + 0.02 * t)], [0.022, 0.036, 0.002], "steel_dark", 6, 0.45)
    x, y, z = limb(1, -1, down)
    m.pipe([(0, y + 0.04, z - 0.01), (0, y - 0.05, z + 0.012), (0, y - 0.13, z + 0.050)], [0.026, 0.024, 0.002], "steel_dark", 6, 0.6)
    hand(m, "cloth_bone", "steel_dark", 0.048)
    string(m, up, down)
    return up, down


def throwing_knives(m):
    """One of the three: a leaf with a ring behind it, and a red rag to find it by."""
    m.tube(-0.15, 0.0, 0.017, 0.020, "leather", 7)
    for i in range(3):
        m.tube(-0.125 + i * 0.045, -0.105 + i * 0.045, 0.024, 0.024, "cloth_bone", 7, cap=False)
    m.ring(0, -0.182, 0, 0.034, 0.011, "iron_dark", "z", 12, 5)
    k = soft([(0, 0.020), (0.055, 0.056), (0.12, 0.062), (0.24, 0.040), (0.40, 0.003)], 10)
    m.blade(sides([(y, -x) for y, x in k], [(y, x) for y, x in k]), 0.034, "steel", "edge", "edge", 0.28, 0.72)
    m.ribbon([(0.0, -0.205, 0.0), (0.020, -0.250, 0.022), (0.012, -0.300, -0.010), (0.034, -0.350, 0.012)], 0.046, "blood_dark", 0.012, 1.25)
    return 0.40, 0.35


# ---------------------------------------------------------------- what is made, with its colours

BLADES = {
    "wardens_brand": {"steel": "9AA2AE", "steel_dark": "3A3F4C", "ember": "FF7A2A", "iron_dark": "4A5163", "leather": "5A4030"},
    "frostbite_pair": {"steel": "A6D2EC", "edge": "F2FBFF", "steel_dark": "5C86AE", "leather": "46557F", "bone_ivory": "EAF4FA", "iron_grey": "69768F"},
    "stormcleaver": {"steel": "8594BE", "edge": "E4EAFB", "steel_dark": "2C3557", "ember": "FFD65A", "iron_dark": "46557F", "leather": "4A3E52", "iron_grey": "D9A441"},
    "gravecutter": {"steel": "8E9A92", "edge": "E6EEE4", "steel_dark": "43574A", "leather": "7A5636", "iron_dark": "56625C", "ember": "8FE08A", "cloth_bone": "B8A67E"},
    "oathkeeper": {"steel": "C2C9D4", "edge": "FFFFFF", "steel_dark": "4A5468", "iron_dark": "46557F", "iron_grey": "D9A441", "cloth_bone": "D8CBA8", "bone_ivory": "F4ECD6", "blood_dark": "C8322B"},
    "rook_talons": {"steel": "8D96A8", "edge": "EEF1F6", "steel_dark": "46506E", "iron_dark": "3E4660", "leather": "4A5068"},
    "choir_needles": {"steel": "A9A4C8", "edge": "F4F1FF", "iron_dark": "4C4A78", "iron_grey": "D9A441", "cloth_bone": "D8D2EC", "ember": "BFA0FF"},
    "barrow_cleaver": {"steel": "8A8780", "edge": "E2DDD0", "steel_dark": "4E463E", "leather": "7A5636", "iron_dark": "52545E", "cloth_bone": "B8A67E"},
    "ashen_headsman": {"steel_dark": "4E4C58", "edge": "D8D2CC", "steel": "6A666C", "ember": "FF6A1F", "iron_dark": "4A4752", "blood_dark": "7A2A26"},
    "crow_moon": {"steel": "C9D2E0", "edge": "FFFFFF", "steel_dark": "39404C", "leather": "54485E", "iron_grey": "8A93A6", "iron_dark": "3E4870", "shadow": "2A2F45", "ember": "FFB347"},
    "iron_longsword": {"steel": "A9B0BC", "iron_dark": "4A5163", "iron_grey": "7E8796", "leather": "5A4030"},
    "twin_fangs": {"steel": "D9D2BE", "edge": "FFFBEF", "steel_dark": "8C8068", "leather": "4A342A", "iron_dark": "4A5163", "blood_dark": "A3342B"},
    "pyre_greatsword": {"steel": "E5833A", "edge": "FFE2A8", "steel_dark": "4A2A22", "ember": "FFB347", "leather": "7A4E34", "iron_dark": "524650", "cloth_bone": "C9A877", "blood_dark": "8E2A25"},
    "ballad_breaker": {"steel": "E9DCB8", "edge": "FFFDF2", "iron_dark": "6A3E50", "iron_grey": "D9A441", "blood_dark": "8E1F22", "bone_ivory": "EFE7D2", "ember": "E2503A"},
}
BOWS = {
    "throwing_knives": {"leather": "4A342A", "iron_dark": "4A5163"},
    "hunters_bow": {"leather": "7A4A2C", "cloth_bone": "D9B27A", "blood_dark": "3B5A48", "iron_dark": "5A4030"},
    "reed_bow": {"iron_grey": "A9B36A", "iron_dark": "6E7A45", "leather": "6B4428", "cloth_bone": "E0D2A6"},
    "three_crow_bow": {"shadow": "333B58", "iron_dark": "4E5E90", "blood_dark": "8E2A25", "iron_grey": "8A93A6", "ember": "FFB347"},
    "bell_bow": {"leather": "7A5A2E", "iron_grey": "D9A441", "iron_dark": "6A4A20", "blood_dark": "B3342A", "steel_dark": "2C3557"},
    "lantern_bow": {"blood_dark": "A3241F", "iron_dark": "4A3E52", "ember": "FF9A2F", "cloth_bone": "D9A441"},
    "changeling_bow": {"steel_dark": "5A4688", "bone_ivory": "E8E0CF", "ember": "3FE0B0"},
    "heron_bow": {"bone_ivory": "ECE7DA", "steel": "8593AB", "steel_dark": "3B4664", "iron_grey": "D9A441", "cloth_bone": "D8D2C2", "ember": "FFB347"},
}


def build(item):
    m = Thing()
    made = globals()[item](m)
    bow = item in BOWS and item != "throwing_knives"
    if bow:  # drawn as the land holds it; kept as the other weapons are
        for v in m.bm.verts:
            v.co.x, v.co.y = -v.co.x, -v.co.y
    colours = {k: _lin(v) for k, v in {**BASE, **(BLADES.get(item) or BOWS[item])}.items()}
    tris = m.save("wpn_" + item, colours)
    row = {"grip": [0, 0, 0], "axis": [0, 1, 0], "tip": round(made[0], 3), "butt": round(made[1], 3)}
    if len(made) > 2:
        row["root"] = [round(v, 3) for v in made[3]]
        row["point"] = [round(v, 3) for v in made[2]]
    return row, tris


def main():
    only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else [*BLADES, *BOWS]
    table = json.loads((OUT / "weapons.json").read_text())
    text = (OUT / "mod_wear.json").read_text()
    for item in only:
        table[item], tris = build(item)
        print(f"wpn_{item}.glb  {tris} triangles  tip {table[item]['tip']}  {(OUT / f'wpn_{item}.glb').stat().st_size} bytes")
        if item in BLADES:  # mod_wear.json is laid out by hand: only its `weapons` block changes
            at = text.index('"weapons": {')
            end = text.index("}", at)
            block, n = re.subn(r'"%s": "[a-z_0-9]+"' % item, f'"{item}": "{item}"', text[at:end])
            if not n:
                block = block.rstrip() + f',\n  "{item}": "{item}"\n '
            text = text[:at] + block + text[end:]
    json.loads(text)
    (OUT / "weapons.json").write_text(json.dumps(table, indent=1))
    (OUT / "mod_wear.json").write_text(text)


if __name__ == "__main__":
    main()

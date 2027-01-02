#!/usr/bin/env python3
"""The regions' own buildings and landmarks (docs/ART_BIBLE_CEL.md section 11), drawn here in code: metres, foot on the ground, front to +z.

    python3 tools/region_parts.py                    writes game/land/region_parts.bin (then tools/build.py)
    python3 tools/region_parts.py --sheet OUT.png [name ...]   a picture of the pieces, to look at while drawing

The file has the layout of tools/land_parts.py and overworld_spots.gd `drawn_mesh` reads it; game/land/regions.gd says where
each piece stands. A piece is a function below whose name is its key without "reg_". Needs Python 3, NumPy (Pillow for a sheet)."""
import json
import math
import sys
from pathlib import Path

import numpy as np

import land_parts

OUT = land_parts.OUT / "region_parts.bin"
HUE = dict(slate="46527A", navy="3A4568", plaster="BDB6A8", wood="6E5440", oak="8C6C4C", pale="A98E62", black="2C3148", soot="2A2733",
           stone="8F919A", dark="686D7E", deep="4C5162", red="B5382C", moss="5C7A50", straw="B89C5C", thatch="8E7750", husk="6E5B40",
           leaf="54805F", shade="3A5E50", water="3F7390", paper="E3DAC2", rope="C9B27C", brass="B08A4A", basalt="4A4660", violet="5E5878",
           ember="FFCB7A", jade="3FE0B0", rice="8FAE5A", char="3A3038")


def turn(rx=0, ry=0, rz=0):
    x, y, z = (math.radians(a) for a in (rx, ry, rz))
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    return (np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
            @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]))


class Piece:
    def __init__(self):
        self.faces = {}  # colour: [(corners 3x3, normals 3x3)]
        self.at = [(np.eye(3), np.zeros(3))]

    # A frame of its own for what is drawn inside `with p.on(...)`.
    def on(self, x=0, y=0, z=0, rx=0, ry=0, rz=0, s=1.0):
        b, o = self.at[-1]
        self.at.append((b @ turn(rx, ry, rz) * s, o + b @ np.array([x, y, z], float)))
        return self

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.at.pop()

    def tri(self, col, a, b, c, n=None):
        m, o = self.at[-1]
        p = np.array([a, b, c], float) @ m.T + o
        if n is None:
            k = np.cross(p[1] - p[0], p[2] - p[0])
            size = np.linalg.norm(k)
            if size < 1e-9:
                return
            n = np.repeat((k / size)[None], 3, 0)
        else:
            n = np.array(n, float) @ m.T
            n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
            if np.linalg.norm(np.cross(p[1] - p[0], p[2] - p[0])) < 1e-9:
                return
        self.faces.setdefault(col, []).append((p, n))

    def poly(self, col, pts, both=False):
        for i in range(1, len(pts) - 1):
            self.tri(col, pts[0], pts[i], pts[i + 1])
            if both:
                self.tri(col, pts[0], pts[i + 1], pts[i])

    def loft(self, col, a, b, caps=True, cap=None):
        """A solid between two outlines of as many points, each counter-clockwise seen from b's side."""
        n = len(a)
        for i in range(n):
            self.poly(col, [a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]])
        if caps:
            self.poly(cap or col, b)
            self.poly(col, a[::-1])

    def box(self, col, c, size, rot=(0, 0, 0), top=None, taper=1.0, foot=True):
        """`c` is the middle of its foot."""
        w, h, d = size[0] / 2, size[1], size[2] / 2
        with self.on(*c, *rot):
            a = [(-w, 0, d), (w, 0, d), (w, 0, -d), (-w, 0, -d)]
            b = [(x * taper, h, z * taper) for x, _, z in a]
            for i in range(4):
                self.poly(col, [a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]])
            self.poly(top or col, b)
            if foot:
                self.poly(col, a[::-1])

    def rod(self, col, pts, r0, r1=None, n=6, end=None):
        """A round bar through the points."""
        r1 = r0 if r1 is None else r1
        pts = [np.array(q, float) for q in pts]
        k = len(pts) - 1
        rings = []
        for i, q in enumerate(pts):
            y = pts[min(i + 1, k)] - pts[max(i - 1, 0)]
            y /= np.linalg.norm(y)
            x = np.cross(y, [1, 0, 0] if abs(y[0]) < .8 else [0, 0, 1])
            x /= np.linalg.norm(x)
            z = np.cross(y, x)
            r = r0 + (r1 - r0) * i / k
            rings.append([(q + r * v, v) for v in (x * math.cos(math.tau * j / n) - z * math.sin(math.tau * j / n) for j in range(n))])
        for i in range(k):
            for j in range(n):
                a, b, c, d = rings[i][j], rings[i][(j + 1) % n], rings[i + 1][(j + 1) % n], rings[i + 1][j]
                self.tri(col, a[0], c[0], b[0], [a[1], c[1], b[1]])
                self.tri(col, a[0], d[0], c[0], [a[1], d[1], c[1]])
        self.poly(end or col, [p for p, _ in rings[0]])
        self.poly(end or col, [p for p, _ in rings[-1]][::-1])

    def lathe(self, cols, at, prof, n=10, rot=(0, 0, 0), sx=1.0, sz=1.0, wob=0.0, seed=0.0, flat=False):
        """Rings [radius, height(, lean x, lean z)] from the foot up; cols one a band."""
        rows = []
        for q in prof:
            row = []
            for j in range(n):
                a = math.tau * j / n
                k = 1 + wob * (.6 * math.sin(2 * a + seed) + .4 * math.sin(3 * a + 2.3 * seed + q[1]))
                row.append(np.array([math.cos(a) * q[0] * k * sx + (q[2] if len(q) > 2 else 0), q[1], -math.sin(a) * q[0] * k * sz + (q[3] if len(q) > 3 else 0)]))
            rows.append(row)
        with self.on(*at, *rot):
            for i in range(len(rows) - 1):
                col = cols[min(i, len(cols) - 1)] if isinstance(cols, (list, tuple)) else cols
                for j in range(n):
                    k = (j + 1) % n
                    a, b, c, d = rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]
                    if flat:
                        self.tri(col, a, b, c)
                        self.tri(col, a, c, d)
                        continue
                    slope = (prof[i][0] - prof[i + 1][0], prof[i + 1][1] - prof[i][1])
                    def nor(j):
                        t = math.tau * j / n
                        return (math.cos(t) * slope[1] / sx, slope[0], -math.sin(t) * slope[1] / sz)
                    na, nb = nor(j), nor(j + 1)
                    self.tri(col, a, b, c, [na, nb, nb])
                    self.tri(col, a, c, d, [na, nb, na])

    # ------------------------------------------------ things many pieces share

    def rock(self, at, r, h, seed, moss=True, col="stone"):
        self.lathe(["dark", col, "moss" if moss else col, "moss" if moss else col], at, [(r * .95, -.3), (r, h * .3), (r * .8, h * .75), (r * .4, h), (0, h)], 7, wob=.14, seed=seed, flat=True)

    def lantern(self, at, r=.2, glow="ember"):
        x, y, z = at
        self.rod("soot", [(x, y, z), (x, y - .2, z)], .015, n=4)
        self.lathe(["soot", glow, glow, glow, "soot"], (x, y - .25 - r * 2.2, z), [(0, 0), (r * .55, 0), (r, r * .6), (r, r * 1.6), (r * .55, r * 2.2), (0, r * 2.2)], 8)

    def rope(self, a, b, sag, strips, r=.06, n=6):
        a, b = np.array(a, float), np.array(b, float)
        def spot(t):
            return a + (b - a) * t - np.array([0, sag * 4 * t * (1 - t), 0])
        self.rod("rope", [spot(i / n) for i in range(n + 1)], r, n=5)
        yaw = math.degrees(math.atan2(-(b - a)[2], (b - a)[0]))
        for i in range(strips):
            q = spot((i + 1) / (strips + 1))
            with self.on(*q, ry=yaw):
                self.charm(0, -r, r + .02)

    def charm(self, x, y, z, s=1.0):
        """A folded paper strip, hanging from (x, y)."""
        for k, dx in ((0, 0), (1, .07)):
            w, h, y0 = .1 * s, .26 * s, y - .26 * s * k
            self.poly("paper", [(x + dx * s - w, y0 - h, z), (x + dx * s + w, y0 - h, z), (x + dx * s + w, y0, z), (x + dx * s - w, y0, z)], both=True)

    def belt(self, y, r, charms, n=10, thick=.13, x=0, z=0):
        ring = [(x + math.cos(math.tau * i / n) * r, y + .06 * math.sin(i * 2.1), z + math.sin(math.tau * i / n) * r) for i in range(n + 1)]
        self.rod("rope", ring, thick, n=5)
        for i in range(charms):
            a = 360 * (i + .5) / charms
            with self.on(x, y, z, ry=a):
                self.charm(0, -thick, r + thick * .8, 1.7)

    def tiles(self, y, w, d, h, ridge, ribs=5, lift=.25, dark="navy", lit="slate", x=0, z=0, bands=4, top=True):
        """A tiled roof of four swept sides on eaves w by d, corners turned up; `ridge` is the length of the top line, along x."""
        def spot(side, t, u):
            hx, hz = (1 - t) * w / 2 + t * ridge / 2, (1 - t) * d / 2
            up = h * (.45 * t + .55 * t * t) + lift * abs(u) ** 3 * (1 - t) ** 2
            q = (u * hx, up, hz) if side % 2 == 0 else (hx, up, -u * hz)
            return (x + q[0], y + q[1], z + q[2]) if side < 2 else (x - q[0], y + q[1], z - q[2])
        for side in range(4):
            many = ribs if side % 2 == 0 else max(3, round(ribs * d / w))
            cuts, cols = [], []
            for i in range(many):
                a = -1 + 2 * i / many
                cuts += [(a, a + .5 / many), (a + .5 / many, a + 2 / many)]
                cols += [dark, lit]
            for (u0, u1), col in zip(cuts, cols):
                for i in range(bands):
                    self.poly(col, [spot(side, i / bands, u0), spot(side, i / bands, u1), spot(side, (i + 1) / bands, u1), spot(side, (i + 1) / bands, u0)])
                a, b = np.array(spot(side, 0, u0)), np.array(spot(side, 0, u1))
                low = np.array([0, -.16, 0])
                self.poly("black", [a + low, b + low, b, a])
                self.poly("soot", [a + low, (x, y - .1, z), b + low])
        if top:
            if ridge > 0:
                self.box("black", (x, y + h - .06, z), (ridge + .35, .26, .3))
                for s in (-1, 1):
                    self.box("black", (x + s * (ridge / 2 + .16), y + h - .05, z), (.2, .52, .36), taper=.6)
            else:
                self.lathe(["black", "brass", "brass"], (x, y + h - .1, z), [(.2, 0), (.22, .16), (.1, .3), (.16, .5), (0, .95)], 6)

    def thatched(self, y, w, d, h, x=0, z=0, thick=.34, over=.35):
        """A steep thatched roof, ridge along x: a cut, layered eave, a bound ridge under crossed poles."""
        hw, hd = w / 2, d / 2
        prof = [(hd, 0), (hd * .74, h * .3), (hd * .4, h * .68), (.16, h)]
        for s in (1, -1):
            for i in range(3):
                (z0, y0), (z1, y1) = prof[i], prof[i + 1]
                k0, k1 = hw - over * y0 / h * .6, hw - over * y1 / h * .6
                q = [(x - s * k0, y + y0, z + s * z0), (x + s * k0, y + y0, z + s * z0), (x + s * k1, y + y1, z + s * z1), (x - s * k1, y + y1, z + s * z1)]
                self.poly(["straw", "thatch", "straw"][i], q)
            self.poly("husk", [(x - s * hw, y - thick, z + s * (hd - .12)), (x + s * hw, y - thick, z + s * (hd - .12)), (x + s * hw, y, z + s * hd), (x - s * hw, y, z + s * hd)])
            side = [(x + s * (hw - over * q[1] / h * .6), y + q[1], z - s * q[0]) for q in prof]
            back = [(p[0], p[1], 2 * z - p[2]) for p in side]
            self.poly("husk", [(x + s * hw, y - thick, z + s * (hd - .12)), (x + s * hw, y - thick, z - s * (hd - .12))] + side + back[::-1])
        self.poly("soot", [(x - hw, y - thick, z - hd + .12), (x + hw, y - thick, z - hd + .12), (x + hw, y - thick, z + hd - .12), (x - hw, y - thick, z + hd - .12)])
        self.lathe(["husk"], (x - hw + over * .5, y + h - .02, z), [(0, 0), (.26, 0), (.26, 2 * hw - over), (0, 2 * hw - over)], 6, (0, 0, -90))
        many = max(3, round(w / 1.8))
        for i in range(many):
            cx = x - hw + .7 + (w - 1.4) * i / (many - 1)
            for s in (-1, 1):
                self.rod("wood", [(cx, y + h - .75, z + s * .62), (cx, y + h + .5, z - s * .3)], .06, n=4)

    def shoji(self, x, y, z, w, h, yaw=0, lit=True, bars=3):
        """A papered window or door in its frame, in a wall that faces `yaw`."""
        with self.on(x, y, z, ry=yaw):
            self.box("soot", (0, 0, 0), (w + .16, h + .12, .08), foot=False)
            self.poly("ember" if lit else "paper", [(-w / 2, .06, .05), (w / 2, .06, .05), (w / 2, h + .04, .05), (-w / 2, h + .04, .05)])
            for i in range(1, bars):
                self.box("soot", (-w / 2 + w * i / bars, .06, .055), (.05, h - .02, .02), foot=False)
            self.box("soot", (0, h * .55, .055), (w, .05, .02), foot=False)

    def house(self, w, h, d, y=0.0, wall="plaster", post="soot", step=1.7):
        """Four walls in a timber frame."""
        self.box(wall, (0, y, 0), (w, h, d), foot=False)
        for s in (-1, 1):
            for i in range(round(w / step) + 1):
                self.box(post, (-w / 2 + w * i / round(w / step), y, s * d / 2), (.18, h, .12), foot=False)
            for i in range(round(d / step) + 1):
                self.box(post, (s * w / 2, y, -d / 2 + d * i / round(d / step)), (.12, h, .18), foot=False)
            for k in (0, h - .16):
                self.box(post, (0, y + k, s * d / 2), (w + .1, .16, .1), foot=False)
                self.box(post, (s * w / 2, y + k, 0), (.1, .16, d + .1), foot=False)

    def ladder(self, a, b, w=.5):
        a, b = np.array(a, float), np.array(b, float)
        for s in (-1, 1):
            self.rod("oak", [a + (s * w / 2, 0, 0), b + (s * w / 2, 0, 0)], .045, n=4)
        many = int(np.linalg.norm(b - a) / .42)
        for i in range(1, many):
            q = a + (b - a) * i / many
            self.rod("oak", [q - (w / 2, 0, 0), q + (w / 2, 0, 0)], .03, n=4)

    def blocks(self, rows):
        """A dry stone face or heap: [x, y, z, w, h, d, yaw]."""
        for i, (x, y, z, w, h, d, a) in enumerate(rows):
            self.box("stone" if i * 7 % 5 > 1 else "dark", (x, y, z), (w, h, d), (0, a, 0), taper=.94)

    def rows(self):
        out = []
        for col, tris in sorted(self.faces.items()):
            p = np.concatenate([t[0] for t in tris])
            n = np.round(np.concatenate([t[1] for t in tris]) * 5) / 5  # coarse steps make a small download, and the light is flat anyway
            c = np.array([int(HUE[col][i:i + 2], 16) / 255 for i in (0, 2, 4)])
            c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
            out.append((dict(name=col, pbrMetallicRoughness=dict(baseColorFactor=[*c, 1])), p, n, np.arange(len(p)).reshape(-1, 3)))
        return out


# ================================================================ the Pale Acres

def farm(p):
    """A thatched farmhouse: a steep roof, a raised porch, drying radishes, a water butt."""
    p.box("dark", (0, -.8, 0), (7.6, 1.15, 5.9), taper=.97, top="stone")
    p.box("wood", (0, .35, .3), (7.2, .2, 6.1), top="oak")
    with p.on(0, .5, -.4):
        p.house(6.4, 2.3, 4.3)
        for x in (-1.9, 0):
            p.shoji(x, .12, 2.18, 1.5, 1.75)
        p.box("wood", (2.0, 0, 2.2), (1.25, 1.95, .08), foot=False)
        p.poly("navy", [(1.3, 1.25, 2.3), (2.7, 1.25, 2.3), (2.7, 1.98, 2.3), (1.3, 1.98, 2.3)], both=True)
        p.shoji(3.22, .9, 0, 1.1, .9, 90)
        p.shoji(-3.22, .9, 0, 1.1, .9, -90)
    for x in (-3.3, -1.1, 1.1, 3.3):
        p.rod("wood", [(x, .5, 2.95), (x, 2.75, 2.95)], .08, n=5)
    p.rod("wood", [(-3.6, 2.45, 2.95), (3.6, 2.45, 2.95)], .07, n=4)
    for i in range(7):
        p.lathe(["paper", "paper", "leaf"], (-3.0 + i * .34, 1.75, 2.95), [(0, 0), (.055, .16), (.06, .5), (0, .68)], 5)
    p.lantern((1.1, 2.42, 3.05), .17)
    p.box("stone", (2.0, -.4, 3.55), (1.4, .62, .7), taper=.92)
    p.thatched(2.95, 9.0, 7.6, 3.7)
    p.lathe(["wood", "wood", "water"], (-4.3, -.3, 1.6), [(.36, 0), (.42, .5), (.4, 1.15), (0, 1.1)], 9)
    for i in range(5):
        p.rod("oak", [(3.9, .1 + .27 * (i // 2 + .4), -1.4 + .28 * (i % 2)), (3.95, .1 + .27 * (i // 2 + .4), .4 + .28 * (i % 2))], .13, n=6, end="pale")


def paddy(p):
    """A flooded rice field in its earth bank, planted in rows."""
    w, d = 10.0, 7.0
    for s in (-1, 1):
        p.loft("husk", [(-w / 2 - .5, -1, s * (d / 2 - .1) + .5), (w / 2 + .5, -1, s * (d / 2 - .1) + .5), (w / 2 + .5, -1, s * (d / 2 - .1) - .5), (-w / 2 - .5, -1, s * (d / 2 - .1) - .5)],
               [(-w / 2 - .3, .32, s * (d / 2 - .1) + .22), (w / 2 + .3, .32, s * (d / 2 - .1) + .22), (w / 2 + .3, .32, s * (d / 2 - .1) - .22), (-w / 2 - .3, .32, s * (d / 2 - .1) - .22)], cap="moss")
        p.loft("husk", [(s * w / 2 - .5, -1, d / 2), (s * w / 2 + .5, -1, d / 2), (s * w / 2 + .5, -1, -d / 2), (s * w / 2 - .5, -1, -d / 2)],
               [(s * w / 2 - .22, .31, d / 2), (s * w / 2 + .22, .31, d / 2), (s * w / 2 + .22, .31, -d / 2), (s * w / 2 - .22, .31, -d / 2)], cap="moss")
    p.poly("water", [(-w / 2, .12, d / 2), (w / 2, .12, d / 2), (w / 2, .12, -d / 2), (-w / 2, .12, -d / 2)])
    for i in range(11):
        for j in range(7):
            if (i * 5 + j * 3) % 19 == 0:
                continue
            x, z = -4.3 + i * .86 + .08 * math.sin(j * 2.3), -2.7 + j * .9
            for k in range(3):
                a = k * 2.1 + i + j
                q = (math.cos(a) * .22, math.sin(a) * .22)
                p.poly("rice" if k else "leaf", [(x - q[1] * .3, .1, z + q[0] * .3), (x + q[1] * .3, .1, z - q[0] * .3), (x + q[0], .62, z + q[1])], both=True)


def hayrack(p):
    """Rice sheaves drying on a rack of poles."""
    for x in (-2.2, 0, 2.2):
        for s in (-1, 1):
            p.rod("oak", [(x, -.3, s * .75), (x, 2.2, -s * .1)], .055, n=5)
    for y, z in ((1.95, 0), (1.15, .26)):
        p.rod("oak", [(-2.75, y, z), (2.75, y, z)], .05, n=5)
        for i in range(9):
            x = -2.35 + i * .59
            p.lathe(["straw", "straw", "rope", "thatch"], (x, y - .78, z + .05), [(.3, 0), (.24, .42), (.13, .7), (.15, .78), (0, .95)], 6, sz=.62, rot=(0, 0, 4 * math.sin(i * 2)))


def scarecrow(p):
    """A straw man who has read about ninjas: a sedge hat, a red scarf, a stick for a sword."""
    p.rod("oak", [(0, -.3, 0), (0, 1.75, 0)], .055, n=5)
    p.rod("oak", [(-.95, 1.4, 0), (.95, 1.46, 0)], .045, n=5)
    p.lathe(["thatch", "navy", "navy", "navy"], (0, .55, 0), [(.3, 0), (.33, .1), (.26, .6), (.2, .95), (0, 1.02)], 8, sz=.7)
    for s in (-1, 1):
        p.lathe(["straw", "navy", "navy"], (s * .98, 1.43 + s * .02, 0), [(.05, -.12), (.1, 0), (.12, .1), (.15, .72)], 6, (0, 0, s * 90))
    p.lathe(["straw"], (0, 1.58, 0), [(0, 0), (.2, .08), (.22, .26), (.12, .42), (0, .44)], 8)
    p.box("soot", (0, 1.76, .19), (.3, .09, .05), foot=False)
    p.lathe(["thatch", "straw", "straw"], (0, 1.93, 0), [(0, .06), (.55, 0), (.3, .18), (0, .34)], 10)
    p.lathe(["red"], (0, 1.52, 0), [(.2, 0), (.24, .07), (.2, .15)], 8)
    p.poly("red", [(-.1, 1.56, -.2), (-.5, 1.3, -.45), (-.9, 1.42, -.6), (-.86, 1.6, -.6), (-.45, 1.5, -.42), (-.1, 1.66, -.2)], both=True)
    p.rod("pale", [(1.05, 1.1, .1), (1.18, 2.55, .32)], .035, .02, n=5)


def mill(p):
    """A watermill: a stone foot, a plastered room, a tiled roof, and the wheel on its left side."""
    p.box("dark", (0, -1.9, 0), (4.6, 2.9, 4.2), taper=.93, top="stone")
    with p.on(0, 1.0, 0):
        p.house(3.9, 2.2, 3.5, step=1.3)
        p.shoji(-.9, .7, 1.78, .9, .9)
        p.box("wood", (.8, 0, 1.78), (1.1, 1.8, .08), foot=False)
        p.shoji(1.98, .7, 0, .9, .9, 90)
        p.tiles(2.2, 5.6, 5.0, 1.9, 2.4)
    for i in range(3):
        p.box("stone", (.8, -.55 + .5 * (1 - i) - .3, 2.35 + .38 * i), (1.5, .5, .42))
    with p.on(-2.75, .35, 0, rz=90):
        for y in (-.32, .32):
            ring = [(math.cos(math.tau * i / 14) * 1.95, y, math.sin(math.tau * i / 14) * 1.95) for i in range(15)]
            p.rod("wood", ring, .09, n=4)
            for i in range(4):
                a = math.pi * i / 4 + .2
                p.rod("oak", [(math.cos(a) * 1.9, y, math.sin(a) * 1.9), (-math.cos(a) * 1.9, y, -math.sin(a) * 1.9)], .055, n=4)
        for i in range(14):
            a = math.tau * (i + .5) / 14
            with p.on(math.cos(a) * 1.95, -.4, math.sin(a) * 1.95, ry=-math.degrees(a)):
                p.box("oak", (0, 0, 0), (.5, .8, .07))
        p.rod("soot", [(0, -.9, 0), (0, .5, 0)], .13, n=7)
    p.box("wood", (-3.6, -1.6, 0), (.26, 2.2, .34))


# ================================================================ Gibbet Wood

def cedar(p):
    """The old cedar of the wood: a trunk four people round, tied with a straw rope, its boughs far up."""
    p.lathe(["wood", "wood", "wood", "wood", "husk"], (0, 0, 0), [(2.3, -.5), (1.5, .7), (1.2, 2.4), (1.0, 6, .1), (.72, 11, .25), (.3, 16.5, .1)], 9, wob=.12, seed=1, flat=True)
    for i in range(6):
        a = math.tau * i / 6 + .3
        p.rod("wood", [(math.cos(a) * 1.0, 1.5, math.sin(a) * 1.0), (math.cos(a) * 1.9, .35, math.sin(a) * 1.9), (math.cos(a) * 3.2, -.25, math.sin(a) * 3.2)], .42, .12, n=5)
    p.belt(2.7, 1.3, 7, n=12, thick=.17)
    for i, (y, r, dx, dz) in enumerate(((7.6, 2.7, 1.6, .5), (9.0, 2.6, -1.6, -.4), (10.6, 2.5, .3, 1.5), (12.2, 2.3, .7, -1.0), (13.9, 1.9, -.3, .3), (15.6, 1.35, .15, 0))):
        p.rod("wood", [(.2, y - .7, 0), (dx, y, dz)], .2, .1, n=5)
        p.lathe(["shade", "leaf", "leaf", "leaf"], (dx, y, dz), [(.2, .25), (r, -.35), (r * .86, .35), (r * .45, 1.3), (0, 1.9)], 9, wob=.12, seed=i * 1.7, flat=True)


def kiln(p):
    """A charcoal burner's kiln: a clay dome with its mouth lit, logs under a lean-to."""
    p.lathe(["husk", "thatch", "thatch", "husk", "soot"], (0, 0, 0), [(2.15, -.5), (2.05, .5), (1.7, 1.35), (.95, 1.95), (.35, 2.1), (.3, 1.9)], 12, wob=.05, seed=2)
    p.lathe(["dark", "dark", "soot"], (-.3, 1.5, -.9), [(.4, 0), (.32, 1.6), (.4, 1.75), (0, 1.7)], 8)
    with p.on(0, 0, 1.75):
        for i in range(7):
            a = math.pi * i / 6
            p.box("stone" if i % 2 else "dark", (math.cos(a) * .78, .45 + math.sin(a) * .85 - .2, 0), (.42, .42, .7), (0, 0, math.degrees(a) - 90))
        p.poly("ember", [(-.6, -.1, .22), (.6, -.1, .22), (.6, .6, .2), (.3, 1.05, .16), (-.3, 1.05, .16), (-.6, .6, .2)])
    for x in (2.7, 5.1):
        for z, h in ((-1.1, 2.0), (1.0, 2.5)):
            p.rod("wood", [(x, -.3, z), (x, h, z)], .09, n=5)
    with p.on(3.9, 2.3, 0, rx=-13.4):
        p.box("thatch", (0, 0, 0), (3.2, .22, 3.1), top="straw")
    for r in range(4):
        for i in range(6 - r):
            z = -.75 + .31 * i + .155 * r
            p.rod("oak" if (i + r) % 3 else "wood", [(2.85, .16 + .27 * r, z), (4.95, .16 + .27 * r, z)], .15, n=6, end="pale")
    p.box("oak", (-2.7, -.1, .8), (.7, .5, .7), taper=.9)
    p.rod("oak", [(-2.75, .4, .8), (-2.4, 1.15, .75)], .035, n=4)
    p.box("stone", (-2.42, 1.0, .75), (.12, .3, .34), (0, 0, -25))


def fox(p):
    """A stone fox on a plinth, a red bib round its neck, one paw on a ball."""
    p.box("dark", (0, -.4, 0), (1.15, .75, 1.35), taper=.92)
    p.box("stone", (0, .35, 0), (.95, .5, 1.1), taper=.95)
    with p.on(0, .85, 0):
        p.lathe(["stone"], (0, 0, -.12), [(.34, 0), (.36, .25), (.26, .7), (.17, 1.0), (0, 1.05)], 9, sz=1.15, rot=(10, 0, 0))
        for s in (-1, 1):
            p.rod("stone", [(s * .16, 0, .42), (s * .15, .5, .28), (s * .12, .8, .12)], .09, .11, n=6)
            p.lathe(["stone"], (s * .27, .02, -.12), [(.16, 0), (.2, .2), (.08, .46), (0, .48)], 7, sz=1.5)
        p.lathe(["stone"], (0, 1.02, .1), [(0, 0), (.19, .08), (.23, .24), (.15, .42), (0, .46)], 8)
        p.lathe(["stone", "stone", "soot"], (0, 1.2, .25), [(.14, 0), (.07, .26), (.04, .34), (0, .36)], 7, (96, 0, 0))
        for s in (-1, 1):
            p.lathe(["stone"], (s * .13, 1.36, .06), [(.09, 0), (.065, .14), (0, .32)], 5, (0, 0, -s * 12), sz=.5)
            p.poly("soot", [(s * .13 - .06, 1.27, .3), (s * .13 + .06, 1.27, .3), (s * .13, 1.31, .3)], both=True)
        p.lathe(["red", "red"], (0, .74, .1), [(.27, 0), (.25, .14), (.17, .28)], 9)
        p.lathe(["stone"], (0, .1, -.42), [(.12, 0), (.2, .35, 0, -.12), (.2, .75, 0, -.1), (.1, 1.05, 0, .02), (0, 1.25, 0, .1)], 7)
        p.lathe(["brass"], (.17, .02, .52), [(0, 0), (.12, .06), (.14, .15), (.1, .26), (0, .3)], 8)


def lodge(p):
    """A hunter's lodge on stone feet: dark boards, a stone-weighted shingle roof, hides and a target by the steps."""
    for x in (-2.3, 0, 2.3):
        for z in (-1.7, 1.7):
            p.box("dark", (x, -.7, z), (.5, 1.2, .5), taper=.8)
    p.box("wood", (0, .5, .35), (5.6, .2, 4.9), top="oak")
    with p.on(0, .7, -.2):
        p.box("wood", (0, 0, 0), (4.8, 2.1, 3.4), foot=False)
        for i in range(9):
            p.box("soot", (-2.4 + .6 * i, 0, 1.7), (.07, 2.1, .06), foot=False)
        for x in (-2.4, 2.4):
            for z in (-1.7, 1.7):
                p.box("soot", (x, 0, z), (.22, 2.1, .22), foot=False)
        p.shoji(-1.3, .75, 1.72, 1.2, .85)
        p.shoji(2.42, .75, 0, 1.0, .85, 90)
        p.box("soot", (1.1, 0, 1.72), (1.1, 1.8, .08), foot=False)
        for s in (1, -1):
            for k in range(3):
                with p.on(0, 3.1 - .52 * k, s * (.36 + .78 * k), ry=0 if s > 0 else 180, rx=33):
                    p.box(["husk", "thatch", "husk"][k], (0, 0, 0), (6.0, .13, 1.12))
            for x in (-2, -.6, .9, 2.2):
                p.rock((x, 2.36, s * 1.6), .19, .24, x, False)
            p.poly("wood", [(s * 2.4, 2.1, s * 1.7), (s * 2.4, 2.1, -s * 1.7), (s * 2.4, 3.2, 0)])
        p.rod("soot", [(-3.1, 3.33, 0), (3.1, 3.33, 0)], .14, n=5)
    for i in range(3):
        p.box("oak", (1.1, .42 - .3 * i, 3.0 + .32 * i), (1.3, .12, .36))
    p.lantern((2.55, 2.55, 1.85), .17)
    for x in (-3.9, -2.9):
        p.rod("oak", [(x, -.3, 2.0), (x, 1.7, 2.0)], .05, n=4)
    p.rod("oak", [(-4.05, 1.6, 2.0), (-2.75, 1.6, 2.0)], .045, n=4)
    p.poly("pale", [(-3.75, .5, 2.05), (-3.35, .3, 2.05), (-3.0, .55, 2.05), (-3.08, 1.55, 2.05), (-3.72, 1.55, 2.05)], both=True)


# ================================================================ Mirefen

def stilts(p):
    """A fen fisher's hut on piles: a ladder, a deck with a net over its rail, a lantern on a pole."""
    for x in (-2.4, 0, 2.4):
        for z in (-1.9, .3, 2.5):
            p.rod("wood", [(x * 1.06, -1.2, z), (x, 1.75, z)], .13, .11, n=6)
    for z in (-1.9, 2.5):
        p.rod("wood", [(-2.5, -.1, z), (2.4, 1.6, z)], .06, n=4)
    p.box("wood", (0, 1.7, .4), (5.7, .18, 5.3), top="oak")
    with p.on(-.2, 1.88, -.55):
        p.house(4.2, 1.9, 2.9, wall="oak", step=1.4)
        p.shoji(-.9, .5, 1.5, 1.1, .95)
        p.box("soot", (.9, 0, 1.5), (1.0, 1.65, .08), foot=False)
        p.shoji(-2.12, .5, 0, 1.0, .9, -90)
        p.thatched(2.1, 5.7, 4.6, 2.1, thick=.26)
    for x in (-2.7, -.9, .9):
        p.rod("wood", [(x, 1.85, 2.95), (x, 2.75, 2.95)], .055, n=4)
    p.rod("wood", [(-2.75, 2.7, 2.95), (.95, 2.7, 2.95)], .05, n=4)
    for i in range(8):
        x = -2.6 + i * .24
        p.poly("rope", [(x, 1.9 + .1 * math.sin(i * 1.9), 3.02), (x + .05, 1.9 + .1 * math.sin(i * 1.9), 3.02), (x + .3, 2.72, 3.0), (x + .25, 2.72, 3.0)], both=True)
        p.poly("rope", [(x + .25, 1.95, 3.03), (x + .3, 1.95, 3.03), (x + .05, 2.72, 3.01), (x, 2.72, 3.01)], both=True)
    p.ladder((1.9, -.5, 3.75), (1.9, 1.95, 3.0))
    p.rod("wood", [(2.7, -.8, 2.7), (2.75, 3.9, 2.7), (2.2, 4.25, 2.75)], .07, .05, n=5)
    p.lantern((2.25, 4.2, 2.75), .22)
    p.lathe(["thatch", "straw"], (-3.2, -.1, 2.0), [(.3, 0), (.36, .4), (.2, .7), (0, .7)], 8)


def walk(p):
    """Four metres of boardwalk along x."""
    for x in (-1.7, 1.7):
        for z in (-.65, .65):
            p.rod("wood", [(x, -1.3, z), (x, .62 if z < 0 else .36, z)], .09, n=5)
        p.rod("wood", [(x, .2, -.8), (x, .2, .8)], .07, n=4)
    for i in range(10):
        p.box("oak" if i % 3 else "wood", (-1.8 + .4 * i, .26 + .015 * math.sin(i * 3), .02 * math.sin(i * 5)), (.36, .08, 1.5), (0, 1.6 * math.sin(i * 2.7), 0))
    p.rod("rope", [(-1.7, .58, -.65), (0, .4, -.68), (1.7, .58, -.65)], .03, n=4)


def boat(p):
    """A flat fen boat with a pole and a lantern, drawn up on the bank."""
    def rib(x, w, y, h):
        return [(x, y + h, w), (x, y, w * .7), (x, y, -w * .7), (x, y + h, -w)]
    ribs = [rib(-2.5, .3, .32, .32), rib(-1.6, .58, .05, .42), rib(0, .66, 0, .42), rib(1.6, .58, .05, .42), rib(2.5, .3, .32, .32)]
    for a, b in zip(ribs, ribs[1:]):
        for i, col in ((0, "wood"), (1, "soot"), (2, "wood")):
            p.poly(col, [a[i], a[i + 1], b[i + 1], b[i]], both=True)
    p.poly("wood", ribs[0], both=True)
    p.poly("wood", ribs[-1], both=True)
    for i in (0, 3):
        p.rod("oak", [r[i] for r in ribs], .05, n=4)
    for x in (-1.3, .9):
        p.box("oak", (x, .32, 0), (.3, .06, 1.1))
    p.rod("oak", [(2.1, .2, 0), (2.25, 1.75, 0), (1.85, 1.95, 0)], .04, n=4)
    p.lantern((1.88, 1.93, 0), .16)
    p.rod("pale", [(-2.7, .75, .35), (1.4, .5, -.3)], .03, n=4)
    p.lathe(["straw", "thatch"], (-.35, .06, .05), [(.26, 0), (.32, .25), (.3, .38), (0, .3)], 8)


def fishrack(p):
    """Split fish drying on two rails."""
    for x in (-1.5, 1.5):
        for s in (-1, 1):
            p.rod("oak", [(x, -.4, s * .5), (x, 1.95, -s * .08)], .05, n=4)
    for y, z in ((1.75, 0), (1.05, .2)):
        p.rod("oak", [(-1.9, y, z), (1.9, y, z)], .04, n=4)
        for i in range(8):
            x = -1.5 + i * .43
            p.poly("stone" if i % 3 else "pale", [(x - .05, y - .62, z + .06), (x + .05, y - .62, z + .06), (x + .02, y - .5, z + .06), (x + .11, y - .28, z + .06), (x + .03, y, z + .06), (x - .03, y, z + .06), (x - .11, y - .28, z + .06), (x - .02, y - .5, z + .06)], both=True)


# ================================================================ the Delf

def smelter(p):
    """The Delf's smelting house: a clay furnace glowing under a tiled hood, bellows, a tall chimney."""
    p.box("dark", (0, -.8, 0), (7.4, 1.1, 5.4), taper=.96, top="stone")
    for x in (-3.1, 3.1):
        for z in (-2.1, 2.1):
            p.box("dark", (x, .3, z), (.55, .4, .55))
            p.box("wood", (x, .7, z), (.3, 2.6, .3), foot=False)
    p.box("plaster", (0, .3, -2.1), (6.0, 3.0, .2), foot=False)
    for x in (-2, 0, 2):
        p.box("soot", (x, .3, -1.98), (.16, 3.0, .1), foot=False)
    for z in (-2.1, 2.1):
        p.box("wood", (0, 3.1, z), (6.9, .3, .26))
    p.tiles(3.4, 8.8, 6.8, 1.5, 4.0, ribs=7)
    p.tiles(4.9, 3.6, 2.8, 1.1, 1.4, ribs=4)
    p.box("soot", (0, 4.3, 0), (2.5, .75, 1.7), foot=False)
    p.box("thatch", (-.6, .3, -.3), (2.6, 1.35, 1.6), taper=.8, top="ember")
    for x in (-1.2, -.6, 0):
        p.poly("ember", [(x - .17, .45, .5), (x + .17, .45, .5), (x + .15, .85, .44), (x - .15, .85, .44)])
    p.box("oak", (1.9, .3, -.3), (1.7, .5, 1.2))
    p.box("wood", (1.9, .8, -.3), (1.7, .16, 1.2), (0, 0, 13), top="oak")
    p.lathe(["dark", "stone", "dark", "soot"], (-3.9, -.6, -1.3), [(1.0, 0), (.72, 3.2), (.58, 6.6), (.72, 6.8), (.72, 7.2), (.5, 7.2)], 9)
    for i in range(6):
        p.box("deep", (2.6 + .42 * (i % 3), .3 + .24 * (i // 3), 1.7 + .1 * (i % 2)), (.36, .22, .8), (0, 5 * i, 0), top="stone")


def colossus(p):
    """A guardian being cut out of a standing rock: his face and hands are done, the rest is still stone; a scaffold stands by."""
    p.lathe(["deep", "dark", "dark", "deep", "moss", "moss"], (0, 0, -1.4), [(4.1, -.8), (3.9, 1.6), (3.5, 5.0), (3.0, 7.6), (2.0, 9.1), (0, 9.5)], 9, sz=.62, wob=.09, seed=3, flat=True)
    p.lathe(["stone"], (0, -.3, .7), [(3.0, 0), (3.1, .7), (2.3, 1.55), (1.7, 1.7)], 12, sz=.62)  # crossed legs
    p.lathe(["stone"], (0, 1.2, .1), [(1.75, 0), (1.9, 1.4), (1.95, 2.6), (1.25, 3.5), (.62, 3.8)], 12, sz=.68)
    for s in (-1, 1):
        p.rod("stone", [(s * 1.65, 4.0, .1), (s * 2.1, 2.5, .6), (s * .95, 1.55, 1.75)], .52, .36, n=8)
    p.lathe(["stone"], (0, 1.45, 1.95), [(0, 0), (.6, .06), (.72, .28), (.4, .48), (0, .5)], 9, sz=.6)
    p.rod("dark", [(-1.2, 4.45, 1.1), (-.2, 3.2, 1.5), (.9, 2.4, 1.35)], .11, n=5)
    with p.on(0, 4.9, .35):
        p.lathe(["stone"], (0, 0, 0), [(.62, 0), (1.02, .45), (1.12, 1.15), (.98, 1.75), (.5, 2.15), (0, 2.25)], 12, sz=.95)
        p.lathe(["dark"], (0, 2.0, -.1), [(.55, 0), (.5, .35), (.2, .6), (0, .62)], 9)
        for s in (-1, 1):
            p.rod("deep", [(s * .72, 1.18, .78), (s * .42, 1.1, .99), (s * .14, 1.16, 1.06)], .05, n=4)
            p.rod("stone", [(s * .85, 1.42, .6), (s * .45, 1.42, .94), (s * .1, 1.24, 1.07)], .1, n=5)
            p.lathe(["stone"], (s * 1.1, .55, 0), [(0, 0), (.15, .1), (.2, .6), (.12, 1.0), (0, 1.02)], 6)
        p.lathe(["stone"], (0, .72, 1.04), [(0, 0), (.17, .06), (.1, .45), (0, .5)], 6)
        p.rod("deep", [(-.32, .5, .93), (0, .45, 1.0), (.32, .5, .93)], .05, n=4)
    for x in (2.6, 4.2):
        for z in (.6, 2.2):
            p.rod("wood", [(x, -.6, z), (x, 7.2, z)], .085, n=5)
    for y in (2.2, 4.4, 6.6):
        p.box("oak", (3.4, y, 1.4), (2.1, .1, 2.0))
        for z in (.6, 2.2):
            p.rod("wood", [(2.6, y - 1.9, z), (4.2, y - .1, z)], .05, n=4)
    p.ladder((3.9, -.3, 2.45), (3.9, 2.4, 2.3))
    p.ladder((3.0, 2.3, 2.45), (3.0, 4.6, 2.3))
    p.rope((-3.4, 6.6, .1), (-1.4, 8.4, .5), .2, 0)
    for i, (x, z) in enumerate(((-3.6, 1.9), (-2.9, 2.7), (4.9, .4))):
        p.box("stone" if i % 2 else "dark", (x, -.2, z), (.9, .7, .8), (0, 25 * i, 0), taper=.93)


def cutstone(p):
    """Cut blocks roped on a sledge."""
    for z in (-.6, .6):
        p.rod("oak", [(-1.7, .12, z), (1.3, .12, z), (1.9, .42, z)], .1, n=5)
    for x in (-1.1, 0, 1.1):
        p.rod("wood", [(x, .22, -.8), (x, .22, .8)], .08, n=4)
    p.blocks([(-.65, .3, 0, 1.2, .8, 1.35, 1), (.7, .3, 0, 1.25, .74, 1.3, -2), (-.1, 1.1, .02, 1.5, .7, 1.2, 4)])
    for x in (-.55, .4):
        p.rod("rope", [(x, .25, .74), (x, 1.1, .74), (x + .05, 1.84, .55), (x + .05, 1.84, -.5), (x, 1.05, -.74), (x, .25, -.74)], .045, n=4)
    p.rod("rope", [(1.9, .42, -.6), (3.0, .1, 0), (1.9, .42, .6)], .04, n=4)


# ================================================================ Kingsrubble

def bastion(p):
    """A corner of the fallen castle: a swept stone foot, courses showing, and a watch room with half its roof gone."""
    prof = [(4.4, -1.0), (3.75, 1.2), (3.2, 3.2), (2.85, 5.0), (2.75, 6.0)]
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        for side in range(4):
            with p.on(0, 0, 0, ry=90 * side):
                many = 4
                for i in range(many):
                    a, b = -1 + 2 * i / many, -1 + 2 * (i + 1) / many
                    k = (i * 3 + side * 2 + int(y0 * 2)) % 5
                    p.poly(["stone", "dark", "stone", "stone", "deep"][k], [(a * r0, y0, r0), (b * r0, y0, r0), (b * r1, y1, r1), (a * r1, y1, r1)])
    p.poly("dark", [(-2.75, 6, 2.75), (2.75, 6, 2.75), (2.75, 6, -2.75), (-2.75, 6, -2.75)])
    with p.on(0, 6.0, 0):
        p.box("soot", (0, 0, 0), (5.1, .22, 5.1))
        p.box("plaster", (-.9, .2, 2.2), (2.9, 2.1, .2), foot=False)
        p.box("plaster", (-2.2, .2, .2), (.2, 2.1, 4.0), foot=False)
        p.box("plaster", (-.6, .2, -2.2), (3.4, 2.1, .2), foot=False)
        p.box("plaster", (1.5, .2, 2.2), (1.4, .9, .2), foot=False)
        for x, z, h in ((-2.2, 2.2, 2.3), (-.6, 2.25, 2.3), (.6, 2.25, 2.3), (2.2, 2.2, 1.5), (-2.2, -2.2, 2.3), (1.1, -2.2, 2.3), (2.2, -2.2, 1.0), (-2.25, 0, 2.3)):
            p.box("soot", (x, .2, z), (.22, h, .22), foot=False)
        p.shoji(-1.4, .8, 2.32, .8, .8, lit=False)
        with p.on(-.75, 2.4, 0, rz=5):
            p.tiles(0, 4.4, 5.9, 1.7, 1.2, ribs=4)
        for a, b in (((1.2, 3.1, 1.3), (3.0, 2.0, 1.6)), ((1.2, 3.2, 0), (3.1, 2.3, -.1)), ((1.2, 3.1, -1.4), (2.6, 2.4, -1.7))):
            p.rod("soot", [a, b], .08, n=4)
    p.rod("wood", [(-2.0, 8.2, 2.3), (-2.0, 10.9, 2.3)], .07, n=5)
    p.poly("red", [(-1.95, 8.9, 2.3), (-1.0, 8.75, 2.35), (-.95, 10.7, 2.35), (-1.95, 10.8, 2.3)], both=True)
    for i, (x, z, r) in enumerate(((4.4, 3.0, .8), (5.0, 1.6, .55), (3.5, 4.4, .6), (-4.6, 3.9, .7))):
        p.rock((x, -.2, z), r, r * 1.1, i * 2.1)


def pagoda(p):
    """A pagoda of five roofs with two props against it: regions.gd leans it."""
    p.box("dark", (0, -.8, 0), (6.6, 1.3, 6.6), taper=.95, top="stone")
    with p.on(0, .2, 0):
        y = .2
        for i in range(5):
            w = 3.7 - .42 * i
            h = 1.75 - .08 * i
            p.box("plaster" if i % 2 == 0 else "paper", (0, y, 0), (w, h, w), foot=False)
            for s in (-1, 1):
                for t in (-1, 1):
                    p.box("red", (s * w / 2, y, t * w / 2), (.2, h, .2), foot=False)
                p.box("red", (0, y + h - .2, s * w / 2), (w, .2, .1), foot=False)
                p.box("red", (s * w / 2, y + h - .2, 0), (.1, .2, w), foot=False)
            for a in (0, 90, 180, 270):
                with p.on(0, 0, 0, ry=a):
                    p.shoji(0, y + .25, w / 2 + .02, w * .36, h - .75, lit=i in (1, 3), bars=2)
            p.tiles(y + h, w + 2.2, w + 2.2, .95, w * .5 if i < 4 else 0, ribs=3, lift=.32, bands=2, top=i == 4)
            y += h + .62
        p.rod("brass", [(0, y, 0), (0, y + 2.4, 0)], .07, .03, n=5)
        for k in range(4):
            p.lathe(["brass"], (0, y + .5 + .38 * k, 0), [(.08, 0), (.34 - .05 * k, .05), (.08, .1)], 8)
    for x, z in ((3.7, .8), (3.3, 2.6)):
        p.rod("wood", [(x + 1.1, -.4, z), (x - 1.0, 4.4, z * .8)], .13, n=5)


def oldwall(p):
    """Eight metres of a castle's white wall, breached at one end, its tiles still on."""
    p.box("dark", (0, -.8, 0), (8.0, 1.7, 1.3), taper=.96, top="stone")
    for x, w, h in ((-2.2, 3.5, 2.2), (.35, 1.6, 1.75), (1.6, .9, 1.0)):
        p.box("plaster", (x, .9, 0), (w, h, .55), foot=False)
    for x in (-3.9, -2.2, -.5):
        p.box("soot", (x, .9, 0), (.2, 2.2, .66), foot=False)
    p.box("soot", (-1.35, 1.6, .29), (.5, .5, .06), foot=False)
    p.box("soot", (-3.05, 1.6, .29), (.5, .5, .06), foot=False)
    with p.on(-2.2, 3.1, 0):
        p.tiles(0, 4.4, 1.9, .75, 3.9, ribs=7, lift=.05, bands=2)
    with p.on(1.9, .1, 1.5, ry=24, rx=62):
        p.tiles(0, 2.0, 1.6, .4, 1.6, ribs=4, lift=.02, bands=2)
    p.blocks([(2.7, .85, 0, .8, .5, .8, 14), (3.4, -.1, 1.0, .9, .6, .7, 40), (.9, -.15, 1.35, .7, .5, .6, -20), (3.3, -.1, -1.1, .7, .5, .6, 10)])


def oldhead(p):
    """The head of the castle's great guardian, where it rolled to: sunk to the cheek, moss on the brow, still cross."""
    with p.on(0, .9, 0, rz=24, rx=-14):
        p.lathe(["stone", "stone", "stone", "stone", "moss"], (0, -1.6, 0), [(.9, 0), (1.55, .7), (1.75, 1.8), (1.6, 2.7), (.9, 3.35), (0, 3.5)], 12, sz=.96)
        p.lathe(["dark", "dark", "moss"], (0, 1.55, -.15), [(.7, 0), (.66, .5), (.3, .85), (0, .9)], 9)
        for s in (-1, 1):
            p.rod("dark", [(s * 1.35, 1.15, .95), (s * .8, .85, 1.52), (s * .2, .52, 1.68)], .2, .14, n=6)
            p.lathe(["paper", "paper"], (s * .68, .38, 1.4), [(0, 0), (.24, .02), (.26, .1), (0, .24)], 9, (78, s * 22, 0))
            p.lathe(["soot"], (s * .64, .4, 1.6), [(0, 0), (.1, .02), (0, .08)], 7, (78, s * 22, 0))
            p.lathe(["stone"], (s * 1.72, -.6, 0), [(0, 0), (.24, .2), (.32, .9), (.2, 1.5), (0, 1.55)], 7)
            p.lathe(["paper"], (s * .45, -.82, 1.52), [(.11, 0), (.07, .2), (0, .36)], 5)
        p.lathe(["stone"], (0, -.2, 1.68), [(0, 0), (.42, .08), (.3, .4), (.12, .8), (0, .85)], 8, sz=.8)
        p.rod("deep", [(-.75, -.62, 1.36), (-.3, -.82, 1.6), (.3, -.82, 1.6), (.75, -.62, 1.36)], .12, n=5)
    for i, (x, z) in enumerate(((2.0, .8), (-2.2, .5), (1.5, 2.0))):
        p.rock((x, -.25, z), .55, .5, i * 1.7)


# ================================================================ the Ashlands

def greatsword(p):
    """A sword the height of a house, standing where somebody let go of it, bound so that nobody picks it up."""
    p.lathe(["char", "basalt", "basalt"], (0, 0, 0), [(3.0, -.6), (2.2, .25), (1.0, .75), (0, .8)], 9, wob=.12, seed=1, flat=True)
    with p.on(0, 0, 0):
        rows = [(-.8, .62), (3, .6), (6.4, .56), (7.6, .54)]
        for (y0, w0), (y1, w1) in zip(rows, rows[1:]):
            c0, c1 = .012 * y0 * y0, .012 * y1 * y1
            for s in (1, -1):
                q = [(c0 - w0, y0, 0), (c0 + w0 * .2, y0, s * .13), (c1 + w1 * .2, y1, s * .13), (c1 - w1, y1, 0)]
                p.poly("paper", q if s > 0 else q[::-1])
                q = [(c0 + w0 * .2, y0, s * .13), (c0 + w0, y0, s * .1), (c1 + w1, y1, s * .1), (c1 + w1 * .2, y1, s * .13)]
                p.poly("stone", q if s > 0 else q[::-1])
            p.poly("dark", [(c0 + w0, y0, .1), (c0 + w0, y0, -.1), (c1 + w1, y1, -.1), (c1 + w1, y1, .1)])
        with p.on(.72, 7.6, 0, rz=-9):
            p.lathe(["brass", "soot", "brass"], (0, 0, 0), [(.3, 0), (1.05, .04), (1.05, .24), (.3, .3)], 12, sz=.62)
            p.lathe(["red", "red", "brass", "brass"], (0, .28, 0), [(.3, 0), (.26, 1.6), (.3, 3.1), (.34, 3.15), (0, 3.4)], 8, sz=.7)
            for i in range(6):
                for s in (-1, 1):
                    p.rod("soot", [(-.27, .5 + i * .5, s * .1), (0, .72 + i * .5, s * .21), (.27, .5 + i * .5, s * .1)], .05, n=4)
        for y in (2.2, 2.9):
            ring = [(.1 + math.cos(math.tau * i / 8) * .8, y + .22 * math.sin(i * .8), math.sin(math.tau * i / 8) * .3) for i in range(9)]
            p.rod("rope", ring, .11, n=5)
        for x in (-.5, 0, .5):
            p.charm(x + .1, 2.75, .42, 2.0)
    for a in (40, 160, 280):
        x, z = 4.2 * math.cos(math.radians(a)), 4.2 * math.sin(math.radians(a))
        p.lathe(["basalt", "violet"], (x, -.4, z), [(.34, 0), (.26, 1.3), (0, 1.5)], 6, flat=True)
        p.rope((x, .75, z), (.1, 2.5, 0), .35, 2, .06, 5)


def seal(p):
    """Sealing stones round something: three tall ones roped together, a brushed sign alight on each."""
    for i, (a, h) in enumerate(((90, 4.4), (212, 3.5), (330, 3.8))):
        x, z = 2.5 * math.cos(math.radians(a)), -2.5 * math.sin(math.radians(a))
        with p.on(x, 0, z, ry=a - 90 + 180, rz=(2, -4, 3)[i]):
            p.lathe(["char", "basalt", "basalt", "violet"], (0, 0, 0), [(.95, -.6), (.85, h * .4), (.7, h * .82), (.4, h), (0, h)], 7, sz=.62, wob=.07, seed=i, flat=True)
            y, s = h * .56, .62
            ring = [(math.cos(math.radians(t)) * .42 * s, y + math.sin(math.radians(t)) * .5 * s, .56) for t in range(-60, 241, 38)]
            p.rod("jade", ring, .055, n=4)
            p.rod("jade", [(0, y + .52 * s, .56), (.03, y - .4 * s, .58)], .05, n=4)
            p.rod("jade", [(-.2, y + .05, .57), (.22, y + .12, .57)], .045, n=4)
    pts = [(2.5 * math.cos(math.radians(a)), h * .8, -2.5 * math.sin(math.radians(a))) for a, h in ((90, 4.4), (212, 3.5), (330, 3.8))]
    for a, b in ((0, 1), (1, 2), (2, 0)):
        p.rope(pts[a], pts[b], .3, 4, .085, 6)
    p.lathe(["char", "jade"], (0, -.2, 0), [(1.25, 0), (1.0, .32), (0, .3)], 9, wob=.06, flat=True)


def basalt(p):
    """A stand of six-sided stone columns."""
    for i, (x, z, r, h) in enumerate(((0, 0, .8, 6.2), (1.35, .2, .78, 4.7), (.65, 1.25, .74, 3.4), (-.8, 1.15, .78, 4.2), (-1.4, -.15, .76, 5.3), (.7, -1.2, .75, 5.4), (2.05, 1.4, .7, 2.0), (-2.15, 1.1, .7, 2.6), (1.4, 2.5, .62, 1.1), (-.1, 2.4, .66, 1.7), (2.7, 0, .66, 2.9), (-2.8, -.1, .6, 1.4))):
        p.lathe(["char", "basalt", "violet"], (x, 0, z), [(r, -.8), (r, h * .5), (r, h - .14), (r * .86, h), (0, h + .05)][0:5], 6, (2 * math.sin(i), 4 * i, 2 * math.cos(i * 2)), flat=True)


def banner(p):
    """A tall war banner: a pole, a crossbar, a long cloth with one brushed ring."""
    p.rock((0, 0, 0), .55, .45, 1, False)
    p.rod("soot", [(0, -.4, 0), (.05, 6.6, 0)], .085, .055, n=6)
    p.lathe(["brass"], (.05, 6.55, 0), [(.07, 0), (.13, .12), (0, .42)], 6)
    p.rod("soot", [(-.12, 6.2, 0), (1.35, 6.25, 0)], .045, n=4)
    rows = [(6.2, .0), (5.0, .1), (3.6, -.08), (2.3, .12)]
    for (y0, z0), (y1, z1) in zip(rows, rows[1:]):
        p.poly("red", [(.12, y1, z1), (1.3, y1, z1 * 1.6), (1.3, y0, z0 * 1.6), (.12, y0, z0)], both=True)
    for s in (1, -1):
        pts = [(.71 + math.cos(math.radians(t)) * .36, 5.0 + math.sin(math.radians(t)) * .4, .1 + s * .08) for t in range(-50, 250, 42)]
        p.rod("paper", pts, .055, n=4)
    p.poly("paper", [(.12, 2.3, .13), (1.3, 2.3, .2), (1.3, 2.55, .17), (.12, 2.55, .11)], both=True)


# ================================================================ by any road

def teahouse(p):
    """A roadside tea house: a tiled roof on four posts, a kettle room, a bench in red cloth under a paper parasol."""
    p.box("dark", (0, -.8, 0), (5.6, 1.05, 4.4), taper=.97, top="stone")
    with p.on(0, .25, -.75):
        p.house(4.8, 2.2, 2.6, step=1.6)
        p.box("soot", (-.6, .95, 1.32), (2.8, 1.05, .06), foot=False)
        p.poly("ember", [(-1.9, 1.0, 1.37), (.7, 1.0, 1.37), (.7, 1.95, 1.37), (-1.9, 1.95, 1.37)])
        p.box("oak", (-.6, .85, 1.5), (3.0, .1, .55))
        for i in range(4):
            x = -1.75 + i * .68
            p.poly("navy" if i % 2 else "red", [(x, 1.55, 1.72), (x + .62, 1.55, 1.72), (x + .62, 2.1, 1.72), (x, 2.1, 1.72)], both=True)
        p.box("wood", (1.6, 0, 1.32), (1.0, 1.85, .08), foot=False)
        for x, c in ((-1.4, "brass"), (-.7, "deep"), (.2, "paper")):
            p.lathe([c], (x, .95, 1.5), [(.1, 0), (.15, .1), (.12, .22), (0, .27)], 7)
    for x in (-2.5, 2.5):
        p.rod("wood", [(x, .25, 1.95), (x, 2.55, 1.95)], .09, n=5)
        p.lantern((x * .82, 2.4, 2.0), .2)
    p.tiles(2.5, 7.0, 6.0, 1.75, 3.2, ribs=6)
    with p.on(-1.2, -.1, 4.0):
        p.box("wood", (0, .3, 0), (2.4, .12, .9), foot=True)
        p.box("red", (0, .42, 0), (2.1, .04, .98), foot=False)
        for x in (-1, 1):
            p.box("wood", (x, -.2, 0), (.12, .5, .8))
        p.rod("oak", [(1.75, -.3, 0), (1.75, 2.7, 0)], .05, n=5)
        for i in range(12):
            a, b = math.tau * i / 12, math.tau * (i + 1) / 12
            p.poly("red" if i % 2 else "paper", [(1.75, 2.75, 0), (1.75 + 1.5 * math.cos(b), 2.2, -1.5 * math.sin(b)), (1.75 + 1.5 * math.cos(a), 2.2, -1.5 * math.sin(a))][::-1], both=True)


def beacon(p):
    """A signal tower: a timber frame, a deck, an iron fire basket under a little roof."""
    for x in (-1, 1):
        for z in (-1, 1):
            p.box("dark", (x * 1.6, -.6, z * 1.6), (.6, 1.0, .6), taper=.85)
            p.rod("wood", [(x * 1.6, .3, z * 1.6), (x * 1.05, 6.2, z * 1.05)], .14, .11, n=6)
            p.rod("wood", [(x * 1.05, 6.2, z * 1.05), (x * 1.05, 8.3, z * 1.05)], .1, n=5)
    for y, k in ((.7, 1.55), (3.3, 1.33)):
        for s in (-1, 1):
            p.rod("wood", [(-k, y, s * k), (k * .86, y + 2.5, s * k * .86)], .06, n=4)
            p.rod("wood", [(s * k, y, k), (s * k * .86, y + 2.5, -k * .86)], .06, n=4)
    p.box("wood", (0, 6.1, 0), (3.2, .18, 3.2), top="oak")
    for s in (-1, 1):
        for y in (6.65, 7.05):
            p.rod("wood", [(-1.45, y, s * 1.45), (1.45, y, s * 1.45)], .045, n=4)
            p.rod("wood", [(s * 1.45, y, -1.45), (s * 1.45, y, 1.45)], .045, n=4)
    p.lathe(["soot", "soot", "ember"], (0, 6.28, 0), [(.15, 0), (.25, .3), (.55, .7), (0, .95)], 8)
    p.tiles(8.3, 4.0, 4.0, 1.5, 0, ribs=4)
    p.ladder((1.75, -.3, 0), (1.35, 6.2, 0))
    p.poly("red", [(-.35, 4.3, 1.62), (.35, 4.3, 1.62), (.35, 6.1, 1.64), (-.35, 6.1, 1.64)], both=True)


PIECES = [farm, paddy, hayrack, scarecrow, mill, cedar, kiln, fox, lodge, stilts, walk, boat, fishrack, smelter, colossus, cutstone,
          bastion, pagoda, oldwall, oldhead, greatsword, seal, basalt, banner, teahouse, beacon]


def more():
    """The pieces of tools/region_more/*.py: each file has a list PIECES of functions like those above, and may add colours with HUE.update(...).
    Those that keep their pieces in a file of their own (gates, arenas, doings, hidden) give theirs for a --sheet only, or none."""
    import importlib.util
    sys.modules.setdefault("region_parts", sys.modules[__name__])
    out = []
    sys.path.insert(0, str(Path(__file__).resolve().parent / "region_more"))
    for f in sorted((Path(__file__).resolve().parent / "region_more").glob("*.py")):
        spec = importlib.util.spec_from_file_location("region_more_" + f.stem, f)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        out += mod.PIECES
    return out


def draw(fn):
    p = Piece()
    fn(p)
    return p.rows()


def sheet(out, names):
    from PIL import Image, ImageDraw
    todo = [f for f in PIECES if not names or f.__name__ in names]
    S, cols = 420, min(5, len(todo))
    img = Image.new("RGB", (S * cols, S * -(-len(todo) // cols)), (150, 160, 176))
    d = ImageDraw.Draw(img)
    view = turn(24, 0, 0) @ turn(0, -32, 0)
    sun = np.array([-.48, .66, .56]) / np.linalg.norm([-.48, .66, .56])
    for k, fn in enumerate(todo):
        rows = draw(fn)
        every = np.concatenate([r[1] for r in rows]) @ view.T
        lo, hi = every.min(0), every.max(0)
        s = (S - 40) / max(hi[0] - lo[0], hi[1] - lo[1])
        deep, pic = np.full((S, S), -1e9), np.zeros((S, S, 3), np.uint8) + np.array([150, 160, 176], np.uint8)
        for mat, pos, nor, tri in rows:
            c = np.array([int(land_parts.shown(mat["pbrMetallicRoughness"]["baseColorFactor"])[i:i + 2], 16) for i in (0, 2, 4)])
            v = pos @ view.T
            n = nor @ view.T
            x = (v[:, 0] - (lo[0] + hi[0]) / 2) * s + S / 2
            y = S / 2 - (v[:, 1] - (lo[1] + hi[1]) / 2) * s
            for t in tri:
                X, Y, Z = x[t], y[t], v[t, 2]
                area = (X[1] - X[0]) * (Y[2] - Y[0]) - (X[2] - X[0]) * (Y[1] - Y[0])
                if area > -1e-6:  # its back
                    continue
                x0, x1, y0, y1 = int(max(X.min(), 0)), int(min(X.max() + 1, S - 1)), int(max(Y.min(), 0)), int(min(Y.max() + 1, S - 1))
                gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
                b = ((X[2] - X[0]) * (gy - Y[0]) - (Y[2] - Y[0]) * (gx - X[0])) / -area
                g = ((gx - X[0]) * (Y[1] - Y[0]) - (gy - Y[0]) * (X[1] - X[0])) / -area
                inside = (b >= 0) & (g >= 0) & (b + g <= 1)
                z = Z[0] + b * (Z[1] - Z[0]) + g * (Z[2] - Z[0])
                win = inside & (z > deep[gy, gx])
                deep[gy[win], gx[win]] = z[win]
                lit = float(n[t].mean(0) @ sun) > .12 or mat["name"] in ("ember", "jade")
                pic[gy[win], gx[win]] = c if lit else c * np.array([.52, .55, .66])
        ink = np.zeros((S, S), bool)  # a step in depth is a line
        for ax in (0, 1):
            step = np.abs(np.diff(deep, axis=ax)) > .35
            ink[:-1 if ax == 0 else None, :-1 if ax == 1 else None] |= step
        pic[ink] = (13, 15, 26)
        at = (k % cols * S, k // cols * S)
        img.paste(Image.fromarray(pic), at)
        d.text((at[0] + 6, at[1] + 4), f"{fn.__name__}  {sum(len(r[3]) for r in rows)} tris  {hi[1] - lo[1]:.1f} m", fill=(20, 20, 30))
    img.save(out)


if __name__ == "__main__":
    PIECES += more()
    if "--sheet" in sys.argv:
        i = sys.argv.index("--sheet")
        sheet(sys.argv[i + 1], sys.argv[i + 2:])
        sys.exit()
    table, body = {}, b""
    for fn in PIECES:
        row, data = land_parts.pack(draw(fn))
        table["reg_" + fn.__name__] = dict(at=len(body), **row)
        body += data
    OUT.write_bytes(json.dumps(table, separators=(",", ":")).encode() + b"\n" + body)
    print({k: v["t"] for k, v in table.items()}, sum(v["t"] for v in table.values()), "triangles", OUT.stat().st_size, "bytes")

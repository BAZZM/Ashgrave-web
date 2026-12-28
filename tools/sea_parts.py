#!/usr/bin/env python3
"""Make the Nowt Sea's models (docs/NINJA_CRUISER.md): the ninja cruiser Midnight, a griffin and its wing, the Major's kite, the
family, the boat, the jetty. Everything is made here from numbers, none of it by hand: hard things (hull, tower, jetty) as
outlines drawn through space, living things as soft shapes run together and then cut into a surface.

  pip install numpy scikit-image fast-simplification
  python3 tools/sea_parts.py [--look DIR [--only NAME,NAME]]     # writes game/sea/parts.bin; --look also draws each part to DIR as a check

The file (read by game/sea/sea_kit.gd): a little-endian u32 length, that much JSON ({part: {"at", "verts", "index", "ink",
"runs": [["rrggbb", vertices], ...]}}), then for each part at byte `at` its positions, normals and, where `ink` is 1, the
directions its ink line is pushed (all as float32 x, y, z), then its indices as int32. All of it is what Godot's packed
arrays read at once, with no loop in script; the numbers are rounded so that the pack squeezes well."""
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/sea/parts.bin"

INK, INDIGO, SLATE, PAPER, PINE = "0D0F1A", "2C3557", "69768F", "EFE7D2", "43654C"
RED, BRASS, JADE, AMBER = "D23A2A", "D9A441", "3FE0B0", "FFB347"
NIGHT, DUSK, WOOD, WOOD_LIT, TAR = "1B2140", "3D4870", "7C6A56", "8D7A63", "2A2C38"

# The ship's own numbers. land.gd `deck` has the same ones (check `sea` compares them): the deck is ground to walk on.
HALF, LONG, DECK = 13.0, 60.0, 9.0


def ship_half(z):
    """Half the deck's width at z, from the ship's middle; the bow is at -LONG."""
    t = (z + LONG) / (2 * LONG)
    return HALF * min(1.0, (max(t, 0.0) / 0.26) ** 0.6) * (1.0 - 0.16 * max(0.0, (t - 0.86) / 0.14) ** 2)


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, k):
    return "%02X%02X%02X" % tuple(round(x + (y - x) * k) for x, y in zip(rgb(a), rgb(b)))


class Part:
    """A heap of triangles, each corner with a colour, its front the side it runs counter-clockwise on."""

    def __init__(self):
        self.v, self.c = [], []

    def tri(self, a, b, c, col, colb=None, colc=None):
        self.v.append((a, b, c))
        self.c.append((col, colb or col, colc or col))

    def quad(self, a, b, c, d, col):
        self.tri(a, b, c, col)
        self.tri(a, c, d, col)

    def add(self, other, at=(0, 0, 0), turn=0.0, scale=1.0):
        co, si = math.cos(turn), math.sin(turn)
        for t, c in zip(other.v, other.c):
            self.v.append(tuple((scale * (p[0] * co + p[2] * si) + at[0], scale * p[1] + at[1], scale * (-p[0] * si + p[2] * co) + at[2]) for p in t))
            self.c.append(c)
        return self

    def box(self, x, y, z, w, h, d, col, top=None, turn=0.0, taper=1.0):
        """A box standing on (x, y, z), its top `taper` times as wide."""
        co, si = math.cos(turn), math.sin(turn)

        def p(i, j, k):
            f = taper if j else 1.0
            a, b = (i - 0.5) * w * f, (k - 0.5) * d * f
            return (x + a * co + b * si, y + j * h, z - a * si + b * co)
        q = [[[p(i, j, k) for k in (0, 1)] for j in (0, 1)] for i in (0, 1)]
        top = top or col
        self.quad(q[0][1][0], q[0][1][1], q[1][1][1], q[1][1][0], top)
        self.quad(q[0][0][0], q[1][0][0], q[1][0][1], q[0][0][1], col)
        self.quad(q[0][0][1], q[1][0][1], q[1][1][1], q[0][1][1], col)
        self.quad(q[1][0][0], q[0][0][0], q[0][1][0], q[1][1][0], col)
        self.quad(q[1][0][1], q[1][0][0], q[1][1][0], q[1][1][1], col)
        self.quad(q[0][0][0], q[0][0][1], q[0][1][1], q[0][1][0], col)

    def rod(self, a, b, r, col, n=6, r2=None):
        a, b = np.array(a, float), np.array(b, float)
        d = (b - a) / np.linalg.norm(b - a)
        u = np.cross(d, (0, 1, 0) if abs(d[1]) < 0.9 else (1, 0, 0))
        u /= np.linalg.norm(u)
        w = np.cross(d, u)
        r2 = r if r2 is None else r2
        ring = lambda c, rr: [tuple(c + rr * (math.cos(t) * u + math.sin(t) * w)) for t in np.arange(n) * 2 * math.pi / n]
        p, q = ring(a, r), ring(b, r2)
        for i in range(n):
            j = (i + 1) % n
            self.quad(p[i], p[j], q[j], q[i], col)
            self.tri(tuple(a), p[j], p[i], col)
            self.tri(tuple(b), q[i], q[j], col)

    def lathe(self, at, rows, n=12, turn=0.0):
        """rows: (radius, height, colour of the band up to the next row)."""
        ring = lambda r, y: [(at[0] + r * math.cos(t + turn), at[1] + y, at[2] - r * math.sin(t + turn)) for t in np.arange(n) * 2 * math.pi / n]
        for (r0, y0, c), (r1, y1, _) in zip(rows, rows[1:]):
            p, q = ring(max(r0, 1e-4), y0), ring(max(r1, 1e-4), y1)
            for i in range(n):
                j = (i + 1) % n
                self.quad(p[i], p[j], q[j], q[i], c)

    def sheet(self, grid, col, both=True, thick=0.0):
        """A grid of points as a surface; `both`: seen from either side. col may be a function of (row, column)."""
        get = col if callable(col) else (lambda i, j: col)
        for i in range(len(grid) - 1):
            for j in range(len(grid[0]) - 1):
                a, b, c, d = grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]
                self.quad(a, b, c, d, get(i, j))
                if both:
                    self.quad(a, d, c, b, get(i, j))


# ---------------------------------------------------------------- soft shapes

def blob(prims, res, target, k=0.06, crisp=False):
    """prims: [kind, colour, ...]: ("cap", col, a, b, ra, rb), ("ell", col, centre, radii[, pitch]), with an optional last
    {"k": blend, "cut": True, "over": how strongly its colour wins}. Mirrored parts are given twice. Returns a Part."""
    from skimage import measure
    import fast_simplification
    lo, hi = np.full(3, 9e9), np.full(3, -9e9)
    for p in prims:
        pts = [(np.array(p[2], float), p[4]), (np.array(p[3], float), p[5])] if p[0] == "cap" else [(np.array(p[2], float), max(p[3]))]
        for c, r in pts:
            lo, hi = np.minimum(lo, c - r - 0.15), np.maximum(hi, c + r + 0.15)

    def one(p, q):
        if p[0] == "cap":
            a, b = np.array(p[2], float), np.array(p[3], float)
            ab = b - a
            t = np.clip(((q - a) @ ab) / (ab @ ab), 0, 1)
            return np.linalg.norm(q - a - t[..., None] * ab, axis=-1) - (p[4] + (p[5] - p[4]) * t)
        c, r = np.array(p[2], float), np.array(p[3], float)
        d = q - c
        if len(p) > 4 and not isinstance(p[4], dict):
            co, si = math.cos(p[4]), math.sin(p[4])
            d = np.stack([d[..., 0], d[..., 1] * co - d[..., 2] * si, d[..., 1] * si + d[..., 2] * co], -1)
        n = np.linalg.norm(d / r, axis=-1)
        g = np.linalg.norm(d / (r * r), axis=-1)
        return n * (n - 1.0) / np.maximum(g, 1e-6)
    opt = lambda p: p[-1] if isinstance(p[-1], dict) else {}

    def whole(q):
        out = None
        for p in prims:
            d = one(p, q)
            kk = opt(p).get("k", k)
            if out is None:
                out = d
            elif opt(p).get("cut"):
                out = np.maximum(out, -d)
            else:
                h = np.clip(0.5 + 0.5 * (out - d) / kk, 0, 1)
                out = out + (d - out) * h - kk * h * (1 - h)
        return out
    n = np.ceil((hi - lo) / res).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * res for i in range(3)]
    q = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v, f, _, _ = measure.marching_cubes(whole(q), 0.0, spacing=(res,) * 3)
    v = v + lo
    if len(f) > target:
        v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_count=target, agg=4)
    cols = np.stack([one(p, v) - opt(p).get("over", 0.0) if not opt(p).get("cut") else np.full(len(v), 9.0) for p in prims], -1).argmin(-1)
    # Which way round the triangles run: outward is where the field grows.
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    nrm = np.cross(b - a, c - a)
    mid = (a + b + c) / 3
    e = 0.01 * nrm / np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
    if np.mean(whole(mid + e) > whole(mid - e)) < 0.5:
        f = f[:, ::-1]
    out = Part()
    for t in f:
        out.v.append(tuple(tuple(v[i]) for i in t))
        c = [prims[cols[i]][1] for i in t]
        out.c.append((max(c, key=c.count),) * 3 if crisp else tuple(c))   # crisp: a colour stops at a triangle's edge
    return out


def pair(*prims):
    """Each shape and its mirror in x."""
    out = []
    for p in prims:
        out.append(p)
        flip = lambda c: (-c[0], c[1], c[2])
        q = list(p)
        q[2] = flip(q[2])
        if p[0] == "cap":
            q[3] = flip(q[3])
        out.append(tuple(q))
    return out


# ---------------------------------------------------------------- the ship

LEVELS = [(9.0, 1.0, 0.0), (8.1, 0.985, 0.3), (6.6, 0.93, 1.6), (4.8, 0.86, 3.4), (3.0, 0.79, 5.4), (1.9, 0.75, 6.6), (1.1, 0.73, 7.2), (-0.2, 0.70, 7.8), (-3.0, 0.60, 9.5)]


def hull_at(t, y):
    """The hull's port half-width and z at t (0 the bow, 1 the stern) and height y: it narrows and draws in below."""
    ys = [l[0] for l in LEVELS][::-1]
    w = np.interp(y, ys, [l[1] for l in LEVELS][::-1])
    back = np.interp(y, ys, [l[2] for l in LEVELS][::-1])
    z = -LONG + 2 * LONG * t
    return ship_half(z) * w, z + back * (1 - t) ** 2 - back * 0.35 * t ** 3


TS = [0, 0.004, 0.012, 0.025, 0.045, 0.07, 0.1, 0.14, 0.18, 0.225, 0.26] + [0.26 + 0.74 * i / 16 for i in range(1, 17)]


def hull():
    o = Part()
    cols = [INK, NIGHT, INDIGO, INDIGO, NIGHT, RED, INK, INK]
    for i in range(len(LEVELS) - 1):
        for s in (-1, 1):
            for a, b in zip(TS, TS[1:]):
                def p(t, y):
                    w, z = hull_at(t, y)
                    return (s * w, y, z)
                q = (p(a, LEVELS[i][0]), p(b, LEVELS[i][0]), p(b, LEVELS[i + 1][0]), p(a, LEVELS[i + 1][0]))
                o.quad(*(q[::-1] if s < 0 else q), cols[i])
    # The stern wall, and the plates below.
    for i in range(len(LEVELS) - 1):
        y0, y1 = LEVELS[i][0], LEVELS[i + 1][0]
        (w0, z0), (w1, z1) = hull_at(1, y0), hull_at(1, y1)
        o.quad((-w1, y1, z1), (w1, y1, z1), (w0, y0, z0), (-w0, y0, z0), cols[i])
    # The deck, in runs of planks.
    zs = [-LONG + 2 * LONG * t for t in TS]
    for a, b in zip(zs, zs[1:]):
        for k in range(10):
            f = lambda z, j: (ship_half(z) * (j / 5 - 1), DECK, z)
            o.quad(f(a, k), f(b, k), f(b, k + 1), f(a, k + 1), WOOD if k % 2 else WOOD_LIT)
    # Frames down the side, a rubbing strake, a fighting-top lip, gun ports with red lids.
    for s in (-1, 1):
        for i in range(14):
            t = 0.24 + 0.052 * i
            for y0, y1 in ((8.6, 6.6), (6.6, 4.8), (4.8, 3.0), (3.0, 1.9)):
                (w0, z0), (w1, z1) = hull_at(t, y0), hull_at(t, y1)
                o.rod((s * (w0 + 0.02), y0, z0), (s * (w1 + 0.02), y1, z1), 0.2, INK, 5)
            if not (s < 0 and 0.54 < t < 0.8):
                t2 = t + 0.026
                w, z = hull_at(t2, 4.1)
                o.box(s * (w + 0.0), 3.5, z, 0.5, 1.3, 1.7, INK, turn=0)
                o.box(s * (w + 0.75), 4.75, z, 1.2, 0.14, 1.9, RED)
                o.rod((s * w, 4.1, z), (s * (w + 1.5), 4.15, z), 0.26, BRASS, 8)
        for a, b in zip(TS, TS[1:]):
            (w0, z0), (w1, z1) = hull_at(a, 8.75), hull_at(b, 8.75)
            o.rod((s * (w0 + 0.05), 8.72, z0), (s * (w1 + 0.05), 8.72, z1), 0.24, TAR, 5)
    # The stern's crest: a throwing star as tall as a house.
    star(o, (0, 4.9, hull_at(1, 4.9)[1] + 0.35), 3.1, PAPER, "z")
    # The ship wears a mask, as its crew do: a pale slit across the bow with an eye each side, and a knotted red cord above.
    for s in (-1, 1):
        def on(t, y, out):
            w, z = hull_at(t, y)
            w2, z2 = hull_at(t + 0.01, y)
            nx, nz = (z2 - z), -(w2 - w)
            m = math.hypot(nx, nz)
            return (s * (w + out * nx / m), y, z + out * nz / m)

        def patch(ts, low, high, col, out):
            g = [[on(t, low(t) + (high(t) - low(t)) * j / 2, out) for j in range(3)] for t in ts]
            for i in range(len(g) - 1):
                for j in range(2):
                    q = (g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1])
                    o.quad(*(q if s < 0 else q[::-1]), col)
        ts = list(np.linspace(0.02, 0.2, 13))
        f = lambda t: (t - 0.02) / 0.18
        patch(ts, lambda t: 5.0 - 0.2 * f(t), lambda t: 5.25 + 2.2 * math.sin(math.pi * min(1, f(t) * 0.75 + 0.2)), PAPER, 0.12)
        eye = list(np.linspace(0.075, 0.15, 9))
        g2 = lambda t: (t - 0.075) / 0.075
        patch(eye, lambda t: 5.35, lambda t: 5.4 + 1.55 * math.sin(math.pi * g2(t)) ** 0.8, INK, 0.2)
        patch(list(np.linspace(0.0, 0.26, 15)), lambda t: 7.55, lambda t: 8.05, RED, 0.16)
        w, z = hull_at(0.26, 7.8)
        o.lathe((s * (w + 0.35), 7.3, z), [(0.0, 0, RED), (0.6, 0.15, RED), (0.7, 0.5, RED), (0.0, 1.0, RED)], 8)
        for k in range(2):
            g3 = [[(s * (w + 0.5 + 0.35 * math.sin(i * 0.9 + k)), 7.9 - 0.45 * k - 0.12 * i - j * (0.9 - 0.08 * i), z + 0.8 * i) for j in (0, 1)] for i in range(9)]
            o.sheet(g3, RED)
    return o


def hull_glow():
    """What burns on the hull at night: the mask's eyes and two rows of round windows."""
    o = Part()
    for s in (-1, 1):
        for t in np.linspace(0.3, 0.97, 24):
            if s < 0 and 0.55 < t < 0.8:
                continue
            w, z = hull_at(t, 6.9)
            disc(o, (s * (w + 0.12), 6.75, z), 0.33, AMBER, s)
        for t in (0.108, 0.113, 0.118):
            w, z = hull_at(t, 6.0)
            w2, z2 = hull_at(t + 0.01, 6.0)
            m = math.hypot(z2 - z, w2 - w)
            c = np.array((s * (w + 0.3 * (z2 - z) / m), 6.05, z - 0.3 * (w2 - w) / m))
            u = np.array((s * (w2 - w) / m, 0, (z2 - z) / m))
            pts = [tuple(c + 0.42 * (math.cos(a) * u + math.sin(a) * np.array((0, 1, 0)))) for a in np.arange(10) * math.pi / 5]
            for i in range(10):
                a, b = pts[i], pts[(i + 1) % 10]
                o.tri(tuple(c), b, a, JADE)
                o.tri(tuple(c), a, b, JADE)
            break
    return o


def disc(o, c, r, col, s, n=8):
    p = [(c[0], c[1] + r * math.sin(a), c[2] + r * math.cos(a)) for a in np.arange(n) * 2 * math.pi / n]
    for i in range(n):
        a, b = p[i], p[(i + 1) % n]
        o.tri(c, b, a, col) if s > 0 else o.tri(c, a, b, col)


def star(o, c, r, col, axis, turn=0.0, thick=0.35, points=4):
    """A throwing star with a raised ridge down each point, facing up ("y") or aft ("z")."""
    pts = []
    for i in range(points * 2):
        a = turn + math.pi * i / points
        rr = r if i % 2 == 0 else r * 0.36
        pts.append((rr * math.cos(a), rr * math.sin(a)))
    put = (lambda x, y, h: (c[0] + x, c[1] + h, c[2] - y)) if axis == "y" else (lambda x, y, h: (c[0] + x, c[1] + y, c[2] + h))
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        o.tri(put(0, 0, thick), put(*a, 0.03), put(*b, 0.03), col if i % 2 else mix(col, INK, 0.25))


def paint():
    """What is brushed on the deck: a broken red line, landing bars, three pads with a star, and 44 at the bow."""
    o = Part()
    y = DECK + 0.05
    rng = np.random.default_rng(44)

    def stroke(x0, z0, x1, z1, w, col):
        """One pull of a brush: fat where it lands, dry and ragged where it lifts."""
        n = 6
        d = np.array((x1 - x0, z1 - z0), float)
        ln = np.linalg.norm(d)
        d /= ln
        nrm = np.array((-d[1], d[0]))
        side = []
        for i in range(n + 1):
            f = i / n
            ww = w * (0.5 + 0.12 * rng.uniform(-1, 1)) * (1.0 - 0.45 * f ** 3) * (0.75 if i == 0 else 1)
            m = np.array((x0, z0)) + d * ln * f
            side.append((m - nrm * ww, m + nrm * ww))
        for a, b in zip(side, side[1:]):
            q = [(p[0], y, p[1]) for p in (a[0], b[0], b[1], a[1])]
            n2 = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0]))
            o.quad(*(q if n2[1] > 0 else q[::-1]), col)
    for i in range(9):
        stroke(-4, 52 - 11 * i, -4, 46 - 11 * i, 0.7, RED)
    for x in (-9.5, -7.6, -5.7, -2.3, -0.4, 1.5):
        stroke(x, 57.5, x, 53, 0.9, PAPER)
    for z in (-22, 6, 36):
        n = 28
        for i in range(n - 2):   # an ink ring that does not quite close
            a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            w = 0.34 + 0.22 * math.sin(i * 0.45)
            f = lambda t, r: (-4 + r * math.cos(t), y + 0.02, z - r * math.sin(t))
            o.quad(f(a, 4.1 - w), f(a, 4.1 + w), f(b, 4.1 + w), f(b, 4.1 - w), INK)
        star(o, (-4, y + 0.02, z), 2.6, PAPER, "y", 0.3, 0.03)
    for x in (-5.2, -0.2):
        stroke(x - 1.0, -47.5, x - 1.6, -42.5, 0.75, PAPER)
        stroke(x - 1.8, -42.6, x + 2.0, -42.4, 0.75, PAPER)
        stroke(x + 0.8, -45.5, x + 0.9, -39.6, 0.8, PAPER)
    return o


def roof(o, x, z, y, w, d, w2, d2, h, over, col, lift=0.9):
    """A curved tiled roof on walls w by d, up to a top w2 by d2: the corners turn up, the slope hangs like a sail."""
    n, m = 8, 5

    def edge(r, i, side):
        f = r / m
        a, b = (w / 2 + over) * (1 - f) + w2 / 2 * f, (d / 2 + over) * (1 - f) + d2 / 2 * f
        k = 2 * i / n - 1
        yy = y - 0.35 + h * (f ** 1.55) + lift * (abs(k) ** 3.2) * (1 - f) ** 2.2
        return [(x + k * a, yy, z - b), (x + a, yy, z + k * b), (x - k * a, yy, z + b), (x - a, yy, z - k * b)][side]
    for s in range(4):
        for r in range(m):
            for i in range(n):
                q = (edge(r, i, s), edge(r, i + 1, s), edge(r + 1, i + 1, s), edge(r + 1, i, s))
                o.quad(*q[::-1], col if i % 2 else mix(col, INK, 0.22))
        for i in range(n):   # the red board under the eave, and the soffit
            a, b = edge(0, i, s), edge(0, i + 1, s)
            dn = lambda p: (p[0] * 0.985 + x * 0.015, p[1] - 0.34, p[2] * 0.985 + z * 0.015)
            o.quad(a, b, dn(b), dn(a), RED)
            inn = lambda p: (x + (p[0] - x) * 0.72, y - 0.1, z + (p[2] - z) * 0.72)
            o.quad(dn(a), dn(b), inn(b), inn(a), TAR)
    for sx in (-1, 1):
        for sz in (-1, 1):   # hip ridges, a brass tip on each
            pts = []
            for r in range(m + 1):
                f = r / m
                pts.append((x + sx * ((w / 2 + over) * (1 - f) + w2 / 2 * f), y - 0.25 + h * f ** 1.55 + lift * (1 - f) ** 2.2, z + sz * ((d / 2 + over) * (1 - f) + d2 / 2 * f)))
            for a, b in zip(pts, pts[1:]):
                o.rod(a, b, 0.17, INK, 5)
            o.rod(pts[0], (pts[0][0] + sx * 0.35, pts[0][1] + 0.55, pts[0][2] + sz * 0.35), 0.17, BRASS, 5, 0.03)


def tower():
    """The keep on the deck: five floors, each smaller, under curved roofs, with a war-helmet's horns on top."""
    o, g = Part(), Part()
    x, z = 9.6, 1.0
    o.box(x, DECK - 0.1, z, 9.6, 4.6, 29, SLATE, taper=0.93)
    for k in range(5):   # courses of its stone foot
        for i in range(13):
            f = 1 - 0.07 * (k + 0.5) / 5
            for s in (-1, 1):
                if (i * 7 + k * 5) % 4 == 0:
                    o.box(x + s * 4.75 * f, DECK + 0.2 + 0.86 * k, z - 13 + 2.1 * i + (k % 2), 0.3, 0.7, 1.7, mix(SLATE, INK, 0.2))
    y = DECK + 4.5
    dims = [(8.6, 26, 3.5), (7.4, 20, 3.2), (6.2, 14.5, 3.0), (5.0, 9.6, 2.8), (3.9, 6.2, 2.6)]
    for n, (w, d, h) in enumerate(dims):
        o.box(x, y, z, w, h, d, NIGHT if n % 2 else INDIGO)
        for s in (-1, 1):   # posts, paper screens lit from inside
            m = int(d / 2.4)
            for i in range(m + 1):
                o.box(x + s * w / 2, y, z - d / 2 + d * i / m, 0.28, h, 0.28, INK)
            for i in range(m):
                c = z - d / 2 + d * (i + 0.5) / m
                p = Part()
                p.box(x + s * w / 2, y + 0.8, c, 0.24, h - 1.5, d / m - 0.75, AMBER if (i * 3 + n) % 5 < 3 else PAPER)
                (g if (i * 3 + n) % 5 < 3 else o).add(p)
                o.box(x + s * (w / 2 + 0.07), y + 0.8 + (h - 1.5) / 2, c, 0.2, 0.09, d / m - 0.75, INK)
                o.box(x + s * (w / 2 + 0.07), y + 0.8, c, 0.2, h - 1.5, 0.09, INK)
            o.box(x, y + 0.7, z + s * d / 2, w * 0.5, h - 1.3, 0.2, PAPER)
            for i in range(4):
                o.box(x - w * 0.25 + w * 0.5 * i / 3, y + 0.7, z + s * (d / 2 + 0.03), 0.12, h - 1.3, 0.24, INK)
        # A walk round it with a red rail.
        o.box(x, y - 0.18, z, w + 1.5, 0.22, d + 1.5, TAR)
        for s in (-1, 1):
            o.box(x + s * (w / 2 + 0.7), y + 0.75, z, 0.12, 0.12, d + 1.5, RED)
            o.box(x, y + 0.75, z + s * (d / 2 + 0.7), w + 1.5, 0.12, 0.12, RED)
            for i in range(int(d / 2) + 1):
                o.box(x + s * (w / 2 + 0.7), y, z - d / 2 + i * d / int(d / 2), 0.12, 0.8, 0.12, RED)
        nx = dims[n + 1] if n + 1 < len(dims) else (0.8, 3.4, 0)
        rise = 1.9 if n + 1 < len(dims) else 3.0
        roof(o, x, z, y + h, w, d, nx[0] + 0.6, nx[1] + 0.6, rise, 1.7 - 0.12 * n, mix(DUSK, SLATE, 0.35), 0.95)
        y += h + rise - 0.2
    # On the ridge: fish-tail ends and the helmet's horns, a crescent of brass.
    o.box(x, y + 0.1, z, 0.9, 0.5, 4.0, INK)
    n = 22
    for i in range(n):
        a, b = math.pi * (1.12 + 0.76 * 0) + 0, 0
        t0, t1 = -0.32 + (math.pi + 0.64) * i / n, -0.32 + (math.pi + 0.64) * (i + 1) / n
        f = lambda t: math.sin((t + 0.32) / (math.pi + 0.64) * math.pi) ** 0.75
        cy = y + 5.0
        pt = lambda t, r: (cy - r * math.sin(t), z + r * math.cos(t))
        w0, w1 = 0.95 * f(t0) + 0.02, 0.95 * f(t1) + 0.02
        for s in (-1, 1):
            q = [(x + s * 0.02, *pt(t0, 3.6 + w0 * 0.6)), (x + s * 0.02, *pt(t1, 3.6 + w1 * 0.6)), (x + s * 0.3 * f(t1), *pt(t1, 3.6)), (x + s * 0.3 * f(t0), *pt(t0, 3.6))]
            r = [(x + s * 0.3 * f(t0), *pt(t0, 3.6)), (x + s * 0.3 * f(t1), *pt(t1, 3.6)), (x + s * 0.02, *pt(t1, 3.6 - w1 * 0.6)), (x + s * 0.02, *pt(t0, 3.6 - w0 * 0.6))]
            for qq in (q, r):
                o.quad(*(qq if s < 0 else qq[::-1]), BRASS)
    o.rod((x, y + 0.4, z), (x, y + 9.5, z), 0.16, INK, 6, 0.08)
    o.lathe((x, y + 3.6, z), [(0.0, 0, JADE), (0.75, 0.6, JADE), (0.0, 1.5, JADE)], 8)
    # The turrets: three bamboo barrels under a straw hat of iron plates.
    for tz, turn in ((-24.0, -0.5), (28.5, 0.6)):
        t = Part()
        t.lathe((0, 0, 0), [(3.0, 0, SLATE), (2.8, 0.7, INK), (2.3, 0.8, INDIGO), (2.2, 2.3, INK), (3.7, 2.2, mix(BRASS, INK, 0.45)), (2.3, 3.2, mix(BRASS, INK, 0.3)), (0.8, 4.35, RED), (0.0, 4.7, RED)], 14)
        for k in (-1, 0, 1):
            t.rod((k * 0.95, 1.6, -1.6), (k * 1.05, 2.5, -7.2), 0.36, PINE, 8, 0.33)
            for j in (0.35, 0.65, 0.98):
                p = np.array((k * 0.95, 1.6, -1.6)) + j * (np.array((k * 1.05, 2.5, -7.2)) - np.array((k * 0.95, 1.6, -1.6)))
                t.rod(p, p + np.array((k * 0.002, 0.03, -0.2)), 0.44, BRASS, 8)
        o.add(t, (x + 0.2, DECK, tz), turn)
    # Tall banners along the starboard edge, where nothing has to be pushed.
    for i, bz in enumerate((-36, -31, 19.5, 38, 44, 50)):
        bx = min(12.4, ship_half(bz) - 0.6)
        o.rod((bx, DECK, bz), (bx, DECK + 7.2, bz), 0.12, INK, 6)
        o.rod((bx, DECK + 7.0, bz), (bx, DECK + 7.0, bz + 1.7), 0.07, INK, 5)
        g2 = [[(bx + 0.22 * math.sin(r * 0.9 + i) * r / 7, DECK + 6.9 - 0.72 * r, bz + 0.15 + 1.4 * c) for c in (0, 1)] for r in range(8)]
        o.sheet(g2, lambda r, c, i=i: (RED if i % 2 else PAPER) if r not in (2, 3) else INK)
    # Lanterns on the foot's corners, and by the stair's head.
    for lx, lz in ((4.6, -14.5), (4.6, 16.5), (-12.0, 4.0), (-12.0, 11.2)):
        o.rod((lx, DECK, lz), (lx, DECK + 2.7, lz), 0.1, INK, 6)
        o.lathe((lx, DECK + 2.65, lz), [(0.42, 0.72, INK), (0.12, 0.95, INK), (0, 1.0, INK)], 8)
        o.lathe((lx, DECK + 2.65, lz), [(0, -0.12, INK), (0.3, -0.1, INK), (0.3, 0.02, INK)], 8)
        g.lathe((lx, DECK + 2.65, lz), [(0.26, 0.0, AMBER), (0.38, 0.35, AMBER), (0.26, 0.72, AMBER)], 8)
    return o, g


def stair():
    """The stair up the port side from the landing stage, on brackets."""
    o = Part()
    n = 30
    for i in range(n):
        f = (i + 0.5) / n
        z, y = 32 - 24 * f, 0.6 + (DECK - 0.6) * (i + 1) / n
        o.box(-14.3, y - 0.34, z, 2.5, 0.3, 24 / n + 0.06, WOOD if i % 2 else WOOD_LIT)
    for i in range(9):
        f = i / 8
        z, y = 32 - 24 * f, 0.6 + (DECK - 0.6) * f
        o.box(-15.6, y - 0.6, z, 0.16, 1.7, 0.16, RED)
        o.rod((-15.5, y - 0.5, z), (-10.6, y - 2.0, z), 0.14, INK, 5)
        if i:
            g = f - 1 / 8
            o.rod((-15.6, 0.6 + (DECK - 0.6) * g + 1.05, 32 - 24 * g), (-15.6, y + 1.05, z), 0.07, BRASS, 5)
            o.rod((-15.6, 0.6 + (DECK - 0.6) * g - 0.45, 32 - 24 * g), (-15.6, y - 0.45, z), 0.16, INK, 5)
    o.box(-16.5, 0.2, 34.5, 9.0, 0.4, 7.0, WOOD, WOOD_LIT)
    for sx in (-20.4, -13.0):
        for sz in (31.6, 37.4):
            o.rod((sx, -2.5, sz), (sx, 1.5, sz), 0.22, INK, 7)
            o.lathe((sx, 1.45, sz), [(0.26, 0, BRASS), (0.2, 0.2, BRASS), (0, 0.3, BRASS)], 7)
    o.box(-14.0, DECK - 0.35, 7.2, 3.2, 0.33, 2.6, WOOD_LIT)
    return o


def dragon():
    """The head on the prow, bigger than a cottage."""
    p = [("ell", INDIGO, (0, 0, 0.4), (1.5, 1.35, 1.9)), ("cap", INDIGO, (0, -0.3, -0.8), (0, -0.55, -3.6), 1.1, 0.72),
         ("ell", INDIGO, (0, -0.2, -3.9), (0.85, 0.55, 0.6)), ("cap", NIGHT, (0, -1.35, -0.3), (0, -2.0, -3.2), 0.75, 0.42),
         ("cap", INDIGO, (0, -0.6, 1.4), (0, -3.6, 4.2), 1.5, 1.7)]
    p += pair(("cap", DUSK, (0.5, 1.0, -1.7), (1.25, 1.25, 0.6), 0.34, 0.5), ("ell", INDIGO, (0.5, 0.12, -4.0), (0.32, 0.3, 0.36)),
              ("cap", BRASS, (0.75, 1.0, 0.8), (1.35, 2.5, 2.2), 0.36, 0.24, {"k": 0.05, "over": 0.05}), ("cap", BRASS, (1.35, 2.5, 2.2), (1.2, 3.5, 3.6), 0.24, 0.05, {"k": 0.05}),
              ("cap", RED, (1.1, -0.6, 0.4), (1.9, -0.9, 2.2), 0.4, 0.08, {"k": 0.1, "over": 0.05}), ("cap", RED, (1.1, 0.1, 0.8), (2.0, 0.3, 2.8), 0.42, 0.08, {"k": 0.1, "over": 0.05}),
              ("cap", RED, (0.9, -1.5, 0.3), (1.5, -2.2, 1.9), 0.4, 0.08, {"k": 0.1, "over": 0.05}),
              ("cap", BRASS, (0.6, -0.2, -4.2), (1.5, 0.0, -3.4), 0.1, 0.09, {"k": 0.04}), ("cap", BRASS, (1.5, 0.0, -3.4), (2.3, -0.7, -1.8), 0.09, 0.05, {"k": 0.04}),
              ("ell", JADE, (0.98, 0.72, -1.35), (0.32, 0.3, 0.36), {"k": 0.02, "over": 0.06}))
    for i in range(5):
        p += pair(("cap", PAPER, (0.66 - 0.05 * i, -0.8 - 0.05 * i, -1.5 - 0.5 * i), (0.66 - 0.05 * i, -1.3 - 0.06 * i, -1.6 - 0.5 * i), 0.15, 0.03, {"k": 0.02, "over": 0.06}))
        p += pair(("cap", PAPER, (0.55 - 0.05 * i, -1.35 - 0.12 * i, -1.3 - 0.45 * i), (0.6 - 0.05 * i, -0.98 - 0.12 * i, -1.4 - 0.45 * i), 0.12, 0.03, {"k": 0.02, "over": 0.06}))
    p.append(("cap", RED, (0, -1.25, -0.8), (0, -1.45, -2.9), 0.36, 0.2, {"k": 0.03, "over": 0.05}))
    for i in range(6):
        p.append(("cap", RED, (0, 1.2 - 0.05 * i * i, 0.2 + 0.65 * i), (0, 2.2 - 0.12 * i * i, 0.9 + 0.75 * i), 0.36, 0.06, {"k": 0.08, "over": 0.04}))
    return blob(p, 0.11, 5200, 0.22)


# ---------------------------------------------------------------- the griffins

def griffin():
    """A griffin standing, its wings apart (wing()): an owl-browed eagle in front, a moor lion behind, a red harness on it."""
    F, D, L, L2, T = "8E7B66", "5C4F48", "B99A6B", "D9C7A2", "4A3B36"   # feathers, dark feathers, lion, belly, tuft
    p = [("ell", L, (0, 1.22, 0.55), (0.46, 0.46, 0.85)), ("ell", F, (0, 1.36, -0.42), (0.52, 0.58, 0.62)), ("ell", L2, (0, 1.12, -0.62), (0.38, 0.46, 0.46), {"over": -0.02}),
         ("cap", F, (0, 1.6, -0.62), (0, 2.12, -0.98), 0.4, 0.3), ("ell", PAPER, (0, 2.3, -1.12), (0.31, 0.31, 0.36), {"k": 0.1}),
         ("cap", BRASS, (0, 2.27, -1.4), (0, 2.2, -1.72), 0.15, 0.1, {"k": 0.03, "over": 0.03}), ("cap", BRASS, (0, 2.2, -1.72), (0, 2.02, -1.78), 0.1, 0.03, {"k": 0.03, "over": 0.03}),
         ("cap", BRASS, (0, 2.13, -1.36), (0, 2.08, -1.6), 0.09, 0.05, {"k": 0.02, "over": 0.02}),
         ("cap", RED, (0, 1.38, -0.02), (0, 1.36, 0.02), 0.6, 0.6, {"k": 0.02, "over": 0.02}) if False else ("ell", RED, (0, 1.33, 0.08), (0.55, 0.57, 0.09), {"k": 0.02, "over": 0.03}),
         ("ell", BRASS, (0, 1.93, 0.08), (0.12, 0.12, 0.12), {"k": 0.02, "over": 0.03}),
         ("cap", L, (0, 1.35, 1.3), (0, 1.15, 1.95), 0.12, 0.08), ("cap", L, (0, 1.15, 1.95), (0, 1.5, 2.45), 0.08, 0.06), ("ell", T, (0, 1.68, 2.56), (0.16, 0.27, 0.18), {"k": 0.05})]
    p += pair(("cap", PAPER, (0.12, 2.52, -1.22), (0.3, 2.78, -0.86), 0.1, 0.02, {"k": 0.04}), ("ell", INK, (0.235, 2.36, -1.31), (0.07, 0.08, 0.08), {"k": 0.01, "over": 0.03}),
              ("cap", D, (0.09, 2.5, -1.42), (0.29, 2.5, -1.24), 0.05, 0.07, {"k": 0.02, "over": 0.03}),
              ("ell", F, (0.42, 1.28, -0.55), (0.2, 0.4, 0.28)), ("cap", D, (0.38, 1.05, -0.62), (0.4, 0.5, -0.68), 0.17, 0.1), ("cap", BRASS, (0.4, 0.52, -0.68), (0.4, 0.12, -0.74), 0.085, 0.08, {"k": 0.03}),
              ("cap", BRASS, (0.4, 0.09, -0.74), (0.4, 0.06, -1.04), 0.09, 0.04, {"k": 0.03}), ("cap", BRASS, (0.4, 0.09, -0.74), (0.56, 0.06, -0.96), 0.08, 0.04, {"k": 0.03}), ("cap", BRASS, (0.4, 0.09, -0.74), (0.24, 0.06, -0.96), 0.08, 0.04, {"k": 0.03}),
              ("ell", L, (0.36, 1.02, 1.0), (0.26, 0.48, 0.42)), ("cap", L, (0.4, 0.72, 0.86), (0.4, 0.5, 1.22), 0.17, 0.11), ("cap", L, (0.4, 0.5, 1.22), (0.4, 0.14, 1.06), 0.11, 0.1), ("ell", L2, (0.4, 0.1, 0.92), (0.14, 0.1, 0.24)))
    for i in range(7):   # the ruff
        a = -1.2 + 2.4 * i / 6
        p.append(("cap", F if i % 2 else D, (0.34 * math.sin(a), 1.95 - 0.1 * math.cos(a), -0.86 - 0.24 * math.cos(a)), (0.5 * math.sin(a), 1.52, -0.8 - 0.36 * math.cos(a)), 0.13, 0.03, {"k": 0.04}))
    return blob(p, 0.042, 3800, 0.09)


def wing():
    """The right wing held out along +x from its shoulder; the script turns and folds it. Three rows of feathers."""
    o = Part()
    F, D, P = "8E7B66", "5C4F48", "D9C7A2"
    o.add(blob([("cap", F, (0, 0, 0), (1.15, 0.16, -0.28), 0.16, 0.11), ("cap", F, (1.15, 0.16, -0.28), (2.3, 0.1, 0.0), 0.11, 0.05)], 0.05, 500, 0.05))
    arm = lambda t: np.array((1.15 * t * 2, 0.16 * t * 2, -0.28 * t * 2)) if t < 0.5 else np.array((1.15 + 1.15 * (t - 0.5) * 2, 0.16 - 0.06 * (t - 0.5) * 2, -0.28 + 0.28 * (t - 0.5) * 2))
    for n, reach, y, col, k in ((11, 1.35, 0.0, D, 1.0), (9, 0.92, 0.045, F, 0.97), (7, 0.5, 0.085, P, 0.94)):
        for i in range(n):
            t = i / (n - 1) * k
            a = arm(t)
            turn = 0.05 + 1.12 * t ** 1.6
            d = np.array((math.sin(turn), -0.04, math.cos(turn)))
            s = np.array((math.cos(turn), 0, -math.sin(turn)))
            ln = reach * (0.8 + 0.5 * t)
            w = 0.17
            up = np.array((0, 1, 0))
            pts = [a - s * w * 0.8, a + d * ln * 0.72 - s * w, a + d * ln, a + d * ln * 0.72 + s * w, a + s * w * 0.8]
            ridge = [a + up * 0.05, a + d * ln * 0.72 + up * 0.035]
            low = [q + up * (y - 0.03) for q in pts]
            hi = [q + up * (y + 0.0) for q in pts]
            rd = [q + up * (y + 0.0) for q in ridge]
            tip = mix(col, INK, 0.45) if reach > 1 else col
            t3 = lambda *q: tuple(map(tuple, q))
            o.tri(*t3(hi[0], hi[1], rd[1]), col); o.tri(*t3(hi[0], rd[1], rd[0]), col)
            o.tri(*t3(hi[1], hi[2], rd[1]), tip); o.tri(*t3(hi[2], hi[3], rd[1]), tip)
            o.tri(*t3(hi[3], hi[4], rd[1]), col); o.tri(*t3(hi[4], rd[0], rd[1]), col)
            c2 = mix(col, PAPER, 0.25)
            for q in ((0, 4, 3), (0, 3, 1), (1, 3, 2)):
                o.tri(*t3(low[q[0]], low[q[1]], low[q[2]]), c2)
    return o


# ---------------------------------------------------------------- the Major, the kite and the family

def person(cloth, sash, hair, h, hat=None, robe=None, bun=False, seat=False):
    """A small figure in a wrapped coat: head big, hands in sleeves. Feet at 0, looking to -z."""
    skin = "D9A982"
    k = h
    robe = robe or mix(cloth, INK, 0.35)
    p = [("cap", robe, (0, 0.1 * k, 0), (0, 0.42 * k, 0), 0.155 * k, 0.12 * k), ("cap", cloth, (0, 0.42 * k, 0), (0, 0.63 * k, 0.0), 0.135 * k, 0.1 * k, {"over": 0.01}),
         ("ell", sash, (0, 0.43 * k, 0), (0.15 * k, 0.045 * k, 0.15 * k), {"k": 0.01, "over": 0.02}), ("ell", skin, (0, 0.81 * k, -0.01), (0.115 * k, 0.13 * k, 0.12 * k), {"k": 0.02}),
         ("ell", hair, (0, 0.86 * k, 0.03 * k), (0.13 * k, 0.115 * k, 0.13 * k), {"k": 0.01, "over": -0.005})]
    p += pair(("cap", cloth, (0.11 * k, 0.6 * k, 0), (0.15 * k, 0.4 * k, -0.07 * k), 0.055 * k, 0.065 * k, {"k": 0.02}), ("ell", skin, (0.13 * k, 0.36 * k, -0.1 * k), (0.035 * k, 0.035 * k, 0.035 * k), {"k": 0.01}),
              ("ell", INK, (0.07 * k, 0.03 * k, -0.04 * k), (0.05 * k, 0.035 * k, 0.09 * k), {"k": 0.01}))
    if bun:
        p.append(("ell", hair, (0, 0.98 * k, 0.07 * k), (0.06 * k, 0.055 * k, 0.06 * k), {"k": 0.02}))
    o = blob(p, 0.02 * max(k, 0.8), 760, 0.03, True)
    for s in (-1, 1):   # eyes, brows and a line of a mouth
        o.add(blob([("ell", INK, (s * 0.046 * k, 0.8 * k, -0.119 * k), (0.017 * k, 0.026 * k, 0.012 * k))], 0.009 * k, 40))
        o.box(s * 0.047 * k, 0.838 * k, -0.118 * k, 0.045 * k, 0.009 * k, 0.012 * k, hair)
    o.box(0, 0.744 * k, -0.112 * k, 0.04 * k, 0.007 * k, 0.012 * k, "8A4B3C")
    if hat:
        o.lathe((0, 0.9 * k, 0), [(0.0, -0.02, hat), (0.25 * k, -0.04 * k, hat), (0.12 * k, 0.07 * k, hat), (0.0, 0.16 * k, hat)], 10)
    return o


KIN = [dict(cloth="7D8FA8", sash=RED, hair="1A1620", h=1.5, bun=True), dict(cloth="B3563C", sash=INK, hair="1A1620", h=1.16), dict(cloth=PINE, sash=PAPER, hair="1A1620", h=1.04, hat="CDB67C"),
       dict(cloth=BRASS, sash=INDIGO, hair="1A1620", h=0.92), dict(cloth=DUSK, sash=RED, hair="1A1620", h=0.82, bun=True), dict(cloth=PAPER, sash=RED, hair="1A1620", h=0.66),
       dict(cloth="B9A57A", sash=PINE, hair="1A1620", h=1.62)]   # the last: the Major at the kite's cords, seen from afar


def kite():
    """The Major's two-seat kite: a paper bird on bamboo, patched, a basket under it. Skids at 0, nose to -z."""
    o = Part()
    span, y0 = 5.2, 2.75
    n = 12

    def top(i, j):
        """i across (-n..n), j along the chord (0 front to 4 back)."""
        f = i / n
        a = abs(f)
        front = -1.5 + 1.75 * a ** 1.4
        chord = 2.9 - 1.95 * a ** 1.2
        zc = front + chord * j / 4 + (0.22 * abs(math.sin(a * math.pi * 3)) if j == 4 else 0)
        yc = y0 + 0.34 * math.sin(math.pi * min(1, j / 4 * 0.9 + 0.08)) + 0.75 * a ** 1.6 - 0.1 * abs(math.sin(a * math.pi * 3)) * (j / 4)
        return (span * f, yc, zc)
    grid = [[top(i, j) for j in range(5)] for i in range(-n, n + 1)]

    def col(i, j):
        k = abs(i + 0.5 - n) / n
        if k > 0.86:
            return RED
        if 0.32 < k < 0.45:
            return INDIGO
        return {(7, 2): "C9BC98", (15, 1): "C9BC98", (18, 3): "B9AC8A", (5, 1): "B9AC8A"}.get((i, j), PAPER)
    o.sheet([r[::-1] for r in grid], lambda i, j: col(i, 3 - j))
    bam = "A98F55"
    for i in range(-n, n):
        o.rod(grid[i + n][0], grid[i + n + 1][0], 0.06, bam, 5)
    for i in (-12, -8, -4, 0, 4, 8, 12):
        for j in range(4):
            a, b = grid[i + n][j], grid[i + n][j + 1]
            o.rod((a[0], a[1] - 0.05, a[2]), (b[0], b[1] - 0.05, b[2]), 0.04, bam, 4)
    # Its tail, a spine to it, streamers.
    o.rod((0, y0 - 0.1, -1.9), (0, y0 + 0.1, 4.2), 0.07, bam, 6)
    for s in (-1, 1):
        o.sheet([[(0, y0 + 0.12, 3.0), (0, y0 + 0.12, 4.3)], [(s * 1.35, y0 + 0.5, 3.5), (s * 1.5, y0 + 0.5, 4.5)]], RED)
    o.sheet([[(0, y0, 3.2), (0, y0, 4.3)], [(0, y0 + 1.1, 3.9), (0, y0 + 1.0, 4.6)]], INDIGO)
    for k, s in enumerate((-1, 0, 1)):
        o.sheet([[(s * 0.5 + 0.25 * math.sin(i * 0.8 + k), y0 + 0.15 + 0.12 * math.sin(i * 0.9), 4.3 + 0.55 * i), (s * 0.5 + 0.2 + 0.25 * math.sin(i * 0.8 + k), y0 + 0.15 + 0.12 * math.sin(i * 0.9), 4.3 + 0.55 * i)] for i in range(7)], [RED, PAPER, RED][k])
    # The basket: wicker sides, red lashings, two bamboo skids.
    rim = [(-0.45, -1.0), (0.45, -1.0), (0.72, -0.4), (0.72, 1.6), (0.45, 2.0), (-0.45, 2.0), (-0.72, 1.6), (-0.72, -0.4)]
    for i in range(8):
        a, b = rim[i], rim[(i + 1) % 8]
        lo = lambda p: (p[0] * 0.86, 0.34, p[1] * 0.94)
        hi = lambda p, y=0.86: (p[0], y, p[1])
        o.quad(hi(a), hi(b), lo(b), lo(a), "9A7B4A")
        inn = lambda p: (p[0] * 0.88, 0.86, p[1] * 0.93)
        o.quad(inn(b), inn(a), lo(a), lo(b), "6E5735")
        o.rod(hi(a), hi(b), 0.08, bam, 5)
        o.tri(lo(a), lo(b), (0, 0.36, 0.5), "6E5735")
        o.tri(lo(b), lo(a), (0, 0.33, 0.5), "6E5735")
        if i % 2 == 0:
            o.rod(hi(a), (a[0] * 0.4, y0 - 0.02, a[1] * 0.9), 0.05, bam, 5)
            o.rod(hi(b), (a[0] * 0.4, y0 - 0.02, a[1] * 0.9), 0.05, bam, 5)
    for s in (-1, 1):
        o.rod((s * 0.62, 0.06, -1.5), (s * 0.62, 0.06, 2.3), 0.07, bam, 6)
        o.rod((s * 0.62, 0.06, -1.5), (s * 0.62, 0.42, -1.95), 0.07, bam, 6)
        for z in (-0.6, 1.5):
            o.rod((s * 0.62, 0.06, z), (s * 0.58, 0.4, z), 0.06, bam, 5)
            o.rod((s * 0.66, 0.6, z), (s * 0.7, 0.92, z), 0.13, RED, 6)
    return o


# ---------------------------------------------------------------- the quay

def boat():
    """A flat-nosed rowing boat with a lantern on a crook, 6 m long, the water at 0."""
    o, g = Part(), Part()
    n = 12
    sec = lambda t: (1.0 * math.sin(math.pi * (0.16 + 0.74 * t)) ** 0.7, 0.0 + 0.55 * (abs(t - 0.52) * 1.9) ** 2.4)
    rows = []
    for i in range(n + 1):
        t = i / n
        w, up = sec(t)
        z = -3.0 + 6.0 * t
        rows.append([(-w, 0.62 + up, z), (-w * 0.72, 0.0 + up, z), (0, -0.2 + up, z), (w * 0.72, 0.0 + up, z), (w, 0.62 + up, z)])
    for a, b in zip(rows, rows[1:]):
        for j in range(4):
            o.quad(a[j], b[j], b[j + 1], a[j + 1], [INDIGO, NIGHT, NIGHT, INDIGO][j])
            inn = lambda p: (p[0] * 0.9, p[1] + 0.07, p[2])
            o.quad(inn(a[j + 1]), inn(b[j + 1]), inn(b[j]), inn(a[j]), WOOD)
        for j in (0, 4):
            o.rod(a[j], b[j], 0.075, RED, 5)
    for e, s in ((rows[0], 1), (rows[-1], -1)):
        for j in range(3):
            q = (e[0], e[j + 1], e[j + 2])
            o.tri(*(q if s < 0 else q[::-1]), RED)
            o.tri(*(q[::-1] if s < 0 else q), WOOD)
    o.box(0, 0.12, -0.2, 1.5, 0.08, 4.0, WOOD_LIT)
    for z in (-1.4, 1.1):
        o.box(0, 0.42, z, 1.72, 0.09, 0.42, WOOD_LIT)
    o.rod((0.2, 0.6, 2.3), (-1.0, -0.4, 4.4), 0.05, WOOD_LIT, 5)
    o.rod((0, 0.8, -2.6), (0, 2.1, -2.9), 0.05, INK, 5)
    o.rod((0, 2.1, -2.9), (0, 2.15, -3.4), 0.05, INK, 5)
    g.lathe((0, 1.55, -3.4), [(0.0, 0, AMBER), (0.17, 0.05, AMBER), (0.24, 0.27, AMBER), (0.17, 0.5, AMBER), (0, 0.55, AMBER)], 8)
    return o, g


def quay():
    """The jetty and the stone head of the quay; the middle of the jetty at 0, the land to -x. Heights are the land's own."""
    o, g = Part(), Part()
    top = 1.2
    for i in range(27):
        o.box(-9.75 + 0.75 * i, top - 0.2, 0, 0.7, 0.2, 4.5, WOOD if i % 3 else WOOD_LIT, turn=0.012 * math.sin(i * 3.1))
    for i in range(6):
        for s in (-1, 1):
            x = -9 + 3.8 * i
            o.rod((x, -3.2, s * 2.05), (x, 1.9 + 0.25 * (i % 2), s * 2.05), 0.2, TAR, 7)
            o.lathe((x, 1.55, s * 2.05), [(0.25, 0, PAPER), (0.25, 0.14, PAPER), (0.2, 0.15, PAPER)], 7)
        o.rod((-9 + 3.8 * i, 0.75, -2.05), (-9 + 3.8 * i, 0.75, 2.05), 0.13, TAR, 5)
    # The quay's head, in courses, and the flags on top of it (land.gd `deck` keeps the same square, 640 to 644.6).
    for i in range(3):
        for j in range(13):
            o.box(-7.35 + 1.5 * i, top - 0.16, -12.05 + 2.0 * j + (i % 2) * 0.12, 1.46, 0.17 if abs(j - 6) > 1 else 0.12, 1.95, mix(SLATE, PAPER, 0.12 + 0.07 * ((i * 5 + j * 3) % 4)))
    for k in range(5):
        for i in range(14):
            o.box(-4.1 + 0.12 * ((i + k) % 2), -3.1 + 0.86 * k, -13 + 2 * i + (k % 2) * 0.9, 1.5, 0.83, 1.94, mix(SLATE, INK, 0.12 + 0.1 * ((i * 5 + k * 3) % 3)))
    for z, x in ((-12, -10.5), (12.5, -10.5)):
        for k in range(5):
            for i in range(8):
                o.box(-5.5 - 2 * i - (k % 2), -3.1 + 0.86 * k, z, 1.94, 0.83, 1.3, mix(SLATE, INK, 0.12 + 0.1 * ((i * 5 + k * 3) % 3)))
    # A red gate over the way down to the boats, a bell under it, lanterns either side.
    for s in (-1, 1):
        o.rod((-12, top - 0.3, s * 2.9), (-12, top + 5.0, s * 2.6), 0.26, RED, 8)
        o.lathe((-12, top - 0.3, s * 2.9), [(0.42, 0, INK), (0.36, 0.7, INK), (0.2, 0.72, INK)], 8)
        g.lathe((-12, top + 2.7, s * 1.9), [(0.0, 0, AMBER), (0.2, 0.05, AMBER), (0.32, 0.35, AMBER), (0.2, 0.68, AMBER), (0, 0.7, AMBER)], 8)
        o.rod((-12, top + 3.35, s * 1.9), (-12, top + 4.0, s * 1.9), 0.035, INK, 4)
    pts = [(-12, top + 5.05 + 0.6 * abs(k / 5) ** 2.4, k * 0.86) for k in range(-5, 6)]
    for a, b in zip(pts, pts[1:]):
        o.rod(a, b, 0.32, INK, 6)
        o.rod((a[0], a[1] - 0.42, a[2]), (b[0], b[1] - 0.42, b[2]), 0.2, RED, 6)
    o.box(-12, top + 3.95, 0, 0.36, 0.3, 6.6, RED)
    o.lathe((-12, top + 3.05, 0), [(0.0, 0.85, BRASS), (0.16, 0.85, BRASS), (0.27, 0.62, BRASS), (0.31, 0.2, BRASS), (0.4, 0.0, BRASS), (0.33, 0.0, INK), (0, 0.5, INK)][::-1], 10)
    # Crab pots, a coil of rope, a rack of drying squid.
    for i, (x, z) in enumerate(((-13.5, 8.4), (-12.6, 9.4), (-14.4, 9.3))):
        o.lathe((x, top, z), [(0.5, 0, "9A7B4A"), (0.55, 0.35, "7A6038"), (0.42, 0.62, "9A7B4A"), (0.12, 0.68, INK), (0, 0.6, INK)], 9)
    for k in range(3):
        o.lathe((-9.6, top + 0.13 * k, 4.6), [(0.3, 0.0, "C9BC98"), (0.62 - 0.05 * k, 0.02, "B9AC8A"), (0.62 - 0.05 * k, 0.12, "C9BC98"), (0.3, 0.13, "C9BC98")], 11)
    for x in (-19, -15.6):
        o.rod((x, top - 0.2, -8.5), (x, top + 2.3, -8.5), 0.09, INK, 5)
    o.rod((-19.3, top + 2.2, -8.5), (-15.3, top + 2.2, -8.5), 0.06, INK, 5)
    for i in range(6):
        x = -18.6 + 0.55 * i
        o.sheet([[(x - 0.12, top + 2.18, -8.5), (x + 0.12, top + 2.18, -8.5)], [(x - 0.2, top + 1.5, -8.42), (x + 0.2, top + 1.5, -8.42)], [(x - 0.05, top + 1.05, -8.5), (x + 0.05, top + 1.05, -8.5)]], "E4B7A0" if i % 2 else PAPER)
    # The boat office: one room under a curved roof.
    hx, hz = -16.5, 9.4
    o.box(hx, top - 0.5, hz, 5.4, 0.7, 4.4, SLATE)
    o.box(hx, top + 0.2, hz, 4.8, 2.7, 3.8, PAPER)
    for i in range(4):
        for s in (-1, 1):
            o.box(hx - 2.4 + 1.6 * i, top + 0.2, hz + s * 1.9, 0.2, 2.7, 0.2, INK)
    o.box(hx + 2.42, top + 0.2, hz, 0.14, 2.1, 1.2, INDIGO)
    for s in (-1, 1):
        o.box(hx + 2.4, top + 0.2, hz + s * 1.9, 0.2, 2.7, 0.2, INK)
        g.box(hx + 0.8 * s, top + 1.2, hz - 1.92, 1.0, 1.0, 0.1, AMBER)
    roof(o, hx, hz, top + 2.9, 4.8, 3.8, 2.6, 0.5, 1.7, 0.85, mix(DUSK, SLATE, 0.35), 0.5)
    o.rod((hx - 1.5, top + 4.6, hz), (hx + 1.5, top + 4.6, hz), 0.18, INK, 6)
    return o, g


def scroll():
    """The third note: a sheet of paper wound on a scabbard."""
    o = Part()
    o.rod((0, 0.08, -0.75), (0, 0.08, 0.75), 0.06, INK, 6)
    o.rod((0, 0.08, -0.2), (0, 0.08, 0.3), 0.11, PAPER, 8)
    o.rod((0, 0.08, 0.0), (0, 0.08, 0.08), 0.13, RED, 8)
    o.sheet([[(0.08, 0.05, -0.2), (0.08, 0.05, 0.3)], [(0.4, 0.02, -0.22), (0.42, 0.03, 0.28)], [(0.62, 0.1, -0.2), (0.66, 0.12, 0.26)]], PAPER)
    return o


# ---------------------------------------------------------------- the rival, and what is flown and thrown

R_LONG, R_DECK = 32.0, 7.0


def rival_half(z):
    """Half the Illumination's deck at z from her middle, the bow at -R_LONG: land.gd `deck` has the same sum."""
    return min(8.5, 0.6 * (z + R_LONG) + 1.0)


def rival():
    """The Illumination, the loudest ninja ship afloat: striped like a fair, a lattice tower on her, lamps on all of it."""
    o, g = Part(), Part()
    zs = [-32, -30, -28, -26, -24, -22, -19.5] + [-19.5 + 51.5 * i / 22 for i in range(1, 23)]
    rows = [(7.0, 1.0, 0.0), (6.1, 0.99, 0.4), (3.6, 0.9, 1.8), (1.2, 0.8, 3.0), (-0.1, 0.76, 3.4), (-2.6, 0.62, 4.4)]

    def at(z, r, s):
        y, w, back = rows[r]
        k = (z + 32) / 64
        return (s * rival_half(z) * w, y, z + back * (1 - k) ** 2 - back * 0.3 * k ** 3)
    for i, (a, b) in enumerate(zip(zs, zs[1:])):
        for r in range(5):
            col = [BRASS, RED if i % 2 else PAPER, RED if i % 2 else PAPER, INK, INK][r]
            for s in (-1, 1):
                q = (at(a, r, s), at(b, r, s), at(b, r + 1, s), at(a, r + 1, s))
                o.quad(*(q[::-1] if s < 0 else q), col)
        for k in range(8):
            f = lambda z, j: (rival_half(z) * (j / 4 - 1), R_DECK, z)
            o.quad(f(a, k), f(b, k), f(b, k + 1), f(a, k + 1), WOOD if k % 2 else WOOD_LIT)
        for s in (-1, 1):
            o.rod((s * rival_half(a), R_DECK, a), (s * rival_half(b), R_DECK, b), 0.2, BRASS, 5)
            c = 0.5 * (a + b)
            g.lathe((s * (rival_half(c) + 0.12), R_DECK - 0.62, at(c, 1, 1)[2]), [(0, -0.2, AMBER), (0.24, 0.0, AMBER), (0, 0.24, AMBER)], 6)
    for r in range(5):
        for e, flip in ((-32, False), (32, True)):
            q = (at(e, r + 1, -1), at(e, r + 1, 1), at(e, r, 1), at(e, r, -1))
            o.quad(*(q if flip else q[::-1]), [BRASS, RED, PAPER, INK, INK][r])
    # A grin across the bow, and two eyes under brass brows: she has seen herself in the water and approves.
    def on(z, y, s, out):
        ys = [r[0] for r in rows][::-1]
        k = (z + 32) / 64
        w, back = np.interp(y, ys, [r[1] for r in rows][::-1]), np.interp(y, ys, [r[2] for r in rows][::-1])
        return (s * (rival_half(z) * w + out), y, z + back * (1 - k) ** 2 - out * 0.5)
    for s in (-1, 1):
        def patch(z0, z1, low, high, col, out, n=1):
            for i in range(n):
                a, b = z0 + (z1 - z0) * i / n, z0 + (z1 - z0) * (i + 1) / n
                q = (on(a, low(a), s, out), on(b, low(b), s, out), on(b, high(b), s, out), on(a, high(a), s, out))
                o.quad(*(q if s < 0 else q[::-1]), col)
        low = lambda z: 1.6 + 0.021 * (z + 32) ** 2
        high = lambda z: 3.7 + 0.012 * (z + 32) ** 2 - 0.0011 * (z + 32) ** 3
        patch(-31.9, -19.6, lambda z: low(z) - 0.22, lambda z: high(z) + 0.22, INK, 0.1, 10)
        for k in range(9):
            z = -31.8 + 1.33 * k
            patch(z, z + 1.17, low, high, "FFF6DC", 0.17)
        patch(-28.6, -23.4, lambda z: 4.75, lambda z: 4.8 + 1.5 * max(0.0, 1 - ((z + 26) / 2.7) ** 2) ** 0.5, INK, 0.14, 8)
        patch(-29.2, -22.6, lambda z: 6.25 + 0.05 * (z + 29), lambda z: 6.7 + 0.05 * (z + 29), BRASS, 0.3, 4)
        g.lathe(on(-26.2, 5.0, s, 0.1), [(0, 0, JADE), (0.42, 0.25, JADE), (0.42, 0.7, JADE), (0, 0.95, JADE)], 8)
    # Foam at the waterline (the sea's own shader knows only the Midnight).
    for s in (-1, 1):
        for a, b in zip(zs, zs[1:]):
            f = lambda z, k: (s * (rival_half(z) * 0.77 + k), Y_SEA, z + 3.4 * (1 - (z + 32) / 64) ** 2)
            w = lambda z: 0.55 + 0.3 * math.sin(z * 1.3)
            q = (f(a, 0), f(b, 0), f(b, w(b)), f(a, w(a)))
            o.quad(*(q if s > 0 else q[::-1]), "DBD4BD")
    # The tower: four red legs drawing in, crossed all the way, three walks, a small hall between its feet.
    tz, top = 20.0, 27.0
    wide = lambda y: 3.6 * (1 - y / top) ** 1.5 + 0.55
    hs = [0, 3.2, 6.2, 9.0, 11.6, 14.0, 16.4, 18.8, 21.2, 23.6]
    leg = lambda y, sx, sz: (sx * wide(y), R_DECK + y, tz + sz * wide(y))
    for a, b in zip(hs, hs[1:]):
        for sx, sz, tx, tz2 in ((-1, -1, 1, -1), (1, -1, 1, 1), (1, 1, -1, 1), (-1, 1, -1, -1)):
            o.rod(leg(a, sx, sz), leg(b, sx, sz), 0.2, RED, 5)
            o.rod(leg(a, sx, sz), leg(b, tx, tz2), 0.09, BRASS, 4)
            o.rod(leg(a, tx, tz2), leg(b, sx, sz), 0.09, BRASS, 4)
            o.rod(leg(b, sx, sz), leg(b, tx, tz2), 0.12, RED, 4)
            g.lathe(leg(b, sx, sz), [(0, -0.3, AMBER), (0.27, 0, AMBER), (0, 0.32, AMBER)], 6)
    for y in (9.0, 16.4, 23.6):
        w = 2 * wide(y) + 1.6
        o.box(0, R_DECK + y, tz, w, 0.22, w, TAR, WOOD_LIT)
        for s in (-1, 1):
            o.box(s * w / 2, R_DECK + y + 0.75, tz, 0.1, 0.1, w, BRASS)
            o.box(0, R_DECK + y + 0.75, tz + s * w / 2, w, 0.1, 0.1, BRASS)
            for sz in (-1, 1):
                o.box(s * w / 2, R_DECK + y, tz + sz * w / 2, 0.14, 0.85, 0.14, BRASS)
    for sx in (-1, 1):
        for sz in (-1, 1):
            o.rod((sx * 0.75, R_DECK + 23.7, tz + sz * 0.75), (sx * 0.75, R_DECK + 26.2, tz + sz * 0.75), 0.1, RED, 5)
    roof(o, 0, tz, R_DECK + 26.2, 2.0, 2.0, 0.2, 0.2, 1.9, 0.75, "2F6B62", 0.55)
    o.rod((0, R_DECK + 27.4, tz), (0, R_DECK + 31.5, tz), 0.09, BRASS, 5, 0.03)
    g.lathe((0, R_DECK + 24.2, tz), [(0, 0, AMBER), (0.45, 0.2, AMBER), (0.6, 0.9, AMBER), (0.45, 1.6, AMBER), (0, 1.8, AMBER)], 8)
    o.box(0, R_DECK, tz, 5.4, 3.0, 5.4, PAPER)
    for s in (-1, 1):
        for k in range(5):
            o.box(s * 2.7, R_DECK, tz - 2.7 + 1.35 * k, 0.24, 3.0, 0.24, INK)
            o.box(-2.7 + 1.35 * k, R_DECK, tz + s * 2.7, 0.24, 3.0, 0.24, INK)
        g.box(0, R_DECK + 0.9, tz + s * 2.72, 2.2, 1.3, 0.1, AMBER)
        g.box(s * 2.72, R_DECK + 0.9, tz, 0.1, 1.3, 2.2, AMBER)
    roof(o, 0, tz, R_DECK + 3.0, 5.4, 5.4, 4.0, 4.0, 1.0, 1.1, "2F6B62", 0.6)
    # Strings of lanterns from the tower down to bow and stern and to the four corners.
    ends = [(0, 7.6, -30), (0, 8.0, 31), (7.6, 7.6, -10), (-7.6, 7.6, -10), (7.6, 7.6, 30), (-7.6, 7.6, 30)]
    cols = [AMBER, "FF7A5A", JADE, "FFE9A8"]
    for m, e in enumerate(ends):
        a, b = np.array((0, R_DECK + 24.6, tz)), np.array(e, float)
        n = int(np.linalg.norm(b - a) / 2.1)
        pts = [a + (b - a) * k / n - np.array((0, 3.2 * math.sin(math.pi * k / n), 0)) for k in range(n + 1)]
        for k, (p, q) in enumerate(zip(pts, pts[1:])):
            o.rod(tuple(p), tuple(q), 0.035, INK, 3)
            if k:
                g.lathe(tuple(p - np.array((0, 0.62, 0))), [(0, 0, cols[(k + m) % 4]), (0.24, 0.12, cols[(k + m) % 4]), (0.24, 0.42, cols[(k + m) % 4]), (0, 0.55, cols[(k + m) % 4])], 6)
    # Drums, a barrel organ of bamboo pipes, bunting on the rail.
    for i, h in enumerate((2.6, 2.2, 1.9, 1.7, 1.5, 1.35)):
        o.rod((-6.9, R_DECK, 1.5 + 0.42 * i), (-6.9, R_DECK + h, 1.5 + 0.42 * i), 0.19, PINE if i % 2 else "A98F55", 7)
    o.box(-6.9, R_DECK, 2.55, 0.9, 0.9, 2.9, RED, BRASS)
    for z in (-3.0, 2.6):
        o.lathe((6.8, R_DECK, z), [(0.75, 0, RED), (0.95, 0.6, RED), (0.75, 1.2, BRASS), (0.72, 1.24, PAPER), (0, 1.24, PAPER)], 12)
    return o, g


Y_SEA = 0.02   # the water where the ship's own 0 is (land.gd WATER_Y is a little under it: sea_rival.gd sets her down on it)


def whirl():
    """The wheel of lamps that turns on the face of her tower, its middle at 0, facing -z."""
    o = Part()
    cols = [AMBER, RED, "FFE9A8", JADE]
    for i in range(12):
        a = 2 * math.pi * i / 12
        d = np.array((math.cos(a), math.sin(a), 0))
        for k in range(1, 5):
            r = 0.75 * k
            p = d * r + np.array((0.25 * k * k * 0.12 * -math.sin(a), 0.25 * k * k * 0.12 * math.cos(a), 0))
            o.lathe((p[0], p[1] - 0.14, 0), [(0, 0, cols[(i + k) % 4]), (0.09 + 0.035 * k, 0.14, cols[(i + k) % 4]), (0, 0.28, cols[(i + k) % 4])], 6)
    return o


def ring():
    """A hoop of red cane to fly through, 8 wide, its middle at 0 and its way along z; lanterns hang round it."""
    o, g = Part(), Part()
    n = 20
    p = [(4.0 * math.cos(2 * math.pi * i / n), 4.0 * math.sin(2 * math.pi * i / n), 0) for i in range(n)]
    for i in range(n):
        o.rod(p[i], p[(i + 1) % n], 0.13, RED if i % 5 else INK, 6)
        if i % 2 == 0:
            q = (p[i][0], p[i][1] - 0.75, 0)
            g.lathe(q, [(0, 0, AMBER), (0.2, 0.06, AMBER), (0.32, 0.32, AMBER), (0.2, 0.58, AMBER), (0, 0.64, AMBER)], 7)
    for k in range(3):   # streamers off the bottom
        x = -1.0 + k
        o.sheet([[(x - 0.12, -3.9 + 0.1 * abs(k - 1) - 0.5 * i, 0.12 * math.sin(i * 1.1 + k)), (x + 0.12, -3.9 + 0.1 * abs(k - 1) - 0.5 * i, 0.12 * math.sin(i * 1.1 + k))] for i in range(5)], PAPER if k == 1 else RED)
    return o, g


def rack():
    """A rack of six festival rockets on a tilting frame, looking up to -z."""
    o = Part()
    o.box(0, 0, 0.2, 2.5, 0.35, 2.0, RED, BRASS)
    for s in (-1, 1):
        o.rod((s * 1.1, 0.3, 0.9), (s * 1.1, 2.3, -0.1), 0.1, INK, 5)
        o.rod((s * 1.1, 0.3, -0.7), (s * 1.1, 1.3, 0.35), 0.1, INK, 5)
    for i in range(6):
        x, up = -0.75 + 0.75 * (i % 3), 0.62 * (i // 3)
        a, b = np.array((x, 0.55 + up, 0.75)), np.array((x, 2.0 + up, -0.75))
        o.rod(tuple(a), tuple(b), 0.2, PAPER if i % 2 else BRASS, 7)
        o.rod(tuple(b), tuple(b + (b - a) * 0.22), 0.29, RED, 7, 0.02)
    return o


def rocket():
    """One rocket in flight, nose to -z, and the star its powder makes."""
    o, g = Part(), Part()
    o.rod((0, 0, 0.6), (0, 0, -0.5), 0.15, PAPER, 7)
    o.rod((0, 0, -0.5), (0, 0, -1.05), 0.26, RED, 7, 0.02)
    o.rod((0, -0.17, 1.9), (0, -0.17, 0.1), 0.03, WOOD_LIT, 4)
    for i in range(9):
        a = 2 * math.pi * i / 9
        for t in (0.0, 1.0):
            d = np.array((math.cos(a + t * 0.35) * math.cos(t * 1.0), math.sin(a + t * 0.35) * math.cos(t), math.sin(t) * (1 if i % 2 else -1)))
            g.rod(tuple(d * 0.25), tuple(d * (1.0 if i % 2 else 0.72)), 0.09, [AMBER, "FF7A5A", "FFE9A8"][i % 3], 4, 0.01)
    return o, g


def barrel():
    """A barrel of herring with more in it than fit."""
    o = Part()
    o.lathe((0, 0, 0), [(0, 0, INK), (0.36, 0, WOOD), (0.42, 0.16, INK), (0.44, 0.24, WOOD_LIT), (0.45, 0.55, INK), (0.44, 0.63, WOOD), (0.37, 0.85, TAR), (0.32, 0.8, TAR), (0, 0.8, TAR)], 10)
    for i in range(6):
        o.add(herring(), (0.2 * math.cos(i * 1.05), 0.78 + 0.05 * (i % 2), 0.2 * math.sin(i * 1.05)), i * 1.9, 0.9)
    return o


def herring():
    o = Part()
    n, B, S = 6, "5E7F92", "DCE4E6"
    rows = [(-0.3, 0.012), (-0.2, 0.05), (-0.05, 0.075), (0.12, 0.06), (0.24, 0.02)]
    for (z0, r0), (z1, r1) in zip(rows, rows[1:]):
        for i in range(n):
            a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            p = lambda t, r, z: (0.55 * r * math.cos(t), r * math.sin(t) + 0.08, z)
            o.quad(p(a, r1, z1), p(b, r1, z1), p(b, r0, z0), p(a, r0, z0), B if 0 <= i < 3 else S)
    o.sheet([[(0, 0.08, 0.22), (0, 0.08, 0.22)], [(0, 0.18, 0.36), (0, -0.02, 0.36)]], B)
    return o


def gull():
    """A gull with its wings up; the script flaps it by turning the V over."""
    o = Part()
    o.add(blob([("cap", PAPER, (0, 0, 0.3), (0, 0.03, -0.18), 0.05, 0.12), ("ell", PAPER, (0, 0.09, -0.32), (0.09, 0.09, 0.11)), ("cap", BRASS, (0, 0.08, -0.4), (0, 0.05, -0.53), 0.03, 0.012, {"k": 0.01, "over": 0.02})], 0.04, 160, 0.05))
    for s in (-1, 1):
        o.sheet([[(s * 0.05, 0.05, -0.16), (s * 0.05, 0.05, 0.14)], [(s * 0.5, 0.3, -0.22), (s * 0.5, 0.3, 0.08)], [(s * 0.95, 0.38, -0.02), (s * 0.95, 0.38, 0.12)]], lambda i, j: "9AA3AD" if i == 0 else INK)
    return o


def bobber():
    o = Part()
    o.lathe((0, -0.12, 0), [(0, 0, PAPER), (0.13, 0.08, PAPER), (0.15, 0.17, RED), (0.09, 0.3, RED), (0.02, 0.36, INK), (0.02, 0.6, INK), (0, 0.62, INK)], 8)
    return o


def crown():
    """The hat of lanterns they put on Little Alan."""
    o, g = Part(), Part()
    o.lathe((0, 0, 0), [(0.36, 0, BRASS), (0.38, 0.12, BRASS), (0.3, 0.12, RED), (0.1, 0.5, RED), (0, 0.52, RED)], 9)
    for i in range(6):
        a = i * math.pi / 3
        g.lathe((0.42 * math.cos(a), -0.1, 0.42 * math.sin(a)), [(0, 0, AMBER), (0.11, 0.1, AMBER), (0, 0.24, AMBER)], 6)
    g.lathe((0, 0.5, 0), [(0, 0, JADE), (0.13, 0.12, JADE), (0, 0.3, JADE)], 6)
    return o, g


# ---------------------------------------------------------------- the King of Nowt, and Doreen

PLUM, PLUM_LIT, PLUM_DARK, BLUSH = "5B3F6E", "7D5A90", "3B2A4C", "D98C8C"
WOOLS = [RED, BRASS, "3FA58A", PAPER]


def sweep(o, path, radii, cols, n=9):
    """A tube through `path`; cols: a colour for each length of it, or a function of (length, side)."""
    path = [np.array(p, float) for p in path]
    u = None
    rings = []
    for i, p in enumerate(path):
        d = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        if u is None:
            u = np.cross(d, (0, 0, 1) if abs(d[2]) < 0.9 else (1, 0, 0))
        u = u - d * (u @ d)
        u /= np.linalg.norm(u)
        w = np.cross(d, u)
        rings.append([tuple(p + radii[i] * (math.cos(t) * u + math.sin(t) * w)) for t in np.arange(n) * 2 * math.pi / n])
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for j in range(n):
            k = (j + 1) % n
            o.quad(a[j], a[k], b[k], b[j], cols(i, j) if callable(cols) else cols[i])
    for j in range(n):
        k = (j + 1) % n
        o.tri(tuple(path[0]), rings[0][k], rings[0][j], cols(0, j) if callable(cols) else cols[0])
        o.tri(tuple(path[-1]), rings[-1][j], rings[-1][k], cols(len(path) - 2, j) if callable(cols) else cols[-1])
    return o


def arm_at(t):
    """Where one of Doreen's arms is at t (0 under the water, 1 the tip): up, away from the barge and over it again (+z)."""
    return np.array((0.35 * math.sin(t * 5.0), -1.6 + 8.2 * t - 1.6 * max(0.0, t - 0.72) ** 1.0 * 3.2, -1.7 * math.sin(math.pi * min(1.0, t * 1.12)) + 3.0 * max(0.0, t - 0.6) ** 1.3 * 2.2))


def arm():
    o = Part()
    n = 22
    ts = [i / n for i in range(n + 1)]
    r = lambda t: 0.78 * (1 - t) ** 0.8 + 0.12
    sweep(o, [arm_at(t) for t in ts], [r(t) for t in ts], lambda i, j: PLUM_LIT if j in (0, 1, 8) else PLUM if (i * 5 + j * 3) % 11 else PLUM_DARK, 9)
    for i in range(9):   # the suckers, on the side that looks at the barge
        t = 0.3 + 0.075 * i
        a, b = arm_at(t), arm_at(t + 0.02)
        d = (b - a) / np.linalg.norm(b - a)
        out = np.cross((1, 0, 0), d)
        for s in (-1, 1):
            q = a + out * r(t) * 0.86 + np.array((s * r(t) * 0.42, 0, 0))
            o.rod(tuple(q), tuple(q + out * 0.13), 0.22 * (1.1 - t), BLUSH, 7, 0.16 * (1.1 - t))
    return o


def sleeve():
    """A knitted sleeve for an arm, in white wool and grey: sea_wool.gd dyes it. Ribs at both ends, a wavy stripe between."""
    o = Part()
    n = 15
    ts = [0.2 + 0.4 * i / n for i in range(n + 1)]
    fat = lambda i: 0.27 if i in (0, 1, n - 1, n) else 0.15 + 0.035 * (i % 2)
    sweep(o, [arm_at(t) for t in ts], [0.78 * (1 - t) ** 0.8 + 0.12 + fat(i) for i, t in enumerate(ts)],
          lambda i, j: ("FFFFFF" if j % 2 else "B9B9B9") if i in (0, n - 1) else "8E8E8E" if i % 5 == 2 or i % 5 == 3 and j % 2 else "F4F4F4", 12)
    return o


def needle():
    """A ship's mast put to better use: a knitting needle, its point down to +z."""
    o = Part()
    o.rod((0, 1.6, -1.0), (0, -1.7, 0.9), 0.13, WOOD_LIT, 7, 0.03)
    o.lathe((0, 1.5, -1.0), [(0, 0, RED), (0.27, 0.08, RED), (0.36, 0.3, RED), (0.27, 0.52, RED), (0, 0.6, RED)], 9)
    for i in range(4):
        o.rod((0, 0.9 - 0.16 * i, -0.6 + 0.092 * i), (0, 0.78 - 0.16 * i, -0.53 + 0.092 * i), 0.24, INK if i == 3 else PAPER, 8)
    return o


def doreen():
    """Her head, looking to -z, as she lies with her chin on the water (y 0); a jumper goes on under it (jumper())."""
    p = [("ell", PLUM, (0, 4.6, 1.2), (3.9, 4.3, 4.0)), ("ell", PLUM, (0, 7.0, 2.7), (2.9, 3.0, 3.2), {"k": 0.9}), ("ell", PLUM, (0, 1.5, 0.0), (3.7, 2.4, 3.3), {"k": 0.7}),
         ("cap", PLUM, (0, 0.6, 0.3), (0, -4.2, 0.3), 2.9, 2.6, {"k": 0.6}),
         ("cap", PLUM_DARK, (-1.0, 1.42, -3.1), (0.0, 1.1, -3.38), 0.13, 0.14, {"k": 0.03, "over": 0.12}), ("cap", PLUM_DARK, (1.0, 1.42, -3.1), (0.0, 1.1, -3.38), 0.13, 0.14, {"k": 0.03, "over": 0.12})]
    p += pair(("ell", PLUM_LIT, (1.75, 3.3, -2.1), (1.55, 1.6, 1.15), {"k": 0.35}), ("ell", "F6F1DF", (1.75, 3.35, -2.62), (1.18, 1.26, 0.9), {"k": 0.05, "over": 0.08}),
              ("ell", INK, (1.5, 3.2, -3.32), (0.56, 0.72, 0.3), {"k": 0.03, "over": 0.08}), ("ell", "FFFFFF", (1.72, 3.55, -3.56), (0.19, 0.22, 0.12), {"k": 0.01, "over": 0.08}),
              ("ell", BLUSH, (2.75, 1.85, -2.05), (0.68, 0.42, 0.5), {"k": 0.1, "over": 0.02}), ("ell", PLUM_LIT, (2.4, 7.4, 0.4), (0.7, 0.8, 0.6), {"k": 0.1, "over": 0.02}),
              ("ell", PLUM_LIT, (1.3, 8.9, 1.2), (0.5, 0.55, 0.5), {"k": 0.1, "over": 0.02}), ("ell", PLUM_LIT, (3.3, 5.6, 1.4), (0.5, 0.65, 0.7), {"k": 0.1, "over": 0.02}))
    o = blob(p, 0.2, 5200, 0.2)
    ring = lambda s: [(s * 1.72 + 1.5 * math.cos(a), 3.32 + 1.52 * math.sin(a), -3.5 + 0.1 * math.cos(a) * -s * 4) for a in np.arange(17) * 2 * math.pi / 16]
    for s in (-1, 1):   # her glasses: two hoops of brass off some drowned lantern room
        q = ring(s)
        for a, b in zip(q, q[1:]):
            o.rod(a, b, 0.11, BRASS, 5)
        o.rod((s * 3.2, 3.5, -3.3), (s * 4.0, 4.0, 0.4), 0.09, BRASS, 5)
        o.rod((s * 0.95, 5.62, -2.75), (s * 2.6, 5.2, -2.5), 0.13, PLUM_DARK, 5)
    o.rod((-0.3, 3.5, -3.56), (0.3, 3.5, -3.56), 0.12, BRASS, 5)
    return o


def knit_ring(o, r0, y0, r1, y1, cols, n=28, z=0.3):
    p = lambda r, y, a: (r * math.cos(a), y, z + r * 0.98 * math.sin(a))
    for i in range(n):
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        o.quad(p(r1, y1, a), p(r1, y1, b), p(r0, y0, b), p(r0, y0, a), cols(i))


def jumper():
    """What she has been knitting: a rolled collar, bands of pattern and a hem lost in the sea."""
    o = Part()
    rows = [(3.35, 0.55), (3.75, 0.35), (3.8, -0.25), (3.45, -0.5), (4.0, -0.95), (4.25, -1.5), (4.4, -2.1), (4.5, -2.7), (4.55, -3.3), (4.55, -4.4)]
    look = [lambda i: RED if i % 2 else "B3342A", lambda i: RED if i % 2 else "B3342A", lambda i: "B3342A", lambda i: PAPER, lambda i: INDIGO if (i // 2) % 2 else PAPER,
            lambda i: INDIGO, lambda i: INDIGO if i % 4 else BRASS, lambda i: PAPER if i % 2 else RED, lambda i: RED]
    for (a, b), c in zip(zip(rows, rows[1:]), look):
        knit_ring(o, b[0], b[1], a[0], a[1], c)
    return o


def badge(kind):
    """What goes on the front, flat stitches at z 0, facing -z: a herring that looks at you, or an anchor."""
    o = Part()
    art = {"herring": ["...........##...", "..######..####..", ".##o#######.###.", "###########.##..", ".#########.####.", "..######....##..", "............#..."],
           "anchor": [".....##.....", "....#..#....", ".....##.....", "...######...", ".....##.....", ".#...##...#.", "###..##..###", ".##..##..##.", "..########..", "....####...."]}[kind]
    w, h = len(art[0]), len(art)
    s = 0.27
    for r, row in enumerate(art):
        for c, ch in enumerate(row):
            if ch == ".":
                continue
            x, y = (c - w / 2 + 0.5) * s, (h / 2 - r - 0.5) * s
            o.box(x, y - s * 0.5, 0, s * 0.94, s * 0.94, 0.16, INK if ch == "o" else (PAPER if (r + c) % 2 else "D9D2BE") if kind == "herring" else (BRASS if (r + c) % 2 else "C08F38"))
    return o


def ball():
    """A ball of white wool a metre through (dyed by sea_wool.gd)."""
    o = Part()
    o.add(blob([("ell", "E8E8E8", (0, 0.5, 0), (0.5, 0.5, 0.5))], 0.12, 150))
    for i in range(7):
        a, tilt = i * 0.9, 0.5 * math.sin(i * 2.1)
        q = [(0.515 * math.cos(t) * math.cos(a), 0.5 + 0.515 * math.sin(t + tilt) , 0.515 * math.cos(t) * math.sin(a)) for t in np.arange(10) * 2 * math.pi / 9]
        for u, v in zip(q, q[1:]):
            if u != v:
                o.rod(u, v, 0.045, "BDBDBD" if i % 2 else "FFFFFF", 3)
    return o


def barge():
    """The wool barge, The Dropped Stitch: 16 by 12, her deck at 1.3 (land.gd `deck`), the water at 0; Doreen lies off -z."""
    o, g = Part(), Part()
    top = 1.3
    for s in (-1, 1):   # the sides, a little flared, and the ends
        o.quad((8.0 * s, top, -6), (8.0 * s, top, 6), (7.4 * s, -0.9, 5.4), (7.4 * s, -0.9, -5.4), INDIGO) if s > 0 else o.quad((-8.0, top, 6), (-8.0, top, -6), (-7.4, -0.9, -5.4), (-7.4, -0.9, 5.4), INDIGO)
        o.quad((-8 * s, top, 6.0 * s), (-7.4 * s, -0.9, 5.4 * s), (7.4 * s, -0.9, 5.4 * s), (8 * s, top, 6.0 * s), INDIGO)
        o.box(0, top - 0.42, 6.02 * s, 16.3, 0.3, 0.16, RED)
        o.box(8.02 * s, top - 0.42, 0, 0.16, 0.3, 12.3, RED)
    for i in range(16):
        o.box(-7.5 + i, top - 0.16, 0, 0.94, 0.16, 12.0, [WOOD, WOOD_LIT, WOOD, mix(WOOD, INK, 0.15)][i % 4])
    # The shed: a crooked little house with a tiled lid and a round window, at the west end.
    x, z = -5.6, 2.7
    o.box(x, top, z, 3.6, 2.5, 4.4, PAPER)
    for dx in (-1.8, 1.8):
        for dz in (-2.2, 2.2):
            o.box(x + dx, top, z + dz, 0.22, 2.6, 0.22, INK)
    o.box(x + 1.82, top, z - 0.8, 0.1, 1.95, 1.05, "7A4A2E")
    o.box(x + 1.84, top + 1.95, z - 0.8, 0.14, 0.14, 1.3, INK)
    g.box(x + 1.86, top + 1.05, z + 1.05, 0.06, 0.8, 0.9, AMBER)
    for k, (w, y, c) in enumerate(((1.0, 2.5, INDIGO), (0.72, 3.15, SLATE), (0.42, 3.65, INDIGO))):
        w2, y2 = ((0.72, 3.15), (0.42, 3.65), (0.05, 3.95))[k]
        a = [(x + sx * 2.5 * w, top + y, z + sz * 2.9 * w) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        b = [(x + sx * 2.5 * w2, top + y2, z + sz * 2.9 * w2) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for i in range(4):
            j = (i + 1) % 4
            o.quad(b[i], b[j], a[j], a[i], c)
        if k == 0:
            o.quad(a[0], a[1], a[2], a[3], INK)
    # The washing line, with one pair of tights that has eight legs.
    o.rod((-3.2, top, 5.3), (-3.2, top + 3.4, 5.4), 0.09, INK, 5)
    o.rod((3.4, top, 5.3), (3.4, top + 3.4, 5.4), 0.09, INK, 5)
    line = [(-3.2 + 6.6 * i / 10, top + 3.3 - 0.45 * math.sin(math.pi * i / 10), 5.4) for i in range(11)]
    for a, b in zip(line, line[1:]):
        o.rod(a, b, 0.03, PAPER, 4)
    for i in range(8):
        lx = -1.75 + 0.5 * i
        o.box(lx, top + 0.95 + 0.12 * (i % 3), 5.4, 0.3, 1.45, 0.09, [RED, PAPER][i % 2])
        o.box(lx + 0.1, top + 0.8 + 0.12 * (i % 3), 5.4, 0.5, 0.24, 0.1, INK)
    o.box(0, top + 2.4, 5.4, 4.0, 0.5, 0.1, RED)
    # Lanterns at the two far corners.
    for lx in (-7.6, 7.6):
        o.rod((lx, top, 5.6), (lx, top + 2.3, 5.6), 0.07, INK, 5)
        g.lathe((lx, top + 2.2, 5.6), [(0, 0, AMBER), (0.2, 0.06, AMBER), (0.3, 0.32, AMBER), (0.2, 0.58, AMBER), (0, 0.64, AMBER)], 8)
    return o, g


def throne():
    """The throne of the King of Nowt: driftwood, a ship's wheel for a back, a step to keep the royal feet dry. Looks to +x."""
    o = Part()
    o.box(0, 0, 0, 2.2, 0.35, 2.4, "8C8578", "A39B8B")
    o.box(0.1, 0.35, 0, 1.7, 0.45, 1.8, WOOD, WOOD_LIT)
    o.box(-0.1, 0.8, 0, 1.1, 0.12, 1.5, RED)
    for s in (-1, 1):
        o.box(-0.05, 0.8, 0.85 * s, 1.2, 0.62, 0.2, WOOD_LIT, turn=0.06 * s)
        o.lathe((0.5, 1.4, 0.85 * s), [(0, 0, BRASS), (0.16, 0.08, BRASS), (0.16, 0.22, BRASS), (0, 0.3, BRASS)], 7)
        o.rod((-0.75, 0.3, 0.7 * s), (-0.95, 3.5, 0.95 * s), 0.11, WOOD, 6, 0.06)
    n = 16
    c = np.array((-0.85, 2.35, 0))
    p = [c + 0.95 * np.array((0, math.sin(a), math.cos(a))) for a in np.arange(n) * 2 * math.pi / n]
    for i in range(n):
        o.rod(tuple(p[i]), tuple(p[(i + 1) % n]), 0.1, BRASS, 5)
    for i in range(8):
        a = i * math.pi / 4
        d = np.array((0, math.sin(a), math.cos(a)))
        o.rod(tuple(c), tuple(c + d * 1.35), 0.055, WOOD_LIT, 5)
        o.lathe(tuple(c + d * 1.35 - np.array((0, 0.1, 0))), [(0, 0, RED), (0.1, 0.1, RED), (0, 0.2, RED)], 6)
    # A flag with nothing on it.
    o.rod((-0.9, 3.4, 0), (-0.9, 5.3, 0), 0.05, INK, 5)
    o.sheet([[(-0.9 - 0.45 * i, 5.2 - 0.03 * i, 0.14 * math.sin(i * 1.4)), (-0.9 - 0.45 * i, 4.2 - 0.03 * i, 0.14 * math.sin(i * 1.4))] for i in range(5)], PAPER)
    return o


def king_crown():
    o = Part()
    n = 10
    for i in range(n):
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        p = lambda t, r, y: (r * math.cos(t), y, r * math.sin(t))
        m = (a + b) / 2
        for r, f in ((0.205, 1), (0.18, -1)):
            q = [p(a, r, 0), p(b, r, 0), p(b, r, 0.13), p(a, r, 0.13)]
            tip = p(m, r * 1.08, 0.13 + (0.17 if i % 2 else 0.1))
            o.quad(*(q[::-1] if f > 0 else q), BRASS)
            o.tri(*((q[3], tip, q[2]) if f > 0 else (q[2], tip, q[3])), "E8B23A")
    return o


def crab():
    """The King's whole court: a crab with a paper umbrella. Looks to -z."""
    S, S2 = "D2543A", "A83A2A"
    p = [("ell", S, (0, 0.26, 0), (0.34, 0.17, 0.25))]
    p += pair(("cap", S, (0.27, 0.27, -0.1), (0.5, 0.3, -0.3), 0.06, 0.07), ("ell", S, (0.52, 0.4, -0.36), (0.13, 0.18, 0.1)), ("cap", INK, (0.52, 0.5, -0.4), (0.5, 0.62, -0.4), 0.03, 0.02, {"k": 0.01, "over": 0.02}),
              ("cap", S2, (0.09, 0.38, -0.18), (0.1, 0.52, -0.22), 0.025, 0.025, {"k": 0.02}), ("ell", INK, (0.1, 0.56, -0.23), (0.055, 0.06, 0.05), {"k": 0.01, "over": 0.02}))
    for i in range(3):
        p += pair(("cap", S2, (0.26, 0.24, -0.02 + 0.12 * i), (0.52, 0.3, 0.02 + 0.16 * i), 0.045, 0.04), ("cap", S2, (0.52, 0.3, 0.02 + 0.16 * i), (0.62, 0.02, 0.05 + 0.18 * i), 0.04, 0.02))
    o = blob(p, 0.032, 900, 0.03)
    o.rod((0.52, 0.42, -0.38), (0.4, 1.35, -0.2), 0.018, INK, 4)
    c, n = np.array((0.4, 1.35, -0.2)), 10
    for i in range(n):
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        q = lambda t: tuple(c + (0.52 * math.cos(t), -0.2, 0.52 * math.sin(t)))
        o.tri(tuple(c + (0, 0.06, 0)), q(b), q(a), RED if i % 2 else PAPER)
        o.tri(tuple(c + (0, 0.03, 0)), q(a), q(b), WOOD_LIT)
    return o


def wave():
    """One wave, coming towards -x, its foot at 0: a curl of indigo with a combed white lip, 3 wide."""
    o = Part()
    prof = [(1.9, -0.5), (1.3, 0.1), (0.75, 0.95), (0.3, 1.6), (-0.15, 1.85), (-0.55, 1.75), (-0.75, 1.42)]
    back = [(1.9, -0.5), (0.7, -0.4), (0.25, 0.2), (0.02, 0.85), (-0.05, 1.3), (-0.3, 1.5), (-0.75, 1.42)]
    zs = [-1.6, -1.35, -0.9, -0.3, 0.3, 0.9, 1.35, 1.6]
    size = [0.25, 0.62, 0.92, 1.0, 0.97, 0.95, 0.6, 0.25]
    outer = ["2F5C86", "3E7898", "4E8FA8", "6FB2BC", PAPER, PAPER]   # the sloping back of it, as one meets it from behind
    inner = ["2F6C8C", "3E8AA4", "5FA8B8", "86C4C8", "B8DCD6", PAPER]   # the hollow face, with pale streaks running up it
    grid = lambda pr: [[(x * (0.6 + 0.4 * k), (y + 0.5) * k - 0.5, z) for z, k in zip(zs, size)] for x, y in pr]
    f, b = grid(prof), grid(back)
    for g, flip in ((f, False), (b, True)):
        for i in range(len(g) - 1):
            for j in range(len(zs) - 1):
                q = (g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j])
                o.quad(*(q if flip else q[::-1]), (inner if j % 2 else inner[1:] + [PAPER])[i] if flip else outer[i])
    for i in range(9):
        z = -1.3 + 0.325 * i
        k = np.interp(z, zs, size)
        o.add(blob([("ell", PAPER, (-0.72 * k, 1.9 * k - 0.5 + 0.04 * (i % 2), z), (0.17, 0.15 + 0.04 * (i % 3), 0.2))], 0.1, 60))
    return o


def cosy():
    """A knitted hat for a dragon the size of a cottage: bands, a bobble, two holes where the horns go."""
    o = Part()
    rows = [(1.95, 0.0), (2.02, 0.35), (1.85, 0.4), (1.75, 0.85), (1.5, 1.3), (1.1, 1.7), (0.5, 2.0), (0.05, 2.08)]
    look = [lambda i: PAPER if i % 2 else "D9D2BE", lambda i: PAPER, lambda i: RED, lambda i: RED if (i // 2) % 2 else BRASS, lambda i: RED, lambda i: "3FA58A" if i % 2 else RED, lambda i: RED]
    for (a, b), c in zip(zip(rows, rows[1:]), look):
        knit_ring(o, a[0], a[1], b[0], b[1], lambda i, c=c: c(i), 24, 0.0)
    o.add(blob([("ell", PAPER, (0, 2.4, 0), (0.55, 0.52, 0.55))] + [("ell", PAPER if i % 2 else "D9D2BE", (0.42 * math.cos(i * 2.4), 2.4 + 0.4 * math.sin(i * 1.7), 0.42 * math.sin(i * 2.4)), (0.2, 0.2, 0.2)) for i in range(9)], 0.12, 420, 0.05))
    return o


# ---------------------------------------------------------------- packing

def finish(part, crease=42.0, ink=True):
    """Weld, smooth what bends less than `crease` degrees, order by colour. Returns (runs, pos, nor, ink dirs, index)."""
    v = np.round(np.array(part.v, float) * 128) / 128
    cols = np.array(part.c)
    a, b, c = v[:, 0], v[:, 1], v[:, 2]
    n = np.cross(b - a, c - a)
    area = np.linalg.norm(n, axis=1)
    keep = area > 1e-7
    v, cols, n, area = v[keep], cols[keep], n[keep], area[keep]
    unit = n / area[:, None]
    flat = v.reshape(-1, 3)
    _, spot = np.unique(np.round(flat * 128).astype(np.int64), axis=0, return_inverse=True)
    spot = spot.reshape(-1)
    face = np.repeat(np.arange(len(v)), 3)
    e1, e2 = np.roll(v, -1, 1) - v, np.roll(v, 1, 1) - v
    ang = np.arccos(np.clip((e1 * e2).sum(-1) / np.maximum(np.linalg.norm(e1, axis=-1) * np.linalg.norm(e2, axis=-1), 1e-9), -1, 1)).reshape(-1)
    order = np.argsort(spot, kind="stable")
    cuts = np.flatnonzero(np.diff(spot[order])) + 1
    nor, push = np.zeros_like(flat), np.zeros_like(flat)
    lim = math.cos(math.radians(crease))
    for grp in np.split(order, cuts):
        fn, w = unit[face[grp]], ang[grp]
        near = (fn @ fn.T) >= lim
        s = near @ (fn * w[:, None])
        nor[grp] = s
        # The line's push: one way for the whole place, made of its different faces once each.
        seen = []
        for f in fn:
            if not any(f @ g > 0.985 for g in seen):
                seen.append(f)
        push[grp] = np.sum(seen, 0)
    nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-9)
    ln = np.linalg.norm(push, axis=1, keepdims=True)
    push = np.where(ln > 0.2, push / np.maximum(ln, 1e-9), nor)
    nor, push = np.round(nor * 16) / 16, np.round(push * 8) / 8
    col = cols.reshape(-1)
    names = sorted(set(col.tolist()))
    ci = np.array([names.index(x) for x in col])
    key = np.concatenate([ci[:, None], np.round(flat * 128), nor * 16], 1).astype(np.int64)
    # Keep corners in the order their triangles come, within each colour: neighbours stay near, and the pack squeezes better.
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1)
    rank = np.lexsort((first, ci[first]))
    where = np.empty(len(rank), int)
    where[rank] = np.arange(len(rank))
    pick = first[rank]
    idx = where[inv].reshape(-1, 3)[:, [0, 2, 1]]   # Godot's front is the side a triangle runs clockwise on
    runs = [[names[i], int((ci[pick] == i).sum())] for i in range(len(names))]
    return [r for r in runs if r[1]], flat[pick], nor[pick], push[pick] if ink else None, idx


def main():
    parts = {}
    tw, twg = tower()
    bo, bog = boat()
    qu, qug = quay()
    glow = Part().add(hull_glow()).add(twg)
    body = Part().add(hull()).add(paint())
    parts["hull"] = finish(body, 34)
    parts["tower"] = finish(tw, 34)
    parts["stair"] = finish(stair(), 34)
    parts["glow"] = finish(glow, 180, False)
    parts["dragon"] = finish(dragon(), 70, False)
    parts["griffin"] = finish(griffin(), 70, False)
    parts["wing"] = finish(wing(), 40, False)
    parts["kite"] = finish(kite(), 40)
    for i, k in enumerate(KIN):
        parts["kin%d" % i] = finish(person(**k), 70, False)
    parts["boat"] = finish(bo, 40)
    parts["boat_glow"] = finish(bog, 60, False)
    parts["quay"] = finish(qu, 40)
    parts["quay_glow"] = finish(qug, 60, False)
    parts["scroll"] = finish(scroll(), 60, False)
    for name, make in (("rival", rival), ("ring", ring), ("rocket", rocket), ("crown", crown)):
        o, g = make()
        parts[name] = finish(o, 34 if name == "rival" else 40, name == "rival")
        parts[name + "_glow"] = finish(g, 180, False)
    parts["whirl_glow"] = finish(whirl(), 180, False)
    for name, make in (("rack", rack), ("barrel", barrel), ("herring", herring), ("gull", gull), ("bobber", bobber)):
        parts[name] = finish(make(), 50, False)
    for name, make, crease in (("arm", arm, 50), ("sleeve", sleeve, 30), ("needle", needle, 40), ("doreen", doreen, 70), ("jumper", jumper, 30), ("badge_herring", lambda: badge("herring"), 20),
                               ("badge_anchor", lambda: badge("anchor"), 20), ("ball", ball, 60), ("throne", throne, 40), ("king_crown", king_crown, 40), ("crab", crab, 60), ("wave", wave, 45), ("cosy", cosy, 30)):
        parts[name] = finish(make(), crease, False)
    o, g = barge()
    parts["barge"], parts["barge_glow"] = finish(o, 34), finish(g, 180, False)
    head, blob_ = {}, b""
    for name, (runs, pos, nor, push, idx) in parts.items():
        head[name] = {"at": len(blob_), "verts": len(pos), "index": idx.size, "ink": int(push is not None), "runs": runs}
        for arr in (pos, nor) + ((push,) if push is not None else ()):
            blob_ += arr.astype("<f4").tobytes()
        blob_ += idx.astype("<i4").tobytes()
        print("%-10s %6d vertices %6d triangles" % (name, len(pos), idx.size // 3))
    text = json.dumps(head, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(struct.pack("<I", len(text)) + text + blob_)
    import gzip
    print("%s: %d bytes, %.3f MB squeezed" % (OUT.name, OUT.stat().st_size, len(gzip.compress(OUT.read_bytes(), 9)) / 1e6))
    if "--look" in sys.argv:
        look(parts, Path(sys.argv[sys.argv.index("--look") + 1]))


def look(parts, out):
    """A plain picture of each part, by a small painter of our own (no 3D program is needed)."""
    from PIL import Image
    out.mkdir(parents=True, exist_ok=True)
    groups = {"doreen": ["doreen", "jumper"], "arm": ["arm", "sleeve"], "needle": ["needle"], "barge": ["barge", "barge_glow"], "throne": ["throne"], "crab": ["crab"], "wave": ["wave"], "cosy": ["cosy"], "ball": ["ball"], "king_crown": ["king_crown"], "badge": ["badge_herring"], "badge2": ["badge_anchor"], "rival": ["rival", "rival_glow"], "ring": ["ring", "ring_glow"], "rack": ["rack"], "rocket": ["rocket", "rocket_glow"], "barrel": ["barrel"], "gull": ["gull"], "herring": ["herring"], "crown": ["crown", "crown_glow"], "ship": ["hull", "tower", "stair", "glow", "dragon"], "bow": ["hull", "dragon", "glow", "tower"], "griffin": ["griffin", "wing"], "kite": ["kite"], "family": ["kin%d" % i for i in range(7)], "boat": ["boat", "boat_glow"], "quay": ["quay", "quay_glow"]}
    only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else list(groups)
    for name, keys in ((k, v) for k, v in groups.items() if k in only):
        vs, cs = [], []
        for k in keys:
            runs, pos, nor, _, idx = parts[k]
            off = {"dragon": (0, 7.0, -61.5), "wing": (0.35, 1.7, -0.3)}.get(k, ((int(k[3]) % 3) * 0.7, 0, -0.7 * (int(k[3]) // 3)) if k[3:].isdigit() else (0, 0, 0))
            col = np.concatenate([np.tile(np.array(rgb(r[0]), float), (r[1], 1)) for r in runs])
            lit = np.where((nor @ np.array((-0.5, 0.75, -0.43)))[:, None] > 0.1, 1.0, 0.66)
            t = idx[:, [0, 2, 1]]
            vs.append((pos + off)[t])
            cs.append((col * lit)[t].mean(1))
        v, c = np.concatenate(vs), np.concatenate(cs)
        yaw, pitch = {"bow": (0.65, 0.12), "ship": (0.95, 0.32)}.get(name, (0.7, 0.25))
        if name == "bow":
            m = v[:, :, 2].mean(1) < -20
            v, c = v[m], c[m]
        cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
        # Seen from the bow's port side: x to the right is -x here.
        X = -(v[..., 0] * cy + v[..., 2] * -sy)
        Z = v[..., 0] * sy + v[..., 2] * cy
        Y = v[..., 1] * cp - Z * sp * -1
        depth = Z * cp - v[..., 1] * sp
        W, H = 1400, 900
        lo, hi = np.array((X.min(), Y.min())), np.array((X.max(), Y.max()))
        s = min((W - 60) / (hi[0] - lo[0]), (H - 60) / (hi[1] - lo[1]))
        px, py = (X - lo[0]) * s + 30, H - 30 - (Y - lo[1]) * s
        img = np.full((H, W, 3), (150, 170, 190), np.uint8)
        zb = np.full((H, W), 1e9)
        area = (px[:, 1] - px[:, 0]) * (py[:, 2] - py[:, 0]) - (px[:, 2] - px[:, 0]) * (py[:, 1] - py[:, 0])
        for i in np.flatnonzero(np.abs(area) > 0.02):
            if area[i] > 0:
                continue
            x0, x1 = max(0, int(px[i].min())), min(W - 1, int(px[i].max()) + 1)
            y0, y1 = max(0, int(py[i].min())), min(H - 1, int(py[i].max()) + 1)
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
            w1 = ((gx - px[i, 0]) * (py[i, 2] - py[i, 0]) - (px[i, 2] - px[i, 0]) * (gy - py[i, 0])) / area[i]
            w2 = ((px[i, 1] - px[i, 0]) * (gy - py[i, 0]) - (gx - px[i, 0]) * (py[i, 1] - py[i, 0])) / area[i]
            d = depth[i, 0] + w1 * (depth[i, 1] - depth[i, 0]) + w2 * (depth[i, 2] - depth[i, 0])
            ok = (w1 >= -1e-6) & (w2 >= -1e-6) & (w1 + w2 <= 1 + 1e-6) & (d < zb[y0:y1 + 1, x0:x1 + 1])
            zb[y0:y1 + 1, x0:x1 + 1][ok] = d[ok]
            img[y0:y1 + 1, x0:x1 + 1][ok] = c[i]
        Image.fromarray(img).save(out / (name + ".png"))


if __name__ == "__main__":
    main()

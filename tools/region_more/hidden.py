"""The Quiet Lot's hideouts (game/land/play_hidden.gd, docs/HIDDEN.md): what each den hides behind, and the den. Every den has the
same room, 4.2 m wide, 3.4 deep, open to +z, so that one set of furniture (`hid_kit`) and one set of walls that stop a body do for all.

    python3 tools/region_parts.py --sheet OUT.png hid_rick ...     a picture, as of any other piece
    python3 tools/region_more/hidden.py                            writes game/land/hidden.json

They are not in region_parts.bin: as finished triangles these would weigh 30 KB of download, and as the list of strokes they are drawn
with, which game/land/hidden_parts.gd draws again in the game, about 5."""
import json
import math
import sys
from pathlib import Path

if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from region_parts import HUE, Piece  # noqa: E402

HUE.update(pond="37637F")


def ring(r, y, a, wob, seed):
    k = 1 + wob * (.6 * math.sin(2 * a + seed) + .4 * math.sin(3 * a + 2.3 * seed + y))
    return (math.sin(a) * r * k, y, math.cos(a) * r * k)


def hollow(p, *a, **k):
    p.hollow(*a, **k) if isinstance(p, Strokes) else hollow_drawn(p, *a, **k)


def hollow_drawn(p, outs, ins, cols, inside, gap=130, n=9, wob=0.0, seed=0.0, cut=None, jag=0.0):
    """A wall round a room, open for `gap` degrees about +z: rings [radius, height] up the outside, and up the inside."""
    a0, a1 = math.radians(gap / 2), math.radians(360 - gap / 2)
    rows = []
    for j in range(n + 1):
        a = a0 + (a1 - a0) * j / n
        up = jag * math.sin(j * 2.4 + seed)
        o = [ring(r, y + (up if i == len(outs) - 1 else 0), a, wob, seed) for i, (r, y) in enumerate(outs)]
        rows.append((o, [ring(r, y + (up if i == len(ins) - 1 else 0), a, 0, 0) for i, (r, y) in enumerate(ins)]))
    for (o0, i0), (o1, i1) in zip(rows, rows[1:]):
        for k in range(len(outs) - 1):
            p.poly(cols[min(k, len(cols) - 1)], [o0[k], o1[k], o1[k + 1], o0[k + 1]])
        for k in range(len(ins) - 1):
            p.poly(inside, [i1[k], i0[k], i0[k + 1], i1[k + 1]])
        p.poly(cols[-1], [o0[-1], o1[-1], i1[-1], i0[-1]])
    for s, (o, i) in ((0, rows[0]), (1, rows[-1])):
        q = o + i[::-1]
        mid = tuple(sum(v[k] for v in q) / len(q) for k in range(3))
        for k in range(len(q)):
            a, b = q[k], q[(k + 1) % len(q)]
            p.tri(cut or cols[0], mid, *((a, b) if s == 0 else (b, a)))


def strip(p, col, pts, z, w=.05):
    """A brushed line on a wall that faces +z."""
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        k = math.hypot(x1 - x0, y1 - y0)
        dx, dy = -(y1 - y0) / k * w, (x1 - x0) / k * w
        p.poly(col, [(x0 - dx, y0 - dy, z), (x1 - dx, y1 - dy, z), (x1 + dx, y1 + dy, z), (x0 + dx, y0 + dy, z)])


def hid_kit(p):
    """What every one of them had: a mat, a low table with the tea still on it, a cushion, a chest, a lamp."""
    p.box("leaf", (0, -.3, 0), (4.1, .36, 3.2), top="leaf")
    p.box("straw", (0, .04, 0), (3.8, .05, 2.9), foot=False)
    for x in (-.65, .65):
        p.box("leaf", (x, .06, 0), (.07, .05, 2.9), foot=False)
    p.box("wood", (.2, .34, -.5), (1.5, .09, .8), top="oak")
    for x in (-.45, .85):
        p.box("wood", (x, .08, -.5), (.1, .27, .7), foot=False)
    p.lathe(["soot", "soot", "deep"], (.5, .43, -.5), [(.1, 0), (.17, .1), (.1, .2), (0, .26)], 7)
    p.lathe(["paper", "leaf"], (-.1, .43, -.35), [(.05, 0), (.08, .11), (0, .09)], 6)
    p.box("red", (.2, .08, .45), (.75, .13, .7), (0, 12, 0), taper=.85)
    with p.on(-1.4, .09, -.75, ry=24):
        p.box("wood", (0, 0, 0), (.9, .42, .55), taper=1.03)
        p.box("oak", (0, .42, 0), (.98, .16, .62), taper=.82)
        for x in (-.3, .3):
            p.box("brass", (x, 0, 0), (.08, .59, .65), foot=False)
        p.box("brass", (0, .34, .28), (.16, .18, .06), foot=False)
    p.box("soot", (1.55, .09, -.95), (.4, .1, .4))
    p.box("ember", (1.55, .19, -.95), (.28, .5, .28), foot=False)
    p.box("soot", (1.55, .69, -.95), (.42, .14, .42), taper=.5)


def hid_rick(p):
    """A round hayrick under a cap of thatch, roped."""
    p.lathe(["thatch", "straw", "thatch", "straw"], (0, 0, 0), [(2.7, -.4), (3.0, 1.3), (2.75, 2.1), (1.5, 3.4), (.16, 4.3)], 12, wob=.03, flat=True)
    p.rod("rope", [(math.sin(a) * 2.8, 2.15, math.cos(a) * 2.8) for a in (math.tau * i / 12 for i in range(13))], .07, n=4)
    p.rod("oak", [(0, 4.1, 0), (.08, 5.0, 0)], .06, n=5)


def hid_rick_open(p):
    """The same, and somebody has lived in it."""
    hollow(p, [(2.7, -.4), (3.0, 1.3), (2.75, 2.1), (2.1, 2.9)], [(2.35, 0), (2.35, 1.7), (2.0, 2.6)], ["thatch", "straw", "thatch", "straw"], "straw", 150, 9, .03, cut="thatch")
    for s in (-1, 1):
        p.rod("oak", [(s * 2.45, -.2, .75), (s * 2.3, 2.5, .6)], .09, n=5)
        p.lathe(["straw", "rope", "thatch"], (s * 2.75, -.1, 1.5), [(.42, 0), (.3, .5), (.16, .62), (.3, 1.0)], 7, (0, 0, -s * 14))
    p.rod("oak", [(-2.45, 2.4, .6), (2.45, 2.4, .6)], .08, n=5)


def hid_mound(p):
    """A green hump. There are thousands."""
    p.lathe(["husk", "moss", "moss", "leaf"], (0, 0, 0), [(3.3, -.5), (3.1, .5), (2.5, 1.5), (1.4, 2.2), (0, 2.45)], 11, wob=.06, seed=2, flat=True)
    p.rock((2.3, 0, 2.0), .5, .6, 3)
    for i in range(5):
        a = i * 2.3
        x, z = math.sin(a) * 1.7, math.cos(a) * 1.5
        p.poly("rice", [(x - .14, 1.5, z), (x + .14, 1.5, z), (x + .1, 2.5, z + .1)], both=True)


def hid_turf(p):
    """A dug-out: the hump with its front off, boarded inside."""
    hollow(p, [(3.3, -.5), (3.1, .5), (2.75, 1.5), (2.5, 2.1)], [(2.35, 0), (2.25, 2.0)], ["husk", "moss", "moss"], "wood", 130, 9, .05, 2, cut="husk")
    for s in (-1, 1):
        p.box("oak", (s * 2.3, -.2, 1.1), (.24, 2.3, .24))
        p.rock((s * 3.0, 0, 1.8), .45, .55, 3 + s)
    p.box("oak", (0, 2.05, 1.1), (5.3, .22, .28))
    p.box("oak", (0, 2.1, -.5), (4.6, .16, .2))
    for i in range(3):
        p.charm(-1.1 + i * 1.1, 2.05, 1.27, 1.2)


def rock_face(p):
    p.lathe(["dark", "stone", "moss", "stone", "moss"], (0, 0, 0), [(3.0, -.5), (3.15, .9), (2.95, 1.3), (2.72, 1.38), (2.3, 2.5), (1.1, 3.15), (0, 3.25)], 9, wob=.12, seed=5, flat=True)


def hid_rock(p):
    """A rock."""
    rock_face(p)
    p.rock((-2.5, -.1, 2.3), .8, .9, 2)
    p.rock((3.0, -.1, 1.2), .55, .6, 6)
    p.rock((-3.2, -.1, 1.2), .4, .4, 9)


def hid_cloth(p):
    """Painted to look like hid_rock by somebody who was good at it, but not at hems."""
    rock_face(p)
    at = [ring(3.05, .02, a, .12, 5) for a in (math.tau * i / 16 for i in range(17))]
    out = [(x * 1.13, .05, z * 1.13) for x, _, z in at]
    for i in range(16):
        k = .25 * (i % 2)
        a, b = at[i], at[i + 1]
        p.poly("paper" if i % 2 else "straw", [out[i], out[i + 1], (b[0], .3 + k, b[2]), (a[0], .3 + .25 - k, a[2])], both=True)
    for a in (.5, 2.0, 3.6, 5.2):
        x, z = math.sin(a), math.cos(a)
        p.rod("pale", [(x * 3.75, -.1, z * 3.75), (x * 3.95, .42, z * 3.95)], .05, n=4)
        p.rod("rope", [(x * 3.9, .34, z * 3.9), (x * 3.0, 1.0, z * 3.0)], .025, n=3)
    with p.on(.95, 1.25, 2.78, ry=17, rx=-20, rz=9):  # a patch, and its stitches
        p.poly("deep", [(-.4, -.35, .05), (.4, -.35, .05), (.4, .35, .05), (-.4, .35, .05)], both=True)
        for i in range(3):
            for s in (-1, 1):
                p.box("paper", (-.25 + i * .25, s * .35 - .07, .05), (.035, .14, .03), foot=False)


def hid_cell(p):
    """A dry-stone pen with a half roof of boards."""
    hollow(p, [(2.95, -.5), (2.9, 1.1), (2.75, 1.95)], [(2.3, 0), (2.3, 1.85)], ["dark", "stone", "stone"], "dark", 140, 11, .05, 1, cut="stone", jag=.17)
    for i, (x, z, w, a) in enumerate(((-2.75, 1.5, .8, 20), (2.8, 1.45, .7, -30), (3.3, .6, .5, 10), (-2.6, .5, .6, 60))):
        p.box("stone" if i % 2 else "dark", (x, -.1 + (1.95 if i == 3 else 0), z), (w, .45, w * .7), (0, a, 0), taper=.85)
    for i in range(5):
        x = -1.9 + i * .95
        p.box("wood" if i % 2 else "oak", (x, 2.02 + .05 * (i % 2), -1.75), (.86, .08, 1.7), (12, 0, 0))


def crane(p, z, flip=False):
    """A crane, in four strokes. `flip`: the other way up."""
    k = -1 if flip else 1
    with p.on(0, .95, 0):
        q = lambda *pts: [(x * k, y * k) for x, y in pts]
        strip(p, "soot", q((-.5, -.15), (-.15, .12), (.3, .1)), z, .09)
        strip(p, "soot", q((.28, .1), (.2, .4), (.36, .58), (.56, .5)), z, .035)
        strip(p, "soot", q((-.02, .0), (.03, -.3), (-.05, -.62)), z, .025)
        strip(p, "red", q((.3, .63), (.42, .6)), z, .04)


def hid_wall(p):
    """A stretch of old garden wall with three painted panels; the third is not here (hid_panel). The den is behind it."""
    p.box("dark", (0, -.5, 1.9), (8.2, .62, .7), top="stone")
    for x, w in ((-3.55, .9), (-1.1, .25), (1.1, .25), (3.55, .9)):
        p.box("plaster", (x, .12, 1.9), (w, 1.75, .34), foot=False)
    for x in (-2.15, 0):
        p.box("paper", (x, .12, 1.9), (1.95, 1.75, .2), foot=False)
        with p.on(x, 0, 1.9):
            crane(p, .12)
    for x in (-3.95, -3.1, -1.1, 1.1, 3.1, 3.95):
        p.box("soot", (x, .1, 1.9), (.15, 1.8, .44), foot=False)
    for s in (-1, 1):
        p.poly("navy", [(-4.3 * s, 1.86, 1.9 + .55 * s), (4.3 * s, 1.86, 1.9 + .55 * s), (4.1 * s, 2.25, 1.9), (-4.1 * s, 2.25, 1.9)])
        p.poly("soot", [(-4.3 * s, 1.86, 1.9 + .55 * s), (-4.3 * s, 1.86, 1.9), (4.3 * s, 1.86, 1.9), (4.3 * s, 1.86, 1.9 + .55 * s)])
        p.poly("navy", [(4.3 * s, 1.86, 1.9 - .55), (4.1 * s, 2.25, 1.9), (4.3 * s, 1.86, 1.9 + .55)], both=True)
        p.box("plaster", (s * 2.55, -.3, -.1), (.4, 1.75, 3.7), top="navy")
        p.box("dark", (s * 2.75, -.4, -2.1), (.8, .8, .6), (0, 20 * s, 0), taper=.8)
    p.box("black", (0, 2.18, 1.9), (8.3, .16, .2))


def hid_panel(p):
    """The third panel, hung on a pin: its crane is upside down, and nobody has liked to say."""
    p.box("paper", (0, .14, 0), (1.9, 1.7, .16))
    for a in (0, 180):
        with p.on(0, 0, 0, ry=a):
            crane(p, .1, a == 0)
    for s in (-1, 1):
        p.box("soot", (s * .93, .14, 0), (.07, 1.7, .22), foot=False)


def hid_lantern(p):
    """A stone lantern whose head has been turned so often that its neck shines."""
    p.lathe(["dark", "stone"], (0, 0, 0), [(.75, -.3), (.72, .18), (.5, .3)], 8, flat=True)
    p.lathe(["stone", "stone", "brass", "stone"], (0, .28, 0), [(.34, 0), (.2, .25), (.2, .8), (.24, .9), (.46, 1.1)], 8)
    with p.on(0, 1.38, 0):
        p.box("stone", (0, 0, 0), (.98, .14, .98))
        p.box("dark", (0, .14, 0), (.62, .55, .62), foot=False)
        p.box("ember", (0, .2, .1), (.42, .42, .46), foot=False)  # lit at the front alone
        p.box("dark", (0, .2, .33), (.05, .42, .03), foot=False)
        p.lathe(["dark", "stone", "moss", "stone"], (0, .68, 0), [(.5, -.02), (.9, .02), (.45, .32), (.12, .48), (.1, .55)], 6, flat=True)
        p.lathe(["stone"], (0, 1.2, 0), [(.08, 0), (.16, .12), (0, .36)], 6)


def hid_screen(p):
    """A folding screen of three leaves, for a room. There is no room."""
    for x, z, a in ((-1.4, .22, 17), (0, 0, 0), (1.4, .22, -17)):
        with p.on(x, 0, z, ry=a):
            p.box("paper", (0, .12, 0), (1.3, 1.85, .05))
            for s in (-1, 1):
                p.box("soot", (s * .68, -.1, 0), (.09, 2.15, .11))
            for y in (.05, .7, 1.95):
                p.box("soot", (0, y, 0), (1.34, .09, .1))
    p.box("soot", (0, .1, .03), (.05, 1.9, .06), foot=False)


def hid_boulder(p):
    """A boulder, from the front. From the back, a front room."""
    hollow(p, [(3.05, -.5), (3.25, .9), (2.8, 2.2), (1.9, 3.05)], [(2.35, 0), (2.35, 1.7), (1.7, 2.75)], ["dark", "stone", "stone", "moss"], "wood", 128, 9, .07, 4, cut="dark")
    with p.on(0, 0, -2.98, ry=180):  # the face it keeps to you: two moss brows and a rope with charms
        for s in (-1, 1):
            p.box("moss", (s * .7, 1.5, .0), (1.0, .26, .4), (0, 0, s * 14), taper=.8)
            p.box("soot", (s * .68, 1.2, .1), (.55, .15, .2), foot=False)
        p.box("soot", (.1, .6, .17), (1.3, .1, .14), (0, 0, 3), foot=False)
    p.rod("oak", [(-2.15, 1.95, 1.0), (2.15, 1.95, 1.0)], .07, n=5)
    for i in range(3):
        p.poly("navy", [(-1.35 + i * .9, 1.3, 1.02), (-.5 + i * .9, 1.3, 1.02), (-.5 + i * .9, 1.95, 1.0), (-1.35 + i * .9, 1.95, 1.0)], both=True)


def hid_bell(p):
    """A bell in a timber frame, with its striking log."""
    for s in (-1, 1):
        p.box("dark", (s * 1.25, -.4, 0), (.6, .6, .6), taper=.85)
        p.rod("wood", [(s * 1.28, .1, 0), (s * 1.1, 2.9, 0)], .13, n=6)
    p.box("wood", (0, 2.35, 0), (2.9, .18, .18))
    p.box("red", (0, 2.8, 0), (3.3, .2, .28))
    for s in (-1, 1):
        p.poly("navy", [(-1.95 * s, 3.0, .5 * s), (1.95 * s, 3.0, .5 * s), (1.8 * s, 3.4, 0), (-1.8 * s, 3.4, 0)], both=True)
    p.lathe(["brass", "deep", "deep", "brass", "deep"], (0, 1.1, 0), [(.47, 0), (.46, .12), (.4, .5), (.37, .8), (.33, .95), (0, 1.12)], 10)
    p.rod("rope", [(0, 2.2, 0), (0, 2.4, 0)], .06, n=4)
    p.rod("oak", [(0, 1.42, .6), (0, 1.5, 1.7)], .1, n=6, end="pale")
    for z in (.8, 1.5):
        p.rod("rope", [(0, 1.5, z), (0, 2.85, .1)], .02, n=3)


def hid_well(p):
    """A well: a stone ring, a little roof, rungs, and no rope or bucket at all."""
    n = 10
    for j in range(n):
        a, b = math.tau * j / n, math.tau * (j + 1) / n
        o = lambda t, r, y: (math.sin(t) * r, y, math.cos(t) * r)
        col = "stone" if j % 2 else "dark"
        p.poly(col, [o(a, 1.55, -.4), o(b, 1.55, -.4), o(b, 1.5, .8), o(a, 1.5, .8)])
        p.poly("stone", [o(a, 1.5, .8), o(b, 1.5, .8), o(b, 1.2, .8), o(a, 1.2, .8)])
        p.poly("deep", [o(b, 1.2, .03), o(a, 1.2, .03), o(a, 1.2, .8), o(b, 1.2, .8)])
        p.tri("soot", (0, .03, 0), o(a, 1.2, .03), o(b, 1.2, .03))
    for s in (-1, 1):
        p.box("wood", (s * 1.38, .5, 0), (.14, 2.4, .14))
    for s in (-1, 1):
        p.poly("navy", [(-1.8 * s, 2.7, 1.1 * s), (1.8 * s, 2.7, 1.1 * s), (1.6 * s, 3.5, 0), (-1.6 * s, 3.5, 0)], both=True)
    for s in (-1, 1):
        p.rod("pale", [(s * .28, .02, -1.0), (s * .28, 1.45, -1.12)], .045, n=5)
    for y in (.3, .7, 1.1):
        p.rod("pale", [(-.28, y, -1.04), (.28, y, -1.04)], .04, n=4)


def hid_crow(p):
    """A crow, whittled. Its beak is a peg."""
    p.lathe(["soot", "soot", "black"], (0, .1, 0), [(0, 0), (.17, .14), (.19, .36), (.09, .58), (0, .6)], 7, (30, 0, 0), sz=1.1)
    p.lathe(["soot"], (0, .55, .3), [(0, -.02), (.13, .08), (.13, .2), (0, .3)], 7)
    p.lathe(["brass"], (0, .68, .4), [(.05, 0), (0, .28)], 5, (95, 0, 0))
    p.poly("soot", [(-.11, .2, -.2), (.11, .2, -.2), (.16, .02, -.7), (-.16, .02, -.7)], both=True)
    for s in (-1, 1):
        p.box("paper", (s * .1, .71, .36), (.05, .05, .05))
        p.rod("brass", [(s * .07, -.02, .02), (s * .07, .18, .02)], .02, n=3)


def hid_cairn(p):
    """A walkers' cairn. Everybody has put a stone on it. Nobody has asked what it is standing on."""
    prof = [(3.1, -.4), (2.95, .5), (2.4, .55), (2.3, 1.15), (1.75, 1.2), (1.65, 1.8), (1.05, 1.85), (.95, 2.4), (.45, 2.45), (.35, 2.85), (0, 2.9)]
    p.lathe(["dark", "stone", "stone", "moss", "dark", "stone", "stone", "moss", "stone", "stone"], (0, 0, 0), prof, 8, wob=.1, seed=7, flat=True)


def hid_pond(p):
    """A round pond, and the boards somebody left a hand under the water. The ducks know."""
    hollow_ring = [(7.9, -.5), (7.7, .1), (7.3, .36), (6.9, .3), (6.8, -.2)]
    p.lathe(["husk", "moss", "moss", "husk"], (0, 0, 1.5), hollow_ring, 22, wob=.02)
    p.lathe(["water"], (0, 0, 1.5), [(6.95, .2), (0, .2)], 22)
    for (x0, z0), (x1, z1) in zip(WALK, WALK[1:]):  # seen through the water
        a = math.degrees(math.atan2(x1 - x0, z1 - z0))
        k = math.hypot(x1 - x0, z1 - z0)
        for i in range(round(k / .55)):
            t = (i + .5) / round(k / .55)
            p.box("pond", (x0 + (x1 - x0) * t, .17, z0 + (z1 - z0) * t), (1.0, .045, .38), (0, a + 4 * math.sin(i * 3.1), 0), foot=False)
    for i, (x, z) in enumerate(((-3.6, 5.6), (-4.6, 3.4), (4.3, 4.2), (5.0, 1.2), (-5.2, .4), (1.9, 7.2), (4.0, -2.6))):
        p.lathe(["leaf"], (x, .21, z), [(.42, 0), (.38, .03), (0, .03)], 7)
        if i % 3 == 0:
            p.lathe(["paper", "red"], (x + .1, .22, z), [(.05, 0), (.17, .14), (0, .1)], 6)


WALK = [(1.4, 8.4), (1.4, 6.3), (-1.5, 5.3), (-1.5, 3.6), (.4, 2.9), (.4, 1.8)]  # play_hidden.gd WALK


def reed(p, x, z, h, k):
    with p.on(x, 0, z, rx=6 * math.sin(k * 1.7), rz=7 * math.sin(k * 2.9)):
        p.lathe(["shade", "leaf", "rice"], (0, 0, 0), [(.1, -.2), (.21, h * .4), (.15, h * .75), (0, h * 1.05)], 4, flat=True)
        p.rod("oak", [(.1, h * .6, 0), (.14, h * 1.05, .02)], .02, n=3)
        p.rod("wood", [(.13, h * 1.0, .02), (.15, h * 1.18, .02)], .06, n=5)


def hid_reeds(p):
    """A clump of reeds too thick to see into, which is the idea."""
    for i in range(19):
        a = math.tau * i / 19
        reed(p, math.sin(a) * 2.5, math.cos(a) * 1.9, 2.5 + .5 * math.sin(i * 2.2), i)
    for i in range(9):
        reed(p, math.sin(i * 2.4) * 1.3, math.cos(i * 2.4) * .9, 3.1 + .3 * math.sin(i), i + 20)


def hid_hut(p):
    """A reed-cutter's hide on the island."""
    p.lathe(["husk", "moss"], (0, 0, 0), [(3.4, -.4), (3.2, .14), (0, .16)], 14, wob=.04)
    for i in range(10):
        a = math.radians(70 + 220 * i / 9)
        reed(p, math.sin(a) * 2.75, math.cos(a) * 2.3, 1.7 + .35 * math.sin(i * 2.2), i)
    for x in (-2.2, 2.2):
        for z, h in ((-1.8, 1.75), (.5, 2.35)):
            p.rod("oak", [(x, -.2, z), (x, h, z)], .08, n=5)
    p.box("wood", (0, .1, -1.85), (4.4, 1.5, .08), foot=False)
    for s in (1, -1):
        p.poly("straw", [(-2.6 * s, 1.72, -2.3), (-2.6 * s, 2.25, -.3), (2.6 * s, 2.25, -.3), (2.6 * s, 1.72, -2.3)])
    p.box("thatch", (0, 2.2, -.3), (5.3, .12, .18))
    for x in (-1.5, 0, 1.5):
        p.box("thatch", (x, 1.95, -1.3), (.16, .1, 2.1), (-14, 0, 0))


def shade(p, x, y, z, s=1.0, tea=True):
    """A ninja kneeling, in outline: a topknot, and a cup held up."""
    q = lambda *pts: [(x + a * s, y + b * s, z) for a, b in pts]
    p.poly("soot", q((-.36, 0), (.36, 0), (.3, .2), (.2, .5), (0, .56), (-.2, .5), (-.3, .2)), both=True)
    p.poly("soot", q((0, .5), (.13, .6), (.14, .78), (.04, .9), (-.09, .89), (-.16, .76), (-.12, .6)), both=True)
    p.poly("soot", q((-.02, .86), (.03, .86), (.1, 1.05), (-.06, 1.04)), both=True)
    p.poly("soot", q((.12, .42), (.14, .3), (.4, .52), (.36, .6)), both=True)
    if tea:
        p.poly("soot", q((.36, .58), (.48, .58), (.51, .7), (.33, .7)), both=True)


def hid_shades(p):
    """Who is behind the screen of an evening."""
    shade(p, -1.35, .55, .3, 1.15)
    shade(p, -.1, .7, .1, 1.05, False)
    with p.on(1.4, 0, .28, ry=180):
        shade(p, 0, .55, 0, 1.15)


def own_meadow(p):
    """Hats, for the scarecrow's moods."""
    p.rod("oak", [(1.5, 0, .5), (1.5, 1.75, .5)], .05, n=5)
    for y, a, c in ((.75, 14, "straw"), (1.2, -12, "red"), (1.7, 6, "thatch")):
        p.lathe([c], (1.5, y, .5), [(.42, 0), (.2, .14), (0, .26)], 9, (a, 0, a))


def own_forest(p):
    """What casts it: a cut-out on a stick, and the light for it."""
    with p.on(1.45, .1, .45, ry=-30):
        p.rod("oak", [(0, 0, 0), (0, 1.0, 0)], .03, n=4)
        shade(p, 0, .6, 0, 1.0)


def own_marsh(p):
    """A decoy duck. It is the head of the family."""
    p.lathe(["oak"], (1.5, .1, .5), [(.1, 0), (.26, .12), (.22, .26), (0, .3)], 8, sz=1.4)
    p.lathe(["leaf"], (1.5, .32, .78), [(.06, 0), (.13, .12), (0, .28)], 7)
    p.box("brass", (1.5, .42, .92), (.1, .05, .16))


def own_quarry(p):
    """Forty greys, and they are all the right one."""
    for i, c in enumerate(("stone", "dark", "deep", "moss")):
        p.lathe(["wood", "wood", c], (1.1 + .28 * (i % 2) + .2 * (i // 2), .09, .2 + .45 * (i // 2)), [(.11, 0), (.14, .22), (.12, .22), (0, .2)], 7)
    p.rod("pale", [(1.1, .28, .2), (1.32, .85, .1)], .02, n=4)
    p.poly("paper", [(1.0, .1, -1.3), (1.9, .1, -1.3), (1.9, 1.0, -1.45), (1.0, 1.0, -1.45)], both=True)
    p.lathe(["stone"], (1.45, .3, -1.36), [(.3, 0), (.24, .2), (0, .38)], 7, sz=.15, flat=True)


def own_ruins(p):
    """The painter stood on their head, it turns out."""
    for s in (-1, 1):
        p.rod("oak", [(1.45 + s * .4, .05, .1), (1.45, 1.5, .3)], .035, n=4)
    with p.on(1.45, .1, .22, ry=-25):
        p.box("paper", (0, .4, 0), (.8, .8, .04), (-8, 0, 0))
        with p.on(0, .28, .0, rx=-8, s=.55):
            crane(p, .06, True)


def own_ashlands(p):
    for i in range(3):
        p.lathe(["dark", "red", "dark"], (1.2 + .32 * i, .09, .5 - .2 * (i % 2)), [(.1, 0), (.16, .2), (.07, .36), (.1, .44)], 7)
    p.lathe(["stone", "stone", "brass"], (1.5, .09, 1.0), [(.24, 0), (.24, .1), (.1, .12), (.1, .3)], 8)


def own_moor(p):
    """The neighbours."""
    for i in range(3):
        x = 1.0 + .45 * i
        p.rod("oak", [(x, .05, .5), (x, .9 + .2 * i, .5)], .025, n=4)
        shade(p, x, .55 + .2 * i, .5, .7, i == 1)


def own_strid(p):
    """The handle."""
    p.box("wood", (1.5, .05, .3), (.5, .75, .5), taper=.7)
    with p.on(1.5, .95, .3, rx=12):
        for i in range(4):
            with p.on(ry=45 * i):
                p.box("oak", (0, 0, 0), (1.2, .07, .07))
        p.lathe(["brass"], (0, -.1, 0), [(.12, 0), (.12, .2), (0, .24)], 7)


def own_brim(p):
    """An ear, for hearing what you will be needing to say."""
    p.lathe(["brass", "brass", "deep"], (1.5, .25, .5), [(.04, -.1), (.1, .5), (.36, .95), (.3, .93), (0, .6)], 9, (25, 40, 0))
    p.box("wood", (1.5, .05, .5), (.35, .3, .35), taper=.6)


def own_cove(p):
    """A fox's head, off duty."""
    p.rod("oak", [(1.5, .05, .4), (1.5, .8, .4)], .05, n=5)
    p.lathe(["stone"], (1.5, .75, .4), [(.1, 0), (.24, .14), (.14, .36), (0, .4)], 8)
    p.lathe(["stone", "soot"], (1.5, .9, .58), [(.12, 0), (.05, .22), (0, .26)], 6, (95, 0, 0))
    for s in (-1, 1):
        p.lathe(["stone"], (1.5 + s * .13, 1.08, .38), [(.08, 0), (0, .3)], 4, (0, 0, -s * 12))
    p.lathe(["red"], (1.5, .6, .4), [(.22, 0), (.1, .16)], 8)


def own_edge(p):
    """Slippers for visitors. There have been none, in pairs."""
    for i in range(6):
        x, z = 1.15 + .4 * (i % 2), .05 + .42 * (i // 2)
        for s in (-.08, .08):
            p.box(("red", "navy", "straw")[i // 2], (x + s, .09, z), (.12, .07, .3), taper=.85)


def own_nab(p):
    """The other end of the string."""
    p.box("wood", (1.5, .05, .4), (.6, .1, .5))
    for s in (-1, 1):
        p.box("wood", (1.5 + s * .25, .1, .4), (.08, .6, .2))
    p.rod("rope", [(1.28, .5, .4), (1.72, .5, .4)], .15, n=8, end="oak")
    p.rod("rope", [(1.5, .6, .4), (1.9, 2.3, -.9)], .02, n=3)
    p.lathe(["brass", "brass"], (1.9, 2.15, -.9), [(.15, 0), (.1, .16), (0, .22)], 7)


def hid_table(p):
    """Where all twelve sit down in the end: a long low table, laid."""
    p.box("red", (0, .3, 0), (6.4, .12, 1.3), top="paper")
    for x in (-2.9, 0, 2.9):
        p.box("wood", (x, -.2, 0), (.14, .5, 1.0), foot=False)
    for s in (-1, 1):
        p.poly("red", [(-3.2 * s, .05, .66 * s), (3.2 * s, .05, .66 * s), (3.2 * s, .42, .66 * s), (-3.2 * s, .42, .66 * s)])
        for i in range(5):
            p.lathe(["paper", "leaf"], (-2.5 + i * 1.25, .42, s * .42), [(.06, 0), (.1, .12), (0, .1)], 6)
    for x in (-1.6, 1.3):
        p.lathe(["soot", "soot", "deep"], (x, .42, 0), [(.12, 0), (.22, .14), (.12, .28), (0, .36)], 8)
    p.lathe(["paper"], (0, .42, 0), [(.3, 0), (.34, .05), (0, .05)], 9)
    p.lathe(["brass", "red"], (0, .47, 0), [(.24, 0), (.24, .2), (0, .22)], 9)


PIECES = [f for k, f in list(globals().items()) if k.startswith(("hid_", "own_"))] if "--sheet" in sys.argv else []  # for region_parts.py


class Strokes(Piece):
    """Writes down what it is asked to draw."""
    def __init__(self):
        super().__init__()
        self.did = []

    def put(self, *row):
        self.did.append([0 if v is False else 1 if v is True else v for v in row])

    def on(self, x=0, y=0, z=0, rx=0, ry=0, rz=0, s=1.0):
        self.put("(", *flat((x, y, z, rx, ry, rz, s)))
        return self

    def __exit__(self, *_):
        self.put(")")

    def tri(self, col, a, b, c, n=None):
        self.put("p", col, 0, *flat((a, b, c)))

    def poly(self, col, pts, both=False):
        self.put("p", col, both, *flat(pts))

    def box(self, col, c, size, rot=(0, 0, 0), top=None, taper=1.0, foot=True):
        self.put("b", col, top or col, foot, *flat((c, size, rot, taper)))

    def rod(self, col, pts, r0, r1=None, n=6, end=None):
        self.put("r", col, end or col, n, *flat((r0, r0 if r1 is None else r1)), *flat(pts))

    def lathe(self, cols, at, prof, n=10, rot=(0, 0, 0), sx=1.0, sz=1.0, wob=0.0, seed=0.0, flat=False):
        self.put("l", cols if isinstance(cols, list) else [cols], n, flat, *FLAT((wob, seed, sx, sz, at, rot)), FLAT(prof))

    def hollow(self, outs, ins, cols, inside, gap=130, n=9, wob=0.0, seed=0.0, cut=None, jag=0.0):
        self.put("h", cols, inside, cut or cols[0], n, *flat((gap, wob, seed, jag)), flat(outs), flat(ins))


def flat(v):
    """Every number in it, to the centimetre (the small ones to the millimetre), as short as it can be written."""
    if isinstance(v, (tuple, list)):
        return [n for q in v for n in flat(q)]
    v = round(float(v), 2 if abs(v) >= 1 else 3)
    return [int(v) if v == int(v) else v]


FLAT = flat

if __name__ == "__main__":
    out = {}
    for fn in PIECES:
        p = Strokes()
        fn(p)
        out[fn.__name__] = p.did
    used = {c for d in out.values() for r in d for v in r for c in (v if isinstance(v, list) else [v]) if isinstance(c, str)}
    path = Path(__file__).resolve().parents[2] / "game/land/hidden.json"
    path.write_text(json.dumps({"hue": {k: v for k, v in HUE.items() if k in used}, "do": out}, separators=(",", ":")))
    import gzip
    print(len(out), "pieces", path.stat().st_size, "bytes,", len(gzip.compress(path.read_bytes(), 9)), "packed")
elif "--sheet" not in sys.argv:
    PIECES = []  # not into region_parts.bin

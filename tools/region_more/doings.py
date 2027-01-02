"""What the happenings on the land leave behind (game/land/doing.gd, docs/DOINGS.md): a pedlar's cart and shop, a landing, a fire
bell, a puppet theatre, a toll bridge, a fox and its shrine, and the small spirits of the night parade.

    python3 tools/region_more/doings.py                                 writes game/land/doings.json
    python3 tools/region_parts.py --sheet OUT.png d_shop d_fox ...      a picture, as for any other piece

The land's pack is nearly full, and triangles are what fills it. So these pieces do not go into region_parts.bin: what is
written is how each is drawn (its boxes, bars, turned things, sheets and roofs, a tenth of the size), and game/land/doing_parts.gd
draws it again in the game with the same rules as region_parts.py `Piece`. A new kind of shape wants its twin there."""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from region_parts import HUE, Piece  # noqa: E402


class Said(Piece):
    """A piece that writes down what it is told to draw."""
    def __init__(self):
        super().__init__()
        self.ops = []

    def on(self, x=0, y=0, z=0, rx=0, ry=0, rz=0, s=1.0):
        self.ops.append(["(", x, y, z, rx, ry, rz])
        return super().on(x, y, z, rx, ry, rz, s)

    def __exit__(self, *a):
        self.ops.append([")"])
        super().__exit__(*a)

    def poly(self, col, pts, both=False):
        self.ops.append(["p", col, [x for q in pts for x in q], int(both)])

    def box(self, col, c, size, rot=(0, 0, 0), top=None, taper=1.0, foot=True):
        self.ops.append(["b", col, *c, *size, *rot, top or col, taper])

    def rod(self, col, pts, r0, r1=None, n=6, end=None):
        self.ops.append(["r", col, [x for q in pts for x in q], r0, r0 if r1 is None else r1, n])

    def lathe(self, cols, at, prof, n=10, rot=(0, 0, 0), sx=1.0, sz=1.0, wob=0.0, seed=0.0, flat=False):
        self.ops.append(["l", cols, *at, [[*q, 0, 0][:4] for q in prof], n, *rot, sx, sz, int(flat)])


def eaves(p, y, w, d, h, n=5, dark="navy", lit="slate", gable="wood", lift=.28):
    """A swept gable roof, ridge along x, eaves w by d: the slope hollow, the corners turned up, a tile's ridge on top."""
    if isinstance(p, Said):
        p.ops.append(["e", y, w, d, h, n, dark, lit, gable, lift])
        return
    def at(u, k, s):
        up = (0, h * .36, h)[k] + lift * abs(u) ** 3 * (1 - k / 2)
        return (u * w / 2 * (1 - .03 * k), y + up, s * (d / 2, d * .26, .08)[k])
    for s in (1, -1):
        for i in range(n):
            a, b = -1 + 2 * i / n, -1 + 2 * (i + 1) / n
            for k in (0, 1):
                q = [at(a, k, s), at(b, k, s), at(b, k + 1, s), at(a, k + 1, s)]
                p.poly(lit if i % 2 else dark, q if s > 0 else q[::-1])
            q = [at(a, 0, s), at(b, 0, s)]
            e = [(x, v - .14, z * .97) for x, v, z in q]
            p.poly("soot", [e[0], e[1], q[1], q[0]] if s > 0 else [q[0], q[1], e[1], e[0]])
    for s in (1, -1):
        p.poly(gable, [(s * w * .44, y + .02, d * .42), (s * w * .44, y + .02, -d * .42), (s * w * .44, y + h * .96, 0)][::s])
    p.poly("soot", [(-w * .46, y - .1, d * .45), (-w * .46, y - .1, -d * .45), (w * .46, y - .1, -d * .45), (w * .46, y - .1, d * .45)])
    p.box("black", (0, y + h - .04, 0), (w * .98, .2, .24), foot=False)
    for s in (-1, 1):
        p.box("black", (s * w * .48, y + h - .02, 0), (.16, .42, .3), taper=.6, foot=False)


def lamp(p, x, y, z, r=.17):
    p.lathe(["soot", "ember", "soot"], (x, y - r * 2.4, z), [(r * .55, 0), (r, r * .9), (r * .55, r * 2.2), (0, r * 2.4)], 6)


def d_wheel(p):
    """Lies in the plane of x and y, its middle at the origin."""
    ring = [(math.cos(math.tau * i / 10) * .52, math.sin(math.tau * i / 10) * .52, 0) for i in range(11)]
    p.rod("wood", ring, .07, n=4)
    for i in range(3):
        a = math.pi * i / 3
        p.rod("oak", [(math.cos(a) * .5, math.sin(a) * .5, 0), (-math.cos(a) * .5, -math.sin(a) * .5, 0)], .04, n=3)
    p.lathe(["brass"], (0, 0, -.12), [(.12, 0), (.1, .24), (0, .26)], 6, (90, 0, 0))


def d_cart(p):
    """A pedlar's handcart without its wheels, the bed's foot at 0: a tower of other people's things under a patched cloth."""
    p.box("oak", (0, 0, 0), (2.5, .14, 1.3), top="pale")
    for s in (-1, 1):
        p.box("wood", (0, .14, s * .62), (2.5, .26, .07), foot=False)
        p.rod("wood", [(1.1, .06, s * .5), (2.7, .16, s * .42)], .05, n=4)
    p.rod("wood", [(2.6, .15, -.5), (2.6, .15, .5)], .045, n=4)
    p.rod("soot", [(0, -.04, -.85), (0, -.04, .85)], .06, n=4)
    p.box("red", (-.75, .14, 0), (.8, .62, 1.0), taper=.96, top="wood")
    p.box("navy", (.15, .14, .1), (.85, .45, .9), top="slate")
    p.box("pale", (.1, .59, -.05), (.7, .5, .7), (0, 12, 0), taper=.96)
    p.box("moss", (-.75, .76, .05), (.62, .4, .7), (0, -14, 0), taper=.94)
    p.lathe(["straw", "thatch"], (.8, .14, -.2), [(.26, 0), (.3, .3), (.18, .6), (0, .62)], 7)
    p.lathe(["violet", "violet", "brass"], (-.72, 1.16, 0), [(.16, 0), (.26, .2), (.1, .44), (.14, .52), (0, .52)], 7)
    p.lathe(["paper", "paper", "red"], (.12, 1.05, 0), [(0, 0), (.04, .5), (.5, .42), (0, .72)], 7, (0, 0, -24))
    p.rod("oak", [(-1.15, .14, -.55), (-1.15, 2.0, -.55), (-1.0, 2.15, -.3)], .04, n=4)
    lamp(p, -1.0, 2.1, -.3, .15)


def d_shop(p):
    """What the cart became: a roofed roadside shop round a counter, its goods on two shelves, a flag as long as its claims."""
    p.box("dark", (0, -.6, 0), (4.6, .78, 3.2), taper=.97, top="stone")
    p.box("oak", (0, .18, -1.1), (4.0, 2.15, .12), foot=False)
    for s in (-1, 1):
        p.box("oak", (s * 1.95, .18, -.55), (.12, 2.15, 1.1), foot=False)
        p.box("wood", (s * 2.0, .18, 1.2), (.17, 2.2, .17), foot=False)
        lamp(p, s * 1.55, 2.2, 1.3, .2)
    p.box("wood", (0, .18, .55), (3.6, .85, .6), top="pale", foot=False)
    p.poly("red", [(-1.75, .3, .87), (1.75, .3, .87), (1.75, .95, .87), (-1.75, .95, .87)])
    for y in (1.15, 1.75):
        p.box("wood", (0, y, -.85), (3.7, .07, .45))
    for i, (x, y, c) in enumerate(((-1.5, 1.22, "red"), (-.9, 1.22, "paper"), (.3, 1.22, "navy"), (1.3, 1.22, "straw"), (-1.1, 1.82, "moss"), (-.2, 1.82, "brass"), (.9, 1.82, "red"))):
        if i % 2:
            p.lathe([c], (x, y, -.8), [(.1, 0), (.17, .14), (.07, .32), (0, .32)], 6)
        else:
            p.box(c, (x, y, -.8), (.4, .3, .3), (0, 9 * i, 0))
    for i in range(5):
        x = -1.75 + .7 * i
        p.poly("paper" if i % 2 else "red", [(x, 1.85, 1.3), (x + .66, 1.85, 1.3), (x + .66, 2.33, 1.25), (x, 2.33, 1.25)], both=True)
    eaves(p, 2.4, 5.4, 4.0, 1.35, 7)
    p.rod("soot", [(2.75, -.3, 1.5), (2.8, 4.9, 1.5)], .06, n=4)
    p.rod("soot", [(2.7, 4.6, 1.5), (3.7, 4.65, 1.5)], .04, n=3)
    for y0, y1, z0, z1 in ((4.6, 3.1, 0, .12), (3.1, 1.7, .12, -.06)):
        p.poly("red", [(2.88, y1, 1.5 + z1), (3.65, y1, 1.5 + z1), (3.65, y0, 1.5 + z0), (2.88, y0, 1.5 + z0)], both=True)
    p.poly("paper", [(3.0, 3.6, 1.62), (3.5, 3.6, 1.62), (3.5, 4.1, 1.58), (3.0, 4.1, 1.58)])


def d_boat(p):
    """A lantern boat: a folded bill with a light in it. Long way along z."""
    for s in (1, -1):
        p.poly("paper", [(0, .36, .78), (s * .3, .24, .3), (s * .3, .24, -.3), (0, .36, -.78), (s * .12, 0, -.35), (s * .12, 0, .35)], both=True)
    p.poly("straw", [(-.27, .2, .3), (.27, .2, .3), (.27, .2, -.3), (-.27, .2, -.3)])
    p.box("ember", (0, .2, 0), (.32, .46, .32), taper=.84, top="soot")


def d_landing(p):
    """A lit landing: a boarded jetty out along +x over the water, a small roofed gate at its foot, a rail of lanterns."""
    for x in (.4, 2.6):
        for s in (-1, 1):
            p.rod("wood", [(x, -2.2, s * .95), (x, 1.0 if s > 0 else 1.9, s * .95)], .1, n=5)
    for i in range(6):
        p.box("oak" if i % 2 else "pale", (-.75 + .72 * i, .04 + .012 * math.sin(i * 3), 0), (.68, .1, 2.1), (0, math.sin(i * 2.7), 0))
    p.rod("rope", [(.4, 1.7, -.95), (1.5, 1.4, -.95), (2.6, 1.7, -.95)], .03, n=3)
    lamp(p, 1.5, 1.4, -.95, .16)
    with p.on(2.6, 1.9, -.95):
        lamp(p, 0, .5, 0, .22)
    for s in (-1, 1):
        p.rod("red", [(-1.25, -.5, s * 1.35), (-1.25, 2.9, s * 1.2)], .12, n=6)
        lamp(p, -.95, 2.3, s * .8, .18)
    p.box("red", (-1.25, 2.45, 0), (.16, .18, 2.9), foot=False)
    with p.on(-1.25, 2.8, 0, ry=90):
        eaves(p, 0, 3.9, 1.3, .55, 5, gable="red", lift=.3)


def d_bell(p):
    """A bronze bell hung from its own beam, its mouth at 0."""
    p.lathe(["brass", "brass", "brass", "soot"], (0, 0, 0), [(.4, 0), (.34, .12), (.28, .55), (.14, .74), (0, .78)], 8)
    p.lathe(["soot"], (0, .16, 0), [(.345, 0), (.335, .07)], 8)
    p.box("soot", (0, .74, 0), (.1, .24, .1), foot=False)


def d_theatre(p):
    """A little theatre on a cart's bed: two red posts, a painted moon, a swept roof, curtains drawn back. Its floor is at 1.1."""
    p.box("wood", (0, .2, -.2), (5.0, .9, 2.5), top="pale", foot=False)
    p.poly("navy", [(-2.5, .2, 1.06), (2.5, .2, 1.06), (2.5, 1.02, 1.06), (-2.5, 1.02, 1.06)])
    for i in range(4):
        p.poly("brass", [(-2.1 + 1.15 * i, .45, 1.08), (-1.5 + 1.15 * i, .45, 1.08), (-1.8 + 1.15 * i, .85, 1.08)])
    for s in (-1, 1):
        for z in (-1.3, .9):
            p.box("red", (s * 2.4, .0, z), (.2, 3.6, .2), foot=False)
        lamp(p, s * 2.4, 3.05, 1.2, .24)
        for k in range(2):  # the curtain, tied back
            x = s * (2.28 - .3 * k)
            p.poly("red", [(x - s * .75, 3.3, .84 - .1 * k), (x, 3.3, .86), (x + s * .02, 1.1, .86), (x - s * .3, 1.1, .84), (x - s * .16, 1.95, .84)], both=True)
    p.poly("deep", [(-2.4, 1.1, -1.25), (2.4, 1.1, -1.25), (2.4, 3.5, -1.25), (-2.4, 3.5, -1.25)])
    p.poly("ember", [(.95 + .5 * math.cos(math.tau * i / 9), 2.65 + .5 * math.sin(math.tau * i / 9), -1.2) for i in range(9)])
    for x, h in ((-1.9, .9), (-1.0, .6), (.2, .75), (1.6, .5)):
        p.poly("slate", [(x - .8, 1.1, -1.17), (x + .8, 1.1, -1.17), (x + .05, 1.1 + h, -1.17)])
    p.box("black", (0, 3.25, .92), (4.8, .36, .12), foot=False)
    eaves(p, 3.6, 6.1, 3.5, 1.3, 7, gable="red", lift=.45)
    for s in (-1, 1):
        p.lathe(["soot"], (s * 1.6, .36, 1.15), [(0, 0), (.38, .0), (.38, .08), (0, .08)], 8, (90, 0, 0))


def d_hero(p):
    """The puppet who is the hero of it: topknot, straw sword. Its rod is below."""
    p.rod("oak", [(0, -.5, 0), (0, .1, 0)], .02, n=3)
    p.lathe(["navy", "navy", "paper"], (0, 0, 0), [(.2, 0), (.15, .25), (.1, .42), (.14, .5), (.13, .68), (0, .74)], 6)
    p.box("soot", (0, .7, -.02), (.2, .1, .22), taper=.5, foot=False)
    p.rod("straw", [(.14, .25, .08), (.5, .62, .12)], .025, n=3)


def d_worm(p):
    """The puppet who is the dragon, and was a sleeve."""
    p.rod("moss", [(-.75, -.3, 0), (-.5, .15, 0), (-.15, .05, 0), (.12, .4, 0)], .1, .15, n=5)
    p.box("moss", (.28, .32, 0), (.44, .2, .28), foot=True)
    p.box("red", (.3, .26, 0), (.36, .07, .2))
    for s in (-1, 1):
        p.box("brass", (.16, .52, s * .09), (.07, .18, .05), (0, 0, 18), taper=.3, foot=False)


def d_bridge(p):
    """A toll bridge along z over 9.6 m: a bowed deck, red rails, and a roofed gate with a bar at its near end (+z)."""
    def y(z):
        return .62 * (1 - (z / 5.0) ** 2)
    n = 10
    for i in range(n):
        z0, z1 = -5 + i, -4 + i
        p.poly("oak" if i % 2 else "pale", [(-1.1, y(z1), z1), (1.1, y(z1), z1), (1.1, y(z0), z0), (-1.1, y(z0), z0)])
    for s in (-1, 1):
        line = [(s * 1.05, y(z), z) for z in (-5, -2.5, 0, 2.5, 5)]
        p.rod("wood", [(a, b - .12, c) for a, b, c in line], .15, n=4)
        p.rod("red", [(a, b + .85, c) for a, b, c in line], .06, n=4)
        for a, b, c in line:
            p.rod("red", [(a, b - .1 - (1.9 if abs(c) < 3 else .5), c), (a, b + 1.0, c)], .08, n=4)
        p.lathe(["brass"], (s * 1.05, y(0) + 1.0, 0), [(.11, 0), (.1, .12), (0, .26)], 5)
        p.rod("red", [(s * 1.45, -.6, 5.3), (s * 1.4, 2.9, 5.3)], .13, n=6)
        lamp(p, s * .95, 2.4, 5.3, .2)
    p.box("red", (0, 2.45, 5.3), (3.3, .2, .18), foot=False)
    with p.on(0, 2.8, 5.3):
        eaves(p, 0, 4.2, 1.5, .65, 5, gable="red")
    p.box("paper", (0, 2.1, 5.42), (1.1, .34, .05))


def d_fox(p):
    """The stone fox off its plinth, in the middle of a step. Looks along +z."""
    p.lathe(["stone"], (0, .42, -.42), [(.1, -.02), (.21, .08), (.2, .5), (.17, .8), (0, .88)], 7, (90, 0, 0))
    for x, z, k in ((-.11, .34, .1), (.11, .28, -.12), (-.11, -.28, -.1), (.11, -.34, .12)):
        p.rod("stone", [(x, .46, z), (x, 0, z + k)], .075, .05, n=4)
    p.lathe(["stone"], (0, .5, .36), [(.16, 0), (.12, .3), (0, .36)], 6, (24, 0, 0))
    p.lathe(["stone", "stone", "soot"], (0, .84, .36), [(.13, 0), (.16, .12), (.06, .4), (0, .42)], 6, (98, 0, 0))
    for s in (-1, 1):
        p.lathe(["stone"], (s * .1, .93, .42), [(.065, 0), (0, .25)], 4, (0, 0, -s * 12), sz=.6)
    p.lathe(["red"], (0, .58, .4), [(.19, 0), (.15, .13)], 7, (24, 0, 0))
    p.lathe(["stone"], (0, .5, -.42), [(.05, 0), (.15, .35, 0, -.1), (.12, .66, 0, -.02), (0, .85, 0, .12)], 6, (-52, 0, 0))


def d_shrine(p):
    """The fox's shrine: a red gate, two steps, a small roofed house for it with a rope and paper, its cushion at 0.95."""
    p.box("dark", (0, -.5, -.6), (3.2, .82, 2.6), taper=.96, top="stone")
    p.box("stone", (0, .0, 1.0), (1.4, .17, .6), foot=False)
    p.box("wood", (0, .32, -.7), (1.9, .55, 1.5), top="oak", foot=False)
    p.box("red", (0, .87, -.55), (.9, .1, .9), foot=False)
    p.box("oak", (0, .87, -1.4), (1.8, 1.55, .08), foot=False)
    for s in (-1, 1):
        p.box("wood", (s * .9, .87, .0), (.13, 1.6, .13), foot=False)
        lamp(p, s * .62, 2.35, .12, .15)
    p.rope((-.9, 2.2, .1), (.9, 2.2, .1), .16, 3, .05, 4)
    eaves(p, 2.45, 2.9, 2.7, 1.0, 5)
    for s in (-1, 1):
        p.rod("red", [(s * 1.35, -.5, 2.6), (s * 1.2, 3.3, 2.6)], .14, n=6)
    p.box("red", (0, 2.6, 2.6), (3.0, .2, .17), foot=False)
    p.loft("black", [(-1.9, 3.28, 2.75), (1.9, 3.28, 2.75), (1.9, 3.28, 2.45), (-1.9, 3.28, 2.45)], [(-2.1, 3.62, 2.8), (2.1, 3.62, 2.8), (2.1, 3.62, 2.4), (-2.1, 3.62, 2.4)])


def eyes(p, x, y, z, r=.05):
    for s in (-1, 1):
        p.poly("soot", [(s * x - r, y - r, z), (s * x + r, y - r, z), (s * x + r, y + r, z), (s * x - r, y + r, z)])


def d_gamp(p):
    """A parasol on its one leg."""
    p.lathe(["violet", "violet", "soot"], (0, .55, 0), [(.5, 0), (.28, .45), (.04, .95), (0, 1.1)], 8, flat=True)
    p.lathe(["paper"], (0, .84, .345), [(.14, 0), (.13, .03), (0, .03)], 7, (66, 0, 0))
    p.lathe(["soot"], (0, .85, .385), [(.06, 0), (0, .01)], 5, (66, 0, 0))
    p.rod("pale", [(0, .6, 0), (0, .06, 0), (0, .03, .2)], .05, n=4)
    p.poly("red", [(-.07, .6, .42), (.07, .6, .42), (.05, .3, .52)], both=True)


def d_pot(p):
    """A kettle with somewhere to be."""
    p.lathe(["deep", "slate", "slate", "soot"], (0, .22, 0), [(.16, 0), (.32, .12), (.3, .32), (.1, .44), (0, .52)], 8)
    p.rod("slate", [(.26, .38, 0), (.46, .52, 0), (.52, .66, 0)], .06, .035, n=4)
    p.rod("soot", [(-.22, .6, 0), (-.16, .88, 0), (.16, .88, 0), (.22, .6, 0)], .025, n=3)
    for s in (-1, 1):
        p.rod("pale", [(s * .12, .26, 0), (s * .13, 0, .03)], .04, n=3)
    with p.on(0, .48, .29):
        p.poly("paper", [(-.16, -.06, .02), (.16, -.06, .02), (.13, .07, 0), (-.13, .07, 0)])
        eyes(p, .07, 0, .03, .035)


def d_lump(p):
    """A paper lantern with a face, hopping: unlit until somebody sees to it."""
    p.lathe(["soot", "paper", "paper", "soot"], (0, .12, 0), [(.16, 0), (.28, .1), (.3, .5), (.16, .68), (0, .7)], 8)
    eyes(p, .1, .5, .31, .045)
    p.poly("red", [(-.14, .28, .3), (.14, .28, .3), (.1, .38, .31), (-.1, .38, .31)])


def d_mop(p):
    """A straw boot coat with two eyes in it, and nobody."""
    p.lathe(["straw", "thatch", "straw"], (0, 0, 0), [(.36, 0), (.3, .4), (.17, .74), (0, .9)], 7, flat=True)
    with p.on(0, .52, .27):
        p.box("soot", (0, -.08, -.1), (.3, .17, .14), foot=False)
        for s in (-1, 1):
            p.box("ember", (s * .07, -.03, -.01), (.05, .06, .04), foot=False)


def d_fire(p):
    """A fire on a roof: five tongues leaning one way, the small ones red. Its foot goes down into the thatch."""
    for x, z, r, h, c, lean in ((-.62, .1, .3, 1.0, "red", .1), (.66, .05, .3, 1.15, "red", .3), (-.25, .14, .42, 1.75, "ember", .2), (.3, .16, .36, 1.3, "ember", .3), (.02, -.14, .5, 2.3, "red", .34)):
        p.lathe([c], (x, 0, z), [(r * .7, -.45), (r, .16 * h), (r * .8, .42 * h, lean * .25), (r * .34, .74 * h, lean * .5), (0, h, lean * 1.3)], 6)


def d_smoke(p):
    """One roll of smoke, as the clouds are drawn: four lumps with a flat foot."""
    for x, y, z, r in ((0, .1, 0, .85), (-.8, -.2, .1, .55), (.8, -.1, -.1, .62), (.25, .62, .05, .5)):
        p.lathe(["dark"], (x, y, z), [(r * .5, -r * .6), (r * .92, -r * .35), (r, 0), (r * .92, r * .38), (r * .7, r * .7), (r * .38, r * .92), (0, r)], 11)


ALL = [d_wheel, d_cart, d_shop, d_boat, d_landing, d_bell, d_theatre, d_hero, d_worm, d_bridge, d_fox, d_shrine, d_gamp, d_pot, d_lump, d_mop, d_fire, d_smoke]
PIECES = ALL if "--sheet" in sys.argv else []  # for region_parts.py


def short(v):
    if isinstance(v, (list, tuple)):
        return [short(x) for x in v]
    return round(v, 3) + 0 if isinstance(v, float) else v


if __name__ == "__main__":
    out = {"hue": {}}
    for fn in ALL:
        p = Said()
        fn(p)
        out[fn.__name__] = short(p.ops)
    text = json.dumps(out)
    out["hue"] = {k: v for k, v in HUE.items() if f'"{k}"' in text}
    to = Path(__file__).resolve().parent.parent.parent / "game/land/doings.json"
    to.write_text(json.dumps(out, separators=(",", ":")) + "\n")
    print(len(ALL), "pieces", to.stat().st_size, "bytes")

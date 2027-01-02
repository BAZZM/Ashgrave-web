"""What stands round the ground of the great fights (docs/GATES.md): small parts, front to +z, that game/land/arenas.gd sets in a ring
and puts together as one mesh. tools/gate_parts.py packs them with the halls' entrances."""
import math

import gates
from region_parts import HUE

HUE.update(iron="3A3F52", feather="39415C")


def ar_flag(p):
    """A tall narrow flag; the cloth is navy and may be swapped for another colour."""
    p.rod("soot", [(0, -.5, 0), (.03, 6.4, 0)], .08, .05, n=5)
    p.rod("soot", [(-.1, 6.15, 0), (1.0, 6.2, 0)], .035, n=3)
    ys = [(6.15, 0), (5.0, .1), (3.7, -.08), (2.6, .06), (1.7, .2)]
    for i, ((y0, z0), (y1, z1)) in enumerate(zip(ys, ys[1:])):
        w0, w1 = .95, .95 if i < 3 else .7
        p.poly("navy", [(.07, y1, z1), (w1, y1, z1 * 1.6), (w0, y0, z0 * 1.6), (.07, y0, z0)], both=True)
    p.poly("navy", [(.07, 1.3, .1), (.42, 1.7, .22), (.07, 1.7, .2)], both=True)
    p.poly("navy", [(.7, 1.7, .3), (.42, 1.7, .22), (.7, 1.35, .1)], both=True)
    for s in (1, -1):
        for a in range(0, 300, 60):  # a brushed ring, not closed
            q = [(.52 + k * math.cos(math.radians(a + d)), 4.9 + k * 1.1 * math.sin(math.radians(a + d)), .08 + s * .05) for k, d in ((.2, 0), (.36, 0), (.36, 62), (.2, 62))]
            p.poly("paper", q if s > 0 else q[::-1])


def ar_lamp(p):
    """A lantern on a bent pole."""
    p.rod("wood", [(0, -.5, 0), (.05, 2.5, 0), (.35, 3.0, 0), (.85, 3.05, 0)], .07, .04, n=5)
    p.box("dark", (0, -.3, 0), (.5, .5, .5), taper=.75, foot=False)
    gates.paper_lamp(p, .8, 3.02, 0, .26, .62)


def ar_stake(p):
    """A stake with straw rope round its neck, and a charm."""
    p.rod("oak", [(0, -.5, 0), (.12, 1.75, .05)], .17, .14, n=6, end="pale")
    for y in (1.05, 1.2):
        p.rod("rope", [(.08, y, .03), (.09, y + .13, .03)], .21, n=6)
    p.charm(.1, 1.02, .24, 1.4)


def ar_spears(p):
    """Broken spears, where they stopped."""
    for x, z, a, b, h, head in ((0, 0, 14, 8, 2.5, True), (.5, .25, -22, 15, 1.9, True), (-.45, .2, 30, -12, 1.25, False), (.15, -.45, -8, -24, 2.2, True)):
        with p.on(x, -.3, z, rx=b, rz=a):
            p.rod("cedar", [(0, 0, 0), (0, h, 0)], .045, n=4)
            if head:
                p.loft("iron", [(.1, h, 0), (0, h, -.03), (-.1, h, 0), (0, h, .03)], [(.02, h + .5, 0), (0, h + .5, -.01), (-.02, h + .5, 0), (0, h + .5, .01)])
                p.box("red", (0, h - .12, 0), (.13, .16, .13), foot=True)
    with p.on(.9, .03, .7, ry=35):
        p.rod("cedar", [(-.7, 0, 0), (.6, .06, 0)], .045, n=4)


def ar_drum(p):
    """A war drum on its stand, the skin to the ring."""
    with p.on(0, 1.55, 0, rx=90):
        p.lathe(["brass", "lacq", "lacq", "brass"], (0, -.75, 0), [(.95, 0), (1.0, .14), (1.14, .75), (1.0, 1.36), (.95, 1.5)], 12)
        for y, s in ((.76, 1), (-.76, -1)):
            ring = [(.93 * math.cos(math.tau * i / 12), y, -.93 * math.sin(math.tau * i / 12)) for i in range(12)]
            p.poly("hide", ring if s > 0 else ring[::-1])
        for i in range(3):  # three brush commas
            a = math.tau * i / 3
            at = lambda r, d, y=.775: (r * math.cos(a + d), y, -r * math.sin(a + d))
            p.lathe(["still"], at(.4, 0, .76), [(.2, 0), (0, .02)], 7)
            for k in range(3):
                w = [(.16, .1), (.1, .05), (.05, .0)][k]
                d = (k * .42 + .1, k * .42 + .54)
                r = (.5 + k * .06, .56 + k * .06)
                p.poly("still", [at(r[0] - w[0], d[0]), at(r[0] + w[0] * .5, d[0]), at(r[1] + w[1] * .5, d[1]), at(r[1] - w[1], d[1])])
    for s in (-1, 1):
        p.rod("wood", [(s * 1.25, -.4, .55), (s * .85, 1.1, 0)], .1, n=5)
        p.rod("wood", [(s * 1.25, -.4, -.55), (s * .85, 1.1, 0)], .1, n=5)
        p.box("wood", (s * 1.1, .15, 0), (.14, .16, 1.0), foot=True)


def ar_steps(p):
    """Three tiers to sit on, red cloth along the top one."""
    for i in range(3):
        p.box("wood" if i % 2 else "oak", (0, -.5, -i * .62), (4.2, .85 + i * .38, .62), taper=1, top="pale", foot=False)
    p.box("red", (.3, 1.11, -1.24), (2.6, .04, .66), foot=False)
    for x in (-1.3, .9):
        p.box("navy", (x, .73 - .38, .0), (.55, .1, .42))


def ar_perch(p):
    """A hawk's perch, tall as a gatepost: straw round the bar, leather hanging off it, feathers left behind."""
    p.rod("wood", [(0, -.5, 0), (0, 3.3, 0)], .1, .08, n=5)
    for s in (-1, 1):
        p.rod("wood", [(0, 2.5, 0), (s * .55, 3.25, 0)], .045, n=4)
    p.rod("straw", [(-1.0, 3.35, 0), (1.0, 3.35, 0)], .15, n=6)
    for x in (-.7, -.2, .45, .85):
        p.rod("rope", [(x, 3.35, 0), (x + .07, 3.35, 0)], .175, n=6)
    for x, h in ((-.55, .7), (.6, 1.1)):
        p.rod("bark", [(x, 3.2, .1), (x + .05, 3.2 - h, .16)], .025, n=3)
        gates.ball(p, "brass", (x + .05, 3.05 - h, .16), .07, 1, 5)
    for x, z, a in ((.5, .6, 20), (-.4, .4, 130), (.1, -.7, 250)):
        with p.on(x, .04, z, ry=a):
            p.poly("feather", [(0, 0, .05), (.3, .03, .12), (.75, .1, 0), (.3, .03, -.12)], both=True)
            p.poly("paper", [(.4, .055, .06), (.55, .08, .04), (.55, .08, -.04), (.4, .055, -.06)])


def ar_desk(p):
    """A collector's desk in the open: a ledger on a chain, a scale, one cushion, a screen against the wind."""
    p.box("cedar", (0, -.3, 0), (2.5, .85, .1), foot=False)
    p.box("wood", (0, .55, -.25), (2.7, .1, 1.1))
    for s in (-1, 1):
        p.box("cedar", (s * 1.15, -.3, -.3), (.12, .85, .9), foot=False)
        p.loft("paper", [(0, .65, .1), (s * .62, .65, .1), (s * .62, .65, -.6), (0, .65, -.6)][::s], [(0, .72, .1), (s * .6, .82, .1), (s * .6, .82, -.6), (0, .72, -.6)][::s])
        for i in range(4):
            p.box("still", (s * .3, .775 + .0 * i, -.08 - i * .13), (.38 - .07 * (i % 3), .012, .03), (0, 0, s * 9), foot=False)
    for i in range(6):
        p.box("iron", (.75 + i * .09, .66 - .1 * max(0, i - 4), .1 + i * .06), (.13, .05, .07), (0, 40 * (i % 2), 0), foot=False)
    p.rod("brass", [(-.95, .65, -.3), (-.95, 1.5, -.3)], .035, n=4)
    p.rod("brass", [(-1.35, 1.35, -.3), (-.55, 1.55, -.3)], .025, n=3)
    for x, y in ((-1.35, 1.0), (-.55, 1.2)):
        p.lathe(["brass"], (x, y, -.3), [(0, 0), (.19, .07)], 6)
        p.rod("brass", [(x, y + .05, -.3), (x, y + .35, -.3)], .012, n=3)
    p.box("red", (0, -.02, -1.25), (.85, .16, .75), taper=.9)
    x, z = -1.9, -1.9
    for i in range(4):
        a = math.radians(24 if i % 2 else -24)
        x1, z1 = x + .98 * math.cos(a), z + .98 * math.sin(a)
        p.poly("paper" if i % 2 else "ghost", [(x, 0, z), (x1, 0, z1), (x1, 1.9, z1), (x, 1.9, z)], both=True)
        p.rod("black", [(x1, -.3, z1), (x1, 1.95, z1)], .04, n=3)
        p.rod("black", [(x, 1.92, z), (x1, 1.92, z1)], .04, n=3)
        x, z = x1, z1


def ar_tub(p):
    """What he is made to dance on, and the hoop."""
    p.lathe(["red", "paper", "red", "brass"], (0, -.2, 0), [(.95, 0), (.9, .35), (.82, .65), (.74, 1.0), (0, 1.0)], 10)
    for k in range(3):
        p.box("brass", (.55 * math.cos(k * 2.1), .5, .55 * math.sin(k * 2.1)), (.2, .02, .2), foot=False)


def ar_hoop(p):
    """A hoop on a stand, bound in rag and ready to light."""
    n = 12
    ring = [(1.15 * math.cos(math.tau * i / n), 2.0 + 1.15 * math.sin(math.tau * i / n), 0) for i in range(n + 1)]
    p.rod("iron", ring, .07, n=4)
    for i in range(0, n, 2):
        p.rod("husk", [ring[i], ring[i + 1]], .13, n=5)
    for s in (-1, 1):
        p.rod("wood", [(s * 1.35, -.4, .3 * s), (s * 1.0, 1.5, 0)], .07, n=4)
        p.rod("wood", [(s * .8, -.4, -.5 * s), (s * 1.0, 1.5, 0)], .07, n=4)


def ar_sandal(p):
    """One straw sandal. The other one got away."""
    out = [(-.55, 1.8), (-.75, .9), (-.62, -.2), (-.7, -1.2), (-.45, -1.95), (.3, -2.0), (.66, -1.3), (.6, -.2), (.82, .8), (.7, 1.6), (.2, 2.1)]
    out = out[::-1]
    lo = [(x, -.1, z) for x, z in out]
    hi = [(x * .96, .34, z * .97) for x, z in out]
    p.loft("thatch", lo, hi, cap="straw")
    for z in (-1.5, -1.0, -.5, 0, .5, 1.0, 1.5):
        p.box("rope", (0, .33, z), (1.28, .05, .16), (0, 3, 0), foot=False)
    p.rod("red", [(.05, .3, 1.35), (.05, .75, 1.0), (-.4, .85, .1), (-.68, .3, -.7)], .1, n=5)
    p.rod("red", [(.05, .75, 1.0), (.48, .85, .1), (.66, .3, -.7)], .1, n=5)


def ar_crown(p):
    """One point of a crown too big for anybody, the rest of it in the ground."""
    prof = [(1.0, .55, 0, 0), (.95, .5, 1.1, .1), (.62, .42, 2.5, .0), (.4, .3, 3.5, -.3), (.08, .08, 4.9, -.9)]
    rings = [[(-w, y, z + d), (w, y, z + d), (w * .8, y, z - d), (-w * .8, y, z - d)] for w, d, y, z in prof]
    rings[0] = [(x * 1.1, -.8, z) for x, _, z in rings[0]]
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        p.loft(("brass", "iron", "iron", "brass")[i], a, b, caps=False)
    for s in (-1, 1):
        p.rod("brass", [(s * .84, 1.0, .58), (s * .5, 2.4, .46), (s * .3, 3.4, .03)], .07, n=4)
    p.lathe(["ember"], (0, 1.75, .44), [(.3, 0), (.2, .14), (0, .2)], 6, rot=(84, 0, 0))
    p.lathe(["brass"], (0, 1.75, .4), [(.42, 0), (.3, .12)], 6, rot=(84, 0, 0))


def ar_bells(p):
    """A crooked post with small bells on it, green from the water."""
    p.rod("bark", [(0, -.5, 0), (-.15, 1.3, .1), (.15, 2.6, 0), (.75, 3.2, 0)], .13, .06, n=5)
    p.rod("bark", [(-.05, 1.9, .05), (-.65, 2.5, .1)], .07, .04, n=4)
    for x, y, r in ((.7, 2.95, .2), (-.6, 2.25, .16)):
        p.rod("rope", [(x, y + .25, .03), (x, y - .1, .03)], .025, n=3)
        p.lathe(["moss", "slag"], (x, y - .1 - r * 2.1, .03), [(r * 1.1, 0), (r * .85, r * .8), (r * .6, r * 1.9), (0, r * 2.1)], 7)
    p.lathe(["moss"], (0, -.25, 0), [(.5, 0), (.3, .32), (0, .36)], 6)


def ar_candles(p):
    """Candles on a flat stone; out, until they are lit (`ar_flames`)."""
    p.lathe(["dark", "stone"], (0, -.3, 0), [(.62, 0), (.56, .42), (0, .43)], 7, wob=.12)
    for x, z, h in WICKS:
        p.rod("ghost", [(x, .1, z), (x, .13 + h, z)], .075, n=5)


WICKS = ((0, 0, .5), (.24, .12, .28), (-.22, .15, .36), (.08, -.28, .2), (-.28, -.15, .2))


def ar_flames(p):
    for x, z, h in WICKS:
        p.lathe(["ember"], (x, .13 + h, z), [(.0, 0), (.06, .07), (0, .24)], 5)


def ar_fire(p):
    """An iron basket on three legs, lit."""
    for a in (0, 120, 240):
        with p.on(0, 0, 0, ry=a):
            p.rod("iron", [(.65, -.3, 0), (.3, 1.3, 0), (.5, 1.75, 0)], .05, n=4)
    p.lathe(["iron", "iron"], (0, .95, 0), [(.2, 0), (.42, .3), (.55, .6)], 7)
    p.lathe(["ember"], (0, 1.3, 0), [(.45, 0), (.36, .4), (.1, .75), (0, 1.25)], 6, wob=.25)


def ar_knot(p):
    """Put up after: a knot of straw rope on a stand, a paper under it. Somebody won here."""
    for s in (-1, 1):
        p.rod("pale", [(s * .7, -.4, 0), (s * .55, 1.7, 0)], .07, n=5)
    p.box("pale", (0, 1.6, 0), (1.5, .12, .14))
    n = 9
    ring = [(.36 * math.cos(math.tau * i / n), 1.05 + .36 * math.sin(math.tau * i / n), .08) for i in range(n + 1)]
    p.rod("rope", ring, .11, n=5)
    for s in (-1, 1):
        p.rod("rope", [(0, .72, .12), (s * .3, .25, .14)], .09, .12, n=5)
    p.box("red", (0, .63, .1), (.24, .2, .24), foot=True)
    p.charm(-.03, .6, .26, 1.6)


def ar_rock(p):
    """Thrown from two fields off, with feeling."""
    p.rock((0, -.35, 0), 1.0, 1.5, 3, False)
    for a in (20, 100, 165, 230, 310):
        with p.on(0, 0, 0, ry=a):
            p.loft("husk", [(.75, -.3, .4), (1.5, -.3, .25), (1.5, -.3, -.25), (.75, -.3, -.4)], [(1.0, .22, .25), (1.3, .16, .15), (1.3, .16, -.15), (1.0, .22, -.25)])


PIECES = []  # none for region_parts.bin
DRAWN = [ar_flag, ar_lamp, ar_stake, ar_spears, ar_drum, ar_steps, ar_perch, ar_desk, ar_tub, ar_hoop, ar_sandal, ar_crown, ar_bells, ar_candles, ar_flames, ar_fire, ar_knot, ar_rock]

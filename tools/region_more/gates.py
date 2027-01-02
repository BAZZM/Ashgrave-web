"""The eight halls' entrances (docs/GATES.md): what stands over each door, the door's front to +z, the hero's place at 0, 0.
Every one keeps the small vermilion gate at z -1.5 (`gate`), with its charm and four sockets for the seals; game/land/gate_look.gd
puts the jade in them, hangs the lamp, turns the wheel and swings the stone. tools/gate_parts.py packs these in a file of their own."""
import math

from region_parts import HUE

HUE.update(still="0B0E19", glass="86C9BC", slag="35727E", cedar="7C4C36", bark="4B3B3A", brick="8C5646", lacq="8A2C29", hide="D6C79F", ghost="C9C3B4")
Z = -1.5


def gate(p, dark="black"):
    """The small red gate every hall has, and its threshold."""
    for s in (-1, 1):
        p.box("deep", (s * 1.55, -.7, Z), (.5, 1.0, .5), taper=.85, foot=False)
        p.rod("red", [(s * 1.58, .2, Z), (s * 1.48, 3.35, Z)], .15, .13, n=6)
        p.box(dark, (s * 1.42, 3.5, Z), (1.5, .22, .42), (0, 0, s * 7), foot=True)
        p.charm(s * .95, 2.84, Z + .1)
    p.box("red", (0, 2.86, Z), (3.3, .17, .18))
    p.box(dark, (0, 3.42, Z), (1.7, .22, .42))
    p.box("paper", (0, 2.62, Z + .13), (.46, .8, .03))
    for i in range(4):  # the seals' sockets
        p.box("still", (-.66 + i * .44, 3.44, Z + .22), (.2, .2, .03), (0, 0, 0), foot=False)
    for x, z, w, d, a in ((-.62, -.45, 1.15, 1.1, 4), (.6, -.5, 1.1, 1.05, -3), (0, .62, 1.5, .95, 2)):
        p.box("stone" if x else "dark", (x, -.5, z), (w, .58, d), (0, a, 0), taper=.95, foot=False)


def hole(p, w, h, z, arch=True):
    """The dark way in, steps going down into it."""
    pts = [(-w / 2, 0, z), (w / 2, 0, z)]
    pts += [(w / 2 * math.cos(a), h - w / 2 + w / 2 * math.sin(a), z) for a in (math.pi * k / 6 for k in range(7))] if arch else [(w / 2, h, z), (-w / 2, h, z)]
    p.poly("still", pts)
    for i, c in enumerate(("dark", "deep")):
        p.box(c, (0, -.4, z + .5 - i * .28), (w * (.96 - i * .1), .52 + .02 * i - i * .06, .3), foot=False)


def roof(p, y, w, d, h, ridge, col="slate", edge="navy", x=0, z=0, lift=.35):
    """A swept roof in few faces: turned-up corners, a black line of ridge."""
    def at(side, t, u):
        hx, hz = (1 - t) * w / 2 + t * ridge / 2, (1 - t) * d / 2
        up = h * (.4 * t + .6 * t * t) + lift * abs(u) ** 3 * (1 - t) ** 2
        q = (u * hx, up, hz) if side % 2 == 0 else (hx, up, -u * hz)
        return (x + q[0], y + q[1], z + q[2]) if side < 2 else (x - q[0], y + q[1], z - q[2])
    cut = (-1, -.6, 0, .6, 1)
    for s in range(4):
        for k, (a, b) in enumerate(zip(cut, cut[1:])):
            p.poly(col if (k + s) % 2 else edge, [at(s, 0, a), at(s, 0, b), at(s, .5, b), at(s, .5, a)])
            p.poly(col if (k + s) % 2 else edge, [at(s, .5, a), at(s, .5, b), at(s, 1, b), at(s, 1, a)])
            lo = [(q[0], q[1] - .2, q[2]) for q in (at(s, 0, a), at(s, 0, b))]
            p.poly("black", [lo[0], lo[1], at(s, 0, b), at(s, 0, a)])
            p.poly("soot", [lo[0], (x, y - .1, z), lo[1]])
    p.box("black", (x, y + h - .08, z), (ridge + .5, .26, .28))


def paper_lamp(p, x, y, z, r=.3, h=.8, glow="ember", n=6):
    """Hung from (x, y, z)."""
    p.rod("soot", [(x, y, z), (x, y - .22, z)], .025, n=3)
    p.box("soot", (x, y - .3, z), (r * 1.1, .1, r * 1.1), foot=False)
    p.lathe([glow], (x, y - .3 - h, z), [(r * .6, 0), (r, h * .3), (r, h * .7), (r * .6, h)], n)
    p.box("soot", (x, y - .36 - h, z), (r * 1.1, .1, r * 1.1))


def pad(p, x, y, z, r, h=.7, col=("shade", "leaf"), seed=0.0):
    p.lathe([col[0], col[1], col[1]], (x, y, z), [(r * .45, 0), (r, h * .35), (r * .72, h * .8), (0, h)], 8, sz=.8, wob=.12, seed=seed)


def ball(p, col, at, r, k=1.0, n=7):
    p.lathe([col], at, [(0, 0), (r * .75, r * .35 * k), (r, r * k), (r * .7, r * 1.65 * k), (0, r * 2 * k)], n)


def gate_still(p):
    """Still Water: a sluice with its paddle wound up off a black doorway, a pool that keeps the moon, a stone heron over it."""
    gate(p)
    hole(p, 2.7, 3.0, -2.35, False)
    for s in (-1, 1):
        for i, (w, h, y) in enumerate(((1.7, 1.5, -.9), (1.5, 1.5, .6), (1.32, 1.4, 2.1))):
            p.box("dark" if (i + (s > 0)) % 2 else "stone", (s * 2.25, y, -2.9), (w, h, 1.9 - i * .15), taper=.95, foot=False)
        p.box("moss", (s * 2.25, 3.48, -2.9), (1.45, .2, 1.75))
        p.box("wood", (s * 1.5, 0, -2.5), (.26, 6.6, .3), foot=False)
        p.rod("soot", [(s * .8, 4.4, -2.5), (s * .8, 7.2, -2.5)], .07, n=4)
    for i in range(5):  # the paddle, hung over the door
        p.box("oak" if i % 2 else "wood", (-1.08 + i * .54, 3.05 - .06 * (i % 3), -2.5), (.5, 1.75, .14))
    for y in (3.35, 4.3):
        p.box("soot", (0, y, -2.4), (2.7, .14, .1))
    p.box("wood", (0, 6.1, -2.5), (4.3, .34, .5))
    p.box("wood", (0, 5.2, -2.5), (3.4, .2, .3))
    for s in (-1, 1):
        p.lathe(["brass"], (s * .8, 6.46, -2.5), [(.2, 0), (.62, .05), (.62, .14), (.2, .19)], 8)
    with p.on(2.3, 3.66, -2.9, ry=-35, s=1.35):  # the heron, one foot up
        p.rod("slate", [(0, 0, 0), (.02, .62, 0), (-.02, 1.1, 0)], .045, n=4)
        p.rod("slate", [(.05, 1.1, .05), (.2, .75, .28), (.08, .5, .2)], .035, n=4)
        p.lathe(["stone", "ghost"], (-.42, 1.0, 0), [(.0, 0), (.24, .25), (.3, .6), (.16, .95), (0, 1.05)], 6, rot=(0, 0, -62), sz=.8)
        p.rod("ghost", [(.34, 1.42, 0), (.58, 1.75, 0), (.42, 2.1, 0), (.55, 2.4, 0)], .1, .07, n=5)
        p.rod("black", [(.52, 2.42, 0), (1.15, 2.34, 0)], .06, .015, n=4)
        p.rod("black", [(.5, 2.5, 0), (.1, 2.62, 0)], .05, .01, n=3)
    with p.on(4.5, 0, -.2):  # the pool, and the moon in it
        p.lathe(["still"], (0, .2, 0), [(2.1, 0), (0, .001)], 12, sz=.86)
        for i in range(11):
            a = math.tau * i / 11
            p.box("stone" if i % 3 else "moss", (math.cos(a) * 2.15, -.7, math.sin(a) * 1.85), (1.12, 1.02 + .05 * (i % 3), .5), (0, 90 - math.degrees(a), 0), taper=.9, foot=False)
        p.lathe(["paper"], (-.35, .215, .25), [(.52, 0), (0, .001)], 10, sz=.86)
        for x, z, w in ((-.35, .25, .9), (.55, -.6, .6), (-.3, .62, .7)):
            p.box("slate", (x, .214, z), (w, .006, .045), foot=False)
    for s in (-1, 1):  # what carries the wheel
        p.rod("wood", [(-4.9 + s * 1.1, -.5, -2.6), (-4.85, 2.75, -2.75)], .14, n=5)
    p.box("wood", (-3.9, 2.45, -2.9), (2.6, .26, .3), foot=True)


def gate_wheel(p):
    """Its wheel, about z, the middle at 0."""
    n, r = 10, 2.5
    for z in (-.38, .38):
        for k in (r, r * .62):
            ring = [(math.cos(math.tau * i / n) * k, math.sin(math.tau * i / n) * k, z) for i in range(n + 1)]
            p.rod("wood" if k == r else "oak", ring, .1, n=4)
    for i in range(n):
        a = math.tau * i / n
        with p.on(0, 0, 0, rz=math.degrees(a)):
            p.box("oak" if i % 2 else "wood", (r * .86, -.05, 0), (.78, .1, .86))
            if i % 2:
                p.box("wood", (r * .45, -.06, 0), (r * .9, .12, .16), foot=True)
    p.lathe(["soot"], (0, 0, -.55), [(0, 0), (.26, 0), (.26, 1.1), (0, 1.1)], 7, rot=(90, 0, 0))


def gate_vault(p):
    """The Lantern Vault: a strongroom's round door, and a cedar rack of lanterns leaning over it that somebody means to straighten."""
    gate(p)
    p.box("dark", (0, -.9, -3.5), (5.0, 3.6, 2.6), taper=.9, top="moss", foot=False)
    for s in (-1, 1):
        for i in range(3):
            p.box("stone" if (i + (s > 0)) % 2 else "deep", (s * 2.1, -.7 + i * 1.05, -2.3), (1.0 - i * .05, 1.0, .5), (0, s * 3, 0), taper=.95, foot=False)
    p.lathe(["brass", "deep", "brass"], (0, 1.45, -2.45), [(1.62, 0), (1.62, .24), (1.36, .3), (1.3, .2)], 12, rot=(90, 0, 0))
    p.poly("still", [(1.34 * math.cos(math.tau * i / 12), 1.45 + 1.34 * math.sin(math.tau * i / 12), -2.2) for i in range(12)])
    with p.on(-2.0, 1.45, -1.55, ry=62):  # its door, left open
        p.lathe(["deep", "brass", "deep"], (-1.2, 0, 0), [(0, 0), (1.3, 0), (1.3, .2), (1.05, .28), (0, .28)], 12, rot=(90, 0, 0))
        for a in (20, 80, 140):
            with p.on(-1.2, 0, .36, rz=a):
                p.box("brass", (0, -.05, 0), (1.5, .1, .1))
    with p.on(0, 0, -3.0, rz=-7):
        for s in (-1, 1):
            p.rod("cedar", [(s * 2.55, -.6, 0), (s * 1.95, 9.3, 0)], .2, .15, n=6)
            p.rod("cedar", [(s * 2.5, .6, -.1), (s * 2.2, 3.4, -1.3)], .12, n=4)
        for y, w in ((4.4, 5.6), (6.3, 5.2), (8.15, 4.8)):
            p.box("cedar", (0, y, 0), (w, .24, .3))
        roof(p, 9.15, 5.4, 2.1, 1.1, 3.2, lift=.5)
        many = [(8.1, (-1.35, -.1, 1.1), (.44, .36, .5)), (6.25, (-1.95, -.75, .45, 1.6), (.36, .52, .36, .46)), (4.35, (-2.2, -1.35, 1.3, 2.25), (.5, .32, .36, .46))]
        for row, (y, xs, rs) in enumerate(many):
            for i, (x, r) in enumerate(zip(xs, rs)):
                glow = "red" if (row * 2 + i) % 5 == 1 else "paper" if (row + i) % 5 == 4 else "ember"
                paper_lamp(p, x, y, .05 + .1 * (i % 2), r, r * 2.1, glow)


def gate_root(p):
    """The Old Pine: a tree that has sat down on a shrine and has most of it in its mouth."""
    gate(p)
    with p.on(.1, -.25, -2.9, rz=-8, rx=4):
        p.box("dark", (0, 0, 0), (3.1, .5, 2.2), taper=.96, top="stone")
        p.house(2.5, 2.1, 1.5, y=.5, step=1.25)
        p.poly("still", [(-.7, .5, .84), (.7, .5, .84), (.7, 2.2, .84), (-.7, 2.2, .84)])
        for s in (-1, 1):
            p.shoji(s * .98, 1.2, .78, .36, .8, bars=2)
        roof(p, 2.7, 4.1, 3.2, 1.3, 1.5, "moss", "navy", lift=.45)
    trunk = [(.6, -.8, -5.6), (.9, 1.8, -5.5), (.1, 4.3, -4.9), (-1.0, 6.2, -4.7), (-.5, 8.0, -4.4)]
    p.rod("bark", trunk[:3], 2.3, 1.45, n=8)
    p.rod("bark", trunk[2:], 1.45, .5, n=7)
    for pts, a, b in ([[(.1, 4.6, -4.6), (-2.0, 4.7, -3.0), (-3.3, 2.6, -1.7), (-3.7, -.5, -.5)], .8, .34], [[(.5, 4.1, -4.4), (2.3, 4.4, -3.0), (3.2, 2.4, -2.2), (4.3, -.5, -1.5)], .75, .3],
                      [[(-.9, 3.0, -5), (-3.4, 2.4, -4.6), (-5.0, -.6, -3.8)], .8, .3], [[(1.6, 2.6, -5), (3.9, 1.8, -4.7), (5.6, -.6, -4.4)], .8, .3],
                      [[(-.1, 4.8, -4.0), (-.5, 4.85, -2.6), (-1.9, 3.9, -1.9), (-2.35, 1.6, -2.0), (-2.2, -.5, -1.3)], .42, .18], [[(.3, 4.6, -4.0), (.9, 4.55, -2.5), (2.1, 3.3, -1.9), (2.5, -.4, -.6)], .36, .15]):
        p.rod("bark", pts, a, b, n=5)
    p.rod("bark", [(-.8, 5.8, -4.7), (-2.6, 6.6, -4.3), (-4.2, 6.5, -3.9)], .5, .16, n=5)
    p.rod("bark", [(-.3, 5.0, -4.8), (1.9, 6.4, -4.7), (3.6, 6.5, -4.4)], .5, .16, n=5)
    for i, (x, y, z, r) in enumerate(((-4.2, 6.5, -3.9, 1.9), (3.5, 6.4, -4.4, 2.0), (-.5, 7.9, -4.4, 2.4), (-2.3, 7.3, -5.4, 1.5), (1.6, 7.35, -4.0, 1.4))):
        pad(p, x, y, z, r, 1.0, seed=i * 1.7)
    p.belt(3.4, 1.9, 5, n=9, thick=.14, x=.5, z=-5.2)


def gate_drum(p):
    """The Hollow Drum: a war drum bigger than a house on its side in the rock, its skin burst, and two sticks somebody will want back."""
    with p.on(0, 2.35, -1.85, rx=90):  # its own up is now the way out
        p.lathe(["brass", "lacq", "lacq", "lacq", "lacq", "brass"], (0, -3.8, 0), [(2.75, 0), (2.8, .3), (3.15, 1.2), (3.3, 2.0), (3.15, 2.8), (2.8, 3.5), (2.78, 3.8)], 14)
        p.poly("still", [(2.5 * math.cos(math.tau * i / 14), -.5, -2.5 * math.sin(math.tau * i / 14)) for i in range(14)])
        for i in range(14):  # what is left of the skin, curling out
            a, b = math.tau * i / 14, math.tau * (i + 1) / 14
            k = (.66, .84, .58, .8, .7, .9, .74)[i % 7]
            c = (a + b) / 2 + .1 * math.sin(i * 3)
            edge = [(2.78 * math.cos(t), 0, -2.78 * math.sin(t)) for t in (a, b)]
            p.poly("hide" if i % 3 else "ghost", [edge[0], edge[1], (2.78 * k * math.cos(c), .28 + .1 * (i % 3), -2.78 * k * math.sin(c))], both=True)
            with p.on(2.82 * math.cos(c), -.28, -2.82 * math.sin(c), ry=math.degrees(c)):
                p.lathe(["brass"], (0, 0, 0), [(.15, -.13), (.17, .06), (0, .1)], 4, rot=(0, 0, -90))
    gate(p)
    for i, c in enumerate(("dark", "deep")):
        p.box(c, (0, -.4, -2.0 - i * .35), (2.6 - i * .2, .55 + i * .12, .4), foot=False)
    for at, r, h, s in (((-3.7, 0, -3.0), 1.7, 2.3, 1), ((3.8, 0, -3.3), 1.9, 1.9, 4), ((-2.6, 0, -5.6), 2.4, 4.3, 2), ((2.4, 0, -6.0), 2.6, 3.6, 6), ((4.6, 0, -1.2), .8, .8, 3)):
        p.rock(at, r, h, s, moss=s != 3)
    for s in (-1, 1):
        a, b = (s * 4.7, -.5, -5.4 - s * .25), (-s * 2.6, 8.2, -4.9 - s * .25)
        p.rod("pale" if s > 0 else "oak", [a, b], .3, .24, n=6)
        ball(p, "red", (b[0] - s * .12, b[1] - .15, b[2]), .5)
        t = [a[i] + (b[i] - a[i]) * .58 for i in range(3)]
        u = [a[i] + (b[i] - a[i]) * .66 for i in range(3)]
        p.rod("rope", [t, u], .34, n=6)


def gate_paper(p):
    """The Paper Keep: a castle folded out of one sheet, screens at its sides, a seal to say so, a crane on top."""
    gate(p)
    def pleat(y, w, h, z, n, back, lean=0.0):
        xs = [-w / 2 + w * i / n for i in range(n + 1)]
        front = [(x, z + (.34 if i % 2 else 0)) for i, x in enumerate(xs)]
        for i, (a, b) in enumerate(zip(front, front[1:])):
            p.poly("paper" if i % 2 else "ghost", [(a[0], y, a[1]), (b[0], y, b[1]), (b[0] * (1 - lean), y + h, b[1] - .2), (a[0] * (1 - lean), y + h, a[1] - .2)])
        for s in (-1, 1):
            q = [(s * w / 2, y, z), (s * w / 2, y, back), (s * w / 2 * (1 - lean), y + h, back), (s * w / 2 * (1 - lean), y + h, z - .2)]
            p.poly("ghost", q if s > 0 else q[::-1])
        p.poly("ghost", [(w / 2, y, back), (-w / 2, y, back), (-w / 2 * (1 - lean), y + h, back), (w / 2 * (1 - lean), y + h, back)])
    def fold(y, w, d, h, z):
        """A roof of two long folds and a sharp front peak."""
        l, r, f, b, top = -w / 2, w / 2, z + d / 2, z - d / 2, y + h
        p.poly("slate", [(l, y, f), (-.1 * w, y, f), (-.24 * w, top, z)])
        p.poly("navy", [(.1 * w, y, f), (r, y, f), (.24 * w, top, z)])
        p.poly("paper", [(-.3 * w, y - .05, f + .15), (0, y - .05, f + .5), (0, y + h * .86, f - .25)])
        p.poly("ghost", [(0, y - .05, f + .5), (.3 * w, y - .05, f + .15), (0, y + h * .86, f - .25)])
        p.poly("slate", [(-.24 * w, top, z), (0, y, f - .1), (.24 * w, top, z)])
        p.poly("navy", [(r, y, b), (l, y, b), (-.24 * w, top, z), (.24 * w, top, z)])
        for s in (-1, 1):
            e = (s * (w / 2 + .5), y + .5, z)
            for q in ([(s * w / 2, y, f), e, (s * .24 * w, top, z)], [e, (s * w / 2, y, b), (s * .24 * w, top, z)]):
                p.poly("slate", q if s > 0 else q[::-1])
        p.poly("soot", [(l, y, b), (r, y, b), (r, y, f), (l, y, f)])
    p.box("dark", (0, -.9, -4.1), (6.9, 1.4, 4.0), taper=.95, top="stone", foot=False)
    pleat(.5, 6.0, 2.6, -2.55, 10, -5.9, .05)
    hole(p, 2.0, 2.7, -2.1, False)
    fold(3.1, 7.4, 4.6, 1.6, -4.1)
    pleat(4.0, 4.2, 1.9, -3.2, 8, -5.3, .05)
    fold(5.8, 5.4, 3.6, 1.5, -4.2)
    pleat(6.7, 2.5, 1.4, -3.6, 4, -5.0, .05)
    fold(8.0, 3.6, 2.8, 1.5, -4.2)
    p.lathe(["red"], (0, 4.95, -2.95), [(.62, 0), (.62, .05), (0, .06)], 10, rot=(90, 0, 0))
    for a, w in ((25, .7), (-40, .5), (80, .44)):
        with p.on(0, 4.95, -2.87, rz=a):
            p.box("paper", (0, -.05, 0), (w, .1, .02), foot=False)
    with p.on(0, 9.75, -4.2, ry=-28, s=1.15):  # the crane
        w = [(0, 0, 0), (.28, .3, 0), (-.28, .3, 0)]
        for s in (-1, 1):
            p.poly("paper", [(.3, .2, 0), (-.3, .2, 0), (.05, 1.0, s * 1.3)], both=True)
            p.poly("ghost", [(0, -.1, 0), (.35, .25, s * .12), (-.35, .25, s * .12)], both=True)
        p.poly("paper", [(.2, .1, 0), (.3, .32, 0), (1.15, .95, 0)], both=True)
        p.poly("paper", [(-.2, .1, 0), (-.3, .32, 0), (-1.1, .85, 0)], both=True)
        p.poly("red", [(1.15, .95, 0), (1.0, .76, 0), (1.45, .7, 0)], both=True)
    for s in (-1, 1):  # folding screens
        x, z = s * 3.1, -2.1
        for i in range(4):
            a = math.radians(38 if i % 2 else -18)
            x1, z1 = x + s * 1.02 * math.cos(a), z + 1.02 * math.sin(a)
            q = [(x, -.25, z), (x1, -.25, z1), (x1, 2.3, z1), (x, 2.3, z)]
            p.poly("paper" if i % 2 else "ghost", q if s > 0 else q[::-1], both=True)
            p.rod("black", [(x1, -.4, z1), (x1, 2.36, z1)], .05, n=3)
            p.rod("black", [(x, 2.33, z), (x1, 2.33, z1)], .05, n=3)
            if i in (1, 2):
                m = lambda t, y: (x + (x1 - x) * t, y, z + (z1 - z) * t + .03)
                p.poly("navy", [m(.15, .6), m(.85, .5), m(.7, 1.2), m(.45, 1.55), m(.3, 1.1)])
            x, z = x1, z1


def gate_twelve(p):
    """The Twelve Below: a ring stair down among the stones, and the frame that the thirteenth of them hangs from."""
    gate(p)
    with p.on(0, 0, -3.3):
        n = 12
        for i in range(n):  # the kerb, twelve to it, and a stair of wedges going round and down
            a, b = math.tau * i / n, math.tau * (i + 1) / n
            m = (a + b) / 2
            if i not in (8, 9):
                p.box("stone" if i % 2 else "dark", (math.cos(m) * 2.05, -.9, -math.sin(m) * 2.05), (.55, 1.5 + .06 * (i % 3), 1.04), (0, math.degrees(m), 0), taper=.92, foot=False)
            k = (i - 9) % n
            y = .5 - k * .038
            w = lambda t, r: (math.cos(t) * r, y, -math.sin(t) * r)
            p.poly(("stone", "stone", "dark", "dark", "dark", "deep", "deep", "deep", "black", "black", "soot", "soot")[k], [w(a, .55), w(a, 1.85), w(b, 1.85), w(b, .55)])
            d = [(q[0], y - .09, q[2]) for q in (w(b, .55), w(b, 1.85))]
            p.poly("still", [d[0], d[1], w(b, 1.85), w(b, .55)], both=True)
        p.lathe(["still"], (0, .06, 0), [(.62, 0), (0, .001)], 10)
        top = (0, 8.5, 0)
        for x, z in ((-2.9, 1.3), (2.45, 1.25), (.1, -3.1)):
            p.rod("oak", [(x, -.7, z), (-x * .1, 9.0, -z * .1)], .2, .13, n=6)
            p.rod("rope", [(x * .965, .1, z * .965), (x * .92, .6, z * .92)], .27, n=6)
        p.lathe(["rope"], (0, 8.05, 0), [(.42, 0), (.5, .25), (.34, .5)], 7)


def gate_thirteenth(p):
    """The stone itself, hung from 0, its foot 5 m under."""
    for s in (-1, 1):
        p.rod("rope", [(s * .1, 0, 0), (s * .55, -1.5, 0), (s * .6, -2.0, 0)], .07, n=4)
    p.lathe(["dark", "stone", "stone", "ghost"], (0, -5.1, 0), [(.3, 0), (.72, .7), (.85, 2.0, .05), (.62, 3.2, .12), (.3, 3.55, .15), (0, 3.6, .15)], 7, sz=.66, wob=.08, seed=2, flat=True)
    for y, r in ((-2.25, .83), (-3.6, .98)):
        ring = [(math.cos(math.tau * i / 8) * r, y + .08 * math.sin(i * 2), math.sin(math.tau * i / 8) * r * .68) for i in range(9)]
        p.rod("rope", ring, .09, n=4)
    for x in (-.45, 0, .45):
        p.charm(x + .04, -3.68, .68, 1.5)
    p.lathe(["still"], (.05, -2.95, .5), [(.24, 0), (0, .03)], 8, rot=(90, 0, 0))


def gate_kiln(p):
    """The Glass Kiln: a climbing kiln, four backs to the hill, lit, with what it spat out standing round it."""
    gate(p)
    with p.on(1.4, -.1, -3.4, ry=36):
        spots = [(0, 0, 1.75), (0, 1.2, 1.75), (0, 2.4, 1.7), (0, 3.6, 1.6)]
        for i, (x, y, r) in enumerate(spots):
            z = -1.0 - i * 2.35
            p.box("dark" if i % 2 else "deep", (0, -1.0, z), (3.9 - i * .15, 1.0 + y + .25, 2.5), taper=.97, top="stone", foot=False)
            p.lathe(["brick", "brick", "soot" if i == 0 else "husk"], (0, y + .2, z), [(r, 0), (r * .98, r * .5), (r * .72, r * 1.05), (0, r * 1.3)], 10, sz=.78)
            for s in (-1, 1):  # a stoke hole each side
                with p.on(s * r * .93, y + .3, z, ry=s * 90):
                    p.box("soot", (0, 0, 0), (.78, .92, .3), taper=.8)
                    p.poly("ember", [(-.26, .1, .17), (.26, .1, .17), (.22, .7, .14), (-.22, .7, .14)])
            p.box("ember", (.3, y + .2 + r * 1.18, z + .2), (.34, .16, .3), foot=False)
        p.box("brick", (0, -.8, -10.2), (1.9, 6.7, 1.7), taper=.8, foot=False)
        p.box("husk", (0, 5.9, -10.2), (1.7, .3, 1.5))
        p.box("brick", (0, 6.2, -10.2), (1.4, 3.0, 1.25), taper=.85, foot=False)
        p.box("soot", (0, 9.2, -10.2), (1.45, .3, 1.35), top="ember")
    p.box("brick", (0, -.6, -2.5), (3.2, 3.5, 1.2), taper=.86, top="husk", foot=False)
    with p.on(0, 0, 0):
        hole(p, 1.9, 2.5, -1.84)
        for i in range(7):
            a = math.pi * i / 6
            with p.on(1.08 * math.cos(a), 1.55 + 1.08 * math.sin(a), -1.85, rz=math.degrees(a)):
                p.box("soot" if i % 2 else "husk", (0, -.27, 0), (.3, .54, .2), foot=True)
    for i, (x, z, h, t, c) in enumerate(((2.9, -1.5, 2.9, 14, "glass"), (3.5, -2.1, 1.9, 28, "slag"), (2.6, -.7, 1.0, 20, "glass"), (4.3, -1.4, 1.1, 36, "glass"), (-3.3, -1.2, 1.5, -24, "slag"), (-2.75, -1.6, 2.2, -10, "glass"),
                                         (4.0, -4.6, 2.4, 16, "slag"), (4.9, -3.9, 1.3, 30, "glass"))):
        with p.on(x, -.35, z, rz=-t, ry=i * 50):
            r = .2 + h * .1
            a = [(r * math.cos(k * math.tau / 5), 0, -r * math.sin(k * math.tau / 5)) for k in range(5)]
            b = [(q[0] * .8, h * .72, q[2] * .8) for q in a]
            p.loft(c, a, b, caps=False)
            for k in range(5):
                p.tri("paper" if k == 1 else c, b[k], b[(k + 1) % 5], (r * .2, h, 0))


def gate_noodle(p):
    """The Midnight Noodle House: a stall on wheels with its lamps lit, a bowl on its roof you could wash a dog in, and a trapdoor that is nobody's business."""
    for s in (-1, 1):  # the stall's front posts are the gate
        p.rod("red", [(s * 1.72, -.3, Z), (s * 1.66, 3.45, Z)], .12, n=6)
        p.box("wood", (s * 1.66, -.2, -2.6), (.16, 3.5, .16), foot=False)
        p.lathe(["soot", "wood", "wood", "soot"], (s * 1.86, .55, -2.1), [(0, -.07), (.62, -.07), (.62, .07), (0, .07)], 10, rot=(0, 0, 90))
        for a in (0, 60, 120):
            with p.on(s * 1.96, .55, -2.1, rx=a):
                p.box("pale", (0, -.55, 0), (.04, 1.1, .1), foot=False)
    p.box("wood", (0, .45, -2.0), (3.3, .75, .9), top="oak")
    p.box("oak", (0, 1.2, -1.75), (3.5, .1, .75))
    for i in range(6):
        p.box("cedar", (-1.4 + i * .56, .5, -1.53), (.5, .66, .05), foot=False)
    p.box("cedar", (0, 1.2, -2.66), (3.3, 2.1, .1))
    p.poly("ember", [(-1.55, 1.35, -2.58), (1.55, 1.35, -2.58), (1.55, 3.1, -2.58), (-1.55, 3.1, -2.58)])
    for y in (1.9, 2.5):
        p.box("wood", (0, y, -2.5), (3.2, .07, .3))
        for i in range(6):
            p.lathe(["paper", "navy"], (-1.35 + i * .54 + .1 * (y > 2), y + .07, -2.48), [(.07, 0), (.16, .12), (.17, .2)], 6)
    for x, r, c in ((-1.05, .36, "deep"), (.2, .28, "soot")):
        p.lathe([c, c, "brass"], (x, 1.28, -2.1), [(r * .8, 0), (r, .2), (r, .5), (r * .8, .56)], 8)
    for i, c in enumerate(("paper", "red", "paper")):
        p.lathe([c], (.75 + i * .36, 1.3, -1.62), [(.07, 0), (.17, .13), (0, .1)], 6)
    for i in range(5):  # the curtain
        x = -1.5 + i * .61
        b = .14 * math.sin(i * 1.9)
        p.poly("navy", [(x, 2.1, Z + .18 + b), (x + .56, 2.1, Z + .18 + b * .5), (x + .56, 2.95, Z), (x, 2.95, Z)], both=True)
        if i in (1, 3):
            p.lathe(["paper"], (x + .28, 2.5, Z + .16), [(.19, 0), (.11, .01)], 8, rot=(80, 0, 0))
    p.box("red", (0, 2.95, Z), (3.7, .15, .18))
    p.box("black", (0, 3.4, Z), (4.3, .2, .4))
    for i in range(4):
        p.box("still", (-.66 + i * .44, 3.44, Z + .2), (.2, .2, .03), foot=False)
    for i in range(8):  # a striped awning
        x = -2.1 + i * .525
        q = [(x, 3.3, -.75), (x + .525, 3.3, -.75), (x + .525, 4.15, -2.0), (x, 4.15, -2.0)]
        p.poly("red" if i % 2 else "paper", q, both=True)
        p.poly("red" if i % 2 else "paper", [(x, 3.3, -.75), (x + .26, 3.05, -.74), (x + .525, 3.3, -.75)], both=True)
        p.poly("navy" if i % 2 else "slate", [(x, 4.15, -2.0), (x + .525, 4.15, -2.0), (x + .525, 3.5, -3.1), (x, 3.5, -3.1)], both=True)
    for x in (-2.0, 2.0):
        paper_lamp(p, x, 3.3, -.95, .27, .7, "red", 7)
    with p.on(0, 4.1, -2.0):  # the bowl, the noodles, the chopsticks
        p.lathe(["black", "red", "paper", "lacq"], (0, 0, 0), [(.45, 0), (.5, .2), (1.25, .95), (1.4, 1.25), (1.2, 1.1)], 12)
        p.lathe(["pale", "straw"], (0, 1.08, 0), [(1.24, 0), (.7, .14), (0, .2)], 10)
        ball(p, "paper", (-.55, 1.1, .45), .26, .7)
        p.box("leaf", (.75, 1.1, .4), (.5, .5, .05), (0, 20, -12))
        for i in range(4):
            x = .05 + .13 * i
            p.rod("straw", [(x, 1.15, .1), (x + .05 * math.sin(i * 2), 1.9, .12), (x + .1, 2.55, .05)], .045, n=3)
        for z in (-.08, .22):
            p.rod("cedar", [(-.2, 2.5, z), (2.5, 3.15, z * 2.2)], .06, .085, n=4)
    p.box("wood", (0, -.3, .15), (1.8, .42, 1.7), foot=False)  # the trapdoor, not quite shut
    for i in range(4):
        p.box("oak" if i % 2 else "wood", (-.63 + i * .42, .14, .15), (.37, .06, 1.5), foot=False)
    p.poly("ember", [(-.84, .132, .95), (.84, .132, .95), (.84, .132, -.65), (-.84, .132, -.65)])
    p.box("soot", (.55, .2, .15), (.1, .05, .34))
    for x in (-1.5, 1.45):  # two stools
        p.lathe(["wood", "red"], (x, -.1, -.45), [(.2, 0), (.16, .5), (.25, .55), (0, .62)], 7)


def gate_lamp(p):
    """A hall's lamp, hung from 0; lit once the hall is known."""
    paper_lamp(p, 0, 0, 0, .27, .6, "ember", 8)
    p.rod("red", [(0, -.95, 0), (0, -1.25, 0)], .035, .05, n=4)


PIECES = []  # none for region_parts.bin
DRAWN = [gate_still, gate_wheel, gate_vault, gate_root, gate_drum, gate_paper, gate_twelve, gate_thirteenth, gate_kiln, gate_noodle, gate_lamp]

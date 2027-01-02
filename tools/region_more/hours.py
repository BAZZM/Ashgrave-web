"""What the people who keep the hours use (game/land/play_hours.gd, docs/HOURS.md): two market stalls and the same stall covered for
the night, a lane lamp, a bench, a broom, a pair of clappers, and a cat, up and asleep."""
import math

from region_parts import HUE, turn  # noqa: F401

HUE.update(tripe="D9CDB8", plum="7C4A78", cloth="5D6E7A", tabby="C98A4A", tabbyd="8E5A34", pinkish="C97C6A")


def _frame(p, a, b):
    """Counter, two posts a side and a striped awning that falls to the front."""
    p.box("wood", (0, 0, 0), (2.9, .82, 1.0), taper=.98)
    for i in range(6):
        p.box("oak" if i % 2 else "wood", (-1.2 + i * .48, .06, .505), (.4, .7, .03), foot=False)
    p.box("oak", (0, .82, 0), (3.1, .09, 1.2), top="pale")
    for x in (-1.45, 1.45):
        p.rod("soot", [(x, 0, -.5), (x, 3.05, -.5)], .055, n=5)
        p.rod("soot", [(x, 0, .5), (x, 2.6, .5)], .055, n=5)
        p.rod("soot", [(x, 2.55, .5), (x, 2.25, -.5)], .03, n=4)
    n = 8
    for i in range(n):
        x0, x1 = -1.7 + 3.4 * i / n, -1.7 + 3.4 * (i + 1) / n
        c = a if i % 2 else b
        p.poly(c, [(x0, 2.52, .95), (x1, 2.52, .95), (x1, 2.88, .2), (x0, 2.88, .2)], both=True)
        p.poly(c, [(x0, 2.88, .2), (x1, 2.88, .2), (x1, 3.16, -.7), (x0, 3.16, -.7)], both=True)
        p.poly(c, [(x0, 2.3, .97), ((x0 + x1) / 2, 2.22, .97), (x1, 2.3, .97), (x1, 2.52, .95), (x0, 2.52, .95)], both=True)


def hr_tripe(p):
    """Tripe and sundries: trays, a hanging row of eels, scales, a cabbage nobody asked for."""
    _frame(p, "red", "paper")
    for x in (-1.0, -.1):
        p.box("soot", (x, .91, .1), (.78, .07, .7), top="deep")
        for k in range(5):
            p.lathe(["tripe", "tripe", "pinkish"], (x - .24 + .24 * (k % 3), .96, -.08 + .3 * (k // 3)), [(.13, 0), (.15, .06), (.07, .12), (0, .13)], 7, rot=(0, k * 40, 0), sx=1.2)
    p.lathe(["moss", "leaf", "leaf"], (.62, .91, .25), [(.1, 0), (.19, .1), (.16, .26), (0, .33)], 8)
    p.rod("brass", [(1.05, .91, .05), (1.05, 1.42, .05)], .025, n=5)
    p.rod("brass", [(.78, 1.36, .05), (1.32, 1.42, .05)], .02, n=4)
    for x, y in ((.78, 1.08), (1.32, 1.14)):
        p.lathe(["brass"], (x, y, .05), [(0, 0), (.13, .03), (.15, .06), (0, .05)], 8)
        p.rod("brass", [(x, y + .05, .05), (x, y + .3, .05)], .01, n=3)
    p.rod("rope", [(-1.45, 2.45, .46), (1.45, 2.45, .46)], .02, n=4)
    for i in range(6):
        x = -1.1 + i * .44
        p.rod("violet" if i % 2 else "navy", [(x, 2.45, .46), (x + .03, 2.22, .5), (x - .03, 2.02, .46), (x + .02, 1.86 + .05 * (i % 3), .5)], .045, .018, n=5)


def hr_hats(p):
    """Hats, one owner each."""
    _frame(p, "navy", "straw")
    for x, z, c, k in ((-1.05, .2, "straw", 1.0), (-.45, -.05, "thatch", .85), (.15, .22, "straw", .9)):
        p.lathe([c, "red", c, c], (x, .91, z), [(.3 * k, 0), (.17 * k, .06), (.16 * k, .1), (.1 * k, .22), (0, .25)], 10)
    for i in range(4):  # a stack
        p.lathe(["straw" if i % 2 else "husk"], (.85, .91 + i * .09, .05), [(.34, 0), (.18, .09), (0, .22)], 10)
    for i, c in enumerate(("red", "navy", "paper", "moss")):
        x = -1.05 + i * .68
        p.rod("rope", [(x, 2.55, .5), (x, 2.3, .5)], .01, n=3)
        p.lathe([c, "soot", c], (x, 2.02, .5), [(.2, 0), (.15, .05), (.15, .09), (.11, .24), (0, .28)], 9)
    p.poly("paper", [(-.5, .3, .54), (.5, .3, .54), (.5, .68, .54), (-.5, .68, .54)])
    for k in range(3):
        p.poly("soot", [(-.36, .36 + .1 * k, .55), (.36 - .2 * (k == 0), .36 + .1 * k, .55), (.36 - .2 * (k == 0), .39 + .1 * k, .55), (-.36, .39 + .1 * k, .55)])


def hr_shut(p):
    """The stall put to bed: a sheet over goods and counter, roped, one corner not reaching."""
    p.box("wood", (0, 0, 0), (2.9, .3, 1.0))
    for x in (-1.45, 1.45):
        for z in (-.5, .5):
            p.rod("soot", [(x, 0, z), (x, 3.05 if z < 0 else 2.6, z)], .055, n=5)
    top = [(-1.62, .9), (-1.2, 1.12), (-.7, 1.3), (-.15, 1.14), (.35, 1.42), (.9, 1.2), (1.3, 1.02), (1.62, .9)]
    for i in range(len(top) - 1):
        (x0, y0), (x1, y1) = top[i], top[i + 1]
        for s in (1, -1):
            hem0, hem1 = .18 + .07 * (i % 2), .18 + .07 * ((i + 1) % 2)
            a = [(x0, hem0, s * .74), (x1, hem1, s * .74), (x1, .88, s * .64), (x0, .88, s * .64)]
            b = [(x0, .88, s * .64), (x1, .88, s * .64), (x1, y1, 0), (x0, y0, 0)]
            p.poly("cloth" if i % 2 else "slate", a, both=True)
            p.poly("slate" if i % 2 else "cloth", b, both=True)
    for s in (-1, 1):
        p.poly("cloth", [(s * 1.62, .25, .74), (s * 1.62, .25, -.74), (s * 1.62, .88, -.64), (s * 1.62, .9, 0), (s * 1.62, .88, .64)], both=True)
    for x, y in ((-.9, 1.22), (.62, 1.33)):
        p.rod("rope", [(x, .2, .78), (x, .9, .68), (x, y + .03, 0), (x, .9, -.68), (x, .2, -.78)], .03, n=4)
    p.rod("red", [(-1.5, 2.75, 0), (1.5, 2.75, 0)], .12, n=7)  # the awning, rolled up
    for x in (-1.0, 0, 1.0):
        p.rod("rope", [(x - .03, 2.75, 0), (x + .03, 2.75, 0)], .14, n=7)
    p.poly("paper", [(-.2, .5, .75), (.24, .46, .75), (.27, .78, .7), (-.17, .82, .7)], both=True)


def hr_lamp(p):
    """A lane lamp: a stone foot, a leaning post, a paper lamp under a little roof. Its light is the game's to put in."""
    p.box("dark", (0, -.3, 0), (.62, .52, .62), taper=.86, top="stone")
    p.box("soot", (0, .2, 0), (.15, 1.5, .15), taper=.85)
    for y in (.62, 1.1):
        p.rod("rope", [(0, y, 0), (0, y + .09, 0)], .12, n=7)
    p.box("wood", (0, 1.68, 0), (.5, .06, .5), foot=True)
    p.box("tripe", (0, 1.74, 0), (.36, .46, .36), taper=1.1, foot=False)
    for x in (-1, 1):
        for z in (-1, 1):
            p.rod("soot", [(x * .2, 1.74, z * .2), (x * .215, 2.22, z * .215)], .025, n=4)
    p.tiles(2.2, .92, .92, .32, 0, ribs=2, lift=.1, bands=2, top=False)
    p.lathe(["brass"], (0, 2.48, 0), [(.07, 0), (.04, .08), (0, .18)], 5)


def hr_bench(p):
    """A bench with a red cloth, a pot of tea and one cup: somebody was here, or will be."""
    p.box("wood", (0, .4, 0), (2.2, .09, .62), foot=True)
    p.box("red", (-.1, .485, 0), (1.7, .03, .7), foot=False)
    for s in (-1, 1):
        p.poly("red", [(-.95, .28, s * .36), (.75, .28, s * .36), (.75, .5, s * .355), (-.95, .5, s * .355)], both=True)
    for x in (-.85, .85):
        p.box("wood", (x, -.2, 0), (.12, .6, .52))
    p.lathe(["soot", "deep", "deep", "soot"], (.62, .51, .05), [(.1, 0), (.15, .07), (.14, .15), (.05, .2), (0, .24)], 8)
    p.rod("soot", [(.5, .6, .05), (.42, .68, .05)], .025, n=4)
    p.rod("brass", [(.54, .7, .05), (.62, .84, .05), (.7, .7, .05)], .012, n=4)
    p.lathe(["paper"], (.3, .51, .14), [(.035, 0), (.055, .08), (0, .075)], 7)


def hr_broom(p):
    """Held at its middle, twigs down."""
    p.rod("oak", [(0, -.62, 0), (0, .85, 0)], .024, n=5)
    p.lathe(["husk", "rope", "straw"], (0, -1.12, 0), [(.2, 0), (.15, .12), (.06, .42), (.035, .55), (0, .56)], 8, sz=.5)


def hr_claps(p):
    """Two blocks of hardwood on a cord, and a lamp under them."""
    for s in (-1, 1):
        p.box("red", (s * .07, -.1, 0), (.07, .34, .09))
    p.rod("rope", [(-.07, .2, 0), (0, .34, 0), (.07, .2, 0)], .012, n=3)


def _cat(p, legs):
    p.lathe(["tabby", "tabbyd", "tabby", "tabbyd", "tabby"], (0, .2, -.24), [(0, 0), (.1, .04), (.12, .16), (.115, .28), (.12, .4), (.07, .5), (0, .52)], 8, rot=(90, 0, 0))
    with p.on(0, .33, .34):
        p.lathe(["tabby"], (0, -.1, 0), [(0, 0), (.1, .05), (.12, .12), (.08, .2), (0, .22)], 8)
        p.lathe(["tripe"], (0, -.03, .1), [(.05, -.03), (.05, .02), (0, .03)], 6, rot=(90, 0, 0))
        for s in (-1, 1):
            p.lathe(["tabbyd"], (s * .07, .07, 0), [(.045, 0), (0, .11)], 4)
            p.box("soot", (s * .045, .02, .105), (.02, .035, .02))
    if legs:
        for x in (-.07, .07):
            for z, k in ((-.2, -.14), (.2, .14)):
                p.rod("tabbyd", [(x, .18, z), (x, .0, z + k)], .035, .025, n=5)
        p.rod("tabbyd", [(0, .24, -.24), (0, .42, -.42), (.04, .68, -.44), (.1, .76, -.4)], .03, .025, n=5)


def hr_cat(p):
    _cat(p, True)


def hr_catnap(p):
    """A loaf."""
    p.lathe(["tabbyd", "tabby", "tabbyd", "tabby"], (0, 0, 0), [(.22, 0), (.26, .07), (.24, .15), (.15, .22), (0, .25)], 10, sz=1.25)
    with p.on(.08, .14, .27, ry=25):
        p.lathe(["tabby"], (0, -.1, 0), [(0, 0), (.1, .05), (.12, .12), (.08, .2), (0, .22)], 8)
        for s in (-1, 1):
            p.lathe(["tabbyd"], (s * .07, .07, 0), [(.045, 0), (0, .11)], 4)
    p.rod("tabbyd", [(.1, .05, -.3), (.3, .05, -.12), (.3, .05, .12), (.18, .05, .3)], .04, .03, n=5)


PIECES = [hr_tripe, hr_hats, hr_shut, hr_lamp, hr_bench, hr_broom, hr_claps, hr_cat, hr_catnap]

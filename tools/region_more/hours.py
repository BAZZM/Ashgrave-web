"""What the people who keep the hours use (game/land/play_hours.gd, docs/HOURS.md): hats for a market stall, the sheet a stall is put to
bed with, a lane lamp, a bench, and a cat. Few faces and round numbers: this pack is nearly full."""
from region_parts import HUE, turn  # noqa: F401

HUE.update(tripe="D9CDB8", cloth="5D6E7A", tabby="C98A4A", tabbyd="8E5A34", pinkish="C97C6A")


def hr_hats(p):
    """Hats, one owner each, hung along the front of the town's own stall and piled on it."""
    for i in range(2):
        p.lathe(["husk" if i % 2 else "straw"], (1.0, 1.2 + i * .1, .2), [(.35, 0), (0, .25)], 6)
    for i, c in enumerate(("navy", "moss", "red")):
        p.lathe([c, "soot", c], (-1.2 + i * .6, 2.0, .9), [(.2, 0), (.15, .05), (.15, .1), (0, .3)], 6)


def hr_shut(p):
    """The stall put to bed: a sheet over the counter and all that is on it, roped."""
    p.box("slate", (0, .2, 0), (3.3, 1.0, 2.2), taper=.9, top="cloth", foot=False)
    p.box("cloth", (-.5, 1.2, 0), (1.6, .4, 1.6), taper=.6, foot=False)
    p.rod("rope", [(.7, .2, 1.13), (.7, 1.2, 1.02), (.7, 1.23, -1)], .04, n=3)
    p.poly("paper", [(-.2, .6, 1.1), (.2, .55, 1.1), (.25, .9, 1.07), (-.15, .95, 1.07)])


def hr_lamp(p):
    """A lane lamp: a stone foot, a post, paper under a little roof. Its light is the game's to put in."""
    p.box("dark", (0, -.3, 0), (.6, .5, .6), taper=.85, top="stone", foot=False)
    p.box("soot", (0, .2, 0), (.15, 1.5, .15), foot=False)
    p.box("wood", (0, 1.7, 0), (.5, .05, .5))
    p.box("tripe", (0, 1.75, 0), (.35, .5, .35), foot=False)
    p.lathe(["soot", "slate", "navy"], (0, 2.2, 0), [(0, 0), (.6, 0), (.25, .25), (0, .5)], 4, (0, 45, 0), flat=True)


def hr_bench(p):
    """A bench with a red cloth, and a pot of tea."""
    p.box("wood", (0, .4, 0), (2.2, .1, .6))
    p.box("red", (-.1, .3, 0), (1.7, .22, .68))
    for x in (-.9, .9):
        p.box("wood", (x, -.2, 0), (.1, .6, .5), foot=False)
    p.lathe(["soot"], (.5, .5, 0), [(.15, 0), (0, .25)], 6)


def _face(p):
    p.lathe(["tabby"], (0, -.1, 0), [(0, 0), (.12, .1), (0, .2)], 6)
    for s in (-1, 1):
        p.lathe(["tabbyd"], (s * .07, .05, 0), [(.05, 0), (0, .15)], 3)


def hr_cat(p):
    """Asleep he is the same cat, sunk to his belly."""
    p.lathe(["tabby", "tabbyd", "tabby"], (0, .2, -.25), [(0, 0), (.12, .1), (.12, .3), (0, .5)], 6, rot=(90, 0, 0))
    with p.on(0, .35, .35):
        _face(p)
    for x in (-.07, .07):
        for z, k in ((-.2, -.15), (.2, .15)):
            p.rod("tabbyd", [(x, .2, z), (x, 0, z + k)], .03, n=3)
    p.rod("tabbyd", [(0, .25, -.25), (0, .75, -.45)], .04, n=3)


PIECES = [hr_hats, hr_shut, hr_lamp, hr_bench, hr_cat]

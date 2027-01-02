#!/usr/bin/env python3
"""The flat shapes the land's weathers are drawn with (game/land/play_weather.gd, docs/WEATHER.md), written as game/land/weather.bin
with their shader (weather.gdshader beside this, squeezed).

    python3 tools/weather_shapes.py            writes the file
    python3 tools/weather_shapes.py OUT.svg    also lays every shape out on a sheet to look at

A shape is a list of brush marks laid one over the other: `fill` and `ink` (the same with an ink line round it) a polygon, `disc` and
`bar` a round or a long one with round ends, `stroke` a line that thins at its ends (`even`: as thick all along). They are kept as
marks, not triangles (weather_parts.gd makes those), a byte to a coordinate: about a sixth of what they weigh as script.
`limb` is what the shader moves (weather_parts.gd, kind 6): (-1 or 1: a leg, -2 or 2: an arm; where it hangs)."""
import math
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "game/land/weather.bin"
INK, DEEP, SLATE, PAPER, PINE = "#0D0F1A", "#2C3557", "#69768F", "#EFE7D2", "#43654C"
RED, BRASS, AMBER, WHITE = "#D23A2A", "#D9A441", "#FFB347", "#FFFFFF"
TAU = math.tau
SHAPES = {}
now = None


def shape(name):
    global now
    now = SHAPES[name] = []


def mark(kind, col, pts, wide=0.0, limb=(0, 0), alpha=1.0):
    now.append((kind, (col + "%02X" % round(alpha * 255)), wide, limb, [(pts[i], pts[i + 1]) for i in range(0, len(pts), 2)]))


def fill(col, *p, limb=(0, 0), alpha=1.0): mark(0, col, p, 0.0, limb, alpha)
def ink(col, line, *p, limb=(0, 0), edge=INK):
    mark(1, edge, p, line, limb)
    mark(0, col, p, 0.0, limb)
def stroke(col, wide, *p, limb=(0, 0), even=False, alpha=1.0): mark(3 if even else 2, col, p, wide, limb, alpha)
def disc(col, x, y, rx, ry, line=0.0, alpha=1.0, edge=INK):
    if line:
        mark(4, edge, (x, y, rx + line, ry + line))
    mark(4, col, (x, y, rx, ry), 0.0, (0, 0), alpha)


def spun(a, turn, x=0.0, y=0.0):
    c, s = math.cos(turn), math.sin(turn)
    return [v for i in range(0, len(a), 2) for v in (x + a[i] * c - a[i + 1] * s, y + a[i] * s + a[i + 1] * c)]


def again(marks, times, turn, x=0.0, y=0.0):
    """The last `marks` marks again and again, each time turned by `turn` more about (x, y); `times` in all."""
    now.append((5, WHITE + "FF", 0.0, (0, 0), [(x, y)], marks, times, round(turn / TAU * 256)))


def put(a, k=1.0, x=0.0, y=0.0):
    return [v * k + (x if i % 2 == 0 else y) for i, v in enumerate(a)]


# ---------------------------------------------------------------- what blows about (white takes the colour it is given)
shape("petal")
ink(WHITE, .012, *put([0, -1, .5, -.55, .68, .1, .5, .72, .2, .98, 0, .72, -.2, .98, -.5, .72, -.68, .1, -.5, -.55], .1), edge="#5A3550")
stroke("#D98A9C", .02, 0, -.08, .003, -.03, 0, .02)

shape("blossom")
ink(WHITE, .014, *put([0, 0, .5, .5, .45, 1.05, .16, 1.2, 0, 1.02, -.16, 1.2, -.45, 1.05, -.5, .5], .13), edge="#5A3550")
again(2, 5, TAU / 5)
disc(RED, 0, 0, .045, .045)

shape("charm")  # no writing that anybody reads: a seal, a spine and the strokes off it. Limb (0, 1): it flaps
F = (0, 1)
ink(WHITE, .016, *[v for i in range(5) for v in (.12, .17 * i - .34)], *[v for i in range(5) for v in (-.12, .34 - .17 * i)], limb=F)
fill(RED, -.075, .2, .075, .2, .075, .3, -.075, .3, limb=F)
stroke(INK, .042, 0, .15, .012, 0, -.008, -.14, .03, -.29, limb=F)
for a in ((-.08, .09, .08, .12), (-.085, 0, .07, -.02), (-.06, -.1, .085, -.07), (-.08, -.22, -.02, -.17)):
    stroke(INK, .034, a[0], a[1], (a[0] + a[2]) / 2, (a[1] + a[3]) / 2 + .012, a[2], a[3], limb=F)

shape("sprig")  # heather
stroke("#2E3A46", .03, -.16, -.2, -.04, 0, .02, .24)
for i in range(7):
    disc("#B97BC0" if i % 3 else "#E3B7DD", -.05 + .008 * i + (.055 if i % 2 else -.045), -.04 + i * .044, .038, .03, .008, edge="#2A1C3A")

shape("cap")  # a flat cap, on its own, going somewhere
ink("#8C867A", .022, -.34, -.06, -.33, .1, -.2, .2, .06, .22, .26, .12, .34, 0, .5, -.07, .42, -.12, .1, -.1)
for a in ((-.2, .19, -.1, .05, -.12, -.08), (.06, .2, .1, .05, .06, -.08), (-.32, .03, 0, .06, .32, .01), (.1, -.055, .3, -.03, .45, -.08)):
    stroke(DEEP, .02, *a)
disc(INK, -.03, .215, .035, .022)


shape("snow")  # paper-cut
for c, f in ((SLATE, .085), (WHITE, .045)):
    stroke(c, f, 0, 0, 0, .5, even=True)
    stroke(c, f * .85, -.13, .32, 0, .2, .13, .32, even=True)
    stroke(c, f * .85, -.1, .43, 0, .34, .1, .43, even=True)
    again(3, 6, TAU / 6)
disc("#9DB6D6", 0, 0, .08, .08)

shape("chip")
ink(WHITE, .016, -.1, -.07, .03, -.1, .12, .01, .05, .1, -.08, .07)

shape("ball")
disc(WHITE, 0, 0, .085, .085, .02, edge=DEEP)
disc("#B8C8DC", .025, -.025, .045, .045)

shape("streak")
fill(WHITE, 0, -.75, .016, -.45, .02, .1, 0, .75, -.02, .1, -.016, -.45)

shape("ring")
stroke(WHITE, .04, *[v for i in range(8) for v in (math.cos(i * .37) * .3, math.sin(i * .37) * .3)])  # the brush lifted twice
again(1, 2, TAU / 2)

# ---------------------------------------------------------------- the mist's bars: no two of a cut lie over each other, being see-through
shape("mist")
for x, y, w, h in ((0, 0, 11, .8), (5, 1.3, 7, .5), (-6, -1.3, 6, .5), (-3, 1.7, 3.6, .4)):
    disc("#E6EDF2", x, y, w, h, alpha=.62)
    stroke(SLATE, .07, x - w * .7, y - h * .35, x, y - h * .5, x + w * .55, y - h * .4, alpha=.5)


def lamp(x, y, k):
    disc(AMBER, x, y, .42 * k, .56 * k, .06 * k)
    disc("#FFE3A6", x - .06 * k, y + .05 * k, .22 * k, .36 * k)
    for h in (-.25, .02, .28):
        stroke("#9A5A22", .045 * k, x - .38 * k, y + h * k, x + .38 * k, y + h * k, even=True)
    fill(INK, *put([-.24, .5, .24, .5, .2, .66, -.2, .66], k, x, y))
    fill(INK, *put([-.22, -.64, .22, -.64, .24, -.5, -.24, -.5], k, x, y))


# ---------------------------------------------------------------- who walks in it: a straw hat, a long coat, legs like a heron's, a lamp on a pole. 12 m
FAR, NEAR, DARK = "#33486A", "#22304F", "#171F34"
shape("strider")
for side, c in ((-1, FAR), (1, NEAR)):
    fill(c, -.16, 7.2, .3, 7.2, .34, 3.9, .14, .25, .75, 0, -.25, 0, -.02, .4, .08, 3.8, limb=(side, 7.2))
fill(NEAR, -.55, 9.9, -1.15, 8.2, -1.5, 5.9, -1.05, 6.25, -.8, 5.5, -.35, 6.1, .05, 5.4, .35, 6.1, .75, 5.7, .85, 8.3, .6, 9.9)
stroke(FAR, .12, -.7, 8.9, -1, 7.6, -1.15, 6.5)
stroke(FAR, .12, -.1, 9, -.25, 7.6, -.2, 6.5)
fill(NEAR, -.3, 9.7, -.35, 10.6, .4, 10.6, .45, 9.8)
fill(DARK, -1.75, 10.25, -.1, 11.9, .1, 11.95, 1.85, 10.2, .9, 10.42, -.9, 10.45)
fill(FAR, .2, 9.6, .5, 9.5, 1.75, 8.45, 1.6, 8.1, .3, 8.6)
stroke(DARK, .13, -.9, 7.3, 1.5, 8.3, 4.2, 9.9, even=True)
stroke(NEAR, .06, 4.15, 9.85, 4.15, 9.2, even=True)
disc(AMBER, 4.15, 8.55, 1.3, 1.45, alpha=.2)
disc(AMBER, 4.15, 8.55, .8, .9, alpha=.3)
lamp(4.15, 8.55, 1)

# ---------------------------------------------------------------- at the wedding, facing +x, about 1.8 m
FUR, L = "#C77A3A", .028
for bride in (False, True):
    shape("bride" if bride else "fox")
    ink(FUR, L, -.22, .2, -.5, .16, -.85, .34, -1.02, .72, -.94, .98, -.74, .78, -.5, .62, -.2, .55)
    fill(PAPER, -.94, .98, -1.02, .72, -.96, .58, -.8, .7, -.74, .78)
    ink(PAPER if bride else DEEP, L, -.18, 1.2, -.3, .75, -.46, 0, .46, 0, .28, .7, .2, 1.2)
    fill("#CFC6B4" if bride else SLATE, .12, 0, .46, 0, .28, .7, .2, 1.1)
    fill(BRASS if bride else RED, -.27, .72, .27, .68, .24, .88, -.24, .92)
    if not bride:
        ink("#955B2B", L, 0, 1.5, .1, 1.9, .16, 1.5)
    ink(PAPER, L, -.16, 1.18, -.2, 1.42, -.06, 1.58, .1, 1.55, .24, 1.42, .5, 1.28, .49, 1.22, .22, 1.17)
    fill(FUR, -.19, 1.4, -.06, 1.58, .1, 1.55, .22, 1.44, .02, 1.42)
    ink(FUR, L, -.17, 1.46, -.12, 1.94, .05, 1.56)
    stroke(INK, .045, .08, 1.38, .16, 1.36, .24, 1.39)
    stroke(RED, .035, .05, 1.3, .14, 1.27, .2, 1.24)
    disc(INK, .49, 1.26, .035, .03)
    if bride:  # the white hood over her ears, and the red parasol
        ink(PAPER, L, -.26, 1.16, -.32, 1.5, -.2, 1.86, .06, 1.98, .26, 1.8, .28, 1.56, .06, 1.5, -.02, 1.2)
        stroke(INK, .05, 0, 1.2, .05, 2, 0, 2.9, even=True)
        ink(RED, L * 1.3, -1.1, 2.42, -.72, 2.78, -.2, 2.98, .2, 2.98, .72, 2.78, 1.1, 2.42, .55, 2.52, 0, 2.44, -.55, 2.52)
        for x in (-.55, 0, .55):
            stroke(INK, .03, 0, 2.95, x * .7, 2.76, x, 2.5 - .04 * abs(x))
        stroke(PAPER, .07, -.85, 2.6, -.3, 2.74, .3, 2.74, .85, 2.6)
    else:
        ink(DEEP, L, 0, 1.08, .08, 1.14, .5, .98, .52, .8, .1, .86)
        stroke(INK, .045, .44, .7, .56, 1.2, .78, 1.9, .92, 1.8, .92, 1.66, even=True)
        disc(AMBER, .92, 1.42, .62, .66, alpha=.16)
        disc(AMBER, .92, 1.42, .38, .42, alpha=.26)
        lamp(.92, 1.42, .42)

# ---------------------------------------------------------------- the hail's drummer: a cloud, a ring of drums, somebody squat who has found his calling. 34 m
shape("drummer")
L, SKIN = .28, "#8A93AE"
STEP = TAU * 17 / 256
stroke(INK, .5, *[v for i in range(9) for a in [-.1 + STEP * i] for v in (math.cos(a) * 9.2, 5.6 + math.sin(a) * 8.6)], even=True)
disc(BRASS, 9.15, 4.7, 1.75, 1.75, L)
disc(PAPER, 9.15, 4.7, 1.35, 1.35)
for k in range(3):  # three commas after each other
    a = TAU * k / 3
    stroke(DEEP, .62, *[v for t, r in ((-.5, .5), (.3, .8), (1.1, 1)) for v in (9.15 + r * math.cos(a + t), 4.7 + r * math.sin(a + t))])
again(6, 9, STEP, 0, 5.6)
for s in (-1, 1):
    arm = (2 * s, 1.6)
    for w, c in ((1.5, INK), (1, SKIN)):
        stroke(c, w, s * 1.6, 8.2, s * 3.4, 8.7, s * 4.3, 10.6, limb=arm, even=True)
    for w, c in ((.62, INK), (.3, BRASS)):
        stroke(c, w, s * 3.6, 10.2, s * 5.6, 12.2, limb=arm, even=True)
ink(SKIN, L, -2.1, 8.9, -2.9, 6.6, -2.7, 3.6, 2.7, 3.6, 2.9, 6.6, 2.1, 8.9)
stroke(DEEP, .25, -1, 7.5, 0, 7.1, 1, 7.5)
disc(DEEP, 0, 6.1, .2, .28)
for s in (-1, 1):
    ink(PAPER, L, s * .6, 11.5, s * 1.5, 11.2, s * 1.55, 13.3)
ink(SKIN, L, -2, 9, -2.3, 10.4, -1.5, 11.8, 0, 12.2, 1.5, 11.8, 2.3, 10.4, 2, 9, 0, 8.3)
for s in (-1, 1):
    stroke(INK, .5, s * .35, 10.5, s, 10.9, s * 1.7, 11.2)
    disc(AMBER, s * .95, 10.35, .42, .42)
    disc(INK, s * .85, 10.35, .15, .17)
    fill(PAPER, s * .7, 9.35, s * 1.15, 9.45, s * .95, 10)
stroke(INK, .3, -1.4, 9.5, 0, 9.1, 1.4, 9.5)
cloud = ((-12, 1.6, 2.6), (-8, 3.2, 3.1), (-3.6, 2.9, 2.9), (.6, 3.3, 2.7), (4.8, 2.8, 3.1), (9, 3.3, 2.9), (12.6, 1.5, 2.4))
bars = ((0, 0, 14.6, 1.7), (-4, -2, 8, .8), (7, -1.9, 6, .7))
for lap in (0, 1):  # all of its ink, then all of its body: one outline round the lot
    for x, y, r in cloud:
        mark(4, (INK, "#3F4A70")[lap], (x, y, r + .35 * (1 - lap), r + .35 * (1 - lap)))
    for x, y, w, h in bars:
        mark(4, (INK, "#3F4A70")[lap], (x, y, w + .35 * (1 - lap), h + .35 * (1 - lap)))
for x, y, r in cloud[1:6]:  # a curl in each puff
    stroke(PAPER, .3, *[v for i in range(5) for v in (x + r * (.72 - .08 * i) * math.cos(2.5 - i), y + r * (.72 - .08 * i) * math.sin(2.5 - i))])
for x, y, w, h in bars:
    stroke(PAPER, .22, x - w * .75, y - h * .2, x, y - h * .05, x + w * .7, y - h * .25)

# ---------------------------------------------------------------- what is left behind, by the weather that leaves it
L = .03


STAR = (0, 1.0, .05, 1.34, .24, 1.4, .05, 1.46, 0, 1.8, -.05, 1.46, -.24, 1.4, -.05, 1.34)


def gift(of):
    shape("gift_" + of)
    disc(INK, 0, .02, .5, .07, alpha=.35)
    fill(PAPER, *STAR)  # four brushed points over it: here is a thing worth bending down for


gift("petals")
ink(BRASS, L, *put([0, 0, .1, .09, .1, .24, .03, .29, 0, .24, -.03, .29, -.1, .24, -.1, .09], 1, 0, .36))
again(2, 5, TAU / 5, 0, .36)
disc(RED, 0, .36, .06, .06)
gift("fox")  # a rice cake tied up in a leaf
ink(PINE, L, -.36, .04, .36, .04, .3, .3, .06, .6, -.06, .6, -.3, .3)
fill(PAPER, -.1, .36, .1, .36, .05, .58, -.05, .58)
stroke(RED, .07, -.33, .2, 0, .14, .33, .2, even=True)
gift("bells")  # a heap of hats
for x, y, c in ((-.34, .05, "#8C867A"), (.3, .05, BRASS), (-.05, .24, SLATE), (.1, .44, "#8C867A")):
    ink(c, L, *put([-.34, -.04, -.3, .1, -.1, .2, .16, .18, .32, .05, .44, -.03, .1, -.07], 1, x, y))

shape("post")  # a bell on an arm, for the wind to lean on
ink(DEEP, .03, -.05, -.3, .05, -.3, .05, 2.3, .6, 2.3, .6, 2.4, .05, 2.4, .05, 2.6, -.05, 2.6)
ink(BRASS, .03, .3, 1.82, .34, 1.94, .4, 2.14, .47, 2.22, .54, 2.22, .61, 2.14, .67, 1.94, .71, 1.82)
disc(INK, .5, 1.78, .06, .06)


def log8(v):
    return 0 if v <= 0 else max(1, min(255, round(12 * math.log2(v * 1000))))


def squeeze(text):
    """The shader without its comments and spaces, and with one letter for each name that only it knows."""
    import re
    text = re.sub(r"//.*", "", text)
    own = sorted({m for m in re.findall(r"(?:float|vec[234]) (\w{2,})", text)} - set(re.findall(r"uniform \w+ (\w+)", text)) - {"UP"})
    used = set(re.findall(r"\w+", text))
    free = [c for c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ" if c not in used]
    for name, c in zip(own, free):
        text = re.sub(rf"(?<![.\w]){name}\b", c, text)
    text = re.sub(r"\b(\d+)\.0\b", r"\1.", text)
    text = re.sub(r"(?<![\w.])0\.(\d)", r".\1", text)
    return re.sub(r" ?([-+*/<>=!&|?:;,(){}]+) ?", r"\1", re.sub(r"\s+", " ", text)).strip()


def main():
    cols, limbs, head = [], [], bytearray()
    col = [bytearray() for _ in range(5)]  # kind, colour, width, limb, points: each in a row of its own, which packs best
    xy = bytearray()
    for name, marks in SHAPES.items():
        most = max(abs(v) for m in marks for p in m[4] for v in p)
        scale = log8(most * 1.02)
        k = 2 ** (scale / 12) / 1000 / 127
        head += bytes([len(marks), scale])
        for kind, c, wide, limb, pts, *more in marks:
            if c not in cols:
                cols.append(c)
            if limb not in limbs:
                limbs.append(limb)
            for row, v in zip(col, (kind, *(more or (cols.index(c), log8(wide), limbs.index(limb))), len(pts))):
                row.append(v)
            for p in pts:
                xy += bytes(round(v / k) & 255 for v in p)
    total = len(col[0])
    data = (" ".join(SHAPES) + "\n").encode() + bytes([len(cols), len(limbs), total >> 8, total & 255]) + b"".join(bytes.fromhex(c[1:]) for c in cols)
    data += bytes(round(v * 10) & 255 for l in limbs for v in l) + bytes(head) + b"".join(bytes(r) for r in col) + bytes(xy)
    sh = squeeze((Path(__file__).parent / "weather.gdshader").read_text())
    data = sh.encode() + b"\0" + data
    OUT.write_bytes(data)
    import gzip
    print(f"{OUT.name}: {len(SHAPES)} shapes, {total} marks, {len(xy) // 2} points, {len(data)} bytes, {len(gzip.compress(data, 9))} in gzip")
    if len(sys.argv) > 1:
        sheet(Path(sys.argv[1]))


def sheet(out):
    cell, across, s = 220, 7, []
    for n, (name, marks) in enumerate(SHAPES.items()):
        xs, ys = [p[0] for m in marks for p in m[4]], [p[1] for m in marks for p in m[4]]
        k = cell * .8 / max(max(xs) - min(xs), max(ys) - min(ys), .01)
        ox, oy = (n % across + .5) * cell - k * (max(xs) + min(xs)) / 2, (n // across + .5) * cell + k * (max(ys) + min(ys)) / 2
        for kind, c, wide, _, pts, *_ in marks:
            q, a = [(ox + x * k, oy - y * k) for x, y in pts], int(c[7:], 16) / 255
            line = " ".join("%.1f,%.1f" % p for p in q)
            if kind == 4:
                (x, y), (rx, ry) = q[0], (pts[1][0] * k, pts[1][1] * k)
                s.append(f'<rect x="{x - rx:.1f}" y="{y - ry:.1f}" width="{rx * 2:.1f}" height="{ry * 2:.1f}" rx="{min(rx, ry):.1f}" fill="{c[:7]}" fill-opacity="{a:.2f}"/>')
            elif kind < 2:
                s.append(f'<polygon points="{line}" fill="{c[:7]}" fill-opacity="{a:.2f}" stroke="{c[:7]}" stroke-width="{wide * 2 * k:.1f}"/>')
            else:
                s.append(f'<polyline points="{line}" fill="none" stroke="{c[:7]}" stroke-width="{wide * k * (1 if kind == 3 else .8):.1f}" stroke-opacity="{a:.2f}"/>')
        s.append(f'<text x="{(n % across) * cell + 8}" y="{(n // across) * cell + 16}" font-size="13">{name}</text>')
    out.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{across * cell}" height="{(len(SHAPES) // across + 1) * cell}"><rect width="100%" height="100%" fill="#8FA6C6"/>{"".join(s)}</svg>')


if __name__ == "__main__":
    main()

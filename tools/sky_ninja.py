#!/usr/bin/env python3
"""Draws the skylines of Ballusbag and Gibbet Wood in the theme (docs/ART_BIBLE_CEL.md section 10): cedars in mist, bent
pines, tiled roofs, pagodas and road gates in place of peaked houses, bare trees and gallows.

    python3 tools/sky_ninja.py      writes art/sky_village.webp, art/sky_forest.webp and art/sky_strid.webp

The clouds are those of the village painting (tools/sky_prep.py made it; CLOUDS is its last version before this one, read
from git). Greys only: the game gives every tone its region's colour (look.gd)."""
import io
import math
import random
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
CLOUDS = "3e69bb4:art/sky_village.webp"
W, H, S = 1024, 384, 4  # drawn at four times the size


class Layer:
    def __init__(self, img, tone):
        self.d, self.c = ImageDraw.Draw(img), (tone, tone, tone)

    def poly(self, pts):
        self.d.polygon([(x*S, y*S) for x, y in pts], fill=self.c)

    def ground(self, y, rough, rnd):
        a, b = rnd.random()*9, rnd.random()*9
        self.poly([(0, H)]+[(x, y+rough*(math.sin(x*.011+a)+.5*math.sin(x*.031+b))) for x in range(0, W+9, 8)]+[(W, H)])

    def cedar(self, x, y, h, rnd):
        """A tall cedar: a straight trunk under boughs that droop and lift at the tips."""
        w = h*rnd.uniform(.15, .2)
        self.poly([(x-h*.02, y), (x-h*.006, y-h), (x+h*.006, y-h), (x+h*.02, y)])
        n = 15
        for i in range(n):
            t = i/(n-1)
            top, r = y-h*(.98-.78*t), w*(.1+.9*t**.85)*rnd.uniform(.7, 1.15)
            d, side = h*.075, rnd.uniform(-.25, .25)
            self.poly([(x, top-d*.6), (x+r*(1+side), top+d*.75), (x+r*.5, top+d*.7), (x, top+d*1.1),
                       (x-r*.5, top+d*.7), (x-r*(1-side), top+d*.75)])

    def cloud(self, x, y, r):
        """One trained pad of a pine: lobed above, flat beneath."""
        for dx, k in ((-.55, .5), (0, .62), (.55, .48)):
            self.d.ellipse([(x+dx*r-r*k)*S, (y-r*k*.72)*S, (x+dx*r+r*k)*S, (y+r*k*.3)*S], fill=self.c)

    def pine(self, x, y, h, lean):
        """A bent old pine with its foliage in pads."""
        at = [(x, y), (x+lean*h*.22, y-h*.3), (x+lean*h*.02, y-h*.58), (x+lean*h*.3, y-h*.86)]
        for i in range(3):
            (a, b), (c, e) = at[i], at[i+1]
            w0, w1 = h*(.05-.012*i), h*(.038-.012*i)
            self.poly([(a-w0, b), (c-w1, e), (c+w1, e), (a+w0, b)])
        for i, dx, dy, r in ((3, 0, -.02, .2), (2, -.26, .0, .17), (2, .24, -.05, .13), (1, .3, .02, .19), (1, -.2, -.07, .11), (3, -.2, .09, .14), (3, .24, .1, .13)):
            px, py = at[i][0]+lean*dx*h, at[i][1]+dy*h
            self.poly([(at[i][0], at[i][1]+h*.03), (px, py), (px, py+h*.02), (at[i][0], at[i][1]+h*.06)])
            self.cloud(px, py, r*h)

    def roof(self, x, y, w, h):
        """A tiled roof: a short ridge, sides that sweep out, eaves turned up at the corners."""
        pts = []
        for i in range(13):
            t = i/12
            pts.append((x-w*(.24+.76*t), y-h*(1-t)**1.9-h*.16*max(0, (t-.72)/.28)**2))
        right = [(2*x-px, py) for px, py in reversed(pts)]
        self.poly(pts+[(x-w*.86, y+h*.1), (x+w*.86, y+h*.1)]+right)
        self.poly([(x-w*.3, y-h*1.16), (x-w*.24, y-h*.98), (x+w*.24, y-h*.98), (x+w*.3, y-h*1.16), (x+w*.22, y-h*1.06), (x-w*.22, y-h*1.06)])

    def house(self, x, y, w, h):
        self.poly([(x-w*.7, y-h), (x+w*.7, y-h), (x+w*.7, H), (x-w*.7, H)])
        self.roof(x, y-h, w, w*.52)

    def pagoda(self, x, y, w, floors):
        for i in range(floors):
            k = 1-.13*i
            self.poly([(x-w*.5*k, y-w*.62), (x+w*.5*k, y-w*.62), (x+w*.5*k, y+w*.1), (x-w*.5*k, y+w*.1)])
            self.roof(x, y-w*.5, w*k, w*.3)
            y -= w*.72
        self.poly([(x-w*.05, y), (x-w*.02, y-w*1.1), (x+w*.02, y-w*1.1), (x+w*.05, y)])
        for i in range(4):
            r = w*(.12-.018*i)
            self.poly([(x-r, y-w*(.35+.16*i)), (x+r, y-w*(.35+.16*i)), (x+r, y-w*(.3+.16*i)), (x-r, y-w*(.3+.16*i))])

    def gate(self, x, y, h):
        for s in (-1, 1):
            self.poly([(x+s*h*.4, y+9), (x+s*h*.33, y-h*.86), (x+s*h*.42, y-h*.86), (x+s*h*.5, y+9)])
        self.poly([(x-h*.5, y-h*.66), (x+h*.5, y-h*.66), (x+h*.5, y-h*.58), (x-h*.5, y-h*.58)])
        self.poly([(x-h*.68, y-h*1.02), (x-h*.3, y-h*.94), (x+h*.3, y-h*.94), (x+h*.68, y-h*1.02), (x+h*.62, y-h*.84), (x-h*.62, y-h*.84)])


def clouds():
    data = subprocess.run(["git", "show", CLOUDS], cwd=ROOT, capture_output=True, check=True).stdout
    img = Image.open(io.BytesIO(data)).convert("L")
    d = ImageDraw.Draw(img)
    for box in ((652, 192, 692, 300), (590, 256, 660, 300)):  # its steeple and the roof beside it, in the cloud's tone
        d.rectangle(box, fill=0x97)
    return img.resize((W*S, H*S), Image.LANCZOS)


def village(img, rnd):
    far = Layer(img, 0x4A)
    far.poly([(0, 300), (90, 262), (170, 284), (300, 236), (352, 246), (470, 296), (620, 270), (760, 292), (900, 246), (1024, 288), (1024, H), (0, H)])
    a = Layer(img, 0x3A)
    a.ground(306, 4, rnd)
    for i in range(70):
        a.cedar(rnd.uniform(0, W), 312, rnd.uniform(22, 44), rnd)
    b = Layer(img, 0x24)
    b.ground(326, 3, rnd)
    b.pagoda(672, 330, 34, 5)
    for x in range(-10, W+40, 88):
        b.house(x+rnd.uniform(-16, 16), 340, rnd.uniform(24, 36), rnd.uniform(16, 40))
    c = Layer(img, 0x0E)
    c.ground(356, 2, rnd)
    for x in range(20, W+60, 128):
        c.house(x+rnd.uniform(-22, 22), 368, rnd.uniform(36, 50), rnd.uniform(14, 40))
    c.pine(352, 362, 78, 1)
    c.pine(904, 362, 88, -1)


def forest(img, rnd):
    for tone, y, n, lo, hi in ((0x5A, 292, 46, 46, 84), (0x3E, 314, 34, 78, 132), (0x26, 338, 17, 120, 196)):
        t = Layer(img, tone)
        t.ground(y, 5, rnd)
        if tone == 0x3E:
            t.pagoda(704, 262, 30, 5)
        for i in range(n):
            x = (i+rnd.uniform(.1, .9))*W/n
            if tone != 0x26 or not (280 < x < 420 or 640 < x < 770):
                t.cedar(x, y+8, rnd.uniform(lo, hi), rnd)
    near = Layer(img, 0x0E)
    near.ground(360, 3, rnd)
    near.gate(352, 360, 66)
    near.pine(150, 364, 190, 1)
    near.pine(880, 364, 170, -1)
    for x in (10, 560, 1006):
        near.cedar(x, 372, rnd.uniform(230, 280), rnd)


def strid(img, rnd):
    """The Strid Woods: wooded hills folding down to the river in mist, the priory's broken gable among cedars, a pagoda
    on the far ridge and a road gate (23 Dec 2026: the region borrowed the quarry's painting, cranes and all)."""
    far = Layer(img, 0x62)
    far.poly([(0, 286), (120, 244), (230, 268), (330, 222), (420, 250), (540, 276), (660, 230), (780, 262), (880, 238), (1024, 280), (1024, H), (0, H)])
    far.pagoda(336, 226, 22, 3)
    for tone, y, n, lo, hi in ((0x4C, 300, 52, 30, 62), (0x36, 322, 36, 60, 110)):
        t = Layer(img, tone)
        t.ground(y, 7, rnd)
        for i in range(n):
            x = (i+rnd.uniform(.1, .9))*W/n
            if tone != 0x36 or not 560 < x < 700:
                t.cedar(x, y+8, rnd.uniform(lo, hi), rnd)
        if tone == 0x36:
            # The priory: a gable with its great pointed window open to the sky, and a run of broken wall.
            x, y0 = 630, 330
            t.poly([(x-34, y0), (x-34, y0-58), (x-26, y0-58), (x-26, y0-70), (x-12, y0-84), (x, y0-104), (x+12, y0-84), (x+26, y0-70), (x+30, y0-52), (x+34, y0-52), (x+34, y0)])
            t.poly([(x+34, y0), (x+34, y0-40), (x+52, y0-40), (x+52, y0-30), (x+70, y0-30), (x+70, y0-44), (x+84, y0-44), (x+84, y0-18), (x+104, y0-18), (x+104, y0)])
            Layer(img, 0x97).poly([(x-13, y0-22), (x-13, y0-58), (x-7, y0-72), (x, y0-82), (x+7, y0-72), (x+13, y0-58), (x+13, y0-22)])
            t.poly([(x-1.2, y0-22), (x-1.2, y0-80), (x+1.2, y0-80), (x+1.2, y0-22)])
    near = Layer(img, 0x0E)
    near.ground(360, 3, rnd)
    near.gate(250, 360, 58)
    near.pine(96, 364, 150, 1)
    near.pine(820, 364, 176, -1)
    near.pine(470, 366, 92, -1)
    for x in (4, 930, 1012):
        near.cedar(x, 372, rnd.uniform(210, 260), rnd)


def main():
    light = clouds()
    dark = light.transpose(Image.FLIP_LEFT_RIGHT).point([int(min(0x94, 0x2B+max(0, v-0x5C)*.85)) for v in range(256)])
    for name, base, draw in (("village", light, village), ("forest", dark, forest), ("strid", light, strid)):
        img = base.convert("RGB")
        draw(img, random.Random(44))
        out = ROOT/"art"/f"sky_{name}.webp"
        # The copies meet at the edges: the painting's own edge line is cut off.
        img.crop((8*S, 0, (W-8)*S, H*S)).resize((W, H), Image.LANCZOS).save(out, quality=72, method=6)
        print(out.name, out.stat().st_size)


if __name__ == "__main__":
    main()

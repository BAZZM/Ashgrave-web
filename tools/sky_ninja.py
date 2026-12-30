#!/usr/bin/env python3
"""Draws every region's skyline in the theme (docs/ART_BIBLE_CEL.md section 10): cedars in mist, bent pines, tiled roofs,
pagodas, castles, road gates, sealing stones and paper charms.

    python3 tools/sky_ninja.py               writes the ten strips, art/sky_<name>.webp (SKIES)
    python3 tools/sky_ninja.py meadow brim   writes those alone, the same bytes as in a whole run

The clouds of the village, the forest and the Strid Woods are those of the village painting (tools/sky_prep.py made it;
CLOUDS is its last version before this one, read from git); the other seven strips are drawn whole (29 Dec 2026).

Greys only: the game gives every tone its region's colour (look.gd `_sky_grade`), in linear light, so greys under 0x40
come out nearly alike and far things want 0x50 to 0x90. The moon shines through whatever is lighter than 0x59 (SKY_CEL's
`open`): it stands at about (326, 173), and nothing solid that is lighter may stand there (x 245 to 407, y 90 to 255).
The strip goes round four times, every other copy mirrored: keep the edges plain, and nothing huge in the front."""
import io
import math
import random
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
CLOUDS = "3e69bb4:art/sky_village.webp"
W, H, S = 1024, 384, 4  # drawn at four times the size


class Layer:
    def __init__(self, img, tone):
        self.d, self.c = ImageDraw.Draw(img), (tone, tone, tone)
        self.lean = None  # (x, y, angle): what is drawn next leans about that point

    def poly(self, pts):
        if self.lean:
            ox, oy, a = self.lean
            pts = [(ox+(x-ox)*math.cos(a)-(y-oy)*math.sin(a), oy+(x-ox)*math.sin(a)+(y-oy)*math.cos(a)) for x, y in pts]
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

    def oval(self, x, y, rx, ry):
        self.poly([(x+rx*math.cos(i*math.pi/16), y+ry*math.sin(i*math.pi/16)) for i in range(32)])

    def line(self, pts, w):
        for (a, b), (c, e) in zip(pts, pts[1:]):
            n = math.hypot(c-a, e-b) or 1
            u, v = (e-b)/n*w/2, (a-c)/n*w/2
            self.poly([(a+u, b+v), (c+u, e+v), (c-u, e-v), (a-u, b-v)])

    def ridge(self, pts, rough, rnd, floor=H):
        """Land under a broken line: every stretch is split and pushed up or down, less each time."""
        while rough > .6:
            out = [pts[0]]
            for a, b in zip(pts, pts[1:]):
                out += [((a[0]+b[0])/2+rnd.uniform(-.2, .2)*(b[0]-a[0]), (a[1]+b[1])/2+rnd.uniform(-rough, rough)), b]
            pts, rough = out, rough*.5
        self.poly([(pts[0][0], floor)]+pts+[(pts[-1][0], floor)])

    def hills(self, pts):
        """Round-shouldered land through the points; returns its height at x."""
        def at(x):
            for (a, b), (c, e) in zip(pts, pts[1:]):
                if x <= c:
                    t = max(0, (x-a)/(c-a))
                    return b+(e-b)*t*t*(3-2*t)
            return pts[-1][1]
        self.poly([(0, H)]+[(x, at(x)) for x in range(0, W+5, 4)]+[(W, H)])
        return at

    def mist(self, x, y, w, h=5):
        """A drift of mist as the ink painters drew it: flat bars with round ends, each slid a little along the last."""
        for dx, dy, k in ((0, 0, 1), (-.22, 1.15, .62), (.2, 2.1, .74)):
            a, r = w*k/2, h*.62
            self.poly([(x+dx*w+s*(a+r*math.sin(t*math.pi/8)), y+dy*h-s*r*math.cos(t*math.pi/8)) for s in (1, -1) for t in range(9)])

    def reeds(self, x, y, w, h, rnd):
        for i in range(int(w/2.6)):
            a = x+rnd.uniform(-.5, .5)*w
            t, k = h*rnd.uniform(.45, 1)*(1-1.2*abs(a-x)/w), rnd.uniform(-.12, .3)
            self.poly([(a-1, y+4), (a+k*t*.4-.5, y-t*.6), (a+k*t, y-t), (a+k*t*.4+.7, y-t*.6), (a+1, y+4)])
            if i % 4 == 0:
                self.line([(a+k*t*.45, y-t*.66), (a+k*t*.8, y-t*.95)], 2.4)

    def banner(self, x, y, h, w, rnd, side=1):
        """A war banner on a tall pole, its foot torn."""
        self.line([(x, y+6), (x, y-h)], 2.2)
        self.line([(x-side*3, y-h*.96), (x+side*(w+3), y-h*.97)], 1.8)
        foot = [(x+side*(2+w*i/6), y-h*(.36 if i % 2 else .22)-rnd.uniform(0, h*.12)) for i in range(7)]
        self.poly([(x+side*2, y-h*.95), (x+side*(2+w), y-h*.955)]+foot[::-1])

    def charm(self, x, y, h):
        """A folded paper charm hanging from a rope."""
        w = h*.3
        self.poly([(x-w*.4, y), (x+w*.6, y), (x+w*.2, y+h*.36), (x+w*.9, y+h*.36), (x+w*.3, y+h*.7), (x+w, y+h*.7), (x, y+h), (x+w*.1, y+h*.72),
                   (x-w*.6, y+h*.72), (x, y+h*.38), (x-w*.7, y+h*.38)])

    def rope(self, a, b, sag, w, charms=0, paper=None):
        pts = [(a[0]+(b[0]-a[0])*i/12, a[1]+(b[1]-a[1])*i/12+sag*4*(i/12)*(1-i/12)) for i in range(13)]
        self.line(pts, w)
        for i in range(charms):
            x, y = pts[round((i+1)*12/(charms+1))]
            (paper or self).charm(x, y, w*4.6)

    def menhir(self, x, y, w, h, rnd, paper=None):
        """A sealing stone: a leaning slab with a rope about its middle and charms on the rope."""
        k = rnd.uniform(-.1, .1)
        self.poly([(x-w*.5, y+6), (x-w*.52, y-h*.4), (x-w*.36+k*w, y-h*.86), (x-w*.1+k*w, y-h), (x+w*.24+k*w, y-h*.93), (x+w*.44, y-h*.55), (x+w*.5, y+6)])
        if paper:
            paper.rope((x-w*.53, y-h*.6), (x+w*.46, y-h*.63), h*.05, max(1.6, w*.07), 3 if w > 20 else 2)

    def farm(self, x, y, w):
        """A farmhouse under a steep thatch."""
        self.poly([(x-w*.72, y-w*.4), (x+w*.72, y-w*.4), (x+w*.72, y+8), (x-w*.72, y+8)])
        self.poly([(x-w, y-w*.3), (x-w*.86, y-w*.44), (x-w*.4, y-w*1.02), (x-w*.46, y-w*1.12), (x+w*.46, y-w*1.12), (x+w*.4, y-w*1.02), (x+w*.86, y-w*.44), (x+w, y-w*.3)])

    def base(self, x, y, w, h, top=.62, to=1.0):
        """The stone foot of a castle, its sides swept out to the ground; `to` under 1: that much of the right side has fallen."""
        side = [(w*(top+(1-top)*(1-i/8)**2.2), h*i/8) for i in range(9)]
        right = [(x+a, y-b) for a, b in side if b <= h*to]
        self.poly([(x-a, y-b) for a, b in side]+([] if to == 1 else [(x+w*.1, y-h), (x+w*.2, y-h*.93), (x+w*.34, y-h*.95), (x+w*.42, y-h*to*1.04)])+right[::-1]+[(x+w, y+20), (x-w, y+20)])

    def keep(self, x, y, w, floors=3, lit=None, broken=False):
        """A castle's keep on its stone foot: roofs one above another, a gable in the middle one, fish on the ridge."""
        self.base(x, y, w*1.35, w*.8, .66)
        y -= w*.8
        for i in range(floors):
            k = 1-.23*i
            if broken and i == floors-1:
                self.poly([(x-w*.6*k, y+1), (x-w*.6*k, y-w*.42), (x-w*.36*k, y-w*.36), (x-w*.2*k, y-w*.62), (x-w*.12*k, y-w*.3), (x+w*.2*k, y-w*.24), (x+w*.34*k, y-w*.4), (x+w*.6*k, y-w*.1), (x+w*.6*k, y+1)])
                for a, b in ((-.52, .78), (-.22, .92), (.5, .55)):
                    self.line([(x+a*w*k, y), (x+a*w*k, y-w*b*.8)], w*.05)
                return
            self.poly([(x-w*.68*k, y-w*.44), (x+w*.68*k, y-w*.44), (x+w*.68*k, y+1), (x-w*.68*k, y+1)])
            if lit:
                for j in range(-1, 2):
                    lit.poly([(x+j*w*.36*k+a, y-w*b) for a, b in ((-w*.06, .1), (w*.06, .1), (w*.06, .26), (-w*.06, .26))])
            self.roof(x, y-w*.4, w*k*.98, w*.3)
            y -= w*.62
        for s in (-1, 1):
            r = w*(1-.23*(floors-1))*.27
            self.poly([(x+s*r, y-w*.08), (x+s*r*1.35, y-w*.32), (x+s*r*.75, y-w*.1)])

    def stilts(self, x, y, w, h, tile=True, lit=None):
        """A hut on posts over the water (or the drop)."""
        for i in range(5):
            self.line([(x+(i/4-.5)*w*1.5, y), (x+(i/4-.5)*w*1.4, y-h)], w*.055)
        self.line([(x-w*.74, y-h*.2), (x-w*.2, y-h*.9)], w*.04)
        self.line([(x+w*.74, y-h*.2), (x+w*.2, y-h*.9)], w*.04)
        self.poly([(x-w*.95, y-h), (x+w*.95, y-h), (x+w*.95, y-h+w*.09), (x-w*.95, y-h+w*.09)])
        self.poly([(x-w*.6, y-h-w*.5), (x+w*.6, y-h-w*.5), (x+w*.6, y-h), (x-w*.6, y-h)])
        if lit:
            lit.poly([(x+a*w, y-h-b*w) for a, b in ((-.1, .1), (.14, .1), (.14, .36), (-.1, .36))])
        if tile:
            self.roof(x, y-h-w*.44, w, w*.46)
        else:
            self.poly([(x+a*w, y-h-b*w) for a, b in ((-1, .3), (-.78, .55), (-.34, 1.08), (-.4, 1.18), (.4, 1.18), (.34, 1.08), (.78, .55), (1, .3))])

    def boat(self, x, y, w, lit, side=1):
        """A flat boat with a lantern on its pole and a boatman."""
        s = side
        self.poly([(x-w*.56, y-w*.13), (x-w*.4, y-w*.04), (x+w*.38, y-w*.04), (x+w*.6, y-w*.17), (x+w*.44, y+w*.06), (x-w*.42, y+w*.06)])
        self.line([(x+s*w*.32, y), (x+s*w*.34, y-w*.56), (x+s*w*.46, y-w*.56)], w*.025)
        lit.oval(x+s*w*.46, y-w*.45, w*.055, w*.08)
        self.poly([(x-s*w*.24+a*w, y-b*w) for a, b in ((-.08, 0), (-.06, .24), (0, .3), (.06, .24), (.08, 0))])
        self.poly([(x-s*w*.24+a*w, y-b*w) for a, b in ((-.12, .29), (0, .4), (.12, .29))])
        self.line([(x-s*w*.17, y-w*.2), (x-s*w*.6, y+w*.12)], w*.025)

    def crane(self, x, y, w, up=1, side=1):
        """A crane in flight: long neck, long legs, wings up or down."""
        p = lambda q: self.poly([(x+side*a*w, y-b*w) for a, b in q])
        p(((-.24, .02), (-.05, .07), (.16, .05), (.34, .12), (.5, .1), (.36, .07), (.18, -.01), (-.04, -.05)))
        p(((-.2, .02), (-.52, -.02), (-.52, -.035), (-.2, -.02)))
        p(((.1, .04), (.02, .2*up), (-.16, .44*up), (-.34, .52*up), (-.26, .4*up), (-.28, .34*up), (-.2, .28*up), (-.2, .2*up), (-.12, .14*up), (-.12, .02)))
        p(((.12, .04), (.16, .18*up), (.1, .36*up), (.0, .46*up), (.0, .3*up), (-.04, .04)))

    def kite(self, x, y, r, tail):
        self.poly([(x, y-r), (x+r*.72, y-r*.1), (x+r*.1, y+r*1.1), (x-r*.72, y+r*.1)])
        pts = [(x+r*.1+math.sin(i*.9)*r*.35-i*r*.18, y+r+i*tail/9) for i in range(10)]
        self.line(pts, r*.12)
        for i in (3, 6, 9):
            a, b = pts[i]
            self.poly([(a-r*.3, b-r*.14), (a+r*.3, b+r*.14), (a+r*.3, b-r*.14), (a-r*.3, b+r*.14)])

    def stack(self, x, y, w, h, rnd, seam):
        """A balancing rock: flat beds of grit one on another, each run out to its own side over a foot worn thin; `seam` marks the beds."""
        rows = ((.0, .16, 1.0, 0), (.16, .13, .66, .02), (.29, .1, .46, -.03), (.39, .15, .86, .09), (.54, .17, 1.1, -.07), (.71, .1, .74, .04), (.81, .19, .92, .1))
        side = rnd.choice((-1, 1))
        for i, (up, t, k, d) in enumerate(rows):
            k, d = w*k*rnd.uniform(.92, 1.08)/2, side*d*w*1.6
            a, b = y-up*h, y-(up+t)*h
            l, r = rnd.uniform(.78, .98), rnd.uniform(.78, .98)
            self.poly([(x+d-k*l, a+2), (x+d-k, a-t*h*.35), (x+d-k*.97, b+t*h*.2), (x+d-k*.8, b-1), (x+d+k*.84, b-1), (x+d+k, b+t*h*.28), (x+d+k*.95, a-t*h*.3), (x+d+k*r, a+2)])
            if i > 2:
                seam.poly([(x+d-k*.86, a-t*h*.42), (x+d+k*.5, a-t*h*.5), (x+d+k*.56, a-t*h*.42), (x+d-k*.7, a-t*h*.33)])
        self.poly([(x-w*.8, y+12), (x-w*.4, y-h*.1), (x+w*.4, y-h*.1), (x+w*.8, y+12)])
        return y-h

    def shrine(self, x, y, w):
        self.poly([(x-w*.55, y-w*.6), (x+w*.55, y-w*.6), (x+w*.55, y), (x-w*.55, y)])
        self.poly([(x-w*.8, y-w*.1), (x+w*.8, y-w*.1), (x+w*.8, y+2), (x-w*.8, y+2)])
        self.roof(x, y-w*.55, w, w*.5)

    def bridge(self, a, b, sag):
        """A rope bridge: the walk, the hand rope and the cords between."""
        for up, w in ((0, 2.4), (9, 1)):
            self.rope((a[0], a[1]-up), (b[0], b[1]-up), sag, w)
        for i in range(1, 12):
            t = i/12
            x, y = a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t+sag*4*t*(1-t)
            self.line([(x, y), (x, y-9)], .8)
        for x, y in (a, b):
            self.line([(x, y+3), (x, y-13)], 2.4)

    def stair(self, x, y, w, h, flights):
        """Timber scaffolding with stairs that turn back and forth up it."""
        for i in range(flights+1):
            v = y-h*i/flights
            self.line([(x-w*.56, v), (x+w*.56, v)], 2)
            if i < flights:
                a, b = (x-w*.4, x+w*.4) if i % 2 else (x+w*.4, x-w*.4)
                self.line([(a, v), (b, v-h/flights)], 2.6)
        for a in (-.5, 0, .5):
            self.line([(x+a*w, y+6), (x+a*w, y-h-5)], 1.8)


def bank(img, rnd, x, y, w, h, tones):
    """A drawn heap of cloud, flat beneath: the lit heap, then the same heap lower and to the right in each darker tone."""
    n, balls = 26, []
    for i in range(n):
        t = (i+rnd.uniform(.1, .9))/n
        up = (1-abs(2*t-1)**1.7)*rnd.uniform(.35, 1)
        balls.append((x+(t-.5)*w, y-h*up*.78, h*(.12+.2*up)*rnd.uniform(.75, 1.2)))
    whole = None
    for i, tone in enumerate(tones):
        m = Image.new("L", img.size)
        d = ImageDraw.Draw(m)
        for cx, cy, r in balls:
            cx, cy, r = cx+i*h*.06, cy+i*h*.19, r*(1-.13*i)
            d.ellipse([(cx-r*1.35)*S, (cy-r)*S, (cx+r*1.35)*S, (cy+r)*S], fill=255)
            d.rectangle([(cx-r*1.1)*S, cy*S, (cx+r*1.1)*S, max(cy, y)*S], fill=255)
        d.rectangle([0, y*S, W*S, H*S], fill=0)
        for cx, cy, r in balls[::3]:
            d.ellipse([(cx-r*2.6)*S, (y-3)*S, (cx+r*2.6)*S, (y+3)*S], fill=255)
        whole = m if whole is None else ImageChops.multiply(m, whole)
        img.paste((tone, tone, tone), (0, 0), whole)


def swirl(img, rnd, cuts, eyes, long=3.2, size=150):
    """Cloud drawn out along the wind and wound about its eyes (x, y, reach, turns), in flat tones: `cuts` is (level, tone)."""
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    for ex, ey, r, turn in eyes:
        dx, dy = x-ex, (y-ey)*1.5
        a = turn*2*math.pi*np.exp(-(dx*dx+dy*dy)/(r*r))
        x, y = ex+dx*np.cos(a)-dy*np.sin(a), ey+(dx*np.sin(a)+dy*np.cos(a))/1.5
    f = 0
    for i in range(4):
        k, gw, gh = 2**i, 64, 64
        g = np.array([[rnd.random() for _ in range(gw)] for _ in range(gh)], np.float32)
        u, v = x*k/(size*long)+20, y*k/size+20
        a, b = np.floor(u).astype(int), np.floor(v).astype(int)
        s, t = u-a, v-b
        s, t = s*s*(3-2*s), t*t*(3-2*t)
        q = lambda p, o: g[(b+o) % gh, (a+p) % gw]
        f = f+((q(0, 0)*(1-s)+q(1, 0)*s)*(1-t)+(q(0, 1)*(1-s)+q(1, 1)*s)*t)*.5**i/1.875
    big = Image.fromarray(np.asarray(f, np.float32)).resize(img.size, Image.BICUBIC)
    for level, tone in cuts:
        img.paste((tone, tone, tone), (0, 0), big.point(lambda v: v*2e5-level*2e5).convert("L"))


def flat(tone):
    return Image.new("RGB", (W*S, H*S), (tone, tone, tone))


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
    """The Strid Woods: wooded hills folding down to the river in mist, the priory as a temple hall over the river's
    fall, a rope bridge, a pagoda on the far ridge and a road gate (redrawn 30 Dec 2026: it had a church window)."""
    far = Layer(img, 0x62)
    far.poly([(0, 286), (120, 244), (230, 268), (330, 222), (420, 250), (540, 276), (660, 230), (780, 262), (880, 238), (1024, 280), (1024, H), (0, H)])
    far.pagoda(336, 226, 22, 3)
    for tone, y, n, lo, hi in ((0x4C, 300, 52, 30, 62), (0x36, 322, 36, 60, 110)):
        t = Layer(img, tone)
        t.ground(y, 7, rnd)
        for i in range(n):
            x = (i+rnd.uniform(.1, .9))*W/n
            if tone != 0x36 or not 545 < x < 805:
                t.cedar(x, y+8, rnd.uniform(lo, hi), rnd)
        if tone == 0x36:
            # The Strid itself: the river drops through a cleft between two worn cliffs, a rope bridge over it, the priory's
            # hall with its tiled roofs on the near lip and its bell under a roof of its own on the far one.
            t.ridge([(548, 332), (556, 300), (578, 284), (600, 280), (652, 280), (668, 286), (674, 334)], 1.5, rnd, 345)
            t.ridge([(706, 334), (712, 290), (724, 283), (764, 284), (786, 300), (800, 332)], 1.5, rnd, 345)
            fall = Layer(img, 0xB0)
            fall.poly([(676, 298), (704, 298), (707, 340), (673, 340)])
            for x in (682, 690, 698):
                t.line([(x, 304), (x-1, 332)], 1.2)
            t.bridge((664, 284), (716, 286), 7)
            x, y0 = 612, 282
            t.poly([(x-34, y0-6), (x+34, y0-6), (x+38, y0+4), (x-38, y0+4)])
            t.poly([(x-24, y0-28), (x+24, y0-28), (x+24, y0), (x-24, y0)])
            t.roof(x, y0-26, 46, 17)
            t.poly([(x-15, y0-52), (x+15, y0-52), (x+15, y0-36), (x-15, y0-36)])
            t.roof(x, y0-50, 31, 17)
            lit = Layer(img, 0xA6)
            for k in (-15, -5, 5, 15):
                lit.poly([(x+k-3, y0-20), (x+k+3, y0-20), (x+k+3, y0-7), (x+k-3, y0-7)])
            t.shrine(748, 285, 17)
            t.pine(778, 296, 40, 1)
            fall.mist(690, 336, 120, 4)
    near = Layer(img, 0x0E)
    near.ground(360, 3, rnd)
    near.gate(250, 360, 58)
    near.pine(96, 364, 150, 1)
    near.pine(820, 364, 176, -1)
    near.pine(470, 366, 92, -1)
    for x in (4, 930, 1012):
        near.cedar(x, 372, rnd.uniform(210, 260), rnd)


def ashlands(img, rnd):
    """The haunted waste: a smoking cone and basalt crags, gates going up a ridge, sealing stones roped together, a giant's
    sword, torn war banners, and the sky wound up in eyes of cloud."""
    swirl(img, rnd, ((.4, 0x5E), (.48, 0x48), (.56, 0x34), (.64, 0x24)), ((560, 40, 84, 1.0), (232, 84, 104, -1.1), (890, 100, 135, 1.2)), 2.4, 120)
    Layer(img, 0x72).oval(20, 180, 112, 96)  # open sky at the edge: a cloud there makes a face with its mirrored copy
    glow = Layer(img, 0x8E)
    glow.ridge([(0, 262), (180, 246), (400, 258), (560, 238), (760, 240), (1024, 256)], 7, rnd)
    far = Layer(img, 0x58)
    far.ridge([(0, 292), (60, 262), (130, 278), (200, 240), (232, 270), (330, 284), (470, 266), (520, 280), (1024, 280)], 9, rnd)
    far.ridge([(560, 300), (640, 250), (700, 196), (722, 176), (734, 182), (752, 180), (764, 174), (790, 200), (850, 252), (940, 296)], 5, rnd)
    for x, y, r in ((744, 168, 10), (752, 150, 13), (766, 130, 16), (788, 110, 19), (816, 94, 22)):
        glow.oval(x, y, r*1.3, r*.8)
    glow.mist(690, 262, 200, 5)
    a = Layer(img, 0x3E)
    x = 20
    for h in (40, 62, 88, 104, 96, 70, 50, 58, 30):  # basalt
        w = rnd.uniform(10, 15)
        a.poly([(x, H), (x, 312-h), (x+w*.3, 306-h), (x+w-1.2, 309-h), (x+w-1.2, H)])
        x += w
    top = [(300, 322), (380, 300), (470, 276), (540, 262), (600, 272), (660, 300), (760, 318), (1024, 312)]
    a.ridge([(0, 316)]+top, 3, rnd)
    for x, y, h, k in ((356, 309, 26, -.1), (392, 299, 25, .06), (424, 290, 24, -.05), (455, 282, 22, .12), (484, 274, 21, -.08), (512, 268, 20, .05)):
        a.lean = (x, y, k)
        a.gate(x, y, h*1.15)
    a.lean = None
    a.shrine(545, 263, 13)
    glow.mist(420, 326, 260, 4)
    b, paper = Layer(img, 0x20), Layer(img, 0xB4)
    b.ground(338, 5, rnd)
    for x, w, h in ((610, 34, 84), (688, 26, 60), (752, 38, 98)):
        b.menhir(x, 340, w, h, rnd, paper)
    paper.rope((628, 290), (676, 304), 9, 1.6, 2)
    paper.rope((702, 304), (733, 284), 8, 1.6, 1)
    for x, h, w, s in ((132, 100, 20, 1), (166, 80, 16, 1), (880, 96, 19, -1), (930, 122, 22, -1), (958, 78, 15, -1)):
        b.lean = (x, 342, rnd.uniform(-.09, .09))
        b.banner(x, 342, h, w, rnd, s)
    # The sword: a long plain blade, a round guard and a bound grip, leaning.
    x = 246
    b.lean = (x, 350, .16)
    b.poly([(x-7, 350), (x-6, 262), (x-4, 226), (x+5, 226), (x+4, 262), (x+5, 350)])
    b.oval(x+.5, 224, 15, 4)
    b.poly([(x-4, 222), (x-5.5, 176), (x+4.5, 175), (x+4, 222)])
    e = Layer(img, 0x66)
    e.lean = b.lean
    e.poly([(x+2, 348), (x+1.4, 262), (x+2.6, 230), (x+4, 230), (x+3.4, 262), (x+4.4, 348)])
    for i in range(5):
        e.poly([(x-.4, 182+i*8.4), (x+2.4, 185+i*8.4), (x-.4, 188+i*8.4), (x-3.2, 185+i*8.4)])
    b.lean = None
    near = Layer(img, 0x0C)
    near.ridge([(0, 360), (120, 350), (260, 366), (420, 356), (560, 366), (800, 358), (900, 364), (1024, 354)], 5, rnd)
    near.pine(470, 366, 92, 1)
    for x, h in ((330, 24), (345, 38), (357, 20), (846, 30), (862, 46), (873, 26)):
        near.poly([(x-7, 370), (x-1, 360-h), (x+3, 362-h*.9), (x+8, 370)])


def marsh(img, rnd):
    """The lagoon: huts on stilts, a road gate standing in the water with its likeness under it, islets with bent pines,
    boats with lanterns, reeds, herons over the mist."""
    swirl(img, rnd, ((.52, 0x8E), (.62, 0xA8)), (), 5, 90)
    far = Layer(img, 0x5C)
    far.hills([(0, 250), (90, 232), (240, 272), (420, 276), (560, 240), (650, 222), (780, 262), (900, 244), (1024, 256)])
    mid = Layer(img, 0x4A)
    mid.hills([(0, 284), (130, 270), (260, 290), (420, 292), (600, 278), (740, 288), (880, 266), (1024, 282)])
    for i in range(34):
        x = rnd.choice((rnd.uniform(60, 200), rnd.uniform(560, 660), rnd.uniform(820, 960)))
        mid.cedar(x, 292, rnd.uniform(18, 36), rnd)
    mist = Layer(img, 0x9A)
    for x, y, w in ((180, 268, 240), (520, 262, 170), (770, 272, 260)):
        mist.mist(x, y, w, 5)
    water, glint = Layer(img, 0x70), Layer(img, 0xAC)
    water.poly([(0, 300), (W, 300), (W, H), (0, H)])
    glint.poly([(0, 299), (W, 299), (W, 301.5), (0, 301.5)])
    for i in range(26):
        x, y = rnd.uniform(0, W), 304+rnd.random()**1.5*50
        w = rnd.uniform(14, 60)
        glint.poly([(x-w, y), (x, y-.9), (x+w, y), (x, y+.9)])
    a, dim, lit = Layer(img, 0x34), Layer(img, 0x58), Layer(img, 0xE6)
    # The gate, and its likeness: the same shape upside down, broken by the water.
    x, y, h = 366, 318, 74
    dim.poly([(x-h*.45, y), (x-h*.36, y+44), (x-h*.28, y+44), (x-h*.35, y)])
    dim.poly([(x+h*.35, y), (x+h*.28, y+44), (x+h*.36, y+44), (x+h*.45, y)])
    dim.poly([(x-h*.5, y+34), (x+h*.5, y+34), (x+h*.5, y+39), (x-h*.5, y+39)])
    for v in (8, 17, 25, 31):
        water.poly([(x-60, y+v), (x+60, y+v+1), (x+60, y+v+3), (x-60, y+v+2)])
    a.gate(x, y-6, h)
    for s in (-1, 1):
        a.poly([(x+s*h*.62, y+3), (x+s*h*.57, y-h*.3), (x+s*h*.62, y-h*.3), (x+s*h*.68, y+3)])
        a.line([(x+s*h*.4, y-h*.2), (x+s*h*.64, y-h*.2)], 2.6)
    for x, y, w, h, tile in ((560, 322, 25, 24, False), (622, 326, 32, 30, True), (690, 320, 22, 20, False)):
        for i in range(3):
            dim.poly([(x-w*.8, y+4+i*6), (x+w*.8, y+4+i*6), (x+w*.7, y+7+i*6), (x-w*.7, y+7+i*6)])
        a.stilts(x, y, w, h, tile, lit)
    a.rope((586, 298), (594, 296), 1, 2.4)
    a.rope((652, 296), (670, 300), 1, 2.4)
    for x, w, h, k in ((840, 62, 80, -1), (150, 50, 62, 1)):  # islets
        a.poly([(x-w, 327), (x-w*.6, 318), (x-w*.1, 314), (x+w*.5, 317), (x+w, 327), (x+w*.4, 330), (x-w*.5, 330)])
        a.pine(x, 318, h, k)
    b = Layer(img, 0x1C)
    b.boat(476, 342, 54, lit)
    b.boat(752, 338, 42, lit, -1)
    b.crane(494, 176, 46, 1)
    b.crane(560, 152, 34, -1)
    b.crane(866, 192, 30, 1, -1)
    near = Layer(img, 0x0C)
    near.ground(366, 2.5, rnd)
    for x, w, h in ((36, 90, 74), (112, 40, 44), (268, 60, 52), (600, 44, 36), (676, 80, 62), (930, 120, 80), (1010, 40, 56)):
        near.reeds(x, 368, w, h, rnd)


def meadow(img, rnd):
    """The Pale Acres and the dale: a snow-capped mountain far off, a castle on its hill, fold after fold of land in mist,
    terraces of paddy, farmsteads, cedars in rows, kites and cranes."""
    bank(img, rnd, 130, 226, 330, 104, (0xDC, 0xBE, 0xA6))
    bank(img, rnd, 470, 214, 240, 64, (0xDC, 0xBE, 0xA6))
    bank(img, rnd, 960, 222, 300, 126, (0xDC, 0xBE, 0xA6))
    mount, snow = Layer(img, 0x70), Layer(img, 0xEC)
    line = [(520, 270), (600, 236), (660, 192), (700, 148), (716, 134), (728, 138), (742, 133), (758, 146), (800, 190), (866, 236), (960, 270)]
    mount.poly(line)
    snow.poly([(660, 192), (700, 148), (716, 134), (728, 138), (742, 133), (758, 146), (800, 190), (792, 187), (784, 192), (772, 172), (766, 176), (770, 200), (756, 184),
               (748, 188), (744, 170), (736, 186), (731, 214), (722, 190), (716, 194), (712, 172), (702, 182), (696, 202), (688, 186), (672, 194), (668, 190)])
    far = Layer(img, 0x80)
    far.mist(640, 246, 230, 6)
    far.mist(850, 250, 170, 6)
    a = Layer(img, 0x57)
    at = a.hills([(0, 268), (110, 246), (230, 272), (330, 258), (440, 226), (500, 226), (590, 268), (740, 274), (880, 252), (1024, 270)])
    a.keep(470, 229, 23, 3)
    for x in (418, 428, 505, 517, 531, 542):
        a.cedar(x, at(x)+4, rnd.uniform(16, 26), rnd)
    pale = Layer(img, 0x96)
    pale.mist(300, 272, 250, 5)
    pale.mist(800, 274, 300, 5)
    b = Layer(img, 0x3C)
    at = b.hills([(0, 286), (90, 294), (210, 300), (330, 288), (470, 306), (610, 298), (730, 286), (850, 300), (1024, 290)])
    for x0, n in ((40, 9), (560, 7), (900, 10)):  # cedars planted in rows along the fields' edges
        for i in range(n):
            x = x0+i*rnd.uniform(9.5, 11)
            b.cedar(x, at(x)+4, rnd.uniform(26, 44), rnd)
    b.pagoda(196, 300, 20, 3)
    c, lit, wet = Layer(img, 0x22), Layer(img, 0xE6), Layer(img, 0x7E)
    ct = [(0, 326), (120, 330), (260, 318), (420, 334), (560, 330), (700, 306), (800, 304), (930, 326), (1024, 322)]
    at = c.hills(ct)
    for j in range(5):  # terraces: pools that step down the hill, parted by banks
        y0, x0, x1 = 311+j*8.4, 690-j*13, 806+j*15
        x = x0
        while x < x1-10:
            e = min(x1, x+rnd.uniform(48, 130))
            bow = lambda u: y0+7*((u-(x0+x1)/2)/(x1-x0)*2)**2
            wet.poly([(x+1, bow(x)+2), (x+5, bow(x+5)), (e-6, bow(e-6)), (e-2, bow(e)+1.6), (e-6, bow(e-6)+4.4), ((x+e)/2, bow((x+e)/2)+5), (x+6, bow(x+6)+4.4)])
            x = e+2
    for x, w in ((272, 23), (322, 17), (610, 19), (884, 24)):
        c.farm(x, at(x)+2, w)
        lit.poly([(x-3, at(x)-1), (x+3, at(x)-1), (x+3, at(x)-6), (x-3, at(x)-6)])
    c.pine(236, 324, 48, -1)
    near = Layer(img, 0x0C)
    near.ground(364, 3, rnd)
    near.pine(500, 366, 104, 1)
    near.farm(98, 364, 34)
    near.cedar(48, 368, 92, rnd)
    near.cedar(150, 368, 74, rnd)
    near.gate(866, 364, 38)
    near.cedar(980, 368, 100, rnd)
    k = Layer(img, 0x2A)
    k.kite(604, 128, 13, 46)
    k.kite(216, 150, 9, 34)
    for x, y, w, up in ((840, 128, 30, 1), (876, 144, 24, -1), (902, 124, 20, 1)):
        k.crane(x, y, w, up, -1)


def quarry(img, rnd):
    """The cut cliffs: stepped rock, a temple on timber stilts against it, stairs on scaffolding, a guardian half carved out of the
    face, a fall of water, smelters with tiled roofs, pines on the ledges."""
    bank(img, rnd, 250, 214, 360, 120, (0xD6, 0xBA, 0xA2))
    bank(img, rnd, 660, 190, 220, 70, (0xD6, 0xBA, 0xA2))
    far = Layer(img, 0x74)
    far.ridge([(440, 290), (470, 232), (508, 228), (516, 204), (560, 200), (572, 226), (610, 232), (640, 258), (700, 262), (760, 300)], 4, rnd)
    Layer(img, 0x98).mist(590, 262, 200, 6)
    def cliff(l, steps, rnd):
        pts = []
        for (x, y), (x1, _) in zip(steps, steps[1:]):
            pts += [(x+rnd.uniform(-2, 2), y+rnd.uniform(-2, 2)), ((x+x1)/2, y+rnd.uniform(-3, 2)), (x1-rnd.uniform(1, 5), y+rnd.uniform(-1, 3))]
        l.poly([(steps[0][0], H)]+pts+[(steps[-1][0], H)])
    a, seam, rim = Layer(img, 0x58), Layer(img, 0x44), Layer(img, 0x86)
    left = [(-5, 178), (44, 160), (104, 176), (134, 206), (188, 214), (214, 248), (262, 262), (322, 286), (420, 300), (520, 310), (620, 300)]
    right = [(600, 300), (650, 262), (690, 222), (724, 172), (850, 166), (900, 196), (946, 186), (1030, 200)]
    for steps in (left, right):
        cliff(a, steps, rnd)
        for (x, y), (x1, _) in zip(steps, steps[1:]):
            rim.poly([(x+3, y+3), (x1-6, y+4), (x1-9, y+6), (x+5, y+5.5)])
            for i in range(int((x1-x)/17)):
                u = x+8+i*17+rnd.uniform(-5, 5)
                v = y+rnd.uniform(14, 60)
                if not 715 < u < 850:
                    seam.poly([(u-1, v), (u+1, v-2), (u+rnd.uniform(-2, 2), v+rnd.uniform(18, 50))])
    # The guardian: seated in a niche cut round it, the left arm and knee still in the rock.
    niche, body, line = Layer(img, 0x7A), Layer(img, 0x4C), Layer(img, 0x30)
    x, y = 784, 312
    niche.poly([(x-52, y+8), (x-54, y-74), (x-40, y-116), (x-14, y-130), (x+20, y-128), (x+34, y-112), (x+38, y+8)])
    body.poly([(x-58, y+10), (x-54, y-8), (x-36, y-20), (x-34, y-52), (x-26, y-66), (x-9, y-72), (x+9, y-72), (x+26, y-66), (x+35, y-50), (x+37, y-20), (x+56, y-6), (x+58, y+10)])
    body.oval(x, y-88, 16, 19)
    body.oval(x, y-108, 7, 6)
    for s in (-1, 1):
        body.poly([(x+s*15, y-98), (x+s*20, y-94), (x+s*19, y-74), (x+s*14, y-76)])
        line.poly([(x+s*3, y-90), (x+s*12, y-92), (x+s*11, y-89.6), (x+s*4, y-88)])
        line.poly([(x+s*9, y-72), (x+s*1, y-40), (x-s*1, y-40), (x+s*7, y-72)])
    line.poly([(x-5, y-79), (x+5, y-79), (x+3, y-77.4), (x-3, y-77.4)])
    line.poly([(x-14, y-24), (x, y-34), (x+14, y-24), (x+10, y-18), (x-10, y-18)])
    line.poly([(x-50, y-4), (x, y-12), (x+50, y-4), (x, y-8.5)])
    a.poly([(x+22, y+20), (x+26, y-20), (x+31, y-26), (x+27, y-46), (x+34, y-56), (x+30, y-80), (x+42, y-122), (x+70, y-120), (x+74, y+20)])
    a.stair(x-62, y+2, 24, 104, 5)
    Layer(img, 0x2C).stair(x-62, y+2, 24, 104, 5)
    # The temple over the drop.
    b, lit = Layer(img, 0x2A), Layer(img, 0xE6)
    for i in range(7):
        b.line([(128+i*13, 312), (130+i*12.4, 236)], 2.6)
    for v in (252, 270, 289):
        b.line([(126, v), (212, v)], 2)
    b.poly([(116, 232), (220, 232), (220, 237), (116, 237)])
    b.line([(118, 224), (218, 224)], 1.4)
    for i in range(9):
        b.line([(118+i*12.5, 232), (118+i*12.5, 223)], 1.4)
    b.poly([(132, 204), (200, 204), (200, 233), (132, 233)])
    b.roof(166, 206, 52, 24)
    b.poly([(146, 170), (186, 170), (186, 186), (146, 186)])
    b.roof(166, 173, 33, 18)
    for u in (146, 162, 178):
        lit.poly([(u, 215), (u+8, 215), (u+8, 230), (u, 230)])
    fall = Layer(img, 0xD0)  # the water: half of it, at the edge, where the mirrored copy makes it whole
    fall.poly([(W, 204), (1001, 204), (999, 250), (995, 300), (991, 326), (W, 326)])
    for u, v, h in ((1005, 218, 66), (1011, 240, 70)):
        seam.poly([(u, v), (u+1.6, v), (u-1, v+h)])
    b.ground(326, 4, rnd)
    Layer(img, 0x98).mist(1016, 322, 110, 5)
    for u, v, h, k in ((66, 162, 42, 1), (240, 252, 36, 1), (872, 176, 34, 1), (938, 190, 46, -1), (664, 264, 30, 1), (20, 180, 30, 1)):
        b.pine(u, v, h, k)
    puff = Layer(img, 0x8C)
    c = Layer(img, 0x16)
    for u, w, h in ((388, 40, 22), (456, 30, 34), (560, 36, 18)):
        c.poly([(u+w*.3, 340), (u+w*.34, 340-h-w*1.25), (u+w*.62, 340-h-w*1.25), (u+w*.66, 340)])
        for i in range(6):
            puff.oval(u+w*.5+i*i*1.5+3*math.sin(i*2), 334-h-w*1.25-i*11, 5+i*2.6, 4+i*1.6)
        c.house(u, 344, w, h)
        lit.poly([(u-6, 336), (u+2, 336), (u+2, 344-h*.7), (u-6, 344-h*.7)])
    near = Layer(img, 0x0C)
    near.ridge([(0, 352), (90, 360), (230, 350), (300, 366), (500, 362), (640, 366), (700, 350), (840, 362), (1024, 350)], 4, rnd)
    near.pine(268, 362, 96, 1)
    near.pine(690, 356, 74, -1)


def ruins(img, rnd):
    """The fallen castle: great swept stone feet with broken keeps on them, a leaning pagoda, breached walls with their
    tiles gone, ivy, pines grown out of the stones, banners left flying."""
    swirl(img, rnd, ((.5, 0x90), (.58, 0xAA), (.67, 0xC6)), ((840, 130, 130, .5),), 2.6, 130)
    Layer(img, 0x98).mist(700, 236, 420, 9)
    Layer(img, 0x98).mist(60, 226, 300, 7)
    far = Layer(img, 0x57)
    at = far.hills([(0, 262), (120, 238), (260, 268), (380, 272), (520, 244), (640, 262), (800, 240), (930, 258), (1024, 246)])
    far.keep(524, 248, 21, 3)
    for x in (100, 112, 126, 138, 490, 560, 572, 800, 812, 826):
        far.cedar(x, at(x)+4, rnd.uniform(18, 30), rnd)
    Layer(img, 0xA2).mist(430, 270, 260, 5)
    Layer(img, 0xA2).mist(850, 268, 200, 5)
    a, seam, ivy = Layer(img, 0x44), Layer(img, 0x58), Layer(img, 0x26)
    a.ground(312, 4, rnd)
    def stones(x, y, w, h):
        """The courses of a stone foot, a few of them picked out."""
        for i in range(int(w*h/150)):
            v = rnd.uniform(.08, .9)
            u = x+rnd.uniform(-.9, .55)*w*(.64+.36*(1-v)**2.2)
            k = rnd.uniform(4, 8)
            seam.poly([(u-k, y-v*h), (u+k, y-v*h-1), (u+k+1, y-v*h+.6), (u-k+1, y-v*h+1.4)])
    a.base(196, 316, 128, 84, .64)
    stones(196, 316, 128, 84)
    a.poly([(126, 234), (126, 206), (150, 204), (158, 190), (170, 196), (174, 212), (206, 208), (222, 218), (250, 214), (262, 234)])
    a.roof(150, 206, 34, 17)
    for x, h in ((192, 50), (212, 38), (236, 58), (254, 30)):  # posts of the storey that burnt
        a.line([(x, 236), (x+1, 236-h)], 3)
    a.line([(190, 194), (238, 186)], 2.6)
    a.base(720, 318, 104, 104, .6, .7)
    stones(720, 318, 96, 72)
    a.keep(700, 216, 36, 2, None, True)
    a.lean = (906, 322, .13)
    a.pagoda(906, 316, 32, 4)
    a.lean = None
    b, tone = Layer(img, 0x24), Layer(img, 0x3E)
    b.ground(338, 4, rnd)
    def wall(x, w, h, cut):
        """A length of plastered wall under its own little roof, broken off at one end."""
        e = x+w
        b.poly([(x, 344), (x, 338-h), (e-10, 338-h), (e-6, 338-h*.7), (e+cut*.4, 338-h*.6), (e+cut*.6, 338-h*.3), (e+cut, 344)])
        b.poly([(x-7, 340-h), (x-2, 333-h), (x+4, 328-h), (e-18, 328-h), (e-14, 334-h), (e-5, 336-h), (e-9, 340-h)])
        for i in range(int(w/20)):
            tone.oval(x+12+i*20, 338-h*.55, 2.6, 2.6)
    wall(306, 118, 26, 16)
    wall(470, 60, 25, 12)
    b.gate(588, 340, 52)
    wall(806, 70, 27, 18)
    b.poly([(560, 344), (566, 336), (580, 338), (590, 332), (604, 336), (612, 344)])
    for x, y, r in ((100, 262, 9), (112, 250, 12), (106, 276, 8), (280, 268, 8), (272, 256, 10), (640, 262, 9), (648, 250, 11), (652, 236, 8)):  # ivy
        ivy.cloud(x, y, r)
        ivy.poly([(x-3, y), (x+4, y), (x+1, y+r*2.8)])
    b.pine(250, 240, 62, 1)
    b.pine(778, 252, 52, 1)
    for x, h, w, s in ((444, 92, 17, 1), (466, 70, 14, 1), (642, 88, 17, -1)):
        b.lean = (x, 340, rnd.uniform(-.08, .1))
        b.banner(x, 340, h, w, rnd, s)
    b.lean = None
    near = Layer(img, 0x0C)
    near.ground(362, 3, rnd)
    near.base(1016, 366, 44, 30, .7)
    near.pine(985, 366, 84, -1)
    near.pine(50, 364, 128, 1)
    for x, w, h in ((130, 30, 16), (158, 20, 24), (352, 34, 20), (380, 22, 12), (690, 30, 24), (716, 24, 13), (846, 22, 14)):
        near.poly([(x-w*.5, 368), (x-w*.46, 362-h*.6), (x-w*.2, 362-h), (x+w*.36, 362-h*.9), (x+w*.5, 368)])


def moor(img, rnd):
    """The tops above Toffley and Howarth: long bare ridges going back into mist, standing stones roped together, one bent pine,
    gates stepping up to a shrine on a tor."""
    swirl(img, rnd, ((.5, 0x8A), (.61, 0xA4)), (), 6.5, 80)
    Layer(img, 0x5A).hills([(0, 252), (140, 236), (240, 262), (430, 270), (620, 264), (800, 246), (1024, 230)])
    mist = Layer(img, 0x9A)
    mist.mist(220, 262, 380, 6)
    mist.mist(860, 256, 300, 6)
    a = Layer(img, 0x4E)
    a.hills([(0, 280), (180, 272), (380, 286), (560, 270), (600, 262), (720, 256), (860, 276), (1024, 268)])
    # The tor: worn slabs on the hill's crown, the shrine on them, the gates going up from the left.
    a.ridge([(628, 262), (640, 240), (662, 236), (668, 218), (690, 212), (724, 212), (738, 220), (744, 238), (766, 242), (778, 264)], 2, rnd, 290)
    a.shrine(706, 213, 15)
    a.pine(744, 240, 30, 1)
    for x, y, h in ((474, 279, 26), (508, 275, 25), (538, 271, 23), (564, 267, 21), (587, 263, 20), (608, 259, 18), (626, 254, 17)):
        a.gate(x, y, h)
    mist.mist(560, 290, 420, 4.5)
    mist.mist(60, 288, 200, 4.5)
    b, paper = Layer(img, 0x32), Layer(img, 0xB4)
    at = b.hills([(0, 306), (150, 300), (300, 318), (470, 322), (680, 308), (830, 300), (1024, 312)])
    b.menhir(846, at(846)+3, 15, 40, rnd, paper)
    b.menhir(876, at(876)+3, 12, 28, rnd)
    b.menhir(918, at(918)+3, 17, 46, rnd, paper)
    b.menhir(66, at(66)+3, 14, 36, rnd)
    c = Layer(img, 0x1E)
    at = c.hills([(0, 336), (120, 330), (270, 334), (420, 344), (620, 340), (820, 332), (1024, 338)])
    for x, w, h in ((150, 25, 66), (204, 20, 46), (262, 28, 78)):
        c.menhir(x, at(x)+3, w, h, rnd, paper)
    paper.rope((162, 290), (196, 306), 8, 1.5, 1)
    paper.rope((213, 306), (250, 286), 9, 1.5, 2)
    c.crane(410, 168, 30, 1)
    near = Layer(img, 0x0C)
    near.ground(362, 3.5, rnd)
    near.pine(398, 366, 124, 1)
    for x, w in ((30, 60), (330, 50), (440, 34), (700, 70), (960, 80)):
        near.reeds(x, 366, w, 26, rnd)


def brim(img, rnd):
    """Brimstone Rocks, Malhollow and the Three Nabs: balancing rocks and white cliffs with shrines on them and rope bridges between,
    the sea far off, pines, kites."""
    bank(img, rnd, 520, 246, 300, 96, (0xE0, 0xC4, 0xAE))
    bank(img, rnd, 60, 236, 300, 128, (0xE0, 0xC4, 0xAE))
    bank(img, rnd, 980, 222, 200, 80, (0xE0, 0xC4, 0xAE))
    sea, glint = Layer(img, 0x74), Layer(img, 0xC0)
    sea.poly([(0, 262), (W, 262), (W, H), (0, H)])
    for i in range(34):
        x, y, w = rnd.uniform(300, 700), 265+rnd.random()*34, rnd.uniform(8, 34)
        glint.poly([(x-w, y), (x, y-.8), (x+w, y), (x, y+.8)])
    for x, w in ((432, 9), (470, 6)):  # sails
        sea.poly([(x-w, 262), (x-w*.8, 262-w*2), (x+w*.7, 262-w*2.2), (x+w, 262)])
    isle = Layer(img, 0x5E)
    isle.ridge([(560, 266), (580, 250), (612, 244), (640, 252), (668, 266)], 3, rnd, 268)
    a, seam, rim = Layer(img, 0x57), Layer(img, 0x42), Layer(img, 0x90)
    # The cliffs: tall white faces, their tops flat, with ledges and cracks.
    faces = (((-5, 214), (70, 206), (150, 214), (176, 236), (220, 244), (236, 280), (290, 296), (330, 330)),
             ((640, 330), (668, 288), (700, 276), (712, 236), (742, 228), (806, 226), (822, 214), (900, 206), (1030, 212)))
    for f in faces:
        a.ridge(list(f), 3, rnd)
        for (x, y), (x1, y1) in zip(f, f[1:]):
            if abs(y1-y) < 14:
                rim.poly([(x+4, y+5), (x1-4, y1+5), (x1-10, y1+8), (x+8, y+7.5)])
                for i in range(int((x1-x)/15)):
                    u, v = x+9+i*15+rnd.uniform(-4, 4), max(y, y1)+rnd.uniform(14, 34)
                    seam.poly([(u-1.3, v), (u+1.3, v-2), (u+rnd.uniform(-2, 2), v+rnd.uniform(20, 62))])
    a.shrine(108, 211, 19)
    a.pine(52, 208, 44, 1)
    a.pine(866, 210, 48, -1)
    a.pagoda(934, 207, 20, 3)
    Layer(img, 0x9C).mist(520, 304, 330, 5)
    b, lit = Layer(img, 0x34), Layer(img, 0xE6)
    b.ground(326, 5, rnd)
    bed = Layer(img, 0x48)
    t1 = b.stack(420, 328, 54, 84, rnd, bed)
    t2 = b.stack(560, 328, 70, 120, rnd, bed)
    t3 = b.stack(724, 328, 62, 100, rnd, bed)
    b.shrine(560, t2+2, 15)
    b.bridge((438, t1+6), (538, t2+5), 12)
    b.bridge((582, t2+5), (704, t3+4), 15)
    b.pine(414, t1+4, 30, -1)
    b.gate(726, t3+3, 22)
    lit.poly([(557, t2-1), (563, t2-1), (563, t2-7), (557, t2-7)])
    c = Layer(img, 0x1E)
    c.ground(346, 4, rnd)
    bed = Layer(img, 0x34)
    c.stack(262, 348, 62, 74, rnd, bed)
    c.stack(322, 348, 34, 42, rnd, bed)
    c.pine(866, c.stack(866, 348, 80, 112, rnd, bed)+3, 38, 1)
    near = Layer(img, 0x0C)
    near.ground(364, 3, rnd)
    near.pine(156, 366, 112, 1)
    near.pine(640, 367, 78, -1)
    near.pine(985, 367, 96, -1)
    k = Layer(img, 0x2A)
    k.kite(486, 118, 15, 52)
    k.kite(664, 146, 11, 40)
    k.kite(208, 112, 11, 40)
    k.crane(778, 160, 30, 1)


def main():
    light = clouds()
    dark = light.transpose(Image.FLIP_LEFT_RIGHT).point([int(min(0x94, 0x2B+max(0, v-0x5C)*.85)) for v in range(256)])
    for name, base, draw in (("village", light, village), ("forest", dark, forest), ("strid", light, strid), ("ashlands", flat(0x72), ashlands),
                             ("marsh", flat(0x76), marsh), ("meadow", flat(0x8A), meadow), ("quarry", flat(0x82), quarry), ("ruins", flat(0x7A), ruins),
                             ("moor", flat(0x72), moor), ("brim", flat(0x8E), brim)):
        if sys.argv[1:] and name not in sys.argv[1:]:
            continue
        img = base.convert("RGB")
        draw(img, random.Random(44))
        out = ROOT/"art"/f"sky_{name}.webp"
        # The copies meet at the edges: the painting's own edge line is cut off.
        img = img.crop((8*S, 0, (W-8)*S, H*S)).resize((W, H), Image.LANCZOS)
        img.save(out, quality=72, method=6)
        top = np.asarray(img.convert("L"))[:4].mean()
        print(f"{out.name} {out.stat().st_size} bytes, top rows #{round(top):02X}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""The painted horizon strips of the overworld regions: art/sky_<region>.webp.

    python3 tools/sky_prep.py                    # writes the six strips into art/
    python3 tools/sky_prep.py SRC_DIR            # ... from another folder of place_*.png paintings
    python3 tools/sky_prep.py --sheet OUT_DIR    # also OUT_DIR/strips.jpg (all seven, labelled) and
                                                 # OUT_DIR/mock_<region>.jpg (roughly what a player sees)
    python3 tools/sky_prep.py --only marsh       # one region

Needs Pillow and numpy.  SRC_DIR defaults to /mnt/project-files/midjourney/picks and must hold
place_hearthvale.png, place_meadows.png and place_tower.png (1456x816 Midjourney place paintings).
The run is deterministic: the same paintings give the same files, byte for byte.

What a strip is.  The sky shader (game/scripts/mats.gd, SKY_CEL, the pano_* uniforms) wraps the strip
round the horizon: bottom edge on the horizon, top edge at elevation pano_h, each copy mirrored so the
left and right edges need no tiling work, and the top fifth fading into the flat sky colour.  So the top
rows of a strip are plain sky and the bottom rows are an ink skyline that sits on the land's fog.

How they are made.  sky_ashlands.webp (not made here) is a straight crop of its painting.  Only the
village and the meadow paintings have a real horizon, so those two are crops of their paintings, redrawn
in the strip's few tones.  The other four are composites: a band of cel cloud cut from the tower
painting's sky, redrawn in the region's tones, behind a skyline drawn here in hard ink shapes (dead trees
and gibbets, reeds and drowned trunks, quarry benches and cranes, broken columns and arches).

Colour.  The game grades these by the region's level at run time (dark ember red to clear bone grey), so
every strip is neutral: ink, ash greys and bone, with the tower's flame the only colour, on the village
and the meadow.  Each strip is posterised to five or six flat tones with hard edges.
"""
import argparse
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DEFAULT = "/mnt/project-files/midjourney/picks"
W, H = 1024, 384          # the strip
S = 3                     # everything is drawn S times larger and reduced, for clean hard edges
INK = (14, 13, 15)
EMBER = (226, 88, 34)
FLAME = (250, 190, 84)
BLOOD = (170, 30, 26)
REGIONS = ["village", "meadow", "forest", "marsh", "quarry", "ruins"]
MAX_BYTES = 45000


# ---------------------------------------------------------------------------------------- tones

def grey(v, warm=0.0):
    """An ash grey of value v (0-255), a touch warm towards bone when warm > 0."""
    return (int(round(min(255, v + 3 * warm))), int(round(v)), int(round(max(0, v - 7 * warm))))


def lum(img):
    a = np.asarray(img.convert("RGB"), dtype=np.float32)
    return (a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114) / 255.0


def flat_tones(l, cuts, tones):
    """Posterise: luminance l (0-1 array) to flat tones; cuts are the len(tones)-1 thresholds."""
    idx = np.digitize(l, cuts)
    return np.asarray(tones, dtype=np.uint8)[idx]


def big(img, box, size, flip=False, soften=2.2):
    """A crop of a painting, enlarged to size (at S) and smoothed so posterising gives clean shapes."""
    im = img.crop(box).resize((size[0] * S, size[1] * S), Image.BICUBIC)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    im = im.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(soften * S / 2.0))
    return im


CLOUD_CUTS = [0.56, 0.74, 0.86, 0.955]     # the tower painting's sky: open sky, then four cloud tones


def cloud_sky(tower, box, tones, flip=False, soften=1.1):
    """A band of the tower painting's cloud redrawn in five tones (open sky first, then the cloud from
    shade to light); its crows stay, in ink."""
    crop = tower.crop(box)
    birds = Image.fromarray(((lum(crop) < 0.2) * 255).astype(np.uint8), "L")
    # Paint the crows out before smoothing (or each leaves a grey smudge), then put them back sharp.
    wide = birds.filter(ImageFilter.MaxFilter(9))
    fill = crop.resize((crop.size[0] // 3, crop.size[1] // 3), Image.BILINEAR).filter(ImageFilter.MedianFilter(21))
    crop = Image.composite(fill.resize(crop.size, Image.BICUBIC), crop, wide)
    im = crop.resize((W * S, H * S), Image.BICUBIC)
    birds = birds.resize((W * S, H * S), Image.BICUBIC)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
        birds = birds.transpose(Image.FLIP_LEFT_RIGHT)
    im = im.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(soften * S))
    out = flat_tones(lum(im), CLOUD_CUTS, tones)
    out[np.asarray(birds) > 127] = INK
    return out


# ---------------------------------------------------------------------------------- ink shapes

class Layer:
    """A one-tone hard-edged layer drawn in strip pixels (x right, y down from the strip's top)."""

    def __init__(self):
        self.im = Image.new("L", (W * S, H * S), 0)
        self.d = ImageDraw.Draw(self.im)

    def poly(self, pts, on=True):
        self.d.polygon([(x * S, y * S) for x, y in pts], fill=255 if on else 0)

    def line(self, a, b, w=1.0, on=True):
        self.d.line([(a[0] * S, a[1] * S), (b[0] * S, b[1] * S)], fill=255 if on else 0,
                    width=max(1, int(round(w * S))))

    def rect(self, x0, y0, x1, y1, on=True):
        self.d.rectangle([x0 * S, y0 * S, x1 * S, y1 * S], fill=255 if on else 0)

    def oval(self, x0, y0, x1, y1, on=True):
        self.d.ellipse([x0 * S, y0 * S, x1 * S, y1 * S], fill=255 if on else 0)

    def ring(self, x0, y0, x1, y1, w=1.0):
        self.d.ellipse([x0 * S, y0 * S, x1 * S, y1 * S], outline=255, width=max(1, int(round(w * S))))

    def mask(self):
        return np.asarray(self.im) > 127

    def onto(self, arr, tone):
        arr[self.mask()] = tone


def limb(L, x, y, ang, length, w0, w1, rng, kinks=3, wander=0.22):
    """A crooked tapering limb from (x, y), ang radians from straight up; returns its end point."""
    n = kinks
    for i in range(n):
        a = ang + rng.uniform(-wander, wander)
        seg = length / n * rng.uniform(0.8, 1.2)
        nx, ny = x + math.sin(a) * seg, y - math.cos(a) * seg
        wa = w0 + (w1 - w0) * (i / n)
        wb = w0 + (w1 - w0) * ((i + 1) / n)
        px, py = math.cos(a), math.sin(a)
        L.poly([(x - px * wa / 2, y - py * wa / 2), (x + px * wa / 2, y + py * wa / 2),
                (nx + px * wb / 2, ny + py * wb / 2), (nx - px * wb / 2, ny - py * wb / 2)])
        L.oval(x - wa / 2, y - wa / 2, x + wa / 2, y + wa / 2)
        x, y = nx, ny
    return x, y, a


def dead_tree(L, x, base, h, rng, lean=0.0, width=None, depth=4, spread=0.75):
    """A bare tree: trunk, then forking limbs that end in points."""
    width = width or max(2.0, h * 0.085)

    def grow(x, y, ang, length, w, d):
        ex, ey, a = limb(L, x, y, ang, length, w, w * 0.62 if d else 0.0, rng)
        if d == 0:
            return
        kids = 2 if rng.random() < 0.65 else 3
        fan = [rng.uniform(0.35, spread) * s for s in ((-1, 1) if kids == 2 else (-1, 0.15, 1))]
        for f in fan:
            grow(ex, ey, a * 0.6 + f + rng.uniform(-0.12, 0.12), length * rng.uniform(0.55, 0.78),
                 w * 0.6, d - 1)
        if d >= 2 and rng.random() < 0.6:      # a snag part way up
            grow((x + ex) / 2, (y + ey) / 2, a + rng.choice((-1, 1)) * rng.uniform(0.8, 1.2),
                 length * 0.45, w * 0.35, 0)

    # flared root
    L.poly([(x - width * 1.1, base + 2), (x + width * 1.1, base + 2), (x + width * 0.5, base - h * 0.12),
            (x - width * 0.5, base - h * 0.12)])
    grow(x, base, lean, h * 0.42, width, depth)


def gibbet(L, x, base, h, rng, side=1, cage=True):
    """A gallows post with a braced arm and a hanging cage (or a bare noose)."""
    w = max(2.5, h * 0.05)
    arm = h * 0.42 * side
    L.poly([(x - w * 0.75, base + 2), (x + w * 0.75, base + 2), (x + w * 0.45, base - h), (x - w * 0.45, base - h)])
    ya = base - h * 0.93
    L.line((x - side * w * 1.4, ya), (x + arm, ya - h * 0.01), w * 0.8)
    L.line((x, ya + h * 0.22), (x + arm * 0.62, ya), w * 0.55)
    hx = x + arm * 0.9
    drop = h * 0.16
    L.line((hx, ya), (hx, ya + drop), max(1.0, w * 0.25))
    if cage:
        cw, ch = h * 0.11, h * 0.30
        y0 = ya + drop
        L.ring(hx - cw, y0, hx + cw, y0 + ch, max(1.0, w * 0.3))
        for k in (-0.5, 0.0, 0.5):
            L.line((hx + cw * k, y0 + ch * 0.06), (hx + cw * k, y0 + ch * 0.94), max(1.0, w * 0.22))
        for k in (0.33, 0.66):
            L.line((hx - cw * 0.95, y0 + ch * k), (hx + cw * 0.95, y0 + ch * k), max(1.0, w * 0.22))
        L.oval(hx - cw * 0.55, y0 + ch * 0.30, hx + cw * 0.55, y0 + ch * 0.98)   # what is left inside
        L.oval(hx - cw * 0.32, y0 + ch * 0.12, hx + cw * 0.32, y0 + ch * 0.36)
    else:
        r = h * 0.045
        L.ring(hx - r, ya + drop, hx + r, ya + drop + r * 2.6, max(1.0, w * 0.25))


def wheel_pole(L, x, base, h, rng):
    """A breaking wheel on a pole, seen edge on."""
    w = max(2.0, h * 0.045)
    L.poly([(x - w * 0.7, base + 2), (x + w * 0.7, base + 2), (x + w * 0.4, base - h), (x - w * 0.4, base - h)])
    r = h * 0.2
    tilt = rng.uniform(-0.12, 0.12)
    L.poly([(x - r, base - h + r * tilt - 2), (x + r, base - h - r * tilt - 2),
            (x + r, base - h - r * tilt + 2.5), (x - r, base - h + r * tilt + 2.5)])
    for k in (-0.8, -0.3, 0.35, 0.85):
        L.line((x + r * k, base - h), (x + r * k * 1.05, base - h + rng.uniform(5, 13)), max(1.0, w * 0.3))


def reeds(L, x, base, n, hmax, rng, tails=0.3):
    """A clump of reed blades; some carry a cattail head."""
    for _ in range(n):
        bx = x + rng.uniform(-n * 1.3, n * 1.3)
        h = hmax * rng.uniform(0.45, 1.0)
        lean = rng.uniform(-0.3, 0.3) * h
        w = rng.uniform(1.6, 3.0)
        mx, my = bx + lean * 0.35, base - h * 0.55
        tx, ty = bx + lean, base - h
        L.poly([(bx - w / 2, base + 2), (bx + w / 2, base + 2), (mx + w * 0.4, my), (tx, ty), (mx - w * 0.4, my)])
        if rng.random() < tails and h > hmax * 0.6:
            a = math.atan2(tx - mx, my - ty)
            cx, cy = mx + (tx - mx) * 0.55, my + (ty - my) * 0.55
            ln = rng.uniform(7, 12)
            L.line((cx - math.sin(a) * ln / 2, cy + math.cos(a) * ln / 2),
                   (cx + math.sin(a) * ln / 2, cy - math.cos(a) * ln / 2), 3.6)


def snapped_trunk(L, x, base, h, rng, lean=0.0):
    """A drowned trunk broken off short, with one or two stubs."""
    w = max(4.0, h * 0.13)
    ex, ey, a = limb(L, x, base + 2, lean, h, w, w * 0.7, rng, kinks=3, wander=0.08)
    px = math.cos(a)
    L.poly([(ex - px * w * 0.35, ey + 1), (ex + px * w * 0.35, ey + 1), (ex + px * w * 0.30, ey - h * 0.10),
            (ex + px * w * 0.05, ey - h * 0.03), (ex - px * w * 0.25, ey - h * 0.16)])
    for _ in range(rng.randint(1, 2)):
        t = rng.uniform(0.45, 0.85)
        sx, sy = x + (ex - x) * t, base + (ey - base) * t
        limb(L, sx, sy, lean + rng.choice((-1, 1)) * rng.uniform(0.7, 1.2), h * rng.uniform(0.2, 0.4),
             w * 0.4, 0.0, rng, kinks=2)


def ground(L, rng, base, rough=5.0, step=28, floor=H + 2):
    """The ink ground along the bottom, with a hard uneven top; returns its height function."""
    pts, x, y = [], -10.0, base
    while x < W + 40:
        pts.append((x, y))
        x += rng.uniform(step * 0.5, step * 1.5)
        y = base + rng.uniform(-rough, rough)
    L.poly(pts + [(W + 40, floor), (-10, floor)])

    def at(px):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            if x0 <= px <= x1:
                return y0 + (y1 - y0) * (px - x0) / max(1e-6, x1 - x0)
        return base
    return at


def mist(arr, rng, y, thick, tone, step=70):
    """A flat band of ground mist with a hard scalloped top."""
    L = Layer()
    pts, x = [], -20.0
    while x < W + 80:
        pts.append((x, y - thick * rng.uniform(0.2, 1.0)))
        pts.append((x + step * 0.5, y - thick * rng.uniform(0.0, 0.5)))
        x += rng.uniform(step * 0.7, step * 1.4)
    L.poly(pts + [(W + 80, H + 2), (-20, H + 2)])
    L.onto(arr, tone)


def finish(arr):
    """S-times array to the strip, an RGB image."""
    return Image.fromarray(arr, "RGB").resize((W, H), Image.LANCZOS)


def flame_keep(arr, src_big, box):
    """Put the tower's flame back in its three flat colours, inside box (strip pixels)."""
    a = np.asarray(src_big.convert("RGB"), dtype=np.int16)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    zone = np.zeros(r.shape, dtype=bool)
    zone[int(box[1] * S):int(box[3] * S), int(box[0] * S):int(box[2] * S)] = True
    red = zone & (r - np.maximum(g, b) > 45) & (r > 110)
    hot = red & (r > 200) & (g > 95)
    core = zone & (r > 225) & (g > 170) & (b < 150) & (r - b > 80)
    deep = red & (r < 170)
    arr[red] = EMBER
    arr[deep] = BLOOD
    arr[hot] = EMBER
    arr[core] = FLAME


# ------------------------------------------------------------------------------------- regions

def village(src):
    """Ballusbag: the village painting's own skyline, the tower burning on its hill, ink roofs below."""
    rng = random.Random(4401)
    p = Image.open(os.path.join(src, "place_hearthvale.png")).convert("RGB")
    # The flame is at the painting's top edge, where the shader fades the strip out: give it open sky
    # above so that it sits below the fade: the painting's own top rows turned over, with plain sky
    # from beside it where that would show the tower's head a second time.
    room = 110
    canvas = Image.new("RGB", (1388, 520), (56, 56, 56))
    canvas.paste(p.crop((34, 0, 1422, 520 - room)), (0, room))
    more = p.crop((34, 0, 1422, room)).transpose(Image.FLIP_TOP_BOTTOM)
    canvas.paste(more, (0, 0))
    canvas.paste(more.crop((400, 0, 640, room)).transpose(Image.FLIP_LEFT_RIGHT), (640, 0))
    p = canvas
    box = (0, 0, 1388, 520)
    im = big(p, box, (W, H), soften=1.2)
    l = lum(im)
    tones = [INK, grey(44), grey(96), grey(138, 0.5), grey(184, 1), grey(230, 1)]
    arr = flat_tones(l, [0.085, 0.165, 0.27, 0.42, 0.66], tones)
    flame_keep(arr, p.crop(box).resize((W * S, H * S), Image.BICUBIC), (450, 70, 680, 180))
    # the near roofs, drawn: gables, chimneys, a fence, over the painting's yard
    L = Layer()
    at = ground(L, rng, 356, rough=3, step=40)
    x = -30.0
    while x < W + 20:
        wd = rng.uniform(70, 130)
        ht = rng.uniform(34, 62)
        eave = rng.uniform(14, 22)
        if rng.random() < 0.78:
            b = 372
            L.poly([(x, b), (x, b - eave), (x + wd * rng.uniform(0.38, 0.62), b - ht), (x + wd, b - eave), (x + wd, b)])
            cx = x + wd * rng.uniform(0.18, 0.8)
            L.rect(cx, b - ht - rng.uniform(4, 12), cx + rng.uniform(7, 11), b - eave)
        else:                                    # a gap with fence posts
            for k in range(int(wd // 14)):
                fx = x + k * 14 + rng.uniform(-2, 2)
                L.poly([(fx, 372), (fx, 372 - rng.uniform(20, 30)), (fx + 2.5, 372 - rng.uniform(26, 34)), (fx + 5, 372 - rng.uniform(20, 30)), (fx + 5, 372)])
            L.line((x, 352), (x + wd, 350), 2.2)
        x += wd * rng.uniform(0.85, 1.1)
    L.onto(arr, INK)
    return finish(arr)


def meadow(src):
    """The Pale Acres: the meadow painting's far horizon, tower and smoke, and its field, under open cloud."""
    rng = random.Random(4402)
    p = Image.open(os.path.join(src, "place_meadows.png")).convert("RGB")
    tower = Image.open(os.path.join(src, "place_tower.png")).convert("RGB")
    tones = [grey(150), grey(176, 0.4), grey(200, 0.7), grey(222, 1), grey(242, 1)]
    arr = cloud_sky(tower, (0, 150, 700, 412), tones, flip=True)
    # The painting's sky is night; its skyline is what is wanted.  Take the tower and its smoke off
    # that sky as ink (they are the only black there), and the land below row 150 whole.
    x0, x1 = 430, 1456
    sc = W / float(x1 - x0)
    split = 150
    land_h = int(round((262 - split) * sc))
    sky_h = H - land_h
    up = Image.new("RGB", (W * S, sky_h * S), (128, 128, 128))
    part = p.crop((x0, 0, x1, split)).resize((W * S, int(round(split * sc)) * S), Image.BICUBIC)
    up.paste(part, (0, sky_h * S - part.size[1]))
    lu = lum(up.filter(ImageFilter.GaussianBlur(0.5 * S)))
    zone = np.zeros(lu.shape, dtype=bool)
    zone[:, 270 * S:338 * S] = True                            # the tower; its smoke is drawn below
    far = np.zeros(lu.shape, dtype=bool)
    far[-15 * S:] = True                                       # the low clutter on the horizon itself
    sky = arr[:sky_h * S]
    sky[(zone & (lu < 0.032)) | (far & (lu < 0.050))] = INK
    smoke = Layer()
    sx, sy, r = 322.0, sky_h - 78.0, 7.0
    for i in range(15):
        for _ in range(3):
            ox, oy = rng.uniform(-r, r) * 0.7, rng.uniform(-r, r) * 0.5
            rr = r * rng.uniform(0.55, 1.0)
            smoke.oval(sx + ox - rr, sy + oy - rr, sx + ox + rr, sy + oy + rr)
        sx += r * rng.uniform(1.0, 1.5)
        sy -= r * rng.uniform(0.25, 0.6)
        r *= 1.11
    for _ in range(9):                                         # torn-off puffs
        ox, oy = sx + rng.uniform(-10, 90), sy + rng.uniform(-34, 26)
        rr = rng.uniform(4, 13)
        smoke.oval(ox - rr * 1.5, oy - rr * 0.8, ox + rr * 1.5, oy + rr * 0.8)
    smoke.onto(arr, INK)
    flame_keep(sky, up, (270, sky_h - 150, 345, sky_h - 60))
    land = big(p, (x0, split, x1, 262), (W, land_h), soften=0.8)
    arr[sky_h * S:] = flat_tones(lum(land), [0.012, 0.050, 0.100], [INK, grey(52), grey(96), grey(134, 0.4)])
    # the field's near edge: ink, with standing stalks and stooks
    L = Layer()
    at = ground(L, rng, 356, rough=4, step=50)
    for _ in range(170):
        sx = rng.uniform(-5, W + 5)
        reeds(L, sx, at(sx) + 2, 1, rng.uniform(14, 36), rng, tails=0.0)
    for cx in (70, 190, 460, 615, 840, 975):
        b = at(cx)
        hh = rng.uniform(22, 30)
        L.poly([(cx - 12, b + 3), (cx - 3, b - hh), (cx, b - hh - 6), (cx + 3, b - hh), (cx + 12, b + 3)])
    L.onto(arr, INK)
    return finish(arr)


def forest(src):
    """Gibbet Wood: dark cloud and crows, a grey treeline, dead trees and gibbets in ink."""
    rng = random.Random(4403)
    tower = Image.open(os.path.join(src, "place_tower.png")).convert("RGB")
    tones = [grey(42), grey(58), grey(80), grey(108, 0.4), grey(144, 0.8)]
    arr = cloud_sky(tower, (0, 100, 640, 340), tones)
    far = Layer()
    at = ground(far, rng, 312, rough=6, step=30)
    for i in range(46):
        x = rng.uniform(-10, W + 10)
        dead_tree(far, x, at(x) + 3, rng.uniform(46, 92), rng, lean=rng.uniform(-0.15, 0.15), depth=3)
    far.onto(arr, grey(58))
    mist(arr, rng, 336, 22, grey(84, 0.3))
    mid = Layer()
    at = ground(mid, rng, 338, rough=5, step=36)
    for x in (95, 300, 420, 566, 742, 900):
        x += rng.uniform(-14, 14)
        dead_tree(mid, x, at(x) + 3, rng.uniform(120, 165), rng, lean=rng.uniform(-0.12, 0.12), depth=4)
    mid.onto(arr, grey(25))
    near = Layer()
    at = ground(near, rng, 360, rough=4, step=40)
    dead_tree(near, 28, at(28) + 4, 250, rng, lean=0.10, depth=5, width=17)
    dead_tree(near, 488, at(488) + 4, 196, rng, lean=-0.08, depth=5, width=13)
    dead_tree(near, 980, at(980) + 4, 236, rng, lean=-0.12, depth=5, width=16)
    gibbet(near, 226, at(226) + 4, 150, rng, side=1)
    gibbet(near, 668, at(668) + 4, 132, rng, side=-1)
    gibbet(near, 812, at(812) + 4, 112, rng, side=1, cage=False)
    wheel_pole(near, 356, at(356) + 4, 96, rng)
    for _ in range(30):                                       # stumps and stakes
        x = rng.uniform(0, W)
        b = at(x) + 3
        hh = rng.uniform(6, 18)
        near.poly([(x - 3, b), (x - 1.5, b - hh), (x + 1, b - hh - 3), (x + 3, b)])
    near.onto(arr, INK)
    return finish(arr)


def marsh(src):
    """Mirefen: low dark cloud, a far shore, drowned trunks, reeds, and flat water with bone glints."""
    rng = random.Random(4404)
    tower = Image.open(os.path.join(src, "place_tower.png")).convert("RGB")
    tones = [grey(44), grey(60), grey(82), grey(112, 0.3), grey(150, 0.6)]
    arr = cloud_sky(tower, (0, 262, 680, 517), tones, flip=True, soften=2.2)
    far = Layer()
    at = ground(far, rng, 300, rough=5, step=60)
    for i in range(30):
        x = rng.uniform(-10, W + 10)
        if rng.random() < 0.6:
            dead_tree(far, x, at(x) + 3, rng.uniform(34, 70), rng, lean=rng.uniform(-0.3, 0.3), depth=2, spread=0.9)
        else:
            snapped_trunk(far, x, at(x) + 2, rng.uniform(20, 46), rng, lean=rng.uniform(-0.3, 0.3))
    far.onto(arr, grey(62))
    # the water: a flat pale sheet below the far shore, with dark hard ripples
    water = Layer()
    water.rect(-5, 310, W + 5, H + 2)
    water.onto(arr, grey(108, 0.3))
    rip = Layer()
    for _ in range(46):
        y = rng.uniform(314, 352)
        x = rng.uniform(-40, W)
        ln = rng.uniform(40, 220) * (0.5 + (y - 314) / 50.0)
        th = 1.2 + (y - 314) / 16.0
        rip.poly([(x, y), (x + ln * 0.5, y - th / 2), (x + ln, y), (x + ln * 0.5, y + th / 2)])
    rip.onto(arr, grey(62))
    glint = Layer()
    for _ in range(16):
        y = rng.uniform(316, 348)
        x = rng.uniform(-20, W)
        ln = rng.uniform(30, 120)
        glint.poly([(x, y), (x + ln * 0.5, y - 1.3), (x + ln, y), (x + ln * 0.5, y + 1.3)])
    glint.onto(arr, grey(186, 0.8))
    mid = Layer()
    for x in (150, 372, 610, 705, 930):
        x += rng.uniform(-18, 18)
        if rng.random() < 0.5:
            dead_tree(mid, x, 334, rng.uniform(96, 140), rng, lean=rng.uniform(-0.3, 0.3), depth=3, spread=0.95)
        else:
            snapped_trunk(mid, x, 334, rng.uniform(60, 96), rng, lean=rng.uniform(-0.28, 0.28))
        mid.poly([(x - 34, 336), (x, 329), (x + 34, 336), (x, 340)])       # its mud bar
    mid.onto(arr, grey(25))
    near = Layer()
    at = ground(near, rng, 364, rough=4, step=44)
    snapped_trunk(near, 60, at(60) + 4, 150, rng, lean=0.2)
    dead_tree(near, 268, at(268) + 4, 206, rng, lean=-0.26, depth=4, width=13, spread=1.0)
    snapped_trunk(near, 520, at(520) + 4, 104, rng, lean=-0.22)
    dead_tree(near, 818, at(818) + 4, 178, rng, lean=0.22, depth=4, width=12, spread=1.0)
    for x in (438, 452, 470, 884, 902):                       # what is left of a jetty
        hh = rng.uniform(26, 44)
        near.poly([(x - 3, at(x) + 3), (x - 2.4, at(x) - hh), (x + 2.4, at(x) - hh + 3), (x + 3, at(x) + 3)])
    near.line((430, at(440) - 22), (478, at(440) - 19), 3)
    cl, x = [], 10.0
    while x < W:
        cl.append(x)
        x += rng.uniform(30, 105)
    for x in cl:
        reeds(near, x, at(x) + 3, rng.randint(5, 13), rng.uniform(40, 84), rng)
    near.onto(arr, INK)
    return finish(arr)


def quarry(src):
    """The Delf: a pale sky, the cut benches of the cliff in stone greys, cranes and blocks in ink."""
    rng = random.Random(4405)
    tower = Image.open(os.path.join(src, "place_tower.png")).convert("RGB")
    tones = [grey(134), grey(160, 0.4), grey(188, 0.7), grey(214, 1), grey(238, 1)]
    arr = cloud_sky(tower, (0, 12, 660, 260), tones)

    def benches(base, top_lo, top_hi, runs, seed):
        """A cliff cut in steps: flat benches and sheer faces; returns (outline, faces)."""
        r = random.Random(seed)
        pts, faces = [(-10, H + 2)], []
        x, y = -10.0, base - r.uniform(top_lo, top_hi) * 0.5
        pts.append((x, y))
        for kind in runs:
            steps = r.randint(2, 4)
            for _ in range(steps):
                run = r.uniform(22, 70)
                x += run
                pts.append((x, y + r.uniform(-1.5, 1.5)))
                rise = r.uniform(14, 40) * (-1 if kind == "up" else 1)
                ny = min(base - 8, max(base - top_hi, y + rise))
                lean = r.uniform(-3, 3)
                if ny > y:
                    faces.append((x, y, x + lean, ny))
                x += lean
                y = ny
                pts.append((x, y))
        pts += [(W + 20, y), (W + 20, H + 2)]
        return pts, faces

    far = Layer()
    pts, faces = benches(300, 70, 150, ["up", "up", "down", "up", "down", "down", "up", "up", "down", "down"], 51)
    far.poly(pts)
    far.onto(arr, grey(170, 0.6))
    cut = Layer()                                             # the sawn faces: thin dark verticals
    for (xa, ya, xb, yb) in faces:
        cut.poly([(xa - 1, ya), (xb + 7, ya + 2), (xb + 9, yb + 16), (xb, yb)])
    for _ in range(60):
        x = rng.uniform(0, W)
        y = rng.uniform(170, 300)
        cut.line((x, y), (x + rng.uniform(-1, 1), y + rng.uniform(8, 26)), 1.1)
    m = cut.mask() & far.mask()
    arr[m] = grey(122, 0.3)
    mid = Layer()
    pts, faces = benches(338, 40, 104, ["up", "down", "down", "up", "up", "down", "up", "down"], 77)
    mid.poly(pts)
    mid.onto(arr, grey(96, 0.2))
    lit = Layer()                                             # bone light along each bench top
    for (a, b) in zip(pts[1:-2], pts[2:-1]):
        if abs(a[1] - b[1]) < 4 and b[0] - a[0] > 12:
            lit.poly([(a[0], a[1]), (b[0], b[1]), (b[0] - 3, b[1] + 3.2), (a[0] + 3, a[1] + 3.2)])
    arr[lit.mask() & mid.mask()] = grey(206, 1)
    shade = Layer()
    for (xa, ya, xb, yb) in faces:
        shade.poly([(xa - 1, ya), (xb + 10, ya + 2), (xb + 12, yb + 20), (xb, yb)])
    arr[shade.mask() & mid.mask()] = grey(56)

    near = Layer()
    at = ground(near, rng, 362, rough=2.5, step=60)

    def derrick(x, h, side, boom_ang, load=True):
        b = at(x) + 3
        w = max(2.4, h * 0.03)
        # the mast: two legs braced across
        legs = h * 0.09
        near.line((x - legs, b), (x - legs * 0.25, b - h), w)
        near.line((x + legs, b), (x + legs * 0.25, b - h), w)
        n = 6
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            xa = legs * (1 - 0.75 * t0)
            xb = legs * (1 - 0.75 * t1)
            sgn = 1 if i % 2 else -1
            near.line((x - sgn * xa, b - h * t0), (x + sgn * xb, b - h * t1), max(1.0, w * 0.45))
        near.rect(x - legs * 0.6, b - h - 3, x + legs * 0.6, b - h + 2)
        # the boom, its stay, the fall and the block
        bl = h * 0.95
        tx, ty = x + side * math.sin(boom_ang) * bl, b - h * 0.16 - math.cos(boom_ang) * bl
        near.line((x, b - h * 0.16), (tx, ty), w * 1.1)
        near.line((x, b - h), (tx, ty), max(1.0, w * 0.4))
        near.line((x, b - h), (x - side * h * 0.62, b), max(1.0, w * 0.4))           # back stay
        drop = (b - ty) * rng.uniform(0.45, 0.62)
        near.line((tx, ty), (tx, ty + drop), max(1.0, w * 0.4))
        if load:
            bw, bh = h * 0.12, h * 0.085
            near.line((tx, ty + drop - bh * 0.9), (tx - bw * 0.8, ty + drop), max(1.0, w * 0.35))
            near.line((tx, ty + drop - bh * 0.9), (tx + bw * 0.8, ty + drop), max(1.0, w * 0.35))
            near.rect(tx - bw, ty + drop, tx + bw, ty + drop + bh * 2)
        else:
            near.ring(tx - 3.5, ty + drop, tx + 3.5, ty + drop + 9, 1.6)

    derrick(150, 176, 1, 0.72)
    derrick(596, 150, -1, 0.60, load=False)
    derrick(862, 196, 1, 0.84)

    def scaffold(x, wd, floors):
        b = at(x) + 3
        fh = 26
        for i in range(3):
            px = x + wd * i / 2.0
            near.line((px, b), (px + rng.uniform(-2, 2), b - fh * floors - rng.uniform(0, 14)), 2.4)
        for f in range(1, floors + 1):
            near.line((x - 5, b - fh * f), (x + wd + 5, b - fh * f + rng.uniform(-2, 2)), 2.6)
            near.line((x, b - fh * (f - 1)), (x + wd / 2.0, b - fh * f), 1.3)
            near.line((x + wd, b - fh * (f - 1)), (x + wd / 2.0, b - fh * f), 1.3)
        near.line((x + wd + 10, b), (x + wd * 0.7, b - fh * floors), 1.8)             # a ladder
        near.line((x + wd + 17, b), (x + wd * 0.7 + 7, b - fh * floors), 1.8)

    scaffold(352, 62, 3)
    scaffold(708, 50, 2)
    x = 0.0
    while x < W:                                              # cut blocks waiting on the floor
        if rng.random() < 0.55:
            bw, bh = rng.uniform(22, 50), rng.uniform(12, 26)
            b = at(x) + 3
            near.rect(x, b - bh, x + bw, b)
            if rng.random() < 0.4:
                near.rect(x + bw * 0.15, b - bh - rng.uniform(10, 18), x + bw * 0.8, b - bh)
        x += rng.uniform(30, 78)
    near.onto(arr, INK)
    return finish(arr)


def ruins(src):
    """Kingsrubble: mid-grey cloud, a broken arcade far off, fallen columns and one arch in ink."""
    rng = random.Random(4406)
    tower = Image.open(os.path.join(src, "place_tower.png")).convert("RGB")
    tones = [grey(70), grey(96), grey(126, 0.3), grey(160, 0.6), grey(198, 1)]
    arr = cloud_sky(tower, (840, 12, 1330, 196), tones, flip=True)

    def arcade(L, x0, x1, base, top, span, pier, broken=()):
        """A run of round arches on piers; arches listed in broken have fallen."""
        L.rect(x0, top, x1, base)
        L.rect(x0 - 3, top - 5, x1 + 3, top)
        n = int((x1 - x0) // span)
        for i in range(n):
            ax = x0 + i * span + pier / 2.0
            aw = span - pier
            spring = top + (base - top) * 0.34
            if i in broken:
                L.rect(ax - pier * 0.2, top - 8, ax + aw + pier * 0.2, base, on=False)
                # jagged stubs where it broke
                L.poly([(ax - pier * 0.2, top + 16), (ax + aw * 0.16, top + 22), (ax + aw * 0.05, spring), (ax - pier * 0.2, spring)])
                L.poly([(ax + aw + pier * 0.2, top + 30), (ax + aw * 0.86, top + 38), (ax + aw * 0.95, spring + 6), (ax + aw + pier * 0.2, spring + 6)])
            else:
                L.rect(ax, spring, ax + aw, base, on=False)
                L.oval(ax, spring - aw / 2.0, ax + aw, spring + aw / 2.0, on=False)

    far = Layer()
    ground(far, rng, 318, rough=3, step=50)
    arcade(far, 40, 420, 322, 214, 54, 16, broken=(2, 5))
    arcade(far, 610, 1010, 322, 232, 50, 15, broken=(0, 4, 5))
    for x in (470, 512, 556):
        hh = rng.uniform(50, 100)
        far.rect(x, 322 - hh, x + 13, 322)
        far.rect(x - 3, 322 - hh - 5, x + 16, 322 - hh)
    far.onto(arr, grey(104, 0.2))
    mist(arr, rng, 340, 16, grey(140, 0.4), step=90)

    near = Layer()
    at = ground(near, rng, 362, rough=3, step=46)

    def column(x, h, w, whole=True, lean=0.0):
        b = at(x) + 4
        tx = x + math.sin(lean) * h
        ty = b - math.cos(lean) * h
        near.poly([(x - w / 2, b), (x + w / 2, b), (tx + w * 0.43, ty), (tx - w * 0.43, ty)])
        near.rect(x - w * 0.85, b - 9, x + w * 0.85, b)                               # base
        near.rect(x - w * 0.68, b - 14, x + w * 0.68, b - 9)
        for k in range(1, int(h // 46) + 1):                                         # drum joints
            t = k * 46.0 / h
            jx, jy = x + (tx - x) * t, b + (ty - b) * t
            near.line((jx - w * 0.56, jy), (jx + w * 0.56, jy), 2.0)
        if whole:
            near.poly([(tx - w * 0.5, ty), (tx + w * 0.5, ty), (tx + w * 0.9, ty - 9), (tx - w * 0.9, ty - 9)])
            near.rect(tx - w * 0.98, ty - 15, tx + w * 0.98, ty - 9)
        else:                                                                         # a snapped top
            near.poly([(tx - w * 0.43, ty + 1), (tx - w * 0.43, ty - rng.uniform(8, 16)), (tx - w * 0.1, ty - rng.uniform(1, 5)),
                       (tx + w * 0.2, ty - rng.uniform(10, 20)), (tx + w * 0.43, ty - rng.uniform(2, 8)), (tx + w * 0.43, ty + 1)])
        return tx, ty

    # a standing pair still carrying its lintel
    a = column(118, 196, 24)
    b2 = column(206, 196, 24)
    near.poly([(a[0] - 34, a[1] - 15), (b2[0] + 20, b2[1] - 15), (b2[0] + 26, b2[1] - 26), (b2[0] + 8, b2[1] - 40),
               (a[0] - 34, a[1] - 40)])
    column(318, 120, 22, whole=False)
    column(402, 62, 22, whole=False, lean=0.05)
    column(1002, 170, 24, whole=False, lean=-0.03)
    # the great arch, one shoulder gone
    ax, aw, ah = 560, 128, 214
    bb = at(ax + aw / 2) + 4
    arch = Layer()
    arch.rect(ax - 26, bb - ah, ax + aw + 26, bb)
    arch.rect(ax - 32, bb - ah - 8, ax + aw + 32, bb - ah)
    arch.rect(ax, bb - ah * 0.60, ax + aw, bb + 2, on=False)
    arch.oval(ax, bb - ah * 0.60 - aw / 2.0, ax + aw, bb - ah * 0.60 + aw / 2.0, on=False)
    arch.poly([(ax + aw * 0.62, bb - ah - 12), (ax + aw + 40, bb - ah - 12), (ax + aw + 40, bb - ah * 0.52),
               (ax + aw + 14, bb - ah * 0.60), (ax + aw + 20, bb - ah * 0.74), (ax + aw - 4, bb - ah * 0.80),
               (ax + aw * 0.86, bb - ah * 0.93)], on=False)
    arch.rect(ax - 32, bb - 12, ax + 6, bb)
    arch.rect(ax + aw - 6, bb - 12, ax + aw + 32, bb)
    near.im.paste(255, (0, 0), arch.im)
    near.d = ImageDraw.Draw(near.im)
    column(806, 142, 22)
    column(880, 88, 22, whole=False)
    # fallen drums and rubble
    for _ in range(26):
        x = rng.uniform(0, W)
        b = at(x) + 4
        if rng.random() < 0.3:
            r = rng.uniform(9, 15)
            near.oval(x - r, b - r * 1.7, x + r, b + r * 0.3)
        else:
            wd, hh = rng.uniform(14, 44), rng.uniform(8, 24)
            t = rng.uniform(-0.3, 0.3)
            near.poly([(x, b), (x + wd, b), (x + wd - hh * t, b - hh * rng.uniform(0.6, 1.0)), (x - hh * t, b - hh)])
    near.onto(arr, INK)
    return finish(arr)


MAKERS = {"village": village, "meadow": meadow, "forest": forest, "marsh": marsh, "quarry": quarry, "ruins": ruins}


# -------------------------------------------------------------------------------------- output

def save_webp(im, path):
    """As RGB WebP under MAX_BYTES: the best quality that fits."""
    for q in (90, 86, 82, 78, 74, 70, 66, 62, 58, 54, 50):
        im.save(path, "WEBP", quality=q, method=6)
        if os.path.getsize(path) <= MAX_BYTES:
            return q
    raise SystemExit("%s will not fit in %d bytes" % (path, MAX_BYTES))


def font(size):
    try:
        return ImageFont.load_default(size)
    except TypeError:
        return ImageFont.load_default()


def sheet(out_dir, art_dir):
    names = ["ashlands"] + REGIONS
    ims = [Image.open(os.path.join(art_dir, "sky_%s.webp" % n)).convert("RGB") for n in names]
    pad, lab = 10, 26
    total = sum(im.size[1] + lab + pad for im in ims) + pad
    s = Image.new("RGB", (W + 2 * pad, total), (40, 40, 42))
    d = ImageDraw.Draw(s)
    y = pad
    for n, im in zip(names, ims):
        size = os.path.getsize(os.path.join(art_dir, "sky_%s.webp" % n))
        d.text((pad, y + 2), "sky_%s.webp   %dx%d   %.1f KB" % (n, im.size[0], im.size[1], size / 1000.0),
               fill=(236, 230, 214), font=font(18))
        s.paste(im, (pad, y + lab))
        y += im.size[1] + lab + pad
    s.save(os.path.join(out_dir, "strips.jpg"), quality=90)
    for n, im in zip(names, ims):
        mock(im).save(os.path.join(out_dir, "mock_%s.jpg" % n), quality=88)


def mock(strip):
    """Roughly the game's view: the strip mirrored round the horizon, its top fifth fading into the
    flat sky colour (as SKY_CEL does), above flat fog-coloured ground.  Ungraded."""
    vw, vh = 1280, 720
    horizon = 330
    sw = 1150                              # 90 degrees of horizon at about 100 degrees across the view
    sh = 320                               # pano_h 0.5 at about 70 degrees up the view
    a = np.asarray(strip.resize((sw, sh), Image.LANCZOS), dtype=np.float32)
    top = a[:6].reshape(-1, 3).mean(axis=0)
    fade = np.clip(np.arange(sh, dtype=np.float32) / (sh * 0.2), 0, 1)
    fade = (fade * fade * (3 - 2 * fade))[:, None, None]
    a = top + (a - top) * fade
    row = np.concatenate([a[:, ::-1], a, a[:, ::-1]], axis=1)
    x0 = (row.shape[1] - vw) // 2 + 260
    out = np.zeros((vh, vw, 3), dtype=np.float32)
    out[:] = top
    out[horizon - sh:horizon] = row[:, x0:x0 + vw]
    fog = a[int(sh * 0.55):int(sh * 0.8)].reshape(-1, 3).mean(axis=0) * 0.62
    t = (np.arange(vh - horizon, dtype=np.float32) / (vh - horizon))[:, None, None]
    out[horizon:] = fog * (1.0 - 0.45 * t)
    return Image.fromarray(out.clip(0, 255).astype(np.uint8), "RGB")


def main():
    ap = argparse.ArgumentParser(description="Make the regions' painted horizon strips (art/sky_*.webp).")
    ap.add_argument("src", nargs="?", default=SRC_DEFAULT, help="folder of place_*.png paintings")
    ap.add_argument("--out", default=os.path.join(ROOT, "art"), help="where the strips go (default: art/)")
    ap.add_argument("--sheet", metavar="DIR", help="also write DIR/strips.jpg and DIR/mock_<region>.jpg")
    ap.add_argument("--only", action="append", choices=REGIONS, help="make only this region (repeatable)")
    a = ap.parse_args()
    for need in ("hearthvale", "meadows", "tower"):
        if not os.path.exists(os.path.join(a.src, "place_%s.png" % need)):
            sys.exit("missing %s" % os.path.join(a.src, "place_%s.png" % need))
    for name in a.only or REGIONS:
        im = MAKERS[name](a.src)
        path = os.path.join(a.out, "sky_%s.webp" % name)
        q = save_webp(im, path)
        print("%-22s %dx%d  q%d  %5.1f KB" % (os.path.basename(path), im.size[0], im.size[1], q,
                                               os.path.getsize(path) / 1000.0))
    if a.sheet:
        os.makedirs(a.sheet, exist_ok=True)
        sheet(a.sheet, a.out)
        print("sheet and mocks in", a.sheet)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""The loading screen's picture, loading/ui_splash.webp: a 16:9 painting with the game's name lettered on it as the title
screen draws it (game/scripts/look_ui.gd `name_card`), and LOADING under where the page draws its bar.

    python3 -I tools/make_splash.py PAINTING [--quality 50]
"""
import argparse
import math
import pathlib

from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONT = ROOT / "game/fonts/badmen_brush.ttf"
SIZE = (1456, 816)
INK, PAPER, VERMILION = "#0D0F1A", "#EFE7D2", "#D23A2A"


def stroke(d, x, y, w, t):
    """The vermilion brush stroke of look_ui.gd `_stroke`."""
    for grow, colour in ((t * 0.3, INK), (0.0, VERMILION)):
        up, down = [], []
        for i in range(81):
            k = i / 80
            thick = max(1.0, t * (0.06 + 1.34 * math.sqrt(min(k * 5, 1)) - 1.3 * k**1.6) + grow * (1 - 0.6 * k))
            mx = x + w * k - grow * 0.4 * (1 - k)
            my = y + t * (0.9 * math.sin(k * math.pi) - 0.9 * k)
            up.append((mx, my - thick * (0.5 + 0.06 * math.sin(i * 1.15))))
            down.append((mx, my + thick * (0.5 + 0.1 * math.sin(i * 1.55))))
        d.polygon(up + down[::-1], fill=colour)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("painting", type=pathlib.Path)
    ap.add_argument("--quality", type=int, default=50)
    a = ap.parse_args()
    s = 2  # drawn at twice the size, for clean edges
    w, h = SIZE[0] * s, SIZE[1] * s
    im = Image.open(a.painting).convert("RGB").resize((w, h), Image.LANCZOS)
    # Night falls over the foot of the picture, where the bar and the word stand.
    night = Image.new("L", (1, h))
    night.putdata([int(235 * max(0.0, (y / h - 0.7) / 0.3)) for y in range(h)])
    im.paste(Image.new("RGB", (w, h), INK), (0, 0), night.resize((w, h)))
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(str(FONT), int(w * 0.075))
    name, number = "BONSAI BADMEN ", "44"
    w1, w2 = d.textlength(name, font=f), d.textlength(number, font=f)
    x, y = (w - w1 - w2) / 2, h * 0.42
    stroke(d, x - f.size * 0.35, y + f.size * 0.3, w1 + w2 + f.size * 0.7, f.size * 0.3)
    edge = f.size // 11
    d.text((x, y), name, font=f, fill=PAPER, anchor="ls", stroke_width=edge, stroke_fill=INK)
    d.text((x + w1, y), number, font=f, fill=VERMILION, anchor="ls", stroke_width=edge, stroke_fill=INK)
    d.text((w / 2, h * 0.952), "LOADING", font=ImageFont.truetype(str(FONT), int(h * 0.026)), fill=PAPER, anchor="mm")
    out = ROOT / "loading/ui_splash.webp"
    im.resize(SIZE, Image.LANCZOS).save(out, "WEBP", quality=a.quality, method=6)
    print(out.relative_to(ROOT), out.stat().st_size, "bytes")


if __name__ == "__main__":
    main()

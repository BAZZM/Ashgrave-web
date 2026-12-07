#!/usr/bin/env python3
"""Cut the effect shapes the game animates out of the Midjourney fx picks (game/scripts/fx.gd).

The fx picks are sheets of small stills on black. The game needs one shape from a few of them, as an intensity map:
black is nothing, the faint glow round a shape is its ink rim, the body its accent colour, the hottest part its core.
`fx.gd` draws the map in the palette by thresholds and moves the thresholds to animate it (a wipe, then erosion), so
the file holds no colour. Each is a small lossy greyscale WebP in game/art/ (`Art.tex("fx_hit_slash")`).

    python3 -I tools/fx_prep.py [PICKS_DIR]      # default /mnt/project-files/midjourney/picks/; --out DIR to try
"""
import argparse
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent

# id: (pick, crop box in the pick, boxes to blank (labels), turn in degrees counter-clockwise, size out)
# The slashes are turned so the stroke runs from left (where it starts) to right (where it ends): fx.gd wipes along u.
CUTS = {
    "fx_hit_slash": ("fx_hit_slash.png", (64, 0, 150, 120), [], -90, (256, 128)),
    "fx_heavy_slash": ("fx_heavy_slash.png", (30, 0, 196, 194), [], -52, (256, 128)),
    "fx_blood": ("fx_blood.png", (196, 0, 388, 190), [], 0, (128, 128)),
    "fx_parry": ("fx_parry.png", (96, 34, 290, 190), [(96, 34, 140, 60)], 0, (128, 128)),
    "fx_ember_bolt": ("fx_ember_bolt.png", (14, 0, 192, 110), [], 180, (256, 128)),
}


def shape(src: Path, box, blank, turn, size, threshold=0.06):
    im = Image.open(src).convert("RGB")
    a = np.asarray(im).astype(np.float32) / 255.0
    for b in blank:
        a[b[1]:b[3], b[0]:b[2]] = 0.0
    a = a[box[1]:box[3], box[0]:box[2]]
    lum = a[..., 0] * 0.2126 + a[..., 1] * 0.7152 + a[..., 2] * 0.0722
    v = 0.5 * a.max(axis=2) + 0.5 * lum  # a red glow keeps some weight, a white core reads 1
    v = np.clip((v - threshold) / (1.0 - threshold), 0.0, 1.0)
    g = Image.fromarray((v * 255).astype(np.uint8), "L")
    if turn:
        g = g.rotate(turn, resample=Image.BICUBIC, expand=True)
    arr = np.asarray(g)
    ys, xs = np.where(arr > 8)
    g = g.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    # Fit inside `size` with a 4 px margin, centred; the rest is black.
    w, h = size
    k = min((w - 8) / g.width, (h - 8) / g.height)
    g = g.resize((max(1, round(g.width * k)), max(1, round(g.height * k))), Image.LANCZOS)
    out = Image.new("L", size, 0)
    out.paste(g, ((w - g.width) // 2, (h - g.height) // 2))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("picks", nargs="?", default="/mnt/project-files/midjourney/picks/")
    ap.add_argument("--out", default=str(ROOT / "game" / "art"))
    ap.add_argument("--quality", type=int, default=80)
    o = ap.parse_args()
    out = Path(o.out)
    out.mkdir(parents=True, exist_ok=True)
    total = 0
    for art_id, (pick, box, blank, turn, size) in CUTS.items():
        img = shape(Path(o.picks) / pick, box, blank, turn, size)
        buf = io.BytesIO()
        img.save(buf, "WEBP", quality=o.quality, method=6)
        (out / (art_id + ".webp")).write_bytes(buf.getvalue())
        total += len(buf.getvalue())
        print("%s.webp %dx%d %d bytes" % (art_id, size[0], size[1], len(buf.getvalue())))
    print("total %d bytes" % total)


if __name__ == "__main__":
    sys.exit(main())

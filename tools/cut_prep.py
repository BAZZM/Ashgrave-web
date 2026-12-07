#!/usr/bin/env python3
"""Cutscene stills, the boss title card and boss portraits: Midjourney PNGs to WebP (docs/CONTENT_DATA.md, "Cutscenes").

    python3 -I tools/cut_prep.py still /path/picks/cut_wake_1.png [...]       # 1280 wide, quality 70 -> art/<id>.webp
    python3 -I tools/cut_prep.py card /path/picks/ui_boss_card_v2.png          # white keyed to alpha, 960 wide -> game/art/ui_boss_card.webp
    python3 -I tools/cut_prep.py portrait /path/picks/boss_regent_portrait.png regent [--stream]
                                                                                # 288 px square, quality 70 -> art/portrait_<id>.webp (moved out of the pack 7 Dec: download limit)

Where the files go. The stills (about 1.4 MB for 15) do not fit the pack's download limit, so they live at the site
root in art/ and the page fetches each one only when a cutscene shows it (game/scripts/cutscene.gd); a still copied into
game/art/ instead is read from the pack first, with no code change. The card and the portraits of the guardians are
in the pack (game/art/), because a duel shows them at once; --stream puts a portrait in art/ (for bosses the game does
not have yet). Prints the bytes of every file written. -I because the pictures are downloaded data.
"""
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PACKED = ROOT / "game" / "art"
STREAMED = ROOT / "art"


def save(img, path, quality, alpha=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    b = io.BytesIO()
    img.save(b, "WEBP", quality=quality, method=6, exact=alpha)
    path.write_bytes(b.getvalue())
    print("%-48s %4dx%-4d %7d bytes" % (path.relative_to(ROOT), img.width, img.height, len(b.getvalue())))
    return len(b.getvalue())


def still(src):
    im = Image.open(src).convert("RGB")
    w = 1280
    im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    return save(im, STREAMED / (Path(src).stem + ".webp"), 70)


def card(src):
    """The brush slash on white: white becomes clear. The slash's ink and red have a low green, so the green channel
    (and blue) gives the cover; the colour is then taken out of the white it was painted over."""
    px = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
    lo = np.minimum(px[..., 1], px[..., 2])
    a = np.clip((255.0 - lo) / 255.0 * 1.15 - 0.04, 0.0, 1.0)[..., None]
    col = np.clip((px - (1.0 - a) * 255.0) / np.maximum(a, 0.01), 0, 255)
    col = np.where(a > 0.01, col, np.array([179.0, 18.0, 27.0]))  # clear pixels keep the slash colour: no white halo
    im = Image.fromarray(np.dstack([col, a[..., 0] * 255.0]).astype(np.uint8), "RGBA")
    w = 960
    im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    return save(im, PACKED / "ui_boss_card.webp", 70, alpha=True)


def portrait(src, pid, stream):
    im = Image.open(src).convert("RGB").resize((288, 288), Image.LANCZOS)
    return save(im, (STREAMED if stream else PACKED) / ("portrait_%s.webp" % pid), 70)


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    kind, rest = argv[0], argv[1:]
    if kind == "still":
        total = sum(still(p) for p in rest)
        print("total %d bytes in %d stills" % (total, len(rest)))
    elif kind == "card":
        card(rest[0])
    elif kind == "portrait":
        portrait(rest[0], rest[1], "--stream" in rest)
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

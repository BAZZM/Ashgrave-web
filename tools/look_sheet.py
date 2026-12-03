#!/usr/bin/env python3
"""Contact sheets and small copies of screenshots (lane B1: docs/audit/visual, docs/art).

  python3 tools/look_sheet.py sheet OUT.webp --cols=4 --cell=640 [--labels=a,b,c] [--title=TEXT] [--q=80] IMG...
      one image: the pictures in a grid, each scaled to --cell pixels wide, a caption under each
      (--labels, or the file names)
  python3 tools/look_sheet.py copy OUTDIR --max=1280 [--q=80] IMG...
      each picture scaled down to at most --max pixels wide and saved as OUTDIR/<name>.webp

Needs Pillow. Reads PNG, writes WebP.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont


def font(size):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def main():
    mode = sys.argv[1]
    out = sys.argv[2]
    opt = {"cols": "4", "cell": "640", "labels": "", "title": "", "q": "80", "max": "1280"}
    files = []
    for a in sys.argv[3:]:
        if a.startswith("--") and "=" in a:
            k, v = a[2:].split("=", 1)
            opt[k] = v
        else:
            files.append(a)
    q = int(opt["q"])
    if mode == "copy":
        os.makedirs(out, exist_ok=True)
        for f in files:
            im = Image.open(f).convert("RGB")
            m = int(opt["max"])
            if im.width > m:
                im = im.resize((m, round(im.height * m / im.width)), Image.LANCZOS)
            im.save(os.path.join(out, os.path.splitext(os.path.basename(f))[0] + ".webp"), "WEBP", quality=q, method=6)
        return
    cols = int(opt["cols"])
    cell = int(opt["cell"])
    labels = opt["labels"].split(",") if opt["labels"] else [os.path.splitext(os.path.basename(f))[0] for f in files]
    ims = []
    for f in files:
        im = Image.open(f).convert("RGB")
        ims.append(im.resize((cell, round(im.height * cell / im.width)), Image.LANCZOS))
    rows = (len(ims) + cols - 1) // cols
    cap = max(22, cell // 22)
    fnt = font(cap - 6)
    pad = 8
    row_h = [max(im.height for im in ims[r * cols:(r + 1) * cols]) for r in range(rows)]
    top = (cap + 14) if opt["title"] else 0
    W = cols * cell + (cols + 1) * pad
    H = top + sum(row_h) + rows * (cap + pad) + pad
    sheet = Image.new("RGB", (W, H), (22, 21, 22))
    d = ImageDraw.Draw(sheet)
    if opt["title"]:
        d.text((pad, 6), opt["title"], fill=(232, 222, 200), font=font(cap))
    y = top + pad
    for r in range(rows):
        for c in range(cols):
            i = r * cols + c
            if i >= len(ims):
                break
            x = pad + c * (cell + pad)
            sheet.paste(ims[i], (x, y))
            d.text((x + 2, y + row_h[r] + 2), labels[i] if i < len(labels) else "", fill=(207, 198, 180), font=fnt)
        y += row_h[r] + cap + pad
    sheet.save(out, "WEBP", quality=q, method=6)
    print(out, sheet.size, os.path.getsize(out))


main()

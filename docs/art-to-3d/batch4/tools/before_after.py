"""Before/after sheet from rig_poses sheets (5 columns x 2 rows of 420x560 tiles; front row on top).

    python before_after.py OUT.jpg BEFORE_DIR AFTER_DIR ID [ID ...]

One row per figure: bind, Walking_A, Running_A (front) before | the same after, at half size, with labels.
"""
import os
import sys

from PIL import Image, ImageDraw

OUT, BD, AD, ids = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
TW, TH, COLS = 420, 560, (0, 2, 3)
s = 0.5
tw, th = int(TW * s), int(TH * s)
W = tw * 6 + 20
sheet = Image.new("RGB", (W, 40 + th * len(ids)), (40, 40, 44))
d = ImageDraw.Draw(sheet)
d.text((10, 12), "BEFORE: bind / walk / run (front)", fill=(230, 230, 230))
d.text((tw * 3 + 30, 12), "AFTER (polish): bind / walk / run (front)", fill=(230, 230, 230))
for r, i in enumerate(ids):
    for k, dd in enumerate((BD, AD)):
        im = Image.open(os.path.join(dd, f"{i}_poses_arm40.png")).convert("RGB")
        for c, col in enumerate(COLS):
            t = im.crop((col * TW, 0, col * TW + TW, TH)).resize((tw, th))
            sheet.paste(t, (k * (tw * 3 + 20) + c * tw, 40 + r * th))
    d.text((6, 44 + r * th), i, fill=(255, 220, 120))
sheet.save(OUT, quality=85)
print("wrote", OUT, sheet.size)

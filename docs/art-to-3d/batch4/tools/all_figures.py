"""Stack the front row of each figure's pose sheet into one sheet, labelled.

    python all_figures.py OUT.png RIG_DIR ID [ID ...]
"""
import os
import sys

from PIL import Image, ImageDraw

OUT, D, ids = sys.argv[1], sys.argv[2], sys.argv[3:]
rows = [Image.open(os.path.join(D, f"{i}_poses_arm40.png")).convert("RGB") for i in ids]
W, TH = rows[0].width, rows[0].height // 2
sheet = Image.new("RGB", (W, TH * len(rows)))
d = ImageDraw.Draw(sheet)
for k, (i, im) in enumerate(zip(ids, rows)):
    sheet.paste(im.crop((0, 0, W, TH)), (0, k * TH))
    d.text((8, k * TH + 6), i, fill=(255, 220, 120))
sheet.save(OUT)
print("wrote", OUT, sheet.size)

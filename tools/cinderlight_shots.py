#!/usr/bin/env python3
"""The Cinderlight golden shots (docs/art/cinderlight/, docs/ART_BIBLE.md section 12).

  python3 tools/cinderlight_shots.py jobs OUT.json [--look=a] [--sizes=1920x1080,817x645]
      the job list for tools/look_shots.js: every region, the tower, a solo and a pack duel, the title and the menus
  node tools/look_shots.js --jobs=OUT.json --out=DIR --conc=2          (DIR outside the repo; build first)
  python3 tools/cinderlight_shots.py pack DIR [docs/art/cinderlight]
      DIR/*.png to WebP in the docs folder, and one contact sheet of the 817x645 set

Needs Pillow for `pack`. `--look=` with an empty value makes the same list in the current look, for comparison.
"""
import json
import os
import sys

G = lambda name: ["--golden=" + name]
SHOT = ["--shot=/tmp/none.png"]
# name, game args, what to wait for (a console regex or seconds), seconds after, keys to press, caption
SCENES = [
    ("title", [], 30, 1.0, [], "Title"),
    ("land-hearthvale", G("b1-vale"), "GOLDEN ready", 1.5, [], "Hearthvale"),
    ("land-meadows", G("cl-meadow"), "GOLDEN ready", 1.5, [], "The Meadows"),
    ("land-greywood", G("cl-forest"), "GOLDEN ready", 1.5, [], "Greywood"),
    ("land-mirefen", G("cl-marsh"), "GOLDEN ready", 1.5, [], "Mirefen"),
    ("land-scar", G("cl-quarry"), "GOLDEN ready", 1.5, [], "The Scar"),
    ("land-ruins", G("cl-ruins"), "GOLDEN ready", 1.5, [], "The Old Ruins"),
    ("land-ashlands", G("b1-land"), "GOLDEN ready", 1.5, [], "The Ashlands"),
    ("tower-hall", G("tower-hall"), "GOLDEN ready", 1.5, [], "The Ashgrave: Ash Gate"),
    ("tower-tier2", SHOT + ["--shot-when=world", "--floor=2"], 34, 1.0, [], "The Cisterns"),
    ("tower-tier3", SHOT + ["--shot-when=world", "--floor=3"], 34, 1.0, [], "The Foundry"),
    ("tower-tier4", SHOT + ["--shot-when=world", "--floor=4"], 34, 1.0, [], "The Rookery"),
    ("tower-tier5", SHOT + ["--shot-when=world", "--floor=5"], 34, 1.0, [], "The Pyre Court"),
    ("duel-solo", SHOT + ["--shot-when=pvp", "--at=-112,40", "--g3duel=3.14", "--g3foe=bandit", "--g3empty", "--g3hud"], "G3SHOT full", 1.0, [], "Duel on the land"),
    ("duel-pack", G("duel-hud") + ["--wild=thrall", "--pack=2"], "GOLDEN ready", 1.5, [], "Pack duel (arena)"),
    ("duel-tower", G("duel-mid") + ["--kind=guardian", "--floor=3"], "GOLDEN ready", 1.5, [], "Guardian, the Foundry"),
    ("menu-bag", SHOT + ["--shot-when=pvp", "--at=0,36"], 32, 1.0, ["KeyI"], "Bag"),
    ("menu-map", SHOT + ["--shot-when=pvp", "--at=0,36"], 32, 1.0, ["KeyM"], "Map"),
    ("menu-skills", SHOT + ["--shot-when=pvp", "--at=0,36"], 32, 1.0, ["KeyK"], "Skills"),
    ("menu-quests", SHOT + ["--shot-when=pvp", "--at=0,36"], 32, 1.0, ["KeyJ"], "Quests"),
    ("menu-shop", SHOT + ["--shot-when=shop", "--floor=1"], 36, 0.8, [], "Shop"),
    ("land-village-hud", SHOT + ["--shot-when=pvp", "--at=0,36"], 32, 1.0, [], "Hearthvale, as played"),
]
# Only these are kept at 1920x1080 (the brief's list; the rest are 817x645 only, to stay under 4 MB).
BIG = ["title", "land-", "tower-hall", "duel-solo", "duel-pack", "menu-bag", "menu-map"]


def jobs(out, look, sizes):
    js = []
    for size in sizes:
        w, h = [int(v) for v in size.split("x")]
        for name, args, wait, after, keys, _cap in SCENES:
            if w > 1000 and not any(name.startswith(b) for b in BIG) or (w > 1000 and name == "land-village-hud"):
                continue
            a = list(args) + (["--look=" + look] if look else [])
            j = {"name": "%s-%d" % (name, w), "w": w, "h": h, "args": a, "query": "quality=full", "wait": wait, "after": after}
            if keys:
                j["steps"] = [{"key": k} for k in keys] + [{"sleep": 1.5}]
            js.append(j)
    with open(out, "w") as f:
        json.dump(js, f, indent=1)
    print("%d jobs -> %s" % (len(js), out))


def pack(src, dst):
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(dst, exist_ok=True)
    total = 0
    cells = []
    for name, _a, _w, _af, _k, cap in SCENES:
        for w in (1920, 817):
            p = os.path.join(src, "%s-%d.png" % (name, w))
            if not os.path.exists(p):
                continue
            im = Image.open(p).convert("RGB")
            o = os.path.join(dst, "%s-%d.webp" % (name, w))
            im.save(o, "WEBP", quality=70 if w > 1000 else 78, method=6)
            total += os.path.getsize(o)
            if w == 817:
                cells.append((im, cap))
    cols, cw = 5, 480
    ch = int(cw * 645 / 817)
    rows = (len(cells) + cols - 1) // cols
    pad, lab = 6, 26
    sheet = Image.new("RGB", (cols * (cw + pad) + pad, rows * (ch + lab + pad) + pad), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    fp = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    font = ImageFont.truetype(fp, 15) if os.path.exists(fp) else ImageFont.load_default()
    for i, (im, cap) in enumerate(cells):
        x = pad + (i % cols) * (cw + pad)
        y = pad + (i // cols) * (ch + lab + pad)
        sheet.paste(im.resize((cw, ch), Image.LANCZOS), (x, y))
        d.text((x + 4, y + ch + 4), cap, fill=(207, 198, 180), font=font)
    o = os.path.join(dst, "contact-sheet.webp")
    sheet.save(o, "WEBP", quality=74, method=6)
    total += os.path.getsize(o)
    print("%d pictures in the sheet; %.2f MB in %s" % (len(cells), total / 1048576.0, dst))


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in ("jobs", "pack"):
        print(__doc__)
        sys.exit(2)
    if sys.argv[1] == "jobs":
        look, sizes = "a", ["1920x1080", "817x645"]
        for a in sys.argv[3:]:
            if a.startswith("--look="):
                look = a[7:]
            if a.startswith("--sizes="):
                sizes = a[8:].split(",")
        jobs(sys.argv[2], look, sizes)
    else:
        pack(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(__file__), "..", "docs", "art", "cinderlight"))


if __name__ == "__main__":
    main()

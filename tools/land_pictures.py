#!/usr/bin/env python3
"""The lands' pictures on the scroll (game/scripts/world_hud_lands.gd): art/land_<id>.webp, outside the packs.

    python3 tools/land_pictures.py            # the lands that have no picture yet
    python3 tools/land_pictures.py spa dale   # these again

Photographs the built game (run tools/build.py first; needs playwright, as tools/smoke.js does). A new land wants a row in
VIEWS: where to stand (x, z) and which way to look (degrees; 0 is north), and a line in game/data/scroll.json.
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
VIEWS = {
    "village": "0,36,0", "meadow": "26,-34,0", "forest": "-140,-22,0", "marsh": "-172,176,0", "quarry": "166,20,-10",
    "ruins": "176,-184,0", "ashlands": "6,-176,0", "spa": "330,96,0", "dale": "322,34,60", "moor": "366,160,-64",
    "strid": "266,-152,20", "brim": "506,14,-60", "cove": "450,-116,0", "edge": "300,322,0", "nab": "566,292,0",
}
FRAME = (80, 0, 880, 450)  # less sky at the sides and less ground: the thing looked at fills the coin
SIZE = (320, 180)


def main() -> int:
    lands = json.loads((ROOT / "game/data/scroll.json").read_text())["lands"]
    ids = sys.argv[1:] or [b for b in lands if not (ROOT / f"art/land_{b}.webp").is_file()]
    if not ids:
        print("every land has its picture")
        return 0
    with tempfile.TemporaryDirectory() as tmp:
        jobs = [{"name": b, "w": 960, "h": 540, "query": "quality=full", "wait": "GOLDEN ready", "after": 6,
                 "args": [f"--golden=at:{VIEWS[b]}", "--goldhide", "--booky=2"]} for b in ids]
        (Path(tmp) / "jobs.json").write_text(json.dumps(jobs))
        subprocess.run(["node", str(ROOT / "tools/look_shots.js"), f"--jobs={tmp}/jobs.json", f"--out={tmp}/out", "--conc=2"], check=False)
        bad = 0
        for b in ids:
            png = Path(tmp) / "out" / f"{b}.png"
            if png.is_file():
                Image.open(png).convert("RGB").crop(FRAME).resize(SIZE, Image.LANCZOS).save(ROOT / f"art/land_{b}.webp", quality=64, method=6)
            else:
                bad += 1
                print("no picture of", b)
    print(f"{len(ids) - bad} of {len(ids)} pictures made")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())

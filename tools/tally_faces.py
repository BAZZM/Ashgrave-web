#!/usr/bin/env python3
"""The tally's pictures of foes (world_hud_tally.gd): head and shoulders of everyone the tally can list, as art/face_<id>.webp.

The page asks only for the names in game/data/faces.json, which this keeps in step with the files.

Taken of the game's own figures (`--looktest=proof-faces`, rig_proof.gd) in headless Chromium, cut out of their ground and
framed by the head, so a new foe needs no drawing: run this and commit what it writes. Without a picture the tally shows
the foe as an ink mask, so nothing breaks before then. The files lie outside the pack and are fetched as a page shows them.

  python3 tools/build.py && python3 tools/tally_faces.py            only those with no picture yet
  python3 tools/tally_faces.py thrall gaz                           these again

Needs Pillow, numpy and Playwright's Chromium (`npm ci` in tools/). About three seconds a figure.
"""
import base64
import io
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SIZE = 128
INK = (13, 15, 26)
BARE = {"dashi", "mayor_both", "lesser1", "lesser4", "precentor", "knocker_up", "abbess", "lesser3", "guardian2", "gytrash"}  # who holds a weapon before the face: pictured without it


def everyone() -> list:
    foes = json.loads((ROOT / "game/data/foes.json").read_text())
    rig = json.loads((ROOT / "game/data/rig.json").read_text())["figures"]
    ids = list(foes["wild"]) + list(foes["quest"]) + list(foes["roaming"])
    ids += [f"{kind}{tier}" for kind in ("guardian", "elite") for tier in range(1, 6)]
    return [i for i in ids if i in rig] + [f"lesser{tier}" for tier in range(1, 6)]


def cut(png: bytes, x: int, y: int) -> Image.Image:
    a = np.asarray(Image.open(io.BytesIO(png)).convert("RGB")).astype(int)
    solid = (np.abs(a - a[4, 4]).sum(axis=2) > 60)
    # Embers and petals drift across the picture: only what is joined to the figure counts.
    joined = Image.fromarray((solid * 255).astype(np.uint8)).copy()
    seed = next(((x, v) for v in range(y, a.shape[0]) if solid[v, x]), None)
    if seed:
        ImageDraw.floodfill(joined, seed, 128)
        solid = np.asarray(joined) == 128
    rows = np.flatnonzero(solid[:y, max(x - 160, 0):x + 160].sum(axis=1) > 2)
    top = int(rows[0]) if len(rows) else 0
    if y - top < 60:  # a body bent lower than its neck was read at
        top = int(np.flatnonzero(solid[:, x - 45:x + 45].sum(axis=1) > 2)[0])
        y = top + 130
    cols = np.flatnonzero(solid[top:y, :].sum(axis=0) > 2)
    head = y - top
    wide = 2 * max(x - int(cols[0]), int(cols[-1]) - x) if len(cols) else head
    side = int(min(max(head * 1.65, min(wide, head * 2.1) * 1.04, a.shape[0] * 0.37), a.shape[0] - top + 8))
    rgba = np.dstack([a, solid * 255]).astype(np.uint8)
    pink = solid & (a[..., 0] > a[..., 1] + 70) & (a[..., 2] > a[..., 1] + 70)  # the ground's colour in the ink line
    rgba[pink, :3] = INK
    rgba[~solid, :3] = INK
    im = Image.fromarray(rgba)
    left, up = x - side // 2, top - int(side * 0.04)
    im = im.crop((left, up, left + side, up + side))
    return im.resize((SIZE, SIZE), Image.LANCZOS)


def main() -> int:
    ids = [a for a in sys.argv[1:] if not a.startswith("--")] or [i for i in everyone() if not (ROOT / f"art/face_{i}.webp").is_file()]
    bad = 0
    for k in range(0, len(ids), 12):
        some = ids[k:k + 12]
        out = subprocess.run(["node", str(ROOT / "tools/tally_faces.js"), ",".join(i + "!" * (i in BARE) for i in some)], capture_output=True, text=True).stdout
        got = {}
        for line in out.splitlines():
            if line.startswith("FACE "):
                _, name, x, y, b64 = line.split(" ", 4)
                got[name] = cut(base64.b64decode(b64), int(x), int(y))
            elif line.strip():
                print(line)
        for name in some:
            box = got[name].getbbox() if name in got else None
            if box and box[1] < SIZE * 0.2:  # a head that hangs low was taken before its figure stood still: once more does it
                got[name].save(ROOT / f"art/face_{name}.webp", quality=80, method=6)
            else:
                bad += 1
                print("no picture of", name)
    have = sorted(f.stem[5:] for f in (ROOT / "art").glob("face_*.webp"))
    (ROOT / "game/data/faces.json").write_text(json.dumps({"faces": have}) + "\n")
    print(f"{len(ids) - bad} of {len(ids)} pictures made")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())

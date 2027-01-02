#!/usr/bin/env python3
"""A comparison sheet of figures as the game draws them, a row a view, in one picture.

    python3 tools/figure_sheet.py OUT.png --figs=start#1,start#2,bandit [--yaws=0,180] [--args="--proof-pose=right"]
        [--small=0.33]   the same row again at that size under it: what is left of them from far off
        [--sil=1]        and blackened: the outline alone
        [--size=1280x420] [--quality=full|safe] [--fresh=1]

The look-test site is kept in /tmp/figure-site-<repo folder> (models/ is a link, so a new piece shows at once) and is built again when a
file of game/ is newer than it. OUT must be outside the repo. Needs Pillow."""
import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

here = Path(__file__).resolve().parent
root = here.parent
sys.path.insert(0, str(here))
import build

out = Path(sys.argv[1]).resolve()
opt = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
site = Path(opt.get("site", "/tmp/figure-site-" + root.name))


def make():
    shutil.rmtree(site, ignore_errors=True)
    site.mkdir(parents=True)
    for f in root.iterdir():
        if f.is_file() and not f.name.startswith(("game_", "desk_", "land_", "halls_", "east_", "sea_", "lantern_", "robots_")):
            shutil.copy2(f, site)
    for d in ("art", "loading", "audio", "models"):
        (site / d).symlink_to(root / d)
    shutil.copytree(root / "game", site / "game")
    build.ROOT, build.GAME, build.INDEX = site, site / "game", site / "index.html"
    argv, sys.argv = sys.argv, ["build.py", "--looktest"]
    build.main()
    sys.argv = argv
    (site / "stamp").write_text("")


stamp = site / "stamp"
if opt.get("fresh") or not stamp.exists() or any(f.stat().st_mtime > stamp.stat().st_mtime for f in (root / "game").rglob("*") if f.is_file()):
    make()
w, h = map(int, opt.get("size", "1280x420").split("x"))
yaws = opt.get("yaws", "0,180").split(",")
jobs = [{"name": f"yaw{y}", "w": w, "h": h, "query": "quality=" + opt.get("quality", "full"), "wait": "PROOF dressed", "after": float(opt.get("after", 2)), "echo": "ERROR",
         "args": ["--looktest=proof-line", "--rig", "--proof-figs=" + opt["figs"], "--proof-yaw=" + y] + opt.get("args", "").split()} for y in yaws]
tmp = out.parent / (out.stem + "_parts")
tmp.mkdir(parents=True, exist_ok=True)
(tmp / "jobs.json").write_text(json.dumps(jobs))
subprocess.run(["node", str(here / "look_shots.js"), f"--jobs={tmp/'jobs.json'}", f"--out={tmp}", "--conc=" + opt.get("conc", "2"), "--timeout=100", f"--root={site}"], check=True)
rows = []
for y in yaws:
    p = Image.open(tmp / f"yaw{y}.png").convert("RGB")
    rows.append(p)
    if opt.get("small"):
        k = float(opt["small"])
        rows.append(p.resize((int(w*k), int(h*k)), Image.LANCZOS))
sheet = Image.new("RGB", (w, sum(r.height for r in rows)), "#20242e")
y = 0
for r in rows:
    sheet.paste(r, (0, y))
    y += r.height
sheet.save(out)
print(out)

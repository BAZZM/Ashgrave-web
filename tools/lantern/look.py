"""Pictures and measurements of the Lantern House's room and of the cast, the same way for any commit. From the repo root:

  python3 tools/lantern/look.py OUTDIR [--rev=REV] [--only=room,cast,table,ranks] [--timeout=420]

Builds a look-test pack of REV's game/ (left out: the files as they stand) in a temporary copy of the site, so nothing in
the repo is written, and takes the pictures with tools/look_shots.js. The pack holds room_look.gd beside the game's own
scripts. OUTDIR must be outside the repo. The room's numbers are the lines ROOM in OUTDIR/results.json, printed at the end.
"""
import io
import json
import shutil
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parent.parent
sys.path.insert(0, str(here.parent))
import build

out = Path(next(a for a in sys.argv[1:] if not a.startswith("--"))).resolve()
opt = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
only = opt.get("only", "room,cast")

VIEWS = ["left", "right", "seat3", "seat1", "seat2", "seat0", "wheel"]  # after the first; room_look.gd turns to the next at N
ROOM = [("start", VIEWS), ("late", VIEWS), ("safe", [])]
WEAR = {"start": [], "safe": [], "late": ["--equip=red_margin,page_mask,folded_robe", "--room-guest=hay_reaper"]}  # seat 2: a villager, or a friend
LINE = ["--looktest=proof-line", "--rig"]
CAST = [("heir", LINE + ["--proof-figs=start#1,duelist#3,warden#6"]), ("others", LINE + ["--proof-figs=npc_villager0,bandit,guardian3"]),
        ("strike", LINE + ["--proof-figs=start#1,duelist#3,warden#6,bandit", "--proof-pose=right"]),
        ] + [("face-" + n, LINE + ["--proof-near=2.5", "--proof-figs=" + f]) for n, f in (
            ("start", "start#1"), ("mid", "duelist#3"), ("late", "warden#6"), ("villager", "npc_villager0"), ("enemy", "bandit"), ("boss", "guardian3"))] + [
        ("land-" + n, ["--goldequip=" + w, "--golden=at:0,34,0", "--foes=bandit,thrall"]) for n, w in (("start", "iron_longsword"), ("mid", "twin_fangs,duelists_hood,duelists_leathers"),
        ("late", "wardens_brand,watchers_helm,wardens_plate"))]  # as played: the land's own camera behind the heir
jobs = []
if "room" in only:
    for n, views in ROOM:
        steps = [{"shot": "table"}]
        for v in views:
            steps += [{"key": "n"}, {"sleep": 4}, {"shot": v}]
        jobs.append({"name": "room-" + n, "w": 1280, "h": 720, "query": "quality=" + ("safe" if n == "safe" else "full"), "args": ["--room"] + WEAR[n], "wait": "ROOM ready", "after": 1, "echo": "^ROOM", "steps": steps})
if "ranks" in only:  # the heir of each rank at the table: as played, close, from the side and from behind
    for lv in (1, 10, 25, 45, 70, 90):
        steps = [{"shot": "table"}]
        for v in VIEWS + ["side", "back"]:
            steps += [{"key": "n"}] + ([{"sleep": 4}, {"shot": v}] if v in ("seat0", "side", "back") else [{"sleep": .4}])
        jobs.append({"name": "rank%d" % lv, "w": 1280, "h": 720, "query": "quality=full", "args": ["--room", "--room-rank=%d" % lv], "wait": "ROOM ready", "after": 1, "echo": "^ROOM|ERROR", "steps": steps})
if "cast" in only:
    jobs += [{"name": "cast-" + n, "w": 1280, "h": 720, "query": "quality=full", "args": a, "wait": "GOLDEN ready" if n.startswith("land-") else "PROOF dressed", "after": 15 if n.startswith("land-") else 4, "echo": "^PROOF"} for n, a in CAST]
if "table" in only:  # the pages as played, steps of table_look.gd
    steps = [{"shot": "00-lobby"}]
    for i, v in enumerate(["deal", "turn", "flop", "lean", "end", "wheel", "spin", "landed", "bell", "decoy", "report", "bait", "friend", "invite", "online"]):
        steps += [{"key": "n", "hold": 400}, {"until": "TABLE %s ready" % v}, {"shot": "%02d-%s" % (i + 1, v)}]
    for n, w, h_, q in (("table", 1280, 720, "full"), ("phone", 844, 390, "safe")):
        jobs.append({"name": n, "w": w, "h": h_, "query": "quality=" + q, "args": ["--table"], "wait": "TABLE lobby ready", "after": 0.2, "echo": "^TABLE", "steps": steps})
if opt.get("job"):
    jobs = [j for j in jobs if j["name"] in opt["job"].split(",")]

with tempfile.TemporaryDirectory(prefix="room-look-") as tmp:
    site = Path(tmp) / "site"
    site.mkdir()
    for f in root.iterdir():
        if f.is_file() and not f.name.startswith(("game_", "desk_", "land_", "halls_", "east_", "sea_", "lantern_", "robots_")):
            shutil.copy2(f, site)
    for d in ("art", "loading", "audio", "models"):
        (site / d).symlink_to(root / d)
    if opt.get("rev"):
        tar = subprocess.run(["git", "-C", str(root), "archive", opt["rev"], "game"], check=True, capture_output=True).stdout
        tarfile.open(fileobj=io.BytesIO(tar)).extractall(site, filter="data")
    else:
        shutil.copytree(root / "game", site / "game")
    world = site / "game/scripts/overworld.gd"
    text = world.read_text()
    anchor = "func _ready() -> void:\n"
    assert text.count(anchor) == 1
    world.write_text(text.replace(anchor, anchor + '\tif "--room" in OS.get_cmdline_user_args():\n\t\tadd_child(load("res://scripts/room_look.gd").new())\n\tif "--table" in OS.get_cmdline_user_args():\n\t\tadd_child(load("res://scripts/table_look.gd").new())\n'))
    shutil.copy2(root / "game/scripts/rig_proof.gd", site / "game/scripts/rig_proof.gd")  # the camera is today's for any REV
    shutil.copy2(here / "room_look.gd", site / "game/scripts/room_look.gd")
    shutil.copy2(here / "table_look.gd", site / "game/scripts/table_look.gd")
    build.ROOT, build.GAME, build.INDEX = site, site / "game", site / "index.html"
    argv, sys.argv = sys.argv, ["build.py", "--looktest"]
    build.main()
    sys.argv = argv
    listed = Path(tmp) / "jobs.json"
    listed.write_text(json.dumps(jobs))
    code = subprocess.run(["node", str(root / "tools/look_shots.js"), "--jobs=%s" % listed, "--out=%s" % out, "--conc=%s" % opt.get("conc", "1"),
                           "--timeout=%s" % opt.get("timeout", "420"), "--root=%s" % site]).returncode
for name, row in json.loads((out / "results.json").read_text()).items():
    for line in row["lines"] if name.startswith("room-") else []:
        print(name, line)
sys.exit(code)

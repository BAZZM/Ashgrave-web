#!/usr/bin/env python3
"""When a blow is seen to land against when it counts: one real duel for each weapon family, natively, no window.

    GODOT_BIN=PATH python3 tools/contact_probe.py [--only=greatsword] [--out=FILE.json] [--args="--combat=tick"] [--jobs=2]

For every kind of blow it prints, in milliseconds from the moment the picture shows contact (the end of the strike's own
section of its clip): the number (health lost), the reaction, the freeze and the sparks. + is late: the game did it after
the blade was there; - is early. `real` is what the eye sees, hit-stop and slow motion included; `game` is the fight's own
clock. `blade to body` is from the blade's own line to the middle of the other body, in metres (up to about 0.45 is a touch),
`its best` the nearest it came and when (game ms from contact). For the foe's blows `window` and `perfect` are how long before the blow counts a parry is taken, on the game's clock.
The probe (tools/play_probe/contact.gd) goes into a scratch pack, never into the game.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import build  # noqa: E402
import desktop  # noqa: E402

FAMILIES = {"longsword": "iron_longsword", "twin": "twin_fangs", "greatsword": "prize_leek", "polearm": "watch_glaive", "chain": "hook_and_chain", "staff": "charm_staff", "scythe": "hay_reaper"}


def main() -> int:
    opt = {m.group(1): m.group(2) for m in (re.match(r"--(\w+)=(.*)$", a, re.S) for a in sys.argv[1:]) if m}
    godot = os.environ.get("GODOT_BIN") or str(desktop.template("linux"))
    files = dict(desktop.desktop_files())
    files["contact.gd"] = (HERE / "play_probe" / "contact.gd").read_bytes()
    files["project.godot"] = files["project.godot"].replace(b"[autoload]\n", b'[autoload]\n\nContact="*res://contact.gd"\n', 1)
    chosen = [f for f in FAMILIES if opt.get("only", "") in f]

    def one(fam: str) -> list:
        with tempfile.TemporaryDirectory() as home:
            env = dict(os.environ, HOME=home, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home, XDG_CACHE_HOME=home)
            r = subprocess.run([godot, "--headless", "--audio-driver", "Dummy", "--max-fps", "120", "--main-pack", str(pack), "res://scenes/duel.tscn", "--", "--offline", "--autoplay=idle",
                                "--wild=thrall", "--skills=20", "--equip=" + FAMILIES[fam], *opt.get("args", "").split()], capture_output=True, text=True, errors="replace", env=env, timeout=240)
        bad = [x for x in r.stdout.splitlines() + r.stderr.splitlines() if "SCRIPT ERROR" in x or "contact.gd" in x]
        for x in bad[:6]:
            print(fam, x, file=sys.stderr)
        rows = [json.loads(x[8:]) for x in r.stdout.splitlines() if x.startswith("CONTACT ")]
        if "CONTACTDONE" not in r.stdout:
            print("%s did not finish (%d rows)" % (fam, len(rows)), file=sys.stderr)
        return rows

    with tempfile.TemporaryDirectory() as tmp:
        pack = Path(tmp) / "contact.pck"
        pack.write_bytes(build.pack_files(sorted(files.items())))
        with ThreadPoolExecutor(int(opt.get("jobs", "1"))) as pool:
            rows = [r for part in pool.map(one, chosen) for r in part]
    if "out" in opt:
        Path(opt["out"]).write_text(json.dumps(rows, indent=0))

    def off(r: dict, what: str, clock: int) -> str:
        return "%+d" % round((r[what][clock] - r["contact"][clock]) * 1000) if what in r and "contact" in r else "-"

    print("| family | blow | number real/game | reaction | freeze | sparks | stopped for | swing to contact | blade to body at contact | its best | window / perfect |\n|---|---|---|---|---|---|---|---|---|---|---|")
    for r in rows:
        num = "parry" if r["what"].startswith("perfect") else "score" if "score" in r else "due" if "due" in r else "score"
        print("| %s | %s%s | %s / %s | %s | %s | %s | %d | %s | %s | %s | %s |" % (r["family"], r["what"], " (cut short)" if "cut_short" in r else "", off(r, num, 1), off(r, num, 0), off(r, "react", 1), off(r, "freeze", 1), off(r, "sparks", 1),
              round(r.get("stop", 0) * 1000), "%d" % round((r["contact"][0] - r["begin"][0]) * 1000) if "contact" in r else "never", "%.2f" % r["gap"] if "gap" in r else "-", "%.2f at %+d" % (r["best"], round((r["best_at"] - r["contact"][0]) * 1000)) if "best_at" in r and "contact" in r else "-", "%d / %d" % (round(r["window"] * 1000), round(r["perfect"] * 1000)) if "window" in r else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())

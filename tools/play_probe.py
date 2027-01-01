#!/usr/bin/env python3
"""Play the game as shipped with key, touch and mouse events, natively and with no window, and print what happened.

    python3 tools/play_probe.py route [--blade] [--xp=1] [--tables] [--straight] [--seed=N] [--miss=0.1]
    python3 tools/play_probe.py duels [--xp=1] [--miss=0.1] [--plan=win|idle|block] [--only=band] [--out=FILE.jsonl]
    python3 tools/play_probe.py walk --at=x,z --to=x,z [--straight]

The game's files of this checkout and tools/play_probe/probe.gd go into a scratch pack (dist/probe.pck, never committed),
run by Godot's own Linux release template (tools/desktop.py fetches it), with an empty save folder of its own and no
network (--offline). Nothing of the probe is in the game. --verbose prints the engine's lines too.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
import threading
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import build  # noqa: E402
import desktop  # noqa: E402

# The eight encounters of `duels`, in the order a hero meets them; the save goes from one to the next.
EIGHT = [("wild:thrall", ["--wild=thrall"]), ("wild:bandit", ["--wild=bandit"]), ("wild:poacher", ["--wild=poacher"]), ("party", ["--party=bandit,mender"]), ("wild:wight", ["--wild=wight"]),
         ("band:brothers", []), ("hall:still_water", ["--hall=still_water"]), ("guardian:1", ["--kind=guardian"])]
# Only when named with --only: a quest foe, whom the player asks with FIGHT.
ALSO = [("quest:white_doe", ["--questfoe=white_doe"])]

PACK = build.ROOT / "dist" / "probe.pck"


def pack() -> Path:
    files = dict(desktop.desktop_files())
    files["probe.gd"] = (HERE / "play_probe" / "probe.gd").read_bytes()
    files["project.godot"] = files["project.godot"].replace(b"[autoload]\n", b'[autoload]\n\nProbe="*res://probe.gd"\n', 1)
    PACK.parent.mkdir(exist_ok=True)
    PACK.write_bytes(build.pack_files(sorted(files.items())))
    return PACK


def play(args: list, secs: float, verbose: bool, scene: str = "") -> tuple:
    """One run of the packed game. Returns (it ended with DONE OK, its records)."""
    rows = []
    with tempfile.TemporaryDirectory() as home:
        env = dict(os.environ, APPDATA=home, LOCALAPPDATA=home, HOME=home, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home, XDG_CACHE_HOME=home)
        exe = desktop.template("windows" if os.name == "nt" else "linux")
        if os.name != "nt":
            exe.chmod(0o755)
        p = subprocess.Popen([str(exe), "--headless", "--audio-driver", "Dummy", "--main-pack", str(PACK), "--fixed-fps", "60", "--disable-render-loop", *([scene] if scene else []), "--", "--offline", *args],
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf8", errors="replace", env=env,
                             creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        ok = False
        t = threading.Timer(secs, p.kill)
        t.start()
        for line in p.stdout:
            ok = ok or " DONE OK" in line
            if line.startswith("PROBEJSON "):
                rows.append(json.loads(line[10:]))
                if not verbose:
                    continue
            if verbose or line.startswith(("PROBE", "SCRIPT ERROR", "UNSTUCK")) or " at: " in line and "res://" in line:
                print(line, end="", flush=True)
        p.wait()
        t.cancel()
    return ok, rows


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in ("route", "duels", "walk"):
        print(__doc__)
        return 2
    opt = {m.group(1): m.group(2) if m.group(2) is not None else "1" for m in (re.match(r"--([\w-]+)(?:=(.*))?$", a) for a in sys.argv[2:]) if m}
    verbose = opt.pop("verbose", None) is not None
    secs = float(opt.pop("timeout", "900"))
    only, out = opt.pop("only", ""), opt.pop("out", "")
    extra = ["--at=" + opt.pop("at")] if "at" in opt else []
    args = extra + ["--probe-%s=%s" % kv for kv in opt.items()]
    pack()
    if sys.argv[1] != "duels":
        return 0 if play(["--probe=" + sys.argv[1], *args], secs, verbose)[0] else 1
    good = True
    with tempfile.TemporaryDirectory() as tmp:
        for what, more in EIGHT + (ALSO if only else []):
            if only and only not in what:
                continue
            for go in range(3 if opt.get("plan", "win") == "win" else 1):
                ok, rows = play(["--probe=one", "--probe-what=" + what, "--probe-state=" + tmp + "/save", *args, *more], secs, verbose,
                                "" if what.startswith(("band", "hall", "quest")) else "res://scenes/duel.tscn")
                good = good and ok and bool(rows)
                if out and rows:
                    with open(out, "a") as f:
                        f.write(json.dumps({"what": what, "try": go + 1, **{n: opt.get(k, d) for n, k, d in (("xp_rate", "xp", "10"), ("miss", "miss", "0.1"), ("plan", "plan", "win"), ("seed", "seed", "1"))}, **rows[-1]}) + "\n")
                if rows and rows[-1].get("won"):
                    break
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Play the game as shipped with key, touch and mouse events, natively and with no window, and print what happened.

    python3 tools/play_probe.py route [--blade] [--lose=0] [--xp=1] [--tables] [--straight] [--seed=N] [--miss=0.1]
    python3 tools/play_probe.py duels [--xp=1] [--miss=0.1] [--plan=win|idle|block] [--only=band] [--out=FILE.jsonl]
    python3 tools/play_probe.py walk --at=x,z --to=x,z [--straight]
    python3 tools/play_probe.py campaign [--blade] [--minutes=15] [--seed=1] [--miss=0.1] [--fumble] [--lose=1|0] [--resume=DIR] [--save=DIR]

`campaign` is one continuous run from an empty save along the main story (tools/play_probe/campaign.gd): nothing granted, the
game's own XP rate. The save it ends with, timeline.json, input_trace.txt and campaign.json go to --save (default dist/campaign/seed1[-blade]);
--miss=0.5 is the share of blows left unanswered, in the fights of the lesson too with --fumble; --lose=0 never loses on purpose;
--shop=0 neither puts on better gear than it wears nor buys any (on by default: the smith's, when the purse holds the price).
--finish=spare takes the relic of the last floor and spares the Regent; --start=act3 begins from that test start (docs/TEST_START.md), not an empty save.
--quit=ending quits while the result of the last fight stands.
An ending's film is watched to its end with no key touched (--hurry taps through it and its end card): `end.films` in campaign.json says which lines were shown. Each resumed part says under `reload`
what differs between the game as it was quit and as it came back; `act` rows hold the road and the gear since the story's last boundary.
--resume=DIR goes on from such a folder and leaves it as it was. It fails (exit 1) on a hard stop, a crash or a script error.

The game's files of this checkout and tools/play_probe/probe.gd go into a scratch pack (dist/probe.pck, never committed),
run by Godot's own Linux release template (tools/desktop.py fetches it), with an empty save folder of its own and no
network (--offline). Nothing of the probe is in the game. --verbose prints the engine's lines too.
"""
import hashlib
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


CAMPAIGN = build.ROOT / "dist" / "campaign"


def pack(script: str = "probe.gd") -> Path:
    files = dict(desktop.desktop_files())
    files["campaign.gd"] = (HERE / "play_probe" / "campaign.gd").read_bytes()
    files["probe.gd"] = (HERE / "play_probe" / "probe.gd").read_bytes()
    files["project.godot"] = files["project.godot"].replace(b"[autoload]\n", b'[autoload]\n\nProbe="*res://%s"\n' % script.encode(), 1)
    PACK.parent.mkdir(exist_ok=True)
    PACK.write_bytes(build.pack_files(sorted(files.items())))
    return PACK


def play(args: list, secs: float, verbose: bool, scene: str = "", saved: dict = None, lines: list = None) -> tuple:
    """One run of the packed game. Returns (it ended with DONE OK, its records). `saved`: the files ({name: bytes}) put in its save
    folder first, and replaced by those it holds at the end. `lines`: every line it prints is added to it."""
    rows = []
    with tempfile.TemporaryDirectory() as home:
        env = dict(os.environ, APPDATA=home, LOCALAPPDATA=home, HOME=home, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home, XDG_CACHE_HOME=home)
        user = user_dir(Path(home))
        for name, data in (saved or {}).items():
            user.mkdir(parents=True, exist_ok=True)
            (user / name).write_bytes(data)
        exe = desktop.template("windows" if os.name == "nt" else "linux")
        if os.name != "nt":
            exe.chmod(0o755)
        p = subprocess.Popen([str(exe), "--headless", "--audio-driver", "Dummy", "--main-pack", str(PACK), "--fixed-fps", "60", "--disable-render-loop", *([scene] if scene else []), "--", "--offline", *args],
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf8", errors="replace", env=env,
                             creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        ok = False
        t = threading.Timer(secs, p.kill)
        t.start()
        try:
            for line in p.stdout:
                if lines is not None:
                    lines.append(line.rstrip("\n"))
                ok = ok or " DONE OK" in line
                if line.startswith("PROBEJSON "):
                    # (the engine writes a number it has not got, such as a blade never near, as inf or nan: no JSON)
                    rows.append(json.loads(re.sub(r":-?(inf|nan)\b", ":null", line[10:])))
                    if not verbose:
                        continue
                if verbose or line.startswith(("PROBE", "SCRIPT ERROR", "UNSTUCK")) or " at: " in line and "res://" in line:
                    print(line, end="", flush=True)
        finally:  # whatever went wrong here, no game is left running
            t.cancel()
            if sys.exc_info()[0]:
                p.kill()
            p.wait()
        if saved is not None:
            saved.clear()
            saved.update({f.name: f.read_bytes() for f in user.glob("*save*.json")})
    return ok, rows


def user_dir(home: Path) -> Path:
    """Where the game keeps its saves when its home is the throwaway folder `home`."""
    name = re.search(r'^config/name="(.*)"', (build.GAME / "project.godot").read_text(encoding="utf8"), re.M).group(1)
    return home / ("Godot" if os.name == "nt" else "godot") / "app_userdata" / name


def _row(text: str) -> dict:
    return json.loads(re.sub(r":-?(inf|nan)\b", ":null", text))


def campaign(opt: dict, secs: float, verbose: bool) -> int:
    came = Path(opt.pop("resume")).resolve() if "resume" in opt else None
    was = json.loads((came / "campaign.json").read_text(encoding="utf8")) if came else {}
    if came and (came / "data.json").is_file():
        was["data"] = json.loads((came / "data.json").read_text(encoding="utf8"))
    if came:
        opt = {**was["options"], **opt, "base": str(was["t"]), "lost": str(int(was["lost_once"]))}
    name = "seed%s%s" % (opt.get("seed", "1"), "-blade" if "blade" in opt else "")
    to = Path(opt.pop("save", came.with_name(came.name + "-next") if came else CAMPAIGN / name)).resolve()
    if to == came:
        sys.exit("--save must be another folder than --resume: the save an act began with is kept")
    if "app_userdata" in to.parts or to.exists() and any(to.iterdir()) and not (to / "campaign.json").is_file():
        sys.exit("%s holds something that is not a campaign of this probe: give another --save" % to)
    kept = "test_save.json" if "start" in opt else "save.json"
    saved = {kept: (came / kept).read_bytes()} if came else {}
    lines: list = []
    minutes = float(opt.get("minutes", "15"))
    pack("campaign.gd")
    start = ["--start=" + opt["start"]] if "start" in opt else []
    ok, _ = play(["--player=campaign", *start, *("--player-%s=%s" % kv for kv in opt.items())], secs or 120 + minutes * 60, verbose, "", saved, lines)
    rows = [_row(x[8:]) for x in lines if x.startswith("CAMPROW ")]
    end = next((_row(x[8:]) for x in lines if x.startswith("CAMPEND ")), {})
    errors = [x for i, x in enumerate(lines) if x.startswith("SCRIPT ERROR")]
    why = [] if ok else [end.get("how") or "the game stopped by itself, or ran out of real time"]
    why += ["%d script errors" % len(errors)] if errors else []
    why += ["no save was written"] if kept not in saved else []
    to.mkdir(parents=True, exist_ok=True)
    for f, data in saved.items():
        (to / f).write_bytes(data)
    data = {k: next((_row(x[len(k):]) for x in lines if x.startswith(k)), {}) for k in ("CAMPDATA ", "CAMPTHEN ")}
    head = {"passed": not why, "why": why, "options": {k: v for k, v in opt.items() if k not in ("base", "lost")}, "resumed_from": str(came) if came else None,
            "commit": subprocess.run(["git", "-C", str(build.ROOT), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip(),
            "xp_rate": rows[0].get("xp_rate") if rows else None, "granted": "nothing", "script_errors": errors, "t": end.get("t", rows[-1]["t"] if rows else 0), "lost_once": end.get("lost_once", False)}
    # the game alone, by what is in it: the same for two parts of a run means the same game, whatever was committed between them
    head["game"] = hashlib.sha256(b"".join(str(f.relative_to(build.GAME)).encode() + f.read_bytes() for f in sorted(build.GAME.rglob("*")) if f.is_file())).hexdigest()
    if came and was.get("data"):
        then, now = was["data"], data["CAMPTHEN "]
        head["reload"] = {k: [then.get(k), now.get(k)] for k in {**then, **now} if k != "stamp" and then.get(k) != now.get(k)}
    (to / "data.json").write_text(json.dumps(data["CAMPDATA "], ensure_ascii=False), encoding="utf8")
    (to / "campaign.json").write_text(json.dumps({**head, "end": end}, indent=1, ensure_ascii=False), encoding="utf8")
    (to / "timeline.json").write_text(json.dumps({**head, "timeline": rows}, indent=1, ensure_ascii=False), encoding="utf8")
    # every key and click with the time and the place, for a break to be looked at again
    (to / "input_trace.txt").write_text("\n".join(x[8:] for x in lines if x.startswith("CAMPKEY ")) + "\n", encoding="utf8")
    table = ["%6s %5s %4s %6s %3s %6s  %-10s %-58s %s" % ("t", "clock", "lvl", "garlic", "fl", "health", "kind", "what", "the objective shown")]
    for r in rows:
        what = r["what"] + (" in %.0f s, %d hits%s" % (r["seconds"], r["hits"], ", lesson" if r.get("lesson") else "") if "hits" in r else "")
        table.append("%6.0f %2d:%02d %4d %6d %3d %6d  %-10s %-58s %s" % (r["t"], r["t"] // 60, r["t"] % 60, r["level"], r["garlic"], r["flasks"], r["health"], r["kind"][:10], what[:58], r["trail"] or " / ".join(r["tracker"][:1])))
    table += ["", "XP rate %s (the game's own unless --xp was given); granted: nothing. %s" % (head["xp_rate"], "PASSED" if not why else "FAILED: " + "; ".join(why)), "Saved to %s" % to]
    (to / "table.txt").write_text("\n".join(table) + "\n", encoding="utf8")
    print("\n".join(table))
    return 1 if why else 0


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in ("route", "duels", "walk", "campaign"):
        print(__doc__)
        return 2
    opt = {m.group(1): m.group(2) if m.group(2) is not None else "1" for m in (re.match(r"--([\w-]+)(?:=(.*))?$", a) for a in sys.argv[2:]) if m}
    verbose = opt.pop("verbose", None) is not None
    secs = float(opt.pop("timeout", "0" if sys.argv[1] == "campaign" else "900"))
    if sys.argv[1] == "campaign":
        return campaign(opt, secs, verbose)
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

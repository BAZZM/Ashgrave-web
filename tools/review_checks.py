"""Offline review helpers. Summarise local logs or plan affected checks, without running any test."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
# These are leads for triage, not a dependency proof. Unknown inputs always need review.
RULES = [
    (r"^game/(scripts/(quests|run|world_hud|cutscene|story|duel)\.gd|data/(quests|cutscenes).*\.json)$",
     "endings cutscene quest-save hints pin-hud pin-content duel-win duel-loss bosses act3"),
    (r"^game/(scripts/(arms_bot|bouts(_bot)?|duel|enemy_def|loot|roof_shots)\.gd|data/foes\.json)$",
     "arms bouts boss-acts foe-reads bosses duel-lock duel-win duel-loss gear loot pin-content bonsai moon"),
    (r"^game/scripts/(war_|realm_|overworld_clan|world_hud_clan)",
     "war-cut-open war-line war-online war-raiders"),
    (r"^game/scripts/(lantern|world_hud_journal|world_hud_.*|far_mesh|overworld_travel|mj_figure)",
     "lantern-pack pin-hud pin-scenes pin-figures"),
    (r"^game/scripts/(online|pvp|duel_net|relay)", "pvp pvp-tick"),
    (r"^(index\.html$|[^/]+\.wasm$|engine[^/]+\.js$)", "load"),
    (r"^tools/pins/([^/]+)\.json$", "pin-content pin-figures pin-scenes pin-hud"),
]
WINDOWS = set("clans raiders reconnect look scar war-gather war-orders war-swap war-raid-cut".split())
TIER = re.compile(r"^\s*(phone|desktop) \(.*\).*:\s+stop\s+in use MB")
PEAK = re.compile(r"^\s*(?:ok|BAD)\s+(phone|desktop) \(.*\).*wasm memory size, peak:\s+(\d+) MB \(limit (\d+)\)")
STOP = re.compile(r"^\s*(?:ok|BAD)\s+([\w-]+)\s+((?:[0-9.]+!?\s*\(\s*[0-9.]+\)\s*){3})")
PAIR = re.compile(r"([0-9.]+)!?\s*\(\s*([0-9.]+)\)")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, encoding="utf8").strip()


def resolve(rev):
    return git("rev-parse", "--verify", "--end-of-options", rev + "^{commit}")


def result(log, runner, revision, platform):
    raw = log.read_bytes()
    tests, metrics, gaps = {}, {}, []
    complete = False
    tier = None
    for line in raw.decode("utf-8-sig", "replace").splitlines():
        if line.startswith(("Traceback (most recent call last)", "SCRIPT ERROR:", "Error:")):
            gaps.append("Runner error, inspect full log")
        if runner == "windows":
            hit = re.fullmatch(r"([\w-]+) (PASS|FAIL)", line)
            if hit and hit[1] in WINDOWS:
                tests.setdefault(hit[1], []).append(hit[2])
            continue
        complete |= bool(re.match(r"^(ok|FAILED): \d+/\d+ passed", line))
        hit = re.match(r"^(PASS|FAIL|SKIP)\s+([\w-]+)\s+\d+(?:\.\d+)?s\b", line)
        if hit:
            tests.setdefault(hit[2], []).append(hit[1])
            tier = None
        if "no reading at" in line:
            gaps.append("Missing survey stop, inspect full log")
        head = TIER.match(line)
        if head:
            tier = head[1]
        peak = PEAK.match(line)
        if peak:
            metrics[peak[1] + "/peak_MB"] = [int(peak[2]), int(peak[3])]
        stop = STOP.match(line)
        if tier and stop:
            for metric, pair in zip(("malloc_MB", "video_MB", "draws"), PAIR.findall(stop[2])):
                metrics[f"{tier}/{stop[1]}/{metric}"] = [float(x) for x in pair]
    if runner == "web" and not complete:
        gaps.append("Missing run footer, inspect full log")
    if "budget" in tests:
        full = all(t + "/peak_MB" in metrics and any(k.startswith(t + "/land-") for k in metrics)
                   for t in ("desktop", "phone"))
        scope = "budget-full" if full and not gaps else "budget-partial"
        tests[scope] = tests.pop("budget")
    if not tests:
        raise ValueError("No completed checks found for this runner")
    return {"revision": revision, "platform": platform, "runner": runner,
            "log_sha256": hashlib.sha256(raw).hexdigest(), "results": tests,
            "metrics": metrics, "warnings": gaps}


def affected(paths):
    wanted = {"web": set(), "windows": set()}
    manual = []
    for path in paths:
        if path.startswith("docs/"):
            continue
        matches = [checks for pattern, checks in RULES if re.search(pattern, path)]
        if not matches:
            manual.append(path)
        if path.startswith("game/") or path == "index.html" or path.endswith(".wasm"):
            wanted["web"].add("budget-full")
        if re.match(r"^(game/scripts/(war_|realm_|overworld_clan|world_hud_clan)|tools/war_)", path):
            wanted["windows"].update(WINDOWS)
        for checks in matches:
            wanted["web"].update(checks.split())
    return wanted, manual


def plan(paths, revision, receipts, platform):
    wanted, manual = affected(paths)
    evidence = {}
    for record in receipts:
        if record["revision"] != revision or record["platform"] != platform:
            continue
        for key, attempts in record["results"].items():
            states = evidence.setdefault((record["runner"], key), set())
            states.update(attempts)
            if record.get("warnings"):
                states.add("REVIEW")
    out = {"revision": revision, "platform": platform, "unmapped": sorted(manual)}
    for runner, names in wanted.items():
        groups = {"passed": [], "missing": [], "review": []}
        for name in sorted(names):
            states = evidence.get((runner, name))
            group = "missing" if not states else "passed" if states == {"PASS"} else "review"
            groups[group].append(name)
        out[runner] = groups
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    read = sub.add_parser("summary")
    read.add_argument("runner", choices=("web", "windows"))
    read.add_argument("log", type=Path)
    choose = sub.add_parser("plan")
    choose.add_argument("base")
    choose.add_argument("receipts", type=Path, nargs="*")
    for child in (read, choose):
        child.add_argument("--revision", required=True, help="actual tested commit, never inferred from a filename")
        child.add_argument("--platform", required=True, help="host/toolchain label, e.g. windows-4.5.2")
        child.add_argument("--out", type=Path)
    args = parser.parse_args()
    revision = resolve(args.revision)
    if args.command == "summary":
        data = result(args.log, args.runner, revision, args.platform)
    else:
        changed = git("diff", "--no-renames", "--name-only", "-z", resolve(args.base), revision, "--")
        data = plan(filter(None, changed.split("\0")), revision,
                    [json.loads(p.read_text(encoding="utf8")) for p in args.receipts], args.platform)
    report = json.dumps(data, indent=2, sort_keys=True) + "\n"
    if args.out:
        with args.out.open("x", encoding="utf8", newline="\n") as f:
            f.write(report)
    else:
        print(report, end="")
    # Missing coverage in a plan is expected. A failing log must not look green.
    if args.command == "summary" and (data["warnings"] or any(set(v) != {"PASS"} for v in data["results"].values())):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

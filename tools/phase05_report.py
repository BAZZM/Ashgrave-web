"""Summarize paired simulations and already captured Chromium budget runs."""
import argparse
from collections import defaultdict
import json
from pathlib import Path
import re
import statistics


def survey(log):
    # Console SURVEY rows may be truncated mid-number. Read VRAM from the
    # runner's complete table, never the partial vid= field.
    tier = None
    stops, frames, delayed = {}, {}, set()
    row = re.compile(r"ok\s+([\w-]+)" + r"\s+([\d.]+)\s*\(\s*([\d.]+)\)" * 3 + r"\s+(\d+)\s+(\d+)")
    for line in log.splitlines():
        text = line.strip()
        if "video MB (limit)" in text:
            tier = text.split()[0]
        match = row.fullmatch(text)
        if tier == "phone" and match:
            name, *values = match.groups()
            heap, cap, video, limit, draws, budget, nodes, materials = map(float, values)
            if name in stops or heap > cap or video > limit or draws > budget:
                raise ValueError("duplicate or over limit " + name)
            stops[name] = dict(heap=heap, video=video, limit=limit, spare=round(limit-video, 2),
                               draws=int(draws), nodes=int(nodes), materials=int(materials))
        if text.startswith("[phone (safe)"):
            sample = re.search(r"SURVEY phase=(\S+).*? fps=(\d+) ", text)
            if sample:
                frames[sample[1]] = int(sample[2])
            note = re.search(r"SURVEY note (\S+): figures still dressing after 20 s", text)
            if note:
                delayed.add(note[1])
    for name, expected in (("land-quarry", 20), ("tower", 17)):
        if stops.get(name, {}).get("limit") != expected:
            raise ValueError(f"Missing or changed budget for {name}")
    if len(stops) < 15 or set(frames) != set(stops):
        raise ValueError("Incomplete phone survey")
    for name, stop in stops.items():
        stop.update(fps_sample=frames[name], dressing_over_20s=name in delayed)
    return dict(scope="Historical safe Chromium simulation. Isolated fps samples only.",
                stops=stops, late_figures=sorted(delayed), median_fps_sample=statistics.median(frames.values()))


def duels(lines):
    groups = defaultdict(dict)
    for line in lines:
        r = json.loads(line)
        key = (r["boss"], r["level"], r["gear"], r.get("weapon", ""))
        paired = (r["seed"], r["miss"], r["mode"])
        if paired in groups[key]:
            raise ValueError(f"duplicate {key} {paired}")
        groups[key][paired] = r
    if not groups or len({frozenset(g) for g in groups.values()}) != 1:
        raise ValueError("unpaired simulations")
    results = []
    for (boss, level, gear, weapon), g in sorted(groups.items()):
        result = dict(boss=boss, level=level, gear=gear, n=len(g), wins=sum(r["won"] for r in g.values()))
        if weapon:
            result["weapon"] = weapon
            for key in ("damage_taken", "sword_damage"):
                result[key] = statistics.median(r[key] for r in g.values())
        for key in ("seconds", "health_lost_pct", "healed_hp", "potions_used", "parries", "dodges", "hits"):
            result[key] = statistics.median(r[key] for r in g.values())
        results.append(result)
    return results


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--budget", type=Path)
    p.add_argument("--duels", type=Path)
    a = p.parse_args()
    if not a.budget and not a.duels:
        p.error("provide a log or a duel file")
    if a.budget:
        print(json.dumps(survey(a.budget.read_text(encoding="utf8")), indent=2))
    if a.duels:
        for summary in duels(a.duels.read_text(encoding="utf8").splitlines()):
            print(json.dumps(summary))

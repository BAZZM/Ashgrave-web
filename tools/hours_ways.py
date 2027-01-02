#!/usr/bin/env python3
"""Plans how the people of tools/hours_plan.json walk from place to place, clear of everything solid: writes game/land/hours.json.

    python3 tools/hours_ways.py [MAP]      (MAP: a saved print of the robot's map, else the robot is run for it, two minutes)

The robot (`--play=hours --hours-map`, game/scripts/play_hours_bot.gd) prints where the hero cannot stand in the five towns, half a metre
apart; the stalls, lamps, benches and the fox of the plan are added here. Each row of a person's day becomes a line of points
[x, z, seconds stood there]; a row with "round" goes round from its `loop`-th point for as long as it lasts. Run it again after
changing the plan or building in a town."""
import heapq
import json
import math
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLAN = Path(__file__).with_name("hours_plan.json")
LAND = ROOT / "game" / "land"
NEAR = 0.5    # never closer to what is solid than this, beyond the hero's own width
WIDE = 1.1    # and sooner this


def main():
    if len(sys.argv) > 1:
        text = Path(sys.argv[1]).read_text()
    else:
        text = subprocess.run([sys.executable, str(ROOT / "tools/land_native.py"), "run", "--until=PLAY done", "--timeout=300", "--", "--autoplay=gather",
                               "--delf-test", "--play=hours", "--hours-map"], capture_output=True, text=True).stdout
    shut, known = set(), set()
    for line in text.split("\n"):
        t = line.split()
        if line.startswith("MAP"):
            cx, cz, r = map(int, t[1:])
            j = 0
        elif line.startswith("ROW"):
            for i, ch in enumerate(t[1]):
                c = (2 * (cx - r) + i, 2 * (cz - r) + j)
                known.add(c)
                if ch == "#":
                    shut.add(c)
            j += 1
    d = json.loads(PLAN.read_text())

    def block(x, z, w, h, yaw):
        a = math.radians(yaw)
        for i in range(-8, 9):
            for k in range(-8, 9):
                c = (round(2 * x) + i, round(2 * z) + k)
                dx, dz = c[0] / 2 - x, c[1] / 2 - z
                u, v = dx * math.cos(a) - dz * math.sin(a), dx * math.sin(a) + dz * math.cos(a)
                if abs(u) < w / 2 and abs(v) < h / 2:
                    shut.add(c)
    for x, z in d["lamps"]:
        block(x, z, 1.5, 1.5, 0)
    for x, z, yaw in d["stalls"].values():
        block(x, z, 3.9, 2.1, yaw)
    for x, z, yaw, _ in d["benches"]:
        block(x, z, 3.2, 1.7, yaw)
    block(d["fox"][0], d["fox"][1], 2.2, 2.4, d["fox"][2])
    gap = {}
    off = sorted(((i, k) for i in range(-3, 4) for k in range(-3, 4)), key=lambda o: o[0] ** 2 + o[1] ** 2)
    for c in known:
        gap[c] = next((math.hypot(*o) / 2 for o in off if (c[0] + o[0], c[1] + o[1]) in shut), 2.0)

    def free(x, z):
        i, k = math.floor(2 * x), math.floor(2 * z)
        return all(gap.get((i + a, k + b), 0) >= NEAR for a in (0, 1) for b in (0, 1))

    def clear(a, b):
        n = max(1, math.ceil(math.dist(a, b) / 0.2))
        return all(free(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n + 1))

    def way(a, b):
        s, g = (round(2 * a[0]), round(2 * a[1])), (round(2 * b[0]), round(2 * b[1]))
        for c, what in ((s, a), (g, b)):
            if gap.get(c, 0) < NEAR:
                near = [q for q in sorted(gap, key=lambda q: math.dist(q, c))[:400] if gap[q] >= NEAR][:1]
                sys.exit(f"{what} is not free; {[(q[0] / 2, q[1] / 2) for q in near]} is")
        best, came, todo = {s: 0}, {}, [(0, s)]
        while todo:
            _, c = heapq.heappop(todo)
            if c == g:
                break
            for i in (-1, 0, 1):
                for k in (-1, 0, 1):
                    q = (c[0] + i, c[1] + k)
                    if q == c or gap.get(q, 0) < NEAR:
                        continue
                    cost = best[c] + math.hypot(i, k) * (1 + 1.5 * max(0, WIDE - gap[q]))
                    if cost < best.get(q, 1e9):
                        best[q], came[q] = cost, c
                        heapq.heappush(todo, (cost + math.dist(q, g), q))
        else:
            sys.exit(f"no way from {a} to {b}")
        cells = [g]
        while cells[-1] != s:
            cells.append(came[cells[-1]])
        pts = [(a[0], a[1])] + [(c[0] / 2, c[1] / 2) for c in cells[::-1][1:-1]] + [(b[0], b[1])]
        out, i = [pts[0]], 0
        while i < len(pts) - 1:
            k = len(pts) - 1
            while k > i + 1 and not clear(pts[i], pts[k]):
                k -= 1
            out.append(pts[k])
            i = k
        return out[1:]

    lamps = []
    for x, z in d["lamps"]:  # where the lamplighter stands to each
        spots = [(round(2 * (x + 1.35 * math.cos(a)) ) / 2, round(2 * (z + 1.35 * math.sin(a))) / 2) for a in (k * math.tau / 16 for k in range(16))]
        spots = [q for q in spots if gap.get((round(2 * q[0]), round(2 * q[1])), 0) >= NEAR and math.dist(q, (x, z)) > 1.0]
        last = lamps[-1][:2] if lamps else (-30, 20)
        lamps.append([*min(spots, key=lambda q: math.dist(q, last) + .5 * math.dist(q, (0, 22))), 1.6])
    for p in d["people"]:
        at, rows = tuple(p["home"]), []
        for n, row in enumerate(p["day"]):
            line, stops = [[*at, 0]], lamps if row["to"] == "lamps" else row["to"]
            legs = list(stops) + ([stops[0]] if row.get("round") else [])
            loop = -1
            for k, s in enumerate(legs):
                if k == 1 and row.get("round"):
                    loop = len(line) - 1
                line += [[round(x, 2), round(z, 2), 0] for x, z in way(at, s[:2])]
                line[-1][2] = s[2] if len(s) > 2 else 0
                at = tuple(s[:2])
            long = sum(math.dist(a[:2], b[:2]) for a, b in zip(line, line[1:])) / p.get("speed", 1.7) + sum(q[2] for q in line)
            until = p["day"][(n + 1) % len(p["day"])]["t"]
            secs = (until - row["t"]) % 1 * 480
            print(f"{p['id']:10} {row['do']:7} {long:6.1f} s of {secs:5.0f}", "" if row.get("round") or row["do"] == "in" or long < secs * .97 else "  TOO LONG")
            # Small, for the pack: "x z" or "x z seconds", and no word that only this planner reads.
            small = {"t": row["t"], "do": row["do"], "way": ",".join(" ".join("%g" % v for v in (q if q[2] else q[:2])) for q in line), "say": row["say"]}
            rows.append({**small, **({"loop": loop} if loop >= 0 else {}), **({"face": row["face"]} if "face" in row else {})})
            if row.get("round"):  # play_hours.gd goes round a whole number of times, so it ends where it began
                at = tuple(stops[0][:2])
        del p["home"]
        p["day"] = rows
    (LAND / "hours.json").write_text(json.dumps(d, separators=(",", ":"), ensure_ascii=False))


if __name__ == "__main__":
    main()

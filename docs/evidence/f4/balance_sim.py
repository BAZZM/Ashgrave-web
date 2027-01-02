#!/usr/bin/env python3
"""Weapon families against each other on equal terms (docs/evidence/f4/balance.md). Packs this checkout into a scratch pack with a
fine, seeded clock and plain stand-in weapons, plays it with no window and prints tables. Nothing of it is in the game.

    GODOT_BIN=PATH python3 docs/evidence/f4/balance_sim.py pack OUT.pck [--tick=0.02] [--edit=FILE.py] [--stand=0: the weapons as they are]
    GODOT_BIN=PATH python3 docs/evidence/f4/balance_sim.py run PACK OUT.jsonl [--seeds=12] [--first=1] [--jobs=2] [--mode=plain|guard|hand]
        [--families=chain,scythe] [--stages=early,middle,late] [--miss=0.25] [--dmg=0.25] [--weapons=ID,ID --foes=king --level=34]
    python3 docs/evidence/f4/balance_sim.py table OUT.jsonl [MORE.jsonl ...]

mode plain: the robot as it is (cuts only at an open foe, left and right in turn). guard: it also cuts at a closed guard every half
second with a family that gains by it (chain BIND; greatsword and polearm CRUSH). hand: guard, and the four-cut TEMPEST in place of FLURRY."""
import json
import os
from pathlib import Path
import re
import statistics as st
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools"))
FPS = 60
# Siblings of one hall at each stage (the Still Water, the Lantern Vault, the Paper Keep), stripped of element, effect and trait, so
# that only the family and its usual numbers differ. No hall has a scythe: its rows are read off the scythes there are
# (Haymaker's Reaper as it is; between it and Crow Moon at tier III; Crossing Out less what Old Sumi's weapons have over the Paper Keep's).
STAND = {
    "early": {"longsword": "heron_blade", "twin": "reed_cutters", "greatsword": "weir_breaker", "polearm": "wading_spear", "chain": "eel_line", "staff": "reed_staff", "scythe": "hay_reaper"},
    "middle": {"longsword": "wick_trimmer", "twin": "moth_sickles", "greatsword": "long_lamp", "polearm": "long_snuffer", "chain": "censer_chain", "staff": "taper_staff", "scythe": "crow_moon"},
    "late": {"longsword": "red_margin", "twin": "unwritten_pair", "greatsword": "last_word", "polearm": "ruling_pen", "chain": "red_ribbon", "staff": "brush_staff", "scythe": "crossing_out"},
}
STAGE = {  # hero level, armour (no whole set), foes: two wild, one guardian, one boss
    "early": (8, ["plain_sallet", "worn_plate", "heater"], ["brute", "wight", "guardian1", "wickkeeper"]),
    "middle": (20, ["watchers_helm", "duelists_leathers", "brazier_lid"], ["keeper", "sohei", "guardian3", "rombald"]),
    "late": (40, ["shogun_kabuto", "raven_shroud", "unfinished_scroll"], ["gytrash", "barguest", "abbess", "king"]),
}


def swap(files, key, old, new, n=1):
    was = files[key].decode()
    if was.count(old) != n:
        raise SystemExit(f"{key}: expected {n} of {old!r}, found {was.count(old)}")
    files[key] = was.replace(old, new).encode()


def pack(out, tick="0.02", edit="", stand="1"):
    import build
    import desktop
    files = dict(desktop.desktop_files())
    if edit:
        exec(compile(Path(edit).read_text(), edit, "exec"), {"files": files, "swap": swap, "json": json})
    items = json.loads(files["data/items.json"])
    w = items["weapons"]
    if stand == "1":
        half = {k: round((w["hay_reaper"][k] + w["crow_moon"][k]) / 2, 4) for k in ("damage", "lock", "window", "break_mult")}
        w["crow_moon"].update(half)
        w["crossing_out"].update(damage=w["crossing_out"]["damage"] - 0.03, break_mult=round(w["crossing_out"]["break_mult"] - 0.05, 2))
        for row in STAND.values():
            for fam, wid in row.items():
                assert w[wid]["family"] == fam
                w[wid]["element"] = ""
                for k in ("trait", "effect", "procs", "theme"):
                    w[wid].pop(k, None)
    files["data/items.json"] = json.dumps(items).encode()
    swap(files, "scripts/combat_tick.gd", "const TICK := 0.1\n", f"const TICK := {tick}\n")
    for key in ("scripts/duel.gd", "scripts/duel_fx.gd", "scripts/duel_enemy.gd", "scripts/duel_bot.gd"):
        files[key] = files[key].replace(b"Time.get_ticks_msec()", b"int(Engine.get_process_frames() * 1000.0 / %d.0)" % FPS)
    d = "scripts/duel.gd"
    swap(files, d, "\trandomize()\n", "\tseed(1)\n")
    swap(files, d, "\t\tclock.feed(delta)\n", "\t\tif stats.time == 0.0 and rng != null:\n\t\t\tseed(rng.seed)\n\t\tclock.feed(delta)\n")
    swap(files, "scripts/boss_acts.gd", '.std(Color("#69768F"))', '.std({"albedo_color": Color("#69768F")})')  # the game's own slip: Rombald's stone
    swap(files, d, "glance > 0.0 and randf() < glance", "glance > 0.0 and roll(0.0, 1.0) < glance")
    swap(files, "scripts/duel_posture.gd", 'd.tlog("exec %.2f" % dmg)', 'd.tlog("exec %.2f" % minf(dmg, d.e_hp))')
    b = "scripts/duel_bot.gd"
    swap(files, b, 'var _pace := 0.0\n', 'var _pace := 0.0\nvar _poke_at := -9.0\nvar _poke := "--botguard" in OS.get_cmdline_user_args()\nvar _tempest := "--bottempest" in OS.get_cmdline_user_args()\n')
    swap(files, b, "\t\t\t\td.input_swipe(Vector2([-1, 1][d.hit_combo % 2], 0.2))\n",
         "\t\t\t\td.input_swipe([Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)][d.slash_seq.size() % 4] if _tempest else Vector2([-1, 1][d.hit_combo % 2], 0.2))\n"
         "\t\tDuel.EState.IDLE, Duel.EState.RECOVER:\n"
         "\t\t\tif _poke and d.p_state == Duel.PState.READY and (float(d._wf().chip) > 0.0 or float(d._wf().get(\"bind\", 0.0)) > 0.0) and d.stats.time - _poke_at >= 0.5:\n"
         "\t\t\t\t_poke_at = d.stats.time\n\t\t\t\td.input_swipe(Vector2(-1, 0))\n")
    Path(out).write_bytes(build.pack_files(sorted(files.items())))


def play(exe, pck, cell, opt):
    fam, stage, wid, level, gear, foe, seed = cell
    who = [f"--kind=guardian", f"--floor={foe[-1]}"] if foe.startswith("guardian") else [f"--wild={foe}"]
    mode = {"plain": [], "guard": ["--botguard"], "hand": ["--botguard", "--bottempest"]}[opt["mode"]]
    args = ["--headless", "--audio-driver", "Dummy", "--main-pack", str(Path(pck).resolve()), "--fixed-fps", str(FPS), "--disable-render-loop", "res://scenes/duel.tscn", "--",
            "--offline", "--autoplay=x", "--combat=tick", f"--skills={level}", "--equip=" + ",".join([wid, *gear]), f"--tickseed={seed}",
            f"--botmiss={opt['miss']}", "--botpace=0.2", f"--train=dmg={opt['dmg']}", *who, *mode, *opt["args"].split()]
    with tempfile.TemporaryDirectory() as home:
        env = dict(os.environ, HOME=home, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home, XDG_CACHE_HOME=home)
        try:
            t = subprocess.run([exe, *args], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", timeout=150).stdout
        except subprocess.TimeoutExpired:
            return {"family": fam, "stage": stage, "foe": foe, "seed": seed, "bad": "timeout"}
    end = re.search(r"^DUELEND (\w+) hp=\S+ max=([\d.]+) foe_hp=\S+ foe_max=([\d.]+) time=([\d.]+)", t, re.M)
    if not end or "SCRIPT ERROR" in t:
        bad = re.search(r"SCRIPT ERROR.*\n?.*", t)
        return {"family": fam, "stage": stage, "foe": foe, "seed": seed, "bad": bad.group(0) if bad else t[-300:]}
    hurt = [float(x) for x in re.findall(r"^HURT .* dmg=([\d.]+)", t, re.M)]
    execs = [float(x) for x in re.findall(r"^TICK \d+ exec ([\d.]+)", t, re.M)]
    top = float(end[3])
    return {"family": fam, "stage": stage, "foe": foe, "seed": seed, "weapon": wid, "mode": opt["mode"], "won": end[1] == "win", "time": float(end[4]), "lost": sum(hurt) / float(end[2]) / float(opt["dmg"]), "hits": len(hurt),
            "execs": len(execs), "exec_share": sum(execs) / top, "surges": len(re.findall(r"^SURGE \w+ begin", t, re.M)), "cuts": len(re.findall(r"^TICK \d+ cut", t, re.M)),
            "guard": len(re.findall(r"^TICK \d+ (?:bind|crush)", t, re.M)), "crush": sum(float(x) for x in re.findall(r"^TICK \d+ crush \w ([\d.]+)", t, re.M)) / top}


def run(pck, out, opt):
    exe = os.environ["GODOT_BIN"]
    cells = []
    for seed in range(int(opt["first"]), int(opt["first"]) + int(opt["seeds"])):
        for stage in opt["stages"].split(","):
            level, gear, foes = STAGE[stage]
            for foe in (opt["foes"].split(",") if opt["foes"] else foes):
                pairs = [(w, w) for w in opt["weapons"].split(",")] if opt["weapons"] else [(f, w) for f, w in STAND[stage].items() if not opt["families"] or f in opt["families"].split(",")]
                cells += [(f, stage, w, int(opt["level"] or level), gear, foe, seed) for f, w in pairs]
    done = {(r["family"], r["stage"], r["foe"], r["seed"]) for r in map(json.loads, open(out) if Path(out).exists() else []) if "bad" not in r}
    cells = [c for c in cells if (c[0], c[1], c[5], c[6]) not in done]  # a run that was stopped goes on
    with open(out, "a") as f, ThreadPoolExecutor(int(opt["jobs"])) as pool:
        for r in pool.map(lambda c: play(exe, pck, c, opt), cells):
            print(json.dumps(r), file=f, flush=True)


def table(paths):
    rows = [json.loads(x) for p in paths for x in open(p)]
    got = {(r["family"], r["stage"], r["foe"], r["seed"]) for r in rows if "bad" not in r}
    bad = [r for r in rows if "bad" in r and (r["family"], r["stage"], r["foe"], r["seed"]) not in got]
    rows = [r for r in rows if "bad" not in r]
    fams = list(dict.fromkeys(r["family"] for r in rows))
    stages = list(dict.fromkeys(r["stage"] for r in rows))
    cell = {}
    for r in rows:
        cell.setdefault((r["family"], r["stage"], r["foe"]), []).append(r)
    spots = list(dict.fromkeys((r["stage"], r["foe"]) for r in rows))
    mean = lambda f, s, k: st.mean(r[k] for r in cell[(f, *s)])
    base = {s: st.mean(mean(f, s, "time") for f in fams) for s in spots}

    def rel(f, some):  # mean over the foes of time over that foe's all-family mean, and its standard error
        v = [mean(f, s, "time") / base[s] for s in some]
        e = [st.stdev(r["time"] for r in cell[(f, *s)]) / base[s] / len(cell[(f, *s)]) ** 0.5 if len(cell[(f, *s)]) > 1 else 0 for s in some]
        return st.mean(v), sum(x * x for x in e) ** 0.5 / len(e)

    def line(name, cols):
        print("| " + " | ".join([name, *cols]) + " |")
    line("family", [*(f"time, {s}" for s in stages), "time, all", "health lost", "blows taken", "by execution", "executions", "surges", "cuts", "guard cuts", "won"])
    print("|---" * (len(stages) + 10) + "|")
    for f in fams:
        mine = [r for r in rows if r["family"] == f]
        parts = [rel(f, [s for s in spots if s[0] == g]) for g in stages] + [rel(f, spots)]
        av = lambda k: st.mean(mean(f, s, k) for s in spots)
        line(f, [*(f"{100 * (v - 1):+.0f}% (se {100 * e:.1f})" for v, e in parts), f"{100 * av('lost'):.0f}%", f"{av('hits'):.1f}", f"{100 * av('exec_share'):.0f}%", f"{av('execs'):.2f}", f"{av('surges'):.2f}",
                 f"{av('cuts'):.0f}", f"{av('guard'):.1f}", f"{sum(r['won'] for r in mine)}/{len(mine)}"])
    print()
    line("seconds to win", [f"{s[1]}" for s in spots])
    print("|---" * (len(spots) + 1) + "|")
    for f in fams:
        line(f, [f"{mean(f, s, 'time'):.1f}" for s in spots])
    if bad:
        print(f"\n{len(bad)} did not end: {[(r['family'], r['foe'], r['seed'], r['bad'][:120]) for r in bad[:4]]}")


if __name__ == "__main__":
    opt = dict(seeds=12, first=1, jobs=2, mode="plain", families="", stages="early,middle,late", miss=0.25, dmg=0.25, weapons="", foes="", level="", args="", tick="0.02", edit="", stand="1")
    words = []
    for a in sys.argv[1:]:
        m = re.match(r"--(\w+)=(.*)$", a, re.S)
        if m:
            assert m[1] in opt, a
            opt[m[1]] = m[2]
        else:
            words.append(a)
    if words[:1] == ["pack"]:
        pack(words[1], opt["tick"], opt["edit"], opt["stand"])
    elif words[:1] == ["run"]:
        run(words[1], words[2], opt)
    elif words[:1] == ["table"]:
        table(words[1:])
    else:
        print(__doc__)

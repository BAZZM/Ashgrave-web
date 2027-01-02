"""Compare late-game duels in an isolated probe pack. No changes to shipping data or saves."""
import argparse
import itertools
import json
from pathlib import Path
import tempfile

import play_probe as probe

BOSSES = {"regent": "The Hollow Regent", "usurper": "The Usurper King", "precentor": "The Precentor"}
GEAR = {
    "fresh": "iron_longsword,plain_sallet,worn_plate,heater",
    "average": "gravecutter,wickkeepers_hood,wardens_plate,brazier_lid",
    "strong": "red_margin,shogun_kabuto,shogun_plate,kerbstone",
}


def replace_once(files, key, old, new):
    if files[key].count(old) != 1:
        raise ValueError("Probe hook changed: " + key)
    files[key] = files[key].replace(old, new)


def build_pack():
    files = dict(probe.desktop.desktop_files())
    files["probe.gd"] = (probe.HERE / "play_probe/probe.gd").read_bytes()
    replace_once(files, "project.godot", b"[autoload]\n", b'[autoload]\n\nProbe="*res://probe.gd"\n')
    replace_once(files, "probe.gd", b"\tRun.data.potions = 2\n",
                 b'\tRun.data.potions = 2\n\tif args.has("probe-throne"):\n\t\tRun.data.flags["throne"] = true\n')
    replace_once(files, "probe.gd", b"\tvar was_hp: float = d.p_hp\n",
                 b"\tvar was_hp: float = d.p_hp\n\tvar healed := 0.0\n")
    replace_once(files, "probe.gd", b"\t\twas_hp = d.p_hp\n",
                 b"\t\thealed += maxf(d.p_hp - was_hp, 0.0)\n\t\twas_hp = d.p_hp\n")
    replace_once(files, "probe.gd", b"\trec.won = won\n", b"""\trec.won = won
	rec.potions_used = d._group_flasks
	rec.healed_hp = roundi(healed)
	rec.dodges = int(d.stats.dodges)
""")
    replace_once(files, "probe.gd", b"\tvar plan: String = hands.plan\n", b"""\tvar plan: String = hands.plan
	print("FIXTURE ", JSON.stringify([Run.combat_level(), Run.data.equipped, d.foe_level()]))
""")
    # Use the opt-in fixed tick simulation with its own seeded combat dice.
    # Align hit-stop and input timing to the probe's 60 FPS instead of host load.
    for script in ("scripts/duel.gd", "scripts/duel_fx.gd"):
        files[script] = files[script].replace(b"Time.get_ticks_msec()", b"int(Engine.get_process_frames() * 1000.0 / 60.0)")
    # An extra dressing frame can consume global cosmetic randomness. Restart
    # the glance dice at entry to simulation, after the loading hold ends.
    replace_once(files, "scripts/duel.gd", b"\t\tclock.feed(delta)\n",
                 b'\t\tif stats.time == 0.0:\n\t\t\tseed(int(get_node("/root/Probe").args["probe-seed"]))\n\t\tclock.feed(delta)\n')
    replace_once(files, "scripts/duel.gd", b"\trandomize()\n",
                 b'\tseed(int(get_node("/root/Probe").args["probe-seed"]))\n')
    probe.PACK.write_bytes(probe.build.pack_files(sorted(files.items())))


def sample(boss, gear, level, seed, miss):
    opts = ["--probe=one", "--combat=tick", f"--probe-seed={seed}", f"--tickseed={seed}", f"--probe-miss={miss}",
            f"--skills={level}", "--equip=" + GEAR[gear]]
    if boss == "precentor":
        opts += ["--wild=precentor", "--probe-what=wild:precentor"]
    else:
        opts += ["--kind=guardian", "--probe-what=guardian:5"]
        if boss == "usurper":
            opts.append("--probe-throne")
    lines = []
    ok, rows = probe.play(opts, 180, False, "res://scenes/duel.tscn", lines=lines)
    errors = [line for line in lines if "ERROR:" in line]
    if not ok or len(rows) != 1 or errors:
        raise RuntimeError(str((errors or lines)[-5:]))
    row = rows[0]
    actual, equipped, foe_level = json.loads(next(s[8:] for s in lines if s.startswith("FIXTURE ")))
    if (actual != level or row["foe"] != BOSSES[boss] or foe_level != (42 if boss == "precentor" else 46)
            or not set(GEAR[gear].split(",")).issubset(equipped.values())):
        raise ValueError(f"Unexpected setup: {actual}, {equipped}, {row['foe']}, {foe_level}")
    stats = {k: row[k] for k in ("won", "hits", "parries", "perfect", "dodges", "execs", "potions_used", "healed_hp")}
    return dict(mode="tick-60", boss=boss, gear=gear, level=level, seed=seed, miss=miss, seconds=round(row["time"], 2),
                health_lost_pct=round(row["lost"] * 100, 1), **stats)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--levels", nargs="+", type=int, choices=range(35, 51), default=[46])
    p.add_argument("--bosses", nargs="+", choices=BOSSES, default=list(BOSSES))
    p.add_argument("--gear", nargs="+", choices=GEAR, default=["average"])
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--runs", type=int, choices=range(1, 101), default=1, metavar="N",
                   help="consecutive seeds per setup, paired across bosses/levels/loadouts")
    p.add_argument("--miss", type=float, default=0.1)
    p.add_argument("--out", type=Path, required=True)
    a = p.parse_args()
    if not 0 <= a.miss <= 1:
        p.error("miss must be in [0,1]")
    with tempfile.TemporaryDirectory() as tmp, a.out.open("x", encoding="utf8") as f:
        probe.PACK = Path(tmp) / "trial.pck"
        build_pack()
        for boss, gear, level, seed in itertools.product(a.bosses, a.gear, a.levels, range(a.seed, a.seed + a.runs)):
            result = sample(boss, gear, level, seed, a.miss)
            print(json.dumps(result, sort_keys=True), file=f, flush=True)


if __name__ == "__main__":
    main()

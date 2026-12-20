"""Report material routes and equipment gates for a worktree and a baseline.

Run from the repository root: python tools/forge_path.py 3dcfdee
"""

import argparse
import json
import math
import re
import subprocess
from pathlib import Path


def read(path, ref):
    if ref:
        return subprocess.check_output(["git", "show", f"{ref}:{path}"], encoding="utf-8")
    return Path(path).read_text(encoding="utf-8")


def expected_drop(data, foe, material, first=False):
    table = data["tables"][foe]
    kind = data["kinds"][table["kind"]]
    mean = 0.0
    for pool in table["pools"]:
        for rarity, chance in data["chances"].items():
            weights = {
                row[0]: row[2] if len(row) > 2 else 1
                for row in data["pools"][pool]
                if row[1] == rarity
            }
            if material in weights:
                multiplier = kind["rare_k"] if rarity in ("rare", "legendary") else 1.0
                mean += kind["rolls"] * chance * multiplier * weights[material] / sum(weights.values())
    for index, (item, _) in enumerate(table.get("signature", ())):
        if item == material:
            mean += kind.get("first_chance", 1.0) if first and index == 0 else kind.get("after", 0.25)
    for entry in table.get("entries", ()):
        picks = [entry["id"]] if "id" in entry else entry["one_of"]
        if material in picks:
            chance = float(first) if entry.get("first") else entry["chance"]
            mean += entry.get("n", 1) * chance / len(picks)
    return mean


def route(ref):
    items, crafting, loot, skills = (
        json.loads(read(f"game/data/{name}.json", ref)) for name in ("items", "crafting", "loot", "skills")
    )
    land = read("game/scripts/land.gd", ref)
    nodes = {
        material: (skill, int(level), int(xp))
        for skill, level, material, xp in re.findall(
            r'"skill": "(\w+)", "level": (\d+), "mat": "(\w+)", "xp": (\d+)', land
        )
    }
    recipes = {row["out"]["item"]: row for row in crafting["recipes"] if "item" in row["out"]}
    refined = {
        row["out"]["mat"]: row
        for row in crafting["recipes"]
        if row["skill"] == "smithing" and "mat" in row["out"]
    }
    print(f"\n{ref or 'Worktree'}")
    for item in ("wardens_brand", "wardens_plate", "pyre_greatsword", "stormcleaver"):
        info = (items["weapons"] | items["armour"])[item]
        recipe = recipes[item]
        gates = {}
        for material, n in recipe["in"].items():
            inputs = refined[material]["in"] if material in refined else {material: 1}
            for raw, count in inputs.items():
                gates[raw] = gates.get(raw, 0) + n * count
        tier_gate = items["ladder"]["levels"][info["tier"] - 1]
        skill = "Blade" if item in items["weapons"] else "Guard"
        print(f"  {info['name']}: Smithing {recipe['level']}, {skill} {tier_gate}, raw inputs {gates}")
        for raw in gates:
            if raw not in nodes:
                continue
            gathering, level, _ = nodes[raw]
            first_node_xp = min(xp for other, _, xp in nodes.values() if other == gathering)
            curve = skills["xp_curve"]
            xp = curve["scale"] * math.floor(
                sum(math.floor(l + curve["base"] * 2 ** (l / curve["double"])) for l in range(1, level)) / 4
            )
            actions = math.ceil(xp / (first_node_xp * skills["xp_rate"]))
            print(f"    {raw}: {gathering} {level} (equivalent to {actions} successful starting-node gathers)")
    for foe, material in (
        ("poacher", "hide"),
        ("brute", "iron_ore"),
        ("brute", "iron_rivets"),
        ("brute", "ember_ore"),
        ("keeper", "cinder"),
        ("pyre", "ember_studs"),
    ):
        print(f"  {foe}: {expected_drop(loot, foe, material):.3f} {material} per win")
    for foe in ("jamsheed", "jamsheed_last"):
        first = expected_drop(loot, foe, "ballad_breaker", first=True)
        print(f"  {foe}: {first:.0%} Ballad-Breaker on first win; {loot['tables'][foe]['gold']} garlic")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", help="Git ref to compare against the worktree")
    args = parser.parse_args()
    route(args.baseline)
    route(None)


if __name__ == "__main__":
    main()

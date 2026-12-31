"""Run python tools/act1_cost.py [repo-root] > docs/act1_cost.md. Python 3.9+."""
from pathlib import Path
from math import floor
from bisect import bisect_right
import json
import sys

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
data = root / "game" / "data"


def read(name):
    return json.loads((data / (name + ".json")).read_text(encoding="utf-8"))


def check(condition, context):
    if not condition:
        raise ValueError("Audit needs review: " + str(context))


quests = {}
for path in sorted(data.glob("quests_*.json")):
    quests.update(read(path.stem).get("quests", {}))
main = read("quests")["main"]
path_ids = []
active = set()


def visit(key):
    check(key not in active, f"circular prerequisite at {key}")
    if key in path_ids:
        return
    active.add(key)
    for req in quests[key]["requires"]:
        check(req.startswith("quest:"), req)
        visit(req.split(":")[1])
    active.remove(key)
    path_ids.append(key)


for key in main:
    if quests[key].get("act") != 1:
        break
    visit(key)
check(path_ids and path_ids[-1] == "a1_stair", path_ids)
skills = read("skills")
curve = skills["xp_curve"]
check(curve["kind"] == "runic", curve)
points = 0
thresholds = [0]
for level in range(1, skills["max_level"]):
    points += floor(level + curve["base"] * 2 ** (level / curve["double"]))
    thresholds.append(floor(curve["scale"] * (points // 4) + .5))


def levels(rate):
    # craft.gd _xp_table and run.gd train / combat_level. Skills start empty.
    v = bisect_right(thresholds, vitality * rate)
    group = skills["combat"]
    c = floor(sum(bisect_right(thresholds, totals.get(s, 0)*rate) for s in group) / len(group) + .5)
    return f"{v}/{c}"


items = read("items")
gear = {v for v in items["starting"].values() if v}
print("""# Act 1 costs on foot

Run `python tools/act1_cost.py` from the repo root. Data XP rate is %sx.
Rows show state after each objective, including final hand-in rewards.
V/C means Vitality and average combat level from quest XP only.
Start with the listed equipment (%s), zero garlic and empty skill and material records.
Take quests at their givers in story order. No optional shopping, kills or gathering credited.

|Quest / giver|Objective|Required wins|Garlic change / balance|Base Vitality XP total|1x V/C|10x V/C|Gear gained|
|---|---|---:|---:|---:|---:|---:|---|""" % (skills["xp_rate"], ", ".join(sorted(gear))))
totals = {}
gold = vitality = 0
for key in path_ids:
    quest = quests[key]
    for i, step in enumerate(quest["steps"], 1):
        kind = step["do"]
        check(kind in ("talk", "reach", "choose", "find", "win"), key)
        check(not set(step).intersection(("pay", "mats", "requires", "cost")), key)
        target = next(str(step[f]) for f in ("to", "place", "relic", "tier") if f in step)
        win = int(kind == "win")
        check(not win or target == "1", target)
        reward = quest["reward"] if i == len(quest["steps"]) else {}
        check(set(reward) <= {"gold", "xp", "item", "flags", "lore"}, reward)
        xp = reward.get("xp", {})
        for skill, amount in xp.items():
            totals[skill] = totals.get(skill, 0) + amount
        vitality += xp.get("vitality", 0)
        gain = reward.get("gold", 0) + 96 * win
        gold += gain
        item = reward.get("item", "")
        if item:
            check(item not in gear, item)
            gear.add(item)
        label = quest["name"] + " / " + quest["giver"] if i == 1 else ""
        print(f"|{label}|{kind} {target}|{win}|+{gain} / {gold}|{vitality}|"
              f"{levels(1)}|{levels(10)}|{item}|")

print("""
## What can stop a run

- The north road and Kingsrubble are exposed trips. Oath and Hand each send you to the altar and back. The script assumes successful evasion. Forced contacts, travel time, retries and healing used are unknown.
- Before the Cinder Warden, completed quests have yielded only 30 garlic so far. Spending p on supplies leaves 30 minus p for everything else, with 0 <= p <= 30. The 96 garlic for the guardian comes after victory (run.gd, tier 1, loop 0, 60 times 1.6). Extra loot, combat XP and bonuses are unknown and excluded.
- Oath Ring goes into inventory via quests.gd give and run.gd add_item. Check the empty ring slot and explain how to equip it before the stair. The first quest gives lore, XP and garlic only.
- No explicit gathering, item expenditure, fees or skill thresholds occur in these quest steps. The win column counts story gates only. Actual fights are at least one with no retry cap. This is a cost floor, not a survival test. Real input verification is pending.

## Optional branches

These independent starts do not unlock any required Act 1 objective. Quantities below are gross hand-ins before crafting inputs or drops.
""")
for key in ("forge", "line", "poach", "mire"):
    q = quests[key]
    actions = []
    for s in q["steps"]:
        actions.extend(f"{n} {m}" for m, n in s.get("mats", {}).items())
        if s["do"] == "kill":
            actions.append(f"{s['need']} {'/'.join(s['foes'])} kills")
    print("- %s requires %s. Base garlic reward is %d." %
          (q["name"], ", ".join(actions), q["reward"].get("gold", 0)))

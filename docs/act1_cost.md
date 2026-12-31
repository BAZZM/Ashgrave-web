# Act 1 costs on foot

Run `python tools/act1_cost.py` from the repo root. Data XP rate is 10x.
Rows show state after each objective, including final hand-in rewards.
V/C means Vitality and average combat level from quest XP only.
Start with the listed equipment (heater, iron_longsword, plain_sallet, worn_plate), zero garlic and empty skill and material records.
Take quests at their givers in story order. No optional shopping, kills or gathering credited.

|Quest / giver|Objective|Required wins|Garlic change / balance|Base Vitality XP total|1x V/C|10x V/C|Gear gained|
|---|---|---:|---:|---:|---:|---:|---|
|The Thirty-First / elder|talk smith|0|+0 / 0|0|1/1|1/1||
||talk alchemist|0|+0 / 0|0|1/1|1/1||
||talk elder|0|+30 / 30|60|1/1|4/2||
|The First Oath / elder|reach tower|0|+0 / 30|60|1/1|4/2||
||reach altar|0|+0 / 30|60|1/1|4/2||
||choose elder|0|+0 / 30|360|3/2|12/5|oath_ring|
|In One Hand / elder|reach altar|0|+0 / 30|360|3/2|12/5||
||choose elder|0|+0 / 30|510|3/2|15/6||
|The First Stair / elder|find 1|0|+0 / 30|510|3/2|15/6||
||win 1|1|+96 / 126|510|3/2|15/6||
||choose elder|0|+150 / 276|710|4/2|18/9|watchers_helm|

## What can stop a run

- The north road and Kingsrubble are exposed trips. Oath and Hand each send you to the altar and back. The script assumes successful evasion. Forced contacts, travel time, retries and healing used are unknown.
- Before the Cinder Warden, completed quests have yielded only 30 garlic so far. Spending p on supplies leaves 30 minus p for everything else, with 0 <= p <= 30. The 96 garlic for the guardian comes after victory (run.gd, tier 1, loop 0, 60 times 1.6). Extra loot, combat XP and bonuses are unknown and excluded.
- Oath Ring goes into inventory via quests.gd give and run.gd add_item. Check the empty ring slot and explain how to equip it before the stair. The first quest gives lore, XP and garlic only.
- No explicit gathering, item expenditure, fees or skill thresholds occur in these quest steps. The win column counts story gates only. Actual fights are at least one with no retry cap. This is a cost floor, not a survival test. Real input verification is pending.

## Optional branches

These independent starts do not unlock any required Act 1 objective. Quantities below are gross hand-ins before crafting inputs or drops.

- The Cold Forge requires 4 copper_ore, 2 oak_log. Base garlic reward is 40.
- A Line in the Water requires 3 trout, 1 meal_trout. Base garlic reward is 80.
- Poachers in Gibbet Wood requires 3 bandit/poacher kills. Base garlic reward is 0.
- What the Mire Keeps requires 3 bogroot, 1 hexer kills. Base garlic reward is 120.

# Dungeon gear: themes, effects, fusing, doors

The owner's idea (23 Dec 2026): some dungeons and their bosses ask for skills; those hold the larger weapon and armour
tables; each has one theme through its weapons and its characters; gear has effects that grow by fusing pieces together.

## The four halls

| Hall | Door asks for | Theme | Weapons | Armour | Pieces now |
|---|---|---|---|---|---|
| Still Water (4) | Blade 4, Agility 3 | white straw, deep blue, red cord; frost | Chill | Mending | all six |
| Lantern Vault (10) | Blade 10, Guard 10 | soot and lamp amber; fire | Burn | Fire ward | all six |
| Paper Keep (16) | Blade 16, Guard 14 | paper and ink | Bleed | Paper double | all six |
| Twelve Below (20) | Blade 20, Guard 18, Agility 10 | moor stone; cold | Quake | Frost ward | all six |

Tiers follow the doors: Still Water II, Lantern Vault III, Paper Keep V for weapons and IV for armour (its door asks for less
Guard), Twelve Below V. A hall's armour is a little under the best of its tier; its effect is the difference. Three pieces make
the set: Heron and Paper are like Duelist, Wickkeeper and Cairn like Warden.

A door is `needs` in `dungeons.json` (`build.py` copies it into `hall_gates.json`), asked by `dungeon_gate.gd` `missing`. A
hall under way or once cleared stays open. Inside, the main way asks for no skill. The levels are set for the normal XP rate.

## Effects

Numbers are `combat_tune.gd` `EFFECTS`, at rank I, II and III; `Run.stats().fx` adds up what is worn, to `EFFECT_MOST`. They
work in fights against foes only: `Duel.gear_fx` is empty in a duel with another player.

| Effect | What it does | I / II / III |
|---|---|---|
| Mending | heals a share of full health all the time, a piece (at most 0.4% a second) | 0.08 / 0.11 / 0.14% a second |
| Fire ward, Frost ward | less from blows of that element, a piece (at most half) | 8 / 12 / 16% |
| Paper double | takes a landed blow whole; ready as the fight begins, then folded again, sooner with each piece (never under 25 s) | 91 / 71 / 59 s |
| Bleed | a share of each cut again over 4 s; never the last blow, no combo, leech or posture | 10 / 15 / 20% |
| Burn | an ember blade's burn is harder | 25 / 50 / 75% |
| Chill | a frost blade's chill is longer | 1 / 2 / 3 s |
| Quake | cuts break guards faster | 35 / 50 / 65% |

A blow has an element when its foe `strikes` with one (`foes.json`), or, in a hall, when the hall does (`dungeons.json`).

## Fusing

At the smith, for Smithing 3 and then 8. Every weapon, helm, armour and shield takes a spare of itself. A hall's piece takes
a spare of **any** piece of the same hall (its own first), and grows no other way: garlic does not hone it. Each fuse is a
rank of the effect, +15% cut damage for a weapon, +10% of a piece's own defence, health and shield for armour. A drop is kept as
a spare while something is left to grow with it, else sold (`loot.gd` `_wanted`).

## Drops

`dungeon_gear.gd`: every clear gives a piece, and a second 35% of the time; elites 25%, chests 35%, other foes 3%. Six in ten
are pieces the hero does not have. A clear of Still Water gives about four pieces, so about five clears take all six to rank III. The first clear's reward stays as it was.

## Adding a hall's pieces

1. `items.json`: the row with `theme` (the hall's id), `effect`, `"loot": true` and `drops`; its set in `sets`; `hero_look`.
2. `rig.json` `hero`, `loot.json` `weapons` and `art.json` `icons` rows; `tools/set_icons.py` draws an icon from the models.
3. `models/mod_wear.json`: the pieces worn (`items`), a model of its own (`weapons`, `shields`), its colours (`item_dyes`).
4. Foes: `HALLS` in `tools/tailor_import.py` (`kind@hall`), then `python3 tools/tailor_cast.py`.

See them: `--looktest=proof-line --proof-figs=heron_set,wick_twin,paper_great,cairn_set,wight --proof-hall=still_water` (a `build.py --looktest` pack).
Check: `node tools/check.js gear`. `--fx=bleed,double` gives a duel robot effects at rank III whatever it wears.

# Dungeon gear: themes, effects, fusing, doors

The owner's idea (23 Dec 2026): some dungeons and their bosses ask for skills; those hold the larger weapon and armour
tables; each has one theme through its weapons and its characters; gear has effects that grow by fusing pieces together.

## The seven halls

| Hall | Door asks for | Theme | Weapons | Armour | Pieces now |
|---|---|---|---|---|---|
| Still Water (4) | Blade 4, Agility 3 | white straw, deep blue, red cord; frost | Chill | Mending | all nine |
| Lantern Vault (10) | Blade 10, Guard 10 | soot and lamp amber; fire | Burn | Fire ward | all nine |
| Paper Keep (16) | Blade 16, Guard 14 | paper and ink | Bleed | Paper double | all nine |
| Twelve Below (20) | Blade 20, Guard 18, Agility 10 | moor stone; cold | Quake | Frost ward | all nine |
| Court of the Old Pine (7) | Blade 7, Agility 6 | moss green, bark and straw; grave | Snare | Thorns | all nine |
| Hollow Drum (13) | Blade 13, Guard 13 | red lacquer, brass and drum hide; storm | Shock | Steady | all nine |
| Glass Kiln (24) | Blade 24, Guard 20, Agility 16 | pale glass over dark iron, furnace orange; ember | Keen | Mirror | all nine |

Tiers follow the doors: Still Water II, Lantern Vault III, Paper Keep V for weapons and IV for armour (its door asks for less
Guard), Twelve Below V. A hall's armour is a little under the best of its tier; its effect is the difference. Three pieces make
the set: Heron and Paper are like Duelist, Wickkeeper and Cairn like Warden.

## The route

A hall's armour is made against the hall, and its blades are made for a later one. The keepers dress against their own
element, so the armour that drops there (its ward, where it has one) makes the next clear of that hall safer. Its master
`resist`s the element of its own hall's blades and is `weak` to an earlier hall's (`foes.json`), so the weapons are a
reason to go on, and a hall is not farmed flat with its own drops.

| Blades from | are the answer to |
|---|---|
| Still Water, frost | The Wickkeeper (Lantern Vault), weak to frost |
| Lantern Vault, ember | The Unwritten (Paper Keep), weak to ember |
| Paper Keep, bleed | any long fight: it has no element to resist |
| Twelve Below, guard-break | masters whose guard decides the fight |
| Old Pine, grave | foes that tire: a winded one stays open longer |
| Hollow Drum, storm | The Thirteenth (Twelve Below) and The Glassblower (Glass Kiln), weak to storm |
| Glass Kiln, ember | Old Thunderhide (Hollow Drum) on a return, weak to ember; any broken guard |

The newer masters follow the same rule: Grandfather Shears resists grave and is weak to frost (Still Water's blades),
Old Thunderhide resists storm and is weak to ember (the Lantern Vault's), The Glassblower resists ember and is weak
to storm (the Hollow Drum's). They are rows of foes.json `quest` with `like`: a land foe's attacks under a name, a
figure and a weakness of its own (quest_foes.gd).

The Still Heron resists frost and The Wickkeeper ember. Measured with the average robot (23 Dec, two or three runs a cell, so a
hint): Still Water's boss room 57 s in plain gear and 63 to 74 s in its own set; the Lantern Vault 511 damage taken in its own
set against 756 to 927 without; the Paper Keep 715 and 1029 against 831 and 1370. The Twelve Below: 478 and 680 in its own set, 591 and 952 in the Ronin set, and its
master's room 67 to 70 s against 94 to 96 s with 40 to 84 damage against 242 to 262: the Cairn set is the strongest of the four in its own hall. New halls join by level (`docs/DUNGEONS.md`):
give the master a `resist` of its hall's element and a `weak` of an earlier hall's.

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
| Snare | a winded foe stays open longer | 10 / 15 / 20% |
| Shock | a storm blade's bolt on a perfect parry is harder | 25 / 50 / 75% |
| Keen | cuts do more to a foe whose guard is broken | 15 / 22 / 30% |
| Thorns | a share of a blow that lands on you goes back, a piece (at most half); never the last blow | 8 / 12 / 16% |
| Steady | a blocked blow costs less shield, a piece (at most half) | 8 / 12 / 16% |
| Mirror | a perfect parry sends a share of the blow back, a piece (at most 90%); never the last blow | 15 / 22 / 30% |

A blow has an element when its foe `strikes` with one (`foes.json`), or, in a hall, when the hall does (`dungeons.json`).

## Fusing

At the smith, for Smithing 3 and then 8. Every weapon, helm, armour and shield takes a spare of itself. A hall's piece takes
a spare of **any** piece of the same hall (its own first), and grows no other way. A plain weapon with no spare to hand can have
the smith forge a second and fuse it in for garlic (what "hone" used to mean before 28 Dec; the price is the same). Each fuse is a
rank of the effect, +15% cut damage for a weapon, +10% of a piece's own defence, health and shield for armour. A drop is kept as
a spare while something is left to grow with it, else sold (`loot.gd` `_wanted`).

## Rank and edge

Two things, kept apart so nobody confuses them (owner, 28 Dec).

| | Rank (merging) | Edge (honedness) |
|---|---|---|
| What | 0 to 2 fuses: ranks I to III | 0 to 5 steps, weapons only |
| Gives | the effect's rank, +15% cut a fuse (armour +10% of its own) | +4% cut a step |
| Made by | FUSE: a spare | HONE: garlic, and from step 3 a whetstone too |
| Lost | never | one step off the blade in hand when a **player** downs you |
| Save key | `upgrades` | `edge`, and `whetstones` |

Numbers: `combat_tune.gd` `HONE`. A monster, a hall, a raid by the game's own clans never take edge. A player does in a
duel they forced on you (the staked kind, not one for honour: `duel.gd`) and in the shared war (`war_realm.gd` marks a
player downed by a player `pk`; `war_online.gd`). Whoever did it is left one whetstone, if there was edge to take.
Whetstones also come from a hall: every clear, a quarter of elites, 15% of chests (`HONE.stones`, `dungeon_gear.gd`).
Other players read your edge off your blade: it goes out with your gear as `ke` (`overworld_remote.gd`).

## How a blade shows it

- **Its hall, by its outline.** Every hall has one shape of blade that its longsword, twin, greatsword, polearm and scythe share,
  and a staff head of its own: Still Water a heron's beak, Old Pine a leaf with a saw back, Lantern Vault a flame, Hollow
  Drum a chopper with lightning down its back, Paper Keep a folded strip, The Twelve a standing stone, Glass Kiln a shard.
  They are made by `tools/hall_blades.py` with Blender as a Python module (`pip install bpy`; no laptop), into
  `models/wpn_<hall>_<family>.glb`, and named for each item in `models/mod_wear.json` `weapons` (an item row's own `model` and `dyes` go first). Chains keep the sickle.
- **Its size**, by family (`Tune.SIZE`) times the row's optional `size`: `docs/WEAPON_FAMILIES.md`, "Size and movement".
- **Steel as steel.** A weapon's `steel*` and `edge` materials are drawn by `Mats.MJBLADE` (`mj_figure.gd` `_steel`):
  slabs of light along the blade and a bright line on its cutting edge.
- **Its element**, in that line's colour, a slow pulse, and the colour of its swing's trail.
- **Its edge.** The line whitens and widens with each honed step, and from step 3 a glint runs up the blade.
- **Its rank.** One lit stud above the guard for each fuse.

`--proof-edge=N` with `--looktest=proof-line --proof-figs=heron_set,...` shows any of it.

## Drops

`dungeon_gear.gd`: every clear gives a piece, and a second 35% of the time; elites 20%, chests 20%, other foes 2%. A hall with fewer chests names its own chances in dungeons.json `drops` (the Court of the Old Pine and the Hollow Drum: chests 30%), so that every hall gives four to five pieces a clear: counted on 24 Dec, 4.3 to 5.1. Six in ten
are pieces the hero does not have. A clear with every chest opened gives four to five pieces (counted from the halls of 23 Dec, 8 to 12 chests each; count again when floors change), so about six clears take all nine to rank III (each hall also has a polearm, a chain and a staff of its own since 24 Dec; the chances did not change, so a set takes longer to finish, not more pieces a clear). The first clear's reward stays as it was.

## Adding a hall's pieces

1. `items.json`: the row with `theme` (the hall's id), `effect`, `"loot": true` and `drops`; its set in `sets`; `hero_look`.
2. `rig.json` `hero`, `loot.json` `weapons` and `art.json` `icons` rows; `tools/set_icons.py` draws an icon from the models.
3. `models/mod_wear.json`: the pieces worn (`items`), a model of its own (`weapons`, `shields`), its colours (`item_dyes`).
4. Foes: `HALLS` in `tools/tailor_import.py` (`kind@hall`), then `python3 tools/tailor_cast.py`.

See them: `--looktest=proof-line --proof-figs=heron_set,wick_twin,paper_great,cairn_set,wight --proof-hall=still_water` (a `build.py --looktest` pack).
Check: `node tools/check.js gear`. `--fx=bleed,double` gives a duel robot effects at rank III whatever it wears.

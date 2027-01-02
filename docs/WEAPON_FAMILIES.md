# Weapon families

A weapon's `family` (items.json `weapons`, listed in `families`) decides how it fights in solo duels. PvP gives
every family the longsword's feel (`Rules.family_feel(family, fair)`), so nothing here changes a fair fight.

| Family | Word in the menu | Its own rule | Swings | Models |
|---|---|---|---|---|
| `longsword` | Balanced | counters 1.25x, FLURRY 1.2x | one-handed | `wpn_longsword_t1..5` |
| `twin` | Fast cuts | chains build fastest, combo enders 1.5x | dual | `wpn_twin_t1..5` |
| `greatsword` | Heavy cuts | 30% of a cut crushes through a guard, CLEAVE 3x | two-handed | `wpn_greatsword_t1..5` |
| `polearm` (23 Dec) | Long reach: the first cut... | `first`: the first cut of every opening 1.6x ("REACH"); 15% through a guard | two-handed thrusts | naginata, pole_axe |
| `chain` (23 Dec) | Binds: a cut on a guard... | `bind`: a cut on a foe that is not open deals nothing but fills its posture, 85% of what a landed cut adds ("BIND") | thrown on its chain for side cuts | kusarigama |
| `staff` (23 Dec) | Surge fills 2.2x faster | `surge`: every gain of the surge meter 2.2x; low damage, wider parry on the items | two-handed | charm_staff, bell_staff |
| `scythe` (28 Dec) | Reaps: every third cut... | `reap`: every third cut of an opening 2x ("REAP"; 1.5x until Jan 2027) | wide two-handed sweeps | scythe |

The numbers are `Tune.WEAPON` (game/scripts/combat_tune.gd); `first`, `bind`, `surge` and `reap` are read with
`.get`, so a family without them is unchanged. The step into a cut is `step_to_cut` (rig_visual.gd). None of this touches
fight timing (`Tune.GROUP`, `READ`).

## Surge arts (Jan 2027)

The surge (F, Y on a gamepad, or the disc) keeps its key, its meter and its cost. What it does is the family's own, in
solo and group fights; a PvP duel has no surge. The old one, for comparison: 22 + 2 cuts of damage, the foe open for its
`break_time`, +60 posture.

| Family | Art | Damage | Opening | Posture | Its own idea |
|---|---|---|---|---|---|
| longsword | STEADY HAND | 0.9x | 1x | +60 | the next parry within 6 s (the foe's openings not counted) is perfect wherever it falls in the window |
| twin | MAGPIES | 0.9x in four cuts | 0.8x | +60 | the chain is four cuts long when it ends; a dodge, or a blow taken, cuts it short |
| greatsword | BARN DOOR | 1.3x | 0.7x | +81, at most 85% of a full bar | all but breaks a posture by itself; breaks one that is part filled |
| polearm | STAND BACK | 0.8x | 1x | +60 | every dodge back; REACH on the next three cuts of the opening |
| chain | PARCEL KNOT | 0.45x | 1.6x | +42 | a long hold |
| staff | KETTLE'S ON | 0.7x | 1x | +30 | heals 5% of health and gives back 30% of the hero's posture bar |
| scythe | HAYMAKING | 0.65x | 1x | +60 | REAP on every cut of the opening |

- Numbers and words: `ART` at the head of `game/scripts/duel_arts.gd` (not combat_tune.gd, whose constants are pinned). The
  opening is counted from when the blade lands. Each art is swung with the family's killing blow (`FINISHERS`; the chain with
  its thrown cut), scored at the press and seen at contact, as every cut is.
- A surge pressed while the foe is already open never shortens that opening.
- The pause page and the MOVES page say what the weapon in hand does (`tip`).
- Check: `node tools/check.js surge-arts`. `--surge` starts a fight with the meter full. `tools/contact_probe.py` has a `surge` row.

Measured (robot on ticks, 25% of blows missed, a pace of 0.2 s; Stone Brute and the floor 3 guardian at level 12, the Unburied
King at 22): time to win, mean of the three foes, against the old surge. Ordinary fights, 4 seeds: -0.7% to +1.5%, the staff
+5.0%. Foes with six times the health, so that each fight has several surges, 2 seeds: -1.9% to +2.5%, the staff +4.7% (at most
+10%, on the guardian). Most ordinary fights see one surge or none. Families that stood out before this and still do, in the
weapons tried: chain about 18% quicker than the mean of the seven, scythe 16% slower (its level 12 weapon is a tier lower),
greatsword 11% slower. Nothing was retuned for that; see the next part. This table's posture numbers are before the weapon's own
`break_mult`, which multiplies every gain: every greatsword's +81 used to fill a fresh bar of 100 outright (1.4 x 81 = 113), and
`most` in `ART` now stops it at 85%.

## The families made level (Jan 2027)

Measured with plain stand-ins of one tier (no element, effect or trait) and a robot that also cuts at a closed guard with the
families that gain by it (BIND, CRUSH), at hero levels 8, 20 and 40, four foes each. Time to win against the mean of the seven:

| | longsword | twin | greatsword | polearm | chain | staff | scythe |
|---|---|---|---|---|---|---|---|
| before | +9% | +7% | -7% | -3% | -17% | -5% | +16% |
| after | +7% | +6% | -6% | -2% | -8% | -3% | +6% |

What moved: a chain's guard breaking (`break_mult` in items.json, 1.2-1.6 to 0.9-1.2), its growth along an opening (0.05 to 0.03)
and its surge's posture; the staff's surge (it comes three times as often, and each is now smaller); the scythe's REAP (1.5x to
2x) and guard breaking (+0.2); Red Margin's guard breaking (1.0 to 1.15), which Wet Paint beat in every number. The greatsword was not slow once its CRUSH is used, so it kept its numbers. None of it reaches a duel
between players. New rows of a family should follow its `break_mult`, since generated weapons (arms.gd `norm`) take theirs from
the rows. Method, tables and the commands to repeat it: `docs/evidence/f4/balance.md`.

## Size and movement (28 Dec)

How large a weapon is drawn is `Tune.SIZE` (combat_tune.gd) by family, times the item row's optional `size`. It is a
picture only: no reach or timing reads it. A foe's weapon is 1.2x (`FOE_SIZE`, mj_figure.gd). A row's optional `model`
and `dyes` go before models/mod_wear.json. The bag and shop camera steps back by how far the weapon reaches (gear_stage.gd).

Each family fights in its own way, in fights against the game (a PvP duel plays the longsword's for both, as its numbers):

| Family | Stands | Cuts | Killing blow |
|---|---|---|---|
| longsword | low, blade out in front | short cuts off the front foot, a lunge | a falling diagonal |
| twin | arms spread, a blade in each hand (no shield drawn) | one hand then the other, a leaping full turn, a triple stab | a spinning leap |
| greatsword | blade across the shoulder | the blade drags the body round after it, slow to come back | overhead, into the ground |
| polearm | side on, point low | thrusts, twice from the left; a whirl after the one from below | one long lunge |
| scythe | upright beside the body | low sweeps with the whole body behind them, a full turn from above | a level reap right round |
| staff | held across | whirls end over end after every blow | a turn and two whirls |
| chain | wound back over the head | thrown out to the sides, swung round the head | a spin on the chain |

They are three tables in rig_clips.gd: `MOVESETS` (a cut: stretches of a clip, and `turn`, `lean`, `hop`, `whirl`, `roll`
on top, all explained above the table), `STANCES` and `FINISHERS`. A cut always lands at the end of `s`, whatever the
rest does. To read one: `--looktest=proof-line --rig --proof-figs=w:charm_staff --proof-times=9 --proof-cut=L|R|U|D|F|ready`
(a `build.py --looktest` pack) stands nine figures 0.05 s apart along it.

War, the raids and the shared war use the same cuts (looks only; the ticks are the rules'). Their swings are a `windup`
that lasts what the rules say and a `strike` as it lands, and a figure whose `swings` names a family takes both from its
`MOVESETS` row: `w` for the windup, with the body turned back against the cut (`WOUND`), then from the end of `w` to the end
of `s` in 0.05 s, as the plain blow always was, and the turns, whirls and second strokes after it. war_fight.gd sets
`swings` as each swing begins, from the weapon the rules have in that hand. `moveset` stays "" there: it would also bring
the stance, and the cuts made at work. A duel's foes leave `swings` "" and wind up the plain way. A row's `back` is a windup of its
own for War where the cut's `w` says too little: the twin blades' left cut coils low to one side with both blades, the heavy one to the other, its back shown. To look: `--proof-cut=warL|warR|warO`
as above, or `--autoplay=war --war-fight --war-arms=hay_reaper,watch_glaive,charm_staff,twin_fangs` (the hero, then the bots).

## Adding a weapon to a family

One row in each: items.json `weapons` (tier, family, damage, lock, window, price; `loot: true` and `drops` for a
dropped one), art.json `icons`, rig.json `hero.weapons` (the fallback look's piece), models/mod_wear.json `weapons`
(the model, and `item_dyes` to recolour it), tools/set_icons.py then `python3 tools/set_icons.py <id>`; a dropped
weapon also needs loot.json `weapons` (rarity, colour) and an entry in a foe's table. A hall's weapon adds `theme`
and `effect` (docs/GEAR_EFFECTS.md): effects work on every family. Then `python3 tools/content_lint.py` and
`PIN_UPDATE=1 node tools/check.js pin`.

## The nine weapons of 23 Dec

| Weapon | Family | Tier | Where |
|---|---|---|---|
| Watchman's Glaive | polearm | I | smith, 420 garlic |
| Moon Reaper (storm) | polearm | III | Pyre Guards (who carry one), Sutra Readers, tower elites |
| Pine Splitter (breaks guards) | polearm | IV | Ruin Keepers (who carry one), Bonesetters, tower elites |
| Hook and Chain | chain | II | smith, 700 |
| Kingfisher's Leash (frost) | chain | III | Stone Brutes (who carry one), Mire Chanters, Herbalists |
| Shadow Tether (chains build fast) | chain | V | Pyre Tenders, raiders |
| Charm Staff (ember) | staff | II | smith, 600 |
| Bell Staff (storm) | staff | III | Mire Hexers (staff carriers), Menders, Bell Wraiths |
| Jade Seal Staff (frost, cuts heal) | staff | IV | Choir Cantors, Penitents |

Jamsheed's random weapon can also be a Moon Reaper, Kingfisher's Leash or Bell Staff. The numbers are a first guess and
have only been fought by the robots.

## The two scythes of 28 Dec

| Weapon | Tier | Where |
|---|---|---|
| Haymaker's Reaper | II | smith, 680 garlic |
| Crow Moon (grave) | IV | Barrow Knights, Bell Wraiths, tower elites |

`models/wpn_scythe.glb` and one a hall (`wpn_<hall>_scythe.glb`, for forged weapons: no hall drops one yet) are made by
`tools/hall_blades.py`. A scythe's row in models/weapons.json also has `root` and `point`: where the blade leaves the
shaft and its point, which the swing's trail follows. Its numbers are a first guess, fought only by the robot.

## Measured 25 Dec (robot `--autoplay=x`, skills 20, three runs each; seconds to win, mean)

| Weapon | Bandit | Ruin Keeper | Drowned Abbess | Mean |
|---|---|---|---|---|
| Iron Longsword | 8.6 | 11.5 | 15.5 | 11.9 |
| Twin Fangs | 10.2 | 8.6 | 12.7 | 10.5 |
| Pyre Greatsword | 6.0 | 9.3 | 16.0 | 10.4 |
| Watchman's Glaive | 7.6 | 12.3 | 15.4 | 11.8 |
| Hook and Chain | 7.5 | 11.4 | 15.5 | 11.5 |
| Charm Staff | 7.0 | 12.1 | 14.1 | 11.1 |

(These and the numbers under "The families made level" are not comparable: other weapons, skills and robot.) Before the 25 Dec change (`surge` 2.5, `bind` 1.0). One fight swings by 2 to 3 seconds, so single runs mislead: the
24 Dec play-test's "8 against 13" was one run each. The staff was about 7% quicker than the longsword and the chain
about level; the robot never cuts at a guard, so it does not use BIND as a person would. On the owner's yes to slowing
both slightly: `surge` 2.5 to 2.2, `bind` 1.0 to 0.85.
After it (same method): Hook and Chain 8.3 / 9.4 / 13.5, Charm Staff 8.6 / 10.6 / 13.8. The change is smaller than the
run-to-run spread, so the robot cannot show it; judge it by hand.

## The one-off weapons (28 Dec)

Three weapons that no foe drops and no smith sells: each is the reward of one short, daft side quest in the home land.
They use the families above and add no rule of their own.

| Weapon | Family | What it has | Quest | Giver |
|---|---|---|---|---|
| Nan's Rolling Pin (`nans_pin`) | longsword | sunder, guard break 1.5 | Proper Pastry (`odd_pin`): three bandits, after Nan's thralls | Nan Harrow |
| Hobb's Prize Leek (`prize_leek`) | greatsword | leech | Best in Show (`odd_leek`): two poachers, then Maren judges it | Old Hobb |
| Stick of Saltcote Rock (`saltcote_rock`) | staff | storm | A Stick of Rock (`odd_rock`): the smith, then Sister Wren | Old Tam |

- The models are made in code by `tools/odd_weapons.py` (lathe shapes; no Blender needed), which also writes their rows in
  `models/weapons.json`. Icons by `python3 tools/set_icons.py nans_pin prize_leek saltcote_rock`.
- The quests are `game/data/quests_odd.json`, in the core pack; `quests.gd` `road()` reads the file with the east's quests,
  so they are offered once the first stair is done.
- Check: `node tools/check.js odd-quests` (the quest robot plays all three, `toffq_bot.gd` `SETS.odd`).
- The numbers are untried by hand. To add another: a row in the tool, the item rows as for any weapon, a quest in the file.

## Shapes of their own (28 Dec)

The Moon Reaper (a crescent, sharp on the inside), the Pine Splitter (a bearded axe with a back spike) and the Jade
Seal Staff (a seal's block and two paper charms) no longer borrow the naginata, pole axe and charm staff: each has its
own model, made by `tools/odd_weapons.py` beside the one-off weapons (its `blade` pieces are flat wedges), and its icon
is drawn from it. Their `item_dyes` rows still colour them. Two of the land's chains too: Kingfisher's Leash is a gaff with a bill-shaped blade, a cord and a float, and the
Shadow Tether a rope dart with a red tassel, both modelled at the size the chain-sickle is drawn in the hand. The Hook and
Chain and the halls' chains keep the kusarigama.

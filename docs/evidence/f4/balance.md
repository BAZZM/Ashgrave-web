# Weapon families made level (F4-7)

Base commit 73b78c46. Tool: `balance_sim.py` beside this file (packs this checkout into a scratch pack; nothing of it ships).

## Method

- Same weapon for every family but for the family: three sets of siblings (`STAND` in the tool: Still Water II, Lantern Vault III, Paper Keep V)
  with element, effect, trait and procs taken off. No hall has a scythe: Haymaker's Reaper at II, halfway from it to Crow Moon at III,
  Crossing Out less what Old Sumi's weapons have over the Paper Keep's at V.
- Hero level 8 (tier II), 20 (III), 40 (V), all skills equal, the same armour with no whole set. Foes: two wild, a guardian, a boss:
  brute, wight, guardian 1, Wickkeeper; keeper, sohei, guardian 3, Rombald; gytrash, barguest, Abbess, Unburied King.
- Tick combat with `--tickseed`, because the default mode draws its dice from the clock. The stock 0.1 s tick is too coarse for this: it
  rounds a greatsword's 0.345 s to 0.3 and its 0.36 to 0.4. The scratch pack uses a 0.02 s tick, a frame clock in place of the
  wall clock, and the fight's own dice for glances. The same 32 fights twice gave identical files.
- The robot misses a quarter of the blows, cuts at most five times a second, takes a quarter of each blow's damage (so that it
  lives; "health lost" below is scaled back to full blows).
- Time is the fight's own clock: hit-stop and slow motion are not in it. Each foe counts the same; a family's figure is its time
  over the mean of the seven for that foe, averaged. `se` is its standard error.

The shipped robot never cuts at a closed guard, so BIND and CRUSH did not exist for it. Mode `guard` adds such a cut every 0.5 s for the
chain, greatsword and polearm; the other four play as in `plain`. Mode `hand` also ends on TEMPEST in place of FLURRY. Still not in it:
perfect parries on purpose, blocking, choosing when to surge, CLEAVE, bows, switching weapons.

## Before (mode guard, seeds 6-10; stopped at 370 of 420 fights by a usage limit)

| family | time, early | time, middle | time, late | time, all | health lost | blows taken | by execution | executions | surges | cuts | guard cuts | won |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| longsword | +7% (se 1.8) | +5% (se 2.5) | +13% (se 3.7) | +9% (se 1.6) | 15% | 0.7 | 56% | 1.62 | 0.50 | 17 | 0.0 | 53/53 |
| twin | +8% (se 1.7) | +6% (se 2.2) | +6% (se 3.2) | +7% (se 1.4) | 15% | 0.7 | 56% | 1.58 | 0.54 | 20 | 0.0 | 53/53 |
| greatsword | -7% (se 2.3) | -4% (se 4.1) | -9% (se 2.6) | -7% (se 1.8) | 14% | 0.7 | 61% | 1.58 | 0.37 | 11 | 6.8 | 53/53 |
| polearm | +2% (se 2.8) | -2% (se 4.1) | -8% (se 2.3) | -3% (se 1.8) | 16% | 0.7 | 62% | 1.63 | 0.46 | 12 | 7.4 | 53/53 |
| chain | -16% (se 2.1) | -14% (se 4.0) | -22% (se 2.0) | -17% (se 1.7) | 12% | 0.5 | 72% | 1.67 | 0.31 | 14 | 6.2 | 53/53 |
| staff | -10% (se 1.3) | -6% (se 2.3) | +2% (se 3.5) | -5% (se 1.5) | 13% | 0.6 | 72% | 1.67 | 1.60 | 14 | 0.0 | 53/53 |
| scythe | +15% (se 1.8) | +15% (se 2.3) | +17% (se 3.0) | +16% (se 1.4) | 15% | 0.7 | 57% | 1.62 | 0.50 | 15 | 0.0 | 52/52 |

| seconds to win | brute | wight | guardian1 | wickkeeper | keeper | sohei | guardian3 | rombald | gytrash | barguest | abbess | king |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| longsword | 12.3 | 10.0 | 18.9 | 14.2 | 9.9 | 12.0 | 15.7 | 28.1 | 10.1 | 11.9 | 15.2 | 25.7 |
| twin | 11.8 | 10.3 | 18.9 | 15.1 | 9.5 | 11.9 | 15.9 | 29.9 | 8.7 | 11.4 | 13.1 | 27.8 |
| greatsword | 9.6 | 7.9 | 15.7 | 15.7 | 8.4 | 9.4 | 19.8 | 22.6 | 8.0 | 7.7 | 15.6 | 20.5 |
| polearm | 12.8 | 8.9 | 15.7 | 14.9 | 8.4 | 9.8 | 19.2 | 24.8 | 8.0 | 7.9 | 15.5 | 20.1 |
| chain | 9.3 | 7.6 | 14.1 | 12.8 | 7.8 | 9.1 | 16.1 | 20.1 | 7.1 | 7.4 | 12.2 | 16.6 |
| staff | 9.3 | 7.3 | 17.0 | 14.1 | 8.3 | 10.2 | 17.6 | 22.0 | 7.9 | 9.9 | 15.6 | 25.2 |
| scythe | 13.4 | 10.4 | 20.4 | 15.5 | 10.4 | 12.5 | 19.6 | 29.8 | 9.9 | 11.9 | 16.2 | 28.1 |

## After (mode guard, seeds 6-10)

| family | time, early | time, middle | time, late | time, all | health lost | blows taken | by execution | executions | surges | cuts | guard cuts | won |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| longsword | +6% (se 1.7) | +5% (se 2.4) | +10% (se 3.3) | +7% (se 1.5) | 17% | 0.8 | 57% | 1.62 | 0.50 | 17 | 0.0 | 60/60 |
| twin | +8% (se 1.7) | +5% (se 2.2) | +5% (se 2.5) | +6% (se 1.2) | 16% | 0.8 | 55% | 1.58 | 0.53 | 20 | 0.0 | 60/60 |
| greatsword | -7% (se 2.3) | -3% (se 4.1) | -6% (se 2.9) | -6% (se 1.8) | 16% | 0.8 | 60% | 1.58 | 0.35 | 11 | 7.0 | 60/60 |
| polearm | +1% (se 2.8) | -2% (se 4.0) | -7% (se 2.3) | -2% (se 1.8) | 17% | 0.8 | 62% | 1.63 | 0.45 | 12 | 7.5 | 60/60 |
| chain | -8% (se 2.4) | -3% (se 2.1) | -12% (se 2.1) | -8% (se 1.3) | 15% | 0.7 | 65% | 1.65 | 0.50 | 18 | 7.0 | 60/60 |
| staff | -8% (se 1.5) | -5% (se 1.4) | +3% (se 2.5) | -3% (se 1.1) | 14% | 0.6 | 67% | 1.67 | 1.63 | 18 | 0.0 | 60/60 |
| scythe | +9% (se 2.3) | +3% (se 2.7) | +7% (se 2.6) | +6% (se 1.5) | 17% | 0.8 | 57% | 1.62 | 0.47 | 13 | 0.0 | 60/60 |

| seconds to win | brute | wight | guardian1 | wickkeeper | keeper | sohei | guardian3 | rombald | gytrash | barguest | abbess | king |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| longsword | 12.3 | 10.0 | 18.9 | 14.2 | 9.9 | 12.3 | 16.2 | 28.2 | 10.3 | 11.4 | 15.0 | 25.4 |
| twin | 11.8 | 10.3 | 18.9 | 15.1 | 9.5 | 12.2 | 16.3 | 29.3 | 8.8 | 11.3 | 13.3 | 28.0 |
| greatsword | 9.6 | 7.9 | 15.7 | 15.7 | 8.4 | 10.2 | 19.0 | 24.1 | 8.2 | 8.5 | 15.8 | 20.8 |
| polearm | 12.8 | 8.9 | 15.7 | 14.9 | 8.4 | 10.8 | 18.7 | 25.0 | 8.2 | 8.4 | 15.6 | 20.5 |
| chain | 9.9 | 8.9 | 14.4 | 14.2 | 8.8 | 10.6 | 15.7 | 27.6 | 7.9 | 8.6 | 13.2 | 20.2 |
| staff | 9.5 | 8.1 | 17.5 | 13.4 | 8.4 | 10.6 | 16.5 | 24.8 | 8.3 | 10.1 | 14.6 | 27.9 |
| scythe | 11.7 | 10.0 | 20.0 | 15.3 | 8.8 | 11.5 | 18.8 | 26.2 | 8.3 | 11.4 | 15.7 | 26.3 |

The after table is joined from runs on three packs as the numbers were tuned: each family's rows were played with that family's final
numbers, save that only Red Margin changed last (longsword, level 40, played again with it). Chain and scythe were tuned partly on these
seeds.

## Other looks at it

Mode plain, before, seeds 1-5 (the robot as shipped; here the greatsword looks slow, and is not once CRUSH is used):

| family | time, early | time, middle | time, late | time, all | health lost | blows taken | by execution | executions | surges | cuts | guard cuts | won |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| longsword | -1% (se 2.1) | +4% (se 2.3) | +9% (se 3.8) | +4% (se 1.6) | 18% | 0.8 | 53% | 1.60 | 0.50 | 18 | 0.0 | 60/60 |
| twin | +6% (se 3.9) | +2% (se 2.3) | -1% (se 3.2) | +3% (se 1.9) | 19% | 0.8 | 53% | 1.60 | 0.55 | 21 | 0.0 | 60/60 |
| greatsword | +5% (se 3.0) | +5% (se 3.4) | +6% (se 4.5) | +5% (se 2.1) | 20% | 0.9 | 60% | 1.60 | 0.48 | 13 | 0.0 | 60/60 |
| polearm | +6% (se 2.5) | +5% (se 2.0) | +0% (se 2.6) | +4% (se 1.4) | 18% | 0.8 | 60% | 1.65 | 0.47 | 14 | 0.0 | 60/60 |
| chain | -13% (se 2.5) | -15% (se 2.5) | -18% (se 2.4) | -15% (se 1.4) | 16% | 0.7 | 67% | 1.67 | 0.40 | 16 | 0.0 | 60/60 |
| staff | -14% (se 2.2) | -13% (se 2.1) | -6% (se 3.3) | -11% (se 1.5) | 16% | 0.7 | 71% | 1.67 | 1.57 | 15 | 0.0 | 60/60 |
| scythe | +11% (se 3.2) | +11% (se 2.4) | +10% (se 3.3) | +10% (se 1.7) | 20% | 0.9 | 55% | 1.63 | 0.48 | 15 | 0.0 | 60/60 |

Mode hand, seeds 1-5, time against the mean, before -> after (only chain, staff and scythe played again; same seeds): longsword +7 -> +6, twin +10 -> +9,
greatsword -4 -> -5, polearm -2 -> -3, chain -18 -> -4, staff -9 -> -7, scythe +16 -> +4 (se 1.1 to 2.0).

Long fights (foes with five times the health, keeper and guardian 3, 12 fights a family), before -> after: longsword -3 -> -6, twin +4 -> +2, greatsword +7 -> +6,
polearm +3 -> +1, chain -20 -> -3, staff +3 -> 0, scythe +7 -> +1 (se 2.3 to 4.4; Red Margin stood at 1.2 in the after run).

Twin blades with a quicker hand (0.15 s between cuts, others at 0.2): -8% in place of +6%. They depend on the player's hand, so they were left alone.

## What was changed, and why

| Change | From | To | Why |
|---|---|---|---|
| chain `break_mult` | II 1.2, III 1.25, IV 1.3, V 1.4 (Plumb Line 1.6, Run-On Sentence 1.45) | 0.9, 0.95, 0.95, 1.0 (1.2, 1.05) | 72% of its damage was executions: the fastest real cutter also had the most posture a cut |
| chain growth along an opening (`Tune.WEAPON.chain.chain`) | 0.05 | 0.03 | the rest of the gap |
| PARCEL KNOT posture | 1.0 | 0.7 | its long hold is its point |
| KETTLE'S ON posture, damage | 1.0, 0.85 | 0.5, 0.7 | three surges for another family's one |
| scythe `reap` | 1.5 | 2.0 | slowest family; its own rule made worth waiting for |
| scythe `break_mult` | 1.1, 1.2, 1.25 | 1.3, 1.4, 1.45 | the same |
| BARN DOOR `most` | none | 85% of a bar | it filled a fresh bar with every greatsword (1.4 x 81 = 113) |
| Red Margin `break_mult` | 1.0 | 1.15 | below Wet Paint in every number |

`bind` stays at 0.85 (the owner's yes of 25 Dec), but the lower `break_mult` scales it too: a bound cut now adds about a quarter to
three tenths less posture than it did.

Left alone: greatsword, polearm, twin and longsword numbers. Health lost is 14 to 17% for all, so no family trades time for safety in these runs, and the
greatsword needs no such excuse.

BARN DOOR on a fresh Unburied King (`--surge`; Ballad Breaker, Pyre Greatsword, Reet Big Brush): posture 100 and broken before, 85 and not broken after.
In the same tuning runs the cap cost the greatsword 0% in time.

Red Margin against its tier, as the weapons really are (Abbess, barguest, King; 12 seeds each, mean seconds): 18.4 before, 16.8 at 1.15; Wet Paint 17.9,
Kiln Edge 17.6 (se about 0.5). 1.1 gave 17.0, 1.2 gave 15.7 (too much). Gritstone Club is 14.0: its Quake is well ahead of the others, and was not touched.

The other tier IV-V pieces of the F4-2 table are armour. Each is part of a whole set that now has a rule of its own, and armour rows
were outside this task's files, so they stay. At tier II Hook and Chain is still below Eel Line and Ivy Snare (the smith sells it; they are a hall's).

**Gritstone Club, later the same day (F4-9):** `break_mult` 1.3 to 1.1, since Quake multiplies it by up to another 1.65. Mean seconds over Abbess, barguest, King, 6 seeds each:
15.3 (Red Margin 16.3, Wet Paint 17.2 in the same run). It still leads its tier, by 6% and not by 17%. Row: `items.grit_club.info.break_mult` and its table row.

## Short of the aim

- The chain is at -8% (se 1.3), just past the 7% aimed at, and -12% at level 40. Half a guard-breaking step more would do it; a robot that
  cuts at every guard is the chain's best case, so it was left.
- Single levels go past 7%: longsword +10% at 40, scythe +9% and twin +8% at 8, chain and staff -8% at 8.
- No person has fought with these numbers. Generated chains, scythes and tier V longswords found from now on follow the new rows (arms.gd `norm`); those in a save keep theirs.

## Found on the way

Rombald's stone is never drawn: `boss_acts.gd` `_heft` calls `Mats.std` with a Color where it wants a dictionary, a script error each throw.
The tool mends it in its scratch pack only: `.std({"albedo_color": Color("#69768F")})`.

## `pin-content`: this task's rows (not recorded again)

```
items.censer_chain.info.break_mult 1.25 -> 0.95
items.crossing_out.describe (words)
items.crossing_out.info.break_mult 1.25 -> 1.45
items.crow_moon.describe (words)
items.crow_moon.info.break_mult 1.2 -> 1.4
items.eel_line.info.break_mult 1.2 -> 0.9
items.glass_thread.info.break_mult 1.4 -> 1.0
items.hay_reaper.describe (words)
items.hay_reaper.info.break_mult 1.1 -> 1.3
items.hook_and_chain.info.break_mult 1.2 -> 0.9
items.ivy_snare.info.break_mult 1.2 -> 0.9
items.kingfisher_leash.info.break_mult 1.25 -> 0.95
items.plumb_line.info.break_mult 1.6 -> 1.2
items.rattle_chain.info.break_mult 1.3 -> 0.95
items.red_margin.info.break_mult 1.0 -> 1.15
items.red_ribbon.info.break_mult 1.4 -> 1.0
items.run_on_sentence.info.break_mult 1.45 -> 1.05
items.shadow_tether.info.break_mult 1.4 -> 1.0
tables.combat_tune.FAMILY_TIPS.scythe (words)
tables.combat_tune.WEAPON.chain.chain 0.05 -> 0.03
tables.combat_tune.WEAPON.scythe.reap 1.5 -> 2.0
tables.items.WEAPONS.censer_chain.break_mult 1.25 -> 0.95
tables.items.WEAPONS.crossing_out.break_mult 1.25 -> 1.45
tables.items.WEAPONS.crow_moon.break_mult 1.2 -> 1.4
tables.items.WEAPONS.eel_line.break_mult 1.2 -> 0.9
tables.items.WEAPONS.glass_thread.break_mult 1.4 -> 1.0
tables.items.WEAPONS.hay_reaper.break_mult 1.1 -> 1.3
tables.items.WEAPONS.hook_and_chain.break_mult 1.2 -> 0.9
tables.items.WEAPONS.ivy_snare.break_mult 1.2 -> 0.9
tables.items.WEAPONS.kingfisher_leash.break_mult 1.25 -> 0.95
tables.items.WEAPONS.plumb_line.break_mult 1.6 -> 1.2
tables.items.WEAPONS.rattle_chain.break_mult 1.3 -> 0.95
tables.items.WEAPONS.red_margin.break_mult 1.0 -> 1.15
tables.items.WEAPONS.red_ribbon.break_mult 1.4 -> 1.0
tables.items.WEAPONS.run_on_sentence.break_mult 1.45 -> 1.05
tables.items.WEAPONS.shadow_tether.break_mult 1.4 -> 1.0
```

"(words)": the scythe's line says 2x in place of 1.5x. The base commit's own data already differs from the pin (read off the same output; the base was not run): the earlier F4 branches' rows (rings, loot, the
Assizes' quests). Those are not from here.

## Again

```bash
export GODOT_BIN=/path/to/Godot_v4.5.2-stable_linux.x86_64
S=docs/evidence/f4/balance_sim.py
python3 $S pack /tmp/new.pck                     # this checkout; for "before", the same from a checkout of 73b78c46 with the tool copied in
python3 $S run /tmp/new.pck /tmp/new.jsonl --seeds=5 --first=6 --mode=guard --jobs=2     # 420 fights, about 15 minutes; goes on where it stopped
python3 $S table /tmp/new.jsonl
python3 $S run /tmp/new.pck /tmp/hand.jsonl --seeds=5 --mode=hand                        # or --mode=plain
python3 $S run /tmp/new.pck /tmp/twin.jsonl --seeds=5 --first=6 --families=twin "--args=--botpace=0.15"
python3 $S pack /tmp/real.pck --stand=0          # the weapons as they really are
python3 $S run /tmp/real.pck /tmp/rm.jsonl --seeds=12 --stages=late --foes=abbess,barguest,king --weapons=red_margin,wet_paint,kiln_edge,grit_club
```

Long fights: `pack --edit=FILE.py`, the file holding
`swap(files,"scripts/duel.gd","\te_hp = def.max_hp\n\te_speed = def.speed\n","\tdef.max_hp *= 5.0\n\te_hp = def.max_hp\n\te_speed = def.speed\n")`,
then `run ... --seeds=3 --mode=guard --stages=middle,late --foes=keeper,guardian3`.

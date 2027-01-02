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
the set: Heron and Paper are like Duelist, Wickkeeper and Cairn like Warden, and each has a rule of its own ("What a whole set does").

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

## Procs

An effect is a flat number, always on. A proc is a small rule on a weapon: WHEN something happens in the fight, IF this
holds, DO that. A weapon's row carries `procs`, up to three `{"id", "rank"}` (rank 1 to 3); `Run.stats().procs` is the blade
in hand's. They work beside its `effect`, in fights against foes only: never against a player, where `gear_fx` is emptied too.

- `game/scripts/procs.gd`: the table and the rules, no nodes. `fire(state, event, ctx)` answers with the deeds to do.
- `game/scripts/duel_procs.gd`: tells it what happened in a duel and does the deeds. Made only when the weapon has procs.
- Caps are `Tune.PROC` (`combat_tune.gd`).

What the player sees: the proc's name floats up in its colour when it fires (at most every 2.5 s each), stacks are pips under
the hero's bars, and the pause page lists the weapon's procs.

### The words a rule is made of

| | |
|---|---|
| WHEN | `start`, `cut`, `guard` (a cut on a closed guard), `parry`, `perfect`, `deflect`, `block`, `dodge` (tag `perfect`), `hurt`, `open` (an opening begins), `break` (a guard is broken), `exec`, `kill`, `surge`, `flask`, `low` (health falls past 35%) |
| IF | `tags`: `combo`, `riposte`, `ender` (either), `heavy`, `low`, `hale` (80% or more), `weak`, `resist`, `burn`, `bleed`, `chill`, `shock`; `n`, `nth`, `from`: which cut of the chain; `first`: seconds into the fight; `dry`: seconds unhurt; `full` stacks; `chance` |
| DO, kept by the rules | `hit` (this cut), `next` (so many cuts), `might` (cuts, for seconds), `window` (parry window), `harm` (blows taken) |
| DO, done by the duel | `heal`, `pay`, `guard`, `surge`, `dodge`, `ward`, `posture`, `strike`, `shock`, `burn`, `chill`, `bleed`, `rupture`, `clear`, `hold` |
| MORE | `gain` a stack, `per` stack, `spend` them all, `cd` a cooldown |
| Stacks | `most`, `hurt` (how many a blow costs), `decay` (seconds until one fades), `keep` (to the next fight, until the page is closed) |

"Shocked" is a state of its own: five seconds after a storm blade's perfect parry or a proc's bolt. It does nothing alone;
Storm Tinder asks for it.

### The guards

- At most three procs a weapon. Together they give one cut at most +100%, a blow taken 25% either way, the parry window
  0.05 s, an opening 0.8 s, a cut's bleed 20% (with the Bleed effect's share counted in).
- Healing comes from a pool of 5% of full health that fills at 0.4% a second, less what Mending already gives.
- Bolts, steam and a rupture are side blows and a proc's fire burns at half an ember blade's: none is ever the last blow.
- The same buff asked for twice is renewed, not doubled. A price in health stops at 10%.
- A deed can cause another event (posture that breaks a guard) but never the one it came from (`within`), so chains end.

### The table

Numbers at rank III; ranks I and II are smaller, mostly about half and three quarters (`n` in the table). A family in brackets is the only one that rolls it.

| Name | Id | Prefix | Rank III |
|---|---|---|---|
| Answering Steel | `answering_steel` | Answering | Perfect parry: next cut +80% |
| Borrowed Thunder | `borrowed_thunder` | Thundering | Perfect parry: a bolt for 200% of a cut, and shock |
| Kettle Smoke | `kettle_smoke` | Smoking | Perfect parry: the foe burns for 6s |
| Moon Debt | `moon_debt` | Moonlit | Perfect parries lend 3 moons: a combo repays +25% each |
| Drum Count | `drum_count` | Drumming | Each parry: cuts +8%, up to 5; a blow taken ends it |
| Still Pond | `still_pond` | Still | Unhurt for 6s: a parry widens your window 0.04s |
| Mountain Reply | `mountain_reply` | Stubborn | Heavy blow parried: +12 posture, +20% guard |
| Arrow Tithe | `arrow_tithe` | Tithing | Shot turned back: +16 surge, next cut +25% |
| Straw Proxy | `straw_proxy` | Strawbound | 7 parries unhurt: a straw proxy takes the next blow |
| Third Bell | `third_bell` | Ringing | Every third cut of a chain +40% |
| River Run | `river_run` | Running | From a chain's 4th cut, each holds the foe open 0.2s |
| Snow Load | `snow_load` | Drifting | Nine cuts pile up snow; the next brings it down: +100% |
| Red Ledger | `red_ledger` | Reddened | A combo's last cut bleeds for 20% of itself |
| Called Debt | `called_debt` | Reckoning | Combo on a bleeding foe: all its bleed at once, +50% |
| Crooked Coin | `crooked_coin` | Crooked | Three cuts in twenty land +90% |
| Winter Lacquer | `winter_lacquer` | Lacquered | A combo's last cut chills for 4s |
| Kiln Memory | `kiln_memory` | Fired | A cut on a chilled foe sets it alight for 4s |
| Steam Knife | `steam_knife` | Steaming | Burning and chilled: steam for 250% of a cut, chill ends |
| Storm Tinder | `storm_tinder` | Tindered | Cuts on a burning, shocked foe +40% |
| Thin Ice | `thin_ice` | Brittle | Cuts on a chilled foe: +4 posture |
| Contrary Wind | `contrary_wind` | Contrary | Cuts on a foe that resists this blade +30% |
| Cracked Gate | `cracked_gate` | Gatebreaking | Break a guard: cuts +20% for 6s |
| Quiet Verdict | `quiet_verdict` | Verdict | Execution: +25 surge, heals 4% |
| Merit Beads | `merit_beads` | Beaded | Perfect parry: a bead; execution or kill: each heals 1% |
| Tally Cord | `tally_cord` | Tallying | Kills tie 5 knots, cuts +3% each; a blow unties one |
| Last Candle | `last_candle` | Candlelit | Below 35% health: cuts +30% |
| Paper Heart | `paper_heart` | Paperhearted | Falling below 35% health: heals 5%, +50% guard |
| Dry Robe | `dry_robe` | Unstained | Above 80% health: cuts +10% |
| First Snow | `first_snow` | Early | The first 10s of a fight: cuts +20% |
| Heron Step | `heron_step` | Stepping | Dodge a blow: next cut +50% |
| Shed Skin | `shed_skin` | Shedding | Hurt: a dodge back, blows -16% for 4s |
| Red Bargain | `red_bargain` | Bargaining | Each opening costs 2% health: cuts +16% for 4s |
| Glass Oath | `glass_oath` | Oathbound | Cuts +14%, but blows on you +10% |
| Spilled Sake | `spilled_sake` | Drunken | Flask: cuts +40% for 6s, parry window narrower |
| Temple Fire | `temple_fire` | Templefire | Surge spent: the foe burns 4s, next 3 cuts +25% |
| Second Answer | `second_answer` | Twiceborn | (longsword) After a riposte, the next 2 cuts +40% |
| Two Crows | `two_crows` | Crowing | (twin) From a chain's 5th cut, each lands again for 30% |
| Falling Temple | `falling_temple` | Toppling | (greatsword) Execution: the next 2 cuts +60% |
| Long Hello | `long_hello` | Far | (polearm) First cut of an opening +30%, and a dodge back |
| Tight Leash | `tight_leash` | Leashed | (chain) Each bind: the next cut +10%, up to 5 binds |
| Long Sutra | `long_sutra` | Chanting | (staff) Parry: +4 surge. Surge spent: +40% guard |
| Full Swathe | `full_swathe` | Swathing | (scythe) Every third cut +40%, and it bleeds 20% |

Merit Beads' beads also give 5 surge each. Pairs meant to be found: Winter Lacquer chills, Kiln Memory lights the chilled, Steam
Knife spends both; Red Ledger or a Bleed blade feeds Called Debt; Borrowed Thunder and Kettle Smoke make Storm Tinder's foe;
Glass Oath's price is softened by Shed Skin; Red Bargain's leads down to Last Candle.

### Measured

Three rank III procs against the same iron longsword without any; the `perfect` robot, missing one blow in ten, seeded duels run
headless. An execution takes a share of the foe's health whatever the blade is (a third of The Thirteenth's), so a boss falls to two of them
and a little cutting, and the plain numbers hide what a proc adds. The last columns were taken with executions cut to a twentieth
(a build for measuring only): what the blade itself does over a fight of half a minute. Damage taken varies from set to set of seeds
by about a sixth, so only the larger differences there mean something.

| Procs | Keeper, 24 duels: time, taken | The Thirteenth, 24 duels: time, taken | The Thirteenth, blade alone, 12 duels: time, taken |
|---|---|---|---|
| none | 7.0 s, 4% | 14.5 s, 12% | 37.2 s, 54% |
| Answering Steel, Borrowed Thunder, Kettle Smoke | 6.7 s (x1.05 as fast), 5% | 13.6 s (x1.07 as fast), 14% | 30.5 s (x1.22 as fast), 52% |
| Third Bell, Snow Load, Red Ledger | 6.7 s (x1.05 as fast), 5% | 13.6 s (x1.07 as fast), 14% | 29.7 s (x1.25 as fast), 50% |
| Glass Oath, Dry Robe, First Snow | not run | not run | 32.0 s (x1.16 as fast), 48% |
| Winter Lacquer, Kiln Memory, Steam Knife | 6.8 s (x1.03 as fast), 5% | 14.5 s (x1.00 as fast), 13% | 32.9 s (x1.13 as fast), 51% |
| Red Bargain, Cracked Gate, Quiet Verdict | 6.7 s (x1.05 as fast), 5% | 13.9 s (x1.05 as fast), 12% | 26.3 s (x1.41 as fast), 33% |
| Drum Count, Still Pond, Heron Step | 6.8 s (x1.04 as fast), 5% | 14.1 s (x1.04 as fast), 13% | 30.7 s (x1.21 as fast), 50% |
| Borrowed Thunder, Kettle Smoke, Storm Tinder | 6.6 s (x1.05 as fast), 5% | 11.8 s (x1.23 as fast), 11% | 27.3 s (x1.36 as fast), 41% |

So three procs that suit the hand make the blade about 15 to 40% stronger, and a boss fight 0 to 23% shorter. A weaker player (the
plain robot, missing one in four, blade alone) gets 0 to 29%: the parry and storm sets give little without perfect parries. Winter Lacquer's
chill slows the foe, so it comes less often to be parried: safer, not faster.

### Adding one

One row in `procs.gd` `TABLE`: name (two words at most), prefix (one), families, weight, col, `n`, rules, slip (under 60
characters at every rank). A new deed is a line in `duel_procs.gd`; a new event is one `procs.on("...")` where it happens.
`node tools/check.js procs` fires every row from a scripted list and holds the slips to their length. `--procs=third_bell:3,moon_debt:1`
gives a duel robot procs whatever it wears; it prints `PROCS id=fires ...` at the end.

## What a whole set does, and the rings

Until January 2027 thirteen of the fifteen sets were Warden or Duelist again with more defence, and there were two rings. Now each of
the thirteen has a small rule of its own **beside** the bonus it is `like` (that and its `stats` are as they were; a mix of pieces still
keeps the old bonus), at work with all three pieces on. The rules are written in the procs' words, in `procs.gd` `WORN`, by the set's
id, with one rank; `Run.stats().worn` names what is worn whole and the ring, and `duel.gd` puts them beside the weapon's procs (past
the three a weapon may have; the caps above hold over all of them together). Against foes only.

| Tier | Set | Own rule | Does | Suits |
|---|---|---|---|---|
| II | Heron | Long Wait | Unhurt for 5s: an opening's first cut +30% | patience |
| II | Old Pine | Deep Roots | A blow that hurts you: +10 posture on the foe (every 4s at most) | trading blows |
| III | Wickkeeper | Trimmed Wick | Surge spent: the foe burns 5s, +25% guard | surge |
| IV | Paper | Clean Page | Until a blow lands on you: cuts +10% (one its paper double takes does not count) | not being hit |
| IV | Drum | Four Beats | Each blow blocked: the next cut +12%, up to 4 beats | blocking |
| IV | Ronin | Nowt Left | Below 35% health: cuts +25% | living low |
| IV | Fox | Fox Steps | Perfect dodge: the next 2 cuts +20% | dodging |
| IV | Neilseal | Fish Supper | Flask: +50% guard, blows on you -20% for 10s | flasks |
| V | Cairn | Another Stone | Each blow taken: blows on you -5%, up to 4 stones | long fights |
| V | Shogun | Banners Up | Break a guard: +10 surge, +25% guard | breaking guards |
| V | Raven | First Pickings | Execution: heals 3%, the next 3 cuts +20% | executions |
| V | Glass | Clear Glass | Perfect parry: cuts +5%, up to 5; a blow taken ends it | perfect parries |
| V | Sumi | Signed Work | A combo's last cut +15%, and +6 surge | drawn combos |

| Ring | Does | Costs | From |
|---|---|---|---|
| Ember, Oath | surge fills 20% faster; parries heal 4 | nothing | as before |
| Clog Ring | a parry 0.06 s wider | one dodge only, and it refills slowly | the smith, 2,600 garlic |
| Tightwad's Ring | blows on you -20% | 3 garlic for each point kept off; an empty purse, no help | the smith, 4,200 garlic |
| Teetotal Ring | cuts +12% | no flask in a fight (on the land outside one you may drink) | the Night Foreman's first defeat, the tower's fourth elite 8% |
| Eel Ring | perfect dodge: heals 2%, next cut +40% | a parry 0.04 s narrower | hexers and chanters 3% |
| Early Lark Ring | a fight's first 10 s: cuts +25% | cuts -8% after that | the Knocker-Up's first defeat, crow lads 3% |

The five new ones carry `pve` in `items.json`: against another player they are nothing at all, good or bad. What is a plain number
(`window`, `damage`, `dodge_most`, `dry`) stands in the row; the rest in `WORN`.

Shown: the rule's name floats up when it goes off (every 7.5 s at most, being worn all the time), stacks are pips as a proc's are, a toll says
its garlic over the hero, the pause page lists set and ring after the weapon's procs, the bag and the smith say on a piece what its
three do together, and a comparison says `-FOX SET` when a change would break one.
To add one: a row in `WORN`, and for a set the same id in `sets`. The check is `gear`.

Measured with the duel robots in the native engine, mean of 10 duels a cell before and after (`--train=dmg=0.25`: the robots take a
quarter of each blow so that all of them live; the King's own hero is level 28, the others 16). A dozen duels differ by 3 to 8% in time from luck
alone, and health lost by far more, so nothing below is finer than that.

| Set, robot | Ruin Keeper | Grandfather Shears | The Unburied King |
|---|---|---|---|
| Fox, dodging | 17.1 to 16.4 s | 14.0 to 13.5 s | 35.6 to 37.0 s |
| Glass, perfect parries | 5.4 to 5.1 s | 7.7 to 8.2 s | 23.0 to 22.2 s |
| Shogun, average | 10.9 to 10.4 s | 11.7 to 12.6 s | 28.8 to 27.5 s |

Against the King with 20 duels each: Raven 26.7 to 25.8 s (health lost 18 to 15%), Paper 27.0 to 28.1 s (11 to 9%), Sumi 27.7 to
26.3 s (14 to 9%). So the rules are felt as they happen and do not move a fight past luck: three executions decide a boss.
Fox with three cuts and Shogun with 15 surge were 14 to 19% faster in some cells, and were cut back for it.

| Ring, average robot, 6 duels | Keeper | Shears | King |
|---|---|---|---|
| none | 10.2 s | 12.0 s | 24.4 s |
| Oath / Ember | 10.9 / 9.7 | 10.3 / 11.6 | 24.8 / 23.1 |
| Clog | 8.9 | 12.4 | 24.1; a dodging robot lost 35% of its health instead of 17% |
| Tightwad's | 10.8 | 11.8 | 23.6 |
| Teetotal | 10.0 | 11.2 | 23.6 |
| Eel | 11.3 | 11.7 | 25.6; 21.0 against 22.8 for a robot of perfect parries |
| Early Lark | 9.2 | 10.3 | 24.6 |

Not measured: blocking between cuts (Four Beats: no robot does both), drawn combos as a hand draws them, and a player who lives below a third.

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

## The worked blade's execution

An execution takes a share of a foe's health (`Tune.B1.exec_share` by kind, `EnemyDef.exec_share` for a named boss: the
owner's numbers, 19 Dec). Those shares are what a plain blade takes. Since a boss falls to two or three executions and
a little cutting, a better blade used to change a boss fight very little. Now the work in the blade in hand counts
(`Tune.EXEC_MIGHT`, `Run.exec_might()`):

- work = (1 + rank's gain) x (1 + edge's gain) - 1, plus 0.03 for each rank of each proc on it
- the share is multiplied by 1 + min(`most` 0.35, `per` 0.35 x work), and never passes `cap` (the whole of the foe), nor `guardian` (0.45) of a guardian's health: two executions must not end such a fight, and none may skip a boss's scene (agreed with `boss_acts.gd`'s thread)
- never against a player; `--exec-might=0` switches it off, `--plus=N` and `--honed=N` set rank and edge for a measurement

| blade | work | a 0.30 boss share | a 0.70 land share |
|---|---|---|---|
| plain | 0 | 0.30 | 0.70 |
| rank 2 | 0.30 | 0.33 | 0.77 |
| rank 2, edge 5 | 0.56 | 0.36 | 0.84 |
| legend, rank 5, edge 5, three rank III procs | 1.12 | 0.405 (the cap) | 0.945 |

Measured (perfect robot missing 1 in 10, The Thirteenth, iron longsword, 6 fights each): plain 18.7 s and 3 executions;
rank 2 and edge 5 with the rule off 15.8 s and 2.5; with it 13.4 s and 2. Land foes fall to one execution either way.

## How a blade shows it

- **Its hall, by its outline.** Every hall has one shape of blade that its longsword, twin, greatsword, polearm and scythe share,
  and a staff head of its own: Still Water a heron's beak, Old Pine a leaf with a saw back, Lantern Vault a flame, Hollow
  Drum a chopper with lightning down its back, Paper Keep a folded strip, The Twelve a standing stone, Glass Kiln a shard.
  They are made by `tools/hall_blades.py` with Blender as a Python module (`pip install bpy`; no laptop), into
  `models/wpn_<hall>_<family>.glb`, and named for each item in `models/mod_wear.json` `weapons` (an item row's own `model` and `dyes` go first).
  A hall's chain (28 Dec) has that blade as a hook on a short haft, and a line and weight of its own: Still Water an eel, Old Pine a
  bramble and a pine cone, Lantern Vault a lit censer, Hollow Drum bells and a beater, Paper Keep a folded ribbon and its seal, The Twelve
  a rope and plumb bob, Glass Kiln drops of glass and a burst gather. They are drawn stiff, as the plain sickle and chain is.
- **The land's named weapons** (29 Dec) are each one thing of their own, at their family's size: `tools/land_blades.py`, into
  `models/wpn_<item>.glb`. Warden's Brand a branding iron, Frostbite Pair icicles, Stormcleaver struck by lightning, Gravecutter a peat
  spade, Oathkeeper with its oath tied on, Rook Talons a rook's foot, Choir Needles a tuning fork, Barrow Cleaver a ploughshare on a
  barrow's wheel, Ashen Headsman's flat end and embers, Crow Moon a crescent and its crow, Pyre Greatsword a lit faggot, Ballad-Breaker a plectrum.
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

## Old Sumi's set (theme `sumi`)

Eleven pieces no hall drops: they come from beating the painted shadows of old bosses in Old Sumi's ring
(`Loot.roll_theme("sumi", chance)`). They fuse as a hall's do, with any spare of the set. Tier V all, no element. A weapon
cuts at most a twentieth more a second than its family's best at tier V (the scythe, which had none above tier IV, a tenth more than
Crow Moon); what makes one worth having is its effect and the proc of its own (rank II) that goes with it.

| Piece | Family | Effect | Proc |
|---|---|---|---|
| Wet Paint | longsword | Bleed | Red Ledger |
| Dot and Cross | twin | Paper double | Two Crows |
| The Blot | greatsword | Bleed | Called Debt (it calls in its own bleed) |
| The Reet Big Brush | greatsword, the silly one | Quake | Falling Temple |
| The Long Downstroke | polearm | Keen | Long Hello |
| Run-On Sentence | chain | Snare | River Run (it never ends either) |
| See Me After | staff | Mirror | Answering Steel |
| The Crossing Out | scythe | Bleed | Full Swathe |
| Painter's Tall Hat, The Good Smock, The Unfinished Scroll | helm, armour, shield | Mirror, Paper double, Paper double | set: like Duelist, +1 dodge, +7 defence |

- **Models:** `python3 tools/hall_blades.py --only sumi` (`ink()` is the shared blade: one brush stroke of wet lacquer that splits into
  hairs, dry streaks, a vermilion seal; `brush()`, `scroll()`). The blade's material is `steel_dark`: the game lifts plain dark
  `steel` to grey. The clothes are other figures' pieces in ink, paper and vermilion (`models/mod_wear.json`).
- **Icons** are cut out on paper (`tools/set_icons.py` `SUMI`, `PAINTED`): black on black ink is a blot.
- `one_off` in their rows keeps generated gear (`arms.gd`, `arms_wear.gd`) from measuring itself by them or borrowing their picture.
- The bag shows a named weapon's proc on a line of its own (`Items.procs_text`): any static row may now carry `procs`.
- To look: `--looktest=proof-line --rig --proof-cut=ready --proof-figs=sumi_set,sumi_twin,sumi_great,sumi_brush,sumi_pole,sumi_chain,sumi_staff,sumi_scythe`;
  the bag: `--autoplay=gather --gear-test --gear-show`. The check is `gear`.

## Adding a hall's pieces

1. `items.json`: the row with `theme` (the hall's id), `effect`, `"loot": true` and `drops`; its set in `sets`; `hero_look`.
2. `rig.json` `hero`, `loot.json` `weapons` and `art.json` `icons` rows; `tools/set_icons.py` draws an icon from the models.
3. `models/mod_wear.json`: the pieces worn (`items`), a model of its own (`weapons`, `shields`), its colours (`item_dyes`).
4. Foes: `HALLS` in `tools/tailor_import.py` (`kind@hall`), then `python3 tools/tailor_cast.py`.

See them: `--looktest=proof-line --proof-figs=heron_set,wick_twin,paper_great,cairn_set,wight --proof-hall=still_water` (a `build.py --looktest` pack).
Check: `node tools/check.js gear`. `--fx=bleed,double` gives a duel robot effects at rank III whatever it wears.

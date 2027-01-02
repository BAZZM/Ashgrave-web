# Foes that read you

Past the first hours an ordinary strong foe notices a habit and answers it, and says so before it does. `game/scripts/duel_reads.gd` runs it
(loaded only for a foe that has `reads`; it is the duel's `law`, as a boss's act is); every number is at its head.

| Habit | Noticed after | Said over the foe | What comes | Answer it by |
|---|---|---|---|---|
| `parry` | 2 answers running, 3 from the second time on | WILL FEINT | a feinted cut (a caster: a feinted bolt) | waiting for the real swing |
| `dodge` | the same | FOLLOWS A DODGE, and NO DODGE in the blow's name | a plain cut a dodge does not get away from | a parry or a block |
| `block` | the same | GOES HEAVY | a heavy overhead | a parry or a dodge |
| `cut` | 2 openings begun with the same cut | GUARDS LEFT (RIGHT, HIGH, LOW) until it is got round | cuts from that side do 40% and each shortens the opening by 0.3 s | any other cut: 1.5 times, and 12% of its posture |

- **Right answer** to the blow: WELL READ. The rest of its combo is dropped, the opening lasts 0.7 s longer, 12% of its posture goes, and it forgets.
- **Wrong**: the blow lands and one of its ordinary combos follows at once. One more of the same answer and it is ready again.
- The blow does the mean damage of the foe's own blows (1.2 times when heavy), winds up over 1.2 s before the foe's speed, and comes no sooner than 0.9 s after
  the word. TRAINING's speed, window and damage apply; the dice are the fight's own (`Duel.pick`).
- A thrust dodged is no habit (it cannot be parried). A blow that lands counts for nothing. The counter a perfect parry's arrow asks for, and a surge's cuts, neither
  make a habit of a side nor meet its guard. An arrow or a spell that breaks the blow ends it.

**Who**: the land's foes of level 16 and up, and the lessers and elites of the tower's floors 3 to 5, when fought alone. Not healers, groups, guardians, bosses, a duel with a
room's laws, Old Sumi's ring, the tutorial, or a player. A row's `reads` (`foes.json`) lists the habits that foe looks for; `seen` is what it says.

| Foe | Reads | | Foe | Reads |
|---|---|---|---|---|
| keeper, cragrat | block, cut | | gryker, seer | parry, dodge, cut |
| sohei, gytrash | dodge, cut | | boggart, barguest | block, dodge |
| bellman, crowlad | parry, dodge | | floor 3 lesser / elite | block, parry / block, cut |
| pyre, drumlad | block, parry | | floor 4 | dodge, cut / dodge, parry |
| rustler | parry, cut | | floor 5 | block, parry / parry, dodge, cut |

To switch one off, take its `reads` away.

## Measured

`node tools/duel_sim.js --godot=PATH reads`: keeper, sohei, pyre, gryker, and the elites of floors 4 and 5, hero of the foe's own level, a quarter of the blows missed.
`--bothabit=parry|dodge|block|cut` is a robot with one trick, `--noreads` the same build with the noticing off. Means over the six foes; "lost" is damage taken as a share of full health.

| Robot | Fights off / on | Time s | Blows taken | Lost | Won |
|---|---|---|---|---|---|
| mixed (parries, dodges thrusts) | 144 / 48 | 12.0 → 11.5 | 1.0 → 0.7 | 17% → 11% | all |
| always parries, by rhythm | 48 / 48 | 12.8 → 13.2 | 1.7 → 2.2 | 28% → 36% | all |
| always dodges | 48 / 48 | 16.9 → 18.9 | 1.9 → 3.0 | 33% → 50% | 48 → 46 |
| always blocks | 48 / 48 | 21.6 → 22.2 | 4.9 → 5.6 | 68% → 83% | 48 → 45 |
| always cuts left | 48 / 48 | 13.4 → 14.5 | 1.4 → 1.2 | 24% → 21% | all |

An earlier, nearly equal setting gave the mixed robot 16% over 96 fights: call it unchanged or a little easier. The cut habit costs only time.

The parrying robot hardly meets it: at its own level it breaks a land foe's posture at the second or third parry, before or just as the habit shows.
It shows on the foes with most health (floor 5). Single foes move by 10 points and more between two runs of the same build; read the means.

Check: `foe-reads`. `READS notice|right|wrong|turned|round` in a robot's console says what happened.

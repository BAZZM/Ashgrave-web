# Playtest 09: combat and progression

## 1. When a blow is seen to land

`tools/contact_probe.py` (`GODOT_BIN=... python3 tools/contact_probe.py [--only=greatsword]`) plays one real duel per weapon family with no
window and times number, reaction, freeze and sparks against the moment the drawn blade arrives. Milliseconds of real time, minus is early:

| Blow | Before | After |
|---|---|---|
| Foe's cut or thrust lands: number, reaction, freeze | -112 to -116 | 0 to +15 |
| Blow taken on the guard | -35, no stop at all | 0 to +15, 40-48 ms stop |
| Perfect parry: freeze and sparks | -370 to -376, blades apart | 0, blades brought together first |
| Hero's cut: freeze, reaction, sparks | -56 to -131 | +5 to +25 (longsword R, U and guarded R: one frame early, -8 to -18) |
| Execution | -448 to -456 | +5 to +11 |
| Last blow of a fight | -574 to -899 | +7 to +16 |
| Foe's blade from the hero at contact | 1.0-1.4 m (thrust 2.4 m) | 0.2-0.5 m (thrust 1.6-1.7 m) |

The cause was one thing: the blow was scored at the press or the tick and everything seen was drawn with it; the freeze then held the blade back
further. **Scoring, clock, parry window (436-596 ms by family) and perfect window (176 ms) are unchanged**: only the drawing waits
(`duel_fx.gd` `at_contact`). "Perfect parry 0" is by construction: both blades are snapped to where they meet, then the freeze starts.

Weight, by family: longer freeze, bigger shove and shake for the heavy ones (stop on a cut about 50 ms with twin blades, 97 to 110 with a greatsword; at a chain's end 89 to 184), a whoosh before
heavy swings, and a swing 0.03 s (greatsword) and 0.02 s (scythe) longer. A blow on the hero drives them back; a heavy one stops 130 ms, a light one 80.

## 2. Ten land foes with a way of their own

Six foes shared the Gate Keeper's combos and five Gravemaul's. Now, in `foes.json` (`wild.<id>.combos`, `enraged`):

| Foe | How it fights |
|---|---|
| hatless | one patient cut, or a feint that changes hands |
| crowlad | thrusts in twos and threes |
| gryker | feints first, nearly always |
| gytrash | quick light cuts side to side, and a lunge |
| boggart | slow heavies with a slap before or after |
| wight | the same arm again, never a feint |
| sohei | long thrust, then the sweep |
| drumlad | even beats, the last one loud |
| barguest | a heavy leap in, then teeth |
| rustler | same side twice, a hooked feint |

Damage per second of wind-up is within 3% of what each had. `duel_sim.js foes`, 10 seeds each: 100 of 100 won before and after; mean health lost 13.7% and
13.8% in two runs before, 15.3% after; mean fight 11.2 s, then 11.8 s. One foe moves up to 14 points between two runs of the *same* build, so single rows say little.

## 3. The first hour

`tools/play_probe.py route`, three seeds (10x XP):

- **The trail north has no fight.** About 55 s of walking; the nearest Field Thrall passes at 15 to 17 m and never comes. The band stands
  1 to 3 m from the path and waits to be asked.
- **So the first fight is whatever the player finds next**, and the scripted lesson runs on it. The robot, which goes for the nearest foe at the tower,
  got a Pyre Guard, level 22, at level 2 (it stands still in its first fight on purpose, and lost). The next on the way to the altar was two Stone Brutes, level 12, against level 3.
- One win there took the hero from combat 3 to 13 or 14. At 10x, levels are not what is short early on; a first lesson is.
- Garlic: 30 until the first win, when a flask costs 60. Nothing in the shop but arrows can be bought before a fight.

My view: put one Field Thrall *on* the path about a third of the way up (the one at 17, -59 moved to within 6 m would do). It is a level 2 foe with the lesson
written for it. Not done: the owner has not answered. Cheaper still: have the lesson refuse foes more than a few levels up.

`docs/act1_cost.md` is still right (the script's output is identical).

**The tower is flat from level 18 on.** `midgame.js duels --bots=miss --only=guardian`, two runs a cell (few: read the trend, not the cells): a hero who misses 40% of the
blows beat guardians of floors 2 to 5 in 14 to 32 s in 31 of 32 fights, with a median 59 to 93% of health left; the one loss was floor 4 at level 12. Level 35 is no quicker on the last guardian than level 20
(22 s and 21 s). Better gear changes little that can be felt there. Rank up the guardians, not the hero's numbers, if that is to change; nothing was changed here.

## 4. The last bonsai (prototype)

`docs/BOUTS.md`, "The last bonsai". Old Sumi's page east of Ballusbag, second strip. Check: `bonsai`. To make room for it in the east's pack (now 38 bytes under its
0.35 MB limit) `data/bouts.json` moved to the core pack (+3 KB of the 30 KB that were free there).

## 5. Left

For the art lane (poses, not timing):

- One-handed thrusts do not point the blade at the target: it stops 1.6 m short. The hero's upward thrust likewise.
- Chain, cuts U and D: the head is behind or above at contact. Polearm L and scythe U are off the target by 0.9 m and more.
- The clips in `rig_clips.gd` were timed for the old KayKit sword; six contact poses were moved here by sweeping the blade's path. Worth an eye in motion.

Elsewhere: in the classic look and between two players the picture keeps the old, immediate timing. The bonsai has not been played by a person, on a phone, or by two
people comparing a code. TRAINING's own speed and window settings still apply in a spar, so two players who changed them do not get quite the same one.

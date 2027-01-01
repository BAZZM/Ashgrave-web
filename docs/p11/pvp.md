# Playtest 11: two-player tick combat timing (P03)

Opt-in ticks only (`?combat=tick`). Logs: project files, `playtest-11/pvp/`. No threshold, check, pin or wire key changed.

## Cause

- **There was no growth.** `tools/check/players.js` sorts the lateness list before printing it. In fight order it goes up and down. No drift and no queue: both clocks are the page's own monotonic clock.
- **The fault.** The engine gives a frame at most 8/60 s of game time. At 2.3 frames a second the fight's clock ran at a third of real time (1.6 s in every 5.1 s, both clients), while the blow was due by real time. The blow was decided and stamped at whatever frame came next: 67 to 458 ms past due on frames of 380 to 500 ms, never more than one frame.
- **What is left over.** If the message itself arrives after the landing tick (a stall of seconds while outfits load, or before the first round trip), the blow really is late, because of the 3-tick floor. This fits Astra's run, where nearly every tell was at the floor (round trip up to 6.6 s).

## Change

`duel_pvp.gd`, `combat_tick.gd` (`lost_time`): the fight's clock is given the time the engine cut, so a late frame plays each tick it missed and the blow falls on its own. Real-time counters (silence, turn, clash) are read off the same clock.

**For the owner to know:** `res.tk` now means the fight tick the blow was decided on, not the frame it was sent in. That is what `TICK_COMBAT.md` promised, but part of the better number is this. The `PVPTICK res` line therefore also prints `wall`, the tick it was sent on; the last column below is from it.

## Numbers (ticks after landing)

| Run | Result | Median decided | Median sent |
|---|---|---|---|
| Before, whole machine, 2 runs | pass, pass | 1, 0 | (same) |
| Before, one core | fail | 3 | (same) |
| Before, one core, with tracing | pass | 1 (worst 4) | (same) |
| After, whole machine, 3 in a row | pass x3 | 0, 0, 0 | 1, 2, 0 |
| After, 50 to 300 ms random relay delay, 3 runs | pass x3 | 0, 0, 0 | 2, 1, 1 |
| After, one core, 3 runs | pass, **fail**, pass | 0, **3**, 1 | 3, 4, 7 |
| After, one core and relay delay | pass | 1 (worst 23) | 5 |

- Earlier drafts also failed: one ended a duel early as "has left" and one misdated parries, both from slow motion inside a late frame, both mended. The next draft passed 3 of 4 on one core.
- `duel-tick`, `pvp`, `pvp-tick`, `pvp-mixed`, `pvp-clash`, `pvp-2relay`: all pass (412 s).
- Floor: no tell was shown under 3 ticks, and a late one is due at least 300 ms of real time after it is seen. In slow motion that can be fewer fight ticks (1 and 2 seen).

## Still wrong

- Below about 3 frames a second, or with a stall of seconds, answers still reach the attacker late. Not evidence for competitive play; real phones and real relays were not tried.
- The check's printed list would be clearer unsorted (only its copy for the median needs sorting). Left for the owner.
- At under 2 frames a second a dodge can now run out inside one frame, since it no longer lasts three times too long.

## Foe blows landing off the body: left alone

Measured again (`contact_probe.py`, longsword): Regent 0.61, 0.59, 0.60 (left, right, over), thrust 0.36. Pyre Guard 0.02 to 0.31 this time (the probe did not finish its last rows), slam 1.47. The guardians of floors 1 and 2 0.00 to 1.11, slam 1.7 and 2.0.

- The Regent's three cuts are nearest at the moment of contact, all by the same 0.6. The step is set by `rig_visual.gd` `step_to_cut` and `rig_clips.gd`, which this lane may not touch; `duel_enemy.gd` only asks for it. It needs the strike's reach in the clip table measured for that weapon.
- `duel_enemy.gd` `_slam_at` puts a slam 30% of the way towards the foe on purpose, so that its 1.8 m circle shows. Landing on the hero would move the circle. Owner's choice.

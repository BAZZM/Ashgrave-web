# Tick combat

An experiment behind a flag, **off by default**. With the flag off the duel runs exactly as before (frame by
frame, times in seconds) and the pins in `tools/pins/` are unchanged.

- On the web: add `?combat=tick` to the page URL.
- As a game argument: `--combat=tick` (the tests use this).

With the flag on, the duel is played on a fixed clock. One constant sets its length:
`TICK` in `game/scripts/combat_tick.gd` (0.1 s now; 0.6 or 0.05 are a one-line change). Nothing else in the code
holds the number: every duration is turned into ticks through `Tick.ticks(seconds)` or `Tick.q(seconds)`.

## The core, for the open world (War mode) and anything else

Everything that is not the duel stage is in one file, `game/scripts/combat_tick.gd`: a `RefCounted` with static
functions and three small classes. It has no reference to `Duel`, a scene or a node, so the open world can use it
as it is: `const Tick := preload("res://scripts/combat_tick.gd")`. `duel.gd` and `duel_pvp.gd` call the same
functions; do not copy the rules out of them.

| Call | What it gives |
|---|---|
| `Tick.TICK`, `Tick.tick_ms()` | the length of a tick, in seconds and in ms. The one setting |
| `Tick.TICKS` | the numbers that exist only in ticks: `perfect` 1, `touch` +1, `pvp_windup` 0.9 s, `pvp_min_windup` 6, `pvp_min_seen` 3 |
| `Tick.tick_mode()` / `Tick.on` | the flag (read once from `--combat=tick` or `?combat=tick`) |
| `Tick.ticks(sec)` | seconds as whole ticks, at least 1: every timing table goes through this |
| `Tick.q(sec)` | seconds rounded to a whole tick when the flag is on, unchanged when off (for timers kept in seconds) |
| `Tick.Clock.new()` | the fixed clock: `feed(delta)` each frame, then `while clock.step(): ...` plays one tick per pass; `tick`, `time()`, `stepping`, `done()` when the loop is left early, `smooth(sec_left)` for a picture that must move between ticks |
| `Tick.Inputs.new()` | the input queue: `push(callable, clock.tick)` stamps an input with the tick it arrived in; `take()` at the start of the next tick gives them back in order; `size()`, `oldest()` |
| `Tick.left_ticks(sec_left)` | ticks to the blow; 1 during the landing tick |
| `Tick.window_ticks(window_sec, windup_sec, share, touch)` | the plain parry window in ticks (capped at a share of the windup; +1 on touch) |
| `Tick.in_window(left, window)`, `Tick.is_perfect(left)` | the answer is in the window; it is on the landing tick |
| `Tick.fresh(now, since, for_sec)` | done recently enough (perfect block, perfect dodge, input buffer) |
| `Tick.pvp_windup_ticks()` | a player's attack windup in ticks (9 now, never under 6) |
| `Tick.impact_tick(start_tick, windup_ticks)` | **the hit agreement**: the tick a blow lands on, on the attacker's clock |
| `Tick.net_tick(clock_ms, offset_ms)` | a clock reading as a tick; with the other player's offset, their tick |
| `Tick.shown_ticks(impact, now, windup_ticks)` | ticks of an incoming blow the defender shows (3 to the whole windup) |
| `Tick.Sync.new()` | the other player's clock: `stamp(msg, now_ms)` adds `tm`/`tr`/`th` to a message going out, `heard(msg, now_ms)` reads them (true: answer at once), `offset`, `rtt`, `tick_now(now_ms, theirs)`. One `Sync` per opponent |

The pattern, for a fight anywhere:

```gdscript
var clock := Tick.Clock.new()
var inputs := Tick.Inputs.new()

func _process(delta):
    clock.feed(delta)
    while clock.step():
        for c in inputs.take(): c.call()   # inputs first, in the order they came
        simulate(Tick.TICK)                # then one tick of the fight

func on_press():                           # between ticks: wait for the next one
    if not clock.stepping:
        inputs.push(on_press, clock.tick); return
    ...
```

Between players: the attacker sends `tk = sync.tick_now(now)` and `tw = Tick.pvp_windup_ticks()`; both sides call
`Tick.impact_tick(tk, tw)`; the defender compares it with `sync.tick_now(now, true)` (the attacker's clock), shows
`Tick.shown_ticks(...)` of it and decides the outcome. With many players, keep one `Tick.Sync` per peer.

The duel's own state (who is winding up, posture, the blade lock, the turn order of a two-player duel) stays in
`duel*.gd`; the open world brings its own.

## How it runs

- `duel.gd` `_process` feeds each frame's game time to a `Tick.Clock` and plays one tick of the fight
  (`_sim`: the player, posture, the foe, the other foes, the blade lock, the two-player turn clock) for every whole
  `TICK` in it. The camera, the figures' animation, the effects and the HUD stay per frame. The ink tell reads
  `Duel.e_left()`, which is smooth between ticks.
- The clock is game time, so slow motion and hit-stop slow the ticks together with the picture.
- The fight's timers (`e_timer`, `p_timer`, `dodge_elapsed`, `_feint_hold`, the two-player cooldown) round
  themselves to whole ticks when set (`Tick.q`), so every duration in the table below is a whole number of ticks.
- An input (key, swipe, tap, button) that arrives between ticks is put in a queue (`Duel._late`, a `Tick.Inputs`) stamped with its tick and played at the
  start of the next tick, in the order it came. So a press is at most one tick late and two presses inside one tick
  keep their order. The hold that turns a still press into a block is 2 ticks.
- Counting is from the tick the blow lands on. An input played in the same tick as the landing counts as 1 tick
  left: that is the perfect parry. The plain window is the last N ticks, landing tick included.
- The fight's choices (the foe's combo, the side foes' waits) come from the duel's own dice (`Duel.rng`), not the
  shared ones the effects use. `--tickseed=N` seeds them, so the same seed plays the same fight.
- The test robots print `TICK <n> <what>` for every attack, parry, dodge, cut, opening and the end.

## Tick table (TICK = 0.1 s)

Rounded to the nearest tick from today's seconds. Times divided by the foe's speed are rounded after dividing.

| Timing | Seconds today | Ticks |
|---|---|---|
| Attack windup (data: 0.5 to 1.45 s, divided by the foe's speed) | 0.5 to 1.45 | 5 to 15 (rounding 1.45 gives 14 or 15) |
| Parry window (`Duel.window()`), plain 0.3 s times 1.6 (start) to 0.85 (late guardian) | 0.26 to 0.48 | 3 to 5; never more than 60% of the windup (40% for a feint) |
| ...on a touch screen | +0.04 | +1 tick, plain window only |
| Perfect parry | 0.11 (scaled) | 1: the landing tick |
| Dodge, whole | 0.46 | 5 |
| Dodge, safe part (i-frames) | 0.38 | 4 |
| Perfect dodge (dodge began this long before the blow) | 0.18 | 2 |
| Whiff lock (a swipe at nothing) | 0.34 | 3 |
| Slash lock (longsword 0.24; per weapon) | 0.24 | 2 |
| Guarded swing | 0.28 | 3 |
| After a parry, before the next input | 0.1 | 1 |
| Hurt (cannot act) | 0.36 | 4 |
| Input buffer | 0.22 | 2 |
| Hold to block | 0.2 | 2 |
| Perfect block (block raised this recently; shield 0.12 to 0.32) | 0.2 | 2 (1 to 3) |
| Guard broken: stun (Warden set) | 1.1 (0.5) | 11 (5) |
| Player posture starts to recover | 1.0 | 10 |
| Foe staggered by a parry (per foe; +0.5 perfect, +0.35 perk, rounded after adding) | 1.25 | 13 |
| Foe winded after its combo / gap before the next | 1.1 / 1.1 | 11 / 11 |
| Foe recovers after a strike | 0.35 | 3 |
| Feint hold | 0.42 | 4 |
| Posture broken: execution window | 2.2 | 22 |
| Open after an execution that does not kill | 1.0 | 10 |
| Foe posture starts to drain | 2.5 | 25 |
| Ember Surge opening (`break_time`) | 2.4 | 24 |
| Ranged interrupt / Frost Bind opening | 0.9 / 1.8 | 9 / 18 |
| Burn damage every | 0.5 | 5 |
| Blade lock: time | 3.0 | 30 |
| Blade lock: each drag / foe's push per tick | +0.09 / 0.45 per s | +0.09 / 0.045 x speed |
| Blade lock won: foe open / slam dodged: foe open | 1.6 / 1.2 | 16 / 12 |
| Slam (windup 1.4 s): lands on the tick the `atk` line names | 1.4 | 14 |
| Deflect of a shot: the same window, swipe up; perfect on the landing tick | | |
| Riposte: offered for the whole stagger after a perfect parry | | |
| Side foe's tell before it strikes | 1.25 | 13 |
| Red panel freeze (the panel itself stays 0.3 s of real time) | 0.26 | 3 ticks' worth of real time |
| Two players: attack windup | 0.9 | 9, never less than 6 |
| Two players: cooldown after an attack / at the start of a turn | 1.25 / 0.7 | 13 / 7 |

The wait before the beaten foe is finished without a swipe (3 s) stays real time, as before.

## Player against player

The message format only gains keys; nothing is removed or renamed, and a game without ticks ignores them. A tick
player and a player without ticks (or on an older build) can duel: the attack then falls back to the old rule
(0.9 s of windup from the moment the message arrives).

- Every two-player message from a tick game carries `tm`, its clock in ms, and once it has heard the other side,
  `tr` (the last `tm` it heard) and `th` (how many ms it held it). From a round trip the receiver works out the
  other clock's offset (`offset = tm + rtt / 2 - now`), keeping the sample with the shortest round trip. Before
  the first round trip it uses `tm - now`. Each side pings when the intro ends and answers the first messages at
  once, so both have an offset before the first blow.
- The shared tick is `floor(clock ms / TICK ms)`.
- `atk` carries `tk`, the attacker's tick when it started, and `tw`, the windup in ticks (9 at 0.1 s; at least
  `TICKS.pvp_min_windup` = 6). The blow lands on tick `tk + tw` of the attacker's clock. Both games know that tick.
- The defender turns it into its own clock and shows what is left of the windup: `tw` minus the relay's delay, so
  about 0.3 s of lag is hidden. It never shows less than `TICKS.pvp_min_seen` = 3 ticks; with more lag than that
  the blow lands late rather than unreadably fast.
- The defender decides the outcome, as before, and its `res` carries `tk`, the tick it was decided on.
- The engine gives a frame at most 8/60 s of game time, so below 7.5 frames a second a fight would run slower than
  the shared clock. `duel_pvp.gd` gives its fight's clock the missing time (`Tick.lost_time`), two-player ticks only:
  a late frame plays every tick it missed and the blow falls on its own. That `res` tick is the fight's; the robots'
  `PVPTICK res` line also prints `wall`, the tick the answer was really sent on, up to about a frame later.
- Slow motion on one player's screen (a parry) slows only that player's ticks, so the landing can slip a tick
  there; the defender's decision stands either way.

## Tests

- `node tools/check.js duel-tick`: a bot wins a thrall duel and fights a guardian under the flag, each twice with
  the same seed; the two tick logs must be identical. `TICK_LOG=1` prints them.
- `COMBAT_TICK=1 node tools/check.js duel pvp` runs any of the ordinary scenarios with the flag on.
- `node tools/check.js pvp-tick`: two clients under the flag; the usual two-player checks, and every attack's
  landing tick is the one the defender used, at least 3 ticks of it shown, decided within 2 ticks of it.
- `node tools/check.js pvp-mixed`: a tick player against a player without ticks; the usual two-player checks.

## Not done yet

- A queued input starts its animation at the tick, not at the press (at most one tick later).
- A feint's hold is added after the `atk` line is printed, so that line's `lands=` is the earliest tick for a feint.
- With ticks on in a fight against several foes, the change to the next foe is still on a real-time timer.

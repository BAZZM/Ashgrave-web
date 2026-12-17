# War mode audit (dev e72ec60, Build 29, and draft PRs #62 #64 #65 #66)

Read-only audit. Nothing was built or run; every finding is from reading the code. "Confirmed" means the code path was
read end to end; it does not mean the bug was reproduced in a running game.

Line numbers for the drafts are from the head of `origin/claude/war-phase5-death` (c3a8df4), which contains all four
phases, unless a branch is named.

---

## Part 1. On dev (phase 1)

### What was checked and found sound

- **Tick accumulation** (`war.gd:98-107`): at most 20 ticks a frame, then the remainder is dropped. A backgrounded tab
  cannot cause a spiral. Rules run only in whole ticks, so they do not depend on frame rate.
- **Determinism** (`war_sim.gd`): integer places, sorted player and node ids, own seeded RNG whose state is saved,
  integer square root with correction. One caveat for a later server: `blocked` (`war_world.gd:58-61`) asks `Land`,
  which is float maths, so two different machines are not guaranteed to agree (speculative; same machine is fine).
- **Story save**: War sets `Run.no_save = true` and replaces `Run.data` (`overworld.gd:114-120`); `leave()` sets
  `Run.loaded = false` so the story is read again from storage (`war.gd:218-226`). `reload_current_scene()` removes the
  scene at once, and no `Run.save()` call sits between the two. No war script writes `Run.data` or calls `Run.save()`.
- **Load on demand**: `war.gd` is `load()`ed at `overworld.gd:200`; `war_bot.gd` at `war.gd:73`. No `preload` of a war
  script outside `war*.gd`.
- **Leaks on leaving**: no signals, timers or tweens. All nodes are children of the land and go with the scene. No
  reference cycle on dev (`war` holds the land node and the sim; the sim's `blocked` lambda captures nothing).
- **Phone tier**: bots use `FighterVisual.add_player`, and the figure caps (4 animated, 12 drawn on Safe) are enforced
  inside `rig_visual.gd:636-655`, not by the caller. Ordinary play has 0 bots. Props are built only within 95 m.
- **Rules**: bag cannot pass `BAG_MAX`; no count can go negative; phase 1 has no win condition to miss.

### Medium

**D1. The hero walks off by itself after loading a save made while walking**
- `game/scripts/war.gd:59-67` and `139-150`; `game/scripts/war_sim.gd:146` (dev)
- The save (every 50 ticks, and on LEAVE WAR) stores the player's `dx`, `dz`. `from_dict` restores them. `start()` sends
  no `stop`, and `_sent` starts at zero, so `_hero_input` sees "no stick, nothing sent" and sends nothing. The hero
  keeps walking in the saved direction until it hits water, the wall or the edge, or until the player moves the stick.
  Scenario: walk with W held, close the tab (or the 5 s autosave lands), open War again.
- Confidence: confirmed by reading.
- Fix (SAFE): in `start()`, after a successful load, `sim.apply({"c": "stop", "p": ME})`.

### Low

**D2. A damaged save raises script errors before it is rejected**
- `game/scripts/war_sim.gd:136-152` (dev)
- `from_dict` checks only `v` and that `players`, `nodes`, `bank` are dictionaries, then reads `d.tick`, `d.seed`,
  `d.rng`, `d.seq`, `d.digest` and every player and node field directly, after it has begun changing the sim. A save
  missing one key (truncated write, hand edit) gives a script error mid-load. `start()` then calls `setup()`, which
  resets everything, so the player gets a fresh war, but its comment ("the sim is then left as it was") is untrue.
- Confidence: likely (depends on the engine carrying on after a script error, as release builds do).
- Fix (SAFE): validate all keys first, or read with `d.get(key, default)`, before touching state.

**D3. A save of another version is thrown away and overwritten within 5 seconds**
- `game/scripts/war.gd:344` (read), `135-136` (autosave) (dev)
- `_read` returns `{}` unless `v == 1`. A new war starts and the autosave replaces the stored save. Once phase 2+ ships,
  a rollback, or a tab still running a cached Build 29, destroys the newer save (forts, clan, bank).
- Confidence: confirmed by reading.
- Fix (SAFE): when a stored save has a higher version, copy it to a backup key before the first `_save()`.

**D4. Holding the stick through a gather leaves the hero standing afterwards**
- `game/scripts/war.gd:148-150`; `game/scripts/war_sim.gd:228-230` (dev)
- `gather` zeroes `dx`, `dz` in the sim, but `_sent` still holds the stick's direction, so no new `move` is sent while
  the stick is unchanged. When the gather ends the hero stands still until the stick moves by a step.
- Confidence: confirmed by reading.
- Fix (SAFE): set `_sent = Vector2i.ZERO` when a `gather_end` event for `ME` arrives.

**D5. A bot with no route retries every tick**
- `game/scripts/war_bot.gd:35-39`, `75-104`; `game/scripts/war_world.gd:64-96` (dev)
- An idle bot whose `route()` is empty stays idle and recomputes next tick: up to 8 routes, each up to 4 gates x 3
  straight-line checks sampled every 50 cm. A bot with 4+ in the bag and no straight line to any gate never recovers.
  Only with `--war-bots` or `--autoplay=war`; ordinary play has no bots.
- Confidence: cost confirmed by reading; the stuck case is speculative (not shown for a real seed).
- Fix (SAFE): wait 20 to 50 ticks before trying again.

**D6. The Online autoload keeps its relay links open during War**
- `game/scripts/overworld.gd:186-188`; `game/scripts/online.gd:138-156` (dev)
- The title starts `Online` before War is picked. War skips `Online.start()` but nothing stops it, so the client stays
  connected and reads every story player's messages while in War.
- Confidence: confirmed by reading.
- Fix (NEEDS-DECISION): pause `Online` while `war != null`, or leave it for the multiplayer phase.

---

## Part 2. The draft PRs

### How they are based

| PR | Branch | Head | Contains | Own size (approx.) | Diff against dev |
|---|---|---|---|---|---|
| #62 | `claude/war-phase3-forts` | 620d32a | phase 3 | +2050 / -159 | 13 files |
| #64 | `claude/war-phase2-fight` | e7099e6 | #62 + phase 2 | about +1240 | +3294 / -165, 15 files |
| #65 | `claude/war-phase4-cannons` | 151dc2e | #64 + phase 4 | about +1440 | +4738 / -174, 17 files |
| #66 | `claude/war-phase5-death` | c3a8df4 | #65 + phase 5 | about +610 | +5349 / -180, 19 files |

- A straight stack: 62, then 64, then 65, then 66 (checked with `git merge-base --is-ancestor`). All four target `dev`,
  so each later PR shows everything below it.
- All four share merge base 7b271ec (12 Dec, PR 63) and are **50 commits behind dev**.
- Trial merge into dev (`git merge-tree`, #62 and #66): the only conflicts are `game_<hash>.wasm` and `index.html`,
  both generated; re-running `tools/build.py` resolves them. `CLAUDE.md`, `world_hud.gd`, `world_hud_map.gd` and
  `tools/check.js` merge cleanly. Each merge changes the pack hash, so each later PR conflicts again on the same two
  files.
- The tick-combat functions the drafts call (`Tick.ticks`, `impact_tick`, `pvp_windup_ticks`, `window_ticks`,
  `in_window`, `is_perfect`, `Tune.READ.max_of_windup`) all exist on dev with the same signatures.
- Dev has added six weapons to `items.json` since the branch point. `war_world.gd gear()` reads them without trouble;
  the bots' kit ids (`pyre_greatsword`, `stormcleaver`, `hunters_bow`, `iron_longsword`) still exist.

### What they change outside `war*.gd` (risk to the story game)

- `game/scripts/build_geo.gd` (new, 165 lines) and `game/scripts/overworld_build.gd` (-136): home building's grid,
  ground rules, boxes, batching and ghost moved into shared static functions. The diff reads as a mechanical move; the
  PR says the `build` scenario and the pins pass. Dev has not touched `overworld_build.gd` since the branch point.
  Risk: low, but it is the one story-code change, so run `build` and `pin` after the rebase.
- `game/scripts/world_hud.gd` (11 lines): a War input hook guarded by `world.get("war") != null`; `_can_build()` asks the
  fort in War; the build bar's size and the 1-9 keys now use the builder's `ORDER.size()`. Story behaviour unchanged.
- `game/scripts/world_hud_map.gd` (2 lines, #66): a War-only map marker.
- No change to `overworld.gd`, `run.gd` or `online.gd`. No war script writes `Run.data` or calls `Run.save()`.
- War sets `ow.build = fort` (`war.gd:189`); `war_fort.gd` supplies the members the land and HUD use in War.

### Save compatibility with phase 1's `ashgrave_war`

Compatible in all four. `_read` accepts wrapper versions 1 up to its own (`war.gd:617`; #62 uses `in [1, 2]`), and
`from_dict` accepts sim versions 1 up to its own, filling new player fields with defaults and re-placing phase 1's
nodes from the save's seed while keeping their charges (`war_sim.gd:246-307`). Node ids and the RNG sequence of
`war_world.make` are unchanged for phase 1's nodes. Going back to an older build loses the save (D3).

---

### All four PRs

**Medium. A1. Every visit to War leaks the War object, the sim and its views**
- `war.gd:188-191`; `war_fort.gd:20,48`; `war_fight.gd:27,51-52`; `war_siege.gd:31-32` (#62 adds fort, #64 fight,
  #65 siege)
- `war` holds `fort`, `fight`, `siege`, and each holds `var war: RefCounted` back. These are RefCounted cycles, which
  Godot never frees. On LEAVE WAR the scene is freed but the War object, the whole sim state and the three views stay
  in memory, once per visit. Phone memory is already at its limit (see A2).
- Confidence: confirmed by reading (the cycle); the size of the leak was not measured.
- Fix (SAFE): in `leave()`, set `fort.war`, `fight.war`, `siege.war` to null (or hold `war` as a `weakref`).

**Medium. A2. Budget readings are stale and were at the limit**
- PR #65 text: "Phone wasm memory peaked at 96 MB, exactly at its limit". PR #66 text: "115 / 116 MB". Dev's limit is
  116 (`tools/check.js:1327`). All readings predate 50 commits of dev, whose pack has grown by about 61 KB raw; War adds
  about 158 KB raw more.
- Confidence: confirmed (the PRs' own numbers); whether it now fails is unknown.
- Fix (SAFE): after the rebase run `node tools/check.js --quick war budget build pin`.

**Medium. A3. Nothing the hero does by hand is covered by a check**
- Each PR says so: fort build/store/place UI, the missing withdraw button (#62); phone gestures and the gesture zone
  (#64); cannon buttons, mortar, capture, keg (#65); death HUD, map marker, auto-equip (#66). The checks drive bots.
- Fix (NEEDS-DECISION): owner playtest before any of this is offered to players.

---

### PR #62, phase 3: clans and forts

**Medium. F1. Stone and iron cost the same number of units as timber**
- `war_rules.gd` `TIERS`, `PIECES`, `DAMAGE`
- Every tier costs 1 unit of its raw material per piece unit: a wall is 4 logs (200 hp), 4 Delf stone (700 hp) or 4 iron
  ore (3000 hp). Iron ore is an ordinary rock node. Hands do 0 to stone and iron. In #62 alone, with no cannons, a
  3-stone banner cannot be broken by anyone; a fort then falls only to unpaid upkeep. With #65, an iron banner
  (3 iron ore, 4500 hp) takes 30 mortar hits with stone shot.
- Confidence: confirmed (arithmetic from the tables).
- Fix (NEEDS-DECISION): scale tier costs, or make iron need bars.

**Low. F2. A non-clan player can be walled in with no way out**
- `war_sim.gd:643-686` (build), `597-611` (blocking)
- "Someone is standing there" only stops a piece on top of a player. Four stone walls round a player's cell trap them:
  hands do nothing to stone, gates open only for the clan, there is no respawn command, and the position is saved, so
  leaving and re-entering War does not help. Not reachable in ordinary play today (no other players, no fort bots
  without `--war-fort`).
- Confidence: confirmed by reading; needs a second player or the fort bot.
- Fix (NEEDS-DECISION): an "unstuck" command that respawns in town.

**Low. F3. Damaged pieces cannot be repaired**
- `war_sim.gd:1166-1181`: unpaid upkeep takes 10% for good. The only ways back are an upgrade or take down and rebuild.
- Confidence: confirmed. Fix (NEEDS-DECISION).

**Low. F4. Take-down refunds pine logs as oak**
- `war_sim.gd:964`: the refund is paid in the first material of the group. Confirmed. Fix (SAFE): record what was paid,
  or accept it.

Verdict: **ready to merge after a rebase onto dev and a pack rebuild**, with A1 fixed. Lowest risk of the four. It is
the PR that carries the `overworld_build.gd` refactor, so `build` and `pin` must pass again.

---

### PR #64, phase 2: fighting in the world

**High. G1. Melee cannot hit a player who simply walks away**
- `war_rules.gd` `FIGHT` (`reach` 260, `lunge` 140); `war_sim.gd:24` (`SPEED` 55), `441-448`, `1352-1381`;
  `combat_tick.gd:16,82` (player windup 0.9 s, 9 ticks)
- The attacker stands still for the windup. In 9 ticks the target walks 495 cm. A blow lands only within 260 cm after a
  lunge of at most 140 cm, so the target must be within 400 cm when the blow lands. 495 is more than 400 even from
  touching distance. Heavy (12 ticks) and slam (14 ticks) are worse. Nothing slows a target.
- Confidence: confirmed (arithmetic; `_move` has no slow). The PR lists "whether running away beats melee too easily"
  as an open question; the numbers say it always does.
- Fix (NEEDS-DECISION): a slow on hit or while locked, a longer lunge, or a moving windup.

**Medium. G2. Arrows are free, homing, and as strong as a sword**
- `war_sim.gd:1289-1301`, `1419-1461`; `war_rules.gd` `SHOT`
- `shoot` uses no ammunition (towers do). A shot is bound to its target and lands wherever they are; only a dodge's
  safe ticks or a deflect stop it. `hunters_bow` (power 3.2) does 12 a shot every 1.1 s from 14 m; the starting sword's
  light blow does 12 every 1.3 s from 4 m. With G1, a bow beats every melee kit.
- Confidence: confirmed (arithmetic). Fix (NEEDS-DECISION).

**Medium. G3. A save made while guarding loads with the hero frozen**
- `war_sim.gd:277-285` (restores `bt`), `446-448` (no movement behind a guard); `war_fight.gd:79-81,136-150`
- The guard's tick is saved. On load `_holding` is false, so no "guard down" is sent. On a keyboard, F down and up
  clears it. On a phone the hold gesture exists only while a foe is locked within 7 m, so the hero cannot move until
  one comes near. Same root as D1.
- Confidence: likely (read, not run).
- Fix (SAFE): on start send `stop` and `block {on: false}` for `ME`.

**Low. G4. Two blows landing on the same tick are settled in id order**
- `war_sim.gd:177-178`, `1467-1515`: `_fight` runs players in sorted order and a downed player's blow is cancelled, so
  the lower id wins a double kill. Confirmed. Fix (NEEDS-DECISION): collect the tick's damage, then apply it.

**Low. G5. The gesture zone takes every touch on the right half while a foe is locked**
- `war_fight.gd:136-141`, `170-174`: below y = 170, bar the action button. Camera drags there stop while locked.
  Likely; the PR asks for a playtest of exactly this. Fix (NEEDS-DECISION).

**Low. G6. War's tick is now the duel's**
- `war_sim.gd:10`: `TICK := Tick.TICK`. War's tick-counted numbers (`SPEED`, `GATHER_TICKS`, `DAY_TICKS`, `TOWER.every`
  and the rest) silently rescale if the duel's tick ever changes. Confirmed. Fix (SAFE): assert `TICK == 0.1` in a check.

Verdict: **mergeable as a test mode after #62** (the hero only meets fighters under `?war=fight` or `?war=death`), but
**not ready to call playable**: G1 and G2 need a decision, and the PR's own `duel-slam` failure under load should be
re-run after the rebase.

---

### PR #65, phase 4: cannons and raids

**Medium. C1. A fort cannot answer a light cannon**
- `war_rules.gd` `CANNONS.light.range` 1800 against `TOWER.range` 1200; towers never target cannons
  (`war_sim.gd:1147-1163`). The PR lists this as a gap. Confirmed. Fix (NEEDS-DECISION).

**Low. C2. A staggered or winding-up player can still fire, load, push and hack**
- `war_sim.gd:1894-1923` (`cannon_fire`), `1926-1939` (`hit_cannon`), `1022-1040` (`hit_piece`): none checks
  `can_act`. Confirmed. Fix (SAFE): refuse with "Too soon" when `not can_act(p)`.

**Low. C3. Cannons never expire and have no cap**
- `war_sim.gd:1805-1818`: every finished cannon stays in the state and is drawn at any distance
  (`war_siege.gd:257-284`). Confirmed. Fix (NEEDS-DECISION).

Verdict: **merge third, after #64**, once `budget` passes on the rebased pack (A2). The raid check starts from staged
forts, and mortar, capture and keg are covered only by a rules self-test.

---

### PR #66, phase 5: death zones, sacks, respawn, Wanted

**Medium. W1. The bounty mints garlic**
- `war_sim.gd:1518-1539`; `war_rules.gd` `WANTED` (`bounty` 30, `stake` 20)
- Three weak kills mark the killer with 30 new garlic plus a 20 stake from the killer. A partner who downs the killer
  collects 50; the pair gain 30 a cycle. The PR lists it as a gap. Confirmed. Fix (NEEDS-DECISION): pay only the stake.

**Low. W2. Wanted cannot happen between equal kits**
- `war_sim.gd:1479`, `1574-1575`: "far weaker" needs the victim's gear score at 70% or less of the killer's. Every
  player joins with the same kit (100), and the hero's only source of better gear is a grave sack in a full-loot zone.
  In ordinary play (no bots) the mark is unreachable; it is exercised only by `?war=death`. Confirmed.

**Low. W3. Spawn protection survives looting, gathering and pushing a cannon**
- `war_sim.gd:1568-1569`; `prot` is cleared only by an attack, `hit_piece`, `hit_cannon` and `cannon_fire`. A player
  who respawns at their banner can walk back and empty their own grave sack while nothing can hurt them. Confirmed.
  Fix (SAFE): clear `prot` in `_c_loot`.

**Low. W4. The town line gives instant full health**
- `war_sim.gd:183-185`: one step inside the town radius restores all health and makes the player untouchable, and
  fighting is allowed right up to that line. Confirmed. Fix (NEEDS-DECISION): heal over time, or a no-fight ring.

**Low. W5. Auto-equip takes the last better weapon, not the best**
- `war.gd:334-340`: each looted item is compared with the weapon held before any equip has run, so two better weapons
  send two equips and the alphabetically later one stays in hand. Confirmed. Fix (SAFE): pick the single best first.

Verdict: **merge last**. It is the smallest layer and its rules are consistent, but its own memory reading was
115 of 116 MB before 50 commits of dev (A2), and the hero's side is untested (A3).

---

## Recommended order

1. Fix D1 on dev (it also covers G3's root) and A1 on the stack.
2. Rebase the stack once onto dev, rebuilding the pack at each branch.
3. Merge #62, then #64, then #65, then #66. Each merge needs dev merged into the next branch and the pack rebuilt,
   because the pack hash changes. If the owner accepts the playtest gaps for the whole of War, merging #66 alone lands
   all four with one rebuild.
4. Before any merge: `node tools/check.js --quick war budget build pin`.

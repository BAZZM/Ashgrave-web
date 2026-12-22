# Combat, tick combat and PR 84 audit (dev e72ec60, Build 29)

Read-only audit. Nothing was built or run except `python3 tools/content_lint.py` (passes: 29 items, 30 recipes, 14 foes)
and python over `game/data/*.json`. "Confirmed" means the code path was read end to end; nothing here was reproduced in a
running game.

Fix labels: **SAFE** = small local bug fix, no balance change. **NEEDS-DECISION** = balance or design, for the gameplay lead.

---

## Critical

None found.

## High

### H1. Jamsheed never drops Ballad-Breaker, the cinder vial, or any PR 84 weapon: PR 84 edited a table the game does not roll
- `game/scripts/run.gd:552-553`, `game/scripts/jamsheed.gd:390-419`, `game/data/foes.json:140` (and the row after it),
  `game/data/loot.json:67-73`
- A real Jamsheed kill goes `Run.on_win` -> `jamsheed.gd reward()`, which reads `foes.json roaming.jamsheed.drops`. That
  list still has the five pre-PR-84 weapons, and its `ballad_breaker` and `cinder_vial` rows are marked `"new": true`,
  which `reward()` skips (line 398). PR 84 added the six new weapons to `loot.json tables.jamsheed`, but that table is
  rolled only by the test robots (`overworld_bot.gd:2287`, `pin_bot.gd`).
- Result for players: Ballad-Breaker (`"loot": true`, so not in the smith's stock) cannot be obtained by any means. It is
  the only unreachable item in the game. Jamsheed's 25% cinder vial never drops. The commit message's "Jamsheed's table"
  claim is not true in play.
- Also in `reward()` (line 409): a weapon the hero already owns is silently discarded (no temper, no gold, not listed),
  unlike `Loot.grant`.
- Confidence: confirmed.
- Fix, SAFE: in `reward()`, roll `Loot.roll_kill("jamsheed")` and `Loot.grant` each drop (the table already carries the
  500 gold, the first-kill page and every row), and drop the `drops` list from `foes.json`; or, smaller, remove
  `"new": true` from the two rows and add the six ids to the foes.json list. Needs the content pin re-taken.

## Medium

### M1. A PvP "dead" message can take any amount of gold from the other player
- `game/scripts/duel_pvp.gd:278-281`; sender identity `game/scripts/online.gd:310` (file line; `_incoming`)
- `Run.data.gold += int(m.get("gold", 0))` has no bounds and no check of `pvp.zone`. A negative number removes gold; the
  save then clamps it to 0 on the next load (`run.gd:289`). `from` is a field of the payload on a public broker, so the
  sender need not even be the opponent: anyone who can publish to `ashgrave/w1/c/<id>` with the opponent's id can do it
  while the victim is in a duel. A player who accepts an "honour only" challenge can lose all their gold.
- Same pattern, lower impact: `res.rip` is applied as damage unbounded (`duel_pvp.gd:275`), `atk.dmg` unbounded (227),
  card `hp` 0 or negative becomes `def.max_hp` (`overworld_duels.gd:223`), tick `tw` accepted down to 1 tick (230) although
  the doc promises at least 6.
- Confidence: confirmed by reading; needs a modified client or a raw MQTT publish.
- Fix, SAFE: `var won := clampi(int(m.get("gold", 0)), 0, 200) if d.pvp.zone else 0`; clamp `rip` and `dmg` to a sane
  ceiling (for example 3x the largest legal value), `max_hp` to at least 1, `tw` to
  `[TICKS.pvp_min_windup, 2 * pvp_windup_ticks()]`.

### M2. Jamsheed can be summoned at will; his cooldown is lost on reload
- `game/scripts/overworld.gd:546-554`, `game/scripts/jamsheed.gd:30, 52-63, 358`
- The 5% roll runs on every biome change with no hysteresis and no cost for a failed roll, and forest, meadow and ashlands
  are all in his list. Stepping back and forth over a forest/meadow border re-rolls each crossing (about 20 crossings on
  average). The 600 s cooldown is a static in-memory value (`_back_at`), so a page reload clears it. `?jamsheed=now`
  skips the cooldown, the level gate and the roll on every land load; `?jamsheed=always` skips level and chance.
- Each win pays 500 gold (a tier 1 guardian pays 96, a level 2 thrall 9) plus a 10% weapon.
- Confidence: confirmed by reading.
- Fix: persisting the cooldown is SAFE (`Run.set_respawn("jamsheed", cooldown * 1000)` / `Run.respawn_due` already exist
  and are saved); rolling at most once per N seconds or per region visit, and whether the URL switches should bypass the
  cooldown for players, are NEEDS-DECISION.

### M3. Pausing (or hiding the tab) escapes a PvP duel, stake included
- `game/scripts/duel.gd:1142-1146`, `game/scripts/hud.gd:164, 209`, `game/scripts/duel_pvp.gd:83-87`
- `set_paused` pauses the whole tree in a player duel too. The paused side stops ticking and pinging; after 14 s the other
  side is told "X has left" and wins with no gold. The paused side then resumes, hears nothing for 14 s and is also shown a
  win. In a forced zone duel the losing player keeps the stake (the stake moves only on a "dead" message). A hidden tab
  does the same.
- Confidence: confirmed by reading.
- Fix, SAFE: ignore `set_paused(true)` when `pvp` is not empty (or show the menu without pausing the tree). Whether
  leaving a zone duel should forfeit the stake is NEEDS-DECISION.

### M4. Jamsheed's parry window depends on which tower floor the save is on
- `game/scripts/duel.gd:599-604`
- `_tune_reading` treats any foe that is not `kind == "wild"` as a tower foe and takes progress from `Run.data.floor`
  and `Run.data.loop`. Jamsheed is `kind = "guardian"` on the land, so a hero whose save sits on floor 1, loop 0 gets
  the widest window (1.6 x 0.85) and one on floor 5 or any later loop the narrowest (1.0 x 0.85), for the same boss.
- Confidence: confirmed by reading.
- Fix, SAFE: when `_enc.kind == "jamsheed"`, take progress from his `level` through `READ.wild_levels`, as wild foes do.

### M5. Loot on the ground is easy to lose, and a first kill is spent when it is rolled
- `game/scripts/overworld.gd:546-548`, `game/scripts/overworld_loot.gd:208` (`clear`), `game/scripts/run.gd:606-614`,
  `game/scripts/loot.gd:67-72`
- A land kill's drops are rolled and the first kill recorded and saved at once, but the items exist only as nodes until
  walked over. They vanish on any biome change (including the one frame after a duel that ended across a border, or the
  teleport home after losing a pack fight in which a foe had already died), on a page reload, and after 5 minutes. With
  PR 84 a 1% weapon can be on the ground.
- No land foe is a `boss` today, so no guaranteed first-kill item is lost yet; the first land boss with a table will lose
  its signature this way.
- Confidence: confirmed by reading.
- Fix: granting what is still on the ground in `clear()` instead of dropping it is SAFE; saving ground loot is larger.

### M6. Leech weapons out-heal everything else by about five times (PR 84)
- `game/scripts/duel.gd:904-905`, `game/scripts/combat_tune.gd:26`
- `leech` heals a flat 3 per cut with no cap. Choir Needles (lock 0.14) lands 9 cuts in a 1.25 s parry opening: 27 health
  per opening, of 100 at the start. Oathkeeper: 6 cuts, 18. The Oath Ring heals 4 per parry; a thrall hits for 10.5, the
  first guardian for about 19. A leech user who parries never needs a flask.
- Confidence: confirmed (arithmetic from the data).
- NEEDS-DECISION: heal per opening or as a share of damage dealt, or cap per fight.

### M7. In PvP the greatsword is strictly best, and PR 84 widened the gap
- `game/scripts/duel_pvp.gd:138`, `game/scripts/duel.gd:831`, `game/scripts/run.gd:390-393`
- PvP gives every weapon the same windup and cooldown, but attack damage is `slash_damage x 2.0` (2.6 overhead) and
  `slash_damage` includes the weapon's own multiplier, upgrades, mastery and blade level. Ashen Headsman (2.1) hits 2.6
  times as hard as Rook Talons (0.8) at the same pace, and greatswords also carry +0.04 to +0.05 s of parry window where
  twins carry -0.05. Nothing is normalised between levels either: at blade 30 an upgraded Headsman overhead does about
  100, a starting hero's whole health.
- Confidence: confirmed by reading.
- NEEDS-DECISION.

## Low

### L1. Ember Surge or Frost Bind during a blade lock leaves the camera in the lock framing
- `game/scripts/duel_enemy.gd:223-234`, `game/scripts/duel.gd:543-554, 1019, 1090`
- `_open()` with a reason other than "lock" resets `lock` to -1 but only `_lock_end` releases the camera, so the pushed-in
  46 degree view stays until the next execution or the finisher. Related: a burn tick that kills during a lock goes to
  FINISHER with `lock >= 0`, which keeps the touch "press and hold" gesture off (`hud.gd` `_tick_gestures`), so the
  hold-to-spare choice on the Regent cannot be made by gesture.
- Confidence: confirmed by reading (not seen on screen).
- Fix, SAFE: in `_open`, `if d.lock >= 0.0 and reason != "lock": d.fx._cam_release()`; set `lock = -1.0` in
  `_damage_enemy`'s kill branch.

### L2. The hero keeps the last solo duel's moveset in a PvP duel
- `game/scripts/duel.gd:333-334`
- `player.moveset = family` runs only when `pvp` is empty, and the land's hero node is reused, so after a solo fight with
  a greatsword a PvP duel plays greatsword swings although PvP is meant to use one rule. Cosmetic.
- Fix, SAFE: `player.moveset = family if pvp.is_empty() else "longsword"`.

### L3. Both players can lose the same PvP duel
- `game/scripts/duel_pvp.gd:121-146, 192-199`, `game/scripts/duel.gd:683-696`
- An execution is allowed out of turn. If A's execution and B's ordinary attack cross on the relay and both are lethal,
  each side dies locally, sends "dead", and ignores the other's "dead" because its own result is already set. Both get a
  loss and, in a zone, both pay the stake to nobody.
- Confidence: likely (path read; needs both on their last hit).
- Fix, SAFE: on "dead" while my result is a pending loss from the same exchange, do not charge the stake twice; simplest
  is to refund `reward.lost_gold` when a "dead" arrives after my own.

### L4. Uncapped chain growth, doubled for Rook Talons (PR 84)
- `game/scripts/duel.gd:868`, `game/scripts/duel_enemy.gd:153`
- `hit_combo` resets only when an opening times out or the hero is hit. Surge, Frost Bind and a won lock each restart the
  opening without resetting it. Rook Talons add 14% per cut: 9 cuts in a plain opening end at x2.12, about 36 cuts over a
  parry + surge + frost chain at about x6. Before PR 84 it was 4% for all.
- NEEDS-DECISION: cap `hit_combo`'s share.

### L5. The "grave" element does nothing (PR 84: Gravecutter, Barrow Cleaver)
- `game/scripts/duel.gd:711-718, 889-893`, `game/data/foes.json` (every `weak`/`resist` is ember, frost or storm)
- No foe is weak or resistant to grave and it has no on-hit effect (ember burns, frost chills, storm strikes on a perfect
  parry). The gear card prints "Grave" as if it were one.
- NEEDS-DECISION.

### L6. A loot-only weapon sold by mistake cannot be bought back; its upgrades stay in the save
- `game/scripts/world_hud_gear.gd:100-109`
- Sell mode sells on one tap with no confirmation. Before PR 84 everything sellable was back in the stock. Now
  Oathkeeper or Ashen Headsman is gone until it drops again. `Run.data.upgrades[id]` is not cleared on sale.
- NEEDS-DECISION (confirm step, or refuse `loot` items).

### L7. Second copy of new gear in one kill is dropped
- `game/scripts/loot.gd:181-182`
- `_add` merges two rolls of the same item into `n: 2`; `grant` adds an unowned item once and ignores `n`, so the second
  copy is neither tempered nor sold. Owned weapons are tempered once whatever `n` is. Rare (two rolls of one 1% entry).
- Fix, SAFE: loop `n` times in `grant` for gear.

### L8. Tick mode only (flag off by default): small mismatches with docs/TICK_COMBAT.md
- Input buffer is 3 ticks, the doc says 2 (`duel.gd:523`, `BUFFER_MS / 1000.0 + Tick.TICK`).
- The perfect parry is always exactly one tick (0.1 s) and ignores the READ scaling (seconds mode: 0.094 to 0.176 s by
  foe), so the two modes are not the same difficulty.
- `war_sim.gd:8` holds its own `TICK := 0.1` ("the only place it is set") while `combat_tick.gd:9` says the same of its
  own; they are not linked.
- Confidence: confirmed by reading. No action needed before release.

### L9. Pool rarity and weapon rarity disagree for three PR 84 weapons
- `game/data/loot.json` pools vs `weapons` and `art.json`
- Gravecutter, Rook Talons and Barrow Cleaver are "uncommon" on the weapon and its icon frame but "rare" in every pool
  and in Jamsheed's list, so they glow red on the ground and drop at the rare rate (1%). The doc allows a pool to differ;
  flagged because all three differ the same way. NEEDS-DECISION.

---

## Checked and found sound

- Tick core arithmetic: window and perfect counts, `left_ticks`, the float handling of `Tick.q` timers, feint hold,
  dodge i-frames, block freshness all agree with the doc's table. No division by zero or NaN path in solo duels
  (`e_speed`, `max_hp`, `shield_max` are always positive; the shield slot always holds a shield after `_migrate`).
- Frame rate: seconds mode quantises the parry to the frame, nothing more. A long frame cannot burst ticks in practice
  (the engine caps a frame's delta at 8 physics steps), so a refocused tab resumes a solo duel where it stopped.
- PvP outcome: the defender decides each hit and owns its health, so the two clients cannot disagree on a single blow;
  the only disagreements found are M3 and L3. A lost "dead" message costs the winner the stake only.
- Reload cannot re-roll a kill's loot: `on_win` and Jamsheed's `reward()` roll and save in `_finish`, before the result
  screen.
- No Jamsheed soft-lock found: another duel starting while he is in the air is handled (`duel_done` -> `_vanish`), the
  slam can always be dodged or eaten, the finisher times out by itself.
- PR 84 data: every weapon has a family that exists in `families` and in `Tune.WEAPON`; every trait is in
  `Tune.TRAITS`; every pool, signature and `one_of` id exists; no existing weapon's numbers changed, so old saves are
  unaffected; an older build seeing a new weapon on a remote player falls back to the starting sword
  (`overworld_remote.gd:58-60`). No item is both craftable and `loot`. The six new weapons are drop-only and each has a
  live source.

---

## Rule-set map

| # | Rule set | Where | Used when | State |
|---|---|---|---|---|
| 1 | Solo duel, seconds | `duel.gd`, `duel_enemy.gd`, `duel_posture.gd`; numbers `Tune.B1` (feel, posture, execution), `Tune.READ` (scaled window, riposte, deflect, blade lock, slam), `Tune.WEAPON`/`TRAITS` (PR 84) | every fight against a foe | live, default |
| 2 | PvP duel | `duel_pvp.gd` plus the `pvp` branches of the same files | player against player | live. Turn-based, three swings, fixed 0.9 s windup, plain window (no READ scaling, no touch bonus), damage `slash x 2.0/2.6`, posture as a percentage, 30% execution. No families, traits, elements, leech, perks or sets |
| 2b | "Classic" PvP (`cv < 2`) | `duel_posture.gd` `classic()` | opponent on a pre-Build-1 client | effectively dead: every current build sends `cv` 2 |
| 3 | Tick core | `combat_tick.gd`, called from the same duel files | `?combat=tick` / `--combat=tick` | flag-gated, off. Re-times 1 and 2; adds the PvP hit agreement |
| - | War sim | `war_sim.gd` | War mode | no combat at all yet; its own tick constant; does not use `combat_tick.gd` |
| - | COMBAT_RULES.md (Phase 2), COMBAT_SPEC builds 2-3 | docs only | - | not built: `action_def.gd`, `CombatTune.WORLD/B2/P2/B3` do not exist |

Duplicated or contradictory:
- Four things called "riposte", four formulas: the swipe counter (`READ.riposte_mult` 2.0 x family x trait, `duel.gd:874`),
  perk g3 (`slash x 1.5` on a perfect parry, 861), the Duelist set (`slash x 2.0` on a perfect dodge,
  `duel_enemy.gd:280`), PvP's parry (`slash x 2.0`, `duel.gd:831`). PR 84's `riposte` numbers touch only the first.
- Three leeches: the `leech` stat (per parry: old boon, Oath Ring), the `leech` trait (per cut), perk b3 (5 per ender).
- Five damage paths set `e_hp` directly with a floor of 1 and skip `_damage_enemy` (deflect, storm, g3, Duelist, lines
  843, 850, 862, `duel_enemy.gd:282`): they never enrage the foe and are not counted for blade XP.
- Element multiplier written twice (`_element_mult()` and inline for Ember Bolt, `duel.gd:1079`).
- Weapon identity now has two designs: PR 84's (`Tune.WEAPON`: swing, chain growth, riposte, chip) and COMBAT_SPEC 2.5's
  (per-family chain tables, reach, signature moves; drops twin CLEAVE and greatsword FLURRY). PR 84 did not update the
  spec; the two share only CLEAVE x3.0 for greatswords.
- Parry window: seconds mode scales window and perfect by foe; tick mode scales only the window; PvP scales neither.

---

## Armour drops (from `loot.json`, live foes only)

One pool roll gives a rare 3% of the time (6% for an elite), then picks evenly among that pool's rare entries. Armour is
rare in two pools only: **forge** (Warden's Plate, the only rare: 3%) and **sworn** (Watcher's Helm, Tower Shield, Oath
Ring and, since PR 84, Oathkeeper: 0.75% each; it was 1% each before PR 84 added the fourth entry).

Chance per kill of any helm, body armour or shield:

| Foe | Chance | What |
|---|---|---|
| Land: thrall, bandit, poacher, wight, hexer, keeper, seer, pyre | **0%** | nothing |
| Land: brute | 3.0% | Warden's Plate |
| Tower lesser 1, 2, 5 | **0%** | nothing |
| Tower lesser 3 | 3.0% | Warden's Plate |
| Tower lesser 4 | 1.5% | helm or tower shield (plus 0.75% Oath Ring) |
| Elite 1, 3, 4, 5 | 5.9% | helm or tower shield (plus 3.0% Oath Ring) |
| Elite 2 | 16.8% | mostly Warden's Plate (11.6%) |
| Guardian 1, 4, 5, usurper | 3.0% | helm or tower shield (4 and 5 also a 25% ring) |
| Guardian 2 | 45.4% | Duelist's Hood 25%, Buckler 25% |
| Guardian 3 | 8.7% | mostly Warden's Plate |

So the report is right: 8 of the 9 land foes and 3 of the 5 lesser tower foes can never drop armour, and the same foes
drop a weapon 1 to 2% of the time (thrall, wight, lesser 1-2: 2.0%; pyre, lesser 5: 1.5%; bandit, poacher, keeper, seer:
1.0%). Duelist's Leathers never drops anywhere. Six armour pieces are also craftable and all eight are in the shop.
NEEDS-DECISION.

## Weapon table (base numbers; damage is a multiple of the 7-point cut)

| Weapon | Family | Dmg | Lock | Dmg/lock | 1.25 s opening | Riposte | Price | Source |
|---|---|---|---|---|---|---|---|---|
| Iron Longsword | long | 1.00 | 0.24 | 4.17 | 6.60 | 2.50 | 0 | start |
| Warden's Brand | long | 1.20 | 0.24 | 5.00 | 7.92 | 3.00 | 320 | shop, craft, guardian 1 |
| Gravecutter (riposte) | long | 1.15 | 0.24 | 4.79 | 7.59 | 4.02 | 500 | thrall, wight 1% |
| Oathkeeper (leech) | long | 1.40 | 0.22 | 6.36 | 9.24 | 3.50 | 1500 | elites 3%, usurper |
| Twin Fangs | twin | 0.72 | 0.16 | 4.50 | 7.17 | 1.44 | 450 | shop, craft, guardian 2 |
| Rook Talons (chain) | twin | 0.80 | 0.15 | 5.33 | **11.23** | 1.60 | 600 | bandit, poacher 1% |
| Frostbite Pair | twin | 0.82 | 0.16 | 5.12 | 8.17 | 1.64 | 900 | shop, craft |
| Choir Needles (leech) | twin | 0.95 | 0.14 | 6.79 | 10.94 | 1.90 | 1600 | keeper, seer 1% |
| Pyre Greatsword | great | 1.60 | 0.34 | 4.71 | 6.69 | 3.20 | 600 | shop, craft, guardian 3 |
| Barrow Cleaver (sunder) | great | 1.55 | 0.35 | 4.43 | 6.48 | 3.10 | 800 | thrall, wight 1% |
| Stormcleaver | great | 1.80 | 0.34 | 5.29 | 7.52 | 3.60 | 1200 | shop, craft, guardian 5 |
| Ballad-Breaker | great | 2.00 | 0.36 | 5.56 | 8.36 | 4.00 | 2400 | **none (H1)** |
| Ashen Headsman (riposte) | great | 2.10 | 0.37 | 5.68 | 8.78 | 5.88 | 2800 | pyre 1.5% |

Nothing is more than 2x out of line on damage for its price. What stands out:
- Rook Talons do the most damage per opening of any weapon (1.57x Twin Fangs) at a 600 price, from level 8 bandits (L4).
- The leech trait (M6) is the one true outlier.
- A level 2 thrall, the first foe a new player meets, drops a 155% greatsword (Barrow Cleaver) or Gravecutter on 2% of
  kills, and the first tower elite drops the best longsword (Oathkeeper) on 3%.
- A weapon found again is tempered for free (+15% damage, up to +2), which skips the smith's 150 to 3,360 gold; guardian
  signatures repeat at 25% per kill.
- Greatswords now chip 30% of a cut through a guard at any time (about 1.7 to 2.3 damage multiples a second while the foe
  idles) and build posture without a parry; modest next to an opening, but it is damage with no read required.

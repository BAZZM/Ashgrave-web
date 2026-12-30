# Group fights: everyone attacks, each with a role

Owner, 22 Dec 2026: "fights should have varied attack styles / roles (Healer - ranged support - control magic)
etc. and should all come and attack you at once rather than being swapped out to make it more challenging; they
will be timed in reference to each other, but [with] suggestions from the swipe guides."

This file is the direction and the contract between the lanes that build it. Working names throughout; names are
the owner's to change (theme: Medieval Ninja Magic, `docs/DECISIONS.md` 22 Dec).

## What was there (Build 30)

A fight with more than one foe was a queue. One foe (the "mark", `Duel.enemy`) fought with its whole move set.
The rest (`Duel.others`) stood at the sides and, on a private timer, made one kind of jab that could only be
dodged or blocked, and they *held off whenever the mark was winding up* (`duel_enemy.gd _tick_others`). When the
mark fell the next stepped in (`Duel._face_next`). An archer at the side and a brute at the side did the same thing.

## What it becomes: the chord

A group fights as one ensemble under a **conductor** (`game/scripts/duel_group.gd`, loaded with `load()` only
when a fight has more than one foe; a one-on-one duel runs exactly the code it ran before and the pins must not move).

- **Every foe is live at once.** The mark still has the full move set, posture bar and execution. Every other foe
  (a "flank") now makes real blows from its role, and keeps making them while the mark winds up.
- **One beat line.** Every blow from anyone is a *beat*: `{from, kind, need, lands (tick), window, perfect,
  damage, heavy, id}`. The conductor owns the list. The mark's combo is the spine: when the mark picks a combo the
  conductor knows when each of its blows lands, and slots the flanks' beats into the gaps before, between and after.
- **Fairness rules, all in `Tune.GROUP`** (`combat_tune.gd`), each a number that eases with the fight's progress
  (`Duel.foe_level()`, like `Tune.READ`):
  - `gap_min`: no two beats land closer than this (0.60 s early, 0.38 s late). A flank beat that would break it is
    pushed later, never dropped silently.
  - `pending_max`: at most this many beats winding up at once (2 early, 3 late).
  - `phrase_max` and `breath`: after this many beats in a row the whole group rests for `breath` seconds. That is
    the player's cutting time. The mark's own winded/open states stay as they are.
  - `open_cover`: how many flank beats may land while the mark is staggered or winded (0 early, 1 mid, 2 late).
    Never during a posture-break execution, a blade lock, the finisher, the intro or the red panel freeze.
  - `flank_dmg`: flank beats use the foe's `side_damage` times this.
- **Answering a beat.** One swipe answers the *soonest* beat whose window is open.
  - Mark's blows: as now (L / R / U by direction, thrust = dodge, shot = U).
  - Flank blade: **swipe toward the attacker** (left flank = L, right flank = R). A heavy flank blow is ember
    coloured: parry or dodge, a block is crushed, as for the mark.
  - Flank arrow or bolt: **swipe up**, as a deflect already is. Deflected shots go back at *the shooter*, wherever
    it stands (perfect = `Rules.deflect_mult`), so the back line can be worn down without switching to it.
  - A hex (control magic): **swipe down** to cut the seal. It cannot be blocked; a dodge avoids it.
  - Dodge i-frames avoid any beat that lands inside them; a held block soaks any non-heavy blade or shot.
  - A parried flank beat gives surge and mana as a parry does, staggers that flank (its next beat is delayed
    `flank_stagger`) and adds posture to *the mark* at `flank_posture` of a parry: defending well still opens the
    execution on the foe you are cutting.
- **Target.** The player's cuts go to the mark. Tapping a flank (or its HUD disc, as now) makes it the mark; the
  old mark keeps its health and posture and becomes a flank. When the mark dies the nearest flank becomes the mark
  with no pause in the others' beats (only the finisher freezes them).

## Roles

A foe's role is data: `role` on a row of `foes.json` (`wild`, `quest`, tower archetypes), or on a `foes` row
handed to the duel (`{"node":…, "def":…, "enc":…, "role": "healer"}`). No role = `striker`; a `ranged: archer`
row = `archer`; a `ranged: caster` row = `hexer`. Role behaviour lives in `game/scripts/duel_roles.gd`.

| Role | Stands | What it does | How you beat it |
| --- | --- | --- | --- |
| **Striker** (blade) | front, beside you | Blade beats from its own combos, toward-attacker parries. | Parry, cut. |
| **Archer** (ranged support) | back line | Shots placed in the gaps of the strikers' combos; *covering fire* while the mark is open, to punish greedy cutting. | Swipe up; a perfect deflect hurts it. Sidearm. |
| **Healer** | back line, far side | *Mend*: a chant of `mend_time` s on the most hurt ally, a thread of light between them, then heals `mend_heal` of that ally's max health and clears most of its posture; while it chants the ally takes only `mend_guard` of the posture damage. Never heals itself. Weak staff jab if it is the mark. | Any damage to the healer breaks the chant (returned shot, sidearm, spell, burn, making it the mark and cutting). A perfect parry of the *ally being mended* also cuts the thread. Kill it first. |
| **Hexer** (control magic) | back line | *Seals*, one at a time, each a hex beat (swipe down): **Bind** (one parry direction is sealed for `bind_time` s: blows from that side must be dodged; the guide shows the sealed direction crossed out), **Mire** (dodges do not refill and the dodge is `mire_slow` slower for `mire_time` s), **Veil** (the guide arrows and beat strip hide for `veil_time` s; the fighters' own body tells stay). | Cut the seal (swipe down), dodge it, or silence the hexer by hitting it. |
| **Captain** (stretch, not in the first build) | front | War cry: the group's `gap_min` tightens while he stands; the rest falter for a breath when he falls. | Kill or break him. |

### Set plays ("timed in reference to each other")

`game/data/groups.json` holds **plays**: short scores the conductor picks by who is standing, each a list of
steps relative to the spine, e.g.

```json
"pin_and_loose": {"needs": ["striker", "archer"], "level": 4,
  "steps": [{"who": "striker", "do": "combo"}, {"who": "archer", "do": "shot", "after": "last", "gap": 0.5}]},
"bind_then_cut": {"needs": ["hexer", "striker"], "level": 9,
  "steps": [{"who": "hexer", "do": "bind", "side": "mark"}, {"who": "striker", "do": "blow", "dir": "sealed", "after": "prev", "gap": 0.9}]},
"mend_under_guard": {"needs": ["healer", "striker"], "level": 6,
  "steps": [{"who": "healer", "do": "mend"}, {"who": "striker", "do": "combo", "long": true}]}
```

With no play that fits, flanks fall back to plain role beats in the gaps. The file also holds **parties** (who
turns up together, by region, tower tier and quest), so a fight's make-up is designed, not luck.

## The guides ("suggestions from the swipe guides")

`game/scripts/duel_group_read.gd` (static drawing, loaded with the conductor), in the ink style of `duel_read.gd`:

- **An arrow on every attacker.** The same brush tell the mark has, smaller for flanks, over each foe whose beat
  is winding up: the direction to swipe, bone / ember / blood as now, violet for a hex, pulsing when its window opens.
- **Order marks.** A brushed 1, 2, 3 by each arrow: the order the beats land.
- **The beat strip.** One ink rail across the top of the play area. Each pending beat is a mark sliding toward the
  strike line at the right: the swipe letter as a small arrow, tinted by kind, with the attacker's role glyph
  (blade, bow, bead string, seal). The window is the bone part of the rail before the line. It is a suggestion:
  the pause menu's guide switch (`Run.data.assist`) hides the strip and numbers, body tells always stay.
- **The swipe ghost** (`Duel.grade`) grades a swipe at any beat, flank beats too.
- **Statuses.** Bind, Mire and Veil show as an ink seal by the player's bars with time left; the mend thread and
  a chant ring on the healer; a role glyph on each flank's HUD disc.
- **Teaching.** One `teach()` line the first time each role is met (`pack` stays for the first group).

## Staging and camera

Front line (strikers): either side of the mark as now. Back line (archer, healer, hexer): further back and wider,
never hidden behind another figure. `duel_stage.gd` seats by role. The duel camera must keep **every standing
attacker whole on screen** under the name panel: extend `duel_fit.gd` (PR 136) to fit the group's box, re-solved
when someone falls or the mark changes. Phones: at most 3 foes and the existing figure limits
(`docs/PERF_BUDGET.md`); desktop may field 4.

## Balance logs

- `duel_bot.gd` answers beats like a player (and misses at `--botmiss`).
- Every group fight prints one `GROUP` line at its end (bot runs): party, time, beats by kind (faced / parried /
  perfect / dodged / blocked / hit), damage taken by role, healing done by healers, seals landed, mark switches.
- `tools/group_sim.js` runs a matrix (party x hero level x bot miss rate) and writes a table: through browser clients, or with
  `--godot=PATH` (`tools/get_godot.sh`) in the native engine without a window, about a second a fight on four cores. `--cells=REGEX`
  picks cells (`--list` names them), `--law=gap_min:0.5` tries a number without a build, `--solo` adds the same foes one by one,
  `--args="--botseal=1 --seal=bind"` passes test arguments on. "While 2+ stand" is the honest measure of pressure. Results go to `/mnt/project-files/group-fights/BALANCE.md`.
- New arguments: `--party=striker:thrall,archer:poacher,healer:mender` (builds a group in a test duel), kept
  beside `--pack=N`.
- Scenarios: `duel-pack` stays; add `duel-group` (mixed party runs to a result, every role acted),
  `duel-group-heal` (a mend is interrupted, and one completes), `duel-group-hex` (each seal lands and is cut).

## Rules for everyone building this

- One-on-one duels, PvP (`duel_pvp.gd`) and the tutorial fight do not change. The four `pin` scenarios stay
  untouched unless content tables gain rows (then re-take `pin-content` only, and say so).
- Tick combat is off by default (`--combat=tick`, `?combat=tick`; `docs/TICK_COMBAT.md`), so everything must work on both clocks: every timer goes through `Tick.q`, input arrives via `_late`.
- New scripts load with `load()` at the point of use, never `preload`, and never from a one-on-one duel.
- No new meshes, scenes or sounds (no Godot editor here): new foes are existing figures with `rig.json` kits and
  `over` looks; effects are drawn in code; materials only via `Mats`.
- The dungeon thread adds "room laws" to duels from its own files: it reads and sets `Duel.laws` (a dictionary the
  conductor consults for `gap_min`, `pending_max`, banned answers and party size) and the signal
  `beat_answered(beat, how)`. Do not rename those without telling it.
- Save format and the online message format do not change.

## Core API (lane 1)

`game/scripts/duel_group.gd` is `Duel.group` in a fight that starts with more than one foe, else null (one-on-one, PvP:
always test for null). `Duel._sim` calls its `tick(delta)` after the mark's own step. Times are game seconds.

**Rows.** `Duel.others` holds the flanks' rows; `group.mark` is the mark's row. A row keeps its identity through target
switches, so a role may store its own keys on it. Keys: `node, def, enc, role, idx` (place in the party), `side` (-1 left,
1 right), `hp, pst, enr, spd`, `timer` (seconds until it wants a beat), `beat` ({} or its one beat), `tell` (seconds left
while winding up, else 0). While a row is the mark its health and posture are `Duel.e_hp` and `e_posture`, not the row's.
Role: the row's `role`, else `role` in its foes.json row, else from `ranged`: archer, hexer, or striker.

**A beat** (the live one, on the row): `id, row, from, role, kind` ("blade", "shot", "hex"; the mark's also "thrust",
"slam"), `need` ("L", "R", "U", "D", or "" = dodge or block only), `left` (seconds to landing), `wind`, `damage`, `power`
(what a returned shot is reckoned from), `heavy`, `block`, `phase` ("queued", then "windup"), `on_land`.

**Reading, for guides, plays and bots.** `group.beats(future := false)` gives copies, soonest first: `id, row, from, mark,
role, kind, need, lands, windup, window, perfect, open, heavy, block, feint, side, phase, order`. `future` adds the flanks'
queued beats and the mark's forecast blows (phase "coming"); do not draw those as certain, a parry changes them. `lands` is
smoothed between ticks for the picture; decide things by `row.beat.left`. `Duel.grade` carries `from` for a flank's beat.

**Roles (lane 2).** If `res://scripts/duel_roles.gd` exists the conductor makes one, `new(group)`, and calls:
- `next_beat(row, ctx) -> Dictionary` (required) when a flank is ready. `{}` = the plain beat; `{"rest": s}` = nothing now,
  ask again in `s`; else any beat keys to lay over the plain beat, plus `land` (earliest landing wanted), `anim`
  (`[name, dir]`), `color` (the body tell). The conductor still chooses the place: at or after `land`, never earlier.
  `ctx`: `party` (each `row, role, mark, side, hp, max_hp, posture, enraged`), `me`, `beats` (with future), `open`
  (`[from, to]` of the mark's next opening), `progress`, `time`.
- Optional: `tick(delta)` (not while frozen), `answered(beat, how)`, `hurt(row, dmg, how)`, `fell(row)`.
- `on_land: Callable(beat)` runs only when the beat was not answered, before its damage. A hex: `{"kind": "hex",
  "damage": 0.0, "on_land": f}`; it cannot be blocked, and the Ward spell eats it.

The roles object has: `group.set_beat(row, spec)` (queue a beat now, for a play), `group.hurt(row, dmg, how)` (damage a flank;
can kill), `group.ban(answer, seconds)`, `group.banned(answer)`, `group.bans()` (Bind), `group.num(key)` (a number of
`Tune.GROUP` at this fight's progress), `group.frozen()`. Spells and the sidearm still strike only the mark.

**Laws.** `Duel.laws`, set before the duel enters the tree: any `Tune.GROUP` name to an absolute value (`gap_min`,
`pending_max`, `phrase_max`, `breath`, `open_cover`...), `party` (the most foes; it can lower the cap of 3 on a phone or
Safe and 4 on a desktop at Full, not raise it), `ban` (array of "L", "R", "U", "D", "block", "dodge"). Read live, except
`party`. Laws do nothing in a fight that starts one-on-one. Foes over the cap stay out of the fight.

**Signal.** `Duel.beat_answered(beat, how)`, the mark's blows included; `how` is `parry, perfect, dodge, block, crush, hit`
or `broken` (the mark was opened or turned from before it landed). Group fights only.

**How the rules are kept.** `gap_min` is kept between a flank's beat and every other, and between the mark's own blows
while anyone else stands (alone, its combo keeps its written rhythm); `phrase_max` may be passed by the end of a combo under way. A beat whose window is about to open no longer
moves; if the mark's next blow would crowd it, the mark's windup is longer. A tell that would wait more than `push_max`
goes down and comes up again. `yield_max`: a mark about to begin a combo waits for a ready flank that would otherwise have no
room. When the breath starts, a mark that was only waiting stands winded, so there is something to cut. An execution, clash
or kill freezes beats and counts as a rest, but the flanks' waiting (`timer`) runs on.

**Test arguments** (with `--autoplay=`): `--party=role:foe,...` (role may be left out; first is the mark), `--pack=N`,
`--law=gap_min:1.2,party:2,ban:U,ban:block`, `--flankhp=0.2`, `--botswitch=SECONDS`, `--botmiss=0.3`. Under
`--combat=tick` each beat logs `TICK n beat ...` and `TICK n answered ...`. The `GROUP` line: per kind `faced` = the sum of the
outcomes after it (`parry` and `perfect` apart); `from` beats by member; `flankbeats`, `flank=` flanks only; `dmg` by role;
`mingap`, `maxpend`, `maxrun` as reached/rule. Judge `mingap` under tick combat with the plain bot: the bots run at 4x, where
the frame clock is coarse, and `--autoplay=perfect` moves landings itself.

## Shared with the dungeon thread (22 Dec)

`Duel.laws` is one dictionary for both features. The dungeon's `duel_laws.gd` (loaded only when it exists and laws
are set) reads its own keys; the conductor reads any `Tune.GROUP` name, `party` and `ban`. The hooks `law_stops`,
`law_value`, `law_event`, `fall_out` in duel.gd are the dungeon thread's (its commit c497ae9, same hunks here): keep
them when editing. The conductor calls `law_event("windup")` for every attacker's windup; every hit on the hero goes
through `Duel._hurt` (so `law_value("hurt")`); `Duel.last_down` (index in `foes`) is set before `law_event("foe_down")`.

## Contract between lane 2 (roles) and lane 3 (guides)

Lane 2 provides on the conductor, lane 3 only reads:
- `group.statuses()` -> Array of `{id: "bind"|"mire"|"veil", left, total, letter}` (letter: the sealed swipe for bind).
- `group.mend()` -> `{}` or `{from: row, to: row, left, total}` while a healer chants.
- `group.veiled()` -> bool: hide the strip, numbers and arrows (body tells stay).
- Beat kinds lane 3 must draw: `blade`, `thrust`, `shot`, `hex` (with `hex`: "bind"|"mire"|"veil"), `mend` (not answerable by swipe; drawn as a chant ring).

## Roles API (lane 2)

`duel_roles.gd` plays the archer, the healer, the hexer and the set plays (`data/groups.json`, format in
`CONTENT_DATA.md`). It exists only where the conductor does: in a fight that began with more than one foe.

- **Beats.** `group.beats()` entries also carry `hex` ("bind", "mire", "veil" or "") and `letter` (the swipe a Bind is about
  to seal, else ""). A chant is an entry of kind `mend`: `need` "", `window` 0, and it takes a number in `order`.
- **Healer.** A mend heals `mend_heal` of the most hurt ally after `mend_time`, each one `mend_fade` as much as the one before. It starts the
  moment an ally drops under `mend_from` (a jab not yet begun is put away) and passes to the next one hurt if its ally falls. A blade hit, a shot, or a perfect parry of the
  ally being healed breaks it. Made the mark in mid-chant, the healer stands open and the first cut breaks it. `group.sidearm()` sends the hero's shot
  at a chanting flank healer first, or at a hexer that is casting while the mark is not winding up.
- **Hexer.** Seals come one at a time, from a random start in the order bind, mire, veil. Cutting the seal's hex lands nothing.
  Bind needs a dodge charge in hand and no law against dodging. Mire stops the refill of charges and lengthens the dodge by
  `mire_slow`. `roles.wear(delta)` runs seals down through executions as well.
- **Set plays.** One is due `play_first` seconds in, then every `play_rest`. A hexer holds its seal for a play that is
  about to start, for at most `play_save` seconds.
- **Raising the dead.** `group.revive(i, share = 0.5)` stands foe `i` of `Duel.foes` up again with that share of its health and
  returns false when it cannot. A raised foe's second death pays nothing, but sets `last_down` and fires `foe_down` as usual.
- **`GROUP` line.** Adds `mend=healed:,done:,broken:,lost:`, `landed=` and `cut=` per seal, `refused=` (swipes a Bind refused),
  `mire=refill:,short:` and `plays=name:times`.
- **Bot arguments.** `--botheal=0.6` (chance to go for a chanting healer), `--botseal=0.5` (share of seals it fails to
  cut), `--botforget` (swipes at sealed sides), `--botspend` (once mired it dodges at nothing), `--revive=I` (raise foe I once it has fallen), `--seal=bind|mire|veil` (that seal only).

## Guides, seats and camera as built (lane 3)

- `duel_group_read.gd` draws from `group.beats(true)`; `hud.gd` calls it (`_gread()`) while flanks stand (`_crowd()`). The
  strip takes the row of the mark's word plate, which a group fight does not show (`Hud.strip_rect`). A swipe that is
  `group.banned()` or the letter of a `bind` status is crossed out: "SEALED: DODGE".
- `duel_stage.gd` `SEATS`, `settle()`: seats by role; a row keeps `seat` and `at`, and its `side` follows the seat.
  `part()` moves those in the way of the execution's side shot, `_cam_release` brings them back.
- `duel_fit.gd` `group_home()`: `cam_tall` (back) and `cam_pan` (toward `CROWD_POS`), the nearest shot that holds everyone.
- Pictures: `node tools/group_shots.js --out=DIR --shots=phrase,bind,mend` (`duel_group_show.gd`, `--groupshot=`,
  `--groupshow=bind,mire,veil,mend`).
- When scenery would hide a foe the camera looks for a shot from the side (`group_home`, `duel_stage.gd frame_for`). A place
  that draws a group fight says what stands in the way through `sight_blocks` (`world.gd`, `overworld.gd`, `arena.gd ring`):
  any new place, such as a dungeon, needs it too.
- `group_shots.js --host=tower:TIER:FOE | land:X,Z,YAW` takes the pictures in a tower room or on the land; the shots `real-bind`,
  `real-mire`, `real-veil` and `real-mend` photograph the true statuses, not posed ones.

## Tuning as shipped

From `tools/group_sim.js`, 880 fights, 23 Dec 2026. The numbers are `Tune.GROUP`; the full record is `BALANCE.md` with the
owner's project files. Pressure is flank beats per 10 s while two or more foes stand, health lost is a share of full health.

| Three-foe parties, hero at level | Early | Middle | Late |
| --- | --- | --- | --- |
| Pressure (bot misses 25%) | 4.0 | 4.5 | 4.9 |
| Time; the same foes one by one | 22 s; 30 s | 23 s; 27 s | 18 s; 26 s |
| Lost, no misses / 25% / 50% | 0 / 34 / 66% | 0 / 42 / 97% | 0 / 29 / 98% |
| Won, no misses / 25% / 50% | 15, 15, 15 of 15 | 20, 20, 15 of 20 | 20, 20, 19 of 20 |

- `flank_dmg` is 2.6 because `side_damage` is itself a small share of a blow; `flank_most` (a quarter of full health) is the real
  limit from the middle of the game on. To make groups softer or harder, turn `flank_most` first, then `flank_dmg`.
- `gap_min` does not go under 0.45 s: at 0.4 a clean dodge left no time to parry the next blow.
- `gap_dmg` adds to `GAP.dmg` in group fights only: a hero five levels short wins about six in ten.
- Known misses against the targets: a bot that misses half its answers still wins most fights (its flask saves it), and
  breaking the chants shortens a fight more than it saves health.

## Follow-ups, 23 Dec

- **One flask a group fight** (`Tune.GROUP.flasks`, 1): a bot missing half its parries was winning on flasks. The flask
  disc greys when spent, a banner says "ONE FLASK A GROUP FIGHT", and the low-health hint names the rule. A law may set
  `flasks` too. Set the number high to undo it.
- **Phone tier**: the designed parties of `groups.json` (healers and all) stand on the land on the desktop tier only
  (`overworld_terrain.gd _add_party`); a phone's groups are a foe's neighbours, as before. Phone readings over the
  limit fell from 11 to 7, all malloc within about 1 MB (the title was over on dev already); video memory is back under.
- **Glances and the level gap** follow the attacker (`Duel.face_threat`).

## Training panel and gentler groups (owner's playtest, 23 Dec)

The owner found three at once "quite difficult" and asked for numbers that can be changed live in the pause menu.

- **TRAINING** (pause menu, beside RESUME; `duel_train.gd`, loaded at the first press; never in PvP). Eight rows with
  minus and plus: foe attack speed, gap between attackers, attacking at once, side foes attack (how often), rest after a
  flurry, parry window, foe damage, flasks a group fight. Each is one number in the save (`Run.data.train`, only rows off
  their default), read by `Duel.train(key)`; group rows go through the conductor's `num()` and beat laws too. They apply
  on resume and stay for later fights. RESTART FIGHT (`Duel.train_restart`: hero whole, flasks back, every foe up at full
  health, nothing paid twice), RESET, COPY (one line, `TRAIN gap=1.5 speed=0.8`, on the clipboard and the console).
  `--train=gap=1.5,speed=0.8` plays a run with a copied line (bots and `tools/group_sim.js --args=`).
- **New defaults** (`Tune.GROUP`, [early, late]): `gap_min` 0.8/0.6 (was 0.55/0.45), `pending_max` 2/2 (2/3),
  `phrase_max` 4/6 (5/7), `breath` 2.2/1.6 (1.5/1.0), `rest` 0.8-1.6 / 0.5-1.1 (0.3-0.8 / 0.15-0.5), `wind_blade`
  1.3/1.0 and `wind_shot` 1.4/1.1 (slower tells), `flank_most` 0.18 (0.25), `flasks` 2 (1). Side blows fell from about
  4 to 5 per 10 s to about 2 to 3. When the owner sends a COPY line, fold it into these and RESET.
- **29 Dec, the owner's numbers never having come** (Claude's picks, all `Tune.GROUP`): `crowd_gap`, `crowd_breath` (each foe
  standing past two widens the gap and the rest; a law that sets either itself is left alone), `step_in` (the third foe hangs
  back at first), the mark's own blows keep the gap too (a bowman faced in a group used to loose every 0.6 s), a broken chant
  makes the whole group falter for `mend_shock`, and `mercy_*`: a party that beat the hero gives more room next time, up to
  three steps, until it is beaten or another party beats the hero (`Run.data.mercy`; `--mercy=2` for a test; check
  `duel-mercy`). First 10 s of four three-foe fights, robot missing half, 5 fights each: 6.6 blows to 5.5, blows under 0.9 s
  apart 2.3 to 1.1, damage 55 to 36; after three defeats 4.3, 0.2 and 29.
- One against one is measured by `tools/duel_sim.js` (families, armour, bosses, foes; the game's own clock, and cuts at a hand's
  pace: `--botpace`). 29 Dec: at five cuts a second the seven weapon families finish the King in 18 to 29 s and a land foe in 8
  to 13, so none was changed; without the pace the twin blades look far too strong, because no hand swipes seven times a second.
- **30 Dec, sworn parties for heroes of 25 and up** (Claude's picks; the coordinator's go-ahead). Past 25 the land's groups were
  behind the hero (a robot missing a quarter lost 35% of its health to them at 30 and 40). `groups.json` `parties.sworn` has one
  named band for each of the Ashlands, Brimstone, the Three Nabs, Malhollow and Howarth Edge (desktop tier, as the other designed
  parties; the ordinary groups stay). Its three foes stand two levels above the hero, up to 60 (`EnemyDef.swear`, `sworn_*`), pay
  by that level, and are led by a **captain** with a red flag on its back. While the captain stands the party plays its own
  three-handed plays (`"captain": true` in `plays`) and holds other blows back for them (`captain_hush`); when the captain falls
  the rest falter for `captain_shock`, play no more and hit softer. `gap_min`, windups and the rest are unchanged. 160 fights
  (`node tools/duel_sim.js --godot=PATH groups --only=sworn`): lost 43 to 52% at a quarter missed (79 of 80 won), 105 to 110%
  at half missed (60 of 80 won), the same from 25 to 50. `--sworn` makes a test `--party=` one;
  `--autoplay=gather --sworn-at=x,z,level[,show]` finds and fights (or looks at) one on the land. Check: `duel-sworn`.
- Gotcha: a Duel method must not be called `tr` (Object.tr is the engine's translate; calls went to it and the fight froze).

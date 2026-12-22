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
| **Healer** | back line, far side | *Mend*: a chant of `mend_time` s on the most hurt ally, a thread of light between them, then heals `mend_heal` of that ally's max health and clears half its posture. Never heals itself. Weak staff jab if it is the mark. | Any damage to the healer breaks the chant (returned shot, sidearm, spell, burn, making it the mark and cutting). A perfect parry of the *ally being mended* also cuts the thread. Kill it first. |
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
- `tools/group_sim.js` runs a matrix (party x hero level x bot miss rate) through `check.js --probe` style clients
  and writes a table; results go to `/mnt/project-files/group-fights/BALANCE.md`.
- New arguments: `--party=striker:thrall,archer:poacher,healer:mender` (builds a group in a test duel), kept
  beside `--pack=N`.
- Scenarios: `duel-pack` stays; add `duel-group` (mixed party runs to a result, every role acted),
  `duel-group-heal` (a mend is interrupted, and one completes), `duel-group-hex` (each seal lands and is cut).

## Rules for everyone building this

- One-on-one duels, PvP (`duel_pvp.gd`) and the tutorial fight do not change. The four `pin` scenarios stay
  untouched unless content tables gain rows (then re-take `pin-content` only, and say so).
- Tick combat is on by default: every timer goes through `Tick.q`, input arrives via `_late`.
- New scripts load with `load()` at the point of use, never `preload`, and never from a one-on-one duel.
- No new meshes, scenes or sounds (no Godot editor here): new foes are existing figures with `rig.json` kits and
  `over` looks; effects are drawn in code; materials only via `Mats`.
- The dungeon thread adds "room laws" to duels from its own files: it reads and sets `Duel.laws` (a dictionary the
  conductor consults for `gap_min`, `pending_max`, banned answers and party size) and the signal
  `beat_answered(beat, how)`. Do not rename those without telling it.
- Save format and the online message format do not change.

# Dungeons: the Under-Halls

Creative direction for the dungeon layer (22 Dec 2026, owner's ask: "a dungeon layer that maintains the feel of
the combat and leverages existing mechanics and transforms them so that the player can have immersive puzzles,
balancing logs"). Names here are working names: the owner decides names and story after the looks
(`docs/DECISIONS.md`, 22 Dec). The technical contract at the end is written by the lane that builds the core.

## The idea in one line

Under the land are hidden training halls of the old shinobi houses, sealed with paper charms. A hall is not
solved with new buttons: **every puzzle is one of the fight's own verbs, used on the room instead of on a foe.**

## Pillars

1. **The fight's verbs are the keys.** The four swipe directions, the parry window, the dodge, the held block, the
   deflect, the blade-lock mash, the execution, the spare, the weapon's element, posture. A player who is good at
   duels is already good at halls, and a hall makes them better at duels.
2. **Fights stay duels.** A room may change a duel's rules (a "room law") but the duel is the same duel, with the
   same camera, tells and timings. No second combat system.
3. **Read the room, not a text box.** The answer is drawn in the world: brush strokes on a door, the order
   lanterns gutter in, the stance of a statue, the combo the last foe used. No riddles in prose, no inventory
   puzzles, no pixel hunting.
4. **Skills open side ways, never the main way.** Anyone can finish a hall. Agility, Mining, Woodcutting,
   Fishing and Smithing open shortcuts and vaults with the better loot.
5. **Failing costs and teaches.** A fall drops you to the under-floor and a fight, a wrong seal wakes an ambush,
   a slow run lets the lantern burn down. Nothing sends you back to the door.
6. **Short and whole.** A hall is 15 to 25 minutes, three floors, one idea taught, tested, twisted, then used by
   its boss.

## How it sits beside the Tower

The Tower is the climb: pure fights, tiers, boons, a run you repeat. Halls are the descent: hand-made rooms, a
puzzle idea each, finished once for the story reward and repeated for mastery seals. They share foes, duel rules,
gear and the tower's interior way of building rooms in code. They do not share saves or boons.

## The puzzle kit

Each piece is a small script with data in `game/data/dungeons.json`. "Verb" is the combat skill it reuses.

| Piece | Verb | What the player does |
|---|---|---|
| **Balance log** | posture, dodge | Cross a log or beam over a drop. A balance bar (the posture bar, turned on its side) drifts; gusts and swinging weights are telegraphed like a foe's tell and answered by leaning against them in the window. Agility widens the window and slows the drift. Fall: the under-floor. |
| **Beam duel** (room law) | parry | A foe meets you mid-log. No dodge, and a posture break means a fall instead of an opening, for either fighter. |
| **Sign lock** | swipe directions | A sealed door shows 3 to 6 brush strokes. Cut them in order. The order is hidden in the room: lantern order, statue stances, or the combo of the foe that guards it. |
| **Deflect target** | deflect | A statue looses bolts. Deflect them (the swipe that returns an archer's arrow) from the right spot so they strike a gong or burn a charm. |
| **Lantern line** | element | Carry flame on the blade from a lit lantern to dark ones before it gutters, in the order the room shows. Frost on a blade stills water to walk on; each weapon element has one use. |
| **Weight plate** | chase, spare | Foes chase. Lure one onto a plate, or win the duel on it. A spared foe will stand on a plate for you; a killed one cannot. |
| **Counterweight gate** | blade lock | A portcullis is a clash against a weight: mash to lift it, as in a blade lock. Lost: it drops and something heard it. |
| **Bell order** | execution, target switch | A pack fight where the bells above each foe show the order they must fall in. Wrong order: they rise once. |
| **Dark room** (room law) | hearing the tell | The lantern is out. Tells are a sound and a thin ink line. |
| **Gather keys** | skills | A cracked wall to mine, a root curtain to cut, a key to fish from the sump, two key halves to join at the hall's forge. Always the side way. |
| **Falling floor** | sprint, agility | Paper floor that tears behind you. Run it without stopping. |
| **Ink shadow** (stretch) | everything | Your own shadow fights with the moves you used in the last duel. Win by doing what you did not. |

More room laws, all made from numbers the duel already has: Narrow (no dodge), Wind (posture leaks), Oath (no
flasks, better loot), Sealed (only the right element cuts), Quiet (a blocked hit is free but a missed parry wakes
the next room).

## The halls

| Hall (`id`) | Where its door is | Idea | Level | Rooms a floor | Boss |
|---|---|---|---|---|---|
| **Hall of Still Water** (`still_water`) | the meadow by the river | balance logs, beam duels, counterweight gates | 4 | 15, 14, 15 | The Still Heron |
| **Court of the Old Pine** (`root_court`) | the marsh | knots: a broken guard and the finisher | 7 | 9, 11, 9 | Grandfather Shears |
| **The Lantern Vault** (`lantern_vault`) | the forest | deflect targets, lantern lines, dark rooms | 10 | 12, 13, 12 | The Wickkeeper |
| **The Hollow Drum** (`hollow_drum`) | the quarry | drums: parries on a beat | 13 | 10, 11, 10 | Old Thunderhide |
| **The Paper Keep** (`paper_keep`) | the ruins | sign locks, bell order, the ink shadow | 16 | 16, 16, 16 | The Unwritten |
| **The Twelve Below** (`twelve`) | the stone circle of the moor | one chamber a verb, in any order | 20 | 11, 12, 11, 3 | The Thirteenth |
| **The Glass Kiln** (`glass_kiln`) | by the Glass Fields | shard sheets dodged through | 24 | 11, 13, 14 | The Glassblower |
| **The Midnight Noodle House** (`noodle_house`) | a trapdoor in Ballusbag's square | the pour: a held guard let go | 28 | 8, 8, 9 | Auntie Dashi |

Eight halls as of 29 Dec 2026 (the numbers are read from `dungeons.json`; nothing of ours stands in the Delf any more).

**The Twelve Below** is the graduation hall: twelve chambers of two rooms each off three rings, four a floor, each one clean and hard
instance of one verb, in any order; each solved lights a stone of the ring round the well. Nine of the twelve open the way down (so no one
kind of puzzle can stop a player), all twelve the vault, and a thirteenth chamber is hidden. Under the well, on the fourth floor, stands
The Thirteenth, who keeps three laws, one for each third of its health.

**A floor of a long hall** (all of them since 23 Dec 2026, the owner's "longer dungeons"): a hub with the shrine where the floor begins, two
wings of four or five rooms that each end by opening one of the two bars of the hub's north door from the far side (so each wing is a loop
with a short way back), a room where two verbs are used together, an elite before the stair, one or two skill vaults behind a `gather`
piece, and rooms under the floor that a fall leads to. Each of the first four halls also has a prayer wheel (the Paper Keep two, one veiled),
a hidden room opened by an odd deed, and three who live there (see "Side pieces" and "Dwellers"). Walls are 10.5 m (a boss's room 13.5 m
or more), links 6 m wide, and the hero runs indoors. A hall is 15 to 17 minutes for the average robot, which a person is expected to double.

## Rewards and return

- First clear: a hall-only weapon or armour piece on the existing tier ladder, garlic, and a keepsake.
- Mastery seals per hall: under par time, no falls, no flasks, every vault. Seals give cosmetic marks only.
- A hall cleared before offers its terms (none to three more laws, for pay) and has an uninvited guest in it: "A hall cleared before" and "Uninvited guests", below.
- Clans are not needed for halls. A later link (clan trials, raids on a hall) stays open.

## Balance logs (the other kind)

Tuning is done from records, not guesses:

- The hall bot (`--autoplay=dungeon`) plays every hall and prints one line per room: time, damage taken, falls,
  tries, flasks, and for each puzzle its windows and margins. `tools/dungeon_log.js` gathers them into a table.
- A human run keeps the same record in the save; the pause menu can copy it out, so a playtest gives numbers.
- Targets to tune to: a room 1 to 3 minutes, a hall 15 to 25, first-try pass rate of a taught puzzle about 70%,
  of its twist about 40%, no more than one flask a floor for a player at the hall's level.

## Look

Medieval Ninja Magic: timber and paper halls under stone, lantern amber on indigo, spirit jade only where
something is magic (seals, charms, the shadow). Ink outlines and flat tones as everywhere else. Built in code
from the tower's kit and `Mats`; nothing needs the editor.

## Rules for the build

- New scripts only (`dungeon*.gd`), loaded with `load()` when a hall is entered. Nothing at the start of the
  game grows. No `class_name`. Materials from `Mats`.
- Content in `game/data/dungeons.json`, read through `Content`; save under one new key in `Run`, which only grows.
- Desktop first; the phone tier must load and play a hall inside the tower's draw and memory limits.
- The land's solid shapes, ledges and jumping belong to the world physics work. A hall keeps its own floors and
  takes shared movement pieces from there when they exist rather than copying them.
- The tower's colours are being re-themed elsewhere: do not edit `world.gd`, `tiers.gd` or `look.gd` tables.

## Technical contract

The core is built and proved by one small hall, `test_hall` (two floors, six rooms). The file heads say the rest.

| File (`game/scripts/`) | What it is |
|---|---|
| `dungeon.gd` | The scene root: hero, entities, pieces, facts, events, duels, the run. Everything a piece calls is `dg.<name>` |
| `dungeon_plan.gd` | A floor as maths, no nodes: heights, walls, rooms, routes |
| `dungeon_build.gd` | What it looks like (`dg.build`): `box`, `mesh`, `mat`, theme, walls, doors, lamps, entity models |
| `dungeon_hud.gd` | `dg.ui`: bar, strokes, help line, touch JUMP, map, and swipes and presses for a piece |
| `dungeon_piece.gd`, `dungeon_piece_<type>.gd` | The piece interface; `lever` and `plate` are the reference pieces |
| `dungeon_save.gd` | The save key `halls`, seals, records, test boot |
| `dungeon_gate.gd`, `dungeon_gate_look.gd` | Entrances on the land, and what they look like. In the core pack; all the rest here is in the halls' own |
| `descent.gd` | The wait on the way down: fetches and mounts the halls' pack (`docs/PERF_BUDGET.md`, "The halls' pack") |
| `dungeon_bot.gd` | The robot, and the players it can be |
| `dungeon_log.gd` | The balance log: adds to the rows, keeps the last ten clears, copies a run out |
| `duel_laws.gd` | Room laws, loaded by a duel whose host set `laws` |

### Getting in

- `game/scenes/hall.tscn` is a plain text scene of one node with `dungeon.gd` on it. The web engine reads text scenes
  from the pack, so no editor import is needed, and `change_scene_to_file` and `reload_current_scene` work as they do
  in the tower.
- `Run.hall()` is the hall the hero is in. `Run.home_scene()` answers with the hall while there is one, so a duel's
  end, a page reload and a test boot all go to it. Leaving (`go_out`) clears it; the run is kept until the clear.
- The first time, the pack of the halls is fetched: `Run.home_scene()` answers `descent.tscn` until it is there. No core script
  may `preload` a hall script.
- On the land: a hall's `entrance`, which `build.py` copies to `hall_gates.json` for the core pack. `at` [x, z], or `place` (a
  `Land.PLACES` id) with `at` as an offset. `needs_place`: it stands only when the land has that place. `"test": true`: only with `--hall-gates`.
- Tests: `--hall=<id>`, `--hall-floor=<n>`, `--hall-room=<id>` (begin in that room), `--skills=<level>`, `--equip=<a,b>`; add `--autoplay=dungeon` for the robot
  (its save is a made one, never written). Without it `--hall` uses and writes the page's save.
- A floor is one scene. Stairs, a lost duel and a reload all load it again, so what must last is a fact, `gone`,
  `spared` or a piece's `save_state`.

### Data: `game/data/dungeons.json`

Units are metres, angles degrees; x is right and **-z is ahead** at yaw 0. Rects are `[centre x, centre z, width, depth]`.
A `pos` is `[dx, dz]` from its room's centre; a link's `at` and every rect are absolute. Ids are used once in a hall.
`python3 tools/content_lint.py` checks all of it, and that a room can be walked to. List a new decimal key in `$float`.

```json
"my_hall": {
  "name": "My Hall", "level": 5, "par": 1200, "fall_hurt": 0.15,
  "entrance": {"at": [6, 12], "yaw": 0},
  "reward": {"gold": 100, "item": "some_item"},
  "theme": {"stone": {"$color": "#5E607A"}, "wall": 4.5},
  "floors": [{
    "start": {"room": "hall_a", "pos": [0, 1], "yaw": 0},
    "rooms": [
      {"id": "hall_a", "name": "First Room", "rect": [0, 0, 10, 10], "lamps": [[-4, -4]], "laws": ["no_dodge"]},
      {"id": "over", "rect": [0, -14, 12, 12], "floor": false, "strips": [{"rect": [0, -14, 1.4, 12], "beam": true}]},
      {"id": "under", "rect": [0, -14, 12, 12], "y": -4, "wall": 8}],
    "links": [
      {"id": "gate", "a": "hall_a", "b": "over", "rect": [0, -6.5, 3, 3.4], "door": {"opens_on": ["piece:lever"], "hint": "Shut."}},
      {"id": "slip", "a": "over", "b": "under", "kind": "fall", "at": [2.5, -14]},
      {"id": "climb", "a": "under", "b": "hall_a", "floors": [{"rect": [8, -8, 3, 8], "y": -4, "y2": 0, "axis": "z"}]}],
    "ents": [{"id": "guard", "type": "foe", "kind": "bandit", "room": "under", "pos": [0, 2], "chase": true}],
    "pieces": [{"id": "lever", "type": "lever", "room": "hall_a", "pos": [-3, -2], "label": "Lever"}]
  }]
}
```

- **Room**: `y` (floor height, 0), `wall` (height; the theme's), `floor: false` (no ground but its `strips`), `strips`
  (more ground: `rect`, `y`, or a slope `y` to `y2` along `axis`; `beam` marks a beam, `rail` stops the hero walking
  off, `look`), `lamps` (one in a corner unless given; at most 8 a floor), `pillars` (`false`: none), `laws`, `no_jump`, `nav` (points joined in a
  line, for the robot; `[dx, dz, 1]` is reached from the one before by a jump).
- **Walls** stand wherever ground ends and nothing lies below. Ground above ground is an edge to fall from, so an open
  room needs an under-floor (or a `rail`).
- **Link**: a passage (`rect`, or several `floors`; `flat` is a landing) or `kind: "fall"`, a drop at a point past the
  edge. **Door**: `opens_on` (all of these facts; `any: true` for one), `shut`, `latch: false` (shuts again), `hint`,
  and `at`, `axis`, `y`, `h` when the middle of the passage is not the place.
- **Entities**: `foe` (`kind` of foes.json; `rank` elite or guardian, `hp`, `dmg` multiples, `name`, `chase`, `notice`, `alone`,
  `spare`), `chest` (`gold`, `item`, `mats`, `vault`), `shrine`, `stairs` (`to`), `exit` (clears the hall; `clear: false` only
  leaves, and floor 1 must have one). Any may have `opens_on` (with `"count": n`, any n of them, as a door may), `hint`, `prompt`, `label`, `yaw`.
- Up to three foes of one room within 11 m join one duel, unless `alone`. Foes fight within 2.6 m.
- Advice: put exits on a side or far wall. What each measure should be: "Movement", design limits.

### How a player finds one

- **Told.** Old Hobb in Ballusbag gives `hall_water` from the first minute (`quests_side.json`: find the red gate, clear it, tell him). Clearing a hall
  starts the next one's quest by itself (`hall_forest`, `hall_ruins`, `hall_moor`; the last only when the land has its place), and the keepsake says where:
  the hall's `leads` (`{"to", "say"}`). An entrance's `quest` puts the hall on the map while that quest is open.
- **Seen.** Within 30 m a hall is known for good (`halls.found`).
- **The map** draws known halls (`dungeon_gate.gd draw_marks`): a red gate, a jade dot once cleared, four pips for the seals. A tap on one sends the
  ember trail there (`overworld_guide.gd lead_to`), a second tap back to the story.
- **The door** says its name, its level and the hero's, and the seals; four levels short, it warns once as the hero comes up.
- **First-time lines.** `lessons` in dungeons.json: one line of brush the first time a kind of piece is met in a save (`halls.taught`). They say which
  habit of the fight is wanted, never the answer.
- Quest steps know `"do": "reach", "place": "hall_<id>"` and `"do": "clear", "hall": "<id>"`; conditions `cleared:<hall>` and `gate:<hall>`.
- `node tools/check.js hall-find` walks it: a new hero, Hobb, the trail, the door, the hall (half a minute).

### Movement

**The land's hands** (the numbers are `overworld_hero.gd`'s, copied to the top of `dungeon.gd`; `content_lint.py` fails when they
part). A full stick or a held key walks at 5.5 m/s and builds to a run of 9.5 within a quarter of a second, +0.35% an Agility level;
SHIFT walks. The jump goes with the speed: standing 1.2 m up, walking 2.2 m up and 4 m across, running 3 m up and 8 m across. Steps
to 0.45 m. No sprint, sprint jump, dash or double jump indoors: a gap that asks for them would be a wall to a new hero. Running into a
wall stops the run, and speed never carries the hero over an edge the stick is not pushing at.

**On a beam** walking is what the hands do, and running is asked for: SHIFT, pad B, or the RUN button of the touch screen (it stands
where the land has its dash). A run on a log rolls it 2.6 times as fast; the gusts keep their windows.

| Running at a piece | |
|---|---|
| Balance log | the drift is up to 2.6 times as quick, a blow taken at a run tips 1.9 times as far (`HASTE`, `HASTE_TOPPLE`) |
| Falling floor | the test itself: a tested floor tears faster than a walk crosses its panel. A leap does not help, a landing tears in 0.16 s (`LANDED`) |
| Wind | a gust taken at a run and not braced throws 1.6 times as far (`CAUGHT`) |
| Lantern flame | a carried flame gutters 1.5 times as fast (`HASTE`) |
| `chase` foes | hunt at 7.2 m/s after 0.8 s: faster than a walk, slower than a run. They notice at 14 m |

**Design limits.** What a hall is built to (Rect sizes in metres):

| | |
|---|---|
| Main rooms | 20 to 28 wide, 18 to 30 deep, at most 28 wide unless something stands in the sides; side rooms 16 x 12 |
| Boss rooms | 30 and more each way; a boss on a beam has a chamber 32 to 36 round it |
| Links | 6 wide and more, with `axis` said. Only walkways that are a test are narrower: 3 to 3.6, one of 2.8 |
| Walls | 6.75 to 7.2 (theme `wall`); an under-floor's reaches the ceiling above it: 3.6 more |
| Gaps | 2.0 when a jump is taught, 2.6 at most (a run-up). A beam's own break: 1.8 |
| Ledges | 1.0 up |
| Paper panels | 2.5 to 3 m. Run over in length / 9.5 s, walked over in length / 5.5 |

A drop of 1.5 m or more is a fall: counted, and the next
duel starts `fall_hurt` (0.15) short of health, 0.6 at most, until a rest.

**The camera** (`dungeon.gd _update_camera`; `CAM_*`) follows 7 m behind and 3.7 m up, and looks 17 degrees down wherever the hero
stands. With no room behind it comes in along that same line to 4.6 m, never up over the head, and what is still between it and the
hero is cut away in the shaders (`dungeon_look.gd CUT`: whole walls behind the hero, and a dithered tunnel round the line to the hero
for posts, gates and charms). `check.js` fails a hall whose camera looks more than 55 degrees down; the robot prints `HALL cam pitch=
at=start|back_wall|side_wall|corner|link|link_across` for each floor. A floor just entered is black under its name until the hero's
figure is dressed (2.5 s at most).

**Pillars** stand by themselves (`dungeon_plan.gd _pillars`) in two rows down every room large enough, clear of whatever the data puts there, of
doorways and of the ways of bolts. They are solid. `"pillars": false` on a room leaves them out. A room at least 13 m each way under walls
above 5.6 m also gets lines and a ring inlaid in its floor, bigger lanterns and a second storey of screens.

### Pieces

A piece is `dungeon_piece_<type>.gd`; the data's `type` finds it, nothing is registered. All methods are optional and
described in `dungeon_piece.gd`. A whole one:

```gdscript
extends "res://scripts/dungeon_piece.gd"
## A gong: struck by swipes, in the order of its data's `strokes`, e.g. "LRU".

var _n := 0


func setup(_dungeon, _data: Dictionary) -> void:
	dg.build.box(self, Vector3(1, 1, 0.1), Vector3(0, 1.2, 0), "gold")


func near_prompt() -> String:
	return "" if solved() else "STRIKE"


func interact() -> void:
	_n = 0
	dg.grab(self)
	dg.ui.strokes(id, data.strokes, 0)


func on_swipe(letter: String) -> void:
	if letter != str(data.strokes)[_n]:
		dg.failed(self)
		on_cancel()
		return
	_n += 1
	dg.ui.strokes(id, data.strokes, _n)
	if _n == str(data.strokes).length():
		solve()
		on_cancel()


func on_cancel() -> void:
	dg.ui.clear(id)
	dg.release(self)


func bot_hint() -> Dictionary:
	if solved():
		return {}
	return {"do": "swipe", "dir": str(data.strokes)[_n]} if dg.grabbed() == self else {"do": "use"}
```

- Lifecycle: `setup`, `load_state` when something was stored, `tick(dt)` (steps of at most 0.05 s, not during duels or
  menus). `steers = true` puts `steer(dir, dt)` between the player's hands and the walk (balance, wind, mud).
- A door a piece moves itself: `dg.build.door_lift(link, 0..1)` and `door_hide(link)`. The sound of a step: `dg.build.step_sound(surface)`.
- Ask of the hall: `bodies()`, `hurt(share)`, `failed(self)`, `throw_hero(dir)`, `place_hero(p)`, `beam_under()`, `piece(id)`,
  `say(text)`, `set_fact`, `has_fact`, `emit_event`. A piece may add to `dg.plan.solids` (`{"id", "rect", "y", "h", "on"}`) and
  change a surface in `dg.plan.surfs` (a raft, a torn floor).
- Input: `dg.grab(self)` sends swipes (drag, arrows, WASD) to `on_swipe`, presses (tap, click, SPACE) to `on_mash` and ESC to
  `on_cancel`. `{"walk": true}` leaves walking on. A duel beginning cancels it.
- HUD: `dg.ui.bar(id, 0..1, {"lo", "hi", "label", "color", "mark"})`, `strokes(id, "LRUD", done, {"bad"})`, `help(id, text)`, `clear(id)`.
- **A script error is silent in the web build**: the call simply stops. If a piece goes dead, print your way through it.

**Facts** (on or off, saved, what `opens_on` waits for): `piece:<id>` solved, `foe:<id>` beaten or spared, `chest:<id>`,
`room:<id>` entered, `door:<id>`, or any name a piece makes up.

**Events** (`on_event(name, args)`, or the `event` signal): `room` {id, from}, `fact` {name, on}, `fell` {room, drop}, `landed`,
`duel` / `duel_won` / `duel_lost` / `duel_fell` {foes}, `foe_down` {id}, `foe_spared` {id}, `chest` {id}, `rest` {id}, `door` {id, open},
`piece_solved` {id}, `piece_failed` {id}, `cleared` {t}, and `duel_<name>`, what a law reports.

### Room laws

`"laws": ["no_dodge", {"law": "oath", "gold": 0.5}]` on a room. With none, `duel.law` is null and each hook returns what it was
given; the land and the tower never set any.

| Hook (in the duel) | Law answers in | Asked |
|---|---|---|
| `law_stops(what)` | `stops` | `dodge` (`input_dodge`), `flask` (`input_potion`), `tell` (`hud.gd _draw_telegraph`) |
| `law_value(what, v)` | `value` | `cut` (`_slash_hit`), `hurt` (`_hurt`), `gold` (`_bank_kill`) |
| `law_event(what)` | `event` | `begin`, `windup`, `foe_break`, `hero_break`, `foe_down` (`_finish`) (true from the last three: the law took it over) |
| each step | `tick(dt)` | always |

| Law | State |
|---|---|
| `no_dodge` Narrow | Built. No dodge; slams become thrusts and every thrust can be blocked |
| `oath` Oath | Built. No flasks; `gold` (0.5) of a foe's level pay on top |
| `beam` Beam duel | Built. No dodge; a broken guard is a fall. A lesser foe is beaten by it, an elite or guardian loses an execution's share. The hero lands below with no win or loss |
| the rest | Built: "Combat pieces and laws", below |

To add one: a row in `LAWS` (name, caption) and its case in the calls it needs. A new question is one more
`law_stops`, `law_value` or `law_event` in the duel; keep it free of effect with no law, and run `node tools/check.js pin duel`.

### A hall cleared before

**The terms.** `"return": ["wind", "no_dodge", "oath"]` in a hall's data are the three laws it offers on every run after the first clear. A paper
stands by the way in (the piece `terms`, `dungeon_piece_terms.gd`; `terms_at` in the hall's data moves it) and opens by itself once. Each law is a
line with a box: none, one, two or three may be taken. They hold in every room but a guardian's, on top of the room's own, can be changed until the
first room is left (`sealed`), and then stand for the run. A hall not cleared before has no paper.

| Laws kept to the end | Share of the first clear's garlic | Besides |
|---|---|---|
| none | 0 | |
| one | 0.25 (what the one forced law paid before) | |
| two | 0.5 | |
| three | 0.8 | a second piece of the hall's gear for certain, and a whetstone |

The shares are `PAY` in `dungeon_save.gd`. They are paid at the clear alone: a run given up pays nothing. They are low so that a hall is not the way to
get rich: with all three the average robot, which never stops to think, makes about 125 garlic a minute in Still Water and 510 to 550 in the last
two halls (360 to 390 there with no terms), and a hard hunt at the top levels pays about 2,000, some 500 to 750 a minute at three to four minutes
each (the time is an estimate from the distances, not measured). A room that one of the laws would make
unwinnable names it in its own data, `"spares": ["no_dodge"]`, and does without it; no room needs that now. The laws stand in every row's `laws`
and in the log's head line (`law=wind+oath`).

`--hall-return=<n>` starts a run as if the hall had been cleared n times; `--hall-terms=none|all|wind,oath` takes terms for a robot (not told, it
takes the one law that was forced before). (`quiet` is not for this: nothing sleeps in a hall that has no sleepers.)

Words from the hall and levels gained wait while a piece holds the input or shows its bar (`WorldHud.hush`).

### Save

`halls` in the save, absent until a hall is entered and not in `Run.defaults()`:

```
{"here": "<id or ''>",
 "runs": {id: {"floor", "at": shrine or "", "t", "facts": {}, "gone": [], "spared": [], "pieces": {id: state}, "rows": [], "terms": [laws], "sealed", "asked"}},
 "done": {id: {"clears", "best", "terms": most kept in one clear, "seals": ["time", "falls", "flasks", "vaults"], "last": record}},
 "guests": {id: times its guest was beaten},
 "log": {id: [up to ten texts, newest first: the last clears as COPY RUN LOG gives them]}}
```

`terms`, `sealed` and `asked` are only in a run of a hall cleared before. A run begun before there were terms has `law` instead, its one law, and keeps it.

A row is `{"floor", "room", "at", "t", "dmg", "falls", "tries", "flasks"}`; `t` and `at` are seconds of the hall's clock.
`dungeon_log.gd` adds, when there is something to say, `duels`, `lost`, `laws` ("beam,oath") and `pieces` ({id: {type, fails, ok, t}}).
`dg.record()`, or `record(id)` of `dungeon_save.gd` anywhere, gives `{"id", "t", "cleared", "rows"}`: the run going on, else the
last clear. Only add keys, and read them with a default.

### The robot and its lines

`node tools/check.js --probe "--autoplay=dungeon --hall=test_hall --skills=8"` prints:

```
HALL BOT <player> seed=<n> level=<n> hp=<n> gear=<a,b> time=<x>          once
HALL IN <id> floor=<n> at=(x,y,z) shrine=<id or -> t=<s>
HALL EVENT <name> <json>                     falls, pieces solved or failed, foes spared, what laws report
HALL piece=<id> type=<t> key=value ...       a piece's own (see "Balance logs: how to read them")
HALL RETRY goal=<what> room=<id> ...         20 s without progress: another goal first (33 s: the map's UNSTUCK)
HALL room=<id> t=<s> dmg=<n> falls=<n> tries=<n> flasks=<n> floor=<n> duels=<n> lost=<n> laws=<a,b> hp=<max> pieces=<id/type/fails/ok/t,...>
HALL terms=<a+b or none> sealed=<0|1>        a hall cleared before: its terms, each time they change or are loaded
HALL guest=<id> at=<room> | state=asked|refused|lost|won times=<n> | gift=<what>      its uninvited guest
HALL GUESTFIGHT won=<0|1> t=<s> hp=<share left> taken=<share> parries= blocks= dodges= hits= breaks=      `--hall-guest=`
HALL SUM floor=<n> draws=<most>@<room> rooms= t= dmg= falls= fails= flasks= duels= lost=      leaving a floor; with hall=<id>, bot, seed, level, gold (garlic gained in the hall) at the end
HALL cam pitch=<degrees down> at=<where> back= up= wall= floor=      entering a floor: the camera at its hard places
HALL speed top=<m/s> land=<m/s>                                    at the end: the hero's fastest, and the land's run
HALL CLEAR <id> t=<s> first=<bool> seals=<a,b>
HALL DONE <id> t=<s> draws=<most in a frame outside duels>
HALL TRAIL <t> <what>                        before a failure: the last ten things done
HALL FAILED <why>; floor= room= goal= piece=<id/type/fails> hint=<json> at=(x,y,z) bot= seed= t= lost= shut=<door:id(facts it lacks),...>
```

It goes to every piece whose `bot_hint()` is not empty, every foe, chest and shrine it can reach, then the stairs; it
takes a fall only when no other way is left. Hints: `go` (`at`, `near`), `use`, `swipe` (`dir`), `mash`, `jump` (`dir`), `stick` (`dir`),
`wait`. It fails after 45 s without progress, a goal given up three times, a piece failed 15 times, six lost duels (twelve for a
player who is not `perfect`), or 40 minutes. The piece, the goal and the last hint are in the line.

A check: `scenario('hall-<name>', '...', (ctx) => hallRun(ctx, '<id>', {args: ['--skills=12'], rooms: [...], lines: [/.../], seconds: 600}));`
in `tools/check.js` beside `hall-test`. It fails on a missing room, an `UNSTUCK` (hero in a wall), a run slower or faster than the land's, a camera looking more than 55 degrees down, or over 200 draws (the
phone's tower limit is 210). `hall-test` is in the quick tier; leave the long halls to the full run.

### Balance logs: how to read them

```bash
node tools/dungeon_log.js --hall still_water --models perfect,average,new --seeds 5
```

plays the matrix (one run after another; a hall of 20 minutes takes 5 to 15 real ones), prints the tables, and leaves
`<date>-<hall>.json` (raw) and `.md` in `logs/halls/` (not committed) and `/mnt/project-files/dungeons/logs/`. The options
are at the head of the file. `--raw <file.json>` makes the tables again without playing.

**Players** (`--hall-bot=`; `MODELS` in `dungeon_bot.gd`). `--seed=` fixes their choices; a duel still differs a little from
run to run, because it is played by the frame (`--tick` fights on the tick clock: repeatable, not quite the live rules).

| | perfect | good | average | new |
|---|---|---|---|---|
| foe's blows not answered | 0 | 12% | 25% | 45% |
| answers late by (no `in`) / spread | 0 / 0 | 60 / 45 ms | 120 / 80 ms | 200 / 130 ms |
| answers not given | 0 | 3% | 8% | 18% |
| wrong answer in a puzzle's first try (each failed try: x0.4) | 0 | 12% | 30% | 55% |
| looks at a new room / thinks at a piece (+-40%) | 0 | 3 / 3 s | 6 / 8 s | 10 / 15 s |
| side ways and vaults | yes | yes | yes | no |

These numbers are assumptions until people's logs are beside them: when a person's row and `average` part, change `MODELS`
first, the hall second. `--hall-level=<n>` (`own`: the hall's) gives the hero the skills and gear of that level.

**Reading.** `perfect` proves the hall can be done and shows the least time. `average` carries the verdict, unless a person's
log is there. `new` shows the worst case. A cell is median / worst.

| Verdict | Means | Turn |
|---|---|---|
| Room SHORT / LONG | under 1 or over 3 minutes | what it names: the room's pieces with their data, its foes. A robot knows the way, so believe LONG and check SHORT with a person |
| Room DEADLY | a fight lost in most runs | the foe's `hp` or `dmg`, or the law |
| Room SLIPPERY | three falls or more | the beam's width, the gap, the drift |
| Floor THIRSTY | more than one flask | the foes' `dmg`, or the hall's `fall_hurt` |
| Piece TOO HARD / TOO EASY | first try more than 15 points off 70% (taught) or 40% (twist) | the data named. If the margins sit inside the window and it still fails, it is the count or the order; if they are spread past it, the window |

One change at a time, then the same seeds again. Under five runs a pass rate is a hint only.

**What a piece must do for this**

- Say how it went: `HALL piece=<id> type=<t> key=value ...`, no spaces in a value. Every numeric key gets a median and a range
  (`ms=40,-12` is two readings); the words of `why`, `result`, `grade` and `src` are counted; `try`, `tries`, `ok`, `first`, `press`, `n`
  and `at` are only for reading. Use `margin=<ms>` (+ early, - late)
  and `window=<ms>` for anything timed.
- Give the robot the moment: a timed `swipe`, `mash` or `jump` hint takes `"in": <seconds to the best moment>` from the start of
  the tell, so that players can be early as well as late. Without it an answer is only late, and `swipe` counts as a puzzle's.
- A piece that gives the robot's answers itself asks the player: `dg.bot.hand(self, <seconds before the blow it would answer>, <number of the blow in this try>)`
  (`-INF`: no answer), and `dg.bot.errs(self)` for whether this try holds a wrong one. A piece that does neither plays
  as `perfect` whatever the player, and its rows then say nothing about difficulty.
- A swipe that is one of a puzzle's strokes, not an answer to a blow, says `"puzzle": true` (given at the player's pace). A `go` that
  must follow a room's `nav` points says `"nav": true`. Presses a second: `dg.bot.mash_time(self)`; leaning on a beam: `dg.bot.slack()`.
- For a puzzle solved by `go` or `use`, add `"wrong": {another hint}`: what a wrong guess would do.
- Count time in `tick(delta)` only. Real time (`Time.get_ticks_msec`, tweens, timers) runs at another speed under the robot.
- In the data: `"role": "taught" | "twist" | "test" | "free"` (else the first of its type is the taught one and the last the
  twist), and `"side": true` for a side way.

**A person's run.** COPY RUN LOG on the hall's map (M) copies the run going on and the last ten clears; the same words stand
on the land for 25 seconds after a clear. Save the text to a file, then `node tools/dungeon_log.js --paste run.txt --raw
logs/halls/<date>-<hall>.json` puts it beside the robots. Margins are not in it: they are only printed to the console.

**Can the timing be trusted?** Between fights the hall's clock runs in steps of 0.05 s, so a margin is good to 50 ms at any
`--time-scale`. A fight is played by the frame, so there the robot slows the game until a frame is at most 0.08 s of it (never
below half speed). The table's last line counts the blows that landed in a longer frame.

### Who owns what next

| Lane | Files | Asks before touching |
|---|---|---|
| Pieces, movement | new `dungeon_piece_*.gd` (balance log, falling floor, raft, wind) | `dungeon.gd`, `dungeon_plan.gd` |
| Pieces, combat and laws | new `dungeon_piece_*.gd` (sign lock, deflect, lantern, bell, gate), `duel_laws.gd` | `duel*.gd` beyond one-line hooks |
| Content | `dungeons.json`, `dungeon_build.gd`, `dungeon_gate.gd` | the piece interface |
| Robot and logs | `dungeon_bot.gd`, `dungeon_log.gd`, `tools/dungeon_log.js`, hall scenarios, the record's copy-out | `dungeon_save.gd` shapes |

Each lane proves its pieces in a hall of its own (`test_<lane>`) and leaves `test_hall` as it is. The pack and
`index.html` conflict on every merge: take either side and run `python3 tools/build.py`.

### Look and content

**Files.** `dungeon_look.gd` is the mesher (boxes, strokes, turned shapes, glows, mist and water gathered into one mesh each)
and the hall shaders; `dungeon_dress.gd` is what is built with it (floors, walls, screens, scrolls, lanterns, charms) and
the kits; `dungeon_build.gd` puts a floor together and stays the only one a piece talks to. A floor's fixed parts are
about five draws; the rest is entities, doors and foes.

**Kits.** A hall's `theme` is `{"kit": "water" | "vault" | "paper" | "moor", "wall": 4.5}` (none: `plain`); any colour of the kit may be named
beside it to change it. `water` is wet boards, vermilion rails and moonlight; `vault` is masonry, brown timber and hanging
lanterns; `paper` is mats and lit screens. Jade is kept for magic: seals, charms, pieces that wait to be used.

| Key | On | Does |
|---|---|---|
| `water` | room | A sheet of water this many metres above the floor |
| `moon` | room | `[dx, dz, radius]`: a hole in the roof and its shaft of light |
| `pines` | room | `[[dx, dz, yaw, size]]`: pines growing out of a wall |
| `open` | room | No beams or hanging things overhead |
| `dark` | room | No pools of light, dim colours. The look of the Dark law, not the law |
| `look` | strip | `log`, `deck`, `plank`, `tatami`, `stone`, a colour of the theme, or `none` when a piece draws that surface itself |
| `look: "gate"` | door | A lattice drawn upward, not two sliding leaves with a seal |

**Light.** The cel look has no lamps: amber pools are worked out in the hall shader, 20 a floor (9 on the phone tier). A
piece that lights or puts out a lantern calls `dg.build.pool(key, at, reach, color)` and `dg.build.unpool(key)`. Lamp stands
are at most 8 a floor. `dg.build.mat("seal" | "light" | "moon")` glow; every other name is a colour of the theme.

**Pictures.** `--hall-cam=x,y,z,yaw,pitch` holds the camera; `--hall-floor=2 --hall-room=<id>` begins in a room; `--hall-trace` prints place, speed and the camera's pitch four times a second; `--hall-gates` also prints a `GATES` line for each entrance
(biome, distance to road and water, how level, nearest solid thing and nearest foe's home).
The floor plans are dropped from memory once the entrances stand (0.6 MB the phone tier does not have to spare).

**The halls.**

Each door asks for skills (`needs`), and each hall has a theme, gear and drops of its own: `docs/GEAR_EFFECTS.md`.

| Hall | Entrance x, z | Level, par | Door asks | Boss (`foes.json`) | Reward |
|---|---|---|---|---|---|
| `still_water` | 72, 15: the meadow by the river | 4, 24 min | Blade 4, Agility 3 | `heron`, fought on a beam | `heron_blade`, 150 garlic |
| `root_court` | -38, 134: the marsh | 7, 18 min | Blade 7, Agility 6 | `shears` | `pine_shears`, 230 garlic |
| `lantern_vault` | -108, -20: the forest | 10, 27 min | Blade 10, Guard 10 | `wickkeeper`, a caster in a dark room | `wickkeepers_hood`, 320 garlic |
| `hollow_drum` | 150, -78: the quarry | 13, 20 min | Blade 13, Guard 13 | `thunderhide` | `thunder_mallet`, 480 garlic |
| `paper_keep` | 147, -139: the ruins | 16, 25 min | Blade 16, Guard 14 | `unwritten`, fast twin blades | `unwritten_pair`, 650 garlic |
| `twelve` | 3.5, 4.5 from the middle of the place `apostles` | 20, 24 min | Blade 20, Guard 18, Agility 10 | `thirteenth`, three laws | `cairn_plate`, 900 garlic |
| `glass_kiln` | -33, -160: by the Glass Fields | 24, 22 min | Blade 24, Guard 20, Agility 16 | `glassblower` | `kiln_edge`, 1200 garlic |
| `noodle_house` | 12, 40: Ballusbag's square | 28, 22 min | Blade 28, Guard 24, Agility 20 | `dashi` | 1500 garlic |

A hall's boss has `"when": ["hall:<id>"]`, which is never true on the land, so it stands only in its hall. Give it
`"rank": "guardian"` there: without a rank a boss on a beam is beaten by its first broken guard.

**Laid out.** One idea a hall: Still Water balance (logs, beams, counterweights, wind), the Lantern Vault light and bolts
(targets, lantern lines, dark), the Paper Keep reading (signs, bell order, torn floors). A hall teaches it, tests it, twists
it with a second verb or a law, and the boss's room is the last use of it. What fails costs something (a fight below, a
`sleeper` woken, a relit flame) and never sends the hero back to the door. `gather` pieces are side ways only. A sign whose
`clue` is a foe that is already beaten shows its order faintly after two failed tries, so the door can always be opened.

**Rows of a foe** may carry `"role": "striker" | "archer" | "healer" | "hexer"`; nothing in the halls reads it yet, it is for group fights.

**Draws.** Figures and fittings further than `SEEN` (`dungeon.gd`), or behind a shut door of another room, are not drawn; a
door with `"look": "gate"` is seen through for half as far. A new foe is some 15 draws in every room that sees it.

**From the logs: out of date.** These tables are from before the halls were made long (PR 155) and before the four newer halls; the
later logs of 23 Dec (16:50 to 22:00 UTC) were made in hall gear, which is too kind. Log again before tuning. As they were (23 Dec 2026, after the halls were made wide and the hero ran; 3 seeds each, level of the hall; the tables are
`2026-12-23-wide-<hall>.md` in the project's `dungeons/logs/`, the narrow halls' `2026-12-23-<hall>.md`). Median time. All were cleared; one fight was lost (the new player, once in a run of the Lantern Vault).

| Hall | perfect (1 run) | average | new | average: falls, failed tries, flasks (median) | boss room, average | average's first tries, taught / test / twist |
|---|---|---|---|---|---|---|
| `still_water` | 4:55 | 9:50 | 14:04 | 2, 2, 0 | 1:07, then 1:15 (1:53 with a fall) | 100% / 80% / 67% |
| `lantern_vault` | 5:57 | 10:56 | 14:29 | 1, 7, 0 | 2:05 | 67% / 60% / 50% |
| `paper_keep` | 3:29 | 8:50 | 11:39 | 1, 4, 1 | 1:29 | 78% / 72% / 56% |
| `twelve` | 3:54 | 7:23 | 9:42 | 0, 3, 0 | 1:31 | none taught; its nine 71% |

`new` in the Paper Keep and the Twelve is from before the last turns (paper that holds 0.03 to 0.04 s longer, the Unwritten's health 3.6 to 4.1).
The Heron's room: "then" is after its `guard` went from 3.2 to 4.4 (three runs of floor 3 alone). More health hardly lengthens a boss whose guard is broken; `guard` does, a little.
Three runs a cell: a rate is a hint. For signs, lanterns and bells it is close to what `MODELS` assumes, not a finding. Robots do
not look for the way, so a person's time is expected at about twice theirs: check it with a copied log. Every hall is still shorter than
the 15 to 25 minutes wanted, and most rooms under a minute, for a robot: running eats what the longer ways add.

Most draws on a floor, 29 Dec 2026, on the desktop tier with everyone who lives there: Still Water 164, 165, 159; Old Pine 185, 159, 157;
Lantern Vault 143, 155, 150; Hollow Drum 118, 143, 165; Paper Keep 142, 163 to 183, 157; The Twelve Below 130, 148, 177, 115; Glass Kiln 140, 147, 158.
Before the halls were long, floors 1, 2, 3: Still Water 126, 145, 113 (Safe 123, 118, 101); Lantern Vault 131, 134, 137 (Safe 88, 99, 104); Paper
Keep 150, 137, 146 (Safe 99, 105, 99); The Twelve Below 123, 135, 73 (Safe 90, 79, 73). The aim is 150; the check fails above 200.

### Modelled pieces

The laptop's hall pieces (`docs/art-to-3d/modular/oni/hall_*.glb`: flat colours, no bones) stand for the built ones on Full; the Safe tier
keeps the built ones. In: log, doors (the right leaf is the left one turned round) and seal, hung gate, counterweight, lever, plate, chest, lantern posts and their
light, the stone lamp stands, bells, gong and frame, both statues. Colours come from the hall: `Dress.tint()` gives each of the laptop's colour names one of the
theme's. Not in: `hall_log_post`, `hall_log_weight` (17 KB packed for shapes that are already read well), `hall_lantern_post_lit` (the same post, wider), solid
doors for the kits of stone (the model is a paper one, so `vault` and `moor` keep the built leaves).

A `.glb` needs no editor: put it in `game/halls/` and it goes into the halls' pack. `Mesher.model(file, xf)`
(`dungeon_look.gd`) reads it once with `GLTFDocument` and writes its triangles into the floor's one mesh, with the ink
line, so it costs no draw and no material. If the file is missing it returns false and the built shape is used.

For each next piece:

1. Copy the `.glb` to `game/halls/`. Check its middle, which way it faces and its size: a step, post or plate must stay the
   size the plan says (heights and walls are `dungeon_plan.gd`'s, never the model's).
2. If it never moves (posts, frames, statues' bodies, a gate's jambs): in the function of `dungeon_dress.gd` that builds it, first
   `if models and l.model("hall_...", xf): return`.
3. `dg.build.models(node, [[file, transform], ...])` makes them one mesh under a node and says false when the caller must build its boxes; `dg.build.shape(file)` is a bare
   mesh for a part whose material is swapped (an eye, a gong, a flame). If it moves or lights up (gong, bell, lever arm, door leaves, chest lid, counterweight, a statue's sword and eye): make it
   where the entity's node is made, with a Mesher of its own, so that it stays one mesh and one draw as now. The part that
   moves is a file of its own; its middle must be the hinge. Pieces with glowing parts keep the built glow over the model.
4. Look at it with `--hall-cam`, then compare `HALL SUM draws=` on Full and Safe with before, and run `hall-pack` for the size.

### Sound

What a hall plays is the duel's own (`game/audio/sfx/`), and four of its own in `game/halls/sfx/` (`tools/audio/hall_sfx.py`, no editor needed).

| Piece | It begins | It goes well | It fails |
|---|---|---|---|
| any | | `seal_break` when solved, then `door` | |
| log | `tell`, `ting` in the window, `log_creak` as it tips | the parry's clash, `clang` for a plain one | `break`; then `splash` in water, `land_heavy` on a floor |
| wind | `tell`, `ting`, `whoosh` | the parry's clash | the block's thud, then the fall |
| paper floor | `paper_tear`, small, under the foot | | `paper_tear` full, `break` when it takes the hero |
| counterweight | the clash; `ting` at the bottom of the swing; `clang` at each press | the heavy clash | `slam` |
| sign | | a cut for each stroke | a foe's block |
| bolt | the bow's `tell`, `ting` | clash; `bell` from a gong | the blow on the hero |
| lantern | `spell_fire` | `spell_fire`, higher | `spell_hush` |
| lever, plate | `block`, `slam`, low | | |

Beams, decks and paper floors have wooden steps, also over water; stone and wet floors have stone ones.

### Movement pieces

Built and proved in `test_move` (four floors; `node tools/check.js hall-move`). `dungeon_crossing.gd` is what they share: where
the hero is on a stretch, tries, windows, the look of a gust, the tuning lines, the robot's hands. `dungeon_tell.gd` draws
the tell. The windows are the duel's (`Tune.READ`, by the hall's `level`), +0.6% an Agility level, and wider on a touch screen.
`"calm": true` (any of the three): once crossed it does nothing more, for a chamber the hero walks back out of. A crossing gives 60 Agility the first time (`xp`) and 8 after, before the game's xp rate.

**`balance`**: a beam over a drop. `pos` is anywhere on the beam; all beam strips of the room in that line are one crossing, so
a broken beam (gap to 1.8 m) has a jump in it (SPACE, a tap). Forward walks; sideways, or a swipe against the push, answers.

| Param | Default | |
|---|---|---|
| `gusts` | 2 | In a crossing walked without a stop; they go on while the hero is out there. 0 for none |
| `pattern`, `seed` | from `seed` 1 | Answers in order, `"LRR"`, as seen looking ahead (-z or +x). `seed` also sets the drift |
| `tell` | 1.15 | Seconds a gust gathers. At most 0.6 of it is window |
| `window` | 0.3 x the hall's ease | Seconds (0.48 at an early hall); the perfect part is the duel's 0.11 x the ease |
| `drift` | 0.3 | Worst tilt a second from walking (1 is a fall); -1% an Agility level |
| `tip` | 0.65 | What an unanswered blow adds; each one unanswered makes the next 40% harder until one is answered |
| `pace` | 0.5 | Share of the walk |
| `weights` | none | `[{"at": 0.3, "period": 3.0, "phase": 0}]`: pendulums, no arrow. Parried, one swings back |

Perfect: level again. Plain: 25% of `tip`. A lean already held: 50%. Within 0.15 s after: half is saved. Wrong swipe: 120%.
Standing still settles the bar slowly. Keep 5 m of beam before the first weight.

**`falling_floor`**: paper panels. `pos` is the near ledge (the robot starts there); the room is `floor: false` with ledges as strips.

| Param | Default | |
|---|---|---|
| `rect` | needed | The whole floor, absolute |
| `map` | needed | Rows, the first at low z: `#` paper, `x` old paper (0.8 of the time), `=` timber, `.` hole |
| `tear` | 0.75 | Seconds from the first step, +0.6% an Agility level. Below panel length / 5.5 the floor must be run; keep `tear` over panel length / 9.5 by a tenth, and `x` panels off the only line |

It is laid again on leaving the room, or 3 s after the hero is off it.

**`gather`**: the skill side way. Never on the only way.

| Param | Default | |
|---|---|---|
| `kind` | needed | `mine`, `chop`, `fish`, `forge` |
| `level` | 1 | Shown on the prompt when too high for the hero ("MINING 12") |
| `work` | 4 | Strokes; one pressed as the ring closes (0.24 s before to 0.1 after) never fails and counts two |
| `link` | none | The wall or roots stand in that link's doorway. Its door still needs `"opens_on": ["piece:<id>"]` |
| `needs` | none | Facts first: forge's halves, `["chest:half_a", "piece:sump"]` |
| `xp` | the land's for that level | For each stroke that counts |

**`wind`**: a walkway of strips, `"rail": true` where it has rails (the piece draws them). SPACE or E held, or a thumb held on the
right half, stands fast; begun within 0.2 s of the blow it is a perfect block and the hero walks through.

| Param | Default | |
|---|---|---|
| `rect` | needed | The walkway, absolute. 3 m wide teaches, 2.4 m tests |
| `pattern` | `"L"` | Sides it blows from |
| `every`, `tell`, `blow` | 2.8, 1.1, 0.7 | Seconds. The first lands 1.6 s after the hero steps on |
| `push`, `pace` | 0.9, 0.65 | Shares of the walk |
| `posts` | none | `[dx, dz]` from the middle: shelter within 0.8 m along the way |

**Lines**, each `HALL piece=<id> type=<t> ...`: `begin try=n`; `gust=n grade=<g> left_ms=<ms before the blow, - after>`; `result=crossed|fell|back
tries= first=0|1 t= gusts= perfect= ok= held= late= miss= wrong= margins=<grade:ms,...>` and the numbers in force; a gather prints `result=solved`.

**The robot's hand**: with no `--answer=` the robot answers as its player does (`dg.bot.hand`). `--answer=<mode>[,<mode>...]`, one per try of a piece, the last for the rest: `perfect`, `ok`, `late`,
`miss`, `wrong`, or `mix` (seeded human error). The piece answers for the robot itself, whatever it is walking to.
### Combat pieces and laws

All proved in `test_combat` (seven floors: signs, twice; bolts; lanterns and elements; gates; bells; laws). Places are `[dx, dz]` from the
room's centre. The pieces share `dungeon_piece_verb.gd`: windows are the duel's, worked out from `Tune.READ` as
`duel.gd _tune_reading` does it, with the hall's `level` as the foe's. A default marked * is a duel's number, read and not copied.

| Piece | Verb | Data (default) |
|---|---|---|
| `sign_lock` | the four swipes | `order` "LRUD", `clue` (`shown`, `lanterns`, `statues`, `foe`), `lanterns` / `statues` (places; lanterns in the order they gutter, statues from left to right), `foe` (the guard's id; `order` is then its room's law `form`), `beat` (0.8 s), `tries` (3 wrong strokes, then the fact `ambush:<id>`, once). Stand it in the doorway, its face to +z |
| `deflect` | deflect | `spots`, `targets` (`[dx, dz, height 1.6]`), one for one; `look` (`gong`, `charm`), `order` (indices), `within` (0: no limit), `volley` (1 to 3 bolts, wound up as the land archer's combos*), `interval` (1.1 s), `dmg` (1, times a land archer's arrow*). Window, perfect window, touch bonus, slow motion*. Solid: not in the way to the door |
| `lantern` | element, carrying | `snuff` (a foe of stands: each time it breaks off it puts these and the room's lamps out), `dark` (places), `order` (indices), `burn` (6 s), `relight` (false: each lantern lit refills the flame), `keep` (true; false: a dead flame darkens all), `needs` (facts, e.g. `foe:<id>`: until they are on the lit lantern is shuttered, so a flame is never carried into a fight). A hit or a fall puts the flame out |
| `gate` | blade lock | `link` (whose door rises), `weight` (1), `rank` "guardian" (the pull grows, `lock_rage`*), `swing` (0; seconds of the weight's swing: taken inside the parry window it starts from `lock_perfect`*). `lock_start`, `lock_push`, `lock_drain`, `lock_time`*. Each drop takes 8% off the pull, to 60%. Lost: the fact `noise:<id>` |
| `bells` | execution, target switch | `order` (ids of 2 or 3 foes that join one duel), `rise` (0.4 of health). Lays the law `bell_order` on its room itself |
| `element` | the blade's element | `element`, `rect` (absolute): frost stills water, storm wakes an iron gate, grave parts a veil. Ember has the lantern line. Side ways only |
| `stones` | | `facts` (one a stone), `need` (what it says): a ring of standing stones round a well that lights one for each fact. Stairs, doors and chests count the same facts with `opens_on` and `count` |
| `sleeper` | | `foes` (ids, hidden), `wakes_on` (facts, any). The answer to `ambush:`, `noise:` |
| `shadow` | everything | `foe` (id). Its blows are the three cuts the player last made most often in a row on this floor; the favourite cut does 0.35 |

| Law | What it does (parameters) |
|---|---|
| `dark` | The HUD's tell is one thin line, the blade does not glow, the start of a blow is as loud as the ting (`depth` 0.55 of black) |
| `wind` | Of the guard's own recovery (`p_drain_rate`*) 0.7 blows away (`rate`), at all times but while blocking; never below 0.25 of it (`floor`) |
| `sealed` | Cuts without the `element` do 0.35 (`share`). An execution is not a cut |
| `quiet` | A blow that lands sets the fact `noise:<room>` (`noise` renames it), once a duel; a block costs no guard |
| `narrow` | `no_dodge` in other words |
| `form` | The foes know one combo: `order`, e.g. "LRUL" (D is a thrust), timed and weighed as their own longest. `ink`: "shown" writes it over the foe, the stroke it is making in red; "hidden" writes it before the stand only, and the HUD's tell is gone too |
| `stands` | For a guardian. Its health is in as many parts as `order` has rows, each a stand under its own laws (a name, a table, a list, `""` for none; `"unless": <fact>` leaves one out while the fact is on). A broken guard, or that part cut away, costs it a stand instead of opening it; only the last ends in an execution, so `exec_share` must be 1/`order` or more. `guard` (2: times its posture bar, what the length of the fight hangs on), `back` (metres it leaps away, the hero after it), `rest` (seconds: the fight stops, the hero is free to use the room, then it comes; `retreat` and `notice` on the foe), `say` (a line a turn). The stand reached is the fact `stand:<foe>:<n>`: a hero who falls comes back to it, one who loses starts again |
| `bell_order` | A foe finished before its turn rises once. Laid by `bells` |
| `shadow`, `echo` | Laid by the piece `shadow`; `echo` is silent and only listens |

**The tuning line**: `HALL piece=<id> type=<t> result=<r> tries=<wrong answers> first=<bool> t=<s from the first touch> key=value ... ms=<a,b>`.
`result` is `solved`, or a failure: `ambush`, `reset` (why: order, time), `out` (why: time, hit, order), `dropped`, `rose`; a sleeper
prints `woken`. `ms` for each piece: `deflect` ms to the blow at each swipe (less is later, below 0 is too late; `win` and
`perf` are the windows); `sign_lock` ms between strokes; `lantern` ms of flame left at each lantern; `gate` ms to the bottom of
the swing. `gate` also gives `rate` (presses a second), `held`, `low`, `close`.

`--hallmiss=<n>` makes the robot get each piece's first `n` answers wrong, to play the fail paths (`hall-combat` runs it with 3).

Draws: a floor's rooms are all drawn at once while in view, and each figure costs some 15 draws and more. Two or three of these
pieces, or two foes with one, a floor keep it under 200; the small shapes throw no shadow and are not drawn past 26 m for that.

Not built: elements on the bolts or bells, a dark room outside the duel (give the room `"lamps": []`).

### Side pieces of the first four halls: the wheel and the odd deeds

Each of the first four halls has one prayer wheel and one hidden room on its side ways. No way to a stair or a boss needs either.

**`wheel`** (`dungeon_piece_wheel.gd`; verb: the throw). Paper slats go round behind a low fence, out of the sword's reach.
On the marked stone (`pos`) SPACE, a tap or an up stroke throws a knife at whatever slat is behind the red mark. The painted
slats are struck in the order of their tallies and the next one burns. A miss sends the wheel round faster for a while.
**The knives are the hall's own**: a rack of practice knives stands at the stone, so nobody needs to own or spend one. Keep
about 6 m clear between stone and wheel, off the line between two doors.

| Data | Default | |
|---|---|---|
| `targets` | | `[[dx, dz]]`, where the wheel stands, 5 to 6 m from the stone |
| `spots` | | `[pos]` again: with `targets` it keeps the room's pillars off the line of the throw |
| `slats`, `order` | 8, none | how many go round; the painted ones by number, first to be struck first |
| `turn` | 0.12 | turns a second (2.4 times that for 2.4 s after a miss) |
| `window` | 0.32 | seconds either side of the mark; never more than the slat's own width, a little more on touch |
| `reverse` | false | it turns about at every hit |
| `reset` | false | a miss gives the struck slats back |
| `dart` | 0 | share of full health in the dart a miss sends back; deflected with an up stroke |
| `tries` | 0: never | misses until the fact `noise:<id>` (a `sleeper` wakes on it), once |
| `needs` | none | facts before it turns at all |

Tuning line: `result=solved` (`slats`, `marks`, `turn`, `win`) or `miss` (`why=gap|order|plain`). Every hit sends the event
`piece_step`, which the robot counts as getting on. `--hallmiss=<n>` throws the first n knives wrong. A chest or a door waits
on `piece:<id>`.

**`secret`** (`dungeon_piece_secret.gd`). A hidden link (`"link"`) that opens to a deed instead of a wall to cut. `deed`:
`still` (stand on that spot for `times` breaths), `rest` (rest at `shrine` `times` times running), `flame` (bring the flame of the
`lantern` piece `flame`; draws a cake), `burst` (run into the wall; draws a painted door, and the runner's own hole in it).
`says` are the hints on the way, `say` the line when it opens, `cold` what an unlit cake says. Only the `perfect` robot does
them; the others walk by, as most players will.

**`note`** (`dungeon_piece_note.gd`). Something to read: `lines` (each under 90 characters), `look` `stand` or `none`, and `props`,
plain boxes that dress the room for one mesh. It sets its fact without a sound, and is never needed.

| Hall | The wheel | The hidden room, and the deed |
|---|---|---|
| Still Water, floor 1 | The Slipway: 6 slats, 2 marks | The Heron's Lost Property: stand five breaths on the first log of The Weir |
| Lantern Vault, floor 1 | the gong room: 8 slats, 3 marks, turns about | The Surprise: light the cake in the range with the ember's flame |
| Paper Keep, floor 1 | the desk room: the same, quicker, and darts come back | The Doors That Did Not Work: run into the painted door in the ropes' room |
| The Twelve, floors 2 and 1 | the counterweight room: 10 slats, 4 marks, a miss begins again, three wake the sleeper | The Night Watch's Bed: rest three times running at floor 1's shrine |

**The veiled wheel** (`veil: true`). A paper veil hangs at the red mark and hides the tallies there, and no slat is lit: the hero reads
the tallies as the slats come round the side and counts the right one in. The red bands of a painted slat show over and under the veil,
so painted is known from plain. One stands in the Paper Keep's Inkwell (floor 3, `pk3_prayer`, four marks of eight, chest `pk3_tips`);
`tl_one` in the test hall wears one too.

Proved in `test_wheel` (`node tools/check.js hall-wheel`): both wheels, a note and a painted door, then again with misses, the
dart and the sleeper.

## Court of the Old Pine

`root_court`, level 7, under the marsh: its door stands at (-38, 134) in Mirefen, east of the Mire shrine. The door asks for
Blade 7 and Agility 6. Kit `pine` (dark timber, pine-green plaster, moss; jade only as spirit light). The reward is garlic
alone until the gear lane gives the hall its set. A working name, as the others are.

**The idea**: the hall is alive and mends. Its puzzle is a guard to break and a finishing stroke, its law is a foe that heals
when it is left in peace, and its boss is fed by two roots that the player cuts between his stands.

| Floor | Rooms | West wing | East wing | Gatekeeper |
|---|---|---|---|---|
| 1 The Moss Stair | 9 | the seed room's pair, then **the twin roots** (a pair of knots), the lever | a counterweight gate, the nursery bed with a knot on its chest | The Moss Reeve |
| 2 The Potting Floor | 11 | grafters under `regrow`, a balance log over the root bog, **the binding root** (a hard knot that is the wing's bar) | **the brier root** (two careless cuts wake the row), a windy trellis, a pack under `regrow` | The Graft Warden, under `regrow` |
| 3 The Last Lantern | 9 | a pack under `regrow`, **the elder twins** (a pair that knits fast, with a hound hunting among them), the lever | the great bucket (a swinging counterweight), the hothouse | The Head Pruner, then **Grandfather Shears** |

Each floor has a hub with a shrine, two wings that each give one of the two bars of the way on, a side vault behind a gather
piece (chop 5, mine 5, fish 6) and a shortcut back from the far end of each wing. Geometry is Still Water's (rooms 24 to 28
wide, links 6, walls 10.5, the boss's room 36 square under 14 m), so the robot's ways and the camera are the proved ones.

**Grandfather Shears** (a `brute` as guardian, a name for now) keeps three stands (`stands`, `rest` 14). The second and third
are fought under `regrow` unless the taproot of that stand has been cut (`"unless": "piece:rc3_tapa"`, `rc3_tapb`): the
taproots are two knots at the sides of his room that can be cut once his first stand is broken, in the rests.

### The piece `knot` (verbs: breaking a guard, the execution)

`dungeon_piece_knot.gd`. The hero takes a stance before it (CUT). It shows the side it lies open on as a brush stroke and turns
it; a cut from that side takes `bite` off its guard, a cut from another gives `bite` back and counts as a wrong answer. It
mends at a foe's own recovery (`Tune.B1.drain_rate`, read and not copied) times `mend`, `hold` seconds after the last cut that
told, whether it is held or not. Broken, it shows one red stroke for the execution's window (`Tune.B1.exec_window`): landed,
it is cut through; wrong or late, it knits back to `Tune.B1.exec_miss_posture` of its guard.

| Data (default) | |
|---|---|
| `guard` (60) | the size of its guard; a lesser foe's is 100 |
| `bite` (12) | what a cut from the open side takes |
| `mend` (1) | times a foe's recovery, 5 a second: 1.5 and more makes a slow hand lose ground |
| `hold` (0.6) | seconds before it mends again |
| `sides` ("LRUD") | the sides in turn; "?" for any, never the same twice |
| `open` (1.3) | seconds a side stays open |
| `finish` ("D"), `window` (1) | the finishing stroke, and times the execution's window |
| `pair`, `within` (6) | another knot: neither is cut for good until both are down within so many seconds; the first knits back (`result=reset why=time`) |
| `needs` | facts before it can be cut (a guard's `foe:<id>`, a boss's `stand:<foe>:<n>`) |
| `tries` (0: never) | wrong cuts and missed finishes until the fact `ambush:<id>`, once (a `sleeper` wakes on it) |

It is solid until cut. A door or a chest waits on `piece:<id>`. Its tuning line: `result=solved` (`guard`, `mend`), `knit`
(`why=stroke|late`), `reset`, `ambush`; `ms` is the time between cuts. `--hallmiss=<n>` makes the robot's first n cuts at each
knot wrong ones. Lesson: "It guards like a living thing. Break the guard, then finish it, as you would a foe."

### The law `regrow`

`{"law": "regrow", "rate": 0.012, "after": 3}`. A foe whose guard and health have taken nothing for `after` seconds mends
`rate` of its full health a second, up to all of it (in a `stands` fight, up to what it had as the stand began). A parry, a cut
and a chill all count; nothing mends while it lies open. It reports `duel_mend` once each time the mending starts. No new
hook in the duel: it is `tick` alone. It is the first of the hall's laws of return.

Proved in `test_pine` (`node tools/check.js hall-pine`): a knot, a pair, a kept knot, a loud one and its sleeper, a foe that
mends; then again with wrong cuts first.

## The Hollow Drum

`hollow_drum`, level 13, under the Delf's side of the river (its gate at 150, -78; the door asks Blade 13 and Guard 13). The
hall of the parry as rhythm: war drums that are met beat for beat, and fights that a drum keeps. Kit `drum` (red lacquer,
brass, indigo plaster). The average robot clears it in about 13 minutes (792 s, 21 failed tries, no duel lost), the perfect one in 6; `par` is 1200.

Three floors, each on a plan of its own (10, 11 and 10 rooms; `tools/halls/hollow_drum_gen.py` writes all three, so a
plan can be changed there):

| Floor | Plan | What is there |
|---|---|---|
| 1 The Drum Yard | an entry hall, then a dojo court: two stepped terraces (1.2 m, the shrine on one, a chest on the other) either side of the ramp up to the stair; a wing to each side (10 rooms) | entry: **the door drums** (the plain phrase, the lesson). West, a loop that comes back into the yard: **drums twice over, quicker** in the long Stick Loft (the skill vault off it), a gong to ring with a turned bolt in the Gong Court, **call-and-answer drums** in the Answering Room, whose bar is the shortcut. East: a pair fought to the beat on the Marching Floor, then a bearer over a chest and a slinger in two side rooms. The Tally Drummer (elite, to the beat) keeps the stair, 1.2 m above the yard |
| 2 The Ring | eight rooms in a ring about **the drum pit**, whose stepped drumhead holds the stair | west way round: two under bells, **drums whose misses wake a sleeper**, the counterweight shutter; east way round: **echo drums**, a pair with a healer to the beat, a dark room where only the beat is left. Both ways meet in the north gallery. The pit's door in the hub is a **sign door with blank charms: its order is the phrase of the echo drums next door** (`clue: "drum"`, nothing drawn; a solved echo drum plays its call again for LISTEN). Cut, it also opens the pit's north door, the short way back to the shrine. The Second Stick (elite, no dodge, quicker beat) stands on the drumhead; the stair also waits for the two bars (the shutter, the hand in the dark). **Secret**: dusty drums in the north gallery (the sign backwards) open The Maker's Bench |
| 3 The Processional | an avenue of three great rooms running north and climbing (1.2 m a ramp) to the boss's loft, a chapel to either side of the first two | first room: the Hide Keeper (elite, to the beat) holds the avenue; west chapels: **the long roll** (six beats, twice, quicker), then a gong; east chapels: **memory drums** (five), then a sworn fight. Each far chapel has a barred door back into the avenue (the short way). Second room: three under bells to the beat; its far door wants the bells, the gong and the oath. Third: **the last bar** (eight beats at 0.66 s, not written up), then Old Thunderhide, 2.4 m above the hub |

Old Thunderhide keeps `stands`: three stands, each under `tempo` with a quicker drum (1.0, 0.8, 0.62 s).

**Sound.** `taiko` (a deep drum: a body that falls from 150 to 80 Hz, two overtones, a skin slap; 0.9 s) and `drum_rim` (a dry knock on the
rim, for a beat not met) are made in code by `tools/audio/hall_sfx.py` into `game/halls/sfx/`, so they ride in the halls' pack and the
core pack is unchanged. The piece makes them known to `Sfx` itself (`dungeon_piece_drum.gd drum_sound`); the four sides are four
pitches of the one drum, and `tempo`'s beat in a duel is the same drum, low. Without the files a heavy landing stands in, as before.
Measured, not heard: nobody has listened to them.

### The piece `drum` (`dungeon_piece_drum.gd`; verb: parry)

Four drums round a mark. On the mark the hero takes them up; each beat is a tell from its side, met with that swipe inside
the parry window for a windup of one beat (`windows()`, so the duel's own). A beat missed, early or from the wrong side lands
and the phrase begins again from its first bar. Stand it with open floor on its +z side, clear of the line between two doors.

| Data | Default | |
|---|---|---|
| `phrase` | "LRU" | the beats, of L R U D |
| `beat` | 0.9 | seconds from beat to beat |
| `bars`, `tempo_up` | 1, 0 | times the phrase is met in a row; the share each later bar is quicker |
| `echo` | false | call and answer: played through once with nothing asked, then given back in time with no side shown |
| `shown` | true | false: the phrase is not written on the HUD, only the tells show |
| `dmg` | 0.04 | share of full health a landed beat takes |
| `tries` | 3 | misses until the fact `noise:<id>` (a `sleeper` wakes on it), once |

Tuning line: `result=solved` or `reset` (`why=late|early|wrong`, `at` the beat, `bar`); `ms` is the time left to the beat at
each answer. `--hallmiss=<n>` plays a wrong side, a missed beat and an early answer.

### The law `tempo`

`{"law": "tempo", "beat": 1.0}`: a drum beats every `beat` seconds (a ring that closes on it at the foot of the screen). The
wait before a foe's combo is drawn out to the next beat, so its blows begin on one. A cut within `share` (0.25) of a beat
either side of one does `gain` (1.25) times its damage, any other `loss` (0.8). It uses the hooks there are (`value("cut")`
and `tick`); nothing in `duel.gd` changed. Not in fights against a group's conductor or another player.

Proved in `test_drum`; check `node tools/check.js hall-drum`.

## The Glass Kiln

`glass_kiln`, level 24, under the Glass Fields; its door stands at (-33, -160), east of the place `glass` and outside its ring, where Big Gaz
waits in Act 3. The door asks for Blade 24, Guard 20 and Agility 16; blows in it are `ember`. Kit `glass` (`dungeon_dress.gd KITS`): sooty kiln
brick, panes of pale blue-green glass and of kiln amber in the walls. Its verb is the **dodge**, which no other hall's piece asks for. Gear,
drops, outfits and a rumour quest are the gear thread's; the reward is garlic only until it has a set.

| Floor | Rooms | What is there |
|---|---|---|
| 1 The Cooling Sheds | 11 | West: a pair to beat, **The First Pipes** (one wide slow band: the lesson), a chest on the tally shelf; then north and back east: a pair at the Pot Stacks under `brittle`, **The Rack Pipes** (two pulses) with The Wheel Minder waiting past them, who hunts, and the yard's lever at the Kick Wheel, whose south door is the short way back (barred from the far side). East: a lantern line, a pair at the Long Bench under `brittle`. North: The Gaffer (elite) keeps the stair. South: a vault behind set slag (Mining 12) |
| 2 The Blowing Floor | 13 | West: a sign lock, **The Long Pipes** (a pulse of four bands, a rest, then a wave of five that runs at the hero), The Crown Spinner under `brittle`; then north and back east: a pair at the Cane Racks, **The Gong Pipes** (a wide gallery; the statue and its gong stand on the plain floor in its middle, so the bolt is turned between two crossings), the Lehr with the second bar, the short way back, and a door nobody uses (a sign lock read off four glass men, `secret`) to **The Master's Colours**, the hall's secret room. East: a gong to deflect a bolt onto, **The Pipe Walk** (two pulses with a lever on the plain floor between them), a pair. North: The Journeyman (elite). South: a vault behind stacked kiln wood (Woodcutting 12) |
| 3 The Kiln | 14 | West: a pair in the dark, **The Quick Pipes** (a wave of six), a chest at the Flue Foot; then north and back east: **The Flue** (a wave of four) and straight after it **The Pit Walk**, a paper floor over the Kiln Pit (the under-floor: The Pit Stoker hunts there, a chest, a ramp back to the near ledge), a pair at the Damper under `brittle` with the damper's lever, the short way back. East: **The Pilot Lights**, a lantern line of two whose flame is carried through one band of glass (a sheet that lands puts it out), a pair in the Slag Pit under `brittle`. North: **The Throat** (a gallery on the main way, pulsing every 1.1 s), The Annealer (elite), then The Glassblower. South: a vault behind hasty brickwork (Mining 12) |

Each floor is a hub with a shrine, two wings that hold the two bars of the north door, an elite before the stair, and one side vault. The west wing
goes out along the hub's line, turns north and comes back east in a second row of three rooms; the last of them opens a barred door (`room:<id>`) into
the wing's first room. The layout is written by `tools/halls/glass_kiln_gen.py`, which replaces the hall's rows where they stand.
`return`: `brittle`, `dark`, `oath`.

### The piece `shards`

A walkway cut into bands. The pipes at the walls of a band glow (a line grows across the floor from both walls), then loose a sheet of glass across
it. A press (SPACE, a click, a tap; the piece holds the input with `walk` on while the hero is among the bands) is the duel's dodge: a dash the way
the hands push (with none, the way the hero faces) for `Duel.DODGE_TIME`, safe for `Duel.DODGE_IFRAME` of it (Agility widens it as it does every window of the halls), paid for with the
duel's dodge charges (`Run.stats().dodge_max`, `dodge_regen`; the bar shows them). A sheet that finds the hero in its band outside a dodge takes
`dmg`, sets the hero down at the end they came in by and counts a failed try. Nobody runs or jumps among the glass (`pace`; give the room `no_jump`).
The room is the walkway: `"pillars": false`, and two metres of plain floor at each end of `rect`.

| Data | Default | |
|---|---|---|
| `rect` | | the gallery, absolute; it runs along its longer side |
| `lines` | | the middle of each band, metres from the low end (the west, or the north). No band, no glass: a gap is a rest, and there the hands are free (a lever can stand in one) |
| `thick` | 3.0 | a band's depth along the way |
| `period` | 1.2 | seconds between two sheets of a band |
| `stagger`, `pattern` | 0, none | band i looses `stagger` x `pattern[i]` (or x i) seconds after the first. None: the whole run pulses as one. `[0, 1, 2, ...]`: a wave; let it run at the hero, so that the band a dodge lands in has just loosed |
| `tell` | 0.7 | seconds of glow |
| `blow` | 0.12 | seconds a sheet is in the air; the window for the press is the safe time less this |
| `dmg` | 0.05 | share of full health |
| `pace` | 0.5 | share of the walk |
| `dash` | 3.4 | metres a dodge carries |
| `calm` | false | once crossed, spent (a dead-end wing the hero must come back through) |

At the defaults a band cannot be walked through between two of its sheets (3.0 m at 2.75 m/s is 1.09 s of a 1.2 s period), so it is the dodge that
is asked for and not patience; a wider, slower band (`thick` 7, `period` 2.4) teaches. With three charges and 0.6 back a second, about four dodges in
a row are to be had, then a rest: lay the gaps by that. Lines: `HALL piece=<id> type=shards gust=<n> grade=perfect|ok|hit left_ms=<ms the press came
before the sheet>` and `result=crossed|hit|back ... safe_ms= blow_ms= tell_ms= period_ms= bands=`. The robot stands at the edge of a band about to
loose, as a person would, and dodges at its player's moment; `--hallmiss=<n>` lets the first n sheets through. Proved in `test_glass`
(`node tools/check.js hall-glass`).

### The law `brittle`

Everything here is glass: every cut that lands does `cut` (1.4) times its harm, and every blow the hero takes `hurt` (1.4) times. Asked through
`value("cut")` and `value("hurt")` only; under `stands` the cut is still held to the stand's share.

## The Midnight Noodle House

`noodle_house`, level 28, a ninja clan's cellar kitchen under Ballusbag; its door is a trapdoor under a red gate in the town's square at (12, 40).
The door asks for Blade 28, Guard 24 and Agility 20; blows in it are `ember`. Kit `noodle` (`dungeon_dress.gd KITS`): cedar boards and counters,
indigo door curtains with the clan's brush ring, red paper lanterns, shelves of bowls, stockpots over their fires, noodles hung to dry, menu boards.
Floor 2 takes the tint `dine` (red lacquer) and floor 3 `cellar` (wet stone and green cloth). Its verb is the **held guard, let go**. The owner
asked on 28 Dec for places that may be "quite funny and slightly out of place as long as they look good": the hall is played straight, the names
and notes are not. Gear, drops and a rumour quest are the gear thread's; the reward is garlic only until it has a set.

| Floor | Rooms | What is there |
|---|---|---|
| 1 The Kitchen | 8 | The Back Door (shrine), The Prep Line, **The Pass** (the first ladle: two standing bowls), The Dish Pit and its washer, The Dry Store, a duel room named No Blades at the Counter, The Range with the sous-chef, and **Staff Only**: the secret room behind a sign lock, where the house cat sleeps on the rice sacks under a note (`nap`) |
| 2 The Dining Floor | 8 | The Coat Check, **The Slurping Gallery**, **The Conveyor** (a sliding row of three bowls), Table for One and its one regular, The Order Bell (bells), The Ticket Rail (a sign lock: the ticket is the order), The Serving Hatch (a bolt to turn onto a gong), The Top Table with the head waiter |
| 3 The Stock Cellar | 9 | The Cellar Steps, The Salt Store, **The Stock That Never Stops** (a balance log over the vat; the Stockpot is the floor under it), The Bone Room, **The Steam Hatch** (the blind ladle), **Last Orders** (blind and sliding together), The Noodle Loft, and The Great Pot, where Auntie Dashi waits |

Foes are the house's staff under their own names (Line Cook, Pot Boy, Noodle Puller, The Dishwasher, the Sous-Chef, the Head Waiter): existing
kinds and existing pieces, named by the row's `name`. The master is **Auntie Dashi, the Broth Master** (`foes.json` `dashi`, `like` the keeper;
figure in `models/mod_manifest.json` and `rig.json`): cook's blues, a white cap, a stockpot on a pole for a ladle. She fights in three stands.
The layout is written by `tools/halls/noodle_house_gen.py`, which replaces the hall's and `test_noodle`'s rows where they stand.
`return`: `steam`, `dark`, `oath`.

### The piece `pour` (`dungeon_piece_pour.gd`; verb: the held guard, let go)

A counter with a stockpot, a bamboo spout and a row of bowls. HOLD (SPACE, a held click, a held touch) and broth runs into the bowl under the
spout; LET GO as it comes to the brush line. The window is the duel's parry window for a blow as long as that bowl's fill. Short of the line the
bowl is tipped back; over it the broth scalds (`dmg`) and the bowl is poured again. Every bowl at its line solves it.

| Data | Default | |
|---|---|---|
| `bowls` | | `[[line, seconds], ...]`: where each bowl's line is (0.3 to 0.9 of the bowl) and how long the broth takes to reach it |
| `slide` | 0 | metres a second the bowls travel; a bowl is poured only under the spout, and one that passes unpoured comes round again as a miss |
| `blind` | false | lids and steam: the broth is not seen. It drips in counts (`tick` seconds, 0.3) and the slip by each bowl has a stroke for each drip |
| `dmg` | 0.03 | share of full health a scald takes |
| `tries` | 3 | scalds until `noise:<id>` is set, once |

The robot pours by `bot_hint`; `--hallmiss=N` runs the first N pours over. Log lines: `bowl` (with `grade` and the miss in ms), `short`, `spilt`
(`why`), `solved`. Lesson `pour`. Check: `hall-noodle` (the small hall `test_noodle`).

### The piece `nap`

The house cat on its sacks, and a note. Nothing is solved; LOOK reads the note, a second look the `stir` line. The robot leaves it be.

### The law `steam`

The pots boil over on a beat: every `every` seconds (9) steam hides the foe's tell for `long` seconds (2.4) and thins; a thin line of the tell
is left and the blade is still heard. A lid rattles `warn` seconds (1.0) before, and the word comes up. Blows, windows and damage are unchanged:
only what is seen. `duel_laws.gd` `LAWS.steam`, `steam_k()`.

**Who lives there** (the piece `dweller`, section "Dwellers"; rows in `tools/halls/noodle_house_gen.py`, one in each floor's first room):

| Who | Floor, room | Wants | Pays |
|---|---|---|---|
| Ogden Pibb, food inspector (GRADE PENDING) | 1, `nh1_rest` | the range bar of the Dish Pit pulled | 110 garlic |
| Dot Hargle, waiting for table nine | 2, `nh2_rest` | table nine's order cut on the Ticket Rail | 130 garlic, a flask |
| Wilf Tarn, carter (SIGN HERE) | 3, `nh3_rest` | the Bone Cracker beaten without a scratch | 170 garlic |

## Dwellers

Somebody who lives in the hall: the piece `dweller` (`game/scripts/dungeon_piece_dweller.gd`). It has a few lines of talk, asks one small thing and
pays for it once. It never fights and nothing needs it: a hall clears the same with every dweller left alone. Tone: ink, paper and lanterns, told
dry; somebody with an ordinary job in an odd place. Three to five lines before the ask, one or two while it waits, two after, every line under 90
letters (`content_lint.py` counts them).

Stand it at a wall, off the walking line, out of a boss's room and out of the way of beams and pendulums, in a room with draws to spare (a figure and
its things are about ten; a floor's limit is 200). Its things are one mesh and are solid. +z is its front, so `yaw` 90 looks along +x.

| Data | |
|---|---|
| `label`, `height` | the name over it (and in red on the slip), and how high |
| `figure`, `scale` | a figure of `rig.json` that has an outfit already (`npc_nan`, `keeper`); `cloth` and `trim` colour the plain figure |
| `things`, `wings`, `board` | what stands about it (`desk`, `forms`, `pipes`, `stall`, `lamp`, `books`, `tours`, `stage`); a moth's paper wings; the words on its sign, a short word or two a line |
| `lines`, `early` | what it says first; `early` follows the first line if the thing was done before it was asked |
| `ask` | `say`, and `kind`: `fact` (`facts`, any `count` of them; `spared:<foe>` is a foe let live), `unhurt` (`foe`: its fight won without a scratch; once that chance is gone, any fight of the floor), `quiet` (`room`: in at one side and out at another with no duel begun and nothing woken) |
| `wait`, `fail`, `mercy` | while it waits, in turn; instead of them once the ask went wrong; when no foe is left to be unhurt by |
| `after`, `idle`, `again` | the thanks (paid with the last line); every time after; the first line on a later visit, once the hall was cleared |
| `reward` | `gold`, `flask` (25 garlic each if the belt is full), `mats`, `forge` (`seed`, `level`, `name`, `opts`: one made weapon of `arms.gd` under a name of its own, given once). The fact `piece:<id>` comes with it, so a door can wait for a dweller (`opens_on`) |

Lines stand on the hall's paper slip (`dungeon_hud.gd` `lesson`, its third argument is who speaks), one at a time: a press of USE gives the next, and
they go on by themselves while the hero is near. None is said in a duel. What was asked and paid is kept with the floor.
`HALL dweller=<id> state=met|asked|done` is printed for the balance log (`from=save` after a reload).
The robot talks to each and comes back when it can be paid; `--hall-side=0` and the `new` robot walk past.
Proved in `test_dweller` (`node tools/check.js hall-dweller`): every kind of ask, a door that waits for one, all of them ignored, and a reload.

| Who | Hall, floor, room | Wants | Pays |
|---|---|---|---|
| Cuthbert Fenn, Pond Clerk (KOI TAX) | Still Water 1, `sw1_boat` | a fish landed at the grating in the Net Room | 40 garlic |
| Walt Spigot, plumber (DRAINS DONE) | Still Water 2, `sw2_quay` | the big lever of the west wing pulled | 30 garlic, a flask |
| Mabel Tallow, candle seller (CLOSING DOWN SALE) | Lantern Vault 1, `lv1_hall` | the lamps of the Three Wicks lit | 60 garlic, a flask |
| Sir Pipkin, moth-knight | Lantern Vault 2, `lv2_rest` | the Moth Keeper beaten without a scratch | 90 garlic |
| Miss Quillfeather, Head of Quiet (SHH) | Paper Keep 1, `pk1_fold` | the gallery crossed in silence | 120 garlic |
| Ambrose Tare (late), wages clerk (WAGES CLOSED) | Paper Keep 3, `pk3_rest` | the sign of the barred door cut | 150 garlic |
| Enid Cairn, tour guide (TOURS DAILY) | Twelve 1, `tw1_ring` | three of the four far chambers seen | 120 garlic, a flask |
| Desmond, the understudy (NOT TONIGHT) | Twelve 3, `tw2b_ring` | the Full Peal rung | 180 garlic |
| Nettie Scarrow, allotment holder (PLOT 44) | Old Pine 1, `rc1_gate` | the greedy root cut off her plot | 50 garlic |
| Bram Titch, bonsai judge (BEST IN SHOW) | Old Pine 2, `rc2_rest` | the Binder beaten without a scratch | 80 garlic, a flask |
| Hilda Rimmer, noise officer (KEEP IT DOWN) | Hollow Drum 1, `hd1_hub` | the gong of the court rung | 100 garlic |
| Little Tam, triangle player (BAR 4001) | Hollow Drum 3, `hd3_hub` | the Long Roll played through | 140 garlic, a flask |
| Orla Smeare, window cleaner (WINDOWS DONE) | Glass Kiln 1, `gk1_rest` | the cold lantern of the Lampworkers lit | 200 garlic |
| Percy Fettle, carrying a glass swan (FRAGILE) | Glass Kiln 3, `gk3_rest` | the Pit Stoker beaten without a knock | 260 garlic, a flask |
| Mrs Fettle, Percy's mother (BACK SOON) | Still Water 3, `sw3_rest` | an errand: Percy seen right in the Glass Kiln | 400 garlic, a flask, once |
| Edna Cairn, the guide's sister (NO TOURS) | Old Pine 3, `rc3_rest` | an errand: Enid's tour taken in the Twelve Below | 220 garlic, once |
| Alf Wend, postman (POST LATE) | Lantern Vault 3, `lv3_rest` | the post, 1: Sir Pipkin seen right, so he signs for his parcel | 260 garlic, once |
| Prudence Dockett, sorting clerk (SORTING OFFICE) | Paper Keep 2, `pk2_rest` | the post, 2: Alf's round finished | 320 garlic, a flask, once |
| The Postmaster (DEAD LETTERS) | Twelve 4, `tw3_rest` | the post, 3: Prudence's book closed, and Mrs Fettle answered | 200 garlic and the Dead Letter Openers, once |

The six of the Old Pine, the Hollow Drum and the Glass Kiln are kept in `tools/halls/dwellers.json`: those halls' generators write their floors
anew, and `tools/halls/dwellers.py` (which they call last) stands the rows back after each floor's last piece. Change them there, then run it.
The save keeps two lists for good, for the scroll's page of hall folk: `halls.met` (asked) and `halls.paid` (helped).

An errand runs between two halls: a `fact` ask may name `paid:<id>`, somebody of any hall who was helped (read from `halls.paid`, so it holds
whichever hall is visited first), and `once: true` pays it a single time in a save, where the others pay on every run of their hall. The first
hall's dweller sends the player on; the far one is an ordinary dweller. Proved by `te_errand` in `test_dweller`.

**The Under-Halls Post** is an errand of three: Alf Wend, then Prudence Dockett, then the Postmaster, who also wants Mrs Fettle helped, so
the first errand runs into it. It pays the Dead Letter Openers, a rare pair of the Paper Keep's school made by `reward.forge` (seed 4401,
level 20). The Noodle House's three (`nh1_pibb`, `nh2_dot`, `nh3_wilf`) are the new-halls thread's, in `noodle_house_gen.py`.

## Uninvited guests

In a hall cleared before, somebody has let themselves in: the piece `guest` (`game/scripts/dungeon_piece_guest.gd`, a dweller that fights). It
stands off the walking line in one of three places, the next each time the hall is cleared, so no reload moves it. It says its lines, offers a
fight, and can be walked away from. It yields and is never killed; lost to, it will fight again. The first time it is beaten, in a save, it gives
a weapon of its own name, and after that 0.12 of the hall's first garlic a run.

Its fight has only the laws of its own row: `guest`, its rule (`dungeon_guest_law.gd`, loaded by `duel_laws.gd` for such a fight alone), and with some
of them one of the hall's. Each rule is after what the hall teaches.

| Who | Hall | Rule | Gives |
|---|---|---|---|
| Seth Wadlow, Log-Walking Champion | Still Water | LOG RULES: a broken guard costs its owner a third of their health; cuts do half | The Spare Oar |
| Jabez Fowler, Runner-Up | Old Pine | WELL FED: he mends when left in peace | Second Prize |
| Herbert Glim, Come To Read The Meter | Lantern Vault | STRIKE A LIGHT: the dark, and a parry lights it for a few breaths | The Final Reading |
| Mr Ogle, From Underneath | Hollow Drum | HIS CEILING: the beat, faster with each guard broken | The Ceiling Stick |
| Tobias Stet, Proofreader | Paper Keep | IN THIS ORDER: cuts as written cut deep, others slide off | Red Pen and Black |
| Canon Thrupp, External Examiner | Twelve | THE VIVA: he names the answer he wants to each blow | The Examiner's Pointer |
| Cedric Putty, Glazier | Glass Kiln | PANES: each blow answered sharpens the hero's cuts; one that lands breaks them all | Paid In Full |
| Mrs Haddow, Of The Chip Shop Opposite | Noodle House | ON THE BOIL: hold the guard up and let it go at the line | The Good Fork |

They are kept in `tools/halls/guests.json`; `tools/halls/guests.py` (which `dwellers.py` calls last) writes the hall's line `guest`. Change them there. A new
hall wants a row there, with three places `[floor, room, x, z]`, and its `return`. `hp`, `dmg` and the `guard` of its law are measured, not guessed:

`node tools/check.js --probe "--autoplay=dungeon --hall=<id> --hall-level=own --hall-return=1 --hall-guest=only --hall-bot=average"` is one fight
(`--hall-floor` and `--hall-return` both n for the nth place). `fight`, `again` and `refuse` instead of `only` do it in the course of a run; a robot that is not told leaves it alone.
Check: `hall-terms`, in `test_dweller`.

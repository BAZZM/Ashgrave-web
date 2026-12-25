# The Three Nabs

The fifth area from the map thread (24 Dec 2026). The Yorkshire Three Peaks and the Ribblehead viaduct, in the game's own
voice: three round green hills, a village with an inn that keeps the clock, and a great stone viaduct between the hills.
People, foes and quests are in `docs/NABS_CONTENT.md`.

It has **no climb and no boss**. What it has is a race.

## The land

- Region `nab`: x 500 to 620, z 214 to 340, the corner south of Brimstone Rocks and east of Howarth Edge
  (`Land.EDGE_X` is where the Edge ends and the Nabs begin). No edge of the map moved for it.
- Three hills, `Land.NABS`: Whern Nab, Pen Nab and Ingle Nab. They are round-shouldered (`Land.nab_lift`): every one
  can be walked straight up, and each has a cairn on top.
- Hawton (`Land.HAWTON`) stands on level ground between them: the Clocking Inn and its clock, three cottages, a rest
  fire with fast travel.
- Batty Arches: a viaduct of five arches from `Land.ARCH_A` to `Land.ARCH_B`. The middle arch, hung with red, is a
  mark of the race.
- `Land.BOGS`: wet peat in the hollows. A hero in one moves at just over half speed (`overworld_hero.gd`).
- The rim road runs from the foot of Howarth's street along the moor's south edge to Hawton. That strip of the Edge
  is out of the mist (`Land.edge_lit`).
- `overworld_nab.gd` (in the east's pack, `STEP_NAB` 44) builds all of it, with stakes banded red along the round.

## The race

`nab_race.gd` (a node the builder adds once).

- Look at the inn's clock (place `nab_clock`) to clock out. The round is `Land.NAB_ROUND` in order: Whern Nab's
  cairn, Pen Nab's cairn, under the middle arch, Ingle Nab's cairn, then back to the clock. A red beam stands over the
  next mark. A mark out of turn does not count.
- A rival sets off beside the runner and keeps a steady pace round the same line: Dot (7.0 m a second), then Bob
  (8.2), then Joss (9.2), each one once the last is beaten (`RIVALS`). A clean sprint all the way is about 9.6.
- While the clock runs the land's screen shows, above the quests' lines, the clock, how soon the rival is home, and the
  next mark (on the Long Round, the marks left): the overworld's `race_lines`, drawn by `world_hud_explore.gd`.
- At each mark a line says the time and how far ahead or behind the rival is.
- Home before the rival is a win. Any finished round pays Agility, a win twice as much. The save's `nab_race` keeps
  the best time and who has been beaten.
- Looking at the clock again before the last mark stops it, and the round counts for nothing. So does four minutes
  away, or leaving the fells.
- While the clock runs the land's foes do not come for the runner (`overworld_interact.gd`, the overworld's
  `racing`).

### The Long Round

The pennant post on the green (place `nab_post`) starts a second race on the same clock.

- The runner carries a sack of coal from the inn's cellar, drawn on the back (`nab_race.gd` `_sack_on`) (the overworld's `laden`: `overworld_hero.gd` runs at 0.62 of
  the usual speed under it), so the ground chosen matters.
- Seven marks, taken in **any order** (`LONG`): the three cairns, the middle arch, Top Withens, the parsonage lantern
  in Howarth and the Cow and Calf on Baht'at Moor. Then the clock. Every mark not yet taken has a red beam over it.
- The roads are quick (the road bonus) and go the long way about; the straight lines cross the bogs and the Edge's
  mist, where the beams cannot be seen until the lanterns are lit.
- The rivals keep to the road (`LONG_LINE`, about a kilometre) and are home in `LONG_TIMES`: Dot 2:40, Bob 2:15, Joss
  1:58. A clean sprint by the road is 2:05, so Joss is only beaten with a short cut.
- A win is kept as `long_dot`, `long_bob`, `long_joss` in the save's `nab_race.beat`, the best time as `long_best`;
  a finished round pays 1,500 Agility, a win twice that. Tick's quest `nab_long` asks for Dot's.
- There is no leaving-the-fells rule on this round; eight minutes away ends it.

One quest step kind was added for it (`docs/CONTENT_DATA.md`): `race`, done when its `rival` is beaten (or already
has been).

## Checks

- `node tools/check.js nab`: the hills, the bog, the clock stopped and a cairn out of turn, the whole round won
  against Dot, the road and places (29 lines). Also runs `nab-quests`: the quest robot on three of the quests.
- Pictures: `--probe "--autoplay=gather --delf-test --nab-shot=0..7 --booky=2"` (`--nab-run` starts a race first).

## After the first hand play-test (24 Dec 2026)

A quest's place on the south land counts from anywhere inside its own radius (`overworld_interact.gd`), so a cairn's
step fires where the race's mark does. The clock moved 3 m out from the inn (the camera sat in the awning). A bog is a
ragged round with standing water and says once that it halves the pace. Beams are 0.8 wide. Clocking On no longer begins
with a second talk to Tick.

The marks still to take are red on the corner map and the full map (the overworld's `race_marks`). The rivals' figures
are made, out of sight, while the hero is within 60 m of Hawton (`_warm`), so the one who sets off is already dressed.

## The times board

A board on Hawton's green (place `nab_board`, drawn and chalked by `nab_race.gd`) lists both rounds fastest first: the
inn's three runners, the hero (a red bar) and other players. E reads out where the hero stands.

Other players' times come with no server of ours. A player's bests are left with the relays the game already uses as a
retained message on `<WORLD>/t/<id>` (`online.gd` `post_times`, `{n, a, b}`: name, the round, the Long Round; sent again
every two minutes while a race time exists); a relay hands every kept message to whoever subscribes later, so two
players need never be online together. `nab_race.gd` takes them from `Online.times`, drops a time under `FLOOR` (no one
runs the round in under 22 s or the Long Round in under 70 s) and keeps the 30 best it has heard in the save
(`nab_race.heard`), so the board is not empty offline. Builds before this one neither send nor hear the topic.

E turns the board between two pages. "All time" is the above, with a line at its foot: the oldest line in Tick's book
is a child's, home over the three nabs (the main story's walked-out strand speaks of it). "This week" lists only times
run since Monday 00:00 UTC (`week()`; the save's `nab_race.wk`, `wk_a`, `wk_b`; `w`, `wa`, `wb` in the message), with
the inn's runners, so a new player has a board to place on.

What this is not: a record book. The public relays may forget kept messages when they restart, each relay has its own
copy, and nothing stops someone sending a made-up time above the floor. A board that can be trusted needs a small
server of our own that runs the race's rules (the owner has not approved one). The check is `nab-board`; it was run
against the local test relay only, not the three public ones.

## Open


- Other players' times are not shown. A board of best times at the inn would want the online side.
- The viaduct and cairns are code shapes. Names are working names.

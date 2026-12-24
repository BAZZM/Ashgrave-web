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
- At each mark a line says the time and how far ahead or behind the rival is.
- Home before the rival is a win. Any finished round pays Agility, a win twice as much. The save's `nab_race` keeps
  the best time and who has been beaten.
- Looking at the clock again before the last mark stops it, and the round counts for nothing. So does four minutes
  away, or leaving the fells.
- While the clock runs the land's foes do not come for the runner (`overworld_interact.gd`, the overworld's
  `racing`).

One quest step kind was added for it (`docs/CONTENT_DATA.md`): `race`, done when its `rival` is beaten (or already
has been).

## Checks

- `node tools/check.js nab`: the hills, the bog, the clock stopped and a cairn out of turn, the whole round won
  against Dot, the road and places (23 lines). Also runs `nab-quests`: the quest robot on three of the quests.
- Pictures: `--probe "--autoplay=gather --delf-test --nab-shot=0..7 --booky=2"` (`--nab-run` starts a race first).

## Open

- The round is short: about half a minute at a sprint. A second, longer round (twice round, or out to Top Withens
  and back) would suit the same clock.
- Other players' times are not shown. A board of best times at the inn would want the online side.
- The viaduct and cairns are code shapes. Names are working names.

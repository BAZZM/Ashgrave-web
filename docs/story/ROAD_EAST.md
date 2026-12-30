# The walked-out: the main story's strand through the east

Written 25 Dec 2026 (thread "Link new areas to the main story"). The design is Claude's; the owner has not yet read it.
Data: `game/data/quests_road.json` (ids `rd_*`). Check: `node tools/check.js road-quests`.

The file is in the east's pack (`tools/build.py` `EAST_FILES`), because the core pack is full. `Quests.road()` adds its
quests to `Quests.QUESTS` once that pack is here and `a1_stair` is done, which is when the first can be taken; a new game
and the title hold none of it in memory. Anything that looks one up by id before then must ask `Quests.QUESTS.has(id)`
(`Quests.active` and `started` already do).

## Why

Toffley, the Strid Woods, Saltcote, Brimstone Rocks, Malhollow, Howarth Edge and the Three Nabs had side quests only, so
the story gave nobody a reason to go there. This strand gives the main story a question whose answers are all in the east.

## The idea

Act 3 already says it: when a child's wrists "come up bright", the vale walks it out "past the stones" (Big Gaz, at
seven; Maren: "I wrote him down as lost, which is a kind of counting"). The story never said where they went. They went
east, and every new place took some in:

| Place | What it did with them | Quest | Giver | When |
|---|---|---|---|---|
| Toffley | fed them once and dunked them in cold water to put the light out; it never worked | `rd_stones` Past the Stones | Hobb | after `a1_stair` |
| Boltby Priory (Strid) | kept them as novices till fourteen; Wren's abbess sent a coat with each | `rd_roll` Small Coats | Wren | after `rd_stones` |
| Saltcote | night shift at the mill, half wage, no candles; Nell the Dyer was one | `rd_wages` Bright Hands | Dunn | after `rd_stones` |
| Brimstone Rocks | Mam Shipton (walked out at eight) keeps one stone shoe of each; Scrawl's "one word" is their names | `rd_count` A Kind of Counting | Maren | `rd_stones`, `a3_glass` |
| The Three Nabs | some ran home over the hills and were sent back; the fell race began with a girl of eight | `rd_run` The Ones Who Ran | Isolde | `rd_stones`, `a3_glass` |
| Malhollow | Queen Jenny sat them in her pool, where the light stops stinging; all the vale's water rises there | `rd_water` What the Foss Carries | Wren | `rd_stones`, `a3_rite`, `a2_bell` |
| Howarth Edge | Cath, the ghost at the parsonage window, is a Ballusbag child left at Top Withens | `rd_window` Bed Nine | Hobb | `rd_stones`, `a3_rite` |
| all of them | the heir carries word east that the door is open; the words depend on the ending | `rd_home` The Road Back | Hobb | `a3_after`, `rd_stones`, any one other |

## Rules it keeps

- **It gates nothing.** No tower or Act 3 quest requires an `rd_` quest; the story robots (`act1`, `act2`, `act3`) play as before.
- **It is in the main line** (`quests.json` `main`), so the tracker shows it and the ember trail leads to it. The trail
  follows the main quest that moved last this session (`overworld_guide.gd` `quest()`), so taking up a road quest turns the
  embers east until the tower's line moves again; after a reload the tower's line leads, as before.
- **Talk and reach steps only.** No fight is asked for, because Malhollow, Howarth and the Nabs are above the level of a
  hero in Act 3 (foes 27 to 34); the offers say so. The east's own side quests are where the fighting is.
- **Nobody offers one unasked.** Each is taken from a Ballusbag giver; none starts by itself, so a talk step of the tower's
  line addressed to the same person is never taken by a road quest.
- **It reads the east's own choices**: `rd_window` knows whether Cath was let in (`edge_ghost`), `rd_water` and `rd_home`
  know the ending, `rd_count` goes to Hobb when Maren is gone (`flooded=maren`, `to_if`).
- **The east's voices stay theirs.** Its people are comic; what they say here is still in their own mouths (Hetty charges
  for the chair, Joss still opens with "Aye."). The Ballusbag givers carry the weight.
- The eastern files are not edited. If a person or spot named in a step moves or is renamed, `content_lint.py` and the
  `road-quests` check say so.

## What it sets up, not yet built

- Returned people in Ballusbag after `rd_home` (a figure or two in the square, by ending).
- Lines in Act 3 that know the road was walked (Gaz at the Glass Fields, Maren's `a3_rite` finish).
- Tick's times board could show the girl's four times as its oldest rows (`rd_run`).
- A gather spot or pool at the Foss that eases a status, since "it stops it stinging".

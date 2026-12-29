# The land's playthings and the feel of the feet

29 Dec 2026, on the owner's word of that day ("general improvements of playability the physics"). The designs are Claude's;
the owner has not seen them. No physics engine runs: everything is a few lines of arithmetic over `solids.gd`.

## The feet (`overworld_hero.gd`)

Every number is in the block at its head.

- A jump pressed up to `COYOTE` seconds after running off an edge is still a jump; one pressed up to `EARLY` before landing
  is made on landing. A person's press goes through `press_jump()`; the robots' `try_jump()` is exact.
- Space let go early cuts the jump, never below `CUT_LEAST` of it. A touch or a robot always makes the whole jump.
- In the air, held against a solid whose top is within `HAUL` of the feet, the hero pulls up onto it. Wards still refuse.
- A heavy landing at a run rolls and keeps its speed; standing, it stops the hero. The view dips.
- The second jump in the air is learnt: from the scroll on the Proving Ground's tree deck, or by Agility 10. Every save made
  before this knows it (save key `feet`, `{"second": 0}` only in a new game's). Robots know it unless `--no-second`.
- For things in the land: `launch(vy, spd)`, `take(carrier)`, `let_go(vy)` and the signals `landed`, `dashed`, `jumped`.

## How the playthings are put together (`game/land/play.gd`)

Its head is the contract: one script a kind, all in the land's pack, so the phone tier has none of them and pays nothing.
`ow.play.struck(at, dir, power)` is how an arrow or a blast tells them that it hit something.

## Dust, splashes and the landing mark (`play_feel.gd`)

## Loose things (`play_loose.gd`)

Straw balls, temari, turnips, buckets, barrels, crates of pots and paper lanterns, some sixty of them, in eleven clusters
(`CLUSTERS`): Ballusbag's market, smithy and green, Harry's cart, the Proving Ground (six barrels stand there as skittles), Nan
Harrow's by the west road, Tam's fire, and the markets of Toffley and Saltcote.

- Walked into, a thing is nudged (`NUDGE` times the hero's speed); run into, kicked (`KICK`); a dash gives `DASH_KICK`. A landing within
  `HOP_REACH` makes it hop. A crate, a lantern or a turnip (`frail`) breaks under a dash, a landing from over `HEAVY` onto it, an
  arrow or a blast (`struck`), or a hard thing at `SMASH` a second.
- Each is a ball to the land and to the others; a barrel or a bucket also has a long axis, falls over when kicked, and rolls
  across it. They bounce off solids and trees, roll down slopes, climb a step of `CLIMB`, float, and go down the river.
  A blow on one of a pile wakes the pile. What a kind weighs, how it bounces and how it takes a kick is its row in `KINDS`.
- What it costs: a cluster is drawn and tested only within `LIVE` of the hero; a thing asleep is a distance check, and only while
  the hero moves; all of a kind share one MultiMesh (two draws and a shadow). An awake one keeps the solids and trunks near it
  (`_around`), because the terrain's own tests go through nine chunks.
- `GONE` units away, or at a reload, everything is back in place. Nothing about them is saved but the garlic found in the bits:
  one to three now and then, never more than `DAY_MOST` a day.
- To add one: a row in a cluster, or a new cluster; the robot's `stand_<cluster>` check says if it is on a road, in a wall or by a person.
- **The goal** on the green south of the hearth: first to three against Sandra, a hen in a flat cap. She keeps level with the ball at
  `HEN_SPEED`, so a walked ball is saved and a run up at the corner she is not in goes past; a ball over `HEN_HIGH` goes over
  her. The first win pays `PRIZE` garlic, once. Save key `loose`: `won`, `lost`, `day`, `got`.
- They do not stop the hero and do nothing to foes.
- Check `play-loose` (`play_loose_bot.gd`; `--play-only=feel|goal|land|places` runs a part, `--play-shot=0..13` holds a picture).

## Ropes down (`play_ropes.gd`)

## Bouncing drums (`play_drums.gd`)

## The Slippy Stones (`play_stones.gd`)

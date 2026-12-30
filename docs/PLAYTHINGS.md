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

Dust at a landing (more the longer the fall), a dash and a sprint's heels; drops at a dunking; and while the hero is in the
air a paper-coloured ring on what is straight below them (roof, ledge, ground or water). One MultiMesh and one ring.
Check `play-feet`.

## Loose things (`play_loose.gd`)

Straw balls, temari, turnips, buckets, barrels, crates of pots and paper lanterns, some seventy of them, in sixteen clusters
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
- They do not stop the hero.
- **A barrel at speed bowls a land foe over** (`_bowl`; numbers in `combat_tune.gd` `BOWL`): kicked, dashed at, or set going by an arrow. The foe is
  knocked back and dazed for `reel` seconds. Reach it in that time and the fight opens with `share` of its posture gone; others of its party
  that were hit open the same way. Too late, and it comes for the hero. Quest foes and bosses are not moved. Two barrels stand by the foes of five of the climbs
  (clusters `delf`, `canopy`, `crown`, `mire`, `cinder`), and the Proving Ground has its skittles. Hint `bowl`.
- Check `play-loose` (`play_loose_bot.gd`; `--play-only=feel|goal|land|places|bowl` runs a part, `--play-shot=0..13` holds a picture).

## Ropes down (`play_ropes.gd`)

A rope from the top of each of the seven climbs (Proving Ground, Delf, Gibbet Wood, King's keep, drowned hamlet, Cinder Stair,
Brimstone's Idol) down to a red gate with a bed of straw, 45 to 50 m off. All its numbers are at its head, the ropes in `ROPES`.

- E at the post (SLIDE), or a jump into the rope anywhere but its last metres, takes hold. A ride is three to four seconds and
  reaches 16 to 21 units a second; the stick leans (and so turns the leap off it), pulling back slows a little, Jump lets go.
  At the end a brake brings it to a run and sets the hero down on the straw. Nothing goes up: jumped into at the foot, it is not
  caught. Let go of, a rope is caught again only after a landing or with the second jump.
- The first ride to the end of each pays Agility (`XP`); all seven pay `ALL_GOLD` and `ALL_XP`. Save key `ropes`: `{"done": [ids], "paid"}`.
- A page opened in mid-ride does not end it; a fight, a journey or a clan's ward does.
- The hero's hands are put on the bar after the figure's own clip (`_arms_up`), and what they carry is put away for the ride.
- A rope is there only while the hero is within `NEAR` of its middle: four meshes, a handle and the board's words.
- To move one, or after building beside one: `node tools/check.js --probe "--autoplay=gather --delf-test --play=ropes
  --play-survey=<id>" --until="PLAY done"` lists the clear lines from the spots in the robot's `TOPS`. It measures against the
  solids, the trees and what is really drawn, and keeps the foot off roads, water, foes' homes and marked places.
- Check `play-ropes` (`play_ropes_bot.gd`); `--play-shot=0..13` for its pictures.

## Bouncing drums (`play_drums.gd`)

Great taiko lying face up. Landing on a skin throws the hero about 5 m up. A jump pressed on the beat throws a step higher
each time, 8, 11 and 14 m (`UP`); a landing without it goes back to 5. Jump pressed while standing on a skin gives the first
throw. Only walking on gives a bump, and landings of under half a metre do nothing.

- The beat is from `BEFORE` (0.25 s) before the feet meet the skin to `AFTER` (0.2 s) after. A brass ring closes on the drum
  as the hero comes down: it fits at the landing. A press a little too soon (`RUSHED`) is swallowed and spoils that beat, so
  hammering the button never works. Any other press in the air is the hero's own second jump.
- `press()` gets the button first: `overworld_hero.gd` `press_jump()` asks `ow.play.press()`, which asks every kind that has it.
- The throw goes where the stick points. A drum within `AIM` degrees of that and in reach gets a speed that lands on it, and
  up to `NUDGE` degrees of turn. No stick: straight up.
- They lie (`SITES`) by the Tower Road before the Proving Ground, in Ballusbag at the south end by the houses (one beat reaches a roof), in a
  clearing of Gibbet Wood (two), under the Delf's third ledge (three beats reach its top, 11 m up), above Toffley (two), on
  Baht'at Moor and on the Wharr's bank below Saltcote.

**The Thunder Road** (`ROAD`): nine drums on posts, 70 m, down off Baht'at Moor from just east of the packhorse way's bend. Off
the beat each throws to the next; on the beat, straight past it to the one after. These skins are tight: one step up is the most
they give. The clock starts when the first drum is left for the last time and stops on the ninth. Grass ends the go. The first
finish pays 250 garlic and Agility XP; the best time is on the board by the principal drummer, who is asleep. The robot takes
9.3 s off the beat and 5.9 s on it. Save: `drums` (`best`, `paid`, `heard`).

Solids stand always; the drawn things only within `SEEN` of the hero, a site being one mesh and one batch of skins.
Check `play-drums` (`play_drums_bot.gd`); `--play=drums --play-shot=N` holds a picture (N of `DRUM_PICS`, or several with commas).

## The Slippy Stones (`play_stones.gd`)

The old crossing's prompt was no use once a sprint jump cleared the river. On the desktop tier it is now a run: sixteen things
to stand on and an islet, 85 m down the river from `Land.STONES_Z` (`RUN` is the whole table). On phones the old CROSS prompt
stays (`overworld_places.gd` `_add_place` leaves the old place out where this script is there).

| Kind | Looks | Does |
|---|---|---|
| `firm` | mossy, with a flag | Holds. A mark: a dunking after it puts the hero on the bank beside it. The flag turns jade once reached |
| `sink` | pale, a red ring | Holds `SINK_FOR` from the first foot, shivering, then goes under; back up after `SINK_REST` |
| `slip` | blue, wet streaks | Carries the hero on the way they came at `SLIDE`, off the end if they let it. Running against it holds one's place |
| `lid` | a barrel's lid | Bobs across the stream and takes the hero along |
| `log` | a log with one twig left | Rides up and down the stream |
| `turtle` | a turtle in a flat cap | Swims its passenger 8 m down the river, waits `PATIENCE`, goes under. It has views on this |
| `isle` | grass, a red gate, a bell | The end. The bell rings by itself |

- Every gap is under 2.7 m from edge to edge: one jump from a step or two's run, no sprint and no second jump. The water at a
  stone's edge stops a walking hero, so nobody walks off one by accident; only a slippy one pushes them off.
- A stone under the water is no solid, and its passenger is dropped (`launch(0, ...)`), so the dunking is `overworld_hero.gd`'s
  own. The only thing set there from here is `_bank`, on a mark.
- Norman, Mrs Heckmondwike's otter, is the lifeguard. E signs on; the clock starts on the first flag. One stone may be missed
  out (`SKIP`), no more, and after a dunking or a walk on the bank only the last flag counts to get on again. No foe comes for a
  hero who is signed on (the `racing` mark). Going `LOST` metres off ends the go.
- Pay, once each: finishing 250 garlic and Agility 80, with dry feet 200, in `PAR` (26 s) or under 200. The robot takes 19 s with
  0.22 s of thought a stone and 22 s with 0.45.
- The save's `stones`: `best`, `goes`, `dunks`, `paid`.
- Check `play-stones` (`play_stones_bot.gd`); pictures `--play=stones --play-shot=0,3,4` (0 to 6, each held 9 s).

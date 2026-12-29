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

## The Slippy Stones (`play_stones.gd`)

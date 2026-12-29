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

## Bouncing drums (`play_drums.gd`)

## The Slippy Stones (`play_stones.gd`)

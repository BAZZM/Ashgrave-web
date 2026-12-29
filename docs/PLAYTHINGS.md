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

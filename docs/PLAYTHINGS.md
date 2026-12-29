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

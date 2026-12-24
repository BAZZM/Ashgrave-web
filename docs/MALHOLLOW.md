# Malhollow

Fifth place of the east land (after `docs/BRIMSTONE.md`): the game's Malham Cove and Gordale Scar, in the Medieval Ninja
Magic look. Built 23 Dec 2026 by the thread "Build new map areas". People, foes and quests are in `docs/MALHOLLOW_CONTENT.md`.

Where: the corner east of `Land.STRID_X` (350) and north of `Land.EAST_Z` (-60), which was closed fells until now. No map
edge moved: the open land is now everything but x over `EAST_X` with z under `STRID_Z` (`Land.in_bounds`, and the same
rule twice in `land_map.gd`). Region `cove`.

What it is for: end-game land (foes 28 and 30, the boss 33) and the game's first real cliff: ground you stand on 24 m over
the ground you came from, with two ways up, one to climb and one to walk.

## The real place, bent

Malham Cove: a curved white limestone cliff, a pavement of cracked limestone on top, a beck that comes out of the rock at
its foot, peregrines nesting on the face. Gordale Scar: a gorge with a waterfall that walkers climb. Janet's Foss: a small
fall with a cave where a fairy queen lives. Here: the same, with a storm-ninja order on the Pavement, a shepherd brewing
tea in the Cove's mouth, Queen Jenny behind her foss with paper charms over the pool, and a red gate at the stair's head.

## The land (`land.gd`)

North of `COVE_Z` (-140) the ground is a plateau `COVE_TOP` (24) high, flat, real ground (`Land.cove_edge` is how far inside
its rim a point is). Three cuts: the Cove (a bite `COVE_R` 38 round `COVE`), Gordle Scar (a gorge 14 wide from the rim
north to `SCAR_END`, floor level at `SCAR_Y`), and the stair (a ramp 8 wide at `STAIR_X` from the rim up to `STAIR_END`).
The ground rises through the plateau's height within 2 m of the rim; nothing stops a body on steep ground, so the rim is
faced (below).

## What stands there (`overworld_cove.gd`, lazy, `STEP_COVE` 42)

- The face: every 3 m square of the rim's first 4.6 m is limestone, drawn in lengths of 6 m at most (`Toff._mass` turns
  faces of longer ones inside out) and solid from the ground to the top, level with the plateau behind. It follows
  `cove_edge`, so a change to the cuts in `land.gd` moves the face with it.
- Gordle Scar: seven ledges side to side up the gorge (`LEDGES`: 2.8 each, the sixth 4.8, a step onto the top), red rope
  where each begins, the fall at its head, a cache on the plateau above (`scar_chest`).
- Jenny's Foss, the shepherd's fold and his sheep (they stand still), the beck (drawn, not water), the red gate at the
  stair's head, the Pavement's cracks.
- The level ground and the face are kept clear of the land's scatter by `open`.

## Checks and pictures

- `node tools/check.js cove`: every ledge in order and the step onto the top, the cache, four tries at walking up the
  cliff (the Cove, the straight face, the gorge's side, beside the stair), the boss's ground, the three roads with the
  stair, every place (26 lines), and the camera's view in the Cove.
- `node tools/check.js cove-quests`: the four quests walked and the Peregrine fought on the Act 2 test save.
- Pictures: `--cove-shot=N` as in `docs/BRIMSTONE.md`: 0 cove, 1 foot, 2 scar, 3 up the scar, 4 foss, 5 fold, 6 pavement,
  7 rim, 8 stair, 9 from above. Add `--booky=2` for colour.

## Open

- The quest bot is set down at the top instead of climbing; the climb is proved by `cove` alone.
- Figures stand on fallback bodies (the Drummer carries a shield for a drum). Sheep do not move.
- The plateau's north edge is the map's edge, with nothing drawn beyond it but the sky.
- Names and numbers are working ones for the owner to judge.

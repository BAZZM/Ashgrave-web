# The byways

A second set of wayside oddities (the first is `docs/WAYSIDE.md`), in the wild land of the older east: Baht'at Moor,
the dale between Toffley and Saltcote, and Strid Woods. Built 28 Dec 2026 on the owner's word of that day (add depth
without his input; things may be "quite funny and slightly out of place as long as they look good and are well
developed"). The designs are Claude's; the owner has not seen them.

Each one is a small thing to do, not a run of talk. None is a quest, none has a fight, and none is marked on a map:
they are found by walking.

| id | Where | What it is | What the player does | Pays |
|---|---|---|---|---|
| `hat` | East end of the moor (452, 188) | A hatstand alone on the moor with one flat cap | Take the cap and carry it 80 m west to its owner. A run keeps it on; a sprint and the wind has it, back to the stand | |
| `bare` | By the Twelve (372, 172) | The man who came up courting Mary Jane *baht 'at* (the song: he, the worms, the ducks) | Hand him the cap | 250 garlic, Agility |
| `ducks` | North-west moor (256, 122) | A parliament of ducks tied three all on whether bread is thrown whole or torn | Stand with the Ayes or the Noes and give the casting vote (either wins) | 180 garlic, Cooking |
| `bush` | Strid Woods (332, -108) | A ninja sitting his exam as a bush, in sandals | Find it three times; it goes somewhere else in a puff of smoke each time | 220 garlic, Agility |
| `queue` | North of the woods (296, -186) | Three people queueing to pull a sword from a stone | Join the back, wait each turn, move up when the queue does. Stepping out sends you to the back | 240 garlic, Blade |
| `well` | East dale (432, 62) | A wishing well that has had enough | Pay 5 garlic three times: it pays back 6, then 7, then everything anyone ever wished with, and shuts | 203 garlic net, Magic |
| `finger` | A field north of the mill road (342, -58) | A fingerpost nowhere near a road, spinning | Stop it when its one arm points at Saltcote | 180 garlic, Ranged |

Six count (the man is the hatstand's other end). All six: 500 garlic and Agility, once.

## The old roads' oddities (the third set)

Six more, in the old land west of Toffley (28 Dec 2026, on the coordinator's word that the ground was free). Same
script, a tally of their own ("The old roads' oddities: n of 6", 500 garlic and Agility for all six, save `paid_w`).

| id | Where | What it is | What the player does | Pays |
|---|---|---|---|---|
| `snails` | Meadow east of the river (150, 80) | A snail derby with a steward | Stand before a snail and bet 10 garlic; the winner pays 40. Winners go round in turn (2, 3, 1), so watching pays | 30 net, Ranged |
| `tanuki` | North Greywood (-190, -110) | A stone badger in a straw hat | Walk 22 m off and stop: it is behind you. Three times, and it hands back the purse you dropped | 230, Guard |
| `choir` | South marsh (-150, 170) | A toad conducting four frogs with no bellows boy | Watch the frogs sing four notes, tread their stones in that order; a wrong note starts the hymn again | 230, Magic |
| `flame` | Ash plain (-60, -200) | A candle kept lit for forty years, and a monk who needs the privy | Stand between the candle and the wind for 14 s as the wind turns (the flag shows it) | 260, Guard |
| `door` | Quarry country (196, -70) | A door in a frame in a field | Knock twice (it wanted a knock-knock joke), then walk through it, not round | 200, Agility |
| `cloud` | South meadow (160, 176) | Doris, a small cloud that came down to graze | Walk round behind her to move her into the fold; a sprint and she rains on you and goes home | 240, Agility |

Kept clear of: the roads, the six climbs, the six band camps (22 m), the archery ground, Mac, Nance's posts, the
halls' gates and the rival clans' four home grounds (`war_rules.gd` `homes`). The first door stood in a hall's
gateway and the first cloud beside a rival camp: both were moved after their photographs showed it.

## How it is built

- `game/land/byways.gd`, in the desktop map pack (`land_<hash>.wasm`): the phone tier never fetches it and has none of
  this. `overworld_terrain.gd` calls its `chunk()` for every finished chunk when `Quality.land()` says the pack is
  here (two lines beside the named bands' hook). One node stands at each site and goes with its chunk.
- Everything is drawn from plain round shapes in code, so the Blender thread can replace any of it with a model later
  as it did for the first set: the things that move are the nodes in `_parts`.
- The save's `byway` holds each one's stage, `done` and `paid`. The queue's place is not saved: walk off and it starts again.
- The ground was agreed with the cities thread (28 Dec): 25 m from every place and pad, 30 m from the three quest
  fights outside the pads, off the Wharr's banks between x 280 and 460, off the Mayor's ground, off every road.

## Check

`node tools/check.js way-by` (`byway_bot.gd`, 45 lines: 26 for the east's six, 19 for the old land's): each site stands on ground a hero can reach; the hat is lost
to a sprint and kept at a run; the ducks refuse a vote from the middle; the bush is somewhere else each time; stepping
out of the queue loses the place and waiting three turns wins the sword; the well pays 1, 2 and 200 over its cost and
shuts; the fingerpost refuses a wrong stop and takes a right one; the sums paid.
Pictures: `--autoplay=gather --delf-test --way-by-shot=<id> --booky=2 --quality=full`.

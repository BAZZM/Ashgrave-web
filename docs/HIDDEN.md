# The Quiet Lot's hideouts

Twelve hidden dens, one in each region of the land, and a table outside Ballusbag. Built 2 Jan 2027. A ninja clan called
the Quiet Lot hid from the rent man for one afternoon, years ago, and nobody has liked to come out first. The designs and
words are Claude's. None is a quest, none has a fight, none is marked on a map. Desktop tier only.

**Spoilers below: every trick is given away.**

| Region | Where | What looks wrong | The way in | Garlic, and learns |
|---|---|---|---|---|
| `meadow` | (16, -110) | A scarecrow that turns when unseen and looks everywhere but at one haystack | Round it three times | 150, Foraging |
| `forest` | (-164, -2) | A tree whose shadow is somebody drinking tea | Stand still in the shadow's lap, 3 s | 180, Woodcutting |
| `quarry` | (144, -106) | A rock with a hem and a patch | Dash at it (a walk bounces off) | 200, Mining |
| `marsh` | (-108, 134) | A duck that is standing, not floating | Follow the boards under the water | 220, Fishing |
| `ruins` | (104, -154) | Three painted cranes, one upside down | Push that panel; it turns, both ways, for good | 240, Agility |
| `strid` | (332, -134) | A boulder that always faces you | Run round it faster than it turns | 280, Agility |
| `ashlands` | (-20, -190) | A turning lantern that skips one of its six places | Press TURN as it passes that place | 300, Smithing |
| `moor` | (440, 162) | A paper screen alone in a field; people's shadows on it at night | Walk through it at night | 300, Cooking |
| `brim` | (480, 14) | A bell whose echo comes late | Ring together with the echo, four times | 320, Mining |
| `cove` | (480, -186) | Five stone foxes; one blinks when you stand off | Tap that one, or shoot it (a wrong tap and it moves) | 340, Foraging |
| `edge` | (300, 222) | A dry well with slippers beside it and steam | Jump in | 360, Agility |
| `nab` | (468, 306) | A wooden crow on a pole with a string | Shoot it, or reach it in the air | 400, Fletching |
| the table | (-52, 50) | Laid for twelve, RESERVED, and twelve odd objects about it | Read all twelve pages | 1200, once |

The dens can be found in any order. Each pays once, holds a page of the clan's story and a clue to a den not yet found, and
stays open. The pages come in story order whichever den they are read in, so the twelfth is always the last. It gives the
password, and from then on the table has company.

A wrong try gets one dry line a visit that leans towards the right one. Within 18 m of an unfound den a paper charm on a
cane flutters, with a glint of jade at night.

## How it is built

- `game/land/play_hidden.gd`, a part of `play.gd`. Tables at its head: `SITES` (place, turn, garlic, skill, words, clue),
  `COVER`, `WRONG`, `PAGES`, `TALK`. Only the site near the hero stands. `regions.gd` `build()` names the script so that
  nothing grows within 9 m of a site.
- The pieces are `tools/region_more/hidden.py`. It writes `game/land/hidden.json`, which holds strokes (boxes, rings, roofs)
  and not finished triangles, a quarter of the size; `hidden_parts.gd` draws them when a site is made. Never edit the JSON.
  `python3 tools/region_parts.py --sheet OUT.png hid_well` draws one.
- Every den has an inside of its own (`room_<region>` in `hidden.py`: a family of straw at tea, a wall of cushions and jars of old echoes, a bath...); only the
  chest keeps its corner, and the walls that stop a body are the same in all. By the front corner is one thing to try (`own_<region>`, words in `OWN`), once the page is read.
- The only rigged figures are the rent man and the cook, at the table, once it is over.
- Save: `hidden` holds `in` (dens opened), `read` (dens whose page was read) and `rent` (the 1200 paid).
- A site on ground that a clan has claimed is not put up, and the table does not wait for it: every den that can be reached is enough.
- `--hidden-at=<region>` starts the hero beside one (`party` for the table).

## Check

`node tools/check.js play-hidden`, or natively `python3 tools/land_native.py run --until="PLAY done" --timeout=280 --
--autoplay=gather --delf-test --play=hidden --live=hidden` (`play_hidden_bot.gd`, 137 rows; `--play-only=moor,nab` for
some). At each den: the wrong try fails and is told so, the right one opens it, the page is read, it pays once, and a
reload keeps it. Then the table before and after.
Pictures: `--hidden-pic=<region|party>,<0 shut|1 open>,<time of day>,<camera x,y,z>,<looking at x,y,z>` in the site's metres.

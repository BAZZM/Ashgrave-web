# Wayside oddities

Strange things met in the wild land between the towns of the four far areas (`game/land/wayside.gd`). The owner's
brief (28 Dec 2026): creative depth without waiting for picks, in the Medieval Ninja Magic theme, where things "can be
quite funny and slightly out of place as long as they look good and are well developed".

Each oddity is a small drawn set, a figure or a moving thing, and a short run of talk at E that ends in a reward. None
is a quest and none is marked on a map: they are found by walking. The save's `way` keeps each one's stage and `done`,
the list of those finished; each finish says "Wayside oddities: n of 11", and the last pays 800 garlic and Agility (`paid` remembers for how many, so a later, longer list pays once more).

| id | Where | What | Ends with |
|---|---|---|---|
| `sauna` | Brimstone, east of the towers (592, 34) | A ninja to his chin in a hot spring. "Occupied." Third time of asking he lets you in. | Flasks filled (3), Guard |
| `kettle` | Brimstone, north-west (496, -52) | Brother Simmer has watched a kettle for forty years. It boils only once the hero has gone 35 m away. | 2 tonic, 150 garlic |
| `dojo` | Malhollow plateau (500, -172) | A flock at practice before a ram in a red headband: three lessons. | Agility three times |
| `post` + `box` | Howarth's moor (372, 304) and Malhollow's pavement (470, -200) | A postman nine years round one stone gives his last letter for the red letterbox in the limestone; a paper hand takes it; he stops. | 200 + 400 garlic, Agility |
| `desk` | Howarth's moor, in the mist (412, 292) | A quill writing the fourth Bell sister's novel by itself, a line a visit. | Ember glass, 300 garlic |
| `snorkel` | The Three Nabs, the bog by Ingle (584, 293.5) | A champion bog snorkeller. | 250 garlic, Agility |
| `tea` | The Three Nabs, by Batty Arches (552, 262) | Two old ninja at a tea table: jam first or cream first. Stand by the one who is right. | Tonic, 150 garlic; her tea refills flasks, the other never sees you again |

The second set asks the hero to do something:

| id | Where | What to do | Ends with |
|---|---|---|---|
| `cheese` | Pen Nab's brink, off the race's line (600, 226) | The Hawton cheese roll. E lets the cheese go; it runs downhill at `ROLL` (8.6 m/s; a run is 9.5) for `ROLL_FOR` seconds; get within 1.7 m. Can be run again. | 300 garlic, Agility; 40 garlic after |
| `stones` | Brimstone, south-east (566, 52) | Brother Plumb's ninth stone: after E, do not move more than half a metre for `HOLD` (8 s), or the pile falls. | 200 garlic, Guard |
| `hop` | Malhollow plateau (486, -188) | Hopscotch judged by a see-through lad: step on squares 1 to 5 in order; a later square sends you back to one. | 150 garlic, Agility |
| `crow` | Howarth's moor (436, 304) | A crow on a scarecrow asks three riddles; the answer is the stone you stand by (boot, bell, bottle). | Tonic, 250 garlic |

## How it is built

- The script is in the **land add-on** (`game/land/`, desktop tier only): the phone tier never fetches it and has no
  oddities, and neither the core pack nor the phone download grows. The four areas' builders call
  `wayside.gd` `chunk(ow, chunk, rect, area)` when `Run.Quality.land()` says the pack is here.
- A site is one node of the script in its chunk, with its set drawn into the chunk's own batch, and an entry of type
  `spot` in the chunk's things with a `use` callable; `overworld_interact.gd` calls a spot's `use` when it has one (the
  only core change, two lines).
- Figures reuse the looks of people of the east (`ow.places.NPC_LOOKS`): no new models or outfits.
- The sets and moving things are models made in Blender (`tools/parts/oni/way_<piece>.glb`; script `way_pieces.py` on the
  art branch), packed by `python tools/way_parts.py` into `game/land/way.bin` (about 62,500 triangles in all with the landmarks below, desktop tier only) and hung
  by `land/way_parts.gd`: `Cut.hang("cheese_wheel", node, at)`. A piece's origin is where the script holds it; a set's
  is on the ground at the site. On a slope, stand a piece with `_on(x, z)`. The same pack
  holds Malhollow's sheep, the Nabs' cairns, Hawton's clock, post and start line, Howarth Edge's stone lanterns and the
  fell race's coal sack (`mark_pieces.py`); the areas' own scripts hang them, and draw their old boxes on the phone tier.
- A new oddity: a row in `SITES`, a branch in `_set` (what stands there), `_process` (what moves) and `use` (the talk),
  and its id in `COUNTED` if it counts toward the tally. Keep it 60 m from a town and off the roads and race lines.

## Check

`node tools/check.js way` (`way_bot.gd`, `--way-test`): every site stands on reachable ground and is offered at E, each
run of talk goes to its end with its reward, the kettle boils only after walking off, the letter is carried from the
postman to the letterbox and back, and the tally pays once. Pictures: `--way-shot=<id>`.

## The climbs' pieces (`tools/climb_parts.py`, `land/climb_parts.gd`)

The six climbs' scripts (`overworld_delf`, `_canopy`, `_crown`, `_mire`, `_cinder`, `_prove`) lay boxes, on every tier. On the desktop
`Kit.hand` gives them a carver in place of the terrain: by a box's material and shape it lays a modelled piece of the same size in the
same place (`climb_pieces.py` on the art branch). To give a new climb the same dress, take `Kit.hand(ow.terrain)` and the materials
in the carver's `KINDS`. Solids and obstacles are the scripts' own and do not change with the tier.

Brimstone Rocks and Malhollow (`overworld_brim`, `overworld_cove`) build one mesh a chunk with `toff_kit.gd` rather than laying boxes.
They set the carver's `into` to that mesh, so its pieces are stitched into it and cost no draw call of their own; only the paper
lanterns, which glow, stay apart. The rock masses are `tor_*`, asked for with `tor(kind, x, z, w, d, y0, y1, mat)`. A piece stitched
in is drawn whenever its chunk is, so count triangles: thin ropes take one length a span for that reason.

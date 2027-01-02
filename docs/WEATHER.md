# The weathers

Each region of the land has weather of its own, drawn in the ink style: cut shapes with flat colour and an ink line,
and strokes of a brush for the wind. Built 2 Jan 2027 (phase 4, task F3-2). The designs and the words are Claude's; the
owner has not seen them. Desktop tier only: the phone keeps the one plain rain it had.

| id | Banner | Where | What is seen | What it is good for |
|---|---|---|---|---|
| `rain` | Rain | Ballusbag, the Pale Acres, Gibbet Wood, Mirefen, Toffley, Wharrdale, the Strid, Brimstone, the moor | The plain rain, and rings where it lands | Fish bite quicker (`BITE`) |
| `petals` | A blossom wind | the Pale Acres, Ballusbag, Toffley, Wharrdale | Streams of petals and a carpet of them | The gold blossom, 60 garlic |
| `fox` | A fox's wedding | Gibbet Wood, the Strid, Wharrdale | Gold rain in sunshine, a bow in the sky, and foxes with lanterns walking a bride past under her parasol | Fish bite quicker. Let them go by and they leave a favour, 90. Go up to them (`SHY`, 12 m) and every lamp goes out, and there is none |
| `mist` | The walking mist | Mirefen | Bars of mist as a print draws them, and tall people in straw hats walking in it with lamps | No foe sees the hero from any way off; one walked into still fights |
| `devils` | Stone devils | the Delf, Brimstone | Three whirls of dust, with stones in them | What it put down, 70 |
| `embers` | A warm wind off the tower | the Ashlands by day | Sparks, and the same whirls in flame colour | |
| `aurora` | The jade lights | the Ashlands at night | Three hangings of jade light across the sky | |
| `charms` | Loose charms | Kingsrubble | Paper charms tearing past | One that got away, 65 |
| `pages` | Loose pages | Howarth Edge | The same with a manuscript; one line of each is struck out in red | Chapter nine, 65 |
| `bells` | The bell wind | Baht'at Moor, Howarth Edge | Heather and flat caps going over; bell posts come up out of the heather with streamers | The streamers point down the wind, post after post, to the heap where the hats end up, 80 |
| `snow` | Snow-light | the Three Nabs | Paper-cut snow crystals, and more of them growing on the grass | A perfect one, 60 |
| `hail` | Drumming hail | Malhollow | Hail that bounces, and its drummer on his cloud inside a ring of drums | A stone the size of a turnip, 55 |

None of it pushes, hurts or slows the hero, and no foe or fight is changed.

## When

The clock on the wall is cut into slots of 200 s. `due(region, time, night)` says what a slot has: 62 in 100 have one, it
begins with the slot and lasts 105 s. Nothing is remembered and nothing is sent, so two players in one region have the
same weather at the same moment with the same wind, and someone who walks in half way through finds it half way through.
The light and the strokes of wind come first, then the thing itself, and it thins out in the last sixth.
Crossing a border thins out one before the next begins.

A find lies for 75 s with a star over it, once for each slot. The first time a weather is met, one line is said about it.
The save's `weather` holds which have been met and the slot of the last find (`got`).

## How it is built

- `game/land/play_weather.gd` is one of `play.gd`'s kinds: the table of regions (`LANDS`), the weathers (`KINDS`: name, air,
  wind, line), the finds (`GIFTS`) and a `_make_<id>` for each. A new one wants a row in `KINDS`, a place in `LANDS` and a
  `_make_`. `game/land/weather_parts.gd` is the shapes and the one shader that moves them all; its head lists the kinds of movement.
- Each is two to six draws (the bells up to about twenty small ones). What drifts is moved on the graphics card inside a box that goes with the camera and
  wraps, so it costs the same everywhere; the script moves only the walkers, the whirls and what lies on the ground.
- The air (`air`) is laid over whatever light and fog the land has that frame, after `look.gd`; nothing there is edited.
- It is hidden while a page is open and in a duel, where the region's own light comes back as well.
- While it is on, the land's older random rain (`overworld_sky.gd`) waits; `rain` switches the same drops on.
- In the core: one line of `mats.gd` for the shader, and `has_meta("hid")` in `overworld_interact.gd` for the mist.

## Check

`python3 tools/land_native.py run --until="PLAY done" -- --autoplay=gather --delf-test --play=weather --live=weather`, or
`node tools/check.js play-weather` (`play_weather_bot.gd`). Without `--live=weather` no robot has any weather.
`--weather=ID` or `--weather=ID:0.7` holds one (at that far through) in any run that plays. Pictures: `--play-shot=ID[,hour[,through[,turn[,x,z]]]]`,
several with `;` between, and `--album=DIR`.

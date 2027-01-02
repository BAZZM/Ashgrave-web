# The roads: borders, fingerposts and tall marks

Built 2 Jan 2027 (task F3-6), so that a player can find the way by looking: every road says which land it has come to, every place where roads meet says
where they go and how far it is, and from most of them something tall stands up where you might head next. The designs and the words are Claude's; the owner
has not seen them. Desktop tier only (the land's pack); the phone is unchanged, and nothing is kept in the save.

## Thresholds

One piece across the road, for the land being **entered**, its front to whoever is coming in. At most crossings there are two, 12 to 20 m apart: going over
you meet the land you leave from behind, then the new one's from the front.

| Land | What stands there |
|---|---|
| The Pale Acres | Rice sheaves hung from a bent beam, a straw hat left on one post, a crow on the other |
| Gibbet Wood | A straw rope as thick as a man between two living cedars |
| Mirefen | A duckboard that goes up and over, three frog lanterns under it |
| The Delf | A hoist, two sledgehammers crossed on it, a cut stone left hanging |
| Kingsrubble | Two castle gateposts: one has kept its roof and half the beam, the other is tied on with rope |
| The Ashlands | Two giants' swords crossed and tied over the road, smaller ones in a row by them (past the three torii) |
| Baht'at Moor | A hat rail between two stiles. You hand your hat in. One peg is free |
| Malhollow | A slot in white limestone with a stone jammed in the top |
| Brimstone Rocks | Stones stacked on stones, and a long one across |
| Howarth Edge | A dark pointed arch with the packhorses' bells on it |
| The Three Nabs | Dry-stone walls, an open gate, a shepherd's crook the height of a house, two sheep |
| Toffley | A roofed arch with lanterns and the pot |
| Saltcote | Two bobbins the size of chimneys, their thread carried over, the shuttle on top |
| Wharrdale | Four cloth trout on a line between bamboo poles |
| The Strid Woods | What is left of a priory arch, a warrior monk's beads hung where its top was |

Ballusbag has its own gates in its wall. A land the road is in for under 20 m gets none. The north road out of Ballusbag begins the Pale Acres with the torii
and field fence it already had. One threshold found no room: the Pale Acres from the Delf, where the road is a bridge (Ballusbag's side has one).

## Fingerposts

Thirteen, where roads meet. An arm points the way its road sets off and gives the metres **by road**; E reads it out, with what somebody has added. Four arms
have been corrected by hand (SHIPS, TEA, NOWHERE, NOT FAR).

## Milestones

Forty-four stones with a fox's face. The number is how far Ballusbag's hearth is by road, wherever you are: if they go down you are going home. Nobody says so.

## Soft ground

Puddles in the roads of Mirefen, the moor, the Edge, the Strid Woods and the Nabs; in Mirefen some have flags laid through them.

## Tall marks

Eight, one a land, 32 to 49 m high, drawn from up to 250 m off. Their lights do not fade in the fog.

The lookout's pine (Gibbet Wood), a frog balloon (Mirefen), the big kiln's stack (the Delf), the king's crown on a pole (Kingsrubble), a teapot that is a water tower
(Toffley), a street lamp for the whole moor (Howarth Edge), a sheep balloon (Hawton), a brush stood up to dry (Brimstone Rocks). Saltcote has its mill chimney,
Malhollow its cliff and the Ashlands the Ashgrave. Within 190 m of every fingerpost there is at least one.

## How it is made

- `tools/road_plan.py` works out where everything stands and writes `game/land/borders.json`. Crossings, distances and directions come from `Land.ROADS` and
  `Land.biome`; what is in the way from `tools/road_survey.txt`, `Land.PLACES`, the elflamps, the survey posts and `regions.json`. **Run it again after changing a road or
  building beside one** (its head says how to take the survey again). Junctions, arms, words and tall marks are tables at its top. `--map OUT.png` draws it all.
- `game/land/border_parts.gd` draws the pieces in code. They are not in `region_parts.bin` because fifteen models there would be about 100 KB of download and there
  were 30 to spend; as code they are 14 (16 with the plan and what stands them). A piece takes up to 35 ms to draw, so it is done about 1.5 ms a frame while the hero is still far off (`_fill`, `_rest`). Straight after a jump across the map they fill in over a few seconds.
- `game/land/borders.gd` stands them as a chunk is built (`regions.gd` `build` asks). A home or a camp on the spot takes it away. `STOPS` says what of a threshold
  stops a body: nothing within 1.9 m of the road's middle. Words are drawn within 17 m only.
- `--no-borders` leaves it all out.

## Check

`python3 tools/land_native.py run --until="PLAY done" --timeout=110 -- --autoplay=gather --delf-test --play=roads` (scenario `play-roads`): walks through each
threshold three times (middle and both sides), and holds every arm and number against the ember trail's own net of the roads, which the plan does not use.
Pictures: `land_native.py shot x.png --on="PLAY done" --wait=0 --timeout=590 -- --autoplay=gather --delf-test --play=roads --roads-pics=DIR[,nab,post3,far,views]`.

# The halls' entrances and the bosses' grounds

Desktop tier only; all of it is in the land's pack. The phone keeps the small red gate over its trapdoor (`dungeon_gate_look.gd`).

## The eight entrances (`game/land/gate_look.gd`)

Each hall has something of its own over its door, seen from about 110 m. All keep a small vermilion gate at the door, so that the map's mark
and the words "a red gate" stay true.

| Hall | What stands there |
|---|---|
| Still Water | a sluice with its paddle wound up off a black doorway, a wheel, a pool that keeps the moon, a stone heron on the pier |
| Court of the Old Pine | a pine that has sat down on a shrine |
| Lantern Vault | a strongroom's round door left open, under a leaning rack of lanterns |
| Hollow Drum | a war drum bigger than a house on its side in the rock, its skin burst, two sticks crossed over it |
| Paper Keep | a castle folded out of one sheet, screens, a seal, a crane on top |
| The Twelve Below | a ring stair, and a frame that the thirteenth stone hangs from |
| Glass Kiln | a climbing kiln, lit, with what it spat out standing round it |
| Midnight Noodle House | a stall on wheels that nobody gave leave to, with a large bowl on its roof and a trapdoor in front |

- **What tells you something**: the lamp on the gate is dark until the hall is known (30 m) and then lit. Once the hall is cleared, a jade light
  sits in one of four sockets on the lintel for each seal held.
- **What moves** (`Play.live(ow, "gates")`): the wheel, the hung stone, smoke and steam.
- **Where the door is**: nothing solid stands in front of z -1.3 in the door's own metres (its front is +z), and the camera sees the hero there.
- `LOOKS` holds each one's piece, its solids, where nothing may grow, and what moves. `ground` puts one in its chunk; it goes with the chunk.
  If the land's pack comes late, the old gate is drawn first and goes when the chunk is built again.

## The grounds of eight fights (`game/land/arenas.gd`)

A circle brushed on the earth and a ring of things, 7.6 m or more from where the boss stands. Before the fight the circle is open; after it
the gap is brushed shut, a knot of straw rope goes up, and something has changed.

| Boss | Round the ring | After |
|---|---|---|
| The Precentor, then the King | five points of a crown, the rest of it in the ground; candles | two points down, the candles out |
| The Drowned Abbess | crooked posts with green bells, rope and charms between, candles not lit | the candles are lit |
| Big Gaz | drums, red flags, fire baskets, broken spears | a drum and two flags down, the fires out |
| Jamsheed's appointment | a ledger on a chained desk, a cushion, lamps down both sides of the tower road, a stake a name | a stake down |
| The Dancing Bear | two empty benches under bunting, a tub, a hoop, a drum | the drum and the hoop over |
| The Peregrine | hawks' perches, dark flags | the flags are pale, one perch down |
| Rombald | one straw sandal, what his missus threw, footprints leaving | one rock fewer |
| The White Doe | stakes, a charm rope, low lamps | candles lit |

`RINGS` says where everything stands, in degrees (0 east, 90 south) and metres; a part's `when` is 0 always, 1 before, 2 after, 3 over on its back
afterwards. Whether a boss is beaten is read from its quest (`fell`); nothing is saved. Trees and rocks that grew inside are left out; gathering
spots and a place's own things stay. A ring is not put on land a clan or a home holds.

## The drawings

`tools/region_more/gates.py` and `arenas.py`, in the way of `tools/region_parts.py`. `python3 tools/gate_parts.py` writes `game/land/gates.bin`;
`--sheet OUT.png [name ...]` makes a picture to look at. They have a file of their own because it keeps only corners and faces, about a third of
the bytes; `gate_look.gd` `pile` works out the light and the ink line as it makes the mesh, one mesh for an entrance and one for a whole ring.

## Check

`play-gates` and `play-rings` (`play_gates_bot.gd`, `--play-part=halls|rings`, both without it; `--play=gates --live=gates`; the second also asks that E fights beside
every quest foe of the open land, whatever there is to read there). A hall's front is not put up where a camp or a home holds the ground, and goes as one is
founded (`taken`, `give_way`): the hall keeps its old, small entrance there, and the camp's gate is free. Pictures: `--play=gates --play-shot=king:turn=-30:won,twelve:far=40
--save=DIR` (words of each: `far`, `turn`, `up`, `aim`, `hero`, `hour`, `won`, `seals`).

# The Strid Woods and Boltby Priory

Owner, 23 Dec 2026: "dont let the playtest block development". After Toffley (the game's Ilkley, `docs/TOFFLEY.md`) the
map grows up the Wharr into the corner that was closed: the game's Bolton Abbey and the Strid, in the Medieval Ninja
Magic look. Why this one first: the corner is already inside the widened map and the river is there, so no bounds move.

## The land (`game/scripts/land.gd`)

Region `strid`, "The Strid Woods": x 220 to `STRID_X` (350), z `STRID_Z` (-205) to `EAST_Z` (-60). North = -z.
Deep green woodland, river mist, a mid-to-late game region (foes level 18).

- The Wharr (`WHARR`) now runs from (236,-212) south through (240,-150), (244,-110), (250,-60) to Toffley.
- **Boltby Priory**: level ground (1.2) within `PRIORY_R` 26 of `PRIORY` (292,-122). A ruined priory kept by warrior
  monks as a shrine-monastery: a roofless nave with tall pointed arches and an empty east window, a tiled-roof cloister
  and gatehouse still in use, a bell, a graveyard, stone lanterns, a torii on the pilgrims' road.
- **The Strid** at `STRID` (245.5,-92): where the whole river squeezes through a rock cleft a stride wide. Real legend:
  it looks jumpable, and nobody who falls in comes out. In game: a gauntlet of gritstone shelves over the water running
  about z -110 to -78, with jumps that get harder (2.5 m, 4 m, a double jump, a sprint jump), red rope marking the
  line, a cache at the far end, and the famous short stride itself as the first, easy-looking jump. Falling in the river
  puts the hero back on the bank (existing rule).
- **Barden Tower** (262,-174): a ruined hunting tower on the west bank side of the path, climbable inside by broken
  floors, the boss's place.
- **Valley of Desolation** (324,-164): a side valley with a waterfall, dead pines among live ones, the hermit's ground.
- Roads: Verbeia's altar (328,-28) to the priory gate (292,-114); priory to the Strid (254,-92) and up the bank to
  Barden Tower (262,-168); priory to the falls (322,-160).

## Places (`Land.PLACES`, ids fixed)

| id | what | where |
|---|---|---|
| priory (spot) | Boltby Priory, the ruined nave | (292,-122) |
| cloister (brazier = rest point) | Cloister Fire | (300,-116) |
| prior (npc) | Prior Moon, head of the warrior monks; calm, then filthy-mouthed | (288,-112) |
| agnes (npc) | Sister Agnes, the priory's drill sergeant | (303,-121) |
| kyle (npc) | Our Kyle, a lad who dares everyone to jump the Strid | (257,-95) |
| strid (spot) | The Strid | (252,-92) |
| barden (spot) | Barden Tower | (262,-174) |
| desolation (spot) | Valley of Desolation, the falls | (324,-164) |

## Foes

`sohei` Priory Sohei (warrior monk with a long blade, paper-white robe, indigo cowl) and `bellman` Bell Novice (rings
a hand bell: a caster). Fallen monks who broke their vows, outside the priory's walls. Boss: the White Doe of Barden
(legend of the white doe of Rylstone that walked to the priory): a spirit, jade magic, at Barden Tower.

New characters talk northern (Yorkshire) chav slang, crude, swearing allowed, mixed with epic mythic lore. Currency is garlic.

## Look

Ink #0D0F1A, indigo #2C3557, slate #69768F, paper #EFE7D2, pine #43654C, vermilion #D23A2A (about 10%; red rope marks a
climbable route), brass #D9A441, lantern amber #FFB347, spirit jade #3FE0B0 for magic only. No diamonds or kites, no
torn hems, closed ink line.

## Who builds what

`overworld_strid.gd` (lazy, `STEP_STRID` in `overworld_terrain.gd`): everything that stands in the corner; its `open(p)`
keeps the land's scatter off what it builds.

It is one mesh a chunk (shapes borrowed from `overworld_toff.gd`), one for water, one for lamps; both tiers share the solids. The
Strid's line: `EAST` to `WEST` (the stride), `FLAT` (4 m), `HIGH` (4.8 m up, double jump), down to the path, back north to the
first pair of red posts, then a sprint south to `STACK` (9.6 m, the chest `strid_chest`). The boss's ground is south of the
tower, z -174 to -160.

Pictures and climbs (`strid_bot.gd`, called from `delf_bot.gd`): `node tools/check.js --probe "--autoplay=gather --delf-test
--strid-shot=N" --viewport=1280x720 --shots=DIR`: 0 and 1 the Strid, 2 the run-up, 3 gatehouse, 4 the nave, 5 the priory from the
south, 6 cloister, 7 Barden Tower, 8 inside it, 9 the falls, 10 graves, 11 from above. `--strid-test` in its place makes every
jump, climbs the tower, walks the roads and looks at every place (`STRID <name> ok=`, 27 of them, then `STRID done`).
## Quests (`game/data/quests_strid.json`)

All four open after `a1_stair` and any one Toffley quest: Bet You Won't (Our Kyle), Vows, Broken (Sister Agnes, 5 of
`sohei` / `bellman`), The Empty Window and The White Doe (Prior Moon; the doe is the quest foe `white_doe` at Barden
Tower, then spare or end it). Check: `node tools/check.js strid-quests` (`toffq_bot.gd`).

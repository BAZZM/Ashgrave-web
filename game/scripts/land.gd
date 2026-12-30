class_name Land
extends RefCounted

const Look := preload("res://scripts/look.gd")  # debug art-direction looks (--look=a|b|c); off without the argument

const X_MIN := -220.0
const X_MAX := 620.0
const Z_MIN := -262.0
const Z_MAX := 200.0
const CHUNK := 40.0
const VILLAGE := Vector2(0, 20)
const VILLAGE_R := 44.0
const START := Vector3(0, 0, 34)
## The Delf's ledges (overworld_delf.gd): their middle, the level ground they stand on, and how far nothing else is strewn.
const DELF := Vector2(168, -28)
const DELF_Y := 2.2
const DELF_R := 34.0
## The treetop lookout in Gibbet Wood (overworld_canopy.gd): the same three.
const CANOPY := Vector2(-140, -60)
const CANOPY_Y := 1.6
const CANOPY_R := 31.0
## The King's keep in Kingsrubble (overworld_crown.gd): the same three.
const CROWN := Vector2(180, -220)
const CROWN_Y := 1.8
const CROWN_R := 33.0
## The drowned hamlet in Mirefen (overworld_mire.gd): the same three.
const MIRE := Vector2(-180, 140)
const MIRE_Y := 0.35
const MIRE_R := 32.0
## The Cinder Stair in the Ashlands (overworld_cinder.gd): the same three.
const CINDER := Vector2(48, -200)
const CINDER_Y := 1.4
const CINDER_R := 24.0
## The Proving Ground in the Pale Acres (overworld_prove.gd): the same three.
const PROVE := Vector2(26, -62)
const PROVE_Y := 1.35
const PROVE_R := 20.0
## The cache on each high place, by its chest's id: where it is and what a quest calls it (quests.gd, step `open`).
const HEIGHTS := {"prove_cache": [PROVE, "The Proving Ground"], "delf_cache": [DELF, "The Delf"], "canopy_cache": [CANOPY, "The lookout in Gibbet Wood"],
	"mire_cache": [MIRE, "The drowned hamlet"], "crown_cache": [CROWN, "The King's keep"], "cinder_cache": [CINDER, "The Cinder Stair"]}
## The archery ground across the road from it (butts.gd): nothing grows or prowls on it.
const BUTTS := Rect2(-43, -106, 22, 66)
const TOWER := Vector2(0, -236)
const TOWER_GATE := Vector2(0, -212)
const LAKE := Vector2(126, 132)
const LAKE_R := 38.0
const BRIDGE := Rect2(66, -6, 28, 6)
const STONES_Z := -150.0
const WATER_Y := -0.55

## The east land (23 Dec 2026, docs/TOFFLEY.md): the owner's village after Ilkley, as Ballusbag is after Skipton. It lies
## east of EAST_X and no further north than EAST_Z (north of that the fells are scenery, out of bounds). Toffley, the
## spa town, stands within SPA_R of SPA on the south bank of the Wharr; south of MOOR_Z the ground climbs MOOR_RISE to
## Baht'at Moor; the rest is Wharrdale, the valley. What stands there is built by overworld_toff.gd.
const EAST_X := 220.0
const EAST_Z := -60.0
const SPA := Vector2(330, 62)
const SPA_R := 38.0
const MOOR_Z := 104.0
const MOOR_RISE := 13.0
## The Wharr: down from the fells, past the town's north side and out to the east. Water within about 5 m of the line.
## The Strid Woods (23 Dec 2026, docs/STRID.md): the corner north of EAST_Z, up the Wharr from Toffley, as far east as
## STRID_X and north as STRID_Z. Boltby Priory stands on level ground within PRIORY_R of PRIORY; the Strid is where the
## river squeezes through rock at STRID. What stands there is built by overworld_strid.gd.
const STRID_X := 350.0
const STRID_Z := -205.0
const PRIORY := Vector2(292, -122)
const PRIORY_R := 26.0
const STRID := Vector2(245.5, -92)
## Saltcote (23 Dec 2026, docs/SALTCOTE.md): the mill town on the Wharr's north bank in Wharrdale, level ground within
## SALT_R of SALT. No region of its own: it is Wharrdale with a town on it, built by overworld_salt.gd.
const SALT := Vector2(406, -22)
const SALT_R := 28.0
## Brimstone Rocks (23 Dec 2026, docs/BRIMSTONE.md): the land east of BRIM_X, the game's Brimham Rocks. The rock towers
## stand on level ground (BRIM_Y) within BRIM_R of BRIM; the Wharr bends south round them along the moor's foot and leaves
## by the east edge. What stands there is built by overworld_brim.gd.
## The cities' new quarters (docs/CITIES.md): level ground as [middle, radius, height]. Toffley's Wells Road and Brook
## Street, Saltcote's Chapel Rise and Tenter Fields. Built by overworld_tcity.gd and overworld_scity.gd.
const WELLS := Vector2(268, 58)
const BROOK := Vector2(386, 60)
const CHAPEL := Vector2(368, -40)
const TENTER := Vector2(442, -38)
## The third quarters, on the Wharr's two banks (docs/CITIES.md, "Round five"): Toffley's Lido Bank and Saltcote's Dye Wharf.
const LIDO := Vector2(286, 22)
const DYEWHARF := Vector2(442, 4)
const PADS := [[WELLS, 20.0, 1.0], [BROOK, 20.0, 1.0], [CHAPEL, 16.0, 1.1], [TENTER, 16.0, 1.1], [LIDO, 11.0, 0.8], [DYEWHARF, 14.0, 0.8]]
const BRIM_X := 460.0
const BRIM := Vector2(540, -4)
const BRIM_R := 46.0
const BRIM_Y := 2.0
## Howarth Edge (24 Dec 2026, docs/HOWARTH.md): the land south of the old edge (Z_MAX) on the east side, as far as EDGE_X and
## Z_FAR; the game's Haworth. Baht'at Moor runs on over it and falls away south-west to the valley (edge_drop): Howarth's one
## street climbs that fall from STREET_END up to STREET_TOP, where the parsonage stands. East of it the moor lies under the
## Wuthering, a mist that the stone lanterns LAMPS clear for good within LAMP_R of each once lit (edge_lit; the save's
## `edge_lamps`), as far as the ruined farm at WITHENS. What stands there is built by overworld_edge.gd.
const Z_FAR := 340.0
const EDGE_X := 500.0
const HOWARTH := Vector2(300, 292)
## The Three Nabs (24 Dec 2026, docs/NABS.md): the corner south of Brimstone Rocks and east of the Edge (x past EDGE_X, as far
## as X_MAX and Z_FAR); the game's Three Peaks. Three hills NABS ([middle, radius, height, name]) stand round the village
## of HAWTON, where the fell race starts and ends at the inn's clock (NAB_CLOCK). The round goes by the cairn on each
## hill in NAB_ROUND's order and under the middle arch of the viaduct (ARCH_A to ARCH_B, the gate at ARCH_GATE). BOGS
## ([middle, radius]) are the wet ground that slows a runner. What stands there is overworld_nab.gd's, the race nab_race.gd's.
const HAWTON := Vector2(524, 302)
const HAWTON_R := 16.0
const HAWTON_Y := 13.6
const NAB_CLOCK := Vector2(522, 295.5)
const NABS := [[Vector2(538, 236), 24.0, 15.0, "Whern Nab"], [Vector2(594, 232), 21.0, 18.0, "Pen Nab"], [Vector2(598, 306), 23.0, 13.0, "Ingle Nab"]]
const ARCH_A := Vector2(546, 268)
const ARCH_B := Vector2(590, 268)
const ARCH_GATE := Vector2(568, 268)
const NAB_ROUND := [Vector2(538, 236), Vector2(594, 232), Vector2(568, 268), Vector2(598, 306)]
const BOGS := [[Vector2(566, 244), 7.0], [Vector2(584, 286), 6.0], [Vector2(556, 300), 6.5]]
## The two south villages' new quarters (docs/CITIES.md, "Round three"), as PADS: level to within 1.5 m of the radius, eased out over the
## next 9. Hawton's Tup Mart lies on the Nabs' side of the line for the region's name, foes and mist (biome). Built by overworld_hcity.gd.
const MART := Vector2(495.5, 296)
const MART_R := 13.0
const MART_Y := 13.5
const INKPEN := Vector2(271, 289)
const INKPEN_R := 13.0
const INKPEN_Y := 7.9
const SOUTH_PADS := [[MART, MART_R, MART_Y], [INKPEN, INKPEN_R, INKPEN_Y]]
## The Nowt Sea (27 Dec 2026, docs/NINJA_CRUISER.md): the land's east side ends in it all the way down (`shore`). QUAY is where
## the road from Hawton comes down to it; SHIP is the middle of the ninja cruiser Midnight, moored off it with her bow north.
## Her deck, the stair up her side, the landing stage and the jetty are ground here (`deck`), drawn by game/sea/.
const QUAY := Vector2(632, 268)
const SHIP := Vector2(702, 268)
const SHIP_DECK := 9.0
const STREET_X := 300.0
const STREET_TOP := 262.0
const STREET_END := 318.0
const WITHENS := Vector2(452, 246)
const WITHENS_R := 12.0
const WITHENS_Y := 15.0
const LAMP_R := 11.0
const LAMP_HOME := Vector2(306, 256)
const LAMPS := [Vector2(318, 250), Vector2(331, 240), Vector2(345, 229), Vector2(360, 236), Vector2(374, 247), Vector2(388, 240),
	Vector2(400, 227), Vector2(414, 232), Vector2(426, 243), Vector2(439, 237)]
## Malhollow (23 Dec 2026, docs/MALHOLLOW.md): the corner east of STRID_X and north of EAST_Z, the game's Malham Cove.
## North of COVE_Z the ground is a limestone plateau COVE_TOP high (cove_edge says how far inside its rim a point is). Three
## things are cut into it: the Cove, a bite COVE_R round COVE; Gordle Scar, a gorge SCAR_HALF either side of SCAR.x running
## north from the rim to SCAR_END, its floor level at SCAR_Y; and the stair, a ramp STAIR_HALF either side of STAIR_X from
## the rim up to STAIR_END. The cliff faces, ledges and people are overworld_cove.gd's.
const COVE := Vector2(450, -140)
const COVE_R := 38.0
const COVE_Z := -140.0
const COVE_TOP := 24.0
const COVE_WEST := 356.0
const SCAR := Vector2(560, -140)
const SCAR_HALF := 7.0
const SCAR_END := -182.0
const SCAR_Y := 1.5
const STAIR_X := 396.0
const STAIR_HALF := 4.0
const STAIR_END := -190.0
const WHARR := [Vector2(236, -212), Vector2(240, -150), Vector2(244, -110), Vector2(250, -60), Vector2(262, -22), Vector2(290, 8), Vector2(340, 20), Vector2(400, 10), Vector2(462, 22),
	Vector2(486, 40), Vector2(520, 72), Vector2(570, 84), Vector2(626, 76)]

const ROADS := [
	[Vector2(0, 20), Vector2(0, -210)],
	[Vector2(0, 16), Vector2(60, -3), Vector2(100, -3), Vector2(126, -14)],
	[Vector2(126, -14), Vector2(132, -90), Vector2(124, -170)],
	[Vector2(0, 20), Vector2(-70, 6), Vector2(-150, -10)],
	[Vector2(0, 24), Vector2(-20, 58), Vector2(-20, 84), Vector2(-90, 140)],
	[Vector2(8, 30), Vector2(46, 58), Vector2(46, 80), Vector2(70, 90), Vector2(89, 114)],
	[Vector2(-110, 67), Vector2(-70, 64), Vector2(-30, 63.5), Vector2(-20, 63.5)],
	# Ballusbag's own streets: Castle Street (market to the keep), the ginnel to the quay gate and jetty, the wharf.
	[Vector2(0, -13), Vector2(-15, -13)],
	[Vector2(17, 36.6), Vector2(19, 50), Vector2(22, 60), Vector2(22, 64)],
	[Vector2(46, 80), Vector2(38, 85.8), Vector2(12, 85.8)],
	# The east land: the Toffley road from the Delf road's end, through the town (the Grove) and up to the Cow and Calf;
	# Brook Street over the packhorse bridge to Verbeia's altar; the path up past the baths to the stones on the moor top.
	[Vector2(126, -14), Vector2(160, 24), Vector2(205, 46), Vector2(250, 56), Vector2(296, 60), Vector2(330, 62), Vector2(366, 66), Vector2(388, 96), Vector2(390, 128)],
	[Vector2(330, 62), Vector2(322, 30), Vector2(322, 4), Vector2(328, -28)],
	# Howarth Edge: the packhorse way from the Cow and Calf road's end, round the east end of the rocks and over the moor top to the
	# head of Howarth's street, and down the street to the valley bottom. (West of the rocks a road runs into the Calf and two cottages.
	# It must join the other roads: the guide and the quest robot route by them.)
	[Vector2(390, 128), Vector2(422, 134), Vector2(422, 163), Vector2(346, 204), Vector2(316, 238), Vector2(300, 262), Vector2(300, 318), Vector2(322, 330)],
	# The Three Nabs: the rim road from the foot of Howarth's street along the moor's south edge to Hawton.
	[Vector2(322, 330), Vector2(380, 331), Vector2(440, 328), Vector2(490, 320), Vector2(516, 308), Vector2(524, 302)],
	# The way down from Hawton to the quay, round the bogs and under the last of Batty Arches.
	[Vector2(524, 302), Vector2(540, 305), Vector2(549, 291), Vector2(562, 285), Vector2(574, 276), Vector2(592, 275), Vector2(606, 268), Vector2(638, 268)],
	# The Strid Woods: the pilgrims' road from Verbeia's altar to the priory, the path down to the Strid and on up the
	# bank to Barden Tower, and the track into the Valley of Desolation.
	[Vector2(328, -28), Vector2(318, -70), Vector2(300, -100), Vector2(292, -114)],
	[Vector2(284, -122), Vector2(266, -104), Vector2(254, -92), Vector2(256, -130), Vector2(262, -168)],
	[Vector2(298, -128), Vector2(312, -146), Vector2(322, -160)],
	# Saltcote: the mill road from Verbeia's altar along the north bank, through the town's main street to the mill gate.
	[Vector2(328, -28), Vector2(352, -24), Vector2(380, -22), Vector2(406, -22), Vector2(406, -4)],
	[Vector2(330, 62), Vector2(322, 98), Vector2(318, 120), Vector2(330, 160), Vector2(343, 172)],
	# Brimstone Rocks: the crag road from Saltcote's main street east to the hermits' camp at the Writing Desk, and the
	# path from the camp round the foot of the rocks to the springs.
	[Vector2(406, -22), Vector2(436, -22), Vector2(466, -14), Vector2(498, -2)],
	[Vector2(498, -2), Vector2(508, 14), Vector2(524, 26), Vector2(536, 28)],
	# Malhollow: the drove road north from the crag road to the shepherd's fire in the mouth of the Cove and on to the
	# cliff's foot; the beck path east past Jenny's Foss to the Scar; the stair up the plateau and along it to the Pavement.
	[Vector2(436, -22), Vector2(440, -60), Vector2(446, -96), Vector2(446, -130), Vector2(450, -166)],
	[Vector2(446, -130), Vector2(480, -116), Vector2(505, -108), Vector2(540, -118), Vector2(560, -128)],
	[Vector2(446, -130), Vector2(412, -131), Vector2(396, -138), Vector2(396, -192), Vector2(425, -195), Vector2(450, -191)],
	# Brook Street's market quarter (docs/CITIES.md): from the Cow and Calf road's bend, between the arcade and the guildhall.
	[Vector2(366, 66), Vector2(376, 61), Vector2(401, 61)],
	# Saltcote's new quarters (docs/CITIES.md): Chapel Rise's lane up from the mill road to the chapel door, and the way from the crag
	# road's fork into the market square of the Tenter Fields.
	[Vector2(368, -22.86), Vector2(368, -42.4)],
	[Vector2(436, -22), Vector2(443.5, -31)],
	# Howarth's and Hawton's new quarters (docs/CITIES.md): off the street between the last cottage and the Black Bull into Inkpen Yard; off
	# the rim road up to the Tup Mart's ring.
	[Vector2(300, 300), Vector2(288.5, 300), Vector2(280.5, 295.5)],
	[Vector2(500, 315.385), Vector2(500.5, 305.5)],
	# Lido Bank's (docs/CITIES.md): from the bridge's foot along the Wharr, between the water and the manor's bank.
	[Vector2(322, 30), Vector2(316.4, 26.8), Vector2(314.6, 23), Vector2(300, 23.8), Vector2(293.6, 23.6)],
	# The Dye Wharf's (docs/CITIES.md, "Round five"): down from the crag road's fork, round the elflamp by it.
	[Vector2(436, -22), Vector2(434.8, -16), Vector2(438, -7), Vector2(440, 0)],
]

## The canal (docs: plans/SKIPTON_PLAN.md, phase 1): a cut from Mirefen's edge, past the lock, through the
## Ballusbag basin and into the river. Water within about 4 m of the line (or of the basin's ellipse).
const CANAL := [Vector2(-112, 76), Vector2(-70, 72), Vector2(-30, 71), Vector2(24, 74), Vector2(75, 64), Vector2(99, 55)]
const BASIN := Vector2(24, 74)
const BASIN_AXES := Vector2(12, 4)
## A canal distance counts this many times a river distance, so the river's carve, shore and bank rules give a narrower cut.
const CANAL_K := 1.5
## Walkable decks over water: the river bridge (BRIDGE, kept first), the south-west and south-east road bridges over the
## canal, the lock's footbridge and the basin jetty. Their deck height is 0.75, or the ground where that is higher.
const BRIDGES := [BRIDGE, Rect2(-23, 63.5, 6, 16), Rect2(43, 61.7, 6, 16), Rect2(-72, 64, 4, 16), Rect2(20, 63, 4, 9), Rect2(319, 5, 6, 22)]
const LOCK_X := -70.0

## The town wall: a ring around Ballusbag with a gap at each road and at the quay. GATES are angles atan2(z - 20, x).
const WALL_R := 46.0
const WALL_HALF := 0.9
const GATE_HALF := 0.1
const GATES := [-1.5708, -0.3896, -2.9442, 2.0217, 0.7069, 1.0721]
const KEEP := Vector2(-22, -14)
const STALLS := [Vector2(-7, -2), Vector2(7, -2), Vector2(-7, -10), Vector2(7, -10)]
## District names shown on the map, with where each label sits.
const DISTRICTS := [["Market", 0, -6], ["Castle Ward", -22, -24], ["Craft Ward", -26, 14], ["Canal Ward", 24, 88], ["Residential", 18, 40]]

## Region colour scripts, Art Bible section 3 (G1). Colours are sRGB hex. ground: vertex colour of the
## terrain; fog: fog and horizon colour; key: sun colour by day; amb: flat ambient colour.
## The Meadows, The Scar and The Old Ruins have no bible row: the Meadows sit a little cooler than
## Hearthvale, the Scar is Hearthvale's earth with the green taken out, the Ruins are a grey-blue stone.
const BIOMES := {
	"village": {"name": "Ballusbag", "ground": Color("#5E6B38"), "fog": Color("#918E85"), "key": Color("#FFE2B8"), "amb": Color("#8795A8"), "foe": ""},
	"meadow": {"name": "The Pale Acres", "ground": Color("#5A6B3C"), "fog": Color("#888D85"), "key": Color("#F5E6C4"), "amb": Color("#7E8FA4"), "foe": "thrall", "aid": "mender", "beast": "deer"},
	"forest": {"name": "Gibbet Wood", "ground": Color("#445A40"), "fog": Color("#4A5F54"), "amb_k": 1.7, "key": Color("#DDE8C4"), "amb": Color("#7C9186"), "foe": "bandit", "aid": "herbalist", "alt": "poacher", "beast": "deer"},
	"marsh": {"name": "Mirefen", "ground": Color("#4A4634"), "fog": Color("#66756E"), "key": Color("#E6E2D0"), "amb": Color("#6A7C82"), "foe": "wight", "aid": "chanter", "alt": "hexer", "beast": "boar"},
	"quarry": {"name": "The Delf", "ground": Color("#5A5248"), "fog": Color("#76706A"), "key": Color("#F0E2C8"), "amb": Color("#77716E"), "foe": "brute", "aid": "bonesetter"},
	"ruins": {"name": "Kingsrubble", "ground": Color("#4F4F4A"), "fog": Color("#5F6068"), "key": Color("#D9DDE6"), "amb": Color("#5E6472"), "foe": "keeper", "aid": "sutra", "alt": "seer"},
	"ashlands": {"name": "The Ashlands", "ground": Color("#504D4C"), "fog": Color("#4A3A36"), "key": Color("#DDD5D0"), "amb_k": 1.7, "amb": Color("#666565"), "foe": "pyre", "aid": "tender"},
	"spa": {"name": "Toffley", "ground": Color("#66703C"), "fog": Color("#9A968C"), "key": Color("#FFE6C0"), "amb": Color("#8C99AA"), "foe": ""},
	"dale": {"name": "Wharrdale", "ground": Color("#52703A"), "fog": Color("#8A968C"), "key": Color("#F2E8C6"), "amb": Color("#7E93A0"), "foe": "", "beast": "deer"},
	"strid": {"name": "The Strid Woods", "ground": Color("#3E5A3C"), "fog": Color("#6E8478"), "key": Color("#E6EBD2"), "amb": Color("#6E8C82"), "foe": "sohei", "alt": "bellman", "beast": "deer"},
	"edge": {"name": "Howarth Edge", "ground": Color("#4E4654"), "fog": Color("#8E8C98"), "key": Color("#DCDCE6"), "amb": Color("#74748C"), "foe": "gytrash", "alt": "barguest"},
	"nab": {"name": "The Three Nabs", "ground": Color("#56603E"), "fog": Color("#8E968C"), "key": Color("#F2ECD0"), "amb": Color("#7E8C96"), "foe": "rustler", "alt": "boggart", "beast": "deer"},
	"brim": {"name": "Brimstone Rocks", "ground": Color("#5E5A44"), "fog": Color("#8C8A7C"), "key": Color("#F2E4C0"), "amb": Color("#7C7E8E"), "foe": "cragrat", "alt": "crowlad"},
	"cove": {"name": "Malhollow", "ground": Color("#707C6E"), "fog": Color("#9AA6B4"), "key": Color("#EEF0E6"), "amb": Color("#8490A4"), "foe": "drumlad", "alt": "gryker", "beast": "deer"},
	"moor": {"name": "Baht'at Moor", "ground": Color("#5C4A56"), "fog": Color("#7C7684"), "key": Color("#E8DCD6"), "amb": Color("#77708A"), "foe": "hatless", "alt": "slinger", "beast": "deer"},
}

## BOOOKINESS (overworld_booky.gd): each region's level 0-3, set when the land loads and as it rises.
## A level moves the ground toward HEAL (warmer, greener) and the sky toward Ballusbag's, a third per level,
## and calms the region's foes (NOTICE: how near a foe spots you, by level; 0 = never starts a fight).
static var booky := {}
const BOOKY_NAMES := ["WELL BOOKY", "A BIT BOOKY", "LESS BOOKY", "FUCKING CHILLINGGGGG"]
const HEAL := {"meadow": Color("#6E8A3E"), "forest": Color("#4E7A3A"), "marsh": Color("#5C6E3A"), "quarry": Color("#6E6A48"),
	"ruins": Color("#5C6A4C"), "ashlands": Color("#5E5C48"), "moor": Color("#7A5E86"), "strid": Color("#4E7A46"), "brim": Color("#74783E"), "cove": Color("#7E9A62"), "edge": Color("#6E5E7E"), "nab": Color("#7C9A4E")}
const NOTICE := [11.0, 8.0, 5.0, 0.0]
const LEASH := [30.0, 22.0, 15.0, 0.0]


static func heal(b: String) -> float:
	return float(booky.get(b, 0)) / 3.0


static func healed(b: String, c: Color) -> Color:
	return c.lerp(HEAL[b], heal(b)) if HEAL.has(b) and booky.get(b, 0) > 0 else c


## The aggro level of a region's foes: the Ashlands always fight.
static func calm_level(b: String) -> int:
	return 0 if b == "ashlands" else int(booky.get(b, 0))

## Road and shore blends in ground_color_with: Dirt trail light (bible 2.1) and a muddy shore.
const ROAD_COLOR := Color("#8A7552")
const SHORE_COLOR := Color("#5A5238")

## The land's foes are data: the "wild" table of game/data/foes.json (docs/CONTENT_DATA.md).
static var FOES: Dictionary = Content.dict("foes", "wild")

const NODES := {
	"oak": {"skill": "woodcutting", "level": 1, "mat": "oak_log", "xp": 22, "charges": 4, "verb": "CHOP", "label": "Oak", "tool": "axe"},
	"pine": {"skill": "woodcutting", "level": 15, "mat": "pine_log", "xp": 55, "charges": 4, "verb": "CHOP", "label": "Pine", "tool": "axe"},
	"ashwood": {"skill": "woodcutting", "level": 40, "mat": "ash_log", "xp": 130, "charges": 3, "verb": "CHOP", "label": "Ashwood", "tool": "axe"},
	"copper": {"skill": "mining", "level": 1, "mat": "copper_ore", "xp": 24, "charges": 4, "verb": "MINE", "label": "Copper rock", "tool": "pick"},
	"iron": {"skill": "mining", "level": 15, "mat": "iron_ore", "xp": 58, "charges": 4, "verb": "MINE", "label": "Iron rock", "tool": "pick"},
	"ember": {"skill": "mining", "level": 40, "mat": "ember_ore", "xp": 140, "charges": 3, "verb": "MINE", "label": "Ember vein", "tool": "pick"},
	"trout": {"skill": "fishing", "level": 1, "mat": "trout", "xp": 26, "charges": 6, "verb": "FISH", "label": "Trout run", "tool": ""},
	"pike": {"skill": "fishing", "level": 20, "mat": "pike", "xp": 65, "charges": 6, "verb": "FISH", "label": "Pike shallows", "tool": ""},
	"cinderfish": {"skill": "fishing", "level": 45, "mat": "cinderfish", "xp": 150, "charges": 5, "verb": "FISH", "label": "Cinderfish pool", "tool": ""},
	"marigold": {"skill": "foraging", "level": 1, "mat": "marigold", "xp": 20, "charges": 1, "verb": "PICK", "label": "Hearthbloom", "tool": ""},
	"bogroot": {"skill": "foraging", "level": 20, "mat": "bogroot", "xp": 60, "charges": 1, "verb": "PICK", "label": "Bogroot", "tool": ""},
	"ashbloom": {"skill": "foraging", "level": 40, "mat": "ashbloom", "xp": 140, "charges": 1, "verb": "PICK", "label": "Ashbloom", "tool": ""},
}

const NOT_HERE := ["flag:sea_drawn=1"]
const PLACES := [
	{"id": "smith", "type": "smith", "pos": Vector2(-14, 8), "label": "Brannoc the Smith", "r": 4.0},
	{"id": "anvil", "type": "station", "skill": "smithing", "pos": Vector2(-19, 13), "label": "Anvil", "r": 2.0},
	{"id": "range", "type": "station", "skill": "cooking", "pos": Vector2(14, 6), "label": "Scran Fire", "r": 2.5},
	{"id": "alchemy", "type": "station", "skill": "alchemy", "pos": Vector2(20, 22), "label": "Alchemy table", "r": 2.5},
	{"id": "fletch", "type": "station", "skill": "fletching", "pos": Vector2(-22, 28), "label": "Fletching bench", "r": 2.5},
	{"id": "store", "type": "store", "pos": Vector2(12, 36), "label": "The Fence", "r": 3.0},
	{"id": "task", "type": "task", "pos": Vector2(-8, 40), "label": "Tally Post", "r": 3.0},
	{"id": "hearth", "type": "brazier", "pos": Vector2(0, 22), "label": "Hearth", "r": 3.0},
	{"id": "camp_fire", "type": "station", "skill": "cooking", "pos": Vector2(85, 110), "label": "Tam's Fire", "r": 3.0},
	{"id": "scar_anvil", "type": "station", "skill": "smithing", "pos": Vector2(132, -22), "label": "Quarry anvil", "r": 3.0},
	{"id": "stones", "type": "stones", "pos": Vector2(60, -150), "label": "Slippy Stones", "r": 3.0},
	{"id": "tower", "type": "tower", "pos": TOWER_GATE, "label": "The Ashgrave", "r": 8.0},

	{"id": "elder", "type": "npc", "pos": Vector2(5, 27), "label": "Elder Maren", "r": 2.5},
	{"id": "alchemist", "type": "npc", "pos": Vector2(23, 25), "label": "Sister Wren", "r": 2.5},
	{"id": "fisher", "type": "npc", "pos": Vector2(88, 113.5), "label": "Old Tam", "r": 2.5},
	{"id": "ranger", "type": "npc", "pos": Vector2(-146, -7), "label": "Warden Isolde", "r": 3.0},
	{"id": "nan", "type": "npc", "pos": Vector2(-50, 4), "label": "Nan Harrow", "r": 2.5},
	{"id": "oswin", "type": "npc", "pos": Vector2(116, -166), "label": "Keeper Oswin", "r": 2.5},
	{"id": "hobb", "type": "npc", "pos": Vector2(-8, 24), "label": "Old Hobb", "r": 2.5},
	{"id": "kayleigh", "type": "npc", "pos": Vector2(-14, 30), "label": "Kayleigh", "r": 2.5},
	{"id": "ketch", "type": "npc", "pos": Vector2(36, 58), "label": "Brother Ketch", "r": 2.5},
	{"id": "dunn", "type": "npc", "pos": Vector2(-100, 6), "label": "Ledger Dunn", "r": 2.5},
	{"id": "tyler", "type": "npc", "pos": Vector2(104, -172), "label": "Tyler", "r": 2.5},
	{"id": "daz", "type": "npc", "pos": Vector2(52, 4), "label": "Daz the Pedlar", "r": 2.5},
	{"id": "gerald", "type": "butts", "pos": Vector2(-26, -52.5), "label": "Gerald", "r": 2.5},
	{"id": "maureen", "type": "butts", "pos": Vector2(-38, -94), "label": "Maureen", "r": 2.5},
	{"id": "shrine", "type": "spot", "pos": Vector2(-92, 143), "label": "Mire shrine", "r": 4.0},
	{"id": "altar", "type": "spot", "pos": Vector2(126, -174), "label": "Broken altar", "r": 4.0},
	{"id": "circle", "type": "spot", "pos": Vector2(44, 104), "label": "Standing stones", "r": 7.0},
	{"id": "watch", "type": "spot", "pos": Vector2(-64, -72), "label": "Fallen watchtower", "r": 5.0},
	# Act 3 (docs/story/ACT3_PLAN.md): where its quest foes stand (foes.json `quest`, quest_foes.gd). `gate` is the
	# tower road just short of the gate; the gate itself is the place `tower`.
	{"id": "bell", "type": "spot", "pos": Vector2(-104, 152), "label": "The Drowned Bell", "r": 4.5},
	{"id": "glass", "type": "spot", "pos": Vector2(-46, -166), "label": "The Glass Fields", "r": 11.0},
	{"id": "throne", "type": "spot", "pos": Vector2(138, -186), "label": "Crown's Ruin", "r": 5.0},
	{"id": "gate", "type": "spot", "pos": Vector2(0, -192), "label": "The Tower Road", "r": 4.0},
	# Big Gaz, spared, by the hearth he was thrown out from. `when` (Quests.cond, all of them) is asked as his chunk
	# is built: until it holds he is not there at all.
	{"id": "gaz_npc", "type": "npc", "pos": Vector2(7, 17), "label": "Big Gaz", "r": 2.5},
	# The east land (docs/TOFFLEY.md). Toffley: the tea house on the Grove, the manor on the old fort, the three crosses.
	{"id": "teahouse", "type": "station", "skill": "cooking", "pos": Vector2(342, 54), "label": "Tea House Range", "r": 2.5},
	{"id": "hetty", "type": "npc", "pos": Vector2(345.5, 57), "label": "Hetty Fancy", "r": 2.5},
	{"id": "maryjane", "type": "npc", "pos": Vector2(316, 70), "label": "Mary Jane", "r": 2.5},
	{"id": "manor", "type": "spot", "pos": Vector2(306, 40), "label": "Olicana Manor", "r": 5.0},
	{"id": "crosses", "type": "spot", "pos": Vector2(340, 36), "label": "The Three Crosses", "r": 4.0},
	{"id": "verbeia", "type": "spot", "pos": Vector2(334, -34), "label": "Verbeia's Altar", "r": 4.0},
	# The moor: the baths on its edge, the Cow and Calf over the town, the carved stones, the circle and the giants' ground.
	{"id": "baths", "type": "brazier", "pos": Vector2(318, 126), "label": "Whitewell Baths", "r": 3.0},
	{"id": "butterfield", "type": "npc", "pos": Vector2(322.5, 123), "label": "Butterfield", "r": 2.5},
	{"id": "cowcalf", "type": "spot", "pos": Vector2(392, 138), "label": "The Cow and Calf", "r": 9.0},
	{"id": "wesley", "type": "npc", "pos": Vector2(383, 149), "label": "Wesley", "r": 2.5},
	{"id": "tarn", "type": "spot", "pos": Vector2(292, 140), "label": "The Tarn", "r": 9.0},
	{"id": "badger", "type": "spot", "pos": Vector2(262, 156), "label": "Badger Stone", "r": 3.5},
	{"id": "nebstone", "type": "spot", "pos": Vector2(300, 188), "label": "Neb Stone", "r": 3.5},
	{"id": "pancake", "type": "spot", "pos": Vector2(424, 132), "label": "Pancake Stone", "r": 3.5},
	{"id": "apostles", "type": "spot", "pos": Vector2(346, 180), "label": "The Twelve Gobshites", "r": 8.0},
	{"id": "skirtful", "type": "spot", "pos": Vector2(420, 176), "label": "Skirtful of Stones", "r": 5.0},
	{"id": "missus", "type": "npc", "pos": Vector2(414, 170), "label": "Rombald's Missus", "r": 3.0},
	# Saltcote (docs/SALTCOTE.md): the east's workshop town. Every craft's station in one mill yard, a fence, a rest fire.
	{"id": "salt_fire", "type": "brazier", "pos": Vector2(410, -16), "label": "Mill Yard Fire", "r": 3.0},
	{"id": "salt_anvil", "type": "station", "skill": "smithing", "pos": Vector2(394, -12), "label": "Mill Forge", "r": 2.5},
	{"id": "salt_vats", "type": "station", "skill": "alchemy", "pos": Vector2(418, -10), "label": "Dye Vats", "r": 2.5},
	{"id": "salt_bench", "type": "station", "skill": "fletching", "pos": Vector2(420, -26), "label": "Bobbin Bench", "r": 2.5},
	{"id": "salt_range", "type": "station", "skill": "cooking", "pos": Vector2(392, -32), "label": "Canteen Range", "r": 2.5},
	{"id": "salt_store", "type": "store", "pos": Vector2(398, -26), "label": "The Tally Shop", "r": 3.0},
	{"id": "titus", "type": "npc", "pos": Vector2(402, -10), "label": "Titus Brass", "r": 2.5},
	{"id": "nell", "type": "npc", "pos": Vector2(415, -13), "label": "Nell the Dyer", "r": 2.5},
	{"id": "baz", "type": "npc", "pos": Vector2(414, -30), "label": "Shuttle Baz", "r": 2.5},
	{"id": "mill", "type": "spot", "pos": Vector2(406, 0), "label": "Saltcote Mill", "r": 5.0},
	{"id": "weir", "type": "spot", "pos": Vector2(388, 4), "label": "The Weir", "r": 4.0},
	# The cities' new quarters (docs/CITIES.md). Toffley: Wells Road in the west, Brook Street in the east.
	{"id": "pump", "type": "spot", "pos": Vector2(268, 50.3), "label": "The Pump Pagoda", "r": 4.0},
	{"id": "ada", "type": "npc", "pos": Vector2(272.9, 52.7), "label": "Ada Pumphrey", "r": 2.5},
	{"id": "dojo", "type": "spot", "pos": Vector2(260.4, 69.6), "label": "Toffley Dojo", "r": 4.5},
	{"id": "sensei", "type": "npc", "pos": Vector2(263.0, 67.2), "label": "Sensei Ackroyd", "r": 2.5},
	{"id": "toff_fire", "type": "brazier", "pos": Vector2(277, 65.6), "label": "Wells Road Hearth", "r": 3.0},
	{"id": "brook_store", "type": "store", "pos": Vector2(383.75, 55.4), "label": "Brook Street Arcade", "r": 3.0},
	{"id": "brook_anvil", "type": "station", "skill": "smithing", "pos": Vector2(399.2, 55.2), "label": "Arcade Forge", "r": 2.5},
	{"id": "winnie", "type": "npc", "face": Vector2(382.5, 60), "pos": Vector2(382.5, 66.4), "label": "Winnie Tatters", "r": 2.5},
	{"id": "guildhall", "type": "spot", "pos": Vector2(391.6, 66.4), "label": "Toffley Guildhall", "r": 4.0},
	{"id": "gideon", "type": "npc", "pos": Vector2(388, 66.6), "label": "Alderman Proud", "r": 2.5},
	{"id": "toff_board", "type": "board", "pos": Vector2(400.5, 64.7), "label": "Brook Street Notices", "r": 2.5},
	{"id": "lido", "type": "spot", "pos": Vector2(281.8, 25.0), "label": "The Lido Plunge", "r": 4.0},
	{"id": "olive", "type": "npc", "face": Vector2(294, 26), "pos": Vector2(290.9, 22.0), "label": "Olive Plunkett", "r": 2.5},
	{"id": "horace", "type": "npc", "face": Vector2(294, 26), "pos": Vector2(293.5, 20.2), "label": "Horace Parkin", "r": 2.5},
	# Saltcote: Chapel Rise in the west, the Tenter Fields in the east.
	{"id": "chapel", "type": "spot", "pos": Vector2(366, -44.6), "label": "Chapel of the Quiet Shuttle", "r": 4.0},
	{"id": "enoch", "type": "npc", "pos": Vector2(371.4, -43.8), "label": "Brother Enoch", "r": 2.5},
	{"id": "school", "type": "spot", "pos": Vector2(375.4, -37.2), "label": "The Ragged School", "r": 3.5},
	{"id": "pegg", "type": "npc", "pos": Vector2(377.6, -35.4), "label": "Miss Pegg", "r": 2.5},
	{"id": "tenter", "type": "spot", "pos": Vector2(449.1, -37.2), "label": "The Tenter Fields", "r": 5.0},
	{"id": "silas", "type": "npc", "pos": Vector2(449.3, -44.2), "label": "Silas Tenterhook", "r": 2.5},
	{"id": "salt_cross", "type": "spot", "pos": Vector2(446.3, -30.6), "label": "Saltcote Market Cross", "r": 3.5},
	{"id": "ottoline", "type": "npc", "pos": Vector2(445.2, -27), "label": "Ottoline Brass", "r": 2.5},
	{"id": "salt_board", "type": "board", "pos": Vector2(450.3, -32.4), "label": "Market Cross Notices", "r": 2.5},
	# Where the cities' three fights are (docs/CITIES.md, "The three fights"); each foe stands a few steps off its place.
	{"id": "chair_rank", "type": "spot", "pos": Vector2(294, 79), "label": "The Bath-chair Rank", "r": 3.5},
	{"id": "knock_rest", "type": "spot", "pos": Vector2(457, -59), "label": "The Knocker's Rest", "r": 3.5},
	{"id": "wharf_vats", "type": "spot", "pos": Vector2(448.6, 4.0), "label": "The Dye Wharf", "r": 3.5},
	{"id": "mordant", "type": "npc", "face": Vector2(440, 0), "pos": Vector2(444.2, 3.5), "label": "Dolly Mordant", "r": 2.5},
	{"id": "bywater", "type": "npc", "face": Vector2(440, 0), "pos": Vector2(435.8, 5.2), "label": "Walt Bywater", "r": 2.5},
	{"id": "mayoring", "type": "spot", "pos": Vector2(408, 104), "label": "The Mayor-making", "r": 4.0},
	# PROVISIONAL (round three, docs/CITIES.md): Hawton's Tup Mart and Inkpen Yard; the builder's positions replace these.
	# The Strid Woods (docs/STRID.md): the ruined priory and its people, the river's squeeze, the tower and the falls.
	{"id": "priory", "type": "spot", "pos": Vector2(292, -122), "label": "Boltby Priory", "r": 6.0},
	{"id": "cloister", "type": "brazier", "pos": Vector2(300, -116), "label": "Cloister Fire", "r": 3.0},
	{"id": "prior", "type": "npc", "pos": Vector2(288, -112), "label": "Prior Moon", "r": 2.5},
	{"id": "agnes", "type": "npc", "pos": Vector2(303, -121), "label": "Sister Agnes", "r": 2.5},
	{"id": "kyle", "type": "npc", "pos": Vector2(258.5, -97.5), "label": "Our Kyle", "r": 2.5},
	{"id": "strid", "type": "spot", "pos": Vector2(252, -92), "label": "The Strid", "r": 4.0},
	{"id": "barden", "type": "spot", "pos": Vector2(262, -174), "label": "Barden Tower", "r": 6.0},
	{"id": "desolation", "type": "spot", "pos": Vector2(324, -164), "label": "Valley of Desolation", "r": 5.0},
	# Brimstone Rocks (docs/BRIMSTONE_CONTENT.md): the Writing Desk and the hermits' camp, the springs and the balanced rocks.
	{"id": "edge_fire", "type": "brazier", "pos": Vector2(294, 304), "label": "Howarth Hearth", "r": 3.0},
	{"id": "currer", "type": "npc", "pos": Vector2(305.5, 266), "label": "Currer Bell", "r": 2.5},
	{"id": "ellis", "type": "npc", "pos": Vector2(309, 252), "label": "Ellis Bell", "r": 2.5},
	{"id": "acton", "type": "npc", "pos": Vector2(294.5, 270), "label": "Acton Bell", "r": 2.5},
	{"id": "branwell", "type": "npc", "pos": Vector2(294, 312), "label": "Branwell", "r": 2.5},
	{"id": "parsonage", "type": "spot", "pos": Vector2(293, 258), "label": "The Parsonage", "r": 4.0},
	{"id": "window", "type": "spot", "pos": Vector2(298.5, 254.5), "label": "The parsonage window", "r": 3.0},
	{"id": "bull", "type": "spot", "pos": Vector2(292, 316), "label": "The Black Bull", "r": 4.0},
	{"id": "withens", "type": "spot", "pos": Vector2(452, 246), "label": "Top Withens", "r": 6.0},
	# The Three Nabs: Hawton and the inn's clock, the timekeeper and the three runners, the cairns and the arches.
	{"id": "nab_fire", "type": "brazier", "pos": Vector2(527, 304.5), "label": "Hawton Hearth", "r": 3.0},
	{"id": "tick", "type": "npc", "pos": Vector2(524.5, 299.5), "label": "Tick", "r": 2.5},
	{"id": "nab_clock", "type": "spot", "pos": Vector2(522, 295.5), "label": "The Clocking Inn", "r": 3.5},
	{"id": "nab_post", "type": "spot", "pos": Vector2(518, 303), "label": "The Long Round's post", "r": 2.6},
	{"id": "nab_board", "type": "spot", "pos": Vector2(531.5, 302.4), "label": "The times board", "r": 2.2},
	{"id": "dot", "type": "npc", "pos": Vector2(519.5, 310.5), "label": "Dot", "r": 2.5},
	{"id": "bob", "type": "npc", "pos": Vector2(524.5, 310), "label": "Bob", "r": 2.5},
	{"id": "joss", "type": "npc", "pos": Vector2(530.5, 309), "label": "Joss", "r": 2.5},
	{"id": "whern", "type": "spot", "pos": Vector2(538, 236), "label": "Whern Nab", "r": 5.0},
	{"id": "pen", "type": "spot", "pos": Vector2(594, 232), "label": "Pen Nab", "r": 5.0},
	{"id": "ingle", "type": "spot", "pos": Vector2(598, 306), "label": "Ingle Nab", "r": 5.0},
	{"id": "arches", "type": "spot", "pos": Vector2(568, 268), "label": "Batty Arches", "r": 6.0},
	# The Nowt Sea: game/sea/ stands these up (the `when` never holds), but for the fire; the guide and the map read them here.
	{"id": "quay_fire", "type": "brazier", "pos": Vector2(626, 262), "label": "Quay Fire", "r": 3.0},
	{"id": "quay", "type": "spot", "pos": Vector2(636, 268), "label": "Robbin' Hood's Quay", "r": 4.0, "when": NOT_HERE},
	{"id": "peg", "type": "npc", "pos": Vector2(633, 265), "label": "Peg Coble", "r": 2.5, "when": NOT_HERE},
	{"id": "cruiser", "type": "spot", "pos": Vector2(697, 279), "label": "The Midnight", "r": 7.0, "when": NOT_HERE},
	{"id": "halyard", "type": "npc", "pos": Vector2(704.5, 278), "label": "Captain Halyard", "r": 2.5, "when": NOT_HERE},
	{"id": "verna", "type": "npc", "pos": Vector2(703.5, 286), "label": "Verna Mews", "r": 2.5, "when": NOT_HERE},
	{"id": "binh", "type": "npc", "pos": Vector2(694.4, 261.5), "label": "Major Binh", "r": 2.5, "when": NOT_HERE},
	{"id": "maud", "type": "npc", "pos": Vector2(722, 137), "label": "Captain Flash Maud", "r": 2.5, "when": NOT_HERE},
	{"id": "nowt", "type": "npc", "pos": Vector2(640.4, 259.2), "label": "The King of Nowt", "r": 2.5, "when": NOT_HERE},
	{"id": "woolbarge", "type": "spot", "pos": Vector2(660.9, 163.5), "label": "The Dropped Stitch", "r": 4.0, "when": NOT_HERE},
	{"id": "wyn", "type": "npc", "pos": Vector2(652.6, 166), "label": "Wyn Purlwell", "r": 2.5, "when": NOT_HERE},
	{"id": "doreen", "type": "npc", "pos": Vector2(655, 160.3), "label": "Doreen", "r": 2.5, "when": NOT_HERE},
	{"id": "desk", "type": "spot", "pos": Vector2(500, -4), "label": "The Writing Desk", "r": 4.0},
	{"id": "brim_fire", "type": "brazier", "pos": Vector2(497, 3), "label": "Hermits' Fire", "r": 3.0},
	{"id": "scrawl", "type": "npc", "pos": Vector2(502.5, -1), "label": "Brother Scrawl", "r": 2.5},
	{"id": "nipper", "type": "npc", "pos": Vector2(509, -3), "label": "Crag Nipper", "r": 2.5},
	{"id": "shipton", "type": "npc", "pos": Vector2(533, 30), "label": "Mam Shipton", "r": 2.5},
	{"id": "springs", "type": "spot", "pos": Vector2(538, 27), "label": "The Brimstone Springs", "r": 6.0},
	{"id": "idol", "type": "spot", "pos": Vector2(546, -10), "label": "The Idol", "r": 4.0},
	{"id": "needle", "type": "spot", "pos": Vector2(522.6, -28), "label": "The Needle", "r": 4.0},
	# The south villages' new quarters (docs/CITIES.md, "Round three"): Hawton's Tup Mart, Howarth's Inkpen Yard.
	{"id": "mart", "type": "spot", "pos": Vector2(493.4, 300.4), "label": "Hawton Tup Mart", "r": 4.0},
	{"id": "eddie", "type": "npc", "face": Vector2(495.5, 296), "pos": Vector2(489.6, 299.6), "label": "Fast Eddie Gavel", "r": 2.5},
	{"id": "pens", "type": "spot", "pos": Vector2(499.6, 291.4), "label": "The Prize Pens", "r": 3.5},
	{"id": "tupp", "type": "npc", "pos": Vector2(503.4, 293.0), "label": "Marigold Tupp", "r": 2.5},
	{"id": "press", "type": "spot", "pos": Vector2(272, 287.8), "label": "The Moor Press", "r": 4.0},
	{"id": "inkpen", "type": "npc", "pos": Vector2(269.2, 290.5), "label": "Mrs Inkpen", "r": 2.5},
	{"id": "easel", "type": "spot", "pos": Vector2(265.4, 291.6), "label": "Bran's Studio", "r": 3.5},
	{"id": "bran", "type": "npc", "pos": Vector2(266.8, 295.8), "label": "Our Bran", "r": 2.5},
	# Malhollow (docs/MALHOLLOW_CONTENT.md): the great Cove and its Pavement, Jenny's Foss and Gordle Scar.
	{"id": "cove_fire", "type": "brazier", "pos": Vector2(444, -132), "label": "Shepherd's Fire", "r": 3.0},
	{"id": "shep", "type": "npc", "pos": Vector2(440.5, -135.5), "label": "Shep Arkwright", "r": 2.5},
	{"id": "cove", "type": "spot", "pos": Vector2(450, -166), "label": "Malhollow Cove", "r": 5.0},
	{"id": "foss", "type": "spot", "pos": Vector2(505, -112), "label": "Jenny's Foss", "r": 5.0},
	{"id": "jenny", "type": "npc", "pos": Vector2(510, -117), "label": "Queen Jenny", "r": 2.5},
	{"id": "scar", "type": "spot", "pos": Vector2(560, -130), "label": "Gordle Scar", "r": 4.0},
	{"id": "tup", "type": "npc", "pos": Vector2(555, -127), "label": "Mad Tup", "r": 2.5},
	{"id": "pavement", "type": "spot", "pos": Vector2(450, -190), "label": "The Pavement", "r": 5.0},
]

## Ballusbag's terraces: rows of joined houses, [front from, front to, depth, houses]. They stand behind the front line,
## toward Vector2(-dir.y, dir.x) when depth is positive (the other way when negative), doors to the street.
const TERRACES := [[Vector2(11, -9.5), Vector2(11, 0.4), -6.0, 3], [Vector2(25.5, 12.1), Vector2(37.5, 8.3), 6.0, 3],
	[Vector2(33.5, 19.5), Vector2(33.5, 26), -6.0, 2], [Vector2(-30, 25.5), Vector2(-30, 34.5), 6.0, 2],
	[Vector2(-31, 8.5), Vector2(-37, 8.5), 6.0, 1], [Vector2(-17.4, 44.7), Vector2(-21.5, 51.7), 6.0, 2],
	[Vector2(4, 1.5), Vector2(4, 9.5), -4.5, 2], [Vector2(36, 29), Vector2(36, 37), -4.5, 2],
	[Vector2(-4, -15), Vector2(-4, -20.5), -5.5, 2], [Vector2(14.9, 46), Vector2(16.5, 54), 5.0, 2],
	[Vector2(4, -16.5), Vector2(4, -20.5), 4.0, 1], [Vector2(-10.5, -6.5), Vector2(-10.5, 0.5), 4.0, 2]]
## The wharf and its warehouses on the basin's south bank: no scatter within this circle.
const WHARF := Vector2(26, 92)

const HOUSES := [Vector2(-26, 0), Vector2(26, -2), Vector2(30, 30), Vector2(-30, 40), Vector2(-1, 54), Vector2(25, 52), Vector2(-34, 20), Vector2(8, 59)]


static func river_x(z: float) -> float:
	return 80.0 + 20.0 * sin(z / 55.0)


static func river_dist(x: float, z: float) -> float:
	return absf(x - river_x(z))


static func lake_dist(x: float, z: float) -> float:
	return Vector2(x, z).distance_to(LAKE)


## Distance to the canal's water line (the polyline or the basin's ellipse), 0 inside the basin. Far from it: 9999.
static func canal_dist(x: float, z: float) -> float:
	if x < -130.0 or x > 115.0 or z < 35.0 or z > 100.0:
		return 9999.0
	var p := Vector2(x, z)
	var best := 9999.0
	for i in CANAL.size() - 1:
		var a: Vector2 = CANAL[i]
		var b: Vector2 = CANAL[i + 1]
		var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + (b - a) * t))
	var e := ((p - BASIN) / BASIN_AXES).length()
	return minf(best, maxf(0.0, (e - 1.0) * BASIN_AXES.y))


## The nearest point of the canal's water line to p (for facing the water).
static func canal_point(p: Vector2) -> Vector2:
	var best := BASIN
	var bd := p.distance_to(BASIN) - BASIN_AXES.y
	for i in CANAL.size() - 1:
		var a: Vector2 = CANAL[i]
		var b: Vector2 = CANAL[i + 1]
		var q: Vector2 = a + (b - a) * clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		if p.distance_to(q) < bd:
			bd = p.distance_to(q)
			best = q
	return best


## Distance to the Wharr's line. Far from it: 9999.
static func wharr_dist(x: float, z: float) -> float:
	if x < 232.0 or z > (42.0 if x < 440.0 else 104.0) or z < -222.0:
		return 9999.0
	var p := Vector2(x, z)
	var best := 9999.0
	for i in WHARR.size() - 1:
		var a: Vector2 = WHARR[i]
		var b: Vector2 = WHARR[i + 1]
		var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + (b - a) * t))
	return best


## The nearest point of the Wharr's line to p (for facing the water).
static func wharr_point(p: Vector2) -> Vector2:
	var best: Vector2 = WHARR[0]
	for i in WHARR.size() - 1:
		var a: Vector2 = WHARR[i]
		var b: Vector2 = WHARR[i + 1]
		var q: Vector2 = a + (b - a) * clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		if p.distance_to(q) < p.distance_to(best):
			best = q
	return best


## How far the moor has climbed at a point: 0 in the valley and west of the east land, MOOR_RISE on the top.
static func moor_lift(x: float, z: float) -> float:
	if x < EAST_X + 5.0 or z < MOOR_Z - 20.0:
		return 0.0
	var wz := z + 9.0 * sin(x * 0.055 + 2.0) + 5.0 * sin(x * 0.15)
	var k := smoothstep(MOOR_Z, MOOR_Z + 62.0, wz) * smoothstep(EAST_X + 5.0, EAST_X + 55.0, x)
	return k * (MOOR_RISE + 1.1 * sin(x * 0.11) * sin(z * 0.09))


## River distance, the canal's scaled by CANAL_K or the Wharr's, whichever is nearest: what the carve, shore and banks follow.
static func water_dist(x: float, z: float) -> float:
	return minf(minf(river_dist(x, z), canal_dist(x, z) * CANAL_K), wharr_dist(x, z))


static func bridge_at(x: float, z: float) -> int:
	var p := Vector2(x, z)
	for i in BRIDGES.size():
		if (BRIDGES[i] as Rect2).has_point(p):
			return i
	return -1


static func on_bridge(x: float, z: float) -> bool:
	return bridge_at(x, z) >= 0


## True on the town wall's line, except in a gate.
## Buildings too long to walk round by chance, for the ember trail (overworld_guide.gd `clear`): Saltcote's mill, either side
## of its passage (overworld_salt.gd W, E, N, S, IN_W, IN_E, a metre wider).
const BLOCKS := [Rect2(391, -7.6, 12, 12.6), Rect2(409, -7.6, 16, 12.6), Rect2(266.7, 281.5, 10.6, 8.0)]  # and Howarth's press hall (overworld_hcity.gd HALL)


static func wall_hit(x: float, z: float) -> bool:
	var d := Vector2(x, z).distance_to(VILLAGE)
	if absf(d - WALL_R) > WALL_HALF:
		return false
	var a := atan2(z - VILLAGE.y, x - VILLAGE.x)
	for g in GATES:
		if absf(angle_difference(a, float(g))) < GATE_HALF:
			return false
	return true


## The walk along the top of the town wall, over the ground at its foot (overworld_places.gd _add_town).
const WALL_TOP := 3.1


static func is_water(x: float, z: float) -> bool:
	if on_bridge(x, z):
		return false
	if x < 616.0 and water_dist(x, z) > 10.0 and lake_dist(x, z) > LAKE_R + 4.0:
		return false
	return height(x, z) < WATER_Y + 0.15


static func road_dist(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 9999.0
	for road in ROADS:
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			best = minf(best, p.distance_to(a + (b - a) * t))
	return best


static func biome(x: float, z: float) -> String:
	var wx := x + 9.0 * sin(z * 0.06) + 5.0 * sin(z * 0.17 + 1.0)
	var wz := z + 9.0 * sin(x * 0.055 + 2.0) + 5.0 * sin(x * 0.15)
	if Vector2(x, z).distance_to(VILLAGE) < VILLAGE_R:
		return "village"
	if wx > EAST_X + 14.0 and wz <= EAST_Z - 16.0:
		return "cove" if wx > STRID_X + 6.0 else "strid"
	if wx > EAST_X + 14.0 and wz > Z_MAX + 14.0:
		return "nab" if wx > EDGE_X + 4.0 or Vector2(x, z).distance_to(MART) < MART_R * 3.5 else "edge"
	if x > 640.0 and z > 90.0:
		return "nab"  # the Midnight's bow, and the Illumination
	if wx > BRIM_X + 6.0:
		return "brim"
	if wx > EAST_X + 14.0:
		if Vector2(x, z).distance_to(SPA) < SPA_R:
			return "spa"
		return "moor" if wz > MOOR_Z else "dale"
	var east := x > river_x(z) + 8.0
	if east and wz < -128.0:
		return "ruins"
	if wz < -118.0 and absf(wx) < 100.0:
		return "ashlands"
	if east and wz < 62.0:
		return "quarry"
	if wx < -52.0 and wz < 66.0:
		return "forest"
	if wx < 4.0 and wz >= 66.0:
		return "marsh"
	return "meadow"


static func height(x: float, z: float) -> float:
	return height_in(x, z, biome(x, z))


## height() for a point whose biome the caller already has.
static func height_in(x: float, z: float, b: String) -> float:
	var h := (sin(x * 0.045) * 0.9 + sin(z * 0.038 + 1.3) * 0.9 + sin((x + z) * 0.09) * 0.35) * 0.8 + 1.3
	if b == "quarry":
		h += 1.4 * sin(x * 0.12) * sin(z * 0.1) + 0.8
		h = lerpf(DELF_Y, h, smoothstep(DELF_R, DELF_R + 12.0, Vector2(x, z).distance_to(DELF)))
	elif b == "forest":
		h = lerpf(CANOPY_Y, h, smoothstep(CANOPY_R, CANOPY_R + 12.0, Vector2(x, z).distance_to(CANOPY)))
	elif b == "ruins":
		h = lerpf(CROWN_Y, h, smoothstep(CROWN_R, CROWN_R + 12.0, Vector2(x, z).distance_to(CROWN)))
	elif b == "marsh":
		h = 0.35 + (h - 1.3) * 0.2
		h = lerpf(MIRE_Y, h, smoothstep(MIRE_R, MIRE_R + 12.0, Vector2(x, z).distance_to(MIRE)))
	elif b == "ashlands":
		h += 0.5 * sin(x * 0.2 + z * 0.13)
		h = lerpf(CINDER_Y, h, smoothstep(CINDER_R, CINDER_R + 12.0, Vector2(x, z).distance_to(CINDER)))
	elif b == "meadow":
		h = lerpf(PROVE_Y, h, smoothstep(PROVE_R, PROVE_R + 12.0, Vector2(x, z).distance_to(PROVE)))

	if x > EAST_X:
		h += moor_lift(x, z)
		h = lerpf(1.0, h, smoothstep(SPA_R - 12.0, SPA_R + 14.0, Vector2(x, z).distance_to(SPA)))
		h = lerpf(1.1, h, smoothstep(SALT_R - 8.0, SALT_R + 10.0, Vector2(x, z).distance_to(SALT)))
		h = lerpf(1.2, h, smoothstep(PRIORY_R - 8.0, PRIORY_R + 12.0, Vector2(x, z).distance_to(PRIORY)))
		if z > EAST_Z and z < MOOR_Z:
			for pad: Array in PADS:
				h = lerpf(pad[2], h, smoothstep(float(pad[1]) - 6.0, float(pad[1]) + 10.0, Vector2(x, z).distance_to(pad[0])))
		if x > STRID_X and z < EAST_Z:
			h = lerpf(SCAR_Y, h, smoothstep(0.0, 8.0, maxf(scar_off(x, z), z - COVE_Z - 12.0)))
			if absf(x - STAIR_X) < STAIR_HALF:
				h = lerpf(h, COVE_TOP, clampf((COVE_Z - z) / (COVE_Z - STAIR_END), 0.0, 1.0))
			else:
				h = lerpf(h, COVE_TOP, smoothstep(0.0, 2.0, cove_edge(x, z)))
		if x > BRIM_X:
			h = lerpf(BRIM_Y, h, smoothstep(BRIM_R, BRIM_R + 12.0, Vector2(x, z).distance_to(BRIM)))
		if z > Z_MAX - 30.0:
			h -= edge_drop(x, z)
			h = lerpf(WITHENS_Y, h, smoothstep(WITHENS_R, WITHENS_R + 10.0, Vector2(x, z).distance_to(WITHENS)))
			if x > EDGE_X - 30.0:
				h += nab_lift(x, z)
				h = lerpf(HAWTON_Y, h, smoothstep(HAWTON_R - 6.0, HAWTON_R + 10.0, Vector2(x, z).distance_to(HAWTON)))
			for pad: Array in SOUTH_PADS:
				h = lerpf(pad[2], h, smoothstep(float(pad[1]) - 1.5, float(pad[1]) + 7.5, Vector2(x, z).distance_to(pad[0])))
	h = lerpf(0.8, h, smoothstep(VILLAGE_R - 14.0, VILLAGE_R + 16.0, Vector2(x, z).distance_to(VILLAGE)))
	h = lerpf(0.8, h, smoothstep(6.0, 30.0, Vector2(x, z).distance_to(TOWER_GATE)))

	h = lerpf(-1.9, h, smoothstep(3.0, 9.0, water_dist(x, z)))
	h = lerpf(-2.1, h, smoothstep(LAKE_R - 6.0, LAKE_R + 3.0, lake_dist(x, z)))
	if x > 580.0:
		# The quay's valley: a way down through the last of the high ground, then the shore.
		var way := lerpf(HAWTON_Y - 0.6, 1.2, smoothstep(586.0, 621.0, x))
		h = lerpf(h, way, (1.0 - smoothstep(13.0, 27.0, absf(z - QUAY.y))) * smoothstep(580.0, 592.0, x))
		h = lerpf(h, -3.0, smoothstep(0.0, 10.0, x - shore(z)))
		if x > QUAY.x:
			h = maxf(h if x < 640.0 else -3.0, deck(x, z))
	return h


## Where the land begins to fall into the Nowt Sea.
static func shore(z: float) -> float:
	return 624.0 + 3.0 * sin(z * 0.05) + 2.0 * sin(z * 0.13) + 17.0 * (1.0 - smoothstep(11.0, 16.0, absf(z - QUAY.y)))


## The boards over the sea at a spot, -9 where there are none: the jetty, the Midnight's deck, her landing stage and stair.
static func deck(x: float, z: float) -> float:
	var p := Vector2(x, z) - SHIP
	if absf(p.x + 47.0) < 8.0 and absf(p.y + 103.0) < 6.0:
		return 1.3  # the wool barge (game/sea/sea_wool.gd)
	if p.y < -90.0:  # the Illumination, north of her once she has come (game/sea/sea_rival.gd)
		return 7.0 if p.y > -160.0 and p.y < -96.0 and absf(p.x - 20.0) < minf(8.5, p.y * 0.6 + 97.0) and Run.data.flags.has("sea_glare") else -9.0
	if absf(p.x + 54.0) < 10.0 and absf(p.y) < 2.2 or absf(p.x + 59.9) < 2.5 and absf(p.y) < 13.2:
		return 1.2
	var t := (p.y + 60.0) / 120.0
	if t > 0.0 and t < 1.0 and absf(p.x) < 13.0 * minf(1.0, pow(t / 0.26, 0.6)) * (1.0 - 0.16 * pow(maxf(0.0, (t - 0.86) / 0.14), 2.0)) or absf(p.x + 14.0) < 1.6 and absf(p.y - 7.2) < 1.3:
		return SHIP_DECK
	if absf(p.x + 14.3) < 1.4 and p.y > 8.0 and p.y < 32.0:
		return lerpf(SHIP_DECK, 0.6, (p.y - 8.0) / 24.0)
	return 0.4 if absf(p.x + 16.5) < 4.5 and absf(p.y - 34.5) < 3.5 else -9.0


static func walk_height(x: float, z: float) -> float:
	var bi := bridge_at(x, z)
	if bi == 0:
		return 0.75
	if bi > 0:
		return maxf(height(x, z), 0.75)
	return maxf(height(x, z), WATER_Y)


static func ground_color(x: float, z: float) -> Color:
	return ground_color_with(x, z, biome(x, z), road_segments_near(Rect2(x, z, 0, 0), 3.2))


## The road segments, as [from, to] pairs, that come within `margin` of a box. A road
## changes the ground colour only within 3.2 of it, so a chunk needs only these.
static func road_segments_near(box: Rect2, margin: float) -> Array:
	var out: Array = []
	var lo := box.position - Vector2(margin, margin)
	var hi := box.end + Vector2(margin, margin)
	for road in ROADS:
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			if maxf(a.x, b.x) < lo.x or minf(a.x, b.x) > hi.x or maxf(a.y, b.y) < lo.y or minf(a.y, b.y) > hi.y:
				continue
			out.append([a, b])
	return out


## ground_color() for a point whose biome the caller already has, with the road segments
## that can matter (road_segments_near of a box holding the point and a margin of 3.2).
static func ground_color_with(x: float, z: float, b: String, segs: Array) -> Color:
	var c: Color = healed(b, BIOMES[b].ground)
	var n := 0.5 + 0.5 * sin(x * 0.7 + sin(z * 0.9)) * sin(z * 0.6)
	c = c.darkened(0.12 * n)
	var p := Vector2(x, z)
	var rd := 9999.0
	for seg in segs:
		var a: Vector2 = seg[0]
		var d: Vector2 = seg[1] - a
		var t := clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0)
		rd = minf(rd, p.distance_to(a + d * t))
	if rd < 3.2:
		c = c.lerp(ROAD_COLOR, smoothstep(3.2, 1.2, rd))
	var wd := minf(water_dist(x, z) - 5.0, lake_dist(x, z) - LAKE_R + 3.0)
	if x > 610.0:
		wd = minf(wd, shore(z) - x)
	if wd < 3.0:
		c = c.lerp(SHORE_COLOR, smoothstep(3.0, 0.0, wd))
	return Look.tint(c, "ground", false, b)


static func foe_for(b: String, roll: float) -> String:
	var info: Dictionary = BIOMES[b]
	if info.has("alt") and roll < 0.32:
		return info.alt
	return info.foe


static func region_of(foe_id: String) -> String:
	var b := biome_of(foe_id)
	return BIOMES[b].name if b != "" else "the land"


## The region a land foe belongs to: its foe, its `alt` or its `aid` (the healer that comes with a party); "" for none.
static func biome_of(foe_id: String) -> String:
	for b in BIOMES:
		if foe_id != "" and foe_id in [BIOMES[b].foe, BIOMES[b].get("alt", ""), BIOMES[b].get("aid", "")]:
			return b
	return ""


## Who stands with a land foe (groups.json `parties.land`): foe ids, or [] for the most part. `roll` is 0 to 1, `hero`
## the hero's combat level. The rows that fit the region and the lead share the roll out by their `chance`.
static func party_for(b: String, lead: String, hero: int, roll: float) -> Array:
	for row in (Content.dict("groups", "parties").land as Array):
		if row.region != b or not lead in row.lead or hero < int(row.hero):
			continue
		roll -= float(row.chance)
		if roll < 0.0:
			return row.with
	return []


## The sworn party (groups.json `parties.sworn`) that stands with a land foe, for a hero of 25 and up: its row, or {} for the most part.
static func sworn_for(b: String, lead: String, hero: int, roll: float) -> Dictionary:
	for row in (Content.dict("groups", "parties").sworn as Array):
		if row.region == b and lead in row.lead and hero >= int(row.hero) and roll < float(row.chance):
			return row
	return {}


static func in_bounds(x: float, z: float) -> bool:
	return x > X_MIN and (x < X_MAX or (x < 742.0 and z > 100.0)) and z > Z_MIN and (z < Z_MAX or (x > EAST_X and z < Z_FAR)) and (x < EAST_X or z > STRID_Z)


## How far the moor has fallen toward Howarth's valley at a spot: none on the moor top, the whole of it at the valley floor.
## The fall begins at the head of the street and further south the further east, so the east of the Edge is all moor.
## How far the Three Nabs' hills stand over the moor at a point: round-shouldered, walkable all the way up, flat enough
## on top for a cairn. Wet ground (BOGS) lies a little low.
static func nab_lift(x: float, z: float) -> float:
	var up := 0.0
	var p := Vector2(x, z)
	for n: Array in NABS:
		var k := 1.0 - smoothstep(4.0, float(n[1]), p.distance_to(n[0]))
		up = maxf(up, float(n[2]) * k * k * (3.0 - 2.0 * k))
	for b: Array in BOGS:
		up -= 0.5 * (1.0 - smoothstep(float(b[1]) * 0.5, float(b[1]) + 2.0, p.distance_to(b[0])))
	return up


## Whether a spot is in one of the Three Nabs' bogs.
static func in_bog(x: float, z: float) -> bool:
	if x < EDGE_X or z < Z_MAX:
		return false
	for b: Array in BOGS:
		if Vector2(x, z).distance_to(b[0]) < float(b[1]):
			return true
	return false


static func edge_drop(x: float, z: float) -> float:
	var top := STREET_TOP + maxf(0.0, x - 340.0) * 0.6
	return (MOOR_RISE - 2.5) * clampf((z - top) / (STREET_END - STREET_TOP), 0.0, 1.0)


## Whether a spot on the Edge is out of the Wuthering: off the misty moor altogether (the village, its valley, the old
## moor north of the edge), or within LAMP_R of a lit lantern (`lit`, their numbers in LAMPS) or of the parsonage's own, or in the farm's yard.
static func edge_lit(p: Vector2, lit: Array) -> bool:
	if p.y < Z_MAX + 6.0 or p.x < STREET_X + 10.0 or edge_drop(p.x, p.y) > 2.0 or p.y > Z_FAR - 24.0:  # the rim road to Hawton is kept clear by the wind
		return true
	if p.distance_to(LAMP_HOME) < LAMP_R or p.distance_to(WITHENS) < WITHENS_R - 3.0:
		return true
	for i in lit:
		if int(i) >= 0 and int(i) < LAMPS.size() and p.distance_to(LAMPS[int(i)]) < LAMP_R:
			return true
	return false


## How far outside Gordle Scar's gorge a point is; under 0 in it.
static func scar_off(x: float, z: float) -> float:
	return maxf(absf(x - SCAR.x) - SCAR_HALF, SCAR_END - z)


## The same for the stair cut into the plateau, beside it; past its head the plateau is whole.
static func stair_off(x: float, z: float) -> float:
	return absf(x - STAIR_X) - STAIR_HALF if z > STAIR_END else 9999.0


## How far inside the rim of Malhollow's plateau a point is: over 0 on the top, under 0 on the low ground, in the Cove,
## the gorge or the stair.
static func cove_edge(x: float, z: float) -> float:
	return minf(minf(COVE_Z - z, Vector2(x, z).distance_to(COVE) - COVE_R), minf(minf(scar_off(x, z), stair_off(x, z)), x - COVE_WEST))


static func fish_at(x: float, z: float) -> String:
	if lake_dist(x, z) < LAKE_R + 8.0:
		return "pike"
	return "cinderfish" if z < -110.0 else "trout"


static func tree_at(x: float, z: float) -> String:
	match biome(x, z):
		"ashlands", "ruins": return "ashwood"
		"forest": return "pine" if x < -120.0 else "oak"
		"brim", "cove": return "pine"
	return "oak"


static func rock_at(x: float, z: float) -> String:
	match biome(x, z):
		"ashlands", "ruins": return "ember"
		"quarry": return "iron" if x > 135.0 or z < -60.0 else "copper"
		"moor", "brim", "edge", "nab": return "iron"
		"cove": return "ember"
	return "copper"


static func herb_at(x: float, z: float) -> String:
	match biome(x, z):
		"ashlands", "ruins": return "ashbloom"
		"marsh": return "bogroot"
	return "marigold"

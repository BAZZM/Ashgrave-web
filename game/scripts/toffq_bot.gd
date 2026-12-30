extends RefCounted
## Toffley's five quests, played on the mid-game test save (tools/check.js scenario `toff-quests`):
## `--autoplay=gather --questbot=toff --start=act2 [--pick=N]`. Loaded by overworld_bot.gd only for that argument.
## `--questbot=strid`, `salt`, `brim`, `cove` and `edge` walk the Strid Woods', Saltcote's, Brimstone Rocks', Malhollow's and Howarth Edge's the same way (`SETS`).
## `--questbot=city` walks the nine city lines of Toffley and Saltcote; `--questbot=home` the seven homecomings;
## `--questbot=charter --pick=2` the Charter's third choice alone, the city lines it waits on marked done.
## `--questbot=towns` walks the six quests of Hawton's Tup Mart and Howarth's Inkpen Yard; `--questbot=sign --pick=2` the pirate
## edition's third choice alone, the two it waits on marked done.
## `--questbot=lido` walks the three quests of Toffley's Lido Bank.
## `--questbot=wharf` walks the three quests of Saltcote's Dye Wharf, the nine city lines marked done.
## `--questbot=fights` walks the cities' three fights, on a save with the nine city lines done; the pick also says who has the Charter.
## `--questbot=feud` walks the Feud's three quests round the four towns (`--pick=2` takes the Treaty's third choice).
## `--questbot=harry` walks Harry the tradesman's errand for a left-handed screwdriver.
## `--questbot=road` walks the walked-out, the eight story quests through the east (docs/story/ROAD_EAST.md). Its
## shortcuts, all in its `SETS` entry: the story quests they wait on (and Wren's a2_flood, offered ahead of theirs) are
## marked done; the tower's ending is set to "spare" only when rd_home is next; and the walk to Shep goes on foot as far as
## Queen Jenny, then the hero is set down on top of the Cove, and back at Jenny's to leave.
## Each quest is taken from its giver, every step done through the game's own hooks, and the reward read back from
## the save. The hero walks the roads by the real movement code (overworld_guide.gd's route), presses E at people and
## fights real duels with nothing cut from the foe or added to the hero. The shortcuts: the materials a bring step
## asks for are granted, and the later sets start with one Toffley quest marked done (their gate). It prints TOFFQ
## lines and ends "TOFFQ DONE quests=N/M fails=N".

const DT := 1.0 / 60.0
## boss: the quest foe one quest stands at `place`; land: where a kill step's wild foes are (x0, x1, z0, z1, region).
const SETS := {
	"toff": {"order": ["toff_hat", "toff_cure", "toff_rascals", "toff_rings", "toff_skirt"], "boss": "rombald",
		"place": "cowcalf", "land": [238, 420, 100, 200, "moor"],
		# A way into the town from the moor behind it, tried when a straight walk ends against the backs of the houses:
		# in by the lantern gate and round to the Grove.
		"round": [[Vector2(322, 98), Vector2(333, 84), Vector2(330, 63)]]},
	"strid": {"order": ["strid_bet", "strid_vows", "strid_window", "strid_doe"], "boss": "white_doe", "place": "barden",
		"land": [220, 350, -205, -60, "strid"],
		# Ways round the priory, tried when the route runs into its walls: from the falls, and from Barden by the Strid.
		"round": [[Vector2(322, -160), Vector2(292, -114)], [Vector2(262, -168), Vector2(254, -92), Vector2(292, -114)]]},
	"salt": {"order": ["salt_ale", "salt_dye", "salt_brew", "salt_graft"], "boss": "", "place": "", "land": [],
		# Ways round the mill, tried when the route runs into it: out of the passage and round its west end to the weir,
		# and back from the weir to the yard.
		"round": [[Vector2(406, -8), Vector2(390, -10), Vector2(387, -4)], [Vector2(387, -4), Vector2(390, -10), Vector2(404, -12)]]},
	# The two cities' nine lines (docs/CITIES.md). city_tenter's thieves come down off Brimstone Rocks, the nearest foes.
	"city": {"order": ["city_waters", "city_ways", "city_market", "city_hall", "city_bell", "city_school", "city_tenter",
		"city_stage", "city_charter"], "boss": "", "place": "", "land": [466, 540, -60, 40, "brim"],
		# Out of Saltcote round the mill and by the bridge to Toffley, and the other way about.
		"round": [[Vector2(406, -22), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4), Vector2(322, 30), Vector2(330, 62)],
			[Vector2(330, 62), Vector2(322, 30), Vector2(322, 4), Vector2(328, -28), Vector2(352, -24), Vector2(406, -22)],
			# From the Tenter Fields to Baz in the rows: by the mill road, not through the shops' backs. And back.
			[Vector2(443.5, -31), Vector2(436, -22), Vector2(418, -22), Vector2(414, -26.5)], [Vector2(414, -26.5), Vector2(418, -22), Vector2(436, -22), Vector2(443.5, -31)]]},
	"home": {"order": ["city_home_toff", "city_home_strid", "city_home_salt", "city_home_brim", "city_home_cove",
		"city_home_edge", "city_home_nab"], "boss": "", "place": "", "land": [], "seed": HOME_SEED, "round": HOME_ROUND},
	"charter": {"order": ["city_charter"], "boss": "", "place": "", "land": [],
		"seed": ["city_waters", "city_ways", "city_market", "city_hall", "city_bell", "city_school", "city_tenter", "city_stage"], "round": HOME_ROUND},
	# Hawton's Tup Mart and Howarth's Inkpen Yard (docs/CITIES.md, "Round three"): all talk, reach, bring and choose.
	"towns": {"order": ["city_haw_lot", "city_haw_flock", "city_haw_bid", "city_how_proof", "city_how_pillar", "city_how_edition"],
		"boss": "", "place": "", "land": [], "round": TOWNS_ROUND},
	"sign": {"order": ["city_how_edition"], "boss": "", "place": "", "land": [], "seed": ["city_how_proof", "city_how_pillar"], "round": TOWNS_ROUND},
	# Toffley's Lido Bank (docs/CITIES.md, "Round five").
	"lido": {"order": ["city_lido_deep", "city_lido_tune", "city_lido_stripes"], "boss": "", "place": "", "land": [], "round": LIDO_ROUND},
	# The cities' three fights: `bosses` says which foe each quest stands, and where. The Charter's outcome goes with the pick.
	"fights": {"order": ["city_chair", "city_knock", "city_mayor"], "boss": "", "place": "", "land": [],
		"bosses": {"city_chair": ["chair_bandit", "chair_rank"], "city_knock": ["knocker_up", "knock_rest"], "city_mayor": ["mayor_both", "mayoring"]},
		"seed": ["city_waters", "city_ways", "city_market", "city_hall", "city_bell", "city_school", "city_tenter", "city_stage", "city_charter"],
		"charter": ["toffley", "saltcote", "torn"], "round": FIGHTS_ROUND},
	# Saltcote's Dye Wharf (docs/CITIES.md, "Round five"); the last goes over the bridge to Alderman Proud and back.
	"wharf": {"order": ["city_wharf_tide", "city_wharf_third", "city_wharf_stripes"], "boss": "", "place": "", "land": [],
		"seed": ["city_waters", "city_ways", "city_market", "city_hall", "city_bell", "city_school", "city_tenter", "city_stage", "city_charter"], "round": WHARF_ROUND},
	# The Feud (docs/CITIES.md, "Round six"): talk and choose only, round all four towns. Seeded: what its givers would offer first.
	"feud": {"order": ["city_feud_word", "city_feud_lot", "city_feud_peace"], "boss": "", "place": "", "land": [],
		"seed": ["city_hall", "city_charter", "city_mayor", "city_haw_lot", "city_haw_flock", "city_haw_bid", "city_how_proof", "city_how_pillar", "city_how_edition"],
		"round": FEUD_ROUND},
	"brim": {"order": ["brim_road", "brim_ink", "brim_well", "brim_bear"], "boss": "dancing_bear", "place": "idol",
		"land": [466, 620, -60, 200, "brim"],
		# Ways through the towers, tried when the route runs into one: from the springs past the Bear's rock to the Idol, and back.
		"round": [[Vector2(532, 22), Vector2(546, 14), Vector2(556, 3), Vector2(556, -8)], [Vector2(556, -8), Vector2(556, 3), Vector2(546, 14), Vector2(532, 22)]]},
	# `cliff`: the routes do not climb, so a walk between the foot and the top of the Cove is skipped (the hero is set down).
	"cove": {"order": ["cove_flock", "cove_foss", "cove_scar", "cove_bird"], "boss": "peregrine", "place": "pavement",
		"land": [350, 620, -205, -76, "cove"], "cliff": true},
	# Howarth Edge: no boss. The lamps and the escort are not walked yet (edge_lamps, edge_ghost).
	"edge": {"order": ["edge_oil", "edge_hounds", "edge_bull"], "boss": "", "place": "",
		"land": [300, 500, 200, 340, "edge"],
		# Ways round the street's east row, tried when the route runs into its back walls: by the foot of the street.
		"round": [[Vector2(318, 326), Vector2(302, 321), Vector2(296, 315)], [Vector2(296, 315), Vector2(302, 321), Vector2(318, 326)]]},
	# The Three Nabs: no boss. The three races are not run here (nab_dot, nab_bob, nab_joss).
	"nab": {"order": ["nab_clock", "nab_rustlers", "nab_tea"], "boss": "", "place": "",
		"land": [504, 616, 216, 336, "nab"]},
	# Harry the tradesman's errand (docs/HARRY.md): talk only, out to Saltcote and back to his cart.
	"harry": {"order": ["harry_screw"], "boss": "", "place": "", "land": [], "shared": true, "round": {
		"titus": [[Vector2(330, 62), Vector2(322, 30), Vector2(322, 4), Vector2(328, -28), Vector2(352, -24), Vector2(406, -22), Vector2(406, -8)]],
		"harry": [[Vector2(406, -8), Vector2(406, -22), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4), Vector2(322, 30), Vector2(330, 62)]]}},
	# The elflamps' two (docs/ELFLAMPS.md): roads lit by drawing their signs, and Nora's lamp in Ballusbag.
	"elf": {"order": ["elf_lamps", "elf_wick"], "boss": "", "place": "", "land": [], "seed": ["a1_thirty_first", "rd_stones"], "shared": true},  # Hobb offers rd_stones ahead of the second
	# The walked-out: no boss, no kills. seed: quests marked done before the walk; before: flags set when that quest is
	# next; shared: its givers have other quests to offer, so a mark may stay over them; climb: a place the routes cannot
	# get up to, and the place walked to under it.
	# The one-off weapons' quests (quests_odd.json), in the home land: no boss; their givers have other quests.
	"odd": {"order": ["odd_pin", "odd_leek", "odd_rock"], "boss": "", "place": "", "land": [],
		"seed": ["side_thralls", "side_marigold", "rd_stones"], "shared": true},  # seed: what their givers offer first
	"road": {"order": ["rd_stones", "rd_roll", "rd_wages", "rd_count", "rd_run", "rd_water", "rd_window", "rd_home"],
		"boss": "", "place": "", "land": [],
		"seed": ["a2_flood", "a2_bell", "a3_glass", "a3_rite", "a3_ledger", "a3_court", "a3_after"],
		"before": {"rd_home": {"ending": "spare"}}, "shared": true, "climb": {"shep": "jenny"},
		# Out of Saltcote, tried when the walk home ends against the back of the mill or at the river: up the passage to
		# the street, along the mill road and over the bridge by Toffley.
		"round": [[Vector2(406, -8), Vector2(406, -22), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4), Vector2(322, 30), Vector2(330, 62)]]},
	# Neil the Seal's story (docs/story/NEIL.md): he is laid down at `--neil=x,z` and walked to; after his fight the slot
	# he is away for is cut short.
	"neil": {"order": ["neil_lump", "neil_nights", "neil_shift", "neil_rope"], "boss": "", "place": "", "land": [],
		"seed": ["a2_flood", "a2_bell", "cast_cart"], "shared": true},
	# Its second half: the notice, the union and the Night Foreman, who is fought at the Drowned Bell with Neil's help.
	"union": {"order": ["neil_notice", "neil_union", "neil_foreman"], "boss": "foreman", "place": "bell", "land": [],
		"seed": ["a2_flood", "a2_bell", "cast_cart", "neil_lump", "neil_nights", "neil_shift", "neil_rope"], "shared": true},
}
## The homecomings (quests_city.json): the whole of each older east line is marked done first, so that its giver has
## only the homecoming left to offer.
const HOME_SEED := ["toff_hat", "toff_cure", "toff_rascals", "toff_rings", "toff_skirt", "strid_bet", "strid_vows",
	"strid_window", "strid_doe", "salt_ale", "salt_dye", "salt_brew", "salt_graft", "brim_road", "brim_ink", "brim_well",
	"brim_bear", "cove_flock", "cove_foss", "cove_scar", "cove_bird", "edge_oil", "edge_lamps", "edge_ghost", "edge_hounds",
	"edge_bull", "nab_clock", "nab_dot", "nab_bob", "nab_joss", "nab_rustlers", "nab_tea", "nab_long"]
## The homecomings' ways, by where they end (a `round` that is a table is read by destination): the roads between the
## two cities and out to the Cove, Howarth and Brimstone Rocks, and into the yards the routes (which know only water
## and walls, not houses) run at from the wrong side.
const HOME_ROUND := {
	# From the Tup Mart, round the back of Hawton's inn (as TOWNS_ROUND).
	"tick": [[Vector2(496, 299), Vector2(505, 305), Vector2(518, 305)]],
	# From Winnie, south of the market stall; from Brimstone Rocks, by the crag road, the mill road and Toffley.
	"guildhall": [[Vector2(381, 62), Vector2(391.6, 62)],
		[Vector2(498, -2), Vector2(466, -14), Vector2(436, -22), Vector2(406, -22), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4),
			Vector2(322, 30), Vector2(330, 62), Vector2(366, 66), Vector2(376, 61), Vector2(391.6, 62)]],
	"scrawl": [[Vector2(376, 61), Vector2(366, 66), Vector2(330, 62), Vector2(322, 30), Vector2(322, 4), Vector2(328, -28), Vector2(352, -24),
		Vector2(406, -22), Vector2(436, -22), Vector2(466, -14), Vector2(498, -2)]],
	# The Charter: from Brook Street to the mill yard by Toffley's road and the mill road, and back.
	"titus": [[Vector2(376, 61), Vector2(366, 66), Vector2(330, 62), Vector2(322, 30), Vector2(322, 4), Vector2(328, -28), Vector2(352, -24),
		Vector2(406, -22), Vector2(406, -8)]],
	"gideon": [[Vector2(406, -8), Vector2(406, -22), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4), Vector2(322, 30), Vector2(330, 62),
		Vector2(366, 66), Vector2(376, 61)]],
	# Down the passage from Titus to the mill road, and in from the south.
	"baz": [[Vector2(406, -8), Vector2(406, -22), Vector2(418, -22), Vector2(414, -26.5)]],
	# Out of Wells Road by the Toffley road, then the mill road, the drove road and the beck path.
	"jenny": [[Vector2(272, 57), Vector2(296, 60), Vector2(330, 62), Vector2(322, 30), Vector2(322, 4), Vector2(328, -28), Vector2(352, -24),
		Vector2(406, -22), Vector2(436, -22), Vector2(440, -60), Vector2(446, -96), Vector2(446, -130), Vector2(480, -116), Vector2(505, -108)]],
	# Chapel Rise's lane, Toffley, and the packhorse way over the moor top.
	"currer": [[Vector2(368, -42), Vector2(368, -23), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4), Vector2(322, 30), Vector2(330, 62),
		Vector2(366, 66), Vector2(388, 96), Vector2(390, 128), Vector2(422, 134), Vector2(422, 163), Vector2(346, 204), Vector2(316, 238), Vector2(300, 262)]],
	# Out of the dojo by its gate, by Toffley's road and the mill road, and up to the weir from the mill's west end.
	"weir": [[Vector2(261.5, 66), Vector2(261.5, 61), Vector2(268, 60), Vector2(296, 60), Vector2(330, 62), Vector2(322, 30), Vector2(322, 4),
		Vector2(328, -28), Vector2(352, -24), Vector2(390, -10), Vector2(387, -4)]],
	# In by the dojo's gate; from Saltcote's weir, by the river road first.
	"sensei": [[Vector2(268, 60), Vector2(261.5, 61), Vector2(261.5, 66)],
		[Vector2(328, -28), Vector2(322, 4), Vector2(322, 30), Vector2(330, 62), Vector2(296, 60), Vector2(268, 60), Vector2(261.5, 61), Vector2(261.5, 66)]],
}
## Round the back of Hawton's inn (the Tup Mart is west of it, Tick and the green east) and round the ends of Howarth's west
## row of cottages (Inkpen Yard is behind it): the routes know water and walls, not houses.
const HAW_WEST := [[Vector2(518, 305), Vector2(505, 305), Vector2(496, 299)]]
const HOW_WEST := [[Vector2(300, 301), Vector2(282, 301), Vector2(274, 294)], [Vector2(300, 265), Vector2(284, 266), Vector2(276, 285)]]
const HOW_EAST := [[Vector2(282, 301), Vector2(300, 301)], [Vector2(276, 285), Vector2(284, 266), Vector2(300, 265)]]
const TOWNS_ROUND := {"mart": HAW_WEST, "pens": HAW_WEST, "tupp": HAW_WEST, "eddie": HAW_WEST,
	"tick": [[Vector2(496, 299), Vector2(505, 305), Vector2(518, 305)]],
	"press": HOW_WEST, "inkpen": HOW_WEST, "easel": HOW_WEST, "bran": HOW_WEST, "currer": HOW_EAST, "parsonage": HOW_EAST}
## The Feud's ways, by where they end, where the routes run at a house: into Saltcote's market and back to Brook Street by the bridge, and
## behind Hawton's inn and Howarth's west row.
const FEUD_ROUND := {"eddie": HAW_WEST, "tupp": HAW_WEST,
	# Over the moor top the route ends at the back of Inkpen Yard: out to the head of the street, down it and in from the south.
	"inkpen": [[Vector2(300, 265), Vector2(300, 301), Vector2(282, 301), Vector2(274, 294)]],
	"ottoline": [[Vector2(376, 61), Vector2(366, 66), Vector2(330, 62), Vector2(322, 30), Vector2(322, 4), Vector2(328, -28), Vector2(352, -24),
		Vector2(406, -22), Vector2(436, -22), Vector2(443.5, -31)]],
	"gideon": [[Vector2(443.5, -31), Vector2(436, -22), Vector2(406, -22), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4), Vector2(322, 30),
		Vector2(330, 62), Vector2(366, 66), Vector2(376, 61)]],
}
## The fights' ways, by where they end: round Wells Road's last house, over the bridge between the cities, by Chapel Rise's lane to the school, by the drove road to
## the grass north of the Tenter Fields, and round Brook Street to the open ground.
const FIGHTS_ROUND := {
	"chair_rank": [[Vector2(280, 59), Vector2(288, 60.5), Vector2(293.5, 67)]],  # round the east end of Wells Road's last house
	"ada": [[Vector2(293.5, 67), Vector2(288, 60.5), Vector2(280, 59)]],
	"pegg": [[Vector2(296, 60), Vector2(330, 62), Vector2(322, 30), Vector2(322, 4), Vector2(328, -28), Vector2(352, -24), Vector2(368, -23), Vector2(368, -36)],
		[Vector2(440, -60), Vector2(436, -22), Vector2(406, -22), Vector2(368, -23), Vector2(368, -36)]],
	"knock_rest": [[Vector2(368, -36), Vector2(368, -23), Vector2(406, -22), Vector2(436, -22), Vector2(440, -60)]],
	"gideon": [[Vector2(368, -36), Vector2(368, -23), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4), Vector2(322, 30), Vector2(330, 62), Vector2(366, 66), Vector2(376, 61)],
		[Vector2(388, 96), Vector2(366, 66), Vector2(376, 61)]],
	# From Miss Pegg the route runs at the back of the mill: round it, over the bridge and by the Cow and Calf road.
	"mayoring": [[Vector2(406, -8), Vector2(406, -22), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4), Vector2(322, 30), Vector2(330, 62), Vector2(366, 66), Vector2(388, 96)],
		[Vector2(376, 61), Vector2(366, 66), Vector2(388, 96)]],
}
## Lido Bank's ways, by where they end: off the bridge road along the river, to Wells Road and the dojo's gate by the Toffley road and back, and
## over the bridge to Saltcote's weir (from the mill's west end) and Nell.
const LIDO_IN := [Vector2(322, 30), Vector2(316.4, 26.8), Vector2(314.6, 23), Vector2(300, 23.8), Vector2(293.6, 23.6)]
const LIDO_ROUND := {
	"olive": [LIDO_IN, [Vector2(330, 62), Vector2(322, 30), Vector2(316.4, 26.8), Vector2(314.6, 23), Vector2(300, 23.8), Vector2(293.6, 23.6)],
		[Vector2(406, -8), Vector2(406, -22), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4), Vector2(322, 30), Vector2(316.4, 26.8), Vector2(314.6, 23), Vector2(300, 23.8)]],
	"lido": [LIDO_IN],
	"horace": [[Vector2(261.5, 66), Vector2(261.5, 61), Vector2(268, 60), Vector2(296, 60), Vector2(330, 62), Vector2(322, 30), Vector2(316.4, 26.8), Vector2(314.6, 23), Vector2(300, 23.8)]],
	"pump": [[Vector2(300, 23.8), Vector2(314.6, 23), Vector2(316.4, 26.8), Vector2(322, 30), Vector2(330, 62), Vector2(296, 60), Vector2(268, 57)]],
	"sensei": [[Vector2(268, 60), Vector2(261.5, 61), Vector2(261.5, 66)]],
	"weir": [[Vector2(300, 23.8), Vector2(314.6, 23), Vector2(316.4, 26.8), Vector2(322, 30), Vector2(322, 4), Vector2(328, -28), Vector2(352, -24), Vector2(390, -10), Vector2(387, -4)]],
	"nell": [[Vector2(387, -4), Vector2(390, -10), Vector2(406, -22), Vector2(406, -8)]],
}
## The wharf's ways: round the mill by its yard and the fork, and by the bridge between the cities.
const WHARF_WAY := [Vector2(436, -22), Vector2(434.8, -16), Vector2(438, -7), Vector2(440, 0)]
const WHARF_ROUND := {
	"titus": [[Vector2(440, 0), Vector2(438, -7), Vector2(434.8, -16), Vector2(436, -22), Vector2(406, -22), Vector2(406, -8)]],
	"wharf_vats": [WHARF_WAY, [Vector2(406, -8), Vector2(406, -22), Vector2(436, -22), Vector2(434.8, -16), Vector2(438, -7), Vector2(440, 0)], [Vector2(376, 61), Vector2(366, 66), Vector2(330, 62), Vector2(322, 30), Vector2(322, 4),
		Vector2(328, -28), Vector2(352, -24), Vector2(406, -22), Vector2(436, -22), Vector2(434.8, -16), Vector2(438, -7), Vector2(440, 0)]],
	"mordant": [WHARF_WAY],
	"bywater": [WHARF_WAY],
	"gideon": [[Vector2(440, 0), Vector2(438, -7), Vector2(434.8, -16), Vector2(436, -22), Vector2(406, -22), Vector2(352, -24), Vector2(328, -28), Vector2(322, 4),
		Vector2(322, 30), Vector2(330, 62), Vector2(366, 66), Vector2(376, 61)]],
}
## Garlic a choice pays on top of the quest's reward (quests.gd `act`).
const CHOICE_GOLD := {"salt_ale": {"grass": 200}, "brim_well": {"paid": -150}, "cove_foss": {"paid": -200},
	"edge_bull": {"paid": -200}, "nab_tea": {"sold": 250},
	"city_haw_lot": {"fee": 200}, "city_haw_flock": {"found": 200}, "city_haw_bid": {"sack": 350}, "city_how_proof": {"tell": 200},
	"city_how_pillar": {"back": 150}, "city_how_edition": {"sell": 400},
	"city_lido_deep": {"shins": 200}, "city_lido_tune": {"pump": 250}, "city_lido_stripes": {"spa": 350},
	"city_wharf_tide": {"truth": 200}, "city_wharf_third": {"arm": 250}, "city_wharf_stripes": {"charge": 300},
	"city_feud_word": {"exact": 150}, "city_feud_peace": {"insult": 400}}
const CRAG := Rect2(388, 141, 26, 20)  # the Cow, both tiers

var set_name := "toff"
var boss := ""
var lair := ""
var bots
var ow
var _g  # overworld_guide.gd, for its road routes
var _bad: Array = []  # what went wrong in the quest in hand
var _walked := 0.0
var _jumps := 0
var _held := {}  # where the walk was held, by 12 m square: how often
var _wild_fights := 0
var _up := ""  # the place a `climb` set the hero down on, until they go elsewhere


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _fail(why: String) -> void:
	_bad.append(why)
	bots.qb_fail(why)


func _need(ok: bool, what: String) -> void:
	if ok:
		print("CHECK ok %s" % what)
	else:
		_fail(what)


func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _place(id: String) -> Vector2:
	for pl in Land.PLACES:
		if pl.id == id:
			return pl.pos
	return Vector2(62, -8) if id == "harry" else Vector2.ZERO


# ---------------------------------------------------------------- walking and fighting

## Waits out any duel; returns what it ended as, or {} with none.
func _duel() -> Dictionary:
	var d = ow.duel
	if d == null:
		return {}
	var out := {"foe": d.def.display_name, "max": d.player_max_hp, "foe_max": d.def.max_hp}
	var guard := 0
	while ow.duel != null and guard < 20000:
		guard += 1
		if is_instance_valid(d):
			out["time"] = d.stats.time
			out["hp"] = d.p_hp
			out["foe_hp"] = d.e_hp
			out["hits"] = d.stats.hits_taken
			out["result"] = d.result
		await bots._ar_frame()
	await bots._ar_frame()
	return out


func _report(tag: String, r: Dictionary) -> void:
	print("TOFFQ duel %s foe=%s won=%s time=%.1f hits_taken=%d hp=%.0f/%.0f foe_hp=%.0f/%.0f level=%d" % [tag, str(r.get("foe", "?")).replace(" ", "_"),
		str(r.get("foe_hp", 1.0) <= 0.0), r.get("time", 0.0), r.get("hits", 0), r.get("hp", 0.0), r.get("max", 0.0), r.get("foe_hp", 0.0), r.get("foe_max", 0.0), Run.combat_level()])


## On foot to within `stop` of `to`, along the roads. False when it could not get there.
func _walk(to: Vector2, stop: float) -> bool:
	var path: PackedVector2Array = _g.route(_xz(ow.hero_pos), to)
	var i := 1
	var steps := 0
	var mark := _xz(ow.hero_pos)
	var side := 0.0
	var side_left := 0
	var turn := 1.0
	var limit := 3000
	for k in path.size() - 1:
		limit += int(path[k].distance_to(path[k + 1]) * 40.0)
	await bots._ar_ready(ow.hero_pos)
	# While walking the frame's own movement is held off (agreal_intercept); it also holds the land's streaming, so
	# every wait for chunks is made with it let go.
	bots._ar_on = true
	var chunk: Vector2i = ow.terrain._chunk_of(ow.hero_pos)
	while steps < limit:
		steps += 1
		var here := _xz(ow.hero_pos)
		if here.distance_to(to) <= stop:
			break
		# A corner the trail takes round a wall may be nearer than that: it is still walked to.
		while i < path.size() - 1 and here.distance_to(path[i]) < minf(2.5, 0.5 * path[i - 1].distance_to(path[i])):
			i += 1
		var v := path[i] - here
		var yaw := atan2(-v.x, -v.y) + (side if side_left > 0 else 0.0)
		side_left -= 1
		ow.hero_yaw = yaw
		ow.cam_yaw = yaw
		bots._ar_step(DT, Vector2(0, -1), true)
		_walked += here.distance_to(_xz(ow.hero_pos))
		if steps % 45 == 0:
			if _xz(ow.hero_pos).distance_to(mark) < 1.0:
				# Held by something: a jump, and a few steps to one side, the other side next time.
				# The trail is laid afresh from where the hero stands, as a player's is twice a second: it now knows the houses here.
				path = _g.route(_xz(ow.hero_pos), to)
				i = 1
				if ow.mover.try_jump():
					_jumps += 1
				var cell := Vector2i(_xz(ow.hero_pos) / 12.0)
				_held[cell] = int(_held.get(cell, 0)) + 1
				if int(_held[cell]) == 3:
					print("TOFFQ held at %.1f,%.1f going to %.1f,%.1f by %.1f,%.1f" % [ow.hero_pos.x, ow.hero_pos.z, to.x, to.y, path[i].x, path[i].y])
				turn = -turn
				side = 1.4 * turn
				side_left = 40
			mark = _xz(ow.hero_pos)
		var now: Vector2i = ow.terrain._chunk_of(ow.hero_pos)
		if now != chunk:
			chunk = now
			bots._ar_on = false
			await bots._ar_ready(ow.hero_pos)
			bots._ar_on = true
		if ow.duel != null:
			# A foe on the way: the fight is the game's own.
			bots._ar_on = false
			_wild_fights += 1
			_report("on-the-way", await _duel())
			bots._ar_on = true
	bots._ar_on = false
	return _xz(ow.hero_pos).distance_to(to) <= stop


func _set_down(id: String) -> void:
	var to := _place(id)
	print("TOFFQ climb skipped, set down at %s" % id)
	bots._ar_put(Vector3(to.x + 3.0, 0, to.y))
	await bots._ar_ready(ow.hero_pos)


## Walk to a place or a person. A walk that fails is a fault, and the hero is then set down there so the rest is checked.
func _go(id: String, stop := 6.0) -> void:
	if _up != "" and _up != id:
		await _set_down(SETS[set_name].climb[_up])
		_up = ""
	if SETS[set_name].get("climb", {}).has(id):
		if _up != id:
			await _go(SETS[set_name].climb[id], stop)
			await _set_down(id)
			_up = id
		return
	var to := _place(id)
	# The crag stands between the road below it and the moor behind: a player goes round its east end, and the routes
	# (overworld_guide.gd) know water and walls, not rock.
	var here := _xz(ow.hero_pos)
	if SETS[set_name].get("cliff", false) and absf(Land.walk_height(here.x, here.y) - Land.walk_height(to.x, to.y)) > 8.0:
		await _set_down(id)
		return
	if range(33).any(func(i: int) -> bool: return CRAG.has_point(here.lerp(to, i / 32.0))):
		var round_: Array = [Vector2(422, 134), Vector2(422, 163)]
		if here.y > CRAG.get_center().y:
			round_.reverse()
		for p: Vector2 in round_:
			await _walk(p, 3.0)
	var there: bool = await _walk(to, stop)
	var rounds: Variant = SETS[set_name].get("round", [])
	for way: Array in (rounds.get(id, []) if rounds is Dictionary else rounds):
		if there:
			break
		for p: Vector2 in way:
			await _walk(p, 3.0)
		there = await _walk(to, stop)
	if not there:
		_fail("could not walk to %s: held at %.1f,%.1f, %.1f short" % [id, ow.hero_pos.x, ow.hero_pos.z, _xz(ow.hero_pos).distance_to(to)])
		bots._ar_put(Vector3(to.x + 3.0, 0, to.y))
		await bots._ar_ready(ow.hero_pos)
	if id == "harry":  # his cart is put up as the hero comes near
		_need(await _until(func() -> bool: return ow.ents.any(func(e: Dictionary) -> bool: return e.get("id", "") == "harry")), "Harry stands by his cart")


func _talk(npc: String) -> Array:
	await _go(npc)
	_report_if(await _duel())
	return await bots._qb_talk(npc)


func _report_if(r: Dictionary) -> void:
	if not r.is_empty():
		_wild_fights += 1
		_report("on-the-way", r)


# ---------------------------------------------------------------- the two fights

## The land's foes of `wilds` out on the moor, fought one at a time until done.call().
func _hunt(wilds: Array, done: Callable) -> void:
	var spots: Array = []
	var land: Array = SETS[set_name].land
	for x in range(int(land[0]), int(land[1]), 16):
		for z in range(int(land[2]), int(land[3]), 16):
			if Land.in_bounds(x, z) and not Land.is_water(x, z) and Land.biome(x, z) == land[4]:
				spots.append(Vector2(x, z))
	spots.sort_custom(func(a, b): return a.distance_squared_to(_xz(ow.hero_pos)) < b.distance_squared_to(_xz(ow.hero_pos)))
	var si := 0
	var tries := 0
	var losses := 0
	while not done.call() and tries < 60 and losses < 3:
		tries += 1
		var f: Dictionary = bots._qb_foe(wilds)
		if f.is_empty():
			var s: Vector2 = spots[si % spots.size()]
			si += 1
			if not await _walk(s, 4.0):
				bots._ar_put(Vector3(s.x, 0, s.y))
				await bots._ar_ready(ow.hero_pos)
			await bots._qb_frames(8)
			continue
		await _walk(_xz(f.pos), 3.0)
		if done.call():
			break
		if ow.duel == null:
			if f.node == null or not is_instance_valid(f.node):
				continue
			ow.duels._start_duel(f)
		var r := await _duel()
		_report("kill", r)
		if r.get("foe_hp", 1.0) > 0.0:
			losses += 1
		await bots._qb_frames(2)
		await bots._lt_collect()
	if not done.call():
		_fail("could not put down enough of %s (%d duels tried, %d lost)" % [str(wilds), tries, losses])


func _boss_ents() -> Array:
	var q = ow.duels.qfoes
	if q == null:
		return []
	return q.ents.filter(func(e: Dictionary) -> bool: return e.quest == boss and is_instance_valid(e.node))


## By the Cow and Calf long enough for a quest foe that is due to stand (they are asked for once a second).
func _wait_foes() -> void:
	for i in 180:
		await bots._ar_frame()


func _absent(when: String) -> void:
	await _go(lair, 8.0)
	await _wait_foes()
	_need(_boss_ents().is_empty(), "%s is not at its place %s" % [boss, when])


func _fight_boss(quest: String, done: Callable) -> void:
	await _go(lair, 8.0)
	await _wait_foes()
	var ents := _boss_ents()
	var n := int(Quests.step(quest).need)
	_need(ents.size() == n, "%s stands at its place while the quest asks (found %d of %d)" % [boss, ents.size(), n])
	if ents.is_empty():
		return
	var e: Dictionary = ents[0]
	var at := _xz(e.pos)
	var ground := Land.walk_height(at.x, at.y)
	var top: float = ow.terrain.top_under(at.x, at.y, ground + 6.0)
	var free := 0
	for i in 16:
		var q := at + Vector2.from_angle(TAU * i / 16.0) * 1.8
		if ow.mover.is_free(Vector3(q.x, 0, q.y)):
			free += 1
	print("TOFFQ %s at=%.1f,%.1f ground=%.2f top=%.2f blocked=%s free_round=%d/16 crag=%s" % [boss, at.x, at.y, ground, top, ow.terrain._blocked(e.pos),
		free, "boxes" if (load("res://scripts/overworld_toff.gd") as GDScript).call(&"models") == null else "models"])
	_need(not ow.terrain._blocked(e.pos) and top <= ground + 0.1 and free >= 10, "%s stands on open ground, not in rock" % boss)
	# From the place on the road to him on foot, and no teleport if that fails.
	var spot := _place(lair)
	bots._ar_put(Vector3(spot.x, 0, spot.y))
	await bots._ar_ready(ow.hero_pos)
	var tries := 0
	while not done.call() and tries < n + 2:
		tries += 1
		if not _boss_ents().is_empty():
			at = _xz(_boss_ents()[0].pos)
		var there: bool = await _walk(at, 2.6)
		_need(there or ow.duel != null, "%s can be walked to (hero %.1f,%.1f)" % [boss, ow.hero_pos.x, ow.hero_pos.z])
		if ow.duel == null:
			await bots._qb_frames(3)
			var prompt: String = ow.prompt()
			_need(prompt.contains("FIGHT"), "%s is offered as a fight (prompt %s)" % [boss, prompt])
			ow.interact()
			await bots._ar_frame()
			if ow.duel == null:
				_fail("E at %s started no duel" % boss)
				return
		var r := await _duel()
		_report(boss, r)
		await bots._qb_frames(2)
		await bots._lt_collect()
	_need(done.call(), "%s is beaten" % boss)


# ---------------------------------------------------------------- Neil the Seal

## Frames of the land until `done`, four of its seconds at most.
func _until(done: Callable) -> bool:
	for i in 1200:
		if done.call():
			return true
		await bots._ar_frame()
	return done.call()


## Where he sleeps, on foot, with him marked on the map. Prints how he is dressed (neil_figure.gd `dress`).
func _neil() -> Dictionary:
	Run.data.flags.erase("neil_slot")
	ow.neil_rest.until = 0.0
	_need(await _until(func() -> bool: return ow.neil != null and ow.neil.at != Vector2.INF and ow.get_meta("race_marks", []) == [ow.neil.at]), "he is marked on the map")
	var at: Vector2 = ow.neil.at
	if not await _walk(at, 2.6):
		_fail("could not walk to Neil at %.1f,%.1f" % [at.x, at.y])
		bots._ar_put(Vector3(at.x + 3.0, 0, at.y))
		await bots._ar_ready(ow.hero_pos)
	var found := {}
	var stands := func() -> bool:
		for e: Dictionary in (ow.duels.qfoes.ents if ow.duels.qfoes != null else []):
			if e.quest == "neil" and is_instance_valid(e.node):
				found.merge(e, true)
		return not found.is_empty()
	_need(await _until(stands), "he lies there")
	if not found.is_empty():
		await bots._qb_frames(20)
		_dressed(found)
	return found


func _dressed(e: Dictionary) -> void:
	if is_instance_valid(e.node):
		print("TOFFQ neil rope=%s rota=%s note=%s says=%s" % [e.node._rope[0].visible, e.node._rota[0].visible, e.node._note.visible, e.node._snore[1].text])


func _wake_neil(done: Callable) -> void:
	for i in 3:
		var e := await _neil()
		if e.is_empty() or done.call():
			return
		_need(ow.prompt().contains("FIGHT"), "he can be woken (prompt %s)" % ow.prompt())
		ow.interact()
		await bots._ar_frame()
		_report("neil", await _duel())
		await bots._qb_frames(2)
		await bots._lt_collect()
		if done.call():
			break
	_need(done.call(), "he has had his say")


# ---------------------------------------------------------------- the quests

func _snap(r: Dictionary) -> Dictionary:
	var out := {"gold": int(Run.data.gold), "xp": {}, "mats": {}}
	for sk in r.get("xp", {}):
		out.xp[sk] = Run.skill_xp(sk)
	for m in r.get("mats", {}):
		out.mats[m] = Run.mat(m)
	return out


func _paid(id: String, before: Dictionary) -> void:
	var r: Dictionary = Quests.QUESTS[id].reward.duplicate()
	var extra := int((CHOICE_GOLD.get(id, {}) as Dictionary).get(str(Run.data.flags.get(id, "")), 0))
	if extra != 0:
		r["gold"] = int(r.get("gold", 0)) + extra
	if r.has("item"):
		_need(Run.data.inventory.has(r.item), "%s gave the %s" % [id, r.item])
	_need(int(Run.data.gold) - before.gold == int(r.get("gold", 0)), "%s paid %d garlic (paid %d)" % [id, r.get("gold", 0), int(Run.data.gold) - before.gold])
	for sk in before.xp:
		var want := int(round(int(r.xp[sk]) * Craft.XP_RATE))
		_need(Run.skill_xp(sk) - int(before.xp[sk]) == want, "%s gave %d %s xp (gave %d)" % [id, want, sk, Run.skill_xp(sk) - int(before.xp[sk])])
	for m in before.mats:
		_need(Run.mat(m) - int(before.mats[m]) == int(r.mats[m]), "%s gave %d %s (gave %d)" % [id, r.mats[m], m, Run.mat(m) - int(before.mats[m])])


## An `elf` step: on foot to each dark tree of the road, its prompt taken and its sign drawn.
func _light(st: Dictionary, done: Callable) -> void:
	while ow.elflamps == null:
		await bots._ar_frame()
	var el = ow.elflamps
	var way: int = el.SEED if st.way == "seed" else range(el.SEED).filter(func(w: int) -> bool: return el.WAYS[w][0] == st.way)[0]
	var row: Array = el.way_of(way)
	for i in (row[3] as Array).size():
		if done.call():
			return
		if el.lit(way, i):
			continue
		var t: Array = row[3][i]
		var turn := deg_to_rad(t[2])
		var by := Vector2(t[0], t[1]) + Vector2(sin(turn), cos(turn)) * 1.7
		_need(await _walk(by, 0.7), "%s %d can be walked to (hero %.1f,%.1f)" % [st.way, i, ow.hero_pos.x, ow.hero_pos.z])
		_report_if(await _duel())
		await bots._qb_frames(4)
		if ow.near.get("type", "") != "elflamp":
			_fail("%s %d is not offered (near %s)" % [st.way, i, ow.near.get("id", "")])
			return
		ow.interact()
		for d: String in row[2]:
			el.stroke(d)
		await bots._qb_frames(4)
		_need(el.lit(way, i), "%s %d is lit" % [st.way, i])


func _quest(id: String) -> void:
	var q: Dictionary = Quests.QUESTS[id]
	var flags: Dictionary = SETS[set_name].get("before", {}).get(id, {})
	if not flags.is_empty():
		Run.data.flags.merge(flags, true)
		Quests.touch()
	_need(Quests.offerable(id), "%s is offered on this save" % id)
	if SETS[set_name].has("bosses"):
		boss = SETS[set_name].bosses[id][0]
		lair = SETS[set_name].bosses[id][1]
	var has_boss: bool = q.steps.any(func(st: Dictionary) -> bool: return st.do == "kill" and boss in st.foes)
	if has_boss:
		await _absent("before the quest is taken")
	await _go(q.giver)
	_report_if(await _duel())
	_need(Quests.marker(q.giver) == "!", "%s's mark is over %s" % [id, q.giver])
	await bots._qb_talk(q.giver)
	for i in 6:  # a giver with other business gets to it first; a player talks again
		if Quests.started(id) or not SETS[set_name].get("shared", false):
			break
		await bots._qb_talk(q.giver)
	if not Quests.started(id):
		_fail("%s did not start at %s" % [id, q.giver])
		return
	var guard := 0
	while Quests.active(id) and guard < 10:
		guard += 1
		var st := Quests.step(id)
		var cur: int = bots._qb_state(id)
		var last: bool = cur == q.steps.size() - 1
		var moved := func() -> bool: return bots._qb_state(id) != cur
		match st.do:
			"reach":
				await _go(st.place)
				await bots._qb_reach(st.place)
			"neil":
				await _neil()
				_need(await _until(moved), "standing by him moves %s on" % id)
			"kill":
				if "neil" in st.foes:
					await _wake_neil(moved)
				elif (st.foes as Array)[0] == boss:
					await _fight_boss(id, moved)
				else:
					await _hunt(st.foes, moved)
			"bring", "talk", "choose":
				var npc := Quests.step_to(st)
				await _go(npc)
				_report_if(await _duel())
				if st.do == "bring":
					bots._qb_need(st.mats)
				var held := {}
				for m in st.get("mats", {}):
					held[m] = Run.mat(m)
				var before := _snap(q.reward)
				await bots._qb_talk(npc)
				for i in 6:
					if moved.call() or not SETS[set_name].get("shared", false):
						break
					before = _snap(q.reward)
					await bots._qb_talk(npc)
				# The choice the pick asks for is the one the save holds (`--pick=2` takes a third where there is one).
				if st.do == "choose" and st.choices.all(func(c: Array) -> bool: return c.size() < 3):
					var want := str(st.choices[mini(bots._qb_pick, st.choices.size() - 1)][1])
					_need(str(Run.data.flags.get(id, "")) == want, "%s took the choice %s (holds %s)" % [id, want, Run.data.flags.get(id, "")])
					print("TOFFQ choice %s %s" % [id, Run.data.flags.get(id, "")])
				for m in held:
					_need(Run.mat(m) == int(held[m]) - int(st.mats[m]), "%s: %d %s handed over" % [id, st.mats[m], m])
				if last and not Quests.active(id):
					_paid(id, before)
			"elf":
				await _light(st, moved)
			_:
				_fail("%s has a step this bot does not know: %s" % [id, st.do])
				return
		if not moved.call():
			_fail("%s stayed at step %d (%s)" % [id, cur, st.do])
			return
		print("TOFFQ step %s %d/%d done" % [id, cur + 1, q.steps.size()])
	_need(bots._qb_state(id) == 99, "%s is done" % id)
	var ask: Array = Quests.ids() if SETS[set_name].get("shared", false) else SETS[set_name].order
	var more: bool = ask.any(func(o: String) -> bool: return Quests.QUESTS[o].giver == q.giver and Quests.offerable(o))
	# A homecoming or a fight (quests_city.json) may open the moment a line ends, and marks its giver.
	more = more or Quests.ids().any(func(o: String) -> bool: return o.begins_with("city_") and Quests.QUESTS[o].giver == q.giver and Quests.offerable(o))
	_need(Quests.marker(q.giver) == "" or more or q.giver == "maryjane" or q.giver == "hetty", "%s leaves no mark over %s" % [id, q.giver])
	if has_boss:
		await _absent("after he is beaten")


func run() -> void:
	boss = SETS[set_name].boss
	lair = SETS[set_name].place
	var order: Array = SETS[set_name].order
	while not Quests.road(true):
		await ow.get_tree().process_frame  # the east's quests come in the east's pack (quests.gd road())
	if set_name != "toff":
		Run.data.quests["toff_hat"] = {"step": Quests.QUESTS["toff_hat"].steps.size(), "count": 0, "done": true}
		Quests.touch()
	if set_name == "cove":  # its gate: any one Brimstone quest
		Run.data.quests["brim_road"] = {"step": Quests.QUESTS["brim_road"].steps.size(), "count": 0, "done": true}
		Quests.touch()
	while set_name in ["road", "odd", "elf", "neil", "union"] and not Quests.road(true):
		await ow.get_tree().process_frame  # its quests come in the east's pack (quests.gd road())
	for id: String in SETS[set_name].get("seed", []):
		Run.data.quests[id] = {"step": Quests.QUESTS[id].steps.size(), "count": 0, "done": true}
		Quests.touch()
	if set_name == "harry":  # a test run does not stand him unasked (overworld_duels.gd); his first greeting is the `harry` check's
		Run.data.flags["harry_met"] = 1
		ow.tradesman()
	if SETS[set_name].has("charter"):
		Run.data.flags["city_charter"] = SETS[set_name].charter[bots._qb_pick % 3]
		Quests.touch()
	_g = (load("res://scripts/overworld_guide.gd") as GDScript).new(ow)
	print("TOFFQ start test=%s combat=%d pick=%d quality=%s" % [Run.test_start, Run.combat_level(), bots._qb_pick, Run.quality_level()])
	await bots._ar_ready(ow.hero_pos)
	bots._qb_audit()
	var audit_fails := int(Engine.get_meta("qb_fails", 0))
	var done := 0
	for id in order:
		_bad = []
		var t0 := Time.get_ticks_msec()
		await _quest(id)
		var ok: bool = _bad.is_empty() and bots._qb_state(id) == 99
		if ok:
			done += 1
		print("TOFFQ quest %s %s %ds %s" % [id, "ok" if ok else "FAIL", (Time.get_ticks_msec() - t0) / 1000, " | ".join(_bad)])
	var bad: Array = ow.hud.journal_check()
	if not bad.is_empty():
		bots.qb_fail("journal text overflows for %s" % str(bad))
	var fails := int(Engine.get_meta("qb_fails", 0))
	for cell: Vector2i in _held:
		if _held[cell] >= 4:
			print("TOFFQ held near %d,%d x%d" % [cell.x * 12 + 6, cell.y * 12 + 6, _held[cell]])
	print("TOFFQ walked=%.0f jumps=%d fights_on_the_way=%d audit_fails=%d" % [_walked, _jumps, _wild_fights, audit_fails])
	(_g.ow as Node).free()
	print("TOFFQ DONE quests=%d/%d fails=%d" % [done, order.size(), fails])
	ow.get_tree().quit()

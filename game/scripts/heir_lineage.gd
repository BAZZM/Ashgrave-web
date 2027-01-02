extends RefCounted
## Read-only appearance rules for the local modular heir. A fitting preview
## lives on the figure, never on Run.data or an equipment/network dictionary.

const LEVELS := [1, 10, 25, 45, 70, 90]
const NAMES := ["Ashen Blade", "Veiled Scout", "Knife Bearer", "Blacksteel", "Exiled Noble", "Hollow Assassin"]
const DETAILS := [
	"Burnt travelling coat and a rust scarf",
	"Straw road hat on the back, ochre scarf and split tails",
	"Six throwing knives in a fan, reed scales on one arm",
	"Horned brow, laced neck guard, square shoulder boards",
	"The house coat, high collar and old gold",
	"Quilled shoulders, ribboned shroud, broken crown",
]
# Alternate boss outcomes unlock the same keepsake. A trophy appears once.
const TROPHIES := [
	["Cinder tooth", "Cinder Warden or Gaz", ["guardian1", "gaz"], "cinder"],
	["Widow's edge", "Ashbound Duelist or Precentor", ["guardian2", "precentor"], "edge"],
	["Grave ribs", "Gravemaul or Jamsheed", ["guardian3", "jamsheed", "jamsheed_last"], "ribs"],
	["Drowned bell", "Gate Keeper or Drowned Abbess", ["guardian4", "abbess"], "bell"],
	["Hollow seal", "Hollow Regent or Usurper", ["guardian5", "usurper"], "seal"],
	["Crown shard", "Unburied King", ["king"], "shard"],
]


## The last rank's black cloth went into the dim of the arena: its two blacks a step up to a cold slate, for the ink to be
## seen between the feathers, and the torn crest's thread in bone. Material name -> [colour, how far to it].
const HOLLOW_LIFT := {"cloth_storm": [Color("#4a5470"), 0.42], "cloth_storm_b": [Color("#5c6886"), 0.42], "hollow_raven": [Color("#4a5470"), 0.42],
	"hollow_crow": [Color("#5c6886"), 0.42], "felt": [Color("#5c6886"), 0.42], "house_thread": [Color("#e2d8b8"), 0.7]}


static func rank_for(level: int) -> int:
	var r := 0
	while r + 1 < LEVELS.size() and level >= LEVELS[r + 1]:
		r += 1
	return r


static func trophies(save: Dictionary) -> int:
	var bits := 0
	var kills: Array = save.get("looted", [])
	for i in TROPHIES.size():
		for boss in TROPHIES[i][2]:
			if boss in kills:
				bits |= 1 << i
	# Older saves can predate first-drop records. A cleared stair also
	# proves its guardian was beaten, even after a death or tower reset.
	var cleared := clampi(int(save.get("best_floor", 1)) - 1, 0, 5)
	if int(save.get("loop", 0)) > 0:
		cleared = 5
	bits |= (1 << cleared) - 1
	var flags: Dictionary = save.get("flags", {})
	if str(flags.get("gaz", "")) in ["kill", "spare"]:
		bits |= 1
	if int(str(flags.get("jamsheed_beaten", "0"))) > 0 or str(flags.get("jam", "")) in ["kill", "spare"]:
		bits |= 4
	return bits


static func preview_level(value: int) -> int:
	return LEVELS[value - 1] if value >= 1 and value <= LEVELS.size() else Run.combat_level()


static func dress(slots: Dictionary, eq: Dictionary, preview: int) -> void:
	var rank := rank_for(preview_level(preview))
	var armour := str(eq.get("armour", "worn_plate"))
	var helm := str(eq.get("helm", "plain_sallet"))
	var worn_set := str(Items.info(armour).get("set", ""))
	var line := str(Items.SETS.get(worn_set, {}).get("like", worn_set))
	var cut: String = {"duelist": "foil", "warden": "keep"}.get(line, "ash")
	var bits := trophies(Run.data)
	if preview == 17:
		bits = (1 << TROPHIES.size()) - 1
	elif preview >= 11 and preview <= 16:
		bits |= 1 << (preview - 11)
	var additions := []
	if cut == "ash":
		slots["shoulder_l"] = []
		slots["hands"] = ["hands_ash_gloves"]
		if rank in [1, 2]:
			slots["arms"] = ["arms_heir_cracks","arms_heir_wraps"]
		elif rank >= 3:
			slots["arms"] = ["arms_heir_cracks","arms_keep"]
		slots["legs"] = [["legs_ash_soot"], ["legs_ash_scout"], ["legs_ash_night"], ["legs_heir_trousers", "legs_keep"], ["legs_ash_soot"], ["legs_ash_soot"]][rank]
	# The plain starter head is the only one replaced by a level hood.
	if helm in ["", "plain_sallet"]:
		slots["head"] = ["head_lineage_r%d" % (rank + 1)]
		slots["hair"] = []
		if rank >= 3:
			slots["face"] = ["face_lineage_steel"]
	# Each set keeps its own cut, even in a preview of a lower combat level.
	if worn_set == line:
		# The outline says the rank from behind: its own shoulders over any of the three cuts (tools/hollow.py). The other
		# sets keep their own complete silhouettes and show the rank at the nape (`marks`).
		additions.append("night_r%d" % (rank + 1))
		slots["cloak"] = ["mantle_ash_r%d" % (rank + 1) if cut == "ash" else "mantle_%s_%s" % [cut, "rag" if rank < 2 else ("split" if rank < 4 else ("house" if rank == 4 else "heir"))]]
		if cut == "ash":
			slots["skirt"] = ["skirt_ash_%d" % (rank + 1)]
			slots["neck"] = [["neck_pilgrim", "neck_ash_moss", "neck_ash_night", "neck_ash_night", "neck_ash_wine", "neck_ash_night"][rank]]
			slots["feet"] = [["feet_ash_boots", "feet_ash_scout", "feet_ash_boots", "feet_keep", "feet_ash_noble", "feet_ash_noble"][rank]]
		else:
			slots["skirt"] = ["skirt_%s_%s" % [cut, "late" if rank >= 3 else "early"]]
			if cut == "foil":
				slots["feet"] = ["feet_ash_noble" if rank >= 4 else "feet_ash_boots"]
	elif worn_set != "wick":  # its own shoulders stay, and the rank hangs at the nape (the Wickkeeper's basket is there)
		additions.append("mark_r%d" % (rank + 1))
	if rank >= 1:
		var weapon: Dictionary = Items.WEAPONS.get(str(eq.get("weapon", "")), {})
		var family := str(weapon.get("family", "longsword"))
		if family in ["longsword", "greatsword", "twin"]:
			additions.append("carry_" + family)
	if rank >= 2:
		additions.append("rank_" + str(rank))
	for i in TROPHIES.size():
		if bits & (1 << i):
			additions.append("trophy_" + str(TROPHIES[i][3]))
	slots["lineage"] = additions

extends RefCounted
## Read-only appearance rules for the local modular heir. A fitting preview
## lives on the figure, never on Run.data or an equipment/network dictionary.

const LEVELS := [1, 10, 25, 45, 70, 90]
const NAMES := ["Ashen Blade", "Veiled Scout", "Knife Bearer", "Blacksteel", "Exiled Noble", "Last Heir"]
const DETAILS := [
	"Travel scarf and a ragged mantle",
	"Fitted hood, bracers and weapon sheath",
	"Knife belt and divided cloak",
	"Blackened guard and etched plates",
	"Embroidered cloak and house chain",
	"Goldwork, signet and ancestral mantle",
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
		if rank == 0:
			slots["legs"] = ["legs_heir_trousers"]
			slots["shoulder_l"] = []
		elif rank < 3:
			slots["arms"] = ["arms_heir_cracks","arms_heir_wraps"]
		else:
			slots["arms"] = ["arms_heir_cracks","arms_keep"]
			slots["shoulder_l"] = ["shoulder_l_keep"]
			slots["legs"] = ["legs_heir_trousers","legs_keep"]
	# The plain starter head is the only one replaced by a level hood.
	if helm in ["", "plain_sallet"]:
		slots["head"] = ["head_lineage_" + ("noble" if rank >= 4 else "ash")]
		slots["hair"] = []
		if rank >= 3:
			slots["face"] = ["face_lineage_steel"]
	# Each set keeps its own cut, even in a preview of a lower combat level.
	var mantle := "rag" if rank < 2 else ("split" if rank < 4 else ("house" if rank == 4 else "heir"))
	if worn_set == line:
		additions.append("night_house" if rank>=4 else ("night_reed" if rank>=2 else "night_ash"))
		# Tier IV and V sets keep their own complete silhouettes.
		slots["cloak"] = ["mantle_%s_%s" % [cut, mantle]]
	if rank >= 1:
		var weapon: Dictionary = Items.WEAPONS.get(str(eq.get("weapon", "")), {})
		var family := str(weapon.get("family", "longsword"))
		if family in ["longsword", "greatsword", "twin"]:
			additions.append("carry_" + family)
	if rank >= 2:
		additions.append("rank_" + str(rank))
	for i in TROPHIES.size():
		if bits & (1 << i):
			additions.append("hollow_" + str(TROPHIES[i][3]))
	slots["lineage"] = additions

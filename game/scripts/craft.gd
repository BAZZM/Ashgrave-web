class_name Craft
extends RefCounted

## Skills, perks and the xp curve are data in game/data/skills.json; materials, recipes and tool names in
## game/data/crafting.json. Both are read once through Content (docs/CONTENT_DATA.md).
static var SKILLS: Dictionary = Content.dict("skills", "skills")
static var COMBAT: Array = Content.list("skills", "combat")
static var MAX_LEVEL: int = Content.whole("skills", "max_level")
static var PERKS: Dictionary = Content.dict("skills", "perks")
## The xp curve (skills.json `xp_curve`). "runic": each level costs about 10% more than the one before (the step
## from level l is base * 2^(l/double) + l, a quarter of it, times scale), so 99 is a long grind while the early
## levels come in a few fights. The old curve, XP_SQUARE * n * n + XP_LINEAR * n with n = level - 1, is kept to move
## saves made before it (Run._migrate, save key `xpc`).
static var XP_CURVE: Dictionary = Content.dict("skills", "xp_curve")
static var XP_SQUARE: int = int(XP_CURVE.get("square", 0))
static var XP_LINEAR: int = int(XP_CURVE.get("linear", 0))
static var XP_TABLE: Array = _xp_table()
## Every xp gain in every skill is multiplied by this (skills.json `xp_rate`; 10 while the game is small, for testing).
static var XP_RATE: float = Content.number("skills", "xp_rate")
static var MATS: Dictionary = Content.dict("crafting", "materials")
static var RECIPES: Array = Content.list("crafting", "recipes")
static var TOOL_NAMES: Array = Content.list("crafting", "tool_names")


static func _xp_table() -> Array:
	var out: Array = [0, 0]
	if str(XP_CURVE.get("kind", "")) != "runic":
		return out
	var scale := float(XP_CURVE.get("scale", 1.0))
	var base := float(XP_CURVE.get("base", 300))
	var dbl := float(XP_CURVE.get("double", 7))
	var points := 0.0
	for l in range(1, MAX_LEVEL):
		points += floorf(l + base * pow(2.0, l / dbl))
		out.append(int(round(scale * floorf(points / 4.0))))
	return out


static func xp_for(level: int) -> int:
	if XP_TABLE.size() > 2:
		return int(XP_TABLE[clampi(level, 1, MAX_LEVEL)])
	return old_xp_for(level)


static func old_xp_for(level: int) -> int:
	var n := level - 1
	return XP_SQUARE * n * n + XP_LINEAR * n


## Xp on the old curve moved to the same level and the same share of the way to the next one on today's curve.
static func xp_moved(xp: int) -> int:
	if XP_TABLE.size() <= 2 or xp <= 0:
		return xp
	var lvl := 1
	while lvl < MAX_LEVEL and xp >= old_xp_for(lvl + 1):
		lvl += 1
	if lvl >= MAX_LEVEL:
		return xp_for(MAX_LEVEL) + (xp - old_xp_for(MAX_LEVEL))
	var share := float(xp - old_xp_for(lvl)) / float(old_xp_for(lvl + 1) - old_xp_for(lvl))
	return xp_for(lvl) + int(share * (xp_for(lvl + 1) - xp_for(lvl)))


static func level_for(xp: int) -> int:
	var lvl := 1
	while lvl < MAX_LEVEL and xp >= xp_for(lvl + 1):
		lvl += 1
	return lvl


## A recipe's display name (the bow shows as the crossbow while the rigged hero is in use).
static func label(r: Dictionary) -> String:
	if r.get("out", {}).get("item", "") == "hunters_bow":
		return Items.bow_name()
	return r.name


static func recipes_for(skill: String) -> Array:
	return RECIPES.filter(func(r): return r.skill == skill)


static func recipe_for_item(id: String) -> Dictionary:
	for r: Dictionary in RECIPES:
		if r.out.get("item", "") == id:
			return r
	return {}


static func next_recipe(skill: String, level: int) -> Dictionary:
	var next := {}
	for r: Dictionary in RECIPES:
		if r.skill == skill and int(r.level) > level and (next.is_empty() or int(r.level) < int(next.level)):
			next = r
	return next


static func inputs_text(r: Dictionary) -> String:
	var parts: Array = []
	for m in r["in"]:
		parts.append("%d/%d %s" % [Run.mat(m), r["in"][m], MATS[m].name])
	return ",  ".join(parts)


static func already_has(r: Dictionary) -> bool:
	var out: Dictionary = r.out
	if out.has("item"):
		return Run.data.inventory.has(out.item)
	if out.has("tool"):
		return int(Run.data.tools.get(out.tool[0], 0)) >= int(out.tool[1])
	return false


static func missing_material(r: Dictionary) -> String:
	for m in r["in"]:
		if Run.mat(m) < int(r["in"][m]):
			return m
	return ""


static func blocker(r: Dictionary) -> String:
	if Run.skill(r.skill) < int(r.level):
		return "Needs %s %d" % [SKILLS[r.skill].name, r.level]
	if already_has(r):
		return "Already owned"
	if missing_material(r) != "":
		return "Missing materials"
	if r.out.has("flask") and int(Run.data.potions) >= Items.MAX_FLASKS:
		return "Flasks are full"
	return ""


static func make(r: Dictionary) -> bool:
	if blocker(r) != "":
		return false
	for m in r["in"]:
		Run.add_mat(m, -int(r["in"][m]))
	var out: Dictionary = r.out
	if out.has("mat"):
		Run.add_mat(out.mat, int(out.n))
	elif out.has("item"):
		Run.add_item(out.item)
	elif out.has("tool"):
		Run.data.tools[out.tool[0]] = int(out.tool[1])
	elif out.has("flask"):
		Run.data.potions = mini(int(Run.data.potions) + int(out.flask), Items.MAX_FLASKS)
	elif out.has("oil"):
		Run.data.settings["oil"] = [str(out.oil), int(out.get("fights", 5))]
		Run.captions.append("%s oil on the blade for %d fights. It replaces the blade's own element." % [str(out.oil).capitalize(), int(out.get("fights", 5))])
	elif out.has("whetstone"):
		Run.add_whetstones(int(out.whetstone))
	Run.Marks.made(r, Run.skill(r.skill), Run.data, Run.xp_log)
	Run.tally("made", str(r.name), int(out.get("n", 1)))
	Run.train(r.skill, int(r.xp))
	Run.save()
	return true

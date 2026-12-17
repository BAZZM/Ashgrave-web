class_name Craft
extends RefCounted

## Skills, perks and the xp curve are data in game/data/skills.json; materials, recipes and tool names in
## game/data/crafting.json. Both are read once through Content (docs/CONTENT_DATA.md).
static var SKILLS: Dictionary = Content.dict("skills", "skills")
static var COMBAT: Array = Content.list("skills", "combat")
static var MAX_LEVEL: int = Content.whole("skills", "max_level")
static var PERKS: Dictionary = Content.dict("skills", "perks")
## Total xp to reach a level: XP_SQUARE * n * n + XP_LINEAR * n, with n = level - 1.
static var XP_SQUARE: int = int(Content.dict("skills", "xp_curve").get("square", 0))
static var XP_LINEAR: int = int(Content.dict("skills", "xp_curve").get("linear", 0))
static var MATS: Dictionary = Content.dict("crafting", "materials")
static var RECIPES: Array = Content.list("crafting", "recipes")
static var TOOL_NAMES: Array = Content.list("crafting", "tool_names")


static func xp_for(level: int) -> int:
	var n := level - 1
	return XP_SQUARE * n * n + XP_LINEAR * n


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


static func blocker(r: Dictionary) -> String:
	if Run.skill(r.skill) < int(r.level):
		return "Needs %s %d" % [SKILLS[r.skill].name, r.level]
	if already_has(r):
		return "Already owned"
	for m in r["in"]:
		if Run.mat(m) < int(r["in"][m]):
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
	Run.train(r.skill, int(r.xp))
	Run.save()
	return true

class_name Items
extends RefCounted

## The item tables are data: game/data/items.json, read once through Content (docs/CONTENT_DATA.md).
## The smith stocks every item that has a price; there is no separate stock list.
static var SLOTS: Array = Content.list("items", "slots")
static var STARTING: Dictionary = Content.dict("items", "starting")
static var WEAPONS: Dictionary = Content.dict("items", "weapons")
static var ARMOUR: Dictionary = Content.dict("items", "armour")
static var RANGED: Dictionary = Content.dict("items", "ranged")
static var SPELLS: Dictionary = Content.dict("items", "spells")
static var SETS: Dictionary = Content.dict("items", "sets")
static var ELEMENT_COLORS: Dictionary = Content.dict("items", "element_colors")
static var UPGRADE_MAX: int = Content.whole("items", "upgrade_max")
static var FLASK_PRICE: int = Content.whole("items", "flask_price")
static var MAX_FLASKS: int = Content.whole("items", "max_flasks")
## Weapon families: the word that describes one, and its blade on the hero.
## Tier n opens at Blade (weapons) or Guard (armour) level LADDER.levels[n - 1].
static var LADDER: Dictionary = Content.dict("items", "ladder")
## Combining (owner, 17 Dec): a spare copy of a weapon, joined to the one you have at the smith, is one upgrade level;
## the Smithing level each upgrade level needs (index 0: to +1).
static var COMBINE: Dictionary = Content.dict("items", "combine")
static var FAMILIES: Dictionary = Content.dict("items", "families")


static func exists(id: String) -> bool:
	return WEAPONS.has(id) or ARMOUR.has(id) or RANGED.has(id) or SPELLS.has(id)


static func info(id: String) -> Dictionary:
	for table in [WEAPONS, ARMOUR, RANGED, SPELLS]:
		if table.has(id):
			if id == "hunters_bow":
				var d: Dictionary = (table[id] as Dictionary).duplicate()
				d.name = bow_name()
				return d
			return table[id]
	return {}


## The ranged weapon's name.
static func bow_name() -> String:
	return "Hunter's Bow"


## The Smithing level that combining a spare into a weapon at upgrade level `level` needs (to reach level + 1).
static func combine_smithing(level: int) -> int:
	var need: Array = COMBINE.smithing
	return int(need[clampi(level, 0, need.size() - 1)])


## A weapon's rung on the ladder, 1 to 5 (1 for anything without one).
static func tier(id: String) -> int:
	return clampi(int(info(id).get("tier", 1)), 1, (LADDER.levels as Array).size())


## The gate_skill level an item's tier opens at.
static func tier_level(id: String) -> int:
	return int((LADDER.levels as Array)[tier(id) - 1])


static func tier_name(id: String) -> String:
	return String((LADDER.names as Array)[tier(id) - 1])


## The skill whose level opens an item's tier, RuneScape-style: Blade for weapons, Guard for helms, armour and
## shields; "" for anything off the ladder (rings, ranged, spells).
static func gate_skill(id: String) -> String:
	if WEAPONS.has(id):
		return "blade"
	if slot_of(id) in ["helm", "armour", "shield"]:
		return "guard"
	return ""


## Can the hero use it yet, with `level` in its gate_skill?
static func wieldable(id: String, level: int) -> bool:
	return gate_skill(id) == "" or level >= tier_level(id)


static func tier_limit(skill: String) -> int:
	return 3 if skill == "guard" else (LADDER.levels as Array).size()


static func next_tier(skill: String, level: int) -> int:
	var levels: Array = LADDER.levels
	for i in range(1, tier_limit(skill)):
		if level < int(levels[i]):
			return i + 1
	return 0


## The highest tier opened by this gain, or 0.
static func tier_opened(before: int, after: int, skill := "blade") -> int:
	var levels: Array = LADDER.levels
	for i in range(tier_limit(skill) - 1, 0, -1):
		if before < int(levels[i]) and after >= int(levels[i]):
			return i + 1
	return 0


static func gate_label(id: String) -> String:
	var skill := gate_skill(id)
	return "%s %d" % [skill.capitalize(), tier_level(id)] if skill != "" else ""


static func slot_of(id: String) -> String:
	if WEAPONS.has(id):
		return "weapon"
	return info(id).get("slot", "")


static func for_slot(slot: String) -> Array:
	var out: Array = []
	for table in [WEAPONS, ARMOUR, RANGED, SPELLS]:
		for id in table:
			if slot_of(id) == slot:
				out.append(id)
	return out


static func upgrade_price(id: String, level: int) -> int:
	return int(maxf(float(info(id).price), 250.0) * 0.6 * (level + 1))


static func describe(id: String) -> String:
	var d := info(id)
	var parts: Array = []
	if SPELLS.has(id):
		return d.desc
	if RANGED.has(id):
		return "%d shots a fight. Interrupts a windup" % d.shots
	if WEAPONS.has(id):
		parts.append(FAMILIES[d.family].word)
		parts.append("%d%% damage" % int(round(float(d.damage) * 100.0)))
		if d.element != "":
			parts.append(String(d.element).capitalize())
		if str(d.get("trait", "")) != "":
			parts.append(str(preload("res://scripts/combat_tune.gd").TRAIT_WORDS.get(d.trait, "")))
		return ", ".join(parts)
	if d.has("def"): parts.append("%d defence" % d.def)
	if d.has("hp"): parts.append("+%d health" % d.hp)
	if d.has("shield"): parts.append("%d shield" % d.shield)
	if d.has("perfect_block"): parts.append("%s perfect block" % ("wide" if d.perfect_block > 0.25 else ("tight" if d.perfect_block < 0.15 else "normal")))
	if d.has("dodge"): parts.append("+%d dodge" % d.dodge)
	if d.has("dodge_regen"): parts.append("dodge refills %s" % ("faster" if d.dodge_regen > 1.0 else "slower"))
	if d.has("window"): parts.append("wider parry")
	if d.has("surge"): parts.append("surge fills faster")
	if d.has("leech"): parts.append("parries heal %d" % d.leech)
	if d.get("set", "") != "":
		parts.append("%s set" % SETS[d.set].name)
	return ", ".join(parts) if not parts.is_empty() else "Plain but honest"


## What the hero looks like in this gear, from the "hero_look" table of items.json: the plain hero, then what
## the weapon's family and each worn item change. `over` values that start with "@" are an element's colour.
static func hero_look(eq: Dictionary, upgrades := {}) -> Dictionary:
	var hl := Content.dict("items", "hero_look")
	var w: Dictionary = info(eq.weapon)
	var lvl := int(upgrades.get(eq.weapon, 0))
	var fam: Dictionary = FAMILIES[w.family]
	var look := {"style": hl.style, "body": hl.body, "accent": hl.accent}
	var over: Dictionary = (hl.over as Dictionary).duplicate(true)
	over["blade"] = (fam.blade as Array).duplicate()
	over["back_blade"] = fam.back_blade
	if w.element != "" or lvl > 0:
		over["runes"] = true
		over["rune_color"] = ELEMENT_COLORS.get(w.element, hl.runes.rune_color)
		over["rune_power"] = hl.runes.rune_power + hl.runes.rune_power_per_upgrade * lvl
	for slot in SLOTS:
		var id: String = eq.get(slot, "")
		if id == "":
			continue
		# What wearing anything in this slot shows, then what this item shows.
		over.merge((hl.slots.get(slot, {}) as Dictionary).duplicate(true), true)
		var row: Dictionary = hl.items.get(id, {})
		for k in ["body", "accent"]:
			if row.has(k):
				look[k] = row[k]
		var item_over: Dictionary = (row.get("over", {}) as Dictionary).duplicate(true)
		for k in item_over:
			if item_over[k] is String and (item_over[k] as String).begins_with("@"):
				item_over[k] = ELEMENT_COLORS[(item_over[k] as String).substr(1)]
		over.merge(item_over, true)
	look["over"] = over
	return look

class_name Items
extends RefCounted

## The item tables are data: game/data/items.json, read once through Content (docs/CONTENT_DATA.md).
## The smith stocks every item that has a price; there is no separate stock list.
static var SLOTS: Array = Content.list("items", "slots")
static var STARTING: Dictionary = Content.dict("items", "starting")
## Its own copy, as ARMOUR is: the generated pieces the hero has, or could pick up, stand in it too (arms.gd, arms_wear.gd `register`).
static var WEAPONS: Dictionary = Content.dict("items", "weapons").duplicate()
static var ARMOUR: Dictionary = Content.dict("items", "armour").duplicate()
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
## the Smithing level each upgrade level needs (index 0: to +1; past +2 only generated weapons go, `rank_max`).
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


## A bow takes an arrow from the bag for each shot; throwing knives do not.
static func is_bow(id: String) -> bool:
	return RANGED.has(id) and id != "throwing_knives"


## The ranged weapon's name.
static func bow_name() -> String:
	return "Hunter's Bow"


## The Smithing level that combining a spare into a weapon at upgrade level `level` needs (to reach level + 1).
static func combine_smithing(level: int) -> int:
	var need: Array = COMBINE.smithing
	return int(need[clampi(level, 0, need.size() - 1)])


## What stands in for a generated piece where its id means nothing: other players' games, icons, mastery. Any other
## item stands for itself.
static func stand_in(id: String) -> String:
	return str(info(id).get("like", id))


## The last rank fusing can bring a piece to: a generated weapon's row says its own.
static func rank_max(id: String) -> int:
	return int(info(id).get("ranks", UPGRADE_MAX))


## How much harder a weapon of this rank cuts: 15% a rank to UPGRADE_MAX, 8% for each one a generated weapon goes past it.
static func rank_gain(level: int) -> float:
	return 0.15 * mini(level, UPGRADE_MAX) + 0.08 * maxi(level - UPGRADE_MAX, 0)


## The same for a piece of armour's own defence, health and shield: 10% a rank, then 3%.
static func fuse_gain(level: int) -> float:
	return float(preload("res://scripts/combat_tune.gd").FUSE_ARMOUR) * mini(level, UPGRADE_MAX) + 0.03 * maxi(level - UPGRADE_MAX, 0)


## What the smith pays for it: generated weapons are found by the armful, so he pays less of their price.
static func worth(id: String) -> int:
	var d := info(id)
	return int(int(d.price) * (0.15 if d.has("forged") else 0.4))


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


static func tier_limit(_skill: String) -> int:
	return (LADDER.levels as Array).size()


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


## The dungeon a piece belongs to (items.json `theme`), "" for none. Its pieces fuse with each other's spares, and grow by
## fusing only: the smith does not hone them for garlic.
static func theme(id: String) -> String:
	return str(info(id).get("theme", ""))


## Every piece of a dungeon's gear.
static func gear_of(from: String) -> Array:
	var out: Array = []
	for table: Dictionary in [WEAPONS, ARMOUR]:
		for id: String in table:
			if str(table[id].get("theme", "")) == from:
				out.append(id)
	return out


## An effect's name, and what it does at `rank` in a few words. A generated piece's row says the rank it starts at (`rank`).
const EFFECT_NAMES := {"mending": "Mending", "fire_ward": "Fire ward", "frost_ward": "Frost ward", "double": "Paper double",
	"bleed": "Bleed", "burn": "Burn", "chill": "Chill", "quake": "Quake",
	"snare": "Snare", "shock": "Shock", "keen": "Keen", "thorns": "Thorns", "steady": "Steady", "mirror": "Mirror"}
const EFFECT_WORDS := {"mending": "heals %.1f%% a minute", "fire_ward": "%d%% off fire blows", "frost_ward": "%d%% off frost blows",
	"double": "takes a blow for you every %d s", "bleed": "cuts bleed for %d%% more", "burn": "burns %d%% harder",
	"chill": "chills %d s longer", "quake": "breaks guards %d%% faster",
	"snare": "a winded foe stays open %d%% longer", "shock": "its parry bolt strikes %d%% harder", "keen": "%d%% more to a broken guard",
	"thorns": "%d%% of a blow goes back", "steady": "blocking costs %d%% less guard", "mirror": "a perfect parry sends %d%% back"}


static func effect_text(id: String, rank: int) -> String:
	var what := str(info(id).get("effect", ""))
	if what == "":
		return ""
	rank += int(info(id).get("rank", 1)) - 1
	var v := float(preload("res://scripts/combat_rules.gd").effect(what, rank))
	var shown: float = {"mending": v * 6000.0, "double": 1.0 / v, "chill": v}.get(what, v * 100.0)
	return "%s %s: %s" % [EFFECT_NAMES[what], ["I", "II", "III"][clampi(rank, 1, 3) - 1], str(EFFECT_WORDS[what]) % (shown if what == "mending" else roundi(shown))]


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


## What the smith asks to hone a weapon's edge from `edge` to the next step.
static func hone_price(id: String, edge: int) -> int:
	return int(maxf(float(info(id).price), 250.0) * float(preload("res://scripts/combat_tune.gd").HONE.price) * (edge + 1))


static func upgrade_price(id: String, level: int) -> int:
	return int(maxf(float(info(id).price), 250.0) * 0.6 * (level + 1))


## What a whole set does in a fight of its own, or a ring (procs.gd WORN): "LONG WAIT. Unhurt for 5s..."; "" for the older ones.
static func worn_text(id: String) -> String:
	var procs: GDScript = load("res://scripts/procs.gd")
	var row: Dictionary = procs.get_script_constant_map().WORN.get(id, {})
	return "" if row.is_empty() else "%s. %s" % [str(row.name).to_upper(), row.slip]


## A named weapon's own procs, or what a piece's whole set does, on one line; "" for one with none, and for a generated
## weapon (its slip lists them).
static func procs_text(id: String) -> String:
	var parts: Array = []
	var of := str(info(id).get("set", ""))
	if of != "" and worn_text(of) != "":
		return "All three: " + worn_text(of)
	if info(id).has("procs") and not info(id).has("forged"):
		var procs: GDScript = load("res://scripts/procs.gd")
		for p: Dictionary in procs.call(&"clean", info(id).procs):
			parts.append("%s: %s" % [procs.get_script_constant_map().TABLE[p.id].name, procs.call(&"text", p.id, p.rank)])
	return ", ".join(parts)


## `level`: its upgrade level (0: as found), for what grows with it.
static func describe(id: String, level := 0) -> String:
	var d := info(id)
	var parts: Array = []
	if SPELLS.has(id):
		return d.desc
	if RANGED.has(id):
		if d.has("desc"):
			return "%s. %d shots a fight" % [d.desc, d.shots]
		return "%d shots a fight, breaks a windup. On the land: hold %s, let go" % [d.shots, "the seal" if (load("res://scripts/look.gd") as GDScript).call(&"touch") else "R"]
	if WEAPONS.has(id):
		parts.append(FAMILIES[d.family].word)
		parts.append("%d%% damage" % int(round(float(d.damage) * 100.0)))
		if d.element != "":
			parts.append(String(d.element).capitalize())
		if str(d.get("trait", "")) != "":
			parts.append(str(preload("res://scripts/combat_tune.gd").TRAIT_WORDS.get(d.trait, "")))
		if d.has("effect"):
			parts.append(effect_text(id, level + 1))
		return ", ".join(parts)
	if d.get("pve", false):
		return (load("res://scripts/procs.gd") as GDScript).call(&"text", id, 1)
	var k := 1.0 + fuse_gain(level)
	if d.has("effect") and not d.has("forged"): parts.append(effect_text(id, level + 1))
	if d.has("def"): parts.append("%d defence" % roundi(float(d.def) * k))
	if d.has("hp"): parts.append("+%d health" % roundi(float(d.hp) * k))
	if d.has("shield"): parts.append("%d shield" % roundi(float(d.shield) * k))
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
		var row: Dictionary = hl.items.get(stand_in(id), {})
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

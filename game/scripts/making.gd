extends RefCounted
## What the hero has eaten and what hangs on them, rules alone (docs/MAKING.md): a meal chosen in the bag works for a few
## fights, a paper charm for so many fights, a day, or until it has saved them; one of each at a time, never against another
## player. The numbers are the materials' own rows (crafting.json: `meal`, `charm`, `fights`, `day`, `once`, `does`, `boost`).
## Also the whetstone the smith sells each day.
## No class_name: loaded where it is asked (the bag, a duel, the crafting page). What is worn is in the save's `settings`
## (`meal`, `charm`: [material, fights left, the hour it comes off]), as the oil is: Run.meal(), Run.charm(), Run.charm_is().

const Rules := preload("res://scripts/combat_rules.gd")
## What the smith asks for his one whetstone a day (the recipe is Smithing 12).
const STONE := 150
## What a daruma leaves the hero with, of full health.
const DARUMA := 0.3


static func _row(id: String) -> Dictionary:
	return Craft.MATS.get(id, {})


static func kind(id: String) -> String:
	return "meal" if _row(id).has("meal") else "charm" if _row(id).has("charm") else ""


## Eaten by itself before a fight when nothing was chosen, as it always was (the MEALS button in the bag).
static func auto() -> bool:
	return bool(Run.data.settings.get("auto_meal", true))


## What it does and how long, in a line.
static func words(id: String) -> String:
	var r := _row(id)
	var out := ("+%d health, " % int(r.meal) if r.has("meal") else "") + str(r.get("does", ""))
	out = out.left(1).to_upper() + out.substr(1)
	return out + (": a whole day" if r.has("day") else ", once" if r.has("once") else ": %d fights" % int(r.get("fights", 1)))


## Eaten, or hung on: the one before it is gone. What the slip then says.
static func take(id: String) -> String:
	var k := kind(id)
	if k == "" or Run.mat(id) <= 0:
		return ""
	var r := _row(id)
	Run.add_mat(id, -1)
	Run.data.settings[k] = [id, 0 if r.has("day") else int(r.get("fights", 1)), int(Time.get_unix_time_from_system()) + 86400 if r.has("day") else 0]
	Run.save()
	return ("Eaten. " if k == "meal" else "It hangs on you now. ") + _left(Run.data.settings[k]).left(1).to_upper() + _left(Run.data.settings[k]).substr(1) + "."


static func _left(v: Array) -> String:
	if _row(v[0]).has("once"):
		return "until it is needed"
	if int(v[2]) > 0:
		return "%d hours left" % maxi(ceili((float(v[2]) - Time.get_unix_time_from_system()) / 3600.0), 1)
	return "%d fight%s left" % [int(v[1]), "" if int(v[1]) == 1 else "s"]


## The bag's line: what is in the hero and on them, "" for nothing.
static func status() -> String:
	var out: Array = []
	for v: Array in [Run.meal(), Run.charm()]:
		if not v.is_empty():
			out.append("%s, %s" % [_row(v[0]).name, _left(v)])
	return "   •   ".join(out)


## A fight with the game begins (duel.gd): what was eaten and what hangs go into its numbers. What to say of it.
static func begin(d: Node) -> String:
	var said: Array = []
	var meal := Run.meal()
	if not meal.is_empty():
		var hp := int(int(_row(meal[0]).meal) * (1.0 + Run.mark("vitality", "meal")))
		d.player_max_hp += hp
		_boost(d, _row(meal[0]))
		said.append("%s  +%d" % [str(_row(meal[0]).name).to_upper(), hp])
	elif auto():
		var fed := Run.eat_meal()
		if fed > 0:
			d.player_max_hp += fed
			said.append("WELL FED +%d" % fed)
	var charm := Run.charm()
	if not charm.is_empty():
		_boost(d, _row(charm[0]))
		said.append(str(_row(charm[0]).name).to_upper())
	return "  •  ".join(said)


static func _boost(d: Node, r: Dictionary) -> void:
	var b: Dictionary = r.get("boost", {})
	for k: String in b:
		var v := float(b[k])
		match k:
			"dodge": d.dodge_max += int(v)
			"shield": d.shield_max += v
			"cut": d.slash_damage *= 1.0 + v
			"break": d.break_mult *= 1.0 + v
			"window": d.parry_window += v
			"surge": d.super_meter = maxf(d.super_meter, v)
			"surge_rate": d.surge_rate *= 1.0 + v
			"mending", "steady": d.gear_fx[k] = Rules.effect_sum(k, float(d.gear_fx.get(k, 0.0)), v)


## A blow took the last of the hero's health and a daruma hangs on them (duel.gd `_hurt`): it goes, and they stay up.
static func saved(d: Node) -> void:
	Run.data.settings.erase("charm")
	Run.save()
	d.p_hp = d.player_max_hp * DARUMA
	d.hud.banner("DARUMA: UP AGAIN", Color("#D23A2A"), 1.4)
	if d._bot != "" or Run.args_ask(["--makers-bot="]):
		print("DARUMA hp=%.0f" % d.p_hp)


## A fight with the game is over, however it went.
static func fight_over() -> void:
	for k: String in ["meal", "charm"]:
		var v: Variant = Run.data.settings.get(k)
		if not v is Array:
			continue
		var here: Array = Run.meal() if k == "meal" else Run.charm()
		if not here.is_empty():
			if int(here[2]) > 0 or _row(here[0]).has("once"):
				continue
			here[1] = int(here[1]) - 1
			if int(here[1]) > 0:
				continue
		Run.data.settings.erase(k)
		if v.size() == 3 and _row(str(v[0])).has("name"):
			Run.captions.append("The %s has worn off." % str(_row(str(v[0])).name).to_lower() if k == "meal" else "Your %s has come apart." % str(_row(str(v[0])).name).to_lower())


# ---------------------------------------------------------------- the smith's whetstone of the day

static func _day() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)


static func stone_here() -> bool:
	return int(Run.data.settings.get("stone_day", -1)) != _day()


static func buy_stone() -> String:
	if not stone_here():
		return "He has sold today's. Another tomorrow, or make one at the anvil."
	if int(Run.data.gold) < STONE:
		return "Needs %d more garlic." % (STONE - int(Run.data.gold))
	Run.data.gold -= STONE
	Run.data.settings["stone_day"] = _day()
	Run.add_whetstones(1)
	Run.save()
	Sfx.ui("coin")
	return "One whetstone. You have %d." % Run.whetstones()

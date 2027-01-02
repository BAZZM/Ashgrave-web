extends Node
## Debug only (`--gear-test`, loaded by perf.gd; tools/check.js `gear`): the rules of the dungeon gear (docs/GEAR_EFFECTS.md)
## asked one by one: what each piece is worth at each rank, what fuses with what, spares and sales, the drops of a hall and
## the skills its door asks for. Prints `GEARTEST ok NAME`, `GEARTEST FAIL NAME ...`, then `GEARTEST DONE fails=N`.

const Tune := preload("res://scripts/combat_tune.gd")
const Loot := preload("res://scripts/loot.gd")
const Gate := preload("res://scripts/dungeon_gate.gd")

var _fails := 0


func _ready() -> void:
	get_tree().create_timer(6.0).timeout.connect(_run)


func _is(what: String, ok: bool, got: Variant = "") -> void:
	_fails += 0 if ok else 1
	print("GEARTEST %s %s%s" % ["ok" if ok else "FAIL", what, "" if ok else " got=%s" % str(got)])


func _run() -> void:
	if "--gear-show" in OS.get_cmdline_user_args():
		return _show()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gear-show="):
			return _show_rings(a.trim_prefix("--gear-show="))
	var was := Run.data.duplicate(true)
	_effects()
	_fusing()
	_buying_back()
	_making()
	_drops()
	_doors()
	await _sumi()
	_worn()
	Run.data = was
	print("GEARTEST DONE fails=%d" % _fails)


## `--gear-test --gear-show`: the bag full of Old Sumi's set, for a picture (`GEARSHOW ready`).
func _show() -> void:
	Run.data.skills = {"blade": Craft.xp_for(30), "guard": Craft.xp_for(30)}
	Run.data.inventory = Items.STARTING.values().filter(func(id: String) -> bool: return id != "") + Items.gear_of("sumi")
	_wear(["reet_big_brush", "tall_hat", "good_smock", "unfinished_scroll"])
	(get_tree().root.find_children("*", "Overworld", true, false)[0] as Node).call(&"refresh_hero")
	(get_tree().root.find_children("*", "WorldHud", true, false)[0] as WorldHud).open("bag")
	print("GEARSHOW ready")


## `--gear-show=eel_ring` (or any piece): the bag with the Fox set and every ring, that thing's slip open; `shop:ID` at the smith.
func _show_rings(what: String) -> void:
	Run.data.skills = {"blade": Craft.xp_for(30), "guard": Craft.xp_for(30)}
	Run.data.gold = 8500
	Run.data.inventory = Items.STARTING.values().filter(func(id: String) -> bool: return id != "") + (Items.for_slot("ring") if not what.begins_with("shop:") else []) + ["raven_mask"]
	_wear(["fox_mask", "fox_wraps", "fox_fan", "oath_ring"])
	var hud: WorldHud = get_tree().root.find_children("*", "WorldHud", true, false)[0]
	hud.open("shop" if what.begins_with("shop:") else "bag")
	if what.begins_with("shop:"):
		hud.tab = "ring"
	hud.pick = what.trim_prefix("shop:")
	print("GEARSHOW ready")


func _wear(ids: Array) -> void:
	for id: String in ids:
		if not Run.data.inventory.has(id):
			Run.data.inventory.append(id)
		Run.data.equipped[Items.slot_of(id)] = id


func _effects() -> void:
	Run.data.upgrades = {}
	Run.data.equipped = Items.STARTING.duplicate()
	_is("plain gear does nothing", (Run.stats().fx as Dictionary).is_empty(), Run.stats().fx)
	_wear(["heron_kasa", "heron_robe", "heron_lily", "heron_blade"])
	var st := Run.stats()
	_is("three pieces mend together", is_equal_approx(float(st.fx.get("mending", 0.0)), 3.0 * float(Tune.EFFECTS.mending[0])), st.fx)
	_is("the blade chills", is_equal_approx(float(st.fx.get("chill", 0.0)), float(Tune.EFFECTS.chill[0])), st.fx)
	var def := float(st.defence)
	Run.data.upgrades = {"heron_kasa": 2, "heron_robe": 2, "heron_lily": 2}
	st = Run.stats()
	_is("mending holds to its cap", float(st.fx.mending) <= float(Tune.EFFECT_MOST.mending) + 0.00001 and float(st.fx.mending) > 3.0 * float(Tune.EFFECTS.mending[1]), st.fx)
	_is("fused armour defends more", is_equal_approx(float(st.defence) - def, 0.2 * (6 + 9 + 7)), float(st.defence) - def)
	for table: Dictionary in [Items.WEAPONS, Items.ARMOUR]:
		for id: String in table:
			if table[id].has("effect"):
				for rank in 3:
					var words := Items.effect_text(id, rank + 1)
					_is("%s says %s" % [id, words], words.length() > 8 and not words.contains("%s") and not words.contains("%d"))


func _fusing() -> void:
	Run.data.upgrades = {}
	Run.data.spares = {}
	Run.data.inventory = ["iron_longsword", "heron_blade", "heron_robe", "wickkeepers_hood", "worn_plate"]
	_is("nothing to fuse yet", Run.fuse_with("heron_robe") == "", Run.fuse_with("heron_robe"))
	Run.add_spare("heron_blade")
	_is("a hall's piece takes a spare of the hall", Run.fuse_with("heron_robe") == "heron_blade" and Run.fuse_count("heron_robe") == 1, Run.fuse_with("heron_robe"))
	_is("but not of another hall", Run.fuse_with("wickkeepers_hood") == "", Run.fuse_with("wickkeepers_hood"))
	_is("nor plain armour", Run.fuse_with("worn_plate") == "", Run.fuse_with("worn_plate"))
	Run.add_spare("heron_robe")
	_is("its own spare goes first", Run.fuse_with("heron_robe") == "heron_robe", Run.fuse_with("heron_robe"))
	var hud: GDScript = load("res://scripts/world_hud_gear.gd")
	_is("the smith forges a copy of a plain blade only", not hud._smith_copy("heron_blade") and hud._smith_copy("iron_longsword"))
	_is("armour can grow", hud._can_grow("heron_robe") and hud._can_grow("worn_plate"))
	Run.data.upgrades = {"heron_robe": 2}
	_is("to its last rank only", not hud._can_grow("heron_robe"))
	# Rank and edge are two things (docs/GEAR_EFFECTS.md, "Rank and edge").
	Run.data.upgrades = {"iron_longsword": 1}
	Run.data.edge = {}
	Run.data.whetstones = 0
	Run.data.equipped.weapon = "iron_longsword"
	var cut := float(Run.stats().damage)
	_is("a blade starts with no edge and nothing to lose", Run.edge("iron_longsword") == 0 and not Run.blunt())
	_is("the first steps want garlic only", not hud._hone_stone("iron_longsword"))
	Run.set_edge("iron_longsword", 2)
	_is("each step of edge cuts deeper", is_equal_approx(float(Run.stats().damage) / cut, 1.0 + 2.0 * float(Tune.HONE.gain)), float(Run.stats().damage) / cut)
	_is("the next step wants a whetstone", hud._hone_stone("iron_longsword") and not hud._smith_says("iron_longsword", "")[0][1])
	_is("a player's kill takes one step of edge", Run.blunt() and Run.edge("iron_longsword") == 1, Run.edge("iron_longsword"))
	_is("and never the rank", Run.upgrade_level("iron_longsword") == 1)
	Run.set_edge("iron_longsword", 99)
	_is("an edge has a last step", Run.edge("iron_longsword") == int(Tune.HONE.most) and not hud._can_hone("iron_longsword") and hud._smith_works("iron_longsword"))
	Run.data.edge = {}
	Run.data.upgrades = {}


## The smith and the trader as the player presses them (world_hud_bag.gd): sold, bought back, never for more or less.
func _buying_back() -> void:
	var hud: WorldHud = get_tree().root.find_children("*", "WorldHud", true, false)[0]
	Run.data.merge({"sold": [], "spares": {}, "gold": 0, "mats": {"oak_log": 7}, "upgrades": {"heron_robe": 1},
		"inventory": ["iron_longsword", "heron_robe", "worn_plate"], "equipped": Items.STARTING.duplicate()}, true)
	var bag: Variant = hud.gear
	hud.open("shop")
	hud.sell_mode = true
	hud.tab = "sell"
	bag._act("heron_robe")
	var paid := int(Run.data.gold)
	_is("sold gear leaves the bag and is kept", paid > 0 and not Run.data.inventory.has("heron_robe") and Run.sold("heron_robe") == 1, Run.data.sold)
	hud.sell_mode = false
	hud.tab = "back"
	_is("the smith shows it", bag._things() == ["heron_robe"], bag._things())
	Run.data.gold = paid - 1
	bag._act("heron_robe")
	_is("a short purse buys nothing back", int(Run.data.gold) == paid - 1 and Run.sold("heron_robe") == 1, Run.data.gold)
	Run.data.gold = paid
	bag._act("heron_robe")
	_is("bought back for what was paid, at its rank", int(Run.data.gold) == 0 and Run.data.inventory.has("heron_robe") and Run.upgrade_level("heron_robe") == 1 and Run.data.sold.is_empty(), Run.data.sold)
	Run.sold_add("heron_robe", 1)
	Run.data.gold = paid
	bag._act("heron_robe")
	_is("a second one comes back as a spare", Run.spares("heron_robe") == 1 and Run.data.inventory.count("heron_robe") == 1, Run.data.spares)
	Run.data.gold = 0
	hud.open("store")
	bag._act("oak_log")
	bag._act("oak_log")
	var each := int(Craft.MATS.oak_log.price)
	_is("materials sold are counted together", Run.mat("oak_log") == 0 and Run.sold("oak_log") == 7 and int(Run.data.gold) == 7 * each, Run.data.sold)
	hud.tab = "back"
	_is("the trader shows materials only", bag._things() == ["oak_log"], bag._things())
	bag._act("oak_log")
	_is("five come back at a time", Run.mat("oak_log") == 5 and Run.sold("oak_log") == 2 and int(Run.data.gold) == 2 * each, Run.data.sold)
	Run.data.sold = JSON.parse_string(JSON.stringify(Run.data.sold)) + [["no such thing", 1], 4, ["oak_log", "x"]]
	Run._migrate()
	_is("a save keeps it and drops what is not known", Run.data.sold == [["oak_log", 2]], Run.data.sold)
	hud.open("")


## Every recipe there is, pressed at its station: the bag shows what was made, opens on it, and a save keeps it.
func _making() -> void:
	var hud: WorldHud = get_tree().root.find_children("*", "WorldHud", true, false)[0]
	var lost: Array = []
	for level: int in [99, 1]:  # used at once, and kept until its skill opens it
		Run.data.merge({"inventory": Items.STARTING.values().filter(func(id): return id != ""), "equipped": Items.STARTING.duplicate(), "tools": {"axe": 0, "pick": 0}}, true)
		for r: Dictionary in Craft.RECIPES:
			for sk in Craft.SKILLS:
				Run.data.skills[sk] = Craft.xp_for(99 if sk == r.skill else level)
			Run.data.potions = 0
			for m in Craft.MATS:
				Run.data.mats[m] = 50
			hud.open_craft(r.skill)
			var at: int = hud.lists._rows().find(r)
			hud.page = at / 15
			hud.lists.press(hud.lists._row_rect(at % 15).get_center())
			var id: String = hud.lists._made_by(r)
			hud.open("bag")
			var seen: bool = hud.pick == id and hud.gear._at(hud.gear._cell(hud.gear._things().find(id) - hud.page * hud.gear._across() * hud.gear._down()).get_center()) == id
			Run.data = JSON.parse_string(JSON.stringify(Run.data))
			Run._migrate()
			if not seen or not hud.gear._things().has(id) or hud.gear._name(id) == "" or hud.gear._about(id, Items.slot_of(id)) == "":
				lost.append("%s at %d" % [id, level])
	_is("everything made is in the bag, and still is after a save", lost.is_empty() and Craft.RECIPES.size() > 40, lost)
	hud.open("")


func _drops() -> void:
	Run.data.upgrades = {}
	Run.data.spares = {}
	Run.data.inventory = ["iron_longsword"]
	var seen := {}
	for i in 160:
		var d := Loot.roll_theme("still_water", 1.0)
		seen[d.id] = true
		Loot.grant(d)
	_is("all nine pieces drop", seen.size() == 9, seen.keys())
	for hall: String in ["still_water", "root_court", "lantern_vault", "hollow_drum", "paper_keep", "twelve", "glass_kiln"]:
		var slots := {}
		for table: Dictionary in [Items.WEAPONS, Items.ARMOUR]:
			for id: String in table:
				if table[id].get("theme", "") == hall:
					slots[table[id].get("family", table[id].get("slot", ""))] = id
		_is("%s has a full set" % hall, slots.size() == 9, slots)
	_is("spares stop when nothing is left to grow", Run.fuse_count("heron_robe") == 18, Run.data.spares)
	var gold := int(Run.data.gold)
	Loot.grant({"id": "heron_robe", "n": 1, "rarity": "rare"})
	_is("and one more is sold", int(Run.data.gold) > gold, int(Run.data.gold) - gold)
	_is("no chance, no drop", Loot.roll_theme("still_water", 0.0).is_empty())
	_is("a hall without gear drops none", Loot.roll_theme("nowhere", 1.0).is_empty())


## Old Sumi's set (theme `sumi`): no hall drops it, and every weapon family is in it. Each blade goes into the hero's hand
## in turn, so that its model is fetched and fitted (`MJ weapon sumi_...` in the log: tools/check.js counts them).
func _sumi() -> void:
	Run.data.upgrades = {}
	Run.data.spares = {}
	Run.data.edge = {}
	Run.data.inventory = Items.STARTING.values()
	Run.data.equipped = Items.STARTING.duplicate()
	var set_ := Items.gear_of("sumi")
	var fams := {}
	for id: String in set_:
		fams[Items.info(id).get("family", Items.info(id).get("slot", ""))] = true
	_is("sumi: eight weapons over all seven families, three pieces of armour", set_.size() == 11 and fams.size() == Items.FAMILIES.size() + 3, fams.keys())
	var seen := {}
	for i in 400:
		seen[Loot.roll_theme("sumi", 1.0).id] = true
	_is("sumi: every piece drops", seen.size() == set_.size(), seen.keys())
	var art: GDScript = load("res://scripts/art.gd")
	var top := {}
	for id: String in Items.WEAPONS:
		var w: Dictionary = Items.WEAPONS[id]
		if w.get("theme", "") != "sumi" and not w.has("forged"):
			top[w.family] = maxf(float(top.get(w.family, 0.0)), float(w.damage) / float(w.lock))
	for id: String in set_:
		var info := Items.info(id)
		_is("sumi: %s has a picture of its own" % id, art.call(&"icon", id) != null and str(Content.dict("art", "icons")[id].icon) == "icon_" + id)
		_is("sumi: %s opens at tier V" % id, Items.tier(id) == 5 and Items.gate_skill(id) != "" and str(info.drops).begins_with("Old Sumi"))
		if Items.WEAPONS.has(id):
			var pace := float(info.damage) / float(info.lock) / float(top[info.family])
			_is("sumi: %s is no faster a killer than its family's best, by a twentieth" % id, pace <= 1.05 or info.family == "scythe" and pace <= 1.1, pace)
			Run.data.equipped.weapon = id
			_is("sumi: %s works its proc" % id, (Run.stats().procs as Array).size() == 1 and Items.procs_text(id).length() > 12, Items.procs_text(id))
			Run.data.equipped.weapon = "iron_longsword"
	for i in 11:  # each takes its sibling's spare
		var id: String = set_[i]
		Run.data.inventory = [id]
		Run.data.spares = {set_[(i + 1) % 11]: 1}
		_is("sumi: %s fuses with its neighbour" % id, Run.fuse_with(id) == set_[(i + 1) % 11] and Run.fuse_count(id) == 1, Run.fuse_with(id))
	Run.data.spares = {"heron_blade": 1}
	_is("sumi: but not with a hall's", Run.fuse_with("wet_paint") == "" and Run.fuse_with("heron_robe") == "heron_blade")
	_wear(["tall_hat", "good_smock", "unfinished_scroll", "dot_and_cross"])
	var st := Run.stats()
	_is("sumi: the doubles add up, to their cap", is_equal_approx(float(st.fx.get("double", 0.0)), 3.0 * float(Tune.EFFECTS.double[0])) and is_equal_approx(float(st.fx.get("mirror", 0.0)), float(Tune.EFFECTS.mirror[0])), st.fx)
	_is("sumi: three pieces are a set", Run.set_bonus("duelist"))
	var ow: Node = get_tree().root.find_children("*", "Overworld", true, false)[0]
	for id: String in set_:
		if Items.WEAPONS.has(id):
			_wear([id])
			var was: Array = (ow.get(&"hero") as Node).find_children("MJWeapon*", "", true, false).map(func(n: Node) -> int: return n.get_instance_id())
			ow.call(&"refresh_hero")
			for i in 60:  # dressing takes seconds on a slow machine
				await get_tree().create_timer(0.25).timeout
				if (ow.get(&"hero") as Node).find_children("MJWeapon*", "", true, false).any(func(n: Node) -> bool: return not n.get_instance_id() in was):
					break


## What the whole sets and the rings do in a fight (procs.gd WORN): each goes off from its own event, says so in a line, and
## is at work only when worn whole; none of a `pve` ring counts against another player.
func _worn() -> void:
	var procs: GDScript = load("res://scripts/procs.gd")
	var table: Dictionary = procs.get_script_constant_map().WORN
	var sets := Items.SETS.keys().filter(func(id: String) -> bool: return Items.SETS[id].has("like"))
	var rings := Items.for_slot("ring").filter(func(id: String) -> bool: return Items.info(id).get("pve", false))
	_is("worn: every later set and every new ring has its own, and nothing else", table.keys().all(func(id: String) -> bool: return id in sets or id in rings) and table.size() == sets.size() + rings.size(), table.keys())
	var odd := []
	for id: String in table:
		var row: Dictionary = table[id]
		var line: String = procs.call(&"text", id, 1)
		if line != row.slip or line.length() > 59 or procs.get_script_constant_map().TABLE.has(id):
			odd.append(line)
		var st: Dictionary = procs.call(&"begin", [{"id": "third_bell"}, {"id": "snow_load"}, {"id": "red_ledger"}, {"id": "thin_ice"}, {"id": id}])
		if st.list.size() != 4 or st.list[3].id != id:
			odd.append("%s does not stand beside three procs" % id)
		for event: String in ["start", "parry", "perfect", "block", "dodge", "open", "cut", "break", "exec", "surge", "flask", "hurt", "hurt", "low", "cut"]:
			procs.call(&"fire", st, event, {"hp": 0.2 if event == "cut" else 1.0, "n": 1, "tags": ["combo", "ender", "perfect"], "dice": func() -> float: return 0.5})
			procs.call(&"tick", st, 0.1)
		if not (row.rules as Array).is_empty() and st.list[3].fires < 1:
			odd.append("%s never goes off" % id)
	_is("worn: each reads, and goes off", odd.is_empty(), odd)
	var purse: Dictionary = procs.call(&"begin", [{"id": "tight_ring"}])
	_is("worn: the tightwad pays 3 garlic a point, as far as the purse goes", procs.call(&"toll", purse, 50.0, 500) == [40.0, 30] and procs.call(&"toll", purse, 50.0, 15) == [45.0, 15] and procs.call(&"toll", purse, 50.0, 0) == [50.0, 0])
	_is("worn: no weapon rolls one", not Items.FAMILIES.keys().any(func(f: String) -> bool: return (procs.call(&"ids_for", f) as Array).any(func(i: String) -> bool: return table.has(i))))
	Run.data.upgrades = {}
	for id: String in sets:
		var pieces := Items.ARMOUR.keys().filter(func(k: String) -> bool: return Items.ARMOUR[k].set == id)
		Run.data.equipped = Items.STARTING.duplicate()
		_wear(pieces.slice(0, 2))
		var two: Array = Run.stats().worn
		_wear(pieces)
		_is("worn: %s works whole, not by two, and keeps the old bonus" % id, pieces.size() == 3 and two.is_empty() and Run.stats().worn == [id] and Run.set_bonus(str(Items.SETS[id].like))
			and Items.procs_text(pieces[0]).contains(str(table[id].name).to_upper()), Run.stats().worn)
	Run.data.equipped = Items.STARTING.duplicate()
	var bare := Run.stats()
	for id: String in rings:
		_wear([id])
		var st := Run.stats(true)
		_is("worn: %s is nothing against a player, and its line is its slip" % id, st.worn.is_empty() and not st.has("dry") and is_equal_approx(st.damage, bare.damage) and is_equal_approx(st.parry_window, bare.parry_window)
			and st.dodge_max == bare.dodge_max and Items.describe(id) == str(table[id].slip), st)
		_is("worn: %s can be had" % id, not Items.info(id).get("loot", false) and int(Items.info(id).price) > 2000 or Content.dict("loot", "tables").values().any(func(t: Dictionary) -> bool: return t.get("entries", []).any(func(e: Dictionary) -> bool: return e.get("id", "") == id)))
	_wear(["teetotal_ring"])
	_is("worn: teetotal cuts harder, dry", is_equal_approx(float(Run.stats().damage), float(bare.damage) * 1.12) and Run.stats().get("dry", false))
	_wear(["fox_mask", "fox_wraps", "fox_fan", "clog_ring"])
	_is("worn: clogs leave one dodge, whatever else gives some", int(Run.stats().dodge_max) == 1, Run.stats().dodge_max)
	_wear(["oath_ring"])
	_is("worn: the old rings as they were", is_equal_approx(float(Run.stats().leech), float(bare.leech) + 4.0) and is_equal_approx(float(Run.stats(true).leech), float(bare.leech) + 4.0))
	var said: Array = (get_tree().root.find_children("*", "WorldHud", true, false)[0] as WorldHud).gear._compare("raven_mask")
	_is("worn: the smith says a whole set would break", said[0] == ["-FOX SET", false], said)
	# An old save knows none of it, and a save with a ring comes back with it.
	Run.data = JSON.parse_string(JSON.stringify(Run.data))
	Run._migrate()
	_is("worn: a save keeps the ring", Run.data.equipped.ring == "oath_ring" and Run.data.inventory.has("clog_ring"))


func _doors() -> void:
	Run.data.erase("halls")
	Run.data.skills = {}
	_is("a new hero is turned away", Gate.missing("still_water").size() == 2, Gate.missing("still_water"))
	_is("and the door says what it needs", Gate.prompt("still_water") == "NEEDS BLADE 4, AGILITY 3", Gate.prompt("still_water"))
	for row: Array in [["still_water", {"blade": 4, "agility": 3}], ["lantern_vault", {"blade": 10, "guard": 10}],
			["paper_keep", {"blade": 16, "guard": 14}], ["twelve", {"blade": 20, "guard": 18, "agility": 10}]]:
		Run.data.skills = {}
		for sk: String in row[1]:
			Run.data.skills[sk] = Craft.xp_for(int(row[1][sk]))
		_is("%s opens at its levels" % row[0], Gate.missing(row[0]).is_empty(), Gate.missing(row[0]))
	Run.data.skills = {}
	Run.data["halls"] = {"done": {"twelve": {}}, "runs": {"lantern_vault": {}}}
	_is("a hall once cleared stays open", Gate.missing("twelve").is_empty())
	_is("and one under way", Gate.missing("lantern_vault").is_empty())

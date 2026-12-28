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
	var was := Run.data.duplicate(true)
	_effects()
	_fusing()
	_drops()
	_doors()
	Run.data = was
	print("GEARTEST DONE fails=%d" % _fails)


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

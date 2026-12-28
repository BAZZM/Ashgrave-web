extends Node
## Debug only (`--arms-test`, loaded by perf.gd; tools/check.js `arms`): the rules of the generated weapons (docs/ARMS.md) asked
## one by one. Prints `ARMSTEST ok NAME`, `ARMSTEST FAIL NAME ...`, the size of the space, twelve weapons in full, then
## `ARMSTEST DONE fails=N`.

const Arms := preload("res://scripts/arms.gd")
const Loot := preload("res://scripts/loot.gd")
const Tune := preload("res://scripts/combat_tune.gd")

var _fails := 0


func _ready() -> void:
	get_tree().create_timer(6.0).timeout.connect(_run)


func _is(what: String, ok: bool, got: Variant = "") -> void:
	_fails += 0 if ok else 1
	print("ARMSTEST %s %s%s" % ["ok" if ok else "FAIL", what, "" if ok else " got=%s" % str(got)])


func _run() -> void:
	var was := Run.data.duplicate(true)
	# Before procs.gd is there the rules run on a table of the same shape.
	if not ResourceLoader.exists(Arms.PROCS):
		for i in 12:
			Arms.test_procs["test_%d" % i] = {"name": "Test %s" % char(65 + i), "prefix": ["Bold", "Sly", "Wry", "Keen", "Grim", "Odd", "Loud", "Soft", "Tart", "Rude", "Calm", "Vain"][i], "families": ["staff"] if i == 0 else [], "weight": 1.0}
	print("ARMSTEST procs=%s n=%d" % ["the game's" if Arms.test_procs.is_empty() else "a stand-in table", Arms.proc_table().size()])
	_space()
	_forging()
	_ladder()
	_names()
	_bag()
	_saves()
	_fusing()
	_others()
	_drops()
	for i in 12:
		var row := Arms.forge(9000 + i * 7, [1, 5, 9, 13, 17, 24][i % 6], {"rarity": Arms.GRADES[i % 5]})
		print("ARMSTEST sample %s | %s | %s" % [row.name, JSON.stringify(row), " / ".join(PackedStringArray(Arms.lines(row)))])
	Arms.test_procs = {}
	Run.data = was
	print("ARMSTEST DONE fails=%d" % _fails)


func _choose(n: int, k: int) -> int:
	var out := 1
	for i in k:
		out = out * (n - i) / (i + 1)
	return out


## What can differ before a number is rolled: family, school, quirk, element, rarity and which procs.
func _space() -> void:
	var shells := 0
	var all := 0
	var fams: Array = Items.FAMILIES.keys().filter(func(f): return Arms.SCHOOLS.still_water[4].has(f))
	for fam: String in fams:
		var n := Arms.procs_for(fam).size()
		var bodies := Arms.SCHOOLS.size() * Arms.quirks_of(fam).size() * (Items.ELEMENT_COLORS.size() + 1)
		for g: String in Arms.GRADES:
			shells += bodies
			for k in range(Arms.RARITY[g].procs[0], int(Arms.RARITY[g].procs[1]) + 1):
				all += bodies * _choose(n, k)
	print("ARMSTEST SPACE families=%d schools=%d quirks=%d elements=%d rarities=%d without_procs=%d with_proc_sets=%d" % [fams.size(), Arms.SCHOOLS.size(), Arms.QUIRKS.size(), Items.ELEMENT_COLORS.size() + 1, Arms.GRADES.size(), shells, all])
	_is("tens of thousands before a number is rolled", all > 50000, all)


func _forging() -> void:
	var same := true
	for i in 200:
		same = same and str(Arms.forge(i * 7919, i % 30 + 1)) == str(Arms.forge(i * 7919, i % 30 + 1))
	_is("the same seed is the same weapon", same)
	_is("another seed is another", str(Arms.forge(1, 9)) != str(Arms.forge(2, 9)))
	var fam := {}
	var who := {}
	var quirk := {}
	var rar := {}
	for i in 3000:
		var row := Arms.forge(i, 20)
		fam[row.family] = true
		who[row.school] = true
		quirk[row.quirk] = true
		rar[row.rarity] = int(rar.get(row.rarity, 0)) + 1
	_is("every family, school, quirk and rarity turns up", fam.size() == Items.FAMILIES.size() and who.size() == Arms.SCHOOLS.size() and quirk.size() == Arms.QUIRKS.size() and rar.size() == 5, [fam.keys(), who.size(), quirk.size(), rar])
	print("ARMSTEST rarities of 3000 from foes: %s" % str(rar))
	var row := Arms.forge(5, 17, {"family": "greatsword", "quirk": "oversized", "rarity": "legend", "school": "big_lads", "element": "storm"})
	_is("a part can be named", [row.family, row.quirk, row.rarity, row.school, row.element] == ["greatsword", "oversized", "legend", "big_lads", "storm"], row)
	_is("oversized is drawn huge", float(row.size) >= 1.3, row.size)
	_is("a legend has three procs", (row.procs as Array).size() == 3, row.procs)


## A weapon of a level is near the plain ones of its tier; no quirk or school breaks the ladder.
func _ladder() -> void:
	for level: int in [1, 4, 8, 12, 16, 30]:
		var tier := 1
		for i in 5:
			tier = i + 1 if level >= int(Items.LADDER.levels[i]) else tier
		var bad: Array = []
		var sum := {"common": [0.0, 0], "uncommon": [0.0, 0], "rare": [0.0, 0], "epic": [0.0, 0], "legend": [0.0, 0]}
		for i in 1500:
			var w := Arms.forge(i * 31 + level, level, {"rarity": Arms.GRADES[i % 5]})
			var k := float(w.damage) / float(w.lock) / Arms.pace(w.family, tier)
			sum[w.rarity][0] += k
			sum[w.rarity][1] += 1
			var over := Arms.pace(w.family, tier + 1) / Arms.pace(w.family, tier)
			var ok: bool = w.tier == tier and k > 0.75 and k < over * (1.14 if w.rarity == "legend" else 1.04) and w.lock >= 0.115 and w.lock <= 0.5 and absf(w.window) <= 0.09 and w.break_mult >= 0.6 and w.break_mult < 2.7
			if not ok:
				bad.append([w.name, k, over, w.lock, w.window, w.break_mult])
		var mean := func(g: String) -> float: return float(sum[g][0]) / float(sum[g][1])
		_is("level %d: tier %d and its bounds" % [level, tier], bad.is_empty(), bad.slice(0, 3))
		_is("level %d: common %.2f, uncommon %.2f, rare %.2f, epic %.2f, legend %.2f of its tier's pace" % [level, mean.call("common"), mean.call("uncommon"), mean.call("rare"), mean.call("epic"), mean.call("legend")],
			mean.call("common") > 0.85 and mean.call("common") < mean.call("rare") and mean.call("epic") < mean.call("legend") and mean.call("epic") < 1.15)
	for fam: String in Items.FAMILIES:
		print("ARMSTEST ladder %s: %s" % [fam, " ".join(PackedStringArray(range(1, 6).map(func(t): return "%.2f/%.3f" % [Arms.norm(fam, "damage", t), Arms.norm(fam, "lock", t)])))])


func _names() -> void:
	var names := {}
	var known: Array = Content.dict("items", "weapons").values().map(func(w): return w.name)
	var bad: Array = []
	var longest := ""
	var titles := 0
	for i in 2000:
		var row := Arms.forge(i * 104729, i % 25 + 1)
		var n: String = row.name
		names[n] = true
		longest = n if n.length() > longest.length() else longest
		var words: Array = Array(n.to_lower().replace("-", " ").split(" "))
		var twice := words.any(func(w): return w == "" or w not in ["of", "the", "and", "a"] and words.count(w) > 1)
		if twice or n.length() < 5 or n.length() > 40 or n in known or n.contains("=") or n.contains("/"):
			bad.append(n)
	for i in 300:
		var n: String = Arms.forge(i, 20, {"rarity": "legend"}).name
		titles += int(Arms.TITLES.any(func(t): return n.ends_with(t)))
		longest = n if n.length() > longest.length() else longest
	_is("2,000 names, none empty, doubled or taken", bad.is_empty(), bad.slice(0, 5))
	_is("every legend has a title", titles == 300, titles)
	_is("names fit the slip (longest: %s)" % longest, longest.length() <= 40, longest.length())
	print("ARMSTEST names: %d different of 2000" % names.size())
	for k: String in Arms.SCHOOLS:
		for fam: String in Arms.SCHOOLS[k][4]:
			if (Arms.SCHOOLS[k][4][fam] as String).count("/") != 1:
				_is("%s %s has two names" % [k, fam], false)
		if str(Arms.SCHOOLS[k][2]).split(" ").size() != Arms.DYED.size() or (Arms.SCHOOLS[k][4] as Dictionary).size() != 7:
			_is("%s has all its colours and families" % k, false)


func _own(seed_: int, level: int, opts := {}) -> String:
	var id := Arms.id_of(seed_)
	Arms.register(id, Arms.forge(seed_, level, opts))
	Loot.grant({"id": id, "n": 1, "rarity": "rare"})
	return id


func _clean() -> void:
	for id: String in Arms.kept():
		Run.drop_item(id)
	Run.data.upgrades = {}
	Run.data.edge = {}
	Run.data.equipped = Items.STARTING.duplicate()


func _bag() -> void:
	_clean()
	var id := _own(100, 9, {"rarity": "rare"})
	_is("a found one is in the bag and is a weapon", Run.data.inventory.has(id) and Items.slot_of(id) == "weapon" and Items.gate_label(id) == "Blade 8" and Run.data.forged.has(id), Items.info(id))
	Run.equip(id)
	Run.data.skills.blade = Craft.xp_for(1)
	var st := Run.stats()
	_is("its numbers are the hero's", is_equal_approx(float(st.slash_lock), float(Items.info(id).lock)) and is_equal_approx(float(st.damage), 7.0 * float(Items.info(id).damage)) or Run.boon("edge") > 0 or Run.perk("b1") or Run.mastery_level(id) > 0, st.damage)
	_is("its slip has words for all it does", Arms.lines(Items.info(id)).size() == 1 + (Items.info(id).procs as Array).size() and Items.describe(id).length() > 8, Arms.lines(Items.info(id)))
	var gold := int(Run.data.gold)
	var worth := Items.worth(id)
	Run.data.equipped.weapon = "iron_longsword"
	_is("sold, it is gone everywhere", Run.sell(id) == worth and int(Run.data.gold) == gold + worth and not Items.exists(id) and not Run.data.forged.has(id) and not Run.data.inventory.has(id))
	# The cap: the cheapest idle one makes room for a better, a worse one is sold on the spot.
	_clean()
	for i in Arms.CAP:
		_own(200 + i, 9, {"rarity": "uncommon"})
	_is("%d can be kept" % Arms.CAP, Arms.kept().size() == Arms.CAP, Arms.kept().size())
	var best := _own(300, 17, {"rarity": "legend"})
	_is("a better one takes the cheapest one's place", Arms.kept().size() == Arms.CAP and Run.data.inventory.has(best), Arms.kept().size())
	gold = int(Run.data.gold)
	var poor := _own(301, 1, {"rarity": "common"})
	_is("a worse one is sold on the spot", not Run.data.inventory.has(poor) and int(Run.data.gold) > gold)
	_is("the smith has three of the day", Arms.today().size() == 3 and Arms.today() == Arms.today() and Arms.today().all(func(i): return Items.exists(i)), Arms.today())


func _saves() -> void:
	_clean()
	var a := _own(400, 13, {"rarity": "epic", "element": "frost"})
	var b := _own(401, 17, {"rarity": "legend"})
	Run.data.upgrades[a] = 3
	Run.data.equipped.weapon = b
	Run.data.inventory.append("rook_talons")
	var before := JSON.stringify([Items.info(a), Items.info(b)])
	var kept := Run.no_save
	Run.no_save = false
	Run.save()
	print("ARMSTEST save: %d letters a weapon" % (JSON.stringify(Run.data.forged).length() / 2))
	Items.WEAPONS.erase(a)
	Items.WEAPONS.erase(b)
	Run.loaded = false
	Run.ensure_loaded()
	_is("a save brings them back whole", JSON.stringify([Items.info(a), Items.info(b)]) == before and Items.info(a).tier is int, before)
	_is("still in hand, still fused", Run.data.equipped.weapon == b and Run.upgrade_level(a) == 3 and Run.data.inventory.has(a))
	Run.data.forged[a].family = "umbrella"
	Run.save()
	Items.WEAPONS.erase(a)
	Run.loaded = false
	Run.ensure_loaded()
	_is("one this build cannot make is dropped, the rest stays", not Run.data.inventory.has(a) and Run.data.inventory.has(b) and Run.data.inventory.has("rook_talons"), Run.data.inventory)
	Run.data.erase("forged")
	Run.data.inventory.erase(b)
	Run.data.equipped.weapon = "rook_talons"
	Run.save()
	Run.loaded = false
	Run.ensure_loaded()
	_is("an old save has none and loads", Run.data.forged == {} and Run.data.equipped.weapon == "rook_talons", Run.data.forged)
	Run.no_save = kept


func _fusing() -> void:
	_clean()
	var hud: GDScript = load("res://scripts/world_hud_gear.gd")
	var ids := Arms.procs_for("twin")
	var id := _own(500, 9, {"family": "twin", "rarity": "rare"})
	var feed := _own(501, 9, {"family": "twin", "rarity": "uncommon"})
	var other := _own(502, 9, {"family": "staff", "rarity": "uncommon"})
	Run.equip(id)
	Items.WEAPONS[id].procs = [{"id": ids[0], "rank": 1}, {"id": ids[1], "rank": 1}]
	Items.WEAPONS[feed].procs = [{"id": ids[0], "rank": 1}]
	_is("only its own family feeds it", Arms.feeds(id) == [feed] and Arms.feeds(other).is_empty(), Arms.feeds(id))
	_is("the smith forges no copy of it", not hud._smith_copy(id) and hud._can_grow(id))
	Run.data.skills.smithing = 0
	_is("fusing asks for Smithing", hud._smith_says(id, "")[1] == ["FUSE  SMITHING 3", false], hud._smith_says(id, ""))
	Run.data.skills.smithing = Craft.xp_for(25)
	_is("and then can be pressed", hud._smith_says(id, "")[1] == ["FUSE  1 TO FEED IT", true], hud._smith_says(id, ""))
	var ways := Arms.choices(id, feed)
	_is("a proc both have grows", ways.size() == 2 and ways[0][1][0] == {"id": ids[0], "rank": 2} and ways[1][1] == Items.info(id).procs, ways)
	var cut := float(Run.stats().damage)
	Arms.fuse(id, feed, 0)
	_is("a fuse is a rank: +15%, and the fed one is gone", Run.upgrade_level(id) == 1 and is_equal_approx(float(Run.stats().damage) / cut, 1.15) and not Items.exists(feed), float(Run.stats().damage) / cut)
	_is("the grown proc stays, in the save too", int(Items.info(id).procs[0].rank) == 2 and int(Run.data.forged[id].procs[0].rank) == 2)
	feed = _own(503, 9, {"family": "twin", "rarity": "uncommon"})
	Items.WEAPONS[feed].procs = [{"id": ids[2], "rank": 3}]
	ways = Arms.choices(id, feed)
	_is("a new one takes the place of either, or neither", ways.size() == 3 and ways[1][1][0] == {"id": ids[2], "rank": 3} and ways[2][1][1].id == ids[2] and ways[2][1][0].id == ids[0], ways)
	var price := int(Items.info(id).price)
	Arms.fuse(id, feed, 2)
	_is("at rank 2 a rare one is epic, worth more, with room to grow", Items.info(id).rarity == "epic" and Items.rank_max(id) == 5 and int(Items.info(id).price) > price and Items.info(id).procs[1].id == ids[2], Items.info(id))
	_is("only one was carried over", (Items.info(id).procs as Array).size() == 2)
	feed = _own(504, 9, {"family": "twin", "rarity": "uncommon"})
	Items.WEAPONS[feed].procs = [{"id": ids[3], "rank": 1}]
	_is("an epic one has room for a third", Arms.choices(id, feed)[0][1].size() == 3, Arms.choices(id, feed))
	Arms.fuse(id, feed, 0)
	for i in 2:
		Arms.fuse(id, _own(505 + i, 9, {"family": "twin", "rarity": "common"}), 0)
	_is("at rank 4 it is a legend, with a title", Items.info(id).rarity == "legend" and Arms.TITLES.any(func(t): return str(Items.info(id).name).ends_with(t)), Items.info(id).name)
	_is("five ranks and no more", Run.upgrade_level(id) == 5 and not hud._can_grow(id) and is_equal_approx(float(Run.stats().damage) / cut, 1.0 + 0.3 + 0.24), float(Run.stats().damage) / cut)
	var plain := _own(510, 5, {"rarity": "common", "family": "chain"})
	_is("a common one stops at 2 until it is better", Items.rank_max(plain) == 2 and Items.rank_max("iron_longsword") == Items.UPGRADE_MAX)
	Run.set_edge(plain, 2)
	Run.drop_item(plain)
	_is("its edge goes with it", not (Run.data.edge as Dictionary).has(plain))


## Nobody else's game ever sees an id of ours.
func _others() -> void:
	_clean()
	var bad: Array = []
	for i in 600:
		var row := Arms.forge(i * 17, i % 30 + 1)
		var w: Dictionary = Content.dict("items", "weapons").get(row.like, {})
		if w.is_empty() or (w.family != row.family and row.family != "scythe") or not Content.dict("art", "icons").has(row.like):
			bad.append([row.name, row.like])
	_is("each has a stand-in of its family with a picture", bad.is_empty(), bad.slice(0, 4))
	var id := _own(600, 17, {"rarity": "legend"})
	Run.equip(id)
	var eq: Dictionary = load("res://scripts/overworld_remote.gd").worn()
	_is("the land is told of the stand-in", eq.weapon == Items.info(id).like and Run.data.equipped.weapon == id and not JSON.stringify(eq).contains(id), eq)
	var art: GDScript = load("res://scripts/art.gd")
	_is("it has the stand-in's picture", art.icon(id) != null and art.icon(id) == art.icon(Items.info(id).like))
	Run.data.mastery = {}
	Run.gain_mastery(1600)
	_is("mastery is the stand-in's, so it is not lost with a sale", Run.mastery_level(id) == 1 and Run.data.mastery.keys() == [Items.info(id).like], Run.data.mastery)


func _drops() -> void:
	_clean()
	_is("levels of the tables", [Loot.level_of("thrall"), Loot.level_of("elite3"), Loot.level_of("king"), Loot.level_of("jamsheed"), Loot.level_of("usurper")] == [2, 8, 22, 14, 16], [Loot.level_of("thrall"), Loot.level_of("elite3"), Loot.level_of("king"), Loot.level_of("jamsheed"), Loot.level_of("usurper")])
	for from: String in Loot.ARMS:
		var n := 0
		for i in 600:
			var d := Loot.roll_arms(from, 12)
			if not d.is_empty():
				n += 1
				Items.WEAPONS.erase(d[0].id)
		_is("%s leaves one %.1f%% of the time" % [from, n / 6.0], absf(n / 600.0 - float(Loot.ARMS[from])) < 0.06, n)
	Loot.reseed(5)
	var a := str(range(40).map(func(_i): return Loot.roll("lesser1")))
	Loot.reseed(5)
	var b := str(range(40).map(func(_i): Loot.roll_arms("boss", 9); return Loot.roll("lesser1")))
	_is("the named drops roll as they did", a == b)
	_clean()

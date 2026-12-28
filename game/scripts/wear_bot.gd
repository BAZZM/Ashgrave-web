extends Node
## Debug only (`--wear-test`, loaded by perf.gd; tools/check.js `wear`): the rules of the generated armour (docs/ARMS.md, "Armour")
## asked one by one, before and after its pack is here. Prints `WEARTEST ok NAME`, `WEARTEST FAIL NAME ...`, twelve pieces in full,
## then `WEARTEST DONE fails=N`.

const Arms := preload("res://scripts/arms.gd")
const Loot := preload("res://scripts/loot.gd")
const Tune := preload("res://scripts/combat_tune.gd")
const PIECE := {"slot": "helm", "name": "Snowproof Bell Helm", "tier": 4, "def": 13.5, "hp": 14.0, "price": 2240, "rarity": "rare", "like": "ronin_kabuto", "noun": "Bell Helm",
	"ranks": 4, "rank": 1, "school": "bell_sisters", "quirk": "", "element": "", "effect": "frost_ward", "set": "", "forged": true}

var Wear: GDScript
var _fails := 0


func _ready() -> void:
	get_tree().create_timer(6.0).timeout.connect(_run)


func _is(what: String, ok: bool, got: Variant = "") -> void:
	_fails += 0 if ok else 1
	print("WEARTEST %s %s%s" % ["ok" if ok else "FAIL", what, "" if ok else " got=%s" % str(got)])


func _run() -> void:
	var was := Run.data.duplicate(true)
	_without()
	while Run.wear() == null:
		await get_tree().process_frame
	Wear = Run.wear()
	_forging()
	_bounds()
	_names()
	_sets()
	_bag()
	_saves()
	_fusing()
	_others()
	_drops()
	for i in 12:
		var row: Dictionary = Wear.forge(9000 + i * 7, [1, 5, 9, 13, 17, 24][i % 6], {"rarity": Arms.GRADES[i % 5]})
		print("WEARTEST sample %s | %s | %s" % [row.name, JSON.stringify(row), " / ".join(PackedStringArray(Wear.lines(row)))])
	_clean()
	Run.data = was
	print("WEARTEST DONE fails=%d" % _fails)


## The pack not here yet (its script is held back by hand): nothing drops, nothing is for sale, a saved piece still works.
func _without() -> void:
	var land: GDScript = load("res://scripts/overworld_terrain.gd")
	var had: int = land.get(&"_east")
	land.set(&"_east", -1)
	land.set(&"_east_ask", Time.get_ticks_msec() + 60000)
	if ResourceLoader.exists("res://scripts/overworld_brim.gd"):
		print("WEARTEST note: the pack was here first; the quiet rules are asked of a save alone")
	else:
		_is("without the pack there are no rules for armour", Run.wear() == null)
		_is("and none drops", range(200).all(func(_i): return Loot.roll_wear("boss", 16).is_empty()))
	Run.data.wrought = {"f_w000000aa": PIECE.duplicate()}
	Run.data.inventory.append("f_w000000aa")
	Arms.load_worn()
	Run.equip("f_w000000aa")
	_is("a saved piece is worn without the pack", Items.exists("f_w000000aa") and Run.data.equipped.helm == "f_w000000aa" and Items.stand_in("f_w000000aa") == "ronin_kabuto" and Run.stats().fx.has("frost_ward"), Run.stats().fx)
	var hud: GDScript = load("res://scripts/world_hud_gear.gd")
	if Run.wear() == null:
		_is("but not fused", not hud._can_grow("f_w000000aa"))
	land.set(&"_east", had)
	land.set(&"_east_ask", 0)
	Run.data.equipped.helm = "plain_sallet"
	Run.drop_item("f_w000000aa")
	_is("and can be sold", not Items.exists("f_w000000aa") and Run.data.wrought.is_empty())


func _forging() -> void:
	var same := true
	for i in 200:
		same = same and str(Wear.forge(i * 7919, i % 30 + 1)) == str(Wear.forge(i * 7919, i % 30 + 1))
	_is("the same seed is the same piece", same)
	_is("another seed is another", str(Wear.forge(1, 9)) != str(Wear.forge(2, 9)))
	var seen := {"slot": {}, "school": {}, "quirk": {}, "rarity": {}, "effect": {}}
	for i in 3000:
		var row: Dictionary = Wear.forge(i, 20)
		for k: String in seen:
			seen[k][row.get(k, "-")] = int(seen[k].get(row.get(k, "-"), 0)) + 1
	_is("every slot, school, quirk, rarity and effect turns up", seen.slot.size() == 3 and seen.school.size() == Arms.SCHOOLS.size() and seen.quirk.size() == Wear.QUIRKS.size() and seen.rarity.size() == 5 and seen.effect.size() == 8, seen)
	print("WEARTEST rarities of 3000 from foes: %s" % str(seen.rarity))
	_is("its schools are the weapons'", Wear.SETS.keys().all(func(k): return Arms.SCHOOLS.has(k)) and Wear.SETS.size() == Arms.SCHOOLS.size())
	var row: Dictionary = Wear.forge(5, 17, {"slot": "shield", "quirk": "overbuilt", "rarity": "legend", "school": "big_lads", "effect": "mirror"})
	_is("a part can be named", [row.slot, row.quirk, row.rarity, row.school, row.effect] == ["shield", "overbuilt", "legend", "big_lads", "mirror"], row)
	for q: String in Wear.QUIRKS:
		_is("quirk %s: %s" % [q if q != "" else "none", Items.describe(_own(7000 + Wear.QUIRKS.keys().find(q), 16, {"slot": "armour", "quirk": q, "school": "twelve", "rarity": "rare"}))], q == "" or Wear.QUIRKS[q][3].size() > 0)
	_clean()


## Never past the tier's best fixed piece, but a legend by a little; with all its ranks by 15% at most.
func _bounds() -> void:
	for level: int in [1, 4, 8, 12, 16, 30]:
		var tier: int = maxi((Items.LADDER.levels as Array).rfind_custom(func(l): return int(l) <= level), 0) + 1
		var bad: Array = []
		var sum := {}
		var top := 0.0
		for i in 1500:
			var row: Dictionary = Wear.forge(i * 31 + level, level, {"rarity": Arms.GRADES[i % 5]})
			var k: float = float(row.def) / Wear.best(row.slot, tier, "def")
			sum[row.rarity] = float(sum.get(row.rarity, 0.0)) + k / 300.0
			for stat: String in ["def", "hp", "shield"]:
				var most: float = Wear.best(row.slot, tier, stat)
				if most > 0.0 and row.has(stat):
					var full: float = float(row[stat]) * (1.0 + Items.fuse_gain(row.ranks)) / (most * (1.0 + Items.fuse_gain(2)))
					top = maxf(top, full)
					if full > 1.151 + 0.06 / most:
						bad.append([row.name, stat, row[stat], full])
			if row.tier != tier or Items.ARMOUR[row.like].slot != row.slot or int(Items.ARMOUR[row.like].tier) != tier or float(row.get("window", 0.0)) > 0.061 or float(row.get("dodge_regen", 1.0)) > 1.69:
				bad.append(row)
		_is("level %d: tier %d and its bounds; the best at its last rank is %.2f of the best fixed piece at its own" % [level, tier, top], bad.is_empty() and top < 1.17, bad.slice(0, 3))
		_is("level %d: defence common %.2f, uncommon %.2f, rare %.2f, epic %.2f, legend %.2f of the tier's best" % [level, sum.common, sum.uncommon, sum.rare, sum.epic, sum.legend], sum.common < sum.rare and sum.rare < sum.legend and sum.legend < 1.0)


func _names() -> void:
	var names := {}
	var known: Array = Content.dict("items", "armour").values().map(func(w): return w.name)
	var bad: Array = []
	var longest := ""
	for i in 2000:
		var n: String = Wear.forge(i * 104729, i % 25 + 1).name
		names[n] = true
		longest = n if n.length() > longest.length() else longest
		var words: Array = Array(n.to_lower().replace("-", " ").split(" "))
		if words.any(func(w): return w == "" or w not in ["of", "the", "and"] and words.count(w) > 1) or n.length() < 5 or n.length() > 40 or n in known or n.contains("/"):
			bad.append(n)
	_is("2,000 names, none empty, doubled or taken (longest: %s)" % longest, bad.is_empty(), bad.slice(0, 5))
	print("WEARTEST names: %d different of 2000, such as %s" % [names.size(), ", ".join(PackedStringArray(names.keys().slice(0, 24)))])


func _own(seed_: int, level: int, opts := {}) -> String:
	var id: String = Wear.id_of(seed_)
	Wear.register(id, Wear.forge(seed_, level, opts))
	Loot.grant({"id": id, "n": 1, "rarity": "rare"})
	return id


func _clean() -> void:
	for id: String in Wear.kept() + Arms.kept():
		Run.drop_item(id)
	Run.data.upgrades = {}
	Run.data.equipped = Items.STARTING.duplicate()


## Three pieces of every school, one by one: the bonus comes with the second, grows with the third and again with the school's blade.
func _sets() -> void:
	for who: String in Wear.SETS:
		_clean()
		var b: Array = Wear.SETS[who][5]
		var ids: Array = Wear.SLOTS.map(func(s): return _own(hash(s + who), 16, {"slot": s, "school": who, "quirk": "", "rarity": "common"}))
		var blade := Arms.id_of(77)
		Arms.register(blade, Arms.forge(77, 1, {"school": who, "family": "longsword", "rarity": "common"}))
		Arms.take(blade)
		# What the numbers would be with the bonus off (`versus`), against what they are.
		var gain := func(k: String) -> float:
			var on := Run.stats()
			var off := Run.stats(true)
			return absf(float(on[k]) / float(off[k]) - 1.0) * 100.0 if off.has(k) else (float(on.fx.get(k, 0.0)) - float(off.fx.get(k, 0.0))) * float({"mending": 6000.0, "chill": 20.0}.get(k, 100.0))
		var got: Array = []
		for id: String in ids:
			Run.equip(id)
			got.append(gain.call(b[0]))
		got.append(gain.call(b[3]))
		Run.equip(blade)
		got.append(gain.call(b[3]))
		var want: Array = [0.0, b[1], b[2], 0.0, b[4]]
		_is("%s: %s" % [who, " ".join(PackedStringArray(Wear.lines(Items.info(ids[0])).slice(-2)))], range(5).all(func(i): return absf(got[i] - float(want[i])) < 0.01), got)
		_is("%s: nothing past 8%%, nothing against a player" % who, maxf(b[2], b[4]) <= 8.0 and Run.stats(true).fx.is_empty())
		Run.data.equipped.helm = "plain_sallet"
		Run.data.equipped.shield = "heater"
		_is("%s: one piece gives nothing" % who, gain.call(b[0]) < 0.001)
	_clean()
	for s: String in Wear.SLOTS:
		Run.equip(_own(hash(s), 16, {"slot": s, "school": "bell_sisters", "quirk": "", "rarity": "legend", "effect": "mending"}))
		Run.data.upgrades[Run.data.equipped[s]] = 5
	_is("mending holds to its cap with the bonus on", is_equal_approx(float(Run.stats().fx.mending), float(Tune.EFFECT_MOST.mending)), Run.stats().fx)
	_clean()
	Run.equip(_own(31, 16, {"slot": "helm", "quirk": "quilted", "rarity": "common"}))
	_is("a quilted piece wards fire", is_equal_approx(float(Run.stats().fx.get("fire_ward", 0.0)), 0.05), Run.stats().fx)


func _bag() -> void:
	_clean()
	var id := _own(100, 9, {"rarity": "rare", "slot": "helm"})
	_is("a found one is in the bag and is a helm", Run.data.inventory.has(id) and Items.slot_of(id) == "helm" and Items.gate_label(id) == "Guard 8" and Run.data.wrought.has(id) and not Run.data.forged.has(id), Items.info(id))
	var bare := float(Run.stats().defence)
	Run.equip(id)
	_is("its numbers are the hero's", is_equal_approx(float(Run.stats().defence), bare - 3.0 + float(Items.info(id).def)), Run.stats().defence)
	Run.data.equipped.helm = "plain_sallet"
	var gold := int(Run.data.gold)
	var worth := Items.worth(id)
	_is("sold, it is gone everywhere", Run.sell(id) == worth and int(Run.data.gold) == gold + worth and not Items.exists(id) and not Run.data.wrought.has(id) and not Run.data.inventory.has(id))
	for i in Wear.CAP:
		_own(200 + i, 9, {"rarity": "uncommon"})
	_is("%d can be kept, apart from the weapons" % Wear.CAP, Wear.kept().size() == Wear.CAP and Arms.kept().is_empty(), Wear.kept().size())
	var best := _own(300, 17, {"rarity": "legend"})
	_is("a better one takes the cheapest one's place", Wear.kept().size() == Wear.CAP and Run.data.inventory.has(best), Wear.kept().size())
	gold = int(Run.data.gold)
	var poor := _own(301, 1, {"rarity": "common"})
	_is("a worse one is sold on the spot", not Run.data.inventory.has(poor) and int(Run.data.gold) > gold)
	_is("the smith has two of the day", Wear.today().size() == 2 and Wear.today() == Wear.today() and Wear.today().all(func(i): return Items.exists(i)), Wear.today())


func _reload() -> void:
	Run.save()
	for id: String in Wear.kept():
		Items.ARMOUR.erase(id)
	Run.loaded = false
	Run.ensure_loaded()


func _saves() -> void:
	_clean()
	var a := _own(400, 13, {"rarity": "epic", "slot": "armour"})
	var b := _own(401, 17, {"rarity": "legend", "slot": "shield"})
	Run.data.upgrades[a] = 3
	Run.data.equipped.shield = b
	Run.data.inventory.append("fox_mask")
	var before := [Items.info(a).duplicate(true), Items.info(b).duplicate(true), Run.stats()]
	var kept := Run.no_save
	Run.no_save = false
	_reload()
	print("WEARTEST save: %d letters a piece" % (JSON.stringify(Run.data.wrought).length() / 2))
	var same := func(x: Dictionary, y: Dictionary) -> bool: return x.size() == y.size() and x.keys().all(func(k): return x[k] == y.get(k) or str(x[k]) == str(y.get(k)))
	_is("a save brings them back whole", same.call(Items.info(a), before[0]) and same.call(Items.info(b), before[1]) and str(Run.stats()) == str(before[2]), Items.info(a))
	_is("still worn, still fused", Run.data.equipped.shield == b and Run.upgrade_level(a) == 3 and Run.data.inventory.has(a))
	Run.data.wrought[a].school = "umbrella"
	_reload()
	_is("one this build cannot make is dropped, the rest stays", not Run.data.inventory.has(a) and Run.data.inventory.has(b) and Run.data.inventory.has("fox_mask"), Run.data.inventory)
	Run.data.erase("wrought")
	Run.save()
	Items.ARMOUR.erase(b)
	Run.loaded = false
	Run.ensure_loaded()
	_is("a save without any loads, in plain gear", Run.data.wrought == {} and Run.data.equipped.shield == "heater" and Run.data.inventory.has("fox_mask"), Run.data.equipped)
	Run.no_save = kept


func _fusing() -> void:
	_clean()
	var hud: GDScript = load("res://scripts/world_hud_gear.gd")
	var id := _own(500, 9, {"slot": "helm", "rarity": "uncommon", "quirk": "", "effect": "thorns"})
	var feed := _own(501, 9, {"slot": "helm", "rarity": "uncommon", "quirk": "", "effect": "thorns"})
	_own(502, 9, {"slot": "shield", "rarity": "uncommon"})
	Run.equip(id)
	Run.data.skills.smithing = 0
	_is("only its own slot feeds it", Wear.feeds(id) == [feed], Wear.feeds(id))
	_is("fusing asks for Smithing", hud._smith_says(id, "")[1] == ["FUSE  SMITHING 3", false], hud._smith_says(id, ""))
	Run.data.skills.smithing = Craft.xp_for(25)
	_is("and then can be pressed; it has no edge", hud._smith_says(id, "") == [["", false], ["FUSE  1 TO FEED IT", true]], hud._smith_says(id, ""))
	var def := float(Items.info(id).def)
	var bare := float(Run.stats().defence) - def
	var ways: Array = Wear.choices(id, feed)
	_is("an effect both have grows by two, or by one", ways.size() == 2 and ways[0].slice(1) == ["thorns", 2] and ways[1].slice(1) == ["thorns", 1], ways)
	Wear.fuse(id, feed, 0)
	_is("a fuse is a rank: +10%, and the fed one is gone", Run.upgrade_level(id) == 1 and is_equal_approx(float(Run.stats().defence), bare + def * 1.1) and not Items.exists(feed), Run.stats().defence)
	_is("its effect is at rank III", is_equal_approx(float(Run.stats().fx.thorns), float(Tune.EFFECTS.thorns[2])) and Wear.lines(Items.info(id))[1].begins_with("Thorns III"), Wear.lines(Items.info(id)))
	feed = _own(503, 9, {"slot": "helm", "rarity": "rare", "quirk": "", "effect": "mirror"})
	ways = Wear.choices(id, feed)
	_is("else it keeps its own or takes the other", ways.size() == 2 and ways[0][1] == "thorns" and ways[1][1] == "mirror", ways)
	Wear.fuse(id, feed, 1)
	_is("at rank 2 it is a rarity better, with the effect it took, in the save too", Items.info(id).rarity == "rare" and Items.rank_max(id) == 4 and Run.data.wrought[id].effect == "mirror" and Run.stats().fx.has("mirror") and not Run.stats().fx.has("thorns"), Items.info(id))
	for i in 2:
		Wear.fuse(id, _own(505 + i, 9, {"slot": "helm", "rarity": "common"}), 0)
	_is("at rank 4 better again, and later ranks give 3%", Items.info(id).rarity == "epic" and Items.rank_max(id) == 5 and is_equal_approx(float(Run.stats().defence), bare + def * 1.26), [Items.info(id).rarity, Run.stats().defence, bare + def * 1.26])
	Wear.fuse(id, _own(507, 9, {"slot": "helm", "rarity": "common"}), 0)
	_is("five ranks and no more", Run.upgrade_level(id) == 5 and not hud._can_grow(id))
	var plain := _own(510, 5, {"rarity": "common", "slot": "armour"})
	ways = Wear.choices(plain, _own(511, 5, {"rarity": "rare", "slot": "armour", "effect": "steady"}))
	_is("a common one has no effect, and takes the fed one's", not Items.info(plain).has("effect") and ways[0][1] == "steady" and ways[1][1] == "", ways)
	_is("fixed armour fuses as it did", Items.rank_max("ronin_plate") == Items.UPGRADE_MAX and is_equal_approx(Items.fuse_gain(2), 0.2))


## Nobody else's game ever sees an id of ours.
func _others() -> void:
	_clean()
	var bad: Array = []
	for i in 600:
		var row: Dictionary = Wear.forge(i * 17, i % 30 + 1)
		if not Content.dict("items", "armour").has(row.like) or not Content.dict("art", "icons").has(row.like):
			bad.append([row.name, row.like])
	_is("each has a stand-in with a picture", bad.is_empty(), bad.slice(0, 4))
	var likes: Array = []
	for s: String in Wear.SLOTS:
		var id := _own(600 + Wear.SLOTS.find(s), 17, {"slot": s})
		Run.equip(id)
		likes.append(Items.info(id).like)
	var eq: Dictionary = load("res://scripts/overworld_remote.gd").worn()
	_is("the land is told of the stand-ins", [eq.helm, eq.armour, eq.shield] == likes and not JSON.stringify(eq).contains("f_w"), eq)


func _drops() -> void:
	_clean()
	for from: String in Wear.ODDS:
		var n := 0
		for i in 1000:
			var d := Loot.roll_wear(from, 12)
			if not d.is_empty():
				n += 1
				Items.ARMOUR.erase(d[0].id)
		_is("%s leaves one %.1f%% of the time" % [from, n / 10.0], absf(n / 1000.0 - float(Wear.ODDS[from])) < 0.05, n)
	Loot.reseed(5)
	var a := str(range(40).map(func(_i): return Loot.roll("lesser1")))
	Loot.reseed(5)
	var b := str(range(40).map(func(_i): Loot.roll_wear("boss", 9); return Loot.roll("lesser1")))
	_is("the named drops roll as they did", a == b)
	_clean()

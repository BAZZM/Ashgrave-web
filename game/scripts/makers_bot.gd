extends Node
## Test (tools/check.js `makers`; docs/MAKING.md): `--autoplay=gather --makers-bot=ways|show`, loaded by perf.gd. Cooks, eats, makes a
## charm and hangs it on, buys and makes a whetstone, has a weapon and a helm forged again, fights with a meal and a charm on, is saved by a
## daruma, and is given a reward it has: "MAKERS <name> ok=... <what was read>", last "MAKERS end". `show` holds for a picture
## ("MAKERS view <name>").

var ow: Overworld
var show := false


func _ready() -> void:
	show = OS.get_cmdline_user_args().has("--makers-bot=show")
	_run()


func _say(what: String, ok: bool, kv: Variant = "") -> void:
	print("MAKERS %s ok=%s %s" % [what, ok, kv])


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _view(what: String, hold := 2.5) -> void:
	if show:
		await _wait(0.6)
		print("MAKERS view " + what)
		await _wait(hold)


## A press on the open page as a pointer makes it: point at a thing, then its button.
func _point(id: String) -> void:
	var g: Variant = ow.hud.gear
	var at: int = g._things().find(id)
	var sheet: int = g._across() * g._down()
	ow.hud.page = at / sheet
	g.hover(g._cell(at % sheet).get_center())
	await _wait(0.1)


func _button(i := 0) -> void:
	var g: Variant = ow.hud.gear
	g.press(g.buttons(g._shown())[i].get_center())
	await _wait(0.1)


func _bag(id: String, i := 0) -> void:
	ow.hud.open("bag")
	ow.hud.tab = "goods"
	await _point(id)
	await _button(i)


func _made(called: String) -> bool:
	for r: Dictionary in Craft.RECIPES:
		if r.name == called:
			return Craft.make(r)
	return false


func _run() -> void:
	while not (get_tree().current_scene is Overworld) or not (get_tree().current_scene as Overworld).started:
		await _wait(0.3)
	ow = get_tree().current_scene
	for i in 60:
		if Run.wear() == null:
			await _wait(0.5)
	await _wait(3.0)
	for a in Craft.SKILLS:
		Run.data.skills[a] = Craft.xp_for(62)
	Run.data.mats = {"trout": 3, "raw_meat": 8, "bogroot": 5, "marigold": 9, "ashbloom": 4, "bone": 4, "gritstone": 4, "iron_ore": 5, "tally_page": 9, "red_thread": 12,
		"broken_blade": 2, "wolf_fang": 2, "hide": 3, "drowned_rosary": 1, "choir_fork": 1, "grave_dust": 3, "lung_pipe": 1, "cinder_vial": 2, "ember_glass_blade": 1, "herring": 2}
	for k in ["meal", "charm", "stone_day", "recast", "auto_meal"]:
		Run.data.settings.erase(k)
	Run.data.whetstones = 0
	Run.data.edge = {}
	Run.data.gold = 50000
	await _meals()
	await _charms()
	await _stones()
	await _forging()
	_rewards()
	await _fight()
	print("MAKERS end")
	if not show:
		get_tree().quit()


func _meals() -> void:
	ow.hud.open_craft("cooking")
	await _view("cooking")
	var all := ["Grilled trout", "Grilled trout", "Kipper", "Bone broth", "Meat and tatie pie", "Parkin (2)", "Sunday dinner"].all(_made)
	_say("cooked", all and Run.mat("meal_trout") >= 2 and Run.mat("meal_parkin") >= 2 and Run.mat("meal_sunday") >= 1, Run.data.mats)
	Run.data.mats["meal_trout"] = 2  # Cooking's marks may have made one more (skill_marks.gd)
	Run.data.mats["meal_sunday"] = 1
	await _bag("meal_trout")
	_say("eaten", Run.meal().size() == 3 and Run.meal()[0] == "meal_trout" and int(Run.meal()[1]) == 3 and Run.mat("meal_trout") == 1, Run.meal())
	await _point("meal_sunday")
	await _view("bag")
	await _button()
	_say("asks_first", Run.meal()[0] == "meal_trout" and Run.mat("meal_sunday") == 1, ow.hud._note)
	await _button()
	_say("in_its_place", Run.meal()[0] == "meal_sunday" and int(Run.meal()[1]) == 5, Run.meal())
	await _bag("meal_trout", 1)
	_say("auto_off", not Run.making().auto() and Run.mat("meal_trout") == 1, ow.hud._note)
	await _button(1)
	_say("auto_on", Run.making().auto(), ow.hud._note)


func _charms() -> void:
	ow.hud.open_craft("alchemy")
	await _view("alchemy")
	var all := ["Rosary charm", "Tuning-fork charm", "Daruma charm", "Bellows charm", "Lucky cat charms (2)", "Kiln-spirit charms (3)", "Magpie charm", "Fat purse charm", "Wolf's-tooth charm"].all(_made)
	_say("charms_made", all, Run.data.mats)
	await _bag("charm_magpie")
	_say("magpie", Run.charm_is("magpie") and not Run.charm_is("lucky_cat"), Run.making().status())
	await _view("charm")
	# What each is for, asked where it counts.
	var L: GDScript = Run.Loot
	var rares := {}
	for on: bool in [false, true]:
		Run.data.settings["charm"] = ["charm_cat", 10, 0] if on else ["charm_fork", 8, 0]
		L.reseed(5)
		rares[on] = 0
		for i in 6000:
			for d: Dictionary in L.roll("keeper").drops:
				rares[on] += int(L.rank(d.rarity) >= 2)
	_say("lucky_cat", rares[true] > rares[false] * 1.3 and rares[true] < rares[false] * 1.7, "rare in 6000 kills: %d without, %d with" % [rares[false], rares[true]])
	var out := {"gold": 100, "drops": [], "ground": []}
	Run.data.settings["charm"] = ["charm_purse", 10, 0]
	Run._loot("", out, true)
	_say("fat_purse", int(out.gold) == 125, "100 garlic is %d" % out.gold)
	Run.data.settings["charm"] = ["charm_magpie", 0, Time.get_unix_time_from_system() - 5]
	_say("a_day", Run.charm().is_empty() and not Run.charm_is("magpie"), "yesterday's is gone")
	Run.data.settings.erase("charm")


func _stones() -> void:
	_say("stone_made", _made("Whetstone") and Run.whetstones() == 1 and Run.mat("gritstone") == 2, "stones=%d" % Run.whetstones())
	ow.hud.open("shop")
	ow.hud.tab = "supplies"
	await _point("whetstone")
	await _view("whetstone")
	var gold := int(Run.data.gold)
	await _button()
	_say("stone_bought", Run.whetstones() == 2 and gold - int(Run.data.gold) == 150, ow.hud._note)
	_say("one_a_day", ow.hud.gear.buttons("whetstone").is_empty() and Run.making().buy_stone() != "" and Run.whetstones() == 2, "stones=%d" % Run.whetstones())


func _forging() -> void:
	var A := Run.arms()
	var id: String = A.id_of(77)
	A.register(id, A.forge(77, 16, {"rarity": "legend", "family": "longsword", "quirk": "whittled"}))
	A.take(id)
	Run.equip(id)
	Run.data.upgrades[id] = 1
	var was: Dictionary = A.row_of(id).duplicate(true)
	ow.hud.open("shop")
	ow.hud.tab = "weapon"
	await _point(id)
	await _view("smith")
	await _button(2)
	_say("anvil", ow.hud.tab == "recast" and ow.hud.gear._things() == [id], ow.hud.tab)
	var gold := int(Run.data.gold)
	var cost: int = A.recast_price(id)
	await _button(0)
	_say("asked", int(Run.data.gold) == gold, ow.hud._note)
	await _button(0)
	var now: Dictionary = A.row_of(id)
	var got: Dictionary = A.row_of(id + "~")
	_say("offered", gold - int(Run.data.gold) == cost and ow.hud.gear._things() == [id, id + "~"] and now.quirk == "whittled" and got.quirk != "whittled" and got.quirk != "" and got.procs == was.procs and got.model == was.model,
		"%d garlic: %s for %s" % [cost, got.name, was.name])
	_say("dearer", A.recast_price(id) == cost * 2, "%d then %d" % [cost, A.recast_price(id)])
	ow.hud._note_age = 9.0
	await _view("offer")
	# The save holds the offer, as text and back.
	Items.WEAPONS.erase(id + "~")
	Run.data.settings = Run.whole(JSON.parse_string(JSON.stringify(Run.data.settings)))
	_say("kept_in_the_save", A.offered(id) and A.row_of(id + "~").quirk == got.quirk and A.row_of(id + "~").name == got.name, A.row_of(id + "~").get("name", ""))
	await _point(id)
	await _button()
	_say("old_kept", A.row_of(id).quirk == "whittled" and A.row_of(id).name == was.name and not Items.exists(id + "~") and not Run.data.settings.has("recast"), A.row_of(id).name)
	await _button(1)
	await _button(1)
	got = A.row_of(id + "~").duplicate(true)
	var ranks := func(r: Dictionary) -> Array: return r.procs.map(func(p: Dictionary) -> int: return p.rank)
	await _button()
	now = A.row_of(id)
	_say("tricks", now.procs == got.procs and ranks.call(now) == ranks.call(was) and now.procs != was.procs and now.quirk == "whittled" and Run.data.forged[id].name == now.name and Run.upgrade_level(id) == 1, "%s: %s" % [now.name, now.procs])
	# No ladder to climb: a hundred quirks on, the numbers are where the quirk alone puts them.
	var worst := 0.0
	for i in 100:
		var r: Dictionary = A.recast(id, "quirk")
		A.register(id, r)
		worst = maxf(worst, float(r.damage) / float(r.lock) / A.pace("longsword", int(r.tier) + 1))
	_say("bounded", worst <= 1.13, "best pace against the tier above's: %.2f" % worst)
	A.register(id, was)
	# Armour the same way.
	var W := Run.wear()
	var hat: String = W.id_of(5)
	W.register(hat, W.forge(5, 16, {"slot": "helm", "rarity": "epic", "effect": "thorns", "quirk": "roomy"}))
	W.take(hat)
	Run.equip(hat)
	was = W.row_of(hat).duplicate(true)
	ow.hud.open("shop")
	ow.hud.tab = "helm"
	await _point(hat)
	await _button(2)
	await _button(1)
	await _button(1)
	got = W.row_of(hat + "~").duplicate(true)
	await _view("helm")
	await _button()
	_say("helm", got.effect != "thorns" and int(got.rank) == int(was.rank) and W.row_of(hat).effect == got.effect and got.quirk == "roomy" and is_equal_approx(got.def, was.def), "%s for %s" % [got.name, was.name])
	var q: Dictionary = W.recast(hat, "quirk")
	_say("helm_quirk", q.quirk != "roomy" and int(q.rank) >= 1 and float(q.def) > 0.0, "%s def %.1f, was %.1f" % [q.name, q.def, was.def])
	Run.equip("plain_sallet")
	ow.hud._close()


func _rewards() -> void:
	Run.data.inventory.erase("watchers_helm")
	Run.data.spares = {}
	var first := Quests.give("watchers_helm")
	var second := Quests.give("watchers_helm")
	var gold := int(Run.data.gold)
	var ring := Quests.give("oath_ring") if Run.data.inventory.has("oath_ring") else ""
	if ring == "":
		Quests.give("oath_ring")
		gold = int(Run.data.gold)
		ring = Quests.give("oath_ring")
	_say("rewards", first == "Watcher's Helm" and Run.spares("watchers_helm") == 1 and second.begins_with("a spare") and int(Run.data.gold) - gold == 200, "%s / %s / %s" % [first, second, ring])
	var sure: Array = []
	for t in range(1, 6):
		sure.append(str(Run.Loot.data().tables["guardian%d" % t].signature[0][0]))
	var doubled: Array = []
	for f: String in ["a1_stair", "a2_mark"]:
		if Quests.QUESTS[f].reward.item in sure:
			doubled.append(f)
	_say("no_doubles", doubled.is_empty(), "%s; the guardians' own: %s" % [doubled, sure])


## A real fight with a wild foe: the meal and the charm are in its numbers, a daruma stands the hero up, and both are a fight older after it.
func _fight() -> void:
	var foe := {}
	for i in 40:
		for e: Dictionary in ow.ents:
			if e.type == "foe" and not e.has("band") and (foe.is_empty() or (e.pos as Vector3).distance_to(ow.hero_pos) < (foe.pos as Vector3).distance_to(ow.hero_pos)):
				foe = e
		if not foe.is_empty():
			break
		await _wait(0.5)
	Run.data.settings["meal"] = ["meal_sunday", 1, 0]
	Run.data.settings["charm"] = ["charm_daruma", 1, 0]
	var st := Run.stats()
	ow._bot = ""
	var p := Vector3(foe.pos.x, 0, foe.pos.z + 4.0)
	p.y = Land.walk_height(p.x, p.z)
	ow.hero_pos = p
	ow.hero.position = p
	ow.terrain._update_chunks(true)
	for i in 60:
		if foe.node != null:
			break
		await _wait(0.2)
	if ow.duel == null:
		ow.duels._start_duel(foe)
	for i in 60:
		if ow.duel != null and ow.duel.started:
			break
		await _wait(0.2)
	var d: Variant = ow.duel
	if d == null:
		_say("fight", false, "no fight")
		return
	_say("fight", is_equal_approx(d.player_max_hp, float(st.max_hp) + int(110 * (1.0 + Run.mark("vitality", "meal")))) and is_equal_approx(d.slash_damage, float(st.damage) * 1.1) and is_equal_approx(d.shield_max, float(st.shield_max) + 40.0) and d.p_hp == d.player_max_hp,
		"health %.0f of %.0f, cut %.1f of %.1f, says %s" % [d.player_max_hp, st.max_hp, d.slash_damage, st.damage, d._start_note])
	Engine.time_scale = 0.02 if show else 1.0
	await _view("fight", 3.0)
	Engine.time_scale = 1.0
	d.warded = false
	d._double = 0.0
	d._hurt(99999.0, 0)
	_say("daruma", d.p_hp > d.player_max_hp * 0.25 and d.p_state != d.PState.DEAD and Run.charm().is_empty(), "health %.0f" % d.p_hp)
	await _view("daruma", 1.0)
	d.warded = false
	d._double = 0.0
	d._hurt(99999.0, 0)
	_say("once", d.p_hp <= 0.0, "health %.0f" % d.p_hp)
	for i in 60:
		if not Run.data.settings.has("meal"):
			break
		await _wait(0.2)
	_say("worn_off", Run.meal().is_empty() and not Run.data.settings.has("meal"), Run.data.settings.get("meal"))

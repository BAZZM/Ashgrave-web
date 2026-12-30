extends RefCounted
## The Tally Post's test (tools/check.js `hunts`): `--autoplay=gather --hunts-bot[=show]`. Loaded by hunts.gd only with the argument.
## Reads a stretch of days, presses the page as a pointer does, hunts, signs, fights a marked foe, gathers, and reads the skills' marks.
## Prints "HUNTSBOT <name> ok=... <what was read>" and, last, "HUNTSBOT end". `show` holds at each thing worth a picture ("HUNTSBOT view <name>").

var hn: RefCounted
var ow: Overworld
var show := false
var _on := false
var _duel: Duel


func _init(owner_hunts: RefCounted) -> void:
	hn = owner_hunts
	ow = hn.ow
	show = OS.get_cmdline_user_args().has("--hunts-bot=show")
	if ow.bots != null:
		ow.bots.jambot = self
	Engine.time_scale = 1.0


func dir(_delta: float) -> Vector3:
	return Vector3.ZERO


func duel_done(_won: bool, _d: Variant) -> void:
	pass


func tick() -> void:
	if not _on:
		_on = true
		_run()


func _say(what: String, ok: bool, kv := "") -> void:
	print("HUNTSBOT %s ok=%s %s" % [what, ok, kv])


func _wait(s: float) -> void:
	await ow.get_tree().create_timer(s, true, false, true).timeout


func _view(what: String, hold := 2.5) -> void:
	if show:
		await _wait(1.2)
		print("HUNTSBOT view " + what)
		await _wait(hold)


func _put(p: Vector2, yaw := 0.0) -> void:
	var q := Vector3(p.x, Land.walk_height(p.x, p.y), p.y)
	ow.hero_pos = q
	ow.hero.position = q
	ow._last_safe = q
	ow.hero_yaw = yaw
	ow.cam_yaw = yaw
	ow.mover.reset_motion()
	ow.terrain._update_chunks(true)


## A press on a button of the page, by what it does.
func _press(what: String, nth := 0) -> bool:
	var got: Array = ow.hud._part("board")._acts().filter(func(a: Array) -> bool: return a[1] == what)
	if nth >= got.size():
		return false
	ow.hud._press(0, got[nth][0].get_center())
	return true


func _post() -> void:
	for i in 60:
		if ow.near.get("id", "") == "task":
			break
		await _wait(0.1)
	ow.interact()


func _kill(foe: String, n: int) -> void:
	for i in n:
		Run.encounter = {"id": "hb%d" % i, "wild": foe, "biome": ""}
		Run.on_win(0)


func _level(id: String, lvl: int) -> void:
	Run.data.skills[id] = Craft.xp_for(lvl)


func _run() -> void:
	await _wait(8.0 if show else 2.0)
	await _days()
	await _hunt()
	await _mark()
	_finds()
	await _skills()
	print("HUNTSBOT end")
	ow.get_tree().quit()


func _days() -> void:
	var H: GDScript = hn.get_script()
	var bad := 0
	var wrong: Array = []
	var seen := {}
	var ms := Time.get_ticks_msec()
	for d in range(20000, 20020):
		var out: Array = H.out_on(d)
		if out != H.out_on(d) or out.size() != 3:
			bad += 1
		if d % 5 == 0:
			seen = {}
		for k: String in out:
			seen[k] = 1
			var p: Vector2 = H.spot(k, d)
			if p == H.ow_anchor(H.land_of(k)):
				wrong.append(k)
			if p != H.spot(k, d) or Land.biome(p.x, p.y) != H.land_of(k):
				bad += 1
		if d % 5 == 4 and seen.size() != 15:
			bad += 1
	_say("days", bad == 0 and wrong.is_empty(), "20 days, bad=%d no_spot=%s ms_a_spot=%.1f" % [bad, wrong, (Time.get_ticks_msec() - ms) / 120.0])


func _hunt() -> void:
	Run.data.erase("hunts")
	Run.data.task = {}
	Run.data.gold = 0
	_put(Vector2(-8, 42.5))
	await _wait(1.5)
	await _post()
	var hud: Variant = ow.hud
	_say("page", hud.screen == "board" and hud.tab == "tally" and hud._part("board").spots().size() >= 7, "screen=%s tab=%s near=%s" % [hud.screen, hud.tab, ow.near.get("id", "")])
	var s: Array = hn.slips()
	var foes := {}
	for x: Dictionary in s:
		foes[x.foe] = 1
	var levels := s.map(func(x: Dictionary) -> int: return int(Land.FOES[x.foe].level))
	_say("slips", foes.size() == 3 and levels[0] <= levels[1] and levels[1] <= levels[2] and s.all(func(x: Dictionary) -> bool: return hn.prize_text(x.prize) != "") and s[2].prize.has("arms"),
		"combat=%d levels=%s pay=%s prizes=%s" % [Run.combat_level(), levels, s.map(func(x: Dictionary) -> int: return x.gold), s.map(func(x: Dictionary) -> String: return hn.prize_text(x.prize))])
	await _view("page", 3.0)
	var kept := JSON.stringify(s)
	_press("take", 2)
	var t: Dictionary = Run.data.task
	_say("take", hud.screen == "" and t.get("foe", "") == s[2].foe and int(t.need) == 5 and int(t.have) == 0 and t.has("gold") and t.has("xp") and ow.guide.current().get("foe", "") == s[2].foe,
		"task=%s trail=%s" % [t.get("foe", ""), ow.guide.current().get("label", "")])
	_kill(t.foe, 2)
	hn.open_post()
	await _view("in_hand")
	hud._close()
	_kill(t.foe, 3)
	hn.open_post()
	_say("kept", JSON.stringify(hn.slips()) == kept, "the slips stay while a hunt is in hand")
	var bag: int = Run.data.inventory.size()
	var gold := int(Run.data.gold)
	_press("pay")
	var made := str(hn.prize_text(s[2].prize))
	_say("paid", int(Run.data.gold) >= gold + int(t.gold) and Run.data.inventory.size() == bag + 1 and hn.streak() == 1 and Run.data.task.is_empty() and JSON.stringify(hn.slips()) != kept,
		"gold=+%d of %d weapon=%s in_bag=%s streak=%d new_slips=%s" % [int(Run.data.gold) - gold, t.gold, made, Items.info(Run.data.inventory[-1]).name, hn.streak(), JSON.stringify(hn.slips()) != kept])
	await _wait(0.2)
	var base: int = int(hn.slips()[0].gold)
	_press("take", 0)
	_say("streak", int(Run.data.task.gold) > base, "%d for a slip of %d" % [Run.data.task.gold, base])
	hn.open_post()
	_press("drop")
	_say("drop", Run.data.task.is_empty() and hn.streak() == 0, "streak=%d" % hn.streak())
	hud._close()
	# A save from before: a hunt with none of the new keys.
	Run.data.task = {"foe": "thrall", "need": 3, "have": 3, "gold": 90, "xp": 10}
	gold = int(Run.data.gold)
	hn.open_post()
	await _wait(0.2)
	_press("pay")
	_say("old_save", int(Run.data.gold) >= gold + 90 and Run.data.task.is_empty() and hn.streak() == 1, "gold=+%d" % (int(Run.data.gold) - gold))
	hud._close()


func _mark() -> void:
	var H: GDScript = hn.get_script()
	Run.data.erase("hunts")
	_level("slaying", 1)
	# A day whose middle one wants more than the hero has: the post says no, and later yes.
	var out: Array = H.out_on(H.today())
	var key: String = out[1]
	var need := int(hn.row(key).slay)
	ow.hud._part("board")
	hn.open_post()
	var shut: String = hn.sign_for(key)
	_say("refused", shut.contains(str(need)) and hn.held() == "", shut)
	await _view("locked")
	ow.hud._close()
	var at: Vector2 = H.spot(key, H.today())
	_put(at + Vector2(0, 6))
	var e := {}
	for i in 60:
		await _wait(0.5)
		e = _ent(key)
		if e.has("lantern"):
			break
	if not e.has("lantern"):
		_say("stands", false, "%s never stood at %s" % [key, at])
		return
	_put(Vector2(e.pos.x, e.pos.z) + Vector2(0, 2.2))
	await _wait(1.0)
	_say("stands", ow.near.get("id", "") == e.id and ow.prompt() == "LOOK" and e.node.has_node("MarkedLantern"), "%s at %.0f,%.0f in %s prompt=%s near=%s" % [e.label, e.pos.x, e.pos.z, Land.biome(e.pos.x, e.pos.z), ow.prompt(), ow.near.get("id", "")])
	_put(Vector2(e.pos.x, e.pos.z) + Vector2(1.5, 5.5), 0.25)
	await _view("stands", 5.0)
	_put(Vector2(e.pos.x, e.pos.z) + Vector2(0, 2.2))
	await _wait(0.4)
	ow.interact()
	_say("not_without", ow.duel == null, "no contract, no fight: %s" % (Run.captions[-1] if not Run.captions.is_empty() else ""))
	_level("slaying", need)
	hn.open_post()
	var nth := 0
	for a: Array in ow.hud._part("board")._acts():
		if a[1] == "sign" and str(a[2]) == key:
			break
		nth += int(a[1] == "sign")
	_press("sign", nth)
	for i in 16:  # the land asks once a second, later on a slow machine
		await _wait(0.5)
		if ow.prompt() == "FIGHT":
			break
	_say("signed", hn.held() == key and ow.prompt() == "FIGHT" and ow.guide.current().get("label", "") == hn.row(key).name and (ow.get_meta("hunt_marks", []) as Array).size() == 1,
		"held=%s prompt=%s trail=%s" % [hn.held(), ow.prompt(), ow.guide.current().get("label", "")])
	hn.open_post()
	await _view("signed")
	ow.hud._close()
	await _wait(0.3)
	var gold := int(Run.data.gold)
	var pay: int = hn.bounty(key)
	var bag: int = Run.data.inventory.size()
	var stones := Run.whetstones()
	Run.captions.clear()
	ow.interact()
	await _wait(1.0)
	if ow.duel == null:
		_say("duel", false, "none began")
		return
	_duel = ow.duel
	var plain: EnemyDef = EnemyDef.make_wild(str(hn.row(key).like))
	_say("duel", _duel.def.display_name == hn.row(key).name and _duel.def.max_hp > plain.max_hp * 1.5 and ow.duel.enemy.has_node("MarkedLantern"), "%s hp=%d, its kind has %d" % [_duel.def.display_name, _duel.def.max_hp, plain.max_hp])
	await _view("duel", 1.5)
	_duel.e_hp = _duel.def.max_hp * 0.12
	_duel.player_max_hp *= 5.0
	_duel.p_hp = _duel.player_max_hp
	for i in 400:
		if ow.duel == null:
			break
		await _wait(0.25)
	await _wait(2.5)
	_say("won", hn.down(key, H.today()) and hn.held() == "" and int(Run.data.gold) >= gold + pay and Run.data.inventory.size() > bag and Run.whetstones() == stones + 1 and _ent(key).is_empty(),
		"gold=+%d bounty=%d weapons=+%d whetstones=+%d left=%s says=%s" % [int(Run.data.gold) - gold, pay, Run.data.inventory.size() - bag, Run.whetstones() - stones, not _ent(key).is_empty(), Run.captions])
	hn.open_post()
	await _view("crossed_off")
	ow.hud._close()
	# Midnight: others are out, and the beaten one can come again another day.
	H.clock = H.today() + 1
	hn._who()
	_say("midnight", H.out_on(H.today()) != out and hn._out.size() == 3 and not hn.down(key, H.today()), "%s" % [H.out_on(H.today())])


func _ent(key: String) -> Dictionary:
	if ow.duels.qfoes != null:
		for e: Dictionary in ow.duels.qfoes.ents:
			if e.quest == key and is_instance_valid(e.node):
				return e
	return {}


## Odds, read off the rule itself: 20,000 even throws of the dice at an iron rock.
func _finds() -> void:
	var F: GDScript = load("res://scripts/finds.gd")
	_level("mining", 15)
	Run.data.settings.erase("charm")
	var plain: float = F.luck("mining", 15)
	_level("mining", 45)
	var skilled: float = F.luck("mining", 15)
	Run.data.settings["charm"] = ["charm_magpie", 1, 0]
	var lucky: float = F.luck("mining", 15)
	Run.data.settings.erase("charm")
	_say("luck", is_equal_approx(plain, 1.0) and skilled > 1.25 and is_equal_approx(lucky, skilled * 2.0), "at 15: x%.2f, at 45: x%.2f, with the magpie x%.2f" % [plain, skilled, lucky])
	Run.data.tally.erase("found")
	Run.captions.clear()
	_level("fishing", 1)
	var says := {}
	var n := 0
	for i in 400:
		var got: String = F.roll("trout", (i + 0.5) / 400.0)
		if got != "":
			n += 1
			says[got] = 1
	_say("finds", n >= 24 and n <= 36 and says.size() >= 14 and F.count("bottle") == 12 and F.count("boot") == 14 and not says.keys().any(func(l: String) -> bool: return l.contains("%")),
		"%d in 400 casts, %d different, seen=%s" % [n, says.size(), F.seen("fishing")])
	print("HUNTSBOT note gritstone_known=%s" % Craft.MATS.has("gritstone"))


func _skills() -> void:
	var M: GDScript = Run.Marks
	var all := 0
	var blank := 0
	for id: String in Craft.SKILLS:
		all += M.of(id).size()
		for m: Array in M.of(id):
			blank += int(M.text(m).strip_edges() == "" or M.text(m).contains("%d"))
	_say("marks", all == 105 and blank == 0, "%d for %d skills" % [all, Craft.SKILLS.size()])
	_level("cooking", 9)
	Run.captions.clear()
	Run.train("cooking", int((Craft.xp_for(10) - Craft.xp_for(9)) / Craft.XP_RATE) + 1)
	_say("reached", Run.captions.any(func(c: String) -> bool: return c.contains("Hides the Burnt Side")), "%s" % [Run.captions])
	_level("cooking", 99)
	Run.data.mats["trout"] = 300
	Run.data.mats["meal_trout"] = 0
	var r: Dictionary = Craft.RECIPES.filter(func(x: Dictionary) -> bool: return x.name == "Grilled trout")[0]
	for i in 200:
		Craft.make(r)
	_say("cooking", Run.mat("meal_trout") > 230 and Run.mat("trout") > 115, "200 trout cooked: %d meals, %d fish kept" % [Run.mat("meal_trout"), Run.mat("trout") - 100])
	_level("guard", 9)
	var a: float = Run.stats().shield_max
	_level("guard", 10)
	var b: float = Run.stats().shield_max
	_say("guard", is_equal_approx(b - a, 3.2), "shield +%.1f from 9 to 10" % (b - a))
	_level("mining", 47)
	Run.captions.clear()
	Run.xp_log.clear()
	ow.hud.open("skills")
	var sk: Variant = ow.hud.skills
	ow.hud._press(0, sk._cell(Craft.SKILLS.keys().find("mining")).get_center())
	_say("skill_page", ow.hud.screen == "skills" and ow.hud.pick == "mining", "pick=%s" % ow.hud.pick)
	await _view("skill")
	ow.hud._press(0, sk._back().get_center())
	_say("skill_back", ow.hud.screen == "skills" and ow.hud.pick == "", "")
	await _view("skills")
	ow.hud._close()
	# Real swings at a real rock: what is gathered, and that the marks and the finds come through the land's own way.
	var rock := {}
	_put(Vector2(118, -20))
	await _wait(2.0)
	for e: Dictionary in ow.ents:
		if e.type == "node" and not e.depleted and e.node_id in ["copper", "iron"] and (rock.is_empty() or (e.pos as Vector3).distance_to(ow.hero_pos) < (rock.pos as Vector3).distance_to(ow.hero_pos)):
			rock = e
	if rock.is_empty():
		_say("gather", false, "no rock near")
		return
	var mat: String = Land.NODES[rock.node_id].mat
	var had := Run.mat(mat)
	_level("mining", 99)  # one swing in three gives something more: twenty without any is no longer bad luck
	rock.charges = 40
	Engine.time_scale = 4.0
	ow.near = rock
	ow.interaction.interact()
	for i in 200:
		await _wait(0.1)
		if ow._gather.is_empty() or Run.mat(mat) - had >= 30:
			break
	Engine.time_scale = 1.0
	var swings := 40 - int(rock.charges)
	_say("gather", Run.mat(mat) - had > swings, "%d %s for %d worn off the rock, found=%s" % [Run.mat(mat) - had, mat, swings, Run.data.tally.get("found", {})])
	ow._gather = {}

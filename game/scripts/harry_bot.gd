extends RefCounted
## Harry's test (tools/check.js `harry`): `--autoplay=gather --harry-bot=ways|show`. Loaded by harry.gd only with the argument.
## Walks up to him, buys each odd thing and uses it, and says what it did: "HARRYBOT <name> ok=... <what was read>" lines and,
## last, "HARRYBOT end". `show` holds at each thing worth a picture ("HARRYBOT view <name>").

var harry: Node3D
var ow: Overworld
var show := false
var _on := false


func _init(owner_harry: Node3D, how: String) -> void:
	harry = owner_harry
	ow = harry.ow
	show = how == "show"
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
	print("HARRYBOT %s ok=%s %s" % [what, ok, kv])


func _wait(s: float) -> void:
	await ow.get_tree().create_timer(s, true, false, true).timeout


func _view(what: String, hold := 2.5) -> void:
	if show:
		await _wait(0.5)
		print("HARRYBOT view " + what)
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


## A press on the open page, as a pointer makes it: on a thing, then on the slip's button.
func _press(id: String) -> void:
	var g: Variant = ow.hud.gear
	var at: int = g._things().find(id)
	ow.hud.pick = ""
	if at >= g._across() * g._down():
		ow.hud.page = at / (g._across() * g._down())
		at %= g._across() * g._down()
	g.press(g._cell(at).get_center())
	await _wait(0.1)
	g.press(g._act_rect().get_center())
	await _wait(0.1)


func _from_bag(id: String) -> void:
	ow.hud.open("bag")
	ow.hud.tab = "goods"
	await _press(id)


func _run() -> void:
	var at: Vector2 = harry.SPOT
	_put(at + Vector2(0.6, 7.0))
	await _wait(12.0 if show else 3.0)
	if OS.get_cmdline_user_args().has("--harry-foes"):
		Run.data.mats = {"steam_bucket": 1, "skyhook": 2, "glass_hammer": 1}
		await _foes()
		ow.get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--harry-spots"):
		_spots()
		return
	var slope := 0.0
	var wet := false
	var free := true
	for i in 12:
		var p := at + Vector2(0, -0.8) + Vector2.from_angle(i * TAU / 12.0) * 3.2
		slope = maxf(slope, absf(Land.walk_height(p.x, p.y) - Land.walk_height(at.x, at.y)))
		wet = wet or Land.is_water(p.x, p.y)
		free = free and ow.mover.is_free(Vector3(p.x, Land.walk_height(p.x, p.y), p.y))
	var foe := 99.0
	for e: Dictionary in ow.ents:
		if e.type == "foe":
			foe = minf(foe, Vector2(e.home.x, e.home.z).distance_to(at))
	_say("ground", slope < 0.6 and not wet and free and foe > 15.0, "slope=%.2f wet=%s free=%s foe=%.0f" % [slope, wet, free, foe])
	await _view("cart", 3.0)
	Run.data.gold = 2000
	Run.data.mats = {}
	Run.data.erase("harry")
	if show:
		_put(at + Vector2(1.5, 1.2))
		for i in 100:  # his clothes and the hero's come as they are fetched
			var mj: Variant = harry._here.get_child(0).get("_mj")
			if mj != null and mj.get("_taken") == true:
				break
			await _wait(0.3)
		await _view("harry", 4.0)
	_put(at + Vector2(0.4, 1.7))
	for i in 40:
		if ow.near.get("id", "") != "harry":
			await _wait(0.2)
	_say("near", ow.near.get("id", "") == "harry" and ow.prompt() == "TRADE", "near=%s prompt=%s" % [ow.near.get("id", ""), ow.prompt()])
	ow.interact()
	_say("hello", ow.hud.screen == "talk", "screen=%s" % ow.hud.screen)
	await _view("hello")
	for i in 4:
		if ow.hud.screen == "talk":
			ow.hud.talker.press(Vector2.ZERO)
	await _wait(0.3)
	_say("page", ow.hud.screen == "store" and ow.hud.tab == "harry" and ow.hud.gear._things().size() == 7, "screen=%s tab=%s" % [ow.hud.screen, ow.hud.tab])
	await _view("page")
	for id: String in ["elbow_grease", "steam_bucket", "skyhook", "skyhook", "tartan_paint", "glass_hammer", "box_of_nowt"]:
		await _press(id)
	_say("bought", int(Run.data.gold) == 2000 - 180 - 90 - 240 - 75 - 110 - 5 and Run.mat("skyhook") == 2, "gold=%d skyhooks=%d" % [Run.data.gold, Run.mat("skyhook")])
	await _press("tartan_paint")
	_say("gone", Run.mat("tartan_paint") == 1, "tins=%d left=%d" % [Run.mat("tartan_paint"), harry.left("tartan_paint")])
	await _press("long_weight")
	var t0 := Time.get_ticks_msec()
	_say("wait_begins", ow.hud.screen == "" and Run.mat("long_weight") == 0, "to_go=%.0f" % float(harry.book().get("wait", 0)))
	harry.book()["wait"] = 4.0
	while Run.mat("long_weight") == 0 and Time.get_ticks_msec() - t0 < 30000:
		await _wait(0.2)
	_say("long_weight", Run.mat("long_weight") == 1, "after=%.0fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var w := str(Run.data.equipped.weapon)
	var edge := Run.edge(w)
	await _from_bag("elbow_grease")
	_say("elbow_grease", Run.edge(w) == edge + 1 and Run.mat("elbow_grease") == 0, "edge=%d was=%d" % [Run.edge(w), edge])
	await _from_bag("tartan_paint")
	_say("tartan_paint", ow.hero.get("_tartan") == true and int(Run.data.harry.tartan.get(w, 0)) == 1, "weapon=%s" % w)
	await _view("tartan")
	for i: int in [0, 9]:  # the first box and the tenth
		harry.book()["nowt"] = i
		Run.data.mats["box_of_nowt"] = 1
		var had := int(Run.data.gold)
		await _from_bag("box_of_nowt")
		if i == 9:
			_say("box_of_nowt", int(Run.data.gold) == had + 100 and Run.mat("box_of_nowt") == 0, "tenth=+%d" % (int(Run.data.gold) - had))
			await _view("nowt")
	# His errand's reward: the screwdriver tightens once a day and is never used up, the trader does not offer to buy it, and the cart is cheaper.
	Run.data.mats["left_screwdriver"] = 1
	Run.set_edge(w, 1)
	await _from_bag("left_screwdriver")
	var once := Run.edge(w)
	await _from_bag("left_screwdriver")
	ow.hud.open("store")
	ow.hud.tab = "goods"
	_say("screwdriver", once == 2 and Run.edge(w) == 2 and Run.mat("left_screwdriver") == 1 and not ow.hud.gear._things().has("left_screwdriver"), "edge 1, %d, %d" % [once, Run.edge(w)])
	var full: int = harry.price("skyhook")
	if show:
		ow.hud._close()
		harry._greet()
		await _view("offer")
		ow.hud._close()
	Run.data.quests["harry_screw"] = {"step": 7, "count": 0, "done": true}
	_say("trade_price", full == 120 and harry.price("skyhook") == 90, "%d then %d" % [full, harry.price("skyhook")])
	ow.hud._close()
	await _view("tartan_out")
	await _foes()
	print("HARRYBOT end")
	ow.get_tree().quit()


## Out where the wild foes are: steam keeps them off, a skyhook comes down on one, and the glass hammer goes off in that fight.
func _foes() -> void:
	var foe := {}
	var c := Vector2(110, -10)
	_put(c)
	await _wait(2.0)
	for e: Dictionary in ow.ents:
		if e.type == "foe" and not e.has("band") and (foe.is_empty() or (e.pos as Vector3).distance_to(ow.hero_pos) < (foe.pos as Vector3).distance_to(ow.hero_pos)):
			foe = e
	if foe.is_empty():
		_say("foe", false, "none near")
		return
	ow._bot = ""  # a player's own legs from here on, and foes that hunt
	_put(Vector2(foe.pos.x, foe.pos.z) + Vector2(0, 8.0))
	var d0 := (foe.pos as Vector3).distance_to(ow.hero_pos)
	for i in 60:
		await ow.get_tree().process_frame
		if (foe.pos as Vector3).distance_to(ow.hero_pos) < d0 - 1.0:
			break
	var came := (foe.pos as Vector3).distance_to(ow.hero_pos)
	await _from_bag("steam_bucket")
	_put(Vector2(foe.pos.x, foe.pos.z) + Vector2(0, 6.0))
	var d1 := (foe.pos as Vector3).distance_to(ow.hero_pos)
	await _view("steam")
	await _wait(1.5)
	var d2 := (foe.pos as Vector3).distance_to(ow.hero_pos)
	_say("steam_bucket", came < d0 - 0.9 and harry.hidden() and ow.duel == null and d2 > d1 - 0.3, "before: %.1f to %.1f, in steam: %.1f to %.1f" % [d0, came, d1, d2])
	_put(Vector2(foe.pos.x, foe.pos.z) + Vector2(0, 5.0))
	await _wait(0.2)
	var y := ow.hero_pos.y
	var high := y
	await _from_bag("skyhook")
	var seen := false
	for i in 400:
		var to := Vector2(foe.pos.x - ow.hero_pos.x, foe.pos.z - ow.hero_pos.z)
		ow.stick = to.normalized() if to.length() > 0.7 and high - y > 1.0 else Vector2.ZERO
		await ow.get_tree().process_frame
		high = maxf(high, ow.hero_pos.y)
		if show and not seen and high - y > 4.0:
			seen = true
			Engine.time_scale = 0.02
			await _view("hook")
			Engine.time_scale = 1.0
		if ow.duel != null or high - y > 4.0 and not ow.mover._air:
			break
	ow.stick = Vector2.ZERO
	_say("skyhook", high - y > 8.0 and high - y < 10.0 and ow.duel != null and ow.duel.drop > 7.0, "height=%.1f duel=%s drop=%.1f" % [high - y, ow.duel != null, ow.duel.drop if ow.duel != null else 0.0])
	await _wait(1.0)
	if ow.duel != null:
		_say("glass_hammer", Run.mat("glass_hammer") == 0 and ow.duel._glass and ow.duel.e_posture >= ow.duel.def.break_max * 0.4, "posture=%.0f of %.0f" % [ow.duel.e_posture, ow.duel.def.break_max])
		_say("clear_air", harry._puffs.is_empty() and not harry._hook.visible and not harry.hidden(), "puffs=%d" % harry._puffs.size())
		var there := false
		for i in 40:  # the camera swings in behind the hero
			there = [ow.duel.player, ow.duel.enemy].all(func(f: Node3D) -> bool: return ow.duel.cam.is_position_in_frustum(f.global_position + Vector3(0, 1.0, 0)))
			if there:
				break
			await _wait(0.2)
			if ow.duel == null:
				return
		_say("in_view", there, "hero=%s foe=%s" % [ow.duel.player.global_position, ow.duel.enemy.global_position])
		await _view("hammer", 1.0)


## Where a cart would stand clear (`--harry-spots`): free ground round it, and no tree between it and the road.
func _spots() -> void:
	var all: Array = []
	for e: Dictionary in ow.ents:
		if e.type != "foe" and e.get("id", "") != "harry":
			all.append(Vector2(e.pos.x, e.pos.z))
	for k: Vector2i in ow._chunks:
		for o: Vector3 in ow._chunks[k].obstacles:
			all.append(Vector2(o.x, o.y))
	var rows: Array = []
	for x in range(46, 66):
		for z in range(-30, -5):
			var c := Vector2(x, z)
			var room := 99.0
			for q: Vector2 in all:
				if q.distance_to(harry.SPOT) > 0.1:
					for m: Vector2 in [c + Vector2(0, -1.5), c + Vector2(0, 3), c + Vector2(0, 7)]:
						room = minf(room, q.distance_to(m))
			var lie := 0.0
			for i in 8:
				var p := c + Vector2(0, -1) + Vector2.from_angle(i * TAU / 8.0) * 3.0
				lie = maxf(lie, absf(Land.height(p.x, p.y) - Land.height(c.x, c.y)) + (9.0 if Land.is_water(p.x, p.y) else 0.0))
			rows.append([minf(room, 4.6) - lie * 2.0 - Land.road_dist(x, z) * 0.25, x, z, snappedf(room, 0.1), snappedf(lie, 0.01), snappedf(Land.road_dist(x, z), 0.1)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows.slice(0, 12):
		print("HARRYBOT spot ", r)
	ow.get_tree().quit()

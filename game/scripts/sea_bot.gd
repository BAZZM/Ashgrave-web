extends "res://scripts/edge_bot.gd"
## ---- The Nowt Sea's pictures and test (docs/NINJA_CRUISER.md, sea_gate.gd, game/sea/), beside the Three Nabs' (nab_bot.gd), with
## Howarth Edge's moves (edge_bot.gd). `--autoplay=gather --delf-test --sea-shot=N [--sea-step=N]` holds picture N with the quest
## at a step. `--sea-test` plays One More Hour from Peg to the reward, and what can go wrong on the way, printing
## "SEAT <name> ok=..." and "SEAT done".

## [name, camera, looking at, field of view, hero, hero's turn in degrees], heights of the world itself.
const SEA_PICS := [
	["shore", Vector3(612, 9, 292), Vector3(690, 12, 262), 62.0, Vector2(622, 270), 270.0],
	["ship", Vector3(650, 7, 196), Vector3(704, 16, 262), 62.0, Vector2(646, 268), 270.0],
	["deck", Vector3(694, 14.5, 322), Vector3(703, 14, 262), 66.0, Vector2(697.5, 299), 0.0],
	["griffin", Vector3(690.6, 11.0, 262.5), Vector3(697.5, 10.1, 270.5), 52.0, Vector2(700.5, 271.5), 90.0],
	["bow", Vector3(676, 5, 192), Vector3(701, 7, 214), 62.0, Vector2(700, 230), 0.0],
	["quay", Vector3(659, 6, 283), Vector3(632, 3.5, 266), 60.0, Vector2(640, 268), 270.0],
	["family", Vector3(690.2, 11.0, 253.5), Vector3(696, 10.2, 261), 58.0, Vector2(692.6, 262.5), 250.0],
	["over", Vector3(600, 120, 330), Vector3(690, 0, 262), 62.0, Vector2(640, 268), 270.0],
	["top", Vector3(698, 75, 270), Vector3(701, 0, 266), 80.0, Vector2(697, 279), 0.0],
	["line", Vector3(700.5, 12.6, 279.5), Vector3(697.6, 11.2, 300), 60.0, Vector2(698, 288), 180.0],
	["shove", Vector3(701.6, 12.4, 256.5), Vector3(691, 9.6, 249), 62.0, Vector2(698.6, 250.2), 90.0],
	["float", Vector3(689.6, 13.0, 262), Vector3(672, 0.5, 254), 60.0, Vector2(690, 258), 90.0],
]


func _say(name: String, ok: bool, kv := "") -> void:
	print("SEAT %s ok=%s %s" % [name, ok, kv])


func _arg(key: String, or_else: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.get_slice("=", 1))
	return or_else


func run() -> void:
	Run.data.quests["a1_stair"] = {"step": 0, "done": true}
	Quests.road(true)
	var step := _arg("--sea-step", -1)
	if step >= 0:
		Run.data.quests["sea_hour"] = {"step": step, "count": 0, "done": false} if step < 99 else {"step": 8, "count": 0, "done": true}
		Quests.touch()
	var n := _arg("--sea-shot", -1)
	if n >= 0:
		await _view(SEA_PICS[n])
		return
	for a in OS.get_cmdline_user_args():  # --sea-tour=0,3,5: those pictures in turn, six seconds each
		if a.begins_with("--sea-tour="):
			for k in a.get_slice("=", 1).split(","):
				await _view(SEA_PICS[int(k)], 6000)
			return
	if "--sea-test=b" in OS.get_cmdline_user_args():
		await _deck()
	else:
		await _play()
	print("SEAT done")
	ow.get_tree().quit()


func _sea() -> Node3D:
	return ow.get_node_or_null("NowtSea/Midnight")


## Stand at `at` and wait until the cruiser is there.
func _aboard(at: Vector2, yaw: float) -> bool:
	await _go(at, yaw)
	for i in 600:
		if _sea() != null:
			break
		await bots._ar_frame()
	if _sea() == null:
		return false
	for i in 30:
		bots._ar_step(DT, Vector2.ZERO)
	await bots._ar_frame()
	return true


func _view(s: Array, ms := 1 << 40) -> void:
	await _aboard(s[4], deg_to_rad(s[5]))
	_no_foes()
	ow.hud.visible = "--sea-hud" in OS.get_cmdline_user_args()  # with the clock, the captions and the tracker
	print("SEAT view %s" % s[0])
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = s[1]
		ow.cam.look_at(s[2])
		ow.cam.fov = s[3]
		await bots._ar_frame()


## One step of the hero, the ship and all that moves on it; a drawn frame every few.
func _tick(stick := Vector2.ZERO) -> void:
	_n += 1
	bots._ar_step(DT, stick)
	if _sea() != null:
		_sea().tick(DT)
	if _n % 6 == 0:
		await bots._ar_frame()


var _n := 0


## Walk to `to`; true once within `near`.
func _to(to: Vector2, limit: float, near := 1.0) -> bool:
	var t := 0.0
	while t < limit:
		var v := to - Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if v.length() < near:
			return true
		ow.cam_yaw = atan2(-v.x, -v.y)
		await _tick(Vector2(0, -1))
		t += DT
	return false


func _until(ok: Callable, limit: float) -> bool:
	var t := 0.0
	while t < limit and not ok.call():
		await _tick()
		t += DT
	return ok.call()


## Press E where the hero stands and see what it was at.
func _press_e() -> String:
	_look()
	var id := str(ow.near.get("id", ""))
	ow.interact()
	return id


## See what is near, which the robot holds off while it drives.
func _look() -> void:
	bots._ar_surr = true
	ow.interaction._check_surroundings(DT)
	bots._ar_surr = false


## Walk up to someone and hear them out, with the game running by itself.
func _talk(who: String) -> void:
	_sea().manual = false
	bots._ar_on = false
	await bots._qb_talk(who)
	bots._ar_on = true
	_sea().manual = true


func _at() -> int:
	return _sea().at()


## Get round behind a griffin and walk it over the side, with a heave whenever one is to be had. False after `limit` seconds.
func _push(g: Dictionary, limit: float, heave := true) -> bool:
	var t := 0.0
	while g.state == "stand" and t < limit:
		var p := Vector2(g.pos.x, g.pos.z)
		var e: Vector2 = _sea().deck._edge(p)
		var h := Vector2(ow.hero_pos.x, ow.hero_pos.z)
		var behind := p - e * (float(g.long) + float(g.r) + 0.9)
		var to := p + e
		if (h - p).dot(e) > -0.4 * float(g.r):  # on the wrong side of it: round it first
			to = p + Vector2(-e.y, e.x) * (3.0 if (h - p).dot(Vector2(-e.y, e.x)) > 0.0 else -3.0) - e * 1.5
		elif absf((h - p).dot(Vector2(-e.y, e.x))) > 0.7:
			to = behind
		elif heave and h.distance_to(p) < 2.6 and _sea().deck._heave <= 0.0:
			_press_e()
		var v := to - h
		ow.cam_yaw = atan2(-v.x, -v.y)
		await _tick(Vector2(0, -1))
		t += DT
	return g.state != "stand"


func _play() -> void:
	# The ground of the decks (land.gd `deck`) is the ship as it is drawn (tools/sea_parts.py keeps the same numbers).
	await _go(Land.QUAY)
	_no_foes()
	_say("dry", Land.height(Land.QUAY.x, Land.QUAY.y) > Land.WATER_Y and Land.is_water(660, 240) and not Land.is_water(702, 268), "quay=%.2f" % Land.height(Land.QUAY.x, Land.QUAY.y))

	_say("built", await _aboard(Land.QUAY, 0.0))
	if _sea() == null:
		return
	var sea := _sea()
	sea.manual = true
	var hull := AABB()
	for m: Node in sea.get_child(0).find_children("*", "MeshInstance3D", true, false):
		hull = hull.merge((m as MeshInstance3D).get_aabb())
	_say("deck_is_drawn", absf(hull.size.z - 120.0) < 8.0 and hull.size.x > 25.0, "hull=%s" % hull.size)
	# The boat is Peg's until Peg is asked.
	await _to(Vector2(656, 268.4), 20.0)
	var id := _press_e()
	_say("boat_waits", id == "sea_boat" and sea._row < 0.0, "at=%s" % id)
	_say("mark", Quests.marker("peg") == "!")
	await _talk("peg")
	_say("taken", _at() == 0)
	await _go(Vector2(646, 268))
	await _to(Vector2(656, 268.4), 10.0)
	_press_e()
	_say("rowed_out", await _until(func() -> bool: return sea._row < 0.0 and ow.hero_pos.x > 680.0, 12.0), "at=%.1f,%.1f" % [ow.hero_pos.x, ow.hero_pos.z])
	# On foot up the ship's stair, and the deck's whole length.
	var up: bool = await _to(Vector2(687.7, 298), 12.0) and await _to(Vector2(687.7, 275), 12.0) and await _to(Vector2(694, 276), 8.0)
	_say("stair", up and absf(ow.hero_pos.y - Land.SHIP_DECK) < 0.3, "at=%.1f,%.1f,%.1f" % [ow.hero_pos.x, ow.hero_pos.y, ow.hero_pos.z])
	await _to(Vector2(697, 279), 5.0)
	_say("aboard", await _until(func() -> bool: _look(); return _at() == 1, 3.0), "step=%d" % _at())
	_say("edge_holds", not await _to(Vector2(676, 262), 7.0) and ow.hero_pos.y > 8.5, "at=%.1f,%.1f" % [ow.hero_pos.x, ow.hero_pos.z])
	# Aboard, the save keeps the hero aboard.
	ow._last_safe = ow.hero_pos
	_say("saved_aboard", Land.walk_height(ow.hero_pos.x, ow.hero_pos.z) > 8.5)
	# Over the side: a jump off the deck ends in the sea, and the hero is put back somewhere dry.
	await _go(Vector2(690.2, 262), PI * 0.5)
	for i in 12:
		await _tick(Vector2(0, -1))
	ow.mover.try_jump()
	for i in 90:
		await _tick(Vector2(0, -1))
	var wet: Vector3 = ow.hero_pos
	await _until(func() -> bool: return not Land.is_water(ow.hero_pos.x, ow.hero_pos.z), 12.0)
	_say("overboard", wet.y < 8.0 and not Land.is_water(ow.hero_pos.x, ow.hero_pos.z), "fell=%.1f,%.1f,%.1f back=%.1f,%.1f,%.1f" % [wet.x, wet.y, wet.z, ow.hero_pos.x, ow.hero_pos.y, ow.hero_pos.z])
	await _talk("halyard")
	_say("captain", _at() == 2)
	# Three notes: two blow away, the last can be read.
	await _go(Vector2(699, 268))
	_say("note_falls", await _until(func() -> bool: return not sea.deck._scroll.is_empty(), 25.0) and sea.deck._note == 3)
	var n: Vector3 = sea.deck._scroll.get("pos", Vector3.ZERO)
	await _to(Vector2(n.x, n.z), 12.0, 1.4)
	id = _press_e()
	_say("note", id == "sea_note" and _at() == 3 and ow.hud.screen == "talk", "at=%s step=%d" % [id, _at()])
	ow.hud._close()
	var g0: Dictionary = sea.deck.flock[3]
	var was: Vector3 = g0.pos
	await _go(Vector2(was.x + 2.2, was.z))
	_say("not_yet", not await _push(g0, 2.0) and was.distance_to(g0.pos) < 0.05)
	await _talk("halyard")
	_say("orders", _at() == 4)


## The second half (`--sea-test=b`), from the Captain's order: the griffins, the kite, the hat and home.
func _deck() -> void:
	Run.data.quests["sea_hour"] = {"step": 4, "count": 0, "done": false}
	Quests.touch()
	await _aboard(Vector2(697, 279), 0.0)
	_no_foes()
	var sea := _sea()
	sea.manual = true
	var g0: Dictionary = sea.deck.flock[3]
	var id := ""
	# The clock runs out: the griffins fly back and it starts again.
	await _until(func() -> bool: return sea.deck.clock > 0.0, 2.0)
	_say("clock", absf(sea.deck.clock - 120.0) < 2.0 and ow.has_meta("race_lines"), "clock=%.0f" % sea.deck.clock)
	await _go(Vector2(g0.pos.x + 3.0, g0.pos.z))
	_say("one_over", await _push(g0, 25.0) and sea.deck.left() == 6)
	_say("floats", await _until(func() -> bool: return g0.state == "float", 9.0) and g0.pos.y < 1.5, "y=%.2f" % g0.pos.y)
	sea.deck.clock = 0.4
	_say("too_late", await _until(func() -> bool: return sea.deck.left() == 7, 8.0) and _at() == 4 and sea.deck.clock > 110.0)
	# All seven, on foot, inside the hour.
	var t0: float = sea.deck.clock
	for i: int in [6, 4, 2, 5, 3, 0, 1]:
		var g: Dictionary = sea.deck.flock[i]
		await _to(Vector2(g.pos.x + 3.2, g.pos.z), 14.0, 1.5)
		var from: float = sea.deck.clock
		var ok := await _push(g, 45.0)
		print("SEAT pushed %s ok=%s s=%.1f at=%.1f,%.1f hero=%.1f,%.1f" % [g.name.replace(" ", "_"), ok, from - sea.deck.clock if sea.deck.clock > 0.0 else 0.0, g.pos.x, g.pos.z, ow.hero_pos.x, ow.hero_pos.z])
		if sea.deck.left() == 1:
			print("SEAT hour used=%.0f of 120" % (t0 - sea.deck.clock))
	_say("cleared", _at() == 5 and not ow.has_meta("race_lines"), "step=%d" % _at())
	# The kite: missed once from the castle's side, caught the second time.
	await _go(Vector2(706, 296))
	_say("missed", await _until(func() -> bool: return sea.deck._state == "up", 30.0) and _at() == 5)
	sea.deck.tries = 0
	await _to(Vector2(698, 296), 12.0)
	_say("caught", await _until(func() -> bool: return _at() == 6, 30.0) and sea.deck.holds == 1, "z=%.1f" % sea.deck.kite.position.z)
	await _tick()
	_say("stops", sea.deck.kite.position.z > 212.0 and sea._family != null)
	await _talk("binh")
	_say("binh", _at() == 7)
	Run.data.gold = 500
	var agi := int(Run.data.skills.agility) if Run.data.has("skills") else 0
	bots._qb_pick = 0
	await _talk("halyard")
	await _until(func() -> bool: return Run.data.flags.has("sea_hat"), 2.0)
	_say("paid", _at() == 99 and int(Run.data.gold) == 500 + 1200 - 200, "step=%d gold=%d flag=%s" % [_at(), Run.data.gold, Run.data.flags.get("sea_hour", "")])
	# Home by the same boat; the family is on the quay once the hero has been away.
	await _go(Vector2(687.7, 298))
	await _to(Vector2(684.6, 302.6), 8.0, 0.8)
	id = _press_e()
	_say("rowed_home", await _until(func() -> bool: return sea._row < 0.0 and ow.hero_pos.x < 656.0, 12.0) and id == "sea_boat_back", "at=%s" % id)
	await _go(Vector2(590, 268))
	await _until(func() -> bool: return sea._home, 3.0)
	_say("family_ashore", sea._home and sea.folk.binh.pos.x < 640.0)
	# Far away the ship is let go of; near again it stands as it was left.
	sea.manual = false
	await _go(Vector2(400, 268))
	for i in 200:
		if _sea() == null:
			break
		await bots._ar_frame()
	_say("let_go", _sea() == null)
	_say("back_again", await _aboard(Land.QUAY, 0.0) and _sea()._home and _at() == 99)

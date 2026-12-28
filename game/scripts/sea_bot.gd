extends "res://scripts/edge_bot.gd"
## ---- The Nowt Sea's pictures and test (docs/NINJA_CRUISER.md, sea_gate.gd, game/sea/), beside the Three Nabs' (nab_bot.gd), with
## Howarth Edge's moves (edge_bot.gd). `--autoplay=gather --delf-test --sea-shot=N [--sea-step=N]` holds picture N with the quest
## at a step. `--sea-test` plays One More Hour from Peg to the reward, and what can go wrong on the way, printing
## "SEAT <name> ok=..." and "SEAT done"; `--sea-test=b` its second half, `=c` the fishing and the first flight, `=d` the
## Illumination, `=e` the King of Nowt, `=f` Doreen and the hoops' board. Pictures 12 and on are of those: they need `--sea-late=N`,
## how many of the five later quests are done (LATER), and `--sea-knit=N` puts the last of them at a step.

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
	["rival", Vector3(676, 9, 98), Vector3(722, 13, 146), 62.0, Vector2(700, 230), 0.0],
	["rival_deck", Vector3(715.5, 11.6, 121), Vector3(722.5, 11.5, 150), 66.0, Vector2(722, 133), 180.0],
	["two_ships", Vector3(640, 14, 262), Vector3(712, 14, 190), 66.0, Vector2(646, 268), 270.0],
	["fishing", Vector3(651.5, 3.6, 269.6), Vector3(646.6, 1.6, 264.5), 58.0, Vector2(647, 266.3), 0.0],
	["king", Vector3(645.6, 3.3, 264.6), Vector3(638.2, 2.5, 259.2), 54.0, Vector2(643, 259.2), 270.0],
	["waves", Vector3(634.5, 5.4, 262.6), Vector3(652, 0.2, 258.0), 62.0, Vector2(643, 259.2), 270.0],
	["barge", Vector3(672, 8.5, 179), Vector3(655, 2.5, 160), 58.0, Vector2(656, 163), 0.0],
	["doreen", Vector3(657.0, 4.4, 169.6), Vector3(654.6, 4.4, 152), 62.0, Vector2(655.6, 162.6), 0.0],
	["hat", Vector3(692.5, 11.5, 196.5), Vector3(701.6, 7.6, 206.8), 56.0, Vector2(700, 230), 0.0],
	["board", Vector3(702.4, 11.0, 290.2), Vector3(707.2, 10.8, 289), 50.0, Vector2(704.4, 287.6), 270.0],
	["thread", Vector3(648, 9, 268), Vector3(652, -1, 215), 60.0, Vector2(643, 262), 0.0],
]
const LATER := ["sea_catch", "sea_wings", "sea_tide", "sea_knit", "sea_rival"]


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
		_put("sea_hour", step)
	_late(_arg("--sea-late", 0))
	if _arg("--sea-knit", -1) >= 0:
		_put("sea_knit", _arg("--sea-knit", 0))
	if _arg("--sea-tide", -1) >= 0:
		_put("sea_tide", _arg("--sea-tide", 0))
	var n := _arg("--sea-shot", -1)
	if n >= 0:
		await _view(SEA_PICS[n])
		return
	for a in OS.get_cmdline_user_args():  # --sea-tour=0,3,5: those pictures in turn, six seconds each
		if a.begins_with("--sea-tour="):
			for k in a.get_slice("=", 1).split(","):
				await _view(SEA_PICS[int(k)], _arg("--sea-hold", 6000))
			return
	var args := OS.get_cmdline_user_args()
	if "--sea-fight" in args:  # Flash Maud, for the camera (with --sea-late=2)
		_put("sea_rival", 2)
		Run.data.flags["sea_glare"] = 1
		await _aboard(Vector2(722, 134), 0.0)
		for i in 100:
			await bots._ar_frame()
		ow.duels.qfoes = ow.duels.qfoes if ow.duels.qfoes != null else (load("res://scripts/quest_foes.gd") as GDScript).new(ow)
		ow.duels.qfoes.tick()
		ow.duels._start_duel(ow.duels.qfoes.ents[0])
		for i in 1200:
			await bots._ar_frame()
	elif "--sea-fly" in args:
		await _fly_view()
	elif "--sea-test=b" in args:
		await _deck()
	elif "--sea-test=c" in args:
		await _griffin()
	elif "--sea-test=d" in args:
		await _daylight()
	elif "--sea-test=e" in args:
		await _king()
	elif "--sea-test=f" in args:
		await _doreen()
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
	if _sea() == null or not _sea().fly.on:  # in the air the land's own walking is off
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
	bots._ar_surr = true  # what is near is looked for, and nothing walks the hero off
	await bots._qb_talk(who)
	bots._ar_surr = false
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


static func _put(id: String, step: int) -> void:
	Run.data.quests[id] = {"step": mini(step, 8), "count": 0, "done": step == 99}
	Quests.touch()


## The first `n` of the quests after One More Hour, done.
static func _late(n: int) -> void:
	if n > 0:
		_put("sea_hour", 99)
	for i in n:
		_put(LATER[i], 99)


# ---------------------------------------------------------------- the griffin and the rival

var _fast := 0.0
var _low := 99.0


## Fly toward a point for a frame: a stick, as a player would hold it.
func _aim(to: Vector3) -> void:
	var f: Node3D = _sea().fly
	var gap: Vector3 = to - f.pos
	var turn := angle_difference(f.yaw, atan2(-gap.x, -gap.z))
	var up := atan2(gap.y, Vector2(gap.x, gap.z).length())
	f.drive = Vector2(clampf(-turn * 2.2, -1.0, 1.0), clampf(-up / f.TILT * 1.4, -1.0, 1.0))
	_fast = maxf(_fast, f.v)
	_low = minf(_low, f.pos.y)


func _fly_to(to: Vector3, near: float, limit: float) -> bool:
	var t := 0.0
	var f: Node3D = _sea().fly
	while t < limit and f.on:
		if f.pos.distance_to(to) < near:
			return true
		_aim(to)
		await _tick()
		t += DT
	return false


## Down on a deck: a long low run at it.
func _put_down(over: Vector3, limit := 25.0) -> bool:
	var t := 0.0
	var f: Node3D = _sea().fly
	while t < limit and f.on:
		_aim(over)
		await _tick()
		t += DT
	return not f.on


## `--sea-test=c`: something for Derek, then the hoops.
func _griffin() -> void:
	_put("sea_hour", 99)
	await _aboard(Vector2(700, 282), 0.0)
	_no_foes()
	var sea := _sea()
	sea.manual = true
	Run.data.mats["herring"] = 0
	_say("no_rival_yet", sea.rival == null and Land.is_water(722, 140))
	await _go(Vector2(698.3, 250.0))
	_press_e()
	_say("not_ridden_yet", not sea.fly.on)
	await _talk("verna")
	_say("asked", sea.stage("sea_catch") == 0)
	# A line off the landing stage: too soon, too late, and seven that are neither.
	await _go(sea.fish.PLACES[1][0])
	sea.fish.manual_bite = 1.0
	var id := _press_e()
	await _until(func() -> bool: return sea.fish.state == "wait", 3.0)
	_press_e()
	_say("too_soon", id == "sea_fish_1" and sea.fish.state == "" and Run.mat("herring") == 0, "at=%s" % id)
	_press_e()
	await _until(func() -> bool: return sea.fish.state == "bite", 4.0)
	_say("too_late", await _until(func() -> bool: return sea.fish.state == "", 4.0) and Run.mat("herring") == 0)
	var t := 0.0
	while Run.mat("herring") < 7 and t < 60.0:
		_press_e()
		await _until(func() -> bool: return sea.fish.state == "bite", 4.0)
		_press_e()
		await _until(func() -> bool: return sea.fish._fly_t < 0.0, 2.0)
		t += 4.0
	await _until(func() -> bool: return sea.stage("sea_catch") == 1, 1.0)
	_say("seven_herring", sea.stage("sea_catch") == 1 and Run.mat("herring") == 7, "herring=%d" % Run.mat("herring"))
	_say("jetty_bites", _fishes(0) and _fishes(2))
	# Derek waits for the others.
	for i: int in [0, 1, 2, 3, 4, 5, 6, 0]:
		var g: Dictionary = sea.deck.flock[i]
		await _go(Vector2(g.pos.x + 1.9, g.pos.z))
		await _until(func() -> bool: return g.ent.verb == "FEED", 1.0)
		_press_e()
		if sea.deck.eaten() == 0:
			_say("derek_waits", i == 0 and Run.mat("herring") == 7)
	_say("fed", sea.stage("sea_catch") == 2 and Run.mat("herring") == 0, "eaten=%d herring=%d" % [sea.deck.eaten(), Run.mat("herring")])
	await _talk("verna")
	_say("forgiven", sea.stage("sea_catch") == 99)
	await _talk("verna")
	_say("wings", sea.stage("sea_wings") == 0 and sea.fly.trusted())
	# Nine hoops.
	await _go(Vector2(698.3, 250.0))
	await _until(func() -> bool: return sea.deck.flock[0].ent.verb == "RIDE", 1.0)
	_press_e()
	_say("mounted", sea.fly.on and ow._leaving and sea.fly.hop == 0)
	var safe: Vector3 = ow._last_safe
	for i in 9:
		var ring: Vector3 = sea.fly.RINGS[i]
		var t2 := 0.0
		while sea.fly.hop == i and t2 < 30.0:
			_aim(ring)
			await _tick()
			t2 += DT
	_say("hoops", sea.fly.hop == -1 and sea.stage("sea_wings") == 1, "s=%.1f fast=%.1f low=%.1f hop=%d" % [float(Run.data.flags.get("sea_best", 0.0)), _fast, _low, sea.fly.hop])
	_say("safe_place_kept", ow._last_safe == safe)
	# What stops him: the castle, the ship's side, the water, the edge of his air.
	await _fly_to(Vector3(670, 14, 268), 6.0, 25.0)
	var b: int = sea.fly.bumps
	await _fly_to(Vector3(712, 16, 268), 5.0, 7.0)
	_say("castle_stops", sea.fly.bumps > b and sea.fly.on, "at=%.1f,%.1f,%.1f" % [sea.fly.pos.x, sea.fly.pos.y, sea.fly.pos.z])
	await _fly_to(Vector3(735, 30, 330), 8.0, 25.0)
	_low = 99.0
	sea.fly.drive = Vector2(0, 1)
	for i in 170:
		sea.fly.drive = Vector2(0, 1)
		await _tick()
	_say("skims", sea.fly.on and sea.fly.pos.y > Land.WATER_Y + 1.0 and sea.fly.pos.y < 9.5, "y=%.2f" % sea.fly.pos.y)
	for i in 500:
		sea.fly.drive = Vector2(0, -0.1)
		await _tick()
	_say("edge_turns", sea.fly.on and sea.fly.BOX.grow(0.5).has_point(Vector2(sea.fly.pos.x, sea.fly.pos.z)), "at=%.1f,%.1f" % [sea.fly.pos.x, sea.fly.pos.z])
	await _fly_to(Vector3(698, 24, 372 - 20), 10.0, 30.0)
	await _fly_to(Vector3(698, 15, 318), 6.0, 20.0)
	_say("landed", await _put_down(Vector3(698, 8.0, 285)) and sea.stage("sea_wings") == 2 and absf(ow.hero_pos.y - 9.0) < 0.2 and not ow._leaving, "at=%.1f,%.1f,%.1f" % [ow.hero_pos.x, ow.hero_pos.y, ow.hero_pos.z])
	var h: Vector3 = ow.hero_pos
	await _to(Vector2(h.x, h.z + 6.0), 3.0)
	_say("walks_after", h.distance_to(ow.hero_pos) > 3.0)
	await _talk("verna")
	await _until(func() -> bool: return sea.rival != null, 2.0)
	_say("passed", sea.stage("sea_wings") == 99 and sea.rival != null)
	# From the quay: a whistle.
	await _go(Vector2(643.0, 268.4))
	await _until(func() -> bool: return not sea._whistle.is_empty(), 2.0)
	id = _press_e()
	_say("whistle", id == "sea_whistle" and await _until(func() -> bool: return sea.deck.flock[0].state == "stand" and sea.deck.flock[0].pos.x < 650.0, 8.0), "at=%s" % id)
	await _go(Vector2(646.5, 268.0))
	await _until(func() -> bool: return sea.deck.flock[0].ent.verb == "RIDE", 1.0)
	id = _press_e()
	_say("from_the_quay", sea.fly.on, "at=%s" % id)
	await _fly_to(Vector3(668, 18, 318), 8.0, 20.0)
	await _fly_to(Vector3(656, 11, 296), 6.0, 20.0)
	_say("home_to_quay", await _put_down(Vector3(630, 1.0, 268.0), 30.0) and sea.fly.side == "quay" and ow.hero_pos.x < 660.0 and not Land.is_water(ow.hero_pos.x, ow.hero_pos.z), "side=%s at=%.1f,%.1f" % [sea.fly.side, ow.hero_pos.x, ow.hero_pos.z])


## Whether a place to fish from is dry and its float lands in water.
func _fishes(i: int) -> bool:
	var p: Array = _sea().fish.PLACES[i]
	return not Land.is_water(p[0].x, p[0].y) and Land.is_water(p[1].x, p[1].y)


## `--sea-test=d`: In Broad Daylight, both ways a flight can end, the captain, and the lamps.
func _daylight() -> void:
	_late(2)
	Run.data.flags["sea_glare"] = 1
	await _aboard(Vector2(704, 272), 0.0)
	_no_foes()
	var sea := _sea()
	sea.manual = true
	await _until(func() -> bool: return sea.rival != null, 2.0)
	if sea.rival == null:
		_say("there", false)
		return
	var alan: Dictionary = sea.deck.flock[5]
	await _until(func() -> bool: return alan.state == "kept", 1.0)
	var hull: AABB = (sea.rival.get_child(0) as MeshInstance3D).get_aabb()
	_say("there", alan.state == "kept" and absf(hull.size.z - 64.0) < 6.0 and not Land.is_water(722, 140) and Land.is_water(735, 140), "hull=%s" % hull.size)
	await _talk("halyard")
	_say("asked", sea.stage("sea_rival") == 0)
	sea.deck._settle(sea.deck.flock[0])
	await _mount()
	# Straight at her and round in circles in front of the racks: three hits and home.
	var r: Node3D = sea.rival
	await _fly_to(Vector3(722, 30, 176), 8.0, 30.0)
	var t := 0.0
	while sea.fly.on and t < 60.0:  # hanging about in front of them, in a straight line each time
		_aim(Vector3(722, 26, 205.0 if fmod(t, 9.0) < 4.5 else 178.0))
		sea.fly.v = sea.fly.SLOW
		await _tick()
		t += DT
	_say("sent_home", not sea.fly.on and sea.fly.hits == 3 and sea.stage("sea_rival") == 0 and ow.hero_pos.z > 230.0, "hits=%d fired=%d t=%.0f" % [sea.fly.hits, r.fired, t])
	# Weaving, low over each: herring.
	await _mount()
	var f0: int = r.fired
	for k: int in [2, 0, 1, 3]:
		var at: Vector2 = r.MID + r.racks[k].at
		for go in 6:
			if not r.racks[k].live:
				break
			if not sea.fly.on:  # sent home: up again, the racks already done stay done
				await _mount()
			await _fly_to(Vector3(at.x, 16.5, at.y), 4.5, 12.0)
			await _until(func() -> bool: _aim(Vector3(at.x + (24.0 if k in [1, 3] else -24.0), 24, at.y - 12.0)); return not r.racks[k].live, 1.4)
	_say("racks", r.left() == 0 and sea.stage("sea_rival") == 1, "left=%d hits=%d fired=%d" % [r.left(), sea.fly.hits, r.fired - f0])
	if not sea.fly.on:
		await _mount()
	await _fly_to(Vector3(722, 22, 92 + 20), 8.0, 25.0)
	await _fly_to(Vector3(740, 24, 116), 8.0, 25.0)
	_say("boarded", await _put_down(Vector3(720, 6.0, 131), 60.0) and sea.stage("sea_rival") == 2 and sea.fly.side == "far" and absf(ow.hero_pos.y - 7.0) < 0.2, "side=%s at=%.1f,%.1f,%.1f" % [sea.fly.side, ow.hero_pos.x, ow.hero_pos.y, ow.hero_pos.z])
	ow._last_safe = ow.hero_pos
	_say("ground", Land.in_bounds(ow.hero_pos.x, ow.hero_pos.z) and not Land.is_water(ow.hero_pos.x, ow.hero_pos.z))
	# The captain: standing there as a foe, and beaten (by a word from the robot: the fight is the duels' own).
	sea.manual = false
	ow.duels.qfoes = ow.duels.qfoes if ow.duels.qfoes != null else (load("res://scripts/quest_foes.gd") as GDScript).new(ow)
	ow.duels.qfoes.tick()
	var her: Array = ow.duels.qfoes.ents.filter(func(e: Dictionary) -> bool: return e.quest == "npc_maud")
	_say("maud_stands", her.size() == 1 and absf(her[0].pos.y - 7.0) < 0.2 and her[0].node != null, "n=%d" % her.size())
	var def: EnemyDef = ow.duels.qfoes.make_def("npc_maud")
	_say("maud_fights", def.max_hp > 500.0 and not def.combos.is_empty(), "hp=%.0f" % def.max_hp)
	if not her.is_empty():
		await _go(Vector2(her[0].pos.x, her[0].pos.z + 2.4))
		ow.duels._start_duel(her[0])
		# Kept in health meanwhile: on a slow machine these frames are long enough to lose the fight in, and the loser wakes in
		# Ballusbag, with the ship let go of behind them.
		for i in 20:
			OS.delay_msec(_arg("--sea-slow", 0))  # a slow machine, on any
			if ow.duel != null:
				ow.duel.p_hp = ow.duel.player_max_hp
			await bots._ar_frame()
		_say("duel_aboard", ow.duel != null and ow.hero.global_position.y > 6.5, "y=%.1f" % ow.hero.global_position.y)
		if ow.duel == null:
			return  # said above; nothing after this can be played
		var d: Node = ow.duel
		Quests.on_kill("npc_maud")
		d.result = "win"
		d.proceed("")
	sea.manual = true
	_say("won", await _until(func() -> bool: return sea.stage("sea_rival") == 3 and sea.folk.has("maud"), 3.0), "step=%d" % sea.stage("sea_rival"))
	_say("still_aboard", ow.hero_pos.z < 180.0 and ow.hero_pos.y > 6.5, "at=%.1f,%.1f" % [ow.hero_pos.x, ow.hero_pos.z])
	bots._qb_pick = 1
	await _talk("maud")
	await _tick()
	_say("lamps_out", sea.stage("sea_rival") == 4 and not r.lit() and not r._whirl.visible, "flag=%s" % Run.data.flags.get("sea_rival", ""))
	_say("alan_home", await _until(func() -> bool: return alan.state == "stand" and alan.pos.z > 260.0, 8.0))
	# Off her the way they came.
	await _go(Vector2(sea.deck.flock[0].pos.x + 1.8, sea.deck.flock[0].pos.z))
	await _mount(false)
	_say("off_again", sea.fly.on)
	await _fly_to(Vector3(690, 26, 200), 10.0, 30.0)
	await _put_down(Vector3(698, 8.0, 285), 50.0)
	await _talk("halyard")
	_say("done_all", sea.stage("sea_rival") == 99)


func _mount(go := true) -> void:
	var g: Dictionary = _sea().deck.flock[0]
	if go:
		await _go(Vector2(g.pos.x + 1.8, g.pos.z))
	await _until(func() -> bool: return g.ent.verb == "RIDE", 1.0)
	_press_e()


# ---------------------------------------------------------------- the king and the kraken

## `--sea-test=e`: the King of Nowt. Too soon and thin air do nothing, three wet feet begin it again, seven waves end it.
func _king() -> void:
	_put("sea_hour", 99)
	await _aboard(Vector2(643, 262), 0.0)
	_no_foes()
	var sea := _sea()
	sea.manual = true
	var tide: Node3D = sea.tide
	_say("mark", Quests.marker("nowt") == "!" and sea.wool._thread == null)
	for i in 120:
		await _tick()
	_say("calm_before", tide.waves.is_empty() and not tide._ball.visible)
	await _talk("nowt")
	_say("asked", sea.stage("sea_tide") == 0)
	# Out of every lane: air. Then three that nobody stops.
	await _go(Vector2(641.4, 266.0))
	await _until(func() -> bool: return not tide.waves.is_empty(), 4.0)
	tide.back()
	_say("air_goes", tide.turned == 0 and ow.has_meta("race_lines"))
	_say("feet_wet", await _until(func() -> bool: return tide.again == 1, 40.0) and tide.turned == 0 and tide.wet == 0)
	# Too soon, then each as it comes, on foot from ring to ring.
	var t := 0.0
	var soon := true
	while sea.stage("sea_tide") == 0 and t < 90.0:
		var w: Dictionary = {}
		for o: Dictionary in tide.waves:
			if not o.back and not o.over and (w.is_empty() or o.n.position.x < w.n.position.x):
				w = o
		if w.is_empty():
			await _tick()
		else:
			var z: float = tide.LANES[w.lane]
			var gap: float = w.n.position.x - ow.hero_pos.x
			if absf(ow.hero_pos.z - z) > 0.8:
				var to := Vector2(tide.LINE, z) - Vector2(ow.hero_pos.x, ow.hero_pos.z)
				ow.cam_yaw = atan2(-to.x, -to.y)
				await _tick(Vector2(0, -1))
			elif soon and gap > 9.0:
				var id := _press_e()
				_say("too_soon", id == "sea_tide" and tide.turned == 0 and not w.back, "at=%s" % id)
				soon = false
			elif gap < 3.0:
				_press_e()
				await _tick()
			else:
				await _tick()
		t += DT
	_say("sent_back", sea.stage("sea_tide") == 1 and tide.again == 1, "s=%.0f again=%d" % [t, tide.again])
	await _tick()
	_say("wool", tide._ball.visible and not ow.has_meta("race_lines") and not sea.ents.has(tide._ent))
	bots._qb_pick = 1
	await _talk("nowt")
	await _tick()
	_say("told", sea.stage("sea_tide") == 99 and Run.data.flags.get("sea_tide", "") == "told" and sea.wool._thread != null, "flag=%s" % Run.data.flags.get("sea_tide", ""))


## `--sea-test=f`: out to the barge on Derek, eight sleeves, home; and the hoops' board on the deck.
func _doreen() -> void:
	_late(3)
	Run.data.flags["sea_best"] = 45.0
	await _aboard(Vector2(704.6, 289), 0.0)
	_no_foes()
	var sea := _sea()
	sea.manual = true
	# The board: the hero between the ship's own, a stranger's time in its place, and one no griffin could fly left off.
	# They come by the relay, as other players' do.
	for i in 900:
		if Online.connected:
			break
		await bots._ar_frame()
	Online._publish(Online.WORLD + "/t/far_b", {"n": "Liar", "a": 0.0, "b": 0.0, "s": 2.0}, 49)
	Online._publish(Online.WORLD + "/t/far_c", {"n": "Runner", "a": 31.0, "b": 0.0}, 49)
	Online._publish(Online.WORLD + "/t/far_a", {"n": "Swift", "a": 0.0, "b": 0.0, "s": 30.5}, 49)
	for i in 600:
		if Online.times.has("far_a") and sea.board._shared > 60.0:
			break
		await _tick()
	await _tick()
	_say("shared", sea.board._shared > 60.0 and Online.times.has("far_c"), "online=%s" % Online.connected)
	var rows: Array = sea.board.table()
	var names := rows.map(func(r: Array) -> String: return "me" if r[2] == "me" else str(r[0]))
	_say("board", names == ["Swift", "Our Susan", "Verna", "me", "Sir Reginald", "Big Brenda", "The cook"] and "Swift" in sea.board._names.text, "rows=%s" % ",".join(names).replace(" ", "_"))
	var id := _press_e()
	_say("board_read", id == "sea_board", "at=%s" % id)
	# Over the water.
	var wool: Node3D = sea.wool
	_say("barge", not Land.is_water(655, 165) and Land.is_water(655, 157) and wool._up < -4.0)
	await _mount()
	await _fly_to(Vector3(680, 22, 215), 8.0, 25.0)
	await _fly_to(Vector3(657, 9, 188), 5.0, 25.0)
	_say("landed", await _put_down(Vector3(656, 0.6, 166), 40.0) and sea.fly.side == "wool" and absf(ow.hero_pos.y - 1.3) < 0.2, "side=%s at=%.1f,%.1f,%.1f" % [sea.fly.side, ow.hero_pos.x, ow.hero_pos.y, ow.hero_pos.z])
	await _talk("wyn")
	_say("asked", sea.stage("sea_knit") == 0)
	await _until(func() -> bool: return wool._up > -1.2, 8.0)
	await _talk("doreen")
	_say("hello", sea.stage("sea_knit") == 1, "up=%.1f" % wool._up)
	# A wrong colour first: the row begins again and nothing is lost. Then all four rows, running between the colours.
	await _until(func() -> bool: return wool.state == "copy", 12.0)
	await _to(Vector2(655 + wool.X[(wool.pattern[0] + 1) % 4], 165 + wool.EDGE), 8.0, 0.9)
	id = _press_e()
	_say("dropped", id.begins_with("sea_knit_") and wool.fails == 1 and wool.row == 0 and wool.state == "", "at=%s" % id)
	var t := 0.0
	while sea.stage("sea_knit") == 1 and t < 120.0:
		if wool.state != "copy":
			await _tick()
			t += DT
			continue
		await _to(Vector2(655 + wool.X[wool.pattern[wool.told]], 165 + wool.EDGE), 8.0, 0.9)
		t += 1.5
		_press_e()
		await _tick()
	_say("eight", sea.stage("sea_knit") == 2 and wool.sleeves() == 8 and wool._arms[7].sleeve.visible and wool._coat[0].visible, "row=%d t=%.0f" % [wool.row, t])
	_say("dry_feet", not await _to(Vector2(655, 150), 3.0) and ow.hero_pos.y > 1.0, "at=%.1f,%.1f,%.1f" % [ow.hero_pos.x, ow.hero_pos.y, ow.hero_pos.z])
	await _until(func() -> bool: return wool._up > 2.5, 8.0)
	bots._qb_pick = 0
	await _talk("doreen")
	await _tick()
	_say("front", wool._badge == "herring" and sea.stage("sea_knit") == 3)
	await _talk("wyn")
	await _tick()
	_say("hat", sea.stage("sea_knit") == 99 and wool._cosy.visible)
	await _mount()
	_say("off_again", sea.fly.on)
	await _fly_to(Vector3(676, 22, 215), 8.0, 25.0)
	await _fly_to(Vector3(690, 26, 340), 10.0, 40.0)
	_say("home", await _put_down(Vector3(698, 8.0, 285), 50.0) and sea.fly.side == "ship" and ow.hero_pos.y > 8.5, "side=%s at=%.1f,%.1f,%.1f" % [sea.fly.side, ow.hero_pos.x, ow.hero_pos.y, ow.hero_pos.z])


## `--sea-fly [--sea-late=N]`: in the air for the camera, round the hoops, or at the racks with `--sea-war=1`.
func _fly_view() -> void:
	await _aboard(Vector2(698.3, 250), 0.0)
	_no_foes()
	var war := _arg("--sea-war", 0) == 1
	_put("sea_rival" if war else "sea_wings", 0)
	for i in 120:
		await bots._ar_frame()
	await _until(func() -> bool: return _sea().fly.trusted(), 1.0)
	await _until(func() -> bool: return _sea().deck.flock[0].ent.verb == "RIDE", 2.0)
	_press_e()
	var f: Node3D = _sea().fly
	print("SEAT flying ok=%s" % f.on)
	var t := 0.0
	while t < 200.0 and f.on:
		var i := maxi(f.hop, 0)
		_aim(f.RINGS[i] if not war else Vector3(722, 22, 150) + Vector3(sin(t * 0.5) * 26.0, sin(t * 0.8) * 6.0, cos(t * 0.5) * 30.0))
		await bots._ar_frame()
		t += 1.0 / 30.0

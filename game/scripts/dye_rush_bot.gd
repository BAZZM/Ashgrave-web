extends "res://scripts/edge_bot.gd"
## ---- Dolly Mordant's dye rush (docs/CITIES.md, "The Dye Rush", dye_rush.gd), with the Edge's moves (edge_bot.gd); delf_bot.gd loads
## this. `--autoplay=gather --delf-test --dye-test`: the hero plays it with the stick and the use button alone, in real frames. Prints
## "DYE <name> ok=" and "DYE done". `--dye-tune=N` plays N rushes as each of three people (`WHO`) and prints their times, for setting the
## medals; `--dye-shot=N` holds picture N.

## [name, camera, looking at (both in the wharf's frame, heights over its ground), hero there, his turn in degrees, what goes on]
const DYE_PICS := [
	["idle", Vector3(-9.5, 3.4, -21.5), Vector3(1.0, 1.4, -14.5), Vector2(-5.6, -16.4), -120.0, "idle"],
	["orders", Vector3(-0.6, 2.6, -15.2), Vector3(3.4, 2.0, -17.4), Vector2(3.6, -15.7), 0.0, "orders"],
	["dip", Vector3(6.3, 2.6, -17.3), Vector3(3.4, 1.9, -13.6), Vector2(3.9, -15.1), 180.0, "dip"],
	["crow", Vector3(3.5, 2.5, -15.0), Vector3(1.8, 2.0, -17.6), Vector2(5.6, -15.4), 60.0, "crow"],
	["play", Vector3.ZERO, Vector3.ZERO, Vector2(-2.4, -15.6), -90.0, "orders"],
	["full", Vector3(6.35, 2.8, -11.8), Vector3(4.2, 1.6, -17.6), Vector2(6.4, -14.8), 0.0, "full"],
	["river", Vector3(9.5, 3.6, -9.6), Vector3(3.5, 0.6, -4.6), Vector2(5.8, -8.6), 180.0, "river"],
	["dip_play", Vector3.ZERO, Vector3.ZERO, Vector2(3.2, -15.2), 180.0, "dip"],
	["marks", Vector3(-3.6, 2.6, -18.0), Vector3(3.6, 2.0, -12.6), Vector2(-0.4, -16.0), -120.0, "orders"],
]
## [seconds lost before each move, how far off the middle of the band a pull may be, how hard the stick is pushed]
const WHO := [[0.0, 0.0, 1.0], [0.35, 0.2, 1.0], [0.9, 0.42, 0.85]]

var p: Node3D


func _say(name: String, ok: bool, kv := "") -> void:
	print("DYE %s ok=%s %s" % [name, ok, kv])


func _until(done: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs and not done.call():
		await ow.get_tree().process_frame
		t += minf(ow.get_process_delta_time(), 0.25)
	return done.call()


func _wait(secs: float) -> void:
	await _until(func() -> bool: return false, secs)


func _world(at: Vector2) -> Vector2:
	var q: Vector3 = p._f * Vector3(at.x, 0, at.y)
	return Vector2(q.x, q.z)


## Whether the wharf's far ends stand: a chunk that is not up yet stops a body.
func _there() -> bool:
	return [Vector2(-9.0, -17.0), Vector2(6.9, -15.0), Vector2(6.0, -19.0), Vector2(10.6, -15.0)].all(func(q: Vector2) -> bool:
		var w := _world(q)
		return ow.mover.is_free(Vector3(w.x, Land.walk_height(w.x, w.y), w.y)))


## Set down at a spot of the wharf's frame.
func _set_at(at: Vector2, turn := 0.0) -> void:
	var w := _world(at)
	ow.stick = Vector2.ZERO
	ow.hero_pos = Vector3(w.x, Land.walk_height(w.x, w.y), w.y)
	ow.mover.reset_motion()
	ow.hero_yaw = p._f.basis.get_euler().y + turn
	ow.cam_yaw = ow.hero_yaw
	await _wait(0.35)


## Which side to step to past what is in the way of `ahead`: 1 right, -1 left, whichever opens sooner.
func _open_side(ahead: Vector2) -> float:
	var right := Vector2(-ahead.y, ahead.x)
	for k in 8:
		for side: float in [1.0, -1.0]:
			var past: Vector3 = ow.hero_pos
			for step: Vector2 in [right * side * 0.25 * (k + 1), right * side * 0.25 * (k + 1) + ahead * 0.5]:
				past = ow.hero_pos + Vector3(step.x, 0, step.y)
				if not ow.mover.is_free(past):
					past = Vector3.INF
					break
			if past != Vector3.INF:
				return side
	return 1.0


## The stick held toward a spot of the wharf's frame until it is `near`; false if that takes too long, or `leave` says to go elsewhere.
func _walk_to(at: Vector2, near := 0.6, push := 1.0, leave := Callable(), round_her := true) -> bool:
	if round_her and at.distance_to(p.DOLLY) > 1.6 and Geometry2D.get_closest_point_to_segment(p.DOLLY, p.me(), at).distance_to(p.DOLLY) < 1.4:
		if not await _walk_to(p.DOLLY + Vector2(1.0 if p.me().x > p.DOLLY.x else -1.0, -1.8), 0.4, push, leave, false) and leave.is_valid() and leave.call():
			return false
	var to := _world(at)
	var s := 0.0
	var stuck := 0.0
	var side := 1.0
	while s < 9.0:
		var v := to - Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if v.length() < near:
			ow.stick = Vector2.ZERO
			return true
		if leave.is_valid() and leave.call():
			break
		ow.look_cool = 9.0
		ow.cam_yaw = atan2(-v.x, -v.y)
		# Nose to a post: a step to the side that is open, as anyone would.
		# At a few frames a second a sprint goes past a near spot and back for good: slower for the last of it.
		ow.stick = Vector2(0, -push * clampf(v.length() / 1.6, 0.4, 1.0)) if stuck < 0.3 else Vector2(push * side, 0.0)
		var was := ow.hero_pos as Vector3
		await ow.get_tree().process_frame
		var dt := minf(ow.get_process_delta_time(), 0.25)  # a long frame is not time spent walking
		s += dt
		if stuck >= 0.3:
			stuck = stuck + dt if stuck < 0.7 else 0.0
		else:
			stuck = stuck + dt if was.distance_to(ow.hero_pos) < 1.0 * dt and s > 0.4 else 0.0
			if stuck >= 0.3:
				side = _open_side(v.normalized())
	ow.stick = Vector2.ZERO
	if s >= 9.0:
		print("DYE held at=%s to=%s screen=%s air=%s" % [p.me(), at, ow.hud.screen, ow.mover.airborne()])
	return false


## The use button, once it offers `verb`.
func _press(verb: String, secs := 1.5) -> bool:
	await _until(func() -> bool: return ow.interaction.prompt() == verb, secs)
	if ow.interaction.prompt() != verb:
		return false
	ow.interaction.interact()
	return true


func _give(id: String) -> void:
	Run.data.quests[id] = {"step": 0, "count": 0, "done": false}
	Quests.touch()


func _step(id: String) -> int:
	return int(Quests.state(id).step)


const SPOTS := [Vector2(7.2, -14.9), Vector2(3.9, -15.3), Vector2(-0.8, -15.2)]


## Into vat `i` with what is in hand and out again `at` seconds on.
func _dip(i: int, at: float) -> void:
	await _walk_to(SPOTS[i])
	if not await _press("DIP"):
		return
	await _until(func() -> bool: return p.dip.is_empty() or float(p.dip.t) >= at, 3.0)
	if not p.dip.is_empty() and at < 9.0:
		ow.interaction.interact()
	await _until(func() -> bool: return p.dip.is_empty(), 3.0)


func _begin() -> bool:
	for k in 3:
		await _walk_to(p.BOARD + Vector2(0.4, -1.0), 0.5)
		if await _press("DYE") and p.running:
			return true
	return p.running


## A whole rush as `who` plays it: fetch, dip what the easiest order still wants, hang it; leave all for the crow.
func _play(who: Array, mind_crow := true) -> void:
	if not p.running and not await _begin():
		return
	var crow := func() -> bool: return mind_crow and p.running and int(p.crow.at) >= 0 and bool(p.crow.said)
	var lag: float = who[0]
	while p.running:
		await ow.get_tree().process_frame
		if crow.call():
			await _wait(lag)
			if p.running and int(p.crow.at) >= 0:
				await _walk_to(Vector2(p.PEGS[p.crow.at], p.LINE_Z + 1.1), 0.8, who[2], func() -> bool: return int(p.crow.at) < 0)
			continue
		if lag > 0.0:
			await _wait(lag * randf_range(0.5, 1.5))
		if not p.running:
			break
		if p.hand < 0:
			await _walk_to(p.BASKET + Vector2(0.9, -0.5), 0.6, who[2], crow)
			if not crow.call():
				await _press("TAKE", 0.6)
			continue
		var pick := -1
		var cost := INF
		for w: int in p._wanted():
			if w & int(p.hand) == int(p.hand):
				var c := 0.0
				for v: Array in p.VATS:
					c += 1.0 if (w & ~int(p.hand)) & int(v[1]) else 0.0
				if c < cost:
					cost = c
					pick = w
		if pick < 0 or pick == int(p.hand):
			await _walk_to(Vector2(clampf(p.me().x, p.PEGS[0], p.PEGS[-1]), -16.9), 0.5, who[2], crow)
			if not crow.call():
				await _press("HANG" if pick >= 0 else "BIN IT", 0.6)
			continue
		var next := -1
		for i in 3:
			if (pick & ~int(p.hand)) & int(p.VATS[i][1]) and (next < 0 or absf(SPOTS[i].x - p.me().x) < absf(SPOTS[next].x - p.me().x)):
				next = i
		if not await _walk_to(SPOTS[next], 0.6, who[2], crow):
			continue
		var v: Array = p.VATS[next]
		await _dip(next, (float(v[2]) + float(v[3])) * 0.5 + randf_range(-1.0, 1.0) * float(who[1]))
	ow.stick = Vector2.ZERO


func run() -> void:
	Run.data.settings["hints_off"] = true
	await _go(Vector2(438.6, 1.0), PI)
	await _until(func() -> bool: return ow.get_node_or_null("DyeRush") != null, 8.0)
	p = ow.get_node_or_null("DyeRush")
	_no_foes()
	bots._ar_on = false  # from here on the land runs as it does for a player
	ow._bot = ""
	Engine.time_scale = 1.0
	Run.data.tutorial_done = true
	if p == null:
		_say("built", false)
		print("DYE done")
		return
	await _until(func() -> bool: return p._root != null and not p._board_e.is_empty(), 6.0)
	await _until(_there, 40.0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dye-shot="):
			var list := a.trim_prefix("--dye-shot=").split(",")
			for i in list.size():
				await _shot(DYE_PICS[int(list[i])], i == list.size() - 1)
			return
		if a == "--dye-map":  # what stops a body here, a letter each 0.4 m of the wharf's frame
			for k in 34:
				var row := ""
				for i in 60:
					var w := _world(Vector2(-10.0 + 0.4 * i, -22.0 + 0.4 * k))
					row += "." if ow.mover.is_free(Vector3(w.x, Land.walk_height(w.x, w.y), w.y)) else "#"
				print("DYEMAP %6.1f %s" % [-22.0 + 0.4 * k, row])
			print("DYE done")
			return
		if a.begins_with("--dye-tune="):
			for who in WHO.size():
				var out: Array = []
				for k in int(a.trim_prefix("--dye-tune=")):
					await _play(WHO[who])
					out.append("%s %.1f/%d spoilt=%d" % [p.last.why, p.last.t, p.last.hung, p.spoilt])
					Run.captions.clear()
				print("DYE tune who=%d %s" % [who, out])
			print("DYE done")
			return
	await _test()  # it ends in a duel, and the page stays as it is: leaving it now trips the page's own sound
	print("DYE done")


## Whether a rush that is over has left nothing behind it.
func _clean() -> bool:
	return not p.running and not ow.get_meta("racing", false) and (ow.get_meta("race_lines", []) as Array).is_empty() and p._pole == null and p.hand < 0 and p.dip.is_empty() \
		and (p._root == null or not p._ring.visible and p._use_e.pos.y < -1000.0 and p._board_e.verb == "DYE")


func _due(paid: int, clean: int) -> int:
	var n: int = clean * p.SPOTLESS
	for i in paid:
		n += int(p.MEDALS[i][2])
	return n


func _test() -> void:
	Quests.road(true)
	Run.data.erase("dye")
	Run.data["feats"] = []
	for id: String in ["a1_stair", "city_wharf_tide", "city_wharf_third", "city_wharf_stripes"]:
		Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	for id: String in ["city_dye_rush", "city_dye_black", "city_dye_wrong"]:
		Run.data.quests.erase(id)
	Quests.touch()
	await _set_at(p.BOARD + Vector2(1.6, -2.4))
	await _walk_to(p.BOARD + Vector2(0.4, -1.0), 0.5)
	await _until(func() -> bool: return ow.near.get("id", "") == "dye_board", 3.0)
	_say("built", ow.interaction.prompt() == "DYE" and Quests.offerable("city_dye_rush"), "near=%s prompt=%s" % [ow.near.get("id", ""), ow.interaction.prompt()])
	# With no rush on, everybody who stood here still has the prompt to themselves.
	var who := {}
	for id: String in ["mordant", "bywater", "wharf_vats"]:
		for pl: Dictionary in Land.PLACES:
			if pl.id == id:
				ow.hero_pos = Vector3(pl.pos.x - 0.9, Land.walk_height(pl.pos.x, pl.pos.y), pl.pos.y - 0.9)
				ow.mover.reset_motion()
				await _wait(0.3)
				who[id] = ow.near.get("id", "") == id
	_say("others", who.values().all(func(x: bool) -> bool: return x) and who.size() == 3, str(who))
	# Begun, and given up at the same board.
	var gold := int(Run.data.gold)
	await _begin()
	var on: bool = p.running and ow.get_meta("racing", false) and (ow.get_meta("race_lines") as Array).size() == 3 and p._wanted().size() == p.OPEN and p.pegs.size() == p.PEGS.size()
	await _wait(0.3)
	var verb: String = ow.interaction.prompt()
	await _press("GIVE UP")
	_say("give_up", on and verb == "GIVE UP" and _clean() and p.last.why == "stop" and p.pegs.is_empty() and int(Run.data.gold) == gold, "on=%s verb=%s" % [on, verb])
	# A jacket from the basket. Too soon: it stays white. In time: it takes. Too late: it is gone.
	await _begin()
	for q: Dictionary in p.pegs:  # orders that do not come and go under the test
		q.want = 7
		q.state = 0
		if q.lamp != null:
			q.lamp.queue_free()
			q.lamp = null
	p._open()
	await _walk_to(p.BASKET + Vector2(0.9, -0.5))
	await _press("TAKE")
	var white: bool = p.hand == 0 and p._pole != null and p._pole.visible
	await _dip(2, 0.35)
	var pale: bool = p.hand == 0 and p._pale == p.WOAD and p.spoilt == 0
	_say("too_soon", white and pale, "white=%s hand=%d" % [white, p.hand])
	await _dip(2, 1.27)
	var blue: bool = p.hand == p.WOAD
	await _wait(0.2)
	var twice: String = ow.interaction.prompt()
	await _dip(1, 1.05)
	_say("mixed", blue and twice != "DIP" and p.hand == 6 and p.spoilt == 0, "hand=%d again=%s" % [p.hand, twice])
	await _dip(0, 99.0)
	_say("too_late", p.hand == -1 and p.spoilt == 1 and p.dip.is_empty() and not p._gone.is_empty(), "hand=%d spoilt=%d" % [p.hand, p.spoilt])
	# Nobody wants a yellow one: the river has it, and the hero another walk.
	await _walk_to(p.BASKET + Vector2(0.9, -0.5))
	await _press("TAKE")
	await _dip(0, 0.88)
	var yellow: bool = p.hand == p.WELD
	await _walk_to(Vector2(5.8, -16.8))
	var bin := await _press("BIN IT")
	_say("wrong", yellow and bin and p.hand == -1 and p.spoilt == 2 and p.hung() == 0)
	# Left in the vat while the hero walks away.
	await _walk_to(p.BASKET + Vector2(0.9, -0.5))
	await _press("TAKE")
	await _walk_to(SPOTS[2])
	await _press("DIP")
	await _walk_to(Vector2(-9.5, -17.0), 0.8)
	await _until(func() -> bool: return p.dip.is_empty(), 2.0)
	_say("left_in", p.hand == -1 and p.spoilt == 3)
	# The crow: it takes a hung jacket if nobody minds it, and leaves without if somebody runs at it.
	await _set_at(Vector2(-3.0, -15.6))
	for k in 2:
		p._carry(7)
		p._hang()
	p.crow.next = 0.1
	await _until(func() -> bool: return int(p.crow.at) >= 0, 2.0)
	var at: int = p.crow.at
	await _until(func() -> bool: return int(p.crow.at) < 0, 12.0)
	var stole: bool = at >= 0 and p.hung() == 1 and p.pegs[at].state == 1 and p.pegs[at].lamp.visible
	p.crow.visits = 1
	p.crow.next = 0.1
	await _until(func() -> bool: return bool(p.crow.said), 6.0)
	at = p.crow.at
	if at >= 0:
		await _walk_to(Vector2(p.PEGS[at], -16.3), 0.8)
	await _wait(0.2)
	_say("crow", stole and at >= 0 and int(p.crow.at) < 0 and p.hung() == 1, "stole=%s at=%d hung=%d" % [stole, at, p.hung()])
	# Nightfall.
	p.t = p.LIMIT - 0.3
	await _until(func() -> bool: return not p.running, 2.0)
	_say("late", _clean() and p.last.why == "late" and float(p.save().best) == 0.0 and int(Run.data.gold) == gold)
	# Walked off on foot with a jacket on the back; and set down far off.
	await _begin()
	await _walk_to(p.BASKET + Vector2(0.9, -0.5))
	await _press("TAKE")
	on = p.running and p.hand == 0
	for q: Vector2 in [Vector2(-3.4, -17.4), Vector2(-6.2, -23.4), Vector2(-9.5, -31.0), Vector2(-9.0, -40.0)]:
		await _walk_to(q, 1.2)
	_say("walk_off", on and _clean() and p.last.why == "stop", "at=%s" % p.me())
	await _set_at(p.BOARD + Vector2(0.4, -1.4))
	await _begin()
	on = p.running
	await _go(Vector2(300.0, -40.0))
	await _until(func() -> bool: return p._root == null, 2.0)
	_say("far_off", on and _clean() and p._root == null)
	await _go(Vector2(438.6, 1.0), PI)
	_no_foes()
	await _until(func() -> bool: return p._root != null and _there(), 40.0)
	# Somebody new to it, then a quick hand twice: each prize once.
	_give("city_dye_rush")
	for k in 3:
		await _play(WHO[2])
		print("DYE try %s t=%.1f hung=%d spoilt=%d" % [p.last.why, p.last.t, p.last.hung, p.spoilt])
		if p.last.why == "won":
			break
	var sv: Dictionary = p.save()
	_say("first_try", p.last.why == "won" and _clean() and int(sv.paid) >= 1 and int(Run.data.gold) == gold + _due(sv.paid, sv.clean) and _step("city_dye_rush") == 1, "t=%.1f paid=%d garlic=%+d" % [p.last.t, sv.paid, int(Run.data.gold) - gold])
	await _play(WHO[0])
	var one: Dictionary = p.last
	await _play(WHO[0])
	_say("quick", one.why == "won" and p.last.why == "won" and float(sv.best) <= minf(one.t, p.last.t) + 0.01 and int(sv.clean) == 1 and int(Run.data.gold) == gold + _due(sv.paid, sv.clean), "t=%.1f,%.1f best=%.1f paid=%d garlic=%+d" % [one.t, p.last.t, sv.best, sv.paid, int(Run.data.gold) - gold])
	# Dolly's three: talk, four black ones (no best time from it), and the rush against the brass peg's time with a choice at the end.
	Quests.talk("mordant")
	_give("city_dye_black")
	var best := float(sv.best)
	await _play(WHO[0])
	_say("black", p.last.why == "won" and p.last.blacks and p.pegs.size() == 4 and float(sv.best) == best and _step("city_dye_black") == 1, "t=%.1f" % p.last.t)
	Quests.talk("mordant")
	_give("city_dye_wrong")
	p._feat("dye_brass")
	var ask: Dictionary = Quests.talk("mordant")
	gold = int(Run.data.gold)
	Quests.act("choose:city_dye_wrong:wrong")
	var kept: Dictionary = Run.data.quests
	_say("quests", bool(kept.city_dye_rush.done) and bool(kept.city_dye_black.done) and bool(kept.city_dye_wrong.done) and ask.choices.size() == 3 and int(Run.data.gold) >= gold + 300, "choices=%d garlic=%+d" % [ask.choices.size(), int(Run.data.gold) - gold])
	# A fight in the middle of it.
	await _set_at(p.BOARD + Vector2(0.4, -1.4))
	await _begin()
	on = p.running
	var here: Vector3 = ow.hero_pos + Vector3(2.0, 0, 0)
	var foe := {"type": "foe", "kind": "wild", "id": "dye_foe", "wild": "thrall", "pos": here, "home": here, "node": null, "biome": Land.biome(here.x, here.z), "label": str(Land.FOES.thrall.name)}
	ow._chunks[ow.terrain._chunk_of(here)].ents.append(foe)
	ow._collect_ents()
	await _until(func() -> bool: return foe.node != null, 5.0)
	ow.duels._start_duel(foe)
	await _until(func() -> bool: return ow.duel != null and not p.running, 5.0)
	_say("duel", on and ow.duel != null and _clean() and p.last.why == "stop")


func _shot(s: Array, hold: bool) -> void:
	var what: String = s[5]
	if p.running:
		p.stop("")
	await _set_at(s[3], deg_to_rad(s[4]))
	Run.captions.clear()
	if what != "idle":
		p.knock()
		var show := [7, 5, 3, 1, 6, 2]
		p._wipe()
		for w: int in show:
			p.pegs.append({"want": w, "state": 0, "lamp": null, "coat": null})
		p._open()
		p._carry(3)
	if what in ["crow", "full", "orders"]:
		for i in {"crow": 2, "full": 6, "orders": 1}[what]:
			p._carry(p.pegs[i].want)
			p._hang()
		if what != "full":
			p._carry(1)
	var free: bool = s[1] == Vector3.ZERO
	ow.hud.visible = free
	var f: Transform3D = p._f
	var n := 0
	var hold_cam := func() -> void:
		ow.cam.global_position = f * ((s[1] as Vector3) + Vector3.UP * p.GROUND)
		ow.cam.look_at(f * ((s[2] as Vector3) + Vector3.UP * p.GROUND))
		ow.cam.fov = 62.0
		ow.cam.force_update_transform()
	if not free:
		RenderingServer.frame_pre_draw.connect(hold_cam)
	var t0 := Time.get_ticks_msec()
	while hold or Time.get_ticks_msec() - t0 < 24000:
		_no_foes()
		ow.sky._day = 0.25
		if p.running:
			p.t = 30.0
		if what == "crow":
			if int(p.crow.at) < 0:
				p.crow.visits = 1
				p.crow.next = 0.0
			elif p.crow.said:
				p.crow.t = 2.0
		if what == "dip":
			if p.dip.is_empty():
				p.hand = 1
				p.dip = {"vat": 1, "t": 0.5}
			p.dip.t = minf(p.dip.t, 0.62 if (Time.get_ticks_msec() - t0) % 16000 < 8000 else 1.0)
			if p.dip.t > 0.7 and (Time.get_ticks_msec() - t0) % 16000 < 8000:
				p.dip.t = 0.5
		if what == "river" and n % 25 == 0:
			p._drown([1, 4, 5, 2][(n / 25) % 4], Vector3(1.5 + 2.0 * ((n / 25) % 4), p.GROUND + 2.0, -9.0))
		if not free:
			ow.mover._cam_done = true
			hold_cam.call()
		else:
			ow.look_cool = 9.0
		await ow.get_tree().process_frame
		n += 1
		if n == 20:
			print("DYE frame %s draws=%d prims=%d" % [s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	if not free:
		RenderingServer.frame_pre_draw.disconnect(hold_cam)

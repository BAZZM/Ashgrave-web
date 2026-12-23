extends "res://scripts/jump_bot.gd"
## ---- A clan's ward (tools/check.js scenario `ward`): `--autoplay=gather --ward-test`. Puts a made-up clan's ward on open
## land (no walls are drawn, so whatever stops the hero is the ward) and sends the hero at it with the real movement code.
## Prints "WARD <name> ok=..." per check and "WARD done". `--ward-shot` holds a picture of the ward turning the hero back.

const Ward := preload("res://scripts/ward.gd")
const DT := 1.0 / 60.0
const RUN_UP := 26.0
const SIZE := 20.0


func _tell(name: String, ok: bool, kv := "") -> void:
	print("WARD %s ok=%s %s" % [name, ok, kv])


## A square of the claim grid with a way (no water, road or tower) through its middle from west to east, and room to run at it.
func _square() -> Array:
	var qs: Array = []
	for x in range(-9, 9):
		for z in range(-9, 9):
			if Vector2(x * SIZE + 10.0, z * SIZE + 10.0).distance_to(Land.VILLAGE) > Land.WALL_R + 30.0:
				qs.append([x, z])
	qs.sort_custom(func(a, b): return Vector2(a[0], a[1]).length() < Vector2(b[0], b[1]).length())
	for q in qs:
		var o := Vector3(q[0] * SIZE - RUN_UP - 2.0, 0, q[1] * SIZE + 10.0)
		var length := RUN_UP + SIZE + 14.0
		if not _path(o, Vector3.RIGHT, length, false):
			continue
		# The land is made bare here, so the ward is all there is in the way.
		bots._ar_put(o + Vector3.RIGHT * length * 0.5)
		await bots._ar_ready(ow.hero_pos)
		_bare()
		return q
	return []


func _bare() -> void:
	for ch in ow._chunks.values():
		ch.obstacles.clear()
		ch.solids.clear()


## Go east from x0 (from the claim's west side) with the stick held, jumping (twice) after `jump_at` units, or never when
## it is under 0, until the hero is past `until` or time is up. Returns [furthest x, highest lift].
func _go(q: Array, x0: float, jump_at: float, until: float) -> Array:
	var west: float = q[0] * SIZE
	bots._ar_put(Vector3(west + x0, 0, q[1] * SIZE + 10.0), -PI * 0.5)
	bots._ar_step(DT, Vector2.ZERO, true)
	var m = ow.mover
	var jumped := false
	var far := -INF
	var high := 0.0
	var t := 0.0
	while t < 7.0 and ow.hero_pos.x - west < until:
		if jump_at >= 0.0 and not jumped and ow.hero_pos.x - west >= x0 + jump_at:
			jumped = m.try_jump()
		elif jumped and m.airborne() and m._vy <= 0.0 and m.air_jump_ready():
			m.try_jump()
		bots._ar_step(DT, Vector2(0, -1), true)
		far = maxf(far, ow.hero_pos.x - west)
		high = maxf(high, m.lift())
		t += DT
	while m.airborne() and t < 12.0:
		bots._ar_step(DT, Vector2.ZERO)
		t += DT
	return [far, high]


func run() -> void:
	Engine.time_scale = 1.0
	await bots._ar_ready(ow.hero_pos)
	var q: Array = await _square()
	if q.is_empty():
		print("WARD fail no open square")
		return
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	Run.data.pid = "stranger"
	var s := {"claims": [q], "gate": 0, "walls": {}, "harm": {}, "members": {"owner": {"rank": "leader"}}}
	ow.wards = [s]
	var mid := "%d,%d,1" % [q[0] * 5, q[1] * 5 + 2]
	if "--ward-shot" in OS.get_cmdline_user_args():
		await _shot(q)
		return
	var r := _go(q, -10.0, -1.0, 6.0)
	_tell("on_foot", r[0] < -0.5 and r[0] > -1.5, "x=%.2f" % r[0])
	var n: int = ow.mover.ward_count
	r = _go(q, -RUN_UP, RUN_UP - 7.0, 6.0)
	_tell("jump", r[0] < -0.5 and r[1] > 8.0, "x=%.2f height=%.1f" % [r[0], r[1]])
	_tell("seen", ow.mover.ward_count > n and not Run.captions.filter(func(c): return "ward" in String(c)).is_empty(), "times=%d" % (ow.mover.ward_count - n))
	ow.mover._relocate(Vector3(q[0] * SIZE - 0.8, 0, q[1] * SIZE + 10.0), "test")
	await bots._ar_ready(ow.hero_pos)
	var f: Variant = ow.mover.find_free(ow.hero_pos, 1.0)
	_tell("no_slip", f != null and not Ward.inside(s, Vector2(f.x, f.z)), "to=%s" % f)
	_bare()
	s.walls["%d,%d,1" % [q[0] * 5, q[1] * 5 + 1]] = [1, 0, 0]
	s.walls[mid] = [1, 1, 300]
	r = _go(q, -10.0, 5.0, 6.0)
	_tell("last_sliver", r[0] < -0.5, "x=%.2f" % r[0])
	s.walls[mid] = [1, 0, 0]
	r = _go(q, -10.0, -1.0, 6.0)
	_tell("breach", r[0] >= 6.0, "x=%.2f" % r[0])
	r = _go(q, 6.0, 7.0, SIZE + 4.0)
	_tell("out", r[0] >= SIZE + 4.0, "x=%.2f" % r[0])
	s.walls = {}
	s.harm = {"edge|%s" % mid.replace(",", "|"): ["stone", 0, 0]}
	r = _go(q, -10.0, -1.0, 6.0)
	_tell("own_wall_down", r[0] >= 6.0, "x=%.2f" % r[0])
	s.harm = {"post": ["standard", 0, 0]}
	r = _go(q, -RUN_UP, RUN_UP - 7.0, 6.0)
	_tell("post_down", r[0] >= 6.0, "x=%.2f" % r[0])
	s.harm = {"post": ["standard", 1, 200]}
	r = _go(q, -10.0, 5.0, 6.0)
	_tell("post_up", r[0] < -0.5, "x=%.2f" % r[0])
	s.members["stranger"] = {"rank": "member"}
	r = _go(q, -10.0, -1.0, 6.0)
	_tell("member", r[0] >= 6.0, "x=%.2f" % r[0])
	# Only the first square has walls, and a long way in one go is judged as well as a short one.
	s.claims = [[0, 0], [1, 0]]
	var a := Vector2(-3, 10)
	_tell("home_square", Ward.bars(s, "x", a, Vector2(10, 10)) == "0,2,1" and Ward.bars(s, "x", Vector2(23, 10), Vector2(10, 10)) == "5,2,1"
		and Ward.bars(s, "x", Vector2(43, 10), Vector2(30, 10)) == "" and Ward.bars(s, "x", a, Vector2(-1, 10)) == "" and Ward.bars({}, "x", a, Vector2(10, 10)) == "")
	print("WARD done")


func _shot(q: Array) -> void:
	_go(q, -10.0, -1.0, 6.0)
	print("WARD shot")
	var y: float = ow.hero_pos.y
	while true:
		if ow.mover.ward_count % 40 == 0:
			Ward.answer(ow, "%d,%d,1" % [q[0] * 5, q[1] * 5 + 2], y + 0.4)
		ow.mover.ward_count += 1
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = ow.hero_pos + Vector3(-4.5, 2.6, 3.4)
		ow.cam.look_at(ow.hero_pos + Vector3(1.5, 1.4, 0))
		await bots._ar_frame()

extends "res://scripts/play_doings_bot.gd"
## ---- The people on the roads (game/land/play_travel.gd, traveller.gd; docs/TRAVEL.md): `--autoplay=gather --delf-test --play=travel
## --live=travel`. Each is where the clock says and on a clear road all the way; is gone at the wrong hour; is helped wrongly, then
## rightly, with the real movement; pays once and knows the hero after. `--play-only=hat` does one. `--play-shot=hat` holds a picture of
## one at work (`hat,0.3,x,y,z` the hour and the camera, from them: x to their right, z behind).

const HOUR := {"night": 0.75}


func run() -> void:
	while ow.play == null or not ow.play.parts.has("travel"):
		await ow.get_tree().process_frame
	d = ow.play.parts.travel
	seed(44)
	Run.data.erase("travel")
	Run.data.tutorial_done = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-shot="):
			await _shot(a.trim_prefix("--play-shot=").split(","))
			return
	var gold := int(Run.data.gold)
	for id: String in d.WHO:
		if _only(id):
			await _one(id)
	var sum := 0
	for id: String in d.WHO:
		sum += int(d.WHO[id][2]) if _only(id) else 0
	if _only("sum"):
		sum += d.ALL
	_ok("sum", int(Run.data.gold) - gold == sum and (Run.data.travel.has("paid") or not _only("sum")), "%d of %d" % [int(Run.data.gold) - gold, sum])
	await ow.get_tree().create_timer(1.0, true, false, true).timeout
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


func _only(id: String) -> bool:
	return super(id) if id != "sum" else not " ".join(OS.get_cmdline_user_args()).contains("--play-only=")


func _man() -> Node3D:
	return d.node


## They are met half way along their road, at their hour.
func _meet(id: String, s := -1.0) -> void:
	ow.sky._day = HOUR.get(id, 0.3)
	if s < 0.0:
		s = d.length(id) * 0.4
	var on: Array = d.along(id, s)
	await _go(on[0] - on[1] * 3.0)
	_no_foes()
	d.meet(id, s, 1.0)
	_put(on[0] - on[1] * 2.6, on[0])
	await _frames(10)
	_no_foes()


func _one(id: String) -> void:
	# The way is clear: every two metres of it.
	var bad := ""
	var k: float = d.length(id)
	var s := 0.0
	while s < k:
		var p: Vector2 = d.along(id, s)[0]
		await _go(p)
		for i in 200:
			if ow.mover.chunks_ready(Vector3(p.x, 0, p.y)):
				break
			await bots._ar_frame()
		for i in 5:
			if not ow.mover.chunks_ready(Vector3(p.x, 0, p.y)):
				break
			if Land.is_water(p.x, p.y) or not ow.mover.is_free(Vector3(p.x, 0, p.y)):
				bad += " %d,%d" % [p.x, p.y]
			s += 2.0
			p = d.along(id, minf(s, k))[0]
			if s >= k:
				break
	_ok(id + "_way", bad == "" and k > 60.0, bad)
	# Made where the clock has them, gone at the wrong hour.
	d.drop()
	ow.sky._day = HOUR.get(id, 0.3)
	var c: Array = d.by_clock(id, ow.sky._day)
	await _go(d.along(id, c[0])[0] + Vector2(0, 14))
	_no_foes()
	d._look = 0.0
	d.frame(DT)
	_ok(id + "_met", d.who == id and d.ents.size() == 1 and _man().at.distance_to(d.along(id, c[0])[0]) < 0.5)
	await _frames(20)
	_ok(id + "_told", str(Run.captions).contains(str(_man().SAID[id][2]).left(30)))
	d.drop()
	ow.sky._day = 0.3 if id == "night" else 0.8
	d._look = 0.0
	d.frame(DT)
	_ok(id + "_hours", d.node == null)
	# Wrong, then right.
	for right: bool in [false, true]:
		await _meet(id)
		Run.captions.clear()
		var gold := int(Run.data.gold)
		d.ents[0].use.call()
		_ok("%s_asked%d" % [id, int(right)], _man().busy)
		await call("_do_" + id, right)
		var m := _man()
		if right:
			_ok(id + "_right", m.done() and not m.busy and int(Run.data.gold) - gold >= int(d.WHO[id][2]) and m.carry == null and m.loose == null, str(Run.captions).right(90))
		else:
			_ok(id + "_wrong", not m.done() and not m.busy and int(Run.data.gold) == gold, str(Run.captions).right(90))
	# Once only, and after the save has been read again.
	Run.data.travel = JSON.parse_string(JSON.stringify(Run.data.travel))
	await _meet(id)
	var was := int(Run.data.gold)
	d.ents[0].use.call()
	_ok(id + "_after", d.ents[0].verb == "TALK" and not _man().busy and int(Run.data.gold) == was and _man().SAID[id][5] == Run.captions[-1])
	d.drop()


func _v3(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _do_stack(right: bool) -> void:
	if not right:
		await _frames(1700, Vector2.ZERO, func() -> bool: return not _man().busy)
		return
	for i in 60:
		if not _man().busy:
			return
		var m := _man()
		if m.loose != null:
			await _walk(_v3(m.loose.position), 0.9, 0.5, 200, func() -> bool: return m.loose == null)
		elif m.carry != null:
			await _walk(m.at, 0.9, 1.0, 40)
		else:
			await _walk(m.at - d.along("stack", m.s)[1] * m.way * 2.5, 0.5, 0.6, 30)
			await _frames(20)


func _do_slow(right: bool) -> void:
	var m := _man()
	if not right:
		await _walk(m.at + d.along("slow", m.s)[1] * m.way * 6.0, 0.9, 0.5, 300)
		await _frames(200, Vector2.ZERO, func() -> bool: return not m.busy)
		return
	for i in 60:
		if not m.busy:
			return
		await _walk(m.at - d.along("slow", m.s)[1] * m.way * 2.0, 0.3, 0.7, 30)
		await _frames(30)


func _do_lost(right: bool) -> void:
	var m := _man()
	for i in 4:
		if not m.busy:
			return
		var v: Vector2 = d.along("lost", m.s)[1] * (1.0 if m.to_end == right else -1.0)
		ow.hero_yaw = atan2(-v.x, -v.y)
		d.ents[0].use.call()
		await _frames(5)


func _do_hat(right: bool) -> void:
	var m := _man()
	if not right:
		await _walk(m.at + Vector2(-50, 0), 1.0, 1.0, 900, func() -> bool: return not m.busy)
		if m.busy:
			_put(m.at + Vector2(-50, 0))
			await _frames(3)
		return
	for i in 120:
		if m.loose == null or not m.busy:
			break
		await _walk(m._land, 1.0, 0.5, 30, func() -> bool: return m.loose == null)
	await _walk(m.at, 1.0, 1.5, 900, func() -> bool: return not m.busy)
	await _frames(2)


func _do_post(right: bool) -> void:
	var m := _man()
	if not right:
		await _frames(1500, Vector2.ZERO, func() -> bool: return not m.busy)
		return
	var s: float = m.s
	while m.busy and s < d.length("post"):
		s = minf(s + 12.0, d.length("post"))
		await _walk(d.along("post", s)[0], 4.0, 1.5, 400, func() -> bool: return not m.busy)
	await _frames(3)


func _do_night(right: bool) -> void:
	var m := _man()
	if not right:
		await _walk(m.at + d.along("night", m.s)[1] * 12.0, 4.0, 0.5, 300, func() -> bool: return not m.busy)
		return
	for i in 200:
		if not m.busy:
			return
		await _walk(m.at - d.along("night", m.s)[1] * m.way * 2.0, 0.4, 0.8, 30)
		await _frames(10)


func _shot(a: PackedStringArray) -> void:
	var id := a[0]
	await _meet(id)
	var day := float(a[1])
	ow.sky._day = day
	var m := _man()
	m._stay = 9999.0
	RenderingServer.render_loop_enabled = false
	for i in 900:  # their clothes come late
		if i % 20 == 0:
			_no_foes()
		await bots._ar_frame()
	RenderingServer.render_loop_enabled = true
	m._stay = 0.0
	if id != "hat":
		d.ents[0].use.call()
	await _frames({"stack": 330, "hat": 30, "post": 20}.get(id, 60))
	ow.hud.visible = false
	var k := 0
	while true:
		ow.sky._day = day
		_no_foes()
		ow.mover._cam_done = true
		ow.cam.position = m.fig.position + Basis(Vector3.UP, m.fig.rotation.y) * Vector3(float(a[2]), float(a[3]), float(a[4]))
		ow.cam.look_at(m.fig.position + Vector3(0, 1.1, 0))
		ow.cam.fov = 58.0
		await bots._ar_frame()
		k += 1
		if k == 4:
			print("PICTURE ready")

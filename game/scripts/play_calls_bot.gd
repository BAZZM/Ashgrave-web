extends "res://scripts/play_doings_bot.gd"
## ---- What is heard from where it is (game/land/play_calls.gd; docs/CALLS.md): `--autoplay=gather --delf-test --play=calls --live=calls,birds`.
## Each kind calls to a hero in earshot, from its own spot, and not to one out of it; an axe is quiet at night, a den once it is found.


func run() -> void:
	while ow.play == null or not ow.play.parts.has("calls"):
		await ow.get_tree().process_frame
	d = ow.play.parts.calls
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-shot="):
			await _shot(a.trim_prefix("--play-shot=").split(","))
	Run.data.tutorial_done = true
	Run.data.erase("hidden")
	_ok("on", d.on and d._all.size() > 40, "%d sources" % d._all.size())
	ow.sky._day = 0.3
	for kind: String in d.CALLS:
		var c: Array = d.CALLS[kind]
		var of: Array = d._all.filter(func(s: Dictionary) -> bool: return s.kind == kind)
		if of.is_empty():
			_ok(kind, false, "there is none")
			continue
		var s: Dictionary = of[0]
		await _stand(s, minf(c[4] * 0.5, 14.0))
		var in_reach: bool = s in d.near
		var end := Time.get_ticks_msec() + 8000
		while (Sfx._streams.get(c[0], []) as Array).is_empty() and Time.get_ticks_msec() < end:
			await ow.get_tree().process_frame  # it is on its way from the site
		s.next = d._t
		var was: int = s.n
		await _frames(4)
		_ok(kind + "_calls", in_reach and s.n == was + 1, "%s %d" % [in_reach, s.n - was])
		var on_: AudioStreamPlayer3D = d.last
		_ok(kind + "_from", on_ != null and on_.stream != null and on_.position == s.at and on_.max_distance == c[4])
		_ok(kind + "_again", s.next - d._t > c[5] - 0.3, "%.1f s" % (s.next - d._t))
		if kind == "lodge":
			ow.sky._day = 0.75
			await _listen()
			_ok("lodge_night", s not in d.near)
			ow.sky._day = 0.3
		elif kind == "den":
			Run.data["hidden"] = {"in": [s.id]}
			await _listen()
			_ok("den_found", s not in d.near)
			Run.data.erase("hidden")
		await _stand(s, c[4] + 6.0)
		_ok(kind + "_far", s not in d.near)
		for p: AudioStreamPlayer3D in d.Far._out:
			p.stop()
	_ok("players", d.Far._out.size() <= d.Far.PLAYERS, str(d.Far._out.size()))
	await _birds()
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


## The birds (play_birds.gd): there ahead of a hero who walks, near only to one who is quiet, all up at a run, and gone. None in a town.
func _birds() -> void:
	var b: RefCounted = ow.play.parts.birds
	_ok("birds_town", not b._open(Vector2(0, 30)) and not b._open(Vector2(389, 61)))
	var all := 0
	seed(44)
	for at: Vector2 in [Vector2(60, -100), Vector2(-150, 120), Vector2(90, -170), Vector2(-40, -195), Vector2(500, 290), Vector2(440, 150)]:
		var calls := d
		d = b
		_no_foes()
		_put(at, at + Vector2(0, -10))
		await ow.get_tree().create_timer(1.0).timeout
		b.birds.clear()
		b._t = b._next
		for i in 90:
			await _frames(4, Vector2(0, -1))
			_no_foes()
			if not b.birds.is_empty():
				break
		if not b.birds.is_empty():
			all += 1
			var m := Vector2(b.mid.x, b.mid.z)
			var waits: bool = b.up < 0.0
			_put(m + Vector2(0, 8.5), m)
			await _frames(6)
			waits = waits and b.up < 0.0
			_put(m + Vector2(0, 5.0), m)
			await _frames(3)
			var went: bool = b.up >= 0.0
			await _frames(400)
			_ok("birds_" + Land.biome(at.x, at.y), waits and went and b.birds.is_empty() and not b._mm.visible, "waits=%s went=%s left=%d" % [waits, went, b.birds.size()])
		d = calls
	_ok("birds_found", all >= 3, "%d of 6 places" % all)


func _listen() -> void:
	d._look = 0.0
	await _frames(3)


func _stand(s: Dictionary, far: float) -> void:
	_no_foes()
	var it := Vector2(s.at.x, s.at.z)
	var at := it + Vector2(0, far)
	if not Land.in_bounds(at.x, at.y):
		at.y -= far * 2.0
	_put(at, it)
	await _listen()


## `--play-shot=x,z,up`: a flock there, `up` seconds after it went up (under 0: still on the ground). "PICTURE ready".
func _shot(a: PackedStringArray) -> void:
	var at := Vector2(float(a[0]), float(a[1]))
	d = ow.play.parts.birds
	RenderingServer.render_loop_enabled = false
	_put(at + Vector2(0, 8), at)
	await ow.get_tree().create_timer(4.0).timeout
	d.lay(at)
	if float(a[2]) >= 0.0:
		d.startle(Vector3(at.x, d.mid.y, at.y + 6.0))
		while d.up < float(a[2]):
			d.frame(DT)
	else:
		d.frame(DT)
	RenderingServer.render_loop_enabled = true
	d.on = false
	ow.hud.visible = false
	var k := 0
	while true:
		_no_foes()
		ow.mover._cam_done = true
		ow.cam.position = d.mid + Vector3(1.2, 1.5, 5.0) if float(a[2]) < 0.0 else d.mid + Vector3(1.5, 2.2, 7.5)
		ow.cam.look_at(d.mid + Vector3(0, 0.3 if float(a[2]) < 0.0 else 1.9, -1.0))
		await bots._ar_frame()
		k += 1
		if k == 4:
			print("PICTURE ready")

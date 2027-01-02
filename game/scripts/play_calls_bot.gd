extends "res://scripts/play_doings_bot.gd"
## ---- What is heard from where it is (game/land/play_calls.gd; docs/CALLS.md): `--autoplay=gather --delf-test --play=calls --live=calls`.
## Each kind calls to a hero in earshot, from its own spot, and not to one out of it; an axe is quiet at night, a den once it is found.


func run() -> void:
	while ow.play == null or not ow.play.parts.has("calls"):
		await ow.get_tree().process_frame
	d = ow.play.parts.calls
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
		s.next = d._t
		var was: int = s.n
		await _frames(4)
		_ok(kind + "_calls", in_reach and s.n == was + 1, "%s %d" % [in_reach, s.n - was])
		if not OS.has_feature("web"):
			var said: Array = d._out.filter(func(p: AudioStreamPlayer3D) -> bool: return p.position == s.at and p.max_distance == c[4])
			_ok(kind + "_from", said.size() >= 1 and said[0].stream != null, "%d players" % said.size())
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
		for p: AudioStreamPlayer3D in d._out:
			p.stop()
	_ok("players", d._out.size() <= d.PLAYERS, str(d._out.size()))
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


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

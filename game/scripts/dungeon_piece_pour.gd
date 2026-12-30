extends "res://scripts/dungeon_piece_verb.gd"
## The pass of a noodle kitchen: a counter with a great stockpot at one end, a bamboo spout over it, and a row of bowls.
## The fight's verb is the held guard, let go at the right moment: HOLD and the broth runs into the bowl under the spout,
## LET GO as it comes to the brush line. The window is the duel's parry window for a blow that takes as long as that bowl
## takes to fill. Short of it, the bowl is thin and is tipped back; over it, the broth scalds the hand a little and the
## bowl is poured again. Every bowl poured to its line solves it. The hero stands on the mark (the piece's place) and
## the counter stands before it, toward -z at yaw 0. Data:
##   bowls   [[line, seconds to the line], ...]: where the brush line is (0.3 to 0.9 of the bowl) and how long the broth
##           takes to reach it, so each bowl fills at its own speed ([[0.6, 1.2], [0.8, 1.0], [0.5, 0.8]])
##   slide   metres a second the bowls travel along the counter (0: they stand). A bowl is poured only while it is under
##           the spout, which stays in the middle; one that goes by unpoured comes round again and counts as a miss
##   blind   true: lids on the bowls and steam over them, so the broth is not seen. The broth drips in counts instead
##           (a tick each `tick` seconds, 0.3), and the slip by each bowl has as many strokes as its line is drips
##   dmg     share of full health a scald takes (0.03)
##   tries   scalds until the fact "noise:<id>" is set, once (3; dungeon_piece_sleeper.gd wakes on it)

const W := 4.4
const BACK := -1.25
const TOP := 0.95
const UNDER := 0.42

var _bowls: Array = []
var _n := 0
## The bowl being poured, -1 for none; how full it is; whether broth runs.
var _i := -1
var _fill := 0.0
var _pouring := false
var _on := false
var _was := false
var _rung := false
var _toggle := false
var _plan := ""
var _mute := 0.0
var _word := ""
var _word_t := 0.0
var _noised := false
var _ticks := 0
var _belt := 0.0
var _done := {}
var _mm: MultiMesh
var _broth: MultiMesh
var _spout: Node3D
var _stream: MeshInstance3D
var _solid_at := Vector2.ZERO


func setup(_dungeon, _data: Dictionary) -> void:
	_bowls = data.get("bowls", [[0.6, 1.2], [0.8, 1.0], [0.5, 0.8]])
	_n = _bowls.size()
	var wood: Material = dg.build.mat("wood")
	var z := BACK
	# The counter, its shelf, the pot's stand and the rail the spout hangs from.
	boxes(self, [[Vector3(W, 0.12, 0.95), Vector3(0, TOP - 0.06, z)], [Vector3(W - 0.3, TOP - 0.12, 0.7), Vector3(0, (TOP - 0.12) * 0.5, z)],
		[Vector3(0.12, 2.5, 0.12), Vector3(-W * 0.5 - 0.9, 1.25, z)], [Vector3(0.12, 2.5, 0.12), Vector3(W * 0.5 + 0.1, 1.25, z)],
		[Vector3(W + 1.3, 0.1, 0.1), Vector3(-0.4, 2.45, z)], [Vector3(1.1, 0.5, 1.1), Vector3(-W * 0.5 - 0.9, 0.25, z)]], wood)
	boxes(self, [[Vector3(W + 0.04, 0.05, 0.99), Vector3(0, TOP - 0.13, z)], [Vector3(0.6, 0.04, 0.6), Vector3(0, 0.02, 0), 0.0, 45.0]], dg.build.mat("gold"))
	# The stockpot: dark iron, the broth in it, the fire under it.
	var pot := CylinderMesh.new()
	pot.top_radius = 0.62
	pot.bottom_radius = 0.5
	pot.height = 1.15
	pot.radial_segments = 10
	pot.rings = 0
	dg.build.mesh(pot, self, Vector3(-W * 0.5 - 0.9, 1.08, z), ink())
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 1.0
	disc.radial_segments = 10
	disc.rings = 0
	_broth = MultiMesh.new()
	_broth.transform_format = MultiMesh.TRANSFORM_3D
	_broth.mesh = disc
	_broth.instance_count = _n + 2
	var hot := MultiMeshInstance3D.new()
	hot.multimesh = _broth
	hot.material_override = dg.build.mat("light")
	hot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hot)
	_broth.set_instance_transform(_n, Transform3D(Basis.from_scale(Vector3(0.56, 0.04, 0.56)), Vector3(-W * 0.5 - 0.9, 1.64, z)))
	_broth.set_instance_transform(_n + 1, Transform3D(Basis.from_scale(Vector3(0.4, 0.3, 0.4)), Vector3(-W * 0.5 - 0.9, 0.42, z)))
	# The bowls (and, blind, their lids), one draw.
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.2
	bowl.bottom_radius = 0.1
	bowl.height = 0.2
	bowl.radial_segments = 8
	bowl.rings = 0
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = bowl
	_mm.instance_count = _n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = paper()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# The spout: a length of bamboo from the pot's side, hung from the rail by two cords.
	_spout = Node3D.new()
	add_child(_spout)
	boxes(_spout, [[Vector3(0.9, 0.09, 0.09), Vector3(-0.4, 1.62, z), -9.0], [Vector3(0.02, 0.78, 0.02), Vector3(-0.7, 2.04, z)], [Vector3(0.02, 0.86, 0.02), Vector3(-0.05, 1.98, z)]], red())
	var jet := BoxMesh.new()
	jet.size = Vector3(0.05, 0.5, 0.05)
	_stream = dg.build.mesh(jet, _spout, Vector3(0.03, 1.3, z), dg.build.mat("light"))
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.visible = false
	if _blind():
		for k in _n:
			tally(self, _count(k), Vector3(_home(k), TOP + 0.52, z - 0.36), 0.9)
	var c: Vector3 = transform * Vector3(-0.45, 0, z)
	var side := absf(sin(rotation.y)) > 0.7
	var size := Vector2(1.0, W + 1.6) if side else Vector2(W + 1.6, 1.0)
	dg.plan.solids.append({"id": id, "rect": Rect2(Vector2(c.x, c.z) - size * 0.5, size), "y": position.y, "h": 1.6, "on": true})
	_place()


func _blind() -> bool:
	return bool(data.get("blind", false))


func _slide() -> float:
	return float(data.get("slide", 0.0))


func _tick_s() -> float:
	return float(data.get("tick", 0.3))


## Blind: the drips to bowl k's line.
func _count(k: int) -> int:
	return maxi(1, roundi(float(_bowls[k][1]) / _tick_s()))


func _span(k: int) -> float:
	return _count(k) * _tick_s() if _blind() else float(_bowls[k][1])


func _line(k: int) -> float:
	return clampf(float(_bowls[k][0]), 0.3, 0.9)


func _gap() -> float:
	return minf(1.0, (W - 0.6) / maxf(_n - 1, 1))


## Where bowl k stands along the counter when nothing moves.
func _home(k: int) -> float:
	return (k - (_n - 1) * 0.5) * _gap()


## Where it is now: the belt carries them toward -x and round again.
func _x(k: int) -> float:
	if _slide() <= 0.0:
		return _home(k)
	var loop := maxf(_n * 1.25, W + 1.0)
	return fposmod(_home(k) - _belt + loop * 0.5, loop) - loop * 0.5


## A bowl on the belt can be begun only under the spout; once begun the ladle follows it to the counter's end.
func _under(k: int) -> bool:
	if _slide() <= 0.0:
		return true
	return absf(_x(k)) < (W * 0.5 - 0.15 if _pouring and k == _i else UNDER)


func _place() -> void:
	for k in _n:
		var x := _x(k)
		var off := absf(x) > W * 0.5 - 0.15
		var at := Vector3(x, TOP + 0.1 if not off else -50.0, BACK)
		_mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, at))
		var full: float = _line(k) if _done.has(k) else (_fill if k == _i else 0.0)
		var shown := full > 0.01 and not off and not _blind()
		var r := lerpf(0.1, 0.19, full)
		_broth.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(r, 0.012, r)), at + Vector3(0, -0.09 + 0.18 * full, 0)) if shown else Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	if _slide() <= 0.0:
		_spout.position.x = lerpf(_spout.position.x, _home(clampi(_next(), 0, _n - 1)), 0.2)
	elif _pouring and _i >= 0:
		_spout.position.x = _x(_i)
	else:
		_spout.position.x = lerpf(_spout.position.x, 0.0, 0.2)


## The first bowl not yet poured, _n when all are.
func _next() -> int:
	for k in _n:
		if not _done.has(k):
			return k
	return _n


func near_prompt() -> String:
	return "" if solved() or dg.grabbed() == self else "LADLE"


func reach() -> float:
	return 1.5


func interact() -> void:
	if solved():
		return
	begin_clock()
	dg.grab(self)
	over_on(true)
	_i = -1
	_pouring = false
	_toggle = false
	_was = _held()
	var how := "HOLD" if Look.touch() else "HOLD SPACE"
	if _blind():
		dg.ui.help(id, "%s TO POUR. COUNT THE DRIPS: THE SLIP SAYS HOW MANY" % how)
	elif _slide() > 0.0:
		dg.ui.help(id, "%s AS A BOWL COMES UNDER THE SPOUT. LET GO AT ITS LINE" % how)
	else:
		dg.ui.help(id, "%s TO POUR. LET GO AT THE BRUSH LINE" % how)


func _held() -> bool:
	if dg.bot != null:
		return _toggle
	return Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_ENTER) or dg.ui._touch != -1 \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)


## A person holds; the robot presses once to begin and once to let go.
func on_mash() -> void:
	if dg.bot != null and _mute <= 0.0:
		_toggle = not _toggle


func on_swipe(_letter: String) -> void:
	pass


func tick(delta: float) -> void:
	_word_t -= delta
	_mute -= delta
	if solved():
		return
	if _slide() > 0.0 and (dg.room == room or dg.grabbed() == self):
		_belt += _slide() * delta
		_place()
	if dg.grabbed() != self:
		if _i != -1 or _pouring:
			_let_go()
		return
	face(to_global(Vector3(0, 1.0, BACK)), delta)
	var held := _held() and _mute <= 0.0
	if not _pouring:
		# A new press, with a bowl to pour into.
		var k := _target()
		if held and not _was and k >= 0:
			_begin(k)
		_was = held
		if _slide() <= 0.0:
			_place()
		return
	_was = held
	var rate := _line(_i) / _span(_i)
	var before := _fill
	_fill += rate * delta
	var left := (_line(_i) - _fill) / rate
	var w := windows(_span(_i))
	if not _rung and left <= float(w[0]):
		_rung = true
		if not _blind():
			ting()
	if _blind():
		var n := int((_fill / rate + 0.001) / _tick_s())
		if n > _ticks:
			_ticks = n
			dg.sfx.play("tell", -5.0, 0.0, 1.5 if n < _count(_i) else 1.9)
	else:
		dg.ui.bar(id, _fill, {"lo": _line(_i) - float(w[0]) * rate, "hi": _line(_i) + float(w[0]) * rate * 0.4, "label": "POUR"})
	_place()
	if not held:
		_grade(left, w)
	elif _fill >= 1.0 or not _under(_i) or (before < 1.0 and left < -float(w[0]) * 0.4 - 0.5):
		_spill("over" if _under(_i) else "gone")


## The bowl a press would pour into: the next one standing, or the one under the spout.
func _target() -> int:
	if _slide() <= 0.0:
		return _next() if _next() < _n else -1
	for k in _n:
		if not _done.has(k) and absf(_x(k)) < UNDER * 0.6:
			return k
	return -1


func _begin(k: int) -> void:
	_i = k
	_fill = 0.0
	_ticks = 0
	_rung = false
	_pouring = true
	_plan = ["over", "short", "over"][slips % 3] if dg.bot != null and slip() else ""
	_stream.visible = true
	if _slide() > 0.0:
		_spout.position.x = 0.0
	dg.hero.play(&"block")
	dg.sfx.play("splash" if _has("splash") else "block", -16.0, 0.05, 1.5)


func _has(n: String) -> bool:
	return Sfx._streams.has(n) and not (Sfx._streams[n] as Array).is_empty()


## Let go with `left` seconds to the line (under 0: past it).
func _grade(left: float, w: Array) -> void:
	answers.append(roundi(left * 1000.0))
	if left > float(w[0]):
		log_line("short", {"bowl": _i})
		_stop()
		_say("THIN. AGAIN")
		dg.sfx.play("block", -12.0, 0.05, 0.7)
		return
	if left < -float(w[0]) * 0.4:
		_spill("over")
		return
	var perfect := absf(left) <= float(w[1])
	_done[_i] = true
	_say("TO THE LINE" if perfect else "SERVED")
	dg.sfx.layer("L3" if perfect else "L6")
	if perfect:
		dg.hero.flash(Color(1.0, 0.82, 0.35))
	log_line("bowl", {"bowl": _i, "grade": "perfect" if perfect else "ok"})
	_stop()
	if _next() >= _n:
		log_line("solved", {"bowls": _n, "slide": _slide(), "blind": _blind()})
		_let_go()
		Sfx.ui("bell")
		solve()


## Over the line, or the bowl went by: a scald, and that bowl again.
func _spill(why: String) -> void:
	wrong()
	_say("SCALDED" if why == "over" else "IT WENT BY")
	if why == "over":
		dg.hurt(float(data.get("dmg", 0.03)))
		dg.hero.play(&"hit", 1, 0.15)
		dg.sfx.layer("L6")
	log_line("spilt", {"why": why, "bowl": _i})
	store()
	if not _noised and tries >= int(data.get("tries", 3)):
		_noised = true
		dg.set_fact("noise:" + id)
	_mute = 0.5
	_toggle = false
	_stop()


func _stop() -> void:
	_pouring = false
	_fill = 0.0
	_i = -1
	_plan = ""
	_toggle = false
	_stream.visible = false
	dg.ui._bars.erase(id)
	if dg.hero != null:
		dg.hero.play(&"idle")
	_place()


func _say(word: String) -> void:
	_word = word
	_word_t = float(Tune.READ.grade_time)


func _let_go() -> void:
	if _pouring:
		_stop()
	_i = -1
	over_on(false)
	dg.ui.clear(id)
	if dg.grabbed() == self:
		dg.release(self)


func on_cancel() -> void:
	_let_go()


func draw_over(ci: Control, s: Vector2) -> void:
	if _blind() and _pouring and not dg.cam.is_position_behind(to_global(Vector3(_x(_i), TOP + 0.3, BACK))):
		# The drips counted, since the bowl cannot be seen: a stroke for each so far, and the slip's number beside them.
		var c: Vector2 = dg.cam.unproject_position(to_global(Vector3(_x(_i), TOP + 0.3, BACK)))
		c.y = clampf(c.y - 120.0, 150.0, s.y - 260.0)
		for k in _count(_i):
			var p := c + Vector2((k - (_count(_i) - 1) * 0.5) * 26.0, 0)
			Read.brush(ci, p + Vector2(4, -20), p + Vector2(-4, 20), 9.0, Color(Read.BONE, 0.95) if k < _ticks else Color(Read.INK, 0.4), 0.0)
	if _word_t > 0.0 and not dg.cam.is_position_behind(dg.hero_pos):
		var at: Vector2 = dg.cam.unproject_position(dg.hero_pos + Vector3(0, 2.3, 0))
		ci.call(&"words", _word, at, 24, Color(Read.BONE, clampf(_word_t * 3.0, 0.0, 1.0)))


func save_state() -> Variant:
	return {"tries": tries, "noised": _noised}


func load_state(state: Variant) -> void:
	tries = int((state as Dictionary).get("tries", 0))
	_noised = bool((state as Dictionary).get("noised", false))


func bot_hint() -> Dictionary:
	if solved():
		return {}
	if dg.grabbed() != self:
		return {"do": "use"}
	if _mute > 0.0:
		return {"do": "wait"}
	if not _pouring:
		return {"do": "mash"} if _target() >= 0 and not _toggle else {"do": "wait"}
	if not _toggle:
		return {"do": "wait"}
	var rate := _line(_i) / _span(_i)
	var left := (_line(_i) - _fill) / rate
	var w := windows(_span(_i))
	match _plan:
		"over":
			return {"do": "wait"}
		"short":
			return {"do": "mash", "in": left - float(w[0]) - 0.25}
	return {"do": "mash", "in": left - float(w[1]) * 0.4}

extends "res://scripts/dungeon_piece_verb.gd"
## War drums: a ring of four drums round a mark on the floor, one to each side of the hero who stands on it (left, right,
## the great drum hung ahead for U, the low one at its foot for D). Taken up, they beat a phrase at the hero: each beat is
## a tell from its side, met with that swipe inside the parry window, as a blow is met. A whole phrase met in a row solves
## it. A beat missed, met early or met from the wrong side lands (a little hurt), and the phrase begins again.
## Stand it with its face to -z at yaw 0: the hero on the mark looks at the great drum. Data:
##   phrase    the beats, 3 to 8 of L R U D
##   beat      seconds from one beat to the next (0.9): the tell's whole length, so the window is the duel's for that windup
##   bars      times the phrase must be met in a row (1)
##   tempo_up  share each bar after the first is quicker than the one before (0)
##   echo      true: call and answer. The drums play the phrase through first, each beat shown, and nothing is asked; then
##             they go quiet and the same beats come with no side shown: it is given back in time, from memory
##   shown     false: the phrase is not written on the HUD (plain drums only; the tells still show each side)
##   dmg       share of full health a beat that lands takes (0.04)
##   tries     misses until the fact "noise:<id>" is set, once (3; dungeon_piece_sleeper.gd wakes on it)

const SIDES := {"L": Vector3(-2.3, 1.05, -0.4), "R": Vector3(2.3, 1.05, -0.4), "U": Vector3(0, 2.7, -2.7), "D": Vector3(0, 0.75, -2.3)}
const LAND := 0.3

var _phrase := ""
## "" (nobody on the mark), "call" (the drums play it through), "answer".
var _mode := ""
var _i := 0
var _bar := 0
var _left := 0.0
var _span := 0.9
var _win := 0.0
var _perf := 0.0
var _rung := false
var _rest := 0.0
var _mute := 0.0
var _skins := {}
var _glow := {}
var _plan := ""
var _noised := false
var _word := ""
var _word_t := 0.0
## The four drum bodies, and where each stands; `_away`: the ones not drawn just now (_clear_view).
var _bodies: MultiMesh
var _stood := {}
var _away := {}


func setup(_dungeon, _data: Dictionary) -> void:
	_phrase = str(data.get("phrase", "LRU"))
	var wood: Material = dg.build.mat("wood")
	var body := CylinderMesh.new()
	body.top_radius = 0.5
	body.bottom_radius = 0.42
	body.height = 1.0
	body.radial_segments = 12
	body.rings = 0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = body
	mm.instance_count = 4
	var skin := CylinderMesh.new()
	skin.top_radius = 0.46
	skin.bottom_radius = 0.46
	skin.height = 0.05
	skin.radial_segments = 12
	skin.rings = 0
	var n := 0
	for s: String in SIDES:
		var at: Vector3 = SIDES[s]
		# A drum's skin faces the mark: the side ones lean in, the great drum hangs on its side, the low one looks up.
		var b := _basis(s)
		var k := 1.5 if s == "U" else 1.0
		mm.set_instance_transform(n, Transform3D(b.scaled(Vector3(k, 1, k)), at))
		_stood[s] = [n, Transform3D(b.scaled(Vector3(k, 1, k)), at)]
		_away[s] = false
		n += 1
		var mi: MeshInstance3D = dg.build.mesh(skin, self, at + b.y * 0.52, paper())
		mi.basis = b.scaled(Vector3(k, 1, k))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_skins[s] = mi
		_glow[s] = 0.0
	var mi2 := MultiMeshInstance3D.new()
	mi2.multimesh = mm
	_bodies = mm
	mi2.material_override = wood
	add_child(mi2)
	# The stands, the great drum's frame, and brass bands.
	boxes(self, [[Vector3(0.12, 1.0, 0.12), Vector3(-2.3, 0.3, -0.4)], [Vector3(0.12, 1.0, 0.12), Vector3(2.3, 0.3, -0.4)],
		[Vector3(0.9, 0.08, 0.9), Vector3(-2.3, 0.04, -0.4)], [Vector3(0.9, 0.08, 0.9), Vector3(2.3, 0.04, -0.4)],
		[Vector3(0.2, 4.0, 0.2), Vector3(-1.15, 2.0, -3.0)], [Vector3(0.2, 4.0, 0.2), Vector3(1.15, 2.0, -3.0)],
		[Vector3(3.1, 0.22, 0.26), Vector3(0, 4.0, -3.0)], [Vector3(2.7, 0.14, 0.2), Vector3(0, 1.25, -3.0)],
		[Vector3(1.2, 0.3, 0.9), Vector3(0, 0.15, -2.3)]], ink())
	boxes(self, [[Vector3(1.05, 0.05, 1.05), Vector3(0, 0.025, 0)], [Vector3(0.5, 0.06, 0.5), Vector3(0, 0.035, 0), 0.0, 45.0],
		[Vector3(3.3, 0.08, 0.1), Vector3(0, 4.16, -3.0)]], dg.build.mat("gold"))
	for r: Array in [[-2.3, -0.4, 1.0, 1.0], [2.3, -0.4, 1.0, 1.0], [0.0, -2.8, 2.6, 1.3]]:
		var c: Vector3 = transform * Vector3(r[0], 0, r[1])
		var side := absf(sin(rotation.y)) > 0.7
		var size := Vector2(r[3], r[2]) if side else Vector2(r[2], r[3])
		dg.plan.solids.append({"id": "%s_%d" % [id, dg.plan.solids.size()], "rect": Rect2(Vector2(c.x, c.z) - size * 0.5, size), "y": position.y, "h": 2.4, "on": true})


func _basis(s: String) -> Basis:
	match s:
		"L":
			return Basis(Vector3.BACK, deg_to_rad(-28.0))
		"R":
			return Basis(Vector3.BACK, deg_to_rad(28.0))
		"U":
			return Basis(Vector3.RIGHT, deg_to_rad(90.0))
	return Basis(Vector3.RIGHT, deg_to_rad(24.0))


func _beat() -> float:
	return float(data.get("beat", 0.9)) * pow(1.0 - float(data.get("tempo_up", 0.0)), _bar)


func _bars() -> int:
	return int(data.get("bars", 1))


func _echo() -> bool:
	return bool(data.get("echo", false))


func near_prompt() -> String:
	if solved():
		# A drum that called once will call again for whoever asks: a door further on may want its phrase.
		return "LISTEN" if _echo() and _mode == "" else ""
	return "" if _mode != "" else "DRUM"


func reach() -> float:
	return 1.6


func interact() -> void:
	if solved():
		if _echo() and _mode == "":
			_mode = "again"
			_i = 0
			_left = _beat()
		return
	begin_clock()
	_bar = 0
	dg.grab(self)
	over_on(true)
	_begin("call" if _echo() else "answer", 1.0)
	dg.ui.help(id, ("LISTEN. THEN GIVE IT BACK IN TIME" if _echo() else "MEET EACH BEAT FROM ITS SIDE, AS A BLOW") + (": SWIPE" if Look.touch() else ": ARROWS OR DRAG"))


## The phrase from its first beat, after `rest` beats of quiet.
func _begin(mode: String, rest: float) -> void:
	_mode = mode
	_i = 0
	_left = 0.0
	_rest = _beat() * rest
	_paint()


func _paint() -> void:
	if dg.grabbed() != self:
		return
	if _echo():
		dg.ui.strokes(id, _phrase.substr(0, _i) if _i > 0 else [], _i if _mode == "answer" else 0)
	elif data.get("shown", true):
		dg.ui.strokes(id, _phrase, _i)


## A drum that stands between the camera and the hero is not drawn, like the hall's walls and posts (the play-test of
## 24 Dec: the near drum hid the hero until E was pressed). Its stand stays, so the place is still read. On the mark the
## camera frames the drums itself and all four show.
func _clear_view() -> void:
	if dg.cam == null:
		return
	var eye: Vector3 = dg.cam.global_position
	var to: Vector3 = dg.hero_pos + Vector3.UP * 1.2
	var line := to - eye
	var flat := Vector2(line.x, line.z)
	for s: String in _stood:
		var hide := false
		if dg.grabbed() != self and flat.length() > 0.5:
			# Over the line from the eye to the hero's chest, seen from above, and tall enough there to reach it.
			var c: Vector3 = global_transform * (_stood[s][1] as Transform3D).origin
			var along := (Vector2(c.x, c.z) - Vector2(eye.x, eye.z)).dot(flat) / flat.length_squared()
			var on := eye + line * along
			hide = along > 0.05 and along < 0.97 and Vector2(on.x - c.x, on.z - c.z).length() < (1.1 if s == "U" else 0.8) and absf(on.y - c.y) < 0.95
		if hide == _away[s]:
			continue
		_away[s] = hide
		var tr: Transform3D = _stood[s][1]
		_bodies.set_instance_transform(int(_stood[s][0]), tr if not hide else Transform3D(tr.basis.scaled(Vector3.ONE * 0.001), tr.origin - Vector3.UP * 50.0))
		(_skins[s] as MeshInstance3D).visible = not hide


func tick(delta: float) -> void:
	_word_t -= delta
	_mute -= delta
	_clear_view()
	for s: String in _glow:
		if _glow[s] > 0.0:
			_glow[s] = maxf(_glow[s] - delta * 4.0, 0.0)
			if _glow[s] <= 0.0:
				(_skins[s] as MeshInstance3D).material_override = paper()
	if _mode == "again":
		_left -= delta
		if _left <= 0.0:
			_left = _beat()
			_light(_phrase[_i], 1.0)
			_sound(_phrase[_i], true)
			_i += 1
			if _i >= _phrase.length():
				_mode = ""
		return
	if _mode == "" or solved():
		return
	if dg.grabbed() != self:
		_let_go()
		return
	face(to_global(SIDES.U * Vector3(1, 0, 1)), delta)
	if _left <= 0.0:
		_rest -= delta
		if _rest <= 0.0:
			_tell()
		return
	_left -= delta
	if _mode == "answer" and not _rung and _left <= _win:
		_rung = true
		ting()
	if _echo() and _mode == "answer":
		dg.ui.bar(id, 1.0 - _left / _span, {"lo": 1.0 - _win / _span, "hi": 1.0, "label": "GIVE IT BACK"})
	if _left <= 0.0:
		if _mode == "call":
			_sound(_phrase[_i], true)
			_step()
		else:
			_miss("late")


## The next beat is raised: its drum lights (in an answer from memory, all of them do).
func _tell() -> void:
	_span = _beat()
	_left = _span
	var w := windows(_span)
	_win = w[0]
	_perf = w[1]
	_rung = false
	if dg.bot != null and _mode == "answer" and _i == 0 and _plan == "":
		_plan = ["wrong", "miss", "early"][slips % 3] if slip() else ""
	var blind := _echo() and _mode == "answer"
	for s: String in SIDES:
		if blind or s == _phrase[_i]:
			_light(s, 0.5 if blind else 1.0)
	if not blind:
		dg.sfx.play("tell", -8.0, 0.02, 1.2)


func _light(s: String, k: float) -> void:
	_glow[s] = k
	(_skins[s] as MeshInstance3D).material_override = dg.build.mat("light")


## The hall's drum (tools/audio/hall_sfx.py `taiko`, `drum_rim`), made known to Sfx under its name once a run, as
## dungeon.gd does for the halls' other sounds. False when the file is not in the pack: then a heavy landing stands in.
static func drum_sound(n := "taiko") -> bool:
	if not Sfx._streams.has(n):
		var st := AudioStreamOggVorbis.load_from_file("res://halls/sfx/%s.ogg" % n) if FileAccess.file_exists("res://halls/sfx/%s.ogg" % n) else null
		Sfx._streams[n] = [st] if st != null else []
	return not (Sfx._streams[n] as Array).is_empty()


func _sound(s: String, loud: bool) -> void:
	var pitch: float = {"U": 0.78, "D": 0.9, "L": 1.06, "R": 1.24}[s]
	if drum_sound():
		dg.sfx.play("taiko", -2.0 if loud else -8.0, 0.015, pitch)
	else:
		dg.sfx.play("land_heavy", -3.0 if loud else -9.0, 0.02, pitch)


## A beat is over, met or (in the call) only heard.
func _step() -> void:
	_left = 0.0
	_rest = 0.0
	_i += 1
	dg.ui._bars.erase(id)
	if _i < _phrase.length():
		_paint()
		return
	if _mode == "call":
		_begin("answer", 1.0)
		return
	_bar += 1
	if _bar < _bars():
		_say("AGAIN, QUICKER" if float(data.get("tempo_up", 0.0)) > 0.0 else "AGAIN")
		_begin("call" if _echo() else "answer", 1.0)
		return
	log_line("solved", {"phrase": _phrase, "beat": data.get("beat", 0.9), "bars": _bars(), "echo": _echo()})
	_plan = ""
	_let_go()
	for s: String in SIDES:
		_light(s, 2.0)
	Sfx.ui("bell")
	solve()


func _say(word: String) -> void:
	_word = word
	_word_t = float(Tune.READ.grade_time)


func on_swipe(letter: String) -> void:
	if _mode != "answer" or _mute > 0.0:
		return
	if _left <= 0.0:
		return
	if _left > _win:
		answers.append(roundi(_left * 1000.0))
		_miss("early", letter)
		return
	if letter != _phrase[_i]:
		_miss("wrong", letter)
		return
	answers.append(roundi(_left * 1000.0))
	var perfect := _left <= _perf
	_say("PERFECT" if perfect else "MET")
	dg.hero.play(&"parry", 1)
	if Look.cel():
		Fx.parry(dg, hero_clash(), perfect)
	_sound(letter, true)
	_light(letter, 1.5)
	if perfect:
		slow(float(Tune.B1.perfect_slow), float(Tune.B1.perfect_slow_time) * 0.5)
	_step()


## The beat lands: the phrase begins again from the first bar.
func _miss(why: String, letter := "") -> void:
	wrong()
	_say({"late": "NOT MET", "early": "TOO EARLY", "wrong": "WRONG SIDE"}[why])
	if drum_sound("drum_rim"):
		dg.sfx.play("drum_rim", -4.0, 0.03)
	_sound(_phrase[_i], true)
	if letter != "":
		dg.hero.play(&"slash", SWING[letter], 0.14)
	dg.hurt(float(data.get("dmg", 0.04)))
	dg.hero.play(&"hit", 1, 0.15)
	if Look.cel():
		Fx.shockwave(dg, dg.hero_pos, 1.6)
	log_line("reset", {"why": why, "at": _i, "bar": _bar})
	store()
	_plan = ""
	if not _noised and tries >= int(data.get("tries", 3)):
		_noised = true
		dg.set_fact("noise:" + id)
	_bar = 0
	_mute = LAND
	dg.ui.clear(id)
	dg.ui.help(id, "IT BEGINS AGAIN")
	_begin("call" if _echo() else "answer", 1.6)


func _let_go() -> void:
	_mode = ""
	_left = 0.0
	over_on(false)
	dg.ui.clear(id)
	dg.release(self)


func on_cancel() -> void:
	_let_go()


func draw_over(ci: Control, s: Vector2) -> void:
	if _mode != "" and _left > 0.0 and not (_echo() and _mode == "answer"):
		var at := to_global(SIDES[_phrase[_i]])
		draw_tell(ci, s, at, _phrase[_i], _left, _span, _win if _mode == "answer" else 0.0, _perf if _mode == "answer" else 0.0, "LISTEN" if _mode == "call" else "")
	if _word_t > 0.0 and not dg.cam.is_position_behind(dg.hero_pos):
		var c: Vector2 = dg.cam.unproject_position(dg.hero_pos + Vector3(0, 2.3, 0))
		ci.call(&"words", _word, c, 24, Color(Read.BONE, clampf(_word_t * 3.0, 0.0, 1.0)))


func save_state() -> Variant:
	return {"tries": tries, "noised": _noised}


func load_state(state: Variant) -> void:
	tries = int((state as Dictionary).get("tries", 0))
	_noised = bool((state as Dictionary).get("noised", false))


func bot_hint() -> Dictionary:
	if solved():
		return {}
	if dg.grabbed() != self:
		# The mark is come to from the open side, round the drums.
		var at: Vector3 = transform.affine_inverse() * dg.hero_pos
		if dg.near.get("id", "") != id:
			if at.z < 0.3 and absf(at.x) < 5.0:
				return {"do": "go", "at": transform * Vector3(5.2 if at.x >= 0.0 else -5.2, 0, 1.4), "near": 0.4}
			if absf(at.x) > 1.0 and at.z < 1.2:
				return {"do": "go", "at": transform * Vector3(0, 0, 2.4), "near": 0.4}
		return {"do": "use"}
	if _mode != "answer" or _left <= 0.0 or _mute > 0.0:
		return {"do": "wait"}
	match _plan:
		"miss":
			return {"do": "wait"}
		"wrong":
			return {"do": "swipe", "dir": "D" if _phrase[_i] != "D" else "U", "in": _left - _win * 0.5}
		"early":
			return {"do": "swipe", "dir": _phrase[_i], "in": _left - _win - 0.2}
	return {"do": "swipe", "dir": _phrase[_i], "in": _left - _win * 0.45}

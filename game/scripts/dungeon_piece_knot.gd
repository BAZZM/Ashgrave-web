extends "res://scripts/dungeon_piece_verb.gd"
## A root knot: a guard to break, then a finishing stroke (the posture bar and the execution, used on the room). The hero
## takes a stance before it; the knot shows the side it lies open on, as a foe shows an opening, and turns it. A cut from
## that side tells on its guard, a cut from another feeds it. Left alone it mends, at the rate a foe's guard recovers
## (Tune.B1.drain_rate), so it is pace that breaks it. Broken, it shows one stroke: land it inside the execution's window
## (Tune.B1.exec_window) and it is cut through; miss, and it knits back to the share a foe keeps (exec_miss_posture).
## Stand it in a doorway or before what it holds; a door waits on "piece:<id>". Data:
##   guard   the size of its guard (60; a lesser foe's is 100)
##   bite    what a cut from the open side takes (12)
##   mend    times a foe's own recovery (1)
##   hold    seconds after a cut that told before it mends again (0.6)
##   sides   the sides it opens on, in turn, e.g. "LRUD" ("?": any, never the same twice)
##   open    seconds a side stays open (1.3)
##   finish  the finishing stroke ("D": down through it)
##   window  times the execution's window (1)
##   pair    the id of another knot: neither is cut for good until both are down, `within` seconds of each other (6);
##           the first to be cut knits back when the other is not down in time
##   needs   facts that must be on before it can be cut (a guard's "foe:<id>")
##   tries   wrong cuts and missed finishes until the fact "ambush:<id>" is set, once (0: never; dungeon_piece_sleeper.gd)

const LETTERS := ["L", "R", "U", "D"]

## The guard taken off so far, 0 to `guard`, as Duel.e_posture.
var _guard := 0.0
var _i := 0
var _side := "L"
var _side_t := 0.0
var _busy := 0.0
var _idle := 9.0
var _fin_t := -1.0
## Cut through, and waiting for its pair.
var _down := false
var _down_t := 0.0
var _rng := RandomNumberGenerator.new()
var _body: Node3D
var _marks := {}
var _solid := {}
var _last := 0.0
## The robot's next answer is to be wrong (`--hallmiss`): settled once for each answer.
var _astray := false


func setup(_dungeon, _data: Dictionary) -> void:
	_rng.seed = hash(id)
	if solved():
		return
	_body = Node3D.new()
	add_child(_body)
	# Roots: a twist of boughs out of the floor, wound round a heart of spirit light.
	var boughs: Array = []
	for n in 7:
		var a := n * TAU / 7.0
		var lean := 16.0 + 9.0 * sin(n * 2.4)
		boughs.append([Vector3(0.26, 2.3 + 0.3 * cos(n * 1.7), 0.24), Vector3(cos(a) * 0.5, 1.1, sin(a) * 0.42), lean * (1.0 if n % 2 == 0 else -1.0), rad_to_deg(a)])
	for n in 5:
		boughs.append([Vector3(1.5 - 0.12 * n, 0.2, 0.22), Vector3(0, 0.5 + n * 0.42, 0.06 * (n % 2)), -24.0 + 12.0 * n, 37.0 * n])
	boxes(_body, boughs, dg.build.mat("wood"))
	boxes(_body, [[Vector3(0.9, 0.16, 0.9), Vector3(0, 0.08, 0), 0.0, 20.0], [Vector3(0.5, 0.1, 0.4), Vector3(0.2, 2.42, 0.1), 0.0, 50.0], [Vector3(0.44, 0.1, 0.36), Vector3(-0.3, 1.9, 0.26), 12.0, 10.0]], dg.build.mat("pine"))
	dg.build.box(_body, Vector3(0.34, 0.5, 0.3), Vector3(0, 1.3, 0), "seal")
	for l: String in LETTERS:
		var m := stroke(_body, l, Vector3(0, 1.3, 0.62), 0.9, paper())
		m.visible = false
		_marks[l] = m
	var foot := Vector2(1.5, 1.5)
	_solid = {"id": id, "rect": Rect2(Vector2(position.x, position.z) - foot * 0.5, foot), "y": position.y, "h": 2.6, "on": true}
	dg.plan.solids.append(_solid)
	_turn(true)


func _size() -> float:
	return float(data.get("guard", 60.0))


## The next side to lie open.
func _turn(first := false) -> void:
	var sides := str(data.get("sides", "LRUD"))
	var was := _side
	if sides == "?":
		_side = LETTERS[_rng.randi() % 4]
		if _side == was and not first:
			_side = LETTERS[(LETTERS.find(was) + 1 + _rng.randi() % 3) % 4]
	else:
		_side = sides[_i % sides.length()]
		_i += 1
	_side_t = float(data.get("open", 1.3))
	_show()


func _show() -> void:
	var held: bool = dg.grabbed() == self
	for l: String in _marks:
		var m: MeshInstance3D = _marks[l]
		m.visible = held and not _down and (l == _fin() if _fin_t >= 0.0 else l == _side)
		m.material_override = red() if _fin_t >= 0.0 else paper()
	if not held:
		return
	if _fin_t >= 0.0:
		dg.ui.strokes(id, _fin(), 0, {"bad": true})
		dg.ui.bar(id, clampf(_fin_t / _window(), 0.0, 1.0), {"label": "CUT IT THROUGH", "color": Color("#E2402E")})
	else:
		dg.ui.strokes(id, _side, 0)
		dg.ui.bar(id, _guard / _size(), {"label": str(ent.get("label", "ROOT KNOT")).to_upper(), "color": Color("#D9A441")})


func _fin() -> String:
	return str(data.get("finish", "D"))


func _window() -> float:
	return float(Tune.B1.exec_window) * float(data.get("window", 1.0))


func _ready_to_cut() -> bool:
	return (data.get("needs", []) as Array).all(func(f): return dg.has_fact(str(f)))


func near_prompt() -> String:
	return "" if solved() or _down or dg.grabbed() == self or not _ready_to_cut() else "CUT"


func reach() -> float:
	return 2.2


func interact() -> void:
	if solved() or _down or not _ready_to_cut():
		return
	begin_clock()
	_last = clock()
	_astray = slip()
	dg.grab(self)
	face(global_position + Vector3(0, 1.2, 0), 1.0)
	_turn()
	dg.ui.help(id, "ARROWS OR DRAG: CUT FROM THE SIDE IT SHOWS. DO NOT LET IT REST." if not Look.touch() else "SWIPE FROM THE SIDE IT SHOWS. DO NOT LET IT REST.")


func tick(delta: float) -> void:
	if solved():
		# Cut and gone: its name does not stay in the air where it stood (nor on a floor come back to).
		if ent.get("label", "") != "":
			ent.label = ""
		return
	_busy = maxf(_busy - delta, 0.0)
	_idle += delta
	if _down:
		_down_t -= delta
		if _down_t <= 0.0:
			_knit_back("time")
		return
	if _fin_t >= 0.0:
		_fin_t -= delta
		if _fin_t < 0.0:
			_missed("late")
		else:
			_show()
		return
	# It mends as a foe's guard does, and all the time: taken or not.
	if _guard > 0.0 and _idle >= float(data.get("hold", 0.6)):
		_guard = maxf(_guard - float(Tune.B1.drain_rate) * float(data.get("mend", 1.0)) * delta, 0.0)
	if dg.grabbed() != self:
		return
	_side_t -= delta
	if _side_t <= 0.0:
		_turn()
	else:
		_show()


func on_swipe(letter: String) -> void:
	if _busy > 0.0 or _down or solved():
		return
	answers.append(roundi((clock() - _last) * 1000.0))
	_last = clock()
	_astray = slip()
	_busy = float(Tune.WEAPON.longsword.swing) + 0.12
	var p: Vector3 = global_position + Vector3(0, 1.3, 0)
	if _fin_t >= 0.0:
		if letter == _fin():
			_cut_through(p)
		else:
			_glance(letter, p)
			_missed("stroke")
		return
	if letter != _side:
		_glance(letter, p)
		_guard = maxf(_guard - float(data.get("bite", 12.0)), 0.0)
		_count_wrong()
		_turn()
		return
	cut_at(p, letter)
	_idle = 0.0
	_guard = minf(_guard + float(data.get("bite", 12.0)), _size())
	if _guard >= _size():
		# Its guard is broken: open, for as long as a foe is.
		_fin_t = _window()
		dg.sfx.play("seal_break", -10.0, 0.03, 1.3)
		_busy = 0.3
		_show()
		return
	_turn()


## A cut that does not tell: turned by the wood.
func _glance(letter: String, p: Vector3) -> void:
	dg.hero.play(&"slash", SWING[letter], 0.14)
	dg.sfx.layer("L4")
	if Look.cel():
		Fx.parry(dg, p, false)


func _count_wrong() -> void:
	wrong()
	if tries == int(data.get("tries", 0)) and not dg.has_fact("ambush:" + id):
		log_line("ambush", {"guard": roundi(_guard)})
		dg.set_fact("ambush:" + id)


## The finishing stroke was wrong or late: it knits back to what a foe keeps of a broken guard.
func _missed(why: String) -> void:
	_fin_t = -1.0
	_guard = _size() * float(Tune.B1.exec_miss_posture)
	_idle = 0.0
	log_line("knit", {"why": why})
	_count_wrong()
	_turn()


func _cut_through(p: Vector3) -> void:
	cut_at(p, _fin(), true)
	_fin_t = -1.0
	_let_go()
	var other = dg.piece(str(data.pair)) if data.has("pair") else null
	if other != null and not other.solved() and not other.get("_down"):
		# One of two: it lies cut while the other stands, and not for long.
		_down = true
		_down_t = float(data.get("within", 6.0))
		_lie(true)
		dg.say("It is already knitting. The other one, quickly.")
		return
	_lie(true)
	log_line("solved", {"guard": _size(), "mend": data.get("mend", 1.0)})
	_end()
	if other != null and other.get("_down"):
		other.call(&"_end")


## Cut for good.
func _end() -> void:
	_down = false
	ent["label"] = ""  # cut through: its name no longer hangs over the empty doorway
	_solid.on = false
	if _body != null:
		var tw := create_tween()
		tw.tween_property(_body, "scale", Vector3(1.15, 0.04, 1.15), 0.45).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(_body.hide)
	solve()


func _lie(low: bool) -> void:
	if _body != null:
		_body.scale = Vector3(1.0, 0.45, 1.0) if low else Vector3.ONE


## The pair was not cut in time.
func _knit_back(why: String) -> void:
	_down = false
	_guard = _size() * float(Tune.B1.exec_miss_posture)
	_idle = 0.0
	_lie(false)
	log_line("reset", {"why": why})
	wrong()
	dg.say("It has knit itself whole again.")


func _let_go() -> void:
	dg.ui.clear(id)
	dg.release(self)
	_show()


func on_cancel() -> void:
	_let_go()


func on_event(event_name: String, args: Dictionary) -> void:
	if event_name == "piece_failed" and args.id == id:
		store()


func save_state() -> Variant:
	return {"tries": tries}


func load_state(state: Variant) -> void:
	tries = int((state as Dictionary).get("tries", 0))


func bot_hint() -> Dictionary:
	if solved() or _down or not _ready_to_cut():
		return {}
	if dg.grabbed() != self:
		return {"do": "use"}
	if _busy > 0.0:
		return {"do": "wait"}
	var want := _fin() if _fin_t >= 0.0 else _side
	if _astray:
		return {"do": "swipe", "dir": "D" if want != "D" else "U"}
	return {"do": "swipe", "dir": want}

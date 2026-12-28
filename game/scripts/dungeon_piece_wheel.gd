extends "res://scripts/dungeon_piece_verb.gd"
## A turning prayer wheel behind a low fence, out of the sword's reach (verb: the throw). Paper slats go round it; the
## hero on the marked stone throws a practice knife from the rack beside it (nobody needs to own any) as a slat passes
## the red mark. The painted slats are struck in the order of their tallies: the next one burns. A knife in a wrong slat,
## or in none, sends the wheel round faster for a while. `pos` is the stone. Data:
##   targets  [[dx, dz]]: where the wheel stands, 5 to 6 m from the stone
##   spots    [[dx, dz]]: `pos` again. With `targets` it keeps the hall's pillars off the line between (dungeon_plan.gd)
##   slats    how many go round (8)
##   order    the painted ones, first to be struck first: numbers from 0 to slats - 1, e.g. [0, 3, 5]
##   turn     turns a second (0.12)
##   window   seconds either side of the mark a painted slat may be struck in (0.32), never more than the slat's own width
##   reverse  true: it turns about at every hit (false)
##   reset    true: a miss gives the struck slats back (false)
##   dart     share of full health in the dart that a miss sends back (0: none). It is a deflect: up, inside the window
##   tries    misses until the bell on its axle is heard: the fact "noise:<id>", once (0: never; dungeon_piece_sleeper.gd)
##   needs    facts before it turns at all (a foe that holds it still)
##   veil     true: a paper veil hangs at the mark and hides the tallies there, and no slat is lit. They are read as
##            they come round the side, and counted in (false)

const Dress := preload("res://scripts/dungeon_dress.gd")
const R := 1.35
const TALL := 1.9
const MID := 2.55
const STAND := 0.62
const FLIGHT := 0.16
## A disturbed wheel: how much faster, and for how long.
const STIR := 2.4
const STIR_TIME := 2.4
const DART_TELL := 1.15

var _order: Array = []
var _n := 8
var _done := 0
var _goal := Vector3.ZERO
var _drum: Node3D
## Radians, and radians a second as it goes now.
var _at := 0.0
var _w := 0.0
var _way := 1.0
var _stir := 0.0
var _on := false
var _lock := 0.0
## Knives left in slats that were not asked for.
var _stuck: Array = []
var _noised := false
## The dart on its way back: seconds to it (0: none), its windows.
var _left := 0.0
var _win := 0.3
var _perf := 0.1
var _rung := false
var _word := ""
var _word_t := 0.0


func setup(_dungeon, _data: Dictionary) -> void:
	steers = true
	_n = int(data.get("slats", 8))
	_order = (data.order as Array).map(func(v): return int(v))
	_goal = spot(data.targets[0])
	rotation.y = atan2(position.x - _goal.x, position.z - _goal.z)
	_drum = Node3D.new()
	_drum.position = Vector3(0, MID, -_far())
	add_child(_drum)
	_done = _order.size() if solved() else 0
	_frame()
	_paint()
	for r: Array in [[_far(), 3.9, 1.9], [_far() - R - 0.75, 4.4, 0.4]]:
		var c: Vector3 = transform * Vector3(0, 0, -r[0])
		var size := Vector2(r[2], r[1]) if absf(sin(rotation.y)) > 0.7 else Vector2(r[1], r[2])
		dg.plan.solids.append({"id": id, "rect": Rect2(Vector2(c.x, c.z) - size * 0.5, size), "y": position.y, "h": 3.0, "on": true})


func _far() -> float:
	return Vector2(position.x - _goal.x, position.z - _goal.z).length()


func _step() -> float:
	return TAU / _n


func _wide() -> float:
	return 2.0 * R * tan(PI / _n) * 0.9


## What does not turn, in one mesh: the frame, the red mark, the fence, the stone and the rack of knives.
func _frame() -> void:
	var l: RefCounted = dg.build._mesher()
	var t: Dictionary = dg.build.theme
	var z := -_far()
	var dark: Color = Dress.shade(t.wood, 1.15)
	l.box(Vector3(3.7, 0.3, 1.7), Vector3(0, 0.15, z), t.stone)
	for s: float in [-1.0, 1.0]:
		l.box(Vector3(0.28, 4.5, 0.28), Vector3(s * (R + 0.42), 2.25, z), Dress.shade(Dress.RED, 0.72))
		l.box(Vector3(0.36, 0.4, 0.36), Vector3(s * (R + 0.42), 0.5, z), Dress.INK)
		l.box(Vector3(2.5, 0.26, 0.42), Vector3(s * 1.2, 4.66, z), Dress.INK, true, 0.0, Basis(Vector3.BACK, s * 0.09))
	l.box(Vector3(3.5, 0.2, 0.24), Vector3(0, 4.12, z), Dress.shade(Dress.RED, 0.72))
	l.box(Vector3(0.16, 4.0, 0.16), Vector3(0, 2.1, z), dark)
	Dress.new(l, t, dg.build._lean).charms(Vector3(-R - 0.3, 4.05, z + 0.2), Vector3(R + 0.3, 4.05, z + 0.2), 0.8)
	# The mark: a red bracket the slats pass behind, its points at the slat's middle.
	var f := z + R + 0.16
	var w := _wide() * 0.5 + 0.07
	for s: float in [-1.0, 1.0]:
		l.box(Vector3(0.06, TALL + 0.34, 0.06), Vector3(s * w, MID, f), Dress.RED, false, 0.9)
		l.box(Vector3(w * 2.0 + 0.06, 0.07, 0.06), Vector3(0, MID + s * (TALL * 0.5 + 0.17), f), Dress.RED, false, 0.9)
		var y := s * (TALL * 0.5 + 0.15)
		l.poly(Vector3(0, MID, f + 0.05), Vector3.RIGHT, Vector3.UP, [Vector2(-0.2, y), Vector2(0.2, y), Vector2(0, y - s * 0.4)], Dress.RED, 0.9)
		l.box(Vector3(0.08, 0.08, R + 0.2), Vector3(s * w, 4.1, z + R * 0.5 + 0.1), Dress.INK, false)
		l.box(Vector3(0.05, 4.1 - MID - TALL * 0.5 - 0.1, 0.05), Vector3(s * w, (4.2 + MID + TALL * 0.5) * 0.5, f), Dress.INK, false)
	if _veil():  # red bands show over and under it, so a painted slat is known from a plain one; which, is not
		l.box(Vector3(w * 2.0 - 0.1, 1.22, 0.03), Vector3(0, MID, f - 0.05), Dress.PAPER, true, 0.25)
		l.box(Vector3(0.5, 0.5, 0.02), Vector3(0, MID, f - 0.02), Dress.RED, false, 0.7, Basis(Vector3.BACK, PI * 0.25))
		l.box(Vector3(w * 2.0, 0.07, 0.07), Vector3(0, MID + 0.63, f - 0.05), Dress.INK, false)
	# The fence.
	var g := z + R + 0.75
	for i in 7:
		l.box(Vector3(0.12, 0.8, 0.12), Vector3((i - 3) * 0.7, 0.4, g), dark)
	for y in [0.42, 0.78]:
		l.box(Vector3(4.5, 0.09, 0.16), Vector3(0, y, g), Dress.shade(Dress.RED, 0.72))
	# The stone, a knife inlaid in it, and the rack.
	l.box(Vector3(1.15, 0.06, 1.15), Vector3(0, 0.03, 0), Dress.shade(t.stone, 1.35))
	l.poly(Vector3(0, 0.068, 0), Vector3.RIGHT, Vector3.FORWARD, [Vector2(-0.08, -0.4), Vector2(0.08, -0.4), Vector2(0.12, 0.05), Vector2(0, 0.45), Vector2(-0.12, 0.05)], Dress.BRASS, 0.5)
	for s: float in [-0.4, 0.4]:
		l.box(Vector3(0.09, 1.0, 0.09), Vector3(1.55, 0.5, s), dark)
	l.box(Vector3(0.2, 0.16, 1.0), Vector3(1.55, 0.95, 0), dark)
	for i in 4:
		_knife(l, Vector3(1.55, 1.02, -0.3 + 0.2 * i), Basis(Vector3.RIGHT, PI * 0.5))
	l.commit(self, dg.build._look_mats())


## A practice knife, its point along -z: a pale blade and a hilt bound in red.
func _knife(l: RefCounted, at: Vector3, turn: Basis) -> void:
	l.box(Vector3(0.09, 0.03, 0.4), at + turn * Vector3(0, 0, 0.1), Color("#C9D2E4"), false, 0.4, turn)
	l.box(Vector3(0.07, 0.07, 0.24), at + turn * Vector3(0, 0, 0.42), Dress.RED, false, 0.3, turn)


## The wheel itself: painted slats of paper between plain ones of cloth, the next one lit from within.
func _paint() -> void:
	for c in _drum.get_children():
		c.queue_free()
	var l: RefCounted = dg.build._mesher()
	var t: Dictionary = dg.build.theme
	var size := Vector3(_wide(), TALL, 0.07)
	for y in [-1.0, 1.0]:
		l.turned(Transform3D(Basis.IDENTITY, Vector3(0, y * (TALL * 0.5 + 0.1) - 0.09, 0)), [[R * 0.4, 0.0], [R + 0.08, 0.0], [R + 0.08, 0.18], [R * 0.4, 0.18]], _n * 2, Dress.shade(t.wood, 1.2))
	l.turned(Transform3D(Basis.IDENTITY, Vector3(0, -TALL * 0.5, 0)), [[R * 0.72, 0.0], [R * 0.72, TALL]], _n, Dress.INK, false)
	for i in _n:
		var turn := Basis(Vector3.UP, i * _step())
		var k := _order.find(i)
		var at := turn * Vector3(0, 0, R)
		var next := k == _done and _turns() and not _veil()
		if k < 0:
			l.box(size, at, Color("#2C3557"), true, 0.12, turn)
			l.box(Vector3(size.x * 0.5, 0.05, 0.02), at + turn * Vector3(0, 0, 0.04), Color("#54628F"), false, 0.2, turn)
			continue
		var hit := k < _done
		var paper_ := Dress.JADE if solved() else (Dress.shade(Dress.PAPER, 0.5) if hit else (Color("#FFD27A") if next else Dress.PAPER))
		l.box(size, at, paper_, true, 1.0 if next or solved() else 0.3, turn)
		for y in [-1.0, 1.0]:
			l.box(Vector3(size.x, 0.17, 0.02), at + turn * Vector3(0, y * (TALL * 0.5 - 0.13), 0.04), Dress.RED, false, 0.7, turn)
		for j in k + 1:  # the tally, as the other pieces write it (tally())
			l.box(Vector3(0.1, 0.78, 0.02), at + turn * Vector3((j - k * 0.5) * 0.21, 0, 0.045), Dress.INK, false, 0.5, turn * Basis(Vector3.BACK, deg_to_rad(-8.0)))
		if hit:
			_knife(l, at + turn * Vector3(0.05, 0.1, 0.0), turn)
	for s: Array in _stuck:
		var turn := Basis(Vector3.UP, s[0])
		_knife(l, turn * Vector3(0, s[1], R), turn)
	l.commit(_drum, dg.build._look_mats())


func _veil() -> bool:
	return bool(data.get("veil", false))


func _turns() -> bool:
	return (data.get("needs", []) as Array).all(func(f): return dg.has_fact(str(f)))


## Arrow keys throw here, they do not walk (WASD and the stick do), as on a deflect's stone.
func steer(dir: Vector3, _delta: float) -> Vector3:
	if not _on or dg.bot != null:
		return dir
	for k in [KEY_W, KEY_A, KEY_S, KEY_D]:
		if Input.is_key_pressed(k):
			return dir
	for k in [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
		if Input.is_key_pressed(k):
			return Vector3.ZERO
	return dir


func _speed() -> float:
	if solved():
		return 0.1
	return _way * TAU * float(data.get("turn", 0.12)) * (STIR if _stir > 0.0 else 1.0) if _turns() else 0.0


func tick(delta: float) -> void:
	_word_t -= delta
	_lock -= delta
	_stir -= delta
	_w = move_toward(_w, _speed(), delta * 5.0)
	_at = wrapf(_at + _w * delta, 0.0, TAU)
	_drum.rotation.y = _at
	var d: Vector3 = dg.hero_pos - position
	var now: bool = not dg.air and not solved() and absf(d.y) < 0.6 and Vector2(d.x, d.z).length() < STAND
	if now != _on:
		_stand(now)
	if not _on:
		return
	face(to_global(Vector3(0, 0, -_far())), delta)
	if _left > 0.0:
		_left -= delta
		if not _rung and _left <= _win:
			_rung = true
			ting()
		if _left <= 0.0:
			dg.hurt(float(data.dart))
			dg.hero.play(&"hit", 1, 0.15)
			_say("NO DEFLECT")
			_fly(_mark(), hero_clash())


func _stand(on: bool) -> void:
	_on = on
	_left = 0.0
	ent.label = "" if on else str(data.get("label", ""))
	over_on(on)
	if not on:
		dg.ui.help(id, "")
		dg.release(self)
		return
	begin_clock()
	dg.grab(self, {"walk": true})
	dg.ui.help(id, ("TAP, OR FLICK UP," if Look.touch() else "SPACE OR UP") + (" AS THE NEXT TALLY PASSES BEHIND THE VEIL. READ THEM AS THEY COME ROUND" if _veil() else " AS THE LIT SLAT PASSES THE RED MARK") if _turns() else "SOMETHING HOLDS THE WHEEL STILL")


func _mark() -> Vector3:
	return to_global(Vector3(0, MID, R - _far()))


## How far slat `i` is past the mark, in radians, in the way the wheel goes (below 0: still to come).
func _past(i: int) -> float:
	return wrapf(i * _step() + _at, -PI, PI) * signf(_w)


func _width() -> float:
	return minf((float(data.get("window", 0.32)) + (0.05 if Look.touch() else 0.0)) * absf(_w), _step() * 0.45)


func on_mash() -> void:
	if _left <= 0.0:
		_throw()


func on_swipe(letter: String) -> void:
	if letter != "U":
		return
	if _left <= 0.0:
		_throw()
	elif _left <= _win and _lock <= 0.0:
		var perfect := _left <= _perf
		_left = 0.0
		_stir = 0.0
		_say("PERFECT" if perfect else "TURNED")
		dg.hero.play(&"parry", 1)
		if Look.cel():
			Fx.parry(dg, hero_clash(), perfect)
		dg.sfx.layer("L3")
	elif _lock <= 0.0:
		_say("TOO EARLY")
		_lock = Duel.WHIFF_LOCK


func _throw() -> void:
	if _lock > 0.0 or not _turns() or solved():
		return
	_lock = 0.4
	var i := 0
	for k in _n:
		if absf(_past(k)) < absf(_past(i)):
			i = k
	var off := _past(i)
	answers.append(roundi(-off / maxf(absf(_w), 0.01) * 1000.0))
	var why := "gap" if absf(off) > _width() else ("" if i == _order[_done] else ("order" if _order.has(i) else "plain"))
	dg.hero.play(&"shoot", 1, 0.08)
	dg.sfx.play("whoosh", -3.0, 0.1, 1.2)
	_fly(hero_clash(), _mark())
	var tw := create_tween()
	tw.tween_interval(FLIGHT)
	tw.tween_callback(_struck.bind(i, why))


func _fly(from: Vector3, to: Vector3) -> void:
	var n := node_at(from)
	n.look_at(to)
	dg.build.box(n, Vector3(0.09, 0.05, 0.5), Vector3.ZERO, "moon")
	var tw := create_tween()
	tw.tween_property(n, "position", to, FLIGHT)
	tw.tween_callback(n.queue_free)


## The knife is in the wheel: slat `i`, and why it does not count ("" when it does).
func _struck(i: int, why: String) -> void:
	if solved():
		return
	if why != "":
		_miss(i, why)
		return
	_done += 1
	dg.sfx.play("block", -3.0, 0.03, 1.0 + 0.12 * _done)
	if bool(data.get("reverse", false)):
		_way = -_way
	if _done < _order.size():
		dg.emit_event("piece_step", {"id": id})
		_say("%d OF %d" % [_done, _order.size()])
		_paint()
		return
	log_line("solved", {"slats": _n, "marks": _order.size(), "turn": data.get("turn", 0.12), "win": roundi(float(data.get("window", 0.32)) * 1000.0), "veil": _veil()})
	_stand(false)
	_stuck = []
	Sfx.ui("bell")
	solve()
	_paint()


func _miss(i: int, why: String) -> void:
	slips = maxi(slips - 1, 0)
	wrong()
	log_line("miss", {"why": why, "at": _done})
	_stir = STIR_TIME
	if why == "gap":
		dg.sfx.play("clang", -6.0, 0.05, 1.3)
	else:
		dg.sfx.play("block", -4.0, 0.03, 0.7)
		_stuck = _stuck.slice(-5) + [[i * _step(), 0.55 - 0.23 * (tries % 5)]]
	_say({"gap": "BETWEEN THE SLATS", "order": "NOT THAT ONE YET", "plain": "A PLAIN SLAT. IT FEELS NOTHING"}[why])
	if bool(data.get("reset", false)):
		_done = 0
	_paint()
	store()
	if not _noised and int(data.get("tries", 0)) > 0 and tries >= int(data.tries):
		_noised = true
		Sfx.ui("bell")
		dg.set_fact("noise:" + id)
	if float(data.get("dart", 0.0)) > 0.0 and _on:
		_left = DART_TELL
		_rung = false
		var w := windows(DART_TELL)
		_win = w[0]
		_perf = w[1]
		dg.sfx.play("tell", -10.0, 0.02, 1.28)


func _say(word: String) -> void:
	_word = word
	_word_t = maxf(float(Tune.READ.grade_time), 0.9)


func draw_over(ci: Control, s: Vector2) -> void:
	if _left > 0.0:
		draw_tell(ci, s, _mark(), "U", _left, DART_TELL, _win, _perf, "DEFLECT")
	if _word_t > 0.0:
		ci.call(&"words", _word, Vector2(s.x * 0.5, s.y * 0.62), 20, Color(Read.BONE, minf(_word_t * 3.0, 1.0)))


func on_event(event_name: String, _args: Dictionary) -> void:
	if event_name in ["duel", "duel_won", "duel_lost", "fell"] and _on:
		_stand(false)
	elif event_name == "fact" and data.has("needs") and _w == 0.0 and _turns():
		_paint()


func on_cancel() -> void:
	pass  # the stone is left on foot


func save_state() -> Variant:
	return {"tries": tries, "noised": _noised}


func load_state(state: Variant) -> void:
	tries = int((state as Dictionary).get("tries", 0))
	_noised = bool((state as Dictionary).get("noised", false))


## The robot throws at the middle of the slat; in a try that is to go wrong (--hallmiss, or its own error), of a plain one.
func bot_hint() -> Dictionary:
	if solved() or not _turns():
		return {}
	if not _on:
		return {"do": "go", "at": position}
	if _left > 0.0:
		return {"do": "swipe", "dir": "U", "in": maxf(_left - _perf * 0.5, 0.0)}
	if _lock > 0.0 or not is_equal_approx(_w, _speed()) or _stir > 0.0:
		return {"do": "wait"}
	var aim: int = _order[_done]
	if slips > 0 or dg.bot.errs(self):
		aim = range(_n).filter(func(k): return not _order.has(k))[0]
	var past := _past(aim) / absf(_w)
	return {"do": "swipe", "dir": "U", "in": 0.0 if past >= 0.0 and past < 0.15 else fposmod(-past, TAU / absf(_w))}

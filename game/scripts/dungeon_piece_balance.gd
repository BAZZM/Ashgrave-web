extends "res://scripts/dungeon_crossing.gd"
## The balance log (docs/DUNGEONS.md, "Movement pieces"): a beam over a drop, crossed as a duel is fought. The bar is the
## posture bar on its side: it drifts with the walk, and at either end the hero is over the edge. Gusts are blows: a tell,
## a window, the ting, and an answer (a swipe, or the stick or key sideways, against the push). Perfect steadies the bar
## whole, a plain answer leaks a little, a held lean is a block, a late one saves half, none tips. Weights hung over the
## beam are blows with no arrow: their swing is the tell.
##
## `pos` is anywhere on the beam: the piece takes every beam strip of its room that lies in that line, so a broken beam is
## one crossing with a jump in it. Data:
##   gusts    how many come in a crossing walked without a stop (2; 0 for none). They go on while the hero is out there
##   pattern  the answers in order, "L" and "R" as seen looking ahead (-z, or +x), e.g. "LRR"; else made from `seed`
##   seed     of the pattern and of the drift, so a log is always the same log (1)
##   tell     seconds a gust gathers (1.15)
##   window   seconds of the answer's window before skills (the duel's 0.3, times its ease for the hall's level)
##   drift    how fast walking tips the bar, shares a second at its worst (0.3)
##   tip      what an unanswered gust or weight adds, share of a half bar (0.65)
##   pace     walking speed on the beam, share of the walk (0.5)
##   weights  [{"at": 0 to 1 along the beam, "period": 2.8, "phase": 0 to 1}]
## Running (SHIFT, B on a pad, RUN on a touch screen) is allowed: the log rolls HASTE times as fast under the feet, and
## fewer gusts come, since they keep their own time.
##   xp       Agility for the first crossing (60; 8 for each later one)

const LATE := 0.15
## Shares of `tip` that get through.
const LEAK := {"ok": 0.25, "held": 0.5, "wrong": 1.2}
const LEAN := 0.42
## A blow that throws the hero the other way keeps this much of the old tilt; each blow unanswered makes the next this
## much harder, until one is answered: one mistake can be leaned out, two in a row are a fall.
const TURN := 0.1
const SHAKEN := 0.4
## The bar runs away from its middle by this share of itself a second, and comes back by SETTLE when standing still.
const TOPPLE := 0.45
const SETTLE := 0.4
## What a full run does to the drift, and to the falling away from the middle.
const HASTE := 2.6
const HASTE_TOPPLE := 1.9
## A weight reaches this far along the beam.
const REACH := 0.6
const ROPE := 3.3
const SWING := 0.95

## -1 (fallen toward -c) to 1.
var tilt := 0.0
var _beams: Array = []
var _blows: Array = []
var _next := 0.0
var _n := 0
var _lock := 0.0
var _lean := 0.0
var _edge := false
var _walked := 0.0
## How much of a run the feet go at, 0 to 1.
var _hurry := 0.0
var _most := 0.0
var _creak := false
var _shaken := 0
var _seed := 1.0
var _weights: Array = []
var _time := 0.0
var _robot_lean := 0.0


func setup(_dungeon, _data: Dictionary) -> void:
	steers = true
	_seed = float(data.get("seed", 1))
	var q := Vector2(position.x, position.z)
	var mine: Dictionary = {}
	for s: Dictionary in dg.plan.surfs:
		if s.beam and s.room == room and (mine.is_empty() or _off(s.rect, q) < _off(mine.rect, q)):
			mine = s
	if mine.is_empty():
		push_error("Hall piece %s: no beam in room %s" % [id, room])
		steers = false
		return
	area = mine.rect
	along_x = area.size.x > area.size.y
	floor_y = float(mine.y)
	var mid := area.get_center()
	for s: Dictionary in dg.plan.surfs:
		var r: Rect2 = s.rect
		if s.beam and s.room == room and (r.size.x > r.size.y) == along_x and absf((r.get_center().y - mid.y) if along_x else (r.get_center().x - mid.x)) < 0.1:
			_beams.append(r)
			area = area.merge(r)
	_dress()


static func _off(r: Rect2, q: Vector2) -> float:
	return q.distance_to(q.clamp(r.position, r.end))


## Rope lashings and end posts in one draw each, paper on the posts, and the weights.
func _dress() -> void:
	var rope := tone("rope", Color("#A08457"))
	var ties := batch(_box_mesh(Vector3.ONE), _beams.size() * 2, dg.build.mat(rope))
	var i := 0
	var w := half() * 2.0 + 0.08
	for r: Rect2 in _beams:
		for end in 2:
			var s := s_of(Vector3(r.position.x, 0, r.position.y)) + 0.5 if end == 0 else s_of(Vector3(r.end.x, 0, r.end.y)) - 0.5
			ties.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.22, 0.56, w) if along_x else Vector3(w, 0.56, 0.22)), at(s) + Vector3.DOWN * 0.25))
			i += 1
	var posts := batch(_box_mesh(Vector3(0.12, 2.4, 0.12)), 4, dg.build.mat("wood"))
	var strips: Array = []
	for k in 4:
		var c := (half() + 0.14) * (1.0 if k % 2 == 0 else -1.0)
		var foot := at(0.12 if k < 2 else span() - 0.12, c)
		posts.multimesh.set_instance_transform(k, Transform3D(Basis(), foot + Vector3.UP * 0.95))
		strips.append(foot + Vector3.UP * 2.1)
		strips.append(foot + Vector3.UP * 1.75)
	hang(strips)
	for d: Dictionary in data.get("weights", []):
		var arm := Node3D.new()
		arm.top_level = true
		add_child(arm)
		arm.global_position = at(float(d.get("at", 0.5)) * span()) + Vector3.UP * (ROPE + 1.15)
		dg.build.box(arm, Vector3(0.07, ROPE, 0.07), Vector3(0, -ROPE * 0.5, 0), rope)
		dg.build.box(arm, Vector3(0.62, 0.7, 0.62), Vector3(0, -ROPE, 0), tone("iron", Color("#34303F")))
		dg.build.box(arm, Vector3(0.66, 0.12, 0.66), Vector3(0, -ROPE + 0.1, 0), "gold")
		dg.build.box(arm, Vector3(0.24, 0.24, 1.6) if along_x else Vector3(1.6, 0.24, 0.24), Vector3(0, 0.1, 0), "wood")
		_weights.append({"node": arm, "s": float(d.get("at", 0.5)) * span(), "period": float(d.get("period", 2.8)), "flip": float(d.get("phase", 0.0)) * TAU, "blow": {}, "far": 9.0})


# ---------------------------------------------------------------- on and off the log

func _begin() -> void:
	tilt = 0.0
	_shaken = 0
	_blows = []
	_n = 0
	_next = _gap() * 0.6
	_lock = 0.0
	_most = 0.0
	_walked = 0.0
	_hold()


func _hold() -> void:
	var stick: Vector2 = dg.stick
	dg.grab(self, {"walk": true})
	dg.stick = stick  # a thumb already down goes on walking


func _finish(_how: String) -> void:
	_blows = []
	tell().hide_tell()
	wind(0.0, 0.0)
	dg.ui.clear(id)
	dg.release(self)
	dg.hero.rotation.z = 0.0


## A duel on the beam (or ESC): the wind waits.
func on_cancel() -> void:
	_blows = []
	_next = maxf(_next, 0.8)
	tell().hide_tell()
	wind(0.0, 0.0)
	dg.ui.clear(id)
	dg.hero.rotation.z = 0.0
	dg.release(self)


func _numbers() -> String:
	var t := _tell_time()
	return "window_ms=%d perfect_ms=%d tell_ms=%d drift=%.2f tip=%.2f max_tilt=%.2f agility=%d" % [roundi(window(t) * 1000.0), roundi(perfect(t) * 1000.0),
		roundi(t * 1000.0), _drift(), _tip(), _most, Run.skill("agility")]


func _tell_time() -> float:
	return float(data.get("tell", 1.15))


func _tip() -> float:
	return float(data.get("tip", 0.65))


func _pace() -> float:
	return float(data.get("pace", 0.5))


## Agility slows the drift (a level is worth 1%).
func _drift() -> float:
	return float(data.get("drift", 0.3)) / (1.0 + 0.01 * (Run.skill("agility") - 1))


## From one gust's landing to the next one's tell, so that `gusts` of them fit a crossing without a stop.
func _gap() -> float:
	var n := int(data.get("gusts", 2))
	return INF if n <= 0 else maxf(span() / (dg.SPEED * dg._agi * _pace()) / n - _tell_time(), 0.4)


## The push of the `n`th gust, +1 toward +c: against its answer.
func _push_of(n: int) -> float:
	var p := str(data.get("pattern", ""))
	if p != "":
		return -1.0 if p[n % p.length()] == "R" else 1.0
	return 1.0 if absi(hash("%d %d" % [int(_seed), n])) % 2 == 0 else -1.0


func tick(dt: float) -> void:
	if not steers or stilled():
		return
	_time += dt
	_track(dt)
	_swing(dt)
	if not active:
		return
	if dg.grabbed() == null and not dg.air:
		_hold()
	_lock = maxf(_lock - dt, 0.0)
	if data.get("gusts", 2) > 0 and _blows.filter(func(b): return not b.has("w")).is_empty():
		_next -= dt
		if _next <= 0.0:
			var t := _tell_time()
			_blows.append({"push": _push_of(_n), "left": t, "total": t, "ting": false, "landed": false, "n": _n})
			_n += 1
			_next = _gap()
			dg.sfx.play("tell", -4.0, 0.0)
	_robot()
	for b: Dictionary in _blows.duplicate():
		_run(b, dt)
	if active:
		_sway(dt)
	if active:  # _sway may have ended it
		_show()


## One blow's clock: the ting, the landing, and the moment after it when a late answer still saves half.
func _run(b: Dictionary, dt: float) -> void:
	if not b.has("w"):
		b.left -= dt
	if not b.ting and b.left <= window(b.total):
		b.ting = true
		ting()
	if b.left <= 0.0 and not b.landed:
		b.landed = true
		dg.sfx.play("whoosh", -2.0, 0.05, 0.8)
		if signf(_lean) == -b.push and absf(_lean) > 0.5:
			_done(b, "held", b.left)
			_hit(b.push, float(LEAK.held))
			dg.sfx.layer("L6")
			dg.hero.play(&"guard")
			tell().say("HELD", true)
			return
		b.was = tilt
		_hit(b.push, 1.0)
		_shaken += 1
		dg.hero.play(&"hit", 1 if b.push > 0.0 else -1, 0.08)
		dg.sfx.layer("L5")
	if b.landed and b.left < -LATE:
		_done(b, "miss", b.left)


## A blow (a share of it) gets through.
func _hit(push: float, share: float) -> void:
	tilt = tilt * (TURN if signf(tilt) == -push else 1.0) + push * _tip() * share * (1.0 + SHAKEN * _shaken)


func _done(b: Dictionary, grade: String, left: float) -> void:
	_blows.erase(b)
	if b.has("w"):
		b.w.blow = {}
		b.w.met = true
	note(grade, left, "src=%s tilt=%.2f" % ["weight" if b.has("w") else "gust", tilt])


## An answer: a swipe, or the stick or a key pushed over. `lean` is the way of it across the beam.
func _answer(lean: float, swipe: bool) -> void:
	if not active or lean == 0.0 or _lock > 0.0:
		return
	var b := {}
	for x: Dictionary in _blows:
		if x.left <= window(x.total) and (b.is_empty() or x.left < b.left):
			b = x
	if b.is_empty():
		if swipe:
			tilt += lean * 0.12
		if _blows.any(func(x): return x.push == -lean):  # the answer, before its window: as in a duel, not at once again
			_lock = 0.2
			if swipe:
				tell().say("TOO EARLY", false)
		return
	var left: float = b.left
	if swipe:
		_lock = 0.1
	if lean == b.push and not swipe:
		return  # leaning the drift out, not an answer; the bar pays for it itself
	if lean == b.push:
		_done(b, "wrong", left)
		_hit(b.push, float(LEAK.wrong) if not b.landed else 0.3)
		_shaken += 1
		dg.hero.play(&"hit", 1 if b.push > 0.0 else -1, 0.08)
		dg.sfx.layer("L5")
		tell().say("WRONG WAY", false)
	elif b.landed:
		tilt = (tilt + float(b.was)) * 0.5
		_done(b, "late", left)
		dg.sfx.layer("L6")
		tell().say("%.2fs LATE" % -left, false)
	else:
		var best := left <= perfect(b.total)
		_shaken = 0 if best else maxi(_shaken - 1, 0)
		if best:
			tilt = 0.0
		else:
			tilt += b.push * _tip() * float(LEAK.ok)
		if b.has("w"):
			b.w.bounce = true
		_done(b, "perfect" if best else "ok", left)
		dg.hero.play(&"parry", 1 if letter_of(lean) in ["R", "U"] else -1)
		if best:
			dg.sfx.layer("L3")
			dg.hero.flash(Color(1.0, 0.82, 0.35))
			tell().say("STEADY", true)
			hitstop()
		else:
			dg.sfx.play("clang", -6.0, 0.05, 1.1)
			tell().say("%.2fs BEFORE PERFECT" % (left - perfect(b.total)), true)


## An arrow key comes as a swipe too; it is the lean that steer() reads, and may be only that.
func on_swipe(letter: String) -> void:
	if not Input.is_key_pressed({"L": KEY_LEFT, "R": KEY_RIGHT, "U": KEY_UP}.get(letter, KEY_DOWN)):
		_answer(side_of(letter), true)


## A tap or SPACE: the hall's jump, along the beam only.
func on_mash() -> void:
	dg.try_jump(ahead() * _walked * (1.0 + _hurry * (dg.RUN - 1.0)) if _walked != 0.0 else ahead() * 0.01)


func on_event(event_name: String, _args: Dictionary) -> void:
	if event_name == "landed" and active:
		tilt += (signf(tilt) if tilt != 0.0 else 1.0) * 0.2


## Along the beam the wish is the walk; across it, it is the lean. Near an end, off the beam, the hero is led onto it.
func steer(dir: Vector3, dt: float) -> Vector3:
	var run := dir.dot(ahead())
	if not active:
		_lean = 0.0
		return _funnel(dir, run, dt)
	_lean = dir.dot(across()) if dg.bot == null else _robot_lean
	var over := absf(_lean) > 0.5
	if over and not _edge:
		_answer(signf(_lean), false)
	_edge = over if over or absf(_lean) < 0.3 else _edge
	_walked = signf(run) if absf(run) > 0.1 else 0.0
	_hurry = clampf((absf(run) - 1.05) / (dg.RUN - 1.05), 0.0, 1.0)
	return ahead() * run * (1.0 if dg.air else _pace())


func _funnel(dir: Vector3, run: float, dt: float) -> Vector3:
	var p: Vector3 = dg.hero_pos
	if dg.air or absf(p.y - floor_y) > 0.3 or absf(run) < 0.3 * dir.length() or dir.length() < 0.05:
		return dir
	var s := s_of(p)
	var c := c_of(p)
	var short := -s if run > 0.0 else s - span()
	if short < -0.05 or short > 1.0 or absf(c) > 2.2 or absf(c) < half() * 0.5:
		return dir
	var aside: float = -signf(c) * minf(absf(c) / (dg.SPEED * dg._agi * dt), 0.8)
	return across() * aside + ahead() * (clampf(run, -1.0, 1.0) * 0.5 if short > 0.3 else 0.0)


func _sway(dt: float) -> void:
	if dg.air:
		return
	var s := s_of(dg.hero_pos)
	var go := absf(_walked)
	var wave := sin(s * 1.7 + _seed * 2.1) * 0.65 + sin(s * 0.8 + _seed * 4.7) * 0.35
	tilt += (_drift() * wave * go * lerpf(1.0, HASTE, _hurry) + tilt * TOPPLE * (0.4 + 0.6 * go) * lerpf(1.0, HASTE_TOPPLE, _hurry) + _lean * LEAN) * dt
	if go == 0.0 and absf(_lean) < 0.3:
		tilt = move_toward(tilt, 0.0, SETTLE * dt)
	_most = maxf(_most, minf(absf(tilt), 1.0))
	if (absf(tilt) > 0.6) != _creak:
		_creak = not _creak
		if _creak:
			dg.sfx.play("log_creak", -3.0, 0.08)
	var saved := _blows.any(func(b): return b.landed)  # a late answer may still come
	if absf(tilt) >= 1.0 and not saved:
		_fall(signf(tilt))
		return
	# The feet and the body say what the bar says.
	var want := clampf(tilt, -1.0, 1.0) * maxf(half() - 0.12, 0.0)
	var c := c_of(dg.hero_pos)
	var to: Vector3 = dg.hero_pos + across() * (move_toward(c, want, 2.5 * dt) - c)
	dg.hero_pos = to
	var right := Basis(Vector3.UP, dg.hero_yaw).x.dot(across())
	dg.hero.rotation.z = lerpf(dg.hero.rotation.z, -tilt * right * 0.42, minf(dt * 9.0, 1.0))


func _fall(side: float) -> void:
	dg.sfx.play("break", -6.0, 0.0, 0.8)
	dg.hero.rotation.z = 0.0
	tell().say("", false)
	if dg.throw_hero(across() * side) or dg.throw_hero(across() * -side):
		dg.hero.play(&"jump")
		_over("fell")
	else:
		tilt = side * 0.6  # no drop here: only a stumble
		dg.hero.play(&"stagger")


func _show() -> void:
	var gust := {}
	for b: Dictionary in _blows:
		if not b.has("w"):
			gust = b
	if gust.is_empty():
		tell().hide_tell()
		wind(0.0, 0.0)
	else:
		var k := 1.0 - clampf(gust.left / gust.total, 0.0, 1.0)
		wind(gust.push, k)
		if gust.landed:
			tell().hide_tell()
		else:
			tell().show_tell(letter_of(-gust.push), gust.left, gust.total, window(gust.total), perfect(gust.total))
	var a := absf(tilt)
	var col := Color("#E6D9B8").lerp(Color("#E8702A"), smoothstep(0.35, 0.65, a)).lerp(Color("#C81E1E"), smoothstep(0.65, 0.95, a))
	var seen := side_of("R")
	dg.ui.bar(id, 0.5 + 0.5 * tilt * (seen if seen != 0.0 else 1.0), {"mark": true, "color": col, "label": "BALANCE", "lo": 0.32, "hi": 0.68, "band": Color(0.55, 0.48, 0.38)})
	if tries < 3:
		dg.ui.help(id, "HOLD RUN TO RUN: THE LOG ROLLS FASTER" if Look.touch() else "HOLD SHIFT TO RUN: THE LOG ROLLS FASTER")


# ---------------------------------------------------------------- the weights

## A weight swings through the beam's line twice a period. While the hero stands in its way, its next pass is a blow.
func _swing(dt: float) -> void:
	for w: Dictionary in _weights:
		var ph: float = _time / w.period * TAU + w.flip
		var side := cos(ph)  # the way it swings, +c or -c
		var to_go := fposmod(-ph, PI) / TAU * float(w.period)
		if to_go > w.far + 0.05:  # it has just gone through
			if absf(s_of(dg.hero_pos) - w.s) < 7.0 and active:
				dg.sfx.play("whoosh", -14.0, 0.05, 0.6)
			if w.get("bounce", false):  # parried: it goes back the way it came
				w.bounce = false
				w.flip = float(w.flip) + PI
				side = -side
		w.far = to_go
		var near: bool = active and not dg.air and absf(s_of(dg.hero_pos) - w.s) < REACH
		if near and (w.blow as Dictionary).is_empty() and not w.get("bounce", false) and to_go > 0.12 and to_go < float(w.period) * 0.4:
			w.blow = {"push": signf(side), "left": to_go, "total": float(w.period) * 0.5, "ting": false, "landed": false, "n": _n, "w": w}
			_n += 1
			_blows.append(w.blow)
		elif not (w.blow as Dictionary).is_empty():
			if w.blow.landed:
				w.blow.left -= dt
			elif not near:
				_blows.erase(w.blow)
				w.blow = {}
			elif to_go > w.blow.left + 0.05:
				w.blow.left = 0.0
			else:
				w.blow.left = to_go
		var a := sin(_time / float(w.period) * TAU + float(w.flip)) * SWING
		(w.node as Node3D).basis = Basis(ahead(), -a) if along_x else Basis(ahead(), a)


# ---------------------------------------------------------------- the robot

## Its hands on the log, whatever it is walking to: it leans the drift out and answers as --answer says.
func _robot() -> void:
	if dg.bot == null:
		return
	var mode := robot()
	_robot_lean = -signf(tilt) if absf(tilt) > 0.15 + dg.bot.slack() and mode != "miss" and _blows.all(func(b): return b.left > window(b.total)) else 0.0
	for b: Dictionary in _blows.duplicate():
		if b.left <= robot_at(b.total, b.n):
			_answer(b.push if mode == "wrong" else -b.push, true)


func bot_hint() -> Dictionary:
	if solved() or not steers:
		return {}
	if active:
		# A check of its answers (--answer=) stands still under a weight till it has come, instead of slipping by between two.
		if robot() != "hand" and _weights.any(func(w): return not w.get("met", false) and absf(s_of(dg.hero_pos) - w.s) < REACH * 0.7):
			return {"do": "wait"}
		# A break in the beam: jump it from its edge.
		var s := s_of(dg.hero_pos) + way() * 0.35
		var p := at(s)
		var here := false
		for r: Rect2 in _beams:
			here = here or r.has_point(Vector2(p.x, p.z))
		if not here and s > 0.0 and s < span():
			return {"do": "jump", "dir": ahead() * way()}
	return {"do": "go", "at": beyond()}

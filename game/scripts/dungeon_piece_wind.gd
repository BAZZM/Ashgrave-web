extends "res://scripts/dungeon_crossing.gd"
## The wind (docs/DUNGEONS.md, "Movement pieces"): a walkway with rails missing in places, and gusts across it on a beat.
## The paper hung over it lifts, the ring closes, then it blows and takes the hero sideways. The answer is the duel's
## block: SPACE or E held (a thumb held on the right half of a touch screen) stands fast, but does not walk; braced on the
## beat it is a perfect block, and the hero walks on through the gust. A post keeps the wind off, and so does a rail.
##
## The room wants `floor: false` with the walkway as `strips`, those with a rail marked `"rail": true` (this draws them).
## Data:
##   rect     [centre x, centre z, width, depth] of the walkway, absolute
##   pattern  the sides it blows from, in order, "L" and "R" as seen looking ahead (-z, or +x) ("L")
##   every    seconds from one gust to the next (2.8)
##   tell     seconds the paper lifts before it blows (1.1)
##   blow     seconds it blows (0.7)
##   push     how fast it carries, share of the walk (0.9)
##   pace     walking speed in the wind, share of the walk (0.65)
## A hero caught running is thrown CAUGHT times as far.
##   posts    [[dx, dz], ...] from the middle of `rect`: shelter within SHELTER along the way
##   xp       Agility for the first crossing (60; 8 for each later one)

const SHELTER := 0.8
## The duel's perfect block (run.gd perfect_block), and a little for a touch screen.
const FRESH := 0.2
const CAUGHT := 1.6

var _left := 0.0
var _n := 0
var _brace := false
var _since := 9.0
var _ting := false
var _through := false
var _graded := false
var _posts: Array = []
var _throw := 1.0


func setup(_dungeon, _data: Dictionary) -> void:
	steers = true
	area = dg.plan.rect_of(data.rect)
	along_x = area.size.x > area.size.y
	floor_y = float(dg.plan.rooms[room].y)
	var m := area.get_center()
	for p: Array in data.get("posts", []):
		_posts.append(Vector3(m.x + float(p[0]), floor_y, m.y + float(p[1])))
	_dress()


func _dress() -> void:
	var rail: Array = []
	for s: Dictionary in dg.plan.surfs:
		if s.room != room or not s.rail:
			continue
		var r: Rect2 = s.rect
		var length := r.size.x if along_x else r.size.y
		var from := s_of(Vector3(r.position.x, 0, r.position.y))
		for side in [-1.0, 1.0]:
			var c: float = side * (half() - 0.05)
			for h in [0.5, 0.95]:
				rail.append(Transform3D(Basis.from_scale(Vector3(length, 0.07, 0.07) if along_x else Vector3(0.07, 0.07, length)), at(from + length * 0.5, c) + Vector3.UP * h))
			var n := maxi(int(length / 1.5), 1)
			for i in n + 1:
				rail.append(Transform3D(Basis.from_scale(Vector3(0.11, 1.05, 0.11)), at(from + 0.06 + (length - 0.12) * i / n, c) + Vector3.UP * 0.5))
	for p: Vector3 in _posts:
		rail.append(Transform3D(Basis.from_scale(Vector3(0.34, 3.0, 0.34)), p + Vector3.UP * 1.5))
	# A line over the walkway for the paper to hang on, on its own poles.
	var strips: Array = []
	var bays := maxi(roundi(span() / 3.0), 1)
	for i in bays + 1:
		var s := clampf(span() * i / bays, 0.1, span() - 0.1)
		rail.append(Transform3D(Basis.from_scale(Vector3(0.05, 0.05, half() * 2.0) if along_x else Vector3(half() * 2.0, 0.05, 0.05)), at(s) + Vector3.UP * 3.1))
		for side in [-1.0, 1.0]:
			rail.append(Transform3D(Basis.from_scale(Vector3(0.1, 3.4, 0.1)), at(s, side * (half() - 0.05)) + Vector3.UP * 1.45))
		for k in 3:
			strips.append(at(s, (k - 1) * half() * 0.55) + Vector3.UP * 3.1)
	var wood := batch(_box_mesh(Vector3.ONE), rail.size(), dg.build.mat("wood"))
	for i in rail.size():
		wood.multimesh.set_instance_transform(i, rail[i])
	hang(strips)


func _tell_time() -> float:
	return float(data.get("tell", 1.1))


func _blow_time() -> float:
	return float(data.get("blow", 0.7))


func _push_now() -> float:
	var p := str(data.get("pattern", "L"))
	return 1.0 if p[_n % p.length()] == "L" else -1.0


func _numbers() -> String:
	return "fresh_ms=%d tell_ms=%d blow_ms=%d every_ms=%d push=%.2f agility=%d" % [roundi(_fresh() * 1000.0), roundi(_tell_time() * 1000.0), roundi(_blow_time() * 1000.0),
		roundi(float(data.get("every", 2.8)) * 1000.0), float(data.get("push", 0.9)), Run.skill("agility")]


func _fresh() -> float:
	return FRESH * _agility() + (float(Tune.READ.touch_bonus) if Look.touch() else 0.0)


## The beat begins anew with each crossing, so it can be learned.
func _begin() -> void:
	_n = 0
	_next()
	_left = _tell_time() + 0.5
	dg.ui.help(id, "HOLD THE RIGHT SIDE TO BRACE" if Look.touch() else "HOLD SPACE TO BRACE")
	_hold()


func _next() -> void:
	_left = maxf(float(data.get("every", 2.8)) - _blow_time(), _tell_time())
	_ting = false
	_through = false
	_graded = false


func _hold() -> void:
	var stick: Vector2 = dg.stick
	dg.grab(self, {"walk": true})
	dg.stick = stick


func _finish(_how: String) -> void:
	_quiet()


func on_cancel() -> void:
	_quiet()


func _quiet() -> void:
	tell().hide_tell()
	wind(0.0, 0.0)
	dg.ui.clear(id)
	dg.release(self)
	if _brace:
		_brace = false
		dg.hero.play(&"idle")


func _sheltered() -> bool:
	for p: Vector3 in _posts:
		if absf(s_of(dg.hero_pos) - s_of(p)) < SHELTER:
			return true
	return false


func tick(dt: float) -> void:
	if stilled():
		return
	_track(dt)
	if not active:
		return
	if dg.grabbed() == null and not dg.air:
		_hold()
	var held := _held()
	if held and not _brace:
		_since = 0.0
		dg.hero.play(&"block")
		dg.sfx.play("block", -14.0, 0.05, 0.8)
	elif _brace and not held:
		dg.hero.play(&"idle")
	_brace = held
	_since += dt
	var was := _left
	_left -= dt
	var t := _tell_time()
	if was > t and _left <= t:
		dg.sfx.play("tell", -4.0, 0.0)
	if not _ting and _left <= _fresh():
		_ting = true
		ting()
	if was > 0.0 and _left <= 0.0:
		dg.sfx.play("whoosh", 0.0, 0.05, 0.6)
		_land()
	elif _left < 0.0 and _brace and not _graded:
		_graded = true
		note("late", _left)
		dg.sfx.layer("L6")
	if _left <= -_blow_time():
		if not _graded:
			note("miss", _left)
		_n += 1
		_next()
	if _left > 0.0 and _left <= t:
		tell().show_tell("", _left, t, _fresh(), _fresh())
	else:
		tell().hide_tell()
	wind(_push_now(), 1.0 if _left <= 0.0 else clampf(1.0 - _left / t, 0.0, 0.9))


func _land() -> void:
	_throw = CAUGHT if dg.gait > float(data.get("pace", 0.65)) * 1.15 else 1.0
	if _sheltered():
		_graded = true
		note("held", 0.0, "src=post")
	elif _brace:
		_graded = true
		_through = _since <= _fresh()
		note("perfect" if _through else "ok", _since)
		dg.sfx.layer("L3" if _through else "L6")
		tell().say("THROUGH IT" if _through else "HELD", true)
		if _through:
			dg.hero.flash(Color(1.0, 0.82, 0.35))
			hitstop()


func _held() -> bool:
	if dg.bot != null:
		if robot() == "hand":
			return not _through and _left > -_blow_time() and _left <= dg.bot.hand(self, _fresh() * 0.5, _n)
		var early := robot() != "late" and _left > 0.0 and _left <= (0.1 if robot() != "ok" else 0.5)
		return robot() != "miss" and not _through and (early or (_left <= 0.0 and _left > -_blow_time() and not (robot() == "late" and _left > -0.1)))
	return Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E) or dg.ui._touch != -1


## Braced, the hero stands; in the open, the gust carries.
func steer(dir: Vector3, _dt: float) -> Vector3:
	if not active or dg.air:
		return dir
	dir *= float(data.get("pace", 0.65))
	if _through:
		return dir
	if _brace:
		return Vector3.ZERO
	if _left > 0.0 or _left < -_blow_time() or _sheltered():
		return dir
	return dir * 0.5 + across() * _push_now() * float(data.get("push", 0.9)) * _throw


func on_mash() -> void:
	pass  # SPACE is the brace here, not the jump


func bot_hint() -> Dictionary:
	return {} if solved() else {"do": "go", "at": beyond()}

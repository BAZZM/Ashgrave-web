extends "res://scripts/dungeon_crossing.gd"
## The shard gallery (docs/DUNGEONS.md, "The Glass Kiln"): a walkway cut into bands. Blowpipes at the walls of each band
## glow, then loose a sheet of glass across it. The answer is the duel's dodge: a press (SPACE, a click, a tap) is a short
## dash the way the hands push, and for the dodge's own safe time (Duel.DODGE_IFRAME of Duel.DODGE_TIME) the glass goes
## through. Dodges are the duel's charges too (Run.stats().dodge_max, dodge_regen). Caught outside a dodge: hurt, and set
## down again at the end the hero came in by.
##
## The room is the walkway: give it `"pillars": false` and leave two metres of plain floor at each end of `rect`.
## Data:
##   rect     [centre x, centre z, width, depth] of the gallery, absolute; it runs along its longer side
##   lines    the middle of each band, metres from the low end ([1.5, 4.1, ...]); where no band lies the floor is safe
##   thick    how deep a band is along the way (3.0)
##   period   seconds from one sheet of a band to its next (1.2)
##   stagger  seconds a band is behind the one before it (0: the whole run looses as one, a pulse to be dodged in time)
##   pattern  for each band, how many staggers it is behind the first ([0, 1, 2, 3]: a wave that runs up the gallery;
##            have it run at the hero, so that the band a dodge lands in has just loosed)
##   tell     seconds the pipes glow before they loose (0.7)
##   blow     seconds a sheet is in the air (0.12)
##   dmg      share of full health a sheet takes (0.05)
##   pace     walking speed among the glass, share of the walk (0.5); nobody runs on it
## A band is meant to be a test of the dodge and not of patience: at these numbers it cannot be walked through between
## two of its sheets (thick / (pace x 5.5 m/s) is as long as the period). A wider, slower band teaches; a gap rests.
##   dash     metres a dodge carries (3.4)
##   calm     true: once crossed the pipes are spent
##   xp       Agility for the first crossing (60)

const Mats := preload("res://scripts/mats.gd")
const HOT := Color("#FFB347")
const GLASS := Color("#8FD1C4")
const SHARDS := 10
## Of a band's marks in the bright batch, after its shards: the top edge of each half of the sheet, and its growing lip.
const EDGES := 4
## Seconds the broken glass is seen falling after a sheet (looks only: it cuts for `blow` and no longer).
const FALL := 0.45
## The sheet's height, and how far from the wall a pipe's mouth is.
const TALL := 2.3
const MOUTH := 0.86

var _now := 0.0
## The dodge: seconds into it (-1: none), its way, and the charges left.
var _dash := -1.0
var _dash_dir := Vector3.ZERO
var _heading := Vector3.FORWARD
var _pushed := false
var _charges := 3.0
## For each band, the sheet last answered (so that one sheet is graded once).
var _graded: Array = []
var _rung: Array = []
var _glow: MultiMeshInstance3D
var _fly: MultiMeshInstance3D
var _pane: MultiMeshInstance3D
var _cleared := false
var _slips := 0
var _blows := 0
var _waited := 0.0


func setup(_dungeon, _data: Dictionary) -> void:
	steers = true
	area = dg.plan.rect_of(data.rect)
	along_x = area.size.x > area.size.y
	floor_y = float(dg.plan.rooms[room].y)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hallmiss="):
			_slips = int(a.trim_prefix("--hallmiss="))
	for i in _lines().size():
		_graded.append(-1)
		_rung.append(-1)
	_charges = _most()
	_dress()


# ---------------------------------------------------------------- its numbers

func _lines() -> Array:
	return data.get("lines", [])


func _thick() -> float:
	return float(data.get("thick", 3.0))


func _period() -> float:
	return float(data.get("period", 1.2))


func _tell_time() -> float:
	return minf(float(data.get("tell", 0.7)), _period() - _blow_time())


func _blow_time() -> float:
	return float(data.get("blow", 0.12))


func _phase(i: int) -> float:
	var st := float(data.get("stagger", 0.0))
	var pat: Array = data.get("pattern", [])
	return st * (float(pat[i % pat.size()]) if not pat.is_empty() else float(i)) + _tell_time() + 0.6


## The dodge's safe time and its length: the duel's, and Agility as it widens every window of the halls.
func _safe() -> float:
	return Duel.DODGE_IFRAME * _agility() + (float(Tune.READ.touch_bonus) if Look.touch() else 0.0)


func _most() -> float:
	return float(Run.stats().get("dodge_max", 3))


## Which sheet of band `i` is next or in the air, and seconds until it is loosed (below 0: in the air).
func _sheet(i: int) -> Array:
	var t := _now - _phase(i)
	if t < 0.0:
		return [0, -t]
	var k := int(floor(t / _period()))
	var into := t - k * _period()
	if into < _blow_time():
		return [k, -into]
	return [k + 1, _period() - into]


## The band the place `s` along the way lies in, -1 for none.
func _band_at(s: float) -> int:
	var lines := _lines()
	for i in lines.size():
		if absf(s - float(lines[i])) < _thick() * 0.5:
			return i
	return -1


func _numbers() -> String:
	return "safe_ms=%d blow_ms=%d tell_ms=%d period_ms=%d bands=%d agility=%d" % [roundi(_safe() * 1000.0), roundi(_blow_time() * 1000.0), roundi(_tell_time() * 1000.0),
		roundi(_period() * 1000.0), _lines().size(), Run.skill("agility")]


# ---------------------------------------------------------------- what it looks like

func _dress() -> void:
	var lines := _lines()
	var pipes: Array = []
	var slabs: Array = []
	for i in lines.size():
		var s := float(lines[i])
		slabs.append(Transform3D(Basis.from_scale(_size(_thick() - 0.12, 0.03, half() * 2.0 - 0.1)), at(s) + Vector3.UP * 0.016))
		for side in [-1.0, 1.0]:
			pipes.append(Transform3D(Basis.from_scale(_size(0.34, 0.34, 0.9)), at(s, side * (half() - 0.4)) + Vector3.UP * 1.25))
			pipes.append(Transform3D(Basis.from_scale(_size(0.5, 1.1, 0.3)), at(s, side * (half() - 0.12)) + Vector3.UP * 0.55))
	var floor_m := batch(_box_mesh(Vector3.ONE), slabs.size(), dg.build.mat(tone("glass_floor", GLASS.darkened(0.55))))
	for i in slabs.size():
		floor_m.multimesh.set_instance_transform(i, slabs[i])
	var pipe_m := batch(_box_mesh(Vector3.ONE), pipes.size(), dg.build.mat("wood"))
	for i in pipes.size():
		pipe_m.multimesh.set_instance_transform(i, pipes[i])
	# The glow of a band's pipes (two mouths and a line on the floor); the sheet each pair blows, clear glass seen through;
	# and what is bright of it: its edges, and its shards once it has broken.
	_glow = batch(_box_mesh(Vector3.ONE), lines.size() * 3, dg.build.mat("light"))
	var clear: StandardMaterial3D = Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED})
	clear.albedo_color = Color(GLASS, 0.42)
	_pane = batch(_box_mesh(Vector3.ONE), lines.size() * 2, clear)
	var bright: StandardMaterial3D = Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED})
	bright.albedo_color = GLASS.lerp(Color.WHITE, 0.6)
	_fly = batch(_box_mesh(Vector3.ONE), lines.size() * (SHARDS + EDGES), bright)
	_show()


## A size given along the way, up, and across it.
func _size(along_m: float, up: float, across_m: float) -> Vector3:
	return Vector3(along_m, up, across_m) if along_x else Vector3(across_m, up, along_m)


func _show() -> void:
	var lines := _lines()
	var quiet := stilled()
	var none := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var reach := half() - MOUTH
	for i in lines.size():
		var s := float(lines[i])
		var sh := _sheet(i)
		var left := float(sh[1])
		var on := not quiet and int(sh[0]) >= 0
		var k := 0.0 if not on else (1.0 if left <= 0.0 else clampf(1.0 - left / _tell_time(), 0.0, 1.0))
		# In the air it is as deep as the band: what cuts is seen. `run` is how far through its time it is.
		var run := clampf(-left / _blow_time(), 0.0, 1.0) if on and left <= 0.0 else -1.0
		var deep := 0.07 if run < 0.0 else lerpf(0.4, _thick() - 0.3, sqrt(run))
		var n := i * (SHARDS + EDGES) + SHARDS
		for j in 2:
			var side := -1.0 if j == 0 else 1.0
			_glow.multimesh.set_instance_transform(i * 3 + j, none if k <= 0.0 else Transform3D(Basis.from_scale(_size(0.2 + 0.2 * k, 0.2 + 0.2 * k, 0.12)), at(s, side * (half() - 0.86)) + Vector3.UP * 1.25))
			# Each pipe blows its half of the sheet out from the wall; the two meet as they loose.
			var far := reach * k
			var mid := at(s, side * (reach - far * 0.5))
			_pane.multimesh.set_instance_transform(i * 2 + j, none if k <= 0.02 else Transform3D(Basis.from_scale(_size(deep, TALL * (0.35 + 0.65 * k), far)), mid + Vector3.UP * 1.25))
			_fly.multimesh.set_instance_transform(n + j, none if k <= 0.02 else Transform3D(Basis.from_scale(_size(deep + 0.03, 0.05, far)), mid + Vector3.UP * (1.25 + TALL * (0.35 + 0.65 * k) * 0.5)))
			_fly.multimesh.set_instance_transform(n + 2 + j, none if k <= 0.02 or run >= 0.0 else Transform3D(Basis.from_scale(_size(0.1, TALL * (0.35 + 0.65 * k), 0.06)), at(s, side * (reach - far)) + Vector3.UP * 1.25))
		# The line on the floor grows in from both walls and meets as the pipes loose.
		_glow.multimesh.set_instance_transform(i * 3 + 2, none if k <= 0.0 else Transform3D(Basis.from_scale(_size((_thick() - 0.3) * (0.25 + 0.75 * k), 0.02, half() * 2.0 * k)), at(s) + Vector3.UP * 0.04))
		# Broken, it flies the band's width and falls.
		var since := -1.0
		if run >= 0.0:
			since = 0.0
		elif on and int(sh[0]) >= 1 and _period() - left - _blow_time() < FALL:
			since = _period() - left - _blow_time()
		for j in SHARDS:
			var t := none
			if since >= 0.0:
				var c := (fposmod(j * 0.37 + i * 0.21, 1.0) * 2.0 - 1.0) * half() * 0.95 * (1.0 if j % 2 == 0 else -1.0) * (0.3 + 0.7 * maxf(run, 0.0) if run >= 0.0 else 1.0)
				var a := fposmod(j * 0.61 + i * 0.13, 1.0) - 0.5
				var y := maxf(0.35 + fposmod(j * 0.43, 1.0) * 1.7 - 9.0 * since * since, 0.05)
				var size := 1.0 - since / FALL
				t = Transform3D(Basis(Vector3.UP, j * 1.3 + since * 7.0) * Basis(Vector3.RIGHT, j * 0.9 + since * 5.0) * Basis.from_scale(Vector3(0.03, 0.6, 0.26) * size), at(s + a * (_thick() - 0.4), c) + Vector3.UP * y)
			_fly.multimesh.set_instance_transform(i * SHARDS + i * EDGES + j, t)


# ---------------------------------------------------------------- crossing it

## The pipes begin anew with each crossing, so the order can be learned.
func _begin() -> void:
	_now = 0.0
	_dash = -1.0
	_blows = 0
	_waited = 0.0
	for i in _graded.size():
		_graded[i] = -1
		_rung[i] = -1
	_hold()


func begin_help() -> void:
	dg.ui.help(id, "TAP TO DODGE THROUGH THE GLASS" if Look.touch() else "SPACE TO DODGE THROUGH THE GLASS")


func _hold() -> void:
	begin_help()
	var stick: Vector2 = dg.stick
	dg.grab(self, {"walk": true})
	dg.stick = stick


func _finish(_how: String) -> void:
	_quiet()


func on_cancel() -> void:
	_quiet()


func _quiet() -> void:
	tell().hide_tell()
	dg.ui.clear(id)
	dg.release(self)
	_dash = -1.0


func tick(dt: float) -> void:
	if stilled():
		# Spent: no half-blown sheet is left standing in the air.
		if not _cleared:
			_cleared = true
			_show()
		return
	if not active and dg.room != room:
		return
	_track(dt)
	_now += dt
	_charges = minf(_charges + dt * float(Run.stats().get("dodge_regen", 0.6)), _most())
	if _dash >= 0.0:
		_dash += dt
		if _dash >= Duel.DODGE_TIME:
			_dash = -1.0
	_show()
	if not active:
		return
	var here := _band_at(s_of(dg.hero_pos))
	# The hands are held only among the glass: on a gap of plain floor a lever can be pulled.
	var among := here >= 0 or _band_at(s_of(dg.hero_pos) - 0.3) >= 0 or _band_at(s_of(dg.hero_pos) + 0.3) >= 0
	if among and dg.grabbed() == null and not dg.air:
		_hold()
	elif not among and dg.grabbed() == self and _dash < 0.0:
		dg.release(self)
		dg.ui.clear(id)
	_sounds()
	if here < 0:
		tell().hide_tell()
	else:
		var sh := _sheet(here)
		var left := float(sh[1])
		if int(sh[0]) >= 0 and left > 0.0 and left <= _tell_time():
			tell().show_tell("", left, _tell_time(), _safe() - _blow_time(), Duel.PERFECT_DODGE)
		else:
			tell().hide_tell()
		if dg.bot != null:
			_robot(here, sh)
		if int(sh[0]) >= 0 and left <= 0.0:
			var safe := _dash >= 0.0 and _dash < _safe()
			if not safe:
				_caught(here)
				return
			if int(_graded[here]) != int(sh[0]):
				_graded[here] = int(sh[0])
				# How long before the sheet the press came: the less, the finer.
				var early := _dash + left
				var fine := early <= Duel.PERFECT_DODGE
				note("perfect" if fine else "ok", early)
				tell().say("THROUGH IT" if fine else "CLEAR", true)
				dg.sfx.layer("L3" if fine else "L6")
				if fine:
					dg.hero.flash(Color(0.6, 0.95, 0.9))
	dg.ui.bar(id, _charges / _most(), {"label": "DODGE"})


## The glow and the ting of each band near the hero, once a sheet.
func _sounds() -> void:
	var s := s_of(dg.hero_pos)
	for i in _lines().size():
		if absf(s - float(_lines()[i])) > _thick() * 1.6:
			continue
		var sh := _sheet(i)
		if int(sh[0]) < 0:
			continue
		var left := float(sh[1])
		var mark := int(sh[0]) * 2 + (1 if left <= 0.0 else 0)
		if left <= 0.0 and int(_rung[i]) < mark:
			_rung[i] = mark
			dg.sfx.play("whoosh", -3.0, 0.08, 1.5)
		elif left > 0.0 and left <= _safe() - _blow_time() and int(_rung[i]) < mark and i == _band_at(s):
			_rung[i] = mark
			ting()


func _caught(band: int) -> void:
	_slips = maxi(_slips - 1, 0)
	note("hit", 0.0, "band=%d" % band)
	dg.hurt(float(data.get("dmg", 0.05)))
	dg.sfx.play("hurt", -2.0, 0.05)
	tell().say("CUT", false)
	var back := at(-1.0) if from_low else at(span() + 1.0)
	_over("hit")
	dg.failed(self)
	dg.place_hero(back)
	_end = -1.0 if from_low else 1.0
	_charges = _most()


## The dodge.
func on_mash() -> void:
	if not active or _dash >= 0.0 or dg.air:
		return
	if _charges < 1.0:
		tell().say("SPENT", false)
		dg.sfx.play("block", -12.0, 0.05, 0.6)
		return
	_charges -= 1.0
	_dash = 0.0
	# The way the hands are pushing; with none, the way the hero faces.
	_dash_dir = _heading if _pushed else Vector3(-sin(dg.hero_yaw), 0, -cos(dg.hero_yaw))
	dg.hero_yaw = atan2(-_dash_dir.x, -_dash_dir.z)
	dg.hero.play(&"dodge", 1)
	dg.sfx.play("dash", -6.0, 0.05)


func steer(dir: Vector3, _dt: float) -> Vector3:
	if not active or dg.air:
		return dir
	if _dash >= 0.0:
		return _dash_dir * minf(float(data.get("dash", 3.4)) / (Duel.DODGE_TIME * dg.SPEED), dg.RUN)
	_pushed = dir.length() > 0.1
	if _pushed:
		_heading = dir.normalized()
	dir = dir.limit_length(1.0) * float(data.get("pace", 0.5))
	if dg.bot != null and _robot_waits(dir):
		return Vector3.ZERO
	return dir


# ---------------------------------------------------------------- the robot's hands

## It dodges the sheet of the band it stands in at its player's moment: the best is the middle of the safe time. A player
## that errs does not press at all; `--hallmiss=<n>` lets the first n sheets through.
func _robot(here: int, sh: Array) -> void:
	var left := float(sh[1])
	if _dash >= 0.0 or _charges < 1.0 or left <= 0.0 or int(sh[0]) < 0:
		return
	var best := (_safe() - _blow_time()) * 0.5
	var when: float = dg.bot.hand(self, best, here * 1000 + int(sh[0]) + tries * 100000)
	if robot() == "miss" or when == -INF:
		return
	if left <= maxf(when, 0.03):
		if _slips > 0:
			return
		if int(_graded[here]) == -2 - int(sh[0]):
			return
		on_mash()


## It does not walk into a band whose glass is in the air or about to be: it stands at the edge as a person would.
func _robot_waits(dir: Vector3) -> bool:
	var s := s_of(dg.hero_pos)
	var here := _band_at(s)
	var go := signf(dir.dot(ahead()))
	if go == 0.0:
		return false
	var next := _band_at(s + go * 0.45)
	if next < 0 or next == here:
		return false
	var sh := _sheet(next)
	if int(sh[0]) < 0:
		return false
	var left := float(sh[1])
	# From plain floor: only with time enough to see it coming and a charge to answer with. From band to band there is
	# nowhere to wait, so it goes on unless the next one's glass is all but in the air.
	if here < 0:
		return left <= 0.35 or _charges < 1.0
	return left <= 0.3


func bot_hint() -> Dictionary:
	return {} if solved() else {"do": "go", "at": beyond(1.2)}

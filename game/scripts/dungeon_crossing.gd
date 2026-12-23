extends "res://scripts/dungeon_piece.gd"
## What the movement pieces share (balance, falling_floor, wind; docs/DUNGEONS.md, "Movement pieces"): a stretch of floor
## entered at one end and left at the other, its tries, its tuning lines, the wind's windows (the duel's own numbers), what
## a gust looks and feels like, and the robot's hands.
##
## A piece sets `area`, `along_x` and `floor_y` in setup(), calls _track(dt) first in tick(), and overrides _begin() and
## _finish(). `s` is the way along the stretch in metres from its low end, `c` the way across from its middle line; +c is
## the hero's right hand when looking ahead (-z, or +x on a stretch along x).

const Tune := preload("res://scripts/combat_tune.gd")
const Tell := preload("res://scripts/dungeon_tell.gd")
const Look := preload("res://scripts/look.gd")

## The duel's own windows (duel.gd): the plain parry's before skills and the perfect one's.
const WINDOW := 0.3
const PERFECT := 0.11
const PAPER := Color("#E6D9B8")
const INK := Color("#1B1826")

var area := Rect2()
var along_x := false
var floor_y := 0.0

var active := false
## Entered at the low end (s = 0).
var from_low := true
var clock := 0.0
## The end the hero last stood off it at (-1 low, +1 high, 0 not yet): a leap onto the middle has come from there.
var _end := 0.0
## How often this stretch was begun, over the whole run (saved), and whether it was ever crossed.
var tries := 0
var won := false
## The answers of this crossing: grade -> count, and how each stood to the blow in ms (+ before it, - after).
var grades := {}
var margins: Array = []

var _tell: Control
var _stop := 0
var _streaks: MultiMeshInstance3D
var _strips: MultiMeshInstance3D
var _hung: Array = []
var _modes: PackedStringArray = []


# ---------------------------------------------------------------- where the hero is on it

func span() -> float:
	return area.size.x if along_x else area.size.y


func half() -> float:
	return (area.size.y if along_x else area.size.x) * 0.5


func ahead() -> Vector3:
	return Vector3.RIGHT if along_x else Vector3.BACK


func across() -> Vector3:
	return Vector3.BACK if along_x else Vector3.RIGHT


func s_of(p: Vector3) -> float:
	return p.x - area.position.x if along_x else p.z - area.position.y


func c_of(p: Vector3) -> float:
	var m := area.get_center()
	return p.z - m.y if along_x else p.x - m.x


func at(s: float, c := 0.0) -> Vector3:
	var m := area.get_center()
	return Vector3(area.position.x + s, floor_y, m.y + c) if along_x else Vector3(m.x + c, floor_y, area.position.y + s)


## The way the hero is going: +1 toward the high end of `s`, -1 toward the low one.
func way() -> float:
	if active:
		return 1.0 if from_low else -1.0
	return 1.0 if s_of(dg.hero_pos) < span() * 0.5 else -1.0


## Metres done of the crossing.
func gone() -> float:
	var s := s_of(dg.hero_pos)
	return s if from_low else span() - s


## Just past the far end: where the robot goes.
func beyond(by := 0.5) -> Vector3:
	return at(span() + by if way() > 0.0 else -by)


# ---------------------------------------------------------------- begun, crossed, fallen

## Call first in tick().
func _track(dt: float) -> void:
	var p: Vector3 = dg.hero_pos
	var s := s_of(p)
	var inside := s > 0.0 and s < span() and absf(c_of(p)) <= half() + 0.05
	if not inside and not dg.air and absf(p.y - floor_y) < 0.5:
		_end = -1.0 if s < span() * 0.5 else 1.0
	if not active:
		if inside and not dg.air and absf(p.y - floor_y) < 0.3:
			active = true
			from_low = _end < 0.0 if _end != 0.0 else s < span() * 0.5
			clock = 0.0
			tries += 1
			grades = {}
			margins = []
			line("begin try=%d" % tries)
			_begin()
		return
	clock += dt
	if p.y < floor_y - 1.0:
		_over("fell")
	elif not inside and not dg.air:
		_over("crossed" if (s > span() * 0.5) == from_low else "back")


func _over(how: String) -> void:
	active = false
	if how == "back" and clock < 0.6:  # a foot on the end of it, no more
		tries -= 1
		_finish(how)
		return
	var first := how == "crossed" and tries == 1 and not won
	line("result=%s tries=%d first=%d t=%.1f gusts=%d perfect=%d ok=%d held=%d late=%d miss=%d wrong=%d margins=%s %s" % [how, tries, int(first), clock,
		margins.size(), int(grades.get("perfect", 0)), int(grades.get("ok", 0)), int(grades.get("held", 0)), int(grades.get("late", 0)), int(grades.get("miss", 0)),
		int(grades.get("wrong", 0)), ",".join(PackedStringArray(margins)) if not margins.is_empty() else "-", _numbers()])
	if how == "back":
		tries -= 1
	_finish(how)
	if how == "fell":
		dg.failed(self)
	elif how == "crossed":
		Run.train("agility", int(data.get("xp", 60)) if not won else 8)
		won = true
		solve()
	store()


func _begin() -> void:
	pass


func _finish(_how: String) -> void:
	pass


## `"calm": true` in its data: once crossed, for good, it does nothing more (a hall whose hero comes back over it).
func stilled() -> bool:
	return won and not active and bool(data.get("calm", false))


## The piece's tuning numbers for its line: "key=value ...".
func _numbers() -> String:
	return ""


## A tuning line of the console (the logs gather them).
func line(text: String) -> void:
	print("HALL piece=%s type=%s %s" % [id, data.type, text.strip_edges()])


func save_state() -> Variant:
	return {"tries": tries, "won": won}


func load_state(state: Variant) -> void:
	if state is Dictionary:
		tries = int(state.get("tries", 0))
		won = bool(state.get("won", false))


# ---------------------------------------------------------------- the windows, as in the duel

## How generous the hall is: the duel's own scale (Tune.READ), by the hall's level on the land's.
func _ease() -> float:
	var lv: Array = Tune.READ.wild_levels
	return lerpf(float(Tune.READ.easy), float(Tune.READ.hard), clampf(inverse_lerp(float(lv[0]), float(lv[1]), float(dg.hall.get("level", 2))), 0.0, 1.0))


## Agility widens every window (+0.6% a level, as it does the duel's dodges).
func _agility() -> float:
	return 1.0 + 0.006 * (Run.skill("agility") - 1)


## Seconds before a blow in which an answer counts, for a tell `total` long.
func window(total: float) -> float:
	var w := float(data.get("window", WINDOW * _ease())) * _agility() + (float(Tune.READ.touch_bonus) if Look.touch() else 0.0)
	return minf(w, total * float(Tune.READ.max_of_windup))


func perfect(total: float) -> float:
	var w := PERFECT * _ease() * _agility() + (float(Tune.READ.touch_bonus) * 0.5 if Look.touch() else 0.0)
	return minf(w, window(total) * float(Tune.READ.perfect_of_window))


func note(grade: String, left: float, extra := "") -> void:
	grades[grade] = int(grades.get(grade, 0)) + 1
	margins.append("%s:%d" % [grade, roundi(left * 1000.0)])
	line("gust=%d grade=%s left_ms=%d %s" % [margins.size(), grade, roundi(left * 1000.0), extra])


# ---------------------------------------------------------------- what it feels like

func tell() -> Control:
	if _tell == null:
		_tell = Tell.new()
		_tell.dg = dg
		dg.ui.add_child(_tell)
	return _tell


func _exit_tree() -> void:
	if _stop > 0:
		Engine.time_scale = 1.0


## The window opens: the duel's "ting" and its buzz.
func ting() -> void:
	dg.sfx.play(str(Tune.READ.ting_sound), float(Tune.READ.ting_db), 0.0, float(Tune.READ.ting_pitch))
	if Look.touch():
		Input.vibrate_handheld(int(Tune.READ.ting_buzz))


## A perfect parry's stop: frozen, then slow, then on, with the camera pushed in. Real seconds, as in the duel (B1).
func hitstop() -> void:
	dg.cam.fov = float(Tune.B1.perfect_fov) + 6.0
	create_tween().set_trans(Tween.TRANS_QUAD).tween_property(dg.cam, "fov", 60.0, 0.45)
	if dg.bot != null:
		return
	_stop += 1
	var mine := _stop
	Engine.time_scale = 0.03
	await get_tree().create_timer(float(Tune.B1.perfect_freeze), true, false, true).timeout
	if mine == _stop and dg.duel == null:
		Engine.time_scale = float(Tune.B1.perfect_slow)
	await get_tree().create_timer(float(Tune.B1.perfect_slow_time) * 0.6, true, false, true).timeout
	if mine == _stop:
		_stop = 0
		if dg.duel == null:
			Engine.time_scale = dg.base_time()


# ---------------------------------------------------------------- what a gust looks like

## A colour of the hall's theme that this piece needs and the hall may not name.
func tone(key: String, c: Color) -> String:
	if not dg.build.theme.has(key):
		dg.build.theme[key] = c
	return key


## Many of one mesh in one draw; world axes (the piece may be turned).
func batch(m: Mesh, n: int, material: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.top_level = true
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


## Boxes that never move, in one draw: [[size, place], ...] in the piece's own axes.
func boxes(list: Array, material: String) -> void:
	var out := batch(_box_mesh(Vector3.ONE), list.size(), dg.build.mat(material))
	for i in list.size():
		out.multimesh.set_instance_transform(i, transform * Transform3D(Basis.from_scale(list[i][0]), list[i][1]))


static func _box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


## Paper strips hung at `points` (world): they lift toward where the next gust blows, before it comes.
func hang(points: Array) -> void:
	_hung = points
	var strip := _box_mesh(Vector3(0.13, 0.7, 0.02) if not along_x else Vector3(0.02, 0.7, 0.13))
	strip.size = Vector3(0.02, 0.7, 0.13) if not along_x else Vector3(0.13, 0.7, 0.02)
	_strips = batch(strip, points.size(), dg.build.mat(tone("paper", PAPER)))
	_streaks = batch(_box_mesh(Vector3(0.9, 0.012, 0.05) if not along_x else Vector3(0.05, 0.012, 0.9)), 12, dg.build.mat("paper"))
	wind(0.0, 0.0)


## Draw the air: `push` is the way it blows across (+1 to +c), `k` how hard, 0 (still) to 1 (blowing).
func wind(push: float, k: float) -> void:
	if _strips == null:
		return
	var axis := ahead() * (1.0 if not along_x else -1.0)
	var now := Time.get_ticks_msec() * 0.001
	for i in _hung.size():
		var a: float = push * k * 1.25 + sin(now * (2.0 + 14.0 * k) + i * 1.7) * (0.05 + 0.13 * k)
		var b := Basis(axis, a)
		if dg.cam != null and (dg.cam.position as Vector3).distance_to(_hung[i]) < 1.6:
			b = Basis.from_scale(Vector3.ZERO)  # not across the lens
		_strips.multimesh.set_instance_transform(i, Transform3D(b, _hung[i] - b.y * 0.35))
	var eye: Vector3 = dg.cam.position if dg.cam != null else Vector3.ZERO
	for i in 12:
		if k < 0.35:
			_streaks.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			continue
		var run := fposmod(now * (3.0 + 7.0 * k) + i * 1.37, 7.0) - 3.5
		var s := s_of(dg.hero_pos) + (fposmod(i * 2.39, 6.0) - 3.0)
		var p := at(s, push * run) + Vector3.UP * (0.5 + fposmod(i * 0.77, 1.9))
		_streaks.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (k if p.distance_to(eye) > 2.0 else 0.0)), p))


# ---------------------------------------------------------------- the player's hands, and the robot's

## The way across (+1, -1, 0) of a swipe as the camera sees it, and the letter that means a way across.
func side_of(letter: String) -> float:
	var d := _look(letter).dot(across())
	return 0.0 if absf(d) < 0.5 else signf(d)


func letter_of(side: float) -> String:
	var best := "L"
	for l in ["R", "U", "D"]:
		if _look(l).dot(across() * side) > _look(best).dot(across() * side) + 0.01:
			best = l
	return best


func _look(letter: String) -> Vector3:
	var right := Vector3(cos(dg.cam_yaw), 0, -sin(dg.cam_yaw))
	var fore := Vector3(-sin(dg.cam_yaw), 0, -cos(dg.cam_yaw))
	return {"L": -right, "R": right, "U": fore}.get(letter, -fore)


## How the robot answers: --answer=<mode>[,<mode>...], one for each try, the last for all that follow: perfect,
## ok, late, miss, wrong, or mix (a person's hand: seeded errors around the perfect moment). "" without a robot, and "hand"
## with no --answer: then the player the robot is (dungeon_bot.gd MODELS) decides each answer, hand().
func robot() -> String:
	if dg.bot == null:
		return ""
	if _modes.is_empty():
		_modes = PackedStringArray(["hand"])
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--answer="):
				_modes = a.trim_prefix("--answer=").split(",")
	return _modes[clampi(tries - 1, 0, _modes.size() - 1)]


## Seconds before the blow at which the robot answers the `n`th gust of this try (-INF: never).
func robot_at(total: float, n: int) -> float:
	match robot():
		"hand":
			return dg.bot.hand(self, perfect(total) * 0.6, n)
		"perfect", "wrong":
			return perfect(total) * 0.6
		"ok":
			return (window(total) + perfect(total)) * 0.5
		"late":
			return -0.03
		"mix":
			var dice := RandomNumberGenerator.new()
			dice.seed = hash("%s %d %d" % [id, tries, n])
			return -INF if dice.randf() < 0.07 else perfect(total) * 0.7 + dice.randfn(0.0, 0.11)
	return -INF

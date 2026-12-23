extends "res://scripts/dungeon_piece.gd"
## What the combat pieces share (sign_lock, deflect, lantern, gate, bells, element, sleeper, shadow): the duel's own
## windows, sounds and brush outside a duel, the shapes they are built of, and their tuning line. Not a piece itself.
##
## Pillar (docs/DUNGEONS.md): a puzzle is one of the fight's verbs used on the room. So no window or force is a number
## of its own here: they are Tune.READ's, asked the way duel.gd `_tune_reading` asks them, with the hall's level in the
## place of the foe's.

const Tune := preload("res://scripts/combat_tune.gd")
const Look := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")
const Fx := preload("res://scripts/fx.gd")
const Read := preload("res://scripts/duel_read.gd")
const DIRS := {"L": Vector2.LEFT, "R": Vector2.RIGHT, "U": Vector2.UP, "D": Vector2.DOWN}
## The figure's slash for a swipe (duel.gd input_swipe `anim_dir`).
const SWING := {"L": -1, "R": 1, "U": 2, "D": 3}
const PAPER := Color("#E8DCC0")

## Wrong or missed answers, when the first was given (the hall's clock, -1 before), and each answer's margin in ms.
var tries := 0
var begun := -1.0
var answers: Array = []
## Test aid, `--hallmiss=<n>`: the robot gets this piece's first n answers wrong, so that its fail path is played.
var slips := 0
var _over: Control


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hallmiss="):
			slips = int(a.trim_prefix("--hallmiss="))
	ready.connect(_thrift, CONNECT_DEFERRED)


## A shadow costs a draw in each of the moon's two splits: only shapes of some bulk throw one. The
## small ones are not drawn from two rooms off either. Figures are left as they are.
const SEEN := 26.0


func _thrift(n: Node = self) -> void:
	for c in n.get_children():
		if c.get_script() != null:
			continue
		if c is GeometryInstance3D:
			var size: Vector3 = c.get_aabb().size
			if size.x * size.y * size.z < 1.2:
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				c.visibility_range_end = SEEN
		_thrift(c)


# ---------------------------------------------------------------- the duel's numbers

## The parry window and its perfect part (seconds) against a blow that winds up for `windup`: [window, perfect].
func windows(windup: float) -> Array:
	var r: Dictionary = Tune.READ
	var lv: Array = r.wild_levels
	var prog := clampf(inverse_lerp(float(lv[0]), float(lv[1]), float(dg.hall.get("level", 1))), 0.0, 1.0)
	var k := lerpf(float(r.easy), float(r.hard), prog)
	var touch := float(r.touch_bonus) if Look.touch() else 0.0
	var win := minf(float(Run.stats().parry_window) * k + touch, windup * float(r.max_of_windup))
	return [win, minf(Duel.PERFECT_PARRY * k + touch * 0.5, win * float(r.perfect_of_window))]


## The element on the blade: an oil's, else the weapon's own (duel.gd _ready).
static func element() -> String:
	var oil: Array = Run.oil()
	return str(oil[0]) if not oil.is_empty() else str(Run.stats().element)


## The start of a tell, the ting of its window opening, a parry: as duel_enemy.gd and duel_fx.gd sound them.
func ting() -> void:
	var r: Dictionary = Tune.READ
	dg.sfx.play(String(r.ting_sound), float(r.ting_db), 0.02, float(r.ting_pitch))
	Input.vibrate_handheld(int(r.ting_buzz))


## Slow motion for `sec` real seconds, as after a parry.
func slow(scale_f: float, sec: float) -> void:
	Engine.time_scale = dg.base_time() * scale_f
	get_tree().create_timer(sec, true, false, true).timeout.connect(func():
		if dg.duel == null:
			Engine.time_scale = dg.base_time())


func hero_clash() -> Vector3:
	return dg.hero.get_clash_point()


## A cut at a thing of the room: the hero's swing, the crescent, the sound of a cut that lands.
func cut_at(p: Vector3, letter: String, heavy := false) -> void:
	dg.hero.play(&"slash", SWING[letter], float(Tune.WEAPON.longsword.swing))
	dg.sfx.layer("L2" if heavy else "L1")
	if Look.cel():
		Fx.slash(dg, p, DIRS[letter], heavy)


## Not into the hero: a facing for the hero and the camera while something is answered.
func face(p: Vector3, dt: float) -> void:
	var to: Vector3 = p - dg.hero_pos
	var yaw := atan2(-to.x, -to.z)
	dg.hero_yaw = lerp_angle(dg.hero_yaw, yaw, minf(dt * 8.0, 1.0))
	dg.cam_yaw = lerp_angle(dg.cam_yaw, yaw, minf(dt * 3.0, 1.0))


# ---------------------------------------------------------------- the record

func clock() -> float:
	return float(dg.run.t)


## A wrong or missed answer.
func wrong() -> void:
	tries += 1
	dg.failed(self)


func begin_clock() -> void:
	if begun < 0.0:
		begun = clock()


## The tuning line, for tools/dungeon_log.js: HALL piece=<id> type=<t> ... first=<solved with no wrong answer> t=<s from the first answer>.
func log_line(result: String, more := {}) -> void:
	var parts := PackedStringArray(["HALL piece=%s type=%s result=%s tries=%d first=%s t=%.1f" % [id, str(data.type), result, tries, tries == 0, clock() - begun if begun >= 0.0 else 0.0]])
	for k in more:
		parts.append("%s=%s" % [k, str(more[k])])
	if not answers.is_empty():
		parts.append("ms=" + ",".join(PackedStringArray(answers.map(func(a): return str(a)))))
	print(" ".join(parts))


## The robot's next answer is to be a wrong one (`--hallmiss`).
func slip() -> bool:
	if slips <= 0:
		return false
	slips -= 1
	return true


# ---------------------------------------------------------------- shapes

func paper() -> Material:
	return _own("paper", PAPER)


func ink() -> Material:
	return dg.build.mat("dark")


func red() -> Material:
	return _own("red", Color(0.82, 0.05, 0.04), true)


## A flat colour the hall's theme has not, one of each a floor (Mats' own std would grey it in the cel look).
func _own(key: String, c: Color, glow := false) -> Material:
	if (dg.theme as Dictionary).has(key):
		return dg.build.mat(key)
	var kept: Dictionary = dg.get_meta("verb_mats", {})
	if not kept.has(key):
		var m: StandardMaterial3D = Mats.fresh({"albedo_color": c, "roughness": 0.95, "cull_mode": BaseMaterial3D.CULL_DISABLED})
		m.albedo_color = c
		if glow:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		kept[key] = m
		dg.set_meta("verb_mats", kept)
	return kept[key]


## A place of this piece's room, from the data's [dx, dz] or [dx, dz, height over the floor].
func spot(off: Array) -> Vector3:
	var p: Vector3 = dg.plan.spot(room, off)
	return p + Vector3(0, float(off[2]) if off.size() > 2 else 0.0, 0)


## A node at a place of the hall, whatever this piece's own place and yaw.
func node_at(p: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	n.top_level = true
	add_child(n)
	n.position = p
	n.rotation.y = yaw
	return n


## Many boxes of one material in one draw: [[size, middle], ...] or with a third entry, a turn about z in degrees,
## and a fourth, one about y.
func boxes(parent: Node3D, list: Array, material: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = list.size()
	for i in list.size():
		var b: Array = list[i]
		var turn := Basis(Vector3.BACK, deg_to_rad(float(b[2]) if b.size() > 2 else 0.0))
		if b.size() > 3:
			turn = Basis(Vector3.UP, deg_to_rad(float(b[3]))) * turn
		mm.set_instance_transform(i, Transform3D(turn * Basis.from_scale(b[0]), b[1]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	parent.add_child(mi)
	return mi


## The brush stroke of the tells (duel_read.gd brush) as a flat shape in the xy plane, 1 long, pointing up. Shared.
static var _stroke_mesh: ArrayMesh


static func stroke_mesh() -> ArrayMesh:
	if _stroke_mesh == null:
		var pts := PackedVector2Array([Vector2(-0.035, -0.5), Vector2(-0.09, 0.0), Vector2(-0.1, 0.22), Vector2(-0.19, 0.2), Vector2(0, 0.5),
			Vector2(0.19, 0.2), Vector2(0.1, 0.22), Vector2(0.09, 0.0), Vector2(0.035, -0.5)])
		var v := PackedVector3Array()
		var nrm := PackedVector3Array()
		for i in Geometry2D.triangulate_polygon(pts):
			v.append(Vector3(pts[i].x, pts[i].y, 0))
			nrm.append(Vector3.BACK)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nrm
		_stroke_mesh = ArrayMesh.new()
		_stroke_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _stroke_mesh


## A brush stroke in the room, pointing the way of its swipe as seen from in front (+z of `parent`).
func stroke(parent: Node3D, letter: String, at: Vector3, length: float, material: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = dg.build.mesh(stroke_mesh(), parent, at, material)
	mi.rotation.z = {"U": 0.0, "L": PI * 0.5, "D": PI, "R": -PI * 0.5}[letter]
	mi.scale = Vector3.ONE * length
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## `n` upright marks on a paper slip, for "first, second, third": read from either side. One draw for each material.
func tally(parent: Node3D, n: int, at: Vector3, k := 1.0) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	boxes(node, [[Vector3(0.16 + 0.15 * n, 0.42, 0.02) * k, Vector3.ZERO]], paper())
	var marks: Array = []
	for i in n:
		marks.append([Vector3(0.06, 0.3, 0.04) * k, Vector3((i - (n - 1) * 0.5) * 0.15, 0, 0) * k, -8.0])
	boxes(node, marks, ink())
	return node


# ---------------------------------------------------------------- drawing over the room (the tell of a bolt)

class Over extends Control:
	var piece
	var clock := 0.0

	func _process(delta: float) -> void:
		clock += delta
		visible = piece.dg.duel == null and piece.dg.hud.screen == ""
		queue_redraw()

	func _draw() -> void:
		piece.draw_over(self, size)

	func words(text: String, at: Vector2, px: int, col: Color) -> void:
		var h: WorldHud = piece.dg.hud
		var w := h.text_width(text, px)
		draw_string_outline(h._font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, col.a * 0.85))
		draw_string(h._font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func over_on(on: bool) -> void:
	if on and _over == null:
		var layer := CanvasLayer.new()
		layer.layer = 2
		add_child(layer)
		_over = Over.new()
		_over.piece = self
		_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_over)
		_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif not on and _over != null:
		_over.get_parent().queue_free()
		_over = null


func draw_over(_ci: Control, _s: Vector2) -> void:
	pass


## The duel's tell (duel_read.gd tell) for the stroke `letter` at a place of the room: `left` seconds to go of `span`.
func draw_tell(ci: Control, s: Vector2, at: Vector3, letter: String, left: float, span: float, win: float, perf: float, word: String) -> void:
	if not Run.data.assist or dg.cam.is_position_behind(at):
		return
	var c: Vector2 = dg.cam.unproject_position(at)
	c = Vector2(clampf(c.x, Read.LENGTH * 0.7, s.x - Read.LENGTH * 0.7), clampf(c.y, 200.0, s.y - 260.0))
	var d: Vector2 = DIRS[letter] * Read.LENGTH * 0.5
	if left > win:
		var fill := clampf((span - left) / maxf(span - win, 0.01), 0.0, 1.0)
		Read.brush(ci, c - d, c + d, Read.WIDTH, Color(Read.INK, 0.35), 0.0)
		Read.brush(ci, c - d, (c - d).lerp(c + d, maxf(fill, 0.08)), Read.WIDTH * 0.8, Color(Read.BONE, 0.45 + 0.4 * fill))
	else:
		var flash := clampf(1.0 - (win - left) / 0.12, 0.0, 1.0)
		Read.brush(ci, c - d * (1.0 + 0.1 * flash), c + d * (1.0 + 0.24 * flash), Read.WIDTH * (1.15 + 0.25 * flash), Read.BONE.lerp(Color.WHITE, 0.5 + 0.5 * sin(float(ci.get("clock")) * 30.0)))
		if left <= perf:
			Read.brush(ci, (c - d).lerp(c + d, 0.15), (c - d).lerp(c + d, 0.8), Read.WIDTH * 0.35, Read.BLOOD, 0.0)
		if flash > 0.0:
			ci.draw_arc(c, 40.0 + 140.0 * (1.0 - flash), 0, TAU, 48, Color(Read.BONE, flash), 4.0, true)
	ci.call(&"words", word, c + Vector2(0, Read.LENGTH * 0.5 + 34.0 if d.x == 0.0 else 70.0), 26, Read.BONE)

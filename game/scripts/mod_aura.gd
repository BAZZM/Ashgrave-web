extends Node3D
## The sorcery aura: ink wisps, invented brush marks, ember motes and a brush ring around a figure, more of each as the
## sorcery level rises. No class_name: `load("res://scripts/mod_aura.gd")` at the point of use (never preload: nothing
## of this is wanted until a figure wears one). To see it: `--aura=LEVEL` (or `--aura=auto`, the save's sorcery level) as
## a game argument puts one on every hero rig (rig_visual.gd); `--aura=75:calm`, `:safe` force those two modes.
##
## One MultiMesh of quads with one material (Mats `fxaura`, where the motion is: no script runs per quad or per frame)
## and one 256x256 one-channel atlas drawn here once. So one draw call, at most 41 quads.
##
## Tiers, by level as a share of the top level (`plan`):
##   0  below 10%   nothing (for_level gives null)
##   1  from 10%    3-4 slow ink wisps curling up from the feet
##   2  from 35%    5-7 wisps, 2-3 small sigils circling at the waist
##   3  from 65%    8-10 wisps, 3-4 sigils, 6-12 ember motes, a brush ring on the ground
##   4  from 90%    12-14 wisps, 4-5 sigils, 14-18 embers, two rings, the great sigil behind the figure
## The marks are invented shapes (arcs, hooks, waves, ticks), not writing.
## Reduced flashing (save key `calm`): the shader's `calm` (slower, steady, fainter). Safe quality: tier 2 at most and
## half the quads. Both are read when the aura is built and looked at again once a second, since the pause menu changes
## them while a figure stands.

const Mats := preload("res://scripts/mats.gd")

const INK := Color("#0E0C0B")
const DEEP := Color("#3A3633")
const EMBER := Color("#FF6A1A")
const BLOOD := Color("#B3121B")
const TIERS := [0.10, 0.35, 0.65, 0.90]
const NODE_NAME := "ModAura"
const W := 256

static var _atlas: ImageTexture
static var _quad: QuadMesh

## The figure's height in its parent's units: the aura is drawn in figure heights and scaled by this.
var height := 1.8
var _level := 0
var _max := 99
var _key := ""
var _mmi: MultiMeshInstance3D
var _force_calm := false
var _force_safe := false


# ---------------------------------------------------------------- the entries

## REAL WIRING: the level the hero's aura is drawn at. The one place the sorcery skill is read.
static func level_for_hero() -> int:
	return Run.skill("sorcery")


## An aura for `level` of `max_level`, or null when the level shows none.
static func for_level(level: int, max_level: int) -> Node3D:
	if int(plan(level, max_level, false).tier) < 1:
		return null
	var a: Node3D = (load("res://scripts/mod_aura.gd") as GDScript).new()
	a.name = NODE_NAME
	a.call(&"set_level", level, max_level)
	return a


## Put the aura for `level` on a figure (its root: a RigVisual), replacing the one it has; null (and none left on it)
## when the level shows none. `figure_height` in the figure's own units.
static func attach_to(rig_visual: Node3D, level: int, figure_height := 1.8) -> Node3D:
	var old := rig_visual.get_node_or_null(NODE_NAME)
	if old != null:
		rig_visual.remove_child(old)
		old.free()
	var a := for_level(level, Craft.MAX_LEVEL)
	if a == null:
		return null
	a.set(&"height", figure_height)
	rig_visual.add_child(a)
	return a


## Debug (`--aura=`): "auto", or a level, then `:calm` and `:safe` to force those modes.
static func attach_arg(rig_visual: Node3D, arg: String, figure_height := 1.8) -> void:
	var parts := arg.split(":")
	var level := level_for_hero() if parts[0] == "auto" else int(parts[0])
	var a := attach_to(rig_visual, level, figure_height)
	if a != null:
		a.call(&"force", "calm" in parts, "safe" in parts)
	print("AURA level=%d %s" % [level, "none" if a == null else str(a.call(&"debug_state"))])


static func release() -> void:
	_atlas = null
	_quad = null


## What a level shows: {tier, wisps, sigils, embers, rings, great, k} (k: 0..1 through the whole range, for sizes).
static func plan(level: int, max_level: int, safe: bool) -> Dictionary:
	var f := clampf(float(level) / float(maxi(max_level, 1)), 0.0, 1.0)
	var tier := 0
	for t in TIERS:
		if f >= float(t):
			tier += 1
	var p := {"tier": tier, "wisps": 0, "sigils": 0, "embers": 0, "rings": 0, "great": 0, "k": f}
	if tier == 0:
		return p
	# How far through its tier the level is: the counts step up inside a tier, every few levels.
	var lo: float = TIERS[tier - 1]
	var hi: float = TIERS[tier] if tier < 4 else 1.0
	var u := clampf((f - lo) / (hi - lo), 0.0, 1.0)
	p.wisps = [0, 3, 5, 8, 12][tier] + int(floor(u * [0.0, 1.99, 2.99, 2.99, 2.99][tier]))
	p.sigils = [0, 0, 2, 3, 4][tier] + int(floor(u * [0.0, 0.0, 1.99, 1.99, 1.99][tier]))
	p.embers = [0, 0, 0, 6, 14][tier] + int(floor(u * [0.0, 0.0, 0.0, 6.99, 4.99][tier]))
	p.rings = [0, 0, 0, 1, 2][tier]
	p.great = 1 if tier == 4 else 0
	if safe:
		# Safe quality: the first two tiers only, and half of each (never fewer than two wisps).
		var q := plan(mini(level, int(ceil(TIERS[2] * max_level)) - 1), max_level, false) if tier > 2 else p
		q.wisps = maxi(int(q.wisps) / 2, 2)
		q.sigils = int(q.sigils) / 2
		return q
	return p


func set_level(level: int, max_level: int) -> void:
	_level = level
	_max = max_level
	_rebuild()


func force(calm: bool, safe: bool) -> void:
	_force_calm = calm
	_force_safe = safe
	_rebuild()


func debug_state() -> Dictionary:
	var p := plan(_level, _max, _safe())
	p["quads"] = 0 if _mmi == null else _mmi.multimesh.instance_count
	p["calm"] = _calm()
	p["safe"] = _safe()
	return p


# ---------------------------------------------------------------- building

func _ready() -> void:
	scale = Vector3.ONE * height
	var t := Timer.new()
	t.wait_time = 1.0
	t.timeout.connect(_rebuild)
	add_child(t)
	t.start()


func _calm() -> bool:
	return _force_calm or bool(Run.data.get("calm", false))


func _safe() -> bool:
	return _force_safe or Run.quality_level() == "safe"


func _rebuild() -> void:
	var calm := _calm()
	var safe := _safe()
	var key := "%d/%d/%s/%s" % [_level, _max, calm, safe]
	if key == _key:
		return
	_key = key
	var p := plan(_level, _max, safe)
	var rows := _rows(p)
	if _mmi == null:
		_mmi = MultiMeshInstance3D.new()
		_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mmi.custom_aabb = AABB(Vector3(-1.3, -0.1, -1.3), Vector3(2.6, 1.9, 2.6))
		add_child(_mmi)
	visible = not rows.is_empty()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _quad_mesh()
	mm.instance_count = rows.size()
	for i in rows.size():
		var r: Array = rows[i]
		mm.set_instance_transform(i, r[0])
		mm.set_instance_color(i, r[1])
		mm.set_instance_custom_data(i, r[2])
	_mmi.multimesh = mm
	# Shared, one per mode, never changed after it is made.
	_mmi.material_override = Mats.shaded("fxaura", {"atlas": atlas(), "calm": 1.0 if calm else 0.0}, "fx|aura%d" % int(calm))


## One row per quad: [transform, colour (as drawn: linear), custom (seed, kind, cell, size)]. The far things first (the
## great sigil, the rings), then wisps, sigils and embers: the order they are drawn in.
static func _rows(p: Dictionary) -> Array:
	var rows := []
	var k := float(p.k)
	var rng := RandomNumberGenerator.new()
	var flat := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.012, 0))
	if int(p.great) > 0:
		rows.append([Transform3D.IDENTITY, _lin(INK, 0.85), Color(0.37, 4.0, 8.0, 1.0)])
	for i in int(p.rings):
		var col := _lin(INK if i == 0 else BLOOD, 0.5 if i == 0 else 0.45)
		rows.append([flat, col, Color(0.21 + 0.6 * i, 3.0, 9.0, 0.86 if i == 0 else 0.52)])
	# Each kind draws its seeds from its own run of numbers, so a higher level keeps the lower one's quads and adds to them.
	rng.seed = 44101
	for i in int(p.wisps):
		var s := rng.randf()
		var size := 0.29 + 0.06 * k + 0.05 * rng.randf()
		var col := _lin(INK if i % 4 != 3 else DEEP, 0.78 + 0.18 * k)
		rows.append([Transform3D.IDENTITY, col, Color(s, 0.0, float(i % 4), size)])
	rng.seed = 44102
	var n := int(p.sigils)
	for i in n:
		var s := (float(i) + 0.2 * rng.randf()) / float(n)
		rows.append([Transform3D.IDENTITY, _lin(INK, 0.95), Color(s, 1.0, 4.0 + float(i % 4), 0.11 + 0.03 * k)])
	rng.seed = 44103
	for i in int(p.embers):
		var s := rng.randf()
		var col := _lin(EMBER if i % 5 != 4 else BLOOD, 1.0)
		rows.append([Transform3D.IDENTITY, col, Color(s, 2.0, 0.0, 0.026 + 0.014 * rng.randf())])
	return rows


static func _lin(c: Color, a: float) -> Color:
	var l := c.srgb_to_linear()
	l.a = a
	return l


static func _quad_mesh() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	return _quad


# ---------------------------------------------------------------- the atlas (drawn once)

## The shapes as one intensity map (1 along the middle of a stroke, falling to its edge; the shader cuts it): the top
## half is eight 64 px cells (four wisps, four small sigils), the bottom half the great sigil and the ground ring.
static func atlas() -> ImageTexture:
	if _atlas != null:
		return _atlas
	var buf := PackedFloat32Array()
	buf.resize(W * W)
	# Wisps: a stroke from the foot of the cell, swaying wider as it climbs and thinning to a dry tip.
	for i in 4:
		var amp: float = [0.16, -0.2, 0.12, -0.15][i]
		var freq: float = [1.6, 1.3, 2.2, 1.9][i]
		var pts := PackedVector2Array()
		for j in 33:
			var u := j / 32.0
			pts.append(Vector2(0.5 + amp * sin(u * PI * freq + 0.4 * i) * (0.25 + 0.75 * u), 0.92 - 0.8 * u))
		_stroke(buf, i * 64, 0, 64, pts, 0.07, 0.016, 0.85, 11 + i)
		# The tip curls over, and a fleck has come away beside it.
		var tip := pts[32]
		var side := signf(amp)
		_stroke(buf, i * 64, 0, 64, _arc(tip + Vector2(side * 0.07, 0.0), 0.07, PI if side > 0.0 else 0.0, (PI if side > 0.0 else 0.0) + side * 3.6, 14), 0.022, 0.012, 0.3, 21 + i)
		_stroke(buf, i * 64, 0, 64, PackedVector2Array([Vector2(0.5 - side * 0.24, 0.5), Vector2(0.5 - side * 0.27, 0.41)]), 0.035, 0.012, 0.2, 31 + i)
	# Small sigils (invented marks). 0: a broken ring, a slash through it, a dot.
	_stroke(buf, 0, 64, 64, _arc(Vector2(0.5, 0.5), 0.3, 0.9, 5.6, 28), 0.075, 0.03, 0.6, 41)
	_stroke(buf, 0, 64, 64, PackedVector2Array([Vector2(0.3, 0.8), Vector2(0.52, 0.5), Vector2(0.78, 0.16)]), 0.06, 0.02, 0.5, 42)
	_dot(buf, 0, 64, 64, Vector2(0.8, 0.78), 0.06)
	# 1: a cap, three slanted strokes falling from it, each shorter than the last.
	_stroke(buf, 64, 64, 64, _arc(Vector2(0.5, 0.5), 0.33, 3.5, 5.9, 22), 0.075, 0.03, 0.5, 43)
	for j in 3:
		var x := 0.3 + 0.2 * j
		_stroke(buf, 64, 64, 64, PackedVector2Array([Vector2(x, 0.42), Vector2(x - 0.06, 0.86 - 0.14 * j)]), 0.06, 0.02, 0.4, 44 + j * 7)
	# 2: two arcs back to back, a hook between them, a dot.
	_stroke(buf, 128, 64, 64, _arc(Vector2(0.5, 0.62), 0.34, 3.6, 5.9, 20), 0.075, 0.03, 0.5, 45)
	_stroke(buf, 128, 64, 64, _arc(Vector2(0.5, 0.36), 0.3, 0.5, 2.5, 18), 0.065, 0.03, 0.5, 46)
	_stroke(buf, 128, 64, 64, PackedVector2Array([Vector2(0.56, 0.34), Vector2(0.48, 0.52), Vector2(0.38, 0.56)]), 0.05, 0.02, 0.3, 47)
	_dot(buf, 128, 64, 64, Vector2(0.5, 0.86), 0.055)
	# 3: a wave, two dots over it, a hooked stroke under.
	var wave := PackedVector2Array()
	for j in 25:
		var u := j / 24.0
		wave.append(Vector2(0.14 + 0.72 * u, 0.46 - 0.11 * sin(u * PI * 2.6)))
	_stroke(buf, 192, 64, 64, wave, 0.07, 0.028, 0.6, 48)
	_dot(buf, 192, 64, 64, Vector2(0.36, 0.16), 0.055)
	_dot(buf, 192, 64, 64, Vector2(0.62, 0.2), 0.045)
	_stroke(buf, 192, 64, 64, _arc(Vector2(0.52, 0.68), 0.17, 3.5, 0.6 + TAU, 16), 0.06, 0.022, 0.4, 49)
	# The great sigil: a ring broken at both sides, a crescent and a slash inside it, three tongues, a dot in each gap.
	_stroke(buf, 0, 128, 128, _arc(Vector2(0.5, 0.5), 0.4, 3.5, 5.95, 40), 0.034, 0.012, 0.7, 51)
	_stroke(buf, 0, 128, 128, _arc(Vector2(0.5, 0.5), 0.4, 0.36, 2.8, 40), 0.034, 0.012, 0.7, 52)
	_stroke(buf, 0, 128, 128, _arc(Vector2(0.46, 0.53), 0.2, 1.1, 5.0, 40), 0.04, 0.014, 0.6, 53)
	_stroke(buf, 0, 128, 128, PackedVector2Array([Vector2(0.3, 0.76), Vector2(0.46, 0.55), Vector2(0.6, 0.4)]), 0.032, 0.01, 0.5, 58)
	for j in 3:
		var a := -0.35 - 0.5 * j
		var d := Vector2(cos(a), sin(a))
		_stroke(buf, 0, 128, 128, PackedVector2Array([Vector2(0.5, 0.5) + d * 0.29, Vector2(0.5, 0.5) + d * (0.35 - 0.015 * j)]), 0.026, 0.008, 0.2, 54 + j)
	_dot(buf, 0, 128, 128, Vector2(0.095, 0.53), 0.026)
	_dot(buf, 0, 128, 128, Vector2(0.905, 0.47), 0.026)
	# The ground ring: one loaded stroke most of the way round, running dry, and a thin second arc outside the gap.
	_stroke(buf, 128, 128, 128, _arc(Vector2(0.5, 0.5), 0.36, 0.3, 5.7, 72), 0.05, 0.012, 1.0, 61)
	_stroke(buf, 128, 128, 128, _arc(Vector2(0.5, 0.5), 0.445, 5.3, 7.3, 30), 0.016, 0.007, 0.6, 62)
	var bytes := PackedByteArray()
	bytes.resize(W * W)
	for i in W * W:
		bytes[i] = int(clampf(buf[i], 0.0, 1.0) * 255.0)
	_atlas = ImageTexture.create_from_image(Image.create_from_data(W, W, false, Image.FORMAT_L8, bytes))
	return _atlas


static func _arc(c: Vector2, r: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	return _spiral(c, r, r, a0, a1, n)


static func _spiral(c: Vector2, r0: float, r1: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for j in n + 1:
		var u := float(j) / float(n)
		var a := lerpf(a0, a1, u)
		pts.append(c + Vector2(cos(a), sin(a)) * lerpf(r0, r1, u))
	return pts


static func _dot(buf: PackedFloat32Array, ox: int, oy: int, cell: int, at: Vector2, r: float) -> void:
	_stroke(buf, ox, oy, cell, PackedVector2Array([at, at + Vector2(0.004, 0.004)]), r, r, 0.0, 0)


## A brush stroke along `pts` (in the cell, 0..1), `r0` wide at its start and `r1` at its end (shares of the cell). `dry`
## 0..1: how much the bristles part toward the end (streaks that run with the stroke).
static func _stroke(buf: PackedFloat32Array, ox: int, oy: int, cell: int, pts: PackedVector2Array, r0: float, r1: float, dry: float, salt: int) -> void:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	total = maxf(total * cell, 0.001)
	var run := 0.0
	for i in pts.size() - 1:
		var a := pts[i] * cell
		var b := pts[i + 1] * cell
		var seg := a.distance_to(b)
		var nrm := (b - a).orthogonal().normalized() if seg > 0.0001 else Vector2.RIGHT
		var steps := maxi(int(ceil(seg)), 1)
		for sidx in steps:
			var u := (run + seg * float(sidx) / float(steps)) / total
			var c := a.lerp(b, float(sidx) / float(steps))
			var r := lerpf(r0, r1, u) * cell * (0.7 + 0.3 * smoothstep(0.0, 0.1, u))
			var ri := int(ceil(r * 1.15))
			for py in range(maxi(int(c.y) - ri, 2), mini(int(c.y) + ri + 1, cell - 2)):
				for px in range(maxi(int(c.x) - ri, 2), mini(int(c.x) + ri + 1, cell - 2)):
					var d := Vector2(px + 0.5 - c.x, py + 0.5 - c.y)
					var v := 1.15 - d.length() / r
					if v <= 0.0:
						continue
					if dry > 0.0:
						var lane := int(floor(d.dot(nrm) * 0.8)) + salt * 31
						v *= 1.0 - dry * u * u * fposmod(sin(float(lane) * 12.9898) * 43758.5453, 1.0)
					var at := (oy + py) * W + ox + px
					if v > buf[at]:
						buf[at] = v
		run += seg

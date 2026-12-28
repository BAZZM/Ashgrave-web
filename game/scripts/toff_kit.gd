extends "res://scripts/toff_plan.gd"
## What every builder of the east land draws with: its colours, and the solid shapes (blocks, bars, turned things, rocks, a
## pine, a house, a gate) that go into a chunk's one mesh. It was part of overworld_toff.gd, which has all of this as its
## own; the other regions' builders preload this instead, so that a phone in the Strid Woods does not hold Toffley too.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")

const INK := Color("#0D0F1A")
const INDIGO := Color("#2C3557")
const SLATE := Color("#69768F")
const PAPER := Color("#EFE7D2")
const PINE := Color("#43654C")
const RED := Color("#D23A2A")
const BRASS := Color("#D9A441")
const JADE := Color("#3FE0B0")
const GRIT := Color("#646B80")
const GRIT_LIT := Color("#959DB1")
const TURF := Color("#5E6C3A")
const TILE := Color("#3A4775")


static func _new() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector3Array()]


static func _at(x: float, z: float) -> Vector3:
	return Vector3(x, Land.height(x, z), z)


static func _add(o: Array, a: Array, xf: Transform3D) -> void:
	var turn := Transform3D(xf.basis.orthonormalized(), Vector3.ZERO)
	o[0].append_array(xf * (a[0] as PackedVector3Array))
	o[1].append_array(turn * (a[1] as PackedVector3Array))
	o[2].append_array(a[2])
	o[3].append_array(turn * (a[3] as PackedVector3Array))


static func _commit(chunk: Dictionary, o: Array, mat: Material, solid: bool) -> void:
	if (o[0] as PackedVector3Array).is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o[0]
	arr[Mesh.ARRAY_NORMAL] = o[1]
	arr[Mesh.ARRAY_COLOR] = o[2]
	var flags := 0
	var inked: bool = solid and Kit.dressed()
	if inked:
		arr[Mesh.ARRAY_CUSTOM0] = (o[3] as PackedVector3Array).to_byte_array().to_float32_array()
		flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var mi: MeshInstance3D
	if solid and not inked and float(Run.Quality.value(Run.quality_level(), "clutter_m", 0.0)) > 0.0:
		# The phone tier: the mesh is held only while the camera is near it (far_mesh.gd).
		mi = (load("res://scripts/far_mesh.gd") as GDScript).new()
		mi.set("arrays", arr)
	else:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
		mi = MeshInstance3D.new()
		mi.mesh = m
	mi.material_override = mat
	if inked:
		mi.material_overlay = Mats.shaded("celhull", {"width": 0.03, "far_k": 4.0}, "look|hull|props")
	if not solid:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.root.add_child(mi)


## One flat triangle facing `n`; `mid` is the middle of the thing it belongs to (the ink line is pushed away from it).
static func _tri(o: Array, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, mid: Vector3) -> void:
	var f := (b - a).cross(c - a).normalized()
	var front := f.dot(n) > 0.0
	for p: Vector3 in ([a, c, b] if front else [a, b, c]):
		o[0].append(p)
		o[1].append(f if front else -f)
		o[2].append(col)
		o[3].append((p - mid).normalized())


static func _quad(o: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, mid: Vector3) -> void:
	_tri(o, a, b, c, n, col, mid)
	_tri(o, a, c, d, n, col, mid)


## A block standing on `foot` (its frame), w by d at the foot and `k` times that at the top, h high; `top` colours its lid.
static func _block(o: Array, foot: Transform3D, w: float, h: float, d: float, col: Color, k := 1.0, top := Color(0, 0, 0, 0)) -> void:
	var c := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
	var lo: Array = []
	var hi: Array = []
	for q: Vector2 in c:
		lo.append(foot * Vector3(q.x * w, 0, q.y * d))
		hi.append(foot * Vector3(q.x * w * k, h, q.y * d * k))
	var mid := foot * Vector3(0, h * 0.5, 0)
	for i in 4:
		var j := (i + 1) % 4
		var out: Vector2 = c[i] + c[j]
		_quad(o, lo[i], lo[j], hi[j], hi[i], foot.basis * Vector3(out.x, 0, out.y), col, mid)
	_quad(o, hi[0], hi[1], hi[2], hi[3], foot.basis.y, top if top.a > 0.0 else col, mid)
	_quad(o, lo[0], lo[1], lo[2], lo[3], -foot.basis.y, col, mid)


static func _box(o: Array, at: Vector3, size: Vector3, col: Color, yaw := 0.0, top := Color(0, 0, 0, 0)) -> void:
	_block(o, Transform3D(Basis(Vector3.UP, yaw), at), size.x, size.y, size.z, col, 1.0, top)


## A stick from a to b.
static func _bar(o: Array, a: Vector3, b: Vector3, thick: float, col: Color) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	_block(o, Transform3D(Basis(x, y, x.cross(y)), a), thick, a.distance_to(b), thick, col)


## Rings [radius, height] about the upright, one colour a band.
static func _lathe(o: Array, at: Vector3, prof: Array, segs: int, cols: Array, squash := 1.0) -> void:
	var mid := at + Vector3.UP * (float(prof[0][1]) + float(prof[-1][1])) * 0.5
	for i in prof.size() - 1:
		for j in segs:
			var u := Vector3(cos(TAU * j / segs), 0, sin(TAU * j / segs) * squash)
			var v := Vector3(cos(TAU * (j + 1) / segs), 0, sin(TAU * (j + 1) / segs) * squash)
			var y0 := Vector3.UP * float(prof[i][1])
			var y1 := Vector3.UP * float(prof[i + 1][1])
			var r0: float = prof[i][0]
			var r1: float = prof[i + 1][0]
			var n := (u + v) * (y1.y - y0.y) + Vector3.UP * (r0 - r1) * 2.0
			var col: Color = cols[mini(i, cols.size() - 1)]
			if r0 > 0.0:
				_tri(o, at + u * r0 + y0, at + v * r0 + y0, at + v * r1 + y1, n, col, mid)
			if r1 > 0.0:
				_tri(o, at + u * r0 + y0, at + v * r1 + y1, at + u * r1 + y1, n, col, mid)


## A mass of gritstone, w by d, from y0 to a flat top at y1: beds of rock one on another, each a little in or out, a dark
## crack between them, the corners broken. It keeps within a hand of the box that stops a body.
static func _mass(o: Array, x: float, z: float, w: float, d: float, y0: float, y1: float, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7100 + seed_
	var fine: bool = Kit.dressed()
	var step := 2.1 if fine else 4.0
	var rim: Array = []  # [point, inward]
	var hw := w * 0.5 + 0.12
	var hd := d * 0.5 + 0.12
	for side in 4:
		var a: Vector2 = [Vector2(-hw, -hd), Vector2(hw, -hd), Vector2(hw, hd), Vector2(-hw, hd)][side]
		var b: Vector2 = [Vector2(hw, -hd), Vector2(hw, hd), Vector2(-hw, hd), Vector2(-hw, -hd)][side]
		var n := maxi(2, int(a.distance_to(b) / step))
		for i in n:
			# Corners are cut back; the points between them wander along the face and into it.
			var t := (i + 0.5 + rng.randf_range(-0.22, 0.22)) / n
			var p := a.lerp(b, t)
			rim.append(p - Vector2(p.x / hw, p.y / hd) * rng.randf_range(0.0, 0.42))
	var mid := Vector3(x, (y0 + y1) * 0.5, z)
	var n := rim.size()
	# The beds dip to one side, so their lines run aslant; the foot and the top are level.
	var dip := Vector2(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.05, 0.05))
	var beds := maxi(1, int(round((y1 - y0) / (2.3 if fine else 4.0))))
	var rings: Array = []
	for k in beds + 1:
		var row: Array = []
		var base := lerpf(y0, y1 - 0.45, float(k) / beds) + (rng.randf_range(-0.5, 0.5) if k > 0 and k < beds else 0.0)
		for q: Vector2 in rim:
			var in_ := rng.randf_range(0.0, 0.5) if k < beds else rng.randf_range(0.0, 0.15)
			var tilt := q.dot(dip) if k > 0 and k < beds else 0.0
			row.append(Vector3(x + q.x * (1.0 - in_ / hw), base + tilt, z + q.y * (1.0 - in_ / hd)))
		rings.append(row)
	for k in beds:
		var tone := GRIT.lerp(INDIGO, rng.randf_range(0.0, 0.3))
		for i in n:
			var j := (i + 1) % n
			var out := Vector3(rim[i].x + rim[j].x, 0, rim[i].y + rim[j].y)
			var lo: Array = rings[k]
			var hi: Array = rings[k + 1]
			var col := tone.lerp(GRIT_LIT, rng.randf_range(0.0, 0.3))
			_quad(o, lo[i], lo[j], hi[j], hi[i], out, col, mid)
			if not fine:
				continue
			# A dark crack under some of the beds and down some of the joints: a sliver proud of the face, wide to nothing.
			var push := out.normalized() * 0.03
			var up := Vector3.UP * rng.randf_range(0.1, 0.24)
			if k > 0 and rng.randf() < 0.62:
				_tri(o, lo[i] + push, lo[j] + push, (lo[i] if rng.randf() < 0.5 else lo[j]) + push + up, out, INK, mid)
			if rng.randf() < 0.2:
				var side: Vector3 = (lo[j] - lo[i]).normalized() * rng.randf_range(0.12, 0.26)
				_tri(o, hi[i] + push, hi[i] + push + side, (lo[i] as Vector3).lerp(hi[i], rng.randf_range(0.0, 0.4)) + push, out, INK, mid)
	# The brow, worn round, and the flat top.
	var brow: Array = rings[beds]
	var lid: Array = []
	for q: Vector2 in rim:
		lid.append(Vector3(x + q.x * (1.0 - 0.4 / hw), y1, z + q.y * (1.0 - 0.4 / hd)))
	for i in n:
		var j := (i + 1) % n
		_quad(o, brow[i], brow[j], lid[j], lid[i], Vector3(rim[i].x + rim[j].x, 1.0, rim[i].y + rim[j].y), GRIT_LIT, mid)
		_tri(o, Vector3(x, y1, z), lid[i], lid[j], Vector3.UP, GRIT_LIT.lightened(0.08), mid)


## A loose boulder on `at`: rings of corners, a flat-faced lump of `size`.
static func _rock(o: Array, at: Vector3, size: Vector3, yaw: float, col: Color, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + seed_
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(size * Vector3(0.5, 1.0, 0.5))
	var rows: Array = []
	for r in [[0.92, 0.0], [1.0, 0.45], [0.62, 0.92]]:
		var row: Array = []
		for i in 6:
			var a := TAU * (i + rng.randf_range(-0.2, 0.2)) / 6.0
			row.append(at + b * Vector3(cos(a) * r[0] * rng.randf_range(0.84, 1.08), r[1] + rng.randf_range(-0.05, 0.05), sin(a) * r[0] * rng.randf_range(0.84, 1.08)))
		rows.append(row)
	var mid := at + Vector3.UP * size.y * 0.5
	for k in 2:
		for i in 6:
			var j := (i + 1) % 6
			var n: Vector3 = rows[k][i] + rows[k][j] + rows[k + 1][i] + rows[k + 1][j] - mid * 4.0
			_quad(o, rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i], n, col if (i + k) % 3 else col.lerp(GRIT_LIT, 0.35), mid)
	for i in 6:
		_tri(o, at + Vector3.UP * size.y, rows[2][i], rows[2][(i + 1) % 6], Vector3.UP, col.lerp(GRIT_LIT, 0.7), mid)


## A pine bent like a bonsai: three lengths of trunk, each leaning on the last, and flat pads of needles.
static func _pine(o: Array, at: Vector3, size: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var p := at - Vector3(0, 0.2, 0)
	for s in [[0.5, 1.5, 0.44], [-0.55, 1.4, 0.34], [0.9, 1.5, 0.24]]:
		var tilt := b * Basis(Vector3.BACK, -float(s[0]))
		_block(o, Transform3D(tilt, p), s[2] * size, float(s[1]) * 1.08 * size, s[2] * size, INDIGO, 0.8)
		p += tilt.y * float(s[1]) * size
	for q in [[Vector3(0.2, -0.1, 0.0), 1.9], [Vector3(-1.5, -0.9, 0.6), 1.3], [Vector3(1.6, -0.6, -0.5), 1.25], [Vector3(0.0, 0.55, -0.2), 1.1]]:
		var r: float = q[1] * size
		_lathe(o, p + b * (q[0] as Vector3) * size, [[0.0, -0.06], [r * 0.8, 0.0], [r, 0.16 * size], [r * 0.6, 0.5 * size], [0.0, 0.62 * size]], 8,
			[PINE.darkened(0.4), PINE, PINE, PINE.lightened(0.12)], 0.8)


## A roof over w by d (the ridge along w): the town's tiles on the desktop tier, a plain gable elsewhere.
static func _roof(t: Node, at: Transform3D, w: float, h: float, d: float, rise: float) -> void:
	var xf: Transform3D = t.part_xf(at, Vector3(0, h + rise * 0.5 + 0.06, 0), Vector3(0, 90, 0), Vector3(d + 0.7, rise, w + 0.5))
	if Kit.dressed():
		t._inst(Kit.town().baked("tiles"), Kit.baked_mat(), xf)
	else:
		t._inst(Kit.mesh("gable"), Kit.mat("toff_tile", TILE), xf)


## A house of the town kit and its solid. `at.y` is not read: it stands 0.3 m in the ground. yaw turns its front from +z.
static func _house(ow: Node3D, chunk: Dictionary, at: Vector3, yaw: float, w: float, h: float, d: float, rise: float, door_x: float, chimney: bool, stone: bool, sides: int) -> void:
	var y := Land.height(at.x, at.z) - 0.3
	ow.places._home(Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, y, at.z)), w, h, d, rise, door_x, chimney, stone)
	chunk.solids.append(Solids.box(at.x, at.z, yaw, w, d, -INF, y + h, rise))


## A vermilion gate, `wide` between its posts, standing across +z turned by yaw.
static func _gate(chunk: Dictionary, o: Array, p: Vector2, yaw: float, wide: float) -> void:
	var at := Transform3D(Basis(Vector3.UP, yaw), _at(p.x, p.y))
	for s in [-0.5, 0.5]:
		var q := at * Vector3(wide * s, 0, 0)
		_box(o, q - Vector3.UP * 0.4, Vector3(0.3, 3.6, 0.3), RED, yaw)
		_box(o, q - Vector3.UP * 0.4, Vector3(0.46, 0.8, 0.46), INK, yaw)
		chunk.obstacles.append(Vector3(q.x, q.z, 0.25))
	_box(o, at * Vector3(0, 2.45, 0), Vector3(wide + 0.7, 0.2, 0.2), RED, yaw)
	for s in [-1.0, 1.0]:
		# The lintel in two halves, each rising a little to its end.
		_bar(o, at * Vector3(0, 3.22, 0), at * Vector3(s * (wide * 0.5 + 0.9), 3.44, 0), 0.32, INK)
	_box(o, at * Vector3(0, 2.6, 0), Vector3(0.5, 0.6, 0.12), PAPER, yaw)
	_box(o, at * Vector3(0, 2.68, 0), Vector3(0.1, 0.42, 0.15), INK, yaw)


## The Blender-made rocks, gates, pines and buildings (game/desk/toff_models.gd) the desktop tier draws in place of the boxes here,
## with what a body stands on read off them; null on the phone tier, or without the add-on, where all is as below.
static func models() -> GDScript:
	return Run.desk("res://desk/toff_models.gd")


## A carved cross of the old kind: a tall tapering shaft in bands on a stepped foot, a small ringed head.
static func _cross(o: Array, at: Vector3, h: float) -> void:
	_box(o, at - Vector3.UP * 0.3, Vector3(1.5, 0.55, 1.4), SLATE, 0.0, GRIT_LIT)
	_box(o, at + Vector3.UP * 0.25, Vector3(1.0, 0.3, 0.95), SLATE, 0.0, GRIT_LIT)
	var sh := h - 1.1
	_block(o, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.5), 0.62, sh, 0.5, GRIT, 0.68)
	for i in 4:
		var y := 0.5 + sh * (0.14 + 0.24 * i)
		var w := 0.62 * (1.0 - 0.32 * (y - 0.5) / sh)
		_box(o, at + Vector3.UP * y, Vector3(w + 0.08, 0.1, w * 0.81 + 0.08), GRIT_LIT)
		if Kit.dressed():
			# Between the bands, knotwork: two crossed strokes on each broad face.
			for s in [-1.0, 1.0]:
				_bar(o, at + Vector3(-0.17 * s, y + 0.14, w * 0.4), at + Vector3(0.17 * s, y + 0.14 + sh * 0.12, w * 0.38), 0.07, INDIGO)
				_bar(o, at + Vector3(-0.17 * s, y + 0.14, -w * 0.4), at + Vector3(0.17 * s, y + 0.14 + sh * 0.12, -w * 0.38), 0.07, INDIGO)
	var top := at + Vector3.UP * (0.45 + sh)
	_box(o, top, Vector3(0.36, 1.05, 0.32), GRIT, 0.0, GRIT_LIT)
	_box(o, top + Vector3.UP * 0.36, Vector3(1.15, 0.34, 0.32), GRIT, 0.0, GRIT_LIT)
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var c := top + Vector3.UP * 0.53
		_bar(o, c + Vector3(cos(a), sin(a), 0) * 0.42, c + Vector3(cos(b), sin(b), 0) * 0.42, 0.13, GRIT_LIT)

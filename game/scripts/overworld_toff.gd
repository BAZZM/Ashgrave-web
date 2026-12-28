extends RefCounted

## The east land's buildings and rocks (docs/TOFFLEY.md): Toffley the spa town, the Wharr's bridge and stepping stones,
## Whitewell Baths, the Cow and Calf, the carved stones and the circle on Baht'at Moor. The land itself (bounds, river,
## heights, regions, roads, places) is land.gd's. Loaded by overworld_terrain.gd (STEP_TOFF) when a chunk of the east
## land is first built: never preload it.
## The houses are the town kit's (overworld_places.gd _home). All else in a chunk is ONE mesh with its colours in the
## vertices (`o` below: vertices, normals, colours, ink directions, as overworld_dress.gd's props), and one more for what
## glows; the phone tier gets the same solid shapes without the small dressing. Every spot in Land.PLACES keeps free
## ground within 3 m of its point, which is where the hero stands to look at it.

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

## ---- The Cow and Calf. Their tops are over FOOT, the ground where the climb begins; the hill rises behind them.
const FOOT := 6.7
## [x, z, width, depth, top over FOOT]. The Cow: four ledges, 3 to 16 up. The Calf: two halves, split.
const COW := [[391.0, 143.0, 8.0, 6.4, 2.9], [399.6, 143.4, 9.2, 7.2, 6.0], [400.5, 152.0, 23.0, 10.4, 11.0], [404.6, 152.6, 13.0, 9.2, 16.0]]
const CALF := [[374.0, 136.6, 5.6, 8.6, 5.9], [379.0, 137.0, 3.7, 7.6, 5.0]]
## Red rope down the face where each climb begins: [x, z, foot, top].
const ROPES := [[389.0, 139.6, -0.4, 2.9], [394.8, 141.4, 2.9, 6.0], [399.0, 146.6, 6.0, 11.0], [397.9, 152.0, 11.0, 16.0], [379.6, 141.2, 1.0, 5.0]]
const CHEST := Vector3(407.0, 16.0, 153.0)
const CHEST_ID := "cowcalf_chest"

## ---- Toffley's rows, as Land.TERRACES ([front from, front to, depth, houses], doors to the street), with whether they are
## gritstone (south of the Grove) or timber (north of it): the Grove's north and south sides, Brook Street's two, the green's back and the moor lane.
const ROWS := [[Vector2(297.6, 55.4), Vector2(302.6, 55.7), -5.5, 1, false], [Vector2(309.0, 56.1), Vector2(317.6, 56.6), -5.5, 2, false],
	[Vector2(351.8, 59.4), Vector2(365.0, 60.8), -5.5, 3, false], [Vector2(333.4, 56.8), Vector2(330.0, 43.2), 5.0, 3, false],
	[Vector2(324.2, 55.6), Vector2(321.2, 43.6), -5.0, 3, false], [Vector2(297.4, 65.4), Vector2(307.2, 66.0), 5.5, 2, true],
	[Vector2(336.6, 67.8), Vector2(350.0, 69.2), 5.5, 3, true], [Vector2(353.0, 69.6), Vector2(362.4, 70.6), 5.5, 2, true],
	[Vector2(309.4, 80.4), Vector2(321.0, 80.4), 5.5, 3, true], [Vector2(330.8, 77.6), Vector2(328.2, 90.4), -5.0, 3, true]]
const TEAHOUSE := Vector2(345.0, 47.6)
## The manor: a hall between two cross wings, [x, z, width, wall height, depth, rise]; earth banks round it, open to the south.
const MANOR := [[303.0, 33.4, 7.4, 5.6, 7.0, 2.6], [297.0, 34.2, 4.8, 6.4, 8.6, 2.6], [309.0, 34.2, 4.8, 6.4, 8.6, 2.6]]
## [from, to] along each bank's crest.
const BANKS := [[Vector2(292.0, 27.6), Vector2(292.0, 46.4)], [Vector2(313.6, 28.0), Vector2(313.6, 45.4)], [Vector2(292.0, 27.2), Vector2(313.6, 27.2)],
	[Vector2(292.0, 46.8), Vector2(301.6, 46.8)], [Vector2(310.2, 46.0), Vector2(313.6, 46.0)]]
const CROSSES := [[336.8, 34.4, 3.6], [340.0, 32.9, 4.4], [343.2, 34.4, 3.3]]
## Pines bent like bonsai: [x, z, size, turn in degrees].
const PINES := [[311.4, 74.2, 1.35, 30.0], [334.2, 31.2, 1.0, 200.0], [346.4, 36.6, 0.9, 80.0], [300.4, 42.6, 0.9, 140.0], [336.9, 50.6, 0.7, 10.0],
	[368.6, 60.4, 1.2, 250.0], [293.6, 65.4, 1.1, 320.0], [303.6, 121.4, 1.1, 60.0], [305.4, 118.4, 0.9, 160.0], [338.6, -36.6, 1.1, 300.0], [400.6, 128.6, 1.0, 40.0]]
## The town's small things on the desktop tier (overworld_dress.gd `prop`): [kind, x, z, turn in degrees, height over the ground].
const PROPS := [["lanterns", 304.2, 60.5, 92, 0], ["lanterns", 326.0, 45.6, 14, 0], ["lanterns", 351.0, 64.4, 96, 0], ["lanterns", 325.6, 80.6, 14, 0],
	["lamp", 335.0, 58.4, 180, 0], ["lamp", 325.2, 57.6, 0, 0], ["lamp", 334.6, 67.2, 180, 0], ["lamp", 319.8, 64.9, 90, 0], ["lamp", 366.6, 61.4, 180, 0],
	["toro", 337.4, 41.0, 5, 0], ["toro", 343.4, 40.6, 350, 0], ["toro", 302.6, 45.0, 0, 0], ["toro", 308.8, 45.0, 0, 0], ["toro", 320.2, 28.6, 0, 0], ["toro", 324.8, 28.4, 0, 0],
	["toro", 315.4, 122.8, 0, 0], ["toro", 320.6, 129.6, 20, 0], ["toro", 331.0, -31.6, 0, 0], ["toro", 336.8, -31.4, 0, 0],
	["charm", 344.4, 31.4, 10, 0], ["charm", 335.6, 32.4, 340, 0], ["charm", 338.0, -33.0, 330, 0], ["charm", 314.6, 126.4, 80, 0], ["charm", 352.6, 172.4, 30, 0],
	["well", 319.4, 75.4, 20, 0], ["bench", 312.6, 68.4, 0, 0], ["bench", 321.6, 70.6, 270, 0], ["bench", 349.4, 52.6, 0, 0], ["bench", 311.6, 124.2, 180, 0],
	["barrel", 339.4, 51.9, 0, 0], ["sack", 338.7, 52.3, 40, 0], ["barrel", 351.0, 59.0, 0, 0], ["crate", 366.0, 60.6, 20, 0], ["crate", 308.2, 55.6, 10, 0],
	["barrel", 303.6, 55.3, 0, 0], ["sack", 308.4, 65.6, 60, 0], ["barrel", 351.4, 69.9, 0, 0], ["crate", 351.6, 70.9, 30, 0], ["barrel", 324.8, 42.6, 0, 0],
	["cart", 362.0, 67.9, 98, 0], ["trough", 298.8, 57.0, 4, 0], ["crate", 329.4, 91.4, 15, 0], ["barrel", 321.8, 81.0, 0, 0],
	["sign_red", 344.2, 51.3, 0, 3.1], ["sign_bone", 312.0, 56.5, 0, 3.0], ["sign_red", 357.0, 60.2, 0, 3.0], ["sign_bone", 343.0, 68.2, 180, 3.0], ["sign_red", 331.6, 48.4, 256, 3.0],
	["wall", 334.0, 38.6, 80, 0], ["wall", 333.6, 35.8, 88, 0], ["wall", 346.8, 39.4, 95, 0], ["wall", 336.0, 29.6, 20, 0], ["wall", 339.0, 28.9, 5, 0], ["wall", 342.0, 29.1, 350, 0],
	["fence", 308.8, 77.4, 0, 0], ["fence", 311.4, 77.5, 0, 0], ["fence", 314.0, 77.5, 0, 0]]

## ---- The Wharr: the packhorse bridge (Land.BRIDGES' last) and the stepping stones, [x, z, size].
const HUMP := 0.38
const STONES := [[351.7, 12.3, 1.7], [352.4, 14.8, 1.5], [351.8, 17.4, 1.6], [352.5, 20.0, 1.45], [351.9, 22.5, 1.7]]
const STONE_TOP := 0.1

## ---- The moor.
const BATHS := Vector2(307.6, 128.2)
const POOL := Rect2(309.4, 117.6, 5.8, 4.6)
## The Tarn lies along the hill: its middle, the way it runs, half its length and half its width, its water.
const TARN := Vector2(290.4, 138.4)
const TARN_DIR := Vector2(0.72, -0.694)
const TARN_L := 6.8
const TARN_W := 3.5
const TARN_Y := 7.55
const RING_R := 7.0
## The carved stones: [x, z, width, depth, top over the ground, turn in degrees].
const CARVED := [[262.0, 156.0, 3.6, 2.7, 0.85, 20.0], [300.0, 188.0, 4.0, 2.8, 0.95, -35.0], [424.0, 132.0, 3.8, 3.2, 1.3, 10.0]]
const CAIRN := Vector2(425.0, 178.0)
const CAIRN_R := 4.4
const ALTAR := Vector2(334, -34)

## Nothing of the land's scatter within these: [x, z, radius]. Toffley's own ground is a region without scatter.
const CLEAR := [[303, 36, 18], [322, 34, 14], [330, 62, 46], [322, 16, 14], [352, 18, 9], [312, 124, 14], [400, 148, 18], [390, 146, 12], [377, 137, 9],
	[290.4, 138.4, 11], [346, 180, 11], [425, 178, 8], [262, 156, 5], [300, 188, 5], [424, 132, 6], [334, -34, 6], [410, 101, 13], [294, 76, 11], [454, -61, 10]]


## Whether the land's scatter (trees, rocks, foes, nodes) may put something at p: false where this file builds.
static func open(p: Vector2) -> bool:
	for c in CLEAR:
		if absf(p.x - c[0]) < c[2] and absf(p.y - c[1]) < c[2] and p.distance_squared_to(Vector2(c[0], c[1])) < c[2] * c[2]:
			return false
	return _clear(p, models())


## Whether nothing of the desktop tier's models stands at p.
static func _clear(p: Vector2, mo: GDScript) -> bool:
	return mo == null or mo.open(p)


## The Blender-made rocks, gates, pines and buildings (game/desk/toff_models.gd) the desktop tier draws in place of the boxes here,
## with what a body stands on read off them; null on the phone tier, or without the add-on, where all is as below.
static func models() -> GDScript:
	return Run.desk("res://desk/toff_models.gd")


## A chunk's share: whatever has its middle in `rect`.
static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var o := _new()
	var glow := _new()
	var lamps := _new()  # the models' lanterns and lit panes
	var mo := models()
	if mo == null:
		_crag(chunk, rect, o)
	else:
		mo.crag(chunk, rect, o)
		mo.scatter(chunk, rect, o)
		mo.village(chunk, rect, o, lamps)
	var chest: Vector3 = mo.CHEST if mo != null else Vector3(CHEST.x, FOOT + CHEST.y, CHEST.z)
	if rect.has_point(Vector2(chest.x, chest.z)) and not Run.data.ow_opened.has(CHEST_ID):
		ow.terrain.add_chest(chunk, CHEST_ID, chest, 0.0, 300, {"iron_ore": 4, "ember_ore": 2})
	_town(ow, chunk, rect, o, lamps, mo)
	# With the models only the bridge's solids are wanted: its shapes go in a list nobody draws.
	_bridge(chunk, rect, o if mo == null else _new())
	_stones(chunk, rect, o)
	_baths(ow, chunk, rect, o, lamps, mo)
	_moor(chunk, rect, o, glow, mo)
	for i in PINES.size():
		var p: Array = PINES[i]
		if rect.has_point(Vector2(p[0], p[1])) and _clear(Vector2(p[0], p[1]), mo):
			if mo == null:
				_pine(o, _at(p[0], p[1]), p[2], deg_to_rad(p[3]))
			else:
				mo.pine(o, mo.PINE_KINDS[i][0], _at(p[0], p[1]), deg_to_rad(p[3]), mo.PINE_KINDS[i][1])
			chunk.obstacles.append(Vector3(p[0], p[1], 0.45 * p[2]))
	if Kit.dressed():
		for p in PROPS:
			if rect.has_point(Vector2(p[1], p[2])) and _clear(Vector2(p[1], p[2]), mo):
				_add(o, Kit.dress().prop(p[0]), Transform3D(Basis(Vector3.UP, deg_to_rad(p[3])), _at(p[1], p[2]) + Vector3.UP * p[4]))
	_commit(chunk, o, Kit.baked_mat(), true)
	_commit(chunk, glow, Kit.mat("toff_jade", JADE, 0.5, 1.2, true), false)
	_commit(chunk, lamps, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0), false)


# ---------------------------------------------------------------- shapes, all added to a list `o` (see the top)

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
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	var mi := MeshInstance3D.new()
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


## Rings cut in a stone, glowing: about `at`, a cup and `n` rings and the gutter that runs out of them.
static func _rings(g: Array, at: Vector3, r: float, n: int, gutter: float) -> void:
	for i in range(-1, n):
		var r0 := r * (i + 1.0) / (n + 0.4)
		var r1 := r0 + r * 0.15 if i >= 0 else r * 0.17
		for j in 18:
			if i >= 0 and absf(angle_difference(TAU * (j + 0.5) / 18.0, gutter)) < 0.18:
				continue
			var u := Vector3(cos(TAU * j / 18.0), 0, sin(TAU * j / 18.0))
			var v := Vector3(cos(TAU * (j + 1) / 18.0), 0, sin(TAU * (j + 1) / 18.0))
			_quad(g, at + u * maxf(r0, 0.001), at + v * maxf(r0, 0.001), at + v * r1, at + u * r1, Vector3.UP, Color.WHITE, at + Vector3.DOWN)
	var way := Vector3(cos(gutter), 0, sin(gutter))
	var side := Vector3(-way.z, 0, way.x) * r * 0.05
	_quad(g, at - side, at + side, at + way * r * 1.25 + side, at + way * r * 1.25 - side, Vector3.UP, Color.WHITE, at + Vector3.DOWN)


## A roof over w by d (the ridge along w): the town's tiles on the desktop tier, a plain gable elsewhere.
static func _roof(t: Node, at: Transform3D, w: float, h: float, d: float, rise: float) -> void:
	var xf: Transform3D = t.part_xf(at, Vector3(0, h + rise * 0.5 + 0.06, 0), Vector3(0, 90, 0), Vector3(d + 0.7, rise, w + 0.5))
	if Kit.dressed():
		t._inst(Kit.town().baked("tiles"), Kit.baked_mat(), xf)
	else:
		t._inst(Kit.mesh("gable"), Kit.mat("toff_tile", TILE), xf)


## ---- The Cow and Calf, in boxes (the phone tier).
static func _crag(chunk: Dictionary, rect: Rect2, o: Array) -> void:
	for i in COW.size() + CALF.size():
		var l: Array = COW[i] if i < COW.size() else CALF[i - COW.size()]
		var at := Vector2(l[0], l[1])
		if not rect.has_point(at):
			continue
		var low := INF
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var q: Vector2 = at + c * Vector2(l[2], l[3]) * 0.5
			low = minf(low, Land.height(q.x, q.y))
		# The summit stands on the ledge under it, not on the ground.
		_mass(o, at.x, at.y, l[2], l[3], FOOT + 10.6 if i == 3 else low - 0.8, FOOT + l[4], i)
		chunk.solids.append(Solids.box(at.x, at.y, 0.0, l[2], l[3], -INF, FOOT + l[4]))
	for r in ROPES:
		if rect.has_point(Vector2(r[0], r[1])):
			var foot := Vector3(r[0], FOOT + r[2], r[1])
			_box(o, foot, Vector3(0.16, float(r[3]) - float(r[2]) + 0.05, 0.16), RED)
			for k in int((float(r[3]) - float(r[2])) / 1.1) + 1:
				_box(o, foot + Vector3.UP * (0.3 + 1.1 * k), Vector3(0.36, 0.2, 0.36), RED.darkened(0.2))
			_box(o, Vector3(r[0], FOOT + r[3], r[1]), Vector3(0.5, 0.35, 0.5), INDIGO)
	# What fell off them, and heather's own tumble at the foot.
	for f in [[385.4, 141.0, 1.5], [396.6, 137.6, 1.7], [403.4, 137.4, 1.2], [383.6, 132.4, 1.3], [370.4, 141.6, 1.6], [408.0, 144.4, 2.2]]:
		if rect.has_point(Vector2(f[0], f[1])):
			var s: float = f[2]
			_rock(o, _at(f[0], f[1]) - Vector3.UP * 0.25, Vector3(s * 1.5, s, s * 1.2), f[0], GRIT, int(f[0]))
			chunk.solids.append(Solids.boulder(f[0], f[1], s * 0.6, Land.height(f[0], f[1]), s * 0.75))


## ---- Toffley.
static func _town(ow: Node3D, chunk: Dictionary, rect: Rect2, o: Array, lamps: Array, mo: GDScript) -> void:
	for row in ROWS:
		_row(ow, chunk, rect, row)
	if rect.has_point(TEAHOUSE) and mo != null:
		mo.teahouse(chunk, o, lamps)
	elif rect.has_point(TEAHOUSE):
		_house(ow, chunk, Vector3(TEAHOUSE.x, 0, TEAHOUSE.y), 0.0, 10.6, 5.4, 6.6, 2.8, 2.6, true, false, 3)
		_tea_front(ow.terrain, o)
	for m in MANOR:
		if rect.has_point(Vector2(m[0], m[1])):
			var hall: bool = m == MANOR[0]
			# The wings turn their gables to the yard: the ridge runs north and south.
			_house(ow, chunk, Vector3(m[0], 0, m[1]), 0.0 if hall else PI * 0.5 * signf(m[0] - 303.0), m[2] if hall else m[4], m[3], m[4] if hall else m[2], m[5], 0.0, hall, true, 0 if hall else 3)
	for b in BANKS:
		_bank(chunk, rect, o, b[0], b[1])
	if rect.has_point(Vector2(306, 40)):
		# The manor's flagged yard and the vermilion gate in the bank.
		for i in 5:
			_box(o, _at(305.9 + 0.12 * (i % 2), 38.6 + i * 1.9) - Vector3.UP * 0.3, Vector3(1.9, 0.36, 1.5), SLATE, 0.05 * (i % 3), GRIT_LIT)
		_gate(chunk, o, Vector2(305.9, 47.0), 0.0, 4.6)
	for c in CROSSES:
		if rect.has_point(Vector2(c[0], c[1])):
			_cross(o, _at(c[0], c[1]), c[2])
			chunk.obstacles.append(Vector3(c[0], c[1], 0.7))
	if rect.has_point(Vector2(334, 37)):
		_gate(chunk, o, Vector2(331.6, 38.6), PI * 0.5 - 0.1, 3.4)
	if rect.has_point(Vector2(316, 70)):
		# The green: a kerb of low stones round it, open to the Grove.
		for i in 22:
			var a := TAU * (i + 0.5) / 22.0
			var p := Vector2(315.6, 71.6) + Vector2(cos(a) * 7.4, sin(a) * 5.0)
			if absf(angle_difference(a, -PI * 0.5)) > 0.75 and _clear(p, mo):
				_box(o, _at(p.x, p.y) - Vector3.UP * 0.2, Vector3(1.1, 0.5, 0.4), SLATE, -atan2(cos(a) * 5.0, -sin(a) * 7.4), GRIT_LIT)
	if Kit.dressed() and rect.has_point(Vector2(319.4, 75.4)):
		chunk.obstacles.append(Vector3(319.4, 75.4, 0.8))  # the well


## A house of the town kit and its solid. `at.y` is not read: it stands 0.3 m in the ground. yaw turns its front from +z.
static func _house(ow: Node3D, chunk: Dictionary, at: Vector3, yaw: float, w: float, h: float, d: float, rise: float, door_x: float, chimney: bool, stone: bool, sides: int) -> void:
	var y := Land.height(at.x, at.z) - 0.3
	ow.places._home(Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, y, at.z)), w, h, d, rise, door_x, chimney, stone)
	chunk.solids.append(Solids.box(at.x, at.z, yaw, w, d, -INF, y + h, rise))


## A row of ROWS: overworld_places.gd _terrace, with the row saying what it is built of.
static func _row(ow: Node3D, chunk: Dictionary, rect: Rect2, row: Array) -> void:
	var a: Vector2 = row[0]
	var n: int = row[3]
	var dir: Vector2 = (row[1] - a).normalized()
	var back := Vector2(-dir.y, dir.x) * signf(row[2])
	var d := absf(row[2])
	var w: float = a.distance_to(row[1]) / n
	for i in n:
		var c := a + dir * w * (i + 0.5) + back * d * 0.5
		if not rect.has_point(c):
			continue
		var k := int(absf(c.x * 7.0 + c.y * 3.0)) % 5
		var ends := (2 if (i == 0) == (row[2] > 0.0) else 1) if i == 0 or i == n - 1 else 0
		_house(ow, chunk, Vector3(c.x, 0, c.y), atan2(-back.x, -back.y), w + 0.02, 4.5 + 0.4 * k, d, 1.9 + 0.25 * ((k * 3) % 5), -w * 0.22, k % 2 == 0, row[4], 3 if n == 1 else ends)


## The tea house's front: a tiled porch the width of the shop on four posts, its lanterns, and the kettle on its sign.
static func _tea_front(t: Node, o: Array) -> void:
	var y := Land.height(TEAHOUSE.x, 52.0)
	var at := Transform3D(Basis.IDENTITY, Vector3(TEAHOUSE.x + 2.4, y, 51.6))
	_roof(t, at, 5.0, 2.7, 1.9, 0.75)
	for x in [-2.3, 2.3]:
		_box(o, at * Vector3(x, 0, 0.8), Vector3(0.18, 2.75, 0.18), INK)
		_lathe(o, at * Vector3(x * 0.8, 1.9, 0.9), [[0.12, 0.0], [0.24, 0.15], [0.24, 0.36], [0.12, 0.52]], 7, [RED, RED.lightened(0.15), RED])
	_box(o, at * Vector3(0, 2.6, 0.8), Vector3(4.8, 0.2, 0.16), INK)
	# Curtains across the door, and cakes in the window under a red sill.
	for i in 5:
		_box(o, at * Vector3(-1.2 + 0.6 * i, 1.95 - 0.06 * (i % 2), 0.82), Vector3(0.54, 0.7 + 0.06 * (i % 2), 0.05), INDIGO if i % 2 else RED)
	var sill := Vector3(TEAHOUSE.x - 3.2, y, 51.15)
	_box(o, sill + Vector3(0, 0.0, 0), Vector3(2.6, 0.95, 0.6), INDIGO, 0.0, RED)
	for i in 4:
		_lathe(o, sill + Vector3(-0.95 + 0.62 * i, 0.95, 0), [[0.2, 0.0], [0.24, 0.12], [0.1, 0.24], [0.0, 0.26]], 7, [BRASS, PAPER, RED if i % 2 else PAPER])


## A low earth bank from a to b, turf over it, that a body climbs.
static func _bank(chunk: Dictionary, rect: Rect2, o: Array, a: Vector2, b: Vector2) -> void:
	var dir := (b - a).normalized()
	var turf := Land.ground_color(a.x, a.y).lerp(TURF, 0.45)
	var n := maxi(1, int(a.distance_to(b) / 4.5))
	var step := a.distance_to(b) / n
	for i in n:
		var c := a + dir * step * (i + 0.5)
		if not rect.has_point(c):
			continue
		var g := Land.height(c.x, c.y)
		var side := Vector2(-dir.y, dir.x)
		var pts: Array = []
		for e in [-0.5, 0.5]:
			for s in [[-1.8, -1.0], [-0.55, 0.95], [0.55, 0.95], [1.8, -1.0]]:
				var p: Vector2 = c + dir * (step + 0.7) * e + side * float(s[0])
				# The crest follows the ground under each end, so the lengths meet.
				var q: Vector2 = c + dir * step * e
				pts.append(Vector3(p.x, Land.height(q.x, q.y) + float(s[1]), p.y))
		var mid := Vector3(c.x, g, c.y)
		for k in 3:
			var out: Vector3 = [Vector3(-side.x, 0.8, -side.y), Vector3.UP, Vector3(side.x, 0.8, side.y)][k]
			_quad(o, pts[k], pts[k + 1], pts[k + 5], pts[k + 4], out, turf if k != 1 else turf.lightened(0.14), mid)
		for e in 2:
			var f := e * 4
			_quad(o, pts[f], pts[f + 1], pts[f + 2], pts[f + 3], Vector3(dir.x, 0, dir.y) * (1.0 if e else -1.0), turf.darkened(0.25), mid)
		chunk.solids.append(Solids.box(c.x, c.y, atan2(-dir.y, dir.x), step, 3.0, -INF, g - 0.1, 1.05))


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


## ---- The packhorse bridge: the deck Land.walk_height gives, humped by HUMP (a step the hero, and any foe, takes), on three
## arches, with parapets that rise higher than the deck does.
static func _deck(z: float, r: Rect2) -> float:
	var t := clampf((z - r.position.y - 3.0) / (r.size.y - 6.5), 0.0, 1.0)
	return 0.75 + HUMP * sin(PI * t)


static func _bridge(chunk: Dictionary, rect: Rect2, o: Array) -> void:
	var r: Rect2 = Land.BRIDGES[-1]
	var c := r.get_center()
	if not rect.has_point(c):
		return
	var stone := GRIT.lerp(Color("#8A7F68"), 0.25)
	var pier := 1.1
	var span := 3.7
	var z0 := c.y - (3.0 * span + 2.0 * pier) * 0.5
	var foot := Land.WATER_Y - 1.4
	var n := 10 if Kit.dressed() else 6
	var mid := Vector3(c.x, -0.4, c.y)
	# The faces, as columns from the arch (or the bed of the river) to the deck.
	var cols: Array = []  # [z, underside]
	cols.append([r.position.y + 1.4, foot])
	for a in 3:
		var s := z0 + a * (span + pier)
		cols.append([s, foot])
		for i in n + 1:
			var t := float(i) / n
			cols.append([s + span * t, Land.WATER_Y - 0.25 + (1.2 + (0.22 if a == 1 else 0.0)) * sqrt(maxf(0.0, 1.0 - pow(2.0 * t - 1.0, 2.0)))])
		cols.append([s + span, foot])
	cols.append([r.end.y - 1.2, foot])
	for i in cols.size() - 1:
		var za: float = cols[i][0]
		var zb: float = cols[i + 1][0]
		if zb - za < 0.001:
			continue
		var ya: float = cols[i][1]
		var yb: float = cols[i + 1][1]
		for s in [-1.0, 1.0]:
			var x: float = c.x + s * 3.05
			_quad(o, Vector3(x, ya, za), Vector3(x, yb, zb), Vector3(x, _deck(zb, r), zb), Vector3(x, _deck(za, r), za), Vector3(s, 0, 0), stone if i % 2 else stone.darkened(0.08), Vector3(c.x, mid.y, (za + zb) * 0.5))
			if ya > foot or yb > foot:
				# The arch's ring of long stones, a hand proud.
				_quad(o, Vector3(x + s * 0.07, ya, za), Vector3(x + s * 0.07, yb, zb), Vector3(x + s * 0.07, yb + 0.26, zb), Vector3(x + s * 0.07, ya + 0.26, za), Vector3(s, 0, 0), GRIT_LIT if i % 2 else SLATE, mid)
		if ya > foot and yb > foot:
			_quad(o, Vector3(c.x - 3.05, ya, za), Vector3(c.x + 3.05, ya, za), Vector3(c.x + 3.05, yb, zb), Vector3(c.x - 3.05, yb, zb), Vector3.DOWN, INDIGO, Vector3(c.x, 3.0, za))
	for a in 4:
		for e in [0, 1]:
			var z: float = z0 + a * (span + pier) - (pier if e == 0 else 0.0)
			if (a == 0 and e == 0) or (a == 3 and e == 1):
				continue
			_quad(o, Vector3(c.x - 3.05, foot, z), Vector3(c.x + 3.05, foot, z), Vector3(c.x + 3.05, 0.2, z), Vector3(c.x - 3.05, 0.2, z), Vector3(0, 0, -1 if e == 0 else 1), INDIGO, mid)
	# Cutwaters on the two piers.
	for a in 2:
		var z := z0 + span + a * (span + pier) + pier * 0.5
		for s in [-1.0, 1.0]:
			var x: float = c.x + s * 3.05
			var tip := Vector3(x + s * 0.95, 0, z)
			for e in [-1.0, 1.0]:
				var w := Vector3(x, 0, z + e * 0.62)
				_quad(o, w + Vector3.UP * foot, tip + Vector3.UP * foot, tip + Vector3.UP * 0.1, w + Vector3.UP * 0.1, Vector3(s * 0.6, 0, e), stone, Vector3(x, 0, z))
			_tri(o, Vector3(x, 0.1, z - 0.62), Vector3(x, 0.1, z + 0.62), tip + Vector3.UP * 0.1, Vector3.UP, GRIT_LIT, Vector3(x, -1, z))
			_tri(o, Vector3(x, 0.55, z), Vector3(x, 0.1, z + 0.62), tip + Vector3.UP * 0.1, Vector3(s, 1, 1), GRIT_LIT, Vector3(x, -1, z))
			_tri(o, Vector3(x, 0.55, z), Vector3(x, 0.1, z - 0.62), tip + Vector3.UP * 0.1, Vector3(s, 1, -1), GRIT_LIT, Vector3(x, -1, z))
	# The deck: setts across it, and what holds a body on the hump. Parapets with coping stones.
	var steps := 20
	var from := r.position.y + 1.4
	var each := (r.end.y - 1.2 - from) / steps
	for i in steps:
		var za := from + each * i
		var zb := za + each
		var zm := (za + zb) * 0.5
		var ya := _deck(za, r)
		var yb := _deck(zb, r)
		var sett := SLATE.lerp(GRIT_LIT, 0.25 + 0.3 * (i % 2))
		_quad(o, Vector3(c.x - 3.05, ya, za), Vector3(c.x + 3.05, ya, za), Vector3(c.x + 3.05, yb, zb), Vector3(c.x - 3.05, yb, zb), Vector3.UP, sett, Vector3(c.x, -2.0, zm))
		if _deck(zm, r) > 0.76:
			chunk.solids.append(Solids.box(c.x, zm, 0.0, r.size.x, each, -INF, _deck(zm, r)))
		for s in [-1.0, 1.0]:
			var x: float = c.x + s * 2.86
			var pa := ya + 0.42 + 0.62 * sin(PI * clampf(float(i) / steps, 0.0, 1.0))
			var pb := yb + 0.42 + 0.62 * sin(PI * clampf(float(i + 1) / steps, 0.0, 1.0))
			var pm := Vector3(x, ya, zm)
			for e in [-1.0, 1.0]:
				_quad(o, Vector3(x + e * 0.2, ya - 0.1, za), Vector3(x + e * 0.2, yb - 0.1, zb), Vector3(x + e * 0.2, pb, zb), Vector3(x + e * 0.2, pa, za), Vector3(e, 0, 0), stone if i % 2 else stone.darkened(0.1), pm)
				_quad(o, Vector3(x + e * 0.28, pa, za), Vector3(x + e * 0.28, pb, zb), Vector3(x + e * 0.28, pb + 0.16, zb), Vector3(x + e * 0.28, pa + 0.16, za), Vector3(e, 0, 0), GRIT_LIT, pm)
			_quad(o, Vector3(x - 0.28, pa + 0.16, za), Vector3(x + 0.28, pa + 0.16, za), Vector3(x + 0.28, pb + 0.16, zb), Vector3(x - 0.28, pb + 0.16, zb), Vector3.UP, GRIT_LIT.lightened(0.12), pm)
	for s in [-1.0, 1.0]:
		chunk.solids.append(Solids.box(c.x + s * 2.98, (from + r.end.y - 1.2) * 0.5, 0.0, 0.0, r.end.y - 1.2 - from, -INF, 1.75))
		for z in [from, r.end.y - 1.2]:
			# A stout end stone, and a lantern on it.
			var y := maxf(0.75, Land.height(c.x + s * 2.86, z))
			_box(o, Vector3(c.x + s * 2.86, y - 1.2, z), Vector3(0.7, 2.4, 0.7), stone, 0.0, GRIT_LIT)
			_box(o, Vector3(c.x + s * 2.86, y + 1.2, z), Vector3(0.36, 0.4, 0.36), Color("#FFB347"))
			_lathe(o, Vector3(c.x + s * 2.86, y + 1.6, z), [[0.42, 0.0], [0.16, 0.2], [0.0, 0.42]], 4, [SLATE, GRIT_LIT])
			chunk.obstacles.append(Vector3(c.x + s * 2.95, z, 0.2))


## ---- Stepping stones: a running hop from one to the next (overworld_terrain.gd _blocked lets a body stand on them).
static func _stones(chunk: Dictionary, rect: Rect2, o: Array) -> void:
	for i in STONES.size():
		var s: Array = STONES[i]
		if rect.has_point(Vector2(s[0], s[1])):
			_rock_slab(o, Vector3(s[0], -2.2, s[1]), Vector3(s[2], STONE_TOP + 2.2, s[2] - 0.1), i * 0.7, 50 + i)
			chunk.solids.append(Solids.box(s[0], s[1], 0.0, s[2] - 0.3, s[2] - 0.3, -INF, STONE_TOP))


## ---- Whitewell Baths: a white bathhouse dug into the hill, a terrace before it, the plunge pool below.
static func _baths(ow: Node3D, chunk: Dictionary, rect: Rect2, o: Array, lamps: Array, mo: GDScript) -> void:
	if not rect.has_point(BATHS):
		return
	var white := Color("#F4F0E4")
	var w := 8.4
	var d := 5.6
	var h := 3.5
	var y := Land.height(BATHS.x, BATHS.y - d * 0.5) + 0.55  # the floor: over the ground at the door
	var at := Transform3D(Basis(Vector3.UP, PI), Vector3(BATHS.x, y, BATHS.y))  # its front (+z of the frame) looks north over the town
	chunk.solids.append(Solids.box(BATHS.x, BATHS.y, 0.0, w, d, -INF, y + h, 2.3))
	if mo != null:
		mo.bathhouse(chunk, o, lamps, at)
	else:
		_bathhouse(ow.terrain, o, at, w, h, d, white)
	# The pool: a kerb of dressed stone level with the hill above it, and water with the spring's jade in it.
	var c := POOL.get_center()
	var top := Land.height(c.x, POOL.end.y) + 0.3
	for e in [[Vector2(c.x, POOL.position.y), Vector2(POOL.size.x + 1.0, 0.8)], [Vector2(c.x, POOL.end.y), Vector2(POOL.size.x + 1.0, 0.8)],
			[Vector2(POOL.position.x, c.y), Vector2(0.8, POOL.size.y - 0.8)], [Vector2(POOL.end.x, c.y), Vector2(0.8, POOL.size.y - 0.8)]]:
		_box(o, Vector3(e[0].x, top - 2.6, e[0].y), Vector3(e[1].x, 2.6, e[1].y), SLATE)
		_box(o, Vector3(e[0].x, top - 0.34, e[0].y), Vector3(e[1].x + 0.12, 0.36, e[1].y + 0.12), white.darkened(0.08), 0.0, white)
		chunk.solids.append(Solids.box(e[0].x, e[0].y, 0.0, e[1].x - 0.4, e[1].y - 0.4, -INF, top))
	# Below it, the hill's side stepped in stone: a seat along the front.
	var low := Vector2(c.x, POOL.position.y - 0.9)
	for i in 6:
		_box(o, Vector3(low.x + (i - 2.5) * (POOL.size.x + 1.6) / 6.0, top - 2.9, low.y - 0.06 * (i % 2)), Vector3((POOL.size.x + 1.6) / 6.0, 2.0 - 0.05 * (i % 2), 1.3), SLATE.darkened(0.07 * ((i * 2) % 3)), 0.0, GRIT_LIT)
	chunk.solids.append(Solids.box(low.x, low.y, 0.0, POOL.size.x + 1.5, 0.9, -INF, top - 0.9))
	# A floor a body wades on, knee deep, and the spout that feeds it.
	chunk.solids.append(Solids.box(c.x, c.y, 0.0, POOL.size.x, POOL.size.y, -INF, top - 0.7))
	_box(o, Vector3(c.x, top - 0.2, POOL.end.y + 0.5), Vector3(0.9, 1.3, 0.6), SLATE, 0.0, GRIT_LIT)
	_box(o, Vector3(c.x, top + 0.55, POOL.end.y - 0.1), Vector3(0.3, 0.16, 0.9), PINE)
	var pool := BoxMesh.new()
	pool.size = Vector3(POOL.size.x, 0.05, POOL.size.y)
	Kit._part(chunk.root, pool, Vector3(c.x, top - 0.3, c.y), Kit.mat("toff_pool", Color("#57C9AE"), 0.2, 0.35))


## The bathhouse in boxes (the phone tier); `at` is its floor's middle.
static func _bathhouse(t: Node, o: Array, at: Transform3D, w: float, h: float, d: float, white: Color) -> void:
	_box(o, at * Vector3(0, -3.0, 0), Vector3(w + 0.5, 3.12, d + 0.5), SLATE, 0.0, GRIT_LIT)
	_box(o, at * Vector3(0, 0.0, 0), Vector3(w, h, d), white)
	_roof(t, at, w, h, d, 2.3)
	t._inst(Kit.mesh("gable"), Kit.mat("toff_white", white), t.part_xf(at, Vector3(0, h + 2.3 * 0.43, 0), Vector3(0, 90, 0), Vector3(d * 0.98, 2.3 * 0.86, w - 0.04)))
	# Timber: posts, rails; paper windows; a door under a jade curtain; steps down.
	for x in [-0.5, -0.17, 0.17, 0.5]:
		_box(o, at * Vector3(x * (w - 0.1), 0, d * 0.5 + 0.02), Vector3(0.2, h, 0.12), INDIGO)
	for f in [0.12, h - 0.25]:
		_box(o, at * Vector3(0, f, d * 0.5 + 0.02), Vector3(w + 0.06, 0.18, 0.12), INDIGO)
	for x in [-w * 0.335, w * 0.335]:
		_box(o, at * Vector3(x, 1.2, d * 0.5 + 0.03), Vector3(1.7, 1.3, 0.1), Color("#FFC873"))
		for k in 3:
			_box(o, at * Vector3(x - 0.6 + 0.6 * k, 1.2, d * 0.5 + 0.09), Vector3(0.07, 1.3, 0.06), INDIGO)
		_box(o, at * Vector3(x, 1.8, d * 0.5 + 0.09), Vector3(1.8, 0.07, 0.06), INDIGO)
	_box(o, at * Vector3(0, 0.1, d * 0.5 + 0.03), Vector3(1.5, 2.3, 0.1), INK)
	for i in 3:
		_box(o, at * Vector3(-0.48 + 0.48 * i, 1.55 - 0.08 * (i % 2), d * 0.5 + 0.12), Vector3(0.44, 0.9 + 0.08 * (i % 2), 0.05), JADE.darkened(0.45))
	for i in 3:
		_box(o, at * Vector3(0, -0.85 - 0.0 * i, d * 0.5 + 0.35 + 0.32 * i), Vector3(2.2, 0.85 - 0.22 * i, 0.5), SLATE, 0.0, GRIT_LIT)
	for s in [-1.0, 1.0]:
		var fr := at * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3.ZERO)
		_box(o, fr * Vector3(0, 1.3, w * 0.5 + 0.02), Vector3(0.12, 1.2, 1.4), Color("#FFC873"))
		_box(o, fr * Vector3(0, 1.3, w * 0.5 + 0.06), Vector3(0.12, 1.2, 0.08), INDIGO)


## ---- The moor's old stones, and Verbeia's altar on the north bank.
static func _moor(chunk: Dictionary, rect: Rect2, o: Array, glow: Array, mo: GDScript) -> void:
	for i in CARVED.size():
		var s: Array = CARVED[i]
		var p := Vector2(s[0], s[1])
		if not rect.has_point(p):
			continue
		var g := Land.height(p.x, p.y)
		var yaw := deg_to_rad(s[5])
		var top: float = g + s[4]
		if i == 2:
			# The Pancake: a thin slab lying across two boulders.
			for k in [-1.0, 1.0]:
				var q: Vector2 = p + Vector2(cos(yaw), -sin(yaw)) * k * 0.95
				_rock(o, Vector3(q.x, g - 1.2, q.y), Vector3(1.9, 2.1, 2.3), yaw, GRIT.darkened(0.12), 20 + int(k))
			if mo == null:
				_rock_slab(o, Vector3(p.x, top - 0.5, p.y), Vector3(s[2] * 1.12, 0.5, s[3] * 1.12), yaw, 31)
		elif mo == null:
			_rock_slab(o, Vector3(p.x, g - 1.0, p.y), Vector3(s[2] * 1.06, s[4] + 1.0, s[3] * 1.06), yaw, 30 + i)
		chunk.solids.append(Solids.box(p.x, p.y, yaw, s[2] - 0.5, s[3] - 0.5, -INF, top))
		if mo != null:
			mo.ring_stone(o, glow, s, Vector3(p.x, top, p.y), i == 2)
			continue
		var turn := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, top + 0.035, p.y))
		_rings(glow, turn * Vector3(-0.5, 0, 0), 0.72, 3, 0.6 - yaw)
		_rings(glow, turn * Vector3(0.85, 0, -0.42), 0.36, 2, 2.2 - yaw)
		_rings(glow, turn * Vector3(0.8, 0, 0.5), 0.3, 1, 1.2 - yaw)
	var ring: Vector2 = Vector2(346, 180)
	if rect.has_point(ring):
		# The Twelve Gobshites: each stone leans its own way, as men do in an argument; two of them wear a carved mark.
		for i in 12:
			var a := TAU * (i + 0.5) / 12.0
			var p := ring + Vector2(cos(a), sin(a)) * (RING_R + 0.35 * sin(i * 2.7))
			var h := 2.0 + 0.55 * absf(sin(i * 1.7)) + (0.5 if i % 5 == 0 else 0.0)
			var lean := Basis(Vector3.UP, -a + PI * 0.5) * Basis.from_euler(Vector3(0.13 * sin(i * 3.1), 0.0, 0.14 * cos(i * 2.3)))
			_block(o, Transform3D(lean, _at(p.x, p.y) - Vector3.UP * 0.5), 1.25, h + 0.3, 0.7, GRIT.lerp(INDIGO, 0.2 * (i % 3) * 0.5), 0.84, GRIT_LIT)
			_block(o, Transform3D(lean, _at(p.x, p.y) - Vector3.UP * 0.5) * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.12, h + 0.3, 0)), 0.86, 0.35, 0.5, GRIT, 0.6, GRIT_LIT)
			chunk.obstacles.append(Vector3(p.x, p.y, 0.6))
			if i % 4 == 1:
				var face := Transform3D(lean, _at(p.x, p.y) - Vector3.UP * 0.5) * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, h * 0.72, -0.36))
				var g := _new()
				_rings(g, Vector3.ZERO, 0.36, 2, 1.57)
				_add(glow, g, face)
	if rect.has_point(CAIRN):
		var g := Land.height(CAIRN.x, CAIRN.y)
		var k := 0
		for layer in [[10, 0.86, 0.0, 2.1], [8, 0.6, 0.95, 2.0], [5, 0.33, 1.8, 1.8], [1, 0.0, 2.5, 1.7]]:
			for i in int(layer[0]):
				var a := TAU * (i + 0.37 * k) / float(layer[0])
				var r: float = layer[1] * CAIRN_R
				var p := CAIRN + Vector2(cos(a), sin(a)) * r
				var s: float = layer[3] * (0.85 + 0.25 * absf(sin(k * 2.1)))
				_rock(o, Vector3(p.x, (Land.height(p.x, p.y) if layer[2] == 0.0 else g) + layer[2] - 0.35, p.y), Vector3(s * 1.15, s * 0.8, s), k * 1.3, GRIT.lerp(INDIGO, 0.12 * (k % 3)), 60 + k)
				k += 1
		chunk.solids.append(Solids.boulder(CAIRN.x, CAIRN.y, CAIRN_R, g, 3.9))
	if rect.has_point(TARN):
		_tarn(chunk, o)
	if rect.has_point(ALTAR):
		_altar(chunk, o, glow)


## A boulder with a flat top at `size.y` over `foot`: eight broken sides.
static func _rock_slab(o: Array, foot: Vector3, size: Vector3, yaw: float, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 500 + seed_
	var b := Basis(Vector3.UP, yaw)
	var mid := foot + Vector3.UP * size.y * 0.5
	var rows: Array = [[], [], []]
	for c in [Vector2(-0.5, -0.28), Vector2(-0.3, -0.5), Vector2(0.26, -0.5), Vector2(0.5, -0.3), Vector2(0.5, 0.26), Vector2(0.28, 0.5), Vector2(-0.3, 0.5), Vector2(-0.5, 0.3)]:
		var q: Vector2 = c * rng.randf_range(0.93, 1.05) * Vector2(size.x, size.z)
		var spread := rng.randf_range(1.02, 1.2)
		rows[0].append(foot + b * Vector3(q.x * spread, 0, q.y * spread))
		rows[1].append(foot + b * Vector3(q.x, size.y - minf(0.24, size.y * 0.4), q.y))
		rows[2].append(foot + b * Vector3(q.x * 0.9, size.y, q.y * 0.88))
	for i in 8:
		var j := (i + 1) % 8
		var out: Vector3 = rows[1][i] + rows[1][j] - foot * 2.0
		out.y = 0.0
		_quad(o, rows[0][i], rows[0][j], rows[1][j], rows[1][i], out, GRIT.lerp(INDIGO, 0.15 * (i % 3)), mid)
		_quad(o, rows[1][i], rows[1][j], rows[2][j], rows[2][i], out.normalized() + Vector3.UP, GRIT_LIT, mid)
		_tri(o, foot + Vector3.UP * size.y, rows[2][i], rows[2][j], Vector3.UP, GRIT_LIT.lightened(0.08), mid)
	_tri(o, rows[0][0], rows[0][3], rows[0][5], Vector3.DOWN, INDIGO, mid)
	_tri(o, rows[0][0], rows[0][5], rows[0][7], Vector3.DOWN, INDIGO, mid)
	_tri(o, rows[0][0], rows[0][1], rows[0][3], Vector3.DOWN, INDIGO, mid)


## The point `out` beyond the Tarn's edge at angle a.
static func _tarn_at(a: float, out: float) -> Vector2:
	return TARN + TARN_DIR * cos(a) * (TARN_L + out) + Vector2(-TARN_DIR.y, TARN_DIR.x) * sin(a) * (TARN_W + out)


## The Tarn: the hill runs into it on the upper side; round the rest a bank of the moor's own earth and stones holds it in.
## A body wades.
static func _tarn(chunk: Dictionary, o: Array) -> void:
	var n := 28
	var water := _new()
	var mid0 := Vector3(TARN.x, TARN_Y, TARN.y)
	var earth := Land.ground_color(TARN.x, TARN.y)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var e0 := _tarn_at(a0, 0.2)
		var e1 := _tarn_at(a1, 0.2)
		_tri(water, mid0, Vector3(e0.x, TARN_Y, e0.y), Vector3(e1.x, TARN_Y, e1.y), Vector3.UP, Color.WHITE, mid0 + Vector3.DOWN)
		var m := _tarn_at((a0 + a1) * 0.5, 0.75)
		if Land.height(m.x, m.y) > TARN_Y + 0.1:
			continue
		var p: Array = []
		for a in [a0, a1]:
			for k in [[-0.15, -0.35], [0.4, 0.22], [1.2, 0.16]]:
				var q := _tarn_at(a, k[0])
				p.append(Vector3(q.x, TARN_Y + float(k[1]), q.y))
			# The outside runs down to the ground, one in one or so.
			var out := 1.2
			var y := TARN_Y + 0.16
			var q2 := _tarn_at(a, out)
			while out < 6.0 and Land.height(q2.x, q2.y) < y + 0.1:
				out += 0.25
				y -= 0.24
				q2 = _tarn_at(a, out)
			p.append(Vector3(q2.x, y - 0.4, q2.y))
		var way := m - TARN
		var mid := Vector3(m.x, TARN_Y - 1.0, m.y)
		_quad(o, p[0], p[1], p[5], p[4], Vector3(-way.x, 2, -way.y), earth.darkened(0.3), mid)
		_quad(o, p[1], p[2], p[6], p[5], Vector3.UP, earth.lightened(0.1), mid)
		_quad(o, p[2], p[3], p[7], p[6], Vector3(way.x, 4, way.y), earth, mid)
		var run := e1 - e0
		chunk.solids.append(Solids.box(m.x, m.y, atan2(-run.y, run.x), run.length(), 0.7, -INF, TARN_Y + 0.2))
		if i % 2 == 0:
			_rock(o, Vector3(m.x, TARN_Y - 0.1, m.y), Vector3(1.0, 0.6, 0.8), a0, GRIT, i)
		var face: Vector3 = (p[2] as Vector3).lerp(p[7], 0.3 + 0.4 * absf(sin(i * 2.1)))
		_rock(o, face - Vector3.UP * 0.35, Vector3(1.3, 0.8, 1.1) * (0.8 + 0.5 * absf(sin(i * 1.3))), a0, GRIT, 40 + i)
	_commit(chunk, water, Kit.mat("toff_tarn", Color("#34506E"), 0.15, 0.12, true), false)
	chunk.solids.append(Solids.box(TARN.x, TARN.y, atan2(-TARN_DIR.y, TARN_DIR.x), TARN_L * 1.7, TARN_W * 1.7, -INF, TARN_Y - 0.35))
	if Kit.dressed():
		# Reeds, and three lily pads.
		for i in 9:
			var q := _tarn_at(PI * 0.55 + 0.42 * i, -0.6 - 0.3 * (i % 2))
			if Land.height(q.x, q.y) > TARN_Y - 0.2:
				continue
			for k in 3:
				var foot := Vector3(q.x + 0.18 * k, TARN_Y - 0.1, q.y + 0.12 * (k % 2))
				_bar(o, foot, foot + Vector3(0.1 * (k - 1), 0.9 + 0.25 * ((i + k) % 3), 0.06 * k), 0.05, PINE)
		for q in [Vector2(1.4, -1.6), Vector2(-1.8, 0.9), Vector2(-0.6, 0.1)]:
			_lathe(o, Vector3(TARN.x + q.x, TARN_Y + 0.02, TARN.y + q.y), [[0.42, 0.0], [0.42, 0.05], [0.0, 0.05]], 8, [PINE])


## Verbeia's altar: a slab on a block, two snakes of jade light on it (the river's goddess holds one in each hand), a rope of
## paper charms between two posts behind.
static func _altar(chunk: Dictionary, o: Array, glow: Array) -> void:
	var at := _at(ALTAR.x, ALTAR.y)
	_box(o, at - Vector3.UP * 0.5, Vector3(2.8, 0.7, 2.2), SLATE, 0.0, GRIT_LIT)
	_block(o, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.2), 1.6, 1.0, 1.0, GRIT, 0.84)
	_box(o, at + Vector3.UP * 1.2, Vector3(2.0, 0.24, 1.3), SLATE, 0.0, GRIT_LIT)
	_lathe(o, at + Vector3.UP * 1.44, [[0.16, 0.0], [0.36, 0.2], [0.36, 0.28], [0.28, 0.28], [0.0, 0.2]], 8, [BRASS])
	_lathe(glow, at + Vector3.UP * 1.62, [[0.26, 0.0], [0.17, 0.3], [0.05, 0.52], [0.0, 0.66]], 6, [Color.WHITE])
	for s in [-1.0, 1.0]:
		var last := Vector3(0.36 * s, 0.32, 0.47)
		for i in range(1, 8):
			var y := 0.32 + 0.11 * i
			var p := Vector3((0.36 + 0.12 * sin(i * 1.5)) * s, y, 0.52 - 0.08 * (y - 0.2))
			_bar(glow, at + last, at + p, 0.07, Color.WHITE)
			last = p
		var post := at + Vector3(1.9 * s, 0, -1.0)
		_box(o, post - Vector3.UP * 0.4, Vector3(0.22, 3.0, 0.22), RED)
		_box(o, post - Vector3.UP * 0.4, Vector3(0.36, 0.7, 0.36), INK)
		chunk.obstacles.append(Vector3(post.x, post.z, 0.2))
	for i in 8:
		var x0 := -1.9 + 3.8 * i / 8.0
		var x1 := -1.9 + 3.8 * (i + 1) / 8.0
		var y0 := 2.0 + 0.11 * x0 * x0
		var y1 := 2.0 + 0.11 * x1 * x1
		_bar(o, at + Vector3(x0, y0, -1.0), at + Vector3(x1, y1, -1.0), 0.13, PAPER.darkened(0.15))
		if i % 2 == 1:
			_box(o, at + Vector3(x0, y0 - 0.75, -0.98), Vector3(0.3, 0.72, 0.03), PAPER, 0.1)
			_box(o, at + Vector3(x0, y0 - 0.6, -0.98), Vector3(0.08, 0.4, 0.05), RED if i % 4 == 1 else INK, 0.1)
	chunk.solids.append(Solids.box(at.x, at.z, 0.0, 1.7, 1.0, -INF, at.y + 1.44))
	chunk.solids.append(Solids.box(at.x, at.z, 0.0, 2.6, 2.0, -INF, at.y + 0.2))

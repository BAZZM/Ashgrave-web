extends RefCounted

## The east land's Blender-made rocks, gates and pines (game/desk/toff/, docs/TOFFLEY.md "The models"): what the desktop
## tier draws in place of overworld_toff.gd's boxes. In the desktop add-on, never the core pack: overworld_toff.gd asks for
## it with Run.desk and builds its own boxes when there is none (the phone tier). A model comes as flat-coloured parts; its
## triangles go into the chunk's one mesh in the land's own colours, so it is shaded and inked as everything beside it.

const Toff := preload("res://scripts/overworld_toff.gd")
const Solids := preload("res://scripts/solids.gd")

## The colours of a model's parts, by the name of the part's material; a rock's own are in `_rock_col`.
const COLS := {"iron_grey": Toff.GRIT, "iron_dark": Color("#454B62"), "verdigris": Color("#365441"), "cloth_slate": Color("#4C7156"), "robe_charcoal": Color("#4A3D45"),
	"blood_dark": Toff.RED, "iron_black": Color("#262B42"), "leather": Color("#B99A5E"), "cloth_bone": Toff.PAPER, "bone_ivory": Color("#7E7A78")}
const MOSS := Color("#5F6650")

## The Cow's and the Calf's middles, turned half round: the sheer face looks north over the valley, the shelves behind it
## step down into the hill. The y is what their ledges' tops are over.
const COW_AT := Vector3(400.5, 7.6, 151.0)
const CALF_AT := Vector3(376.4, 5.65, 136.8)
## What a body stands on, read off the models' shelves, in each model's own frame: [x from, x to, z from, z to, top].
const COW := [
	# The low shelf behind, a stride up from the hill.
	[-8.4, -5.4, -7.1, -3.2, 5.1], [-10.6, -8.4, -4.5, -3.5, 4.8], [-5.4, -2.4, -7.6, -3.2, 5.55], [-2.4, 5.0, -7.8, -6.4, 5.8], [5.0, 10.3, -7.6, -3.4, 5.95],
	# The west end's shelf (the climb from the big boulder), and the one behind the summit.
	[6.9, 9.4, -4.5, 2.0, 8.5], [9.4, 12.1, -4.5, 2.0, 8.7], [-2.4, 0.2, -6.4, -2.0, 8.45], [0.2, 5.3, -6.6, -2.9, 8.95], [2.8, 6.7, -3.5, -2.9, 9.4],
	# The east end's shelf and the one over it.
	[-11.7, -7.3, -3.5, 2.5, 6.3], [-7.4, -2.4, -3.2, 3.5, 10.1],
	# Under the summit, the summit, and its lip.
	[3.0, 7.0, -3.0, 2.8, 11.6], [-2.7, 3.1, -2.1, 3.6, 12.8], [-2.2, 2.3, 3.6, 4.4, 11.4],
	# Three stones leaning on the foot of the sheer face.
	[-9.2, -5.4, 3.2, 5.8, 1.4], [2.2, 4.0, 4.4, 6.0, 1.05], [6.2, 9.0, 2.8, 5.6, 1.8]]
const CALF := [[-1.8, 0.0, -2.2, -0.8, 5.45], [0.0, 2.7, -2.2, -0.8, 5.8], [-2.3, 0.0, -0.8, 0.6, 5.3], [0.0, 2.7, -0.8, 0.6, 5.6], [-2.2, 0.0, 0.6, 1.8, 4.85], [0.0, 2.6, 0.6, 1.8, 5.3],
	[-1.8, 0.4, 2.3, 2.7, 3.3], [-1.7, 0.7, 1.8, 2.3, 4.6], [0.7, 2.3, 1.8, 2.3, 3.7], [-3.2, -2.1, -1.6, 2.2, 3.75], [2.6, 3.3, -0.6, 1.8, 3.9], [3.3, 4.0, 0.2, 2.0, 1.0], [-4.0, -3.2, 0.0, 2.0, 0.9]]
## Red rope where each climb is, foot to top, in world heights: [foot, top].
const ROPES := [[Vector3(385.9, 9.9, 151.5), Vector3(385.9, 13.1, 151.65)], [Vector3(387.9, 13.0, 152.6), Vector3(388.0, 16.4, 152.6)], [Vector3(392.95, 16.1, 151.4), Vector3(393.1, 19.2, 151.4)],
	[Vector3(397.0, 19.2, 150.6), Vector3(397.1, 20.5, 150.6)], [Vector3(412.6, 10.0, 150.6), Vector3(412.5, 13.9, 150.6)], [Vector3(408.0, 13.9, 150.6), Vector3(407.9, 17.7, 150.6)],
	[Vector3(375.4, 7.0, 139.35), Vector3(375.4, 11.3, 138.7)]]
const CHEST := Vector3(401.6, 20.4, 150.6)

## Loose gritstone: [model, x, z, scale, turn in degrees, how far it is sunk]. The first is the way up the Cow's west end.
const BOULDERS := [["rock_grit_1", 385.9, 153.5, 2.1, 0.0, 0.15],
	["rock_grit_3", 384.6, 141.4, 1.1, 25.0, 0.1], ["rock_grit_1", 397.6, 139.6, 1.0, 70.0, 0.1], ["rock_grit_2", 404.6, 140.4, 1.25, 200.0, 0.12], ["rock_grit_2", 383.4, 131.8, 0.9, 130.0, 0.1],
	["rock_grit_3", 369.6, 143.2, 1.2, 100.0, 0.15], ["rock_grit_3", 411.6, 141.0, 1.35, 340.0, 0.15],
	["rock_grit_3", 431.7, 181.4, 0.9, 60.0, 0.1], ["rock_grit_1", 419.0, 183.2, 1.0, 20.0, 0.1], ["rock_grit_2", 429.6, 171.4, 1.1, 300.0, 0.1], ["rock_grit_2", 423.6, 185.2, 0.8, 170.0, 0.08]]
## [model, x, z, turn in degrees, scale]: over the path up to the baths, and at the way in to the Twelve Gobshites.
const GATES := [["gate_torii", 319.45, 112.0, -10.3, 1.25], ["gate_torii_old", 341.4, 170.5, 26.0, 1.25]]
## What stands for each of Toff.PINES, in its order: [model, scale].
const PINE_KINDS := [["pine_tall", 0.85], ["pine_low", 1.5], ["pine_low", 1.3], ["pine_wind", 0.7], ["pine_low", 1.1], ["pine_wind", 0.95], ["pine_wind", 0.9], ["pine_wind", 0.95], ["pine_low", 1.4], ["pine_wind", 0.95], ["pine_wind", 0.9]]
## More of them on the moor's edge, by the baths and by the tea house: [model, x, z, turn in degrees, scale].
const MORE_PINES := [["pine_wind", 300.2, 126.6, 200.0, 1.0], ["pine_low", 324.6, 123.4, 30.0, 1.2], ["pine_low", 353.4, 48.6, 120.0, 1.2], ["pine_wind", 415.0, 142.6, 20.0, 1.0], ["pine_low", 366.6, 134.0, 250.0, 1.3], ["pine_wind", 355.4, 183.6, 330.0, 0.9]]

static var _made := {}


## A model as overworld_toff.gd's lists are: vertices, normals, colours, ink directions; no index.
static func model(name: String) -> Array:
	if _made.has(name):
		return _made[name]
	var out := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector3Array()]
	_made[name] = out
	var scene: PackedScene = Run.desk("res://desk/toff/%s.glb" % name)
	if scene == null:
		return out
	var root := scene.instantiate()
	var rock := name.begins_with("rock")
	var crag_ := name == "rock_cow" or name == "rock_calf"
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false) + ([root] if root is MeshInstance3D else []):
		for s in mi.mesh.get_surface_count():
			var part := mi.mesh.surface_get_material(s).resource_name
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in range(0, idx.size(), 3):
				var up := n[idx[t]] + n[idx[t + 1]] + n[idx[t + 2]]
				if crag_ and part == "iron_grey" and up.y < 2.25:
					_beds(out, [v[idx[t]], v[idx[t + 1]], v[idx[t + 2]]], [n[idx[t]], n[idx[t + 1]], n[idx[t + 2]]])
					continue
				var col: Color = _rock_col(part, up.y / 3.0) if rock else COLS.get(part, Toff.SLATE)
				for k in 3:
					out[0].append(v[idx[t + k]])
					out[1].append(n[idx[t + k]])
					out[2].append(col)
	root.free()
	# The ink line is pushed the way all the faces at a corner look together, so it stays closed over an edge.
	var sum := {}
	for i in out[0].size():
		var key := Vector3i((out[0][i] as Vector3) * 500.0)
		sum[key] = (sum.get(key, Vector3.ZERO) as Vector3) + out[1][i]
	for i in out[0].size():
		out[3].append((sum[Vector3i((out[0][i] as Vector3) * 500.0)] as Vector3).normalized())
	return out


## A loose rock's colours: what looks up is lit, or mossed.
static func _rock_col(part: String, up: float) -> Color:
	if part == "iron_dark":
		return COLS.iron_dark
	if part == "verdigris":
		return Toff.GRIT_LIT.lerp(MOSS, 0.55)
	return Toff.GRIT.lerp(Toff.GRIT_LIT, 0.75) if up > 0.75 else Toff.GRIT


## Gritstone lies in beds BED deep, dipping a little: a face of the crag is cut where one ends and the next begins, each a
## tone of its own, with a dark crack in places between two.
const BED := 2.3
const CRACK := 0.13

static func _bed(p: Vector3) -> float:
	return p.y + p.x * 0.05 + p.z * 0.04 + 0.8


static func _beds(out: Array, v: Array, n: Array) -> void:
	var lo := minf(_bed(v[0]), minf(_bed(v[1]), _bed(v[2])))
	var hi := maxf(_bed(v[0]), maxf(_bed(v[1]), _bed(v[2])))
	for k in range(int(floorf(lo / BED)), int(floorf(hi / BED)) + 1):
		var stone: Color = Toff.GRIT.lerp(Toff.INDIGO, 0.3 * absf(sin(k * 2.3 + 0.6))).lerp(Toff.GRIT_LIT, 0.18 * (k % 2))
		for e in [[k * BED, (k + 1) * BED - CRACK, false], [(k + 1) * BED - CRACK, (k + 1) * BED, true]]:
			var poly := _cut(_cut([v, n], e[0], 1.0), e[1], -1.0)
			for i in range(1, (poly[0] as Array).size() - 1):
				var mid: Vector3 = (poly[0][0] + poly[0][i] + poly[0][i + 1]) / 3.0
				var gap: bool = e[2] and sin(mid.x * 0.9 + mid.z * 1.3 + k * 2.0) > -0.1
				for q in [0, i, i + 1]:
					out[0].append(poly[0][q])
					out[1].append(poly[1][q])
					out[2].append(COLS.iron_dark if gap else stone)


## The part of a polygon [points, normals] whose _bed is over `at` (side 1) or under it (side -1).
static func _cut(poly: Array, at: float, side: float) -> Array:
	var out := [[], []]
	var m: int = (poly[0] as Array).size()
	for i in m:
		var j := (i + 1) % m
		var a := (_bed(poly[0][i]) - at) * side
		var b := (_bed(poly[0][j]) - at) * side
		if a >= 0.0:
			out[0].append(poly[0][i])
			out[1].append(poly[1][i])
		if a * b < 0.0:
			var t := a / (a - b)
			out[0].append((poly[0][i] as Vector3).lerp(poly[0][j], t))
			out[1].append((poly[1][i] as Vector3).lerp(poly[1][j], t).normalized())
	return out


static func _put(o: Array, name: String, at: Vector3, yaw: float, size: float) -> void:
	Toff._add(o, model(name), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at))


## The Cow and Calf, in place of overworld_toff.gd _crag's boxes. The chest is put up there, at CHEST.
static func crag(chunk: Dictionary, rect: Rect2, o: Array) -> void:
	for r in [["rock_cow", COW_AT, COW], ["rock_calf", CALF_AT, CALF]]:
		var at: Vector3 = r[1]
		if rect.has_point(Vector2(at.x, at.z)):
			_put(o, r[0], at, PI, 1.0)
		for l in r[2]:
			var mid := Vector2(at.x - (l[0] + l[1]) * 0.5, at.z - (l[2] + l[3]) * 0.5)
			if rect.has_point(mid):
				chunk.solids.append(Solids.box(mid.x, mid.y, 0.0, l[1] - l[0], l[3] - l[2], -INF, at.y + l[4]))
	for r in ROPES:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		if rect.has_point(Vector2(a.x, a.z)):
			Toff._bar(o, a, b, 0.16, Toff.RED)
			for k in int(a.distance_to(b) / 1.1) + 1:
				Toff._box(o, a.move_toward(b, 0.3 + 1.1 * k), Vector3(0.36, 0.2, 0.36), Toff.RED.darkened(0.2))
			Toff._box(o, b - Vector3.UP * 0.05, Vector3(0.5, 0.35, 0.5), Toff.INDIGO)


## Boulders, gates and pines.
static func scatter(chunk: Dictionary, rect: Rect2, o: Array) -> void:
	for b in BOULDERS:
		if rect.has_point(Vector2(b[1], b[2])):
			var s: float = b[3]
			var yaw := deg_to_rad(b[4])
			var at: Vector3 = Toff._at(b[1], b[2]) - Vector3.UP * float(b[5])
			_put(o, b[0], at, yaw, s)
			var size: Vector3 = {"rock_grit_1": Vector3(2.3, 1.2, 1.7), "rock_grit_2": Vector3(1.75, 0.95, 1.95), "rock_grit_3": Vector3(3.2, 0.9, 2.4)}[b[0]] * s
			chunk.solids.append(Solids.box(b[1], b[2], yaw, size.x, size.z, -INF, at.y + size.y))
	for g in GATES:
		if rect.has_point(Vector2(g[1], g[2])):
			var yaw := deg_to_rad(g[3])
			var at: Vector3 = Toff._at(g[1], g[2])
			# Each post stands on its own ground: the gate is set at the lower of the two.
			var side := Vector3(cos(yaw), 0, -sin(yaw)) * 1.75 * float(g[4])
			at.y = minf(Land.height(at.x + side.x, at.z + side.z), Land.height(at.x - side.x, at.z - side.z))
			_put(o, g[0], at, yaw, g[4])
			for k in [-1.0, 1.0]:
				chunk.obstacles.append(Vector3(at.x + side.x * k, at.z + side.z * k, 0.4))
	for p in MORE_PINES:
		if rect.has_point(Vector2(p[1], p[2])):
			pine(o, p[0], Toff._at(p[1], p[2]), deg_to_rad(p[3]), p[4])
			chunk.obstacles.append(Vector3(p[1], p[2], 0.45))


static func pine(o: Array, name: String, at: Vector3, yaw: float, size: float) -> void:
	_put(o, name, at, yaw, size)

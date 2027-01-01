extends RefCounted
## The cel look's town on the desktop tier: Ballusbag's buildings drawn in Blender (tools/parts/town, by overworld_spots.gd
## drawn_mesh), and the tiles, flags and crests a homestead or a clan's fort is dressed in. Loaded by
## overworld_places.gd only when that look and tier ask (the phone tier never loads it: its memory limits have no
## room for the script or the instances).

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")

## The dressing of homes and forts (docs/ART_BIBLE_CEL.md section 10). Each is one mesh with its colours in the vertices, under Kit.baked_mat, so a chunk draws all of a kind at once.
const TILE := Color("#3A4775")
const TILE_RIB := Color("#232B4E")
const TILE_EDGE := Color("#93A2C6")
const INK := Color("#0D0F1A")
const PAPER := Color("#EFE7D2")
## A curved roof of four sides 1 wide, from its top to its lifted eave: [out, up], the foot at 0, the top at 1.
const HIP := [Vector2(0.0, 1.0), Vector2(0.14, 0.62), Vector2(0.3, 0.3), Vector2(0.5, 0.06), Vector2(0.62, 0.0), Vector2(0.7, 0.03)]
## A clan's crest by its mask (clan.gd MASKS), as brush marks in a box 1 wide and 1 high: [x, y, width, height, turn in
## degrees], a sixth entry for a mark in ink over the paper.
const CRESTS := {
	"fox": [[-0.33, 0.27, 0.14, 0.46, 14.0], [0.33, 0.27, 0.14, 0.46, -14.0], [-0.17, 0.2, 0.13, 0.3, -52.0], [0.17, 0.2, 0.13, 0.3, 52.0],
		[-0.21, -0.17, 0.14, 0.6, 38.0], [0.21, -0.17, 0.14, 0.6, -38.0], [0.0, -0.36, 0.13, 0.13, 45.0]],
	"helm": [[0.0, 0.0, 0.66, 0.84, 0.0], [0.0, 0.42, 0.42, 0.12, 0.0], [0.0, 0.1, 0.52, 0.09, 0.0, 1], [0.0, -0.18, 0.08, 0.5, 0.0, 1]],
	"reed": [[-0.26, 0.0, 0.1, 0.92, 14.0], [0.0, 0.04, 0.12, 1.0, 0.0], [0.26, 0.0, 0.1, 0.92, -14.0], [0.0, -0.2, 0.78, 0.1, 6.0]],
	"crow": [[-0.27, 0.12, 0.13, 0.62, 56.0], [0.27, 0.12, 0.13, 0.62, -56.0], [-0.34, -0.06, 0.1, 0.38, 38.0], [0.34, -0.06, 0.1, 0.38, -38.0],
		[0.0, -0.06, 0.2, 0.56, 0.0], [0.0, -0.36, 0.14, 0.14, 45.0], [0.0, 0.3, 0.17, 0.17, 45.0]],
}
static var _baked := {}


## One triangle facing `n`, one flat colour.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	var f := (b - a).cross(c - a).normalized()
	var out := f if f.dot(n) > 0.0 else -f
	st.set_color(col)
	st.set_normal(out)
	for p in ([a, c, b] if f.dot(n) > 0.0 else [a, b, c]):
		st.add_vertex(p)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_tri(st, a, b, c, n, col)
	_tri(st, a, c, d, n, col)


static func _box(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, turn := 0.0) -> void:
	var b := Basis(Vector3(0, 0, 1), deg_to_rad(turn))
	for i in 6:
		var n := Vector3.ZERO
		n[i >> 1] = 1.0 if i & 1 else -1.0
		var u := Vector3.ZERO
		u[((i >> 1) + 1) % 3] = 1.0
		var v := n.cross(u)
		var h := size * 0.5
		_quad(st, at + b * ((n + u + v) * h), at + b * ((n - u + v) * h), at + b * ((n - u - v) * h), at + b * ((n + u - v) * h), b * n, col)


## A paper mark lying on a flag's face (x its thickness): `size` along z and y, turned by `a`.
static func _side(st: SurfaceTool, at: Vector3, size: Vector2, a: float) -> void:
	# The flag is narrower than it is high, so the turn is made in its own proportions (0.9 by 1.5 m).
	var q: Array = []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector2 = (c * size * 0.5 * Vector2(0.9, 1.5)).rotated(-a) / Vector2(0.9, 1.5)
		q.append(at + Vector3(0, p.y, p.x))
	_quad(st, q[0], q[1], q[2], q[3], Vector3(signf(at.x), 0, 0), PAPER)


## The finer [mesh, material] for a homestead's or fort's boxes of material `key` (overworld_build.gd boxes), or [] for
## the plain block: tiles on roofs and wall caps, a crest on a flag,
## and a clan's own on its banner ("crest_" and its mask).
static func piece(key: String) -> Array:
	match key:
		"thatch", "tile":
			return [baked("slab"), Kit.baked_mat()]
		"cloth_red":
			return [baked("flag"), Kit.baked_mat()]
		"crest_fox", "crest_helm", "crest_reed", "crest_crow":
			return [baked(key), Kit.baked_mat()]
		"hip", "skirt":
			return [baked(key), Kit.baked_mat()]
	return []


## A mesh of this file by name, made once.
static func baked(key: String) -> Mesh:
	if _baked.has(key):
		return _baked[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match key:
		"hip":
			_hip(st, 0)
		"skirt":
			_hip(st, 1)
		"slab":
			# A roof slab the size of a block: courses down its slope (z), pale tile ends at both edges.
			_box(st, Vector3(0, -0.05, 0), Vector3(1.0, 0.9, 0.98), INK)
			for i in 9:
				_box(st, Vector3(-0.5 + (i + 0.5) / 9.0, 0.38, 0), Vector3(1.0 / 9.0 - 0.03, 0.24, 1.0), TILE)
				_box(st, Vector3(-0.5 + (i + 0.5) / 9.0, 0.3, 0), Vector3(1.0 / 9.0 - 0.035, 0.3, 1.02), TILE_EDGE)
			for i in 10:
				_box(st, Vector3(clampf(-0.5 + i / 9.0, -0.485, 0.485), 0.5, 0), Vector3(0.03, 0.36, 1.0), TILE_RIB)
		"flag":
			# A flag the size of a block, thin along x, with the banner's crest on both faces.
			_box(st, Vector3.ZERO, Vector3.ONE, Color("#D23A2A"))
			for i in 9:
				var a := TAU * (i + 1.2) / 11.0
				for sx in [-0.55, 0.55]:
					_side(st, Vector3(sx, 0.08 + cos(a) * 0.2, sin(a) * 0.32), Vector2(0.25, 0.035 + 0.006 * i), a)
			for sx in [-0.55, 0.55]:
				_side(st, Vector3(sx, 0.08, 0.0), Vector2(0.09, 0.62), 0.4)
		"crest_fox", "crest_helm", "crest_reed", "crest_crow":
			for m in CRESTS[key.trim_prefix("crest_")]:
				_box(st, Vector3(m[0], m[1], 0), Vector3(m[2], m[3], 1.0 if m.size() < 6 else 1.2), PAPER if m.size() < 6 else INK, m[4])
	st.index()
	var arrays := st.commit_to_arrays()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	MeshKit._arrays[m] = arrays
	_baked[key] = m
	return m


## A roof of four sides 1 wide and 1 high standing on y 0; `from` 1 leaves its top open, for the storey that rises out of it.
static func _hip(st: SurfaceTool, from: int) -> void:
	var n := 4
	for side in 4:
		var b := Basis(Vector3.UP, side * PI * 0.5)
		for j in range(from, HIP.size() - 1):
			var a: Vector2 = HIP[j]
			var c: Vector2 = HIP[j + 1]
			for i in n * 2 + 1:
				var rib := i % 2 == 0
				var u0 := -1.0 + floorf(i * 0.5) * 2.0 / n + (0.0 if rib else 0.07)
				var u1 := u0 + (0.07 if rib else 2.0 / n - 0.07)
				if i == n * 2:
					u0 = 0.93
					u1 = 1.0
				var at := func(u: float, k: int) -> Vector3:
					var h: Vector2 = HIP[k]
					return b * Vector3(u * h.x, h.y + (0.0 if k < 4 else 0.12 if k == 4 else 0.24) * pow(absf(u), 4.0), h.x)
				_quad(st, at.call(u0, j), at.call(u1, j), at.call(u1, j + 1), at.call(u0, j + 1), b * Vector3(0, 1, 0.6), TILE_RIB if rib else TILE)
				if j == HIP.size() - 2:
					var d := Vector3(0, -0.12, 0)
					var e0: Vector3 = at.call(u0, j + 1)
					var e1: Vector3 = at.call(u1, j + 1)
					_quad(st, e0, e1, e1 + d, e0 + d, b * Vector3(0, 0, 1), INK if rib else TILE_EDGE)
					_quad(st, e0 + d, e1 + d, b * Vector3(u1 * 0.3, -0.02, 0.3), b * Vector3(u0 * 0.3, -0.02, 0.3), Vector3(0, -1, 0), INK)
	if from == 0:
		_box(st, Vector3(0, 1.06, 0), Vector3(0.09, 0.2, 0.09), INK)
		_box(st, Vector3(0, 1.26, 0), Vector3(0.05, 0.3, 0.05), Color("#D9A441"))


## The town's one-off buildings and its cross, each drawn whole: [piece, middle, turn in degrees, height (over the ground, or in
## the world with "a"), "a" or ""], and the ground their old blocks (overworld_places.gd TOWN_BLOCKS) stand on, left out here.
const LANDMARKS := [["town_church", Vector2(16.7, -14.5), 0.0, 0.0, "", Rect2(8, -17.5, 17, 7)], ["town_cross", Vector2(-3.6, -6), 0.0, 0.0, "", Rect2(-4, -7, 1, 2)],
	["town_warehouse_1", Vector2(21, 95), 180.0, 0.9, "a", Rect2(16, 90.5, 9.8, 9)], ["town_warehouse_2", Vector2(31.5, 95), 180.0, 0.9, "a", Rect2(28, 90.5, 7.2, 9)]]


static func replaces(p: Vector2) -> bool:
	for m in LANDMARKS:
		if (m[5] as Rect2).has_point(p):
			return true
	return p.y < -39.0  # the gate at the end of the north road's paving (overworld_spots.gd GATES)


## A piece drawn in Blender (overworld_spots.gd drawn_mesh) in the chunk's batches.
static func draw(t: Node, key: String, at: Transform3D) -> void:
	t._inst(Kit.spots().drawn_mesh(key), null, at)


## A house of the town, `w` x `h` x `d` under a roof rising `rise`, its front to +z: a timbered or (north of z 0) a stone
## one, alone or in a row, whose houses are two storeys and may keep a shop.
static func home(t: Node, at: Transform3D, w: float, h: float, d: float, rise: float, stone: bool) -> void:
	if h < 4.0:
		draw(t, "town_house_stone" if stone else "town_house", at * Transform3D(Basis.from_scale(Vector3(w / 7.0, h / 3.2, d / 6.0)), Vector3.ZERO))
		return
	var v := int(absf(at.origin.x * 3.0 + at.origin.z * 5.0))
	var market := Vector2(at.origin.x, at.origin.z + 6.0).length() < 16.0
	var key := "town_row_shop" if v % 3 == 0 or (market and v % 3 == 1) else ("town_row_stone" if stone else "town_row_timber")
	draw(t, key, at * Transform3D(Basis.from_scale(Vector3(w / 4.0, (h + rise) / 7.8, d / 6.0)), Vector3.ZERO))


## A length of the town wall.
static func wall(t: Node, p: Vector2, yaw: float, length: float, y: float) -> void:
	draw(t, "town_wall", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(length / 4.0, 1, 1)), Vector3(p.x, y, p.y)))


## A gate tower at angle `a` of the ring, its red hangings to the town and to the road.
static func tower(t: Node, q: Vector2, a: float, qy: float) -> void:
	draw(t, "town_gate_tower", Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(q.x, qy, q.y)))


## The landmarks, the stalls (open to the market's middle) and the canal's lock, in the chunk `rect`.
static func street(t: Node, rect: Rect2) -> void:
	for m in LANDMARKS:
		var c: Vector2 = m[1]
		if rect.has_point(c):
			var y := float(m[3]) + (0.0 if m[4] == "a" else Land.walk_height(c.x, c.y))
			draw(t, m[0], Transform3D(Basis(Vector3.UP, deg_to_rad(m[2])), Vector3(c.x, y, c.y)))
	for sp: Vector2 in Land.STALLS:
		if rect.has_point(sp):
			draw(t, "town_stall", Transform3D(Basis(Vector3.UP, 0.0 if sp.x < 0.0 else PI), Vector3(sp.x, Land.height(sp.x, sp.y), sp.y)))
	var lock := Vector2(Land.LOCK_X, 72)
	if rect.has_point(lock):
		for gx in [-5.0, 5.0]:
			draw(t, "town_lock_gate", Transform3D(Basis.IDENTITY, Vector3(lock.x + gx, 0, lock.y)))
		for gz in [-4.6, 4.6]:
			draw(t, "town_lock_wall", Transform3D(Basis(Vector3.UP, 0.0 if gz > 0.0 else PI), Vector3(lock.x, 0, lock.y + gz)))


## One of the canal's road bridges (Land.BRIDGES, all of them along z).
static func bridge(t: Node, br: Rect2) -> void:
	var c := br.get_center()
	draw(t, "town_canal_bridge", Transform3D(Basis.from_scale(Vector3(br.size.x / 6.0, 1, br.size.y / 16.0)), Vector3(c.x, 0, c.y)))


static func keep(t: Node, k: Vector2, ky: float) -> void:
	draw(t, "town_keep", Transform3D(Basis.IDENTITY, Vector3(k.x, ky, k.y)))

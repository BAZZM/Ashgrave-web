extends RefCounted
## The cel look's drawn-on town on the desktop tier: the houses and the lines on the big stone pieces. Loaded by
## overworld_places.gd only when that look and tier ask (the phone tier never loads it: its memory limits have no
## room for the script or the instances).

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")

## The Medieval Ninja Magic town (docs/ART_BIBLE_CEL.md section 10): curved tiled roofs with lifted eaves, a stacked keep,
## crested banners. Each is one mesh with its colours in the vertices, under Kit.baked_mat, so a chunk draws all of a kind at once.
const TILE := Color("#3A4775")
const TILE_RIB := Color("#232B4E")
const TILE_EDGE := Color("#93A2C6")
const INK := Color("#0D0F1A")
const PAPER := Color("#EFE7D2")
## Half a gable roof's section, from the ridge to the lifted eave: [out, up] of a roof 1 deep and 1 high whose foot is at
## -0.5. It keeps within a hand of the straight slope a body stands on (solids.gd), and hangs past the wall.
const SLOPE := [Vector2(0.0, 0.5), Vector2(0.24, -0.02), Vector2(0.49, -0.48), Vector2(0.6, -0.61), Vector2(0.69, -0.6)]
## The same for a roof of four sides 1 wide: the foot at 0, the top at 1.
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
	return []


## A mesh of this file by name, made once.
static func baked(key: String) -> Mesh:
	if _baked.has(key):
		return _baked[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match key:
		"tiles":
			_tiles(st)
		"hip":
			_hip(st, 0)
		"skirt":
			_hip(st, 1)
		"banner_red":
			_banner(st, Color("#D23A2A"), PAPER)
		"banner_indigo":
			_banner(st, Color("#2C3557"), PAPER)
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
		"lantern":
			for y in [-0.46, 0.46]:
				_box(st, Vector3(0, y, 0), Vector3(0.62, 0.1, 0.62), INK)
			_box(st, Vector3(0, 0, 0), Vector3(0.86, 0.6, 0.86), Color("#FFB347"))
			_box(st, Vector3(0, 0, 0), Vector3(0.7, 0.82, 0.7), Color("#FFC873"))
	st.index()
	var arrays := st.commit_to_arrays()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	MeshKit._arrays[m] = arrays
	_baked[key] = m
	return m


## A gable roof 1 deep (x), 1 high and 1 wide (z, the ridge), as Kit's "gable": courses of tile between dark ribs, a pale
## line of tile ends along the eave, corners that lift, a heavy ridge that turns up at both ends.
static func _tiles(st: SurfaceTool) -> void:
	var n := 6
	for sx in [-1.0, 1.0]:
		for i in n * 2 + 1:
			var rib := i % 2 == 0
			var z0: float = -0.5 + floorf(i * 0.5) / n + (0.0 if rib else 0.028)
			var z1: float = z0 + (0.028 if rib else 1.0 / n - 0.028)
			if i == n * 2:
				z0 = 0.472
				z1 = 0.5
			var lift := func(z: float, j: int) -> float:
				return 0.13 * pow(absf(z) * 2.0, 4.0) * (0.0 if j < 3 else 0.6 if j == 3 else 1.0)
			for j in SLOPE.size() - 1:
				var a: Vector2 = SLOPE[j]
				var b: Vector2 = SLOPE[j + 1]
				_quad(st, Vector3(a.x * sx, a.y + lift.call(z0, j), z0), Vector3(a.x * sx, a.y + lift.call(z1, j), z1),
					Vector3(b.x * sx, b.y + lift.call(z1, j + 1), z1), Vector3(b.x * sx, b.y + lift.call(z0, j + 1), z0),
					Vector3(sx, 1, 0), TILE_RIB if rib else TILE)
			var e: Vector2 = SLOPE[-1]
			var y0: float = e.y + lift.call(z0, 4)
			var y1: float = e.y + lift.call(z1, 4)
			_quad(st, Vector3(e.x * sx, y0, z0), Vector3(e.x * sx, y1, z1), Vector3(e.x * sx, y1 - 0.07, z1), Vector3(e.x * sx, y0 - 0.07, z0),
				Vector3(sx, 0, 0), INK if rib else TILE_EDGE)
			if rib and i < n * 2:
				continue
			# The soffit, in one piece for a rib and its course.
			var w: Vector2 = SLOPE[2]
			if not rib:
				z0 -= 0.028
				y0 = e.y + lift.call(z0, 4)
			_quad(st, Vector3(e.x * sx, y0 - 0.07, z0), Vector3(e.x * sx, y1 - 0.07, z1), Vector3(w.x * sx, w.y - 0.2, z1), Vector3(w.x * sx, w.y - 0.2, z0), Vector3(-sx * 0.2, -1, 0), INK)
		# The verge: the slope's edge at each end, dark and as thick as a hand.
		for sz in [-1.0, 1.0]:
			for j in SLOPE.size() - 1:
				var a: Vector2 = SLOPE[j]
				var b: Vector2 = SLOPE[j + 1]
				var la := 0.0 if j < 3 else 0.078
				var lb := 0.0 if j < 2 else 0.078 if j == 2 else 0.13
				_quad(st, Vector3(a.x * sx, a.y + la, 0.5 * sz), Vector3(b.x * sx, b.y + lb, 0.5 * sz), Vector3(b.x * sx, b.y + lb - 0.1, 0.5 * sz), Vector3(a.x * sx, a.y + la - 0.1, 0.5 * sz), Vector3(0, 0, sz), INK)
	_box(st, Vector3(0, 0.52, 0), Vector3(0.05, 0.12, 0.98), INK)
	_box(st, Vector3(0, 0.6, 0), Vector3(0.075, 0.035, 1.0), TILE_EDGE)
	for sz in [-1.0, 1.0]:
		for x in [-0.028, 0.028]:
			_tri(st, Vector3(x, 0.58, 0.34 * sz), Vector3(x, 0.58, 0.5 * sz), Vector3(x, 0.86, 0.53 * sz), Vector3(signf(x), 0, 0), INK)
		_quad(st, Vector3(-0.028, 0.58, 0.34 * sz), Vector3(0.028, 0.58, 0.34 * sz), Vector3(0.028, 0.86, 0.53 * sz), Vector3(-0.028, 0.86, 0.53 * sz), Vector3(0, 1, -sz), INK)
		_quad(st, Vector3(-0.028, 0.58, 0.5 * sz), Vector3(0.028, 0.58, 0.5 * sz), Vector3(0.028, 0.86, 0.53 * sz), Vector3(-0.028, 0.86, 0.53 * sz), Vector3(0, 0, sz), INK)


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


## A hanging banner 1 wide and 3 high, its middle at 0: a bar, a cloth with two tails, a crest of one brushed ring, not
## closed, and one stroke. Seen from both sides.
static func _banner(st: SurfaceTool, cloth: Color, mark: Color) -> void:
	_box(st, Vector3(0, 1.46, 0), Vector3(1.24, 0.1, 0.14), INK)
	_box(st, Vector3(0, 0.25, 0), Vector3(1.0, 2.35, 0.06), cloth)
	_box(st, Vector3(0, 1.28, 0), Vector3(1.0, 0.12, 0.07), mark)
	for sz in [-0.03, 0.03]:
		for sx in [-1.0, 1.0]:
			_tri(st, Vector3(0.5 * sx, -0.92, sz), Vector3(0, -0.92, sz), Vector3(0.44 * sx, -1.5, sz), Vector3(0, 0, sz), cloth)
	for i in 9:
		var a := TAU * (i + 1.2) / 11.0
		_box(st, Vector3(sin(a) * 0.3, 0.42 + cos(a) * 0.3, 0), Vector3(0.24, 0.05 + 0.009 * i, 0.08), mark, -rad_to_deg(a))
	_box(st, Vector3(0.02, 0.4, 0), Vector3(0.09, 0.86, 0.085), mark, -24.0)
	_box(st, Vector3(0, -0.55, 0), Vector3(0.44, 0.06, 0.08), mark)

## The cel look's lines on them (rows as TOWN_BLOCKS): feet, string courses with an ink line beneath, slits, buttresses,
## frames round the church's glass, the warehouses' loft windows. A row whose batch its chunk lacks is left out on the phone.
const TRIM := [
	[Vector2(10.5, -14.5), Vector3(4.9, 1.0, 4.9), -0.3, "s"], [Vector2(10.5, -14.5), Vector3(4.62, 0.2, 4.62), 4.0, "s"],
	[Vector2(10.5, -14.5), Vector3(4.62, 0.2, 4.62), 8.4, "s"], [Vector2(10.5, -14.5), Vector3(4.66, 0.07, 4.66), 3.92, "w"],
	[Vector2(10.5, -14.5), Vector3(4.66, 0.07, 4.66), 8.32, "w"], [Vector2(10.5, -14.5), Vector3(4.96, 0.08, 4.96), 12.42, "w"],
	[Vector2(10.5, -14.5), Vector3(0.22, 1.7, 4.46), 5.4, "w"], [Vector2(10.5, -14.5), Vector3(4.46, 1.7, 0.22), 5.4, "w"],
	[Vector2(16.7, -14.5), Vector3(8.3, 0.8, 6.8), -0.3, "s"], [Vector2(16.7, -14.5), Vector3(8.5, 0.16, 0.26), 8.62, "s"],
	[Vector2(12.95, -11.0), Vector3(0.5, 4.8, 0.7), -0.3, "s"], [Vector2(15.45, -11.0), Vector3(0.5, 4.8, 0.7), -0.3, "s"],
	[Vector2(17.95, -11.0), Vector3(0.5, 4.8, 0.7), -0.3, "s"], [Vector2(20.45, -11.0), Vector3(0.5, 4.8, 0.7), -0.3, "s"],
	[Vector2(14.2, -11.24), Vector3(1.1, 2.6, 0.1), 1.6, "w"], [Vector2(16.7, -11.24), Vector3(1.1, 2.6, 0.1), 1.6, "w"],
	[Vector2(19.2, -11.24), Vector3(1.1, 2.6, 0.1), 1.6, "w"], [Vector2(14.2, -11.16), Vector3(0.07, 2.2, 0.04), 1.8, "w"],
	[Vector2(16.7, -11.16), Vector3(0.07, 2.2, 0.04), 1.8, "w"], [Vector2(19.2, -11.16), Vector3(0.07, 2.2, 0.04), 1.8, "w"],
	[Vector2(16.7, -14.5), Vector3(8.04, 0.07, 6.54), 5.1, "w"], [Vector2(24.12, -14.5), Vector3(0.1, 2.4, 1.3), 1.4, "w"],
	[Vector2(22.4, -14.5), Vector3(3.6, 0.7, 5.2), -0.3, "s"],
	[Vector2(21, 95), Vector3(9.3, 1.0, 7.3), 0.4, "sa"], [Vector2(31.5, 95), Vector3(7.3, 1.0, 7.3), 0.4, "sa"],
	[Vector2(21, 95), Vector3(9.2, 0.2, 7.2), 3.95, "sa"], [Vector2(31.5, 95), Vector3(7.2, 0.2, 7.2), 4.15, "sa"],
	[Vector2(21, 95), Vector3(9.24, 0.07, 7.24), 3.87, "wa"], [Vector2(31.5, 95), Vector3(7.24, 0.07, 7.24), 4.07, "wa"],
	[Vector2(21, 95), Vector3(9.06, 0.1, 7.06), 6.9, "wa"], [Vector2(31.5, 95), Vector3(7.06, 0.1, 7.06), 7.7, "wa"],
	[Vector2(17.3, 91.47), Vector3(0.7, 1.0, 0.1), 4.7, "wa"], [Vector2(21.6, 91.47), Vector3(0.7, 1.0, 0.1), 4.7, "wa"],
	[Vector2(23.2, 91.47), Vector3(0.7, 1.0, 0.1), 4.7, "wa"], [Vector2(24.6, 91.47), Vector3(0.7, 1.0, 0.1), 1.9, "wa"],
	[Vector2(22.4, 91.47), Vector3(0.7, 1.0, 0.1), 1.9, "wa"], [Vector2(29.3, 91.47), Vector3(0.7, 1.0, 0.1), 5.0, "wa"],
	[Vector2(33.7, 91.47), Vector3(0.7, 1.0, 0.1), 5.0, "wa"], [Vector2(29.3, 91.47), Vector3(0.7, 1.0, 0.1), 1.9, "wa"],
	[Vector2(33.7, 91.47), Vector3(0.7, 1.0, 0.1), 1.9, "wa"],
]


## The same house in the cel look, drawn on: every line inside its outline is a thin piece of a batch its chunk draws
## anyway (the hull line only follows the outline). Rendered houses: dark walls and near-black timber (posts, a jettied
## upper storey, studs or braces); stone houses (north of z 0) in moonlit slate. Both under a curved tiled roof whose eaves
## lift. Dark panes; a few lantern windows, red shutters, doors and banners, a door curtain or a paper lantern. `v` is the house's own number,
## from where it stands: it picks the details, so a row varies and is the same every time. A rendered house's upper
## walls are pale daub, so the timber reads as drawn lines; a stone house has pale dressed quoins, lintels and sills. `sides`: which gable
## walls stand free and are drawn on (1 the one at -x, 2 at +x).
static func home(t: Node, at: Transform3D, w: float, h: float, d: float, rise: float, door_x: float, chimney: bool, stone: bool, sides: int) -> void:
	var blk := Kit.mesh("block")
	var ink := Kit.mat("wood", Color(0.34, 0.22, 0.12))
	# What a piece is made of: 0 the walls' batch, 1 ink (timber and every drawn line), 2 red cloth, 3 an ember pane,
	# 4 pale daub and dressed stone. Each is [mesh, material, the mesh's size, casts a shadow]. The last four are the
	# window's mesh, which is under a metre and so takes no hull line (look.gd _inkable): a draw each. The ink pieces are
	# the lines themselves, in the palette's black, and cast no shadow: a hull and a shadow pass on them cost 65,000
	# triangles in the town's pin scene for lines a little heavier.
	var pane := Kit.mesh("window")
	var kinds := [[blk, Kit.mat("wallstone", Color("#6E6A62")), Vector3.ONE, true] if stone else [Kit.mesh("house"), Kit.mat("plaster", Color(0.62, 0.56, 0.45)), Vector3(7.0, 3.2, 6.0), true],
		[pane, Kit.mat("inkline", Color(0.02, 0.02, 0.02)), Vector3(0.9, 0.8, 0.1), false], [pane, Kit.mat("cloth_red", Color("#8E2A22")), Vector3(0.9, 0.8, 0.1), false],
		[pane, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0), Vector3(0.9, 0.8, 0.1), false],
		[pane, Kit.mat("daub", Color("#B0AA9E")), Vector3(0.9, 0.8, 0.1), true]]
	var fr := [at]  # the frame the pieces stand in: the house, or a gable wall turned to face +z
	var q := func(p: Vector3, s: Vector3, kind := 1, rot := Vector3.ZERO) -> void:
		t._inst(kinds[kind][0], kinds[kind][1], t.part_xf(fr[0], p, rot, s / kinds[kind][2]), kinds[kind][3])
	# A window on the face at z (o 1 the front, -1 the back): frame, glazing bars (the wall's colour on a dark pane, ink
	# on a lit one), sill, and shutters (shut 1 ink, 2 red).
	var win := func(x: float, y: float, z: float, s: Vector2, lit: bool, shut := 0, o := 1.0) -> void:
		q.call(Vector3(x, y, z + 0.03 * o), Vector3(s.x + 0.16, s.y + 0.16, 0.06))
		if lit:
			q.call(Vector3(x, y, z + 0.05 * o), Vector3(s.x, s.y, 0.06), 3)
		q.call(Vector3(x, y, z + 0.08 * o), Vector3(0.06, s.y, 0.04), 1 if lit else 0)
		q.call(Vector3(x, y + s.y * 0.15, z + 0.08 * o), Vector3(s.x, 0.06, 0.04), 1 if lit else 0)
		q.call(Vector3(x, y - s.y * 0.5 - 0.13, z + 0.09 * o), Vector3(s.x + 0.34, 0.1, 0.18), 4 if stone else 1)
		if stone:
			q.call(Vector3(x, y + s.y * 0.5 + 0.2, z + 0.03 * o), Vector3(s.x + 0.44, 0.24, 0.1), 4)
		for sx in ([-1.0, 1.0] if shut > 0 else []):
			q.call(Vector3(x + sx * (s.x * 0.75 + 0.13), y, z + 0.04 * o), Vector3(s.x * 0.5, s.y + 0.12, 0.06), shut)
	var v := int(absf(at.origin.x * 13.0 + at.origin.z * 7.0))
	var tall := h > 4.0
	var f := d * 0.5
	var ys := 2.7 if tall else h  # where the upper storey starts
	var j := 0.35 if tall and not stone and v % 3 != 2 else 0.0  # the jetty
	var fu := f + j
	var base := 0.75 if tall else 0.45  # a terrace stands 0.3 m in the ground
	var run := (d + 0.6 + j) * 0.5
	var wr := w + (0.02 if tall else 0.4)
	var tiles := Kit.baked_mat()
	var trim := 0 if stone else 1
	var pale := not stone and (tall or v % 3 != 0)
	var pat := v % 3  # the upper storey's timber: studs, braces, or a rail with studs beneath
	if pale and tall:
		q.call(Vector3(0, ys * 0.5, 0), Vector3(w, ys, d), 0)
		q.call(Vector3(0, (ys + h) * 0.5, j * 0.5), Vector3(w, h - ys, d + j), 4)
	else:
		q.call(Vector3(0, h * 0.5, 0), Vector3(w, h, d), 4 if pale else 0)
		if pale:
			q.call(Vector3(0, 0.5, 0), Vector3(w + 0.06, 1.0, d + 0.06), 0)
	q.call(Vector3(0, base * 0.5, 0), Vector3(w + (0.0 if tall else 0.12), base, d + 0.12))
	t._inst(baked("tiles"), tiles, t.part_xf(at, Vector3(0, h + rise * 0.5 + 0.06, j * 0.5), Vector3(0, 90, 0), Vector3(run * 2.0, rise, wr)))
	# The wall under it: a gable that stays beneath the curve.
	t._inst(Kit.mesh("gable"), kinds[0][1], t.part_xf(at, Vector3(0, h + rise * 0.43, j * 0.5), Vector3(0, 90, 0), Vector3((d + j) * 0.98, rise * 0.86, wr - 0.04)))
	for sx in [-1.0, 1.0]:
		if stone:
			continue
		var ex: float = sx * wr * 0.5
		q.call(Vector3(ex, h + rise * 0.41, j * 0.5), Vector3(0.1, rise * 0.82, 0.16))
		q.call(Vector3(ex, h + 0.06, j * 0.5), Vector3(0.1, 0.18, run * 2.0 - 0.2))
		q.call(Vector3(sx * (w * 0.5 - 0.09), ys * 0.5, f + 0.03), Vector3(0.18, ys, 0.08))
		if tall:
			q.call(Vector3(sx * (w * 0.5 - 0.09), (ys + h) * 0.5, fu + 0.03), Vector3(0.18, h - ys, 0.08))
			if v % 3 == 1:
				q.call(Vector3(sx * (w * 0.5 - 0.6), ys + 0.65, fu + 0.02), Vector3(0.1, 1.5, 0.05), 1, Vector3(0, 0, sx * 35.0))
	if chimney or v % 4 == 1:
		var cx := (w * 0.5 - 0.5) * (1.0 if v % 2 == 1 else -1.0)
		q.call(Vector3(cx, h + rise * 0.8, 0), Vector3(0.63, 2.0, 0.72), 0)
		q.call(Vector3(cx, h + rise * 0.8 + 1.05, 0), Vector3(0.8, 0.12, 0.9))
		for sz in [-0.18, 0.18]:
			q.call(Vector3(cx, h + rise * 0.8 + 1.25, sz), Vector3(0.2, 0.3, 0.2))
	if stone:
		q.call(Vector3(0, ys, f + 0.04), Vector3(w, 0.16, 0.1), 0)
		q.call(Vector3(0, ys - 0.11, f + 0.02), Vector3(w, 0.05, 0.05))
		# Dressed quoins, pale on the rubble, up the corners that stand free; a downpipe where the next house joins.
		for sx in [-1.0, 1.0]:
			if sides & (1 if sx < 0.0 else 2) == 0:
				if sx < 0.0:
					q.call(Vector3(-w * 0.5, (base + h) * 0.5, f + 0.06), Vector3(0.1, h - base, 0.1))
				continue
			for i in int((h - base) / 0.45):
				var long := 0.5 if i % 2 == 0 else 0.3
				q.call(Vector3(sx * (w * 0.5 - long * 0.5 + 0.03), base + 0.225 + i * 0.45, f - 0.12), Vector3(long, 0.41, 0.3), 4)
				q.call(Vector3(sx * (w * 0.5 - 0.12), base + 0.225 + i * 0.45, f - 0.4 + long * 0.5), Vector3(0.3, 0.41, 0.8 - long), 4)
	elif tall:
		if j > 0.0 and not pale:
			q.call(Vector3(0, (ys + h) * 0.5, f + j * 0.5), Vector3(w, h - ys, j), 0)
		q.call(Vector3(0, ys - 0.1, f + j * 0.5 + 0.03), Vector3(w, 0.22, j + 0.08))
		q.call(Vector3(0, h - 0.2, fu + 0.03), Vector3(w, 0.14, 0.08))
		var n := int(w / 0.75) if pat != 1 else 0
		var low := ys + (0.3 if h > 5.3 else (h - ys) * 0.5 - 0.7)  # the rail under the windows
		if pat == 2:
			q.call(Vector3(0, low, fu + 0.03), Vector3(w, 0.12, 0.07))
		for i in range(1, n):
			if pat == 0:
				q.call(Vector3(-w * 0.5 + w * i / n, (ys + h) * 0.5, fu + 0.02), Vector3(0.1, h - ys, 0.05))
			else:
				q.call(Vector3(-w * 0.5 + w * i / n, (ys + low) * 0.5, fu + 0.02), Vector3(0.08, low - ys, 0.05))
	elif pale:
		q.call(Vector3(0, 1.14, f + 0.02), Vector3(w, 0.12, 0.05))
		for sx in [-1.0, 1.0]:
			if v % 2 == 0:
				q.call(Vector3(sx * (w * 0.5 - 0.62), 1.75, f + 0.02), Vector3(0.1, 1.7, 0.05), 1, Vector3(0, 0, sx * 38.0))
			q.call(Vector3(sx * 1.1 + door_x, h * 0.5, f + 0.02), Vector3(0.12, h, 0.05))
	# The door: frame, leaf (red on one house in five) with two panels, a hood and a step.
	var leaf := 2 if v % 5 == 3 else 1
	q.call(Vector3(door_x, 1.05, f + 0.03), Vector3(1.34, 2.2, 0.08))
	q.call(Vector3(door_x, 1.0, f + 0.05), Vector3(1.0, 2.0, 0.08), leaf)
	for py in [base + 0.3, base + 0.95]:
		q.call(Vector3(door_x, py, f + 0.1), Vector3(0.6, 0.45, 0.03), 3 - leaf if leaf == 2 else 0)
	q.call(Vector3(door_x, 2.3, f + 0.2), Vector3(1.7, 0.12, 0.44), trim)
	q.call(Vector3(door_x, base * 0.5, f + 0.3), Vector3(1.5, base - 0.25, 0.5), 0)
	# A curtain in two strips over the door, or a paper lantern beside it.
	if v % 5 != 3 and v % 2 == 0:
		for c in 3:
			q.call(Vector3(door_x - 0.34 + c * 0.34, 1.88 - 0.04 * (c % 2), f + 0.14), Vector3(0.31, 0.6 + 0.08 * (c % 2), 0.03), 2 if v % 3 != 1 else 4)
	if v % 3 != 2:
		t._inst(baked("lantern"), tiles, t.part_xf(at, Vector3(door_x + 0.86, 2.0, f + 0.32), Vector3.ZERO, Vector3(0.36, 0.5, 0.36)), false)
		q.call(Vector3(door_x + 0.86, 2.3, f + 0.2), Vector3(0.05, 0.05, 0.4))
	var shut := 2 if v % 4 == 2 else 1 if v % 4 == 0 else 0
	if tall:
		var uy := ys + 1.0 if h > 5.3 else (ys + h) * 0.5
		var xs: Array = [-w * 0.22, w * 0.22] if w > 3.8 else [0.0]
		for i in xs.size():
			win.call(xs[i], uy, fu, Vector2(0.7 if w > 3.8 else 0.9, 1.0), v % 3 == 0 and (v / 3 + i) % 2 == 0, shut)
			if h > 5.3:
				win.call(xs[i], h - 0.75, fu, Vector2(0.55, 0.55), v % 8 == i)
		win.call(w * 0.3, 1.8, f, Vector2(0.9, 0.9), v % 6 == 0)
		win.call(w * 0.2, uy, -f, Vector2(0.7, 0.9), v % 5 == 0, 0, -1.0)
		if v % 4 == 0:
			q.call(Vector3(w * 0.5 - 0.3, ys + 1.75, fu + 0.5), Vector3(0.07, 0.07, 1.0))
			q.call(Vector3(w * 0.5 - 0.3, ys + 1.05, fu + 0.62), Vector3(0.04, 1.3, 0.6), 2)
	else:
		for sx in [-1.0, 1.0]:
			win.call(sx * w * 0.3, 1.75, f, Vector2(1.0, 0.9), sx > 0.0 and v % 3 == 0, shut)
		win.call(-w * 0.2, 1.75, -f, Vector2(0.9, 0.8), false, 0, -1.0)
	if v % 5 == 4 or not tall:
		var dx := w * (0.15 if tall else -0.2)
		q.call(Vector3(dx, h + rise * 0.5, j * 0.5 + run * 0.5), Vector3(0.9, 1.0, 1.0), 0)
		t._inst(baked("tiles"), tiles, t.part_xf(at, Vector3(dx, h + rise * 0.5 + 0.77, j * 0.5 + run * 0.5 + 0.05), Vector3.ZERO, Vector3(1.05, 0.55, 1.25)))
		win.call(dx, h + rise * 0.5 + 0.1, j * 0.5 + run * 0.5 + 0.5, Vector2(0.45, 0.5), v % 4 == 0)
	# The gable walls that stand free, each drawn in a frame turned to face it: the storey's band, posts and studs up
	# into the gable, one window.
	for sx in [-1.0, 1.0]:
		fr[0] = at
		if sides & (1 if sx < 0.0 else 2) == 0:
			# A joined wall shows above a lower neighbour: its corners take a post, the pale wall having no line.
			for e in ([-1.0, 1.0] if pale and tall else []):
				q.call(Vector3(sx * (w * 0.5 + 0.02), (ys + h) * 0.5, j * 0.5 + e * ((d + j) * 0.5 - 0.07)), Vector3(0.08, h - ys, 0.18))
			continue
		fr[0] = at * Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO)
		var sf := w * 0.5
		var jx: float = -sx * j * 0.5
		var sy := (ys + h) * 0.5 if tall else 1.75
		if stone:
			q.call(Vector3(0, ys, sf + 0.04), Vector3(d, 0.16, 0.1), 0)
			q.call(Vector3(0, ys - 0.11, sf + 0.02), Vector3(d, 0.05, 0.05))
			win.call(0.0, sy, sf, Vector2(0.7, 1.0), v % 7 == 0, shut if v % 2 == 0 else 0)
			if tall:
				q.call(Vector3(0, h + rise * 0.45, sf + 0.16), Vector3(0.14, 0.7, 0.04))
			continue
		for e in [-1.0, 1.0]:
			q.call(Vector3(e * (f - 0.09), ys * 0.5, sf + 0.03), Vector3(0.18, ys, 0.08))
			q.call(Vector3(jx + e * run * 0.5, h + rise * 0.21, wr * 0.5 + 0.01), Vector3(0.1, rise * 0.42, 0.06))
			if tall:
				q.call(Vector3(jx + e * ((d + j) * 0.5 - 0.09), sy, sf + 0.03), Vector3(0.18, h - ys, 0.08))
				q.call(Vector3(jx + e * ((d + j) * 0.5 - 0.7), ys + 0.7, sf + 0.02), Vector3(0.1, 1.6, 0.05), 1, Vector3(0, 0, e * 35.0))
			q.call(Vector3(jx + e * (d + j) * 0.2, sy if tall else h * 0.5, sf + 0.02), Vector3(0.1, h - ys if tall else h, 0.05))
		if tall:
			q.call(Vector3(jx, ys - 0.1, sf + 0.03), Vector3(d + j, 0.22, 0.08))
		elif pale:
			q.call(Vector3(0, 1.14, sf + 0.02), Vector3(d, 0.12, 0.05))
		win.call(jx, sy, sf, Vector2(0.7, 0.9), v % 7 == 0, 0 if tall else shut)


## One block of the town's trim, standing on `bottom`: "s" the wall's stone, "w" ink (the timber's batch), "r" red cloth
## (the window's mesh, under a metre: no hull line, and no shadow).
static func put(t: Node, p: Vector2, yaw: float, size: Vector3, bottom: float, k := "s") -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size / Vector3(0.9, 0.8, 0.1) if k == "r" else size), Vector3(p.x, bottom + size.y * 0.5, p.y))
	if k == "r":
		t._inst(Kit.mesh("window"), Kit.mat("cloth_red", Color("#8E2A22")), xf, false)
	else:
		t._inst(Kit.mesh("block"), Kit.mat("wallstone", Color("#6E6A62")) if k == "s" else Kit.mat("wood", Color(0.34, 0.22, 0.12)), xf)


## On a length of the town wall (the j-th of its run): a battered foot, a string course with its line, a buttress or a slit.
static func wall(t: Node, p: Vector2, yaw: float, length: float, y: float, j: int) -> void:
	put(t, p, yaw, Vector3(length, 0.6, 1.6), y)
	put(t, p, yaw, Vector3(length, 0.16, 1.4), y + 2.9)
	if j % 2 == 0:
		put(t, p, yaw, Vector3(1.0, 2.9, 2.0), y)
	else:
		put(t, p, yaw, Vector3(0.14, 1.1, 1.24), y + 1.3, "w")
	put(t, p, yaw, Vector3(length, 0.06, 1.44), y + 2.84, "w")
	put(t, p, yaw, Vector3(length, 0.05, 1.24), y + 3.57, "w")


## A crested banner `height` high, hanging from `y` + `height`: red on the gates, indigo beside the keep's.
static func _standard(t: Node, p: Vector2, yaw: float, y: float, height: float, cloth := "banner_red") -> void:
	t._inst(baked(cloth), Kit.baked_mat(), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(height * 0.42, height / 3.0, 1.0)), Vector3(p.x, y + height * 0.5, p.y)), false)


## A roof of four sides over a storey `wide` across, its foot at `y`; "skirt" for one that a storey rises out of.
static func _cap(t: Node, p: Vector2, yaw: float, y: float, wide: float, rise: float, key := "hip") -> void:
	t._inst(baked(key), Kit.baked_mat(), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(wide, rise, wide)), Vector3(p.x, y, p.y)))


## On a gate tower at angle `a` of the ring: a foot, a tiled roof, a line under the cap, slits and two red banners.
static func tower(t: Node, q: Vector2, a: float, qy: float) -> void:
	var out := Vector2(cos(a), sin(a))
	put(t, q, -a, Vector3(3.4, 0.8, 3.4), qy)
	_cap(t, q, -a, qy + 7.1, 3.6, 2.3)
	put(t, q, -a, Vector3(3.66, 0.08, 3.66), qy + 6.42, "w")
	put(t, q, -a, Vector3(0.16, 1.3, 3.06), qy + 3.6, "w")
	for side in [-1.52, 1.52]:
		_standard(t, q + out * side, -a + PI * 0.5, qy + 3.0, 2.8)


## On the keep: foot, string course, merlons along the curtain, slits, the gate's head and banners; a tiled roof on each
## corner tower, and two timbered storeys with stacked roofs rising out of the middle.
static func keep(t: Node, k: Vector2, ky: float) -> void:
	put(t, k, 0.0, Vector3(11.5, 0.9, 11.5), ky)
	put(t, k, 0.0, Vector3(11.3, 0.3, 11.3), ky + 7.1)
	put(t, k + Vector2(0, 5.6), 0.0, Vector3(3.0, 0.5, 0.5), ky + 3.7)
	put(t, k, 0.0, Vector3(11.34, 0.08, 11.34), ky + 7.02, "w")
	for x in [-3.0, -1.0, 1.0, 3.0]:
		for side in [-5.2, 5.2]:
			put(t, k + Vector2(x, side), 0.0, Vector3(1.0, 0.9, 0.6), ky + 8.0)
			put(t, k + Vector2(side, x), 0.0, Vector3(0.6, 0.9, 1.0), ky + 8.0)
	for x in [-2.7, 2.7]:
		put(t, k + Vector2(x, 5.5), 0.0, Vector3(0.3, 1.7, 0.1), ky + 4.4, "w")
		_standard(t, k + Vector2(x * 2.04, 7.12), 0.0, ky + 4.6, 4.6, "banner_indigo")
	for c in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		put(t, k + c * 5.5, 0.0, Vector3(3.6, 1.1, 3.6), ky)
		put(t, k + c * 5.5, 0.0, Vector3(3.86, 0.08, 3.86), ky + 10.42, "w")
		put(t, k + c * 5.5, 0.0, Vector3(0.16, 1.4, 3.26), ky + 6.3 + c.x, "w")
		put(t, k + c * 5.5, 0.0, Vector3(3.26, 1.4, 0.16), ky + 6.3 - c.y, "w")
		_cap(t, k + c * 5.5, 0.0, ky + 11.1, 3.6, 2.6)
	for st in [[6.8, 8.0, 5.2, 7.2, 2.0, "skirt"], [4.3, 13.4, 3.4, 4.8, 3.2, "hip"]]:
		var w: float = st[0]
		var y: float = ky + st[1]
		var h: float = st[2]
		var daub := Kit.mat("daub", Color("#B0AA9E"))
		t._inst(Kit.mesh("block"), daub, Transform3D(Basis.from_scale(Vector3(w, h, w)), Vector3(k.x, y + h * 0.5, k.y)))
		for band in [0.35, h * 0.5, h - 0.25]:
			put(t, k, 0.0, Vector3(w + 0.08, 0.16, w + 0.08), y + band, "w")
		for i in 4:
			var dir := Vector2.from_angle(i * PI * 0.5)
			var yaw := -i * PI * 0.5 + PI * 0.5
			var face: Vector2 = k + dir * w * 0.5
			for e in [-1.0, -0.33, 0.33, 1.0]:
				put(t, face + dir.orthogonal() * e * (w * 0.5 - 0.1), yaw, Vector3(0.2, h, 0.12), y, "w")
			for e in [-0.66, 0.0, 0.66]:
				t._inst(Kit.mesh("window"), Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(w * 0.2, 1.3, 1.0)), Vector3(face.x + dir.orthogonal().x * e * w * 0.5, y + h * 0.72, face.y + dir.orthogonal().y * e * w * 0.5)), false)
		_cap(t, k, 0.0, y + h, st[3], st[4], st[5])


## TRIM's rows in the chunk `rect`, placed as overworld_places.gd places TOWN_BLOCKS.
static func trim(t: Node, rect: Rect2) -> void:
	for b in TRIM:
		var p: Vector2 = b[0]
		var k: String = b[3]
		if rect.has_point(Land.BASIN if "a" in k else p):
			put(t, p, 0.0, b[1], float(b[2]) + (0.0 if "a" in k else Land.walk_height(p.x, p.y)), k[0])

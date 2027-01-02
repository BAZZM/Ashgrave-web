extends RefCounted
## What game/land/borders.gd stands by the roads (docs/ROADS.md), drawn in code with overworld_spots.gd's shapes: a threshold for each land
## named `gt_` and its region, the milestone, the fingerpost, and the far marks. Metres, foot on the ground; a threshold lies along x over the
## road and its front (+z) looks at whoever is coming in. Nothing of one reaches within 1.9 m of the middle under 3 m. Code, because fifteen
## models of it would weigh four times what the pack has room for.

const S := preload("res://scripts/overworld_spots.gd")
const Dress := preload("res://scripts/overworld_dress.gd")
const Ink := preload("res://scripts/ink_line.gd")
const Kit := preload("res://scripts/overworld_kit.gd")

const BARK := Color("#6E5440")
const SOOT := Color("#2A2733")
const STRAW := Color("#B89C5C")
const THATCH := Color("#8E7750")
const LEAF := Color("#54805F")
const SHADE := Color("#3A5E50")
const LIME := Color("#C6CCD4")
const LIME_LOW := Color("#98A2B4")
const GRIT := Color("#8A8272")
const GRIT_LOW := Color("#666070")
const SLATE := Color("#69768F")
const NAVY := Color("#3A4568")
const STEEL := Color("#9AA6BE")
const STEEL_LOW := Color("#5E6A86")
const WOOL := Color("#D8D2C4")
const FROG := Color("#6E9A58")
const TEA := Color("#7A4638")

const FACE := "res://fonts/cinzel-700.woff2"
const FACE_SIZE := 30   # the size the land's other signs use: no new sheet of letters
const LETTER := 0.0095  # metres a pixel of it on an arm

static var _made := {}
static var _used := {}


static func _new() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector3Array()]


static func face() -> Font:
	return load(FACE) if ResourceLoader.exists(FACE) else ThemeDB.fallback_font


## How wide words are on an arm.
static func wide(words: String) -> float:
	return face().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, FACE_SIZE).x * LETTER if words != "" else 0.0


## A piece as one mesh (what glows is a surface of its own), with its ink line; `free` lets it go when the last of its kind has.
static func mesh(key: String) -> ArrayMesh:
	_used[key] = int(_used.get(key, 0)) + 1
	if not _made.has(key):
		var o := _new()
		(load("res://land/border_parts.gd") as GDScript).call(key, o)
		_made[key] = bake(o)
	return _made[key]


static func free_one(key: String) -> void:
	_used[key] = int(_used[key]) - 1
	if _used[key] < 1:
		Dress._trees.erase(_made[key])
		_made.erase(key)


## Triangles to a mesh: corners that are the same are one, which halves what it takes of the video memory.
static func bake(o: Array, line := 0.032) -> ArrayMesh:
	var m := ArrayMesh.new()
	for glows in [false, true]:
		var at := {}
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var ink := PackedByteArray()
		var index := PackedInt32Array()
		for i in o[0].size():
			if (o[2][i] == S.EMBER) != glows:
				continue
			var k := [o[0][i].snappedf(0.002), o[1][i].snappedf(0.05), o[2][i]]
			if not at.has(k):
				at[k] = v.size()
				v.append(o[0][i])
				n.append(o[1][i])
				c.append(o[2][i])
				for x in 3:
					ink.append(roundi(clampf(o[3][i][x], -1.0, 1.0) * 127.0) & 255)
				ink.append(0)
			index.append(at[k])
		if v.is_empty():
			continue
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = v
		b[Mesh.ARRAY_NORMAL] = n
		b[Mesh.ARRAY_COLOR] = c
		b[Mesh.ARRAY_CUSTOM0] = ink
		b[Mesh.ARRAY_INDEX] = index
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(m.get_surface_count() - 1, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0) if glows else Kit.baked_mat())
	Dress._trees[m] = line
	return m


# ---------------------------------------------------------------- shapes of its own

static func _ball(o: Array, at: Vector3, r: Vector3, col: Color, segs := 7, rot := Vector3.ZERO) -> void:
	S._rings(o, at, [[0.0, 0.0, -r.y], [r.x * 0.75, r.z * 0.75, -r.y * 0.66], [r.x, r.z, 0.0], [r.x * 0.75, r.z * 0.75, r.y * 0.66], [0.0, 0.0, r.y]], segs, [col, col, col.lightened(0.06), col.lightened(0.1)], rot)


## A cord through `pts`, as thick at each as `radii` says, in two colours by turns: a twisted straw rope.
static func _cord(o: Array, pts: Array, radii: Array, cols: Array, segs := 7) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var y := (c - a).normalized()
		var x := y.cross(Vector3.BACK).normalized()
		var z := x.cross(y)
		for j in segs:
			var d0 := x * cos(TAU * j / segs) + z * sin(TAU * j / segs)
			var d1 := x * cos(TAU * (j + 1) / segs) + z * sin(TAU * (j + 1) / segs)
			var col: Color = cols[(i + j) % cols.size()]
			S._tri(o, a + d0 * radii[i], a + d1 * radii[i], c + d1 * radii[i + 1], d0, d1, d1, col, (a + c) * 0.5)
			S._tri(o, a + d0 * radii[i], c + d1 * radii[i + 1], c + d0 * radii[i + 1], d0, d1, d0, col, (a + c) * 0.5)


static func _sag(a: Vector3, c: Vector3, sag: float, n: int) -> Array:
	var out: Array = []
	for i in n + 1:
		var t := float(i) / n
		out.append(a.lerp(c, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	return out


## A folded paper strip under `at`.
static func _charm(o: Array, at: Vector3, s := 1.0) -> void:
	for k in 2:
		Dress._pbox(o, at + Vector3(0.06 * s * (1 - 2 * k), (-0.13 - 0.24 * k) * s, 0), Vector3(0.18, 0.26, 0.02) * s, S.PAPER)


static func _bell(o: Array, at: Vector3, r: float, col := S.BRASS) -> void:
	S._bar(o, [at, at - Vector3(0, r * 0.7, 0)], 0.02, 0.02, SOOT, 4)
	S._rings(o, at - Vector3(0, r * 2.9, 0), [[0.0, 0.0, 0.1], [r, r, 0.0], [r * 0.95, r * 0.95, r * 0.25], [r * 0.72, r * 0.72, r * 1.2], [r * 0.55, r * 0.55, r * 1.9], [0.0, 0.0, r * 2.2]], 9, [SOOT, col.darkened(0.25), col, col, col.lightened(0.15)])
	_ball(o, at - Vector3(0, r * 2.95, 0), Vector3.ONE * r * 0.26, SOOT, 5)


## Courses of stone from y0 up, w wide and d deep at the foot, each course a little smaller.
static func _courses(o: Array, x: float, y0: float, n: int, w: float, h: float, d: float, cols: Array, moss := Color(0, 0, 0, 0), slim := 0.95) -> float:
	var y := y0
	for i in n:
		var cut := w * (0.38 if i % 2 else 0.6)
		var hh := h * (1.0 if i % 3 else 1.15)
		for k in 2:
			var ww: float = cut if k == 0 else w - cut
			var xx: float = x - w * 0.5 + (cut * 0.5 if k == 0 else cut + ww * 0.5)
			S._block(o, Vector3(xx, y + hh * 0.5, 0.05 * sin(i * 2.3 + k)), Vector3(ww - 0.03, hh - 0.03, d), cols[(i * 2 + k * 3 + int(i / 2.0)) % cols.size()], Vector3(0, 3.0 * sin(i * 1.7 + k), 0), moss if i == n - 1 else Color(0, 0, 0, 0), 0.08)
		y += hh
		w *= slim
		d *= slim
	return y


static func _stones(o: Array, x: float, seed_ := 1.0, col := S.STONE) -> void:
	S._boulder(o, Vector3(x + 0.3, -0.06, 0.28), Vector3(0.42, 0.34, 0.34), col, seed_, S.MOSS)
	S._boulder(o, Vector3(x - 0.3, -0.06, -0.2), Vector3(0.34, 0.26, 0.3), col, seed_ + 2.0)


# ---------------------------------------------------------------- a threshold for each land

## The Pale Acres: rice sheaves hung heads down along a bent beam; somebody's hat, and a crow that lives there.
static func gt_meadow(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		S._bar(o, [Vector3(s * 3.0, -0.9, 0), Vector3(s * 3.1, 2.2, 0), Vector3(s * 2.9, 5.0, 0)], 0.17, 0.12, S.OAK, 7)
		S._bar(o, [Vector3(s * 3.75, -0.6, 0), Vector3(s * 2.98, 3.3, 0)], 0.08, 0.07, BARK, 5)
		_stones(o, s * 3.05, s)
	S._bar(o, [Vector3(-3.9, 4.55, 0), Vector3(-1.5, 4.85, 0), Vector3(1.5, 4.88, 0), Vector3(3.9, 4.62, 0)], 0.12, 0.1, S.OAK, 6)
	for i in 11:
		var x := -2.45 + i * 0.49
		var l := 1.0 - 0.1 * cos(x * 0.9) - 0.14 * (i % 2)
		S._rings(o, Vector3(x, 4.66, 0.03 * (1 - 2 * (i % 2))), [[0.0, 0.0, -l + 0.06], [0.3, 0.2, -l], [0.22, 0.16, -l * 0.62], [0.08, 0.08, -0.3], [0.09, 0.09, -0.2], [0.07, 0.07, -0.18], [0.16, 0.12, 0.12], [0.0, 0.0, 0.14]], 8, [THATCH, STRAW if i % 2 else S.ROPE, STRAW, S.OAK, S.OAK, STRAW, THATCH], Vector3(0, 0, 5.0 * sin(i * 2.0)))
		for k in 3:  # odd stalks
			S._bar(o, [Vector3(x - 0.16 + 0.16 * k, 4.7 - l, 0.12), Vector3(x - 0.24 + 0.24 * k, 4.48 - l - 0.06 * ((i + k) % 2), 0.14)], 0.02, 0.008, STRAW, 3)
	S._rings(o, Vector3(2.9, 4.95, 0), [[0.62, 0.62, 0.0], [0.5, 0.5, 0.08], [0.0, 0.0, 0.42]], 10, [THATCH, STRAW], Vector3(0, 0, -9))
	_ball(o, Vector3(-2.9, 5.28, 0.02), Vector3(0.2, 0.2, 0.3), SOOT, 7, Vector3(-20, 0, 0))
	_ball(o, Vector3(-2.9, 5.52, 0.2), Vector3(0.14, 0.14, 0.15), SOOT, 6)
	S._rings(o, Vector3(-2.9, 5.5, 0.3), [[0.05, 0.05, 0.0], [0.0, 0.0, 0.22]], 5, [S.BRASS], Vector3(90, 0, 0))
	Dress._pbox(o, Vector3(-2.9, 5.2, -0.36), Vector3(0.16, 0.05, 0.34), SOOT, Vector3(-28, 0, 0))


## Gibbet Wood: a straw rope as thick as a man, tied between two living cedars.
static func gt_forest(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		var x := s * 3.1
		S._rings(o, Vector3(x, 0, 0), [[0.85, 0.8, -0.6], [0.5, 0.48, 0.5], [0.4, 0.38, 2.0], [0.34, 0.33, 4.4, s * 0.06], [0.2, 0.2, 7.2, s * 0.1]], 8, [BARK, BARK, BARK.lightened(0.06), BARK], Vector3.ZERO, 0.1, s)
		for i in 4:
			var y := 5.3 + i * 0.95
			var r := 1.75 - i * 0.32
			S._rings(o, Vector3(x + s * (0.5 if i % 2 == 0 else -0.1), y, 0.25 * sin(i * 2.2 + s)), [[0.15, 0.15, 0.2], [r, r * 0.9, -0.22], [r * 0.84, r * 0.75, 0.28], [r * 0.4, r * 0.36, 0.85], [0.0, 0.0, 1.1]], 9, [SHADE, LEAF, LEAF, LEAF.lightened(0.08)], Vector3.ZERO, 0.12, i * 1.7 + s)
		S._belt(o, Vector3(x, 4.2, 0), 0.4, 0.38, 0)
		S._belt(o, Vector3(x, 1.5, 0), 0.47, 0.45, 3, s)
	var pts := _sag(Vector3(-2.75, 4.35, 0.1), Vector3(2.75, 4.35, 0.1), 0.5, 14)
	var radii: Array = []
	for i in 15:
		radii.append(0.07 + 0.25 * sin(PI * i / 14.0))
	_cord(o, pts, radii, [S.ROPE, STRAW, STRAW], 9)
	for i in [3, 7, 11]:
		S._rings(o, pts[i] - Vector3(0, 0.95, 0), [[0.0, 0.0, 0.02], [0.2, 0.2, 0.0], [0.09, 0.09, 0.52], [0.07, 0.07, 0.75]], 7, [THATCH, STRAW, S.ROPE])
	for i in [1, 5, 9, 13]:
		_charm(o, pts[i] + Vector3(0, -radii[i], 0.12), 1.25)


## Mirefen: a duckboard that goes up and over instead of along, three frogs lit under it.
static func gt_marsh(o: Array) -> void:
	var n := 12
	for i in n:
		var a := PI * (i + 0.5) / n
		var p := Vector3(cos(a) * 2.95, 0.5 + sin(a) * 4.35, 0)
		var turn := rad_to_deg(atan2(cos(a) * 4.35, -sin(a) * 2.95))
		S._block(o, p, Vector3(1.0, 0.1, 1.5 + 0.2 * sin(i * 2.1)), S.OAK if i % 3 else S.OAK_LIT, Vector3(4.0 * sin(i * 1.9), 0, turn), Color(0, 0, 0, 0), 0.04)
	for z: float in [-0.55, 0.55]:
		var line: Array = [Vector3(2.85, -0.9, z)]
		for i in 9:
			var a := PI * i / 8.0
			line.append(Vector3(cos(a) * 2.83, 0.5 + sin(a) * 4.23, z))
		line.append(Vector3(-2.85, -0.9, z))
		S._bar(o, line, 0.07, 0.07, BARK, 5)
	for i in 3:
		var at := Vector3(-1.4 + 1.4 * i, [4.15, 4.68, 4.15][i], 0)
		_frog(o, at, 0.4 if i == 1 else 0.33)
	for i in 5:
		Dress._pbox(o, Vector3(0, 0.02, -1.5 + i * 0.75), Vector3(2.5 + 0.3 * sin(i * 2.0), 0.1, 0.46), S.OAK if i % 2 else S.OAK_LIT, Vector3(0, 3.0 * sin(i * 1.3), 0))
	for i in 12:
		var s := -1.0 if i % 2 else 1.0
		var q := Vector3(s * (3.3 + 0.35 * sin(i * 1.9)), 0, 0.9 * cos(i * 2.7))
		S._rings(o, q, [[0.03, 0.03, -0.2], [0.02, 0.02, 1.1 + 0.3 * sin(i)], [0.0, 0.0, 1.2 + 0.3 * sin(i)]], 4, [LEAF], Vector3(6.0 * sin(i), 0, -7.0 * s))
		if i % 3 == 0:
			_ball(o, q + Vector3(0.1 * s, 1.15 + 0.3 * sin(i), 0), Vector3(0.07, 0.2, 0.07), BARK, 5)


static func _frog(o: Array, at: Vector3, r: float) -> void:
	S._bar(o, [at + Vector3(0, 0.3, 0), at - Vector3(0, 0.2, 0)], 0.018, 0.018, SOOT, 4)
	var c := at - Vector3(0, 0.2 + r * 1.1, 0)
	S._rings(o, c, [[0.0, 0.0, -r], [r * 0.8, r * 0.75, -r * 0.8], [r * 1.15, r * 1.05, -r * 0.2]], 9, [S.EMBER])
	S._rings(o, c, [[r * 1.15, r * 1.05, -r * 0.2], [r * 1.1, r, r * 0.3], [r * 0.7, r * 0.65, r * 0.8], [0.0, 0.0, r * 0.95]], 9, [FROG])
	for s: float in [-1.0, 1.0]:
		_ball(o, c + Vector3(s * r * 0.55, r * 0.95, r * 0.35), Vector3.ONE * r * 0.34, FROG.lightened(0.15), 7)
		_ball(o, c + Vector3(s * r * 0.58, r * 0.98, r * 0.6), Vector3(0.18, 0.2, 0.12) * r, SOOT, 5)
		_ball(o, c + Vector3(s * r * 0.95, -r * 0.75, r * 0.5), Vector3(0.4, 0.16, 0.5) * r, FROG, 5)
	Dress._pbox(o, c + Vector3(0, r * 0.1, r * 1.03), Vector3(r * 1.3, r * 0.09, r * 0.1), SOOT)


## The Delf: a hoist over the road and two sledgehammers crossed on it, a cut stone left hanging at dinner time.
static func gt_quarry(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			S._bar(o, [Vector3(s * 3.35, -0.8, z * 1.05), Vector3(s * 3.1, 5.0, z * 0.12)], 0.17, 0.13, S.OAK, 6)
		S._bar(o, [Vector3(s * 3.27, 1.5, -0.75), Vector3(s * 3.27, 1.5, 0.75)], 0.09, 0.09, BARK, 5)
		S._rings(o, Vector3(s * 3.1, 4.75, 0), [[0.26, 0.26, 0.0], [0.26, 0.26, 0.4]], 8, [SOOT])
		# A hammer: its head up and out, its shaft through the beam.
		var b := Basis(Vector3.BACK, deg_to_rad(-47.0 * s))
		var mid := Vector3(0, 6.1, 0.2 * s)
		S._bar(o, [mid + b * Vector3(0, -2.3, 0), mid + b * Vector3(0, 1.8, 0)], 0.1, 0.12, S.OAK_LIT, 7)
		S._block(o, mid + b * Vector3(0, 1.75, 0), Vector3(1.5, 0.72, 0.72), STEEL_LOW, Vector3(0, 0, -47.0 * s), STEEL, 0.12)
		for e: float in [-1.0, 1.0]:
			S._block(o, mid + b * Vector3(e * 0.72, 1.75, 0), Vector3(0.2, 0.8, 0.8), STEEL, Vector3(0, 0, -47.0 * s), Color(0, 0, 0, 0), 0.06)
		S._belt(o, mid + b * Vector3(0, 1.1, 0), 0.14, 0.14, 0)
	S._bar(o, [Vector3(-4.7, 5.05, 0), Vector3(4.1, 5.05, 0)], 0.19, 0.17, BARK, 7)
	S._bar(o, [Vector3(-4.3, 4.9, 0), Vector3(-4.3, 2.35, 0)], 0.03, 0.03, SOOT, 4)
	for z: float in [-1.0, 1.0]:
		S._bar(o, [Vector3(-4.3, 2.4, 0), Vector3(-4.3, 1.75, 0.5 * z)], 0.03, 0.03, SOOT, 4)
	S._block(o, Vector3(-4.3, 1.35, 0), Vector3(1.0, 0.8, 0.95), S.STONE, Vector3(3, 24, 4), S.STONE_LIT, 0.08)
	_stones(o, 3.9, 3.0)


## Kingsrubble: the two gateposts of a castle. One has kept its roof and half of its beam; the other has been mended with rope.
static func gt_ruins(o: Array) -> void:
	var cols := [S.STONE, S.STONE_DARK, S.STONE, Color("#77829C")]
	var top := _courses(o, -3.45, -0.9, 7, 1.9, 0.78, 1.7, cols, Color(0, 0, 0, 0), 0.965)
	S._roof(o, Vector3(-3.45, top + 0.02, 0), 3.5, 3.0, 1.2, 1.0)
	S._bar(o, [Vector3(-4.3, 4.35, 0.2), Vector3(-0.2, 4.5, 0.2), Vector3(0.7, 4.3, 0.2)], 0.2, 0.15, S.OLD_RED, 7)
	for i in 3:
		S._rings(o, Vector3(0.66, 4.32 + 0.09 * (i - 1), 0.2), [[0.07, 0.05, -0.1], [0.0, 0.0, 0.42 + 0.14 * (i % 2)]], 4, [S.OAK_LIT], Vector3(8.0 * (i - 1), 0, -104 + 10.0 * i))
	var low := _courses(o, 3.45, -0.9, 4, 1.9, 0.78, 1.7, cols, S.MOSS, 0.965)
	S._block(o, Vector3(3.9, low + 0.25, -0.1), Vector3(0.8, 0.55, 1.1), S.STONE_DARK, Vector3(4, 14, -6), S.MOSS, 0.09)
	S._block(o, Vector3(4.9, 0.18, 1.2), Vector3(0.95, 0.66, 0.8), S.STONE, Vector3(14, 40, 20), S.MOSS, 0.09)
	S._rope(o, Vector3(0.35, 4.35, 0.2), Vector3(3.3, low + 0.45, 0.2), 0.22, 3, 0.08)
	S._belt(o, Vector3(0.1, 4.42, 0.2), 0.02, 0.24, 0)
	# What is left of a banner, with the crown on it.
	Dress._pbox(o, Vector3(-1.6, 3.62, 0.24), Vector3(0.95, 1.35, 0.04), NAVY)
	for i in 3:
		S._tri(o, Vector3(-2.07 + 0.32 * i, 2.96, 0.24), Vector3(-1.76 + 0.32 * i, 2.96, 0.24), Vector3(-1.95 + 0.32 * i, 2.5 + 0.2 * (i % 2), 0.26), Vector3.BACK, Vector3.BACK, Vector3.BACK, NAVY, Vector3(-1.6, 3.3, 0))
		S._tri(o, Vector3(-1.9 + 0.2 * i, 3.62, 0.27), Vector3(-1.7 + 0.2 * i, 3.62, 0.27), Vector3(-1.8 + 0.2 * i, 3.95, 0.27), Vector3.BACK, Vector3.BACK, Vector3.BACK, S.BRASS, Vector3(-1.6, 3.3, 0))
	Dress._pbox(o, Vector3(-1.6, 3.56, 0.265), Vector3(0.62, 0.14, 0.02), S.BRASS)


## A sword standing on its point at the origin, its edge along x, `l` long to the guard.
static func _sword(o: Array, xf: Transform3D, l: float, w: float, col := STEEL) -> void:
	var p := _new()
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var face := Vector3(s * 0.3, 0, z).normalized()
			var c: Color = col if s > 0.0 else STEEL_LOW
			var mid := Vector3(0, l * 0.5, 0)
			S._quad(p, Vector3(s * w, w * 1.6, 0), Vector3(s * w, l, 0), Vector3(0, l, z * w * 0.34), Vector3(0, w * 2.0, z * w * 0.34), face, c, mid)
			S._tri(p, Vector3(s * w, w * 1.6, 0), Vector3(0, w * 2.0, z * w * 0.34), Vector3(0, 0, 0), face, face, face, c, mid)
	S._rings(p, Vector3(0, l, 0), [[0.0, 0.0, 0.0], [w * 2.3, w * 1.5, 0.0], [w * 2.3, w * 1.5, w * 0.35], [0.0, 0.0, w * 0.35]], 10, [S.BRASS.darkened(0.2)])
	for i in 5:
		S._rings(p, Vector3(0, l + w * (0.35 + i * 0.95), 0), [[w * 0.62, w * 0.5, 0.0], [w * 0.7, w * 0.56, w * 0.48], [w * 0.62, w * 0.5, w * 0.95]], 7, [NAVY if i % 2 else S.DARK])
	_ball(p, Vector3(0, l + w * 5.3, 0), Vector3(0.75, 0.5, 0.6) * w, S.BRASS.darkened(0.2), 7)
	o[0].append_array(xf * (p[0] as PackedVector3Array))
	var turn := Transform3D(xf.basis, Vector3.ZERO)
	o[1].append_array(turn * (p[1] as PackedVector3Array))
	o[2].append_array(p[2])
	o[3].append_array(turn * (p[3] as PackedVector3Array))


## The Ashlands: two giants' swords crossed over the road and tied there, and a row of lesser ones that did not reach.
static func gt_ashlands(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		_sword(o, Transform3D(Basis(Vector3.BACK, deg_to_rad(31.0 * s)), Vector3(s * 3.85, -0.9, 0.22 * s)), 8.6, 0.42)
		for i in 2:
			var z := -1.6 if i == 0 else 1.5
			_sword(o, Transform3D(Basis(Vector3.BACK, deg_to_rad(-7.0 * s - 5.0 * i)) * Basis(Vector3.UP, 0.5 * s), Vector3(s * (3.7 + 0.25 * i), -0.6, z)), 2.7 + 0.5 * i, 0.19, STEEL.darkened(0.08 * i))
		for i in 3:
			var a := 2.1 * i + s
			S._rings(o, Vector3(s * 3.75 + cos(a) * 0.5, 0, sin(a) * 0.5), [[0.3, 0.26, -0.3], [0.24, 0.2, 0.3 + 0.12 * i], [0.0, 0.0, 0.36 + 0.14 * i]], 5, [Color("#4A4660"), Color("#5E5878")], Vector3(10.0 * sin(a), 0, -12.0 * s), 0.1, a)
	for i in 3:
		S._belt(o, Vector3(0, 5.25 + 0.2 * i, 0), 0.56 - 0.1 * absf(i - 1), 0.5, 0, i)
	for i in 5:
		_charm(o, Vector3(-0.64 + 0.32 * i, 5.2 - 0.14 * absf(i - 2), 0.55), 1.35)


static func _hat(o: Array, at: Vector3, kind: int, s: float) -> void:
	var p := _new()
	_hat_shape(p, kind)
	for i in p[0].size():
		o[0].append(at + p[0][i] * s)
	o[1].append_array(p[1])
	o[2].append_array(p[2])
	o[3].append_array(p[3])


static func _hat_shape(o: Array, kind: int) -> void:
	var at := Vector3.ZERO
	match kind:
		0:  # a flat cap
			S._rings(o, at, [[0.0, 0.0, 0.02], [0.3, 0.32, 0.0], [0.34, 0.36, 0.1], [0.2, 0.22, 0.2], [0.0, 0.0, 0.21]], 9, [SOOT, THATCH, Color("#7C7466"), Color("#8A8272")])
			S._rings(o, at + Vector3(0, 0.03, 0.3), [[0.22, 0.16, 0.0], [0.0, 0.0, 0.05]], 7, [THATCH.darkened(0.2)])
		1:  # a sedge hat
			S._rings(o, at, [[0.44, 0.44, 0.0], [0.34, 0.34, 0.1], [0.0, 0.0, 0.36]], 10, [THATCH, STRAW])
		2:  # a bowler
			S._rings(o, at, [[0.36, 0.38, 0.0], [0.34, 0.36, 0.05], [0.23, 0.25, 0.05], [0.23, 0.25, 0.2], [0.13, 0.14, 0.33], [0.0, 0.0, 0.36]], 9, [SOOT, SOOT, S.RED, SOOT])
		3:  # a bobble hat
			S._rings(o, at, [[0.24, 0.24, 0.0], [0.26, 0.26, 0.1], [0.22, 0.22, 0.24], [0.0, 0.0, 0.38]], 8, [S.PAPER, SLATE, NAVY])
			_ball(o, at + Vector3(0, 0.44, 0), Vector3.ONE * 0.11, S.PAPER, 6)
		4:  # a helmet
			S._rings(o, at, [[0.36, 0.36, -0.06], [0.27, 0.27, 0.06], [0.24, 0.24, 0.2], [0.0, 0.0, 0.32]], 9, [STEEL_LOW, STEEL_LOW, STEEL])
			for s: float in [-1.0, 1.0]:
				S._bar(o, [at + Vector3(s * 0.12, 0.12, 0.24), at + Vector3(s * 0.34, 0.4, 0.3)], 0.035, 0.015, S.BRASS, 4)


## Baht'at Moor: where you hand your hat in. A stone stile each side, a rail of other people's, and one peg free.
static func gt_moor(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		S._menhir(o, Vector3(s * 3.05, 0, 0), 3.0, 0.42, 0.3, Vector3(0, 0, -2.0 * s), s * 2.0 + 3.0)
		S._bar(o, [Vector3(s * 2.95, 0.4, 0.34), Vector3(s * 2.9, 4.75, 0.16)], 0.12, 0.1, S.OAK, 6)
		for y: float in [0.9, 2.2]:
			S._belt(o, Vector3(s * 3.0, y, 0.1), 0.5, 0.46, 0, y)
		for i in 3:  # the steps of the stile
			S._block(o, Vector3(s * (3.6 + 0.42 * i), 0.14 + 0.36 * (2 - i), 0), Vector3(0.62, 0.2, 1.2), S.STONE if i % 2 else S.STONE_DARK, Vector3(0, 5.0 * i, 0), S.STONE_LIT, 0.06)
			S._block(o, Vector3(s * (3.65 + 0.42 * i), -0.3 + 0.16 * (2 - i), 0), Vector3(0.5, 0.7 + 0.34 * (2 - i), 0.8), S.STONE_DARK, Vector3(0, 9.0 * s, 0), Color(0, 0, 0, 0), 0.06)
	S._bar(o, [Vector3(-3.5, 4.5, 0.16), Vector3(0, 4.38, 0.16), Vector3(3.5, 4.5, 0.16)], 0.11, 0.11, S.OAK, 6)
	var kinds := [0, 1, 2, -1, 3, 4, 0]
	for i in 7:
		var at := Vector3(-2.25 + 0.75 * i, 4.42, 0.24)
		S._bar(o, [at, at + Vector3(0, 0.14, 0.34)], 0.04, 0.035, S.OAK_LIT, 5)
		if kinds[i] >= 0:
			_hat(o, at + Vector3(0, -0.34 - 0.05 * (i % 2), 0.38), kinds[i], 1.6)
	_hat(o, Vector3(-3.1, 2.98, 0), 0, 1.5)


## Malhollow: a slot in white limestone, a wedged stone in the top of it that has been about to fall for some time.
static func gt_cove(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		S._rings(o, Vector3(s * 3.75, 0, 0), [[1.3, 1.25, -0.9], [1.12, 1.15, 0.5, 0.0], [1.08, 1.05, 1.55, -s * 0.02], [0.98, 1.0, 1.65, -s * 0.05], [1.1, 1.05, 1.8, -s * 0.1], [1.06, 1.0, 3.1, -s * 0.42], [0.95, 0.94, 3.2, -s * 0.48], [1.06, 1.0, 3.35, -s * 0.55],
				[1.02, 0.9, 4.7, -s * 1.25], [0.8, 0.75, 5.5 + 0.35 * s, -s * 1.6], [0.0, 0.0, 5.7 + 0.35 * s, -s * 1.5]], 9, [LIME_LOW, LIME, LIME_LOW, S.STONE_DARK, LIME, LIME_LOW, S.STONE_DARK, LIME, LIME, LIME.lightened(0.15)], Vector3.ZERO, 0.13, s * 1.3 + 2.0)
		for i in 4:  # the grooves the water has made
			Dress._pbox(o, Vector3(s * (3.42 + 0.28 * i) - s * 0.25, 2.45 + 0.2 * (i % 2), 1.0 - 0.04 * i), Vector3(0.09, 1.1 + 0.3 * (i % 2), 0.1), LIME_LOW, Vector3(3, 0, 13.0 * s))
		for i in 5:
			var a := i * 1.3 + s
			S._rings(o, Vector3(s * 2.85 + 0.1 * cos(a), -0.05, 0.95 + 0.15 * sin(a)), [[0.05, 0.02, 0.0], [0.08, 0.02, 0.3], [0.0, 0.0, 0.62]], 4, [LEAF], Vector3(40.0 * cos(a), 0, 40.0 * sin(a)))
	S._rings(o, Vector3(0.05, 5.3, 0), [[0.0, 0.0, -0.75], [0.62, 0.6, -0.6], [1.0, 0.85, 0.05], [0.9, 0.8, 0.5], [0.0, 0.0, 0.75]], 7, [LIME_LOW, LIME_LOW, LIME, LIME.lightened(0.15)], Vector3(0, 20, 9), 0.14, 5.0)


## Brimstone Rocks: stones that have no business standing on each other, and a long one across the top.
static func gt_brim(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		var y := -0.5
		var rows := [[1.15, 1.0], [0.62, 0.5], [1.05, 0.72], [0.5, 0.48], [0.85, 0.66], [0.42, 0.4], [0.66, 0.5]] if s < 0.0 else [[1.2, 0.9], [0.8, 0.7], [0.5, 0.42], [1.0, 0.8], [0.45, 0.5], [0.8, 0.6], [0.5, 0.44]]
		for i in rows.size():
			var r: float = rows[i][0]
			var h: float = rows[i][1]
			S._rings(o, Vector3(s * 3.5 + 0.12 * sin(i * 2.4 + s), y, 0.08 * cos(i * 1.9)), [[0.0, 0.0, 0.0], [r * 0.72, r * 0.62, h * 0.06], [r, r * 0.86, h * 0.42], [r * 0.92, r * 0.8, h * 0.78], [r * 0.5, r * 0.45, h], [0.0, 0.0, h * 1.02]], 9,
					[GRIT_LOW, GRIT_LOW, GRIT, GRIT, GRIT.lightened(0.12)], Vector3(0, 0, 3.0 * sin(i * 3.1)), 0.12, i * 1.9 + s)
			y += h * 0.95
	S._rings(o, Vector3(0.1, 4.25, 0), [[0.0, 0.0, -4.5], [0.3, 0.42, -4.2], [0.5, 0.72, -2.2], [0.46, 0.8, 0.0], [0.52, 0.7, 2.4], [0.3, 0.45, 4.1], [0.0, 0.0, 4.4]], 9, [GRIT_LOW, GRIT, GRIT, GRIT.lightened(0.05), GRIT, GRIT_LOW], Vector3(0, 0, 88), 0.1, 2.0)
	_ball(o, Vector3(1.3, 5.05, 0), Vector3(0.52, 0.36, 0.46), GRIT, 8, Vector3(0, 0, 7))
	_ball(o, Vector3(1.38, 5.55, 0), Vector3(0.2, 0.2, 0.2), GRIT.lightened(0.14), 7)
	_ball(o, Vector3(1.36, 5.84, 0), Vector3(0.34, 0.12, 0.3), GRIT_LOW, 7, Vector3(0, 0, -6))


## Howarth Edge: a dark arch the packhorses come through, their bells left on it.
static func gt_edge(o: Array) -> void:
	var dark := Color("#4C5162")
	var cols := [dark, S.STONE_DARK, Color("#3E4356")]
	for s: float in [-1.0, 1.0]:
		for i in 4:
			S._block(o, Vector3(s * (3.1 + 0.03 * sin(i * 2.0)), -0.45 + i * 0.72, 0), Vector3(0.95 - 0.16 * (i % 2), 0.7, 1.15 - 0.1 * (i % 2)), cols[(i + int(s > 0)) % 3], Vector3(0, 3.0 * sin(i * 2.6 + s), 0), Color(0, 0, 0, 0), 0.07)
		S._boulder(o, Vector3(s * 3.75, -0.1, 0.3), Vector3(0.5, 0.4, 0.44), dark, s, S.MOSS)
	for i in 11:
		var a := PI * (i + 0.5) / 11.0
		# A pointed arch: each half is part of a circle about the other side's foot.
		var e := 1.0 if cos(a) >= 0.0 else -1.0
		var t := minf(a, PI - a) * 0.72
		var p := Vector3(e * (cos(t) * 4.3 - 1.2), 2.25 + sin(t) * 4.1, 0)
		if i == 5:
			p = Vector3(0, 5.95, 0)
		S._block(o, p, Vector3(0.78 if i != 5 else 0.7, 0.98 if i != 5 else 0.95, 1.05 + 0.1 * (i % 2)), cols[i % 3], Vector3(0, 0, e * rad_to_deg(t) if i != 5 else 0.0), S.MOSS if i in [3, 4, 7] else Color(0, 0, 0, 0), 0.07)
	S._bar(o, [Vector3(-2.9, 4.1, 0.1), Vector3(2.9, 4.1, 0.1)], 0.05, 0.05, SOOT, 5)
	for i in 5:
		_bell(o, Vector3(-1.7 + 0.85 * i, 4.1, 0.1), [0.17, 0.2, 0.25, 0.2, 0.17][i])
		Dress._pbox(o, Vector3(-1.7 + 0.85 * i, 4.1, 0.17), Vector3(0.14, 0.2, 0.06), S.RED)
	S._lantern(o, Vector3(2.35, 3.3, 0.62), 0.2)
	S._bar(o, [Vector3(2.75, 3.2, 0.55), Vector3(2.35, 3.34, 0.62)], 0.04, 0.03, SOOT, 4)


static func _sheep(o: Array, at: Vector3, yaw: float, s := 1.0) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	for q: Vector3 in [Vector3(-0.17, 0, 0.26), Vector3(0.17, 0, 0.26), Vector3(-0.17, 0, -0.26), Vector3(0.17, 0, -0.26)]:
		S._bar(o, [at + b * q * s, at + b * (q + Vector3(0, 0.4, 0)) * s], 0.05 * s, 0.05 * s, SOOT, 5)
	for q in [[Vector3(0, 0.62, -0.16), 0.38], [Vector3(0, 0.66, 0.2), 0.36], [Vector3(0.1, 0.84, -0.05), 0.26]]:
		S._rings(o, at + b * (q[0] as Vector3) * s, [[0.0, 0.0, -0.8 * q[1] * s], [0.8 * q[1] * s, 0.85 * q[1] * s, -0.5 * q[1] * s], [q[1] * s, 1.1 * q[1] * s, 0.1 * q[1] * s], [0.6 * q[1] * s, 0.65 * q[1] * s, 0.75 * q[1] * s], [0.0, 0.0, 0.9 * q[1] * s]], 8, [WOOL.darkened(0.16), WOOL, WOOL, WOOL.lightened(0.2)], Vector3(0, yaw, 0), 0.1, q[1] * 9.0)
	_ball(o, at + b * Vector3(0, 0.84, 0.62) * s, Vector3(0.15, 0.17, 0.24) * s, SOOT, 7, Vector3(18, yaw, 0))
	_ball(o, at + b * Vector3(0, 1.0, 0.54) * s, Vector3(0.16, 0.1, 0.16) * s, WOOL, 6)
	for e: float in [-1.0, 1.0]:
		_ball(o, at + b * Vector3(e * 0.2, 0.9, 0.52) * s, Vector3(0.12, 0.04, 0.07) * s, SOOT, 5, Vector3(0, yaw, -14.0 * e))
		_ball(o, at + b * Vector3(e * 0.08, 0.9, 0.8) * s, Vector3.ONE * 0.03 * s, S.PAPER, 4)


## The Three Nabs: dry-stone walls, a gate left open, a shepherd's crook the height of a house and two of the staff.
static func gt_nab(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		for i in 4:
			for k in 3:
				S._block(o, Vector3(s * (2.95 + 0.72 * k + 0.3 * (i % 2)), -0.35 + 0.4 * i, 0), Vector3(0.7, 0.38, 0.72 - 0.06 * i), [S.STONE, S.STONE_DARK, Color("#8E98AA")][(i + k * 2) % 3], Vector3(0, 6.0 * sin(i * 2.1 + k * 3.0), 0), Color(0, 0, 0, 0), 0.07)
		for k in 7:  # the cope, on edge
			Dress._pbox(o, Vector3(s * (2.7 + 0.36 * k), 1.26, 0), Vector3(0.17, 0.42, 0.62), S.STONE_DARK if k % 2 else S.STONE, Vector3(0, 0, 9.0 + 4.0 * sin(k * 2.0)))
	S._bar(o, [Vector3(2.85, -0.8, 0.5), Vector3(2.9, 2.2, 0.5), Vector3(2.75, 4.1, 0.45), Vector3(2.2, 5.5, 0.4), Vector3(1.2, 6.25, 0.35), Vector3(0.1, 6.1, 0.3), Vector3(-0.6, 5.35, 0.3), Vector3(-0.55, 4.6, 0.3), Vector3(-0.1, 4.25, 0.3)], 0.17, 0.12, S.OAK_LIT, 8)
	for y: float in [1.2, 1.5]:
		S._belt(o, Vector3(2.88, y, 0.5), 0.2, 0.2, 0, y)
	_bell(o, Vector3(0.9, 6.1, 0.33), 0.36)
	# The gate, open against the wall.
	for i in 5:
		S._bar(o, [Vector3(-2.75, 0.25 + 0.26 * i, 0.55), Vector3(-3.3, 0.25 + 0.26 * i, 2.9)], 0.05, 0.05, S.OAK_LIT, 5)
	S._bar(o, [Vector3(-2.75, 0.2, 0.55), Vector3(-3.3, 1.35, 2.9)], 0.05, 0.05, S.OAK, 5)
	for q in [[-2.72, 0.5, 1.75], [-3.32, 2.95, 1.45]]:
		S._bar(o, [Vector3(q[0], -0.4 if q[1] < 1.0 else 0.12, q[1]), Vector3(q[0], q[2], q[1])], 0.1, 0.09, S.OAK, 6)
	_sheep(o, Vector3(-3.75, 1.44, 0), 25, 1.05)
	_sheep(o, Vector3(4.5, 0, 1.0), -50, 0.95)


## Toffley: a tea town's arch. Lanterns, a short curtain, and the pot.
static func gt_spa(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		S._block(o, Vector3(s * 3.0, 0.0, 0), Vector3(0.66, 1.1, 0.66), S.STONE_DARK, Vector3.ZERO, S.STONE_LIT, 0.08)
		S._bar(o, [Vector3(s * 3.0, 0.4, 0), Vector3(s * 3.0, 5.0, 0)], 0.19, 0.17, S.WOOD, 8)
		S._bar(o, [Vector3(s * 2.95, 3.9, 0), Vector3(s * 2.2, 4.72, 0)], 0.1, 0.1, S.WOOD, 5)
		for z: float in [-0.75, 0.75]:
			S._bar(o, [Vector3(s * 3.0, 4.2, 0), Vector3(s * 3.0, 4.95, z)], 0.08, 0.08, S.WOOD, 5)
	S._block(o, Vector3(0, 4.8, 0), Vector3(7.4, 0.28, 0.3), S.WOOD, Vector3.ZERO, Color(0, 0, 0, 0), 0.05)
	S._roof(o, Vector3(0, 5.05, 0), 8.0, 2.5, 1.15, 5.4)
	for i in 5:
		Dress._pbox(o, Vector3(-1.5 + 0.75 * i, 4.34, 0.02), Vector3(0.7, 0.66, 0.03), NAVY if i != 2 else S.PAPER)
	_pot(o, Vector3(0, 4.15, 0.05), 0.13, 1.0, TEA)  # the same again, on the curtain
	for i in 6:
		var x: float = [-3.75, -2.45, -2.0, 2.0, 2.45, 3.75][i]
		S._lantern(o, Vector3(x, 4.95 if absf(x) > 3.0 else 4.68, 0.3 if absf(x) < 3.0 else 0.0), 0.24 if absf(x) > 3.0 else 0.17)
	_pot(o, Vector3(0, 6.3, 0), 0.62, 1.0, TEA)


static func _pot(o: Array, at: Vector3, r: float, flat: float, col: Color) -> void:
	S._rings(o, at, [[r * 0.55, r * 0.55 * flat, 0.0], [r * 0.95, r * 0.95 * flat, r * 0.45], [r, r * flat, r * 0.85], [r * 0.75, r * 0.75 * flat, r * 1.35], [r * 0.4, r * 0.4 * flat, r * 1.52]], 11, [col.darkened(0.2), col, col, col.lightened(0.12)])
	S._rings(o, at, [[r * 0.44, r * 0.44 * flat, r * 1.5], [r * 0.3, r * 0.3 * flat, r * 1.68], [0.0, 0.0, r * 1.72]], 9, [col.lightened(0.12)])
	_ball(o, at + Vector3(0, r * 1.8, 0), Vector3.ONE * r * 0.14, S.BRASS, 6)
	S._bar(o, [at + Vector3(r * 0.8, r * 0.55, 0), at + Vector3(r * 1.3, r * 0.9, 0), at + Vector3(r * 1.6, r * 1.5, 0)], r * 0.2, r * 0.09, col, 7)
	S._bar(o, [at + Vector3(-r * 0.8, r * 1.2, 0), at + Vector3(-r * 1.4, r * 1.25, 0), at + Vector3(-r * 1.5, r * 0.75, 0), at + Vector3(-r * 0.9, r * 0.45, 0)], r * 0.1, r * 0.1, col, 6)


## Saltcote: two bobbins the size of chimneys, their threads carried over, and the shuttle that did it.
static func gt_salt(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 3.15, 0, 0)
		var dye: Array = [S.RED, S.RED.darkened(0.14)] if s < 0.0 else [SLATE, NAVY]
		S._rings(o, at, [[0.72, 0.72, -0.7], [0.72, 0.72, 0.3], [0.62, 0.62, 0.42], [0.34, 0.34, 0.46]], 12, [S.OAK, S.OAK_LIT, S.OAK_LIT])
		var rows: Array = []
		var cols: Array = []
		for i in 11:
			var t := i / 10.0
			var r := 0.4 + 0.16 * sin(PI * t) + (0.03 if i % 2 else 0.0)
			rows.append([r, r, 0.46 + 3.3 * t])
			cols.append(dye[i % 2])
		S._rings(o, at, rows, 12, cols)
		S._rings(o, at, [[0.34, 0.34, 3.76], [0.62, 0.62, 3.8], [0.72, 0.72, 3.94], [0.72, 0.72, 4.3], [0.3, 0.3, 4.38], [0.26, 0.26, 4.95], [0.0, 0.0, 5.0]], 12, [S.OAK_LIT, S.OAK_LIT, S.OAK, S.OAK_LIT, BARK, S.BRASS])
	for i in 4:
		S._bar(o, _sag(Vector3(-2.7, 3.5 - 0.1 * i, 0.45 - 0.3 * i), Vector3(2.7, 3.55 - 0.1 * i, 0.45 - 0.3 * i), -0.3 - 0.1 * i, 8), 0.035, 0.035, S.RED if i % 2 else SLATE, 4)
	var b := Vector3(0, 0, 90)
	S._rings(o, Vector3(0, 5.0, 0), [[0.0, 0.0, -3.3], [0.09, 0.09, -2.9], [0.34, 0.42, -1.7], [0.42, 0.52, 0.0], [0.34, 0.42, 1.7], [0.09, 0.09, 2.9], [0.0, 0.0, 3.3]], 9, [S.BRASS, S.OAK_LIT, S.OAK_LIT, S.OAK_LIT, S.OAK_LIT, S.BRASS], b)
	S._block(o, Vector3(0, 5.34, 0.05), Vector3(1.9, 0.2, 0.5), SOOT, Vector3.ZERO, Color(0, 0, 0, 0), 0.05)
	S._rings(o, Vector3(0, 5.42, 0.05), [[0.15, 0.15, -0.75], [0.2, 0.2, 0.0], [0.15, 0.15, 0.75]], 8, [S.PAPER, S.PAPER.darkened(0.08)], b)


## Wharrdale: cloth trout on a line between two poles, drying or swimming.
static func gt_dale(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		S._bar(o, [Vector3(s * 3.2, -0.9, 0), Vector3(s * 3.25, 3.0, 0), Vector3(s * 3.5, 6.5, 0)], 0.13, 0.07, LEAF.lerp(STRAW, 0.45), 7)
		for y: float in [1.0, 2.2, 3.4, 4.6]:
			S._rings(o, Vector3(s * (3.2 + maxf(0.0, y - 2.0) * 0.07), y, 0), [[0.14, 0.14, -0.03], [0.15, 0.15, 0.0], [0.14, 0.14, 0.03]], 7, [THATCH])
		S._rings(o, Vector3(s * 3.5, 6.5, 0), [[0.05, 0.05, 0.0], [0.16, 0.16, 0.14], [0.0, 0.0, 0.34]], 7, [S.BRASS])
		_stones(o, s * 3.3, s * 4.0)
	var line := _sag(Vector3(-3.42, 6.1, 0), Vector3(3.42, 6.1, 0), 0.35, 8)
	S._bar(o, line, 0.03, 0.03, S.ROPE, 4)
	for i in 4:
		var at: Vector3 = line[1 + i * 2] + Vector3(0.1, 0, 0)
		_trout(o, at, [SLATE, S.RED, NAVY, S.MOSS][i], [64.0, 50.0, 58.0, 46.0][i], [1.0, 1.15, 0.85, 1.05][i])


static func _trout(o: Array, at: Vector3, col: Color, tilt: float, s: float) -> void:
	var b := Basis(Vector3.BACK, deg_to_rad(90.0 - tilt)) * Basis(Vector3.RIGHT, PI)  # its tail along +y, before it is turned to hang
	var turn := b.get_euler() * (180.0 / PI)
	S._bar(o, [at, at + b * Vector3(0, 0.12, 0) * s], 0.02, 0.02, S.ROPE, 4)
	S._rings(o, at + b * Vector3(0, 0.1, 0) * s, [[0.15 * s, 0.12 * s, 0.0], [0.24 * s, 0.17 * s, 0.1 * s], [0.25 * s, 0.17 * s, 0.34 * s], [0.25 * s, 0.17 * s, 0.4 * s], [0.25 * s, 0.16 * s, 0.75 * s], [0.18 * s, 0.11 * s, 1.15 * s], [0.07 * s, 0.05 * s, 1.5 * s]], 9,
			[S.PAPER, S.PAPER, S.DARK, col, col.lightened(0.1), col], turn)
	for z: float in [-1.0, 1.0]:
		S._disc(o, at + b * Vector3(-0.07, 0.3, z * 0.155) * s, 0.065 * s, 0.03, S.DARK, turn + Vector3(0, 0.0 if z > 0.0 else 180.0, 0))
		var n := b * Vector3(0, 0, z)
		for e: float in [-1.0, 1.0]:
			S._tri(o, at + b * Vector3(0, 1.5, 0.02 * z) * s, at + b * Vector3(e * 0.06, 1.55, 0.02 * z) * s, at + b * Vector3(e * 0.3, 2.0, 0.02 * z) * s, n, n, n, col.darkened(0.15), at)
		S._tri(o, at + b * Vector3(0.2, 0.5, 0.03 * z) * s, at + b * Vector3(0.2, 1.0, 0.03 * z) * s, at + b * Vector3(0.42, 0.98, 0.02 * z) * s, n, n, n, col.darkened(0.15), at)


## The Strid Woods: what is left of an arch of the priory, and a warrior monk's beads hung where its top was.
static func gt_strid(o: Array) -> void:
	var cols := [S.STONE, S.STONE_DARK, Color("#7C8AA0")]
	for s: float in [-1.0, 1.0]:
		for i in 5:
			S._block(o, Vector3(s * 3.15, -0.5 + i * 0.74, 0), Vector3(0.9 - 0.14 * (i % 2), 0.72, 0.95 - 0.14 * (i % 2)), cols[(i + int(s > 0)) % 3], Vector3(0, 4.0 * sin(i * 2.6 + s), 0), Color(0, 0, 0, 0), 0.07)
		S._block(o, Vector3(s * 3.1, 3.05, 0), Vector3(1.2, 0.26, 1.2), S.STONE_LIT, Vector3.ZERO, S.MOSS, 0.07)
		for i in (3 if s < 0.0 else 4):
			var t := 0.2 + 0.25 * i
			var p := Vector3(s * (cos(t) * 4.4 - 1.35), 2.75 + sin(t) * 3.9, 0)
			S._block(o, p, Vector3(0.66, 1.06, 0.8 - 0.05 * i), cols[(i + 1) % 3], Vector3(0, 0, s * rad_to_deg(t)), S.MOSS, 0.07)
		for i in 3:
			_ball(o, Vector3(s * (3.3 + 0.16 * sin(i * 2.0)), 0.3 + 1.1 * i, 0.44), Vector3(0.4, 0.2, 0.12), S.MOSS, 6)
	var beads := _sag(Vector3(-2.3, 4.85, 0.25), Vector3(1.75, 5.35, 0.25), 1.0, 12)
	S._bar(o, beads, 0.03, 0.03, SOOT, 4)
	for i in 13:
		_ball(o, beads[i], Vector3.ONE * (0.19 if i != 6 else 0.3), TEA if i != 6 else S.BRASS, 8)
	S._bar(o, [beads[6], beads[6] - Vector3(0, 0.5, 0)], 0.04, 0.04, S.RED, 5)
	S._rings(o, beads[6] - Vector3(0, 0.95, 0), [[0.0, 0.0, 0.02], [0.12, 0.12, 0.0], [0.07, 0.07, 0.4], [0.0, 0.0, 0.5]], 7, [S.RED.darkened(0.2), S.RED, S.BRASS])


# ---------------------------------------------------------------- by the road

## A milestone, a fox's face cut in it over the place for the number.
static func milestone(o: Array) -> void:
	S._rings(o, Vector3.ZERO, [[0.4, 0.2, -0.4], [0.39, 0.19, 0.4], [0.36, 0.18, 0.85], [0.24, 0.14, 1.1], [0.0, 0.0, 1.18]], 10, [S.STONE_DARK, S.STONE, S.STONE, S.STONE_LIT], Vector3.ZERO, 0.03, 1.0)
	var c := Vector3(0, 0.84, 0.19)
	for s: float in [-1.0, 1.0]:
		for t: Array in [[Vector3(0, 0.06, 0), Vector3(s * 0.19, 0.1, 0), Vector3(s * 0.17, 0.27, 0)], [Vector3(0, 0.06, 0), Vector3(s * 0.19, 0.1, 0), Vector3(0, -0.16, 0)]]:
			S._tri(o, c + t[0], c + t[1], c + t[2], Vector3.BACK, Vector3.BACK, Vector3.BACK, S.PAPER, c - Vector3(0, 0, 0.2))
		S._tri(o, c + Vector3(s * 0.04, 0.03, 0.012), c + Vector3(s * 0.12, 0.05, 0.012), c + Vector3(s * 0.11, 0.09, 0.012), Vector3.BACK, Vector3.BACK, Vector3.BACK, S.DARK, c - Vector3(0, 0, 0.2))
	S._boulder(o, Vector3(0.42, -0.06, 0.05), Vector3(0.22, 0.2, 0.2), S.STONE_DARK, 2.0, S.MOSS)


const SMALL := 0.006   # the same on the little board under them
const ARM_Y := 3.35    # the top arm's middle; the rest hang under it
const ARM_STEP := 0.5
const ARM_H := 0.42
const GAP := 0.2      # between what was crossed out and what was written after it


## How long an arm is for what it says.
static func arm_long(words: String, old: String) -> float:
	return 0.32 + wide(words) + (wide(old) + GAP if old != "" else 0.0)


## A fingerpost: `arms` are [what it says, its turn (0: +z), the words crossed out on it or ""].
static func post(arms: Array, board: String) -> ArrayMesh:
	var o := _new()
	S._bar(o, [Vector3(0, -0.6, 0), Vector3(0.02, 1.8, 0), Vector3(0, 3.75, 0)], 0.12, 0.1, S.OAK, 8)
	S._rings(o, Vector3(0, 3.72, 0), [[0.0, 0.0, 0.0], [0.34, 0.34, -0.02], [0.32, 0.32, 0.05], [0.12, 0.12, 0.2], [0.1, 0.1, 0.3], [0.0, 0.0, 0.42]], 8, [S.TILE, S.TILE_LIT, S.TILE, S.BRASS, S.BRASS])
	S._boulder(o, Vector3(0.22, -0.06, 0.16), Vector3(0.34, 0.3, 0.3), S.STONE, 1.0, S.MOSS)
	S._boulder(o, Vector3(-0.24, -0.06, -0.06), Vector3(0.26, 0.24, 0.26), S.STONE_DARK, 4.0)
	for i in arms.size():
		var yaw := deg_to_rad(arms[i][1])
		var b := Basis(Vector3.UP, yaw - PI * 0.5)  # x along the arm
		var l := arm_long(arms[i][0], arms[i][2])
		var y := ARM_Y - ARM_STEP * i
		var tip := deg_to_rad(2.0 * sin(i * 2.3 + yaw))
		b = b * Basis(Vector3.BACK, tip)
		var at := Vector3(0, y, 0)
		var h := ARM_H * 0.5
		# A board with a point to it.
		for z: float in [-1.0, 1.0]:
			var n := b * Vector3(0, 0, z)
			var q := [Vector3(-0.3, -h, 0.045 * z), Vector3(l, -h, 0.045 * z), Vector3(l + 0.3, 0, 0.045 * z), Vector3(l, h, 0.045 * z), Vector3(-0.3, h, 0.045 * z)]
			for k in [[0, 1, 3], [0, 3, 4], [1, 2, 3]]:
				S._tri(o, at + b * q[k[0]], at + b * q[k[1]], at + b * q[k[2]], n, n, n, S.PAPER, at + b * Vector3(l * 0.5, 0, 0))
		var rim := [Vector2(-0.3, -h), Vector2(l, -h), Vector2(l + 0.3, 0), Vector2(l, h), Vector2(-0.3, h)]
		for k in 5:
			var p: Vector2 = rim[k]
			var r: Vector2 = rim[(k + 1) % 5]
			var n := b * Vector3(r.y - p.y, p.x - r.x, 0).normalized()
			S._quad(o, at + b * Vector3(p.x, p.y, 0.045), at + b * Vector3(r.x, r.y, 0.045), at + b * Vector3(r.x, r.y, -0.045), at + b * Vector3(p.x, p.y, -0.045), n, S.OAK_LIT, at + b * Vector3(l * 0.5, 0, 0))
		if arms[i][2] != "":  # two strokes of a brush through what it said
			var w := wide(arms[i][2])
			for z: float in [-1.0, 1.0]:
				for k in 2:
					Dress._pbox(o, at + b * Vector3((0.22 + w * 0.5) if z > 0.0 else (l - 0.1 - w * 0.5), 0.02 - 0.03 * k, 0.052 * z), Vector3(w + 0.12, 0.035, 0.012), S.RED, (b * Basis(Vector3.BACK, 0.07 - 0.13 * k)).get_euler() * (180.0 / PI))
	if board != "":
		var y := ARM_Y - ARM_STEP * arms.size() - 0.1
		Dress._pbox(o, Vector3(0, y, 0.13), Vector3(0.3 + wide(board) * SMALL / LETTER, 0.3, 0.05), S.OAK_LIT, Vector3(0, 0, -3))
		Dress._pbox(o, Vector3(0, y, -0.13), Vector3(0.3 + wide(board) * SMALL / LETTER, 0.3, 0.05), S.OAK_LIT, Vector3(0, 0, 3))
	return bake(o, 0.02)

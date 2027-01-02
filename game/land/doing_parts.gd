extends RefCounted
## Draws the pieces of the happenings (doing.gd): doings.json says how each is made, this makes it, by the rules of
## tools/region_parts.py `Piece` (metres, foot on the ground, front to +z). See tools/region_more/doings.py for why.

const Kit := preload("res://scripts/overworld_kit.gd")

static var _said := {}
static var _kept := {}   # key: its mesh, while `used` says that somebody has it
static var _used := {}

var _at: Array[Transform3D] = [Transform3D.IDENTITY]
var _tris: Array = [[], []]  # solid and shining: [colour, a, b, c, normals]


## A piece's mesh, with its ink line. Whoever takes one gives it back with let_go().
static func mesh(key: String) -> ArrayMesh:
	_used[key] = int(_used.get(key, 0)) + 1
	if not _kept.has(key):
		if _said.is_empty():
			_said = JSON.parse_string(FileAccess.get_file_as_string("res://land/doings.json"))
		_kept[key] = (load("res://land/doing_parts.gd") as GDScript).new()._make(_said[key])
		Kit.dress()
		Kit.dress()._trees[_kept[key]] = 0.032 if (_kept[key] as Mesh).get_aabb().get_longest_axis_size() > 1.7 else 0.01
	return _kept[key]


static func let_go(key: String) -> void:
	_used[key] = int(_used[key]) - 1
	if _used[key] <= 0:
		Kit.dress()._trees.erase(_kept[key])
		_kept.erase(key)


static func _turn(rx: float, ry: float, rz: float) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(rx), deg_to_rad(ry), deg_to_rad(rz)))


static func _points(l: Array) -> Array:
	var out: Array = []
	for i in range(0, l.size(), 3):
		out.append(Vector3(l[i], l[i + 1], l[i + 2]))
	return out


func _make(ops: Array) -> ArrayMesh:
	for o: Array in ops:
		match o[0]:
			"(":
				_at.append(_at[-1] * Transform3D(_turn(o[4], o[5], o[6]), Vector3(o[1], o[2], o[3])))
			")":
				_at.pop_back()
			"p":
				_poly(o[1], _points(o[2]), o[3] > 0)
			"b":
				_box(o)
			"r":
				_rod(o[1], _points(o[2]), o[3], o[4], int(o[5]))
			"l":
				_lathe(o)
			"e":
				_eaves(o[1], o[2], o[3], o[4], int(o[5]), o[6], o[7], o[8], o[9])
	return _bake()


func _tri(col: String, a: Vector3, b: Vector3, c: Vector3, n: Array = []) -> void:
	var t := _at[-1]
	a = t * a
	b = t * b
	c = t * c
	var flat := (b - a).cross(c - a)
	if flat.length() < 1e-9:
		return
	flat = flat.normalized()
	var all := [flat, flat, flat]
	for i in n.size():
		all[i] = (t.basis * (n[i] as Vector3)).normalized()
	_tris[int(col == "ember")].append([Color(str(_said.hue[col])), a, b, c, all, flat])


func _poly(col: String, p: Array, both := false) -> void:
	for i in range(1, p.size() - 1):
		_tri(col, p[0], p[i], p[i + 1])
		if both:
			_tri(col, p[0], p[i + 1], p[i])


func _box(o: Array) -> void:
	_at.append(_at[-1] * Transform3D(_turn(o[8], o[9], o[10]), Vector3(o[2], o[3], o[4])))
	var w: float = o[5] * 0.5
	var h: float = o[6]
	var d: float = o[7] * 0.5
	var k: float = o[12]
	var a := [Vector3(-w, 0, d), Vector3(w, 0, d), Vector3(w, 0, -d), Vector3(-w, 0, -d)]
	var b := a.map(func(q: Vector3) -> Vector3: return Vector3(q.x * k, h, q.z * k))
	for i in 4:
		_poly(o[1], [a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]])
	_poly(o[11], b)
	a.reverse()
	_poly(o[1], a)
	_at.pop_back()


func _rod(col: String, pts: Array, r0: float, r1: float, n: int) -> void:
	var k := pts.size() - 1
	var rings: Array = []
	for i in pts.size():
		var y: Vector3 = (pts[mini(i + 1, k)] - pts[maxi(i - 1, 0)]).normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.BACK).normalized()
		var z := y.cross(x)
		var ring: Array = []
		for j in n:
			var v := x * cos(TAU * j / n) - z * sin(TAU * j / n)
			ring.append([(pts[i] as Vector3) + v * lerpf(r0, r1, float(i) / k), v])
		rings.append(ring)
	for i in k:
		for j in n:
			var a: Array = rings[i][j]
			var b: Array = rings[i][(j + 1) % n]
			var c: Array = rings[i + 1][(j + 1) % n]
			var d: Array = rings[i + 1][j]
			_tri(col, a[0], c[0], b[0], [a[1], c[1], b[1]])
			_tri(col, a[0], d[0], c[0], [a[1], d[1], c[1]])
	var foot: Array = rings[0].map(func(q: Array) -> Vector3: return q[0])
	var top: Array = rings[k].map(func(q: Array) -> Vector3: return q[0])
	top.reverse()
	_poly(col, foot)
	_poly(col, top)


func _lathe(o: Array) -> void:
	var cols: Array = o[1] if o[1] is Array else [o[1]]
	var prof: Array = o[5]
	var n := int(o[6])
	var sx: float = o[10]
	var sz: float = o[11]
	_at.append(_at[-1] * Transform3D(_turn(o[7], o[8], o[9]), Vector3(o[2], o[3], o[4])))
	var spot := func(i: int, j: int) -> Vector3:
		var a := TAU * (j % n) / n
		return Vector3(cos(a) * prof[i][0] * sx + prof[i][2], prof[i][1], -sin(a) * prof[i][0] * sz + prof[i][3])
	for i in prof.size() - 1:
		var col: String = cols[mini(i, cols.size() - 1)]
		var out: float = prof[i + 1][1] - prof[i][1]
		var up: float = prof[i][0] - prof[i + 1][0]
		for j in n:
			var a: Vector3 = spot.call(i, j)
			var c: Vector3 = spot.call(i + 1, j + 1)
			var t0 := TAU * j / n
			var t1 := TAU * (j + 1) / n
			var na := Vector3(cos(t0) * out / sx, up, -sin(t0) * out / sz)
			var nb := Vector3(cos(t1) * out / sx, up, -sin(t1) * out / sz)
			_tri(col, a, spot.call(i, j + 1), c, [] if o[12] > 0 else [na, nb, nb])
			_tri(col, a, c, spot.call(i + 1, j), [] if o[12] > 0 else [na, nb, na])
	_at.pop_back()


## tools/region_more/doings.py `eaves`.
func _eaves(y: float, w: float, d: float, h: float, n: int, dark: String, lit: String, gable: String, lift: float) -> void:
	var at := func(u: float, k: int, s: float) -> Vector3:
		return Vector3(u * w * 0.5 * (1.0 - 0.03 * k), y + [0.0, h * 0.36, h][k] + lift * pow(absf(u), 3.0) * (1.0 - k * 0.5), s * [d * 0.5, d * 0.26, 0.08][k])
	for s: float in [1.0, -1.0]:
		for i in n:
			var a := -1.0 + 2.0 * i / n
			var b := -1.0 + 2.0 * (i + 1) / n
			for k in 2:
				var q := [at.call(a, k, s), at.call(b, k, s), at.call(b, k + 1, s), at.call(a, k + 1, s)]
				if s < 0.0:
					q.reverse()
				_poly(lit if i % 2 == 1 else dark, q)
			var p0: Vector3 = at.call(a, 0, s)
			var p1: Vector3 = at.call(b, 0, s)
			var e := [Vector3(p0.x, p0.y - 0.14, p0.z * 0.97), Vector3(p1.x, p1.y - 0.14, p1.z * 0.97), p1, p0]
			if s < 0.0:
				e.reverse()
			_poly("soot", e)
		var g := [Vector3(s * w * 0.44, y + 0.02, d * 0.42), Vector3(s * w * 0.44, y + 0.02, -d * 0.42), Vector3(s * w * 0.44, y + h * 0.96, 0)]
		if s < 0.0:
			g.reverse()
		_poly(gable, g)
		_box(["b", "black", s * w * 0.48, y + h - 0.02, 0, 0.16, 0.42, 0.3, 0, 0, 0, "black", 0.6])
	_poly("soot", [Vector3(-w * 0.46, y - 0.1, d * 0.45), Vector3(-w * 0.46, y - 0.1, -d * 0.45), Vector3(w * 0.46, y - 0.1, -d * 0.45), Vector3(w * 0.46, y - 0.1, d * 0.45)])
	_box(["b", "black", 0, y + h - 0.04, 0, w * 0.98, 0.2, 0.24, 0, 0, 0, "black", 1])


## Each corner's ink direction is the sum of the different faces that meet there, as in tools/land_parts.py `pack`.
func _bake() -> ArrayMesh:
	var ink := {}
	for l: Array in _tris:
		for t: Array in l:
			for i in 3:
				var at := (t[1 + i] as Vector3).snappedf(0.01)
				if not ink.has(at):
					ink[at] = {}
				ink[at][(t[5] as Vector3).snappedf(0.1)] = t[5]
	var m := ArrayMesh.new()
	for s in 2:
		if _tris[s].is_empty():
			continue
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var k := PackedByteArray()
		var index := PackedInt32Array()
		var seen := {}
		for t: Array in _tris[s]:
			for i: int in [0, 2, 1]:  # the engine's front is the other way about
				var at := (t[1 + i] as Vector3).snappedf(0.01)
				var key := [at, (t[4][i] as Vector3).snappedf(0.1), t[0]]
				if not seen.has(key):
					seen[key] = v.size()
					v.append(at)
					n.append(t[4][i])
					c.append(t[0])
					var sum := Vector3.ZERO
					for f: Vector3 in ink[at].values():
						sum += f
					sum = (t[4][i] as Vector3) if sum.length() < 0.05 else sum.normalized()
					for x in 3:
						k.append(roundi(sum[x] * 127.0) & 255)
					k.append(0)
				index.append(seen[key])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_CUSTOM0] = k
		arr[Mesh.ARRAY_INDEX] = index
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(m.get_surface_count() - 1, Kit.baked_mat() if s == 0 else Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0))
	return m

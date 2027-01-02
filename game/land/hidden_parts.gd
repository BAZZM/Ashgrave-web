extends RefCounted
## Draws the pieces of the Quiet Lot's hideouts (play_hidden.gd) from hidden.json: the strokes of tools/region_more/hidden.py,
## one after another, as tools/region_parts.py would draw them. A piece is one mesh, what shines in it a surface of its own.

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const FROM := "res://land/hidden.json"

static var _all := {}
static var _made := {}

var _at: Array[Transform3D] = [Transform3D.IDENTITY]
var _v: Array = [PackedVector3Array(), PackedVector3Array()]  # what is lit, what shines
var _n: Array = [PackedVector3Array(), PackedVector3Array()]
var _c: Array = [PackedColorArray(), PackedColorArray()]
var _hue := {}


## The piece `key` as a node on `on`.
static func put(key: String, on: Node3D, at := Vector3.ZERO, yaw := 0.0, size := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(key)
	mi.position = at
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * size
	mi.material_overlay = Mats.shaded("celhull", {"width": 0.03, "far_k": 4.0}, "look|hull|props")
	on.add_child(mi)
	return mi


static func mesh(key: String) -> ArrayMesh:
	if not _made.has(key):
		if _all.is_empty():
			_all = JSON.parse_string(FileAccess.get_file_as_string(FROM))
		_made[key] = (load("res://land/hidden_parts.gd") as GDScript).new()._draw(_all["do"][key])
	return _made[key]


## None is near: the meshes and the list of strokes go.
static func let_go() -> void:
	_made.clear()
	_all.clear()


func _draw(rows: Array) -> ArrayMesh:
	for k: String in _all.hue:
		_hue[k] = Color(str(_all.hue[k]))
	for r: Array in rows:
		match str(r[0]):
			"(":
				_at.append(_at[-1] * _frame(r, 1).scaled_local(Vector3.ONE * float(r[7])))
			")":
				_at.pop_back()
			"p":
				var q := _points(r, 3)
				for i in range(1, q.size() - 1):
					_tri(r[1], q[0], q[i], q[i + 1])
					if int(r[2]) == 1:
						_tri(r[1], q[0], q[i + 1], q[i])
			"b":
				_box(r)
			"r":
				_rod(r)
			"l":
				_lathe(r)
			"h":
				_hollow(r)
	var m := ArrayMesh.new()
	for s in 2:
		if (_v[s] as PackedVector3Array).is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _v[s]
		arr[Mesh.ARRAY_NORMAL] = _n[s]
		arr[Mesh.ARRAY_COLOR] = _c[s]
		arr[Mesh.ARRAY_CUSTOM0] = _ink(_v[s]).to_byte_array().to_float32_array()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(m.get_surface_count() - 1, Kit.baked_mat() if s == 0 else Kit.mat("hidden_lamp", Color("#FFCB7A"), 0.5, 1.6))
	return m


## Which way the ink line lies at every corner: the mean of the faces that meet there, each way counted once.
func _ink(v: PackedVector3Array) -> PackedVector3Array:
	var sum := {}
	var seen := {}
	for i in v.size():
		var t := i - i % 3
		var f := (v[t + 2] - v[t]).cross(v[t + 1] - v[t]).normalized()
		var at := Vector3i(v[i] * 200.0)
		var way := [at, Vector3i(f * 9.0)]
		if not seen.has(way):
			seen[way] = true
			sum[at] = (sum.get(at, Vector3.ZERO) as Vector3) + f
	var out := PackedVector3Array()
	for i in v.size():
		var t := i - i % 3
		var s: Vector3 = sum[Vector3i(v[i] * 200.0)]
		out.append(s.normalized() if s.length() > 0.05 else (v[t + 2] - v[t]).cross(v[t + 1] - v[t]).normalized())
	return out


## Corners counter-clockwise from outside, as the pieces are drawn; the engine wants them the other way.
func _tri(col: String, a: Vector3, b: Vector3, c: Vector3, n: Array = []) -> void:
	var t: Transform3D = _at[-1]
	var p := [t * a, t * b, t * c]
	var f: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if f.length() < 0.00001:
		return
	var s := int(col == "ember")
	for i: int in [0, 2, 1]:
		_v[s].append(p[i])
		_n[s].append((t.basis * (n[i] as Vector3)).normalized() if not n.is_empty() else f.normalized())
		_c[s].append(_hue[col])


func _quad(col: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Array = []) -> void:
	_tri(col, a, b, c, [] if n.is_empty() else [n[0], n[1], n[2]])
	_tri(col, a, c, d, [] if n.is_empty() else [n[0], n[2], n[3]])


func _frame(r: Array, i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(r[i + 4])) * Basis(Vector3.RIGHT, deg_to_rad(r[i + 3])) * Basis(Vector3.BACK, deg_to_rad(r[i + 5])), Vector3(r[i], r[i + 1], r[i + 2]))


func _points(r: Array, i: int) -> Array:
	var out := []
	while i < r.size():
		out.append(Vector3(r[i], r[i + 1], r[i + 2]))
		i += 3
	return out


func _box(r: Array) -> void:
	var w := float(r[7]) * 0.5
	var h := float(r[8])
	var d := float(r[9]) * 0.5
	var k := float(r[13])
	_at.append(_at[-1] * _frame([r[4], r[5], r[6], r[10], r[11], r[12]], 0))
	var a := [Vector3(-w, 0, d), Vector3(w, 0, d), Vector3(w, 0, -d), Vector3(-w, 0, -d)]
	var b := a.map(func(q: Vector3) -> Vector3: return Vector3(q.x * k, h, q.z * k))
	for i in 4:
		_quad(r[1], a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i])
	_quad(r[2], b[0], b[1], b[2], b[3])
	if int(r[3]) == 1:
		_quad(r[1], a[3], a[2], a[1], a[0])
	_at.pop_back()


func _rod(r: Array) -> void:
	var n := int(r[3])
	var pts := _points(r, 6)
	var k := pts.size() - 1
	var rings := []
	for i in pts.size():
		var y: Vector3 = (pts[mini(i + 1, k)] - pts[maxi(i - 1, 0)]).normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.BACK).normalized()
		var z := y.cross(x)
		var ring := []
		for j in n:
			ring.append(x * cos(TAU * j / n) - z * sin(TAU * j / n))
		rings.append([ring, pts[i], lerpf(r[4], r[5], float(i) / k)])
	for i in k:
		for j in n:
			var u: Vector3 = rings[i][0][j]
			var v: Vector3 = rings[i][0][(j + 1) % n]
			var uu: Vector3 = rings[i + 1][0][j]
			var vv: Vector3 = rings[i + 1][0][(j + 1) % n]
			_quad(r[1], rings[i][1] + u * rings[i][2], rings[i + 1][1] + uu * rings[i + 1][2], rings[i + 1][1] + vv * rings[i + 1][2], rings[i][1] + v * rings[i][2], [u, uu, vv, v])
	for e: int in [0, k]:
		for j in range(1, n - 1):
			var q := [rings[e][1] + rings[e][0][0] * rings[e][2], rings[e][1] + rings[e][0][j] * rings[e][2], rings[e][1] + rings[e][0][j + 1] * rings[e][2]]
			if e == 0:
				_tri(r[2], q[0], q[1], q[2])
			else:
				_tri(r[2], q[0], q[2], q[1])


## ["l", colours, how many sides, flat, wobble, seed, sx, sz, its frame (six), [radius, height, ...]]
func _lathe(r: Array) -> void:
	var n := int(r[2])
	var prof: Array = r[14]
	var rows := []
	for i in prof.size() / 2:
		var ring := []
		for j in n:
			var a := TAU * j / n
			var k := float(prof[i * 2]) * (1.0 + float(r[4]) * (0.6 * sin(2.0 * a + r[5]) + 0.4 * sin(3.0 * a + 2.3 * r[5] + prof[i * 2 + 1])))
			ring.append(Vector3(cos(a) * k * r[6], prof[i * 2 + 1], -sin(a) * k * r[7]))
		rows.append(ring)
	_at.append(_at[-1] * _frame(r, 8))
	for i in rows.size() - 1:
		var up := float(prof[i * 2 + 3]) - float(prof[i * 2 + 1])
		var lean := float(prof[i * 2]) - float(prof[i * 2 + 2])
		for j in n:
			var k := (j + 1) % n
			var nn := []
			if int(r[3]) == 0:
				var u := Vector3(cos(TAU * j / n) * up / r[6], lean, -sin(TAU * j / n) * up / r[7])
				var v := Vector3(cos(TAU * k / n) * up / r[6], lean, -sin(TAU * k / n) * up / r[7])
				nn = [u, v, v, u]
			_quad(r[1][mini(i, r[1].size() - 1)], rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j], nn)
	_at.pop_back()


## A wall round a room (hidden.py `hollow_drawn`): ["h", colours, inside, its cut ends, sides, gap, wobble, seed, jag, outside, inside].
func _hollow(r: Array) -> void:
	var n := int(r[4])
	var a0 := deg_to_rad(float(r[5]) * 0.5)
	var rows := []
	for j in n + 1:
		var a := lerpf(a0, TAU - a0, float(j) / n)
		var up := float(r[8]) * sin(j * 2.4 + r[7])
		var two := []
		for side in 2:
			var prof: Array = r[9 + side]
			var line := []
			for i in prof.size() / 2:
				var y := float(prof[i * 2 + 1]) + (up if i == prof.size() / 2 - 1 else 0.0)
				var k := 1.0 if side == 1 else 1.0 + float(r[6]) * (0.6 * sin(2.0 * a + r[7]) + 0.4 * sin(3.0 * a + 2.3 * r[7] + y))
				line.append(Vector3(sin(a) * k * prof[i * 2], y, cos(a) * k * prof[i * 2]))
			two.append(line)
		rows.append(two)
	var cols: Array = r[1]
	for j in n:
		var o: Array = rows[j][0]
		var q: Array = rows[j + 1][0]
		for k in o.size() - 1:
			_quad(cols[mini(k, cols.size() - 1)], o[k], q[k], q[k + 1], o[k + 1])
		var i: Array = rows[j][1]
		var l: Array = rows[j + 1][1]
		for k in i.size() - 1:
			_quad(r[2], l[k], i[k], i[k + 1], l[k + 1])
		_quad(cols[-1], o[-1], q[-1], l[-1], i[-1])
	for e: int in [0, n]:
		var q: Array = (rows[e][0] as Array).duplicate()
		var back: Array = (rows[e][1] as Array).duplicate()
		back.reverse()
		q.append_array(back)
		var mid := Vector3.ZERO
		for v: Vector3 in q:
			mid += v / q.size()
		for k in q.size():
			var a: Vector3 = q[k]
			var b: Vector3 = q[(k + 1) % q.size()]
			_tri(r[3], mid, a if e == 0 else b, b if e == 0 else a)

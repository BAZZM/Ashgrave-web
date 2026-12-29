extends RefCounted
## The wayside oddities' models (tools/way_parts.py packs land/way.bin; made in Blender, docs/WAYSIDE.md), for land/wayside.gd.

const Mats := preload("res://scripts/mats.gd")
const Kit := preload("res://scripts/overworld_kit.gd")

const CREASE := 0.6691  # the cosine of 48 degrees

static var _meshes := {}
static var _data := PackedByteArray()
static var _hues: Array[Color] = []
static var _head := {}


## A piece's mesh, made the first time it is asked for: its colours are in its vertices.
static func mesh(key: String) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	if _head.is_empty():
		_data = FileAccess.get_file_as_bytes("res://land/way.bin")
		var top := _data.decode_u32(0)
		var d: Dictionary = JSON.parse_string(_data.slice(4, 4 + top).get_string_from_utf8())
		_data = _data.slice(4 + top)
		_head = d.parts
		for h: String in d.hues:
			_hues.append(Color(h))
	var row: Array = _head[key]
	var n := int(row[0])
	var tris := int(row[1])
	var at := int(row[2])
	# As tools/way_parts.py lays them out: low bytes, then high bytes, of each step from the point before.
	var pts := PackedVector3Array()
	pts.resize(n)
	var x := 0
	var y := 0
	var z := 0
	for i in n:
		var b := at + i
		x += _zig(_data[b] | _data[b + n] << 8)
		y += _zig(_data[b + n * 2] | _data[b + n * 3] << 8)
		z += _zig(_data[b + n * 4] | _data[b + n * 5] << 8)
		pts[i] = Vector3(x, y, z) / 400.0
	var m := at + n * 6
	var idx := PackedInt32Array()
	idx.resize(tris * 3)
	var most := 0
	var from := PackedInt32Array()  # where each point's own corners start in `at_pt`
	from.resize(n + 1)
	for i in tris * 3:
		var p := most - (_data[m + i] | _data[m + tris * 3 + i] << 8)
		idx[i] = p
		from[p + 1] += 1
		most = maxi(most, p + 1)
	m += tris * 6
	for i in n:
		from[i + 1] += from[i]
	# The faces' normals (as long as twice their area, and of length one), and the corners that meet at each point.
	var big := PackedVector3Array()
	var unit := PackedVector3Array()
	big.resize(tris)
	unit.resize(tris)
	var at_pt := PackedInt32Array()
	at_pt.resize(tris * 3)
	var next := from.duplicate()
	for f in tris:
		var c := pts[idx[f * 3 + 2]]
		big[f] = (pts[idx[f * 3 + 1]] - c).cross(pts[idx[f * 3]] - c)
		unit[f] = big[f].normalized()
		for k in 3:
			var p := idx[f * 3 + k]
			at_pt[next[p]] = f * 3 + k
			next[p] += 1
	# A corner's normal is the sum of the faces round its point that turn less than 48 degrees from its own; corners of one
	# point that come out alike are one vertex.
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for p in n:
		var mine := verts.size()
		for i in range(from[p], from[p + 1]):
			var f := at_pt[i] / 3
			var sum := Vector3.ZERO
			for j in range(from[p], from[p + 1]):
				var g := at_pt[j] / 3
				if unit[f].dot(unit[g]) >= CREASE:
					sum += big[g]
			sum = sum.normalized()
			var hue := _hues[_data[m + f]]
			var v := mine
			while v < verts.size() and not (norms[v].is_equal_approx(sum) and cols[v] == hue):
				v += 1
			if v == verts.size():
				verts.append(pts[p])
				norms.append(sum)
				cols.append(hue)
			idx[at_pt[i]] = v
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_meshes[key] = out
	return out


static func _zig(v: int) -> int:
	return -(v + 1) / 2 if v & 1 else v / 2


## A piece of its own on `on`, standing at `at`: the thing to move, where a piece moves.
static func hang(key: String, on: Node3D, at := Vector3.ZERO, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(key)
	mi.position = at
	mi.rotation.y = yaw
	mi.material_override = Kit.mat("way_paint", Color.WHITE, 0.86, 0.0, true)
	if Mats.cel():
		mi.material_overlay = Mats.shaded("celhull", {"width": 0.014, "far_k": 3.5}, "way|ink")
	on.add_child(mi)
	return mi

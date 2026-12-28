extends RefCounted
## The wayside oddities' models (tools/way_parts.py packs land/way.bin; made in Blender, docs/WAYSIDE.md), for land/wayside.gd.

const Mats := preload("res://scripts/mats.gd")
const Kit := preload("res://scripts/overworld_kit.gd")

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
	var at := int(row[2])
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(n)
	norms.resize(n)
	cols.resize(n)
	idx.resize(int(row[1]))
	# As tools/way_parts.py lays them out: low bytes, then high bytes, of each step from the corner before.
	var x := 0
	var y := 0
	var z := 0
	var m := at + n * 6
	for i in n:
		var b := at + i
		x += _zig(_data[b] | _data[b + n] << 8)
		y += _zig(_data[b + n * 2] | _data[b + n * 3] << 8)
		z += _zig(_data[b + n * 4] | _data[b + n * 5] << 8)
		verts[i] = Vector3(x, y, z) / 400.0
		b = m + i
		norms[i] = Vector3(_zig(_data[b]), _zig(_data[b + n]), _zig(_data[b + n * 2])).normalized()
		cols[i] = _hues[_data[b + n * 3]]
	m += n * 4
	var most := 0
	for i in idx.size():
		idx[i] = most - (_data[m + i] | _data[m + idx.size() + i] << 8)
		most = maxi(most, idx[i] + 1)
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

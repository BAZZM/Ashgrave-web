extends RefCounted
## Neil the Seal's modelled parts (tools/neil_parts.py), for the desktop tier: hung on the joints of scripts/neil_figure.gd in
## place of the plain shapes that it builds for itself, which phones keep. His own materials go on them, so that they still
## light up in a fight.

const FILE := "res://land/neil.bin"

static var _meshes := {}   # part -> [ArrayMesh, the name of each surface's material]


static func _read() -> void:
	var d := FileAccess.get_file_as_bytes(FILE)
	var top := d.decode_u32(0)
	var head: Dictionary = JSON.parse_string(d.slice(4, 4 + top).get_string_from_utf8())
	d = d.slice(4 + top)
	for part: String in head:
		var m := ArrayMesh.new()
		var names := []
		for s: Dictionary in head[part]:
			var at := int(s.at)
			var n := int(s.verts) * 12
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = d.slice(at, at + n).to_vector3_array()
			a[Mesh.ARRAY_NORMAL] = d.slice(at + n, at + n * 2).to_vector3_array()
			a[Mesh.ARRAY_INDEX] = d.slice(at + n * 2, at + n * 2 + int(s.index) * 4).to_int32_array()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			names.append(s.m)
		_meshes[part] = [m, names]


## `joints`: part -> the joint it hangs on; "flipper" has two, by side, and the left one is the right one mirrored. `mats`: name -> material.
static func hang(joints: Dictionary, mats: Dictionary, ink: Material) -> void:
	if _meshes.is_empty():
		_read()
	for part: String in joints:
		for side: float in ([1.0, -1.0] if joints[part] is Dictionary else [1.0]):
			var mi := MeshInstance3D.new()
			mi.mesh = _meshes[part][0]
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, mats[_meshes[part][1][i]])
			mi.material_overlay = ink
			mi.scale.x = side
			var on: Node3D = joints[part][side] if joints[part] is Dictionary else joints[part]
			on.add_child(mi)
			if part == "rope":   # drawn on the chest's joint, hung on the plain ring's node
				mi.transform = on.transform.affine_inverse()

extends RefCounted
## Neil the Seal's modelled parts, and the Night Foreman's (tools/neil_parts.py), for the desktop tier: hung on the joints of scripts/neil_figure.gd in
## place of the plain shapes that it builds for itself, which phones keep. His own materials go on them, so that they still
## light up in a fight.

const Mats := preload("res://scripts/mats.gd")

static var _all := {}   # whose -> part -> [ArrayMesh, the name of each surface's material]


static func _read(who: String) -> Dictionary:
	var out := {}
	var d := FileAccess.get_file_as_bytes("res://land/%s.bin" % who)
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
		out[part] = [m, names]
	return out


## `joints`: part -> the joint it hangs on; "flipper" has two, by side, and the left one is the right one mirrored. `mats`: name -> material.
static func hang(joints: Dictionary, mats: Dictionary, ink: Material, who := "neil") -> void:
	if not _all.has(who):
		_all[who] = _read(who)
	var _meshes: Dictionary = _all[who]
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


## The Night Foreman (scripts/foreman_figure.gd): all that he built for himself goes, but for his line and its float.
static func foreman(f: Node3D) -> void:
	for m: MeshInstance3D in f._body.find_children("*", "MeshInstance3D", true, false):
		if m.get_parent() != f._line:
			m.queue_free()
	var mats := {"f_hide": f._hide, "f_tell": f._tell}
	var hues := {"patina": "86AE9C", "brass": "D9A441", "wood": "8A6440", "wood2": "B08A5C", "straw": "C9AE74", "straw2": "A98E58", "ink": "0D0F1A", "red": "D23A2A", "red2": "A8322A",
		"paper": "EFE7D2", "weed": "7FA06A", "weed2": "B4C896", "lamp": "FFB347", "cloth": "232A45"}
	for k: String in hues:
		mats["f_" + k] = f._mat(Color(hues[k]))
	var lamp: StandardMaterial3D = mats.f_lamp
	lamp.emission_enabled = true
	lamp.emission = Color("#FF8A2A")
	lamp.emission_energy_multiplier = 1.6
	hang({"chest": f._chest, "hat": f._brim, "log": f._line.get_parent(), "arm": f._flip, "leg": {1.0: f._legs[1], -1.0: f._legs[0]}}, mats,
		Mats.shaded("celhull", {"width": 0.024, "far_k": 3.5}, "neil|ink") if Mats.cel() else null, "foreman")

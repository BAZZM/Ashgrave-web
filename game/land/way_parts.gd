extends RefCounted
## The wayside oddities' models (tools/way_parts.py packs land/way.bin; made in Blender, docs/WAYSIDE.md), for land/wayside.gd.

const Mats := preload("res://scripts/mats.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Squeezed := preload("res://land/squeezed.gd")


## A piece's mesh.
static func mesh(key: String) -> ArrayMesh:
	return Squeezed.mesh("way", key)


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

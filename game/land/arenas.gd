extends RefCounted
func _x() -> void: pass
static func build(ow: Node3D, job: Dictionary) -> void:
	(load("res://land/gate_look.gd") as GDScript).call(&"ground", ow, job)

extends SceneTree
## Exercise the same far batch across both edges of its visibility band.

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0, 5, 110)
	root.add_child(camera)
	camera.make_current()
	var pts := PackedVector3Array()
	for i in 128:
		var p := Vector3(i % 8, 0, i / 8)
		pts.append_array(PackedVector3Array([p, p + Vector3.RIGHT, p + Vector3.BACK]))
	var colors := PackedColorArray()
	colors.resize(pts.size())
	colors.fill(Color.CORAL)
	var normals := PackedVector3Array()
	normals.resize(pts.size())
	normals.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_NORMAL] = normals
	var far = load("res://scripts/far_mesh.gd").new()
	far.arrays = arr
	root.add_child(far)
	var ok: bool = far.mesh == null and far.arrays.is_empty() and far._size > far._packed.size()
	var canonical := PackedByteArray()
	for i in 4:
		camera.position.z = 30
		far._look()
		if far.mesh == null:
			quit(1)
			return
		var visible: Array = far.mesh.surface_get_arrays(0)
		if i == 0:
			canonical = var_to_bytes(visible)
		ok = ok and visible[Mesh.ARRAY_VERTEX] == pts and canonical == var_to_bytes(visible)
		ok = ok and far._packed.is_empty() and far.arrays.is_empty()
		camera.position.z = 110
		far._look()
		ok = ok and far.mesh == null and far.arrays.is_empty() and far._size > 0
		ok = ok and far._packed.decompress(far._size, FileAccess.COMPRESSION_FASTLZ) == canonical
	print("FAR four round trips ", ok)
	far.free()
	camera.free()
	quit(0 if ok else 1)

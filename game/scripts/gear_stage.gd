extends RefCounted

## The already dressed heir, in the normal viewport. Layer 19 is temporary.
## Never copy a rig, change a shared material or render to a second viewport.
const LAYER := 1 << 18
var _cam: Camera3D
var _hero: Node3D
var _mask: int
var _environment: Environment
var _return_pose: Transform3D
var _saved_yaw: float
var _turned := false
var _turn := 0.0
var _finger := -1
var _distance := 0.0
var _portrait := false
var _marked: Array[GeometryInstance3D] = []
var _back: MeshInstance3D
const REACH_AT := 1.45  # metres to the weapon's tip that fit the nearest view
const BACK_MOST := 2.1
var _back_off := 1.0
var _lift := 0.0


func _init(figure: Node3D, camera: Camera3D, simple: bool) -> void:
	_cam = camera
	_hero = figure
	_saved_yaw = figure.rotation.y
	_mask = camera.cull_mask
	_environment = camera.environment
	_return_pose = camera.transform
	camera.cull_mask = LAYER
	# Pieces can finish streaming while the bag is open. Re-equipping
	# can also rebuild the weapon and its attachments.
	for part in figure.find_children("*", "GeometryInstance3D", true, false):
		_mark(part)
	camera.get_tree().node_added.connect(_added)
	if simple:
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#37252a")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#dfd5d0")
		env.ambient_light_energy = 0.58
		camera.environment = env
	else:
		_back = load("res://scripts/gear_backdrop.gd").make()
		_back.layers = LAYER
		camera.add_child(_back)


func _added(node: Node) -> void:
	if node is GeometryInstance3D and is_instance_valid(_hero) and _hero.is_ancestor_of(node):
		_mark(node)


func _mark(part: GeometryInstance3D) -> void:
	if (part.layers & LAYER) == 0:
		_marked.append(part)
		part.layers |= LAYER


func pose(yaw: float, time: float, viewport: Vector2) -> void:
	if not _turned and not _portrait:
		_turn = sin(time * 0.9) * 0.30
	_hero.rotation.y = yaw + PI + _turn
	# The figure stands as it fights, and the camera stands off with the weapon's reach and looks a little higher for
	# one held up over the head.
	var family := str(Items.info(str(Run.data.equipped.get("weapon", ""))).get("family", ""))
	if _hero.moveset != family:
		_hero.moveset = family
	var axis := Vector3(sin(yaw), 0.0, cos(yaw))
	var target := _hero.global_position + Vector3.UP * (1.78 if _portrait else 0.89)
	var close := maxf(1.24, 1.84 * viewport.y / maxf(1.0, viewport.x))
	var tip := _hero.get(&"_tip") as Node3D
	if tip != null and tip.is_inside_tree():
		_back_off = lerpf(_back_off, clampf(tip.global_position.distance_to(target) / REACH_AT, 1.0, BACK_MOST), 0.06)
		_lift = lerpf(_lift, clampf(tip.global_position.y - _hero.global_position.y - 1.4, 0.0, 1.0) * 0.6, 0.06)
	if not _portrait:
		target.y += _lift
	_cam.global_position = target + axis * (close if _portrait else 3.58 * _back_off) + Vector3.UP * (0.025 if _portrait else 0.33)
	_cam.look_at(target)
	var aspect := viewport.x / maxf(viewport.y, 1.0)
	var span := 2.0 * _cam.global_position.distance_to(target) * tan(deg_to_rad(_cam.fov) * 0.5)
	_cam.h_offset = span * aspect * (lerpf(0.31, 0.27, clampf((_back_off - 1.0) * 3.0, 0.0, 1.0)) if not _portrait else 0.31)
	if is_instance_valid(_back):
		(_back.material_override as ShaderMaterial).set_shader_parameter("aspect", aspect)


func press(index: int, pos: Vector2, width: float) -> bool:
	if pos.x >= width * 0.36:
		return false
	if _finger == -1:
		_finger = index
		_distance = 0.0
	return true


func release(index: int) -> void:
	if index == _finger:
		if _distance < 9.0:
			_portrait = not _portrait
			if not _turned:
				_turn = 0.55 if _portrait else 0.0
		_finger = -1


func drag(index: int, dx: float, width: float) -> bool:
	if index != _finger:
		return false
	_distance += absf(dx)
	if _distance < 9.0:
		return true
	_turned = true
	_turn = wrapf(_turn + dx * TAU / maxf(240.0, width * 0.34), -PI, PI)
	return true


func try_on(value: int) -> void:
	if not is_instance_valid(_hero) or not _hero.is_inside_tree():
		return
	if int(_hero.get_meta(&"lineage_try", 0)) == value:
		return
	if value == 0:
		_hero.remove_meta(&"lineage_try")
	else:
		_hero.set_meta(&"lineage_try", value)
	_hero.call(&"configure", FighterVisual.hero_cfg())


func close() -> void:
	if is_instance_valid(_cam) and _cam.is_inside_tree() and _cam.get_tree().current_scene != null:
		try_on(0)
	if is_instance_valid(_cam):
		if _cam.is_inside_tree() and _cam.get_tree().node_added.is_connected(_added):
			_cam.get_tree().node_added.disconnect(_added)
		_cam.cull_mask = _mask
		_cam.environment = _environment
		_cam.transform = _return_pose
		_cam.h_offset = 0.0
	if is_instance_valid(_hero):
		_hero.rotation.y = _saved_yaw
		_hero.moveset = ""
	for part in _marked:
		if is_instance_valid(part):
			part.layers &= ~LAYER
	_marked.clear()
	if is_instance_valid(_back):
		_back.queue_free()

extends CanvasLayer
## Debug only, packed by tools/lantern/look.py alone: the Lantern House's room as the game opens it from the village
## (lantern_gate.gd), with its picture laid over its buttons. Prints what can be measured about who sits there, then `ROOM ready`.
##   --room-rank=N  the heir's combat level (and sorcery)
##   --equip=a,b  what the heir wears   --room-guest=a,b  a friend in that gear in seat 2 (empty: the villager stays)
## N turns to the next of VIEWS: the table with the view turned each way, close on each seat, the wheel.

const VIEWS := [0.0, -65.0, 65.0, 3, 1, 2, 0, "wheel", "side", "back"]  # the last two: the heir on the stool from the left and from behind
var room: Node3D
var _args := {}
var _still := 0
var _view := 0


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else ""
	Run.ensure_loaded()
	Run.no_save = true
	Run.data = Run.defaults()
	for id in String(_args.get("--equip", "")).split(",", false):
		Run.data.inventory.append(id)
		Run.equip(id)
	if int(_args.get("--room-rank", "0")) > 0:  # the heir at that combat level, sorcery (the aura) too
		for sk in Craft.SKILLS:
			Run.data.skills[sk] = Craft.xp_for(int(_args["--room-rank"]))
	Run.data.ow_x = Land.VILLAGE.x
	Run.data.ow_z = Land.VILLAGE.y
	Run.title_seen = true


func _enter() -> void:
	var gate: Node = null
	for n in get_parent().get_children():
		if n.has_method(&"available"):
			gate = n
	if gate == null or not gate.available():
		return
	gate.enter()
	room = gate.house.room
	if _args.get("--room-guest", "") != "":
		var gear: Dictionary = Items.STARTING.duplicate()
		for id in String(_args["--room-guest"]).split(",", false):
			gear[Items.slot_of(id)] = id
		room.visitor_seat(gear)
	var picture := TextureRect.new()
	picture.texture = room.get_viewport().get_texture()
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(picture)


func _input(event: InputEvent) -> void:
	if room == null or not (event is InputEventKey and event.pressed and event.keycode == KEY_N):
		return
	_view += 1
	var v: Variant = VIEWS[_view % VIEWS.size()]
	if room.get("rich") != null:  # the desktop's eye is moved by the room itself: hold it for a close look
		room.rich.still = v is int or (v is String and v != "wheel")
		room.cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	room.see(v is String and v == "wheel")
	if v is String and v != "wheel":
		room.cam.fov = 40
		room.cam.position = Vector3(-2.6, 1.1, 1.7) if v == "side" else Vector3(1.0, 1.7, 4.2)
		room.cam.look_at(Vector3(0, 0.75, 1.45))
	if v is float:
		room.orbit = deg_to_rad(v)
		room._view()
	elif v is int:
		var out_ := Vector3.BACK.rotated(Vector3.UP, v * PI / 2)
		room.cam.fov = 40
		room.cam.position = out_ * 0.1 + Vector3(0, 1.75, 0) + out_.cross(Vector3.UP) * -1.7
		room.cam.look_at(out_ * 1.5 + Vector3(0, 1.0, 0))


## The skeleton a seated figure is drawn on: the modelled one once it is in, KayKit's before.
func _skeleton(seat: Node3D) -> Skeleton3D:
	for sk: Skeleton3D in seat.find_children("*", "Skeleton3D", true, false):
		if sk.is_visible_in_tree() and sk.find_bone("hips") >= 0:
			var mj: Variant = seat.figure.get(&"_mj")
			for n in seat.find_children("*", "", true, false):
				if n.get(&"_taken") == true:
					return n.get(&"_msk")
			if mj == null:
				return sk
	return null


func _process(_dt: float) -> void:
	if room == null:
		_enter()
		return
	var seats: Array = room.get_children().filter(func(n: Node) -> bool: return n.get(&"figure") != null and not n.is_queued_for_deletion())
	_still = _still + 1 if seats.size() == 4 and seats.all(func(n: Node3D) -> bool: return _dressed(n)) else 0
	if _still != 40:
		return
	for seat: Node3D in seats:
		_measure(seat)
	print("ROOM ready")


func _dressed(seat: Node3D) -> bool:
	for n in seat.find_children("*", "", true, false):
		if n.get(&"_msk") != null and n.get(&"_taken") == true:
			return true
	return false


func _measure(seat: Node3D) -> void:
	var sk := _skeleton(seat)
	var at := func(bone: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin
	var out_ := Vector3(seat.position.x, 0, seat.position.z).normalized()
	var id := int(round(rad_to_deg(atan2(out_.x, out_.z)) / 90.0)) & 3
	var text := "ROOM seat %d hips %.2f" % [id, at.call("hips").y]
	for s: String in [".l", ".r"]:
		var h: Vector3 = at.call("hand" + s)
		var a: Vector3 = at.call("upperarm" + s)
		var e: Vector3 = at.call("lowerarm" + s)
		text += " | hand%s height %.2f, from middle %.2f, elbow %d deg" % [s, h.y, Vector2(h.x, h.z).length(), roundi(rad_to_deg((a - e).angle_to(h - e)))]
	var hb := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))
	var rest := sk.get_bone_global_rest(sk.find_bone("head")).basis.orthonormalized()
	var face := (hb.basis.orthonormalized() * rest.inverse() * Vector3.BACK).normalized()
	text += " | gaze %d deg off the table's middle" % roundi(rad_to_deg(face.angle_to(Vector3(0, 0.85, 0) - hb.origin)))
	var held := []
	for att: BoneAttachment3D in seat.find_children("*", "BoneAttachment3D", true, false):
		if att.bone_name.begins_with("hand"):
			for m: GeometryInstance3D in att.find_children("*", "GeometryInstance3D", true, false):
				if m.is_visible_in_tree():
					held.append(String(m.name))
	print(text, " | in hand: ", held if held else "nothing")

extends RefCounted

const Look := preload("res://scripts/look.gd")

## Both points are in the parent's space. Free the returned chair anchor on exit.
static func seat(parent: Node3D, at: Vector3, target: Vector3, who: int, guest_gear := {}) -> Node3D:
	var chair := PlayerSeat.new()
	chair.position = at
	var toward := target - at
	chair.rotation.y = atan2(-toward.x, -toward.z)
	chair.process_priority = 90
	parent.add_child(chair)
	if who == 2 and guest_gear:
		var eq: Dictionary = Items.STARTING.duplicate()
		for slot in eq:
			var item = guest_gear.get(slot)
			if item is String and item.length()<=64 and (item=="" or (Items.exists(item) and Items.slot_of(item)==slot)):
				eq[slot] = item
		var cfg := Items.hero_look(eq,{})
		cfg["eq"] = eq
		chair.figure = FighterVisual.add_player(chair)
		chair.figure.configure(cfg)
	elif who == 0:
		chair.figure = FighterVisual.make_hero()
		FighterVisual.add_hero(chair, chair.figure)
	else:
		var i := clampi(who - 1, 0, 2)
		var colors := [Color(0.5, 0.42, 0.34), Color(0.36, 0.4, 0.5), Color(0.45, 0.5, 0.36)]
		var outfit := {"style": "duelist", "scale": 0.92, "body": colors[i],
			"accent": Color(0.55, 0.3, 0.2), "over": {"plume": false, "half_cape": false}}
		chair.figure = FighterVisual.add_foe(chair, "npc_villager%d" % i, Look.npc(outfit, "villager", i))
	chair.figure.position.y = -0.37
	if chair.is_inside_tree():
		chair.refresh()
	return chair


class PlayerSeat extends Node3D:
	var figure: FighterVisual
	var legs: Array = []
	var next_scan := 0.0

	# A streamed body may replace the original skeleton and reparent equipment.
	func refresh() -> void:
		legs.clear()
		for child in figure.find_children("*", "BoneAttachment3D", true, false):
			var att := child as BoneAttachment3D
			if att.bone_name in ["hand.r", "hand.l", "handslot.r", "handslot.l"]:
				att.hide()
		for child in figure.find_children("*", "Skeleton3D", true, false):
			var sk := child as Skeleton3D
			var hip := sk.find_bone("hips")
			if hip < 0 or not sk.is_visible_in_tree():
				continue
			var local := global_transform.affine_inverse() * sk.global_transform
			var h := (local * sk.get_bone_global_rest(hip).origin).y
			figure.position.y += 0.56 - h
			for suffix in [".l", ".r"]:
				var thigh := sk.find_bone("upperleg" + suffix)
				var calf := sk.find_bone("lowerleg" + suffix)
				if thigh < 0 or calf < 0:
					continue
				var axis := sk.get_bone_rest(calf).origin.normalized()
				if axis.length_squared() < 0.9:
					continue
				legs.append([sk, thigh, calf, axis])

	# The rig advances idle first. Aim both leg segments from rest each frame
	# so the pose cannot accumulate if a clip omits a leg track.
	func _process(delta: float) -> void:
		if not is_instance_valid(figure):
			return
		next_scan -= delta
		if next_scan <= 0.0:
			refresh()
			next_scan = 0.35
		for pair in legs:
			if not is_instance_valid(pair[0]):
				continue
			var sk: Skeleton3D = pair[0]
			var to_rig := sk.global_basis.inverse() * global_basis
			_aim(sk, pair[1], pair[3], to_rig * Vector3(0, -0.10, -1))
			_aim(sk, pair[2], pair[3], to_rig * Vector3(0, -1, -0.12))

	func _aim(sk: Skeleton3D, bone: int, axis: Vector3, direction: Vector3) -> void:
		var base := sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis
		var goal := (base.inverse() * direction).normalized()
		var rest := sk.get_bone_rest(bone).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(bone, Quaternion(rest * axis, goal) * rest)

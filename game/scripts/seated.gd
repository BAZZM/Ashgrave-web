extends RefCounted

const Look := preload("res://scripts/look.gd")

## Both points are in the parent's space. Free the returned chair anchor on exit.
static func seat(parent: Node3D, at: Vector3, target: Vector3, who: int, guest_gear := {}) -> Node3D:
	var chair := PlayerSeat.new()
	chair.position = at
	chair.lean = [9.0, 13.0, 6.0, 11.0][who]
	chair.rest_at = [Vector3(0.20,0.774,-0.41),Vector3(0.15,0.775,-0.49),Vector3(0.25,0.775,-0.38),Vector3(0.18,0.775,-0.46)][who]
	chair.gaze.x = [0.0,0.5,-0.18,-0.48][who]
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
	var lean := 9.0  # degrees the back bends towards the table
	const PALM := 0.04  # a wrist's height over what its hand lies on
	var figure: FighterVisual
	var legs: Array = []
	var bodies: Array = []  # [skeleton, bone name -> index] of what sits here
	var rest_at := Vector3(0.2, 0.774, -0.41)  # what one wrist lies over (the other's mirrored), in this chair's space
	var gaze := Vector3(0, 0.95, -1.6)  # what they look at, in the same space
	var next_scan := 0.0

	# A streamed body may replace the original skeleton and reparent equipment.
	func refresh() -> void:
		legs.clear()
		bodies.clear()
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
			var bones := {}
			for bone: String in ["hips", "spine", "chest", "head", "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "upperarm.r", "lowerarm.r", "wrist.r", "hand.r"]:
				bones[bone] = sk.find_bone(bone)
			if not bones.values().has(-1):
				bodies.append([sk, bones])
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
		for body in bodies:  # square to the table before anything is aimed from them
			if is_instance_valid(body[0]):
				body[0].set_bone_pose_rotation(body[1].hips, body[0].get_bone_rest(body[1].hips).basis.get_rotation_quaternion())
		for pair in legs:
			if not is_instance_valid(pair[0]):
				continue
			var sk: Skeleton3D = pair[0]
			var to_rig := sk.global_basis.inverse() * global_basis
			_aim(sk, pair[1], pair[3], to_rig * Vector3(0, -0.10, -1))
			_aim(sk, pair[2], pair[3], to_rig * Vector3(0, -1, -0.12))
		for body in bodies:
			if is_instance_valid(body[0]):
				_lean_in(body[0], body[1])

	# Back bent, eyes on the table, forearms on its edge. All from the bones' rests, as the legs are: the idle clip is a
	# fighter's stance, turned to one side, so the hips and chest are squared and the chest breathes by itself.
	func _lean_in(sk: Skeleton3D, bones: Dictionary) -> void:
		var here := global_transform.affine_inverse() * sk.global_transform
		var to_rig := here.basis.inverse()
		var side := (sk.get_bone_global_pose(sk.get_bone_parent(bones.spine)).basis.inverse() * (to_rig * Vector3.LEFT)).normalized()
		sk.set_bone_pose_rotation(bones.spine, Quaternion(side, deg_to_rad(lean)) * sk.get_bone_rest(bones.spine).basis.get_rotation_quaternion())
		var breath := sin(Time.get_ticks_msec() * 0.0016 + position.x * 2.0 + position.z)
		sk.set_bone_pose_rotation(bones.chest, Quaternion(side, deg_to_rad(breath)) * sk.get_bone_rest(bones.chest).basis.get_rotation_quaternion())
		for s: String in [".l", ".r"]:
			var ua: int = bones["upperarm" + s]
			var la: int = bones["lowerarm" + s]
			var shoulder := here * sk.get_bone_global_pose(ua).origin
			var out := 1.0 if shoulder.x > 0.0 else -1.0
			var wrist := Vector3(rest_at.x * out, rest_at.y + PALM, rest_at.z + out * gaze.x * 0.11)
			var to_elbow := sk.get_bone_rest(la).origin
			var to_wrist := sk.get_bone_rest(bones["wrist" + s]).origin
			var one := (here.basis * sk.get_bone_global_pose(ua).basis * to_elbow).length()
			var two := (here.basis * sk.get_bone_global_pose(la).basis * to_wrist).length()
			var way := wrist - shoulder
			var far := clampf(way.length(), absf(one - two) + 0.01, one + two - 0.01)
			way = way.normalized()
			var along := (one * one - two * two + far * far) / (2.0 * far)
			var pole := Vector3(out * 0.8, -1.0, 0.25)  # the way an elbow points: down and a little out
			pole = (pole - way * pole.dot(way)).normalized()
			var elbow := shoulder + way * along + pole * sqrt(maxf(one * one - along * along, 0.0))
			_aim(sk, ua, to_elbow.normalized(), to_rig * (elbow - shoulder))
			_aim(sk, la, to_wrist.normalized(), to_rig * (shoulder + way * far - elbow))
			_aim(sk, bones["wrist" + s], sk.get_bone_rest(bones["hand" + s]).origin.normalized(), to_rig * Vector3(out * -0.45, -0.06, -1))
		var neck := sk.get_bone_global_pose(sk.get_bone_parent(bones.head)).basis
		var level := sk.get_bone_global_rest(bones.head).basis
		var goal := Basis.looking_at(to_rig * (gaze - here * sk.get_bone_global_pose(bones.head).origin), to_rig * Vector3.UP, true) * level
		sk.set_bone_pose_rotation(bones.head, (neck.inverse() * goal).get_rotation_quaternion())

	func _aim(sk: Skeleton3D, bone: int, axis: Vector3, direction: Vector3) -> void:
		var base := sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis
		var goal := (base.inverse() * direction).normalized()
		var rest := sk.get_bone_rest(bone).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(bone, Quaternion(rest * axis, goal) * rest)

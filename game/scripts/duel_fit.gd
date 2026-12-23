extends RefCounted
## The duel camera's fit (owner: the opponent is always fully visible). The foe is measured once it is dressed, feet to
## the top of its head and headgear, and every shot that would put that top behind the HUD's name panel, or the feet off
## the screen, is stood back and tilted up until it does not. A foe of ordinary height already fits: its shots are as
## they were. Plain maths on the shot (place, aim, vertical fov); the real camera is not moved to try one.

const Look := preload("res://scripts/look.gd")
const Stage := preload("res://scripts/duel_stage.gd")

## Clear screen between the panel and the foe's top, as a share of the screen's height.
const MARGIN := 0.03
## The lowest the feet may be drawn (share of the screen's height, from the top).
const FEET := 0.99
## One unit of `cam_tall`: the fight camera moves this far back and up, its aim this far up.
const BACK := Vector3(0.0, 0.35, 1.3)
const UP := Vector3(0.0, 0.45, 0.0)
const REACH := 20.0


## How high the top of the foe's head or headgear stands above its feet, in the duel's units; 0 when there is nothing to
## measure. Weapons and what the hands hold are not counted. The figure is taken standing straight (its rest shape), so
## the answer does not change with the pose it happens to be in.
static func height(foe: Node3D) -> float:
	var top := -INF
	var mj: Variant = foe.get(&"_mj")
	if mj != null and is_instance_valid(mj) and mj.get(&"_taken"):
		# The modular figure (mj_figure.gd): one skinned mesh on a skeleton whose bones are turned, never scaled.
		var sk: Skeleton3D = mj.get(&"_msk")
		for m in sk.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh != null and mi.visible and mi.skin != null:
				top = maxf(top, (sk.global_transform * mi.get_aabb()).end.y)
	elif foe.get(&"_sk") != null:
		top = _rig_top(foe)
	else:
		# The classic look's primitive figure.
		var held: Array = [foe.get(&"_sword"), foe.get(&"_shield"), foe.get(&"_off")]
		for m in foe.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.visible and not held.any(func(h: Variant) -> bool: return h != null and (h == mi or (h as Node).is_ancestor_of(mi))):
				top = maxf(top, (mi.global_transform * mi.get_aabb()).end.y)
	return maxf(top - foe.global_position.y, 0.0) if top > -INF else 0.0


## The KayKit figure (rig_visual.gd). A skinned mesh's box ignores bone scales (rig.json `shape`, `head`), so its top is
## carried on the head bone, as is the gear hung on the other bones: each from its bone's rest place with those scales.
static func _rig_top(foe: Node3D) -> float:
	var sk: Skeleton3D = foe.get(&"_sk")
	var head := sk.find_bone("head")
	var top := -INF
	var carried := sk.global_transform * _standing(sk, head) * sk.get_bone_global_rest(head).affine_inverse()
	for m in sk.get_children():
		if m is MeshInstance3D and (m as MeshInstance3D).mesh != null:
			top = maxf(top, (carried * (m as MeshInstance3D).get_aabb()).end.y)
	for a in sk.get_children():
		var att := a as BoneAttachment3D
		if att == null or att.bone_name.begins_with("hand"):
			continue
		var at := sk.global_transform * _standing(sk, sk.find_bone(att.bone_name))
		for g in att.find_children("*", "MeshInstance3D", true, false):
			var xf := Transform3D.IDENTITY
			var n: Node = g
			while n != att:
				xf = (n as Node3D).transform * xf
				n = n.get_parent()
			top = maxf(top, (at * xf * (g as MeshInstance3D).get_aabb()).end.y)
	return top


## A bone's place in the rest pose with the pose's bone scales (skeleton space).
static func _standing(sk: Skeleton3D, bone: int) -> Transform3D:
	var t := Transform3D.IDENTITY
	while bone >= 0:
		var r := sk.get_bone_rest(bone)
		t = Transform3D(r.basis.orthonormalized().scaled_local(sk.get_bone_pose_scale(bone)), r.origin) * t
		bone = sk.get_bone_parent(bone)
	return t


## Where the foe's feet are when it stands before the hero (duel space).
static func feet(d: Duel) -> Vector3:
	if d.host == null:
		return d.enemy.position
	var p := Stage.FOE_STAND
	p.y = d.stage._ground(d.to_global(p)) - d.global_position.y
	return p


## Where `p` is drawn by a camera at `pos` looking at `look`: the share of the screen's height from the top.
static func frac(pos: Vector3, look: Vector3, fov: float, p: Vector3) -> float:
	var v := Basis.looking_at(look - pos, Vector3.UP).inverse() * (p - pos)
	if v.z > -0.1:
		return -1.0  # beside or behind the camera
	return 0.5 + v.y / v.z / (2.0 * tan(deg_to_rad(fov) * 0.5))


## The share of the screen's height the foe's top must stay under: the name panel, or with no HUD (the finishing shots)
## the cinematic bar, and the margin.
static func limit(d: Duel, hud := true) -> float:
	var h := d.get_viewport().get_visible_rect().size.y
	var cover := Hud.panel_bottom() if hud else h * 0.1
	return cover / h + MARGIN


## The least distance back (0 when the shot already holds the whole foe) at which `shot.call(s)`, [place, aim], does.
static func _solve(d: Duel, foot: Vector3, fov: float, shot: Callable, hud := true) -> float:
	if d.foe_height <= 0.0:
		return 0.0
	var seen := Look.fov(fov, d.get_viewport().get_visible_rect().size)
	var head := foot + Vector3(0.0, d.foe_height, 0.0)
	var lim := limit(d, hud)
	var fits := func(s: float) -> bool:
		var at: Array = shot.call(s)
		return frac(at[0], at[1], seen, head) >= lim and frac(at[0], at[1], seen, foot) <= FEET
	if fits.call(0.0):
		return 0.0
	var lo := 0.0
	var hi := REACH
	for i in 24:
		var mid := (lo + hi) * 0.5
		if fits.call(mid):
			hi = mid
		else:
			lo = mid
	return hi


## Where the foe's head bone is now (world), or null when its figure has none to ask.
static func head(foe: Node3D) -> Variant:
	var mj: Variant = foe.get(&"_mj")
	var sk: Skeleton3D = mj.get(&"_msk") if mj != null and is_instance_valid(mj) and mj.get(&"_taken") else foe.get(&"_sk")
	if sk == null or not is_instance_valid(sk):
		return null
	var b := sk.find_bone("head")
	return sk.global_transform * sk.get_bone_global_pose(b).origin if b >= 0 else null


## How much further back than its place the fight camera must stand, FOLLOW_MOST at most, to hold the foe's head where
## it is this moment: a leaping slam carries a boss well above the height he stands at, and toward the camera.
const FOLLOW_MOST := 5.0
static func follow(d: Duel) -> float:
	var h: Variant = head(d.enemy)
	if h == null or d.foe_height <= 0.0:
		return 0.0
	var top: Vector3 = d.to_local(h) + Vector3(0.0, d.foe_crown, 0.0)
	var seen := Look.fov(55.0, d.get_viewport().get_visible_rect().size)
	var lim := limit(d)
	var fits := func(s: float) -> bool:
		return frac(d.cam_home() + BACK * s, d.cam_look() + UP * s, seen, top) >= lim
	if fits.call(0.0):
		return 0.0
	var lo := 0.0
	var hi := FOLLOW_MOST
	for i in 12:
		var mid := (lo + hi) * 0.5
		if fits.call(mid):
			hi = mid
		else:
			lo = mid
	return hi


## `cam_tall` for the fight camera.
static func home(d: Duel) -> float:
	return _solve(d, feet(d), 55.0, func(k: float) -> Array: return [Duel.CAM_POS + BACK * k, Duel.CAM_LOOK + UP * k])


## A closer shot (lock, push-in, finisher) moved back and up as far as the foe, where it now stands, needs: [place, aim].
static func shot(d: Duel, pos: Vector3, look: Vector3, fov: float) -> Array:
	var away := Vector3(pos.x - look.x, 0.0, pos.z - look.z).normalized()
	var at := func(s: float) -> Array: return [pos + away * s + Vector3(0.0, 0.27 * s, 0.0), look + Vector3(0.0, 0.35 * s, 0.0)]
	return at.call(_solve(d, d.enemy.position, fov, at, d.cinematic < 0.5))


## The narrowest fov a punch of the camera may zoom to, where it now stands, without losing the foe's top.
static func least_fov(d: Duel) -> float:
	var v := d.cam.global_transform.affine_inverse() * d.to_global(d.enemy.position + Vector3(0.0, d.foe_height, 0.0))
	var room := 1.0 - 2.0 * limit(d, d.cinematic < 0.5)
	if v.z > -0.1 or v.y <= 0.0 or room <= 0.0:
		return 0.0
	return rad_to_deg(2.0 * atan(v.y / -v.z / room))

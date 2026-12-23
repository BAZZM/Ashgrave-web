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

## A group (docs/GROUP_FIGHTS.md): the fight camera's own place and aim lean this far toward these as the party needs it
## (`cam_pan`, 0 to 1), over the hero's right shoulder, so that everyone standing shows side by side; duel_stage.gd SEATS.
const CROWD_POS := Vector3(0.95, 2.35, 4.4)
const CROWD_LOOK := Vector3(0.75, 2.35, -0.8)
## How far aside the camera steps, in this order, when scenery spoils the straight shot.
const ASIDE := [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, 3.0]
## Half a figure's width, arms and weapon at rest, for one unit of its height.
const HALF := 0.21
## Nobody is drawn nearer the screen's left and right edges than this (share of its width).
const EDGE := 0.012
## The hero in the fight camera: height and half width.
const HERO := Vector2(3.0, 0.6)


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
	var cover := (Hud.strip_rect(Vector2.ZERO).end.y if crowd(d) else Hud.panel_bottom()) if hud else h * 0.1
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


## The fight has flanks standing beside the mark.
static func crowd(d: Duel) -> bool:
	return d.group != null and not d.others.is_empty()


## The group's fight camera at `k` (cam_tall), `pan` (cam_pan) and `side` (cam_side, how far it steps aside): [place, aim].
static func home_shot(k: float, pan: float, side := 0.0) -> Array:
	return [Duel.CAM_POS.lerp(CROWD_POS, pan) + BACK * k + Vector3(side, 0.0, 0.0), Duel.CAM_LOOK.lerp(CROWD_LOOK, pan) + UP * k]


## Everyone standing, in the duel's space, each at its seat (not where it is walking): [feet, height].
static func standing(d: Duel) -> Array:
	var out: Array = [[feet(d), d.foe_height]]
	for o in d.others:
		if is_instance_valid(o.node) and o.has("at"):
			var at: Vector3 = o.at
			at.y = d.stage._ground(d.to_global(at)) - d.global_position.y if d.host != null else (o.node as Node3D).position.y
			out.append([at, height(o.node)])
	return out


## What a camera sees of a standing figure: its box on the screen as shares of it; no area when it is beside the camera.
static func frame(pos: Vector3, look: Vector3, fov: float, aspect: float, foot: Vector3, tall: float, half: float) -> Rect2:
	var inv := Basis.looking_at(look - pos, Vector3.UP).inverse()
	var t := 2.0 * tan(deg_to_rad(fov) * 0.5)
	var box := Rect2()
	for i in 4:
		var v := inv * (foot + Vector3(0.0, tall if i > 1 else 0.0, 0.0) - pos)
		if v.z > -0.5:
			return Rect2()
		var p := Vector2(0.5 - (v.x + (half if i % 2 == 0 else -half)) / v.z / (t * aspect), 0.5 + v.y / v.z / t)
		box = Rect2(p, Vector2.ZERO) if i == 0 else box.expand(p)
	return box


## The scenery near a group fight that a camera must not have before it: [centre (duel space), radius, height] uprights.
## The host says (a host of its own kind can answer `sight_blocks(at)` with [world place, radius, height] rows): the
## arena's ring, the tower's columns, the land's trees, rocks and houses, whose heights are guessed by their girth.
static func blocks(d: Duel) -> Array:
	var rows: Array = []
	var at := d.global_position
	if d.host == null:
		var arena := d.get_node_or_null("Arena")
		if arena != null:
			rows = arena.get(&"ring")
	elif d.host.has_method("sight_blocks"):
		rows = d.host.sight_blocks(at)
	var out: Array = []
	for r in rows:
		var p := d.to_local(r[0])
		if Vector2(p.x, p.z).length() < 18.0:
			out.append([p, float(r[1]), float(r[2])])
	return out


## Nothing stands between a camera at `pos` and `to` (duel space): no upright of `rows`, no wall (a host that knows its
## rooms, `_inside`), no rise of the ground.
static func sees(d: Duel, rows: Array, pos: Vector3, to: Vector3) -> bool:
	var a := Vector2(pos.x, pos.z)
	var line := Vector2(to.x, to.z) - a
	var l2 := maxf(line.length_squared(), 0.01)
	for r in rows:
		var c := Vector2(r[0].x, r[0].z)
		var t := clampf((c - a).dot(line) / l2, 0.0, 1.0)
		if (a + line * t).distance_to(c) < float(r[1]) and lerpf(pos.y, to.y, t) < r[0].y + float(r[2]):
			return false
	if d.host != null:
		var walls := d.host.has_method("_inside")
		var wall: float = float(d.host.theme.get("wall", 99.0)) if walls and "theme" in d.host else 99.0
		for i in 7:
			var p := d.to_global(pos.lerp(to, i / 8.0))
			if walls:
				if p.y < wall and not d.host._inside(Vector2(p.x, p.z)):
					return false
			elif p.y < d.stage._ground(p) + 0.25:
				return false
	return true


## The group's fight camera (`cam_tall`, `cam_pan`, `cam_side`): the nearest from which every foe standing is whole on the
## screen under the beat strip, none is behind the hero and no scenery is before anyone; of those the one that leans
## least. When a pillar, a tree or a wall is in the way it steps aside; where even that does not help (a tight hall) it
## takes the shot that shows the most of them, then the nearest.
static func group_home(d: Duel) -> Vector3:
	var view := d.get_viewport().get_visible_rect().size
	var seen := Look.fov(55.0, view)
	var aspect := view.x / view.y
	var all := standing(d)
	var lim := limit(d)
	# Does the shot hold everyone? `apart`: nobody behind the hero either.
	var holds := func(at: Array, apart: bool) -> bool:
		var hero := frame(at[0], at[1], seen, aspect, Stage.PLAYER_STAND, HERO.x, HERO.y)
		for f in all:
			var b := frame(at[0], at[1], seen, aspect, f[0], f[1], f[1] * HALF)
			if b.size.y <= 0.0 or b.position.y < lim or b.end.y > FEET or b.position.x < EDGE or b.end.x > 1.0 - EDGE \
					or (apart and hero.end.x - b.position.x > 0.15 * b.size.x):
				return false
		return true
	var rows := blocks(d)
	# How many of the fighters (the hero too) the scenery hides, wholly or in part, from `pos`.
	var hidden := func(pos: Vector3) -> int:
		var n := 0
		for f in all + [[Stage.PLAYER_STAND, HERO.x]]:
			if not sees(d, rows, pos, f[0] + Vector3(0.0, float(f[1]) * 0.25, 0.0)) or not sees(d, rows, pos, f[0] + Vector3(0.0, float(f[1]) * 0.8, 0.0)):
				n += 1
		return n
	# From near to far: further back the hero and a foe beside the mark draw together again, so a search by halves would
	# miss. A window too narrow for both keeps everyone whole and lets the hero stand before someone.
	var best := Vector3(REACH, 0.0, 0.0)
	var least := 99
	for apart in [true, false]:
		var k := 0.0
		while k <= (6.0 if apart else REACH) and least == 99:
			for i in 6:
				var at := home_shot(k, i / 5.0)
				if holds.call(at, apart):
					least = hidden.call(at[0])
					best = Vector3(k, i / 5.0, 0.0)
					break
			k += 0.1 if k < 3.0 else 0.4
	if least == 0 or least == 99:
		return best
	# Something is in the way: the nearest clear shot from aside, not much further off.
	var far := best.x + 2.0
	for apart in [true, false]:
		var k := 0.0
		while k <= far:
			for side in ASIDE:
				for pan in [0.0, 0.4, 0.8]:
					var at := home_shot(k, pan, side)
					if holds.call(at, apart):
						var n: int = hidden.call(at[0])
						if n < least:
							least = n
							best = Vector3(k, pan, side)
						if n == 0:
							return best
						break
			k += 0.3
	return best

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


## The narrowest fov a punch of the camera may zoom to, where it now stands, without losing the foe's top (in a group,
## anyone's top or side).
static func least_fov(d: Duel) -> float:
	var inv := d.cam.global_transform.affine_inverse()
	var room := 1.0 - 2.0 * limit(d, d.cinematic < 0.5)
	if room <= 0.0:
		return 0.0
	var most := 0.0
	for f in (standing(d) if crowd(d) else [[d.enemy.position, d.foe_height]]):
		var v: Vector3 = inv * d.to_global(f[0] + Vector3(0.0, f[1], 0.0))
		if v.z > -0.1:
			if not crowd(d):
				return 0.0
			continue
		if v.y > 0.0:
			most = maxf(most, v.y / -v.z / room)
		if crowd(d):
			var view := d.get_viewport().get_visible_rect().size
			most = maxf(most, (absf(v.x) + float(f[1]) * HALF) / -v.z / (view.x / view.y))
	return rad_to_deg(2.0 * atan(most))

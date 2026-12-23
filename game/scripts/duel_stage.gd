extends Node

const Tune := preload("res://scripts/combat_tune.gd")

var d: Duel


func _init(owner_duel: Duel) -> void:
	d = owner_duel


func _ground(world_pos: Vector3) -> float:
	if d.host != null and d.host.has_method("ground_y"):
		return d.host.ground_y(world_pos)
	return d.global_position.y


## Where the hero and the foe stand in the duel's frame, and how far a sidestep
## (duel.gd input_dodge) carries the hero along that frame's x.
const PLAYER_STAND := Vector3(-1.2, 0, 2.0)
const FOE_STAND := Vector3(0, 0, -0.75)
const DODGE_REACH := 1.0


func _place_in_world() -> void:
	var xf := frame_for(d.host, d.player.global_position, d.enemy.global_position, d.foes.size() > 1)
	xf.origin.y = _ground(xf.origin)
	d.global_transform = xf
	for f in [d.player, d.enemy]:
		_adopt(f)
	_stand(d.player, PLAYER_STAND, 0.0)
	_stand(d.enemy, FOE_STAND, PI)


## The duel's frame (y 0): the midpoint of hero and foe, facing the foe. In the tower (a
## host with _walkable) it is slid and, if that is not enough, turned (both fighters are
## stood afresh, so only the facing changes), the least that works, until the hero's stand
## point, both sidestep ends and the foe's stand point are walkable, so no fighter is drawn
## in a wall. The camera rides in this frame, so its framing is unchanged. On the open land
## `_clearing` does the same for what would hide a fighter; standalone duels (no host) are not moved.
## `party`: a fight with flanks may be turned right round, since the camera behind the hero must stand in the room (a wall
## before it would hide everyone) and the flanks' seats should be on its floor.
static func frame_for(host: Node, hp: Vector3, ep: Vector3, party := false) -> Transform3D:
	var dir := ep - hp
	dir.y = 0
	dir = dir.normalized() if dir.length() > 0.1 else Vector3.FORWARD
	var mid := hp.lerp(ep, 0.5)
	mid.y = 0.0
	var xf := Transform3D(Basis.looking_at(dir, Vector3.UP), mid)
	if host == null or not host.has_method("_walkable"):
		return _clearing(host, xf, party) if host != null and host.has_method("sight_blocks") else xf
	if host.has_method("duel_frame"):
		# A hall's beam (dungeon.gd): both fighters are stood along it.
		var own: Variant = host.duel_frame(hp, ep)
		if own is Transform3D:
			return own
	var best := xf
	var best_cost := INF
	var turns := [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6]
	if party:
		turns += [7, -7, 8, -8, 9, -9, 10, -10, 11, -11, 12]
	for ir in turns:
		var turn := deg_to_rad(15.0 * ir)
		if absf(turn) * 2.0 >= best_cost:
			continue
		var turned := Transform3D(Basis(Vector3.UP, turn) * xf.basis, mid)
		for ix in range(-10, 11):
			for iz in range(-3, 4):
				var shift := Vector3(ix * 0.25, 0, iz * 0.5)
				var cost := shift.length() + absf(turn) * 2.0
				if cost >= best_cost:
					continue
				var t := turned.translated_local(shift)
				var ok := true
				for p in [PLAYER_STAND, PLAYER_STAND + Vector3(DODGE_REACH, 0, 0), PLAYER_STAND - Vector3(DODGE_REACH, 0, 0), FOE_STAND]:
					if not host._walkable(t * p):
						ok = false
						break
				if ok and party:
					cost += _party_cost(host, t)
				if ok and cost < best_cost:
					best = t
					best_cost = cost
	return best


## The open land's frame: turned and moved the least that puts the camera, every stand point and the lines between them
## clear of trees and rocks (overworld.gd sight_blocks), houses, ledges and the town wall (overworld_terrain.gd hides). A
## clear place keeps its frame. This is the one rule for the land's own scenery, which is drawn in pieces too large to hide
## one by one; what a player built gives way instead (overworld_build.gd clear_fight).
static func _clearing(host: Node, xf: Transform3D, party: bool) -> Transform3D:
	var rows: Array = host.sight_blocks(xf.origin)
	var land: Variant = host.get("terrain")
	var solids: Array = [] if land == null else land.solids_round(xf.origin, 14.0)
	var stands: Array = [PLAYER_STAND, FOE_STAND]
	stands.append_array([SEATS.fr, SEATS.br, SEATS.bo] if party else [PLAYER_STAND + Vector3(DODGE_REACH, 0, 0), PLAYER_STAND - Vector3(DODGE_REACH, 0, 0)])
	var best := xf
	var best_cost := INF
	for ir in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]:
		var turned := Transform3D(Basis(Vector3.UP, deg_to_rad(30.0 * ir)) * xf.basis, xf.origin)
		for ix in [0, 1, -1, 2, -2, 3, -3]:
			for iz in [0, 1, -1, 2, -2, 3, -3]:
				var cost: float = 0.5 * absf(ir) + Vector2(ix, iz).length()
				if cost >= best_cost:
					continue
				var t := turned.translated_local(Vector3(ix, 0, iz))
				var cam := t * Vector3(0.9, 0, 4.9)
				var from := Vector2(cam.x, cam.z)
				for p in stands:
					var w: Vector3 = t * (p as Vector3)
					var to := Vector2(w.x, w.z)
					var line := to - from
					for r in rows:
						var c := Vector2(r[0].x, r[0].z)
						var u := clampf((c - from).dot(line) / line.length_squared(), 0.0, 1.0)
						# A lone foe is seen under a tree's crown: only its trunk counts. For a group, whose camera rides higher, all of it.
						if (from + line * u).distance_to(c) < (float(r[1]) + 0.15 if party or r.size() < 4 else float(r[3]) + 0.35):
							cost += 2.0
					if land != null:
						if land.hides(solids, cam, w):
							cost += 6.0
						if land._blocked(w):
							cost += 8.0
					if cost >= best_cost:
						break
				if cost < best_cost:
					best = t
					best_cost = cost
	return best


## What a frame costs a fight with flanks: a camera out of the room is worth any turn, a seat off the floor a small one.
static func _party_cost(host: Node, t: Transform3D) -> float:
	var c := 0.0
	for z in [4.4, 5.6]:
		if not host._walkable(t * Vector3(0.8, 0, z)):
			c += 5.0
	for k in ["fl", "fr", "br"]:
		if not host._walkable(t * (SEATS[k] as Vector3)):
			c += 0.4
	return c


func _adopt(f: Node3D) -> void:
	if f.get_parent() != d:
		f.set_meta("duel_parent", f.get_parent())
		f.reparent(d)


func _stand(f: Node3D, local: Vector3, yaw: float, glide := 0.0) -> Tween:
	if f == d.enemy:
		d.fx._recoil_cancel()
	var world := d.to_global(local)
	local.y = _ground(world) - d.global_position.y
	if glide > 0.0:
		var tw := d.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(f, "position", local, glide)
		tw.tween_property(f, "rotation:y", yaw, glide)
		return tw
	f.position = local
	f.rotation = Vector3(0, yaw, 0)
	return null


## The seats of the foes beside the mark (docs/GROUP_FIGHTS.md, "Staging and camera"), in the duel's frame. The front line
## (blades) stands either side of the mark, a third blade outside the right one; the back line (bow, chant, seals) stands
## behind and wider. They were searched for together with duel_fit.gd's CROWD_POS so that from there no figure covers
## another and the hero, who fills the left of the picture, covers none.
const SEATS := {"fl": Vector3(-1.75, 0, -1.15), "fr": Vector3(2.35, 0, -0.75), "fo": Vector3(4.4, 0, -0.9),
	"bl": Vector3(-1.95, 0, -2.4), "br": Vector3(3.1, 0, -2.4), "bo": Vector3(5.0, 0, -2.3)}
const BACK_LINE := ["archer", "healer", "hexer"]
const SETTLE := 0.6


## Which seat each flank takes: a front line of blades by the side they are on, then the back line in what is left. A foe
## keeps its seat while it may, so that a fall or a switch moves as few as it can.
func _places() -> Dictionary:
	var front: Array = []
	var rear: Array = []
	for o in d.others:
		(rear if str(o.get("role", "")) in BACK_LINE else front).append(o)
	var out := {}
	for o in front:
		var own: String = o.get("seat", "")
		if own in ["fl", "fr", "fo"] and not out.has(own):
			out[own] = o
	for o in front:
		if out.values().any(func(x): return is_same(x, o)):
			continue
		# One blade before a back line takes the left, so that the back line has the right to itself.
		# A big one beside a big mark takes the right, where there is room for both.
		var left: bool = (float(o.side) < 0.0 or (front.size() == 1 and not rear.is_empty())) and _crush(o, "fl") <= 0.3
		var by: Array = ["fl", "fr", "fo"] if left else ["fr", "fl", "fo"]
		for k in by:
			if not out.has(k):
				out[k] = o
				break
	# Nobody stands outside an empty right seat.
	if out.has("fo") and not out.has("fr"):
		out["fr"] = out.fo
		out.erase("fo")
	# The best seats of the back line first: between the hero and the mark it is half hidden by the mark's arms.
	var free: Array = ["bo"] if out.has("fr") else ["br", "bo"]
	if not out.has("fl"):
		free.append("bl")
	# The healer goes furthest from the hero, so it is placed first when there is no seat to keep.
	rear.sort_custom(func(x, y): return x.role == "healer" and y.role != "healer")
	for o in rear:
		if o.get("seat", "") in free and not out.has(o.seat):
			out[o.seat] = o
	for o in rear:
		if out.values().any(func(x): return is_same(x, o)):
			continue
		var by := free.slice(0, rear.size())
		if o.role == "healer":
			by.sort_custom(func(x, y): return SEATS[x].x > SEATS[y].x)
		for k in by:
			if not out.has(k):
				out[k] = o
				break
	return out


## How much too near the mark a front seat is for two bodies as broad as these (a figure's looks fill about 0.83 of its
## `scale` to each side).
func _crush(o: Dictionary, seat: String) -> float:
	var broad := float((o.def as EnemyDef).look.get("scale", 1.0)) + float(d.def.look.get("scale", 1.0))
	return maxf(0.83 * broad - absf((SEATS[seat] as Vector3).x), 0.0)


## The place of a seat for this foe: beside a broad mark the front line steps a little further out.
func _seat_at(o: Dictionary, k: String) -> Vector3:
	var at: Vector3 = SEATS[k]
	if k in ["fl", "fr"]:
		at.x += signf(at.x) * minf(_crush(o, k), 0.3)
	return at


## Everyone to their seats. `glide` seconds: those whose seat changed walk there; 0 stands them there at once.
func settle(glide := SETTLE) -> void:
	var places := _places()
	for k in places:
		var o: Dictionary = places[k]
		if o.get("seat", "") == k and not o.get("parted", false):
			continue
		o["seat"] = k
		o["parted"] = false
		o["at"] = _floor_of(_seat_at(o, k), o)
		o.side = signf((o.at as Vector3).x)  # the swipe that parries it goes toward where it stands
		_go(o, o.at, glide)
	if d.group != null:
		d.fit_camera()


## The first seating, once the conductor has said who has which role.
func muster() -> void:
	for o in d.others:
		o["seat"] = ""
	settle(0.0)


## A seat, brought in toward the mark as far as a hall's walls ask (a host with _walkable: the tower, the dungeon); in a
## passage too narrow for that, a place behind the mark that nobody has taken.
const FILE := [Vector3(1.15, 0, -2.3), Vector3(-1.15, 0, -2.5), Vector3(1.0, 0, -4.0), Vector3(-1.0, 0, -4.2)]


func _floor_of(seat: Vector3, me := {}) -> Vector3:
	if d.host == null or not d.host.has_method("_walkable"):
		return seat
	var taken := d.others.filter(func(o): return not is_same(o, me) and o.has("at") and o.get("seat", "") != "").map(func(o): return o.at)
	var free := func(at: Vector3) -> bool:
		return d.host._walkable(d.to_global(at)) and not taken.any(func(x: Vector3): return Vector2(x.x - at.x, x.z - at.z).length() < 1.1)
	for t in [1.0, 0.85, 0.7]:
		var at: Vector3 = FOE_STAND.lerp(seat, t)
		if free.call(at):
			return at
	for at in FILE:
		if free.call(at):
			return at
	return FOE_STAND.lerp(seat, 0.55)


func _go(o: Dictionary, at: Vector3, glide: float) -> void:
	var tw: Tween = o.get("glide")
	if tw != null and tw.is_valid():
		tw.kill()
	# Turned to the hero.
	var to := PLAYER_STAND - at
	o["glide"] = _stand(o.node, at, atan2(to.x, to.z) + PI, glide)


## The finishing shot is taken from the side (duel_fx.gd _finisher_cam): those standing there step back out of it.
func part(side: float) -> void:
	for o in d.others:
		if o.has("at") and signf((o.at as Vector3).x) == side:
			o["parted"] = true
			_go(o, _floor_of((o.at as Vector3) + Vector3(0.9 * side, 0, -2.6), o), 0.35)


func _seat(o: Dictionary, glide := 0.0) -> void:
	_adopt(o.node)
	settle(glide)
	(o.node as FighterVisual).play(&"idle")


func _release() -> void:
	var all: Array = [d.player, d.enemy]
	for o in d.others:
		all.append(o.node)
	for r in d.slain:
		all.append(r.node)
	for f in all:
		if is_instance_valid(f) and f.has_meta("duel_parent") and f.get_parent() == d:
			var parent: Node = f.get_meta("duel_parent")
			if is_instance_valid(parent):
				f.reparent(parent)
			f.remove_meta("duel_parent")


func switch_target(i: int) -> void:
	if i < 0 or i >= d.others.size() or d.result != "" or d.p_state == Duel.PState.DEAD:
		return
	if d.e_state in [Duel.EState.FINISHER, Duel.EState.DEAD, Duel.EState.INTRO]:
		return
	var next: Dictionary = d.others[i]
	if float(next.tell) > 0.0:
		(next.node as FighterVisual).set_tell(Color.BLACK, 0.1)
	var prev: Dictionary = d.group.step_back(float(next.side))
	d.group.faced(next, true)
	d.others[i] = prev
	d.enemy.set_tell(Color.BLACK, 0.1)
	prev["seat"] = ""
	_seat(prev, 0.45)
	_face(next, 0.45)
	d.hud.banner(d.def.display_name, Color(1.0, 0.8, 0.5), 0.9)


func _face(rec: Dictionary, glide: float) -> void:
	if d.group != null and not is_same(d.group.mark, rec):
		d.group.faced(rec)
	d.enemy = rec.node
	d.def = rec.def
	d._enc = rec.enc
	Run.encounter = d._enc
	d.e_hp = rec.get("hp", d.def.max_hp)
	d.e_posture = rec.get("pst", 0.0)
	if d.e_posture >= d.def.break_max:
		d.e_posture = d.def.break_max * float(Tune.B1.exec_miss_posture)
	d.posture.reset_foe()
	d.enraged = rec.get("enr", false)
	d.e_speed = rec.get("spd", d.def.speed)
	d.burn = 0.0
	d.bleed = 0.0
	d.chill = 0.0
	d.hit_combo = 0
	rec["seat"] = ""
	var walk: Tween = rec.get("glide")
	if walk != null and walk.is_valid():
		walk.kill()
	_stand(d.enemy, FOE_STAND, PI, glide)
	if d.group != null:
		settle()
	d.fit_camera(false)
	d.fx._cam_release(glide)
	d.enemy.play(&"idle")
	d.e_state = Duel.EState.IDLE
	d.e_timer = 1.0
	d.face_threat()
	d.open_reason = ""
	d.can_spare = false

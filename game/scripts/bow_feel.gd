extends RefCounted

## How the bow feels in the hand (docs/RANGED.md, "In the hand"): while it is drawn by a player the view comes in over the
## hero's shoulder with the aim in the middle, and the mouse (or the right stick, or the thumb on BOW) looks round with it,
## up and down too. Also the kick of the string, the mark of a hit, the shove a foe takes, and arrows left standing in it.
## overworld_shots.gd (`s`, on the land and under a roof) makes one at the first draw and holds it as `feel`.

const Look := preload("res://scripts/look.gd")

const TURN := 0.0036        # radians a unit of the 720-line screen
const UP := 1.25            # how far up and down the aim goes
const DOWN := -1.15
const LEVEL := -0.03        # where it begins: just under level
const STAY := 0.75          # seconds the view stays at the shoulder after a shot, for the next one
const SHOULDER := Vector3(0.95, 1.85, 3.3)  # right of the hero, up, and behind
const NEAR_CURSOR := 90.0   # a foe this near the cursor as the draw begins is what the view turns to
const MARK := 0.32
const LODGED := 4           # arrows one figure keeps standing in it
const SHOVE := 7.5          # units a second at a full draw, gone in about a fifth of a second
const REEL := 0.45          # seconds a foe stands after a full shot before it comes on

var s: Variant
var pitch := LEVEL
var side := 0.0             # 0 the land's own view, 1 over the shoulder
var stay := 0.0
var yaw := 0.0              # the hero's, turned to the aim while the feet go another way
var kick := 0.0
## The last hit: its age, and "hit", "head" or "kill".
var mark_t := 9.0
var mark := ""

var _caught := false
var _out := 0.0
var _full := false


func _init(shots: Object) -> void:
	s = shots


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _caught:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## The draw begins by a player's hand. With a mouse the view turns to the foe under the cursor, if there is one.
func begin(cursor: Vector2, mouse: bool) -> void:
	var ow: Variant = s.ow
	if side < 0.2:
		pitch = LEVEL
	yaw = ow.hero.rotation.y
	_full = false
	if mouse:
		if side < 0.2 and cursor != Vector2.ZERO:
			_turn_to(cursor)
		_catch(true)
	stay = STAY


func _turn_to(cursor: Vector2) -> void:
	var ow: Variant = s.ow
	var best := NEAR_CURSOR
	for e: Dictionary in ow.ents:
		if not e.type in ["foe", "beast"] or not is_instance_valid(e.node):
			continue
		var at: Vector3 = e.pos + Vector3(0, s._tall(e) * 0.6, 0)
		if ow.cam.is_position_behind(at):
			continue
		var d: float = ow.cam.unproject_position(at).distance_to(cursor)
		if d < best:
			best = d
			var to: Vector3 = at - (ow.hero_pos + Vector3(0, SHOULDER.y, 0))
			var far := Vector2(to.x, to.z).length()
			# (The lens is a shoulder's breadth to the right of the hero.)
			ow.cam_yaw = atan2(-to.x, -to.z) + asin(clampf(SHOULDER.x / maxf(far, 0.1), 0.0, 1.0))
			pitch = clampf(atan2(to.y, far), DOWN, UP)


## The cursor is held while the bow is, so that the mouse can turn all the way round. Where a browser will not have it the
## cursor stays free and its movement still turns the view, with the edge of the screen to turn on by (`tick`).
func _catch(on: bool) -> void:
	if on == _caught or on and s.ow.get("bots") != null:
		return  # (a robot's page has had no click, which a browser asks for before it gives the cursor up)
	_caught = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	var tree := Engine.get_main_loop() as SceneTree
	if on:
		tree.process_frame.connect(_watch)
	elif tree.process_frame.is_connected(_watch):
		tree.process_frame.disconnect(_watch)


## A page, a duel or another window takes the cursor back at once: the land's own frame does not reach us then.
func _watch() -> void:
	if not is_instance_valid(s.ow) or s.ow.duel != null or s.ow.hud.screen != "" or s.ow._leaving or not on():
		_catch(false)


## Whether the view is the bow's just now.
func on() -> bool:
	return s.held >= 0.0 and s._by_hand or stay > 0.0


func look(by: Vector2) -> void:
	var k: float = TURN * s.ow.cam.fov / 60.0
	s.ow.cam_yaw -= by.x * k
	pitch = clampf(pitch - by.y * k, DOWN, UP)


func centre() -> Vector2:
	return s.ow.hud.size * 0.5


## Each frame, after the land has set its own camera.
func tick(delta: float) -> void:
	var ow: Variant = s.ow
	var drawing: bool = s.held >= 0.0 and s._by_hand
	mark_t += delta
	kick = move_toward(kick, 0.0, delta * 5.0)
	stay = STAY if drawing else maxf(stay - delta, 0.0)
	side = move_toward(side, 1.0 if on() else 0.0, delta * (5.5 if on() else 3.0))
	if side <= 0.0:
		return
	if on():
		ow.look_cool = 1.0
		if drawing and not _caught and not Look.touch() and not Look.pad():
			var c := centre()
			var from: Vector2 = (ow.hud.get_viewport().get_mouse_position() - c) / c
			if maxf(absf(from.x), absf(from.y)) > 0.94:
				look(from * 620.0 * delta)
	if drawing and not _full and s.held >= s._stat("draw"):
		_full = true
		s._sound("ui_click", -13.0)
	_camera(delta)


func _camera(delta: float) -> void:
	var ow: Variant = s.ow
	var cam: Camera3D = ow.cam
	var k := smoothstep(0.0, 1.0, side)
	var way := Basis(Vector3.UP, ow.cam_yaw) * Basis(Vector3.RIGHT, pitch + kick * 0.02)
	var head: Vector3 = ow.hero_pos + Vector3(0, SHOULDER.y, 0)
	# Out to the shoulder, then back from it, each as far as nothing is in the way.
	var right := head + way.x * SHOULDER.x
	right = head.lerp(right, _clear(head, right))
	var at := right + way.z * SHOULDER.z
	var clear := _clear(right, at)
	# In at once before a wall, out again gently.
	_out = clear if clear < _out else lerpf(_out, clear, clampf(delta * 6.0, 0.0, 1.0))
	at = right.lerp(at, _out)
	cam.global_transform = cam.global_transform.interpolate_with(Transform3D(way, at), k)


## The share of the way from a to b that is free, with a hand's breadth for the lens.
func _clear(a: Vector3, b: Vector3) -> float:
	var far := a.distance_to(b)
	var near: Array = s._along(a, b)
	var n := ceili((far + 0.3) / 0.15)
	for i in range(1, n + 1):
		var d := (far + 0.3) * i / n
		if s._in(a + (b - a).normalized() * d + Vector3(0, -0.2, 0), near):
			return clampf((d - 0.45) / far, 0.0, 1.0)
	return 1.0


## How much the view closes in: a little as the bow comes up, more as it comes to full draw, and out with the shot.
func narrow(k: float) -> float:
	return 1.0 - side * (0.04 + 0.12 * k * k) + kick * 0.03


func loosed(k: float) -> void:
	kick = k
	stay = STAY


# ---------------------------------------------------------------- where it lands

## A foe (or a beast) is hit: the mark on the aim, a shove along the arrow's way, and the arrow left standing in it.
func hit(e: Dictionary, row: Dictionary, word: String) -> void:
	mark = word
	mark_t = 0.0
	s._sound("block", -7.0, 1.9 if word == "head" else 1.5)
	if word == "kill" or not s.ow.is_land or row.el != "":
		return
	var v: Vector3 = row.v
	var flat := Vector3(v.x, 0, v.z).normalized()
	e.shove = flat * SHOVE * s.strength(float(row.get("k", 1.0)))
	e.rest = maxf(float(e.get("rest", 0.0)), s.ow._t + REEL * s.strength(float(row.get("k", 1.0))))
	var side_: float = flat.dot((e.node as Node3D).global_basis.x)
	e.node.play(&"hit", 1 if side_ > 0.0 else -1, 0.08)


## The shove is spent, by the land's own ground: nobody is pushed into a wall or a camp.
func shoves(delta: float) -> void:
	var ow: Variant = s.ow
	for e: Dictionary in ow.ents:
		if not e.has("shove"):
			continue
		var next: Vector3 = e.pos + e.shove * delta
		if e.node == null or ow.terrain._blocked(next) or ow.clan != null and ow.clan.home(next):
			e.erase("shove")
			continue
		next.y = Land.walk_height(next.x, next.z)
		e.pos = next
		e.node.position = next
		e.shove = (e.shove as Vector3).move_toward(Vector3.ZERO, SHOVE * 5.0 * delta)
		if e.shove == Vector3.ZERO:
			e.erase("shove")


## The arrow stays in whom it hit, on the nearest bone, and moves with it. One of the hero's own comes back (`lodged`).
func lodge(e: Dictionary, row: Dictionary) -> void:
	var v: Node3D = e.node
	if row.kind != "arrow" or not is_instance_valid(v):
		return
	if not row.has("spare"):
		e.lodged = int(e.get("lodged", 0)) + 1
	var sk: Skeleton3D = null
	var had: Array = []
	for n in v.find_children("*", "Skeleton3D", true, false):
		if sk == null and (n as Skeleton3D).find_bone("chest") >= 0:
			sk = n
	if sk == null:
		return
	had = sk.get_children().filter(func(n: Node) -> bool: return n.has_meta("lodged"))
	if had.size() >= LODGED:
		(had[0] as Node).queue_free()
	var p: Vector3 = row.p
	var bone := 0
	var best := INF
	for b in ["chest", "head", "spine", "hips", "upperleg.l", "upperleg.r"]:
		var i := sk.find_bone(b)
		if i < 0:
			continue
		var d := (sk.global_transform * sk.get_bone_global_pose(i)).origin.distance_to(p)
		if d < best:
			best = d
			bone = i
	var hold := BoneAttachment3D.new()
	hold.set_meta("lodged", true)
	sk.add_child(hold)
	hold.bone_name = sk.get_bone_name(bone)
	var pose := sk.global_transform * sk.get_bone_global_pose(bone)
	var way := (row.v as Vector3).normalized()
	# The body is thinner than the space a hit counts in: in to where the shaft meets it, a third of its length deep.
	var in_: float = maxf((Vector3(v.global_position.x, p.y, v.global_position.z) - p).dot(way) - 0.34, 0.0)
	var arrow: MeshInstance3D = s._part(hold, s.model("arrow"), s._baked())
	var up := Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT
	arrow.transform = pose.affine_inverse() * Transform3D(Basis.looking_at(way, up), p + way * in_)


## Whoever carried arrows of the hero's is dead on the land: they lie where it fell.
func spill(e: Dictionary) -> void:
	for i in mini(int(e.get("lodged", 0)), 8):
		var a := i * 2.4
		var p: Vector3 = e.pos + Vector3(cos(a), 0, sin(a)) * (0.5 + 0.12 * i)
		p.y = Land.height(p.x, p.z) + 0.12
		var node := Node3D.new()
		s.ow.add_child(node)
		s._part(node, s.model("arrow"), s._baked())
		node.look_at_from_position(p, p + Vector3(cos(a + 1.3), -0.5, sin(a + 1.3)), Vector3.UP)
		s.keep(node, p, s.STUCK, false)
	e.erase("lodged")


## What a won fight gives back of them.
func returned(ents: Array, won: bool) -> void:
	var n := 0
	for e: Dictionary in ents:
		n += int(e.get("lodged", 0))
		e.erase("lodged")
		if is_instance_valid(e.node):
			for h in (e.node as Node).find_children("*", "BoneAttachment3D", true, false):
				if h.has_meta("lodged"):
					h.queue_free()
	if won and n > 0:
		Run.add_mat("arrow", n)
		Run.xp_log.append("+%d arrows back" % n if n > 1 else "+1 arrow back")


# ---------------------------------------------------------------- the picture

func draw(h: Control) -> void:
	var c := centre()
	if mark_t < MARK:
		var k := mark_t / MARK
		var col: Color = {"hit": s.BONE, "head": s.GOLD, "kill": s.RED}[mark]
		var a := 1.0 - k * k
		var r := lerpf(9.0, 13.0, k) * (1.35 if mark == "kill" else 1.0)
		for i in 4:
			var d := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
			h.draw_line(c + d * r, c + d * (r + 13.0), Color(0, 0, 0, 0.6 * a), 7.0)
			h.draw_line(c + d * r, c + d * (r + 12.0), Color(col, a), 4.0)
	# Arrows that can be picked up: a small light over each, when the hero is near enough to want it.
	for st: Dictionary in s.stuck:
		var p: Vector3 = st.p + Vector3(0, 0.55, 0)
		if st.theirs or p.distance_to(s.ow.hero_pos) > 16.0 or s.ow.cam.is_position_behind(p):
			continue
		var q: Vector2 = s.ow.cam.unproject_position(p)
		h.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -6), q + Vector2(5, 0), q + Vector2(0, 6), q + Vector2(-5, 0)]), Color(s.GOLD, 0.8))

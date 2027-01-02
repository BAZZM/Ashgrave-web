extends RefCounted
## Ropes down (docs/PLAYTHINGS.md): one long slack rope from the top of each of the seven climbs to a little gate with a bed
## of straw on the ground, so that a climb ends in a fast ride. Taken hold of with E at the top (SLIDE), or caught by
## jumping into it from below or beside; the hero hangs from a wooden handle, swings, leans, brakes a little by pulling
## back, and lets go with Jump wherever they like. Nothing goes up a rope. The contract with the land is play.gd's.
##
## A rope is drawn only near the hero (NEAR), as one mesh with its two ends, with the loose straw, the lantern and the handle that waits
## on it. `ow.mover` asks carry() for every slice of a ride. The save's `ropes` holds which have been ridden to the end.
## Where the ends stand was found by the survey in game/scripts/play_ropes_bot.gd (`--play-survey`), which measures each
## line against what is really drawn; run it again after moving one or building beside one.

const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Solids := preload("res://scripts/solids.gd")

## id -> [the climb's middle, its level ground, the post from there (x, height of what it stands on, z), the gate's place
## from there, slack in metres, its name, the safety advice on the board].
const ROPES := {
	"prove": [Land.PROVE, Land.PROVE_Y, Vector3(4.25, 12.4, -10.5), Vector2(22.6, 30.6), 1.95, "The Beginner's Slope", "BEGINNERS: LET GO AT THE BOTTOM. EXPERTS: SAME."],
	"delf": [Land.DELF, Land.DELF_Y, Vector3(31.4, 16.0, 4.0), Vector2(70.4, 26.5), 2.0, "The Quarryman's Dinner Break", "IN HIGH WIND, SHOUT 'WHEE' SO WE KNOW IT IS ON PURPOSE."],
	"canopy": [Land.CANOPY, Land.CANOPY_Y, Vector3(-25.5, 15.4, -8.0), Vector2(3.9, 32.5), 2.25, "The Squirrel's Way Home", "TESTED ON SQUIRRELS. THE SQUIRRELS HAVE ASKED FOR ANOTHER GO."],
	"crown": [Land.CROWN, Land.CROWN_Y, Vector3(-19.6, 17.5, -12.0), Vector2(5.4, 31.3), 2.25, "The King's Fire Escape", "IN CASE OF FIRE USE ROPE. IN CASE OF ROPE FIRE USE STAIRS."],
	"mire": [Land.MIRE, Land.MIRE_Y, Vector3(-22.6, 15.2, 5.0), Vector2(-28.7, -39.6), 2.0, "The Dry Way Out", "KEEP FEET UP OVER THE BOG. IT REMEMBERS FEET."],
	"cinder": [Land.CINDER, Land.CINDER_Y, Vector3(-18.2, 15.4, -9.8), Vector2(11.9, -43.2), 2.0, "The Quick Cool Down", "ROPE IS FLAMEPROOF. ROPE HAS NOT BEEN TOLD WHERE IT IS."],
	"brim": [Land.BRIM, Land.BRIM_Y, Vector3(19.3, 18.0, -26.8), Vector2(24.0, -71.6), 2.0, "The Crow's Shortcut", "MAX LOAD: ONE HERO, OR TWELVE CROWS OF GOOD CHARACTER."],
}

const POST := 3.45       # the rope's height over what the post stands on
const GATE := 3.75       # the rope's height over the ground at the gate
const GATE_HALF := 1.5   # half the gate's width
const HANG := 2.5        # from the rope to the soles
const GRIP := 0.25       # each hand from the middle of the bar
const START := 1.3       # metres along the rope where E takes hold
const STOP := 0.9        # metres short of the gate where the hero is set down
const PUSH := 4.5        # the speed a ride begins with
const PULL := 23.0       # gravity along the rope, units a second squared
const DRAG := 0.0145     # air: speed squared times this is lost each second
const LEAST := 3.0       # never slower than this, so nobody is left hanging
const BRAKE_AT := 7.0    # metres before the end where the straw rope's brake takes hold
const OFF_SPEED := 9.5   # the speed it leaves: a run
const PULL_BACK := 9.0   # what pulling back on the stick takes off, down to EASY
const EASY := 8.0
const SWING := 5.2       # the swing under the rope: its beat (radians a second), what dies of it, what a lean adds
const SWING_DIES := 1.5
const LEAN := 9.0
const LEAN_MAX := 0.62
const STEER := 0.55      # how much of the lean goes into the way the hero flies off
const CATCH := 0.75      # how near the hands must come to the rope to catch it, to the side and up or down
const REACH := 2.35      # the hands over the feet, jumping
const WIDER := 11.0      # degrees added to the view at full speed
const FULL := 20.0
const NEAR := 105.0      # drawn while the hero is this near the rope's middle, gone a bit further off
const FAR := 125.0
const XP := 40
const ALL_XP := 300
const ALL_GOLD := 300
const STRAW := Color("#CDB676")
const STRAW_DARK := Color("#A98E58")
const HEMP := Color("#D9CDB0")
const WOOD := Color("#4A3524")
const LAMP := Color("#F0B24A")

var ow: Overworld
var ents: Array = []
## id -> {"a", "b" (its ends), "dir", "len", "root", "ent", "handle", "at" (where the handle is, metres), "posts" (solids)}
var ropes := {}
## The ride: "" or the rope's id; how far along, how fast, the swing to the side and its speed, the swing fore and aft.
var on := ""
var s := 0.0
var v := 0.0
var top_speed := 0.0
var lean := 0.0
var lean_v := 0.0
var trail := 0.0
var rides := 0
var _blend := Vector3.ZERO
var _in := 1.0
var _stowed: Array = []
var _spent := ""         # the rope just let go of: not caught again before the feet have been down or a second jump made
var _wide := 0.0
var _hum := 0.0
var _wind: MultiMeshInstance3D
var _puff: MultiMeshInstance3D
var _puff_t := 9.0
var _rng := RandomNumberGenerator.new()


## Watches a ride from inside the tree: also while a duel or a screen has the land stopped, when frame() is not called.
class Eye extends Node3D:
	var of: WeakRef

	func _process(delta: float) -> void:
		var ropes: RefCounted = of.get_ref()
		if ropes != null:
			ropes.watch(delta)


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	for id: String in ROPES:
		ropes[id] = line(ROPES[id])
	var eye := Eye.new()
	eye.of = weakref(self)
	ow.add_child(eye)
	ow.mover.jumped.connect(func(again: bool) -> void:
		if again:
			_spent = "")


# ---------------------------------------------------------------- the line

## The ends of a row of ROPES and what follows from them.
static func line(r: Array) -> Dictionary:
	var c: Vector2 = r[0]
	var from: Vector3 = r[2]
	var to: Vector2 = c + (r[3] as Vector2)
	var a := Vector3(c.x + from.x, float(r[1]) + from.y + POST, c.y + from.z)
	var b := Vector3(to.x, Land.walk_height(to.x, to.y) + GATE, to.y)
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	return {"a": a, "b": b, "dir": flat.normalized(), "len": flat.length(), "slack": float(r[4]), "at": START, "root": null}


## The rope's height and place `d` metres (seen from above) from its post.
static func point(r: Dictionary, d: float) -> Vector3:
	var u := clampf(d / float(r.len), 0.0, 1.0)
	var p: Vector3 = (r.a as Vector3).lerp(r.b, u)
	p.y -= 4.0 * float(r.slack) * u * (1.0 - u)
	return p


## How steeply it falls there: metres down for each along.
static func fall(r: Dictionary, d: float) -> float:
	var u := clampf(d / float(r.len), 0.0, 1.0)
	return ((r.a as Vector3).y - (r.b as Vector3).y + 4.0 * float(r.slack) * (1.0 - 2.0 * u)) / float(r.len)


# ---------------------------------------------------------------- the save

static func book() -> Dictionary:
	if not (Run.data.get("ropes") is Dictionary):
		Run.data["ropes"] = {"done": []}
	return Run.data["ropes"]


## The rope was ridden to its end: the first time it teaches the feet something, and all seven are paid for.
func _ridden(id: String) -> void:
	var b := book()
	var done: Array = b.done
	if done.has(id):
		return
	done.append(id)
	Run.train("agility", XP)
	if done.size() < ROPES.size():
		Run.captions.append("%s, ridden to the end. %d of %d ropes. Your knees have asked to be consulted next time." % [ROPES[id][5], done.size(), ROPES.size()])
	elif not b.get("paid", false):
		b["paid"] = true
		Run.data.gold = int(Run.data.gold) + ALL_GOLD
		Run.train("agility", ALL_XP)
		Run.captions.append("All seven ropes. The Ropemakers' Guild sends 300 garlic, a certificate, and a letter saying the ropes were for washing.")
	Run.save()


# ---------------------------------------------------------------- the land's calls

func frame(delta: float) -> void:
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	for id: String in ropes:
		var r: Dictionary = ropes[id]
		var mid: Vector3 = ((r.a as Vector3) + (r.b as Vector3)) * 0.5
		var d := here.distance_to(Vector2(mid.x, mid.z))
		if r.root == null and d < NEAR:
			_build(id, r)
		elif r.root != null and d > FAR and on != id:
			(r.root as Node).queue_free()
			r.root = null
			ents = ents.filter(func(e: Dictionary) -> bool: return e.id != "rope_" + id)
		if r.root != null and on != id and float(r.at) > START:
			r.at = maxf(START, float(r.at) - 14.0 * delta)  # the handle goes back up by itself
			_handle(r, 0.0, 0.0)
	if on == "":
		_wide = move_toward(_wide, 0.0, delta * 2.5)
		if ow.mover.airborne():
			_try_catch()
		else:
			_spent = ""
	else:
		_wide = lerpf(_wide, clampf(v / FULL, 0.0, 1.0), 1.0 - exp(-delta * 3.0))
		_hum -= delta * (0.5 + v / 12.0)
		if _hum <= 0.0 and ow.sfx != null:  # the handle sings on the rope, higher the faster it goes
			_hum = 0.42
			ow.sfx.play("whoosh", -25.0 + v * 0.5, 0.05, 0.55 + v * 0.028)
	ow.cam.fov += WIDER * _wide * _wide  # the camera sets it anew every frame, before this
	_blow(delta)
	if _puff_t < 1.0:
		_straws(delta)


## The posts, so that they are walked round and can be stood on.
func solids_near(x: float, z: float) -> Array:
	var out: Array = []
	for r: Dictionary in ropes.values():
		if r.root == null:
			continue
		for p: Array in r.posts:
			if absf(x - p[0]) <= p[9] and absf(z - p[1]) <= p[9]:
				out.append(p)
	return out


func landed(at: Vector3, fell: float, _speed: float) -> void:
	_spent = ""
	for r: Dictionary in ropes.values():
		if r.root != null and fell > 0.4 and _on_straw(r, at):
			_puff_at(at)


# ---------------------------------------------------------------- the ride

## E at the post.
func use(id: String) -> void:
	if on == "" and ow.mover.carrier == null and not ow.mover.airborne():
		_grab(id, START)


func _try_catch() -> void:
	if ow.mover.carrier != null or ow.duel != null or ow.war != null or ow.mover._sink > 0.0 or ow.mover.hauling():
		return
	var hands := ow.hero_pos + Vector3.UP * REACH
	for id: String in ropes:
		var r: Dictionary = ropes[id]
		if r.root == null or id == _spent:
			continue
		var off := hands - (r.a as Vector3)
		var d := off.dot(r.dir)
		if d < START or d > float(r.len) - BRAKE_AT:
			continue
		var p := point(r, d)
		if Vector2(hands.x - p.x, hands.z - p.z).length() < CATCH and absf(hands.y - p.y) < CATCH:
			_grab(id, d)
			return


func _grab(id: String, d: float) -> void:
	var r: Dictionary = ropes[id]
	var m = ow.mover
	var along: float = m._vel.x * r.dir.x + m._vel.y * r.dir.z
	on = id
	s = d
	v = maxf(PUSH, along)
	top_speed = v
	# What was speed across the rope goes into the swing.
	lean = 0.0
	lean_v = clampf((m._vel.x * -r.dir.z + m._vel.y * r.dir.x) * 0.22, -2.4, 2.4) + (0.7 if absf(along) < 1.0 else 0.0)
	trail = 0.0
	_hum = 0.0
	rides += 1
	m.take(self)
	_blend = ow.hero_pos - _soles(r)
	_in = 0.0
	if ow.sfx != null:
		ow.sfx.play("block", -16.0, 0.05, 1.5)
		ow.sfx.play("whoosh", -14.0, 0.05, 0.8)


func _yaw(r: Dictionary) -> float:
	return atan2(-r.dir.x, -r.dir.z)


## Where the hero's soles are, hanging at `s` with the swing as it is.
func _soles(r: Dictionary) -> Vector3:
	return point(r, s) + Basis.from_euler(Vector3(trail, _yaw(r), lean)) * Vector3(0, -HANG, 0)


## A slice of the ride (overworld_hero.gd `carrier`). False: it is over and the hero has been let go of.
func carry(m: Node, dt: float) -> bool:
	if on == "":
		return false
	var r: Dictionary = ropes[on]
	var side := 0.0
	var pull := 0.0
	if m._amount > 0.05:
		var way: Vector3 = m._in_dir * m._amount
		side = way.x * -r.dir.z + way.z * r.dir.x  # to the hero's right
		pull = maxf(0.0, -way.dot(r.dir))
	var slope := fall(r, s)
	var was := v
	v += (PULL * slope / sqrt(1.0 + slope * slope) - DRAG * v * v) * dt
	if v > EASY:
		v = maxf(EASY, v - pull * PULL_BACK * dt)
	var end: float = float(r.len) - STOP
	var left := end - s
	if left < BRAKE_AT and v > OFF_SPEED:
		v = maxf(OFF_SPEED, v - (v * v - OFF_SPEED * OFF_SPEED) / (2.0 * maxf(left, 0.3)) * dt)
	v = maxf(v, LEAST)
	s += v / sqrt(1.0 + slope * slope) * dt
	top_speed = maxf(top_speed, v)
	lean_v += (-lean * SWING * SWING - lean_v * SWING_DIES + side * LEAN) * dt
	lean = clampf(lean + lean_v * dt, -LEAN_MAX, LEAN_MAX)
	# The feet trail behind with speed and swing on past the hands when the brake bites.
	trail = lerpf(trail, clampf(-0.4 * v / FULL - (v - was) / dt * 0.012, -0.55, 0.5), 1.0 - exp(-dt * 5.0))
	_in = minf(1.0, _in + dt / 0.22)
	var to := _soles(r) + _blend * (1.0 - smoothstep(0.0, 1.0, _in))
	var yaw := _yaw(r)
	m._spd = v
	m._vel = Vector2(r.dir.x, r.dir.z) * v
	if s > START + 2.0 and (m._warded(to, true) or ow.terrain._blocked(to, m.JUMP_TALL_R, to.y, true)):
		# Somebody has built in the way since the rope was hung.
		m._spd = 2.0
		m.let_go(2.0)
		_over()
		return false
	ow.hero_pos = to
	ow.hero_yaw = lerp_angle(ow.hero_yaw, yaw - lean * STEER, minf(1.0, dt * 14.0))
	m.aside = true  # the view stands a little to one side, or the rope would run down the middle of it
	ow.look_cool -= dt
	if ow.look_cool <= 0.0:
		ow.cam_yaw = lerp_angle(ow.cam_yaw, yaw, 1.0 - exp(-dt * 2.2))
	if s < end:
		return true
	var id := on
	m.let_go(3.0)
	_over()
	_ridden(id)
	return false


## Every frame, whatever the land is doing: draws the ride, and ends it when something else has taken the hero.
func watch(delta: float) -> void:
	if not is_instance_valid(ow.hero):
		return
	if on != "" and ow.mover.carrier != self:
		var r: Dictionary = ropes[on]
		if not ow.mover.airborne() and ow.duel == null and not ow._leaving and ow.hud.screen == "" and ow.hero_pos.distance_to(_soles(r)) < 2.5:
			ow.mover.take(self)  # a page was opened and shut in mid-ride, which stops the hero's legs: still holding on
		elif ow.hud.screen == "" or ow.duel != null:
			_over()
	if on != "" and ow.duel == null:
		ow.hero.rotation.x = trail
		ow.hero.rotation.z = lean
		var r: Dictionary = ropes[on]
		r.at = s
		_handle(r, trail, lean)
		_arms_up((r.handle as Node3D).global_transform)
	elif ow.hero.rotation.x != 0.0 or ow.hero.rotation.z != 0.0:
		var k := 1.0 - exp(-delta * 12.0) if ow.duel == null else 1.0
		ow.hero.rotation.x = 0.0 if absf(ow.hero.rotation.x) < 0.01 else lerpf(ow.hero.rotation.x, 0.0, k)
		ow.hero.rotation.z = 0.0 if absf(ow.hero.rotation.z) < 0.01 else lerpf(ow.hero.rotation.z, 0.0, k)


func _over() -> void:
	if on == "":
		return
	_spent = on
	on = ""
	_stow(false)
	_wide = minf(_wide, 1.0)


## The hands empty: what they hold is put away for the ride (`away`), and out again after it.
func _stow(away: bool) -> void:
	for n: Variant in _stowed:
		if is_instance_valid(n):
			(n as Node3D).visible = true
	_stowed.clear()
	if away:
		for n: Node in ow.hero.find_children("MJWeapon*", "Node3D", true, false) + ow.hero.find_children("MJSecond*", "Node3D", true, false):
			if (n as Node3D).visible:
				(n as Node3D).visible = false
				_stowed.append(n)


## Both hands up on the bar, after the figure's own clip has set its bones (the legs go on hanging as in a jump). A figure
## of the old look, or one drawing a bow, is left as it is.
func _arms_up(at: Transform3D) -> void:
	var act: Variant = ow.hero.get(&"_action")
	if act == null or act in [&"aim", &"shoot", &"cast"]:
		_stow(false)
		return
	if act != &"jump":
		ow.hero.play(&"jump")
	var fig: Variant = ow.hero.get(&"_mj")
	if not is_instance_valid(fig) or fig.get(&"_msk") == null:
		return
	if _stowed.is_empty():
		_stow(true)
	var sk: Skeleton3D = fig.get(&"_msk")
	var arms: PackedInt32Array = fig.get(&"_arms")
	if arms.size() < 4 or arms.has(-1):
		return
	var to := sk.global_transform.affine_inverse()
	for k in 2:
		var hand := sk.find_bone("hand.l" if k == 0 else "hand.r")
		if hand < 0:
			return
		var side := -1.0 if k == 0 else 1.0  # the hero's left hand is on the bar's left
		var grip: Vector3 = to * (at * Vector3(side * GRIP, -0.27, 0))
		var out: Vector3 = to.basis * (at.basis * Vector3(side * 0.07, 0, 0.05))
		_point(sk, arms[k * 2], arms[k * 2 + 1], grip + out)
		_point(sk, arms[k * 2 + 1], hand, grip)


## Turns `bone` so that the bone after it lies toward `at` (the skeleton's frame).
static func _point(sk: Skeleton3D, bone: int, next: int, at: Vector3) -> void:
	var g := sk.get_bone_global_pose(bone)
	var d := (sk.get_bone_global_pose(next).origin - g.origin).normalized()
	var w := (at - g.origin).normalized()
	if d.dot(w) < -0.999:
		return
	var up := sk.get_bone_parent(bone)
	var pb := sk.get_bone_global_pose(up).basis.orthonormalized() if up >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(bone, (pb.inverse() * Basis(Quaternion(d, w)) * g.basis.orthonormalized()).get_rotation_quaternion())


# ---------------------------------------------------------------- drawing

func _build(id: String, r: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Rope_" + id
	ow.add_child(root)
	r.root = root
	var o := Toff._new()
	var yaw := _yaw(r)
	var turn := Basis(Vector3.UP, yaw)
	var a: Vector3 = r.a
	var b: Vector3 = r.b
	var foot := a - Vector3.UP * POST
	var g := b.y - GATE
	# The rope: a thin one, a darker strand in it every other length, red where it is bound.
	var n := maxi(18, int(float(r.len) / 1.6))
	var last := a
	for i in n:
		var p := point(r, float(r.len) * (i + 1) / n)
		var red := i == 0 or i == n - 1 or i % 6 == 3
		Toff._bar(o, last, p, 0.1 if red else 0.075, Toff.RED if red else HEMP if i % 2 else HEMP.darkened(0.14))
		last = p
	# The post at the top: a stout one with a cap, red binding, a stay behind it, and its board.
	Toff._block(o, Transform3D(turn, foot), 0.34, POST + 0.35, 0.34, Toff.INDIGO, 0.82)
	Toff._block(o, Transform3D(turn, foot + Vector3.UP * (POST + 0.35)), 0.46, 0.16, 0.46, Toff.INK, 0.5)
	for y: float in [0.35, POST - 0.28, POST - 0.02]:
		Toff._block(o, Transform3D(turn, foot + Vector3.UP * y), 0.42, 0.17, 0.42, Toff.RED, 0.97)
	Toff._bar(o, foot + turn * Vector3(0, 1.9, 0.12), foot + turn * Vector3(0, 0.0, 0.95), 0.14, WOOD)
	# The board looks back at whoever comes to the post (they face the way the rope runs).
	var board := Transform3D(turn * Basis(Vector3.RIGHT, -0.08), foot + turn * Vector3(0, 1.98, 0.24))
	Toff._block(o, board * Transform3D(Basis.IDENTITY, Vector3(0, -0.05, -0.03)), 1.52, 0.92, 0.05, WOOD)
	Toff._block(o, board * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.02)), 1.42, 0.82, 0.05, Toff.PAPER)
	for x: float in [-0.64, 0.64]:
		Toff._block(o, board * Transform3D(Basis.IDENTITY, Vector3(x, 0.76, 0.05)), 0.07, 0.07, 0.03, Toff.BRASS)
	# The gate at the foot: two posts, a beam that turns up at its ends, a tie below it, red bindings where the rope is made fast.
	var gate := Transform3D(turn, Vector3(b.x, g, b.z))
	r.posts = [_post_solid(Vector2(foot.x, foot.z), yaw, 0.3, foot.y, foot.y + POST + 0.4)]
	for sx: float in [-1.0, 1.0]:
		var at := gate * Vector3(sx * GATE_HALF, 0, 0)
		var y0 := Land.walk_height(at.x, at.z)
		Toff._block(o, Transform3D(turn, Vector3(at.x, y0 - 0.3, at.z)), 0.3, g + GATE - y0 + 0.2, 0.3, Toff.RED, 0.86)
		Toff._block(o, Transform3D(turn, Vector3(at.x, y0 - 0.05, at.z)), 0.42, 0.45, 0.42, Toff.INK, 0.94)
		r.posts.append(_post_solid(Vector2(at.x, at.z), yaw, 0.26, -INF, g + GATE))
		# The beam's half, up a little toward its end.
		Toff._bar(o, gate * Vector3(0, GATE - 0.02, 0), gate * Vector3(sx * 1.25, GATE + 0.02, 0), 0.3, Toff.INDIGO)
		Toff._bar(o, gate * Vector3(sx * 1.2, GATE + 0.01, 0), gate * Vector3(sx * 2.15, GATE + 0.26, 0), 0.27, Toff.INDIGO)
	Toff._block(o, gate * Transform3D(Basis.IDENTITY, Vector3(0, GATE - 0.24, 0)), 0.4, 0.46, 0.42, Toff.RED)
	var stalks := Toff._new()
	_straw(o, stalks, r, gate, id)
	Toff._commit({"root": root}, o, Kit.baked_mat(), true)
	Toff._commit({"root": root}, stalks, Kit.baked_mat(), false)  # no ink line: they are thinner than it
	# The lantern under the beam's end, and the words.
	var glow := Toff._new()
	Toff._lathe(glow, gate * Vector3(-1.95, GATE - 0.78, 0), [[0.1, 0.0], [0.22, 0.1], [0.25, 0.28], [0.2, 0.48], [0.1, 0.56]], 9, [Color.WHITE])
	Toff._commit({"root": root}, glow, Kit.mat("canopy_lantern", LAMP, 0.8, 1.2), false)
	var words := Label3D.new()
	words.text = ROPES[id][6]
	words.font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	words.font_size = 30  # the size the land's other signs use: no new sheet of letters
	words.pixel_size = 0.0034
	words.width = 1.3 / words.pixel_size
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.outline_size = 0
	words.modulate = Toff.INK
	words.shaded = false
	words.double_sided = false
	words.transform = board * Transform3D(Basis.IDENTITY, Vector3(0, 0.41, 0.052))
	root.add_child(words)
	r.handle = _new_handle()
	root.add_child(r.handle)
	_handle(r, 0.0, 0.0)
	for m: Node in root.find_children("*", "GeometryInstance3D", true, false):  # the rope is seen from afar, its board and bed are not
		if (m as GeometryInstance3D).get_aabb().size.length() < 9.0:
			(m as GeometryInstance3D).visibility_range_end = 40.0 if m is Label3D else 75.0
	# A little out over the edge, so that the cache and whoever lives up there are nearer to the hand unless one stands at the post.
	var e := {"id": "rope_" + id, "type": "spot", "verb": "SLIDE", "pos": foot + (r.dir as Vector3) * 0.8, "label": ROPES[id][5], "height": 2.6, "node": root, "use": use.bind(id)}
	ents.append(e)


static func _post_solid(at: Vector2, yaw: float, wide: float, bottom: float, top: float) -> Array:
	return Solids.box(at.x, at.y, yaw, wide, wide, bottom, top)


## The bed: a mat of straw past the gate where the hero comes down, tufts round it, and four tied bales that keep it there.
func _straw(o: Array, stalks: Array, r: Dictionary, gate: Transform3D, id: String) -> void:
	_rng.seed = hash(id)
	var yaw := _yaw(r)
	for i in 34:
		var x := _rng.randf_range(-1.7, 1.7)
		var z := -_rng.randf_range(0.6, 7.4)
		var at := gate * Vector3(x, 0, z)
		at.y = Land.walk_height(at.x, at.z) - 0.05
		var big := _rng.randf_range(0.8, 1.35) * (1.0 - 0.3 * absf(x) / 1.7)
		var col := STRAW.lerp(STRAW_DARK, _rng.randf_range(0.0, 0.75))
		Toff._lathe(o, at, [[big, 0.0], [big * 0.8, 0.16], [big * 0.35, 0.27 * big + 0.06], [0.0, 0.3 * big + 0.07]], 7, [col.darkened(0.12), col, col.lightened(0.1)], _rng.randf_range(0.6, 0.95))
	for i in 44:  # loose stalks sticking out of it
		var at := gate * Vector3(_rng.randf_range(-2.2, 2.2), 0, -_rng.randf_range(0.2, 8.0))
		at.y = Land.walk_height(at.x, at.z) + _rng.randf_range(0.02, 0.2)
		var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.15, 0.9), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(0.35, 0.7)
		Toff._bar(stalks, at, at + d, 0.028, STRAW.lerp(STRAW_DARK, _rng.randf()))
	for q: Array in [[-2.5, -1.6, 0.1], [2.5, -2.2, -0.15], [-2.6, -5.6, -0.1], [2.55, -6.0, 0.2]]:
		var at := gate * Vector3(q[0], 0, q[1])
		at.y = Land.walk_height(at.x, at.z) - 0.06
		var b := Basis(Vector3.UP, yaw + float(q[2]))
		Toff._block(o, Transform3D(b, at), 0.62, 0.62, 1.15, STRAW_DARK, 0.93, STRAW)
		for z: float in [-0.3, 0.3]:
			Toff._block(o, Transform3D(b, at + b * Vector3(0, 0, z)), 0.66, 0.65, 0.09, Toff.RED, 0.93)


func _on_straw(r: Dictionary, at: Vector3) -> bool:
	var d := at - (r.b as Vector3)
	var along: float = d.dot(r.dir)
	return along > -0.5 and along < 8.2 and absf(d.x * -r.dir.z + d.z * r.dir.x) < 2.2 and absf(at.y - (r.b as Vector3).y + GATE) < 1.0


## A bent hook of brass over the rope and a round bar of wood under it for two hands; its nought is on the rope.
static var _handle_mesh: ArrayMesh


func _new_handle() -> MeshInstance3D:
	if _handle_mesh == null:
		var o := Toff._new()
		Toff._bar(o, Vector3(0, 0.1, 0), Vector3(0, -0.17, 0), 0.07, Toff.BRASS)
		Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0)), 0.1, 0.09, 0.24, Toff.BRASS)
		Toff._bar(o, Vector3(-0.42, -0.2, 0), Vector3(0.42, -0.2, 0), 0.085, WOOD.lightened(0.15))
		for x: float in [-0.42, 0.42]:
			Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(x, -0.26, 0)), 0.09, 0.12, 0.12, Toff.RED)
		var holder := Node3D.new()
		Toff._commit({"root": holder}, o, Kit.baked_mat(), true)
		_handle_mesh = (holder.get_child(0) as MeshInstance3D).mesh
		holder.free()
	var m := MeshInstance3D.new()
	m.mesh = _handle_mesh
	m.material_override = Kit.baked_mat()
	if Kit.dressed():
		m.material_overlay = Mats.shaded("celhull", {"width": 0.03, "far_k": 4.0}, "look|hull|props")
	return m


func _handle(r: Dictionary, pitch: float, roll: float) -> void:
	if r.root != null:
		(r.handle as Node3D).transform = Transform3D(Basis.from_euler(Vector3(pitch, _yaw(r), roll)), point(r, r.at))


# ---------------------------------------------------------------- wind and straw

const WIND_N := 16


func _bits(n: int, size: Vector3, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kit.mesh("block")
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(size), Vector3.ZERO))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	ow.add_child(mi)
	return mi


## Thin strokes of paper-white going by the hero, longer and nearer together with speed; none under a third of it.
func _blow(delta: float) -> void:
	var k := clampf((v / FULL - 0.4) / 0.6, 0.0, 1.0) if on != "" else 0.0
	if k <= 0.0:
		if _wind != null:
			_wind.queue_free()
			_wind = null
		return
	if _wind == null:
		_wind = _bits(WIND_N, Vector3.ZERO, Mats.std({"albedo_color": Color(0.94, 0.91, 0.82, 0.55), "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED,
			"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA}, "rope|wind"))
		_wind.set_meta(&"at", PackedVector3Array())
	var r: Dictionary = ropes[on]
	var at: PackedVector3Array = _wind.get_meta(&"at")
	if at.is_empty():
		for i in WIND_N:
			at.append(_gust(_rng.randf_range(-9.0, 9.0)))
	var d := (point(r, s + 0.5) - point(r, s)).normalized()
	var turn := Basis.looking_at(d)
	_wind.global_position = ow.hero_pos + Vector3.UP
	for i in WIND_N:
		var p := at[i]
		p.z += v * 1.5 * delta
		if p.z > 7.0:
			p = _gust(-_rng.randf_range(8.0, 13.0))
		at[i] = p
		var long := (0.8 + 0.25 * (i % 4)) * (0.6 + k * 1.6) if i < 4 + int(k * (WIND_N - 4)) else 0.0
		_wind.multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(0.016, 0.016, maxf(long, 0.0001))), turn * p))
	_wind.set_meta(&"at", at)


## A stroke's place: `z` before or behind, never through the hero.
func _gust(z: float) -> Vector3:
	var a := _rng.randf() * TAU
	var out := _rng.randf_range(1.5, 3.8)
	return Vector3(cos(a) * out, sin(a) * out * 0.75, z)


## Straw flies up where the hero comes down on the bed.
func _puff_at(at: Vector3) -> void:
	if _puff == null:
		_puff = _bits(20, Vector3.ZERO, Kit.mat("rope_stalk", STRAW.lightened(0.12), 0.9))
	_puff.global_position = at
	_puff.visible = true
	_puff_t = 0.0
	_rng.seed = 11 + rides
	if ow.sfx != null:
		ow.sfx.play("step_grass", -8.0, 0.05, 0.75)


func _straws(delta: float) -> void:
	_puff_t += delta
	if _puff_t >= 1.0:
		_puff.visible = false
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + rides
	for i in 20:
		var a := rng.randf() * TAU
		var out := rng.randf_range(0.8, 2.6)
		var up := rng.randf_range(2.0, 4.6)
		var p := Vector3(cos(a) * out * _puff_t, maxf(up * _puff_t - 5.5 * _puff_t * _puff_t, 0.05) + 0.1, sin(a) * out * _puff_t)
		var b := Basis.from_euler(Vector3(rng.randf() * TAU + _puff_t * 5.0, a, rng.randf() * TAU))
		var size := 1.0 - smoothstep(0.7, 1.0, _puff_t)
		_puff.multimesh.set_instance_transform(i, Transform3D(b * Basis.from_scale(Vector3(0.03, 0.03, 0.4) * maxf(size, 0.001)), p))

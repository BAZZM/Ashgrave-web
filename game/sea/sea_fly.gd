extends Node3D

## Riding Derek (docs/NINJA_CRUISER.md, "Riding a griffin"): left and right turn him, up climbs, down dives, and he puts himself
## down when he comes in low over a deck or the quay. Nine hoops hang round the Midnight; the quest The Long Way Down wants all
## of them, and afterwards they are a round to beat. While he flies the hero's own walking is off (ow._leaving), as in the boat,
## and `ow._last_safe` stays where they took off, so a game closed in the air opens again on the ground.

const Parts := preload("res://sea/sea_kit.gd")
const D := Land.SHIP_DECK

const PACE := 16.0            # units a second, level
const SLOW := 9.0
const FAST := 27.0
const TURN := 1.55            # radians a second at full stick
const TILT := 0.85            # how steeply he climbs and dives, radians
const LOW := 1.4              # as near the water as he goes
const HIGH := 58.0
const BOX := Rect2(566, 96, 204, 256)  # x, z: the air that is his
const RINGS := [Vector3(692, 17, 218), Vector3(702, 12, 192), Vector3(727, 10, 200), Vector3(733, 20, 236), Vector3(731, 9, 276), Vector3(722, 15, 326), Vector3(694, 21, 342), Vector3(674, 10, 316), Vector3(670, 6, 268)]
const RING_R := 4.0
const OUCH := 3               # rockets he will put up with

var sea: Node3D
var on := false
var drive: Variant = null     # a robot's stick
var side := "ship"            # where Derek is: "ship", "quay", "far" (the Illumination), "wool" (the barge)
var pos := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var v := 0.0
var hits := 0
var hop := -1                 # the hoop that is next, -1 none
var clock := 0.0
var bumps := 0
var _roll := 0.0
var _t := 0.0
var _spin := 0.0
var _said := 0.0
var _wet := 0.0
var _hoops: Array = []
var _back := -1.0             # flying home by himself: how far along
var _from := Vector3.ZERO


func derek() -> Dictionary:
	return sea.deck.flock[0]


## Whether he lets the hero up.
func trusted() -> bool:
	return sea.stage("sea_wings") >= 0


func mount() -> void:
	if on:
		return
	var g := derek()
	on = true
	sea.deck._gone(g)
	g.state = "ridden"
	pos = g.pos
	yaw = 0.0 if side == "ship" else PI if side in ["far", "wool"] else -PI * 0.5
	pitch = 0.6
	v = 11.0
	hits = 0
	_t = 0.0
	_roll = 0.0
	_spin = 0.0
	_back = -1.0
	sea.ow._gather = {}
	sea.ow._leaving = true
	sea.ow.near = {}
	Sfx.ui("whoosh")
	Sfx.ui("griffin")
	if sea.stage("sea_rival") != 0:
		_hang_hoops()
	if sea.stage("sea_wings") == 0:
		Run.captions.append("Left and right turn him. Up climbs, down dives. Through the lit hoop!")
	elif sea.stage("sea_rival") == 0:
		Run.captions.append("North, to the lights. Low over the racks. Keep turning when they fire.")


func _hang_hoops() -> void:
	hop = 0
	clock = 0.0
	if _hoops.is_empty():
		for i in RINGS.size():
			var n := Node3D.new()
			add_child(n)
			n.position = RINGS[i]
			var a: Vector3 = RINGS[i - 1] if i > 0 else Vector3(696, 14, 246)
			var b: Vector3 = RINGS[i + 1] if i + 1 < RINGS.size() else Vector3(676, 12, 246)
			var way := (b - a).normalized()
			n.rotation.y = atan2(-way.x, -way.z)
			Parts.put(n, "ring", Vector3.ZERO, 0.03)
			_hoops.append([n, Parts.put(n, "ring_glow")])
	_light()


func _light() -> void:
	for i in _hoops.size():
		_hoops[i][0].visible = hop >= 0 and i >= hop
		_hoops[i][1].visible = i == hop
	if hop >= 0:
		sea.ow.set_meta("race_marks", [Vector2(RINGS[hop].x, RINGS[hop].z)])
	else:
		sea.ow.remove_meta("race_marks")


static func _time(s: float) -> String:
	return "%d:%04.1f" % [int(s) / 60, fmod(s, 60.0)]


func _flat(a: float) -> Vector3:
	return Vector3(-sin(a), 0, -cos(a))


func tick(dt: float) -> void:
	if not on or sea.ow.hud.screen != "":
		return
	_t += dt
	_said -= dt
	_wet -= dt
	_spin = maxf(0.0, _spin - dt)
	if _back >= 0.0:
		_going_home(dt)
	else:
		_steer(dt)
	if on:
		_show(dt)


func _steer(dt: float) -> void:
	var stick: Vector2 = drive if drive != null else WorldHud.move_keys(sea.ow.stick)
	stick = stick.limit_length(1.0)
	if stick.length() < 0.12:
		stick = Vector2.ZERO
	# Off the deck he goes up by himself.
	var up := 0.6 if _t < 1.1 else -stick.y * TILT
	if _spin > 0.0:
		up = minf(up, -0.15)
	pitch = lerpf(pitch, up, clampf(dt * 3.4, 0.0, 1.0))
	_roll = lerpf(_roll, -stick.x * 0.75, clampf(dt * 4.0, 0.0, 1.0))
	yaw = wrapf(yaw + _roll / 0.75 * TURN * dt, -PI, PI)
	v = clampf(v + ((PACE - v) * 0.6 - sin(pitch) * 13.0) * dt, SLOW, FAST)
	var was := pos
	pos += (_flat(yaw) * cos(pitch) + Vector3.UP * sin(pitch)) * v * dt
	if pos.y > HIGH:
		pos.y = HIGH
		pitch = minf(pitch, 0.0)
	_edges(dt)
	if _t > 1.6 and _perch(was):
		return
	_walls(was)
	var floor_ := maxf(Land.WATER_Y + LOW, Land.height(pos.x, pos.z) + (1.0 if Land.deck(pos.x, pos.z) > 0.0 else 2.2))
	if pos.y < floor_:
		if floor_ < 3.0 and _wet <= 0.0:
			_wet = 0.6
			Sfx.ui("splash_sea", -4.0)
		pos.y = minf(lerpf(pos.y, floor_, clampf(dt * 9.0, 0.0, 1.0)) + dt * 2.0, floor_) if floor_ - pos.y < 4.0 else floor_
		pitch = maxf(pitch, 0.0)
	if hop >= 0:
		_hoop(was, dt)


## At the edge of his air he turns round by himself.
func _edges(dt: float) -> void:
	if BOX.grow(-8.0).has_point(Vector2(pos.x, pos.z)):
		return
	var mid := Vector3(702, 0, 236) - pos
	var off := angle_difference(yaw, atan2(-mid.x, -mid.z))
	yaw += clampf(off, -1.0, 1.0) * dt * 3.2
	pos.x = clampf(pos.x, BOX.position.x, BOX.end.x)
	pos.z = clampf(pos.z, BOX.position.y, BOX.end.y)
	if _said <= 0.0:
		_said = 6.0
		Run.captions.append("Derek has been that way. He says there is nowt there." if pos.x > 640.0 else "Derek will not go inland. There was a goose.")


## The Midnight's castle and the Illumination's tower, narrower as they rise, and the ships' sides.
func _walls(was: Vector3) -> void:
	var p := Vector2(pos.x, pos.z)
	for b: Array in [[Vector2(711.6, 269.0), Vector2(5.6, 15.2), D, 34.0], [Vector2(722, 160), Vector2(4.4, 4.4), 7.0, 29.0], [Vector2(655, 150.6), Vector2(4.0, 4.0), -0.5, 11.0]]:
		if b[2] == 7.0 and sea.rival == null:
			continue
		var h: float = (pos.y - b[2]) / b[3]
		if h > 1.0 or h < -0.2:
			continue
		var half: Vector2 = b[1] * (1.0 - 0.75 * maxf(h, 0.0)) + Vector2(1.1, 1.1)
		var q: Vector2 = p - b[0]
		if absf(q.x) < half.x and absf(q.y) < half.y:
			var out := Vector2(signf(q.x), 0) if half.x - absf(q.x) < half.y - absf(q.y) else Vector2(0, signf(q.y))
			p = b[0] + Vector2(half.x * out.x if out.x != 0.0 else q.x, half.y * out.y if out.y != 0.0 else q.y)
			_bump(p, out)
			return
	if Land.deck(pos.x, pos.z) > pos.y + 0.4 and Land.deck(was.x, was.z) < 0.0:
		var mid := Vector2(655, 165) if pos.x < 675.0 and pos.z < 190.0 else Vector2(722, 140) if pos.z < 190.0 else Land.SHIP
		_bump(Vector2(was.x, was.z), Vector2(signf(was.x - mid.x), 0) if absf(was.z - mid.y) < 55.0 else Vector2(0, signf(was.z - mid.y)))


## Off a wall and along it.
func _bump(p: Vector2, out: Vector2) -> void:
	pos.x = p.x
	pos.z = p.y
	var f := _flat(yaw)
	var into := Vector2(f.x, f.z).dot(out)
	if into < 0.0:
		var q := Vector2(f.x, f.z) - out * into * 1.35
		yaw = atan2(-q.x, -q.y)
	v = maxf(SLOW, v * 0.8)
	if _said <= 0.0:
		_said = 3.0
		bumps += 1
		Sfx.ui("land_heavy")
		Run.captions.append(["Derek headbutts a castle. The castle comes second.", "Feathers. Yours or his, nobody asks.", "\"Honk,\" says Derek, meaning you."][bumps % 3])


## Low over somewhere flat, he sits down.
func _perch(was: Vector3) -> bool:
	var top := Land.deck(pos.x, pos.z)
	var at := ""
	if absf(top - D) < 0.05 and pos.x < 706.0:
		at = "ship"
	elif absf(top - 7.0) < 0.05 and pos.z < 200.0:
		at = "far"
		if sea.rival == null or sea.stage("sea_rival") == 0:
			return false
	elif absf(top - 1.3) < 0.05 and pos.z < 190.0:
		at = "wool"
	elif pos.x > 621.0 and pos.x < 657.0 and absf(pos.z - Land.QUAY.y) < (1.6 if pos.x > 638.0 else 7.0):
		top = Land.height(pos.x, pos.z)
		at = "quay" if top > 0.8 else ""
	if at == "" or pos.y > top + 2.1 or pos.y < top - 1.2 or pitch > 0.12:
		return false
	set_down(at, Vector3(pos.x, top, pos.z))
	return true


## Down at a spot, the hero beside him.
func set_down(at: String, p: Vector3) -> void:
	var ow: Node3D = sea.ow
	on = false
	side = at
	_back = -1.0
	if at == "ship":
		p.x = clampf(p.x, 692.0, 703.5)
	elif at == "far":
		p.x = clampf(p.x, 717.0, 727.0)
		p.z = clampf(p.z, 118.0, 151.0)
	elif at == "wool":
		p.x = clampf(p.x, 654.0, 658.0)
		p.z = clampf(p.z, 167.0, 168.8)
	elif p.x > 640.0:
		p.x = clampf(p.x, 641.0, 650.0)  # the jetty, clear of the boat
		p.z = 269.3
	else:
		p.x = clampf(p.x, 627.0, 634.0)
		p.z = clampf(p.z, 266.6, 270.0)
	p.y = Land.height(p.x, p.z)
	var g := derek()
	sea.deck._settle(g)
	sea.deck._put(g, p, yaw)
	var off := Vector3(cos(yaw), 0, -sin(yaw)) * 1.7
	if at == "quay" and p.x > 640.0:
		off = Vector3(-1.9, 0, -1.6)
	var q := p + off
	if Land.height(q.x, q.z) < p.y - 0.5:
		q = p - off
	ow.hero_pos = Vector3(q.x, Land.walk_height(q.x, q.z), q.z)
	ow.hero_yaw = yaw
	ow.cam_yaw = yaw
	ow.hero.position = ow.hero_pos
	ow.hero.rotation = Vector3(0, yaw, 0)
	ow._last_safe = ow.hero_pos
	ow.mover.reset_motion()
	ow._leaving = false
	hop = -1
	_light()
	ow.remove_meta("race_lines")
	Sfx.ui("land_heavy")
	ow.hero.play(&"idle")
	print("SEA perched %s at=%.1f,%.1f" % [at, p.x, p.z])
	if at == "ship" and sea.stage("sea_wings") == 1:
		sea.passed("perched")
	elif at == "far":
		sea.passed("boarded")
	sea._again()


func _hoop(was: Vector3, dt: float) -> void:
	clock += dt
	var n: Node3D = _hoops[hop][0]
	n.scale = Vector3.ONE * (1.0 + 0.03 * sin(_t * 5.0))
	var a := n.transform.affine_inverse() * was
	var b := n.transform.affine_inverse() * pos
	var best: float = Run.data.flags.get("sea_best", 0.0)
	if a.z * b.z <= 0.0 and Vector2(b.x, b.y).length() < RING_R or b.length() < 1.6:
		Sfx.ui("coin")
		hop += 1
		if hop >= RINGS.size():
			hop = -1
			if best <= 0.0 or clock < best:
				Run.data.flags["sea_best"] = snappedf(clock, 0.1)
				Run.captions.append("Round the Midnight in %s. %s" % [_time(clock), "Your best yet." if best > 0.0 else "That is the time to beat."])
			else:
				Run.captions.append("Round the Midnight in %s. Your best is %s." % [_time(clock), _time(best)])
			Sfx.ui("quest")
			Run.save()
			print("SEA round s=%.1f" % clock)
			sea.ow.remove_meta("race_lines")
			_light()
			sea.passed("rings")
			return
		_light()
	sea.ow.set_meta("race_lines", ["ROUND THE MIDNIGHT  %s" % _time(clock), "Hoops: %d of %d%s" % [hop, RINGS.size(), "  Best %s" % _time(best) if best > 0.0 else ""]])


## A rocket found him. True when that was one too many.
func hurt() -> bool:
	hits += 1
	_spin = 1.0
	v = SLOW
	Sfx.ui("hit")
	Sfx.ui("griffin", -8.0)
	if hits < OUCH:
		Run.captions.append(["Glitter in every feather. Derek is furious, and he sparkles.", "That was his good wing. They are both his good wing."][hits - 1])
		return false
	Run.captions.append("Derek has had enough. He is going home, and so are you. The gulls stay where they are.")
	_back = 0.0
	_from = pos
	return true


func _going_home(dt: float) -> void:
	_back += dt / 4.5
	var to := Vector3(696.5, D, 250.0)
	var k := smoothstep(0.0, 1.0, clampf(_back, 0.0, 1.0))
	var p := _from.lerp(to, k) + Vector3.UP * 9.0 * sin(k * PI)
	var go := p - pos
	if Vector2(go.x, go.z).length() > 0.02:
		yaw = lerp_angle(yaw, atan2(-go.x, -go.z), clampf(dt * 4.0, 0.0, 1.0))
	pos = p
	pitch = 0.0
	_roll = 0.0
	if _back >= 1.0:
		set_down("ship", to)


func _show(dt: float) -> void:
	var ow: Node3D = sea.ow
	var g := derek()
	g.pos = pos
	g.yaw = yaw
	var n: Node3D = g.node
	n.position = pos + Vector3(0, -0.9 + 0.1 * sin(_t * 8.0), 0)
	n.rotation = Vector3(pitch * 0.8, yaw, _roll + _spin * TAU * 1.0)
	var work := clampf(0.25 + pitch * 0.9 + (PACE - v) * 0.05, 0.07, 0.75)  # he beats going up and glides coming down
	sea.deck._fold(g, false, 0.12 + work * sin(_t * lerpf(7.0, 12.0, work)))
	var b := n.basis.orthonormalized()
	ow.hero_pos = pos
	ow.hero_yaw = yaw
	ow.hero.position = n.position + b * Vector3(0, 1.66, 0.05)
	ow.hero.rotation = n.rotation
	ow.cam_yaw = yaw
	# The camera behind and over him, a little late, wider the faster he goes.
	var f := _flat(yaw)
	var want := pos - f * (8.2 + v * 0.08) + Vector3.UP * (3.3 - pitch * 2.6)
	want.y = maxf(want.y, maxf(Land.WATER_Y, Land.height(want.x, want.z)) + 1.2)
	var cam: Camera3D = ow.cam
	cam.position = want if _t < dt * 1.5 else cam.position.lerp(want, clampf(dt * 5.5, 0.0, 1.0))
	cam.look_at(pos + f * 7.0 + Vector3.UP * (1.4 + pitch * 3.0))
	cam.fov = lerpf(cam.fov, lerpf(58.0, 76.0, (v - SLOW) / (FAST - SLOW)), clampf(dt * 3.0, 0.0, 1.0))
	ow.mover._cam_done = true


## Taken down in the middle of it (the pack let go of): the hero has the ground back.
func leave() -> void:
	if on:
		on = false
		sea.ow._leaving = false

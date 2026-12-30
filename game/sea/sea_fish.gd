extends Node3D

## Fishing in the Nowt Sea (docs/NINJA_CRUISER.md, "Fishing"): cast, watch the float, and press again while it is under. Herring
## for the griffins (or for a kipper), and now and then somebody's boot. Moving away reels in. Its places are PLACES.

const Parts := preload("res://sea/sea_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
## [where one stands, where the float lands].
const PLACES := [[Vector2(647, 266.3), Vector2(648.4, 261.6)], [Vector2(686.0, 305.4), Vector2(684.8, 310.4)], [Vector2(700, 326.4), Vector2(701.4, 334.0)]]
const WAIT := [1.6, 4.4]      # seconds until a bite
const BITE := 1.15            # seconds the float stays under, and a little more for every level of Fishing
const XP := 45
const BOOTS := ["A boot. It still has a foot's worth of garlic in it.", "Somebody's hat. Somebody hid garlic in the brim.", "A bottle with a note in it: \"Wish you were here. Not HERE here.\" And garlic.", "A very small anchor. The crab on it pays you to leave."]

var sea: Node3D
var manual_bite := -1.0       # a robot says how long the wait is
var state := ""               # "", "cast", "wait", "bite"
var caught := 0
var _i := -1
var _t := 0.0
var _long := 0.0
var _ents: Array = []
var _float: Node3D
var _line: Node3D
var _fish: Node3D
var _fly_t := -1.0
var _told := false


func _ready() -> void:
	_float = Parts.put(self, "bobber", Vector3.ZERO, 0.015)
	_fish = Parts.put(self, "herring", Vector3.ZERO, 0.012)
	_line = MeshInstance3D.new()
	var thread := BoxMesh.new()
	thread.size = Vector3(0.02, 0.02, 1.0)
	_line.mesh = thread
	_line.material_override = Kit.mat("sea_line", Color(0.05, 0.06, 0.1))
	add_child(_line)
	for n: Node3D in [_float, _fish, _line]:
		n.visible = false
	for i in PLACES.size():
		var e: Dictionary = sea._spot("sea_fish_%d" % i, PLACES[i][0], "FISH", use.bind(i))
		e.label = "Herring"
		_ents.append(e)
		for k in 2:
			var r := MeshInstance3D.new()
			r.mesh = Kit.mesh("ripple")
			r.material_override = Kit.mat("ripple", Color(0.75, 0.9, 1.0), 0.3, 1.2)
			r.position = Vector3(PLACES[i][1].x, Land.WATER_Y + 0.08, PLACES[i][1].y)
			r.scale = Vector3.ONE * [1.0, 1.8][k]
			add_child(r)


func use(i: int) -> void:
	match state:
		"": _cast(i)
		"wait", "cast":
			_stop()
			Run.captions.append("Too soon. Something down there heard you, and it is laughing.")
		"bite": _land()


func _cast(i: int) -> void:
	_i = i
	state = "cast"
	_t = 0.0
	_long = manual_bite if manual_bite >= 0.0 else randf_range(WAIT[0], WAIT[1])
	var to: Vector2 = PLACES[i][1] - Vector2(sea.ow.hero_pos.x, sea.ow.hero_pos.z)
	sea.ow.hero_yaw = atan2(-to.x, -to.y)
	sea.ow.hero.play(&"slash", 2, 0.5)
	Sfx.ui("whoosh", -6.0)
	if not _told:
		_told = true
		Run.captions.append("Watch the float. Press again the moment it goes under.")


func _stop() -> void:
	state = ""
	_i = -1
	_float.visible = false
	_line.visible = false


func _land() -> void:
	caught += 1
	_fly_t = 0.0
	_fish.visible = true
	_fish.position = _float.position
	var i := _i
	_stop()
	_i = i
	sea.ow.hero.play(&"slash", 3, 0.4)
	var lvl := Run.skill("fishing")
	Sfx.ui("pickup")
	if randf() < 0.07 and manual_bite < 0.0:
		var g := randi_range(8, 30)
		Run.data.gold += g
		Run.captions.append("%s  +%d garlic" % [BOOTS[randi() % BOOTS.size()], g])
		_fish.visible = false
	else:
		var n := 2 if randf() < clampf(0.05 + 0.01 * lvl, 0.0, 0.5) and manual_bite < 0.0 else 1
		Run.add_mat("herring", n)
		Run.captions.append("%s  (%d in the bag)" % ["A herring." if n == 1 else "Two herring, arguing.", Run.mat("herring")])
	Run.train("fishing", XP)
	Run.save()


func tick(dt: float) -> void:
	if _fly_t >= 0.0:  # the catch comes up out of the water and into the bag
		_fly_t += dt * 1.7
		var a: Vector3 = Vector3(PLACES[_i][1].x, Land.WATER_Y, PLACES[_i][1].y) if _i >= 0 else _fish.position
		_fish.position = a.lerp(sea.ow.hero_pos + Vector3.UP, clampf(_fly_t, 0.0, 1.0)) + Vector3.UP * 2.2 * sin(clampf(_fly_t, 0.0, 1.0) * PI)
		_fish.rotation += Vector3(9.0, 4.0, 0.0) * dt
		if _fly_t >= 1.0:
			_fly_t = -1.0
			_fish.visible = false
	if state == "":
		return
	var stand: Vector2 = PLACES[_i][0]
	if Vector2(sea.ow.hero_pos.x, sea.ow.hero_pos.z).distance_to(stand) > 3.4 or sea.ow.mover._amount > 0.3 or sea.ow.mover.airborne():
		_stop()
		return
	_t += dt
	var hand: Vector3 = sea.ow.hero_pos + Vector3(0, 1.5, 0)
	var at := Vector3(PLACES[_i][1].x, Land.WATER_Y, PLACES[_i][1].y)
	match state:
		"cast":
			var k := clampf(_t / 0.55, 0.0, 1.0)
			_float.position = hand.lerp(at, k) + Vector3.UP * 1.8 * sin(k * PI)
			if k >= 1.0:
				state = "wait"
				_t = 0.0
				Sfx.ui("splash_sea", -14.0)
		"wait":
			var nib := 0.05 if fmod(_t, 1.3) < 0.12 else 0.0  # it is looked at first
			_float.position = at + Vector3(0, 0.04 * sin(_t * 2.6) - nib, 0)
			if _t >= _long:
				state = "bite"
				_t = 0.0
				Sfx.ui("tell")
		"bite":
			_float.position = at + Vector3(0.1 * sin(_t * 31.0), -0.3 + 0.07 * sin(_t * 23.0), 0)
			if _t > BITE + 0.012 * Run.skill("fishing"):
				_stop()
				Run.captions.append("Gone, and it took the bait. It will tell the others.")
				return
	_float.visible = true
	_line.visible = true
	_line.position = (hand + _float.position) * 0.5
	_line.scale = Vector3(1, 1, maxf(0.05, hand.distance_to(_float.position)))
	_line.look_at_from_position(_line.position, _float.position + Vector3(0, 0.01, 0), Vector3.UP)
	_line.scale = Vector3(1, 1, maxf(0.05, hand.distance_to(_float.position)))


## What the prompt says at each of the places.
func verbs() -> void:
	for i in _ents.size():
		_ents[i].verb = "FISH" if state == "" or i != _i else "PULL!" if state == "bite" else "WAIT"

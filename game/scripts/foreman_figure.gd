extends "res://scripts/neil_figure.gd"
## The Night Foreman's body (docs/story/NEIL.md, "Clocking Off"): a temple bell on two wooden sandals, with a straw hat,
## a rota tucked in his rope belt and the log that struck him under one arm. Built on Neil's joints (neil_figure.gd):
## `_body` is all of him, `_chest` the bell, which swings on his hips, `_head` his hat, which lifts when he shouts, and the
## flippers are his arms. What lights up as he winds up is the arms and the log. A ring goes out from him on every blow.

const HIGH := 2.45
const WORK := {
	"sleep": {},
	"taunt": {"chest": Vector3(12, 0, 0), "head": Vector3(-14, 0, 0), "jaw": 1.0, "fl": 62.0, "fr": 24.0, "ax": Vector2(20, 60)},
	"windup0": {"chest": Vector3(4, -46, -8), "fr": 88.0, "fl": 20.0, "ax": Vector2(20, -20)},
	"windup1": {"chest": Vector3(4, 58, 10), "fr": 18.0, "fl": 70.0, "ax": Vector2(-20, 74)},
	"windup2": {"chest": Vector3(16, 0, 0), "body": Vector3(0, 0.12, 0.15), "fl": 24.0, "fr": 12.0, "ax": Vector2(158, 165)},
	"windup3": {"chest": Vector3(6, -30, 0), "body": Vector3(0, 0, 0.4), "fl": 30.0, "fr": 14.0, "ax": Vector2(60, -48)},
	"strike0": {"chest": Vector3(-10, 48, 8), "body": Vector3(0, 0, -0.25), "fr": 64.0, "fl": 24.0, "ax": Vector2(-20, 66)},
	"strike1": {"chest": Vector3(-10, -52, -8), "body": Vector3(0, 0, -0.25), "fr": 74.0, "fl": 24.0, "ax": Vector2(40, 40)},
	"strike2": {"chest": Vector3(-26, 0, 0), "body": Vector3(0, -0.06, -0.3), "fl": 14.0, "fr": 6.0, "ax": Vector2(52, 58)},
	"strike3": {"chest": Vector3(-14, 24, 0), "body": Vector3(0, 0, -0.6), "fl": 34.0, "fr": 4.0, "ax": Vector2(-30, 86)},
	"stagger": {"chest": Vector3(20, 0, 16), "head": Vector3(-10, 0, 14), "body": Vector3(0, 0, 0.3), "jaw": 0.6, "fl": 70.0, "fr": 50.0},
	"broken": {"chest": Vector3(-24, 0, 12), "head": Vector3(-18, 0, -12), "body": Vector3(0, -0.18, 0.1), "fl": 14.0, "fr": 14.0, "ax": Vector2(30, 24)},
	"guard": {"chest": Vector3(0, 0, 0), "fl": 30.0, "fr": 26.0, "ax": Vector2(84, 80)},
	"death": {"chest": Vector3(-6, 0, 5), "head": Vector3(-24, 0, 10), "body": Vector3(0, -0.4, 0.2), "jaw": 0.4, "fl": 22.0, "fr": 22.0, "ax": Vector2(14, 14)},
	# In retirement: sat down, with a line in the lake, or stood to attention by a cart.
	"fish": {"chest": Vector3(6, 0, 0), "head": Vector3(-8, 0, 0), "body": Vector3(0, -0.36, 0), "fl": 14.0, "fr": 10.0, "ax": Vector2(46, 62)},
	"mind": {"fl": 16.0, "fr": 12.0, "ax": Vector2(6, 26)},
}

var _legs: Array[Node3D] = []
var _ring: MeshInstance3D
var _brim: Node3D
var _line: Node3D
var _job := ""  # "fish" or "mind" once he is retired (neil.gd `_retired`)


func _poses() -> Dictionary:
	return WORK


func _build() -> void:
	_asleep = false
	var bronze := Color("#4F8A78")
	_hide = _mat(bronze)
	_tell = _mat(Color("#2C3557"))
	for m: StandardMaterial3D in [_hide, _tell]:
		m.emission_enabled = true
		m.emission = Color.BLACK
	var brass := _mat(Color("#D9A441"))
	var wood := _mat(Color("#8A6440"))
	var straw := _mat(Color("#C9AE74"))
	var ink := _mat(Color("#0D0F1A"))
	var red := _mat(Color("#D23A2A"))
	var paper := _mat(Color("#EFE7D2"), true)
	var weed := _mat(Color("#3E6B3C"))
	_body = _joint(self, Vector3.ZERO)

	# Two short legs in work trousers, on tall wooden sandals.
	for s in [-1.0, 1.0]:
		var l := _joint(_body, Vector3(0.24 * s, 0.62, 0))
		_add(l, _pipe([Vector3(0, 0.1, 0), Vector3(0, -0.12, 0), Vector3(0, -0.34, 0), Vector3(0, -0.4, 0)], [0.17, 0.18, 0.12, 0.09], 10), _mat(Color("#232A45")))
		_add(l, _ball(0.12), paper, Vector3(0, -0.41, -0.05), Vector3.ZERO, Vector3(0.9, 0.55, 1.4))
		var sole := BoxMesh.new()
		sole.size = Vector3(0.24, 0.05, 0.46)
		_add(l, sole, wood, Vector3(0, -0.48, -0.04))
		for z in [-0.17, 0.09]:
			var tooth := BoxMesh.new()
			tooth.size = Vector3(0.22, 0.12, 0.06)
			_add(l, tooth, wood, Vector3(0, -0.56, z))
		_legs.append(l)

	# The bell. Its lip hangs at his knees; bands of brass, four rows of studs, and the lotus where the log used to land.
	_chest = _joint(_body, Vector3(0, 0.56, 0))
	_add(_chest, MeshKit.lathe([[0.50, 0.02], [0.66, 0.0], [0.67, 0.08], [0.61, 0.16], [0.585, 0.5], [0.565, 0.9], [0.53, 1.12], [0.42, 1.28], [0.24, 1.36], [0.02, 1.38]], 24), _hide)
	_add(_chest, MeshKit.lathe([[0.01, 0.05], [0.52, 0.04]], 24), ink, Vector3.ZERO, Vector3(180, 0, 0), Vector3.ONE, false)
	for b: Array in [[0.62, 0.2, 0.028], [0.6, 0.52, 0.022], [0.585, 0.9, 0.022]]:
		var hoop := TorusMesh.new()
		hoop.inner_radius = b[0] - b[2]
		hoop.outer_radius = b[0] + b[2]
		hoop.rings = 26
		hoop.ring_segments = 6
		_add(_chest, hoop, brass, Vector3(0, b[1], 0), Vector3.ZERO, Vector3.ONE, false)
	for i in 12:
		var a := TAU * i / 12.0 + TAU / 24.0
		if absf(wrapf(a, -PI, PI)) < 0.5:
			continue  # his face is there
		for y in [0.99, 1.09]:
			_add(_chest, _ball(0.042), brass, Vector3(sin(a) * (0.56 if y < 1.0 else 0.535), y, -cos(a) * (0.56 if y < 1.0 else 0.535)), Vector3.ZERO, Vector3.ONE, false)
	# The crack he sank with, down one side.
	_add(_chest, _pipe([Vector3(0.42, 0.9, -0.42), Vector3(0.36, 0.78, -0.47), Vector3(0.43, 0.68, -0.42), Vector3(0.39, 0.55, -0.47), Vector3(0.43, 0.42, -0.44)], [0.004, 0.016, 0.012, 0.018, 0.004], 5), ink, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)

	# His face: a slot with two lamps in it, brows, and a moustache of pond weed.
	_add(_chest, _ball(0.3), ink, Vector3(0, 1.0, -0.42), Vector3.ZERO, Vector3(1.05, 0.34, 0.5), false)
	var lamp := _mat(Color("#FFB347"))
	lamp.emission_enabled = true
	lamp.emission = Color("#FF8A2A")
	lamp.emission_energy_multiplier = 1.6
	for s in [-1.0, 1.0]:
		_add(_chest, _ball(0.062), lamp, Vector3(0.13 * s, 1.0, -0.56), Vector3.ZERO, Vector3(1.0, 0.8, 0.5), false)
		_add(_chest, _pipe([Vector3(0.05 * s, 1.07, -0.585), Vector3(0.16 * s, 1.115, -0.57), Vector3(0.29 * s, 1.09, -0.5)], [0.02, 0.036, 0.012], 6), weed)
		_add(_chest, _pipe([Vector3(0.0, 0.88, -0.6), Vector3(0.12 * s, 0.89, -0.62), Vector3(0.24 * s, 0.8, -0.58), Vector3(0.29 * s, 0.62, -0.57), Vector3(0.27 * s, 0.52, -0.6)], [0.045, 0.062, 0.05, 0.032, 0.006], 7), weed)

	# The rope belt with the rota in it, and a tally on a string.
	var belt := TorusMesh.new()
	belt.inner_radius = 0.575
	belt.outer_radius = 0.68
	belt.rings = 26
	belt.ring_segments = 8
	_add(_chest, belt, red, Vector3(0, 0.36, 0))
	for r: Array in [[-0.42, 0.3, 0.42, 5.0], [0.34, 0.24, 0.34, -7.0], [0.95, 0.2, 0.36, 4.0], [-1.15, 0.22, 0.4, -5.0]]:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(r[1], r[2])
		var hung := _joint(_chest, Vector3(sin(r[0]) * 0.7, 0.3, -cos(r[0]) * 0.7))
		hung.rotation = Vector3(0, PI - r[0], deg_to_rad(r[3]))
		_add(hung, sheet, paper, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
		for k in 4:
			var row := QuadMesh.new()
			row.size = Vector2(r[1] * (0.7 if k < 3 else 0.4), 0.018)
			_add(hung, row, ink if k < 3 else red, Vector3(0, r[2] * (0.3 - 0.2 * k), 0.006), Vector3.ZERO, Vector3.ONE, false)

	# Arms: wide sleeves and brass fists. The right one holds the log.
	for s in [-1.0, 1.0]:
		var f := _joint(_chest, Vector3(0.56 * s, 1.0, 0))
		_add(f, _pipe([Vector3(-0.08 * s, 0.03, 0), Vector3(0.06 * s, 0.0, 0), Vector3(0.12 * s, -0.26, 0), Vector3(0.14 * s, -0.5, 0), Vector3(0.14 * s, -0.53, 0)], [0.1, 0.16, 0.18, 0.22, 0.1], 12, 0.8, 1.0), _tell)
		_add(f, _ball(0.115), brass, Vector3(0.14 * s, -0.6, 0))
		_flip[s] = f
	var log_ := _joint(_flip[1.0], Vector3(0.14, -0.62, 0))
	_add(log_, _pipe([Vector3(0, 0, 0.5), Vector3(0, 0, 0.48), Vector3(0, 0, -1.08), Vector3(0, 0, -1.1)], [0.01, 0.1, 0.13, 0.01], 12), wood)
	for z in [-0.98, -0.82, 0.34]:
		var bind := TorusMesh.new()
		bind.inner_radius = 0.1
		bind.outer_radius = 0.155
		bind.rings = 14
		bind.ring_segments = 6
		_add(log_, bind, red, Vector3(0, 0, z), Vector3(90, 0, 0), Vector3.ONE, false)
	_line = _joint(log_, Vector3(0, 0, -1.05))
	_add(_line, _pipe([Vector3.ZERO, Vector3(0, -0.5, -0.12), Vector3(0, -1.3, -0.2)], [0.008, 0.008, 0.008], 4), paper, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add(_line, _ball(0.05), red, Vector3(0, -1.3, -0.2))
	_line.visible = false

	# The hat, and the loop he hung by poking out of the top of it.
	_head = _joint(_chest, Vector3(0, 1.3, 0))
	_brim = _joint(_head, Vector3.ZERO)
	_add(_brim, MeshKit.lathe([[0.78, -0.08], [0.8, -0.06], [0.5, 0.12], [0.2, 0.29], [0.02, 0.33]], 22), straw)
	for k: Array in [[0.63, 0.045], [0.37, 0.2]]:
		var stitch := TorusMesh.new()
		stitch.inner_radius = k[0] - 0.012
		stitch.outer_radius = k[0] + 0.016
		stitch.rings = 22
		stitch.ring_segments = 5
		_add(_brim, stitch, wood, Vector3(0, k[1], 0), Vector3.ZERO, Vector3.ONE, false)
	var loop := TorusMesh.new()
	loop.inner_radius = 0.07
	loop.outer_radius = 0.13
	loop.rings = 14
	loop.ring_segments = 7
	_add(_brim, loop, _hide, Vector3(0, 0.38, 0), Vector3(90, 0, 0))
	_jaw = _joint(_brim, Vector3.ZERO)  # Neil's jaw is his hat: `_process` lifts it by this joint's turn

	var tall := _add(self, _ball(0.01), ink, Vector3(0, HIGH, 0), Vector3.ZERO, Vector3.ONE, false)
	tall.layers = 0

	# The ring that goes out when he strikes.
	var wave := TorusMesh.new()
	wave.inner_radius = 0.93
	wave.outer_radius = 1.0
	wave.rings = 32
	wave.ring_segments = 5
	var glow := Mats.fresh({"albedo_color": Color("#FFD98A"), "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA})
	_ring = _add(self, wave, glow, Vector3(0, 1.1, 0), Vector3.ZERO, Vector3.ONE, false)
	_ring.visible = false
	_pose("", 0.0)
	if Run.Quality.land():  # modelled parts on the desktop tier, as Neil has
		(load("res://land/neil_parts.gd") as GDScript).call(&"foreman", self)


func dress() -> void:
	pass


## `job`: "fish" or "mind".
func retire(job: String) -> void:
	_job = job
	_line.visible = job == "fish"
	_pose(job, 0.0)


func _process(delta: float) -> void:
	if _body == null:
		return
	_t += delta * (1.0 + _walk * 3.0)
	# He hangs from habit: the bell is never quite still, and the hat follows it late.
	var k := 1.0 if _job == "" else 0.5
	_body.rotation.z = deg_to_rad(1.6 * k * sin(_t * 1.7))
	_brim.rotation = Vector3(deg_to_rad(1.5) * sin(_t * 1.7 - 0.9), 0.0, deg_to_rad(-2.6) * k * sin(_t * 1.7 - 0.7))
	_brim.position.y = 0.012 * sin(_t * 3.4) + absf(_jaw.rotation_degrees.x) * 0.16
	for i in _legs.size():
		_legs[i].rotation.x = 0.5 * _walk * sin(_t * 3.0 + PI * i)
		# Sat down to fish, his legs go out in front.
		if _job == "fish" or _now == "death":
			_legs[i].rotation.x = 1.25
	if _line.visible:
		_line.global_rotation = Vector3(0.05 * sin(_t * 1.1), global_rotation.y, 0.05 * sin(_t * 0.8))


func play(action: StringName, dir: int = 0, duration: float = 0.3) -> void:
	super(action, dir, duration)
	if action in [&"strike", &"slash", &"finisher", &"hit", &"taunt"]:
		_wave(1.9 if action != &"hit" else 1.2)


func _wave(size: float) -> void:
	if _ring == null:
		return
	_ring.visible = true
	_ring.scale = Vector3(0.7, 1.0, 0.7)
	var m := _ring.material_override as StandardMaterial3D
	m.albedo_color.a = 0.75
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_ring, "scale", Vector3(size, 1.0, size), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(func() -> void: _ring.visible = false)


func get_clash_point() -> Vector3:
	return global_transform * Vector3(0, 1.45, -0.75)

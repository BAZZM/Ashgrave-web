extends FighterVisual
## Neil the Seal's body (neil.gd): an elephant seal in a shrine rope and a red headband, built here in code because the
## people's skeleton has no flippers. Joints: `_body` slides, hops and rolls all of him; `_chest` is all that rears up, on the
## front of the belly; `_head` nods on it, `_jaw` opens; a front flipper hangs from each side of the chest. The parts that
## strike (flippers, nose) wear `_tell`, which lights up as he winds up. He faces -Z, as every figure does.
## Until something is played on him he is asleep.

const Mats := preload("res://scripts/mats.gd")
const HIDE := Color("#69768F")
const DARK := Color("#46506E")
const BELLY := Color("#B4B6B4")
const TOP := 2.15

## chest, head: degrees. body: metres. fl, fr: how far each flipper is lifted, degrees; ax: how far each is swung forward. jaw: degrees. roll: of all of him.
const REST := {"chest": Vector3.ZERO, "head": Vector3.ZERO, "body": Vector3.ZERO, "fl": 0.0, "fr": 0.0, "ax": Vector2.ZERO, "jaw": 0.0, "roll": 0.0}
const POSES := {
	"sleep": {"chest": Vector3(-74, 0, 0), "head": Vector3(66, 0, 9), "fl": 12.0, "fr": 12.0},
	"taunt": {"chest": Vector3(16, 0, 0), "head": Vector3(34, 0, 0), "jaw": 34.0, "fl": 30.0, "fr": 30.0},
	"windup0": {"chest": Vector3(6, -42, -10), "head": Vector3(4, -14, 0), "body": Vector3(0, 0, 0.15), "fr": 105.0},
	"windup1": {"chest": Vector3(6, 42, 10), "head": Vector3(4, 14, 0), "body": Vector3(0, 0, 0.15), "fl": 105.0},
	"windup2": {"chest": Vector3(30, 0, 0), "head": Vector3(-14, 0, 0), "body": Vector3(0, 0.3, 0.25), "fl": 120.0, "fr": 120.0, "jaw": 14.0},
	"windup3": {"chest": Vector3(18, 0, 0), "head": Vector3(-24, 0, 0), "body": Vector3(0, 0, 0.55), "fl": 20.0, "fr": 20.0},
	"strike0": {"chest": Vector3(-24, 46, 12), "head": Vector3(12, 16, 0), "body": Vector3(0, 0, -0.35), "fr": 70.0, "jaw": 12.0},
	"strike1": {"chest": Vector3(-24, -46, -12), "head": Vector3(12, -16, 0), "body": Vector3(0, 0, -0.35), "fl": 70.0, "jaw": 12.0},
	"strike2": {"chest": Vector3(-58, 0, 0), "head": Vector3(40, 0, 0), "body": Vector3(0, -0.04, -0.3), "fl": 40.0, "fr": 40.0, "jaw": 20.0},
	"strike3": {"chest": Vector3(-40, 0, 0), "head": Vector3(34, 0, 0), "body": Vector3(0, 0, -0.75), "fl": 10.0, "fr": 10.0, "jaw": 30.0},
	"stagger": {"chest": Vector3(20, 0, 20), "head": Vector3(12, 20, 14), "body": Vector3(0, 0, 0.35), "fl": 60.0, "fr": 15.0, "jaw": 18.0},
	"broken": {"chest": Vector3(-52, 0, 8), "head": Vector3(10, 0, 16), "body": Vector3(0, -0.05, 0.1), "fl": 24.0, "fr": 24.0, "jaw": 12.0},
	"guard": {"chest": Vector3(8, 0, 0), "head": Vector3(-20, 0, 0), "fl": 74.0, "fr": 74.0},
	"slide": {"chest": Vector3(-80, 0, 0), "head": Vector3(62, 0, 0), "fl": 78.0, "fr": 78.0, "jaw": 26.0},
	"death": {"chest": Vector3(-66, 0, 0), "head": Vector3(48, 0, 0), "body": Vector3(0, 0.98, 0.3), "fl": 70.0, "fr": 70.0, "jaw": 10.0, "roll": 172.0},
}

var _body: Node3D
var _chest: Node3D
var _head: Node3D
var _jaw: Node3D
var _flip := {}
var _plain: Array[MeshInstance3D] = []
var _mats := {}
var _hide: StandardMaterial3D
var _tell: StandardMaterial3D
var _snore: Array[Label3D] = []
var _rope: Array[Node3D] = []
var _rota: Array[Node3D] = []
var _note: Node3D
var _hat: Node3D
var _tw: Tween
var _hop: Tween
var _asleep := true
var _t := 0.0
var _walk := 0.0
var _pace := 1.0
var _now := ""


func configure(cfg: Dictionary) -> void:
	scale = Vector3.ONE * float(cfg.get("scale", 1.0))
	if _body == null:
		_build()


func _mat(c: Color, both := false) -> StandardMaterial3D:
	return Mats.fresh({"albedo_color": c, "roughness": 0.8, "cull_mode": BaseMaterial3D.CULL_DISABLED if both else BaseMaterial3D.CULL_BACK})


func _add(to: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, size := Vector3.ONE, ink := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = size
	if ink and Mats.cel():
		mi.material_overlay = Mats.shaded("celhull", {"width": 0.024, "far_k": 3.5}, "neil|ink")
	to.add_child(mi)
	return mi


## A shape that a modelled part may take the place of (`_model`).
func _shape(to: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, size := Vector3.ONE, ink := true) -> void:
	_plain.append(_add(to, m, mat, pos, rot, size, ink))


func _joint(to: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	to.add_child(n)
	return n


static func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 14
	s.rings = 8
	return s


static func _pipe(pts: Array, radii: Array, segs := 14, sx := 1.0, sz := 1.0) -> ArrayMesh:
	return MeshKit.tube(PackedVector3Array(pts), PackedFloat32Array(radii), segs, sx, sz)


func _build() -> void:
	_hide = _mat(HIDE)
	_tell = _mat(DARK)
	for m: StandardMaterial3D in [_hide, _tell]:
		m.emission_enabled = true
		m.emission = Color.BLACK
	var belly := _mat(BELLY)
	var ink := _mat(Color("#0D0F1A"))
	var red := _mat(Color("#D23A2A"))
	var rope := _mat(Color("#D9A441"))
	var paper := _mat(Color("#EFE7D2"), true)
	_body = _joint(self, Vector3.ZERO)

	# What lies on the ground: the great belly, and the tail with its two flukes.
	_shape(_body, _pipe([Vector3(0, 0.5, -0.42), Vector3(0, 0.52, -0.3), Vector3(0, 0.55, 0.05), Vector3(0, 0.54, 0.6), Vector3(0, 0.42, 1.2), Vector3(0, 0.27, 1.75), Vector3(0, 0.17, 2.15), Vector3(0, 0.15, 2.25)],
		[0.02, 0.4, 0.56, 0.56, 0.43, 0.27, 0.13, 0.02], 18, 1.14, 1.0), _hide)
	for s in [-1.0, 1.0]:
		_shape(_body, _pipe([Vector3.ZERO, Vector3(0.1 * s, 0, 0.14), Vector3(0.24 * s, 0, 0.4), Vector3(0.32 * s, 0.02, 0.62), Vector3(0.33 * s, 0.02, 0.66)],
			[0.05, 0.13, 0.17, 0.1, 0.01], 10, 1.0, 0.32), _tell, Vector3(0.02 * s, 0.13, 2.1))
	# Old scars, as such seals have.
	for r: Array in [[Vector3(0.5, 0.82, 0.5), 24.0], [Vector3(0.44, 0.86, 0.72), 30.0], [Vector3(-0.47, 0.84, 0.95), -28.0]]:
		_shape(_body, _ball(0.1), belly, r[0], Vector3(0, r[1], -38.0 * signf(r[0].x)), Vector3(0.3, 0.16, 1.5), false)

	# What rears up: chest and neck in one, the pale front let into it.
	_chest = _joint(_body, Vector3(0, 0.5, -0.05))
	_shape(_chest, _pipe([Vector3(0, -0.42, 0.02), Vector3(0, -0.3, 0.0), Vector3(0, 0.0, -0.02), Vector3(0, 0.42, -0.1), Vector3(0, 0.82, -0.16), Vector3(0, 1.12, -0.2), Vector3(0, 1.3, -0.2)],
		[0.05, 0.42, 0.55, 0.47, 0.35, 0.29, 0.12], 18, 1.08, 1.0), _hide)
	_shape(_chest, _pipe([Vector3(0, -0.3, 0), Vector3(0, -0.1, -0.03), Vector3(0, 0.35, -0.1), Vector3(0, 0.72, -0.15), Vector3(0, 0.86, -0.17)],
		[0.05, 0.3, 0.33, 0.2, 0.03], 14, 1.0, 1.0), belly, Vector3(0, 0.0, -0.21))
	for s in [-1.0, 1.0]:
		var f := _joint(_chest, Vector3(0.46 * s, 0.2, -0.12))
		_shape(f, _pipe([Vector3(-0.08 * s, 0.05, 0), Vector3(0.04 * s, -0.02, 0), Vector3(0.18 * s, -0.24, -0.03), Vector3(0.27 * s, -0.52, -0.07), Vector3(0.3 * s, -0.72, -0.12), Vector3(0.3 * s, -0.76, -0.13)],
			[0.06, 0.16, 0.2, 0.17, 0.1, 0.01], 10, 0.42, 1.0), _tell)
		_flip[s] = f

	# A shrine rope with its paper: somebody took him for a god, or hoped he was one.
	var torus := TorusMesh.new()
	torus.inner_radius = 0.33
	torus.outer_radius = 0.47
	torus.rings = 20
	torus.ring_segments = 8
	_rope.append(_add(_chest, torus, rope, Vector3(0, 0.76, -0.15), Vector3(-10, 0, 0)))
	for i in 5:
		var a := deg_to_rad(-64.0 + 32.0 * i)
		var strip := _joint(_chest, Vector3(sin(a) * 0.45, 0.68, -0.17 - cos(a) * 0.45))
		strip.rotation.y = -a
		_rope.append(strip)
		_rota.append(strip)
		for k in 3:
			var q := QuadMesh.new()
			q.size = Vector2(0.09, 0.1)
			_add(strip, q, paper, Vector3(0.028 * (1.0 if k % 2 == 0 else -1.0), -0.05 - 0.09 * k, -0.012 * k), Vector3.ZERO, Vector3.ONE, false)

	# The paper Sister Wren writes him when he keeps the rope (the quest neil_rope): LET HIM LIE.
	# One on his front, for when he sits up, and one on each side off the rope, turned
	# half to the front so that it reads from there and from beside him when he lies down.
	_note = _joint(_chest, Vector3.ZERO)
	for at: Transform3D in [Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.55, -0.7)),
			Transform3D(Basis(Vector3(-0.71, 0.71, 0), Vector3.BACK, Vector3(0.71, 0.71, 0)), Vector3(0.68, 0.6, 0.0)),
			Transform3D(Basis(Vector3(-0.71, -0.71, 0), Vector3.BACK, Vector3(-0.71, 0.71, 0)), Vector3(-0.68, 0.6, 0.0))]:
		var hung := _joint(_note, Vector3.ZERO)
		hung.transform = at
		var sheet := QuadMesh.new()
		sheet.size = Vector2(0.6, 0.4)
		_add(hung, sheet, paper, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
		var words := Label3D.new()
		words.text = "LET\nHIM LIE"
		words.font = (load("res://scripts/brush.gd") as GDScript).call(&"font")
		words.font_size = 48
		words.pixel_size = 0.003
		words.modulate = Color("#0D0F1A")
		words.outline_size = 0
		words.position.z = 0.012
		hung.add_child(words)

	_head = _joint(_chest, Vector3(0, 1.22, -0.2))
	_shape(_head, _ball(0.32), _hide, Vector3(0, 0.06, -0.04), Vector3.ZERO, Vector3(1.0, 0.92, 1.12))
	# The nose that such a seal is named for: out over the mouth, then down.
	_shape(_head, _pipe([Vector3(0, 0.1, -0.2), Vector3(0, 0.13, -0.34), Vector3(0, 0.1, -0.52), Vector3(0, 0.0, -0.63), Vector3(0, -0.12, -0.64), Vector3(0, -0.16, -0.63)],
		[0.08, 0.17, 0.16, 0.135, 0.1, 0.02], 14, 1.05, 1.0), _tell)
	_jaw = _joint(_head, Vector3(0, -0.08, -0.14))
	_shape(_jaw, _pipe([Vector3(0, 0, 0.06), Vector3(0, -0.02, -0.04), Vector3(0, -0.04, -0.24), Vector3(0, -0.03, -0.32)], [0.08, 0.16, 0.11, 0.01], 12, 1.1, 0.7), belly)
	_shape(_jaw, _ball(0.1), red, Vector3(0, 0.035, -0.12), Vector3.ZERO, Vector3(0.9, 0.35, 1.4), false)
	for s in [-1.0, 1.0]:
		_shape(_head, _ball(0.13), belly, Vector3(0.12 * s, -0.03, -0.36), Vector3.ZERO, Vector3(1.0, 0.8, 1.0))
		_shape(_head, _ball(0.075), ink, Vector3(0.2 * s, 0.14, -0.27), Vector3.ZERO, Vector3.ONE, false)
		_shape(_head, _ball(0.022), paper, Vector3(0.225 * s, 0.175, -0.335), Vector3.ZERO, Vector3.ONE, false)
		for k in 3:
			_add(_head, _pipe([Vector3.ZERO, Vector3(0.2 * s, -0.01 - 0.03 * k, 0.0), Vector3(0.36 * s, -0.08 - 0.06 * k, 0.03)], [0.009, 0.007, 0.002], 4), paper,
				Vector3(0.2 * s, -0.01 - 0.03 * k, -0.4), Vector3.ZERO, Vector3.ONE, false)
	var band := TorusMesh.new()
	band.inner_radius = 0.29
	band.outer_radius = 0.345
	band.rings = 20
	band.ring_segments = 6
	_add(_head, band, red, Vector3(0, 0.215, 0.0), Vector3(14, 0, 0), Vector3(0.96, 1.5, 1.04))
	for s in [-1.0, 1.0]:
		_add(_head, _pipe([Vector3.ZERO, Vector3(0.05 * s, -0.04, 0.14), Vector3(0.1 * s, -0.16, 0.24), Vector3(0.13 * s, -0.3, 0.28)], [0.03, 0.05, 0.05, 0.03], 6, 1.0, 0.3), red, Vector3(0, 0.14, 0.32))

	# The union's hat (the quest neil_union): a flat cap, far too small, over one eye.
	_hat = _joint(_head, Vector3(0.05, 0.33, -0.05))
	_hat.rotation_degrees = Vector3(-6, 0, -13)
	var tweed := _mat(Color("#6B5A48"))
	_add(_hat, _ball(0.21), tweed, Vector3(0, 0.03, 0.02), Vector3.ZERO, Vector3(1.0, 0.42, 1.1))
	_add(_hat, _ball(0.17), _mat(Color("#54463A")), Vector3(0, 0.0, -0.18), Vector3(12, 0, 0), Vector3(1.0, 0.16, 0.85))
	_add(_hat, _ball(0.03), tweed, Vector3(0, 0.125, 0.02))
	_add(_hat, _ball(0.035), rope, Vector3(0.13, 0.05, -0.12), Vector3.ZERO, Vector3(1, 1, 0.4), false)  # the badge

	# The duel's camera measures a figure by its highest mesh (duel_fit.gd): this one stands for his full height whatever
	# pose he is met in, and no camera draws it.
	var tall := _add(self, _ball(0.01), ink, Vector3(0, TOP, 0), Vector3.ZERO, Vector3.ONE, false)
	tall.layers = 0
	for i in 3:
		var z := Label3D.new()
		z.text = "z"
		z.font = (load("res://scripts/brush.gd") as GDScript).call(&"font")
		z.font_size = 64
		z.pixel_size = 0.005
		z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		z.modulate = Color("#EFE7D2")
		z.outline_modulate = Color("#0D0F1A")
		z.outline_size = 14
		add_child(z)
		_snore.append(z)
	dress()
	_pose("sleep", 0.0)
	_mats = {"n_hide": _hide, "n_tell": _tell, "n_belly": belly, "n_ink": ink, "n_red": red, "n_pale": paper, "n_rope": rope, "n_rope2": _mat(Color("#A87B32"))}
	_model()


## On the desktop tier modelled parts (land/neil_parts.gd) take the place of the plain shapes, on the same joints, as soon as
## the pack they are in is here. A phone keeps the shapes.
func _model() -> void:
	if _plain.is_empty() or not Run.Quality.land():
		return
	for m in _plain:
		m.queue_free()
	_plain.clear()
	_rope[0].mesh = null   # stays, with the modelled rope under it, for `dress`
	for strip in _rota:   # clear of the fuller chest
		strip.rotation.x = 0.42
		strip.position += strip.basis.z * -0.03
	(load("res://land/neil_parts.gd") as GDScript).call(&"hang", {"rope": _rope[0], "body": _body, "chest": _chest, "head": _head, "jaw": _jaw, "flipper": _flip}, _mats,
		Mats.shaded("celhull", {"width": 0.024, "far_k": 3.5}, "neil|ink") if Mats.cel() else null)


## What he wears and says, by how his story stands: the rope and its rota until it is settled, then neither, or the rope
## with one new paper. Until then he counts gates in his sleep.
func dress() -> void:
	var at := int(Quests.state("neil_rope").get("step", 0))
	var over: bool = at > 2 or Quests.cond("quest:neil_rope")
	var kept := Quests.cond("flag:neil_rope=keep")
	for n in _rope:
		n.visible = not over or kept
	for n in _rota:
		n.visible = not over
	_note.visible = over and kept
	_hat.visible = Quests.cond("quest:neil_union") or Quests.active("neil_union") and int(Quests.state("neil_union").get("step", 0)) > 3
	_snore[1].text = "z" if over else "heave"


func _process(delta: float) -> void:
	if _body == null:
		return
	_t += delta * (1.0 + _walk * 5.0 * _pace)
	var breath := sin(_t * (1.3 if _asleep else 2.4))
	var k := 0.035 if _asleep else 0.014
	_body.scale = Vector3(1.0 + k * breath, 1.0 + k * breath + absf(sin(_t)) * 0.06 * _walk, 1.0 - absf(sin(_t)) * 0.05 * _walk)
	for i in _snore.size():
		var z := _snore[i]
		z.visible = _asleep
		if _asleep:
			var u := fposmod(_t * 0.22 + i / 3.0, 1.0)
			z.position = Vector3(0.25 + 0.5 * u + 0.08 * sin(_t * 2.0 + i), 0.75 + 1.3 * u, -1.35)
			z.scale = Vector3.ONE * (0.5 + 1.1 * u)
			z.modulate.a = sin(u * PI)
			z.outline_modulate.a = z.modulate.a


## The poses by name; the Night Foreman (foreman_figure.gd) has his own.
func _poses() -> Dictionary:
	return POSES


func _pose(name_: String, t: float, ease_type := Tween.EASE_OUT) -> void:
	var p: Dictionary = REST.duplicate()
	p.merge(_poses().get(name_, {}), true)
	_now = name_
	if _tw != null:
		_tw.kill()
	var to := [[_chest, "rotation_degrees", p.chest], [_head, "rotation_degrees", p.head], [_body, "position", p.body], [_body, "rotation_degrees", Vector3(0, 0, p.roll)],
		[_jaw, "rotation_degrees", Vector3(-float(p.jaw), 0, 0)], [_flip[-1.0], "rotation_degrees", Vector3(p.ax.x, 0, -float(p.fl))], [_flip[1.0], "rotation_degrees", Vector3(p.ax.y, 0, float(p.fr))]]
	if t <= 0.0:
		for r: Array in to:
			(r[0] as Node3D).set(r[1], r[2])
		return
	_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(ease_type)
	for r: Array in to:
		_tw.tween_property(r[0], r[1], r[2], t)


func play(action: StringName, dir: int = 0, duration: float = 0.3) -> void:
	if _body == null:
		return
	_asleep = false
	if _hop != null:
		_hop.kill()
		_hop = null
		position.y = _floor
	match action:
		&"idle", &"recover", &"land":
			_light(_tell, Color.BLACK, 0.15)
			_pose("", maxf(duration, 0.3), Tween.EASE_IN_OUT)
		&"taunt", &"victory":
			_pose("taunt", 0.4)
		&"windup", &"aim", &"cast":
			_pose("windup%d" % (clampi(dir, 0, 3) if action == &"windup" else 3), maxf(duration, 0.05))
		&"feint":
			_pose("guard", maxf(duration, 0.05))
		&"strike", &"slash", &"finisher", &"shoot":
			_light(_tell, Color.BLACK, 0.3)
			_pose("strike%d" % clampi(dir, 0, 3), clampf(duration, 0.05, 0.16), Tween.EASE_IN)
		&"leap":
			# The ground slam: all of him leaves the ground, and lands `duration` seconds from now.
			_floor = position.y
			_pose("windup2", duration * 0.5)
			_hop = create_tween()
			_hop.tween_interval(duration * 0.45)
			_hop.tween_property(self, "position:y", _floor + 1.7, duration * 0.33).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_hop.tween_property(self, "position:y", _floor, duration * 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		&"hit":
			var back := _now
			_chest.rotation_degrees += Vector3(9.0, 12.0 * dir, 8.0 * dir)
			_pose(back, 0.25)
		&"stagger", &"broken", &"death":
			_light(_tell, Color.BLACK, 0.1)
			_pose(String(action), 0.9 if action == &"death" else 0.25)
		_:
			_pose("guard", 0.1)


var _floor := 0.0


func _light(m: StandardMaterial3D, c: Color, t: float) -> void:
	var tw := create_tween()
	tw.tween_property(m, "emission", c, maxf(t, 0.01))


func set_tell(color: Color, t: float) -> void:
	if _tell != null:
		_light(_tell, color * 0.8, t)


func flash(color: Color) -> void:
	if _hide != null:
		_hide.emission = color
		_light(_hide, Color.BLACK, 0.2)


func set_walk(amount: float) -> void:
	_walk = clampf(amount, 0.0, 1.0)


func set_pace(mult: float) -> void:
	_pace = clampf(mult, 1.0, 2.5)


func get_clash_point() -> Vector3:
	return global_transform * Vector3(0, 1.05, -0.45)

extends Node3D
## SNOT ROCKET (docs/MAC.md): Mac sneezes himself into a green and yellow jet with his own face for a nose, backs off like a
## stone in a sling, and flies at the hero. mac_fight.gd makes one and tells it when the blow winds up, lands, misses or is
## broken off; the blow itself is a plain slam (attack flags "hs": a dodge avoids it, a guard does not), so the duel times it
## and this only draws it. The plane is models/wpn_snot_rocket.glb (tools/mac_parts.py `rocket`), fetched as the figures' pieces
## are; until it is here `ready_to_fly` is false and he fights without it.

const Mats := preload("res://scripts/mats.gd")
const Looks := preload("res://scripts/look.gd")
const FILE := "wpn_snot_rocket.glb"
const GREEN := Color("#8FD633")
## Shares of the wind-up: the sneeze, then the pull back, then the dive.
const SNEEZE := 0.27
const DIVE := 0.64
const SIZE := 0.8
const FAR := Vector3(1.3, 1.5, -4.6)
const WINDS := [Vector3(1.12, -0.36, -1.5), Vector3(-1.12, -0.36, -1.5)]

var d: Duel
var plane: Node3D
var flying := false
var _out := false  # the plane is in the air, and he is in it
var _past := -1.0  # seconds since it went by
var _way := Vector3.ZERO
var _trails: Array[CPUParticles3D] = []
var _burst: CPUParticles3D
var _splat: Control


func _ready() -> void:
	(load("res://scripts/mj_figure.gd") as GDScript).call(&"_fetch_file", FILE, _arrived)


func _arrived() -> void:
	if not is_inside_tree() or plane != null:
		return
	plane = (load("res://scripts/mj_figure.gd") as GDScript).call(&"_scene", FILE)
	if plane == null:
		return
	for m: MeshInstance3D in plane.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			var img := Image.create(1, 1, false, Image.FORMAT_RGB8)
			img.fill(src.albedo_color)
			var mat := Mats.fresh_shaded("mjcel", {"tex": ImageTexture.create_from_image(img)})
			if Mats.cel() and not src.resource_name.begins_with("fine_"):
				mat.next_pass = Looks.hull(0.0)
			m.set_surface_override_material(i, mat)
	plane.scale = Vector3.ONE * SIZE
	plane.visible = false
	add_child(plane)
	for at: Vector3 in WINDS:
		var p := _drops(26, 0.55)
		p.position = at
		p.local_coords = false
		p.direction = Vector3(0, 0.1, -1)
		p.spread = 14.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 2.6
		plane.add_child(p)
		_trails.append(p)
	_burst = _drops(34, 0.7)
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.spread = 180.0
	_burst.initial_velocity_min = 2.0
	_burst.initial_velocity_max = 6.0
	add_child(_burst)


## Green drops that shrink as they go.
func _drops(n: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = n
	p.lifetime = life
	p.gravity = Vector3(0, -5, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	var ball := SphereMesh.new()
	ball.radius = 0.09
	ball.height = 0.18
	ball.radial_segments = 8
	ball.rings = 4
	ball.material = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": GREEN}, "mac|snot")
	p.mesh = ball
	return p


func ready_to_fly() -> bool:
	return plane != null and not flying and _past < 0.0


func begin() -> void:
	flying = true
	_out = false


## Each tick of the wind-up. Everything follows the blow's own clock, so a pause or slow motion holds the plane too.
func follow() -> void:
	var u := clampf(1.0 - d.e_timer / maxf(d.windup_total, 0.01), 0.0, 1.0)
	if u < SNEEZE:
		return
	var foe := d.enemy.position + Vector3(0, 1.5, 0)
	var hero := d.player_home + Vector3(0.1, 1.25, -0.3)
	if not _out:
		_out = true
		d.enemy.visible = false
		plane.visible = true
		_poof(foe)
		for p in _trails:
			p.emitting = true
		d.sfx.play("leap", 0.0, 0.0, 0.8)
		d.sfx.play("spell_fire", -2.0, 0.0, 0.7)
		d.hud.banner("SNOT ROCKET", GREEN, 1.3)
		d._shake = maxf(d._shake, 0.5)
	var far := foe + FAR
	var at: Vector3
	if u < DIVE:  # nose to the hero all the way back: a stone in a sling
		var k := (u - SNEEZE) / (DIVE - SNEEZE)
		at = foe.lerp(far, 1.0 - pow(1.0 - k, 2.4))
		at.y += sin(k * PI) * 0.8
	else:
		var k := (u - DIVE) / (1.0 - DIVE)
		at = far.lerp(hero, k * k)
	var aim := hero - at
	if aim.length() > 1.0:
		_way = aim.normalized()
	_set(at, sin(u * 17.0) * 0.22 * (1.0 - u))


func _set(at: Vector3, roll: float) -> void:
	# The model's nose is at +z.
	plane.transform = Transform3D((Basis.looking_at(-_way, Vector3.UP) * Basis(Vector3.BACK, roll)).scaled(Vector3.ONE * SIZE), at)


## The blow is over. "hit": it burst on the hero. "miss": it goes by, and he drops out of the sky. "down": brought
## out of the air. "": broken off.
func over(how: String) -> void:
	if not flying:
		return
	flying = false
	if not _out:
		return
	if how == "miss":
		_past = 0.0
		return
	if how == "hit":
		_poof(d.player.get_clash_point())
		_spit()
	elif how == "down":
		_poof(plane.position)
		d.hud.banner("SHOT DOWN", GREEN, 0.9)
	_back()


func _back() -> void:
	_past = -1.0
	_out = false
	plane.visible = false
	for p in _trails:
		p.emitting = false
	if not d.enemy.visible:
		d.enemy.visible = true
		if not _burst.emitting:
			_poof(d.enemy.position + Vector3(0, 1.0, 0))


func _process(delta: float) -> void:
	if _past < 0.0:
		return
	_past += delta
	_set(plane.position + _way * 26.0 * delta + Vector3(0, 5.0 * delta, 0), _past * 5.0)
	if _past > 0.22:
		_back()


func _poof(at: Vector3) -> void:
	_burst.position = at
	_burst.restart()
	_burst.emitting = true
	d.fx.Fx.land_dust(d, d.to_global(Vector3(at.x, 0.1, at.z)), 1.2)


## A splat round the edges of the screen, sliding off in under three seconds. The middle, where the blows are read, stays clear.
func _spit() -> void:
	d.sfx.play("land_heavy", 0.0, 0.0, 1.5)
	if is_instance_valid(_splat):
		_splat.queue_free()
	_splat = Splat.new()
	_splat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.hud.add_child(_splat)
	_splat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


class Splat extends Control:
	const LASTS := 2.8
	const INK := Color("#14131C")
	## Where (shares of the screen), how big, how fast it slides.
	const BLOBS := [[0.05, 0.20, 1.2, 0.5], [0.15, 0.34, 0.7, 0.9], [0.03, 0.62, 0.9, 0.7], [0.12, 0.80, 0.6, 1.1], [0.95, 0.26, 1.1, 0.6],
		[0.86, 0.40, 0.6, 1.0], [0.97, 0.58, 0.8, 0.8], [0.89, 0.74, 0.7, 0.6]]
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		if t > LASTS:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var u := minf(size.x, size.y)
		var left := smoothstep(0.0, 0.7, LASTS - t)  # they dry up; see-through ones would show how they are made
		for pass_ in 3:  # all the ink first, or one drop's line would cross the next
			for b: Array in BLOBS:
				var r: float = u * 0.085 * float(b[2]) * minf(t / 0.07, 1.0) * left
				var slide: float = u * 0.05 * float(b[3]) * t * t * (0.4 + 0.6 * left)
				var at := Vector2(size.x * float(b[0]), size.y * float(b[1]) + slide * 0.5)
				var foot := at + Vector2(0, r * 0.9 + slide * 0.5)
				match pass_:
					0: _drop(at, foot, r, u * 0.008 * left, INK)
					1: _drop(at, foot, r, 0.0, GREEN)
					2: draw_circle(at - Vector2(r, r) * 0.35, r * 0.2, Color(1, 1, 0.9, 0.85))

	func _drop(at: Vector2, foot: Vector2, r: float, more: float, col: Color) -> void:
		draw_circle(at, r + more, col)
		for k: Array in [[-0.9, 0.35, 0.42], [0.85, -0.3, 0.38], [0.5, 0.75, 0.34]]:
			draw_circle(at + Vector2(k[0], k[1]) * r, r * float(k[2]) + more, col)
		draw_line(at, foot, col, r * 0.5 + more * 2.0)
		draw_circle(foot, r * 0.33 + more, col)

extends RefCounted
## What the hero's feet leave behind (docs/PLAYTHINGS.md): dust at a landing, a dash and a hard sprint, drops at a dunking,
## and, while they are in the air, a brush ring on whatever they would come down on. One MultiMesh and one ring in all.

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")

const DUST := Color("#9A948C")
const DROP := Color("#A9C4CF")
const PAPER := Color("#EFE7D2")
const POOL := 40
## Units come down before a landing raises dust, and the puffs it raises at the least and the most.
const FELL := 0.8
const PUFFS := [6, 18]
## Sprinting: units between two puffs at the heels.
const STRIDE := 2.6
const DUST_FALL := -0.6
const DROP_FALL := -14.0
## The ring shows once the feet are this far over what is under them, and is full size at RING_FAR.
const RING_FROM := 0.9
const RING_FAR := 7.0

var ow: Overworld
## Each: [at, going, age, life, size, falls, colour]
var bits: Array = []
var ring: MeshInstance3D
var _mm: MultiMeshInstance3D
var _drawn := 0
var _ran := 0.0
var _dunks := 0


func _init(owner_world: Overworld) -> void:
	ow = owner_world


func landed(at: Vector3, fell: float, speed: float) -> void:
	if fell < FELL:
		return
	var k := clampf((fell - FELL) / 8.0, 0.0, 1.0)
	var n := int(lerpf(PUFFS[0], PUFFS[1], k))
	var fwd := Vector3(-sin(ow.hero_yaw), 0, -cos(ow.hero_yaw)) * speed * 0.18
	for i in n:
		var a := TAU * (i + randf() * 0.5) / n
		var out := Vector3(cos(a), 0, sin(a))
		_bit(at + out * 0.3, out * lerpf(1.8, 4.6, k) * randf_range(0.7, 1.2) + fwd + Vector3.UP * 0.5, 0.45 + 0.25 * k, lerpf(0.1, 0.19, k), DUST_FALL, DUST)


func dashed(at: Vector3, dir: Vector3) -> void:
	for i in 6:
		var side := Vector3(dir.z, 0, -dir.x) * randf_range(-0.7, 0.7)
		_bit(at + side * 0.4, side - dir * randf_range(0.8, 2.4) + Vector3.UP * 0.6, 0.4, 0.13, DUST_FALL, DUST)


func _bit(at: Vector3, going: Vector3, life: float, size: float, falls: float, colour: Color) -> void:
	if bits.size() >= POOL:
		bits.pop_front()
	bits.append([at + Vector3.UP * 0.1, going, 0.0, life, size, falls, colour])


func frame(delta: float) -> void:
	var m: Node = ow.mover
	if m.dunk_count != _dunks:
		_dunks = m.dunk_count
		for i in 16:
			var a := TAU * i / 16.0
			_bit(Vector3(ow.hero_pos.x, Land.WATER_Y, ow.hero_pos.z), Vector3(cos(a) * randf_range(0.8, 2.4), randf_range(3.0, 6.0), sin(a) * randf_range(0.8, 2.4)), 0.8, 0.13, DROP_FALL, DROP)
	if m.sprinting() and not m.airborne():
		_ran += m.speed() * delta
		if _ran > STRIDE:
			_ran = 0.0
			_bit(ow.hero_pos, Vector3(randf_range(-0.4, 0.4), 0.5, randf_range(-0.4, 0.4)), 0.4, 0.1, DUST_FALL, DUST)
	_mark(m)
	if bits.is_empty() and _drawn == 0:
		return
	if _mm == null:
		_make()
	for b: Array in bits:
		b[2] += delta
		b[1].y += b[5] * delta
		b[0] += b[1] * delta
		if b[5] == DUST_FALL:
			b[1] *= exp(-3.0 * delta)
	bits = bits.filter(func(b: Array) -> bool: return b[2] < b[3])
	var mm := _mm.multimesh
	_drawn = bits.size()
	mm.visible_instance_count = _drawn
	_mm.visible = _drawn > 0
	for i in _drawn:
		var b: Array = bits[i]
		var u: float = b[2] / b[3]
		var s: float = b[4] * (sin(PI * minf(u * 0.8 + 0.2, 1.0)))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3(s, s * 0.8, s) * 2.0), b[0]))
		mm.set_instance_color(i, b[6])


## Where the feet would come down if they fell straight: the top under them, or the ground, or the water.
func _mark(m: Node) -> void:
	var up := 0.0
	var y := 0.0
	if m.airborne() and m.carrier == null and not m.hauling() and m._sink <= 0.0:
		y = maxf(ow.walk_y(ow.hero_pos.x, ow.hero_pos.z), ow.terrain.top_under(ow.hero_pos.x, ow.hero_pos.z, m._air_y))
		up = m._air_y - y
	if up < RING_FROM:
		if ring != null:
			ring.visible = false
		return
	if ring == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.4
		t.outer_radius = 0.5
		t.rings = 24
		t.ring_segments = 4
		ring = MeshInstance3D.new()
		ring.mesh = t
		ring.material_override = Mats.std({"albedo_color": PAPER, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}, "play|ring")
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ow.add_child(ring)
	ring.visible = true
	ring.position = Vector3(ow.hero_pos.x, y + 0.06, ow.hero_pos.z)
	var s := lerpf(0.8, 1.5, clampf(up / RING_FAR, 0.0, 1.0))
	ring.scale = Vector3(s, 0.3, s)


func _make() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = ball
	mm.instance_count = POOL
	_mm = MultiMeshInstance3D.new()
	_mm.multimesh = mm
	_mm.material_override = Mats.std({"albedo_color": Color.WHITE, "roughness": 0.95, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true}, "play|dust")
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mm.custom_aabb = AABB(Vector3(-1000, -50, -1000), Vector3(2000, 200, 2000))
	ow.add_child(_mm)

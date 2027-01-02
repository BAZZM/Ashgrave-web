extends RefCounted
## Birds on the ground in the wild land, pecking about, that all go up when the hero comes at them (docs/CALLS.md): crows among ruins,
## egrets on the marsh, gulls in the south. One flock at a time, one MultiMesh, no shadow; somewhere ahead of a hero who is on the
## move, never in a town nor on a road. They hide nothing and give nothing. One of play.gd's kinds.

const Play := preload("res://land/play.gd")
const Mats := preload("res://scripts/mats.gd")

## land: the bird's colour, its size, how many at least and at most. What is not here has sparrows.
const KINDS := {"ruins": ["#23263A", 1.25, 4, 7], "ashlands": ["#1B1B28", 1.35, 3, 6], "quarry": ["#2B2E44", 1.2, 3, 6], "marsh": ["#E6E6F0", 1.7, 2, 5], "edge": ["#23263A", 1.25, 3, 6],
	"nab": ["#DDE2EC", 1.35, 4, 8], "moor": ["#6B4A3C", 1.15, 3, 6], "brim": ["#2B2E44", 1.2, 3, 5], "strid": ["#4B5F8A", 0.9, 5, 9]}
const SPARROW := ["#7A5F48", 0.85, 6, 11]
const AHEAD := [26.0, 38.0]  # how far off a flock is when it is first there
const WALK := 6.5            # a hero who walks gets this near,
const RUN := 11.0            # and one who runs this
const GONE := 60.0
const AIR := 4.5             # seconds from the ground to out of sight
const WAIT := [14.0, 34.0]
const BARE := 5.0            # clear of roads by this

var ow: Overworld
var on := false
var up := -1.0               # seconds since they went up; under 0: on the ground
var birds: Array = []        # {"at", "yaw", "way", "late", "beat"}
var mid := Vector3.ZERO
var flocks := 0
var _mm: MultiMeshInstance3D
var _stand: ArrayMesh
var _fly: ArrayMesh
var _size := 1.0
var _t := 0.0
var _next := 6.0
var _was := Vector3.ZERO


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	on = Play.live(ow, "birds") or Play.live(ow, "calls")  # one robot looks at both


func frame(delta: float) -> void:
	if not on:
		return
	_t += delta
	var step := ow.hero_pos - _was
	_was = ow.hero_pos
	if birds.is_empty():
		if _t >= _next and step.length() > 0.02:
			_next = _t + 1.0
			_settle(Vector2(step.x, step.z).normalized())
		return
	var off := Vector2(mid.x - ow.hero_pos.x, mid.z - ow.hero_pos.z).length()
	if up < 0.0 and off < (RUN if step.length() > delta * 6.5 and step.length() < 2.0 else WALK):
		startle(ow.hero_pos)
	if off > GONE and up < 0.0 or up > AIR:
		leave()
		return
	if up >= 0.0:
		up += delta
	for i in birds.size():
		_mm.multimesh.set_instance_transform(i, _pose(birds[i], i))


func struck(at: Vector3, _dir: Vector3, _power: float) -> bool:
	if not birds.is_empty() and up < 0.0 and at.distance_to(mid) < 14.0:
		startle(at)
	return false


## A flock some way ahead, if the ground there is open.
func _settle(way: Vector2) -> void:
	for k in 4:
		var p := Vector2(ow.hero_pos.x, ow.hero_pos.z) + way.rotated(randf_range(-0.6, 0.6)) * randf_range(AHEAD[0], AHEAD[1])
		if _open(p):
			lay(p)
			return


func _open(p: Vector2) -> bool:
	if not Land.in_bounds(p.x, p.y) or Land.biome(p.x, p.y) in ["village", "toffley", "saltcote"] or Land.road_dist(p.x, p.y) < BARE or Vector2(12, 62).distance_to(p) < 90.0 or Vector2(-112, 40).distance_to(p) < 90.0:
		return false
	var h := Land.height(p.x, p.y)
	for q: Vector2 in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3), Vector2.ZERO]:
		if Land.is_water(p.x + q.x, p.y + q.y) or absf(Land.height(p.x + q.x, p.y + q.y) - h) > 1.2 or ow.terrain._blocked(Vector3(p.x + q.x, h, p.y + q.y), 0.4):
			return false
	return true


func lay(p: Vector2) -> void:
	var k: Array = KINDS.get(Land.biome(p.x, p.y), SPARROW)
	_size = k[1]
	up = -1.0
	flocks += 1
	mid = Vector3(p.x, Land.height(p.x, p.y), p.y)
	if _mm == null:
		_mm = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _standing()
		mm.instance_count = 12
		_mm.multimesh = mm
		_stand = mm.mesh
		_fly = _flying()
		_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mm.custom_aabb = AABB(Vector3(-45, -5, -45), Vector3(90, 50, 90))
		ow.add_child(_mm)
	_mm.material_override = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "cull_mode": BaseMaterial3D.CULL_DISABLED, "vertex_color_use_as_albedo": true, "albedo_color": Color(str(k[0]))}, "birds|" + str(k[0]))
	_mm.multimesh.mesh = _stand
	_mm.position = mid
	birds.clear()
	for i in randi_range(k[2], k[3]):
		var a := Vector2.from_angle(i * 2.4) * (0.5 + 0.62 * sqrt(i) * 1.3)
		birds.append({"at": Vector3(a.x, Land.height(p.x + a.x, p.y + a.y) - mid.y, a.y), "yaw": randf() * TAU, "way": Vector3.ZERO, "late": 0.0, "beat": randf_range(0.0, TAU)})
	_mm.multimesh.visible_instance_count = birds.size()
	for i in birds.size():
		_mm.multimesh.set_instance_transform(i, _pose(birds[i], i))
	_mm.visible = true


## They go up, away from `at`, the nearest first.
func startle(at: Vector3) -> void:
	up = 0.0
	_mm.multimesh.mesh = _fly
	var away := (mid - at) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	for b: Dictionary in birds:
		b.late = clampf(((mid + b.at) as Vector3).distance_to(at) * 0.03, 0.0, 0.3) + randf() * 0.1
		b.way = (away.rotated(Vector3.UP, randf_range(-0.75, 0.75)) * randf_range(5.5, 8.0) + Vector3.UP * randf_range(3.4, 5.0))
	load("res://land/far_sound.gd").at(ow, "land_flap", mid, -7.0, 1.7, 30.0)


func leave() -> void:
	birds.clear()
	_mm.visible = false
	_next = _t + randf_range(WAIT[0], WAIT[1])


## On the ground it stands, turns now and then and pecks; in the air its wings beat as the mesh is turned over by its height.
func _pose(b: Dictionary, _i: int) -> Transform3D:
	var gone: float = up - b.late
	if up < 0.0:
		var peck := pow(maxf(sin(_t * 2.1 + b.beat * 3.0), 0.0), 6.0)
		var hop := floorf(_t * 0.45 + b.beat)
		return Transform3D((Basis(Vector3.UP, b.yaw + sin(hop * 12.9) * 0.9) * Basis(Vector3.RIGHT, -0.8 * peck)).scaled_local(Vector3.ONE * _size), b.at)
	gone = maxf(gone, 0.0)
	var w: Vector3 = b.way
	var p: Vector3 = b.at + w * gone + Vector3(0, 0.15 + minf(gone, 0.5) * 1.6, 0) + Vector3(sin(gone * 2.2 + b.beat), 0, cos(gone * 1.9 + b.beat)) * minf(gone, 1.0) * 0.8
	var wing := sin(_t * 21.0 + b.beat) * 1.15
	var small := clampf((AIR - up) / 0.8, 0.01, 1.0)
	return Transform3D(Basis(Vector3.UP, atan2(-w.x, -w.z)).scaled_local(Vector3(1.0, wing if absf(wing) > 0.08 else 0.08, 1.0) * _size * small), p)


static func _make(v: PackedVector3Array, c: PackedColorArray) -> ArrayMesh:
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## In the air: a third of a metre long, its beak to -z, its wings up.
static func _flying() -> ArrayMesh:
	var v := PackedVector3Array()
	var beak := Vector3(0, 0.02, -0.24)
	var back := Vector3(0, 0.05, 0.02)
	var tail := Vector3(0, 0.03, 0.26)
	var belly := Vector3(0, -0.05, -0.02)
	for s: float in [-1.0, 1.0]:
		var side := Vector3(0.065 * s, 0.0, -0.05)
		var tip := Vector3(0.44 * s, 0.24, 0.06)
		v.append_array([beak, side, back, back, side, tail, tail, Vector3(0.07 * s, 0.03, 0.3), side, side, belly, beak, side, belly, tail])
		v.append_array([Vector3(0.03 * s, 0.04, -0.1), tip, Vector3(0.03 * s, 0.04, 0.1), Vector3(0.03 * s, 0.04, -0.1), Vector3(0.25 * s, 0.17, -0.1), tip])
	var c := PackedColorArray()
	c.resize(v.size())
	c.fill(Color.WHITE)
	return _make(v, c)


## On the ground: a plump body on two legs, its head up, its under side in the shade.
static func _standing() -> ArrayMesh:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for lump: Array in [[Vector3(0, 0.2, 0.0), Vector3(0.075, 0.085, 0.14)], [Vector3(0, 0.31, -0.12), Vector3(0.048, 0.05, 0.058)]]:
		for up_: float in [1.0, -1.0]:
			for k in 6:
				var a := Vector3(cos(k * TAU / 6.0), 0, sin(k * TAU / 6.0))
				var b := Vector3(cos((k + 1) * TAU / 6.0), 0, sin((k + 1) * TAU / 6.0))
				var top := Vector3(0, 0.66 * up_, 0)
				var a2 := a * 0.72 + top
				var b2 := b * 0.72 + top
				for q: Vector3 in [a, b, a2, b, b2, a2, a2, b2, Vector3(0, up_, 0)]:
					v.append(lump[0] + q * lump[1])
					c.append(Color.WHITE if up_ > 0.0 else Color(0.66, 0.66, 0.74))
	var plain := [[Vector3(-0.05, 0.22, 0.08), Vector3(0.05, 0.22, 0.08), Vector3(0, 0.17, 0.3)], [Vector3(-0.045, 0.27, -0.06), Vector3(0.045, 0.27, -0.06), Vector3(0, 0.3, -0.17)]]
	for t: Array in plain:
		v.append_array(t)
		c.append_array([Color(0.8, 0.8, 0.86), Color(0.8, 0.8, 0.86), Color(0.8, 0.8, 0.86)])
	for s: float in [-0.03, 0.03]:
		v.append_array([Vector3(s - 0.01, 0.13, 0), Vector3(s + 0.01, 0.13, 0), Vector3(s, 0, 0), Vector3(s, 0, -0.05), Vector3(s + 0.012, 0.0, 0.02), Vector3(s, 0.03, 0)])
	v.append_array([Vector3(-0.018, 0.31, -0.165), Vector3(0.018, 0.31, -0.165), Vector3(0, 0.295, -0.25), Vector3(0, 0.325, -0.165), Vector3(0, 0.29, -0.165), Vector3(0, 0.295, -0.25)])
	while c.size() < v.size():
		c.append(Color(1.9, 1.25, 0.35))
	return _make(v, c)

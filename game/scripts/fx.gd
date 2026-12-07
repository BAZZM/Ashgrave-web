extends RefCounted
## Animated effects in the ink-and-cel style. No class_name: `const Fx := preload("res://scripts/fx.gd")`.
## Used in the cel look only (duel_fx.gd, jamsheed_fx.gd, loot_fx.gd ask Mats.cel()); the other looks keep their own.
## To see them: `--look=cel --wild=thrall --autoplay=idle --fxshow=<cut|heavy|hurt|parry|perfect|break|slam|death|bolt|
## frost|ward|hush|loot>` (duel_bot.gd), or `node tools/fx_shots.js --out=DIR` for strips of every one.
## Every call takes the node to draw under and a position in world space; nothing here changes gameplay.
## Nodes are pooled per kind (a few each, kept under the last parent asked for), and each pooled card, ring and dome has
## its own material made once with the node: a hit sets uniforms, it makes nothing. Shapes: tools/fx_prep.py.

const Mats := preload("res://scripts/mats.gd")
const Art := preload("res://scripts/art.gd")

const INK := Color("#0E0C0B")
const DEEP := Color("#3A3633")
const ASH := Color("#8A8580")
const BONE := Color("#E8E0CF")
const BLOOD := Color("#B3121B")
const EMBER := Color("#FF6A1A")
const GOLD := Color("#F2B33D")
const FROST := Color("#BFD8E6")
const RARITY := {"common": ASH, "uncommon": BONE, "rare": BLOOD, "legendary": GOLD}
const CAP := 6

static var _pool := {}
static var _quad2: QuadMesh
static var _quad1: QuadMesh
static var _plane: PlaneMesh
static var _dome: SphereMesh
static var _frost_mesh: ArrayMesh
static var _cyl: CylinderMesh


# ---------------------------------------------------------------- the public calls

## A cut: a crescent wiped along `screen_dir` (the swipe, screen axes: y down) at `pos`; `heavy` the big brush stroke.
## `foe_hit` paints it the foe's way (blood core) for a blow on the heir.
static func slash(parent: Node, pos: Vector3, screen_dir: Vector2, heavy := false, foe_hit := false) -> void:
	var c := _card(parent, "fx_heavy_slash" if heavy else "fx_hit_slash", pos, 4.0 if heavy else 3.4, 2.0)
	if c == null:
		return
	var m: ShaderMaterial = c.get_meta("m")
	m.set_shader_parameter("spin", atan2(-screen_dir.y, screen_dir.x) if screen_dir != Vector2.ZERO else 0.0)
	m.set_shader_parameter("flip", 1.0 if randf() < 0.5 else 0.0)
	m.set_shader_parameter("wipe", 1.0)
	m.set_shader_parameter("grow", 0.0)
	m.set_shader_parameter("core", BLOOD if foe_hit else BONE)
	m.set_shader_parameter("body", INK if foe_hit else (EMBER if heavy else BLOOD))
	_play(c, 0.42 if heavy else 0.3)
	if heavy:
		var c2 := _card(parent, "fx_hit_slash", pos, 2.6, 2.0)
		if c2 != null:
			var m2: ShaderMaterial = c2.get_meta("m")
			m2.set_shader_parameter("spin", atan2(-screen_dir.y, screen_dir.x) + PI * 0.12)
			m2.set_shader_parameter("flip", 0.0)
			m2.set_shader_parameter("wipe", 1.0)
			m2.set_shader_parameter("grow", 0.0)
			m2.set_shader_parameter("core", BONE)
			m2.set_shader_parameter("body", BLOOD)
			_play(c2, 0.36)


## Blood out of a wound at `pos`, thrown along `dir` (world space; zero: everywhere). `amount` 1 a cut, 2 a heavy one.
static func blood(parent: Node, pos: Vector3, dir := Vector3.ZERO, amount := 1.0) -> void:
	var c := _card(parent, "fx_blood", pos + dir * 0.35, 0.85 + 0.35 * amount, 1.0)
	if c != null:
		var m: ShaderMaterial = c.get_meta("m")
		m.set_shader_parameter("spin", randf() * TAU)
		m.set_shader_parameter("flip", 0.0)
		m.set_shader_parameter("wipe", 0.0)
		m.set_shader_parameter("grow", 0.65)
		m.set_shader_parameter("core", BLOOD)
		m.set_shader_parameter("body", BLOOD)
		_play(c, 0.5)
	var p := _emit(parent, "blood", pos)
	p.direction = dir.normalized() if dir != Vector3.ZERO else Vector3.UP
	p.spread = 40.0 if dir != Vector3.ZERO else 180.0
	p.restart()


## A parry: a star of light at `pos`, bigger and with a ring of sparks when `perfect`.
static func parry(parent: Node, pos: Vector3, perfect := false) -> void:
	var c := _card(parent, "fx_parry", pos, 1.9 if perfect else 1.3, 1.0)
	if c != null:
		var m: ShaderMaterial = c.get_meta("m")
		m.set_shader_parameter("spin", randf_range(-0.5, 0.5))
		m.set_shader_parameter("flip", 1.0 if randf() < 0.5 else 0.0)
		m.set_shader_parameter("wipe", 0.0)
		m.set_shader_parameter("grow", 0.8)
		m.set_shader_parameter("core", BONE)
		m.set_shader_parameter("body", GOLD if perfect else EMBER)
		_play(c, 0.34 if perfect else 0.26)
	var p := _emit(parent, "spark", pos)
	p.restart()


## A ring of force running out over the ground from `pos` to `radius`; returns the (pooled) ring.
static func shockwave(parent: Node, pos: Vector3, radius := 2.5) -> Node3D:
	var r := _ring(parent, pos, radius)
	var m: ShaderMaterial = r.get_meta("m")
	m.set_shader_parameter("mode", 0.0)
	m.set_shader_parameter("core", BONE)
	_play(r, 0.5)
	return r


## Puffs of dust round `pos` (a landing, a slam).
static func land_dust(parent: Node, pos: Vector3, radius := 1.0) -> void:
	var p := _emit(parent, "dust", pos + Vector3(0, 0.1, 0))
	p.emission_ring_radius = radius
	p.emission_ring_inner_radius = radius * 0.6
	p.restart()


## A red circle on the ground at `pos` that fills from the centre over `seconds` and flickers faster toward the end:
## where a slam will land. Gone by itself after `seconds`; returns the node (pass it to `stop` to take it away early).
static func slam_warning(parent: Node, pos: Vector3, radius: float, seconds: float) -> Node3D:
	var r := _ring(parent, pos, radius)
	var m: ShaderMaterial = r.get_meta("m")
	m.set_shader_parameter("mode", 1.0)
	m.set_shader_parameter("core", BONE)
	m.set_shader_parameter("body", BLOOD)
	r.global_position.y += 0.1 + radius * 0.06  # over the bumps of the land round it
	_play(r, maxf(seconds, 0.05))
	return r


## The slam lands at `pos`: a shockwave out to `radius`, dust round it and stones thrown up. Returns the shockwave.
static func slam_impact(parent: Node, pos: Vector3, radius: float) -> Node3D:
	var ring := shockwave(parent, pos, radius * 1.3)
	ring.global_position.y += 0.1 + radius * 0.06
	land_dust(parent, pos, radius * 0.7)
	var p := _emit(parent, "debris", pos + Vector3(0, 0.1, 0))
	p.emission_sphere_radius = radius * 0.4
	p.restart()
	return ring


## The fallen go to ash: grey flakes rise off a body `height` tall standing at `pos` (its feet), dust at its feet.
static func death_ash(parent: Node, pos: Vector3, height := 1.8) -> void:
	var p := _emit(parent, "ash", pos + Vector3(0, height * 0.5, 0))
	p.emission_box_extents = Vector3(0.55, height * 0.45, 0.45)
	p.restart()
	land_dust(parent, pos, 0.8)


## Ember bolt: a comet from `from` to `to` over `seconds`, embers behind it, a burst where it lands.
static func ember_bolt(parent: Node, from: Vector3, to: Vector3, seconds := 0.22) -> void:
	var c := _card(parent, "fx_ember_bolt", from, 2.4, 2.0)
	var trail := _emit(parent, "ember", from)
	trail.one_shot = false
	trail.explosiveness = 0.0
	trail.emitting = true
	if c != null:
		var m: ShaderMaterial = c.get_meta("m")
		var cam := parent.get_viewport().get_camera_3d() if parent.is_inside_tree() else null
		var sd := Vector2(1, 0)
		if cam != null:
			var a := cam.unproject_position(from)
			var b := cam.unproject_position(to)
			sd = (b - a).normalized()
		m.set_shader_parameter("spin", atan2(-sd.y, sd.x))
		m.set_shader_parameter("flip", 0.0)
		m.set_shader_parameter("wipe", 0.0)
		m.set_shader_parameter("grow", 0.0)
		m.set_shader_parameter("core", GOLD)
		m.set_shader_parameter("body", EMBER)
		m.set_shader_parameter("t", 0.0)
		_stop_tween(c)
		var tw := c.create_tween()
		tw.tween_property(c, "global_position", to, seconds)
		tw.parallel().tween_property(trail, "global_position", to, seconds)
		tw.tween_callback(func():
			trail.emitting = false
			c.hide()
			_burst_at(parent, to))
		c.set_meta("tw", tw)
	else:
		_burst_at(parent, to)


static func _burst_at(parent: Node, at: Vector3) -> void:
	if not is_instance_valid(parent):
		return
	var c := _card(parent, "fx_parry", at, 1.8, 1.0)
	if c != null:
		var m: ShaderMaterial = c.get_meta("m")
		m.set_shader_parameter("spin", randf() * TAU)
		m.set_shader_parameter("flip", 0.0)
		m.set_shader_parameter("wipe", 0.0)
		m.set_shader_parameter("grow", 0.8)
		m.set_shader_parameter("core", GOLD)
		m.set_shader_parameter("body", EMBER)
		_play(c, 0.35)
	var p := _emit(parent, "ember", at)
	p.one_shot = true
	p.explosiveness = 1.0
	p.restart()


## Frost bind: ice shards grow up round `pos` (the foe's feet), hold `seconds`, then break into splinters.
static func frost_bind(parent: Node, pos: Vector3, seconds := 1.8) -> void:
	var n := _take(parent, "frost", func():
		var mi := MeshInstance3D.new()
		mi.mesh = _frost()
		mi.material_override = Mats.std({"albedo_color": FROST, "roughness": 0.3, "metallic": 0.5, "cull_mode": BaseMaterial3D.CULL_DISABLED})
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi)
	n.global_position = pos
	n.rotation.y = randf() * TAU
	n.scale = Vector3(1, 0.01, 1)
	n.show()
	_stop_tween(n)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(seconds - 0.3, 0.05))
	tw.tween_callback(func():
		var p := _emit(parent, "frost", pos + Vector3(0, 0.5, 0))
		p.restart())
	tw.tween_property(n, "scale", Vector3(1.25, 0.01, 1.25), 0.12)
	tw.tween_callback(n.hide)
	n.set_meta("tw", tw)


## Ward: a dome of bars rises round `pos` (radius `radius`) and holds while `up`; `up` false breaks it (the blow it
## stopped). Returns the dome.
static func ward(parent: Node, pos: Vector3, up := true, radius := 1.1) -> Node3D:
	var n := _take(parent, "dome", func():
		var mi := MeshInstance3D.new()
		mi.mesh = _dome_mesh()
		mi.material_override = Mats.fresh_shaded("fxdome", {"body": EMBER, "core": BONE, "t": 0.0})
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0
		mi.set_meta("m", mi.material_override)
		return mi)
	n.global_position = pos
	n.scale = Vector3.ONE * radius
	n.show()
	var m: ShaderMaterial = n.get_meta("m")
	_stop_tween(n)
	var tw := n.create_tween()
	if up:
		tw.tween_property(m, "shader_parameter/t", 0.55, 0.35).from(0.0)
	else:
		tw.tween_property(m, "shader_parameter/t", 1.0, 0.3).from(0.7)
		tw.tween_callback(n.hide)
	n.set_meta("tw", tw)
	return n


## The hush: a blood ring closing on `pos` with spokes, the sound of the world drawn in.
static func hush(parent: Node, pos: Vector3, radius := 2.2) -> void:
	var r := _ring(parent, pos, radius)
	var m: ShaderMaterial = r.get_meta("m")
	m.set_shader_parameter("mode", 2.0)
	m.set_shader_parameter("body", BLOOD)
	_play(r, 0.6)


## A column of light over loot at `pos`, in the frame colour of `rarity` (common, uncommon, rare, legendary): ash grey,
## bone, blood, ember gold. `pos` is in the parent's space (as loot_fx.gd's). Stays until freed (it is the caller's node;
## free it when the loot is taken). Shared mesh and one material per rarity and part: a hundred drops make nothing new.
static func loot_beam(parent: Node, pos: Vector3, rarity := "common") -> Node3D:
	var c: Color = RARITY.get(rarity, ASH)
	var root := Node3D.new()
	var beam := MeshInstance3D.new()
	var cyl := _beam_mesh()
	beam.mesh = cyl
	var core := GOLD.lightened(0.5) if rarity == "legendary" else (ASH.lightened(0.35) if rarity == "common" else BONE)
	beam.material_override = Mats.shaded("fxbeam", {"body": c, "core": core}, "fx|beam|" + rarity)
	var tall := 4.5 if rarity == "legendary" else (3.5 if rarity == "rare" else 2.6)
	beam.scale = Vector3(1, tall, 1)
	beam.position.y = tall * 0.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	var foot := MeshInstance3D.new()
	foot.mesh = _plane_mesh()
	foot.material_override = Mats.shaded("fxring", {"mode": 3.0, "body": c, "core": core}, "fx|foot|" + rarity)
	foot.scale = Vector3.ONE * 0.6
	foot.position.y = 0.04
	foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(foot)
	root.position = pos
	parent.add_child(root)
	return root


## Take an effect away now (a warning whose blow never came).
static func stop(n: Node3D) -> void:
	if is_instance_valid(n):
		_stop_tween(n)
		n.hide()


## Take every pooled effect away now.
static func clear() -> void:
	for kind in _pool:
		for n in _pool[kind]:
			if is_instance_valid(n):
				stop(n)


## Compile the effects' programs at the start of a fight, out of sight, so the first hit does not stall.
static func warm(parent: Node, at: Vector3) -> void:
	for id in ["fx_hit_slash", "fx_blood"]:
		var c := _card(parent, id, at, 0.01, 1.0)
		if c != null:
			(c.get_meta("m") as ShaderMaterial).set_shader_parameter("t", 1.0)
			_play_from(c, 1.0, 0.1)
	var r := _ring(parent, at, 0.01)
	(r.get_meta("m") as ShaderMaterial).set_shader_parameter("t", 1.0)
	_play_from(r, 1.0, 0.1)


## Forget the pools and the shapes (the nodes go with their parents).
static func release() -> void:
	_pool.clear()
	Art.release("fx_")


# ---------------------------------------------------------------- pools

static func _take(parent: Node, kind: String, make: Callable) -> Node3D:
	var list: Array = _pool.get(kind, [])
	_pool[kind] = list
	var pick: Node3D = null
	for i in range(list.size() - 1, -1, -1):
		var n: Variant = list[i]
		if not is_instance_valid(n) or (n as Node).is_queued_for_deletion():
			list.remove_at(i)
			continue
		if not (n as Node3D).visible and pick == null:
			pick = n
	if pick == null and list.size() >= CAP:
		pick = list.pop_front()  # the oldest
		list.append(pick)
	if pick == null:
		var made: Variant = make.call()
		pick = made
		pick.top_level = true
		list.append(pick)
		parent.add_child(pick)
	elif pick.get_parent() != parent:
		pick.get_parent().remove_child(pick)
		parent.add_child(pick)
	return pick


static func _stop_tween(n: Node) -> void:
	if not n.has_meta("tw"):
		return
	var tw: Variant = n.get_meta("tw")
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()


## A card for the shape `id` at `pos`, `size` metres wide, `aspect` wide to 1 high; null when the shape is missing.
static func _card(parent: Node, id: String, pos: Vector3, size: float, aspect: float) -> Node3D:
	var tex := Art.tex(id)
	if tex == null:
		return null
	var c := _take(parent, "card%d" % int(aspect), func():
		var mi := MeshInstance3D.new()
		mi.mesh = _quad(aspect)
		var m := Mats.fresh_shaded("fxcard", {"t": 1.0})
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 3.0
		mi.set_meta("m", m)
		return mi)
	(c.get_meta("m") as ShaderMaterial).set_shader_parameter("shape", tex)
	c.global_position = pos
	c.scale = Vector3.ONE * size
	c.show()
	return c


static func _ring(parent: Node, pos: Vector3, radius: float) -> Node3D:
	var r := _take(parent, "ring", func():
		var mi := MeshInstance3D.new()
		mi.mesh = _plane_mesh()
		var m := Mats.fresh_shaded("fxring", {"t": 1.0})
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("m", m)
		return mi)
	r.global_position = pos + Vector3(0, 0.04, 0)
	r.scale = Vector3.ONE * maxf(radius, 0.01)
	r.show()
	return r


## Run a pooled node's `t` from 0 to 1 over `life` seconds of game time (a hit-stop holds it), then hide it.
static func _play(n: Node3D, life: float) -> void:
	_play_from(n, 0.0, life)


static func _play_from(n: Node3D, from: float, life: float) -> void:
	_stop_tween(n)
	var m: ShaderMaterial = n.get_meta("m")
	m.set_shader_parameter("t", from)
	var tw := n.create_tween()
	tw.tween_property(m, "shader_parameter/t", 1.0, life).from(from)
	tw.tween_callback(n.hide)
	n.set_meta("tw", tw)


# ---------------------------------------------------------------- particles

## A pooled emitter of `kind` at `pos`, shown; the caller sets the amount and restarts it.
static func _emit(parent: Node, kind: String, pos: Vector3) -> CPUParticles3D:
	var p: CPUParticles3D = _take(parent, "p_" + kind, func(): return _make_emitter(kind))
	p.global_position = pos
	p.show()
	_stop_tween(p)
	var tw := p.create_tween()
	tw.tween_interval(p.lifetime * 1.2 + 0.4)
	tw.tween_callback(func():
		if not p.emitting or p.one_shot:
			p.hide())
	p.set_meta("tw", tw)
	return p


static func _make_emitter(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	p.mesh = q
	var shape := 0.0
	match kind:
		"blood":
			p.amount = 14
			p.lifetime = 0.55
			p.initial_velocity_min = 2.5
			p.initial_velocity_max = 6.0
			p.gravity = Vector3(0, -14, 0)
			p.scale_amount_min = 0.05
			p.scale_amount_max = 0.14
			p.color = BLOOD
		"spark":
			shape = 1.0
			p.amount = 12
			p.lifetime = 0.3
			p.spread = 180.0
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 8.0
			p.gravity = Vector3(0, -6, 0)
			p.damping_min = 6.0
			p.damping_max = 10.0
			p.scale_amount_min = 0.08
			p.scale_amount_max = 0.18
			p.angle_min = -180.0
			p.angle_max = 180.0
			p.color = GOLD
		"dust":
			p.amount = 14
			p.lifetime = 0.75
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
			p.emission_ring_axis = Vector3.UP
			p.emission_ring_height = 0.05
			p.emission_ring_radius = 1.0
			p.emission_ring_inner_radius = 0.6
			p.direction = Vector3.UP
			p.spread = 70.0
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 2.2
			p.gravity = Vector3(0, -1.5, 0)
			p.damping_min = 2.0
			p.damping_max = 4.0
			p.scale_amount_min = 0.22
			p.scale_amount_max = 0.45
			var g := Gradient.new()
			g.set_color(0, BONE)
			g.set_color(1, ASH)
			p.color_ramp = g
		"debris":
			shape = 2.0
			p.amount = 16
			p.lifetime = 0.8
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.5
			p.direction = Vector3.UP
			p.spread = 45.0
			p.initial_velocity_min = 3.0
			p.initial_velocity_max = 6.5
			p.gravity = Vector3(0, -16, 0)
			p.scale_amount_min = 0.08
			p.scale_amount_max = 0.2
			p.angle_min = -180.0
			p.angle_max = 180.0
			p.angular_velocity_min = -400.0
			p.angular_velocity_max = 400.0
			p.color = DEEP
		"ash":
			shape = 2.0
			p.amount = 48
			p.lifetime = 1.7
			p.explosiveness = 0.55
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.direction = Vector3(0.3, 1, 0)
			p.spread = 60.0
			p.initial_velocity_min = 0.6
			p.initial_velocity_max = 1.8
			p.gravity = Vector3(0.4, 0.9, 0)
			p.scale_amount_min = 0.18
			p.scale_amount_max = 0.4
			p.angle_min = -180.0
			p.angle_max = 180.0
			p.angular_velocity_min = -200.0
			p.angular_velocity_max = 200.0
			var g2 := Gradient.new()
			g2.set_color(0, ASH)
			g2.set_color(1, BONE)
			p.color_ramp = g2
		"ember":
			shape = 1.0
			p.amount = 18
			p.lifetime = 0.4
			p.explosiveness = 0.0
			p.spread = 180.0
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 3.5
			p.gravity = Vector3(0, 2, 0)
			p.scale_amount_min = 0.06
			p.scale_amount_max = 0.14
			p.angle_min = -180.0
			p.angle_max = 180.0
			p.color = EMBER
		"frost":
			shape = 1.0
			p.amount = 16
			p.lifetime = 0.5
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.5
			p.spread = 180.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 4.5
			p.gravity = Vector3(0, -9, 0)
			p.scale_amount_min = 0.08
			p.scale_amount_max = 0.18
			p.angle_min = -180.0
			p.angle_max = 180.0
			p.color = FROST
	q.material = dot_material(shape)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## The shared particle material for a shape (0 disc, 1 spark, 2 flake); the colour is the particle's own.
static func dot_material(shape: float) -> ShaderMaterial:
	return Mats.shaded("fxdot", {"shape": shape}, "fx|dot%d" % int(shape))


# ---------------------------------------------------------------- meshes (made once)

static func _quad(aspect: float) -> QuadMesh:
	if aspect > 1.5:
		if _quad2 == null:
			_quad2 = QuadMesh.new()
			_quad2.size = Vector2(1.0, 0.5)
		return _quad2
	if _quad1 == null:
		_quad1 = QuadMesh.new()
		_quad1.size = Vector2(1.0, 1.0)
	return _quad1


static func _plane_mesh() -> PlaneMesh:
	if _plane == null:
		_plane = PlaneMesh.new()
		_plane.size = Vector2(2.0, 2.0)
	return _plane


static func _dome_mesh() -> SphereMesh:
	if _dome == null:
		_dome = SphereMesh.new()
		_dome.radius = 1.0
		_dome.height = 1.0
		_dome.is_hemisphere = true
		_dome.radial_segments = 32
		_dome.rings = 8
	return _dome


static func _beam_mesh() -> CylinderMesh:
	if _cyl != null:
		return _cyl
	var c := CylinderMesh.new()
	c.top_radius = 0.28
	c.bottom_radius = 0.38
	c.height = 1.0
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 14
	c.rings = 1
	_cyl = c
	return c


## Seven ice shards in a ring, leaning out: one mesh, one draw.
static func _frost() -> ArrayMesh:
	if _frost_mesh != null:
		return _frost_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 7
	for i in n:
		var a := TAU * float(i) / n + (0.3 if i % 2 == 0 else 0.0)
		var out := Vector3(cos(a), 0, sin(a))
		var base := out * (0.5 + 0.15 * float(i % 3))
		var tall := 1.0 + 0.4 * float((i * 5) % 3)
		var tip := base + out * 0.3 * tall + Vector3(0, tall, 0)
		var side := out.cross(Vector3.UP).normalized()
		var w := 0.16 + 0.04 * float(i % 2)
		var ring := [base + side * w, base + out * w, base - side * w, base - out * w]
		for k in 4:
			var p0: Vector3 = ring[k]
			var p1: Vector3 = ring[(k + 1) % 4]
			var nrm := ((p0 + p1) * 0.5 - base + (tip - base) * 0.05).normalized()
			# Godot's front faces wind clockwise: (b - a) x (c - a) points away from the outside.
			var tri := [p0, p1, tip] if (p1 - p0).cross(tip - p0).dot(nrm) < 0.0 else [p1, p0, tip]
			for v in tri:
				st.set_normal(nrm)
				st.add_vertex(v)
	_frost_mesh = st.commit()
	return _frost_mesh

extends Node3D

const Look := preload("res://scripts/look.gd")  # art-direction looks (--look=a Cinderlight); off without the argument
const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there

## Art Bible section 4, Duel column (G1). Tower arenas use the tier theme; the outdoor arena uses the
## region's own colours under the same overcast sky as the land.
const MOON_ENERGY := 0.25
const MOON_ENERGY_OUTDOOR := 0.5
const AMBIENT_ENERGY := 0.45
const FOG_DENSITY := 0.045
const SHADOW_DISTANCE := 16.0
const FILL_ENERGY := 2.0
const RIM_ENERGY := 4.0
const RIM_COOL := Color(0.55, 0.7, 1.0)  # behind the enemy, opposite the key: cool against a warm key
const RIM_WARM := Color(1.0, 0.7, 0.45)  # ... and warm against a cool key
const OUTDOOR_SKY_TOP := Color("#56637A")
const OUTDOOR_FOG_MULT := 0.8
const TORCH_ENERGY := 2.2

var _torches: Array[OmniLight3D] = []
## The pillars, their torch bowls and the rocks of the ring, and how near the camera's line one may stand (clear_view).
const CLEAR := 1.5
var _ring: Array[MeshInstance3D] = []
var _t := 0.0


## What stands round the floor, [place, radius, height]: the group fight's camera keeps clear of it (duel_fit.gd).
var ring: Array = []


func _ready() -> void:
	var env := Environment.new()

	Run.ensure_loaded()
	var th: Dictionary = Tiers.THEMES[int(Run.data.floor)]
	var outdoor: bool = Run.encounter.has("wild")
	if outdoor:
		var bio: Dictionary = Land.BIOMES[Run.encounter.get("biome", "meadow")]
		var fog_c: Color = (bio.fog as Color) * OUTDOOR_FOG_MULT
		fog_c.a = 1.0
		th = {"sky_top": OUTDOOR_SKY_TOP, "sky_low": fog_c, "fog": fog_c, "amb": bio.amb,
			"stone": (bio.ground as Color), "light": Color(1.0, 0.75, 0.45), "key": bio.key}
		th = Look.arena_theme(th, Run.encounter.get("biome", "meadow"))
	else:
		th = Look.theme(th, int(Run.data.floor))
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = th.sky_top
	sky_mat.sky_horizon_color = th.sky_low
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.03)
	sky_mat.ground_horizon_color = Color(0.25, 0.14, 0.1)
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	Run.quality_tune_sky(sky)
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = th.amb
	env.ambient_light_energy = AMBIENT_ENERGY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = not OS.has_feature("web")
	env.glow_intensity = 0.9
	env.glow_bloom = 0.15
	env.fog_enabled = true
	env.fog_light_color = th.fog
	env.fog_density = FOG_DENSITY
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-48, 150, 0)
	moon.light_color = Color(0.7, 0.78, 1.0)
	moon.light_energy = MOON_ENERGY_OUTDOOR if outdoor else MOON_ENERGY
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = SHADOW_DISTANCE
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	Run.quality_tune_light(moon)
	add_child(moon)

	var fill := OmniLight3D.new()
	fill.position = Vector3(0.5, 3.6, 2.2)
	fill.light_color = Color(1.0, 0.8, 0.65)
	fill.light_energy = FILL_ENERGY
	fill.omni_range = 9.0
	add_child(fill)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.5, 4.0, -4.5)
	var key_c: Color = th.get("key", th.light)
	rim.light_color = RIM_COOL if key_c.r >= key_c.b else RIM_WARM
	rim.light_energy = RIM_ENERGY
	rim.omni_range = 10.0
	add_child(rim)
	if Look.cinder():
		# The same three lights as the land: the closed sky, the pyre behind the foe, the coal at the heir's hip.
		moon.light_color = Color("#A9B4CC")
		fill.light_color = Color("#FF8A3A")
		fill.light_energy = FILL_ENERGY * 0.8
		rim.light_color = Color("#FF6A22")

	var stone := Mats.std({"albedo_color": th.stone, "roughness": 0.9})
	var dark := Mats.std({"albedo_color": (th.stone as Color).darkened(0.45), "roughness": 1.0})

	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 9.0
	floor_mesh.bottom_radius = 9.0
	floor_mesh.height = 0.4
	floor_mesh.radial_segments = 48
	_mesh(floor_mesh, Vector3(0, -0.2, 0), stone)
	var inlay := CylinderMesh.new()
	inlay.top_radius = 3.2
	inlay.bottom_radius = 3.2
	inlay.height = 0.02
	inlay.radial_segments = 48
	_mesh(inlay, Vector3(0, 0.01, 0), dark)

	var ember := Mats.std({"albedo_color": th.light, "emission_enabled": true, "emission": th.light, "emission_energy_multiplier": 3.0})
	for i in (0 if outdoor else 10):
		var a := TAU * i / 10.0 + 0.3
		var p := Vector3(cos(a) * 7.5, 0, sin(a) * 7.5)
		var pillar := BoxMesh.new()
		pillar.size = Vector3(0.9, 6.0 + (i % 3) * 1.2, 0.9)
		_ring.append(_mesh(pillar, p + Vector3(0, pillar.size.y * 0.5, 0), stone))
		ring.append([p, 0.75, pillar.size.y])
		if i % 2 == 0:
			var bowl := SphereMesh.new()
			bowl.radius = 0.18
			bowl.height = 0.3
			var tp := Vector3(cos(a) * 6.6, 2.4, sin(a) * 6.6)
			_ring.append(_mesh(bowl, tp, ember))
			var l := OmniLight3D.new()
			l.position = tp
			l.light_color = th.light
			l.light_energy = TORCH_ENERGY
			l.omni_range = 9.0
			add_child(l)
			_torches.append(l)

	if outdoor:
		for i in 7:
			var a2 := TAU * i / 7.0 + 0.5
			var rock := MeshKit.lathe([[0.0, 0.0], [0.7, 0.05], [0.55, 1.2 + (i % 3) * 0.6], [0.2, 1.9 + (i % 3) * 0.7], [0.0, 2.0 + (i % 3) * 0.7]], 6)
			_ring.append(_mesh(rock, Vector3(cos(a2) * 7.5, 0, sin(a2) * 7.5), dark))
			ring.append([Vector3(cos(a2) * 7.5, 0, sin(a2) * 7.5), 0.85, 2.1 + (i % 3) * 0.7])
	var embers := CPUParticles3D.new()
	embers.amount = 40
	embers.lifetime = 5.0
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(6, 0.2, 6)
	embers.direction = Vector3.UP
	embers.spread = 25.0
	embers.gravity = Vector3(0, 0.25, 0)
	embers.initial_velocity_min = 0.2
	embers.initial_velocity_max = 0.6
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	q.material = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "billboard_mode": BaseMaterial3D.BILLBOARD_PARTICLES, "albedo_color": Color(1.0, 0.55, 0.2)})
	embers.mesh = q
	add_child(embers)
	Look.indoors(self, self, env, outdoor, false, Vector3(0, 2.5, 0))


func _mesh(mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	add_child(mi)
	return mi


## The duel's camera stands at `cam` and looks at a foe at `foe` (this node's space): what stands on the ring between
## them, or about the camera, is not drawn. A tall foe sends the camera back to the ring and past it (duel_fit.gd), and
## one pillar stands right on its way: it filled the screen (owner's test build, 23 Dec: the Cinder Warden unseen).
func clear_view(cam: Vector3, foe: Vector3) -> void:
	var a := Vector2(foe.x, foe.z)
	var b := Vector2(cam.x, cam.z)
	for m: MeshInstance3D in _ring:
		var p := Vector2(m.position.x, m.position.z)
		m.visible = p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) > CLEAR


func _process(delta: float) -> void:
	_t += delta
	for i in _torches.size():
		_torches[i].light_energy = TORCH_ENERGY + sin(_t * 9.0 + i * 1.7) * 0.25 + sin(_t * 23.0 + i) * 0.15

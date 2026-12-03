extends RefCounted

## Debug only (lane B1, docs/art/DIRECTIONS.md): the three candidate art directions as switchable looks.
## `--look=a` Cinderlight, `--look=b` The Ash Ledger, `--look=c` Hearth and Hoar. With no `--look` argument every
## function here returns its input (or does nothing), so normal play is the game as it was.
##
## What a look changes: the palette of the ground, trees, props and fighters (`tint`), the sky, fog and lights (`env`),
## a fighter's proportions, edge treatment and gear silhouette (`style`, `dress`), ambient effects (`fx`, `tick`),
## the duel HUD's colours and frames (`ui`, `ui_shape`) and the duel camera's framing in a narrow window (`fov`).
## Nothing here loads a texture or any other imported asset.

const NAMES := {"a": "Cinderlight", "b": "The Ash Ledger", "c": "Hearth and Hoar"}
const EMBER := Color("#FF6A1E")
const BONE := Color("#CFC6B4")
const SOOT := Color("#161417")
const INK := Color("#1B1819")
const PAPER := Color("#D8D0BF")
const OATH_RED := Color("#A3261C")
const HOAR := Color("#7A88A0")
const AMBER := Color("#FFB45E")
## The carried light: energy and reach in metres.
const LAMP := {"a": [2.2, 6.5], "c": [4.5, 13.0]}
## One spot colour per region for the Ash Ledger (the rest of the page is paper and ink).
const SPOT := {"village": Color("#B9893A"), "meadow": Color("#8C9A4A"), "forest": Color("#4F6B4A"), "marsh": Color("#3F7A78"),
	"quarry": Color("#A0603A"), "ruins": Color("#6A6488"), "ashlands": Color("#C4521E")}

static var _read := false
static var _id := ""
static var _mats := {}
static var _shaders := {}
static var _nodes := {}


static func id() -> String:
	if not _read:
		_read = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--look=") and NAMES.has(a.trim_prefix("--look=")):
				_id = a.trim_prefix("--look=")
	return _id


static func on() -> bool:
	return id() != ""


## Textured ground and trees are kept in Cinderlight and Hearth and Hoar; the Ash Ledger is flat colour only.
static func flat_world() -> bool:
	return id() == "b"


# ---------------------------------------------------------------- palette

## The colour a look gives a surface. `kind`: "ground", "leaf", "bark", "stone", "prop", "glow" (emissive),
## "body" / "accent" (a fighter's armour and identity colour; `hero` tells the heir from everyone else).
static func tint(c: Color, kind: String, hero := false, biome := "") -> Color:
	match id():
		"a":
			return _tint_a(c, kind, hero)
		"b":
			return _tint_b(c, kind, hero, biome)
		"c":
			return _tint_c(c, kind, hero)
	return c


static func _hsv(c: Color, s_mul: float, v_mul: float) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * s_mul, 0.0, 1.0), clampf(c.v * v_mul, 0.0, 1.0), c.a)


## Cinderlight: a soot-grey world; only fire keeps its colour.
static func _tint_a(c: Color, kind: String, hero: bool) -> Color:
	match kind:
		"glow":
			return Color.from_hsv(0.055, 0.9, maxf(c.v, 0.9), c.a)
		"ground":
			return _hsv(c, 0.28, 0.82).lerp(Color("#2E2B2E"), 0.2)
		"leaf":
			return _hsv(c, 0.3, 0.42).lerp(Color("#1E1C20"), 0.3)
		"bark":
			return _hsv(c, 0.3, 0.5)
		"body":
			return Color("#45434A") if hero else _hsv(c, 0.25, 0.72)
		"accent":
			return Color("#B8401C") if hero else _hsv(c, 0.35, 0.6).lerp(BONE, 0.25)
	return _hsv(c, 0.25, 0.62)


## The Ash Ledger: paper, ink and one spot colour.
static func _tint_b(c: Color, kind: String, hero: bool, biome: String) -> Color:
	var spot: Color = SPOT.get(biome, Color.from_hsv(c.h, 0.5, 0.6))
	match kind:
		"glow":
			return Color("#D9481E")
		"ground":
			# Paper carrying a wash of the region's spot colour; roads and shores stay as lighter and darker paper.
			return PAPER.lerp(Color.from_hsv(c.h, clampf(c.s * 0.6, 0.0, 0.35), 0.74), 0.5).lerp(spot, 0.2).darkened(clampf((0.5 - c.v) * 0.5, 0.0, 0.2))
		"leaf":
			return Color.from_hsv(c.h, clampf(c.s * 0.75, 0.0, 0.5), 0.42 + c.v * 0.25)
		"bark":
			return Color("#2B2624")
		"stone":
			return Color.from_hsv(c.h, 0.05, 0.38 + c.v * 0.35)
		"body":
			return Color("#3B3736") if hero else Color.from_hsv(c.h, clampf(c.s * 0.3, 0.0, 0.2), 0.3 + c.v * 0.25)
		"accent":
			return OATH_RED if hero else Color.from_hsv(c.h, clampf(c.s * 0.7, 0.0, 0.6), 0.5 + c.v * 0.2)
	return Color.from_hsv(c.h, clampf(c.s * 0.4, 0.0, 0.3), 0.22 + c.v * 0.6)


## Hearth and Hoar: the world outside the fire's reach is cold and pale; warmth is carried.
static func _tint_c(c: Color, kind: String, hero: bool) -> Color:
	match kind:
		"glow":
			return Color.from_hsv(0.085, 0.75, 1.0, c.a)
		"ground":
			return _hsv(c, 0.5, 0.95).lerp(HOAR * 0.62, 0.42)
		"leaf":
			return _hsv(c, 0.55, 0.8).lerp(Color("#3E4C5E"), 0.35)
		"bark":
			return _hsv(c, 0.5, 0.7).lerp(Color("#2C2F3A"), 0.3)
		"body":
			return Color("#7A6A5A") if hero else _hsv(c, 0.35, 0.85).lerp(Color("#8494AA"), 0.45)
		"accent":
			return Color("#D07A2A") if hero else _hsv(c, 0.5, 0.9).lerp(Color("#9FC0E0"), 0.45)
	return _hsv(c, 0.5, 0.85).lerp(HOAR * 0.8, 0.35)


## The kind of surface behind a material key of `overworld_kit.gd` `mat()`.
static func kit_tint(key: String, c: Color, glow: float) -> Color:
	if not on():
		return c
	if glow >= 1.0 or key in ["fire", "pyre", "window", "ashglow"]:
		return tint(c, "glow")
	if key == "tower" or key == "ashbark":
		return {"a": Color("#0C0B0D"), "b": INK, "c": Color("#14161C")} [id()]
	if key.begins_with("stone") or key == "anvil":
		return tint(c, "stone")
	if key in ["wood", "bark_solo", "thatch"]:
		return tint(c, "bark") if id() != "b" else Color("#4A403A") if key == "thatch" else Color("#352E2A")
	return tint(c, "prop")


## A material from `overworld_kit.gd` `mat()` after it is made: toon bands and an ink line in the Ash Ledger.
static func kit_finish(key: String, m: StandardMaterial3D) -> void:
	if id() != "b":
		return
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	if key != "ground" and not m.emission_enabled:
		m.next_pass = outline(0.05, 10.0)


# ---------------------------------------------------------------- shaders

static func _shader(key: String, code: String) -> Shader:
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = code
		_shaders[key] = s
	return _shaders[key]


## The Ash Ledger's ink line: the mesh again, pushed out along its normals, back faces only. The width grows with
## distance (up to `far_k` times) so the line stays about as thick on screen.
static func outline(width: float, far_k: float) -> ShaderMaterial:
	var key := "outline|%.3f|%.1f" % [width, far_k]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = _shader("outline", """
shader_type spatial;
render_mode unshaded, cull_front;
uniform vec3 ink : source_color = vec3(0.1, 0.09, 0.09);
uniform float width = 0.015;
uniform float far_k = 6.0;
void vertex() {
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float s = length(MODEL_MATRIX[1].xyz);
	VERTEX += NORMAL * width * clamp(d * 0.12, 1.0, far_k) / max(s, 0.001);
}
void fragment() {
	ALBEDO = ink;
}
""")
		m.set_shader_parameter("ink", INK)
		m.set_shader_parameter("width", width)
		m.set_shader_parameter("far_k", far_k)
		_mats[key] = m
	return _mats[key]


## Cinderlight's edge: every fighter is edged in ember light on the side that faces the pyre.
static func ember_rim() -> ShaderMaterial:
	if not _mats.has("rim"):
		var m := ShaderMaterial.new()
		m.shader = _shader("rim", """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform vec3 col : source_color = vec3(1.0, 0.42, 0.12);
uniform vec3 pyre_dir = vec3(0.0, 0.2, -1.0);
uniform float power = 2.4;
varying vec3 wn;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float n = 0.12 + 0.88 * smoothstep(-0.5, 0.6, dot(normalize(wn), normalize(pyre_dir)));
	ALBEDO = col * f * n * power;
}
""")
		_mats["rim"] = m
	return _mats["rim"]


## Hearth and Hoar: hoar frost settles on whatever faces up; warm light melts it (it fades inside the lantern's reach).
static func hoar_cap() -> ShaderMaterial:
	if not _mats.has("hoar"):
		var m := ShaderMaterial.new()
		m.shader = _shader("hoar", """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform vec3 col : source_color = vec3(0.62, 0.72, 0.86);
uniform vec3 warm_at = vec3(0.0);
uniform float warm_r = 7.0;
varying vec3 wn;
varying vec3 wp;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float up = smoothstep(0.35, 0.9, normalize(wn).y);
	float cold = smoothstep(warm_r * 0.5, warm_r * 1.3, distance(wp, warm_at));
	ALBEDO = col * up * cold * 0.42;
}
""")
		_mats["hoar"] = m
	return _mats["hoar"]


static func _sky_shader() -> Shader:
	return _shader("sky", """
shader_type sky;
uniform vec3 top : source_color = vec3(0.1);
uniform vec3 horizon : source_color = vec3(0.3);
uniform vec3 glow : source_color = vec3(1.0, 0.4, 0.1);
uniform vec3 glow_dir = vec3(0.0, 0.25, -1.0);
uniform float glow_power = 6.0;
uniform float glow_amount = 1.0;
uniform vec3 cloud : source_color = vec3(0.2);
uniform float cloud_amount = 0.5;
float bands(vec2 p) {
	float v = sin(p.x * 1.3 + sin(p.y * 0.7) * 1.6) * 0.5 + sin(p.y * 2.1 + sin(p.x * 0.9) * 1.2) * 0.3 + sin((p.x + p.y) * 3.7) * 0.2;
	return v * 0.5 + 0.5;
}
void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(horizon, top, pow(h, 0.45));
	vec2 p = d.xz / max(d.y + 0.12, 0.08);
	float cl = smoothstep(0.45, 0.8, bands(p * 1.4)) * smoothstep(0.02, 0.25, d.y);
	c = mix(c, cloud, cl * cloud_amount);
	float g = pow(max(dot(d, normalize(glow_dir)), 0.0), glow_power);
	// The pyre lights the cloud from below: strongest low over the tower, and brighter on the cloud bands.
	c += glow * g * glow_amount * (0.4 + 0.85 * cl) * (1.0 - 0.6 * h);
	if (d.y < 0.0) {
		c = mix(horizon, horizon * 0.5, clamp(-d.y * 3.0, 0.0, 1.0));
	}
	COLOR = c;
}
""")


# ---------------------------------------------------------------- sky, fog and light (the land)

## Called at the end of `OverworldSky._apply_light`, which has just set today's values.
static func env(sky: Node) -> void:
	if not on():
		return
	var e: Environment = sky._env
	var sun: DirectionalLight3D = sky._sun
	var ow: Node3D = sky.ow
	var bio: Dictionary = Land.BIOMES[ow._biome if ow._biome != "" else "village"]
	if not _nodes.has("sky") or e.sky.sky_material != _nodes.sky:
		var sm := ShaderMaterial.new()
		sm.shader = _sky_shader()
		e.sky.sky_material = sm
		_nodes["sky"] = sm
		_nodes["sky_sig"] = ""
	var sm2: ShaderMaterial = _nodes.sky
	var hero: Vector3 = ow.hero_pos
	var to_tower := Vector3(Land.TOWER.x - hero.x, 0.0, Land.TOWER.y - hero.z)
	var dist := to_tower.length()
	var tdir := to_tower.normalized() if dist > 1.0 else Vector3(0, 0, -1)
	var near := clampf(1.0 - dist / 420.0, 0.15, 1.0)  # how strongly the pyre is felt here
	var p := {}
	match id():
		"a":
			sun.light_color = Color("#A9B4CC")
			sun.light_energy *= 0.5
			sun.rotation_degrees.x = -62.0
			e.ambient_light_color = Color("#3F4250").lerp(bio.amb, 0.15)
			e.ambient_light_energy *= 0.8
			var fog := Color("#2B2523").lerp((bio.fog as Color) * 0.35, 0.3).lerp(Color("#5A2E1A"), 0.25 * near)
			e.fog_light_color = fog
			e.fog_density = 0.009
			e.fog_sky_affect = 0.12
			p = {"top": Color("#121116"), "horizon": fog, "glow": Color("#FF5A14"), "glow_dir": (tdir + Vector3(0, 0.16, 0)).normalized(),
				"glow_power": 9.0, "glow_amount": 0.3 + 0.75 * near, "cloud": Color("#241F23"), "cloud_amount": 0.8}
		"b":
			sun.light_color = Color("#FFF7EA")
			sun.light_energy = 0.6
			sun.rotation_degrees.x = -48.0
			e.ambient_light_color = Color("#B9B2A6")
			e.ambient_light_energy = 0.72
			e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			var paper := PAPER.lerp(SPOT.get(ow._biome, PAPER), 0.07)
			e.fog_light_color = paper
			e.fog_density = 0.0055
			e.fog_sky_affect = 0.0
			p = {"top": paper.darkened(0.1), "horizon": paper, "glow": Color("#B8451E"), "glow_dir": (tdir + Vector3(0, 0.1, 0)).normalized(),
				"glow_power": 40.0, "glow_amount": 0.25 * near, "cloud": Color("#8E8880"), "cloud_amount": 0.32}
		"c":
			sun.light_color = Color("#8EA4CE")
			sun.light_energy *= 0.95
			sun.rotation_degrees.x = -38.0
			e.ambient_light_color = Color("#566684")
			e.ambient_light_energy *= 0.85
			var fog_c := Color("#6C7A94").lerp((bio.fog as Color), 0.2) * 0.72
			fog_c.a = 1.0
			e.fog_light_color = fog_c
			e.fog_density = 0.0085
			e.fog_sky_affect = 0.1
			p = {"top": Color("#1E2538"), "horizon": fog_c, "glow": Color("#FFA050"), "glow_dir": (tdir + Vector3(0, 0.3, 0)).normalized(),
				"glow_power": 24.0, "glow_amount": 0.5 + 0.7 * near, "cloud": Color("#3A435A"), "cloud_amount": 0.8}
	# The sky is only redrawn when a value changes by a visible amount (each change rebuilds its reflection map).
	var sig := "%s|%.2f|%.2f|%.1f|%s" % [ow._biome, tdir.x, tdir.z, near * 10.0, (p.horizon as Color).to_html()]
	if sig != _nodes.sky_sig:
		_nodes.sky_sig = sig
		for k in p:
			sm2.set_shader_parameter(k, p[k])
	var pyre: DirectionalLight3D = _nodes.get("pyre")
	if pyre != null and is_instance_valid(pyre):
		# Light travelling from the tower's crown toward the hero, low over the land.
		pyre.look_at_from_position(Vector3.ZERO, -tdir + Vector3(0, -0.2, 0))
		pyre.light_energy = (0.5 + 0.9 * near) if id() == "a" else 0.18 + 0.25 * near
	if _mats.has("rim"):
		(_mats.rim as ShaderMaterial).set_shader_parameter("pyre_dir", (tdir + Vector3(0, 0.25, 0)).normalized())


# ---------------------------------------------------------------- ambient effects (the land)

## Built once per land scene, after the camera and the hero exist.
static func fx(ow: Node3D) -> void:
	if not on():
		return
	if id() in ["a", "c"]:
		var pyre := DirectionalLight3D.new()
		pyre.light_color = Color("#FF6A22") if id() == "a" else Color("#FFA860")
		pyre.shadow_enabled = false
		pyre.light_specular = 0.0
		ow.add_child(pyre)
		_nodes["pyre"] = pyre
		ow.add_child(_beacon())
	ow.add_child(_ash(ow))
	if id() in ["a", "c"]:
		# The carried fire. Hearth and Hoar: the heir's lantern lights a pool of the cold land warm.
		# Cinderlight: the coal at the hip is a small light that shows a foe's face at sword's length and little else.
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#FFB060") if id() == "c" else Color("#FF8A3A")
		lamp.light_energy = LAMP[id()][0]
		lamp.omni_range = LAMP[id()][1]
		lamp.omni_attenuation = 1.0
		lamp.shadow_enabled = false
		ow.add_child(lamp)
		_nodes["lamp"] = lamp
	var layer := CanvasLayer.new()
	layer.layer = 0
	ow.add_child(layer)
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = _shader("veil", """
shader_type canvas_item;
render_mode blend_mul;
uniform vec3 edge : source_color = vec3(0.5);
uniform float reach = 0.9;
uniform float grain = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 q = UV - 0.5;
	float v = smoothstep(0.25, reach, length(q * vec2(1.0, 1.15)));
	vec3 c = mix(vec3(1.0), edge, v);
	// Paper tooth: a fixed fine speckle and faint laid lines (no screen read, so no extra buffer).
	vec2 px = floor(FRAGCOORD.xy * 0.5);
	float g = hash(px) * 0.6 + hash(floor(px * 0.25)) * 0.4;
	float laid = 0.5 + 0.5 * sin(FRAGCOORD.y * 0.9);
	c *= 1.0 - grain * (g * 0.8 + laid * 0.2);
	COLOR = vec4(c, 1.0);
}
""")
	var edge_c: Color = {"a": Color("#3A2A24"), "b": Color("#CFC5B2"), "c": Color("#4A5670")} [id()]
	vm.set_shader_parameter("edge", edge_c)
	vm.set_shader_parameter("reach", 0.95 if id() == "a" else 1.05)
	vm.set_shader_parameter("grain", 0.1 if id() == "b" else 0.0)
	veil.material = vm
	layer.add_child(veil)


## The pyre's column: light standing from the tower's crown into the cloud, seen from anywhere on the land.
static func _beacon() -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(Land.TOWER.x, 0.0, Land.TOWER.y)
	var m := ShaderMaterial.new()
	m.shader = _shader("beacon", """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.4, 0.1);
uniform float power = 1.0;
void vertex() {
	// Turn the card about its upright axis to face the camera.
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - base;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), vec3(to_cam.x, 0.0, to_cam.z)));
	vec3 world = base + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float core = pow(1.0 - x, 6.0);
	float halo = pow(1.0 - x, 1.6) * 0.35;
	float up = 1.0 - UV.y;
	float fade = smoothstep(0.0, 0.08, up) * (0.35 + 0.65 * smoothstep(1.0, 0.25, up));
	ALBEDO = col * (core + halo) * fade * power;
}
""")
	m.set_shader_parameter("col", Color("#FF5A14") if id() == "a" else Color("#FFA050"))
	m.set_shader_parameter("power", 1.5 if id() == "a" else 0.9)
	var q := QuadMesh.new()
	q.size = Vector2(70.0, 420.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(0, 116.0 + 210.0, 0)
	mi.material_override = m
	mi.extra_cull_margin = 500.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n


## Ash in the air, everywhere: dark flakes and sparks (Cinderlight), flecks of ink (Ash Ledger), pale slow ash (Hearth and Hoar).
static func _ash(_ow: Node3D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = {"a": 220, "b": 70, "c": 260} [id()]
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18, 7, 18)
	p.direction = Vector3(0.35, -1, 0.5)
	p.spread = 25.0
	p.gravity = Vector3(0.12, -0.18, 0.2)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 1.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035) if id() != "b" else Vector2(0.07, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = {"a": Color("#8A817A"), "b": INK, "c": Color("#DCE4F0")} [id()]
	if id() == "a":
		# One flake in six is a live spark.
		m.vertex_color_use_as_albedo = true
		var g := Gradient.new()
		g.set_offset(0, 0.0)
		g.set_color(0, Color(0.55, 0.52, 0.5))
		g.add_point(0.82, Color(0.55, 0.52, 0.5))
		g.add_point(0.84, Color(2.2, 0.7, 0.15))
		g.set_color(g.get_point_count() - 1, Color(2.2, 0.7, 0.15))
		p.color_initial_ramp = g
		m.albedo_color = Color.WHITE
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nodes["ash"] = p
	return p


## Every frame on the land (after the camera has moved).
static func tick(ow: Node3D) -> void:
	if not on():
		return
	var cam := ow.get_viewport().get_camera_3d()
	var ash: CPUParticles3D = _nodes.get("ash")
	if ash != null and is_instance_valid(ash) and cam != null:
		cam.far = maxf(cam.far, 520.0)  # the pyre's column is seen from the far end of the land
		var f: Vector3 = -cam.global_transform.basis.z
		ash.global_position = cam.global_position + Vector3(f.x, 0, f.z).normalized() * 12.0 + Vector3(0, 3.0, 0)
	var lamp: OmniLight3D = _nodes.get("lamp")
	if lamp != null and is_instance_valid(lamp) and ow.hero != null:
		var hb: Basis = ow.hero.global_transform.basis
		lamp.global_position = ow.hero.global_position + hb.orthonormalized() * (Vector3(-0.24, 2.6, 0.2) if id() == "c" else Vector3(-0.35, 1.2, -0.3))
		lamp.light_energy = float(LAMP[id()][0]) + sin(Time.get_ticks_msec() * 0.011) * 0.12 + sin(Time.get_ticks_msec() * 0.0237) * 0.08
		if _mats.has("hoar"):
			(_mats.hoar as ShaderMaterial).set_shader_parameter("warm_at", ow.hero.global_position)


# ---------------------------------------------------------------- fighters

## A fighter's build options after the style table and the gear overrides are merged (`PlaceholderVisual._build`).
static func style(st: Dictionary, style_name: String) -> void:
	var hero := style_name == "hero"
	match id():
		"a":
			# Heavy, top-weighted, hunched under ash-laden cloaks.
			st.bulk = float(st.bulk) * 1.1
			st.hunch = float(st.get("hunch", 0.0)) + 4.0
			if hero:
				st.cape = 1.1
				st["fur"] = true
				st["runes"] = true
				st["rune_color"] = Color("#FF6A1E")
				st["rune_power"] = 3.5
		"b":
			# Cut-out heraldic figures: a tabard on everyone, tall crests.
			st["tabard"] = true
			if hero:
				st["plume"] = true
				st["cape"] = 0.0
				st["half_cape"] = true
		"c":
			# Tall and narrow, long cloaks, long blades.
			st.bulk = float(st.bulk) * 0.88
			st.blade = [float(st.blade[0]) * 1.12, float(st.blade[1]) * 0.9]
			if hero or float(st.get("cape", 0.0)) > 0.0:
				st.cape = maxf(float(st.get("cape", 0.0)), 1.0) * 1.25


## Head size against today's (1.0). Cinderlight: small heads on heavy bodies; the Ash Ledger: larger, readable helms;
## Hearth and Hoar: small heads on tall bodies.
static func head_scale() -> float:
	return {"a": 0.86, "b": 1.12, "c": 0.84}.get(id(), 1.0)


## Scale the helm parts added to `torso` from child `from` on, about the neck at height `neck_y`.
static func scale_head(torso: Node3D, from: int, neck_y: float) -> void:
	var k := head_scale()
	if k == 1.0:
		return
	for i in range(from, torso.get_child_count()):
		var n := torso.get_child(i) as Node3D
		n.position = Vector3(n.position.x * k, neck_y + (n.position.y - neck_y) * k, n.position.z * k)
		n.scale *= k


## How tall a figure stands against today's (applied to its body, so the feet stay on the ground).
static func height() -> float:
	return {"a": 0.96, "c": 1.07}.get(id(), 1.0)


## A fighter's material after `_metal` made it.
static func fighter_mat(m: StandardMaterial3D) -> void:
	match id():
		"a":
			m.metallic = 0.1
			m.roughness = 0.85
			m.rim = 0.25
			m.emission = m.albedo_color * 0.42
			m.next_pass = ember_rim()
		"b":
			m.metallic = 0.0
			m.roughness = 1.0
			m.rim_enabled = false
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			m.emission = m.albedo_color * 0.22
			m.next_pass = outline(0.016, 5.0)
		"c":
			m.metallic = 0.2
			m.roughness = 0.7
			m.rim = 0.5
			m.emission = m.albedo_color * 0.18
			m.next_pass = hoar_cap()


## The eye-slit light. Cinderlight: ember for the heir, bone-pale for the land's foes; the Ash Ledger: none (the
## face is solid ink); Hearth and Hoar: frost-pale for foes, warm for the heir.
static func eye(c: Color, hero: bool) -> Color:
	match id():
		"a":
			return EMBER if hero else c.lerp(BONE, 0.55)
		"b":
			return Color.BLACK
		"c":
			return AMBER if hero else Color("#BFE4FF")
	return c


## Gear that belongs to a look, added after the figure is built: the heir's silhouette signature.
static func dress(v: Node3D, torso: Node3D, hero: bool, bulk: float, accent: Color) -> void:
	if not on() or not hero:
		return
	match id():
		"a":
			# A coal carried at the hip in an iron cage: the heir is the only warm thing between the hearth and the pyre.
			var coal := StandardMaterial3D.new()
			coal.albedo_color = Color.BLACK
			coal.emission_enabled = true
			coal.emission = EMBER
			coal.emission_energy_multiplier = 4.0
			var s := SphereMesh.new()
			s.radius = 0.07
			s.height = 0.14
			s.radial_segments = 8
			s.rings = 4
			_part(torso, s, Vector3(-0.27 * bulk, -0.02, -0.1), coal)
			var cage := StandardMaterial3D.new()
			cage.albedo_color = Color("#1A181A")
			_part(torso, MeshKit.lathe([[0.0, -0.11], [0.095, -0.09], [0.1, -0.07], [0.0, -0.07]], 6), Vector3(-0.27 * bulk, -0.02, -0.1), cage)
			_part(torso, MeshKit.lathe([[0.0, 0.1], [0.1, 0.08], [0.095, 0.06], [0.0, 0.06]], 6), Vector3(-0.27 * bulk, -0.02, -0.1), cage)
		"b":
			# The line's banner on a back pole: the names, carried up the stair. It is the one red mark on the page.
			var pole := StandardMaterial3D.new()
			pole.albedo_color = Color("#2B2624")
			pole.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			pole.next_pass = outline(0.016, 5.0)
			_part(torso, MeshKit.lathe([[0.022, 0.0], [0.02, 1.75], [0.05, 1.8], [0.0, 1.9]], 6), Vector3(0.12, 0.1, 0.24 * bulk), pole, Vector3(-6, 0, 0))
			var cloth := ShaderMaterial.new()
			cloth.shader = _shader("banner", """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform vec3 tint : source_color = vec3(0.64, 0.15, 0.11);
uniform vec3 ink : source_color = vec3(0.1, 0.09, 0.09);
void vertex() {
	float w = UV.y;
	VERTEX.z += sin(TIME * 2.1 + UV.y * 5.0) * 0.05 * w;
	VERTEX.x += sin(TIME * 1.6 + UV.y * 4.0) * 0.03 * w;
}
void fragment() {
	// A swallow-tailed pennon ruled like a ledger page: thirty lines, one hand.
	float tail = abs(UV.x - 0.5) * 2.0;
	if (UV.y > 0.78 + 0.22 * tail) { discard; }
	float rule = step(0.72, fract(UV.y * 15.0)) * step(0.16, UV.x) * step(UV.x, 0.84) * step(UV.y, 0.72);
	float edge = step(UV.x, 0.06) + step(0.94, UV.x) + step(UV.y, 0.03);
	ALBEDO = mix(tint, ink, clamp(rule * 0.75 + edge, 0.0, 1.0));
}
""")
			cloth.set_shader_parameter("tint", OATH_RED)
			var q := QuadMesh.new()
			q.size = Vector2(0.34, 1.0)
			q.subdivide_depth = 8
			_part(torso, q, Vector3(0.12 + 0.19, 1.3, 0.24 * bulk + 0.16), cloth, Vector3(-6, 0, 0))
		"c":
			# The hearth's coal in a lantern on a crook over the shoulder: the light the heir walks in.
			var iron := StandardMaterial3D.new()
			iron.albedo_color = Color("#2A2C34")
			iron.roughness = 0.7
			var crook := MeshKit.tube(PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0, 1.5, 0.04), Vector3(-0.05, 1.78, 0.02), Vector3(-0.22, 1.86, -0.04), Vector3(-0.34, 1.76, -0.08)]),
				PackedFloat32Array([0.022, 0.02, 0.018, 0.016, 0.012]), 6)
			_part(torso, crook, Vector3(0.1, 0.1, 0.25 * bulk), iron)
			var flame := StandardMaterial3D.new()
			flame.albedo_color = Color.BLACK
			flame.emission_enabled = true
			flame.emission = AMBER
			flame.emission_energy_multiplier = 2.2
			var at := Vector3(0.1 - 0.34, 0.1 + 1.6, 0.25 * bulk - 0.08)
			_part(torso, MeshKit.lathe([[0.0, -0.1], [0.06, -0.08], [0.075, 0.0], [0.05, 0.09], [0.0, 0.12]], 6), at, flame)
			_part(torso, MeshKit.lathe([[0.0, 0.11], [0.09, 0.1], [0.03, 0.17], [0.0, 0.2]], 6), at, iron)
			_part(torso, MeshKit.lathe([[0.0, -0.13], [0.07, -0.12], [0.085, -0.1], [0.0, -0.1]], 6), at, iron)


static func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## A cloak's or tabard's colour (cloth has its own shader; the look only recolours it).
static func cloth(c: Color, hero: bool) -> Color:
	match id():
		"a":
			return Color("#5A1E12") if hero else _hsv(c, 0.3, 0.5)
		"b":
			return OATH_RED if hero else Color.from_hsv(c.h, clampf(c.s * 0.7, 0.0, 0.55), 0.5)
		"c":
			return Color("#8A3E1C") if hero else _hsv(c, 0.4, 0.8).lerp(Color("#6E7F98"), 0.5)
	return c


# ---------------------------------------------------------------- duel camera and HUD

## The duel camera's vertical field of view for this window. The game frames duels for a 16:9 window and keeps the
## vertical angle, so a narrower window crops the sides and the hero leaves the frame; a look keeps the 16:9 width.
static func fov(base: float, view: Vector2) -> float:
	if not on() or view.y <= 0.0:
		return base
	var aspect := view.x / view.y
	if aspect >= 16.0 / 9.0:
		return base
	return minf(rad_to_deg(2.0 * atan(tan(deg_to_rad(base) * 0.5) * (16.0 / 9.0) / aspect)), 82.0)


## A HUD colour by role: "gold" (rules, names), "text", "hp", "foe_hp", "posture", "guard", "track" (bar background),
## "frame", "panel".
static func ui(role: String, c: Color) -> Color:
	var t := {}
	match id():
		"a":
			t = {"gold": Color("#E8A45A"), "text": BONE, "hp": Color("#D8D0C0"), "foe_hp": Color("#E0521A"), "posture": Color("#FFB040"),
				"guard": Color("#8E96A8"), "track": Color("#0E0D0F"), "frame": Color("#7A3A1C"), "panel": Color("#141214")}
		"b":
			t = {"gold": INK, "text": INK, "hp": Color("#3B3736"), "foe_hp": OATH_RED, "posture": Color("#B9893A"),
				"guard": Color("#5A6470"), "track": Color("#E6DFCF"), "frame": INK, "panel": PAPER}
		"c":
			t = {"gold": AMBER, "text": Color("#F2ECE0"), "hp": Color("#FFB45E"), "foe_hp": Color("#A9C8EA"), "posture": Color("#FFE0A0"),
				"guard": Color("#8FA6D0"), "track": Color("#1A2030"), "frame": Color("#56607A"), "panel": Color("#1C2232")}
	if t.has(role):
		var o: Color = t[role]
		o.a = c.a
		return o
	return c


## The outline drawn round HUD text (the Ash Ledger prints ink on paper, so its halo is paper).
static func ui_outline(c: Color) -> Color:
	return Color(PAPER.r, PAPER.g, PAPER.b, c.a) if id() == "b" else c


## HUD text: pale text takes the look's text colour, gold its rule colour; coloured warnings keep their hue.
static func ui_text(c: Color) -> Color:
	if c.s < 0.2:
		return ui("text", c)
	if c.h > 0.07 and c.h < 0.17:
		return ui("gold", c)
	return c


## A bar's fill by what it measures, told from today's colour: green is the heir's health, red the foe's, yellow posture, blue guard.
static func ui_fill(c: Color) -> Color:
	if c.g > c.r and c.g > c.b:
		return ui("hp", c)
	if c.b > c.r:
		return ui("guard", c)
	if c.g > 0.6:
		return ui("posture", c)
	return ui("foe_hp", c)

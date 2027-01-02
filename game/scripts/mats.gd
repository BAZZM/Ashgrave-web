extends RefCounted

## The material and shader library (Stage 4 item 2; described in docs/PERF_BUDGET.md, "The material library").
## Every material and shader the game makes is made here, and every shader's source is below the functions.
## No class_name: `const Mats := preload("res://scripts/mats.gd")`. This script loads no other.
##
## shared: `std(props)`, `shaded(shader, params)`, or `has` / `peek` / `put` under the caller's key. One object for
##   each set of parameters. Never change one after it is made: everything that draws with it would change.
## own: `fresh(props)`, `fresh_shaded(shader, params)`, `copy(material)`. A new object each call, for what changes one
##   figure or one scene at a time (hit flash, tell glow, the veil, the sky). Not kept here.
## unload: `sweep(prefix)` forgets what nothing uses now, `release(prefix)` forgets whether used or not.
## Script text costs memory in the game, comments too, so the long explanation is in the document.

static var _mats := {}  # key -> Material (or null: "there is none", TexKit.cards)
static var _shaders := {}  # name -> Shader
static var made := 0  # material objects made through the library, shared or own
static var _cel := -1  # the ink-and-cel look (`--look=cel`): -1 not read yet
static var served := 0  # requests answered with a shared material that already existed


# ---------------------------------------------------------------- shaders

## The program called `name`, compiled once. The names are those of `code`.
static func shader(name: String) -> Shader:
	if not _shaders.has(name):
		var s := Shader.new()
		s.code = cel_code(name) if cel() and CEL_OF.has(name) else code(name)
		_shaders[name] = s
	return _shaders[name]


## The source of a program. TexKit's are one per treatment (`terrain1`, `water2`, `tri1h`: hard-edged, `tri1b`: blended).
static func code(name: String) -> String:
	match name:
		"outline": return OUTLINE
		"rim": return RIM
		"hoar": return HOAR
		"sky": return SKY
		"veil": return VEIL
		"wash": return WASH
		"beacon": return BEACON
		"banner": return BANNER
		"cloth": return CLOTH
		"cinder": return CINDER
		"tree": return _tree_code()
		"treecard": return _treecard_code()
		"celhull": return CELHULL
		"fighull": return FIGHULL
		"inkscreen": return INKSCREEN
		"celground": return CELGROUND
		"celink": return load("res://scripts/ground_ink.gd").CELINK  # desktop tier only: its source is not held on a phone
		"celearth": return load("res://scripts/ground_ink.gd").earth()
		"verge": return load("res://scripts/overworld_dress.gd").VERGE
		"healground": return load("res://land/heal.gd").GROUND
		"weather", "weatherfar": return load("res://land/weather_parts.gd").shader(name)
		"nowtsea": return load("res://scripts/sea_gate.gd").WATER
		"foeshade": return load("res://land/heal.gd").FOE_SHADE
		"foemask": return load("res://land/heal.gd").FOE_MASK
		"mjcel": return MJCEL
		"mjblade": return MJBLADE
		"inkshade": return INKSHADE
		"fxcard": return FXCARD
		"fxdot": return FXDOT
		"fxring": return FXRING
		"fxdome": return FXDOME
		"fxbeam": return FXBEAM
		"fxtrail": return FXTRAIL
		"fxaura": return FXAURA
	var t := int(name.trim_suffix("h").trim_suffix("b").right(1))
	if name.begins_with("terrain"):
		return _terrain_code(t)
	if name.begins_with("water"):
		return _water_code(t)
	if name.begins_with("tri"):
		return _tri_code(t, name.ends_with("h"))
	if name.begins_with("card"):
		return _card_code(t)
	if name.begins_with("armour"):
		return _armour_code(t)
	if name.begins_with("banner"):
		return _banner_code(t)
	push_error("Mats: no shader called " + name)
	return ""


## Let go of the shared materials named under `prefix` that nothing wears now; asked for again, they are made again. A named
## material stands here under its own key as well (std, shaded), so both entries go.
static func shed(prefix: String) -> void:
	var names := {}  # object id -> its keys
	for k: String in _mats:
		if _mats[k] != null:
			var id: int = _mats[k].get_instance_id()
			if not names.has(id):
				names[id] = []
			names[id].append(k)
	for keys: Array in names.values():
		if keys.any(func(k: String) -> bool: return k.begins_with(prefix)):
			var m: Material = _mats[keys[0]]
			if m.get_reference_count() <= keys.size() + 1:  # the entries' own and `m`
				for k: String in keys:
					_mats.erase(k)


# ---------------------------------------------------------------- own materials (one object per call)

## A new StandardMaterial3D with `props` set (property name -> value, in the order given).
static func fresh(props := {}) -> StandardMaterial3D:
	made += 1
	var m := StandardMaterial3D.new()
	for k in props:
		if not (k in m):
			push_error("Mats: StandardMaterial3D has no property " + str(k))
		m.set(k, props[k])
	if cel():
		_cel_std(m)
	return m


## A new ShaderMaterial on the program `shader_name` with `params` set (uniform name -> value).
static func fresh_shaded(shader_name: String, params := {}) -> ShaderMaterial:
	made += 1
	var m := ShaderMaterial.new()
	m.shader = shader(shader_name)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


## A copy of `m` for one owner to change (its shader and textures are still shared).
static func copy(m: Material) -> Material:
	made += 1
	return m.duplicate()


# ---------------------------------------------------------------- the ink-and-cel look (docs/ART_BIBLE_CEL.md)

## The palette of docs/ART_BIBLE_CEL.md section 10 (Medieval Ninja Magic, 22 Dec 2026; the constants keep their first
## names): night ink, indigo (DEEP), moonlit slate (ASH), paper (BONE); vermilion (BLOOD) the loud accent, lantern amber
## (EMBER), brass (GOLD); spirit jade is magic's light and nothing else's. `cel_grey` is the ramp ink, indigo, slate,
## paper: each is placed at the luminance it has, so it maps to itself.
const CEL_INK := Color("#0D0F1A")
const CEL_DEEP := Color("#2C3557")
const CEL_ASH := Color("#69768F")
const CEL_BONE := Color("#EFE7D2")
const CEL_BLOOD := Color("#D23A2A")
const CEL_EMBER := Color("#FFB347")
const CEL_GOLD := Color("#D9A441")
const CEL_SPIRIT := Color("#3FE0B0")
## What a crown of leaves is lifted toward on the desktop tier (overworld_kit.gd LEAF_LIFT).
const CEL_LEAF := Color("#6FA67A")
## The programs that have a cel version (`cel_code`); the rest are the same in every look.
const CEL_OF := {"sky": true, "beacon": true, "cinder": true}


## Whether the game runs in the ink-and-cel look: the default since Build 26 (`--look=cel` / `?look=cel` still name it;
## `--look=a` gives plain Cinderlight, `--look=classic` the look before Build 22). Read once. Every material the
## library makes then takes the look (`_cel_std`, `cel_code`), so no other script has to ask.
static func cel() -> bool:
	if _cel < 0:
		var want := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--look="):
				want = a.trim_prefix("--look=")
		if want == "" and OS.has_feature("web"):
			var q: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('look') || ''", true)
			if q is String:
				want = q
		_cel = 1 if want in ["", "cel"] else 0
	return _cel == 1


## A grey of the palette with the luminance of `l` (ink below, bone above), carried between the four greys.
static func cel_grey(l: float) -> Color:
	var stops := [CEL_INK, CEL_DEEP, CEL_ASH, CEL_BONE]
	var prev: Color = stops[0]
	if l <= prev.get_luminance():
		return prev
	for i in range(1, stops.size()):
		var c: Color = stops[i]
		if l <= c.get_luminance():
			return prev.lerp(c, (l - prev.get_luminance()) / (c.get_luminance() - prev.get_luminance()))
		prev = c
	return CEL_BONE


## Any colour in the palette: a strong red is vermilion, a strong orange or yellow lantern amber, a strong bright
## blue-green spirit jade; a leaf or moss green stays a green; anything else the ramp's colour of its luminance. Alpha is kept.
static func cel_color(c: Color) -> Color:
	var o: Color
	if c.s > 0.5 and c.v > 0.3 and (c.h < 0.035 or c.h > 0.93):
		o = CEL_BLOOD if c.v > 0.45 else CEL_BLOOD.darkened(0.45)
	elif c.s > 0.5 and c.v > 0.6 and c.h < 0.16:
		o = CEL_EMBER
	elif c.s > 0.5 and c.v > 0.6 and c.h > 0.38 and c.h < 0.52:
		o = CEL_SPIRIT
	elif c.s > 0.18 and c.h > 0.2 and c.h < 0.47:
		o = Color.from_hsv(c.h, clampf(c.s, 0.25, 0.5), c.v)
	else:
		o = cel_grey(c.get_luminance())
	o.a = c.a
	return o


## A StandardMaterial3D in the look: toon diffuse with a hard terminator, no specular but a hard highlight on metal (the
## third tone), no rim, the palette; an emission that only lifts the shadow (dull, or the albedo's own hue) is dropped,
## because it would fill the shadow tone. Unshaded materials (effects, particles) take the palette only.
static func _cel_std(m: StandardMaterial3D) -> void:
	if not m.vertex_color_use_as_albedo:
		m.albedo_color = cel_color(m.albedo_color)
	if m.emission_enabled:
		var e := m.emission * m.emission_energy_multiplier
		if e.get_luminance() < 0.35 or (m.emission.s < 0.3 and e.get_luminance() < 0.8):
			m.emission_enabled = false
		else:
			# A light is one flat colour: its emission alone, at full strength and no more (no blown-out white).
			m.emission = cel_color(m.emission)
			m.emission_energy_multiplier = 1.0
			m.albedo_color = Color(0.0, 0.0, 0.0, m.albedo_color.a)
	if m.vertex_color_use_as_albedo:
		m.vertex_color_is_srgb = true  # the looks' vertex colours are palette colours, written as seen
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	var metal := m.metallic > 0.45
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON if metal else BaseMaterial3D.SPECULAR_DISABLED
	m.metallic = 0.0
	m.roughness = 0.12 if metal else 0.0
	m.rim_enabled = false
	m.clearcoat_enabled = false


static func cel_code(name: String) -> String:
	match name:
		"sky": return SKY_CEL
		"beacon": return BEACON_CEL
		"cinder": return CINDER_CEL
	return code(name)


# ---------------------------------------------------------------- shared materials

## The one StandardMaterial3D with these properties. Never change what this returns.
## With a `key`, the material is the one first made for that key, whatever `props` say on a later call.
static func std(props: Dictionary, key := "") -> StandardMaterial3D:
	if key != "" and _mats.has(key):
		served += 1
		return _mats[key]
	var k := "std|" + short(sig(props))
	var m: StandardMaterial3D = _mats.get(k)
	if m == null:
		m = fresh(props)
		_mats[k] = m
	else:
		served += 1
	if key != "":
		_mats[key] = m
	return m


## The one ShaderMaterial on `shader_name` with these uniform values. Never change what this returns.
## With a `key`, as `std`.
static func shaded(shader_name: String, params := {}, key := "") -> ShaderMaterial:
	if key != "" and _mats.has(key):
		served += 1
		return _mats[key]
	var k := "sh|%s|%s" % [shader_name, short(sig(params))]
	var m: ShaderMaterial = _mats.get(k)
	if m == null:
		m = fresh_shaded(shader_name, params)
		_mats[k] = m
	else:
		served += 1
	if key != "":
		_mats[key] = m
	return m


## For a material that takes more than a list of properties to make: `if not Mats.has(key): Mats.put(key, <make it>)`,
## then `Mats.peek(key)`.
static func has(key: String) -> bool:
	return _mats.has(key)


static func peek(key: String) -> Material:
	if _mats.has(key):
		served += 1
		return _mats[key]
	return null


static func put(key: String, m: Material) -> Material:
	_mats[key] = m
	return m


## A long key made short (16 hex digits of its MD5): a key is kept as text, at four bytes a character.
static func short(text: String) -> String:
	return text.md5_text().left(16)


## The parameters as text: names in order, values in full (a colour above 1.0 keeps its value; an object by identity).
static func sig(props: Dictionary) -> String:
	var names := props.keys()
	names.sort()
	var parts: PackedStringArray = []
	for n in names:
		var v: Variant = props[n]
		parts.append("%s=%s" % [n, ("#%d" % (v as Object).get_instance_id()) if v is Object else var_to_str(v)])
	return ";".join(parts)


# ---------------------------------------------------------------- unloading

## Forget every shared material whose key starts with `prefix` (all of them without one) and nothing else uses, then the
## shaders no material uses. A material held only by another forgotten material's `next_pass` goes on the next call, and
## one that is under two keys goes when both are swept (so sweep everything, or the `std|` and `sh|` keys too).
## Returns how many keys went.
static func sweep(prefix := "") -> int:
	# How many keys hold each material (one made by `std` with a key is under two).
	var held := {}
	for k in _mats:
		if _mats[k] != null:
			held[_mats[k]] = int(held.get(_mats[k], 0)) + 1
	var n := 0
	for k in _mats.keys():
		if not (k as String).begins_with(prefix):
			continue
		var m: Material = _mats[k]
		# 2: `held`'s reference and `m`
		if m == null or m.get_reference_count() <= int(held[m]) + 2:
			_mats.erase(k)
			n += 1
	held.clear()
	_sweep_shaders()
	return n


## Forget every shared material whose key starts with `prefix` (all of them without one), in use or not, then the
## shaders no material uses. Returns how many keys went.
static func release(prefix := "") -> int:
	var n := 0
	for k in _mats.keys():
		if (k as String).begins_with(prefix):
			_mats.erase(k)
			n += 1
	_sweep_shaders()
	return n


static func _sweep_shaders() -> void:
	for k in _shaders.keys():
		var s: Shader = _shaders[k]
		if s.get_reference_count() <= 2:
			_shaders.erase(k)


static func count(prefix := "") -> int:
	if prefix == "":
		return _mats.size()
	var n := 0
	for k in _mats:
		if (k as String).begins_with(prefix):
			n += 1
	return n


static func stats() -> Dictionary:
	var objs := {}
	for k in _mats:
		if _mats[k] != null:
			objs[_mats[k]] = true
	return {"keys": _mats.size(), "shared": objs.size(), "shaders": _shaders.size(), "made": made, "served": served}


# ---------------------------------------------------------------- shader sources: the looks (look.gd)

## The Ash Ledger's ink line: the mesh again, pushed out along its normals, back faces only.
const OUTLINE := """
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
"""


## Cinderlight's second-pass ember edge (`--look-rim` only; the default uses the engine's rim term).
const RIM := """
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
"""


## Hearth and Hoar: frost on whatever faces up, melted inside the lantern's reach.
const HOAR := """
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
"""


## The looks' sky: a closed cloud lit from below by the pyre.
const SKY := """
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
"""


## The phone tier's grey wash over the picture (overworld_drain.gd): a quad laid on the screen in the 3D pass, last of all.
## Not a canvas layer: one more of those costs 1 MB of video.
const WASH := """shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(0.0);
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() { ALBEDO = col.rgb; ALPHA = col.a; }
"""

## The frame's edge, darkened (a canvas item multiplied over the scene; it reads nothing from the screen).
const VEIL := """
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
"""


## The pyre's column: a card that turns about its upright axis to face the camera.
const BEACON := """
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
"""


## The Ash Ledger's back banner: a swallow-tailed pennon ruled like a ledger page.
const BANNER := """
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
"""


# ---------------------------------------------------------------- shader sources: the figures

## The code-built figures' cloth (tabards, cloaks, half capes): sways, cut to a ragged hem. placeholder_visual.gd.
const CLOTH := "\nshader_type spatial;\nrender_mode cull_disabled;\nuniform vec4 tint : source_color = vec4(0.3, 0.1, 0.1, 1.0);\nuniform float sway = 0.06;\nvoid vertex() {\n\tfloat w = UV.y * UV.y;\n\tVERTEX.z += (sin(TIME * 2.3 + UV.x * 5.0 + UV.y * 4.0) * sway + sway) * w;\n\tVERTEX.x += sin(TIME * 1.7 + UV.y * 6.0) * sway * 0.5 * w;\n}\nvoid fragment() {\n\tfloat fold = 0.82 + 0.18 * sin(UV.x * 34.0 + sin(UV.y * 5.0));\n\tfloat edge = smoothstep(1.0, 0.82, UV.y + 0.06 * sin(UV.x * 40.0));\n\tALBEDO = tint.rgb * fold;\n\tROUGHNESS = 0.95;\n\tif (edge < 0.5) { discard; }\n}\n"


## The rigged figures (rig_visual.gd, docs/CHAR_PROOF.md): one shader and one atlas for body, gear, weapon and cloak.
## (docs/ART_BIBLE.md section 4, docs/FIDELITY.md 2.1 item 4.) The atlas alpha is a class per swatch (tools/pack_characters.py CLASS_CODES): emissive 20, skin 60, cloth 120,
## leather 170, keep 190, bone 210, mail 235, plate 255. Plate and mail take `metal`, cloth takes `cloth`, bone takes `bone`,
## leather is pulled into the soot range, keep is the colour as painted, skin is `skin_c` (a fighter's is in the dark, a
## villager's is one of the art bible's four tones), an emissive swatch is `fire` times its grey
## (an eye-line, a coal, a seam). Roughness and metallic are constants per class: no maps. The ember edge is the engine's
## rim term, which only shows where a light falls. `detail` (Full quality only) is the tiling grain map
## (packed/detail: R steel plate, G chainmail, B gambeson, A cloth), read through the second UV set, a box projection
## of the rest pose, so it does not swim; `bump` turns the same grain into relief from its screen-space slope, which
## needs no tangents and no second texture. `sway` moves a cloak by its height. `sil` draws the figure black (the
## silhouette measure of tools/proof_shots.py sil).
const CINDER := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float detail_k = 0.0;
uniform float bump = 0.0;
uniform vec4 metal : source_color = vec4(0.27, 0.26, 0.29, 1.0);
uniform vec4 cloth : source_color = vec4(0.35, 0.12, 0.07, 1.0);
uniform vec4 bone : source_color = vec4(0.45, 0.43, 0.39, 1.0);
uniform vec4 fire : source_color = vec4(1.0, 0.42, 0.12, 1.0);
uniform float fire_k = 3.0;
uniform float lift = 0.42;
uniform vec4 skin_c : source_color = vec4(0.115, 0.09, 0.07, 1.0);
uniform float rim_amount = 1.0;
uniform float sway = 0.0;
uniform float sil = 0.0;
uniform vec4 flash : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 tell : source_color = vec4(0.0, 0.0, 0.0, 1.0);
void vertex() {
	if (sway > 0.0) {
		float w = clamp((0.3 - VERTEX.y) * 0.85, 0.0, 1.0);
		w *= w;
		VERTEX.z -= (0.5 + 0.5 * sin(TIME * 1.7 + VERTEX.x * 3.0)) * 0.12 * w * sway;
		VERTEX.x += sin(TIME * 1.3 + VERTEX.y * 4.0) * 0.035 * w * sway;
	}
}
void fragment() {
	vec4 t = texture(atlas, UV);
	float a = t.a;
	float emi = 1.0 - step(0.157, a);
	float skin = step(0.157, a) * (1.0 - step(0.35, a));
	float clo = step(0.35, a) * (1.0 - step(0.57, a));
	float lea = step(0.57, a) * (1.0 - step(0.71, a));
	float kee = step(0.71, a) * (1.0 - step(0.78, a));
	float bon = step(0.78, a) * (1.0 - step(0.87, a));
	float mai = step(0.87, a) * (1.0 - step(0.96, a));
	float pla = step(0.96, a);
	vec3 c = t.rgb;
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float met = pla + mai;
	vec3 alb = c * kee;
	alb += metal.rgb * clamp(lum / 0.36, 0.35, 1.25) * (pla + mai * 0.75);
	alb += cloth.rgb * clamp(lum / 0.3, 0.45, 1.3) * clo;
	alb += bone.rgb * clamp(lum / 0.7, 0.35, 1.2) * bon;
	alb += mix(vec3(lum), c, 0.3) * 0.45 * lea;
	alb += skin_c.rgb * (lum / 0.6) * skin;
	if (detail_k > 0.0) {
		vec4 g = texture(detail, UV2 * 2.0);
		float gv = g.r * pla + g.g * mai + g.b * (clo + lea) + g.a * bon + 0.5 * (kee + skin + emi);
		alb *= mix(1.0, 0.5 + gv, detail_k);
		if (bump > 0.0) {
			// Relief from the grain's slope across the screen (no tangents: Mikkelsen's surface-gradient bump).
			vec3 dpx = dFdx(VERTEX);
			vec3 dpy = dFdy(VERTEX);
			vec3 r1 = cross(dpy, NORMAL);
			vec3 r2 = cross(NORMAL, dpx);
			float det = dot(dpx, r1);
			vec3 grad = sign(det) * (dFdx(gv) * r1 + dFdy(gv) * r2);
			NORMAL = normalize(abs(det) * NORMAL - bump * grad);
		}
	}
	// A bare face is plain (docs/ART_BIBLE.md section 1): KayKit's brows, mouth and cheeks are shapes in the mesh, so
	// they showed faintly in the shading. Skin is lit as one plane that faces the viewer, and takes no edge light.
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 0.0, 1.0), skin * 0.92));
	ALBEDO = alb;
	METALLIC = 0.1 + 0.12 * met;
	ROUGHNESS = 0.85 - 0.13 * pla - 0.05 * mai + 0.1 * clo;
	EMISSION = alb * lift * (1.0 - 0.85 * skin) + fire.rgb * lum * fire_k * emi + flash.rgb + tell.rgb * 2.5;
	RIM = rim_amount * (1.0 - emi) * (1.0 - skin);
	RIM_TINT = 0.75;
	if (sil > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.0);
		RIM = 0.0;
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		METALLIC = 0.0;
	}
}
"


# ---------------------------------------------------------------- shader sources: the texture kit (tex_kit.gd)
# One program per (kind, treatment); the treatment is TexKit's FLAT, GRAIN or SOURCE. What each expects of its mesh is
# written above the function of tex_kit.gd that makes the material.

const GRAIN := 1  # TexKit.GRAIN

## Shared GLSL: the ramp (GRAIN), the grade (SOURCE), the macro noise (both).
const COMMON := """
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
vec3 ramp(vec3 tint, float g, float d, vec3 fog) {
	float dd = d + (max(tint.r, max(tint.g, tint.b)) < 0.25 ? 0.10 : 0.0);
	vec3 light = tint * (1.0 + dd);
	vec3 dark = mix(tint * (1.0 - dd), fog, 0.10);
	return mix(dark, light, g);
}
// p = (desaturation, k toward the palette, contrast). cn: the texel's chroma (colour divided by its luminance),
// desaturated; gain: brightness against the texture's own mean, softened by `contrast` and clamped. k = 0 keeps the
// source's hue at the palette's brightness; k = 1 is the palette hue (tint) with only the texture's local variation.
vec3 grade(vec3 c, vec3 mean_c, vec3 tint, vec3 p) {
	float l = max(dot(c, LUMA), 1e-4);
	float lm = dot(mean_c, LUMA);
	vec3 cn = mix(c / l, vec3(1.0), p.x);
	vec3 mn = mix(mean_c / lm, vec3(1.0), p.x);
	vec3 hue = clamp(cn / mn, vec3(0.6), vec3(1.6));
	float gain = clamp(1.0 + (l / lm - 1.0) * p.z, 0.3, 1.8);
	return gain * mix(cn * dot(tint, LUMA), tint * hue, p.y);
}
float macro(vec2 p) {
	return 1.0 + 0.08 * (0.5 * sin(p.x * 0.1698 + sin(p.y * 0.1131) * 1.7) + 0.5 * sin(p.y * 0.1698 + sin(p.x * 0.0905) * 1.3));
}
float both(float a, float b) {
	return clamp(0.5 + ((a - 0.5) + (b - 0.5)) * 0.7071, 0.0, 1.0);
}
"""

const SAMP_REPEAT := ": filter_linear_mipmap_anisotropic, repeat_enable"
## No `source_color` hint on the colour textures: the stored values are used undecoded on every device, like the palette
## colours, so the means in TEX_MEAN hold wherever the sampler would otherwise decide per device.
const SAMP_REPEAT_SRGB := ": filter_linear_mipmap_anisotropic, repeat_enable"


static func _terrain_code(t: int) -> String:
	var head := "shader_type spatial;\nrender_mode specular_disabled;\n" + COMMON + """
varying vec3 wp;
uniform vec3 path_col;
uniform vec3 path_ash;
uniform vec3 mud_col;
uniform vec3 fog_col;
uniform float tile = 4.0;
uniform float tile2 = 9.2;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
"""
	if t == GRAIN:
		return head + """
uniform sampler2D tex_a""" + SAMP_REPEAT + """;
uniform sampler2D tex_b""" + SAMP_REPEAT + """;
uniform float d_base = 0.18;
uniform float d_forest = 0.20;
uniform float d_path = 0.28;
uniform float d_path_edge = 0.18;
uniform float d_mud = 0.20;
uniform float d_ash = 0.12;
uniform float cap_ash = 0.62;
// Vertex data (TexKit.build_ground): COLOR = the region's ground tint, UV = (trail weight, mud weight),
// UV2 = (forest-floor weight, Ashlands weight). The trail is its own colour (path_col, or path_ash in the Ashlands) with grain: its depth is
// d_path at the trail's middle and falls to d_path_edge at its edges; the Ashlands use their own trail colour, a shallower
// ground grain (d_ash) and no grain highlights above cap_ash (the pale scratch lines of the forest-floor map read as frost).
void fragment() {
	vec2 p = wp.xz;
	vec2 u1 = p / tile;
	vec2 u2 = (mat2(vec2(0.866, -0.5), vec2(0.5, 0.866)) * p) / tile2 + vec2(0.37, 0.61);
	vec4 a1 = texture(tex_a, u1); vec4 a2 = texture(tex_a, u2);
	vec4 b1 = texture(tex_b, u1); vec4 b2 = texture(tex_b, u2);
	float nm = smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(p.x * 0.071 + sin(p.y * 0.053) * 2.0) * sin(p.y * 0.047 + 1.0));
	float g_grass = both(mix(a1.r, a1.g, nm), mix(a2.r, a2.g, nm));
	float ash = UV2.y;
	float g_forest = both(b1.r, b2.r);
	g_forest = mix(g_forest, min(g_forest, cap_ash), ash);
	float g_path = both(a1.b, a2.b);
	float g_mud = both(a1.a, a2.a);
	vec3 tint = COLOR.rgb;
	vec3 col = mix(ramp(tint, g_grass, d_base, fog_col), ramp(tint, g_forest, mix(d_forest, d_ash, ash), fog_col), UV2.x);
	float dp = mix(d_path_edge, d_path, UV.x);
	vec3 pcol = ramp(mix(path_col, path_ash, ash), g_path, dp, fog_col);
	col = mix(col, pcol, UV.x);
	col = mix(col, ramp(mud_col, g_mud, d_mud, fog_col), UV.y);
	ALBEDO = col * macro(p);
	ROUGHNESS = 1.0;
}
"""
	return head + """
uniform sampler2D t_grass""" + SAMP_REPEAT_SRGB + """;
uniform sampler2D t_forest""" + SAMP_REPEAT_SRGB + """;
uniform sampler2D t_path""" + SAMP_REPEAT_SRGB + """;
uniform sampler2D t_mud""" + SAMP_REPEAT_SRGB + """;
uniform vec3 m_grass; uniform vec3 m_forest; uniform vec3 m_path; uniform vec3 m_mud;
uniform vec3 g_grass; uniform vec3 g_forest; uniform vec3 g_path; uniform vec3 g_mud;
void fragment() {
	vec2 p = wp.xz;
	vec2 q = p + 1.3 * vec2(sin(p.y * 0.31), sin(p.x * 0.27));
	vec2 u = q / tile;
	vec3 tint = COLOR.rgb;
	vec3 col = mix(grade(texture(t_grass, u).rgb, m_grass, tint, g_grass), grade(texture(t_forest, u).rgb, m_forest, tint, g_forest), UV2.x);
	col = mix(col, grade(texture(t_path, u).rgb, m_path, path_col, g_path), UV.x);
	col = mix(col, grade(texture(t_mud, u).rgb, m_mud, mud_col, g_mud), UV.y);
	ALBEDO = col * macro(p);
	ROUGHNESS = 1.0;
}
"""


static func _water_code(t: int) -> String:
	var head := "shader_type spatial;\nrender_mode specular_disabled, cull_back;\n" + COMMON + """
varying vec3 wp;
uniform vec3 deep_col;
uniform vec3 shallow_col;
uniform vec3 fog_col;
uniform float tile = 4.0;
uniform float tile2 = 6.5;
uniform float a_deep = 0.80;
uniform float a_shallow = 0.72;
uniform float time_override = -1.0;
uniform float ripple_k = 0.15;
uniform sampler2D ripple""" + SAMP_REPEAT + """;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
"""
	var body := """
	float T = time_override < 0.0 ? TIME : time_override;
	vec2 p = wp.xz;
	// Two ripple samples turned to different non-right angles against each other and to the texture's own diagonal
	// (its lines run at 45 degrees; two samples 20 degrees apart made a regular crosshatch, which stretched to horizontal
	// stripes on far water). The normals are turned back with their samples. Ripples fade out by 15 m from the camera.
	const float A1 = -0.35;
	const float A2 = 0.12;
	mat2 r1 = mat2(vec2(cos(A1), -sin(A1)), vec2(sin(A1), cos(A1)));
	mat2 r2 = mat2(vec2(cos(A2), -sin(A2)), vec2(sin(A2), cos(A2)));
	vec2 d1 = vec2(0.94, 0.34) * 0.04 * T;
	vec2 d2 = vec2(0.77, 0.64) * 0.025 * T;
	vec2 pr = r2 * (p * vec2(1.0, 1.0));
	vec2 pq = r1 * p;
	float dist = length(VERTEX);
	float rf = 1.0 - smoothstep(6.0, 15.0, dist);
	vec2 n1 = (texture(ripple, (pq + d1) / 3.0).rg - 0.5) * 2.0 * r1;
	vec2 n2 = (texture(ripple, (pr + d2) / 4.7).ba - 0.5) * 2.0 * r2;
	vec2 nxy = (n1 + n2) * ripple_k * rf;
	vec3 nw = normalize(vec3(-nxy.x, 1.0, -nxy.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	// Shallow tint only at the shore: the baked factor reaches 1 at the shore line and 0 about a metre out.
	float s = smoothstep(0.35, 0.95, clamp(UV.x, 0.0, 1.0));
	float farf = smoothstep(10.0, 40.0, dist);
	ALPHA = mix(mix(a_deep, a_shallow, s), 0.92, farf);
	ROUGHNESS = mix(0.10, 0.35, farf);
	METALLIC = 0.0;
	SPECULAR = 0.25 * (1.0 - 0.8 * farf);
"""
	if t == GRAIN:
		return head + """
uniform sampler2D tex_b""" + SAMP_REPEAT + """;
uniform float d = 0.15;
void fragment() {
""" + body + """
	vec2 w1 = (pq + d1) / tile;
	vec2 w2 = (pr + d2) / tile2;
	vec4 b1 = texture(tex_b, w1); vec4 b2 = texture(tex_b, w2);
	float gf = 1.0 - smoothstep(25.0, 60.0, dist);   // far water: the mean, not a pattern
	float g_deep = mix(0.5, both(b1.b, b2.b), gf);
	float g_sh = mix(0.5, both(b1.g, b2.g), gf);
	ALBEDO = mix(ramp(deep_col, g_deep, d, fog_col), ramp(shallow_col, g_sh, d, fog_col), s) * (1.0 - 0.12 - 0.40 * farf);
}
"""
	return head + """
uniform sampler2D t_deep""" + SAMP_REPEAT_SRGB + """;
uniform sampler2D t_shallow""" + SAMP_REPEAT_SRGB + """;
uniform vec3 m_deep; uniform vec3 m_shallow; uniform vec3 g_deep; uniform vec3 g_shallow;
void fragment() {
""" + body + """
	vec2 w1 = (p + d1) / tile;
	vec2 w2 = (pr + d2) / tile2;
	vec3 cd = 0.5 * (texture(t_deep, w1).rgb + texture(t_deep, w2).rgb);
	vec3 cs = texture(t_shallow, w1).rgb;
	ALBEDO = mix(grade(cd, m_deep, deep_col, g_deep), grade(cs, m_shallow, shallow_col, g_shallow), s);
}
"""


static func _tri_code(t: int, hard: bool) -> String:
	var head := "shader_type spatial;\nrender_mode specular_disabled;\n" + COMMON + """
varying vec3 lp;
varying vec3 ln;
varying vec3 wp;
uniform vec3 tint;
uniform vec3 fog_col;
uniform float tile = 4.0;
uniform float k_rough = 0.9;
void vertex() { lp = VERTEX; ln = NORMAL; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
"""
	var w := "vec3 w = abs(ln);\n"
	var sample_gr := ""
	var sample_src := ""
	if hard:
		w += "\tbool bx = w.x > w.y && w.x > w.z;\n\tbool by = !bx && w.y > w.z;\n\tvec2 uvh = (bx ? lp.zy : (by ? lp.xz : lp.xy)) / tile;\n"
		sample_gr = "float g = dot(texture(tex, uvh), mask);\n"
		sample_src = "vec3 c = texture(tex, uvh).rgb;\n"
	else:
		w += "\tw = pow(w, vec3(4.0)); w /= (w.x + w.y + w.z);\n"
		sample_gr = "float g = dot(texture(tex, lp.zy / tile), mask) * w.x + dot(texture(tex, lp.xz / tile), mask) * w.y + dot(texture(tex, lp.xy / tile), mask) * w.z;\n"
		sample_src = "vec3 c = texture(tex, lp.zy / tile).rgb * w.x + texture(tex, lp.xz / tile).rgb * w.y + texture(tex, lp.xy / tile).rgb * w.z;\n"
	if t == GRAIN:
		return head + "uniform sampler2D tex" + SAMP_REPEAT + ";\nuniform vec4 mask;\nuniform float d = 0.25;\nvoid fragment() {\n\t" + w + "\t" + sample_gr + """
	ALBEDO = ramp(tint, g, d, fog_col) * macro(wp.xz);
	ROUGHNESS = k_rough;
}
"""
	return head + "uniform sampler2D tex" + SAMP_REPEAT_SRGB + ";\nuniform vec3 mean_c;\nuniform vec3 grd;\nvoid fragment() {\n\t" + w + "\t" + sample_src + """
	ALBEDO = grade(c, mean_c, tint, grd) * macro(wp.xz);
	ROUGHNESS = k_rough;
}
"""


static func _card_code(t: int) -> String:
	var head := "shader_type spatial;\nrender_mode specular_disabled, cull_disabled;\n" + COMMON + """
uniform vec3 tint;
uniform vec3 fog_col;
"""
	if t == GRAIN:
		return head + "uniform sampler2D tex" + SAMP_REPEAT + """;
uniform vec4 lmask;
uniform vec4 amask;
uniform float d = 0.25;
void fragment() {
	vec4 v = texture(tex, UV);
	ALPHA = dot(v, amask);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = ramp(tint, dot(v, lmask), d, fog_col);
	ROUGHNESS = 1.0;
}
"""
	return head + "uniform sampler2D tex" + SAMP_REPEAT_SRGB + """;
uniform vec3 mean_c;
uniform vec3 grd;
void fragment() {
	vec4 v = texture(tex, UV);
	ALPHA = v.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = grade(v.rgb, mean_c, tint, grd);
	ROUGHNESS = 1.0;
}
"""


static func _tree_code() -> String:
	return "shader_type spatial;\nrender_mode specular_disabled;\n" + COMMON + """
varying vec3 lp;
varying vec3 ln;
varying vec3 wp;
uniform vec3 fog_col;
uniform sampler2D tex""" + SAMP_REPEAT + """;
uniform vec4 mask_a;
uniform vec4 mask_b;
uniform float node = 0.0;
uniform float tile_a = 2.0;
uniform float tile_b = 0.9;
uniform float d_a = 0.25;
uniform float d_b = 0.25;
void vertex() { lp = VERTEX; ln = NORMAL; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 tint = COLOR.rgb;
	bool crown = node > 0.5 && tint.g > tint.r;
	vec4 m = crown ? mask_b : mask_a;
	float t = crown ? tile_b : tile_a;
	float dd = crown ? d_b : d_a;
	vec3 w = pow(abs(ln), vec3(4.0)); w /= (w.x + w.y + w.z);
	float g = dot(texture(tex, lp.zy / t), m) * w.x + dot(texture(tex, lp.xz / t), m) * w.y + dot(texture(tex, lp.xy / t), m) * w.z;
	ALBEDO = ramp(tint, g, dd, fog_col) * macro(wp.xz);
	ROUGHNESS = 0.9;
}
"""


static func _armour_code(t: int) -> String:
	var head := "shader_type spatial;\n" + "render_mode specular_disabled;\n" + COMMON + """
varying vec3 lp;
varying vec3 ln;
uniform vec3 base_col;
uniform vec3 emit_col;
uniform vec3 fog_col;
uniform float tile = 0.5;
uniform float metal = 0.35;
uniform float rough = 0.45;
uniform float rim_amt = 0.9;
uniform float rim_tint = 0.3;
void vertex() { lp = VERTEX; ln = NORMAL; }
"""
	var tri := """
	vec3 w = pow(abs(ln), vec3(4.0)); w /= (w.x + w.y + w.z);
"""
	if t == GRAIN:
		return head + "uniform sampler2D tex" + SAMP_REPEAT + """;
uniform vec4 mask;
uniform float d = 0.3;
void fragment() {""" + tri + """
	float g = dot(texture(tex, lp.zy / tile), mask) * w.x + dot(texture(tex, lp.xz / tile), mask) * w.y + dot(texture(tex, lp.xy / tile), mask) * w.z;
	ALBEDO = ramp(base_col, g, d, fog_col);
	METALLIC = metal;
	ROUGHNESS = clamp(rough + (g - 0.5) * 0.24, 0.05, 1.0);
	RIM = rim_amt;
	RIM_TINT = rim_tint;
	EMISSION = emit_col;
}
"""
	return head + "uniform sampler2D tex" + SAMP_REPEAT_SRGB + """;
uniform vec3 mean_c;
uniform vec3 grd;
void fragment() {""" + tri + """
	vec3 c = texture(tex, lp.zy / tile).rgb * w.x + texture(tex, lp.xz / tile).rgb * w.y + texture(tex, lp.xy / tile).rgb * w.z;
	float l = dot(c, LUMA);
	ALBEDO = grade(c, mean_c, base_col, grd);
	METALLIC = metal;
	ROUGHNESS = clamp(rough + (l / max(dot(mean_c, LUMA), 0.01) - 1.0) * 0.12, 0.05, 1.0);
	RIM = rim_amt;
	RIM_TINT = rim_tint;
	EMISSION = emit_col;
}
"""


static func _banner_code(t: int) -> String:
	var head := "shader_type spatial;\nrender_mode cull_disabled, specular_disabled;\n" + COMMON + """
uniform vec3 dark_col;
uniform vec3 light_col;
uniform float sway = 0.05;
uniform float time_override = -1.0;
// The banner is 0.8 x 2.2 m: show the 512 px cloth once, cropped to that aspect (never tiled), not stretched.
const vec2 CROP = vec2(1.0, 0.364);
const vec2 OFF = vec2(0.0, 0.30);
void vertex() {
	float T = time_override < 0.0 ? TIME : time_override;
	float w = UV.y * UV.y;
	VERTEX.z += (sin(T * 1.9 + UV.x * 4.0 + UV.y * 3.0) * sway) * w;
	VERTEX.x += sin(T * 1.4 + UV.y * 5.0) * sway * 0.4 * w;
}
"""
	if t == GRAIN:
		return head + "uniform sampler2D tex" + SAMP_REPEAT.replace(", repeat_enable", ", repeat_disable") + """;
void fragment() {
	float g = texture(tex, OFF + UV * CROP).a;
	ALBEDO = mix(dark_col, light_col, g);
	ROUGHNESS = 0.9;
}
"""
	return head + "uniform sampler2D tex" + SAMP_REPEAT_SRGB.replace(", repeat_enable", ", repeat_disable") + """;
uniform vec3 mean_c;
uniform vec3 grd;
void fragment() {
	vec3 c = texture(tex, OFF + UV * CROP).rgb;
	ALBEDO = grade(c, mean_c, dark_col, grd);
	ROUGHNESS = 0.9;
}
"""


static func _treecard_code() -> String:
	return "shader_type spatial;\nrender_mode specular_disabled, cull_disabled;\n" + COMMON + """
uniform vec3 fog_col;
uniform sampler2D tex""" + SAMP_REPEAT + """;
void fragment() {
	vec4 v = texture(tex, UV);
	ALPHA = v.b;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = ramp(COLOR.rgb * 0.9, v.r, 0.25, fog_col);
	ROUGHNESS = 1.0;
}
"""


# ---------------------------------------------------------------- shader sources: the ink-and-cel look (docs/ART_BIBLE_CEL.md)

## The palette's four greys as a ramp by luminance (GLSL; `Mats.cel_grey`).
const CEL_RAMP := """
vec3 cel_grey(float l) {
	const vec3 INK = vec3(0.0510, 0.0588, 0.1020);
	const vec3 DEEP = vec3(0.1725, 0.2078, 0.3412);
	const vec3 ASH = vec3(0.4118, 0.4627, 0.5608);
	const vec3 BONE = vec3(0.9373, 0.9059, 0.8235);
	if (l < 0.2100) { return mix(INK, DEEP, clamp((l - 0.0603) / 0.1497, 0.0, 1.0)); }
	if (l < 0.4590) { return mix(DEEP, ASH, (l - 0.2100) / 0.2490); }
	return mix(ASH, BONE, clamp((l - 0.4590) / 0.4476, 0.0, 1.0));
}
"""


## The ink contour (inverted hull): the mesh again, pushed out, back faces only. `width` is metres at 6.7 m from the
## camera and grows with distance up to `far_k` times, so the line keeps about its weight on screen. `radial` 0 pushes
## along the normals (smooth figures); 1 pushes away from the mesh's origin, which keeps the hull closed round a box or
## a lathe with hard edges, whose split normals would open gaps at every corner. `sway` follows a cloak's sway as the
## cinder program moves it.
## The Midjourney-art figures (`?figures=mj`, mj_figure.gd): the image-to-3D texture read blurred (a coarse mip, so the
## projection's speckle becomes broad patches), snapped to four flat bands of the cel palette, with its strong reds kept
## as blood red; toon light. `flash` as the figures' hit flash.
## A drawn weapon's steel (28 Dec, docs/GEAR_EFFECTS.md "How a blade shows it"): MJCEL's two tones and key, plus what
## makes it read as a blade: slabs of light that lie slanted along it, a bright line where it turns from the eye (its
## cutting edge and spine), and the fire of its element in that line. `keen` (0 to 1) is the edge the smith honed: the
## line whitens and widens with it, and from half way a glint runs up the blade. `along`, `base`, `len`: the blade's
## axis, grip and length in the mesh's own space.
const MJBLADE := """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform vec3 steel : source_color = vec3(0.55);
uniform vec4 fire : source_color = vec4(0.0);
uniform float keen = 0.0;
uniform vec3 along = vec3(0.0, 1.0, 0.0);
uniform vec3 base = vec3(0.0);
uniform float len = 1.0;
uniform float tartan = 0.0;
uniform vec4 flash : source_color = vec4(0.0);
uniform vec3 grade : source_color = vec3(1.0);
varying vec3 vn;
varying vec3 vv;
varying float h;
varying float across;
void vertex() {
	vn = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vv = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	h = dot(VERTEX - base, along) / len;
	vec3 side = normalize(cross(along, abs(along.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	across = (dot(VERTEX - base, side) + dot(VERTEX - base, cross(along, side))) / len;
}
void fragment() {
	vec3 n = normalize(FRONT_FACING ? vn : -vn);
	float k = dot(n, vec3(-0.45, 0.55, 0.70));
	float w = clamp(fwidth(k), 0.0001, 0.2);
	vec2 sett = fract(vec2(h, across) * 9.0);
	vec2 broad = step(0.5, sett);
	vec2 fine = step(0.2, sett) * step(sett, vec2(0.3));
	vec3 plaid = mix(mix(vec3(0.64, 0.04, 0.02), vec3(0.03, 0.06, 0.16), 0.5 * (broad.x + broad.y)), vec3(0.9, 0.6, 0.12), max(fine.x, fine.y) * 0.85);
	vec3 metal = mix(steel, plaid, tartan);
	vec3 col = mix(metal * vec3(0.30, 0.34, 0.46), metal, smoothstep(0.1 - w, 0.1 + w, k));
	float slab = step(0.62, fract(h * 1.7 - k * 0.9)) * step(0.25, k) * (1.0 - tartan);
	col = mix(col, mix(steel, vec3(1.0), 0.7), slab);
	float rim = 1.0 - abs(dot(n, normalize(vv)));
	float rw = clamp(fwidth(rim), 0.0001, 0.2);
	float cut = 0.62 - 0.22 * keen;
	float line = smoothstep(cut - rw, cut + rw, rim) * step(0.02, h);
	vec3 lit = mix(vec3(1.0, 0.98, 0.92), fire.rgb, fire.a * (0.75 - 0.4 * keen));
	col = mix(col, lit, line * (0.45 + 0.55 * max(keen, fire.a * 0.6)));
	float run = abs(h - fract(TIME * 0.3) * 2.4 + 0.5);
	col += lit * smoothstep(0.07, 0.0, run) * step(0.5, keen) * keen;
	col += fire.rgb * fire.a * 0.16 * (0.6 + 0.4 * sin(TIME * 2.4 + h * 5.0));
	ALBEDO = mix(min(col, vec3(1.0)) * grade, flash.rgb, flash.a);
}
"""

const MJCEL := """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float blur = 1.0;
uniform bool painted = false;
uniform vec4 flash : source_color = vec4(0.0);
uniform float glow = 0.0;
uniform vec3 grade : source_color = vec3(1.0);
varying vec3 vn;
void vertex() {
	vn = MODELVIEW_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	// The colour sheet of a drawn figure (19 Dec): each surface keeps its own colour and has two flat tones of it, the
	// lit one and a cool dark one, cut by one fixed key up and to the left of the view; what faces right away from the
	// key goes to near black, the spot blacks of an inked page. Unshaded: the scene's light does not grey it.
	vec3 c = painted ? COLOR.rgb : textureLod(tex, UV, blur).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 lit = clamp(mix(vec3(l), c, 1.25), 0.0, 1.0);
	vec3 shade = lit * mix(vec3(0.36, 0.40, 0.50), vec3(0.48, 0.51, 0.62), l);
	vec3 n = normalize(FRONT_FACING ? vn : -vn);
	float k = dot(n, vec3(-0.45, 0.55, 0.70));
	float w = clamp(fwidth(k), 0.0001, 0.2);  // the tones' edge stays hard, one pixel soft
	vec3 col = mix(shade, lit, smoothstep(0.18 - w, 0.18 + w, k));
	col = mix(shade * 0.4, col, smoothstep(-0.5 - w, -0.5 + w, k));
	if (l < 0.05) {
		col = vec3(0.045, 0.04, 0.045);
	}
	if (glow > 0.0) {  // an ember surface (eyes in a hood, trim): its own colour, never shaded
		col = min(c * (1.0 + 0.35 * glow), vec3(1.0));
	} else {
		col *= grade;
	}
	ALBEDO = mix(col, flash.rgb, flash.a);
}
"""

## A foe before its clothes are on (mj_figure.gd `_shade_up`): an ink wash with a brushed line round it, mist from the knees
## down. `gone` runs 0 to 1 as the clothes come out of it, a stroke at a time with a paper edge.
const INKSHADE := """
shader_type spatial;
render_mode unshaded;
uniform float gone = 0.0;
varying vec3 at;
varying vec3 vn;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
	vn = MODELVIEW_NORMAL_MATRIX * NORMAL;
	VERTEX += NORMAL * 0.004;
}
void fragment() {
	float y = at.y * 9.0 - TIME * 2.5;
	float n = 0.5 + 0.28 * sin(y + at.x * 13.0 + 1.3 * sin(at.z * 11.0)) + 0.22 * sin(y * 1.7 - at.x * 23.0 + at.z * 17.0);
	float cut = max(0.85 - at.y, gone * 1.1);
	if (n < cut) { discard; }
	float k = normalize(vn).z + (n - 0.5) * 0.35;
	ALBEDO = n < cut + 0.05 ? vec3(0.86, 0.8, 0.64) : vec3(0.16, 0.2, 0.3) * (k < 0.5 ? 0.04 : (k > 0.95 ? 1.7 : 0.8));
}
"""

## The desktop build's High (quality.gd DESK_FULL, docs/DESKTOP.md) in the cel look: the ink line over the whole picture.
## One quad over the screen (Look._ink_pass), drawn first among the see-through things, reads the depth of what is behind
## it and inks every pixel where the depth breaks: a ridge against the sky, a shore, a hut against the hill, a wall's corner.
## It works on 1/z, which runs straight across any flat surface on screen, so the ground at a grazing angle draws no line.
## `edge`: the break that makes a line, as a share of the distance; `px`: half the line's width in pixels of a 720-line
## screen; the line thins out between `fade0` and `fade1` metres, where the fog has the land.
const INKSCREEN := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color = vec3(0.0510, 0.0588, 0.1020);
uniform float edge = 0.045;
uniform float px = 1.0;
uniform float fade0 = 60.0;
uniform float fade1 = 200.0;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}
float inv_z(vec2 uv, mat4 ipm) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = ipm * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
#else
	vec4 v = ipm * vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	return -v.w / v.z;
}
void fragment() {
	vec2 o = px * max(1.0, VIEWPORT_SIZE.y / 720.0) / VIEWPORT_SIZE;
	float c = inv_z(SCREEN_UV, INV_PROJECTION_MATRIX);
	float l = inv_z(SCREEN_UV - vec2(o.x, 0.0), INV_PROJECTION_MATRIX);
	float r = inv_z(SCREEN_UV + vec2(o.x, 0.0), INV_PROJECTION_MATRIX);
	float u = inv_z(SCREEN_UV - vec2(0.0, o.y), INV_PROJECTION_MATRIX);
	float d = inv_z(SCREEN_UV + vec2(0.0, o.y), INV_PROJECTION_MATRIX);
	float near = max(max(max(l, r), max(u, d)), c);
	float e = max(abs(l + r - 2.0 * c), abs(u + d - 2.0 * c)) / near;
	float a = smoothstep(edge, edge * 1.5, e) * (1.0 - smoothstep(fade0, fade1, 1.0 / near));
	if (a < 0.004) {
		discard;
	}
	ALBEDO = ink;
	ALPHA = a;
}
"""

## The ground on High in the cel look: the land's vertex colours (palette colours, written as seen) snapped to flat
## bands a `step_l` of brightness apart, so the roads, shores and the ash's mottling are shapes with an edge and not
## gradients; the toon light of every other surface of the look (`_cel_std`). The colours run straight across each
## triangle, which would give every band a straight edge: `wob` (a share of a step) bends the edges by where the
## pixel is on the land. The colour goes out as it came in, as the ground's StandardMaterial3D draws it.
const CELGROUND := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform float step_l = 0.06;
uniform float wob = 0.45;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 c = COLOR.rgb;
	float l = max(dot(c, vec3(0.299, 0.587, 0.114)), 0.001);
	float n = sin(wp.x * 0.83 + sin(wp.z * 0.47) * 1.7) * sin(wp.z * 0.71 + sin(wp.x * 0.39) * 1.9);
	float q = l / step_l + n * wob;
	float w = clamp(fwidth(q), 0.0001, 0.5);
	float s = (floor(q) + smoothstep(0.5 - w, 0.5 + w, fract(q))) * step_l;
	ALBEDO = c * (s / l);
	ROUGHNESS = 0.0;
}
"""

const CELHULL := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec3 ink : source_color = vec3(0.0510, 0.0588, 0.1020);
uniform float width = 0.03;
uniform float far_k = 4.0;
uniform float sway = 0.0;
uniform float radial = 0.0;
uniform float near = 0.0;  // not drawn closer than this
void vertex() {
	if (sway > 0.0) {
		float w = clamp((0.3 - VERTEX.y) * 0.85, 0.0, 1.0);
		w *= w;
		VERTEX.z -= (0.5 + 0.5 * sin(TIME * 1.7 + VERTEX.x * 3.0)) * 0.12 * w * sway;
		VERTEX.x += sin(TIME * 1.3 + VERTEX.y * 4.0) * 0.035 * w * sway;
	}
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	vec3 dir = dot(CUSTOM0.xyz, CUSTOM0.xyz) > 0.25 ? CUSTOM0.xyz : NORMAL;  // CUSTOM0: one smoothed normal per place (rig_visual.gd _ink_normals)
	// The push is worked out in world space and taken back, so its length is `width` in world metres whatever the mesh's
	// scale: a box scaled unevenly (a wall cap 3.8 x 0.6 x 3.8, a roof) keeps a whole line. (The old push in the mesh's
	// own space stretched with the scale into slabs. With `radial` the direction is still away from the origin, so the
	// line on a long box is not equally thick on every face.)
	mat3 m = mat3(MODEL_MATRIX);
	float k = width * clamp(d * 0.15, 1.0, far_k);
	if (abs(determinant(m)) < 1e-12) {
		// A scale of zero on an axis has no inverse: push in the mesh's own space, as before.
		VERTEX += dir * k / max(length(m[1]), 0.001);
	} else {
		mat3 mi = inverse(m);
		vec3 wdir = normalize(transpose(mi) * dir);
		if (radial > 0.0 && dot(VERTEX, VERTEX) > 1e-6) {
			wdir = normalize(mix(normalize(transpose(mi) * NORMAL), normalize(m * VERTEX), radial));
		}
		VERTEX += mi * wdir * k;
	}
}
void fragment() {
	if (length(VERTEX) < near) {
		discard;
	}
	ALBEDO = ink;
}
"""


## A figure's ink line (Look.hull): the figure again, pushed out by `width` as above, along ink_line.gd's directions, and
## set back from the camera by a little more than that. Both faces are drawn: what shows is the figure's fattened shape
## behind the figure, so the line has no holes, and it draws inside a figure only where one part stands clear of another
## (an arm across the chest). The directions are in CUSTOM0, or are the normals. It writes no depth, or every line would
## be drawn once more for the shadows.
const FIGHULL := """
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 ink : source_color = vec3(0.0510, 0.0588, 0.1020);
uniform float width = 0.03;
uniform float far_k = 4.0;
uniform float sway = 0.0;
void vertex() {
	if (sway > 0.0) {
		float w = clamp((0.3 - VERTEX.y) * 0.85, 0.0, 1.0);
		w *= w;
		VERTEX.z -= (0.5 + 0.5 * sin(TIME * 1.7 + VERTEX.x * 3.0)) * 0.12 * w * sway;
		VERTEX.x += sin(TIME * 1.3 + VERTEX.y * 4.0) * 0.035 * w * sway;
	}
	float solid = step(0.25, dot(CUSTOM0.xyz, CUSTOM0.xyz));
	vec3 dir = solid > 0.5 ? CUSTOM0.xyz : NORMAL;
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dir = normalize(mat3(MODELVIEW_MATRIX) * dir);
	float d = length(VERTEX);
	vec3 ray = VERTEX / max(d, 0.001);
	float k = width * clamp(d * 0.15, 1.0, far_k);
	// Outward across the picture only, never towards the eye, then a little back: the fatter copy stays behind the figure.
	// Gear goes further back: a blade seen edge on would else be inked over.
	VERTEX += ((dir - ray * dot(dir, ray)) + ray * mix(1.8, 6.0, solid)) * k;
}
void fragment() {
	ALBEDO = ink;
}
"""


## The cel sky: a two-band overcast (the horizon's ash, the top's deeper ash), hard-edged cloud shapes and the pyre's
## glow on the cloud as two hard rings. Same uniforms as SKY.
const SKY_CEL := """
shader_type sky;
uniform vec3 top : source_color = vec3(0.1);
uniform vec3 horizon : source_color = vec3(0.3);
// Under the horizon, where a high place sees past the built ground: far land in the region's ground colour, going off
// into the air in two hard steps (24 Dec 2026: it was one flat slab of `horizon`, "the land ends in a grey slab").
uniform vec3 below : source_color = vec3(0.3);
uniform vec3 glow : source_color = vec3(1.0, 0.4, 0.1);
uniform vec3 glow_dir = vec3(0.0, 0.25, -1.0);
uniform float glow_power = 6.0;
uniform float glow_amount = 1.0;
uniform vec3 cloud : source_color = vec3(0.2);
uniform float cloud_amount = 0.5;
// A place painting wrapped round the horizon (Look's sky art): its bottom edge on the horizon, its top at pano_h,
// mirrored so the copies meet without a seam (a mirror line every quarter turn); above it the painting fades into `top`.
// Two paintings at once while one region's fades into the next: pano (the one shown) and pano_b (the one coming), at
// pano_mix (0 = all pano, 1 = all pano_b). pano_on fades the paintings in over (or out to) the drawn sky.
// grade_*: BOOOKINESS on the painting: its tones are mapped onto a ramp from grade_lo to grade_hi, grade_k of the way.
uniform sampler2D pano : source_color, filter_linear, repeat_disable;
uniform sampler2D pano_b : source_color, filter_linear, repeat_disable;
uniform float pano_on = 0.0;
uniform float pano_mix = 0.0;
uniform float pano_h = 0.42;
uniform float pano_h_b = 0.42;
uniform vec3 pano_top : source_color = vec3(0.1);
uniform vec3 pano_top_b : source_color = vec3(0.1);
uniform float pano_reps = 4.0;
uniform vec3 grade_lo : source_color = vec3(0.0);
uniform vec3 grade_hi : source_color = vec3(1.0);
uniform float grade_k = 0.0;
// The moon: a flat disc with one hard ring of light round it, behind the drawn clouds and the painting's skyline.
uniform vec3 moon_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon : source_color = vec3(0.94, 0.95, 0.86);
uniform float moon_on = 0.0;
float bands(vec2 p) {
	float v = sin(p.x * 1.3 + sin(p.y * 0.7) * 1.6) * 0.5 + sin(p.y * 2.1 + sin(p.x * 0.9) * 1.2) * 0.3 + sin((p.x + p.y) * 3.7) * 0.2;
	return v * 0.5 + 0.5;
}
void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(horizon, top, step(0.2, h + 0.03 * sin(d.x * 9.0 + d.z * 7.0)));
	float md = dot(d, normalize(moon_dir));
	float disc = step(0.9976, md) * moon_on;
	float halo = step(0.9944, md) * moon_on;
	c = mix(mix(c, moon, halo * 0.22), moon, disc);
	vec2 p = d.xz / max(d.y + 0.12, 0.08);
	float cl = step(0.62, bands(p * 1.4)) * step(0.05, d.y);
	c = mix(c, cloud, cl * cloud_amount);
	float g = pow(max(dot(d, normalize(glow_dir)), 0.0), glow_power) * glow_amount;
	// The pyre lights the cloud from below: the cloud shapes near it turn ember, in two hard steps.
	c = mix(c, mix(c, glow, 0.55), step(0.22, g) * cl);
	c = mix(c, glow, step(0.6, g) * cl);
	if (pano_on > 0.0) {
		// Half a copy round, so the mirror lines lie between the compass points (the road and the tower run north).
		float u = (atan(d.x, d.z) / 6.2831853 + 0.5) * pano_reps + 0.5;
		u = abs(fract(u * 0.5) * 2.0 - 1.0);
		float v = clamp(1.0 - (d.y + 0.015) / pano_h, 0.0, 1.0);
		vec3 art = mix(pano_top, texture(pano, vec2(u, v)).rgb, 1.0 - smoothstep(pano_h * 0.8, pano_h, d.y));
		if (pano_mix > 0.0) {
			float vb = clamp(1.0 - (d.y + 0.015) / pano_h_b, 0.0, 1.0);
			vec3 art_b = mix(pano_top_b, texture(pano_b, vec2(u, vb)).rgb, 1.0 - smoothstep(pano_h_b * 0.8, pano_h_b, d.y));
			art = mix(art, art_b, pano_mix);
		}
		float lum = dot(art, vec3(0.299, 0.587, 0.114));
		art = mix(art, mix(grade_lo, grade_hi, lum), grade_k);
		float open = step(0.1, lum);
		art = mix(mix(art, moon, halo * 0.22 * open), moon, disc * open);
		c = mix(c, art, pano_on);
	}
	if (d.y < 0.0) {
		float w = 0.012 * sin(atan(d.x, d.z) * 9.0) + 0.007 * sin(atan(d.x, d.z) * 23.0 + 1.7);
		vec3 far = mix(c, below, 0.45);
		c = mix(far, mix(far, below, 0.6), step(0.035 + w, -d.y));
		c = mix(c, below, step(0.1 + w * 1.6, -d.y));
	}
	COLOR = c;
}
"""


## The tower's column in the cel look: a flat spirit fire, pale core and jade tongues with hard edges, drawn over (not added to)
## the sky. Same uniforms and turn as BEACON.
const BEACON_CEL := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 col : source_color = vec3(0.07, 0.52, 0.41);
uniform vec3 core_c : source_color = vec3(0.72, 1.0, 0.86);
uniform float power = 1.0;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - base;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), vec3(to_cam.x, 0.0, to_cam.z)));
	vec3 world = base + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float up = 1.0 - UV.y;
	float tongue = 0.1 * sin(up * 23.0 - TIME * 4.0) + 0.06 * sin(up * 51.0 + TIME * 6.3);
	float reach = mix(0.42, 0.04, smoothstep(0.0, 0.85, up));
	float band = step(x, reach + tongue);
	float core = step(x, reach * 0.4 + tongue * 0.5) * step(up, 0.55);
	ALBEDO = mix(col, core_c, core);
	ALPHA = band * step(0.01, up) * clamp(power, 0.0, 1.0);
}
"""


## The rigged figures in the cel look: the cinder program's classes and uniforms, drawn as flat palette colours with two
## tones (light() below: lit or not, hard) and a third, a hard highlight, on plate and mail only. `rim_c`: the hard rim
## on the right of the figure (ember for the heir, blood for a foe, none for the vale's people). No grain, no lift.
const CINDER_CEL := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float detail_k = 0.0;
uniform float bump = 0.0;
uniform vec4 metal : source_color = vec4(0.27, 0.26, 0.29, 1.0);
uniform vec4 cloth : source_color = vec4(0.35, 0.12, 0.07, 1.0);
uniform vec4 bone : source_color = vec4(0.45, 0.43, 0.39, 1.0);
uniform vec4 fire : source_color = vec4(1.0, 0.42, 0.12, 1.0);
uniform float fire_k = 3.0;
uniform float lift = 0.42;
uniform vec4 skin_c : source_color = vec4(0.115, 0.09, 0.07, 1.0);
uniform float rim_amount = 1.0;
uniform vec4 rim_c : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float sway = 0.0;
uniform float sil = 0.0;
uniform vec4 flash : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 tell : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float rar = 0.0;
uniform vec4 rar_a : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 rar_b : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 rar_c : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 rar_glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec2 rar_span = vec2(0.05, 1.6);
uniform float w_tier = 0.0;
uniform float w_plus = 0.0;
varying float rar_y;
" + CEL_RAMP + "
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
void vertex() {
	rar_y = VERTEX.y;
	if (sway > 0.0) {
		float w = clamp((0.3 - VERTEX.y) * 0.85, 0.0, 1.0);
		w *= w;
		VERTEX.z -= (0.5 + 0.5 * sin(TIME * 1.7 + VERTEX.x * 3.0)) * 0.12 * w * sway;
		VERTEX.x += sin(TIME * 1.3 + VERTEX.y * 4.0) * 0.035 * w * sway;
	}
}
void fragment() {
	vec4 t = texture(atlas, UV);
	float a = t.a;
	float emi = 1.0 - step(0.157, a);
	float skin = step(0.157, a) * (1.0 - step(0.35, a));
	float clo = step(0.35, a) * (1.0 - step(0.57, a));
	float lea = step(0.57, a) * (1.0 - step(0.71, a));
	float kee = step(0.71, a) * (1.0 - step(0.78, a));
	float bon = step(0.78, a) * (1.0 - step(0.87, a));
	float mai = step(0.87, a) * (1.0 - step(0.96, a));
	float pla = step(0.96, a);
	float lum = dot(t.rgb, LUMA);
	float met = pla + mai;
	// Each class one flat colour, with one step down where the painted swatch is dark (a strap, a rivet, a fold).
	vec3 alb = cel_grey(lum) * kee;
	alb += cel_grey(dot(metal.rgb, LUMA) * mix(0.7, 1.2, step(0.3, lum))) * met;
	alb += cloth.rgb * mix(0.75, 1.0, step(0.25, lum)) * clo;
	alb += cel_grey(mix(0.5, 0.78, step(0.5, lum))) * bon;
	alb += cel_grey(mix(0.16, 0.3, step(0.3, lum))) * lea;
	alb += cel_grey(clamp(dot(skin_c.rgb, LUMA) * 1.4 + 0.3, 0.0, 0.88)) * vec3(1.12, 0.96, 0.8) * skin;
	// A weapon's rarity (loot.json, weapons; only the weapon's material sets rar). Along the piece's own Y the hilt is
	// below rar_span.x. Uncommon: one muted tint on the metal of the hilt (pommel, guard). Rare: one bold colour over the
	// blade's metal. Legendary: everything above the hilt black-based, with bands of two hues that shift along the blade
	// and with the view (oil on steel), and its core lit in the glow colour.
	vec3 rar_e = vec3(0.0);
	if (rar > 0.5) {
		float blade = step(rar_span.x, rar_y);
		float tone = mix(0.68, 1.0, step(0.3, lum));
		if (rar < 1.5) {
			alb = mix(alb, rar_a.rgb * tone, met * (1.0 - blade));
		} else if (rar < 2.5) {
			alb = mix(alb, rar_a.rgb * tone, met * blade);
		} else {
			float hard = (met + kee + bon) * blade;
			float k = clamp((rar_y - rar_span.x) / max(rar_span.y - rar_span.x, 0.01), 0.0, 1.0);
			float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
			vec3 oil = fract(k * 2.2 + face * 0.9) < 0.5 ? rar_b.rgb : rar_c.rgb;
			vec3 rc = mix(rar_a.rgb, oil * tone, step(0.7, fract(k * 3.0 + face * 0.6)));
			alb = mix(alb, rc, hard);
			rar_e = rar_glow.rgb * step(0.82, face) * hard * 0.55;
		}
	}
	// A drawn blade (19 Dec; only a held weapon's material sets w_tier, items.json tier 1-5). Its metal is two flat
	// tones with a bone-white flash that slides along it as the view turns. From tier III its edges are lit in the
	// weapon's fire colour, brighter each tier; each combine at the smith (w_plus) burns one tally mark above the hilt.
	vec3 w_e = vec3(0.0);
	if (w_tier > 0.5) {
		float wb = step(rar_span.x, rar_y) * met;
		float wf = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float streak = step(0.78, fract(wf * 1.7 + rar_y * 0.55));
		alb = mix(alb, mix(alb * 0.8, vec3(0.93, 0.91, 0.86), streak), wb * step(rar, 2.5));
		float lip = step(0.6, 1.0 - wf) * wb;
		w_e += fire.rgb * lip * clamp((w_tier - 2.0) * 0.45, 0.0, 1.4);
		float ty = (rar_y - rar_span.x - 0.06) / 0.07;
		float mark = step(0.0, ty) * step(ty, w_plus) * step(0.45, fract(ty)) * wb;
		alb = mix(alb, vec3(0.05), mark);
		w_e += fire.rgb * mark * 1.6;
	}
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 0.0, 1.0), skin * 0.92));
	float edge = step(0.66, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)) * step(0.3, NORMAL.x) * (1.0 - emi);
	ALBEDO = alb;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	ROUGHNESS = 1.0 - 0.7 * met;
	EMISSION = fire.rgb * min(fire_k, 1.6) * emi + rim_c.rgb * edge * rim_amount + flash.rgb + tell.rgb * 2.5 + rar_e + w_e;
	if (sil > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.0);
		ROUGHNESS = 1.0;
	}
}
void light() {
	float lit = step(0.02, dot(NORMAL, LIGHT)) * step(0.5, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	if (ROUGHNESS < 0.6) {
		float hv = dot(NORMAL, normalize(LIGHT + VIEW));
		SPECULAR_LIGHT += LIGHT_COLOR * step(0.95, hv) * lit * 0.45 / PI;
	}
}
"


# ---------------------------------------------------------------- shader sources: effects (fx.gd)

## A card drawn by thresholds: `shape` is an intensity map (tools/fx_prep.py). Below `lo` nothing, then the ink rim, the
## body colour, and the core where the map is hottest. `t` (0..1, the effect's life) wipes the shape in along u, then
## raises `lo` through value noise so the shape breaks up and goes. Faces the camera, turned by `spin` in the screen.
const FXCARD := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D shape : hint_default_white, filter_linear, repeat_disable;
uniform vec4 core : source_color = vec4(0.91, 0.878, 0.812, 1.0);
uniform vec4 body : source_color = vec4(0.702, 0.071, 0.106, 1.0);
uniform vec4 ink : source_color = vec4(0.055, 0.047, 0.043, 1.0);
uniform float t = 1.0;
uniform float wipe = 1.0;
uniform float grow = 0.0;
uniform float spin = 0.0;
uniform float flip = 0.0;
uniform float push = 0.5;
uniform float rim = 0.1;
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
void vertex() {
	float k = clamp(t * 4.0, 0.0, 1.0);
	float g = mix(1.0 - grow, 1.0, 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k));
	float sc = length(MODEL_MATRIX[0].xyz);
	vec2 p = VERTEX.xy * g * sc;
	float c = cos(spin);
	float s = sin(spin);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(c * p.x - s * p.y, s * p.x + c * p.y, push);
}
void fragment() {
	vec2 uv = UV;
	if (flip > 0.5) { uv.y = 1.0 - uv.y; }
	float v = texture(shape, uv).r;
	if (wipe > 0.5) {
		float head = smoothstep(0.0, 0.32, t) * 1.25;
		float tail = (t - 0.3) * 1.5;
		v *= smoothstep(tail, tail + 0.18, uv.x) * smoothstep(head, head - 0.05, uv.x);
	}
	float e = smoothstep(0.25, 1.0, t);
	float lo = rim + e * (0.45 + 0.5 * vnoise(uv * vec2(9.0, 5.0)));
	if (v < lo) { discard; }
	vec3 col = ink.rgb;
	if (v > lo + 0.1) { col = body.rgb; }
	if (v > max(lo + 0.28, 0.82)) { col = core.rgb; }
	ALBEDO = col;
}
"""


## Particles (CPUParticles3D) in the look: each faces the camera and is a flat shape with an ink rim, in the particle's
## colour (written as seen), shrinking to nothing over its life. `shape` 0 a disc (blood, dust), 1 a long diamond
## (sparks, embers), 2 a turned square (ash flakes, debris).
const FXDOT := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float shape = 0.0;
uniform vec4 ink : source_color = vec4(0.055, 0.047, 0.043, 1.0);
varying float life;
void vertex() {
	life = 1.0 - INSTANCE_CUSTOM.y;
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float a = INSTANCE_CUSTOM.x;
	w = w * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * w * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (shape > 1.5) { d = abs(p.x) + abs(p.y); }
	else if (shape > 0.5) { d = abs(p.x) * 2.2 + abs(p.y) * 0.8; }
	float r = sqrt(clamp(life, 0.0, 1.0));
	if (d > r) { discard; }
	vec3 c = COLOR.rgb;
	c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
	ALBEDO = d > r - 0.3 ? ink.rgb : c;
}
"""


## A flat disc on the ground (a PlaneMesh, radius 1 = the node's scale). `mode` 0: the shockwave, a bone band with ink
## edges running out and thinning over `t`; 1: the slam warning, a blood rim that flickers faster toward the blow and a
## darker fill growing from the centre with `t`; 2: the hush, a blood ring closing in with spokes; 3: the loot beam's
## foot, a ring turning with TIME.
const FXRING := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec4 core : source_color = vec4(0.91, 0.878, 0.812, 1.0);
uniform vec4 body : source_color = vec4(0.702, 0.071, 0.106, 1.0);
uniform vec4 ink : source_color = vec4(0.055, 0.047, 0.043, 1.0);
uniform float t = 1.0;
uniform float mode = 0.0;
float band(float r, float at, float w) { return step(at - w, r) * step(r, at + w); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float n = 0.5 + 0.5 * sin(a * 7.0 + 1.3) * sin(a * 3.0 - 0.4);
	vec3 col = vec3(0.0);
	bool on = false;
	if (mode < 0.5) {
		float e = 1.0 - (1.0 - t) * (1.0 - t);
		float at = 0.12 + 0.82 * e;
		float w = 0.09 * (1.0 - t) + 0.01;
		if (r > at - w - 0.035 && r < at + w + 0.035 && n > t * 1.1 - 0.15) {
			on = true;
			col = band(r, at, w) > 0.5 ? core.rgb : ink.rgb;
		}
	} else if (mode < 1.5) {
		float pulse = step(0.5, fract(TIME * mix(2.0, 9.0, t)));
		if (r < 1.0) {
			if (r > 0.9) { on = true; col = ink.rgb; }
			else if (r > 0.8) { on = true; col = mix(body.rgb, core.rgb, pulse * 0.35); }
			else if (r > 0.76) { on = true; col = ink.rgb; }
			else if (r < t * 0.76) { on = true; col = body.rgb * 0.55; if (r > t * 0.76 - 0.03) { col = ink.rgb; } }
			else if (fract((p.x + p.y) * 6.0) < 0.18) { on = true; col = body.rgb * 0.8; }
		}
	} else if (mode < 2.5) {
		float at = 1.0 - t * 0.9;
		float spoke = step(0.93, fract(a * 2.5465));
		if (band(r, at, 0.05) > 0.5) { on = true; col = body.rgb; }
		else if (band(r, at, 0.08) > 0.5) { on = true; col = ink.rgb; }
		else if (r > at && r < 1.0 && spoke > 0.5 && t < 0.8) { on = true; col = body.rgb; }
	} else {
		float spin = fract(a / 6.2832 * 6.0 - TIME * 0.6);
		if (r < 0.95 && r > 0.7) { on = true; col = spin < 0.5 ? body.rgb : ink.rgb; if (r > 0.88 || r < 0.76) { col = ink.rgb; } }
		else if (r < 0.32) { on = true; col = r > 0.26 ? ink.rgb : core.rgb; }
	}
	if (!on) { discard; }
	ALBEDO = col;
}
"""


## The ward: a hemisphere of bars (a SphereMesh half, radius = the node's scale) rising from the ground over `t` 0..0.4,
## standing, then breaking from the top when `t` passes 0.7.
const FXDOME := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec4 core : source_color = vec4(0.91, 0.878, 0.812, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.416, 0.102, 1.0);
uniform vec4 ink : source_color = vec4(0.055, 0.047, 0.043, 1.0);
uniform float t = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float h = clamp(lp.y, 0.0, 1.0);
	float a = atan(lp.z, lp.x) / 6.2832 + 0.5;
	float rise = smoothstep(0.0, 0.4, t) * 1.05;
	float fall = smoothstep(0.7, 1.0, t) * 1.1;
	if (h > rise || h > 1.0 - fall) { discard; }
	float bar = fract(a * 16.0);
	float w = 0.1 + 0.06 * (1.0 - h);
	bool ring = h < 0.06 || abs(h - 0.55) < 0.025;
	if (!(bar < w || ring)) { discard; }
	vec3 col = (bar < w * 0.35 || ring) ? core.rgb : body.rgb;
	if (bar > w - 0.025 && !ring) { col = ink.rgb; }
	ALBEDO = col;
}
"""


## The loot beam: an open cylinder (height 1 = the node's y scale) of streaks in the rarity's colour rising and gone
## toward the top, with an ink edge on each streak.
const FXBEAM := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec4 core : source_color = vec4(0.91, 0.878, 0.812, 1.0);
uniform vec4 body : source_color = vec4(0.541, 0.522, 0.502, 1.0);
uniform vec4 ink : source_color = vec4(0.055, 0.047, 0.043, 1.0);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float h = clamp(lp.y + 0.5, 0.0, 1.0);
	float a = atan(lp.z, lp.x) / 6.2832 + 0.5;
	float lane = floor(a * 7.0);
	float s = fract(a * 7.0);
	float w = mix(0.55, 0.06, h);
	float flow = fract(h * 2.5 - TIME * 0.7 + lane * 0.37);
	if (s > w || flow > 0.8 - h * 0.5) { discard; }
	vec3 col = s < w * 0.45 ? core.rgb : body.rgb;
	if (s > w - 0.06 || flow < 0.05) { col = ink.rgb; }
	ALBEDO = col;
}
"""


## The blade's streak in the cel look (blade_trail.gd): the vertex alpha runs from 0 at the inner edge to the point's
## freshness at the tip, so a threshold leaves a crisp bone smear with an ink lip that thins toward the tip with age.
const FXTRAIL := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec4 ink : source_color = vec4(0.055, 0.047, 0.043, 1.0);
void fragment() {
	float a = COLOR.a;
	if (a < 0.4) { discard; }
	vec3 c = COLOR.rgb;
	c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
	ALBEDO = a < 0.52 ? ink.rgb : c;
}
"""


## The sorcery aura (mod_aura.gd): every quad of one MultiMesh, moved here from its instance's custom data and TIME, so no
## script runs per quad. Custom data: x a seed (0..1), y the kind, z the atlas cell, w the size (figure heights). Kinds:
## 0 an ink wisp rising from the feet around the figure (it thins as it goes; the ones between the camera and the figure
## are held back so the figure stays readable; its edge is a grey wash, as thinned ink), 1 a sigil circling at the waist (held back in front of the figure too), 2 an ember mote (drawn here, no texture),
## 3 a brush ring flat on the ground (the instance's own turn lays it down), 4 the great sigil, kept on the far side of
## the figure from the camera. `atlas` is an intensity map cut by thresholds (as FXCARD's shapes): the cut rises as a
## quad fades, so ink dries out and never goes grey. Cells 0-7 are quarters of the top half, 8 and 9 the bottom halves.
## `calm` (the reduced-flashing option): slower, steady (no fading in and out, no twinkle, no pulse) and fainter.
const FXAURA := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_mix;
uniform sampler2D atlas : hint_default_black, filter_linear, repeat_disable;
uniform float calm = 0.0;
uniform vec3 ember = vec3(1.0, 0.144, 0.01);
uniform vec3 blood = vec3(0.451, 0.006, 0.011);
uniform vec3 wash = vec3(0.254, 0.235, 0.216);
varying float kind;
varying float fade;
varying float seed;
varying vec4 rect;
varying vec2 luv;
float front_of(vec3 d, vec3 cam) {
	return dot(normalize(d.xz + vec2(0.0001)), normalize(cam.xz + vec2(0.0001)));
}
void vertex() {
	seed = INSTANCE_CUSTOM.x;
	kind = INSTANCE_CUSTOM.y;
	float cell = INSTANCE_CUSTOM.z;
	float size = INSTANCE_CUSTOM.w;
	float h1 = fract(seed * 13.37);
	float h2 = fract(seed * 71.13);
	float h3 = fract(seed * 157.9);
	float tm = TIME * mix(1.0, 0.45, calm);
	rect = cell < 7.5 ? vec4(mod(cell, 4.0) * 0.25, floor(cell / 4.0) * 0.25, 0.25, 0.25) : vec4((cell - 8.0) * 0.5, 0.5, 0.5, 0.5);
	luv = UV;
	vec3 off = vec3(0.0);
	float rot = 0.0;
	float sc = 1.0;
	fade = 1.0;
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 cam = CAMERA_POSITION_WORLD - mid;
	if (kind < 0.5) {
		float t = fract(tm * (0.07 + 0.05 * h2) + seed);
		float a = h1 * 6.2832 + t * 1.3 * (h3 > 0.5 ? 1.0 : -1.0);
		float r = 0.17 + 0.12 * h2 + 0.05 * t;
		off = vec3(cos(a) * r, 0.02 + size * 0.5 + t * size * (1.3 + 0.8 * h3), sin(a) * r);
		off.x += sin(t * 5.1 + h3 * 9.0) * 0.05 * t;
		rot = sin(t * 3.0 + h1 * 20.0) * 0.3;
		sc = mix(0.65, 1.15, t);
		fade = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.6, 1.0, t));
		fade *= 1.0 - 0.6 * smoothstep(0.2, 0.85, front_of(mat3(MODEL_MATRIX) * off, cam));
	} else if (kind < 1.5) {
		float a = seed * 6.2832 + tm * 0.32;
		float r = 0.36 + 0.05 * h2;
		off = vec3(cos(a) * r, 0.5 + 0.03 * sin(tm * 0.7 + h3 * 6.2832), sin(a) * r);
		rot = tm * 0.25 * (h3 > 0.5 ? 1.0 : -1.0) + h1 * 6.2832;
		fade = mix(smoothstep(-0.5, 0.5, sin(tm * 0.55 + seed * 17.0)), 0.85, calm);
		fade *= 1.0 - 0.7 * smoothstep(0.3, 0.9, front_of(mat3(MODEL_MATRIX) * off, cam));
	} else if (kind < 2.5) {
		float t = fract(tm * (0.14 + 0.12 * h3) + seed);
		float a = h1 * 6.2832 + t * 0.8;
		float r = 0.1 + 0.26 * h2;
		off = vec3(cos(a) * r + sin(t * 9.0 + h3 * 30.0) * 0.03, 0.04 + t * (0.75 + 0.45 * h2), sin(a) * r);
		sc = (1.0 - 0.6 * t) * mix(0.72 + 0.28 * step(0.0, sin(TIME * (9.0 + 8.0 * h1) + seed * 90.0)), 0.9, calm);
		fade = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.75, 1.0, t));
	} else if (kind < 3.5) {
		rot = tm * 0.1 * (h3 > 0.5 ? 1.0 : -1.0) + h1 * 6.2832;
		sc = 1.0 + 0.025 * sin(tm * 1.1 + h1 * 6.0) * (1.0 - calm);
	} else {
		off = vec3(0.0, 0.72, 0.0);
		rot = sin(tm * 0.22) * 0.07;
		fade = mix(0.86 + 0.14 * sin(tm * 0.8), 0.9, calm);
	}
	float c = cos(rot);
	float s = sin(rot);
	vec2 p = vec2(c * VERTEX.x - s * VERTEX.y, s * VERTEX.x + c * VERTEX.y) * size * sc;
	if (kind > 2.5 && kind < 3.5) {
		VERTEX = vec3(p, 0.0);
	} else {
		float hw = length(MODEL_MATRIX[0].xyz);
		vec3 wp = (MODEL_MATRIX * vec4(off, 1.0)).xyz;
		if (kind > 3.5) {
			wp -= normalize(vec3(cam.x, 0.0, cam.z) + vec3(0.0001)) * 0.3 * hw;
		}
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(wp, 1.0));
		VERTEX = vec3(p * hw, 0.0);
	}
}
void fragment() {
	vec3 col = COLOR.rgb;
	float a = COLOR.a * mix(1.0, 0.6, calm);
	if (kind > 1.5 && kind < 2.5) {
		vec2 q = luv * 2.0 - 1.0;
		float d = abs(q.x) * 1.9 + abs(q.y);
		float r = sqrt(clamp(fade, 0.0, 1.0));
		if (d > r) { discard; }
		if (d > r - 0.2) { col = blood; }
	} else {
		vec2 l = luv;
		if (kind < 0.5) {
			l.x += sin(l.y * 6.5 - TIME * mix(1.2, 0.5, calm) + seed * 40.0) * 0.055 * (1.0 - l.y);
		}
		if (l.x < 0.0 || l.x > 1.0) { discard; }
		float v = texture(atlas, rect.xy + l * rect.zw).r;
		float cut = mix(0.97, 0.42, clamp(fade, 0.0, 1.0));
		if (v < cut) { discard; }
		a *= smoothstep(cut, cut + 0.05, v);
		if ((kind < 0.5 || kind > 2.5) && v < cut + 0.1) { col = wash; a *= 0.7; }
		if (kind > 0.5 && kind < 1.5 && v > 0.93) { col = ember; }
		if (kind > 3.5 && v > 0.88) { col = blood; }
	}
	ALBEDO = col;
	ALPHA = a;
}
"""

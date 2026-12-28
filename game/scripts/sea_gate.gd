extends Node3D

## The Nowt Sea (docs/NINJA_CRUISER.md): the water along the whole of the land's east side, and what fetches the rest. The
## ninja cruiser Midnight, the quay, the griffins and the quest aboard are game/sea/ (sea.gd), a pack of their own that the page
## downloads the first time a hero comes near that coast. In the east's pack (tools/build.py EAST_FILES): overworld_nab.gd puts
## one of these in the land once. The land itself, the shore, the decks as ground and the places are land.gd's.

const Paint := preload("res://scripts/mats.gd")
const MAIN := "res://sea/sea.gd"
## The cruiser is stood up once the hero is past NEAR, and taken down (its memory given back) once they are behind FAR.
const NEAR := Vector2(480, 130)
const FAR := Vector2(420, 90)

## Ink on water: deep indigo, long swells a shade apart, short brushed crests that rise and go, foam at the shore and hull.
const WATER := """
shader_type spatial;
render_mode specular_disabled, cull_back;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float shore(float z) {
	return 624.0 + 3.0 * sin(z * 0.05) + 2.0 * sin(z * 0.13) + 17.0 * (1.0 - smoothstep(11.0, 16.0, abs(z - 268.0)));
}
float crest(vec2 p, vec2 cell, float t) {
	p += vec2(0.0, 1.6 * noise(p * 0.11));
	float row = floor(p.y / cell.y);
	vec2 q = vec2(p.x / cell.x + 0.37 * row + 0.05 * t, p.y / cell.y);
	vec2 id = vec2(floor(q.x), row);
	vec2 f = fract(q) - 0.5;
	float h = hash(id);
	float live = sin(t * (0.35 + 0.3 * h) + h * 40.0) * 0.5 + 0.5;
	float arc = f.y + 0.75 * f.x * f.x - 0.05 + 0.1 * noise(p * 1.7);
	float w = 0.085 * live * smoothstep(0.46, 0.1, abs(f.x));
	return h > 0.45 ? smoothstep(w, w * 0.45, abs(arc)) * step(0.012, w) : 0.0;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float t = TIME;
	float d = length(VERTEX);
	float far = smoothstep(50.0, 190.0, d);
	float swell = noise(p * vec2(0.035, 0.09) + vec2(0.05, 0.12) * t) * 0.6 + noise(p * vec2(0.09, 0.2) - vec2(0.09, 0.05) * t) * 0.4;
	vec3 deep = vec3(0.030, 0.062, 0.130);
	vec3 mid = vec3(0.062, 0.125, 0.225);
	vec3 c = mix(deep, mid, smoothstep(0.42, 0.50, swell) * 0.75);
	c = mix(c, vec3(0.115, 0.215, 0.31), smoothstep(0.62, 0.66, swell) * 0.6);
	float in_sea = p.x - shore(p.y) - 3.6;
	c = mix(vec3(0.12, 0.25, 0.30), c, smoothstep(0.0, 9.0, in_sea));
	float k = max(crest(p, vec2(8.0, 3.1), t) * (1.0 - far), crest(p + 40.0, vec2(26.0, 9.0), t * 0.7) * (0.3 + 0.7 * far) * (1.0 - smoothstep(150.0, 240.0, d)));
	c = mix(c, vec3(0.74, 0.71, 0.60), k * 0.85);
	// Foam: two lines that come and go at the shore, and one round the cruiser's waterline.
	float n = noise(p * 0.8 + t * 0.2) * 1.4;
	float run = 1.3 * sin(t * 0.55 + p.y * 0.07);
	float foam = smoothstep(0.55, 0.25, abs(in_sea - 1.0 - run - n)) + 0.8 * smoothstep(0.35, 0.12, abs(in_sea - 3.9 - 0.6 * run - n));
	vec2 s = p - vec2(702.0, 268.0);
	float a = clamp((s.y + 53.0) / 113.0, 0.0, 1.0);
	float hull = abs(s.x) - 9.3 * min(1.0, pow(a / 0.3, 0.6));
	hull = s.y < -53.0 || s.y > 60.0 ? 9.0 : hull;
	foam += smoothstep(0.75, 0.3, abs(hull - 0.25 - 0.5 * n)) + 0.6 * smoothstep(0.3, 0.1, abs(hull - 2.1 - 0.5 * run - n));
	c = mix(c, vec3(0.86, 0.83, 0.74), clamp(foam, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""

var ow: Node3D
var main: Node3D
var _wait := 0.0


static func come(world: Node3D) -> void:
	if world.get_node_or_null("NowtSea") != null:
		return
	var s: Node3D = (load("res://scripts/sea_gate.gd") as GDScript).new()
	s.name = "NowtSea"
	s.ow = world
	world.add_child(s)


func _ready() -> void:
	var m := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1500, 2600)
	m.mesh = plane
	m.material_override = Paint.shaded("nowtsea")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(616.0 + 750.0, Land.WATER_Y + 0.03, 60.0)
	add_child(m)


func _process(delta: float) -> void:
	_wait -= delta
	if ow == null or _wait > 0.0:
		return
	_wait = 0.4
	var p: Vector3 = ow.hero_pos
	if main != null and (p.x < FAR.x or p.z < FAR.y):
		main.leave()
		main.queue_free()
		main = null
	elif main == null and p.x > NEAR.x and p.z > NEAR.y and _here():
		main = (load(MAIN) as GDScript).new()
		main.name = "Midnight"
		main.ow = ow
		add_child(main)


## Whether game/sea/ can be loaded: at once where everything is in one pack, on the web once the page has fetched its own.
func _here() -> bool:
	if ResourceLoader.exists(MAIN):
		return true
	if not OS.has_feature("web"):
		return false
	var said := str(JavaScriptBridge.eval("(window.__ag && window.__ag.sea) ? window.__ag.sea(true) : 'none'", true))
	if said == "ok":
		return ProjectSettings.load_resource_pack("/sea.pck", false) and ResourceLoader.exists(MAIN)
	if said == "no":
		_wait = 8.0  # the fetch failed: ask again in a while
	elif said == "none":
		_wait = 600.0  # a page that names no such pack
	return false

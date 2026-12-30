extends RefCounted
## The hall's own mesher and shaders (docs/DUNGEONS.md, "Look and content"). A Look gathers everything still of a floor,
## or of one door or shrine, into one mesh with a colour on each corner, so a whole dressed floor is a handful of draws:
## solid (all of it), hull (its ink line), glow (shafts and halos), mist and water. dungeon_build.gd decides what stands
## where, dungeon_dress.gd how it is shaped; this file only knows boxes, quads, turned shapes and brush strokes.
##
## A corner's colour is written as seen (the web renderer lights in the colours it is given). Its alpha is not see-through: 1 is lit by the scene, 0 gives its own
## colour whatever the light (a paper lantern), between is a screen with light behind it.
##
## Lamps in the cel look light nothing (look.gd _ink), so the pools of a hall are drawn by the solid shader: each lamp is
## a place, a reach and a colour, and lights what faces it in two flat bands. dungeon_build.gd pool() moves them.

const Mats := preload("res://scripts/mats.gd")
const MAX_POOLS := 20

const LAMPS := """
uniform int n_pool = 0;
uniform vec4 pool_at[20];
uniform vec3 pool_col[20] : source_color;
"""

## What stands between the camera and the hero is not drawn (dungeon.gd _open_behind, dungeon_build.gd see_through): with
## the hero's back near a wall, all that is beyond that wall's face on the camera's side of the hero (`cut_a`, `cut_b`: an
## axis, where, how much), and a tunnel round the line from the eye to the hero, for posts, lintels and charms. In
## dots, so that it fades in and out; the floor and its kerb stay.
const CUT := """
uniform vec4 cut_a = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 cut_b = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 cut_hero = vec4(0.0);
uniform vec3 cut_eye = vec3(0.0);
uniform vec2 cut_back = vec2(0.0, 1.0);
bool cut_away(vec3 p, vec2 px) {
	vec3 rel = p - cut_hero.xyz;
	if (cut_hero.w <= 0.0 || rel.y < 0.12) {
		return false;
	}
	float hide = 0.0;
	if (dot(rel.xz, cut_back) > -0.4 - 0.5 * length(rel.xz)) {
		hide = max(cut_a.w * step(cut_a.z, dot(p.xz, cut_a.xy)), cut_b.w * step(cut_b.z, dot(p.xz, cut_b.xy)));
	}
	vec3 from = cut_hero.xyz + vec3(0.0, 1.2, 0.0);
	vec3 way = cut_eye - from;
	float len = length(way);
	float along = dot(p - from, way) / max(len, 0.01);
	// From half a pace off the hero: a gate's pane or a lamp he stands right behind goes too.
	if (along > 0.45 && len > 1.0) {
		hide = max(hide, 1.0 - smoothstep(0.85, 1.05, length(p - from - way / len * along)));
	}
	vec2 q = floor(mod(px, 4.0));
	float dots = mod(q.x * 5.0 + q.y * 3.0 + mod(q.y, 2.0) * 8.0, 16.0) / 16.0 + 0.03;
	return hide > dots;
}
"""

const SOLID := "shader_type spatial;
render_mode diffuse_toon, specular_disabled;
" + LAMPS + CUT + """
varying vec3 wp;
varying vec3 wn;
varying vec4 vc;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
	vc = COLOR;
}
void fragment() {
	if (cut_away(wp, FRAGCOORD.xy)) {
		discard;
	}
	vec3 e = vec3(0.0);
	float wob = 0.05 * sin(wp.x * 2.3 + sin(wp.z * 1.7) * 1.4) * sin(wp.z * 2.1 + wp.y * 1.9);
	for (int i = 0; i < n_pool; i++) {
		vec3 to = pool_at[i].xyz - wp;
		float d = length(to) / max(pool_at[i].w, 0.01) + wob;
		if (d < 1.0 && dot(wn, to) > -0.02) {
			e = max(e, pool_col[i] * (d < 0.6 ? 1.15 : 0.45));
		}
	}
	ALBEDO = vc.rgb * vc.a;
	EMISSION = vc.rgb * (e * vc.a + vec3(1.0 - vc.a));
	ROUGHNESS = 0.0;
}
"""

const GLOW := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
varying vec4 vc;
void vertex() { vc = COLOR; }
void fragment() { ALBEDO = vc.rgb; ALPHA = vc.a; }
"""

## Bands of mist drifting over an under-floor: flat shapes with a hard edge.
const MIST := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.4, 0.45, 0.6);
varying vec3 wp;
varying float va;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; va = COLOR.a; }
void fragment() {
	vec2 p = wp.xz * 0.55 + vec2(TIME * 0.10 + wp.y * 3.0, TIME * 0.035);
	float n = sin(p.x * 1.3 + sin(p.y * 1.9) * 1.5) * 0.5 + sin(p.y * 2.3 + sin(p.x * 0.8) * 1.7) * 0.35 + sin((p.x - p.y) * 3.1) * 0.15;
	float w = fwidth(n) + 0.001;
	ALBEDO = tint;
	ALPHA = va * (0.6 * smoothstep(-w, w, n - 0.05) + 0.4 * smoothstep(-w, w, n - 0.42));
}
"""

## Still black water: no picture of the room, only its lamps, struck off the surface as broken bars, and thin ripple lines.
const WATER := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
" + LAMPS + """
uniform vec3 deep : source_color = vec3(0.03, 0.04, 0.07);
uniform vec3 sheen : source_color = vec3(0.17, 0.21, 0.34);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 v = normalize(wp - cam);
	float r1 = sin(wp.x * 1.1 + wp.z * 3.7 + TIME * 0.7 + sin(wp.x * 0.6 - TIME * 0.3) * 2.0);
	float r2 = sin(wp.z * 6.1 - wp.x * 1.7 - TIME * 0.9);
	vec3 r = reflect(v, normalize(vec3((r1 + r2) * 0.012, 1.0, r1 * 0.03)));
	vec3 c = mix(deep, sheen, step(0.55, 1.0 - abs(v.y)) * 0.5 + step(0.8, 1.0 - abs(v.y)) * 0.35);
	c += sheen * 0.6 * step(0.992, r1 * r2);
	for (int i = 0; i < n_pool; i++) {
		vec3 to = pool_at[i].xyz + vec3(0.0, 0.1, 0.0) - wp;
		float t = dot(to, r);
		if (t > 0.0) {
			vec3 off = to - r * t;
			float d = length(off * vec3(1.0, 0.22, 1.0));
			c = mix(c, pool_col[i], step(d, 0.16) + 0.4 * step(d, 0.42) * step(0.16, d));
		}
		// The pool a lamp near the water lays on it.
		float f = length(to) / max(pool_at[i].w, 0.01);
		c += pool_col[i] * 0.045 * step(f, 0.62);
	}
	ALBEDO = c;
}
"""

static var _shaders := {}

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()
var _hv := PackedVector3Array()
var _hn := PackedVector3Array()
var _hi := PackedInt32Array()
var _gv := PackedVector3Array()
var _gc := PackedColorArray()
var _gi := PackedInt32Array()
var _mv := PackedVector3Array()
var _mc := PackedColorArray()
var _mi := PackedInt32Array()
var _wv := PackedVector3Array()
var _wi := PackedInt32Array()
## Off (the phone tier): nothing gets an ink line of its own.
var inked := true
## Every colour put in is times this: a dark room.
var dim := 1.0

const _FACES := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.BACK, Vector3.UP], [Vector3.UP, Vector3.BACK, Vector3.RIGHT],
	[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK], [Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]


static func shader(which: String) -> Shader:
	if not _shaders.has(which):
		var s := Shader.new()
		match which:
			"solid": s.code = SOLID
			"glow": s.code = GLOW
			"mist": s.code = MIST
			"water": s.code = WATER
			"hull":
				# The cel look's ink line (mats.gd), cut away with what it is drawn round.
				s.code = Mats.CELHULL.replace("void vertex() {", CUT + "varying vec3 cut_p;\nvoid vertex() {\n\tcut_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;").replace("void fragment() {", "void fragment() {\n\tif (cut_away(cut_p, FRAGCOORD.xy)) { discard; }")
		_shaders[which] = s
	return _shaders[which]


static func material(which: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(which)
	return m


# ---------------------------------------------------------------- shapes

func _col(c: Color, own: float) -> Color:
	return Color(c.r * dim, c.g * dim, c.b * dim, 1.0 - own)


## A box: `own` is how much of its colour it gives by itself (0 to 1), `ink` whether it has a line round it.
func box(size: Vector3, at: Vector3, c: Color, ink := true, own := 0.0, turn := Basis.IDENTITY) -> void:
	var h := size * 0.5
	var col := _col(c, own)
	for f: Array in _FACES:
		var n: Vector3 = f[0]
		var u: Vector3 = (f[1] as Vector3) * h
		var v: Vector3 = (f[2] as Vector3) * h
		var o := n * h
		var k := _v.size()
		_v.append(at + turn * (o - u - v))
		_v.append(at + turn * (o + u - v))
		_v.append(at + turn * (o + u + v))
		_v.append(at + turn * (o - u + v))
		var wn := turn * n
		for j in 4:
			_n.append(wn)
			_c.append(col)
		_i.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
	if ink and inked:
		var b := _hv.size()
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					var s := Vector3(x, y, z)
					_hv.append(at + turn * (s * h))
					_hn.append((turn * s).normalized())
		# Corners by bits: x 4, y 2, z 1.
		for q: Array in [[4, 6, 7, 5], [0, 1, 3, 2], [2, 3, 7, 6], [0, 4, 5, 1], [1, 5, 7, 3], [0, 2, 6, 4]]:
			_hi.append_array([b + q[0], b + q[2], b + q[1], b + q[0], b + q[3], b + q[2]])


## What a model of game/halls/ (plain .glb: no bones, flat colours; made on the laptop, docs/DUNGEONS.md "Modelled pieces")
## holds, by file: [[points, normals, triangles, colour], ...]. Read once with GLTFDocument, which needs no import. [] if it
## is not there: the caller then builds its own shape.
static var _models := {}


static func model_of(file: String) -> Array:
	if _models.has(file):
		return _models[file]
	var out: Array = []
	_models[file] = out
	var path := "res://halls/%s.glb" % file
	if not FileAccess.file_exists(path):
		return out
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", st) != OK:
		return out
	var root := doc.generate_scene(st)
	if root == null:
		return out
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(i)
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			out.append([mi.transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array), a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX], m.albedo_color if m != null else Color.WHITE, m.resource_name if m != null else ""])
	root.free()
	return out


## A model as a mesh of its own, without colours: for a part that is lit and put out by changing its material. null: not there.
static func shape(file: String) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var i := PackedInt32Array()
	for p: Array in model_of(file):
		var k := v.size()
		v.append_array(p[0])
		n.append_array(p[1])
		for j: int in p[2]:
			i.append(k + j)
	if v.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh


## A model put into the floor's one mesh, so it costs no draw of its own. False: there is no such model.
## `tint`: colours of its own for some of its materials, {name: [colour, how much of it shines by itself]}.
func model(file: String, at: Transform3D, ink := true, tint := {}) -> bool:
	var parts := model_of(file)
	for p: Array in parts:
		var pts: PackedVector3Array = p[0]
		var ns: PackedVector3Array = p[1]
		var tris: PackedInt32Array = p[2]
		var own: Array = tint.get(p[4], [p[3], 0.0])
		var col := _col(own[0], own[1])
		var k := _v.size()
		for j in pts.size():
			_v.append(at * pts[j])
			_n.append((at.basis * ns[j]).normalized())
			_c.append(col)
		for j in tris:
			_i.append(k + j)
		if not (ink and inked):
			continue
		# The ink line: one corner for each place, its normal the mean of the faces that meet there.
		var seen := {}
		var b := _hv.size()
		var sum: Array = []
		for j in pts.size():
			var key := pts[j].snapped(Vector3.ONE * 0.002)
			if not seen.has(key):
				seen[key] = sum.size()
				sum.append(Vector3.ZERO)
				_hv.append(at * pts[j])
			sum[seen[key]] += ns[j]
		for n: Vector3 in sum:
			_hn.append((at.basis * n).normalized())
		for j in tris:
			_hi.append(b + int(seen[pts[j].snapped(Vector3.ONE * 0.002)]))
	return not parts.is_empty()


## A flat quad, seen from the side `u` x `v` points to: `at` its middle, `u` and `v` half its sides.
func quad(at: Vector3, u: Vector3, v: Vector3, c: Color, own := 0.0) -> void:
	var k := _v.size()
	var n := u.cross(v).normalized()
	var col := _col(c, own)
	_v.append(at - u - v)
	_v.append(at + u - v)
	_v.append(at + u + v)
	_v.append(at - u + v)
	for j in 4:
		_n.append(n)
		_c.append(col)
	_i.append_array([k, k + 2, k + 1, k, k + 3, k + 2])


## A flat shape on the plane at `at` with the axes `u` (right) and `v` (up): points in order round it, convex.
func poly(at: Vector3, u: Vector3, v: Vector3, pts: Array, c: Color, own := 0.0) -> void:
	var k := _v.size()
	var n := u.cross(v).normalized()
	var col := _col(c, own)
	var turn := 0.0
	for j in pts.size():
		var p: Vector2 = pts[j]
		turn += p.cross(pts[(j + 1) % pts.size()])
		_v.append(at + u * p.x + v * p.y)
		_n.append(n)
		_c.append(col)
	for j in range(1, pts.size() - 1):
		if turn > 0.0:
			_i.append_array([k, k + j + 1, k + j])
		else:
			_i.append_array([k, k + j, k + j + 1])


## A brush stroke: a line of points on a plane with a width at each, square where it starts, drawn out where it ends.
func stroke(at: Vector3, u: Vector3, v: Vector3, pts: Array, wide: Array, c: Color, own := 0.0) -> void:
	for j in pts.size() - 1:
		var a: Vector2 = pts[j]
		var b: Vector2 = pts[j + 1]
		var side := (b - a).normalized().orthogonal()
		poly(at + u.cross(v).normalized() * 0.002 * j, u, v, [a + side * float(wide[j]), b + side * float(wide[j + 1]), b - side * float(wide[j + 1]), a - side * float(wide[j])], c, own)


## A turned shape along the y of `frame`: `profile` is [[radius, height], ...] from the bottom up; `cols` one colour, or
## one for each band of the profile.
func turned(frame: Transform3D, profile: Array, segs: int, cols: Variant, ink := true, own := 0.0) -> void:
	for p in profile.size() - 1:
		var c := _col(cols[p] if cols is Array else cols, own)
		var r0 := float(profile[p][0])
		var y0 := float(profile[p][1])
		var r1 := float(profile[p + 1][0])
		var y1 := float(profile[p + 1][1])
		var slope := Vector2(y1 - y0, r0 - r1).normalized()
		for s in segs:
			var a0 := TAU * s / segs
			var a1 := TAU * (s + 1) / segs
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var k := _v.size()
			_v.append(frame * (d0 * r0 + Vector3.UP * y0))
			_v.append(frame * (d1 * r0 + Vector3.UP * y0))
			_v.append(frame * (d1 * r1 + Vector3.UP * y1))
			_v.append(frame * (d0 * r1 + Vector3.UP * y1))
			var n := (frame.basis * ((d0 + d1).normalized() * slope.x + Vector3.UP * slope.y)).normalized()
			for j in 4:
				_n.append(n)
				_c.append(c)
			_i.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	if ink and inked:
		var b := _hv.size()
		var top := float(profile[-1][1])
		var low := float(profile[0][1])
		for p: Array in profile:
			for s in segs:
				var d := Vector3(cos(TAU * s / segs), 0, sin(TAU * s / segs))
				_hv.append(frame * (d * float(p[0]) + Vector3.UP * float(p[1])))
				_hn.append((frame.basis * (d + Vector3.UP * (((float(p[1]) - low) / maxf(top - low, 0.001)) * 2.0 - 1.0) * 0.7)).normalized())
		for p in profile.size() - 1:
			for s in segs:
				var i0 := b + p * segs + s
				var i1 := b + p * segs + (s + 1) % segs
				_hi.append_array([i0, i1, i1 + segs, i0, i1 + segs, i0 + segs])


## A bent limb (a root, a trunk, a rope) through points with a radius at each.
func limb(pts: Array, radii: Array, segs: int, c: Color, ink := true) -> void:
	for j in pts.size() - 1:
		var a: Vector3 = pts[j]
		var b: Vector3 = pts[j + 1]
		var up := (b - a).normalized()
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		turned(Transform3D(Basis(side, up, side.cross(up)), a), [[radii[j], -0.02], [radii[j + 1], a.distance_to(b) + 0.02]], segs, c, ink)


## See-through light: a quad with an alpha at its first edge (`a0`) and at its last (`a1`), both ways seen.
func glow(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c: Color, a0: float, a1: float) -> void:
	var k := _gv.size()
	_gv.append_array([p0, p1, p2, p3])
	_gc.append_array([Color(c, a0), Color(c, a0), Color(c, a1), Color(c, a1)])
	_gi.append_array([k, k + 1, k + 2, k, k + 2, k + 3])


## A flat round halo facing `n`, brightest in the middle.
func halo(at: Vector3, n: Vector3, r: float, c: Color, a: float) -> void:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized() * r
	var v := n.cross(u.normalized()).normalized() * r
	var k := _gv.size()
	_gv.append(at)
	_gc.append(Color(c, a))
	for s in 10:
		_gv.append(at + u * cos(TAU * s / 10.0) + v * sin(TAU * s / 10.0))
		_gc.append(Color(c, 0.0))
		_gi.append_array([k, k + 1 + s, k + 1 + (s + 1) % 10])


func mist(r: Rect2, y: float, a: float) -> void:
	var k := _mv.size()
	for p: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		_mv.append(Vector3(p.x, y, p.y))
		_mc.append(Color(1, 1, 1, a))
	_mi.append_array([k, k + 1, k + 2, k, k + 2, k + 3])


func water(r: Rect2, y: float) -> void:
	var k := _wv.size()
	for p: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		_wv.append(Vector3(p.x, y, p.y))
	_wi.append_array([k, k + 1, k + 2, k, k + 2, k + 3])


# ---------------------------------------------------------------- the meshes

func _add(parent: Node3D, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, i: PackedInt32Array, m: Material) -> MeshInstance3D:
	if i.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	if not n.is_empty():
		a[Mesh.ARRAY_NORMAL] = n
	if not c.is_empty():
		a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Put it all in the scene under `parent`. `mats`: the floor's materials by "solid", "glow", "mist", "water", "hull".
func commit(parent: Node3D, mats: Dictionary) -> void:
	_add(parent, _v, _n, _c, _i, mats.solid)
	_add(parent, _hv, _hn, PackedColorArray(), _hi, mats.hull)
	_add(parent, _wv, PackedVector3Array(), PackedColorArray(), _wi, mats.water)
	_add(parent, _mv, PackedVector3Array(), _mc, _mi, mats.mist)
	_add(parent, _gv, PackedVector3Array(), _gc, _gi, mats.glow)

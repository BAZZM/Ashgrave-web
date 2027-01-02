extends RefCounted
## What the land's weathers (play_weather.gd) are drawn with: flat cut shapes in the palette's colours with an ink line of
## their own, and the one shader that moves them. Everything is see-through as far as the engine knows, so the whole-screen
## ink pass does not edge the small things, and the order within a mesh is the order it was drawn in.

const INK := Color("#0D0F1A")
const DEEP := Color("#2C3557")
const SLATE := Color("#69768F")
const PAPER := Color("#EFE7D2")
const PINE := Color("#43654C")
const RED := Color("#D23A2A")
const BRASS := Color("#D9A441")
const AMBER := Color("#FFB347")
const JADE := Color("#3FE0B0")
const PINK := Color("#F2BFC8")

## `kind`: how the vertices move.
##   0 a thing adrift: tumbles down the wind inside a box that goes with `at` and wraps round, so it is always full
##   1 a falling stroke (rain, hail): as 0, but laid along its own fall and turned to the eye
##   2 a stroke of wind: a long ribbon that runs along a path with a curl in it, then another somewhere else
##   3 a bouncing ball   4 a thing that grows where it lies   (both: INSTANCE_CUSTOM is when it began and how long it lasts)
##   5 a whirling funnel   6 a flat figure turned to the eye, that walks (UV: which limb, and how high it is hung)
##   7 a curtain of light  8 cloth on a pole: UV.x is how far from the pole  9 as 0, turned to the eye (the mist's bars)
## `gone` is how far the wind has blown since it began, `much` how much of the weather there is (0 to 1).
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
uniform int kind = 0;
uniform vec3 at;
uniform vec3 gone;
uniform vec3 wind = vec3(1.0, 0.0, 0.0);
uniform vec3 box = vec3(40.0, 10.0, 40.0);
uniform float clock = 0.0;
uniform float much = 1.0;
uniform float spin = 1.0;
uniform float face = 1.0;
uniform vec3 back = vec3(0.74, 0.76, 0.86);
uniform vec4 lit : source_color = vec4(1.0, 1.0, 1.0, 0.0);
varying float fade;
varying vec2 uv;
float h1(float n) { return fract(sin(n * 127.1 + 3.7) * 4375.85); }
mat3 turn(vec3 a, float t) {
	float s = sin(t), c = cos(t), o = 1.0 - c;
	return mat3(vec3(o*a.x*a.x+c, o*a.x*a.y+a.z*s, o*a.z*a.x-a.y*s), vec3(o*a.x*a.y-a.z*s, o*a.y*a.y+c, o*a.y*a.z+a.x*s), vec3(o*a.z*a.x+a.y*s, o*a.y*a.z-a.x*s, o*a.z*a.z+c));
}
vec3 gust(float c, vec3 from, vec3 d, float seed, float len) {
	float a = smoothstep(0.52, 0.9, c) * 6.283;
	float big = 0.06 * len * (0.7 + 0.6 * seed);
	return from + d * (c * len * (1.0 - 0.25 * smoothstep(0.5, 0.9, c)) + sin(a) * big) + vec3(0.0, sin(c * 7.0 + seed * 6.0) * 0.035 * len + (1.0 - cos(a)) * big, 0.0)
		+ cross(d, vec3(0.0, 1.0, 0.0)) * sin(c * 4.0 + seed * 9.0) * 0.03 * len;
}
void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v = VERTEX;
	vec3 w;
	fade = 1.0;
	uv = UV;
	if (kind <= 1) {
		float on = smoothstep(0.0, 0.06, much - r.w * 0.94);
		vec3 p = r.xyz * box + gone * (0.75 + 0.5 * h1(r.w * 91.0));
		if (kind == 0) {
			vec3 d = normalize(vec3(wind.x, 0.0001, wind.z));
			p.y += sin(dot(p, d) * 0.16 + r.w * 2.0) * 1.1;
			p += cross(d, vec3(0.0, 1.0, 0.0)) * sin(clock * 0.9 + r.x * 40.0) * 0.5;
		}
		p = mod(p - at + box * 0.5, box) - box * 0.5;
		vec3 q = abs(p) / (box * 0.5);
		on *= 1.0 - smoothstep(0.82, 1.0, max(q.x, max(q.y, q.z)));
		on *= smoothstep(1.2, 3.2, distance(at + p, eye));
		if (kind == 0) {
			vec3 ax = normalize(vec3(h1(r.w * 17.0) - 0.5, 0.35, h1(r.w * 29.0) - 0.5));
			v.z += sin(v.y * 7.0 + clock * 8.0 + r.x * 30.0) * 0.06 * step(0.01, UV.y);
			w = at + p + turn(ax, clock * spin * (0.6 + h1(r.w * 7.0)) + r.y * 40.0) * v * on * (0.75 + 0.5 * h1(r.w * 53.0));
		} else {
			vec3 d = normalize(wind);
			w = at + p + d * v.y * on + normalize(cross(d, eye - at - p)) * v.x * on;
		}
	} else if (kind == 2) {
		float beat = clock * (0.28 + 0.1 * r.y) + r.w;
		float cyc = floor(beat);
		float k = fract(beat);
		float seed = h1(cyc * 3.1 + r.x * 77.0);
		vec3 d = normalize(vec3(wind.x, 0.0, wind.z));
		vec3 side = cross(d, vec3(0.0, 1.0, 0.0));
		float len = 9.0 + 7.0 * seed;
		vec3 from = at - d * (len * 0.6 + 6.0 * (seed - 0.5)) + side * (h1(cyc + r.y * 31.0) - 0.5) * box.z + vec3(0.0, (0.1 + 0.9 * h1(cyc * 1.7 + r.z * 13.0)) * box.y, 0.0);
		float c = UV.x;
		vec3 p0 = gust(c, from, d, seed, len);
		vec3 tan0 = gust(c + 0.01, from, d, seed, len) - p0;
		float win = clamp((c - (k * 1.9 - 0.9)) / 0.9, 0.0, 1.0);
		float fat = pow(sin(win * 3.1416), 0.7) * win * 0.1 * UV.y * step(r.x, much * 1.2);
		w = p0 + normalize(cross(tan0, eye - p0)) * fat * (1.0 + 0.03 * distance(eye, p0));
		fade = smoothstep(2.5, 6.0, distance(eye, p0));
	} else if (kind == 3) {
		float a = (clock - r.x) / r.y;
		float y = a < 0.3 ? (0.3 - a) * 45.0 : a < 0.7 ? sin((a - 0.3) / 0.4 * 3.1416) * 0.6 : sin((a - 0.7) / 0.3 * 3.1416) * 0.18;
		vec3 p = o + vec3(wind.x, 0.0, wind.z) * (a - 0.3) * 0.12 + vec3(0.0, y + 0.06, 0.0);
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), eye - p));
		float st = a < 0.3 ? 2.4 : 1.0;
		w = p + (right * v.x + cross(normalize(eye - p), right) * v.y * st) * r.z * step(0.0, a) * (1.0 - smoothstep(0.9, 1.0, a));
	} else if (kind == 4) {
		float a = (clock - r.x) / r.y;
		float g = smoothstep(0.0, r.z, a) * (1.0 - smoothstep(r.w, 1.0, a));
		w = (MODEL_MATRIX * vec4(v * g * step(0.0, a), 1.0)).xyz;
	} else if (kind == 5) {
		float h = v.y;
		v = turn(vec3(0.0, 1.0, 0.0), -clock * UV.x) * v;
		v.xz *= 0.25 + 0.75 * much;
		v.y *= much;
		v.x += sin(clock * 1.4 + h * 0.7) * h * 0.11;
		v.z += cos(clock * 1.1 + h * 0.6) * h * 0.09;
		w = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	} else if (kind == 6) {
		float s = length(MODEL_MATRIX[1].xyz);
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), eye - o));
		float way = face > 0.5 ? (dot(right, wind) < 0.0 ? -1.0 : 1.0) : 1.0;
		float ph = clock * spin + r.x * 6.283;
		if (abs(UV.x) > 1.5) {
			v.y += sin(ph) * sign(UV.x) * (abs(v.x) - UV.y) * 0.5;
		} else if (abs(UV.x) > 0.5) {
			v.x += sin(ph) * UV.x * (UV.y - v.y) * 0.42;
			v.y += max(cos(ph) * UV.x, 0.0) * (UV.y - v.y) * 0.13;
		} else {
			v.y += abs(cos(ph)) * 0.03 * v.y;
		}
		w = o + (right * v.x * way + vec3(0.0, v.y, 0.0)) * s;
		fade = much * (1.0 - r.y) * smoothstep(0.3 * box.x, box.x, distance(eye, o));
	} else if (kind == 9) {
		vec3 p = r.xyz * box + gone * (0.6 + 0.8 * r.w);
		p = mod(p - at + box * 0.5, box) - box * 0.5;
		vec3 q = abs(p) / (box * 0.5);
		w = at + p + normalize(cross(vec3(0.0, 1.0, 0.0), eye - at - p)) * v.x + vec3(0.0, v.y, 0.0);
		fade = smoothstep(0.0, 0.15, much - r.w * 0.85) * (1.0 - smoothstep(0.7, 1.0, max(q.x, q.z))) * smoothstep(7.0, 20.0, distance(at + p, eye));
	} else if (kind == 7) {
		float x = UV.x;
		v.z += sin(x * 9.0 + clock * 0.25 + r.x * 9.0) * 16.0 + sin(x * 23.0 - clock * 0.4) * 5.0;
		v.y += (sin(x * 6.0 + clock * 0.3) * 7.0 + sin(x * 17.0 + clock * 0.5) * 3.0) * 1.0;
		w = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
		fade = much;
	} else {
		w = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
		float t = UV.x;
		fade = much;
		w += wind * t * 1.0 + vec3(0.0, 1.0, 0.0) * (sin(clock * 7.0 - t * 5.0) * 0.16 * t - t * t * 0.12) + cross(wind, vec3(0.0, 1.0, 0.0)) * sin(clock * 5.3 - t * 4.0) * 0.12 * t;
	}
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}
void fragment() {
	vec3 c = COLOR.rgb;
	float a = COLOR.a * fade;
	if (kind == 0 && !FRONT_FACING) {
		c *= back;
	}
	if (kind == 7) {
		float fold = sin(uv.x * 46.0 + sin(uv.x * 13.0 + clock * 0.3) * 2.0 + clock * 0.35);
		float top = 0.55 + 0.3 * sin(uv.x * 11.0 + clock * 0.2) + 0.2 * fold;
		float band = uv.y < 0.06 ? 1.0 : uv.y < top * 0.45 ? 0.62 : uv.y < top * 0.75 ? 0.34 : uv.y < top ? 0.16 : 0.0;
		c = uv.y < 0.06 ? mix(c, vec3(1.0), 0.55) : c;
		a *= band * (fold > -0.35 ? 1.0 : 0.6) * smoothstep(0.0, 0.12, uv.x) * smoothstep(1.0, 0.88, uv.x);
	}
	ALBEDO = mix(c, lit.rgb, lit.a);
	ALPHA = a;
}
"""


static func shader(name: String) -> String:
	return SHADER if name == "weather" else SHADER.replace("render_mode ", "render_mode fog_disabled, ")


# ---------------------------------------------------------------- the pen

## Shapes one over the other in one mesh. `uv`: what the shader reads (see the kinds).
class Pen:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()

	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, uv := Vector2.ZERO) -> void:
		for p: Vector3 in [a, b, d]:
			v.append(p)
			c.append(col)
			t.append(uv)

	func fill(pts: PackedVector2Array, col: Color, uv := Vector2.ZERO) -> Pen:
		var ix := Geometry2D.triangulate_polygon(pts)
		for i in range(0, ix.size(), 3):
			tri(Vector3(pts[ix[i]].x, pts[ix[i]].y, 0), Vector3(pts[ix[i + 1]].x, pts[ix[i + 1]].y, 0), Vector3(pts[ix[i + 2]].x, pts[ix[i + 2]].y, 0), col, uv)
		return self

	## Filled, with an ink line `line` wide round the outside.
	func inked(pts: PackedVector2Array, col: Color, line: float, uv := Vector2.ZERO, ink := INK) -> Pen:
		for o: PackedVector2Array in Geometry2D.offset_polygon(pts, line, Geometry2D.JOIN_ROUND if line > 0.1 else Geometry2D.JOIN_MITER):
			if not Geometry2D.is_polygon_clockwise(o):
				fill(o, ink, uv)
		return fill(pts, col, uv)

	## A brush stroke through the points, fat in the middle and thin at its ends (`even`: as fat all along).
	func stroke(pts: PackedVector2Array, wide: float, col: Color, uv := Vector2.ZERO, even := false) -> Pen:
		var n := pts.size()
		for i in n - 1:
			var q: Array[Vector3] = []
			for j: int in [i, i + 1]:
				var d := (pts[mini(j + 1, n - 1)] - pts[maxi(j - 1, 0)]).normalized().orthogonal() * wide * 0.5 * (1.0 if even else 0.15 + 0.85 * sin(PI * (j + 0.35) / (n - 0.3)))
				q.append(Vector3(pts[j].x + d.x, pts[j].y + d.y, 0))
				q.append(Vector3(pts[j].x - d.x, pts[j].y - d.y, 0))
			tri(q[0], q[1], q[2], col, uv)
			tri(q[1], q[3], q[2], col, uv)
		return self

	func done() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = t
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


static func pts(a: Array, k := 1.0, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, a.size(), 2):
		out.append(at + Vector2(a[i], a[i + 1]) * k)
	return out


static func round_(at: Vector2, rx: float, ry: float, n := 14) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(at + Vector2(cos(TAU * i / n) * rx, sin(TAU * i / n) * ry))
	return out


## Bands of mist or cloud as a print draws them: long bars with round ends, lying over one another, cut out as one shape.
## rows: [x, y, half length, half height]
static func bank(rows: Array) -> PackedVector2Array:
	var all := PackedVector2Array()
	for r: Array in rows:
		var bar := PackedVector2Array()
		for i in 18:
			var a := TAU * (i + 0.5) / 18.0
			bar.append(Vector2(r[0] + signf(cos(a)) * (r[2] - r[3]) + cos(a) * r[3], r[1] + sin(a) * r[3]))
		if all.is_empty():
			all = bar
			continue
		for m: PackedVector2Array in Geometry2D.merge_polygons(all, bar):
			if not Geometry2D.is_polygon_clockwise(m):
				all = m
				break
	return all


# ---------------------------------------------------------------- the shapes

## One of the small things that blow about, rest or fall. Tinted by the instance's colour where it is white.
static func shape(name: String) -> ArrayMesh:
	var p := Pen.new()
	match name:
		"petal":
			var o := pts([0, -1, 0.5, -0.55, 0.68, 0.1, 0.5, 0.72, 0.2, 0.98, 0, 0.72, -0.2, 0.98, -0.5, 0.72, -0.68, 0.1, -0.5, -0.55], 0.1)
			p.inked(o, Color.WHITE, 0.012, Vector2.ZERO, Color("#5A3550"))
			p.stroke(pts([0, -0.8, 0.03, -0.3, 0, 0.2], 0.1), 0.02, Color("#D98A9C"))
		"blossom":  # a whole one: the gold one that can be picked up, and a few in the storm
			for i in 5:
				var q := PackedVector2Array()
				for s in pts([0, 0, 0.5, 0.5, 0.45, 1.05, 0.16, 1.2, 0, 1.02, -0.16, 1.2, -0.45, 1.05, -0.5, 0.5], 0.13):
					q.append(s.rotated(TAU * i / 5))
				p.inked(q, Color.WHITE, 0.014, Vector2.ZERO, Color("#5A3550"))
			p.fill(round_(Vector2.ZERO, 0.045, 0.045, 8), RED)
		"charm", "page":
			var page := name == "page"
			var wd := 0.2 if page else 0.12
			for lap in 2:
				var g := 0.016 if lap == 0 else 0.0
				for i in 6:
					var y0 := lerpf(-0.34 - g, 0.34 + g, i / 6.0)
					var y1 := lerpf(-0.34 - g, 0.34 + g, (i + 1) / 6.0)
					var uv := Vector2(0, 1)
					p.tri(Vector3(-wd - g, y0, 0), Vector3(wd + g, y0, 0), Vector3(-wd - g, y1, 0), INK if lap == 0 else Color.WHITE, uv)
					p.tri(Vector3(wd + g, y0, 0), Vector3(wd + g, y1, 0), Vector3(-wd - g, y1, 0), INK if lap == 0 else Color.WHITE, uv)
			if page:  # a page of somebody's novel: lines, one of them struck out
				for i in 7:
					p.stroke(pts([-0.15, 0.26 - i * 0.085, -0.03, 0.27 - i * 0.085, 0.14 - 0.05 * (i % 3), 0.255 - i * 0.085]), 0.03, RED if i == 4 else DEEP, Vector2(0, 1))
			else:  # no writing anybody reads: a seal, a spine and the strokes off it
				p.fill(pts([-0.075, 0.2, 0.075, 0.2, 0.075, 0.3, -0.075, 0.3]), RED, Vector2(0, 1))
				p.stroke(pts([0, 0.15, 0.012, 0, -0.008, -0.14, 0.03, -0.29]), 0.042, INK, Vector2(0, 1))
				for s: Array in [[-0.08, 0.09, 0.08, 0.12], [-0.085, 0.0, 0.07, -0.02], [-0.06, -0.1, 0.085, -0.07], [-0.08, -0.22, -0.02, -0.17]]:
					p.stroke(pts([s[0], s[1], (s[0] + s[2]) * 0.5, (s[1] + s[3]) * 0.5 + 0.012, s[2], s[3]]), 0.034, INK, Vector2(0, 1))
		"sprig":  # heather
			p.stroke(pts([-0.16, -0.2, -0.04, 0, 0.02, 0.24]), 0.03, Color("#2E3A46"))
			for i in 9:
				var at := Vector2(-0.05 + 0.008 * i + (0.055 if i % 2 else -0.045), -0.05 + i * 0.035)
				p.inked(round_(at, 0.034, 0.026, 7), Color("#B97BC0") if i % 3 else Color("#E3B7DD"), 0.008, Vector2.ZERO, Color("#2A1C3A"))
		"cap":  # a flat cap, on its own, going somewhere
			p.inked(pts([-0.34, -0.06, -0.33, 0.1, -0.2, 0.2, 0.06, 0.22, 0.26, 0.12, 0.34, 0.0, 0.5, -0.07, 0.42, -0.12, 0.1, -0.1]), Color("#6E6A62"), 0.022)
			p.stroke(pts([-0.2, 0.19, -0.1, 0.05, -0.12, -0.08]), 0.018, DEEP)
			p.stroke(pts([0.06, 0.2, 0.1, 0.05, 0.06, -0.08]), 0.018, DEEP)
			p.stroke(pts([-0.32, 0.03, 0, 0.06, 0.32, 0.01]), 0.018, DEEP)
			p.stroke(pts([0.1, -0.055, 0.3, -0.03, 0.45, -0.08]), 0.02, INK)
			p.fill(round_(Vector2(-0.03, 0.215), 0.035, 0.022, 8), INK)
		"snow":  # a paper-cut snow crystal
			for lap in 2:
				for i in 6:
					var a := TAU * i / 6.0
					var col := SLATE if lap == 0 else Color.WHITE
					var fat := 0.085 if lap == 0 else 0.045
					p.stroke(_spun([0, 0, 0, 0.5], a), fat, col, Vector2.ZERO, true)
					for b: Array in [[0.2, 0.13], [0.34, 0.1]]:
						p.stroke(_spun([-b[1], b[0] + b[1] * 0.9, 0, b[0], b[1], b[0] + b[1] * 0.9], a), fat * 0.85, col, Vector2.ZERO, true)
				p.fill(round_(Vector2.ZERO, 0.13 - 0.03 * lap, 0.13 - 0.03 * lap, 6), SLATE if lap == 0 else Color.WHITE)
			p.fill(round_(Vector2.ZERO, 0.045, 0.045, 6), Color("#9DB6D6"))
		"ember":
			p.fill(pts([0, -0.09, 0.03, 0, 0, 0.09, -0.03, 0]), Color.WHITE)
		"chip":
			p.inked(pts([-0.1, -0.07, 0.03, -0.1, 0.12, 0.01, 0.05, 0.1, -0.08, 0.07]), Color.WHITE, 0.016)
			p.fill(pts([-0.08, 0.07, 0.05, 0.1, 0.0, 0.02]), Color(1.25, 1.25, 1.25))
		"ball":
			p.inked(round_(Vector2.ZERO, 0.085, 0.085, 10), Color.WHITE, 0.02, Vector2.ZERO, DEEP)
			p.fill(round_(Vector2(0.025, -0.025), 0.045, 0.045, 7), Color("#B8C8DC"))
		"streak":
			p.fill(pts([0, -0.75, 0.014, -0.5, 0.02, 0.1, 0, 0.75, -0.02, 0.1, -0.014, -0.5]), Color.WHITE)
		"ring":
			for i in 14:
				if i % 7 == 3:
					continue  # the brush lifted
				var a0 := TAU * i / 14.0
				var a1 := TAU * (i + 1) / 14.0
				var q := [Vector2(cos(a0), sin(a0)), Vector2(cos(a1), sin(a1))]
				p.stroke(PackedVector2Array([q[0] * 0.3, q[1] * 0.3]), 0.035, Color.WHITE, Vector2.ZERO, true)
		"glint":  # four brushed points: here is a thing worth bending down for
			p.fill(pts([0, -0.5, 0.06, -0.06, 0.28, 0, 0.06, 0.06, 0, 0.5, -0.06, 0.06, -0.28, 0, -0.06, -0.06]), Color.WHITE)
		"wind":
			for i in 44:
				for s: Array in [[i, -1, i + 1, -1, i, 1], [i + 1, -1, i + 1, 1, i, 1]]:
					for k in 3:
						p.v.append(Vector3.ZERO)
						p.c.append(Color.WHITE)
						p.t.append(Vector2(s[k * 2] / 44.0, s[k * 2 + 1]))
	return p.done()


static func _spun(a: Array, turn: float, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in pts(a):
		out.append(at + q.rotated(turn))
	return out


## The mist's bars, `n` of a few cuts.
static func mist(n: int) -> ArrayMesh:
	var p := Pen.new()
	var rows: Array = [[[0, 0, 11, 0.8], [5, 1.0, 7, 0.6], [-6, -1.0, 6, 0.6]], [[0, 0, 8, 0.7], [-4, 0.9, 6, 0.5], [6, -0.8, 7, 0.6], [1, 1.6, 4, 0.4]]][n]
	p.fill(bank(rows), Color(0.9, 0.93, 0.95, 0.62))
	for r: Array in rows:  # the brush's own line inside each bar
		p.stroke(pts([r[0] - r[2] * 0.7, r[1] - r[3] * 0.35, r[0], r[1] - r[3] * 0.5, r[0] + r[2] * 0.55, r[1] - r[3] * 0.4]), 0.07, Color(0.41, 0.5, 0.6, 0.5))
	return p.done()


## Who walks in it: a straw hat, a long coat, legs like a heron's and a lantern on a pole. About 12 m.
static func strider() -> ArrayMesh:
	var p := Pen.new()
	var far := Color("#33486A")
	var near := Color("#22304F")
	for leg: Array in [[-1.0, far], [1.0, near]]:
		p.fill(pts([-0.16, 7.2, 0.3, 7.2, 0.34, 3.9, 0.14, 0.25, 0.75, 0.0, -0.25, 0.0, -0.02, 0.4, 0.08, 3.8]), leg[1], Vector2(leg[0], 7.2))
	# the coat, its hem in tatters
	p.fill(pts([-0.55, 9.9, -1.15, 8.2, -1.5, 5.9, -1.05, 6.25, -0.8, 5.5, -0.35, 6.1, 0.05, 5.4, 0.35, 6.1, 0.75, 5.7, 0.85, 8.3, 0.6, 9.9]), near)
	p.stroke(pts([-0.7, 8.9, -1.0, 7.6, -1.15, 6.5]), 0.12, far)
	p.stroke(pts([-0.1, 9.0, -0.25, 7.6, -0.2, 6.5]), 0.12, far)
	p.fill(pts([-0.3, 9.7, -0.35, 10.6, 0.4, 10.6, 0.45, 9.8]), near)
	p.fill(pts([-1.75, 10.25, -0.1, 11.9, 0.1, 11.95, 1.85, 10.2, 0.9, 10.42, -0.9, 10.45]), INK.lerp(near, 0.5))
	p.stroke(pts([0.15, 11.7, 0.7, 10.95, 1.5, 10.35]), 0.07, far)
	# the arm, the pole and the lamp
	p.fill(pts([0.2, 9.6, 0.5, 9.5, 1.75, 8.45, 1.6, 8.1, 0.3, 8.6]), far)
	p.stroke(pts([-0.9, 7.3, 1.5, 8.3, 4.2, 9.9]), 0.13, INK.lerp(near, 0.4), Vector2.ZERO, true)
	p.stroke(pts([4.15, 9.85, 4.15, 9.2]), 0.06, near, Vector2.ZERO, true)
	p.fill(round_(Vector2(4.15, 8.55), 1.3, 1.45), Color(AMBER, 0.2))
	p.fill(round_(Vector2(4.15, 8.55), 0.8, 0.9), Color(AMBER, 0.3))
	lamp(p, Vector2(4.15, 8.55), 1.0)
	return p.done()


static func lamp(p: Pen, at: Vector2, k: float, uv := Vector2.ZERO) -> void:
	p.inked(round_(at, 0.42 * k, 0.56 * k), AMBER, 0.06 * k, uv)
	p.fill(round_(at + Vector2(-0.06, 0.05) * k, 0.22 * k, 0.36 * k), Color("#FFE3A6"), uv)
	for y: float in [-0.25, 0.02, 0.28]:
		p.stroke(pts([-0.38, y, 0, y - 0.05, 0.38, y], k, at), 0.045 * k, Color("#9A5A22"), uv, true)
	p.fill(pts([-0.24, 0.5, 0.24, 0.5, 0.2, 0.66, -0.2, 0.66], k, at), INK, uv)
	p.fill(pts([-0.22, -0.64, 0.22, -0.64, 0.24, -0.5, -0.24, -0.5], k, at), INK, uv)


## A fox at a wedding, facing +x, about 1.8 m: 0 a guest with a lantern, 1 the bride under her parasol.
static func fox(who: int) -> ArrayMesh:
	var p := Pen.new()
	var l := 0.028
	var fur := Color("#C77A3A")
	var bride := who == 1
	p.inked(pts([-0.22, 0.2, -0.5, 0.16, -0.85, 0.34, -1.02, 0.72, -0.94, 0.98, -0.74, 0.78, -0.5, 0.62, -0.2, 0.55]), fur, l)
	p.fill(pts([-0.94, 0.98, -1.02, 0.72, -0.96, 0.58, -0.8, 0.7, -0.74, 0.78]), PAPER)
	var robe := PAPER if bride else DEEP
	p.inked(pts([-0.18, 1.2, -0.3, 0.75, -0.46, 0.0, 0.46, 0.0, 0.28, 0.7, 0.2, 1.2]), robe, l)
	p.fill(pts([0.12, 0.0, 0.46, 0.0, 0.28, 0.7, 0.2, 1.1]), SLATE if not bride else Color("#CFC6B4"))
	p.fill(pts([-0.27, 0.72, 0.27, 0.68, 0.24, 0.88, -0.24, 0.92]), RED if not bride else BRASS)
	# the ear behind, the head with its muzzle, the ear before
	if not bride:
		p.inked(pts([0.0, 1.5, 0.1, 1.9, 0.16, 1.5]), fur.darkened(0.25), l)
	p.inked(pts([-0.16, 1.18, -0.2, 1.42, -0.06, 1.58, 0.1, 1.55, 0.24, 1.42, 0.5, 1.28, 0.49, 1.22, 0.22, 1.17]), PAPER, l)
	p.fill(pts([-0.19, 1.4, -0.06, 1.58, 0.1, 1.55, 0.22, 1.44, 0.02, 1.42]), fur)
	p.inked(pts([-0.17, 1.46, -0.12, 1.94, 0.05, 1.56]), fur, l)
	p.fill(pts([-0.12, 1.52, -0.11, 1.8, 0.0, 1.57]), INK)
	p.stroke(pts([0.08, 1.38, 0.16, 1.36, 0.24, 1.39]), 0.045, INK)
	p.stroke(pts([0.05, 1.3, 0.14, 1.27, 0.2, 1.24]), 0.035, RED)
	p.fill(round_(Vector2(0.49, 1.26), 0.035, 0.03, 7), INK)
	if bride:
		# the white hood over her ears, and a red parasol nobody is holding
		p.inked(pts([-0.26, 1.16, -0.32, 1.5, -0.2, 1.86, 0.06, 1.98, 0.26, 1.8, 0.28, 1.56, 0.06, 1.5, -0.02, 1.2]), PAPER, l)
		p.stroke(pts([0.0, 1.2, 0.05, 2.0, 0.0, 2.9]), 0.05, INK, Vector2.ZERO, true)
		p.inked(pts([-1.1, 2.42, -0.72, 2.78, -0.2, 2.98, 0.2, 2.98, 0.72, 2.78, 1.1, 2.42, 0.55, 2.52, 0.0, 2.44, -0.55, 2.52]), RED, l * 1.3)
		for x: float in [-0.55, 0.0, 0.55]:
			p.stroke(pts([0.0, 2.95, x * 0.7, 2.76, x, 2.5 - 0.04 * absf(x)]), 0.03, INK)
		p.stroke(pts([-0.85, 2.6, -0.3, 2.74, 0.3, 2.74, 0.85, 2.6]), 0.07, PAPER)
	else:
		p.inked(pts([0.0, 1.08, 0.08, 1.14, 0.5, 0.98, 0.52, 0.8, 0.1, 0.86]), robe, l)
		p.stroke(pts([0.44, 0.7, 0.56, 1.2, 0.78, 1.9]), 0.045, INK, Vector2.ZERO, true)
		p.stroke(pts([0.78, 1.88, 0.92, 1.8, 0.92, 1.66]), 0.03, INK, Vector2.ZERO, true)
		p.fill(round_(Vector2(0.92, 1.42), 0.62, 0.66, 18), Color(AMBER, 0.16))
		p.fill(round_(Vector2(0.92, 1.42), 0.38, 0.42, 16), Color(AMBER, 0.26))
		lamp(p, Vector2(0.92, 1.42), 0.42)
	return p.done()


## The hail's own drummer: a cloud, a ring of drums, and somebody squat with horns who has found his calling. About 34 m.
static func drummer() -> ArrayMesh:
	var p := Pen.new()
	var l := 0.28
	for i in 9:
		var a := PI * (-0.08 + 1.16 * i / 8.0)
		var at := Vector2(cos(a) * 9.2, 5.0 + sin(a) * 8.6)
		if i < 8:
			var b := PI * (-0.08 + 1.16 * (i + 1) / 8.0)
			p.stroke(PackedVector2Array([at, Vector2(cos(b) * 9.2, 5.0 + sin(b) * 8.6)]), 0.5, INK, Vector2.ZERO, true)
		p.inked(round_(at, 1.75, 1.75, 18), BRASS, l)
		p.fill(round_(at, 1.35, 1.35, 16), PAPER)
		for k in 3:  # three commas chasing each other
			var q := at + Vector2(0.55, 0).rotated(TAU * k / 3.0 + i)
			p.fill(round_(q, 0.34, 0.34, 9), DEEP)
			p.stroke(PackedVector2Array([q, at + Vector2(0.95, 0).rotated(TAU * k / 3.0 + i + 0.7), at + Vector2(1.0, 0).rotated(TAU * k / 3.0 + i + 1.3)]), 0.3, DEEP)
	var skin := Color("#8A93AE")
	for s: float in [-1.0, 1.0]:  # the arms, and a stick in each fist
		p.stroke(pts([s * 1.6, 8.2, s * 3.4, 8.7, s * 4.3, 10.6]), 1.5, INK, Vector2(2.0 * s, 1.6), true)
		p.stroke(pts([s * 1.6, 8.2, s * 3.4, 8.7, s * 4.3, 10.5]), 1.0, skin, Vector2(2.0 * s, 1.6), true)
		p.stroke(pts([s * 3.6, 10.2, s * 5.6, 12.2]), 0.62, INK, Vector2(2.0 * s, 1.6), true)
		p.stroke(pts([s * 3.7, 10.3, s * 5.5, 12.1]), 0.3, BRASS, Vector2(2.0 * s, 1.6), true)
	p.inked(pts([-2.1, 8.9, -2.9, 6.6, -2.7, 3.6, 2.7, 3.6, 2.9, 6.6, 2.1, 8.9]), skin, l)
	p.stroke(pts([-1.0, 7.5, 0.0, 7.1, 1.0, 7.5]), 0.25, DEEP)
	p.fill(round_(Vector2(0, 5.9), 0.2, 0.28, 7), DEEP)
	p.fill(pts([-2.85, 5.1, 2.85, 5.1, 2.7, 3.6, -2.7, 3.6]), AMBER)
	for x: float in [-1.9, -0.6, 0.7, 1.9]:
		p.stroke(pts([x - 0.2, 5.0, x + 0.2, 4.4, x, 3.8]), 0.4, INK)
	for s: float in [-1.0, 1.0]:
		p.inked(pts([s * 0.6, 11.5, s * 1.5, 11.2, s * 1.55, 13.3]), PAPER, l)
	p.inked(pts([-2.0, 9.0, -2.3, 10.4, -1.5, 11.8, 0, 12.2, 1.5, 11.8, 2.3, 10.4, 2.0, 9.0, 0, 8.3]), skin, l)
	for s: float in [-1.0, 1.0]:
		p.stroke(pts([s * 0.35, 10.5, s * 1.0, 10.9, s * 1.7, 11.2]), 0.5, INK)
		p.fill(round_(Vector2(s * 0.95, 10.35), 0.42, 0.34, 9), AMBER)
		p.fill(round_(Vector2(s * 0.85, 10.35), 0.15, 0.17, 7), INK)
		p.fill(pts([s * 0.7, 9.35, s * 1.15, 9.45, s * 0.95, 10.0]), PAPER)
	p.stroke(pts([-1.4, 9.5, 0, 9.1, 1.4, 9.5]), 0.3, INK)
	var rows := [[0, 1.6, 15, 1.7], [-7, 3.1, 8, 1.3], [8, 3.0, 7, 1.2], [3, 0.0, 10, 1.3], [-6, -0.9, 7, 0.9], [0, 4.0, 4.5, 0.9]]
	p.inked(bank(rows), DEEP.lerp(SLATE, 0.35), 0.35)
	for r: Array in rows:
		p.stroke(pts([r[0] - r[2] * 0.75, r[1] + r[3] * 0.45, r[0], r[1] + r[3] * 0.6, r[0] + r[2] * 0.6, r[1] + r[3] * 0.45]), 0.28, PAPER)
		p.stroke(PackedVector2Array([Vector2(r[0] + r[2] - r[3] * 1.9, r[1] - r[3] * 0.5), Vector2(r[0] + r[2] - r[3] * 0.7, r[1] - r[3] * 0.3), Vector2(r[0] + r[2] - r[3] * 0.8, r[1] + r[3] * 0.35), Vector2(r[0] + r[2] - r[3] * 1.5, r[1] + r[3] * 0.25)]), 0.24, PAPER)
	return p.done()


## A whirl of dust as brushwork: a thin body, short strokes wound up it, each with its ink, puffs about its foot and the
## stones it has picked up.
static func funnel(pale: Color, dark: Color, tall := 7.5) -> ArrayMesh:
	var p := Pen.new()
	var wide_at := func(h: float) -> float: return 0.28 + 2.2 * pow(h / tall, 1.5)
	for k in 8:
		for i in 12:
			var q: Array[Vector3] = []
			for c: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i, k + 1), Vector2i(i + 1, k + 1)]:
				var h := tall * 0.94 * c.y / 8.0
				var r: float = wide_at.call(h) * 0.9
				q.append(Vector3(cos(TAU * c.x / 12.0) * r, h, sin(TAU * c.x / 12.0) * r))
			var col := Color(pale.lerp(dark, 0.3), 0.2)
			p.tri(q[0], q[1], q[2], col, Vector2(2, 0))
			p.tri(q[1], q[3], q[2], col, Vector2(2, 0))
	for i in 19:
		var h0 := tall * (0.02 + 0.05 * i)
		var fast := 7.5 - i * 0.24
		var from := i * 2.4
		var turns := 0.34 + 0.3 * fmod(i * 0.618, 1.0)
		for lap in 2:
			for k in 14:
				var q: Array[Vector3] = []
				for j: int in [k, k + 1]:
					var u := j / 14.0
					var h := h0 + u * tall * 0.05
					var r: float = wide_at.call(h) * (1.0 + 0.16 * sin(i * 1.9))
					var a := from + u * TAU * turns
					# Fat behind its head and drawn out to nothing, as a brush leaves the paper.
					var fat := (0.16 + 0.3 * h / tall) * (0.45 + 0.9 * fmod(i * 0.37, 1.0)) * pow(sin(PI * pow(clampf(u, 0.01, 0.99), 0.6)), 0.8)
					fat = fat * 0.5 + (0.035 if lap == 0 else 0.0)
					q.append(Vector3(cos(a) * r, h - fat, sin(a) * r))
					q.append(Vector3(cos(a) * r, h + fat, sin(a) * r))
				var col: Color = dark if lap == 0 else [pale, pale.lerp(dark, 0.3), pale.lightened(0.35)][i % 3]
				p.tri(q[0], q[1], q[2], col, Vector2(fast, 0))
				p.tri(q[1], q[3], q[2], col, Vector2(fast, 0))
	for i in 9:  # the puffs at its foot
		var a := TAU * i / 9.0
		var at := Vector3(cos(a), 0.12 + 0.2 * fmod(i * 0.7, 1.0), sin(a)) * Vector3(0.9, 1, 0.9)
		var side := Vector3(-sin(a), 0, cos(a))
		for lap in 2:
			var s := 0.24 + 0.2 * fmod(i * 0.43, 1.0) + (0.04 if lap == 0 else 0.0)
			for k in 9:
				p.tri(at, at + (side * cos(TAU * k / 9.0) * 1.4 + Vector3.UP * sin(TAU * k / 9.0)) * s, at + (side * cos(TAU * (k + 1) / 9.0) * 1.4 + Vector3.UP * sin(TAU * (k + 1) / 9.0)) * s, dark if lap == 0 else pale, Vector2(3, 0))
	for i in 15:
		var h := tall * fmod(i * 0.377, 1.0) * 0.9 + 0.2
		var a := i * 2.4
		var r := 0.7 + 2.5 * pow(h / tall, 1.3)
		var at := Vector3(cos(a) * r, h, sin(a) * r)
		var k := 0.1 + 0.13 * fmod(i * 0.61, 1.0)
		var side := Vector3(-sin(a), 0, cos(a))
		for lap in 2:
			var s := k * (1.35 if lap == 0 else 1.0)
			var n: Array[Vector3] = []
			for c: Vector2 in [Vector2(-1, -0.5), Vector2(0.3, -0.9), Vector2(1.1, 0.1), Vector2(0.3, 0.9), Vector2(-0.8, 0.6)]:
				n.append(at + (side * c.x + Vector3.UP * c.y) * s)
			for c in 3:
				p.tri(n[0], n[c + 1], n[c + 2], INK if lap == 0 else SLATE if i % 4 else BRASS, Vector2(5.0 - h * 0.3, 0))
	return p.done()


## A hanging of light, 220 m long and 60 m high about its middle.
static func curtain(col: Color) -> ArrayMesh:
	var p := Pen.new()
	for i in 72:
		for s: Array in [[i, 0, i + 1, 0, i, 1], [i + 1, 0, i + 1, 1, i, 1]]:
			for k in 3:
				p.v.append(Vector3((s[k * 2] / 72.0 - 0.5) * 220.0, s[k * 2 + 1] * 60.0, 0))
				p.c.append(col)
				p.t.append(Vector2(s[k * 2] / 72.0, s[k * 2 + 1]))
	return p.done()


## The bow in the sky at a wedding, in the paints that were to hand. 150 m across its foot.
static func bow() -> ArrayMesh:
	var p := Pen.new()
	var cols := [RED, AMBER, PAPER, Color("#6FA67A"), Color("#4F6FB0")]
	for k in 5:
		for i in 40:
			var q: Array[Vector3] = []
			for j: int in [i, i + 1]:
				for r: float in [75.0 - k * 2.3, 72.7 - k * 2.3]:
					q.append(Vector3(cos(PI * j / 40.0) * r, sin(PI * j / 40.0) * r, 0))
			p.tri(q[0], q[1], q[2], Color(cols[k], 0.5))
			p.tri(q[1], q[3], q[2], Color(cols[k], 0.5))
	return p.done()


## A strip of cloth or paper for a pole, 1 long by `wide`, slit at its end (kind 8 lays it on the wind).
static func tail(col: Color, wide: float) -> ArrayMesh:
	var p := Pen.new()
	for lap in 2:
		for i in 9:
			var g := (wide + 0.035) * 0.5 if lap == 0 else wide * 0.5
			for s: Array in [[i, -1, i + 1, -1, i, 1], [i + 1, -1, i + 1, 1, i, 1]]:
				for k in 3:
					p.v.append(Vector3(0, s[k * 2 + 1] * g, 0))
					p.c.append(INK if lap == 0 else RED if i == 1 else col)
					p.t.append(Vector2(s[k * 2] / 9.0 * (1.02 if lap == 0 else 1.0), 0))
	return p.done()


## What is left behind for somebody to find: drawn flat, stood up to the eye.
static func gift(of: String) -> ArrayMesh:
	var p := Pen.new()
	var l := 0.03
	p.fill(round_(Vector2(0, 0.02), 0.5, 0.07), Color(INK, 0.35))
	match of:
		"petals":
			for i in 5:
				p.inked(_spun([0, 0, 0.1, 0.09, 0.1, 0.24, 0.03, 0.29, 0, 0.24, -0.03, 0.29, -0.1, 0.24, -0.1, 0.09], TAU * i / 5.0, Vector2(0, 0.36)), BRASS, l)
			p.inked(round_(Vector2(0, 0.36), 0.06, 0.06, 8), RED, 0.015)
		"fox":  # a rice cake tied up in a leaf
			p.inked(pts([-0.36, 0.04, 0.36, 0.04, 0.3, 0.3, 0.06, 0.6, -0.06, 0.6, -0.3, 0.3]), PINE, l)
			p.fill(pts([-0.1, 0.36, 0.1, 0.36, 0.05, 0.58, -0.05, 0.58]), PAPER)
			p.stroke(pts([-0.33, 0.2, 0, 0.14, 0.33, 0.2]), 0.07, RED, Vector2.ZERO, true)
			p.stroke(pts([-0.16, 0.34, 0.0, 0.18, 0.16, 0.34]), 0.06, RED)
		"devils":  # one boot
			p.inked(pts([-0.24, 0.04, 0.42, 0.04, 0.44, 0.16, 0.3, 0.27, 0.06, 0.33, 0.08, 0.72, -0.24, 0.72, -0.2, 0.3]), Color("#6B4A33"), l)
			p.fill(pts([-0.24, 0.0, 0.42, 0.0, 0.43, 0.08, -0.24, 0.08]), INK)
			p.fill(pts([-0.24, 0.62, 0.08, 0.62, 0.08, 0.72, -0.24, 0.72]), BRASS)
			for y: float in [0.36, 0.46, 0.55]:
				p.stroke(pts([-0.06, y, 0.07, y + 0.03]), 0.03, PAPER, Vector2.ZERO, true)
		"charms", "pages":
			p.inked(pts([-0.2, 0.03, 0.14, 0.0, 0.24, 0.78, -0.1, 0.82]), PAPER if of == "pages" else Color("#A9F0D6"), l)
			for i in 5:
				p.stroke(pts([-0.1 + i * 0.016, 0.16 + i * 0.12, 0.02 + i * 0.016, 0.18 + i * 0.12, 0.13 + i * 0.016, 0.15 + i * 0.12]), 0.045, RED if i == 4 else INK)
		"bells":  # a heap of hats
			for c: Array in [[-0.34, 0.05, 0], [0.3, 0.05, 1], [-0.05, 0.2, 2], [0.1, 0.38, 0], [-0.02, 0.54, 1]]:
				p.inked(pts([-0.34, -0.04, -0.3, 0.1, -0.1, 0.2, 0.16, 0.18, 0.32, 0.05, 0.44, -0.03, 0.1, -0.07], 1.0, Vector2(c[0], c[1])), [Color("#6E6A62"), Color("#8A7A5E"), SLATE][c[2]], l)
				p.stroke(pts([-0.28, 0.02, 0.02, 0.05, 0.3, 0.02], 1.0, Vector2(c[0], c[1])), 0.025, INK)
		"snow":
			for lap in 2:
				for i in 6:
					var a := TAU * i / 6.0
					var at := Vector2(0, 0.48)
					var col := DEEP if lap == 0 else Color.WHITE
					var fat := 0.12 if lap == 0 else 0.055
					p.stroke(_spun([0, 0, 0, 0.42], a, at), fat, col, Vector2.ZERO, true)
					p.stroke(_spun([-0.13, 0.34, 0, 0.2, 0.13, 0.34], a, at), fat, col, Vector2.ZERO, true)
		"hail":  # it is a turnip
			p.stroke(pts([0, 0.5, -0.1, 0.7, -0.26, 0.86]), 0.13, PINE)
			p.stroke(pts([0, 0.5, 0.04, 0.75, 0.0, 0.96]), 0.14, Color("#5E8A5E"))
			p.stroke(pts([0, 0.5, 0.14, 0.7, 0.28, 0.8]), 0.13, PINE)
			p.inked(pts([0, 0.0, 0.1, 0.07, 0.3, 0.16, 0.38, 0.34, 0.26, 0.5, 0, 0.55, -0.26, 0.5, -0.38, 0.34, -0.3, 0.16, -0.1, 0.07]), PAPER, l)
			p.fill(pts([0.38, 0.34, 0.26, 0.5, 0, 0.55, -0.26, 0.5, -0.38, 0.34, -0.15, 0.39, 0.1, 0.36]), Color("#8A5E8E"))
	return p.done()

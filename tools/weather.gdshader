// The one shader of the land's weathers. tools/weather_shapes.py squeezes it into game/land/weather.bin (run it after a change).
// `kind`: how the vertices move.
//   0 adrift: tumbles down the wind in a box about `at` that wraps round, so it is always full   1 the same, turned to the eye and not seen nearer than `spin` (the mist's bars, hats: those rock)
//   2 a falling stroke: as 0, laid along its fall   3 a stroke of wind: a ribbon that runs along a path with a curl in it, then another elsewhere
//   4 grows where it lies   5 bounces (both: INSTANCE_CUSTOM is when it began, how long it lasts)   6 a whirling funnel
//   7 a flat figure turned to the eye (UV: which limb, and how high it hangs)   8 a curtain of light   9 cloth: UV.x is how far from its pole
// `gone` is how far the wind has blown since it began, `much` how much of the weather there is (0 to 1).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
uniform int kind;
uniform vec3 at;
uniform vec3 gone;
uniform vec3 wind;
uniform vec3 box = vec3(1.0);
uniform vec3 back = vec3(0.8);
uniform float clock;
uniform float much = 1.0;
uniform float spin = 1.0;
varying float fade;
const vec3 UP = vec3(0.0, 1.0, 0.0);
float any(float n) {
	return fract(sin(n * 127.1 + 3.7) * 4375.85);
}
vec3 gust(float c, vec3 d, float k) {
	float a = smoothstep(0.52, 0.9, c) * 6.283;
	return d * (c * 12.0 + sin(a) * k) + UP * (sin(c * 7.0 + k * 9.0) * 0.45 + (1.0 - cos(a)) * k);
}
void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v = mat3(MODEL_MATRIX) * VERTEX;
	vec3 d = normalize(wind + vec3(0.0001));
	fade = 1.0;
	float age = (clock - r.x) / r.y;
	if (kind < 3) {
		vec3 p = r.xyz * box + gone * (0.75 + 0.5 * any(r.w));
		if (kind == 0) {
			p.y += sin(dot(p, d) * 0.16 + r.w * 2.0) * 1.1;
		}
		p = mod(p - at + box * 0.5, box) - box * 0.5;
		vec3 q = abs(p) / box * 2.0;
		o = at + p;
		float far = distance(o, eye);
		float on = smoothstep(0.0, 0.06, much - r.w * 0.94) * (1.0 - smoothstep(0.8, 1.0, max(q.x, max(q.y, q.z)))) * smoothstep(1.2, 3.2, far);
		if (kind == 0) {
			v.z += sin(v.y * 7.0 + clock * 8.0 + r.x * 30.0) * 0.06 * UV.y;
			float a = clock * spin * (0.6 + any(r.x)) + r.y * 40.0;
			vec2 t = vec2(sin(a), cos(a));
			v.xy = mat2(t.yx, vec2(-t.x, t.y)) * v.xy;
			a = a * 0.7 + r.z * 9.0;
			t = vec2(sin(a), cos(a));
			v.xz = mat2(t.yx, vec2(-t.x, t.y)) * v.xz;
			v *= on * (0.75 + 0.5 * r.w);
		} else if (kind == 1) {
			float a = spin < 9.0 ? sin(clock * 3.0 + r.x * 40.0) * 0.6 : 0.0;
			v = normalize(cross(UP, eye - o)) * (v.x * cos(a) - v.y * sin(a)) + UP * (v.x * sin(a) + v.y * cos(a));
			fade = on * smoothstep(spin * (spin < 9.0 ? 0.9 : 0.4), spin, far);
		} else {
			v = (d * v.y + normalize(cross(d, eye - o)) * v.x) * on;
		}
	} else if (kind == 3) {
		float beat = clock * (0.28 + 0.1 * r.y) + r.w;
		float n = floor(beat) + r.x * 77.0;
		float k = 0.5 + 0.7 * any(n);
		vec3 p = gust(UV.x, d, k);
		float win = clamp((UV.x - fract(beat) * 1.9 + 0.9) / 0.9, 0.0, 1.0);
		o = at + p - d * (4.0 + 8.0 * k) + cross(d, UP) * (any(n + 0.3) - 0.5) * box.x + UP * any(n + 0.6) * box.y;
		v = normalize(cross(gust(UV.x + 0.01, d, k) - p, eye - o)) * sin(win * 3.14) * win * UV.y * 0.1 * step(r.x, much * 9.0) * (1.0 + 0.03 * distance(eye, o));
		fade = smoothstep(2.5, 6.0, distance(eye, o)) * 0.75;
	} else if (kind == 4) {
		v *= smoothstep(0.0, r.z, age) * (1.0 - smoothstep(r.w, 1.0, age)) * step(0.0, age);
	} else if (kind == 5) {
		float y = age < 0.3 ? (0.3 - age) * 45.0 : abs(sin((age - 0.3) * 7.85)) * 0.9 * (1.0 - age);
		o += vec3(wind.x, 0.0, wind.z) * (age - 0.3) * 0.12 + UP * (y + 0.06);
		v = (normalize(cross(UP, eye - o)) * v.x + UP * v.y * (age < 0.3 ? 2.0 : 1.0)) * step(0.0, age) * (1.0 - smoothstep(0.9, 1.0, age));
	} else if (kind == 6) {
		float a = clock * UV.x;
		v.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v.xz;
		v *= much;
		v.xz += vec2(sin(clock * 1.4 + v.y * 0.7), cos(clock * 1.1 + v.y * 0.6)) * v.y * 0.1;
	} else if (kind == 7) {
		vec3 side = normalize(cross(UP, eye - o));
		float a = clock * spin + r.x * 6.283;
		float big = length(MODEL_MATRIX[1].xyz);
		float hang = UV.y * big;
		if (abs(UV.x) > 1.5) {
			v.y += sin(a) * UV.x * (abs(v.x) - hang) * 0.25;
		} else {
			v.x += sin(a) * UV.x * (hang - v.y) * 0.42;
			v.y += max(cos(a) * UV.x, 0.0) * (hang - v.y) * 0.13 + abs(cos(a)) * 0.05 * big;
		}
		v = side * v.x * (dot(side, wind) < 0.0 ? -1.0 : 1.0) + UP * v.y;
		fade = much * (1.0 - r.y);
	} else if (kind == 8) {
		v += MODEL_MATRIX[2].xyz * (sin(UV.x * 9.0 + clock * 0.25) * 16.0 + sin(UV.x * 23.0 - clock * 0.4) * 5.0) + UP * (sin(UV.x * 6.0 + clock * 0.3) * 7.0 + sin(UV.x * 17.0 + clock * 0.5) * 3.0);
		fade = much;
	} else {
		float t = UV.x;
		v = UP * UV.y * 0.11 * MODEL_MATRIX[1].y + wind * t + UP * (sin(clock * 7.0 - t * 5.0) * 0.16 - t * 0.12) * t + cross(wind, UP) * sin(clock * 5.3 - t * 4.0) * 0.12 * t;
		fade = much;
	}
	VERTEX = (VIEW_MATRIX * vec4(o + v, 1.0)).xyz;
}
void fragment() {
	ALBEDO = COLOR.rgb * (kind == 0 && !FRONT_FACING ? back : vec3(1.0));
	ALPHA = COLOR.a * fade;
	if (kind == 8) {
		float fold = sin(UV.x * 46.0 + sin(UV.x * 13.0 + clock * 0.3) * 2.0 + clock * 0.35);
		float h = UV.y / (0.55 + 0.3 * sin(UV.x * 11.0 + clock * 0.2) + 0.2 * fold);
		float hem = step(UV.y, 0.06);
		ALBEDO = mix(COLOR.rgb, vec3(1.0), 0.55 * hem);
		ALPHA *= max(hem, h < 0.45 ? 0.62 : h < 0.75 ? 0.34 : h < 1.0 ? 0.16 : 0.0) * (fold > -0.35 ? 1.0 : 0.6) * smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	}
}

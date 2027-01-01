extends RefCounted

## The inked ground of the ink-and-cel look on the desktop tier (Full and High): its shader's source and the ground mesh
## that carries what the shader needs. No class_name and never preloaded: overworld_terrain.gd and mats.gd `load()` it
## when the inked ground is first drawn (Look.ground_inked), so the phone tier holds none of this text
## (docs/PERF_BUDGET.md, "Leaner scripts"). The material itself is made by the library: Look.ground_ink -> Mats.shaded.

const Look := preload("res://scripts/look.gd")
## The same grid as overworld_terrain.gd GROUND_N.
const GROUND_N := 10
## The town's paving follows the north road out of its gate as far as this, the first gate of the Pale Acres (overworld_spots.gd GATES).
const TOWN_END := -40.0

## The inked ground of the cel look on the desktop tier (Look.ground_ink; docs/ART_BIBLE_CEL.md section 7 item 3): the
## land drawn as a background painting. Flat tones with hard edges (worn earth, ash drifts with a lee shadow, damp shores,
## roads), a broken ink line along the road sides, sparse cobbles on the town's streets and clustered ink marks (tufts,
## pebbles, cracks, hatching). All of it is worked out from where the pixel is on the land: no textures, no extra draws.
## Vertex data (`mesh` below): COLOR = the region's ground colour, UV = (shore weight, town
## weight), CUSTOM0-3 = the four road segments nearest the triangle (ax, az, bx, bz; the same on its three corners).
## Every edge is one pixel soft (`aas`, `stroke`) and a mark thinner than a pixel fades out, so nothing shimmers far off.
const CELINK := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform vec3 ink = vec3(0.004, 0.003, 0.003);
uniform vec3 plaza = vec3(0.0, -6.0, 11.0);
uniform float road_w = 2.0;
varying vec3 wp;
varying flat vec4 s0;
varying flat vec4 s1;
varying flat vec4 s2;
varying flat vec4 s3;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	s0 = CUSTOM0;
	s1 = CUSTOM1;
	s2 = CUSTOM2;
	s3 = CUSTOM3;
}
float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
vec2 h2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y);
}
float sg(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / max(dot(d, d), 0.0001), 0.0, 1.0));
}
float aas(float x) {
	return clamp(x / max(fwidth(x), 0.00001) + 0.5, 0.0, 1.0);
}
float stroke(float d, float w, float fw) {
	float g = clamp(length(vec2(dFdx(d), dFdy(d))), 0.0001, fw);
	return clamp((w - d) / g + 0.5, 0.0, 1.0) * clamp(w / g * 1.5, 0.0, 1.0);
}
void fragment() {
	vec2 p = wp.xz;
	float dist = length(VERTEX);
	float fw = max(max(length(dFdx(p)), length(dFdy(p))), 0.0001);
	float near = 1.0 - smoothstep(24.0, 44.0, dist);
	float mid = 1.0 - smoothstep(60.0, 120.0, dist);
	float town = aas(UV.y - 0.5);
	// Roads and the market place: the distance to the nearest of the triangle's segments, with a wandering edge.
	float wobn = vn(p * 0.23 + 11.0);
	float wob = (vn(p * 0.9) - 0.5) * 0.45 + (wobn - 0.5) * 1.0;
	float rd = min(min(sg(p, s0.xy, s0.zw), sg(p, s1.xy, s1.zw)), min(sg(p, s2.xy, s2.zw), sg(p, s3.xy, s3.zw)));
	float re = min(rd - road_w, length(p - plaza.xy) - plaza.z) - wob;
	float road = 1.0 - aas(re);
	// Open ground: worn earth in two steps, ash drifts with a shadow on their lee side, damp ground by the water.
	float n1 = vn(p * 0.12) * 0.62 + vn(p * 0.31 + 7.3) * 0.38;
	float worn = aas(n1 - 0.57);
	float core = aas(n1 - 0.69);
	vec2 q = vec2(p.x * 0.8 + p.y * 0.6, p.y * 0.8 - p.x * 0.6) * vec2(0.06, 0.17);
	float n2 = vn(q) * 0.7 + vn(q * 2.6 + 3.1) * 0.3;
	vec2 qb = q + vec2(0.0, 0.07);
	float drift = aas(n2 - 0.66);
	float lee = aas(vn(qb) * 0.7 + vn(qb * 2.6 + 3.1) * 0.3 - 0.66) * (1.0 - drift);
	float damp = aas(UV.x + (wobn - 0.5) * 0.35 - 0.5);
	float tone = 1.0 - 0.16 * worn - 0.13 * core;
	tone = mix(mix(tone, 1.1, drift), 0.66, lee);
	// A country road is trodden pale (dark where the land itself is pale), with two dark ruts and a dark verge, so that it parts from the field in any region at a
	// walker's distance; the town's streets stay under their cobbles' ink.
	float wild = 1.0 - town;
	float bed = aas(vn(p * 0.5 + 9.0) - 0.56);
	float lift = mix(1.4, 0.88, smoothstep(0.58, 0.68, dot(COLOR.rgb, vec3(0.299, 0.587, 0.114))));  // on limestone and pale sand, the darker way
	float tread = stroke(abs(rd + wob * 0.35 - 0.8), 0.17 + 0.1 * wobn, fw) * aas(vn(p * 0.41 + 20.0) - 0.18);
	tone *= 1.0 - 0.3 * wild * aas(0.35 + 0.5 * wobn - re);
	tone = mix(tone, mix(lift - 0.12 * bed - 0.4 * lift * tread, 0.85 + 0.09 * bed, town), road);
	tone *= 1.0 - 0.3 * damp;
	// The town's ground a step under bone, so its marks and the pale drifts read against it.
	tone *= 1.0 - 0.25 * town;
	// The road's ink edge, broken; cart ruts outside the town.
	float k = stroke(abs(re), 0.022 + 0.03 * wobn, fw) * aas(vn(p * 0.5 + 5.0) - 0.4) * mid;
	float rut = stroke(abs(rd + wob * 0.35 - 0.8), 0.028, fw) * aas(vn(p * 0.41 + 20.0) - 0.6) * (1.0 - town) * near;
	// The town's streets: cobbles as clusters of part-drawn stones, some a tone darker.
	vec2 cs = vec2(0.6, 0.4);
	// Laid along the street: the frame of the cell's nearest road (the market place and open ground keep the land's).
	vec2 sd = s0.x > 9.0e4 ? vec2(1.0, 0.0) : normalize(s0.zw - s0.xy + vec2(0.0001, 0.0));
	vec2 g = vec2(dot(p, sd), dot(p, vec2(-sd.y, sd.x))) / cs;
	g.x += 0.5 * mod(floor(g.y), 2.0);
	vec2 ci = floor(g);
	vec2 fm = (fract(g) - 0.5) * cs;
	vec2 hc = h2(ci);
	vec2 ca = abs(fm) - (cs * 0.5 - 0.11);
	float db = length(max(ca, 0.0)) + min(max(ca.x, ca.y), 0.0) - 0.085;
	float sel = step(hc.x, 0.2 + smoothstep(0.32, 0.78, vn(p * 0.21 + 31.0)) * 0.55);
	float ang = hc.y * 6.283;
	float paved = road * town * sel * (1.0 - smoothstep(14.0, 30.0, dist));
	float cob = stroke(abs(db), 0.013, fw) * step(-0.35, dot(normalize(fm + 0.0001), vec2(cos(ang), sin(ang)))) * paved;
	tone *= 1.0 - 0.09 * paved * step(0.62, hc.y) * (1.0 - aas(db));
	// One mark to a 1.3 m cell at most, in clusters: tufts on open ground, pebbles, cracks and hatching on worn ground.
	vec2 gc = p / 1.3;
	vec2 mi = floor(gc);
	vec2 hj = h2(mi + 5.0);
	float hs = h1(mi + 41.0);
	float have = step(h1(mi + 17.0), mix(0.05, 0.8, smoothstep(0.5, 0.72, vn(mi * 0.37 + 3.0))));
	vec2 o = (fract(gc) - 0.5) * 1.3 - (hj - 0.5) * 0.4;
	ang = hj.x * 6.283;
	vec2 dir = vec2(cos(ang), sin(ang));
	vec2 nrm = vec2(-dir.y, dir.x);
	float bare = max(road, core);
	float kind = hs + step(0.5, bare);
	float dm;
	float wm = 0.02;
	if (kind < 0.55) {
		dm = min(sg(o, vec2(0.0), dir * 0.3 + nrm * 0.03), min(sg(o, nrm * 0.05, nrm * 0.14 + dir * 0.2), sg(o, -nrm * 0.045, dir * 0.17 - nrm * 0.11)));
		wm = 0.024 * (1.0 - 0.75 * clamp(dot(o, dir) / 0.3, 0.0, 1.0));
	} else if (kind < 0.8 || (kind > 1.0 && kind < 1.4)) {
		float r = 0.07 + 0.09 * hj.y;
		vec2 o2 = o - dir * (r + 0.14);
		dm = min(abs(length(o * vec2(1.0, 1.35)) - r) + step(0.0, dot(o, vec2(0.6, 0.8)) + r * 0.3), abs(length(o2) - r * 0.5) + step(0.0, dot(o2, vec2(0.6, 0.8))));
	} else if (kind < 1.0 || kind > 1.75) {
		dm = min(sg(o, -dir * 0.22, dir * 0.22), min(sg(o, nrm * 0.07 - dir * 0.15, nrm * 0.07 + dir * 0.18), sg(o, -nrm * 0.07 - dir * 0.09, -nrm * 0.07 + dir * 0.14)));
		wm = 0.016;
	} else {
		vec2 b1 = -dir * 0.1 + nrm * 0.09;
		vec2 b2 = dir * 0.14 - nrm * 0.07;
		dm = min(sg(o, -dir * 0.4, b1), min(sg(o, b1, b2), sg(o, b2, dir * 0.4 + nrm * 0.06)));
	}
	// Under the camera a mark is drawn finer and lighter: at full weight it out-shouts the figures.
	float close = smoothstep(2.5, 11.0, dist);
	float mark = stroke(dm, wm * mix(0.55, 1.0, close), fw) * have * near * mix(0.7, 1.0, close);
	k = max(max(k, mark), max(cob, rut * 0.45));
	ALBEDO = mix(COLOR.rgb * tone, ink, clamp(k, 0.0, 1.0) * mix(0.52, 0.86, close));
	ROUGHNESS = 0.0;
}
"""

## A road through land in full colour is bare earth, not a brighter strip of the grass (Playtest 15: Wharrdale's and every healed region's roads were
## lime green, the healed Delf's and Malhollow's near white). EARTH is that earth's colour at a brightness of 1; the road's own brightness is held
## near 0.52 whatever the land's is, so it is a step lighter than grass and a step darker than limestone.
const EARTH := "vec3(1.12, 0.99, 0.76)"


## CELINK with earth roads where the ground mesh asks for them (COLOR.a below 1). A program of its own, so that land with none of them is drawn with the
## very shader it had; where COLOR.a is 1 the two draw alike, and no seam shows between their chunks.
static func earth() -> String:
	var s := CELINK.replace("COLOR.rgb", "land")
	s = s.replace("	float wild = 1.0 - town;", "	float wild = 1.0 - town;\n	float e = (1.0 - COLOR.a) * road * wild;\n	float lum = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));\n	vec3 land = mix(COLOR.rgb, lum * %s, 0.88 * e);" % EARTH)
	return s.replace("	float tread =", "	lift = mix(lift, clamp(0.52 / max(lum, 0.01), 0.72, 1.3), e);\n	float tread =").replace("0.4 * lift * tread", "mix(0.4, 0.3, e) * lift * tread")


## Whether region `b`'s roads are earth: Wharrdale's (never drained of its colour), Malhollow's (its limestone is as pale as a trodden road), and any
## region's once it is less booky.
static func _earthy(b: String) -> bool:
	return b == "dale" or b == "cove" or Land.HEAL.has(b) and int(Land.booky.get(b, 0)) > 0


## The ground mesh of the cel look's inked ground (Mats.CELINK, desktop tier): the same heights; COLOR = the region's own
## ground colour (the shader draws the mottling, the roads and the shore, each with a hard edge), UV = (shore weight, 1 in
## the town), and CUSTOM0-3 = the four road segments nearest each grid cell (ax, az, bx, bz), the same on all the corners
## of its two triangles, so the shader measures the road's edge per pixel. For that the triangles share no vertices.
static func mesh(origin: Vector2) -> ArrayMesh:
	var n := GROUND_N
	var step := Land.CHUNK / n
	var segs := Land.road_segments_near(Rect2(origin, Vector2(Land.CHUNK, Land.CHUNK)), 6.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var bare := false
	for iz in n + 1:
		for ix in n + 1:
			var x := origin.x + ix * step
			var z := origin.y + iz * step
			var b := Land.biome(x, z)
			var wd := minf(Land.water_dist(x, z) - 5.0, Land.lake_dist(x, z) - Land.LAKE_R + 3.0)
			var col := Look.tint(Land.healed(b, Land.BIOMES[b].ground), "ground", false, b)
			if _earthy(b):
				col.a = 0.0
				bare = true
			st.set_color(col)
			var paved := 1.0 if b == "village" else 0.0
			if x == 0.0 and z > TOWN_END and z < -20.0:
				paved = 1.0
			elif absf(x) <= 4.0 and z >= TOWN_END and z < -20.0:
				paved = maxf(paved, 0.4)  # half way down to this lies beside the road: the grass keeps its own tone
			st.set_uv(Vector2(smoothstep(3.0, 0.0, wd) if wd < 3.0 else 0.0, paved))
			st.add_vertex(Vector3(x, Land.height_in(x, z, b), z))
	for iz in n:
		for ix in n:
			var a := iz * (n + 1) + ix
			for idx in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(idx)
	st.generate_normals()
	var src := st.commit_to_arrays()
	var index: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var sn: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var sc: PackedColorArray = src[Mesh.ARRAY_COLOR]
	var su: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var count := index.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	verts.resize(count)
	norms.resize(count)
	cols.resize(count)
	uvs.resize(count)
	var cust: Array[PackedFloat32Array] = []
	for c in 4:
		var f := PackedFloat32Array()
		f.resize(count * 4)
		f.fill(1.0e5)
		cust.append(f)
	var cells := {}
	for t in range(0, count, 3):
		var mid := (sv[index[t]] + sv[index[t + 1]] + sv[index[t + 2]]) / 3.0
		var cell := Vector2i(floori((mid.x - origin.x) / step), floori((mid.z - origin.y) / step))
		if not cells.has(cell):
			# The cell's nearest four segments, nearest first (a road's edge is at most 3 m from its middle line).
			var centre := origin + (Vector2(cell) + Vector2(0.5, 0.5)) * step
			var near: Array = []
			for seg in segs:
				var a: Vector2 = seg[0]
				var d: Vector2 = seg[1] - a
				var dist := centre.distance_to(a + d * clampf((centre - a).dot(d) / d.length_squared(), 0.0, 1.0))
				if dist < step * 0.71 + 3.2:
					near.append([dist, seg])
			near.sort_custom(func(l: Array, r: Array) -> bool: return l[0] < r[0])
			cells[cell] = near.slice(0, 4)
		var own: Array = cells[cell]
		for j in 3:
			var i := index[t + j]
			verts[t + j] = sv[i]
			norms[t + j] = sn[i]
			cols[t + j] = sc[i]
			uvs[t + j] = su[i]
			for c in own.size():
				var seg: Array = own[c][1]
				cust[c][(t + j) * 4] = seg[0].x
				cust[c][(t + j) * 4 + 1] = seg[0].y
				cust[c][(t + j) * 4 + 2] = seg[1].x
				cust[c][(t + j) * 4 + 3] = seg[1].y
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var flags := 0
	for c in 4:
		arr[Mesh.ARRAY_CUSTOM0 + c] = cust[c]
		flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + c * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	if bare and not segs.is_empty():
		mesh.set_meta(&"earth", true)
	return mesh

extends RefCounted
## What BOOOKINESS does to the land itself (desktop tier, cel look; Kit.heal). In a booky region a share of the trees
## stands bare, lanterns and shrines by the roads are out, their paper charms torn, and ink mist lies on the ground. As the
## region calms the same lanterns light, the same charms are whole and the same trees come into leaf, then blossom.
## A chunk keeps a list of these things (`chunk.heal`) and `show` draws it again, on its own, when a level changes.
## Which thing changes at which level is picked by its place, so a level only ever adds to the last. Nothing here moves
## an obstacle or uses the chunk's random numbers.

const Spots := preload("res://scripts/overworld_spots.gd")
const Dress := preload("res://scripts/overworld_dress.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Look := preload("res://scripts/look.gd")
const MeshKit := preload("res://scripts/mesh_kit.gd")

const SHARE := 0.55  # of the broadleaf trees
const PINES := 0.3  # of the pines: bare in a booky region, green again after, never in blossom
const STEP := 19.0  # between two things by a road
const SIDE := 3.1  # from the middle of the road
const KERBS := 46
const KERB_FROM := -45.0  # past Ballusbag's red gate, to short of the tower's own ground
const BARK := Color("#4A4157")
const BLOSSOM := Color("#D9B3BC")
const OUT := Color("#3C4263")  # a lantern that is out
const OLD_PAPER := Color("#8F8A93")
const MIST_INK := Color("#2B2350")

## Everything see-through that lies on the ground of a chunk is one mesh: UV2.x says what (0 ink mist, 1 lantern light,
## 2 fallen petals), UV runs from the middle (0) to the rim (1) of a patch.
const GROUND := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
varying vec3 at;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	at = VERTEX;
}
void fragment() {
	float rim = 1.0 - smoothstep(0.15, 1.0, length(UV));
	ALBEDO = COLOR.rgb;
	float a;
	if (UV2.x < 0.5) {
		vec2 p = at.xz * 0.34 + at.y * 0.7 + vec2(TIME * 0.09, TIME * 0.05);
		// Drawn, as the clouds are: two flat tones with an edge.
		float d = (soft(p) * 0.65 + soft(p * 2.3 - TIME * 0.07) * 0.35) * (0.35 + 0.65 * rim) * 1.5;
		a = 0.55 * smoothstep(0.42, 0.46, d) + 0.45 * smoothstep(0.58, 0.62, d);
		a *= smoothstep(2.0, 7.0, length((VIEW_MATRIX * MODEL_MATRIX * vec4(at, 1.0)).xyz));
	} else if (UV2.x < 1.5) {
		a = rim * rim * (0.94 + 0.06 * sin(TIME * 5.0 + at.x));
	} else {
		vec2 c = at.xz * 3.4;
		vec2 i = floor(c);
		vec2 o = fract(c) - 0.5 - (vec2(hash(i), hash(i + 7.0)) - 0.5) * 0.5;
		a = step(length(o * vec2(1.0, 1.7)), 0.2) * step(hash(i + 3.0), rim * 0.8);
	}
	ALPHA = a * COLOR.a;
}
"""

static var _sites: Array = []
static var _trees := {}


## A number from 0 to 1 that belongs to a place.
static func _luck(p: Vector2, salt: float) -> float:
	return fposmod(sin(p.x * 12.9898 + p.y * 78.233 + salt) * 43758.5453, 1.0)


# ---------------------------------------------------------------- what a chunk holds

static func _list(chunk: Dictionary) -> Dictionary:
	if not chunk.has("heal"):
		chunk.heal = {"trees": [], "sites": [], "mist": [], "node": null}
	return chunk.heal


## Takes a tree out of the scatter if it is one that changes (overworld_terrain.gd _place).
static func takes(chunk: Dictionary, key: String, leaf: Color, p: Vector2, spin: float, size: float) -> bool:
	if _luck(p, 1.0) >= (PINES if key.begins_with("pine") else SHARE):
		return false
	_list(chunk).trees.append([key, leaf, p, spin, size])
	return true


## A waymark in the wood, whose lantern is out or lit with the rest (overworld_dress.gd accent).
static func waymark(chunk: Dictionary, p: Vector2, spin: float, size: float) -> void:
	_list(chunk).sites.append({"kind": "waymark", "p": p, "yaw": spin, "size": size})


## The rest of what a chunk holds, and the first drawing of it.
static func finish(job: Dictionary) -> void:
	var box := Rect2(job.origin, Vector2(Land.CHUNK, Land.CHUNK))
	var l := _list(job.chunk)
	for s in sites():
		if box.has_point(s.p):
			l.sites.append(s)
			for x: float in ([-ROPE_HALF, ROPE_HALF] if s.kind == "rope" else [0.0]):
				var o: Vector2 = s.p + Vector2(cos(s.yaw), -sin(s.yaw)) * x
				job.chunk.obstacles.append(Vector3(o.x, o.y, 0.3))
	for w in Spots.WAYSIDE:
		if w[0] == "wild_shrine" and box.has_point(Vector2(w[1], w[2])):
			l.sites.append({"kind": "shrine", "p": Vector2(w[1], w[2]), "yaw": deg_to_rad(w[3]), "size": w[4]})
	for i in KERBS:  # low limewashed stones down both sides of the tower road, so its line is seen ahead; nobody trips on one
		var side := 1.0 if i % 2 else -1.0
		var p := Vector2(side * (2.75 + 0.3 * _luck(Vector2(i, 3), 5.0)), KERB_FROM - 3.3 * i)
		if box.has_point(p) and not Spots.taken(p):
			l.sites.append({"kind": "kerb", "p": p, "yaw": i * 2.4, "size": 0.85 + 0.4 * _luck(p, 6.0)})
	for i in 4:
		var p: Vector2 = box.position + Vector2(_luck(box.position, 10.0 + i), _luck(box.position, 20.0 + i)) * Land.CHUNK
		if Land.in_bounds(p.x, p.y) and Land.HEAL.has(Land.biome(p.x, p.y)) and Land.water_dist(p.x, p.y) > 9.0 and Land.lake_dist(p.x, p.y) > Land.LAKE_R + 5.0:
			l.mist.append(p)
	show(job.chunk, job.root)


const ROPE_HALF := 4.2  # half the width a lantern rope spans


## The things by the country roads, all of them: [what, where, which way it faces].
static func sites() -> Array:
	if not _sites.is_empty():
		return _sites
	var n := 0
	for road in Land.ROADS.slice(0, 7):
		var left := STEP
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			var way := (b - a).normalized()
			var across := Vector2(-way.y, way.x)
			while left < a.distance_to(b):
				var mid := a + way * left
				left += STEP
				n += 1
				var kind: String = ["toro", "charm", "toro", "rope"][n % 4]
				var side := 1.0 if n % 2 else -1.0
				if kind == "rope":
					if _free(mid + across * ROPE_HALF, 3.4) and _free(mid - across * ROPE_HALF, 3.4) and mid.distance_to(Land.VILLAGE) > Land.VILLAGE_R + 8.0:
						_sites.append({"kind": kind, "p": mid, "yaw": atan2(-across.y, across.x)})
						continue
					kind = "toro"
				var p := mid + across * SIDE * side
				if _free(p, 2.6):
					var face := -across * side  # toward the road
					_sites.append({"kind": kind, "p": p, "yaw": atan2(face.x, face.y)})
			left -= a.distance_to(b)
	return _sites


static func _free(p: Vector2, road: float) -> bool:
	if not Land.HEAL.has(Land.biome(p.x, p.y)) or Land.road_dist(p.x, p.y) < road or Land.on_bridge(p.x, p.y) or Spots.taken(p):
		return false
	if Land.water_dist(p.x, p.y) < 6.5 or Land.lake_dist(p.x, p.y) < Land.LAKE_R + 2.0 or p.distance_to(Land.VILLAGE) < Land.WALL_R + 5.0 or p.distance_to(Land.TOWER_GATE) < 14.0:
		return false
	for g in Spots.GATES:
		if p.distance_to(Vector2(g[1], g[2])) < 6.0:
			return false
	for pl in Land.PLACES:
		if p.distance_to(pl.pos) < float(pl.r) + 1.5:
			return false
	return true


# ---------------------------------------------------------------- drawing

## Draws a chunk's list as its regions stand now, in place of what was drawn before.
static func show(chunk: Dictionary, root: Node3D) -> void:
	var l := _list(chunk)
	if l.node != null and is_instance_valid(l.node):
		l.node.queue_free()
	var n := Node3D.new()
	root.add_child(n)
	l.node = n
	var g := [PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array()]
	var solid: Array = []
	var shine: Array = []
	for s in l.sites:
		var h := Land.heal(Land.biome(s.p.x, s.p.y))
		var well := h > 0.0 and _luck(s.p, 2.0) <= h
		var at := Transform3D(Basis(Vector3.UP, s.yaw).scaled(Vector3.ONE * float(s.get("size", 1.0))), Vector3(s.p.x, Land.height(s.p.x, s.p.y), s.p.y))
		if s.kind == "shrine":
			if h > 0.0:
				Kit._part(n, Spots.drawn_mesh("wild_shrine_light"), Vector3.ZERO, null).transform = at
				_patch(g, 1, s.p, 3.0, 0.1, Color(Spots.JADE, 0.3))
			continue
		_piece(s.kind, well)
		solid.append(["heal_%s_%s" % [s.kind, well], at])
		if well and not s.kind in ["charm", "kerb"]:
			shine.append(["heal_%s_light" % s.kind, at])
			_patch(g, 1, s.p, 5.0 if s.kind == "rope" else 3.6, 0.1, Color(Spots.EMBER, 0.42))
	if not solid.is_empty():
		Spots.add(n, solid)
	if not shine.is_empty():
		var mi := Kit._part(n, Dress.props_mesh(shine), Vector3.ZERO, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_draw_trees(n, l.trees, g)
	for p: Vector2 in l.mist:
		var h := Land.heal(Land.biome(p.x, p.y))
		if h < 0.6:
			for i in 3:
				_patch(g, 0, p, 12.0 - i * 1.6, 0.25 + 0.5 * i, Color(MIST_INK.lightened(0.07 * i), 0.6 * (1.0 - h * 1.5)))
	if not (g[0] as PackedVector3Array).is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g[0]
		arr[Mesh.ARRAY_COLOR] = g[1]
		arr[Mesh.ARRAY_TEX_UV] = g[2]
		arr[Mesh.ARRAY_TEX_UV2] = g[3]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Mats.shaded("healground", {}, "land|healground")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 90.0
		n.add_child(mi)


static func _draw_trees(n: Node3D, trees: Array, g: Array) -> void:
	var sets := {}
	for t in trees:
		var p: Vector2 = t[2]
		var b := Land.biome(p.x, p.y)
		var h := Land.heal(b)
		var luck := _luck(p, 3.0)
		# In leaf a third at a time; in blossom one in four at the second level, all but a few at the last.
		var state := "bare" if h <= 0.0 or luck > h else "leaf"
		if not (t[0] as String).begins_with("pine") and (h > 0.9 and luck < 0.85 or h > 0.6 and luck < 0.25):
			state = "blossom"
			_patch(g, 2, p, 3.8 * float(t[4]), 0.09, Color(BLOSSOM.lightened(0.2), 0.9))
		var key: String = state + "|" + t[0]
		if not sets.has(key):
			sets[key] = [[], []]
		var size: float = t[4]
		sets[key][0].append(Transform3D(Basis(Vector3.UP, t[3]).scaled(Vector3.ONE * size), Vector3(p.x, Land.height(p.x, p.y) - 0.05, p.y)))
		sets[key][1].append(Look.tint(t[1], "leaf", false, b).lerp(Mats.CEL_LEAF, Kit.LEAF_LIFT) if state == "leaf" else Color.WHITE.darkened(0.14 * _luck(p, 4.0)))
	for key: String in sets:
		var own := key.get_slice("|", 0) != "leaf"
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _tree(key.get_slice("|", 1), key.get_slice("|", 0)) if own else Kit.mesh(key.get_slice("|", 1))
		mm.instance_count = sets[key][0].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, sets[key][0][i])
			mm.set_instance_color(i, sets[key][1][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Kit.near_mat(mm.mesh, Kit.baked_mat() if own else Kit.mat("mm_leaf", Color.WHITE, 0.9, 0.0, true))
		mi.material_overlay = Kit.tree_hull(mm.mesh)
		n.add_child(mi)


## The tree `key` of Dress.TREES in blossom, or bare: the same limbs, forking to where its foliage would be.
static func _tree(key: String, state: String) -> ArrayMesh:
	var name := key + state
	if _trees.has(name):
		return _trees[name]
	var spec: Dictionary = Dress.TREES[key]
	if state == "bare":
		var limbs: Array = spec.limbs.duplicate()
		var i := 0
		for c in spec.get("clumps", []):
			var at: Vector3 = c[0]
			var r: Vector3 = c[1]
			var from := Vector3.ZERO
			for l in spec.limbs:
				var tip: Vector3 = l[0][-1]
				if from == Vector3.ZERO or tip.distance_to(at) < from.distance_to(at):
					from = tip
			var knee := from.lerp(at, 0.6) + Vector3(0, 0.12, 0)
			limbs.append([[from, knee, at + Vector3(0, r.y * 0.35, 0)], 0.075, 0.025])
			for k in 3:
				var a := i * 1.9 + k * 2.2
				var out := Vector3(cos(a) * r.x, 0, sin(a) * r.z)
				limbs.append([[knee, knee + out * 0.45 + Vector3(0, 0.22, 0), knee + out * 0.85 + Vector3(0, 0.1 + 0.3 * (k % 2), 0)], 0.045, 0.015])
			i += 1
		for t in spec.get("tiers", []):  # a pine: broken stubs down its trunk
			for k in 3:
				var a := i * 1.3 + k * 2.1
				var out := Vector3(cos(a), 0, sin(a)) * float(t[1]) * (0.75 if k else 0.4)
				var foot: Vector3 = t[0] + Vector3(0, 0.3 * k, 0)
				limbs.append([[foot, foot + out * 0.6 + Vector3(0, 0.02, 0), foot + out + Vector3(0, -0.22, 0)], 0.06, 0.018])
			i += 1
		spec = {"limbs": limbs}
	var keep := MeshKit.keep_arrays
	MeshKit.keep_arrays = true  # what a merge is made of
	_trees[name] = Dress.grown(spec, BARK, BLOSSOM)
	MeshKit.keep_arrays = keep
	if state == "bare":
		Dress._trees[_trees[name]] = 0.02
	return _trees[name]


## A patch of `r` metres lying on the ground at `p`, `up` above it.
static func _patch(g: Array, what: int, p: Vector2, r: float, up: float, col: Color) -> void:
	var rings := 5 if r > 6.0 else 4
	var segs := 14
	var grid: Array = []
	for i in rings + 1:
		for k in segs + 1:
			var d := Vector2.from_angle(TAU * k / segs) * (float(i) / rings)
			var q := p + d * r
			grid.append([Vector3(q.x, Land.height(q.x, q.y) + up, q.y), d])
	for i in rings:
		for k in segs:
			var a := i * (segs + 1) + k
			for c in ([a, a + segs + 1, a + segs + 2, a, a + segs + 2, a + 1] if i > 0 else [a, a + segs + 1, a + segs + 2]):
				g[0].append(grid[c][0])
				g[1].append(col)
				g[2].append(grid[c][1])
				g[3].append(Vector2(what, 0))


# ---------------------------------------------------------------- the pieces

static func _new() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector3Array()]


## Makes the piece `kind` as Dress props: lit and whole ("heal_<kind>_true", what shines in it "heal_<kind>_light") or not.
static func _piece(kind: String, well: bool) -> void:
	var name := "heal_%s_%s" % [kind, well]
	if Dress._props.has(name):
		return
	var o := _new()
	match kind:
		"toro":
			Spots._toro(o, Vector3.ZERO)
			Spots._boulder(o, Vector3(0.42, -0.02, 0.2), Vector3(0.24, 0.16, 0.2), Spots.STONE_DARK, 1.0, Spots.MOSS)
			if not well:  # out, and leaning
				o = _turned(o, Vector3(5, 0, 9))
		"charm":
			if well:
				Spots._land(o, "charm")
			else:
				_torn(o)
		"rope":
			_span(o, well)
		"waymark":
			Spots._land(o, "waymark")
		"kerb":
			Spots._boulder(o, Vector3(0, -0.04, 0), Vector3(0.2, 0.52, 0.17), Spots.PAPER, 3.0, Spots.PAPER.lightened(0.3))
	if not kind in ["charm", "kerb"]:
		var light := _new()
		o = _split(o, light, well)
		if well:
			Dress._props["heal_%s_light" % kind] = light
	Dress._props[name] = o


static func _turned(o: Array, deg: Vector3) -> Array:
	var t := Transform3D(Basis.from_euler(deg * (PI / 180.0)), Vector3.ZERO)
	return [t * (o[0] as PackedVector3Array), t * (o[1] as PackedVector3Array), o[2], t * (o[3] as PackedVector3Array)]


## Takes the triangles in a lantern's colours out of `o` into `light`, or paints them as out.
static func _split(o: Array, light: Array, lit: bool) -> Array:
	var rest := _new()
	var pale := Spots.EMBER.lerp(Color.WHITE, 0.2)
	for i in range(0, o[0].size(), 3):
		var glows := true
		for k in 3:
			var c: Color = o[2][i + k]
			glows = glows and (c.is_equal_approx(Spots.EMBER) or c.is_equal_approx(pale))
		for k in 3:
			var to: Array = light if glows and lit else rest
			for j in 4:
				to[j].append(OUT if j == 2 and glows and not lit else o[j][i + k])
	return rest


## A post of charms left to rot: leaning, its rope slack, two strips left and those torn.
static func _torn(o: Array) -> void:
	Spots._bar(o, [Vector3(0, -0.2, 0), Vector3(0.1, 0.8, 0), Vector3(0.24, 1.52, 0.03)], 0.075, 0.06, Spots.OAK.darkened(0.45), 8)
	Spots._bar(o, [Vector3(-0.3, 1.46, 0), Vector3(0.22, 1.38, 0), Vector3(0.7, 1.12, 0)], 0.045, 0.04, Spots.OAK.darkened(0.45), 7)
	_strip(o, Vector3(-0.14, 1.4, 0.05), 0.34, 7.0)
	_strip(o, Vector3(0.52, 1.18, 0.05), 0.22, -14.0)
	Spots._block(o, Vector3(0.45, 0.03, 0.4), Vector3(0.16, 0.025, 0.4), OLD_PAPER, Vector3(3, 50, 0), OLD_PAPER, 0.01)


## A charm hung from `at`, torn across: its two halves end at different lengths.
static func _strip(o: Array, at: Vector3, l: float, turn: float) -> void:
	for s in [-1.0, 1.0]:
		var h := l * (1.0 if s > 0.0 else 0.62)
		Spots._block(o, at + Vector3(0.04 * s, -h * 0.5, 0), Vector3(0.085, h, 0.02), OLD_PAPER, Vector3(0, 0, turn), OLD_PAPER, 0.01)


## Two bent poles and a straw rope over the road, with three lanterns and paper charms.
static func _span(o: Array, well: bool) -> void:
	for s in [-1.0, 1.0]:
		var x: float = ROPE_HALF * s
		Spots._bar(o, [Vector3(x, -0.7, 0), Vector3(x + 0.12 * s, 2.2, 0), Vector3(x - 0.1 * s, 4.5, 0)], 0.12, 0.08, Spots.OAK if well else Spots.OAK.darkened(0.45), 8)
		Spots._boulder(o, Vector3(x + 0.16, -0.05, 0.16), Vector3(0.34, 0.3, 0.3), Spots.STONE, 2.0 + s, Spots.MOSS)
	var a := Vector3(-ROPE_HALF + 0.1, 4.35, 0)
	var c := Vector3(ROPE_HALF - 0.1, 4.35, 0)
	var sag := 0.35 if well else 0.8
	Spots._rope(o, a, c, sag, 8 if well else 0, 0.05)
	for i in ([1, 2, 3] if well else [1, 3]):
		var t: float = i / 4.0
		Spots._lantern(o, a.lerp(c, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0), 0.24)
	if not well:
		_strip(o, Vector3(-0.7, 3.52, 0.06), 0.42, 5.0)
		_strip(o, Vector3(1.0, 3.55, 0.06), 0.3, -8.0)


# ---------------------------------------------------------------- the foes

const MASK := Color("#FF4B2E")  # what shines in the mask of a foe that will come for you
const MASK_OUT := Color("#2A2430")
## Ink breath by moonlight: paler than any foe's cloth and than the ground in shadow, so the dark figure is cut out against it. (It was near
## black until Playtest 13, and a Field Thrall sank into the field at a walker's distance.)
const SHADE := Color("#6E689C")
const CORE := Color("#191231")
const SHADE_EDGE := Color("#A098C4")
## On pale stone the breath is ink itself: there the pale one was a halo round a Stone Brute, as light as the ground.
const PALE := ["quarry", "cove", "brim"]
const CORE_EDGE := Color("#43307F")

## The ink shadow that stands behind a foe: its own shape (the ink line's mesh) pushed out in slow tongues that climb, set
## back behind the figure, so nothing floats free of it. Two flat tones, the tips paler.
const FOE_SHADE := """
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 ink : source_color;
uniform vec3 edge : source_color;
uniform float reach = 0.2;
uniform float back = 0.45;
varying float tip;
float wave(vec3 p) {
	return 0.5 + 0.25 * sin(p.y * 9.0 + p.x * 4.0 + 1.3 * sin(p.z * 5.0)) + 0.25 * sin(p.y * 14.0 - p.x * 7.0 + p.z * 6.0 + 1.7);
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 at = w - MODEL_MATRIX[3].xyz;
	float n = wave(vec3(at.x, at.y - TIME * 0.45, at.z)) * 0.65 + wave(vec3(at.z, at.y - TIME * 0.7, at.x) * 1.7) * 0.35;
	tip = smoothstep(0.35, 0.85, n) * (0.35 + 0.65 * smoothstep(0.1, 0.9, at.y));
	vec3 dir = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec3 up = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	float d = length(VERTEX);
	vec3 ray = VERTEX / max(d, 0.001);
	float k = reach * (0.6 + 0.6 * tip) * clamp(d * 0.07, 1.0, 1.8);
	VERTEX += (dir - ray * dot(dir, ray)) * k + up * k * tip * 0.9 + ray * back;
}
void fragment() {
	ALBEDO = mix(ink, edge, step(0.88, tip));
}
"""

## What shines in a mask, again and a little larger, in front of it, so that it is seen from as far as the foe is.
const FOE_MASK := """
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 light : source_color;
uniform float grow = 0.0;
void vertex() {
	vec3 dir = dot(NORMAL, NORMAL) > 0.01 ? normalize(mat3(MODELVIEW_MATRIX) * NORMAL) : vec3(0.0);
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(VERTEX);
	vec3 ray = VERTEX / max(d, 0.001);
	float k = grow * clamp(d * 0.12, 0.3, 3.0);
	VERTEX += (dir - ray * dot(dir, ray)) * k - ray * (k + 0.004 + 0.07 * step(0.001, grow));
}
void fragment() {
	ALBEDO = light;
}
"""


## Dresses the wild foe `v` for how booky its region is (Land.calm_level): 0 a tall ink shadow and a lit mask, 1 a low
## one, 2 the mask alone, 3 (it never starts a fight) neither, and its mask is dark. In a duel the shadow is put away
## (`fight`), so every tell stays clear. False while its outfit is still being joined: ask again.
static func foe(v: Node, level: int, fight := false) -> bool:
	var body := v.find_child("MJMerged", true, false) as MeshInstance3D
	if body == null or body.mesh == null:  # (its mesh is put by while nobody sees it: mj_figure.gd `rest`)
		return false
	var lit := body.get_node_or_null(^"MaskLight") as MeshInstance3D
	if lit == null:
		var eyes := _eyes(body)
		if eyes != null:
			lit = _worn(body, "MaskLight", eyes)
	if lit != null:
		lit.material_override = Mats.shaded("foemask", {"light": MASK if level < 3 else MASK_OUT, "grow": [0.03, 0.024, 0.016, 0.0][level]})
	var ink := body.get_node_or_null(^"MJInk") as MeshInstance3D
	var shade := body.get_node_or_null(^"InkShade") as MeshInstance3D
	if level > 1 or fight or ink == null:
		if shade != null:
			shade.queue_free()
			shade.name = "gone"
		return true
	if shade == null:
		shade = _worn(body, "InkShade", ink.mesh)
	if Land.biome(body.global_position.x, body.global_position.z) in PALE:
		shade.material_override = Mats.shaded("foeshade", {"ink": CORE, "edge": CORE_EDGE, "reach": 0.24 if level == 0 else 0.12})
		return true
	shade.material_override = Mats.shaded("foeshade", {"ink": SHADE, "edge": SHADE_EDGE, "reach": 0.2 if level == 0 else 0.1})
	# A dark core inside it, for a pale foe (past where its ink line is drawn).
	shade.material_override.next_pass = Mats.shaded("foeshade", {"ink": CORE, "edge": CORE, "reach": 0.1, "back": 0.3})
	return true


## A mesh of its own on the figure `body`, bent by the same bones.
static func _worn(body: MeshInstance3D, name: String, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)
	mi.skin = body.skin
	mi.skeleton = mi.get_path_to(body.get_node(body.skeleton))
	return mi


static var _eye_meshes := {}


## What shines in the figure's mask (its `ember` surface, near the head's front) as a mesh whose normals point out from
## the middle of each eye or mark, so that FOE_MASK can make each larger where it is; null if nothing shines.
static func _eyes(body: MeshInstance3D) -> ArrayMesh:
	var id := body.mesh.get_instance_id()
	if _eye_meshes.has(id):
		return _eye_meshes[id]
	var out: ArrayMesh = null
	for si in body.mesh.get_surface_count():
		var m := body.mesh.surface_get_material(si) as ShaderMaterial
		var glow: Variant = m.get_shader_parameter("glow") if m != null else null
		if glow == null or float(glow) <= 0.0:
			continue
		var arr := body.mesh.surface_get_arrays(si)
		var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var spots: Array = []  # [middle, how many points]
		var mine := PackedInt32Array()
		for p in at:
			var own := -1
			for i in spots.size():
				if p.distance_to(spots[i][0]) < 0.075 and (absf(p.x) < 0.012 or signf(p.x) == signf(spots[i][0].x) or absf(spots[i][0].x) < 0.012):
					own = i
					break
			if own < 0:
				own = spots.size()
				spots.append([p, 0])
			spots[own][1] += 1
			spots[own][0] = (spots[own][0] as Vector3).lerp(p, 1.0 / spots[own][1])
			mine.append(own)
		var dirs := PackedVector3Array()
		for i in at.size():
			var d: Vector3 = at[i] - spots[mine[i]][0]
			dirs.append((d * Vector3(1, 1, 0.2)).normalized() * Vector3(1.0, 0.6, 1.0) if d.length() > 0.001 else Vector3.ZERO)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = at
		a[Mesh.ARRAY_NORMAL] = dirs
		a[Mesh.ARRAY_BONES] = arr[Mesh.ARRAY_BONES]
		a[Mesh.ARRAY_WEIGHTS] = arr[Mesh.ARRAY_WEIGHTS]
		a[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		out = ArrayMesh.new() if out == null else out
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if arr[Mesh.ARRAY_BONES].size() / at.size() == 8 else 0)
	_eye_meshes[id] = out
	return out

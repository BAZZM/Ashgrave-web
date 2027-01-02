extends Node
## The regions' own buildings and landmarks (docs/ART_BIBLE_CEL.md section 11): farms and paddies in the Pale Acres, huts on
## piles in Mirefen, a pagoda that leans in Kingsrubble, a giant's sword in the Ashlands. Desktop tier only: this script lies in the
## land's pack, and overworld_terrain.gd `_step_batch` asks for it as a chunk is built. tools/region_parts.py draws the pieces,
## tools/region_plan.py says where they stand (regions.json: [piece, x, z, turn in degrees (0: front to the south), scale]).
## Land that a clan or a home takes is cleared: what stood there is not made, or goes within a second.

const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const PLACES := "res://land/regions.json"

## piece: how far it reaches (nothing grows there), "far": how many metres off it is still drawn (0: always), "lean": degrees off upright, and what of it stops
## a body, in its own metres: "box" [x, z, across, along, bottom (NAN: down into the ground), top, gable], "disc" [x, z, radius].
const BUILT := {
	"farm": {"r": 5.4, "far": 0, "box": [[0, 0, 7.6, 5.9, NAN, 0.35, 0], [0, 0.3, 7.2, 6.1, NAN, 0.55, 0], [0, -0.4, 6.4, 4.3, 0.5, 2.8, 0], [0, 0, 8.4, 7.2, 2.6, 2.95, 3.5],
			[2, 3.55, 1.4, 0.7, NAN, 0.22, 0]], "disc": [[-4.3, 1.6, 0.4]]},
	"paddy": {"r": 5.6, "far": 130, "box": [[0, 0, 10, 7, NAN, 0.0, 0], [0, 3.4, 11, 0.4, NAN, 0.32, 0], [0, -3.4, 11, 0.4, NAN, 0.32, 0], [5, 0, 0.4, 7, NAN, 0.32, 0], [-5, 0, 0.4, 7, NAN, 0.32, 0]], "disc": [], "low": true},
	"hayrack": {"r": 2.8, "far": 90, "box": [[0, 0.1, 5.0, 0.7, NAN, 2.0, 0]], "disc": []},
	"scarecrow": {"r": 1.0, "far": 80, "box": [], "disc": [[0, 0, 0.25]]},
	"mill": {"r": 3.6, "far": 0, "box": [[0, 0, 4.5, 4.1, NAN, 1.0, 0], [0, 0, 3.9, 3.5, 1.0, 3.2, 0], [0, 0, 5.2, 4.6, 3.1, 3.3, 1.8], [-2.95, 0, 1.3, 3.8, NAN, 2.2, 0],
			[0.8, 2.35, 1.5, 0.42, NAN, 0.65, 0], [0.8, 2.73, 1.5, 0.42, NAN, 0.15, 0]], "disc": []},
	"cedar": {"r": 3.0, "far": 0, "box": [], "disc": [[0, 0, 1.5]]},
	"kiln": {"r": 3.6, "far": 130, "box": [[4, 0, 2.2, 2.0, NAN, 1.25, 0], [3.9, 0, 3.2, 3.0, 2.1, 2.4, 0]], "disc": [[0, 0, 2.0], [-2.7, 0.8, 0.4], [2.7, -1.1, 0.1], [5.1, -1.1, 0.1], [2.7, 1.0, 0.1], [5.1, 1.0, 0.1]]},
	"fox": {"r": 1.0, "far": 90, "box": [[0, 0, 1.0, 1.2, NAN, 0.85, 0], [0, 0, 0.6, 0.8, 0.8, 2.3, 0]], "disc": []},
	"lodge": {"r": 4.2, "far": 0, "box": [[0, 0.35, 5.6, 4.9, NAN, 0.7, 0], [0, -0.2, 4.8, 3.4, 0.7, 2.8, 0], [0, -0.2, 6.0, 5.0, 2.65, 2.9, 1.1], [1.1, 3.0, 1.3, 0.36, NAN, 0.4, 0]],
			"disc": [[-3.9, 2, 0.1], [-2.9, 2, 0.1]]},
	"stilts": {"r": 4.0, "far": 0, "box": [[0, 0.4, 5.7, 5.3, 1.6, 1.88, 0], [-0.2, -0.55, 4.2, 2.9, 1.8, 3.9, 0], [-0.2, -0.55, 5.4, 4.3, 3.8, 4.0, 1.9], [1.9, 3.55, 0.6, 0.35, NAN, 0.7, 0],
			[1.9, 3.3, 0.6, 0.35, NAN, 1.3, 0]], "disc": [[-2.4, -1.9, 0.15], [0, -1.9, 0.15], [2.4, -1.9, 0.15], [-2.4, 0.3, 0.15], [0, 0.3, 0.15], [2.4, 0.3, 0.15], [-2.4, 2.5, 0.15], [0, 2.5, 0.15],
			[2.4, 2.5, 0.15]], "under": true},
	"walk": {"r": 2.0, "far": 90, "box": [[0, 0, 4.0, 1.5, NAN, 0.34, 0]], "disc": []},
	"boat": {"r": 2.6, "far": 90, "box": [[0, 0, 4.6, 1.0, NAN, 0.45, 0]], "disc": []},
	"fishrack": {"r": 2.0, "far": 80, "box": [[0, 0.1, 3.4, 0.5, NAN, 1.8, 0]], "disc": []},
	"smelter": {"r": 5.2, "far": 0, "box": [[0, 0, 7.4, 5.4, NAN, 0.3, 0], [0, -2.1, 6.0, 0.2, 0.3, 3.3, 0], [0, 0, 8.4, 6.4, 3.1, 3.5, 1.5], [-0.6, -0.3, 2.6, 1.6, 0.3, 1.65, 0], [1.9, -0.3, 1.7, 1.2, 0.3, 1.0, 0],
			[3.0, 1.75, 1.3, 0.9, 0.3, 0.78, 0]], "disc": [[-3.9, -1.3, 0.8]]},
	"colossus": {"r": 5.2, "far": 0, "box": [[0, -1.4, 6.2, 3.8, NAN, 7.0, 0], [0, 0.7, 5.6, 3.4, NAN, 1.2, 0], [0, 0.3, 3.4, 2.4, 1.0, 4.9, 0], [3.4, 1.4, 2.1, 2.0, 2.1, 2.3, 0], [3.4, 1.4, 2.1, 2.0, 4.3, 4.5, 0],
			[3.4, 1.4, 2.1, 2.0, 6.5, 6.7, 0]], "disc": [[4.2, 2.2, 0.1], [2.6, 2.2, 0.1], [-3.6, 1.9, 0.5], [-2.9, 2.7, 0.5]]},
	"cutstone": {"r": 2.2, "far": 90, "box": [[0.05, 0, 2.6, 1.3, NAN, 1.1, 0], [-0.1, 0, 1.5, 1.2, 1.0, 1.8, 0]], "disc": []},
	"bastion": {"r": 5.2, "far": 0, "box": [[0, 0, 7.6, 7.6, NAN, 1.2, 0], [0, 0, 6.6, 6.6, NAN, 3.2, 0], [0, 0, 5.7, 5.7, NAN, 6.2, 0], [-0.9, 0, 2.9, 4.6, 6.2, 8.4, 0]], "disc": [[4.4, 3.0, 0.7], [5.0, 1.6, 0.45], [3.5, 4.4, 0.5],
			[-4.6, 3.9, 0.6]]},
	"pagoda": {"r": 4.8, "far": 0, "lean": 4.0, "box": [[0, 0, 6.6, 6.6, NAN, 0.5, 0], [0, 0, 3.9, 3.9, 0.4, 13.0, 0], [0, 0, 5.5, 5.5, 2.4, 2.7, 0]], "disc": [[4.6, 0.8, 0.2], [4.2, 2.6, 0.2]]},
	"oldwall": {"r": 4.0, "far": 130, "box": [[0, 0, 8.0, 1.3, NAN, 0.9, 0], [-2.2, 0, 3.5, 0.6, 0.8, 3.1, 0], [-2.2, 0, 4.4, 1.9, 3.0, 3.2, 0.6], [0.35, 0, 1.6, 0.6, 0.8, 2.65, 0], [1.6, 0, 0.9, 0.6, 0.8, 1.9, 0]],
			"disc": [[3.4, 1.0, 0.4], [1.9, 1.5, 0.7]]},
	"oldhead": {"r": 2.8, "far": 0, "box": [], "disc": [[0, 0, 1.75], [2.0, 0.8, 0.45], [-2.2, 0.5, 0.45], [1.5, 2.0, 0.45]]},
	"greatsword": {"r": 4.4, "far": 0, "lean": 5.0, "box": [], "disc": [[0, 0, 1.5], [3.2, 2.7, 0.35], [-3.95, 1.45, 0.35], [0.73, -4.15, 0.35]]},
	"seal": {"r": 3.6, "far": 0, "box": [], "disc": [[0, -2.5, 0.8], [-2.12, 1.32, 0.75], [2.17, 1.25, 0.75], [0, 0, 1.0]]},
	"basalt": {"r": 3.4, "far": 0, "box": [], "disc": [[0, 0, 2.0], [-2.2, 0.5, 0.9], [2.4, 0.4, 0.85], [0.3, 1.9, 1.2], [1.4, 2.5, 0.6]]},
	"banner": {"r": 0.8, "far": 130, "box": [], "disc": [[0, 0, 0.45]]},
	"teahouse": {"r": 4.8, "far": 0, "box": [[0, 0, 5.6, 4.4, NAN, 0.25, 0], [0, -0.75, 4.8, 2.6, 0.25, 2.5, 0], [0, 0, 6.6, 5.6, 2.4, 2.6, 1.6], [-0.6, 0.75, 3.0, 0.55, 0.25, 1.2, 0], [-1.2, 4.0, 2.4, 0.9, NAN, 0.36, 0]],
			"disc": [[-2.5, 1.95, 0.12], [2.5, 1.95, 0.12], [0.55, 4.0, 0.08]]},
	"beacon": {"r": 2.6, "far": 0, "box": [[0, 0, 3.2, 3.2, 6.0, 6.28, 0], [0, 0, 0.9, 0.9, 6.2, 7.2, 0], [0, 0, 3.6, 3.6, 8.3, 8.5, 1.2]], "disc": [[-1.6, -1.6, 0.3], [1.6, -1.6, 0.3], [-1.6, 1.6, 0.3], [1.6, 1.6, 0.3], [1.7, 0, 0.3]]},
}
const EDGE := 0.9  # what grows keeps this far off a piece

static var _rows: Array = []
static var _used: Dictionary = {}  # piece: how many of it stand in the chunks there are

var _ow: Node3D
var _chunk: Dictionary
var _mine: Array = []  # [its circle (Vector3: x, z, radius), its node, its solids, its obstacles, what it is]
var _folk: Array = []  # who is still to be stood here (land/folk.gd), one a frame once the chunk is in sight
var _wait := 0.0


static func rows() -> Array:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string(PLACES)).rows
	return _rows


## A batch of nothing but slight things (rails, ropes, posts, charms: none as thick as THICK) is not drawn from so far that they are a
## hair wide: the climbs are made of thirty such batches each, and could all be seen over a town's wall.
const THICK := 0.9
const SLIGHT_FAR := 70.0

static func slight(m: MultiMeshInstance3D) -> void:
	var box := m.multimesh.mesh.get_aabb().size
	for i in m.multimesh.instance_count:
		var b := m.multimesh.get_instance_transform(i).basis.get_scale() * box
		if b.x + b.y + b.z - maxf(b.x, maxf(b.y, b.z)) - minf(b.x, minf(b.y, b.z)) > THICK:
			return
	m.visibility_range_end = SLIGHT_FAR + m.get_aabb().size.length() * 0.35


## `job`: a chunk whose scatter is rolled and not yet drawn (overworld_terrain.gd _step_batch).
static func build(ow: Node3D, job: Dictionary) -> void:
	# The roads' and borders' marks; the ground the great fights are on; where the hidden doors and the happenings keep the trees off.
	for more: String in ["res://land/borders.gd", "res://land/arenas.gd", "res://land/play_hidden.gd", "res://land/play_doings.gd"]:
		if ResourceLoader.exists(more):
			(load(more) as GDScript).call(&"build", ow, job)
	var box := Rect2(job.origin, Vector2(Land.CHUNK, Land.CHUNK))
	var mine: Array = []
	for r: Array in rows():
		var b: Dictionary = BUILT[r[0]]
		var c := Vector3(r[1], r[2], float(b.r) * float(r[4]))
		var p := Vector2(r[1], r[2])
		if not box.grow(c.z + 6.0).has_point(p) or _held(ow, c):
			continue
		_clear(job, c)
		if box.has_point(p):
			mine.append([r, b, c])
	var folk: Array = []
	for f: Array in (load("res://land/folk.gd") as GDScript).spots(rows()):
		var p := Vector2(f[1].x, f[1].y)
		if not box.grow(f[1].z + 6.0).has_point(p) or _held(ow, f[1]):
			continue
		_clear(job, f[1])
		if box.has_point(p):
			folk.append(f)
	if mine.is_empty() and folk.is_empty():
		return
	var me: Node = (load("res://land/regions.gd") as GDScript).new()
	me._ow = ow
	me._chunk = job.chunk
	me._folk = folk
	for m: Array in mine:
		me._mine.append(_stand(job, m[0], m[1], m[2]))
	job.root.add_child(me)


## Puts piece r up and says what it put where.
static func _stand(job: Dictionary, r: Array, b: Dictionary, c: Vector3) -> Array:
	var s := float(r[4])
	var yaw := deg_to_rad(r[3])
	var low := INF
	var high := -INF
	for i in 8:
		var q := Vector2(c.x, c.y) + Vector2.from_angle(i * TAU / 8.0) * c.z * 0.75
		var h := Land.height(q.x, q.y)
		low = minf(low, h)
		high = maxf(high, h)
	# Water lies level over the ground under it; a house takes the middle, its foot reaching down on the low side.
	var y := high - 0.04 if b.get("low", false) else (low + high) * 0.5
	var at := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(c.x, y, c.y))
	var mi := MeshInstance3D.new()
	var more: GDScript = load("res://land/region_kit.gd")
	var kind: String = more.look(r[0], Vector2(r[1], r[2]), Kit.spots().drawn())
	mi.mesh = _mesh("reg_" + kind)
	_used[kind] = int(_used.get(kind, 0)) + 1
	if r[0] in ["paddy", "fishrack", "scarecrow"]:
		Kit.dress()._trees[mi.mesh] = 0.01  # thin things take a hair line, or they turn black
	mi.transform = at * Transform3D(Basis(Vector3.FORWARD, deg_to_rad(b.get("lean", 0.0))), Vector3.ZERO)
	mi.material_overlay = Kit.tree_hull(mi.mesh)
	mi.visibility_range_end = float(b.far)
	if b.far > 0 and b.far < 100:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	job.root.add_child(mi)
	var solids: Array = more.dress(r, mi, at)
	for q: Array in b.box:
		var o := at * Vector3(q[0], 0, q[1])
		solids.append(Solids.box(o.x, o.z, yaw, q[2] * s, q[3] * s, -INF if is_nan(q[4]) else y + q[4] * s, y + q[5] * s, q[6] * s))
	var discs: Array = []
	for q: Array in b.disc:
		var o := at * Vector3(q[0], 0, q[1])
		if b.get("under", false):  # posts under a floor one can stand on
			solids.append(Solids.box(o.x, o.z, yaw, q[2] * 2.0 * s, q[2] * 2.0 * s, -INF, y + 1.6 * s))
		else:
			discs.append(Vector3(o.x, o.z, q[2] * s))
	job.chunk.solids.append_array(solids)
	job.chunk.obstacles.append_array(discs)
	return [c, mi, solids, discs, kind]


## Whether somebody's home or camp has the ground of circle c.
static func _held(ow: Node3D, c: Vector3) -> bool:
	for q: Array in Run.data.builds:
		if Vector2(c.x, c.y).distance_to(ow.build.centre(q) if ow.build != null else Vector2(q[1], q[2])) < c.z + 3.0:
			return true
	if ow.clan == null:
		return false
	var a := Vector2i(floori((c.x - c.z) / 20.0), floori((c.y - c.z) / 20.0))
	var b := Vector2i(floori((c.x + c.z) / 20.0), floori((c.y + c.z) / 20.0))
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			if ow.clan.land.owner([x, z]) != "":
				return true
	return false


## Nothing grows in circle c, and whoever or whatever has its place there moves to the edge.
static func _clear(job: Dictionary, c: Vector3) -> void:
	var mid := Vector2(c.x, c.y)
	for key: String in job.multi:
		var d: Array = job.multi[key]
		for i in range(d[0].size() - 1, -1, -1):
			var o: Vector3 = (d[0][i] as Transform3D).origin
			if mid.distance_to(Vector2(o.x, o.z)) < c.z + EDGE:
				d[0].remove_at(i)
				d[1].remove_at(i)
	if job.has("marks"):
		job.marks = job.marks.filter(func(t: Array) -> bool: return mid.distance_to(Vector2(t[1].origin.x, t[1].origin.z)) > c.z + EDGE * 0.5)
	if job.chunk.has("heal"):
		job.chunk.heal.trees = job.chunk.heal.trees.filter(func(t: Array) -> bool: return mid.distance_to(t[2]) > c.z + EDGE)
	var moved := {}
	for e: Dictionary in job.chunk.ents:
		var off := Vector2(e.pos.x, e.pos.z) - mid
		if off.length() > c.z + EDGE or not e.type in ["node", "foe", "beast", "chest"]:
			continue
		var to := mid + (off.normalized() if off.length() > 0.1 else Vector2(0, 1)) * (c.z + EDGE + 0.4)
		var by := Vector3(to.x - e.pos.x, Land.height(to.x, to.y) - Land.height(e.pos.x, e.pos.z), to.y - e.pos.z)
		moved[Vector2(e.pos.x, e.pos.z).snappedf(0.01)] = Vector2(to.x, to.y)
		e.pos += by
		if e.has("home"):
			e.home = e.pos
		if e.has("goal"):
			e.goal = e.pos
		if e.get("node") != null:
			(e.node as Node3D).position += by
		for h: Array in e.get("show", []) + e.get("spent", []):
			(h[0].xf as Array)[h[1]] = (h[0].xf[h[1]] as Transform3D).translated(by)
	for key: String in job.parts:
		var g: Dictionary = job.parts[key]
		for i in g.xf.size():
			var o: Vector3 = (g.xf[i] as Transform3D).origin
			if mid.distance_to(Vector2(o.x, o.z)) < c.z + EDGE * 0.5:
				g.on[i] = false
	var left: Array = []
	for o: Vector3 in job.chunk.obstacles:
		var q := Vector2(o.x, o.y).snappedf(0.01)
		if moved.has(q):
			left.append(Vector3(moved[q].x, moved[q].y, o.z))
		elif mid.distance_to(q) > c.z + EDGE:
			left.append(o)
	job.chunk.obstacles.assign(left)
	job.chunk.solids.assign(job.chunk.solids.filter(func(s: Array) -> bool: return s[5] != 0.0 or mid.distance_to(Vector2(s[0], s[1])) > c.z + EDGE))


## A piece's mesh for as little video memory as it can do with: overworld_spots.gd gives the lit panes' surface every corner of the
## piece again, and each corner an empty UV and a full-size ink direction.
static func _mesh(key: String) -> ArrayMesh:
	var kept: Dictionary = Kit.spots()._meshes
	if kept.has(key):
		return kept[key]
	var full: ArrayMesh = Kit.spots().drawn_mesh(key)
	var m := ArrayMesh.new()
	for s in full.get_surface_count():
		var a := full.surface_get_arrays(s)
		var at := {}
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var ink := PackedByteArray()
		var index := PackedInt32Array()
		for i: int in a[Mesh.ARRAY_INDEX]:
			if not at.has(i):
				at[i] = v.size()
				v.append(a[Mesh.ARRAY_VERTEX][i])
				n.append(a[Mesh.ARRAY_NORMAL][i])
				c.append(a[Mesh.ARRAY_COLOR][i])
				for x in 3:
					ink.append(roundi(a[Mesh.ARRAY_CUSTOM0][i * 3 + x] * 127.0) & 255)
				ink.append(0)
			index.append(at[i])
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = v
		b[Mesh.ARRAY_NORMAL] = n
		b[Mesh.ARRAY_COLOR] = c
		b[Mesh.ARRAY_CUSTOM0] = ink
		b[Mesh.ARRAY_INDEX] = index
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(s, full.surface_get_material(s))
	var lines: Dictionary = Kit.dress()._trees
	lines[m] = lines[full]
	lines.erase(full)
	MeshKit._arrays.erase(full)
	kept[key] = m
	return m


## The last of a kind to go takes its mesh out of the video memory: a walk through every region would pile them all up there.
static func _let_go(kind: String) -> void:
	if kind == "":  # somebody, not a piece
		return
	_used[kind] = int(_used[kind]) - 1
	if _used[kind] > 0:
		return
	var kept: Dictionary = Kit.spots()._meshes
	Kit.dress()._trees.erase(kept.get("reg_" + kind))
	kept.erase("reg_" + kind)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for m: Array in _mine:
			_let_go(m[4])


## The ground is asked for: what stands on it goes.
func _process(dt: float) -> void:
	if not _folk.is_empty() and (_chunk.root as Node3D).visible:
		_mine.append((load("res://land/folk.gd") as GDScript).stand(_ow, _chunk, _folk.pop_back()))
		_ow._collect_ents()
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 1.0
	for m: Array in _mine.duplicate():
		if not _held(_ow, m[0]):
			continue
		(m[1] as Node).queue_free()
		for s: Array in m[2]:
			_chunk.solids.erase(s)
		for o: Vector3 in m[3]:
			_chunk.obstacles.erase(o)
		if m.size() > 5:
			_chunk.ents.erase(m[5])
			_ow._collect_ents()
		_mine.erase(m)
		_let_go(m[4])

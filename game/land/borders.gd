extends Node3D
## The roads' own things (docs/ROADS.md): a threshold where a road enters a land, fingerposts where roads meet, milestones with a fox on
## them that say how far home is, puddles where the ground is soft, and a few tall marks seen from far off. Desktop tier only: regions.gd
## asks for it as a chunk is built. tools/road_plan.py says where everything stands (borders.json), border_parts.gd draws it.

const Kit := preload("res://scripts/overworld_kit.gd")
const Parts := preload("res://land/border_parts.gd")
const PLAN := "res://land/borders.json"

## What of a threshold stops a body, on both sides of the road: [x, z, radius]. What is not here has its two posts: [half, 0, thick] of road_plan.py.
const STOPS := {
	"meadow": [[3.05, 0, 0.3]], "forest": [[3.1, 0, 0.5]], "marsh": [[2.95, -0.5, 0.25], [2.95, 0.5, 0.25]], "quarry": [[3.3, -0.95, 0.25], [3.3, 0.95, 0.25]],
	"ruins": [[3.45, -0.35, 0.8], [3.45, 0.35, 0.8]], "ashlands": [[3.75, 0, 0.5], [3.85, -1.6, 0.3], [3.95, 1.5, 0.3]], "moor": [[3.05, 0, 0.42], [3.7, 0, 0.5], [4.3, 0, 0.45]],
	"cove": [[3.7, 0, 1.1]], "brim": [[3.5, 0, 0.95]], "edge": [[3.1, -0.3, 0.45], [3.1, 0.3, 0.45]], "nab": [[3.0, 0, 0.36], [3.7, 0, 0.36], [4.4, 0, 0.36], [4.9, 0, 0.3]],
	"spa": [[3.0, 0, 0.35]], "salt": [[3.15, 0, 0.72]], "dale": [[3.25, 0, 0.28]], "strid": [[3.15, -0.2, 0.48], [3.15, 0.2, 0.48]],
}
const GATE_FAR := 125.0    # metres off a threshold is still drawn
const POST_FAR := 90.0
const STONE_FAR := 60.0
const WORDS_FAR := 17.0    # and what an arm says
const MILE_FAR := 11.0

static var _plan := {}

var _ow: Node3D
var _chunk: Dictionary
var _mine: Array = []      # [its circle, its node, its obstacles, its piece, what the hero may use (or null)]
var _own: Array = []       # meshes nobody else has
var _wait := 0.0


static func plan() -> Dictionary:
	if _plan.is_empty():
		_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	return _plan


static func build(ow: Node3D, job: Dictionary) -> void:
	if "--no-borders" in OS.get_cmdline_user_args():
		return
	_far_marks(ow)
	var box := Rect2(job.origin, Vector2(Land.CHUNK, Land.CHUNK))
	var me: Node3D = (load("res://land/borders.gd") as GDScript).new()
	me._ow = ow
	me._chunk = job.chunk
	for g: Array in plan().gates:
		var half: float = STOPS[g[0]][0][0] + 0.5
		if _room(ow, job, box, Vector3(g[1], g[2], half)):
			me._gate(g)
	for i in plan().posts.size():
		var p: Array = plan().posts[i]
		if _room(ow, job, box, Vector3(p[0], p[1], 1.0)):
			me._post(p, i)
	for m: Array in plan().miles:
		if _room(ow, job, box, Vector3(m[1], m[2], 0.6)):
			me._mile(m)
	for f: Array in plan().far:
		if _room(ow, job, box, Vector3(f[1], f[2], f[4] + 1.0)):
			job.chunk.obstacles.append_array(far_stops(f))
	me._soft(box)
	if me.get_child_count() == 0:
		me.free()
	else:
		job.root.add_child(me)


## Clears circle c of what grew there. Says whether it is this chunk's and nobody's home or camp is on it.
static func _room(ow: Node3D, job: Dictionary, box: Rect2, c: Vector3) -> bool:
	if not box.grow(c.z + 2.0).has_point(Vector2(c.x, c.y)):
		return false
	var regions: GDScript = load("res://land/regions.gd")
	if regions._held(ow, c):
		return false
	# What was built there keeps what stops a body: _clear takes that from all in the circle, for what stands by itself is not its to know.
	var grown := {}
	for key: String in job.multi:
		for t: Transform3D in job.multi[key][0]:
			grown[Vector2(t.origin.x, t.origin.z).snappedf(0.05)] = true
	for e: Dictionary in job.chunk.ents:
		if e.type in ["node", "foe", "beast", "chest"]:
			grown[Vector2(e.pos.x, e.pos.z).snappedf(0.05)] = true
	var built: Array = job.chunk.obstacles.filter(func(o: Vector3) -> bool: return not grown.has(Vector2(o.x, o.y).snappedf(0.05)))
	regions._clear(job, c)
	for o: Vector3 in built:
		if not job.chunk.obstacles.has(o):
			job.chunk.obstacles.append(o)
	return box.has_point(Vector2(c.x, c.y))


func _put(mesh: Mesh, at: Transform3D, far_: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	Parts.give(m, mesh)
	m.transform = at
	m.material_overlay = Kit.tree_hull(mesh)
	m.visibility_range_end = far_
	add_child(m)
	return m


func _gate(g: Array) -> void:
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(g[3])), Vector3(g[1], Land.height(g[1], g[2]), g[2]))
	var m := _put(Parts.mesh("gt_" + g[0]), at, GATE_FAR)
	var stops: Array = []
	for s: float in [-1.0, 1.0]:
		for q: Array in STOPS[g[0]]:
			var o := at * Vector3(q[0] * s, 0, q[1])
			stops.append(Vector3(o.x, o.z, q[2]))
	_keep(Vector3(g[1], g[2], 4.0), m, stops, "gt_" + g[0], null)


func _keep(c: Vector3, node: Node3D, stops: Array, piece: String, ent: Variant) -> void:
	_chunk.obstacles.append_array(stops)
	if ent != null:
		_chunk.ents.append(ent)
	_mine.append([c, node, stops, piece, ent])


# ---------------------------------------------------------------- fingerposts and milestones

func _words(on: Node3D, at: Transform3D, words: String, size: float, far_: float, col := Color("#0D0F1A")) -> void:
	var l := Label3D.new()
	l.text = words
	l.font = Parts.face()
	l.font_size = Parts.FACE_SIZE
	l.pixel_size = size
	l.outline_size = 0
	l.modulate = col
	l.shaded = false
	l.double_sided = false
	l.visibility_range_end = far_
	l.transform = at
	on.add_child(l)


## What an arm says: the place and how far it is by road.
static func arm_words(a: Array) -> String:
	return "%s  %d" % [str(a[0]).to_upper(), int(a[1])]


func _post(p: Array, i: int) -> void:
	var arms: Array = []
	for a: Array in p[4]:
		arms.append([arm_words(a), a[2], a[3]])
	var at := Vector3(p[0], Land.height(p[0], p[1]), p[1])
	var mesh: ArrayMesh = Parts.post(arms, p[5])
	_own.append(mesh)
	var m := _put(mesh, Transform3D(Basis.IDENTITY, at), POST_FAR)
	for k in arms.size():
		var b := Basis(Vector3.UP, deg_to_rad(arms[k][1]) - PI * 0.5) * Basis(Vector3.BACK, deg_to_rad(2.0 * sin(k * 2.3 + deg_to_rad(arms[k][1]))))
		var l: float = Parts.arm_long(arms[k][0], arms[k][2])
		var w: float = Parts.wide(arms[k][0])
		var w0: float = Parts.wide(arms[k][2])
		var y: float = Parts.ARM_Y - Parts.ARM_STEP * k
		for z: float in [1.0, -1.0]:
			var turned := b if z > 0.0 else b * Basis(Vector3.UP, PI)
			var spot := Vector3(0, y, 0)
			_words(m, Transform3D(turned, spot + b * Vector3(l - 0.1 - w * 0.5 if z > 0.0 else 0.22 + w * 0.5, 0, 0.055 * z)), arms[k][0], Parts.LETTER, WORDS_FAR)
			if arms[k][2] != "":
				_words(m, Transform3D(turned, spot + b * Vector3(0.22 + w0 * 0.5 if z > 0.0 else l - 0.1 - w0 * 0.5, 0, 0.05 * z)), arms[k][2], Parts.LETTER, WORDS_FAR, Color("#69768F"))
	if p[5] != "":
		for z: float in [1.0, -1.0]:
			_words(m, Transform3D(Basis(Vector3.UP, 0.0 if z > 0.0 else PI) * Basis(Vector3.BACK, deg_to_rad(-3.0)), Vector3(0, Parts.ARM_Y - Parts.ARM_STEP * arms.size() - 0.1, 0.16 * z)), p[5], Parts.SMALL, WORDS_FAR - 5.0, Color("#EFE7D2"))
	_keep(Vector3(p[0], p[1], 1.0), m, [Vector3(p[0], p[1], 0.16)], "", {"id": "finger_%d" % i, "type": "spot", "verb": "READ", "pos": at, "label": "A fingerpost", "height": 2.0, "node": m, "use": read.bind(p)})


static func read(p: Array) -> void:
	var out: Array = []
	for a: Array in p[4]:
		out.append("%s, %d metres." % [a[0], int(a[1])])
	Run.captions.append(" ".join(out))
	Run.captions.append(p[6])


func _mile(m: Array) -> void:
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(m[3])) * Basis(Vector3.RIGHT, -0.05), Vector3(m[1], Land.height(m[1], m[2]), m[2]))
	var stone := _put(Parts.mesh("milestone"), at, STONE_FAR)
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_words(stone, Transform3D(Basis.IDENTITY, Vector3(0, 0.42, 0.215)), str(int(m[0])), 0.0095, MILE_FAR)
	_keep(Vector3(m[1], m[2], 0.6), stone, [Vector3(m[1], m[2], 0.3)], "milestone", null)


# ---------------------------------------------------------------- soft ground

## The chunk's puddles and flags as one mesh, laid on the ground corner by corner.
func _soft(box: Rect2) -> void:
	var rows: Array = plan().soft.filter(func(s: Array) -> bool: return box.has_point(Vector2(s[1], s[2])))
	if rows.is_empty():
		return
	var m := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	Parts.give(m, mesh)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 70.0
	add_child(m)
	Parts._fill(mesh, (load("res://land/borders.gd") as GDScript)._lay.bind(rows), false)


static func _lay(o: Array, rows: Array) -> void:
	for s: Array in rows:
		if s[0] == "puddle":
			_puddle(o, Vector2(s[1], s[2]), deg_to_rad(s[3]), s[4])
		else:
			for i in 5:
				var q := Vector2(s[1], s[2]) + Vector2(0.42 * (1 - 2 * (i % 2)), -2.0 + i).rotated(-deg_to_rad(s[3]))
				Parts.S._rings(o, Vector3(q.x, Land.height(q.x, q.y), q.y), [[0.46, 0.4, -0.15], [0.44, 0.38, 0.07], [0.34, 0.3, 0.11], [0.0, 0.0, 0.12]], 8, [Parts.S.STONE_DARK, Parts.S.STONE, Parts.S.STONE_LIT], Vector3(0, i * 50.0, 0), 0.1, i * 1.3)


static func _puddle(o: Array, c: Vector2, yaw: float, s: float) -> void:
	var rim := func(r: float, a: float, lift: float) -> Vector3:
		var k := r * s * (1.0 + 0.16 * sin(a * 2.0 + c.x) + 0.1 * sin(a * 3.0 + c.y))
		var q := c + Vector2(cos(a) * k * 0.72, sin(a) * k * 1.25).rotated(-yaw)
		return Vector3(q.x, Land.height(q.x, q.y) + lift, q.y)
	for ring: Array in [[1.16, 0.035, Color("#4B4038")], [1.0, 0.045, Color("#3A4560")], [0.62, 0.052, Color("#525F7E")]]:
		for i in 20:
			var a := TAU * i / 20.0
			var b := TAU * (i + 1) / 20.0
			Parts.S._tri(o, rim.call(0.0, 0.0, ring[1]), rim.call(ring[0], a, ring[1]), rim.call(ring[0], b, ring[1]), Vector3.UP, Vector3.UP, Vector3.UP, ring[2], Vector3(c.x, -9, c.y))
	for i in 4:  # a slip of moon in it
		var a := 3.7 + 0.22 * i
		for t: Array in [[0.5, a, 0.5, a + 0.22, 0.42, a + 0.22], [0.5, a, 0.42, a + 0.22, 0.42, a]]:
			Parts.S._tri(o, rim.call(t[0], t[1], 0.06), rim.call(t[2], t[3], 0.06), rim.call(t[4], t[5], 0.06), Vector3.UP, Vector3.UP, Vector3.UP, Color("#DDE4EE"), Vector3(c.x, -9, c.y))


# ---------------------------------------------------------------- seen from far off

## What of a tall mark stops a body: its foot, or the four of the teapot's stand, which one may walk under.
static func far_stops(f: Array) -> Array:
	if f[0] != "tea":
		return [Vector3(f[1], f[2], f[4])]
	var out: Array = []
	for i in 4:
		var q := Vector2(f[1], f[2]) + Vector2(2.7 * f[5] * sqrt(2.0), 0).rotated(PI * (0.25 + 0.5 * i) - deg_to_rad(f[3]))
		out.append(Vector3(q.x, q.y, 0.55))
	return out


## The tall marks are drawn wherever the hero is, so they hang on the land itself and not on a chunk.
static func _far_marks(ow: Node3D) -> void:
	if ow.has_node("FarMarks") or plan().far.is_empty():
		return
	var n := Node3D.new()
	n.name = "FarMarks"
	ow.add_child(n)
	for f: Array in plan().far:
		var m := MeshInstance3D.new()
		var mesh := Parts.mesh("far_" + f[0])
		Parts.give(m, mesh)
		m.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(f[3])).scaled(Vector3.ONE * float(f[5])), Vector3(f[1], Land.height(f[1], f[2]), f[2]))
		m.material_overlay = Kit.tree_hull(mesh)
		m.visibility_range_end = 250.0
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m)


# ---------------------------------------------------------------- when it goes

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for m: ArrayMesh in _own:
			Parts.Dress._trees.erase(m)
		for m: Array in _mine:
			if m[3] != "":
				Parts.free_one(m[3])


## Ground that a home or a camp takes: what stands on it goes.
func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 1.0
	var regions: GDScript = load("res://land/regions.gd")
	for m: Array in _mine.duplicate():
		if not regions._held(_ow, m[0]):
			continue
		(m[1] as Node).queue_free()
		for o: Vector3 in m[2]:
			_chunk.obstacles.erase(o)
		if m[4] != null:
			_chunk.ents.erase(m[4])
			_ow._collect_ents()
		_mine.erase(m)
		if m[3] != "":
			Parts.free_one(m[3])

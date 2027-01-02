extends Node3D
## What stands over each hall's door on the desktop tier (docs/GATES.md): a sluice, a rack of lanterns, a tree sitting on a
## shrine... each with the small red gate all of them keep. `ground` puts one down with the chunk it is in (arenas.gd asks), its
## solids with it; `build` is dungeon_gate.gd's question whether that was done. The pieces are drawn in tools/region_more/gates.py and
## packed by tools/gate_parts.py into gates.bin; `pile` makes meshes of them, for arenas.gd too.

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Solids := preload("res://scripts/solids.gd")
const PARTS := "res://land/gates.bin"
const GATE := "res://scripts/dungeon_gate.gd"
## Drawn from this far. The chunks reach about as far.
const SEEN := 125.0
const JADE := Color("#3FE0B0")
const SMOKE := Color("#9AA3B8")

## All in the door's own metres, its front to +z, the hero's place at 0, 0. "box": [x, z, across, along, top] down to the ground,
## "disc": [x, z, radius], "clear": [x, z, radius] where nothing grows, "moves": [piece, place, tilt, how], "smoke": where it rises.
const LOOKS := {
	"still_water": {"piece": "gate_still", "box": [[0, -2.9, 6.0, 1.7, 3.6], [-4.9, -2.75, 4.6, 1.0, 4.9]], "disc": [], "clear": [[0, -1.8, 5.4], [4.5, -0.2, 2.6]],
		"moves": ["gate_wheel", Vector3(-4.9, 2.55, -2.75), Vector3(0.14, 0.1, 0.0), "turn"]},
	"lantern_vault": {"piece": "gate_vault", "box": [[0, -3.5, 5.2, 2.6, 2.7], [-2.5, -2.2, 1.0, 1.9, 2.6], [2.25, -2.3, 1.0, 0.7, 2.5]], "disc": [], "clear": [[0, -2.6, 5.0]]},
	"root_court": {"piece": "gate_root", "box": [[0.1, -3.1, 3.0, 2.0, 3.0]], "disc": [[0.7, -5.5, 2.3], [-3.6, -0.7, 0.35], [4.2, -1.6, 0.35], [-4.6, -4.0, 0.5], [5.1, -4.4, 0.5], [-2.25, -1.5, 0.35], [-2.9, -1.1, 0.35], [2.1, -1.2, 0.3], [2.5, -0.8, 0.25], [3.3, -1.2, 0.4]],
		"clear": [[0, -3.2, 6.0]]},
	"hollow_drum": {"piece": "gate_drum", "box": [[0, -4.0, 5.6, 3.9, 5.2], [-3.6, -2.4, 1.9, 2.6, 2.1], [3.9, -2.8, 2.3, 2.6, 1.8]], "disc": [[-2.6, -5.9, 2.1], [2.4, -6.3, 2.2], [4.6, -1.2, 0.7], [5.0, -5.5, 0.3], [-5.0, -5.2, 0.3]],
		"clear": [[0, -3.8, 6.2]]},
	"paper_keep": {"piece": "gate_paper", "box": [[0, -4.15, 6.6, 3.7, 6.0], [-4.9, -2.0, 3.6, 0.6, 2.2], [4.9, -2.0, 3.6, 0.6, 2.2]], "disc": [], "clear": [[0, -2.8, 6.4]]},
	"twelve": {"piece": "gate_twelve", "box": [[0, -3.3, 3.6, 3.6, 0.65]], "disc": [[-2.85, -2.0, 0.25], [2.4, -2.05, 0.25], [0.1, -6.35, 0.25]], "clear": [],
		"moves": ["gate_thirteenth", Vector3(0, 8.1, -3.3), Vector3.ZERO, "sway"]},
	"glass_kiln": {"piece": "gate_kiln", "box": [[0, -2.6, 3.2, 1.3, 3.2], [0.8, -4.2, 3.7, 2.5, 2.6, 36], [-0.55, -6.1, 3.6, 2.5, 3.6, 36], [-1.95, -8.0, 3.4, 2.5, 4.8, 36], [-3.3, -9.9, 3.2, 2.5, 6.0, 36], [-4.5, -11.5, 1.7, 1.5, 9.2, 36]],
		"disc": [[2.95, -1.5, 0.5], [3.7, -2.0, 0.5], [-2.9, -1.5, 0.4], [4.1, -4.5, 0.4], [4.9, -3.9, 0.3]], "clear": [[0, -2.0, 4.6], [-1.2, -7.0, 4.4], [-4.0, -11.0, 2.6]], "smoke": [Vector3(-4.6, 9.7, -11.6), 2.0]},
	"noodle_house": {"piece": "gate_noodle", "box": [[0, -2.1, 3.8, 1.3, 4.3]], "disc": [], "clear": [], "smoke": [Vector3(-0.9, 5.3, -2.0), 0.8], "lamp": Vector3(-2.45, 3.45, -2.5)},
}

var _ow: Node3D
var id := ""  # the hall's
var _look: Dictionary
var body: MeshInstance3D
var _moves: MeshInstance3D
var _smoke: MultiMeshInstance3D
var _lamp: MeshInstance3D
var _jade: MeshInstance3D
var _told := ""  # what the lamp and the seals show: known, seals
var _wait := 0.0
var _mine: Array = []  # its solids and discs in its chunk
var _chunk: Dictionary
var _t := 0.0
var _live := false


# ---------------------------------------------------------------- where they stand

## dungeon_gate.gd, as the hero comes near entrance e: whether its look is here already. If its chunk was built without (the
## land's pack came late), no: it gets the old one, which goes when this one comes.
static func build(ow: Node3D, e: Dictionary) -> bool:
	return of(ow, e.hall) != null


static func of(ow: Node3D, hall: String) -> Node3D:
	for k in ow._chunks:
		for g: Variant in ow._chunks[k].get("halls", []):
			if is_instance_valid(g) and g.id == hall:
				return g
	return null


static var _at := {}  # hall: [its place, its turn], of those this land has


static func places() -> Dictionary:
	if _at.is_empty():
		var gates: GDScript = load(GATE)
		var rows := Content.dict("hall_gates", "halls")
		for h: String in LOOKS:
			if rows.has(h) and gates.stands(h):
				_at[h] = [gates.spot(rows[h]), deg_to_rad(float(rows[h].get("yaw", 0.0)))]
	return _at


## The chunk `job` builds: its entrances, their solids, and nothing growing where they or their neighbours' stand.
static func ground(ow: Node3D, job: Dictionary) -> void:
	var box := Rect2(job.origin, Vector2(Land.CHUNK, Land.CHUNK))
	for h: String in places():
		var at: Vector3 = _at[h][0]
		if not box.grow(20.0).has_point(Vector2(at.x, at.z)):
			continue
		var xf := Transform3D(Basis(Vector3.UP, _at[h][1]), at)
		for c: Array in LOOKS[h].clear:
			var p := xf * Vector3(c[0], 0, c[1])
			if box.grow(c[2] + 2.0).has_point(Vector2(p.x, p.z)):
				(load("res://land/regions.gd") as GDScript).call(&"_clear", job, Vector3(p.x, p.z, c[2]))
		if not box.has_point(Vector2(at.x, at.z)) or taken(ow, h):
			continue
		var mine: Array = []
		for b: Array in LOOKS[h].box:
			var p := xf * Vector3(b[0], 0, b[1])
			mine.append(Solids.box(p.x, p.z, _at[h][1] + deg_to_rad(float(b[5]) if b.size() > 5 else 0.0), b[2], b[3], -INF, at.y + b[4]))
		job.chunk.solids.append_array(mine)
		for d: Array in LOOKS[h].disc + [[-1.58, -1.5, 0.2], [1.58, -1.5, 0.2]]:
			var p := xf * Vector3(d[0], 0, d[1])
			mine.append(Vector3(p.x, p.z, d[2]))
			job.chunk.obstacles.append(mine[-1])
		var me: Node3D = (load("res://land/gate_look.gd") as GDScript).new()
		me._ow = ow
		me.id = h
		me._look = LOOKS[h]
		me._mine = mine
		me._chunk = job.chunk
		me.transform = xf
		job.root.add_child(me)
		if not job.chunk.has("halls"):
			job.chunk.halls = []
		job.chunk.halls.append(me)


## Whether a camp or a home has the ground it would stand on (regions.gd): then the hall keeps its old, small entrance, which leaves
## a camp's gate free.
static func taken(ow: Node3D, h: String) -> bool:
	var held := func(x: float, z: float) -> bool:
		var p: Vector3 = Transform3D(Basis(Vector3.UP, _at[h][1]), _at[h][0]) * Vector3(x, 0, z)
		return (load("res://land/regions.gd") as GDScript).call(&"_held", ow, Vector3(p.x, p.z, 3.0))
	return held.call(0.0, 0.0) or LOOKS[h].box.any(func(b: Array) -> bool: return held.call(b[0], b[1]))


## Once every look round, and at once as a camp goes up (overworld_clan.gd): whether this one has gone to make room for it.
func give_way() -> bool:
	if not taken(_ow, id):
		return false
	for s: Variant in _mine:
		(_chunk.solids if s is Array else _chunk.obstacles).erase(s)
	_chunk.halls.erase(self)
	for e: Dictionary in _ow.ents:
		if e.get("hall", "") == id:
			e.erase("built")
	visible = false
	queue_free()
	return true


# ---------------------------------------------------------------- what it does

func _process(dt: float) -> void:
	_wait -= dt
	_t += dt
	if _wait > 0.0:
		if _live and body != null:
			_move()
		return
	_wait = 0.4
	if give_way():
		return
	if not (get_parent() as Node3D).visible:
		return
	if body == null:
		_make()
		return
	_live = global_position.distance_to(_ow.hero_pos) < 90.0 and bool((load("res://land/play.gd") as GDScript).call(&"live", _ow, "gates"))
	if _smoke != null:
		_smoke.visible = _live
	var gate: GDScript = load(GATE)
	var seals := 0
	if gate.clears(id) > 0:
		seals = mini((gate._kept("done")[id].get("seals", []) as Array).size(), 4)
	var tell := "%s %d" % [gate.known(id), seals]
	if tell != _told:
		_told = tell
		_show_lamp(gate.known(id))
		_show_seals(seals)


func _make() -> void:
	body = put(self, pile([[_look.piece, Transform3D.IDENTITY]]))
	for e: Dictionary in _ow.ents:  # the old look, if the land's pack came after it
		if e.get("hall", "") == id:
			for c in (e.node as Node).get_children():
				if c is MeshInstance3D:
					c.queue_free()
	if _look.has("moves"):
		_moves = put(self, pile([[_look.moves[0], Transform3D.IDENTITY]]))
		_moves.position = _look.moves[1]
		_moves.rotation = _look.moves[2]
	if _look.has("smoke"):
		_smoke = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var ball := SphereMesh.new()
		ball.radial_segments = 8
		ball.rings = 4
		ball.material = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": SMOKE})
		mm.mesh = ball
		mm.instance_count = 7
		_smoke.multimesh = mm
		_smoke.position = _look.smoke[0]
		_smoke.visible = false
		_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_smoke.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
		add_child(_smoke)


func _move() -> void:
	if _moves != null:
		if _look.moves[3] == "turn":
			_moves.rotation.z = -_t * 0.22
		else:  # a stone that heavy takes its time
			_moves.rotation = Vector3(sin(_t * 0.7) * 0.035, sin(_t * 0.31) * 0.22, sin(_t * 0.9 + 1.0) * 0.045)
	if _smoke != null:
		var big: float = _look.smoke[1]
		for i in _smoke.multimesh.instance_count:
			var k := fmod(_t * 0.11 + i / 7.0, 1.0)
			var s := big * (0.35 + 1.1 * k) * minf(1.0, 6.0 * k) * sqrt(1.0 - k)
			_smoke.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s * 0.8, s)),
				Vector3(k * k * 2.2 * big + 0.2 * sin(i * 2.4 + _t * 0.5), k * 4.0 * big, 0.25 * cos(i * 1.7))))


func _show_lamp(lit: bool) -> void:
	if _lamp != null:
		_lamp.queue_free()
	_lamp = put(self, pile([["gate_lamp", Transform3D.IDENTITY, {} if lit else {"ember": "4C5162"}]]), 70.0)
	_lamp.position = _look.get("lamp", Vector3(2.0, 3.48, -1.5))


## The jade in the charm, and one in its socket for each seal earned below.
func _show_seals(n: int) -> void:
	if _jade != null:
		_jade.queue_free()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	st.set_color(JADE)
	var spots: Array = [[Vector3(0, 3.02, -1.335), 0.11]]
	for i in n:
		spots.append([Vector3(-0.66 + i * 0.44, 3.54, -1.255), 0.12])
	for s: Array in spots:
		for c: Vector2 in [Vector2(-1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)]:
			st.add_vertex(s[0] + Vector3(c.x, c.y, 0) * float(s[1]))
	_jade = MeshInstance3D.new()
	_jade.mesh = st.commit()
	_jade.material_override = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "vertex_color_use_as_albedo": true})  # an albedo colour would be greyed
	_jade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jade.visibility_range_end = 70.0
	add_child(_jade)


# ---------------------------------------------------------------- the drawn parts

static var _book: Array = []  # [the table, where its bytes begin]


## `m` under `on`, with its ink line; what comes near the lens thins out, as all else on the land does.
static func put(on: Node3D, m: ArrayMesh, far := SEEN) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	Kit.dress()._trees[m] = 0.032
	mi.material_overlay = Kit.tree_hull(m)
	Kit.dress()._trees.erase(m)
	mi.visibility_range_end = far
	on.add_child(mi)
	Kit.dress().thin_near(mi)
	return mi


## One mesh of many parts: [name, where, {colour: the one it takes instead}]. What is "ember" shines, as the lit windows do. `more`: faces
## already worked out, [[corners (clockwise from outside), colour], ...].
static func pile(rows: Array, more: Array = []) -> ArrayMesh:
	var f := FileAccess.open(PARTS, FileAccess.READ)
	if _book.is_empty():
		_book = [JSON.parse_string(f.get_line()), 0]
		_book[1] = f.get_position()
	var out := [[PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedByteArray(), PackedInt32Array()],
			[PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedByteArray(), PackedInt32Array()]]
	for r: Array in rows:
		_add(out, f, _book[0][r[0]], r[1], r[2] if r.size() > 2 else {})
	for q: Array in more:
		var c: PackedVector3Array = q[0]
		var n := (c[2] - c[0]).cross(c[1] - c[0]).normalized()
		_face(out[0], c, [n], [n], q[1])
	var m := ArrayMesh.new()
	for s in 2:
		if out[s][0].is_empty():
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = out[s][0]
		a[Mesh.ARRAY_NORMAL] = out[s][1]
		a[Mesh.ARRAY_COLOR] = out[s][2]
		a[Mesh.ARRAY_CUSTOM0] = out[s][3]
		a[Mesh.ARRAY_INDEX] = out[s][4]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(m.get_surface_count() - 1, Kit.baked_mat() if s == 0 else Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0))
	return m


## A face's corners are given clockwise; `n` and `ink` are one each or one a corner.
static func _face(o: Array, c: PackedVector3Array, n: Array, ink: Array, col: Color) -> void:
	var first: int = o[0].size()
	for i in c.size():
		o[0].append(c[i])
		o[1].append(n[i % n.size()])
		o[2].append(col)
		var d: Vector3 = ink[i % ink.size()]
		for x in 3:
			o[3].append(roundi(d[x] * 127.0) & 255)
		o[3].append(0)
		if i > 1:
			o[4].append_array([first, first + i - 1, first + i])


## Reads one part (the layout is told in tools/gate_parts.py) and adds it. A corner's ink direction is the middle of the faces that meet
## there; its light is that of those faces of its own colour that turn less than 46 degrees from it, so a drum is round and a box is not.
static func _add(out: Array, f: FileAccess, d: Dictionary, xf: Transform3D, swap: Dictionary) -> void:
	var many := int(d.v)
	var faces := int(d.p)
	f.seek(int(_book[1]) + int(d.a))
	var b := f.get_buffer(many * 6 + faces + int(d.i))
	var at := PackedVector3Array()
	at.resize(many)
	for x in 3:
		var sum := 0
		for i in many:
			var z := b[x * many * 2 + i] | b[x * many * 2 + many + i] << 8
			sum += (z >> 1) ^ -(z & 1)
			at[i][x] = sum * 0.02
	for i in many:
		at[i] = xf * at[i]
	var size_at := many * 6
	var ref := size_at + faces
	var newest := 0
	var list: Array = []  # [colour's row, its corners, its normal]
	var meet: Array = []  # a corner's faces: [normal, colour's row]
	meet.resize(many)
	for i in many:
		meet[i] = []
	var row := 0
	var left := int(d.c[0][1])
	for k in faces:
		while left == 0:
			row += 1
			left = int(d.c[row][1])
		left -= 1
		var own := PackedInt32Array()
		for j in b[size_at + k]:
			var back := b[ref]
			ref += 1
			own.append(newest - back)
			if back == 0:
				newest += 1
		var n := Vector3.ZERO
		for j in range(1, own.size() - 1):
			n += (at[own[j]] - at[own[0]]).cross(at[own[j + 1]] - at[own[0]])
		n = n.normalized()
		list.append([row, own, n])
		for i in own:
			meet[i].append([n, row])
	var ink := PackedVector3Array()
	for i in many:
		var sum := Vector3.ZERO
		var seen: Array = []
		for q: Array in meet[i]:
			if not seen.any(func(s: Vector3) -> bool: return s.dot(q[0]) > 0.99):
				seen.append(q[0])
				sum += q[0]
		ink.append(sum.normalized() if sum.length() > 0.05 else Vector3.ZERO)
	for q: Array in list:
		var name: String = d.c[q[0]][0]
		var hex: String = swap.get(name, name)
		var c := PackedVector3Array()
		var ns: Array = []
		var ds: Array = []
		for j in range(q[1].size() - 1, -1, -1):
			var i: int = q[1][j]
			c.append(at[i])
			var light := Vector3.ZERO
			for m: Array in meet[i]:
				if m[1] == q[0] and (m[0] as Vector3).dot(q[2]) > 0.69:
					light += m[0]
			ns.append(light.normalized() if light.length() > 0.01 else q[2])
			ds.append(ink[i] if ink[i] != Vector3.ZERO else q[2])
		var shines := hex == "ember"
		_face(out[1 if shines else 0], c, ns, ds, Color(1.0, 0.8, 0.4) if shines else Color(hex))

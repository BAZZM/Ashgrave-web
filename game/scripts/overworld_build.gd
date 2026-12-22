extends RefCounted

## Home building on the land (plans/SKIPTON_PLAN.md, phase 2; single-player, kept in the save as Run.data.builds).
## Floors and roofs sit on a 4 m grid of cells; walls, doorways and fences on the edges between cells; props (campfire,
## workbench, banner) on a 1 m grid. Every piece is boxes of one unit mesh, batched in one MultiMesh per material, so a
## whole homestead costs a handful of draw calls. A saved piece is [id, a, b, c] (ints): a cell or edge (c = 0 an edge
## along x at z = 4b, 1 an edge along z at x = 4a) or a prop's metre and its quarter turn.

const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const Mats := preload("res://scripts/mats.gd")
const CELL := 4.0
const MAX_PIECES := 300
const REACH := 3.5
## kind: cell, roof, edge or prop. cost: materials (game/data/crafting.json). tall: blocks even a jump. station: a craft station.
const PIECES := {
	"floor": {"short": "FLOOR", "label": "Plank floor", "kind": "cell", "cost": {"oak_log": 3}},
	"wall": {"short": "WALL", "label": "Timber wall", "kind": "edge", "cost": {"oak_log": 3}, "tall": true},
	"door": {"short": "DOOR", "label": "Doorway", "kind": "edge", "cost": {"oak_log": 2}, "tall": true},
	"stone": {"short": "STONE", "label": "Stone wall", "kind": "edge", "cost": {"copper_ore": 4}, "tall": true},
	"fence": {"short": "FENCE", "label": "Fence", "kind": "edge", "cost": {"oak_log": 1}},
	"roof": {"short": "ROOF", "label": "Thatch roof", "kind": "roof", "cost": {"oak_log": 2, "marigold": 2}},
	"fire": {"short": "FIRE", "label": "Campfire", "kind": "prop", "cost": {"oak_log": 2}, "station": "cooking"},
	"bench": {"short": "BENCH", "label": "Workbench", "kind": "prop", "cost": {"oak_log": 4}, "station": "fletching"},
	"banner": {"short": "BANNER", "label": "Banner", "kind": "prop", "cost": {"oak_log": 1, "hide": 1}},
}
const ORDER := ["floor", "wall", "door", "stone", "fence", "roof", "fire", "bench", "banner"]
const WALLED := ["wall", "door", "stone"]

var ow: Node
var active := false
var pick := "floor"
## Craft stations among the pieces, as land entities (Overworld._collect_ents adds them).
var ents: Array = []
var _root: Node3D
var _ghost: Node3D
var _ghost_ok: Material
var _ghost_bad: Material
var _plan := {}
var _ghost_key := ""
## What stops a body and what holds one, by 4 m cell: solids (solids.gd).
var _blocks := {}
var _floors := {}


func _init(owner_world: Node) -> void:
	ow = owner_world


## Read the save's pieces (JSON gives floats; the rules compare whole numbers) and build them.
func load_saved() -> void:
	var clean: Array = []
	for p in Run.data.get("builds", []):
		if p is Array and p.size() == 4 and PIECES.has(p[0]):
			clean.append([String(p[0]), int(p[1]), int(p[2]), int(p[3])])
	Run.data.builds = clean
	_rebuild()


## The key that makes a piece's spot unique: a cell, an edge or a prop's metre.
static func slot(p: Array) -> String:
	var kind: String = PIECES[p[0]].kind
	return "%s|%d|%d|%d" % [kind if kind != "prop" else "p", p[1], p[2], p[3] if kind == "edge" else 0]


## The plan for placing the picked piece in front of the hero: {"p": piece, "ok": bool, "why": reason, "boxes": [...]}.
func plan() -> Dictionary:
	var fwd := Vector3(-sin(ow.hero_yaw), 0, -cos(ow.hero_yaw))
	var t: Vector3 = ow.hero_pos + fwd * REACH
	var kind: String = PIECES[pick].kind
	var p: Array
	if kind == "prop":
		var rot := posmod(roundi(ow.hero_yaw / (PI * 0.5)) + 2, 4)
		p = [pick, roundi(t.x), roundi(t.z), rot]
	else:
		var cx := floori(t.x / CELL)
		var cz := floori(t.z / CELL)
		p = [pick, cx, cz, 0]
		if kind == "edge":
			var lx := t.x - cx * CELL
			var lz := t.z - cz * CELL
			var best := minf(minf(lz, CELL - lz), minf(lx, CELL - lx))
			if best == lz:
				p = [pick, cx, cz, 0]
			elif best == CELL - lz:
				p = [pick, cx, cz + 1, 0]
			elif best == lx:
				p = [pick, cx, cz, 1]
			else:
				p = [pick, cx + 1, cz, 1]
	return {"p": p, "why": why_not(p), "boxes": boxes(p)}


## "" when the piece may go there, else why not (shown on the HUD).
func why_not(p: Array) -> String:
	var def: Dictionary = PIECES[p[0]]
	var c := centre(p)
	if (Run.data.builds as Array).size() >= MAX_PIECES:
		return "No more room: %d pieces at most" % MAX_PIECES
	for q in Run.data.builds:
		if slot(q) == slot(p):
			return "Something is built there"
	for o in _foot(p):
		if not Land.in_bounds(o.x, o.y) or Land.is_water(o.x, o.y) or Land.on_bridge(o.x, o.y):
			return "Not on water or off the land"
		if o.distance_to(Land.VILLAGE) < Land.WALL_R + 6.0:
			return "Ballusbag's land is not yours to build on"
		if o.distance_to(Land.TOWER) < 40.0:
			return "Too near the Ashgrave"
		if Land.road_dist(o.x, o.y) < 2.5:
			return "Keep the road clear"
		for pl in Land.PLACES:
			if o.distance_to(pl.pos) < float(pl.r) + 3.0:
				return "Too near %s" % pl.label
	if def.kind == "cell":
		var hs := _heights(p)
		if hs.y - hs.x > 1.2:
			return "Too steep for a floor"
	if def.kind == "roof" and _walls_round(p[1], p[2]) < 2:
		return "A roof needs two walls under it"
	for m in def.cost:
		if Run.mat(m) < int(def.cost[m]):
			return "Needs %d %s (you have %d)" % [def.cost[m], Craft.MATS[m].name, Run.mat(m)]
	if def.kind != "edge" and def.kind != "roof":
		var e := Vector3(c.x, 0, c.y)
		if ow.hero_pos.distance_to(e) < 1.2:
			return "Step back"
	return ""


func place() -> void:
	var why := add(plan().p)
	if why != "":
		Run.captions.append(why + ".")
		Sfx.ui("ui_close")
	else:
		Sfx.ui("ui_click")


## Build piece p if the rules allow it, paying its cost. Returns "" or why not.
func add(p: Array) -> String:
	var why := why_not(p)
	if why != "":
		return why
	for m in PIECES[p[0]].cost:
		Run.add_mat(m, -int(PIECES[p[0]].cost[m]))
	(Run.data.builds as Array).append(p)
	_changed()
	return ""


## Take down the piece nearest the spot in front of the hero (within 3 m): its materials come back.
func remove() -> void:
	var fwd := Vector3(-sin(ow.hero_yaw), 0, -cos(ow.hero_yaw))
	var t: Vector3 = ow.hero_pos + fwd * REACH
	var best := -1
	var bd := 3.0
	var list: Array = Run.data.builds
	for i in list.size():
		var c := centre(list[i])
		var d := Vector2(t.x, t.z).distance_to(c)
		if PIECES[list[i][0]].kind == "roof":
			d += 0.5  # under a roof, the wall or floor goes first
		if d < bd:
			bd = d
			best = i
	if best < 0:
		Run.captions.append("Nothing of yours to take down here.")
		return
	var why := take(best)
	if why != "":
		Run.captions.append(why + ".")
	Sfx.ui("ui_close")


## Take down piece i of Run.data.builds, giving its materials back. Returns "" or why not.
func take(i: int) -> String:
	var list: Array = Run.data.builds
	if i < 0 or i >= list.size():
		return "Nothing there"
	var p: Array = list[i]
	if WALLED.has(p[0]):
		for q in list:
			if PIECES[q[0]].kind == "roof" and _roof_needs(q, p):
				return "Take the roof down first"
	list.remove_at(i)
	for m in PIECES[p[0]].cost:
		Run.add_mat(m, int(PIECES[p[0]].cost[m]))
	_changed()
	return ""


func toggle() -> void:
	active = not active
	if active:
		Run.captions.append("Building: pick a piece, then PLACE in front of you. TAKE gives a piece's materials back.")
	_show_ghost()


func prompt() -> String:
	return "PLACE" if _plan.get("why", "x") == "" else "BLOCKED"


func status() -> String:
	var def: Dictionary = PIECES[pick]
	if _plan.get("why", "") != "":
		return "%s: %s" % [def.label, _plan.why]
	var parts: Array = []
	for m in def.cost:
		parts.append("%d %s" % [def.cost[m], Craft.MATS[m].name])
	return "%s: %s" % [def.label, ", ".join(parts)]


func tick() -> void:
	if not active:
		return
	_plan = plan()
	_show_ghost()


## The solids (solids.gd) of the pieces round (x, z).
func solids_near(x: float, z: float) -> Array:
	var out: Array = []
	var k := Vector2i(floori(x / CELL), floori(z / CELL))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			out.append_array(_blocks.get(k + Vector2i(dx, dz), []))
	return out


## The top of a built floor under (x, z), or -INF.
func floor_top(x: float, z: float) -> float:
	return float(_floors.get(Vector2i(floori(x / CELL), floori(z / CELL)), -INF))


func centre(p: Array) -> Vector2:
	match PIECES[p[0]].kind:
		"prop":
			return Vector2(p[1], p[2])
		"edge":
			return Vector2(p[1] * CELL + CELL * 0.5, p[2] * CELL) if int(p[3]) == 0 else Vector2(p[1] * CELL, p[2] * CELL + CELL * 0.5)
	return Vector2((p[1] + 0.5) * CELL, (p[2] + 0.5) * CELL)


## Points under a piece, for the rules and the ground height.
func _foot(p: Array) -> Array:
	var c := centre(p)
	match PIECES[p[0]].kind:
		"prop":
			return [c]
		"edge":
			var along := Vector2(1.9, 0) if int(p[3]) == 0 else Vector2(0, 1.9)
			return [c - along, c, c + along]
	return [c, c + Vector2(-1.9, -1.9), c + Vector2(1.9, -1.9), c + Vector2(-1.9, 1.9), c + Vector2(1.9, 1.9)]


## (lowest, highest) ground under a piece.
func _heights(p: Array) -> Vector2:
	var lo := INF
	var hi := -INF
	for o in _foot(p):
		var h := Land.height(o.x, o.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return Vector2(lo, hi)


## Where a piece stands: the top of a floor it is on, else the highest ground under it.
func _base(p: Array) -> float:
	var hs := _heights(p)
	var b := hs.y
	var kind: String = PIECES[p[0]].kind
	if kind == "edge":
		var c := centre(p)
		var side := Vector2(0, 0.5) if int(p[3]) == 0 else Vector2(0.5, 0)
		b = maxf(b, maxf(floor_top(c.x + side.x, c.y + side.y), floor_top(c.x - side.x, c.y - side.y)))
	elif kind == "prop":
		b = maxf(b, floor_top(p[1], p[2]))
	return b


func _walls_round(cx: int, cz: int) -> int:
	var n := 0
	for q in Run.data.builds:
		if WALLED.has(q[0]) and _edge_of(q, cx, cz):
			n += 1
	return n


func _edge_of(q: Array, cx: int, cz: int) -> bool:
	if int(q[3]) == 0:
		return q[1] == cx and (q[2] == cz or q[2] == cz + 1)
	return q[2] == cz and (q[1] == cx or q[1] == cx + 1)


## Whether roof r would lose one of its last two walls (or its floor does not matter) when p goes.
func _roof_needs(r: Array, p: Array) -> bool:
	return WALLED.has(p[0]) and _edge_of(p, r[1], r[2]) and _walls_round(r[1], r[2]) <= 2


## The solids of a piece (solids.gd). A doorway is its two posts and the beam over them; a roof is a gable walked under
## from inside. A floor is floor_top's; a banner stops nobody.
func _solids_of(p: Array) -> Array:
	var c := centre(p)
	var b := _base(p)
	var yaw := 0.0 if int(p[3]) == 0 else PI * 0.5
	match p[0]:
		"wall", "stone":
			return [Solids.box(c.x, c.y, yaw, CELL, 0.3 if p[0] == "wall" else 0.6, -INF, b + 3.0)]
		"door":
			var off := Vector2(1.4, 0) if int(p[3]) == 0 else Vector2(0, 1.4)
			return [Solids.box(c.x - off.x, c.y - off.y, yaw, 1.5, 0.3, -INF, b + 3.0), Solids.box(c.x + off.x, c.y + off.y, yaw, 1.5, 0.3, -INF, b + 3.0),
				Solids.box(c.x, c.y, yaw, CELL, 0.3, b + 2.4, b + 3.0)]
		"fence":
			return [Solids.box(c.x, c.y, yaw, CELL, 0.2, -INF, b + 1.1)]
		"roof":
			var top := _roof_foot(p)
			return [Solids.box(c.x, c.y, 0.0, CELL, CELL, top, top + 0.1, 1.45)]
		"fire":
			return [Solids.box(c.x, c.y, 0.0, 1.2, 1.2, -INF, b + 0.8)]
		"bench":
			return [Solids.box(c.x, c.y, int(p[3]) * PI * 0.5, 2.0, 0.9, -INF, b + 0.92)]
	return []


## The height a roof's eaves sit at: the top of the walls round its cell.
func _roof_foot(p: Array) -> float:
	var top := _base(p) + 3.0
	for q in Run.data.builds:
		if WALLED.has(q[0]) and _edge_of(q, p[1], p[2]):
			top = maxf(top, _base(q) + 3.0)
	return top


## The boxes of a piece: [material key, Transform3D] each.
func boxes(p: Array) -> Array:
	var out: Array = []
	var c := centre(p)
	var hs := _heights(p)
	var b := _base(p)
	var add := func(mat: String, at: Vector3, size: Vector3, yaw := 0.0, tilt := 0.0) -> void:
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(size)
		out.append([mat, Transform3D(basis, at)])
	var yaw := 0.0 if int(p[3]) == 0 else PI * 0.5
	match p[0]:
		"floor":
			var depth := hs.y + 0.15 - (hs.x - 0.3)
			add.call("plank", Vector3(c.x, hs.y + 0.15 - depth * 0.5, c.y), Vector3(CELL, depth, CELL))
		"wall", "stone":
			var bury := b - (hs.x - 0.3)
			var th := 0.3 if p[0] == "wall" else 0.6
			add.call("wood" if p[0] == "wall" else "wallstone", Vector3(c.x, b - bury + (3.0 + bury) * 0.5, c.y), Vector3(CELL + 0.3, 3.0 + bury, th), yaw)
		"door":
			var bury2 := b - (hs.x - 0.3)
			for side in [-1.0, 1.0]:
				var off := Vector2(side * 1.4, 0) if int(p[3]) == 0 else Vector2(0, side * 1.4)
				add.call("wood", Vector3(c.x + off.x, b - bury2 + (3.0 + bury2) * 0.5, c.y + off.y), Vector3(1.5, 3.0 + bury2, 0.3), yaw)
			add.call("wood", Vector3(c.x, b + 2.7, c.y), Vector3(CELL + 0.3, 0.6, 0.3), yaw)
		"fence":
			for side in [-1.9, 0.0, 1.9]:
				var off2 := Vector2(side, 0) if int(p[3]) == 0 else Vector2(0, side)
				add.call("wood", Vector3(c.x + off2.x, b + 0.45, c.y + off2.y), Vector3(0.2, 1.3, 0.2), yaw)
			add.call("wood", Vector3(c.x, b + 0.8, c.y), Vector3(CELL, 0.12, 0.1), yaw)
			add.call("wood", Vector3(c.x, b + 0.4, c.y), Vector3(CELL, 0.12, 0.1), yaw)
		"roof":
			var top := _roof_foot(p)
			for side in [-1.0, 1.0]:
				add.call("thatch", Vector3(c.x, top + 0.75, c.y + side * 1.15), Vector3(CELL + 0.6, 0.25, 2.7), 0.0, side * 0.55)
		"fire":
			for i in 4:
				add.call("wallstone", Vector3(c.x + cos(i * PI * 0.5) * 0.6, b + 0.15, c.y + sin(i * PI * 0.5) * 0.6), Vector3(0.45, 0.3, 0.45), i * 0.4)
			add.call("fire", Vector3(c.x, b + 0.45, c.y), Vector3(0.5, 0.7, 0.5), PI * 0.25)
		"bench":
			var r := int(p[3]) * PI * 0.5
			add.call("plank", Vector3(c.x, b + 0.85, c.y), Vector3(2.0, 0.15, 0.9), r)
			for sx in [-0.85, 0.85]:
				var leg := Vector2(sx, 0).rotated(-r)
				add.call("wood", Vector3(c.x + leg.x, b + 0.4, c.y + leg.y), Vector3(0.15, 0.8, 0.8), r)
		"banner":
			add.call("wood", Vector3(c.x, b + 1.8, c.y), Vector3(0.15, 3.6, 0.15))
			add.call("cloth_red", Vector3(c.x, b + 2.7, c.y), Vector3(0.05, 1.5, 0.9), int(p[3]) * PI * 0.5)
	return out


static func _mat(key: String) -> Material:
	match key:
		"plank": return Kit.mat("plank", Color("#6B5236"))
		"wallstone": return Kit.mat("wallstone", Color("#6E6A62"))
		"thatch": return Kit.mat("thatch", Color(0.4, 0.22, 0.14))
		"cloth_red": return Kit.mat("cloth_red", Color("#8E2A22"))
		"fire": return Kit.mat("fire", Color(1.0, 0.55, 0.15), 0.5, 4.0)
	return Kit.mat("wood", Color(0.34, 0.22, 0.12))


func _changed() -> void:
	_rebuild()
	ow._collect_ents()
	if active:
		_plan = plan()
		_show_ghost()
	Run.save()


## Rebuild the batches, blockers, floor tops and stations from Run.data.builds.
func _rebuild() -> void:
	if _root != null:
		_root.queue_free()
		_root = null
	if not (Run.data.builds as Array).is_empty():
		_root = Node3D.new()
		ow.add_child(_root)
	_blocks = {}
	_floors = {}
	ents = []
	var list: Array = Run.data.builds
	for p in list:
		if PIECES[p[0]].kind == "cell":
			var hs := _heights(p)
			_floors[Vector2i(p[1], p[2])] = hs.y + 0.15
	var groups := {}
	for i in list.size():
		var p: Array = list[i]
		var def: Dictionary = PIECES[p[0]]
		for bx in boxes(p):
			if not groups.has(bx[0]):
				groups[bx[0]] = []
			groups[bx[0]].append(bx[1])
		var c := centre(p)
		var k := Vector2i(floori(c.x / CELL), floori(c.y / CELL))
		if not _blocks.has(k):
			_blocks[k] = []
		_blocks[k].append_array(_solids_of(p))
		if def.has("station"):
			ents.append({"id": "build_%d_%d" % [p[1], p[2]], "type": "station", "skill": def.station, "label": def.label,
				"pos": Vector3(c.x, _base(p), c.y), "height": 1.6, "node": null})
	for key in groups:
		var xfs: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Kit.mesh("block")
		mm.instance_count = xfs.size()
		for j in xfs.size():
			mm.set_instance_transform(j, xfs[j])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _mat(key)
		_root.add_child(mmi)  # (groups is empty when _root is null)


## The see-through piece where PLACE would put it: green when it may go there, red when not.
func _show_ghost() -> void:
	var key := "%s%s" % [_plan.get("p", []), _plan.get("why", "") == ""] if active else ""
	if key == _ghost_key:
		return
	_ghost_key = key
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	if not active or _plan.is_empty():
		return
	if _ghost_ok == null:
		_ghost_ok = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
			"albedo_color": Color(0.5, 1.0, 0.55, 0.45)})
		_ghost_bad = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
			"albedo_color": Color(1.0, 0.35, 0.3, 0.45)})
	_ghost = Node3D.new()
	ow.add_child(_ghost)
	var mat: Material = _ghost_ok if _plan.why == "" else _ghost_bad
	for bx in _plan.boxes:
		var mi := MeshInstance3D.new()
		mi.mesh = Kit.mesh("block")
		mi.transform = bx[1]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghost.add_child(mi)

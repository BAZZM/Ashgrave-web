extends RefCounted

## Home building on the land (plans/SKIPTON_PLAN.md, phase 2; single-player, kept in the save as Run.data.builds).
## Floors and roofs sit on a 4 m grid of cells; walls, doorways and fences on the edges between cells; props (campfire,
## workbench, banner) on a 1 m grid. Every piece is boxes of one unit mesh, batched in one MultiMesh per material, so a
## whole homestead costs a handful of draw calls. A saved piece is [id, a, b, c] (ints): a cell or edge (c = 0 an edge
## along x at z = 4b, 1 an edge along z at x = 4a) or a prop's metre and its quarter turn.

const Kit := preload("res://scripts/overworld_kit.gd")
const Geo := preload("res://scripts/build_geo.gd")
const CELL := Geo.CELL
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
var _plan := {}
var _ghost_key := ""
## Blockers by 4 m cell: [a, b, half width, tall] segments.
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
	var g := Geo.target(PIECES[pick].kind, t, ow.hero_yaw)
	var p: Array = [pick, g[0], g[1], g[2]]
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
		var ground := Geo.ground_why(o)
		if ground != "":
			return ground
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


## Whether p (x, z) is inside something built; tall_only: only what a jump cannot clear.
func blocks(x: float, z: float, tall_only := false) -> bool:
	var k := Vector2i(floori(x / CELL), floori(z / CELL))
	var q := Vector2(x, z)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for s in _blocks.get(k + Vector2i(dx, dz), []):
				if tall_only and not s[3]:
					continue
				var a: Vector2 = s[0]
				var b: Vector2 = s[1]
				var t := clampf((q - a).dot(b - a) / maxf((b - a).length_squared(), 0.0001), 0.0, 1.0)
				if q.distance_to(a + (b - a) * t) < float(s[2]) + 0.35:
					return true
	return false


## The top of a built floor under (x, z), or -INF.
func floor_top(x: float, z: float) -> float:
	return float(_floors.get(Vector2i(floori(x / CELL), floori(z / CELL)), -INF))


func centre(p: Array) -> Vector2:
	return Geo.centre(PIECES[p[0]].kind, p[1], p[2], int(p[3]))


## Points under a piece, for the rules and the ground height.
func _foot(p: Array) -> Array:
	return Geo.foot(PIECES[p[0]].kind, centre(p), int(p[3]) != 0)


## (lowest, highest) ground under a piece.
func _heights(p: Array) -> Vector2:
	return Geo.heights(_foot(p))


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


## The boxes of a piece: [material key, Transform3D] each.
func boxes(p: Array) -> Array:
	var out: Array = []
	var c := centre(p)
	var hs := _heights(p)
	var b := _base(p)
	var add := func(mat: String, at: Vector3, size: Vector3, yaw := 0.0, tilt := 0.0) -> void:
		out.append(Geo.box(mat, at, size, yaw, tilt))
	var yaw := 0.0 if int(p[3]) == 0 else PI * 0.5
	match p[0]:
		"floor":
			var depth := hs.y + 0.15 - (hs.x - 0.3)
			add.call("plank", Vector3(c.x, hs.y + 0.15 - depth * 0.5, c.y), Vector3(CELL, depth, CELL))
		"wall", "stone":
			out.append_array(Geo.wall_boxes("wood" if p[0] == "wall" else "wallstone", c, b, hs.x, 0.3 if p[0] == "wall" else 0.6, int(p[3]) != 0))
		"door":
			out.append_array(Geo.door_boxes("wood", c, b, hs.x, int(p[3]) != 0))
		"fence":
			for side in [-1.9, 0.0, 1.9]:
				var off2 := Vector2(side, 0) if int(p[3]) == 0 else Vector2(0, side)
				add.call("wood", Vector3(c.x + off2.x, b + 0.45, c.y + off2.y), Vector3(0.2, 1.3, 0.2), yaw)
			add.call("wood", Vector3(c.x, b + 0.8, c.y), Vector3(CELL, 0.12, 0.1), yaw)
			add.call("wood", Vector3(c.x, b + 0.4, c.y), Vector3(CELL, 0.12, 0.1), yaw)
		"roof":
			var top := b + 3.0
			for q in Run.data.builds:
				if WALLED.has(q[0]) and _edge_of(q, p[1], p[2]):
					top = maxf(top, _base(q) + 3.0)
			for side in [-1.0, 1.0]:
				add.call("thatch", Vector3(c.x, top + 0.75, c.y + side * 1.15), Vector3(CELL + 0.6, 0.25, 2.7), 0.0, side * 0.55)
		"fire":
			for i in 4:
				add.call("wallstone", Vector3(c.x + cos(i * PI * 0.5) * 0.6, b + 0.15, c.y + sin(i * PI * 0.5) * 0.6), Vector3(0.45, 0.3, 0.45), i * 0.4)
			add.call("fire", Vector3(c.x, b + 0.45, c.y), Vector3(0.5, 0.7, 0.5), PI * 0.25)
		"bench":
			out.append_array(Geo.bench_boxes(c, b, int(p[3])))
		"banner":
			out.append_array(Geo.banner_boxes("cloth_red", c, b, int(p[3])))
	return out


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
	var all: Array = []
	for i in list.size():
		var p: Array = list[i]
		var def: Dictionary = PIECES[p[0]]
		all.append_array(boxes(p))
		var c := centre(p)
		if def.kind == "edge":
			var along := Vector2(CELL * 0.5, 0) if int(p[3]) == 0 else Vector2(0, CELL * 0.5)
			var segs: Array = [[c - along, c + along]]
			if p[0] == "door":
				segs = [[c - along, c - along * 0.35], [c + along * 0.35, c + along]]
			for s in segs:
				var k := Vector2i(floori(c.x / CELL), floori(c.y / CELL))
				if not _blocks.has(k):
					_blocks[k] = []
				_blocks[k].append([s[0], s[1], 0.3 if p[0] != "stone" else 0.4, bool(def.get("tall", false))])
		elif def.kind == "prop" and p[0] != "banner":
			var k2 := Vector2i(floori(c.x / CELL), floori(c.y / CELL))
			if not _blocks.has(k2):
				_blocks[k2] = []
			_blocks[k2].append([c, c, 0.7, false])
		if def.has("station"):
			ents.append({"id": "build_%d_%d" % [p[1], p[2]], "type": "station", "skill": def.station, "label": def.label,
				"pos": Vector3(c.x, _base(p), c.y), "height": 1.6, "node": null})
	if _root != null:
		Geo.batch(_root, all)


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
	_ghost = Geo.ghost(ow, _plan.boxes, _plan.why == "")

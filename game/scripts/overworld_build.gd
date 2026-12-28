extends RefCounted

## Home building on the land (plans/SKIPTON_PLAN.md, phase 2; single-player, kept in the save as Run.data.builds).
## Floors and roofs sit on a 4 m grid of cells; walls, doorways and fences on the edges between cells; props (campfire,
## workbench, banner) on a 1 m grid. Every piece is boxes of one unit mesh, batched in one MultiMesh per material, so a
## whole homestead costs a handful of draw calls. A saved piece is [id, a, b, c] (ints): a cell or edge (c = 0 an edge
## along x at z = 4b, 1 an edge along z at x = 4a) or a prop's metre and its quarter turn.

const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const Mats := preload("res://scripts/mats.gd")
const Look := preload("res://scripts/look.gd")
const CELL := 4.0
const MAX_PIECES := 300
const REACH := 3.5
## How far along its line the camera stands while the wall behind the hero is not drawn (sight).
const PART_AT := 0.55
## How far from the hero the mouse may build.
const MOUSE_REACH := 14.0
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
	"watch": {"short": "TOWER", "label": "Watchtower", "kind": "prop", "cost": {"oak_log": 10, "copper_ore": 4}},
	# A clan's camp (clan.gd): it comes with the claim, so it is not in ORDER and not taken down piece by piece.
	"pale": {"short": "FENCE", "label": "Camp fence", "kind": "edge", "cost": {}, "tall": true},
	"campgate": {"short": "GATE", "label": "Camp gate", "kind": "edge", "cost": {}, "tall": true},
	"palisade": {"short": "TIMBER", "label": "Timber wall", "kind": "edge", "cost": {}, "tall": true},
	"timbergate": {"short": "GATE", "label": "Timber gate", "kind": "edge", "cost": {}, "tall": true},
	"rampart": {"short": "STONE", "label": "Stone wall", "kind": "edge", "cost": {}, "tall": true},
	"stonegate": {"short": "GATE", "label": "Stone gate", "kind": "edge", "cost": {}, "tall": true},
	"bastion": {"short": "IRON", "label": "Iron-bound wall", "kind": "edge", "cost": {}, "tall": true},
	"keepgate": {"short": "GATE", "label": "Iron-bound gate", "kind": "edge", "cost": {}, "tall": true},
	"tenshu": {"short": "KEEP", "label": "Clan keep", "kind": "tower", "cost": {}},
	"standard": {"short": "BANNER", "label": "Clan banner", "kind": "prop", "cost": {}},
	"vault": {"short": "VAULT", "label": "Clan vault", "kind": "prop", "cost": {}},
}
const ORDER := ["floor", "wall", "door", "stone", "fence", "roof", "fire", "bench", "banner"]
## Built like those, but only by a clan on its land.
const CLAN_ORDER := ["watch"]
const STEP_BACK := "Step back"
const WALLED := ["wall", "door", "stone"]

var ow: Node
var active := false
## The hold-and-flick menu.
var wheel: RefCounted
## The mouse aims (the HUD's _build_input says so when it moves; a gamepad takes it back), at this place on the screen.
var mouse := false
var at := Vector2.ZERO
## A run being laid: the last piece laid, or [] when the button is up.
var _run: Array = []
## Where the run began, while it is one piece long and may still turn to follow the mouse.
var _start := Vector3.INF
## What was placed since the land was loaded, newest last: a list of pieces for each press or run.
var _placed: Array = []
var pick := "floor"
## The clan's plan being placed (overworld_clan_plans.gd) instead of a piece, or -1.
var stamp := -1
## The clan's camp: pieces that stand with the player's own but are not theirs to take (overworld_clan.gd sets them), and
## the colour of its cords.
var camp: Array = []
var cord := Color("#D23A2A")
## Other clans' camps near by: [{"pieces": [...], "cord": Color, "mask"}], drawn and solid like the player's own (raid.gd sets them).
var others: Array = []
## Their walls by the cells they stand round, for their roofs.
var others_walls := {}
## Where the banners of the camps drawn now stand: "in" for a wall's fighting step (overworld_clan_walk.gd).
var banners: Array = []
var _crest := ""  # the mask on the banner being drawn, when it is another clan's
var _dyes := {}
## How whole a piece on the clan's land is, 0 to 1, by its slot (overworld_clan_harm.gd); those not named are whole.
var wear := {}
## Craft stations among the pieces, as land entities (Overworld._collect_ents adds them).
var ents: Array = []
var _root: Node3D
var _ghost: Node3D
var _ghost_ok: Material
var _ghost_bad: Material
var _plan := {}
var _asked := 0
## The land's trees and rocks as [place, radius], and the frame they were read in (in_way).
var _stands: Array = []
var _stands_at := -1
var _ghost_key := ""
## What stops a body and what holds one, by 4 m cell: solids (solids.gd).
var _blocks := {}
var _floors := {}
## The solids of walls the camera must not end up behind: those with no roof over them.
var _screens: Array = []
## The modelled stretches of wall and gate: [their MultiMesh, which one in it, its Transform3D, whether it is hidden].
var _stretches: Array = []
var _parted := false
## Those of them that are drawn as models, kept apart: they can give way to the camera (sight).
var _modelled: Array = []
## For a fight's camera (clear_fight): every MultiMesh with the piece each of its parts belongs to; the pieces near the
## fight as [the box round it, its parts as [MultiMesh, which one in it, its Transform3D]]; and which of those are hidden.
var _parts: Array = []
var _near := {}
var _unseen := {}
var _eye := Vector3.INF


func _init(owner_world: Node) -> void:
	ow = owner_world
	wheel = (load("res://scripts/overworld_build_wheel.gd") as GDScript).new(self)
	mouse = not Look.touch()
	at = ow.get_viewport().get_mouse_position()


## In the shared war what is built is the clan's: Run.data.builds is then its state's own list, clan.gd changes it, and
## war_online.gd asks the server for the same.
func _war() -> bool:
	return ow.get("raid") != null and ow.raid.online


## Read the save's pieces (JSON gives floats; the rules compare whole numbers) and build them.
func load_saved() -> void:
	if _war():
		_rebuild()
		return
	var clean: Array = []
	for p in Run.data.get("builds", []):
		if p is Array and p.size() == 4 and (ORDER.has(p[0]) or CLAN_ORDER.has(p[0])):
			clean.append([String(p[0]), int(p[1]), int(p[2]), int(p[3])])
	Run.data.builds = clean
	_rebuild()


## The key that makes a piece's spot unique: a cell, an edge or a prop's metre.
static func slot(p: Array) -> String:
	var kind: String = PIECES[p[0]].kind
	return "%s|%d|%d|%d" % [kind if kind != "prop" else "p", p[1], p[2], p[3] if kind == "edge" else 0]


## What can be picked now.
func order() -> Array:
	return ORDER + (CLAN_ORDER if ow.clan != null and ow.clan.has() else [])


## Where a piece goes: the ground under the mouse (within reach of the hero), else the spot in front of the hero.
func spot() -> Vector3:
	if mouse and not Look.touch():
		var from: Vector3 = ow.cam.project_ray_origin(at)
		var dir: Vector3 = ow.cam.project_ray_normal(at)
		var p := from
		# Long strides high up, short ones near the ground.
		for i in 60:
			var gap: float = p.y - ow.walk_y(p.x, p.z)
			if gap <= 0.02:
				break
			p += dir * maxf(gap * 0.7, 0.15)
		# The camera is low, so most of the screen is far away: aim there and the piece stands as far off as it may.
		var hero := Vector3(ow.hero_pos.x, p.y, ow.hero_pos.z)
		return hero + (p - hero).limit_length(MOUSE_REACH - CELL * 0.5)
	return ow.hero_pos + Vector3(-sin(ow.hero_yaw), 0, -cos(ow.hero_yaw)) * REACH


## The plan for placing the picked piece at spot(): {"p": piece, "why": reason or "", "boxes": [...]}.
func plan() -> Dictionary:
	if stamp >= 0:
		var all: Array = ow.clan.plans.pieces_at(stamp, spot())
		if all == _plan.get("p", []) and Time.get_ticks_msec() < _asked:
			return _plan
		_asked = Time.get_ticks_msec() + 400
		var some: Array = []
		for q in all:
			some.append_array(boxes(q))
		return {"p": all, "why": ow.clan.plans.why_not(all), "boxes": some}
	var p := piece_at(spot())
	return {"p": p, "why": _why_here(p), "boxes": boxes(p)}


## why_not, and within the mouse's reach.
func _why_here(p: Array) -> String:
	if mouse and centre(p).distance_to(Vector2(ow.hero_pos.x, ow.hero_pos.z)) > MOUSE_REACH:
		return "Too far, walk closer"
	return why_not(p)


## The picked piece on the grid at t.
func piece_at(t: Vector3) -> Array:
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
	return p


## "" when the piece may go there, else why not (shown on the HUD).
## paid: as part of a clan's plan, paid for already, whose roofs may come before their walls are up.
func why_not(p: Array, paid := false) -> String:
	var def: Dictionary = PIECES[p[0]]
	var c := centre(p)
	if (Run.data.builds as Array).size() >= MAX_PIECES:
		return "No more room: %d pieces at most" % MAX_PIECES
	for q in Run.data.builds + camp + _theirs():
		if slot(q) == slot(p):
			return "Something is built there"
	if _war():
		if not ow.raid.on():
			return "The war is out of reach"
		if not ow.clan.has():
			return "Plant a banner or join a clan first (C)"
		var no: String = ow.clan.Clan.may_build(ow.clan.state(), p)
		if no != "":
			return no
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
	if def.kind == "roof" and not paid and _walls_round(p[1], p[2]) < 2:
		return "A roof needs two walls under it"
	if p[0] == "watch":
		var no: String = ow.clans().Clan.may_watch(Run.data.clan, Run.data.builds, p[1], p[2])
		if no != "":
			return no
	for m in def.cost if not paid else {}:
		if Run.mat(m) < int(def.cost[m]):
			return "Needs %d %s (you have %d)" % [def.cost[m], Craft.MATS[m].name, Run.mat(m)]
	if def.kind != "edge" and def.kind != "roof":
		var e := Vector3(c.x, 0, c.y)
		if ow.hero_pos.distance_to(e) < (2.0 if p[0] == "watch" else 1.2):
			return STEP_BACK
	if def.kind == "edge":
		# The mouse can point at the hero's own feet: a wall there would hold them.
		var along := Vector2(CELL * 0.5, 0) if int(p[3]) == 0 else Vector2(0, CELL * 0.5)
		var hero := Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if hero.distance_to(Geometry2D.get_closest_point_to_segment(hero, c - along, c + along)) < 0.9:
			return STEP_BACK
	return "" if paid else in_way(p)


## What of the land stands where p would, so that it would come through it: a tree, a rock, a post. "" when nothing does.
## A roof is over it all. What is paid for already goes up (overworld_clan_plans.gd asks this before a plan is paid).
func in_way(p: Array) -> String:
	var kind: String = PIECES[p[0]].kind
	if kind == "roof":
		return ""
	if _stands_at != Engine.get_process_frames():
		_stands_at = Engine.get_process_frames()
		_stands = []
		for ch in ow._chunks.values():
			for o: Vector3 in ch.obstacles:
				_stands.append([Vector2(o.x, o.y), o.z])
			for s in ch.solids:
				# Boulders, but not the low ones a floor covers. Whole buildings stand in places that may not be built on.
				if s[5] == 0.0 and s[7] + s[8] > Land.height(s[0], s[1]) + 0.5:
					_stands.append([Vector2(s[0], s[1]), s[4] - Solids.BODY])
	var half := Vector2(2, 2) if kind == "cell" else Vector2(0.6, 0.6)
	if kind == "edge":
		half = Vector2(2, 0.2) if int(p[3]) == 0 else Vector2(0.2, 2)
	var c := centre(p)
	for s in _stands:
		var off: Vector2 = (s[0] - c).abs() - half
		if off.x < s[1] and off.y < s[1] and off.max(Vector2.ZERO).length() < s[1] - 0.1:
			return "A tree or a rock is in the way"
	return ""


func place() -> void:
	var pl := plan()
	if stamp >= 0:
		tell(_stamp(pl.p))
		return
	var why: String = pl.why if pl.why != "" else add(pl.p)
	if why == "":
		_placed.append([pl.p])
	tell(why)


## Stamp the clan's plan: the vault pays, and building is over (its pieces go up by themselves).
func _stamp(all: Array) -> String:
	var why: String = ow.clan.plans.stamp(all)
	if why == "":
		stamp = -1
		active = false
		_show_ghost()
		Run.captions.append("The vault has paid. It goes up while you are here.")
	return why


## Say why something was refused ("" when it was done).
func tell(why: String) -> void:
	if why != "":
		Run.captions.append(why + ".")
	Sfx.ui("ui_close" if why != "" else "ui_click")


## The mouse button goes down on the land: place there and start a run. False when nothing can go there (the press then
## turns the camera, as it does when not building).
func press(pos: Vector2) -> bool:
	at = pos
	mouse = true
	var pl := plan()
	if stamp >= 0:
		if pl.why == "":
			tell(_stamp(pl.p))
		return pl.why == ""
	if pl.why != "" or add(pl.p) != "":
		return false
	_run = pl.p
	_start = spot()
	_placed.append([pl.p])
	Sfx.ui("ui_click")
	return true


## The mouse moves with the button down: lay on from the last piece, a straight line for walls. Pieces that may not go
## where the run passes are left out.
func drag(pos: Vector2) -> void:
	at = pos
	if _run.is_empty() or PIECES[_run[0]].kind == "prop":
		return
	lay(spot())


func lay(t: Vector3) -> void:
	_turn(t)
	var a := Vector2i(_run[1], _run[2])
	var to := Vector2i(floori(t.x / CELL), floori(t.z / CELL))
	if PIECES[_run[0]].kind == "edge":
		to = Vector2i(to.x, a.y) if int(_run[3]) == 0 else Vector2i(a.x, to.y)
	var n := maxi(absi(to.x - a.x), absi(to.y - a.y))
	if n == 0 or n > 12:
		return
	var laid := 0
	for i in range(1, n + 1):
		var p := [_run[0], a.x + roundi((to.x - a.x) * i / float(n)), a.y + roundi((to.y - a.y) * i / float(n)), _run[3]]
		if _why_here(p) == "":
			_pay(p)
			(_placed[-1] as Array).append(p)
			laid += 1
	_run = [_run[0], to.x, to.y, _run[3]]
	if laid > 0:
		_changed()
		Sfx.ui("ui_click")


## A first wall that lies across the way the mouse then goes is laid again along it.
func _turn(t: Vector3) -> void:
	var d := t - _start
	if not _start.is_finite() or maxf(absf(d.x), absf(d.z)) < CELL * 0.6:
		return
	var c := 0 if absf(d.x) > absf(d.z) else 1
	if PIECES[_run[0]].kind == "edge" and c != int(_run[3]):
		var p := [_run[0], floori(_start.x / CELL), roundi(_start.z / CELL), 0] if c == 0 else [_run[0], roundi(_start.x / CELL), floori(_start.z / CELL), 1]
		var i := (Run.data.builds as Array).find(_run)
		if i < 0 or _why_here(p) != "" or take(i) != "":
			return
		add(p)
		_placed[-1] = [p]
		_run = p
	_start = Vector3.INF


func release() -> void:
	_run = []
	_start = Vector3.INF


## From the wheel: build this piece next.
func choose(id: String, on := true) -> void:
	stamp = -1
	pick = id
	active = on
	_show_ghost()
	if ow.clan != null:
		ow.clan.cancel()


## From the wheel: place the clan's plan i next.
func choose_plan(i: int) -> void:
	choose(pick)
	stamp = i
	_plan = {}


func _site() -> bool:
	return ow.clan != null and ow.clan.has() and not ow.clan.plans.site().is_empty()


func can_undo() -> bool:
	return _site() or not _placed.is_empty()


## Take back the last press or run. Returns "" or why not.
func undo() -> String:
	if _site():
		return ow.clan.plans.call_off()
	while not _placed.is_empty():
		var some := false
		var back: Array = _placed.pop_back()
		back.reverse()
		for p in back:
			var i := (Run.data.builds as Array).find(p)
			if i >= 0:
				var why := take(i)
				if why != "":
					back.reverse()
					_placed.append(back)
					return why
				some = true
		if some:
			return ""
	return "Nothing to undo"


## Whether built piece i was struck in a raid and is not whole again.
func hurt(i: int) -> bool:
	return ow.clan != null and not ow.clan.harm.entry(i).is_empty()


func can_swap(i: int) -> bool:
	return i >= 0 and i < (Run.data.builds as Array).size() and PIECES[Run.data.builds[i][0]].kind == "edge"


## Change wall, doorway, stone wall or fence i into another: the old one's materials come back and pay toward it.
func swap(i: int, id: String) -> String:
	if not can_swap(i):
		return "Point at a wall, doorway or fence to swap it"
	var p: Array = Run.data.builds[i]
	if hurt(i):
		return "It is damaged: mend it first"
	if p[0] == id:
		return "It is a %s already" % String(PIECES[id].label).to_lower()
	if not WALLED.has(id):
		for q in Run.data.builds:
			if PIECES[q[0]].kind == "roof" and _roof_needs(q, p):
				return "Take the roof down first"
	var net := {}
	for m in PIECES[id].cost:
		net[m] = -int(PIECES[id].cost[m])
	for m in PIECES[p[0]].cost:
		net[m] = int(net.get(m, 0)) + int(PIECES[p[0]].cost[m])
	for m in net:
		if Run.mat(m) + int(net[m]) < 0:
			return "Needs %d more %s" % [-int(net[m]) - Run.mat(m), Craft.MATS[m].name]
	if _war():
		var paid := {}
		for m in net:
			paid[m] = -int(net[m])
		var no: String = _order({"do": "swap", "p": p.duplicate(), "id": id, "paid": paid, "own": _just_built(p)})
		if no != "":
			return no
	for m in net:
		Run.add_mat(m, int(net[m]))
	for g in _placed:
		var k := (g as Array).find(p)
		if k >= 0:
			g[k] = [id, p[1], p[2], p[3]]
	if not _war():
		Run.data.builds[i] = [id, p[1], p[2], p[3]]
	_changed()
	return ""


## One of the clan's building orders, done here and asked of the server.
func _order(c: Dictionary) -> String:
	c["by"] = ow.clan.me()
	return ow.clan.Clan.act(Run.data.clan, c, ow.clan.now())


func _just_built(p: Array) -> bool:
	return _placed.any(func(g): return p in g)


func afford(id: String) -> bool:
	for m in PIECES[id].cost:
		if Run.mat(m) < int(PIECES[id].cost[m]):
			return false
	return true


func cost_text(id: String) -> String:
	var parts: Array = []
	for m in PIECES[id].cost:
		parts.append("%d %s" % [PIECES[id].cost[m], Craft.MATS[m].name])
	return ", ".join(parts)


## The piece the mouse is on, else the one nearest the spot in front of the hero: its index, or -1.
func pointed() -> int:
	if not mouse or Look.touch():
		return _nearest(spot())
	return _on_ray(Run.data.builds)[0]


## The stretch of the camp's wall the mouse is on, or -1 when it is on none or on something of the player's before it.
func pointed_camp() -> int:
	if camp.is_empty():
		return -1
	if not mouse or Look.touch():
		var t := spot()
		var near := -1
		var nd := 3.0
		for i in camp.size():
			var d := Vector2(t.x, t.z).distance_to(centre(camp[i]))
			if PIECES[camp[i][0]].kind == "edge" and d < nd:
				nd = d
				near = i
		return near
	var hit := _on_ray(camp)
	return hit[0] if hit[0] >= 0 and PIECES[camp[hit[0]][0]].kind == "edge" and hit[1] < _on_ray(Run.data.builds)[1] else -1


## [the first of `list` under the mouse or -1, how far off].
func _on_ray(list: Array) -> Array:
	var from: Vector3 = ow.cam.project_ray_origin(at)
	var dir: Vector3 = ow.cam.project_ray_normal(at)
	var best := -1
	var bd := INF
	for i in list.size():
		if centre(list[i]).distance_to(Vector2(ow.hero_pos.x, ow.hero_pos.z)) > MOUSE_REACH + CELL:
			continue
		for bx in boxes(list[i]):
			# The box is the unit cube moved: meet it in its own space.
			var inv: Transform3D = (bx[1] as Transform3D).affine_inverse()
			var hit: Variant = AABB(Vector3.ONE * -0.5, Vector3.ONE).intersects_ray(inv * from, inv.basis * dir)
			if hit != null:
				var d := from.distance_to(bx[1] * (hit as Vector3))
				if d < bd:
					bd = d
					best = i
	return [best, bd]


## Build piece p if the rules allow it, paying its cost. Returns "" or why not.
func add(p: Array) -> String:
	var why := why_not(p)
	if why != "":
		return why
	_pay(p)
	_changed()
	return ""


func _pay(p: Array) -> void:
	for m in PIECES[p[0]].cost:
		Run.add_mat(m, -int(PIECES[p[0]].cost[m]))
	if _war():
		_order({"do": "build", "p": p, "paid": PIECES[p[0]].cost})
	else:
		(Run.data.builds as Array).append(p)


## Take down the piece pointed at: its materials come back.
func remove() -> void:
	var i := pointed()
	if i < 0:
		Run.captions.append("Nothing of yours to take down here.")
		return
	tell(take(i))


## The piece nearest t, within 3 m, or -1.
func _nearest(t: Vector3) -> int:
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
	return best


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
	# Broken things give back less.
	var left := 1.0
	if _war():
		left = ow.clan.harm.kept(slot(p))
		var paid := {}
		for m in PIECES[p[0]].cost:
			paid[m] = -floori(int(PIECES[p[0]].cost[m]) * left)
		var no := _order({"do": "down", "p": p.duplicate(), "paid": paid, "own": _just_built(p)})
		if no != "":
			return no
		ow.clan.harm.show_wear(self)
	else:
		list.remove_at(i)
		left = ow.clan.harm.gone(slot(p)) if ow.clan != null else 1.0
	for m in PIECES[p[0]].cost:
		Run.add_mat(m, floori(int(PIECES[p[0]].cost[m]) * left))
	_changed()
	return ""


func toggle() -> void:
	stamp = -1
	active = not active
	if ow.clan != null:
		ow.clan.cancel()
	if active:
		Run.captions.append("Building: pick a piece, then PLACE in front of you. TAKE gives a piece's materials back." if Look.touch()
			else "Building: X places, LT takes down. Hold R3 and use the right stick for the wheel." if Look.pad()
			else "Building: click to place, drag to lay a run. Hold B or the right mouse button for the wheel.")
	_run = []
	_show_ghost()


func prompt() -> String:
	return "PLACE" if _plan.get("why", "x") == "" else "BLOCKED"


func status() -> String:
	if stamp >= 0:
		var no: String = _plan.get("why", "")
		return "Plan %d: %s" % [stamp + 1, no if no != "" else "%s from the vault" % ow.clan.words(ow.clan.Clan.cut(ow.clan.state(), ow.clan.plans.bill(_plan.get("p", []))))]
	var def: Dictionary = PIECES[pick]
	if _plan.get("why", "") != "":
		return "%s: %s" % [def.label, _plan.why]
	return "%s: %s" % [def.label, cost_text(pick)]


func tick() -> void:
	# Its button was let go where the HUD could not see it (a duel, a screen).
	if wheel.on and not (Input.is_key_pressed(KEY_B) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		wheel.cancel()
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


## How far along from a to b (0 to 1, seen from above) a wall standing higher than `over` is met; 1 when none is.
func sight(a: Vector2, b: Vector2, over: float) -> float:
	if _eye != Vector3.INF:
		clear_fight(null)  # the fight is over: this is the land's own camera
	var plain := 1.0
	for s in _screens:
		if s[7] > over and absf(s[0] - a.x) < s[9] + 12.0 and absf(s[1] - a.y) < s[9] + 12.0:
			plain = minf(plain, Solids.enter(s, a, b))
	var best := plain
	for s in _modelled:
		if s[7] > over and absf(s[0] - a.x) < s[9] + 12.0 and absf(s[1] - a.y) < s[9] + 12.0:
			best = minf(best, Solids.enter(s, a, b))
	# With the hero's back to a wall there is no room before it for a camera that still has the hero in its view. A modelled
	# stretch gives way: it is not drawn while the camera looks in from where it stands. Any other wall keeps it close.
	var part: bool = best < (0.32 if _parted else 0.25) and plain > PART_AT
	_part_walls(a, a + (b - a) * (PART_AT + 0.06) if part else Vector2.INF)
	return PART_AT + 0.06 if part else best


## The modelled stretches near the line from the hero (`a`, seen from above) to the camera at `eye` are not drawn; all are
## when `eye` is INF.
func _part_walls(a: Vector2, eye: Vector2) -> void:
	if eye == Vector2.INF and not _parted:
		return
	_parted = eye != Vector2.INF
	for w in _stretches:
		var o := Vector2(w[2].origin.x, w[2].origin.z)
		var gone: bool = _parted and Geometry2D.get_closest_point_to_segment(o, a, eye).distance_to(o) < 2.7
		if gone != w[3]:
			w[3] = gone
			w[0].set_instance_transform(w[1], w[2] * Transform3D(Basis.from_scale(Vector3.ONE * 0.001)) if gone else w[2])


## While a duel is on, what is built between its camera and a fighter is not drawn: the fight is staged where the two meet,
## so a wall, the gate or the banner's pole can stand in the way. A piece once hidden stays so until the fight is over (`d`
## null), so nothing flickers as the camera moves.
func clear_fight(d: Variant) -> void:
	if d == null:
		for i in _unseen:
			_draw_piece(i, true)
		_near = {}
		_unseen = {}
		_eye = Vector3.INF
		return
	var cam: Camera3D = ow.get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(_eye) < 0.03:
		return
	if _near.is_empty():
		_part_walls(Vector2.ZERO, Vector2.INF)
		for g in _parts:
			var whole: AABB = (g[0].mesh as Mesh).get_aabb()
			for j in (g[1] as PackedInt32Array).size():
				var xf: Transform3D = g[0].get_instance_transform(j)
				if xf.origin.distance_to(d.player.global_position) < 18.0:
					var row: Array = _near.get_or_add(g[1][j], [(xf * whole).grow(0.1), []])
					row[0] = row[0].merge((xf * whole).grow(0.1))
					row[1].append([g[0], j, xf])
	_eye = cam.global_position
	var side := cam.global_basis.x * 0.45
	var marks: Array = []
	for f in [d.player] + d.foes.map(func(o): return o.node):
		if is_instance_valid(f) and f.visible:
			for h in [0.5, 1.6]:
				var at_: Vector3 = f.global_position + Vector3(0, h, 0)
				marks.append_array([at_ - side, at_ + side])
	for i in _near:
		if _unseen.has(i):
			continue
		var box: AABB = _near[i][0]
		if box.grow(0.4).has_point(_eye) or marks.any(func(m): return box.intersects_segment(_eye, m)):
			_unseen[i] = true
			_draw_piece(i, false)


func _draw_piece(i: int, on: bool) -> void:
	for r in _near[i][1]:
		r[0].set_instance_transform(r[1], r[2] if on else r[2] * Transform3D(Basis.from_scale(Vector3.ONE * 0.001)))


## The top of a built floor under (x, z), or -INF.
func floor_top(x: float, z: float) -> float:
	return float(_floors.get(Vector2i(floori(x / CELL), floori(z / CELL)), -INF))


func centre(p: Array) -> Vector2:
	match PIECES[p[0]].kind:
		"prop", "tower":
			return Vector2(p[1], p[2])
		"edge":
			return Vector2(p[1] * CELL + CELL * 0.5, p[2] * CELL) if int(p[3]) == 0 else Vector2(p[1] * CELL, p[2] * CELL + CELL * 0.5)
	return Vector2((p[1] + 0.5) * CELL, (p[2] + 0.5) * CELL)


## Points under a piece, for the rules and the ground height.
func _foot(p: Array) -> Array:
	var c := centre(p)
	match PIECES[p[0]].kind:
		"prop", "tower":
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
		if WALLED.has(q[0]) and _edge_of(q, cx, cz) and _whole(q) > 0.0:
			n += 1
	return n


func _edge_of(q: Array, cx: int, cz: int) -> bool:
	if int(q[3]) == 0:
		return q[1] == cx and (q[2] == cz or q[2] == cz + 1)
	return q[2] == cz and (q[1] == cx or q[1] == cx + 1)


## Whether roof r would lose one of its last two walls (or its floor does not matter) when p goes.
func _roof_needs(r: Array, p: Array) -> bool:
	return WALLED.has(p[0]) and _edge_of(p, r[1], r[2]) and _whole(p) > 0.0 and _whole(r) > 0.0 and _walls_round(r[1], r[2]) <= 2


## The solids of a piece (solids.gd). A doorway is its two posts and the beam over them; a roof is a gable walked under
## from inside. A floor is floor_top's; a banner stops nobody.
func _solids_of(p: Array) -> Array:
	var c := centre(p)
	var b := _base(p)
	var yaw := 0.0 if int(p[3]) == 0 else PI * 0.5
	if _whole(p) <= 0.0:
		return []  # down: nothing stops anybody
	match p[0]:
		"wall", "stone":
			return [Solids.box(c.x, c.y, yaw, CELL, 0.3 if p[0] == "wall" else 0.6, -INF, b + 3.0 * _whole(p))]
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
		"pale", "palisade", "rampart", "bastion":
			var up := _whole(p)
			return [Solids.box(c.x, c.y, yaw, CELL, {"pale": 0.25, "palisade": 0.4, "rampart": 0.9, "bastion": 1.2}[p[0]], -INF, b + _high(p) * up)]
		"campgate", "timbergate", "stonegate", "keepgate":
			var post := Vector2(1.7, 0) if int(p[3]) == 0 else Vector2(0, 1.7)
			var thick: float = {"campgate": 0.5, "timbergate": 0.7, "stonegate": 1.0, "keepgate": 1.3}[p[0]]
			var tall := b + _high(p) * _whole(p)
			return [Solids.box(c.x - post.x, c.y - post.y, yaw, 0.6, thick, -INF, tall), Solids.box(c.x + post.x, c.y + post.y, yaw, 0.6, thick, -INF, tall)]
		"vault":
			return [Solids.box(c.x, c.y, int(p[3]) * PI * 0.5, 1.8, 1.1, -INF, b + 1.15)]
		"tenshu", "watch":
			return _keep().solids(self, p)
	return []


## The last stage's walls and tower (overworld_clan_keep.gd), loaded when a clan first has some.
var _walk_look: GDScript
var _keep_look: GDScript


func _walk() -> GDScript:
	if _walk_look == null:
		_walk_look = load("res://scripts/overworld_clan_walk.gd")
	return _walk_look


func _keep() -> GDScript:
	if _keep_look == null:
		_keep_look = load("res://scripts/overworld_clan_keep.gd")
	return _keep_look


## How high a stretch of the camp's wall stands when whole.
func _high(p: Array) -> float:
	return {"pale": 2.2, "palisade": 3.2, "rampart": 4.0, "campgate": 3.8, "timbergate": 4.2, "stonegate": 4.6, "bastion": 4.8, "keepgate": 5.6}[p[0]]


## How much of that height stands now: a stretch half built or half broken is low, one that is down is 0.
func _whole(p: Array) -> float:
	var f: float = wear.get(slot(p), 1.0)
	return f if f <= 0.0 or f >= 1.0 else lerpf(0.35, 1.0, f)


## The height a roof's eaves sit at: the top of the walls round its cell.
func _roof_foot(p: Array) -> float:
	var top := _base(p) + 3.0
	for q in Run.data.builds:
		if WALLED.has(q[0]) and _edge_of(q, p[1], p[2]):
			top = maxf(top, _base(q) + 3.0)
	for q in others_walls.get(Vector2i(p[1], p[2]), []):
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
	var up_to := _whole(p)
	if up_to <= 0.0 and (ORDER.has(p[0]) or CLAN_ORDER.has(p[0])):
		# Down: a low heap, which is still there to point at and mend.
		var stuff := "wallstone" if p[0] == "stone" else "thatch" if p[0] == "roof" else "wood"
		for i in 4 if PIECES[p[0]].kind != "prop" else 1:
			var o9 := -1.5 + i if PIECES[p[0]].kind != "prop" else 0.0
			var at9 := c + (Vector2(o9, 0.25 * (i % 2)) if int(p[3]) == 0 else Vector2(0.25 * (i % 2), o9))
			add.call(stuff, Vector3(at9.x, maxf(Land.height(at9.x, at9.y), floor_top(at9.x, at9.y)) + 0.1, at9.y), Vector3(0.8, 0.35, 0.55), yaw + i * 0.7)
		return out
	match p[0]:
		"floor":
			var depth := hs.y + 0.15 - (hs.x - 0.3)
			add.call("plank", Vector3(c.x, hs.y + 0.15 - depth * 0.5, c.y), Vector3(CELL, depth, CELL))
		"wall", "stone":
			var bury := b - (hs.x - 0.3)
			var th := 0.3 if p[0] == "wall" else 0.6
			add.call("wood" if p[0] == "wall" else "wallstone", Vector3(c.x, b - bury + (3.0 * up_to + bury) * 0.5, c.y), Vector3(CELL + 0.3, 3.0 * up_to + bury, th), yaw)
		"door":
			var bury2 := b - (hs.x - 0.3)
			for side in [-1.0, 1.0]:
				var off := Vector2(side * 1.4, 0) if int(p[3]) == 0 else Vector2(0, side * 1.4)
				add.call("wood", Vector3(c.x + off.x, b - bury2 + (3.0 + bury2) * 0.5, c.y + off.y), Vector3(1.5, 3.0 + bury2, 0.3), yaw)
			if up_to > 0.6:
				add.call("wood", Vector3(c.x, b + 2.7, c.y), Vector3(CELL + 0.3, 0.6, 0.3), yaw)
		"fence":
			for side in [-1.9, 0.0, 1.9]:
				var off2 := Vector2(side, 0) if int(p[3]) == 0 else Vector2(0, side)
				add.call("wood", Vector3(c.x + off2.x, b + 0.45, c.y + off2.y), Vector3(0.2, 1.3, 0.2), yaw)
			add.call("wood", Vector3(c.x, b + 0.8, c.y), Vector3(CELL, 0.12, 0.1), yaw)
			add.call("wood", Vector3(c.x, b + 0.4, c.y), Vector3(CELL, 0.12, 0.1), yaw)
		"roof":
			var top := _roof_foot(p)
			for side in [-1.0, 1.0] if up_to > 0.6 else [1.0]:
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
		"pale":
			# Upright stakes of two heights, bound by two rails: each reaches down to its own ground.
			for i in 8:
				var o3 := -1.75 + i * 0.5
				var at3 := c + (Vector2(o3, 0) if int(p[3]) == 0 else Vector2(0, o3))
				var foot := Land.height(at3.x, at3.y) - 0.3
				var up := _whole(p)
				var high := b + (2.35 if i % 2 == 0 else 2.1) * up if up > 0.0 else b + (0.5 if i % 3 == 0 else 0.15)
				add.call("wood", Vector3(at3.x, (foot + high) * 0.5, at3.y), Vector3(0.44, high - foot, 0.18), yaw)
			for y in [0.6, 1.7] if _whole(p) >= 0.85 else [0.6] if _whole(p) > 0.0 else []:
				add.call("plank", Vector3(c.x, b + y, c.y), Vector3(CELL, 0.16, 0.3), yaw)
		"campgate":
			for side in [-1.7, 1.7]:
				var at4 := c + (Vector2(side, 0) if int(p[3]) == 0 else Vector2(0, side))
				var foot2 := Land.height(at4.x, at4.y) - 0.3
				var post2 := b + maxf(3.8 * _whole(p), 0.4)
				add.call("wood", Vector3(at4.x, (foot2 + post2) * 0.5, at4.y), Vector3(0.5, post2 - foot2, 0.5), yaw)
				if _whole(p) < 1.0:
					continue
				add.call("cord", Vector3(at4.x, b + 2.9, at4.y), Vector3(0.6, 0.3, 0.6), yaw)
			# Two beams, the upper one longer: the shape of a shrine gate.
			if _whole(p) >= 1.0:
				add.call("plank", Vector3(c.x, b + 3.1, c.y), Vector3(CELL, 0.22, 0.3), yaw)
				add.call("plank", Vector3(c.x, b + 3.85, c.y), Vector3(CELL + 1.4, 0.3, 0.6), yaw)
		"palisade", "rampart":
			var stand := _whole(p)
			var low := hs.x - 0.3
			var stone: bool = p[0] == "rampart"
			if stand <= 0.0:
				# Down: what is left lies in heaps, low enough to step over.
				for i in 4:
					var o5 := -1.5 + i * 1.0
					var at5 := c + (Vector2(o5, 0.2 * (i % 2)) if int(p[3]) == 0 else Vector2(0.2 * (i % 2), o5))
					add.call("wallstone" if stone else "wood", Vector3(at5.x, Land.height(at5.x, at5.y) + 0.05, at5.y), Vector3(0.7, 0.4, 0.6), yaw + i * 0.7)
			else:
				var body := b + _high(p) * stand
				if stone:
					# A battered stone foot, timber and plaster above it, and a tiled cap once it is whole.
					var foot3 := minf(b + 2.4, body)
					add.call("wallstone", Vector3(c.x, (low + foot3) * 0.5, c.y), Vector3(CELL + 0.5, foot3 - low, 1.0), yaw)
					if body > foot3 + 0.1:
						add.call("plank", Vector3(c.x, (foot3 + body) * 0.5, c.y), Vector3(CELL + 0.3, body - foot3, 0.7), yaw)
				else:
					add.call("wood", Vector3(c.x, (low + body) * 0.5, c.y), Vector3(CELL + 0.2, body - low, 0.4), yaw)
					for side in [-1.0, 0.0, 1.0]:
						var at6 := c + (Vector2(side * 1.35, 0) if int(p[3]) == 0 else Vector2(0, side * 1.35))
						add.call("plank", Vector3(at6.x, (low + body) * 0.5 + 0.1, at6.y), Vector3(0.3, body - low + 0.2, 0.6), yaw)
				if stand >= 1.0:
					for side in [-1.0, 1.0]:
						var out3 := Vector2(0, side * 0.32) if int(p[3]) == 0 else Vector2(side * 0.32, 0)
						add.call("tile", Vector3(c.x + out3.x, body + 0.16, c.y + out3.y), Vector3(CELL + 0.6, 0.16, 0.85 if stone else 0.7), yaw, side * 0.45)
		"timbergate", "stonegate":
			var stand2 := _whole(p)
			var heavy: bool = p[0] == "stonegate"
			var tall := b + maxf(_high(p) * stand2, 0.4)
			for side in [-1.7, 1.7]:
				var at7 := c + (Vector2(side, 0) if int(p[3]) == 0 else Vector2(0, side))
				var foot4 := Land.height(at7.x, at7.y) - 0.3
				add.call("wallstone" if heavy else "wood", Vector3(at7.x, (foot4 + tall) * 0.5, at7.y), Vector3(0.7, tall - foot4, 1.0 if heavy else 0.7), yaw)
				if stand2 >= 1.0:
					add.call("cord", Vector3(at7.x, b + 2.9, at7.y), Vector3(0.8, 0.3, 1.1 if heavy else 0.8), yaw)
			if stand2 >= 1.0:
				add.call("plank", Vector3(c.x, b + 3.4, c.y), Vector3(CELL, 0.3, 0.45), yaw)
				for side in [-1.0, 1.0]:
					var out4 := Vector2(0, side * 0.5) if int(p[3]) == 0 else Vector2(side * 0.5, 0)
					add.call("tile", Vector3(c.x + out4.x, tall + 0.2, c.y + out4.y), Vector3(CELL + 1.6, 0.2, 1.3), yaw, side * 0.4)
		"standard":
			var turn := int(p[3]) * PI * 0.5
			var out2 := Vector2(0.55, 0).rotated(-turn)
			if up_to <= 0.0:
				# Broken: a stump, and the pole and cloth on the ground.
				add.call("wood", Vector3(c.x, b + 0.3, c.y), Vector3(0.16, 1.0, 0.16))
				add.call("wood", Vector3(c.x + out2.x * 4.0, b + 0.12, c.y + out2.y * 4.0), Vector3(4.2, 0.14, 0.14), turn)
				add.call("cord", Vector3(c.x + out2.x * 4.0, b + 0.08, c.y + out2.y * 4.0), Vector3(2.4, 0.06, 1.0), turn)
				return out
			add.call("wood", Vector3(c.x, b + 2.6, c.y), Vector3(0.16, 5.6, 0.16))
			add.call("wood", Vector3(c.x + out2.x, b + 5.1, c.y + out2.y), Vector3(1.4, 0.1, 0.1), turn)
			add.call("cord", Vector3(c.x + out2.x, b + 3.6, c.y + out2.y), Vector3(1.0, 2.9, 0.06), turn)
			# The clan's mask: a plain patch here, drawn finer on the desktop tier (Kit.town).
			add.call("crest_" + _crest if _crest != "" else "paper" if (Run.data.clan as Dictionary).is_empty() else "crest_" + String(Run.data.clan.mask), Vector3(c.x + out2.x, b + 4.1, c.y + out2.y), Vector3(0.6, 0.6, 0.1), turn)
		"vault":
			var face := int(p[3]) * PI * 0.5
			add.call("plank", Vector3(c.x, b + 0.4, c.y), Vector3(1.7, 1.0, 1.0), face)
			add.call("wood", Vector3(c.x, b + 1.0, c.y), Vector3(1.85, 0.3, 1.15), face)
			for sx2 in [-0.55, 0.55]:
				var band := Vector2(sx2, 0).rotated(-face)
				add.call("cord", Vector3(c.x + band.x, b + 0.62, c.y + band.y), Vector3(0.14, 1.12, 1.2), face)
			add.call("paper", Vector3(c.x, b + 0.75, c.y), Vector3(0.3, 0.5, 1.22), face)
		"bastion", "keepgate", "tenshu", "watch":
			_keep().boxes(self, p, add)
	out.append_array(_walk().parts(self, p))
	return out


func _mat(key: String) -> Material:
	if key.begins_with("crest_"):
		key = "paper"
	if key.begins_with("cord_"):  # another clan's
		return _dyed(key, ow.clan.Clan.CORDS[key.trim_prefix("cord_")])
	match key:
		"cord": return _dyed("cord", cord)
		"tile": return _dyed("tile", Color("#2C3557"))
		"hip", "skirt": return _dyed("tile", Color("#2C3557"))
		"iron": return _dyed("iron", Color("#23262E"))
		"paper": return _dyed("paper", Color("#EFE7D2"))
		"daub": return _dyed("daub", Color("#CFC6B2"))
		"plank": return Kit.mat("plank", Color("#6B5236"))
		"wallstone": return Kit.mat("wallstone", Color("#6E6A62"))
		"thatch": return Kit.mat("thatch", Color(0.4, 0.22, 0.14))
		"cloth_red": return Kit.mat("cloth_red", Color("#8E2A22"))
		"fire": return Kit.mat("fire", Color(1.0, 0.55, 0.15), 0.5, 4.0)
	return Kit.mat("wood", Color(0.34, 0.22, 0.12))


## A clan's own colour, kept in the cel look too (which turns every colour but red and ember into a grey): it is how clans
## are told apart.
func _dyed(key: String, col: Color) -> Material:
	if not _dyes.has(key):
		_dyes[key] = Mats.fresh({"roughness": 0.9})
	(_dyes[key] as StandardMaterial3D).albedo_color = col
	return _dyes[key]


func _theirs() -> Array:
	var out: Array = []
	for o in others:
		out.append_array(o.pieces)
	return out


func _changed() -> void:
	_rebuild()
	ow._collect_ents()
	if active:
		_plan = plan()
		_show_ghost()
	Run.save()


## The camp's modelled pieces (overworld_clan_pieces.gd), in the cel look.
var _pieces: GDScript


## What is drawn for piece p of `list`: its model where there is one, in the clan's colour `hue`, else its boxes.
func _drawn(p: Array, list: Array, hue: Color) -> Array:
	if not camp_piece(p) or not Look.cel():
		return boxes(p)
	if _pieces == null:
		_pieces = load("res://scripts/overworld_clan_pieces.gd")
	if not _pieces.OF.has(p[0]):
		return boxes(p)
	# Out is away from the banner in the middle of the piece's own land.
	var o := centre(p)
	var way := Vector2(0, 1)
	var near := INF
	for q in list:
		if q[0] == "standard" and centre(q).distance_to(o) < near:
			near = centre(q).distance_to(o)
			way = o - centre(q)
	var mask: String = _crest if _crest != "" else (Run.data.clan as Dictionary).get("mask", "fox")
	var out: Array = _pieces.parts(self, p, way, hue, mask)
	out.append_array(_walk().parts(self, p))
	# On cloth the clan's mask is painted, where the boxes have a plain patch.
	if p[0] == "standard" and _whole(p) > 0.0 or p[0] == "tenshu" and _whole(p) >= 1.0:
		var crest: Array = boxes(p).filter(func(bx): return bx[0] == "paper" or bx[0].begins_with("crest_"))
		if not crest.is_empty():
			out.append(["piece_crest_%s_x" % mask, crest[-1][1] * Transform3D(Basis.from_scale(Vector3(1, 1, 1.9) if p[0] == "standard" else Vector3(0.9, 0.9, 1)))])
	return out


## Whether p is one of the clan's own pieces, rather than a homestead's.
static func camp_piece(p: Array) -> bool:
	return not ORDER.has(p[0])


## Rebuild the batches, blockers, floor tops and stations from Run.data.builds.
func _rebuild() -> void:
	if _root != null:
		_root.queue_free()
		_root = null
	var list: Array = (Run.data.builds as Array).duplicate()
	var own := {}
	for p in list:
		own[slot(p)] = true
	for p in camp:
		if not own.has(slot(p)):  # what the player built there first stays
			list.append(p)
	var mine := list.size()
	var whose: Array = []
	for o in others:
		for p in o.pieces:
			list.append(p)
			whose.append(o.state)
	if not list.is_empty():
		_root = Node3D.new()
		ow.add_child(_root)
	_blocks = {}
	_floors = {}
	_screens = []
	_stretches = []
	_parted = false
	_modelled = []
	clear_fight(null)
	_parts = []
	ents = []
	others_walls = {}
	banners = []
	for p in list:
		if p[0] == "standard":
			banners.append(centre(p))
	var roofed := {}
	for i in list.size():
		var p: Array = list[i]
		if PIECES[p[0]].kind == "cell":
			var hs := _heights(p)
			_floors[Vector2i(p[1], p[2])] = hs.y + 0.15
		elif p[0] == "roof" and _whole(p) > 0.0:
			roofed[Vector2i(p[1], p[2])] = true
		elif i >= mine and WALLED.has(p[0]):
			for at_ in _cells_by(p):
				others_walls.get_or_add(at_, []).append(p)
	var groups := {}
	var whose_part := {}
	var walls := {}
	for i in list.size():
		var p: Array = list[i]
		var def: Dictionary = PIECES[p[0]]
		_crest = "" if i < mine else String(whose[i - mine].mask)
		var drawn := _drawn(p, list, cord if i < mine else ow.clan.Clan.CORDS[whose[i - mine].cord])
		if def.kind == "edge" and String(drawn[0][0]).begins_with("piece_"):
			walls[drawn[0][1]] = true
			for bx in _walk().parts(self, p).slice(0, 3):  # its fighting step's deck and posts go with it, the stairs stay
				walls[bx[1]] = true
		for bx in drawn:
			var key: String = bx[0] if i < mine or bx[0] != "cord" else "cord_" + String(whose[i - mine].cord)
			if not groups.has(key):
				groups[key] = []
			groups[key].append(bx[1])
			(whose_part.get_or_add(key, []) as Array).append(i)
		_crest = ""
		var c := centre(p)
		var k := Vector2i(floori(c.x / CELL), floori(c.y / CELL))
		if not _blocks.has(k):
			_blocks[k] = []
		var solid := _solids_of(p)
		_blocks[k].append_array(solid)
		# The fighting step and its stairs. The camera keeps out from under the step, as it keeps out of the wall; the
		# stairs are low, and it looks over them.
		var walk: Array = _walk().solids(self, p)
		_blocks[k].append_array(walk)
		_screens.append_array(walk.filter(func(s_: Array) -> bool: return s_[6] != -INF))
		if def.kind == "edge" and p[0] != "fence" and p[0] != "door" and not _cells_by(p).any(func(at_): return roofed.has(at_)):
			(_modelled if String(drawn[0][0]).begins_with("piece_") else _screens).append_array(solid)
		if def.has("station") and _whole(p) > 0.0:
			ents.append({"id": "build_%d_%d" % [p[1], p[2]], "type": "station", "skill": def.station, "label": def.label,
				"pos": Vector3(c.x, _base(p), c.y), "height": 1.6, "node": null})
	for key in groups:
		var xfs: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var model: bool = key.begins_with("piece_")
		# On the desktop tier roofs are tiled and flags crested: the same boxes, another mesh.
		var fine: Array = Kit.town().piece(key) if Kit.dressed() and not model else []
		mm.mesh = _pieces.mesh(key) if model else fine[0] if not fine.is_empty() else Kit.mesh("hip" if key == "skirt" else key if key == "hip" else "block")
		mm.instance_count = xfs.size()
		for j in xfs.size():
			mm.set_instance_transform(j, xfs[j])
		_parts.append([mm, PackedInt32Array(whose_part[key])])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = Kit.baked_mat() if model else fine[1] if not fine.is_empty() else _mat(key)
		if model:
			mmi.material_overlay = _pieces.line()
		for j in xfs.size():
			if walls.has(xfs[j]):
				_stretches.append([mm, j, xfs[j], false])
		_root.add_child(mmi)  # (groups is empty when _root is null)
	# With the hero's back to a wall the camera stands in it or in its fighting step: they thin out before the lens, as all
	# else on the land does (overworld_terrain.gd _finish_chunk).
	if _root != null and Kit.dressed():
		Kit.dress().thin_near(_root)


## The two cells an edge stands between.
static func _cells_by(p: Array) -> Array:
	return [Vector2i(p[1], p[2]), Vector2i(p[1], p[2] - 1) if int(p[3]) == 0 else Vector2i(p[1] - 1, p[2])]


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

extends RefCounted

## The map in the corner while exploring the land, and the marks it shares with the full map (world_hud_map.gd): who and
## what is about. It turns with the view, so up is always the way the camera looks. A tap opens the full map; V, or the
## full map's button, makes it larger or puts it away (kept in the save's settings, `mini`).
##
## What it may tell: strangers and foes only while they are near (REACH, and in the shared war only those the server
## says are in sight), clanmates wherever they are, and another clan's camp only once it has been found.

const Look := preload("res://scripts/look.gd")
const LandMap := preload("res://scripts/land_map.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
## Loaded only when asked for: a hero with no clan never pays for its rules (docs/PERF_BUDGET.md, "The east's pack").
static var Clan: GDScript:
	get:
		return load("res://scripts/clan.gd")

## Radius on the screen, metres to its rim.
const SIZES := {"small": [80.0, 48.0], "large": [122.0, 68.0]}
const ORDER := ["small", "large", "off"]
const REACH := 70.0  # no stranger further off than this is ever told of, on either map
const FOE := Color("#D23A2A")
const CALM_FOE := Color("#B98A7E")
const FOLK := Color("#F2C14E")
const PLAYER := Color("#FFFFFF")
const MATE := Color("#59B7FF")
const WORK := Color("#D9A441")
const GROWTH := Color("#4E7A55")
const EMBER := Color("#FF6A1A")

var h: WorldHud
var _v := PackedVector2Array()
var _c := PackedColorArray()
var _ix := PackedInt32Array()
var _rocks: ArrayMesh
var _rocks_at := Vector2.INF
var _rocks_n := -1
static var _unit := PackedVector2Array()

## The player's own mark on the map, or INF.
static var pin := Vector2.INF


func _init(hud: WorldHud) -> void:
	h = hud
	if _unit.is_empty():
		for i in 14:
			_unit.append(Vector2.from_angle(TAU * i / 14.0))


static func size_name() -> String:
	var s := str(Run.data.settings.get("mini", "small"))
	return s if s in ORDER else "small"


static func step() -> void:
	Run.data.settings["mini"] = ORDER[(ORDER.find(size_name()) + 1) % ORDER.size()]
	Run.save()


## Whether it is up: in the tower, and on the open land in the story or the shared war, in the cel look, and not under the thumb build bar.
func shown() -> bool:
	var w: Variant = h.world
	if not Look.cel() or size_name() == "off" or not (w is Overworld or Run.is_tower(w)):
		return false
	if Run.is_tower(w):
		return true
	if w.war != null:
		return false
	# Deep in the Wuthering of Howarth Edge there is no map to go by: only the lanterns (docs/HOWARTH.md).
	if Look._a_mist > 0.04:
		return false
	return w.build == null or not w.build.active or not Look.touch()


func centre() -> Vector2:
	var r: float = SIZES[size_name()][0]
	return Vector2(h.size.x - maxf(36.0, Look.side) - r, 118.0 + r)


## A tap on it opens the full map. Not in a fight, where the right of the screen is for blows.
func press(pos: Vector2) -> bool:
	if not shown() or pos.distance_to(centre()) > float(SIZES[size_name()][0]) + 6.0 or (h.world is Overworld and h.world.raid != null and h.world.raid.on() and not h.world.raid.online):
		return false
	h.open("map")
	return true


# ---------------------------------------------------------------- who and what is about

## Everything to mark within `reach` metres of the hero: [what, place, colour, label]. `what`: foe, boss, folk, ask (someone
## with a quest to give or finish), player, mate, work (smith, store, bench), chest, growth. Mates come from anywhere.
static func about(w: Overworld, reach: float) -> Array:
	var out: Array = []
	var me := Vector2(w.hero_pos.x, w.hero_pos.z)
	var near := minf(reach, REACH)
	var fights: bool = w.raid != null and w.raid.on()
	for e: Dictionary in w.ents:
		var p := Vector2(e.pos.x, e.pos.z)
		if p.distance_squared_to(me) > near * near:
			continue
		match String(e.type):
			"foe": out.append(["foe", p, CALM_FOE if Land.calm_level(e.biome) >= 3 else FOE, e.label])
			"qfoe": out.append(["boss", p, FOE, e.label])
			"npc", "smith":
				var asks: bool = e.id != "villager" and Quests.marker(e.id) != ""
				out.append(["ask" if asks else "folk", p, FOLK, e.label])
			"player": out.append(["player", p, PLAYER, e.label])
			"store", "station", "task", "clan_vault", "brazier", "board": out.append(["work", p, WORK, e.label])
			"chest": out.append(["chest", p, WORK, e.label])
			"node": out.append(["growth", p, GROWTH, e.label])
	if w.jam != null and is_instance_valid(w.jam.fig) and w.jam.state in ["air", "landed"]:  # not while he hides in his tree
		var j: Vector3 = w.jam.fig.position
		if Vector2(j.x, j.z).distance_to(me) < near:
			out.append(["boss", Vector2(j.x, j.z), FOE, "Jamsheed"])
	if not fights:
		return out
	# The war's own figures: raiders and guards on a test start, or the players the war's server says are in sight.
	var mine := ""
	if w.raid.online:
		mine = w.raid._mine
		for f: Array in w.raid._view.get("f", []):
			out.append(["mate", Vector2(float(f[1]), float(f[2])) * 0.01, MATE, str(f[0])])
		for f: Array in w.raid._view.get("h", []):
			out.append(["mate", Vector2(float(f[1]), float(f[2])) * 0.01, FOE, "%s, %d garlic" % [f[0], f[3]]])
	for id: String in w.raid.sim.players:
		var q: Dictionary = w.raid.sim.players[id]
		var at := Vector2(float(q.x), float(q.z)) * 0.01
		if id == ("me" if not w.raid.online else w.raid.id) or int(q.get("hp", 1)) <= 0 or at.distance_to(me) > near:
			continue
		if mine != "" and str(q.get("clan", "")) == mine:
			if not (w.raid._view as Dictionary).has("f"):
				out.append(["mate", at, MATE, str(q.get("name", ""))])
		else:
			out.append(["foe", at, FOE, str(q.get("name", ""))])
	return out


## Clan land as [square's corner, colour, name (on its first square, else "")]. A camp nobody has found is left out.
static func land(w: Overworld) -> Array:
	var out: Array = []
	if w.clan == null:
		return out
	for s: Dictionary in ([w.clan.state()] if w.clan.has() else []) + w.clan.land.rivals():
		var theirs: bool = not w.clan.has() or not is_same(s, w.clan.state())
		for q: Array in s.get("claims", []):
			var first: bool = q == s.claims[0]
			if theirs and first and not s.get("band", false) and not s.get("seen", false):
				continue
			out.append([Vector2(q[0], q[1]) * Clan.SQUARE, Clan.CORDS[s.cord], s.name if first else ""])
	return out


# ---------------------------------------------------------------- drawing: every mark goes into one shape, one draw

func begin_marks() -> void:
	_v.clear()
	_c.clear()
	_ix.clear()


func end_marks(on: CanvasItem) -> void:
	if not _v.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), _ix, _v, _c)


func dot(at: Vector2, r: float, col: Color) -> void:
	var n := _unit.size()
	var b := _v.size()
	for q in _unit:
		_v.append(at + q * r)
		_c.append(col)
	for i in range(1, n - 1):
		_ix.append_array([b, b + i, b + i + 1])


## A convex shape.
func shape(at: Vector2, pts: Array, k: float, turn: float, col: Color) -> void:
	var b := _v.size()
	for q: Vector2 in pts:
		_v.append(at + q.rotated(turn) * k)
		_c.append(col)
	for i in range(1, pts.size() - 1):
		_ix.append_array([b, b + i, b + i + 1])


const DART := [Vector2(0, -1.25), Vector2(0.8, 0.85), Vector2(-0.8, 0.85)]
const HAT := [Vector2(-1.15, 0.7), Vector2(0, -0.95), Vector2(1.15, 0.7)]


## One of about()'s marks, `k` times its usual size.
func mark(kind: String, at: Vector2, col: Color, k := 1.0) -> void:
	match kind:
		"growth": dot(at, 2.0 * k, Color(col, 0.8))
		"foe":
			dot(at, 5.4 * k, InkUi.INK)
			dot(at, 3.9 * k, col)
		"boss":
			dot(at, 8.4 * k, InkUi.INK)
			dot(at, 6.6 * k, col)
			dot(at, 2.4 * k, InkUi.PAPER)
		"work", "chest":
			shape(at, HAT, 7.0 * k, 0.0, InkUi.INK)
			shape(at + Vector2(0, 0.4 * k), HAT, 4.5 * k, 0.0, col)
		"ask":
			dot(at, 8.0 * k, InkUi.INK)
			dot(at, 6.4 * k, col)
			shape(at, [Vector2(-1.5, -4.6), Vector2(1.5, -4.6), Vector2(0.8, 1.2), Vector2(-0.8, 1.2)], k, 0.0, InkUi.INK)
			dot(at + Vector2(0, 3.2) * k, 1.2 * k, InkUi.INK)
		_:
			dot(at, 6.2 * k, InkUi.INK)
			dot(at, 4.6 * k, col)


## The hero: a dart the way they face.
func me(at: Vector2, turn: float, k := 1.0) -> void:
	shape(at, DART, 9.6 * k, turn, InkUi.INK)
	shape(at, DART, 6.4 * k, turn, InkUi.PAPER)


## A small flag planted at `at`.
func flag(at: Vector2, k := 1.0) -> void:
	shape(at, [Vector2(-1.4, 1), Vector2(-1.4, -15), Vector2(1.4, -15), Vector2(1.4, 1)], k, 0.0, InkUi.INK)
	shape(at, [Vector2(-0.5, -17), Vector2(13, -11.5), Vector2(-0.5, -6)], k, 0.0, InkUi.INK)
	shape(at, [Vector2(1.4, -14.6), Vector2(9.6, -11.5), Vector2(1.4, -8.4)], k, 0.0, InkUi.RED)


## Rocks, ledges, houses and walls round the hero as they really stand (overworld_terrain.gd's solids), in metres from
## `at`, within `reach`.
func _solids(at: Vector2, reach: float) -> void:
	_rocks_at = at
	var v := PackedVector2Array()
	var c := PackedColorArray()
	for key: Variant in h.world._chunks:
		for s: Array in h.world._chunks[key].get("solids", []):
			var mid := Vector2(s[0], s[1]) - at
			if mid.length() + float(s[9]) > reach:
				continue
			for pass_: Array in [[0.0, Color(InkUi.INK, 0.8)], [0.75, Color("#8B93A6") if s[5] != 0.0 else Color("#A69F92")]]:
				var pts := PackedVector2Array()
				if s[5] == 0.0:
					for i in 8:
						pts.append(mid + Vector2.from_angle(TAU * i / 8.0) * (float(s[4]) - float(pass_[0])))
				else:
					var ax := Vector2(s[2], -s[3]) * (float(s[4]) - float(pass_[0]))
					var az := Vector2(s[3], s[2]) * (float(s[5]) - float(pass_[0]))
					pts = [mid - ax - az, mid + ax - az, mid + ax + az, mid - ax + az]
				for i in range(1, pts.size() - 1):
					v.append_array([pts[0], pts[i], pts[i + 1]])
					for k in 3:
						c.append(pass_[1])
	_rocks = null
	if v.is_empty():
		return
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	_rocks = ArrayMesh.new()
	_rocks.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


## The tower's: this tier's rooms, pale on the dark, and what stands in them.
func _draw_tower() -> void:
	var w: Node = h.world
	var here := Vector2(w.hero_pos.x, w.hero_pos.z)
	var r: float = SIZES[size_name()][0]
	var reach: float = float(SIZES[size_name()][1]) * 0.6
	var k := r / reach
	var c := centre()
	var turn: float = w.cam_yaw
	h.draw_mesh(InkUi._keep("mini dark %d" % int(r), func(pen: InkUi.Pen) -> void:
		pen.poly(InkUi._blob(r + 6.0, 11, 0.012), InkUi.INK)
		pen.poly(InkUi._circle(Vector2.ZERO, r), InkUi.NAVY.darkened(0.35))), null, Transform2D(0.0, c))
	var ring := PackedVector2Array()
	for i in 40:
		ring.append(c + Vector2.from_angle(TAU * i / 40.0) * r)
	# Every wall first, then every floor, so that rooms that meet are open to each other.
	for coat: Array in [[0.7, InkUi.INK], [0.0, InkUi.PAPER.darkened(0.12)]]:
		for room: Rect2 in w.rects:
			var q := room.grow(coat[0])
			if not Rect2(here - Vector2.ONE * reach, Vector2.ONE * reach * 2.0).grow(0.1).intersects(q) and not q.grow(reach).has_point(here):
				continue
			var pts := PackedVector2Array()
			for p: Vector2 in [q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]:
				pts.append(c + (p - here).rotated(turn) * k)
			for part in Geometry2D.intersect_polygons(pts, ring):
				_fill(part, coat[1])
	begin_marks()
	for e: Dictionary in w.ents:
		var off := Vector2(e.pos.x, e.pos.z) - here
		var what: Array = {"foe": ["boss" if e.get("kind", "") == "guardian" else "foe", FOE], "smith": ["work", WORK], "chest": ["chest", WORK],
			"relic": ["player", InkUi.JADE], "brazier": ["trail", EMBER], "exit": ["way", InkUi.RED], "entry": ["way", InkUi.PAPER]}.get(e.type, [])
		if what.is_empty():
			continue
		var at := c + off.rotated(turn) * k
		if off.length() > reach - 1.5:
			if e.type == "exit":
				_edge(c, off.rotated(turn).angle(), r, InkUi.RED)
		else:
			mark(what[0], at, what[1])
	me(c, turn - w.hero_yaw)
	end_marks(h)


## A shape cut to the map's round edge. A corner that only just reaches it leaves a sliver the engine cannot fill, and says so
## as an error: such a one is left out.
func _fill(part: PackedVector2Array, col: Color) -> void:
	if not Geometry2D.triangulate_polygon(part).is_empty():
		h.draw_colored_polygon(part, col)


func draw() -> void:
	if not shown():
		return
	if Run.is_tower(h.world):
		_draw_tower()
		return
	var w: Overworld = h.world
	var here := Vector2(w.hero_pos.x, w.hero_pos.z)
	# The picture's far tiles wait their turn: only every fourth frame paints once the ground round the hero is there.
	if LandMap.near(here, 150.0) or Engine.get_process_frames() % 4 == 0:
		LandMap.work(here, 1.2 if Look.lean() else 2.0, h.get_process_delta_time())
	var size: Array = SIZES[size_name()]
	var r: float = size[0]
	var reach: float = size[1]
	var k := r / reach
	var c := centre()
	var turn: float = w.cam_yaw
	var ring := InkUi._keep("mini paper %d" % int(r), func(pen: InkUi.Pen) -> void:
		pen.poly(InkUi._blob(r + 6.0, 11, 0.012), InkUi.INK)
		pen.poly(InkUi._circle(Vector2.ZERO, r), InkUi.PAPER.darkened(0.06)))
	h.draw_mesh(ring, null, Transform2D(0.0, c))
	# The land under it: a round piece of the picture, turned.
	var b := LandMap.bounds()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 40:
		var d := Vector2.from_angle(TAU * i / 40.0)
		pts.append(c + d * r)
		uvs.append((here + d.rotated(-turn) * reach - b.position) / b.size)
	h.draw_polygon(pts, [Color(0.96, 0.95, 0.93)], uvs, LandMap.tex)
	var to := func(p: Vector2) -> Vector2: return c + (p - here).rotated(turn) * k
	for q: Array in land(w):
		var sq := PackedVector2Array()
		for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]:
			sq.append(to.call(q[0] + corner * Clan.SQUARE))
		if ((sq[0] + sq[2]) * 0.5).distance_to(c) < r + 30.0:
			for part in Geometry2D.intersect_polygons(sq, pts):
				_fill(part, Color(q[1], 0.42))
	if here.distance_squared_to(_rocks_at) > 9.0 or w._chunks.size() != _rocks_n:
		_rocks_n = w._chunks.size()
		_solids(here, reach)
	if _rocks != null:
		h.draw_mesh(_rocks, null, Transform2D(turn, Vector2(k, k), 0.0, to.call(_rocks_at)))
	begin_marks()
	# A race's marks still to take (nab_race.gd): red on the map, the same red as their beams.
	for p: Vector2 in w.get_meta("race_marks", []) + w.get_meta("hunt_marks", []):
		if p.distance_to(here) < reach - 2.0:
			mark("boss", to.call(p), InkUi.RED, 0.8)
	if w.survey != null:
		w.survey.marks(self, Rect2(c, Vector2.ZERO).grow(r * 0.68), func(x: float, z: float) -> Vector2: return to.call(Vector2(x, z)))
	var gd: Variant = w.guide
	var goal := Vector2.INF
	if gd != null:
		var route: PackedVector2Array = gd.map_route()
		var left := 0.0
		for i in route.size() - 1:
			var seg := route[i].distance_to(route[i + 1])
			while left < seg:
				var q := route[i].lerp(route[i + 1], left / seg)
				if q.distance_to(here) < reach - 2.0:
					dot(to.call(q), 2.6, InkUi.INK)
					dot(to.call(q), 1.8, EMBER)
				left += 6.0
			left -= seg
		if route.size() > 1:
			goal = route[-1]
	for m: Array in about(w, reach):
		var off: Vector2 = m[1] - here
		if off.length() < reach - 2.0:
			mark(m[0], to.call(m[1]), m[2])
		elif m[0] == "mate":
			_edge(c, off.rotated(turn).angle(), r, MATE)
	# What lies past the rim is a dart on it.
	if goal != Vector2.INF:
		if goal.distance_to(here) < reach - 4.0:
			dot(to.call(goal), 7.0, InkUi.INK)
			dot(to.call(goal), 5.2, EMBER)
			dot(to.call(goal), 2.0, InkUi.PAPER)
		else:
			_edge(c, (goal - here).rotated(turn).angle(), r, EMBER)
	if w.clan != null and w.clan.has():
		var home: Vector2 = (Vector2(w.clan.state().claims[0][0], w.clan.state().claims[0][1]) + Vector2(0.5, 0.5)) * Clan.SQUARE
		if home.distance_to(here) > reach:
			_edge(c, (home - here).rotated(turn).angle(), r, Clan.CORDS[w.clan.state().cord])
	if pin != Vector2.INF:
		if pin.distance_to(here) < 5.0:
			pin = Vector2.INF
		elif pin.distance_to(here) < reach - 4.0:
			flag(to.call(pin), 0.8)
		else:
			_edge(c, (pin - here).rotated(turn).angle(), r, InkUi.RED)
	me(c, turn - w.hero_yaw)
	# North, a small seal on the rim.
	var north := c + Vector2(0, -1).rotated(turn) * (r + 3.0)
	dot(north, 10.0, InkUi.INK)
	dot(north, 8.4, InkUi.NAVY)
	end_marks(h)
	InkUi.words(h, h._font, "N", north + Vector2(0, 5), 14, InkUi.PAPER, -1.0, true)


## A dart on the rim, pointing out at what lies that way.
func _edge(c: Vector2, a: float, r: float, col: Color) -> void:
	var at := c + Vector2.from_angle(a) * (r - 7.0)
	shape(at, DART, 9.5, a + PI * 0.5, InkUi.INK)
	shape(at, DART, 6.2, a + PI * 0.5, col)

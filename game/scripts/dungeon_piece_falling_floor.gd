extends "res://scripts/dungeon_crossing.gd"
## The falling floor (docs/DUNGEONS.md, "Movement pieces"): a floor of paper on a thin lattice, over the under-floor. A
## panel stepped on inks over with cracks and tears a moment later, whoever is on it or not. It asks two things: run,
## and choose a line. Whoever comes down on it from a jump goes nearly straight through, so it is not leapt over. It is laid again when the hero leaves the room, or has stood off it for MEND seconds.
##
## `pos` is the near ledge: where the hero steps on from (the robot starts there). Data:
##   rect   [centre x, centre z, width, depth] of the whole floor, absolute
##   map    rows of letters, the first row at the low z end, the first letter at the low x side:
##          "#" paper   "x" old paper, cracked already: it goes in OLD of the time   "=" timber, for good   "." a hole
##   tear   seconds from the first step to the tear (0.75; Agility adds 0.6% a level). A panel is run over
##          in its length / 9.5 s and walked over in its length / 5.5: `tear` between the two makes it a floor to run,
##          and `tear` * OLD must stay above the first by a tenth of a second
##   xp     Agility for the first crossing (60; 8 for each later one)

const OLD := 0.8
## Seconds a panel holds under a landing.
const LANDED := 0.16
const MEND := 3.0
const FALL_TIME := 0.7

## One each: {"c", "r", "kind", "surf", "left": seconds or -1, "gone": seconds since it tore or -1}
var _cells: Array = []
var _cols := 1
var _rows := 1
var _paper: MultiMeshInstance3D
var _cracks: MultiMeshInstance3D
var _off := 0.0
var _least := INF
var _left_room := false


func setup(_dungeon, _data: Dictionary) -> void:
	area = dg.plan.rect_of(data.rect)
	floor_y = float(dg.plan.rooms[room].y)
	var from := Vector2(position.x, position.z) - area.get_center()
	along_x = absf(from.x) / area.size.x > absf(from.y) / area.size.y
	var map: Array = data.map
	_rows = map.size()
	_cols = str(map[0]).length()
	var size := Vector2(area.size.x / _cols, area.size.y / _rows)
	var solid := 0
	for r in _rows:
		for c in _cols:
			var kind := str(map[r])[c]
			if kind == ".":
				continue
			var rect := Rect2(area.position + Vector2(c, r) * size, size)
			solid += int(kind == "=")
			_cells.append({"c": c, "r": r, "kind": kind, "left": -1.0, "gone": -1.0,
				"surf": {"rect": rect, "y": floor_y, "y2": floor_y, "axis": "", "room": room, "beam": false, "rail": false, "look": "wood" if kind == "=" else "paper"}})
	for cell: Dictionary in _cells:
		dg.plan.surfs.append(cell.surf)
	var n := _cells.size()
	_paper = batch(_box_mesh(Vector3(size.x - 0.1, 0.05, size.y - 0.1)), n - solid, dg.build.mat(tone("paper", PAPER)))
	_cracks = batch(_crack_mesh(size), n - solid, dg.build.mat(tone("ink", INK)))
	# The lattice under the paper: two thin laths a panel, and the timber panels.
	var laths := batch(_box_mesh(Vector3.ONE), n * 2 + solid, dg.build.mat("wood"))
	var i := 0
	for cell: Dictionary in _cells:
		var m: Vector2 = (cell.surf.rect as Rect2).get_center()
		var p := Vector3(m.x, floor_y, m.y)
		laths.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size.x, 0.06, 0.07)), p + Vector3(0, -0.08, size.y * 0.5 - 0.03)))
		laths.multimesh.set_instance_transform(i + 1, Transform3D(Basis.from_scale(Vector3(0.07, 0.06, size.y)), p + Vector3(size.x * 0.5 - 0.03, -0.08, 0)))
		i += 2
		if cell.kind == "=":
			laths.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size.x - 0.04, 0.2, size.y - 0.04)), p + Vector3(0, -0.1, 0)))
			i += 1
	_draw_all()


## Ink cracks: a few thin strokes from a point off the middle.
func _crack_mesh(size: Vector2) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hub := Vector2(0.1, -0.06) * size
	for k in 7:
		var dir := Vector2.from_angle(TAU * k / 7.0 + 0.4 * sin(k * 2.7))
		var knee := hub + dir * size.x * (0.2 + 0.05 * (k % 3))
		var tip := knee + dir.rotated(0.55 if k % 2 == 0 else -0.5) * size.x * 0.24
		for seg in [[hub, knee, 0.05], [knee, tip, 0.032]]:
			var a: Vector2 = seg[0]
			var b: Vector2 = seg[1]
			var w: Vector2 = (b - a).normalized().orthogonal() * float(seg[2])
			for v: Vector2 in [a - w, b, a + w, a + w, b, a - w]:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(v.x, 0, v.y))
	return st.commit()


func tear_time() -> float:
	return float(data.get("tear", 0.75)) * _agility()


func _numbers() -> String:
	return "tear_ms=%d least_left_ms=%s torn=%d agility=%d" % [roundi(tear_time() * 1000.0), str(roundi(_least * 1000.0)) if _least < INF else "-",
		_cells.filter(func(c): return c.gone >= 0.0 or c.left >= 0.0).size(), Run.skill("agility")]


func _begin() -> void:
	_least = INF


func tick(dt: float) -> void:
	if stilled():
		if _cells.any(func(c): return c.gone >= 0.0 or c.left >= 0.0) and not dg.air:
			mend()  # the leaves lie down again, and stay
			_draw_all()
		return
	var on := _under()
	_track(dt)
	if not on.is_empty() and on.kind != "=" and on.left < 0.0 and on.gone < 0.0:
		on.left = tear_time() * (OLD if on.kind == "x" else 1.0)
		dg.sfx.play("paper_tear", -12.0, 0.1, 1.4)
	var moved := false
	for cell: Dictionary in _cells:
		if cell.left >= 0.0:
			cell.left -= dt
			moved = true
			if cell.left < 0.0:
				_tear(cell)
		elif cell.gone >= 0.0 and cell.gone < FALL_TIME:
			cell.gone += dt
			moved = true
	# How close it was: the time the panel under the feet still had.
	if active and not on.is_empty() and on.left >= 0.0:
		_least = minf(_least, on.left)
	if active or _cells.all(func(c): return c.gone < 0.0 and c.left < 0.0):
		_off = 0.0
	else:
		_off += dt
		if _off > MEND or _left_room:
			mend()
			moved = true
	_left_room = false
	if moved:
		_draw_all()


func _under() -> Dictionary:
	if dg.air or absf(dg.hero_pos.y - floor_y) > 0.3:
		return {}
	var q := Vector2(dg.hero_pos.x, dg.hero_pos.z)
	for cell: Dictionary in _cells:
		if cell.gone < 0.0 and (cell.surf.rect as Rect2).has_point(q):
			return cell
	return {}


func _tear(cell: Dictionary) -> void:
	var here := _under()
	cell.left = -1.0
	cell.gone = 0.0
	dg.plan.surfs.erase(cell.surf)
	dg.sfx.play("paper_tear", -5.0, 0.12)
	if not here.is_empty() and here.c == cell.c and here.r == cell.r:
		var m: Vector2 = (cell.surf.rect as Rect2).get_center()
		var to := Vector3(m.x - dg.hero_pos.x, 0, m.y - dg.hero_pos.z)
		dg.throw_hero(to if to.length() > 0.05 else ahead())
		dg.sfx.play("break", -8.0, 0.0, 1.2)


## New paper everywhere.
func mend() -> void:
	for cell: Dictionary in _cells:
		if cell.gone >= 0.0:
			dg.plan.surfs.append(cell.surf)
		cell.gone = -1.0
		cell.left = -1.0
	_off = 0.0


func on_event(event_name: String, args: Dictionary) -> void:
	if event_name == "landed" and not stilled():
		var on := _under()
		if not on.is_empty() and on.kind != "=" and on.gone < 0.0:
			on.left = minf(on.left, LANDED) if on.left >= 0.0 else LANDED
	if event_name == "room" and args.id != room:
		_left_room = true


func _draw_all() -> void:
	var none := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var i := 0
	for cell: Dictionary in _cells:
		if cell.kind == "=":
			continue
		var m: Vector2 = (cell.surf.rect as Rect2).get_center()
		var p := Vector3(m.x, floor_y - 0.02, m.y)
		var full := tear_time() * (OLD if cell.kind == "x" else 1.0)
		var k := 0.0 if cell.kind == "#" else 0.55
		if cell.left >= 0.0:
			k = lerpf(maxf(k, 0.35), 1.15, 1.0 - cell.left / full)
		var sheet := Transform3D(Basis(), p)
		if cell.gone >= FALL_TIME:
			sheet = none
		elif cell.gone >= 0.0:
			var f: float = cell.gone / FALL_TIME
			sheet = Transform3D(Basis(Vector3(1, 0, 0.6 * (1 if (cell.c + cell.r) % 2 == 0 else -1)).normalized(), f * 2.6).scaled(Vector3.ONE * (1.0 - f * 0.6)), p + Vector3.DOWN * f * f * 3.6)
		elif cell.left >= 0.0:
			sheet.origin.y -= 0.05 * (1.0 - cell.left / full)
		_paper.multimesh.set_instance_transform(i, sheet)
		_cracks.multimesh.set_instance_transform(i, none if k <= 0.0 or cell.gone >= 0.0 else Transform3D(Basis(Vector3.UP, (cell.c * 2 + cell.r) * 1.3).scaled(Vector3(k, 1, k)), sheet.origin + Vector3.UP * 0.032))
		i += 1


# ---------------------------------------------------------------- the robot

## The shortest line over what still lies, old paper only where nothing else goes; "miss" stops in the middle.
func bot_hint() -> Dictionary:
	if solved():
		return {}
	if not active:
		if not _cells.all(func(c): return c.gone < 0.0 and c.left < 0.0):
			return {"do": "wait"}
		if (dg.hero_pos - position).length() > 0.5 and not dg.air and _under().is_empty() and gone() < 0.0:
			var near := at(-0.45 if way() > 0.0 else span() + 0.45, _entry())
			return {"do": "go", "at": near} if absf(c_of(dg.hero_pos) - _entry()) > 0.2 else _step()
	elif (robot() == "miss" or (robot() == "hand" and dg.bot.errs(self))) and gone() > span() * 0.4:
		return {"do": "wait"}
	return _step()


func _entry() -> float:
	var line_ := _line(-1, -1)
	return 0.0 if line_.is_empty() else c_of(_mid(line_[0]))


func _mid(cell: Dictionary) -> Vector3:
	var m: Vector2 = (cell.surf.rect as Rect2).get_center()
	return Vector3(m.x, floor_y, m.y)


func _step() -> Dictionary:
	var here := _under()
	var road := _line(here.get("c", -1), here.get("r", -1))
	if road.is_empty():
		return {"do": "go", "at": beyond()}
	var next: Dictionary = road[1] if road.size() > 1 and not here.is_empty() else road[0]
	var last: bool = not here.is_empty() and road.size() == 1
	return {"do": "go", "at": at(span() + 0.6 if way() > 0.0 else -0.6, c_of(_mid(next))) if last else _mid(next), "near": 0.05}


## The way over it once it is won, from one side to the other, for a robot that only passes through: [] if both are on one side.
func over(from: Vector3, to: Vector3) -> Array:
	var a := s_of(from)
	var b := s_of(to)
	if minf(a, b) > 0.4 or maxf(a, b) < span() - 0.4:
		return []
	if stilled():
		mend()
	return _line(-1, -1, 1 if b > a else -1).map(_mid)


## Panels from (c, r), or from the near edge when c is -1, to the far edge: Dijkstra, old paper costing three.
func _line(c0: int, r0: int, toward := 0) -> Array:
	var rows := _cols if along_x else _rows
	var fwd := way() > 0.0 if toward == 0 else toward > 0
	var depth := func(cell: Dictionary) -> int:
		var d: int = cell.c if along_x else cell.r
		return d if fwd else rows - 1 - d
	var cost := {}
	var back := {}
	var open: Array = []
	for cell: Dictionary in _cells:
		if cell.gone < 0.0 and ((c0 < 0 and depth.call(cell) == 0) or (cell.c == c0 and cell.r == r0)):
			cost[cell.c * 100 + cell.r] = 1.0 if cell.kind != "x" else 3.0
			open.append(cell)
	while not open.is_empty():
		open.sort_custom(func(a, b): return cost[a.c * 100 + a.r] < cost[b.c * 100 + b.r])
		var at_: Dictionary = open.pop_front()
		if depth.call(at_) == rows - 1:
			var road := [at_]
			while back.has(road[0].c * 100 + road[0].r):
				road.push_front(back[road[0].c * 100 + road[0].r])
			return road
		for cell: Dictionary in _cells:
			if cell.gone < 0.0 and absi(cell.c - at_.c) + absi(cell.r - at_.r) == 1:
				var key: int = cell.c * 100 + cell.r
				var via: float = cost[at_.c * 100 + at_.r] + (3.0 if cell.kind == "x" else 1.0)
				if via < float(cost.get(key, INF)) - 0.001:
					cost[key] = via
					back[key] = at_
					if not open.has(cell):
						open.append(cell)
	return []

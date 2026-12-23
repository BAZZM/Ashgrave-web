extends RefCounted
## A hall floor as maths: no nodes (docs/DUNGEONS.md, "Technical contract"). dungeon.gd asks it where the hero may
## stand, how high the ground is there, which room that is, and which laws hold; dungeon_bot.gd asks it for a way.
##
## The ground is a list of surfaces: flat or sloped rects at a height, which may lie over one another (a walkway over a
## pit). A body at (x, z) with its feet at `feet` stands on the highest surface no more than STEP above its feet. Where
## there is no such surface there is a wall; where the surface is lower than a step, there is a drop.

## Half the width of a body: no wall comes nearer than this.
const R := 0.42
## The highest step walked up (or down) without a jump (or a fall).
const STEP := 0.45
## Head room: a surface less than this above the feet stops a body.
const HEAD := 2.1
const NONE := -INF

var data: Dictionary
## Room id -> {"id", "rect": Rect2, "y", "laws": {law: params}, "data"}
var rooms := {}
## {"rect": Rect2, "y", "y2", "axis": "" | "x" | "z", "room": id or "", "beam", "rail"}: a slope runs from `y` at the
## rect's low x (or z) edge to `y2` at its high one.
var surfs: Array = []
## Link id -> {"id", "a", "b", "kind": "way" | "fall", "way": [Vector3 from a to b], "door": the solid or {}, "data"}
var links := {}
## Things that stop a body: {"id", "rect": Rect2, "y", "h", "on"}. Doors are here, and a piece may add its own.
var solids: Array = []

## Pillars standing free in the large rooms, on their feet: [Vector3, height, the way into the room]. Each is a solid too.
var posts: Array = []
## A room this wide (and with walls this high) has two rows of them, POST_IN metres from its side walls.
const POST_ROOM := 17.0
const POST_WALL := 5.6
const POST_IN := 3.4
const POST_STEP := 6.0
const POST := 0.62

var _dirs := PackedVector2Array()
## How high a doorway stands under the hall's walls.
var door_h := 3.2


func _init(floor_data: Dictionary, wall := 4.5) -> void:
	data = floor_data
	door_h = clampf(wall * 0.7, 3.2, 4.8)
	for k in 8:
		_dirs.append(Vector2.from_angle(TAU * k / 8.0) * R)
	for r: Dictionary in floor_data.get("rooms", []):
		var y := float(r.get("y", 0.0))
		var room := {"id": str(r.id), "rect": rect_of(r.rect), "y": y, "laws": laws_of(r.get("laws", [])), "data": r}
		rooms[room.id] = room
		if bool(r.get("floor", true)):
			_surface(r, y, room.id)
		for s: Dictionary in r.get("strips", []):
			_surface(s, y, room.id)
	for l: Dictionary in floor_data.get("links", []):
		_link(l)
	for r: Dictionary in rooms.values():
		if bool(r.data.get("floor", true)) and bool(r.data.get("pillars", true)) and float(r.data.get("wall", wall)) >= POST_WALL and minf(r.rect.size.x, r.rect.size.y) >= 13.0:
			_pillars(r, float(r.data.get("wall", wall)))


## Two rows of pillars down the long way of a room, where nothing of its data stands and nobody walks through a door.
func _pillars(room: Dictionary, wall: float) -> void:
	var r: Rect2 = room.rect
	if maxf(r.size.x, r.size.y) < POST_ROOM:
		return
	for o: Dictionary in rooms.values():  # not in a cellar under another room
		if o != room and float(o.y) > float(room.y) + 1.0 and (o.rect as Rect2).intersects(r):
			return
	var keep: Array = []  # places to stay clear of
	var c := r.get_center()
	for e: Dictionary in (data.get("ents", []) as Array) + (data.get("pieces", []) as Array):
		if str(e.get("room", "")) != room.id:
			continue
		keep.append(c + Vector2(float(e.get("pos", [0, 0])[0]), float(e.get("pos", [0, 0])[1])))
		for key in ["spots", "targets", "dark", "lanterns", "statues"]:
			for p: Array in (e.get(key, []) if e.get(key) is Array else []):
				keep.append(c + Vector2(float(p[0]), float(p[1])))
		for i in (e.get("spots", []) as Array).size():  # a bolt's way out from its stone
			var a := c + Vector2(float(e.spots[i][0]), float(e.spots[i][1]))
			var b := c + Vector2(float(e.targets[i][0]), float(e.targets[i][1]))
			for k in 9:
				keep.append(a.lerp(b, k / 8.0))
				keep.append((keep[keep.size() - 1] as Vector2).lerp(c + Vector2(float(e.pos[0]), float(e.pos[1])), k / 8.0))
	for p: Array in room.data.get("lamps", []):
		keep.append(c + Vector2(float(p[0]), float(p[1])))
	var low: Array = room.data.get("strips", [])
	var long_x := r.size.x > r.size.y
	var run := maxf(r.size.x, r.size.y)
	var n := maxi(2, int(round(run / POST_STEP)))
	if long_x:  # none before the door in the middle
		n -= n % 2
	for side: float in [-1.0, 1.0]:
		for i in n:
			var o := ((i + 0.5) / n - 0.5) * run
			var off := side * (minf(r.size.x, r.size.y) * 0.5 - POST_IN)
			var q := c + (Vector2(o, off) if long_x else Vector2(off, o))
			if keep.any(func(p): return (p as Vector2).distance_to(q) < 2.0):
				continue
			if low.any(func(s): return rect_of(s.rect).grow(1.0).has_point(q)):
				continue
			if surfs.any(func(s): return s.room != room.id and (s.rect as Rect2).grow(2.6).has_point(q) and absf(float(s.y) - float(room.y)) < 1.0):
				continue  # a doorway
			posts.append([Vector3(q.x, float(room.y), q.y), wall, Vector3(0, 0, -side) if long_x else Vector3(-side, 0, 0)])
			solids.append({"id": "post", "rect": Rect2(q - Vector2.ONE * POST * 0.5, Vector2.ONE * POST), "y": float(room.y), "h": wall, "on": true})


## [centre x, centre z, width, depth] as a Rect2 on the plan.
static func rect_of(a: Array) -> Rect2:
	return Rect2(float(a[0]) - float(a[2]) * 0.5, float(a[1]) - float(a[3]) * 0.5, float(a[2]), float(a[3]))


## A room's laws as {name: params}: each entry is a name, or a table with the name under "law".
static func laws_of(list: Array) -> Dictionary:
	var out := {}
	for l in list:
		if l is Dictionary:
			out[str(l.law)] = l
		else:
			out[str(l)] = {}
	return out


func _surface(s: Dictionary, base: float, room: String) -> Dictionary:
	var y := float(s.get("y", base))
	var out := {"rect": rect_of(s.rect), "y": y, "y2": float(s.get("y2", y)), "axis": str(s.get("axis", "z")) if s.has("y2") else "", "room": room,
		"beam": bool(s.get("beam", false)), "rail": bool(s.get("rail", false)), "look": str(s.get("look", ""))}
	surfs.append(out)
	return out


func _link(l: Dictionary) -> void:
	var a: Dictionary = rooms.get(str(l.a), {})
	var b: Dictionary = rooms.get(str(l.b), {})
	var out := {"id": str(l.id), "a": str(l.a), "b": str(l.b), "kind": str(l.get("kind", "way")), "way": [], "door": {}, "data": l}
	links[out.id] = out
	if out.kind == "fall":
		var at := Vector2(float(l.at[0]), float(l.at[1]))
		out.way = [Vector3(at.x, float(a.get("y", 0.0)), at.y)]
		return
	var parts: Array = l.get("floors", [l] if l.has("rect") else [])
	var from: Vector2 = (a.rect as Rect2).get_center() if a.has("rect") else Vector2.ZERO
	var y0 := float(a.get("y", 0.0))
	var feet := y0
	for p: Dictionary in parts:
		var s := _surface(p, float(p.get("y", y0)), "")
		y0 = float(s.y)
		var c: Vector2 = (s.rect as Rect2).get_center()
		if p.get("flat", false):
			out.way.append(Vector3(c.x, y0, c.y))
			from = c
			feet = y0
			continue
		# The passage is walked along its axis: `axis` when given, else its longer side.
		var along_x: bool = str(p.get("axis", "x" if s.rect.size.x > s.rect.size.y else "z")) == "x"
		var half := Vector2(s.rect.size.x * 0.5 - R, 0) if along_x else Vector2(0, s.rect.size.y * 0.5 - R)
		var e0 := c - half
		var e1 := c + half
		# A slope is entered at the end that is level with where one stands, a passage at the nearer end.
		var d0 := absf(height(s, e0) - feet)
		var d1 := absf(height(s, e1) - feet)
		if d1 < d0 - 0.5 or (absf(d1 - d0) <= 0.5 and from.distance_squared_to(e1) < from.distance_squared_to(e0)):
			var t := e0
			e0 = e1
			e1 = t
		out.way.append(Vector3(e0.x, height(s, e0), e0.y))
		out.way.append(Vector3(e1.x, height(s, e1), e1.y))
		from = e1
		feet = height(s, e1)
	if l.has("door"):
		var dr: Dictionary = l.door
		var r0 := rect_of((parts[0] as Dictionary).rect)
		var c0 := r0.get_center()
		if dr.has("at"):
			c0 = Vector2(float(dr.at[0]), float(dr.at[1]))
		var dx: bool = str(dr.get("axis", "x" if r0.size.x > r0.size.y else "z")) == "x"
		var size := Vector2(0.3, r0.size.y) if dx else Vector2(r0.size.x, 0.3)
		var y := float(dr.get("y", ground(c0, float(surfs[-parts.size()].y) + STEP)))
		out.door = {"id": out.id, "rect": Rect2(c0 - size * 0.5, size), "y": y, "h": float(dr.get("h", door_h)), "on": true}
		solids.append(out.door)


# ---------------------------------------------------------------- the ground

func height(s: Dictionary, q: Vector2) -> float:
	if s.axis == "":
		return s.y
	var r: Rect2 = s.rect
	var t := (q.x - r.position.x) / r.size.x if s.axis == "x" else (q.y - r.position.y) / r.size.y
	return lerpf(s.y, s.y2, clampf(t, 0.0, 1.0))


## The surface a body with its feet at `feet` stands on (or falls to) at `q`: {} where there is none.
func surface(q: Vector2, feet: float, step := STEP) -> Dictionary:
	var best := {}
	var top := NONE
	for s: Dictionary in surfs:
		if (s.rect as Rect2).has_point(q):
			var h := height(s, q)
			if h <= feet + step and h > top:
				top = h
				best = s
	return best


## Its height, or NONE (minus infinity) where nothing lies under.
func ground(q: Vector2, feet: float, step := STEP) -> float:
	var top := NONE
	for s: Dictionary in surfs:
		if (s.rect as Rect2).has_point(q):
			var h := height(s, q)
			if h <= feet + step and h > top:
				top = h
	return top


## The lowest surface over the head at `q`, or INF.
func ceiling(q: Vector2, feet: float) -> float:
	var low := INF
	for s: Dictionary in surfs:
		if (s.rect as Rect2).has_point(q):
			var h := height(s, q)
			if h > feet + STEP and h < low:
				low = h
	return low


## A body cannot be at `q`: a wall is nearer than R (no surface there at all, or only one higher than a step), there is
## no head room, or a solid (a closed door) is in the way. `air`: in the air only the middle needs head room, so a body
## that steps off a walkway falls past its edge.
func blocked(q: Vector2, feet: float, air := false) -> bool:
	if ground(q, feet) == NONE or ceiling(q, feet) < feet + HEAD:
		return true
	for o in _dirs:
		if ground(q + o, feet) == NONE:
			return true
		if not air and ceiling(q + o, feet) < feet + HEAD:
			return true
	for s: Dictionary in solids:
		if s.on and feet < float(s.y) + float(s.h) and feet + HEAD > float(s.y) and (s.rect as Rect2).grow(R).has_point(q):
			return true
	return false


## The nearest free spot to `q` that stands at about the height `feet`, out to 4 units; null when there is none.
func free_near(q: Vector2, feet: float) -> Variant:
	var r := 0.0
	while r <= 4.0:
		for k in (1 if r == 0.0 else 24):
			var p := q + Vector2.from_angle(TAU * k / 24.0) * r
			var g := ground(p, feet)
			if g > feet - STEP and not blocked(p, g):
				return Vector3(p.x, g, p.y)
		r += 0.15
	return null


## The room at `q`: that of the surface stood on; "" on a passage.
func room_at(q: Vector2, feet: float) -> String:
	return str(surface(q, feet).get("room", ""))


## A spot given in the data as an offset [dx, dz] from the middle of a room, on that room's ground.
func spot(room: String, off: Array, y: Variant = null) -> Vector3:
	var r: Dictionary = rooms[room]
	var q: Vector2 = (r.rect as Rect2).get_center() + Vector2(float(off[0]), float(off[1]))
	var base := float(y) if y != null else float(r.y)
	var g := ground(q, base)
	return Vector3(q.x, g if g != NONE else base, q.y)


# ---------------------------------------------------------------- the way (for the bot)

## The links to take from room `a` to room `b`: [[link id, from room], ...], [] when there is no way (or a == b).
## Closed doors stop it; a "fall" link goes only from a to b, and is used only when `falls` is set.
func route(a: String, b: String, falls := false) -> Array:
	var from := {a: []}
	var queue := [a]
	while not queue.is_empty():
		var at: String = queue.pop_front()
		if at == b:
			return from[b]
		for id in links:
			var l: Dictionary = links[id]
			if (l.kind == "fall" and (not falls or l.a != at)) or (not (l.door as Dictionary).is_empty() and l.door.on):
				continue
			var to: String = l.b if l.a == at else (l.a if l.b == at else "")
			if to != "" and not from.has(to):
				from[to] = (from[at] as Array) + [[id, at]]
				queue.append(to)
	return []

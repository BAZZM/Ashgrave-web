extends RefCounted
## The hall's test robot (`--autoplay=dungeon --hall=<id>`, with --hall-floor=N to begin there; docs/DUNGEONS.md,
## "Technical contract"). dungeon.gd loads it only for that argument. It wants every foe, chest, shrine and piece it
## can get to, then the stairs or the exit: it walks there room by room by the plan's links (jumping down a "fall" link
## when that is the only way), solves a piece by asking it (Piece.bot_hint), and leaves the fights to the duel's own bot.
## A floor that shows no way on within STALL seconds of the hall's clock, or a hall longer than LIMIT, is failed.
##
## It prints, for every room of the record as it leaves the floor (and all of them before a failure):
##   HALL room=<id> t=<s> dmg=<n> falls=<n> tries=<n> flasks=<n>
## and at the end HALL DONE <id> t=<s> draws=<the most of any frame outside a fight>, or HALL FAILED <why>; HALL EVENT <name> <args> for falls, pieces solved or failed,
## foes spared and what a room law reports. A piece may print lines of its own for tuning: `HALL piece=<id> ...`.

const STALL := 45.0
const LIMIT := 2400.0
const LOSSES := 6

var dg
## The way being walked: points in order, and the room each is on the way to.
var _way: Array = []
var _goal := {}
## The points of the way that a jump leads to (a `nav` point with a third number, see _through).
var _jumps: Array = []
var _t := 0.0
var _stall := 0.0
var _best := INF
var _seen := ""
var _ended := false
var _printed := {}
var _act_t := 0.0
## The most draw calls of a frame outside the fights (the tower's limit is in docs/PERF_BUDGET.md).
static var _draws := 0
static var losses := 0
static var _done_floors := {}


func _init(dungeon) -> void:
	dg = dungeon
	dg.event.connect(_on_event)


func _on_event(event_name: String, args: Dictionary) -> void:
	if event_name.begins_with("duel_") and event_name not in ["duel_won", "duel_lost"] or event_name in ["piece_solved", "piece_failed", "foe_spared", "fell"]:
		print("HALL EVENT %s %s" % [event_name, JSON.stringify(args)])
	match event_name:
		"fell", "duel_fell":
			_way = []
			_goal = {}
			_progress()
		"duel_lost":
			losses += 1
			if losses >= LOSSES:
				fail("lost %d fights, the last to %s in %s" % [losses, args.foes, dg.room])
		"fact", "room", "rest":
			_progress()
			if event_name == "fact":
				_goal = {}


func _progress() -> void:
	_stall = 0.0
	_best = INF


## Once a frame, also during a duel.
func frame(_delta: float) -> void:
	if _ended:
		return
	if dg.duel != null:
		_progress()
		return
	_draws = maxi(_draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if dg.hud.screen != "":
		dg.hud._close()
	if float(dg.run.t) > LIMIT:
		fail("longer than %d s" % LIMIT)


## The way to push the stick for this step of the hall's clock.
func dir(dt: float) -> Vector3:
	if _ended:
		return Vector3.ZERO
	_t += dt
	_act_t -= dt
	_stall += dt
	if _stall > STALL:
		fail("no way on in room %s (goal %s)" % [dg.room, _goal.get("name", "none")])
		return Vector3.ZERO
	if dg.air:
		return _to(_way[0], dt, 0.15, func(): pass) if not _way.is_empty() and _jumps.has(_way[0]) else Vector3.ZERO
	if _goal.is_empty():
		_pick()
	if _goal.is_empty():
		return Vector3.ZERO
	if not _way.is_empty():
		if _jumps.has(_way[0]) and _q(_way[0] - dg.hero_pos).length() > 0.9:
			dg.try_jump((_way[0] - dg.hero_pos).normalized())
			return Vector3.ZERO
		return _to(_way[0], dt, 0.05 if _way.size() > 1 and _jumps.has(_way[1]) else 0.25, func(): _way.pop_front())
	return _at_goal(dt)


func _to(at: Vector3, dt: float, near: float, there: Callable) -> Vector3:
	var to: Vector3 = at - dg.hero_pos
	to.y = 0.0
	var d := to.length()
	if d <= near:
		there.call()
		return Vector3.ZERO
	if d < _best - 0.2:
		_best = d
		_stall = 0.0
	# Never past the point in one step.
	return to.normalized() * minf(d / (dg.SPEED * maxf(dt, 0.001)), 1.0)


func _at_goal(dt: float) -> Vector3:
	match str(_goal.kind):
		"piece":
			var p: Node3D = _goal.piece
			var hint: Dictionary = p.bot_hint()
			if hint.is_empty():
				_goal = {}
				return Vector3.ZERO
			match str(hint.do):
				"go":
					return _to(hint.at, dt, float(hint.get("near", 0.15)), func(): pass)
				"use":
					return _use(p.position, p.ent, dt)
				"stick":
					return hint.dir
				"swipe":
					dg.input_swipe(str(hint.dir))
				"mash":
					dg.input_mash()
				"jump":
					dg.try_jump(hint.dir)
			return Vector3.ZERO
		"foe":
			var e: Dictionary = dg.ent(_goal.id)
			if e.is_empty() or e.type != "foe":
				_goal = {}
				return Vector3.ZERO
			return _to(e.pos, dt, 0.5, func(): pass)
		"fall":
			# Straight on over the edge.
			return _to(_goal.at, dt, 0.1, func(): _goal = {})
	var t: Dictionary = dg.ent(_goal.id)
	if t.is_empty():
		_goal = {}
		return Vector3.ZERO
	return _use(t.pos, t, dt)


func _use(at: Vector3, e: Dictionary, dt: float) -> Vector3:
	if dg.near.get("id", "") == e.id and dg.near.type == e.type:
		if _act_t <= 0.0:
			_act_t = 0.5
			if e.type in ["stairs", "exit"]:
				_rows()
			dg.interact()
			if e.type in ["shrine", "chest"]:
				_goal = {}
		return Vector3.ZERO
	return _to(at, dt, 0.3, func(): pass)


# ---------------------------------------------------------------- what to do next

func _pick() -> void:
	var here: String = dg.room
	var wants: Array = []
	for p in dg.pieces.values():
		if not (p.bot_hint() as Dictionary).is_empty():
			wants.append({"kind": "piece", "piece": p, "name": "piece " + p.id, "room": p.room, "at": p.position, "rank": 1})
	for e: Dictionary in dg.ents:
		match e.type:
			"foe":
				wants.append({"kind": "foe", "id": e.id, "name": "foe " + e.id, "room": e.room, "at": e.pos, "rank": 1})
			"chest":
				if dg.unlocked(e.data):
					wants.append({"kind": "use", "id": e.id, "name": "chest " + e.id, "room": e.room, "at": e.pos, "rank": 1})
			"shrine":
				if str(dg.run.at) != e.id and not _printed.has("rest:" + e.id):
					wants.append({"kind": "use", "id": e.id, "name": "shrine " + e.id, "room": e.room, "at": e.pos, "rank": 0})
			"stairs", "exit":
				if dg.unlocked(e.data) and (e.type == "stairs" or e.data.get("clear", true)) and int(e.data.get("to", 99)) > dg.floor_n:
					wants.append({"kind": "use", "id": e.id, "name": e.type, "room": e.room, "at": e.pos, "rank": 3})
	# The nearest by rooms, then the rank; a way that needs a fall comes after every way that does not, and before leaving.
	var best := {}
	var cost := INF
	var road: Array = []
	for w: Dictionary in wants:
		for falls in [false, true]:
			var r: Array = dg.plan.route(here, w.room, falls)
			if w.room != here and r.is_empty():
				continue
			var c := r.size() + float(w.rank) * 100.0 * (1.0 if w.rank == 3 else 0.01) + (50.0 if falls else 0.0) + (w.at as Vector3).distance_to(dg.hero_pos) * 0.001
			if c < cost:
				cost = c
				best = w
				road = r
			break
	if best.is_empty():
		return
	if best.kind == "use" and best.name.begins_with("shrine"):
		_printed["rest:" + best.id] = true
	_way = []
	_jumps = []
	_goal = best
	_best = INF
	for step: Array in road:
		var l: Dictionary = dg.plan.links[step[0]]
		if l.kind == "fall":
			# Walk to the edge from inside the room, and over it: what comes after is picked again from below.
			_through(str(step[1]), l.way[0])
			_way.pop_back()
			_goal = {"kind": "fall", "at": l.way[0], "name": "fall " + l.id}
			return
		var pts: Array = (l.way as Array).duplicate()
		if l.a != str(step[1]):
			pts.reverse()
		_through(str(step[1]), pts[0])
		for i in range(1, pts.size()):
			_way.append(pts[i])
	_through(str(best.room), best.at)
	_way.pop_back()


static func _q(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## Across a room to `to`: straight, or along the room's `nav` ([dx, dz] points joined in a line) where it has one. A
## point written [dx, dz, 1] is parted from the one before it by a gap: the robot jumps, that way and back.
func _through(room: String, to: Vector3) -> void:
	var nav: Array = dg.plan.rooms[room].data.get("nav", [])
	if not nav.is_empty():
		var from: Vector3 = _way[-1] if not _way.is_empty() else dg.hero_pos
		var pts := nav.map(func(o): return dg.plan.spot(room, o))
		var i := _nearest(pts, from)
		var j := _nearest(pts, to)
		_way.append(pts[i])
		while i != j:
			var was := i
			i += signi(j - i)
			_way.append(pts[i])
			if (nav[maxi(i, was)] as Array).size() > 2:
				_jumps.append(pts[i])
	_way.append(to)


func _nearest(pts: Array, p: Vector3) -> int:
	var best := 0
	for i in pts.size():
		if (pts[i] as Vector3).distance_to(p) < (pts[best] as Vector3).distance_to(p):
			best = i
	return best


# ---------------------------------------------------------------- the report

func _rows() -> void:
	for r: Dictionary in dg.run.rows:
		var key := "%d:%s" % [int(r.floor), r.room]
		if _done_floors.has(key):
			continue
		_done_floors[key] = true
		print("HALL room=%s t=%.0f dmg=%.0f falls=%d tries=%d flasks=%d floor=%d" % [r.room, float(r.t), float(r.dmg), int(r.falls), int(r.tries), int(r.flasks), int(r.floor)])


func cleared(t: float) -> void:
	_ended = true
	print("HALL DONE %s t=%.0f draws=%d" % [dg.id, t, _draws])
	dg.get_tree().quit()


func fail(why: String) -> void:
	if _ended:
		return
	_ended = true
	_rows()
	print("HALL FAILED %s" % why)
	dg.get_tree().quit()

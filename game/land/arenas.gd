extends Node3D
## The ground the great fights are on (docs/GATES.md): a ring of things round where each of these bosses stands, a circle brushed
## on the earth, seen long before the fight and there after it, a little changed (something down, something lit, the circle closed
## and a knot of straw put up). Desktop tier only. regions.gd asks `build` for each chunk; the parts are tools/region_more/arenas.py's,
## made into one mesh by gate_look.gd `pile`. Nothing stands nearer the middle than CLEAR, and what stands is low or thin: the duel is
## fought here, and its camera (duel_stage.gd _clearing) must find a way to look.

const Solids := preload("res://scripts/solids.gd")
const CLEAR := 7.0

## "at": the middle, where the foe stands (foes.json `quest`); "foe": whose fall counts; "line": the circle's colour; "gap": where it is
## left open, in degrees (0 east, 90 south, as all angles here); "parts": [what, degrees, metres from the middle, turned off facing it, size,
## when (0 always, 1 until the foe is beaten, 2 after, 3 always, but it has fallen over after), {colour: the one it takes instead} (as region_parts.py HUE writes them)]; "ropes":
## [degrees, metres, height, the same of its other end, "flags" or "charms"].
const RINGS := {
	# The crown is the ring: a king's, in the ground to its middle, and the verse's lamps between its points.
	"king": {"at": Vector2(138, -181), "foe": "king", "line": "B0893F", "gap": 90.0, "parts": [["ar_crown", -38, 9.6, 0, 1.15, 0], ["ar_crown", 2, 9.2, 0, 0.95, 3], ["ar_crown", 128, 9.4, 0, 1.0, 0], ["ar_crown", 166, 9.2, 0, 1.2, 3],
			["ar_crown", 212, 9.8, 0, 1.05, 0], ["ar_candles", -18, 8.0, 0, 1.1, 0], ["ar_candles", 147, 8.0, 40, 1.1, 0], ["ar_candles", 190, 8.2, 80, 1.1, 0], ["ar_flames", -18, 8.0, 0, 1.1, 1], ["ar_flames", 147, 8.0, 40, 1.1, 1],
			["ar_flames", 190, 8.2, 80, 1.1, 1], ["ar_knot", 65, 7.8, 0, 1.0, 2]], "ropes": []},
	# Bells the water kept. The candles are out until somebody has laid her to rest.
	"abbess": {"at": Vector2(-104, 157), "foe": "abbess", "line": "8F98A8", "gap": 90.0, "parts": [["ar_bells", 15, 8.6, 20, 1.2, 0], ["ar_bells", 52, 8.8, -10, 1.0, 0], ["ar_bells", -28, 8.8, 0, 1.1, 0], ["ar_bells", 228, 9.4, 15, 1.2, 0], ["ar_bells", 118, 8.8, 0, 1.0, 0],
			["ar_candles", 33, 7.6, 0, 1.2, 0], ["ar_candles", -8, 7.6, 30, 1.2, 0], ["ar_candles", 72, 7.8, 70, 1.2, 0], ["ar_flames", 33, 7.6, 0, 1.2, 2], ["ar_flames", -8, 7.6, 30, 1.2, 2], ["ar_flames", 72, 7.8, 70, 1.2, 2], ["ar_knot", 103, 7.8, 0, 1.0, 2]],
		"ropes": [[15, 8.6, 2.7, 52, 8.8, 2.3, "charms"], [-28, 8.8, 2.5, 15, 8.6, 2.7, "charms"]]},
	# The Ashborn's drums, and their colours.
	"gaz": {"at": Vector2(-46, -169), "foe": "gaz", "line": "A83228", "gap": 90.0, "parts": [["ar_drum", 205, 8.6, 0, 1.1, 0], ["ar_drum", 245, 8.8, 0, 1.35, 3], ["ar_drum", -40, 8.6, 0, 1.1, 0], ["ar_flag", 224, 9.8, -20, 1.1, 0, {"3A4568": "A83228"}],
			["ar_flag", 262, 9.8, 0, 1.25, 3, {"3A4568": "A83228"}], ["ar_flag", -58, 9.8, 15, 1.1, 0, {"3A4568": "A83228"}], ["ar_flag", -30, 9.6, 0, 1.0, 3, {"3A4568": "A83228"}], ["ar_fire", 180, 7.8, 0, 1.1, 1], ["ar_fire", 44, 7.9, 0, 1.1, 1],
			["ar_fire", 180, 7.8, 0, 1.1, 2, {"ember": "2A2733"}], ["ar_fire", 44, 7.9, 0, 1.1, 2, {"ember": "2A2733"}], ["ar_spears", 155, 8.2, 0, 1.15, 0], ["ar_spears", 80, 8.3, 60, 1.15, 0], ["ar_knot", 65, 7.8, 0, 1.0, 2]], "ropes": []},
	# An appointment: the book by the road, lamps down both sides of it, and a stake for every name already struck out.
	"jamsheed": {"at": Vector2(0, -198), "foe": "jamsheed_last", "line": "171B2E", "gap": 90.0, "parts": [["ar_desk", 182, 8.0, 0, 1.0, 0], ["ar_lamp", 58, 7.9, 90, 1.1, 0], ["ar_lamp", 122, 7.9, -90, 1.1, 0], ["ar_lamp", -58, 7.9, -90, 1.1, 0], ["ar_lamp", -122, 7.9, 90, 1.1, 0],
			["ar_stake", 146, 8.2, 0, 1.0, 0], ["ar_stake", 158, 8.5, 20, 0.9, 0], ["ar_stake", 207, 8.4, -10, 1.05, 0], ["ar_stake", 219, 8.1, 15, 0.9, 3], ["ar_flag", -14, 9.0, 0, 1.0, 0, {"3A4568": "2A2733"}], ["ar_flag", 14, 9.0, 0, 1.0, 0, {"3A4568": "2A2733"}],
			["ar_knot", 36, 7.8, 0, 1.0, 2]], "ropes": []},
	# A show with nobody running it: two empty benches, the tub, the hoop, the drum he cannot stop hearing.
	"dancing_bear": {"at": Vector2(552, -15.5), "foe": "dancing_bear", "line": "E3DAC2", "gap": 100.0, "parts": [["ar_steps", 26, 9.3, 0, 1.0, 0], ["ar_steps", 160, 9.6, 0, 1.0, 0], ["ar_drum", 66, 8.6, 0, 1.0, 3], ["ar_tub", 128, 9.7, 0, 1.0, 0], ["ar_hoop", 115, 8.3, 20, 1.15, 3],
			["ar_lamp", 7, 8.7, 90, 1.2, 0], ["ar_lamp", 46, 8.7, -90, 1.2, 0], ["ar_lamp", 145, 9.0, 90, 1.2, 0], ["ar_lamp", 176, 8.9, -90, 1.2, 0], ["ar_knot", 84, 7.8, 0, 1.0, 2]],
		"ropes": [[7, 8.7, 3.3, 46, 8.7, 3.3, "flags"], [145, 9.0, 3.3, 176, 8.9, 3.3, "flags"]]},
	# Somebody has put up perches, and somebody else has sat on them.
	"peregrine": {"at": Vector2(459, -188), "foe": "peregrine", "line": "27304A", "gap": 205.0, "parts": [["ar_perch", -12, 8.6, 20, 1.2, 0], ["ar_perch", 28, 8.8, -15, 1.0, 0], ["ar_perch", -55, 8.8, 0, 1.35, 0], ["ar_perch", 250, 8.8, 10, 1.1, 3], ["ar_perch", 62, 8.4, 0, 0.9, 0],
			["ar_flag", 8, 9.4, -30, 1.0, 1, {"3A4568": "39415C"}], ["ar_flag", -34, 9.6, 20, 1.15, 1, {"3A4568": "39415C"}], ["ar_flag", 8, 9.4, -30, 1.0, 2, {"3A4568": "C9C3B4", "E3DAC2": "39415C"}], ["ar_flag", -34, 9.6, 20, 1.15, 2, {"3A4568": "C9C3B4", "E3DAC2": "39415C"}],
			["ar_knot", 118, 7.8, 0, 1.0, 2]], "ropes": [[28, 8.8, 3.4, 62, 8.4, 3.0, "charms"]]},
	# What she threw, what he left on, and which way he went.
	"rombald": {"at": Vector2(385, 129), "foe": "rombald", "line": "3A3448", "gap": 20.0, "parts": [["ar_sandal", 205, 8.6, 60, 1.25, 0], ["ar_rock", 168, 8.6, 0, 1.1, 0], ["ar_rock", 236, 9.4, 50, 0.8, 0], ["ar_rock", 92, 8.6, 90, 1.2, 0],
			["ar_rock", 255, 8.2, 10, 0.6, 1], ["ar_knot", 275, 7.8, 0, 1.0, 2]], "ropes": [], "feet": [[222, 11.0], [214, 14.5], [221, 18.0], [214, 21.5]]},
	# The way she walks: low lamps, and a rope to say the ground is hers.
	"white_doe": {"at": Vector2(266, -169), "foe": "white_doe", "line": "C9C3B4", "gap": 120.0, "parts": [["ar_stake", -62, 8.2, 0, 1.1, 0], ["ar_stake", -30, 8.2, 0, 1.0, 0], ["ar_stake", 2, 8.2, 0, 1.1, 0], ["ar_stake", 34, 8.2, 0, 1.0, 0], ["ar_lamp", -46, 9.0, 90, 0.9, 0], ["ar_lamp", 18, 9.0, 90, 0.9, 0],
			["ar_candles", -14, 7.9, 0, 1.0, 0], ["ar_flames", -14, 7.9, 0, 1.0, 2], ["ar_knot", 58, 7.8, 0, 1.0, 2]], "ropes": [[-62, 8.2, 1.4, -30, 8.2, 1.3, "charms"], [-30, 8.2, 1.3, 2, 8.2, 1.4, "charms"], [2, 8.2, 1.4, 34, 8.2, 1.3, "charms"]]},
}
## What of each stops a body: a round post [radius], or a box [across, along, top]. The circle itself and what one may step over: nothing.
const STOPS := {"ar_flag": [0.12], "ar_lamp": [0.16], "ar_stake": [0.18], "ar_spears": [0.3], "ar_drum": [2.4, 1.6, 2.6], "ar_steps": [4.2, 1.9, 1.1], "ar_perch": [0.14], "ar_desk": [2.7, 1.3, 0.75], "ar_tub": [1.7, 1.7, 0.8],
	"ar_hoop": [2.6, 0.5, 0.9], "ar_sandal": [1.5, 4.0, 0.34], "ar_crown": [1.9, 1.0, 4.6], "ar_bells": [0.2], "ar_candles": [0.5], "ar_fire": [0.5], "ar_knot": [1.4, 0.3, 1.7], "ar_rock": [1.7, 1.6, 1.1]}
const CLOTH := ["B5382C", "E3DAC2", "3A4568"]

var _ow: Node3D
var id := ""
var body: MeshInstance3D
var beaten := false
var _wait := 0.0


static func build(ow: Node3D, job: Dictionary) -> void:
	(load("res://land/gate_look.gd") as GDScript).call(&"ground", ow, job)
	var box := Rect2(job.origin, Vector2(Land.CHUNK, Land.CHUNK))
	for k: String in RINGS:
		var at: Vector2 = RINGS[k].at
		if not box.grow(13.0).has_point(at) or (load("res://land/regions.gd") as GDScript).call(&"_held", ow, Vector3(at.x, at.y, 9.0)):
			continue
		_fell(job, k)
		if not box.has_point(at):
			continue
		for p: Array in RINGS[k].parts:
			if int(p[5]) == 2 or not STOPS.has(p[0]):
				continue
			var stop: Array = STOPS[p[0]]
			var q := spot(k, p)
			if stop.size() == 1:
				job.chunk.obstacles.append(Vector3(q.origin.x, q.origin.z, stop[0]))
			else:
				var s := float(p[4])
				job.chunk.solids.append(Solids.box(q.origin.x, q.origin.z, q.basis.get_euler().y, stop[0] * s, stop[1] * s, -INF, q.origin.y + stop[2] * s))
		var me: Node3D = (load("res://land/arenas.gd") as GDScript).new()
		me._ow = ow
		me.id = k
		job.root.add_child(me)
		job.chunk["arena"] = me


## Where a part stands, its front to the middle.
static func spot(k: String, p: Array) -> Transform3D:
	var a := deg_to_rad(p[1])
	var q: Vector2 = RINGS[k].at + Vector2.from_angle(a) * float(p[2])
	return Transform3D(Basis(Vector3.UP, atan2(-cos(a), -sin(a)) + deg_to_rad(p[3])).scaled(Vector3.ONE * float(p[4])), Vector3(q.x, Land.height(q.x, q.y), q.y))


## The trees and rocks that grew in the circle or where something stands are not there. Places' own things stay, whatever their size.
static func _fell(job: Dictionary, k: String) -> void:
	var at: Vector2 = RINGS[k].at
	var spots: Array = [Vector3(at.x, at.y, CLEAR)]
	for p: Array in RINGS[k].parts:
		var o := spot(k, p).origin
		spots.append(Vector3(o.x, o.z, 2.4))
	var inside := func(x: float, z: float, more := 0.0) -> bool:
		for s: Vector3 in spots:
			if Vector2(x - s.x, z - s.y).length() < s.z + more:
				return true
		return false
	var gone := {}
	for key: String in job.multi:
		var d: Array = job.multi[key]
		for i in range(d[0].size() - 1, -1, -1):
			var o: Vector3 = (d[0][i] as Transform3D).origin
			if inside.call(o.x, o.z, 0.5):
				gone[Vector2(o.x, o.z).snappedf(0.1)] = true
				d[0].remove_at(i)
				d[1].remove_at(i)
	for key: String in job.parts:  # reeds and the like, but not what may be picked
		var g: Dictionary = job.parts[key]
		for i in g.xf.size():
			var o: Vector3 = (g.xf[i] as Transform3D).origin
			if inside.call(o.x, o.z) and not job.chunk.ents.any(func(e: Dictionary) -> bool: return Vector2(e.pos.x - o.x, e.pos.z - o.z).length() < 1.5):
				g.on[i] = false
	if job.chunk.has("heal"):
		job.chunk.heal.trees = job.chunk.heal.trees.filter(func(t: Array) -> bool: return not inside.call(t[2].x, t[2].y, 0.5))
	job.chunk.obstacles.assign(job.chunk.obstacles.filter(func(o: Vector3) -> bool: return not gone.has(Vector2(o.x, o.y).snappedf(0.1))))
	job.chunk.solids.assign(job.chunk.solids.filter(func(s: Array) -> bool: return s[5] != 0.0 or not gone.has(Vector2(s[0], s[1]).snappedf(0.1))))


## Whether the boss `key` of foes.json `quest` has been beaten: the step of the quest it waits for that names it is passed.
static func fell(key: String) -> bool:
	for c: String in Content.dict("foes", "quest")[key].when:
		if c.begins_with("active:"):
			var q := c.trim_prefix("active:")
			var now: Dictionary = Quests.state(q)
			if bool(now.get("done", false)):
				return true
			var steps: Array = Quests.QUESTS.get(q, {}).get("steps", [])
			for i in steps.size():
				if steps[i].get("do", "") == "kill" and key in (steps[i].get("foes", []) as Array):
					return int(now.get("step", 0)) > i
	return false


func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0 or not (get_parent() as Node3D).visible:
		return
	_wait = 1.0
	var now := fell(RINGS[id].foe)
	if body == null or now != beaten and _ow.duel == null:
		beaten = now
		_make()


func _make() -> void:
	if body != null:
		body.queue_free()
	var look: GDScript = load("res://land/gate_look.gd")
	var ring: Dictionary = RINGS[id]
	var rows: Array = []
	for p: Array in ring.parts:
		var when := int(p[5])
		if when == (2 if not beaten else 1):
			continue
		var xf := spot(id, p)
		if when == 3 and beaten:  # on its back, away from the ring, a little into the ground
			xf = xf.translated_local(Vector3(0, 0.25, 0.3)) * Transform3D(Basis(Vector3(-1, 0, 0.25).normalized(), 1.38), Vector3.ZERO)
		rows.append([p[0], xf, p[6] if p.size() > 6 else {}])
	var more: Array = []
	_circle(more, ring)
	for r: Array in ring.ropes:
		_rope(more, r)
	for f: Array in ring.get("feet", []):
		_foot(more, f)
	body = look.put(self, look.pile(rows, more), 110.0)


## A point of the ground, a hand over it, `r` metres from the middle at angle `a`.
func _on(a: float, r: float) -> Vector3:
	var q: Vector2 = RINGS[id].at + Vector2.from_angle(a) * r
	return Vector3(q.x, Land.height(q.x, q.y) + 0.07, q.y)


## One stroke of a wide brush round the ring, full where it starts and dry where it ends; the gap is closed with a short one afterwards.
func _circle(more: Array, ring: Dictionary) -> void:
	var col := Color(str(ring.line))
	var from := deg_to_rad(float(ring.gap) + 16.0)
	var hairs := [[-0.30, 0.17, 1.0], [-0.11, 0.2, 0.86], [0.12, 0.2, 0.95], [0.31, 0.13, 0.76]]  # each: off the middle line, width, how far it gets
	for h: Array in hairs:
		_stroke(more, col, from, TAU - deg_to_rad(32.0), h)
	if beaten:
		for h: Array in hairs.slice(0, 3):
			_stroke(more, col, from - deg_to_rad(40.0), deg_to_rad(46.0), h)


func _stroke(more: Array, col: Color, from: float, turn: float, hair: Array) -> void:
	var n := maxi(8, int(turn * 9.0))
	var last: Array = []
	for i in n + 1:
		var t := float(i) / n * float(hair[2])
		var wide: float = float(hair[1]) * (1.15 - 0.75 * t * t) * minf(1.0, 0.35 + i * 0.4)
		var r: float = 6.25 + float(hair[0]) * (1.1 - 0.4 * t) + 0.12 * sin(t * 9.0) + 0.25 * t
		var a := from + turn * t
		var now := [_on(a, r - wide * 0.5), _on(a, r + wide * 0.62)]
		if i > 0:
			more.append([PackedVector3Array([last[0], last[1], now[1], now[0]]), col])
		last = now


func _rope(more: Array, r: Array) -> void:
	var a := _on(deg_to_rad(r[0]), r[1]) + Vector3.UP * float(r[2])
	var b := _on(deg_to_rad(r[3]), r[4]) + Vector3.UP * float(r[5])
	var n := 10
	var side := (b - a).cross(Vector3.UP).normalized()
	var at := func(t: float) -> Vector3: return a.lerp(b, t) - Vector3.UP * 0.1 * a.distance_to(b) * 4.0 * t * (1.0 - t)
	for i in n:
		var p: Vector3 = at.call(float(i) / n)
		var q: Vector3 = at.call(float(i + 1) / n)
		var round := [Vector3.UP * 0.045, side * 0.04 - Vector3.UP * 0.025, -side * 0.04 - Vector3.UP * 0.025]
		for k in 3:
			more.append([PackedVector3Array([p + round[k], q + round[k], q + round[(k + 1) % 3], p + round[(k + 1) % 3]]), Color("C9B27C")])
		if i == 0:
			continue
		var along := (q - p).normalized()
		var face: PackedVector3Array
		if r[6] == "flags":
			face = PackedVector3Array([p - along * 0.22, p + along * 0.22, p + Vector3.DOWN * 0.5])
		else:
			face = PackedVector3Array([p - along * 0.09, p + along * 0.09, p + along * 0.15 + Vector3.DOWN * 0.44, p - along * 0.03 + Vector3.DOWN * 0.44])
		var back := face.duplicate()
		back.reverse()
		var col := Color(CLOTH[i % 3] if r[6] == "flags" else CLOTH[1])
		more.append([face, col])
		more.append([back, col])


## A giant's footprint, going.
func _foot(more: Array, f: Array) -> void:
	var a := deg_to_rad(f[0])
	var out := Vector2.from_angle(a)
	var mid: Vector2 = RINGS[id].at + out * float(f[1])
	var left := -1.0 if more.size() % 2 == 0 else 1.0
	var blobs: Array = [[0.0, 0.1, 1.05, 0.5], [0.0, 0.95, 0.5, 0.62]]
	for i in 5:
		blobs.append([(i - 2) * 0.27 * left, 1.72 - 0.08 * i, 0.15 + 0.02 * (4 - i), 0.15 + 0.02 * (4 - i)])
	for b: Array in blobs:
		var c := PackedVector3Array()
		for i in 9:
			var t := TAU * i / 9.0
			var q := mid + out * (float(b[1]) + cos(t) * float(b[2])) + out.orthogonal() * (float(b[0]) + sin(t) * float(b[3]))
			c.append(Vector3(q.x, Land.height(q.x, q.y) + 0.07, q.y))
		if (c[2] - c[0]).cross(c[1] - c[0]).y < 0.0:
			c.reverse()
		more.append([c, Color(str(RINGS[id].line))])

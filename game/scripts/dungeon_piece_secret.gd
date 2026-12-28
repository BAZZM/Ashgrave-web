extends "res://scripts/dungeon_piece_verb.gd"
## A hidden door that waits for something odd to be done with what the room already has. The door is the `link`, and waits
## on "piece:<id>"; its `hint` is the only clue. The robot does it only as `perfect`: other visitors walk past. Data:
##   link   the hidden door
##   deed   "still"  stand still on a log of this room for `times` breaths (5). Gusts may be answered: a swipe is no step
##          "rest"   rest `times` times (3) at the shrine `shrine`, without leaving the room between
##          "flame"  bring a flame from a lantern line to the cold cake that stands at `pos`
##          "burst"  the door is only painted, on paper: run into it. `pos` is where the robot takes its run from
##   say    what is said when it opens
##   says   rest: a line after each rest but the last

const Dress := preload("res://scripts/dungeon_dress.gd")
const BREATH := 1.3
const NUMBERS := ["ONE BREATH", "TWO", "THREE", "FOUR", "FIVE", "SIX"]

var _deed := ""
var _n := 0
var _t := 0.0
var _word := ""
var _word_t := 0.0
var _show: Node3D
var _off := false


func setup(_dungeon, _data: Dictionary) -> void:
	_deed = str(data.deed)
	if _deed == "burst":
		dg.build.door_hide(str(data.link))
	_draw_it()


func _count(most: int) -> int:
	return int(data.get("times", most))


func _found() -> void:
	log_line("solved", {"deed": _deed})
	over_on(false)
	solve()
	if data.has("say"):
		dg.say(str(data.say))


func tick(delta: float) -> void:
	if solved():
		return
	_word_t -= delta
	if _deed == "still":
		if dg.room != room or dg.beam_under().is_empty() or dg.gait > 0.05:
			_t = 0.0
			_n = 0
			return
		_t += delta
		if _t < BREATH * (_n + 1):
			return
		_n += 1
		over_on(true)
		_word = NUMBERS[_n - 1]
		_word_t = 1.0
		if _n >= _count(5):
			_found()
	elif _deed == "burst":
		var r: Rect2 = dg.plan.links[str(data.link)].door.rect
		var to: Vector2 = r.get_center() - Vector2(dg.hero_pos.x, dg.hero_pos.z)
		var ahead := Vector2(-sin(dg.hero_yaw), -cos(dg.hero_yaw))
		var along := Vector2.RIGHT if r.size.x < r.size.y else Vector2.DOWN
		if dg.running() and absf(to.dot(along)) < 1.6 and absf(to.dot(along.orthogonal())) < maxf(r.size.x, r.size.y) * 0.5 - 0.4 and ahead.dot(along) * signf(to.dot(along)) > 0.7:
			dg.sfx.play("paper_tear", 0.0, 0.03, 0.9)
			dg.sfx.play("break", -10.0, 0.03, 1.3)
			_found()
			_draw_it(to.dot(along.orthogonal()))


func on_event(event_name: String, args: Dictionary) -> void:
	if _deed != "rest" or solved():
		return
	if event_name == "room":
		_n = 0
	elif event_name == "rest" and args.id == str(data.shrine):
		_n += 1
		if _n >= _count(3):
			_found()
		elif _n <= (data.get("says", []) as Array).size():
			dg.say(str(data.says[_n - 1]))


func near_prompt() -> String:
	return "" if _deed != "flame" or solved() else ("LIGHT" if _flame() != null else "LOOK")


## The lantern line whose flame is on the blade just now.
func _flame() -> Node3D:
	for p in dg.pieces.values():
		if p.data.type == "lantern" and p.burning():
			return p
	return null


func interact() -> void:
	var lamp := _flame()
	if lamp == null:
		dg.say(str(data.get("cold", "Nobody has lit it.")))
		return
	dg.hero.play(&"slash", 2, float(Tune.WEAPON.longsword.swing))
	lamp.spend()
	dg.sfx.play("spell_fire", -6.0, 0.04, 1.3)
	Sfx.ui("bell")
	_found()
	_draw_it()


func draw_over(ci: Control, s: Vector2) -> void:
	if _word_t > 0.0:
		ci.call(&"words", _word, Vector2(s.x * 0.5, s.y * 0.6), 24, Color(Read.BONE, minf(_word_t * 3.0, 1.0)))


# ---------------------------------------------------------------- what is seen of it

## The cake, or the painted door (`hole`: where along it somebody went through).
func _draw_it(hole := INF) -> void:
	if _show != null:
		_show.queue_free()
	var l: RefCounted = dg.build._mesher()
	if _deed == "flame":
		_show = node_at(global_position, rotation.y)
		_cake(l)
	elif _deed == "burst":
		var d: Dictionary = dg.plan.links[str(data.link)].door
		var r: Rect2 = d.rect
		var side := r.size.x < r.size.y
		_show = node_at(Vector3(r.get_center().x, d.y, r.get_center().y), PI * 0.5 if side else 0.0)
		if hole == INF:
			hole = 0.0
		_painted(l, maxf(r.size.x, r.size.y), float(d.h), snappedf(-hole, 0.2) if solved() else INF)
	else:
		return
	l.commit(_show, dg.build._look_mats())


func _cake(l: RefCounted) -> void:
	var wood: Color = dg.build.theme.wood
	l.box(Vector3(1.5, 0.1, 1.0), Vector3(0, 0.8, 0), Dress.shade(wood, 1.3))
	for x: float in [-0.65, 0.65]:
		for z: float in [-0.4, 0.4]:
			l.box(Vector3(0.09, 0.76, 0.09), Vector3(x, 0.38, z), wood)
	l.box(Vector3(0.5, 0.02, 1.06), Vector3(0, 0.86, 0), Dress.RED, false, 0.3)
	l.box(Vector3(0.5, 0.4, 0.02), Vector3(0, 0.66, 0.51), Dress.RED, false, 0.3)
	var at := Transform3D(Basis.IDENTITY, Vector3(0, 0.87, 0))
	l.turned(at, [[0.46, 0.0], [0.46, 0.05]], 14, Dress.INK)
	l.turned(at, [[0.38, 0.05], [0.38, 0.28], [0.0, 0.29]], 14, [Color("#F2DDC4"), Color("#FFF3E2")], true, 0.35)
	l.turned(at, [[0.4, 0.2], [0.4, 0.29], [0.24, 0.3]], 14, Color("#E98A9A"), false, 0.35)
	l.turned(at, [[0.23, 0.28], [0.23, 0.46], [0.0, 0.47]], 12, [Color("#F2DDC4"), Color("#FFF3E2")], true, 0.35)
	for i in 12:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0)
		var foot := Vector3(0, 0.87, 0) + (out * 0.31 + Vector3.UP * 0.29 if i % 3 > 0 else out * 0.14 + Vector3.UP * 0.46)
		l.box(Vector3(0.035, 0.2, 0.035), foot + Vector3.UP * 0.1, Dress.PAPER if i % 2 == 0 else Dress.RED, false, 0.5)
		if solved():
			l.box(Vector3(0.05, 0.1, 0.05), foot + Vector3.UP * 0.25, Dress.AMBER, false, 1.0, Basis(Vector3.UP, 0.8))
	if solved():
		dg.build.pool("cake:" + id, global_position + Vector3.UP * 1.3, 5.0)


## Paper from post to post, a door on it by somebody who had seen one: a flat colour, a handle, and its shadow on the
## wrong side. Drawn on both faces. With a hole: whoever went through it, arms out.
func _painted(l: RefCounted, w: float, h: float, hole: float) -> void:
	const C := 0.2
	var rows := int(ceil(h / C))
	var cols := int(ceil(w / C))
	var brown := Color("#7A4A34")
	for y in rows:
		var from := 0
		var was := -1  # what a stretch of cells is: -1 nothing, 0 bare paper, 1 paint (told apart only once it is torn)
		for x in cols + 1:
			var now := -1
			if x < cols:
				var p := Vector2((x + 0.5) * C - w * 0.5, (y + 0.5) * C)
				now = 1 if hole != INF and absf(p.x) < 1.6 and p.y < 3.4 else 0
				if hole != INF and _body(p - Vector2(hole, 0)):
					now = -1
			if now == was:
				continue
			if was >= 0:
				var a := from * C - w * 0.5
				var b := minf(x * C - w * 0.5, w * 0.5)
				var tall := minf(C, h - y * C)
				l.box(Vector3(b - a, tall, 0.02), Vector3((a + b) * 0.5, y * C + tall * 0.5, 0), brown if was == 1 else Dress.shade(Dress.PAPER, 0.9), false, 0.3)
			from = x
			was = now
	for f: float in [-1.0, 1.0]:
		var u := Vector3.RIGHT * f
		var o := Vector3.BACK * f * 0.02
		var up := Vector3.UP
		if hole == INF:
			# Two leaves, not quite the same height, in one flat brown, their lines gone over twice.
			l.poly(o, u, up, [Vector2(-1.62, 0.06), Vector2(-0.03, 0.02), Vector2(-0.05, 3.5), Vector2(-1.55, 3.42)], brown, 0.3)
			l.poly(o, u, up, [Vector2(0.05, 0.02), Vector2(1.7, 0.1), Vector2(1.6, 3.3), Vector2(0.02, 3.5)], Dress.shade(brown, 1.12), 0.3)
			for k in 2:
				var j := 0.05 * k
				for e: Array in [[Vector2(-1.65, 0.0), Vector2(-1.57 + j, 3.5)], [Vector2(-1.7, 3.42 - j), Vector2(1.75, 3.38 + j * 2.0)], [Vector2(1.72 + j, 0.0), Vector2(1.6, 3.4)], [Vector2(0.0 + j, 0.0), Vector2(-0.02, 3.5)]]:
					l.stroke(o * 1.4, u, up, [e[0], (e[0] as Vector2).lerp(e[1], 0.5) + Vector2(0.03, 0.02), e[1]], [0.05, 0.035, 0.015], Dress.INK, 0.5)
			for s: float in [-1.0, 1.0]:
				for q: Array in [[0.5, 1.5], [1.95, 3.0]]:
					var c := Vector2(s * 0.82, (q[0] + q[1]) * 0.5)
					var hh: float = (q[1] - q[0]) * 0.5
					for e: Array in [[Vector2(-0.5, -hh), Vector2(0.5, -hh * 0.93)], [Vector2(0.5, -hh), Vector2(0.48, hh)], [Vector2(0.52, hh), Vector2(-0.5, hh * 0.95)], [Vector2(-0.5, hh), Vector2(-0.47, -hh)]]:
						l.stroke(o * 1.6, u, up, [c + e[0], c + e[1]], [0.035, 0.015], Dress.INK, 0.5)
			# The handle and its shadow; the painter's thumb of red.
			l.poly(o * 1.8, u, up, range(10).map(func(i): return Vector2(0.42, 1.66) + Vector2.from_angle(TAU * i / 10.0) * 0.12), Dress.shade(brown, 0.5), 0.3)
			l.poly(o * 2.2, u, up, range(10).map(func(i): return Vector2(0.32, 1.76) + Vector2.from_angle(TAU * i / 10.0) * 0.12), Dress.BRASS, 0.5)
			l.poly(o * 1.6, u, up, [Vector2(2.3, 0.4), Vector2(2.62, 0.42), Vector2(2.6, 0.74), Vector2(2.3, 0.72)], Dress.RED, 0.4)


## Whether the runner went through the paper at `p`, counted from between the feet: legs, body, arms, head.
static func _body(p: Vector2) -> bool:
	var x := absf(p.x)
	return (p.y < 0.9 and x < 0.45 and x > 0.08) or (p.y >= 0.8 and p.y < 1.5 and x < 0.42) or (p.y >= 1.3 and p.y < 1.55 and x < 1.0) or Vector2(p.x, p.y - 1.78).length() < 0.3


# ---------------------------------------------------------------- the robot

func bot_hint() -> Dictionary:
	if solved() or str(dg.bot._who) != "perfect":
		return {}
	match _deed:
		"still":
			if dg.room == room and not dg.beam_under().is_empty() and dg.hero_pos.distance_to(position) < 1.0:
				return {"do": "wait"}
			return {"do": "go", "at": position, "near": 0.6, "nav": true}
		"rest":
			if dg.near.get("id", "") != str(data.shrine):
				return {"do": "go", "at": dg.ent(str(data.shrine)).pos, "near": 0.8}
			if clock() - _t > 1.0:
				_t = clock()
				dg.interact()
			return {"do": "wait"}
		"flame":
			if _flame() != null:
				return {"do": "use"}
			var lamp: Node3D = dg.piece(str(data.flame))
			if not lamp._ready_now():
				return {}
			if dg.near.get("id", "") == lamp.id:
				dg.interact()
				return {"do": "wait"}
			return {"do": "go", "at": lamp.position, "near": 0.9}
	# A run-up first, and then at it.
	if not _off and dg.hero_pos.distance_to(position) > 0.6:
		return {"do": "go", "at": position, "near": 0.3}
	_off = true
	var c: Vector2 = (dg.plan.links[str(data.link)].door.rect as Rect2).get_center()
	return {"do": "go", "at": Vector3(c.x, position.y, c.y)}

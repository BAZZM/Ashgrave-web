extends RefCounted
## The Ballusbag Butts (docs/RANGED.md, "The archery ground"): a field west of the tower road where the straw targets talk back. A
## round is six lent arrows and three quarters of a minute from behind the line; the further the target, the more a ring is
## worth. Gerald, who keeps the field, is a target himself; Nigel, his brother-in-law, swings on a rope; Maureen, a
## scarecrow, stands at the far end, out of hearing. Their quests are data/quests_butts.json, four of them asking for a feat
## only this script can see (the save's `feats`).
##
## In the east's pack; overworld_shots.gd makes one when the hero first comes near, asks it whether a shot has met a target
## (`meets`) and what there is to aim at (`aims`), and calls `frame` and `draw`. Gerald and Maureen are places of land.gd (type
## "butts"), which this turns into people. All that stands still is one mesh; Gerald and Nigel are one each. No figure is rigged.
## Test: butts_bot.gd (check `butts`). It may not name overworld_shots.gd (docs/PERF_BUDGET.md, "Scripts that name each other").

const Toff := preload("res://scripts/toff_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const Board := preload("res://scripts/butts_board.gd")

## The middle of the shooting line; the field runs from it toward -Z.
const LINE := Vector2(-32, -50)
const ARROWS := 6
const ASK := "SHOOT A ROUND"
const TIME := 45.0
## What each ring is worth, from the middle, by its share of the face's radius.
const RINGS := [[0.22, 10], [0.45, 6], [0.72, 3], [1.0, 1]]
## [who, across from the line's middle, metres off, height of the face's middle, its radius, times the ring]
const FACES := [["left", -5.0, 14.0, 1.25, 0.85, 1], ["right", 5.0, 14.0, 1.25, 0.85, 1], ["nigel", 0.0, 22.0, 1.55, 0.72, 2],
	["pat", 2.5, 32.0, 1.9, 1.3, 3], ["bell", -3.0, 41.0, 3.0, 0.55, 0], ["post", -8.6, 44.0, 1.7, 0.75, 0], ["gerald", 6.0, 2.5, 1.15, 0.7, 0]]
const BELL := 25
const REFEREE := -5
const BAR := 40           # the score "Point End First" asks for
## A best score that pays, once each: [score, what it is called, garlic].
const PRIZES := [[40, "the Wooden Turnip", 60], [75, "the Bronze Turnip", 150], [110, "the Golden Turnip", 400]]
const SWING := 2.5        # metres Nigel goes to either side
const ROPE := 3.0
const MARK := Vector2(0.0, 16.0)  # where Gerald stands for the turnip: across, metres off
const TURNIP := 0.3       # its radius to an arrow, a little over what is drawn

const STRAW := Color("#C9A455")
const STRAW_DARK := Color("#8A6B35")
const BONE := Color("#F6ECD9")
const NAVY := Color("#2C3557")
const RED := Color("#D23A2A")
const GOLD := Color("#F0B24A")
const JADE := Color("#4FA98C")
const TIMBER := Color("#5A4030")
const INK := Color("#1C1820")
const BRONZE := Color("#B08A3E")

const SAYS := {
	"left": ["That's Our Kid.", "\"Is that all?\" says Our Kid.", "\"Didn't feel it,\" says Our Kid. A bit falls off him."],
	"right": ["That's Our Other Kid.", "\"He got a better one than me,\" says Our Other Kid.", "\"Again!\" says Our Other Kid."],
	"nigel": ["\"Oi!\" says Nigel, going past.", "\"I was moving!\" says Nigel, coming back.", "\"That's me good side,\" says Nigel. It was."],
	"pat": ["\"Ooh,\" says Aunt Pat. \"Cheeky.\"", "\"Were that you, love?\" says Aunt Pat. \"Lovely.\"", "\"Mind me pearls,\" says Aunt Pat."],
	"gerald": ["\"I'm the REFEREE,\" says Gerald.", "\"Other way, love,\" says Gerald. \"Other way.\"", "\"That's going in the book,\" says Gerald."],
	"post": ["Nobody has written to Maureen today.", "A hole in the letterbox. More room for letters."],
	"bolt": ["\"We're STRAW, love,\" says everybody at once. \"No fire.\"", "Something smells of toast. It is a relative."],
	"miss": ["\"There's a lot of field, isn't there,\" says Gerald.", "\"Very near the grass, that,\" says Gerald.", "\"The big round things,\" says Gerald."],
}

var s: Variant             # overworld_shots.gd's
var ow: Variant
var round_ := {}           # {t, had, first, score, nigel, stuck}; empty: nobody is shooting for a score
var last := {}             # the round before, for the robot
var swing := 0.0           # where Nigel is, metres across from the middle
var _t := 0.0
var _root: Node3D
var _nigel: Node3D
var _gerald: Node3D
var _turnip: Node3D
var board: Node3D           # the best-scores board (butts_board.gd)
var _paint: Material
var _off := 0.0            # 0: Gerald by the line, 1: on his mark
var _look := 0.0
var _said := {}
var _split := 0.0          # since the turnip burst


func _init(shots: RefCounted) -> void:
	s = shots
	ow = shots.ow


static func near(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_squared_to(LINE + Vector2(0, -20)) < 90.0 * 90.0


static func save() -> Dictionary:
	if not Run.data.has("butts"):
		Run.data["butts"] = {"best": 0, "paid": 0}
	return Run.data.butts


static func at(across: float, off: float, up := 0.0) -> Vector3:
	var x := LINE.x + across
	var z := LINE.y - off
	return Vector3(x, Land.height(x, z) + up, z)


func _face(who: String) -> Array:
	for f: Array in FACES:
		if f[0] == who:
			return f
	return []


## The middle of a target's face now.
func middle(who: String) -> Vector3:
	var f := _face(who)
	match who:
		"nigel":
			var a := asin(swing / ROPE)
			return at(0.0, f[2], float(f[3]) + ROPE * (1.0 - cos(a))) + Vector3(swing, 0, 0.24)
		"gerald": return _feet() + Vector3(0, f[3], 0.24)
	return at(f[1], f[2], f[3]) + Vector3(0, 0, 0.24)


func turnip() -> Vector3:
	return _feet() + Vector3(0, 2.28, 0.1)


## Where Gerald stands: by the line, or out on his mark with something on his head.
func _feet() -> Vector3:
	var g := _face("gerald")
	var p := at(lerpf(g[1], MARK.x, _off), lerpf(g[2], MARK.y, _off))
	if _off > 0.0 and _off < 1.0:
		p.y += absf(sin(_off * PI * 7.0)) * 0.45  # he has one leg: he hops
	return p


func _asked(feat: String) -> bool:
	for id: String in Quests.QUESTS:
		if id.begins_with("butts_") and Quests.active(id) and str(Quests.step(id).get("feat", "")) == feat:
			return true
	return false


func _done(feat: String) -> void:
	var had: Array = Run.data.get("feats", [])
	if not had.has(feat):
		had.append(feat)
	Run.data["feats"] = had
	Quests.step_event("feat", feat)
	Run.save()


# ---------------------------------------------------------------- the round

func _line() -> void:
	if not round_.is_empty():
		return
	if not Items.is_bow(s._ranged()):
		Run.captions.append("\"You'll want a bow for this, love,\" says Gerald. \"They've been thrown at me before. It's not the same.\"")
		return
	for a in s.stuck.duplicate():
		if a.has("round"):
			_take(a)
	round_ = {"t": TIME, "had": Run.mat("arrow"), "first": s.loosed, "score": 0, "nigel": 0, "stuck": s.stuck.duplicate()}
	Run.add_mat("arrow", ARROWS)
	ow.set_meta("racing", true)  # no foe comes for someone with their mind on this (overworld_interact.gd)
	Sfx.ui("quest")
	_ask("")
	Run.captions.append("\"Six arrows, on loan. Stay behind the line,\" says Gerald. \"And... LOOSE. Not you, Nigel.\"")


## The line asks for a round, or, during one, for nothing.
func _ask(verb: String) -> void:
	for e: Dictionary in ow.ents:
		if e.get("id", "") == "butts_line":
			e.verb = verb


func _take(a: Dictionary) -> void:
	s._unstick(a)
	s.stuck.erase(a)


func arrows_left() -> int:
	return maxi(ARROWS - (int(s.loosed) - int(round_.first)), 0)


func behind() -> bool:
	return absf(ow.hero_pos.x - LINE.x) < 8.0 and ow.hero_pos.z > LINE.y - 0.6 and ow.hero_pos.z < LINE.y + 9.0


## The round is over: the lent arrows go back, whatever became of them.
func _finish(why := "") -> void:
	var r := round_
	round_ = {}
	_ask(ASK)
	ow.remove_meta("racing")
	Run.add_mat("arrow", int(r.had) - Run.mat("arrow"))
	for a in s.stuck.duplicate():
		if not r.stuck.has(a):
			_take(a)
	last = r
	r.why = why
	if why != "":
		Run.captions.append(why)
		Run.save()
		return
	var sv := save()
	var score := int(r.score)
	var best := int(sv.best)
	Run.train("archery", 12 + clampi(score, 0, 200) / 2)
	var words := "Score: %d." % score
	if score > best:
		sv.best = score
		words += " Your best yet."
	elif best > 0:
		words += " Your best is %d." % best
	if score <= 0:
		words += " \"I've had scarier haircuts,\" says Gerald."
	elif score < BAR:
		words += " \"Some of those were on purpose,\" says Gerald."
	elif score < int(PRIZES[1][0]):
		words += " \"Ooh. Right in the uncle,\" says Gerald."
	else:
		words += " \"I've come over all splintery,\" says Gerald."
	Run.captions.append(words)
	Sfx.ui("coin" if score >= BAR else "tell")
	while int(sv.paid) < PRIZES.size() and score >= int(PRIZES[int(sv.paid)][0]):
		var p: Array = PRIZES[int(sv.paid)]
		sv.paid = int(sv.paid) + 1
		Run.data.gold += int(p[2])
		Run.captions.append("You win %s and %d garlic. It is a turnip. It has been painted." % [p[1], p[2]])
	Run.save()
	if score >= BAR:
		_done("butts_forty")
	if int(r.nigel) >= 3:
		_done("butts_nigel")


func _quip(who: String) -> void:
	var list: Array = SAYS.get(who, [])
	if list.is_empty() or _t - float(_said.get("", -9.0)) < 2.5:
		return
	_said[""] = _t
	var n := int(_said.get(who, 0))
	_said[who] = n + 1
	Run.captions.append(list[n % list.size()])


# ---------------------------------------------------------------- what overworld_shots.gd asks

## What there is to aim at: [middle, radius].
func aims() -> Array:
	var out: Array = []
	if _root == null:
		return out
	for f: Array in FACES:
		if f[0] != "gerald" or _off < 1.0:
			out.append([middle(f[0]), float(f[4])])
	if _turnip.visible and _off >= 1.0:
		out.append([turnip(), TURNIP])
	return out


## Whether the hero's shot has come through the front of a target since it was last asked: "butt" when it has, and it stops there.
func meets(row: Dictionary) -> String:
	var p: Vector3 = row.p
	var was: Vector3 = row.get("was", row.from)
	row.was = p
	if _root == null or was.z <= p.z:
		return ""
	if _turnip.visible and _off >= 1.0 and Geometry3D.get_closest_point_to_segment(turnip(), was, p).distance_to(turnip()) < TURNIP:
		_burst(row)
		return "butt"
	for f: Array in FACES:
		var mid := middle(f[0])
		# The block behind a face stops a shot a hand's breadth before what is drawn (Solids.BODY), so it is asked from there on.
		var front := mid.z + 0.4
		if was.z < front or p.z > front:
			continue
		var way: Vector3 = (p - was) / (was.z - p.z)
		var hit := was + way * (was.z - mid.z)
		var d := Vector2(hit.x - mid.x, hit.y - mid.y).length() / float(f[4])
		if d <= 1.0:
			row.p = hit
			_struck(f, d, row)
			return "butt"
	return ""


func _struck(f: Array, d: float, row: Dictionary) -> void:
	var who: String = f[0]
	var spot: Vector3 = row.p
	if row.kind == "bolt":
		s.fx()._burst_at(ow, spot)
		_quip("bolt")
		return
	var worth := 0
	for r: Array in RINGS:
		if d <= float(r[0]):
			worth = int(r[1]) * int(f[5])
			break
	match who:
		"bell": worth = BELL
		"gerald": worth = REFEREE
	var scored: bool = row.kind == "arrow" and not round_.is_empty()
	s._sound("bell" if who == "bell" else "hit", -4.0)
	if who != "post":
		s._say(spot + Vector3(0, 0.5, 0), ("+%d" % worth) if worth > 0 else str(worth), GOLD if d <= 0.22 or who == "bell" else BONE if worth > 0 else RED)
	if row.kind == "arrow":
		var n: int = s.stuck.size()
		s._stick(row)
		if s.stuck.size() > n or n > 0 and row.node == null:
			var a: Dictionary = s.stuck[-1]
			if who in ["nigel", "gerald"]:
				(a.node as Node3D).reparent(_nigel if who == "nigel" else _gerald)
	if scored:
		round_.score = int(round_.score) + worth
		if who == "nigel":
			round_.nigel = int(round_.nigel) + 1
			if int(round_.nigel) == 3:
				Run.captions.append("\"THAT'S ENOUGH,\" says Nigel. That is three.")
				_said[""] = _t
	if who == "post" and row.kind == "arrow" and _asked("butts_letter"):
		Run.captions.append("The letter goes in, and so does most of the arrow. Something at the far end of the field says \"OW\". No. It was the letterbox.")
		_done("butts_letter")
	elif who == "bell":
		pass  # it has said all it has to say
	else:
		_quip(who)


func _burst(row: Dictionary) -> void:
	_turnip.visible = false
	_split = 1.6
	s._say(turnip() + Vector3(0, 0.4, 0), "TURNIP", GOLD)
	s._sound("hit", -2.0)
	s.fx()._burst_at(ow, row.p)
	if _asked("butts_turnip"):
		_done("butts_turnip")


## A shot of the hero's that met nothing but the land, here.
func missed(p: Vector3) -> void:
	if not round_.is_empty() and p.z < LINE.y:
		_quip("miss")


# ---------------------------------------------------------------- each frame

func frame(delta: float) -> void:
	if not near(ow.hero_pos):
		if not round_.is_empty():
			_finish("\"Where's he... where've they gone?\" says Gerald. The round is off.")
		if _root != null:
			_root.queue_free()
			_root = null
		return
	if _root == null:
		_build()
	_t += delta
	_look -= delta
	board.tick(delta)
	if _look <= 0.0:
		_look = 0.5
		_people()
	swing = sin(_t * 1.25) * SWING
	var a := asin(swing / ROPE)
	_nigel.position = middle("nigel") + Vector3(0, 0, -0.24)
	_nigel.rotation.z = a
	# Out to his mark while the turnip is asked for, and back once it is in pieces.
	var want := 1.0 if _asked("butts_turnip") or _split > 0.0 else 0.0
	_split = maxf(_split - delta, 0.0)
	_off = move_toward(_off, want, delta / 3.2)
	if want > 0.0 and _split <= 0.0:
		_turnip.visible = true
	elif _off <= 0.0:
		_turnip.visible = false
	_gerald.position = _feet()
	# He sways; the nearer the arrows, the more.
	_gerald.rotation.z = sin(_t * (9.0 if _off >= 1.0 and s.held >= 0.0 else 1.1)) * 0.03
	if round_.is_empty():
		return
	if ow.duel != null or ow._leaving:
		_finish("\"We'll call that one off,\" says Gerald, from behind Aunt Pat.")
		return
	round_.t = float(round_.t) - delta
	if not behind():
		_finish("\"You're over the line,\" says Gerald. \"That's how we lost Uncle Ken.\" The round is off.")
	elif s.flying.is_empty() and (arrows_left() <= 0 or float(round_.t) <= 0.0):
		_finish()


## Gerald and Maureen are places of land.gd: once their part of the land stands they are made people, and what the field is
## made of is made solid. The line is something to use.
func _people() -> void:
	for k in ow._chunks:
		var c: Dictionary = ow._chunks[k]
		if c.has("butts") or not Rect2(Vector2(k) * Land.CHUNK, Vector2.ONE * Land.CHUNK).intersects(Land.BUTTS):
			continue
		c.butts = true
		var rect := Rect2(Vector2(k) * Land.CHUNK, Vector2.ONE * Land.CHUNK)
		for e: Dictionary in c.ents:
			if e.type == "butts":
				e.type = "npc"
				e.height = 2.5
				c.obstacles.append(Vector3(e.pos.x, e.pos.z, 0.35))
		if rect.has_point(LINE):
			c.ents.append({"id": "butts_line", "type": "spot", "pos": at(0, -0.6), "label": "", "verb": "" if not round_.is_empty() else ASK, "height": 1.0, "node": null, "use": _line})
		var slate := at(Board.AT.x, Board.AT.y)
		if rect.has_point(Vector2(slate.x, slate.z)):
			c.solids.append(Solids.box(slate.x, slate.z, Board.YAW, 3.7, 0.3, -INF, slate.y + 3.3))
			c.ents.append({"id": "butts_board", "type": "spot", "pos": slate + Vector3(sin(Board.YAW), 0, cos(Board.YAW)) * 1.2, "label": "", "verb": "READ", "height": 1.0, "node": null,
				"use": func() -> void: board.read()})
		for f: Array in FACES:
			var p := at(f[1], f[2])
			if rect.has_point(Vector2(p.x, p.z)) and not f[0] in ["nigel", "bell", "gerald"]:
				c.solids.append(Solids.box(p.x, p.z, 0.0, float(f[4]) * 1.7, 0.4, -INF, p.y + float(f[3]) + float(f[4]) * 0.8))
		for q: Array in [[-3.4, 22.0], [3.4, 22.0], [-4.3, 41.0], [-1.7, 41.0]]:
			var p := at(q[0], q[1])
			if rect.has_point(Vector2(p.x, p.z)):
				c.obstacles.append(Vector3(p.x, p.z, 0.3))
		for m: Array in MOUNDS:
			var p := at(m[0], m[1])
			if rect.has_point(Vector2(p.x, p.z)):
				c.solids.append(Solids.boulder(p.x, p.z, float(m[2]) * 0.86, p.y, m[3]))


# ---------------------------------------------------------------- the picture

## The bank behind that gives such a field its name: [across, metres off, radius, height].
const MOUNDS := [[-6.0, 50.0, 4.2, 2.6], [0.5, 50.6, 4.8, 3.1], [7.0, 50.0, 4.0, 2.5]]


func _build() -> void:
	_root = Node3D.new()
	_root.name = "Butts"
	ow.add_child(_root)
	# Its own roughness: a material the land's trees share thins out near the lens (overworld_dress.gd `thin_near`).
	_paint = Kit.mat("butts_paint", Color.WHITE, 0.87, 0.0, true)
	var o := Toff._new()
	for m: Array in MOUNDS:
		Toff._lathe(o, at(m[0], m[1], -0.3), [[m[2], 0.0], [float(m[2]) * 0.86, float(m[3]) * 0.5], [float(m[2]) * 0.5, float(m[3]) * 0.9], [0.0, float(m[3]) + 0.3]], 11, [Color("#6B5A3C"), Color("#5E6C3A"), Color("#6E7D45")])
	_furniture(o)
	for f: Array in FACES:
		if f[0] in ["left", "right", "pat"]:
			_target(o, at(f[1], f[2]), f[3], f[4], f[0])
	_far_end(o)
	_commit(_root, o)
	board = Board.new()
	board.transform = Transform3D(Basis(Vector3.UP, Board.YAW), at(Board.AT.x, Board.AT.y))
	_root.add_child(board)
	_nigel = Node3D.new()
	_root.add_child(_nigel)
	o = Toff._new()
	_disc(o, Vector3.ZERO, 0.72)
	_eyes(o, Vector3(0, 0.3, 0.24), 0.2, 0.1)
	Toff._bar(o, Vector3(-0.24, 0.06, 0.27), Vector3(0.24, 0.06, 0.27), 0.09, INK)  # a moustache
	Toff._lathe(o, Vector3(0, 0.66, 0), [[0.0, 0.0], [0.42, 0.0], [0.4, 0.16], [0.0, 0.26]], 9, [NAVY])  # a flat cap
	Toff._box(o, Vector3(0, 0.66, 0.36), Vector3(0.5, 0.06, 0.34), NAVY)
	for x in [-0.3, 0.3]:
		Toff._bar(o, Vector3(x, 0.6, 0), Vector3(x * 0.4, ROPE, 0), 0.05, STRAW_DARK)
	_commit(_nigel, o)
	_gerald = Node3D.new()
	_root.add_child(_gerald)
	_make_gerald()


func _commit(root: Node3D, o: Array) -> void:
	Toff._commit({"root": root}, o, _paint, true)


## A round of straw with its face toward the line, in rings, about `mid`.
func _disc(o: Array, mid: Vector3, r: float) -> void:
	var l := Toff._new()
	Toff._lathe(l, Vector3.ZERO, [[0.0, -0.22], [r * 0.94, -0.22], [r, -0.05], [r, 0.16], [r * 0.94, 0.22], [r * 0.72, 0.225], [r * 0.45, 0.23], [r * 0.22, 0.235], [0.0, 0.24]], 14,
		[STRAW_DARK, STRAW_DARK, STRAW, STRAW_DARK, BONE, NAVY, RED, GOLD])
	Toff._add(o, l, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), mid))


func _eyes(o: Array, mid: Vector3, apart: float, r: float) -> void:
	for x in [-apart, apart]:
		for q: Array in [[r, BONE, 0.0], [r * 0.5, INK, 0.02]]:
			var l := Toff._new()
			Toff._lathe(l, Vector3.ZERO, [[q[0], 0.0], [q[0], 0.03], [0.0, 0.035]], 8, [q[1]])
			Toff._add(o, l, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), mid + Vector3(x, 0, q[2])))


func _target(o: Array, foot: Vector3, up: float, r: float, who: String) -> void:
	for x in [-1.0, 1.0]:
		Toff._bar(o, foot + Vector3(x * r * 0.95, -0.2, 0.1), foot + Vector3(x * r * 0.2, up + r * 1.05, -0.3), 0.12, TIMBER)
	Toff._bar(o, foot + Vector3(0, -0.2, -1.0), foot + Vector3(0, up + r * 0.8, -0.3), 0.12, TIMBER)
	Toff._bar(o, foot + Vector3(-r * 0.8, up - r * 0.98, -0.02), foot + Vector3(r * 0.8, up - r * 0.98, -0.02), 0.12, TIMBER)
	var mid := foot + Vector3(0, up, 0)
	_disc(o, mid, r)
	_eyes(o, mid + Vector3(0, r * 0.45, 0.24), r * 0.27, r * 0.13)
	var top := mid + Vector3(0, r, 0)
	match who:
		"left", "right":  # one tied his headband the other way round from the other
			Toff._box(o, mid + Vector3(0, r * 0.7, 0), Vector3(r * 1.5, 0.12, 0.52), RED if who == "left" else NAVY)
			var side := -1.0 if who == "left" else 1.0
			for k in [0.0, 0.22]:
				Toff._bar(o, mid + Vector3(side * r * 0.72, r * 0.76, 0), mid + Vector3(side * (r * 0.72 + 0.5), r * 0.76 - 0.12 - k, 0.05), 0.09, RED if who == "left" else NAVY)
		"pat":  # a bonnet with a red ribbon, and her pearls
			Toff._lathe(o, top + Vector3(0, -0.22, 0), [[0.95, 0.0], [0.9, 0.1], [0.52, 0.14], [0.48, 0.42], [0.0, 0.56]], 11, [BONE, BONE, RED, BONE])
			for i in 9:
				var a := PI * (0.18 + 0.08 * i)
				Toff._lathe(o, mid + Vector3(-cos(a) * r * 0.62, -sin(a) * r * 0.62, 0.27), [[0.0, -0.06], [0.07, 0.0], [0.0, 0.06]], 6, [BONE])


func _furniture(o: Array) -> void:
	# The line: a whitewashed plank with a red binding at each end.
	Toff._bar(o, at(-7.0, 0.0, 0.04), at(7.0, 0.0, 0.04), 0.2, BONE)
	for x in [-7.0, 7.0]:
		Toff._box(o, at(x, 0.0, -0.1), Vector3(0.3, 1.2, 0.3), TIMBER)
		Toff._box(o, at(x, 0.0, 0.75), Vector3(0.36, 0.2, 0.36), RED)
	# Down both sides, bamboo canes and a string of pennants.
	var cloth := [RED, BONE, NAVY, JADE]
	for side in [-1.0, 1.0]:
		var had := Vector3.INF
		for i in 8:
			var foot := at(side * 9.4, i * 6.4 + 1.0)
			var top := foot + Vector3(0, 2.3, 0)
			Toff._bar(o, foot - Vector3(0, 0.3, 0), top, 0.09, JADE.darkened(0.25))
			if had != Vector3.INF:
				var was := had
				for j in range(1, 7):
					var k := j / 6.0
					var p := had.lerp(top, k) - Vector3(0, sin(k * PI) * 0.4, 0)
					Toff._bar(o, was, p, 0.03, INK)
					if j < 6:
						var c: Color = cloth[(i + j) % 4]
						for n in [Vector3.RIGHT, Vector3.LEFT]:
							Toff._tri(o, p + Vector3(0, 0, -0.2), p + Vector3(0, 0, 0.2), p + Vector3(0, -0.45, 0), n, c, p + n * -0.3)
					was = p
			had = top
	# Nigel's gallows, which he calls a swing.
	var hang := at(0, 22.0)
	for x in [-3.4, 3.4]:
		Toff._bar(o, at(x, 22.0, -0.3), Vector3(hang.x + x, hang.y + 4.75, hang.z), 0.24, TIMBER)
		Toff._bar(o, Vector3(hang.x + x, hang.y + 3.7, hang.z), Vector3(hang.x + x * 0.66, hang.y + 4.6, hang.z), 0.14, TIMBER)
		Toff._box(o, Vector3(hang.x + x, hang.y + 2.9, hang.z), Vector3(0.32, 0.22, 0.32), RED)
	Toff._bar(o, hang + Vector3(-4.1, 4.65, 0), hang + Vector3(4.1, 4.65, 0), 0.24, NAVY)
	# The bell under its little gate.
	var g := at(-3.0, 41.0)
	var hand: Object = Kit.hand(ow.terrain)
	if hand.has_method(&"tor"):
		hand.into = o  # the modelled gate (land/climb_parts.gd), into this one mesh
		hand.put("gate", g, Kit.mat("butts_gate", RED, 0.9, 0.0, true), 0.0, Vector3(0.87, 1.28, 1.0))
	else:
		for x in [-1.3, 1.3]:
			Toff._bar(o, g + Vector3(x, -0.3, 0), g + Vector3(x * 0.9, 4.0, 0), 0.22, RED)
		Toff._bar(o, g + Vector3(-1.7, 3.55, 0), g + Vector3(1.7, 3.55, 0), 0.18, RED)
		Toff._bar(o, g + Vector3(-2.0, 4.1, 0), g + Vector3(2.0, 4.1, 0), 0.26, NAVY)
	Toff._lathe(o, g + Vector3(0, 2.45, 0.1), [[0.0, 0.05], [0.42, 0.05], [0.56, 0.0], [0.5, 0.18], [0.4, 0.75], [0.24, 1.0], [0.0, 1.06]], 11, [INK, BRONZE, BRONZE, BRONZE.lightened(0.12), BRONZE, BRONZE])
	# The board of best scores: wood and paper here, what is chalked on it in butts_board.gd.
	var stand := Transform3D(Basis(Vector3.UP, Board.YAW), at(Board.AT.x, Board.AT.y))
	for q: Array in [[Vector3(-1.75, -0.2, 0), Vector3(0.16, 3.4, 0.16), INK], [Vector3(1.75, -0.2, 0), Vector3(0.16, 3.4, 0.16), INK], [Vector3(0, 0.48, 0), Vector3(3.5, 2.75, 0.08), INK],
			[Vector3(0, 0.58, 0.05), Vector3(3.3, 2.55, 0.02), Color("#D6CAAC")], [Vector3(0, 3.22, 0.1), Vector3(4.1, 0.14, 0.7), RED]]:
		Toff._block(o, stand * Transform3D(Basis.IDENTITY, q[0]), q[1].x, q[1].y, q[1].z, q[2])
	# By the line: a barrel of arrows.
	var b := at(-6.0, -1.8)
	Toff._lathe(o, b, [[0.36, 0.0], [0.44, 0.45], [0.36, 0.9], [0.0, 0.86]], 9, [TIMBER, TIMBER.lightened(0.1), INK])
	for i in 6:
		var a := i * TAU / 6.0
		var p := b + Vector3(cos(a) * 0.16, 0.5, sin(a) * 0.16)
		var q := p + Vector3(cos(a) * 0.16, 0.95, sin(a) * 0.16)
		Toff._bar(o, p, q, 0.04, STRAW)
		Toff._bar(o, q - (q - p).normalized() * 0.25, q, 0.12, [RED, BONE][i % 2])


## The far end: the letterbox and Maureen.
func _far_end(o: Array) -> void:
	var p := at(-8.6, 44.0)
	Toff._bar(o, p + Vector3(0, -0.3, -0.05), p + Vector3(0, 1.4, -0.05), 0.2, TIMBER)
	Toff._box(o, p + Vector3(0, 1.0, 0), Vector3(1.4, 1.35, 0.42), RED, 0.0, NAVY)
	Toff._box(o, p + Vector3(0, 2.0, 0.22), Vector3(0.8, 0.12, 0.05), INK)
	Toff._box(o, p + Vector3(0, 1.2, 0.22), Vector3(0.7, 0.5, 0.04), BONE)
	Toff._block(o, Transform3D(Basis(Vector3.UP, 0.0), p + Vector3(0, 2.35, 0)), 1.8, 0.4, 0.8, NAVY, 0.3)
	var m := at(-6.0, 45.0)
	Toff._bar(o, m + Vector3(0, -0.3, 0), m + Vector3(0, 1.5, 0), 0.13, TIMBER)
	Toff._bar(o, m + Vector3(-1.15, 1.72, 0), m + Vector3(1.15, 1.9, 0), 0.11, TIMBER)
	Toff._lathe(o, m + Vector3(0, 0.45, 0), [[0.62, 0.0], [0.5, 0.35], [0.26, 0.85], [0.34, 1.3], [0.12, 1.45]], 9, [NAVY.lightened(0.12), NAVY, RED, NAVY])
	for x in [-1.0, 1.0]:
		Toff._bar(o, m + Vector3(x * 0.25, 1.78 + x * 0.02, 0), m + Vector3(x * 0.95, 1.8 + x * 0.08, 0), 0.26, NAVY)
		for i in 4:
			Toff._bar(o, m + Vector3(x * 1.05, 1.81 + x * 0.09, 0), m + Vector3(x * 1.4, 1.66 + x * 0.1 + i * 0.12, (i - 1.5) * 0.09), 0.04, STRAW)
	var h := m + Vector3(0, 2.2, 0)
	Toff._lathe(o, h, [[0.0, -0.3], [0.24, -0.2], [0.3, 0.02], [0.22, 0.24], [0.0, 0.3]], 9, [BONE.darkened(0.08)])
	_eyes(o, h + Vector3(0, 0.04, 0.25), 0.11, 0.055)
	Toff._bar(o, h + Vector3(-0.09, -0.12, 0.25), h + Vector3(0.09, -0.12, 0.25), 0.04, RED)
	for i in 8:
		var a := PI * (0.95 + i * 0.157)
		Toff._bar(o, h + Vector3(cos(a) * 0.2, 0.2, sin(a) * 0.2), h + Vector3(cos(a) * 0.42, -0.45, sin(a) * 0.36), 0.08, GOLD)
	Toff._lathe(o, h + Vector3(0, 0.12, 0), [[0.66, 0.0], [0.62, 0.05], [0.0, 0.46]], 11, [STRAW_DARK, STRAW])


## Gerald: a target on one leg with a face, arms of stick, a headband, a sash that says he is the referee, and a flag.
func _make_gerald() -> void:
	var o := Toff._new()
	Toff._bar(o, Vector3(0, -0.2, -0.05), Vector3(0, 0.6, -0.05), 0.18, TIMBER)
	Toff._box(o, Vector3(0, 0.0, 0), Vector3(0.9, 0.12, 0.6), TIMBER)
	var mid := Vector3(0, 1.15, 0)
	_disc(o, mid, 0.7)
	_eyes(o, mid + Vector3(0, 0.3, 0.24), 0.2, 0.11)
	for x in [-1.0, 1.0]:
		Toff._bar(o, mid + Vector3(x * 0.08, 0.44, 0.27), mid + Vector3(x * 0.34, 0.5, 0.27), 0.06, INK)
		Toff._bar(o, mid + Vector3(x * 0.03, 0.12, 0.28), mid + Vector3(x * 0.34, 0.02, 0.27), 0.1, STRAW_DARK)
	Toff._box(o, mid + Vector3(0, 0.52, 0), Vector3(1.0, 0.12, 0.5), RED)
	Toff._bar(o, mid + Vector3(0.5, 0.58, -0.05), mid + Vector3(0.95, 0.36, -0.1), 0.09, RED)
	Toff._bar(o, mid + Vector3(0.5, 0.56, -0.05), mid + Vector3(0.88, 0.18, -0.12), 0.09, RED)
	Toff._bar(o, mid + Vector3(-0.68, 0.05, 0), mid + Vector3(-1.05, -0.35, 0.2), 0.08, TIMBER)
	Toff._bar(o, mid + Vector3(-1.05, -0.35, 0.2), mid + Vector3(-0.72, -0.5, 0.36), 0.08, TIMBER)
	Toff._bar(o, mid + Vector3(0.68, 0.05, 0), mid + Vector3(1.15, 0.3, 0.1), 0.08, TIMBER)
	Toff._bar(o, mid + Vector3(1.15, -0.1, 0.1), mid + Vector3(1.15, 1.2, 0.1), 0.05, STRAW)
	for n in [Vector3.BACK, Vector3.FORWARD]:
		Toff._quad(o, mid + Vector3(1.17, 1.18, 0.1), mid + Vector3(1.75, 1.12, 0.1), mid + Vector3(1.72, 0.74, 0.1), mid + Vector3(1.17, 0.76, 0.1), n, BONE, mid + Vector3(1.4, 1.0, 0.1) - n * 0.3)
	_commit(_gerald, o)
	_turnip = Node3D.new()
	_turnip.position = Vector3(0, 1.86, 0.05)
	_turnip.visible = false
	_gerald.add_child(_turnip)
	o = Toff._new()
	Toff._lathe(o, Vector3.ZERO, [[0.0, 0.0], [0.14, 0.06], [0.24, 0.2], [0.2, 0.36], [0.0, 0.42]], 9, [BONE, BONE, Color("#A0527E"), Color("#A0527E")])
	for x in [-1.0, 0.0, 1.0]:
		Toff._bar(o, Vector3(0, 0.38, 0), Vector3(x * 0.16, 0.72, 0.02), 0.07, JADE)
	_commit(_turnip, o)


## The round's own slip of paper, at the top of the screen.
func draw(h: WorldHud) -> void:
	if round_.is_empty() or h.screen != "":
		return
	var wide := 360.0
	var r := Rect2(h.size.x * 0.5 - wide * 0.5, 112.0, wide, 74.0)  # under the row of buttons
	InkUi.slip(h, r)
	var left := arrows_left()
	for i in ARROWS:
		var a := r.position + Vector2(34 + i * 17, 20)
		var c := InkUi.INK if i < left else Color(InkUi.INK, 0.2)
		h.draw_line(a, a + Vector2(0, 32), c, 3.0)
		h.draw_colored_polygon(PackedVector2Array([a + Vector2(-5, 4), a + Vector2(0, -7), a + Vector2(5, 4)]), c)
	InkUi.words(h, h._font, str(int(round_.score)), Vector2(r.get_center().x + 6, r.position.y + 49), 38, Color("#A8341F"), -1.0, true)
	var t := maxf(float(round_.t), 0.0)
	InkUi.words(h, h._font, "0:%02d" % ceili(t), Vector2(r.end.x - 108, r.position.y + 36), 24, Color("#A8341F") if t < 10.0 else InkUi.INK)
	InkUi.words(h, h._font, "best %d" % int(save().best), Vector2(r.end.x - 108, r.position.y + 58), 16, Color("#5A5348"))

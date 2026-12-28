extends Node3D

## What moves on the Midnight's deck: seven griffins that will not get out of the way, and the Major's kite. The griffins stand
## where they like until the hero shoves them over the side; none is hurt: each opens its wings before the water and sits on it,
## offended. The kite goes round and round, drops three notes, and at last comes in over the stern. sea.gd's quest says which.

const Parts := preload("res://sea/sea_kit.gd")
const D := Land.SHIP_DECK

## [name, where it stands, its turn, how heavy, how big].
const FLOCK := [["Derek", Vector2(696.5, 250), 0.5, 1.0, 1.0], ["Our Susan", Vector2(703.0, 237), -1.1, 0.9, 0.96], ["Sir Reginald", Vector2(693.5, 292), 2.4, 1.15, 1.08],
	["Keith", Vector2(700.0, 262), 1.9, 1.0, 1.0], ["Mardy Pat", Vector2(700.5, 306), -0.4, 1.2, 1.05], ["Little Alan", Vector2(694.5, 270), 3.0, 0.7, 0.78], ["Big Brenda", Vector2(698.5, 320), 0.2, 2.4, 1.5]]
const OVER := ["%s goes over the side, looking you dead in the eye.", "%s falls off the edge, remembers about wings, and is livid.", "%s sits down in the sea and refuses to discuss it.",
	"%s honks the whole way down.", "%s lands on the water like a dropped piano.", "%s was asleep. %s is not asleep now.", "%s goes over. The ship rises a foot."]
const PUSH := 1.9          # units a second for a griffin of weight 1, walked into
const HEAVE := 8.0         # the start of a big shove (E), units a second
const HEAVE_AGAIN := 1.1
const HOUR := 120.0        # seconds the kite's wind lasts
const KEEP := Rect2(706.0, 253.6, 11.0, 30.8)  # the castle's foot, which stops a griffin as it stops you
const LANE := 698.0        # x of the painted line, where the kite comes in
const FAST := 13.0         # units a second at the stern
const HOLD_AT := 3.0
const WORDS := ["Move the beasts from your road, please. I can land on it.", "I can stay up one more hour. That is time enough, if you begin now.", "Please save us. Binh, Lan and five children."]

var sea: Node3D
var flock: Array = []
var kite: Node3D
var clock := -1.0
var tries := 0
var holds := 0
var _stage := -9
var _t := 0.0
var _turn := 0.0
var _heave := 0.0
var _note := 0
var _notes: Array = []
var _scroll: Dictionary = {}
var _state := ""            # the kite's: "" away, "round", "in", "roll", "held", "up", "down"
var _v := 0.0
var _kin: Array = []
var _scrape := 0.0


## Where the outer half of a wing hangs on the inner one.
const WRIST := Vector3(1.15, 0.16, -0.28)


func _ready() -> void:
	for i in FLOCK.size():
		var f: Array = FLOCK[i]
		var n := Node3D.new()
		add_child(n)
		n.scale = Vector3.ONE * float(f[4])
		Parts.put(n, "griffin", Vector3.ZERO, 0.02)
		var wings := []
		var tips := []
		for s in 2:
			wings.append(Parts.put(n, "wing", Vector3([0.3, -0.3][s], 1.72, -0.35), 0.016))
			tips.append(Parts.put(wings[s], "wing_tip", WRIST, 0.016))
		var g := {"i": i, "name": f[0], "node": n, "wings": wings, "tips": tips, "head": Parts.put(n, "griffin_head", Vector3(0, 2.02, -0.86), 0.016), "tail": Parts.put(n, "griffin_tail", Vector3(0, 1.36, 1.26), 0.016), "w": float(f[3]), "r": 0.62 * float(f[4]), "long": 0.95 * float(f[4]), "vel": Vector2.ZERO, "state": "", "t": 0.0}
		g["ent"] = {"id": "griffin_%d" % i, "type": "spot", "pos": Vector3.ZERO, "label": f[0], "height": 2.6 * float(f[4]), "verb": "SHOVE", "use": shove.bind(i), "node": null}
		flock.append(g)
		_settle(g)
	kite = Node3D.new()
	add_child(kite)
	Parts.put(kite, "kite")
	for i in 7:
		var k: int = [6, 0, 1, 2, 3, 4, 5][i]
		_kin.append(Parts.put(kite, "kin%d" % k, [Vector3(0, 0.32, -0.45), Vector3(0, 0.3, 0.35), Vector3(-0.32, 0.32, 0.8), Vector3(0.32, 0.32, 0.8), Vector3(-0.3, 0.34, 1.25), Vector3(0.3, 0.34, 1.25), Vector3(0, 0.34, 1.55)][i], 0.0))
	kite.visible = false


## Whether leaving now would leave the kite in the air with the deck half cleared.
func busy() -> bool:
	return clock >= 0.0 or _state in ["in", "roll", "held"]


func left() -> int:
	return flock.filter(func(g: Dictionary) -> bool: return g.state == "stand").size()


# ---------------------------------------------------------------- griffins

func _put(g: Dictionary, p: Vector3, yaw: float) -> void:
	g.pos = p
	g.yaw = yaw
	g.node.position = p
	g.node.rotation = Vector3(0, yaw, 0)
	g.ent.pos = p


## A griffin back at the place it thinks is its own.
func _settle(g: Dictionary) -> void:
	var f: Array = FLOCK[g.i]
	_put(g, Vector3(f[1].x, D, f[1].y), f[2])
	g.vel = Vector2.ZERO
	g.state = "stand"
	_fold(g, true)
	if not sea.ents.has(g.ent):
		sea.ents.append(g.ent)
		_again()


## The sea's list of what can be used has changed.
func _again() -> void:
	if sea._hung != null:
		sea._unhang()
		sea._hang()


func _gone(g: Dictionary) -> void:
	if sea._hung != null:
		sea._hung.ents.erase(g.ent)
	sea.ents.erase(g.ent)
	sea.ow._collect_ents()


## Wings along the flanks, feathers down; or held out, `beat` radians up from level. The left one is the right one mirrored.
func _fold(g: Dictionary, shut: bool, beat := 0.0) -> void:
	# The outer half follows late: it droops as the wing goes up and bends up as it comes down.
	var late: float = beat if shut else lerpf(g.get("late", beat), beat, 1.0 - exp(-10.0 * get_process_delta_time()))
	g.late = late
	for s in 2:
		var side: float = [1.0, -1.0][s]
		var w: Node3D = g.wings[s]
		if shut:
			w.transform = Transform3D(Basis(Vector3(-0.1 * side, -0.12, 0.82), Vector3(side, 0.1, 0), Vector3(-0.08 * side, -0.62, 0.0)), Vector3(0.42 * side, 1.62, -0.42))
			g.tips[s].rotation = Vector3(0, 0.38, 0)   # tucked in, above the tail
			g.tips[s].scale = Vector3(0.60, 1.0, 0.72)
		else:
			var b := Basis(Vector3.BACK, beat)
			w.transform = Transform3D(Basis(b.x * Vector3(side, 1, 1), b.y * Vector3(side, 1, 1), b.z) .scaled(Vector3.ONE * 1.25), Vector3(0.3 * side, 1.7, -0.3))
			g.tips[s].scale = Vector3.ONE
			g.tips[s].rotation = Vector3(0, 0, clampf(late - beat, -0.7, 0.5))


## What E does at each griffin: a shove on the day of the kite, a herring once they are owed one, and Derek carries whoever
## he has forgiven.
func verbs() -> void:
	for g: Dictionary in flock:
		var v := "SHOVE" if sea.at() < 99 else "PAT"
		if sea.stage("sea_catch") == 1 and not (_fed() & 1 << g.i):
			v = "FEED"
		elif g.i == 0 and sea.fly.trusted():
			v = "RIDE"
		g.ent.verb = v


## Who has had theirs, a bit each, kept in the save.
static func _fed() -> int:
	return int(Run.data.flags.get("sea_fed", 0))


func eaten() -> int:
	return flock.filter(func(g: Dictionary) -> bool: return _fed() & 1 << g.i).size()


const EATS := ["Derek takes it out of your hand as if it had always been his.", "Our Susan swallows it whole and looks for the rest of you.", "Sir Reginald washes his in a puddle first. He has standards.", "Keith eats it, then is startled by it.",
	"Mardy Pat takes it and turns her back. That is a thank you.", "Little Alan runs off with it, falls over, and eats it lying down.", "Big Brenda eats it, the string, and a glove. You had two gloves."]


func _feed(i: int) -> void:
	var g: Dictionary = flock[i]
	if i == 0 and eaten() < 6:
		Run.captions.append("Derek looks at the herring. Derek looks at the others. Derek waits.  (%d of 6 fed)" % eaten())
		return
	if Run.mat("herring") < 1:
		Run.captions.append("No herring left. %s has noticed." % g.name)
		return
	Run.add_mat("herring", -1)
	Run.data.flags["sea_fed"] = _fed() | 1 << i
	g.vel = Vector2.ZERO
	Sfx.ui("pickup")
	Run.captions.append("%s  (%d of 7)" % [EATS[i], eaten()])
	Run.save()
	verbs()
	if eaten() == 7:
		sea.passed("fed")


func shove(i: int) -> void:
	var g: Dictionary = flock[i]
	match str(g.ent.verb):
		"FEED":
			_feed(i)
			return
		"RIDE":
			sea.fly.mount()
			return
	if _heave > 0.0 or g.state != "stand":
		return
	if not (sea.at() == 4):
		Run.captions.append("%s opens one eye. It has seen better. It shuts the eye." % g.name if sea.at() < 99 or not sea.fly.trusted() else "%s allows it. Once." % g.name)
		return
	_heave = HEAVE_AGAIN
	var hero: Vector3 = sea.ow.hero_pos
	var to := Vector2(g.pos.x - hero.x, g.pos.z - hero.z)
	to = to.normalized() if to.length() > 0.05 else Vector2(-1, 0)
	sea.ow.hero_yaw = atan2(-to.x, -to.y)
	sea.ow.hero.play(&"slash", 3, 0.5)
	g.vel = to * HEAVE / sqrt(g.w)
	Sfx.ui("whoosh")
	Sfx.ui("land_heavy")


func _griffins(dt: float) -> void:
	var live: bool = sea.at() == 4
	var hp := Vector2(sea.ow.hero_pos.x, sea.ow.hero_pos.z)
	var aboard: bool = sea.ow.hero_pos.y > D - 1.5
	_heave = maxf(0.0, _heave - dt)
	_scrape = maxf(0.0, _scrape - dt)
	for g: Dictionary in flock:
		g.t += dt
		match g.state:
			"stand": _stands(g, dt, live, hp, aboard)
			"fall": _falls(g, dt)
			"float": _floats(g, dt)
			"home": _homes(g, dt)
		_looks(g, dt, hp)


## Head and tail. A griffin turns its head as a bird does, quickly and then not at all; it watches whoever comes near, and
## one that has been pushed over the side watches him all the way down.
func _looks(g: Dictionary, dt: float, hp: Vector2) -> void:
	var gap := hp - Vector2(g.pos.x, g.pos.z)
	var to := Vector2.ZERO   # pitch, yaw
	var wag := 0.22 * sin(g.t * 1.3 + g.i * 2.0)
	var lift := 0.05 * sin(g.t * 0.9 + g.i)
	if g.i == 0 and sea.fly.on:
		to = Vector2(0.06, 0.0)
		wag = 0.10 * sin(g.t * 3.0)
		lift = -0.25
	elif g.state == "fall" or g.state == "stand" and gap.length() < 7.0:
		to = Vector2(0.0 if g.state == "fall" else -0.12, wrapf(atan2(-gap.x, -gap.y) - float(g.yaw), -PI, PI))
		if absf(to.y) > 1.9:
			to.y = 0.0   # he is behind it; it does not care to look
		if g.state == "fall":
			wag = 0.6 * sin(g.t * 15.0)
	elif g.state != "home":
		var beat := int(g.t / 2.6 + g.i * 0.37)
		to = Vector2(-0.30 + 0.22 * sin(beat * 5.3 + g.i), 0.75 * sin(beat * 2.4 + g.i * 1.7))
	var k := 1.0 - exp(-dt * 9.0)
	var now: Vector2 = g.get("look", Vector2.ZERO)
	now = now.lerp(Vector2(to.x, clampf(to.y, -1.05, 1.05)), k)
	g.look = now
	g.head.rotation = Vector3(now.x, now.y, -0.25 * now.y)
	g.tail.rotation = Vector3(lift, wag, 0)


func _stands(g: Dictionary, dt: float, live: bool, hp: Vector2, aboard: bool) -> void:
	if g.i == 0 and sea.fly.side != "ship":  # Derek, waiting somewhere else
		g.node.scale = Vector3(1, 1.0 + 0.012 * sin(g.t * 1.8), 1)
		return
	var p := Vector2(g.pos.x, g.pos.z)
	var fwd := Vector2(-sin(g.yaw), -cos(g.yaw)) * float(g.long)
	var move := Vector2.ZERO
	if aboard and p.distance_to(hp) < 4.0:
		var near := Geometry2D.get_closest_point_to_segment(hp, p - fwd, p + fwd)
		var gap: float = float(g.r) + 0.4 - near.distance_to(hp)
		if gap > 0.0:
			var n := (hp - near).normalized() if hp.distance_to(near) > 0.02 else Vector2(1, 0)
			var m: Object = sea.ow.mover
			var into: float = -Vector2(m._in_dir.x, m._in_dir.z).dot(n) if m._amount > 0.2 else 0.0
			if into > 0.25 and live:
				move = -n * PUSH * into / float(g.w)
				g.yaw += dt * 0.5 * signf(fwd.cross(-n)) * absf(fwd.normalized().cross(n))
				if _scrape <= 0.0:
					_scrape = 0.55
					Sfx.ui("step_wood", -6.0)
			var out := hp + n * gap
			if Land.deck(out.x, out.y) > D - 0.5:
				sea.ow.hero_pos.x = out.x
				sea.ow.hero_pos.z = out.y
	if live:
		move += _helped(g, p)
	move += g.vel
	g.vel = g.vel.move_toward(Vector2.ZERO, dt * 22.0 / float(g.w))
	if move != Vector2.ZERO:
		p += move * dt
		for o: Dictionary in flock:   # they do not walk through each other
			if o != g and o.state == "stand":
				var q := p - Vector2(o.pos.x, o.pos.z)
				var room: float = float(g.r) + float(o.r) + 0.5
				if q.length() < room and q.length() > 0.01:
					p += q.normalized() * (room - q.length()) * 0.5
		var stone := KEEP.grow(float(g.r))
		if stone.has_point(p):
			var gaps := [p.x - stone.position.x, stone.end.x - p.x, p.y - stone.position.y, stone.end.y - p.y]
			match gaps.find(gaps.min()):
				0: p.x = stone.position.x
				1: p.x = stone.end.x
				2: p.y = stone.position.y
				3: p.y = stone.end.y
	# Asleep it breathes; shoved, it digs in and rocks.
	var fuss := clampf(move.length() / 1.5, 0.0, 1.0)
	_put(g, Vector3(p.x, D, p.y), g.yaw)
	g.node.scale = Vector3.ONE * float(FLOCK[g.i][4]) * Vector3(1, 1.0 + 0.012 * sin(g.t * 1.8 + g.i), 1)
	g.node.rotation.z = fuss * 0.09 * sin(g.t * 17.0)
	if Land.deck(p.x, p.y) < D - 0.5:
		_topple(g, move)


## The deckhands put their shoulders to whichever griffin the hero is at.
func _helped(g: Dictionary, p: Vector2) -> Vector2:
	var force := 0.0
	for h: Dictionary in _crew:
		if h.on == g.i and h.there:
			force += 0.55
	if force == 0.0:
		return Vector2.ZERO
	return _edge(p) * force / float(g.w)


## The way to the nearest side with nothing in it.
static func _edge(p: Vector2) -> Vector2:
	return Vector2(-1, 0) if p.x < 703.0 or p.y > 252.0 and p.y < 300.0 else Vector2(1, 0)


func _topple(g: Dictionary, move: Vector2) -> void:
	g.state = "fall"
	g.t = 0.0
	var out := move.normalized() if move.length() > 0.1 else _edge(Vector2(g.pos.x, g.pos.z))
	g.out = out
	g.fall = Vector3(out.x * 2.6, 1.2, out.y * 2.6)
	_gone(g)
	Sfx.ui("tell")
	var n := 7 - left()
	Run.captions.append(OVER[g.i].replace("%s", g.name) + "  (%d of 7)" % n)
	print("SEA over %s left=%d" % [g.name, left()])
	if left() == 0:
		clock = -1.0
		sea.ow.remove_meta("race_lines")
		sea.ow.remove_meta("race_marks")
		sea.passed("griffins")


func _falls(g: Dictionary, dt: float) -> void:
	var v: Vector3 = g.fall
	var p: Vector3 = g.pos
	var open: bool = p.y < 4.6
	if open:
		v = v.lerp(Vector3(g.out.x * 7.0, 0.3 if p.y < 1.2 else -1.6, g.out.y * 7.0), clampf(dt * 3.5, 0.0, 1.0))
		_fold(g, false, 0.35 + 0.55 * sin(g.t * 16.0))
		if not g.get("opened", false):
			g.opened = true
			Sfx.ui("whoosh")
	else:
		v.y -= 13.0 * dt
	g.fall = v
	p += v * dt
	p.y = maxf(p.y, 0.2)
	_put(g, p, g.yaw)
	g.node.rotation = Vector3(-0.2 if open else -g.t * 1.6, atan2(-g.out.x, -g.out.y) if open else g.yaw, 0.0 if open else sin(g.t * 9.0) * 0.5)
	if open and Vector2(p.x - Land.SHIP.x, p.z - Land.SHIP.y).length() > 22.0 and absf(p.x - Land.SHIP.x) > 19.0 or g.t > 7.0:
		g.state = "float"
		g.opened = false
		g.at = Vector2(p.x, p.z)
		g.t = 0.0
		_fold(g, true)
		Sfx.ui("land_heavy")


## On the water, back turned to the ship.
func _floats(g: Dictionary, dt: float) -> void:
	var at: Vector2 = g.at
	var away := atan2(-(at.x - Land.SHIP.x), -(at.y - Land.SHIP.y)) + 0.4 * sin(g.t * 0.3 + g.i)
	var low := Land.WATER_Y - 0.72 * float(FLOCK[g.i][4]) + 0.09 * sin(g.t * 1.4 + g.i)
	var in_ := clampf(g.t, 0.0, 1.0)  # it settles onto the water and turns its back; it does not snap
	_put(g, Vector3(at.x + 0.5 * in_ * sin(g.t * 0.23 + g.i), lerpf(g.pos.y, low, clampf(dt * 5.0, 0.0, 1.0)), at.y + 0.5 * in_ * cos(g.t * 0.2)), lerp_angle(g.yaw, away, clampf(dt * 2.0, 0.0, 1.0)))
	g.node.rotation.z = 0.05 * sin(g.t * 1.1 + g.i)


func _fly_home(g: Dictionary, to: Variant = null) -> void:
	g.state = "home"
	g.to = to
	g.t = 0.0
	g.start = g.pos


func _homes(g: Dictionary, dt: float) -> void:
	var f: Array = FLOCK[g.i]
	var k := clampf(g.t / 3.5, 0.0, 1.0)
	var to: Vector3 = g.to if g.get("to") != null else Vector3(f[1].x, D, f[1].y)
	var p: Vector3 = (g.start as Vector3).lerp(to, smoothstep(0.0, 1.0, k)) + Vector3.UP * 7.0 * sin(k * PI)
	_fold(g, false, 0.2 + 0.7 * sin(g.t * 11.0))
	_put(g, p, atan2(-(to.x - g.start.x), -(to.z - g.start.z)))
	if k >= 1.0:
		_settle(g)
		if g.to != null:
			_put(g, to, PI * 0.5)


# ---------------------------------------------------------------- the deckhands

var _crew: Array = []


func _deckhands(dt: float) -> void:
	if _crew.is_empty():
		for h: Node3D in sea.hands:
			_crew.append({"node": h, "home": h.position, "on": -1, "there": false})
	var want := -1
	if sea.at() == 4:
		var best := 7.0
		for g: Dictionary in flock:
			var d: float = Vector2(g.pos.x - sea.ow.hero_pos.x, g.pos.z - sea.ow.hero_pos.z).length()
			if g.state == "stand" and d < best and sea.ow.hero_pos.y > D - 1.5:
				best = d
				want = g.i
	for i in _crew.size():
		var h: Dictionary = _crew[i]
		h.on = want
		var to: Vector3 = h.home
		var face := 0.0
		if want >= 0:
			var g: Dictionary = flock[want]
			var e := _edge(Vector2(g.pos.x, g.pos.z))
			var side := Vector2(-e.y, e.x) * (i - 1) * 0.75 * float(FLOCK[want][4])
			var q := Vector2(g.pos.x, g.pos.z) - e * (float(g.r) + 0.55 * float(g.long)) + side
			to = Vector3(q.x, D, q.y)
			face = atan2(-e.x, -e.y)
		elif sea.at() == 5 and _state in ["roll", "held"]:
			to = Vector3(LANE + [2.6, -2.6, 3.4][i], D, kite.position.z + 0.6 * i)
		var n: Node3D = h.node
		var gap := to - n.position
		gap.y = 0.0
		h.there = want >= 0 and gap.length() < 0.5
		if gap.length() > 0.15:
			n.position += gap.normalized() * minf(6.6 * dt, gap.length())
			n.position.y = D
			if gap.length() > 0.4:
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-gap.x, -gap.z), clampf(dt * 10.0, 0.0, 1.0))
		if h.there:
			n.rotation.y = face
			n.rotation.x = -0.35
		else:
			n.rotation.x = 0.0
		n.set_walk(1.0 if gap.length() > 0.3 or h.there else 0.0)


# ---------------------------------------------------------------- the kite

func tick(dt: float) -> void:
	var at: int = sea.at()
	if at != _stage:
		_begin(at)
		_stage = at
	_t += dt
	_griffins(dt)
	_deckhands(dt)
	if at == 2:
		_dropping(dt)
	if at == 4 and left() > 0:
		_count(dt)
	_fly(dt)


## The quest came to a new step (or the ship was stood up in the middle of one).
func _begin(at: int) -> void:
	_t = 0.0
	if at <= 4:
		_state = "round"
		if at == 4:
			clock = HOUR
			tries = 1
			Run.captions.append("One more hour. Walk into a griffin to shove it. E gives it a big heave.")
			Sfx.ui("bell")
	elif at == 5:
		clock = -1.0
		_away()
		_state = "round"
		tries = 0
	else:
		if at < 99:
			_away()
		else:
			for g: Dictionary in flock:
				if g.state in ["float", "fall"]:
					_fly_home(g)
		_down(_state == "down")
	kite.visible = _state != ""
	for i in _kin.size():
		_kin[i].visible = at < 6
	if at == 2:
		_note = 0
		_t = 0.0


## The deck as it is after step 4: every griffin sitting on the sea.
func _away() -> void:
	for g: Dictionary in flock:
		if g.state == "stand":
			_gone(g)
			g.state = "float"
			g.at = Vector2(676.0 - 3.0 * (g.i % 3), 232.0 + 11.0 * g.i) if g.i % 2 == 0 else Vector2(729.0 + 3.0 * (g.i % 3), 226.0 + 13.0 * g.i)


func _count(dt: float) -> void:
	if sea.ow.hud.screen == "" and sea._aboard:
		clock -= dt
	var s := maxi(0, ceili(clock))
	sea.ow.set_meta("race_lines", ["ONE MORE HOUR  %d:%02d" % [s / 60, s % 60], "Griffins overboard: %d of 7" % (7 - left())])
	sea.ow.set_meta("race_marks", flock.filter(func(g: Dictionary) -> bool: return g.state == "stand").map(func(g: Dictionary) -> Vector2: return Vector2(g.pos.x, g.pos.z)))
	if clock > 0.0:
		return
	tries += 1
	clock = HOUR
	for g: Dictionary in flock:
		if g.state != "stand":
			_fly_home(g)
	Sfx.ui("bell")
	Run.captions.append("The griffins get bored and fly back. The kite finds one more breath of wind. Verna: \"Right. AGAIN.\"")
	print("SEA again tries=%d" % tries)


## Round the ship, low enough to count heads; then in over the stern.
func _fly(dt: float) -> void:
	match _state:
		"round":
			_turn += dt * 0.23
			var r := Vector2(46.0, 74.0)
			var p := Vector3(Land.SHIP.x + cos(_turn) * r.x, 30.0 + 2.5 * sin(_turn * 2.0), Land.SHIP.y + sin(_turn) * r.y)
			var go := Vector3(-sin(_turn) * r.x, 0, cos(_turn) * r.y)
			kite.position = p
			kite.rotation = Vector3(0.03 * sin(_turn * 5.0), atan2(-go.x, -go.z), -0.3 + 0.06 * sin(_turn * 7.0))
			if sea.at() == 5 and _t > 5.0 and sea._aboard:
				_come_in()
		"in":
			_v += dt / 5.5
			var k := clampf(_v, 0.0, 1.0)
			kite.position = Vector3(LANE + 3.0 * sin(k * 9.0) * (1.0 - k), lerpf(D + 21.0, D, k * k * (3.0 - 2.0 * k)), lerpf(402.0, 322.0, k))
			kite.rotation = Vector3(-0.05 + 0.16 * k, 0.0, 0.1 * sin(k * 11.0) * (1.0 - k))
			if k >= 1.0:
				_state = "roll"
				_v = FAST
				_t = 0.0
				Sfx.ui("land_heavy")
				Run.captions.append("Down! It bounces! GET HOLD OF IT!")
		"roll", "held":
			var held := _state == "held"
			_v = maxf(0.0, _v - dt * (clampf(_v * _v / (2.0 * maxf(1.0, kite.position.z - 262.0)), 1.8, 15.0) if held else 0.5))
			kite.position.z -= _v * dt
			if held and absf(sea.ow.hero_pos.z - kite.position.z) < 5.0 and absf(sea.ow.hero_pos.x - LANE) < 5.0:
				sea.ow.hero_pos.z -= _v * dt  # you go where it goes
				sea.ow.hero_yaw = 0.0
			var hop := absf(sin(_t * 3.6)) * 1.5 * exp(-_t * 0.75) if not held else 0.0
			kite.position.y = move_toward(kite.position.y, D + hop, dt * 9.0)
			kite.rotation = Vector3(0.12 * exp(-_t) * sin(_t * 8.0), 0.0, 0.06 * sin(_t * 5.0) * (0.0 if held else 1.0))
			var hero: Vector3 = sea.ow.hero_pos
			var off := Vector2(hero.x - kite.position.x, clampf(hero.z - kite.position.z, -1.8, 2.2) - (hero.z - kite.position.z))
			var reach: float = off.length()
			# Third time round the deckhands have worked out where to stand.
			if not held and hero.y > D - 1.5 and (reach < HOLD_AT or tries >= 2 and kite.position.z < 262.0):
				_hold()
			elif held and _v <= 0.0:
				_state = "down"
				Sfx.ui("quest")
				sea.passed("landed")
			elif not held and kite.position.z < 211.0:
				_state = "up"
				_t = 0.0
				tries += 1
				Sfx.ui("whoosh")
				Run.captions.append("Off the bow! It drops, catches the wind, and climbs. It is coming round again. Stand on the red line.")
				print("SEA missed tries=%d" % tries)
		"up":
			var k := clampf(_t / 4.0, 0.0, 1.0)
			kite.position = Vector3(LANE + 40.0 * k * k, D - 5.0 * sin(k * PI) * (1.0 - k) + 21.0 * k, 211.0 - 40.0 * k)
			kite.rotation = Vector3(0.25 * k, -0.8 * k, -0.3 * k)
			if k >= 1.0:
				_come_in()


func _come_in() -> void:
	_state = "in"
	_v = 0.0
	Sfx.ui("bell")
	Run.captions.append("Halyard: \"Here it comes, over the stern! Be on the red line and grab it!\"")


func _hold() -> void:
	_state = "held"
	holds += 1
	var hero: Node3D = sea.ow.hero
	hero.play(&"slash", 3, 0.6)
	Sfx.ui("land")
	Run.captions.append("You get both arms round a skid. Boots. Splinters. Three deckhands land on top of you. It slows.")
	print("SEA held z=%.1f v=%.1f" % [kite.position.z, _v])


## At rest where it was stopped, its people out of it and standing by.
func _down(just: bool) -> void:
	_state = "down"
	if not just:
		kite.position = Vector3(LANE, D, 262.0)
		kite.rotation = Vector3.ZERO
	sea._house()


## ---- The notes: two go over the side, the third is tied to something heavy.
func _dropping(dt: float) -> void:
	if _note < 3 and _t > 2.5 + 4.5 * _note:
		var n := Parts.put(self, "scroll", kite.position, 0.015)
		n.position = Vector3(695.0 + 3.0 * _note, D + 16.0, 274.0 - 4.0 * _note)
		if _note < 2:
			n.scale = Vector3(1, 1, 0.5)
		_notes.append({"n": n, "i": _note, "t": 0.0})
		Run.captions.append(["Something white drops from the kite. The wind has it. It is gone over the side.", "Another. A deckhand jumps for it, misses, and says a word.", "A third, and this one falls like a stone. It is tied to a scabbard."][_note])
		_note += 1
	for d: Dictionary in _notes:
		d.t += dt
		var n: Node3D = d.n
		if d.i < 2:
			n.position += Vector3(-3.4 - 1.5 * d.t, -4.2 + 2.6 * sin(d.t * 3.0), 2.0 * sin(d.t * 2.2)) * dt
			n.rotation += Vector3(2.0, 1.4, 2.6) * dt
			n.visible = n.position.y > Land.WATER_Y
		elif n.position.y > D + 0.03:
			n.position.y = maxf(D + 0.02, n.position.y - (4.0 + 11.0 * d.t) * dt)
			n.rotation.x = d.t * 6.0
			if n.position.y <= D + 0.03:
				n.rotation = Vector3(0, 0.7, 0)
				Sfx.ui("land")
				_scroll = {"id": "sea_note", "type": "spot", "pos": n.position, "label": "A note on a scabbard", "height": 0.9, "verb": "READ", "use": read, "node": null}
				sea.ents.append(_scroll)
				_again()


func read() -> void:
	if _scroll.is_empty():
		return
	sea._hung.ents.erase(_scroll)
	sea.ents.erase(_scroll)
	_scroll = {}
	for d: Dictionary in _notes:
		d.n.queue_free()
	_notes = []
	sea.ow._collect_ents()
	sea.ow.near = {}
	Sfx.ui("ui_open")
	sea.ow.hud.talk({"name": "The note", "lines": WORDS.duplicate(), "choices": []})
	sea.passed("note")

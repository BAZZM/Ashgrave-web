extends Node3D

## The Illumination (docs/NINJA_CRUISER.md, "The rival"): a ninja ship that wants to be seen, lying north of the Midnight once
## Derek can be ridden. Four racks of festival rockets go for him in the quest In Broad Daylight; a barrel of herring dropped on
## a rack brings the gulls, who end its evening. Nobody is hurt by any of it. Her captain, Flash Maud, is fought on her deck as a
## quest foe (data/quests_sea.json `foe`, quest_foes.gd), and afterwards says whether the lamps stay lit. Little Alan the
## griffin stands on the tower until then. land.gd `deck` makes her deck ground from the flag `sea_glare`, which is set here.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Parts := preload("res://sea/sea_kit.gd")
const MID := Vector2(722, 140)
const DECK := 7.0
const RACKS := [Vector2(-5.6, -14), Vector2(5.6, -14), Vector2(-5.6, 9), Vector2(5.6, 9)]
const DROP_R := 6.0           # how near over a rack Derek lets go
const DROP_UP := 15.0         # and how low
const REACH := 84.0           # how far off they start to fire
const EVERY := 2.0            # seconds from one rocket to the next, all racks together
const FLY := 20.0             # a rocket's speed
const BEND := 0.85            # and how hard it turns after him, radians a second
const LIFE := 4.6
const HIT := 1.7
const COMES := 14.0           # seconds she takes to come in, the first time

var sea: Node3D
var racks: Array = []
var rockets: Array = []
var fired := 0
var burst := 0
var solids: Array = []
var _barrels: Array = []
var _crew: Array = []
var _lamps: Array = []
var _whirl: Node3D
var _hat: Node3D
var _t := 0.0
var _next := 1.0
var _in := 1.0
var _stage := -9
var _maud: Dictionary = {}


func _ready() -> void:
	position = Vector3(MID.x, 0, MID.y)
	if not Run.data.flags.has("sea_glare"):
		Run.data.flags["sea_glare"] = 1
		_in = 0.0
		Run.captions.append("A light comes up in the north. Then four thousand more. There is a band.")
		Sfx.ui("bell")
	Parts.put(self, "rival", Vector3(0, 0, 0), 0.045)
	_lamps = [Parts.put(self, "rival_glow"), Parts.put(self, "whirl_glow", Vector3(0, DECK + 12.6, 17.2))]
	_whirl = _lamps[1]
	_hat = Node3D.new()
	Parts.put(_hat, "crown", Vector3.ZERO, 0.015)
	Parts.put(_hat, "crown_glow")
	_hat.position = Vector3(0, 2.52, -1.08)
	sea.deck.flock[5].node.add_child(_hat)
	for i in RACKS.size():
		var r: Vector2 = RACKS[i]
		var n: Node3D = Parts.put(self, "rack", Vector3(r.x, DECK, r.y), 0.025)
		n.rotation.y = 0.35 * signf(-r.x)
		var hoop := Parts.put(self, "ring_glow", Vector3(r.x, DECK + 5.0, r.y))
		hoop.rotation.x = PI * 0.5
		racks.append({"at": r, "node": n, "hoop": hoop, "live": true, "gulls": [], "t": 0.0})
		solids.append(Solids.box(MID.x + r.x, MID.y + r.y, 0.0, 2.6, 2.2, -INF, DECK + 2.0))
	solids.append(Solids.box(MID.x, MID.y + 20.0, 0.0, 8.0, 8.0, -INF, DECK + 9.0))
	solids.append(Solids.box(MID.x - 6.9, MID.y + 2.55, 0.0, 1.0, 3.0, -INF, DECK + 2.0))
	for z: float in [-3.0, 2.6]:
		solids.append(Solids.box(MID.x + 6.8, MID.y + z, 0.0, 1.8, 1.8, -INF, DECK + 1.24))
	for i in (2 if Kit.Look.lean() else 4):
		var h: Node3D = Parts.person(self, "spark")
		var q: Vector2 = RACKS[i] + Vector2(-signf(RACKS[i].x) * 1.2, 2.2)
		h.position = Vector3(q.x, DECK, q.y)
		_crew.append({"n": h, "home": h.position, "i": i})


func lit() -> bool:
	return str(Run.data.flags.get("sea_rival", "")) != "dark"


func left() -> int:
	return racks.filter(func(r: Dictionary) -> bool: return r.live).size()


func tick(dt: float) -> void:
	_t += dt
	if _in < 1.0:  # she comes in out of the north, band first
		_in = minf(1.0, _in + dt / COMES)
		position.z = MID.y - 170.0 * pow(1.0 - _in, 2.0)
	position.y = 0.06 * sin(_t * 0.7)
	_whirl.rotation.z = _t * 0.9
	var at: int = sea.stage("sea_rival")
	if at != _stage:
		_stage = at
		_turned(at)
	if at == 0:
		_battle(dt)
	_flights(dt)
	_drops(dt)
	_mob(dt)


## The quest came to a new step, or she was stood up in the middle of one.
func _turned(at: int) -> void:
	for r: Dictionary in racks:
		if at > 0 and r.live:
			_silence(r)
		r.hoop.visible = at == 0 and r.live
	for l: Node3D in _lamps:
		l.visible = lit()
	var alan: Dictionary = sea.deck.flock[5]
	if at < 4 and alan.state != "kept":
		if alan.state == "stand":
			sea.deck._gone(alan)
		alan.state = "kept"
		sea.deck._fold(alan, true)
		sea.deck._put(alan, Vector3(MID.x, DECK + 9.15, MID.y + 20.0), 0.3)
	elif at >= 4 and alan.state == "kept":
		sea.deck._fly_home(alan)
	if at >= 3 and _maud.is_empty():
		_maud = sea._stand("maud", MID + Vector2(0, -3), 0.0)
		sea._relist()


## Racks that can see him take turns.
func _battle(dt: float) -> void:
	var fly: Node3D = sea.fly
	var near: bool = fly.on and fly._back < 0.0 and Vector2(fly.pos.x - MID.x, fly.pos.z - MID.y).length() < REACH
	if fly.on:
		sea.ow.set_meta("race_lines", ["IN BROAD DAYLIGHT", "Rocket racks herringed: %d of 4" % (4 - left()), "Derek's patience: %d of %d" % [fly.OUCH - fly.hits, fly.OUCH]])
		sea.ow.set_meta("race_marks", racks.filter(func(r: Dictionary) -> bool: return r.live).map(func(r: Dictionary) -> Vector2: return MID + r.at))
	if not near:
		return
	_next -= dt
	if _next <= 0.0:
		_next = EVERY
		var able: Array = racks.filter(func(r: Dictionary) -> bool: return r.live)
		if not able.is_empty() and rockets.size() < 4:
			_fire(able[fired % able.size()])
	for r: Dictionary in racks:
		if r.live and not r.get("due", false) and Vector2(fly.pos.x - MID.x - r.at.x, fly.pos.z - MID.y - r.at.y).length() < DROP_R and fly.pos.y < DECK + DROP_UP:
			r["due"] = true
			var b := Parts.put(self, "barrel", fly.pos - position + Vector3(0, -1.2, 0), 0.02)
			_barrels.append({"n": b, "r": r, "from": b.position, "t": 0.0})
			Sfx.ui("whoosh")


func _fire(r: Dictionary) -> void:
	fired += 1
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(r.at.x, DECK + 2.8, r.at.y)
	Parts.put(n, "rocket", Vector3.ZERO, 0.02)
	var tail := Parts.put(n, "rocket_glow", Vector3(0, 0, 1.0))
	tail.scale = Vector3.ONE * 0.45
	var to: Vector3 = sea.fly.pos - position - n.position
	rockets.append({"n": n, "tail": tail, "dir": (to.normalized() + Vector3.UP * 0.5).normalized(), "t": 0.0, "pop": -1.0})
	Sfx.ui("spell_fire", -5.0)


func _flights(dt: float) -> void:
	for i in range(rockets.size() - 1, -1, -1):
		var k: Dictionary = rockets[i]
		var n: Node3D = k.n
		k.t += dt
		if k.pop >= 0.0:  # a flower of sparks, and gone
			k.pop += dt * 1.8
			k.tail.scale = Vector3.ONE * (0.6 + 4.4 * sqrt(k.pop))
			k.tail.rotation.z += dt * 2.0
			if k.pop >= 1.0:
				n.queue_free()
				rockets.remove_at(i)
			continue
		var fly: Node3D = sea.fly
		var at: Vector3 = n.position + position
		if fly.on and fly._back < 0.0:
			var want: Vector3 = (fly.pos - at).normalized()
			var off: float = k.dir.angle_to(want)
			if off > 0.01 and k.t > 0.35:
				k.dir = (k.dir as Vector3).slerp(want, minf(1.0, BEND * dt / off)).normalized()
			if at.distance_to(fly.pos) < HIT and fly._spin <= 0.0:
				_pop(k)
				if fly.hurt():
					for o: Dictionary in rockets:
						if o.pop < 0.0:
							_pop(o)
				continue
		n.position += k.dir * FLY * dt
		if absf(k.dir.y) < 0.98:
			n.look_at(n.global_position + k.dir)
		k.tail.scale = Vector3.ONE * (0.4 + 0.12 * sin(k.t * 40.0))
		k.tail.rotation.z += dt * 9.0
		if k.t > LIFE or at.y < Land.WATER_Y:
			_pop(k)


func _pop(k: Dictionary) -> void:
	k.pop = 0.0
	burst += 1
	Sfx.ui("firework", -8.0)


func _drops(dt: float) -> void:
	for i in range(_barrels.size() - 1, -1, -1):
		var b: Dictionary = _barrels[i]
		b.t += dt * 1.5
		var to := Vector3(b.r.at.x, DECK + 1.6, b.r.at.y)
		var k := clampf(b.t, 0.0, 1.0)
		b.n.position = (b.from as Vector3).lerp(to, k) + Vector3.UP * 1.5 * sin(k * PI)
		b.n.rotation += Vector3(5.0, 1.0, 3.0) * dt
		if k >= 1.0:
			b.n.queue_free()
			_barrels.remove_at(i)
			if b.r.live:
				_silence(b.r)
				Sfx.ui("break")
				var n := 4 - left()
				Run.captions.append(["Herring everywhere. Then gulls everywhere. That rack is a restaurant now.", "Direct hit. A trombone stops mid-note.", "\"NOT THE GOOD ROCKETS,\" says somebody, from under a gull.", "The last rack goes under in feathers. The deck is clear. In a manner of speaking."][n - 1] + "  (%d of 4)" % n)
				print("SEA herringed left=%d" % left())
				if n == 4:
					for o: Dictionary in rockets:
						if o.pop < 0.0:
							_pop(o)
					sea.ow.remove_meta("race_lines")
					sea.ow.remove_meta("race_marks")
					sea.passed("racks")


## The gulls have it.
func _silence(r: Dictionary) -> void:
	r.live = false
	r.hoop.visible = false
	for i in (3 if Kit.Look.lean() else 6):
		r.gulls.append(Parts.put(self, "gull", Vector3(r.at.x, DECK + 3.0, r.at.y), 0.012))


func _mob(dt: float) -> void:
	for r: Dictionary in racks:
		r.t += dt
		for i in r.gulls.size():
			var g: Node3D = r.gulls[i]
			var a: float = r.t * (1.3 + 0.17 * i) + TAU * i / r.gulls.size()
			var w: float = 1.3 + 0.35 * (i % 3)
			g.position = Vector3(r.at.x + cos(a) * w, DECK + 2.7 + 0.5 * (i % 3) + 0.5 * sin(r.t * 2.3 + i * 1.7), r.at.y + sin(a) * w)
			g.rotation = Vector3(0, -a, -0.35)
			g.scale = Vector3(1, cos(r.t * 13.0 + i * 2.0), 1)
			if absf(g.scale.y) < 0.12:
				g.scale.y = 0.12
	for c: Dictionary in _crew:
		var n: Node3D = c.n
		var busy: bool = not racks[c.i].live and _stage < 3
		if busy:  # round and round, hat first
			var a: float = _t * 2.6 + c.i
			n.position = c.home + Vector3(cos(a) * 1.0, 0, sin(a) * 0.9)
			n.rotation.y = -a + PI
		n.set_walk(1.0 if busy else 0.0)


func leave() -> void:
	pass

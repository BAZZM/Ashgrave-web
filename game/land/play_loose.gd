extends RefCounted
## Loose things (docs/PLAYTHINGS.md, "Loose things"): straw balls, temari, turnips, buckets, barrels, crates of pots and paper
## lanterns that stand about the villages and answer to the hero: walked into they are nudged, run into they are kicked,
## landed by they hop. They fall, roll down the land, bounce off what is solid and off each other, float, and go to
## sleep. The pots, the lanterns and the turnips break under a dash, a heavy landing, an arrow or a fast barrel. By the
## houses south of the hearth in Ballusbag there is a goal, and a hen in it.
##
## game/land/play.gd holds it and says when to call what. No physics engine: each thing is a ball to the others and to
## the land (a barrel or a bucket is a ball that knows which way its long axis lies). A cluster within LIVE of the hero is
## live, the rest are nowhere: no nodes, no work. A thing asleep costs one look at how far off the hero is. All of a kind
## are drawn by one MultiMesh. Once the hero is GONE away a cluster is put back as it was, the broken ones whole.

const Toff := preload("res://scripts/toff_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Solids := preload("res://scripts/solids.gd")
const Tune := preload("res://scripts/combat_tune.gd")

const SHADE := 16.0       # a kind none of which is nearer than this throws no shadow
const LIVE := 60.0        # units from a cluster's middle: nearer, it is drawn and can be touched
const GONE := 70.0        # further, it is put back
const G := 24.0           # what they fall by, u/s squared
const NEAR := 3.0         # how far round a thing its walls are kept in mind
const CLIMB := 0.14       # a step it rolls up
const PIECE := 0.2        # the longest step one is moved by at once
const MOST_SPEED := 24.0
const BODY := 0.34        # the hero's half width here
const NUDGE := 1.12       # a thing walked into goes this many times the hero's speed
const KICK := 1.3         # run into
const KICK_FROM := 6.5    # the hero's speed from which it is a kick
const DASH_KICK := 17.0   # what a dash gives
const HOP_REACH := 2.6    # a landing this near makes them hop
const HEAVY := 2.5        # a fall this long onto a thing that breaks, breaks it
const SMASH := 8.0        # so does another thing at this speed
const SLEEP := 0.35       # seconds still before it sleeps
const DAY_MOST := 15      # garlic found in broken things, a day
const FIND := 0.3         # how often there is any
const DRIFT := 0.9        # the river's pull
const SHARDS := 80
const SHARD_LIFE := 2.4

## kind -> r: its ball; h: height standing (0: a ball); m: weight; e: bounce; f: how fast rolling is lost; kick, lift: what
## it takes of a kick, along and up; frail: it breaks; sound, pitch.
const KINDS := {
	"straw": {"r": 0.52, "h": 0.0, "m": 1.5, "e": 0.45, "f": 1.7, "kick": 0.95, "lift": 0.7, "frail": false, "sound": "step_grass", "pitch": 0.8},
	"temari": {"r": 0.3, "h": 0.0, "m": 0.4, "e": 0.66, "f": 2.3, "kick": 1.05, "lift": 1.0, "frail": false, "sound": "step_dirt", "pitch": 1.4},
	"turnip": {"r": 0.27, "h": 0.0, "m": 0.5, "e": 0.3, "f": 3.2, "kick": 0.8, "lift": 0.8, "frail": true, "sound": "step_dirt", "pitch": 1.1},
	"barrel": {"r": 0.38, "h": 0.92, "m": 1.8, "e": 0.32, "f": 1.3, "kick": 0.85, "lift": 0.35, "frail": false, "sound": "step_wood", "pitch": 0.75},
	"bucket": {"r": 0.27, "h": 0.5, "m": 0.6, "e": 0.42, "f": 1.8, "kick": 1.0, "lift": 1.0, "frail": false, "sound": "step_wood", "pitch": 1.35},
	"pots": {"r": 0.46, "h": 0.72, "m": 3.0, "e": 0.1, "f": 9.0, "kick": 0.5, "lift": 0.0, "frail": true, "sound": "step_wood", "pitch": 0.9},
	"lantern": {"r": 0.32, "h": 0.74, "m": 0.25, "e": 0.4, "f": 1.6, "kick": 1.0, "lift": 1.2, "frail": true, "sound": "step_grass", "pitch": 1.5},
}
const STRAW := Color("#D3B26A")
const STRAW_DARK := Color("#A98442")
const WOOD := Color("#8A6238")
const WOOD_LIT := Color("#A67B4A")
const CLAY := Color("#B4633F")
const MAUVE := Color("#7C4A78")
const LEAF := Color("#4E7A3A")
const LAMP := Color("#FFC765")
const FOAM := Color("#B9D3E6")
const BITS := {"pots": [CLAY, CLAY, WOOD, WOOD_LIT, STRAW], "lantern": [Toff.PAPER, LAMP, Toff.RED, Toff.INK], "turnip": [Toff.PAPER, Toff.PAPER, MAUVE, LEAF], "splash": [FOAM, Toff.PAPER, FOAM]}

## Where they stand: name -> [middle, [[kind, x, z, turn], ...]]. A fifth number stands a thing that high over the ground, in
## a pile with the rest of its sixth (one of a pile woken wakes them all). None is on a road, in a doorway or by a person;
## the robot asks the land that of every one.
const CLUSTERS := {
	"market": [Vector2(6, -5), [["pots", 3.9, -4.0, 0.3], ["pots", 10.4, 1.4, 1.2], ["turnip", 9.6, -5.9, 0.4], ["turnip", 10.2, -5.5, 2.0], ["turnip", 9.6, -5.2, 4.0],
		["bucket", 4.4, -9.4, 0.0], ["barrel", 4.0, -6.6, 0.6], ["lantern", 5.4, 0.6, 0.0]]],
	"smithy": [Vector2(-12, 10), [["bucket", -10.6, 9.4, 0.0], ["bucket", -10.2, 6.2, 1.0], ["barrel", -9.4, 11.4, 0.4]]],
	"green": [Vector2(1, 44), [["temari", 3.0, 42.4, 0.0], ["straw", -7.6, 46.4, 0.0, 0.0, 1], ["straw", -6.5, 46.4, 1.0, 0.0, 1], ["straw", -5.4, 46.4, 2.0, 0.0, 1],
		["straw", -7.05, 46.4, 3.0, 0.92, 1], ["straw", -5.95, 46.4, 4.0, 0.92, 1], ["straw", -6.5, 46.4, 5.0, 1.84, 1],
		["lantern", -5.4, 41.2, 0.0], ["bucket", 13.6, 44.6, 0.0]]],
	"harry": [Vector2(64, -9), [["barrel", 58.0, -9.6, 0.2], ["pots", 58.6, -11.2, 0.8], ["barrel", 67.4, -10.6, 0.0], ["bucket", 66.8, -9.4, 0.0], ["temari", 68.2, -8.8, 1.0]]],
	"prove": [Vector2(24, -68), [["straw", 21.0, -69.0, 0.0], ["straw", 40.0, -64.0, 1.0], ["temari", 33.0, -69.5, 0.0],
		["barrel", 9.4, -69.0, 0.0, 0.0, 2], ["barrel", 8.3, -69.6, 0.5, 0.0, 2], ["barrel", 8.3, -68.4, 1.0, 0.0, 2], ["barrel", 7.2, -70.2, 1.5, 0.0, 2], ["barrel", 7.2, -69.0, 2.0, 0.0, 2], ["barrel", 7.2, -67.8, 2.5, 0.0, 2]]],
	"nan": [Vector2(-55, 1), [["turnip", -54.2, 1.2, 0.0, 0.0, 3], ["turnip", -53.6, 1.2, 1.0, 0.0, 3], ["turnip", -53.9, 0.7, 2.0, 0.0, 3], ["turnip", -53.9, 1.02, 3.0, 0.44, 3],
		["straw", -58.4, -1.6, 0.0], ["straw", -57.6, 1.8, 2.0], ["bucket", -52.6, 0.4, 0.0]]],
	"tam": [Vector2(86, 111), [["barrel", 82.4, 113.2, 0.4], ["bucket", 90.6, 111.0, 0.0], ["bucket", 90.0, 109.6, 1.0]]],
	"wells": [Vector2(268, 62), [["pots", 259.8, 60.4, 0.2], ["lantern", 261.4, 61.0, 0.0], ["barrel", 274.4, 63.0, 0.3], ["temari", 285.0, 64.6, 0.0]]],
	"brook": [Vector2(390, 62), [["pots", 393.4, 58.4, 0.1], ["lantern", 397.6, 58.4, 0.0], ["barrel", 383.8, 58.6, 0.0], ["pots", 394.6, 64.0, 0.7],
		["turnip", 379.2, 64.2, 0.0, 0.0, 4], ["turnip", 379.8, 64.2, 1.0, 0.0, 4], ["turnip", 379.5, 64.7, 2.0, 0.0, 4], ["turnip", 379.5, 64.38, 3.0, 0.44, 4]]],
	"salt": [Vector2(408, -24), [["barrel", 409.0, -27.8, 0.0], ["barrel", 410.0, -27.6, 1.0], ["bucket", 414.6, -17.6, 0.0], ["bucket", 413.8, -18.0, 1.0], ["pots", 399.4, -18.4, 0.3]]],
	# By the foes of the six climbs: to be rolled into them (`_bowl`).
	"delf": [Vector2(150, -20), [["barrel", 152.0, -12.0, 0.2], ["barrel", 146.0, -33.0, 1.1]]],
	"canopy": [Vector2(-140, -60), [["barrel", -143.5, -47.5, 0.4], ["barrel", -130.5, -66.0, 1.4]]],
	"crown": [Vector2(178, -214), [["barrel", 190.0, -207.0, 0.0], ["barrel", 161.5, -214.0, 0.8]]],
	"mire": [Vector2(-180, 140), [["barrel", -177.0, 149.5, 0.3], ["barrel", -191.5, 135.0, 1.0]]],
	"cinder": [Vector2(43, -198), [["barrel", 33.5, -201.5, 0.5], ["barrel", 46.0, -188.0, 1.2]]],
	"tenter": [Vector2(450, -34), [["temari", 458.0, -33.6, 0.0], ["pots", 446.8, -35.2, 0.5], ["lantern", 447.6, -36.0, 0.0]]],
}

## The goal on the green, south of the hearth: its line, half its width inside the posts, how high the bar is, where the ball
## is kicked from. It is shot at toward the south.
const GOAL := Vector2(3.0, 49.6)
const GOAL_HALF := 2.5
const GOAL_HIGH := 2.0
const SPOT := Vector2(3.0, 42.4)
const FIRST_TO := 3
const HEN_SPEED := 2.3    # units a second along her line: a hard shot at a corner beats her, a gentle one does not
const HEN_REACH := 0.52
const HEN_HIGH := 1.0     # a ball higher than this goes over her
const PRIZE := 80
const HEN := "Sandra, goalkeeper"
const RULES := ["Sandra looks at you, then at the ball, then at the space between her and the post. It is a small space. First to three.",
	"Sandra scratches a line in the dirt with one foot and stands on it. Her line. Kick the ball past her. Run at it: she eats walkers.",
	"Sandra has let in nowt since the back end of last year. She has not been told what the pay is. Nobody dares."]
const GOALS := ["In! Sandra studies the ground where it bounced. Grounds staff will be spoken to.", "Goal. Sandra lays an egg out of spite and boots the ball back.",
	"It's in the net. Sandra claims she were unsighted. She has an eye on each side."]
const SAVES := ["Saved. Sandra did not even stop chewing.", "Straight at the hen. She was, in fairness, the biggest thing there.", "Kept out by a hen. It goes in the book.", "Smothered. She'll be sat on that a while."]
const WIDES := ["Wide. A long way off, a cow says something.", "Past the post. Sandra watches it go with great calm."]
const WON := "Three! You have beaten a hen at football. Sandra shakes your hand with a foot and pays you %d garlic, all in small change."
const WON_AGAIN := "Three. You have beaten the hen again. There is no more money. There is only the hen."
const LOST := ["Three to Sandra. You have lost at football to poultry. Nobody saw. Everybody saw.", "Sandra wins. She does a lap of honour. It is a short lap and she stops to eat a worm."]
const STACK_LINES := ["That were stacked. Somebody had spent a morning on that.", "Down it all comes. You could walk off whistling.", "It were load-bearing, that one."]
const SKITTLE_PILE := 2
const SKITTLES := "All six down. The Proving Ground used to give a certificate for that."


class Thing:
	var kind := ""
	var k: Dictionary
	var home := Vector3.ZERO
	var turn := 0.0
	var pile := 0
	var pos := Vector3.ZERO     # its middle
	var v := Vector3.ZERO
	var rot := Basis.IDENTITY   # a ball's turn
	var axis := Vector3.UP      # a standing thing's long axis, and where it is falling to
	var fall_to := Vector3.UP
	var roll := 0.0
	var awake := false
	var broken := false
	var ground := false
	var wet := false
	var touch := false
	var trap := false           # it stops dead where it next comes down
	var still := 0.0
	var kicked := -9.0
	var about := Vector3.INF     # play_loose.gd _around
	var looked := -99.0
	var solids: Array = []
	var posts: Array = []
	var slope := Vector3.ZERO
	var slope_at := Vector3.INF

	## How far its middle is over what it lies on.
	func low() -> float:
		if k.h == 0.0:
			return k.r
		return absf(axis.y) * float(k.h) * 0.5 + sqrt(maxf(1.0 - axis.y * axis.y, 0.0)) * float(k.r)

	func stands() -> bool:
		return k.h > 0.0 and fall_to.y > 0.5

	func put_back() -> void:
		pos = home
		v = Vector3.ZERO
		axis = Vector3.UP
		fall_to = Vector3.UP
		roll = turn
		rot = Basis(Vector3.UP, turn)
		awake = false
		broken = false
		wet = false
		trap = false
		still = 0.0


var ow: Overworld
var ents: Array = []
## name -> Array of Thing, made the first time the cluster is live; and those that are live now.
var all := {}
var live := {}
var things: Array = []      # the live ones, whole and broken
var ball: Thing             # the goal's
var you := 0
var hen := 0
var hen_x := GOAL.x
var shots := 0              # goals and saves counted, for the robot
var t := 0.0

var _root: Node3D
var _mm := {}               # kind -> MultiMesh
var _node := {}             # kind -> what draws it
var _room := {}             # kind -> the box that all of it lies in, so that what is out of sight is not drawn
var _slot := {}             # Thing -> its place in its kind's
var _meshes := {}
var _bits: Array = []       # [place, speed, turn, its spin, seconds left, colour, size]
var _bit_mm: MultiMesh
var _look := 0
var _said := -99.0
var _noise := -9.0
var _last_hero := Vector3.INF
var _hen_node: Node3D
var _score: Label3D
var _goal_root: Node3D
var _posts: Array = []
var _back := -1.0           # seconds until the ball is thrown back
var _shot := false          # the ball is on its way: one goal, save or miss a kick
var _hen_hop := 0.0
var _idle := 0.0
var _line := 0
var _down := 0               # skittles
var bowled := 0              # foes knocked down, for the robot
var _pushed: Array = []      # [foe, its speed] while one is going back from a blow
var _dazed: Array = []
var _busy := false          # something was awake last frame


func _init(owner_world: Overworld) -> void:
	ow = owner_world


# ---------------------------------------------------------------- the save

static func store() -> Dictionary:
	if not (Run.data.get("loose") is Dictionary):
		Run.data["loose"] = {}
	return Run.data["loose"]


## What is found in a broken thing: now and then a little garlic, and no more than DAY_MOST a day.
func _find() -> void:
	if randf() > FIND:
		return
	var s := store()
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	if int(s.get("day", 0)) != day:
		s["day"] = day
		s["got"] = 0
	var n := mini(randi_range(1, 3), DAY_MOST - int(s.get("got", 0)))
	if n <= 0:
		return
	s["got"] = int(s.get("got", 0)) + n
	Run.data.gold = int(Run.data.gold) + n
	Sfx.ui("coin")
	_say("%s garlic in the bits." % ["One", "Two", "Three"][n - 1], 4.0)


# ---------------------------------------------------------------- once a frame

func frame(delta: float) -> void:
	t += delta
	_look -= 1
	if _look <= 0:
		_look = 12
		_near()
	if not _dazed.is_empty():
		_come_round()
	if live.is_empty():
		_pushed.clear()
		return
	if ow.hero_pos != _last_hero or _busy:
		_feel_hero()
		_last_hero = ow.hero_pos
	if live.has("green"):
		_play(delta)
	for a: Thing in things:
		if a.awake:
			_move(a, delta)
			if a.kind == "barrel" and not a.broken:
				_bowl(a)
	_meet()
	_stumble(delta)
	_busy = false
	for a: Thing in things:
		if a.awake:
			_busy = true
			_draw(a)
	if not _bits.is_empty():
		_fly_bits(delta)


## Brings clusters in and puts them back.
func _near() -> void:
	var h := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var changed := false
	for name: String in CLUSTERS:
		var d := h.distance_to(CLUSTERS[name][0])
		if d < LIVE and not live.has(name):
			_make(name)
			live[name] = all[name]
			changed = true
		elif d > GONE and live.has(name):
			for a: Thing in live[name]:
				a.put_back()
			live.erase(name)
			changed = true
			if name == "green":
				_strike_goal()
			elif name == "prove":
				_down = 0
	if changed:
		things.clear()
		for l: Array in live.values():
			things.append_array(l)
		_let_go()
		if not live.is_empty():
			_lay_out()
	var near := {}
	for a: Thing in things:
		if not near.has(a.kind) and h.distance_squared_to(Vector2(a.pos.x, a.pos.z)) < SHADE * SHADE:
			near[a.kind] = true
	for kind: String in _node:
		_node[kind].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near.has(kind) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## What is drawn is made anew when a cluster comes or goes, and the meshes of kinds that are no longer about are given up:
## kept, they weigh on every fight and every land the hero comes to afterwards.
func _let_go() -> void:
	if _root != null:
		_root.queue_free()
	_root = null
	_mm.clear()
	_node.clear()
	_room.clear()
	_slot.clear()
	_bit_mm = null
	if live.is_empty():
		_bits.clear()
	var kept := {}
	for a: Thing in things:
		kept[a.kind] = true
	for kind: String in _meshes.keys():
		if not kept.has(kind) and not (kind not in KINDS and live.has("green")):
			_meshes.erase(kind)


func _make(name: String) -> void:
	if name == "green":
		_pitch_goal()
	if all.has(name):
		return
	var l: Array = []
	for w: Array in CLUSTERS[name][1]:
		var a := Thing.new()
		a.kind = w[0]
		a.k = KINDS[w[0]]
		a.turn = w[3]
		a.pile = int(w[5]) if w.size() > 5 else 0
		a.home = Vector3(w[1], Land.walk_height(w[1], w[2]) + a.low() + (float(w[4]) if w.size() > 4 else 0.0), w[2])
		a.put_back()
		l.append(a)
	all[name] = l
	if name == "green":
		ball = l[0]


# ---------------------------------------------------------------- moving

## What may hold or stop a: the solids and the trees within NEAR of where it was when they were last looked up. The land's own
## tests go through nine chunks each time, which is too much for a dozen barrels.
func _around(a: Thing) -> void:
	if absf(a.pos.x - a.about.x) < NEAR * 0.7 and absf(a.pos.z - a.about.z) < NEAR * 0.7 and t - a.looked < 1.5:
		return
	a.about = a.pos
	a.looked = t
	a.solids = []
	a.posts = []
	var c: Vector2i = ow.terrain._chunk_of(a.pos)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var ch: Variant = ow._chunks.get(c + Vector2i(dx, dz))
			if ch == null:
				continue
			for s in ch.solids:
				if absf(a.pos.x - s[0]) <= s[9] + NEAR and absf(a.pos.z - s[1]) <= s[9] + NEAR:
					a.solids.append(s)
			for o in ch.obstacles:
				if absf(a.pos.x - o.x) <= o.z + 0.35 + NEAR and absf(a.pos.z - o.y) <= o.z + 0.35 + NEAR:
					a.posts.append(o)


func _solids(a: Thing, x: float, z: float) -> Array:
	var more: Array = ow.play.solids_near(x, z) if ow.play != null else solids_near(x, z)
	if ow.build != null:
		more.append_array(ow.build.solids_near(x, z))
	return a.solids + more if not more.is_empty() else a.solids


## The ground at (x, z) for a foot at `foot`: a bridge's deck only from above it. What floats goes under.
func _ground(x: float, z: float, foot: float) -> float:
	return maxf(Land.height(x, z), Land.WATER_Y) if _beneath(x, z, foot) else ow.walk_y(x, z)


func _beneath(x: float, z: float, foot: float) -> bool:
	return foot < 0.35 and Land.on_bridge(x, z)


## The height of what would hold a at (x, z) with its foot at `foot`.
func _floor(a: Thing, x: float, z: float, foot: float) -> float:
	var best := _ground(x, z, foot)
	for s: Array in _solids(a, x, z):
		var top := Solids.top_at(s, x, z)
		if top > best and top <= foot + CLIMB:
			best = top
	return best


## Whether something stops a from being at p: a wall, a trunk, the edge of the land, or a step it cannot roll up.
func _shut(a: Thing, p: Vector3, foot: float) -> bool:
	if not Land.in_bounds(p.x, p.z):
		return true
	if absf(Vector2(p.x, p.z).distance_to(Land.VILLAGE) - Land.WALL_R) < 2.0 and Land.wall_hit(p.x, p.z) and foot < Land.height(p.x, p.z) + Land.WALL_TOP:
		return true
	var ground := _ground(p.x, p.z, foot)
	if ground > foot + 0.3:
		return true
	for s: Array in _solids(a, p.x, p.z):
		if s[6] < foot + 0.6 and Solids.top_at(s, p.x, p.z) > foot + CLIMB:
			return true
	var high := foot - ground > 1.6
	for o: Vector3 in a.posts:
		if (not high or o.z >= 2.5) and Vector2(p.x - o.x, p.z - o.y).length() < o.z + 0.35:
			return true
	return false


## Which way out of what stands at q the thing at p is: from the shut side of a ring round it to the free one.
func _way_off(a: Thing, p: Vector3, q: Vector3, foot: float) -> Vector3:
	var out := Vector3.ZERO
	for i in 12:
		var d := Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0))
		out += d * (-1.0 if _shut(a, p + d * 0.3, foot) else 1.0)
	return out.normalized() if out.length() > 0.5 else (p - q).normalized()


func _move(a: Thing, dt: float) -> void:
	_around(a)
	var from := a.pos
	var r: float = a.k.r
	var foot := a.pos.y - a.low()
	a.touch = false
	if a.k.h > 0.0:
		_lean(a, dt)
	if not a.wet:
		a.v.y -= G * dt
	a.v = a.v.limit_length(MOST_SPEED)
	var n := clampi(ceili(a.v.length() * dt / PIECE), 1, 12)
	var part := dt / n
	for i in n:
		var q := a.pos + a.v * part
		var over := Vector3(q.x, 0, q.z)
		if (absf(a.v.x) + absf(a.v.z)) > 0.001 and _shut(a, over, foot) and not _shut(a, a.pos, foot):
			var off := _way_off(a, a.pos, q, foot)
			var into := a.v.dot(off)
			if into < 0.0:
				a.v -= off * into * (1.0 + float(a.k.e) * 0.9)
				if into < -2.0:
					_knock(a, -into)
				if into < -SMASH and a.k.frail:
					smash(a)
					return
			q = Vector3(a.pos.x, q.y, a.pos.z)
		a.pos = q
		foot = a.pos.y - a.low()
		var hold := _floor(a, a.pos.x, a.pos.z, maxf(foot, from.y - a.low()))
		var water: bool = hold <= Land.WATER_Y + 0.01 and (Land.is_water(a.pos.x, a.pos.z) or _beneath(a.pos.x, a.pos.z, foot))
		if water:
			_swim(a, part)
			continue
		a.wet = false
		if foot <= hold + (0.12 if a.ground and a.v.y <= 0.0 else 0.0):
			a.pos.y = hold + a.low()
			foot = hold
			if a.v.y < -1.6:
				_knock(a, -a.v.y * 0.7)
				if a.k.frail and a.v.y < -11.0:
					smash(a)
					return
				a.v.y *= -float(a.k.e)
				a.v.x *= 0.9
				a.v.z *= 0.9
				a.ground = false
			else:
				a.v.y = 0.0
				a.ground = true
			if a.trap:
				a.trap = false
				a.v.x = 0.0
				a.v.z = 0.0
				a.v.y *= 0.5
		else:
			a.ground = false
	if a.ground:
		_run_on(a, dt)
	_turn(a, a.pos - from, r)
	var went := (a.pos - from).length()
	a.still = a.still + dt if went < 0.1 * dt and not a.wet and (a.ground or a.touch) else 0.0


## On the ground: down the slope, and slower.
func _run_on(a: Thing, dt: float) -> void:
	var x := a.pos.x
	var z := a.pos.z
	var foot := a.pos.y - a.low()
	if absf(x - a.slope_at.x) + absf(z - a.slope_at.z) > 0.25:
		a.slope_at = a.pos
		a.slope = Vector3(_floor(a, x - 0.35, z, foot) - _floor(a, x + 0.35, z, foot), 0, _floor(a, x, z - 0.35, foot) - _floor(a, x, z + 0.35, foot)) / 0.7
	var down := a.slope
	var f: float = a.k.f
	if a.stands():
		f = 11.0
	elif down.length() < 1.2:  # not at the edge of a step
		a.v += down * G * 0.6 * dt
	var flat := Vector3(a.v.x, 0, a.v.z)
	if a.k.h > 0.0 and not a.stands():
		# A barrel rolls; it does not slide along its own length.
		var along := Vector3(a.axis.x, 0, a.axis.z).normalized()
		flat -= along * flat.dot(along) * minf(5.0 * dt, 1.0)
	flat = flat.move_toward(Vector3.ZERO, f * dt)
	flat *= 1.0 - minf(0.22 * dt, 1.0)
	a.v = Vector3(flat.x, a.v.y, flat.z)


## In the water: up to where it floats, bobbing, and away with the river.
func _swim(a: Thing, dt: float) -> void:
	var r: float = a.k.r
	var want := Land.WATER_Y + r * 0.25 + 0.05 * sin(t * 2.1 + a.home.x)
	if not a.wet and a.pos.y < Land.WATER_Y + r:
		a.wet = true
		if a.v.y < -2.0:
			burst(Vector3(a.pos.x, Land.WATER_Y + 0.1, a.pos.z), "splash", 9)
			_sound("step_dirt", -9.0, 0.6)
		a.v.y *= 0.3
	if not a.wet:
		return
	a.ground = false
	a.v.y += ((want - a.pos.y) * 34.0 - a.v.y * 5.0) * dt
	var pull := Vector3(sin(t * 0.4 + a.home.z), 0, cos(t * 0.33 + a.home.x)) * 0.12
	if Land.river_dist(a.pos.x, a.pos.z) < 9.0:
		pull += Vector3(Land.river_x(a.pos.z + 1.0) - Land.river_x(a.pos.z - 1.0), 0, 2.0).normalized() * DRIFT
	var flat := Vector3(a.v.x, 0, a.v.z).lerp(pull, minf(1.4 * dt, 1.0))
	a.v = Vector3(flat.x, a.v.y, flat.z)
	if a.stands():
		_topple(a, pull)


## A thing that stands, or has gone over: its long axis falls to where it was knocked, then swings across its way as it rolls.
func _lean(a: Thing, dt: float) -> void:
	if a.fall_to.y > 0.5:
		return
	var flat := Vector3(a.v.x, 0, a.v.z)
	if a.axis.y < 0.2 and a.ground and flat.length() > 1.2:
		var across := flat.normalized().cross(Vector3.UP)
		if across.dot(a.fall_to) < 0.0:
			across = -across
		a.fall_to = a.fall_to.slerp(across, minf(3.5 * dt, 1.0)).normalized()
	var ang := a.axis.angle_to(a.fall_to)
	if ang > 0.001:
		var axis := a.axis.cross(a.fall_to)
		if axis.length() > 0.0001:
			var foot := a.pos.y - a.low()
			a.axis = a.axis.rotated(axis.normalized(), minf(ang, 7.0 * dt)).normalized()
			if a.ground:
				a.pos.y = foot + a.low()


func _topple(a: Thing, dir: Vector3) -> void:
	if not a.stands() or a.kind == "pots":
		return
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() < 0.01:
		d = Vector3.RIGHT
	if a.pile == SKITTLE_PILE:
		_down += 1
		if _down == 6:
			_say(SKITTLES)
	# Across the way it is sent, so that it rolls there: a barrel nearly true, so that it can be aimed at somebody.
	var turned := PI * 0.5 + randf_range(-0.12, 0.12) if a.kind == "barrel" else 0.7 + randf() * 0.6
	a.fall_to = d.normalized().rotated(Vector3.UP, turned * (1.0 if randf() < 0.5 else -1.0))


func _turn(a: Thing, step: Vector3, r: float) -> void:
	step.y = 0.0
	if a.k.h > 0.0:
		if a.axis.y < 0.5:
			a.roll += step.dot(a.axis.cross(Vector3.UP).normalized()) / r
	elif step.length() > 0.0001:
		a.rot = (Basis(Vector3.UP.cross(step).normalized(), step.length() / r) * a.rot).orthonormalized()


## Every one that is awake against every other live one: pushed apart, the blow shared by weight.
func _meet() -> void:
	for i in things.size():
		var a: Thing = things[i]
		if not a.awake or a.broken:
			continue
		for j in things.size():
			var b: Thing = things[j]
			if i == j or b.broken or (b.awake and j < i):
				continue
			var d := b.pos - a.pos
			var reach: float = a.k.r + b.k.r
			if absf(d.x) > reach or absf(d.z) > reach or absf(d.y) > reach + 0.4:
				continue
			if a.k.h > 0.0 and b.k.h > 0.0 and a.stands() and b.stands():
				d.y = 0.0
			var gap := d.length()
			if gap >= reach:
				continue
			var n := d / gap if gap > 0.001 else Vector3(1, 0, 0)
			var ma: float = a.k.m
			var mb: float = b.k.m
			var hit := (a.v - b.v).dot(n)
			a.touch = true
			if hit > 0.0:
				if hit > 0.7 and not b.awake:
					wake(b)
				if hit > 1.5:
					_knock(b if b.k.m > a.k.m else a, hit)
				if b.awake:
					var e := minf(a.k.e, b.k.e)
					var blow := (1.0 + e) * hit / (1.0 / ma + 1.0 / mb)
					a.v -= n * blow / ma
					b.v += n * blow / mb
				else:
					a.v -= n * hit
				if hit > 1.5:
					_topple(b, n)
					_topple(a, -n)
				if hit > SMASH:
					var gone := false
					for c: Thing in [a, b]:
						if c.k.frail and (c == b or b.k.m > 0.45):
							smash(c)
							gone = true
					if gone and a.broken:
						break
			var off := reach - gap
			if b.awake:
				b.touch = true
				a.pos -= n * off * mb / (ma + mb)
				b.pos += n * off * ma / (ma + mb)
			else:
				a.pos -= n * off
	for a: Thing in things:
		if a.awake and a.still > SLEEP:
			a.awake = false
			a.v = Vector3.ZERO
			_draw(a)


## A barrel at speed takes a land foe's legs: it is knocked along the barrel's way and stands dazed (Tune.BOWL). One barrel
## can take several. Not a quest's foe, and nobody before the first fight is done.
func _bowl(a: Thing) -> void:
	var flat := Vector3(a.v.x, 0, a.v.z)
	if flat.length() < float(Tune.BOWL.speed) or ow.duel != null or not Run.data.tutorial_done:
		return
	for e: Dictionary in ow.ents:
		if e.type != "foe" or not is_instance_valid(e.node) or ow._t < float(e.get("bowled_at", -99.0)) + float(Tune.BOWL.again):
			continue
		var d := Vector3(e.pos.x - a.pos.x, 0, e.pos.z - a.pos.z)
		# With the hero close behind it the blow counts from further off: the fight begins by itself at 2.5, before the barrel is there.
		var reach := float(a.k.r) + 0.65
		if Vector2(e.pos.x - ow.hero_pos.x, e.pos.z - ow.hero_pos.z).length() < 3.6 and d.normalized().dot(flat.normalized()) > 0.85:
			reach = 2.6
		if d.length() > reach or absf(a.pos.y - e.pos.y) > 1.7 or d.dot(flat) < 0.0:
			continue
		e.bowled_at = ow._t
		e.reel = ow._t + float(Tune.BOWL.reel)
		e.rest = maxf(float(e.get("rest", 0.0)), e.reel)
		e.erase("draw")
		_pushed.append([e, flat.normalized() * minf(flat.length(), float(Tune.BOWL.push))])
		bowled += 1
		(e.node as FighterVisual).set_walk(0.0)
		(e.node as FighterVisual).play(&"broken")  # doubled up until it has its breath back (_come_round)
		_dazed.append(e)
		burst(a.pos, "pots", 6, flat * 0.4)
		_knock(a, 9.0)
		_sound("hit", -3.0, 0.8)
		a.v = Vector3(a.v.x * 0.6, maxf(a.v.y, 2.4), a.v.z * 0.6)
		if ow.shots != null:
			ow.shots._say(e.pos + Vector3(0, 2.4, 0), "BOWLED OVER", LAMP)
			# When it has its breath back it wants a word.
			ow.shots.provoke(e, float(Tune.BOWL.reel) + 5.0)


## Those a barrel has hit go back some steps, over the land's own ground: never into a wall, water or a camp.
func _stumble(dt: float) -> void:
	for p: Array in _pushed.duplicate():
		var e: Dictionary = p[0]
		var next: Vector3 = e.pos + p[1] * dt
		if not is_instance_valid(e.node) or ow.terrain._blocked(next) or Land.is_water(next.x, next.z) or ow.clan != null and ow.clan.home(next):
			_pushed.erase(p)
			continue
		next.y = Land.walk_height(next.x, next.z)
		e.pos = next
		e.node.position = next
		p[1] = (p[1] as Vector3).move_toward(Vector3.ZERO, 16.0 * dt)
		if p[1] == Vector3.ZERO:
			_pushed.erase(p)


func _come_round() -> void:
	for e: Dictionary in _dazed.duplicate():
		if not is_instance_valid(e.node) or ow._t >= float(e.get("reel", 0.0)):
			_dazed.erase(e)
			if is_instance_valid(e.node):
				(e.node as FighterVisual).play(&"idle")


func wake(a: Thing) -> void:
	if a.broken:
		return
	a.still = 0.0
	if a.awake:
		return
	a.awake = true
	a.ground = false
	if a.pile == 0:
		return
	var high := false
	for b: Thing in things:
		if b.pile == a.pile and b != a and not b.awake and not b.broken and b.pos.distance_to(b.home) < 0.05 and b.k.h == 0.0:
			b.awake = true
			b.still = 0.0
			b.ground = false
			b.v += Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
			high = true
	if high and a.kind == "straw":
		_say(STACK_LINES[randi() % STACK_LINES.size()], 25.0)


# ---------------------------------------------------------------- the hero

func _feel_hero() -> void:
	var h := ow.hero_pos
	var m := ow.mover
	var dash: bool = m.dashing() or m._dash_age < m.DASH_TIME + 0.05
	var way: Vector3 = m._dash_dir * DASH_KICK if dash else Vector3(m._vel.x, 0, m._vel.y)
	# From where the hero was a frame ago: a dash on a slow machine is one step.
	var was := Vector2(_last_hero.x, _last_hero.z)
	var now := Vector2(h.x, h.z)
	if _last_hero == Vector3.INF or was.distance_to(now) > 6.0:
		was = now
	for a: Thing in things:
		if a.broken:
			continue
		if absf(a.pos.x - h.x) > 7.0 or absf(a.pos.z - h.z) > 7.0:
			continue
		var by := now if was == now else Geometry2D.get_closest_point_to_segment(Vector2(a.pos.x, a.pos.z), was, now)
		var d := Vector3(a.pos.x - by.x, 0, a.pos.z - by.y)
		var reach: float = a.k.r + BODY
		if absf(d.x) > reach or absf(d.z) > reach or d.length() >= reach or a.pos.y - a.low() > h.y + 1.7 or a.pos.y + a.low() < h.y + 0.08:
			continue
		_hero_hits(a, d, reach, way, dash)


func _hero_hits(a: Thing, d: Vector3, reach: float, way: Vector3, dash: bool) -> void:
	var pace := way.length()
	var n := d.normalized() if d.length() > 0.02 else (way.normalized() if pace > 0.1 else Vector3.BACK)
	if dash and a.k.frail:
		smash(a, way)
		return
	if a.trap:
		return
	var toward := way.dot(n)
	if toward > 0.3:
		var dir := (n * 0.55 + way / pace * 0.45).normalized()
		var hard := pace >= KICK_FROM
		var want := (DASH_KICK if dash else pace * (KICK if hard else NUDGE)) * (float(a.k.kick) if hard or a.stands() else 1.0)
		if a.stands() and not hard:
			want = pace * 0.8
		wake(a)
		var has := a.v.dot(dir)
		if has < want:
			a.v += dir * (want - has)
			if hard and t - a.kicked > 0.25:
				a.v.y = maxf(a.v.y, float(a.k.lift) * (6.0 if dash else clampf((pace - 5.0) * 0.62, 0.0, 4.6)))
				a.kicked = t
				_knock(a, want)
				_topple(a, dir)
			elif not hard and t - a.kicked > 0.5:
				a.kicked = t
				_knock(a, 2.0)
	elif a.awake and a.v.dot(n) < 0.0:
		a.v -= n * a.v.dot(n) * 1.3  # it runs against the hero's shins
	# Never inside the hero, if there is anywhere else to be.
	var to := a.pos + n * (reach - d.length())
	_around(a)
	if not _shut(a, to, a.pos.y - a.low()):
		wake(a)
		a.pos = to


func landed(at: Vector3, fell: float, _speed: float) -> void:
	for a: Thing in things.duplicate():
		if a.broken:
			continue
		var d := Vector3(a.pos.x - at.x, 0, a.pos.z - at.z)
		if d.length() > HOP_REACH or absf(a.pos.y - a.low() - at.y) > 1.6:
			continue
		if d.length() < float(a.k.r) + 0.55 and fell > HEAVY and a.k.frail:
			smash(a)
			continue
		if fell < 0.7 or a.kind == "pots" and fell < HEAVY:
			continue
		var near := 1.0 - d.length() / (HOP_REACH + 1.0)
		wake(a)
		a.v.y = maxf(a.v.y, clampf(1.6 + fell * 0.9, 0.0, 9.0) * near / maxf(sqrt(a.k.m), 0.7))
		if d.length() > 0.05:
			a.v += d.normalized() * near * (1.0 + minf(fell, 6.0) * 0.4)
		if fell > HEAVY:
			_topple(a, d)
		_knock(a, 2.5)


## An arrow or a blast. A blast (power over 1.5) reaches further and takes all it reaches.
func struck(at: Vector3, dir: Vector3, power := 1.0) -> bool:
	var took := false
	var wide := 0.3 + maxf(power - 1.0, 0.0) * 1.2
	for a: Thing in things.duplicate():
		if a.broken or a.pos.distance_to(at) > float(a.k.r) + float(a.k.h) * 0.2 + wide:
			continue
		took = true
		if a.k.frail:
			smash(a, dir * 4.0)
		else:
			wake(a)
			var d := Vector3(dir.x, 0, dir.z)
			if power > 1.5 or d.length() < 0.1:
				d = Vector3(a.pos.x - at.x, 0, a.pos.z - at.z)
			a.v += d.normalized() * 7.0 * power / maxf(sqrt(a.k.m), 0.7) + Vector3.UP * 2.6 * power
			a.kicked = t
			_topple(a, d)
			_knock(a, 6.0)
		if power <= 1.5:
			return true
	return took


func smash(a: Thing, way := Vector3.ZERO) -> void:
	if a.broken:
		return
	a.broken = true
	a.awake = false
	burst(a.pos, a.kind, 22 if a.kind == "pots" else 13, way)
	if ow.sfx != null:
		match a.kind:
			"pots":
				ow.sfx.play("break", -8.0, 0.1, 1.35)
				ow.sfx.play("step_wood", -6.0, 0.1, 0.8)
			"lantern":
				ow.sfx.play("whoosh", -12.0, 0.1, 1.5)
				ow.sfx.play("step_wood", -10.0, 0.1, 1.7)
			_:
				ow.sfx.play("hit", -14.0, 0.1, 1.2)
	_lay_out()
	_find()


## A knock heard: louder the harder, never two at once.
func _knock(a: Thing, hard: float) -> void:
	_sound(a.k.sound, clampf(-20.0 + hard * 1.3, -18.0, -5.0), a.k.pitch)


func _sound(name: String, db: float, pitch := 1.0) -> void:
	if ow.sfx == null or t - _noise < 0.07:
		return
	_noise = t
	ow.sfx.play(name, db, 0.08, pitch)


func _say(words: String, gap := 0.0) -> void:
	if t - _said < gap:
		return
	_said = t
	Run.captions.append(words)


# ---------------------------------------------------------------- the goal, and Sandra

## The posts stop a body and a ball.
func solids_near(x: float, z: float) -> Array:
	if _posts.is_empty() or absf(x - GOAL.x) > 5.0 or absf(z - GOAL.y) > 2.0:
		return []
	return _posts.filter(func(s: Array) -> bool: return absf(x - s[0]) <= s[9] and absf(z - s[1]) <= s[9])


func _play(dt: float) -> void:
	var g := _goal_root.position.y
	var p := ball.pos
	var from := p
	if ball.awake and _back < 0.0:
		if not _shot and ball.v.z > 2.0 and p.z < GOAL.y - 0.4 and t - ball.kicked < 0.4:
			_shot = true
	# She keeps between the ball and the goal, and walks up and down when there is nothing on.
	var want := GOAL.x + sin(t * 0.7) * 1.1
	if ball.awake and p.z < GOAL.y and p.z > GOAL.y - 14.0:
		want = clampf(p.x, GOAL.x - GOAL_HALF + 0.45, GOAL.x + GOAL_HALF - 0.45)
	var x0 := hen_x
	hen_x = move_toward(hen_x, want, (HEN_SPEED if ball.awake else 0.8) * dt)
	_hen_hop = maxf(_hen_hop - dt, 0.0)
	var busy := absf(hen_x - x0) / maxf(dt, 0.001)
	_hen_node.position = Vector3(hen_x - GOAL.x, absf(sin(t * 13.0)) * 0.07 * minf(busy, 1.0) + sin(_hen_hop / 0.5 * PI) * 0.55, -0.35)
	_hen_node.rotation = Vector3(0.05 * sin(t * 2.0), 0.35 * signf(hen_x - x0) * minf(busy, 1.0), 0.09 * sin(t * 13.0) * minf(busy, 1.0))
	ents[0].pos = Vector3(hen_x, g, GOAL.y - 0.35)
	if _back >= 0.0:
		_back -= dt
		if _back < 0.0:
			_throw_back()
		return
	if not ball.awake or ball.wet:
		# Left somewhere it cannot be shot from: she fetches it.
		var out := absf(p.x - SPOT.x) > 7.0 or p.z > GOAL.y - 0.6 or p.z < SPOT.y - 5.0 or ball.wet
		_idle = _idle + dt if out else 0.0
		_shot = false
		if _idle > 5.0:
			_idle = 0.0
			_throw_back()
		return
	# Where it will be at the end of this frame, and how near it comes to her on the way.
	p += ball.v * dt
	var low := p.y - g
	var her := Vector2(hen_x, GOAL.y - 0.35)
	var close := Geometry2D.get_closest_point_to_segment(her, Vector2(from.x, from.z), Vector2(p.x, p.z))
	if from.z < GOAL.y - 0.1 and close.distance_to(her) < HEN_REACH + float(ball.k.r) * 0.6 and low < HEN_HIGH and ball.v.z > 0.0:
		var hard := ball.v.z
		ball.v = Vector3((close.x - hen_x) * 4.0, 2.4, -hard * 0.45)
		_hen_hop = 0.5
		_knock(ball, 5.0)
		if _shot:
			_count(false)
	elif from.z < GOAL.y and p.z >= GOAL.y and absf(p.x - GOAL.x) < GOAL_HALF and low < GOAL_HIGH + 0.2:
		ball.v = Vector3(ball.v.x * 0.2, minf(ball.v.y, 1.0), 1.6)
		_count(true)
	elif _shot and from.z < GOAL.y and p.z >= GOAL.y:
		_shot = false
		_say(WIDES[randi() % WIDES.size()])
		_back = 1.6
	if p.z > GOAL.y + 0.7 and absf(p.x - GOAL.x) < GOAL_HALF + 0.3 and low < GOAL_HIGH:
		ball.v.z = minf(ball.v.z, 0.0)  # the net


func _count(goal: bool) -> void:
	_shot = false
	shots += 1
	_back = 1.7 if goal else 1.3
	if goal:
		you += 1
		burst(ball.pos + Vector3.UP * 0.4, "lantern", 8)
		Sfx.ui("coin")
	else:
		hen += 1
	var s := store()
	if you >= FIRST_TO:
		if int(s.get("won", 0)) == 0:
			Run.data.gold = int(Run.data.gold) + PRIZE
			Run.train("agility", 200)
			_say(WON % PRIZE)
			Sfx.ui("quest")
		else:
			_say(WON_AGAIN)
		s["won"] = int(s.get("won", 0)) + 1
		Run.save()
	elif hen >= FIRST_TO:
		s["lost"] = int(s.get("lost", 0)) + 1
		_say(LOST[randi() % LOST.size()])
		Run.save()
	else:
		var l: Array = GOALS if goal else SAVES
		_line += 1
		_say(l[_line % l.size()] + "  (You %d, hen %d.)" % [you, hen])
	_chalk()
	if you >= FIRST_TO or hen >= FIRST_TO:
		you = 0
		hen = 0


## Up in the air from her end and dead on the spot.
func _throw_back() -> void:
	ball.pos = Vector3(hen_x, _goal_root.position.y + 1.2, GOAL.y - 0.5)
	ball.awake = true
	ball.wet = false
	ball.ground = false
	ball.still = 0.0
	ball.trap = true
	var time := 0.85
	ball.v = Vector3((SPOT.x - ball.pos.x) / time, G * time * 0.5 - 0.9 / time, (SPOT.y - ball.pos.z) / time)
	_hen_hop = 0.5
	_shot = false
	_chalk()


func _talk() -> void:
	you = 0
	hen = 0
	_chalk()
	_say(RULES[_line % RULES.size()])
	_line += 1


func _chalk() -> void:
	_score.text = "YOU  %d : %d  HEN" % [you, hen]


func _pitch_goal() -> void:
	if _goal_root != null:
		return
	you = 0
	hen = 0
	_back = -1.0
	_shot = false
	var y := Land.walk_height(GOAL.x, GOAL.y)
	_goal_root = Node3D.new()
	_goal_root.position = Vector3(GOAL.x, y, GOAL.y)
	ow.add_child(_goal_root)
	_posts = []
	for s in [-1.0, 1.0]:
		_posts.append(Solids.box(GOAL.x + s * (GOAL_HALF + 0.35), GOAL.y, 0.0, 0.14, 0.14, -INF, y + GOAL_HIGH))
	_inked(_mesh("goal"), _goal_root)
	_hen_node = Node3D.new()
	_goal_root.add_child(_hen_node)
	_inked(_mesh("hen"), _hen_node)
	_score = Label3D.new()
	_score.font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	_score.font_size = 30
	_score.pixel_size = 0.0062
	_score.outline_size = 0
	_score.modulate = Toff.INK
	_score.shaded = false
	_score.double_sided = false
	_score.position = Vector3(0, GOAL_HIGH + 0.42, -0.11)
	_score.rotation.y = PI
	_goal_root.add_child(_score)
	_chalk()
	ents = [{"id": "loose_hen", "type": "spot", "verb": "TALK", "pos": _goal_root.position, "label": HEN, "height": 1.7, "node": _hen_node, "use": _talk}]


func _strike_goal() -> void:
	if _goal_root != null:
		_goal_root.queue_free()
	_goal_root = null
	_posts = []
	ents = []


# ---------------------------------------------------------------- drawing

func _inked(mesh: Mesh, on: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Kit.baked_mat()
	mi.material_overlay = _ink()
	on.add_child(mi)
	return mi


static func _ink() -> Material:
	return Mats.shaded("celhull", {"width": 0.022, "far_k": 3.0}, "look|hull|loose")


## One MultiMesh a kind, on a node that follows the first live cluster so that the numbers in it stay small.
func _lay_out() -> void:
	if _root == null:
		_root = Node3D.new()
		ow.add_child(_root)
	_root.position = Vector3(roundf(ow.hero_pos.x), 0, roundf(ow.hero_pos.z)) if live.size() > 0 else Vector3.ZERO
	_slot.clear()
	var by := {}
	for a: Thing in things:
		if not a.broken:
			if not by.has(a.kind):
				by[a.kind] = []
			_slot[a] = by[a.kind].size()
			by[a.kind].append(a)
	for kind: String in KINDS:
		var l: Array = by.get(kind, [])
		if l.is_empty():
			if _mm.has(kind):
				(_mm[kind] as MultiMesh).visible_instance_count = 0
			continue
		if not _mm.has(kind):
			_mm[kind] = _multi(_mesh(kind), false)
			_node[kind] = _root.get_child(-1)
		_room.erase(kind)
		var mm: MultiMesh = _mm[kind]
		if mm.instance_count < l.size():
			mm.instance_count = l.size() + 4
		mm.visible_instance_count = l.size()
		for a: Thing in l:
			_draw(a)


func _multi(mesh: Mesh, tinted: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = tinted
	mm.mesh = mesh
	mm.custom_aabb = AABB(Vector3(-90, -40, -90), Vector3(180, 90, 180))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Kit.baked_mat()
	mi.material_overlay = _ink()
	_root.add_child(mi)
	return mm


func _draw(a: Thing) -> void:
	if a.broken or not _slot.has(a):
		return
	var b := a.rot
	if a.k.h > 0.0:
		b = Basis(a.axis, a.roll) * (Basis(Quaternion(Vector3.UP, a.axis)) if a.axis.y < 0.9999 else Basis.IDENTITY)
	var p: Vector3 = a.pos - _root.position
	(_mm[a.kind] as MultiMesh).set_instance_transform(_slot[a], Transform3D(b, p))
	var was: AABB = _room.get(a.kind, AABB(p, Vector3.ZERO))
	if not _room.has(a.kind) or not was.has_point(p):
		# Grown a stride past it, so that one rolling along does not ask for a new box each frame.
		_room[a.kind] = was.merge(AABB(p - Vector3.ONE, Vector3.ONE * 2.0))
		(_mm[a.kind] as MultiMesh).custom_aabb = (_room[a.kind] as AABB).grow(1.5)


## Bits of what broke, or drops of water: they fly, fall, lie a moment and shrink away.
func burst(at: Vector3, what: String, n: int, way := Vector3.ZERO) -> void:
	var cols: Array = BITS.get(what, BITS.pots)
	for i in n:
		if _bits.size() >= SHARDS:
			_bits.pop_front()
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		_bits.append([at + out * 0.15 + Vector3.UP * randf_range(-0.2, 0.2), out * randf_range(1.0, 3.4) + way.limit_length(9.0) * randf_range(0.15, 0.5) + Vector3.UP * randf_range(2.0, 5.5),
			Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0)), Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(4.0, 14.0),
			(0.7 if what == "splash" else SHARD_LIFE) * randf_range(0.7, 1.0), cols[i % cols.size()], randf_range(0.8, 1.7), Land.walk_height(at.x, at.z)])


func _fly_bits(dt: float) -> void:
	if _bit_mm == null:
		var o := Toff._new()
		Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)), 0.17, 0.045, 0.13, Color.WHITE, 0.55)
		_bit_mm = _multi(_done(o), true)
		_bit_mm.instance_count = SHARDS
	var keep: Array = []
	for b: Array in _bits:
		b[4] -= dt
		if b[4] <= 0.0:
			continue
		var y: float = b[7] + 0.04
		if (b[0] as Vector3).y > y or b[1].y > 0.0:
			b[1] += Vector3.DOWN * 18.0 * dt
			b[0] += b[1] * dt
			b[2] = Basis((b[3] as Vector3).normalized(), (b[3] as Vector3).length() * dt) * b[2]
			if b[0].y <= y:
				b[0].y = y
				b[1] = Vector3(b[1].x * 0.35, -b[1].y * 0.3 if b[1].y < -2.0 else 0.0, b[1].z * 0.35)
		keep.append(b)
	_bits = keep
	_bit_mm.visible_instance_count = _bits.size()
	for i in _bits.size():
		var b: Array = _bits[i]
		_bit_mm.set_instance_transform(i, Transform3D((b[2] as Basis).orthonormalized().scaled(Vector3.ONE * float(b[6]) * minf(b[4] * 2.5, 1.0)), b[0] - _root.position))
		_bit_mm.set_instance_color(i, b[5])


# ---------------------------------------------------------------- the shapes, each about its own middle

static func _done(o: Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o[0]
	arr[Mesh.ARRAY_NORMAL] = o[1]
	arr[Mesh.ARRAY_COLOR] = o[2]
	arr[Mesh.ARRAY_CUSTOM0] = (o[3] as PackedVector3Array).to_byte_array().to_float32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


## A round thing: a ball of `at`'s frame, smooth, each patch (or each half of it, `fine`) the colour `col` gives for its direction.
static func _orb(o: Array, at: Transform3D, segs: int, rings: int, col: Callable, fine := false) -> void:
	var dir := func(i: int, j: int) -> Vector3:
		var a := PI * i / rings
		return Vector3(sin(a) * cos(TAU * j / segs), cos(a), sin(a) * sin(TAU * j / segs))
	var turn := at.basis.inverse().transposed()
	for i in rings:
		for j in segs:
			var q: Array = [dir.call(i, j), dir.call(i, j + 1), dir.call(i + 1, j + 1), dir.call(i + 1, j)]
			var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]).normalized()
			for f: Array in [[0, 2, 1], [0, 3, 2]]:
				var u: Vector3 = q[f[0]]
				var w: Vector3 = q[f[1]]
				var x: Vector3 = q[f[2]]
				if u.is_equal_approx(w) or w.is_equal_approx(x) or u.is_equal_approx(x):
					continue
				var c: Color = col.call((u + w + x).normalized() if fine else mid)
				for p: Vector3 in [u, w, x]:
					var n := (turn * p).normalized()
					o[0].append(at * p)
					o[1].append(n)
					o[2].append(c)
					o[3].append(n)


static func _egg(at: Vector3, size: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), at)


static func _plain(c: Color) -> Callable:
	return func(_d: Vector3) -> Color: return c


## Rings [radius, height], a colour by band and by side: staves.
static func _turned(o: Array, at: Vector3, prof: Array, segs: int, col: Callable) -> void:
	var mid := at + Vector3.UP * (float(prof[0][1]) + float(prof[-1][1])) * 0.5
	for i in prof.size() - 1:
		for j in segs:
			var u := Vector3(cos(TAU * j / segs), 0, sin(TAU * j / segs))
			var w := Vector3(cos(TAU * (j + 1) / segs), 0, sin(TAU * (j + 1) / segs))
			var r0: float = prof[i][0]
			var r1: float = prof[i + 1][0]
			var y0 := Vector3.UP * float(prof[i][1])
			var y1 := Vector3.UP * float(prof[i + 1][1])
			var n := (u + w) * (y1.y - y0.y) + Vector3.UP * (r0 - r1) * 2.0
			var c: Color = col.call(i, j)
			if r0 > 0.0:
				Toff._tri(o, at + u * r0 + y0, at + w * r0 + y0, at + w * r1 + y1, n, c, mid)
			if r1 > 0.0:
				Toff._tri(o, at + u * r0 + y0, at + w * r1 + y1, at + u * r1 + y1, n, c, mid)


func _mesh(kind: String) -> Mesh:
	if not _meshes.has(kind):
		var o := Toff._new()
		call("_shape_" + kind, o)
		_meshes[kind] = _done(o)
	return _meshes[kind]


## Bound once round with red cord and twice over with brown, the straw lying round it.
func _shape_straw(o: Array) -> void:
	_orb(o, Transform3D(Basis.from_scale(Vector3.ONE * 0.52), Vector3.ZERO), 28, 15, func(d: Vector3) -> Color:
		if absf(d.y) < 0.05:
			return Toff.RED
		var j := int(fposmod(atan2(d.z, d.x) / TAU, 1.0) * 28.0)
		if j % 7 == 0:
			return Color("#7A5A2C")
		return STRAW.lerp(STRAW_DARK, [0.0, 0.32, 0.1, 0.42, 0.18][(j * 3 + int(acos(d.y) / PI * 15.0) * 2) % 5]))


## Thread wound in eight petals from pole to pole, a belt round the middle.
func _shape_temari(o: Array) -> void:
	_orb(o, Transform3D(Basis.from_scale(Vector3.ONE * 0.3), Vector3.ZERO), 24, 16, func(d: Vector3) -> Color:
		var up := absf(d.y)
		if up < 0.12:
			return Toff.BRASS
		var a := absf(fposmod(atan2(d.z, d.x) / TAU * 8.0, 1.0) - 0.5) * 2.0
		if up > 0.94:
			return Toff.BRASS
		var petal := a - (1.0 - up)
		return Toff.RED if petal > 0.25 else Toff.PAPER if petal > -0.12 else Toff.INDIGO, true)


func _shape_turnip(o: Array) -> void:
	_orb(o, _egg(Vector3.ZERO, Vector3(0.29, 0.25, 0.29)), 14, 10, func(d: Vector3) -> Color: return MAUVE if d.y > 0.12 else Toff.PAPER)
	_turned(o, Vector3(0, -0.36, 0), [[0.0, 0.0], [0.06, 0.16]], 6, func(_i: int, _j: int) -> Color: return Toff.PAPER)
	for k in 4:
		var a := TAU * k / 4.0
		var lean := Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.55)
		_orb(o, Transform3D(lean * Basis.from_scale(Vector3(0.035, 0.17, 0.075)), Vector3(0, 0.22, 0) + lean.y * 0.14), 6, 5, _plain(LEAF if k % 2 else LEAF.lightened(0.18)))


func _shape_barrel(o: Array) -> void:
	_turned(o, Vector3(0, -0.46, 0), [[0.0, 0.0], [0.29, 0.0], [0.33, 0.12], [0.35, 0.13], [0.365, 0.21], [0.35, 0.22], [0.38, 0.46], [0.35, 0.7], [0.365, 0.71], [0.35, 0.79], [0.33, 0.8], [0.29, 0.92], [0.24, 0.92], [0.24, 0.86], [0.0, 0.86]], 12,
		func(i: int, j: int) -> Color:
			if i in [3, 8]:
				return Toff.BRASS.darkened(0.12)
			if i in [0, 11, 12, 13]:
				return Color("#6A4A2A")
			return WOOD if j % 2 else WOOD_LIT)
	# The maker's mark, in paint.
	Toff._box(o, Vector3(0, -0.1, 0.365), Vector3(0.18, 0.2, 0.05), Toff.RED)


func _shape_bucket(o: Array) -> void:
	_turned(o, Vector3(0, -0.25, 0), [[0.0, 0.0], [0.19, 0.0], [0.205, 0.08], [0.225, 0.085], [0.235, 0.14], [0.22, 0.145], [0.25, 0.33], [0.27, 0.335], [0.275, 0.39], [0.26, 0.395], [0.265, 0.44], [0.225, 0.44], [0.17, 0.08], [0.0, 0.08]], 10,
		func(i: int, j: int) -> Color:
			if i in [3, 7]:
				return Toff.BRASS
			if i >= 10:
				return Color("#5B4026")
			return WOOD_LIT if j % 2 else WOOD_LIT.lightened(0.12))
	for s in [-1.0, 1.0]:
		Toff._box(o, Vector3(0.25 * s, 0.1, 0), Vector3(0.05, 0.18, 0.09), WOOD)
	Toff._box(o, Vector3(0, 0.235, 0), Vector3(0.54, 0.04, 0.06), WOOD)


func _shape_pots(o: Array) -> void:
	var b := -0.36
	Toff._box(o, Vector3(0, b, 0), Vector3(0.78, 0.05, 0.78), WOOD)
	for s in [-1.0, 1.0]:
		for h in [0.06, 0.24]:
			Toff._box(o, Vector3(0, b + h, 0.37 * s), Vector3(0.8, 0.13, 0.05), WOOD_LIT)
			Toff._box(o, Vector3(0.37 * s, b + h, 0), Vector3(0.05, 0.13, 0.7), WOOD_LIT)
		for q in [-1.0, 1.0]:
			Toff._box(o, Vector3(0.37 * s, b, 0.37 * q), Vector3(0.1, 0.42, 0.1), WOOD)
	Toff._box(o, Vector3(0, b + 0.05, 0), Vector3(0.68, 0.2, 0.68), STRAW)
	var cols := [CLAY, Toff.INDIGO.lightened(0.12), CLAY.lightened(0.12), CLAY]
	for k in 4:
		var c: Color = cols[k]
		var at := Vector3(-0.17 if k % 2 else 0.17, b + 0.2, -0.17 if k < 2 else 0.17)
		_turned(o, at, [[0.09, 0.0], [0.15, 0.12], [0.155, 0.24], [0.1, 0.36], [0.085, 0.38], [0.12, 0.44], [0.08, 0.44], [0.0, 0.36]], 9, func(i: int, _j: int) -> Color: return Toff.INK if i == 6 else Toff.PAPER if i == 2 and k % 2 == 0 else c)


func _shape_lantern(o: Array) -> void:
	var prof: Array = [[0.0, 0.0], [0.17, 0.0], [0.17, 0.06]]
	for i in 11:
		var u := (i + 0.5) / 11.0
		prof.append([0.17 + 0.15 * sin(u * PI) - (0.016 if i % 2 else 0.0), 0.07 + 0.54 * u])
	prof.append_array([[0.17, 0.63], [0.17, 0.7], [0.0, 0.7]])
	_turned(o, Vector3(0, -0.37, 0), prof, 12, func(i: int, j: int) -> Color:
		if i < 3 or i > 12:
			return Toff.INK
		if i in [3, 4, 11, 12]:
			return Toff.RED
		return LAMP if i % 2 else Toff.PAPER)
	Toff._bar(o, Vector3(-0.08, 0.32, 0), Vector3(0, 0.42, 0), 0.025, Toff.BRASS)
	Toff._bar(o, Vector3(0.08, 0.32, 0), Vector3(0, 0.42, 0), 0.025, Toff.BRASS)


## Two posts and a bar over them like a small shrine gate, a strip of indigo cloth, a slate for the score, a net behind.
func _shape_goal(o: Array) -> void:
	var w := GOAL_HALF + 0.35
	for s in [-1.0, 1.0]:
		Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(w * s, 0, 0)), 0.2, GOAL_HIGH + 0.1, 0.2, Toff.RED, 0.85)
		Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(w * s, 0, 0)), 0.32, 0.22, 0.32, Toff.INK, 0.85)
		Toff._bar(o, Vector3(w * s, GOAL_HIGH - 0.1, 0.05), Vector3(w * s, 0.05, 1.25), 0.07, WOOD)
	Toff._box(o, Vector3(0, GOAL_HIGH, 0), Vector3(w * 2.0 + 0.5, 0.16, 0.18), Toff.RED)
	Toff._box(o, Vector3(0, GOAL_HIGH + 0.2, 0), Vector3(w * 2.0 + 0.8, 0.12, 0.26), Toff.INDIGO)
	for s in [-1.0, 1.0]:
		Toff._bar(o, Vector3((w + 0.36) * s, GOAL_HIGH + 0.26, 0), Vector3((w + 0.72) * s, GOAL_HIGH + 0.42, 0), 0.13, Toff.INDIGO)
	Toff._box(o, Vector3(0, GOAL_HIGH + 0.18, -0.06), Vector3(1.75, 0.5, 0.08), Toff.INK)
	Toff._box(o, Vector3(0, GOAL_HIGH + 0.23, -0.075), Vector3(1.62, 0.4, 0.06), Toff.PAPER)
	# The net: cords down the slope and across it.
	for k in 11:
		var x := lerpf(-w, w, k / 10.0)
		Toff._bar(o, Vector3(x, GOAL_HIGH, 0.08), Vector3(x, 0.02, 1.25), 0.028, Toff.PAPER)
	for k in 6:
		var u := (k + 0.6) / 6.0
		var y := lerpf(GOAL_HIGH, 0.03, u)
		var z := lerpf(0.08, 1.25, u)
		Toff._bar(o, Vector3(-w, y, z), Vector3(w, y, z), 0.028, Toff.PAPER)


## Sandra. She looks along -z, out at the pitch: breast, wings, a fan of a tail, a comb, and a flat cap over it.
func _shape_hen(o: Array) -> void:
	var white := Toff.PAPER
	var brown := Color("#A9643A")
	_orb(o, _egg(Vector3(0, 0.55, 0.02), Vector3(0.36, 0.33, 0.45), Vector3(0.18, 0, 0)), 16, 11, func(d: Vector3) -> Color:
		return white if d.z < -0.35 or d.y < -0.45 else brown)
	for s in [-1.0, 1.0]:
		_orb(o, _egg(Vector3(0.34 * s, 0.57, 0.06), Vector3(0.09, 0.2, 0.3), Vector3(0.3, 0, 0.15 * s)), 10, 8, _plain(brown.darkened(0.25)))
		Toff._bar(o, Vector3(0.14 * s, 0.32, 0), Vector3(0.16 * s, 0.04, -0.02), 0.055, Toff.BRASS)
		for q in [-0.5, 0.0, 0.5]:
			Toff._bar(o, Vector3(0.16 * s, 0.03, 0.0), Vector3(0.16 * s + q * 0.16, 0.03, -0.17), 0.045, Toff.BRASS)
		_orb(o, _egg(Vector3(0.115 * s, 1.03, -0.36), Vector3(0.05, 0.06, 0.05)), 8, 6, _plain(white))
		_orb(o, _egg(Vector3(0.135 * s, 1.03, -0.39), Vector3(0.03, 0.036, 0.03)), 7, 5, _plain(Toff.INK))
		# The brow: she is not pleased.
		Toff._bar(o, Vector3(0.05 * s, 1.07, -0.45), Vector3(0.18 * s, 1.13, -0.37), 0.035, Toff.INK)
	for k in 5:
		var a := (k - 2) * 0.32
		_orb(o, _egg(Vector3(sin(a) * 0.2, 0.86 + cos(a) * 0.1, 0.44), Vector3(0.07, 0.25, 0.1), Vector3(0.5, 0, -a)), 8, 6, _plain(brown.darkened(0.35) if k % 2 else white))
	_orb(o, _egg(Vector3(0, 0.84, -0.24), Vector3(0.19, 0.27, 0.19), Vector3(-0.3, 0, 0)), 12, 9, _plain(white))
	_orb(o, _egg(Vector3(0, 1.02, -0.3), Vector3(0.165, 0.165, 0.17)), 12, 9, _plain(white))
	Toff._block(o, Transform3D(Basis(Vector3.RIGHT, Vector3(0, -0.25, -1).normalized(), Vector3(0, 1, -0.25).normalized()), Vector3(0, 1.0, -0.43)), 0.11, 0.17, 0.09, Toff.BRASS, 0.2)
	for s in [-0.035, 0.035]:
		_orb(o, _egg(Vector3(s, 0.88, -0.45), Vector3(0.035, 0.075, 0.03)), 7, 6, _plain(Toff.RED))
	# The comb sticks out behind the cap; the cap is indigo tweed, with its peak.
	for k in 3:
		_orb(o, _egg(Vector3(0, 1.2 - 0.05 * k, -0.18 + 0.07 * k), Vector3(0.035, 0.08, 0.055)), 7, 6, _plain(Toff.RED))
	_orb(o, _egg(Vector3(0, 1.165, -0.31), Vector3(0.2, 0.075, 0.2), Vector3(0.12, 0, 0)), 12, 7, _plain(Toff.INDIGO))
	_orb(o, _egg(Vector3(0, 1.13, -0.47), Vector3(0.13, 0.025, 0.11), Vector3(0.2, 0, 0)), 10, 6, _plain(Toff.INDIGO.darkened(0.3)))
	_orb(o, _egg(Vector3(0, 1.24, -0.3), Vector3(0.03, 0.03, 0.03)), 7, 5, _plain(Toff.BRASS))
	# Her whistle, on a red cord.
	Toff._box(o, Vector3(0, 0.66, -0.47), Vector3(0.09, 0.06, 0.07), Toff.BRASS)
	Toff._bar(o, Vector3(-0.13, 0.86, -0.39), Vector3(0, 0.71, -0.48), 0.025, Toff.RED)
	Toff._bar(o, Vector3(0.13, 0.86, -0.39), Vector3(0, 0.71, -0.48), 0.025, Toff.RED)

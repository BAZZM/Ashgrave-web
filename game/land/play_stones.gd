extends RefCounted
## The Slippy Stones (docs/PLAYTHINGS.md): seventeen things to stand on down eighty-odd metres of the river, from the old
## crossing (Land.STONES_Z) to an islet with a bell on it, and Norman, Mrs Heckmondwike's otter, who is the lifeguard
## and has a clock. A kind of game/land/play.gd (its head is the contract); desktop tier only, as all of the land's pack:
## the phone tier keeps the old CROSS prompt.
##
## The stones are solids (solids.gd) made anew as they move. A stone gone under the river stops being one, and the hero on
## it is dropped into the water, where overworld_hero.gd's own dunking takes over (`_splash`, `_climb_out`). The mossy ones
## with a flag are the marks: reaching one makes the bank beside it the place a dunking puts the hero back on.
##
## The save's `stones`: best (seconds), goes, dunks, paid (which of PAY have been paid).

const Toff := preload("res://scripts/toff_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")

## [kind, z, how far east of the river's middle, radius], down the river. firm: a mark. sink: goes down under the feet.
## slip: carries the hero on. lid: a barrel's lid, bobbing across the stream. log: rides up and down it. turtle: a turtle.
const RUN := [
	["firm", -146.0, -3.0, 1.3], ["sink", -141.6, -2.2, 1.15], ["sink", -137.2, -1.4, 1.15], ["slip", -132.6, -1.6, 1.6],
	["firm", -127.8, -2.6, 1.3], ["lid", -123.4, -1.6, 1.15], ["sink", -119.2, 0.3, 1.15], ["slip", -114.6, -0.6, 1.6],
	["firm", -109.8, -2.6, 1.3], ["turtle", -105.4, -1.4, 1.35], ["sink", -93.2, -0.4, 1.15], ["log", -88.6, -1.2, 0.6],
	["firm", -83.6, -2.6, 1.3], ["slip", -78.8, -1.0, 1.6], ["lid", -74.2, 0.4, 1.15], ["sink", -69.8, -0.8, 1.15],
	["isle", -64.4, -2.2, 2.6]]
## Where the turtle puts its passengers off: z, and how far east of the middle.
const STOP := Vector2(-97.6, -0.6)
const LOG_LONG := 3.0
## Tops over the river, by kind. A foot this near the water (WET) is in it.
const TOPS := {"firm": 0.46, "sink": 0.52, "slip": 0.36, "lid": 0.32, "log": 0.4, "turtle": 0.5, "isle": 0.62}
const WET := 0.06
const SINK_FOR := 1.2      # seconds a sinker holds from the first foot on it
const SINK_REST := 0.8     # seconds it stays down
const RISE := 0.7          # metres a second it comes back up
const SLIDE := 2.6         # metres a second a slippy one carries the hero
const LID_SWAY := 1.3      # metres either side
const LID_RATE := 0.85     # radians a second
const LOG_SWAY := 0.7
const LOG_RATE := 0.7
const SWIM := 2.9          # the turtle, metres a second
const PATIENCE := 1.8      # seconds it waits after it has arrived
const SURFACE := 1.4       # seconds under before it is back at its place
const SKIP := 2            # how many stones on one jump may count: one may be missed out, no more
const LOST := 45.0         # metres from the run at which a go is over
## A finish, one with dry feet, one inside PAR: garlic, once each. The first is also worth AGILITY.
const PAY := {"finish": 250, "dry": 200, "quick": 200}
const AGILITY := 80
const PAR := 26.0           # the robot, which never dithers, takes 19 to 22
## Drawn within SHOW of the hero, taken down past HIDE.
const SHOW := 110.0
const HIDE := 125.0
const RINGS := 45.0        # the rings on the water, only this near
const CHAIR := Vector2(-9.6, -148.6)  # Norman's chair: from the river's middle, and z

const NONE: Array = []
const MOSS := Color("#6C9440")
const MOSS_LIT := Color("#94BF56")
const PALE := Color("#A9B2C6")
const WETROCK := Color("#54789A")
const WETLIT := Color("#A8D6E2")
const TIMBER := Color("#7A5636")
const TIMBER_LIT := Color("#A47A4C")
const FUR := Color("#9A6638")
const FUR_LIT := Color("#EBCB9A")
const SHELL := Color("#3F8A62")
const SHELL_LIT := Color("#7CC08A")
const SKIN := Color("#A9B65A")

## Norman, after a dunking. He goes through all of them before he says one again.
const WET_LINES := [
	"'That's the river,' says Norman, writing it down. 'You want the stones. They're the ones that aren't the river.'",
	"Norman blows his whistle. 'No swimming.'",
	"'I'd have come in for you,' says Norman, 'but I've just had my dinner.'",
	"'Six out of ten,' says Norman. 'You lost marks for the scream.'",
	"Norman looks at the lifebelt, and at you, and at the lifebelt. 'It's only for show, is that.'",
	"'Mrs Heckmondwike went in there once,' says Norman. 'She came out with a trout. You've come out with nowt.'",
	"'Did you see that?' says Norman to a duck. The duck saw it.",
	"'Standing still,' says Norman, 'is what the stones do. You're meant to do the other thing.'",
	"'You've gone in the wet part again,' says Norman. 'Can I ask what the plan was?'",
	"'I'll put you down as a bath,' says Norman.",
	"Norman holds up a card with a 4 on it. He made the card himself, and he only made the one.",
	"'Good news,' says Norman. 'You've stopped being thirsty.'"]
const TURTLE_ON := ["'I am not a stone,' says the turtle, setting off. 'I've had this out with the council.'",
	"'Oh, climb on, everybody does,' says the turtle. 'Nobody asks. Nobody brings a lettuce.'",
	"'Exact change only,' says the turtle, and does not wait for it.",
	"'If you jump off early I still have to go all the way,' says the turtle. 'It's a route.'"]
const TURTLE_OFF := ["'All change,' says the turtle. It means it.", "'This is your stop,' says the turtle. 'I go under here.'"]

var ow: Overworld
var ents: Array = []
## One a stone: {kind, r, x, z, top, at (where it stands when nothing moves it), solid, node, t, ...}.
var stones: Array = []
## The go in hand. signed: Norman has the name down. running: the clock goes, from the first stone.
var signed := false
var running := false
var clock := 0.0
var wet := 0            # dunkings in this go
var reach := -1         # the furthest stone that counts
var mark := -1          # the last mark touched
var ashore := false     # off the stones since that mark: only the mark counts again
var on := -1            # the stone under the hero's feet
var last_line := ""
var _waiting := ""
var _t := 0.0
var _root: Node3D
var _chair := Vector3.ZERO
var _norman: Node3D
var _bell: Node3D
var _best: Label3D
var _flags := {}
var _hop := 0.0
var _ring := 0.0
var _dunks := -1
var _bag: Array = []
var _slide := Vector3.ZERO
var _said_skip := false
var _paint: Material
var _swept := 0.0
static var _made := {}   # kind -> [mesh, overlay]: all the stones of a kind share one; given up with the root


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	for i in RUN.size():
		var row: Array = RUN[i]
		var s := {"i": i, "kind": row[0], "r": float(row[3]), "at": Vector2(Land.river_x(row[1]) + float(row[2]), row[1]), "node": null, "t": 0.0, "sunk": 0.0, "down": false, "yaw": i * 1.9}
		s.x = s.at.x
		s.z = s.at.y
		s.top = Land.WATER_Y + float(TOPS[s.kind])
		if s.kind == "log":
			s.yaw = 0.35
			s.solid = Solids.box(s.x, s.z, s.yaw, LOG_LONG, s.r * 2.0, -INF, s.top)
		else:
			s.solid = [s.x, s.z, 1.0, 0.0, s.r + Solids.BODY, 0.0, -INF, s.top, 0.0, s.r + Solids.BODY]
		if s.kind == "turtle":
			s.stop = Vector2(Land.river_x(STOP.x) + STOP.y, STOP.x)
			s.state = "wait"
			s.way = 0.0
		stones.append(s)


static func save() -> Dictionary:
	if not (Run.data.get("stones") is Dictionary):
		Run.data["stones"] = {"best": 0.0, "goes": 0, "dunks": 0, "paid": []}
	return Run.data["stones"]


# ---------------------------------------------------------------- the contract

func solids_near(x: float, z: float) -> Array:
	if z < RUN[0][1] - 6.0 or z > RUN[-1][1] + 6.0 or absf(x - Land.river_x(z)) > 14.0:
		return NONE
	var out: Array = []
	for s: Dictionary in stones:
		if absf(z - s.z) <= s.solid[9] and absf(x - s.x) <= s.solid[9] and s.solid[7] > Land.WATER_Y + WET:
			out.append(s.solid)
	if _root != null and Vector2(x - _chair.x, z - _chair.z).length() < 1.6:
		out.append(Solids.box(_chair.x, _chair.z, _chair_yaw(), 1.0, 1.0, -INF, _chair.y + 1.9))
	return out


func frame(delta: float) -> void:
	var far := _off(ow.hero_pos)
	if far > HIDE:
		if _root != null:
			_take_down()
		if signed:
			_stop("")
		return
	if _root == null:
		if far > SHOW:
			return
		_put_up()
	_t += delta
	_sweep(delta)
	var m := ow.mover
	var was := on
	on = _under()
	if m.dunk_count != _dunks:
		if _dunks >= 0 and far < 12.0:
			_dunked()
		_dunks = m.dunk_count
	if on >= 0 and on != was:
		_step_on(on)
	elif on < 0 and not m.airborne() and running and not ashore:
		ashore = true
		reach = mark
	for s: Dictionary in stones:
		_move(s, delta, s.i == on)
	_carry_check()
	if running:
		clock += delta
	if signed and far > LOST:
		_stop("Norman puts his pencil behind his ear. 'Gone home,' he writes.")
	_draw(delta)


## The stone under the hero's feet, or -1.
func _under() -> int:
	if not ow.mover.on_top():
		return -1
	var p := ow.hero_pos
	for s: Dictionary in stones:
		if Solids.top_at(s.solid, p.x, p.z) != -INF and absf(float(s.solid[7]) - ow.mover._feet) < 0.45:
			return s.i
	return -1


# ---------------------------------------------------------------- the stones

func _move(s: Dictionary, dt: float, trodden: bool) -> void:
	var x0: float = s.x
	var z0: float = s.z
	var water := Land.WATER_Y
	var full: float = TOPS[s.kind]
	match s.kind:
		"sink":
			if s.down:
				s.t += dt
				s.sunk = minf(s.sunk + 0.9 * dt, full + 0.5)
				if s.t > SINK_REST:
					s.down = false
			elif trodden:
				s.sunk += (full - WET) / SINK_FOR * dt
				if s.sunk >= full - WET - 0.001:
					s.down = true
					s.t = 0.0
			else:
				s.sunk = maxf(s.sunk - RISE * dt, 0.0)
			s.top = water + full - s.sunk
		"slip":
			if trodden:
				# Over the edge or not: _carry_check says.
				ow.hero_pos += _slide * dt
		"lid":
			s.x = s.at.x + sin(_t * LID_RATE + s.i) * LID_SWAY
			s.z = s.at.y
			s.top = water + full + sin(_t * 2.1 + s.i) * 0.04 - (0.06 if trodden else 0.0)
		"log":
			s.z = s.at.y + sin(_t * LOG_RATE) * LOG_SWAY
			s.x = s.at.x + sin(_t * LOG_RATE) * LOG_SWAY * 0.36
			s.top = water + full + sin(_t * 1.7) * 0.03 - (0.05 if trodden else 0.0)
		"turtle":
			_swim(s, dt, trodden)
	s.solid[0] = s.x
	s.solid[1] = s.z
	s.solid[7] = s.top
	if trodden and (s.x != x0 or s.z != z0):
		ow.hero_pos.x += s.x - x0
		ow.hero_pos.z += s.z - z0


## wait: at its place. swim: down to its stop, with or without whoever got on. grace: there, for PATIENCE. dive, away: under
## and back again.
func _swim(s: Dictionary, dt: float, trodden: bool) -> void:
	var full: float = TOPS.turtle
	var long: float = (s.stop as Vector2).distance_to(s.at)
	s.t += dt
	match s.state:
		"wait":
			s.sunk = maxf(s.sunk - RISE * dt, 0.0)
			if trodden and s.sunk < 0.1:
				_be(s, "swim")
				_say(TURTLE_ON[int(s.get("trips", 0)) % TURTLE_ON.size()])
				s.trips = int(s.get("trips", 0)) + 1
		"swim":
			s.way = minf(s.way + SWIM * smoothstep(0.0, 0.5, s.t + 0.1) * dt, long)
			if s.way >= long:
				_be(s, "grace" if trodden else "dive")
				if trodden:
					_say(TURTLE_OFF[int(s.trips) % TURTLE_OFF.size()])
		"grace":
			s.sunk = maxf(0.0, (s.t - PATIENCE + 0.7) * 0.25)
			if s.t > PATIENCE or not trodden:
				_be(s, "dive")
		"dive":
			s.sunk = minf(s.sunk + 1.1 * dt, full + 0.6)
			if s.sunk >= full + 0.6 and s.t > SURFACE:
				s.way = 0.0
				_be(s, "wait")
	var p: Vector2 = (s.at as Vector2).lerp(s.stop, s.way / long)
	s.x = p.x
	s.z = p.y
	s.top = Land.WATER_Y + full - s.sunk + (sin(_t * 1.9) * 0.03 if s.state != "dive" else 0.0)


func _be(s: Dictionary, state: String) -> void:
	s.state = state
	s.t = 0.0


## The hero stood on a stone a moment ago: is it still under them? If it has gone under, or slid out from beneath, they fall.
func _carry_check() -> void:
	if on < 0 or ow.mover.airborne():
		return
	var s: Dictionary = stones[on]
	var p := ow.hero_pos
	if s.solid[7] <= Land.WATER_Y + WET or Solids.top_at(s.solid, p.x, p.z) == -INF:
		if float(ow.terrain.top_under(p.x, p.z, ow.mover._feet)) == -INF and Land.is_water(p.x, p.z):
			ow.mover.launch(0.0, minf(ow.mover.speed(), 2.0))


## The hero has come onto stone k.
func _step_on(k: int) -> void:
	var s: Dictionary = stones[k]
	var yaw: float = ow.hero_yaw
	_slide = Vector3(-sin(yaw), 0, -cos(yaw)) * SLIDE
	if s.kind in ["firm", "isle"]:
		var q: Variant = _ashore_by(s)
		if q != null:
			ow.mover._bank = q
	if not running:
		if signed and k == 0:
			running = true
			clock = 0.0
			wet = 0
			reach = 0
			mark = 0
			ashore = false
			_flag(0, true)
		elif k == stones.size() - 1:
			_ring = 1.0
			Sfx.ui("bell")
			_say("The bell rings. A long way up the river an otter shouts that it doesn't count, you never signed on.")
		return
	if ashore:
		if k == mark:
			ashore = false
		elif k > mark and not _said_skip:
			_said_skip = true
			_say("'From the flag!' shouts Norman. 'You can't just get on where you like, it's not a bus.'")
		return
	if k <= reach:
		return
	if k > reach + SKIP:
		if not _said_skip:
			_said_skip = true
			_say("'You've missed some!' shouts Norman. 'They were in the middle! They were the whole idea!'")
		return
	reach = k
	_said_skip = false
	if s.kind == "firm":
		mark = k
		_flag(k, true)
	elif s.kind == "isle":
		_finish()


## Free ground on the west bank beside a mark: where a dunking after it ends.
func _ashore_by(s: Dictionary) -> Variant:
	for dz: float in [0.0, -1.5, 1.5, -3.0, 3.0]:
		var z: float = s.z + dz
		for k in 14:
			var x := Land.river_x(z) - 5.6 - 0.4 * k
			var q := Vector3(x, Land.walk_height(x, z), z)
			if Land.height(x, z) > Land.WATER_Y + 0.35 and ow.mover.is_free(q):
				return q
	return null


# ---------------------------------------------------------------- the go

func _sign_on() -> void:
	var d := save()
	if signed:
		_stop("")
		_say("Norman rubs you out and writes you in again. 'From the top. First flag.'")
	elif float(d.best) > 0.0:
		_say("'Back again,' says Norman. 'Best on the board is %.1f. Clock starts at the first flag.'" % float(d.best))
	else:
		_say("'Lifeguard,' says Norman, who is Mrs Heckmondwike's otter. 'Down the stones to the bell, flag to flag. Pale ones sink. Blue ones slide. The turtle's just like that. Clock starts at the first flag.'")
	signed = true
	_said_skip = false
	ow.set_meta("racing", true)  # no foe comes for someone with their mind on this (overworld_interact.gd)


func _stop(why: String) -> void:
	if signed:
		ow.remove_meta("racing")
	signed = false
	running = false
	ashore = false
	reach = -1
	mark = -1
	for k: int in _flags:
		_flag(k, false)
	if why != "":
		_say(why)


func _dunked() -> void:
	var d := save()
	d.dunks = int(d.dunks) + 1
	if running:
		wet += 1
		ashore = true
		reach = mark
	if _bag.is_empty():
		_bag = range(WET_LINES.size())
		_bag.shuffle()
		if WET_LINES[_bag[0]] == last_line:
			_bag.append(_bag.pop_front())
	last_line = WET_LINES[_bag.pop_front()]
	_hop = 1.0
	if not Run.captions.is_empty() and str(Run.captions[-1]).begins_with("Into the drink"):
		Run.captions.pop_back()  # Norman says it better
	_say(last_line)


func _finish() -> void:
	var d := save()
	var took := snappedf(clock, 0.1)
	var first := float(d.best) <= 0.0
	var better := first or took < float(d.best)
	d.goes = int(d.goes) + 1
	if better:
		d.best = took
	var won: Array = ["finish"]
	if wet == 0:
		won.append("dry")
	if took <= PAR:
		won.append("quick")
	var gold := 0
	var said := ""
	for w: String in won:
		if w in d.paid:
			continue
		d.paid.append(w)
		gold += int(PAY[w])
		said += {"finish": " Finished: %d garlic.", "dry": " And dry as a biscuit: %d.", "quick": " And quicker than the river: %d."}[w] % int(PAY[w])
		if w == "finish":
			Run.train("agility", AGILITY)
	Run.data.gold = int(Run.data.gold) + gold
	Run.save()
	_ring = 1.0
	Sfx.ui("bell")
	if gold > 0:
		Sfx.ui("coin")
	var baths := "not one bath" if wet == 0 else "one bath" if wet == 1 else "%d baths" % wet
	var tail := said
	if tail == "":
		tail = " That's your best yet." if better else " Your best is still %.1f." % float(d.best)
	_say("The bell rings. '%.1f seconds, %s!' shouts Norman.%s" % [took, baths, tail], true)
	if "dry" not in d.paid:
		_say("'There's more in the tin for doing it dry,' Norman adds.")
	elif "quick" not in d.paid:
		_say("'There's more in the tin for %d seconds or under,' Norman adds." % int(PAR))
	_stop("")
	_write_best()


## A line of Norman's or the turtle's. Lines queue on the screen: one still waiting there gives way to the next, unless `keep`.
func _say(words: String, keep := false) -> void:
	if _waiting != "":
		Run.captions.erase(_waiting)
	_waiting = "" if keep else words
	Run.captions.append(words)


## How far p is from the run, seen from above.
func _off(p: Vector3) -> float:
	var z := clampf(p.z, RUN[0][1], RUN[-1][1])
	return Vector2(p.x - Land.river_x(z), p.z - z).length()


## The old crossing's prompts, where a chunk was made before the land's pack came (overworld_places.gd leaves them out after).
func _sweep(delta: float) -> void:
	_swept -= delta
	if _swept > 0.0:
		return
	_swept = 2.0
	var gone := false
	for k in ow._chunks:
		var l: Array = ow._chunks[k].ents
		for i in range(l.size() - 1, -1, -1):
			if l[i].type == "stones":
				l.remove_at(i)
				gone = true
	if gone:
		ow._collect_ents()


# ---------------------------------------------------------------- drawing

func _chair_yaw() -> float:
	return atan2(Land.river_x(-136.0) - _chair.x, -136.0 - _chair.z)


func _put_up() -> void:
	_root = Node3D.new()
	ow.add_child(_root)
	_paint = Kit.mat("butts_paint", Color.WHITE, 0.87, 0.0, true)
	_chair = Toff._at(Land.river_x(CHAIR.y) + CHAIR.x, CHAIR.y)
	for s: Dictionary in stones:
		var n := Node3D.new()
		_root.add_child(n)
		n.rotation.y = s.yaw
		s.node = n
		_show(n, s.kind)
		var ring := MeshInstance3D.new()
		ring.mesh = _ripple()
		ring.material_override = Kit.Mats.std({"albedo_color": Color(0.86, 0.92, 0.96, 0.55), "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED,
			"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED}, "play|ripple")
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(ring)
		s.ring = ring
		if s.kind == "turtle":
			n.rotation.y = atan2(s.stop.x - s.at.x, s.stop.y - s.at.y)
			s.head = Node3D.new()
			s.head.position = Vector3(0, -0.12, 1.45)
			n.add_child(s.head)
			_show(s.head, "head")
		elif s.kind == "firm":
			var f := Node3D.new()
			f.position = Vector3(s.x - 0.9, s.top - 0.05, s.z - 0.55)
			_root.add_child(f)
			_show(f, "pole")
			_flags[s.i] = _show(f, "flag")
		elif s.kind == "isle":
			n.rotation.y = 0.0
			_bell = Node3D.new()
			_bell.position = Vector3(0, 2.02, 1.75)
			n.add_child(_bell)
			_show(_bell, "bell")
	var chair := Node3D.new()
	chair.transform = Transform3D(Basis(Vector3.UP, _chair_yaw()), _chair)
	_root.add_child(chair)
	_show(chair, "chair", true)
	_norman = Node3D.new()
	_norman.position = Vector3(0, 1.98, 0.02)
	chair.add_child(_norman)
	_show(_norman, "norman", true)
	_words(chair, Vector3(1.42, 1.5, 0.05), "NO DIVING\nNO RUNNING\nNO POINT", 0.0056)
	_best = _words(chair, Vector3(1.42, 0.83, 0.05), "", 0.0062)
	_write_best()
	var at := _chair + Vector3(sin(_chair_yaw()), 0, cos(_chair_yaw())) * 1.5
	at.y = Land.walk_height(at.x, at.z)
	ents = [{"id": "play_stones", "type": "spot", "verb": "SIGN ON", "pos": at, "label": "Norman, Lifeguard", "height": 4.7, "node": chair, "use": _sign_on}]
	for k: int in _flags:
		_flag(k, k <= mark and running)


func _take_down() -> void:
	_root.queue_free()
	_root = null
	_made.clear()
	_norman = null
	_bell = null
	_best = null
	_flags = {}
	ents = []
	for s: Dictionary in stones:
		s.node = null
		s.erase("ring")
		s.erase("head")


func _write_best() -> void:
	if _best != null:
		var b := float(save().best)
		_best.text = "BEST  %.1f" % b if b > 0.0 else "BEST  NOWT"


func _flag(k: int, won: bool) -> void:
	if _flags.has(k):
		(_flags[k] as MeshInstance3D).mesh = _mesh("flag_won" if won else "flag")


func _draw(dt: float) -> void:
	for s: Dictionary in stones:
		var n: Node3D = s.node
		n.position = Vector3(s.x, s.top, s.z)
		var under: bool = s.top < Land.WATER_Y
		n.visible = s.top > Land.WATER_Y - 0.9
		match s.kind:
			"sink":
				# It shivers while it goes: the warning.
				var shake: float = 0.03 if s.i == on and not s.down else 0.0
				n.position.x += sin(_t * 31.0) * shake
				n.rotation.z = sin(_t * 23.0) * shake * 0.8
			"lid":
				var lean := Vector3.ZERO
				if s.i == on:
					lean = (ow.hero_pos - n.position).limit_length(1.2) * 0.09
				s.lean = (s.get("lean", Vector3.ZERO) as Vector3).lerp(lean, minf(dt * 6.0, 1.0))
				n.rotation = Vector3(s.lean.z + sin(_t * 1.6) * 0.04, s.yaw + _t * 0.12, -s.lean.x + cos(_t * 1.3) * 0.04)
			"log":
				n.rotation.z = sin(_t * 1.1) * 0.03
			"turtle":
				var h: Node3D = s.head
				var to := ow.hero_pos - n.position
				var look := clampf(angle_difference(n.rotation.y, atan2(to.x, to.z)), -1.1, 1.1)
				h.rotation.y = lerp_angle(h.rotation.y, look, minf(dt * 3.0, 1.0))
				h.rotation.x = -0.35 if s.i == on else sin(_t * 1.2) * 0.06
				n.rotation.x = sin(_t * 1.9) * 0.02
			"isle":
				pass
		var ring: MeshInstance3D = s.ring
		var wide: float = s.r * (1.12 + 0.05 * sin(_t * 2.2 + s.i)) + maxf(0.0, float(s.sunk)) * 0.8
		ring.position = Vector3(s.x, Land.WATER_Y + 0.035, s.z)
		ring.scale = Vector3(LOG_LONG * 0.56 if s.kind == "log" else wide, 1.0, wide * (1.35 if s.kind == "turtle" else 1.0))
		ring.rotation.y = n.rotation.y if s.kind in ["log", "turtle"] else 0.0
		ring.visible = (not under or s.kind == "sink") and absf(ow.hero_pos.z - s.z) < RINGS
	_hop = maxf(0.0, _hop - dt * 0.8)
	_ring = maxf(0.0, _ring - dt * 0.35)
	_bell.rotation.x = sin(_t * 9.0) * 0.6 * _ring
	var to_hero := ow.hero_pos - _chair
	var want := clampf(angle_difference(_chair_yaw(), atan2(to_hero.x, to_hero.z)), -1.2, 1.2)
	_norman.rotation.y = lerp_angle(_norman.rotation.y, want, minf(dt * 4.0, 1.0))
	_norman.position.y = 1.98 + absf(sin(_hop * TAU * 1.5)) * 0.16 * _hop


func _words(parent: Node3D, at: Vector3, words: String, size: float) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	l.font_size = 30  # the size the land's other signs use: no new sheet of letters
	l.pixel_size = size
	l.outline_size = 0
	l.modulate = Toff.INK
	l.shaded = false
	l.double_sided = false
	l.position = at
	parent.add_child(l)
	return l


## Adds the piece `kind` to `parent`: one mesh with its colours in it, and its ink line.
func _show(parent: Node3D, kind: String, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(kind)
	mi.material_override = _paint
	mi.material_overlay = _made[kind][1]
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _mesh(kind: String) -> Mesh:
	if not _made.has(kind):
		var o := Toff._new()
		call("_make_" + kind, o)
		var tmp := Node3D.new()
		Toff._commit({"root": tmp}, o, _paint, true)
		var mi: MeshInstance3D = tmp.get_child(0)
		_made[kind] = [mi.mesh, mi.material_overlay]
		tmp.free()
	return _made[kind][0]


## A flat ring a metre out, a hand wide, with gaps in it as if brushed.
func _ripple() -> Mesh:
	if not _made.has("ripple"):
		var v := PackedVector3Array()
		var gaps := [6, 7, 19]
		for i in 26:
			if i in gaps:
				continue
			var a := Vector3(cos(TAU * i / 26.0), 0, sin(TAU * i / 26.0))
			var b := Vector3(cos(TAU * (i + 1) / 26.0), 0, sin(TAU * (i + 1) / 26.0))
			var w0 := 1.05 + 0.05 * sin(i * 0.9)
			var w1 := 1.05 + 0.05 * sin((i + 1) * 0.9)
			v.append_array([a * 0.98, b * 0.98, b * w1, a * 0.98, b * w1, a * w0])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_made["ripple"] = [m, null]
	return _made["ripple"][0]


## A stone whose flat top is at 0: rings [radius, height] with an uneven outline, a colour a band.
func _rock(o: Array, rings: Array, cols: Array, seed_: int, segs := 12, rough := 0.07) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out: Array = []
	for j in segs:
		out.append(1.0 + rng.randf_range(-rough, rough))
	var mid := Vector3(0, -0.25, 0)
	for i in rings.size() - 1:
		for j in segs:
			var k := (j + 1) % segs
			var u := Vector3(cos(TAU * j / segs), 0, sin(TAU * j / segs))
			var v := Vector3(cos(TAU * k / segs), 0, sin(TAU * k / segs))
			var a: Vector3 = u * float(rings[i][0]) * out[j] + Vector3.UP * float(rings[i][1])
			var b: Vector3 = v * float(rings[i][0]) * out[k] + Vector3.UP * float(rings[i][1])
			var c: Vector3 = v * float(rings[i + 1][0]) * out[k] + Vector3.UP * float(rings[i + 1][1])
			var d: Vector3 = u * float(rings[i + 1][0]) * out[j] + Vector3.UP * float(rings[i + 1][1])
			var n := (u + v) * (float(rings[i + 1][1]) - float(rings[i][1])) + Vector3.UP * (float(rings[i][0]) - float(rings[i + 1][0])) * 2.0
			if float(rings[i][0]) > 0.0:
				Toff._tri(o, a, b, c, n, cols[i], mid)
			if float(rings[i + 1][0]) > 0.0:
				Toff._tri(o, a, c, d, n, cols[i], mid)


## A ball about `at`, r wide, squashed to `shape`.
func _ball(o: Array, at: Vector3, r: float, col: Color, shape := Vector3.ONE, segs := 9) -> void:
	var l := Toff._new()
	Toff._lathe(l, Vector3.ZERO, [[0.0, -r], [r * 0.7, -r * 0.7], [r, 0.0], [r * 0.7, r * 0.7], [0.0, r]], segs, [col])
	Toff._add(o, l, Transform3D(Basis.from_scale(shape), at))


## A turned thing laid along +z from `at`.
func _along(o: Array, at: Vector3, prof: Array, segs: int, cols: Array) -> void:
	var l := Toff._new()
	Toff._lathe(l, Vector3.ZERO, prof, segs, cols)
	Toff._add(o, l, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at))


func _eyes(o: Array, mid: Vector3, apart: float, r: float) -> void:
	for x: float in [-apart, apart]:
		_ball(o, mid + Vector3(x, 0, 0), r, Toff.PAPER, Vector3(1, 1, 0.6), 7)
		_ball(o, mid + Vector3(x * 0.9, -r * 0.1, r * 0.55), r * 0.5, Toff.INK, Vector3(1, 1, 0.6), 6)


func _make_firm(o: Array) -> void:
	_rock(o, [[1.15, -1.2], [1.42, -0.7], [1.36, -0.22], [1.28, -0.12], [1.1, 0.0], [0.62, 0.03], [0.0, 0.04]], [Toff.GRIT, Toff.GRIT, Toff.GRIT_LIT, MOSS, MOSS, MOSS_LIT], 5)
	for q: Vector3 in [Vector3(0.95, -0.05, 0.5), Vector3(-0.4, -0.05, 1.0), Vector3(0.5, -0.06, -0.95), Vector3(-1.0, -0.08, 0.1)]:
		_ball(o, q, 0.26, MOSS, Vector3(1.2, 0.45, 1.0), 7)


func _make_sink(o: Array) -> void:
	_rock(o, [[0.7, -1.3], [1.05, -0.8], [1.24, -0.2], [1.12, 0.0], [0.84, 0.015], [0.62, 0.02], [0.0, 0.025]], [PALE.darkened(0.25), PALE.darkened(0.12), PALE.lightened(0.1), PALE, Toff.RED, PALE.lightened(0.18)], 11, 11, 0.06)


func _make_slip(o: Array) -> void:
	_rock(o, [[1.3, -1.2], [1.62, -0.6], [1.66, -0.16], [1.5, 0.0], [0.0, 0.03]], [WETROCK.darkened(0.3), WETROCK.darkened(0.15), WETROCK.lightened(0.12), WETROCK], 23, 14, 0.05)
	# Three wet streaks brushed over the top.
	for k in 3:
		var z := -0.62 + 0.6 * k
		var x0 := -0.95 + 0.22 * absf(k - 1.0)
		var last := Vector3.ZERO
		for i in 8:
			var x := x0 + (-x0 * 2.0) * i / 7.0
			var p := Vector3(x, 0.05, z + sin(x * 4.6 + k * 2.0) * 0.11)
			if i > 0:
				var w := 0.075 * sin(PI * (i - 0.5) / 7.0) + 0.02
				Toff._quad(o, last - Vector3(0, 0, w), p - Vector3(0, 0, w), p + Vector3(0, 0, w), last + Vector3(0, 0, w), Vector3.UP, WETLIT, Vector3(0, -0.5, 0))
			last = p


func _make_lid(o: Array) -> void:
	Toff._lathe(o, Vector3.ZERO, [[1.0, -0.9], [1.12, -0.3], [1.16, -0.2], [1.16, 0.02], [1.02, 0.02], [1.02, -0.05], [0.0, -0.05]], 14, [TIMBER.darkened(0.2), TIMBER, Toff.BRASS, Toff.BRASS, TIMBER, TIMBER_LIT])
	for x: float in [-0.6, -0.2, 0.2, 0.6]:
		var l := sqrt(1.0 - x * x) * 2.0
		Toff._box(o, Vector3(x, -0.055, 0), Vector3(0.045, 0.015, l), TIMBER.darkened(0.45))
	Toff._box(o, Vector3(0, -0.05, 0), Vector3(1.75, 0.05, 0.24), TIMBER, 0.0, TIMBER.lightened(0.12))


func _make_log(o: Array) -> void:
	var l := Toff._new()
	Toff._lathe(l, Vector3.ZERO, [[0.0, -1.62], [0.3, -1.62], [0.52, -1.6], [0.58, -0.9], [0.56, 0.2], [0.6, 1.0], [0.54, 1.6], [0.3, 1.62], [0.0, 1.62]], 11,
		[TIMBER_LIT.lightened(0.15), TIMBER_LIT, TIMBER, TIMBER.lightened(0.07), TIMBER, TIMBER.lightened(0.05), TIMBER_LIT, TIMBER_LIT.lightened(0.15)])
	Toff._add(o, l, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, -0.56, 0)))
	# Worn flat along the top where feet have been, and a twig that has not given up.
	Toff._box(o, Vector3(0, -0.06, 0), Vector3(2.3, 0.06, 0.5), TIMBER_LIT)
	Toff._bar(o, Vector3(-1.15, -0.3, 0.35), Vector3(-1.3, 0.42, 0.62), 0.07, TIMBER)
	_ball(o, Vector3(-1.32, 0.5, 0.64), 0.17, MOSS_LIT, Vector3(1, 0.6, 1.2), 7)
	_ball(o, Vector3(-1.14, 0.36, 0.7), 0.12, MOSS, Vector3(1, 0.6, 1.2), 7)


func _make_turtle(o: Array) -> void:
	var l := Toff._new()
	Toff._lathe(l, Vector3.ZERO, [[1.0, -0.62], [1.36, -0.5], [1.34, -0.4], [1.12, -0.14], [0.8, 0.0], [0.0, 0.03]], 12, [SKIN, Toff.BRASS, SHELL, SHELL_LIT, SHELL])
	# Plates: six round the rim, one in the middle.
	Toff._lathe(l, Vector3(0, 0.03, 0), [[0.42, -0.02], [0.4, 0.03], [0.0, 0.035]], 6, [SHELL_LIT, SHELL_LIT])
	for k in 6:
		var a := TAU * (k + 0.5) / 6.0
		Toff._bar(l, Vector3(cos(a) * 0.42, 0.03, sin(a) * 0.42), Vector3(cos(a) * 1.2, -0.2, sin(a) * 1.2), 0.05, SHELL.darkened(0.35))
	Toff._add(o, l, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.12)), Vector3.ZERO))
	for sx: float in [-1.0, 1.0]:
		_ball(o, Vector3(sx * 1.25, -0.5, 0.85), 0.42, SKIN, Vector3(1.3, 0.3, 0.7), 8)
		_ball(o, Vector3(sx * 1.0, -0.5, -1.1), 0.34, SKIN, Vector3(1.0, 0.3, 0.9), 8)
	_ball(o, Vector3(0, -0.5, -1.6), 0.16, SKIN, Vector3(0.6, 0.4, 1.8), 6)


## The turtle's head: a long neck, heavy lids and a flat cap.
func _make_head(o: Array) -> void:
	Toff._bar(o, Vector3(0, -0.35, -0.25), Vector3(0, 0.2, 0.18), 0.24, SKIN)
	_ball(o, Vector3(0, 0.32, 0.26), 0.3, SKIN, Vector3(0.95, 0.85, 1.1))
	_ball(o, Vector3(0, 0.24, 0.5), 0.17, SKIN.lightened(0.1), Vector3(1.1, 0.8, 0.9))
	Toff._bar(o, Vector3(-0.15, 0.17, 0.6), Vector3(0.15, 0.17, 0.6), 0.035, Toff.INK)
	_eyes(o, Vector3(0, 0.4, 0.48), 0.14, 0.085)
	for sx: float in [-1.0, 1.0]:
		Toff._bar(o, Vector3(sx * 0.06, 0.45, 0.57), Vector3(sx * 0.24, 0.49, 0.5), 0.05, SKIN.darkened(0.35))
	Toff._lathe(o, Vector3(0, 0.52, 0.2), [[0.0, 0.0], [0.33, 0.0], [0.33, 0.07], [0.2, 0.17], [0.0, 0.19]], 9, [Toff.INDIGO])
	Toff._box(o, Vector3(0, 0.52, 0.5), Vector3(0.36, 0.05, 0.22), Toff.INDIGO)
	_ball(o, Vector3(0, 0.72, 0.2), 0.05, Toff.RED, Vector3.ONE, 6)


func _make_isle(o: Array) -> void:
	_rock(o, [[2.3, -1.3], [2.85, -0.75], [2.8, -0.3], [2.6, -0.14], [2.35, -0.02], [1.5, 0.02], [0.0, 0.04]], [Toff.GRIT, Toff.GRIT, Toff.GRIT_LIT, MOSS, MOSS, MOSS_LIT], 41, 16, 0.05)
	for q: Vector4 in [Vector4(2.3, -0.1, 0.7, 0.5), Vector4(-2.35, -0.12, -0.5, 0.42), Vector4(1.2, -0.1, 2.15, 0.4)]:
		_ball(o, Vector3(q.x, q.y, q.z), q.w, Toff.GRIT_LIT, Vector3(1.1, 0.7, 1.0), 7)
	# The bell's frame: a small vermilion gate.
	for sx: float in [-0.85, 0.85]:
		Toff._bar(o, Vector3(sx * 1.08, -0.1, 1.75), Vector3(sx, 2.35, 1.75), 0.15, Toff.RED)
		Toff._box(o, Vector3(sx * 1.08, -0.02, 1.75), Vector3(0.24, 0.24, 0.24), Toff.INK)
	Toff._box(o, Vector3(0, 2.28, 1.75), Vector3(2.4, 0.13, 0.24), Toff.RED)
	Toff._box(o, Vector3(0, 2.41, 1.75), Vector3(2.8, 0.1, 0.34), Toff.INK)
	Toff._box(o, Vector3(0, 1.92 + 0.12, 1.75), Vector3(1.8, 0.09, 0.12), Toff.RED)
	# A small pine that has had a hard life, and Norman's tin.
	Toff._bar(o, Vector3(1.95, -0.05, 0.75), Vector3(2.15, 0.6, 0.7), 0.16, TIMBER)
	Toff._bar(o, Vector3(2.15, 0.6, 0.7), Vector3(1.9, 1.25, 0.75), 0.12, TIMBER)
	_ball(o, Vector3(2.35, 0.85, 0.65), 0.42, Toff.PINE, Vector3(1.2, 0.42, 1.0))
	_ball(o, Vector3(1.85, 1.3, 0.8), 0.52, Toff.PINE.lightened(0.08), Vector3(1.2, 0.42, 1.0))
	_ball(o, Vector3(2.0, 1.6, 0.75), 0.32, Toff.PINE.lightened(0.15), Vector3(1.2, 0.5, 1.0))
	Toff._box(o, Vector3(-1.55, 0.02, 1.05), Vector3(0.5, 0.32, 0.36), Toff.INDIGO, 0.5)
	Toff._box(o, Vector3(-1.55, 0.34, 1.05), Vector3(0.54, 0.09, 0.4), Toff.BRASS, 0.5)


func _make_bell(o: Array) -> void:
	Toff._bar(o, Vector3(0, -0.12, 0), Vector3(0, 0.0, 0), 0.08, Toff.INK)
	Toff._lathe(o, Vector3(0, -0.78, 0), [[0.0, 0.05], [0.3, 0.05], [0.36, 0.0], [0.35, 0.08], [0.27, 0.2], [0.23, 0.45], [0.15, 0.61], [0.0, 0.66]], 12, [Toff.INK, Toff.BRASS, Toff.BRASS, Toff.BRASS, Toff.BRASS.lightened(0.15), Toff.BRASS])
	_ball(o, Vector3(0, -0.8, 0), 0.08, Toff.INK, Vector3.ONE, 6)
	Toff._bar(o, Vector3(0, -0.86, 0), Vector3(0, -1.2, 0), 0.035, Toff.PAPER)
	_ball(o, Vector3(0, -1.24, 0), 0.07, Toff.RED, Vector3(1, 1.4, 1), 6)


func _make_pole(o: Array) -> void:
	Toff._bar(o, Vector3(0, -0.1, 0), Vector3(0, 1.75, 0), 0.06, TIMBER)
	_ball(o, Vector3(0, 1.8, 0), 0.07, Toff.BRASS, Vector3.ONE, 6)


func _make_flag(o: Array, col := Toff.RED) -> void:
	# A streamer in three folds, a paper stripe down it.
	var y := 1.68
	for k in 3:
		var a := Vector3(0.03 + 0.26 * k, y - 0.05 * k, 0.06 * (k % 2))
		var b := Vector3(0.03 + 0.26 * (k + 1), y - 0.05 * (k + 1), 0.06 * ((k + 1) % 2))
		var h0 := Vector3.UP * (0.42 - 0.1 * k)
		var h1 := Vector3.UP * (0.42 - 0.1 * (k + 1))
		for side: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			var off := side * 0.012
			Toff._quad(o, a + off, b + off, b - h1 + off, a - h0 + off, side, Toff.PAPER if k == 1 else col, Vector3(0.4, 1.4, 0))


func _make_flag_won(o: Array) -> void:
	_make_flag(o, Toff.JADE)


## A lifeguard's high chair, looking along +z: legs, rungs, seat and back, a parasol, a lifebelt for show, and the board.
func _make_chair(o: Array) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Toff._bar(o, Vector3(sx * 0.62, -0.25, sz * 0.58), Vector3(sx * 0.4, 1.9, sz * 0.36), 0.1, Toff.PAPER)
		Toff._bar(o, Vector3(sx * 0.4, 1.9, -0.36), Vector3(sx * 0.42, 2.75, -0.5), 0.09, Toff.PAPER)
		Toff._bar(o, Vector3(sx * 0.46, 2.25, -0.42), Vector3(sx * 0.46, 2.25, 0.4), 0.08, Toff.PAPER)
		Toff._bar(o, Vector3(sx * 0.46, 1.9, 0.36), Vector3(sx * 0.46, 2.25, 0.36), 0.07, Toff.PAPER)
	for k in 4:
		var y := 0.3 + 0.4 * k
		var w := 0.6 - 0.05 * k
		Toff._bar(o, Vector3(-w, y, w * 0.94), Vector3(w, y, w * 0.94), 0.07, Toff.RED)
	Toff._box(o, Vector3(0, 1.86, 0), Vector3(1.0, 0.1, 0.92), Toff.RED)
	Toff._box(o, Vector3(0, 2.35, -0.47), Vector3(0.86, 0.34, 0.06), Toff.RED)
	# The parasol, in red and paper by turns.
	Toff._bar(o, Vector3(-0.5, 1.6, -0.46), Vector3(-0.42, 3.9, -0.3), 0.06, TIMBER)
	var top := Vector3(-0.42, 4.05, -0.3)
	var mid := top - Vector3(0, 0.4, 0)
	for k in 10:
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		var p := top + Vector3(cos(a) * 1.35, -0.52, sin(a) * 1.35)
		var q := top + Vector3(cos(b) * 1.35, -0.52, sin(b) * 1.35)
		var out := Vector3(cos((a + b) * 0.5), 1.6, sin((a + b) * 0.5))
		var col: Color = Toff.RED if k % 2 == 0 else Toff.PAPER
		Toff._tri(o, top, p, q, out, col, mid)
		Toff._tri(o, top - Vector3(0, 0.05, 0), p - Vector3(0, 0.03, 0), q - Vector3(0, 0.03, 0), -out, Toff.INDIGO, mid)
	_ball(o, top + Vector3(0, 0.05, 0), 0.07, Toff.BRASS, Vector3.ONE, 6)
	# The lifebelt on the side.
	var belt := Toff._new()
	for k in 12:
		var a := TAU * k / 12.0
		var b := TAU * (k + 1) / 12.0
		var col: Color = Toff.PAPER if k % 3 == 0 else Toff.RED
		Toff._bar(belt, Vector3(cos(a) * 0.32, sin(a) * 0.32, 0), Vector3(cos(b) * 0.32, sin(b) * 0.32, 0), 0.15, col)
	Toff._add(o, belt, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.68, 1.15, 0.0)))
	# The board.
	for sx: float in [-0.5, 0.5]:
		Toff._bar(o, Vector3(1.42 + sx, -0.3, -0.03), Vector3(1.42 + sx, 1.95, -0.03), 0.08, TIMBER)
	Toff._box(o, Vector3(1.42, 1.08, 0), Vector3(1.24, 0.82, 0.06), Toff.PAPER)
	Toff._box(o, Vector3(1.42, 0.66, 0), Vector3(1.24, 0.32, 0.06), Toff.BRASS)
	Toff._box(o, Vector3(1.42, 1.93, 0), Vector3(1.4, 0.08, 0.12), Toff.RED)


## Norman, sitting, looking along +z: a striped bathing suit, a red cap, a whistle, and a card with a pencil.
func _make_norman(o: Array) -> void:
	Toff._lathe(o, Vector3.ZERO, [[0.0, 0.0], [0.25, 0.02], [0.3, 0.12], [0.31, 0.23], [0.29, 0.34], [0.26, 0.45], [0.22, 0.55], [0.17, 0.66], [0.0, 0.72]], 11,
		[Toff.INDIGO, Toff.INDIGO, Toff.PAPER, Toff.INDIGO, Toff.PAPER, Toff.INDIGO, FUR, FUR], 0.88)
	_ball(o, Vector3(0, 0.86, 0.04), 0.25, FUR, Vector3(1.0, 0.86, 0.98), 11)
	_ball(o, Vector3(0, 0.8, 0.24), 0.14, FUR_LIT, Vector3(1.25, 0.8, 0.8))
	_ball(o, Vector3(0, 0.87, 0.35), 0.05, Toff.INK, Vector3(1.3, 0.9, 0.8), 6)
	_eyes(o, Vector3(0, 0.93, 0.24), 0.105, 0.055)
	for sx: float in [-1.0, 1.0]:
		_ball(o, Vector3(sx * 0.23, 0.95, -0.02), 0.07, FUR, Vector3(0.7, 1, 1), 6)
		for k in 2:
			Toff._bar(o, Vector3(sx * 0.12, 0.8 - 0.04 * k, 0.32), Vector3(sx * 0.36, 0.83 - 0.09 * k, 0.28), 0.014, Toff.INK)
		Toff._bar(o, Vector3(sx * 0.13, 0.08, 0.15), Vector3(sx * 0.17, 0.04, 0.5), 0.14, FUR)
		_ball(o, Vector3(sx * 0.18, 0.02, 0.56), 0.11, FUR_LIT, Vector3(1.0, 0.45, 1.3), 7)
	# The cap, and its strap.
	Toff._lathe(o, Vector3(0, 0.96, 0.02), [[0.24, 0.0], [0.24, 0.04], [0.2, 0.12], [0.1, 0.18], [0.0, 0.19]], 11, [Toff.PAPER, Toff.RED, Toff.RED, Toff.RED])
	# One arm with the card, one with the pencil; the whistle.
	Toff._bar(o, Vector3(-0.22, 0.52, 0.06), Vector3(-0.27, 0.3, 0.3), 0.09, FUR)
	Toff._bar(o, Vector3(0.22, 0.52, 0.06), Vector3(0.16, 0.42, 0.36), 0.09, FUR)
	Toff._bar(o, Vector3(0.18, 0.34, 0.36), Vector3(0.1, 0.56, 0.42), 0.03, Toff.BRASS)
	var card := Toff._new()
	Toff._box(card, Vector3.ZERO, Vector3(0.3, 0.38, 0.03), TIMBER_LIT)
	Toff._box(card, Vector3(0, 0.03, -0.018), Vector3(0.25, 0.3, 0.01), Toff.PAPER)
	Toff._add(o, card, Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(-0.2, 0.2, 0.32)))
	_ball(o, Vector3(0, 0.56, 0.23), 0.045, Toff.BRASS, Vector3(1, 0.8, 1.3), 6)
	# The tail, over the back of the seat.
	Toff._bar(o, Vector3(0, 0.1, -0.2), Vector3(0.2, 0.06, -0.52), 0.15, FUR)
	Toff._bar(o, Vector3(0.2, 0.06, -0.52), Vector3(0.28, -0.5, -0.6), 0.11, FUR)

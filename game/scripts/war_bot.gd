extends RefCounted

## A bot player for War (war.gd, by `--autoplay=war` or `--war-bots=N`): it walks to a node, gathers, and carries
## the bag to the bank. It reads the sim and sends the same commands a player does, nothing more.
## It fights too (phase 2). Any bot answers a blow or an arrow meant for it (a guard timed as a parry, a dodge for a
## slam, a deflect for an arrow, each right `skill` times in a hundred) and goes for whoever swung, for a while. A
## `hunter` (`--war-fight`) looks for the nearest hostile player itself. Its dice are its own, from the world's seed.

const Rules := preload("res://scripts/war_rules.gd")
## A hunter fights from this near; a bot keeps after whoever hit it for GRUDGE_TICKS and this far.
const ENGAGE := 200
const CHASE := 2500
const BOW_FROM := 420.0
const GRUDGE_TICKS := 300

const World := preload("res://scripts/war_world.gd")
const NEAR := 60
const BANK_AT := 4
const STUCK_TICKS := 15

var id := ""
var sim: RefCounted
## Node id -> bot id, shared by the bots so two do not walk to the same node.
var claims: Dictionary

## Goes looking for a fight.
var hunter := false
## A raider's (raid_sim.gd): who it was told to fight ("" for nobody), and its own way to walk there (from, to).
var prey := ""
var way := Callable()
## Percent of blows and arrows it answers as it should.
var skill := 65
## Ticks kept between blows of several on one person, so that each can be answered. 0: no thought for the others.
var beat := 0
## The crew's last blow on each, shared by all of its bots: {who: [the tick it lands, whose]}.
var beats := {}
## Where its commands go when not straight to the sim: the view's own way in, for the hero a bot plays.
var via := Callable()
## For the `war-fight` check: the HUD's way in for a key or a touch (takes the event, true when the fight took it).
## The hand tries the hero's keys and gestures through it once, when it first has a foe locked.
var keys := Callable()
var _keyed := false

var _rng := RandomNumberGenerator.new()
## The blow or arrow being answered: its key, and what to do with how many ticks left.
var _key := ""
var _answer := {}
var _grudge := ""
var _grudge_until := 0
var _fighting := false
var _repath := 0
var _pause := 0
var _state := "idle"
var _node := ""
var _path: Array = []
var _last := Vector2i.ZERO
var _still := 0


func _init(war_sim: RefCounted, bot_id: String, shared_claims: Dictionary) -> void:
	sim = war_sim
	id = bot_id
	claims = shared_claims
	_rng.seed = hash("%d %s" % [sim.world_seed, id])


func think() -> void:
	if not sim.players.has(id):
		return
	var p: Dictionary = sim.players[id]
	var here := Vector2i(p.x, p.z)
	if _fight(p, here):
		if not _fighting:
			_fighting = true
			_drop()
		return
	if _fighting:
		_fighting = false
		_send({"c": "stop"})
	match _state:
		"idle":
			if sim.bag_count(id) >= BANK_AT:
				_head_for_bank(here)
			else:
				_pick_node(here)
		"to_node", "to_bank":
			_still = _still + 1 if here == _last else 0
			_last = here
			if _still > STUCK_TICKS:
				_drop()
				return
			if _state == "to_node" and int(sim.nodes[_node].charges) <= 0:
				_drop()
				return
			var near_end: int = int(sim.REACH) - 100 if _state == "to_node" else int(sim.bank.r) - 100
			if _path.size() == 1 and Vector2(here).distance_to(Vector2(_path[0])) <= near_end:
				_path = []
				if _state == "to_node":
					_send({"c": "gather", "n": _node})
					_state = "gather"
				else:
					_send({"c": "bank"})
					_send({"c": "stop"})
					_state = "idle"
			elif Vector2(here).distance_to(Vector2(_path[0])) <= NEAR:
				_path.pop_front()
				_go()
		"gather":
			if p.node == "":
				_drop()


func _drop() -> void:
	claims.erase(_node)
	_node = ""
	_path = []
	_still = 0
	_state = "idle"


func _pick_node(here: Vector2i) -> void:
	var ids: Array = sim.nodes.keys()
	ids.sort()
	var order: Array = []
	for nid: String in ids:
		var n: Dictionary = sim.nodes[nid]
		if int(n.charges) > 0 and not claims.has(nid):
			order.append([Vector2(here).distance_to(Vector2(n.x, n.z)), nid])
	order.sort()
	for row: Array in order.slice(0, 8):
		var n: Dictionary = sim.nodes[row[1]]
		var path: Array = World.route(here, Vector2i(n.x, n.z))
		if not path.is_empty():
			_node = row[1]
			claims[_node] = id
			_path = path
			_state = "to_node"
			_still = 0
			_go()
			return


func _head_for_bank(here: Vector2i) -> void:
	var path := World.route(here, Vector2i(sim.bank.x, sim.bank.z))
	if path.is_empty():
		return
	_path = path
	_state = "to_bank"
	_still = 0
	_go()


func _go() -> void:
	if not _path.is_empty():
		_send({"c": "goto", "x": _path[0].x, "z": _path[0].y})


func _send(cmd: Dictionary) -> void:
	if via.is_valid():
		via.call(cmd)
		return
	cmd["p"] = id
	cmd["t"] = sim.tick
	sim.apply(cmd)


# ---------------------------------------------------------------- fighting

## True while the fight has the bot's attention.
func _fight(p: Dictionary, here: Vector2i) -> bool:
	var threat := _threat()
	if not threat.is_empty():
		if threat.from != "":
			_grudge = threat.from
			_grudge_until = sim.tick + GRUDGE_TICKS
		if _key != threat.key:
			_key = threat.key
			_answer = _choose(threat)
		# Sent now, the answer is played in this tick's step: the tick it lands on has 1 left.
		var left: int = int(threat.lands) - sim.tick + 1
		if left <= int(_answer.left) and not _answer.done and p.act == "":
			_answer.done = true
			match _answer.what:
				"guard":
					_send({"c": "block", "on": true})
				"dodge":
					var away := Vector2(here - threat.at).normalized().rotated(1.2 if _rng.randi() % 2 == 0 else -1.2)
					_send({"c": "dodge", "dx": roundi(away.x * 1000.0), "dz": roundi(away.y * 1000.0)})
				"deflect":
					_send({"c": "deflect"})
		return true
	_key = ""
	if int(p.bt) >= 0:
		_send({"c": "block", "on": false})
	var foe := ""
	if way.is_valid():
		foe = prey if sim.players.has(prey) else ""
	elif sim.tick < _grudge_until and sim.hostile(id, _grudge) and not sim.safe_now(sim.players[_grudge]) \
			and Vector2(here).distance_to(Vector2(sim.players[_grudge].x, sim.players[_grudge].z)) < CHASE:
		foe = _grudge
	elif hunter:
		foe = _prey()
	if foe != "" and not _dares(foe):
		foe = ""
	if hunter and sim.in_town(p):
		# No fighting in the town: out through the gate, where the others come too.
		_toward(here, World.muster())
		return true
	if foe == "":
		if hunter and (p.going or p.dx != 0 or p.dz != 0):
			_send({"c": "stop"})
		return hunter
	if keys.is_valid() and not _keyed and sim.lock_of(id) != "":
		_keyed = true
		_try_keys()
	if p.act != "":
		return true
	var q: Dictionary = sim.players[foe]
	var d := Vector2(here).distance_to(Vector2(q.x, q.z))
	if d > ENGAGE:
		if p.r != "" and int(p.quiver) > 0 and d > BOW_FROM and d < float(Rules.SHOT.range) - 100.0:
			# An archer stands off and shoots while the foe is not yet on top of it.
			if p.going:
				_send({"c": "stop"})
			if sim.can_act(p) and sim.tick >= _pause and not (beat > 0 and _crowded(foe, sim.tick + sim.windup_ticks("shoot") + int(d) / int(Rules.SHOT.speed))):
				_send({"c": "shoot", "at": foe})
				_pause = sim.tick + 12 + _rng.randi() % 10
		else:
			_toward(here, Vector2i(q.x, q.z))
		return true
	if p.going:
		_send({"c": "stop"})
	if sim.tick < _pause or not sim.can_act(p):
		return true
	var roll := _rng.randi() % 100
	var k := "light"
	if bool(sim.weapon_of(p).heavy):
		k = "slam" if roll < 35 else ("heavy" if roll < 55 else "light")
	elif roll < 35:
		k = "heavy"
	if beat > 0 and _crowded(foe, sim.tick + sim.windup_ticks(k)):
		return true
	_send({"c": "swing", "k": k, "at": foe})
	_pause = sim.tick + sim.windup_ticks(k) + 3 + _rng.randi() % 6
	return true


## Whether a blow or an arrow that lands then comes too soon after another of the crew's on them. If not, it is this one's turn.
func _crowded(foe: String, lands: int) -> bool:
	var last: Array = beats.get(foe, [-1000, id])
	if last[1] != id and lands - int(last[0]) < beat:
		return true
	beats[foe] = [lands, id]
	return false


## Who a hunter goes for: the nearest hostile player who can be hurt, or "".
func _prey() -> String:
	return sim.lock_of(id, 1000000)


## The death zones: a bot with something to lose there (a bag, garlic, or gear that is not the starting kit's) does
## not follow a foe from outside into a full loot region.
func _dares(foe: String) -> bool:
	var p: Dictionary = sim.players[id]
	var q: Dictionary = sim.players[foe]
	if sim.zone_of(q.x, q.z) != "full" or sim.zone_of(p.x, p.z) == "full":
		return true
	return p.bag.is_empty() and int(p.garlic) == 0 and p.w == Rules.KIT.weapon and p.r == Rules.KIT.ranged


## The blow or the arrow that lands on this bot soonest: {key, kind, lands, lead, from, at: Vector2i}, or {}.
func _threat() -> Dictionary:
	var best := {}
	var ids: Array = sim.players.keys()
	ids.sort()
	for other: String in ids:
		var o: Dictionary = sim.players[other]
		if o.tg == id and sim.BLOWS.has(o.act) and (best.is_empty() or int(o.a1) < int(best.lands)):
			best = {"key": "%s %d" % [other, o.a0], "kind": o.act, "lands": o.a1, "lead": int(o.a1) - int(o.a0), "from": other,
				"at": Vector2i(o.x, o.z)}
	for s: Dictionary in sim.shots:
		if s.p == id and (best.is_empty() or int(s.lands) < int(best.lands)):
			best = {"key": "shot %d" % s.id, "kind": "shot", "lands": s.lands, "lead": s.fly, "from": s.by, "at": Vector2i.ZERO}
	return best


## What to do about it and with how many ticks left: right `skill` times in a hundred, else too soon to count.
func _choose(threat: Dictionary) -> Dictionary:
	var win: int = sim.window_ticks(int(threat.lead), false)
	var good := _rng.randi() % 100 < skill
	var spot := _rng.randi() % 100
	var out := {"what": "guard", "left": 1 + spot % win, "done": false}
	match threat.kind:
		"slam":
			# Only a dodge answers a slam: begun inside its safe ticks, or (wrong) so soon that they are over.
			out.what = "dodge"
			out.left = 1 + spot % 3 if good else sim.secs("dodge") + 3
		"shot":
			out.what = "deflect"
			if not good:
				out.left = win + sim.secs("whiff") + 1
		_:
			if not good:
				# A guard raised before the window opens: a plain block, which a heavy blow goes through.
				out.left = win + 2
			elif spot >= 80:
				out.what = "dodge"
				out.left = 1 + spot % 3
	return out


## A light swing and a guard by key, then a swipe (a swing) and a tap (a dodge) on the right of the screen.
func _try_keys() -> void:
	var at: Vector2 = (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size * Vector2(0.8, 0.6)
	var events: Array = []
	for step: Array in [[KEY_J, true], [KEY_F, true], [KEY_F, false]]:
		var key := InputEventKey.new()
		key.keycode = step[0]
		key.pressed = step[1]
		events.append(key)
	for step: Array in [[true, at], [false, at], [true, at], [false, at]]:
		var touch := InputEventScreenTouch.new()
		touch.index = 7
		touch.pressed = step[0]
		touch.position = step[1]
		events.append(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = 7
	drag.position = at + Vector2(-90, 0)
	events.insert(4, drag)
	var taken := 0
	for e: InputEvent in events:
		if keys.call(e):
			taken += 1
	print("WAR input taken=%d of %d" % [taken, events.size()])


## Walk toward a spot, asking the way again every few ticks.
func _toward(here: Vector2i, to: Vector2i) -> void:
	if sim.tick < _repath:
		return
	_repath = sim.tick + 5
	var path: Array = way.call(here, to) if way.is_valid() else World.route(here, to)
	while path.size() > 1 and Vector2(here).distance_to(Vector2(path[0])) <= NEAR:
		path.pop_front()
	if not path.is_empty():
		_send({"c": "goto", "x": path[0].x, "z": path[0].y})

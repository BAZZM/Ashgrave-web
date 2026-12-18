extends RefCounted

## War mode's rules: state and a fixed tick, nothing else. Commands go in stamped with a tick (apply), step() runs one
## tick and returns its events, and the same seed and commands always give the same events. No nodes, no clock, no
## global random numbers, so a server can run this file as it is. Places are whole centimetres.

## The length of one tick in seconds. The only place it is set.
const Tick := preload("res://scripts/combat_tick.gd")
const TICK := Tick.TICK
const VERSION := 1
## Walking, in centimetres a tick.
const SPEED := 55
## How near a node a player must stand to gather from it, in centimetres.
const REACH := 300
const GATHER_TICKS := 20
const BAG_MAX := 12
const NODE_CHARGES := 4
const NODE_BACK_TICKS := 600

var tick := 0
var world_seed := 0
## id -> {name, x, z, dx, dz, going, gx, gz, node, left, bag, bank}
var players := {}
## id -> {x, z, mat, label, kind, charges, back}
var nodes := {}
var bank := {"x": 0, "z": 0, "r": 800}
## A running hash of every tick's events and places: two runs that agree here did the same thing.
var digest := ""
## Says whether a spot (x, z in centimetres) cannot be stood on. Not state: whoever runs the sim gives it.
var blocked := Callable()

var _rng := RandomNumberGenerator.new()
var _queue: Array = []
var _seq := 0
var _node_ids: Array = []


## world: {seed, bank: {x, z, r}, nodes: [{id, x, z, mat, label, kind}]}
func setup(world: Dictionary) -> void:
	tick = 0
	world_seed = int(world.seed)
	_rng.seed = world_seed
	players = {}
	nodes = {}
	_queue = []
	_seq = 0
	digest = ""
	bank = {"x": int(world.bank.x), "z": int(world.bank.z), "r": int(world.bank.r)}
	for n: Dictionary in world.nodes:
		nodes[String(n.id)] = {"x": int(n.x), "z": int(n.z), "mat": String(n.mat), "label": String(n.label), "kind": String(n.kind),
			"charges": NODE_CHARGES, "back": 0}
	_index()


## A command: {t: tick, p: player id, c: "join" | "leave" | "move" | "goto" | "stop" | "gather" | "bank", ...}.
## join {name, x, z}; move {dx, dz} (a direction in thousandths); goto {x, z}; gather {n: node id}.
## It runs in the step of its tick, or the next step when that tick has passed.
func apply(cmd: Dictionary) -> void:
	var c := cmd.duplicate(true)
	c["t"] = maxi(int(c.get("t", tick)), tick)
	c["q"] = _seq
	_seq += 1
	_queue.append(c)


## Run one tick. Returns its events: [{t, e, p, ...}] with e one of joined, left, gathered, gather_end, node_out,
## node_back, banked, refused.
func step() -> Array:
	var ev: Array = []
	var later: Array = []
	for c: Dictionary in _queue:
		if int(c.t) <= tick:
			_run(c, ev)
		else:
			later.append(c)
	_queue = later
	var ids := players.keys()
	ids.sort()
	var line := ""
	for id: String in ids:
		var p: Dictionary = players[id]
		_move(p)
		_gather(id, p, ev)
		line += "%s:%d,%d;" % [id, p.x, p.z]
	for nid: String in _node_ids:
		var n: Dictionary = nodes[nid]
		if int(n.charges) == 0 and int(n.back) <= tick:
			n.charges = NODE_CHARGES
			ev.append({"t": tick, "e": "node_back", "n": nid})
	digest = (digest + JSON.stringify(ev) + line).sha256_text()
	tick += 1
	return ev


func bag_count(id: String) -> int:
	var total := 0
	if players.has(id):
		for m in players[id].bag:
			total += int(players[id].bag[m])
	return total


func bank_count(id: String) -> int:
	var total := 0
	if players.has(id):
		for m in players[id].bank:
			total += int(players[id].bank[m])
	return total


func at_bank(id: String) -> bool:
	return players.has(id) and _dist(players[id], bank) <= int(bank.r)


## The nearest node with something left within reach of the player, or "".
func node_in_reach(id: String) -> String:
	var best := ""
	var best_d := REACH + 1
	if players.has(id):
		for nid: String in _node_ids:
			var d := _dist(players[id], nodes[nid])
			if d < best_d and int(nodes[nid].charges) > 0:
				best = nid
				best_d = d
	return best


func to_dict() -> Dictionary:
	return {"v": VERSION, "tick": tick, "seed": world_seed, "rng": str(_rng.state), "players": players.duplicate(true),
		"nodes": nodes.duplicate(true), "bank": bank.duplicate(), "queue": _queue.duplicate(true), "seq": _seq, "digest": digest}


## True when `d` is a dictionary with every key of `keys`: text under those in `text`, a dictionary under those in
## `dicts`, a number or a bool under the rest.
static func _whole(d: Variant, keys: Array, text: Array, dicts: Array = []) -> bool:
	if not (d is Dictionary and (d as Dictionary).has_all(keys)):
		return false
	for k: String in keys:
		var v: Variant = d[k]
		if k in text:
			if not v is String:
				return false
		elif k in dicts:
			if not v is Dictionary:
				return false
		elif not typeof(v) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL]:
			return false
	return true


## False when d is not a state this version made, or is a damaged one (a key missing or of the wrong kind); the sim
## is then left as it was.
func from_dict(d: Dictionary) -> bool:
	if int(d.get("v", 0)) != VERSION or not (d.get("players") is Dictionary and d.get("nodes") is Dictionary and d.get("bank") is Dictionary):
		return false
	if not _whole(d, ["tick", "seed", "rng", "seq", "digest"], ["rng", "digest"]) or not _whole(d.bank, ["x", "z", "r"], []):
		return false
	for id in d.players:
		if not _whole(d.players[id], ["name", "x", "z", "dx", "dz", "going", "gx", "gz", "node", "left", "bag", "bank"], ["name", "node"], ["bag", "bank"]):
			return false
	for id in d.nodes:
		if not _whole(d.nodes[id], ["x", "z", "mat", "label", "kind", "charges", "back"], ["mat", "label", "kind"]):
			return false
	if not d.get("queue", []) is Array:
		return false
	for c: Variant in d.get("queue", []):
		if not c is Dictionary:
			return false
	tick = int(d.tick)
	world_seed = int(d.seed)
	_rng.seed = world_seed
	_rng.state = String(d.rng).to_int()
	_seq = int(d.seq)
	digest = String(d.digest)
	bank = {"x": int(d.bank.x), "z": int(d.bank.z), "r": int(d.bank.r)}
	players = {}
	for id in d.players:
		var p: Dictionary = d.players[id]
		players[String(id)] = {"name": String(p.name), "x": int(p.x), "z": int(p.z), "dx": int(p.dx), "dz": int(p.dz), "going": bool(p.going),
			"gx": int(p.gx), "gz": int(p.gz), "node": String(p.node), "left": int(p.left), "bag": _counts(p.bag), "bank": _counts(p.bank)}
	nodes = {}
	for id in d.nodes:
		var n: Dictionary = d.nodes[id]
		nodes[String(id)] = {"x": int(n.x), "z": int(n.z), "mat": String(n.mat), "label": String(n.label), "kind": String(n.kind),
			"charges": int(n.charges), "back": int(n.back)}
	_queue = []
	for c: Dictionary in d.get("queue", []):
		var q := c.duplicate(true)
		for k in q:
			if q[k] is float:
				q[k] = int(q[k])
		_queue.append(q)
	_index()
	return true


func _index() -> void:
	_node_ids = nodes.keys()
	_node_ids.sort()


func _counts(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[String(k)] = int(d[k])
	return out


func _run(c: Dictionary, ev: Array) -> void:
	var id := String(c.get("p", ""))
	var what := String(c.get("c", ""))
	if what == "join":
		if id == "" or players.has(id):
			_refuse(ev, id, what, "taken")
			return
		players[id] = {"name": String(c.get("name", id)), "x": int(c.get("x", bank.x)), "z": int(c.get("z", bank.z)), "dx": 0, "dz": 0,
			"going": false, "gx": 0, "gz": 0, "node": "", "left": 0, "bag": {}, "bank": {}}
		ev.append({"t": tick, "e": "joined", "p": id})
		return
	if not players.has(id):
		_refuse(ev, id, what, "no player")
		return
	var p: Dictionary = players[id]
	match what:
		"leave":
			players.erase(id)
			ev.append({"t": tick, "e": "left", "p": id})
		"move":
			var dx := int(c.get("dx", 0))
			var dz := int(c.get("dz", 0))
			var mag := _isqrt(dx * dx + dz * dz)
			if mag > 1000:
				dx = dx * 1000 / mag
				dz = dz * 1000 / mag
			p.dx = dx
			p.dz = dz
			p.going = false
			_end_gather(id, p, ev, "moved")
		"goto":
			p.gx = int(c.get("x", p.x))
			p.gz = int(c.get("z", p.z))
			p.going = true
			p.dx = 0
			p.dz = 0
			_end_gather(id, p, ev, "moved")
		"stop":
			p.dx = 0
			p.dz = 0
			p.going = false
		"gather":
			var nid := String(c.get("n", ""))
			if not nodes.has(nid):
				_refuse(ev, id, what, "no node")
			elif _dist(p, nodes[nid]) > REACH:
				_refuse(ev, id, what, "too far")
			elif int(nodes[nid].charges) <= 0:
				_refuse(ev, id, what, "empty")
			elif bag_count(id) >= BAG_MAX:
				_refuse(ev, id, what, "bag full")
			else:
				p.dx = 0
				p.dz = 0
				p.going = false
				p.node = nid
				p.left = GATHER_TICKS
		"bank":
			if not at_bank(id):
				_refuse(ev, id, what, "too far")
			elif p.bag.is_empty():
				_refuse(ev, id, what, "empty")
			else:
				for m in p.bag:
					p.bank[m] = int(p.bank.get(m, 0)) + int(p.bag[m])
				ev.append({"t": tick, "e": "banked", "p": id, "items": p.bag, "total": bank_count(id)})
				p.bag = {}
		_:
			_refuse(ev, id, what, "unknown")


func _refuse(ev: Array, id: String, what: String, why: String) -> void:
	ev.append({"t": tick, "e": "refused", "p": id, "c": what, "why": why})


func _end_gather(id: String, p: Dictionary, ev: Array, why: String) -> void:
	if p.node != "":
		ev.append({"t": tick, "e": "gather_end", "p": id, "n": p.node, "why": why})
		p.node = ""
		p.left = 0


func _move(p: Dictionary) -> void:
	var mx := 0
	var mz := 0
	if p.going:
		var gx: int = p.gx - p.x
		var gz: int = p.gz - p.z
		var d := _isqrt(gx * gx + gz * gz)
		if d <= SPEED:
			mx = gx
			mz = gz
			p.going = false
		else:
			mx = gx * SPEED / d
			mz = gz * SPEED / d
	else:
		mx = int(p.dx) * SPEED / 1000
		mz = int(p.dz) * SPEED / 1000
	if mx == 0 and mz == 0:
		return
	# Slide along what blocks the way: the whole step, else one axis of it.
	if not _is_blocked(p.x + mx, p.z + mz):
		p.x += mx
		p.z += mz
	elif mx != 0 and not _is_blocked(p.x + mx, p.z):
		p.x += mx
	elif mz != 0 and not _is_blocked(p.x, p.z + mz):
		p.z += mz


func _gather(id: String, p: Dictionary, ev: Array) -> void:
	if p.node == "":
		return
	var n: Dictionary = nodes[p.node]
	if int(n.charges) <= 0:
		_end_gather(id, p, ev, "empty")
		return
	p.left -= 1
	if p.left > 0:
		return
	var got := 1
	# One time in five the node gives a second piece, if the bag has room.
	if _rng.randi() % 5 == 0 and bag_count(id) + 2 <= BAG_MAX:
		got = 2
	n.charges -= 1
	p.bag[n.mat] = int(p.bag.get(n.mat, 0)) + got
	ev.append({"t": tick, "e": "gathered", "p": id, "n": p.node, "mat": n.mat, "count": got})
	if int(n.charges) == 0:
		n.back = tick + NODE_BACK_TICKS + _rng.randi() % 100
		ev.append({"t": tick, "e": "node_out", "n": p.node})
		_end_gather(id, p, ev, "empty")
	elif bag_count(id) >= BAG_MAX:
		_end_gather(id, p, ev, "bag full")
	else:
		p.left = GATHER_TICKS


func _is_blocked(x: int, z: int) -> bool:
	return blocked.is_valid() and bool(blocked.call(x, z))


func _dist(a: Dictionary, b: Dictionary) -> int:
	var dx: int = int(a.x) - int(b.x)
	var dz: int = int(a.z) - int(b.z)
	return _isqrt(dx * dx + dz * dz)


static func _isqrt(n: int) -> int:
	var r := int(sqrt(float(n)))
	while r * r > n:
		r -= 1
	while (r + 1) * (r + 1) <= n:
		r += 1
	return r

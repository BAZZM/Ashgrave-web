extends RefCounted

## War mode's rules: state and a fixed tick, nothing else. Commands go in stamped with a tick (apply), step() runs one
## tick and returns its events, and the same seed and commands always give the same events. No nodes, no clock, no
## global random numbers, so a server can run this file as it is. Places are whole centimetres.

const Tick := preload("res://scripts/combat_tick.gd")
const Tune := preload("res://scripts/combat_tune.gd")
## The length of one tick in seconds: tick combat's (combat_tick.gd), so the war and the duel cannot drift apart.
const TICK := Tick.TICK
## 3: world combat (phase 2): a weapon, the fight's state and the shots in the air. 2: clans, forts, health and
## garlic (phase 3). A version 1 or 2 state still loads; from_dict fills in the rest.
const VERSION := 3
const Rules := preload("res://scripts/war_rules.gd")
## Longer ago than any window: the tick of a dodge or a deflect that never was.
const NEVER := -100000
## The side of a grid cell, and half the thickness of what blocks the way on it.
const CELL := 400
const WALL_HALF := 40
const BLOCK_HALF := 185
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
## id -> {name, x, z, dx, dz, going, gx, gz, node, left, bag, bank, hp, garlic, clan, swing} and the fight's: w and r
## (weapon and ranged weapon, ids of `gear`), act ("" or light, heavy, slam, shoot: winding up; stag: staggered), tg
## (who the blow is for), a0 and a1 (the ticks it began and lands, or the stagger ends), cool (no new action before
## this tick), bt (the tick the guard went up, -1 when down), bo (the tick it came down), dt, ddx, ddz (the tick a
## dodge began, and its way), ft (the tick of the last deflect), touch (the answer came from a touch screen).
var players := {}
## Arrows in the air: [{id, by (a player, "" for a tower), clan, n (the tower's), p (who it is for), lands, fly, dmg}].
var shots: Array = []
## What the weapons do, by item id: {dmg (percent), heavy} and for a ranged one {power (percent)}. Not state: whoever
## runs the sim gives it (war_world.gd reads game/data/items.json). An id it lacks is a plain weapon.
var gear := {}
## id -> {x, z, mat, label, kind, charges, back}
var nodes := {}
var bank := {"x": 0, "z": 0, "r": 800}
## Where clans are founded and joined, in Ballusbag.
var registry := {"x": 0, "z": 0, "r": 0}
## The safe town: no claim near it and no tower shoots into it.
var town := {"x": 0, "z": 0, "r": 0}
## clan id -> {name, leader, members: [player ids], invites: [player ids]}
var clans := {}
## clan id -> {x, z, r, due, store: {material: count}, pieces: {slot: {k, tier, a, b, c, hp, next, job}}}. x, z is the
## banner. A slot is "e|a|b|c" (an edge of the 4 m grid: c = 0 along x at z = 4b, 1 along z at x = 4a), "c|a|b" (a
## cell) or "banner". `next` is the tick a tower may shoot again; `job` is what a workshop is making: {item, left}.
var forts := {}
## sack id -> {x, z, items, until}: what a fallen fort or a broken store dropped.
var sacks := {}
var day_ticks: int = Rules.DAY_TICKS
## A running hash of every tick's events and places: two runs that agree here did the same thing.
var digest := ""
## Says whether a spot (x, z in centimetres) cannot be stood on. Not state: whoever runs the sim gives it.
var blocked := Callable()
## Says whether the land lets something be built on a spot (x, z in centimetres). Not state, as `blocked`.
var buildable := Callable()

var _rng := RandomNumberGenerator.new()
var _queue: Array = []
var _seq := 0
var _node_ids: Array = []
var _clan_seq := 0
var _sack_seq := 0
var _shot_seq := 0
## clan id -> its fort's slots in order, for the loops that must run the same way every time.
var _slots := {}


## world: {seed, bank: {x, z, r}, registry: {x, z, r}, town: {x, z, r}, nodes: [{id, x, z, mat, label, kind}], day_ticks}
func setup(world: Dictionary) -> void:
	tick = 0
	world_seed = int(world.seed)
	_rng.seed = world_seed
	players = {}
	nodes = {}
	_queue = []
	_seq = 0
	digest = ""
	bank = _place(world.bank)
	registry = _place(world.get("registry", {"x": bank.x, "z": bank.z, "r": bank.r}))
	town = _place(world.get("town", {"x": bank.x, "z": bank.z, "r": 0}))
	clans = {}
	forts = {}
	sacks = {}
	_clan_seq = 0
	_sack_seq = 0
	shots = []
	_shot_seq = 0
	if world.has("gear"):
		gear = world.gear
	day_ticks = maxi(int(world.get("day_ticks", Rules.DAY_TICKS)), 10)
	for n: Dictionary in world.nodes:
		nodes[String(n.id)] = {"x": int(n.x), "z": int(n.z), "mat": String(n.mat), "label": String(n.label), "kind": String(n.kind),
			"charges": NODE_CHARGES, "back": 0}
	_index()


## A command: {t: tick, p: player id, c: "join" | "leave" | "move" | "goto" | "stop" | "gather" | "bank", ...}.
## join {name, x, z}; move {dx, dz} (a direction in thousandths); goto {x, z}; gather {n: node id}.
## Clans: clan_found {name} and clan_join {clan} at the registry; clan_invite {who} by the leader; clan_leave.
## Forts: claim {x, z} plants the clan's banner; build {k, tier, a, b, o} (o: an edge's turn, 0 along x, 1 along z; on a piece of the same kind and a lower
## tier it is an upgrade); take_down {n: slot}; deposit {m, n} (the whole bag without m); withdraw {m, n};
## make {item} at a workshop; hit_piece {clan, n: slot, how}; loot {n: sack id}.
## Fighting: swing {k: light | heavy | slam, at: who (else the nearest hostile in Rules.FIGHT.lock)}; block {on, touch};
## dodge {dx, dz}; deflect {touch}; shoot {at}. join may name a weapon and a ranged weapon {w, r}.
## It runs in the step of its tick, or the next step when that tick has passed.
func apply(cmd: Dictionary) -> void:
	var c := cmd.duplicate(true)
	c["t"] = maxi(int(c.get("t", tick)), tick)
	c["q"] = _seq
	_seq += 1
	_queue.append(c)


## Run one tick. Returns its events: [{t, e, p, ...}] with e one of joined, left, gathered, gather_end, node_out,
## node_back, banked, refused, clan_founded, clan_invited, clan_joined, clan_left, clan_ended, claimed, built,
## piece_hit, piece_gone, deposited, withdrew, make_begun, made, shot, downed, upkeep, fort_fell, sack_gone, looted, and
## the fight's: swing {p, at, k, w, lands}, struck, blocked, parried {p, by, k, left, win, perfect, stag}, dodged,
## whiffed, block, dodge, deflect, aim, shot {id, by or clan and n, p, lands, fly, dmg}, shot_hit, deflected
## {p, id, by, left, win, perfect}, shot_end. `p` is who did it in swing, aim, block, dodge and deflect; in the rest
## `p` is who it happened to and `by` who did it.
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
		_move(id, p)
		_gather(id, p, ev)
	for id: String in ids:
		_fight(id, players[id], ev)
	_shots_tick(ev)
	for id: String in ids:
		var p: Dictionary = players[id]
		if int(p.hp) < Rules.HP_MAX and in_town(p):
			# Ballusbag is safe: a hurt player is whole again there.
			p.hp = Rules.HP_MAX
		line += "%s:%d,%d,%d;" % [id, p.x, p.z, p.hp]
	for nid: String in _node_ids:
		var n: Dictionary = nodes[nid]
		if int(n.charges) == 0 and int(n.back) <= tick:
			n.charges = NODE_CHARGES
			ev.append({"t": tick, "e": "node_back", "n": nid})
	_forts_tick(ev)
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
		"nodes": nodes.duplicate(true), "bank": bank.duplicate(), "queue": _queue.duplicate(true), "seq": _seq, "digest": digest,
		"registry": registry.duplicate(), "town": town.duplicate(), "clans": clans.duplicate(true), "forts": forts.duplicate(true),
		"sacks": sacks.duplicate(true), "day": day_ticks, "cseq": _clan_seq, "sseq": _sack_seq, "shots": shots.duplicate(true),
		"shseq": _shot_seq}


## False when d is not a state this version or an older one made; the sim is then left as it was. `world` (as for setup)
## gives a phase 1 state what it lacks: the registry, the town, and the nodes as they are placed now.
func from_dict(d: Dictionary, world := {}) -> bool:
	var v := int(d.get("v", 0))
	if v < 1 or v > VERSION or not (d.get("players") is Dictionary and d.get("nodes") is Dictionary and d.get("bank") is Dictionary):
		return false
	tick = int(d.tick)
	world_seed = int(d.seed)
	_rng.seed = world_seed
	_rng.state = String(d.rng).to_int()
	_seq = int(d.seq)
	digest = String(d.digest)
	bank = _place(d.bank)
	registry = _place(d.get("registry", world.get("registry", {"x": bank.x, "z": bank.z, "r": bank.r})))
	town = _place(d.get("town", world.get("town", {"x": bank.x, "z": bank.z, "r": 0})))
	clans = _ints(d.get("clans", {}))
	forts = _ints(d.get("forts", {}))
	sacks = _ints(d.get("sacks", {}))
	day_ticks = maxi(int(d.get("day", Rules.DAY_TICKS)), 10)
	_clan_seq = int(d.get("cseq", 0))
	_sack_seq = int(d.get("sseq", 0))
	shots = _ints(d.get("shots", []))
	_shot_seq = int(d.get("shseq", 0))
	if world.has("gear"):
		gear = world.gear
	players = {}
	for id in d.players:
		var p: Dictionary = d.players[id]
		players[String(id)] = {"name": String(p.name), "x": int(p.x), "z": int(p.z), "dx": int(p.dx), "dz": int(p.dz), "going": bool(p.going),
			"gx": int(p.gx), "gz": int(p.gz), "node": String(p.node), "left": int(p.left), "bag": _counts(p.bag), "bank": _counts(p.bank),
			"hp": int(p.get("hp", Rules.HP_MAX)), "garlic": int(p.get("garlic", Rules.CLAN.start_garlic)), "clan": String(p.get("clan", "")),
			"swing": int(p.get("swing", 0)), "w": String(p.get("w", Rules.KIT.weapon)), "r": String(p.get("r", Rules.KIT.ranged)),
			"act": String(p.get("act", "")), "tg": String(p.get("tg", "")), "a0": int(p.get("a0", 0)), "a1": int(p.get("a1", 0)),
			"cool": int(p.get("cool", 0)), "bt": int(p.get("bt", -1)), "bo": int(p.get("bo", NEVER)), "dt": int(p.get("dt", NEVER)),
			"ddx": int(p.get("ddx", 0)), "ddz": int(p.get("ddz", 0)), "ft": int(p.get("ft", NEVER)), "touch": bool(p.get("touch", false))}
	nodes = {}
	for id in d.nodes:
		var n: Dictionary = d.nodes[id]
		nodes[String(id)] = {"x": int(n.x), "z": int(n.z), "mat": String(n.mat), "label": String(n.label), "kind": String(n.kind),
			"charges": int(n.charges), "back": int(n.back)}
	if v == 1:
		for n: Dictionary in world.get("nodes", []):
			var old: Dictionary = nodes.get(String(n.id), {"charges": NODE_CHARGES, "back": 0})
			nodes[String(n.id)] = {"x": int(n.x), "z": int(n.z), "mat": String(n.mat), "label": String(n.label), "kind": String(n.kind),
				"charges": int(old.charges), "back": int(old.back)}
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
	_slots = {}
	for clan: String in forts:
		_reindex(clan)


func _place(d: Dictionary) -> Dictionary:
	return {"x": int(d.x), "z": int(d.z), "r": int(d.r)}


## A copy of what JSON gave back, with every number whole again.
func _ints(v: Variant) -> Variant:
	if v is float:
		return int(v)
	if v is Dictionary:
		var out := {}
		for k in v:
			out[String(k)] = _ints(v[k])
		return out
	if v is Array:
		var list: Array = []
		for x in v:
			list.append(_ints(x))
		return list
	return v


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
			"going": false, "gx": 0, "gz": 0, "node": "", "left": 0, "bag": {}, "bank": {}, "hp": Rules.HP_MAX, "garlic": Rules.CLAN.start_garlic,
			"clan": "", "swing": 0, "w": String(c.get("w", Rules.KIT.weapon)), "r": String(c.get("r", Rules.KIT.ranged)), "act": "", "tg": "",
			"a0": 0, "a1": 0, "cool": 0, "bt": -1, "bo": NEVER, "dt": NEVER, "ddx": 0, "ddz": 0, "ft": NEVER, "touch": false}
		ev.append({"t": tick, "e": "joined", "p": id})
		return
	if not players.has(id):
		_refuse(ev, id, what, "no player")
		return
	var p: Dictionary = players[id]
	match what:
		"leave":
			_clan_drop(id, ev)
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
			if not (_FORT_CMDS.has(what) or _FIGHT_CMDS.has(what)):
				_refuse(ev, id, what, "unknown")
				return
			var why: String = call("_c_" + what, id, p, c, ev)
			if why != "":
				_refuse(ev, id, what, why)


func _refuse(ev: Array, id: String, what: String, why: String) -> void:
	ev.append({"t": tick, "e": "refused", "p": id, "c": what, "why": why})


func _end_gather(id: String, p: Dictionary, ev: Array, why: String) -> void:
	if p.node != "":
		ev.append({"t": tick, "e": "gather_end", "p": id, "n": p.node, "why": why})
		p.node = ""
		p.left = 0


func _move(id: String, p: Dictionary) -> void:
	var mx := 0
	var mz := 0
	if p.act != "" or int(p.bt) >= 0:
		# Winding up, staggered or behind the guard: the feet stay where they are.
		return
	if tick - int(p.dt) < Tick.ticks(float(Rules.FIGHT.dodge)):
		mx = int(p.ddx) * int(Rules.FIGHT.dodge_speed) / 1000
		mz = int(p.ddz) * int(Rules.FIGHT.dodge_speed) / 1000
	elif p.going:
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
	if not _is_blocked(p.x + mx, p.z + mz, p.clan):
		p.x += mx
		p.z += mz
	elif mx != 0 and not _is_blocked(p.x + mx, p.z, p.clan):
		p.x += mx
	elif mz != 0 and not _is_blocked(p.x, p.z + mz, p.clan):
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


## Whether a player of this clan ("" for none) cannot stand there: the land, or a fort's piece.
func _is_blocked(x: int, z: int, clan := "") -> bool:
	return (blocked.is_valid() and bool(blocked.call(x, z))) or fort_blocks(x, z, clan)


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


# ---------------------------------------------------------------- clans and forts (phase 3)

const _FORT_CMDS := ["clan_found", "clan_invite", "clan_join", "clan_leave", "claim", "build", "take_down", "deposit", "withdraw", "make",
	"hit_piece", "loot"]


func at_registry(id: String) -> bool:
	return players.has(id) and _dist(players[id], registry) <= int(registry.r)


## The player's fort, or {} when the player has no clan or the clan no fort.
func fort_of(id: String) -> Dictionary:
	return forts.get(players[id].clan, {}) if players.has(id) else {}


static func slot_of(k: String, a: int, b: int, c: int) -> String:
	match String(Rules.PIECES[k].kind):
		"edge":
			return "e|%d|%d|%d" % [a, b, c]
		"cell":
			return "c|%d|%d" % [a, b]
	return "banner"


## The middle of a piece, {x, z} in centimetres.
static func piece_at(f: Dictionary, pc: Dictionary) -> Dictionary:
	match String(Rules.PIECES[pc.k].kind):
		"edge":
			if int(pc.c) == 0:
				return {"x": int(pc.a) * CELL + CELL / 2, "z": int(pc.b) * CELL}
			return {"x": int(pc.a) * CELL, "z": int(pc.b) * CELL + CELL / 2}
		"cell":
			return {"x": int(pc.a) * CELL + CELL / 2, "z": int(pc.b) * CELL + CELL / 2}
	return {"x": int(f.x), "z": int(f.z)}


static func hp_max(k: String, tier: String) -> int:
	return int(Rules.TIERS[tier].hp) * int(Rules.PIECES[k].hp) / 100


## What a piece costs: {material or group: count}.
static func cost_of(k: String, tier: String) -> Dictionary:
	var out := {}
	for m: String in Rules.TIERS[tier].cost:
		out[m] = int(Rules.TIERS[tier].cost[m]) * int(Rules.PIECES[k].units)
	return out


## How much of a material or a group (Rules.GROUPS) there is in the pools together.
static func have(pools: Array, key: String) -> int:
	var total := 0
	for pool: Dictionary in pools:
		for m: String in Rules.GROUPS.get(key, [key]):
			total += int(pool.get(m, 0))
	return total


## Whether a piece of the fort stands in the way at (x, z) for a player of this clan. A gate lets its own clan through.
func fort_blocks(x: int, z: int, clan: String) -> bool:
	for fc: String in forts:
		var f: Dictionary = forts[fc]
		var reach := int(f.r) + CELL
		if absi(x - int(f.x)) > reach or absi(z - int(f.z)) > reach:
			continue
		for slot: String in f.pieces:
			if _piece_blocks(f.pieces[slot], x, z, fc == clan):
				return true
	return false


func _piece_blocks(pc: Dictionary, x: int, z: int, own: bool) -> bool:
	match String(Rules.PIECES[pc.k].kind):
		"edge":
			# Along the edge (u) and across it (w), from its middle.
			var u := x - (int(pc.a) * CELL + CELL / 2)
			var w := z - int(pc.b) * CELL
			if int(pc.c) == 1:
				u = z - (int(pc.b) * CELL + CELL / 2)
				w = x - int(pc.a) * CELL
			if absi(w) >= WALL_HALF or absi(u) >= CELL / 2 + WALL_HALF:
				return false
			return not (pc.k == "gate" and own and absi(u) < 70)
		"cell":
			return absi(x - (int(pc.a) * CELL + CELL / 2)) < BLOCK_HALF and absi(z - (int(pc.b) * CELL + CELL / 2)) < BLOCK_HALF
	return false


## "" when the player may plant the clan's banner at (x, z), else why not.
func claim_why(id: String, x: int, z: int) -> String:
	if not players.has(id):
		return "No player"
	var p: Dictionary = players[id]
	var spot := {"x": x, "z": z}
	var r: int = Rules.CLAIM.r
	if p.clan == "":
		return "Found or join a clan first"
	if forts.has(p.clan):
		return "Your clan has a fort already"
	if _dist(p, spot) > Rules.USE_REACH:
		return "Too far away"
	if _dist(spot, town) < int(town.r) + int(Rules.CLAIM.town_gap) + r:
		return "Too near Ballusbag"
	for fc: String in forts:
		if _dist(spot, forts[fc]) < r + int(forts[fc].r) + int(Rules.CLAIM.gap):
			return "Too near another clan's claim"
	for nid: String in _node_ids:
		if _dist(spot, nodes[nid]) < r + int(Rules.CLAIM.node_gap):
			return "Too near a gathering spot"
	if not _can_build_on(x, z):
		return "The ground there cannot be built on"
	if not _take(cost_of("banner", "timber"), [p.bag], true):
		return "Needs %s in your bag" % cost_text(cost_of("banner", "timber"))
	return ""


## "" when the player may build the piece (or raise a standing one to this tier), else why not.
func build_why(id: String, k: String, tier: String, a: int, b: int, c: int) -> String:
	if not players.has(id):
		return "No player"
	var p: Dictionary = players[id]
	if not (Rules.PIECES.has(k) and Rules.TIERS.has(tier)):
		return "No such piece"
	if p.clan == "":
		return "Found or join a clan first"
	if not forts.has(p.clan):
		return "Plant your clan's banner first"
	var f: Dictionary = forts[p.clan]
	if _dist(p, f) > int(f.r):
		return "Stand inside your claim"
	var slot := slot_of(k, a, b, c)
	var pc := {"k": k, "tier": tier, "a": a, "b": b, "c": c}
	if f.pieces.has(slot):
		var old: Dictionary = f.pieces[slot]
		if old.k != k or Rules.TIER_ORDER.find(tier) <= Rules.TIER_ORDER.find(old.tier):
			return "Something is built there"
	else:
		if f.pieces.size() >= int(Rules.FORT.max_pieces):
			return "No more room: %d pieces at most" % Rules.FORT.max_pieces
		var most := int(Rules.PIECES[k].max)
		if most > 0 and _count(f, k) >= most:
			return "A fort has %d of those at most" % most
		var at := piece_at(f, pc)
		if _dist(at, f) > int(f.r):
			return "Outside your claim"
		var kind := String(Rules.PIECES[k].kind)
		if kind == "cell" and _piece_blocks(pc, f.x, f.z, false):
			return "Leave room round the banner"
		var half := CELL / 2 - 10
		var feet: Array = [[0, 0], [-half, -half], [half, -half], [-half, half], [half, half]]
		if kind == "edge":
			feet = [[0, 0], [-half, 0], [half, 0]] if c == 0 else [[0, 0], [0, -half], [0, half]]
		for o: Array in feet:
			if not _can_build_on(int(at.x) + int(o[0]), int(at.z) + int(o[1])):
				return "The ground there cannot be built on"
		for other: String in players:
			if _piece_blocks(pc, players[other].x, players[other].z, false):
				return "Someone is standing there"
	if not _take(cost_of(k, tier), _pools(p, f), true):
		return "Needs %s" % cost_text(cost_of(k, tier))
	return ""


## A cost in words: "4 logs".
static func cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for m: String in cost:
		parts.append("%d %s" % [cost[m], {"log": "logs", "stone": "Delf stone", "iron_ore": "iron ore"}.get(m, m)])
	return ", ".join(parts)


## The slot of the player's own fort's nearest piece of this kind within reach, or "".
func own_piece_near(id: String, k: String, reach: int = Rules.USE_REACH) -> String:
	var f := fort_of(id)
	var best := ""
	var best_d := reach + 1
	if not f.is_empty():
		for slot: String in _slots[players[id].clan]:
			var d := _dist(players[id], piece_at(f, f.pieces[slot]))
			if f.pieces[slot].k == k and d < best_d:
				best = slot
				best_d = d
	return best


## [clan, slot] of the nearest piece within reach of the player (theirs: their own clan's only; else another's), or [].
func piece_near(id: String, theirs: bool, reach: int) -> Array:
	var best: Array = []
	var best_d := reach + 1
	if players.has(id):
		var clans_in_order: Array = forts.keys()
		clans_in_order.sort()
		for fc: String in clans_in_order:
			if (fc == players[id].clan) != theirs:
				continue
			for slot: String in _slots[fc]:
				var d := _dist(players[id], piece_at(forts[fc], forts[fc].pieces[slot]))
				if d < best_d:
					best = [fc, slot]
					best_d = d
	return best


## The nearest sack within reach of the player, or "".
func sack_near(id: String) -> String:
	var best := ""
	var best_d: int = Rules.USE_REACH + 1
	if players.has(id):
		var ids: Array = sacks.keys()
		ids.sort()
		for sid: String in ids:
			var d := _dist(players[id], sacks[sid])
			if d < best_d:
				best = sid
				best_d = d
	return best


## What the fort owes a day.
func upkeep_of(f: Dictionary) -> Dictionary:
	var out := {}
	var times: int = (f.pieces.size() + int(Rules.UPKEEP.per) - 1) / int(Rules.UPKEEP.per)
	for m: String in Rules.UPKEEP.cost:
		out[m] = int(Rules.UPKEEP.cost[m]) * times
	return out


## Hurt a piece with a kind of damage (Rules.DAMAGE). The way in for cannons (phase 4). Returns the damage done.
func damage_piece(clan: String, slot: String, how: String, by: String, ev: Array) -> int:
	var f: Dictionary = forts[clan]
	var pc: Dictionary = f.pieces[slot]
	var dmg := int(Rules.DAMAGE[how][pc.tier])
	if dmg <= 0:
		return 0
	pc.hp = maxi(int(pc.hp) - dmg, 0)
	ev.append({"t": tick, "e": "piece_hit", "clan": clan, "n": slot, "how": how, "p": by, "hp": pc.hp})
	if int(pc.hp) == 0:
		_piece_gone(clan, slot, "broken", ev)
	return dmg


func _can_build_on(x: int, z: int) -> bool:
	return not buildable.is_valid() or bool(buildable.call(x, z))


func _count(f: Dictionary, k: String) -> int:
	var n := 0
	for slot: String in f.pieces:
		if f.pieces[slot].k == k:
			n += 1
	return n


## What a builder pays from: the bag, then the clan store when the fort has one standing.
func _pools(p: Dictionary, f: Dictionary) -> Array:
	return [p.bag, f.store] if _count(f, "store") > 0 else [p.bag]


## Take a cost from the pools in order (dry: only say whether they hold it). Nothing is taken unless all of it is there.
func _take(cost: Dictionary, pools: Array, dry := false) -> bool:
	for key: String in cost:
		if have(pools, key) < int(cost[key]):
			return false
	if dry:
		return true
	for key: String in cost:
		var left := int(cost[key])
		for pool: Dictionary in pools:
			for m: String in Rules.GROUPS.get(key, [key]):
				var n := mini(left, int(pool.get(m, 0)))
				if n > 0:
					left -= n
					_add(pool, m, -n)
	return true


func _add(pool: Dictionary, m: String, n: int) -> void:
	var now := int(pool.get(m, 0)) + n
	if now > 0:
		pool[m] = now
	else:
		pool.erase(m)


func _reindex(clan: String) -> void:
	if not forts.has(clan):
		_slots.erase(clan)
		return
	var list: Array = forts[clan].pieces.keys()
	list.sort()
	_slots[clan] = list


func _c_clan_found(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var name := String(c.get("name", "")).strip_edges().left(int(Rules.CLAN.name_max))
	if p.clan != "":
		return "You are in a clan already"
	if not at_registry(id):
		return "Go to the clan registry in Ballusbag"
	if name == "":
		return "The clan needs a name"
	for cid: String in clans:
		if String(clans[cid].name).to_lower() == name.to_lower():
			return "That name is taken"
	if int(p.garlic) < int(Rules.CLAN.found_cost):
		return "Founding a clan costs %d garlic" % Rules.CLAN.found_cost
	p.garlic -= int(Rules.CLAN.found_cost)
	_clan_seq += 1
	var cid := "c%d" % _clan_seq
	clans[cid] = {"name": name, "leader": id, "members": [id], "invites": []}
	p.clan = cid
	ev.append({"t": tick, "e": "clan_founded", "p": id, "clan": cid, "name": name})
	return ""


func _c_clan_invite(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var who := String(c.get("who", ""))
	if p.clan == "" or clans[p.clan].leader != id:
		return "Only a clan's leader invites"
	if not players.has(who) or players[who].clan == p.clan:
		return "Nobody to invite"
	if not clans[p.clan].invites.has(who):
		clans[p.clan].invites.append(who)
		ev.append({"t": tick, "e": "clan_invited", "p": id, "clan": p.clan, "who": who})
	return ""


func _c_clan_join(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var cid := String(c.get("clan", ""))
	if p.clan != "":
		return "You are in a clan already"
	if not at_registry(id):
		return "Go to the clan registry in Ballusbag"
	if not clans.has(cid):
		return "No such clan"
	if not clans[cid].invites.has(id):
		return "The clan's leader has not invited you"
	if clans[cid].members.size() >= int(Rules.CLAN.cap):
		return "The clan is full"
	clans[cid].invites.erase(id)
	clans[cid].members.append(id)
	p.clan = cid
	ev.append({"t": tick, "e": "clan_joined", "p": id, "clan": cid})
	return ""


func _c_clan_leave(id: String, p: Dictionary, _c: Dictionary, ev: Array) -> String:
	if p.clan == "":
		return "You are in no clan"
	_clan_drop(id, ev)
	return ""


## Take a player out of their clan. The next member leads; a clan nobody is left in ends, and its fort falls.
func _clan_drop(id: String, ev: Array) -> void:
	var cid := String(players[id].clan)
	for other: String in clans:
		clans[other].invites.erase(id)
	if cid == "":
		return
	var clan: Dictionary = clans[cid]
	clan.members.erase(id)
	players[id].clan = ""
	ev.append({"t": tick, "e": "clan_left", "p": id, "clan": cid})
	if clan.members.is_empty():
		if forts.has(cid):
			_fort_fall(cid, "abandoned", "", ev)
		clans.erase(cid)
		ev.append({"t": tick, "e": "clan_ended", "clan": cid})
	elif clan.leader == id:
		clan.leader = clan.members[0]


func _c_claim(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var x := int(c.get("x", p.x))
	var z := int(c.get("z", p.z))
	var why := claim_why(id, x, z)
	if why != "":
		return why
	_take(cost_of("banner", "timber"), [p.bag])
	forts[p.clan] = {"x": x, "z": z, "r": int(Rules.CLAIM.r), "due": tick + day_ticks, "store": {},
		"pieces": {"banner": {"k": "banner", "tier": "timber", "a": 0, "b": 0, "c": 0, "hp": hp_max("banner", "timber")}}}
	_reindex(p.clan)
	ev.append({"t": tick, "e": "claimed", "p": id, "clan": p.clan, "x": x, "z": z})
	return ""


func _c_build(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var k := String(c.get("k", ""))
	var tier := String(c.get("tier", "timber"))
	var a := int(c.get("a", 0))
	var b := int(c.get("b", 0))
	var edge := int(c.get("o", 0))
	var why := build_why(id, k, tier, a, b, edge)
	if why != "":
		return why
	var f: Dictionary = forts[p.clan]
	_take(cost_of(k, tier), _pools(p, f))
	var slot := slot_of(k, a, b, edge)
	var pc := {"k": k, "tier": tier, "a": a, "b": b, "c": edge, "hp": hp_max(k, tier)}
	if k == "banner":
		pc.a = 0
		pc.b = 0
		pc.c = 0
	if f.pieces.has(slot) and f.pieces[slot].has("job"):
		pc["job"] = f.pieces[slot].job
	if k == "tower":
		pc["next"] = tick + int(Rules.TOWER.every)
	f.pieces[slot] = pc
	_reindex(p.clan)
	ev.append({"t": tick, "e": "built", "p": id, "clan": p.clan, "n": slot, "k": k, "tier": tier})
	return ""


func _c_take_down(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var f := fort_of(id)
	var slot := String(c.get("n", ""))
	if f.is_empty() or not f.pieces.has(slot):
		return "Nothing of your clan's there"
	if _dist(p, f) > int(f.r):
		return "Stand inside your claim"
	var pc: Dictionary = f.pieces[slot]
	if pc.k == "banner":
		return "The banner stays while the fort stands"
	if pc.k == "store" and not f.store.is_empty():
		return "Empty the store first"
	# What is left of its materials goes back to the store, if one stands.
	if _count(f, "store") > 0 and pc.k != "store":
		var cost := cost_of(pc.k, pc.tier)
		for m: String in cost:
			var back := int(cost[m]) * int(pc.hp) / hp_max(pc.k, pc.tier)
			if back > 0:
				_add(f.store, Rules.GROUPS.get(m, [m])[0], back)
	_piece_gone(p.clan, slot, "taken", ev)
	return ""


func _c_deposit(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var f := fort_of(id)
	if f.is_empty() or own_piece_near(id, "store") == "":
		return "Stand by your clan's store"
	var items := {}
	if c.has("m"):
		var n := mini(int(c.get("n", 1)), int(p.bag.get(String(c.m), 0)))
		if n > 0:
			items[String(c.m)] = n
	else:
		items = p.bag.duplicate()
	if items.is_empty():
		return "Nothing to put in"
	for m: String in items:
		_add(p.bag, m, -int(items[m]))
		_add(f.store, m, int(items[m]))
	ev.append({"t": tick, "e": "deposited", "p": id, "clan": p.clan, "items": items})
	return ""


func _c_withdraw(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var f := fort_of(id)
	var m := String(c.get("m", ""))
	if f.is_empty() or own_piece_near(id, "store") == "":
		return "Stand by your clan's store"
	var n := mini(mini(int(c.get("n", 1)), int(f.store.get(m, 0))), BAG_MAX - bag_count(id))
	if n <= 0:
		return "None to take, or the bag is full"
	_add(f.store, m, -n)
	_add(p.bag, m, n)
	ev.append({"t": tick, "e": "withdrew", "p": id, "clan": p.clan, "items": {m: n}})
	return ""


func _c_make(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var f := fort_of(id)
	var item := String(c.get("item", ""))
	if not Rules.RECIPES.has(item):
		return "Nothing of that name is made here"
	var slot := "" if f.is_empty() else own_piece_near(id, "workshop")
	if slot == "":
		return "Stand by your clan's workshop"
	if f.pieces[slot].has("job"):
		return "The workshop is busy"
	if _count(f, "store") == 0:
		return "The clan needs a store first"
	if not _take(Rules.RECIPES[item]["in"], [f.store]):
		return "The store needs %s" % cost_text(Rules.RECIPES[item]["in"])
	f.pieces[slot]["job"] = {"item": item, "left": int(Rules.RECIPES[item].ticks)}
	ev.append({"t": tick, "e": "make_begun", "p": id, "clan": p.clan, "n": slot, "item": item})
	return ""


func _c_hit_piece(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var clan := String(c.get("clan", ""))
	var slot := String(c.get("n", ""))
	var how := String(c.get("how", "hand"))
	if not (forts.has(clan) and forts[clan].pieces.has(slot)):
		return "Nothing there"
	if clan == p.clan:
		return "That is your own clan's"
	if not Rules.HIT.by_command.has(how):
		return "Nothing to hit it with"
	if _dist(p, piece_at(forts[clan], forts[clan].pieces[slot])) > int(Rules.HIT.reach):
		return "Too far away"
	if tick < int(p.swing):
		return "Too soon"
	p.swing = tick + int(Rules.HIT.every)
	if damage_piece(clan, slot, how, id, ev) == 0:
		return "Too tough to hack at"
	return ""


func _c_loot(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var sid := String(c.get("n", ""))
	if not sacks.has(sid):
		return "Nothing there"
	if _dist(p, sacks[sid]) > Rules.USE_REACH:
		return "Too far away"
	var items: Dictionary = sacks[sid].items
	var got := {}
	var mats: Array = items.keys()
	mats.sort()
	for m: String in mats:
		var n := mini(int(items[m]), BAG_MAX - bag_count(id))
		if n > 0:
			_add(items, m, -n)
			_add(p.bag, m, n)
			got[m] = n
	if got.is_empty():
		return "The bag is full"
	ev.append({"t": tick, "e": "looted", "p": id, "n": sid, "items": got})
	if items.is_empty():
		sacks.erase(sid)
		ev.append({"t": tick, "e": "sack_gone", "n": sid})
	return ""


## A piece goes (broken, decay, taken). A store spills what it held; the banner takes the fort with it.
func _piece_gone(clan: String, slot: String, why: String, ev: Array) -> void:
	var f: Dictionary = forts[clan]
	var pc: Dictionary = f.pieces[slot]
	if pc.k == "banner":
		_fort_fall(clan, why, slot, ev)
		return
	var at := piece_at(f, pc)
	f.pieces.erase(slot)
	_reindex(clan)
	ev.append({"t": tick, "e": "piece_gone", "clan": clan, "n": slot, "k": pc.k, "why": why})
	if pc.k == "store" and _count(f, "store") == 0:
		_drop_sack(at, f.store, ev)
		f.store = {}


## The fort falls: the claim is free again, the pieces are gone and what the store held lies in a sack.
func _fort_fall(clan: String, why: String, _slot: String, ev: Array) -> void:
	var f: Dictionary = forts[clan]
	var sack := _drop_sack(f, f.store, ev)
	forts.erase(clan)
	_reindex(clan)
	ev.append({"t": tick, "e": "fort_fell", "clan": clan, "why": why, "x": f.x, "z": f.z, "pieces": f.pieces.size(), "sack": sack})


func _drop_sack(at: Dictionary, items: Dictionary, ev: Array) -> String:
	if items.is_empty():
		return ""
	_sack_seq += 1
	var sid := "s%d" % _sack_seq
	sacks[sid] = {"x": int(at.x), "z": int(at.z), "items": items.duplicate(), "until": tick + int(Rules.SACK_TICKS)}
	ev.append({"t": tick, "e": "sack", "n": sid, "x": int(at.x), "z": int(at.z), "items": items.duplicate()})
	return sid


## One tick of every fort, in the order of the clans' ids: towers shoot, workshops work, upkeep falls due.
func _forts_tick(ev: Array) -> void:
	var order: Array = forts.keys()
	order.sort()
	for clan: String in order:
		var f: Dictionary = forts[clan]
		for slot: String in _slots[clan]:
			var pc: Dictionary = f.pieces[slot]
			if pc.k == "tower" and tick >= int(pc.get("next", 0)) and int(f.store.get("arrow", 0)) > 0:
				_tower_shoot(clan, f, slot, pc, ev)
			elif pc.has("job"):
				pc.job.left = int(pc.job.left) - 1
				if int(pc.job.left) <= 0:
					var out: Dictionary = Rules.RECIPES[pc.job.item].out
					for m: String in out:
						_add(f.store, m, int(out[m]))
					ev.append({"t": tick, "e": "made", "clan": clan, "n": slot, "item": pc.job.item, "items": out})
					pc.erase("job")
		if forts.has(clan) and tick >= int(f.due):
			_upkeep(clan, f, ev)
	var sids: Array = sacks.keys()
	sids.sort()
	for sid: String in sids:
		if tick >= int(sacks[sid].until):
			sacks.erase(sid)
			ev.append({"t": tick, "e": "sack_gone", "n": sid})


## A tower looses an arrow from the store at the nearest player in range who is not of the clan and not in the town.
func _tower_shoot(clan: String, f: Dictionary, slot: String, pc: Dictionary, ev: Array) -> void:
	var at := piece_at(f, pc)
	var target := ""
	var best: int = int(Rules.TOWER.range) + 1
	var ids: Array = players.keys()
	ids.sort()
	for id: String in ids:
		var p: Dictionary = players[id]
		var d := _dist(p, at)
		if p.clan != clan and d < best and _dist(p, town) > int(town.r):
			target = id
			best = d
	if target == "":
		return
	pc["next"] = tick + int(Rules.TOWER.every)
	_add(f.store, "arrow", -1)
	_loose({"by": "", "clan": clan, "n": slot, "p": target, "dmg": int(Rules.TOWER.dmg), "arrows": int(f.store.get("arrow", 0))}, best, ev)


## The day's upkeep: paid from the store, or every piece loses a share of its full health (the banner last of all).
func _upkeep(clan: String, f: Dictionary, ev: Array) -> void:
	f.due = int(f.due) + day_ticks
	var need := upkeep_of(f)
	if _count(f, "store") > 0 and _take(need, [f.store]):
		ev.append({"t": tick, "e": "upkeep", "clan": clan, "paid": true, "items": need})
		return
	ev.append({"t": tick, "e": "upkeep", "clan": clan, "paid": false, "items": need})
	var list: Array = _slots[clan].duplicate()
	list.erase("banner")
	list.append("banner")
	for slot: String in list:
		var pc: Dictionary = f.pieces[slot]
		pc.hp = maxi(int(pc.hp) - hp_max(pc.k, pc.tier) * int(Rules.UPKEEP.decay) / 100, 0)
		if int(pc.hp) == 0:
			_piece_gone(clan, slot, "decay", ev)


# ---------------------------------------------------------------- fighting in the world (phase 2)
# Every time here is a whole number of ticks made by combat_tick.gd from the seconds in Rules.FIGHT. A blow begun on
# tick t lands on Tick.impact_tick(t, windup). An answer counts its ticks to the landing as the duel does: played in
# the landing tick it has 1 left, which is the perfect parry; the plain window is the last `win` ticks.

const _FIGHT_CMDS := ["swing", "block", "dodge", "deflect", "shoot"]
const BLOWS := ["light", "heavy", "slam"]


## The windup of a blow or a shot in ticks. A light swing is tick combat's player-against-player windup.
static func windup_ticks(k: String) -> int:
	return Tick.pvp_windup_ticks() if k == "light" else Tick.ticks(float(Rules.FIGHT.windup[k]))


## The parry (or deflect) window in ticks against something that takes `lead` ticks to land.
static func window_ticks(lead: int, touch: bool) -> int:
	return Tick.window_ticks(float(Rules.FIGHT.window), lead * Tick.TICK, float(Tune.READ.max_of_windup), touch)


static func secs(key: String) -> int:
	return Tick.ticks(float(Rules.FIGHT[key]))


func in_town(p: Dictionary) -> bool:
	return _dist(p, town) <= int(town.r)


## Whether a may fight b: another clan's, or either of no clan.
func hostile(a: String, b: String) -> bool:
	return a != b and players.has(a) and players.has(b) and (players[a].clan == "" or players[a].clan != players[b].clan)


## The soft lock: the nearest hostile player within reach who is not in the town, or "". Nobody in the town has one.
func lock_of(id: String, reach: int = Rules.FIGHT.lock) -> String:
	var best := ""
	var best_d := reach + 1
	if players.has(id) and not in_town(players[id]):
		var ids: Array = players.keys()
		ids.sort()
		for other: String in ids:
			if hostile(id, other) and not in_town(players[other]):
				var d := _dist(players[id], players[other])
				if d < best_d:
					best = other
					best_d = d
	return best


## {dmg (percent), heavy} of the player's weapon.
func weapon_of(p: Dictionary) -> Dictionary:
	return gear.get(p.w, {"dmg": 100, "heavy": false})


## Whether the player may begin something on this tick.
func can_act(p: Dictionary) -> bool:
	return p.act == "" and tick >= int(p.cool) and tick - int(p.dt) >= secs("dodge")


## Ticks of safety left in the player's dodge at `at` (0: none).
func _safe(p: Dictionary, at: int) -> bool:
	return at >= int(p.dt) and at - int(p.dt) < secs("iframes")


func _target(id: String, p: Dictionary, c: Dictionary, reach: int) -> String:
	var at := String(c.get("at", ""))
	if hostile(id, at) and _dist(p, players[at]) <= reach and not in_town(players[at]):
		return at
	return lock_of(id, reach)


func _begin(id: String, p: Dictionary, k: String, at: String, ev: Array) -> void:
	_guard_down(p)
	_end_gather(id, p, ev, "fight")
	p.act = k
	p.tg = at
	p.a0 = tick
	p.a1 = Tick.impact_tick(tick, windup_ticks(k))


func _guard_down(p: Dictionary) -> void:
	if int(p.bt) >= 0:
		p.bt = -1
		p.bo = tick


func _c_swing(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var k := String(c.get("k", "light"))
	if not BLOWS.has(k):
		return "No such blow"
	if not can_act(p):
		return "Too soon"
	if in_town(p):
		return "No fighting in Ballusbag"
	if k == "slam" and not bool(weapon_of(p).heavy):
		return "Only a heavy weapon slams"
	var at := _target(id, p, c, int(Rules.FIGHT.lock))
	if at == "":
		return "Nobody to fight"
	_begin(id, p, k, at, ev)
	ev.append({"t": tick, "e": "swing", "p": id, "at": at, "k": k, "w": int(p.a1) - tick, "lands": p.a1})
	return ""


func _c_shoot(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	if int(gear.get(p.r, {}).get("power", 0)) <= 0:
		return "Nothing to shoot with"
	if not can_act(p):
		return "Too soon"
	if in_town(p):
		return "No fighting in Ballusbag"
	var at := _target(id, p, c, int(Rules.SHOT.range))
	if at == "":
		return "Nobody to shoot at"
	_begin(id, p, "shoot", at, ev)
	ev.append({"t": tick, "e": "aim", "p": id, "at": at, "w": int(p.a1) - tick, "looses": p.a1})
	return ""


func _c_block(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	if not bool(c.get("on", true)):
		if int(p.bt) >= 0:
			_guard_down(p)
			ev.append({"t": tick, "e": "block", "p": id, "on": false})
		return ""
	if int(p.bt) >= 0:
		return ""
	if not can_act(p) or tick - int(p.bo) < secs("reblock"):
		return "Too soon"
	_end_gather(id, p, ev, "fight")
	p.bt = tick
	p.touch = bool(c.get("touch", false))
	ev.append({"t": tick, "e": "block", "p": id, "on": true})
	return ""


func _c_dodge(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	var dx := int(c.get("dx", 0))
	var dz := int(c.get("dz", 0))
	var mag := _isqrt(dx * dx + dz * dz)
	if mag == 0:
		return "Which way?"
	if p.act != "" or tick < int(p.cool) or tick - int(p.dt) < secs("dodge_cool"):
		return "Too soon"
	_guard_down(p)
	_end_gather(id, p, ev, "fight")
	p.dt = tick
	p.ddx = dx * 1000 / mag
	p.ddz = dz * 1000 / mag
	ev.append({"t": tick, "e": "dodge", "p": id, "dx": p.ddx, "dz": p.ddz})
	return ""


func _c_deflect(id: String, p: Dictionary, c: Dictionary, ev: Array) -> String:
	if not can_act(p):
		return "Too soon"
	_guard_down(p)
	_end_gather(id, p, ev, "fight")
	p.ft = tick
	p.touch = bool(c.get("touch", false))
	# A swipe at nothing leaves the player open for the whiff's ticks; a shot it turns ends that at once.
	p.cool = tick + secs("whiff")
	ev.append({"t": tick, "e": "deflect", "p": id})
	return ""


## One tick of a player's fight: the blow that is due lands, the shot that is due leaves, the stagger that is over ends.
func _fight(id: String, p: Dictionary, ev: Array) -> void:
	if p.act == "" or tick < int(p.a1):
		return
	var k := String(p.act)
	p.act = ""
	if k == "stag":
		return
	p.cool = tick + Tick.ticks(float(Rules.FIGHT.recover[k]))
	var at := String(p.tg)
	if not players.has(at) or in_town(players[at]):
		ev.append({"t": tick, "e": "whiffed", "p": at, "by": id, "k": k, "why": "gone"})
		return
	var q: Dictionary = players[at]
	if k == "shoot":
		_loose({"by": id, "clan": "", "n": "", "p": at, "dmg": int(Rules.SHOT.dmg) * int(gear[p.r].power) / 100}, _dist(p, q), ev)
		return
	var reach := int(Rules.FIGHT.slam_reach if k == "slam" else Rules.FIGHT.reach)
	var d := _dist(p, q)
	if d > reach:
		# The lunge: a step toward the target as the blow comes down.
		var step := mini(int(Rules.FIGHT.lunge), d - reach + 20)
		var nx: int = p.x + (int(q.x) - int(p.x)) * step / d
		var nz: int = p.z + (int(q.z) - int(p.z)) * step / d
		if not _is_blocked(nx, nz, p.clan):
			p.x = nx
			p.z = nz
			d = _dist(p, q)
	if d > reach:
		ev.append({"t": tick, "e": "whiffed", "p": at, "by": id, "k": k, "why": "far"})
		return
	if _safe(q, tick):
		ev.append({"t": tick, "e": "dodged", "p": at, "by": id, "k": k, "perfect": tick - int(q.dt) < secs("dodge_perfect")})
		if k == "slam":
			_stagger(p, secs("open"))
		return
	var dmg := int(Rules.FIGHT.dmg[k]) * int(weapon_of(p).dmg) / 100
	if q.act == "stag":
		dmg = dmg * int(Rules.FIGHT.open_pct) / 100
	if k != "slam" and int(q.bt) >= 0:
		# Behind a guard: raised inside the window it is a parry and the attacker staggers; raised sooner it only
		# takes the edge off a light blow.
		var left := tick - int(q.bt) + 1
		var win := window_ticks(tick - int(p.a0), bool(q.touch))
		if Tick.in_window(left, win):
			var perfect := Tick.is_perfect(left)
			var stag := Tick.ticks(float(Rules.FIGHT.stagger) + (float(Rules.FIGHT.stagger_perfect) if perfect else 0.0))
			_stagger(p, stag)
			q.cool = tick + 1
			ev.append({"t": tick, "e": "parried", "p": at, "by": id, "k": k, "left": left, "win": win, "perfect": perfect, "stag": stag})
			return
		if k == "light":
			dmg = dmg * int(Rules.FIGHT.block_pct) / 100
			ev.append({"t": tick, "e": "blocked", "p": at, "by": id, "k": k, "dmg": dmg, "hp": maxi(int(q.hp) - dmg, 0)})
			_hurt(at, dmg, id, ev)
			return
	ev.append({"t": tick, "e": "struck", "p": at, "by": id, "k": k, "dmg": dmg, "hp": maxi(int(q.hp) - dmg, 0)})
	_hurt(at, dmg, id, ev)


func _stagger(p: Dictionary, ticks_open: int) -> void:
	_guard_down(p)
	p.act = "stag"
	p.a0 = tick
	p.a1 = tick + ticks_open


## An arrow leaves for `shot.p`, `dist` centimetres away. It lands on the tick the `shot` event names.
func _loose(shot: Dictionary, dist: int, ev: Array) -> void:
	_shot_seq += 1
	shot["id"] = _shot_seq
	shot["fly"] = maxi(int(Tick.TICKS.pvp_min_windup), (dist + int(Rules.SHOT.speed) - 1) / int(Rules.SHOT.speed))
	shot["lands"] = Tick.impact_tick(tick, int(shot.fly))
	var e := shot.duplicate()
	e["t"] = tick
	e["e"] = "shot"
	ev.append(e)
	shot.erase("arrows")
	shots.append(shot)


## The arrows that are due land: turned by a deflect inside its window, slipped by a dodge, dulled by a guard, or felt.
func _shots_tick(ev: Array) -> void:
	if shots.is_empty():
		return
	var keep: Array = []
	for s: Dictionary in shots:
		if tick < int(s.lands):
			keep.append(s)
			continue
		var at := String(s.p)
		if not players.has(at) or in_town(players[at]):
			ev.append({"t": tick, "e": "shot_end", "id": s.id, "p": at, "why": "gone"})
			continue
		var q: Dictionary = players[at]
		if _safe(q, tick):
			ev.append({"t": tick, "e": "shot_end", "id": s.id, "p": at, "why": "dodged"})
			continue
		var left := tick - int(q.ft) + 1
		var win := window_ticks(int(s.fly), bool(q.touch))
		if Tick.in_window(left, win):
			q.cool = tick + 1
			ev.append({"t": tick, "e": "deflected", "p": at, "id": s.id, "by": s.by, "left": left, "win": win, "perfect": Tick.is_perfect(left)})
			continue
		var dmg := int(s.dmg)
		var guarded: bool = int(q.bt) >= 0
		if guarded:
			dmg = dmg * int(Rules.FIGHT.block_pct) / 100
		ev.append({"t": tick, "e": "shot_hit", "p": at, "id": s.id, "by": s.by, "dmg": dmg, "guarded": guarded, "hp": maxi(int(q.hp) - dmg, 0)})
		_hurt(at, dmg, String(s.by) if s.by != "" else String(s.clan), ev)
	shots = keep


## Take health from a player. At none they are downed: they stand up at the bank in Ballusbag, whole, with their bag.
## The death zones (phase 5) replace what a downed player keeps and where they stand up.
func _hurt(id: String, dmg: int, by: String, ev: Array) -> void:
	var p: Dictionary = players[id]
	_end_gather(id, p, ev, "hurt")
	p.hp = int(p.hp) - dmg
	if int(p.hp) > 0:
		if p.act == "":
			p.cool = maxi(int(p.cool), tick + secs("hurt"))
		return
	p.hp = Rules.HP_MAX
	p.x = int(bank.x)
	p.z = int(bank.z)
	p.dx = 0
	p.dz = 0
	p.going = false
	p.act = ""
	p.tg = ""
	p.bt = -1
	p.dt = NEVER
	p.cool = tick
	ev.append({"t": tick, "e": "downed", "p": id, "by": by, "x": p.x, "z": p.z})

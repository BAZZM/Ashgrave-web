extends RefCounted

## A bot player for War (war.gd, by `--autoplay=war` or `--war-bots=N`): it walks to a node, gathers, and carries
## the bag to the bank. It reads the sim and sends the same commands a player does, nothing more.

const World := preload("res://scripts/war_world.gd")
const NEAR := 60
const BANK_AT := 4
const STUCK_TICKS := 15

var id := ""
var sim: RefCounted
## Node id -> bot id, shared by the bots so two do not walk to the same node.
var claims: Dictionary

var _state := "idle"
var _node := ""
var _path: Array = []
var _last := Vector2i.ZERO
var _still := 0


func _init(war_sim: RefCounted, bot_id: String, shared_claims: Dictionary) -> void:
	sim = war_sim
	id = bot_id
	claims = shared_claims


func think() -> void:
	if not sim.players.has(id):
		return
	var p: Dictionary = sim.players[id]
	var here := Vector2i(p.x, p.z)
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
	cmd["p"] = id
	cmd["t"] = sim.tick
	sim.apply(cmd)

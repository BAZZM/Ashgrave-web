extends RefCounted

## Bot players for War's forts (war.gd, by `--war-fort`): bots 0 to 2 are a clan that founds itself at the registry,
## plants its banner outside Ballusbag, gathers logs and builds a small timber fort (store, tower, workshop, gate,
## walls), makes arrows, then rests; bot 3 is a raider who walks up to the fort once it stands, is shot at until the
## tower runs dry, waits for the unpaid walls to decay, then hacks the gate and the banner down and loots the sack.
## They read the sim and send the commands a player does, nothing more.

const World := preload("res://scripts/war_world.gd")
const Rules := preload("res://scripts/war_rules.gd")
const NEAR := 60
const STUCK_TICKS := 15
const CLAN_NAME := "Magpies"
const ARROWS := 15
## Half the side of the square the bots walk round: the fort's three cells by three, and room to pass.
const ROUND := 750
const QUIET_TICKS := 80

var id := ""
var sim: RefCounted
## Shared by the bots: {clan, site: Vector2i (the banner), cell: Vector2i, ready, nodes: {node id: bot id}}.
var plan: Dictionary
var role := "member"

var _state := "start"
var _node := ""
var _path: Array = []
var _dest := Vector2i.ZERO
var _last := Vector2i.ZERO
var _still := 0
var _wait := 0
var _hp := 0
var _quiet := 0
var _slack := 0


func _init(war_sim: RefCounted, bot_id: String, shared: Dictionary) -> void:
	sim = war_sim
	id = bot_id
	plan = shared
	if not plan.has("nodes"):
		plan.merge({"clan": "", "ready": false, "nodes": {}})
	var n := int(id.trim_prefix("bot"))
	role = "leader" if n == 0 else ("member" if n < 3 else "raider")


func think() -> void:
	if not sim.players.has(id):
		return
	var p: Dictionary = sim.players[id]
	var here := Vector2i(p.x, p.z)
	var jumped := Vector2(here).distance_to(Vector2(_last)) > 300.0
	if role == "raider":
		# Every second arrow the towers send is turned aside: on its landing tick (perfect) or the tick before, by turns.
		for s: Dictionary in sim.shots:
			if s.p == id and int(s.id) % 2 == 0 and int(s.lands) - sim.tick + 1 == 1 + (int(s.id) / 2) % 2 and sim.can_act(p):
				_send({"c": "deflect"})
	if _walk(here):
		return
	if _wait > 0:
		_wait -= 1
		return
	if role == "raider":
		_raid(p, here, jumped)
	else:
		_work(p, here)


# ---------------------------------------------------------------- the clan

func _work(p: Dictionary, here: Vector2i) -> void:
	match _state:
		"start":
			if p.clan != "":
				plan.clan = p.clan
				if role == "leader":
					for i in [1, 2]:
						_send({"c": "clan_invite", "who": "bot%d" % i})
					if sim.players.has("me"):
						_send({"c": "clan_invite", "who": "me"})
					_pick_site()
				_state = "gather"
			elif not sim.at_registry(id):
				_go_to(here, Vector2i(sim.registry.x, sim.registry.z) + Vector2i(0, 150))
			elif role == "leader":
				_send({"c": "clan_found", "name": CLAN_NAME})
				_wait = 2
			elif plan.clan != "" and sim.clans[plan.clan].invites.has(id):
				_send({"c": "clan_join", "clan": plan.clan})
				_wait = 2
		"gather":
			if p.node != "":
				return
			if _node != "":
				plan.nodes.erase(_node)
				_node = ""
			if not plan.has("site"):
				return
			if plan.ready or sim.bag_count(id) >= sim.BAG_MAX or (_done_building() and sim.bag_count(id) > 0):
				_state = "home"
			else:
				_pick_node(here)
		"to_node":
			if int(sim.nodes[_node].charges) > 0 and Vector2(here).distance_to(Vector2(sim.nodes[_node].x, sim.nodes[_node].z)) <= sim.REACH:
				_send({"c": "gather", "n": _node})
				_wait = 1
			_state = "gather"
		"home":
			if Vector2(here).distance_to(Vector2(_yard())) > 150.0:
				_go_home(here)
			else:
				_state = "yard"
		"yard":
			_yard_jobs(p)
		"leave":
			# Out by the gate before anything else.
			_state = "gather"
			_go_to(here, _gate_out())


## At the banner: plant it, build, store what the bag holds, make arrows. One command a tick.
func _yard_jobs(p: Dictionary) -> void:
	var f: Dictionary = sim.fort_of(id)
	_wait = 1
	if plan.ready:
		# The fort stands and is armed: the clan rests, and nobody pays the upkeep any more.
		_wait = 50
		return
	if f.is_empty():
		if sim.claim_why(id, plan.site.x, plan.site.y) == "":
			_send({"c": "claim", "x": plan.site.x, "z": plan.site.y})
		elif sim.have([p.bag], "log") < 3:
			_state = "leave"
		return
	var has_store: bool = f.pieces.has(sim.slot_of("store", plan.cell.x - 1, plan.cell.y, 0))
	if has_store and sim.bag_count(id) > 0:
		_send({"c": "deposit"})
		return
	# Keep a day's upkeep in the store: build only with what is over.
	var spare: int = sim.have([f.store], "log") - int(sim.upkeep_of(f).get("log", 0)) - 2
	for piece: Array in _pieces():
		if f.pieces.has(sim.slot_of(piece[0], piece[1], piece[2], piece[3])):
			continue
		var cost: int = sim.cost_of(piece[0], "timber").log
		var can: bool = sim.have([p.bag], "log") >= cost if not has_store else spare >= cost
		if can and sim.build_why(id, piece[0], "timber", piece[1], piece[2], piece[3]) == "":
			_send({"c": "build", "k": piece[0], "tier": "timber", "a": piece[1], "b": piece[2], "o": piece[3]})
		else:
			_state = "leave"
		return
	var arrows: int = sim.have([f.store], "arrow")
	var shop: String = sim.slot_of("workshop", plan.cell.x + 1, plan.cell.y, 0)
	if arrows >= ARROWS:
		plan.ready = true
	elif f.pieces[shop].has("job"):
		pass
	elif spare + 2 >= 1:
		_send({"c": "make", "item": "arrow"})
	else:
		_state = "leave"


func _done_building() -> bool:
	var f: Dictionary = sim.fort_of(id)
	if f.is_empty():
		return false
	for piece: Array in _pieces():
		if not f.pieces.has(sim.slot_of(piece[0], piece[1], piece[2], piece[3])):
			return false
	return true


## The fort, in the order it is built: [piece, a, b, c] round the banner's cell.
func _pieces() -> Array:
	var a: int = plan.cell.x
	var b: int = plan.cell.y
	var out: Array = [["store", a - 1, b, 0], ["tower", a, b - 1, 0], ["workshop", a + 1, b, 0], ["gate", a, b + 2, 0]]
	for i in [-1, 0, 1]:
		out.append(["wall", a + i, b - 1, 0])
		out.append(["wall", a - 1, b + i, 1])
		out.append(["wall", a + 2, b + i, 1])
		if i != 0:
			out.append(["wall", a + i, b + 2, 0])
	return out


func _yard() -> Vector2i:
	return plan.site + Vector2i(0, 120)


func _gate_out() -> Vector2i:
	return plan.site + Vector2i(0, ROUND)


## Open ground for the fort near a town gate, the banner in the middle of a grid cell. The same every run.
func _pick_site() -> void:
	var cell: int = sim.CELL
	for dist: float in [30.0, 36.0, 42.0, 50.0, 60.0, 75.0]:
		for g: float in Land.GATES:
			for off: float in [0.45, -0.45, 0.8, -0.8]:
				var at := (Land.VILLAGE + Vector2.from_angle(g + off) * (Land.WALL_R + dist)) * 100.0
				var c := Vector2i(floori(at.x / cell), floori(at.y / cell))
				var site := c * cell + Vector2i(cell / 2, cell / 2)
				if _site_ok(site):
					plan["site"] = site
					plan["cell"] = c
					return


func _site_ok(site: Vector2i) -> bool:
	var r: int = Rules.CLAIM.r
	if Vector2(site).distance_to(Vector2(sim.town.x, sim.town.z)) < int(sim.town.r) + int(Rules.CLAIM.town_gap) + r + 200:
		return false
	for nid: String in sim.nodes:
		if Vector2(site).distance_to(Vector2(sim.nodes[nid].x, sim.nodes[nid].z)) < r + int(Rules.CLAIM.node_gap) + 100:
			return false
	for clan: String in sim.forts:
		if Vector2(site).distance_to(Vector2(sim.forts[clan].x, sim.forts[clan].z)) < r * 2 + int(Rules.CLAIM.gap) + 100:
			return false
	for ix in range(-5, 6):
		for iz in range(-5, 6):
			if World.blocked(site.x + ix * 200, site.y + iz * 200) or not World.buildable(site.x + ix * 200, site.y + iz * 200):
				return false
	return true


func _pick_node(here: Vector2i) -> void:
	var ids: Array = sim.nodes.keys()
	ids.sort()
	var order: Array = []
	for nid: String in ids:
		var n: Dictionary = sim.nodes[nid]
		if int(n.charges) > 0 and not plan.nodes.has(nid) and Rules.GROUPS.log.has(n.mat):
			order.append([Vector2(here).distance_to(Vector2(n.x, n.z)), nid])
	order.sort()
	for row: Array in order.slice(0, 6):
		var n: Dictionary = sim.nodes[row[1]]
		# Stop a little short of the node, on this side of it.
		var to := Vector2i(n.x, n.z)
		var path := _route(here, to)
		if not path.is_empty():
			_node = row[1]
			plan.nodes[_node] = id
			_state = "to_node"
			_start(path, to, int(sim.REACH) - 100)
			return
	_wait = 10


# ---------------------------------------------------------------- the raider

func _raid(p: Dictionary, here: Vector2i, jumped: bool) -> void:
	if not plan.ready or plan.clan == "":
		return
	if jumped and _state != "done":
		# Downed: back from Ballusbag.
		_state = "start"
	if not sim.forts.has(plan.clan):
		if _state != "done":
			var sack: String = sim.sack_near(id)
			if sack != "" and sim.bag_count(id) < sim.BAG_MAX:
				_send({"c": "loot", "n": sack})
				_wait = 1
			else:
				_state = "done"
		return
	var f: Dictionary = sim.forts[plan.clan]
	var gate: String = sim.slot_of("gate", plan.cell.x, plan.cell.y + 2, 0)
	match _state:
		"start":
			_state = "probe"
			_hp = int(p.hp)
			_quiet = 0
			_go_to(here, _gate_out())
		"probe":
			# Stand in the tower's reach until it has been quiet a while, then until a wall shows decay.
			_quiet = _quiet + 1 if int(p.hp) == _hp else 0
			_hp = int(p.hp)
			if _quiet < QUIET_TICKS:
				return
			for slot: String in f.pieces:
				var pc: Dictionary = f.pieces[slot]
				if pc.k == "wall" and int(pc.hp) < sim.hp_max(pc.k, pc.tier):
					_state = "gate"
		"gate":
			if not f.pieces.has(gate):
				_state = "banner"
				_start([_yard()], _yard(), 0)
			elif sim.tick >= int(p.swing):
				_send({"c": "hit_piece", "clan": plan.clan, "n": gate, "how": "hand"})
		"banner":
			if sim.tick >= int(p.swing):
				_send({"c": "hit_piece", "clan": plan.clan, "n": "banner", "how": "hand"})


# ---------------------------------------------------------------- walking

## Follow the path. True while there is more of it to walk.
func _walk(here: Vector2i) -> bool:
	var moved := here != _last
	_last = here
	if _path.is_empty():
		return false
	_still = 0 if moved else _still + 1
	if _still > STUCK_TICKS:
		# Something new is in the way: find the way again.
		_still = 0
		var again := _route(here, _dest)
		if again.is_empty():
			_path = []
			_send({"c": "stop"})
			return false
		_path = again
		_go()
		return true
	var slack := maxi(_slack, NEAR) if _path.size() == 1 else NEAR
	if Vector2(here).distance_to(Vector2(_path[0])) <= slack:
		_path.pop_front()
		if _path.is_empty():
			if _slack > 0:
				_send({"c": "stop"})
			return false
		_go()
	return true


func _start(path: Array, dest: Vector2i, slack: int) -> void:
	_path = path
	_dest = dest
	_slack = slack
	_still = 0
	_go()


func _go() -> void:
	if not _path.is_empty():
		_send({"c": "goto", "x": _path[0].x, "z": _path[0].y})


func _go_to(here: Vector2i, to: Vector2i) -> void:
	var path := _route(here, to)
	if path.is_empty():
		_wait = 10
	else:
		_start(path, to, 0)


## To the yard by the banner: round the fort to the gate, then in.
func _go_home(here: Vector2i) -> void:
	var path := _route(here, _gate_out())
	if path.is_empty():
		_wait = 10
		return
	path.append(_yard())
	_start(path, _yard(), 0)


## The points to walk through from a to b: round the fort's square when the straight way crosses it, and through a
## town gate when the wall is between (war_world.gd). Empty when there is no way.
func _route(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	var from := a
	for q: Vector2i in _round(a, b):
		var leg: Array = World.route(from, q)
		if leg.is_empty():
			return []
		out.append_array(leg)
		from = q
	return out


func _round(a: Vector2i, b: Vector2i) -> Array:
	if not plan.has("site") or not _crosses(a, b):
		return [b]
	var corners: Array = []
	for d: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
		corners.append(plan.site + d * ROUND)
	var best: Array = [b]
	var best_d := INF
	for i in 4:
		var c: Vector2i = corners[i]
		if _crosses(a, c):
			continue
		if not _crosses(c, b):
			var d := Vector2(a).distance_to(Vector2(c)) + Vector2(c).distance_to(Vector2(b))
			if d < best_d:
				best_d = d
				best = [c, b]
		for j: int in [(i + 1) % 4, (i + 3) % 4]:
			var c2: Vector2i = corners[j]
			if not _crosses(c2, b):
				var d2 := Vector2(a).distance_to(Vector2(c)) + Vector2(c).distance_to(Vector2(c2)) + Vector2(c2).distance_to(Vector2(b))
				if d2 < best_d:
					best_d = d2
					best = [c, c2, b]
	return best


## Whether the straight way from a to b goes through the fort's square.
func _crosses(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(ceili(Vector2(a).distance_to(Vector2(b)) / 50.0), 1)
	for i in n + 1:
		var q := Vector2(a).lerp(Vector2(b), float(i) / n)
		if absf(q.x - plan.site.x) < ROUND - 40 and absf(q.y - plan.site.y) < ROUND - 40:
			return true
	return false


func _send(cmd: Dictionary) -> void:
	cmd["p"] = id
	cmd["t"] = sim.tick
	sim.apply(cmd)


## For the `war-fort` check: "" when the rules' state comes back from JSON as it went in, a phase 1 state (none of
## phase 3's fields, version 1) still loads and is given its registry, health and garlic, and a phase 3 state (version
## 2) is given its weapon and fight; else what went wrong.
static func save_check(live: RefCounted) -> String:
	var kind: GDScript = live.get_script()
	var text := JSON.stringify(live.to_dict())
	var back: RefCounted = kind.new()
	if not back.from_dict(JSON.parse_string(text)):
		return "the state does not load"
	if JSON.stringify(back.to_dict()) != text:
		return "the state changed on the way through JSON"
	var world := World.make(live.world_seed)
	var first: RefCounted = kind.new()
	first.setup(world)
	first.apply({"c": "join", "p": "old", "name": "Old", "x": first.bank.x, "z": first.bank.z})
	first.step()
	var old: Dictionary = JSON.parse_string(JSON.stringify(first.to_dict()))
	old["v"] = 1
	for key: String in ["registry", "town", "clans", "forts", "sacks", "day", "cseq", "sseq"]:
		old.erase(key)
	for key: String in ["hp", "garlic", "clan", "swing"]:
		old.players.old.erase(key)
	var moved: RefCounted = kind.new()
	if not moved.from_dict(old, world):
		return "a phase 1 state does not load"
	var p: Dictionary = moved.players.old
	if int(p.hp) != Rules.HP_MAX or int(p.garlic) != int(Rules.CLAN.start_garlic) or p.clan != "" or int(moved.registry.r) <= 0 or int(moved.town.r) <= 0:
		return "a phase 1 state loads without what phase 3 needs"
	moved.apply({"c": "goto", "p": "old", "x": moved.registry.x, "z": moved.registry.z})
	for i in 300:
		moved.step()
	moved.apply({"c": "clan_found", "p": "old", "name": "Old Guard"})
	moved.step()
	if moved.players.old.clan == "":
		return "a phase 1 player cannot found a clan"
	# A phase 3 state (version 2): no weapon, no fight, no arrows in the air. It must load and its players must fight.
	var third: Dictionary = JSON.parse_string(text)
	third["v"] = 2
	third.erase("shots")
	third.erase("shseq")
	for pid: String in third.players:
		for key: String in ["w", "r", "act", "tg", "a0", "a1", "cool", "bt", "bo", "dt", "ddx", "ddz", "ft", "touch"]:
			third.players[pid].erase(key)
	var late: RefCounted = kind.new()
	late.gear = live.gear
	if not late.from_dict(third):
		return "a phase 3 state does not load"
	var who: String = late.players.keys()[0]
	if late.players[who].w != Rules.KIT.weapon or int(late.players[who].bt) != -1 or not late.shots.is_empty():
		return "a phase 3 state loads without what phase 2 needs"
	late.apply({"c": "block", "p": who})
	late.step()
	if int(late.players[who].bt) < 0:
		return "a phase 3 player cannot raise a guard"
	return ""

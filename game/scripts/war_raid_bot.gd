extends "res://scripts/war_fort_bot.gd"

## Bot players for War's cannons and raids (war.gd, by `--war-raid`). The scene is set at the first tick, written
## straight into the rules' state so the check need not wait for two forts to be built: the Magpies' fort (bot 2 keeps
## it) with timber walls, a stone wall behind the south one, an iron gate, a tower and a full store; and the bare fort
## of the Jackdaws (bots 0 and 1: banner, store, workshop) with ore, hide, stone and the powder's makings in its store.
## From there the bots send only the commands a player does: bot 1 gathers the carriage's logs, bot 0 forges bars,
## makes the carriage, shot and powder, loads the parts, has the workshop assemble a light cannon, loads it, pushes it
## to the Magpies' fort, breaks the timber wall and the stone wall behind it, tries the iron gate, breaks the store
## open, and both walk in under the tower's arrows and loot it.

const RAIDERS := "Jackdaws"
## From the defenders' banner to the raiders', and to where the pusher stops, in centimetres (south is +z).
const HOME_OFF := 2800
const STAND_OFF := 1050
const NEED := {"iron_bar": 4, "stone_shot": 16, "powder": 16, "carriage": 1}
const LOGGED := ["made", "parts_loaded", "assemble_begun", "cannon_made", "cannon_loaded", "cannon_grip", "cannon_aimed", "cannon_fired",
	"ball_hit", "piece_gone", "sack", "looted", "shot", "shot_hit", "gathered", "deposited", "keg", "splash", "downed"]

var _step := 0


func _init(war_sim: RefCounted, bot_id: String, shared: Dictionary) -> void:
	super(war_sim, bot_id, shared)
	role = ["smith", "hauler", "keeper"][mini(int(id.trim_prefix("bot")), 2)]


func think() -> void:
	if not sim.players.has(id):
		return
	if not plan.has("home"):
		if role == "smith" and sim.players.has("bot1") and sim.players.has("bot2"):
			_stage()
		return
	var p: Dictionary = sim.players[id]
	var here := Vector2i(p.x, p.z)
	if _state == "start":
		_last = here
		_state = "make" if role == "smith" else "logs"
	if _walk(here):
		return
	if _wait > 0:
		_wait -= 1
		return
	if role == "smith":
		_smith(p, here)
	elif role == "hauler":
		_haul(p, here)


# ---------------------------------------------------------------- the scene

func _stage() -> void:
	print("WAR rules %s" % rules_check(sim))
	var d := _pick_pair()
	if d == Vector2i.MAX:
		print("WAR raid no ground for the two forts")
		plan["home"] = Vector2i.ZERO
		plan["done"] = true
		return
	var cell: int = sim.CELL
	var c := Vector2i(floori(float(d.x) / cell), floori(float(d.y) / cell))
	var h := d + Vector2i(0, HOME_OFF)
	var hc := Vector2i(floori(float(h.x) / cell), floori(float(h.y) / cell))
	plan["site"] = d
	plan["cell"] = c
	plan["home"] = h
	plan["stats"] = {}
	sim.clans["c1"] = {"name": CLAN_NAME, "leader": "bot2", "members": ["bot2"], "invites": []}
	sim.clans["c2"] = {"name": RAIDERS, "leader": "bot0", "members": ["bot0", "bot1"], "invites": []}
	sim._clan_seq = 2
	var a := c.x
	var b := c.y
	var pieces: Array = [["banner", "timber", 0, 0, 0], ["store", "timber", a, b - 1, 0], ["tower", "timber", a + 1, b, 0],
		["wall", "timber", a - 1, b + 2, 0], ["wall", "timber", a, b + 2, 0], ["gate", "iron", a + 1, b + 2, 0]]
	for i in [-1, 0, 1]:
		pieces.append(["wall", "timber", a + i, b - 1, 0])
		pieces.append(["wall", "timber", a - 1, b + i, 1])
		pieces.append(["wall", "timber", a + 2, b + i, 1])
		pieces.append(["wall", "stone", a + i, b + 1, 0])
	sim.forts["c1"] = _fort(d, pieces, {"oak_log": 20, "arrow": 6, "stone": 6})
	sim.forts["c2"] = _fort(h, [["banner", "timber", 0, 0, 0], ["store", "timber", hc.x - 1, hc.y, 0], ["workshop", "timber", hc.x + 1, hc.y, 0]],
		{"iron_ore": 8, "hide": 2, "stone": 4, "grave_dust": 4, "cinder": 4, "pyre_salt": 4})
	sim._index()
	_put("bot0", "c2", h + Vector2i(0, 120))
	_put("bot1", "c2", h + Vector2i(0, 420))
	_put("bot2", "c1", d + Vector2i(-400, 0))
	if sim.players.has("me"):
		# The hero stands by the Jackdaws' workshop, where the cannon will be, so the workshop's and the cannon's buttons are drawn.
		sim.clans.c2.members.append("me")
		_put("me", "c2", h + Vector2i(300, 250))
	plan["wall"] = sim.slot_of("wall", a, b + 2, 0)
	plan["stone"] = sim.slot_of("wall", a, b + 1, 0)
	plan["gate"] = sim.slot_of("gate", a + 1, b + 2, 0)
	plan["store"] = sim.slot_of("store", a, b - 1, 0)
	var pyre := 0
	var astray := 0
	for nid: String in sim.nodes:
		var n: Dictionary = sim.nodes[nid]
		if n.mat == "pyre_salt":
			pyre += 1
			if not ["ashlands", "ruins", "marsh"].has(Land.biome(n.x * 0.01, n.z * 0.01)):
				astray += 1
	plan.stats = {"pyre": pyre, "astray": astray, "looted": 0, "tower": 0}
	print("WAR stage fort=%d,%d home=%d,%d pieces=%d pyre=%d astray=%d" % [d.x, d.y, h.x, h.y, pieces.size(), pyre, astray])


func _fort(site: Vector2i, pieces: Array, store: Dictionary) -> Dictionary:
	var out := {}
	for pc: Array in pieces:
		var piece := {"k": pc[0], "tier": pc[1], "a": pc[2], "b": pc[3], "c": pc[4], "hp": sim.hp_max(pc[0], pc[1])}
		if pc[0] == "tower":
			piece["next"] = sim.tick + int(Rules.TOWER.every)
		out[sim.slot_of(pc[0], pc[2], pc[3], pc[4])] = piece
	return {"x": site.x, "z": site.y, "r": int(Rules.CLAIM.r), "due": sim.tick + sim.day_ticks, "store": store, "pieces": out}


func _put(who: String, clan: String, at: Vector2i) -> void:
	sim.players[who].clan = clan
	sim.players[who].x = at.x
	sim.players[who].z = at.y


## Ground for the defenders' fort with the raiders' due south of it and nothing in the way between. The same every run.
func _pick_pair() -> Vector2i:
	var cell: int = sim.CELL
	for dist in range(30, 130, 6):
		for i in 24:
			var at := (Land.VILLAGE + Vector2.from_angle(i * TAU / 24.0) * (Land.WALL_R + dist)) * 100.0
			var site := Vector2i(floori(at.x / cell), floori(at.y / cell)) * cell + Vector2i(cell / 2, cell / 2)
			var home := site + Vector2i(0, HOME_OFF)
			if not (_site_ok(site) and _site_ok(home)):
				continue
			var open := true
			for x: int in [-300, 0, 300]:
				if not World.clear(home + Vector2i(x, 1000), site + Vector2i(x, 0)):
					open = false
			if open:
				return site
	return Vector2i.MAX


# ---------------------------------------------------------------- the hauler

func _haul(p: Dictionary, here: Vector2i) -> void:
	var home: Vector2i = plan.home
	match _state:
		"logs":
			if p.node != "":
				return
			if _node != "":
				plan.nodes.erase(_node)
				_node = ""
			if sim.have([p.bag], "log") >= 4 or sim.bag_count(id) >= sim.BAG_MAX:
				_state = "store"
				_come(here, [home + Vector2i(0, 900), home + Vector2i(0, 160)])
			else:
				_pick_node(here)
		"to_node":
			if int(sim.nodes[_node].charges) > 0 and Vector2(here).distance_to(Vector2(sim.nodes[_node].x, sim.nodes[_node].z)) <= sim.REACH:
				_send({"c": "gather", "n": _node})
				_wait = 1
			_state = "logs"
		"store":
			_send({"c": "deposit"})
			_state = "idle"
		"idle":
			if plan.has("open"):
				_state = "loot"
				_start([plan.site + Vector2i(-60, 700), plan.site + Vector2i(-60, -40)], plan.site + Vector2i(-60, -40), 0)
		"loot":
			_loot("hauler_done")


func _come(here: Vector2i, points: Array) -> void:
	var path := _route(here, points[0])
	if path.is_empty():
		_wait = 10
		_state = "logs"
		return
	path.append_array(points.slice(1))
	_start(path, points[-1], 0)


func _loot(flag: String) -> void:
	var sack: String = sim.sack_near(id)
	if sack != "" and sim.bag_count(id) < sim.BAG_MAX:
		_send({"c": "loot", "n": sack})
		_wait = 1
	else:
		plan[flag] = true
		_state = "rest"
		if plan.has("smith_done") and plan.has("hauler_done"):
			plan["done"] = true


# ---------------------------------------------------------------- the smith

func _smith(p: Dictionary, here: Vector2i) -> void:
	var home: Vector2i = plan.home
	var f: Dictionary = sim.fort_of(id)
	var yard := home + Vector2i(0, 120)
	var cid: String = "" if sim.cannons.is_empty() else sim.cannons.keys()[0]
	match _state:
		"make":
			var shop: Dictionary = f.pieces[sim.own_piece_near(id, "workshop")]
			if shop.has("job"):
				return
			for item: String in ["iron_bar", "stone_shot", "powder", "carriage"]:
				if sim.have([f.store], item) < int(NEED[item]):
					# The carriage waits for the hauler's logs.
					if sim._take(Rules.RECIPES[item]["in"], [f.store], true):
						_send({"c": "make", "item": item})
					return
			_state = "parts"
		"parts":
			_send({"c": "load", "k": "light"})
			_state = "assemble"
		"assemble":
			_send({"c": "assemble", "k": "light"})
			_state = "wait"
		"wait":
			if cid != "":
				_state = "fetch"
		"fetch":
			# Three walks from the store to the cannon: its powder, its shot, and one of each for the bag.
			var want: Array = [["powder", 12], ["stone_shot", 12], ["powder", 2], ["stone_shot", 2]][mini(_step, 3)]
			_send({"c": "withdraw", "m": want[0], "n": want[1]})
			_step += 1
			if _step != 3:
				_state = "carry"
		"carry":
			_state = "arm"
			_start([_by(cid)], _by(cid), 0)
		"arm":
			if _step < 4:
				_send({"c": "cannon_load", "n": cid})
				_state = "fetch"
				_start([yard], yard, 0)
			else:
				_send({"c": "cannon_push", "n": cid, "on": true})
				_state = "there"
				var stand: Vector2i = plan.site + Vector2i(0, STAND_OFF)
				_start([home + Vector2i(0, 900), yard, stand], stand, 0)
		"there":
			_send({"c": "cannon_push", "on": false})
			_state = "siege"
		"siege":
			_siege(cid)
		"loot":
			_loot("smith_done")


## Where to stand to work the cannon: just south of it.
func _by(cid: String) -> Vector2i:
	return Vector2i(sim.cannons[cid].x - 150, sim.cannons[cid].z + 10)


## Aim at the stone wall (the timber wall in front of it takes the shots first), then one shot at the iron gate, then
## the store; then in through the gap.
func _siege(cid: String) -> void:
	var d: Vector2i = plan.site
	var pieces: Dictionary = sim.forts.c1.pieces if sim.forts.has("c1") else {}
	var at := d + Vector2i(0, 200)
	if not pieces.has(plan.stone):
		at = d + Vector2i(400, 600)
		if plan.has("tried"):
			# The store's near face: its middle is a step out of range from here.
			at = d + Vector2i(0, -250)
			if not pieces.has(plan.store):
				plan["open"] = true
				_state = "loot"
				_start([d + Vector2i(0, 700), d + Vector2i(0, -50)], d + Vector2i(0, -50), 0)
				return
	var cn: Dictionary = sim.cannons[cid]
	if not cn.aimed or Vector2i(cn.ax, cn.az) != at:
		_send({"c": "cannon_aim", "n": cid, "x": at.x, "z": at.y})
	elif sim.fire_why(id, cid) == "":
		_send({"c": "cannon_fire", "n": cid})
		if at == d + Vector2i(400, 600):
			plan["tried"] = true


# ---------------------------------------------------------------- the check's lines

## Every siege event as a line: `WARS <tick> <event> key=value...`.
static func note(shared: Dictionary, e: Dictionary) -> void:
	if not LOGGED.has(e.e) or not shared.has("stats"):
		return
	var line := "WARS %d %s" % [e.t, e.e]
	for key: String in e:
		if key != "t" and key != "e":
			line += " %s=%s" % [key, JSON.stringify(e[key]) if e[key] is Dictionary else str(e[key])]
	print(line)
	if e.e == "looted":
		for m: String in e.items:
			shared.stats.looted += int(e.items[m])
	elif e.e == "shot":
		shared.stats.tower += 1


static func done(shared: Dictionary) -> bool:
	return shared.has("done")


static func report(shared: Dictionary, live: RefCounted) -> String:
	var st: Dictionary = shared.get("stats", {})
	var bags := {}
	for who: String in ["bot0", "bot1"]:
		bags[who] = live.bag_count(who)
	return "WAR raid looted=%d tower_shots=%d cannons=%d sacks=%d forts=%d pyre=%d astray=%d bags=%s hp=%d,%d" % [st.get("looted", 0), st.get("tower", 0),
		live.cannons.size(), live.sacks.size(), live.forts.size(), st.get("pyre", 0), st.get("astray", 1), JSON.stringify(bags), live.players.bot0.hp,
		live.players.bot1.hp]


## "ok" when the rules that the raid itself does not show hold, else what went wrong: a mortar breaks iron and a light
## cannon does not, a shot in the air survives a save, splash hurts a player, a broken workshop drops its parts and its
## cannon half made, a cannon is captured and smashed, pyre salt gives a keg, and a state from before the cannons
## (version 3) loads and is given its pyre salt.
static func rules_check(live: RefCounted) -> String:
	var kind: GDScript = live.get_script()
	var world := World.make(live.world_seed)
	var s: RefCounted = kind.new()
	s.setup(world)
	var at := Vector2i(s.town.x + s.town.r + 6000, s.town.z)
	for who: String in ["a", "b"]:
		s.apply({"c": "join", "p": who, "name": who, "x": at.x, "z": at.y + 2000})
	s.step()
	s.clans["c1"] = {"name": "A", "leader": "a", "members": ["a"], "invites": []}
	s.players.a.clan = "c1"
	var cell: int = s.CELL
	var ca := floori(float(at.x) / cell)
	var cb := floori(float(at.y) / cell)
	s.forts["c1"] = {"x": at.x, "z": at.y, "r": 1000, "due": 999999, "store": {}, "pieces": {
		"banner": {"k": "banner", "tier": "timber", "a": 0, "b": 0, "c": 0, "hp": 300},
		"e|%d|%d|0" % [ca, cb + 2]: {"k": "wall", "tier": "iron", "a": ca, "b": cb + 2, "c": 0, "hp": s.hp_max("wall", "iron")},
		"c|%d|%d" % [ca + 1, cb]: {"k": "workshop", "tier": "timber", "a": ca + 1, "b": cb, "c": 0, "hp": 200, "parts": {"iron_bar": 1},
			"job": {"item": "light", "left": 9999, "cannon": 1}}}}
	s._index()
	var wall := "e|%d|%d|0" % [ca, cb + 2]
	var mid: Dictionary = s.piece_at(s.forts.c1, s.forts.c1.pieces[wall])
	for k: String in ["light", "mortar"]:
		s.cannons[k] = {"k": k, "x": mid.x, "z": int(mid.z) + 1200, "hp": int(Rules.CANNONS[k].hp), "clan": "", "by": "", "aimed": false, "ax": 0,
			"az": 0, "load": {"powder": 2, "iron_shot": 1, "stone_shot": 1}, "next": 0, "moved": -1000}
	s.players.b.x = mid.x
	s.players.b.z = int(mid.z) + 1300
	s.players.a.x = mid.x
	s.players.a.z = int(mid.z) + 100
	var full: int = s.hp_max("wall", "iron")
	var seen := {}
	for k: String in ["light", "mortar"]:
		s.apply({"c": "cannon_aim", "p": "b", "n": k, "x": mid.x, "z": mid.z})
		s.apply({"c": "cannon_fire", "p": "b", "n": k})
		s.step()
		if s.balls.size() != 1:
			return "the %s did not fire" % k
		var text := JSON.stringify(s.to_dict())
		var back: RefCounted = kind.new()
		if not back.from_dict(JSON.parse_string(text)) or JSON.stringify(back.to_dict()) != text:
			return "a shot in the air does not survive a save"
		for i in 40:
			for e: Dictionary in s.step():
				seen[e.e] = true
		var hp := int(s.forts.c1.pieces[wall].hp)
		if k == "light" and hp != full:
			return "a light cannon hurt iron"
		if k == "mortar" and hp >= full:
			return "a mortar did not hurt iron"
	if not seen.has("splash") or int(s.players.a.hp) >= Rules.HP_MAX:
		return "a shot's splash did not hurt the player beside it"
	if int(s.cannons.light.load.get("powder", 0)) != 1 or int(s.cannons.mortar.load.get("powder", 0)) != 1:
		return "a shot did not take one powder"
	var ev: Array = []
	s.damage_piece("c1", "c|%d|%d" % [ca + 1, cb], "mortar", "b", ev)
	var parts := {}
	for e: Dictionary in ev:
		if e.e == "sack":
			parts = e.items
	if int(parts.get("iron_bar", 0)) != 1 + int(Rules.CANNONS.light.parts.iron_bar) or int(parts.get("carriage", 0)) != int(Rules.CANNONS.light.parts.carriage):
		return "a broken workshop did not drop its parts"
	s.apply({"c": "cannon_push", "p": "b", "n": "light", "on": true})
	s.apply({"c": "goto", "p": "b", "x": s.players.b.x, "z": int(s.players.b.z) + 600})
	var x0 := int(s.cannons.light.z)
	for i in 30:
		s.step()
	if s.cannons.light.by != "b" or int(s.cannons.light.z) <= x0:
		return "a cannon cannot be pushed"
	s.apply({"c": "cannon_push", "p": "b", "on": false})
	s.players.a.x = s.cannons.light.x
	s.players.a.z = s.cannons.light.z
	for i in int(Rules.CANNONS.light.hp) / int(Rules.CANNON.hand):
		s.apply({"c": "hit_cannon", "p": "a", "n": "light"})
		for j in int(Rules.HIT.every):
			s.step()
	if s.cannons.has("light") or s.sacks.is_empty():
		return "a cannon cannot be smashed, or drops nothing"
	var salt := ""
	for nid: String in s.nodes:
		if s.nodes[nid].mat == "pyre_salt":
			salt = nid
	if salt == "":
		return "the world has no pyre salt"
	s.players.b.x = s.nodes[salt].x
	s.players.b.z = s.nodes[salt].z
	var keg := false
	for i in 80:
		s.nodes[salt].charges = 1
		s.players.b.bag = {}
		s.apply({"c": "gather", "p": "b", "n": salt})
		for j in s.GATHER_TICKS + 2:
			for e: Dictionary in s.step():
				if e.e == "keg" and int(s.players.b.bag.get("powder", 0)) == int(Rules.KEG.powder):
					keg = true
		if keg:
			break
	if not keg:
		return "pyre salt never gave a keg"
	var old: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	old["v"] = 3
	for key: String in ["cannons", "balls", "cnseq", "bseq", "assemble"]:
		old.erase(key)
	for pid: String in old.players:
		old.players[pid].erase("grip")
	for nid: String in old.nodes.keys():
		if ["pyre_salt", "grave_dust", "cinder", "hide"].has(old.nodes[nid].mat):
			old.nodes.erase(nid)
	var late: RefCounted = kind.new()
	if not late.from_dict(old, world):
		return "a state from before the cannons does not load"
	if late.players.b.grip != "" or not late.cannons.is_empty() or not late.nodes.has(salt) or late.nodes.size() != s.nodes.size():
		return "a state from before the cannons loads without what phase 4 needs"
	return "ok"

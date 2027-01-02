extends RefCounted

## The shared war of the story's land: every clan, everybody in it, and what they do to each other. The rules alone, on
## war_sim.gd's tick, with no nodes, no clock and no network, so it is the same behind war_host.gd and in a test.
##
## A clan is clan.gd's plain state. People walk by their own game's movement and say where they are (feet), which is
## checked against how fast feet go and against the wards; all else is asked for: blows (fight), clan business (order) and what
## the hands do (use, rope). What is taken from a vault is carried, falls where its carrier does for anybody to pick up, and
## is a clan's once inside its home, or the carrier's own in Ballusbag. A clan without its banner has no land, and its people are
## together again when its leader plants another.
##
## step() returns war_sim.gd's events and its own, each {"t", "e", ...}: o_fired {x0, z0, x, z}, o_wall {clan, key, x, z,
## health, down}, o_rob {clan, p}, o_took {p, goods}, o_drop {p, x, z, goods}, o_got {p, goods}, o_home {p, goods, to: vault |
## bag}, o_pull {clan, p}, o_fallen {clan, name, by}, o_power {clan, p, power, exposed}, o_seized {clan, by, square}, o_raid {clan, by,
## what: begun | gun_set | vault | banner | spiked | leaving | over, from, n, downed, lost},
## o_say {p, text}, o_clans (something of the clans changed).

const Sim := preload("res://scripts/war_sim.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Clan := preload("res://scripts/clan.gd")
const Ward := preload("res://scripts/ward.gd")
const Fame := preload("res://scripts/war_fame.gd")
const O := Rules.ONLINE
const C := Rules.CAMP
const R := Rules.RAID
const VERSION := 1
## A sealed realm's save, which an older server must not take for an open one.
const SEALED := 2
const LEDGER := "res://scripts/war_ledger.gd"
## The Delf, the lookout in Gibbet Wood the King's keep, the drowned hamlet, the Cinder Stair, the Proving Ground, Brimstone Rocks and Malhollow, which go high (land.gd, which a server without the game has no other need of).
const HIGH := [{"x": 16800, "z": -2800, "r": 5400}, {"x": -14000, "z": -6000, "r": 4000}, {"x": 18000, "z": -22000, "r": 4000}, {"x": -18000, "z": 14000, "r": 4000}, {"x": 4800, "z": -20000, "r": 3200}, {"x": 2600, "z": -6200, "r": 2800}, {"x": 54000, "z": -400, "r": 5200}, {"x": 56000, "z": -16000, "r": 3000}]
const FIGHT := ["swing", "block", "dodge", "deflect", "shoot"]
## What a member may ask of clan.gd.
const ORDERS := ["put", "take", "raise", "mend", "patch", "work", "trust", "claim", "unclaim", "leave", "quit", "out", "build", "down", "swap", "plan", "forget", "stamp", "drop", "trade"]
const SIDES := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]

var sim: RefCounted
# Loaded only on a native keeper when first needed. No table dependency for story clients.
const TABLE_FILE := "res://scripts/war_table.gd"
var house: RefCounted
var pacts := []  # one leader-confirmed offer or pact per pair of clans

## clan id -> clan.gd state, with "code" (what a friend types to join) and the game's own among them.
var clans := {}
## player id -> {name, clan, x, z, carry, seen: [clan ids], on, w, r, wear, epoch, at, got, room, fought, push, gone}
var folk := {}
## leader id -> what is left of a clan that lost its land: {name, members}
var lost := {}
## gun id -> {x, z, by, of (clan)}
var guns := {}
## player id -> {what: rob | banner | load, left, hp, of (clan) or g (gun)}
var works := {}
var piles: Array = []
## The world's clock in seconds, for logs and what grows back: whoever runs the realm sets it.
var clock := 0
## Raised whenever something of the clans changed that people are told of.
var rev := 0

## Which realm this is, for as long as it stands (whoever runs it gives it one when the save has none).
var rid := ""
## player id -> what proves that a line is theirs: the hash of their key, of which the id is the beginning (war_host.gd `_proved`).
var seals := {}
## A sealed realm's book of who owns what and what became of each order (war_ledger.gd), or null in an open one, where a player's
## bag is their own game's word.
var ledger: RefCounted

## The code the first clan gets, for a check whose players start together.
var first_code := ""

## "clan id slot" -> [player id, tick] of what was put up lately: who built it may take it down again.
var _fresh := {}
var _bands := {}
var _parties := {}  # band's clan id -> war_party.gd, while its raiders are out
var _raid_at := {}  # band's clan id -> clock of its next raid
## Seconds until the first raid instead of the rules', with no grace for new clans: for a check.
var raid_in := -1
var _downed := {}  # band's clan id -> [clock when each guard fell]
var _again := {}  # band's name -> clock when it settles anew
var _rings := {}
var _extents := {}
var _balls: Array = []
var _out: Array = []
var _rng := RandomNumberGenerator.new()
var _land: Callable
var _mats := {}
var _nodes: Array = []  # the land's gather spots: a sealed realm's alone
var _n := 0


## world: war_world.gd's, with "mats": the ids of the materials there are. land(x, z): where nobody can stand.
func _init(world: Dictionary, land: Callable, seed_: int, now: int) -> void:
	_land = land
	_rng.seed = seed_
	_mats = world.get("mats", {})
	_nodes = world.get("nodes", [])
	clock = now
	sim = Sim.new()
	sim.setup(world.merged({"seed": seed_, "nodes": []}, true))
	sim.blocked = land
	sim.shut = _shut
	sim.between = _between


## Make this a sealed realm: from here on nobody brings goods in from outside. False when this pack has no ledger.
func seal_off() -> bool:
	if ledger == null and ResourceLoader.exists(LEDGER):
		ledger = (load(LEDGER) as GDScript).new()
		for n: Dictionary in _nodes:
			if _mats.has(n.mat):  # what no clan has a use for is not offered
				ledger.spots[n.id] = {"x": int(n.x), "z": int(n.z), "mat": n.mat, "kind": n.kind, "label": n.label, "holds": Sim.charges_of(n.mat), "back": ceili(Sim.back_of(n.mat) * Sim.TICK)}
	return ledger != null


## The game's clans, each on a spot nobody holds. Called once everything saved is back.
func settle_bands() -> void:
	for b: Array in O.bands:
		var id := "band-%s" % b[0]
		if clans.has(id):
			if not _bands.has(id):
				_man(id)
		elif clock >= int(_again.get(b[0], 0)):
			_settle(b)


func _settle(b: Array) -> void:
	var held := {}
	for id in clans:
		for q in clans[id].claims:
			held[q] = true
	var homes: Array = (C.homes as Array).filter(func(h): return not held.has(h[0]))
	if homes.is_empty():
		return
	var h: Array = homes[_rng.randi() % homes.size()]
	var s := Clan.band(b[0], b[1], b[2], clock)
	Clan.settle(s, h[0], h[1], h[2], int(C.tier), C.goods)
	clans[s.id] = s
	_changed(s.id)
	_man(s.id)


func _man(id: String) -> void:
	_n += 1
	_bands[id] = (load("res://scripts/war_band.gd") as GDScript).new(clans[id], {"sim": sim, "tag": "g%d_" % _n}, _land, Callable(), int(C.guards), _rng.randi() | 1, clock)
	_downed[id] = []
	if not _raid_at.has(id):
		_raid_at[id] = clock + (int(O.raid.first) if raid_in < 0 else raid_in)


## Raiders of the game's clans go where the goods are, and only while somebody is there to meet them.
func _raids() -> void:
	for id: String in _bands:
		if _parties.has(id) or clock < int(_raid_at[id]) or Clan.power(clans[id]) < 200:
			continue
		var pick := ""
		var most := 0.0
		for cid: String in clans:
			if _bands.has(cid) or _parties.values().any(func(q): return q.clan.get("id", "") == cid) or raid_in < 0 and clock - int(clans[cid].founded) < int(O.raid.grace):
				continue
			var held := Clan.stored(clans[cid])
			if held < int(O.raid.least) or _here(cid) == 0:
				continue
			var draw := _rng.randf() * held
			if draw > most:
				most = draw
				pick = cid
		if pick == "":
			_raid_at[id] = clock + 30
			continue
		_n += 1
		var n := clampi(int(O.raid.crew) + _here(pick) - 1 + (1 if Clan.stored(clans[pick]) >= int(O.raid.rich) else 0), int(O.raid.crew), int(O.raid.most))
		var party: RefCounted = (load("res://scripts/war_party.gd") as GDScript).new(self, clans[id], clans[pick], _land, "r%d_" % _n, n, _rng.randi() | 1)
		_parties[id] = party
		guns[party.gun_id] = {"x": party.gun.x, "z": party.gun.z, "by": "", "of": id, "raid": id}


## How many of a clan are in the war now.
func _here(cid: String) -> int:
	return clans[cid].members.keys().filter(func(m): return folk.has(m) and folk[m].on).size()


func _parties_tick() -> void:
	for id: String in _parties.keys():
		var party: RefCounted = _parties[id]
		var cid: String = party.at
		for e: Dictionary in party.think():
			if e.e == "raid_spiked":
				_deed(String(e.get("p", "")), "spike")
			match e.e:
				"raid_seized":
					_tell("o_seized", {"clan": cid, "by": clans[id].name, "square": e.square})
					_changed(cid)
					_changed(id)
				"raid_robbed": rev += 1
				"raid_gone": rev += 1
				"raid_begun", "raid_gun_set", "raid_vault", "raid_banner", "raid_spiked", "raid_leaving", "raid_over":
					_tell("o_raid", {"clan": cid, "by": clans[id].name, "what": String(e.e).trim_prefix("raid_"), "from": party.rep.from, "n": party.rep.raiders,
						"downed": party.rep.downed, "lost": party.rep.lost, "spiked": party.rep.spiked, "who": party.told})
		var g: Dictionary = guns[party.gun_id]
		g.x = int(party.gun.x)
		g.z = int(party.gun.z)
		g.by = party.gun.by if party.crew.has(party.gun.by) else ""
		if party.phase == "over":
			_end_party(id, party.rep.downed == party.rep.raiders and not party.rep.spiked)


## The raid is over. A cannon whose people were all cut down is anybody's; else it went with them.
func _end_party(id: String, left: bool) -> void:
	var g: String = _parties[id].gun_id
	_parties.erase(id)
	_raid_at[id] = clock + (roundi(float(O.raid.every) * _rng.randf_range(0.7, 1.3)) if raid_in < 0 else raid_in)
	if left and guns.size() < int(O.guns):
		guns[g].erase("raid")
		guns[g].by = ""
	else:
		guns.erase(g)


## A shot leaves for a wall: whoever fired it.
func fire(at: Vector2i, cid: String, key: String, by := "") -> void:
	var m := _aim_of(cid, key)
	_balls.append([sim.tick + int(R.fly), cid, key, by])
	_tell("o_fired", {"x0": at.x, "z0": at.y, "x": m.x, "z": m.y, "clan": cid})
	if _bands.has(cid):
		_bands[cid].alarm()


func banner_down(cid: String, by: String, called: String) -> void:
	_tell("o_fallen", {"clan": cid, "name": clans[cid].name, "by": called, "who": clans[cid].members.keys()})
	_deed(by, "banner")
	for m in clans[cid].members:
		if folk.has(m) and Fame.rank(folk[m].fame) > 0:
			folk[m].fame = Fame.fallen(folk[m].fame)
			_tell("o_named", {"p": m, "rank": Fame.rank(folk[m].fame), "up": false})
	# What somebody put in while the banner was coming down lies where the vault stood.
	if Clan.stored(clans[cid]) > 0:
		drop("", _vault(clans[cid]).x, _vault(clans[cid]).y, clans[cid].vault.items.duplicate())
	_end(cid)


func drop(id: String, x: int, z: int, goods: Dictionary) -> void:
	_pile(x, z, goods)
	_tell("o_drop", {"p": id, "x": x, "z": z, "goods": goods})


## Goods on the ground. There is an end to how much can lie about: the oldest goes first.
func _pile(x: int, z: int, goods: Dictionary) -> void:
	piles.append({"x": x, "z": z, "goods": goods, "at": sim.tick + 10})
	if piles.size() > int(O.piles):
		piles.pop_front()


## The raid whose cannon this player could spike, or null.
func _spikes(id: String) -> RefCounted:
	for b in _parties:
		if sim.players[id].clan != b and _parties[b].can_spike(id):
			return _parties[b]
	return null


# ---------------------------------------------------------------- people

## Someone comes in under an id their game keeps. Returns where they stand.
func enter(id: String, called: String, w: String, r: String, wear: Array) -> Vector2i:
	if not folk.has(id):
		var b: Dictionary = sim.bank
		folk[id] = {"clan": "", "x": int(b.x), "z": int(b.z), "carry": {}, "seen": [], "power": int(Clan.POWER.start), "owe": {}, "fame": 0, "home": 0, "streak": 0, "due": 0}
	var f: Dictionary = folk[id]
	var there: bool = sim.players.has(id)  # still standing where they left a fight
	for cid in clans:
		if not there and cid != f.clan and Ward.inside(clans[cid], Vector2(f.x, f.z) * 0.01):
			# Nobody waits inside another clan's walls for a quiet hour, nor is carried out through them with what they took: after a
			# stop of whoever runs the realm it still lies in their hands (from_dict), and it stays where they stood.
			_drop_goods(id)
			var by := _mid(clans[cid]) + Vector2i((SIDES[int(clans[cid].gate)] * 1500.0).round())
			f.x = by.x
			f.z = by.y
	called = _plain(called)
	f.merge({"name": called, "on": true, "wear": wear, "epoch": int(f.get("epoch", 0)) + 1, "got": 0, "room": float(f.get("room", O.burst)), "push": [], "gone": 0,
		"at": int(f.get("at", sim.tick)), "back": sim.tick, "aloft": -1, "hammer": 0.0, "hung": sim.tick, "kit": [], "fought": int(f.get("fought", -100000)) if there else -100000}, true)
	if not there:
		sim._run({"c": "join", "p": id, "name": called, "x": f.x, "z": f.z}, [])
	var p: Dictionary = sim.players[id]
	p.name = called
	p.garlic = 0
	p.quiver = int(Rules.SHOT.most)
	p.hx = int(f.x)
	p.hz = int(f.z)
	p.up = 0
	if p.act == "":
		p.w = ""
	arm(id, w, r, wear)
	_enlist(id, f.clan)
	if clans.has(f.clan):
		clans[f.clan].members[id].name = called
	if ledger != null:
		ledger.issue(id)
	rev += 1
	return Vector2i(f.x, f.z)


## What they wear and hold. Nobody changes weapons in the middle of a blow: it is changed once the blow is done.
func arm(id: String, w: String, r: String, wear: Array) -> void:
	var p: Dictionary = sim.players[id]
	folk[id].kit = [w, r, wear] if p.act != "" else []
	if p.act != "":
		return
	p.w = w if sim.gear.has(w) and sim.gear[w].has("dmg") else String(Rules.KIT.weapon)
	p.r = r if sim.gear.has(r) and sim.gear[r].has("power") else ""
	if ledger != null:
		# Everybody strikes with the realm's own blade: what their game says they hold is a look and no more.
		p.w = String(Rules.KIT.weapon)
		p.r = ""
	folk[id].wear = wear


## A name on one line, without signs that cannot be seen.
static func _plain(called: String) -> String:
	var out := ""
	for i in mini(called.length(), 16):
		if called.unicode_at(i) >= 32 and called.unicode_at(i) != 127:
			out += called[i]
	return out if out.strip_edges() != "" else "Nobody"


func rename(id: String, called: String) -> void:
	called = _plain(called)
	folk[id].name = called
	if sim.players.has(id):
		sim.players[id].name = called
	if clans.has(folk[id].clan):
		clans[folk[id].clan].members[id].name = called
		rev += 1


## Their game is gone. In a fight they stand there a while longer.
func leave(id: String) -> void:
	if not folk.has(id) or not folk[id].on:
		return
	folk[id].on = false
	if ledger != null:
		ledger.disconnect_offers(id)
	folk[id].gone = sim.tick + 1
	if sim.tick - int(folk[id].fought) < int(O.linger):
		folk[id].gone = sim.tick + int(O.linger)
	if sim.players.has(id):
		sim.players[id].dx = 0
		sim.players[id].dz = 0


func _enlist(id: String, cid: String) -> void:
	folk[id].clan = cid
	if sim.players.has(id):
		sim.players[id].clan = cid
	works.erase(id)
	for g in guns:
		if guns[g].by == id and guns[g].of != cid:
			guns[g].by = ""


## Where someone's feet are: {x, z, yaw, up, dx, dz, n (which start of theirs this counts from), s (the last tick they were
## told of), b (the last goods for their bag they have taken in)}. Returns {} or where they are put back: {x, z, n}.
func feet(id: String, m: Dictionary) -> Dictionary:
	var f: Dictionary = folk.get(id, {})
	if f.is_empty() or not f.on or not sim.players.has(id):
		return {}
	if not f.owe.is_empty() and int(m.get("b", 0)) >= int(f.owe.n):
		f.owe = {}
	if int(m.get("n", -1)) != int(f.epoch):
		# Word of where they were put may be on its way still, or lost.
		if sim.tick - int(f.back) < 20:
			return {}
		f.back = sim.tick
		return {"x": f.x, "z": f.z, "n": f.epoch}
	var p: Dictionary = sim.players[id]
	var to := Vector2i(int(m.get("x", 0)), int(m.get("z", 0)))
	var was := Vector2i(f.x, f.z)
	f.room = minf(float(f.room) + float(O.feet) * maxi(sim.tick - int(f.at), 0) * Sim.TICK, float(O.burst))
	f.at = sim.tick
	var far := Vector2(to - was).length()
	var no := far > float(f.room) + 60.0 or not Rect2(-40000, -40000, 80000, 80000).has_point(to)
	if not no and far > 0.5:
		for cid in clans:
			if Ward.bars(clans[cid], id, Vector2(was) * 0.01, Vector2(to) * 0.01) != "":
				no = true
	if no:
		f.epoch = int(f.epoch) + 1
		f.back = sim.tick
		return {"x": f.x, "z": f.z, "n": f.epoch}
	f.room = float(f.room) - far
	f.x = to.x
	f.z = to.y
	f.yaw = int(m.get("yaw", 0))
	p.up = _height(f, clampi(int(m.get("up", 0)), 0, 3000))
	p.dx = clampi(int(m.get("dx", 0)), -1000, 1000)
	p.dz = clampi(int(m.get("dz", 0)), -1000, 1000)
	f.got = maxi(int(f.got), mini(int(m.get("s", 0)), sim.tick))
	return {}


## How high above the ground somebody is, of what they say: for longer than a jump lasts only where there is something to
## stand on that the realm knows of, the high places (HIGH) and what clans have built. Else a sword would never reach them.
func _height(f: Dictionary, up: int) -> int:
	if up <= int(Rules.FIGHT.up):
		f.aloft = -1
		return up
	var at := Vector2(f.x, f.z)
	for h in HIGH:
		if at.distance_to(Vector2(h.x, h.z)) < h.r:
			return up
	if int(f.aloft) < 0:
		f.aloft = sim.tick
	for cid in _rings:
		if (_extents[cid] as Rect2i).grow(200).has_point(Vector2i(at)):
			return mini(up, 900)
	return mini(up, 900) if sim.tick - int(f.aloft) < int(O.aloft) else 0


func fight(id: String, c: Dictionary) -> void:
	if not sim.players.has(id) or not folk[id].on or not String(c.get("c", "")) in FIGHT:
		return
	var out := {"c": String(c.c), "p": id, "t": sim.tick, "on": _yes(c.get("on")), "touch": _yes(c.get("touch")), "dx": int(c.get("dx", 0)), "dz": int(c.get("dz", 0))}
	if c.get("k") is String:
		out.k = c.k if c.k in ["light", "heavy", "slam"] else "light"
	if c.get("at") is String:
		out.at = c.at
	if c.c in ["swing", "shoot"]:
		works.erase(id)
	sim.apply(out)


static func _yes(v: Variant) -> bool:
	return v is bool and v


# ---------------------------------------------------------------- a clan's business

## The orders of one run of somebody's game are numbered, so that one sent twice over a bad line is done once. Returns the last
## one done and what was refused of late: [[number, why], ...].
func run_of(id: String, run: String) -> Array:
	var f: Dictionary = folk[id]
	if not f.has("done") or f.run != run:
		f.run = run
		f.done = 0
		f.nos = []
	return [int(f.done), f.nos]


## Whether order number i is still to be done; it counts as done from here on.
func fresh(id: String, i: int) -> bool:
	if i <= int(folk[id].get("done", 0)):
		return false
	folk[id].done = i
	return true


func refused(id: String, i: int, why: String) -> void:
	folk[id].nos = (folk[id].get("nos", []) + [[i, why]]).slice(-40)


## Order number seq of this player's in a sealed realm: done once, with a receipt (war_ledger.gd). What it takes or gives comes
## out of or goes into the bag kept here.
func deal(id: String, seq: int, c: Dictionary) -> Dictionary:
	return ledger.ask(id, seq, c, func(o: Dictionary) -> Array: return _dealt(id, seq, o.duplicate(true)))


func _dealt(id: String, seq: int, c: Dictionary) -> Array:
	if not folk.get(id,{}).get("on",false):
		return ["Reconnect to the realm",{}]
	var bag := {}  # what theirs gains, or loses below 0
	var s: Dictionary = clans.get(folk[id].clan, {}) if folk.has(id) else {}
	var p: Array = c.p if c.get("p") is Array and c.p.size() == 4 else []
	match String(c.get("do", "")):
		"pact":
			return [_pact(id,c,seq),{}]
		"open_house","house":
			if house == null:
				if not ResourceLoader.exists(TABLE_FILE):
					return ["The host has no Lantern House",{}]
				house = (load(TABLE_FILE) as GDScript).new()
			return house.request(id,c,ledger,folk,clock)
		"raid_hand":
			# One request begins work. Only the simulation can finish it, after
			# checking position, walls, interruption and inventory at each step.
			if c.size() != 2 or not c.get("key") in ["ROB", "PULL DOWN", "SPIKE", "FIRE", "TAKE ROPE", "LET GO", "TAKE CANNON"]:
				return ["Unknown action", {}]
			if not folk.get(id, {}).get("on", false) or offer(id) != c.key:
				return ["Out of reach or no longer available", {}]
			use(id)
			return ["", {}]
		"gather":
			if not folk.get(id, {}).get("on", false) or not sim.players.has(id):
				return ["You are not here", {}]
			# Where they stand is what `feet` let them walk to, not what this order says.
			return ledger.gather(id, c, Vector2i(int(folk[id].x), int(folk[id].z)), clock)
		"offer_exchange", "accept_exchange", "cancel_exchange", "decline_exchange":
			if not folk.get(id, {}).get("on", false):
				return ["You are not here", {}]
			if not c.do in ["cancel_exchange", "decline_exchange"]:
				if not folk.get(c.get("who", ""), {}).get("on", false):
					return ["The other trader is not here", {}]
				if not _mats.has(c.get("id")) or not _mats.has(c.get("key")):
					return ["Unknown goods", {}]
			return ledger.exchange(id, seq, c, clock)
		"trade":
			# No profession levels are earned here yet. A declared discount would also change site refunds.
			return ["This realm cannot verify a trade", {}]
		"put", "take":
			if not c.get("n") is int or c.n < 1 or c.n > 5000:
				return ["Choose a whole amount from 1 to 5000",{}]
			if c.do == "take" and int(ledger.row(id).bag.get(c.get("id",""),0)) > ledger.MOST - c.n:
				return ["No room in your bag",{}]
			bag[String(c.get("id", ""))] = int(c.n) if c.do == "take" else -int(c.n)
		"build":
			if not p.is_empty():
				_add(bag, Clan.price_of(p[0]), -1)
		"down", "swap":
			if not p.is_empty():
				# As overworld_build.gd gives it back: less for what is damaged.
				var e: Array = s.get("harm", {}).get(Clan.slot(p), [])
				var left := 1.0 if e.is_empty() or c.do == "swap" else float(e[1]) / float(Clan.BUILT.get(p[0], e[1] if int(e[1]) > 0 else 1))
				for m: String in Clan.price_of(p[0]):
					bag[m] = floori(int(Clan.price_of(p[0])[m]) * left)
				if c.do == "swap":
					_add(bag, Clan.price_of(String(c.get("id", ""))), -1)
		"leave":
			if not s.is_empty():
				_add(bag, s.vault.items)
				_add(bag, Clan.cut(s, _bill(s.site)))
	var owed := {}
	for m: String in bag.keys():
		if int(bag[m]) < 0:
			owed[m] = -int(bag[m])
		elif int(bag[m]) == 0:
			bag.erase(m)
	if not ledger.holds(id, owed):
		return ["You do not carry that much in this realm", {}]
	var no := _order(id, c)
	return [no, bag if no == "" else {}]


# Vault requests have their own receipt stream.
# Open War only. Keep the last result with the vault itself across changes of
# client process/run. A receipt cannot be reused with different terms.
func vault_receipt(id: String, m: Dictionary) -> Dictionary:
	if ledger != null or not folk.has(id) or m.get("realm") != rid or m.get("member") != id:
		return {}
	var prev: Dictionary = folk[id].get("transfer", {})
	var seq: int = int(prev.get("seq", 0))
	for k in ["seq", "n"]:
		if not (m.get(k) is int or m.get(k) is float) or not is_finite(float(m[k])) or m[k] != int(m[k]):
			return {}
	if m.seq == seq and seq > 0:
		return prev if m.get("tx") == prev.tx and m.get("do") == prev.do and m.get("id") == prev.id and m.n == prev.n else {}
	if m.seq != seq + 1 or m.n < 1 or m.n > 5000 or m.get("do") not in ["put", "take"]:
		return {}
	if not m.get("tx") is String or m.tx.length() != 32 or not m.get("id") is String or m.id.length() > 64:
		return {}
	var no := order(id, {"do": m.do, "id": m.id, "n": int(m.n)})
	var receipt := {"seq": seq + 1, "tx": m.tx, "do": m.do, "id": m.id, "n": int(m.n), "why": no}
	folk[id]["transfer"] = receipt
	return receipt


## Ordinary open War commands. Sealed commands enter through deal().
func order(id: String, c: Dictionary) -> String:
	if ledger != null:
		return "This realm requires numbered orders"
	return _order(id, c)


func _order(id: String, c: Dictionary) -> String:
	if not folk.has(id):
		return "You are not here"
	var f: Dictionary = folk[id]
	var what := String(c.get("do", ""))
	if what == "found":
		return _found(id, c)
	if what == "join":
		return _join(id, String(c.get("code", "")))
	if not what in ORDERS:
		return "That is not in the online test yet"
	var s: Dictionary = clans.get(f.clan, {})
	if s.is_empty():
		return "You have no clan yet"
	c = c.duplicate(true)
	c.by = id
	var had: int = s.members.get(id, {}).get("power", 0)
	var put_out: int = s.members.get(c.get("who", ""), {}).get("power", 0)
	match what:
		"put", "take":
			if not _mats.has(c.get("id", "")):
				return "Nobody knows what that is"
			c.n = clampi(int(c.get("n", 0)), 0, 5000)
			if not Clan.holds(s, f.x * 0.01, f.z * 0.01, 3.0):
				return "Go to your vault"
		"work":
			c.n = clampi(int(c.get("n", 0)), 0, 200)
			if not Clan.holds(s, f.x * 0.01, f.z * 0.01, 14.0):
				return "Go to your land"
			# As fast as three stretches at once can be hammered up, and no faster.
			var full := int(Clan.BUILT.get(s.harm[c.key][0], 1)) if s.harm.has(c.get("key", "")) else int(Clan.TIERS[Clan.wall(s, c.get("key", ""))[0]].health)
			f.hammer = minf(float(f.hammer) + (sim.tick - int(f.hung)) * 0.06, 1.5)
			f.hung = sim.tick
			if c.get("key", "") == Clan.KEEP:
				full = roundi(full * Clan.RISE / Clan.KEEP_RISE)
			c.n = mini(c.n, floori(float(f.hammer) * full))
			f.hammer = float(f.hammer) - float(c.n) / full
		"patch":
			var e: Array = s.harm.get(c.get("key", ""), [])
			c.cost = Clan.mend_price(e) if not e.is_empty() else {}
		"build":
			var no := _room_for(f.clan, c.get("p", []))
			if no != "":
				return no
		"down", "swap":
			if not c.get("p") is Array or c.p.size() != 4 or c.do == "swap" and not c.get("id") is String:
				return "Nothing there"
			var by: Array = _fresh.get("%s %s" % [f.clan, Clan.slot(c.p)], ["", 0])
			c.own = by[0] == id and sim.tick - int(by[1]) < int(O.undo)
		"plan":
			if not c.get("pieces") is Array or c.pieces.any(func(p): return not Clan.COST.has(p[0])):
				return "That makes no sense"
			c.look = posmod(int(c.get("look", 0)), 4)
		"forget":
			c.i = int(c.get("i", -1))
		"stamp":
			if not c.get("pieces") is Array or c.pieces.is_empty() or c.pieces.size() > Clan.PLAN_PIECES:
				return "That makes no sense"
			if s.get("built", []).size() + s.site.size() + c.pieces.size() > Clan.BUILT_MOST:
				return "No more room: a clan builds %d pieces at most" % Clan.BUILT_MOST
			var taken := {}
			for p in s.site:
				taken[Clan.slot(p)] = true
			for p in c.pieces:
				var no := _room_for(f.clan, p)
				if no == "" and taken.has(Clan.slot(p)):
					no = "Something is built there"
				if no != "":
					return no
				taken[Clan.slot(p)] = true
			c.cost = _bill(c.pieces)
		"drop":
			c.pieces = s.site.duplicate()
			c.cost = _bill(c.pieces)
			if not s.members.get(id, {}).get("take", false):
				return "The leader has not given you leave to spend"
		"claim", "unclaim":
			var q: Array = _square(c.get("square"))
			if q.is_empty() or q != Clan.square_at(f.x * 0.01, f.z * 0.01):
				return "Stand on the land you mean"
			c.square = q
			if what == "claim":
				var of := holder(q)
				if of != "" and of != f.clan:
					return _overclaim(id, s, of, q)
				if not _open_land(q):
					return "Nobody can hold this land"
		"leave":
			if s.members.get(id, {}).get("rank", "") == "leader":
				var name := String(s.name)
				_end(f.clan)
				_say(id, "%s gives up its land." % name)
				return ""
	var no := Clan.act(s, c, clock)
	if no != "":
		return no
	if what in ["build", "swap"]:
		_fresh["%s %s" % [f.clan, Clan.slot(c.p)]] = [id, sim.tick]
	elif what == "down":
		_fresh.erase("%s %s" % [f.clan, Clan.slot(c.p)])
	if what in ["quit", "out"]:
		var who: String = id if what == "quit" else String(c.who)
		folk[who].power = had if what == "quit" else put_out
		_enlist(who, "")
		_say(who, "You are no longer of %s." % s.name)
	_changed(s.id)
	return ""


static func _bill(pieces: Array) -> Dictionary:
	var out := {}
	for p in pieces:
		_add(out, Clan.price_of(p[0]))
	return out


## "" when nothing of anybody's is in the way of a piece of this clan's.
func _room_for(cid: String, p: Array) -> String:
	var no := Clan.may_build(clans[cid], p)
	if no != "":
		return no
	var at := Clan.slot(p)
	for o in clans:
		if o != cid and (clans[o].get("built", []).any(func(q): return Clan.slot(q) == at) or p[0] in Clan.EDGES and Clan.key_of(p) in Clan.edge(clans[o])):
			return "Something is built there"
	return ""


## The next piece of a clan's plan goes up, while one of its people is there. A roof waits for its walls, and nothing goes up on
## somebody's feet. One that no longer can is given up, its price back in the vault.
func _raise(cid: String) -> void:
	var s: Dictionary = clans[cid]
	var here := folk.values().filter(func(f): return f.on)
	if not here.any(func(f): return f.clan == cid and Clan.holds(s, f.x * 0.01, f.z * 0.01, 12.0)):
		return
	var walls: bool = s.site.any(func(p): return p[0] in Clan.WALLED)
	for p: Array in s.site.duplicate():
		var no := _room_for(cid, p)
		if no == "" and p[0] == "roof" and Clan.walls_round(s, p[1], p[2]) < 2:
			if walls:
				continue
			no = "A roof needs two walls under it"
		if no == "" and p[0] != "roof" and here.any(func(f): return _on_feet(p, Vector2(f.x, f.z) * 0.01)):
			continue
		Clan.act(s, {"do": "drop", "by": _leader(s), "pieces": [p], "cost": {} if no == "" else _bill([p])}, clock)
		if no == "":
			s.get_or_add("built", []).append(p)
		_changed(cid)
		return


static func _on_feet(p: Array, at: Vector2) -> bool:
	match Clan.kind(p[0]):
		"p": return at.distance_to(Vector2(p[1], p[2])) < 1.2
		"cell": return false
	var a := Vector2(p[1], p[2]) * 4.0
	return at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, a + (Vector2(4, 0) if int(p[3]) == 0 else Vector2(0, 4)))) < 0.9


static func _leader(s: Dictionary) -> String:
	for m in s.members:
		if s.members[m].rank == "leader":
			return m
	return ""


static func _square(v: Variant) -> Array:
	return [int(v[0]), int(v[1])] if v is Array and v.size() == 2 else []


func holder(q: Array) -> String:
	for cid in clans:
		if q in clans[cid].claims:
			return cid
	return ""


func _open_land(q: Array) -> bool:
	var a := Vector2i(int(q[0]), int(q[1])) * 2000
	var town: Dictionary = sim.town
	return not bool(_land.call(a.x + 1000, a.y + 1000)) and Vector2(a.x + 1000 - int(town.x), a.y + 1000 - int(town.z)).length() > float(town.r) + 1600.0


func _found(id: String, c: Dictionary) -> String:
	var f: Dictionary = folk[id]
	if f.clan != "":
		return "You have a clan already"
	var q := _square(c.get("square"))
	var v := _square(c.get("vault_at"))
	if q.is_empty() or v.is_empty() or Clan.square_at(v[0], v[1]) != q or not Clan.square_at(f.x * 0.01, f.z * 0.01) == q:
		return "Stand on the land you mean"
	if holder(q) != "":
		return "%s holds this land" % clans[holder(q)].name
	if not _open_land(q):
		return "Nobody can hold this land"
	var s := {}
	_n += 1
	var no := Clan.act(s, {"do": "found", "by": id, "by_name": f.name, "name": String(c.get("name", "")), "mask": c.get("mask", ""), "cord": c.get("cord", ""),
		"square": q, "gate": clampi(int(c.get("gate", 0)), 0, 3), "vault_at": v}, clock)
	if no != "":
		return no
	if clans.values().any(func(o): return String(o.name).to_lower() == String(s.name).to_lower()):
		return "Another clan has that name"
	s.id = "c%s-%d" % [id, clock + _n]
	s.code = _code()
	s.built = []
	clans[s.id] = s
	# The people of a clan that lost its land are together again, with the power they had left.
	s.members[id].power = mini(int(f.power), int(Clan.POWER.start))
	var old: Dictionary = lost.get(id, {})
	lost.erase(id)
	for m in old.get("members", {}):
		if folk.has(m) and folk[m].clan == "":
			s.members[m] = old.members[m]
			s.members[m].power = int(folk[m].power)
			_enlist(m, s.id)
			_say(m, "%s has land again." % s.name)
	_enlist(id, s.id)
	if not guns.values().any(func(g): return g.of == s.id):
		var by: Vector2 = SIDES[int(s.gate)]
		var at := Vector2(q[0] + 0.5, q[1] + 0.5) * 2000.0 + by * 600.0 + by.orthogonal() * 400.0
		if guns.size() >= int(O.guns):
			_scrap()
		guns["n%d" % _n] = {"x": roundi(at.x), "z": roundi(at.y), "by": "", "of": s.id}
	_changed(s.id)
	return ""


## One cannon fewer: nobody's first, else the oldest that stands idle.
func _scrap() -> void:
	for nobodys in [true, false]:
		for g in guns:
			if guns[g].by == "" and not guns[g].has("raid") and (guns[g].of == "" or not nobodys):
				guns.erase(g)
				return


func _code() -> String:
	if first_code != "":
		var given := first_code
		first_code = ""
		return given
	var letters := "ABCDEFGHJKLMNPQRSTUVWXYZ"
	while true:
		var out := ""
		for i in 5:
			out += letters[_rng.randi() % letters.length()]
		if not clans.values().any(func(s): return s.get("code", "") == out):
			return out
	return ""


func _join(id: String, code: String) -> String:
	code = code.strip_edges().to_upper()
	if folk[id].clan != "":
		return "You have a clan already"
	for cid in clans:
		var s: Dictionary = clans[cid]
		if code != "" and s.get("code", "") == code:
			var no := Clan.act(s, {"do": "join", "by": id, "by_name": folk[id].name}, clock)
			if no == "":
				# Power is a person's own: a new clan does not give back what was lost in the last.
				s.members[id].power = mini(int(folk[id].power), int(Clan.POWER.start))
				_enlist(id, cid)
				_changed(cid)
				for m in s.members:
					_say(m, "%s is of %s now." % [folk[id].name, s.name])
			return no
	return "No clan has that code"


func _pact(id: String, c: Dictionary, seq: int) -> String:
	var own: String = folk.get(id,{}).get("clan","")
	var other: String = c.get("who","")
	if not folk.get(id,{}).get("on",false) or clans.get(own,{}).get("members",{}).get(id,{}).get("rank")!="leader":
		return "Only your leader may change alliances"
	if own == other or not clans.has(other) or _bands.has(other) or clans[other].get("band",false):
		return "Choose another player clan"
	var row := _relation(own,other)
	var action: String = c.get("key","")
	if action=="offer":
		if not row.is_empty() or c.get("id","")!="":
			return "Check the current alliance"
		row = {"a":own,"b":other,"token":ledger.mark({"by":id,"seq":seq}),"active":false}
		pacts.append(row)
	elif row.is_empty() or row.token!=c.get("id"):
		return "The offer has changed"
	elif action=="accept" and not row.active and row.b==own:
		row.active = true
		# A delayed decline cannot end the resulting alliance.
		row.token = ledger.mark({"by":id,"seq":seq})
	elif action=="end":
		pacts.erase(row)
	else:
		return "Only the invited leader can accept"
	_refresh_pacts()
	for cid in [own,other]:
		var partner: String = other if cid==own else own
		ledger.record(clans[cid].members.keys(),"pact",clock,{"other":partner,"action":action})
	rev += 1
	return ""


func _relation(a: String,b: String) -> Dictionary:
	for row in pacts:
		if (row.a==a and row.b==b) or (row.a==b and row.b==a):
			return row
	return {}


func _refresh_pacts() -> void:
	sim.allies.clear()
	for row in pacts:
		if row.active:
			sim.allies.get_or_add(row.a,[]).append(row.b)
			sim.allies.get_or_add(row.b,[]).append(row.a)


func diplomacy(id: String) -> Array:
	var own: String = folk.get(id,{}).get("clan","")
	if not clans.has(own):
		return []
	var rows := []
	for cid in clans:
		if cid==own or _bands.has(cid) or clans[cid].get("band",false):
			continue
		var row := _relation(own,cid)
		var status := "none"
		if not row.is_empty():
			status = "allied" if row.active else ("offered" if row.a==own else "invited")
		elif cid not in folk[id].seen and not clans[cid].members.keys().any(func(p):return folk.get(p,{}).get("on",false)):
			continue
		rows.append({"id":cid,"name":clans[cid].name,"relation":status,"token":row.get("token","")})
	return rows


func _overclaim(id: String, s: Dictionary, of: String, q: Array) -> String:
	if sim.allied(s.id,of):
		return "You are allies"
	if s.members[id].rank != "leader":
		return "Only the leader claims land"
	var no := Clan.overclaim(s, clans[of], q, clock)
	if no == "":
		_tell("o_seized", {"clan": of, "by": s.name, "square": q})
		_changed(of)
		_changed(s.id)
	return no


## The clan has no land any more, by its leader's word or by a raid. Its cannon stays where it stands, for whoever comes.
func _end(cid: String) -> void:
	var s: Dictionary = clans[cid]
	clans.erase(cid)
	if not pacts.is_empty():
		pacts = pacts.filter(func(row):return cid!=row.a and cid!=row.b)
		_refresh_pacts()
	_rings.erase(cid)
	_extents.erase(cid)
	if _parties.has(cid):
		_parties[cid].disband()
		_end_party(cid, false)
	_raid_at.erase(cid)
	if _bands.has(cid):
		for g: String in _bands[cid].crew.keys():
			_bands[cid]._drop_now(g)
		_bands.erase(cid)
		_again[s.name] = clock + int(O.again)
	else:
		for m in s.members:
			if s.members[m].rank == "leader":
				lost[m] = {"name": s.name, "members": s.members.duplicate(true)}
				lost[m].members.erase(m)
		for m in s.members:
			if folk.has(m):
				folk[m].power = int(s.members[m].power)
				_enlist(m, "")
	for g in guns:
		if guns[g].of == cid:
			guns[g].of = ""
			guns[g].by = ""
	for w in works.keys():
		if works[w].get("of", "") == cid:
			works.erase(w)
	_changed(cid)


func _changed(cid: String) -> void:
	rev += 1
	_rings.erase(cid)
	if clans.has(cid):
		_rings[cid] = _ring(clans[cid])
		_extents[cid] = _extent(clans[cid])
		if _bands.has(cid):
			_bands[cid].walls()
		for b in _parties:
			if _parties[b].clan.get("id", "") == cid:
				_parties[b].walls()


# ---------------------------------------------------------------- walls

static func _ring(s: Dictionary) -> Array:
	var out: Array = []
	var ks: Array = Clan.edge(s)
	for i in ks.size():
		var at: PackedStringArray = (ks[i] as String).split(",")
		var a := Vector2i(int(at[0]), int(at[1])) * 400
		var w: Array = Clan.wall(s, ks[i])
		if int(w[1]) > 0:
			out.append({"k": ks[i], "a": a, "b": a + (Vector2i(400, 0) if int(at[2]) == 0 else Vector2i(0, 400)), "gate": i == 0, "top": R.top[w[0]], "built": ""})
	# What its people built: a doorway is its two posts.
	for p in s.get("built", []):
		if not p[0] in Clan.EDGES or not Clan._held(s, p):
			continue
		var a := Vector2i(p[1], p[2]) * 400
		var way := Vector2i(1, 0) if int(p[3]) == 0 else Vector2i(0, 1)
		for part: Array in [[0, 130], [270, 400]] if p[0] == "door" else [[0, 400]]:
			out.append({"k": Clan.slot(p), "a": a + way * part[0], "b": a + way * part[1], "gate": false, "top": 110 if p[0] == "fence" else 300, "built": p[0]})
	return out


## The land a clan's walls stand on, in centimetres.
static func _extent(s: Dictionary) -> Rect2i:
	var out := Rect2i(int(s.claims[0][0]) * 2000, int(s.claims[0][1]) * 2000, 2000, 2000)
	for q in s.claims:
		out = out.merge(Rect2i(int(q[0]) * 2000, int(q[1]) * 2000, 2000, 2000))
	return out.grow(100)


func _shut(x: int, z: int, side: String) -> bool:
	for cid in _rings:
		if not (_extents[cid] as Rect2i).has_point(Vector2i(x, z)):
			continue
		for w: Dictionary in _rings[cid]:
			if not (w.gate and side == cid) and x >= w.a.x - 20 and x <= w.b.x + 20 and z >= w.a.y - 20 and z <= w.b.y + 20:
				return true
	return false


func _between(p: Dictionary, q: Dictionary) -> bool:
	var a := Vector2(p.x, p.z)
	var b := Vector2(q.x, q.z)
	var up := maxi(int(p.get("up", 0)), int(q.get("up", 0)))
	var way := Rect2i(Vector2i(a), Vector2i.ZERO).expand(Vector2i(b)).grow(1)
	for cid in _rings:
		if not way.intersects(_extents[cid]):
			continue
		for w: Dictionary in _rings[cid]:
			if w.built != "fence" and up < int(w.top) - 60 and Geometry2D.segment_intersects_segment(a, b, Vector2(w.a), Vector2(w.b)) != null:
				return true
	return false


# ---------------------------------------------------------------- hands: the vault, the banner and the cannons

static func _vault(s: Dictionary) -> Vector2i:
	return Vector2i(int(s.vault.at[0]) * 100, int(s.vault.at[1]) * 100)


static func _mid(s: Dictionary) -> Vector2i:
	return Vector2i(int(s.claims[0][0]) * 2000 + 1000, int(s.claims[0][1]) * 2000 + 1000)


func _far(id: String, to: Vector2i) -> float:
	return Vector2(int(sim.players[id].x) - to.x, int(sim.players[id].z) - to.y).length()


## No hand goes through a wall.
func _reaches(id: String, to: Vector2i) -> bool:
	return not _between(sim.players[id], {"x": to.x, "z": to.y})


func _gun_near(id: String) -> String:
	var best := ""
	var near := float(C.gun_reach)
	for g in guns:
		if guns[g].has("raid"):
			continue
		var d := _far(id, Vector2i(guns[g].x, guns[g].z))
		if d < near:
			near = d
			best = g
	return best


func _pulled(id: String) -> String:
	for g in guns:
		if guns[g].by == id:
			return g
	return ""


## What a cannon standing there would hit, as [clan id, key]: a keep with no wall in the way, else the nearest stretch or
## watchtower (it stands above the walls) that is not the clan's own, or [].
func target(at: Vector2i, own: String) -> Array:
	for cid in clans:
		if cid != own and not sim.allied(own,cid) and Clan.keep_stands(clans[cid]) and Vector2(_vault(clans[cid]) - at).length() < float(C.range) and not _between({"x": at.x, "z": at.y}, {"x": _vault(clans[cid]).x, "z": _vault(clans[cid]).y}):
			return [cid, Clan.KEEP]
	var best: Array = []
	var near := float(C.range)
	for cid in _rings:
		if cid == own or sim.allied(own,cid):
			continue
		for w: Dictionary in _rings[cid]:
			var d := Vector2((w.a + w.b) / 2 - at).length()
			if d < near:
				near = d
				best = [cid, w.k]
		for w: Dictionary in Clan.watches(clans[cid], clans[cid].get("built", [])):
			var d := Vector2(Vector2i(w.at[0], w.at[1]) * 100 - at).length()
			if d < near:
				near = d
				best = [cid, w.key]
	return best


## The spot a shot at this key goes to.
func _aim_of(cid: String, key: String) -> Vector2i:
	if key == Clan.KEEP:
		return _vault(clans[cid])
	if key.begins_with("p|"):
		var at := key.split("|")
		return Vector2i(int(at[1]), int(at[2])) * 100
	return _mid_of(key)


## What this player's hands can do here: a word for the button, or "".
func offer(id: String) -> String:
	var p: Dictionary = sim.players.get(id, {})
	if p.is_empty():
		return ""
	for b in _parties:
		if _parties[b].works.has(id):
			return "SPIKING"
	if works.has(id):
		return {"rob": "TAKING", "banner": "PULLING DOWN", "load": "LOADING"}[works[id].what]
	if _pulled(id) != "":
		return "LET GO"
	if p.act != "" or int(p.get("up", 0)) > 100:
		return ""
	for cid in clans:
		var s: Dictionary = clans[cid]
		if cid == p.clan or sim.allied(cid,p.clan) or _far(id, _mid(s)) > 1500.0:
			continue
		if Clan.stored(s) > 0 and not Clan.keep_stands(s) and _far(id, _vault(s)) <= float(C.reach) and _reaches(id, _vault(s)):
			return "ROB"
		if Clan.stored(s) == 0 and _far(id, _mid(s)) <= float(C.reach) and _reaches(id, _mid(s)):
			return "PULL DOWN"
	if _spikes(id) != null:
		return "SPIKE"
	var g := _gun_near(id)
	if g == "" or p.clan == "" or guns[g].by != "":
		return ""
	if sim.allied(guns[g].of,p.clan):
		return ""
	if guns[g].of != p.clan:
		return "TAKE CANNON"
	return "FIRE" if not target(Vector2i(guns[g].x, guns[g].z), p.clan).is_empty() else "TAKE ROPE"


func use(id: String) -> void:
	match offer(id):
		"LET GO":
			guns[_pulled(id)].by = ""
		"TAKE ROPE", "TAKE CANNON":
			rope(id)
		"SPIKE":
			_spikes(id).spike(id)
		"FIRE":
			works[id] = {"what": "load", "left": roundi(float(C.load) / Sim.TICK), "hp": int(sim.players[id].hp), "g": _gun_near(id)}
		"ROB":
			for cid in clans:
				if cid != sim.players[id].clan and not sim.allied(cid,sim.players[id].clan) and Clan.stored(clans[cid]) > 0 and not Clan.keep_stands(clans[cid]) and _far(id, _vault(clans[cid])) <= float(C.reach) and _reaches(id, _vault(clans[cid])):
					works[id] = {"what": "rob", "left": int(C.rob_every), "hp": int(sim.players[id].hp), "of": cid}
					_tell("o_rob", {"clan": cid, "p": id})
					break
		"PULL DOWN":
			for cid in clans:
				if cid != sim.players[id].clan and not sim.allied(cid,sim.players[id].clan) and Clan.stored(clans[cid]) == 0 and _far(id, _mid(clans[cid])) <= float(C.reach) and _reaches(id, _mid(clans[cid])):
					works[id] = {"what": "banner", "left": int(R.banner), "hp": int(sim.players[id].hp), "of": cid}
					_tell("o_pull", {"clan": cid, "p": id})
					break


## Take the rope of the cannon beside them: a clan's own, or somebody else's, which is theirs from then on.
func rope(id: String) -> void:
	var g := _gun_near(id)
	if g == "" or works.has(id) or not sim.players.has(id) or sim.players[id].clan == "" or guns[g].by != "" or _pulled(id) != "":
		return
	if sim.allied(guns[g].of,sim.players[id].clan):
		return
	guns[g].by = id
	guns[g].of = sim.players[id].clan


func _hands_tick() -> void:
	for id: String in works.keys():
		if not works.has(id):
			continue  # the banner fell under somebody else's hands
		var w: Dictionary = works[id]
		var p: Dictionary = sim.players.get(id, {})
		var at := Vector2i.ZERO
		if w.has("of") and clans.has(w.of):
			at = _vault(clans[w.of]) if w.what == "rob" else _mid(clans[w.of])
		elif w.has("g") and guns.has(w.g):
			at = Vector2i(guns[w.g].x, guns[w.g].z)
		if p.is_empty() or p.act != "" or int(p.hp) < int(w.hp) or int(p.get("up", 0)) > 100 or _far(id, at) > float(C.reach) + 60.0:
			works.erase(id)
			continue
		if w.has("of") and (not clans.has(w.of) or p.clan == w.of or sim.allied(p.clan,w.of) or not _reaches(id, at)
				or w.what == "banner" and Clan.stored(clans[w.of]) != 0):
			works.erase(id)
			continue
		w.left -= 1
		if w.left > 0:
			continue
		match w.what:
			"rob":
				var s: Dictionary = clans[w.of]
				var most := ""
				for m in s.vault.items:
					if most == "" or int(s.vault.items[m]) > int(s.vault.items[most]):
						most = m
				if most == "" or Clan.keep_stands(s):
					works.erase(id)
					continue
				var goods := {most: mini(int(C.rob), int(s.vault.items[most]))}
				Clan.act(s, {"do": "rob", "by": id, "by_name": p.name, "goods": goods}, clock)
				_add(folk[id].carry, goods)
				_tell("o_took", {"p": id, "goods": goods})
				if ledger != null:
					ledger.record(s.members.keys(), "robbed", clock, {"goods": goods})
				w.left = int(C.rob_every)
				rev += 1
				if Clan.stored(s) == 0:
					works.erase(id)
			"banner":
				works.erase(id)
				banner_down(w.of, id, p.name)
			"load":
				works.erase(id)
				var hit := target(at, p.clan)
				if not hit.is_empty():
					fire(at, hit[0], hit[1], id)
	for g in guns:
		var id: String = guns[g].by
		if id == "" or guns[g].has("raid"):
			continue
		if not sim.players.has(id) or sim.players[id].act != "" or not folk[id].on:
			guns[g].by = ""
			continue
		var back := Vector2(int(guns[g].x) - int(sim.players[id].x), int(guns[g].z) - int(sim.players[id].z))
		if back.length() > 1500.0:
			guns[g].by = ""
		elif back.length() > 220.0:
			back = back.normalized() * 220.0
			guns[g].x = roundi(int(sim.players[id].x) + back.x)
			guns[g].z = roundi(int(sim.players[id].z) + back.y)


static func _mid_of(k: String) -> Vector2i:
	var at := k.split(",") if not k.contains("|") else k.trim_prefix("edge|").split("|")
	return Vector2i(int(at[0]), int(at[1])) * 400 + (Vector2i(200, 0) if int(at[2]) == 0 else Vector2i(0, 200))


func _balls_tick() -> void:
	for b: Array in _balls.duplicate():
		if sim.tick < int(b[0]):
			continue
		_balls.erase(b)
		if sim.allied(folk.get(b[3],{}).get("clan",""),b[1]):
			continue
		if b[2] == Clan.KEEP:
			if clans.has(b[1]) and Clan.keep_stands(clans[b[1]]):
				var held := Clan.hit_built(clans[b[1]], Clan.KEEP, "tenshu", int(R.shot[1]))
				var v := _vault(clans[b[1]])
				_changed(b[1])
				_tell("o_wall", {"clan": b[1], "key": b[2], "x": v.x, "z": v.y, "health": held, "down": held <= 0, "built": false, "keep": true})
			continue
		if String(b[2]).begins_with("p|"):
			if clans.has(b[1]) and Clan.watches(clans[b[1]], clans[b[1]].get("built", [])).any(func(w): return w.key == b[2]):
				var held := Clan.hit_built(clans[b[1]], b[2], "watch", int(R.shot[1]))
				var v := _aim_of(b[1], b[2])
				_changed(b[1])
				_tell("o_wall", {"clan": b[1], "key": b[2], "x": v.x, "z": v.y, "health": held, "down": held <= 0, "built": true, "tower": true})
			continue
		var stands: Array = _rings.get(b[1], []).filter(func(w): return w.k == b[2])
		if stands.is_empty():
			continue
		var s: Dictionary = clans[b[1]]
		var what := String(stands[0].built)
		var left := 0
		if what == "":
			Clan.hit(s, b[2], int(R.shot[Clan.wall(s, b[2])[0]]))
			left = Clan.wall(s, b[2])[1]
		else:
			left = Clan.hit_built(s, b[2], what, int(R.shot[{"fence": 0, "stone": 2}.get(what, 1)]))
			Clan.fell(s)
		var m := _mid_of(b[2])
		_changed(b[1])
		_tell("o_wall", {"clan": b[1], "key": b[2], "x": m.x, "z": m.y, "health": left, "down": left <= 0, "built": what != ""})
		if left <= 0 and b.size() > 3:
			_deed(b[3], "wall")


## Watchtowers shoot at strangers near them, somebody of the clan at home or not. Nobody is shot at on their own clan's land.
var _watch_next := {}


func _watch_tick() -> void:
	if sim.tick % 5 != 0:
		return
	for cid: String in clans:
		var s: Dictionary = clans[cid]
		if int(s.vault.items.get(Clan.WATCH.arrow, 0)) < 1:
			continue
		var towers := Clan.watches(s, s.get("built", []))
		if towers.is_empty():
			continue
		var ids: Array = sim.players.keys().filter(func(id: String) -> bool:
			var p: Dictionary = sim.players[id]
			return p.clan != cid and not sim.allied(p.clan,cid) and not (clans.has(p.clan) and Clan.holds(clans[p.clan], p.x * 0.01, p.z * 0.01)))
		for w: Dictionary in towers:
			var k: String = cid + String(w.key)
			if sim.tick >= int(_watch_next.get(k, 0)) and int(s.vault.items.get(Clan.WATCH.arrow, 0)) > 0 \
					and sim.watch_loose(cid, Vector2i(w.at[0], w.at[1]) * 100, ids, Clan.WATCH, _out):
				Clan.act(s, {"do": "loose"}, clock)
				_watch_next[k] = sim.tick + roundi(Clan.WATCH.every / Sim.TICK)
				rev += 1


## Carried goods: picked up where they lie, and somebody's own once they are home.
func _goods_tick() -> void:
	# JSON can reorder accounts. Resolve simultaneous pickups the same way on either side of a restart.
	var people := folk.keys()
	if ledger != null and not piles.is_empty():
		people.sort()
	for id: String in people:
		var f: Dictionary = folk[id]
		if not f.on or not sim.players.has(id):
			continue
		for pl: Dictionary in piles.duplicate():
			if _far(id, Vector2i(pl.x, pl.z)) <= 220.0 and int(sim.players[id].up) < 150 and sim.tick >= int(pl.at):
				piles.erase(pl)
				_add(f.carry, pl.goods)
				_tell("o_got", {"p": id, "goods": pl.goods})
		if ledger != null and int(f.due) > 0:
			ledger.give(id, {"garlic": f.due})
			f.due = 0
		if int(f.due) > 0 and f.owe.is_empty():
			# A price collected is paid into the bag wherever they stand.
			f.owe_n = maxi(int(f.get("owe_n", 0)) + 1, clock)
			f.owe = {"n": f.owe_n, "goods": {"garlic": f.due}}
			f.due = 0
		if f.carry.is_empty() or works.has(id):
			continue
		var s: Dictionary = clans.get(f.clan, {})
		if not s.is_empty() and Ward.inside(s, Vector2(f.x, f.z) * 0.01):
			Clan.act(s, {"do": "won", "goods": f.carry}, clock)
			_tell("o_home", {"p": id, "goods": f.carry, "to": "vault"})
			_deed(id, "home", _count(f.carry))
			f.carry = {}
			rev += 1
		elif sim.in_town(sim.players[id]) and f.owe.is_empty():
			if ledger != null:
				ledger.give(id, f.carry)
			else:
				# Owed until their game says it has them in the bag: a line may drop at any moment.
				f.owe_n = maxi(int(f.get("owe_n", 0)) + 1, clock)
				f.owe = {"n": f.owe_n, "goods": f.carry}
			_tell("o_home", {"p": id, "goods": f.carry, "to": "bag"})
			_deed(id, "home", _count(f.carry))
			f.carry = {}


static func _count(goods: Dictionary) -> int:
	var n := 0
	for m in goods:
		n += int(goods[m])
	return n


static func _add(to: Dictionary, goods: Dictionary, sign := 1) -> void:
	for m in goods:
		to[m] = int(to.get(m, 0)) + int(goods[m]) * sign


# ---------------------------------------------------------------- one tick

func _tell(e: String, more := {}) -> void:
	_out.append({"t": sim.tick, "e": e}.merged(more))
	if ledger == null:
		return
	# Record only the actual consequences. Clan members retain their account even after a banner falls.
	match e:
		"o_took", "o_drop", "o_got", "o_home":
			var details := {"goods": more.goods}
			if e == "o_home":
				details["to"] = more.to
			ledger.record([more.p], e, clock, details)
		"o_wall", "o_fallen", "o_seized":
			var owners: Array = clans[more.clan].members.keys()
			ledger.record(owners, e, clock, {"health": more.health, "down": more.down} if e == "o_wall" else {})
		"o_raid":
			if more.what == "over":
				ledger.record(more.who, e, clock, {"goods": more.lost, "downed": more.downed, "spiked": more.spiked})


func _say(id: String, text: String) -> void:
	_tell("o_say", {"p": id, "text": text})


func step() -> Array:
	var at := {}
	for id: String in folk:
		if not sim.players.has(id):
			# Carrying when the realm was stopped, and not back since: it falls as it does for anybody who leaves.
			if not folk[id].on and not folk[id].carry.is_empty() and sim.tick >= int(folk[id].gone):
				_drop_goods(id)
			continue
		var f: Dictionary = folk[id]
		if not f.on and sim.tick >= int(f.gone):
			f.push = []
			_drop_goods(id)
			sim.players[id].clan = ""
			sim._run({"c": "leave", "p": id}, [])
			works.erase(id)
			continue
		if not f.kit.is_empty() and sim.players[id].act == "":
			arm(id, f.kit[0], f.kit[1], f.kit[2])
		# Where they say they are, and what the rules moved them by since that they have not heard of yet.
		var p: Dictionary = sim.players[id]
		var x := int(f.x)
		var z := int(f.z)
		f.push = (f.push as Array).filter(func(h): return h[0] > int(f.got))
		for h: Array in f.push:
			x += int(h[1])
			z += int(h[2])
		p.hx = x
		p.hz = z
		if p.act != "":
			p.x = x
			p.z = z
		at[id] = Vector2i(x, z)
	for b in _bands:
		_bands[b].think()
	_parties_tick()
	var ev: Array = sim.step()
	for e: Dictionary in ev:
		_out.append(e)
		match e.e:
			"downed": _down(e)
			"struck", "blocked", "parried", "dodged", "shot_hit", "deflected":
				for k in ["p", "by"]:
					if folk.has(e.get(k, "")):
						folk[e[k]].fought = sim.tick
	for id: String in at:
		var p: Dictionary = sim.players.get(id, {})
		if not p.is_empty() and at[id] != Vector2i(p.x, p.z):
			folk[id].push.append([sim.tick, int(p.x) - at[id].x, int(p.z) - at[id].y])
	_watch_tick()
	_hands_tick()
	_balls_tick()
	_goods_tick()
	if sim.tick % 10 == 0:
		_second()
	var out := _out
	_out = []
	return out


## Once a second: plans go up, power grows back while people play, guards come back, and what each has laid eyes on.
func _second() -> void:
	if house != null:
		house.expire(ledger,clock)
	var grow: bool = sim.tick % (int(Clan.POWER.every) * 10) == 0
	for id: String in folk:
		var f: Dictionary = folk[id]
		if not f.on:
			continue
		if grow and clans.has(f.clan):
			Clan.act(clans[f.clan], {"do": "rest", "by": id, "n": int(Clan.POWER.rest)}, clock)
			rev += 1
		elif grow:
			f.power = maxi(int(f.power), mini(int(f.power) + int(Clan.POWER.rest), int(Clan.POWER.start)))
		for cid in clans:
			if not cid in f.seen and Vector2(Vector2i(f.x, f.z) - _mid(clans[cid])).length() < float(O.seen) * 100.0:
				f.seen.append(cid)
				rev += 1
	for cid in clans.keys():
		if not clans[cid].site.is_empty():
			_raise(cid)
	if sim.tick % 600 == 0:
		for k in _fresh.keys():
			if sim.tick - int(_fresh[k][1]) > int(O.undo):
				_fresh.erase(k)
	for cid in _bands:
		if grow:
			Clan.act(clans[cid], {"do": "rest", "by": "band", "n": int(Clan.POWER.rest)}, clock)
		var gone: Array = _downed[cid]
		_downed[cid] = gone.filter(func(t): return clock - int(t) < int(C.back))
		if _downed[cid].size() < gone.size() and _bands[cid].phase == "quiet":
			_bands[cid].guards(int(C.guards) - _downed[cid].size(), clock)
		elif _downed[cid].size() < gone.size():
			_downed[cid] = gone  # not in the middle of a fight
	if sim.tick % 100 == 0:
		settle_bands()
	_raids()


## A deed for somebody's war name (war_fame.gd); nothing for the game's own people.
func _deed(id: String, deed: String, n := 1) -> void:
	if not folk.has(id):
		return
	var f: Dictionary = folk[id]
	var was := Fame.rank(f.fame)
	f.fame = int(f.fame) + Fame.worth(deed, n, int(f.home))
	if deed == "home":
		f.home = int(f.home) + n
	if Fame.rank(f.fame) != was:
		_tell("o_named", {"p": id, "rank": Fame.rank(f.fame), "up": true})


## Who downed whom: the one's row of downs grows and may put a price on their head, the other's ends and theirs is paid.
func _prices(e: Dictionary) -> void:
	var by: Dictionary = folk.get(e.by, {})
	var f: Dictionary = folk.get(e.p, {})
	if not by.is_empty() and e.by != e.p:
		by.streak = int(by.streak) + 1
		_deed(e.by, "down")
		if Fame.price(by.streak) > Fame.price(by.streak - 1):
			_tell("o_price", {"p": e.by, "name": by.name, "price": Fame.price(by.streak)})
	if f.is_empty():
		return
	var n := Fame.price(f.streak)
	f.streak = 0
	if n > 0:
		if not by.is_empty() and e.by != e.p:
			by.due = int(by.due) + n
			_deed(e.by, "price")
		_tell("o_paid", {"p": e.p, "name": f.name, "by": by.get("name", ""), "price": n})


func _down(e: Dictionary) -> void:
	# One player downed by another, not by the game's own clans: what costs an edge and leaves a whetstone (Tune.HONE).
	e["pk"] = folk.has(e.p) and folk.has(e.get("by", "")) and e.by != e.p
	works.erase(e.p)
	_prices(e)
	if sim.players.has(e.by):
		sim.players[e.by].kills = []
	for cid in _bands:
		var b: RefCounted = _bands[cid]
		if b.crew.has(e.p):
			_downed[cid].append(clock)
			Clan.act(clans[cid], {"do": "died", "by": "band"}, clock)
			rev += 1
			b._drop_now(e.p)
			return
	for b in _parties:
		if _parties[b].crew.has(e.p):
			rev += 1
		_parties[b].downed(e)
	if not folk.has(e.p):
		return
	var f: Dictionary = folk[e.p]
	_drop_goods(e.p, int(e.x), int(e.z))
	var p: Dictionary = sim.players[e.p]
	if clans.has(f.clan):
		var s: Dictionary = clans[f.clan]
		Clan.act(s, {"do": "died", "by": e.p}, clock)
		rev += 1
		_tell("o_power", {"clan": f.clan, "p": e.p, "power": Clan.power(s), "exposed": Clan.exposed(s)})
		var by := _mid(s) + Vector2i((SIDES[int(s.gate)] * 450.0).round())
		p.x = by.x
		p.z = by.y
		e.to = "banner"
	f.x = int(p.x)
	f.z = int(p.z)
	p.hx = f.x
	p.hz = f.z
	f.push = []
	f.epoch = int(f.epoch) + 1
	f.back = sim.tick
	e.tx = f.x
	e.tz = f.z
	e.n = f.epoch


func _drop_goods(id: String, x := 0, z := 0) -> void:
	var f: Dictionary = folk[id]
	if f.carry.is_empty():
		return
	if x == 0 and z == 0:
		x = int(f.x)
		z = int(f.z)
	_pile(x, z, f.carry)
	_tell("o_drop", {"p": id, "x": x, "z": z, "goods": f.carry})
	f.carry = {}


# ---------------------------------------------------------------- what each is told

const SHOWN := ["name", "x", "z", "up", "hp", "clan", "act", "tg", "a0", "a1", "bt", "dt", "ft", "cool", "slow", "prot", "quiver", "w", "r", "dx", "dz", "touch", "fx", "fz"]


## The people this player can see, themselves among them, the cannons and dropped goods, and what the rules moved them by
## since the last tick they said they had heard of.
func view(id: String) -> Dictionary:
	var f: Dictionary = folk[id]
	var me := Vector2(f.x, f.z)
	var near := float(O.sight) * 100.0
	var out := {"p": {}, "g": [], "l": [], "o": offer(id), "w": {}, "c": f.carry, "m": f.push}
	# Clanmates wherever they are, for the map.
	if clans.has(f.clan):
		out.f = clans[f.clan].members.keys().filter(func(m): return m != id and folk.has(m) and folk[m].on).map(func(m): return [folk[m].name, folk[m].x, folk[m].z])
	if not f.owe.is_empty():
		out.b = [f.owe.n, f.owe.goods]
	# A head with a price on it is on everybody's map.
	out.h = folk.keys().filter(func(m): return m != id and folk[m].on and Fame.price(folk[m].streak) > 0).map(func(m): return [folk[m].name, folk[m].x, folk[m].z, Fame.price(folk[m].streak)])
	out.n = [f.fame, f.home]
	for q: String in sim.players:
		var p: Dictionary = sim.players[q]
		if q != id and me.distance_to(Vector2(p.x, p.z)) > near:
			continue
		var s := {}
		for k in SHOWN:
			s[k] = p[k] if k != "up" else p.get("up", 0)
		if folk.has(q):
			s.wear = folk[q].wear
			s.yaw = folk[q].get("yaw", 0)
			s.fame = Fame.rank(folk[q].fame)
			s.price = Fame.price(folk[q].streak)
		else:
			for b in _bands:
				if _bands[b].crew.has(q):
					s.wear = _bands[b].crew[q].wear
			for b in _parties:
				if _parties[b].crew.has(q):
					s.wear = _parties[b].crew[q].wear
		out.p[q] = s
		if works.has(q):
			out.w[q] = [works[q].what, works[q].left]
		for b in _parties:
			if _parties[b].works.has(q):
				out.w[q] = [_parties[b].works[q].what, _parties[b].works[q].left]
	for g in guns:
		if me.distance_to(Vector2(guns[g].x, guns[g].z)) < near or guns[g].of == f.clan and f.clan != "":
			out.g.append([g, guns[g].x, guns[g].z, guns[g].of, guns[g].by, guns[g].has("raid")])
	for pl: Dictionary in piles:
		if me.distance_to(Vector2(pl.x, pl.z)) < near:
			out.l.append([pl.x, pl.z])
	return out


## Whether an event is this player's to hear of: near them, or about them or their clan.
func hears(id: String, e: Dictionary) -> bool:
	if e.e in ["o_say", "o_took", "o_got", "o_home", "o_named"]:
		return e.p == id
	if e.e in ["o_price", "o_paid"]:
		return true
	var f: Dictionary = folk[id]
	if e.get("clan", "") == f.clan and f.clan != "" or id in e.get("who", []) or e.e in ["o_fallen"]:
		return true
	if e.has("x"):
		return Vector2(int(e.x) - int(f.x), int(e.z) - int(f.z)).length() < float(O.sight) * 160.0
	for k in ["p", "by"]:
		if e.get(k, "") == id:
			return true
		if sim.players.has(e.get(k, "")) and _far(e[k], Vector2i(f.x, f.z)) < float(O.sight) * 100.0:
			return true
	return false


## The clans as this player knows them: their own whole, the others as they look from outside, and only near by or once found.
func clans_for(id: String) -> Dictionary:
	var f: Dictionary = folk[id]
	var out := {}
	for cid in clans:
		var s: Dictionary = clans[cid]
		if cid == f.clan:
			out[cid] = s
			continue
		var seen: bool = cid in f.seen
		if not seen and Vector2(Vector2i(f.x, f.z) - _mid(s)).length() > float(O.land) * 100.0 and s.claims.size() < 2:
			continue
		var folks := {}
		for m in s.members:
			folks[m] = {"name": s.members[m].name, "rank": s.members[m].rank, "take": false, "power": s.members[m].power}
		var by := Vector2(Vector2i(f.x, f.z) - _mid(s)).length() < float(O.look) * 100.0
		out[cid] = {"v": 1, "built": s.get("built", []) if by else [], "id": cid, "name": s.name, "mask": s.mask, "cord": s.cord, "founded": 0, "safe_until": 0, "stage": s.stage, "claims": s.claims, "gate": s.gate,
			"vault": {"at": s.vault.at, "items": {}}, "walls": s.walls, "harm": s.harm, "plans": [], "site": [], "log": [], "members": folks, "seen": seen,
			"goods": Clan.stored(s) if seen else 0}
	return out


## What somebody who only looks in is told (war_host.gd "look"): their clan whole, as its people see it, and the flags of the clans
## they have found, with nothing of where those stand. Nobody is put on the land for it and nothing is changed.
func glance(id: String) -> Dictionary:
	var f: Dictionary = folk.get(id, {})
	var cid := String(f.get("clan", ""))
	var out := {"realm": rid, "sealed": ledger != null, "known": not f.is_empty(), "name": f.get("name", ""), "clan": clans.get(cid, {}), "here": [], "flags": [],
		"on": folk.values().filter(func(o: Dictionary) -> bool: return o.on).size(), "fame": Fame.rank(int(f.get("fame", 0)))}
	if clans.has(cid):
		out.here = clans[cid].members.keys().filter(func(m: String) -> bool: return folk.has(m) and folk[m].on)
	for o: String in clans:
		if o != cid and o in f.get("seen", []):
			out.flags.append({"name": clans[o].name, "mask": clans[o].mask, "cord": clans[o].cord})
	if ledger != null and not f.is_empty():
		out["bag"] = ledger.row(id).bag
		out["bare"] = ledger.bare(clock)
		if f.on:
			out["traders"] = []
			for peer: String in folk:
				if peer != id and folk[peer].on:
					out.traders.append({"id": peer, "name": folk[peer].name})
			out["offers"] = ledger.offers_for(id)
	return out


# ---------------------------------------------------------------- kept on disk

func to_dict() -> Dictionary:
	var keep := {}
	for id in folk:
		var f: Dictionary = folk[id]
		keep[id] = {"name": f.name, "clan": f.clan, "x": f.x, "z": f.z, "carry": f.carry, "seen": f.seen, "power": f.power, "owe": f.owe, "owe_n": f.get("owe_n", 0),
			"transfer": f.get("transfer", {}),
			"run": f.get("run", ""), "done": f.get("done", 0), "nos": f.get("nos", []), "fame": f.fame, "home": f.home, "streak": f.streak, "due": f.due}
	# Raiders do not outlast a stop: what they were carrying off is back where they took it.
	var all := clans.duplicate()
	for b in _parties:
		var cid: String = _parties[b].at if clans.has(_parties[b].at) else b
		for q in _parties[b].crew:
			if not _parties[b].crew[q].goods.is_empty():
				all[cid] = (all[cid] as Dictionary).duplicate(true)
				_add(all[cid].vault.items, _parties[b].crew[q].goods)
	var out := {"v": VERSION, "realm": rid, "seals": seals, "clans": all, "folk": keep, "lost": lost, "guns": _kept_guns(), "again": _again, "piles": piles, "n": _n}
	if ledger != null:
		out.v = SEALED
		out["ledger"] = ledger.to_dict()
		if house != null and not house.data.is_empty():
			out["lantern"] = house.kept()
		out["spots"] = ledger.kept_spots()
		out["pacts"] = pacts.duplicate(true)
		# Tick-based pickup and undo delays pause while stopped. Raid deadlines use the realm clock.
		out["tick"] = sim.tick
		out["fresh"] = _fresh
		out["raids"] = {}
		for cid in _raid_at:
			if not _parties.has(cid):
				out.raids[cid] = _raid_at[cid]
	return out


func _kept_guns() -> Dictionary:
	var out := {}
	for g in guns:
		if not guns[g].has("raid"):
			out[g] = guns[g]
	return out


func from_dict(d: Dictionary) -> bool:
	if not int(d.get("v", 0)) in [VERSION, SEALED] or not d.get("clans") is Dictionary or not d.get("folk") is Dictionary:
		return false
	var elapsed := 0
	if int(d.v) == SEALED:
		if not d.get("ledger") is Dictionary:
			return false
		# A missing account would issue fresh supplies and allow replaying settled orders.
		for id in d.folk:
			if not d.ledger.get(id) is Dictionary or d.ledger[id].get("issued") != true:
				return false
		if not seal_off():
			return false
		ledger.from_dict(d.ledger)
		if d.has("lantern"):
			if not d.lantern is Dictionary or not ResourceLoader.exists(TABLE_FILE):
				return false
			house = (load(TABLE_FILE) as GDScript).new()
			if not house.restore(d.lantern,ledger,clock):
				return false
		ledger.take_spots(d.get("spots", {}))
		elapsed = int(d.get("tick", 0))
		for k in d.get("fresh", {}):
			_fresh[k] = [String(d.fresh[k][0]), int(d.fresh[k][1]) - elapsed]
		for cid in d.get("raids", {}):
			_raid_at[cid] = int(d.raids[cid])
	elif ledger != null:
		return false
	rid = String(d.get("realm", ""))
	seals = d.get("seals", {})
	for cid in d.clans:
		var s := Clan.clean(d.clans[cid])
		if not s.is_empty() and not s.claims.is_empty():
			clans[cid] = s
			_changed(cid)
	for id in d.folk:
		var f: Dictionary = d.folk[id]
		folk[id] = {"name": String(f.name), "clan": String(f.clan) if clans.has(f.clan) and clans[f.clan].members.has(id) else "", "x": int(f.x), "z": int(f.z), "carry": _whole(f.carry),
			"seen": f.seen, "on": false, "gone": 0, "wear": ["", ""], "epoch": 0, "at": 0, "got": 0, "room": 0.0, "push": [], "fought": -100000,
			"power": clampi(int(f.get("power", Clan.POWER.start)), 0, int(Clan.POWER.most)), "owe": {}, "owe_n": int(f.get("owe_n", 0)), "kit": [],
			"transfer": f.get("transfer", {}),
			"run": String(f.get("run", "")), "done": int(f.get("done", 0)), "nos": f.get("nos", []),
			"fame": maxi(int(f.get("fame", 0)), 0), "home": maxi(int(f.get("home", 0)), 0), "streak": maxi(int(f.get("streak", 0)), 0), "due": maxi(int(f.get("due", 0)), 0)}
		if not folk[id].carry.is_empty():
			folk[id].gone = int(O.linger)  # time for their game to find the line again
		if not f.get("owe", {}).is_empty():
			folk[id].owe = {"n": int(f.owe.n), "goods": _whole(f.owe.goods)}
	lost = d.get("lost", {})
	_again = d.get("again", {})
	_n = int(d.get("n", 0))
	for g in d.get("guns", {}):
		guns[g] = {"x": int(d.guns[g].x), "z": int(d.guns[g].z), "by": "", "of": String(d.guns[g].of)}
	if ledger != null:
		for row in d.get("pacts",[]):
			if not row is Dictionary or not clans.has(row.get("a")) or not clans.has(row.get("b")) or row.a==row.b:
				return false
			if not row.get("token") is String or not row.get("active") is bool or not _relation(row.a,row.b).is_empty():
				return false
			pacts.append(row.duplicate(true))
		_refresh_pacts()
	for pl in d.get("piles", []):
		var delay := maxi(0, int(pl.at) - elapsed) if ledger != null and d.has("tick") else 0
		piles.append({"x": int(pl.x), "z": int(pl.z), "goods": _whole(pl.goods), "at": delay})
	return true


static func _whole(goods: Dictionary) -> Dictionary:
	var out := {}
	for m in goods:
		out[m] = int(goods[m])
	return out

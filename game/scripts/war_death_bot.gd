extends "res://scripts/war_bot.gd"

## Bot players for War's death zones (war.gd, by `--war-death`). Bot 0 is a griefer with a greatsword who hunts only
## players far weaker than itself; bots 1 to 3 are gatherers with the starting kit, who do not fight; bot 4 is a
## bounty hunter who waits outside the gate and goes only for a Wanted player. So the griefer downs the gatherers by
## the town (a bag drop region) until it is Wanted, and the bounty hunter downs it and is paid. They send the commands
## a player does, nothing more. Before that, at the first tick, rules_check plays the zone rules on a sim of its own.

const LOGGED := ["downed", "sack", "sack_gone", "looted", "wanted", "wanted_end", "bounty"]

var role := ""


func _init(war_sim: RefCounted, bot_id: String, shared: Dictionary) -> void:
	super(war_sim, bot_id, shared)
	var n := int(id.trim_prefix("bot"))
	role = "griefer" if n == 0 else ("bounty" if n == 4 else "")
	hunter = role != ""
	skill = 100 if role == "bounty" else (40 if role == "griefer" else 0)


## What bot `i` joins with (ids of game/data/items.json).
static func kit(i: int) -> Dictionary:
	return {"w": "pyre_greatsword"} if i == 0 else ({"w": "stormcleaver"} if i == 4 else {})


func think() -> void:
	if role == "griefer" and not claims.has("stats"):
		claims["stats"] = {"weak": 0, "paid": 0}
		print("WAR rules %s" % rules_check(sim))
	super()


## The gatherers do not fight, not even back.
func _fight(p: Dictionary, here: Vector2i) -> bool:
	return role != "" and super(p, here)


func _prey() -> String:
	var me: Dictionary = sim.players[id]
	var best := ""
	var best_d := 1 << 40
	var ids: Array = sim.players.keys()
	ids.sort()
	for other: String in ids:
		var q: Dictionary = sim.players[other]
		if not sim.hostile(id, other) or sim.safe_now(q):
			continue
		if (int(q.wanted) > 0) if role == "bounty" else (sim.might(q) * 100 <= sim.might(me) * int(Rules.WANTED.weak_pct)):
			var d: int = sim._dist(me, q)
			if d < best_d:
				best = other
				best_d = d
	return best


## Every death zone event as a line: `WARD <tick> <event> key=value...`.
static func note(shared: Dictionary, e: Dictionary) -> void:
	if not LOGGED.has(e.e) or not shared.has("stats"):
		return
	print(_line("WARD %d %s" % [e.t, e.e], e))
	if e.e == "downed" and e.weak:
		shared.stats.weak += 1
	elif e.e == "bounty":
		shared.stats.paid += int(e.garlic)
		shared["done"] = true


static func _line(head: String, e: Dictionary) -> String:
	for key: String in e:
		if key != "t" and key != "e":
			head += " %s=%s" % [key, JSON.stringify(e[key]) if e[key] is Dictionary else str(e[key])]
	return head


static func done(shared: Dictionary) -> bool:
	return shared.has("done")


static func report(shared: Dictionary, live: RefCounted) -> String:
	var st: Dictionary = shared.get("stats", {})
	var wanted := 0
	for who: String in live.players:
		wanted += 1 if int(live.players[who].wanted) > 0 else 0
	return "WAR death weak_kills=%d paid=%d wanted_now=%d hunter_garlic=%d griefer_gear=%s sacks=%d" % [st.get("weak", 0), st.get("paid", 0), wanted,
		live.players.bot4.garlic if live.players.has("bot4") else -1, live.players.bot0.w if live.players.has("bot0") else "", live.sacks.size()]


## One player downs another with heavy swings, the other standing still. The `downed` event, or {} if it never came.
static func _down(s: RefCounted, by: String, who: String, log: Array) -> Dictionary:
	s.players[by].x = int(s.players[who].x) + 200
	s.players[by].z = int(s.players[who].z)
	for i in 600:
		if s.can_act(s.players[by]):
			s.apply({"c": "swing", "p": by, "k": "heavy", "at": who})
		var out := {}
		for e: Dictionary in s.step():
			log.append(e)
			if e.e == "downed" and e.p == who:
				out = e
		if not out.is_empty():
			return out
	return {}


static func _has(log: Array, what: String, key := "", value: Variant = null) -> bool:
	for e: Dictionary in log:
		if e.e == what and (key == "" or e.get(key) == value):
			return true
	return false


## "ok" when the death zones' rules hold on a sim of its own, else what went wrong. It prints what it saw as
## `WARD rule <name> key=value...` lines: nothing is lost or hurt in the town; a bag drop region takes the bag and the
## garlic and leaves the gear; a full loot region takes the gear too; a grave sack is looted, and one left alone goes
## after Rules.SACK_TICKS; a downed player stands up in Ballusbag, or at the banner when the clan has a fort; spawn
## protection holds and ends when its owner attacks; three kills of far weaker players mark the killer, whoever downs
## them is paid, and a mark runs out; the state survives a save, and a state from before the death zones loads.
static func rules_check(live: RefCounted) -> String:
	var kind: GDScript = live.get_script()
	var world := World.make(live.world_seed)
	var s: RefCounted = kind.new()
	s.setup(world)
	s.blocked = live.blocked
	s.zone_at = live.zone_at
	var zones := {}
	for region: String in World.REGIONS:
		if not s.nodes.has(region + "0"):
			return "no node in %s" % region
		zones[region] = s.zone_of(s.nodes[region + "0"].x, s.nodes[region + "0"].z)
	print(_line("WARD rule zones town=%s" % s.zone_of(s.bank.x, s.bank.z), zones))
	if zones != {"meadow": "bag", "forest": "bag", "quarry": "bag", "marsh": "full", "ruins": "full", "ashlands": "full"} or s.zone_of(s.bank.x, s.bank.z) != "safe":
		return "the zones are not the plan's"
	var mid := Vector2i(s.nodes.meadow0.x + 250, s.nodes.meadow0.z)
	var far := Vector2i(s.nodes.ashlands0.x + 250, s.nodes.ashlands0.z)
	s.apply({"c": "join", "p": "k", "name": "k", "x": s.bank.x + 150, "z": s.bank.z, "w": "pyre_greatsword"})
	s.apply({"c": "join", "p": "v", "name": "v", "x": s.bank.x, "z": s.bank.z, "w": "wardens_brand", "r": "hunters_bow"})
	for who: String in ["w1", "w2", "w3"]:
		s.apply({"c": "join", "p": who, "name": who, "x": s.bank.x - 300, "z": s.bank.z})
	s.apply({"c": "join", "p": "h", "name": "h", "x": s.bank.x - 300, "z": s.bank.z + 200, "w": "stormcleaver"})
	s.step()
	var k: Dictionary = s.players.k
	var v: Dictionary = s.players.v
	var log: Array = []
	# The town: no blow begins there, none lands there, and nothing is dropped.
	v.bag = {"oak_log": 3}
	s.apply({"c": "swing", "p": "k", "k": "light", "at": "v"})
	log.append_array(s.step())
	s._hurt("v", 500, "k", log)
	k.x = s.town.x + s.town.r + 150
	k.z = s.town.z
	v.x = s.town.x + s.town.r - 60
	v.z = s.town.z
	s.apply({"c": "swing", "p": "k", "k": "light", "at": "v"})
	log.append_array(s.step())
	print("WARD rule town refused=%s hp=%d bag=%d garlic=%d sacks=%d" % [_has(log, "refused", "c", "swing"), v.hp, s.bag_count("v"), v.garlic, s.sacks.size()])
	if _has(log, "swing") or _has(log, "downed") or int(v.hp) != Rules.HP_MAX or s.bag_count("v") != 3 or int(v.garlic) != 100 or not s.sacks.is_empty():
		return "something was hurt or lost in the town"
	# A bag drop region: the bag and the garlic go into the grave sack, the gear stays, and the killer loots the sack.
	v.x = mid.x
	v.z = mid.y
	var e := _down(s, "k", "v", log)
	if e.is_empty():
		return "nobody went down in the bag drop region"
	var sack: Dictionary = s.sacks.get(e.sack, {}).get("items", {})
	print(_line("WARD rule bag zone=%s to=%s weak=%s w=%s r=%s bag=%d purse=%d" % [e.zone, e.to, e.weak, v.w, v.r, s.bag_count("v"), v.garlic], sack))
	if e.zone != "bag" or e.to != "town" or sack != {"oak_log": 3, "garlic": 100} or v.w != "wardens_brand" or v.r != "hunters_bow" or s.bag_count("v") != 0 \
			or int(v.garlic) != 0 or not s.in_town(v) or e.weak or int(s.sacks[e.sack].get("g", 0)) != 1:
		return "the bag drop region's rule does not hold"
	s.apply({"c": "loot", "p": "k", "n": e.sack})
	log.append_array(s.step())
	print("WARD rule loot bag=%d garlic=%d sacks=%d" % [s.bag_count("k"), k.garlic, s.sacks.size()])
	if s.bag_count("k") != 3 or int(k.garlic) != 200 or not s.sacks.is_empty() or not _has(log, "sack_gone"):
		return "the grave sack was not looted whole"
	# A full loot region, and a clan with a fort: the gear goes into the sack too, and the downed stand up at the banner.
	s.clans["c1"] = {"name": "A", "leader": "v", "members": ["v"], "invites": []}
	v.clan = "c1"
	s.forts["c1"] = {"x": s.town.x + s.town.r + 6000, "z": s.town.z, "r": 1000, "due": 9999999, "store": {}, "pieces": {
		"banner": {"k": "banner", "tier": "timber", "a": 0, "b": 0, "c": 0, "hp": 300}}}
	s._index()
	v.bag = {"pine_log": 2}
	v.garlic = 40
	v.x = far.x
	v.z = far.y
	e = _down(s, "k", "v", log)
	if e.is_empty():
		return "nobody went down in the full loot region"
	sack = s.sacks.get(e.sack, {}).get("items", {})
	var off: int = s._dist(v, s.forts.c1)
	print(_line("WARD rule full zone=%s to=%s w=%s r=%s from_banner=%d prot=%d" % [e.zone, e.to, v.w, v.r, off, int(v.prot) - s.tick], sack))
	if e.zone != "full" or e.to != "banner" or sack != {"pine_log": 2, "garlic": 40, "wardens_brand": 1, "hunters_bow": 1} or v.w != Rules.KIT.weapon \
			or v.r != Rules.KIT.ranged or off > int(Rules.SPAWN.off) * 2:
		return "the full loot region's rule does not hold"
	var gone_at := int(s.sacks[e.sack].until)
	var left: String = e.sack
	# Spawn protection: no blow begins against them and none lands, until it runs out.
	k.x = int(v.x) + 200
	k.z = v.z
	k.cool = s.tick
	var held := true
	var first := -1
	for i in int(Rules.SPAWN.prot) + 40:
		var safe: bool = s.safe_now(v)
		if s.can_act(k):
			s.apply({"c": "swing", "p": "k", "k": "light", "at": "v"})
		if safe:
			s._hurt("v", 1, "k", log)
		for x: Dictionary in s.step():
			if x.e == "struck" and x.p == "v" and first < 0:
				first = x.t
			if x.e == "swing" and x.p == "k" and safe:
				held = false
		if safe and int(v.hp) != Rules.HP_MAX:
			held = false
	# It ends when its owner attacks.
	v.prot = s.tick + 500
	v.cool = s.tick
	v.act = ""
	s.apply({"c": "swing", "p": "v", "k": "light", "at": "k"})
	s.step()
	print("WARD rule protection held=%s until=%d first_hit=%d ends_on_attack=%s" % [held, e.t + int(Rules.SPAWN.prot), first, int(v.prot) == 0])
	if not held or first < e.t + int(Rules.SPAWN.prot) or int(v.prot) != 0:
		return "spawn protection does not hold"
	# Wanted: three far weaker players downed, the mark and its bounty, a save in the middle, and the claim.
	k.garlic = 10
	k.stash = 30
	var marks := 0
	for who: String in ["w1", "w2", "w3"]:
		s.players[who].x = mid.x
		s.players[who].z = mid.y + 600
		var d := _down(s, "k", who, log)
		if d.is_empty() or not d.weak or d.zone != "bag":
			return "a far weaker player's downing was not counted"
		marks += 1 if int(k.wanted) > 0 else 0
	print("WARD rule wanted might=%d,%d kills=%d marked_after=%d bounty=%d garlic=%d stash=%d" % [s.might(k), s.might(s.players.w1), k.kills.size(), 4 - marks,
		k.bounty, k.garlic, k.stash])
	if marks != 1 or int(k.bounty) != int(Rules.WANTED.bounty) + int(Rules.WANTED.stake) or int(k.garlic) != 0 or int(k.stash) != 20:
		return "the Wanted mark was not set as the rules say"
	var text := JSON.stringify(s.to_dict())
	var back: RefCounted = kind.new()
	if not back.from_dict(JSON.parse_string(text)) or JSON.stringify(back.to_dict()) != text:
		return "the state does not survive a save"
	var old: Dictionary = JSON.parse_string(text)
	old["v"] = 4
	for who: String in old.players:
		for key: String in ["prot", "kills", "wanted", "bounty", "stash"]:
			old.players[who].erase(key)
	back = kind.new()
	if not back.from_dict(old) or int(back.players.k.wanted) != 0 or int(back.players.k.stash) != 0 or not (back.players.k.kills as Array).is_empty():
		return "a state from before the death zones does not load"
	var pay := int(k.bounty)
	s.players.h.x = mid.x
	s.players.h.z = mid.y + 600
	k.cool = s.tick + 100000
	log.clear()
	e = _down(s, "h", "k", log)
	print("WARD rule bounty paid=%d hunter_garlic=%d wanted=%d claimed=%s" % [pay, s.players.h.garlic, k.wanted, _has(log, "wanted_end", "why", "claimed")])
	if e.is_empty() or e.weak or int(s.players.h.garlic) != 100 + pay or int(k.wanted) != 0 or not _has(log, "bounty", "garlic", pay) or not _has(log, "wanted_end", "why", "claimed"):
		return "the bounty was not paid"
	# A mark runs out; a weapon from a sack is taken in hand; a hunter with a bag stays out of a full loot region.
	s.players.w1.wanted = s.tick + 3
	s.players.w1.bounty = 9
	log.clear()
	k.bag = {"stormcleaver": 1}
	k.cool = s.tick
	s.apply({"c": "equip", "p": "k", "m": "stormcleaver"})
	for i in 5:
		log.append_array(s.step())
	var bot: RefCounted = (load("res://scripts/war_death_bot.gd") as GDScript).new(s, "h", {"stats": {}})
	s.players.w2.x = far.x
	s.players.w2.z = far.y
	s.players.h.bag = {"oak_log": 1}
	var stays: bool = not bot._dares("w2")
	s.players.h.bag = {}
	s.players.h.garlic = 0
	s.players.h.w = Rules.KIT.weapon
	print("WARD rule more expired=%s equipped=%s bag=%s stays_out=%s goes_bare=%s" % [_has(log, "wanted_end", "why", "expired"), k.w, JSON.stringify(k.bag), stays,
		bot._dares("w2")])
	if not _has(log, "wanted_end", "why", "expired") or k.w != "stormcleaver" or k.bag != {"pyre_greatsword": 1} or not stays or not bot._dares("w2"):
		return "a mark's end, equipping or the bots' care for zones is off"
	# The sack left in the full loot region lies until its time, then it is gone.
	while s.tick < gone_at:
		s.step()
	var there: bool = s.sacks.has(left)
	log = s.step()
	print("WARD rule expiry until=%d there_before=%s gone=%s" % [gone_at, there, _has(log, "sack_gone", "n", left)])
	if not there or s.sacks.has(left) or not _has(log, "sack_gone", "n", left):
		return "a grave sack does not go when its time is up"
	return "ok"

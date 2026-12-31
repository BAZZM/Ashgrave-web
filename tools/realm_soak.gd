extends SceneTree

## Hours of the shared war (war_realm.gd) in minutes, with no network and no screen: a crowd that founds, joins, builds, robs, fights,
## quits, drops its line and cheats at random, on the story's own land, with the game's clans raiding. After every second of
## it the war is looked over: goods neither made nor lost, land held once, people where they should be. Every so often it is
## saved, loaded and carried on with, as after a stop. Run it on the game's own pack:
##   godot --headless --main-pack game_<hash>.wasm -s /full/path/tools/realm_soak.gd -- --hours=3 --people=16 --seed=1
## `--sealed=1` plays a sealed realm (war_ledger.gd): every bag is the server's, orders are numbered and said twice now and then.
## Exit 1 when anything was wrong. realm_trial.gd tests the rules one by one.

const Realm := preload("res://scripts/war_realm.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Clan := preload("res://scripts/clan.gd")
const Ward := preload("res://scripts/ward.gd")
## Never built with and never spent, so what there is of it stays the same.
const GOLD := "trout"
const MADE := ["oak_log", "copper_ore", "marigold", "hide", "iron_ore", "arrow"]

var r: RefCounted
var world := {}
var World: GDScript
var rng := RandomNumberGenerator.new()
var now := 1000000
var folk := {}  # id -> {bag, epoch, goal, pushed, off, n}
var bad := {}
var seen := {}
var gone := 0  # GOLD that left the war with clans given up, or off the end of the heaps
var asked := 0
var late: Array = []


func _arg(name: String, other: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return float(a.substr(name.length() + 3))
	return other


func _process(_d: float) -> bool:
	_run()
	return true


func _wrong(what: String, more: Variant = "") -> void:
	bad[what] = int(bad.get(what, 0)) + 1
	if bad[what] <= 3:
		print("WRONG tick=%d %s %s" % [r.sim.tick, what, more])


func _realm(seed_: int) -> RefCounted:
	var out: RefCounted = Realm.new(world, World.blocked, seed_, now)
	out.raid_in = 240
	if _arg("sealed", 0) > 0:
		out.seal_off()
	return out


func _run() -> void:
	var seed_ := int(_arg("seed", 1))
	rng.seed = seed_
	World = load("res://scripts/war_world.gd")
	world = World.make(1)
	world["bank"] = {"x": roundi(Land.START.x * 100.0), "z": roundi(Land.START.z * 100.0), "r": 300}
	world["mats"] = Craft.MATS
	r = _realm(seed_)
	r.settle_bands()
	for i in int(_arg("people", 16)):
		var id := "p%02d" % i
		folk[id] = {"bag": {GOLD: 400}, "epoch": 0, "goal": Vector2i.ZERO, "pushed": 0, "off": 0, "n": 0, "owe": 0, "up": 0, "stuck": 0}
		_enter(id)
		if r.ledger != null:
			r.ledger.give(id, folk[id].bag)
			folk[id].bag = {}
	var ticks := int(_arg("hours", 1.0) * 36000)
	var worst := 0
	var spent := 0
	var slow := 0
	var t0 := Time.get_ticks_msec()
	var had := _gold()
	var stop := rng.randi_range(6000, 18000)
	for i in ticks:
		if r.sim.tick % 10 == 0:
			now += 1
			r.clock = now
		for id in folk:
			_live(id)
		var before := Time.get_ticks_usec()
		var bands: Array = r._bands.keys()
		var heaps: int = r.piles.size()
		var ev: Array = r.step()
		var took := Time.get_ticks_usec() - before
		spent += took
		slow += 1 if took > 50000 else 0
		worst = maxi(worst, took)
		if i % 10 == 1:
			late = []
		for e: Dictionary in ev:
			if String(e.e).begins_with("o_") and e.e != "o_say":
				late.append(e)
			seen[e.e + (" " + String(e.what) if e.has("what") else "")] = int(seen.get(e.e + (" " + String(e.what) if e.has("what") else ""), 0)) + 1
			if e.e == "downed" and folk.has(e.p):
				folk[e.p].goal = Vector2i.ZERO
		for b in r._bands:
			if not b in bands:
				gone -= int(Rules.CAMP.goods.get(GOLD, 0))  # settled anew with goods of its own
		if heaps > 195:
			had = _gold() + gone  # the oldest heap may have gone
		if i % 10 == 0:
			var n := _gold() + gone
			if n != had:
				_wrong("goods", "%d were %d, lately: %s" % [n, had, late])
				had = n
			_look()
		stop -= 1
		if stop <= 0:
			stop = rng.randi_range(6000, 18000)
			_restart(seed_ + i)
			var n := _gold() + gone
			if n != had:
				_wrong("goods over a restart", "%d were %d" % [n, had])
				had = n
	print("SOAK seed=%d hours=%.1f people=%d orders=%d tick=%.2fms worst=%.1fms over_50ms=%d took=%ds" % [seed_, ticks / 36000.0, folk.size(), asked, spent / 1000.0 / ticks, worst / 1000.0, slow, (Time.get_ticks_msec() - t0) / 1000])
	print("SOAK events %s" % seen)
	print("SOAK %s" % ("pass" if bad.is_empty() else "FAIL %s" % bad))
	quit(0 if bad.is_empty() else 1)


## All of GOLD there is, wherever it is.
func _gold() -> int:
	var n := 0
	for id in folk:
		n += int(folk[id].bag.get(GOLD, 0))
	for id in r.folk:
		n += int(r.ledger.row(id).bag.get(GOLD, 0)) if r.ledger != null else 0
		n += int(r.folk[id].carry.get(GOLD, 0))
		var owe: Dictionary = r.folk[id].owe
		if not owe.is_empty() and (not folk.has(id) or int(owe.n) > int(folk[id].owe)):
			n += int(owe.goods.get(GOLD, 0))
	for cid in r.clans:
		n += int(r.clans[cid].vault.items.get(GOLD, 0))
	for pl in r.piles:
		n += int(pl.goods.get(GOLD, 0))
	for b in r._parties:
		for q in r._parties[b].crew:
			n += int(r._parties[b].crew[q].goods.get(GOLD, 0))
	return n


func _look() -> void:
	var held := {}
	for cid in r.clans:
		var s: Dictionary = r.clans[cid]
		for q in s.claims:
			if held.has(q):
				_wrong("land held twice", [q, cid, held[q]])
			held[q] = cid
		if not Clan._joined(s.claims) and not Clan.pooled(s):
			_wrong("land in two parts", s.claims)
		for m in s.vault.items:
			if int(s.vault.items[m]) <= 0:
				_wrong("nothing in the vault", s.vault.items)
		var leaders := 0
		for m in s.members:
			leaders += 1 if s.members[m].rank == "leader" else 0
			if int(s.members[m].power) < 0 or int(s.members[m].power) > Clan.most(s):
				_wrong("power", s.members[m])
			if m != "band" and (not r.folk.has(m) or r.folk[m].clan != cid):
				_wrong("a member who is not of it", [m, cid])
		if leaders != 1:
			_wrong("leaders", s.members)
		for p in s.get("built", []):
			if not Clan._on(s, Clan.kind(p[0]), p[1], p[2], p[3]):
				_wrong("built off the land", p)
	for id in r.folk:
		var f: Dictionary = r.folk[id]
		if f.clan != "" and (not r.clans.has(f.clan) or not r.clans[f.clan].members.has(id)):
			_wrong("of a clan that has not heard of them", [id, f.clan])
		if f.on and not r.sim.players.has(id):
			_wrong("in and nowhere", id)
		if not f.on and r.sim.players.has(id) and r.sim.tick > int(f.gone) + 2:
			_wrong("gone and still there", id)
		if r.sim.players.has(id) and r.sim.players[id].clan != f.clan:
			_wrong("fights for another clan", [id, f.clan, r.sim.players[id].clan])
	for q in r.sim.players:
		if not r.folk.has(q) and not r._bands.values().any(func(b): return b.crew.has(q)) and not r._parties.values().any(func(b): return b.crew.has(q)):
			_wrong("nobody's fighter", q)
	for g in r.guns:
		if r.guns[g].by != "" and not r.guns[g].has("raid") and not r.sim.players.has(r.guns[g].by):
			_wrong("a rope held by nobody", r.guns[g])
	if r.guns.size() > 44:
		_wrong("too many cannons", r.guns.size())
	if r.sim.players.size() > folk.size() + 30:
		_wrong("too many fighters", r.sim.players.size())


## The host stops and starts again.
func _restart(seed_: int) -> void:
	for g in r.guns:
		r.guns[g].by = ""  # nobody holds a rope when the war starts again
	for pl in r.piles:
		pl.at = 0
	var text := JSON.stringify(r.to_dict())
	var again := _realm(seed_)
	if not again.from_dict(JSON.parse_string(text)):
		_wrong("does not load")
		return
	var a := JSON.stringify(JSON.parse_string(text), "", true)
	var b := JSON.stringify(JSON.parse_string(JSON.stringify(again.to_dict())), "", true)
	if a != b:
		var at := 0
		while at < mini(a.length(), b.length()) and a[at] == b[at]:
			at += 1
		_wrong("not the same once loaded", "%s <> %s" % [a.substr(maxi(at - 60, 0), 140), b.substr(maxi(at - 60, 0), 140)])
	r = again
	var bands: int = r.clans.keys().filter(func(c): return String(c).begins_with("band-")).size()
	r.settle_bands()
	gone -= (r._bands.size() - bands) * int(Rules.CAMP.goods.get(GOLD, 0))
	for id in folk:
		folk[id].off = 0
		_enter(id)
	seen["restarts"] = int(seen.get("restarts", 0)) + 1


func _enter(id: String) -> void:
	r.enter(id, "Soak " + id, Rules.KIT.weapon, Rules.KIT.get("bow", ""), ["", ""])
	folk[id].epoch = r.folk[id].epoch
	folk[id].pushed = 0


# ---------------------------------------------------------------- one of the crowd, for one tick

func _live(id: String) -> void:
	var me: Dictionary = folk[id]
	if int(me.off) > 0:
		me.off -= 1
		if me.off == 0:
			_enter(id)
		return
	var f: Dictionary = r.folk[id]
	# What the server owes them.
	var v: Dictionary = r.view(id) if not f.owe.is_empty() and rng.randf() < 0.3 else {}
	if v.has("b") and int(v.b[0]) > int(me.owe):
		_bag(me, v.b[1], 1)
		me.owe = int(v.b[0])
	if rng.randf() < 0.0004:
		r.leave(id)
		me.off = rng.randi_range(1, 400)
		return
	_walk(id, me, f)
	if rng.randf() < 0.05:
		_strike(id)
	if rng.randf() < 0.06:
		var can: String = r.offer(id)
		if can != "" and (can != "LET GO" or rng.randf() < 0.05):
			r.use(id)
	if rng.randf() < 0.03:
		asked += 1
		_ask(id, me, f)


## An order, by number in a sealed realm (--sealed=1), where it is now and then said again, or one long done is.
func _do(id: String, c: Dictionary) -> String:
	if r.ledger == null:
		return r.order(id, c)
	var n: int = int(r.ledger.row(id).seq) + 1
	var out: Dictionary = r.deal(id, n, c).duplicate(true)
	if rng.randf() < 0.2:
		if r.deal(id, n, c) != out:
			_wrong("another receipt for one number", [id, n, c])
		r.deal(id, rng.randi_range(-2, n), c)
	return out.why


func _bag(me: Dictionary, goods: Dictionary, sign: int) -> void:
	if r.ledger != null:
		return  # nobody's own game keeps a bag
	for m in goods:
		me.bag[m] = int(me.bag.get(m, 0)) + int(goods[m]) * sign


func _walk(id: String, me: Dictionary, f: Dictionary) -> void:
	var at := Vector2i(f.x, f.z)
	if (r.works.has(id) or r._parties.values().any(func(b): return b.works.has(id))) and rng.randf() < 0.98:
		r.feet(id, {"x": f.x, "z": f.z, "n": me.epoch, "s": r.sim.tick, "b": me.owe})
		return
	if me.goal == Vector2i.ZERO or Vector2(me.goal - at).length() < 60.0 and rng.randf() < 0.03 or rng.randf() < 0.0008:
		me.goal = _goal(id, f)
	var to := at + Vector2i((Vector2(me.goal - at).limit_length(85.0)).round())
	if int(me.stuck) > 0:
		me.stuck -= 1
		to = at + Vector2i((Vector2(me.goal - at).normalized().rotated(1.4 if int(id.right(1)) % 2 == 0 else -1.4) * 85.0).round())
	var up := 0
	var cheat := rng.randf()
	if cheat < 0.002:
		to = at + Vector2i(rng.randi_range(-9000, 9000), rng.randi_range(-9000, 9000))
	elif cheat < 0.02:
		up = rng.randi_range(0, 9000)
	var back: Dictionary = r.feet(id, {"x": to.x, "z": to.y, "up": up, "n": me.epoch, "s": r.sim.tick, "b": me.owe, "dx": 0, "dz": 1000})
	if not back.is_empty():
		me.epoch = back.n
		me.stuck = rng.randi_range(5, 40)
	elif cheat < 0.002 and Vector2(Vector2i(f.x, f.z) - at).length() > 2700.0:
		_wrong("leapt", Vector2(Vector2i(f.x, f.z) - at).length())


func _goal(id: String, f: Dictionary) -> Vector2i:
	var others: Array = r.clans.keys().filter(func(c): return c != f.clan)
	var spots: Array = []
	if r.clans.has(f.clan):
		var s: Dictionary = r.clans[f.clan]
		spots.append_array([Realm._vault(s), Realm._vault(s), Realm._mid(s), _in(s.claims[rng.randi() % s.claims.size()]), _in([s.claims[-1][0] + rng.randi_range(-1, 1), s.claims[-1][1]])])
	else:
		spots.append(_in([rng.randi_range(-9, 9), rng.randi_range(-10, 8)]))
	if not others.is_empty():
		var s: Dictionary = r.clans[others[rng.randi() % others.size()]]
		spots.append_array([Realm._vault(s), Realm._mid(s), Realm._mid(s) + Vector2i(rng.randi_range(-2500, 2500), rng.randi_range(-2500, 2500))])
	if not f.carry.is_empty() and rng.randf() < 0.5:
		return Vector2i(0, 2000) if f.clan == "" or rng.randf() < 0.3 else Realm._vault(r.clans[f.clan])
	for pl in r.piles.slice(-3):
		spots.append(Vector2i(pl.x, pl.z))
	for g in r.guns.values().slice(-3):
		spots.append(Vector2i(g.x, g.z))
	return spots[rng.randi() % spots.size()]


func _in(q: Array) -> Vector2i:
	return Vector2i(int(q[0]) * 2000 + rng.randi_range(300, 1700), int(q[1]) * 2000 + rng.randi_range(300, 1700))


func _strike(id: String) -> void:
	var foe: String = r.sim.lock_of(id, int(Rules.FIGHT.lock))
	if foe == "":
		return
	var c: Dictionary = [{"c": "swing", "k": "light"}, {"c": "swing", "k": "heavy"}, {"c": "shoot"}, {"c": "block", "on": rng.randf() < 0.5}, {"c": "dodge"}, {"c": "deflect"}][rng.randi() % 6]
	r.fight(id, c.merged({"at": foe, "dx": rng.randi_range(-1000, 1000), "dz": rng.randi_range(-1000, 1000)}))
	if rng.randf() < 0.1:
		r.arm(id, Craft.MATS.keys()[0], "", ["", ""])


func _piece(q: Array) -> Array:
	var id: String = Clan.COST.keys()[rng.randi() % Clan.COST.size()]
	if Clan.kind(id) == "p":
		return [id, int(q[0]) * 20 + rng.randi_range(0, 20), int(q[1]) * 20 + rng.randi_range(0, 20), rng.randi() % 4]
	return [id, int(q[0]) * 5 + rng.randi_range(-1, 5), int(q[1]) * 5 + rng.randi_range(-1, 5), rng.randi() % 2]


func _ask(id: String, me: Dictionary, f: Dictionary) -> void:
	var q: Array = Clan.square_at(f.x * 0.01, f.z * 0.01)
	if f.clan == "" or not r.clans.has(f.clan):
		if rng.randf() < 0.4:
			var codes: Array = r.clans.values().map(func(s): return s.get("code", ""))
			_do(id, {"do": "join", "code": codes[rng.randi() % codes.size()] if not codes.is_empty() else ""})
		else:
			_do(id, {"do": "found", "name": "Clan %d" % rng.randi_range(100, 9999), "mask": "crow", "cord": "pine", "square": q, "gate": rng.randi() % 4,
				"vault_at": [int(q[0]) * 20 + rng.randi_range(4, 16), int(q[1]) * 20 + rng.randi_range(4, 16)]})
		return
	var s: Dictionary = r.clans[f.clan]
	var home: Array = s.claims[rng.randi() % s.claims.size()]
	var some: String = GOLD if rng.randf() < 0.4 else MADE[rng.randi() % MADE.size()]
	var walls: Array = Clan.edge(s)
	var who: String = s.members.keys()[rng.randi() % s.members.size()]
	var hurt: Array = s.harm.keys() + s.walls.keys()
	var at: String = hurt[rng.randi() % hurt.size()] if not hurt.is_empty() else ""
	var n := rng.randi_range(-3, 60)
	var built: Array = s.get("built", [])
	match rng.randi() % 22:
		0, 1, 2:
			n = mini(n, int(me.bag.get(some, 0))) if some == GOLD and r.ledger == null else n
			if _do(id, {"do": "put", "id": some, "n": n}) == "":
				_bag(me, {some: n}, -1)
		3, 4:
			if _do(id, {"do": "take", "id": some, "n": n}) == "":
				_bag(me, {some: n}, 1)
		5: _do(id, {"do": "raise", "keys": walls if rng.randf() < 0.5 else [walls[rng.randi() % walls.size()], "9,9,9"], "to": rng.randi_range(-1, 3)})
		6: _do(id, {"do": "mend", "keys": walls})
		7, 8: _do(id, {"do": "work", "key": at, "n": rng.randi_range(-5, 400)})
		9: _do(id, {"do": "patch", "key": at})
		10: _do(id, {"do": "trust", "who": who, "on": rng.randf() < 0.8})
		11, 12: _do(id, {"do": "claim", "square": q})
		13: _do(id, {"do": "unclaim", "square": q})
		14:
			if rng.randf() < 0.05:
				_do(id, {"do": "quit"} if rng.randf() < 0.5 else {"do": "out", "who": who})
		15:
			if rng.randf() < 0.01:
				var had: Dictionary = s.vault.items.duplicate()
				if _do(id, {"do": "leave"}) == "":
					_bag(me, had, 1)  # a player's own game takes what the vault held
		16, 17, 18: _do(id, {"do": "build", "p": _piece(home)})
		19:
			if not built.is_empty():
				_do(id, {"do": "down" if rng.randf() < 0.6 else "swap", "p": built[rng.randi() % built.size()].duplicate(), "id": "stone"})
		20:
			_do(id, {"do": "plan", "look": 1, "pieces": [_piece([0, 0]), _piece([0, 0])]} if rng.randf() < 0.5 else {"do": "forget", "i": rng.randi_range(-1, 4)})
		21:
			_do(id, {"do": "stamp", "pieces": [_piece(home), _piece(home), _piece(home)]} if rng.randf() < 0.7 else {"do": "drop"})

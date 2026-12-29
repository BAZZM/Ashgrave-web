extends SceneTree

## The shared war's rules (war_realm.gd) played through without a network or a screen: founding, joining by code, the vault,
## feet that cheat, a cannon, a robbery, goods carried home, a banner pulled down, and the war saved and loaded.
## Run from a project that holds game/scripts: `godot --headless --path DIR -s res://realm_trial.gd`. Exit 1 on any failure.

const Realm := preload("res://scripts/war_realm.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Clan := preload("res://scripts/clan.gd")
const Fame := preload("res://scripts/war_fame.gd")

var r: RefCounted
var heard := {}
var bad := 0
var now := 1000000


func _ok(what: String, yes: bool, more: Variant = "") -> void:
	print("%s %s %s" % ["ok  " if yes else "FAIL", what, more])
	bad += 0 if yes else 1


func _world() -> Dictionary:
	return {"bank": {"x": 0, "z": 4000, "r": 300}, "town": {"x": 0, "z": 0, "r": 4500}, "mats": {"oak_log": 1, "copper_ore": 1, "iron_ore": 1, "hide": 1, "trout": 1, "marigold": 1},
		"gear": {Rules.KIT.weapon: {"dmg": 100, "heavy": false}}}


func _make() -> RefCounted:
	return Realm.new(_world(), func(_x, _z): return false, 7, now)


func _step(n := 1) -> void:
	for i in n:
		if r.sim.tick % 10 == 0:
			now += 1
			r.clock = now
		for e in r.step():
			heard[e.e] = heard.get(e.e, []) + [e]


## Walk there at a run, one tick at a time. False when put back.
func _walk(id: String, to: Vector2i, most := 4000) -> bool:
	for i in most:
		var f: Dictionary = r.folk[id]
		var at := Vector2(f.x, f.z)
		var d := Vector2(to) - at
		if d.length() < 5.0:
			return true
		var p := (at + d.limit_length(90.0)).round()
		if not r.feet(id, {"x": p.x, "z": p.y, "n": f.epoch, "s": r.sim.tick}).is_empty():
			return false
		_step()
	return false


func _mid(q: Array) -> Vector2i:
	return Vector2i(q[0] * 2000 + 1000, q[1] * 2000 + 1000)


## The game's clans raid: a camp with nobody at the wall loses all; an outer wall is shot down first; a spiked cannon ends it; and
## raiders cut down leave their cannon behind.
func _raided() -> void:
	for what in ["alone", "walls", "keep", "watch", "spike", "cut"]:
		heard.clear()
		r = _make()
		r.raid_in = 5
		r.settle_bands()
		r.enter("a", "A", Rules.KIT.weapon, "", ["", ""])
		var q := [-8, 6]
		_walk("a", _mid(q))
		r.order("a", {"do": "found", "name": "Night Herons", "mask": "crow", "cord": "vermilion", "square": q, "gate": 1, "vault_at": [-153, 133]})
		var s: Dictionary = r.clans[r.folk.a.clan]
		if what == "walls":
			for i in 5:
				for p in [["wall", -40 + i, 31, 0], ["wall", -40 + i, 34, 0]]:
					r.order("a", {"do": "build", "p": p})
			# The vault has a room of its own.
			for p in [["stone", -39, 33, 0], ["stone", -39, 33, 1], ["stone", -38, 33, 1]]:
				r.order("a", {"do": "build", "p": p})
		if what == "watch":
			for p in [["watch", -146, 126, 0], ["watch", -154, 126, 0]]:
				_ok("watch: a tower is built", r.order("a", {"do": "build", "p": p}) == "", Clan.may_build(s, p))
			_ok("watch: not two side by side", r.order("a", {"do": "build", "p": ["watch", -148, 127, 0]}) != "")
			s.vault.items = {"arrow": 40}
		if what == "keep":
			s.vault.items = {"iron_ore": 90, "oak_log": 45}
			_ok("keep: raised", r.order("a", {"do": "raise", "keys": Clan.edge(s), "to": 3}) == "", s.stage)
			for k in Clan.edge(s):
				s.walls[k][1] = s.walls[k][2]
			var secs := 0
			while Clan.keep(s) < int(Clan.BUILT.tenshu) and secs < 200:
				r.order("a", {"do": "work", "key": Clan.KEEP, "n": 200})
				_step(5)
				secs += 1
			_ok("keep: hammered up, no faster than it may be", Clan.keep_stands(s) and secs * 0.5 > 4.5, secs * 0.5)
			s.vault.items = {}
			r._raid_at = r._raid_at.duplicate()
			for b in r._raid_at:
				r._raid_at[b] = now + 5
		r.order("a", {"do": "put", "id": "oak_log", "n": 100})
		for i in 200:
			if not r._parties.is_empty():
				break
			_step()
		_ok("%s: raiders come" % what, r._parties.size() >= 1 and r._parties.values()[0].at == s.id, r._raid_at)
		if r._parties.is_empty():
			continue
		var id: String = r._parties.keys()[0]
		var party: RefCounted = r._parties[id]
		var had: int = Clan.stored(r.clans[id])
		if what in ["alone", "walls", "keep"]:
			r.sim.players.a.hp = 100000
			for i in 4200:
				if not r._parties.has(id):
					break
				r.sim.players.a.prot = r.sim.tick + 10  # nobody strikes them, and they do not strike
				_step()
			var fell: Array = heard.get("o_wall", []).filter(func(e): return e.down)
			_ok("%s: the vault goes" % what, party.rep.lost.get("oak_log", 0) >= 50 and Clan.stored(r.clans[id]) == had + 100 - 0, [party.rep, fell.map(func(e): return e.key), party.phase, party.key])
			_ok("%s: the banner goes" % what, not r.clans.has(s.id) and r.folk.a.clan == "" and heard.has("o_fallen"), r.sim.tick - party._t0)
			_ok("%s: walls fell on the way" % what, fell.any(func(e): return not e.built) and (what != "walls" or fell.any(func(e): return e.built)) and (what != "keep" or fell.any(func(e): return e.has("keep"))), fell.size())
			_ok("%s: they are gone, cannon and all" % what, not r.guns.has(party.gun_id) and r.sim.players.keys().all(func(k): return not k.begins_with("r")))
		elif what == "watch":
			for i in 4200:
				if not r._parties.has(id):
					break
				r.sim.players.a.prot = r.sim.tick + 10
				_step()
			var t := [["watch", 5, 5, 0]]
			r.clans["t"] = {"vault": {"items": {}, "at": [0, 0]}, "claims": [[0, 0]], "harm": {}, "built": t, "members": {}, "gate": 0, "walls": {}, "stage": 0}
			r._rings["t"] = []
			_ok("watch: a cannon can bring one down", r.target(Vector2i(900, 500), "") == ["t", "p|5|5|0"] and r.target(Vector2i(900, 500), "t") != ["t", "p|5|5|0"])
			r._balls.append([0, "t", "p|5|5|0"])
			for i in 2:
				r._balls.append([0, "t", "p|5|5|0"])
			r._balls_tick()
			_ok("watch: three shots do it", Clan.watches(r.clans.t, t).is_empty(), r.clans.t.harm)
			r.clans.erase("t")
			var loosed: int = heard.get("shot", []).size()
			_ok("watch: the towers shoot the raiders, an arrow a time", loosed > 5 and heard.get("shot_hit", []).size() > 0 and heard.shot.all(func(e): return e.p != "a"), [loosed, heard.get("shot_hit", []).size(), party.rep.downed, party.rep.lost, party.rep.banner])
		elif what == "spike":
			for i in 1500:
				if party.phase == "siege":
					break
				r.sim.players.a.prot = r.sim.tick + 10
				_step()
			_ok("spike: the cannon is set", party.phase == "siege", party.phase)
			r.folk.a.x = party.gun.x + 100
			r.folk.a.z = party.gun.z
			for i in 60:
				r.sim.players.a.prot = r.sim.tick + 10
				if r.offer("a") == "SPIKE":
					r.use("a")
				_step()
			_ok("spike: it works", party.rep.spiked, [r.offer("a"), party.works])
			_ok("spike: the vault is whole", Clan.stored(s) == 100)
		else:
			_step(5)
			for k in party.crew.keys():
				r.sim.players[k].hp = 1
				r.sim.players[k].x = r.folk.a.x + 100
				r.sim.players[k].z = r.folk.a.z
			for i in 900:
				if not r._parties.has(id):
					break
				r.sim.players.a.hp = 100
				var foe: String = r.sim.lock_of("a")
				if foe != "" and r.sim.players.a.act == "":
					r.fight("a", {"c": "swing", "k": "light", "at": foe, "dx": 0, "dz": 0})
				_step()
			_ok("cut: all of them", party.rep.downed == party.rep.raiders, party.rep.downed)
			_ok("cut: their cannon stays", r.guns.has(party.gun_id) and not r.guns[party.gun_id].has("raid"))
			if r.guns.has(party.gun_id):
				r.folk.a.x = r.guns[party.gun_id].x
				r.folk.a.z = r.guns[party.gun_id].z
				_step(2)
				_ok("cut: and is a's for the taking", r.offer("a") == "TAKE CANNON", r.offer("a"))


## a's clan is on [-8, 6], its cells -40..-36 by 30..34; b's on [-5, 6].
func _building(ca: String, cb: String) -> void:
	var s: Dictionary = r.clans[ca]
	var build := func(who: String, p: Array) -> String: return r.order(who, {"do": "build", "p": p})
	_ok("a trade is told", r.order("c", {"do": "trade", "trade": "woodcutter"}) == "" and s.members.c.trade == "woodcutter" and r.order("c", {"do": "trade", "trade": "king"}) != "" and r.order("c", {"do": "trade", "trade": ""}) == "")
	_ok("a member builds", build.call("c", ["wall", -39, 31, 0]) == "" and s.built.size() == 1, s.built)
	_ok("not twice in one place", build.call("a", ["fence", -39, 31, 0]) != "")
	_ok("not on the camp's own wall", build.call("a", ["wall", -39, 30, 0]) != "")
	_ok("not off the land", build.call("a", ["wall", -30, 31, 0]) != "" and build.call("b", ["wall", -39, 32, 0]) != "")
	_ok("nothing unheard of", build.call("a", ["palisade", -39, 32, 0]) != "" and r.order("a", {"do": "build"}) != "")
	_ok("who built it may take it down", r.order("c", {"do": "down", "p": ["wall", -39, 31, 0]}) == "" and s.built.is_empty())
	build.call("a", ["wall", -39, 31, 0])
	_ok("but not another's without leave", r.order("c", {"do": "down", "p": ["wall", -39, 31, 0], "own": true}) != "")
	_ok("a roof wants two walls", build.call("a", ["roof", -39, 31, 0]) != "")
	build.call("a", ["wall", -39, 31, 1])
	_ok("and then goes up", build.call("a", ["roof", -39, 31, 0]) == "")
	_ok("and holds them", r.order("a", {"do": "down", "p": ["wall", -39, 31, 1]}) != "")
	_ok("a wall into stone", r.order("a", {"do": "swap", "p": ["wall", -39, 31, 1], "id": "stone"}) == "" and s.built.has(["stone", -39, 31, 1]))
	# A wall stops whoever the rules move, a doorway only at its posts, and neither hands nor blows go through.
	build.call("a", ["door", -38, 32, 0])
	_ok("a wall is shut", r._shut(-39 * 400 + 200, 31 * 400, ca) and not r._shut(-38 * 400 + 200, 32 * 400, cb) and r._shut(-38 * 400 + 50, 32 * 400, cb))
	_ok("and between", r._between({"x": -15400, "z": 12300}, {"x": -15400, "z": 12500}) and not r._between({"x": -15000, "z": 12700}, {"x": -15000, "z": 12900}))
	# A shot brings the wall down, and the roof with it; the vault mends it at the server's own price.
	for i in 2:
		r._balls.append([r.sim.tick, ca, "edge|-39|31|0"])
		_step()
	_ok("shot down, roof and all", s.harm.get("edge|-39|31|0", ["", 1])[1] == 0 and s.harm.get("roof|-39|31|0", ["", 1])[1] == 0 and not r._shut(-39 * 400 + 200, 31 * 400, ca), s.harm)
	var short: String = r.order("a", {"do": "patch", "key": "edge|-39|31|0", "cost": {}})
	_ok("mending is not free", short != "", short)
	r.order("a", {"do": "put", "id": "oak_log", "n": 60})
	_ok("mended from the vault", r.order("a", {"do": "patch", "key": "edge|-39|31|0", "cost": {}}) == "" and s.vault.items.oak_log == 57, s.vault.items)
	for i in 3:
		r.order("a", {"do": "work", "key": "edge|-39|31|0", "n": 200})
	_ok("and up again", r._shut(-39 * 400 + 200, 31 * 400, ca) and not s.harm.has("edge|-39|31|0"), s.harm)
	# A plan: kept, paid for by the vault at the server's price, put up by the server.
	_ok("a plan is kept", r.order("c", {"do": "plan", "look": 0, "pieces": [["fence", 0, 0, 0], ["fence", 1, 0, 0]]}) == "")
	_ok("c may not spend", r.order("c", {"do": "stamp", "pieces": [["fence", -38, 33, 0]], "cost": {}}) != "")
	_ok("a stamps", r.order("a", {"do": "stamp", "pieces": [["fence", -38, 33, 0], ["fence", -37, 33, 0], ["fence", -37, 32, 0]], "cost": {}}) == "" and s.vault.items.oak_log == 54, s.vault.items)
	_step(10)
	_ok("it goes up piece by piece", s.site.size() == 2 and s.built.has(["fence", -38, 33, 0]), s.site)
	_ok("the rest is called off", r.order("a", {"do": "drop", "pieces": [], "cost": {"oak_log": 500}}) == "" and s.site.is_empty() and s.vault.items.oak_log == 56, s.vault.items)
	# More land, with a wall on it; it goes with the land when that is taken.
	_walk("a", _mid([-7, 6]))
	_ok("more land", r.order("a", {"do": "claim", "square": [-7, 6]}) == "" and build.call("a", ["stone", -34, 32, 1]) == "")
	_ok("the outer wall is what a cannon meets first", r.target(Vector2i(-12600, 13000), cb) == [ca, "edge|-34|32|1"], r.target(Vector2i(-12600, 13000), cb))
	var o: Dictionary = r.clans[cb]
	var had := [s.members.a.power, s.members.c.power]
	_walk("b", _mid([-6, 6]))
	r.order("b", {"do": "claim", "square": [-6, 6]})
	s.members.a.power = 0
	s.members.c.power = 100
	_walk("b", _mid([-7, 6]))
	var no: String = r.order("b", {"do": "claim", "square": [-7, 6]})
	_ok("taken with what stands on it", no == "" and o.built == [["stone", -34, 32, 1]] and not s.built.has(["stone", -34, 32, 1]), [no, o.built])
	r.order("b", {"do": "unclaim", "square": [-7, 6]})
	_ok("and gone when let go", o.built.is_empty())
	_walk("b", _mid([-6, 6]))
	r.order("b", {"do": "unclaim", "square": [-6, 6]})
	s.members.a.power = had[0]
	s.members.c.power = had[1]
	_walk("b", _mid([-5, 6]))
	_walk("a", _mid([-8, 6]))
	r.order("a", {"do": "take", "id": "oak_log", "n": 56})
	heard.clear()


func _initialize() -> void:
	r = _make()
	r.settle_bands()
	_ok("two bands settle", r.clans.size() == 2, r.clans.keys())
	for id in ["a", "b", "c"]:
		r.enter(id, id.to_upper(), Rules.KIT.weapon, "", ["", ""])
	var qa := [-8, 6]
	var qb := [-5, 6]
	_ok("walk a", _walk("a", _mid(qa)))
	_ok("walk b", _walk("b", _mid(qb)))
	var no: String = r.order("a", {"do": "found", "name": "Night Herons", "mask": "crow", "cord": "vermilion", "square": qa, "gate": 1, "vault_at": [-153, 133]})
	_ok("a founds", no == "", no)
	no = r.order("b", {"do": "found", "name": "Low Moon", "mask": "fox", "cord": "indigo", "square": qb, "gate": 3, "vault_at": [-87, 133]})
	_ok("b founds", no == "", no)
	var ca: String = r.folk.a.clan
	var cb: String = r.folk.b.clan
	_ok("wrong code", r.order("c", {"do": "join", "code": "ZZZZZ"}) != "")
	no = r.order("c", {"do": "join", "code": String(r.clans[ca].code).to_lower()})
	_ok("c joins a", no == "" and r.folk.c.clan == ca and r.clans[ca].members.size() == 2, no)
	_ok("c may not take", r.clans[ca].members.c.take == false)
	no = r.order("b", {"do": "put", "id": "oak_log", "n": 50})
	_ok("b puts", no == "" and Clan.stored(r.clans[cb]) == 50, no)
	_ok("the others do not see b's goods", r.clans_for("a").get(cb, {"vault": {"items": {}}}).vault.items.is_empty())
	_ok("nobody is told b's code", not r.clans_for("a").get(cb, {}).has("code"))
	_building(ca, cb)
	# Feet: a jump across the map and through a wall.
	var f: Dictionary = r.folk.a
	_ok("teleport refused", not r.feet("a", {"x": 20000, "z": 20000, "n": f.epoch, "s": 0}).is_empty())
	_ok("old feet ignored", r.feet("a", {"x": f.x, "z": f.z, "n": f.epoch - 1, "s": 0}).is_empty())
	_ok("a wall refuses", not _walk("a", _mid(qb) + Vector2i(0, 200)), r.folk.a.x)
	# The cannon: a's own, by the gate outside.
	var g := ""
	for k in r.guns:
		if r.guns[k].of == ca:
			g = k
	_ok("a cannon came with the clan", g != "")
	_ok("to it", _walk("a", Vector2i(r.guns[g].x, r.guns[g].z)))
	r.rope("a")
	_ok("on the rope", r.guns[g].by == "a", r.offer("a"))
	_ok("pull it", _walk("a", Vector2i(-10900, 13000)))
	r.use("a")
	_step(3)
	_ok("aimed", r.offer("a") == "FIRE", [r.offer("a"), r.guns[g]])
	var shots := 0
	while shots < 8 and r.offer("a") == "FIRE" and not heard.get("o_wall", []).any(func(e): return e.down):
		r.use("a")
		_step(120)
		shots += 1
	_ok("a wall is down", heard.get("o_wall", []).any(func(e): return e.down), shots)
	var hole := Vector2i.ZERO
	for e in heard.get("o_wall", []):
		if e.down:
			hole = Vector2i(e.x, e.z)
	_walk("b", _mid(qb) + Vector2i(0, 800))
	_ok("through the hole", _walk("a", hole + Vector2i(-150, 0)) and _walk("a", hole + Vector2i(150, 0)), hole)
	_ok("to the vault", _walk("a", Vector2i(-8700, 13250)), r.offer("a"))
	r.use("a")
	_step(400)
	_ok("robbed", Clan.stored(r.clans[cb]) == 0 and r.folk.a.carry.get("oak_log", 0) == 50, r.folk.a.carry)
	_ok("to the banner", _walk("a", _mid(qb) + Vector2i(-100, 0)), r.offer("a"))
	r.folk.b.fame = 45
	r.use("a")
	_step(int(Rules.RAID.banner) + 5)
	_ok("b's name falls", r.folk.b.fame == 15 and heard.has("o_named"), r.folk.b.fame)
	_ok("banner down", not r.clans.has(cb) and heard.has("o_fallen") and r.folk.b.clan == "" and r.lost.has("b"))
	_ok("home", _walk("a", _mid(qa) + Vector2i(1200, 0)) and _walk("a", _mid(qa) + Vector2i(500, 0)), [r.folk.a.x, r.folk.a.z])
	_step(3)
	_ok("goods in a's vault", Clan.stored(r.clans[ca]) == 50 and heard.has("o_home"), r.clans[ca].vault.items)
	# War names and prices (war_fame.gd): a banner and fifty goods got home make a name; three downs in a row a price.
	_ok("a war name for it", r.folk.a.fame >= 30 and Fame.rank(r.folk.a.fame) >= 1 and heard.has("o_named") and r.view("a").n[1] == 50, [r.folk.a.fame, r.folk.a.home])
	var had: int = r.folk.a.fame
	r.folk.b.fame = 100
	for i in 3:
		r._prices({"p": "c", "by": "b"})
	_step(1)
	_ok("a price on b's head", r.folk.b.streak == 3 and heard.has("o_price") and heard.o_price[0].price == 10 and r.view("a").h.size() == 1 and r.folk.b.fame == 106, [r.folk.b, r.view("a").h])
	r._prices({"p": "b", "by": "a"})
	_step(12)
	_ok("paid to who downs them", r.folk.b.streak == 0 and r.folk.a.owe.get("goods", {}).get("garlic", 0) == 10 and r.folk.a.due == 0 and heard.has("o_paid") and r.folk.a.fame == had + 7 and r.view("a").h.is_empty(), r.folk.a)
	_ok("a name falls with the banner", Fame.fallen(100) == 40 and Fame.fallen(45) == 15 and Fame.fallen(10) == 0 and Fame.price(2) == 0 and Fame.price(40) == 100)
	var kept: RefCounted = _make()
	kept.from_dict(r.to_dict())
	_ok("names are kept", kept.folk.a.fame == had + 7 and kept.folk.a.home == 50 and kept.folk.b.fame == 106)
	# A killing: b waits by a's gate and strikes c.
	_walk("c", _mid(qa) + Vector2i(3000, 0))
	_walk("b", _mid(qa) + Vector2i(3120, 0))
	r.folk.c.carry = {"hide": 4}
	var before: int = r.clans[ca].members.c.power
	for i in 900:
		if heard.has("downed"):
			break
		if r.sim.players.b.act == "":
			r.fight("b", {"c": "swing", "k": "light", "at": "c", "dx": 0, "dz": 0})
		_step()
	_ok("c is downed", heard.has("downed") and heard.downed[0].p == "c", heard.get("downed", []))
	_ok("and pays", r.clans[ca].members.c.power < before and heard.has("o_drop"), r.clans[ca].members.c.power)
	# Saved and loaded through JSON, as the server does it.
	var d: Variant = JSON.parse_string(JSON.stringify(r.to_dict()))
	var was: Dictionary = r.clans[ca].duplicate(true)
	r = _make()
	_ok("loads", r.from_dict(d))
	r.settle_bands()
	_ok("the clan is the same", r.clans[ca].code == was.code and r.clans[ca].vault.items == was.vault.items and r.clans[ca].members.size() == 2 and r.clans[ca].built == was.built, r.clans.keys())
	r.enter("b", "B", Rules.KIT.weapon, "", ["", ""])
	_step(20)
	_ok("b plants again", _walk("b", _mid([-5, 6])) and r.order("b", {"do": "found", "name": "Low Moon", "mask": "fox", "cord": "indigo", "square": [-5, 6], "gate": 3, "vault_at": [-87, 133]}) == "")
	_ok("b's cannon", r.guns.values().any(func(x): return x.of == r.folk.b.clan))
	r.leave("b")
	_step(5)
	_ok("b is gone", not r.sim.players.has("b"))
	_raided()
	r = _make()
	var t0 := Time.get_ticks_usec()
	for i in 24:
		r.enter("n%d" % i, "N", Rules.KIT.weapon, "", ["", ""])
	for i in 100:
		_step()
		for k in r.folk:
			if r.sim.players.has(k):
				r.view(k)
	print("a tick for 24 people: %.2f ms" % ((Time.get_ticks_usec() - t0) / 100000.0))
	print("REALM %s" % ("pass" if bad == 0 else "fail %d" % bad))
	quit(0 if bad == 0 else 1)

extends SceneTree

## The shared war's rules (war_realm.gd) played through without a network or a screen: founding, joining by code, the vault,
## feet that cheat, a cannon, a robbery, goods carried home, a banner pulled down, and the war saved and loaded.
## Run from a project that holds game/scripts: `godot --headless --path DIR -s res://realm_trial.gd`. Exit 1 on any failure.

const Realm := preload("res://scripts/war_realm.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Clan := preload("res://scripts/clan.gd")

var r: RefCounted
var heard := {}
var bad := 0
var now := 1000000


func _ok(what: String, yes: bool, more: Variant = "") -> void:
	print("%s %s %s" % ["ok  " if yes else "FAIL", what, more])
	bad += 0 if yes else 1


func _world() -> Dictionary:
	return {"bank": {"x": 0, "z": 4000, "r": 300}, "town": {"x": 0, "z": 0, "r": 4500}, "mats": {"oak_log": 1, "copper_ore": 1, "iron_ore": 1, "hide": 1, "trout": 1},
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
	r.use("a")
	_step(int(Rules.RAID.banner) + 5)
	_ok("banner down", not r.clans.has(cb) and heard.has("o_fallen") and r.folk.b.clan == "" and r.lost.has("b"))
	_ok("home", _walk("a", _mid(qa) + Vector2i(1200, 0)) and _walk("a", _mid(qa) + Vector2i(500, 0)), [r.folk.a.x, r.folk.a.z])
	_step(3)
	_ok("goods in a's vault", Clan.stored(r.clans[ca]) == 50 and heard.has("o_home"), r.clans[ca].vault.items)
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
	_ok("the clan is the same", r.clans[ca].code == was.code and r.clans[ca].vault.items == was.vault.items and r.clans[ca].members.size() == 2, r.clans.keys())
	r.enter("b", "B", Rules.KIT.weapon, "", ["", ""])
	_step(20)
	_ok("b plants again", _walk("b", _mid([-5, 6])) and r.order("b", {"do": "found", "name": "Low Moon", "mask": "fox", "cord": "indigo", "square": [-5, 6], "gate": 3, "vault_at": [-87, 133]}) == "")
	_ok("b's cannon", r.guns.values().any(func(x): return x.of == r.folk.b.clan))
	r.leave("b")
	_step(5)
	_ok("b is gone", not r.sim.players.has("b"))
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

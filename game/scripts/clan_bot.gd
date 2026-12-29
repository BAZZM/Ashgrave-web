extends RefCounted
## ---- Clan test (tools/check.js scenario `clan`): `--autoplay=gather --clan-test`. Asks how much of the land may be
## claimed, plants a banner through overworld_clan.gd, then checks the camp (fence, gate, vault), the vault's rules, a save
## round trip, the walls raised, broken and mended, the keep over the vault, a plan kept, stamped and raised, buildings shot at, broken and mended, watchtowers, and giving the land up. Prints "CLAN <name> ok=" per check and "CLAN done" ("CLAN fail ..." when no land is found).

const Clan := preload("res://scripts/clan.gd")
const Solids := preload("res://scripts/solids.gd")

var bots
var ow


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("CLAN %s ok=%s %s" % [name, ok, kv])


func _walk(from: Vector3, d: Vector3, secs: float) -> void:
	bots._ar_put(from, atan2(-d.x, -d.z))
	await bots._ar_ready(from)
	bots._ar_step(1.0 / 60.0, Vector2.ZERO, true)
	var t := 0.0
	while t < secs:
		bots._ar_step(1.0 / 60.0, Vector2(0, -1), true)
		t += 1.0 / 60.0


## The rules alone, on a dictionary of their own: no world, no save.
func _rules() -> void:
	var s := {}
	var f := {"do": "found", "by": "a", "by_name": "A", "name": "  Low   Moon!! ", "mask": "fox", "cord": "pine", "square": [1, 2], "gate": 1, "vault_at": [25, 45]}
	var short := f.duplicate()
	short.name = "x"
	var no_name: String = Clan.act(s, short, 100)
	var founded: String = Clan.act(s, f, 100)
	var pieces: Dictionary = (load("res://scripts/overworld_build.gd") as GDScript).PIECES
	_say("prices", Clan.COST.keys().all(func(k): return pieces[k].cost == Clan.COST[k]) and Clan.COST.size() == (load("res://scripts/overworld_build.gd") as GDScript).ORDER.size() + 1)
	var twice: String = Clan.act(s, f, 101)
	s.members.b = {"name": "B", "rank": "member", "take": false, "power": 300}
	var put: String = Clan.act(s, {"do": "put", "by": "b", "id": "oak_log", "n": 30}, 102)
	var full: String = Clan.act(s, {"do": "put", "by": "b", "id": "oak_log", "n": 171}, 103)
	var held: String = Clan.act(s, {"do": "take", "by": "b", "id": "oak_log", "n": 5}, 104)
	# The leader's trust: nobody else gives it, the leader keeps it, and it is logged once.
	var mine: String = Clan.act(s, {"do": "trust", "by": "b", "who": "b", "on": true}, 104)
	var lead: String = Clan.act(s, {"do": "trust", "by": "a", "who": "a", "on": false}, 104)
	var ghost: String = Clan.act(s, {"do": "trust", "by": "a", "who": "z", "on": true}, 104)
	var given: String = Clan.act(s, {"do": "trust", "by": "a", "who": "b", "on": true}, 104)
	Clan.act(s, {"do": "trust", "by": "a", "who": "b", "on": true}, 104)
	var took_b: String = Clan.act(s, {"do": "take", "by": "b", "id": "oak_log", "n": 1}, 104)
	Clan.act(s, {"do": "put", "by": "b", "id": "oak_log", "n": 1}, 104)
	var ended: String = Clan.act(s, {"do": "trust", "by": "a", "who": "b", "on": false}, 104)
	var after: String = Clan.act(s, {"do": "take", "by": "b", "id": "oak_log", "n": 1}, 104)
	var read: Dictionary = Clan.clean(JSON.parse_string(JSON.stringify(s)))
	_say("trust", mine != "" and lead != "" and ghost != "" and s.members.a.take and given == "" and took_b == "" and ended == "" and after != "" and s.log.map(func(l): return l[2]) == ["put", "trust", "take", "put", "trust"]
		and JSON.stringify(read.members) == JSON.stringify(s.members) and JSON.stringify(read.log) == JSON.stringify(s.log), "log=%s" % [s.log])
	s.log = [s.log[0]]
	var stranger: String = Clan.act(s, {"do": "take", "by": "c", "id": "oak_log", "n": 5}, 105)
	var less: String = Clan.act(s, {"do": "take", "by": "a", "id": "oak_log", "n": -5}, 106)
	var took: String = Clan.act(s, {"do": "take", "by": "a", "id": "oak_log", "n": 30}, 107)
	var not_yours: String = Clan.act(s, {"do": "leave", "by": "b"}, 108)
	_say("rules", no_name != "" and founded == "" and twice != "" and s.name == "Low Moon" and put == "" and full != "" and held != "" and stranger != "" and less != ""
		and took == "" and s.vault.items.is_empty() and s.log.size() == 2 and not_yours != "" and s.safe_until == 100 + Clan.SAFE, "name='%s' log=%s" % [s.name, s.log])


## Power, more land, and taking it: the rules alone.
func _power_rules() -> void:
	var s := {}
	Clan.act(s, {"do": "found", "by": "a", "by_name": "A", "name": "Low Moon", "mask": "fox", "cord": "pine", "square": [0, 0], "gate": 0, "vault_at": [5, 5]}, 0)
	var far: String = Clan.act(s, {"do": "claim", "by": "a", "square": [2, 0]}, 1)
	var held: String = Clan.act(s, {"do": "claim", "by": "a", "square": [1, 0], "taken": [[1, 0]]}, 1)
	var one: String = Clan.act(s, {"do": "claim", "by": "a", "square": [1, 0]}, 1)
	var two: String = Clan.act(s, {"do": "claim", "by": "a", "square": [2, 0]}, 1)
	var weak: String = Clan.act(s, {"do": "claim", "by": "a", "square": [3, 0]}, 1)
	var cut: String = Clan.act(s, {"do": "unclaim", "by": "a", "square": [1, 0]}, 1)
	var home: String = Clan.act(s, {"do": "unclaim", "by": "a", "square": [0, 0]}, 1)
	_say("grow", far != "" and held != "" and one == "" and two == "" and weak != "" and cut != "" and home != "" and s.claims == [[0, 0], [1, 0], [2, 0]] and Clan.room(s) == 400, "weak='%s'" % weak)
	var b := Clan.band("Ashen Kite", "fox", "indigo", 0)
	var strong: String = Clan.overclaim(b, s, [2, 0], 2)
	s.harm = {"p|50|10|0": ["fire", 10, 10], "edge|1|1|0": ["wall", 10, 10], "post": ["standard", 10, 10]}
	s.site = [["fire", 50, 10, 0], ["wall", 1, 1, 0]]
	Clan.act(s, {"do": "died", "by": "a"}, 3)
	var inner: String = Clan.overclaim(b, s, [1, 0], 4)
	var took: String = Clan.overclaim(b, s, [2, 0], 4)
	var enough: String = Clan.overclaim(b, s, [1, 0], 5)
	_say("overclaim", strong != "" and inner != "" and took == "" and enough != "" and s.claims == [[0, 0], [1, 0]] and b.claims == [[2, 0]] and s.harm.keys() == ["edge|1|1|0", "post"] and s.site == [["wall", 1, 1, 0]]
		and s.log[-1] == [4, "Ashen Kite", "seized", "land", 1], "harm=%s site=%s" % [s.harm.keys(), s.site])
	var back: String = Clan.overclaim(s, b, [2, 0], 6)
	for i in 4:
		Clan.act(b, {"do": "died", "by": "band"}, 6)
	var short: String = Clan.overclaim(s, b, [2, 0], 6)
	Clan.act(s, {"do": "rest", "by": "a", "n": 9999}, 7)
	var again: String = Clan.overclaim(s, b, [2, 0], 8)
	var kept: Dictionary = Clan.clean(JSON.parse_string(JSON.stringify(b)))
	var old: Dictionary = s.duplicate(true)
	old.members.a.erase("power")
	_say("back", back != "" and short != "" and again == "" and b.claims.is_empty() and Clan.power(s) == 500 and Clan.power(b) == 0 and kept == b and Clan.power(Clan.clean(old)) == 300, "short='%s'" % short)


## What a stretch costs, what comes back out of it, and what a blow and mending do: the rules alone.
func _wall_rules() -> void:
	var s := {}
	Clan.act(s, {"do": "found", "by": "a", "by_name": "A", "name": "Low Moon", "mask": "fox", "cord": "pine", "square": [0, 0], "gate": 0, "vault_at": [5, 5]}, 0)
	s.members.b = {"name": "B", "rank": "member", "take": false}
	var ring: Array = Clan.edge(s)
	var poor: String = Clan.act(s, {"do": "raise", "by": "a", "keys": ring, "to": 1}, 1)
	s.vault.items = {"oak_log": 7}
	var held: String = Clan.act(s, {"do": "raise", "by": "b", "keys": ring, "to": 1}, 2)
	var odd: String = Clan.act(s, {"do": "raise", "by": "a", "keys": ["99,99,0"], "to": 1}, 2)
	var beyond: String = Clan.act(s, {"do": "raise", "by": "a", "keys": ring, "to": 9}, 2)
	var some: String = Clan.act(s, {"do": "raise", "by": "a", "keys": ring, "to": 1}, 3)
	var gate: Array = Clan.wall(s, ring[0])
	_say("price", ring.size() == 20 and poor != "" and held != "" and odd != "" and beyond != "" and some == "" and s.vault.items == {"oak_log": 1} and s.walls.size() == 2 and gate == [1, 100, 300] and s.stage == 0, "poor='%s' gate=%s" % [poor, gate])
	Clan.act(s, {"do": "work", "by": "a", "key": ring[0], "n": 9999}, 4)
	Clan.hit(s, ring[0], 150)
	var hurt: Array = Clan.wall(s, ring[0])
	var short: String = Clan.act(s, {"do": "mend", "by": "a", "keys": [ring[0]]}, 5)
	s.vault.items = {"oak_log": 2, "copper_ore": 4}
	var mended: String = Clan.act(s, {"do": "mend", "by": "a", "keys": [ring[0]]}, 6)
	Clan.act(s, {"do": "work", "by": "a", "key": ring[0], "n": 9999}, 7)
	var whole: Array = Clan.wall(s, ring[0])
	var stone: String = Clan.act(s, {"do": "raise", "by": "a", "keys": [ring[0]], "to": 2}, 8)
	_say("mend", hurt == [1, 150, 150] and short != "" and mended == "" and whole == [1, 300, 300] and stone == "" and s.vault.items == {"oak_log": 3}, "hurt=%s vault=%s" % [hurt, s.vault.items])
	# Trades: a woodcutter's logs, a miner's ore and a smith's mending cost the clan a quarter less, never under one.
	var t := {}
	Clan.act(t, {"do": "found", "by": "a", "by_name": "A", "name": "Low Moon", "mask": "fox", "cord": "pine", "square": [0, 0], "gate": 0, "vault_at": [5, 5]}, 0)
	t.members.b = {"name": "B", "rank": "member", "take": false}
	var k: String = Clan.edge(t)[1]
	var plain := [Clan.price(t, k, 1), Clan.price(t, k, 2)]
	var none: String = Clan.act(t, {"do": "trade", "by": "a", "trade": "baker"}, 1)
	Clan.act(t, {"do": "trade", "by": "a", "trade": "woodcutter"}, 1)
	Clan.act(t, {"do": "trade", "by": "b", "trade": "miner"}, 1)
	var cheap := [Clan.price(t, k, 1), Clan.price(t, k, 2)]
	t.vault.items = {"oak_log": 10}
	Clan.act(t, {"do": "stamp", "by": "a", "pieces": [["fence", 0, 0, 0]], "cost": {"oak_log": 4}}, 2)
	var paid: int = t.vault.items.oak_log
	Clan.act(t, {"do": "drop", "by": "a", "pieces": [["fence", 0, 0, 0]], "cost": {"oak_log": 4}}, 3)
	var unsmithed: Dictionary = Clan.cut(t, {"hide": 4, "oak_log": 1}, true)
	Clan.act(t, {"do": "trade", "by": "b", "trade": "smith"}, 4)
	var best: String = Clan.trade_of(func(sk: String) -> int: return {"smithing": 30, "mining": 25}.get(sk, 1))
	_say("trades", plain == [{"oak_log": 3}, {"copper_ore": 4}] and none != "" and cheap == [{"oak_log": 2}, {"copper_ore": 3}] and paid == 7 and t.vault.items.oak_log == 10 and unsmithed == {"hide": 4, "oak_log": 1}
		and Clan.cut(t, {"hide": 4, "oak_log": 1}, true) == {"hide": 3, "oak_log": 1} and Clan.price(t, k, 2) == {"copper_ore": 4} and best == "smith" and Clan.trade_of(func(_sk: String) -> int: return 19) == "",
		"plain=%s cheap=%s paid=%d best=%s" % [plain, cheap, paid, best])


## The camp's own ring in the world: paid from the vault, hammered up, struck and mended.
func _walls(c, x0: float, z0: float) -> void:
	var st: Dictionary = Run.data.clan
	var middle := Vector3(x0 + 10.0, 0, z0 + 10.0)
	bots._ar_put(middle, 0.0)
	st.vault.items = {}
	var poor: String = c.raise_all()
	st.vault.items = {"oak_log": 60}
	var room := Clan.room(st)
	var paid: String = c.raise_all()
	var low: float = ow.build.wear.values().min()
	var rounds := 0
	while not ow.build.wear.is_empty() and rounds < 200:
		c.hammer(1.0)
		rounds += 1
	var timber: int = ow.build.camp.filter(func(p): return p[0] == "palisade").size()
	_say("raise", poor != "" and paid == "" and st.vault.items.is_empty() and st.stage == 1 and Clan.room(st) > room and timber == 19 and low < 1.0 and ow.build.wear.is_empty() and rounds < 60, "poor='%s' low=%.2f seconds=%d room=%d" % [poor, low, rounds, Clan.room(st)])
	st.vault.items = {"copper_ore": 80}
	var stone: String = c.raise_all()
	while not ow.build.wear.is_empty() and rounds < 400:
		c.hammer(1.0)
		rounds += 1
	_say("stone", stone == "" and st.stage == 2 and st.vault.items == {"oak_log": 60} and not ow.terrain._blocked(Vector3(x0 + 10.0, 0, z0)))
	# With the hero by the wall the camera stays on their side of it.
	var by := Vector3(x0 + 10.0, ow.walk_y(x0 + 10.0, z0 + 17.0), z0 + 17.0)
	var line: float = ow.terrain.clear_line(by, by + Vector3(4, 3.3, 6.6))
	# With no room there, the wall gives way instead, and the camera stands far enough off to have the hero in view.
	var tight := by + Vector3(0, 0, 1.9)
	var near: float = ow.terrain.clear_line(tight, tight + Vector3(0, 3.3, 6.6))
	var parted: int = _between(tight + Vector3(0, 3.3, 6.6 * near), tight + Vector3(0, 1.4, 0))
	_say("camera", 6.6 * line < 2.6 and near > 0.5 and parted == 0 and ow.terrain.clear_line(by, by + Vector3(0, 3.3, -6.6)) == 1.0, "line=%.2f near=%.2f parted=%d" % [line, near, parted])
	# A stretch brought down is a gap to walk through; mended and hammered, it shuts again.
	var key := Clan.key_of(["", int(x0 / 4.0) + 5, int(z0 / 4.0) + 1, 1])
	var at := Vector3(x0 + 20.0, 0, z0 + 6.0)
	var shut: bool = ow.terrain._blocked(at)
	Clan.hit(st, key, 5000)
	c._show()
	var gap: bool = not ow.terrain._blocked(at)
	st.vault.items = {"copper_ore": 4}
	Run.data.clan = JSON.parse_string(JSON.stringify(Run.data.clan))
	c.load_saved()
	st = Run.data.clan
	var kept: Array = Clan.wall(st, key)
	var mended: String = c.mend_all()
	for i in 12:
		c.hammer(1.0)
	_say("breach", shut and gap and kept == [2, 0, 0] and mended == "" and st.vault.items.is_empty() and ow.terrain._blocked(at) and Clan.wall(st, key) == [2, 900, 900], "shut=%s gap=%s kept=%s why='%s'" % [shut, gap, kept, mended])


## The last stage: iron all round, then the keep rises over the vault, locks it, comes down and is mended.
func _keep(c) -> void:
	var b = ow.build
	var st: Dictionary = Run.data.clan
	var wheel: Array = (load("res://scripts/overworld_build_wheel.gd") as GDScript).get_script_constant_map().RAISES
	var fits: bool = wheel == Clan.TIERS.slice(1).map(func(t): return t.name) + ["mend"] and Clan.EDGE.size() == Clan.TIERS.size() and Clan.ROOM.size() == Clan.STAGES.size()
	var before: bool = not Clan.keep_stands(st)
	st.vault.items = {"iron_ore": 80, "oak_log": 40}
	var no: String = c.raise_all()
	var pieces: Array = b.camp.filter(func(p): return p[0] == "tenshu")
	var rising: bool = pieces.size() == 1 and Clan.keep(st) == 0 and b._whole(pieces[0]) == 0.0
	if pieces.is_empty():
		_say("keep", false, "why='%s' stage=%d" % [no, st.stage])
		return
	var secs := 0
	while not b.wear.is_empty() and secs < 400:
		c.hammer(1.0)
		secs += 1
	var most: bool = c.next_job().left == 0 and c.raise_all() != "" and Clan.room(st) == Clan.ROOM[3]
	_say("keep", fits and before and no == "" and st.stage == 3 and rising and secs < 120 and Clan.keep_stands(st) and Clan.keep(st) == Clan.BUILT.tenshu and st.vault.items == {"copper_ore": 80} and most, "why='%s' seconds=%d keep=%d vault=%s" % [no, secs, Clan.keep(st), st.vault.items])
	# In under it to the vault, on two feet, with a roof overhead; its legs stop a body.
	var o: Vector2 = b.centre(pieces[0])
	var v := Vector2(st.vault.at[0], st.vault.at[1])
	var by := Vector3(v.x, 0, v.y + 1.6)
	by.y = ow.walk_y(by.x, by.z)
	var under: bool = not ow.terrain._blocked(by) and ow.terrain.ceiling(by.x, by.z, by.y) < by.y + 6.0
	var leg: bool = ow.terrain._blocked(Vector3(o.x + 2.35, 0, o.y + 2.35))
	# Struck from outside, high on its wall; down it goes; what a save keeps of it; mending costs its own price.
	var at := Vector3(o.x + 2.9, b._base(pieces[0]) + 5.5, o.y)
	var miss: Dictionary = c.strike(at + Vector3(0, 30, 0), 100)
	var one: Dictionary = c.strike(at, 100)
	var two: Dictionary = c.strike(at, 5000)
	var saved: Dictionary = Clan.clean(JSON.parse_string(JSON.stringify(st)))
	var down: bool = two.get("down", false) and not Clan.keep_stands(st) and not Clan.keep_stands(saved) and saved.harm == st.harm and not ow.terrain._blocked(Vector3(o.x + 2.35, 0, o.y + 2.35))
	st.vault.items = Clan.KEEP_COST.duplicate()
	var bill: Dictionary = c.mending()
	var mended: String = c.mend_all()
	for i in 40:
		c.hammer(1.0)
	_say("tower", under and leg and miss.is_empty() and one.get("key") == Clan.KEEP and one.health == Clan.BUILT.tenshu - 100 and down and bill == {"left": 1, "cost": Clan.KEEP_COST} and mended == "" and Clan.keep(st) == Clan.BUILT.tenshu
		and st.vault.items.is_empty() and st.harm.is_empty() and b.wear.is_empty(), "under=%s leg=%s miss=%s one=%s two=%s bill=%s why='%s'" % [under, leg, miss, one, two, bill, mended])
	# The checks that follow want the stone fort back.
	st.stage = 2
	st.walls = {}
	for k in Clan.edge(st):
		st.walls[k] = [2, 900, 900]
	c._show()


## Watchtowers: only on the clan's land, so many and so far apart, shooting the vault's arrows while they stand.
func _watch(c, sq: Array) -> void:
	var b = ow.build
	var st: Dictionary = Run.data.clan
	var o := Vector2i(sq[0] * 20, sq[1] * 20)
	Run.data.builds = []
	c._show()
	bots._ar_put(Vector3(o.x + 10, 0, o.y + 17), 0.0)
	var bag: Dictionary = Run.data.mats.duplicate()
	Run.data.mats = {"oak_log": 60, "copper_ore": 30}
	var off: String = b.why_not(["watch", o.x + 26, o.y + 4, 0])
	var edge: String = b.why_not(["watch", o.x + 1, o.y + 4, 0])
	var one: String = b.add(["watch", o.x + 3, o.y + 4, 0])
	var near: String = b.why_not(["watch", o.x + 5, o.y + 4, 0])
	var plan: String = c.plans.why_not([["watch", o.x + 9, o.y + 4, 0], ["watch", o.x + 11, o.y + 4, 0]])
	for p in [["watch", o.x + 17, o.y + 4, 0], ["watch", o.x + 3, o.y + 10, 0]]:
		one += b.add(p)
	Run.data.builds.append(["watch", o.x + 4, o.y + 17, 0])
	var most: String = b.why_not(["watch", o.x + 12, o.y + 5, 0])
	var paid: bool = Run.data.mats == {"oak_log": 30, "copper_ore": 18}
	_say("watch", off != "" and edge != "" and one == "" and "Too near another" in near and "Too near another" in plan and "at most" in most and paid and "watch" in b.order() and ow.terrain._blocked(Vector3(o.x + 3, 0, o.y + 4)), "off='%s' edge='%s' one='%s' near='%s' plan='%s' most='%s'" % [off, edge, one, near, plan, most])
	# One down does not shoot, and none do without arrows; its harm is kept where the drawing keeps it.
	st.vault.items = {"arrow": 2}
	var hit: Dictionary = c.strike(Vector3(o.x + 3, b._base(["watch", o.x + 3, o.y + 4, 0]) + 2.0, o.y + 4), 5000)
	var up: Array = Clan.watches(st, Run.data.builds)
	var shots := [Clan.act(st, {"do": "loose"}, 0) == "", Clan.loose(st), Clan.act(st, {"do": "loose"}, 0) == ""]
	_say("loose", hit.get("down") == true and up.size() == 3 and up[0].at == [o.x + 17, o.y + 4] and shots == [true, true, false] and st.vault.items.is_empty() and Clan.watches(st, []).is_empty(), "hit=%s up=%s shots=%s" % [hit, up, shots])
	st.harm = {}
	Run.data.builds = []
	Run.data.mats = bag
	c._show()


## A hut built by hand is kept as a plan, stamped down turned, paid for by the vault, goes up by itself, and is called off.
func _plans(c, sq: Array) -> void:
	var b = ow.build
	var st: Dictionary = Run.data.clan
	var pl = c.plans
	var bag: Dictionary = Run.data.mats.duplicate()
	var x: int = sq[0] * 5
	var z: int = sq[1] * 5
	# A new clan's own first plans go up somewhere on its land.
	var fit: Array = []
	Run.data.builds = []
	bots._ar_put(Vector3(x * 4 + 10, 0, z * 4 + 18), 0.0)
	st.vault.items = {"oak_log": 60, "marigold": 5, "copper_ore": 10}
	for n in st.plans.size():
		for i in 25:
			if pl.why_not(pl.pieces_at(n, Vector3((x + i % 5) * 4 + 2, 0, (z + floori(i / 5.0)) * 4 + 2))) == "":
				fit.append(i)
				break
	# Over a rock no plan and no wall goes up; the same ones do once it is gone.
	var spot: Vector3 = Vector3((x + fit[0] % 5) * 4 + 2, 0, (z + floori(fit[0] / 5.0)) * 4 + 2) if not fit.is_empty() else Vector3.ZERO
	var on: Array = pl.pieces_at(0, spot)
	var ch: Dictionary = ow._chunks[ow.terrain._chunk_of(spot)]
	var c0: Vector2 = b.centre(on[1])
	ch.solids.append(Solids.boulder(c0.x, c0.y, 1.2, Land.height(c0.x, c0.y), 2.0))
	await bots._ar_frame()
	var rock := [pl.why_not(on), b.why_not(on[1])]
	ch.solids.pop_back()
	await bots._ar_frame()
	_say("rock", rock[0] == rock[1] and "in the way" in rock[0] and pl.why_not(on) == "" and b.why_not(on[1]) == "", "%s clear='%s'" % [rock, pl.why_not(on)])
	_say("first", st.plans.size() == 2 and fit.size() == 2 and st.plans == Clan.FIRST_PLANS, "at=%s" % [fit])
	st.plans = []
	var odd := 0
	for p in [["wall", 3, -2, 0], ["wall", 0, 4, 1], ["floor", 2, 1, 0], ["bench", 2, 3, 1]]:
		var kind: String = b.PIECES[p[0]].kind
		var one: Array = pl.turned(p, kind, 1)
		# A quarter turn to the right about the first cell's middle, by the piece's own middle.
		var was: Vector2 = b.centre(p) - Vector2(2, 2)
		odd += 0 if pl.turned(p, kind, 4) == p and b.centre(one).is_equal_approx(Vector2(-was.y, was.x) + Vector2(2, 2)) else 1
	var hut := [["floor", x + 3, z + 1, 0], ["wall", x + 3, z + 1, 0], ["wall", x + 3, z + 2, 0], ["door", x + 4, z + 1, 1], ["roof", x + 3, z + 1, 0], ["bench", x * 4 + 14, z * 4 + 6, 0]]
	Run.data.builds = hut.duplicate(true) + [["fence", x + 1, z + 3, 0]]
	b._rebuild()
	var kept: String = pl.keep(1)
	var plan: Dictionary = st.plans[0] if st.plans.size() == 1 else {"pieces": []}
	_say("plan", odd == 0 and kept == "" and plan.pieces.size() == 6 and plan.pieces[0] == ["floor", 0, 0, 0] and plan.pieces[-1] == ["bench", 2, 2, 0], "odd=%d why='%s' pieces=%s" % [odd, kept, plan.pieces])
	Run.data.builds = []
	b._rebuild()
	bots._ar_put(Vector3(x * 4 + 10, 0, z * 4 + 18), 0.0)
	plan.look = posmod(pl._look() + 1, 4)
	st.vault.items = {"oak_log": 5}
	# The first cell the land lets it stand on, away from the vault and the banner.
	var all: Array = []
	var why := "none"
	var poor := ""
	for i in 25:
		var q: Array = pl.pieces_at(0, Vector3((x + i % 5) * 4 + 2, 0, (z + floori(i / 5.0)) * 4 + 2))
		st.vault.items = {"oak_log": 5}
		poor = pl.why_not(q)
		st.vault.items = {"oak_log": 40, "marigold": 5}
		why = pl.why_not(q)
		if why == "":
			all = q
			break
	var off: String = pl.why_not(pl.pieces_at(0, Vector3(x * 4 - 30, 0, z * 4 + 10)))
	var no: String = pl.stamp(all) if why == "" else why
	var cost: Dictionary = pl.bill(plan.pieces)
	var paid: bool = st.vault.items == {"oak_log": 40 - int(cost.oak_log), "marigold": 5 - int(cost.marigold)}
	var early := (Run.data.builds as Array).size()
	_say("stamp", no == "" and "vault needs" in poor and off != "" and paid and early == 0 and pl.site().size() == 6 and Run.data.mats == bag, "why='%s' poor='%s' off='%s' cost=%s" % [no, poor, off, cost])
	if no != "":
		return
	# Two pieces up, then a save and a load, then the rest; the last is called off and paid back.
	pl.raise_next()
	pl.raise_next()
	Run.data.clan = JSON.parse_string(JSON.stringify(Run.data.clan))
	c.load_saved()
	st = Run.data.clan
	var half: int = pl.site().size()
	for i in 3:
		pl.raise_next()
	var up := (Run.data.builds as Array).duplicate(true)
	var logs := int(st.vault.items.get("oak_log", 0))
	var undone: String = b.undo()
	var same: bool = up == all.slice(0, 5)
	_say("rise", half == 4 and same and undone == "" and pl.site().is_empty() and int(st.vault.items.oak_log) == logs + 4 and st.plans.size() == 1, "half=%d up=%d logs=%d to %d" % [half, up.size(), logs, st.vault.items.oak_log])
	_say("forget", pl.forget(0) == "" and pl.count() == 0 and pl.forget(0) != "")
	Run.data.builds = []
	b._rebuild()
	Run.data.mats = bag


## A hut on the land is shot at: what is struck, the roof that falls, the way through, the save, mending and what a ruin is worth.
func _harm(c, sq: Array) -> void:
	var b = ow.build
	var st: Dictionary = Run.data.clan
	var x: int = sq[0] * 5 + 2
	var z: int = sq[1] * 5 + 3
	st.vault.items = {}
	Run.data.builds = [["wall", x, z, 0], ["wall", x, z + 1, 0], ["roof", x, z, 0], ["bench", x * 4 + 2, z * 4 + 2, 0], ["wall", x, z - 200, 0]]
	c._show()
	bots._ar_put(Vector3(x * 4 - 3, 0, z * 4 + 2), 0.0)
	var mid := Vector3(x * 4 + 2, 0, z * 4)
	mid.y = b._base(Run.data.builds[0]) + 1.0
	var over: Dictionary = c.strike(mid + Vector3(0, 30, 0), 100)
	var wide: Dictionary = c.strike(mid + Vector3(1.9, 0, -1.4), 100)
	var home: Dictionary = c.strike(Vector3(mid.x, Land.height(mid.x, mid.z - 800) + 1.0, mid.z - 800), 100)
	var one: Dictionary = c.strike(mid + Vector3(0, 0, -0.4), 100)
	var solid: bool = ow.terrain._blocked(mid)
	var two: Dictionary = c.strike(mid, 5000)
	var open: bool = not ow.terrain._blocked(mid)
	var again: Dictionary = c.strike(mid, 100)
	_say("strike", over.is_empty() and wide.is_empty() and home.is_empty() and one.get("health") == 200 and not one.down and solid and two.get("down") == true and two.fell.size() == 1 and open and again.is_empty() and b._whole(Run.data.builds[2]) == 0.0, "one=%s two=%s wide=%s home=%s again=%s" % [one, two, wide, home, again])
	# The camp's gate stands until its health is gone; a stretch of the ring answers by its own key.
	var gate: String = Clan.edge(st)[0]
	var gp: Array = b.camp.filter(func(p): return Clan.key_of(p) == gate and b.PIECES[p[0]].kind == "edge")[0]
	var ga := Vector3(b.centre(gp).x, b._base(gp) + 1.0, b.centre(gp).y)
	var g1: Dictionary = c.strike(ga, 899)
	var g2: Dictionary = c.strike(ga, 1)
	_say("gate", g1.get("key") == gate and g1.health == 1 and not g1.down and g2.get("down") == true, "%s %s" % [g1, g2])
	st.vault.items = {"copper_ore": 4, "oak_log": 1}
	Run.data.clan = JSON.parse_string(JSON.stringify(Run.data.clan))
	c.load_saved()
	st = Run.data.clan
	var job: Dictionary = c.mending()
	var held: String = b.swap(0, "stone")
	var part: String = c.mend_all()
	var short: String = c.mend_all()
	st.vault.items = {"oak_log": 5, "marigold": 2}
	var rest: String = c.mend_all()
	for i in 30:
		c.hammer(1.0)
	_say("rebuild", job.left == 3 and job.cost == {"copper_ore": 4, "oak_log": 5, "marigold": 2} and held != "" and part == "" and short != "" and rest == "" and st.harm.is_empty() and b.wear.is_empty() and st.vault.items.is_empty() and ow.terrain._blocked(mid), "job=%s part='%s' short='%s' rest='%s' harm=%s wear=%s" % [job, part, short, rest, st.harm, b.wear])
	# The clan's banner: struck, kept, broken, mended.
	var std: Array = b.camp.filter(func(p): return p[0] == "standard")[0]
	var sa := Vector3(b.centre(std).x, b._base(std) + 2.0, b.centre(std).y)
	var p1: Dictionary = c.strike(sa, 150)
	var p2: Dictionary = c.strike(sa, 150)
	var kept_post: Dictionary = Clan.clean(JSON.parse_string(JSON.stringify(st)))
	var down: bool = Clan.post(st) == 0 and b._whole(std) == 0.0 and c.strike(sa, 1).is_empty() and Clan.post(kept_post) == 0 and c.has()
	st.vault.items = {"oak_log": 3}
	var post_no: String = c.mend_all()
	for i in 12:
		c.hammer(1.0)
	_say("post", p1 == {"key": "post", "health": 50, "down": false, "fell": []} and p2.down and down and post_no == "" and st.vault.items.is_empty() and Clan.post(st) == 200 and st.harm.is_empty() and b.wear.is_empty(), "%s %s why='%s'" % [p1, p2, post_no])
	# A broken wall gives back what is left of it; giving up the land takes the ruins with it.
	c.strike(mid, 5000)
	var logs := Run.mat("oak_log")
	var took: String = b.take(0)
	var worth := Run.mat("oak_log") - logs
	c.strike(mid + Vector3(0, 0, 4), 5000)
	c.harm.clear_ruins()
	_say("ruins", took == "" and worth == 0 and Run.data.builds.map(func(p): return p[0]) == ["bench", "wall"] and st.harm.size() == 2, "worth=%d left=%s harm=%s" % [worth, Run.data.builds, st.harm])
	st.harm = {}
	Run.data.builds = []
	c._show()


## Every modelled piece the camp can ask for, whole or not, is in the file of this tier and makes a sound mesh.
func _models() -> void:
	var d: GDScript = load("res://scripts/overworld_clan_pieces.gd")
	var names: Array = ["keep_tower_down", "keep_hanging", "standard_cloth", "standard_down", "clan_plate"]
	for i in range(1, 5):
		names.append("keep_tower_%d" % i)
		if i < 4:
			names.append("keep_tower_break_%d" % i)
	for p in d.OF:
		names.append(d.OF[p])
		if not p in ["tenshu", "vault", "standard"]:
			for s in ["_hurt", "_broken", "_down"]:
				names.append(d.OF[p] + s)
	for k in Clan.MASKS:
		names.append_array(["crest_" + k, "clan_mask_" + k])
	var bad: Array = []
	var triangles := 0
	for n: String in names:
		var m: ArrayMesh = d.mesh("piece_" + n + "_c02010")
		var box := m.get_aabb() if m.get_surface_count() == 1 else AABB()
		if box.size.y < 0.3 or box.size.length() > 16.0 or box.position.y < -3.0:
			bad.append(n)
		else:
			triangles += m.surface_get_array_index_len(0) / 3
	_say("models", bad.is_empty() and names.size() >= 45, "made=%d triangles=%d bad=%s" % [names.size(), triangles, bad])


## How many drawn parts of what is built stand between a camera at `eye` and `to`.
func _between(eye: Vector3, to: Vector3) -> int:
	var n := 0
	for g in ow.build._parts:
		for j in g[0].instance_count:
			var xf: Transform3D = g[0].get_instance_transform(j)
			if xf.basis.get_scale().length() > 0.02 and xf.origin.distance_to(to) < 16.0:
				var inv := xf.affine_inverse()
				if (g[0].mesh as Mesh).get_aabb().intersects_segment(inv * eye, inv * to):
					n += 1
	return n


## Real duels in and beside the camp: nothing built hides the foe, all of it is drawn again after, and the camera is not
## left in the fence. Then the wild things: none comes in or picks a fight inside.
func _fights(middle: Vector3, pole: Vector3) -> void:
	var rows: Array = []
	var good := true
	var was_bot: String = ow._bot
	ow._bot = "clanfight"
	for at_ in [[middle + Vector3(9.0, 0, 0), middle + Vector3(6.0, 0, 0)], [pole + Vector3(0.4, 0, 2.4), pole + Vector3(0, 0, -0.8)]]:
		bots._ar_put(at_[0])
		await bots._ar_ready(at_[0])
		await bots._ar_frame()
		var foe: Dictionary = bots._ar_foe(at_[1])
		var whole := _drawn_parts()
		ow.duels._start_duel(foe)
		var d = ow.duel
		var seen := 0
		var hid := 0
		var most := 0
		var from := Time.get_ticks_msec()
		while is_instance_valid(d) and ow.duel == d and (d.e_state == d.EState.INTRO or seen < 20) and Time.get_ticks_msec() - from < 40000:
			await bots._ar_frame()
			await bots._ar_frame()
			var cam: Camera3D = ow.get_viewport().get_camera_3d()
			if cam.global_position.distance_to(ow.build._eye) < 0.03:
				seen += 1
				var n := _between(cam.global_position, foe.node.global_position + Vector3(0, 1.4, 0))
				hid += 1 if n > 0 else 0
				most = maxi(most, whole - _drawn_parts())
		print("CLANSHOT fight")
		if OS.get_cmdline_user_args().has("--clan-shots"):
			await ow.get_tree().create_timer(4.0).timeout
		if is_instance_valid(d) and ow.duel == d:
			d.others.clear()
			d._finish()
		await bots._ar_wait_duel()
		await bots._qb_frames(4)
		var left := whole - _drawn_parts()
		var eye: Vector3 = ow.cam.global_position
		var after := _between(eye, ow.hero_pos + Vector3(0, 1.4, 0))
		good = good and seen > 5 and hid == 0 and after == 0
		rows.append([seen, hid, most, left, after])
		print("CLANSHOT after")
		if OS.get_cmdline_user_args().has("--clan-shots"):
			await ow.get_tree().create_timer(4.0).timeout
	_say("fight", good, "[looks, foe hidden, parts not drawn, not drawn after, in the way after]=%s" % [rows])
	ow._bot = was_bot


func _drawn_parts() -> int:
	var n := 0
	for g in ow.build._parts:
		for j in g[0].instance_count:
			n += 1 if g[0].get_instance_transform(j).basis.get_scale().length() > 0.02 else 0
	return n


func run() -> void:
	Engine.time_scale = 1.0
	_rules()
	_wall_rules()
	_power_rules()
	Run.data.builds = []
	Run.data.clan = {}
	var c = ow.clans()
	# How much of the land may be claimed, and the free square nearest the start.
	var free: Array = []
	var asked := 0
	for x in range(-11, 11):
		for z in range(-13, 10):
			asked += 1
			if c.site_why([x, z]) == "":
				free.append([x, z])
	free.sort_custom(func(a, b): return Vector2(a[0], a[1] - 1).length() < Vector2(b[0], b[1] - 1).length())
	_say("land", free.size() >= 40, "free=%d of %d nearest=%s" % [free.size(), asked, free.slice(0, 3)])
	var sq: Array = []
	var middle := Vector3.ZERO
	for q in free.slice(0, 12):
		middle = Vector3((q[0] + 0.5) * 20.0, 0, (q[1] + 0.5) * 20.0)
		bots._ar_put(middle, 0.0)
		await bots._ar_ready(middle)
		if c.site_why(q) == "":
			sq = q
			break
	if sq.is_empty():
		print("CLAN fail no site")
		ow.get_tree().quit()
		return
	# Town land is refused, and refusing leaves no clan behind.
	bots._ar_put(Vector3(4, 0, 30), 0.0)
	c.start("Low Moon", "fox", "pine")
	var town: String = c.plant()
	_say("refuse", town != "" and not c.has() and c.planting, "town='%s'" % town)
	var wild := {"type": "foe", "home": middle, "node": null}
	var was_wild: bool = c.keep(wild)
	var t0 := Time.get_ticks_msec()
	bots._ar_put(middle, 0.0)
	c.start("Low Moon", "fox", "pine")
	var lit: String = c.prompt()
	var no: String = c.plant()
	var st: Dictionary = Run.data.clan
	_say("found", lit == "PLANT BANNER" and no == "" and c.has() and not c.planting and st.claims == [sq] and ow.build.camp.size() == 22, "why='%s' square=%s gate=%d vault=%s ms=%d" % [no, sq, st.get("gate", -1), st.vault.at, Time.get_ticks_msec() - t0])
	_say("wild", was_wild and not c.keep(wild) and c.keep({"type": "foe", "home": middle + Vector3(40, 0, 0), "node": null}))
	# The gate looks north (yaw 0): the fence stops a walk east, and the gate lets one out.
	var x0: float = sq[0] * 20.0
	var z0: float = sq[1] * 20.0
	var shut := 0
	var pieces: Array = ow.build.camp
	for p in pieces:
		var at: Vector2 = ow.build.centre(p)
		if p[0] == "pale" and ow.terrain._blocked(Vector3(at.x, 0, at.y)):
			shut += 1
	var open: bool = not ow.terrain._blocked(Vector3(x0 + 10.0, 0, z0))
	await _walk(Vector3(x0 + 10.0, 0, z0 + 2.5), Vector3(0, 0, -1), 1.0)
	var out_z: float = ow.hero_pos.z
	_say("camp", shut == 19 and open and out_z < z0 - 1.0, "fence=%d gate_open=%s out_to=%.1f line=%.0f" % [shut, open, out_z, z0])
	# The vault, by its prompt; then goods in and out.
	var ve: Dictionary = c.ents[1] if c.ents[1].type == "clan_vault" else c.ents[0]
	var by: Vector3 = ow.mover.free_near(ve.pos + Vector3(0, 0, 1.9))
	bots._ar_put(by, 0.0)
	await bots._ar_ready(by)
	bots._ar_surr = true  # the bot holds this check off while it drives
	ow.interaction._check_surroundings(0.0)
	bots._ar_surr = false
	var near: String = ow.near.get("type", "")
	Run.data.mats = {"oak_log": 250, "hide": 7}
	var a: String = c.move("hide", 5, true)
	var b: String = c.move("oak_log", 1 << 30, true)
	var full: String = c.move("oak_log", 1, true)
	var kept := [Run.mat("oak_log"), Run.mat("hide"), Clan.stored(st)]
	var d: String = c.move("hide", 2, false)
	_say("vault", near == "clan_vault" and a == "" and b == "" and full != "" and kept == [55, 2, 200] and d == "" and Run.mat("hide") == 4, "near=%s at=%s vault=%s aloft=%s kept=%s full='%s'" % [near, by, ve.pos, ow.mover.aloft(), kept, full])
	# The save: through JSON and back, the same clan and the same fence; a broken one is no clan and no error.
	var before := JSON.stringify(Run.data.clan)
	Run.data.clan = JSON.parse_string(before)
	c.load_saved()
	var same := JSON.stringify(Run.data.clan) == before
	var broken: Dictionary = Clan.clean({"v": 1, "name": "x"})
	_models()
	_say("save", same and broken.is_empty() and ow.build.camp == pieces and "\"clan\"" in JSON.stringify(Run.data), "bytes=%d" % before.length())
	await _walls(c, x0, z0)
	_keep(c)
	await _plans(c, sq)
	_harm(c, sq)
	_watch(c, sq)
	st = Run.data.clan
	st.vault.items = {"oak_log": 200, "hide": 3}
	pieces = ow.build.camp
	await _fights(middle, c.ents.filter(func(e): return e.type == "clan_banner")[0].pos)
	# The player cannot take the camp apart, nor build over its fence.
	for m in ["oak_log"]:
		Run.data.mats[m] = 60
	var over: String = ow.build.why_not(["fence", sq[0] * 5, sq[1] * 5, 0])
	_say("own", ow.build.take(0) != "" and over == "Something is built there", "over='%s'" % over)
	var logs := Run.mat("oak_log")
	var left: String = c.leave()
	_say("leave", left == "" and not c.has() and c.ents.is_empty() and ow.build.camp.is_empty() and Run.mat("oak_log") == logs + 200 and not ow.terrain._blocked(Vector3(x0 + 2.0, 0, z0)), "logs=%d" % Run.mat("oak_log"))
	print("CLAN done")

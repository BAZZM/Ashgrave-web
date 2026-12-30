extends RefCounted

## A raid on a clan's camp: the rules alone, on war_sim.gd's tick, with no nodes, so a server could run it. raid.gd shows
## it on the land. Raiders gather out of sight, push a cannon to within range, shoot a stretch of the wall down, empty
## the vault through the gap and take the banner; there is no cap on what goes (the owner's pick, 22 Dec). A defender
## stops it by downing them or by spiking the cannon before the wall is down, for nothing else opens a wall.
##
## The fighting is war_sim.gd's: every raider is a player of its own there (clan "raid"), the defenders are clan "home".
## Walls, vault and land are the clan's own state (clan.gd), changed only through Clan.hit and Clan.act. Numbers:
## war_rules.gd RAID. Lengths are centimetres.
##
## step() returns war_sim.gd's events and the raid's own, all {"t", "e", ...}: raid_begun {from, n}, raid_gun_set,
## raid_fired {x0, z0, x, z}, raid_wall {key, health, down}, raid_vault (the first hand in it), raid_robbed {p, goods},
## raid_banner (a hand on it), raid_fallen, raid_spike {p, on}, raid_spiked {p}, raid_down {p, x, z, goods}, raid_won
## {goods, to: vault | bag}, raid_power {power, exposed} (a defender was downed), raid_stake (a hand on a stake),
## raid_seized {square}, raid_leaving, raid_gone {p}, raid_over.

const Sim := preload("res://scripts/war_sim.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Clan := preload("res://scripts/clan.gd")
const R := Rules.RAID
const CELL := 200  # the path grid's: on even metres, so a wall's line runs through cells and a gap is one
const SPAN := 42  # cells from the camp's middle to the grid's edge
const HOME := "home"
const NONE := Vector2i(1 << 29, 1 << 29)

var sim: RefCounted
var clan: Dictionary
## march, siege, storm, leave, over.
var phase := "march"
var crew := {}
## {x, z, by (who pushes and loads it), load (ticks left), on (false once spiked), balls: [[lands]]}
var gun := {}
## The stretch of wall they mean to bring down, where they came from, and where the cannon goes.
var key := ""
var from := Vector2i.ZERO
var spot := Vector2i.ZERO
## {"what": "spike", "banner" or "stake", "left", "hp"} (a stake also has "x", "z" and "sq", its square) for whoever is busy with their hands.
var works := {}
## What downed raiders dropped: [{x, z, goods}].
var piles: Array = []
## The report: see raid.gd for how it reads.
var rep := {}

## Called just before the claim ends, while the clan's state still says what stood on it.
var before_fall := Callable()
## A first visit (feud.gd): they leave the banner alone, and go once no more than this is left in the vault. -1: they take it all.
var leaves := -1
## The raiders' band, a clan of its own (Clan.band), or {} when nobody takes land; and which member each defender is.
var rival := {}
var who := {}
## The clan's own hired guards (hired.gd), or null.
var hired: RefCounted

## Whether the tick is this raid's own.
var own := true
var _tag := "r"
var _t0 := 0  # the tick the raid began on
var _land: Callable
var _redraw: Callable
var _ring: Array = []
var _grid := AStarGrid2D.new()
var _rng := RandomNumberGenerator.new()
var _mid := Vector2i.ZERO
var _out: Array = []
var _robbers := {}
var _beats := {}
## What is built in the land, for the watchtowers: func() -> Array of pieces.
var buildings := Callable()


## state: the clan's (changed in place). land(x, z) is true where nobody can stand, walls and buildings included; redraw()
## is called after a wall was hit, before land is asked again.
func _init(state: Dictionary, world: Dictionary, land: Callable, redraw: Callable, n: int, seed_: int, now: int) -> void:
	clan = state
	_land = land
	_redraw = redraw
	_rng.seed = seed_
	_mid = Vector2i(((Vector2(clan.claims[0][0], clan.claims[0][1]) + Vector2(0.5, 0.5)) * Clan.SQUARE * 100.0).round())
	own = not world.has("sim")
	if own:
		sim = Sim.new()
		sim.setup(world.merged({"seed": seed_, "nodes": []}, true))
		sim.blocked = land
		sim.shut = _shut
		sim.between = _between
	else:
		sim = world.sim  # one tick shared by many (war_realm.gd), who steps it
		_tag = world.tag
	_walls()
	_chart()
	gun = {"x": 0, "z": 0, "by": "", "load": int(R.load), "on": false, "balls": []}
	_begin(n, now)


## Whose wall it is: the side its gate lets through (camp_sim.gd turns it round).
func _side() -> String:
	return HOME


## The clan name its bots fight under.
func _theirs() -> String:
	return "raid"


func _begin(n: int, now: int) -> void:
	_plan()
	_muster(n, now)
	gun = {"x": from.x, "z": from.y, "by": "", "load": int(R.load), "on": true, "balls": []}
	if _gap() != "":
		phase = "storm"
	_say("raid_begun", {"from": rep.from, "n": crew.size()})


## The raiders (or guards) themselves, n of them round `from`.
func _muster(n: int, now: int) -> void:
	rep = {"began": now, "from": _side_name(), "raiders": 0, "downed": 0, "falls": 0, "shots": 0, "broke": [], "lost": {}, "back": {}, "banner": false, "land": 0,
		"spiked": false, "seen": [], "secs": 0}
	var kits: Array = R.kits
	for i in mini(n, kits.size()):
		var kit: Dictionary = kits[i]
		var id := _tag + str(i)
		var at := _free_near(from + Vector2i((i % 3 - 1) * 200, (i / 3) * 200))
		var come := {"c": "join", "p": id, "name": R.names[i % R.names.size()], "x": at.x, "z": at.y, "w": kit.w, "r": kit.get("r", "")}
		if own:
			sim.apply(come)
		else:
			sim._run(come, [])
		var bot: RefCounted = (load("res://scripts/war_bot.gd") as GDScript).new(sim, id, {})
		bot.skill = int(R.skill)
		bot.beat = R.beat
		bot.beats = _beats
		bot.way = _way
		crew[id] = {"bot": bot, "bow": kit.has("r"), "i": i, "wear": kit.wear, "w": kit.w, "goods": {}, "path": [], "goal": NONE, "re": 0, "sent": NONE, "last": NONE,
			"still": 0, "stuck": 0}
	rep.raiders = crew.size()
	if own:
		sim.step()
	for id in crew:
		_ready(id, _theirs(), int(R.pace))


## Put a defender into the raid.
func join(id: String, called: String, at: Vector2i, weapon: String, bow: String) -> void:
	sim.apply({"c": "join", "p": id, "name": called, "x": at.x, "z": at.y, "w": weapon, "r": bow})
	sim.step()
	_ready(id, HOME, Sim.SPEED)
	sim.players[id].quiver = int(Rules.SHOT.most)
	# Against the game's own raiders and guards the hero has more health than they do (`hero_hp`); between players it stays even.
	sim.players[id].full = int(R.hero_hp)
	sim.players[id].hp = int(R.hero_hp)


## A raid takes nobody's own garlic: what is at stake is the vault.
func _ready(id: String, side: String, pace: int) -> void:
	sim.players[id].clan = side
	sim.players[id].garlic = 0
	sim.players[id].pace = pace


func step() -> Array:
	if phase == "over":
		return []
	for id: String in crew.keys():
		_think(id)
	if hired != null:
		hired.think(self)
	_gun_tick()
	_works_tick()
	_piles_tick()
	_watch_tick()
	for e: Dictionary in sim.step():
		_out.append(e)
		if e.e == "downed":
			_downed(e)
	if sim.tick > int(R.longest):
		for id: String in crew.keys():
			_gone(id)
	if crew.is_empty():
		_over()
	var out := _out
	_out = []
	return out


## The clan's watchtowers shoot at the raiders, for an arrow of the vault's each time. The shared war's are war_realm.gd's.
var _watch_next := {}


func _watch_tick() -> void:
	if not own or clan.is_empty() or _side() != HOME or sim.tick % 5 != 0:
		return
	for w: Dictionary in Clan.watches(clan, buildings.call() if buildings.is_valid() else clan.get("built", [])):
		if sim.tick >= int(_watch_next.get(w.key, 0)) and int(clan.vault.items.get(Clan.WATCH.arrow, 0)) > 0 \
				and sim.watch_loose("", Vector2i(w.at[0], w.at[1]) * 100, crew.keys(), Clan.WATCH, _out):
			Clan.act(clan, {"do": "loose"}, 0)
			_watch_next[w.key] = sim.tick + roundi(Clan.WATCH.every / Sim.TICK)


## Everybody there is a figure for besides the hero.
func folk() -> Dictionary:
	return crew if hired == null else crew.merged(hired.crew)


func _say(e: String, more := {}) -> void:
	_out.append({"t": sim.tick, "e": e}.merged(more))


# ---------------------------------------------------------------- what a defender can do besides fight

func can_spike(id: String) -> bool:
	return gun.on and phase in ["march", "siege"] and sim.players.has(id) and sim.players[id].act == "" and _far(id, _gun_at()) <= int(R.spike_reach) and int(sim.players[id].get("up", 0)) < 100


func spike(id: String) -> void:
	if can_spike(id) and not works.has(id):
		works[id] = {"what": "spike", "left": int(R.spike), "hp": int(sim.players[id].hp)}
		_say("raid_spike", {"p": id, "on": true})


# ---------------------------------------------------------------- one raider

func _think(id: String) -> void:
	var c: Dictionary = crew[id]
	if not sim.players.has(id):
		return
	var p: Dictionary = sim.players[id]
	var here := Vector2i(p.x, p.z)
	c.bot.prey = _foe(id, c, p)
	if c.bot._fight(p, here):
		c.sent = NONE
		c.fighting = true
		return
	if c.get("fighting", false):
		c.fighting = false
		sim.apply({"c": "stop", "p": id})
	if p.act != "":
		return
	p.pace = int(R.pace)
	if sim.tick - _t0 < int(R.gather):
		return
	if _stake(id, c, p):
		return
	match phase:
		"march", "siege":
			if gun.by == "" or not crew.has(gun.by):
				gun.by = _gunner()
			if gun.by == id:
				if _far(id, _gun_at()) > 200:
					_go(id, c, p, _gun_at(), 180)
				elif phase == "march":
					p.pace = int(R.gun_speed)
					if _go(id, c, p, spot, 120):
						phase = "siege"
						_say("raid_gun_set")
					gun.x = p.x
					gun.z = p.z
			else:
				# Round the cannon, on the camp's side of it.
				var to_camp := Vector2(_mid - _gun_at()).normalized()
				var a := (float(c.i) - 1.5) * 0.8
				_go(id, c, p, _gun_at() + Vector2i((to_camp.rotated(a) * (380.0 + 60.0 * (int(c.i) % 2))).round()), 160)
		"storm":
			_storm(id, c, p)
		"leave":
			if _go(id, c, p, from, 400) or c.stuck > 6:
				_gone(id)


## One who does not push the cannon goes for the clan's outer land while it is short of power. True while at it.
func _stake(id: String, c: Dictionary, p: Dictionary) -> bool:
	if works.has(id):
		return works[id].what == "stake"
	if leaves >= 0 or rival.is_empty() or clan.is_empty() or phase == "leave" or id == gun.by or gun.by == "" or not Clan.exposed(clan):
		return false
	for o: String in crew:
		if o != id and crew[o].get("stake", false):
			return false
	var q: Array = []
	for o: Array in Clan.outer(clan):
		if Clan.overclaim(rival, clan, o, 0, true) == "":
			q = o
			break
	c.stake = not q.is_empty() and c.stuck <= 6
	if not c.stake:
		return false
	var to := _free_near(Vector2i(((Vector2(q[0], q[1]) + Vector2(0.5, 0.5)) * Clan.SQUARE * 100.0).round()))
	if _go(id, c, p, to, 200):
		works[id] = {"what": "stake", "left": int(R.stake), "hp": int(p.hp), "x": int(p.x), "z": int(p.z), "sq": q}
		_say("raid_stake", {"p": id})
	return true


func _storm(id: String, c: Dictionary, p: Dictionary) -> void:
	if clan.is_empty():
		_leave()
		return
	if leaves >= 0 and Clan.stored(clan) <= leaves:
		_leave()
		return
	if Clan.stored(clan) > 0 and Clan.keep_stands(clan):
		_besiege()  # nobody robs a vault under a standing keep
		return
	if Clan.stored(clan) > 0:
		var v := Vector2i(int(clan.vault.at[0]) * 100, int(clan.vault.at[1]) * 100)
		if not _go(id, c, p, v, 270):
			return
		if sim.tick % int(R.rob_every) != int(c.i) % int(R.rob_every):
			return
		var most := ""
		for m in clan.vault.items:
			if most == "" or int(clan.vault.items[m]) > int(clan.vault.items[most]):
				most = m
		var goods := {most: mini(int(R.rob), int(clan.vault.items[most]))}
		if Clan.act(clan, {"do": "rob", "by": id, "by_name": p.name, "goods": goods}, int(rep.began) + (sim.tick - _t0) / 10) == "":
			if _robbers.is_empty():
				_say("raid_vault")
			_robbers[id] = true
			_add(c.goods, goods)
			_say("raid_robbed", {"p": id, "goods": goods})
		return
	# The vault is bare: one takes the banner down and the rest stand round.
	var busy := ""
	for w in works:
		if works[w].what == "banner":
			busy = w
	if busy != "" and busy != id:
		var out := Vector2(_mid - from).normalized().rotated(float(c.i) * 1.3) * 320.0
		_go(id, c, p, _mid + Vector2i(out.round()), 160)
	elif _go(id, c, p, _mid, 270) and busy == "":
		works[id] = {"what": "banner", "left": int(R.banner), "hp": int(p.hp)}
		_say("raid_banner", {"p": id})


## The cannon turns on the keep, through the gap. Without a cannon there is nothing more to be had.
func _besiege() -> void:
	if not gun.on:
		_leave()
		return
	key = Clan.KEEP
	gun.load = int(R.load)
	phase = "siege" if Vector2(spot - _gun_at()).length() < 300.0 else "march"


## Who this raider goes for now: the nearest defender it can get at, unless enough of them are at that one already, or
## there is work that matters more.
func _enemy(o: Dictionary) -> bool:
	return o.clan == HOME


func _foe(id: String, c: Dictionary, p: Dictionary) -> String:
	var best := ""
	var near := int(R.see) + 1
	for q: String in sim.players:
		var o: Dictionary = sim.players[q]
		if not _enemy(o) or sim.safe_now(o):
			continue
		var d: int = sim._dist(p, o)
		if d >= near or (not c.bow and int(o.get("up", 0)) > int(Rules.FIGHT.up)) or _between(p, o):
			continue
		if c.bow and int(p.quiver) <= 0 and int(o.get("up", 0)) > int(Rules.FIGHT.up):
			continue
		if d > 350:
			if id == gun.by and phase in ["march", "siege"] and not (works.has(q) and works[q].what == "spike"):
				continue
			if phase == "leave" or (phase == "storm" and c.i % 2 == 1):
				continue  # on the way out, or with a hand in the vault
			if phase in ["march", "siege"] and Vector2(o.x - gun.x, o.z - gun.z).length() > float(R.leash):
				continue
			if not c.bow:
				var others := 0
				for r: String in crew:
					if r != id and crew[r].bot.prey == q and not crew[r].bow:
						others += 1
				if others >= int(R.at_once):
					continue
		best = q
		near = d
	return best


## The first who is not an archer pushes the cannon; the archer only when nobody else is left.
func _gunner() -> String:
	for id: String in crew:
		if not crew[id].bow:
			return id
	return crew.keys()[0] if not crew.is_empty() else ""


func _leave() -> void:
	if phase != "leave":
		phase = "leave"
		works = {}
		_say("raid_leaving")


## Off the land, with what they carry.
func _gone(id: String) -> void:
	_add(rep.lost, crew[id].goods)
	if not rival.is_empty():
		Clan.act(rival, {"do": "won", "goods": crew[id].goods}, 0)  # it is in their vault now, to be fetched back
	_say("raid_gone", {"p": id})
	_drop(id)


func _drop(id: String) -> void:
	crew.erase(id)
	works.erase(id)
	if sim.players.has(id):
		sim.players[id].clan = ""  # war_sim.gd's own clans know nothing of the raid's two sides
	sim.apply({"c": "leave", "p": id})


func _downed(e: Dictionary) -> void:
	works.erase(e.p)
	if sim.players.has(e.by):
		sim.players[e.by].kills = []  # War's Wanted mark is not for a raid
	if hired != null and hired.took(self, e):
		return
	if not crew.has(e.p):
		rep.falls += 1
		if not clan.is_empty() and who.has(e.p):
			Clan.act(clan, {"do": "died", "by": who[e.p]}, 0)
			_say("raid_power", {"power": Clan.power(clan), "exposed": Clan.exposed(clan)})
		return
	if not rival.is_empty():
		Clan.act(rival, {"do": "died", "by": "band"}, 0)
	var goods: Dictionary = crew[e.p].goods
	if not goods.is_empty():
		piles.append({"x": int(e.x), "z": int(e.z), "goods": goods})
	rep.downed += 1
	_say("raid_down", {"p": e.p, "x": e.x, "z": e.z, "goods": goods})
	_drop(e.p)


func _over() -> void:
	for pl: Dictionary in piles:
		_won(pl.goods)
	piles = []
	phase = "over"
	rep.secs = sim.tick / 10
	_say("raid_over")


# ---------------------------------------------------------------- a bowman on the wall (camp_sim.gd's guards, hired.gd's)

## The bowman's post: {at, up} on the fighting step of the stretch beside the gate, on the side away from the stairs, or {}
## when there is none (switched off, a fence, or that stretch broken too low to carry its step).
func _post() -> Dictionary:
	var P: Dictionary = Rules.CAMP.post
	if not P.on or _ring.is_empty():
		return {}
	var gate: Dictionary = _ring[0]
	var along: Vector2i = gate.b - gate.a
	var want: Vector2i = (gate.a + gate.b) / 2 + along
	for w: Dictionary in _ring:
		if (w.a + w.b) / 2 != want:
			continue
		if int(w.top) < int(P.least) or int(w.health) * 100 < int(Clan.TIERS[w.tier].health) * int(P.whole):
			return {}
		var inn := Vector2i(0, signi(_mid.y - want.y)) if along.x != 0 else Vector2i(signi(_mid.x - want.x), 0)
		return {"at": want + inn * int(P["in"]), "up": int(w.top) - int(P.under)}
	return {}


## The bowman keeps the post while there are arrows: walks to it, stands on the step and shoots whoever their side is after.
## False when it is not theirs to keep now: somebody has come up to them, and the sword comes out.
func _hold(id: String, c: Dictionary, p: Dictionary, post: Dictionary) -> bool:
	var d := Vector2(p.x, p.z).distance_to(Vector2(post.at))
	var prey: String = c.bot.prey
	var o: Dictionary = sim.players.get(prey, {})
	if not o.is_empty() and d <= float(Rules.CAMP.post.hold) and sim._dist(p, o) < 320 and absi(int(o.get("up", 0)) - int(post.up)) <= int(Rules.FIGHT.up):
		return false
	if p.act != "":
		return true
	if d > 45.0:
		p.pace = int(R.pace)
		if d <= 260.0:
			sim.apply({"c": "goto", "p": id, "x": post.at.x, "z": post.at.y})
		else:
			_go(id, c, p, post.at, 200)
		return true
	if p.going:
		sim.apply({"c": "stop", "p": id})
	if not o.is_empty() and sim.can_act(p) and sim.tick >= int(c.get("shot", 0)) and sim._dist(p, o) < int(Rules.SHOT.range) - 100:
		sim.apply({"c": "shoot", "p": id, "at": prey})
		c.shot = sim.tick + 14 + _rng.randi() % 10
	return true


# ---------------------------------------------------------------- the cannon, busy hands and dropped goods

func _gun_at() -> Vector2i:
	return Vector2i(gun.x, gun.z)


func _gun_tick() -> void:
	for lands: int in gun.balls.duplicate():
		if sim.tick >= lands:
			gun.balls.erase(lands)
			_strike()
	if phase != "siege" or not gun.on or not crew.has(gun.by) or crew[gun.by].get("fighting", false) or _far(gun.by, _gun_at()) > 260:
		return
	gun.load -= 1
	if gun.load <= 0:
		gun.load = int(R.load)
		gun.balls.append(sim.tick + int(R.fly))
		rep.shots += 1
		var m := _mid_of(key)
		_say("raid_fired", {"x0": gun.x, "z0": gun.z, "x": m.x, "z": m.y})


## A shot lands on the stretch they aim at. The one place a wall is hurt.
func _strike() -> void:
	if clan.is_empty() or phase != "siege":
		return
	if key == Clan.KEEP:
		var stands := Clan.keep_stands(clan)
		var held := Clan.hit_built(clan, Clan.KEEP, "tenshu", int(R.shot[1])) if stands else 0
		_redraw.call()
		_say("raid_wall", {"key": key, "health": held, "down": held <= 0})
		if held <= 0:
			if stands:
				rep.broke.append("keep")
			phase = "storm"
		return
	var tier: int = Clan.wall(clan, key)[0]
	Clan.hit(clan, key, int(R.shot[tier]))
	var left: int = Clan.wall(clan, key)[1]
	_redraw.call()
	_walls()
	_say("raid_wall", {"key": key, "health": left, "down": left <= 0})
	if left <= 0:
		rep.broke.append(String(Clan.TIERS[tier].name))
		_chart_ring()
		phase = "storm"


func _works_tick() -> void:
	for id: String in works.keys():
		if not works.has(id):
			continue  # ended by what another hand just did
		var w: Dictionary = works[id]
		var p: Dictionary = sim.players.get(id, {})
		var at := _gun_at() if w.what == "spike" else Vector2i(w.x, w.z) if w.what == "stake" else _mid
		if p.is_empty() or p.act != "" or int(p.hp) < int(w.hp) or _far(id, at) > 300 or (w.what != "spike" and (clan.is_empty() or crew[id].get("fighting", false))):
			works.erase(id)
			if w.what == "spike":
				_say("raid_spike", {"p": id, "on": false})
			continue
		w.left -= 1
		if w.left > 0:
			continue
		works.erase(id)
		if w.what == "spike":
			gun.on = false
			rep.spiked = true
			_say("raid_spiked", {"p": id})
			_leave()
		elif w.what == "stake":
			crew[id].stake = false
			if Clan.overclaim(rival, clan, w.sq, int(rep.began) + (sim.tick - _t0) / 10) == "":
				rep.land += 1
				_say("raid_seized", {"square": w.sq})
		else:
			_take_banner(id)
			return


func _take_banner(_id: String) -> void:
	if before_fall.is_valid():
		before_fall.call()
	Clan.act(clan, {"do": "fall"}, 0)
	rep.banner = true
	_redraw.call()
	_walls()
	_chart_ring()
	_say("raid_fallen")
	_leave()


func _piles_tick() -> void:
	for pl: Dictionary in piles.duplicate():
		for id: String in sim.players:
			var p: Dictionary = sim.players[id]
			if p.clan == HOME and sim._dist(p, pl) <= 220:
				piles.erase(pl)
				_won(pl.goods)
				break


func _won(goods: Dictionary) -> void:
	_add(rep.back, goods)
	if not clan.is_empty():
		Clan.act(clan, {"do": "won", "goods": goods}, 0)
	_say("raid_won", {"goods": goods, "to": "bag" if clan.is_empty() else "vault"})


static func _add(to: Dictionary, goods: Dictionary) -> void:
	for m in goods:
		to[m] = int(to.get(m, 0)) + int(goods[m])


# ---------------------------------------------------------------- the ring

func _walls() -> void:
	_ring = []
	if clan.is_empty():
		return
	var ks: Array = Clan.edge(clan)
	for i in ks.size():
		var at: PackedStringArray = (ks[i] as String).split(",")
		var a := Vector2i(int(at[0]), int(at[1])) * 400
		var w: Array = Clan.wall(clan, ks[i])
		_ring.append({"k": ks[i], "a": a, "b": a + (Vector2i(400, 0) if int(at[2]) == 0 else Vector2i(0, 400)), "gate": i == 0, "stands": int(w[1]) > 0, "health": int(w[1]), "tier": int(w[0]),
			"top": R.top[w[0]]})


## A stretch that is down already, or "".
func _gap() -> String:
	for w: Dictionary in _ring:
		if not w.stands:
			return w.k
	return ""


func _mid_of(k: String) -> Vector2i:
	for w: Dictionary in _ring:
		if w.k == k:
			return (w.a + w.b) / 2
	if k == Clan.KEEP and not clan.is_empty():
		return Vector2i(int(clan.vault.at[0]) * 100, int(clan.vault.at[1]) * 100)
	return _mid


## Standing walls stop everyone, and a standing gate stops whoever is not of the clan.
func _shut(x: int, z: int, side: String) -> bool:
	for w: Dictionary in _ring:
		if w.stands and not (w.gate and side == _side()) and x >= w.a.x - 20 and x <= w.b.x + 20 and z >= w.a.y - 20 and z <= w.b.y + 20:
			return true
	return false


func _between(p: Dictionary, q: Dictionary) -> bool:
	var a := Vector2(p.x, p.z)
	var b := Vector2(q.x, q.z)
	var up := maxi(int(p.get("up", 0)), int(q.get("up", 0)))
	for w: Dictionary in _ring:
		# From the fighting step, a metre under the wall's top, one sees and is seen over it.
		if w.stands and up < int(w.top) - 110 and Geometry2D.segment_intersects_segment(a, b, Vector2(w.a), Vector2(w.b)) != null:
			return true
	return false


# ---------------------------------------------------------------- finding the way

func _chart() -> void:
	var o := Vector2i(_mid.x / CELL, _mid.y / CELL)
	_grid.region = Rect2i(o.x - SPAN, o.y - SPAN, SPAN * 2 + 1, SPAN * 2 + 1)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in range(_grid.region.position.x, _grid.region.end.x):
		for z in range(_grid.region.position.y, _grid.region.end.y):
			_grid.set_point_solid(Vector2i(x, z), _solid(x, z))


func _solid(x: int, z: int) -> bool:
	return _shut(x * CELL, z * CELL, _theirs()) or bool(_land.call(x * CELL, z * CELL))


## The ring again, after a wall came down.
func _chart_ring() -> void:
	var o := Vector2i(_mid.x / CELL, _mid.y / CELL)
	for x in range(o.x - 7, o.x + 8):
		for z in range(o.y - 7, o.y + 8):
			_grid.set_point_solid(Vector2i(x, z), _solid(x, z))
	for id in crew:
		crew[id].re = 0


func _cell(p: Vector2i) -> Vector2i:
	return Vector2i((Vector2(p) / CELL).round()).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)


## The free cell nearest a spot (its middle, in centimetres), or the spot.
func _free_near(p: Vector2i) -> Vector2i:
	var c := _free_cell(p)
	return p if c == NONE else c * CELL


func _free_cell(p: Vector2i) -> Vector2i:
	var c := _cell(p)
	for r in 5:
		var best := NONE
		var near := INF
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var q := c + Vector2i(x, z)
				if maxi(absi(x), absi(z)) == r and _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
					var d := Vector2(q * CELL).distance_to(Vector2(p))
					if d < near:
						near = d
						best = q
		if best != NONE:
			return best
	return NONE


## The points to walk through (centimetres), the last one the free spot nearest `to`. Empty when there is no way.
func _way(a: Vector2i, to: Vector2i) -> Array:
	if Vector2(a).distance_to(Vector2(to)) < 600.0 and _clear(a, to):
		return [to]
	var s := _free_cell(a)
	var g := _free_cell(to)
	if s == NONE or g == NONE:
		return []
	var out: Array = []
	for c in _grid.get_id_path(s, g):
		out.append(c * CELL)
	# Straight on past the corners nobody needs to turn at.
	var ahead := 0
	for i in mini(out.size(), 7):
		if _clear(a, out[i]):
			ahead = i
	return out.slice(ahead)


func _clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(ceili(Vector2(a).distance_to(Vector2(b)) / 40.0), 1)
	for i in range(1, n + 1):
		var q := Vector2i(Vector2(a).lerp(Vector2(b), float(i) / n).round())
		if _shut(q.x, q.y, _theirs()) or bool(_land.call(q.x, q.y)):
			return false
	return true


func _far(id: String, to: Vector2i) -> int:
	return roundi(Vector2(sim.players[id].x - to.x, sim.players[id].z - to.y).length())


## Walk to within `near` of a spot; true when there.
func _go(id: String, c: Dictionary, p: Dictionary, to: Vector2i, near: int) -> bool:
	var here := Vector2i(p.x, p.z)
	if Vector2(here).distance_to(Vector2(to)) <= near:
		if p.going:
			sim.apply({"c": "stop", "p": id})
		c.path = []
		c.sent = NONE
		c.stuck = 0
		return true
	c.still = c.still + 1 if here == c.last and p.going else 0
	c.last = here
	if c.still > 5:
		# Caught on something the grid is too coarse to see: a step to one side, and the way asked again.
		c.still = 0
		c.stuck += 1
		c.path = []
		c.goal = NONE
		c.re = sim.tick + 6
		var side := here + Vector2i((Vector2.from_angle(_rng.randf() * TAU) * 220.0).round())
		sim.apply({"c": "goto", "p": id, "x": side.x, "z": side.y})
		return false
	if sim.tick < int(c.re) and (c.goal == NONE or Vector2(c.goal).distance_to(Vector2(to)) < 150.0):
		pass
	else:
		c.path = _way(here, to)
		c.goal = to
		c.re = sim.tick + 12 + _rng.randi() % 6
		c.sent = NONE
	while c.path.size() > 1 and Vector2(here).distance_to(Vector2(c.path[0])) <= 90.0:
		c.path.pop_front()
	if c.path.is_empty():
		return false
	if c.sent != c.path[0] or not p.going:
		if c.path.size() == 1 and Vector2(here).distance_to(Vector2(c.path[0])) <= 60.0:
			return Vector2(here).distance_to(Vector2(to)) <= near + 160.0
		c.sent = c.path[0]
		sim.apply({"c": "goto", "p": id, "x": c.path[0].x, "z": c.path[0].y})
	return false


# ---------------------------------------------------------------- where they come from

const SIDES := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]


## Choose the side to come from: the weakest stretch they can bring the cannon to, then the longest way to come.
func _plan() -> void:
	var best := [INF, 0.0, 0.0]
	var gap := _gap()
	for i in 16:
		var dir := Vector2.from_angle(TAU * i / 16.0)
		var side := 0
		for s in 4:
			if SIDES[s].dot(dir) > SIDES[side].dot(dir):
				side = s
		var far := int(R.from)
		while far >= int(R.from_least):
			var at := _mid + Vector2i((dir * (1000.0 + far)).round())
			var c := _cell(at)
			if Vector2(c * CELL).distance_to(Vector2(at)) < CELL and not _grid.is_point_solid(c):
				var k := gap if gap != "" else _weakest(side)
				var gun_to := _free_near(_mid_of(k) + Vector2i((SIDES[side] * float(R.gun_at)).round()))
				var goal := _cell(gun_to if gap == "" else _mid)
				var way := _grid.get_id_path(c, goal) if not _grid.is_point_solid(goal) else []
				if not way.is_empty():
					var score := [float(Clan.wall(clan, k)[1]), -float(far) + 400.0 * maxf(way.size() * 2.0 - far / 100.0, 0.0) / 10.0, _rng.randf()]
					if score < best:
						best = score
						key = k
						from = c * CELL
						spot = gun_to
					break
			far -= 400
	if key == "":
		# Shut in all round: they come anyway, from the gate's side.
		key = Clan.edge(clan)[0]
		from = _free_near(_mid + Vector2i((SIDES[int(clan.gate)] * 3500.0).round()))
		spot = _free_near(_mid_of(key) + Vector2i((SIDES[int(clan.gate)] * 1200.0).round()))


## The stretch of one side with the least health left, the ones in the middle first.
func _weakest(side: int) -> String:
	var line: Vector2 = Vector2(_mid) + SIDES[side] * 1000.0
	var best := ""
	var least := INF
	for w: Dictionary in _ring:
		var m := Vector2(w.a + w.b) * 0.5
		if absf((m - line).dot(SIDES[side])) > 50.0 or (w.a.x == w.b.x) != (absf(SIDES[side].x) > 0.5):
			continue
		var s: float = w.health + m.distance_to(line) * 0.01
		if s < least:
			least = s
			best = w.k
	return best


func _side_name() -> String:
	var d := Vector2(from - _mid)
	var ns := "north" if d.y < 0.0 else "south"
	var ew := "east" if d.x > 0.0 else "west"
	if absf(d.x) > absf(d.y) * 2.4:
		return ew
	return ns if absf(d.y) > absf(d.x) * 2.4 else ns + "-" + ew

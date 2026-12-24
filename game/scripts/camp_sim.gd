extends "res://scripts/raid_sim.gd"

## A visit to a rival clan's camp, the other way round from raid_sim.gd: here `clan` is the rival's state, the crew are its
## guards, and the hero (side HOME) is the stranger at the wall. The rules alone, on the same tick. raid.gd shows it.
## The guards walk their rounds (quiet) until they see somebody or the wall is hit, then all go for them (alarm), but no
## further from the camp than `leash`. What the hero takes from the vault is carried, not owned: it goes back when they
## are downed and is theirs once they are `away` from the camp. ward.gd keeps the hero out while the wall stands; their
## own cannon (camp_gun.gd) opens it. Numbers: war_rules.gd CAMP.
##
## Events besides raid_sim.gd's raid_wall and raid_down: camp_seen, camp_quiet, camp_took {goods}, camp_lost {goods} (dropped by the
## hero), camp_away {goods}, camp_fallen.

const C := Rules.CAMP

## What the hero has on them from the vault.
var carry := {}
var _calm := 0


func _side() -> String:
	return "raid"


## Whether the guards are to keep this one out.
func _stranger(o: Dictionary) -> bool:
	return o.clan == HOME


func _begin(n: int, now: int) -> void:
	phase = "quiet"
	from = _mid
	_muster(n, now)


## Where guard i stands and walks: two at the gate, inside and out, the rest round the banner and the vault.
func _round(i: int, turn: int) -> Vector2i:
	var out: Vector2 = SIDES[int(clan.gate)]
	var side := out.rotated(PI * 0.5)
	match i:
		0: return _mid + Vector2i((out * 1500.0 + side * (500.0 if turn % 2 == 0 else -500.0)).round())
		1: return _mid + Vector2i((out * 650.0 + side * (300.0 if turn % 2 == 0 else -300.0)).round())
	return _mid + Vector2i((Vector2.from_angle(TAU * (i * 0.37 + (turn % 4) * 0.25)) * 520.0).round())


## The bowman's post: {at, up} on the fighting step of the stretch beside the gate, on the side away from the stairs, or {}
## when there is none (switched off, a fence, or that stretch broken too low to carry its step).
func _post() -> Dictionary:
	var P: Dictionary = C.post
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


## The bowman keeps the post while there are arrows: walks to it, stands on the step and shoots whoever the camp is after.
## False when it is not theirs to keep now: somebody has come up to them, and the sword comes out.
func _hold(id: String, c: Dictionary, p: Dictionary, post: Dictionary) -> bool:
	var d := Vector2(p.x, p.z).distance_to(Vector2(post.at))
	var prey: String = c.bot.prey
	var o: Dictionary = sim.players.get(prey, {})
	if not o.is_empty() and d <= float(C.post.hold) and sim._dist(p, o) < 320 and absi(int(o.get("up", 0)) - int(post.up)) <= int(Rules.FIGHT.up):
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


func step() -> Array:
	if phase == "over":
		return []
	_watch()
	for id: String in crew.keys():
		_think(id)
	_works_tick()
	_shots_tick()
	for e: Dictionary in sim.step():
		_out.append(e)
		if e.e == "downed":
			_downed(e)
	var out := _out
	_out = []
	return out


func _watch() -> void:
	var near := false
	for q: String in sim.players:
		var o: Dictionary = sim.players[q]
		if not _stranger(o):
			continue
		for id: String in crew:
			var g: Dictionary = sim.players[id]
			var d: int = sim._dist(g, o)
			if d <= int(C.see) and not _between(g, o) or d <= int(C.hear):
				near = true
	if near:
		alarm()
	elif phase == "alarm":
		_calm -= 1
		if _calm <= 0:
			phase = "quiet"
			_say("camp_quiet")


func alarm() -> void:
	_calm = int(C.calm)
	if phase == "quiet":
		phase = "alarm"
		_say("camp_seen")


func _think(id: String) -> void:
	var c: Dictionary = crew[id]
	if not sim.players.has(id):
		return
	var p: Dictionary = sim.players[id]
	var here := Vector2i(p.x, p.z)
	var post := _post() if c.bow and int(p.quiver) > 0 else {}
	# On the step while near the post; on the ground anywhere else.
	p.up = int(post.up) if not post.is_empty() and Vector2(here).distance_to(Vector2(post.at)) <= float(C.post.hold) else 0
	c.bot.prey = _mark_for(id, c, p) if phase == "alarm" else ""
	if not post.is_empty() and _hold(id, c, p, post):
		return
	if c.bot._fight(p, here):
		c.sent = NONE
		c.fighting = true
		return
	if c.get("fighting", false):
		c.fighting = false
		sim.apply({"c": "stop", "p": id})
	if p.act != "":
		return
	p.pace = int(R.pace) if phase == "alarm" else int(C.stroll)
	if _go(id, c, p, _round(c.i, c.get("turn", 0)), 160) or c.stuck > 3:
		c.stuck = 0
		if not c.has("wait"):
			c.wait = sim.tick + 20 + _rng.randi() % 40
		elif sim.tick >= int(c.wait):
			c.erase("wait")
			c.turn = int(c.get("turn", 0)) + 1


## The nearest stranger this guard may go for: near enough to the camp, not through a wall, and not `at_once` on them already.
func _mark_for(id: String, c: Dictionary, p: Dictionary) -> String:
	for q: String in sim.players:
		var o: Dictionary = sim.players[q]
		if not _stranger(o) or sim.safe_now(o) or Vector2(o.x - _mid.x, o.z - _mid.y).length() > float(C.leash):
			continue
		if int(o.get("up", 0)) > int(Rules.FIGHT.up) and not c.bow or _between(p, o) and sim._dist(p, o) < 700:
			continue
		var others := 0
		# Outside the walls a few come out and the rest keep the camp; inside, they are on the stranger together.
		var out := Vector2(o.x - _mid.x, o.z - _mid.y).length() > float(C.yard)
		for r: String in crew:
			if r != id and crew[r].bot.prey == q and (not crew[r].bow or out):
				others += 1
		if c.bow and not out or others < (int(C.out) if out else int(R.at_once)):
			return q
	return ""


# ---------------------------------------------------------------- what the hero can do besides fight

## What is in reach of the hero's hands: "ROB", "PULL DOWN" (the banner, once the vault is bare) or "".
func offer(id: String) -> String:
	if clan.is_empty() or phase == "over" or not sim.players.has(id) or sim.players[id].act != "" or int(sim.players[id].get("up", 0)) > 100:
		return ""
	if Clan.stored(clan) > 0 and _far(id, _vault()) <= int(C.reach):
		return "ROB"
	return "PULL DOWN" if Clan.stored(clan) == 0 and _far(id, _mid) <= int(C.reach) else ""


func use(id: String) -> void:
	var what := offer(id)
	if what != "" and not works.has(id):
		works[id] = {"what": "rob" if what == "ROB" else "banner", "left": int(C.rob_every) if what == "ROB" else int(R.banner), "hp": int(sim.players[id].hp)}
		if what != "ROB":
			_say("raid_banner", {"p": id})
		alarm()


func _vault() -> Vector2i:
	return Vector2i(int(clan.vault.at[0]) * 100, int(clan.vault.at[1]) * 100)


## Holding still, unhurt, with both hands busy. Taking goes on by itself until the vault is bare.
func _works_tick() -> void:
	for id: String in works.keys():
		if not works.has(id):
			continue  # ended by what another hand just did
		var w: Dictionary = works[id]
		var p: Dictionary = sim.players.get(id, {})
		if p.is_empty() or p.act != "" or int(p.hp) < int(w.hp) or _far(id, _vault() if w.what == "rob" else _mid) > int(C.reach) + 40:
			works.erase(id)
			continue
		w.left -= 1
		if w.left > 0:
			continue
		if w.what == "rob":
			var most := ""
			for m in clan.vault.items:
				if most == "" or int(clan.vault.items[m]) > int(clan.vault.items[most]):
					most = m
			var goods := {most: mini(int(C.rob), int(clan.vault.items[most]))}
			Clan.act(clan, {"do": "rob", "by": id, "by_name": p.name, "goods": goods}, int(rep.began) + sim.tick / 10)
			_add(carry, goods)
			_say("camp_took", {"goods": goods})
			w.left = int(C.rob_every)
			if Clan.stored(clan) == 0:
				works.erase(id)
		else:
			works.erase(id)
			rep.banner = true
			phase = "over"
			_say("camp_fallen")
			return


func _downed(e: Dictionary) -> void:
	works.erase(e.p)
	if sim.players.has(e.by):
		sim.players[e.by].kills = []
	if crew.has(e.p):
		rep.downed += 1
		Clan.act(clan, {"do": "died", "by": "band"}, 0)
		_say("raid_down", {"p": e.p, "x": e.x, "z": e.z, "goods": {}})
		_drop(e.p)
		return
	rep.falls += 1
	if not carry.is_empty():
		Clan.act(clan, {"do": "won", "goods": carry}, 0)
		_say("camp_lost", {"goods": carry})
		carry = {}


## The hero has left the camp behind: what they carry is theirs, and the visit is over.
func leave() -> Array:
	phase = "over"
	_out = []
	return [{"e": "camp_away", "goods": carry}]


# ---------------------------------------------------------------- the hero's cannon

## The standing stretch a cannon at `at` (centimetres) would hit: the nearest one, or "" when none is in range.
func target(at: Vector2i) -> String:
	var best := ""
	var near := float(C.range)
	for w: Dictionary in _ring:
		var d := Vector2((w.a + w.b) / 2 - at).length()
		if w.stands and d < near:
			near = d
			best = w.k
	return best


## A shot leaves for that stretch; it lands `fly` ticks later.
func fire(at: Vector2i) -> void:
	var k := target(at)
	if k == "":
		return
	gun.balls.append([sim.tick + int(R.fly), k])
	rep.shots += 1
	var m := _mid_of(k)
	alarm()
	_say("raid_fired", {"x0": at.x, "z0": at.y, "x": m.x, "z": m.y})


func _shots_tick() -> void:
	for b: Array in gun.balls.duplicate():
		if sim.tick < int(b[0]):
			continue
		gun.balls.erase(b)
		var tier: int = Clan.wall(clan, b[1])[0]
		Clan.hit(clan, b[1], int(R.shot[tier]))
		var left: int = Clan.wall(clan, b[1])[1]
		_redraw.call()
		_walls()
		if left <= 0:
			_chart_ring()
		_say("raid_wall", {"key": b[1], "health": left, "down": left <= 0})

extends "res://scripts/raid_sim.gd"

## Raiders of a game-run clan at some clan's camp in the shared war (war_realm.gd): raid_sim.gd's raid on the realm's own
## tick. The realm has the walls, the shots in the air, dropped goods and the land; this decides what the raiders do.
##
## They come at the camp in a straight line for the vault and shoot down whatever stands across it, outermost first: walls
## its people built count as much as the camp's own. A cannon nobody of theirs is left to push stays behind for whoever takes it.

var band: Dictionary
## The cannon's id among the realm's.
var gun_id := ""
## Whose camp it is, also once it has fallen.
var at := ""
var told: Array = []  # its people, who hear of it to the end
var _war: WeakRef


func _init(realm: RefCounted, of: Dictionary, on: Dictionary, land: Callable, tag: String, n: int, seed_: int) -> void:
	_war = weakref(realm)
	band = of
	rival = of
	gun_id = tag
	at = on.id
	told = on.members.keys()
	_t0 = realm.sim.tick
	super(on, {"sim": realm.sim, "tag": tag}, land, Callable(), n, seed_, realm.clock)


func _side() -> String:
	return clan.get("id", "-")


func _theirs() -> String:
	return band.id


func _enemy(o: Dictionary) -> bool:
	return o.clan != band.id


func _shut(x: int, z: int, side: String) -> bool:
	return _war.get_ref()._shut(x, z, side)


func _between(p: Dictionary, q: Dictionary) -> bool:
	return _war.get_ref()._between(p, q)


func _mid_of(k: String) -> Vector2i:
	return _war.get_ref()._mid_of(k) if k != Clan.KEEP else _goal()


func _walls() -> void:
	_ring = []
	for w: Dictionary in _war.get_ref()._rings.get(clan.get("id", ""), []):
		_ring.append(w.merged({"stands": true}))


func _chart_ring() -> void:
	var land: Rect2i = _war.get_ref()._extents.get(clan.get("id", ""), Rect2i(_mid - Vector2i(1200, 1200), Vector2i(2400, 2400)))
	var box := Rect2i(land.position / CELL - Vector2i.ONE, land.size / CELL + Vector2i.ONE * 2).intersection(_grid.region)
	for x in range(box.position.x, box.end.x):
		for z in range(box.position.y, box.end.y):
			_grid.set_point_solid(Vector2i(x, z), _solid(x, z))
	for id in crew:
		crew[id].re = 0


## What they are after now: the vault while there is anything in it, then the banner.
func _goal() -> Vector2i:
	return Vector2i(int(clan.vault.at[0]) * 100, int(clan.vault.at[1]) * 100) if Clan.stored(clan) > 0 else _mid


## The first wall across the way from a to b: [key, how far along], or [].
func _across(a: Vector2i, b: Vector2i) -> Array:
	var best: Array = []
	for w: Dictionary in _ring:
		var x: Variant = Geometry2D.segment_intersects_segment(Vector2(a), Vector2(b), Vector2(w.a), Vector2(w.b))
		if x != null:
			var d := Vector2(a).distance_to(x)
			if best.is_empty() or d < best[1]:
				best = [w.k, d]
	return best


func _open(a: Vector2i) -> bool:
	var goal := _goal()
	return not _way(a, goal).is_empty() and Vector2(_free_near(goal)).distance_to(Vector2(goal)) < 300.0


## Where the cannon goes to shoot at the first wall between `a` and what they are after: sets key and spot. False when no wall
## is in the way or the place cannot be reached.
func _aim(a: Vector2i) -> bool:
	var goal := _goal()
	var hit := _across(a, goal)
	var line := Vector2(goal - a).normalized()
	if hit.is_empty():
		if not _locked():
			return false
		# Nothing but the keep is left in the way.
		key = Clan.KEEP
		spot = _free_near(a + Vector2i((line * maxf(Vector2(goal - a).length() - float(Rules.CAMP.range) + 300.0, 0.0)).round()))
		return a == spot or not _way(a, spot).is_empty()
	key = hit[0]
	spot = _free_near(a + Vector2i((line * maxf(float(hit[1]) - float(R.gun_at), 0.0)).round()))
	return a == spot or not _way(a, spot).is_empty()


func _plan() -> void:
	var best := INF
	var first := _goal()
	for i in 16:
		var dir := Vector2.from_angle(TAU * i / 16.0)
		for far in range(int(R.from), int(R.from_least) - 1, -400):
			var o := _free_near(_mid + Vector2i((dir * (1000.0 + far)).round()))
			if _solid(o.x / CELL, o.y / CELL) or not _aim(o) and not _open(o):
				continue
			# The fewest and weakest walls on the way, and a long way to come.
			var score := -float(far) * 0.02 + _rng.randf() * 40.0
			for w: Dictionary in _ring:
				if Geometry2D.segment_intersects_segment(Vector2(o), Vector2(first), Vector2(w.a), Vector2(w.b)) != null:
					score += _health(w)
			if score < best:
				best = score
				from = o
			break
	if best == INF:
		from = _free_near(_mid + Vector2i((SIDES[int(clan.gate)] * 3500.0).round()))
	if not _aim(from) and key == "":
		key = Clan.edge(clan)[0]
		spot = from


func _health(w: Dictionary) -> float:
	if w.built == "":
		return float(Clan.wall(clan, w.k)[1])
	return float(clan.harm.get(w.k, ["", Clan.BUILT[w.built]])[1])


func _gap() -> String:
	return "open" if _open(from) and not _locked() else ""


## A wall of theirs changed, or something was built: the way is looked at again.
func walls() -> void:
	if clan.is_empty() or phase == "over":
		return
	_walls()
	_chart_ring()
	if phase == "siege" and not (_locked() if key == Clan.KEEP else _ring.any(func(w): return w.k == key)):
		_on()


## Whether a standing keep shuts the vault they are after.
func _locked() -> bool:
	return Clan.stored(clan) > 0 and Clan.keep_stands(clan)


func _besiege() -> void:
	if gun.on:
		_on()
	else:
		_leave()


## In, if there is a way in now, else the next wall, or the keep.
func _on() -> void:
	if _open(_gun_at()) and not _locked():
		phase = "storm"
		return
	if _aim(_gun_at()):
		gun.load = int(R.load)
		phase = "siege" if _far_from(spot) < 300 and Vector2(_mid_of(key) - _gun_at()).length() < float(Rules.CAMP.range) else "march"
	else:
		_leave()


func _far_from(to: Vector2i) -> float:
	return Vector2(to - _gun_at()).length()


func _storm(id: String, c: Dictionary, p: Dictionary) -> void:
	if not clan.is_empty() and sim.tick % 20 == 0 and gun.on and not _open(Vector2i(p.x, p.z)) and not _open(_gun_at()):
		_on()  # walled up again, or the banner has walls of its own
		return
	if not clan.is_empty() and _far(id, _goal()) <= 270 and _between(p, {"x": _goal().x, "z": _goal().y}):
		_go(id, c, p, _goal(), 60)
		return
	super(id, c, p)


## Once a tick, before the realm steps the rules. Returns what happened, in raid_sim.gd's words.
func think() -> Array:
	if clan.is_empty() or not _war.get_ref().clans.has(clan.id):
		clan = {}
		_leave()
	for id: String in crew.keys():
		_think(id)
	_gun_tick()
	_works_tick()
	if sim.tick - _t0 > int(R.longest):
		for id: String in crew.keys():
			_gone(id)
	if crew.is_empty() and phase != "over":
		_over()
	var out := _out
	_out = []
	return out


func _gun_tick() -> void:
	if phase != "siege" or not gun.on or not crew.has(gun.by) or crew[gun.by].get("fighting", false) or _far(gun.by, _gun_at()) > 260:
		return
	gun.load -= 1
	if gun.load <= 0:
		gun.load = int(R.load)
		rep.shots += 1
		_war.get_ref().fire(_gun_at(), clan.id, key)


func _take_banner(id: String) -> void:
	rep.banner = true
	_war.get_ref().banner_down(clan.id, band.name, sim.players[id].name)
	clan = {}
	_leave()


## Told by the realm that somebody went down.
func downed(e: Dictionary) -> void:
	works.erase(e.p)
	if not crew.has(e.p):
		return
	Clan.act(band, {"do": "died", "by": "band"}, 0)
	rep.downed += 1
	if not crew[e.p].goods.is_empty():
		_war.get_ref().drop(e.p, int(e.x), int(e.z), crew[e.p].goods)
	_drop(e.p)


func _drop(id: String) -> void:
	crew.erase(id)
	works.erase(id)
	if sim.players.has(id):
		sim.players[id].clan = ""  # war_sim.gd's own clans know nothing of the realm's
		sim._run({"c": "leave", "p": id}, [])


## Their clan is no more: they are gone, and what they carried lies where they stood.
func disband() -> void:
	for id: String in crew.keys():
		if not crew[id].goods.is_empty() and sim.players.has(id):
			_war.get_ref().drop(id, int(sim.players[id].x), int(sim.players[id].z), crew[id].goods)
		_drop(id)
	phase = "over"

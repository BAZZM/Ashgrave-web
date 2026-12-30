extends RefCounted

## What a raid does to what stands on a clan's land (overworld_clan.gd's `harm`): a shot at a place strikes the stretch of
## the camp's wall, the building or the clan's banner there; one brought down is a heap that no longer stops anybody, and a roof falls when
## fewer than two walls hold it. The vault pays for mending and it goes up while a member is there, as the camp's walls do.
## Health above 0 stands, gates too. Floors are not struck, nor anything off the clan's land. Nothing here saves on a strike.

const Clan := preload("res://scripts/clan.gd")
## How far from a piece a shot may land and still strike it.
const NEAR := 1.0

var c: RefCounted  # overworld_clan.gd


func _init(clan: RefCounted) -> void:
	c = clan


## How much of a piece shows: quarters, 0.1 for the last sliver standing, 0 for down.
static func share(health: int, full: int) -> float:
	return floorf(health * 4.0 / full) / 4.0 if health * 4 >= full else 0.1 if health > 0 else 0.0


## The damaged building at built piece i: [id, health, health paid up to], or [] when it is whole.
func entry(i: int) -> Array:
	if not c.has() or i < 0 or i >= (Run.data.builds as Array).size():
		return []
	var p: Array = Run.data.builds[i]
	var e: Array = c.state().harm.get(c.ow.build.slot(p), [])
	return e if not e.is_empty() and e[0] == p[0] else []


## Tell the builder how whole each piece is.
func show_wear(b: Variant) -> void:
	b.wear = {}
	for o in b.others:
		for p in o.pieces:
			if Clan.COST.has(p[0]):
				var e: Array = o.state.harm.get(b.slot(p), [])
				if not e.is_empty():
					b.wear[b.slot(p)] = share(e[1], Clan.BUILT[e[0]])
			elif b.PIECES[p[0]].kind == "edge":
				var w := Clan.wall(o.state, Clan.key_of(p))
				if w[1] < int(Clan.TIERS[w[0]].health):
					b.wear[b.slot(p)] = share(w[1], int(Clan.TIERS[w[0]].health))
	if not c.has():
		return
	for p in b.camp:
		if b.PIECES[p[0]].kind == "edge":
			var w := Clan.wall(c.state(), Clan.key_of(p))
			var full := int(Clan.TIERS[w[0]].health)
			if w[1] < full:
				b.wear[b.slot(p)] = share(w[1], full)
		elif own_key(p) != "" and c.state().harm.has(own_key(p)):
			b.wear[b.slot(p)] = share(c.state().harm[own_key(p)][1], Clan.BUILT[p[0]])
	for i in (Run.data.builds as Array).size():
		var k: String = b.slot(Run.data.builds[i])
		b.wear.erase(k)  # what the player built stands in place of the camp's own stretch
		var e := entry(i)
		if not e.is_empty():
			b.wear[k] = share(e[1], Clan.BUILT[e[0]])


## Where the harm of the camp's banner or keep is kept, "" for any other piece.
static func own_key(p: Array) -> String:
	for k in Clan.OWN:
		if Clan.OWN[k][0] == p[0]:
			return k
	return ""


func redraw() -> void:
	var b: Variant = c.ow.builder()
	show_wear(b)
	b._rebuild()
	c.ow._collect_ents()
	c.ow.mover.settle_position("wall")


## ---- Damage


## A shot of `power` lands at `at`. {"key", "health", "down", "fell": [roofs that came down with it]}, or {} when it hit nothing.
func strike(at: Vector3, power: int) -> Dictionary:
	if not c.has() or power < 1:
		return {}
	var b: Variant = c.ow.builder()
	var best: Array = []
	var bd := NEAR
	var own := {}
	for p in Run.data.builds:
		own[b.slot(p)] = true
		var o: Vector2 = b.centre(p)
		if Clan.BUILT.has(p[0]) and Clan.holds(c.state(), o.x, o.y, 0.1) and b._whole(p) > 0.0:
			var d := _off(b, p, at)
			if d < bd:
				bd = d
				best = p
	var ring := false
	for p in b.camp:
		if (b.PIECES[p[0]].kind == "edge" or own_key(p) != "") and not own.has(b.slot(p)) and b._whole(p) > 0.0:
			var d := _off(b, p, at)
			if d < bd:
				bd = d
				best = p
				ring = own_key(p) == ""
	if best.is_empty():
		return {}
	var key: String = Clan.key_of(best) if ring else own_key(best) if own_key(best) != "" else b.slot(best)
	var left := 0
	if ring:
		Clan.hit(c.state(), key, power)
		left = Clan.wall(c.state(), key)[1]
	else:
		left = Clan.hit_built(c.state(), key, best[0], power)
	var fell: Array = []
	if left == 0 and not ring:
		show_wear(b)
		for q in Run.data.builds:
			var o: Vector2 = b.centre(q)
			if q[0] == "roof" and b._whole(q) > 0.0 and b._edge_of(best, q[1], q[2]) and b.WALLED.has(best[0]) and b._walls_round(q[1], q[2]) < 2 and Clan.holds(c.state(), o.x, o.y, 0.1):
				Clan.hit_built(c.state(), b.slot(q), "roof", 1 << 20)
				fell.append(b.slot(q))
	redraw()
	return {"key": key, "health": left, "down": left == 0, "fell": fell}


## How far `at` is from piece p, or INF when it passes over or under it.
func _off(b: Variant, p: Array, at: Vector3) -> float:
	var o: Vector2 = b.centre(p)
	var h := Vector2(at.x, at.z)
	match b.PIECES[p[0]].kind:
		"roof":
			var foot: float = b._roof_foot(p)
			return 0.5 if absf(h.x - o.x) < 2.2 and absf(h.y - o.y) < 2.2 and at.y > foot - 0.2 and at.y < foot + 2.4 else INF
		"edge":
			var along := Vector2(2, 0) if int(p[3]) == 0 else Vector2(0, 2)
			var own: bool = Clan.BUILT.has(p[0])
			var high: float = (1.2 if p[0] == "fence" else 3.0) if own else b._high(p)
			if p[0] != "door" and p[0] != "fence":
				high *= b._whole(p)
			if at.y < b._base(p) - 1.5 or at.y > b._base(p) + high + 0.4:
				return INF
			return h.distance_to(Geometry2D.get_closest_point_to_segment(h, o - along, o + along))
		"tower":
			return b._keep().off(b, p, at)
	var wide := 0.9 if p[0] == "watch" else 0.0
	return maxf(h.distance_to(o) - wide, 0.0) if at.y > b._base(p) - 1.0 and at.y < b._base(p) + ({"banner": 3.8, "standard": 5.6, "watch": 5.8}.get(p[0], 1.4)) else INF


## A building was taken down: what was left of its materials, by how whole it was, as a share of 1.
func gone(slot: String) -> float:
	if not c.has() or not c.state().harm.has(slot):
		return 1.0
	var e: Array = c.state().harm[slot]
	c.state().harm.erase(slot)
	show_wear(c.ow.build)
	return float(e[2]) / Clan.BUILT[e[0]]


## The share of a building's materials that is still in it.
func kept(slot: String) -> float:
	var e: Array = c.state().harm.get(slot, []) if c.has() else []
	return 1.0 if e.is_empty() else float(e[2]) / Clan.BUILT[e[0]]


## The claim ends: what is down is gone for good, and what still stands is the player's own again.
func clear_ruins() -> void:
	if c.has() and c.ow.build != null:
		Run.data.builds = (Run.data.builds as Array).filter(func(p): return c.ow.build._whole(p) > 0.0)


## ---- Mending


## What mending built piece i takes: {id: n}.
func price(i: int) -> Dictionary:
	var e := entry(i)
	return {} if e.is_empty() else _share_of(c.ow.build.PIECES[e[0]].cost, e)


func _share_of(cost: Dictionary, e: Array) -> Dictionary:
	var out := {}
	var full: int = Clan.BUILT[e[0]]
	for id in cost:
		var n := ceili(float(cost[id]) * (full - e[2]) / full)
		if n > 0:
			out[id] = n
	return out


## The banner and the keep while they are not paid whole: [[key, what paying takes], ...].
func _owed() -> Array:
	var out: Array = []
	for k in Clan.OWN:
		var e: Array = c.state().harm.get(k, [])
		if not e.is_empty() and e[2] < Clan.BUILT[e[0]]:
			out.append([k, _share_of(Clan.OWN[k][1], e)])
	return out


func _order(i: int) -> Dictionary:
	return {"do": "patch", "by": c.me(), "key": c.ow.build.slot(Run.data.builds[i]), "cost": price(i)}


func why_not(i: int) -> String:
	return c.said(Clan.act(c.state().duplicate(true), _order(i), c.now()))


func mend(i: int) -> String:
	var no: String = c.said(Clan.act(Run.data.clan, _order(i), c.now()))
	if no == "":
		Run.save()
	return no


## The banner, the keep and every damaged building the vault can pay for. "" when any was, else why not.
func mend_all() -> String:
	var no := Clan.NO_NEED
	var done := false
	for o in _owed():
		var short: String = c.said(Clan.act(Run.data.clan, {"do": "patch", "by": c.me(), "key": o[0], "cost": o[1]}, c.now()))
		no = short if short != "" else no
		if short == "":
			done = true
			Run.save()
	for i in (Run.data.builds as Array).size():
		var e := entry(i)
		if not e.is_empty() and e[2] < Clan.BUILT[e[0]]:
			var why := mend(i)
			done = done or why == ""
			no = why if why != "" else no
	return "" if done else no


## Add what the buildings need to a {"left", "cost"} (overworld_clan.gd's mending).
func add_job(out: Dictionary) -> Dictionary:
	for o in _owed():
		out.left += 1
		o[1] = Clan.cut(c.state(), o[1], true)  # as clan.gd will charge it
		for id in o[1]:
			out.cost[id] = int(out.cost.get(id, 0)) + int(o[1][id])
	for i in (Run.data.builds as Array).size():
		var e := entry(i)
		if not e.is_empty() and e[2] < Clan.BUILT[e[0]]:
			out.left += 1
			var pr := Clan.cut(c.state(), price(i), true)
			for id in pr:
				out.cost[id] = int(out.cost.get(id, 0)) + int(pr[id])
	return out


## Paid buildings still to go up, as [how far from the hero, key, health, full]. A roof waits for two walls to stand.
func due() -> Array:
	var out: Array = []
	var b: Variant = c.ow.build
	for k in Clan.OWN:
		var o: Array = c.state().harm.get(k, [])
		if not o.is_empty() and o[1] < o[2]:
			out.append([0.0 if k == Clan.POST else 99.0, k, o[1], Clan.BUILT[o[0]]])  # the keep after the walls
	for i in (Run.data.builds as Array).size():
		var e := entry(i)
		if e.is_empty() or e[1] >= e[2]:
			continue
		var p: Array = Run.data.builds[i]
		if p[0] == "roof" and b._walls_round(p[1], p[2]) < 2:
			continue
		out.append([b.centre(p).distance_to(Vector2(c.ow.hero_pos.x, c.ow.hero_pos.z)), b.slot(p), e[1], Clan.BUILT[e[0]]])
	return out


func text(i: int, mending: bool) -> String:
	var e := entry(i)
	if mending:
		var no := why_not(i)
		return no if no != "" else c.words(price(i))
	return "%d of %d" % [e[1], Clan.BUILT[e[0]]]

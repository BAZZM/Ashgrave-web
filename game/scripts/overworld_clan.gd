extends RefCounted

## A clan's land in the world: choosing the square, planting the banner, the camp that comes with it and the vault. The
## rules are clan.gd's; this asks the land whether a square will do, hands the camp's pieces to overworld_build.gd, which
## draws them and makes them solid, and moves goods between the bag and the vault.

const Look := preload("res://scripts/look.gd")
const Clan := preload("res://scripts/clan.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
## Where the vault may stand, from the middle of the square: the first place nothing is in the way.
const VAULT_AT := [Vector2(-4, 3), Vector2(4, 3), Vector2(-4, -3), Vector2(4, -3), Vector2(-6, 0), Vector2(6, 0), Vector2(0, 6), Vector2(0, -6), Vector2(-7, 7), Vector2(7, 7), Vector2(-7, -7), Vector2(7, -7)]

var beside: Array = []  # while more land is chosen from the clan's own: the free squares that touch it
var ow: Node
## The vault and the banner, as land entities (Overworld._collect_ents adds them).
var ents: Array = []
## Choosing where the clan's first land will be: what was chosen on the page, the square the hero is in, and why not there.
var planting := false
## The clan's own plans and what is going up from them (overworld_clan_plans.gd).
var plans: RefCounted
## What raids break, and its mending (overworld_clan_harm.gd).
var harm: RefCounted
## Land past the home square, and the band that may take it (overworld_clan_land.gd).
var land: RefCounted
## Choosing one more square, not the first.
var more := false
var draft := {}
var square: Array = []
var why := ""
var _key: Array = []
var _next := 0
var _work_at := 0
var _ghost: MultiMeshInstance3D
var _ghost_mat: StandardMaterial3D


func _init(owner_world: Node) -> void:
	ow = owner_world
	harm = (load("res://scripts/overworld_clan_harm.gd") as GDScript).new(self)
	land = (load("res://scripts/overworld_clan_land.gd") as GDScript).new(self)
	plans = (load("res://scripts/overworld_clan_plans.gd") as GDScript).new(self)


func load_saved() -> void:
	Run.data.clan = Clan.clean(Run.data.clan)
	Run.data.rival = Clan.clean(Run.data.rival)
	Run.data["rival2"] = Clan.clean(Run.data.get("rival2", {}))
	_show()


func state() -> Dictionary:
	return Run.data.clan


func has() -> bool:
	return not state().is_empty()


## This player's id: the one online play gives them, made here the same way (online.gd) when they have none yet.
func me() -> String:
	if String(Run.data.pid) == "":
		Run.data.pid = "%08x" % (randi() & 2147483647)
		Run.data.pname = "Wanderer-%s" % String(Run.data.pid).right(3)
	return Run.data.pid


static func now() -> int:
	return int(Time.get_unix_time_from_system())


## Whether a land entity stays: wild things do not live inside a camp's fence, nor come near it while a raid may be on (raid.gd apart()).
func keep(e: Dictionary) -> bool:
	if e.type in ["foe", "beast"] and e.has("home") and ow.raid != null and ow.raid.guards_land(e.home):
		pass
	elif not has() or not e.type in ["foe", "beast"] or not e.has("home") or not Clan.holds(state(), e.home.x, e.home.z, ow.raid.apart() if ow.raid != null else 1.5):
		if e.has("home") and e.type in ["foe", "beast"] and home(e.pos) and not home(e.home):
			e.pos = e.home  # it stood here before the camp did
			if e.get("node") != null:
				(e.node as Node3D).position = e.pos
		return true
	if e.get("node") != null:
		(e.node as Node).queue_free()
		e.node = null
	return false


## Whether (x, z) is inside the camp's fence, where wild things neither come nor pick a fight, whatever way in is open.
func home(at: Vector3) -> bool:
	return has() and Clan.holds({"claims": state().claims.slice(0, 1)}, at.x, at.z)


## Put the camp on the land, or take it off.
func _show() -> void:
	ents = []
	trade()
	if not has() and ow.build == null and land.camps().is_empty():
		return
	var b: Variant = ow.builder()
	b.camp = Clan.camp(state()) if has() else []
	for k in ow._chunks:
		for g: Node in ow._chunks[k].get("halls", []).duplicate():
			g.give_way()  # a hall's front (gate_look.gd) does not stand across a camp's gate
	b.cord = Clan.CORDS[state().cord] if has() else b.cord
	b.others = land.camps()
	harm.show_wear(b)
	b._rebuild()
	for p in b.camp:
		if p[0] in ["vault", "standard"]:
			var c: Vector2 = b.centre(p)
			var vault: bool = p[0] == "vault"
			ents.append({"id": "clan_" + p[0], "type": "clan_vault" if vault else "clan_banner", "label": "Clan vault" if vault else state().name,
				"pos": Vector3(c.x, b._base(p), c.y), "height": 1.9 if vault else 6.2, "node": null})
	ow._collect_ents()
	plans.draw()
	land.draw()


## ---- Choosing the land


func start(name: String, mask: String, cord: String, more_ := false) -> void:
	more = more_
	draft = {"name": name, "mask": mask, "cord": cord}
	if ow.build != null:
		ow.build.active = false
		ow.build._show_ghost()
	planting = true
	_key = []
	tick()


func cancel() -> void:
	planting = false
	more = false
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null


## Which side the gate goes on: the one the hero looks toward.
func _gate() -> int:
	var d := Vector2(-sin(ow.hero_yaw), -cos(ow.hero_yaw))
	if absf(d.x) > absf(d.y):
		return 1 if d.x > 0.0 else 3
	return 2 if d.y > 0.0 else 0


func tick() -> void:
	if _session != null and _session.looking():
		_session.hang_up()  # the page is closed: the story goes on
	if has():
		_hammer()
		plans.tick()
	land.tick()
	if not planting:
		return
	square = Clan.square_at(ow.hero_pos.x, ow.hero_pos.z)
	var key := square + [_gate()]
	# Trees and rocks arrive with their patch of land, so the same square is asked again now and then.
	if key == _key and Time.get_ticks_msec() < _next:
		return
	_next = Time.get_ticks_msec() + 700
	var was := why
	why = land.why_not(square) if more else site_why(square)
	if key == _key and was == why:
		return
	beside = land.around().filter(func(q: Array) -> bool: return land.why_not(q) == "") if more and land.owner(square) == "ours" else []
	_key = key
	_draw_ghost()


## "" when the square may be claimed, else why not.
func site_why(q: Array) -> String:
	if land.owner(q) == "rival":
		return "%s holds this land" % land.holder(q).name
	var a := Vector2(q[0], q[1]) * Clan.SQUARE
	for i in 11:
		for j in 11:
			var o := a + Vector2(i, j) * 2.0
			if not Land.in_bounds(o.x, o.y) or Land.is_water(o.x, o.y) or Land.on_bridge(o.x, o.y):
				return "Not on water or off the land"
			if o.distance_to(Land.VILLAGE) < Land.WALL_R + 6.0:
				return "Ballusbag's land is not yours to claim"
			if o.distance_to(Land.TOWER) < 40.0:
				return "Too near the Ashgrave"
			if Land.road_dist(o.x, o.y) < 2.5:
				return "A road runs through this land"
	var box := Rect2(a, Vector2.ONE * Clan.SQUARE)
	for pl in Land.PLACES:
		if box.grow(float(pl.r) + 3.0).has_point(pl.pos):
			return "Too near %s" % pl.label
	for i in 10:
		for side in 4:
			var e0: Vector2 = [a + Vector2(i * 2, 0), a + Vector2(20, i * 2), a + Vector2(i * 2, 20), a + Vector2(0, i * 2)][side]
			var e1 := e0 + (Vector2(2, 0) if side % 2 == 0 else Vector2(0, 2))
			if absf(Land.height(e0.x, e0.y) - Land.height(e1.x, e1.y)) > 1.0:
				return "Too steep for a fence"
	if _vault_at(q).is_empty():
		return "Too many trees and rocks here"
	return ""


## Where the vault goes in square q ([] when nowhere is clear).
func _vault_at(q: Array) -> Array:
	var mid := (Vector2(q[0], q[1]) + Vector2(0.5, 0.5)) * Clan.SQUARE
	for o in VAULT_AT:
		var v: Vector2 = mid + o
		var clear := true
		for d in [Vector2.ZERO, Vector2(1.2, 0), Vector2(-1.2, 0), Vector2(0, 1.2), Vector2(0, -1.2)]:
			if ow.terrain._blocked(Vector3(v.x + d.x, 0, v.y + d.y)):
				clear = false
				break
		if clear:
			return [int(v.x), int(v.y)]
	return []


## Whether to show the choosing as going well: the square is free, or free ones beside the clan's land are marked.
func good() -> bool:
	return why == "" or not beside.is_empty()


func prompt() -> String:
	if more:
		return land.prompt()
	return "PLANT BANNER" if why == "" else "BLOCKED"


func hint() -> String:
	if not beside.is_empty():
		return Look.keyed("It lies beside your own. Press {E} there to claim it.") if not Look.touch() else "It lies beside your own. Tap CLAIM there."
	if more and why == "":
		return "A clan's land need not be walled."
	return "Walk to a square that touches your land." if more else "Walk to the land you want. The gate faces the way you look."


func status() -> String:
	if more:
		return land.status()
	return "This land is free: plant your banner" if why == "" else why


## Plant the banner on the square the hero is in: the clan, its land and its camp, at once. Returns "" or why not.
func plant() -> String:
	if more:
		return land.take()
	var no := site_why(square)
	if no == "":
		var v := _vault_at(square)
		var id := me()
		no = ask({"do": "found", "by": id, "by_name": Run.data.pname, "name": draft.name, "mask": draft.mask, "cord": draft.cord,
			"square": square, "gate": _gate(), "vault_at": v})
	if no != "":
		Run.captions.append(no + ".")
		Sfx.ui("ui_close")
		return no
	cancel()
	_show()
	ow.mover.settle_position("camp")
	Run.save()
	Sfx.ui("craft")
	ow.hud.announce(state().name)
	Run.captions.append("This land is yours. Your camp has a fence, a gate and a small vault: put what you gather in it.")
	return ""


const SESSION := "res://scripts/realm_session.gd"
var _session: RefCounted
## Whose clan it is that the page shows and whom an order goes to (realm_session.gd): the desktop build's, or null, and then it is the save's.
func session() -> RefCounted:
	if _session == null and ResourceLoader.exists(SESSION):
		_session = (load(SESSION) as GDScript).new(ow)
	return _session


## One of the player's own orders to the clan. Returns "" or why not.
func ask(c: Dictionary) -> String:
	return Clan.act(Run.data.clan, c, now()) if session() == null else session().submit(c, now())


## Give the land up: the camp goes and the vault's goods come back to the bag. Returns "" or why not.
func leave() -> String:
	var held: Dictionary = (state().vault.items as Dictionary).duplicate() if has() else {}
	var owed: Dictionary = Clan.cut(state(), plans.bill(plans.site())) if has() else {}
	for id in owed:
		held[id] = int(held.get(id, 0)) + int(owed[id])
	if has() and state().members.get(me(), {}).get("rank", "") == "leader":
		harm.clear_ruins()
	var no := ask({"do": "leave", "by": me()})
	if no != "":
		return no
	for id in held:
		Run.add_mat(id, int(held[id]))
	_show()
	Run.save()
	return ""


## A member who does not lead goes their own way. Returns "" or why not.
func quit() -> String:
	return ask({"do": "quit", "by": me()})


var _trade := "-"
## Tells the clan the trade the hero's skills give them (clan.gd TRADES), when it has changed.
func trade() -> void:
	if not has() or not state().members.has(me()):
		return
	var t := Clan.trade_of(func(sk: String) -> int: return Run.skill(sk))
	if t == _trade:
		return  # said already: a server that does not know trades is not asked again
	_trade = t
	if String(state().members[me()].get("trade", "")) != t and ask({"do": "trade", "by": me(), "trade": t}) == "" and t != "":
		Run.captions.append("You are your clan's %s: %s costs the clan a quarter less." % [t, {"smith": "mending", "miner": "ore for building", "woodcutter": "wood for building"}[t]])
		Run.save()


## The leader lets a member take from the vault, or stops it. Returns "" or why not.
func trust(who: String, on: bool) -> String:
	var no := ask({"do": "trust", "by": me(), "who": who, "on": on})
	if no == "":
		Run.save()
	return no


## Whether this player may take from the vault.
func may_take() -> bool:
	return has() and state().members.get(me(), {}).get("take", false)


## Whether this player leads the clan.
func leads() -> bool:
	return has() and state().members.get(me(), {}).get("rank", "") == "leader"


## Move up to n of a material into the vault, or out of it. Returns "" or why not.
func move(id: String, n: int, inward: bool) -> String:
	if not has():
		return "You have no clan yet"
	if inward:
		n = mini(n, mini(Run.mat(id), maxi(Clan.room(state()) - Clan.stored(state()), 1)))
	else:
		n = mini(n, int(state().vault.items.get(id, 0)))
	if ow.raid != null and ow.raid.online and (session() == null or session().authority() == "live"):
		return ow.raid.transfer(id, n, inward)
	var no := ask({"do": "put" if inward else "take", "by": me(), "id": id, "n": n})
	if no == "":
		Run.add_mat(id, -n if inward else n)
		Run.save()
	return no


## ---- Walls: paid for from the vault, then hammered up while the hero is on the land


## The materials in a price, in words ("" for nothing); what comes back is left out.
static func words(cost: Dictionary) -> String:
	var parts: Array = []
	for id in cost:
		if int(cost[id]) > 0:
			parts.append("%d %s" % [cost[id], Craft.MATS[id].name if Craft.MATS.has(id) else id])
	return ", ".join(parts)


## The rules name a material by its id; people get its name.
static func said(no: String) -> String:
	for id in Craft.MATS:
		if no.ends_with(" " + id):
			return no.trim_suffix(id) + String(Craft.MATS[id].name).to_lower()
	return no


## The wheel's last choice is mending; those before it raise a stretch to the tier after their own number.
static func _mends(what: int) -> bool:
	return what == Clan.TIERS.size() - 1


## Whether the vault could pay for wheel choice `what` (0 timber, 1 stone, 2 iron, 3 mend) on this stretch: "" or why not.
func why_not_raise(p: Array, what: int) -> String:
	var no := Clan.act(state().duplicate(true), _order([Clan.key_of(p)], what), now())
	return said(no)


func _order(keys: Array, what: int) -> Dictionary:
	return {"do": "mend", "by": me(), "keys": keys} if _mends(what) else {"do": "raise", "by": me(), "keys": keys, "to": what + 1}


func raise_one(p: Array, what: int) -> String:
	return _pay_for([Clan.key_of(p)], what)


## Everything the vault can pay for: the next material for each stretch that is behind (the ring's stage says which).
## What the next stretch costs when the vault cannot pay for a single one, else {}.
func short_of() -> Dictionary:
	var to := int(state().stage) + 1
	var out := {}
	for k in Clan.edge(state()):
		if to >= Clan.TIERS.size() or Clan.wall(state(), k)[0] >= to:
			continue
		out = Clan.price(state(), k, to)
		if out.keys().all(func(id: String) -> bool: return int(state().vault.items.get(id, 0)) >= int(out[id])):
			return {}
	return out


func raise_all() -> String:
	return "The walls are as strong as anyone knows how to build" if int(state().stage) >= Clan.TIERS.size() - 1 else _pay_for(Clan.edge(state()), int(state().stage))


func mend_all() -> String:
	var no := _pay_for(Clan.edge(state()), Clan.TIERS.size() - 1)
	var more: String = harm.mend_all()
	return "" if no == "" or more == "" else more if no == Clan.NO_NEED else no


## A shot of `power` lands at `at` (overworld_clan_harm.gd): {"key", "health", "down", "fell"}, or {} for a miss.
func strike(at: Vector3, power: int) -> Dictionary:
	return harm.strike(at, power)


func _pay_for(keys: Array, what: int) -> String:
	var was := int(state().stage)
	var no := ask(_order(keys, what))
	if no == "":
		_show()
		Run.save()
		if int(state().stage) > was:
			ow.hud.announce(Clan.STAGES[int(state().stage)])
	return said(no)


## What the whole ring still needs: {"cost": {id: n}, "left": stretches}, and the same for mending.
func next_job() -> Dictionary:
	var to := int(state().stage) + 1
	return {"left": 0, "cost": {}} if to >= Clan.TIERS.size() else _job(to)


func mending() -> Dictionary:
	return harm.add_job(_job(-1))


func _job(to: int) -> Dictionary:
	var out := {"left": 0, "cost": {}}
	for k in Clan.edge(state()):
		var w := Clan.wall(state(), k)
		if to >= 0 and w[0] >= to or to < 0 and w[2] >= int(Clan.TIERS[w[0]].health):
			continue
		out.left += 1
		var pr := Clan.price(state(), k, to)
		for id in pr:
			if int(pr[id]) > 0:
				out.cost[id] = int(out.cost.get(id, 0)) + int(pr[id])
	return out


## A stretch in a line, for the wheel: what choice `what` costs, or how it stands.
func wall_text(p: Array, what: int) -> String:
	var k := Clan.key_of(p)
	var w := Clan.wall(state(), k)
	if what >= 0:
		var no := why_not_raise(p, what)
		var cost := words(Clan.price(state(), k, -1 if _mends(what) else what + 1))
		return no if no != "" else cost if cost != "" else "Free"
	return "%d of %d" % [w[1], Clan.TIERS[w[0]].health]


## Paid stretches go up while the hero is on the land or by it: the three nearest at a time, Clan.RISE seconds each.
func _hammer() -> void:
	var t := Time.get_ticks_msec()
	if t < _work_at:
		return
	var secs := minf((t - _work_at + 500) / 1000.0, 1.0)
	_work_at = t + 500
	if not Clan.holds(state(), ow.hero_pos.x, ow.hero_pos.z, 12.0):
		return
	hammer(secs)


func hammer(secs: float) -> void:
	var due: Array = harm.due()
	for k in state().walls:
		var w: Array = state().walls[k]
		if w[1] < w[2]:
			var at: PackedStringArray = k.split(",")
			due.append([Vector2(float(at[0]) * 4.0 - ow.hero_pos.x, float(at[1]) * 4.0 - ow.hero_pos.z).length(), k, w[1], int(Clan.TIERS[w[0]].health)])
	if due.is_empty():
		return
	due.sort()
	var changed := false
	for d in due.slice(0, 3):
		var full: int = d[3]
		Clan.act(Run.data.clan, {"do": "work", "by": me(), "key": d[1], "n": maxi(int(full * secs / (Clan.KEEP_RISE if d[1] == Clan.KEEP else Clan.RISE)), 1)}, now())
		# The land is drawn again only when a stretch has grown enough to see.
		var h: int = state().harm[d[1]][1] if state().harm.has(d[1]) else Clan.wall(state(), d[1])[1] if state().walls.has(d[1]) else full
		changed = changed or harm.share(h, full) != harm.share(d[2], full)
	if changed:
		harm.redraw()
		Run.save()


## ---- Drawing


## The camp as it would stand here, see-through: green when it may, red when not.
func _draw_ghost() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	var v := _vault_at(square)
	if v.is_empty() and not more:
		v = [int((square[0] + 0.5) * Clan.SQUARE) + 4, int((square[1] + 0.5) * Clan.SQUARE) + 3]
	var b: Variant = ow.builder()
	var xfs: Array = []
	if more:
		var part: Array = land.posts([square] if beside.is_empty() else beside)
		if not beside.is_empty():  # seen from inside the walls: poles that stand well over them
			for i in part[0].size():
				var foot: Vector3 = part[0][i].origin - Vector3(0, part[0][i].basis.y.length() * 0.5, 0)
				part[0][i] = Transform3D(Basis.from_scale(Vector3(0.22, 6.0, 0.22)), foot + Vector3(0, 3.0, 0))
		xfs = part[0] + part[1]
	else:
		for p in Clan.camp({"claims": [square], "gate": _gate(), "vault": {"at": v}}):
			for bx in b.boxes(p):
				xfs.append(bx[1])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kit.mesh("block")
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	_ghost = MultiMeshInstance3D.new()
	_ghost.multimesh = mm
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _ghost_mat == null:
		_ghost_mat = Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA})
	_ghost_mat.albedo_color = Color(0.35, 1.0, 0.6, 0.4) if good() else Color(1.0, 0.3, 0.25, 0.4)  # after it is made: the cel look would grey it
	_ghost.material_override = _ghost_mat
	ow.add_child(_ghost)


## The clan's land on the map: its square in its cord's colour, and its name. `at` turns a place into a point on the map.
func draw_mark(h: WorldHud, at: Callable) -> void:
	land.draw_mark(h, at)
	for q in state().get("claims", []).slice(0, 1):
		var p0: Vector2 = at.call(q[0] * Clan.SQUARE, q[1] * Clan.SQUARE)
		var p1: Vector2 = at.call((q[0] + 1) * Clan.SQUARE, (q[1] + 1) * Clan.SQUARE)
		var c := (p0 + p1) * 0.5
		var r := maxf(absf(p1.x - p0.x) * 0.6, 7.0)
		h.draw_circle(c, r + 2.5, Color("#0D0F1A"))
		h.draw_circle(c, r, Clan.CORDS[state().cord])
		h._text(state().name, c + Vector2(0, r + 18.0), 15, Color("#EFE7D2"))

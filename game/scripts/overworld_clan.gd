extends RefCounted

## A clan's land in the world: choosing the square, planting the banner, the camp that comes with it and the vault. The
## rules are clan.gd's; this asks the land whether a square will do, hands the camp's pieces to overworld_build.gd, which
## draws them and makes them solid, and moves goods between the bag and the vault.

const Clan := preload("res://scripts/clan.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
## Where the vault may stand, from the middle of the square: the first place nothing is in the way.
const VAULT_AT := [Vector2(-4, 3), Vector2(4, 3), Vector2(-4, -3), Vector2(4, -3), Vector2(-6, 0), Vector2(6, 0), Vector2(0, 6), Vector2(0, -6), Vector2(-7, 7), Vector2(7, 7), Vector2(-7, -7), Vector2(7, -7)]

var ow: Node
## The vault and the banner, as land entities (Overworld._collect_ents adds them).
var ents: Array = []
## Choosing where the clan's first land will be: what was chosen on the page, the square the hero is in, and why not there.
var planting := false
var draft := {}
var square: Array = []
var why := ""
var _key: Array = []
var _next := 0
var _ghost: MultiMeshInstance3D
var _ghost_mat: StandardMaterial3D


func _init(owner_world: Node) -> void:
	ow = owner_world


func load_saved() -> void:
	Run.data.clan = Clan.clean(Run.data.clan)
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


## Whether a land entity stays: wild things do not live inside a camp's fence.
func keep(e: Dictionary) -> bool:
	if not has() or not e.type in ["foe", "beast"] or not e.has("home") or not Clan.holds(state(), e.home.x, e.home.z, 1.5):
		return true
	if e.get("node") != null:
		(e.node as Node).queue_free()
		e.node = null
	return false


## Put the camp on the land, or take it off.
func _show() -> void:
	ents = []
	if not has() and ow.build == null:
		return
	var b: Variant = ow.builder()
	b.camp = Clan.camp(state()) if has() else []
	b.cord = Clan.CORDS[state().cord] if has() else b.cord
	b._rebuild()
	for p in b.camp:
		if p[0] in ["vault", "standard"]:
			var c: Vector2 = b.centre(p)
			var vault: bool = p[0] == "vault"
			ents.append({"id": "clan_" + p[0], "type": "clan_vault" if vault else "clan_banner", "label": "Clan vault" if vault else state().name,
				"pos": Vector3(c.x, b._base(p), c.y), "height": 1.9 if vault else 6.2, "node": null})
	ow._collect_ents()


## ---- Choosing the land


func start(name: String, mask: String, cord: String) -> void:
	draft = {"name": name, "mask": mask, "cord": cord}
	if ow.build != null:
		ow.build.active = false
		ow.build._show_ghost()
	planting = true
	_key = []
	tick()


func cancel() -> void:
	planting = false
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
	if not planting:
		return
	square = Clan.square_at(ow.hero_pos.x, ow.hero_pos.z)
	var key := square + [_gate()]
	# Trees and rocks arrive with their patch of land, so the same square is asked again now and then.
	if key == _key and Time.get_ticks_msec() < _next:
		return
	_next = Time.get_ticks_msec() + 700
	var was := why
	why = site_why(square)
	if key == _key and was == why:
		return
	_key = key
	_draw_ghost()


## "" when the square may be claimed, else why not.
func site_why(q: Array) -> String:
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


func prompt() -> String:
	return "PLANT BANNER" if why == "" else "BLOCKED"


func status() -> String:
	return "This land is free: plant your banner" if why == "" else why


## Plant the banner on the square the hero is in: the clan, its land and its camp, at once. Returns "" or why not.
func plant() -> String:
	var no := site_why(square)
	if no == "":
		var v := _vault_at(square)
		var id := me()
		no = Clan.act(Run.data.clan, {"do": "found", "by": id, "by_name": Run.data.pname, "name": draft.name, "mask": draft.mask, "cord": draft.cord,
			"square": square, "gate": _gate(), "vault_at": v}, now())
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


## Give the land up: the camp goes and the vault's goods come back to the bag. Returns "" or why not.
func leave() -> String:
	var held: Dictionary = (state().vault.items as Dictionary).duplicate() if has() else {}
	var no := Clan.act(Run.data.clan, {"do": "leave", "by": me()}, now())
	if no != "":
		return no
	for id in held:
		Run.add_mat(id, int(held[id]))
	_show()
	Run.save()
	return ""


## Move up to n of a material into the vault, or out of it. Returns "" or why not.
func move(id: String, n: int, inward: bool) -> String:
	if not has():
		return "You have no clan yet"
	if inward:
		n = mini(n, mini(Run.mat(id), maxi(Clan.room(state()) - Clan.stored(state()), 1)))
	else:
		n = mini(n, int(state().vault.items.get(id, 0)))
	var no := Clan.act(Run.data.clan, {"do": "put" if inward else "take", "by": me(), "id": id, "n": n}, now())
	if no == "":
		Run.add_mat(id, -n if inward else n)
		Run.save()
	return no


## ---- Drawing


## The camp as it would stand here, see-through: green when it may, red when not.
func _draw_ghost() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	var v := _vault_at(square)
	if v.is_empty():
		v = [int((square[0] + 0.5) * Clan.SQUARE) + 4, int((square[1] + 0.5) * Clan.SQUARE) + 3]
	var b: Variant = ow.builder()
	var xfs: Array = []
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
	_ghost_mat.albedo_color = Color(0.35, 1.0, 0.6, 0.4) if why == "" else Color(1.0, 0.3, 0.25, 0.4)  # after it is made: the cel look would grey it
	_ghost.material_override = _ghost_mat
	ow.add_child(_ghost)


## The clan's land on the map: its square in its cord's colour, and its name. `at` turns a place into a point on the map.
func draw_mark(h: WorldHud, at: Callable) -> void:
	for q in state().claims:
		var p0: Vector2 = at.call(q[0] * Clan.SQUARE, q[1] * Clan.SQUARE)
		var p1: Vector2 = at.call((q[0] + 1) * Clan.SQUARE, (q[1] + 1) * Clan.SQUARE)
		var c := (p0 + p1) * 0.5
		var r := maxf(absf(p1.x - p0.x) * 0.6, 7.0)
		h.draw_circle(c, r + 2.5, Color("#0D0F1A"))
		h.draw_circle(c, r, Clan.CORDS[state().cord])
		h._text(state().name, c + Vector2(0, r + 18.0), 15, Color("#EFE7D2"))

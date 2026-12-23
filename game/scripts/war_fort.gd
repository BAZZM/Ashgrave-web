extends RefCounted

## War's clans and forts on the land (war.gd holds it, and the land holds it as `build` so the building controls of
## home building work it): draws the forts of the rules (war_sim.gd) as batched boxes, the registry, sacks and tower
## shots, and turns the hero's building, storing and hacking into commands. It decides no rule itself.

const Sim := preload("res://scripts/war_sim.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Geo := preload("res://scripts/build_geo.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const REACH := 3.5
const TIER_MAT := {"timber": "wood", "stone": "wallstone", "iron": "iron"}
const TIER_THICK := {"timber": 0.3, "stone": 0.6, "iron": 0.45}
## The names a clan the hero founds takes, the first one free.
const CLAN_NAMES := ["Rooks", "Badgers", "Otters", "Stoats", "Herons", "Hares", "Adders", "Owls"]
## Commands whose refusal is told to the player.
const TOLD := ["clan_found", "clan_join", "clan_leave", "claim", "build", "take_down", "deposit", "withdraw", "make", "hit_piece", "loot"]

var war: RefCounted
var ow: Node
var sim: RefCounted
var me := ""
## The interface of overworld_build.gd that the HUD and the land use.
var active := false
var ORDER := ["wall", "gate", "tower", "workshop", "store", "banner", "tier"]
var PIECES := {"wall": {"short": "WALL"}, "gate": {"short": "GATE"}, "tower": {"short": "TOWER"}, "workshop": {"short": "WORKSHOP"},
	"store": {"short": "STORE"}, "banner": {"short": "BANNER"}, "tier": {"short": "TIMBER"}}
var ents: Array = []
var tier := "timber"
## Picking "tier" on the bar turns to the next tier and keeps the piece.
var pick := "wall":
	set(v):
		if v == "tier":
			tier = Rules.TIER_ORDER[(Rules.TIER_ORDER.find(tier) + 1) % Rules.TIER_ORDER.size()]
			PIECES.tier.short = String(Rules.TIERS[tier].label).to_upper()
		else:
			pick = v

var _root: Node3D
var _dirty := true
var _ghost: Node3D
var _ghost_key := ""
var _plan := {}
var _tracers: Array = []


func _init(the_war: RefCounted, hero_id: String) -> void:
	war = the_war
	ow = war.ow
	sim = war.sim
	me = hero_id
	var at := _ground(Vector2i(sim.registry.x, sim.registry.z))
	var desk := Node3D.new()
	desk.position = at
	ow.add_child(desk)
	var post := BoxMesh.new()
	post.size = Vector3(0.9, 1.1, 0.6)
	Kit._part(desk, post, Vector3(0, 0.55, 0), Geo.mat("plank"))
	var book := BoxMesh.new()
	book.size = Vector3(0.7, 0.08, 0.45)
	Kit._part(desk, book, Vector3(0, 1.16, 0), Geo.mat("cloth_red"), Vector3(0.25, 0, 0))
	ow._remote["war_registry"] = {"id": "war_registry", "type": "node", "pos": at, "label": "Clan registry", "height": 2.0, "node": desk}


# ---------------------------------------------------------------- what the land and the HUD ask

func floor_top(_x: float, _z: float) -> float:
	return -INF


func blocks(_x: float, _z: float, _tall_only := false) -> bool:
	return false


## Forts stop people by the rules (war_sim.gd), not as solids of the land.
func solids_near(_x: float, _z: float) -> Array:
	return []


## A click with the mouse is the PLACE button's, not a spot on the ground.
func press(_pos: Vector2) -> bool:
	return false


func choose(id: String) -> void:
	pick = id


## The bar's pieces, in order.
func order() -> Array:
	return ORDER


func can_build() -> bool:
	return sim.players.has(me) and sim.players[me].clan != ""


func toggle() -> void:
	active = not active and can_build()
	if active:
		Run.captions.append("Building: pick a piece and its tier, then PLACE in front of you. Pieces are paid for from your bag, then the clan store."
			if not sim.fort_of(me).is_empty() else "Plant your clan's banner on open ground outside Ballusbag: it claims a circle 20 metres across for the fort.")
	tick()


func prompt() -> String:
	return "PLACE" if _plan.get("why", "x") == "" else "BLOCKED"


func status() -> String:
	if _plan.is_empty():
		return ""
	var label := "%s %s" % [Rules.TIERS[_plan.tier].label, String(Rules.PIECES[_plan.k].label).to_lower()]
	if _plan.why != "":
		return "%s: %s" % [label, _plan.why]
	return "%s: %s" % [label, Sim.cost_text(Sim.cost_of(_plan.k, _plan.tier))]


## The plan for PLACE: the banner while the clan has no fort, else the picked piece in front of the hero.
func plan() -> Dictionary:
	var fwd := Vector3(-sin(ow.hero_yaw), 0, -cos(ow.hero_yaw))
	var t: Vector3 = ow.hero_pos + fwd * REACH
	var f: Dictionary = sim.fort_of(me)
	if f.is_empty():
		var x := roundi(t.x * 100.0)
		var z := roundi(t.z * 100.0)
		return {"k": "banner", "tier": "timber", "claim": true, "x": x, "z": z, "why": sim.claim_why(me, x, z),
			"boxes": piece_boxes("banner", "timber", Vector2(t.x, t.z), false, true)}
	if pick == "banner":
		return {"k": "banner", "tier": tier, "a": 0, "b": 0, "c": 0, "why": sim.build_why(me, "banner", tier, 0, 0, 0),
			"boxes": piece_boxes("banner", tier, Vector2(f.x, f.z) * 0.01, false, true)}
	var kind := String(Rules.PIECES[pick].kind)
	var g := Geo.target(kind, t, ow.hero_yaw)
	return {"k": pick, "tier": tier, "a": g[0], "b": g[1], "c": g[2], "why": sim.build_why(me, pick, tier, g[0], g[1], g[2]),
		"boxes": piece_boxes(pick, tier, Geo.centre(kind, g[0], g[1], g[2]), g[2] != 0, true)}


func place() -> void:
	if _plan.is_empty():
		return
	if _plan.has("claim"):
		war._send({"c": "claim", "x": _plan.x, "z": _plan.z})
	else:
		war._send({"c": "build", "k": _plan.k, "tier": _plan.tier, "a": _plan.a, "b": _plan.b, "o": _plan.c})
	Sfx.ui("ui_click" if _plan.why == "" else "ui_close")


## Asked by the camera (overworld_terrain.gd clear_line), as of home building: how far it sees before a piece of the
## fort. Forts are open ground to it. Without this the call failed and the camera sat on the hero's shoulders.
func sight(_a: Vector2, _b: Vector2, _over: float) -> float:
	return 1.0


## Take down the clan's piece nearest the spot in front of the hero.
func remove() -> void:
	var f: Dictionary = sim.fort_of(me)
	var fwd := Vector3(-sin(ow.hero_yaw), 0, -cos(ow.hero_yaw))
	var t := Vector2(ow.hero_pos.x + fwd.x * REACH, ow.hero_pos.z + fwd.z * REACH) * 100.0
	var best := ""
	var bd := 300.0
	if not f.is_empty():
		for slot: String in f.pieces:
			var at: Dictionary = Sim.piece_at(f, f.pieces[slot])
			var d := t.distance_to(Vector2(at.x, at.z))
			if d < bd and slot != "banner":
				bd = d
				best = slot
	if best == "":
		Run.captions.append("Nothing of your clan's to take down here.")
	else:
		war._send({"c": "take_down", "n": best})
	Sfx.ui("ui_close")


## Once a rules tick: the ghost of the piece to place.
func tick() -> void:
	if active and not can_build():
		active = false
	_plan = plan() if active else {}
	var key := "%s%s%s%s%s%s" % [_plan.get("k", ""), _plan.get("tier", ""), _plan.get("a", _plan.get("x", 0)), _plan.get("b", _plan.get("z", 0)),
		_plan.get("c", 0), _plan.get("why", "") == ""] if active else ""
	if key == _ghost_key:
		return
	_ghost_key = key
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	if active:
		_ghost = Geo.ghost(ow, _plan.boxes, _plan.why == "")


# ---------------------------------------------------------------- the action button

## What the action button does by the hero now, or "" (then war.gd offers the bank or a node).
func action() -> String:
	if active:
		return prompt()
	var p: Dictionary = sim.players[me]
	if p.clan == "" and sim.at_registry(me):
		var inviter := _invited_by()
		return "JOIN " + String(sim.clans[inviter].name).to_upper() if inviter != "" else "FOUND A CLAN"
	if sim.sack_near(me) != "":
		return "LOOT"
	var f: Dictionary = sim.fort_of(me)
	if not f.is_empty():
		if sim.own_piece_near(me, "store") != "" and sim.bag_count(me) > 0:
			return "STORE"
		var shop: String = sim.own_piece_near(me, "workshop")
		if shop != "" and not f.pieces[shop].has("job") and Sim.have([f.store], "log") > 0:
			return "MAKE ARROWS"
	var near: Array = sim.piece_near(me, false, Rules.HIT.reach)
	if not near.is_empty():
		return "HACK" if int(Rules.DAMAGE.hand[sim.forts[near[0]].pieces[near[1]].tier]) > 0 else "TOO TOUGH"
	return ""


func act(what: String) -> void:
	if what == "PLACE" or what == "BLOCKED":
		place()
	elif what == "FOUND A CLAN":
		var taken: Array = []
		for cid: String in sim.clans:
			taken.append(sim.clans[cid].name)
		for n: String in CLAN_NAMES:
			if not taken.has(n):
				war._send({"c": "clan_found", "name": n})
				return
		war._send({"c": "clan_found", "name": "Clan %d" % (sim.clans.size() + 1)})
	elif what.begins_with("JOIN "):
		war._send({"c": "clan_join", "clan": _invited_by()})
	elif what == "LOOT":
		war._send({"c": "loot", "n": sim.sack_near(me)})
	elif what == "STORE":
		war._send({"c": "deposit"})
	elif what == "MAKE ARROWS":
		war._send({"c": "make", "item": "arrow"})
	elif what == "HACK":
		var near: Array = sim.piece_near(me, false, Rules.HIT.reach)
		if not near.is_empty() and sim.tick >= int(sim.players[me].swing):
			war._send({"c": "hit_piece", "clan": near[0], "n": near[1], "how": "hand"})


func _invited_by() -> String:
	var ids: Array = sim.clans.keys()
	ids.sort()
	for cid: String in ids:
		if sim.clans[cid].invites.has(me):
			return cid
	return ""


# ---------------------------------------------------------------- events, drawing

func event(e: Dictionary) -> void:
	match e.e:
		"claimed", "built", "piece_gone", "fort_fell", "sack", "sack_gone", "clan_ended":
			_dirty = true
		"shot":
			_tracer(e)
	var mine: bool = e.get("p", "") == me
	var my_clan: bool = sim.players.has(me) and sim.players[me].clan != "" and e.get("clan", "") == sim.players[me].clan
	match e.e:
		"refused":
			if mine and TOLD.has(e.c) and e.why != "Too soon":
				Run.captions.append(String(e.why) + ".")
		"clan_founded":
			if mine:
				Run.captions.append("You founded the %s. Gather logs, then BUILD to plant your banner outside the town." % e.name)
		"clan_joined":
			if mine:
				Run.captions.append("You joined the %s." % sim.clans[e.clan].name)
		"claimed":
			if my_clan:
				Run.captions.append("The banner is up. Build a store first: it holds the clan's materials and pays the banner's upkeep.")
		"built":
			if mine:
				Run.xp_log.append("Built: %s %s" % [Rules.TIERS[e.tier].label, String(Rules.PIECES[e.k].label).to_lower()])
		"deposited":
			if mine:
				Run.xp_log.append("Stored %d" % _total(e.items))
		"made":
			if my_clan:
				Run.xp_log.append("Made: %d arrows" % _total(e.items))
		"looted":
			if mine:
				Run.xp_log.append("Looted %d" % _total(e.items))
		"upkeep":
			if my_clan and not e.paid:
				Run.captions.append("The banner's upkeep was not paid (%s in the store): the fort is decaying." % Sim.cost_text(e.items))
		"fort_fell":
			if my_clan:
				Run.captions.append("Your clan's fort has fallen.")


func _total(items: Dictionary) -> int:
	var n := 0
	for m in items:
		n += int(items[m])
	return n


## Once a frame: rebuild the forts when they changed, fade the tower shots.
func frame(delta: float) -> void:
	if _dirty:
		_dirty = false
		_rebuild()
	for i in range(_tracers.size() - 1, -1, -1):
		_tracers[i][1] -= delta
		if _tracers[i][1] <= 0.0:
			(_tracers[i][0] as Node).queue_free()
			_tracers.remove_at(i)


func _ground(cm: Vector2i) -> Vector3:
	return Vector3(cm.x * 0.01, Land.height(cm.x * 0.01, cm.y * 0.01), cm.y * 0.01)


## The boxes of a piece whose middle is c (metres). own: the hero's clan's (its banner is green, the others red).
static func piece_boxes(k: String, tr: String, c: Vector2, turned: bool, own: bool) -> Array:
	var kind := String(Rules.PIECES[k].kind)
	var hs := Geo.heights(Geo.foot("prop" if kind == "banner" else kind, c, turned))
	var b := hs.y
	var bury := b - (hs.x - 0.3)
	var mat: String = TIER_MAT[tr]
	var out: Array = []
	match k:
		"wall":
			out = Geo.wall_boxes(mat, c, b, hs.x, TIER_THICK[tr], turned, 3.4)
		"gate":
			out = Geo.door_boxes(mat, c, b, hs.x, turned)
			out.append(Geo.box("dark", Vector3(c.x, b + 1.2, c.y), Vector3(1.3, 2.4, 0.12), PI * 0.5 if turned else 0.0))
		"tower":
			out.append(Geo.box(mat, Vector3(c.x, b - bury + (6.0 + bury) * 0.5, c.y), Vector3(3.0, 6.0 + bury, 3.0)))
			out.append(Geo.box(mat, Vector3(c.x, b + 6.3, c.y), Vector3(3.7, 0.6, 3.7)))
		"workshop":
			out.append(Geo.box(mat, Vector3(c.x, b - bury + (2.4 + bury) * 0.5, c.y), Vector3(3.2, 2.4 + bury, 3.2)))
			for side: float in [-1.0, 1.0]:
				out.append(Geo.box("thatch", Vector3(c.x, b + 2.95, c.y + side * 0.9), Vector3(3.8, 0.22, 2.2), 0.0, side * 0.55))
		"store":
			out.append(Geo.box(mat, Vector3(c.x, b - bury + (1.8 + bury) * 0.5, c.y), Vector3(3.2, 1.8 + bury, 3.2)))
			out.append(Geo.box("plank", Vector3(c.x, b + 1.9, c.y), Vector3(3.4, 0.2, 3.4)))
		"banner":
			out = Geo.banner_boxes("cloth_own" if own else "cloth_red", c, b, 0)
			if tr != "timber":
				out.append(Geo.box(mat, Vector3(c.x, b + 0.3, c.y), Vector3(0.9, 0.6, 0.9)))
	return out


## Every fort's boxes in one MultiMesh per material, a ring of posts on each claim's edge, and the things with names.
func _rebuild() -> void:
	if _root != null:
		_root.queue_free()
	_root = Node3D.new()
	ow.add_child(_root)
	for key: String in ow._remote.keys():
		if key.begins_with("f:") or key.begins_with("s:"):
			ow._remote.erase(key)
	var my_clan: String = sim.players[me].clan if sim.players.has(me) else ""
	var all: Array = []
	for clan: String in sim.forts:
		var f: Dictionary = sim.forts[clan]
		for slot: String in f.pieces:
			var pc: Dictionary = f.pieces[slot]
			var at: Dictionary = Sim.piece_at(f, pc)
			all.append_array(piece_boxes(pc.k, pc.tier, Vector2(at.x, at.z) * 0.01, int(pc.c) != 0, clan == my_clan))
		for i in 16:
			var q := Vector2(f.x, f.z) * 0.01 + Vector2.from_angle(i * TAU / 16.0) * (int(f.r) * 0.01)
			all.append(Geo.box("wood", Vector3(q.x, Land.height(q.x, q.y) + 0.35, q.y), Vector3(0.16, 0.9, 0.16)))
		var pos := _ground(Vector2i(f.x, f.z))
		ow._remote["f:" + clan] = {"id": "f:" + clan, "type": "node", "pos": pos, "label": String(sim.clans[clan].name), "height": 4.2, "node": null}
	for sid: String in sim.sacks:
		var at2 := _ground(Vector2i(sim.sacks[sid].x, sim.sacks[sid].z))
		all.append(Geo.box("plank", at2 + Vector3(0, 0.3, 0), Vector3(0.8, 0.6, 0.6), 0.6))
		ow._remote["s:" + sid] = {"id": "s:" + sid, "type": "node", "pos": at2, "label": "Grave sack" if sim.sacks[sid].has("g") else "Sack", "height": 1.4, "node": null}
	Geo.batch(_root, all)
	ow._collect_ents()


## A tower's shot: a thin bright line from its top to the player, gone in a moment.
func _tracer(e: Dictionary) -> void:
	if not (sim.forts.has(e.clan) and sim.forts[e.clan].pieces.has(e.n) and sim.players.has(e.p)) or _tracers.size() > 12:
		return
	var at: Dictionary = Sim.piece_at(sim.forts[e.clan], sim.forts[e.clan].pieces[e.n])
	var from := _ground(Vector2i(at.x, at.z)) + Vector3(0, 6.6, 0)
	var to := _ground(Vector2i(sim.players[e.p].x, sim.players[e.p].z)) + Vector3(0, 1.2, 0)
	if from.distance_to(to) < 0.5:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.mesh("block")
	mi.material_override = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": Color(1.0, 0.9, 0.55)}, "war|tracer")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ow.add_child(mi)
	mi.look_at_from_position((from + to) * 0.5, to, Vector3.UP if absf((to - from).normalized().y) < 0.95 else Vector3.RIGHT)
	mi.scale = Vector3(0.05, 0.05, from.distance_to(to))
	_tracers.append([mi, 0.18])


## The clan's line under the HUD's War line, and a health bar over each damaged piece near the hero.
func draw_hud(h: WorldHud, at: Vector2) -> void:
	if not sim.players.has(me):
		return
	var p: Dictionary = sim.players[me]
	if p.clan == "":
		h._text("No clan: found one at the clan registry in Ballusbag (%d garlic)" % Rules.CLAN.found_cost, at, 16, Color(1, 1, 1, 0.7), false)
	else:
		var text := "%s (%d of %d)" % [sim.clans[p.clan].name, sim.clans[p.clan].members.size(), Rules.CLAN.cap]
		var f: Dictionary = sim.fort_of(me)
		if f.is_empty():
			text += "     No fort: BUILD plants the banner (%s)" % Sim.cost_text(Sim.cost_of("banner", "timber"))
		else:
			text += "     Upkeep %s in %d min     Store: %s" % [Sim.cost_text(sim.upkeep_of(f)), ceili(maxi(int(f.due) - sim.tick, 0) * Sim.TICK / 60.0),
				Sim.cost_text(f.store) if not f.store.is_empty() else "empty"]
		h._text(text, at, 16, Color(1, 1, 1, 0.8), false)
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	for clan: String in sim.forts:
		var f: Dictionary = sim.forts[clan]
		if here.distance_to(Vector2(f.x, f.z) * 0.01) > 45.0:
			continue
		for slot: String in f.pieces:
			var pc: Dictionary = f.pieces[slot]
			var full: int = Sim.hp_max(pc.k, pc.tier)
			if int(pc.hp) >= full:
				continue
			var c: Dictionary = Sim.piece_at(f, pc)
			var wp := _ground(Vector2i(c.x, c.z)) + Vector3(0, 3.9, 0)
			if ow.cam.is_position_behind(wp):
				continue
			var sp: Vector2 = ow.cam.unproject_position(wp)
			h.draw_rect(Rect2(sp.x - 23, sp.y - 4, 46, 8), Color(0, 0, 0, 0.6))
			h.draw_rect(Rect2(sp.x - 21, sp.y - 2, 42.0 * int(pc.hp) / full, 4), Color(0.9, 0.3, 0.2) if int(pc.hp) * 3 < full else Color(0.95, 0.8, 0.3))

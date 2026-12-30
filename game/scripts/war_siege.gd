extends RefCounted

## War's cannons on the land (war.gd holds it): draws the cannons of the rules (war_sim.gd) as boxes, their shots in
## the air and a puff where they land, and gives the hero the workshop's and a cannon's buttons. It decides no rule.

const Sim := preload("res://scripts/war_sim.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Geo := preload("res://scripts/build_geo.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
## Commands whose refusal is told to the player.
const TOLD := ["load", "assemble", "cannon_push", "cannon_aim", "cannon_load", "cannon_fire", "hit_cannon"]
const ROW := Vector2(372, 36)

var war: RefCounted
var ow: Overworld
var sim: RefCounted
var me := ""

## cannon id -> {node, barrel, was: Vector2i, yaw}
var _guns := {}
## shot id -> {node, e (the cannon_fired event)}
var _balls := {}
var _puffs: Array = []
var _mark: MeshInstance3D
## How far the hero aims a mortar, in centimetres.
var _far := 1500
var _rows: Array = []


func _init(the_war: RefCounted, hero_id: String) -> void:
	war = the_war
	ow = war.ow
	sim = war.sim
	me = hero_id


# ---------------------------------------------------------------- the action button and the buttons

## What the action button does by a cannon, or "" (then war.gd asks the fort).
func action() -> String:
	if not sim.players.has(me):
		return ""
	if sim.players[me].grip != "":
		return "LET GO"
	var cid: String = sim.cannon_near(me)
	if cid == "":
		return ""
	return "FIRE" if sim.cannons[cid].aimed else "PUSH"


func act(what: String) -> void:
	var cid: String = sim.cannon_near(me)
	match what:
		"LET GO":
			war._send({"c": "cannon_push", "on": false})
		"PUSH":
			war._send({"c": "cannon_push", "n": cid, "on": true})
		"FIRE":
			war._send({"c": "cannon_fire", "n": cid})
		"LOAD":
			war._send({"c": "cannon_load", "n": cid})
		"AIM", "NEARER", "FARTHER":
			_aim(cid, what)
		"HACK IT":
			if sim.tick >= int(sim.players[me].swing):
				war._send({"c": "hit_cannon", "n": cid})
		_:
			var parts := what.split(":")
			if parts[0] == "make":
				war._send({"c": "make", "item": parts[1]})
			elif parts.size() == 2:
				war._send({"c": parts[0], "k": parts[1]})


## Aim the cannon the way the hero faces: a light cannon as far as it throws (its shot stops at the first piece in the
## way), a mortar `_far` away.
func _aim(cid: String, what: String) -> void:
	if not sim.cannons.has(cid):
		return
	var cn: Dictionary = sim.cannons[cid]
	var kind: Dictionary = Rules.CANNONS[cn.k]
	if what == "NEARER":
		_far -= 200
	elif what == "FARTHER":
		_far += 200
	_far = clampi(_far, int(kind.near), int(kind.range))
	var d: int = _far if bool(kind.arc) else int(kind.range) - 20
	var fwd := Vector2(-sin(ow.hero_yaw), -cos(ow.hero_yaw))
	war._send({"c": "cannon_aim", "n": cid, "x": int(cn.x) + roundi(fwd.x * d), "z": int(cn.z) + roundi(fwd.y * d)})


## The buttons shown now: [[label, what act() takes, lit]].
func _buttons() -> Array:
	var out: Array = []
	if not sim.players.has(me) or ow.hud.screen != "":
		return out
	var p: Dictionary = sim.players[me]
	var cid: String = sim.cannon_near(me)
	if cid != "":
		var cn: Dictionary = sim.cannons[cid]
		out.append(["LET GO", "LET GO", true] if p.grip != "" else ["PUSH", "PUSH", false])
		out.append(["LOAD POWDER AND SHOT", "LOAD", int(p.bag.get("powder", 0)) + Sim.have([p.bag], "stone_shot") + Sim.have([p.bag], "iron_shot") > 0])
		out.append(["AIM WHERE YOU FACE", "AIM", not cn.aimed])
		if bool(Rules.CANNONS[cn.k].arc):
			out.append(["NEARER", "NEARER", false])
			out.append(["FARTHER", "FARTHER", false])
		out.append(["FIRE", "FIRE", sim.fire_why(me, cid) == ""])
		if cn.clan != p.clan or p.clan == "":
			out.append(["HACK IT", "HACK IT", false])
		return out
	var f: Dictionary = sim.fort_of(me)
	var shop: String = "" if f.is_empty() else sim.own_piece_near(me, "workshop")
	if shop == "" or f.pieces[shop].has("job"):
		return out
	for item: String in Rules.RECIPE_ORDER:
		var r: Dictionary = Rules.RECIPES[item]
		out.append(["%s (%s)" % [String(r.label).to_upper(), Sim.cost_text(r["in"])], "make:" + item, sim._take(r["in"], [f.store], true)])
	for k: String in Rules.CANNON_ORDER:
		var c: Dictionary = Rules.CANNONS[k]
		if sim._take(c.parts, [f.pieces[shop].get("parts", {})], true):
			out.append(["ASSEMBLE %s (%d MIN)" % [String(c.label).to_upper(), ceili(sim.assemble_ticks * Sim.TICK / 60.0)], "assemble:" + k, true])
		else:
			out.append(["LOAD PARTS: %s (%s)" % [String(c.label).to_upper(), Sim.cost_text(c.parts)], "load:" + k, sim._take(c.parts, sim._pools(p, f), true)])
	return out


func _rect(i: int) -> Rect2:
	return Rect2(Vector2(56 + (i % 2) * (ROW.x + 8), 196 + (i / 2) * (ROW.y + 6)), ROW)


func draw_hud(h: WorldHud) -> void:
	_rows = _buttons()
	for i in _rows.size():
		h._box(_rect(i), bool(_rows[i][2]))
		h._text(String(_rows[i][0]), _rect(i).get_center() + Vector2(0, 6), 15, Color.WHITE if bool(_rows[i][2]) else Color(1, 1, 1, 0.6), true, ROW.x - 12)
	if not sim.players.has(me):
		return
	var line := ""
	var cid: String = sim.cannon_near(me)
	var f: Dictionary = sim.fort_of(me)
	if cid != "":
		var cn: Dictionary = sim.cannons[cid]
		var kind: Dictionary = Rules.CANNONS[cn.k]
		var why: String = sim.fire_why(me, cid)
		line = "%s     Health %d of %d     Powder %d     Shot %d     %s" % [kind.label, cn.hp, kind.hp, sim.ammo(cid, me, "powder"),
			sim.ammo(cid, me, "stone_shot") + sim.ammo(cid, me, "iron_shot"), "Ready" if why == "" else ("Reloading" if why == "Too soon" else why)]
	elif not f.is_empty() and sim.own_piece_near(me, "workshop") != "":
		var pc: Dictionary = f.pieces[sim.own_piece_near(me, "workshop")]
		if pc.has("job"):
			var name: String = Rules.CANNONS[pc.job.item].label if pc.job.has("cannon") else Rules.RECIPES[pc.job.item].label
			line = "Workshop: making %s, %d s left" % [name.to_lower(), ceili(int(pc.job.left) * Sim.TICK)]
		elif not pc.get("parts", {}).is_empty():
			line = "Workshop holds %s" % Sim.cost_text(pc.parts)
	if line != "":
		h._text(line, Vector2(58, 184), 16, Color(1, 1, 1, 0.85), false)


func press(h: WorldHud, pos: Vector2) -> bool:
	for i in _rows.size():
		if h._tap(_rect(i), 6.0).has_point(pos):
			act(String(_rows[i][1]))
			Sfx.ui("ui_click")
			return true
	return false


# ---------------------------------------------------------------- events, drawing

## Before a rules tick: where the cannons are, to ease from.
func tick() -> void:
	for cid: String in _guns:
		if sim.cannons.has(cid):
			_guns[cid].was = Vector2i(sim.cannons[cid].x, sim.cannons[cid].z)


func event(e: Dictionary) -> void:
	var mine: bool = e.get("p", "") == me
	match e.e:
		"refused":
			if mine and TOLD.has(e.c) and e.why != "Too soon":
				Run.captions.append(String(e.why) + ".")
		"keg":
			if mine:
				Run.captions.append("A powder keg in the pyre salt: %d powder." % e.powder)
		"parts_loaded":
			if mine:
				Run.xp_log.append("Loaded: %s" % Sim.cost_text(e.items))
		"assemble_begun":
			if mine:
				Run.captions.append("The workshop is making a %s. Guard it: if the workshop breaks, the parts are anyone's." % String(Rules.CANNONS[e.k].label).to_lower())
		"cannon_made":
			if sim.players.has(me) and sim.players[me].clan == e.clan:
				Run.captions.append("Your clan's %s is ready by the workshop. Load it with powder and shot, push it, aim it, fire it." % String(Rules.CANNONS[e.k].label).to_lower())
		"cannon_loaded":
			if mine:
				Run.xp_log.append("Loaded: %s" % Sim.cost_text(e.items))
		"cannon_fired":
			_fired(e)
		"ball_hit":
			_balls_end(int(e.id))
			_puff(_ground(Vector2i(e.x, e.z)) + Vector3(0, 1.0, 0), 2.2)
			if _near(Vector2i(e.x, e.z), 60.0):
				ow.sfx.play("wall_fall" if int(e.dmg) > 0 else "land_heavy", -4.0)
			if e.by == me and e.slot != "" and int(e.dmg) == 0:
				Run.captions.append("The shot does nothing to %s. Only a heavy mortar breaks iron." % String(Rules.TIERS[e.tier].label).to_lower())
		"cannon_gone":
			_puff(_ground(Vector2i(e.x, e.z)) + Vector3(0, 0.8, 0), 1.6)


func _near(cm: Vector2i, metres: float) -> bool:
	return Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(Vector2(cm) * 0.01) < metres


func _ground(cm: Vector2i) -> Vector3:
	return Vector3(cm.x * 0.01, Land.height(cm.x * 0.01, cm.y * 0.01), cm.y * 0.01)


func _fired(e: Dictionary) -> void:
	var from := _ground(Vector2i(e.x0, e.z0)) + Vector3(0, 1.0, 0)
	_puff(from, 1.0)
	if _near(Vector2i(e.x0, e.z0), 80.0):
		ow.sfx.play("cannon", -2.0)
	if _balls.size() > 16:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.mesh("block")
	mi.material_override = Geo.mat("dark")
	mi.scale = Vector3.ONE * (0.42 if e.k == "mortar" else 0.28)
	mi.position = from
	ow.add_child(mi)
	_balls[int(e.id)] = {"node": mi, "e": e, "from": from, "to": _ground(Vector2i(e.x, e.z)) + Vector3(0, 0.8, 0)}


func _balls_end(id: int) -> void:
	if _balls.has(id):
		(_balls[id].node as Node).queue_free()
		_balls.erase(id)


## A pale block that swells and is gone: smoke at the muzzle, dust where a shot lands.
func _puff(at: Vector3, size: float) -> void:
	if _puffs.size() > 10:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.mesh("block")
	mi.material_override = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
		"albedo_color": Color(0.82, 0.8, 0.76, 0.5)}, "war|puff")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	mi.scale = Vector3.ONE * size * 0.3
	ow.add_child(mi)
	_puffs.append([mi, 0.0, size])


## Once a frame: the cannons eased between two ticks, the shots along their arcs, the puffs.
func frame(delta: float) -> void:
	var k: float = war.tick_part()
	var changed := false
	for cid: String in sim.cannons:
		var cn: Dictionary = sim.cannons[cid]
		if not _guns.has(cid):
			_guns[cid] = _build(cid, cn)
			changed = true
		var g: Dictionary = _guns[cid]
		var now := Vector2i(cn.x, cn.z)
		var pos := _ground(Vector2i(Vector2(g.was).lerp(Vector2(now), k).round()))
		var face := Vector2(now - g.was)
		if cn.aimed:
			face = Vector2(int(cn.ax) - now.x, int(cn.az) - now.y)
		if face.length() > 1.0:
			g.yaw = atan2(-face.x, -face.y)
		var root: Node3D = g.node
		root.position = pos
		root.rotation.y = lerp_angle(root.rotation.y, g.yaw, minf(delta * 8.0, 1.0))
		ow._remote["k:" + cid].pos = pos
	for cid: String in _guns.keys():
		if not sim.cannons.has(cid):
			(_guns[cid].node as Node).queue_free()
			_guns.erase(cid)
			ow._remote.erase("k:" + cid)
			changed = true
	if changed:
		ow._collect_ents()
	for id: int in _balls.keys():
		var b: Dictionary = _balls[id]
		var f := clampf((sim.tick + k - int(b.e.t)) / maxf(float(b.e.fly), 1.0), 0.0, 1.0)
		var span: float = b.from.distance_to(b.to)
		var rise: float = span * 0.4 if b.e.k == "mortar" else 0.4 + span * 0.03
		(b.node as Node3D).position = b.from.lerp(b.to, f) + Vector3(0, rise * 4.0 * f * (1.0 - f), 0)
		if sim.tick > int(b.e.lands) + 2:
			_balls_end(id)
	for i in range(_puffs.size() - 1, -1, -1):
		_puffs[i][1] += delta
		var t: float = _puffs[i][1] / 0.5
		(_puffs[i][0] as Node3D).scale = Vector3.ONE * float(_puffs[i][2]) * (0.3 + 0.7 * minf(t, 1.0))
		if t >= 1.0:
			(_puffs[i][0] as Node).queue_free()
			_puffs.remove_at(i)
	_show_mark()


## A red slab where the shot of the cannon by the hero would land.
func _show_mark() -> void:
	var cid: String = sim.cannon_near(me) if sim.players.has(me) else ""
	var on: bool = cid != "" and bool(sim.cannons[cid].aimed)
	if _mark == null:
		if not on:
			return
		_mark = MeshInstance3D.new()
		_mark.mesh = Kit.mesh("block")
		_mark.material_override = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
			"albedo_color": Color(1.0, 0.3, 0.25, 0.55)}, "war|aim")
		_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark.scale = Vector3(1.2, 0.12, 1.2)
		ow.add_child(_mark)
	_mark.visible = on
	if on:
		var hit: Dictionary = sim.cannon_trace(cid, sim.cannons[cid].ax, sim.cannons[cid].az)
		_mark.position = _ground(Vector2i(hit.x, hit.z)) + Vector3(0, 0.1 if hit.slot == "" else 1.6, 0)


## A cannon of boxes: a carriage on two wheels and a barrel; the mortar is squat and points up.
func _build(cid: String, cn: Dictionary) -> Dictionary:
	var root := Node3D.new()
	var block := Kit.mesh("block")
	var mortar: bool = cn.k == "mortar"
	Kit._part(root, block, Vector3(0, 0.45, 0.1), Geo.mat("wood"), Vector3.ZERO, Vector3(1.2, 0.3, 1.2) if mortar else Vector3(0.7, 0.3, 1.5))
	for side: float in [-1.0, 1.0]:
		Kit._part(root, block, Vector3(side * (0.7 if mortar else 0.48), 0.4, 0.0), Geo.mat("dark"), Vector3.ZERO, Vector3(0.14, 0.8, 0.8))
	if mortar:
		Kit._part(root, block, Vector3(0, 0.95, -0.1), Geo.mat("iron"), Vector3(55, 0, 0), Vector3(0.62, 0.62, 0.95))
	else:
		Kit._part(root, block, Vector3(0, 0.82, -0.35), Geo.mat("iron"), Vector3(6, 0, 0), Vector3(0.3, 0.3, 1.7))
	ow.add_child(root)
	var pos := _ground(Vector2i(cn.x, cn.z))
	root.position = pos
	ow._remote["k:" + cid] = {"id": "k:" + cid, "type": "node", "pos": pos, "label": String(Rules.CANNONS[cn.k].label), "height": 1.9, "node": root}
	return {"node": root, "was": Vector2i(cn.x, cn.z), "yaw": 0.0}

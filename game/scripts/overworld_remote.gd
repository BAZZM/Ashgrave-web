extends Node

var ow: Overworld
var _pub_t := 0.0
var _pvp_ask_t := 0.0
var _was_moving := false

## A remote player further than this from where we show them is moved there at once, not eased. A
## sprint on a road is 15 u/s and a dash adds 4.5, so 2 seconds of that and a late packet fit.
const SNAP_DIST := 30.0
const PUBLISH_FAST := 0.3
const PUBLISH_SLOW := 1.5
const MOVING_SPEED := 0.3


func _init(owner_world: Overworld) -> void:
	ow = owner_world


func _publish(delta: float) -> void:
	_pub_t -= delta / maxf(Engine.time_scale, 0.05)
	if not ow.started:
		return
	# Keyed on how the hero is actually moving (a dash, or a slide after the stick is let go,
	# counts), so a wait set while standing still ends as soon as the hero moves. One more packet
	# goes out soon after the hero comes to rest.
	var arms: RefCounted = ow.shots
	if arms != null and not arms.told.is_empty():
		_pub_t = 0.0  # a shot is told at once
	var moving: bool = arms != null and arms.held >= 0.0 or ow.mover.speed() > MOVING_SPEED or ow.mover.dashing() or ow.mover.airborne() or ow.stick.length() > 0.1 or ow._bot != ""
	if moving or _was_moving:
		_pub_t = minf(_pub_t, PUBLISH_FAST)
	_was_moving = moving
	if _pub_t > 0.0:
		return
	_pub_t = PUBLISH_FAST if moving else PUBLISH_SLOW
	Online.publish_state(_my_state())


func _tick_remote(delta: float) -> void:
	var changed := false
	for id in Online.players:
		var p: Dictionary = Online.players[id]
		if p.get("tw", false) or not p.has("x") or not p.has("z"):
			continue
		var target := Vector3(float(p.x), 0, float(p.z))
		target.y = Land.walk_height(target.x, target.z)
		if not ow._remote.has(id):
			if target.distance_to(ow.hero_pos) > 95.0:
				continue
			var v := FighterVisual.add_player(ow)
			v.position = target
			ow._remote[id] = {"id": id, "type": "player", "pos": target, "node": v, "label": "", "height": 2.4, "eq": ""}
			changed = true
		var e: Dictionary = ow._remote[id]
		var eq_key := JSON.stringify(p.get("eq", {})) + str(p.get("up", 0)) + "/" + str(p.get("ke", 0))
		if e.eq != eq_key and p.get("eq") is Dictionary:
			e.eq = eq_key
			var eq: Dictionary = Items.STARTING.duplicate()
			for slot in eq:
				var item := String((p.eq as Dictionary).get(slot, eq[slot]))
				if item == "" or (Items.exists(item) and Items.slot_of(item) == slot):
					eq[slot] = item
			var c := Items.hero_look(eq, {eq.weapon: int(p.get("up", 0))})
			c["eq"] = eq  # a rig maps gear by item; the primitive figure ignores it
			c["lvl"] = int(p.get("up", 0))
			c["edge"] = int(p.get("ke", 0))  # their blade's honed edge: seen in its steel
			(e.node as FighterVisual).configure(c)
		e.label = "%s  Lv %d  (%d-%d)" % [String(p.get("n", "?")).left(16), int(p.get("cl", 1)), int(p.get("w", 0)), int(p.get("l", 0))]
		e.busy = p.get("d", false)
		e.zone = p.get("zone", false)
		var node: FighterVisual = e.node
		if node.get_parent() != ow:
			continue
		var gap := Vector3(target.x - e.pos.x, 0, target.z - e.pos.z)
		if gap.length() > SNAP_DIST:
			e.pos = target
		elif gap.length() > 0.05:
			e.pos += gap * minf(delta * 7.0, 1.0)
		# "h": feet height above the ground while jumping (Build 23 on; older builds never send it).
		e.lift = lerpf(float(e.get("lift", 0.0)), maxf(float(p.get("h", 0.0)), 0.0), minf(delta * 7.0, 1.0))
		e.pos.y = Land.walk_height(e.pos.x, e.pos.z) + e.lift
		node.position = e.pos
		node.rotation.y = lerp_angle(node.rotation.y, float(p.get("yw", 0.0)), minf(delta * 8.0, 1.0))
		node.set_walk(clampf(gap.length() * 1.2, 0.0, 1.0))
		# The eased gap settles near speed / 7, so a runner shows a bigger gap than a walker.
		e.pace = lerpf(float(e.get("pace", 1.0)), clampf(gap.length() * 7.0 / 5.0, 1.0, 2.0), minf(delta * 4.0, 1.0))
		node.set_pace(e.pace)
		if ow.shots != null:
			ow.shots.theirs(e, p)
	for id in ow._remote.keys():
		var gone: bool = not Online.players.has(id) or Online.players[id].get("tw", false)
		if gone or (ow._remote[id].pos as Vector3).distance_to(ow.hero_pos) > 110.0:
			if (ow._remote[id].node as Node).get_parent() == ow:
				(ow._remote[id].node as Node).queue_free()
				ow._remote.erase(id)
				changed = true
	if changed:
		ow._collect_ents()
	if ow._bot == "pvp_a" and ow.duel == null and not ow._remote.is_empty():
		_pvp_ask_t -= delta
		if _pvp_ask_t <= 0.0:
			_pvp_ask_t = 3.0
			ow.duels._challenge(ow._remote.values()[0])


## What the hero wears, as other players are told it: a generated piece goes out as the one it is like, which every
## build knows and can draw (arms.gd `like`).
static func worn() -> Dictionary:
	var eq: Dictionary = (Run.data.equipped as Dictionary).duplicate()
	for slot in eq:
		eq[slot] = Items.stand_in(str(eq[slot]))
	return eq


func _my_state() -> Dictionary:
	var st := {"x": snappedf(ow.hero_pos.x, 0.01), "z": snappedf(ow.hero_pos.z, 0.01), "yw": snappedf(ow.hero_yaw, 0.01),
		"cl": Run.combat_level(), "eq": worn(), "up": mini(Run.upgrade_level(Run.data.equipped.weapon), Items.UPGRADE_MAX), "ke": Run.edge(Run.data.equipped.weapon),
		"w": Run.data.pvp_w, "l": Run.data.pvp_l, "d": ow.duel != null, "tw": false, "zone": ow.in_zone()}
	if ow.mover.airborne() or ow.mover.aloft():
		st.h = snappedf(ow.mover.lift(), 0.1)  # an extra key: older builds ignore it
	if ow.shots != null:
		ow.shots.tell(st)
	return st

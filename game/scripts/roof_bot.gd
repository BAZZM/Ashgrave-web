extends Node
## Debug only (`--roof-test`, loaded by perf.gd; tools/check.js `roof`): shots under a roof (roof_shots.gd, docs/RANGED.md).
## Alone it goes into the tower; with `--hall=<id>` it takes the floor that opens and shoots, in every room of it, at every foe,
## piece and door, to show that nothing a hall counts moves. Prints "ROOF <name> ok=" and "ROOF done". `--roof-show` holds a
## drawn bow and looses it, over and over, for a picture.

var w: Variant
var s: Variant


func _ready() -> void:
	_run()


func _say(name_: String, ok: bool, kv := "") -> void:
	print("ROOF %s ok=%s %s" % [name_, ok, kv])


func _until(done: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await get_tree().process_frame
	return false


func _wear(id: String) -> void:
	if not Run.data.inventory.has(id):
		Run.data.inventory.append(id)
	Run.data.equipped["ranged"] = id
	Run.data.mats["arrow"] = 60


func _run() -> void:
	Run.no_save = true
	var hall := Run.args_ask(["--hall="])
	await get_tree().create_timer(3.0).timeout
	if not hall:
		Run.data = Run.defaults()
		Run.data.tutorial_done = true
		Run.data.in_tower = true
		Run.title_seen = true
		get_tree().change_scene_to_file("res://scenes/world.tscn")
	var here := func() -> bool:
		w = get_tree().current_scene
		return w != null and w.get("hud") != null and not w.get("is_land") and w.started and w.hud.roof != null
	if not await _until(here, 60.0):
		_say("loaded", false)
		print("ROOF done")
		return
	s = w.hud.roof
	Engine.time_scale = 1.0
	_wear("hunters_bow")
	await get_tree().create_timer(1.0).timeout
	_say("loaded", true, "script=%s" % (s.get_script() as Script).resource_path)
	if "--roof-show" in OS.get_cmdline_user_args():
		await _show()
		return
	if hall:
		_hall()
	else:
		await _tower()
	print("ROOF done")


## An arrow from the hero's hand to a point, flown to its end at once. Returns how it ended.
func _shoot(at: Vector3) -> String:
	var from: Vector3 = s._hand()
	var d := at - from
	var t := maxf(Vector2(d.x, d.z).length() / float(s._stat("speed")), 0.02)
	Run.data.mats["arrow"] = 60
	s.last_end = ""
	s._fire(from, Vector3(d.x / t, d.y / t + float(s._stat("drop")) * t * 0.5, d.z / t).normalized(), 1.0)
	for i in 400:
		if s.flying.is_empty():
			break
		for r in s.flying.duplicate():
			if not s._fly(r, 1.0 / 60.0):
				s._drop(r)
				s.flying.erase(r)
	return s.last_end


func _foe(kind: String) -> Dictionary:
	for e in w.ents:
		if e.type == "foe" and e.kind == kind:
			return e
	return {}


func _stand(p: Vector3) -> void:
	w.hero_pos = p
	w.hero.position = p


func _tower() -> void:
	var e := _foe("lesser")
	_stand(e.pos + Vector3(0, 0, 9))
	await get_tree().create_timer(0.3).timeout
	var end := _shoot(w.hero_pos + Vector3(30, 1.0, 0))
	_say("wall", end == "wall" and s.stuck.size() == 1, "end=%s" % end)
	var chest: Dictionary = _foe("guardian")
	_stand(chest.pos + Vector3(0, 0, 8))
	end = _shoot(chest.pos + Vector3(0, 1.2, 0))
	_say("guardian", end == "foe" and not chest.has("left") and not chest.has("roused"), "end=%s" % end)
	_stand(e.pos + Vector3(0, 0, 9))
	end = _shoot(e.pos + Vector3(0, 1.1, 0))
	var once := float(e.get("left", 1.0))
	for i in 12:
		_shoot(e.pos + Vector3(0, 1.1, 0))
	_say("floor", end == "foe" and once < 1.0 and absf(float(e.left) - 0.6) < 0.001 and is_instance_valid(e.node), "once=%.2f left=%.2f" % [once, e.left])
	s.lost = 0.0
	s.wound(9999.0, e)
	_say("hero_floor", absf(s.share() - 0.6) < 0.01 and not s._down, "gone=%.2f" % s.share())
	_wear("changeling_bow")
	var was: Vector3 = w.hero_pos
	_shoot(e.pos + Vector3(0, 1.1, 0))
	_say("no_swap", w.hero_pos == was)
	_wear("hunters_bow")
	s.lost = s._max * 0.25
	s._hurt_t = w._t
	var from: Vector3 = e.pos
	var since: float = w._t
	await _until(func() -> bool: return w.duel != null, 12.0)
	var d: Variant = w.duel
	if d != null:
		d._bot = ""
	await get_tree().process_frame
	_say("comes", d != null and (e.pos as Vector3).distance_to(from) > 3.0, "walked=%.1f in %.1f s" % [(e.pos as Vector3).distance_to(from), w._t - since])
	_say("carried", d != null and absf(d.e_hp / d.def.max_hp - 0.6) < 0.02 and s.lost > 0.0 and absf(d.p_hp / d.player_max_hp - 1.0 + s.lost / s._max) < 0.02, "" if d == null else "foe=%.2f hero=%.2f of %.0f, lost %.0f of %.0f" % [d.e_hp / d.def.max_hp, d.p_hp / d.player_max_hp, d.player_max_hp, s.lost, s._max])
	_say("sealed", int(Run.data.unlocked) == int(Run.defaults().unlocked) and Run.data.get("slain", []).is_empty())


## Everything a hall counts, as one text.
func _state() -> String:
	var out := [w.run.facts.keys(), w.run.gone, w.run.spared, w.ents.map(func(e): return [e.id, e.type]), w.pieces.values().map(func(p): return [p.id, p.solved()])]
	for l: Dictionary in w.plan.links.values():
		out.append([l.id, not (l.door as Dictionary).is_empty() and l.door.on])
	return str(out)


func _hall() -> void:
	var was := _state()
	var shots := 0
	var through := []
	var far := []
	var hits := 0
	for room: String in w.plan.rooms:
		var stand: Vector3 = w.plan.spot(room, (w.plan.rooms[room].data.get("nav", [[0, 0]])[0] as Array).slice(0, 2))
		_stand(stand)
		w.room = room
		var marks := []
		for p in w.pieces.values():
			if p.room == room:
				marks.append(p.position + Vector3(0, 1.0, 0))
		for l: Dictionary in w.plan.links.values():
			if (l.a == room or l.b == room) and not (l.door as Dictionary).is_empty() and l.door.on:
				var c := (l.door.rect as Rect2).get_center()
				var at := Vector3(c.x, float(l.door.y) + 1.2, c.y)
				var met := _shoot(at)
				shots += 1
				# Whatever it met, it is not on the door's other side.
				if met in ["wall", "ground"] and not s.stuck.is_empty():
					var q: Vector3 = s.stuck[-1].p
					var mid := Vector2(c.x - stand.x, c.y - stand.z)
					if Vector2(q.x - stand.x, q.z - stand.z).dot(mid.normalized()) > mid.length() + 0.8:
						through.append([l.id, l.door.rect, l.door.y, l.door.h, stand, q])
		for e in w.ents:
			if e.type == "foe" and (e.room == room or e.pos.distance_to(stand) < 30.0):
				e.node.visible = true
				var before := float(e.get("left", 1.0))
				_shoot(e.pos + Vector3(0, 1.0, 0))
				shots += 1
				if float(e.get("left", 1.0)) < before:
					hits += 1
					if e.room != room or float(e.left) < 0.6:
						far.append(e.id)
		for m in marks:
			_shoot(m)
			shots += 1
	_say("hall_state", _state() == was, "rooms=%d shots=%d hits=%d" % [w.plan.rooms.size(), shots, hits])
	_say("doors", through.is_empty(), str(through))
	_say("same_room", far.is_empty(), str(far))
	_say("draws", s._free(), "screen=%s air=%s" % [w.hud.screen, w.air])


func _show() -> void:
	for e in w.ents:
		if e.type == "foe" and e.kind != "guardian" and (w.get("plan") == null or e.room == w.room):
			_stand(e.pos + Vector3(0.6, 0, 8.0))
			break
	w.hero_yaw = 0.0
	w.cam_yaw = 0.0
	await get_tree().create_timer(1.0).timeout
	while is_instance_valid(w) and w.duel == null:
		s.aim = w.hud.size * Vector2(0.5, 0.45)
		s.begin()
		await _until(func() -> bool: return s.held > 1.1, 3.0)
		print("ROOF drawn")
		Engine.time_scale = 0.05
		await get_tree().create_timer(2.0, true, false, true).timeout
		Engine.time_scale = 1.0
		s.loose()
		await get_tree().create_timer(0.08).timeout
		Engine.time_scale = 0.02
		await get_tree().create_timer(2.0, true, false, true).timeout
		Engine.time_scale = 1.0
		await get_tree().create_timer(0.8).timeout

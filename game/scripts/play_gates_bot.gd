extends "res://scripts/nab_bot.gd"
## ---- The halls' entrances and the bosses' grounds (game/land/gate_look.gd, arenas.gd; docs/GATES.md), loaded by delf_bot.gd:
## `--autoplay=gather --delf-test --play=gates`. Each entrance is built once, on foot from the nearest road to its door, asks for what it
## lacks or says ENTER, tells of its seals, and goes with its chunk; each ring is clear inside, its things stand on free ground, and it is
## walked into from outside and changes when its boss is beaten. Prints "PLAY <check> ok=..." and "PLAY done: N".
## `--play-shot=NAME` holds a picture, of a hall or a ring; `--far=14` from so far, `--turn=0` degrees round it, `--up=2.6`, `--aim=2.4`, `--won` as after
## the fight, `--seals`. Several, each with its own: `--play-shot=king:far=17:won,twelve:far=40 --save=DIR` writes DIR/0-king.png and so on, and is done.

var n := 0
var look: GDScript
var rings: GDScript


func _ok_(name: String, good: bool, kv := "") -> void:
	n += 1
	print("PLAY %s ok=%s %s" % [name, good, kv])


func _arg_(key: String, els: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.trim_prefix(key + "=")
	return els


func run() -> void:
	look = load("res://land/gate_look.gd")
	rings = load("res://land/arenas.gd")
	var shot := _arg_("--play-shot", "")
	if shot != "":
		var i := 0
		for one in shot.split(","):
			await _picture(one.split(":"), i)
			i += 1
		print("PLAY done: 0")
		ow.get_tree().quit()
		return
	_seldom()
	var part := _arg_("--play-part", "")  # two checks' worth: "halls", or "rings" with every quest foe's FIGHT; nothing said, both
	if part != "halls":
		await _prompts()
	if part != "rings" and _arg_("--play-only", "") != "fight":
		for h: String in look.LOOKS:
			await _hall(h)
	if part != "halls" and _arg_("--play-only", "") != "fight":
		for k: String in rings.RINGS:
			await _ring(k)
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


## The way over the land from a to b on a grid of a metre, by what stops a body; empty when there is none. `near`: as good as there.
func _path(a: Vector2, b: Vector2, near: float) -> Array:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i(a), Vector2i.ONE).expand(Vector2i(b)).grow(14)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in range(grid.region.position.x, grid.region.end.x):
		for z in range(grid.region.position.y, grid.region.end.y):
			if ow.terrain._blocked(Vector3(x, 0, z)):
				grid.set_point_solid(Vector2i(x, z))
	var way := grid.get_id_path(Vector2i(a.round()), Vector2i(b.round()), true)
	return way if not way.is_empty() and Vector2(way[-1]).distance_to(b) <= near else []


## Walks there with the real movement; how far off it ends.
func _walk(way: Array, to: Vector2, near: float) -> float:
	for i in way.size():
		for k in 60:
			var d: Vector2 = Vector2(way[i]) - Vector2(ow.hero_pos.x, ow.hero_pos.z)
			if d.length() < 0.35 or Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(to) < near:
				break
			ow.cam_yaw = 0.0
			bots._ar_step(DT, d.normalized())
		if i % 12 == 0:
			await bots._ar_frame()
	return Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(to)


func _from_road(p: Vector2) -> Vector2:
	var best := p
	var least := INF
	for r in range(2, 60, 2):
		for i in 24:
			var q := p + Vector2.from_angle(i * TAU / 24.0) * r
			if Land.road_dist(q.x, q.y) < 1.2 and not ow.terrain._blocked(Vector3(q.x, 0, q.y)) and r < least:
				least = r
				best = q
	return best


func _hall(h: String) -> void:
	var gate: GDScript = load("res://scripts/dungeon_gate.gd")
	var at: Vector3 = look.places()[h][0]
	var p := Vector2(at.x, at.z)
	await _go(p + Vector2(0, 30))
	var start := _from_road(p)
	await _go(start)
	for k in 90:
		await bots._ar_frame()
	var g: Node3D = look.of(ow, h)
	var ent := {}
	for e: Dictionary in ow.ents:
		if e.get("hall", "") == h:
			ent = e
	_ok_("built_" + h, g != null and g.body != null and g.body.mesh.get_surface_count() > 0)
	if g == null:
		return
	var way := _path(start, p, 1.5)
	var off: float = await _walk(way, p, 1.2)
	for again in 2:
		if off > 1.6:
			off = await _walk(_path(Vector2(ow.hero_pos.x, ow.hero_pos.z), p, 1.5), p, 1.2)
	for k in 60:
		await bots._ar_frame()
	bots._ar_step(DT, Vector2.ZERO, true)
	var says: String = ow.interaction.prompt()
	var old: int = (ent.node as Node).get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D).size()
	_ok_("door_" + h, off < 1.6 and ow.near.get("hall", "") == h and (says == "ENTER" or says.begins_with("NEEDS")) and old == 0, "from=%.0f,%.0f steps=%d off=%.1f near=%s says=%s old=%d" % [start.x, start.y, way.size(), off, ow.near.get("id", ""), says, old])
	# Somebody at the door is seen from in front of it: nothing solid between them and the land's camera.
	var out: Vector3 = g.global_transform.basis.z
	var line: float = ow.terrain.clear_line(at + Vector3.UP * 1.5, at + out * 6.6 + Vector3.UP * 3.3)
	_ok_("seen_" + h, line >= 0.99 or h == "noodle_house" and line > 0.4, "line=%.2f" % line)
	var halls: Dictionary = Run.halls()
	halls.get_or_add("done", {})[h] = {"clears": 1, "seals": ["a", "b"]}
	for k in 60:
		await bots._ar_frame()
	_ok_("seals_" + h, g._told == "true 2" and g._jade != null)
	halls.done.erase(h)
	await _go(p + Vector2(0, 260 if p.y < 0.0 else -260))
	_ok_("gone_" + h, not is_instance_valid(g) and look.of(ow, h) == null)


func _ring(k: String) -> void:
	var ring: Dictionary = rings.RINGS[k]
	var p: Vector2 = ring.at
	await _go(p)
	for i in 90:
		await bots._ar_frame()
	var me: Node3D = null
	for c in ow._chunks:
		var a: Variant = ow._chunks[c].get("arena")
		if is_instance_valid(a) and a.id == k:
			me = a
	_ok_("ring_" + k, me != null and me.body != null and me.beaten == rings.fell(ring.foe))
	if me == null:
		return
	# Where the fight is: nobody put anything of ours there, and what was there before is told.
	var ours := 0
	var mine := {}
	for q: Array in ring.parts:
		var o: Vector3 = rings.spot(k, q).origin
		mine[Vector2(o.x, o.z).snappedf(0.1)] = true
		if Vector2(o.x, o.z).distance_to(p) < 7.0:
			ours += 1
	var inside := 0
	var crowd: Array = []
	for c in ow._chunks:
		for o: Vector3 in ow._chunks[c].obstacles:
			if Vector2(o.x, o.y).distance_to(p) < 5.0 - 0.01 and not ow.ents.any(func(e: Dictionary) -> bool: return Vector2(e.pos.x - o.x, e.pos.z - o.y).length() < 0.3):
				inside += 1
			for m: Vector2 in mine:
				if not mine.has(Vector2(o.x, o.y).snappedf(0.1)) and m.distance_to(Vector2(o.x, o.y)) < o.z + 0.5:
					crowd.append([m - p, "disc", o])
		for s: Array in ow._chunks[c].solids:
			if Solids_.top_at(s, p.x, p.y) != -INF:
				inside += 1
			for m: Vector2 in mine:
				if not mine.has(Vector2(s[0], s[1]).snappedf(0.1)) and Solids_.top_at(s, m.x, m.y) > Land.height(m.x, m.y) + 0.2:
					crowd.append([m - p, "solid", s[0] - p.x, s[1] - p.y])
	for m: Vector2 in mine:
		if Land.road_dist(m.x, m.y) < 2.2 or Land.is_water(m.x, m.y):
			crowd.append([m - p, "road or water"])
		for e: Dictionary in ow.ents:
			if e.type not in ["foe", "player"] and Vector2(e.pos.x, e.pos.z).distance_to(m) < 1.1:
				crowd.append([m - p, e.id])
		for key: String in Content.dict("foes", "quest"):
			var row: Dictionary = Content.dict("foes", "quest")[key]
			if row is Dictionary and not row.has("hall") and row.has("at"):
				for pl: Dictionary in Land.PLACES:
					if pl.id == row.place and (pl.pos + Vector2(row.at[0], row.at[1])).distance_to(m) < 4.0:
						crowd.append([m - p, key])
	var shut := 0  # the metres inside five where nobody can stand
	for x in range(-5, 6):
		for z in range(-5, 6):
			shut += int(Vector2(x, z).length() < 5.0 and ow.terrain._blocked(Vector3(p.x + x, 0, p.y + z)))
	_ok_("clear_" + k, ours == 0 and inside == 0 and shut <= 9 and crowd.is_empty(), "shut=%d of 69 inside=%d crowd=%s" % [shut, inside, crowd])
	# Into it from outside, on foot, by the gap.
	var from := p + Vector2.from_angle(deg_to_rad(ring.gap)) * 13.0
	await _go(from)
	var way := _path(from, p, 1.5)
	var off: float = await _walk(way, p, 1.2)
	_ok_("into_" + k, off < 1.6, "steps=%d off=%.1f" % [way.size(), off])
	# A fight there: its camera finds a clear place (duel_stage.gd _clearing).
	var hp := Vector3(p.x, 0, p.y) + Vector3(0, 0, 2.5).rotated(Vector3.UP, 0.4)
	var xf: Transform3D = (load("res://scripts/duel_stage.gd") as GDScript).call(&"frame_for", ow, hp, Vector3(p.x, 0, p.y))
	var cam := xf * Vector3(0.9, 0, 4.9)
	_ok_("fight_" + k, not ow.terrain._blocked(cam) and xf.origin.distance_to(hp.lerp(Vector3(p.x, 0, p.y), 0.5)) < 2.3, "moved=%.1f" % xf.origin.distance_to(hp.lerp(Vector3(p.x, 0, p.y), 0.5)))
	var was: Mesh = me.body.mesh
	_win(ring.foe, true)
	for i in 150:
		await bots._ar_frame()
	_ok_("after_" + k, me.beaten and me.body.mesh != was)
	_win(ring.foe, false)


const Solids_ := preload("res://scripts/solids.gd")


## Beside every quest foe of the open land, from eight sides at two steps off: E fights it, whatever there is to read there.
func _prompts() -> void:
	var q: RefCounted = (load("res://scripts/quest_foes.gd") as GDScript).new(ow)
	var rows: Dictionary = Content.dict("foes", "quest")
	for key: String in rows:
		if not rows[key] is Dictionary or rows[key].has("hall"):
			continue
		var at: Vector3 = q.spot(key, 0)
		await _go(Vector2(at.x, at.z))
		var e := {"id": "q_%s_0" % key, "type": "qfoe", "quest": key, "i": 0, "pos": at, "home": at, "label": key, "height": 2.2, "node": null, "biome": ""}
		ow.ents.append(e)
		var lost: Array = []
		var over := 0  # sides where something else would have had it
		var unseen: Array = []
		for k in 8:
			var s2 := Vector2(at.x, at.z) + Vector2.from_angle(k * TAU / 8.0) * 2.2
			if ow.terrain._blocked(Vector3(s2.x, 0, s2.y)):
				continue
			ow.hero_pos = Vector3(s2.x, ow.walk_y(s2.x, s2.y), s2.y)
			if absf(ow.hero_pos.y - at.y) > 1.5:
				continue
			ow.ents.erase(e)
			bots._ar_step(DT, Vector2.ZERO, true)
			var was: Dictionary = ow.near
			var there: String = ow.interaction._reached
			ow.ents.append(e)
			bots._ar_step(DT, Vector2.ZERO, true)
			over += int(not was.is_empty())
			if ow.near.get("type", "") != "qfoe" or ow.interaction.prompt() != "FIGHT":
				lost.append([k, ow.near.get("id", "")])
			if there != "" and was.get("type", "") == "spot" and ow.interaction._reached != there:
				unseen.append([k, there, ow.interaction._reached])
		ow.ents.erase(e)
		_ok_("fight_first_" + key, lost.is_empty() and unseen.is_empty(), "over=%d lost=%s unseen=%s" % [over, lost, unseen])


func _win(key: String, done: bool) -> void:
	for c: String in Content.dict("foes", "quest")[key].when:
		if done:
			Run.data.quests[c.trim_prefix("active:")] = {"done": true, "step": 9}
		else:
			Run.data.quests.erase(c.trim_prefix("active:"))


func _picture(words: PackedStringArray, number: int) -> void:
	var name := words[0]
	var ask := func(key: String, els: float) -> float:
		for w in words:
			if w.begins_with(key + "="):
				return float(w.trim_prefix(key + "="))
		return float(_arg_("--" + key, str(els)))
	var p: Vector3
	var yaw := 0.0
	if look.LOOKS.has(name):
		p = look.places()[name][0]
		yaw = look.places()[name][1]
		if "seals" in words or "--seals" in OS.get_cmdline_user_args():
			Run.halls().get_or_add("done", {})[name] = {"clears": 1, "seals": ["a", "b", "c"]}
	else:
		p = Vector3(rings.RINGS[name].at.x, 0, rings.RINGS[name].at.y)
		_win(rings.RINGS[name].foe, "won" in words or "--won" in OS.get_cmdline_user_args())
	yaw += deg_to_rad(ask.call("turn", 0.0))
	var out := Vector3(sin(yaw), 0, cos(yaw))
	var stand: Vector3 = p + out * float(ask.call("hero", 4.5)) + out.rotated(Vector3.UP, PI * 0.5) * -1.2
	await _go(Vector2(stand.x, stand.z))
	stand = ow.hero_pos
	ow.hud.visible = false
	var eye: Vector3 = p + out * float(ask.call("far", 14.0))
	eye.y = Land.height(eye.x, eye.z) + float(ask.call("up", 2.6))
	var to := p - out * 2.0
	to.y = Land.height(p.x, p.z) + float(ask.call("aim", 2.4))
	var save := _arg_("--save", "")
	var t := 0
	while save == "" or t < 42:
		_no_foes()
		ow.hero_pos = stand
		ow.hero.position = stand
		ow.hero.rotation.y = yaw
		ow.sky._day = ask.call("hour", 0.62)
		ow.mover._cam_done = true
		ow.cam.look_at_from_position(eye, to)
		ow.cam.fov = 60.0
		t += 1
		if t == 30:
			print("PLAY picture ready")
		if t == 40 and save != "":
			await RenderingServer.frame_post_draw
			ow.get_viewport().get_texture().get_image().save_png("%s/%d-%s.png" % [save, number, name])
		await bots._ar_frame()


## In a browser on a slow machine nearly all of a frame is its drawing: seven of eight go undrawn, except while a picture is taken.
func _seldom() -> void:
	ow.get_tree().process_frame.connect(func() -> void: RenderingServer.render_loop_enabled = Engine.get_process_frames() % 8 == 0)

extends "res://scripts/toff_bot.gd"
## ---- The Strid Woods' pictures and climbs (docs/STRID.md, overworld_strid.gd), beside Toffley's (toff_bot.gd, whose moves it
## uses) and the Delf's (delf_bot.gd, which loads this). `--autoplay=gather --delf-test --strid-shot=N` holds picture N, or goes
## through N,N,N. `--strid-test` instead makes every jump of the Strid's line in order, opens nothing but looks at the chest,
## climbs Barden Tower, walks the roads and looks at every place, printing "STRID <name> ok=..." and "STRID done".

var Strid: GDScript = load("res://scripts/overworld_strid.gd")

## As toff_bot.gd SHOTS: [name, camera, looking at, hero, hero's turn in degrees], heights over the ground under each.
const VIEWS := [
	["strid", Vector3(256.5, 6.6, -82.5), Vector3(246.0, 0.6, -97), Vector2(252.0, -92.0), 90.0],
	["strid_up", Vector3(243.5, 8.5, -120), Vector3(248.2, 1.6, -92), Vector2(249.6, -93.0), 100.0],
	["strid_run", Vector3(257.4, 3.6, -113), Vector3(251.6, 5.2, -80), Vector2(255.4, -106.0), 188.0],
	["gatehouse", Vector3(308.4, 4.2, -84.0), Vector3(300.6, 3.2, -98.6), Vector2(305.0, -90.6), 28.0],
	["nave", Vector3(276.4, 3.4, -121.4), Vector3(296, 4.8, -124.4), Vector2(284.0, -123.4), -90.0],
	["priory_south", Vector3(276, 7.2, -101), Vector3(290, 3.0, -121), Vector2(284.6, -111.4), -20.0],
	["cloister", Vector3(298.6, 4.4, -126.0), Vector3(305.4, 1.6, -112), Vector2(300.6, -121.6), 200.0],
	["tower", Vector3(256.4, 4.4, -160.4), Vector3(262, 5.8, -181), Vector2(260.4, -170.0), 0.0],
	["tower_in", Vector3(263.4, 6.4, -171), Vector3(261.8, 7.0, -183), Vector2(262.2, -175.6), 0.0],
	["falls", Vector3(319.6, 4.0, -154.4), Vector3(324.4, 4.0, -174), Vector2(322.6, -162.4), -10.0],
	["graves", Vector3(269.4, 3.6, -143), Vector3(281, 2.6, -130), Vector2(275, -139.6), 200.0],
	["over", Vector3(296, 62, -62), Vector3(290, 0, -122), Vector2(292, -114), 0.0],
]


func _say(name: String, ok: bool, kv := "") -> void:
	print("STRID %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--strid-shot="):
			var list := a.trim_prefix("--strid-shot=").split(",")
			for i in list.size():
				await _view(int(list[i]), i == list.size() - 1)
			return
	await _test()
	print("STRID done")
	ow.get_tree().quit()


func _view(n: int, hold: bool) -> void:
	var s: Array = VIEWS[n]
	await _go(s[3], deg_to_rad(s[4]))
	for i in 20:
		bots._ar_step(DT, Vector2.ZERO)
	_no_foes()
	var from: Vector3 = s[1]
	var to: Vector3 = s[2]
	from.y += Land.walk_height(from.x, from.z)
	to.y += Land.walk_height(to.x, to.z)
	ow.hud.visible = false
	var t := 0
	while hold or t < 40:
		if t == 15:
			print("STRID frame %d %s draws=%d prims=%d" % [n, s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 62.0
		await bots._ar_frame()
		t += 1


func _no_foes() -> void:
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)


## From one shelf of the Strid to another, each a row of overworld_strid.gd: a run-up of `run_` from `from`.
func _hop(name: String, from: Vector2, foot: float, row: Array, run_: float, twice: bool) -> void:
	var wet: int = ow.mover.dunk_count
	_climb(name, from, foot, Vector2(row[0], row[1]), run_, twice, row[4])
	if ow.mover.dunk_count != wet:
		_say(name + "_dry", false, "in the river")


func _test() -> void:
	await _go(Vector2(254, -92))
	_no_foes()
	# From the road's end onto the first shelf on foot, then the line, in order.
	await _walk("shelf", Vector2(256, -92), Vector2(251.6, -92))
	_say("shelf_top", absf(ow.mover._feet - Strid.EAST[4]) < 0.05, "feet=%.2f" % ow.mover._feet)
	_hop("stride", Vector2(251.6, -92), Strid.EAST[4], Strid.WEST, 3.2, false)
	_hop("stride_back", Vector2(241.4, -91), Strid.WEST[4], Strid.EAST, 3.0, false)
	_hop("jump_4m", Vector2(243.6, -90.6), Strid.WEST[4], Strid.FLAT, 5.4, false)
	_hop("double", Vector2(244.4, -101.6), Strid.FLAT[4], Strid.HIGH, 1.9, true)
	# Off its east side onto the path.
	_put(Vector2(Strid.HIGH[0], Strid.HIGH[1]), Strid.HIGH[4], Vector2(1, 0))
	var t := 0.0
	while (ow.mover.on_top() or ow.mover.airborne()) and t < 5.0:
		bots._ar_step(DT, Vector2(0, -1) if t < 0.6 else Vector2.ZERO)
		t += DT
	_say("down_to_path", not ow.mover.on_top() and ow.hero_pos.x > 253.0 and not ow.terrain._blocked(ow.hero_pos), "at=%.1f,%.1f" % [ow.hero_pos.x, ow.hero_pos.z])
	var far: float = Strid.RUN_FROM.distance_to(Strid.RUN_JUMP)
	for off in [-6.0, -3.0, -1.0]:
		_hop("sprint%s" % ({-6.0: "_early", -3.0: "", -1.0: "_late"}[off]), Strid.RUN_FROM, -INF, Strid.STACK, far + off, false)
	# A run without the sprint does not get there, nor a double jump.
	_put(Vector2(253.9, -90.0), -INF, Vector2(251.4, -79.0) - Vector2(253.9, -90.0))
	for i in 40:
		bots._ar_step(DT, Vector2(0, -0.9))
		if ow.hero_pos.z > -87.0:
			break
	ow.mover.try_jump()
	t = 0.0
	while ow.mover.airborne() and t < 6.0:
		if ow.mover._vy <= 0.0:
			ow.mover.try_jump()
		bots._ar_step(DT, Vector2(0, -0.9))
		t += DT
	_say("only_a_sprint", ow.mover._feet < 9.0, "feet=%.2f at=%.1f,%.1f" % [ow.mover._feet, ow.hero_pos.x, ow.hero_pos.z])
	_put(Vector2(Strid.CHEST.x - 1.4, Strid.CHEST.z), Strid.STACK[4], Vector2(1, 0))
	bots._ar_step(DT, Vector2.ZERO, true)
	_say("chest", ow.near.get("id", "") == Strid.CHEST_ID, "near=%s" % ow.near.get("id", ""))
	# Barden Tower: in by the breach, floor by floor to the lookout.
	var c: Vector2 = Strid.TOWER
	await _go(c + Vector2(0, 12))
	_no_foes()
	var g := Land.height(c.x, c.y)
	var F: Array = Strid.FLOORS
	var mid := func(i: int) -> Vector2: return c + Vector2(F[i][0], F[i][1])
	_climb("tower_1", c + Vector2(0.6, 7.0), -INF, mid.call(0), 5.4, true, g + F[0][4])
	_climb("tower_2", mid.call(0) + Vector2(-0.8, 0.4), g + F[0][4], mid.call(1), 1.9, true, g + F[1][4])
	_climb("tower_3", mid.call(1) + Vector2(0.6, -0.8), g + F[1][4], mid.call(2), 0.7, true, g + F[2][4])
	_climb("tower_4", mid.call(2) + Vector2(-0.7, 0.5), g + F[2][4], mid.call(3), 1.7, true, g + F[3][4])
	# Every road of this land, walked end to end.
	for r in Land.ROADS.size():
		var road: Array = Land.ROADS[r]
		if road.all(func(p: Vector2) -> bool: return p.x > Land.EAST_X and p.y < Land.EAST_Z or p == Vector2(328, -28)):
			await _road(r, road)
	for pl in Land.PLACES:
		if pl.pos.x < Land.EAST_X or pl.pos.y > Land.EAST_Z:
			continue
		await _go(pl.pos)
		var spots := 0
		for i in 48:
			var q: Vector2 = pl.pos + Vector2.from_angle(TAU * i / 16.0) * (1.4 + 0.3 * int(i / 16.0))
			var top: float = ow.terrain.top_under(q.x, q.y, 1.0) if pl.id == "strid" else -INF  # it stands on the first shelf
			if top > -INF or ow.mover.is_free(Vector3(q.x, 0, q.y)):
				_put(q, top, pl.pos - q)
				bots._ar_step(DT, Vector2.ZERO, true)
				spots += int(ow.near.get("id", "") == pl.id)
		_say("place_" + String(pl.id), spots > 0, "spots=%d/48" % spots)


func _road(n: int, road: Array) -> void:
	await _go(road[0])
	_no_foes()
	var t := 0.0
	var last := 0.0
	var i := 1
	while i < road.size() and t < 90.0:
		var v: Vector2 = road[i] - Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if v.length() < 0.8:
			i += 1
			continue
		# Round whoever stands on the road (Our Kyle does).
		for pl in Land.PLACES:
			var w: Vector2 = pl.pos - Vector2(ow.hero_pos.x, ow.hero_pos.z)
			if pl.type == "npc" and w.length() < 2.4 and w.dot(v) > 0.0:
				v = w.orthogonal()
		ow.cam_yaw = atan2(-v.x, -v.y)
		bots._ar_step(DT, Vector2(0, -0.75))
		t += DT
		if t - last > 1.5:
			last = t
			await bots._ar_ready(ow.hero_pos)
			_no_foes()
	_say("road_%d" % n, i == road.size(), "t=%.1f at=%.1f,%.1f" % [t, ow.hero_pos.x, ow.hero_pos.z])

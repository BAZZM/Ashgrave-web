extends "res://scripts/strid_bot.gd"
## ---- Howarth Edge's pictures and walks (docs/HOWARTH.md, overworld_edge.gd, edge_walk.gd), beside the Strid's (strid_bot.gd,
## whose moves it uses) and the Delf's (delf_bot.gd, which loads this). `--autoplay=gather --delf-test --edge-shot=N` holds
## picture N, or goes through N,N,N (`--edge-lit=N` lights the first N lanterns for it). `--edge-test` instead lights every
## lantern in turn, proves the lit way is unbroken from the parsonage to Top Withens, walks Cath home along it, loses her in
## the mist once, walks the road and looks at every place, printing "EDGE <name> ok=..." and "EDGE done".

## [name, camera, looking at, hero, hero's turn in degrees], heights over the ground under each.
const PICS := [
	["street", Vector3(300, 3.2, 326), Vector3(300, 6, 270), Vector2(300, 314), 0.0],
	["top", Vector3(303, 5.0, 276), Vector3(294, 2, 256), Vector2(300, 266), 0.0],
	["window", Vector3(304, 2.6, 258), Vector3(296, 1.6, 254.5), Vector2(299.5, 255.5), 90.0],
	["mist", Vector3(322, 3.0, 254), Vector3(345, 1, 229), Vector2(325, 248), -130.0],
	["lamp", Vector3(338, 2.6, 246), Vector3(331, 1.4, 240), Vector2(333, 242.5), 40.0],
	["withens", Vector3(440, 4.0, 258), Vector3(452, 1.5, 245), Vector2(449, 250), -150.0],
	["bull", Vector3(303, 2.6, 326), Vector3(292, 2.5, 317), Vector2(297, 320), 60.0],
	["over", Vector3(360, 120, 330), Vector3(370, 0, 262), Vector2(300, 300), 0.0],
	["moor_road", Vector3(352, 4.0, 196), Vector3(318, 0, 240), Vector2(344, 206), 0.0],
]


func _say(name: String, ok: bool, kv := "") -> void:
	print("EDGE %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--edge-lit="):
			Run.data["edge_lamps"] = range(int(a.trim_prefix("--edge-lit=")))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--edge-shot="):
			var list := a.trim_prefix("--edge-shot=").split(",")
			for i in list.size():
				await _pic(int(list[i]), i == list.size() - 1)
			return
	await _walks()
	print("EDGE done")
	ow.get_tree().quit()


func _pic(n: int, hold: bool) -> void:
	var s: Array = PICS[n]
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
			print("EDGE frame %d %s draws=%d prims=%d" % [n, s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 62.0
		await bots._ar_frame()
		t += 1


## Walk the hero through `way` on foot, as _road does; true if the last point was reached within `limit` seconds.
func _along(way: Array, limit: float, pace := 1.0) -> bool:
	var t := 0.0
	var i := 0
	while i < way.size() and t < limit:
		var v: Vector2 = way[i] - Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if v.length() < 1.2:
			i += 1
			continue
		ow.cam_yaw = atan2(-v.x, -v.y)
		bots._ar_step(DT, Vector2(0, -pace))
		t += DT
		if int(t / DT) % 4 == 0:
			await bots._ar_frame()
	return i >= way.size()


func _walks() -> void:
	var lamps: Array = Land.LAMPS
	Run.data["edge_lamps"] = []
	await _go(Land.LAMP_HOME + Vector2(0, 2))
	var walk: Node = ow.get_node_or_null("EdgeWalk")
	_say("walker", walk != null)
	if walk == null:
		return
	# Every lantern is dark and in the mist until the hero comes up to it; then it burns and the ground round it is lit.
	for i in lamps.size():
		var l: Vector2 = lamps[i]
		var before: bool = Land.edge_lit(l, Run.data.edge_lamps)
		await _go(l + Vector2(1.6, 0.8))
		_no_foes()
		for k in 30:
			bots._ar_step(DT, Vector2.ZERO)
			await bots._ar_frame()
		var lit: Array = Run.data.edge_lamps
		_say("lamp_%d" % i, not before and lit.size() == i + 1 and Land.edge_lit(l, lit) and (walk._flames[i] as Node3D).visible, "lit=%d before=%s" % [lit.size(), before])
	# The lit way: no step of it from the parsonage's lantern to the farm is in the mist.
	var way: Array = [Land.LAMP_HOME]
	way.append_array(lamps)
	way.append(Land.WITHENS)
	var dark := 0
	for i in way.size() - 1:
		var n := int((way[i + 1] - way[i]).length() / 0.5)
		for k in n + 1:
			dark += int(not Land.edge_lit((way[i] as Vector2).lerp(way[i + 1], float(k) / n), Run.data.edge_lamps))
	_say("lit_way", dark == 0, "dark_steps=%d" % dark)
	_say("mist_off_it", not Land.edge_lit(Vector2(380, 215), Run.data.edge_lamps) and not Land.edge_lit(Vector2(470, 270), Run.data.edge_lamps) and Land.edge_lit(Vector2(300, 300), []))
	# Cath: put the quest at her step, meet her at the farm, lose her in the mist, find her again, walk her home.
	Quests.road(true)
	var steps: Array = Quests.QUESTS["edge_ghost"].steps
	var at := -1
	for i in steps.size():
		if String(steps[i].do) == "escort":
			at = i
	Run.data.quests["edge_ghost"] = {"step": at}
	await _go(Land.WITHENS + Vector2(5, 4))
	for k in 40:
		bots._ar_step(DT, Vector2.ZERO)
		await bots._ar_frame()
	_say("cath_waits", walk._state == "wait" and walk._cath != null, "state=%s" % walk._state)
	await _along([Land.WITHENS + Vector2(1.5, 1.5)], 6.0)
	for k in 20:
		bots._ar_step(DT, Vector2.ZERO)
		await bots._ar_frame()
	_say("cath_follows", walk._state == "with", "state=%s" % walk._state)
	await _along([Land.WITHENS + Vector2(4, 16), Land.WITHENS + Vector2(4, 30)], 12.0)
	# Her seconds in the dark are the clock's own, not the robot's steps: wait for them, however fast the frames come.
	for k in 900:
		if walk._state == "wait":
			break
		bots._ar_step(DT, Vector2.ZERO)
		await bots._ar_frame()
	_say("cath_lost", walk._state == "wait" and Land.edge_lit(Vector2(walk._cath.position.x, walk._cath.position.z), Run.data.edge_lamps), "state=%s at=%.1f,%.1f" % [walk._state, walk._cath.position.x, walk._cath.position.z])
	var back: Array = [Vector2(walk._cath.position.x + 1.0, walk._cath.position.z + 1.0)]
	await _along(back, 12.0)
	for k in 20:
		bots._ar_step(DT, Vector2.ZERO)
		await bots._ar_frame()
	_say("cath_found", walk._state == "with", "state=%s" % walk._state)
	var home: Array = [Land.WITHENS + Vector2(-2.0, 5.5), Land.WITHENS + Vector2(-9.0, 5.5)]  # out by the yard's open side
	for i in range(lamps.size() - 1, -1, -1):
		home.append(lamps[i] + Vector2(0.0, 2.0))
	home.append(Land.LAMP_HOME + Vector2(-1.5, 2.5))
	home.append(Vector2(300.5, 255.0))
	_no_foes()
	var reached := await _along(home, 160.0, 0.85)  # at a run: a hero who sprints leaves her behind
	for k in 30:
		bots._ar_step(DT, Vector2.ZERO)
		await bots._ar_frame()
	_say("cath_home", reached and walk._state == "home" and int(Quests.state("edge_ghost").get("step", -1)) == at + 1, "reached=%s state=%s step=%s at=%.1f,%.1f" % [reached, walk._state, Quests.state("edge_ghost").get("step", -1), ow.hero_pos.x, ow.hero_pos.z])
	Run.data.quests.erase("edge_ghost")
	for r in Land.ROADS.size():
		var road: Array = Land.ROADS[r]
		if road[-1].y > Land.Z_MAX and road[-1].x < Land.EDGE_X:
			await _road(r, road)
	for pl in Land.PLACES:
		if pl.pos.y < Land.Z_MAX or pl.pos.x > Land.EDGE_X:
			continue
		await _go(pl.pos)
		var spots := 0
		for i in 48:
			var q: Vector2 = pl.pos + Vector2.from_angle(TAU * i / 16.0) * (1.4 + 0.3 * int(i / 16.0))
			if ow.mover.is_free(Vector3(q.x, 0, q.y)):
				_put(q, -INF, pl.pos - q)
				bots._ar_step(DT, Vector2.ZERO, true)
				spots += int(ow.near.get("id", "") == pl.id)
		_say("place_" + String(pl.id), spots > 0, "spots=%d/48" % spots)

extends "res://scripts/scity_bot.gd"
## ---- The pictures and walks of the south villages' new quarters, Hawton's Tup Mart and Howarth's Inkpen Yard (docs/CITIES.md, "Round
## three", overworld_hcity.gd), beside Saltcote's (scity_bot.gd, whose moves it uses); delf_bot.gd loads this. `--autoplay=gather --delf-test
## --hcity-shot=N` holds picture N, or goes through N,N,N. `--hcity-test` instead walks to each of the eight places from the nearest road,
## up both spur roads, in and out of the ring and up its benches, printing "HCITY <name> ok ..." or "HCITY <name> FAIL ...", then
## "HCITY done: N ok, M FAIL".

const SOUTH_IDS := ["mart", "eddie", "pens", "tupp", "press", "inkpen", "easel", "bran"]
## [name, camera, looking at, hero, hero's turn in degrees], heights over the ground of the quarter it is in.
const SOUTH_VIEWS := [
	["mart", Vector3(505.4, 3.6, 311.6), Vector3(492.6, 2.6, 298.6), Vector2(499.4, 305.2), 50.0],
	["ring", Vector3(496.6, 2.6, 302.8), Vector3(488.6, 1.5, 298.4), Vector2(492.8, 300.6), 70.0],
	["pens", Vector3(501.4, 2.5, 295.6), Vector3(500.2, 1.5, 286.6), Vector2(498.9, 292.2), -10.0],
	["scale", Vector3(499.0, 2.5, 303.4), Vector3(505.2, 1.9, 298.0), Vector2(501.2, 299.0), -90.0],
	["mart_over", Vector3(515, 21, 318), Vector3(496, 0, 295), Vector2(500.4, 304), 0.0],
	["van", Vector3(491.8, 2.7, 290.0), Vector3(486.4, 1.5, 289.0), Vector2(489.0, 291.6), 60.0],
	["yard", Vector3(284.0, 3.8, 300.4), Vector3(271.4, 1.9, 288.0), Vector2(278.2, 295.8), 60.0],
	["press", Vector3(274.9, 2.3, 288.2), Vector3(271.4, 1.9, 284.4), Vector2(269.7, 287.9), 0.0],
	["studio", Vector3(269.6, 2.5, 294.2), Vector3(262.4, 1.6, 291.4), Vector2(266.2, 290.4), 100.0],
	["easel", Vector3(266.0, 2.0, 291.9), Vector3(262.6, 1.6, 291.5), Vector2(266.6, 288.4), 100.0],
	["yard_over", Vector3(288, 20, 311), Vector3(271, 0, 289), Vector2(276, 295), 0.0],
	["yard_west", Vector3(266.8, 4.6, 302.4), Vector3(277.4, 2.6, 287.4), Vector2(269.8, 296.6), -60.0],
	["bales", Vector3(484.6, 2.4, 312.6), Vector3(486.6, 1.3, 306.6), Vector2(489.8, 310.0), 40.0],
	["mart_road", Vector3(487.0, 6.0, 322.0), Vector3(496, 3.0, 300), Vector2(494, 316.2), 0.0],
	["mart_eye", Vector3(500.7, 1.7, 309.6), Vector3(494.0, 2.2, 299.0), Vector2(502.4, 305.4), 40.0],
	["yard_eye", Vector3(286.4, 1.7, 299.4), Vector3(274.0, 2.2, 291.0), Vector2(283.4, 296.0), 50.0],
	["bill", Vector3(284.0, 1.8, 299.8), Vector3(279.6, 1.4, 300.9), Vector2(282.6, 303.0), 90.0],
	["van_door", Vector3(488.4, 2.0, 293.6), Vector3(486.2, 1.4, 289.4), Vector2(489.8, 291.4), 60.0],
	["bits_crooks", Vector3(504.2, 1.8, 293.6), Vector3(508.2, 1.1, 294.3), Vector2(502.0, 291.6), 90.0],
	["bits_urn", Vector3(505.4, 1.9, 307.2), Vector3(506.8, 0.9, 304.2), Vector2(503.0, 307.6), 0.0],
	["bits_dip", Vector3(491.9, 2.0, 310.6), Vector3(489.7, 0.5, 308.3), Vector2(494.6, 310.8), 0.0],
	["bits_tally", Vector3(488.6, 1.5, 308.2), Vector3(489.6, 0.8, 305.0), Vector2(493.6, 309.6), 0.0],
	["bits_boots", Vector3(489.0, 1.6, 292.0), Vector3(487.4, 0.9, 289.6), Vector2(491.2, 291.6), 60.0],
	["bits_ink", Vector3(279.8, 1.9, 293.6), Vector3(278.0, 0.9, 289.9), Vector2(275.2, 293.4), 0.0],
	["bits_reams", Vector3(273.0, 1.9, 297.8), Vector3(273.5, 0.8, 301.3), Vector2(276.4, 297.2), 0.0],
	["bits_brazier", Vector3(264.4, 1.9, 300.2), Vector3(261.8, 0.5, 297.5), Vector2(266.8, 301.2), 30.0],
	["bits_rival", Vector3(282.6, 1.7, 291.6), Vector3(285.4, 1.2, 289.1), Vector2(280.4, 292.4), 0.0],
	["bits_paws", Vector3(279.2, 2.4, 293.4), Vector3(281.8, 1.4, 287.2), Vector2(276.4, 294.6), 0.0],
	["bits_yard", Vector3(270.0, 2.6, 297.0), Vector3(275.4, 0.4, 290.8), Vector2(268.2, 296.0), 0.0],
]


func _say(name: String, ok: bool, kv := "") -> void:
	all += 1
	good += int(ok)
	print("HCITY %s %s %s" % [name, "ok" if ok else "FAIL", kv])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hcity-flock"):
			await (load("res://scripts/flock_bot.gd") as GDScript).new(bots, ow).run()  # Marigold's sheep trial
			return
		if a.begins_with("--hcity-board="):
			await (load("res://scripts/south_board_bot.gd") as GDScript).new(bots, ow).run()  # the two games' best-times boards
			return
		if a.begins_with("--hcity-shot="):
			var list := a.trim_prefix("--hcity-shot=").split(",")
			for i in list.size():
				await _look(SOUTH_VIEWS[int(list[i])], i == list.size() - 1)
			return
	await _south()
	print("HCITY done: %d ok, %d FAIL" % [good, all - good])
	ow.get_tree().quit()


func _look(s: Array, hold: bool) -> void:
	await _go(s[3], deg_to_rad(s[4]))
	for i in 20:
		bots._ar_step(DT, Vector2.ZERO)
	_no_foes()
	var up := Vector3.UP * (Land.MART_Y if float(s[1].x) > 400.0 else Land.INKPEN_Y)
	ow.hud.visible = false
	var t := 0
	while hold or t < SCITY_HOLD:
		if t == 15:
			print("HCITY frame %s draws=%d prims=%d" % [s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = s[1] + up
		ow.cam.look_at(s[2] + up)
		ow.cam.fov = 62.0
		await bots._ar_frame()
		t += 1


func _south() -> void:
	for id: String in SOUTH_IDS:
		await _reach(id)
	for r in Land.ROADS.size():
		var road: Array = Land.ROADS[r]
		if road.back() == Vector2(280.5, 295.5) or road.back() == Vector2(500.5, 305.5):
			await _road(r, road)
	_no_foes()
	await _walk("ring_in", Vector2(500.5, 305.5), Vector2(493.0, 300.2))
	await _walk("ring_to_pens", Vector2(493.0, 298.6), Vector2(499.0, 292.4))
	await _walk("ring_round", Vector2(484.0, 303.4), Vector2(484.4, 294.6))
	await _walk("benches", Vector2(494.2, 302.6), Vector2(489.6, 303.6))
	_say("benches_up", ow.mover._feet > Land.MART_Y + 0.6, "feet=%.2f" % (ow.mover._feet - Land.MART_Y))
	await _walk("by_the_scale", Vector2(502.0, 303.0), Vector2(502.0, 295.6))
	await _walk("yard_across", Vector2(280.5, 295.5), Vector2(267.6, 293.6))
	await _walk("hall_side", Vector2(274.6, 292.0), Vector2(274.6, 286.8))
	await _walk("behind_hall", Vector2(266.0, 280.6), Vector2(277.0, 280.2))
	# Nothing but people within a body's reach of 3.6 m of a road, and the mart is out of the Edge's mist.
	var hit := ""
	for part: Rect2 in [Rect2(482, 282, 26, 32), Rect2(257, 276, 29, 30)]:
		await _go(part.get_center())
		for i in 72:
			for k in 80:
				var p: Vector2 = part.position + Vector2(i, k) * 0.4
				if part.has_point(p) and Land.road_dist(p.x, p.y) < 3.2 and ow.terrain._blocked(Vector3(p.x, 0, p.y)) and not Land.PLACES.any(func(x: Dictionary) -> bool: return x.pos.distance_to(p) < 1.2):
					hit += " %.0f,%.0f" % [p.x, p.y]
	_say("road_room", hit == "", hit)
	_say("no_mist", Land.biome(Land.MART.x, Land.MART.y) == "nab" and Land.biome(Land.MART.x - 12.0, Land.MART.y) == "nab", Land.biome(Land.MART.x, Land.MART.y))

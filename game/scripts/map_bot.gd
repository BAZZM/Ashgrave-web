extends RefCounted
## ---- The maps test (tools/check.js scenario `map`): `--autoplay=gather --map-test`. Paints the land's picture and holds
## it against land.gd, then asks what both maps tell: who is near and who is not, a rival camp only once found, clanmates
## from anywhere, the flag, the zoom and the corner map's sizes. Prints "MAP <name> ok=..." per check and "MAP done".
## `--map-shot=x,z,yaw,zoom[,posts]` (so many of survey.gd's posts answered) stands there instead with the corner map up, or the full map when zoom is over 0 (MAP_OUT in
## the environment: where a desktop run saves the picture).

const LandMap := preload("res://scripts/land_map.gd")
const Mini := preload("res://scripts/world_hud_mini.gd")

var bots
var ow


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("MAP %s ok=%s %s" % [name, ok, kv])


func _go(p: Vector2, yaw := 0.0) -> void:
	bots._ar_put(Vector3(p.x, 0, p.y), yaw)
	await bots._ar_ready(ow.hero_pos)
	ow._collect_ents()


func _count(kind: String) -> int:
	return Mini.about(ow, 200.0).filter(func(m: Array) -> bool: return m[0] == kind).size()


func _tap(at: Vector2, to := Vector2.INF) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = at if down or to == Vector2.INF else to
		e.pressed = down
		if not down and to != Vector2.INF:
			var d := InputEventScreenDrag.new()
			d.position = to
			d.relative = to - at
			ow.hud._input(d)
		ow.hud._input(e)


func run() -> void:
	Engine.time_scale = 1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--survey-"):
			await (load("res://scripts/survey_bot.gd") as GDScript).new(bots, ow).run()
			return
		if a.begins_with("--map-shot="):
			await _shot(a.trim_prefix("--map-shot=").split_floats(","))
			return
	var hud: WorldHud = ow.hud
	hud.screen = ""
	var worst := 0
	var frames := 0
	while not LandMap.done() and frames < 20000:
		var t := Time.get_ticks_usec()
		LandMap.work(Vector2(0, 20), 2.0)
		worst = maxi(worst, Time.get_ticks_usec() - t)
		frames += 1
	var img := LandMap.tex.get_image()
	var b := LandMap.bounds()
	_say("picture", LandMap.done() and img.get_size() == Vector2i((b.size / LandMap.grain()).ceil()), "size=%s steps=%d worst_ms=%.1f" % [img.get_size(), frames, worst / 1000.0])
	# Deep water is blue and dry ground is not, wherever both are clear of the shore.
	var wrong := 0
	var asked := 0
	for j in range(8, int(b.size.y / 10.0) - 2):
		for i in range(2, int(b.size.x / 10.0) - 2):
			var p := b.position + Vector2(i, j) * 10.0
			var high := Land.height(p.x, p.y) - Land.WATER_Y
			if absf(high) < 0.9 or Land.deck(p.x, p.y) > -9.0 or Land.on_bridge(p.x, p.y) or p.distance_to(Land.VILLAGE) < 50.0 or Land.road_dist(p.x, p.y) < 6.0:
				continue
			var c := img.get_pixelv(Vector2i((p - b.position) / LandMap.grain()))
			if c.a < 0.9 or c.v < 0.4:
				continue
			asked += 1
			if (c.b > c.r + 0.06) != Land.is_water(p.x, p.y) and Land.biome(p.x, p.y) != "ruins":
				wrong += 1
	_say("water", asked > 500 and wrong <= asked / 100, "asked=%d wrong=%d" % [asked, wrong])
	_say("names", LandMap.names().size() == Land.BIOMES.size() and (load("res://scripts/land_map_ink.gd") as GDScript).signs().get_surface_count() == 1, "regions=%d" % LandMap.names().size())

	await _go(Vector2(60, 110))
	var foes := _count("foe")
	var past := Mini.about(ow, 200.0).filter(func(m: Array) -> bool: return m[1].distance_to(Vector2(ow.hero_pos.x, ow.hero_pos.z)) > Mini.REACH + 0.1)
	_say("near", foes > 0 and past.is_empty(), "foes=%d past=%d" % [foes, past.size()])
	Online.players = {"near": {"n": "Near", "cl": 9, "x": 70.0, "z": 104.0, "eq": {}, "seen": Time.get_ticks_msec() + 60000},
		"far": {"n": "Far", "cl": 9, "x": 140.0, "z": 40.0, "eq": {}, "seen": Time.get_ticks_msec() + 60000}}
	ow.remotes._tick_remote(0.1)
	var told := Mini.about(ow, 200.0).filter(func(m: Array) -> bool: return m[0] == "player")
	_say("players", told.size() == 1 and String(told[0][3]).begins_with("Near"), "told=%d" % told.size())
	Online.players = {}
	ow.remotes._tick_remote(0.1)
	await _go(Vector2(0, 30))
	_say("village", _count("work") >= 4 and _count("folk") + _count("ask") >= 3, "work=%d folk=%d ask=%d" % [_count("work"), _count("folk"), _count("ask")])

	var clan: GDScript = load("res://scripts/clan.gd")
	ow.clans()  # reads the save, and tidies what it finds there
	var held: Variant = Run.data.rival
	Run.data.rival = {"name": "Hidden Band", "cord": "indigo", "mask": "crow", "claims": [[-7, -3], [-6, -3]]}
	var hidden := Mini.land(ow)
	Run.data.rival.seen = true
	var found := Mini.land(ow)
	_say("camp", hidden.all(func(q: Array) -> bool: return q[2] == "") and found.any(func(q: Array) -> bool: return q[2] == "Hidden Band"),
		"hidden=%d found=%d square=%s" % [hidden.size(), found.size(), clan.SQUARE])
	Run.data.rival = held

	hud.open("map")
	await ow.get_tree().process_frame
	await ow.get_tree().process_frame
	hud.map.look(LandMap.bounds().get_center(), 1.0)
	Mini.pin = Vector2.INF
	var want := Vector2(-150, -60)
	_tap(hud.map._map_point(want.x, want.y))
	_say("flag", hud.screen == "map" and Mini.pin.distance_to(want) < 1.0, "at=%s" % Mini.pin)
	_tap(hud.map._map_point(want.x, want.y))
	_say("unflag", Mini.pin == Vector2.INF)
	var spot: Vector2 = hud.map._area().get_center() + Vector2(60, 40)
	var under: Vector2 = hud.map._place_at(spot)
	hud.map._zoom_at(spot, 3.0)
	var kept: float = under.distance_to(hud.map._place_at(spot))
	var mid: Vector2 = hud.map._mid
	_tap(spot, spot + Vector2(-80, 0))
	_say("zoom", kept < 0.1 and hud.map._zoom == 3.0 and hud.map._mid.x > mid.x + 5.0 and Mini.pin == Vector2.INF, "kept=%.2f moved=%.1f" % [kept, hud.map._mid.x - mid.x])
	_tap(hud._close_rect().get_center())
	await ow.get_tree().process_frame
	_say("close", hud.screen == "" and hud.map._back == null)

	Run.data.settings.erase("mini")
	var small: bool = Mini.size_name() == "small"
	var mini: Variant = hud._part("mini")
	var up: bool = mini.shown()
	_tap(mini.centre())
	var opened: bool = hud.screen == "map"
	hud.screen = ""
	var sizes: Array = []
	for i in 3:
		Mini.step()
		sizes.append(Mini.size_name())
	_say("corner", small and up and opened and sizes == ["large", "off", "small"], "up=%s opened=%s sizes=%s" % [up, opened, sizes])
	print("MAP done")
	ow.get_tree().quit()


func _shot(a: PackedFloat64Array) -> void:
	await _go(Vector2(a[0], a[1]), a[2])
	ow.cam_yaw = a[2]
	Run.captions.clear()
	if a.size() > 4:
		Run.data["survey"] = {}
		for i in int(a[4]):
			Run.data.survey[(load("res://scripts/survey.gd") as GDScript).POSTS[i][0]] = [0, 1, 1, 0, 2][i % 5]
	while not LandMap.done():
		LandMap.work(Vector2(a[0], a[1]), 200.0)
	Mini.pin = Vector2(a[0] + 90.0, a[1] - 40.0)
	if a[3] > 0.0:
		ow.hud.open("map")
		await ow.get_tree().process_frame
		await ow.get_tree().process_frame
		ow.hud.map.look(Vector2(a[0], a[1]), a[3])
	for i in 20:
		await ow.get_tree().process_frame
	if OS.get_environment("MAP_OUT") != "":
		ow.get_viewport().get_texture().get_image().save_png(OS.get_environment("MAP_OUT"))
	print("MAP shot")

extends "res://scripts/strid_bot.gd"
## ---- Malhollow's pictures and climbs (docs/MALHOLLOW.md, overworld_cove.gd), beside the Strid's (strid_bot.gd, whose moves
## it uses) and the Delf's (delf_bot.gd, which loads this). `--autoplay=gather --delf-test --cove-shot=N` holds picture N, or
## goes through N,N,N. `--cove-test` instead climbs Gordle Scar ledge by ledge onto the plateau, tries the cliff's face on
## foot, walks the roads (the stair among them) and looks at every place, printing "COVE <name> ok=..." and "COVE done".

var Cove: GDScript = load("res://scripts/overworld_cove.gd")

## [name, camera, looking at, hero, hero's turn in degrees], heights over the ground under each.
const PICS := [
	["cove", Vector3(447, 4.0, -112), Vector3(450, 13, -176), Vector2(449, -126), 0.0],
	["foot", Vector3(444, 3.0, -150), Vector3(456, 16, -178), Vector2(449, -160), 0.0],
	["scar", Vector3(560, 3.4, -122), Vector3(560, 12, -170), Vector2(559, -132), 0.0],
	["scar_up", Vector3(557, 5.0, -146), Vector3(562, 16, -180), Vector2(560, -144), 0.0],
	["foss", Vector3(509, 3.0, -104), Vector3(503.4, 2.2, -119), Vector2(506.6, -110), 20.0],
	["fold", Vector3(450, 3.6, -126), Vector3(440, 1.0, -137), Vector2(446, -131), 40.0],
	["pavement", Vector3(436, 5.0, -200), Vector3(456, 0.5, -186), Vector2(446, -192), -100.0],
	["rim", Vector3(478, 6.0, -196), Vector3(450, -14, -150), Vector2(470, -186), 30.0],
	["stair", Vector3(404, 5.0, -128), Vector3(396, 14, -176), Vector2(398, -138), 0.0],
	["over", Vector3(470, 110, -40), Vector3(470, 0, -150), Vector2(446, -120), 0.0],
]


func _say(name: String, ok: bool, kv := "") -> void:
	print("COVE %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cove-shot="):
			var list := a.trim_prefix("--cove-shot=").split(",")
			for i in list.size():
				await _pic(int(list[i]), i == list.size() - 1)
			return
	await _climbs()
	print("COVE done")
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
			print("COVE frame %d %s draws=%d prims=%d" % [n, s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 62.0
		await bots._ar_frame()
		t += 1


func _climbs() -> void:
	var s: Vector2 = Land.SCAR
	var g: float = Land.SCAR_Y
	await _go(s + Vector2(0, -3))
	_no_foes()
	var L: Array = Cove.LEDGES
	var mid := func(i: int) -> Vector2: return s + Vector2(L[i][0], L[i][1])
	# Gordle Scar: onto the first ledge from the gorge floor, then side to side; the sixth needs the second jump.
	_climb("ledge_1", s + Vector2(-3.0, -2.6), -INF, mid.call(0), 3.0, false, g + L[0][4])
	for i in range(1, L.size()):
		var from: Vector2 = mid.call(i - 1) + Vector2(-1.6 if L[i][0] > 0.0 else 1.6, 1.4)
		_climb("ledge_%d" % (i + 1), from, g + L[i - 1][4], mid.call(i), 1.4, float(L[i][4]) - float(L[i - 1][4]) > 3.0, g + L[i][4])
		await bots._ar_ready(ow.hero_pos)
		_no_foes()
	# Off the last ledge onto the plateau, at the head of the gorge.
	var last: Vector2 = mid.call(L.size() - 1)
	_climb("top", last + Vector2(0, 1.0), g + L[-1][4], Vector2(last.x, Land.SCAR_END - 4.0), 1.0, false, Land.COVE_TOP)
	_put(Cove.CHEST + Vector2(-1.3, 0), -INF, Vector2(1, 0))
	bots._ar_step(DT, Vector2.ZERO, true)
	_say("chest", ow.near.get("id", "") == Cove.CHEST_ID and absf(ow.hero_pos.y - Land.COVE_TOP) < 0.2, "near=%s y=%.2f" % [ow.near.get("id", ""), ow.hero_pos.y])
	# The cliff cannot be walked up: at the Cove's foot, at the straight face, at the gorge's side and beside the stair.
	for w: Array in [["cove", Vector2(450, -168), Vector2(450, -186)], ["face", Vector2(500, -134), Vector2(500, -150)], ["gorge", Vector2(562, -160), Vector2(574, -160)], ["stair_side", Vector2(396, -160), Vector2(408, -160)]]:
		await _go(w[1])
		_no_foes()
		_put(w[1], -INF, w[2] - w[1])
		var start: float = ow.hero_pos.y
		for i in 240:
			bots._ar_step(DT, Vector2(0, -1))
		_say("wall_" + String(w[0]), ow.hero_pos.y < start + 2.0 and Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(w[2]) > 6.0, "y=%.2f from=%.2f at=%.1f,%.1f" % [ow.hero_pos.y, start, ow.hero_pos.x, ow.hero_pos.z])
	var boss := Vector3(459, Land.COVE_TOP, -188)
	await _go(Vector2(boss.x, boss.z))
	_say("boss_ground", ow.mover.is_free(boss) and absf(Land.walk_height(boss.x, boss.z) - Land.COVE_TOP) < 0.1 and not ow.mover.on_top(), "ground=%.2f" % Land.walk_height(boss.x, boss.z))
	for r in Land.ROADS.size():
		var road: Array = Land.ROADS[r]
		if road[-1].x > Land.STRID_X and road[-1].y < Land.EAST_Z:
			await _road(r, road)
			if road[-1].y < Land.STAIR_END:
				_say("stair_top", absf(ow.hero_pos.y - Land.COVE_TOP) < 0.3, "y=%.2f" % ow.hero_pos.y)
	for pl in Land.PLACES:
		if pl.pos.x < Land.STRID_X or pl.pos.y > Land.EAST_Z:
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

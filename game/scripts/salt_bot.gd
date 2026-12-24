extends "res://scripts/strid_bot.gd"
## ---- Saltcote's pictures and walks (docs/SALTCOTE.md, overworld_salt.gd), beside the Strid's (strid_bot.gd, whose moves it
## uses); delf_bot.gd loads this. `--autoplay=gather --delf-test --salt-shot=N` holds picture N, or goes through N,N,N.
## `--salt-test` instead walks the road, the mill's passage, the rows' lanes and the weir and looks at every place, printing
## "SALT <name> ok=..." and "SALT done".

## As strid_bot.gd VIEWS.
const SALT_VIEWS := [
	["mill", Vector3(389, 9.0, -31), Vector3(411, 6.5, -2), Vector2(403, -19.0), 200.0],
	["mill_river", Vector3(396, 5.5, 27), Vector3(410, 6.5, 0), Vector2(406, 5.6), 180.0],
	["yard", Vector3(407.6, 3.6, -21.5), Vector3(422, 1.8, -9.6), Vector2(415.6, -15.6), 240.0],
	["forge", Vector3(402.6, 3.4, -17.6), Vector3(392.6, 1.9, -11), Vector2(396.2, -12), 90.0],
	["rows", Vector3(381, 13, -26), Vector3(410, 0, -45), Vector2(406, -31), 0.0],
	["lane", Vector3(428.6, 2.8, -40.6), Vector3(400, 2.0, -40.6), Vector2(421, -40.4), 90.0],
	["weir", Vector3(377.5, 5.2, 2.6), Vector3(390.6, 0.8, 9.6), Vector2(386.6, 4.2), 210.0],
	["weir_low", Vector3(399.8, 3.4, 18.6), Vector3(388, 0.8, 9), Vector2(385.6, 10), 0.0],
	["street", Vector3(376, 4.2, -21.6), Vector3(398, 2.4, -23.4), Vector2(386, -22), -90.0],
	["shops", Vector3(405, 4.0, -19.4), Vector3(394, 1.8, -31), Vector2(400.4, -24), 40.0],
	["gate", Vector3(406.6, 3.4, -20), Vector3(406, 4.6, -4), Vector2(406, -11), 180.0],
	["over", Vector3(372, 48, 32), Vector3(407, 0, -20), Vector2(406, -20), 0.0],
	["centre", Vector3(406, 5.2, -29.5), Vector3(406, 2.6, -14), Vector2(406, -22), 180.0],
	["chimney", Vector3(414, 5.0, -24), Vector3(427, 11.0, -1.4), Vector2(417.5, -17), 210.0],
]


func _say(name: String, ok: bool, kv := "") -> void:
	print("SALT %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salt-shot="):
			var list := a.trim_prefix("--salt-shot=").split(",")
			for i in list.size():
				await _view(int(list[i]), i == list.size() - 1)
			return
	await _test()
	print("SALT done")
	ow.get_tree().quit()


func _view(n: int, hold: bool) -> void:
	var s: Array = SALT_VIEWS[n]
	await _go(s[3], deg_to_rad(s[4]))
	for i in 20:
		bots._ar_step(DT, Vector2.ZERO)
	_no_foes()
	var from: Vector3 = s[1] + Vector3.UP * 1.1
	var to: Vector3 = s[2] + Vector3.UP * 1.1
	ow.hud.visible = false
	var t := 0
	while hold or t < 40:
		if t == 15:
			print("SALT frame %d %s draws=%d prims=%d" % [n, s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 62.0
		await bots._ar_frame()
		t += 1


func _test() -> void:
	for r in Land.ROADS.size():
		var road: Array = Land.ROADS[r]
		if road.back() == Vector2(406, -4):
			await _road(r, road)
	_no_foes()
	await _walk("passage", Vector2(406, -12), Vector2(406, 5.8))
	await _walk("passage_back", Vector2(406, 5.8), Vector2(406, -12))
	await _walk("to_weir", Vector2(386, -20), Vector2(386.4, 3.6))
	var wet: int = ow.mover.dunk_count
	await _walk("weir_over", Vector2(384.6, 2.6), Vector2(387.8, 21.6))
	await _walk("weir_back", Vector2(387.8, 21.6), Vector2(384.6, 2.6))
	_say("weir_dry", ow.mover.dunk_count == wet, "dunks=%d" % (ow.mover.dunk_count - wet))
	await _walk("middle_lane", Vector2(406, -24), Vector2(406, -57))
	for z in [-40.8, -48.2]:
		await _walk("lane_%d" % int(-z), Vector2(384, z), Vector2(428, z))
	await _walk("behind_shops", Vector2(384, -34), Vector2(384, -56))
	await _walk("round_mill", Vector2(425.7, -8), Vector2(425.7, 5.4))
	for pl in Land.PLACES:
		if pl.pos.distance_to(Land.SALT) > 36.0:
			continue
		await _go(pl.pos)
		_no_foes()
		var spots := 0
		var free := 0
		for i in 48:
			var q: Vector2 = pl.pos + Vector2.from_angle(TAU * i / 16.0) * (1.4 + 0.3 * int(i / 16.0))
			if ow.mover.is_free(Vector3(q.x, 0, q.y)):
				_put(q, -INF, pl.pos - q)
				bots._ar_step(DT, Vector2.ZERO, true)
				free += 1
				spots += int(ow.near.get("id", "") == pl.id)
		_say("place_" + String(pl.id), spots > 0, "spots=%d free=%d/48" % [spots, free])

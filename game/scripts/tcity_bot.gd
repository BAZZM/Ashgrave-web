extends "res://scripts/strid_bot.gd"
## ---- The pictures and walks of Toffley's new quarters (docs/CITIES.md, overworld_tcity.gd), beside Saltcote's (salt_bot.gd), with
## strid_bot.gd's moves; delf_bot.gd loads this. `--autoplay=gather --delf-test --tcity-shot=N` holds picture N, or goes through
## N,N,N. `--tcity-test` instead walks to each of the eleven places from the nearest road and looks at it, walks the arcade and the
## street, asks how near the roads anything solid stands, and prints "TCITY <name> ok|FAIL" a line and "TCITY done: N ok, N FAIL".

## As strid_bot.gd VIEWS.
const CITY_VIEWS := [
	["pagoda", Vector3(258.6, 3.6, 62.0), Vector3(269.4, 5.4, 46), Vector2(266.0, 55.4), -20.0],
	["crescent", Vector3(287, 9.0, 60), Vector3(266, 4.2, 43), Vector2(276, 53), 40.0],
	["dojo", Vector3(256.4, 7.4, 57.0), Vector3(262.6, 1.6, 74), Vector2(261.5, 66), 180.0],
	["fire", Vector3(268.8, 3.4, 60.6), Vector3(281, 2.8, 71), Vector2(275.0, 64.2), 220.0],
	["arcade", Vector3(376.6, 3.4, 63.6), Vector3(389, 3.4, 55), Vector2(381.4, 59.4), -60.0],
	["brook_gate", Vector3(366.0, 3.4, 65.4), Vector3(384, 3.6, 59), Vector2(371.4, 63.2), -70.0],
	["forge", Vector3(393.6, 3.4, 61.8), Vector3(400.8, 2.8, 53), Vector2(398, 57.6), 0.0],
	["guildhall", Vector3(392.6, 3.2, 57.6), Vector3(391.6, 4.0, 73), Vector2(389.6, 63.6), 200.0],
	["stalls", Vector3(386.6, 3.0, 60.8), Vector3(379.6, 1.6, 67.4), Vector2(383.2, 63.0), 140.0],
	["wells_over", Vector3(292, 30, 88), Vector3(267, 0, 57), Vector2(270, 58), 0.0],
	["brook_over", Vector3(364, 28, 88), Vector3(388, 0, 60), Vector2(388, 61), 0.0],
	["walk", Vector3(376.2, 2.0, 55.7), Vector3(392, 1.7, 55.5), Vector2(379.4, 55.8), -90.0],
	["behind", Vector3(268, 14, 24), Vector3(268, 4, 48), Vector2(268, 42), 180.0],
	# From the hero's own eyes: along each street both ways, and the dojo's yard from its gate.
	["wells_eye", Vector3(253.4, 1.7, 57.4), Vector3(275, 2.3, 58), Vector2(258.4, 57.0), -90.0],
	["brook_eye", Vector3(377.6, 1.7, 61.4), Vector3(398, 2.4, 60.4), Vector2(383.0, 60.2), -90.0],
	["brook_back", Vector3(406.0, 1.7, 62.6), Vector3(384, 2.4, 60.6), Vector2(400.4, 61.8), 90.0],
	["yard_eye", Vector3(261.9, 1.8, 61.6), Vector3(261.0, 2.0, 74), Vector2(260.6, 66.0), 180.0],
]

var _good := 0
var _bad := 0


func _say(name: String, ok: bool, kv := "") -> void:
	_good += int(ok)
	_bad += int(not ok)
	print("TCITY %s %s %s" % [name, "ok" if ok else "FAIL", kv])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tcity-shot="):
			var list := a.trim_prefix("--tcity-shot=").split(",")
			for i in list.size():
				await _look(CITY_VIEWS[int(list[i])], i == list.size() - 1)
			return
	await _test()
	print("TCITY done: %d ok, %d FAIL" % [_good, _bad])
	ow.get_tree().quit()


func _look(s: Array, hold: bool) -> void:
	await _go(s[3], deg_to_rad(s[4]))
	for i in 20:
		bots._ar_step(DT, Vector2.ZERO)
	_no_foes()
	ow.hud.visible = false
	var t := 0
	while hold or t < 40:
		if t == 15:
			print("TCITY frame %s draws=%d prims=%d" % [s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = s[1] + Vector3.UP
		ow.cam.look_at(s[2] + Vector3.UP)
		ow.cam.fov = 62.0
		await bots._ar_frame()
		t += 1


static func _mine(p: Vector2) -> bool:
	return p.distance_to(Land.WELLS) < Land.PADS[0][1] or p.distance_to(Land.BROOK) < Land.PADS[1][1]


## The nearest point of any road to p.
static func _road_point(p: Vector2) -> Vector2:
	var best := Vector2.INF
	for road: Array in Land.ROADS:
		for i in road.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, road[i], road[i + 1])
			if best == Vector2.INF or q.distance_to(p) < best.distance_to(p):
				best = q
	return best


func _test() -> void:
	var n := 0
	for pl in Land.PLACES:
		if not _mine(pl.pos):
			continue
		n += 1
		# On foot, straight at it from the road, until its prompt is up: nothing in between, nothing in the way at the end.
		var from := _road_point(pl.pos)
		await _go(from)
		_no_foes()
		_put(from, -INF, pl.pos - from)
		var t := 0.0
		var got := false
		while t < 12.0 and not got:
			var v: Vector2 = pl.pos - Vector2(ow.hero_pos.x, ow.hero_pos.z)
			ow.cam_yaw = atan2(-v.x, -v.y)
			bots._ar_step(DT, Vector2(0, -0.6) if v.length() > 0.3 else Vector2.ZERO, true)
			got = ow.near.get("id", "") == pl.id and v.length() < 2.6
			t += DT
		var free := 0
		for i in 48:
			var q: Vector2 = pl.pos + Vector2.from_angle(TAU * i / 16.0) * (1.3 + 0.3 * int(i / 16.0))
			free += int(ow.mover.is_free(Vector3(q.x, 0, q.y)))
		_say("place_" + String(pl.id), got and free >= 20, "t=%.1f at=%.1f,%.1f near=%s free=%d/48" % [t, ow.hero_pos.x, ow.hero_pos.z, ow.near.get("id", ""), free])
	_say("eleven_places", n == 11, "n=%d" % n)
	await _walk("arcade_west", Vector2(372.6, 56.0), Vector2(381.0, 56.0))
	await _walk("arcade_east", Vector2(395.4, 55.8), Vector2(385.6, 55.8))
	await _walk("street", Vector2(376, 61), Vector2(403, 61))
	await _walk("crescent", Vector2(260.6, 45.0), Vector2(264.6, 41.2))
	await _walk("round_pagoda", Vector2(263.0, 42.0), Vector2(273.0, 42.0))
	await _walk("into_dojo", Vector2(260.9, 57.0), Vector2(260.9, 72.4))
	# The way up the pagoda: the first roof from the forecourt, the second from the first.
	var P: Vector2 = (load("res://scripts/overworld_tcity.gd") as GDScript).PAGODA
	var g := Land.height(P.x, P.y)
	_climb("pagoda_1", P + Vector2(9.2, 0), -INF, P, 1.6, true, g + 3.85)
	_climb("arcade_roof", Vector2(389.7, 61.0), -INF, Vector2(389.7, 50), 1.6, true, g + 3.4)
	_climb("scaffold", Vector2(398.0, 65.4), -INF, Vector2(398.0, 74), 1.4, true, Land.height(393.5, 74.2) + 2.62)
	# How near a road's line a body is first stopped: a thing 3.6 m off it stops one a body's half width sooner. (Toffley's own bent
	# pine by the spur's west end is the nearest.)
	var near := INF
	var where := Vector2.ZERO
	for mid: Vector2 in [Land.WELLS, Land.BROOK]:
		await _go(mid)
		for i in 30:
			await bots._ar_frame()
		for road: Array in Land.ROADS:
			for i in road.size() - 1:
				for k in int(road[i].distance_to(road[i + 1]) * 2.0) + 1:
					var p: Vector2 = (road[i] as Vector2).move_toward(road[i + 1], k * 0.5)
					if p.distance_to(mid) > 24.0:
						continue
					for a in 16:
						for r in [1.0, 2.0, 3.0]:
							var q := p + Vector2.from_angle(TAU * a / 16.0) * float(r)
							if ow.terrain._blocked(Vector3(q.x, 0, q.y)) and Land.road_dist(q.x, q.y) < near:
								near = Land.road_dist(q.x, q.y)
								where = q
	_say("roads_clear", near > 2.9, "nearest=%.2f at=%.1f,%.1f" % [near, where.x, where.y])

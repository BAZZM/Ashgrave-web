extends "res://scripts/salt_bot.gd"
## ---- The pictures and walks of Saltcote's new quarters, Chapel Rise, the Tenter Fields and the Dye Wharf (docs/CITIES.md, overworld_scity.gd);
## delf_bot.gd loads this. `--autoplay=gather --delf-test --scity-shot=N` holds picture N, or goes through N,N,N (each held for
## SCITY_HOLD frames). `--scity-test` instead walks to each of the places from the nearest road, in and out of the
## bell frame and along the lanes between the cloth, printing "SCITY <name> ok ..." or "SCITY <name> FAIL ...", then
## "SCITY done: n of m ok".

const City := preload("res://scripts/overworld_scity.gd")
const SCITY_HOLD := 40
const PLACE_IDS := ["chapel", "enoch", "school", "pegg", "tenter", "silas", "salt_cross", "ottoline", "salt_board", "wharf_vats", "mordant", "bywater"]
## As salt_bot.gd SALT_VIEWS.
const SCITY_VIEWS := [
	["chapel", Vector3(369.6, 2.6, -30.6), Vector3(367.4, 4.0, -50), Vector2(367.4, -36.4), 0.0],
	["rise", Vector3(376.0, 7.6, -17.0), Vector3(365.4, 2.6, -42), Vector2(368, -25), 20.0],
	["bell_frame", Vector3(362.2, 1.7, -41.6), Vector3(355.4, 3.2, -48.6), Vector2(359.4, -44.4), 50.0],
	["school", Vector3(371.4, 3.8, -29.4), Vector3(378.0, 1.4, -39.6), Vector2(375.2, -35.4), -20.0],
	["rows", Vector3(358.4, 3.0, -26.6), Vector3(356.6, 2.0, -41), Vector2(359.0, -32.4), 0.0],
	["fields", Vector3(447.8, 6.4, -23.4), Vector3(450.4, 1.8, -46), Vector2(446.0, -33.4), -10.0],
	["cloth_lane", Vector3(449.0, 1.9, -36.4), Vector3(449.3, 2.6, -52), Vector2(449.1, -41.4), 0.0],
	["market", Vector3(441.6, 3.0, -33.6), Vector3(450.4, 1.8, -27), Vector2(445.6, -31.0), -60.0],
	["sheds", Vector3(442.0, 4.4, -30.2), Vector3(431.0, 1.8, -42), Vector2(436.8, -36.0), 40.0],
	["over_chapel", Vector3(377, 22, -14), Vector3(366, 0, -42), Vector2(368, -26), 0.0],
	["over_fields", Vector3(432, 24, -10), Vector3(448, 0, -42), Vector2(440, -28), 0.0],
	["tall_frame", Vector3(442.6, 3.0, -44.6), Vector3(451.6, 3.4, -55), Vector2(446.0, -49.6), -40.0],
	# From the hero's own eyes: into Chapel Rise off the mill road, back down it, into the market, and along the sheds.
	["rise_in", Vector3(367.6, 1.6, -22.0), Vector3(368.4, 2.2, -44), Vector2(368.6, -27.0), 0.0],
	["rise_out", Vector3(367.6, 1.6, -45.0), Vector3(368.6, 1.7, -24), Vector2(368.8, -40.0), 180.0],
	["market_in", Vector3(438.0, 1.6, -23.6), Vector3(449.0, 2.0, -31), Vector2(441.0, -27.0), -60.0],
	["shed_walk", Vector3(438.6, 1.6, -52.0), Vector3(433.0, 1.6, -30), Vector2(437.6, -47.0), 170.0],
	# The Dye Wharf (16 on): from the far bank, the road's end, the vats, the barge and crane, from above, eye height on the quay, the racks, the stripes.
	["wharf_far", Vector3(446.0, 4.6, 33.0), Vector3(440.0, 0.6, 6.0), Vector2(441.0, 2.0), 180.0],
	["wharf_in", Vector3(437.4, 2.6, -9.0), Vector3(441.6, 1.6, 8.0), Vector2(438.6, -3.6), 190.0],
	["wharf_vats", Vector3(438.6, 3.2, 0.4), Vector3(448.6, 1.2, 8.6), Vector2(441.6, 1.4), 220.0],
	["wharf_barge", Vector3(441.4, 2.6, 13.6), Vector3(430.6, 1.2, 9.4), Vector2(438.4, 7.8), 120.0],
	["wharf_over", Vector3(452.0, 20.0, 30.0), Vector3(443.0, 0.0, 8.0), Vector2(441.0, 2.0), 180.0],
	["wharf_eye", Vector3(449.6, 1.6, 11.0), Vector3(434.0, 2.0, 7.6), Vector2(446.4, 10.2), 100.0],
	["wharf_racks", Vector3(440.6, 1.9, 1.4), Vector3(452.0, 1.8, -2.0), Vector2(443.4, 0.0), 260.0],
	["wharf_stripes", Vector3(438.0, 5.4, 12.0), Vector3(456.0, -0.6, 20.0), Vector2(441.4, 9.3), 250.0],
	["wharf_dolly", Vector3(442.2, 1.9, -0.2), Vector3(444.3, 1.1, 3.8), Vector2(438.8, -2.0), 200.0],
	["wharf_walt", Vector3(437.4, 1.9, 2.4), Vector3(436.2, 1.2, 6.4), Vector2(440.4, 1.0), 160.0],
	["wharf_deck", Vector3(434.6, 2.8, 17.6), Vector3(431.2, 1.0, 11.0), Vector2(438.4, 7.8), 120.0],
	["wharf_house", Vector3(438.4, 3.4, -1.6), Vector3(430.6, 3.2, 6.6), Vector2(441.4, 1.0), 60.0],
	# Its small things: the jackets and the bolts by the lane, the trough and the empties past it, the heron and the fish board on the quay.
	["wharf_bolts", Vector3(438.2, 1.9, -5.0), Vector3(445.0, 1.2, -1.4), Vector2(436.6, -9.0), 230.0],
	["wharf_drip", Vector3(442.6, 1.7, 1.7), Vector3(445.5, 1.1, -1.4), Vector2(437.6, -3.6), 230.0],
	["wharf_trough", Vector3(446.6, 1.8, 1.4), Vector3(452.6, 0.8, 4.4), Vector2(442.6, 0.4), 230.0],
	["wharf_heron", Vector3(446.2, 1.9, 9.8), Vector3(450.2, 1.7, 13.4), Vector2(443.0, 8.9), 230.0],
	["wharf_prints", Vector3(437.0, 2.8, 5.0), Vector3(441.0, 0.2, 9.6), Vector2(440.4, 1.0), 200.0],
]

var good := 0
var all := 0


func _say(name: String, ok: bool, kv := "") -> void:
	all += 1
	good += int(ok)
	print("SCITY %s %s %s" % [name, "ok" if ok else "FAIL", kv])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scity-shot="):
			var list := a.trim_prefix("--scity-shot=").split(",")
			for i in list.size():
				await _view(int(list[i]), i == list.size() - 1)
			return
	await _test()
	print("SCITY done: %d of %d ok" % [good, all])
	ow.get_tree().quit()


func _view(n: int, hold: bool) -> void:
	var s: Array = SCITY_VIEWS[n]
	await _go(s[3], deg_to_rad(s[4]))
	for i in 20:
		bots._ar_step(DT, Vector2.ZERO)
	_no_foes()
	var from: Vector3 = s[1] + Vector3.UP * 1.1
	var to: Vector3 = s[2] + Vector3.UP * 1.1
	ow.hud.visible = false
	var t := 0
	while hold or t < SCITY_HOLD:
		if t == 15:
			print("SCITY frame %d %s draws=%d prims=%d" % [n, s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 62.0
		await bots._ar_frame()
		t += 1


## The nearest point of any road to p.
static func _on_road(p: Vector2) -> Vector2:
	var best := Vector2.INF
	for road: Array in Land.ROADS:
		for i in road.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, road[i], road[i + 1])
			if q.distance_squared_to(p) < best.distance_squared_to(p):
				best = q
	return best


func _test() -> void:
	for id: String in PLACE_IDS:
		await _reach(id)
	# The lanes end to end, and the ways between the cloth.
	for r in Land.ROADS.size():
		var road: Array = Land.ROADS[r]
		if road.back() == Vector2(368, -42.4) or road.back() == Vector2(443.5, -31) or road.back() == Vector2(440, 0):
			await _road(r, road)
	await _walk("cloth_west", Vector2(445.4, -36.6), Vector2(445.4, -53.0))
	await _walk("cloth_east", Vector2(452.9, -37.0), Vector2(452.9, -53.0))
	await _walk("cloth_across", Vector2(440.8, -46.0), Vector2(457.0, -46.0))
	await _walk("back_lane", Vector2(358.8, -26.4), Vector2(358.8, -44.4))
	await _walk("under_bell_frame", Vector2(361.6, -45.0), Vector2(357.0, -48.4))
	await _walk("cross_steps", Vector2(446.4, -30.6), Vector2(448.7, -29.0))
	_say("cross_steps_up", ow.mover._feet > Land.height(449.2, -28.7) + 0.6, "feet=%.2f" % ow.mover._feet)
	# The Dye Wharf: along the quay past the vats, up the counting house's stair, and down the plank onto the barge.
	await _walk("quay", Vector2(439.9, 9.2), Vector2(450.4, 11.4))
	var f: Transform3D = City._wharf_frame()
	var spot := func(x: float, z: float) -> Vector2:
		var p := f * Vector3(x, 0, z)
		return Vector2(p.x, p.z)
	await _walk("quay_on", spot.call(-3.4, -15.0), spot.call(-3.4, -7.6))
	await _walk("counting_stair", spot.call(-8.8, -15.8), spot.call(-8.8, -9.0))
	_say("counting_up", ow.mover._feet > 3.2, "feet=%.2f" % ow.mover._feet)
	await _walk("barge_plank", spot.call(-7.4, -7.4), spot.call(-7.4, -3.4))
	_say("barge_aboard", absf(ow.mover._feet - 0.3) < 0.15, "feet=%.2f" % ow.mover._feet)
	# Nothing but people within a body's reach of 3.6 m of a road, in either quarter.
	var hit := ""
	var lamps: Array = []  # the elflamps stand by the road on purpose; their own check asks how near
	for way: Array in (load("res://scripts/elflamps.gd") as GDScript).get_script_constant_map()["WAYS"]:
		lamps.append_array(way[3])
	for part: Rect2 in [Rect2(350, -55, 30, 28), Rect2(428, -55, 30, 28), Rect2(428, -16, 30, 28)]:
		await _go(part.get_center())
		for i in 75:
			for k in 70:
				var p: Vector2 = part.position + Vector2(i, k) * 0.4
				if Land.road_dist(p.x, p.y) < 3.2 and ow.terrain._blocked(Vector3(p.x, 0, p.y)) and not Land.PLACES.any(func(x: Dictionary) -> bool: return x.pos.distance_to(p) < 1.2) \
						and not lamps.any(func(x: Array) -> bool: return Vector2(x[0], x[1]).distance_to(p) < 1.2):
					hit += " %.0f,%.0f" % [p.x, p.y]
	_say("road_room", hit == "", hit)


## On foot from the nearest road to a place, till its prompt comes up; then how much ground round it is free.
func _reach(id: String) -> void:
	var pl: Dictionary = {}
	for x in Land.PLACES:
		if x.id == id:
			pl = x
	var to: Vector2 = pl.pos
	var from := _on_road(to)
	await _go(from)
	_no_foes()
	_put(from, -INF, to - from)
	var t := 0.0
	var near := ""
	while t < 20.0:
		var v := to - Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if v.length() < 1.7 and near == id:
			break
		ow.hero_yaw = atan2(-v.x, -v.y)
		ow.cam_yaw = ow.hero_yaw
		bots._ar_step(DT, Vector2(0, -0.6), true)
		near = ow.near.get("id", "")
		t += DT
	var short := to.distance_to(Vector2(ow.hero_pos.x, ow.hero_pos.z))
	var at := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var free := 0
	await bots._ar_ready(ow.hero_pos)
	for i in 48:
		var q: Vector2 = to + Vector2.from_angle(TAU * i / 16.0) * (1.4 + 0.3 * int(i / 16.0))
		free += int(ow.mover.is_free(Vector3(q.x, 0, q.y)))
	_say("place_" + id, t < 20.0 and free >= 30, "near=%s from=%.1f,%.1f at=%.1f,%.1f short=%.1f t=%.1f free=%d/48" % [near, from.x, from.y, at.x, at.y, short, t, free])

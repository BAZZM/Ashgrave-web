extends RefCounted
## ---- The east land's pictures and climbs (docs/TOFFLEY.md, overworld_toff.gd), beside the Delf's (delf_bot.gd, which
## loads this). `--autoplay=gather --delf-test --toff-shot=N` holds picture N, or goes through N,N,N with a few seconds each
## (check.js --probe --shots; PROBE_SHOT_MS). `--toff-test` instead climbs the Cow, crosses the bridge and the stepping
## stones and looks at every place, printing "TOFF <name> ok=..." and "TOFF done".

var bots
var ow
var Toff: GDScript = load("res://scripts/overworld_toff.gd")

const DT := 1.0 / 60.0
## Pictures: [name, camera, looking at, hero, hero's turn in degrees]. The heights are over the ground under each.
const SHOTS := [
	["grove", Vector3(306.5, 4.2, 61.6), Vector3(334, 2.6, 60.4), Vector2(313, 62), -90.0],
	["teahouse", Vector3(338, 4.5, 66), Vector3(345, 2.5, 50), Vector2(341, 60), -10.0],
	["town", Vector3(362, 26, 98), Vector3(326, 0, 52), Vector2(330, 66), 0.0],
	["bridge", Vector3(337, 5.0, 25), Vector3(321, 1.2, 15), Vector2(322, 19), 0.0],
	["stones", Vector3(359, 4.5, 29), Vector3(350, 0.5, 15), Vector2(352, 27), 0.0],
	["manor", Vector3(306, 7.5, 57), Vector3(303, 3.0, 36), Vector2(306, 43), 0.0],
	["crosses", Vector3(337.5, 2.8, 42.2), Vector3(340.4, 2.4, 33), Vector2(339, 38), 0.0],
	["baths", Vector3(320.6, 3.4, 113.6), Vector3(309.6, 1.6, 125), Vector2(319.0, 119.6), 230.0],
	["cowcalf", Vector3(383, 6.0, 113), Vector3(391, 6.0, 145), Vector2(388, 128), 180.0],
	["cow", Vector3(384, 10.0, 128), Vector3(402, 6.0, 150), Vector2(389, 136), 180.0],
	["ring", Vector3(338, 5.5, 165), Vector3(347, 0.8, 181), Vector2(343, 173), 190.0],
	["cairn", Vector3(413, 4.0, 163), Vector3(424, 1.0, 178), Vector2(417.5, 173.5), 200.0],
	["badger", Vector3(265.6, 3.4, 152), Vector3(262, 0.9, 156), Vector2(259.6, 157), -80.0],
	["nebstone", Vector3(296, 3.6, 183), Vector3(300, 0.9, 188), Vector2(297.4, 188.6), -80.0],
	["pancake", Vector3(418, 6.4, 128), Vector3(424, 0.8, 132), Vector2(421.4, 134), 270.0],
	["tarn", Vector3(281, 8.0, 142), Vector3(291, 0.8, 138), Vector2(292.6, 141), 0.0],
	["verbeia", Vector3(330, 3.8, -26), Vector3(334, 1.2, -34.5), Vector2(332, -30.4), -30.0],
	["green", Vector3(320.5, 4.6, 64.5), Vector3(311.6, 1.6, 74), Vector2(316.6, 72.4), 60.0],
	["cottages", Vector3(360.5, 4.2, 82), Vector3(367.4, 2.2, 97), Vector2(364.6, 88), 200.0],
	["cottage", Vector3(309, 5.0, 97), Vector3(300, 2.2, 104), Vector2(305, 101), 60.0],
	["gate", Vector3(324, 3.6, 92), Vector3(319, 2.6, 110), Vector2(321.6, 99), 190.0],
	["crossroads", Vector3(331.5, 3.6, 60.5), Vector3(325.4, 1.8, 66.4), Vector2(328.6, 65), 60.0],
	["over", Vector3(345, 75, 150), Vector3(330, 0, 55), Vector2(330, 66), 0.0],
]


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("TOFF %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--toff-shot="):
			var list := a.trim_prefix("--toff-shot=").split(",")
			for i in list.size():
				await _shot(int(list[i]), i == list.size() - 1)
			return
	await _test()
	print("TOFF done")
	ow.get_tree().quit()


func _go(p: Vector2, yaw := 0.0) -> void:
	bots._ar_put(Vector3(p.x, 0, p.y), yaw)
	await bots._ar_ready(ow.hero_pos)


func _shot(n: int, hold: bool) -> void:
	var s: Array = SHOTS[n]
	await _go(s[3], deg_to_rad(s[4]))
	bots._ar_step(DT, Vector2.ZERO)
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	var from: Vector3 = s[1]
	var to: Vector3 = s[2]
	from.y += Land.walk_height(from.x, from.z)
	to.y += Land.walk_height(to.x, to.z)
	ow.hud.visible = false
	var t := 0
	while hold or t < 40:
		if t == 15:
			print("TOFF frame %d %s draws=%d prims=%d" % [n, s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 62.0
		await bots._ar_frame()
		t += 1


## The hero on a top `y` high (world), or on the ground, facing d.
func _put(p: Vector2, y: float, d: Vector2) -> void:
	bots._ar_put(Vector3(p.x, 0, p.y), atan2(-d.x, -d.y))
	if y > -INF:
		ow.mover._on = true
		ow.mover._feet = y
		ow.hero_pos.y = y


func _climb(name: String, from: Vector2, y: float, to: Vector2, run_: float, twice: bool, want: float) -> void:
	var d := (to - from).normalized()
	var m = ow.mover
	_put(from, y, d)
	var o: Vector3 = ow.hero_pos
	var dir := Vector3(d.x, 0, d.y)
	var t := 0.0
	while (ow.hero_pos - o).dot(dir) < run_ and t < 12.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	var jumped: bool = m.try_jump()
	while m.airborne() and t < 24.0:
		if twice and m._vy <= 0.0:
			m.try_jump()
		var over: float = ow.terrain.top_under(ow.hero_pos.x, ow.hero_pos.z, m._air_y)
		bots._ar_step(DT, Vector2.ZERO if over > want - 0.1 else Vector2(0, -1))
		t += DT
	bots._ar_step(DT, Vector2.ZERO)
	_say(name, jumped and absf(m._feet - want) < 0.15, "feet=%.2f want=%.2f at=%.1f,%.1f" % [m._feet, want, ow.hero_pos.x, ow.hero_pos.z])


## On foot from a to b, all the way.
func _walk(name: String, a: Vector2, b: Vector2) -> void:
	await _go(a)
	var d := (b - a).normalized()
	_put(a, -INF, d)
	var t := 0.0
	var high := -INF
	while Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(b) > 0.8 and t < 14.0:
		bots._ar_step(DT, Vector2(0, -0.6))
		high = maxf(high, ow.mover._feet)
		t += DT
	_say(name, t < 14.0, "at=%.1f,%.1f highest=%.2f" % [ow.hero_pos.x, ow.hero_pos.z, high])


func _test() -> void:
	var F: float = Toff.FOOT
	await _go(Vector2(392, 137))
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	var mo = Toff.models()
	print("TOFF crag=%s" % ("boxes" if mo == null else "models"))
	if mo == null:
		_climb("cow_1", Vector2(390.5, 129), -INF, Vector2(390.5, 143), 8.6, false, F + 2.9)
		_climb("cow_2", Vector2(387.6, 143.4), F + 2.9, Vector2(399, 143.4), 5.4, false, F + 6.0)
		_climb("cow_3", Vector2(399, 140.6), F + 6.0, Vector2(395, 152), 3.6, true, F + 11.0)
		_climb("cow_4", Vector2(390, 152), F + 11.0, Vector2(405, 152), 5.0, true, F + 16.0)
		_put(Vector2(405.6, 153.0), F + 16.0, Vector2(1, 0))
	else:
		# The models' way up: the big boulder at the west end, the shelf over it, the one beside the summit, the summit.
		var C: float = mo.COW_AT.y
		var b: Array = mo.BOULDERS[0]
		var step: float = Land.height(b[1], b[2]) - b[5] + 1.2 * b[3]
		_climb("cow_1", Vector2(385.9, 141), -INF, Vector2(385.9, 153.5), 8.8, true, step)
		_climb("cow_2", Vector2(384.2, 153), step, Vector2(391, 153), 2.2, true, C + 8.7)
		_climb("cow_3", Vector2(388.9, 150.8), C + 8.7, Vector2(395, 150.8), 2.6, true, C + 11.6)
		_climb("cow_4", Vector2(394.3, 150.8), C + 11.6, Vector2(401, 150.8), 1.8, false, C + 12.8)
		# And by the back, a stride up from the hill; and the east end.
		_climb("cow_back", Vector2(399.5, 163), -INF, Vector2(399.5, 155), 2.6, false, C + 5.8)
		_climb("cow_east", Vector2(417, 151.4), -INF, Vector2(409, 151.4), 2.4, true, C + 6.3)
		_put(Vector2(mo.CHEST.x - 1.4, mo.CHEST.z), C + 12.8, Vector2(1, 0))
	bots._ar_step(DT, Vector2.ZERO, true)
	_say("chest", ow.near.get("id", "") == Toff.CHEST_ID, "near=%s" % ow.near.get("id", ""))
	if mo == null:
		_climb("calf", Vector2(379.6, 149.5), -INF, Vector2(379.6, 137), 6.4, true, F + 5.1)
	else:
		_climb("calf", Vector2(375.6, 149.5), -INF, Vector2(375.6, 137), 6.8, true, mo.CALF_AT.y + 5.7)
	await _walk("bridge_north", Vector2(322, 29), Vector2(322, 3))
	await _walk("bridge_south", Vector2(322, 3), Vector2(322, 29))
	await _walk("grove", Vector2(294, 60), Vector2(328, 61.8))
	await _walk("grove_east", Vector2(332, 62.3), Vector2(368, 66.2))
	await _walk("brook_street", Vector2(330, 62), Vector2(322.4, 31))
	await _walk("moor_lane", Vector2(330, 62), Vector2(322, 98))
	await _walk("baths_lane", Vector2(322, 98), Vector2(318.4, 118))
	await _walk("baths_up", Vector2(319.6, 121), Vector2(330, 158))
	await _walk("manor", Vector2(307.4, 57), Vector2(306, 41))  # beside the elflamp at (305.9, 56.6)
	if mo != null:
		await _village(mo)
	await _walk("ring", Vector2(340.6, 169), Vector2(346, 180))
	await _walk("tarn", Vector2(294, 144), Vector2(290.4, 138.4))
	# The stepping stones, a hop at a time: over them dry.
	await _go(Vector2(352, 26))
	_put(Vector2(352, 26.4), -INF, Vector2(0, -1))
	var dunk: int = ow.mover.dunk_count
	var t := 0.0
	while ow.hero_pos.z > 9.5 and t < 30.0:
		# Steer at the next stone; hop when the edge ahead is water.
		var aim := Vector2(352, 9)
		for s in Toff.STONES:
			if s[1] < ow.hero_pos.z - 0.9 and s[1] > aim.y:
				aim = Vector2(s[0], s[1])
		var v := aim - Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if not ow.mover.airborne():
			ow.hero_yaw = atan2(-v.x, -v.y)
			ow.cam_yaw = ow.hero_yaw
			var ahead: Vector3 = ow.hero_pos + Vector3(v.x, 0, v.y).normalized() * 0.35
			if Land.is_water(ahead.x, ahead.z) and ow.terrain.top_under(ahead.x, ahead.z, ow.mover._feet) == -INF:
				ow.mover.try_jump()
		var over: float = ow.terrain.top_under(ow.hero_pos.x, ow.hero_pos.z, ow.mover._air_y)
		bots._ar_step(DT, Vector2.ZERO if ow.mover.airborne() and over > -INF and v.length() < 0.5 else Vector2(0, -0.35))
		t += DT
	_say("stepping_stones", ow.hero_pos.z <= 9.5 and ow.mover.dunk_count == dunk, "at=%.1f,%.1f dunks=%d t=%.1f" % [ow.hero_pos.x, ow.hero_pos.z, ow.mover.dunk_count - dunk, t])
	# Every place of the land: free ground within reach of it, where its prompt comes up.
	for pl in Land.PLACES:
		if pl.pos.x < Land.EAST_X or pl.get("when") == Land.NOT_HERE:  # the last are the cruiser's, checked by `sea`
			continue
		await _go(pl.pos)
		var got := ""
		for i in 48:
			var q: Vector2 = pl.pos + Vector2.from_angle(TAU * i / 16.0) * (1.4 + 0.65 * int(i / 16.0))
			if ow.mover.is_free(Vector3(q.x, 0, q.y)):
				_put(q, -INF, pl.pos - q)
				bots._ar_step(DT, Vector2.ZERO, true)
				got = ow.near.get("id", "")
				if got == pl.id:
					break
		_say("place_" + String(pl.id), got == pl.id, "near=%s" % got)
	# Everyone's road out of town and back is open: no house on a road.
	var hit := ""
	for road in Land.ROADS:
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			if maxf(a.x, b.x) < 280.0:
				continue
			for k in int(a.distance_to(b)) + 1:
				var p := a.move_toward(b, k)
				if absf(p.x - ow.hero_pos.x) > 30.0 or absf(p.y - ow.hero_pos.z) > 30.0:
					await _go(p)
				if ow.terrain._blocked(Vector3(p.x, 0, p.y)):
					hit += " %.0f,%.0f" % [p.x, p.y]
	_say("roads", hit == "", hit)


## The models' own ground: up the bandstand's steps, over its floor and off it, its rail and the tea house's front hold a
## body, the bridge's deck is where the model's setts are.
func _village(mo: GDScript) -> void:
	var g := Land.height(mo.STAND.x, mo.STAND.y)
	var way := Vector2(sin(mo.STAND_YAW), cos(mo.STAND_YAW))
	await _walk("bandstand", mo.STAND + way * 6.0, mo.STAND)
	_say("bandstand_floor", absf(ow.mover._feet - g - mo.STAND_FLOOR) < 0.06, "feet=%.2f want=%.2f" % [ow.mover._feet, g + mo.STAND_FLOOR])
	# On from the middle against the far rail: it stops there. Then back down the steps.
	_put(mo.STAND, g + mo.STAND_FLOOR, -way)
	for i in 180:
		bots._ar_step(DT, Vector2(0, -0.6))
	var r := Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(mo.STAND)
	_say("bandstand_rail", r > 1.5 and r < 2.4 and absf(ow.mover._feet - g - mo.STAND_FLOOR) < 0.06, "out=%.2f feet=%.2f" % [r, ow.mover._feet])
	_put(mo.STAND, g + mo.STAND_FLOOR, way)
	for i in 240:
		bots._ar_step(DT, Vector2(0, -0.6))
	r = Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(mo.STAND)
	_say("bandstand_off", r > 4.5 and absf(ow.mover._feet - Land.height(ow.hero_pos.x, ow.hero_pos.z)) < 0.1, "out=%.2f feet=%.2f" % [r, ow.mover._feet])
	await _walk("tea_porch", Vector2(347.4, 58), Vector2(347.4, 52.2))
	await _walk("lantern_gate", Vector2(322, 98), Vector2(319.6, 110))
	# The bridge's solids and its model's deck, down the middle.
	await _go(Vector2(322, 16))
	var deck := {}
	var m: Array = mo.model("toff_bridge")
	for i in range(0, (m[0] as PackedVector3Array).size(), 3):
		var a: Vector3 = m[0][i]
		var b: Vector3 = m[0][i + 1]
		var c: Vector3 = m[0][i + 2]
		var n := (b - a).cross(c - a)
		if absf(n.y) < 0.9 * n.length():
			continue
		for k in 17:
			var z := -8.0 + k
			if Geometry2D.point_is_inside_triangle(Vector2(0.2, z + 0.01), Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
				deck[k] = maxf(deck.get(k, -INF), a.y + (b.y - a.y + c.y - a.y) / 3.0)
	var off := 0.0
	var where := ""
	for k in deck:
		if Land.height(322.2, 8.0 + k) > deck[k]:
			continue  # the bank covers the bridge's end there
		var stand := maxf(ow.terrain.top_under(322.2, 8.0 + k, 3.0), Land.walk_height(322.2, 8.0 + k))
		off = maxf(off, absf(stand - deck[k]))
		where += " %d:%.2f/%.2f" % [8 + k, stand, deck[k]]
	_say("bridge_deck", deck.size() == 17 and off < 0.12, "spots=%d off=%.2f stand/setts%s" % [deck.size(), off, where])
	# Each cottage stops a body at its walls, and has open ground at its door.
	for c in mo.COTTAGES:
		await _go(Vector2(c[0], c[1]) + Vector2(sin(deg_to_rad(c[2])), cos(deg_to_rad(c[2]))) * 5.0)
		_say("cottage_%d" % int(c[0]), ow.terrain._blocked(Vector3(c[0], 0, c[1])) and not ow.terrain._blocked(ow.hero_pos))

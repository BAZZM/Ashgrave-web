extends "res://scripts/strid_bot.gd"
## ---- Brimstone Rocks' pictures and climbs (docs/BRIMSTONE.md, overworld_brim.gd), beside the Strid's (strid_bot.gd, whose
## moves it uses) and the Delf's (delf_bot.gd, which loads this). `--autoplay=gather --delf-test --brim-shot=N` holds picture
## N, or goes through N,N,N. `--brim-test` instead makes every jump of the Crow Road in order, crosses the rope bridge,
## sprints at the Needle, walks through the Cannon and along the roads and looks at every place, printing
## "BRIM <name> ok=..." and "BRIM done".

var Brim: GDScript = load("res://scripts/overworld_brim.gd")

## [name, camera, looking at, hero, hero's turn in degrees], heights over the ground under each.
const PICS := [
	["road", Vector3(503, 5.0, 8), Vector3(545, 8, -8), Vector2(510, 1), -100.0],
	["idol", Vector3(549, 3.4, 4), Vector3(552, 10, -22), Vector2(551, -8), 0.0],
	["crow_road", Vector3(536, 9, 36), Vector3(546, 8, -6), Vector2(535, 14), 0.0],
	["top", Vector3(578, 21, -4), Vector3(552, 15, -20), Vector2(566, 4), 60.0],
	["camp", Vector3(507, 3.6, 5), Vector3(498, 1.2, -5), Vector2(501.5, 1.5), 40.0],
	["springs", Vector3(531, 4.2, 38), Vector3(540, 0.6, 25), Vector2(535.5, 31), 200.0],
	["over", Vector3(540, 84, 52), Vector3(540, 0, -6), Vector2(520, 10), 0.0],
	["cannon", Vector3(533, 3.2, 3), Vector3(546, 4.5, 2), Vector2(537, 2), -90.0],
	["west", Vector3(508, 7, -22), Vector3(540, 7, -6), Vector2(514, -12), -110.0],
]


func _say(name: String, ok: bool, kv := "") -> void:
	print("BRIM %s ok=%s %s" % [name, ok != (name == "only_a_sprint"), kv])  # a plain run at the Needle must fall short


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--brim-shot="):
			var list := a.trim_prefix("--brim-shot=").split(",")
			for i in list.size():
				await _pic(int(list[i]), i == list.size() - 1)
			return
	await _climbs()
	print("BRIM done")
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
			print("BRIM frame %d %s draws=%d prims=%d" % [n, s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 62.0
		await bots._ar_frame()
		t += 1


func _tower(name: String) -> Array:
	for t: Array in Brim.TOWERS:
		if t[0] == name:
			return t
	return []


func _climbs() -> void:
	var c: Vector2 = Land.BRIM
	var g: float = Land.BRIM_Y
	await _go(c + Vector2(-30, -3))
	_no_foes()
	var mid := func(n: String) -> Vector2: return c + Vector2(_tower(n)[1], _tower(n)[2])
	var top := func(n: String) -> float: return g + float(_tower(n)[5])
	# The Crow Road, in order: [name, from (off the middle), the top it starts on ("" the ground), to, run-up, double jump].
	for m: Array in [
		["anvil", Vector2(-31.5, -3.0), "", "anvil", 3.2, false],
		["turtle", Vector2(-25.6, -3.4), "anvil", "turtle", 2.6, false],
		["crow", Vector2(-19.0, -3.6), "turtle", "crow", 4.4, false],
		["cannon", Vector2(-10.6, -1.6), "crow", "cannon", 4.0, false],
		["bear", Vector2(0.4, 4.4), "cannon", "bear", 2.4, true],
		["perch", Vector2(25.4, -2.6), "eagle", "perch", 1.6, false],
		["shoulder", Vector2(25.4, -4.6), "eagle", "shoulder", 3.6, false],
		["idol", Vector2(24.2, -14.2), "shoulder", "idol", 1.6, false],
	]:
		var to: Vector2 = mid.call(m[3])
		if m[3] == "cannon":
			to += Vector2(0, -7.0)  # its near end, level with the Crow's rock
		_climb(m[0], c + m[1], -INF if m[2] == "" else top.call(m[2]), to, m[4], m[5], top.call(m[3]))
		await bots._ar_ready(ow.hero_pos)
		_no_foes()
	# The rope bridge, from the Bear to the Eagle, on foot.
	var b: Array = Brim.BRIDGE
	_put(c + Vector2(12.4, b[1]), top.call("bear"), Vector2(1, 0))
	var t := 0.0
	var low := INF
	while ow.hero_pos.x < c.x + 25.0 and t < 8.0:
		bots._ar_step(DT, Vector2(0, -0.6))
		low = minf(low, ow.mover._feet)
		t += DT
	_say("bridge", t < 8.0 and absf(low - (g + float(b[4]))) < 0.1, "lowest=%.2f at=%.1f,%.1f" % [low, ow.hero_pos.x, ow.hero_pos.z])
	# The caches: on the Eagle's perch, on the Idol, on the Needle.
	for ch: Array in Brim.CHESTS:
		_put(c + Vector2(ch[1] - (1.3 if ch[0] != "brim_needle_chest" else 0.0), ch[2] + (1.3 if ch[0] == "brim_needle_chest" else 0.0)), g + float(ch[3]),
			Vector2(1, 0) if ch[0] != "brim_needle_chest" else Vector2(0, -1))
		bots._ar_step(DT, Vector2.ZERO, true)
		_say(String(ch[0]), ow.near.get("id", "") == ch[0] and absf(ow.mover._feet - g - float(ch[3])) < 0.1, "near=%s feet=%.2f" % [ow.near.get("id", ""), ow.mover._feet])
	# The Needle: a sprint from the north, early, right and late; a plain run does not get there.
	var far: float = Brim.RUN_FROM.distance_to(Brim.RUN_JUMP)
	await _go(c + Brim.RUN_FROM)
	_no_foes()
	for off in [-2.0, -0.5]:
		_climb("sprint%s" % ({-2.0: "", -0.5: "_late"}[off]), c + Brim.RUN_FROM, -INF, mid.call("needle"), far + off, false, top.call("needle"))
	_climb("only_a_sprint", c + Brim.RUN_JUMP + Vector2(0, -4.0), -INF, mid.call("needle"), 3.4, true, top.call("needle"))
	# Through the Cannon's bore and under the Idol's cap on foot, staying on the ground.
	await _walk("bore", c + Vector2(-3.4, 6.0), c + Vector2(6.0, 6.0))
	# (Nance's survey post stands in the middle under there, survey.gd "shrooms": either side of it is walked.)
	for side: float in [-1.0, 1.0]:
		await _walk("under_idol_%s" % ("west" if side < 0.0 else "east"), c + Vector2(12.0 + side, -8.0), c + Vector2(12.0 + side, -14.4))
	var boss := Vector3(c.x + 12.0, g, c.y - 11.5)
	_say("boss_ground", ow.mover.is_free(boss) and ow.terrain.top_under(boss.x, boss.z, g + 1.0) <= g + 0.1, "top=%.2f" % ow.terrain.top_under(boss.x, boss.z, g + 1.0))
	for r in Land.ROADS.size():
		var road: Array = Land.ROADS[r]
		if road[-1].x > Land.BRIM_X and road[-1].y > Land.EAST_Z:
			await _road(r, road)
	for pl in Land.PLACES:
		if pl.pos.x < Land.BRIM_X or pl.pos.y < Land.EAST_Z or pl.get("when") == Land.NOT_HERE:  # the last are the cruiser's, checked by `sea`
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

extends "res://scripts/edge_bot.gd"
## ---- The Three Nabs' pictures and walks (docs/NABS.md, overworld_nab.gd, nab_race.gd), beside Howarth Edge's (edge_bot.gd,
## whose moves it uses) and the Delf's (delf_bot.gd, which loads this). `--autoplay=gather --delf-test --nab-shot=N` holds
## picture N. `--nab-test` instead proves the hills can be walked up, a bog slows a runner, runs the round against the
## rival and wins, checks a cairn out of turn does not count, that a stopped clock counts for nothing and that foes leave
## a runner be, walks the road and looks at every place, printing "NAB <name> ok=..." and "NAB done".

## [name, camera, looking at, hero, hero's turn in degrees], heights over the ground under each.
const NAB_PICS := [
	["green", Vector3(534, 4.0, 314), Vector3(516, 2.5, 296), Vector2(524, 301), 40.0],
	["clock", Vector3(526, 2.4, 300), Vector3(518, 2.2, 295), Vector2(521.5, 296.5), 60.0],
	["arches", Vector3(560, 3.0, 292), Vector3(568, 6.0, 268), Vector2(566, 280), 0.0],
	["whern", Vector3(533.5, 2.6, 241), Vector3(539.6, 1.4, 236), Vector2(537, 238.5), -40.0],
	["pen_view", Vector3(600, 5.0, 226), Vector3(560, -8.0, 280), Vector2(593, 235), 150.0],
	["bog", Vector3(574, 3.0, 252), Vector3(566, 0.0, 244), Vector2(569, 247), 40.0],
	["over", Vector3(540, 110, 338), Vector3(562, 0, 268), Vector2(524, 301), 0.0],
	["ingle", Vector3(593.5, 2.6, 311), Vector3(599.6, 1.4, 306), Vector2(597, 308.5), -40.0],
	["sack", Vector3(529.5, 2.0, 316.5), Vector3(529, 1.2, 312), Vector2(529, 312), 20.0],
	["board", Vector3(531.5, 2.6, 306.5), Vector3(531.5, 2.0, 300.6), Vector2(536.5, 305), -60.0],
]


func _say(name: String, ok: bool, kv := "") -> void:
	print("NAB %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nab-shot="):
			var s: Array = NAB_PICS[int(a.trim_prefix("--nab-shot="))]
			await _view(s)
			return
		if a.begins_with("--nab-board="):
			await _board(a.trim_prefix("--nab-board="))
			print("NAB done")
			ow.get_tree().quit()
			return
	await _nab_walks()
	print("NAB done")
	ow.get_tree().quit()


func _view(s: Array) -> void:
	await _go(s[3], deg_to_rad(s[4]))
	for i in 20:
		bots._ar_step(DT, Vector2.ZERO)
	_no_foes()
	if Array(OS.get_cmdline_user_args()).has("--nab-run"):
		(ow.get_node("NabRace") as Node).clock()
	if Array(OS.get_cmdline_user_args()).has("--nab-long"):
		(ow.get_node("NabRace") as Node).post()
	var from: Vector3 = s[1]
	var to: Vector3 = s[2]
	from.y += Land.walk_height(from.x, from.z)
	to.y += Land.walk_height(to.x, to.z)
	ow.hud.visible = false
	while true:
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 62.0
		await bots._ar_frame()


## Run to `to` with the race's clock stepped by the robot's own steps, so the time is the walk's and not the frames'.
func _run_to(to: Vector2, limit: float, race: Node, every := 4) -> bool:
	var t := 0.0
	while t < limit:
		var v: Vector2 = to - Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if v.length() < 1.2:
			race.tick(DT)
			return true
		ow.cam_yaw = atan2(-v.x, -v.y)
		bots._ar_step(DT, Vector2(0, -1))
		race.tick(DT)
		t += DT
		if int(t / DT) % every == 0:
			await bots._ar_frame()
	return false


## The times board between two players who are never online together: "a" leaves times with the relay and goes; "b" comes
## later, hears them from the relay alone and finds them chalked up in the right places, with a time no one could run left off.
func _board(who: String) -> void:
	await _go(Vector2(531.5, 304.4), 0.0)
	await _wait(30)
	var race: Node = ow.get_node_or_null("NabRace")
	var s: Dictionary = race.save()
	if who == "a":
		s["best"] = 29.0
		s["long_best"] = 150.0
		s["wk"] = race.week()
		s["wk_a"] = 31.0
		s["wk_b"] = 0.0
		race._shared = -1.0
		var sent := false
		for k in 900:
			await _wait(1)
			if race._shared > 6.0:
				sent = true
				break
		await _wait(40)
		_say("board_sent", sent, "name=%s" % Online.my_name)
		return
	s["best"] = 36.0
	for k in 900:
		await _wait(1)
		if Online.times.size() > 0:
			break
	Online._incoming(Online.WORLD + "/t/cheat", {"n": "Cheat", "a": 2.0, "b": 3.0}, 0)
	await _wait(20)
	var short: Array = race.table(false)
	var far: Array = race.table(true)
	var names := func(rows: Array) -> String:
		var out: Array = []
		for r: Array in rows:
			out.append("%s %.1f" % [r[0], r[1]])
		return ", ".join(out)
	_say("board_heard", short.size() == 5 and float(short[0][1]) == 29.0 and not (short[0][2] in ["me", "inn"]), names.call(short))
	_say("board_mine", short[3][2] == "me" and float(short[3][1]) == 36.0)
	_say("board_long", far.size() == 4 and float(far[2][1]) == 150.0 and far[2][2] == short[0][2], names.call(far))
	_say("board_no_cheat", not names.call(short).contains("Cheat") and not names.call(far).contains("Cheat"))
	_say("board_kept", (s.get("heard", {}) as Dictionary).size() == 1)
	var chalk: String = (race._cols[0][0] as Label3D).text
	_say("board_chalked", chalk.contains(str(short[0][0]).left(13)) and (race._cols[0][2] as MeshInstance3D).visible, chalk.replace("\n", " | "))
	Online._incoming(Online.WORLD + "/t/old", {"n": "Old", "a": 33.0, "b": 0.0, "w": race.week() - 1, "wa": 33.0, "wb": 0.0}, 0)
	s["wk"] = race.week()
	s["wk_a"] = 38.0
	race.board()
	var wk: Array = race.table(false, true)
	_say("board_week", race.weekly and wk.size() == 5 and float(wk[1][1]) == 31.0 and wk[3][2] == "me" and float(wk[3][1]) == 38.0 and race.table(true, true).size() == 3, names.call(wk))
	_say("board_week_read", str(Run.captions[-1]).begins_with("This week.") and str(Run.captions[-1]).contains("you stand 4 of 5"), str(Run.captions[-1]))
	race.board()
	_say("board_read", not race.weekly and str(Run.captions[-1]).contains("you stand 5 of 6") and str(Run.captions[-1]).contains("2 other runners"), str(Run.captions[-1]))


func _wait(frames: int) -> void:
	for k in frames:
		bots._ar_step(DT, Vector2.ZERO)
		await bots._ar_frame()


func _nab_walks() -> void:
	await _go(Land.NAB_CLOCK + Vector2(2.0, 1.0))
	var race: Node = ow.get_node_or_null("NabRace")
	_say("race", race != null)
	if race == null:
		return
	Run.data["nab_race"] = {"best": 0.0, "beat": []}
	# Every hill can be walked up from the green, and its cairn stands on top.
	for n: Array in Land.NABS:
		await _go(Land.HAWTON + Vector2(14.0, -20.0))
		var up := await _along([n[0] + Vector2(-1.5, 0.0)], 40.0)
		_say("up_" + String(n[3]).to_snake_case(), up and ow.hero_pos.y > Land.HAWTON_Y + float(n[2]) * 0.8, "y=%.1f at=%.1f,%.1f" % [ow.hero_pos.y, ow.hero_pos.x, ow.hero_pos.z])
	# A bog slows a runner: the same six seconds of running cover less ground in it than beside it.
	var bog: Array = Land.BOGS[0]
	var far := [0.0, 0.0]
	for k in 2:
		var from: Vector2 = bog[0] + Vector2(-float(bog[1]) + 1.0, 0.0 if k == 0 else float(bog[1]) + 6.0)
		await _go(from, -PI * 0.5)
		var t := 0.0
		while t < 1.2:
			ow.cam_yaw = -PI * 0.5
			bots._ar_step(DT, Vector2(0, -1))
			t += DT
		far[k] = ow.hero_pos.x - from.x
	_say("bog_slows", far[0] > 1.0 and far[0] < far[1] * 0.75, "in_bog=%.1f beside=%.1f" % [far[0], far[1]])
	# A cairn out of turn does not count, and a clock stopped early counts for nothing.
	await _go(Land.NAB_CLOCK + Vector2(2.0, 1.0))
	race.clock()
	_say("clock_runs", race.running and ow.get_meta("racing", false) and race._fig != null, "rival=%d" % race.rival)
	await _go(Land.NAB_ROUND[1] + Vector2(-1.5, 0.0))
	await _wait(10)
	_say("out_of_turn", race.next == 0, "next=%d" % race.next)
	await _go(Land.NAB_CLOCK + Vector2(2.0, 1.0))
	race.clock()
	_say("stopped", not race.running and not ow.get_meta("racing", false) and (Run.data.nab_race.beat as Array).is_empty() and float(Run.data.nab_race.best) == 0.0)
	# The round, on foot at a run, against Dot: every mark in turn, home before her, the best time kept.
	var before := Run.skill_xp("agility")
	race.manual = true
	race.clock()
	var line: Array = []
	for p: Vector2 in Land.NAB_ROUND:
		line.append(p + Vector2(-1.5, 0.0))
	line.append(Land.NAB_CLOCK + Vector2(1.0, 0.5))
	var marks := 0
	for i in line.size():
		_no_foes()
		var got := await _run_to(line[i], 60.0, race)
		marks += int(got and (race.next == i + 1 or not race.running))
	race.manual = false
	await _wait(10)
	var s: Dictionary = Run.data.nab_race
	_say("round", marks == line.size() and not race.running, "marks=%d t=%.1f" % [marks, race.t])
	_say("beat_dot", (s.beat as Array).has("dot") and float(s.best) > 20.0 and float(s.best) < race._len / 7.0, "best=%.1f hers=%.1f" % [float(s.best), race._len / 7.0])
	_say("agility_paid", Run.skill_xp("agility") > before, "xp=%d" % (Run.skill_xp("agility") - before))
	_say("next_rival", race.against() == 1)
	# The Long Round: the post starts it, the clock before the last mark stops it, the marks count in any order (the
	# robot goes by the road, Howarth first), and home inside Dot's time is a win kept apart from the short round's.
	await _go(Vector2(519.5, 304.5))
	race.post()
	_say("long_runs", race.running and race.long and race._left.size() == race.LONG.size(), "len=%.0f" % race._len)
	await _go(Land.NAB_CLOCK + Vector2(2.0, 1.0))
	race.clock()
	_say("long_stopped", not race.running and not (s.beat as Array).has("long_dot"))
	await _go(Vector2(519.5, 304.5))
	before = Run.skill_xp("agility")
	race.manual = true
	race.post()
	var way: Array = []
	for p: Vector2 in race.LONG_LINE:
		way.append(p + (Vector2(-1.5, 0.0) if p.x > Land.EDGE_X + 30.0 and p.y < 310.0 and p != Land.ARCH_GATE else Vector2.ZERO))  # beside a cairn, not in it
	way.append(Land.NAB_CLOCK + Vector2(8.0, -2.0))  # round the timekeeper, who stands on the straight line home
	way.append(Land.NAB_CLOCK + Vector2(1.0, 0.5))
	var reached := 0
	for p: Vector2 in way:
		_no_foes()
		reached += int(await _run_to(p, 90.0, race, 14))
	race.manual = false
	await _wait(10)
	_say("long_round", reached >= way.size() - 1 and not race.running and race._left.is_empty(), "reached=%d/%d left=%d t=%.1f at=%.0f,%.0f" % [reached, way.size(), race._left.size(), race.t, ow.hero_pos.x, ow.hero_pos.z])
	_say("long_beat_dot", (s.beat as Array).has("long_dot") and float(s.get("long_best", 0.0)) > 60.0 and float(s.best) < 60.0, "best=%.1f hers=%.1f" % [float(s.get("long_best", 0.0)), float(race.LONG_TIMES[0])])
	_say("long_paid", Run.skill_xp("agility") > before and race.against(true) == 1 and race.against() == 1)
	for r in Land.ROADS.size():
		var road: Array = Land.ROADS[r]
		if road[-1].y > Land.Z_MAX and road[-1].x > Land.EDGE_X:
			await _road(r, road)
	for pl in Land.PLACES:
		if pl.pos.y < Land.Z_MAX or pl.pos.x < Land.EDGE_X or pl.get("when") == Land.NOT_HERE:  # the last are the cruiser's, checked by `sea`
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

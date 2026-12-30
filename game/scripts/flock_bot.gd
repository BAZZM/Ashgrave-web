extends "res://scripts/hcity_bot.gd"
## ---- Marigold's sheep trial (tools/check.js scenario `flock`): `--autoplay=gather --delf-test --hcity-flock`. The robot walks to the
## bell, herds the Unseen Flock with the hero's own legs and flock.gd's own rules, and prints "FLOCKBOT <name> ok=" and "FLOCKBOT done".
## `--hcity-flock=tune[:n]` herds n times as each of three people (`_herd`) and prints their times, for setting the medals;
## `--hcity-flock=N,N` holds those pictures of TRIAL_VIEWS, 16 s each and the last for good; `play:N,N` the same with a trial under way.

## [camera, looking at, hero, turn], over the ground at the pen.
const TRIAL_VIEWS := [
	[Vector3(508.4, 3.4, 284.6), Vector3(494.5, 0.6, 270.0), Vector2(505.2, 278.4), 40.0],
	[Vector3(492.0, 4.6, 259.0), Vector3(497.5, 0.8, 279.0), Vector2(494.5, 263.0), 200.0],
	[Vector3(488.6, 1.9, 275.4), Vector3(484.2, 0.8, 270.6), Vector2(489.8, 271.0), 90.0],
	[Vector3(506.0, 1.8, 275.8), Vector3(502.0, 0.9, 270.0), Vector2(507.8, 272.6), 60.0],
	[Vector3(491.6, 1.8, 262.0), Vector3(488.2, 0.9, 265.2), Vector2(486.0, 260.6), 200.0],
	[Vector3(497.4, 2.0, 272.8), Vector3(493.8, 0.9, 267.8), Vector2(499.6, 270.0), 90.0],
	[Vector3(512.0, 1.8, 269.4), Vector3(507.0, 0.8, 265.0), Vector2(510.6, 263.4), 60.0],
	[Vector3(518.0, 17.0, 290.0), Vector3(494.0, 0.0, 270.0), Vector2(505.2, 278.4), 40.0],
	[Vector3(504.4, 2.4, 276.6), Vector3(506.4, 1.2, 281.0), Vector2(503.6, 279.0), 230.0],
	[Vector3(496.5, 1.9, 283.4), Vector3(496.0, 1.0, 270.0), Vector2(499.0, 270.0), 180.0],
	[Vector3(497.6, 4.0, 266.0), Vector3(496.6, 1.0, 280.0), Vector2(499.0, 270.0), 180.0],
]

var f: Node
var rows := 0
var on_to := {}


func _row(name: String, ok: bool, kv := "") -> void:
	rows += 1
	print("FLOCKBOT %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	var what := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hcity-flock="):
			what = a.trim_prefix("--hcity-flock=")
	await _go(Vector2(505.2, 278.4))
	for i in 240:
		if ow.get_node_or_null("Flock") != null and not ow.get_node("Flock").sheep.is_empty():
			break
		await bots._ar_frame()
	f = ow.get_node_or_null("Flock")
	if f == null:
		_row("made", false)
		print("FLOCKBOT done")
		return
	f._look = 0.0
	await _still(3)
	_no_foes()
	if what.begins_with("tune"):
		await _tune(int(what.get_slice(":", 1)) if ":" in what else 6, "mildred" if what.count(":") > 1 else "")
	elif what != "":
		await _picture(what)
	else:
		await _check()
	print("FLOCKBOT done")


func _still(frames: int) -> void:
	for i in frames:
		bots._ar_step(DT, Vector2.ZERO, true)
		await bots._ar_frame()


func _at_bell() -> void:
	await _go(Vector2(505.4, 279.0), PI)
	await _still(3)


func _pos() -> Vector2:
	return Vector2(ow.hero_pos.x, ow.hero_pos.z)


## One step toward `to`, the clock and the flock with it.
func _stepto(to: Vector2, push: float) -> void:
	var v := to - _pos()
	if v.length() < 0.35 or push <= 0.0:
		bots._ar_step(DT, Vector2.ZERO)
	else:
		ow.cam_yaw = atan2(-v.x, -v.y)
		bots._ar_step(DT, Vector2(0, -push))
	f.tick(DT)


## Where to stand and how hard to push the stick, to herd as one who has understood it would: fetch the straggler, else get behind
## them all and walk them in; leave Gladys for the end unless she is on the move.
func _plan(first := "") -> Array:
	var free: Array = f.sheep.filter(func(s: Dictionary) -> bool: return not s.penned)
	if free.is_empty():
		return [_pos(), 0.0]
	var goal: Vector2 = f.MOUTH + Vector2(0, 2.0)
	var flock: Array = free.filter(func(s: Dictionary) -> bool: return s.id != "gladys" or float(s.goad) > 0.4)
	if first != "" and free.any(func(s: Dictionary) -> bool: return s.id == first):
		flock = free.filter(func(s: Dictionary) -> bool: return s.id == first)
	if flock.is_empty():
		flock = free
	# The one furthest from the pen, until it is in, and whoever it takes with it on the way.
	if on_to.is_empty() or on_to.penned or not flock.has(on_to):
		on_to = flock[0]
		for s: Dictionary in flock:
			if (s.p as Vector2).distance_to(f.MOUTH) > (on_to.p as Vector2).distance_to(f.MOUTH):
				on_to = s
	var on := Vector2.ZERO
	var n := 0
	for s: Dictionary in flock:
		if (s.p as Vector2).distance_to(on_to.p) < 4.0:
			on += s.p
			n += 1
	on /= n
	var to := goal
	var back := 3.0
	if on_to.id == "gladys" and float(on_to.goad) <= 0.0:
		on = on_to.p
		back = 2.4
		to = on + Vector2.from_angle(on_to.yaw) * 5.0
	# Pressed against the stones they run along them: from the far side of the opening, then.
	if on.y > f.FIELD.end.y - 2.2 and absf(on.x - f.MOUTH.x) > 2.6:
		to = Vector2(f.MOUTH.x, on.y + 1.0)
	var stand := on + (on - to).normalized() * back
	stand.y = minf(stand.y, f.FIELD.end.y - 0.6)
	var me := _pos()
	# Out of the pen, or round the end of its hurdles, before anything else.
	if me.y > f.FIELD.end.y - 0.35:
		var aside: float = me.x - f.MOUTH.x
		if absf(aside) < 3.0:
			return [Vector2(f.MOUTH.x, f.MOUTH.y - 2.0), 1.0]
		if absf(aside) < 8.2:
			return [Vector2(f.MOUTH.x + signf(aside) * 8.8, maxf(me.y, 279.0)), 1.0]
		return [Vector2(me.x, f.FIELD.end.y - 2.0), 1.0]
	# Round them, not through them.
	var a := (me - on).angle()
	var b := (stand - on).angle()
	var turn := angle_difference(a, b)
	if absf(turn) > 0.6:
		var r := maxf(5.6, minf(me.distance_to(on), 7.5))
		var way := on + Vector2.from_angle(a + signf(turn) * 0.55) * r
		way.y = minf(way.y, f.FIELD.end.y - 0.6)
		return [way, 1.0]
	if absf(turn) > 0.3 or me.distance_to(on) > back + 3.0:
		return [stand, 1.0 if me.distance_to(stand) > 3.0 else 0.62]
	# Behind them: walk at them, and they go.
	return [on, 0.62 if free.all(func(s: Dictionary) -> bool: return (s.p as Vector2).distance_to(me) > 1.5) else 0.0]


## Herd until the trial is over. Who does it: 0 sees and acts at once with an analogue stick; 1 has a keyboard (eight ways, all or
## nothing) and looks up three times a second; 2 the same, twice as slow and often a little wrong: somebody's first go.
func _herd(who := 0, first := "", every := 40) -> void:
	f.manual = true
	var n := 0
	var plan: Array = []
	on_to = {}
	var err := 0.0
	while f.running and n < 9000:
		if n % [1, 20, 40][who] == 0:
			plan = _plan(first)
			if who == 2:
				err = randf_range(-0.6, 0.6)
				if randf() < 0.12:
					plan[1] = 0.0
		var to: Vector2 = plan[0]
		if who == 0:
			_stepto(to, plan[1])
		else:
			var v := to - _pos()
			var ang := snappedf(v.angle() + err, PI / 4.0)
			# Taps the key when a gentle push is wanted.
			var on: bool = float(plan[1]) > 0.9 or float(plan[1]) > 0.0 and n % 40 < 24
			_stepto(_pos() + Vector2.from_angle(ang) * 3.0, 1.0 if on and v.length() > 0.5 else 0.0)
		n += 1
		if "--flock-trace" in OS.get_cmdline_user_args() and n % 120 == 0:
			var where: Array = f.sheep.map(func(s: Dictionary) -> String: return "%s%.1f,%.1f" % [String(s.id).left(2), s.p.x, s.p.y])
			print("TRACE %.0f me=%.1f,%.1f to=%.1f,%.1f pace=%.1f %s" % [f.t, _pos().x, _pos().y, plan[0].x, plan[0].y, f._pace, " ".join(where)])
		if n % every == 0:
			await bots._ar_frame()
	f.manual = false


func _tune(n: int, first := "") -> void:
	if first != "":
		Quests.road(true)
		_give("city_flock_first")  # how often she is first in, while the quest asks for it
	for who in ([0] if "--flock-trace" in OS.get_cmdline_user_args() else [0, 1, 2]):
		var out: Array = []
		for i in n:
			f._home = -1.0
			await _at_bell()
			if first != "":
				_give("city_flock_first")
			f.ring()
			await _herd(who, first)
			out.append(("%.1f %s" % [f.t, f.last.first if first != "" else ""]) if f.last.why == "won" else "%s@%d" % [f.last.why, f.last["in"]])
			Run.captions.clear()
		print("FLOCKBOT tune who=%d %s" % [who, out])


func _picture(what: String) -> void:
	var play := what.begins_with("play:")
	var list := what.trim_prefix("play:").split(",")
	for k in list.size():
		var v: Array = TRIAL_VIEWS[int(list[k])]
		if not f.running:
			await _go(v[2], deg_to_rad(v[3]))
		if play and not f.running:
			f.ring()
			f.manual = true
			for i in 60 * 60:
				if f.order.size() >= 3 and float(f.t) > 14.0:
					break
				var p := _plan()
				_stepto(p[0], p[1])
				if i % 20 == 0:
					await bots._ar_frame()
		ow.hud.visible = play
		print("FLOCKBOT held %s" % list[k])
		var end := Time.get_ticks_msec() + 16000
		while k == list.size() - 1 or Time.get_ticks_msec() < end:
			_no_foes()
			ow.sky._day = 0.25
			ow.mover._cam_done = true
			var up := Vector3.UP * 13.6
			ow.cam.position = v[0] + up
			ow.cam.look_at(v[1] + up)
			ow.cam.fov = 62.0
			await bots._ar_frame()


func _give(id: String) -> void:
	Run.data.quests[id] = {"step": 0, "count": 0, "done": false}
	Quests.touch()


func _clean() -> bool:
	return not f.running and not ow.get_meta("racing", false) and not ow.get_meta("laden", false) and (ow.get_meta("race_lines", []) as Array).is_empty() and f._crook == null


func _check() -> void:
	while not Quests.road(true):
		await bots._ar_frame()
	Run.data.erase("flock")
	Run.data["feats"] = []
	await _at_bell()
	_row("bell", ow.near.get("id", "") == "flock_bell" and ow.interaction.prompt() == "HERD" and f.sheep.size() == 5, "near=%s" % ow.near.get("id", ""))
	# Nothing grows or stands on the field, and the hurdles stop a body.
	var hit := ""
	for x in range(0, 32):
		for z in range(0, 19):
			var p: Vector2 = f.FIELD.position + Vector2(x + 0.5, z + 0.3)
			if ow.terrain._blocked(Vector3(p.x, 0, p.y)):
				hit += " %.0f,%.0f" % [p.x, p.y]
	_row("ground", hit == "" and ow.terrain._blocked(Vector3(f.MOUTH.x, 0, f.PEN.end.y)) and not ow.terrain._blocked(Vector3(f.MOUTH.x, 0, f.MOUTH.y)), hit)
	# Rung, by the prompt; rung again: given up, nothing paid, nothing left on.
	var gold := int(Run.data.gold)
	ow.interaction.interact()
	var on: bool = f.running and ow.get_meta("racing", false) and ow.get_meta("laden", false) and f._crook != null and (ow.get_meta("race_lines", []) as Array).size() == 2
	await _still(6)
	var verb: String = ow.interaction.prompt()
	ow.interaction.interact()
	_row("stop", on and verb == "GIVE UP" and _clean() and f.last.why == "stop" and int(Run.data.gold) == gold and float(f.save().best) == 0.0, "verb=%s" % verb)
	# Walked off on foot: over, and everything put back.
	f.ring()
	f.manual = true
	for i in 1500:
		if not f.running:
			break
		_stepto(Vector2(495, 230), 1.0)
		if i % 40 == 0:
			await bots._ar_frame()
	f.manual = false
	_row("walk_off", _clean() and f.last.why == "stop" and _pos().y < f.FIELD.position.y - 15.0, "z=%.1f" % _pos().y)
	# Set down far off, as fast travel does; and the same with the land's chunk gone by.
	await _at_bell()
	f.ring()
	await _go(Vector2(300, 300))
	await _still(4)
	_row("far_off", _clean() and f._root == null, "root=%s" % (f._root != null))
	# On the way out of the land.
	await _at_bell()
	f.ring()
	ow._leaving = true
	f.tick(DT)
	ow._leaving = false
	_row("leaving", _clean() and f.last.why == "stop")
	await _still(30)
	# Stood still: it runs out, nothing is won. A standing hero moves nobody, Gladys least of all.
	f.ring()
	var glad: Vector2 = f.sheep[1].p
	f.manual = true
	for i in 60 * 125:
		if not f.running:
			break
		_stepto(_pos(), 0.0)
		if i % 60 == 0:
			await bots._ar_frame()
	f.manual = false
	_row("late", _clean() and f.last.why == "late" and int(Run.data.gold) == gold and (f.sheep[1].p as Vector2).distance_to(glad) < 0.5, "in=%d" % f.last["in"])
	# How they behave: Gladys from the front and from behind; a sheep that is in stays in.
	await _gladys()
	# Mildred first, for the quest; the prizes once each.
	_give("city_flock_pen")
	_give("city_flock_first")
	var won := false
	for i in 6:
		await _at_bell()
		f.ring()
		await _herd(0, "mildred")
		print("FLOCK try %d %s first=%s" % [i, f.last.why, f.last.get("first", "")])
		if f.last.why == "won" and f.last.first == "mildred":
			won = true
			break
	var paid := int(f.save().paid)
	var sum := 0
	for i in paid:
		sum += int(f.PRIZES[i][2])
	_row("won", won and _clean() and float(f.save().best) > 5.0 and paid >= 1 and int(Run.data.gold) == gold + sum, "t=%.1f paid=%d garlic=%+d" % [f.last.t, paid, int(Run.data.gold) - gold])
	_row("feats", int(Quests.state("city_flock_pen").step) == 1 and int(Quests.state("city_flock_first").step) == 1)
	_row("lamps", f._lamps.all(func(l: Node3D) -> bool: return l.visible) and f.sheep.all(func(s: Dictionary) -> bool: return s.penned and f.PEN.has_point(s.p)))
	_row("bleats", int(f.bleats) >= 5, "n=%d" % int(f.bleats))
	# Again until the brass one is taken; then again, and nothing already paid is paid twice.
	for i in 8:
		if int(f.save().paid) >= 2:
			break
		await _at_bell()
		f.ring()
		await _herd(0)
	var had := int(f.save().paid)
	gold = int(Run.data.gold)
	for i in 3:
		await _at_bell()
		f.ring()
		await _herd(0)
		if f.last.why == "won":
			break
	var more := 350 if int(f.save().paid) > had else 0
	_row("once", had >= 2 and f.last.why == "won" and int(Run.data.gold) == gold + more, "had=%d garlic=%+d best=%.1f" % [had, int(Run.data.gold) - gold, float(f.save().best)])
	# Back to their bushes, and the lanterns out.
	f._home = 0.1
	await _still(40)
	_row("home", f.sheep.all(func(s: Dictionary) -> bool: return not s.penned and (s.hide as Node3D).visible) and not f._lamps.any(func(l: Node3D) -> bool: return l.visible))
	# The three quests, talk and choice.
	Quests.talk("tupp")
	var second: Dictionary = Quests.state("city_flock_first")
	Quests.talk("tupp")
	_row("told", bool(Quests.state("city_flock_pen").get("done", false)) and bool(second.get("done", false)))
	_give("city_flock_show")
	Quests.talk("eddie")
	f._feat("flock_show")
	var ask: Dictionary = Quests.talk("tupp")
	gold = int(Run.data.gold)
	Quests.act("choose:city_flock_show:flock")
	_row("show", ask.choices.size() == 3 and bool(Quests.state("city_flock_show").get("done", false)) and int(Run.data.gold) == gold + 750, "choices=%d garlic=%+d" % [ask.choices.size(), int(Run.data.gold) - gold])


func _gladys() -> void:
	await _at_bell()
	f.ring()
	f.manual = true
	var g: Dictionary = f.sheep[1]
	var from: Vector2 = g.p
	g.yaw = PI * 0.5
	await _go(from + Vector2(0, 1.8))
	for i in 120:
		g.yaw = PI * 0.5
		_stepto(_pos(), 0.0)
	var stood: bool = (g.p as Vector2).distance_to(from) < 0.3
	await _go(from + Vector2(0, -2.2))
	for i in 120:
		_stepto(g.p + Vector2(0, -2.0), 0.62)
	var went: bool = (g.p as Vector2).y > from.y + 2.0
	# Into the pen with one of them, then a hero at a run all round inside it.
	var e: Dictionary = f.sheep[2]
	e.p = f.MOUTH + Vector2(0, 0.3)
	e.v = Vector2(0, 3)
	await _go(f.MOUTH + Vector2(0, -2.0))
	for i in 60:
		_stepto(f.MOUTH + Vector2(0, -1.0), 0.6)
	for i in 180:
		_stepto(f.MOUTH + Vector2(sin(i * 0.05) * 2.0, 2.0), 1.0)
	# Mildred: bothered at arm's length she goes, once she has crouched; never into the pen.
	var m: Dictionary = f.sheep[0]
	var gone := 0
	for i in 60 * 40:
		m.next = minf(float(m.next), 1.0)
		var was: Vector2 = m.p
		_stepto((m.p as Vector2) + Vector2(0, -4.2), 0.62)
		if (m.p as Vector2).distance_to(was) > 2.0:
			gone += 1
			if m.penned or not f.FIELD.has_point(m.p):
				gone -= 100
		if i % 60 == 0:
			await bots._ar_frame()
	_row("ways", stood and went and e.penned and f.PEN.has_point(e.p) and gone >= 1 and gone <= 3, "gladys front=%s behind=%s ethel=%s mildred=%d" % [stood, went, e.penned, gone])
	f.manual = false
	if f.running:
		f.ring()

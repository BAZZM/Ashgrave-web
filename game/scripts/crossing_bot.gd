extends "res://scripts/tcity_bot.gd"
## ---- Olive Plunkett's floats over the Wharr (docs/CITIES.md, "The Water-Spider Crossing", crossing.gd); delf_bot.gd loads this.
## `--autoplay=gather --delf-test --crossing-test`: the robot goes over and home with the hero's own mover, by stick and jump alone,
## and tries what goes wrong; prints "CROSSBOT <name> ok=" and "CROSSBOT done". `--crossing-tune=N` crosses N times as each of three
## people (`_cross`) and prints their times, for setting the medals; `--crossing-gaps` measures the hero's jumps against the floats;
## `--crossing-shot=N,N` holds those pictures of CROSS_VIEWS, 16 s each and the last for good.

## [name, camera, looking at, what goes on], in the river's frame (crossing.gd `at`): along, height over the water, across.
const CROSS_VIEWS := [
	["gong", Vector3(2.4, 2.8, 4.2), Vector3(6.0, 1.5, 7.6), "idle"],
	["over", Vector3(1.0, 6.5, 11.0), Vector3(13.0, -0.4, -1.0), "ring"],
	["above", Vector3(13.0, 21.0, 13.0), Vector3(13.5, 0.0, 0.0), "tray"],
	["home", Vector3(26.5, 5.0, -4.0), Vector3(14.0, -0.6, 0.6), "home"],
	["bath", Vector3(12.4, 1.9, 2.6), Vector3(15.0, 0.6, -0.2), "bath"],
	["barrel", Vector3(19.4, 2.3, 4.2), Vector3(23.0, 0.7, 0.0), "barrel"],
	["sinking", Vector3(5.0, 2.0, 6.4), Vector3(4.8, 0.5, 2.5), "sinking"],
	["tuba", Vector3(1.2, 2.6, 3.6), Vector3(3.2, 1.9, 7.0), "tuba"],
	["play", Vector3.ZERO, Vector3.ZERO, "tray"],
	["flag", Vector3(21.0, 3.6, -3.0), Vector3(25.4, 2.9, -8.0), "idle"],
]

var c: Node
var wait := 0.0
var err := 0.0
var early := 0.0
var slow := 1                    # the river is told the time only every so many steps, as at a low frame rate
var lag := 0
var once := false                # forgets that there is a second jump in the air
var goal_was := Vector2.INF


func _row(name: String, ok: bool, kv := "") -> void:
	print("CROSSBOT %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	Run.data.settings["hints_off"] = true
	await _go(Vector2(292, 15.6))
	for i in 240:
		c = ow.get_node_or_null("Crossing")
		if c != null and c._root != null:
			break
		await bots._ar_frame()
	if c == null:
		_row("made", false)
		print("CROSSBOT done")
		return
	c._look = 0.0
	await _still(4)
	_no_foes()
	var what := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crossing"):
			what = a
	if what.begins_with("--crossing-tune="):
		await _tune(int(what.get_slice("=", 1)))
	elif what.begins_with("--crossing-choppy"):
		slow = 4
		await _at_gong()
		c.ring()
		await _cross(0)
	elif what.begins_with("--crossing-gaps"):
		await _gaps()
	elif what.begins_with("--crossing-shot="):
		await _pictures(what.get_slice("=", 1).split(","))
	else:
		await _check()
	print("CROSSBOT done")


func _still(frames: int) -> void:
	for i in frames:
		bots._ar_step(DT, Vector2.ZERO, true)
		await bots._ar_frame()


func _pos() -> Vector2:
	return Vector2(ow.hero_pos.x, ow.hero_pos.z)


## One step with the stick held toward `to` (or let go), and the river with it.
func _push(to: Vector2, stick := 1.0) -> void:
	var v := to - _pos()
	if stick > 0.0 and v.length() > 0.05:
		ow.cam_yaw = atan2(-v.x, -v.y)
	bots._ar_step(DT, Vector2(0, -stick))
	lag += 1
	if lag >= slow:
		c.tick(DT * lag)
		lag = 0


## What is next: {p, r: how far round it one may come down, f}.
func _goal() -> Dictionary:
	var line: Array = c.LINES[c.leg]
	if c.step >= line.size():
		return {"p": c.at(c.LANDS[1 - c.leg]), "r": 0.6, "f": {}}
	for f: Dictionary in c.floats:
		if f.kind == line[c.step][0] and f.from.distance_to(c.at(line[c.step][1])) < 0.1:
			return {"p": f.p, "r": c.KINDS[f.kind][0] if f.kind == "ring" else c.KINDS[f.kind][1] + 0.1, "f": f}
	return {}


## One step of a run, as one of three people. 0 sees and acts at once; 1 is somebody at a keyboard, who looks before each jump, goes
## a little early and not quite straight; 2 the same and worse: their first go.
func _think(who: int) -> void:
	var m = ow.mover
	var g := _goal()
	var p: Vector2 = g.p
	if p.distance_to(goal_was) > 1.5:
		wait = [0.0, randf_range(0.15, 0.4), randf_range(0.3, 1.1)][who]
		err = [0.0, randf_range(-0.12, 0.12), randf_range(-0.3, 0.3)][who]
		early = [0.0, randf_range(0.0, 0.35), randf_range(0.0, 0.6) if randf() < 0.7 else 1.4][who]
		once = randf() < [0.0, 0.1, 0.4][who]
	goal_was = p
	if m._sink > 0.0:
		goal_was = Vector2.INF
		_push(p, 0.0)
		return
	var v := p - _pos()
	var d := v.length()
	if m.airborne():
		var over: float = m._air_y - (Land.WATER_Y + 0.35)
		var fall: float = (m._vy + sqrt(maxf(m._vy * m._vy + 64.0 * maxf(over, 0.0), 0.0))) / 32.0
		if m._vy < [0.0, -1.0, -3.0][who] and d - float(g.r) > m.speed() * fall and m._air_jumps == 0 and not once:
			m.try_jump()
		_push(_pos() + v.rotated(err), 0.0 if d < 0.5 or d < m.speed() * m.speed() / 28.0 and d < m.speed() * fall - 0.6 else 1.0)
		return
	if wait > 0.0:
		wait -= DT
		_push(p, 0.0)
		return
	if not g.f.is_empty() and float(g.f.y) < 0.1 or not c.rider.is_empty() and c.rider.kind == "barrel" and float(c.rider.ride) < [0.9, 0.8, 0.6][who]:
		_push(p, 0.0)  # not up yet, or being taken there
		return
	var go := v.rotated(err).normalized()
	var ahead := _pos() + go * (0.25 + early)
	var edge: bool = Land.is_water(ahead.x, ahead.y) if c.rider.is_empty() else load("res://scripts/solids.gd").top_at(c.rider.solid, ahead.x, ahead.y) == -INF
	if edge and lag == 0:  # a key is only heard once a frame
		m.try_jump()
	_push(_pos() + go * d)


func _cross(who := 0, until := Callable()) -> void:
	c.manual = true
	goal_was = Vector2.INF
	var n := 0
	while c.running and n < 60 * 190:
		if until.is_valid() and until.call():
			break
		_think(who)
		n += 1
		if n % 30 == 0:
			await bots._ar_frame()
		if "--crossing-trace" in OS.get_cmdline_user_args() and n % 12 == 0:
			var g := _goal()
			print("TRACE t=%.1f step=%d at=%s y=%.2f to=%s air=%s spd=%.1f on=%s" % [c.t, c.step, _pos(), ow.mover._air_y if ow.mover._air else ow.mover._feet, g.p, ow.mover._air, ow.mover.speed(), c.rider.get("kind", "")])
	c.manual = false


func _at_gong() -> void:
	c.manual = false
	await _go(c.at(c.GONG + Vector2(-0.4, -1.6)), PI)
	await _still(3)


func _tune(n: int) -> void:
	for who in [2, 1, 0]:
		for agility in [1, 40]:
			_agile(agility)
			var out: Array = []
			for i in n:
				await _at_gong()
				c.ring()
				await _cross(who)
				out.append("%.1f/%d" % [c.t, c.falls] if c.last.why == "won" else "%s@%d" % [c.last.why, c.last.leg])
				Run.captions.clear()
			print("CROSSBOT tune who=%d agility=%d %s" % [who, agility, " ".join(out)])


func _agile(level: int) -> void:
	Run.data.skills["agility"] = Craft.xp_for(level) if level > 1 else 0
	ow.mover._stat_t = 0.0
	ow.mover._refresh_stats(0.0)


## How far the laden hero goes, off flat ground from a run-up of `run_` metres, once or twice.
func _leap(run_: float, twice: bool) -> float:
	var from := Vector2(481, 268)  # the sheep trial's field: level, and nothing on it
	bots._ar_put(Vector3(from.x, 0, from.y), -PI * 0.5)
	ow.set_meta("laden", true)
	var m = ow.mover
	for i in 400:
		if _pos().x - from.x >= run_:
			break
		bots._ar_step(DT, Vector2(0, -1))
	var at := _pos()
	m.try_jump()
	var foot: float = m._air_y
	while m._air and (m._air_y > foot or m._vy > 0.0):
		if twice and m._vy <= 0.0:
			m.try_jump()
		bots._ar_step(DT, Vector2(0, -1))
	ow.remove_meta("laden")
	return at.distance_to(_pos())


func _gaps() -> void:
	await _go(Vector2(481, 268))
	for a in [1, 40, 99]:
		_agile(a)
		print("CROSSBOT leap agility=%d (x%.2f) still=%.2f still2=%.2f run1.2=%.2f run2.4=%.2f run1.2x2=%.2f run2.4x2=%.2f sprint=%.2f sprintx2=%.2f" % [Run.skill("agility"), ow.mover._agi, _leap(0, false), _leap(0, true), _leap(1.2, false), _leap(2.4, false), _leap(1.2, true), _leap(2.4, true), _leap(14, false), _leap(14, true)])
	for l in 2:
		var line: Array = c.LINES[l]
		var p: Vector2 = c.at(c.LANDS[l])
		var out := ""
		var r := 0.0
		for i in line.size() + 1:
			var q: Vector2 = c.at(line[i][1]) if i < line.size() else c.at(c.LANDS[1 - l])
			var k: Array = c.KINDS[line[i][0]] if i < line.size() else [0.0, 0.0]
			var d := q - p
			var a := 0.0  # from the last edge the hero can stand on to the next, along the straight line
			var b := d.length()
			if i == 0 or i == line.size():
				for s in 200:
					var x := p + d * (s / 200.0)
					if i == 0 and not Land.is_water(x.x, x.y):
						a = b * s / 200.0
					if i == line.size() and Land.is_water(x.x, x.y):
						b = d.length() * (s + 1) / 200.0
			var near := (minf(k[0], k[1]) if float(k[1]) > 0.0 else float(k[0])) + 0.3
			out += " %s %.2f" % [line[i][0] if i < line.size() else "land", b - maxf(a, r) - (near if i < line.size() else 0.0)]
			r = near
			p = c.at(line[i][-1]) if i < line.size() else q
		print("CROSSBOT gaps line=%d%s" % [l, out])


func _pictures(list: PackedStringArray) -> void:
	while not Quests.road(true):
		await bots._ar_frame()
	for k in list.size():
		var v: Array = CROSS_VIEWS[int(list[k])]
		if c.running:
			c.stop("")
		Run.captions.clear()
		await _at_gong()
		if v[3] == "tuba":
			_give("city_cross_tuba")
		if v[3] != "idle":
			c.ring()
			var kind: String = v[3]
			if kind == "tuba":
				c.manual = true
				await _go(c.at(c.LANDS[0]), 3.6)
			else:
				await _cross(0, func() -> bool:
					match kind:
						"home": return c.leg == 1 and c.step == 1
						"sinking": return c.step == 1
						"barrel": return c.rider.get("kind", "") == "barrel" and c.rider.ride > 0.4
					return c.rider.get("kind", "") == kind)
				for i in (108 if kind == "sinking" else 4):
					_push(_pos(), 0.0)
			c.manual = true
		ow.hud.visible = v[0] == "play"
		print("CROSSBOT held %s" % list[k])
		var end := Time.get_ticks_msec() + 16000
		while k == list.size() - 1 or Time.get_ticks_msec() < end:
			_no_foes()
			ow.sky._day = 0.25
			if v[1] != Vector3.ZERO:
				ow.mover._cam_done = true
				var a: Vector2 = c.at(Vector2(v[1].x, v[1].z))
				var b: Vector2 = c.at(Vector2(v[2].x, v[2].z))
				ow.cam.position = Vector3(a.x, v[1].y + Land.WATER_Y, a.y)
				ow.cam.look_at(Vector3(b.x, v[2].y + Land.WATER_Y, b.y))
				ow.cam.fov = 62.0
			else:
				var to: Vector2 = _goal().p - _pos()
				ow.cam_yaw = atan2(-to.x, -to.y)
				ow.hero_yaw = ow.cam_yaw
				ow.hero.rotation.y = ow.hero_yaw
			await bots._ar_frame()


func _give(id: String) -> void:
	Run.data.quests[id] = {"step": 0, "count": 0, "done": false}
	Quests.touch()


func _clean() -> bool:
	return not c.running and not ow.get_meta("racing", false) and not ow.get_meta("laden", false) and (ow.get_meta("race_lines", []) as Array).is_empty() and c._gear == null


## Whether nothing of the river holds anybody.
func _sunk() -> bool:
	return c.floats.all(func(f: Dictionary) -> bool: return f.solid[7] == -INF)


func _steps(n: int, to := Vector2.INF, stick := 0.0) -> void:
	for i in n:
		_push(to if to != Vector2.INF else _pos(), stick)
		if i % 40 == 0:
			await bots._ar_frame()


## Straight off a float or the bank into the water, and out again.
func _fall(way: Vector2) -> void:
	var was: int = c.falls
	ow.mover.try_jump()
	for i in 60 * 6:
		_push(_pos() + way, 1.0 if i < 50 else 0.0)
		if c.falls > was and ow.mover._sink <= 0.0 and not ow.mover._air:
			break
		if not c.running and not ow.mover._air:
			break
	await bots._ar_frame()


func _check() -> void:
	while not Quests.road(true):
		await bots._ar_frame()
	Run.data.erase("cross")
	Run.data["feats"] = []
	_agile(1)
	await _at_gong()
	_row("gong", ow.near.get("id", "") == "crossing_gong" and ow.interaction.prompt() == "CROSS" and c.floats.size() == 10, "near=%s" % ow.near.get("id", ""))
	var free: bool = c.LANDS.map(func(l: Vector2) -> bool:
		for i in 9:
			var p: Vector2 = c.at(l) + Vector2.from_angle(i * 0.7) * (0.0 if i == 8 else 0.9)
			if not Land.is_water(p.x, p.y) and ow.terrain._blocked(Vector3(p.x, 0, p.y)):
				print("CROSSBOT blocked %s" % p)
				return false
		return true).all(func(x: bool) -> bool: return x)
	var gone: bool = c.floats.all(func(f: Dictionary) -> bool: return not f.node.visible)
	_row("idle", free and _sunk() and gone, "free=%s sunk=%s unseen=%s" % [free, _sunk(), gone])
	# By the prompt: on, and off again.
	var gold := int(Run.data.gold)
	ow.interaction.interact()
	var on: bool = c.running and ow.get_meta("racing", false) and ow.get_meta("laden", false) and c._gear != null and (ow.get_meta("race_lines", []) as Array).size() == 2
	await _still(6)
	var verb: String = ow.interaction.prompt()
	ow.interaction.interact()
	_row("stop", on and verb == "GIVE UP" and _clean() and c.last.why == "stop" and int(Run.data.gold) == gold)
	# Standing still on a ring: it goes under in its own time, and the hero is back on the bank with nothing lost but that.
	var hp: Variant = Run.data.get("hp")
	c.ring()
	await _cross(0, func() -> bool: return c.rider.get("kind", "") == "ring")
	var from: float = c.t
	var ringf: Dictionary = c.rider
	for i in 300:
		_push(_pos(), 0.0)
		if c.falls > 0:
			break
	var held: float = c.t - from
	c.manual = true
	await _steps(60)
	_row("sinks", held > 1.9 and held < 2.9 and c.falls == 1 and c.running and c.step == 0 and _pos().distance_to(c.at(c.LANDS[0])) < 1.0 and Run.data.get("hp") == hp, "held=%.2f at=%s" % [held, _pos()])
	await _steps(220)
	_row("rises", ringf.solid[7] > Land.WATER_Y + 0.3 and float(ringf.load) == 0.0, "y=%.2f" % ringf.y)
	# Off the bath into the river: back on the bath, and the run goes on from there. Left alone it holds for ever.
	c.stop("")
	await _at_gong()
	c.ring()
	await _cross(0, func() -> bool: return c.rider.get("kind", "") == "bath")
	c.manual = true
	var f0: int = c.falls
	await _fall(c.at(Vector2(5, 6)) - c.at(Vector2.ZERO))
	await _steps(60 * 8)
	_row("bath", c.falls == f0 + 1 and c.rider.get("kind", "") == "bath" and c.step == 4 and _pos().distance_to(c.rider.p) < 1.2, "on=%s step=%d falls=%d" % [c.rider.get("kind", ""), c.step, c.falls])
	# Given up in midstream: the river takes its bath back, and the hero is on the bank, out of the water.
	c.ring()
	await _steps(200)
	_row("give_up", _clean() and _sunk() and not Land.is_water(ow.hero_pos.x, ow.hero_pos.z) and not ow.mover._air, "at=%s" % _pos())
	# Round by land: it does not count, and says so; from the bank the line begins at it does again.
	await _at_gong()
	c.ring()
	c.manual = true
	await _go(c.at(Vector2(16, -9)))
	await _steps(4)
	await _go(c.at(c.LANDS[1]))
	await _steps(4)
	var cheat: bool = c.running and c.leg == 0 and not c.ok
	await _go(c.at(c.LANDS[0]))
	await _steps(4)
	_row("land", cheat and c.ok)
	# Off up the bank on foot; set down far away; leaving the land.
	await _go(c.at(Vector2(18, -9.5)))
	for i in 900:
		if not c.running:
			break
		_push(c.at(Vector2(18, -60)))
		if i % 40 == 0:
			await bots._ar_frame()
	c.manual = false
	_row("walk_off", _clean() and c.last.why == "stop", "at=%s" % _pos())
	await _at_gong()
	c.ring()
	await _go(Vector2(300, 200))
	await _still(4)
	_row("far_off", _clean() and c._root == null)
	await _at_gong()
	c.ring()
	ow._leaving = true
	c.tick(DT)
	ow._leaving = false
	_row("leaving", _clean())
	# Too hasty: the stick held forward all the way and a jump at every edge.
	await _at_gong()
	c.ring()
	c.manual = true
	for i in 60 * 12:
		if c.falls > 0:
			break
		if not ow.mover.airborne() and (i % 50 == 40):
			ow.mover.try_jump()
		_push(c.at(Vector2(30, 0)))
	_row("hasty", c.falls > 0 and c.running)
	# Nothing done: it runs out.
	await _go(c.at(c.LANDS[0]))
	c.t = c.LIMIT - 0.5
	await _steps(60)
	_row("late", _clean() and int(Run.data.gold) == gold)
	# Over and home as a newcomer with Agility 1, then well enough for the second prize; each paid once.
	await _at_gong()
	c.ring()
	_agile(1)
	var level: int = Run.skill("agility")
	await _cross(2)
	var first := "%.1f/%d %s" % [c.t, c.falls, c.last.why]
	for i in 3:
		if int(c.save().paid) >= 1:
			break
		await _at_gong()
		c.ring()
		await _cross(1)
	var paid := int(c.save().paid)
	var sum := 0
	for i in paid:
		sum += int(c.PRIZES[i][2])
	_row("newcomer", paid >= 1 and _clean() and int(Run.data.gold) == gold + sum, "%s paid=%d agility=%d" % [first, paid, level])
	_give("city_cross_over")
	_give("city_cross_cert")
	Quests.talk("horace")
	for i in 4:
		await _at_gong()
		c.ring()
		await _cross(0)
		if int(c.save().paid) >= 3:
			break
	gold = int(Run.data.gold)
	var had := int(c.save().paid)
	await _at_gong()
	c.ring()
	await _cross(0)
	_row("won", c.last.why == "won" and c.last.falls == 0 and had == 3 and int(Run.data.gold) == gold and float(c.save().best) > 5.0, "t=%.1f falls=%d paid=%d best=%.1f" % [c.t, c.falls, had, float(c.save().best)])
	# At fifteen frames a second.
	slow = 4
	await _at_gong()
	c.ring()
	await _cross(0)
	slow = 1
	_row("choppy", c.last.why == "won" and c.last.falls <= 2, "t=%.1f falls=%d" % [c.t, c.falls])
	# With the tuba: a fall ends it on the bank; dry, it counts.
	_give("city_cross_tuba")
	await _at_gong()
	c.ring()
	var worn: bool = c._tuba
	c.manual = true
	await _go(c.at(c.LANDS[0] + Vector2(0, -0.6)))
	await _fall(c.at(Vector2(-1, -5)) - c.at(Vector2.ZERO))
	await _steps(80)
	var wet: bool = _clean() and c.last.why == "stop" and _pos().distance_to(c.at(c.LANDS[0])) < 1.5
	var before := int(Quests.state("city_cross_tuba").step)
	for i in 4:
		await _at_gong()
		c.ring()
		await _cross(0)
		if c.last.why == "won":
			break
	_row("tuba", worn and wet and before == 0 and int(Quests.state("city_cross_tuba").step) == 1, "worn=%s wet=%s" % [worn, wet])
	Quests.talk("olive")
	Quests.talk("horace")
	var told: bool = Quests.state("city_cross_over").get("done", false) and Quests.state("city_cross_tuba").get("done", false)
	var ask: Dictionary = Quests.talk("olive")
	gold = int(Run.data.gold)
	Quests.act("choose:city_cross_cert:frame")
	_row("quests", told and ask.get("choices", []).size() == 3 and bool(Quests.state("city_cross_cert").get("done", false)) and int(Run.data.gold) > gold, "told=%s choices=%d garlic=%+d" % [told, ask.get("choices", []).size(), int(Run.data.gold) - gold])

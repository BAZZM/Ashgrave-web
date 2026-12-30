extends "res://scripts/nab_bot.gd"
## ---- The bouncing drums (game/land/play_drums.gd, docs/PLAYTHINGS.md), loaded by delf_bot.gd: `--play=drums`. Every drum
## stands on free ground a hero can reach, a landing throws as high as it says, higher on the beat and back to the first off
## it, a press too soon is no beat, walking on is no landing, two of them lead up to a roof and a ledge, and the Thunder Road
## is run with the real movement code, fallen off, finished and paid once. Prints "PLAY <check> ok=..." and "PLAY done: N".
## `--play-shot=N` holds picture N instead, at the moment it says; `--play-shot=0,3,4` goes through several.

## [name, camera from the drum, looking at (from the drum), site, drum, what happens]
const DRUM_PICS := [
	["stand", Vector3(-9.5, 3.2, 5.6), Vector3(-3.6, 1.2, 1.8), "road", 0, "stand"],
	["road", Vector3(-10.0, 6.0, 13.0), Vector3(2.0, -2.0, -22.0), "road", 0, "stand"],
	["below", Vector3(-15.0, -4.6, 9.0), Vector3(0.0, -1.0, -9.0), "road", 3, "up"],
	["beat", Vector3(-5.0, 3.6, 5.6), Vector3(0.0, 1.1, 0.0), "toff", 0, "beat"],
	["ring", Vector3(-4.0, 4.6, 6.0), Vector3(0.0, 0.9, 0.0), "wood", 0, "ring"],
	["delf", Vector3(-13.0, 4.0, 13.0), Vector3(-1.0, 4.5, -4.0), "delf", 0, "up"],
	["green", Vector3(-6.0, 4.0, -7.5), Vector3(2.5, 1.2, 0.0), "green", 0, "stand"],
	["drummer", Vector3(-9.2, 2.0, 1.4), Vector3(-5.7, 0.9, 2.7), "road", 0, "away"],
	["prove", Vector3(-6.0, 3.4, 7.0), Vector3(1.0, 0.8, -1.0), "prove", 0, "stand"],
	["shore", Vector3(-7.0, 4.4, -8.0), Vector3(1.5, 0.4, 2.0), "shore", 0, "stand"],
	["moor", Vector3(6.0, 3.6, 7.0), Vector3(0.0, 0.8, 0.0), "moor", 0, "stand"],
	["end", Vector3(10.0, 3.0, -12.0), Vector3(-1.0, 0.0, 6.0), "road", 8, "stand"],
]

var p: RefCounted
var m
var n := 0


func _play(name: String, ok: bool, kv := "") -> void:
	n += 1
	print("PLAY %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	for k in 1200:
		if ow.play != null and ow.play.parts.has("drums"):
			break
		await bots._ar_frame()
	p = ow.play.parts.drums
	m = ow.mover
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-shot="):
			var which := a.trim_prefix("--play-shot=")
			if "," in which:
				for i in which.split(","):
					await _drum_pic(int(i), 6000)
				print("PLAY shots over")
				return
			await _drum_pic(int(which), 0)
			return
	Run.data.erase("drums")
	await _stands()
	await _heights()
	await _walked_on()
	await _leads("green", Vector2(1.0, 0.0), 4.4, 1)
	await _leads("delf", Vector2(0.0, -1.0), 10.9, 3)
	await _pairs()
	await _thunder()
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


func _first(site: String) -> int:
	return p._sites[site][1]


## On drum i's skin, standing.
func _on(i: int, yaw := 0.0) -> void:
	var d: Array = p.drums[i]
	bots._ar_put(Vector3(d[0], 0, d[1]), yaw)
	m._on = true
	m._feet = d[2]
	ow.hero_pos.y = d[2]
	p._stood = i
	p.level = -1
	p._from = -1.0
	p._press = -99.0


func _step(stick := Vector2.ZERO) -> void:
	bots._ar_step(DT, stick)
	p.frame(DT)


func _face(to: Vector2) -> void:
	var v := to - Vector2(ow.hero_pos.x, ow.hero_pos.z)
	ow.cam_yaw = atan2(-v.x, -v.y)


## In the air until the feet are down again or thrown again; how high they went over `from`. press_at: seconds before the
## skin to press the jump (negative: after the last throw).
func _flight(from: float, stick := Vector2.ZERO, press_at := INF) -> float:
	var top := -INF
	var was: float = m._vy
	var pressed := false
	var t := 0.0
	while t < 6.0:
		if not pressed and press_at < 0.0 and t >= -press_at:
			pressed = true
			m.press_jump()
		if not pressed and press_at > 0.0 and press_at < INF and p.coming()[1] <= press_at:
			pressed = true
			m.press_jump()
		_step(stick)
		t += DT
		top = maxf(top, m._air_y - from)
		if not m.airborne() or m._vy > was + 1.0 and t > 0.3:
			break
		was = m._vy
	return top


func _near(a: float, b: float, off := 0.35) -> bool:
	return absf(a - b) <= off


func _stands() -> void:
	for i in p.drums.size():
		var d: Array = p.drums[i]
		var at := Vector2(d[0], d[1])
		await _go(at, 0.0)
		await _wait(3)
		var free := 0
		for k in 16:
			var q: Vector2 = at + Vector2.from_angle(TAU * k / 16.0) * (p.R + 1.3)
			free += int(not ow.terrain._blocked(Vector3(q.x, 0, q.y)))
		var near := INF
		for key in ow._chunks:
			for o: Vector3 in ow._chunks[key].obstacles:
				near = minf(near, at.distance_to(Vector2(o.x, o.y)) - o.z - p.R)
			for s: Array in ow._chunks[key].solids:
				if s[7] > Land.height(at.x, at.y):
					near = minf(near, at.distance_to(Vector2(s[0], s[1])) - s[9] - p.R)
		var who := INF
		for e: Dictionary in ow.ents:
			if e.id != "drums_sleeper":
				who = minf(who, at.distance_to(Vector2(e.pos.x, e.pos.z)) - (5.0 if e.type == "foe" else 0.0))
		for loop: Array in ow.places.WALK_LOOPS:  # the villagers' rounds go through whatever stands on them
			for k in loop.size():
				who = minf(who, at.distance_to(Geometry2D.get_closest_point_to_segment(at, loop[k], loop[(k + 1) % loop.size()])) - p.R + 0.5)
		var road: float = Land.road_dist(at.x, at.y) - p.R
		var over: float = float(d[2]) - Land.height(at.x, at.y)
		_play("place_%s_%d" % [d[3], d[4]], free >= 15 and near > 0.3 and who > 3.0 and road > 2.0 and Land.water_dist(at.x, at.y) > 9.0 and over > 0.25,
			"free=%d/16 clear=%.1f others=%.1f road=%.1f skin=%.1f over=%.1f" % [free, near, who, road, d[2], over])


func _heights() -> void:
	var i := _first("toff")
	var y: float = p.drums[i][2]
	await _go(Vector2(p.drums[i][0] - 14.0, p.drums[i][1]), 0.0)
	await _wait(6)
	_no_foes()
	# From the ground: a run, a jump, and the skin throws.
	_face(Vector2(p.drums[i][0], p.drums[i][1]))
	var t := 0.0
	while Vector2(ow.hero_pos.x - p.drums[i][0], ow.hero_pos.z - p.drums[i][1]).length() > 7.0 and t < 4.0:
		_step(Vector2(0, -1))
		t += DT
	m.press_jump()
	_flight(y, Vector2(0, -1))
	_play("jumped_onto", m.airborne() and p.level == 0, "level=%d fell_on=%d" % [p.level, p._by])
	_on(i)
	_step()
	m.press_jump()
	var h := _flight(y)
	_play("first", _near(h, 5.0), "up=%.2f" % h)
	h = _flight(y)
	_play("off_the_beat", _near(h, 5.0), "up=%.2f" % h)
	var ups: Array = []
	_flight(y, Vector2.ZERO, 0.12)
	for k in 5:
		ups.append(_flight(y, Vector2.ZERO, 0.12 if k < 4 else INF))
	_play("on_the_beat", _near(ups[0], 8.0) and _near(ups[1], 11.0) and _near(ups[2], 14.0) and _near(ups[3], 14.0), "up=%.1f,%.1f,%.1f,%.1f" % [ups[0], ups[1], ups[2], ups[3]])
	h = _flight(y)
	_play("miss_resets", _near(h, 5.0), "up=%.2f" % h)
	# Just after the skin threw counts too, and is the same height.
	_flight(y)
	h = _flight(y, Vector2.ZERO, -0.12)
	_play("just_after", _near(h, 8.0), "up=%.2f" % h)
	# Too soon does not count, and neither does drumming on the button.
	_on(i)
	m.press_jump()
	_flight(y, Vector2.ZERO, 0.31)
	h = _flight(y)
	_play("too_soon", _near(h, 5.0), "up=%.2f" % h)
	_on(i)
	m.press_jump()
	var top := 0.0
	t = 0.0
	var k := 0
	while t < 5.0:
		k += 1
		if t > 0.9 and k % 4 == 0:
			m.press_jump()
		_step()
		t += DT
		top = maxf(top, m._air_y - y)
	_play("mashing", top < 9.0, "up=%.2f" % top)
	# The hero's own second jump is still there on the way.
	_on(i)
	m.press_jump()
	var before: int = m.air_jump_count
	for q in 28:
		_step()
	m.press_jump()
	_play("second_jump", m.air_jump_count == before + 1)
	# And off the drums the button is the hero's own.
	bots._ar_put(Vector3(p.drums[i][0] - 9.0, 0, p.drums[i][1]))
	before = m.jump_count
	m.press_jump()
	h = _flight(m._feet)
	_play("plain_jump", m.jump_count == before + 1 and h < 2.0 and not m.airborne(), "up=%.2f" % h)


func _walked_on() -> void:
	var i := _first("prove")
	var d: Array = p.drums[i]
	for from: float in [0.0, 1.6, 3.2, 4.7]:
		var q := Vector2(d[0], d[1]) + Vector2.from_angle(from) * 5.0
		await _go(q, 0.0)
		await _wait(6)
		_no_foes()
		p._stood = -1
		_face(Vector2(d[0], d[1]))
		var top := 0.0
		var bumps := 0
		var up := false
		var t := 0.0
		while t < 3.0:
			if Vector2(ow.hero_pos.x - d[0], ow.hero_pos.z - d[1]).length() > 0.4:
				_face(Vector2(d[0], d[1]))
			_step(Vector2(0, -0.6) if Vector2(ow.hero_pos.x - d[0], ow.hero_pos.z - d[1]).length() > 0.4 else Vector2.ZERO)
			t += DT
			if m.airborne() and not up:
				bumps += 1
			up = m.airborne()
			top = maxf(top, ow.hero_pos.y - float(d[2]))
		_play("walked_on_%d" % int(from * 10.0), bumps == 1 and top < 0.6 and m.on_top() and _near(m._feet, d[2], 0.01), "bumps=%d up=%.2f feet=%.2f skin=%.2f" % [bumps, top, m._feet, d[2]])


## From a drum up onto something: beats until the throw is the `need`th step, then towards it, and stood on at `high` or more over the ground.
func _leads(site: String, way: Vector2, high: float, need: int) -> void:
	var i := _first(site)
	var d: Array = p.drums[i]
	await _go(Vector2(d[0], d[1]) + Vector2(3.0, 3.0), 0.0)
	await _wait(20)
	_no_foes()
	_on(i)
	_face(Vector2(d[0], d[1]) + way * 10.0)
	m.press_jump()
	for k in need - 1:
		_flight(d[2], Vector2.ZERO, 0.1)
	_last_beat()
	var t := 0.0
	var ground := Land.height(d[0], d[1])
	while m.airborne() and t < 6.0:
		var top: float = ow.terrain.top_under(ow.hero_pos.x, ow.hero_pos.z, m._air_y)
		_step(Vector2.ZERO if top > ground + high - 0.6 else Vector2(0, -1))
		t += DT
	for k in 10:
		_step()
	_play("leads_up_%s" % site, m.on_top() and m._feet - ground >= high, "up=%.1f of %.1f at=%.1f,%.1f beats=%d" % [m._feet - ground, high, ow.hero_pos.x, ow.hero_pos.z, need])


## Down to the skin with a press on the beat, the stick pushed only as the feet meet it.
func _last_beat() -> void:
	var pressed := false
	var was: float = m._vy
	while m.airborne():
		var left: float = p.coming()[1]
		if not pressed and left < 0.15:
			pressed = true
			m.press_jump()
		_step(Vector2(0, -1) if left < 0.05 else Vector2.ZERO)
		if m._vy > was + 1.0:
			return
		was = m._vy


## Across a pair and back with the stick held at the other: the throw comes down on it.
func _pairs() -> void:
	for site in ["wood", "toff"]:
		var i := _first(site)
		await _go(Vector2(p.drums[i][0], p.drums[i][1]) + Vector2(3.0, 3.0), 0.0)
		await _wait(10)
		_no_foes()
		_on(i)
		var hops := 0
		var to := i + 1
		_face(Vector2(p.drums[to][0], p.drums[to][1]))
		_step(Vector2(0, -0.31))
		m.press_jump()
		for k in 4:
			_face(Vector2(p.drums[to][0], p.drums[to][1]))
			_skip(to, i if to == i + 1 else i + 1)
			if p._by != to or not m.airborne():
				break
			hops += 1
			to = i if to == i + 1 else i + 1
		_play("pair_" + site, hops >= 3, "hops=%d" % hops)


## In the air with the stick held at drum `to` until something is landed on; near its end already looking at `then`.
func _skip(to: int, then := -1, beat := false) -> void:
	var was: float = m._vy
	var t := 0.0
	var pressed := false
	while t < 5.0 and m.airborne():
		var left: float = p.coming()[1]
		_face(Vector2(p.drums[to][0], p.drums[to][1]))
		if then >= 0 and left < 0.05:
			_face(Vector2(p.drums[then][0], p.drums[then][1]))
		if beat and not pressed and left < 0.15:
			pressed = true
			m.press_jump()
		_step(Vector2(0, -1))
		t += DT
		if m._vy > was + 1.0:
			return
		was = m._vy


## Runs the road from a stand on the first drum by these drums; returns the time it was given, or -1.
func _run_road(by: Array, beat: bool) -> float:
	var i0 := _first("road")
	_on(i0)
	p.last_time = -1.0
	_face(Vector2(p.drums[i0 + int(by[0])][0], p.drums[i0 + int(by[0])][1]))
	if beat:
		# Warmed up on the first: thrown by it once, and left on the beat.
		m.press_jump()
		_flight(p.drums[i0][2])
		_last_beat()
	else:
		_step(Vector2(0, -0.31))
		m.press_jump()
	for k in by.size():
		_skip(i0 + int(by[k]), i0 + int(by[mini(k + 1, by.size() - 1)]), beat)
		if p._by != i0 + int(by[k]) or not m.airborne():
			print("PLAYNOTE off the road at hop %d (drum %d): by=%d at=%.1f,%.1f y=%.1f" % [k, by[k], p._by - i0, ow.hero_pos.x, ow.hero_pos.z, ow.hero_pos.y])
			break
	return p.last_time


func _thunder() -> void:
	var i0 := _first("road")
	var d: Array = p.drums[i0]
	await _go(Vector2(d[0], d[1]) + Vector2(-4.0, 1.0), 0.0)
	await _wait(30)
	_no_foes()
	Run.data.erase("drums")
	var sleeper: Dictionary = {}
	for e: Dictionary in ow.ents:
		if e.id == "drums_sleeper":
			sleeper = e
	var heard: Array = []
	for k in 6:
		if not sleeper.is_empty():
			ow.near = sleeper
			ow.interaction.interact()
			heard.append(Run.captions[-1] if not Run.captions.is_empty() else "")
	var lines := {}
	for h in heard:
		lines[h] = true
	_play("drummer", lines.size() == 6 and p.saved().get("heard", 0) == 6, "lines=%d" % lines.size())
	# From the grass onto the first, as a player would.
	bots._ar_put(Vector3(d[0] - 11.0, 0, d[1] + 5.0))
	_face(Vector2(d[0], d[1]))
	var t := 0.0
	while Vector2(ow.hero_pos.x - d[0], ow.hero_pos.z - d[1]).length() > 7.0 and t < 4.0:
		_step(Vector2(0, -1))
		t += DT
	m.press_jump()
	_flight(d[2], Vector2(0, -1))
	_play("road_climbed", p._by == i0 and p.running(), "by=%d" % (p._by - i0))
	# A fall: past the second, onto the grass.
	var gold := int(Run.data.gold)
	_on(i0)
	_face(Vector2(p.drums[i0 + 1][0], p.drums[i0 + 1][1]))
	_step(Vector2(0, -0.31))
	m.press_jump()
	_skip(i0 + 1)
	var had: bool = p.running() and p._got == 1
	ow.cam_yaw = PI * 0.5
	while m.airborne():
		_step(Vector2(0, -1))
	_play("road_fall", had and not p.running() and p.falls > 0 and int(Run.data.gold) == gold, "falls=%d y=%.1f" % [p.falls, ow.hero_pos.y])
	# Up onto the last from the side is no finish.
	_on(i0 + 8)
	m.press_jump()
	_flight(d[2])
	_play("road_no_cheat", float(p.saved().get("best", 0.0)) == 0.0 and int(Run.data.gold) == gold)
	var xp: int = Run.skill_xp("agility")
	var slow := _run_road([1, 2, 3, 4, 5, 6, 7, 8], false)
	var got: int = Run.skill_xp("agility") - xp
	_play("road_run", slow > 0.0 and slow < 14.0 and int(Run.data.gold) - gold == p.PAY and got >= int(round(p.XP * Craft.XP_RATE)), "time=%.2f gold=+%d xp=+%d" % [slow, int(Run.data.gold) - gold, got])
	gold = int(Run.data.gold)
	var quick := _run_road([2, 4, 6, 8], true)
	_play("road_on_the_beat", quick > 0.0 and quick < slow * 0.85, "time=%.2f against %.2f" % [quick, slow])
	_play("road_paid_once", int(Run.data.gold) == gold and _near(float(p.saved().best), minf(slow, quick), 0.02) and int(p.saved().paid) == 1, "best=%.2f" % float(p.saved().get("best", 0.0)))
	var again := _run_road([1, 2, 3, 4, 5, 6, 7, 8], false)
	_play("road_best_kept", again > 0.0 and _near(float(p.saved().best), quick, 0.02), "time=%.2f best=%.2f" % [again, float(p.saved().best)])
	# Missed a beat half way: still fine.
	var mixed := _run_road([1, 2, 3, 4, 5, 6, 7, 8], true)
	_play("road_short_hops_on_the_beat", mixed > 0.0, "time=%.2f" % mixed)


func _drum_pic(i: int, ms: int) -> void:
	var s: Array = DRUM_PICS[i]
	var k: int = _first(s[3]) + int(s[4])
	var d: Array = p.drums[k]
	await _go(Vector2(d[0], d[1]), 0.6)
	await _wait(20)
	_no_foes()
	_on(k, 0.6)
	var o := Vector3(d[0], d[2], d[1])
	match s[5]:
		"up", "ring", "beat":
			_step()
			m.press_jump()
			if s[5] == "up":
				for q in 22:
					_step()
			else:
				_flight(d[2], Vector2.ZERO, 0.12)
				if s[5] == "beat":
					_flight(d[2], Vector2.ZERO, 0.12)
				for q in 9 if s[5] == "beat" else 0:
					_step()
				if s[5] == "ring":
					while p.coming()[1] > 0.2:
						_step()
		"away":
			bots._ar_put(Vector3(d[0] - 14.0, 0, d[1]))
	var held: Vector3 = ow.hero_pos
	var yaw: float = ow.hero_yaw
	var t0: float = p._t
	ow.hud.visible = false
	var from := Time.get_ticks_msec()
	print("PLAYSHOT %s" % s[0])
	while ms == 0 or Time.get_ticks_msec() - from < ms:
		ow.sky._day = 0.25
		if s[5] in ["up", "ring", "beat"]:
			p._t = t0  # the moment is held
			ow.hero.play(&"jump")
			m._air = true
			m._vy = -1.0 if s[5] == "ring" else 1.0
		ow.hero_pos = held
		ow.hero.position = held
		ow.hero.rotation.y = yaw
		p._draw()
		m._cam_done = true
		ow.cam.position = o + s[1]
		ow.cam.position.y = maxf(ow.cam.position.y, Land.height(ow.cam.position.x, ow.cam.position.z) + 0.6)
		ow.cam.look_at(o + s[2])
		ow.cam.fov = 60.0
		await bots._ar_frame()
		ow.hero_pos = held
		if s[5] != "away" and s[5] != "stand":
			m._air_y = held.y

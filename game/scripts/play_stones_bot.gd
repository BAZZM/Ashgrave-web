extends RefCounted
## ---- The Slippy Stones' test (tools/check.js scenario `play-stones`): `--autoplay=gather --delf-test --play=stones`. Goes
## down the run with the real movement code, one single jump a stone, no sprint and no second jump, then does it all wrong:
## stands still, misses stones out, gets on from the bank, never signs on. Prints "PLAY <name> ok=..." and "PLAY done: N".
## `--play-shot=N` holds picture N of SHOTS instead (check.js --probe --shots).

const DT := 1.0 / 60.0
## Seconds a player takes, after landing, to see the next stone and go: the go PAR is set by, and a slow one.
const QUICK := 0.22
const SLOW := 0.45
## [camera from the subject, looking at (from the subject), the subject: a stone's number or -1 for the chair, the hero on stone (-1: by the chair)]
const SHOTS := [
	[Vector3(3.6, 3.0, 4.0), Vector3(0.5, 2.0, 0.0), -1, -1],
	[Vector3(-4.2, 4.6, -7.5), Vector3(0.6, 0.0, 5.5), 0, 0],
	[Vector3(4.4, 2.3, 3.6), Vector3(0.0, 0.4, 0.4), 9, 9],
	[Vector3(3.2, 2.8, -6.2), Vector3(0.0, 1.0, 1.2), 16, 16],
	[Vector3(4.6, 3.4, -4.4), Vector3(-0.3, 0.0, 1.8), 11, 12],
	[Vector3(4.8, 3.6, -4.6), Vector3(0.0, 0.0, 1.6), 2, 2],
	[Vector3(5.5, 30.0, 16.0), Vector3(-3.0, 0.0, -4.0), 8, 8],
]

var bots
var ow
var st                   # game/land/play_stones.gd
var said := 0


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	said += 1
	print("PLAY %s ok=%s %s" % [name, ok, kv])


func _tick(stick := Vector2.ZERO, surroundings := false) -> void:
	bots._ar_step(DT, stick, surroundings)
	ow.play.frame(DT)


func _idle(seconds: float) -> void:
	for i in int(seconds / DT):
		_tick()


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _face(to: Vector2) -> Vector2:
	var d := to - _flat(ow.hero_pos)
	ow.cam_yaw = atan2(-d.x, -d.y)
	return d


func _heard(words: String) -> bool:
	return Run.captions.any(func(c: Variant) -> bool: return str(c).contains(words))


## The hero standing on stone k, as if they had jumped there facing the next.
func _stand_on(k: int) -> void:
	var s: Dictionary = st.stones[k]
	var to: Vector2 = Vector2(st.stones[mini(k + 1, st.stones.size() - 1)].at) - Vector2(s.x, s.z)
	bots._ar_put(Vector3(s.x, 0, s.z), atan2(-to.x, -to.y))
	ow.mover._on = true
	ow.mover._feet = s.top
	ow.hero_pos.y = s.top
	st.on = -1


## Beside the first stone on the bank, everything as it was at the start.
func _home() -> void:
	var s: Dictionary = st.stones[0]
	var q: Vector3 = st._ashore_by(s)
	bots._ar_put(q)
	_idle(4.0)
	Run.captions.clear()


## Everything in its place and the sinkers up.
func _sign() -> void:
	_home()
	ow.near = st.ents[0]
	ow.interaction.interact()


## One jump from where the hero is to stone k: up to it at a run, off when the jump will carry, letting go of the stick
## when it would carry too far. Returns whether the hero stands on it.
func _hop(k: int, delay: float) -> bool:
	var m = ow.mover
	var s: Dictionary = st.stones[k]
	var dunks: int = m.dunk_count
	var t := 0.0
	while t < delay and not m.airborne():
		_tick()
		t += DT
	while t < 6.0 and not m.airborne():
		var d := _face(Vector2(s.x, s.z))
		if s.solid[7] < Land.WATER_Y + 0.25 or d.length() > 7.5:  # not up yet, or too far off
			_tick()
			t += DT
			continue
		var spd: float = m.speed()
		var air := 2.0 * sqrt(2.0 * m.jump_height(spd) / m.JUMP_GRAVITY)
		var ahead := _flat(ow.hero_pos) + d.normalized() * 0.3
		var edge: bool = ow.terrain._blocked(Vector3(ahead.x, 0, ahead.y), 0.0, m._feet)
		if maxf(spd, 4.0) * air >= d.length() - 0.2 or edge and spd > 1.0:
			m.try_jump()
		_tick(Vector2(0, -1))
		t += DT
	while m.airborne() and t < 9.0:
		var d := _face(Vector2(s.x, s.z))
		var v: float = m._vy
		var left: float = (v + sqrt(maxf(v * v + 2.0 * m.JUMP_GRAVITY * (m._air_y - s.top), 0.0))) / m.JUMP_GRAVITY
		var over: float = m.speed() * left - d.length()
		_tick(Vector2(0, -1) if over < 0.1 else Vector2(0, 1) if over > 0.9 else Vector2.ZERO)
		t += DT
	return m.dunk_count == dunks and st._under() == k


## From stone `from` to stone `to`, a hop at a time. Returns the number of the first one missed, or -1.
func _cross(from: int, to: int, delay: float) -> int:
	for k in range(from, to + 1):
		if not _hop(k, delay):
			var p: Vector3 = ow.hero_pos
			print("PLAY-NOTE missed %d (%s) at=%.1f,%.1f under=%d stone=%.1f,%.1f" % [k, st.stones[k].kind, p.x, p.z, st._under(), st.stones[k].x, st.stones[k].z])
			return k
	return -1


## Wait for a dunking; seconds until it, or -1.
func _until_wet(most: float) -> float:
	var n: int = ow.mover.dunk_count
	var t := 0.0
	while t < most:
		_tick()
		t += DT
		if ow.mover.dunk_count > n:
			return t
	return -1.0


## Out of the water again: on free ground, how far from stone k.
func _out(k: int) -> float:
	_idle(1.0)
	var p: Vector3 = ow.hero_pos
	if ow.mover.airborne() or not ow.mover.is_free(p) or Land.is_water(p.x, p.z):
		return 999.0
	return _flat(p).distance_to(Vector2(st.stones[k].at))


func run() -> void:
	Engine.time_scale = 1.0
	var mid := Vector3(Land.river_x(-146.0) - 7.0, 0, -146.0)
	bots._ar_put(mid)
	await bots._ar_ready(mid)
	var guard := 0
	while ow.play == null and guard < 600:
		await bots._ar_frame()
		guard += 1
	st = ow.play.parts.stones
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-shot="):
			await _shots(a.trim_prefix("--play-shot=").split(","))
			return
	# The land all the way down, built once.
	for z: float in [-120.0, -92.0, -66.0, -146.0]:
		var p := Vector3(Land.river_x(z) - 8.0, 0, z)
		bots._ar_put(p)
		await bots._ar_ready(p)
	for i in 20:
		await bots._ar_frame()
	for e in ow.ents.duplicate():
		if e.type == "foe" and st._off(e.pos) < 14.0:
			print("PLAY-NOTE foe %s at %.0f,%.0f is %.1f from the river's middle" % [e.get("wild", "?"), e.home.x, e.home.z, st._off(e.home)])
	Run.data.erase("stones")
	_home()
	_norman()
	_dry_run()
	_second_go()
	_sinker()
	_slippy()
	_carriers()
	_wet_run()
	_cheats()
	_lines()
	await _gone()
	print("PLAY done: %d" % said)
	ow.get_tree().quit()


## He can be reached and asked, and the old prompt is not there beside him.
func _norman() -> void:
	var e: Dictionary = st.ents[0]
	var free: bool = ow.mover.is_free(e.pos)
	bots._ar_put(e.pos)
	for i in 20:
		_tick(Vector2.ZERO, true)
	_say("norman", free and ow.near.get("id", "") == "play_stones", "near=%s at=%.1f,%.1f road=%.0f" % [ow.near.get("id", ""), e.pos.x, e.pos.z, Land.road_dist(e.pos.x, e.pos.z)])
	var old := 0
	for x in ow.ents:
		old += int(x.type == "stones")
	_say("old_prompt_gone", old == 0, "left=%d" % old)
	# Every stone is in the river, with nothing of the land's in it, and one jump from the last.
	var worst := 0.0
	var dry: Array = []
	for k in st.stones.size():
		var s: Dictionary = st.stones[k]
		var p: Vector2 = s.at
		if not Land.is_water(p.x, p.y):
			dry.append(k)
		if k > 0:
			var a: Dictionary = st.stones[k - 1]
			var from: Vector2 = a.stop if a.kind == "turtle" else a.at
			worst = maxf(worst, from.distance_to(p) - s.r - a.r - 0.6)
	_say("gaps", dry.is_empty() and worst < 3.0, "widest=%.2f dry=%s" % [worst, dry])


func _dry_run() -> void:
	var gold := int(Run.data.gold)
	var xp: float = _agility()
	var m = ow.mover
	_sign()
	var twice: int = m.air_jump_count
	var missed := _cross(0, st.stones.size() - 1, QUICK)
	var d: Dictionary = st.save()
	_say("run", missed == -1 and not st.running and float(d.best) > 0.0 and m.air_jump_count == twice, "time=%.1f par=%.1f missed=%d dunks=%d sprint=%s" % [d.best, st.PAR, missed, d.dunks, m.sprinting()])
	var want: int = st.PAY.finish + st.PAY.dry + st.PAY.quick
	_say("paid", int(Run.data.gold) - gold == want and _agility() - xp >= st.AGILITY and d.paid.size() == 3, "gold=+%d want=%d agility=+%.0f paid=%s" % [int(Run.data.gold) - gold, want, _agility() - xp, d.paid])
	_say("not_racing", not ow.get_meta("racing", false) and _heard("The bell rings"))


func _agility() -> float:
	return float((Run.data.skills as Dictionary).get("agility", 0))


## A slower go: nothing more is paid, and the best stays.
func _second_go() -> void:
	var best := float(st.save().best)
	_sign()
	var gold := int(Run.data.gold)
	var missed := _cross(0, st.stones.size() - 1, SLOW)
	var took := snappedf(st.clock, 0.1)
	_say("slow_go", missed == -1 and took > best and float(st.save().best) == best and int(st.save().goes) == 2, "time=%.1f best=%.1f missed=%d" % [took, st.save().best, missed])
	_say("paid_once", missed == -1 and int(Run.data.gold) == gold, "gold=+%d" % (int(Run.data.gold) - gold))


func _sinker() -> void:
	_home()
	_stand_on(1)
	var s: Dictionary = st.stones[1]
	var top: float = s.top
	_idle(0.5)
	var part: float = top - s.top
	var t := _until_wet(4.0) + 0.5
	_say("sinks", part > 0.1 and part < 0.4 and t > 0.9 and t < 1.7, "after=%.2f half_way=%.2f" % [t, part])
	var far := _out(0)
	_say("dunk_to_bank", far < 9.0, "from_first_mark=%.1f" % far)
	var n: int = ow.mover.dunk_count
	_idle(4.0)
	_say("no_loop", ow.mover.dunk_count == n and not ow.mover.airborne())
	_say("comes_back", absf(s.top - top) < 0.02, "top=%.2f was=%.2f" % [s.top, top])
	# Left in time, it does no harm.
	_stand_on(1)
	var next := _cross(2, 3, 0.4)
	_say("left_in_time", next == -1, "missed=%d" % next)


func _slippy() -> void:
	_home()
	_stand_on(2)
	var ok := _hop(3, 0.0)
	var p := _flat(ow.hero_pos)
	_idle(0.3)
	var slid := _flat(ow.hero_pos).distance_to(p)
	var t := _until_wet(4.0)
	_say("slips", ok and slid > 0.5 and t > 0.0 and t < 1.6, "in_0.3s=%.2f wet_after=%.2f" % [slid, t + 0.3])
	_say("slip_out", _out(0) < 25.0, "at=%.1f,%.1f" % [ow.hero_pos.x, ow.hero_pos.z])


func _carriers() -> void:
	for k: int in [5, 11]:
		_home()
		_stand_on(k)
		var n: int = ow.mover.dunk_count
		var from := _flat(ow.hero_pos)
		var far := 0.0
		for i in 480:
			_tick()
			far = maxf(far, _flat(ow.hero_pos).distance_to(from))
		_say("carries_" + str(st.stones[k].kind), far > 0.6 and ow.mover.dunk_count == n and st._under() == k, "far=%.2f" % far)
	_home()
	var s: Dictionary = st.stones[9]
	_stand_on(9)
	var from := _flat(ow.hero_pos)
	_idle(3.4)
	var far := _flat(ow.hero_pos).distance_to(from)
	var there: bool = st._under() == 9
	var t := _until_wet(5.0)
	_say("turtle", there and far > 6.5 and t > 0.0 and int(s.get("trips", 0)) >= 3, "ride=%.1f dived_after=%.1f" % [far, t + 3.4])
	_idle(5.0)
	_say("turtle_back", s.state == "wait" and Vector2(s.x, s.z).distance_to(s.at) < 0.1 and s.sunk < 0.05, "state=%s" % s.state)


## A bath after the second flag: back on the bank by that flag, on from it, and the bell still counts.
func _wet_run() -> void:
	Run.data.erase("stones")
	_sign()
	var gold := int(Run.data.gold)
	var a := _cross(0, 6, QUICK)
	var t := _until_wet(4.0)
	var far := _out(4)
	_say("dunk_to_mark", a == -1 and t > 0.0 and far < 9.0 and st.running and st.wet == 1, "from_flag=%.1f missed=%d" % [far, a])
	var b := _cross(4, st.stones.size() - 1, QUICK)
	var d: Dictionary = st.save()
	_say("wet_finish", b == -1 and "finish" in d.paid and "dry" not in d.paid and _heard("one bath"), "time=%.1f gold=+%d missed=%d" % [d.best, int(Run.data.gold) - gold, b])


func _cheats() -> void:
	# Never signed on.
	Run.data.erase("stones")
	_home()
	var gold := int(Run.data.gold)
	_stand_on(15)
	_hop(16, 0.1)
	_tick()
	_say("unsigned", int(Run.data.gold) == gold and float(st.save().best) == 0.0 and _heard("never signed on"))
	# The middle missed out.
	_sign()
	_cross(0, 1, QUICK)
	_stand_on(14)
	_cross(15, 16, QUICK)
	_tick()
	_say("missed_out", st.running and st.reach == 1 and int(Run.data.gold) == gold and _heard("missed some"), "reach=%d" % st.reach)
	# On from the bank past the flag.
	_sign()
	_cross(0, 1, QUICK)
	bots._ar_put(st._ashore_by(st.stones[0]))
	_tick()
	_stand_on(2)
	_tick()
	_say("from_the_bank", st.ashore and st.reach == 0 and _heard("From the flag"), "reach=%d" % st.reach)
	# Walked off.
	bots._ar_put(Vector3(Land.river_x(-146.0) - 50.0, 0, -146.0))
	_tick()
	_say("walked_off", not st.signed and not ow.get_meta("racing", false) and _heard("Gone home"))


func _lines() -> void:
	_home()
	var heard: Array = []
	var twice := false
	for i in 26:
		st._dunked()
		twice = twice or not heard.is_empty() and heard[-1] == st.last_line
		heard.append(st.last_line)
	var all := {}
	for w in heard:
		all[w] = true
	_say("lines", all.size() == st.WET_LINES.size() and all.size() >= 8 and not twice, "different=%d" % all.size())
	Run.captions.clear()


## Far off there is nothing of it: no nodes, no solids.
func _gone() -> void:
	bots._ar_put(Vector3(-60, 0, 0))
	ow.play.frame(DT)
	var t0 := Time.get_ticks_usec()
	for i in 1000:
		st.solids_near(62.0, -146.0)
	var each := (Time.get_ticks_usec() - t0) / 1000.0
	var none: bool = st._root == null and st.solids_near(-60.0, 0.0).is_empty() and st.ents.is_empty()
	bots._ar_put(Vector3(Land.river_x(-146.0) - 7.0, 0, -146.0))
	t0 = Time.get_ticks_usec()
	st.frame(DT)
	_say("taken_down", none and st._root != null, "solids_near=%.1fus put_up=%.1fms" % [each, (Time.get_ticks_usec() - t0) / 1000.0])
	await bots._ar_frame()


## `--play-shot=N`, or several with commas between: each is held SHOT_FOR seconds, round and round.
const SHOT_FOR := 9.0


func _shots(which: PackedStringArray) -> void:
	for i in 30:
		await bots._ar_frame()
	while true:
		for n in which:
			await _shot(int(n), SHOT_FOR if which.size() > 1 else INF)


func _shot(n: int, long: float) -> void:
	var v: Array = SHOTS[n]
	bots._ar_put(Vector3(Land.river_x(-146.0) - 7.0, 0, -146.0))
	ow.play.frame(DT)
	var k: int = v[3]
	var s: Dictionary = st.stones[maxi(int(v[2]), 0)]
	if v[2] >= 0:
		var near: Vector3 = Vector3(s.x - 8.0, 0, s.z)
		bots._ar_put(near)
		await bots._ar_ready(near)
	else:
		var e: Vector3 = st._chair + Vector3(-0.5, 0, 2.5)
		bots._ar_put(e, atan2(e.x - st._chair.x, e.z - st._chair.z))
	print("PLAY shot %d" % n)
	Run.captions.clear()
	var end := Time.get_ticks_msec() + long * 1000.0
	while Time.get_ticks_msec() < end:
		ow.sky._day = 0.25
		if k >= 0:
			var on: Dictionary = st.stones[k]
			on.sunk = 0.0
			if on.kind == "turtle":
				on.state = "wait"
				on.way = 2.0
				Run.captions.clear()
			_stand_on(k)
			ow.hero.position = ow.hero_pos
			ow.hero.rotation.y = ow.hero_yaw
		var at: Vector3 = st._chair if v[2] < 0 else Vector3(s.x, Land.WATER_Y, s.z)
		ow.mover._cam_done = true
		ow.cam.position = at + v[0]
		ow.cam.look_at(at + v[1])
		ow.cam.fov = 60.0
		await bots._ar_frame()

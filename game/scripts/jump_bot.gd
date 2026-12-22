extends RefCounted
## ---- Jump test (tools/check.js scenario `jump`): `--autoplay=gather --jump-test`. The land keeps
## all its obstacles; the game's own movement (_move_hero) is stepped by hand like the agility-real
## test (overworld_bot.gd), so every number is game time. Prints "JUMP <name> k=v" per case and
## "JUMP done" at the end ("JUMP fail ..." if a case cannot be set up).

var bots
var ow


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, kv: String) -> void:
	print("JUMP %s %s" % [name, kv])


## Free ground (no obstacle, water, road or tower) for `length` units from o along d, 2.5 u wide.
func _clear(o: Vector3, d: Vector3, length: float) -> bool:
	var q := 0.0
	while q <= length:
		var p := o + d * q
		if not (bots._ar_free_disc(p, 2.5) and bots._ag_ok(p)):
			return false
		q += 2.0
	return true


## The land streams in around the hero, so a lane is first checked on the map alone (water, road,
## tower), then the hero is put at its middle to build the land there and the obstacles are checked.
func _lane(length: float) -> Dictionary:
	var origins: Array = []
	for x in range(-120, 121, 10):
		for z in range(-60, 120, 10):
			origins.append(Vector3(x, 0, z))
	origins.sort_custom(func(a, b): return a.distance_to(Land.START) < b.distance_to(Land.START))
	var tries := 0
	for o in origins:
		for k in 8:
			var dir := Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0))
			if not _map_ok(o, dir, length):
				continue
			if _clear(o, dir, length):
				return {"o": o, "d": dir}
			tries += 1
			if tries > 60:
				return {}
			var mid: Vector3 = o + dir * (length * 0.5)
			bots._ar_put(mid)
			await bots._ar_ready(mid)
			if _clear(o, dir, length):
				return {"o": o, "d": dir}
	return {}


## A run-up on foot: no water, road or tower, and nothing within a body's width, for `length` units.
func _path(o: Vector3, d: Vector3, length: float, built := true) -> bool:
	var q := 0.0
	while q <= length:
		var p := o + d * q
		if not bots._ag_ok(p) or built and not bots._ar_free_disc(p, 0.8):
			return false
		q += 1.0
	return true


func _map_ok(o: Vector3, d: Vector3, length: float) -> bool:
	var q := 0.0
	var h0 := Land.walk_height(o.x, o.z)
	while q <= length:
		var p := o + d * q
		if not bots._ag_ok(p) or absf(Land.walk_height(p.x, p.z) - h0) > 0.35:
			return false  # level ground: the peak is measured above the ground (the lanes in town were flat; outside it is not)
		q += 2.0
	return true


## Run with the stick held forward for `secs`, jump, and hold on until landed. Returns what happened.
## dbl: jump again at the top of the first jump (the double jump), and try a third time just after.
func _run_jump(o: Vector3, d: Vector3, secs: float, fps: int, jump_at := -1.0, watch := Vector3.INF, dbl := false) -> Dictionary:
	var m = ow.mover
	bots._ar_put(o, atan2(-d.x, -d.z))
	await bots._ar_ready(o)
	var stick := Vector2(0, -1) if secs > 0.0 or jump_at >= 0.0 else Vector2.ZERO
	var dt := 1.0 / float(fps)
	bots._ar_step(dt, Vector2.ZERO, true)  # the first step after a put resets the motion (a moved hero)
	var t := 0.0
	# Run up: for `secs`, or until `jump_at` units along d.
	while t < 20.0:
		var s: float = (ow.hero_pos - o).dot(d)
		if jump_at >= 0.0 and s >= jump_at:
			break
		if jump_at < 0.0 and t >= secs - 1e-6:
			break
		bots._ar_step(dt, stick, true)
		t += dt
		if int(t / dt) % 60 == 0:
			await bots._ar_frame()
	var spd: float = m.speed()
	var sprint: bool = m.sprinting()
	var p0: Vector3 = ow.hero_pos
	var ok: bool = m.try_jump()
	var air := 0.0
	var max_lift := 0.0
	var over := -1.0  # feet height above the ground when closest (in plan) to `watch`
	var best := INF
	var blocked_in_air := false
	var in_water := false
	var n := 0
	var first_peak := -1.0
	var ok2 := false
	var ok3 := true
	while ok and m.airborne() and air < 8.0:
		if dbl and first_peak < 0.0 and m._vy <= 0.0:
			first_peak = m.lift()
			ok2 = m.try_jump()
			ok3 = m.try_jump()
		bots._ar_step(dt, stick, true)
		air += dt
		n += 1
		max_lift = maxf(max_lift, m.lift())
		if watch != Vector3.INF:
			var g := Vector2(ow.hero_pos.x - watch.x, ow.hero_pos.z - watch.z).length()
			if g < best:
				best = g
				over = m.lift() if m.airborne() else 0.0
		if Land.is_water(ow.hero_pos.x, ow.hero_pos.z) or not Land.in_bounds(ow.hero_pos.x, ow.hero_pos.z):
			in_water = true
		if m.airborne() and m.lift() < m.JUMP_CLEAR and ow.terrain._blocked(ow.hero_pos):
			blocked_in_air = true
		if ow.duel != null:
			break
		if n % 60 == 0:
			await bots._ar_frame()
	return {"ok": ok, "spd": spd, "sprint": sprint, "air": air, "peak": m.jump_peak, "lift": max_lift, "dist": Vector2(ow.hero_pos.x - p0.x, ow.hero_pos.z - p0.z).length(),
		"landed": not m.airborne(), "blocked": ow.terrain._blocked(ow.hero_pos), "y_ok": absf(ow.hero_pos.y - Land.walk_height(ow.hero_pos.x, ow.hero_pos.z)) < 0.05,
		"over": over, "best": best, "water": in_water, "blocked_in_air": blocked_in_air, "s": (ow.hero_pos - o).dot(d),
		"first_peak": first_peak, "ok2": ok2, "ok3": ok3}


func run() -> void:
	Engine.time_scale = 1.0
	for sk in Craft.COMBAT:
		Run.data.skills[sk] = Craft.xp_for(45)
	await bots._ar_ready(ow.hero_pos)
	await bots._ar_frame()
	var lane: Dictionary = await _lane(60.0)
	if lane.is_empty():
		print("JUMP fail no free lane")
		ow.get_tree().quit()
		return
	var o: Vector3 = lane.o
	var d: Vector3 = lane.d
	if "--jump-shot" in OS.get_cmdline_user_args():
		await _shot()
		return
	_say("lane", "x=%.0f z=%.0f dir=%.2f,%.2f" % [o.x, o.z, d.x, d.z])
	var m = ow.mover
	# 1. Standing, running and sprinting jumps on open ground, at 60 and 20 fps.
	for fps in [60, 20]:
		for kind in ["stand", "run", "sprint"]:
			var secs: float = {"stand": 0.0, "run": 0.7, "sprint": 2.6}[kind]
			var r: Dictionary = await _run_jump(o, d, secs, fps)
			_say(kind, "fps=%d ok=%s speed=%.2f sprinting=%s peak=%.2f air=%.2f dist=%.2f landed=%s blocked=%s y_ok=%s" % [
				fps, r.ok, r.spd, r.sprint, r.peak, r.air, r.dist, r.landed, r.blocked, r.y_ok])
	# 1b. The double jump: a second jump at the top of the first rises the same height again (peak about twice the
	# first); a third does not start.
	for fps in [60, 20]:
		for kind in ["stand", "run", "sprint"]:
			var secs2: float = {"stand": 0.0, "run": 0.7, "sprint": 2.6}[kind]
			var rd: Dictionary = await _run_jump(o, d, secs2, fps, -1.0, Vector3.INF, true)
			_say("double", "kind=%s fps=%d ok=%s first=%.2f ok2=%s ok3=%s peak=%.2f landed=%s blocked=%s y_ok=%s" % [
				kind, fps, rd.ok, rd.first_peak, rd.ok2, rd.ok3, rd.peak, rd.landed, rd.blocked, rd.y_ok])
	# 2. Over a real tree after a full run-up; and the same run without a jump stops at it.
	var tree: Dictionary = await _find_tree()
	if tree.is_empty():
		_say("tree", "missing=true")
	else:
		var to: Vector3 = tree.start
		var td: Vector3 = tree.d
		var at: Vector3 = tree.at
		var dist_to: float = (at - to).dot(td)
		var r2: Dictionary = await _run_jump(to, td, 0.0, 60, dist_to - 10.0, at)
		_say("tree", "r=%.2f ok=%s speed=%.2f peak=%.2f over=%.2f closest=%.2f past=%.2f landed=%s blocked=%s blocked_in_air=%s" % [
			tree.r, r2.ok, r2.spd, r2.peak, r2.over, r2.best, r2.s - dist_to, r2.landed, r2.blocked, r2.blocked_in_air])
		# Without the jump: the trunk still stops the hero.
		bots._ar_put(to, atan2(-td.x, -td.z))
		await bots._ar_ready(to)
		var t3 := 0.0
		while t3 < 6.0 and (ow.hero_pos - to).dot(td) < dist_to + 5.0:
			bots._ar_step(1.0 / 60.0, Vector2(0, -1), true)
			t3 += 1.0 / 60.0
		_say("tree_ground", "stopped_short=%s s=%.2f tree_at=%.2f" % [(ow.hero_pos - to).dot(td) < dist_to, (ow.hero_pos - to).dot(td), dist_to])
	# 3. A sprint jump at the lake (too wide to clear): into the water, then back on the shore.
	var sh: Dictionary = await _find_shore()
	if not sh.is_empty():
		var r3: Dictionary = await _run_jump(sh.o, sh.d, 0.0, 60, 31.0)
		_say("water", "ok=%s peak=%.2f in_water=%s landed=%s blocked=%s past_shore=%.2f dunks=%d" % [r3.ok, r3.peak, r3.water, r3.landed, r3.blocked, r3.s - 34.0, m.dunk_count])
	else:
		_say("water", "missing=true")
	await _river()
	await _roof()
	await _chase()
	# 4. Over a foe: no duel while high, and none after landing out of reach.
	bots._ar_put(o + d * 30.0)
	await bots._ar_ready(ow.hero_pos)
	var keep: String = ow._bot
	ow._bot = "jumptest"  # the gather bot is never attacked; this name is
	ow.duels.last_fight_t = -99.0
	var foe: Dictionary = bots._ar_foe(o + d * 34.0)
	# The lane can lie outside the town now (its wall and the canal take the old spot): set the land's own foes aside.
	# (ow.ents is rebuilt from the chunks as they load, so the foes are moved, not removed, and put back after.)
	var wild: Array = []
	for ck in ow._chunks:
		for e in ow._chunks[ck].ents:
			if e.get("type", "") == "foe":
				wild.append([e, e.pos, e.home])
				e.pos = Vector3(0, 0, 5000)
				e.home = e.pos
	ow.ents.append(foe)
	var r4: Dictionary = await _run_jump(o, d, 0.0, 60, 25.0, o + d * 34.0)
	var duel := ow.duel != null
	ow.ents.erase(foe)
	for w in wild:
		w[0].pos = w[1]
		w[0].home = w[2]
	if is_instance_valid(foe.node):
		(foe.node as Node).queue_free()
	ow._bot = keep
	_say("foe", "ok=%s over=%.2f closest=%.2f duel=%s landed=%s" % [r4.ok, r4.over, r4.best, duel, r4.landed])
	if duel:
		print("JUMP fail a duel started over the foe")
		ow.get_tree().quit()
		return
	# 5. No jump during a dash, one double jump in the air and no third; no dash in the air; the figure takes its air pose.
	bots._ar_put(o, atan2(-d.x, -d.z))
	bots._ar_step(1.0 / 60.0, Vector2.ZERO)
	var dash_ok: bool = m.try_dash()
	var jump_in_dash: bool = m.try_jump()
	bots._ar_put(o, atan2(-d.x, -d.z))
	bots._ar_step(1.0 / 60.0, Vector2.ZERO)
	m.try_jump()
	bots._ar_step(1.0 / 60.0, Vector2.ZERO)
	_say("anim", "action_in_air=%s" % (String(ow.hero.get("_action")) if "_action" in ow.hero else "none"))
	var double_in_air: bool = m.try_jump()
	_say("rules", "dash=%s jump_in_dash=%s double_in_air=%s jump_in_air=%s dash_in_air=%s prompt_in_air=%s" % [dash_ok, jump_in_dash, double_in_air, m.try_jump(), m.try_dash(), ow.prompt()])
	bots._ar_put(o, atan2(-d.x, -d.z))
	print("JUMP done")
	ow.get_tree().quit()


## A sprint jump across the river: from one bank to the other, dry.
func _river() -> void:
	var m = ow.mover
	for z in range(-110, -10, 3):
		var bank := Land.river_x(z) - 9.0
		var o := Vector3(bank - 32.0, 0, z)
		if not _path(o, Vector3.RIGHT, 28.0, false):
			continue
		bots._ar_put(o + Vector3(20, 0, 0))
		await bots._ar_ready(ow.hero_pos)
		if not _path(o, Vector3.RIGHT, 28.0):
			continue
		var c0: int = m.dunk_count
		var r: Dictionary = await _run_jump(o, Vector3.RIGHT, 0.0, 60, 30.0)
		_say("river", "ok=%s over_water=%s across=%s dunks=%d landed=%s blocked=%s" % [r.ok, r.water, ow.hero_pos.x > Land.river_x(ow.hero_pos.z) + 4.0,
			m.dunk_count - c0, r.landed, r.blocked])
		return
	_say("river", "missing=true")


## A detached house: a running double jump lands on its roof, the hero stays up there, and walking off is a fall to free ground.
func _roof() -> void:
	var m = ow.mover
	bots._ar_put(Land.START)
	await bots._ar_ready(Land.START)
	for e in bots._ar_obstacles(Land.START, 60.0):
		if absf(float(e.o.z) - 4.4) > 0.01:
			continue
		var s: Array = e.s
		for side in [-1.0, 1.0]:
			var d: Vector3 = Vector3(s[3], 0, s[2]) * side  # over the eaves: along the house's depth
			var o: Vector3 = Vector3(s[0], 0, s[1]) - d * 11.0
			if not (_path(o, d, 6.0) and ow.mover.is_free(Vector3(s[0], 0, s[1]) + d * 5.5)):
				continue
			await bots._ar_ready(o)
			bots._ar_put(o, atan2(-d.x, -d.z))
			var f := Vector2(0, -1)
			bots._ar_step(1.0 / 60.0, Vector2.ZERO)
			while (ow.hero_pos - o).dot(d) < 5.0:
				bots._ar_step(1.0 / 60.0, f)
			var ok: bool = m.try_jump()
			while m.airborne():
				if m._vy <= 0.0:
					m.try_jump()
				bots._ar_step(1.0 / 60.0, f if (ow.hero_pos - o).dot(d) < 10.0 else Vector2.ZERO)
			var up: float = m.lift()
			var on: bool = m.on_top()
			await bots._ar_run(0.6, 60, Vector2.ZERO)
			var stays: bool = m.on_top() and absf(ow.hero_pos.y - m._feet) < 0.1
			var t: float = await bots._ar_run(4.0, 60, f * 0.6, func(): return not m.on_top() and not m.airborne())
			_say("roof", "jumped=%s on=%s up=%.2f stays=%s off=%s blocked=%s t=%.2f" % [ok, on, up, stays, not m.on_top() and m.lift() == 0.0, ow.terrain._blocked(ow.hero_pos), t])
			return
	_say("roof", "missing=true")


## A foe on the far side of a house: it comes round it, never through it, and reaches a hero who stands still.
func _chase() -> void:
	var keep: String = ow._bot
	ow._bot = "jumptest"
	for e in bots._ar_obstacles(Land.START, 60.0):
		if absf(float(e.o.z) - 4.4) > 0.01:
			continue
		var at := Vector3(e.o.x, 0, e.o.y)
		for k in 8:
			var d := Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0)) * 5.4
			if not (bots._ar_free_disc(at + d, 0.6) and bots._ar_free_disc(at - d, 0.6)):
				continue
			await bots._ar_ready(at)
			bots._ar_put(at + d)
			var foe: Dictionary = bots._ar_foe(at - d)
			foe.home = foe.pos
			ow.ents.append(foe)
			var through := 0
			var gone := 0.0
			var t := 0.0
			var last: Vector3 = foe.pos
			while t < 8.0 and ow.duel == null and Vector2(foe.pos.x - ow.hero_pos.x, foe.pos.z - ow.hero_pos.z).length() > 2.6:
				bots._ar_step(1.0 / 60.0, Vector2.ZERO, true)
				t += 1.0 / 60.0
				gone += Vector2(foe.pos.x - last.x, foe.pos.z - last.z).length()
				last = foe.pos
				if ow.terrain._blocked(foe.pos):
					through += 1
			_say("chase", "through=%d gap=%.2f went=%.1f t=%.2f duel=%s" % [through, Vector2(foe.pos.x - ow.hero_pos.x, foe.pos.z - ow.hero_pos.z).length(), gone, t, ow.duel != null])
			ow.ents.erase(foe)
			(foe.node as Node).queue_free()
			ow._bot = keep
			return
	ow._bot = keep
	_say("chase", "missing=true")


## A tree (a low obstacle about 0.4 to 0.75 u across) with 36 u of clear run-up before it and
## clear ground 4 to 22 u past it, nearest the start.
func _find_tree() -> Dictionary:
	var found: Array = bots._ar_obstacles(Land.START, 150.0)
	found.sort_custom(func(a, b): return Vector2(a.o.x, a.o.y).distance_to(Vector2(Land.START.x, Land.START.z)) < Vector2(b.o.x, b.o.y).distance_to(Vector2(Land.START.x, Land.START.z)))
	var tries := 0
	for e in found:
		var ob: Vector3 = e.o
		if ob.z < 0.4 or ob.z > 0.75:
			continue
		var at := Vector3(ob.x, 0, ob.y)
		var any_lane := false  # on the map alone first (water, roads, the town wall), so a load is spent only on a likely tree
		for k in 8:
			var d0 := Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0))
			if _map_ok(at - d0 * 40.0, d0, 36.0) and _map_ok(at + d0 * 4.0, d0, 18.0):
				any_lane = true
				break
		if not any_lane:
			continue
		tries += 1
		if tries > 40:
			break
		bots._ar_put(at - Vector3(0, 0, 0))
		await bots._ar_ready(at)
		for k in 8:
			var dir := Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0))
			var start := at - dir * 40.0
			if _clear(start, dir, 36.0) and _clear(at + dir * 4.0, dir, 18.0):
				return {"at": at, "d": dir, "start": start, "r": ob.z}
	return {}


## A straight 32 u run-up on clear land that meets water (a river or the lake) 32 to 36 u out.
func _find_shore() -> Dictionary:
	var tries := 0
	for x in range(60, 201, 6):
		for z in range(60, 181, 6):
			var o := Vector3(x, 0, z)
			for k in 8:
				var dir := Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0))
				var w := o + dir * 34.0
				if not (Land.in_bounds(w.x, w.z) and Land.is_water(w.x, w.z)) or Land.is_water(o.x + dir.x * 31.0, o.z + dir.z * 31.0):
					continue
				if not Land.is_water(o.x + dir.x * 48.0, o.z + dir.z * 48.0) or not Land.is_water(o.x + dir.x * 54.0, o.z + dir.z * 54.0) or not _path(o, dir, 30.0, false):
					continue
				# Judged only once the land there is built: what is already built depends on where earlier steps left
				# the hero, which made the search change from run to run.
				tries += 1
				if tries > 30:
					return {}
				var mid := o + dir * 16.0
				bots._ar_put(mid)
				await bots._ar_ready(mid)
				if _path(o, dir, 30.0):
					return {"o": o, "d": dir}
	return {}


## Debug (`--jump-shot`, with `check.js --probe ... --shots=DIR`): a sprint jump over a tree played
## in step with the frames, frozen over the tree with the camera to the side, for a picture.
func _shot() -> void:
	var tree: Dictionary = await _find_tree()
	if tree.is_empty():
		print("JUMP fail no tree")
		return
	var to: Vector3 = tree.start
	var td: Vector3 = tree.d
	var at: Vector3 = tree.at
	var m = ow.mover
	bots._ar_put(to, atan2(-td.x, -td.z))
	await bots._ar_ready(to)
	var dt := 1.0 / 60.0
	bots._ar_step(dt, Vector2.ZERO)
	while (ow.hero_pos - to).dot(td) < (at - to).dot(td) - 10.0:
		bots._ar_step(dt, Vector2(0, -1))
		await bots._ar_frame()
	m.try_jump()
	while m.airborne() and (ow.hero_pos - to).dot(td) < (at - to).dot(td) - 0.5:
		bots._ar_step(dt, Vector2(0, -1))
		await bots._ar_frame()
	print("JUMP shot lift=%.2f" % m.lift())
	var side := td.cross(Vector3.UP).normalized()
	var base := Vector3(at.x, Land.height(at.x, at.z), at.z)
	if "--jump-close" in OS.get_cmdline_user_args():
		base = ow.hero_pos - Vector3(0, 1.0, 0)
	while true:
		ow.sky._day = 0.25
		m._cam_done = true  # this frame's camera is set here
		ow.cam.position = (ow.hero_pos + base) * 0.5 + side * (6.0 if "--jump-close" in OS.get_cmdline_user_args() else 22.0) - td * 6.0 + Vector3(0, 1.0, 0)
		ow.cam.look_at((ow.hero_pos + base) * 0.5)
		ow.cam.fov = 60.0
		await bots._ar_frame()

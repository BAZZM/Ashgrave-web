extends "res://scripts/jump_bot.gd"
## ---- Can a player get about here (debug; `node tools/check.js --probe "--autoplay=gather --region-test=x0,z0,x1,z1"`):
## walks the ground of a rectangle of the land on a grid of one unit, with the land's own test for what stops a body, and
## prints "REGION pocket ..." for each patch that cannot be walked to from the biggest one. A patch is a TRAP when no
## double jump gets out of it either (check it with `=x,z`, _way_out); the rest are courts one hops into. Then "REGION done".

const HOP := 3.4  # what a double jump clears with a step or two of room (3.1, the town wall, was climbed from its two nooks)


func run() -> void:
	var a := PackedFloat64Array()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--region-test="):
			a = arg.trim_prefix("--region-test=").split_floats(",")
	Engine.time_scale = 1.0
	if a.size() == 2:
		await _way_out(Vector3(a[0], 0, a[1]))
		return
	if a.size() == 5:
		await _monkey(a)
		return
	var from := Vector2i(int(a[0]), int(a[1]))
	var size := Vector2i(int(a[2]) - from.x, int(a[3]) - from.y)
	var free := PackedByteArray()  # 0 stopped, 1 free, 2 water
	free.resize(size.x * size.y)
	var up := PackedFloat32Array()  # the height a body there stands at, on the ground or on what is under it
	up.resize(size.x * size.y)
	const STEP := 32
	for bx in range(0, size.x, STEP):
		for bz in range(0, size.y, STEP):
			var mid := Vector3(from.x + bx + STEP * 0.5, 0, from.y + bz + STEP * 0.5)
			bots._ar_put(mid)
			await bots._ar_ready(mid)
			ow.terrain._update_chunks(true)
			for x in range(bx, mini(bx + STEP, size.x)):
				for z in range(bz, mini(bz + STEP, size.y)):
					var p := Vector3(from.x + x, 0, from.y + z)
					var i := z * size.x + x
					var wet: bool = Land.is_water(p.x, p.z)
					free[i] = 2 if wet else 0 if ow.terrain._blocked(p) else 1
					up[i] = maxf(ow.walk_y(p.x, p.z), ow.terrain.top_under(p.x, p.z, 99.0))
	var seen := PackedInt32Array()
	seen.resize(free.size())
	var sizes := [0]
	var firsts := [0]
	for s in free.size():
		if free[s] != 1 or seen[s] != 0:
			continue
		var id := sizes.size()
		var todo := PackedInt32Array([s])
		seen[s] = id
		var n := 0
		while not todo.is_empty():
			var c := todo[-1]
			todo.resize(todo.size() - 1)
			n += 1
			for o in _beside(c, size):
				if free[o] == 1 and seen[o] == 0:
					seen[o] = id
					todo.append(o)
		sizes.append(n)
		firsts.append(s)
	var main := sizes.find(sizes.max())
	var traps := 0
	for id in range(1, sizes.size()):
		if id == main:
			continue
		var out := false
		var edge := false
		for c in seen.size():
			if seen[c] != id:
				continue
			var x := c % size.x
			var z := c / size.x
			edge = edge or x == 0 or z == 0 or x == size.x - 1 or z == size.y - 1
			for o in _beside(c, size):
				out = out or (free[o] == 0 and up[o] - up[c] <= HOP) or free[o] == 2
		var f: int = firsts[id]
		if not out and not edge:
			traps += 1
		if sizes[id] > 2 or not out:
			print("REGION pocket size=%d at=%d,%d %s" % [sizes[id], from.x + f % size.x, from.y + f / size.x, "edge" if edge else "hop" if out else "TRAP"])
	print("REGION done free=%d stopped=%d water=%d pockets=%d traps=%d" % [sizes[main], free.count(0), free.count(2), sizes.size() - 2, traps])
	ow.get_tree().quit()


## `--region-test=x,z`: from one spot, tries every way out: a step up in each of 16 directions, then a double jump in each
## from where that came to rest. Prints "REGION out ok=true" as soon as the hero stands 6 units off.
func _way_out(at: Vector3) -> void:
	bots._ar_put(at)
	await bots._ar_ready(at)
	for i in 16:
		for k in 16:
			bots._ar_put(at)
			_leap(i * TAU / 16.0)
			_leap(k * TAU / 16.0)
			for n in 60:
				bots._ar_step(1.0 / 60.0, Vector2(0, -1))
			if Vector2(ow.hero_pos.x - at.x, ow.hero_pos.z - at.z).length() > 6.0:
				print("REGION out ok=true from=%.1f,%.1f to=%.1f,%.1f" % [at.x, at.z, ow.hero_pos.x, ow.hero_pos.z])
				ow.get_tree().quit()
				return
		await bots._ar_frame()
	print("REGION out ok=false from=%.1f,%.1f" % [at.x, at.z])
	ow.get_tree().quit()


## `--region-test=x0,z0,x1,z1,n`: n times, drops the hero on a random spot there (often a roof or a rock) and runs and
## jumps about at random for 15 seconds of game time. Prints "REGION stuck" for a spot they never got 4 units away from,
## and "REGION inside" where they came to rest within something solid; then "REGION monkey done". Also lists the things
## to use there (people, chests, ore) that stand where nobody can walk up to them.
func _monkey(a: PackedFloat64Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a[0] * 7 + a[1])
	var stuck := 0
	var inside := 0
	var tops := 0
	for i in int(a[4]):
		var at := Vector3(rng.randf_range(a[0], a[2]), 0, rng.randf_range(a[1], a[3]))
		bots._ar_put(at)
		if i % 4 == 0 or not ow.mover.chunks_ready(at):
			await bots._ar_ready(at)
		var m = ow.mover
		var top: float = ow.terrain.top_under(at.x, at.z, 99.0)
		if top > ow.walk_y(at.x, at.z):
			m._on = true
			m._feet = top
			ow.hero_pos.y = top
			tops += 1
		elif ow.terrain._blocked(at):
			continue
		var far := 0.0
		var stick := Vector2.ZERO
		for n in 450:
			if n % 20 == 0:
				stick = Vector2(0, -1)
				ow.cam_yaw = rng.randf() * TAU if n % 60 == 0 else ow.cam_yaw
			if rng.randf() < 0.06:
				m.try_jump()
			bots._ar_step(1.0 / 30.0, stick)
			far = maxf(far, Vector2(ow.hero_pos.x - at.x, ow.hero_pos.z - at.z).length())
			if far > 25.0:
				break
		for n in 90:
			bots._ar_step(1.0 / 30.0, Vector2.ZERO)
		if far < 4.0:
			stuck += 1
			print("REGION stuck at=%.1f,%.1f y=%.1f far=%.1f" % [at.x, at.z, top, far])
		if not m.chunks_ready(ow.hero_pos):
			await bots._ar_ready(ow.hero_pos)
		if m._hit(ow.hero_pos):
			var free := 0
			var end: Vector3 = ow.hero_pos
			for d in 8:
				ow.hero_pos = end
				ow.cam_yaw = d * TAU / 8.0
				for n in 45:
					bots._ar_step(1.0 / 30.0, Vector2(0, -1))
				if Vector2(ow.hero_pos.x - end.x, ow.hero_pos.z - end.z).length() > 2.0:
					free += 1
			ow.hero_pos = end
			print("REGION inside walks out in %d of 8 directions, ground=%.2f top=%.2f" % [free, ow.walk_y(end.x, end.z), ow.terrain.top_under(end.x, end.z, 99.0)])
			inside += 1
			print("REGION inside at=%.1f,%.1f feet=%.1f from=%.1f,%.1f" % [ow.hero_pos.x, ow.hero_pos.z, m._feet, at.x, at.z])
		await bots._ar_frame()
	print("REGION monkey done n=%d from_tops=%d stuck=%d inside=%d nudged=%d dunks=%d" % [int(a[4]), tops, stuck, inside, ow.mover.unstuck_count, ow.mover.dunk_count])
	ow.get_tree().quit()


func _leap(yaw: float) -> void:
	ow.hero_yaw = yaw
	ow.cam_yaw = yaw
	var m = ow.mover
	m.try_jump()
	var t := 0
	while m.airborne() and t < 240:
		if m._vy <= 0.0:
			m.try_jump()
		bots._ar_step(1.0 / 60.0, Vector2(0, -1))
		t += 1


func _beside(c: int, size: Vector2i) -> Array:
	var x := c % size.x
	var z := c / size.x
	var out: Array = []
	if x > 0:
		out.append(c - 1)
	if x < size.x - 1:
		out.append(c + 1)
	if z > 0:
		out.append(c - size.x)
	if z < size.y - 1:
		out.append(c + size.x)
	return out

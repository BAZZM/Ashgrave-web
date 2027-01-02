extends "res://scripts/nab_bot.gd"
## ---- The roads' own things (game/land/borders.gd; docs/ROADS.md), loaded by delf_bot.gd: `--autoplay=gather --delf-test --play=roads`. Walks the
## real hero through every threshold, and holds every arm and every milestone against the roads themselves: where it points, how far it says.
## Prints "PLAY <check> ok=..." and "PLAY done: N". `--roads-pics=DIR[,name...]` saves a picture of each threshold and post instead (with
## land_native.py shot --on="PLAY done"); `--no-borders` prints what else stands by the roads, for tools/road_plan.py.

const PLAN := "res://land/borders.json"

var n := 0
var plan: Dictionary


func _ok(name: String, good: bool, kv := "") -> void:
	n += 1
	print("PLAY %s ok=%s %s" % [name, good, kv])


func run() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	var args := OS.get_cmdline_user_args()
	if "--no-borders" in args:
		await _survey()
		return
	for a in args:
		if a.begins_with("--roads-pics="):
			var l := a.trim_prefix("--roads-pics=").split(",")
			await _pictures(l[0], l.slice(1))
			RenderingServer.render_loop_enabled = true
			print("PLAY done: 0")
			return
	await _drawn()
	for i in plan.gates.size():
		await _through(i)
	_net()
	for i in plan.posts.size():
		await _post(i)
	await _stones()
	await _tall()
	var parts: GDScript = load("res://land/border_parts.gd")
	_ok("smooth", parts.slowest < 60000, "the longest a frame was kept: %.1f ms" % (parts.slowest / 1000.0))
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


# ---------------------------------------------------------------- the thresholds

## What each piece takes to draw and how big it is. They are drawn as the land comes near, so none may take long.
func _drawn() -> void:
	var parts: GDScript = load("res://land/border_parts.gd")
	var borders: GDScript = load("res://land/borders.gd")
	var lines: Array = []
	var worst := 0
	var most := 0
	for key: String in borders.STOPS.keys().map(func(k: String) -> String: return "gt_" + k) + ["milestone"] + plan.far.map(func(f: Array) -> String: return "far_" + f[0]):
		while parts._busy:
			await ow.get_tree().process_frame
		var fresh: bool = not parts._made.has(key)
		var t := Time.get_ticks_usec()
		var m: ArrayMesh = parts.mesh(key, true)
		t = Time.get_ticks_usec() - t
		var tris := 0
		for s in m.get_surface_count():
			tris += m.surface_get_array_index_len(s) / 3
		parts.free_one(key)
		if fresh:
			worst = maxi(worst, t)
		most = maxi(most, tris)
		lines.append("%s %d tris %.1f ms %.1f m" % [key, tris, t / 1000.0, m.get_aabb().end.y])
	_ok("drawn", most < 2600, "; ".join(lines))


func _mine(at: Vector2, reach: float) -> Array:
	var out: Array = []
	for c: Dictionary in ow._chunks.values():
		for k: Node in (c.root as Node).get_children():
			if k.get_script() != null and (k.get_script() as Script).resource_path == "res://land/borders.gd":
				for m: Array in k._mine:
					if Vector2(m[0].x, m[0].y).distance_to(at) < reach:
						out.append(m)
	return out


## What else stands where `stops` do: [] when nothing does.
func _others(stops: Array) -> Array:
	var bad: Array = []
	for c: Dictionary in ow._chunks.values():
		for s: Vector3 in stops:
			for o: Vector3 in c.obstacles:
				if not stops.has(o) and Vector2(o.x - s.x, o.y - s.y).length() < o.z + s.z - 0.05:
					bad.append("disc %.1f,%.1f r%.1f" % [o.x, o.y, o.z])
			for q: Array in c.solids:
				var dx: float = s.x - q[0]
				var dz: float = s.y - q[1]
				var lx: float = absf(dx * q[2] - dz * q[3])
				var lz: float = absf(dx * q[3] + dz * q[2])
				var hit: bool = Vector2(dx, dz).length() < q[4] - 0.3 + s.z if q[5] == 0.0 else lx < q[4] - 0.3 + s.z * 0.7 and lz < q[5] - 0.3 + s.z * 0.7
				if hit and q[7] > Land.height(s.x, s.y) + 0.45 and q[6] < Land.height(s.x, s.y) + 3.0:
					bad.append("solid %.1f,%.1f %.1fx%.1f" % [q[0], q[1], q[4], q[5]])
	return bad


func _through(i: int) -> void:
	var g: Array = plan.gates[i]
	var p := Vector2(g[1], g[2])
	var ahead := -Vector2(sin(deg_to_rad(g[3])), cos(deg_to_rad(g[3])))  # in through it
	var side := Vector2(-ahead.y, ahead.x)
	await _go(p - ahead * 7.0)
	await _wait(3)
	_no_foes()
	var mine := _mine(p, 0.2)
	var why: Array = []
	if mine.size() != 1:
		why.append("stands %d times" % mine.size())
	else:
		why.append_array(_others(mine[0][2]))
		for o: Vector3 in mine[0][2]:
			if Land.is_water(o.x, o.y):
				why.append("in water")
			if Land.road_dist(o.x, o.y) - o.z < 1.9:
				why.append("%.1f m off a road's middle" % (Land.road_dist(o.x, o.y) - o.z))
	if Land.road_dist(p.x, p.y) > 0.3:
		why.append("off the road")
	if Land.biome(p.x, p.y) != ("dale" if g[0] == "salt" else g[0]):
		why.append("in " + Land.biome(p.x, p.y))
	# Three ways through: the middle and near each side. The body itself is BODY wide, so 1.5 off the middle is 1.9 with it.
	for off: float in [0.0, -1.5, 1.5]:
		_put_at(p - ahead * 5.0 + side * off, p)
		var t := 0
		while t < 240 and (Vector2(ow.hero_pos.x, ow.hero_pos.z) - p).dot(ahead) < 4.0:
			bots._ar_step(DT, Vector2(0, -1))
			t += 1
			if t % 20 == 0:
				_no_foes()
		var at := Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if t >= 240 or absf((at - p).dot(side) - off) > 0.5:
			why.append("stopped at %.1f,%.1f on %.1f" % [at.x, at.y, off])
	_ok("gate%02d_%s" % [i, g[0]], why.is_empty(), "; ".join(why))


func _put_at(p: Vector2, _to: Vector2) -> void:
	var g := -1.0
	for q: Array in plan.gates:
		if Vector2(q[1], q[2]).distance_to(_to) < 0.1:
			g = q[3]
	bots._ar_put(Vector3(p.x, 0, p.y), deg_to_rad(g))


# ---------------------------------------------------------------- the arms and the stones, against the roads

var _pts: Array = []
var _way: Array = []


## The ember trail's own net of the roads, which the plan does not use, with the two squares one walks across.
func _net() -> void:
	var guide: GDScript = load("res://scripts/overworld_guide.gd")
	guide._graph()
	_pts = Array(guide._nodes)
	_way = guide._links.duplicate(true)
	for q: Array in [[Vector2(0, 20), Vector2(0, 24)], [Vector2(0, 24), Vector2(8, 30)], [Vector2(8, 30), Vector2(17, 36.6)], [Vector2(292, -114), Vector2(284, -122)], [Vector2(292, -114), Vector2(298, -128)]]:
		var a := _nearest(q[0])
		var b := _nearest(q[1])
		if a != b:
			_way[a].append(b)
			_way[b].append(a)


func _nearest(p: Vector2) -> int:
	var best := 0
	for i in _pts.size():
		if (_pts[i] as Vector2).distance_to(p) < (_pts[best] as Vector2).distance_to(p):
			best = i
	return best


## How far every point of the net is from `to`, and which is next on the way there.
func _field(to: Vector2) -> Array:
	var far: Array = []
	var next: Array = []
	far.resize(_pts.size())
	far.fill(INF)
	next.resize(_pts.size())
	next.fill(-1)
	var from := _nearest(to)
	far[from] = (_pts[from] as Vector2).distance_to(to)
	var open := [from]
	while not open.is_empty():
		var u: int = open.pop_front()
		for v: int in _way[u]:
			var d: float = far[u] + (_pts[u] as Vector2).distance_to(_pts[v])
			if d < far[v] - 0.01:
				far[v] = d
				next[v] = u
				open.append(v)
	return [far, next]


func _post(i: int) -> void:
	var p: Array = plan.posts[i]
	var at := Vector2(p[0], p[1])
	var j := Vector2(p[2], p[3])
	var why: Array = []
	await _go(at + (j - at).normalized() * 1.5)
	await _wait(3)
	_no_foes()
	var mine := _mine(at, 0.1)
	if mine.size() != 1:
		why.append("stands %d times" % mine.size())
	else:
		why.append_array(_others(mine[0][2]))
	if Land.is_water(at.x, at.y) or Land.road_dist(at.x, at.y) < 1.9:
		why.append("in the way")
	if at.distance_to(j) > 8.0:
		why.append("far from its roads")
	bots._ar_step(DT, Vector2.ZERO, true)
	if ow.near.get("id", "") != "finger_%d" % i:
		why.append("E is for " + str(ow.near.get("id", "nothing")))
	else:
		var had: int = Run.captions.size()
		(ow.near.use as Callable).call()
		if Run.captions.size() < had + 2:
			why.append("says nothing")
	for a: Array in p[4]:
		var goal := Vector2(a[4], a[5])
		var f := _field(goal)
		var k := _nearest(j)
		var far: float = f[0][k] + (_pts[k] as Vector2).distance_to(j)
		if absf(far - float(a[1])) > maxf(far * 0.1, 3.0):
			why.append("%s is %.0f, it says %d" % [a[0], far, int(a[1])])
		# Ten metres along the way there.
		var q: Vector2 = _pts[k]
		while f[1][k] >= 0 and q.distance_to(j) < 9.0:
			k = f[1][k]
			q = _pts[k]
		if q.distance_to(j) < 3.0:
			q = goal
		var way := atan2(q.x - j.x, q.y - j.y)
		if absf(rad_to_deg(angle_difference(way, deg_to_rad(a[2])))) > 20.0:
			why.append("%s is at %.0f, it points %.0f" % [a[0], rad_to_deg(way), a[2]])
	_ok("post%02d" % i, why.is_empty(), "; ".join(why))


func _stones() -> void:
	var f := _field(Vector2(0, 20))
	var why: Array = []
	for m: Array in plan.miles:
		var at := Vector2(m[1], m[2])
		await _go(at + Vector2(1.5, 0))
		var k := _nearest(at)
		var far: float = f[0][k]
		if absf(far - float(m[0])) > maxf(far * 0.1, 6.0):
			why.append("%.0f,%.0f is %.0f, it says %d" % [at.x, at.y, far, int(m[0])])
		var mine := _mine(at, 0.1)
		if mine.size() != 1:
			why.append("%.0f,%.0f stands %d times" % [at.x, at.y, mine.size()])
		else:
			why.append_array(_others(mine[0][2]))
		if Land.is_water(at.x, at.y) or Land.road_dist(at.x, at.y) < 2.2:
			why.append("%.0f,%.0f in the way" % [at.x, at.y])
	_ok("milestones", why.is_empty(), "%d; %s" % [plan.miles.size(), "; ".join(why)])


## The tall marks: there once, on free dry ground, and seen from where the roads meet.
func _tall() -> void:
	var why: Array = []
	var marks: Node = ow.get_node_or_null("FarMarks")
	if marks == null or marks.get_child_count() != plan.far.size() or plan.far.size() > 8:
		why.append("not there")
	for f: Array in plan.far:
		var at := Vector2(f[1], f[2])
		await _go(at + Vector2(float(f[4]) + 1.5, 0))
		await _wait(2)
		why.append_array(_others(load("res://land/borders.gd").far_stops(f)))
		if Land.is_water(at.x, at.y) or Land.road_dist(at.x, at.y) < float(f[4]) + 3.0:
			why.append("%s in the way" % f[0])
		var foot: Vector3 = load("res://land/borders.gd").far_stops(f)[0]
		if not ow.terrain._blocked(Vector3(foot.x, 0, foot.y)):
			why.append("%s is walked through" % f[0])
	var tall: Array = []
	if marks != null:
		for m in marks.find_children("*", "MeshInstance3D", true, false):
			tall.append(roundi(((m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()).size.y))
	_ok("far_marks", why.is_empty(), "m high %s; %s" % [str(tall), "; ".join(why)])
	var seen: Array = []
	for p: Array in plan.posts:
		var near_ := 0
		for f: Array in plan.far:
			near_ += int(Vector2(p[2], p[3]).distance_to(Vector2(f[1], f[2])) < 190.0)
		seen.append(near_)
	_ok("seen_from_posts", seen.min() > 0, str(seen))


# ---------------------------------------------------------------- pictures

func _snap(path: String, eye: Vector3, to: Vector3, fov := 62.0) -> void:
	ow.hud.visible = false
	_no_foes()
	var idle := 0
	while idle < 5:  # between two pieces the queue looks empty for a frame
		idle = 0 if load("res://land/border_parts.gd")._busy else idle + 1
		await bots._ar_frame()
	for i in 4:
		RenderingServer.render_loop_enabled = i > 1  # nothing is drawn on the way to a picture: this is a slow screen
		ow.sky._day = _hour()
		ow.mover._cam_done = true
		ow.cam.position = eye
		ow.cam.look_at(to)
		ow.cam.fov = fov
		await bots._ar_frame()
	await RenderingServer.frame_post_draw
	ow.get_viewport().get_texture().get_image().save_jpg(path, 0.9)
	RenderingServer.render_loop_enabled = false


func _hour() -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hour="):
			return float(a.trim_prefix("--hour="))
	return 0.25


func _pictures(dir: String, only: PackedStringArray) -> void:
	RenderingServer.render_loop_enabled = false
	for i in plan.gates.size():
		var g: Array = plan.gates[i]
		var name := "gate%02d_%s" % [i, g[0]]
		if not only.is_empty() and not only.has(g[0]) and not only.has("gate%d" % i):
			continue
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(g[3])), Vector3(g[1], Land.walk_height(g[1], g[2]), g[2]))
		var h := at * Vector3(-1.3, 0, 5.0)
		await _go(Vector2(h.x, h.z), deg_to_rad(g[3]))
		var eye := at * Vector3(1.6, 0, 11.0)
		eye.y = maxf(Land.walk_height(eye.x, eye.z), at.origin.y) + 2.2
		await _snap(dir + "/" + name + ".jpg", eye, at * Vector3(0, 3.2, 0))
	for i in plan.posts.size():
		if not only.is_empty() and not only.has("posts") and not only.has("post%d" % i):
			continue
		var p: Array = plan.posts[i]
		var at := Vector3(p[0], Land.walk_height(p[0], p[1]), p[1])
		var away := (Vector2(p[2], p[3]) - Vector2(p[0], p[1])).normalized()
		await _go(Vector2(p[0], p[1]) + away.rotated(0.35) * 3.4, atan2(away.x, away.y))
		await _snap(dir + "/post%02d.jpg" % i, at + Vector3(away.x, 0, away.y) * 6.5 + Vector3.UP * 2.7, at + Vector3.UP * 2.3)


	# From where the roads meet to each tall mark it is near enough to see; and each from close by.
	for f: Array in plan.far:
		var at := Vector2(f[1], f[2])
		if only.is_empty() or only.has("far") or only.has(f[0]):
			await _go(at + Vector2(12, 42), 0.0)
			var foot := Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
			await _snap(dir + "/far_%s.jpg" % f[0], foot + Vector3(16, 3.0, 50), foot + Vector3(0, 17, 0), 62.0)
	if only.has("views"):
		for i in plan.posts.size():
			var p: Array = plan.posts[i]
			var j := Vector2(p[2], p[3])
			for f: Array in plan.far:
				var to := Vector2(f[1], f[2])
				if j.distance_to(to) > 60.0 and j.distance_to(to) < 200.0:
					var d := (to - j).normalized()
					await _go(j, atan2(-d.x, -d.y))
					var eye := j - d * 4.5
					await _snap(dir + "/view%02d_%s_%d.jpg" % [i, f[0], j.distance_to(to)], Vector3(eye.x, Land.walk_height(eye.x, eye.y) + 2.6, eye.y), Vector3(to.x, Land.walk_height(j.x, j.y) + 12.0, to.y))


# ---------------------------------------------------------------- what else stands there

func _survey() -> void:
	for road: Array in Land.ROADS:
		for i in road.size():
			if i > 0:
				var k := int((road[i - 1] as Vector2).distance_to(road[i]) / 70.0)
				for j in range(1, k + 1):
					await _go((road[i - 1] as Vector2).lerp(road[i], j / float(k + 1)))
					_list()
			await _go(road[i])
			_list()
	print("PLAY done: 0")
	ow.get_tree().quit()


func _list() -> void:
	for k: Vector2i in ow._chunks:
		var c: Dictionary = ow._chunks[k]
		if c.has("listed"):
			continue
		c["listed"] = true
		var grown := {}
		for m: Node in (c.root as Node).get_children():
			if m is MultiMeshInstance3D:
				for i in m.multimesh.instance_count:
					var o: Vector3 = m.multimesh.get_instance_transform(i).origin
					grown[Vector2(o.x, o.z).snappedf(0.05)] = true
		for e: Dictionary in c.ents:
			if e.type in ["node", "foe", "beast", "chest"]:
				grown[Vector2(e.pos.x, e.pos.z).snappedf(0.05)] = true
			elif Land.road_dist(e.pos.x, e.pos.z) < 9.0:
				print("OBS ent %.2f %.2f 0.5 0.5 0 %s" % [e.pos.x, e.pos.z, e.id])
		for o: Vector3 in c.obstacles:
			if not grown.has(Vector2(o.x, o.y).snappedf(0.05)) and Land.road_dist(o.x, o.y) < 9.0:
				print("OBS disc %.2f %.2f %.2f 0 0 -" % [o.x, o.y, o.z])
		for s: Array in c.solids:
			if s[5] != 0.0 and Land.road_dist(s[0], s[1]) < 9.0 + s[9]:
				print("OBS box %.2f %.2f %.2f %.2f %.3f %.1f:%.1f" % [s[0], s[1], s[4] - 0.3, s[5] - 0.3, atan2(s[3], s[2]), s[6], s[7]])

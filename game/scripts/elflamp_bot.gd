extends "res://scripts/toff_bot.gd"
## ---- The elflamps' pictures and check (docs/ELFLAMPS.md, elflamps.gd), loaded by delf_bot.gd; its moves are toff_bot.gd's.
## `--autoplay=gather --delf-test --elf-test` lights a whole road by keys, swipes and stick and proves the rest, printing
## "ELF <name> ok=..." and "ELF done". `--elf-shot=N` holds picture N or goes through N,N,N. `--elf-survey` looks for places
## for the trees along the roads (ROADS below) on the land as built, and prints rows for elflamps.gd WAYS.

## [key, which of Land.ROADS, metres of it left out at the start]
const SURVEY := [["tower", 0, 52.0], ["delf", 1, 52.0], ["ruins", 2, 14.0], ["gibbet", 3, 52.0], ["mire", 4, 56.0], ["lake", 5, 44.0],
	["toffley", 10, 16.0], ["pilgrim", 14, 10.0], ["mill", 17, 14.0], ["crag", 19, 34.0], ["drove", 21, 14.0], ["moor", 12, 12.0]]
const EVERY := 27.0

## [name, camera from the tree, looking at from the tree, hero from the tree, way, number, how many lit (-1: all)]: along the road and across it.
const PICS := [
	["dark", Vector3(9.5, 3.0, 7.5), Vector3(0, 3.4, 0.5), Vector2(2.6, 2.4), 0, 1, 0],
	["lit", Vector3(9.5, 3.0, 7.5), Vector3(0, 3.4, 0.5), Vector2(2.6, 2.4), 0, 1, 2],
	["road", Vector3(-15, 3.6, 5.6), Vector3(24, 2.4, 2.0), Vector2(-9, 4.4), 10, 1, -1],
	["close", Vector3(3.5, 2.6, 6.0), Vector3(0, 4.6, 0.6), Vector2(1.2, 2.2), 0, 1, -1],
	["sign", Vector3.ZERO, Vector3.ZERO, Vector2(0.4, 2.4), 0, 1, 0],
	["map", Vector3.ZERO, Vector3.ZERO, Vector2(1.4, 3.4), 0, 1, -1],
	["seed gate", Vector3(7.0, 2.6, 6.5), Vector3(0, 2.2, 0.5), Vector2(2.0, 1.8), 12, 0, 1],
	["seed hearth", Vector3(7.0, 2.6, 6.5), Vector3(0, 2.2, 0.5), Vector2(2.0, 1.8), 12, 0, 1],
	["seed sign", Vector3.ZERO, Vector3.ZERO, Vector2(0.3, 2.2), 12, 0, 0],
]


func _say(name: String, ok: bool, kv := "") -> void:
	print("ELF %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--elf-survey":
			await _survey()
			return
		if a == "--elf-seed":
			await _seed()
			return
		if a.begins_with("--elf-shot="):
			var list := a.trim_prefix("--elf-shot=").split(",")
			for i in list.size():
				await _pic(int(list[i]), i == list.size() - 1)
			return
	await _walks()
	await ow.get_tree().create_timer(2.0).timeout  # its last sounds run out: the engine's page code trips over one cut off by the quit
	print("ELF done")
	ow.get_tree().quit()


# ---------------------------------------------------------------- finding places

func _survey() -> void:
	for s: Array in SURVEY:
		var road: Array = Land.ROADS[s[1]]
		var out: Array = []
		var left: float = s[2]
		var side := 1.0
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			var way := (b - a).normalized()
			while left < a.distance_to(b):
				await _go(a + way * left)
				var got := _place(a, way, left, side)
				if got.is_empty():
					got = _place(a, way, left, -side)
				else:
					side = -side
				if not got.is_empty():
					out.append(got)
					print("ELFROW %s %s" % [s[0], JSON.stringify(got)])
				left += EVERY
			left -= a.distance_to(b)
	print("ELF done")
	ow.get_tree().quit()


## Free ground for Nora's lamp by the east gate and by the hearth (elflamps.gd SEED_AT), nearest first.
func _seed() -> void:
	for mid: Vector2 in [Vector2(37, 4.5), Vector2(0, 22)]:
		await _go(mid)
		var got: Array = []
		for x in range(-12, 13):
			for z in range(-12, 13):
				var p := mid + Vector2(x, z)
				if _open(p, true):
					got.append(p)
		got.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(mid) < b.distance_to(mid))
		print("ELFSEED %s %s" % [mid, got.slice(0, 14)])
	print("ELF done")
	ow.get_tree().quit()


func _place(a: Vector2, way: Vector2, along: float, side: float) -> Array:
	var across := Vector2(-way.y, way.x) * side
	for off: float in [0.0, 2.0, -2.0, 4.0, -4.0, 6.0, -6.0, 8.0, -8.0]:
		for out: float in [4.0, 4.5, 5.0]:
			var p := a + way * (along + off) + across * out
			if _open(p):
				return [snappedf(p.x, 0.1), snappedf(p.y, 0.1), roundi(rad_to_deg(atan2(-across.x, -across.y)))]
	return []


func _open(p: Vector2, town := false) -> bool:
	if Land.road_dist(p.x, p.y) < 3.7 or Land.water_dist(p.x, p.y) < 7.5 or Land.lake_dist(p.x, p.y) < Land.LAKE_R + 3.0 or Land.wharr_dist(p.x, p.y) < 8.0 or Land.canal_dist(p.x, p.y) < 7.0:
		return false
	if not town and p.distance_to(Land.VILLAGE) < Land.WALL_R + 5.0 or p.distance_to(Land.TOWER_GATE) < 15.0:
		return false
	for pl: Dictionary in Land.PLACES:
		if p.distance_to(pl.pos) < float(pl.r) + 2.0:
			return false
	for h: Dictionary in ow.halls:
		if p.distance_to(Vector2(h.pos.x, h.pos.z)) < 7.0:
			return false
	var h0 := Land.height(p.x, p.y)
	for r: float in [0.0, 1.2, 2.4]:
		for i in 12:
			var q := p + Vector2.from_angle(TAU * i / 12.0) * r
			if absf(Land.height(q.x, q.y) - h0) > 0.35 * maxf(r, 0.4) or r < 2.0 and ow.terrain._blocked(Vector3(q.x, 0, q.y)):
				return false
	for e: Dictionary in ow.ents:
		if e.type in ["node", "chest", "spot", "npc", "hall", "station"] and p.distance_to(Vector2(e.pos.x, e.pos.z)) < 3.4:
			return false
	if ResourceLoader.exists("res://land/heal.gd"):
		for s: Dictionary in load("res://land/heal.gd").sites():
			if p.distance_to(s.p) < (7.5 if s.kind == "rope" else 5.0):
				return false
		for g: Array in load("res://scripts/overworld_spots.gd").GATES:
			if p.distance_to(Vector2(g[1], g[2])) < 8.0:
				return false
	return true


# ---------------------------------------------------------------- pictures

func _lamps() -> void:
	while ow.elflamps == null:
		await bots._ar_frame()


## A spot from a tree: `x` along the road, `z` toward it.
func _by(way: int, i: int, x: float, z: float) -> Vector2:
	var t: Array = ow.elflamps.way_of(way)[3][i]
	var turn := deg_to_rad(t[2])
	return Vector2(t[0], t[1]) + Vector2(cos(turn), -sin(turn)) * x + Vector2(sin(turn), cos(turn)) * z


func _pic(n: int, hold: bool) -> void:
	await _lamps()
	var s: Array = PICS[n]
	var way: int = s[4]
	var i: int = s[5]
	if way == ow.elflamps.SEED:
		Run.data.flags["elf_wick"] = "hearth" if s[0] == "seed hearth" else "gate"
	ow.elflamps._all = int(s[6]) < 0
	Run.data["elflamps"] = {"told": 1, ow.elflamps.way_of(way)[0]: range(maxi(int(s[6]), 0))}
	ow.elflamps._spot = Vector2.INF
	var at := _by(way, i, s[3].x, s[3].y)
	var tree := _by(way, i, 0, 0)
	await _go(at, atan2(at.x - tree.x, at.y - tree.y))
	for k in 20:
		bots._ar_step(DT, Vector2.ZERO)
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	var free: bool = s[1] == Vector3.ZERO
	ow.hud.visible = free
	var foot := Land.walk_height(tree.x, tree.y)
	var from := _by(way, i, s[1].x, s[1].z)
	var to := _by(way, i, s[2].x, s[2].z)
	var t := 0
	while hold or t < 40:
		if t == 5 and s[0] in ["sign", "seed sign"]:
			for e: Dictionary in ow.elflamps.ents:
				if e.way == way and e.number == i:
					ow.elflamps.begin(e)
			ow.elflamps.stroke("U")
		if t == 5 and s[0] == "map":
			ow.hud.open("map")
			ow.hud.map.look(Vector2(80, 0), 1.4)
		if t == 15:
			print("ELF frame %d %s draws=%d prims=%d" % [n, s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		ow.sky._day = 0.25
		if not free:
			ow.mover._cam_done = true
			ow.cam.position = Vector3(from.x, foot + s[1].y, from.y)
			ow.cam.look_at(Vector3(to.x, foot + s[2].y, to.y))
			ow.cam.fov = 62.0
		await bots._ar_frame()
		t += 1


# ---------------------------------------------------------------- the check

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	ow.hud._input(e)


func _swipe(by: Vector2) -> void:
	var down := InputEventScreenTouch.new()
	down.pressed = true
	down.position = Vector2(500, 300)
	ow.hud._input(down)
	for k in 4:
		var d := InputEventScreenDrag.new()
		d.position = down.position + by * (k + 1) * 30.0
		ow.hud._input(d)
	var up := InputEventScreenTouch.new()
	up.position = down.position + by * 120.0
	ow.hud._input(up)


## Stand before a tree and take its prompt.
func _stand(way: int, i: int) -> bool:
	await _go(_by(way, i, 0.0, 1.9), 0.0)
	ow.elflamps.frame(0.0)
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	bots._ar_step(DT, Vector2.ZERO, true)
	if ow.near.get("type", "") != "elflamp" or ow.near.way != way or ow.near.number != i or ow.prompt() != "LIGHT":
		return false
	ow.interact()
	return not ow.elflamps.at.is_empty()


const KEYS := {"U": KEY_W, "D": KEY_DOWN, "L": KEY_LEFT, "R": KEY_D}
const DIRS := {"U": Vector2.UP, "D": Vector2.DOWN, "L": Vector2.LEFT, "R": Vector2.RIGHT}


func _walks() -> void:
	await _lamps()
	Run.no_save = true
	Run.data.erase("elflamps")
	var el: Variant = ow.elflamps
	var ways: Array = el.WAYS
	# Every tree: it can be stood at and lights from there, its trunk is in the way, and the road past it is clear.
	var bad: Array = []
	var n := 0
	var most := 0
	for w in ways.size():
		for i in (ways[w][3] as Array).size():
			n += 1
			var ok: bool = await _stand(w, i)
			if not ok:
				print("ELFWHY %s:%d near=%s ents=%d hero=%s tree=%s" % [ways[w][0], i, ow.near.get("id", ""), el.ents.size(), ow.hero_pos, _by(w, i, 0, 0)])
			el.stop()
			var foot := _by(w, i, 0, 0)
			var road := _by(w, i, 0, 4.2)
			if not ok or not ow.terrain._blocked(Vector3(foot.x, 0, foot.y)) or ow.terrain._blocked(Vector3(road.x, 0, road.y)):
				bad.append("%s:%d" % [ways[w][0], i])
			most = maxi(most, el._near.size())
	_say("trees", bad.is_empty(), "n=%d roads=%d near=%d bad=%s" % [n, ways.size(), most, bad])
	# The sign: a wrong stroke begins it again, E leaves it, and the hero stands still meanwhile.
	var sign_: String = ways[0][2]
	await _stand(0, 0)
	_key(KEYS[sign_[0]])
	var one: int = el.drawn
	_key(KEYS["L" if sign_[1] != "L" else "R"])
	var back: int = el.drawn
	var was: Vector3 = ow.hero_pos
	for k in 20:
		bots._ar_step(DT, Vector2(1, 0))
	_say("wrong", one == 1 and back == 0 and not el.at.is_empty(), "one=%d back=%d" % [one, back])
	_say("still", was.distance_to(ow.hero_pos) < 0.05, "moved=%.2f" % was.distance_to(ow.hero_pos))
	_key(KEY_E)
	_say("leave", el.at.is_empty() and not el.lit(0, 0))
	# Keys, swipes and the stick each light one; Sorcery is paid; no foe comes in the light.
	var xp := Run.skill_xp("sorcery")
	var dark: bool = not el.safe(ow.hero_pos)
	await _stand(0, 0)
	for c in sign_:
		_key(KEYS[c])
	_say("keys", el.lit(0, 0) and el.at.is_empty() and Run.skill_xp("sorcery") > xp, "xp=%d" % (Run.skill_xp("sorcery") - xp))
	await bots._ar_frame()
	await bots._ar_frame()
	_say("safe", dark and el.safe(ow.hero_pos))
	var again: bool = await _stand(0, 0)
	_say("once", not again, "near=%s" % ow.near.get("type", ""))
	await _stand(0, 1)
	for c in sign_:
		_swipe(DIRS[c])
	_say("swipes", el.lit(0, 1))
	await _stand(0, 2)
	for c in sign_:
		ow.stick = Vector2.ZERO
		el.frame(DT)
		ow.stick = DIRS[c]
		el.frame(DT)
	ow.stick = Vector2.ZERO
	_say("stick", el.lit(0, 2))
	# The save as the browser gives it back: every number a float.
	Run.data.elflamps = JSON.parse_string(JSON.stringify(Run.data.elflamps))
	_say("saved", el.lit(0, 0) and el.lit(0, 2) and not el.lit(0, 3) and el.count(0)[0] == 3, "count=%s" % [el.count(0)])
	# A whole road pays once, and the last road of all pays for the lot.
	var gold := int(Run.data.gold)
	for i in range(3, (ways[0][3] as Array).size()):
		await _stand(0, i)
		for c in sign_:
			_key(KEYS[c])
	var paid := int(Run.data.gold) - gold
	_say("road", paid == el.PAY_TREE * (ways[0][3] as Array).size() and not el._run.is_empty(), "paid=%d" % paid)
	el._finish(0)
	_say("paid_once", int(Run.data.gold) - gold == paid)
	gold = int(Run.data.gold)
	var due: int = el.PAY_ALL
	for w in range(1, ways.size()):
		var last: int = (ways[w][3] as Array).size() - 1
		due += el.PAY_TREE * (last + 1)
		Run.data.elflamps[ways[w][0]] = range(last)
		el._spot = Vector2.INF
		await _stand(w, last)
		for c in ways[w][2]:
			_key(KEYS[c])
	_say("all", int(Run.data.gold) - gold == due, "paid=%d due=%d" % [int(Run.data.gold) - gold, due])
	var left := 0.0
	while left < 14.0 and not (el._fly.is_empty() and el._glow.is_empty() and el._run.is_empty()):
		el.frame(DT)
		left += DT
	_say("settled", left < 14.0, "nodes=%d" % el._root.get_child_count())

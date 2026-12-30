extends "res://scripts/view_bot.gd"
## ---- The ropes down (game/land/play_ropes.gd, docs/PLAYTHINGS.md), loaded by delf_bot.gd: `--autoplay=gather --delf-test
## --play=ropes`. Rides each of the seven with the game's own movement stepped by hand and prints "PLAY <check> ok=..."
## and "PLAY done: N" (check `play-ropes`). `--play-shot=N` holds picture N of SHOTS instead (check.js --probe --shots).
## `--play-survey[=id]` looks for places for the ropes: from each spot in TOPS to every side and length, what has a
## clear line by solids, trees and what is really drawn (view_bot.gd), and a free, level, quiet place to land; it prints
## "SURVEY <id> ..." for the best of them.

const DT := 1.0 / 60.0
const Ropes := "res://land/play_ropes.gd"
const Solid := preload("res://scripts/solids.gd")
## Pictures: [rope, how far along the hero is (metres; under 0: standing by the post, over 1000: just landed), the camera
## and what it looks at, both from the hero in the rope's own frame (x to its right, y up, z back along it); [] for the
## game's own camera].
const SHOTS := [
	["delf", 20.0, []],
	["crown", 16.0, []],
	["canopy", 14.0, [Vector3(2.9, 1.0, -3.6), Vector3(0, 1.3, 0)]],
	["delf", -1.0, [Vector3(1.6, 2.6, 3.6), Vector3(0.2, 1.5, -1.0)]],
	["prove", 1001.0, [Vector3(5.5, 2.6, -7.5), Vector3(-0.5, 1.4, 1.5)]],
	["cinder", -1.0, []],
	["mire", 30.0, [Vector3(-2.4, 0.6, -4.2), Vector3(0, 1.3, 0)]],
	["brim", 12.0, []],
	["crown", 24.0, [Vector3(16, 3, -4), Vector3(0, 1, 3)]],
	["cinder", 14.0, []],
	["prove", -1.0, [Vector3(0.0, 2.2, 3.2), Vector3(0, 1.4, -1.0)]],
	["prove", 25.0, []],
	["mire", -1.0, []],
	["canopy", -1.0, []],
]

## Where a post could stand, from the climb's middle.
const TOPS := {
	"prove": [Vector3(0.75, 12.4, -10.5), Vector3(0.75, 12.4, -13.9), Vector3(4.25, 12.4, -10.5), Vector3(4.25, 12.4, -12.2)],
	"delf": [Vector3(31.4, 16.0, -6.0), Vector3(31.4, 16.0, -21.0), Vector3(27.0, 16.0, -25.4), Vector3(31.4, 16.0, 4.0)],
	"canopy": [Vector3(-29.0, 15.4, -8.2), Vector3(-25.2, 15.4, -14.0), Vector3(-25.5, 15.4, -8.0), Vector3(-29.0, 15.4, -10.8)],
	"crown": [Vector3(-21.0, 17.5, -13.6), Vector3(-19.6, 17.5, -12.0), Vector3(-21.0, 17.5, -14.6)],
	"mire": [Vector3(-24.0, 15.2, 6.2), Vector3(-22.6, 15.2, 5.0), Vector3(-24.0, 15.2, 5.2)],
	"cinder": [Vector3(-18.2, 15.4, -9.8), Vector3(-17.0, 15.4, -9.8), Vector3(-18.4, 15.4, -6.2)],
	"brim": [Vector3(19.5, 18.0, -21.0), Vector3(14.0, 18.0, -27.0), Vector3(19.3, 18.0, -26.8), Vector3(11.0, 18.0, -27.0), Vector3(19.4, 18.0, -14.2)],
}

var n := 0
var play: RefCounted


func _ok(name: String, ok: bool, kv := "") -> void:
	n += 1
	print("PLAY %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	Engine.time_scale = 1.0
	for i in 600:
		if ow.play != null and ow.play.parts.has("ropes"):
			break
		await ow.get_tree().process_frame
	play = ow.play.parts.ropes if ow.play != null else null
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-survey"):
			for id: String in TOPS:
				if not a.contains("=") or a.ends_with("=" + id):
					await _survey(id)
			print("PLAY done: 0")
			ow.get_tree().quit()
			return
		if a.begins_with("--play-shot="):
			await _picture(int(a.trim_prefix("--play-shot=")))
			return
	if play == null:
		_ok("there", false, "no play_ropes in ow.play")
		print("PLAY done: %d" % n)
		ow.get_tree().quit()
		return
	await _checks()
	for i in 40:
		await bots._ar_frame()  # let the last sounds end before the page is closed
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


## The hero at p (on the ground, or with `top` a world height) with the land round `mid` built.
func _go(p: Vector3, yaw := 0.0, top := -INF) -> void:
	bots._ar_put(Vector3(p.x, 0, p.z), yaw)
	await bots._ar_ready(ow.hero_pos)
	if top > -INF:
		ow.mover._on = true
		ow.mover._feet = top
		ow.hero_pos.y = top


func _quiet() -> void:
	for e: Dictionary in ow.ents.duplicate():
		if e.type in ["foe", "chest"]:  # (a cache still shut is what E opens first)
			for k in ow._chunks:
				ow._chunks[k].ents.erase(e)
			if e.get("node") != null and is_instance_valid(e.node):
				(e.node as Node).queue_free()
	ow._collect_ents()


## The hero beside the post of rope `id`, facing along it, everything built.
func _at_top(id: String) -> void:
	var r: Dictionary = play.ropes[id]
	var foot: Vector3 = (r.a as Vector3) - Vector3.UP * play.POST
	var p: Vector3 = foot - (r.dir as Vector3) * 1.1
	await _go(p, atan2(-r.dir.x, -r.dir.z), foot.y)
	_step(1)
	play.frame(DT)
	ow.play.ents = play.ents.duplicate()  # (play.gd gathers them a few times a second, by frames)
	_quiet()


func _step(k: int, stick := Vector2.ZERO) -> void:
	for i in k:
		bots._ar_step(DT, stick)


func _press(id: String) -> bool:
	bots._ar_step(DT, Vector2.ZERO, true)
	var near: String = ow.near.get("id", "")
	if near == "rope_" + id:
		ow.interaction.interact()
	return near == "rope_" + id


## Holds a picture.
func _picture(k: int) -> void:
	var shot: Array = SHOTS[k]
	var id: String = shot[0]
	var r: Dictionary = play.ropes[id]
	await _at_top(id)
	ow.terrain._update_chunks(true)
	ow.hud.visible = false
	for i in 10:
		await bots._ar_frame()
	var stop: float = shot[1]
	if stop >= 0.0:
		_press(id)
		var guard := 0
		while play.on != "" and play.s < stop and guard < 900:
			_step(1, Vector2(0.5, 0) if play.s > 5.0 and play.s < 11.0 else Vector2.ZERO)
			ow.mover._camera(DT)
			guard += 1
		if stop > 1000.0:
			while ow.mover.airborne() and guard < 1200:
				_step(1)
				ow.mover._camera(DT)
				guard += 1
			_step(9)
	elif shot[2].is_empty():
		ow.mover._camera(1.0)
	print("PLAY shot %d %s s=%.1f v=%.1f" % [k, id, play.s, play.v])
	var frame_ := Transform3D(Basis(Vector3.UP, atan2(-r.dir.x, -r.dir.z)), ow.hero_pos)
	var cam: Transform3D = ow.cam.global_transform
	# The game stands still from here (the bot holds the hero: see agreal_hold), and only what is drawn goes on.
	while true:
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		if shot[2].is_empty():
			ow.cam.global_transform = cam
			ow.cam.fov = 60.0 + (play.WIDER * play._wide * play._wide if play.on != "" else 0.0)
		else:
			ow.cam.position = frame_ * (shot[2][0] as Vector3)
			ow.cam.look_at(frame_ * (shot[2][1] as Vector3))
			ow.cam.fov = 60.0
		await bots._ar_frame()


# ---------------------------------------------------------------- the checks

func _checks() -> void:
	Run.data.erase("ropes")
	var kit: GDScript = load(Ropes)
	var gold := int(Run.data.gold)
	for id: String in kit.ROPES:
		await _one(kit, id)
	_ok("all_paid", bool(play.book().get("paid", false)) and int(Run.data.gold) == gold + kit.ALL_GOLD and (play.book().done as Array).size() == kit.ROPES.size(),
		"gold=+%d" % (int(Run.data.gold) - gold))
	var kinds := {}
	for id: String in kit.ROPES:
		kinds[kit.ROPES[id][6]] = true
	_ok("signs_differ", kinds.size() == kit.ROPES.size())
	await _ways_off(kit)


func _one(kit: GDScript, id: String) -> void:
	await _at_top(id)
	ow.terrain._update_chunks(true)
	await bots._ar_frame()
	_quiet()
	_gather()
	var r: Dictionary = play.ropes[id]
	var foot: Vector3 = (r.a as Vector3) - Vector3.UP * kit.POST
	var th := _things()
	var bad := _in_way(kit, r, th[0], th[1], true)
	_ok(id + "_clear", bad == "", "%s len=%.0f drop=%.1f" % [bad, r.len, r.a.y - r.b.y])
	# The posts of the gate are the rope's own: without them for the look at the ground.
	var posts: Array = r.posts
	r.posts = []
	bad = _bad_ground(kit, r)
	r.posts = posts
	var top: float = ow.terrain.top_under(foot.x, foot.z, foot.y)
	_ok(id + "_ends", bad == "" and absf(top - foot.y) < 0.05 and ow.mover.on_top(), "%s top=%.2f want=%.2f" % [bad, top, foot.y])
	var xp := Run.skill_xp("agility")
	var pressed := _press(id)
	var t := 0.0
	var top_v := 0.0
	var back := 0.0
	var was: float = play.s
	while play.on != "" and t < 12.0:
		_step(1)
		top_v = maxf(top_v, play.v)
		back = maxf(back, was - play.s)
		was = play.s
		t += DT
	var off: float = ow.mover.speed()
	var air := 0.0
	while ow.mover.airborne() and air < 3.0:
		_step(1)
		air += DT
	var d: Vector3 = ow.hero_pos - (r.b as Vector3)
	var along: float = d.dot(r.dir)
	_ok(id + "_ride", pressed and ow.mover.carrier == null and not ow.mover.airborne() and along > 0.0 and along < 8.5 and absf(d.y + kit.GATE) < 1.0 and top_v > 13.0 and top_v < 23.0
		and off > 8.0 and back <= 0.0 and not ow.terrain._blocked(ow.hero_pos), "t=%.1f top=%.1f off=%.1f past_gate=%.1f" % [t, top_v, off, along])
	var got := Run.skill_xp("agility") - xp
	var again := 0
	await _at_top(id)
	xp = Run.skill_xp("agility")
	_press(id)
	t = 0.0
	while play.on != "" and t < 12.0:
		_step(1)
		t += DT
	again = Run.skill_xp("agility") - xp
	_ok(id + "_xp_once", got >= kit.XP and again == 0 and t < 12.0, "first=+%d again=+%d" % [got, again])


## Letting go, catching on, holding on through a page, being taken off, and going up, on the Delf's rope.
func _ways_off(kit: GDScript) -> void:
	var id := "delf"
	var r: Dictionary = play.ropes[id]
	await _at_top(id)
	_press(id)
	while play.on != "" and play.s < float(r.len) * 0.5:
		_step(1)
	var xp := Run.skill_xp("agility")
	var let: bool = ow.mover.press_jump()
	play.watch(DT)
	var t := 0.0
	var regrab := false
	while ow.mover.airborne() and t < 5.0:
		_step(1)
		play.frame(DT)
		play.watch(DT)
		regrab = regrab or play.on != ""
		t += DT
	_step(30)
	for i in 40:
		play.watch(DT)
	_ok("let_go", let and play.on == "" and not regrab and ow.mover.carrier == null and not ow.mover.on_top() and not ow.terrain._blocked(ow.hero_pos) and ow.hero.rotation.x == 0.0 and ow.hero.rotation.z == 0.0,
		"fell_for=%.1f xp=+%d" % [t, Run.skill_xp("agility") - xp])
	# Caught from below: a jump under it half way, then again after a second jump.
	var d: float = float(r.len) - kit.BRAKE_AT - 1.0
	var p: Vector3 = kit.point(r, d)
	await _go(Vector3(p.x, 0, p.z), 0.0)
	play.frame(DT)
	ow.mover.launch(sqrt(2.0 * 32.0 * maxf(p.y - kit.REACH - ow.hero_pos.y, 0.3)) + 0.6, 0.0)
	t = 0.0
	while play.on == "" and t < 2.0 and ow.mover.airborne():
		_step(1)
		play.frame(DT)
		t += DT
	var at: float = play.s
	_ok("catch", play.on == id and absf(at - d) < 1.5, "at=%.1f of %.1f" % [at, r.len])
	await _go(Land.START, 0.0)
	_step(1)
	play.watch(DT)
	# Nothing goes up it: the stick held back the whole way, and the hero still only goes down.
	await _at_top(id)
	_press(id)
	_step(40)
	var high: float = ow.hero_pos.y
	var least := 99.0
	var up := 0.0
	ow.cam_yaw = atan2(-r.dir.x, -r.dir.z)
	ow.look_cool = 1e9
	t = 0.0
	while play.on != "" and t < 20.0:
		var s0: float = play.s
		_step(1, Vector2(0, 1))
		if play.on != "":
			up = maxf(up, s0 - play.s)
			least = minf(least, play.v)
		t += DT
	_ok("not_up", up <= 0.0 and least >= kit.LEAST and t < 20.0 and ow.hero_pos.y < high - 6.0, "slowest=%.1f t=%.1f" % [least, t])
	# From the gate, E does nothing and a jump there catches nothing.
	await _go((r.b as Vector3) - (r.dir as Vector3) * 1.5, 0.0)
	play.frame(DT)
	bots._ar_step(DT, Vector2.ZERO, true)
	var near: String = ow.near.get("id", "")
	ow.mover.launch(12.0, 0.0)
	var caught := false
	t = 0.0
	while ow.mover.airborne() and t < 3.0:
		_step(1)
		play.frame(DT)
		caught = caught or play.on != ""
		t += DT
	_ok("not_from_foot", not near.begins_with("rope_") and not caught, "near=%s" % near)
	# A page opened in mid-ride stops the feet (reset_motion); the hero is still on the rope after it.
	await _at_top(id)
	_press(id)
	_step(60)
	ow.mover.reset_motion()
	_step(1)
	play.watch(DT)
	var held: bool = play.on == id and ow.mover.carrier == play
	_step(30)
	_ok("page", held and play.on == id, "s=%.1f" % play.s)
	# Put somewhere else in mid-ride (a fight, a journey): the ride is over, and the hero stands there upright.
	await _go(Land.START, 0.0)
	_step(2)
	for i in 60:
		play.watch(DT)
		play.frame(DT)
	_ok("taken_away", play.on == "" and ow.mover.carrier == null and not ow.mover.airborne() and ow.hero.rotation.x == 0.0 and ow.hero.rotation.z == 0.0 and r.root == null,
		"gone=%s" % (r.root == null))
	# A fight begun in mid-ride.
	Run.data.tutorial_done = true
	await _at_top(id)
	_press(id)
	_step(70)
	var foe: Dictionary = bots._ar_foe(ow.hero_pos + Vector3(3, 0, 0))
	foe.home = foe.pos
	ow.ents.append(foe)
	ow.duels._start_duel(foe)
	for i in 4:
		await bots._ar_frame()
	_ok("fight", ow.duel != null and play.on == "" and ow.hero.rotation.z == 0.0, "duel=%s on=%s" % [ow.duel != null, play.on])


# ---------------------------------------------------------------- the survey

## The first thing in the way of a hero hanging from rope r, or "": the ground, a solid, a tree, or (`drawn`) any mesh.
## `from`: metres along at which it begins to look.
func _in_way(kit: GDScript, r: Dictionary, solids: Array, trees: Array, drawn := false, from := 1.3) -> String:
	var hang: float = kit.HANG
	var a := Vector2(r.a.x, r.a.z)
	var b := Vector2(r.b.x, r.b.z)
	var end: float = float(r.len) - kit.STOP
	var step := 0.8
	for t: Array in trees:  # [x, z, radius of the crown, its top]
		var c := Vector2(t[0], t[1])
		var near := Geometry2D.get_closest_point_to_segment(c, a, b)
		if near.distance_to(c) < float(t[2]) + 0.5:
			var d := clampf(a.distance_to(near), from, end)
			var p: Vector3 = kit.point(r, d)
			if p.y - hang < float(t[3]) + 0.3:
				return "tree at %.1f,%.1f d=%.0f r=%.2f top=%.1f feet=%.1f" % [t[0], t[1], d, t[2], t[3], p.y - hang]
	var close: Array = []
	for s: Array in solids:
		if Geometry2D.get_closest_point_to_segment(Vector2(s[0], s[1]), a, b).distance_to(Vector2(s[0], s[1])) < float(s[9]) + 0.6:
			close.append(s)
	var d := from
	while d < end:
		var p: Vector3 = kit.point(r, d)
		var feet := p.y - hang
		if feet < Land.walk_height(p.x, p.z) + 0.75:
			return "ground d=%.0f" % d
		for s: Array in close:
			for side in [-0.35, 0.0, 0.35]:
				var top: float = Solid.top_at(s, p.x - r.dir.z * side, p.z + r.dir.x * side)
				if top > feet - 0.12 and float(s[6]) < p.y + 0.25:
					return "solid at %.0f,%.0f d=%.0f" % [s[0], s[1], d]
		d += step
	if drawn:
		var side := Vector3(-r.dir.z, 0, r.dir.x)
		var box := AABB(r.a, Vector3.ZERO).expand(r.b).grow(3.0)
		var round_: Array = _bodies.filter(func(q: Array) -> bool: return (q[0] as AABB).intersects(box))
		for off: Vector3 in [Vector3(0, 0.15, 0), Vector3(0, -0.6, 0), Vector3(0, -hang + 0.1, 0), side * 0.45 - Vector3(0, 0.9, 0), side * -0.45 - Vector3(0, 0.9, 0), side * 0.3 - Vector3(0, hang - 0.3, 0), side * -0.3 - Vector3(0, hang - 0.3, 0)]:
			d = from + 0.2
			while d < end:
				var e := minf(d + 3.0, end)
				var u: Vector3 = kit.point(r, d) + off
				var w: Vector3 = kit.point(r, e) + off
				var seg := AABB(u, Vector3.ZERO).expand(w).grow(0.2)
				var h := _hit(u, w, round_.filter(func(q: Array) -> bool: return (q[0] as AABB).intersects(seg)))
				if not h.is_empty():
					return "drawn %s d=%.1f" % [h[1], d + float(h[0])]
				d = e
	return ""


## [solids, trees] of the land that is built now.
func _things() -> Array:
	var solids: Array = []
	var trees: Array = []
	for k in ow._chunks:
		solids.append_array(ow._chunks[k].solids)
		for o: Vector3 in ow._chunks[k].obstacles:
			if o.z < 0.95:
				var size: float = o.z / 0.52
				trees.append([o.x, o.y, minf(2.2 * size, 2.9), Land.height(o.x, o.y) + 7.0 * size])
			else:
				trees.append([o.x, o.y, o.z + 0.4, Land.height(o.x, o.y) + 5.0])
	return [solids, trees]


## Why a gate should not stand at `to` with its bed along `dir`, or "".
func _bad_ground(kit: GDScript, r: Dictionary) -> String:
	var b: Vector3 = r.b
	var g: float = b.y - kit.GATE
	for i in 6:
		for side in [-2.4, 0.0, 2.4]:
			var p: Vector3 = Vector3(b.x, 0, b.z) + r.dir * (i * 2.0 - 1.5) + Vector3(-r.dir.z, 0, r.dir.x) * side
			if not Land.in_bounds(p.x, p.z) or ow.terrain._blocked(p):
				return "blocked"
			if absf(Land.walk_height(p.x, p.z) - g) > (0.6 if i < 4 else 1.0):
				return "slope"
			if Land.road_dist(p.x, p.z) < 4.0:
				return "road"
			if Land.water_dist(p.x, p.z) < 9.0 or Land.is_water(p.x, p.z):
				return "water"
	var at := Vector2(b.x, b.z)
	for pl: Dictionary in Land.PLACES:
		if at.distance_to(pl.pos) < maxf(float(pl.r), 3.0) + 7.0:
			return "place " + str(pl.id)
	for e: Dictionary in ow.ents:
		var d := Vector2(e.pos.x, e.pos.z).distance_to(at)
		if e.type == "foe" and d < 13.0 or e.type != "foe" and d < 5.0:
			return "ent " + str(e.id)
	return ""


func _survey(id: String) -> void:
	var kit: GDScript = load(Ropes)
	var row: Array = kit.ROPES[id]
	var c: Vector2 = row[0]
	await _go(Vector3(c.x, 0, c.y))
	ow.terrain._update_chunks(true)
	await ow.get_tree().process_frame
	_gather()
	var th := _things()
	var found: Array = []
	var why := {}
	for t: Vector3 in TOPS[id]:
		for k in 60:
			for length: float in [30.0, 35.0, 40.0, 45.0, 50.0, 55.0]:
				var to := Vector2(t.x, t.z) + Vector2.from_angle(TAU * k / 60.0) * length
				var drop: float = t.y
				var r: Dictionary = kit.line([row[0], row[1], t, to, minf(length * 0.045, drop * 0.16)])
				var bad := _bad_ground(kit, r)
				if bad == "":
					bad = _in_way(kit, r, th[0], th[1])
				if bad == "":
					found.append([length, t, to, r])
				else:
					var w := bad.get_slice(" ", 0)
					why[w] = int(why.get(w, 0)) + 1
	found.sort_custom(func(x: Array, y: Array) -> bool: return absf(x[0] - 47.0) < absf(y[0] - 47.0))
	print("SURVEY %s lines=%d refused=%s" % [id, found.size(), why])
	var shown := 0
	var tried := 0
	for f: Array in found:
		tried += 1
		if shown >= 14 or tried > 60:
			break
		var bad := _in_way(kit, f[3], th[0], th[1], true)
		if bad == "":
			shown += 1
			print("SURVEY %s top=%s to=(%.1f, %.1f) len=%.0f heading=%d" % [id, f[1], f[2].x, f[2].y, f[0], roundi(rad_to_deg((f[2] - Vector2(f[1].x, f[1].z)).angle()))])
		elif tried < 6:
			print("SURVEY %s refused top=%s to=%s: %s" % [id, f[1], f[2], bad])
		if tried % 8 == 0:
			await ow.get_tree().process_frame

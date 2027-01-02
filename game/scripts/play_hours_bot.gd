extends "res://scripts/nab_bot.gd"
## ---- The hours (game/land/play_hours.gd, hours_light.gd; docs/HOURS.md), loaded by delf_bot.gd: `--autoplay=gather --delf-test
## --play=hours --live=hours`. Drives the clock and prints "PLAY <check> ok=..." and "PLAY done: N". `--hours-shot=N@HOUR,ID@HOUR...`
## takes picture N (HOUR_PICS) at that hour, or one of that person, into `--hours-out=PATH`. `--hours-map` prints where nobody can
## stand in the five towns (tools/hours_ways.py).

const SHOT_FRAMES := 40
## [camera, looking at (heights over the ground), hero]
const HOUR_PICS := [
	[Vector3(-6.2, 3.4, 36.6), Vector3(6.0, 1.4, 18.0), Vector2(1.5, 27.5)],
	[Vector3(9.5, 2.4, 17.0), Vector3(16.5, 1.3, 21.6), Vector2(12.0, 19.6)],
	[Vector3(-2.5, 2.3, 28.6), Vector3(4.0, 1.5, 36.0), Vector2(0.6, 30.6)],
	[Vector3(-15.2, 2.2, 22.6), Vector3(-20.2, 1.1, 18.8), Vector2(-16.6, 22.8)],
	[Vector3(-8.0, 3.0, 17.4), Vector3(2.6, 0.9, 22.4), Vector2(-4.6, 21.2)],
]
const MIDS := [[0, 20, 48], [330, 62, 40], [268, 58, 26], [386, 60, 24], [406, -22, 34], [442, -38, 20], [300, 292, 40], [524, 302, 30]]

var hours: RefCounted
var n := 0


func _ok(name: String, good: bool, kv := "") -> void:
	n += 1
	print("PLAY %s ok=%s %s" % [name, good, kv])


func run() -> void:
	if "--hours-map" in OS.get_cmdline_user_args():
		await _map()
		print("PLAY done: 1")
		return
	await _arrive(Vector2(0, 20))
	hours = ow.play.parts.hours
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hours-shot="):
			await _shot(a.trim_prefix("--hours-shot="))
			return
	_seldom()
	_light()
	await _ballusbag()
	await _all_day()
	await _far()
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


func _arrive(at: Vector2) -> void:
	bots._ar_put(Vector3(at.x, 0, at.y), 0.0)
	for i in 600:
		await bots._ar_frame()
		if i > 30 and ow.play != null and ow.terrain._queue.is_empty() and ow.terrain._job.is_empty():
			return


func _wait(frames: int, day := -1.0) -> void:
	for i in frames:
		if day >= 0.0:
			ow.sky._day = day
		_no_foes()
		await bots._ar_frame()


func _map() -> void:
	for c in MIDS:
		await _arrive(Vector2(c[0], c[1]))
		print("MAP %d %d %d" % c)
		for z in range(-c[2] * 2, c[2] * 2 + 1):
			var s := ""
			for x in range(-c[2] * 2, c[2] * 2 + 1):
				s += "#" if ow.terrain._blocked(Vector3(c[0] + x * 0.5, 0, c[1] + z * 0.5)) else "."
			print("ROW ", s)


# ---------------------------------------------------------------- the light

func _light() -> void:
	var light: GDScript = load("res://land/hours_light.gd")
	var made := func(day: float) -> Array:
		var e := Environment.new()
		e.ambient_light_color = Color.WHITE
		e.ambient_light_energy = 0.31
		e.fog_light_color = Color("#7F95BD")
		var sun := DirectionalLight3D.new()
		sun.light_energy = 0.3
		var p := {"top": Color("#2B3A6B"), "horizon": Color("#7F95BD"), "below": Color("#B9B096"), "cloud": Color("#DDE3EA"), "grade_hi": Color("#B4D0F7"), "grade_lo": Color("#10163A")}
		if day >= 0.0:
			light.call(&"wash", e, sun, ow.cam, p, day)
		p.erase("moon")
		var out := [e.ambient_light_color, e.ambient_light_energy, e.fog_light_color, sun.light_color, sun.light_energy, sun.basis, p]
		sun.free()
		return out
	_ok("base_same", str(made.call(0.3)) == str(made.call(-1.0)), "at the hour of the pins nothing is touched")
	var dark := 9.0
	var steps := 0
	var was := ""
	var jump := 0.0
	var last := -1.0
	for i in 1921:
		var m: Array = made.call(i / 1920.0)
		var lum: float = (m[0] as Color).srgb_to_linear().get_luminance() * m[1] + (m[3] as Color).srgb_to_linear().get_luminance() * m[4] * 0.7
		dark = minf(dark, lum)
		if last >= 0.0:
			jump = maxf(jump, absf(lum - last))
		last = lum
		var sig := (m[6].horizon as Color).to_html() + (m[6].grade_hi as Color).to_html()
		steps += int(sig != was)
		was = sig
	_ok("never_black", dark > 0.16, "least light %.2f of the usual 0.52" % dark)
	_ok("no_jumps", jump < 0.02, "most in a quarter second %.4f" % jump)
	_ok("sky_redraws", steps < 340, "%d in a day of 480 s" % steps)
	_ok("hours_differ", str(made.call(0.0)) != str(made.call(0.5)) and str(made.call(0.5)) != str(made.call(0.75)) and str(made.call(0.75)) != str(made.call(0.2)))


# ---------------------------------------------------------------- Ballusbag

func _ballusbag() -> void:
	ow.sky._day = 0.2
	bots._ar_put(Vector3(13.2, 0, 23.2), 0.0)
	await _wait(200, 0.2)
	_ok("day_folk", _here() == "beryl derek edna", _here())
	_ok("stalls_open", hours.stalls.beryl[1] and hours.stalls.derek[1])
	_ok("lamps_out", _lit() == 0, str(_lit()))
	bots._ar_put(Vector3(13.2, 0, 21.4), 0.0)
	await _wait(40, 0.2)
	bots._ar_step(DT, Vector2.ZERO, true)
	_ok("prompt", ow.near.get("id", "") == "hour_beryl" and ow.interaction.prompt() == "TALK", str(ow.near.get("id", "")))
	ow.interaction.interact()
	_ok("talk", ow.hud.screen == "talk" and ow.hud._talk.name.begins_with("Beryl") and str(ow.hud._talk.lines[0]).length() > 20, str(ow.hud._talk.get("lines", [""])[0]).left(60))
	await _wait(5)
	ow.hud.open("")
	await _wait(100, 0.52)
	_ok("lamps_some", _lit() > 1 and _lit() < 11, str(_lit()))
	_ok("dusk_folk", _here() == "alf lanty walt", _here())
	await _wait(150, 0.72)
	_ok("lamps_lit", _lit() == 11, str(_lit()))
	_ok("night_folk", _here() == "alf barry norris", _here())
	_ok("stalls_shut", not hours.stalls.beryl[1] and not hours.stalls.derek[1])
	_ok("cat_asleep", absf(hours.cat.position.x + 1.9) < 0.1 and hours.cat.position.y < Land.walk_height(-1.9, 20.3) + 0.05)
	_ok("stars", hours._stars != null)
	await _wait(150, 0.965)
	_ok("dawn_folk", _here() == "agatha lanty", _here())
	# Somebody in the way: the watchman goes round and carries on.
	ow.sky._day = 0.63
	await _wait(60)
	var who: RefCounted = hours.person("norris")
	var from: Vector2 = who.now.at
	var least := 9.0
	var d0: float = 0.63
	while d0 < 0.7 and who.now.dir == Vector2.ZERO:
		d0 += 0.002
		ow.sky._day = d0
		await _wait(2)
	who.lag = 0.0
	await _wait(2)
	var ahead: Vector2 = who.now.at + who.now.dir * 3.0
	bots._ar_put(Vector3(ahead.x, 0, ahead.y), 0.0)
	for i in 420:
		await bots._ar_frame()
		if who.node != null:
			least = minf(least, Vector2(who.node.position.x - ow.hero_pos.x, who.node.position.z - ow.hero_pos.z).length())
	_ok("stands_aside", least > 0.45 and Vector2(who.now.at).distance_to(ahead) > 1.5 and from != who.now.at, "least %.2f now %.1f past, lag %.1f" % [least, Vector2(who.now.at).distance_to(ahead), who.lag])
	# The bench.
	bots._ar_put(Vector3(-4.6, 0, 25.4), 0.0)
	await _wait(30, 0.7)
	bots._ar_step(DT, Vector2.ZERO, true)
	var had := [Run.data.potions, Run.data.gold, Run.data.get("hp", 0)]
	_ok("bench_prompt", ow.near.get("id", "") == "hour_bench_ballusbag" and ow.interaction.prompt() == "SIT", str(ow.near.get("id", "")))
	hours.sit()
	await _wait(45)
	_ok("sit_dawn", absf(ow.sky._day - 0.985) < 0.01, "%.3f" % ow.sky._day)
	await _wait(80)
	hours.sit()
	await _wait(45)
	_ok("sit_dusk", absf(ow.sky._day - 0.5) < 0.01 and had == [Run.data.potions, Run.data.gold, Run.data.get("hp", 0)], "%.3f" % ow.sky._day)
	await _wait(80)


func _here() -> String:
	var l: Array = []
	for p: RefCounted in hours.people:
		if p.node != null:
			l.append(str(p.d.id))
	l.sort()
	return " ".join(l)


func _lit() -> int:
	return hours.lamps.filter(func(l: Dictionary) -> bool: return l.lit).size()


# ---------------------------------------------------------------- every town, the clock round

func _all_day() -> void:
	for id: String in hours.data.towns:
		var mid: Vector2 = hours._mid(id)
		await _arrive(mid)
		await _wait(40)
		var most := 0
		var seen := {}
		var bad: Array = []
		var jumps: Array = []
		var took := 0
		for i in 480:
			var day := i / 480.0
			var out := 0
			for p: RefCounted in hours.people:
				if p.d.town != id:
					continue
				var w: Dictionary = hours.where(p, day)
				var after: Dictionary = hours.where(p, fposmod(day + 1.0 / 480.0, 1.0))
				if w["in"]:
					continue
				out += 1
				seen[p.d.id] = true
				if Vector2(w.at).distance_to(after.at) > float(p.d.get("speed", 1.7)) * 1.35 + 0.2 and not after["in"]:
					jumps.append("%s@%.3f" % [p.d.id, day])
				if ow.terrain._blocked(Vector3(w.at.x, 0, w.at.y)) or not hours._solid_free(w.at):
					bad.append("%s@%.3f(%.1f,%.1f)" % [p.d.id, day, w.at.x, w.at.y])
			most = maxi(most, out)
			if i % 12 == 0:
				ow.sky._day = day
				await _wait(3)
				most = maxi(most, hours.figures())
				for p: RefCounted in hours.people:
					if p.ent.pos.y > -900.0 and hours._givers.any(func(g: Vector2) -> bool: return g.distance_to(Vector2(p.ent.pos.x, p.ent.pos.z)) < 2.9):
						took += 1
		var all: int = hours.people.filter(func(p: RefCounted) -> bool: return p.d.town == id).size()
		_ok("town_" + id, hours.town == id and seen.size() == all and most <= 6, "%d people, %d at once" % [seen.size(), most])
		_ok("clear_" + id, bad.is_empty(), "%d %s" % [bad.size(), bad.slice(0, 4)])
		_ok("steady_" + id, jumps.is_empty(), str(jumps.slice(0, 4)))
		_ok("givers_" + id, took == 0, str(took))
		_ok("bench_" + id, hours.ents.any(func(e: Dictionary) -> bool: return e.id == "hour_bench_" + id) and ow.mover.is_free(Vector3(mid.x, 0, mid.y)) or id == "ballusbag")


func _far() -> void:
	await _arrive(Vector2(140, 60))
	await _wait(60)
	_ok("given_back", hours.figures() == 0 and hours.ents.is_empty() and hours._root == null and hours.town == "")


# ---------------------------------------------------------------- pictures

func _aim(s: Array, who: RefCounted) -> void:
	ow.mover._cam_done = true
	if who != null and who.node != null:
		var f: Vector3 = -who.node.global_basis.z
		ow.cam.position = who.node.position + f * 3.6 + f.cross(Vector3.UP) * 1.3 + Vector3.UP * 1.9
		ow.cam.look_at(who.node.position + Vector3.UP * 1.1)
	else:
		ow.cam.position = s[0] + Vector3.UP * Land.walk_height(s[0].x, s[0].z)
		ow.cam.look_at(s[1] + Vector3.UP * Land.walk_height(s[1].x, s[1].z))
	ow.cam.fov = 62.0


## `list`: "0@0.0,lanty@0.5": picture or person, and the hour. Each is kept as OUT_<number>.png (`--hours-out=OUT`).
func _shot(list: String) -> void:
	var out := "user://hours"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hours-out="):
			out = a.trim_prefix("--hours-out=")
	var n := 0
	for one in list.split(","):
		var what := one.get_slice("@", 0)
		var day := float(one.get_slice("@", 1)) if "@" in one else 0.3
		if what.begins_with("read"):  # read0, read1: can the ember trail and a foe's shadow be read at that hour, at that level?
			await _read(int(what.right(1)), day)
			ow.get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, n])
			print("HOURS picture ", n, " ", one, " ", _here())
			n += 1
			continue
		var who: RefCounted = hours.person(what)
		var s: Array = HOUR_PICS[0] if who != null else HOUR_PICS[int(what)]
		ow.sky._day = day
		var to: Vector2 = s[2] if who == null else Vector2(hours.where(who, day).at) + Vector2(3.0, 3.0)
		if Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(to) > 1.0:
			await _arrive(to)
		if who == null:
			ow.hero.rotation.y = atan2(s[0].x - s[1].x, s[0].z - s[1].z)
		ow.hud.visible = false
		for k in SHOT_FRAMES:
			ow.sky._day = day
			_no_foes()
			_aim(s, who)
			await bots._ar_frame()
		_aim(s, who)
		await RenderingServer.frame_post_draw
		ow.get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, n])
		print("HOURS picture ", n, " ", one, " ", _here())
		n += 1
	print("HOURS shot ready")


var _foes: Array = []


## Open ground from where the hero stands, the ember trail going off ahead, and two foes beside it with the shadow of `level`.
func _read(level: int, day: float) -> void:
	ow.sky._day = day
	await _arrive(Vector2(-8, -84))
	ow.hud.visible = false
	if ow.guide == null:  # the land stands still for a robot
		ow.guide = (load("res://scripts/overworld_guide.gd") as GDScript).new(ow)
	for k in 30:
		ow.guide.tick(0.1)
	var from: Vector3 = ow.hero_pos
	var to: Vector2 = ow.guide._along(7.0)
	var way := (Vector3(to.x, 0, to.y) - Vector3(from.x, 0, from.z)).normalized()
	var side := way.cross(Vector3.UP)
	for f: Node3D in _foes:
		f.queue_free()
	_foes = []
	for i in 2:
		var stand := Node3D.new()
		stand.set_meta(&"dress_first", true)
		ow.add_child(stand)
		var id: String = ["thrall", "bandit"][i]
		var v := FighterVisual.add_foe(stand, id, EnemyDef.make_wild(id).look)
		var at: Vector3 = from + way * 6.5 + side * (2.6 if i == 0 else -2.6)
		v.position = Vector3(at.x, Land.walk_height(at.x, at.z), at.z)
		v.rotation.y = atan2(way.x, way.z)
		_foes.append(stand)
		v.set_meta(&"shade", false)
	for k in 200:
		ow.sky._day = day
		ow.guide.tick(0.02)
		_no_foes()
		ow.hero.visible = false  # they would stand before the first of the trail
		ow.hero_yaw = atan2(-way.x, -way.z)
		ow.hero.rotation.y = ow.hero_yaw
		ow.cam_yaw = ow.hero_yaw
		ow.mover._cam_done = true
		ow.cam.position = from - way * 3.6 + side * 3.4 + Vector3.UP * 3.2
		ow.cam.look_at(from + way * 6.0 + Vector3.UP * 0.9)
		await bots._ar_frame()
		var ready := k > 30
		for f: Node3D in _foes:
			var v2: Node3D = f.get_child(0)
			v2.set_meta(&"shade", v2.get_meta(&"shade") or load("res://land/heal.gd").foe(v2, level))
			ready = ready and v2.get_meta(&"shade")
		if ready:
			break
	for k in 3:
		await bots._ar_frame()
	await RenderingServer.frame_post_draw


## In a browser on a slow machine nearly all of a frame is its drawing: seven of eight go undrawn, except while a picture is taken.
func _seldom() -> void:
	ow.get_tree().process_frame.connect(func() -> void: RenderingServer.render_loop_enabled = Engine.get_process_frames() % 8 == 0)

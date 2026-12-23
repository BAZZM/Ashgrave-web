extends RefCounted
## ---- The Delf's ledges test (tools/check.js scenario `delf`): `--autoplay=gather --delf-test`. Takes every climb of
## overworld_delf.gd with the real movement code, crosses the walkway, opens the cache on the lookout and falls off it.
## Prints "DELF <name> ok=..." per check and "DELF done". `--delf-shot=N` holds picture N instead (check.js --probe --shots).

var bots
var ow

const DT := 1.0 / 60.0
## Pictures: [camera, looking at, hero, hero's height, hero's turn in degrees], from the ledges' middle.
const SHOTS := [
	[Vector3(-38, 7, 20), Vector3(6, 7, -4), Vector2(-27, 13), 0.0, -80.0],
	[Vector3(-1, 15.5, 14), Vector3(18, 9, -14), Vector2(8, 4), 11.0, -40.0],
	[Vector3(33, 21, 10), Vector3(6, 6, -14), Vector2(24, -3), 16.0, 60.0],
	[Vector3(5.5, 13.5, -4), Vector3(15, 11, -12), Vector2(13, -8), 11.0, 0.0],
]


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("DELF %s ok=%s %s" % [name, ok, kv])


func _at(p: Vector2) -> Vector3:
	return Vector3(Land.DELF.x + p.x, 0, Land.DELF.y + p.y)


## The hero at p (from the ledges' middle), on the ledge whose top is `top` (0: the ground), facing d.
func _put(p: Vector2, top: float, d: Vector2) -> void:
	bots._ar_put(_at(p), atan2(-d.x, -d.y))
	if top > 0.0:
		ow.mover._on = true
		ow.mover._feet = Land.DELF_Y + top
		ow.hero_pos.y = ow.mover._feet


## Run from `from` along d, jump after `run` units (twice when `twice`), and see where the hero comes down.
func _climb(name: String, from: Vector2, top: float, d: Vector2, run_: float, twice: bool, want: float) -> void:
	d = d.normalized()
	var m = ow.mover
	_put(from, top, d)
	var o: Vector3 = ow.hero_pos
	var dir := Vector3(d.x, 0, d.y)
	var t := 0.0
	while (ow.hero_pos - o).dot(dir) < run_ and t < 12.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	var jumped: bool = m.try_jump()
	while m.airborne() and t < 24.0:
		if twice and m._vy <= 0.0:
			m.try_jump()
		var over: float = ow.terrain.top_under(ow.hero_pos.x, ow.hero_pos.z, m._air_y)
		bots._ar_step(DT, Vector2.ZERO if over > Land.DELF_Y + want - 0.1 else Vector2(0, -1))
		t += DT
	bots._ar_step(DT, Vector2.ZERO)
	var up: float = m._feet - Land.DELF_Y
	_say(name, jumped and absf(up - want) < 0.15, "up=%.2f want=%.2f at=%.1f,%.1f" % [up, want, ow.hero_pos.x - Land.DELF.x, ow.hero_pos.z - Land.DELF.y])


func run() -> void:
	Engine.time_scale = 1.0
	if Array(OS.get_cmdline_user_args()).any(func(x: String) -> bool: return x.begins_with("--toff")):
		await (load("res://scripts/toff_bot.gd") as GDScript).new(bots, ow).run()  # the east land's pictures and climbs
		return
	if Array(OS.get_cmdline_user_args()).any(func(x: String) -> bool: return x.begins_with("--salt")):
		await (load("res://scripts/salt_bot.gd") as GDScript).new(bots, ow).run()  # Saltcote's pictures and walks
		return
	if Array(OS.get_cmdline_user_args()).any(func(x: String) -> bool: return x.begins_with("--strid")):
		await (load("res://scripts/strid_bot.gd") as GDScript).new(bots, ow).run()  # the Strid Woods' pictures and climbs
		return
	var mid := _at(Vector2.ZERO)
	bots._ar_put(mid)
	await bots._ar_ready(mid)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--delf-shot="):
			await _shot(int(a.trim_prefix("--delf-shot=")))
			return
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	_climb("first", Vector2(-32, 11.5), 0.0, Vector2(1, 0), 10.0, false, 2.9)
	_climb("second", Vector2(-5, 13), 2.9, Vector2(0, -1), 10.0, false, 6.0)
	_climb("second_double", Vector2(-24, -8), 0.0, Vector2(1, 0), 11.0, true, 6.0)
	_climb("third_double", Vector2(-8, -12), 6.0, Vector2(20, 14), 13.0, true, 11.0)
	_climb("third_sprint", Vector2(-27, 22.5), 0.0, Vector2(39, -11.5), 24.0, false, 11.0)
	_climb("lookout", Vector2(6, 7), 11.0, Vector2(1, 0), 9.0, true, 16.0)
	# Over the walkway on foot, never off it.
	_put(Vector2(13, 6), 11.0, Vector2(0, -1))
	var low := 99.0
	var t := 0.0
	while ow.hero_pos.z > Land.DELF.y - 19.0 and t < 10.0:
		bots._ar_step(DT, Vector2(0, -0.6))
		low = minf(low, ow.mover._feet - Land.DELF_Y)
		t += DT
	_say("walkway", low > 10.9 and t < 10.0, "lowest=%.2f t=%.1f" % [low, t])
	# Under it, on the ground, nothing stops the hero or lifts them.
	_put(Vector2(9.5, -7.5), 0.0, Vector2(1, 0))
	await bots._ar_run(2.5, 60, Vector2(0, -0.6), func() -> bool: return ow.hero_pos.x - Land.DELF.x > 15.5)
	_say("under_walkway", ow.hero_pos.x - Land.DELF.x > 15.0 and not ow.mover.on_top(), "x=%.1f" % (ow.hero_pos.x - Land.DELF.x))
	# The cache: in reach on the lookout, not from the ground, and its ore reaches the bag once.
	var C: Vector3 = (load("res://scripts/overworld_delf.gd") as GDScript).CACHE
	var ore := Run.mat("ember_ore")
	_put(Vector2(C.x - 1.4, C.z), 16.0, Vector2(1, 0))
	bots._ar_step(DT, Vector2.ZERO, true)
	var near: String = ow.near.get("id", "")
	if near == "delf_cache":
		ow.interaction.interact()
	_say("cache", Run.mat("ember_ore") == ore + 3 and "delf_cache" in Run.data.ow_opened, "near=%s ember_ore=%d" % [near, Run.mat("ember_ore") - ore])
	# Off the edge: a fall to the ground, on free ground.
	_put(Vector2(30, 10), 16.0, Vector2(1, 0))
	t = 0.0
	while (ow.mover.on_top() or ow.mover.airborne()) and t < 6.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	_say("fall", not ow.mover.on_top() and not ow.terrain._blocked(ow.hero_pos), "t=%.1f" % t)
	# Off the first ledge onto a foe: a fight opens with part of its posture gone. The same jump from the ground opens none.
	Run.data.tutorial_done = true
	for high in [false, true]:
		var foe: Dictionary = bots._ar_foe(_at(Vector2(-10, 17.0)))
		foe.home = foe.pos
		ow.ents.append(foe)
		_put(Vector2(-10, 13.0) if high else Vector2(-13.5, 17.0), 2.9 if high else 0.0, Vector2(0, 1) if high else Vector2(1, 0))
		var keep: String = ow._bot
		ow._bot = "delftest"
		ow.mover.try_jump()
		t = 0.0
		while ow.mover.airborne() and t < 4.0 and ow.duel == null:
			bots._ar_step(DT, Vector2(0, -1) if Vector2(foe.pos.x - ow.hero_pos.x, foe.pos.z - ow.hero_pos.z).length() > 1.0 else Vector2.ZERO)
			t += DT
		ow._bot = keep
		if high:
			for i in 30:
				await bots._ar_frame()
			var du = ow.duel
			_say("drop_attack", du != null and du.drop > 2.5 and du.e_posture > 0.25 * du.def.break_max, "duel=%s drop=%.2f posture=%.2f" % [du != null,
				du.drop if du != null else 0.0, du.e_posture / du.def.break_max if du != null else 0.0])
		else:
			_say("ground_jump", ow.duel == null, "duel=%s" % (ow.duel != null))
			ow.ents.erase(foe)
			foe.node.queue_free()
	print("DELF done")
	ow.get_tree().quit()


func _shot(n: int) -> void:
	var s: Array = SHOTS[n]
	var d := Vector2.UP.rotated(-deg_to_rad(s[4]))
	_put(s[2], s[3], d)
	bots._ar_step(DT, Vector2.ZERO)
	print("DELF shot %d" % n)
	while true:
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		var o := _at(Vector2.ZERO) + Vector3(0, Land.DELF_Y, 0)
		ow.cam.position = o + s[0]
		ow.cam.look_at(o + s[1])
		ow.cam.fov = 62.0
		await bots._ar_frame()

extends "res://scripts/delf_bot.gd"
## ---- The Cinder Stair in the Ashlands (tools/check.js scenario `cinder`): `--autoplay=gather --delf-test --cinder`.
## As the Delf's test: every climb of overworld_cinder.gd by the real movement code, the gate tops on foot, the hop over
## the burnt gap, the way beneath the gates, the leap to the needle, the cache, a fall and a drop. Prints
## "CINDER <name> ok=..." per check and "CINDER done". `--cinder-shot=N` holds picture N.

const VIEWS := [
	[Vector3(-34, 8, 30), Vector3(2, 7, -2), Vector2(-24, 13), 0.0, 280],
	[Vector3(-13, 8.5, 21), Vector3(10, 6, 6), Vector2(-6, 12), 4.4, 270],
	[Vector3(22, 19, -16), Vector3(-16, 13, -8), Vector2(-3, -8), 13.8, 90],
	[Vector3(-7, 18, -3.5), Vector3(-20, 15.6, -9), Vector2(-18.4, -7.6), 15.4, 90],
]


## On foot along d until `done`, no longer than 10 s. Returns the lowest the feet came.
func _walk(d: Vector2, done: Callable) -> float:
	ow.hero_yaw = atan2(-d.x, -d.y)
	ow.cam_yaw = ow.hero_yaw
	var low := 99.0
	var t := 0.0
	while not done.call() and t < 10.0:
		bots._ar_step(DT, Vector2(0, -0.6))
		low = minf(low, ow.mover._feet - base)
		t += DT
	return low if t < 10.0 else -99.0


func run() -> void:
	middle = Land.CINDER
	base = Land.CINDER_Y
	word = "CINDER"
	shots = VIEWS
	var M := load("res://scripts/overworld_cinder.gd") as GDScript
	var mid := _at(Vector2(-4, 18))
	bots._ar_put(mid)
	await bots._ar_ready(mid)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cinder-shot="):
			await _shot(int(a.trim_prefix("--cinder-shot=")))
			return
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	_climb("stump", Vector2(-28, 12), 0.0, Vector2(1, 0), 6.0, false, 2.2)
	_climb("gates", Vector2(-19.6, 12), 2.2, Vector2(1, 0), 2.6, false, 4.4)
	var low := _walk(Vector2(1, 0), func() -> bool: return ow.hero_pos.x > middle.x - 3.0)
	_say("gate_tops", low > 4.3, "lowest=%.2f" % low)
	_climb("gap", Vector2(-6, 12), 4.4, Vector2(1, 0), 3.9, false, 5.0)
	_climb("step", Vector2(9, 12.2), 5.0, Vector2(1, -0.45), 3.6, false, 7.2)
	_climb("second_step", Vector2(17, 9.6), 7.2, Vector2(0, -1), 3.2, false, 9.4)
	_climb("court", Vector2(16.6, 2.8), 9.4, Vector2(-0.15, -1), 3.0, false, 11.6)
	_climb("fin", Vector2(6, -8), 11.6, Vector2(-1, 0), 4.6, false, 13.8)
	_climb("needle", Vector2(-4, -8), 13.8, Vector2(-1, 0), 7.6, true, 15.4)
	# Beneath the gates on foot, from one end of the first run to the other.
	_put(Vector2(-14.5, 12), 0.0, Vector2(1, 0))
	_walk(Vector2(1, 0), func() -> bool: return ow.hero_pos.x > middle.x - 1.5)
	_say("under", ow.hero_pos.x > middle.x - 1.6 and not ow.mover.on_top(), "x=%.1f" % (ow.hero_pos.x - middle.x))
	var at: Vector3 = M.CACHE
	var ore := Run.mat("ember_ore")
	_put(Vector2(at.x + 1.4, at.z + 0.6), at.y, Vector2(-1, -0.4))
	bots._ar_step(DT, Vector2.ZERO, true)
	var near: String = ow.near.get("id", "")
	if near == M.CACHE_ID:
		ow.interaction.interact()
	_say("cache", Run.mat("ember_ore") == ore + 2 and M.CACHE_ID in Run.data.ow_opened, "near=%s ore=%d" % [near, Run.mat("ember_ore") - ore])
	_put(Vector2(-19.5, -8), 15.4, Vector2(-1, 0))
	var t := 0.0
	while (ow.mover.on_top() or ow.mover.airborne()) and t < 8.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	_say("fall", not ow.mover.on_top() and not ow.terrain._blocked(ow.hero_pos), "t=%.1f" % t)
	# Off the gate tops onto a tender: a fight opens with part of its posture gone.
	Run.data.tutorial_done = true
	var foe: Dictionary = bots._ar_foe(_at(Vector2(-6, 16.2)))
	foe.home = foe.pos
	ow.ents.append(foe)
	_put(Vector2(-6, 12.6), 4.4, Vector2(0, 1))
	var keep: String = ow._bot
	ow._bot = "delftest"
	ow.mover.try_jump()
	t = 0.0
	while ow.mover.airborne() and t < 4.0 and ow.duel == null:
		bots._ar_step(DT, Vector2(0, -1) if Vector2(foe.pos.x - ow.hero_pos.x, foe.pos.z - ow.hero_pos.z).length() > 1.0 else Vector2.ZERO)
		t += DT
	ow._bot = keep
	for i in 30:
		await bots._ar_frame()
	var du = ow.duel
	_say("drop_attack", du != null and du.drop > 4.0 and du.e_posture > 0.25 * du.def.break_max, "duel=%s drop=%.2f" % [du != null, du.drop if du != null else 0.0])
	print("CINDER done")
	ow.get_tree().quit()

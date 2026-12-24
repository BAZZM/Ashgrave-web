extends "res://scripts/delf_bot.gd"
## ---- Gibbet Wood's lookout (tools/check.js scenario `canopy`): `--autoplay=gather --delf-test --canopy`. As the Delf's
## test: every climb of overworld_canopy.gd by the real movement code, both bridges, the cache, the way under, a drop.
## Prints "CANOPY <name> ok=..." per check and "CANOPY done". `--canopy-shot=N` holds picture N.

const VIEWS := [
	[Vector3(4, 9, 33), Vector3(-7, 9, -6), Vector2(-9, 11), 5.6, -90.0],
	[Vector3(-9.5, 10.5, 17.5), Vector3(5, 5, 7), Vector2(-3, 11), 5.6, -90.0],
	[Vector3(-3, 17.5, -21), Vector3(6, 8, 0), Vector2(4, -12), 10.8, -90.0],
	[Vector3(-32, 19.5, -15), Vector3(4, 5, 4), Vector2(-24.5, -10), 15.4, 240.0],
	[Vector3(10, 3.0, 5), Vector3(-6, 7, 2), Vector2(4, 3), 0.0, 90.0],
]


func run() -> void:
	middle = Land.CANOPY
	base = Land.CANOPY_Y
	word = "CANOPY"
	shots = VIEWS
	var C := load("res://scripts/overworld_canopy.gd") as GDScript
	var mid := _at(Vector2(0, 26))
	bots._ar_put(mid)
	await bots._ar_ready(mid)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--canopy-shot="):
			await _shot(int(a.trim_prefix("--canopy-shot=")))
			return
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	_climb("stack", Vector2(-17, 32), 0.0, Vector2(0, -1), 7.5, false, 2.8)
	_climb("first_deck", Vector2(-18.6, 21.6), 2.8, Vector2(0, -1), 3.4, false, 5.6)
	_climb("step", Vector2(3.8, 9.3), 5.6, Vector2(14.7, -4.6), 7.2, false, 8.2)
	_climb("high_deck", Vector2(16.8, 6.2), 8.2, Vector2(-0.1, -1), 5.4, false, 10.8)
	_climb("nest", Vector2(-7.6, -10.2), 10.8, Vector2(-1, 0), 8.6, true, 15.4)
	_climb("sprint", Vector2(16.5, -40), 0.0, Vector2(0, 1), 18.5, false, 10.8)
	# Both bridges on foot, there and never off.
	for b: Array in [["low_bridge", Vector2(-12.2, 11), 5.6, 4.5], ["high_bridge", Vector2(-7.8, -12), 10.8, 10.5]]:
		_put(b[1], b[2], Vector2(1, 0))
		var low := 99.0
		var t := 0.0
		while ow.hero_pos.x < middle.x + b[3] and t < 10.0:
			bots._ar_step(DT, Vector2(0, -0.6))
			low = minf(low, ow.mover._feet - base)
			t += DT
		_say(b[0], low > float(b[2]) - 0.1 and t < 10.0, "lowest=%.2f t=%.1f" % [low, t])
	# Under a deck and a bridge, on the ground, nothing stops the hero or lifts them.
	_put(Vector2(-4, 18), 0.0, Vector2(0, -1))
	await bots._ar_run(6.0, 60, Vector2(0, -0.6), func() -> bool: return ow.hero_pos.z - middle.y < 6.0)
	_say("under", ow.hero_pos.z - middle.y < 6.5 and not ow.mover.on_top(), "z=%.1f" % (ow.hero_pos.z - middle.y))
	var at: Vector3 = C.CACHE
	var iron := Run.mat("iron_ore")
	_put(Vector2(at.x + 1.4, at.z), at.y, Vector2(-1, 0))
	bots._ar_step(DT, Vector2.ZERO, true)
	var near: String = ow.near.get("id", "")
	if near == C.CACHE_ID:
		ow.interaction.interact()
	_say("cache", Run.mat("iron_ore") == iron + 3 and C.CACHE_ID in Run.data.ow_opened, "near=%s iron_ore=%d opened=%s mats=%s" % [near, Run.mat("iron_ore") - iron, Run.data.ow_opened, Run.data.mats])
	_put(Vector2(-24, -9), 15.4, Vector2(0, 1))
	var t2 := 0.0
	while (ow.mover.on_top() or ow.mover.airborne()) and t2 < 8.0:
		bots._ar_step(DT, Vector2(0, -1))
		t2 += DT
	_say("fall", not ow.mover.on_top() and not ow.terrain._blocked(ow.hero_pos), "t=%.1f" % t2)
	# Off the low bridge onto a bandit: a fight opens with part of its posture gone.
	Run.data.tutorial_done = true
	var foe: Dictionary = bots._ar_foe(_at(Vector2(-4, 7.5)))
	foe.home = foe.pos
	ow.ents.append(foe)
	_put(Vector2(-4, 11.0), 5.6, Vector2(0, -1))
	var keep: String = ow._bot
	ow._bot = "delftest"
	ow.mover.try_jump()
	var t3 := 0.0
	while ow.mover.airborne() and t3 < 4.0 and ow.duel == null:
		bots._ar_step(DT, Vector2(0, -1) if Vector2(foe.pos.x - ow.hero_pos.x, foe.pos.z - ow.hero_pos.z).length() > 1.0 else Vector2.ZERO)
		t3 += DT
	ow._bot = keep
	for i in 30:
		await bots._ar_frame()
	var du = ow.duel
	_say("drop_attack", du != null and du.drop > 5.0 and du.e_posture > 0.25 * du.def.break_max, "duel=%s drop=%.2f" % [du != null, du.drop if du != null else 0.0])
	print("CANOPY done")
	ow.get_tree().quit()

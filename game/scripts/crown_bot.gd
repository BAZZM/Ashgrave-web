extends "res://scripts/delf_bot.gd"
## ---- The King's keep in Kingsrubble (tools/check.js scenario `crown`): `--autoplay=gather --delf-test --crown`. As the
## Delf's test: every climb of overworld_crown.gd by the real movement code, the walk up the hall's roof, the gate, the
## cache, a fall and a drop. Prints "CROWN <name> ok=..." per check and "CROWN done". `--crown-shot=N` holds picture N.

const VIEWS := [
	[Vector3(-10, 11, 42), Vector3(-1, 7, -4), Vector2(-14, 17.5), 5.4, -90.0],
	[Vector3(17, 13.5, 1), Vector3(-10, 10.5, -12), Vector2(2, -6), 11.1, 90.0],
	[Vector3(-26, 22, -25), Vector3(4, 5, 4), Vector2(-16, -13.5), 17.5, 220.0],
	[Vector3(-5, 2.2, 29), Vector3(-6, 8.5, -6), Vector2(-4, 23), 0.0, 0.0],
]


func run() -> void:
	middle = Land.CROWN
	base = Land.CROWN_Y
	word = "CROWN"
	shots = VIEWS
	var C := load("res://scripts/overworld_crown.gd") as GDScript
	var mid := _at(Vector2(-4, 26))
	bots._ar_put(mid)
	await bots._ar_ready(mid)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crown-shot="):
			await _shot(int(a.trim_prefix("--crown-shot=")))
			return
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	_climb("rubble", Vector2(-14, 35), 0.0, Vector2(0, -1), 7.5, false, 2.7)
	_climb("wall", Vector2(-14, 24.8), 2.7, Vector2(0, -1), 4.2, false, 5.4)
	_climb("gap", Vector2(-20, 17.5), 5.4, Vector2(1, 0), 12.4, false, 5.4)
	_climb("tower", Vector2(3, 17.5), 5.4, Vector2(1, 0), 10.5, false, 8.1)
	_climb("keep", Vector2(8, -6), 11.1, Vector2(-1, 0), 12.2, false, 13.5)
	_climb("top", Vector2(-9, -6), 13.5, Vector2(-1, -1), 3.4, true, 17.5)
	# From the north tower onto the hall's roof, and up the tiles to the ridge on foot.
	_put(Vector2(23, -9.5), 8.1, Vector2(-1, 0))
	var t := 0.0
	while ow.hero_pos.x > middle.x + 16.6 and t < 4.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	ow.mover.try_jump()
	while ow.mover.airborne() and t < 8.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	var eave: float = ow.mover._feet - base
	ow.hero_yaw = PI  # south, up the slope
	ow.cam_yaw = PI
	t = 0.0
	while ow.hero_pos.z < middle.y - 6.2 and t < 4.0:
		bots._ar_step(DT, Vector2(0, -0.6))
		t += DT
	_say("roof", eave > 8.0 and eave < 10.5 and ow.mover._feet - base > 10.7, "eave=%.2f ridge=%.2f" % [eave, ow.mover._feet - base])
	# In by the gate, on the ground.
	_put(Vector2(-4, 24), 0.0, Vector2(0, -1))
	await bots._ar_run(6.0, 60, Vector2(0, -0.6), func() -> bool: return ow.hero_pos.z - middle.y < 10.0)
	_say("gate", ow.hero_pos.z - middle.y < 10.5 and not ow.mover.on_top(), "z=%.1f" % (ow.hero_pos.z - middle.y))
	var at: Vector3 = C.CACHE
	var ore := Run.mat("ember_ore")
	_put(Vector2(at.x + 1.4, at.z), at.y, Vector2(-1, 0))
	bots._ar_step(DT, Vector2.ZERO, true)
	var near: String = ow.near.get("id", "")
	if near == C.CACHE_ID:
		ow.interaction.interact()
	_say("cache", Run.mat("ember_ore") == ore + 2 and C.CACHE_ID in Run.data.ow_opened, "near=%s ember_ore=%d" % [near, Run.mat("ember_ore") - ore])
	_put(Vector2(-20.5, -15), 17.5, Vector2(-1, 0))
	t = 0.0
	while (ow.mover.on_top() or ow.mover.airborne()) and t < 8.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	_say("fall", not ow.mover.on_top() and not ow.terrain._blocked(ow.hero_pos), "t=%.1f" % t)
	# Off the wall onto a keeper: a fight opens with part of its posture gone.
	Run.data.tutorial_done = true
	var foe: Dictionary = bots._ar_foe(_at(Vector2(4, 13.0)))
	foe.home = foe.pos
	ow.ents.append(foe)
	_put(Vector2(4, 17.5), 5.4, Vector2(0, -1))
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
	_say("drop_attack", du != null and du.drop > 5.0 and du.e_posture > 0.25 * du.def.break_max, "duel=%s drop=%.2f" % [du != null, du.drop if du != null else 0.0])
	print("CROWN done")
	ow.get_tree().quit()

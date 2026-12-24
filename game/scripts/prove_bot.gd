extends "res://scripts/delf_bot.gd"
## ---- The Proving Ground in the Pale Acres (tools/check.js scenario `prove`): `--autoplay=gather --delf-test --prove`.
## As the Delf's test: every climb of overworld_prove.gd by the real movement code, the beam, the gate's roof and the
## plank on foot, the way beneath, the nest, the cache, a fall and a drop. Prints "PROVE <name> ok=..." per check and
## "PROVE done". `--prove-shot=N` holds picture N.

const VIEWS := [
	[Vector3(-30, 7, 26), Vector3(0, 6, -2), Vector2(-20, 12), 0.0, 80.0],
	[Vector3(-9, 7, 16), Vector3(6, 4, 5), Vector2(1, 7.5), 3.6, 90.0],
	[Vector3(17, 12, 10), Vector3(2, 9, -8), Vector2(7.5, 2.5), 7.0, 270.0],
	[Vector3(10, 16.5, -4), Vector3(1, 12.6, -13), Vector2(2, -11.6), 12.4, 200.0],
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
	middle = Land.PROVE
	base = Land.PROVE_Y
	word = "PROVE"
	shots = VIEWS
	var M := load("res://scripts/overworld_prove.gd") as GDScript
	var mid := _at(Vector2(-6, 15))
	bots._ar_put(mid)
	await bots._ar_ready(mid)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--prove-shot="):
			await _shot(int(a.trim_prefix("--prove-shot=")))
			return
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	_climb("first_posts", Vector2(-22, 10), 0.0, Vector2(1, 0), 3.4, false, 1.2)
	_climb("second_posts", Vector2(-16.6, 10.4), 1.2, Vector2(4, -2.5), 0.9, false, 2.0)
	_climb("third_posts", Vector2(-12.6, 7.1), 2.0, Vector2(4, 2.5), 0.9, false, 2.8)
	_climb("fourth_posts", Vector2(-8.6, 10.4), 2.8, Vector2(4, -2.5), 0.9, false, 3.6)
	_put(Vector2(-4, 7.5), 3.6, Vector2(1, 0))
	var low := _walk(Vector2(1, 0), func() -> bool: return ow.hero_pos.x > middle.x + 8.6)
	_say("beam", low > 3.5, "lowest=%.2f at=%.1f,%.1f" % [low, ow.hero_pos.x - middle.x, ow.hero_pos.z - middle.y])
	# Off the deck onto the gate's tiles, up them to the ridge on foot and along it to its west end.
	_put(Vector2(9.4, 8.6), 3.6, Vector2(0, -1))
	for i in 10:
		bots._ar_step(DT, Vector2(0, -1))
	ow.mover.try_jump()
	var t := 0.0
	while ow.mover.airborne() and t < 6.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	var eave: float = ow.mover._feet - base
	_walk(Vector2(0, -1), func() -> bool: return ow.hero_pos.z <= middle.y + 2.6)
	_say("roof", eave > 5.1 and ow.mover._feet - base > 6.8, "eave=%.2f ridge=%.2f" % [eave, ow.mover._feet - base])
	low = _walk(Vector2(-1, 0), func() -> bool: return ow.hero_pos.x < middle.x + 4.1)
	low = minf(low, _walk(Vector2(0, -1), func() -> bool: return ow.hero_pos.z < middle.y - 2.9))
	_say("plank", low > 6.8 and absf(ow.mover._feet - base - 6.9) < 0.1, "lowest=%.2f at=%.1f,%.1f" % [low, ow.hero_pos.x - middle.x, ow.hero_pos.z - middle.y])
	_climb("tree_deck", Vector2(4, 1.4), 6.9, Vector2(0, -1), 3.6, false, 8.6)
	_climb("nest", Vector2(2.5, -4.6), 8.6, Vector2(0, -1), 3.4, true, 12.4)
	# Beneath the deck and through the gate on foot.
	_put(Vector2(9.4, 12), 0.0, Vector2(0, -1))
	_walk(Vector2(0, -1), func() -> bool: return ow.hero_pos.z < middle.y - 1.0)
	_say("under", ow.hero_pos.z < middle.y - 0.9 and not ow.mover.on_top(), "at=%.1f,%.1f" % [ow.hero_pos.x - middle.x, ow.hero_pos.z - middle.y])
	var at: Vector3 = M.CACHE
	var ore := Run.mat("copper_ore")
	var feet := Run.skill_xp("agility")
	Quests._begin("high_prove")  # Warden Isolde's errand waits for this chest
	_put(Vector2(at.x - 1.3, at.z + 0.9), at.y, Vector2(1, -0.6))
	bots._ar_step(DT, Vector2.ZERO, true)
	var near: String = ow.near.get("id", "")
	if near == M.CACHE_ID:
		ow.interaction.interact()
	_say("cache", Run.mat("copper_ore") == ore + 3 and M.CACHE_ID in Run.data.ow_opened and Run.skill_xp("agility") > feet and int(Quests.state("high_prove").step) == 1,
		"near=%s ore=%d agility=+%d quest_step=%d" % [near, Run.mat("copper_ore") - ore, Run.skill_xp("agility") - feet, int(Quests.state("high_prove").step)])
	_put(Vector2(3.6, -12.2), 12.4, Vector2(1, 0))
	t = 0.0
	while (ow.mover.on_top() or ow.mover.airborne()) and t < 8.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	_say("fall", not ow.mover.on_top() and not ow.terrain._blocked(ow.hero_pos), "t=%.1f" % t)
	# Off the deck onto a thrall: a fight opens with part of its posture gone.
	Run.data.tutorial_done = true
	var foe: Dictionary = bots._ar_foe(_at(Vector2(9.4, 13)))
	foe.home = foe.pos
	ow.ents.append(foe)
	_put(Vector2(9.4, 8.8), 3.6, Vector2(0, 1))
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
	_say("drop_attack", du != null and du.drop > 3.0 and du.e_posture > 0.25 * du.def.break_max, "duel=%s drop=%.2f" % [du != null, du.drop if du != null else 0.0])
	print("PROVE done")
	ow.get_tree().quit()

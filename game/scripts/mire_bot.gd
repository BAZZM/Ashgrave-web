extends "res://scripts/delf_bot.gd"
## ---- The drowned hamlet in Mirefen (tools/check.js scenario `mire`): `--autoplay=gather --delf-test --mire`. As the
## Delf's test: every climb of overworld_mire.gd by the real movement code, the roof's ridge, the planks on foot, the way
## under the decks, the cache, a fall and a drop. Prints "MIRE <name> ok=..." per check and "MIRE done". `--mire-shot=N`
## holds picture N.

const VIEWS := [
	[Vector3(39, 9, 20), Vector3(0, 6, -3), Vector2(29, 11), 0.0, 80.0],
	[Vector3(17, 14, -11), Vector3(-9, 8.5, -11), Vector2(8, -13.5), 10.2, 90.0],
	[Vector3(-29, 20.5, 17), Vector3(2, 5, -4), Vector2(-20.5, 7), 15.2, 220.0],
	[Vector3(4, 2.4, 7.5), Vector3(-9, 5.4, -9), Vector2(1, 2.5), 0.0, 40.0],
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
	middle = Land.MIRE
	base = Land.MIRE_Y
	word = "MIRE"
	shots = VIEWS
	var M := load("res://scripts/overworld_mire.gd") as GDScript
	var mid := _at(Vector2(0, 2))
	bots._ar_put(mid)
	await bots._ar_ready(mid)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mire-shot="):
			await _shot(int(a.trim_prefix("--mire-shot=")))
			return
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	_climb("boat", Vector2(34, 8), 0.0, Vector2(-1, 0), 6.0, false, 2.4)
	_climb("landing", Vector2(24.5, 8), 2.4, Vector2(-1, 0), 4.8, false, 4.6)
	_climb("pile", Vector2(13, 11), 4.6, Vector2(0, -1), 3.6, false, 4.9)
	_climb("second_pile", Vector2(13.4, 1.2), 4.9, Vector2(-2.6, -5.4), 1.7, false, 5.4)
	# From the pile onto the thatch, up it to the ridge on foot, along the ridge and down over the plank to the drying deck.
	_put(Vector2(10.4, -3.6), 5.4, Vector2(0, -1))
	for i in 12:
		bots._ar_step(DT, Vector2(0, -1))
	ow.mover.try_jump()
	var t := 0.0
	while ow.mover.airborne() and t < 6.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	var eave: float = ow.mover._feet - base
	_walk(Vector2(0, -1), func() -> bool: return ow.hero_pos.z <= middle.y - 13.4)
	_say("roof", eave > 7.5 and ow.mover._feet - base > 10.0, "eave=%.2f ridge=%.2f" % [eave, ow.mover._feet - base])
	var low := _walk(Vector2(-1, 0), func() -> bool: return ow.hero_pos.x < middle.x - 9.0)
	_say("plank", low > 8.3 and absf(ow.mover._feet - base - 8.4) < 0.1, "lowest=%.2f at=%.1f,%.1f" % [low, ow.hero_pos.x - middle.x, ow.hero_pos.z - middle.y])
	_climb("high_deck", Vector2(-13, -17), 8.4, Vector2(0, 1), 7.2, false, 11.0)
	_climb("loft", Vector2(-11.5, -4), 11.0, Vector2(-1, 1), 4.6, true, 15.2)
	_put(Vector2(11, 10), 4.6, Vector2(-1, 0))
	low = _walk(Vector2(-1, 0), func() -> bool: return ow.hero_pos.x < middle.x + 0.2)
	_say("gangway", low > 4.5, "lowest=%.2f" % low)
	_put(Vector2(-12, -7.5), 0.0, Vector2(0, -1))
	_walk(Vector2(0, -1), func() -> bool: return ow.hero_pos.z < middle.y - 20.0)
	_say("under", ow.hero_pos.z < middle.y - 19.5 and not ow.mover.on_top(), "z=%.1f" % (ow.hero_pos.z - middle.y))
	var at: Vector3 = M.CACHE
	var root := Run.mat("bogroot")
	_put(Vector2(at.x + 1.4, at.z), at.y, Vector2(-1, 0))
	bots._ar_step(DT, Vector2.ZERO, true)
	var near: String = ow.near.get("id", "")
	if near == M.CACHE_ID:
		ow.interaction.interact()
	_say("cache", Run.mat("bogroot") == root + 4 and M.CACHE_ID in Run.data.ow_opened, "near=%s bogroot=%d" % [near, Run.mat("bogroot") - root])
	_put(Vector2(-22, 7), 15.2, Vector2(-1, 0))
	t = 0.0
	while (ow.mover.on_top() or ow.mover.airborne()) and t < 8.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	_say("fall", not ow.mover.on_top() and not ow.terrain._blocked(ow.hero_pos), "t=%.1f" % t)
	# Off the landing onto a wight: a fight opens with part of its posture gone.
	Run.data.tutorial_done = true
	var foe: Dictionary = bots._ar_foe(_at(Vector2(5.5, 5.5)))
	foe.home = foe.pos
	ow.ents.append(foe)
	_put(Vector2(10, 5.5), 4.6, Vector2(-1, 0))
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
	print("MIRE done")
	ow.get_tree().quit()

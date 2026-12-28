extends "res://scripts/scity_bot.gd"
## ---- Pictures of the two cities' three fights (docs/CITIES.md, "The three fights"); delf_bot.gd loads this. `--autoplay=gather --delf-test
## --questfoe=mayor_both,chair_bandit,knocker_up --fight-shot=N` holds picture N, or goes through N,N,N.

## [name, camera, looking at, hero, hero's turn in degrees], heights over the ground below each.
const FIGHT_VIEWS := [
	["mayor", Vector3(416.6, 1.9, 91.6), Vector3(411.0, 1.7, 101.4), Vector2(417.2, 94.6), 40.0],
	["mayor_near", Vector3(414.6, 1.8, 94.3), Vector3(412.8, 1.45, 98.8), Vector2(420.0, 92.0), 40.0],
	["bandits", Vector3(294.6, 1.8, 67.4), Vector3(294.4, 1.25, 74.4), Vector2(300.4, 68.6), 10.0],
	["bandit_near", Vector3(293.0, 1.6, 69.6), Vector3(291.2, 1.1, 73.2), Vector2(297.0, 66.0), 0.0],
	["knocker", Vector3(446.4, 2.0, -66.8), Vector3(453.6, 1.8, -62.4), Vector2(446.8, -64.6), -110.0],
	["knocker_near", Vector3(448.4, 1.7, -65.8), Vector3(451.5, 1.5, -63.5), Vector2(446.0, -61.0), -110.0],
	["chair", Vector3(293.6, 1.7, 77.8), Vector3(296.4, 0.7, 81.0), Vector2(292.0, 80.4), 220.0],
	["rack", Vector3(454.6, 2.0, -58.2), Vector3(459.2, 1.9, -61.4), Vector2(454.0, -60.6), 220.0],
	["hustings", Vector3(409.6, 2.3, 101.2), Vector3(403.6, 1.9, 108.4), Vector2(411.4, 103.4), 140.0],
]


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fight-shot="):
			var list := a.trim_prefix("--fight-shot=").split(",")
			for i in list.size():
				await _photo(FIGHT_VIEWS[int(list[i])], i == list.size() - 1)


func _photo(s: Array, hold: bool) -> void:
	await _go(s[3], deg_to_rad(s[4]))
	ow.hud.visible = false
	var from: Vector3 = s[1]
	var to: Vector3 = s[2]
	from.y += Land.height(from.x, from.z)
	to.y += Land.height(to.x, to.z)
	var t := 0
	while hold or t < 900:
		if t == 600:  # the figures are dressed by now
			print("FIGHTS frame %s" % s[0])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 55.0
		await bots._ar_frame()
		t += 1

extends "res://scripts/tcity_bot.gd"
## ---- Pictures of the cities' odd things (land/gags.gd): `--autoplay=gather --delf-test --gag-shot=N,N,N --gags=all` goes through rows N of its
## ROWS, holds each for `--gag-hold=SECONDS` (default 20) and prints "GAG frame N piece" once it is up. `--gag-back=1.8` stands further off,
## `--gag-turn=40` goes round it, `--gag-high=0.1` looks from lower, `--gag-wide=3` shows more round it. `--gag-test` takes and gives the quests they hang on and prints "GAG done: N ok, N FAIL".

func _say(name: String, ok: bool, kv := "") -> void:
	_good += int(ok)
	_bad += int(not ok)
	print("GAG %s %s %s" % [name, "ok" if ok else "FAIL", kv])


func _arg(key: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key):
			return a.trim_prefix(key)
	return other


func run() -> void:
	var G: GDScript = load("res://land/gags.gd")
	if "--gag-test" in OS.get_cmdline_user_args():
		await _states(G)
		print("GAG done: %d ok, %d FAIL" % [_good, _bad])
		ow.get_tree().quit()
		return
	for n in _arg("--gag-shot=", "0").split(","):
		await _show(G, int(n))
	print("GAG shots done")


func _show(G: GDScript, n: int) -> void:
	var r: Array = G.ROWS[n]
	var at: Transform3D = G.spot(r)
	var box: AABB = at * (load("res://scripts/overworld_spots.gd") as GDScript).drawn_mesh(r[0]).get_aabb()
	var mid := box.get_center()
	var away := maxf(5.6, box.get_longest_axis_size() * 1.7) * float(_arg("--gag-back=", "1"))  # nearer than 4.6 m the land thins out before the lens
	var side := at.basis.rotated(Vector3.UP, deg_to_rad(28.0 + float(_arg("--gag-turn=", "0")))) * Vector3(0, float(_arg("--gag-high=", "0.45")), 1).normalized()
	var off := Vector2(side.x, side.z).normalized() * (away + 3.0)
	await _go(Vector2(r[1], r[2]) + off, atan2(off.x, off.y))
	for i in 20:
		bots._ar_step(DT, Vector2.ZERO)
	_no_foes()
	ow.hud.visible = false
	ow.hero.visible = false
	var till := Time.get_ticks_msec() + int(float(_arg("--gag-hold=", "20")) * 1000.0)
	var t := 0
	while Time.get_ticks_msec() < till:
		t += 1
		if t == 15:
			if n == 12:
				for z in range(-2, 12):
					var row := ""
					for x in range(376, 392):
						row += "~" if Land.is_water(x, z) else "x" if ow.terrain._blocked(Vector3(x, 0, z)) else "."
					print("GAG z=%d %s" % [z, row])
			print("GAG frame %d %s ground=%.2f foot=%.2f" % [n, r[0], Land.height(r[1], r[2]), box.position.y])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = mid + side * away
		ow.cam.look_at(mid)
		ow.cam.fov = rad_to_deg(2.0 * atan(maxf(0.9, box.get_longest_axis_size()) * float(_arg("--gag-wide=", "1")) / away))
		await bots._ar_frame()


## Each thing is there when its quest says so and not otherwise, in a chunk that stands and in one built after.
func _states(G: GDScript) -> void:
	Run.no_save = true
	Run.data.quests = {}
	Run.data.flags.erase("city_charter")
	for later: bool in [false, true]:
		for r: Array in G.ROWS:
			await _go(Vector2(r[1], r[2]) + Vector2(4, 0))
			var want: bool = r[5] == "" or String(r[5]).begins_with("!") != later
			_say("%s_%s" % [r[0], "after" if later else "before"], _there(G, r) == want, "want=%s" % want)
			if not later and r[5] != "":
				_set_done(r[5], true)
				await bots._ar_frame()
				await bots._ar_frame()
				_say("%s_live" % r[0], _there(G, r) != want)
				_set_done(r[5], false)
				await bots._ar_frame()
				await bots._ar_frame()
				_say("%s_back" % r[0], _there(G, r) == want)
		for r: Array in G.ROWS:
			_set_done(r[5], true)


func _set_done(c: String, on: bool) -> void:
	if c.begins_with("flag:"):
		Run.data.flags[c.get_slice(":", 1).get_slice("=", 0)] = c.get_slice("=", 1) if on else "toffley"
	elif c != "":
		var id := c.get_slice("quest:", 1)
		if on:
			Run.data.quests[id] = {"step": 9, "count": 0, "done": true}
		else:
			Run.data.quests.erase(id)
	Quests.touch()


func _there(G: GDScript, r: Array) -> bool:
	var mesh: Mesh = (load("res://scripts/overworld_spots.gd") as GDScript).drawn_mesh(r[0])
	for ch: Dictionary in ow._chunks.values():
		for n: Node in ch.root.get_children():
			if n is MeshInstance3D and (n as MeshInstance3D).mesh == mesh and not n.is_queued_for_deletion() and (n as Node3D).position.distance_to(G.spot(r).origin) < 1.0:
				return true
	return false

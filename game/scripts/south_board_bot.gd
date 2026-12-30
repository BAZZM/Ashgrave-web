extends "res://scripts/hcity_bot.gd"
## ---- The south's two best-times boards (south_board.gd; tools/check.js scenario `south-board`): `--autoplay=gather --delf-test
## --hcity-board=a|b`. Player a leaves both times with the relay; player b comes later and finds them on each board, beside their own and
## the locals'. Prints "SBOARD <name> ok=" and "SBOARD done". `--hcity-board=show:flock` or `show:paper` stands before a filled board.

func _row(name: String, ok: bool, kv := "") -> void:
	print("SBOARD %s ok=%s %s" % [name, ok, kv])


func _until(done: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end and not done.call():
		_no_foes()
		await ow.get_tree().process_frame
	return done.call()


## Stands the hero `out` metres before a game's board and gives the board.
func _at_board(of: String, out: float) -> Node3D:
	var b: Dictionary = (load("res://scripts/south_board.gd") as GDScript).BOARDS[of]
	await _go(b.at + Vector2(sin(b.yaw), cos(b.yaw)) * out, b.yaw)
	var found := [null]
	await _until(func() -> bool:
		for n in ow.get_children():
			if n.get("board") != null and n.get("board").get("game") == of:
				found[0] = n.board
		return found[0] != null, 20.0)
	return found[0]


func _heard(id: String, row: Dictionary) -> void:
	row.merge({"a": 0.0, "b": 0.0})
	Online._incoming(Online.WORLD + "/t/" + id, row, 0)


func run() -> void:
	var who := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hcity-board="):
			who = a.trim_prefix("--hcity-board=")
	if who == "a":
		Run.data["flock"] = {"best": 52.5, "paid": 0}
		Run.data["paper"] = {"best": 31.4, "paid": 0, "rounds": 1, "sheet": 0}
		Run.data["butts"] = {"best": 61, "paid": 0}
		var b := await _at_board("flock", 2.4)
		await _until(func() -> bool: return Online.connected, 30.0)
		await _until(func() -> bool: return b._shared > 60.0, 30.0)
		_row("sent", b._shared > 60.0, "name=%s" % Online.my_name)
		await _until(func() -> bool: return false, 2.0)
		print("SBOARD done")
		return
	if who.begins_with("show:"):
		var of := who.trim_prefix("show:")
		Run.data[of] = {"best": 47.3, "paid": 0, "rounds": 1, "sheet": 0}
		_heard("x1", {"n": "Kunai Kev", "f": 39.2, "p": 17.9})
		_heard("x2", {"n": "Doris", "f": 66.0, "p": 44.0})
		await _at_board(of, 3.4)
		print("SBOARD show")
		while true:
			_no_foes()
			ow.sky._day = 0.25
			ow.look_cool = 9.0
			await bots._ar_frame()
	await _until(func() -> bool: return not Online.times.is_empty(), 30.0)
	_heard("cheat", {"n": "Cheat", "f": 0.5, "p": 0.5})
	_heard("slow", {"n": "Slow", "f": 900.0, "p": 900.0})
	_heard("old", {"n": "Old build", "y": 12})
	for of: String in ["flock", "paper"]:
		Run.data[of] = {"best": 60.0, "paid": 0, "rounds": 1, "sheet": 0}
		var want := 4 if of == "flock" else 5
		var b := await _at_board(of, 1.3)
		await _until(func() -> bool: return b.heard().size() > 0, 5.0)
		var rows: Array = b.table()
		var names := ", ".join(rows.map(func(r: Array) -> String: return "%s %.1f" % [r[0], r[1]]))
		var theirs: Array = rows.filter(func(r: Array) -> bool: return not r[2] in ["me", "local"])
		_row(of + "_heard", rows.size() == 7 and theirs.size() == 1 and is_equal_approx(theirs[0][1], 52.5 if of == "flock" else 31.4), names)
		_row(of + "_mine", b._place(rows) == want - 1, "place=%d" % (b._place(rows) + 1))
		_row(of + "_chalked", b._names.text.contains(str(theirs[0][0]).left(14)) and b._bar.visible and b._times.text.contains("1:00.0"), b._times.text.replace("\n", " | "))
		await _until(func() -> bool:
			bots._ar_step(DT, Vector2.ZERO, true)
			return ow.near.get("id", "") == of + "_board", 3.0)
		var near: String = ow.near.get("id", "")
		if near == of + "_board":
			ow.interaction.interact()
		_row(of + "_read", near == of + "_board" and str(Run.captions[-1]).contains("you stand %d of 7" % want) and str(Run.captions[-1]).contains("1 other "), "near=%s %s" % [near, Run.captions[-1] if not Run.captions.is_empty() else ""])
	_row("others_too", Online.times.values().any(func(t: Dictionary) -> bool: return int(t.y) == 61))
	print("SBOARD done")

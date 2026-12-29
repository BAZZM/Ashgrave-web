extends RefCounted
## ---- The archery ground's best-scores board (tools/check.js scenario `butts-board`): `--autoplay=gather --shots-test --butts-board=a|b`.
## Player a shoots a round and leaves the score with the relay; player b comes later and finds it. Prints "BOARD <name> ok=" and "BOARD done".
## `--butts-board=show` stands before a filled board for a picture.

var bot  # shots_bot.gd
var ow
var b


func _init(shots_bot) -> void:
	bot = shots_bot
	ow = bot.ow


func _say(name: String, ok: bool, kv := "") -> void:
	print("BOARD %s ok=%s %s" % [name, ok, kv])


func run(who: String) -> void:
	await bot._put(Vector3(-32, 0, -49))
	await bot._until(func(): return bot.s.butts != null and bot.s.butts._root != null, 5.0)
	b = bot.s.butts
	var board: Node3D = b.board
	if who == "a":
		Run.data["nab_race"] = {"best": 29.0, "beat": []}
		await bot._until(func(): return Online.connected, 30.0)
		b.round_ = {"t": 1.0, "had": Run.mat("arrow"), "first": bot.s.loosed - 6, "score": 88, "nigel": 0, "stuck": []}
		await bot._until(func(): return board._shared > 60.0, 30.0)
		_say("sent", board._shared > 60.0 and int(b.save().best) == 88, "name=%s" % Online.my_name)
		await bot._until(func(): return false, 2.0)
		print("BOARD done")
		return
	b.save().best = 40
	if who == "show":
		b.save().best = 74
		for q: Array in [["x1", "Kunai Kev", 126], ["x2", "Doris", 81], ["x3", "Moss", 45]]:
			Online._incoming(Online.WORLD + "/t/" + q[0], {"n": q[1], "a": 0.0, "b": 0.0, "y": q[2]}, 0)
		var to: Vector3 = b.at(board.AT.x, board.AT.y) + Vector3(sin(board.YAW), 0, cos(board.YAW)) * 2.6 + Vector3(-0.9, 0, 1.6)
		await bot._put(to)
		ow.cam_yaw = board.YAW
		ow.look_cool = 1e9
		print("BOARD show")
		return
	await bot._until(func(): return not Online.times.is_empty(), 30.0)
	Online._incoming(Online.WORLD + "/t/cheat", {"n": "Cheat", "a": 0.0, "b": 0.0, "y": 900}, 0)
	Online._incoming(Online.WORLD + "/t/old", {"n": "Old build", "a": 31.0, "b": 0.0}, 0)
	await bot._until(func(): return board.heard().size() > 0, 5.0)
	var rows: Array = board.table()
	var names := rows.map(func(r: Array) -> String: return "%s %d" % [r[0], r[1]])
	_say("heard", rows.size() == 7 and rows[1][1] == 88 and not (rows[1][2] in ["me", "straw"]), ", ".join(names))
	_say("mine", rows[3][2] == "me" and rows[3][1] == 40)
	_say("no_cheat", not "Cheat 900" in names and board.heard().size() == 1)
	_say("race_too", Online.times.values().any(func(t: Dictionary) -> bool: return float(t.a) == 29.0 and int(t.y) == 88))
	_say("chalked", board._names.text.contains(str(rows[1][0]).left(14)) and board._bar.visible, board._names.text.replace("\n", " | "))
	await bot._put(b.at(board.AT.x + 1.6, board.AT.y - 0.8))
	ow.interaction._check_surroundings(0.0)
	var near: String = ow.near.get("id", "")
	if near == "butts_board":
		ow.interaction.interact()
	_say("read", near == "butts_board" and str(Run.captions[-1]).contains("you stand 4 of 7") and str(Run.captions[-1]).contains("1 other archer "), "near=%s %s" % [near, Run.captions[-1]])
	print("BOARD done")

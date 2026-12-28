extends "res://scripts/elflamp_bot.gd"
## ---- Nance's posts (docs/NANCE.md, survey.gd, map_notes.gd), loaded by map_bot.gd: `--autoplay=gather --map-test` with
## `--survey-test`: every post can be stood at and read, what is written is saved, shown, paid once and can be changed, her
## drawings are on the map and open their slip, and the last one brings the X and the tin. Prints "SURVEY <name> ok=..." and
## "SURVEY done". `--survey-spots` looks round each post of the table for the nearest free spot on the built land and prints
## the rows. `--survey-shot=ID,answered` stands by a post and holds the picture (MAP_OUT as map_bot.gd).

const Notes := preload("res://scripts/map_notes.gd")


func _say(name: String, ok: bool, kv := "") -> void:
	print("SURVEY %s ok=%s %s" % [name, ok, kv])


func run() -> void:
	Engine.time_scale = 1.0
	while ow.survey == null:
		await bots._ar_frame()
	for a in OS.get_cmdline_user_args():
		if a == "--survey-spots":
			await _spots()
			return
		if a.begins_with("--survey-shot="):
			var part := a.trim_prefix("--survey-shot=").split(",")
			await _by_post(part[0], int(part[1]))
			return
	await _posts()
	await _map()
	await _hoard()
	await ow.get_tree().create_timer(1.5).timeout
	print("SURVEY done")
	ow.get_tree().quit()


func _spots() -> void:
	var rows := []
	for q: Array in ow.survey.POSTS + [["hoard", ow.survey.HOARD.x, ow.survey.HOARD.y, 0]]:
		var want := Vector2(q[1], q[2])
		await _go(want)
		for k: Vector2i in ow._chunks:
			ow._chunks[k].obstacles = ow._chunks[k].obstacles.filter(func(o: Vector3) -> bool: return not is_equal_approx(o.z, 0.42))
		var got := Vector2.INF
		for i in 900:
			var p := want + Vector2.from_angle(i * 2.4) * sqrt(i) * 0.8
			if _open(p):
				got = p
				break
		rows.append([q[0], snappedf(got.x, 0.1), snappedf(got.y, 0.1), q[3]])
		print("SURVEY spot %s moved=%.1f" % [rows[-1], got.distance_to(want)])
	ow.get_tree().quit()


func _by_post(id: String, told: int) -> void:
	for q: Array in ow.survey.POSTS:
		if q[0] == id:
			if told >= 0:
				Run.data["survey"] = {id: told}
			var t := deg_to_rad(q[3])
			var p := Vector2(q[1], q[2]) + Vector2(sin(t + 0.7), cos(t + 0.7)) * 1.9
			await _go(p, t + 0.1)
			ow.survey._spot = Vector2.INF
	for i in 40:
		if told >= 0 and i > 5:
			# Beside the hero, looking at the post.
			ow.hud.visible = false
			ow.mover._cam_done = true
			var side := Vector3(cos(ow.cam_yaw), 0, -sin(ow.cam_yaw))
			ow.cam.position = ow.hero_pos + side * 3.2 + Vector3(0, 1.9, 0) + Vector3(sin(ow.cam_yaw), 0, cos(ow.cam_yaw)) * 1.6
			ow.cam.look_at(ow.hero_pos - side * 0.6 - Vector3(sin(ow.cam_yaw), 0, cos(ow.cam_yaw)) * 1.2 + Vector3(0, 1.2, 0))
		await ow.get_tree().process_frame
	if OS.get_environment("MAP_OUT") != "":
		ow.get_viewport().get_texture().get_image().save_png(OS.get_environment("MAP_OUT"))
	print("MAP shot")


## Read the post by the hero through the HUD, and give answer `pick`; what was said, line by line.
func _read(pick: int) -> Array:
	var hud: WorldHud = ow.hud
	var said := []
	ow.interact()
	for i in 12:
		await ow.get_tree().process_frame
		if hud.screen != "talk":
			break
		said.append_array(hud._talk.lines.slice(hud._talk.i, hud._talk.i + 1))
		var last: bool = hud._talk.i >= hud._talk.lines.size() - 1
		if last and not hud._talk.choices.is_empty():
			for c: Array in hud._talk.choices:
				if hud.text_width(c[0], 19) > 426.0:
					print("SURVEY too long: %s" % c[0])
					said.append("TOO LONG")
			hud.talker.press(hud.choice_center(pick))
		else:
			hud.talker.press(hud.talker.panel().get_center())
	return said


## What the hero could use here, asked as the game asks every frame.
func _look() -> void:
	ow.survey.frame(0.1)
	bots._ar_surr = true  # the bot holds this check off while it drives
	ow.interaction._check_surroundings(0.0)
	bots._ar_surr = false


func _posts() -> void:
	Run.data.erase("survey")
	Run.data.flags.erase("nance_hoard")
	var bad := []
	var gold := int(Run.data.gold)
	var i := 0
	for q: Array in ow.survey.POSTS:
		var p := Vector2(q[1], q[2])
		await _go(p + Vector2(0, 1.7), 0.0)
		if not _open_round(p):
			bad.append("%s stands in something" % q[0])
		_look()
		if ow.near.get("type", "") != "survey" or ow.near.id != q[0] or ow.prompt() != "READ":
			bad.append("%s cannot be read: %s" % [q[0], ow.near.get("id", "nothing")])
			continue
		var said := await _read(i % 3)
		if ow.survey.answer_of(q[0]) != i % 3 or said.size() < 4 or "TOO LONG" in said:
			bad.append("%s said %s" % [q[0], said])
		i += 1
	_say("posts", bad.is_empty() and ow.survey.finished(), "bad=%s" % [bad])
	_say("paid", int(Run.data.gold) - gold == ow.survey.PAY * ow.survey.POSTS.size(), "garlic=%d" % (int(Run.data.gold) - gold))
	# Another answer: kept, not paid.
	gold = int(Run.data.gold)
	var one: Array = ow.survey.POSTS[-1]
	await _read(1)  # "Write something else", then the second answer
	_say("again", ow.survey.answer_of(one[0]) == 1 and int(Run.data.gold) == gold and ow.survey.count() == ow.survey.POSTS.size(), "now=%d" % ow.survey.answer_of(one[0]))


## Nothing but the post itself within reach of a hero who walks round it.
func _open_round(p: Vector2) -> bool:
	var free := 0
	for i in 12:
		var q := p + Vector2.from_angle(TAU * i / 12.0) * 1.3
		free += 0 if ow.terrain._blocked(Vector3(q.x, 0, q.y)) else 1
	return free >= 9


func _map() -> void:
	var hud: WorldHud = ow.hud
	Run.data.survey.erase("dragon")
	hud.open("map")
	for i in 200:
		await ow.get_tree().process_frame
		if hud.map.notes != null and hud.map.notes.sheet != null:
			break
	var notes: Variant = hud.map.notes
	if notes == null or notes.sheet == null:
		_say("drawn", false, "no sheet")
		return
	var at: Vector2 = Notes.NOTES.dragon.at
	hud.map.look(at, 3.0)
	await ow.get_tree().process_frame
	var pin: Vector2 = hud.map.Mini.pin
	hud._press(0, hud.map._map_point(at.x, at.y))
	await ow.get_tree().process_frame
	var up: bool = notes.pick == "dragon" and hud.map.Mini.pin == pin
	var inside: bool = Notes.NOTES.keys().all(func(id: String) -> bool: return Notes.NOTES[id].at.distance_to(Notes.NOTES.dragon.at) == 0.0 or Notes.NOTES[id].at.distance_to(at) > 40.0)
	_say("drawn", up and inside and Notes.NOTES.size() == ow.survey.POSTS.size() and Notes.CELLS.size() == 22, "pick=%s size=%s" % [notes.pick, notes.sheet.get_size()])
	var said: String = notes._credit()
	hud.screen = ""
	await ow.get_tree().process_frame
	_say("closed", notes.sheet == null and said.contains("14 of 15"), said)
	Run.data.survey["dragon"] = 0.0  # as the browser gives it back
	_say("credit", ow.survey.answer_of("dragon") == 0 and notes._credit().begins_with("Argued"), notes._credit())


func _hoard() -> void:
	var gold := int(Run.data.gold)
	var p: Vector2 = ow.survey.HOARD
	await _go(p + Vector2(0, 1.6), 0.0)
	ow.survey._spot = Vector2.INF
	_look()
	var ask: String = ow.prompt()
	await _read(0)
	_look()
	_say("hoard", ask == "DIG" and int(Run.data.gold) == gold + ow.survey.PAY_HOARD and ow.near.get("type", "") != "survey_x", "ask=%s garlic=%d" % [ask, int(Run.data.gold) - gold])

extends "res://scripts/edge_bot.gd"
## ---- The paper round of Howarth's street (docs/CITIES.md, "The paper round", paper_round.gd), with the Edge's moves (edge_bot.gd);
## delf_bot.gd loads this. `--autoplay=gather --delf-test --paper-test`: the hero walks up to the stand and plays it with the stick and
## the use button alone, in real frames: a miss picked up again, handing back, walking off, a window, running out of time, a whole round
## and its prizes, the cat and the three quests. Prints "PAPER <name> ok=" and "PAPER done". `--paper-shot=N` holds picture N.

## [name, camera, looking at, hero, his turn in degrees, what goes on], heights over the ground under each.
const PAPER_PICS := [
	["stand", Vector3(290.4, 2.2, 305.8), Vector3(286.4, 1.4, 303.2), Vector2(288.0, 301.6), 60.0, "idle"],
	["street", Vector3(300.0, 4.6, 309.5), Vector3(300.0, 0.5, 290.0), Vector2(300.0, 303.0), 20.0, "throw"],
	["mat", Vector3(299.4, 1.9, 288.6), Vector3(305.2, 0.8, 293.4), Vector2(300.6, 296.5), -60.0, "cat"],
	["down", Vector3(300.0, 5.0, 268.0), Vector3(300.0, 0.0, 290.0), Vector2(300.0, 275.0), 180.0, "served"],
	["play", Vector3.ZERO, Vector3.ZERO, Vector2(299.6, 297.6), -52.0, "play"],
	["flight", Vector3(304.4, 2.6, 304.4), Vector3(297.6, 1.3, 297.6), Vector2(301.4, 298.8), 65.0, "throw"],
	["shop", Vector3(300.4, 2.0, 288.4), Vector3(294.6, 1.0, 287.6), Vector2(299.0, 292.5), 50.0, "served"],
]

var p: Node3D


func _say(name: String, ok: bool, kv := "") -> void:
	print("PAPER %s ok=%s %s" % [name, ok, kv])


func _until(done: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs and not done.call():
		await ow.get_tree().process_frame
		t += minf(ow.get_process_delta_time(), 0.25)
	return done.call()


func _stand_at(at: Vector2, face := Vector2.ZERO) -> void:
	ow.stick = Vector2.ZERO
	ow.hero_pos = Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
	ow.mover.reset_motion()
	if face != Vector2.ZERO:
		ow.hero_yaw = atan2(-face.x, -face.y)
		ow.cam_yaw = ow.hero_yaw
	await _until(func() -> bool: return false, 0.35)


## One frame of the stick held toward `to`; the distance left.
func _toward(to: Vector2, stick := 1.0) -> float:
	var v := to - Vector2(ow.hero_pos.x, ow.hero_pos.z)
	ow.look_cool = 9.0
	ow.cam_yaw = atan2(-v.x, -v.y)
	ow.stick = Vector2(0, -stick)
	await ow.get_tree().process_frame
	return v.length()


func _walk_to(to: Vector2, secs := 12.0, near := 0.9, stick := 1.0) -> bool:
	var t := 0.0
	while t < secs:
		if await _toward(to, stick) < near:
			ow.stick = Vector2.ZERO
			return true
		t += ow.get_process_delta_time()
	ow.stick = Vector2.ZERO
	return false


func _press(id: String) -> bool:
	await _until(func() -> bool: return ow.near.get("id", "") == id, 1.5)
	if ow.near.get("id", "") != id:
		return false
	ow.interaction.interact()
	return true


func _give(id: String) -> void:
	Run.data.quests[id] = {"step": 0, "count": 0, "done": false}
	Quests.touch()


func _step(id: String) -> int:
	return int(Quests.state(id).step)


## A whole round, as somebody would run it: down the hill, back up it, throwing at whatever door the ring takes hold of.
## `slow`: somebody new to it, who stops to throw.
func _round(slow := false) -> void:
	for k in 3:  # a busy machine can miss the prompt: it is seconds of the clock that _press waits
		await _walk_to(Vector2(288.4, 301.6), 6.0, 1.0)
		if await _press("paper_stack") and p.running:
			break
	var way := [Vector2(296, 301), Vector2(301, 309), Vector2(299.6, 300), Vector2(299.6, 270)]
	var sent := {}
	var i := 0
	while p.running:
		var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if i < way.size():
			if await _toward(way[i], 0.7 if slow else 1.0) < 1.6:
				i += 1
		else:
			# What was missed: up to the door, facing it. The cat: straight at her.
			var to := -1
			for d: int in p._doors:
				if not p.served.has(d) and (to < 0 or p.mat(d).distance_to(ow.hero_pos) < p.mat(to).distance_to(ow.hero_pos)):
					to = d
			if to < 0:
				await ow.get_tree().process_frame
				continue
			var m: Vector3 = p.mat(to)
			var spot := Vector2(m.x, m.z)
			var cat: bool = p.cat.at == to
			if not cat and here.distance_to(spot) > 3.0 and p.bag > 0 or cat:
				await _toward(spot if absf(here.y - spot.y) < 2.5 else Vector2(300.0, spot.y), 1.0)  # clear of the lamp posts
			else:
				ow.stick = Vector2.ZERO
				ow.hero_yaw = atan2(-(spot - here).x, -(spot - here).y)
				await ow.get_tree().process_frame
			if p.bag <= 0:
				for r: Dictionary in p.down:
					if not r.has("kept"):
						await _toward(Vector2(r.p.x, r.p.z), 1.0)
						break
		if not p.running:
			break
		var a: Dictionary = p.aim()
		if a.door >= 0 and p.cat.at != a.door and p.t - float(sent.get(a.door, -9.0)) > 1.6 and ow.near.get("id", "") == "paper_throw":
			sent[a.door] = p.t
			if slow:
				ow.stick = Vector2.ZERO
				await _until(func() -> bool: return false, 0.8)
			ow.interaction.interact()
	ow.stick = Vector2.ZERO


func run() -> void:
	Run.data.settings["hints_off"] = true
	await _go(Vector2(288.2, 301.9), PI * 0.5)
	await _until(func() -> bool: return ow.get_node_or_null("PaperRound") != null, 8.0)
	p = ow.get_node_or_null("PaperRound")
	_no_foes()
	bots._ar_on = false  # from here on the land runs as it does for a player
	ow._bot = ""
	Engine.time_scale = 1.0
	Run.data.tutorial_done = true
	if p == null:
		_say("built", false)
		print("PAPER done")
		return
	await _until(func() -> bool: return p._root != null and not p._stack_e.is_empty(), 6.0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--paper-shot="):
			await _shot(PAPER_PICS[int(a.trim_prefix("--paper-shot="))])
			return
	await _test()  # it ends in a duel, and the page stays as it is: leaving it now trips the page's own sound
	print("PAPER done")


func _test() -> void:
	Quests.road(true)
	Run.data.erase("paper")
	for id: String in ["a1_stair", "city_how_edition"]:
		Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	for id: String in ["city_paper_round", "city_paper_cat", "city_paper_ten"]:
		Run.data.quests.erase(id)
	Quests.touch()
	await _until(func() -> bool: return ow.near.get("id", "") == "paper_stack", 3.0)
	_say("built", ow.near.get("id", "") == "paper_stack" and ow.interaction.prompt() == "DELIVER" and Quests.offerable("city_paper_round"), "near=%s prompt=%s" % [ow.near.get("id", ""), ow.interaction.prompt()])
	# Out, with a satchel. A paper thrown at nothing lies there, and is picked up by walking over it.
	_give("city_paper_round")
	await _press("paper_stack")
	await _until(func() -> bool: return ow.near.get("id", "") == "paper_throw", 1.0)
	_say("start", p.running and p.bag == p.PAPERS and p.left() == 9 and ow.get_meta("racing", false) and p._satchel != null and ow.interaction.prompt() == "THROW" and (ow.get_meta("race_marks") as Array).size() == 9, "bag=%d prompt=%s" % [p.bag, ow.interaction.prompt()])
	await _stand_at(Vector2(283.0, 299.6), Vector2(0, 1))
	var to: Vector3 = p.aim().at
	await _press("paper_throw")
	await _until(func() -> bool: return not p.down.is_empty(), 3.0)
	var lies: bool = p.down.size() == 1 and p.bag == p.PAPERS - 1
	var off := 99.0
	if lies:
		off = Vector2(p.down[0].p.x - to.x, p.down[0].p.z - to.z).length()
		await _walk_to(Vector2(p.down[0].p.x, p.down[0].p.z), 8.0, 0.6)
		await _until(func() -> bool: return p.down.is_empty(), 1.0)
	_say("miss", lies and off < 2.6 and p.down.is_empty() and p.bag == p.PAPERS, "off=%.1f bag=%d" % [off, p.bag])
	# Handed back at the stand.
	await _stand_at(Vector2(293.0, 301.0))
	await _walk_to(Vector2(287.6, 302.1), 5.0, 0.6)
	await _until(func() -> bool: return ow.near.get("id", "") == "paper_stack", 1.0)
	var verb: String = ow.interaction.prompt()
	await _press("paper_stack")
	await _until(func() -> bool: return false, 0.2)
	_say("back", verb == "HAND BACK" and _clean() and float(p.save().best) == 0.0 and ow.interaction.prompt() == "DELIVER", "verb=%s" % verb)
	# Walked off, and called away.
	await _press("paper_stack")
	var on: bool = p.running
	await _go(Vector2(372.0, 300.0))
	await _until(func() -> bool: return not p.running, 1.0)
	_say("walk_off", on and _clean() and ow.near.get("id", "") != "paper_throw", "why=%s" % p.last.get("why", ""))
	await _go(Vector2(288.2, 301.9))
	await _press("paper_stack")
	on = p.running
	ow._leaving = true
	await _until(func() -> bool: return not p.running, 1.0)
	ow._leaving = false
	_say("called_away", on and _clean())
	# Through a window it is gone; with too few left for the doors, the round is lost. So it is when the time is out.
	await _press("paper_stack")
	await _stand_at(Vector2(300.0, 291.5), Vector2(-1, 0))
	var house: Array = p.DOORS[3]
	var from := Vector3(299.0, ow.hero_pos.y + 1.5, float(house[1]) - 1.5)
	p.bag -= 1
	p._launch(from, Vector3(-13.0, 3.8, 0.0))
	await _until(func() -> bool: return p.flying.is_empty(), 2.0)
	var gone: bool = p.down.is_empty() and p.served.is_empty() and p.bag == p.PAPERS - 1
	p.bag = 8
	await _until(func() -> bool: return not p.running, 1.0)
	_say("window", gone and _clean() and str(p.last.why).begins_with("Not enough"), "gone=%s why=%s" % [gone, p.last.why])
	await _stand_at(Vector2(288.2, 301.9))
	await _press("paper_stack")
	p.t = p.LIMIT - 0.3
	await _until(func() -> bool: return not p.running, 2.0)
	_say("late", _clean() and str(p.last.why).begins_with("Midnight") and int(p.save().paid) == 0 and _step("city_paper_round") == 0)
	# The cat sends back what lands on her mat; a stroll does not move her, a run does, and then the mat is as good as any.
	_give("city_paper_cat")
	await _press("paper_stack")
	var at: int = p.cat.at
	var m: Vector3 = p.mat(at)
	var out := Vector2(float(p.DOORS[at][2]), 0)
	await _stand_at(Vector2(m.x, m.z) + out * 6.0, -out)
	await _press("paper_throw")
	await _until(func() -> bool: return not p.down.is_empty(), 3.0)
	var batted: bool = p.served.is_empty() and p.down.size() == 1 and p.cat.at == at
	await _walk_to(Vector2(m.x, m.z) + out * 2.6, 6.0, 0.7, 0.5)
	var sat: bool = p.cat.at == at
	await _stand_at(Vector2(m.x, m.z) + out * 8.5, -out)
	await _walk_to(Vector2(m.x, m.z), 4.0, 2.4)
	var went: bool = p.cat.at != at and p.cat.from == at
	await _stand_at(Vector2(m.x, m.z) + out * 5.0, -out)
	await _press("paper_throw")
	await _until(func() -> bool: return not p.served.is_empty(), 2.0)
	_say("cat", batted and sat and went and p.served == [at] and p.clean == 1 and _step("city_paper_cat") == 1, "batted=%s sat=%s went=%s served=%s" % [batted, sat, went, p.served])
	p.stop("(test)")
	# A round as somebody new would play it, then two at a run: the prizes come once each.
	await _stand_at(Vector2(290.0, 301.4))
	var gold := int(Run.data.gold)
	await _round(true)
	var slow: Dictionary = p.last
	var due: int = _due(int(p.save().paid)) + _tips(slow)
	_say("first_try", slow.won and float(slow.t) < float(p.MEDALS[0][0]) and int(p.save().paid) >= 1 and int(Run.data.gold) == gold + due and _step("city_paper_round") == 1 and _clean(), "t=%.1f clean=%d paid=%d" % [slow.t, slow.clean, int(p.save().paid)])
	for k in 2:
		await _stand_at(Vector2(290.0, 301.4))
		gold = int(Run.data.gold)
		var paid := int(p.save().paid)
		var sheet: int = p.SHEET * int(p.save().sheet)
		await _round()
		due = _due(int(p.save().paid)) - _due(paid) + _tips(p.last) - sheet
		_say("round_%d" % (k + 1), p.last.won and int(Run.data.gold) == gold + due and _clean() and float(p.save().best) <= float(p.last.t) + 0.01, "won=%s garlic=%+d due=%d tidy=%s t=%.2f clean=%d paid=%d>%d best=%.2f" % [p.last.won, int(Run.data.gold) - gold, due, _clean(), p.last.t, p.last.clean, paid, int(p.save().paid), float(p.save().best)])
	# Each door's step can be stood on, and nothing blocks the way to it.
	var shut := []
	for i in p.DOORS.size():
		var step: Vector3 = p.mat(i)
		if not ow.mover.is_free(step) or not ow.mover.is_free(step + Vector3(1.2 * float(p.DOORS[i][2]), 0, 0)):
			shut.append(i)
	_say("steps", shut.is_empty(), "shut=%s" % [shut])
	# Number ten takes the Sentinel, until Mrs Inkpen asks.
	_give("city_paper_ten")
	await _stand_at(Vector2(290.0, 301.4))
	await _round()
	_say("ten", p.last.won and p._doors.size() == 10 and p.served.has(0) and _step("city_paper_ten") == 1, "t=%.1f" % p.last.t)
	var ask: Dictionary = Quests.talk("inkpen")
	for i in 4:
		if Quests.active("city_paper_ten") and not (not ask.choices.is_empty() and str(ask.choices[0][1]).begins_with("choose:city_paper_ten")):
			ask = Quests.talk("inkpen")
	gold = int(Run.data.gold)
	Quests.act("choose:city_paper_ten:obit")
	_say("quests", Run.data.quests.city_paper_ten.done and Run.data.quests.city_paper_round.done and Run.data.quests.city_paper_cat.done and int(Run.data.gold) >= gold + 300, "garlic=%+d" % (int(Run.data.gold) - gold))
	# Far off nothing of it is held; back again, it stands there.
	await _go(Vector2(420.0, 300.0))
	await _until(func() -> bool: return p._root == null, 2.0)
	var freed: bool = p._root == null
	await _go(Vector2(288.2, 301.9))
	_no_foes()
	await _until(func() -> bool: return ow.near.get("id", "") == "paper_stack", 3.0)
	_say("away", freed and p._root != null and ow.near.get("id", "") == "paper_stack")
	# A fight in the middle of it: the satchel is dropped, and nothing of the round is left when the duel stands.
	await _press("paper_stack")
	var on2: bool = p.running
	var here: Vector3 = ow.hero_pos + Vector3(2.0, 0, 0)
	var foe := {"type": "foe", "kind": "wild", "id": "paper_foe", "wild": "thrall", "pos": here, "home": here, "node": null, "biome": Land.biome(here.x, here.z), "label": str(Land.FOES.thrall.name)}
	ow._chunks[ow.terrain._chunk_of(here)].ents.append(foe)
	ow._collect_ents()
	await _until(func() -> bool: return foe.node != null, 5.0)
	ow.duels._start_duel(foe)
	await _until(func() -> bool: return ow.duel != null and not p.running, 5.0)
	_say("duel", on2 and ow.duel != null and _clean() and str(p.last.why).begins_with("You drop"), "why=%s" % p.last.why)


## Garlic for a round's clean ones: the longest row's tips, and the clean sheet once one has been had.
func _tips(r: Dictionary) -> int:
	return (int(r.row) * p.TIP if int(r.row) > 1 else 0) + p.SHEET * int(p.save().sheet)


func _due(paid: int) -> int:
	var n := 0
	for i in paid:
		n += int(p.MEDALS[i][2])
	return n


## Whether a round that is over has left nothing behind it.
func _clean() -> bool:
	return not p.running and not ow.get_meta("racing", false) and (ow.get_meta("race_lines", []) as Array).is_empty() and p.flying.is_empty() \
		and p._satchel == null and not p._ring.visible and p._throw_e.pos.y < -1000.0 if p._root != null else not p.running and not ow.get_meta("racing", false) and p._satchel == null


func _shot(s: Array) -> void:
	await _stand_at(s[3], Vector2.from_angle(-PI * 0.5 - deg_to_rad(s[4])))
	var what: String = s[5]
	if what != "idle":
		p.stack()
		p._left = true
	if what in ["cat", "play", "throw"]:
		p._cat_to(5, true)
	var free: bool = s[1] == Vector3.ZERO
	ow.hud.visible = free
	var from: Vector3 = s[1]
	var to: Vector3 = s[2]
	from.y += Land.walk_height(from.x, from.z)
	to.y += Land.walk_height(to.x, to.z)
	if what == "served":
		for i: int in [1, 2, 4]:
			p._launch(p.mat(i) + Vector3(0, 1, 0), Vector3.ZERO)
	var t := 0
	while true:
		p.t = 20.0
		p.cat["t"] = 9.0
		if what in ["throw", "play"] and p.flying.is_empty() and p.running:
			p.served = []
			p.bag = 9
			p._cool = 0.0
			p.throw()
			await _until(func() -> bool: return p.flying.is_empty() or p.flying[0].age > 0.3, 1.0)
		if what == "throw":
			for r: Dictionary in p.flying:
				r.age = 0.2
			p.set_process(false)
		if not free:
			ow.sky._day = 0.25
			ow.mover._cam_done = true
			ow.cam.position = from
			ow.cam.look_at(to)
			ow.cam.fov = 62.0
		else:
			ow.look_cool = 9.0
		await ow.get_tree().process_frame
		t += 1
		if t == 20:
			print("PAPER frame %s draws=%d prims=%d" % [s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

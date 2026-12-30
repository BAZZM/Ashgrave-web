extends RefCounted
## ---- The archery ground (tools/check.js scenario `butts`): `--autoplay=gather --shots-test --butts`. The hero walks up to the
## Ballusbag Butts, shoots rounds at its targets with butts.gd's own rules and does Gerald's four quests, in real frames.
## Prints "BUTTS <name> ok=" and "BUTTS done". `--butts-show=line|round|turnip|gerald|maureen|far` stands a picture instead.

var bot  # shots_bot.gd
var ow
var s
var b


func _init(shots_bot) -> void:
	bot = shots_bot
	ow = bot.ow
	s = bot.s


func _say(name: String, ok: bool, kv := "") -> void:
	print("BUTTS %s ok=%s %s" % [name, ok, kv])


func _wait(secs: float) -> void:
	await bot._until(func(): return false, secs)


func _near() -> Dictionary:
	ow.interaction._check_surroundings(0.0)
	return ow.near


## An arrow at where `target` will be when it gets there.
func _loose(target: Callable) -> void:
	s.begin()
	await bot._until(func(): return s.held >= float(s._stat("draw")), 3.0)
	if s.held < 0.0:
		return
	s.held = -1.0
	var from: Vector3 = s._hand()
	var speed: float = s._stat("speed")
	var t := 0.3
	var to := Vector3.ZERO
	for i in 4:
		to = target.call(t)
		t = Vector2(to.x - from.x, to.z - from.z).length() / speed
	var d := to - from
	s._fire(from, Vector3(d.x / t, d.y / t + float(s._stat("drop")) * t * 0.5, d.z / t).normalized(), 1.0)


func _still(who: String, aside := 0.0) -> Callable:
	return func(_t: float) -> Vector3: return b.middle(who) + Vector3(aside, 0, 0)


func _nigel(t: float) -> Vector3:
	var now: float = b._t
	var mid: Vector3 = b.middle("nigel")
	return Vector3(b.LINE.x + sin((now + t) * 1.25) * b.SWING, mid.y, mid.z)


func _flown() -> void:
	await bot._until(func(): return s.flying.is_empty(), 4.0)


func _stand(p: Vector3) -> void:
	await bot._put(p)
	await _wait(0.7)


func _round(target: Callable, n := 6) -> void:
	await _stand(b.at(0, -1.0))
	b._line()
	for i in n:
		await _loose(target)
	await bot._until(func(): return b.round_.is_empty(), 60.0 if n < 6 else 5.0)


func _give(id: String) -> void:
	Run.data.quests[id] = {"step": 0, "count": 0, "done": false}
	Quests.touch()


func run() -> void:
	var show := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--butts-show="):
			show = a.trim_prefix("--butts-show=")
	Quests.road(true)
	await bot._put(Vector3(-32, 0, -49))
	await bot._until(func(): return s.butts != null and s.butts._root != null, 5.0)
	b = s.butts
	if b == null:
		_say("built", false)
		print("BUTTS done")
		return
	bot._clear()
	await _stand(b.at(0, -1.0))
	if show != "":
		await _show(show)
		return
	var line: Dictionary = _near()
	var folk := []
	for e in ow.ents:
		if e.id in ["gerald", "maureen"] and e.type == "npc":
			folk.append(e.id)
	_say("built", folk.size() == 2 and line.get("id", "") == "butts_line" and ow.interaction.prompt() == "SHOOT A ROUND", "folk=%s near=%s" % [folk, line.get("id", "")])
	# Nothing of the land's own grows on it, and it can be walked to the far end.
	var grown := 0
	for k in ow._chunks:
		for o: Vector3 in ow._chunks[k].obstacles:
			if Land.BUTTS.has_point(Vector2(o.x, o.y)) and o.z > 0.4:
				grown += 1
	var blocked := 0
	for i in 44:
		if ow.terrain._blocked(b.at(7.6, i)):
			blocked += 1
	_say("clear", grown == 0 and blocked == 0, "grown=%d blocked=%d" % [grown, blocked])
	# The rings, outside a round: they are told and the arrow stays, and nothing is counted.
	var words := []
	for q: Array in [["left", 0.0], ["left", 0.5], ["right", 0.8], ["pat", 0.0], ["bell", 0.0], ["gerald", 0.0]]:
		s._said.clear()
		b._t = (1.5 if q[0] != "bell" else 0.5) * PI / 1.25 - 1.5  # Nigel on the other side of the field as it goes by
		await _loose(_still(q[0], q[1]))
		await _flown()
		words.append(s._said[-1].text if not s._said.is_empty() else "")
	_say("rings", words == ["+10", "+3", "+1", "+30", "+25", "-5"] and s.stuck.size() == 6 and b.round_.is_empty(), "%s stuck=%d" % [words, s.stuck.size()])
	for a in s.stuck.duplicate():
		b._take(a)
	# A full round: forty is passed, the lent arrows go back, the first prize is paid once.
	_give("butts_first")
	var bag := Run.mat("arrow")
	var gold := int(Run.data.gold)
	await _round(_still("left"))
	_say("round", int(b.last.score) == 60 and int(b.save().best) == 60 and Run.mat("arrow") == bag and s.stuck.is_empty() and int(Run.data.gold) == gold + 60 and int(Quests.state("butts_first").step) == 1,
			"score=%d arrows=%+d garlic=%+d stuck=%d" % [b.last.score, Run.mat("arrow") - bag, int(Run.data.gold) - gold, s.stuck.size()])
	# Over the line: called off, and the arrows still go back.
	await _stand(b.at(0, -1.0))
	b._line()
	await _loose(_still("left"))
	await bot._put(b.at(0, 6.0))
	await _wait(0.2)
	_say("over", b.round_.is_empty() and b.last.why != "" and Run.mat("arrow") == bag and not ow.has_meta("racing"), "arrows=%+d" % (Run.mat("arrow") - bag))
	# Out of time with arrows in hand.
	await _round(_still("right"), 2)
	_say("time", int(b.last.score) == 20 and float(b.last.t) <= 0.0 and Run.mat("arrow") == bag and int(b.save().best) == 60, "score=%d" % b.last.score)
	# Aunt Pat six times (Nigel gets in the way of some), for a better turnip.
	gold = int(Run.data.gold)
	await _round(_still("pat"))
	_say("prizes", int(b.last.score) >= 75 and int(b.save().paid) >= 2 and int(Run.data.gold) == gold + (550 if int(b.save().paid) == 3 else 150), "score=%d garlic=%+d" % [b.last.score, int(Run.data.gold) - gold])
	# A spell: no points, no arrow.
	Run.data.equipped["spell"] = "ember_bolt"
	s.mana = 100.0
	s.aim = ow.cam.unproject_position(b.middle("left"))
	s._said.clear()
	s.cast()
	await _flown()
	_say("spell", s._said.is_empty() and s.last_end == "butt", "end=%s" % s.last_end)
	# The aim takes hold of one that moves, and of one that stands.
	s.aim = ow.cam.unproject_position(b.middle("nigel"))
	var off: float = s._target().distance_to(b.middle("nigel"))
	b.swing = -b.SWING  # out of Aunt Pat's way
	s.aim = ow.cam.unproject_position(b.middle("pat"))
	var on2: Vector3 = s._target()
	_say("aim", off < 1.0 and on2.distance_to(b.middle("pat")) < 1.0, "nigel=%.2f pat=%.2f" % [off, on2.distance_to(b.middle("pat"))])
	_give("butts_nigel")
	await _round(_nigel)
	_say("nigel", int(b.last.nigel) >= 3 and int(Quests.state("butts_nigel").step) == 1, "hits=%d score=%d" % [b.last.nigel, b.last.score])
	_give("butts_letter")
	await _stand(b.at(0, -1.0))
	await _loose(_still("post"))
	await _flown()
	var posted: bool = int(Quests.state("butts_letter").step) == 1
	await _stand(b.at(-6.0, 42.6))
	var who: String = _near().get("id", "")
	var said: Dictionary = Quests.talk("maureen")
	var ask: Dictionary = Quests.talk("gerald")
	for i in 3:
		if ask.choices.is_empty() or not str(ask.choices[0][1]).begins_with("choose:"):
			ask = Quests.talk("gerald")  # he hears about the rounds before
	_say("letter", posted and who == "maureen" and said.lines.size() == 3 and ask.choices.size() == 2, "posted=%s near=%s lines=%d choices=%d" % [posted, who, said.lines.size(), ask.choices.size()])
	Quests.act("choose:butts_letter:kind")
	# The turnip: he hops out with it, an arrow bursts it, and he hops home.
	var had: bool = Run.data.inventory.has("three_crow_bow")
	_give("butts_turnip")
	await _stand(b.at(0, -1.0))
	await bot._until(func(): return b._off >= 1.0, 6.0)
	var out: Vector3 = b._feet()
	await _loose(func(_t: float) -> Vector3: return b.turnip())
	await _flown()
	var burst: bool = not b._turnip.visible
	await bot._until(func(): return b._off <= 0.0, 8.0)
	Quests.talk("gerald")
	_say("turnip", burst and out.distance_to(b.at(0, 16)) < 0.1 and b._off <= 0.0 and Run.data.quests.butts_turnip.done and not had and Run.data.inventory.has("three_crow_bow"), "burst=%s done=%s" % [burst, Run.data.quests.butts_turnip.done])
	# Away from it nothing of it is held, and it is there again on the way back.
	await _stand(Vector3(70, 0, 30))
	var gone: bool = b._root == null
	await _stand(b.at(0, -1.0))
	_say("away", gone and b._root != null and _near().get("id", "") == "butts_line")
	print("BUTTS done")


## Pictures, held.
func _show(what: String) -> void:
	Run.data.settings["hints_off"] = true
	s.aim = ow.hud.size * Vector2(0.5, 0.42)
	match what:
		"line":
			ow.cam_yaw = 0.0
		"round":
			b.save().best = 74
			b._line()
			for i in 3:
				await _loose(_still(["left", "right", "pat"][i], [0.05, 0.3, -0.4][i]))
			await _flown()
			s.begin()
			s._by_hand = false
			s.aim = ow.cam.unproject_position(b.middle("nigel"))
		"turnip":
			_give("butts_turnip")
			await bot._until(func(): return b._off >= 1.0, 6.0)
			await _stand(b.at(-0.6, 9.5))
		"gerald": await _stand(b.at(4.6, -1.2))
		"maureen": await _stand(b.at(-6.8, 40.5))
		"far": await _stand(b.at(1.0, 26.0))
	ow.look_cool = 1e9
	print("BUTTS show %s" % what)

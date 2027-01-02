extends "res://scripts/delf_bot.gd"
## ---- The Assizes (tools/check.js scenario `assize`, docs/ASSIZES.md): `--autoplay=gather --delf-test --assize --start=act3`.
## Plays the five quests once for each of five pasts, to every verdict and every end of the small matter, through the
## real prompts, talk boxes and places; only what is fetched is granted. `--assize=phone` is the other half, for a client
## on the phone tier: a save with the verdict in it, where nobody knows these quests. Prints "ASSIZE <name> ok=..." per
## check and "ASSIZE done".

## Name, which of `record`'s lists the past is made from, how many choice quests are done (0: all of them), flags laid
## over it, the plea, the sentence, the end of the small matter, and the standing it ends in.
const PASTS := [
	["kind", "kind", 0, {}, "clear", "", "back", "clear"],
	["ruthless", "hard", 0, {"oath": "end", "cast_hush": "back", "side_thralls": "bury"}, "bound", "work", "wood", "work"],
	["tight", "hard", 0, {"salt_ale": "quiet", "oath": "keep", "edge_ghost": "in", "cast_hush": "back", "poach": "tally"}, "bound", "work", "bench", "work"],
	["rich", "hard", 0, {"salt_ale": "quiet", "cove_foss": "paid", "strid_doe": "spared", "edge_ghost": "in", "poach": "bribe", "cast_hush": "back", "cast_glowy": "secret"}, "bound", "paid", "back", "paid"],
	["sparse", "", 10, {}, "tried", "", "bench", "tried"],
]
const STRAND := ["high_summons", "high_witness", "high_hearing", "high_verdict", "high_matter"]
const COURT := ["dunn", "pegg", "gideon", "hoots"]
var _start := {}
var _heard: Array = []
var _faults: Array = []
var _told := {}  # past: every line of its hearing


func run() -> void:
	word = "ASSIZE"
	Run.data.tutorial_done = true
	bots._ar_surr = true  # the robot has the hero; the land still says who is in reach
	if "--assize=phone" in OS.get_cmdline_user_args():
		await _phone()
		print("ASSIZE done")
		return
	while not Quests.high():
		await bots._ar_frame()
	_start = Run.data.duplicate(true)
	if "--assize-shot" in OS.get_cmdline_user_args():
		await _champion()
		return
	_words()
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--assize-past="):
			only = a.trim_prefix("--assize-past=")
	for p: Array in PASTS:
		if only == "" or p[0] == only:
			await _play(p)
	var shared := 0
	if only == "":
		for l: String in _told.kind:
			shared += int(l in _told.ruthless)
		_say("two_hearings", shared <= 8 and _told.kind != _told.sparse, "kind=%d ruthless=%d the_same=%d" % [_told.kind.size(), _told.ruthless.size(), shared])
	print("ASSIZE done")


## `--assize-shot`: the Court's Champion at his place, held for a picture.
func _champion() -> void:
	_past(PASTS[4])
	for id: String in ["high_summons", "high_witness", "high_hearing"]:
		Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	Run.data.quests["high_verdict"] = {"step": 0, "count": 0, "done": false}
	Run.data.flags["high_hearing"] = "tried"
	Quests.touch()
	var at: Vector3 = bots._qb_pos("mayoring") + Vector3(-3.5, 0, -7.0)
	bots._ar_put(at + Vector3(2.6, 0, 1.0))
	await bots._ar_ready(at)
	print("ASSIZE shot")
	while true:
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = at + Vector3(0.8, Land.walk_height(at.x, at.z) + 1.7, 4.6)
		ow.cam.look_at(at + Vector3(0.6, Land.walk_height(at.x, at.z) + 1.1, 0))
		await bots._ar_frame()


## Every variant of every line against the box it is shown in, the alternative steps' too.
func _words() -> void:
	var fails := int(Engine.get_meta("qb_fails", 0))
	var n := 0
	var width: float = ow.hud._panel().size.x - 88.0
	for id: String in STRAND:
		var q: Dictionary = Quests.QUESTS[id]
		for l: String in bots._qb_lines_of(q.get("offer", [])) + bots._qb_lines_of(q.get("finish", [])):
			bots._qb_check_line(l, false, id)
		for st: Dictionary in q.steps:
			for s: Dictionary in [st] + st.get("alt", []).map(func(a: Array) -> Dictionary: return st.merged(a[1], true)):
				n += 1
				var said: Array = bots._qb_lines_of(s.get("say", []))
				for i in said.size():
					bots._qb_check_line(said[i], s.do == "choose" and i == said.size() - 1, id)
				for k in s.get("reply", {}):
					for l: String in bots._qb_lines_of(s.reply[k]):
						bots._qb_check_line(l, false, id)
				if ow.hud.text_width("%s: %s" % [q.name, s.track], 15) > 520.0 or bots._qb_rows(s.text, 17, width) > 3:
					bots._qb_text_fail("step", s.text, id)
				for c: Array in s.get("choices", []):
					if ow.hud.text_width(c[0], 19) > 426.0:
						bots._qb_text_fail("choice", c[0], id)
	for npc: String in Content.dict("quests_high", "idle"):
		for l: String in bots._qb_lines_of(Content.dict("quests_high", "idle")[npc]):
			bots._qb_check_line(l, false, "idle " + npc)
	_say("words_fit", int(Engine.get_meta("qb_fails", 0)) == fails, "steps=%d" % n)


## The save as it began, with this past's choice quests done and its flags laid down.
func _past(p: Array) -> void:
	Run.data = _start.duplicate(true)
	var record: Dictionary = Content.dict("quests_high", "record")
	var n := 0
	var cases: Array = record.cases.duplicate()
	var own := func(c: String) -> int: return 0 if Quests.QUESTS[c.trim_prefix("quest:")].giver in COURT else 1
	cases.sort_custom(func(a: String, b: String) -> bool: return own.call(a) < own.call(b) or own.call(a) == own.call(b) and a < b)
	for c: String in cases:
		var id := c.trim_prefix("quest:")
		if int(p[2]) > 0 and n >= int(p[2]):
			Run.data.quests.erase(id)
			Run.data.flags.erase(id)
			continue
		n += 1
		Run.data.quests[id] = {"step": Quests.QUESTS[id].steps.size(), "count": 0, "done": true}
		if p[1] != "":
			Run.data.flags.erase(id)
	for c: String in record.get(p[1], []):
		var f := c.trim_prefix("flag:").split("=")
		if not Run.data.flags.has(f[0]):
			Run.data.flags[f[0]] = f[1]
	if p[1] == "":  # an old save that holds the quests and none of their flags
		for c: String in record.cases:
			Run.data.flags.erase(c.trim_prefix("quest:"))
	Run.data.flags.merge(p[3], true)
	# What else these people would ask for comes first when they are spoken to: none of it is left.
	for id: String in Quests.ids():
		if not id in STRAND and not Quests.started(id) and Quests.QUESTS[id].giver in COURT and not "quest:" + id in cases:
			Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	# Between the raid and the glass, or (Kayleigh home again) after the rite: the two times Act 3 leaves for it.
	for id: String in ["a3_taken", "a3_raid"] + (["a3_glass", "a3_rite", "a3_ledger"] if p[0] == "rich" else []):
		Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	Run.data.gold = 5000
	Quests.touch()


func _wrong(ok: bool, what: String) -> void:
	if not ok:
		_faults.append(what)
		print("ASSIZE fault: " + what)


## Beside someone, E, and through the box: accepts what is offered, and picks `want` when it is asked.
func _meet(npc: String, want := "") -> Array:
	var shown: Array = []
	if npc == "hoots":
		await (load("res://scripts/high_bot.gd") as GDScript).new(bots, ow)._visit(npc)  # not on a phone: it names the land's pack
		bots._ar_surr = true  # the climb's own stepping let it go
	elif not await bots._qb_stand(npc):
		_wrong(false, "no standing at " + npc)
		return shown
	ow.interact()
	await bots._qb_frames(2)
	var hud: WorldHud = ow.hud
	var guard := 0
	while hud.screen == "talk" and guard < 40:
		guard += 1
		var d: Dictionary = hud._talk
		shown.append(d.lines[int(d.i)])
		if int(d.i) >= d.lines.size() - 1 and not (d.choices as Array).is_empty():
			var acts: Array = d.choices.map(func(c: Array) -> String: return str(c[1]))
			var pick := acts.size() - 1
			for k in acts.size():
				if acts[k].begins_with("accept:high_") or want != "" and acts[k].ends_with(":" + want):
					pick = k
			_wrong(want == "" or acts[pick].ends_with(want) or acts[pick].begins_with("accept:"), "%s: no %s among %s" % [npc, want, acts])
			hud._press(0, hud.choice_center(pick))
		else:
			hud._press(0, hud.size * 0.5)
		await bots._qb_frames(1)
	if hud.screen != "":
		hud._close()
	_wrong(not shown.is_empty(), "nothing said by " + npc)
	return shown


func _play(p: Array) -> void:
	_faults = []
	_past(p)
	var name: String = p[0]
	if name == "sparse":  # nine cases are not enough
		var last: String = ""
		for c: String in Content.dict("quests_high", "record").cases:
			if Quests.cond(c):
				last = c.trim_prefix("quest:")
		var was: Dictionary = Run.data.quests[last]
		Run.data.quests.erase(last)
		Quests.touch()
		Quests.sync()
		var early := Quests.started("high_summons")
		Run.data.quests[last] = was
		Quests.touch()
		_say("nine_are_few", not early)
	Quests.sync()
	_wrong(Quests.active("high_summons"), "no summons")
	_told[name] = []
	var flask := Quests.flask()
	var kill := _pay()
	for id: String in STRAND:
		if not _faults.is_empty():
			break
		if id == "high_matter":
			await _standing(p, flask, kill)
		if not Quests.started(id):
			_wrong(Quests.offerable(id), id + " is not on offer")
			var who: String = Quests.QUESTS[id].giver
			var g: Dictionary = bots_guide().goal(id)
			_wrong(not g.is_empty(), "no trail to the giver of " + id)
			var l := await _meet(who)
			if id == "high_hearing":
				_told[name].append_array(l)
		_wrong(Quests.active(id), id + " did not begin")
		var guard := 0
		while Quests.active(id) and guard < 8 and _faults.is_empty():
			guard += 1
			await _step(id, p)
			if id == "high_hearing" and guard == 1:
				_reload(name)
		_wrong(Quests.cond("quest:" + id), "%s stopped at step %s" % [id, Run.data.quests.get(id, {}).get("step", -1)])
		_wrong(Quests.journal_text(id) != "", id + " left no line in the journal")
	_say("past_" + name, _faults.is_empty() and Quests.standing() == p[7] and Run.data.flags.get("high_matter", "") == p[6], "standing=%s garlic=%d faults=%d" % [Quests.standing(), Run.data.gold, _faults.size()])


func bots_guide() -> GDScript:
	return load("res://scripts/overworld_guide.gd")


func _step(id: String, p: Array) -> void:
	var st := Quests.step(id)
	var at: int = Run.data.quests[id].step
	var g: Dictionary = bots_guide().goal(id)
	_wrong(not g.is_empty(), "%s step %d has no trail" % [id, at])
	print("ASSIZE step %s %s %d %s %s -> %s" % [p[0], id, at, st.do, Quests.step_to(st) if st.has("to") else st.get("place", st.get("foes", "")), g.get("label", "?")])
	var said: Array = []
	match str(st.do):
		"reach":
			await bots._qb_reach(st.place)
		"kill":
			await bots._qb_qkill(st.foes[0], func() -> bool: return int(Run.data.quests[id].step) != at)
		"bring":
			for m: String in st.mats:
				Run.add_mat(m, -Run.mat(m))
			await _meet(st.to)
			_wrong(int(Run.data.quests[id].step) == at, "%s was paid for nothing" % id)
			bots._qb_need(st.mats)
			said = await _meet(st.to)
			for m: String in st.mats:
				_wrong(Run.mat(m) == 0, "%s was not taken" % m)
		"choose":
			var want: String = p[6] if id == "high_matter" else p[4] if id == "high_hearing" else p[5]
			var gold: int = Run.data.gold
			said = await _meet(st.to, want)
			if want == "paid":
				_wrong(Run.data.gold == gold - 3000, "the fine took %d" % (gold - Run.data.gold))
		_:
			said = await _meet(Quests.step_to(st))
	if id == "high_hearing":
		_told[p[0]].append_array(said)
	_wrong(Quests.cond("quest:" + id) or int(Run.data.quests[id].step) > at, "%s did not go on from step %d" % [id, at])


## Saved and read again by the game's own hands, in the middle of the hearing.
func _reload(name: String) -> void:
	var was := Quests.step("high_hearing")
	var flags: int = Run.data.flags.size()
	var kept := Run.no_save
	Run.no_save = false
	Run.save()
	Run.no_save = kept
	Run.loaded = false
	Run.ensure_loaded()
	Quests.touch()
	_wrong(Quests.active("high_hearing") and Quests.step("high_hearing") == was and Run.data.flags.size() == flags, "%s: the save came back different" % name)


## What a foe of level 40 pays, on a copy of the save.
func _pay() -> int:
	var kept: Dictionary = Run.data
	var met: Dictionary = Run.encounter
	Run.data = kept.duplicate(true)
	Run.encounter = {"wild": "thrall", "level": 40, "id": "", "biome": "meadow"}
	var out: Dictionary = Run._apply_win(0, false)
	Run.data = kept
	Run.encounter = met
	return int(out.gold)


## After the verdict: the ring is there and can be worn, the perk of this standing and no other holds, people have
## something to say about it, and the scroll's pages hold.
func _standing(p: Array, flask: int, kill: int) -> void:
	var s: String = p[7]
	_wrong(Quests.standing() == s, "standing %s" % Quests.standing())
	_wrong(Run.data.inventory.has("verdict_ring") and Run.can_use("verdict_ring"), "no ring")
	_wrong(flask == 60 and Quests.flask() == (48 if s == "paid" else 60), "a flask is %d" % Quests.flask())
	var now := _pay()
	_wrong(absf(now - kill * (1.1 if s == "work" else 1.0)) <= 2.0, "a kill paid %d, now %d" % [kill, now])
	var idle: Dictionary = Content.dict("quests_high", "idle")
	var lines := 0
	for npc: String in ["brenda", "baz", "hetty", "titus"]:
		lines += int(not Quests.idle_lines(npc).is_empty())
	_wrong(lines == 4 and idle.size() > 10, "only %d have a word to say" % lines)
	var bad: Array = ow.hud.journal_check()
	_wrong(bad.is_empty(), "journal cards too long: %s" % [bad])
	ow.hud.open("quests")
	for tab: String in ["", "lands"]:
		ow.hud.tab = tab
		await bots._qb_frames(3)
	ow.hud.tab = ""
	ow.hud._close()


## The phone tier has never heard of these quests: the save keeps them, what was earned holds, and nothing trips.
func _phone() -> void:
	while not Quests.road(true):
		await bots._ar_frame()
	for i in 60:
		await bots._ar_frame()
	for id: String in STRAND:
		Run.data.quests[id] = {"step": 9, "count": 0, "done": id != "high_matter"}
	Run.data.quests["high_matter"].step = 1
	Run.data.flags.merge({"high_hearing": "bound", "high_verdict": "paid"}, true)
	Run.data.inventory.append("verdict_ring")
	Quests.touch()
	Quests.sync()
	_say("phone_unknown", not Quests.high() and not Quests.QUESTS.has("high_matter") and not Quests.active("high_matter"))
	_say("phone_standing", Quests.standing() == "paid" and Quests.flask() == 48 and Run.can_use("verdict_ring"))
	_faults = []
	for npc: String in ["pegg", "gideon", "dunn", "baz"]:
		await _meet(npc)
	_say("phone_talk", _faults.is_empty(), " | ".join(_faults))
	var bad: Array = ow.hud.journal_check()
	ow.hud.open("quests")
	await bots._qb_frames(5)
	ow.hud._close()
	Run.no_save = false
	Run.save()
	Run.no_save = true
	Run.loaded = false
	Run.ensure_loaded()
	_say("phone_save", bad.is_empty() and Run.data.quests.has("high_matter") and int(Run.data.quests.high_matter.step) == 1 and Run.data.flags.get("high_verdict", "") == "paid" and "verdict_ring" in Run.data.inventory)

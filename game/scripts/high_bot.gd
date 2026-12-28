extends "res://scripts/delf_bot.gd"
## ---- Who lives at the top of each climb (tools/check.js scenario `high`): `--autoplay=gather --delf-test --high`.
## Stands the hero beside each of overworld_high.gd's six, sees them drawn and in reach from up there, and plays their
## seven quests: the two feats with the real movement code (a fall from Brenda's nest, which must not count when it ends
## on a ledge; three jumps at the weathercock, where two are not enough), the rest by what each asks for. Prints
## "HIGH <name> ok=..." per check and "HIGH done". `--high-shot=N` holds a picture of the Nth of them instead.

const H := preload("res://scripts/overworld_high.gd")
var east_up := {}  # id -> [how high over the ground one of the east's three sits, the hero's feet against theirs]


## The hero on the ledge beside one of them, a step toward the ledge's middle, once its chunk is built.
func _visit(id: String) -> Dictionary:
	var row: Array = []
	for w: Array in H.WHO:
		if w[0] == id:
			row = w
	if row.size() > 7:
		return await _visit_east(row)
	middle = row[2]
	base = row[3]
	var off: Vector3 = row[4]
	var to: Vector2 = (row[5] as Vector2 - Vector2(off.x, off.z)).normalized()
	var p := Vector2(off.x, off.z) + to * 1.3
	_put(p, off.y, -to)
	for i in 900:
		for e in ow.ents:
			if e.get("id", "") == id and e.get("type", "") == "npc":
				# Its ledge holds nobody until the chunk is whole.
				for j in 300:
					if float(ow.terrain.top_under(middle.x + p.x, middle.y + p.y, base + off.y + 0.5)) > base + off.y - 0.2:
						break
					await bots._ar_frame()
				_put(p, off.y, -to)
				bots._ar_step(DT, Vector2.ZERO, true)
				return e
		await bots._ar_frame()
	return {}


## The same for the east land's three, who sit on whatever is highest under them once their chunk is whole: the hero
## beside them at their height, wherever that turned out to be.
func _visit_east(row: Array) -> Dictionary:
	var id: String = row[0]
	var spot: Vector3 = H.spot(id)
	middle = Vector2(spot.x, spot.z)
	base = Land.height(spot.x, spot.z)
	var to: Vector2 = (row[5] as Vector2 - Vector2((row[4] as Vector3).x, (row[4] as Vector3).z)).normalized()
	# Beside Daisy and Sir Reginald, not in front: her head and his tape are where the hero would stand.
	var by: Vector2 = to * 1.3 if id == "billy" else Vector2(to.y, -to.x) * 1.2
	_put(by, 0.0, -by)
	for i in 900:
		for e in ow.ents:
			if e.get("id", "") == id and e.get("type", "") == "npc":
				var top := base
				for j in 400:
					top = maxf(base, float(ow.terrain.top_under(spot.x, spot.z, 1000.0)))
					if id == "reg" or top > base + 0.5:
						break
					await bots._ar_frame()
				_high().call("_seat")
				var feet := maxf(Land.height(spot.x + by.x, spot.z + by.y), float(ow.terrain.top_under(spot.x + by.x, spot.z + by.y, 1000.0)))
				_put(by, 0.0, -by)
				if feet > Land.height(spot.x + by.x, spot.z + by.y) + 0.3:
					ow.mover._on = true
					ow.mover._feet = feet
					ow.hero_pos.y = feet
				bots._ar_step(DT, Vector2.ZERO, true)
				east_up[id] = [(e.pos as Vector3).y - base, feet - (e.pos as Vector3).y]
				return e
		await bots._ar_frame()
	return {}


func _talk(id: String) -> Dictionary:
	return Quests.talk(id)


func _offers(said: Dictionary, quest: String) -> bool:
	for c in said.choices:
		if c[1] == "accept:" + quest:
			return true
	return false


func _high() -> Node:
	return ow.get_node_or_null("High")


func run() -> void:
	word = "HIGH"
	Run.data.tutorial_done = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--high-shot="):
			await _picture(int(a.trim_prefix("--high-shot=")))
			return
		if a == "--high-rumour":  # a picture of a rumour being told: the first villager's
			while not Quests.high():
				await bots._ar_frame()
			for i in 200:
				await bots._ar_frame()
			ow.hud.talk({"name": "Villager", "lines": Quests.talk("villager").lines, "choices": []})
			return
	var gold0: int = Run.data.gold
	_say("quests", Quests.high() and Quests.QUESTS.has("high_table") and Quests.NPCS.get("gary", "") == "Gary", "n=%d" % Quests.QUESTS.size())
	# The rumours (land/rumours.gd): each teller says theirs once, it is then heard and on the scroll's list of its
	# land, the place it names is that land's, and it is dropped once the creature's own quest is begun.
	var rum: GDScript = load("res://land/rumours.gd")
	var rows: Dictionary = rum.call(&"rows")
	var bad: Array = []
	for id: String in rows:
		var r: Dictionary = rows[id]
		var at: Vector2 = rum.call(&"where", id)
		if Land.biome(at.x, at.y) != str(r.land):
			bad.append("%s lies in %s" % [id, Land.biome(at.x, at.y)])
		if str(r.say).length() > 35 or str(r.more).length() > 75:
			bad.append("%s is too long for the scroll" % id)
		for by: String in r.by:
			if not Quests.NPCS.has(by):
				bad.append("%s: nobody is called %s" % [id, by])
	var mini: GDScript = load("res://scripts/world_hud_mini.gd")
	mini.set("pin", Vector2.INF)
	var first: Array = _talk("villager").lines
	var pinned: bool = mini.get("pin") == rum.call(&"where", "brenda")
	var second: Array = _talk("villager").lines
	var third: Array = _talk("villager").lines
	var listed: Array = rum.call(&"heard", "meadow")
	var flags0: Dictionary = Run.data.flags.duplicate()
	Run.data.quests["high_geoff"] = {"step": 0}
	var met: Array = rum.call(&"tell", "fisher")
	Run.data.quests.erase("high_geoff")
	var tam: Array = rum.call(&"tell", "fisher")
	_say("rumours", bad.is_empty() and rows.size() == 9 and first == [rows.brenda.line] and pinned and second == [rows.whistle.line] and not third.has(rows.brenda.line) and not third.has(rows.whistle.line)
			and listed.size() == 1 and listed[0].id == "brenda" and listed[0].chest == "prove_cache" and not met.has(rows.geoff.line) and tam == [rows.geoff.line] and (rum.call(&"heard", "marsh") as Array).size() == 1,
			"bad=%s first=%s pinned=%s listed=%s met=%s tam=%s" % [bad, first, pinned, listed, met, tam])
	mini.set("pin", Vector2.INF)
	Run.data.flags = flags0
	# Each of them: drawn, named, and the one in reach from where the hero stands up there.
	for w: Array in H.WHO:
		var e: Dictionary = await _visit(w[0])
		var n: Variant = e.get("node")
		var stood: bool = ow.mover.on_top()
		if w.size() > 7:
			# Daisy and Billy are well up and on the same top as the hero; Sir Reginald is on the plateau's own ground.
			var up: Array = east_up.get(w[0], [0.0, 9.0])
			stood = absf(up[1]) < 0.6 and (w[0] == "reg" or up[0] > 8.0)
		_say("who_" + str(w[0]), not e.is_empty() and n is Node3D and (n as Node3D).get_child_count() >= 2 and ow.near.get("id", "") == w[0] and stood,
			"near=%s parts=%d up=%.1f on=%s air=%s" % [ow.near.get("id", ""), (n as Node3D).get_child_count() if n is Node3D else 0, ow.mover.lift(), ow.mover._on, ow.mover._air])
	# Brenda: a fall that ends on the deck under the nest is no fall; one to the grass is.
	await _visit("brenda")
	var said := _talk("brenda")
	var offered := _offers(said, "high_brenda")
	Quests.act("accept:high_brenda")
	var high := _high()
	_put(Vector2(2.5, -11.0), 12.4, Vector2(0, 1))
	var t := 0.0
	while t < 8.0 and (ow.mover._feet - base > 9.0 or ow.mover.airborne()):
		bots._ar_step(DT, Vector2(0, -1))
		high.tick(ow.hero_pos, ow.mover.on_top())
		t += DT
	for i in 10:
		bots._ar_step(DT, Vector2.ZERO)
		high.tick(ow.hero_pos, ow.mover.on_top())
	var short: bool = not (Run.data.get("feats", []) as Array).has("brenda_drop")
	var landed: float = ow.mover._feet - base
	_put(Vector2(1.0, -13.4), 12.4, Vector2(-1, -1))
	t = 0.0
	while t < 8.0 and (ow.mover.on_top() or ow.mover.airborne()):
		bots._ar_step(DT, Vector2(0, -1))
		high.tick(ow.hero_pos, ow.mover.on_top())
		t += DT
	for i in 10:
		bots._ar_step(DT, Vector2.ZERO)
		high.tick(ow.hero_pos, ow.mover.on_top())
	var fell: bool = (Run.data.get("feats", []) as Array).has("brenda_drop") and int(Run.data.quests.high_brenda.step) == 1
	await _visit("brenda")
	_talk("brenda")
	_say("quest_brenda", offered and short and fell and Quests.cond("quest:high_brenda"), "offered=%s deck=%.1f short=%s fell=%s t=%.1f" % [offered, landed, short, fell, t])
	# The weathercock: two jumps leave him stuck, the third turns him.
	await _visit("cock")
	offered = _offers(_talk("cock"), "high_cock")
	Quests.act("accept:high_cock")
	high = _high()
	var two := false
	for j in 3:
		ow.mover.try_jump()
		t = 0.0
		while t < 4.0 and (ow.mover.airborne() or t < 0.1):
			bots._ar_step(DT, Vector2.ZERO)
			high.tick(ow.hero_pos, ow.mover.on_top())
			t += DT
		for i in 6:
			bots._ar_step(DT, Vector2.ZERO)
			high.tick(ow.hero_pos, ow.mover.on_top())
		if j == 1:
			two = not (Run.data.get("feats", []) as Array).has("cock_spin")
	var spun: bool = (Run.data.get("feats", []) as Array).has("cock_spin")
	_talk("cock")
	_say("quest_cock", offered and two and spun and Quests.cond("quest:high_cock"), "offered=%s two=%s spun=%s" % [offered, two, spun])
	# Gary sends word to his brother and hears back.
	await _visit("gary")
	offered = _offers(_talk("gary"), "high_gary")
	Quests.act("accept:high_gary")
	await _visit("cock")
	_talk("cock")
	var told: bool = int(Run.data.quests.high_gary.step) == 1
	await _visit("gary")
	_talk("gary")
	_say("quest_gary", offered and told and Quests.cond("quest:high_gary") and Run.mat("ember_glass") >= 1, "offered=%s told=%s" % [offered, told])
	# The three who want something fetched: nothing moves without it, and each takes what it asked for.
	for row: Array in [["hoots", {"rook_feather": 2, "pine_log": 2}, "choose:high_hoots:staff"], ["geoff", {"trout": 2}, "choose:high_geoff:jiggle"], ["whistle", {"marigold": 3, "ashbloom": 1}, ""]]:
		var id: String = row[0]
		await _visit(id)
		offered = _offers(_talk(id), "high_" + id)
		Quests.act("accept:high_" + id)
		for m: String in row[1]:
			Run.add_mat(m, -Run.mat(m))
		_talk(id)
		var waits: bool = int(Run.data.quests["high_" + id].step) == 0
		for m: String in row[1]:
			Run.add_mat(m, int(row[1][m]))
		_talk(id)
		var took := true
		for m: String in row[1]:
			took = took and Run.mat(m) == 0
		if row[2] != "":
			_talk(id)
			Quests.act(row[2])
		else:
			_talk(id)
		_say("quest_" + id, offered and waits and took and Quests.cond("quest:high_" + id), "offered=%s waits=%s took=%s" % [offered, waits, took])
	# The High Table: only once all six are done, and round every one of them.
	await _visit("whistle")
	offered = _offers(_talk("whistle"), "high_table")
	Quests.act("accept:high_table")
	for id: String in ["brenda", "hoots", "geoff", "gary", "cock", "whistle"]:
		await _visit(id)
		_talk(id)
	_say("quest_table", offered and Quests.cond("quest:high_table"), "offered=%s step=%s gold=%d" % [offered, Run.data.quests.get("high_table", {}).get("step", -1), Run.data.gold - gold0])
	# Daisy takes three hearthbloom and nothing less.
	await _visit("daisy")
	offered = _offers(_talk("daisy"), "high_daisy")
	Quests.act("accept:high_daisy")
	Run.add_mat("marigold", -Run.mat("marigold"))
	_talk("daisy")
	var hungry: bool = int(Run.data.quests.high_daisy.step) == 0 and not Quests.cond("quest:high_daisy")
	Run.add_mat("marigold", 3)
	_talk("daisy")
	_talk("daisy")
	_say("quest_daisy", offered and hungry and Run.mat("marigold") == 0 and Quests.cond("quest:high_daisy"), "offered=%s hungry=%s left=%d" % [offered, hungry, Run.mat("marigold")])
	# Her milk goes to the kettle and word of it to the heron (both of whose own quests are done by now).
	offered = _offers(_talk("daisy"), "high_milk")
	Quests.act("accept:high_milk")
	for id: String in ["whistle", "geoff", "daisy"]:
		await _visit(id)
		_talk(id)
	_talk("daisy")
	_say("quest_milk", offered and Quests.cond("quest:high_milk"), "offered=%s step=%s" % [offered, Run.data.quests.get("high_milk", {}).get("step", -1)])
	# Old Billy's two caches: one opened is not both.
	await _visit("billy")
	offered = _offers(_talk("billy"), "high_billy")
	Quests.act("accept:high_billy")
	for c: String in ["brim_eagle_chest", "brim_needle_chest"]:
		Run.data.ow_opened.erase(c)
	_talk("billy")
	var none: bool = int(Run.data.quests.high_billy.step) == 0
	Run.data.ow_opened.append("brim_eagle_chest")
	Quests.step_event("open", "brim_eagle_chest")
	_talk("billy")
	var one: bool = int(Run.data.quests.high_billy.step) == 1
	Run.data.ow_opened.append("brim_needle_chest")
	Quests.step_event("open", "brim_needle_chest")
	_talk("billy")
	_talk("billy")
	_say("quest_billy", offered and none and one and Quests.cond("quest:high_billy"), "offered=%s none=%s one=%s step=%s" % [offered, none, one, Run.data.quests.get("high_billy", {}).get("step", -1)])
	# Sir Reginald: ten seconds and a fidget is a false start; fifteen stood still is a win.
	await _visit("reg")
	offered = _offers(_talk("reg"), "high_reg")
	Quests.act("accept:high_reg")
	high = _high()
	var stand: Vector3 = ow.hero_pos
	for i in 100:
		high.tick(stand, true, 0.1)
	high.tick(stand + Vector3(0.6, 0, 0), true, 0.1)
	for i in 100:
		high.tick(stand + Vector3(0.6, 0, 0), true, 0.1)
	var early: bool = not (Run.data.get("feats", []) as Array).has("reg_wait")
	for i in 60:
		high.tick(stand + Vector3(0.6, 0, 0), true, 0.1)
	var paced: bool = (Run.data.get("feats", []) as Array).has("reg_wait")
	_talk("reg")
	_talk("reg")
	_say("quest_reg", offered and early and paced and Quests.cond("quest:high_reg"), "offered=%s early=%s paced=%s step=%s" % [offered, early, paced, Run.data.quests.get("high_reg", {}).get("step", -1)])
	# They still move after the land of the others has unloaded (a freed creature once stopped every one of them):
	# Sir Reginald, his race won, goes on through the tape.
	var live: Dictionary = high.get("_live")
	var came := 0
	for w: Array in H.WHO:
		if Sfx._streams.has("high_" + str(w[0])):
			came += 1
	var gone := 0
	for k: String in live:
		if not is_instance_valid((live[k] as Dictionary).get("n")):
			gone += 1
	for i in 200:
		high.call("_process", 0.05)
	var body: Variant = (live.get("reg", {}) as Dictionary).get("body")
	var through: float = (body as Node3D).position.z if is_instance_valid(body) else -1.0
	_say("alive", through > H.REG_TAPE, "z=%.2f gone=%d left=%d" % [through, gone, (high.get("_live") as Dictionary).size()])
	# Their voices (land/high_voice.gd): each of the nine has one, and coming up to them has already played some.
	var mute: Array = []
	for w: Array in H.WHO:
		if not bool((load("res://land/high_voice.gd") as GDScript).call(&"say", str(w[0]), 3.0)):
			mute.append(w[0])
	_say("voice", mute.is_empty() and came > 0, "mute=%s heard on the way up=%d" % [mute, came])
	_say("idle", not Quests.idle_lines("whistle").is_empty() and str(Quests.idle_lines("whistle")[0]).contains("seven"), str(Quests.idle_lines("whistle")))
	print("HIGH done")
	ow.get_tree().quit()


## A picture of the Nth of them, from the ledge's side, with the hero beside it.
func _picture(n: int) -> void:
	var w: Array = H.WHO[n]
	# `--high-done`: as they are once their quests are finished (six cups, the weathercock free, Sir Reginald through the tape).
	if "--high-done" in OS.get_cmdline_user_args():
		Quests.high()
		for q: String in Quests.QUESTS:
			if q.begins_with("high_"):
				Run.data.quests[q] = {"step": 0, "done": true}
	var e: Dictionary = await _visit(w[0])
	var at: Vector3 = e.get("pos", H.spot(w[0]))
	var off: Vector3 = w[4]
	var to: Vector2 = (w[5] as Vector2 - Vector2(off.x, off.z)).normalized()
	print("HIGH shot %d" % n)
	var frames := 0
	while true:
		frames += 1
		if frames == 240 or frames == 600:
			var live: Dictionary = _high().get("_live")
			var p: Dictionary = live.get(w[0], {})
			var cups := 0
			if p.get("n") is Node3D:
				for c in (p.n as Node3D).find_children("*", "MeshInstance3D", true, false):
					cups += 1
			print("HIGH state %s done=%s meshes=%d body_z=%.2f spin=%.2f keys=%s" % [w[0], Quests.cond("quest:high_table"), cups, (p.body as Node3D).position.z if p.get("body") is Node3D else -1.0, (p.spin as Node3D).rotation.y if p.get("spin") is Node3D else -1.0, p.keys()])
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		var fwd := Vector3(to.x, 0, to.y)
		var side := fwd.rotated(Vector3.UP, PI * 0.5 * (-1.0 if n == 2 else 1.0))
		var far := 3.6 if w.size() < 8 else 1.2 + float(w[6]) * 1.5
		ow.cam.position = at + fwd * 0.5 + side * far + Vector3(0, 1.3 * far / 3.6, 0)
		if w.size() > 7 and n != 7:
			# Daisy and Sir Reginald from the front quarter: their faces are the joke. (The hero stands in front of Billy.)
			ow.cam.position = at + fwd * far * 0.95 + side * far * 0.55 + Vector3(0, 0.5 * far, 0)
		ow.cam.look_at(at + fwd * 0.45 + Vector3(0, float(w[6]) * 0.42, 0))
		ow.cam.fov = 50.0
		await bots._ar_frame()

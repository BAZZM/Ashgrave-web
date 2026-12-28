extends "res://scripts/delf_bot.gd"
## ---- Who lives at the top of each climb (tools/check.js scenario `high`): `--autoplay=gather --delf-test --high`.
## Stands the hero beside each of overworld_high.gd's six, sees them drawn and in reach from up there, and plays their
## seven quests: the two feats with the real movement code (a fall from Brenda's nest, which must not count when it ends
## on a ledge; three jumps at the weathercock, where two are not enough), the rest by what each asks for. Prints
## "HIGH <name> ok=..." per check and "HIGH done". `--high-shot=N` holds a picture of the Nth of them instead.

const H := preload("res://scripts/overworld_high.gd")


## The hero on the ledge beside one of them, a step toward the ledge's middle, once its chunk is built.
func _visit(id: String) -> Dictionary:
	var row: Array = []
	for w: Array in H.WHO:
		if w[0] == id:
			row = w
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
	var gold0: int = Run.data.gold
	_say("quests", Quests.high() and Quests.QUESTS.has("high_table") and Quests.NPCS.get("gary", "") == "Gary", "n=%d" % Quests.QUESTS.size())
	# Each of them: drawn, named, and the one in reach from where the hero stands up there.
	for w: Array in H.WHO:
		var e: Dictionary = await _visit(w[0])
		var n: Variant = e.get("node")
		_say("who_" + str(w[0]), not e.is_empty() and n is Node3D and (n as Node3D).get_child_count() >= 2 and ow.near.get("id", "") == w[0] and ow.mover.on_top(),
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
	_say("idle", not Quests.idle_lines("whistle").is_empty() and str(Quests.idle_lines("whistle")[0]).contains("seven"), str(Quests.idle_lines("whistle")))
	print("HIGH done")
	ow.get_tree().quit()


## A picture of the Nth of them, from the ledge's side, with the hero beside it.
func _picture(n: int) -> void:
	var w: Array = H.WHO[n]
	var e: Dictionary = await _visit(w[0])
	var at: Vector3 = e.get("pos", H.spot(w[0]))
	var off: Vector3 = w[4]
	var to: Vector2 = (w[5] as Vector2 - Vector2(off.x, off.z)).normalized()
	print("HIGH shot %d" % n)
	while true:
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		var fwd := Vector3(to.x, 0, to.y)
		var side := fwd.rotated(Vector3.UP, PI * 0.5 * (-1.0 if n == 2 else 1.0))
		ow.cam.position = at + fwd * 0.5 + side * 3.6 + Vector3(0, 1.3, 0)
		ow.cam.look_at(at + fwd * 0.45 + Vector3(0, float(w[6]) * 0.42, 0))
		ow.cam.fov = 50.0
		await bots._ar_frame()

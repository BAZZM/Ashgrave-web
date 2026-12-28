extends "res://scripts/way_bot.gd"
## ---- The byways (game/land/byways.gd; docs/BYWAYS.md), loaded by way_bot.gd. `--autoplay=gather
## --delf-test --way-by-shot=<id>` holds a picture of one. `--way-by-test` goes to each, proves it stands on ground a
## hero can reach, and plays it through, the wrong way first where there is one, printing "BY <name> ok=..." and "BY done".

const By := "res://land/byways.gd"


func run() -> void:
	var by: GDScript = load(By)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--way-by-shot="):
			var id := a.trim_prefix("--way-by-shot=")
			var at: Vector2 = by.SITES[id][0]
			await _view([id, Vector3(at.x + 1.0, 2.6, at.y + 7.5), Vector3(at.x, 0.9, at.y), at + Vector2(4.2, 1.2), 70.0])
			return
	Run.data.erase("byway")
	Run.data.gold = int(Run.data.gold) + 100
	var gold0 := int(Run.data.gold)
	# The hat: taken, lost to a sprint, taken again and carried over.
	await _at(by, "bare")
	_use("bare")
	_ok("bare_asks", by.stage("hat") == 0 and _said("baht 'at"))
	await _at(by, "hat")
	_use("hat")
	_ok("hat_taken", by.stage("hat") == 1)
	_thing("hat").wind(12.5)
	_ok("hat_blown", by.stage("hat") == 0 and _said("gust"))
	_use("hat")
	_thing("hat").wind(9.5)
	_ok("hat_holds_at_a_run", by.stage("hat") == 1)
	await _at(by, "bare")
	_use("bare")
	_ok("hat_home", by.stage("hat") == 2 and _done(by, "hat"), "gold=+%d" % (int(Run.data.gold) - gold0))
	# The ducks: no vote from the middle, then with the Noes.
	await _at(by, "ducks")
	_use("ducks")
	var pond: Vector2 = by.SITES["ducks"][0]
	await _go(pond + Vector2(0.0, 2.6), 0.0)
	await _wait(10)
	_use("ducks")
	_ok("ducks_no_side", by.stage("ducks") == 1 and _said("stand with a side"))
	await _go(pond + Vector2(by.SIDES[1].x, by.SIDES[1].z), 0.0)
	await _wait(10)
	_use("ducks")
	_ok("ducks_voted", by.stage("ducks") == 3 and _said("Noes have it") and _done(by, "ducks"))
	# The bush: found three times, each time somewhere else.
	await _at(by, "bush")
	var spots := []
	for k in 3:
		var e := _ent("bush")
		spots.append(e.pos)
		await _go(Vector2(e.pos.x + 1.2, e.pos.z + 1.2), 0.0)
		await _wait(10)
		_use("bush")
		await _wait(6)
	_ok("bush_moved", (spots[0] as Vector3).distance_to(spots[1]) > 6.0 and (spots[1] as Vector3).distance_to(spots[2]) > 6.0, "stage=%d" % by.stage("bush"))
	_ok("bush_found", by.stage("bush") == 3 and _done(by, "bush"))
	# The queue: stepping out sends it back; waiting three turns and moving up each time gets the sword.
	await _at(by, "queue")
	_use("queue")
	var line: Node = _thing("queue")
	var stone: Vector2 = by.SITES["queue"][0]
	await _go(stone + Vector2(6.0, -6.0), 0.0)
	for k in 3000:
		await _wait(1)
		if line.gone < 0:
			break
	_ok("queue_lost", line.gone < 0 and _said("stepped out"))
	await _at(by, "queue")
	_use("queue")
	for k in 9000:
		var slot: Vector3 = line._slot(3)
		await _go(stone + Vector2(slot.x, slot.z), 0.0)
		await _wait(1)
		if line.gone >= 3 or line.gone < 0:
			break
	_ok("queue_waited", line.gone == 3, "gone=%d" % line.gone)
	await _go(stone + Vector2(1.2, 1.6), 0.0)
	await _wait(10)
	_use("queue")
	_ok("queue_sword", by.stage("queue") == 2 and _done(by, "queue"))
	# The well: three goes, and then it is shut.
	await _at(by, "well")
	var g1 := int(Run.data.gold)
	for k in 4:
		_use("well")
	_ok("well_shut", by.stage("well") == 3 and int(Run.data.gold) - g1 == 1 + 2 + 200 and _said("GONE WISHING"), "gold=+%d" % (int(Run.data.gold) - g1))
	# The fingerpost: stopped wrong, then right.
	await _at(by, "finger")
	_use("finger")
	var post: Node = _thing("finger")
	var head: Node3D = post._parts.head
	for k in 3000:
		await _wait(1)
		if absf(angle_difference(head.rotation.y, post._true())) > 2.6:
			break
	_use("finger")
	_ok("finger_wrong", by.stage("finger") == 1 and _said("away from Saltcote"))
	for k in 3000:
		await _wait(1)
		if absf(angle_difference(head.rotation.y, post._true())) < 0.2:
			break
	_use("finger")
	_ok("finger_right", by.stage("finger") == 2 and _done(by, "finger"))
	var done: Array = by.by().get("done", [])
	_ok("all_done", done.size() == by.COUNTED.size() and _said("all 6"), "done=%d" % done.size())
	_ok("paid", int(Run.data.gold) - gold0 == 250 + 180 + 220 + 240 + 203 + 180 + 500, "gold=+%d" % (int(Run.data.gold) - gold0))
	await _old(by)
	print("BY done")
	ow.get_tree().quit()


## The old land's six.
func _old(by: GDScript) -> void:
	var gold0 := int(Run.data.gold)
	# The derby: a losing bet, then a winning one.
	await _at(by, "snails")
	_use("snails")
	var board: Node = _thing("snails")
	var derby: Vector2 = by.SITES["snails"][0]
	for good in [false, true]:
		var lane: int = (board.winner() + (0 if good else 1)) % 3
		await _go(derby + Vector2(by.LANES[lane] * 1.6, 1.7), 0.0)
		await _wait(10)
		var before := int(Run.data.gold)
		_use("snails")
		for k in 9000:
			await _wait(1)
			if not board.racing:
				break
		_ok("snails_won" if good else "snails_lost", int(Run.data.gold) - before == (30 if good else -10) and (by.stage("snails") == 2) == good, "gold=%+d" % (int(Run.data.gold) - before))
		for k in 400:
			await _wait(1)
			if board._coin <= 0.0:
				break
	# The badger: three times behind the hero, then the purse.
	await _at(by, "tanuki")
	_use("tanuki")
	var home: Vector2 = by.SITES["tanuki"][0]
	for k in 3:
		var far := home + Vector2(26.0, 0).rotated(1.3 * k)
		await _go(far, 0.0)
		await _wait(4)
		await _go(far + Vector2(0.6, 0), 0.0)
		for f in 900:
			await _wait(1)
			if by.stage("tanuki") == 2 or (_ent("tanuki").pos as Vector3).distance_to(ow.hero_pos) < 4.0:
				break
	_ok("tanuki_follows", by.stage("tanuki") == 2 and (_ent("tanuki").pos as Vector3).distance_to(ow.hero_pos) < 4.0, "stage=%d" % by.stage("tanuki"))
	_use("tanuki")
	_ok("tanuki_purse", by.stage("tanuki") == 3 and _done(by, "tanuki"))
	# The choir: a wrong note, then the hymn.
	await _at(by, "choir")
	_use("choir")
	var choir: Node = _thing("choir")
	var pond: Vector2 = by.SITES["choir"][0]
	for go in 2:
		for k in 2000:
			await _wait(1)
			if choir.show_i < 0:
				break
		var notes: Array = [by.HYMN[1]] if go == 0 else by.HYMN
		for n: int in notes:
			await _go(pond + Vector2(0.0, 3.6), 0.0)
			await _wait(6)
			await _go(pond + Vector2(by.PADS[n].x, by.PADS[n].z), 0.0)
			await _wait(6)
		if go == 0:
			_ok("choir_wrong", by.stage("choir") == 1 and _said("not in the hymn"))
	_ok("choir_sung", by.stage("choir") == 2 and _done(by, "choir"))
	# The candle: left to the wind, then kept.
	await _at(by, "flame")
	_use("flame")
	var candle: Node = _thing("flame")
	var ash: Vector2 = by.SITES["flame"][0]
	await _go(ash + Vector2(6.0, 6.0), 0.0)
	for k in 3000:
		await _wait(1)
		if not candle.keeping:
			break
	_ok("flame_out", by.stage("flame") == 0 and _said("Off and on"))
	_use("flame")
	for k in 9000:
		await _go(ash + Vector2.from_angle(candle.gale) * 1.2, 0.0)
		await _wait(1)
		if not candle.keeping:
			break
	_ok("flame_kept", by.stage("flame") == 2 and _done(by, "flame"), "stage=%d" % by.stage("flame"))
	# The door: walked through shut, knocked at, walked through open.
	await _at(by, "door")
	var door: Vector2 = by.SITES["door"][0]
	for go in 2:
		await _go(door + Vector2(0.0, 1.2), 0.0)
		await _wait(8)
		await _go(door + Vector2(0.0, -1.2), 0.0)
		await _wait(8)
		if go == 0:
			_ok("door_shut", by.stage("door") == 0 and _said("FELT that"), str(Run.captions[-1]).left(50) if not Run.captions.is_empty() else "none")
			_use("door")
			_use("door")
	_ok("door_through", by.stage("door") == 3 and _done(by, "door"), "stage=%d" % by.stage("door"))
	# The cloud: walked round behind and into the fold.
	await _at(by, "cloud")
	_use("cloud")
	var doris: Node = _thing("cloud")
	var field: Vector2 = by.SITES["cloud"][0]
	var pen := Vector2(by.PEN.x, by.PEN.z)
	for k in 6000:
		var c := Vector2(doris.cloud_at.x, doris.cloud_at.z)
		await _go(field + c - (pen - c).normalized() * 1.5, 0.0)
		await _wait(1)
		if by.stage("cloud") == 2:
			break
	_ok("cloud_folded", by.stage("cloud") == 2 and _done(by, "cloud"), "at=%.1f,%.1f" % [doris.cloud_at.x, doris.cloud_at.z])
	_ok("old_all", _said("all 6") and int(by.by().get("paid_w", 0)) == 6)
	_ok("old_paid", int(Run.data.gold) - gold0 == 20 + 230 + 230 + 260 + 200 + 240 + 500, "gold=+%d" % (int(Run.data.gold) - gold0))


func _ok(name: String, ok: bool, kv := "") -> void:
	print("BY %s ok=%s %s" % [name, ok, kv])


func _said(words: String) -> bool:
	for k in mini(4, Run.captions.size()):  # another voice of the land may have spoken since
		if str(Run.captions[-1 - k]).contains(words):
			return true
	return false


func _done(by: GDScript, id: String) -> bool:
	return (by.by().get("done", []) as Array).has(id)


func _ent(id: String) -> Dictionary:
	for e: Dictionary in ow.ents:
		if e.id == "by_" + id:
			return e
	return {}


func _thing(id: String) -> Node:
	return _ent(id).get("node")


## Stands the hero beside a site and proves it is there to be used, on ground inside the land.
func _at(by: GDScript, id: String) -> void:
	var at: Vector2 = by.SITES[id][0]
	await _go(at + Vector2(1.6, 2.2), 0.0)
	await _wait(40)
	_no_foes()
	_ok("stands_" + id, not _ent(id).is_empty() and Land.in_bounds(at.x, at.y) and absf(ow.hero_pos.y - Land.walk_height(ow.hero_pos.x, ow.hero_pos.z)) < 1.0, "at=%.0f,%.0f y=%.1f" % [at.x, at.y, ow.hero_pos.y])


func _use(id: String) -> void:
	var e := _ent(id)
	if e.is_empty():
		return
	ow.near = e
	ow.interaction.interact()

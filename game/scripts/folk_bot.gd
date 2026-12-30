extends "res://scripts/byway_bot.gd"
## ---- The people at the regions' buildings (game/land/folk.gd; docs/ODD_JOBS.md), loaded by way_bot.gd. `--autoplay=gather
## --delf-test --way-folk-shot=<id>` holds a picture of one. `--way-folk-test` goes to each, proves it stands on ground a hero
## can reach, and plays the eight jobs, the wrong way first, printing "FOLK <name> ok=..." and "FOLK done".

const Regions := "res://land/regions.gd"
const Folk := "res://land/folk.gd"

var _spot := {}


func run() -> void:
	var by: GDScript = load(Folk)
	for s: Array in by.spots(load(Regions).rows()):
		_spot[s[0]] = s
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--way-folk-shot="):
			var id := a.trim_prefix("--way-folk-shot=")
			var st := int(_arg("--folk-stage=", "0"))
			by.by()[id] = st
			var at := Vector2(_spot[id][1].x, _spot[id][1].y)
			var out := Vector2(0, 1).rotated(-float(_spot[id][2]))
			var eye := at + out * float(_arg("--folk-far=", "5.6")) + out.rotated(-1.4) * 1.6
			var look := at + out * 0.6
			await _view([id, Vector3(eye.x, 2.7, eye.y), Vector3(look.x, 1.0, look.y), at + out.rotated(1.2) * 4.6, 70.0])
			return
	_ok("everyone", _spot.size() == by.JOBS.size() + by.TALK.size(), "n=%d" % _spot.size())
	Run.data.erase("byway")
	var gold0 := int(Run.data.gold)
	var only := _arg("--folk-only=", "")  # to mend some: say which, with commas
	for id: String in by.TALK if only == "" else {}:
		await _at(by, id)
		var before := Run.captions.size()
		_use(id)
		_use(id)
		_ok("talks_" + id, Run.captions.size() >= mini(before + 2, 2) and Run.captions[-1] != Run.captions[-2])
	for id: String in by.JOBS:
		if only == "" or id in only.split(","):
			await call("_" + id, by)
	_ok("all_done", _said("all 8"))
	_ok("paid", int(Run.data.gold) - gold0 == 220 + 230 + 240 + 240 + 260 + 220 + 250 + 240 + 800, "gold=+%d" % (int(Run.data.gold) - gold0))
	var c: Vector3 = _spot["flash"][1]
	var builds: Array = Run.data.builds.duplicate()
	Run.data.builds.append(["watch", c.x, c.y, 0])
	for k in 400:
		await _wait(1)
		if _ent("flash").is_empty():
			break
	_ok("leaves_a_home", _ent("flash").is_empty())
	Run.data.builds = builds
	print("FOLK done")
	ow.get_tree().quit()


## The crows: a slow walk moves none, a run moves each twice.
func _crows(by: GDScript) -> void:
	var n := await _job(by, "crows")
	for k in 40:
		n._crows(0.05, 1.0)
	_ok("crows_stay", n.left() == by.CROWS)
	for k in 60:
		if n.left() == 0:
			break
		for c: Dictionary in n._crow:
			if not c.gone and c.air < 0.0:
				await _stand(n, by.PERCH[c.at] + Vector3(0, 0, 1.0))
				n._crows(0.01, 9.0)
				break
		await _wait(8)
	_ok("crows_gone", by.stage("crows") == 2 and _done(by, "crows"))


## The pots: raw, late, and three at the right colour.
func _pots(by: GDScript) -> void:
	var n := await _job(by, "pots")
	_use("pots")
	_ok("pots_raw", n.pots == 0 and _said("Raw"))
	n.heat = 0.85
	_use("pots")
	_ok("pots_late", n.pots == 0 and _said("Late"))
	n.heat = 0.99
	await _until(func() -> bool: return n.heat < 0.0, n)
	_ok("pots_puddle", n.heat < 0.0 and _said("puddle"))
	_use("pots")
	for k in 3:
		await _until(func() -> bool: return n.ripe(), n)
		_use("pots")
	_ok("pots_done", by.stage("pots") == 2 and _done(by, "pots"))


## The eel: a wrong basket, then three right ones.
func _eel(by: GDScript) -> void:
	var n := await _job(by, "eel")
	for k in 4:
		await _until(func() -> bool: return not n.shuffling and n.open_t <= 0.0, n)
		var at: int = (n.eel_at() + (1 if k == 0 else 0)) % 3
		await _stand(n, Vector3(by.BASKETS[at], 0, 2.4))
		_use("eel")
		if k == 0:
			_ok("eel_wrong", n.round_n == 0 and _said("boot"))
	_ok("eel_found", by.stage("eel") == 2 and _done(by, "eel"))


## The carver: a fidget starts it again.
func _pose(by: GDScript) -> void:
	var n := await _job(by, "pose")
	await _stand(n, by.PLINTH)
	await _until(func() -> bool: return n.pose_t > 1.5, n)
	await _stand(n, by.PLINTH + Vector3(0.3, 0, 0))
	await _wait(2)
	_ok("pose_moved", n.pose_t < 1.0 and _said("MOVED"))
	await _until(func() -> bool: return by.stage("pose") == 2, n)
	_ok("pose_held", _done(by, "pose") and n._parts.you.visible)


## The pagoda: not with four wedges.
func _wedges(by: GDScript) -> void:
	var n := await _job(by, "wedges")
	for k in by.WEDGES.size():
		if k == 4:
			_use("wedges")
			_ok("wedges_short", by.stage("wedges") == 1 and _said("1 to find"))
		await _stand(n, by.WEDGES[k])
		await _wait(3)
		_ok("wedge_%d" % k, n.got.has(k) and _level(), _off(n, by.WEDGES[k]))
	await _stand(n, Vector3(1.4, 0, 0.6))
	_use("wedges")
	_ok("wedges_in", by.stage("wedges") == 2 and _done(by, "wedges"))


## The tea: the first cup to the wrong guest.
func _tea(by: GDScript) -> void:
	var n := await _job(by, "tea")
	await _stand(n, by.GUESTS[0] + Vector3(0, 0, 1.0))
	await _wait(3)
	_ok("tea_wrong", n.served.is_empty() and _said("says the duck"), _off(n, by.GUESTS[0]) + " cup=%d" % n.cup)
	for k in 3:
		await _stand(n, by.GUESTS[n.cup] + Vector3(0, 0, 1.0))
		await _wait(3)
		if n.served.size() < 3:
			await _stand(n, Vector3(1.0, 0, 1.6))
			_use("tea")
	_ok("tea_served", by.stage("tea") == 2 and _done(by, "tea"))


## The sword: stopping lets it go cold; three times round does it.
func _edge(by: GDScript) -> void:
	var n := await _job(by, "edge")
	n._idle = 2.9
	await _until(func() -> bool: return not n.lapping, n)
	_ok("edge_cold", by.stage("edge") == 1 and _said("gone cold"))
	_use("edge")
	var mid := Vector2(n.piece_pos.x, n.piece_pos.z)
	var from := Vector2(ow.hero_pos.x, ow.hero_pos.z) - mid
	var clear := true
	for k in 90:
		var p := mid + from.normalized().rotated(TAU * k / 28.0) * 6.2
		_set_down(p)
		clear = clear and _level()
		await _wait(1)
		if by.stage("edge") == 2:
			break
	_ok("edge_done", by.stage("edge") == 2 and _done(by, "edge") and clear, "laps=%.2f clear=%s" % [n.laps(), clear])


## The lantern: one too many, then three right.
func _flash(by: GDScript) -> void:
	var n := await _job(by, "flash")
	for k in 4:
		await _until(func() -> bool: return n._sent < 0.0 and n.flashes > 0, n)
		for i in n.flashes + (1 if k == 0 else 0):
			_use("flash")
		await _until(func() -> bool: return n.flashes == 0 or by.stage("flash") == 2, n)
		if k == 0:
			_ok("flash_wrong", n.msgs == 0 and _said("torn it"))
		if by.stage("flash") == 1:
			_use("flash")
	_ok("flash_done", by.stage("flash") == 2 and _done(by, "flash"))


func _arg(key: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key):
			return a.trim_prefix(key)
	return other


func _ok(name: String, ok: bool, kv := "") -> void:
	print("FOLK %s ok=%s %s" % [name, ok, kv])


func _ent(id: String) -> Dictionary:
	for e: Dictionary in ow.ents:
		if e.id == "folk_" + id:
			return e
	return {}


## On the ground, not on top of something or in the air.
func _level() -> bool:
	return absf(ow.hero_pos.y - Land.walk_height(ow.hero_pos.x, ow.hero_pos.z)) < 0.6


func _at(by: GDScript, id: String) -> void:
	var c: Vector3 = _spot[id][1]
	var out := Vector2(0, 1).rotated(-float(_spot[id][2])).rotated(-1.57 if id == "wedges" else 0.0)
	await _go(Vector2(c.x, c.y) + out * 1.7, 0.0)
	for k in 200:
		await _wait(2)
		if not _ent(id).is_empty():
			break
	await _wait(6)
	_no_foes()
	var off := Vector2(ow.hero_pos.x - c.x, ow.hero_pos.z - c.y).length()
	_ok("stands_" + id, not _ent(id).is_empty() and Land.in_bounds(c.x, c.y) and _level() and off < 2.4, "at=%.0f,%.0f y=%.1f off=%.1f" % [c.x, c.y, ow.hero_pos.y, off])


func _job(by: GDScript, id: String) -> Node:
	await _at(by, id)
	_use(id)
	_ok("asks_" + id, by.stage(id) == 1)
	return _thing(id)


## How far the hero stands from a place in the job's own metres.
func _off(n: Node3D, local: Vector3) -> String:
	var g := n.transform * local
	return "free=%s " % ow.mover.is_free(g) + "off=%.1f,%.1f of %.0f,%.0f" % [ow.hero_pos.x - g.x, ow.hero_pos.z - g.z, g.x, g.z]


func _set_down(p: Vector2) -> void:
	ow.hero_pos = Vector3(p.x, Land.walk_height(p.x, p.y), p.y)
	ow.hero.position = ow.hero_pos
	ow.mover.reset_motion()


## Puts the hero at a place in the job's own metres, and lets the land push them out of anything solid there.
func _stand(n: Node3D, local: Vector3) -> void:
	var g := n.transform * local
	_set_down(Vector2(g.x, g.z))
	await _wait(3)


## Waits for something, with the clock of job `n` hurried on.
func _until(done: Callable, n: Node) -> void:
	for k in 3000:
		if done.call():
			return
		for i in 3:
			n._process(0.05)
			if done.call():
				return
		await _wait(1)

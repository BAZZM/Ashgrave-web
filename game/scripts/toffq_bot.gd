extends RefCounted
## Toffley's five quests, played on the mid-game test save (tools/check.js scenario `toff-quests`):
## `--autoplay=gather --questbot=toff --start=act2 [--pick=N]`. Loaded by overworld_bot.gd only for that argument.
## Each quest is taken from its giver, every step done through the game's own hooks, and the reward read back from
## the save. The hero walks the roads by the real movement code (overworld_guide.gd's route), presses E at people and
## fights real duels with nothing cut from the foe or added to the hero. The one shortcut is that the materials a
## bring step asks for are granted. It prints TOFFQ lines and ends "TOFFQ DONE quests=N/5 fails=N".

const DT := 1.0 / 60.0
const ORDER := ["toff_hat", "toff_cure", "toff_rascals", "toff_rings", "toff_skirt"]
const ROMBALD := "rombald"
const CRAG := Rect2(388, 141, 26, 20)  # the Cow, both tiers

var bots
var ow
var _g  # overworld_guide.gd, for its road routes
var _bad: Array = []  # what went wrong in the quest in hand
var _walked := 0.0
var _jumps := 0
var _wild_fights := 0


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _fail(why: String) -> void:
	_bad.append(why)
	bots.qb_fail(why)


func _need(ok: bool, what: String) -> void:
	if ok:
		print("CHECK ok %s" % what)
	else:
		_fail(what)


func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _place(id: String) -> Vector2:
	for pl in Land.PLACES:
		if pl.id == id:
			return pl.pos
	return Vector2.ZERO


# ---------------------------------------------------------------- walking and fighting

## Waits out any duel; returns what it ended as, or {} with none.
func _duel() -> Dictionary:
	var d = ow.duel
	if d == null:
		return {}
	var out := {"foe": d.def.display_name, "max": d.player_max_hp, "foe_max": d.def.max_hp}
	var guard := 0
	while ow.duel != null and guard < 20000:
		guard += 1
		if is_instance_valid(d):
			out["time"] = d.stats.time
			out["hp"] = d.p_hp
			out["foe_hp"] = d.e_hp
			out["hits"] = d.stats.hits_taken
			out["result"] = d.result
		await bots._ar_frame()
	await bots._ar_frame()
	return out


func _report(tag: String, r: Dictionary) -> void:
	print("TOFFQ duel %s foe=%s won=%s time=%.1f hits_taken=%d hp=%.0f/%.0f foe_hp=%.0f/%.0f level=%d" % [tag, str(r.get("foe", "?")).replace(" ", "_"),
		str(r.get("foe_hp", 1.0) <= 0.0), r.get("time", 0.0), r.get("hits", 0), r.get("hp", 0.0), r.get("max", 0.0), r.get("foe_hp", 0.0), r.get("foe_max", 0.0), Run.combat_level()])


## On foot to within `stop` of `to`, along the roads. False when it could not get there.
func _walk(to: Vector2, stop: float) -> bool:
	var path: PackedVector2Array = _g.route(_xz(ow.hero_pos), to)
	var i := 1
	var steps := 0
	var mark := _xz(ow.hero_pos)
	var side := 0.0
	var side_left := 0
	var turn := 1.0
	var limit := 3000
	for k in path.size() - 1:
		limit += int(path[k].distance_to(path[k + 1]) * 40.0)
	await bots._ar_ready(ow.hero_pos)
	# While walking the frame's own movement is held off (agreal_intercept); it also holds the land's streaming, so
	# every wait for chunks is made with it let go.
	bots._ar_on = true
	var chunk: Vector2i = ow.terrain._chunk_of(ow.hero_pos)
	while steps < limit:
		steps += 1
		var here := _xz(ow.hero_pos)
		if here.distance_to(to) <= stop:
			break
		while i < path.size() - 1 and here.distance_to(path[i]) < 2.5:
			i += 1
		var v := path[i] - here
		var yaw := atan2(-v.x, -v.y) + (side if side_left > 0 else 0.0)
		side_left -= 1
		ow.hero_yaw = yaw
		ow.cam_yaw = yaw
		bots._ar_step(DT, Vector2(0, -1), true)
		_walked += here.distance_to(_xz(ow.hero_pos))
		if steps % 45 == 0:
			if _xz(ow.hero_pos).distance_to(mark) < 1.0:
				# Held by something: a jump, and a few steps to one side, the other side next time.
				if ow.mover.try_jump():
					_jumps += 1
				turn = -turn
				side = 1.4 * turn
				side_left = 40
			mark = _xz(ow.hero_pos)
		var now: Vector2i = ow.terrain._chunk_of(ow.hero_pos)
		if now != chunk:
			chunk = now
			bots._ar_on = false
			await bots._ar_ready(ow.hero_pos)
			bots._ar_on = true
		if ow.duel != null:
			# A foe on the way: the fight is the game's own.
			bots._ar_on = false
			_wild_fights += 1
			_report("on-the-way", await _duel())
			bots._ar_on = true
	bots._ar_on = false
	return _xz(ow.hero_pos).distance_to(to) <= stop


## Walk to a place or a person. A walk that fails is a fault, and the hero is then set down there so the rest is checked.
func _go(id: String, stop := 6.0) -> void:
	var to := _place(id)
	# The crag stands between the road below it and the moor behind: a player goes round its east end, and the routes
	# (overworld_guide.gd) know water and walls, not rock.
	var here := _xz(ow.hero_pos)
	if range(33).any(func(i: int) -> bool: return CRAG.has_point(here.lerp(to, i / 32.0))):
		var round_: Array = [Vector2(422, 134), Vector2(422, 163)]
		if here.y > CRAG.get_center().y:
			round_.reverse()
		for p: Vector2 in round_:
			await _walk(p, 3.0)
	if not await _walk(to, stop):
		_fail("could not walk to %s: held at %.1f,%.1f, %.1f short" % [id, ow.hero_pos.x, ow.hero_pos.z, _xz(ow.hero_pos).distance_to(to)])
		bots._ar_put(Vector3(to.x + 3.0, 0, to.y))
		await bots._ar_ready(ow.hero_pos)


func _talk(npc: String) -> Array:
	await _go(npc)
	_report_if(await _duel())
	return await bots._qb_talk(npc)


func _report_if(r: Dictionary) -> void:
	if not r.is_empty():
		_wild_fights += 1
		_report("on-the-way", r)


# ---------------------------------------------------------------- the two fights

## The land's foes of `wilds` out on the moor, fought one at a time until done.call().
func _hunt(wilds: Array, done: Callable) -> void:
	var spots: Array = []
	for x in range(int(Land.EAST_X) + 10, int(Land.X_MAX), 16):
		for z in range(100, 200, 16):
			if Land.in_bounds(x, z) and not Land.is_water(x, z) and Land.biome(x, z) == "moor":
				spots.append(Vector2(x, z))
	spots.sort_custom(func(a, b): return a.distance_squared_to(_xz(ow.hero_pos)) < b.distance_squared_to(_xz(ow.hero_pos)))
	var si := 0
	var tries := 0
	var losses := 0
	while not done.call() and tries < 60 and losses < 3:
		tries += 1
		var f: Dictionary = bots._qb_foe(wilds)
		if f.is_empty():
			var s: Vector2 = spots[si % spots.size()]
			si += 1
			if not await _walk(s, 4.0):
				bots._ar_put(Vector3(s.x, 0, s.y))
				await bots._ar_ready(ow.hero_pos)
			await bots._qb_frames(8)
			continue
		await _walk(_xz(f.pos), 3.0)
		if done.call():
			break
		if ow.duel == null:
			if f.node == null or not is_instance_valid(f.node):
				continue
			ow.duels._start_duel(f)
		var r := await _duel()
		_report("kill", r)
		if r.get("foe_hp", 1.0) > 0.0:
			losses += 1
		await bots._qb_frames(2)
		await bots._lt_collect()
	if not done.call():
		_fail("could not put down enough of %s (%d duels tried, %d lost)" % [str(wilds), tries, losses])


func _rombald_ents() -> Array:
	var q = ow.duels.qfoes
	if q == null:
		return []
	return q.ents.filter(func(e: Dictionary) -> bool: return e.quest == ROMBALD and is_instance_valid(e.node))


## By the Cow and Calf long enough for a quest foe that is due to stand (they are asked for once a second).
func _wait_foes() -> void:
	for i in 180:
		await bots._ar_frame()


func _absent(when: String) -> void:
	await _go("cowcalf", 8.0)
	await _wait_foes()
	_need(_rombald_ents().is_empty(), "Rombald is not at his place %s" % when)


func _fight_rombald(done: Callable) -> void:
	await _go("cowcalf", 8.0)
	await _wait_foes()
	var ents := _rombald_ents()
	_need(ents.size() == 1, "Rombald stands at his place while his quest asks (found %d)" % ents.size())
	if ents.is_empty():
		return
	var e: Dictionary = ents[0]
	var at := _xz(e.pos)
	var ground := Land.walk_height(at.x, at.y)
	var top: float = ow.terrain.top_under(at.x, at.y, ground + 6.0)
	var free := 0
	for i in 16:
		var q := at + Vector2.from_angle(TAU * i / 16.0) * 1.8
		if ow.mover.is_free(Vector3(q.x, 0, q.y)):
			free += 1
	print("TOFFQ rombald at=%.1f,%.1f ground=%.2f top=%.2f blocked=%s free_round=%d/16 crag=%s" % [at.x, at.y, ground, top, ow.terrain._blocked(e.pos),
		free, "boxes" if (load("res://scripts/overworld_toff.gd") as GDScript).call(&"models") == null else "models"])
	_need(not ow.terrain._blocked(e.pos) and top <= ground + 0.1 and free >= 10, "Rombald stands on open ground, not in rock")
	# From the place on the road to him on foot, and no teleport if that fails.
	var spot := _place("cowcalf")
	bots._ar_put(Vector3(spot.x, 0, spot.y))
	await bots._ar_ready(ow.hero_pos)
	var tries := 0
	while not done.call() and tries < 3:
		tries += 1
		var there: bool = await _walk(at, 2.6)
		_need(there or ow.duel != null, "Rombald can be walked to (hero %.1f,%.1f)" % [ow.hero_pos.x, ow.hero_pos.z])
		if ow.duel == null:
			await bots._qb_frames(3)
			var prompt: String = ow.prompt()
			_need(prompt.contains("FIGHT"), "Rombald is offered as a fight (prompt %s)" % prompt)
			ow.interact()
			await bots._ar_frame()
			if ow.duel == null:
				_fail("E at Rombald started no duel")
				return
		var r := await _duel()
		_report("rombald", r)
		await bots._qb_frames(2)
		await bots._lt_collect()
	_need(done.call(), "Rombald is beaten")


# ---------------------------------------------------------------- the quests

func _snap(r: Dictionary) -> Dictionary:
	var out := {"gold": int(Run.data.gold), "xp": {}, "mats": {}}
	for sk in r.get("xp", {}):
		out.xp[sk] = Run.skill_xp(sk)
	for m in r.get("mats", {}):
		out.mats[m] = Run.mat(m)
	return out


func _paid(id: String, before: Dictionary) -> void:
	var r: Dictionary = Quests.QUESTS[id].reward
	_need(int(Run.data.gold) - before.gold == int(r.get("gold", 0)), "%s paid %d garlic (paid %d)" % [id, r.get("gold", 0), int(Run.data.gold) - before.gold])
	for sk in before.xp:
		var want := int(round(int(r.xp[sk]) * Craft.XP_RATE))
		_need(Run.skill_xp(sk) - int(before.xp[sk]) == want, "%s gave %d %s xp (gave %d)" % [id, want, sk, Run.skill_xp(sk) - int(before.xp[sk])])
	for m in before.mats:
		_need(Run.mat(m) - int(before.mats[m]) == int(r.mats[m]), "%s gave %d %s (gave %d)" % [id, r.mats[m], m, Run.mat(m) - int(before.mats[m])])


func _quest(id: String) -> void:
	var q: Dictionary = Quests.QUESTS[id]
	_need(Quests.offerable(id), "%s is offered on this save" % id)
	if id == "toff_skirt":
		await _absent("before the quest is taken")
	await _go(q.giver)
	_report_if(await _duel())
	_need(Quests.marker(q.giver) == "!", "%s's mark is over %s" % [id, q.giver])
	await bots._qb_talk(q.giver)
	if not Quests.started(id):
		_fail("%s did not start at %s" % [id, q.giver])
		return
	var guard := 0
	while Quests.active(id) and guard < 10:
		guard += 1
		var st := Quests.step(id)
		var cur: int = bots._qb_state(id)
		var last: bool = cur == q.steps.size() - 1
		var moved := func() -> bool: return bots._qb_state(id) != cur
		match st.do:
			"reach":
				await _go(st.place)
				await bots._qb_reach(st.place)
			"kill":
				if (st.foes as Array)[0] == ROMBALD:
					await _fight_rombald(moved)
				else:
					await _hunt(st.foes, moved)
			"bring", "talk", "choose":
				var npc := Quests.step_to(st)
				await _go(npc)
				_report_if(await _duel())
				if st.do == "bring":
					bots._qb_need(st.mats)
				var held := {}
				for m in st.get("mats", {}):
					held[m] = Run.mat(m)
				var before := _snap(q.reward)
				await bots._qb_talk(npc)
				for m in held:
					_need(Run.mat(m) == int(held[m]) - int(st.mats[m]), "%s: %d %s handed over" % [id, st.mats[m], m])
				if last and not Quests.active(id):
					_paid(id, before)
			_:
				_fail("%s has a step this bot does not know: %s" % [id, st.do])
				return
		if not moved.call():
			_fail("%s stayed at step %d (%s)" % [id, cur, st.do])
			return
		print("TOFFQ step %s %d/%d done" % [id, cur + 1, q.steps.size()])
	_need(bots._qb_state(id) == 99, "%s is done" % id)
	_need(Quests.marker(q.giver) == "" or q.giver == "maryjane" or q.giver == "hetty", "%s leaves no mark over %s" % [id, q.giver])
	if id == "toff_skirt":
		await _absent("after he is beaten")


func run() -> void:
	_g = (load("res://scripts/overworld_guide.gd") as GDScript).new(Node3D.new())
	print("TOFFQ start test=%s combat=%d pick=%d quality=%s" % [Run.test_start, Run.combat_level(), bots._qb_pick, Run.quality_level()])
	await bots._ar_ready(ow.hero_pos)
	bots._qb_audit()
	var audit_fails := int(Engine.get_meta("qb_fails", 0))
	var done := 0
	for id in ORDER:
		_bad = []
		var t0 := Time.get_ticks_msec()
		await _quest(id)
		var ok: bool = _bad.is_empty() and bots._qb_state(id) == 99
		if ok:
			done += 1
		print("TOFFQ quest %s %s %ds %s" % [id, "ok" if ok else "FAIL", (Time.get_ticks_msec() - t0) / 1000, " | ".join(_bad)])
	var bad: Array = ow.hud.journal_check()
	if not bad.is_empty():
		bots.qb_fail("journal text overflows for %s" % str(bad))
	var fails := int(Engine.get_meta("qb_fails", 0))
	print("TOFFQ walked=%.0f jumps=%d fights_on_the_way=%d audit_fails=%d" % [_walked, _jumps, _wild_fights, audit_fails])
	(_g.ow as Node).free()
	print("TOFFQ DONE quests=%d/%d fails=%d" % [done, ORDER.size(), fails])
	ow.get_tree().quit()

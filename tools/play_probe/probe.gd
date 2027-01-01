extends Node
## Plays the shipped game with key, touch and mouse events alone and writes down what happened (tools/play_probe.py puts it in a scratch
## pack as an autoload: the game itself never holds it). It sets no garlic, level, item or position in `--probe=route`; the
## fights of `--probe=one` are set up from a table and carry their own xp, mastery and garlic from one to the next.
## Lines begin with PROBE. Times are the game's own seconds.

const DIRS := {"L": KEY_LEFT, "R": KEY_RIGHT, "U": KEY_UP, "D": KEY_DOWN}

var args := {}
var rng := RandomNumberGenerator.new()
var clock := 0.0
var held := {}
var fights := 0
var snags: Array = []
var hands := {"miss": 0.1, "pace": 0.22, "plan": "win"}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	for a: String in OS.get_cmdline_user_args():
		# (`--player` is the same by a name the game does not take for a test's: its cutscenes and boss cards play)
		if a.begins_with("--player"):
			a = "--probe" + a.trim_prefix("--player")
		if a.begins_with("--probe"):
			args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1) if a.contains("=") else "1"
	rng.seed = int(args.get("probe-seed", "1"))
	seed(rng.seed)
	if args.has("probe-xp"):
		(load("res://scripts/craft.gd") as GDScript).set(&"XP_RATE", float(args["probe-xp"]))
	hands.miss = float(args.get("probe-miss", "0.1"))
	match str(args.get("probe", "")):
		"route": route.call_deferred()
		"one":
			_carry()  # before the first scene reads the save
			one.call_deferred()
		"walk": walk_only.call_deferred()


func _process(delta: float) -> void:
	clock += delta


func say(s: String) -> void:
	print("PROBE t=%.1f %s" % [clock, s])


func ow() -> Node:
	return get_tree().current_scene


func tick() -> void:
	await get_tree().process_frame


func wait(sec: float) -> void:
	var to := clock + sec
	while clock < to:
		await tick()


func key(code: int, down: bool) -> void:
	if held.get(code, false) == down:
		return
	held[code] = down
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: int) -> void:
	key(code, true)
	await tick()
	await tick()
	key(code, false)
	await tick()


func let_go() -> void:
	for k in held.keys():
		key(k, false)


func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await tick()
		await tick()


func purse() -> String:
	var d: Dictionary = Run.data
	return "garlic=%d flasks=%d combat=%d vit=%d blade=%d guard=%d" % [int(d.gold), int(d.potions), Run.combat_level(), Run.skill("vitality"), Run.skill("blade"), Run.skill("guard")]


func here() -> String:
	if ow() == null or not ("hero_pos" in ow()):
		return "-"
	return "%.1f,%.1f" % [ow().hero_pos.x, ow().hero_pos.z]


# ---------------------------------------------------------------- on foot

## Follow the ember trail's own route to `to` with WASD, or (straight) hold the heading and ignore the trail. True on arrival.
func walk(to: Vector2, near: float, what: String, straight := false, most := 240.0, until := Callable()) -> bool:
	var end := clock + most
	var way := PackedVector2Array()
	var way_t := 0.0
	var mark := Vector2(ow().hero_pos.x, ow().hero_pos.z)
	var mark_t := clock
	var trail_len := 0.0
	var last := mark
	var passed := {}  # each foe's nearest, on this walk
	while clock < end:
		var w := ow()
		if w.duel != null:
			let_go()
			await fight(w.duel)
			if hands.get("stop_after_fight", false):
				return false
			mark_t = clock
			mark = Vector2(w.hero_pos.x, w.hero_pos.z)
			continue
		if w.hud.screen != "":
			let_go()
			await tap(KEY_ESCAPE)
			continue
		var p := Vector2(w.hero_pos.x, w.hero_pos.z)
		trail_len += p.distance_to(last)
		last = p
		for e in w.ents:
			if e.type == "foe":
				var gap := p.distance_to(Vector2(e.pos.x, e.pos.z))
				if gap < 20.0 and gap < float(passed.get(e.id, [99.0])[0]):
					passed[e.id] = [snappedf(gap, 0.1), e.label, roundi(e.pos.x), roundi(e.pos.z)]
		if p.distance_to(to) < near or (until.is_valid() and until.call()):
			let_go()
			if not passed.is_empty():
				say("foes passed within 20 (nearest, who, x, z): %s" % [passed.values()])
			say("arrived %s at=%s walked=%.0f" % [what, here(), trail_len])
			return true
		if clock >= way_t:
			way_t = clock + 0.5
			way = PackedVector2Array([p, to]) if straight or w.guide == null else w.guide.route(p, to)
		var aim := to
		for i in range(1, way.size()):
			aim = way[i]
			if p.distance_to(way[i]) > 0.9:
				break
		steer(aim - p)
		if clock - mark_t >= 1.2:
			if p.distance_to(mark) < 1.0:
				snags.append(p)
				say("SNAG %s at=%s aim=%.1f,%.1f held=%s by=%s" % [what, here(), aim.x, aim.y, ",".join(held.keys().filter(func(k): return held[k]).map(func(k): return OS.get_keycode_string(k))), about(p)])
				await sidestep(aim - p)
			mark = Vector2(w.hero_pos.x, w.hero_pos.z)
			mark_t = clock
		await tick()
	let_go()
	say("NOT REACHED %s at=%s" % [what, here()])
	return false


func steer(d: Vector2) -> void:
	var yaw: float = ow().cam_yaw
	var f := Vector2(-sin(yaw), -cos(yaw))
	var r := Vector2(cos(yaw), -sin(yaw))
	d = d.normalized()
	var x := d.dot(r)
	var y := d.dot(f)
	key(KEY_W, y > 0.38)
	key(KEY_S, y < -0.38)
	key(KEY_D, x > 0.38)
	key(KEY_A, x < -0.38)


## What a person does when the hero stops: a step to one side, then on.
func sidestep(d: Vector2) -> void:
	var side := d.orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
	var to := clock + rng.randf_range(0.5, 1.2)
	while clock < to and ow().duel == null:
		steer(side - d * 0.3)
		await tick()


## The solids and obstacles within two units of p.
func about(p: Vector2) -> String:
	var out: Array = []
	for k in ow()._chunks:
		for s in ow()._chunks[k].solids:
			if p.distance_to(Vector2(s[0], s[1])) < maxf(s[4], s[5]) + 2.0:
				out.append("solid(%.1f,%.1f %.1fx%.1f h%.1f)" % [s[0], s[1], s[4], s[5], s[7]])
		for o: Vector3 in ow()._chunks[k].obstacles:
			if p.distance_to(Vector2(o.x, o.y)) < o.z + 1.2:
				out.append("round(%.1f,%.1f r%.1f)" % [o.x, o.y, o.z])
	return " ".join(out.slice(0, 4))


# ---------------------------------------------------------------- talk

func talk(id: String) -> bool:
	var pos := Vector2.INF
	for pl in Land.PLACES:
		if pl.id == id:
			pos = pl.pos
	var at := func() -> bool: return ow().near.get("id", "") == id and ow().prompt() == "TALK" and Vector2(ow().hero_pos.x, ow().hero_pos.z).distance_to(pos) < 2.6
	if not await walk(pos, 0.5, id, false, 90.0, at):
		return false
	await wait(0.7)
	await tap(KEY_E)
	var w := ow()
	if w.hud.screen != "talk":
		say("TALK did not open for %s (screen '%s', near %s)" % [id, w.hud.screen, w.near.get("id", "")])
		return false
	while w.hud.screen == "talk":
		var t: Dictionary = w.hud._talk
		if int(t.i) >= (t.lines as Array).size() - 1 and not (t.choices as Array).is_empty():
			say("choice with %s: %s" % [id, str((t.choices as Array).map(func(c): return c[0]))])
			await wait(0.8)
		await tap(KEY_E)
		await wait(0.25)
	if w.hud.screen != "":
		await tap(KEY_ESCAPE)
	say("talked %s | %s | quests %s" % [id, purse(), quests()])
	return true


func quests() -> String:
	var out: Array = []
	for id in Run.data.quests:
		var q: Dictionary = Quests.state(id)
		out.append("%s:%s" % [id, "done" if Quests.cond("quest:" + id) else str(q.get("step", "?"))])
	return ",".join(out)


# ---------------------------------------------------------------- the fights

## Watches one duel from outside and drives it with keys. `plan`: win, idle (touch nothing), block (hold SPACE).
func fight(d: Node) -> Dictionary:
	fights += 1
	var plan: String = hands.plan
	var gold0 := int(Run.data.gold)
	var wid := str(Run.data.equipped.weapon)
	var mast0 := Run.mastery_points(wid)
	var sk0 := {}
	for s in ["blade", "guard", "vitality"]:
		sk0[s] = Run.skill_xp(s)
	var rec := {"beats": [], "rest": [], "tells": [], "cuts": [], "strikes": [], "open": {}, "lock": [], "blocks": 0, "hurts": []}
	while is_instance_valid(d) and not d.started:
		await tick()
	if args.has("probe-blade"):
		hands["blade_ok"] = d.tutorial and d.foes.size() == 1 and d.foes[0].enc.get("wild", "") == "thrall" and d.foe_level() == 2
	var names: Array = d.foes.map(func(f): return f.def.display_name) if not d.foes.is_empty() else [d.def.display_name]
	say("FIGHT %d begins foes=%s lvl=%.0f gap=%.1f tutorial=%s hp=%.0f plan=%s at=%s | %s" % [fights, names, d.foe_level(), d.gap, d.tutorial, d.player_max_hp, plan, here(), purse()])
	var was_e := -1
	var was_reason := ""
	var was_atk: Object = null
	var was_timer := 0.0
	var was_hp: float = d.p_hp
	var was_shield: float = d.shield
	var was_sword := 0.0
	var skip := false
	var answered := false
	var beat := -1
	var seen_beats := {}
	var cut_at := -9.0
	var cuts := 0
	var pend := {}  # a cut whose blade is being watched to its nearest
	var blow := {}
	var p_was := 0
	var p_since := 0.0
	var mash := 0.0
	var tut := false
	var block_t := -1.0
	var aim_u := 0.6
	while is_instance_valid(d) and d.result == "":
		var now: float = d.stats.time
		var e: int = d.e_state
		tut = d.tutorial
		# ---- what the fight shows
		var fresh: bool = e == Duel.EState.WINDUP and (was_e != e or d.cur_attack != was_atk or d.e_timer > was_timer + 0.2)
		if fresh:
			skip = rng.randf() < float(hands.miss) and (not tut or hands.get("fumble", false))
			answered = false
			aim_u = rng.randf_range(0.25, 0.85)
			var a: Object = d.cur_attack
			rec.tells.append({"dir": a.dir, "heavy": a.heavy, "feint": a.feint, "slam": a.slam, "tell": d.windup_total, "window": d.window(), "perfect": d.perfect_window(), "tut": tut, "shot": d.shot()})
			blow = {}
		if e == Duel.EState.OPEN and (was_e != e or d.open_reason != was_reason):
			(rec.open.get_or_add(d.open_reason, []) as Array).append(d.e_timer)
		if e == Duel.EState.RECOVER and was_e != e:
			rec.rest.append(d.e_timer)
		if d.group != null:
			for b in d.group.beats():
				if b.kind != "mend" and not seen_beats.has(b.id):
					seen_beats[b.id] = true
					rec.beats.append({"lead": float(d.e_timer if b.mark else b.row.beat.left), "window": float(b.window), "need": b.need, "kind": b.kind})
		if p_was != d.p_state:
			if p_was in [Duel.PState.SWING, Duel.PState.HIT, Duel.PState.DODGE] and d.p_state == Duel.PState.READY:
				rec.lock.append([p_was, now - p_since])
			p_since = now
			p_was = d.p_state
		# the foe's blow: the frame it does its damage, and the frame its blade is nearest the hero
		if e == Duel.EState.RECOVER and was_e == Duel.EState.WINDUP and d.group == null:
			blow = {"t": now, "near": INF, "at": now, "hit": was_hp > d.p_hp, "shield": was_shield - d.shield}
			if blow.shield > 0.01:
				rec.blocks += 1
			rec.strikes.append(blow)
		if not blow.is_empty() and now - float(blow.t) < 0.3:
			_near(d.enemy, d.player, blow, now)
		if float(d.stats.sword_dmg) > was_sword:
			pend = {"t": now, "near": INF, "at": now, "land": -1.0, "want": float(d._wf().swing)}
			rec.cuts.append(pend)
		if not pend.is_empty() and now - float(pend.t) < 0.3:
			_near(d.player, d.enemy, pend, now)
			var act := str(d.enemy.get(&"_action"))
			if float(pend.land) < 0.0 and act == "hit" and now > float(pend.t):
				pend.land = now
		if d.p_hp < was_hp - 0.5:
			rec.hurts.append(was_hp - d.p_hp)
		was_e = e
		was_reason = d.open_reason
		was_atk = d.cur_attack
		was_timer = d.e_timer
		was_hp = d.p_hp
		was_shield = d.shield
		was_sword = float(d.stats.sword_dmg)
		# ---- what the hands do
		if plan == "block" and not tut:
			key(KEY_SPACE, true)
		elif plan == "win":
			var free: bool = d.p_state == Duel.PState.READY and not d.blocking
			if tut and d.tutorial_hint == "block" and e == Duel.EState.WINDUP:
				key(KEY_SPACE, true)
				block_t = now
			elif held.get(KEY_SPACE, false) and (e != Duel.EState.WINDUP or not tut):
				key(KEY_SPACE, false)
			elif d.lock >= 0.0:
				if now >= mash:
					mash = now + 0.12
					press(KEY_SPACE)
			elif d.p_hp < d.player_max_hp * 0.4 and int(Run.data.potions) > 0 and free:
				press(KEY_Q)
			elif d.super_meter >= 100.0 and free and e != Duel.EState.WINDUP:
				press(KEY_F)
			elif d.group != null and e != Duel.EState.OPEN or d.group != null and _beat_near(d):
				var list: Array = d.group.beats().filter(func(b): return b.kind != "mend")
				if not list.is_empty():
					var b: Dictionary = list[0]
					if b.id != beat:
						beat = b.id
						skip = rng.randf() < float(hands.miss)
						answered = false
						aim_u = rng.randf_range(0.25, 0.85)
					var left := float(b.row.beat.left) if not b.mark else float(d.e_timer)
					if not skip and not answered and free and d._feint_hold <= 0.0:
						if b.need == "" and left <= 0.2:
							press(KEY_A)
							answered = true
						elif b.need != "" and left <= float(b.window) * aim_u:
							press(DIRS[b.need])
							answered = true
			elif e == Duel.EState.WINDUP:
				if not skip and not answered and free and d._feint_hold <= 0.0 and not (d.cur_attack.feint and d.e_timer > d.windup_total * 0.45):
					var need: String = d.parry_need()
					if need == "" and d.e_timer <= 0.22:
						press(KEY_A)
						answered = true
					elif need != "" and d.e_timer <= d.window() * aim_u:
						press(DIRS[need])
						answered = true
			elif e == Duel.EState.FINISHER and hands.get("spare", false) and d._last_guardian() and d.can_spare:
				OS.delay_msec(15)  # the choice opens by the real clock, which this run is many times ahead of: a frame as long as a player's
				if d._choice_ready():
					press(KEY_SPACE)
			elif e in [Duel.EState.OPEN, Duel.EState.FINISHER] and free and now - cut_at >= float(hands.pace):
				cut_at = now
				cuts += 1
				if d.riposte != "":
					press(DIRS[d.riposte])
				else:
					press(KEY_LEFT if cuts % 2 else KEY_RIGHT)
		await tick()
	let_go()
	say("the last blow has fallen (%s)" % (d.result if is_instance_valid(d) else "gone"))
	var over := clock + 12.0
	while is_instance_valid(d) and d.result == "pending" and clock < over:
		await tick()
	if not is_instance_valid(d):
		return rec
	var won: bool = d.result == "win"
	rec.won = won
	rec.time = d.stats.time
	rec.gold = int(Run.data.gold) - gold0
	rec.mastery = Run.mastery_points(wid) - mast0
	rec.xp = {}
	for s in sk0:
		rec.xp[s] = Run.skill_xp(s) - int(sk0[s])
	rec.drops = d.reward.get("drops", [])
	rec.lost = _sum(rec.hurts) / float(d.player_max_hp)
	rec.parries = int(d.stats.parries)
	rec.perfect = int(d.stats.perfect)
	rec.hits = int(d.stats.hits_taken)
	rec.execs = int(d.stats.execs)
	rec.foe = names[0]
	rec.last_hit = str(d.reward.get("last_hit", ""))
	say("FIGHT %d %s time=%.1f hits=%d lost=%d%% parries=%d(%d perfect) execs=%d garlic%+d mastery+%d drops=%s last_hit='%s' xp=%s | %s" % [fights, d.result, rec.time, rec.hits, roundi(rec.lost * 100), rec.parries, rec.perfect, rec.execs, rec.gold, rec.mastery, rec.drops, rec.last_hit, rec.xp, purse()])
	print("PROBEJSON ", JSON.stringify(rec))
	if d.host != null and "guide" in ow():
		await wait(1.2)
		while is_instance_valid(d) and ow().duel == d:
			await tap(KEY_ENTER)
			await wait(0.3)
		await wait(0.5)
		# The key that closed the result must not have asked for anything on the land.
		say("after the result: screen='%s' fighting again=%s" % [ow().hud.screen, ow().duel != null])
		say("back on the land at=%s | %s | quests %s" % [here(), purse(), quests()])
	return rec


func _beat_near(d: Node) -> bool:
	var list: Array = d.group.beats().filter(func(b): return b.kind != "mend")
	return not list.is_empty() and not list[0].mark and float(list[0].row.beat.left) <= maxf(float(list[0].window), 0.3)


func press(code: int) -> void:
	key(code, true)
	key(code, false)


func _sum(a: Array) -> float:
	return a.reduce(func(x, y): return x + y, 0.0)


## The drawn blade's far end against the other's body (seen from above), kept at its nearest.
func _near(who: Node, whom: Node, into: Dictionary, now: float) -> void:
	var tip := _tip_of(who)
	if tip == Vector3.INF or not is_instance_valid(whom):
		return
	var c: Vector3 = (whom as Node3D).global_position
	var g := Vector2(tip.x - c.x, tip.z - c.z).length()
	if g < float(into.near):
		into.near = g
		into.at = now


var _blades := {}

## (Not the figure's own debug_tip_global: that is the rig check's, for a figure in its old gear.)
func _tip_of(who: Node) -> Vector3:
	if not is_instance_valid(who):
		return Vector3.INF
	var row: Array = _blades.get(who.get_instance_id(), [])
	if row.is_empty() or not is_instance_valid(row[0]):
		row = []
		var hold := who.find_child("MJWeapon", true, false) as Node3D
		var far := 0.0
		if hold != null:
			for m: MeshInstance3D in hold.find_children("*", "MeshInstance3D", true, false):
				var box := m.mesh.get_aabb()
				for ax in 3:
					for side in [0.0, 1.0]:
						var p := box.get_center()
						p[ax] = box.position[ax] + box.size[ax] * side
						var away := (m.global_transform * p).distance_to(hold.global_position)
						if away > far:
							far = away
							row = [m, p]
		if row.is_empty():
			return Vector3.INF
		_blades[who.get_instance_id()] = row
	return (row[0] as Node3D).global_transform * (row[1] as Vector3)


# ---------------------------------------------------------------- the opening, from an empty save

func blade_toggle() -> bool:
	await tap(KEY_J)
	await wait(0.3)
	var hud: Control = ow().hud
	if hud.screen != "quests":
		return false
	var book: Variant = hud.journal
	book._refresh()
	for i in book._pages[hud._jr_page]:
		if book._has_blade(book._entries[i]):
			var centre: Vector2 = book._blade_rect(book._card_rect(i)).get_center()
			if not book.spots().has(centre):
				return false
			var at := at_of(hud, centre)
			for down in [true, false]:
				var e := InputEventScreenTouch.new()
				e.pressed = down
				e.position = at
				get_viewport().push_input(e, true)
				await tick()
			say("First Blade touch %s | screen '%s' | job '%s'" % [at, hud.screen, ow().guide.job])
			await wait(0.7)
			return hud.screen == ""
	return false


func blade_route() -> void:
	var guide: Variant = ow().guide
	var prior: Dictionary = guide.current().duplicate(true)
	var setting: bool = guide.on
	for expected in ["blade", "", "blade"]:
		if not await blade_toggle() or guide.job != expected:
			return done("FAILED: First Blade toggle %s | %s" % [expected, quests()])
		if expected == "" and (guide.current() != prior or guide.on != setting):
			return done("FAILED: did not restore trail")
		say("guide %s | %s" % [guide.job, guide.line()])
	hands.plan = "win"
	hands["stop_after_fight"] = true
	var n0 := fights
	for i in 10:
		var g: Dictionary = guide.current()
		if not g.has("road") and g.get("foe") != "thrall":
			return done("FAILED: lost trail " + str(g))
		var to: Vector2 = g.get("target", g.pos)
		say("leg %s | %s" % [to, guide.line()])
		await walk(to, 1.0, "First Blade", false, 32.0, func(): return g != guide.current() or to.distance_to(g.get("target", to)) > 3.0)
		if fights > n0:
			break
		await wait(0.6)
	await wait(1.0)
	say("after First Blade | %s | %s" % [purse(), guide.line()])
	done("OK" if fights > n0 and hands.get("blade_ok", false) and int(Run.data.kills) > 0 and guide.job == "" and guide.current() == prior and guide.on == setting else "FAILED: first duel or trail return")


func route() -> void:
	while ow() == null or not ("started" in ow()) or ow().hud == null:
		await tick()
	await wait(1.0)
	say("title | %s | save '%s'" % [purse(), OS.get_user_data_dir()])
	await tap(KEY_ENTER)
	var guard := clock + 60.0
	while (not ow().started or get_tree().paused or _film()) and clock < guard:
		await tap(KEY_ENTER)
		await wait(0.5)
	await wait(1.5)
	say("started=%s at=%s xp_rate=%s" % [ow().started, here(), str((load("res://scripts/craft.gd") as GDScript).get(&"XP_RATE"))])
	for id in ["elder", "smith", "alchemist", "elder", "elder"]:
		if not await talk(id):
			return done("FAILED at " + id)
	if args.get("probe-tables", "0") == "1":
		if not await tables():
			return done("FAILED at the tables")
	if args.has("probe-blade"):
		await blade_route()
		return
	say("north | %s | afford: %s" % [purse(), afford()])
	var g: Dictionary = ow().guide.goal()
	say("the trail leads to '%s' %s" % [g.get("label", ""), g.get("pos", "")])
	# North, until something fights us (or we find it): the loss.
	hands.plan = "idle" if args.get("probe-lose", "1") == "1" else "win"
	hands["stop_after_fight"] = true
	var n0 := fights
	await to_goal(true)
	if fights == n0:
		say("no foe came on the road; the nearest is sought")
		await seek_foe()
	if fights == n0:
		return done("FAILED: no first fight")
	say("after the first fight | %s | goal %s | afford: %s" % [purse(), ow().guide.goal().get("label", ""), afford()])
	# Recover: the hearth, as the caption says.
	hands["stop_after_fight"] = false
	hands.plan = "win"
	await walk(Vector2(0, 22), 2.6, "hearth", false, 60.0, func(): return ow().near.get("id", "") == "hearth")
	await wait(0.4)
	await tap(KEY_E)
	await wait(0.3)
	if ow().hud.screen != "":
		await tap(KEY_ESCAPE)
	say("rested | %s" % purse())
	hands["stop_after_fight"] = true
	for i in 4:
		if int(Run.data.kills) > 0:
			break
		n0 = fights
		await to_goal(true)
		if fights == n0:
			await seek_foe()
		if int(Run.data.kills) > 0:
			break
	if int(Run.data.kills) == 0:
		return done("FAILED: no win in 4 fights")
	say("after the win | %s | goal %s" % [purse(), ow().guide.goal().get("label", "")])
	hands["stop_after_fight"] = false
	# On to what the story asks next, and see it count.
	var at0 := quests()
	for i in 5:
		await to_goal(false)
		if quests() != at0:
			break
	await wait(1.0)
	say("next objective: before '%s' after '%s' goal now '%s' | %s" % [at0, quests(), ow().guide.goal().get("label", ""), purse()])
	done("OK" if quests() != at0 else "FAILED: the objective did not count")


func done(how: String) -> void:
	say("DONE %s fights=%d snags=%d | %s" % [how, fights, snags.size(), purse()])
	await tick()
	get_tree().quit()


func _film() -> bool:
	return get_tree().root.find_children("*", "", true, false).any(func(n): return n.get_script() != null and str(n.get_script().resource_path).ends_with("cutscene.gd"))


func to_goal(stop: bool) -> void:
	var g: Dictionary = ow().guide.goal()
	if g.is_empty():
		say("no goal")
		return
	var q := quests()
	await walk(g.pos, minf(float(g.r), 2.0), str(g.label), args.get("probe-straight", "0") == "1" and fights == 0, 200.0, func(): return quests() != q)


## Go for the nearest wild foe of the land within sight.
func seek_foe() -> void:
	var best := {}
	var bd := 1e9
	for e in ow().ents:
		if e.type == "foe" and not e.has("band"):
			var dd := Vector2(e.pos.x - ow().hero_pos.x, e.pos.z - ow().hero_pos.z).length()
			if dd < bd:
				bd = dd
				best = e
	if best.is_empty():
		return
	say("seeking %s %.0f away at %.0f,%.0f" % [best.wild, bd, best.pos.x, best.pos.z])
	await walk(Vector2(best.pos.x, best.pos.z), 1.0, str(best.wild), false, 60.0)


## What the purse buys of the things on sale to a new hero.
func afford() -> String:
	var g := int(Run.data.gold)
	var out: Array = ["flask(60)=%s" % (g >= Items.FLASK_PRICE)]
	var cheap: Array = []
	for table in [Items.WEAPONS, Items.ARMOUR, Items.RANGED, Items.SPELLS] if "RANGED" in Items else [Items.WEAPONS]:
		for id in table:
			var p := int(table[id].get("price", 0))
			if p > 0 and not table[id].get("loot", false):
				cheap.append([p, id])
	cheap.sort()
	for c in cheap.slice(0, 3):
		out.append("%s(%d)=%s" % [c[1], c[0], g >= c[0]])
	out.append("arrows(%d)=%s" % [6 * int(Craft.MATS.arrow.price), g >= 6 * int(Craft.MATS.arrow.price)])
	return " ".join(out)


## The Lantern House: one 20-garlic game played to its end, then one garlic on a number.
func tables() -> bool:
	await walk(Vector2(0, 24), 4.0, "the square")
	await tap(KEY_L)
	await wait(0.5)
	var gate: Node
	for n in ow().get_children():
		if "house" in n:
			gate = n
	if gate == null or gate.house == null:
		say("the Lantern House did not open")
		return false
	var h: Control = gate.house
	say("Lantern House open | %s" % purse())
	await press_on(h, "solo")
	say("sat down mode=%s | %s" % [h.mode, purse()])
	var end := clock + 900.0
	while clock < end and h.game != null:
		if h.game.street == 4:
			if h.game.stacks[0] <= 0 or not h.actions.has("next"):
				break
			await press_on(h, "next")
		elif h.game.actor == 0 and not h.waiting:
			await press_on(h, "allin" if h.actions.has("allin") else ("call" if h.actions.has("call") else "check"))
		await wait(0.1)
	say("the game is over stack=%d | %s" % [h.game.stacks[0] if h.game != null else -1, purse()])
	await press_on(h, "back")
	if int(Run.data.gold) > 0:
		await press_on(h, "wheel")
		await wait(0.3)
		var t: Control = h.table
		if t == null:
			say("the wheel did not open (note '%s')" % h.note)
		else:
			for i in t.cells.size():
				if t.cells[i].title == "17":
					await click(at_of(t, t.cells[i].rect.get_center()))
			say("bet %d on 17" % t._total(t.bets))
			await click(at_of(t, t._button(3).get_center()))
			while h.spin_until != 0 or t.spinning:
				await wait(0.1)
			say("the ball fell on %d | %s" % [t.result, purse()])
			await press_on(h, "back")
	await press_on(h, "back")
	await wait(0.5)
	say("left the house | %s screen='%s'" % [purse(), ow().hud.screen])
	return ow().hud.screen == ""


func at_of(c: Control, p: Vector2) -> Vector2:
	return c.get_global_transform_with_canvas() * p


func press_on(h: Control, id: String) -> void:
	for i in 40:
		if h.actions.has(id):
			break
		await wait(0.1)
	if h.actions.has(id):
		await click(at_of(h, (h.actions[id] as Rect2).get_center()))
	await wait(0.2)


# ---------------------------------------------------------------- a walk alone: --probe=walk --probe-from=x,z --probe-to=x,z

func walk_only() -> void:
	while ow() == null or not ("started" in ow()) or ow().hud == null:
		await tick()
	ow().begin()
	await wait(2.0)
	var a := str(args["probe-to"]).split_floats(",")
	hands.plan = "win"
	var ok := await walk(Vector2(a[0], a[1]), 2.0, "there", args.get("probe-straight", "0") == "1", 200.0)
	done("OK" if ok else "FAILED")


# ---------------------------------------------------------------- one encounter: --probe=one --probe-what=wild:thrall|party|guardian:1|band:brothers|hall:still_water|quest:white_doe
# play_probe.py runs the eight one after another; --probe-state=FILE carries the save (xp, mastery, garlic, drops) between them.

func _carry() -> void:
	Run.ensure_loaded()
	Run.no_save = true
	Run.data = Run.defaults()
	var file := str(args.get("probe-state", ""))
	if file != "" and FileAccess.file_exists(file):
		Run.data = str_to_var(FileAccess.get_file_as_string(file))
	Run.data.tutorial_done = args.get("probe-tutorial", "0") != "1"
	Run.data.potions = 2
	if str(args["probe-what"]).begins_with("guardian"):
		Run.data.floor = int(str(args["probe-what"]).get_slice(":", 1))


func one() -> void:
	hands.plan = str(args.get("probe-plan", "win"))
	var file := str(args.get("probe-state", ""))
	var what := str(args["probe-what"])
	var kind := what.get_slice(":", 0)
	var id := what.get_slice(":", 1)
	var d: Node
	if kind in ["wild", "party", "guardian"]:
		# play_probe.py opened the game on the duel's own scene, with the game's own --wild=, --party= or --kind=.
		await tick()
		d = get_tree().current_scene
	elif kind in ["band", "quest"]:  # (a quest foe stands by the game's own --questfoe=)
		while ow() == null or not ("started" in ow()) or ow().hud == null:
			await tick()
		ow().begin()
		await wait(1.0)
		var at := Vector3.ZERO
		if kind == "band":
			var b: Dictionary = (load("res://land/bands.gd") as GDScript).call(&"data").bands[id]
			at = Vector3(b.at[0], 0, b.at[1]) + Vector3(-1.2, 0, 14.0).rotated(Vector3.UP, float(b.get("turn", 0.0)))
		else:
			var row: Dictionary = Content.dict("foes", "quest")[id]
			for pl in Land.PLACES:
				if pl.id == row.place:
					at = Vector3(pl.pos.x + row.at[0], 0, pl.pos.y + row.at[1] + 6.0)
		at.y = Land.walk_height(at.x, at.z)
		ow().hero_pos = at
		ow().hero.position = at
		await wait(6.0)
		say("stood off for 6 s: fight=%s" % (ow().duel != null))
		var end := clock + 25.0
		while ow().duel == null and clock < end:
			var best := {}
			for e in ow().ents:
				if (e.get("band", "") == id or e.get("quest", "") == id) and (best.is_empty() or e.pos.distance_to(ow().hero_pos) < best.pos.distance_to(ow().hero_pos)):
					best = e
			if best.is_empty():
				await tick()
				continue
			var v := Vector2(best.pos.x - ow().hero_pos.x, best.pos.z - ow().hero_pos.z)
			if v.length() > 2.2:
				steer(v)
			else:
				let_go()
				say("beside %s, prompt '%s'" % [best.label, ow().prompt()])
				await tap(KEY_E)
				await wait(0.5)
			await tick()
		let_go()
		d = ow().duel
	elif kind == "hall":
		while ow() == null or not ("plan" in ow()) or ow().ents.is_empty():
			await tick()
		await wait(3.0)
		var foe := {}
		for e in ow().ents:
			if e.type == "foe" and (foe.is_empty() or e.pos.distance_to(ow().hero_pos) < foe.pos.distance_to(ow().hero_pos)):
				foe = e
		say("hall %s, first foe %s at %s" % [id, foe.get("data", {}).get("kind", "?"), foe.get("pos", "")])
		ow()._start_duel(foe)
		d = ow().duel
	if d == null:
		return done("FAILED: no fight")
	var rec := await fight(d)
	if file != "":
		var f := FileAccess.open(file, FileAccess.WRITE)
		f.store_string(var_to_str(Run.data))
		f.close()
	done("OK" if rec.has("won") else "FAILED")

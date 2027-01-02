extends RefCounted
## ---- The shared war played by bots, each in a game of its own (tools/check.js scenario `war-online`):
## `--autoplay=gather --start=war --war-at=HOST:PORT --war-bot=ROLE`. `a` founds a clan and prints its code; `b` joins it
## (`--war-code=CODE`), meets the raider before the gate and parries with the timing the ink shows; `c` founds one near by,
## fights b, brings its cannon, opens the wall, robs the vault, carries the goods home, drops the line and comes back, and
## pulls the banner down; `e` has a camp of its own and lets the game's raiders have it (check `war-raiders`); `f` has a bad line; `d` only looks in (a browser on the server's own page); `g` founds a clan, puts nine logs in its vault and goes; `h` joins it and stays about; `l` is the story's own game, looking in on that clan (realm_look_bot.gd); `s` is it too, with the scar map (raid_scar_bot.gd); `o` is it in a sealed realm (realm_orders_bot.gd), `w` walks about and gathers there (realm_gather_bot.gd), and `x` does what the check tells it, by the keys and taps of a player (realm_hand_bot.gd). Prints "WARO <role> <name> ok=" per check and "WARO <role> done".

const Clan := preload("res://scripts/clan.gd")
const HOME := [3, 1]
const PACE := 11.0  # metres a second, within what the server lets feet do

var bots
var ow
var raid
var role := ""
var code := ""
var seen := {}


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--war-bot="):
			role = a.trim_prefix("--war-bot=")
		elif a.begins_with("--war-code="):
			code = a.trim_prefix("--war-code=")


func _say(name: String, ok: bool, kv := "") -> void:
	print("WARO %s %s ok=%s %s" % [role, name, ok, kv])


func _wait(what: Callable, secs: float) -> bool:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		if what.call():
			return true
		await ow.get_tree().process_frame
	return what.call()


## Straight there, trees or not: the server asks only how fast, and about the walls.
func _walk(to: Vector2, near := 0.3) -> bool:
	var last := Time.get_ticks_msec()
	var until := last + 60000
	while Time.get_ticks_msec() < until:
		await ow.get_tree().process_frame
		var t := Time.get_ticks_msec()
		var d: Vector2 = to - Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if d.length() < near:
			return true
		var step: Vector2 = d.limit_length(PACE * raid.pace() * minf((t - last) * 0.001, 0.1))
		last = t
		ow.hero_pos.x += step.x
		ow.hero_pos.z += step.y
		ow.hero_pos.y = ow.walk_y(ow.hero_pos.x, ow.hero_pos.z)
		ow.hero.position = ow.hero_pos
		ow.mover._end_xz = Vector2(ow.hero_pos.x, ow.hero_pos.z)
	return false


## Round the outside of a's camp when it is in the way.
func _round(to: Vector2, near := 0.3) -> bool:
	var box := Rect2(Vector2(HOME[0], HOME[1]) * Clan.SQUARE, Vector2.ONE * Clan.SQUARE).grow(4.0)
	for i in 3:
		var from := Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if not _through(box.grow(-0.5), from, to):
			break
		var best := Vector2.INF
		for c in [box.position, box.end, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y)]:
			if from.distance_to(c) > 0.5 and not _through(box.grow(-0.5), from, c) and from.distance_to(c) + c.distance_to(to) < from.distance_to(best) + best.distance_to(to):
				best = c
		if best == Vector2.INF:
			break
		await _walk(best)
	return await _walk(to, near)


static func _through(box: Rect2, a: Vector2, b: Vector2) -> bool:
	for i in 41:
		if box.has_point(a.lerp(b, i / 40.0)):
			return true
	return false


func _mid(q: Array) -> Vector2:
	return (Vector2(q[0], q[1]) + Vector2(0.5, 0.5)) * Clan.SQUARE


func _me() -> Dictionary:
	return raid.sim.players.get(raid.id, {})


func _heard(what: String) -> Array:
	return seen.get(what, [])


func run() -> void:
	Engine.time_scale = 1.0
	raid = ow.raid
	if role in ["l", "s", "o", "w", "x"]:
		await (load("res://scripts/%s.gd" % {"l": "realm_look_bot", "s": "raid_scar_bot", "o": "realm_orders_bot", "w": "realm_gather_bot", "x": "realm_hand_bot"}[role]) as GDScript).new(self).run()
		print("WARO %s done" % role)
		await ow.get_tree().create_timer(0.5).timeout
		ow.get_tree().quit()
		return
	Run.no_save = false  # its key is what the next game is known by, and no goods are moved that cannot be written down first
	raid.heard = func(e: Dictionary) -> void:
		seen[e.e] = _heard(e.e) + [e]
		if _heard(e.e).size() <= 3:
			print("WAROE %s %s" % [role, e])
	var t0 := Time.get_ticks_msec()
	if not await _wait(raid.on, 30.0):
		_say("in", false, "at=%s" % raid._at)
	else:
		_say("in", true, "ms=%d id=%s" % [Time.get_ticks_msec() - t0, raid.id])
		await call("_" + role)
	print("WARO %s done rtt=%d refused=%s" % [role, roundi(raid.rtt * 1000.0), raid.refused])
	await ow.get_tree().create_timer(0.5).timeout
	ow.get_tree().quit()


## Goods to or from the vault as the page moves them, to the end: one at a time, each with the server's receipt (war_vault.gd).
## "" when it is done and the vault shows it, else why not.
func _move(item: String, n: int, inward: bool) -> String:
	await _wait(func() -> bool: return raid.vault_ready and raid._waiting.is_empty() and raid.vault_line.pending().is_empty(), 10.0)
	var had := Clan.stored(ow.clan.state())
	var no: String = ow.clan.move(item, n, inward)
	if no != "":
		return no
	if not await _wait(func() -> bool: return raid.vault_line.pending().is_empty(), 10.0):
		return "no receipt"
	if raid.vault_line.warn == "":
		await _wait(func() -> bool: return Clan.stored(ow.clan.state()) != had, 5.0)
	return raid.vault_line.warn


## Plant a banner where the hero stands; the server has to say yes.
func _plant(name: String, cord: String) -> bool:
	ow.clan.start(name, "crow", cord)
	var no: String = ow.clan.plant()
	var done: bool = no == "" and await _wait(func() -> bool: return ow.clan.state().has("code"), 5.0)
	_say("found", done, "why='%s' site='%s'" % [no, ow.clan.site_why(ow.clan.square)])
	return done


func _a() -> void:
	await _walk(_mid(HOME))
	if not await _plant("Night Herons", "vermilion"):
		return
	var had := Run.mat("oak_log")
	var no: String = await _move("oak_log", 40, true)
	_say("vault", no == "" and Clan.stored(ow.clan.state()) == 40 and Run.mat("oak_log") == had - 40 and raid.refused.is_empty(), "why='%s' stored=%d" % [no, Clan.stored(ow.clan.state())])
	print("WARO a code=%s" % ow.clan.state().code)
	_say("friend", await _wait(func() -> bool: return ow.clan.state().get("members", {}).size() == 2, 120.0), str(ow.clan.state().get("members", {}).keys()))
	await _house()
	# A square more, before the gate, with a fence the cannon meets first: it is mended from the vault.
	await _walk(_mid([HOME[0], HOME[1] - 1]))
	ow.clan.land.start()
	ow.clan.tick()
	no = ow.clan.plant()
	var fence := ["fence", 18, 3, 0]
	var up: String = ow.builder().add(fence.duplicate())
	await _wait(func() -> bool: return raid._waiting.is_empty(), 5.0)
	_say("more_land", no + up == "" and raid.refused.is_empty() and ow.clan.state().claims.size() == 2 and Run.data.builds.has(fence), "why='%s' '%s'" % [no, up])
	await _walk(_mid(HOME) + Vector2(-5, -5))
	await _wait(func() -> bool: return not ow.clan.state().harm.is_empty(), 240.0)
	var hurt: Dictionary = ow.clan.state().harm.duplicate()
	await _move("oak_log", 1, true)
	no = ow.clan.mend_all()
	_say("mend", hurt.has("edge|18|3|0") and no == "" and await _wait(func() -> bool: return ow.clan.state().harm.is_empty() and raid._waiting.is_empty(), 30.0) and raid.refused.is_empty(), "why='%s' harm=%s left=%s refused=%s" % [no, hurt, ow.clan.state().harm, raid.refused])
	_say("struck", await _wait(func() -> bool: return _heard("o_wall").any(func(e): return e.down), 240.0), "hits=%d" % _heard("o_wall").size())
	_say("robbed", await _wait(func() -> bool: return ow.clan.has() and Clan.stored(ow.clan.state()) == 0, 60.0) and not _heard("o_rob").is_empty(), "log=%s" % [ow.clan.state().get("log", []).slice(-1)])
	_say("fallen", await _wait(func() -> bool: return not ow.clan.has(), 120.0) and not _heard("o_fallen").is_empty())


## A friend who joins with the code and stays about.
func _h() -> void:
	raid.join(code)
	_say("join", await _wait(func() -> bool: return ow.clan.has(), 10.0))
	await _wait(func() -> bool: return false, 240.0)


func _g() -> void:
	await _walk(_mid(HOME))
	if await _plant("Slate Wolves", "indigo"):
		var no: String = await _move("oak_log", 9, true)
		# What the page's own session (realm_session.gd) heard of the order: it ended once, by the server's word. Goods have receipts of their own.
		var ends: Array = ow.clan.session().results.map(func(r: Dictionary) -> Array: return [r.do, r.ok, r.by])
		_say("session", no == "" and ow.clan.session().authority() == "live" and ends == [["found", true, "live"]] and Clan.stored(ow.clan.state()) == 9, "%s why='%s'" % [ends, no])
		print("WARO g code=%s" % ow.clan.state().code)
		await _wait(func() -> bool: return ow.clan.state().get("members", {}).size() == 2, 60.0)
		Run.save()


## Cell corners of the hut in a's camp: the south-east cell but one, out of everybody's way.
const HUT := [["floor", 18, 8, 0], ["wall", 18, 9, 0], ["wall", 18, 8, 1], ["door", 18, 8, 0]]


## A hut goes up through the builder, as a press would put it there; one wall is swapped, one taken down and put back.
func _house() -> void:
	var b: Variant = ow.builder()
	var had := Run.mat("oak_log")
	var whys: Array = HUT.map(func(p): return b.add(p.duplicate()))
	await _wait(func() -> bool: return raid._waiting.is_empty(), 5.0)
	_say("build", raid.refused.is_empty() and Run.data.builds.size() == 4 and is_same(Run.data.builds, ow.clan.state().built) and Run.mat("oak_log") == had - 11, "whys=%s left=%d" % [whys, Run.mat("oak_log")])
	var i: int = Run.data.builds.find(HUT[2])
	var no: String = b.swap(i, "stone")
	var down: String = b.take(Run.data.builds.find(HUT[1]))
	var back: String = b.add(HUT[1].duplicate())
	await _wait(func() -> bool: return raid._waiting.is_empty(), 5.0)
	_say("change", no + down + back == "" and raid.refused.is_empty() and Run.data.builds.has(["stone", 18, 8, 1]) and Run.data.builds.size() == 4 and Run.mat("oak_log") == had - 8,
		"why=%s %s %s left=%d" % [no, down, back, Run.mat("oak_log")])


func _raid_said(what: String) -> bool:
	return _heard("o_raid").any(func(e): return e.what == what)


## The game's own clans raid: the horn, the raiders and their cannon are there to see, a hand by it may spike it, and with nobody
## in the way the wall, the vault and the banner go.
func _e() -> void:
	await _walk(_mid(HOME))
	if not await _plant("Night Herons", "vermilion"):
		return
	await _move("oak_log", 60, true)
	_say("horn", await _wait(func() -> bool: return _raid_said("begun"), 40.0) and raid.raiders != "", raid.raiders)
	var gun := func() -> Array:
		for g in raid._view.get("g", []):
			if g[5]:
				return g
		return []
	await _wait(func() -> bool: return not gun.call().is_empty(), 5.0)
	var g: Array = gun.call()
	if g.is_empty():
		_say("cannon", false)
		return
	await _round(Vector2(g[1], g[2]) * 0.01, 2.0)
	_say("cannon", await _wait(func() -> bool: return raid.prompt() == "SPIKE", 3.0) and raid._nodes.has(g[0]), "prompt=%s" % raid.prompt())
	_say("raiders", await _wait(func() -> bool: return raid._figs.keys().any(func(k): return k.begins_with("r")), 5.0), str(raid._figs.keys()))
	raid.interact()
	_say("spiking", await _wait(func() -> bool: return (raid._view.get("w", {}) as Dictionary).has(raid.id), 3.0) and raid.pace() == 0.0, str(raid._view.get("w", {})))
	# Off, before it is done, and out of their sight.
	ow.hero_pos.x += 6.0
	ow.mover._end_xz = Vector2(ow.hero_pos.x, ow.hero_pos.z)
	await _wait(func() -> bool: return raid.pace() > 0.0, 3.0)
	var away: Vector2 = (Vector2(g[1], g[2]) * 0.01 - _mid(HOME)).normalized().orthogonal() * 45.0
	await _round(_mid(HOME) + away)
	_say("wall", await _wait(func() -> bool: return _heard("o_wall").any(func(e): return e.down), 90.0), "shots=%d" % _heard("o_fired").size())
	_say("fallen", await _wait(func() -> bool: return not ow.clan.has(), 90.0) and _raid_said("vault") and _raid_said("banner"))
	var over: bool = await _wait(func() -> bool: return _raid_said("over"), 60.0)
	_say("over", over and int(_heard("o_raid")[-1].lost.get("oak_log", 0)) == 60 and raid.raiders == "" and gun.call().is_empty(), str(_heard("o_raid").slice(-1)))


## `f`: a bad line, and a server that is killed and started again (check `war-line`): no goods made or lost.
func _f() -> void:
	await _walk(_mid(HOME))
	if not await _plant("Night Herons", "vermilion"):
		return
	Run.add_mat("oak_log", 200)
	var all := Run.mat("oak_log") + Clan.stored(ow.clan.state())
	var got := func() -> int: return Run.mat("oak_log") + Clan.stored(ow.clan.state())
	var due := 0
	var took := 0
	var open := func() -> bool: return raid.on() and raid.vault_ready and raid._waiting.is_empty() and raid.vault_line.pending().is_empty()
	for i in 8:
		var n := -2 if i % 3 == 2 else 7
		if ow.clan.move("oak_log", absi(n), n > 0) == "":
			due += n
			took += 1
		if i % 2 == 0:
			await ow.get_tree().create_timer(0.03 * i).timeout
		raid._ws.close()
		raid._lost(Time.get_ticks_msec() - 1500)
		if ow.clan.move("oak_log", 3, true) == "":
			due += 1000  # with no line nothing may be moved
		if not await _wait(func() -> bool: return open.call() and Clan.stored(ow.clan.state()) == due, 15.0):
			break
	# 6 times 7 in and twice 2 out, each done once whatever the line did.
	_say("line", got.call() == all and took == 8 and due == 38 and Clan.stored(ow.clan.state()) == 38 and raid.refused.is_empty(), "all=%d of %d vault=%d waiting=%d" % [got.call(), all, Clan.stored(ow.clan.state()), raid._waiting.size()])
	await ow.get_tree().create_timer(7.0).timeout  # the server saves within five seconds
	print("WARO f kill")
	var cut: bool = await _wait(func() -> bool: return not raid.on(), 40.0)
	var off: bool = ow.clan.move("oak_log", 4, true) != ""
	_say("back", cut and off and await _wait(open, 60.0) and await _move("oak_log", 4, true) == "")
	_say("kept", got.call() == all and Clan.stored(ow.clan.state()) == 42, "all=%d of %d vault=%d" % [got.call(), all, Clan.stored(ow.clan.state())])


func _d() -> void:
	_say("told", await _wait(func() -> bool: return raid.sim.players.has(raid.id) and raid.sim.tick > 0, 10.0), "tick=%d" % raid.sim.tick)


func _gate_front() -> Vector2:
	return _mid(HOME) + Vector2(0, -24)


func _b() -> void:
	var until0 := Time.get_ticks_msec() + 60000
	while not ow.clan.has() and Time.get_ticks_msec() < until0:
		raid.refused.clear()
		raid.join(code)
		await _wait(ow.clan.has, 1.0)
	_say("join", ow.clan.has() and ow.clan.state().name == "Night Herons", "take=%s" % ow.clan.may_take())
	await _walk(_mid(HOME) + Vector2(0, -14))
	await _walk(_mid(HOME) + Vector2(0, -7))
	_say("home", Clan.holds(ow.clan.state(), ow.hero_pos.x, ow.hero_pos.z) and _me().get("clan", "") == ow.clan.state().id, "at=%s" % ow.hero_pos)
	_say("no_take", await _move("oak_log", 5, false) != "", "")
	await _wait(func() -> bool: return Run.data.builds.size() >= 4 and Run.data.builds.has(["stone", 18, 8, 1]), 30.0)
	var b: Variant = ow.builder()
	_say("sees_hut", Run.data.builds.size() >= 4 and b.floor_top(74.0, 34.0) > -INF and b.take(0) != "" and b.add(["fence", 15, 8, 0]) == "", str(Run.data.builds))
	await _walk(_gate_front())
	var foe := await _wait(func() -> bool: return raid.fight.lock != "", 200.0)
	_say("foe", foe, raid.fight.lock)
	# Guard up as the ink opens, down when the blow has landed; four of them, then none.
	var up := 0
	var answered := ""
	var until := Time.get_ticks_msec() + 60000
	while _heard("parried").size() < 4 and Time.get_ticks_msec() < until and _heard("downed").is_empty():
		var th: Array = raid.fight._threats()
		if not th.is_empty() and th[0].key != answered and int(th[0].lands) - raid.sim.tick + 1 <= int(th[0].win):
			answered = th[0].key
			up += 1
			raid.fight.hold(true)
			await ow.get_tree().create_timer(0.35).timeout
			raid.fight.hold(false)
		await ow.get_tree().process_frame
	_say("parry", _heard("parried").size() >= 3, "tried=%d parried=%d struck=%d blocked=%d rtt=%d" % [up, _heard("parried").size(), _heard("struck").size(), _heard("blocked").size(), roundi(raid.rtt * 1000.0)])
	var downed: bool = await _wait(func() -> bool: return _heard("downed").any(func(e): return e.p == raid.id), 60.0)
	await ow.get_tree().create_timer(0.6).timeout
	_say("downed", downed and Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(_mid(HOME)) < 12.0 and int(ow.clan.state().members[raid.id].power) < 300, "at=%s" % ow.hero_pos)
	_say("fallen", await _wait(func() -> bool: return not ow.clan.has(), 300.0))


func _c() -> void:
	var at := Vector2.ZERO
	# The nearest square that will do, not beside theirs.
	for q in [[6, 1], [0, 1], [6, 3], [6, -1], [3, 4], [7, 2], [3, -2], [5, 4], [7, 4], [8, 1], [2, 5], [9, 2]]:
		if ow.clan.site_why(q) != "":
			continue
		at = _mid(q)
		await _round(at)
		await ow.get_tree().create_timer(0.5).timeout
		if ow.clan.site_why(q) == "":
			break
		at = Vector2.ZERO
	if at == Vector2.ZERO or not await _plant("Low Moon", "indigo"):
		_say("land", at != Vector2.ZERO)
		return
	var home := at
	var out: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][int(ow.clan.state().gate)]
	await _round(home + out * 14.0)
	await _round(_gate_front() + Vector2(1.5, -1.0))
	_say("sees", await _wait(func() -> bool: return raid.folk() >= 1 and raid._figs.size() >= 1 and raid.fight.lock != "", 60.0), "people=%d figures=%d camp=%s" % [raid.folk(), raid._figs.size(), ow.wards.map(func(s): return s.name)])
	# Blow after blow until b is down.
	var began := Time.get_ticks_msec()
	print("WARO c stands lock=%s me=%s" % [raid.fight.lock, _me()])
	while Time.get_ticks_msec() - began < 60000 and not _heard("downed").any(func(e): return e.by == raid.id):
		if raid.fight.lock != "" and raid.sim.can_act(_me()):
			raid.fight.swing("light")
		if raid.fight.lock != "" and raid.pace() > 0.9:
			var to: Vector3 = raid.where(raid.fight.lock)
			var d := Vector2(to.x - ow.hero_pos.x, to.z - ow.hero_pos.z)
			if d.length() > 1.8:
				await _walk(Vector2(to.x, to.z) - d.normalized() * 1.5, 0.6)
		await ow.get_tree().process_frame
	_say("fight", _heard("downed").any(func(e): return e.by == raid.id), "secs=%.1f struck=%d parried=%d" % [(Time.get_ticks_msec() - began) * 0.001, _heard("struck").size(), _heard("parried").size()])
	# The cannon.
	var gun := func() -> Array:
		for g in raid._view.get("g", []):
			if g[3] == ow.clan.state().get("id", "-"):
				return g
		return []
	var g: Array = gun.call()
	_say("cannon", not g.is_empty(), str(g))
	if g.is_empty():
		return
	await _round(Vector2(g[1], g[2]) * 0.01, 1.2)
	raid._say({"k": "x"})
	_say("rope", await _wait(func() -> bool: return raid.prompt() == "LET GO", 3.0), raid.prompt())
	await _round(_mid(HOME) + Vector2(4, -22))
	raid.interact()
	await _wait(func() -> bool: return raid.prompt() == "FIRE", 3.0)
	_say("aimed", raid.prompt() == "FIRE", raid.prompt())
	for i in 6:
		if _heard("o_wall").any(func(e): return e.down and not e.built) or raid.prompt() != "FIRE":
			break
		raid.interact()
		var n := _heard("o_wall").size()
		await _wait(func() -> bool: return _heard("o_wall").size() > n, 20.0)
	var hole := Vector2.ZERO
	for e in _heard("o_wall"):
		if e.down and not e.built:
			hole = Vector2(e.x, e.z) * 0.01
	_say("breach", hole != Vector2.ZERO, "shots=%d hole=%s" % [_heard("o_fired").size(), hole])
	if hole == Vector2.ZERO:
		return
	var in_: Vector2 = (_mid(HOME) - hole).normalized()
	await _wait(func() -> bool: return ow.wards.any(func(s): return s.name == "Night Herons" and s.walls.values().any(func(w): return int(w[1]) <= 0)), 5.0)
	await _walk(hole - Vector2(0, 2.0))
	await _walk(hole + Vector2(0, 2.0))
	_say("inside", Clan.holds({"claims": [HOME]}, ow.hero_pos.x, ow.hero_pos.z), "at=%s in=%s" % [ow.hero_pos, in_])
	var b: Variant = ow.builder()
	_say("their_hut", b.others.any(func(o): return o.state.get("built", []).size() == 6) and ow.terrain._blocked(Vector3(74, 0, 36)) and b.floor_top(74.0, 34.0) > -INF, "")
	var v: Array = []
	for s in ow.wards:
		if s.name == "Night Herons":
			v = s.vault.at
	await _walk(Vector2(v[0], v[1]), 1.5)
	await _wait(func() -> bool: return raid.prompt() == "ROB", 3.0)
	raid.interact()
	_say("rob", await _wait(func() -> bool: return raid.carried() == 40, 60.0), "carried=%d" % raid.carried())
	await _walk(hole + Vector2(0, 2.0))
	await _walk(hole - Vector2(0, 3.0))
	await _round(home + out * 14.0)
	await _walk(home + out * 6.0)
	_say("carried", await _wait(func() -> bool: return int(ow.clan.state().vault.items.get("oak_log", 0)) == 40, 5.0) and raid.carried() == 0, str(ow.clan.state().vault.items))
	# The line drops, and the clan is still there afterwards.
	raid._ws.close()
	raid._lost(Time.get_ticks_msec())
	_say("back", await _wait(func() -> bool: return raid.on() and ow.clan.has(), 15.0) and Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(home) < 12.0, "at=%s" % ow.hero_pos)
	await _round(home + out * 14.0)
	await _round(hole - Vector2(0, 3.0))
	await _walk(hole + Vector2(0, 2.0))
	await _walk(_mid(HOME) + Vector2(0, -1.2))
	await _wait(func() -> bool: return raid.prompt() == "PULL DOWN", 3.0)
	raid.interact()
	_say("banner", await _wait(func() -> bool: return not _heard("o_fallen").is_empty(), 40.0), raid.prompt())

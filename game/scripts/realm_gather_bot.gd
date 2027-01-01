extends "res://scripts/realm_orders_bot.gd"
## ---- A sealed realm walked about in from a story save, and gathered in (tools/check.js scenario `war-gather`; realm_walk.gd,
## war_ledger.gd `gather`): `--autoplay=gather --start=raid --offline --war-at=127.0.0.1:PORT --war-bot=w`. It walks to a spot and gathers,
## goes too fast, asks from too far off, for more than one, for a spot that is bare; drops the line in the middle; and the check kills the
## server at `ready`, as for role `o`, and again at `bare`. Prints "WARO w <name> ok=" per check and "WARO w r n= do= ok= bag=" per receipt.

const SUPPLIES := {"oak_log": 60, "copper_ore": 12, "iron_ore": 6, "marigold": 4}
const RUN := 11.0  # metres a second, within what the server lets feet do

var w: RefCounted
var oaks := 0


func _hear(r: Dictionary) -> void:
	if r.by != "sealed" or r.n == 0:
		return
	told[r.n] = told.get(r.n, []) + [r]
	var got: Dictionary = s.orders.got.back()
	print("WARO w r n=%d do=%s ok=%s bag=%s" % [r.n, r.do, r.ok, JSON.stringify(got.bag)])


## Straight there, trees or not: the server asks only how fast, and about the walls.
func _go(to: Vector2) -> bool:
	var last := Time.get_ticks_msec()
	var until := last + 90000
	while Time.get_ticks_msec() < until:
		await ow.get_tree().process_frame
		var t := Time.get_ticks_msec()
		var d: Vector2 = to - Vector2(ow.hero_pos.x, ow.hero_pos.z)
		if d.length() < 0.2:
			break
		var step: Vector2 = d.limit_length(RUN * minf((t - last) * 0.001, 0.1)) if s.inside() else Vector2.ZERO
		last = t
		ow.hero_pos += Vector3(step.x, 0, step.y)
		ow.hero_pos.y = ow.walk_y(ow.hero_pos.x, ow.hero_pos.z)
		ow.hero.position = ow.hero_pos
		ow.mover._end_xz = Vector2(ow.hero_pos.x, ow.hero_pos.z)
	await _pause(0.4)  # the last of it is said
	return Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(to) < 0.5


func _pause(secs: float) -> void:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	await bot._wait(func() -> bool: return Time.get_ticks_msec() >= until, secs + 1.0)


func _at(k: String) -> Vector2:
	return Vector2(s.spots[k].x, s.spots[k].z) * 0.01


## Oaks by how far they are, none near a camp of the game's own clans.
func _trees() -> Array:
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var homes: Array = w.Rules.CAMP.homes
	var out: Array = s.spots.keys().filter(func(k: String) -> bool: return s.spots[k].mat == "oak_log" and homes.all(func(h: Array) -> bool: return _at(k).distance_to((Vector2(h[0][0], h[0][1]) + Vector2(0.5, 0.5)) * 20.0) > 45.0))
	out.sort_custom(func(a: String, b: String) -> bool: return _at(a).distance_to(here) < _at(b).distance_to(here))
	return out


## Gather as a player does, by the key, and wait for the receipt.
func _pick() -> Dictionary:
	if not await bot._wait(func() -> bool: return w.prompt() == "GATHER", 8.0):
		return {"ok": false, "why": "no prompt: %s" % w.prompt()}
	var n := _next()
	ow.interact()
	await bot._wait(func() -> bool: return told.has(n), 15.0)
	return told[n][0] if told.has(n) else {"ok": false, "why": "no receipt"}


func _story(data: String, disk: String, place: Array) -> bool:
	return JSON.stringify(Run.data) == data and _disk() == disk and disk.length() > 100 and Run.data.gold == 4321 and [ow.hero_pos, ow.hero_yaw] == place


func run() -> void:
	ow.raid.calls = false
	Run.data.gold = 4321
	Run.add_mat("oak_log", 500)
	Run.no_save = false
	Run.save()
	ow.hud.open("clan")
	await ow.get_tree().process_frame
	await ow.get_tree().process_frame
	s = ow.clan.session()
	s.told = _hear
	page = ow.hud._part("clan")
	var data := JSON.stringify(Run.data)
	var disk := _disk()
	var place := [ow.hero_pos, ow.hero_yaw]
	var mine: Dictionary = Run.data
	var raid: RefCounted = ow.raid
	print("WARO w save=%s" % ProjectSettings.globalize_path(Run._path(Run.SAVE_PATH)))
	page.press(page.look_in().get_center())
	await bot._wait(func() -> bool: return s.state == "stranger", 15.0)
	page.press(page._realm._again().get_center())
	await _in()
	await bot._wait(func() -> bool: return not s.view.get("bag", {}).is_empty(), 5.0)
	bot._say("in", s.inside() and s.view.bag == SUPPLIES and s.spots.size() > 30 and page._realm._second() == "WALK THERE", "%d spots" % s.spots.size())
	for side in ["maker", "taker"]:
		if ("--war-duet=" + side) in OS.get_cmdline_user_args():
			await _duet(side == "maker", data, disk, place)
			return
	page.press(page._realm._again().get_center())
	w = s.walk
	bot._say("walks", w != null and ow.war == w and ow.raid == w and not is_same(Run.data, mine) and Run.no_save and ow.hud.screen == "" and Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(Vector2(Land.START.x, Land.START.z)) < 0.1, "at %s" % ow.hero_pos)
	await bot._wait(func() -> bool: return w.on() and w._ahead > -INF, 5.0)

	# The player's own feet, by the land's own movement.
	var pace := Engine.time_scale
	Engine.time_scale = 1.0
	var from: Vector3 = ow.hero_pos
	var epoch: int = w._epoch
	ow._bot = ""
	bot.bots._ar_on = false
	ow.stick = Vector2(0, -1)
	await _pause(2.5)
	ow.stick = Vector2.ZERO
	await _pause(0.5)
	ow._bot = "gather"
	bot.bots._ar_on = true
	Engine.time_scale = pace
	bot._say("feet", from.distance_to(ow.hero_pos) > 3.0 and w._epoch == epoch, "%.1f m" % from.distance_to(ow.hero_pos))

	var trees := _trees()
	var first: String = trees[0]
	var far: String = trees[-1]
	var a: Dictionary = await _ask({"do": "gather", "id": first})
	bot._say("too_far", a.ok == false and a.n > 0 and a.why.begins_with("Too far") and _bag("oak_log") == 60, a.why)
	var went := await _go(_at(first) + Vector2(1.2, 0))
	a = await _pick()
	bot._say("gathered", went and a.ok and await bot._wait(func() -> bool: return _bag("oak_log") == 61, 5.0), "%s %s bag=%d" % [first, a.why, _bag("oak_log")])
	if "--look-show" in OS.get_cmdline_user_args():
		await _pause(600.0)

	# What a cheat would say, standing at the right place.
	await _pause(2.2)
	a = await _ask({"do": "gather", "id": first, "n": 50})
	var b: Dictionary = await _ask({"do": "gather", "id": "no_such_tree"})
	var n := _next()
	var words: Array = [{"do": "gather", "id": first, "goods": {"oak_log": 50}}, {"do": "gather", "id": first, "amount": 50}].map(func(c: Dictionary) -> String: return s.order(c))
	bot._say("claims", not a.ok and a.n > 0 and not b.ok and b.n > 0 and words == [s.Orders.SENSELESS, s.Orders.SENSELESS] and _next() == n and _bag("oak_log") == 61, "%s / %s" % [a.why, b.why])

	# Too fast: put back to where the host last had them, and nothing is to be had from where they said they were.
	var stood: Vector3 = ow.hero_pos
	epoch = w._epoch
	var over := _at(far)
	ow.hero_pos = Vector3(over.x, ow.walk_y(over.x, over.y), over.y)
	a = await _ask({"do": "gather", "id": far})
	bot._say("too_fast", await bot._wait(func() -> bool: return w._epoch > epoch and ow.hero_pos.distance_to(stood) < 0.5, 5.0) and not a.ok and a.why.begins_with("Too far") and _bag("oak_log") == 61, "%d m, %s" % [roundi(over.distance_to(Vector2(stood.x, stood.z))), a.why])

	# The line goes with a gathering said, and with one only written down.
	for said: bool in [true, false]:
		await _pause(2.2)
		n = _next()
		s.order({"do": "gather", "id": first})
		if said:
			s._live(Time.get_ticks_msec())
			s._ws.poll()
		s._drop(Time.get_ticks_msec())
		var lost: bool = not told.has(n) and s.orders.wait.size() == 1
		var held := 62 if said else 63
		bot._say("cut_said" if said else "cut_unsaid", await _in() and await _settled() and lost and told.get(n, []).size() == 1 and told[n][0].ok and ow.war == w and await bot._wait(func() -> bool: return _bag("oak_log") == held, 5.0), "bag=%d" % _bag("oak_log"))

	# Two at once, the second with the hands full; then nothing is left there.
	await _pause(2.2)
	a = await _ask({"do": "gather", "id": first})
	b = await _ask({"do": "gather", "id": first})
	bot._say("one_at_a_time", a.ok and not b.ok and b.why.begins_with("Your hands"), b.why)
	await _pause(2.2)
	b = await _ask({"do": "gather", "id": first})
	bot._say("bare", not b.ok and b.why.begins_with("Nothing is left") and await bot._wait(func() -> bool: return s.bare_for(first) > 0 and w.prompt() == "", 5.0) and _bag("oak_log") == 64, b.why)

	# The server dies with a gathering done and not saved, saved and not answered, and answered.
	var second: String = _trees().filter(func(k: String) -> bool: return k != first)[0]
	var side := _at(second) + Vector2(1.2, 0)
	await _go(side)
	await _pause(7.0)  # the host writes down where its people walked to within five seconds
	var held := 64
	for at: String in ["applied", "saved", "told"]:
		await _in()
		n = _next()
		print("WARO w ready at=%s n=%d" % [at, n])
		await bot._wait(func() -> bool: return s.state == "lost", 30.0)
		await _in()
		await _go(side)
		a = await _pick()
		held += 1
		if at != "told":
			await _in()
		else:
			await bot._wait(func() -> bool: return s.state == "lost", 20.0)
			await _in()
		await _go(side)
		bot._say("crash_" + at, a.ok and told[n].size() == 1 and _next() == n + 1 and await bot._wait(func() -> bool: return _bag("oak_log") == held, 5.0), "n=%d bag=%d %s" % [n, _bag("oak_log"), a.why])
	await _pause(2.2)
	a = await _pick()
	await bot._wait(func() -> bool: return s.bare_for(second) > 0, 5.0)
	print("WARO w bare spot=%s" % second)
	await bot._wait(func() -> bool: return s.state == "lost", 30.0)
	await _in()
	await _go(side)
	b = await _ask({"do": "gather", "id": second})
	bot._say("bare_kept", a.ok and not b.ok and b.why.begins_with("Nothing is left") and _bag("oak_log") == 68, b.why)

	# A clan on the ground they stand on, and what was gathered goes into its vault.
	var q: Array = []
	for far_ in range(2, 20):
		for dx in range(-far_, far_ + 1):
			for dz in range(-far_, far_ + 1):
				var c: Array = [floori(side.x / 20.0) + dx, floori(side.y / 20.0) + dz]
				if q.is_empty() and s._sound(c) and not s._claims.values().any(func(l: Array) -> bool: return l.any(func(o: Array) -> bool: return absi(int(o[0]) - c[0]) < 4 and absi(int(o[1]) - c[1]) < 4)):
					q = c
	await _go((Vector2(q[0], q[1]) + Vector2(0.5, 0.5)) * 20.0)
	ow.hud.open("clan")
	await _pause(0.5)
	n = _next()
	_press("found")
	await bot._wait(func() -> bool: return told.has(n) and not s.clan().is_empty(), 20.0)
	a = await _ask({"do": "put", "id": "oak_log", "n": 68})
	bot._say("camp", told.has(n) and told[n][0].ok and a.ok and await bot._wait(func() -> bool: return _vault("oak_log") == 68 and _bag("oak_log") == 0 and not ow.build.camp.is_empty() and w.mine().get("name", "") == s.clan().name, 6.0), "%s %s vault=%d bag=%d camp=%d mine=%s" % [q, a.why, _vault("oak_log"), _bag("oak_log"), ow.build.camp.size(), w.mine().get("name", "")])
	page.press(page._back())
	await _pause(0.5)
	bot._say("page", ow.hud.screen == "" and s.inside() and ow.war == w)
	ow.hud.open("clan")
	page.press(page._realm._end().get_center())
	await ow.get_tree().process_frame
	bot._say("home", not s.looking() and s.walk == null and ow.war == null and ow.raid == raid and is_same(Run.data, mine) and not Run.no_save and s.authority() == "local" and ow.build.camp.size() > 0)
	bot._say("story", _story(data, disk, place), "%d characters, %d garlic" % [disk.length(), Run.data.gold])
	Run.save()
	var after: Variant = JSON.parse_string(_disk())
	var before: Variant = JSON.parse_string(data)
	after.erase("stamp")
	before.erase("stamp")
	bot._say("saves_on", after == before, str(after.keys().filter(func(k: String) -> bool: return after[k] != before.get(k))))
	FileAccess.open(Run._path(Run.SAVE_PATH), FileAccess.WRITE).store_string(disk)


## Two real games on a loopback host. The paired test drives the same controls as
## the player. No story currency enters the realm, even on the raid start.
func _duet(maker: bool, data: String, disk: String, place: Array) -> void:
	var ready: bool = await bot._wait(func() -> bool: return s.view.get("traders", []).size() == 1, 90.0)
	bot._say("peer", ready)
	if not ready:
		return
	var peer: String = s.view.traders[0].id
	if not maker:
		await bot._wait(func() -> bool: return not s.view.get("offers", []).is_empty(), 40.0)
	page.press(page._realm._exchange().get_center())
	var panel: RefCounted = page._realm._barter
	if panel == null:
		bot._say("exchange", false)
		return
	if maker:
		panel._give = "oak_log"
		panel._want = "iron_ore"
		panel._n = 3
		panel._to = 2
	for button: String in (["send"] if maker else ["review", "accept"]):
		await _pause(0.25)
		var up: bool = await bot._wait(func() -> bool: return panel._buttons.has(button), 8.0)
		bot._say(button, up, str(panel._buttons.keys()))
		if not up:
			return
		if button == "review" and "--barter-view" in OS.get_cmdline_user_args():
			print("DUET offered")
			await _pause(5.0)
		if button == "accept":
			print("DUET review")
			await _pause(5.0 if "--barter-view" in OS.get_cmdline_user_args() else 1.5)
		page.press(panel._buttons[button].get_center())
	var paid: bool = await bot._wait(func() -> bool: return _bag("oak_log") == (57 if maker else 63) and _bag("iron_ore") == (8 if maker else 4), 40.0)
	bot._say("settled", paid, str(s.view.get("bag")))
	page.press(page._quit().get_center())
	page.press(page._realm._again().get_center())
	w = s.walk
	if w == null:
		bot._say("walk", false)
		return
	await bot._wait(func() -> bool: return w.on() and w._ahead > -INF, 10.0)
	var goal := Vector2((load("res://scripts/war_world.gd") as GDScript).muster()) * 0.01
	await _go(goal + Vector2(0.8 if maker else -0.8, 0.0))
	var near: bool = await bot._wait(func() -> bool: return w.fight.lock == peer, 35.0)
	bot._say("lock", near)
	if near:
		var guard := InputEventKey.new()
		guard.keycode = KEY_F
		guard.pressed = true
		var began: bool = w.input(ow.hud, guard)
		await _pause(0.35)
		guard.pressed = false
		var ended: bool = w.input(ow.hud, guard)
		bot._say("guard", began and ended and not w.fight._holding)
		# Trade blows in turn. Simultaneous J presses can correctly interrupt
		# one fighter every time. Count a server injury, never a predicted pose.
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_J
		var until := Time.get_ticks_msec() + 20000
		var cut := false
		var hurt := false
		while w.on() and Time.get_ticks_msec() < until and not (hurt and cut):
			await _pause(0.85)
			if not w.sim.players.has(peer) or not w.sim.players.has(w.id):
				break
			hurt = hurt or int(w.sim.players[w.id].hp) < 100
			cut = cut or int(w.sim.players[peer].hp) < 100
			if not cut and (maker or hurt):
				w.input(ow.hud, key)
		bot._say("contact", hurt and cut, "hurt=%s cut=%s" % [hurt, cut])
		await _pause(2.0)
	ow.hud.open("clan")
	page.press(page._realm._end().get_center())
	await ow.get_tree().process_frame
	bot._say("story", _story(data, disk, place) and ow.war == null)

extends RefCounted
## ---- A sealed realm come into from a story save, and ordered about (tools/check.js scenario `war-orders`; realm_session.gd,
## realm_orders.gd): `--autoplay=gather --start=raid --offline --war-at=127.0.0.1:PORT --war-bot=o`. The page is pressed as a player
## presses it. The check kills the server when this says `ready`, with the server told to die at one point of the next order, and starts
## it again; the line is dropped here. At `killme` this game itself is killed with two orders unanswered, and begins again with
## `--war-part=2`. Prints "WARO o <name> ok=" per check and "WARO o r n= do= ok= bag=" per receipt.

const Clan := preload("res://scripts/clan.gd")
const HEIR := ["name", "r", "run", "w", "wear"]

var bot
var ow
var s: RefCounted
var page: RefCounted
var told := {}  # number -> [results]


func _init(owner_bot) -> void:
	bot = owner_bot
	ow = bot.ow


func _disk() -> String:
	return FileAccess.get_file_as_string(Run._path(Run.SAVE_PATH))


func _hear(r: Dictionary) -> void:
	if r.by != "sealed" or r.n == 0:
		return
	told[r.n] = told.get(r.n, []) + [r]
	print("WARO o r n=%d do=%s ok=%s" % [r.n, r.do, r.ok])


func _next() -> int:
	return maxi(s.orders.last, s.orders.wait.keys().max() if not s.orders.wait.is_empty() else 0) + 1


## Give an order and wait for what became of it. Returns the result, or {}.
func _ask(c: Dictionary, secs := 20.0) -> Dictionary:
	var n := _next()
	var no: String = s.order(c)
	if no != "":
		return {"ok": false, "why": no, "n": 0}
	await bot._wait(func() -> bool: return told.has(n), secs)
	return told[n][0] if told.has(n) else {}


func _press(what: String) -> void:
	page.press(page._realm._acts()[what].get_center())


func _bag(id: String) -> int:
	return int(s.view.get("bag", {}).get(id, 0))


func _vault(id: String) -> int:
	return int(s.clan().get("vault", {}).get("items", {}).get(id, 0))


func _settled() -> bool:
	return await bot._wait(func() -> bool: return s.inside() and s.orders.wait.is_empty() and s.bound == "", 30.0)


func _in() -> bool:
	return await bot._wait(func() -> bool: return s.inside(), 40.0)


func run() -> void:
	ow.raid.calls = false
	Run.data.gold = 4321  # wealth that is to stay at home
	Run.add_mat("oak_log", 500)
	Run.no_save = false  # a robot's game keeps nothing; this one is about what is kept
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
	print("WARO o save=%s" % ProjectSettings.globalize_path(Run._path(Run.SAVE_PATH)))
	page.press(page.look_in().get_center())
	if "--war-part=2" in OS.get_cmdline_user_args():
		await _second()
	else:
		await _first(data)
	bot._say("story", JSON.stringify(Run.data) == data and _disk() == disk and disk.length() > 100 and Run.data.gold == 4321 and [ow.hero_pos, ow.hero_yaw] == place, "%d characters, %d garlic" % [disk.length(), Run.data.gold])
	if "--war-part=2" in OS.get_cmdline_user_args():
		ow.hud._close()
		bot._say("home", await bot._wait(func() -> bool: return not s.looking() and s._ws == null and s.authority() == "local", 5.0) and is_same(s.clan(), Run.data.clan))
		return
	# Two orders, the first said and the second only written down, and this game is killed.
	s.order({"do": "put", "id": "copper_ore", "n": 1})
	s.order({"do": "put", "id": "copper_ore", "n": 1})
	s._live(Time.get_ticks_msec())
	s._ws.poll()
	s._drop(Time.get_ticks_msec())
	s._retry += 1000000
	print("WARO o killme n=%d" % (_next() - 2))
	await ow.get_tree().create_timer(600.0).timeout


## The rules alone against the realm's own book, with lines lost before and after an order, either side started again from what it kept,
## and a server that goes back to an older save. 600 orders, each to be done once and ended once.
func _rules() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var Ledger: GDScript = load("res://scripts/war_ledger.gd")
	var mine: RefCounted = s.Orders.new()
	var book: RefCounted = Ledger.new()
	book.issue("p")
	book.give("p", {"oak_log": 1000000})
	var saved := JSON.stringify(book.to_dict())
	var done := {}  # what was done, by its own amount, as the server's last save has it
	var ended := {}
	var run := func(o: Dictionary) -> Array: return ["", {"oak_log": -int(o.n)}]
	var given := 0
	var guard := 0
	while (given < 600 or not mine.wait.is_empty()) and guard < 20000:
		guard += 1
		if given < 600 and rng.randf() < 0.4:
			given += 1
			mine.add({"do": "put", "id": "oak_log", "n": given})
		var m: Dictionary = mine.next()
		var dice := rng.randf()
		if m.is_empty():
			continue
		if dice > 0.1:  # it arrives
			var r: Dictionary = book.recall("p", m.seq) if m.k == "q" else book.ask("p", m.seq, m.c, run)
			if dice < 0.2:  # the server dies before it is on disk
				book = Ledger.new()
				book.from_dict(JSON.parse_string(saved))
			else:
				saved = JSON.stringify(book.to_dict())
				if dice > 0.3:  # and the answer comes back
					var out: Dictionary = mine.hear(JSON.parse_string(JSON.stringify(r)))
					mine.hear(r)  # twice, even
					if not out.is_empty():
						ended[out.c.n] = ended.get(out.c.n, 0) + (1 if out.ok else 100)
					continue
		# The line is gone, and now and then this game with it.
		if rng.randf() < 0.5:
			var text := JSON.stringify(mine.to_dict())
			mine = s.Orders.new()
			mine.from_dict(JSON.parse_string(text))
		mine.line_up(int(book.row("p").seq))
	var want := 1000060 - 600 * 601 / 2
	bot._say("rules", ended.size() == 600 and ended.values().all(func(n: int) -> bool: return n == 1) and book.row("p").seq == 600 and book.row("p").bag.get("oak_log", 0) == want, "%d turns, %s logs left" % [guard, book.row("p").bag.get("oak_log", 0)])
	# A server back from an older save than it answered from counts from there; another copy's number is not ours; what it cannot read is free again.
	var o: RefCounted = s.Orders.new()
	o.last = 10
	o.add({"do": "raise", "to": 1, "keys": ["1,2,0"]})
	o.add({"do": "quit"})
	o.line_up(7)
	var a: Dictionary = o.next()
	o.hear({"seq": 11, "ok": false, "next": 8})
	var b: Dictionary = o.next()
	var theirs: Dictionary = o.hear({"seq": 8, "h": "somebody", "ok": true, "why": "", "bag": {}})
	var d: Dictionary = o.next()
	o.hear({"seq": 9, "ok": false, "next": 9})
	o.next()
	var free: Dictionary = o.hear({"seq": 9, "ok": false, "why": "That makes no sense", "next": 9})
	bot._say("renumbered", a.k + str(a.seq) == "q11" and b.k + str(b.seq) == "t8" and not theirs.ok and d.k + str(d.seq) == "q9" and not free.ok and o.wait.is_empty() and o.add({"do": "quit"}) == 9, "%s %s %s" % [a, b, d])


func _first(data: String) -> void:
	_rules()
	bot._say("unknown", await bot._wait(func() -> bool: return s.state == "stranger", 15.0) and s.sealed and s.authority() == "look" and page._realm._second() == "COME IN", s.state)
	page.press(page._realm._again().get_center())
	bot._say("in", await _in() and s.authority() == "sealed" and s.view.bag == {"oak_log": 60, "copper_ore": 12, "iron_ore": 6, "marigold": 4} and s.clan().is_empty(), "state=%s bag=%s" % [s.state, s.view.get("bag")])
	var heir: Dictionary = s.heir()
	var keys := heir.keys()
	keys.sort()
	bot._say("heir", keys == HEIR and heir.w == "" and heir.r == "" and heir.wear.size() == 2 and heir.name == String(Run.data.pname), str(heir))
	_press("found")
	bot._say("found", await bot._wait(func() -> bool: return told.has(1) and not s.clan().is_empty(), 60.0) and told[1][0].ok and s.clan().members.has(s._me), "%s at %s" % [s.clan().get("name"), s.clan().get("claims")])
	if "--look-show" in OS.get_cmdline_user_args():
		await _show()
	# The story's own camp code asks nothing here.
	var no: String = ow.clan.move("oak_log", 1, true)
	bot._say("apart", no == s.APART and JSON.stringify(Run.data) == data and _next() == 2, no)
	for i in 4:
		page.press(page._realm._thing(false, page._realm._held(false).find("oak_log")).get_center())
	await _settled()
	bot._say("put", await bot._wait(func() -> bool: return _vault("oak_log") == 40 and _bag("oak_log") == 20, 5.0), "vault=%d bag=%d" % [_vault("oak_log"), _bag("oak_log")])
	_press("raise")
	await _settled()
	bot._say("raise", await bot._wait(func() -> bool: return _vault("oak_log") == 1 and s.rising() != "", 5.0), "vault=%d" % _vault("oak_log"))
	_press("work")
	bot._say("hammer", await bot._wait(func() -> bool: return s.rising() == "" and not s.hammering, 90.0) and s.clan().walls.values().filter(func(w: Array) -> bool: return int(w[0]) == 1 and int(w[1]) == 300).size() == 13, "orders=%d" % told.size())
	await _settled()
	var q: Array = s.clan().claims[0]
	var wall := ["wall", q[0] * 5 + 2, q[1] * 5 + 2, 0]
	var a: Dictionary = await _ask({"do": "build", "p": wall})
	bot._say("build", a.ok and await bot._wait(func() -> bool: return _bag("oak_log") == 17 and s.clan().get("built", []).size() == 1, 5.0), str(a))
	a = await _ask({"do": "down", "p": wall})
	bot._say("down", a.ok and await bot._wait(func() -> bool: return _bag("oak_log") == 20 and s.clan().get("built", []).is_empty(), 5.0), str(a))
	a = await _ask({"do": "put", "id": "copper_ore", "n": 5})
	var b: Dictionary = await _ask({"do": "take", "id": "copper_ore", "n": 2})
	bot._say("take", a.ok and b.ok and await bot._wait(func() -> bool: return _vault("copper_ore") == 3 and _bag("copper_ore") == 9, 5.0))

	# What a cheat would say. Words the realm does not read are not even numbered; the rest it refuses.
	var n := _next()
	var wealth: Array = [{"do": "put", "id": "oak_log", "n": 5, "bag": {"oak_log": 5000}}, {"do": "put", "id": "oak_log", "n": 5, "goods": {"garlic": 4321}}, {"do": "raise", "keys": [], "cost": {}},
		{"do": "put", "id": "oak_log", "n": 5, "weapon": "stormcleaver"}, {"do": "put", "id": {"oak_log": 1}, "n": 5}].map(func(c: Dictionary) -> String: return s.order(c))
	bot._say("claims", wealth.all(func(w: String) -> bool: return w == s.Orders.SENSELESS) and _next() == n)
	var refused: Array = []
	for c: Dictionary in [{"do": "put", "id": "garlic", "n": 4321}, {"do": "put", "id": "oak_log", "n": 500}, {"do": "put", "id": String(Run.data.equipped.weapon), "n": 1}, {"do": "take", "id": "garlic", "n": 1}, {"do": "trade"}]:
		refused.append(await _ask(c))
	bot._say("refused", refused.all(func(r: Dictionary) -> bool: return r.get("ok") == false and r.n > 0) and _bag("oak_log") == 20 and _bag("garlic") == 0 and _vault("garlic") == 0, str(refused.map(func(r: Dictionary) -> String: return r.why)))

	# The line goes with an order said, and with one only written down.
	n = _next()
	s.order({"do": "put", "id": "copper_ore", "n": 1})
	s._live(Time.get_ticks_msec())
	s._ws.poll()
	s._drop(Time.get_ticks_msec())
	var lost: bool = not told.has(n) and s.orders.wait.size() == 1
	bot._say("cut_said", await _in() and await _settled() and lost and told.get(n, []).size() == 1 and told[n][0].ok and await bot._wait(func() -> bool: return _vault("copper_ore") == 4 and _bag("copper_ore") == 8, 5.0), "vault=%d" % _vault("copper_ore"))
	n = _next()
	s.order({"do": "put", "id": "copper_ore", "n": 1})
	s._drop(Time.get_ticks_msec())
	bot._say("cut_unsaid", await _in() and await _settled() and told.get(n, []).size() == 1 and told[n][0].ok and await bot._wait(func() -> bool: return _vault("copper_ore") == 5 and _bag("copper_ore") == 7, 5.0), "vault=%d" % _vault("copper_ore"))

	# The server dies with an order done and not saved, saved and not answered, and answered.
	var held := 5
	for at: String in ["applied", "saved", "told"]:
		await _in()
		n = _next()
		print("WARO o ready at=%s n=%d" % [at, n])
		await bot._wait(func() -> bool: return s.state == "lost", 30.0)
		await _in()
		a = await _ask({"do": "put", "id": "copper_ore", "n": 1}, 60.0)
		held += 1
		await bot._wait(func() -> bool: return s.state == "lost", 20.0)
		await _in()
		bot._say("crash_" + at, a.get("ok") == true and told[n].size() == 1 and _next() == n + 1 and await bot._wait(func() -> bool: return _vault("copper_ore") == held and _bag("copper_ore") == 12 - held, 5.0), "n=%d vault=%d" % [n, _vault("copper_ore")])


func _second() -> void:
	bot._say("kept", await bot._wait(func() -> bool: return s.state == "in", 15.0) and s.may_enter() and s.orders.wait.size() == 2 and not s.orders.got.is_empty(), "waiting=%s" % [s.orders.wait.keys()])
	var ns: Array = s.orders.wait.keys()
	page.press(page._realm._again().get_center())
	await _in()
	bot._say("settled", await _settled() and ns.all(func(n: int) -> bool: return told.get(n, []).size() == 1 and told[n][0].ok) and told.size() == 2
		and await bot._wait(func() -> bool: return _vault("copper_ore") == 10 and _bag("copper_ore") == 2, 5.0), "%s vault=%d bag=%d" % [ns, _vault("copper_ore"), _bag("copper_ore")])
	page.press(page._realm._end().get_center())


## For a picture: a few orders done, and it stays.
func _show() -> void:
	for id: String in ["oak_log", "oak_log", "oak_log", "copper_ore"]:
		page.press(page._realm._thing(false, page._realm._held(false).find(id)).get_center())
	await _settled()
	_press("raise")
	await _ask({"do": "put", "id": "garlic", "n": 50})
	await _ask({"do": "take", "id": "copper_ore", "n": 2})
	print("WARO o shown")
	await ow.get_tree().create_timer(600.0).timeout

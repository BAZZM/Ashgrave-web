extends "res://scripts/tcity_bot.gd"
## ---- The cities' two notice boards (overworld_board.gd), on the mid-game test save (tools/check.js scenario `board`):
## `--autoplay=gather --delf-test --board-test --start=act2` walks to each from the nearest road, opens it with its prompt, prints the rows it
## lists, picks one (a tap at the first board, the keyboard at the second) and asks where the ember trail then leads. "BOARD <name> ok|FAIL"
## a line and "BOARD done: N ok, N FAIL". `--board-shot=N` holds picture N (BOARD_VIEWS; 6 to 8 are the open sheet).

const BOARD_VIEWS := [
	["toff", Vector3(398.9, 2.5, 61.6), Vector3(400.5, 1.8, 66.2), Vector2(402.6, 63.0), 160.0],
	["salt", Vector3(448.5, 2.4, -29.6), Vector3(450.3, 1.8, -33.9), Vector2(452.0, -31.9), 0.0],
	["toff_wide", Vector3(394.0, 3.6, 59.4), Vector3(401.0, 2.0, 67.0), Vector2(399.4, 63.6), 180.0],
	["salt_wide", Vector3(443.6, 3.6, -26.6), Vector3(451.0, 1.8, -34.5), Vector2(449.4, -31.6), 0.0],
	["toff_near", Vector3(400.2, 1.9, 63.6), Vector3(400.5, 1.75, 66.2), Vector2(403.4, 62.0), 160.0],
	["salt_back", Vector3(453.4, 2.6, -37.4), Vector3(450.3, 1.8, -33.9), Vector2(452.4, -31.4), 0.0],
]


func _say(name: String, ok: bool, kv := "") -> void:
	_good += int(ok)
	_bad += int(not ok)
	print("BOARD %s %s %s" % [name, "ok" if ok else "FAIL", kv])


func run() -> void:
	while not Quests.road(true):
		await ow.get_tree().process_frame  # the east's quests come in the east's pack
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--board-shot="):
			var n := int(a.trim_prefix("--board-shot="))
			if n < BOARD_VIEWS.size():
				await _look(BOARD_VIEWS[n], true)
			else:
				await _hold_sheet(n - BOARD_VIEWS.size())
			return
	await _boards()
	print("BOARD done: %d ok, %d FAIL" % [_good, _bad])
	ow.get_tree().quit()


func _place(id: String) -> Dictionary:
	for pl: Dictionary in Land.PLACES:
		if pl.id == id:
			return pl
	return {}


## The sheet as a player has it open: 0 the first page, with a quest in hand; 1 the last page; 2 nothing on offer.
func _hold_sheet(n: int) -> void:
	await _open("toff_board" if n != 1 else "salt_board")
	_begin("city_bell")
	_begin("toff_cure")
	if n == 2:
		for id: String in Quests.ids():
			if Quests.offerable(id):
				Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
		Quests.touch()
	else:
		ow.guide.follow("city_waters")
	var b: Variant = ow.hud._part("board")
	await _frames(4)
	if n == 1:
		b.turn(9)
	var t := 0
	while true:
		await bots._ar_frame()
		t += 1
		if t == 15:
			print("BOARD frame sheet%d pages=%d" % [n, b._pages.size()])


func _frames(n: int) -> void:
	for i in n:
		await ow.get_tree().process_frame


func _begin(id: String) -> void:
	Run.data.quests[id] = {"step": 0, "count": 0, "done": false}
	Quests.touch()


## On foot from the nearest road till the board's prompt is up, and open it.
func _open(id: String) -> bool:
	var to: Vector2 = _place(id).pos
	var from := _road_point(to)
	await _go(from)
	_no_foes()
	_put(from, -INF, to - from)
	var t := 0.0
	var got := false
	while t < 12.0 and not got:
		var v := to - Vector2(ow.hero_pos.x, ow.hero_pos.z)
		ow.cam_yaw = atan2(-v.x, -v.y)
		bots._ar_step(DT, Vector2(0, -0.6) if v.length() > 0.3 else Vector2.ZERO, true)
		got = ow.near.get("id", "") == id and v.length() < 1.2
		t += DT
	_say(id + "_reached", got and ow.prompt() == "READ", "t=%.1f near=%s prompt=%s road=%.1f" % [t, ow.near.get("id", ""), ow.prompt(), Land.road_dist(to.x, to.y)])
	ow.interaction.interact()
	await _frames(2)
	_say(id + "_opens", ow.hud.screen == "board", "screen=%s" % ow.hud.screen)
	return ow.hud.screen == "board"


## Every page's rows, printed; true when each lies on the sheet and every quest is there once.
func _read(id: String) -> void:
	var b: Variant = ow.hud._part("board")
	var all: Dictionary = b.notices()
	var seen := {}
	var whole := true
	for p in b._pages.size():
		ow.hud.page = p
		var last := -INF
		for l: Array in b._laid():
			var r: Dictionary = l[0]
			whole = whole and b._sheet().encloses(l[1]) and l[1].position.y >= last and l[1].end.y < b._turn_at(1).y - 20.0
			last = l[1].end.y - 0.01
			if r.has("id"):
				whole = whole and not seen.has(r.id)
				seen[r.id] = r.text
			print("BOARD row %s p%d %s" % [id, p + 1, "== %s" % r.head if r.has("head") else r.get("say", "%s | %s" % [r.get("name", ""), r.get("text", "")])])
	ow.hud.page = 0
	_say(id + "_rows", whole and seen.size() == all.offer.size() + all.hand.size(), "rows=%d pages=%d offer=%d hand=%d" % [seen.size(), b._pages.size(), all.offer.size(), all.hand.size()])
	var gone := ""
	var asked := 0
	for q: String in Quests.ids():
		if q.begins_with("city_") and Quests.offerable(q):
			asked += 1
			if not seen.has(q):
				gone += " " + q
	_say(id + "_city", gone == "" and asked >= 7, "city quests on offer=%d missing=%s" % [asked, gone])
	_say(id + "_ada", seen.get("city_waters", "") == "Ada Pumphrey, Toffley", str(seen.get("city_waters", "")))


## Where row `quest` can be pressed, its page turned up.
func _row(quest: String) -> Vector2:
	var b: Variant = ow.hud._part("board")
	for p in b._pages.size():
		ow.hud.page = p
		for l: Array in b._laid():
			if l[0].get("id", "") == quest:
				return l[1].get_center()
	return Vector2.INF


func _aims(name: String, at: String) -> void:
	await _frames(3)
	var g: Dictionary = ow.guide.current()
	var path: PackedVector2Array = ow.guide.route(Vector2(ow.hero_pos.x, ow.hero_pos.z), g.get("pos", Vector2.ZERO))
	_say(name, ow.hud.screen == "" and ow.guide.on and g.get("pos") == _place(at).pos and path[-1] == _place(at).pos, "to=%s line=%s" % [g.get("label", ""), ow.guide.line()])


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	ow.hud._input(e)
	await _frames(2)


func _boards() -> void:
	var story: Dictionary = ow.guide.goal()
	# Toffley's, with a tap.
	if await _open("toff_board"):
		_read("toff_board")
		ow.hud._press(0, _row("city_waters"))
		await _aims("tap_ada", "ada")
		# The main line moves a step: the trail is the story's again.
		var main := ""
		for id: String in Quests.MAIN:
			if Quests.active(id) or Quests.QUESTS.has(id) and Quests.offerable(id):
				main = id
				break
		var kept: Variant = Run.data.quests.get(main)
		Run.data.quests[main] = {"step": 1 if kept == null else int(kept.step) + 1, "count": 0, "done": false}
		Quests.touch()
		ow.guide.current()
		_say("story_wins", ow.guide.asked == "", "main=%s" % main)
		if kept == null:
			Run.data.quests.erase(main)
		else:
			Run.data.quests[main] = kept
		Quests.touch()
	# Saltcote's, with the keyboard, and a quest in hand: to its step's place, then picked again, back to the story.
	_begin("city_bell")
	if await _open("salt_board"):
		_read("salt_board")
		for again in 2:
			var to := _row("city_bell")
			var spots: Array = (load("res://scripts/desk_spots.gd") as GDScript).call(&"of", ow.hud)
			await _key(KEY_DOWN)
			var keys: Variant = ow.hud._part("keys")
			var guard := 0
			while absf(keys.at.y - to.y) > 4.0 and guard < 14:
				guard += 1
				await _key(KEY_DOWN if keys.at.y < to.y else KEY_UP)
			_say("keys_on_row%d" % again, keys.shown() and absf(keys.at.y - to.y) < 4.0, "presses=%d spots=%d" % [guard + 1, spots.size()])
			await _key(KEY_ENTER)
			if again == 0:
				await _aims("keys_priory", str(Quests.step("city_bell").place))
				ow.interaction.interact()
				await _frames(2)
			else:
				_say("back_to_story", ow.guide.asked == "" and ow.guide.current().get("pos") == story.get("pos"), "to=%s" % ow.guide.current().get("label", ""))
		ow.interaction.interact()
		await _frames(2)
		await _key(KEY_ESCAPE)
		_say("escape_shuts", ow.hud.screen == "")
	# Nothing on offer.
	for id: String in Quests.ids():
		if Quests.offerable(id):
			Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	for id: String in Quests.ids():  # what those opened
		if Quests.offerable(id):
			Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	Quests.touch()
	ow.interaction.interact()
	await _frames(2)
	var b: Variant = ow.hud._part("board")
	_say("nowt", ow.hud.screen == "board" and b._pages[0].any(func(r: Dictionary) -> bool: return r.get("say", "") == b.NOWT), "offer=%d" % b.notices().offer.size())
	_say("nothing_saved", not Run.data.has("board") and not str(Run.data.settings).contains("asked"))

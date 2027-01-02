extends "res://scripts/realm_gather_bot.gd"
## ---- A player's hand in a sealed realm, told what to press by the check (tools/check/cuts.js, scenarios `war-swap` and `war-raid-cut`):
## `--autoplay=gather --start=raid --offline --war-at=127.0.0.1:PORT --war-bot=x --war-words=FILE`. Each line the check adds to FILE is one
## thing to do, as JSON: ["tap", name], ["keys", name], ["key", code], ["go", x, z], ["cut", seconds], ["state"], ["story"], ["quit"].
## It is answered with "WARO x did N {...}". Taps, arrows, Enter and letters go in as input events through the viewport, the same way
## as a player's, so a button that is not drawn or not in desk_spots.gd cannot be pressed. Nothing of the page is called.

const Spots := preload("res://scripts/desk_spots.gd")

var _words := ""
var _data := ""
var _save := ""
var _place := []
var _moved := {}


func _do(ev: InputEvent) -> void:
	ow.get_viewport().push_input(ev, true)


func _key(code: int) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code as Key
		ev.physical_keycode = code as Key
		ev.pressed = down
		_do(ev)


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		if _house() != null:  # a mouse there: its page is a Control of its own
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = at
			click.global_position = at
			click.pressed = down
			_do(click)
			continue
		var ev := InputEventScreenTouch.new()
		ev.position = at + ow.hud.global_position
		ev.pressed = down
		_do(ev)


## The shared table (land/lantern_shared.gd) while it is up, or null.
func _house() -> Control:
	return ow.lantern.house if ow.hud.screen == "lantern" and ow.lantern != null else null


## On the table's page: its buttons by name, "friend" the first friend, "cell N", "chip N" and "SPIN" of the mat.
func _at_table(name: String) -> Vector2:
	var house := _house()
	var mat: Control = house.table
	var at := Vector2.INF
	if name == "friend":
		for id: String in house.actions:
			at = house.actions[id].get_center() if id.begins_with("friend ") and at == Vector2.INF else at
	elif house.actions.has(name):
		at = house.actions[name].get_center()
	elif mat != null and mat.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		var n := int(name.get_slice(" ", 1))
		if name == "SPIN":
			at = mat.position + mat._button(3).get_center()
		elif name.begins_with("cell "):
			at = mat.position + mat.cells[n].rect.get_center()
		elif name.begins_with("chip "):
			at = mat.position + mat._chip_center(mat.CHIPS.find(n))
	return at if at == Vector2.INF else house.get_global_transform() * at


## The middle of a button on the page as it is drawn now, or INF when there is none of that name.
func _button(name: String) -> Vector2:
	if _house() != null:
		return _at_table(name)
	if ow.hud.screen != "clan":
		return Vector2.INF
	var r: RefCounted = page.realm()
	if r == null:
		return page.look_in().get_center() if name == "look_in" and page.look_in().has_area() else Vector2.INF
	if r._barter != null:
		var b: Dictionary = r._barter._buttons
		return page._quit().get_center() if name == "back" else b[name].get_center() if b.has(name) else Vector2.INF
	if r._pacts != null:
		if name == "back":
			return page._quit().get_center()
		for k: String in r._pacts._buttons:
			if k.begins_with(name + " "):
				return r._pacts._buttons[k].r.get_center()
		return Vector2.INF
	match name:
		"allies": return r._allies().get_center() if s.inside() else Vector2.INF
		"table": return r._table().get_center() if s.inside() and r._seats() else Vector2.INF
		"close": return page._back()
		"disconnect": return r._end().get_center()
		"COME IN", "WALK THERE", "TRY AGAIN": return r._again().get_center() if r._second() == name else Vector2.INF
		"exchange": return r._exchange().get_center() if s.inside() else Vector2.INF
	return r._acts()[name].get_center() if s.inside() and r._acts().has(name) else Vector2.INF


func _shown(name: String, secs := 8.0) -> bool:
	return await bot._wait(func() -> bool: return _button(name) != Vector2.INF, secs)


## With the arrows to the button, by what the ring does from where it is, and Enter.
func _by_keys(name: String) -> bool:
	if not await _shown(name):
		return false
	var ring: RefCounted = ow.hud._part("keys")
	var house := _house()
	var on := func() -> bool: return house.ring.visible if house != null else ring.shown()
	var where := func() -> Vector2: return house.get_global_transform() * house.ring.position if house != null else ring.at
	if not on.call():
		_key(KEY_DOWN)
	for i in 60:
		var to := _button(name)
		if to == Vector2.INF or not on.call():
			return false
		if where.call().distance_to(to) < 2.0:
			_key(KEY_ENTER)
			return true
		# The shortest way there over what can be pressed; one step of it, as the page may change meanwhile.
		var spots: Array = Spots.of(ow.hud)
		var from := {where.call(): 0}
		var row: Array = [where.call()]
		var step := 0
		while not row.is_empty() and step == 0:
			var a: Vector2 = row.pop_front()
			for code: int in ring.WAYS:
				var b: Vector2 = Spots.next(spots, a, ring.WAYS[code])
				if from.has(b):
					continue
				from[b] = code if from[a] == 0 else from[a]
				row.append(b)
				if b.distance_to(to) < 2.0:
					step = from[b]
		if step == 0:
			return false
		_key(step)
		await ow.get_tree().process_frame
	return false


func _tell() -> Dictionary:
	var on: RefCounted = ow.raid
	var walks: bool = s.walk != null
	var barter: RefCounted = page._realm._barter if page._realm != null else null
	return {"in": s.inside(), "state": s.state, "bag": s.view.get("bag", {}), "offers": s.view.get("offers", []), "traders": s.view.get("traders", []),
		"wait": s.orders.wait.size() if s.orders != null else 0, "next": _next() if s.orders != null else 0, "got": s.orders.got.slice(-3) if s.orders != null else [],
		"me": s._me, "realm": s._realm, "screen": ow.hud.screen, "barter": barter != null, "draft": [barter._give, barter._n, barter._want, barter._to] if barter != null else [], "step": barter.STEPS[barter._step] if barter != null else 0,
		"buttons": barter._buttons.keys() if barter != null else [], "note": page._note(), "blocked": barter._blocked(s, barter._offer(s)) if barter != null else "",
		"walks": walks, "at": [ow.hero_pos.x, ow.hero_pos.z], "prompt": on.prompt() if walks else "", "carry": on.carried() if walks and on.on() else 0,
		"table": s.table_state(), "stage": _house().stage if _house() != null else "", "says": _house().note if _house() != null else "", "can": _house().actions.keys() if _house() != null else [],
		"pacts": s.view.get("pacts", []), "history": s.view.get("history", []), "works": on._view.get("w", {}).has(on.id) if walks else false, "clan": s.clan().get("name", ""), "vault": s.clan().get("vault", {}).get("items", {}), "story": _moved}


func _changed(now: Dictionary, was: Dictionary) -> Array:
	return now.keys().filter(func(k: String) -> bool: return now[k] != was.get(k)).map(func(k: String) -> String: return "%s %s: %s" % [k, str(was.get(k)).left(60), str(now[k]).left(60)])


func _act(w: Array) -> bool:
	match w[0]:
		"state": return true
		"tap", "keys", "twice":
			if w[0] == "keys":
				return await _by_keys(w[1])
			if not await _shown(w[1]):
				return false
			if _house() != null:  # a page that has just opened takes no tap for 0.3 s (lantern_house.gd _fresh)
				await bot._wait(func() -> bool: return _house() == null or Time.get_ticks_msec() - _house().opened_at > 350, 2.0)
			var at := _button(w[1])
			_tap(at)
			if w[0] == "twice":
				_tap(at)
			return true
		"key":
			_key(int(w[1]))
			return true
		"go":
			return await _go(Vector2(w[1], w[2]))
		"cut":
			s._drop(Time.get_ticks_msec())
			s._retry += int(float(w[1]) * 1000.0)
			return true
		"story":
			var now := JSON.stringify(Run.data)
			_moved = {"data": now == _data, "disk": _disk() == _save, "place": [ow.hero_pos, ow.hero_yaw] == _place, "where": str([ow.hero_pos, ow.hero_yaw, _place]),
				"keys": _changed(JSON.parse_string(now), JSON.parse_string(_data))}
			return _story(_data, _save, _place)
	return false


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--war-words="):
			_words = a.trim_prefix("--war-words=")
	ow.raid.calls = false
	# The story's own first seconds: what an older save leaves out is filled in (overworld_travel.gd `_infer`).
	var calm := [0, 0]
	await bot._wait(func() -> bool:
		if calm[0] != hash(JSON.stringify(Run.data)):
			calm[0] = hash(JSON.stringify(Run.data))
			calm[1] = Time.get_ticks_msec()
		return Time.get_ticks_msec() - calm[1] > 2000, 15.0)
	Run.data.gold = 4321  # wealth that is to stay at home
	Run.add_mat("oak_log", 500)
	Run.no_save = false
	Run.save()
	_key(KEY_C)
	await bot._wait(func() -> bool: return ow.hud.screen == "clan", 5.0)
	s = ow.clan.session()
	page = ow.hud._part("clan")
	_data = JSON.stringify(Run.data)
	_save = _disk()
	_place = [ow.hero_pos, ow.hero_yaw]
	print("WARO x save=%s" % ProjectSettings.globalize_path(Run._path(Run.SAVE_PATH)))
	var n := 0
	while true:
		await ow.get_tree().process_frame
		var all := FileAccess.get_file_as_string(_words)
		var lines := all.left(all.rfind("\n") + 1).split("\n", false)
		if lines.size() <= n:
			continue
		var w: Array = JSON.parse_string(lines[n])
		n += 1
		if w[0] == "quit":
			print("WARO x did %d {\"ok\":true}" % n)
			return
		var ok := await _act(w)
		await ow.get_tree().process_frame
		print("WARO x did %d %s" % [n, JSON.stringify({"ok": ok}.merged(_tell()))])

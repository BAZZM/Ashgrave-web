extends Node
## tools/desktop_check.py puts this in a copy of the desktop pack as an autoload and plays it. Nothing of it is in any build.

var out := ""
var steam := false


func _arg(name_: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name_):
			return a.get_slice("=", 1)
	return ""


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _say(what: String, ok: bool) -> void:
	print("%s %s" % ["OK" if ok else "FAIL", what])


## Nothing is drawn but the last frames before a picture: there is no graphics card here. (It needs --fixed-fps.)
func _shot(name_: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_webp("%s/%s.webp" % [out, name_], true, 0.85)
	RenderingServer.render_loop_enabled = false


func _key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.render_loop_enabled = false
	out = _arg("out")
	steam = _arg("steam") == "1"
	await _wait(2.0)
	match _arg("check"):
		"scripts": _scripts()
		"walk": await _walk()
		"war": await _war()
	print("DONE")
	get_tree().quit()


## Every script of the pack is compiled, as the release template compiles it with this pack's own autoloads.
func _scripts() -> void:
	var bad := []
	var n := 0
	var dirs := ["res://scripts", "res://land", "res://sea", "res://desk", "res://halls"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for f in DirAccess.get_files_at(d):
			if f.get_extension() == "gd":
				n += 1
				var s := load(d + "/" + f) as GDScript
				if s == null or not s.can_instantiate():
					bad.append(f)
		for sub in DirAccess.get_directories_at(d):
			dirs.append(d + "/" + sub)
	_say("%d scripts compile %s" % [n, bad], bad.is_empty() and n > 300)


func _walk() -> void:
	var desk := get_node("/root/Desk")
	await _wait(3.0)
	await _shot("title")
	desk.open_settings()
	await _wait(0.5)
	await _shot("settings")
	if steam:
		desk.ui._check.pressed.emit()
		await _wait(1.0)
		var page: Node = desk.ui.get_child(-1)
		_say("the credits open", page is CanvasLayer)
		for i in 3:
			await _wait(1.5)
			await _shot("credits%d" % i)
			_say("page %d has text (%d letters)" % [i, page._text.get_total_character_count()], page.page == i and page._text.get_total_character_count() > [300, 9000, 50000][i])
			await _key(KEY_PAGEDOWN)
			_say("page %d can be read on" % i, page._text.get_v_scroll_bar().value > 0)
			await _key(KEY_RIGHT)
		await _key(KEY_ESCAPE)
		await _wait(0.2)
		_say("Esc goes back to the settings", not is_instance_valid(page) and desk.ui.is_open())
		_say("the updater is off", desk.update.state == "off")
	await _key(KEY_ESCAPE)
	await _wait(0.3)
	_say("Esc closes the settings", not desk.ui.is_open())
	var w := get_tree().current_scene
	w.begin()
	await _wait(12.0)
	await _shot("town")
	_say("the hero is dressed in the modular figure", w.hero.find_children("MJ_mod_body", "", true, false).size() == 1)
	await _key(KEY_L)
	await _wait(1.0)
	_say("L %s" % ("does nothing: there is no Lantern House" if steam else "opens the Lantern House"),
		w.lantern == null and w.hud.screen == "" if steam else w.hud.screen == "lantern" and w.lantern.house != null)
	if steam:
		w.hud.open("clan")
		await _wait(1.0)
		await _shot("clan")
		w.hud._close()
		var b: Dictionary = w.hud._buttons()
		_say("the seals have no gap", absf((b.quests as Rect2).position.x - (b.build as Rect2).position.x - 86.0) < 1.0)
		w.hud._press(0, (b.online as Rect2).get_center())
		_say("nothing opens where Online was", w.hud.screen == "")
		Online.set_enabled(true)
		await _wait(3.0)
		_say("online cannot be turned on", not Online.enabled and not Online.connected and Online._links.is_empty())


func _war() -> void:
	await _wait(2.0)
	var w := get_tree().current_scene
	w.war_pick()
	await _wait(10.0)
	w = get_tree().current_scene
	_say("War opens against the bots", w.get("war") != null)
	await _shot("war")

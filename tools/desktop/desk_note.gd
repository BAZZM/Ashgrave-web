extends CanvasLayer
## F8 in the desktop game: "something is wrong here". Takes a picture of the screen, asks for a line of text and keeps
## both with where the hero was, in user://notes/. And when the game did not close the usual way, the next start keeps a
## note of that by itself, with the last place and the log's error lines. Nothing is sent anywhere: the test launcher
## puts the notes in its report (docs/LAUNCHER.md, "F8"), or the folder can be sent by hand.
##
## An autoload of the desktop pack only, put there by tools/desktop.py; the web game does not hold it. `Ink` is the
## launcher's own look (tools/launcher/project/ink.gd), packed beside it.

const Ink := preload("res://scripts/note_ink.gd")
const DIR := "user://notes"
const OPEN := DIR + "/open.json"  # there while the game runs; still there at the next start: it did not close
const KEEP := 40                  # notes kept; the oldest go first

var _shade: ColorRect
var _text: TextEdit
var _picture: Image
var _state := {}
var _scene: Node
var _mode := Node.PROCESS_MODE_INHERIT
var _mouse := Input.MOUSE_MODE_VISIBLE
var _alive := 0.0
var _tick := 0.0
var _off := false
var _marked := false


func _ready() -> void:
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	var robot := Array(args).any(func(a: String) -> bool: return a.begins_with("--autoplay=") or a.begins_with("--golden=") or a.begins_with("--shot="))
	_off = (robot or DisplayServer.get_name() == "headless") and not "--note-test" in args
	if _off:
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	if FileAccess.file_exists(OPEN):
		_stopped()


func _exit_tree() -> void:
	if _marked and FileAccess.file_exists(OPEN):
		DirAccess.remove_absolute(OPEN)


func _process(delta: float) -> void:
	if _off:
		return
	_alive += delta
	_tick += delta
	# Not in the first seconds: a start that only hands over to another (saved settings, the updater) is not a run.
	if _alive > 3.0 and (_tick > 10.0 or not _marked):
		_tick = 0.0
		_marked = true
		_write(OPEN, JSON.stringify(_where()))


static func _write(path: String, text: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	return f != null and f.store_string(text)


static func _stamp() -> String:
	return Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")


## Where the hero is and how the game is running, in plain values. Asks softly: any scene may lack any of it.
func _where() -> Dictionary:
	var out := {"time": Time.get_datetime_string_from_system(), "fps": Engine.get_frames_per_second(), "seconds": int(_alive)}
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://desk_build.json")) if FileAccess.file_exists("res://desk_build.json") else null
	if info is Dictionary:
		out["build"] = int(info.get("build", 0))
	var s := get_tree().current_scene
	if s == null:
		return out
	out["scene"] = s.scene_file_path.get_file().get_basename()
	var at: Variant = s.get("hero_pos")
	if at is Vector3:
		out["at"] = "%.1f, %.1f, %.1f" % [at.x, at.y, at.z]
	for k: Array in [["_biome", "region"], ["tier", "floor"], ["started", "started"]]:
		var v: Variant = s.get(k[0])
		if v is String and v != "" or v is int or v is bool:
			out[k[1]] = v
	if Run.is_duel(s.get("duel")) or Run.is_duel(s):
		out["fighting"] = true
	if Run.loaded:
		out["level"] = Run.combat_level()
		var quests := []
		for id: String in Run.data.get("quests", {}):
			var q: Variant = Run.data.quests[id]
			if q is Dictionary and not q.get("done", false):
				quests.append(id)
		out["quests"] = quests.slice(-6)
	return out


func _stopped() -> void:
	var last: Variant = JSON.parse_string(FileAccess.get_file_as_string(OPEN))
	DirAccess.remove_absolute(OPEN)
	var note: Dictionary = last if last is Dictionary else {}
	note["kind"] = "stopped"
	note["text"] = "The game did not close the usual way."
	# The engine has already put the last run's log aside under its time; the newest of those is that run's.
	var names := DirAccess.get_files_at("user://logs") if DirAccess.dir_exists_absolute("user://logs") else PackedStringArray()
	var logs := Array(names).filter(func(f: String) -> bool: return f.begins_with("godot") and f != "godot.log")
	logs.sort()
	note["errors"] = _errors("user://logs/" + str(logs.back())) if not logs.is_empty() else []
	_write("%s/%s-stopped.json" % [DIR, _stamp()], JSON.stringify(note, "\t"))
	print("NOTE the last run did not close the usual way; noted")


static func _errors(path: String) -> Array:
	var out := []
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if "ERROR:" in line or "crash" in line.to_lower():
			var t := line.strip_edges().left(300)
			for n: String in ["USERPROFILE", "HOME"]:
				if OS.get_environment(n).length() > 3:
					t = t.replace(OS.get_environment(n), "~").replace(OS.get_environment(n).replace("\\", "/"), "~")
			if not t in out:
				out.append(t)
	return out.slice(-20)


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if _off or k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_F8:
		get_viewport().set_input_as_handled()
		if _shade == null:
			_open()
	elif _shade != null and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()
	elif _shade != null and k.keycode in [KEY_ENTER, KEY_KP_ENTER] and not k.shift_pressed:
		get_viewport().set_input_as_handled()
		_keep()


func _open() -> void:
	_picture = get_viewport().get_texture().get_image()  # the screen as it was, before the sheet
	_state = _where()
	_scene = get_tree().current_scene
	if _scene != null:
		_mode = _scene.process_mode
		_scene.process_mode = Node.PROCESS_MODE_DISABLED
		if _scene.get("stick") is Vector2:
			_scene.set("stick", Vector2.ZERO)
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Ink.Pen.brush = (load("res://scripts/brush.gd") as GDScript).font()
	_shade = ColorRect.new()
	_shade.color = Color(Ink.INK, 0.5)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(mid)
	var sheet := Ink.Paper.new(Ink.PAPER, 28, 6)
	sheet.custom_minimum_size.x = 620
	mid.add_child(sheet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	sheet.add_child(col)
	col.add_child(Ink.words("WHAT IS WRONG HERE?", 30, Ink.INK, Ink.Pen.brush))
	col.add_child(Ink.words("A picture of the screen and your place are kept with it. The game waits.", 16))
	_text = TextEdit.new()
	_text.custom_minimum_size.y = 96
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.placeholder_text = "One line is enough"
	Ink.field(_text)
	col.add_child(_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	for b: Array in [["KEEP IT", Ink.RED, _keep, false], ["never mind", Ink.NAVY, _close, true]]:
		var button := Ink.Ink_Button.new(b[0], b[1], 20, b[3])
		button.pressed.connect(b[2])
		row.add_child(button)
	_text.grab_focus()


func _close() -> void:
	_shade.queue_free()
	_shade = null
	_picture = null
	Input.mouse_mode = _mouse
	if is_instance_valid(_scene):
		_scene.process_mode = _mode
	_scene = null


func _keep() -> void:
	var name_ := DIR + "/" + _stamp()
	_state["kind"] = "note"
	_state["text"] = _text.text.strip_edges()
	_state["errors"] = _errors("user://logs/godot.log")
	var ok := _write(name_ + ".json", JSON.stringify(_state, "\t"))
	if ok and _picture != null:
		if _picture.get_width() > 1600:
			_picture.resize(1600, roundi(1600.0 * _picture.get_height() / _picture.get_width()), Image.INTERPOLATE_BILINEAR)
		_picture.save_jpg(name_ + ".jpg", 0.85)
	_trim()
	_close()
	print("NOTE kept" if ok else "NOTE could not be written")
	_tell("Kept. It goes into the launcher's report." if ok else "The note could not be saved: the disk may be full.")


func _trim() -> void:
	var all := Array(DirAccess.get_files_at(DIR)).filter(func(f: String) -> bool: return f.ends_with(".json") and f != "open.json")
	all.sort()
	for f: String in all.slice(0, maxi(all.size() - KEEP, 0)):
		for e: String in [".json", ".jpg"]:
			if FileAccess.file_exists(DIR + "/" + f.get_basename() + e):
				DirAccess.remove_absolute(DIR + "/" + f.get_basename() + e)


func _tell(text: String) -> void:
	var slip := Ink.Paper.new(Ink.PAPER, 14, 8)
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.position = Vector2(24, 24)
	slip.custom_minimum_size.x = 380
	slip.add_child(Ink.words(text, 17))
	add_child(slip)
	await get_tree().create_timer(2.5).timeout
	slip.queue_free()

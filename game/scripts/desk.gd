extends Node
## The desktop build's own layer (Windows, Linux): the window, the settings, the gamepad and the updater. An autoload
## named Desk in the desktop pack only (tools/desktop.py DESKTOP_SETTINGS adds it to that pack's project.godot), so the
## web build never loads this script or the three it loads (docs/DESKTOP.md):
##   desk_update.gd   the self-updater: a newer pack is fetched into user://update/ and the game is started again on it
##   desk_ui.gd       the settings screen and the updater's banner
##   desk_pad.gd      the gamepad: sticks, buttons as the keys the HUDs already read, a pointer for the menus
## Settings are kept in user://settings.json (SETTINGS). F11 or Alt+Enter: full screen. F10: the settings screen.

const Update := preload("res://scripts/desk_update.gd")
const PATH := "user://settings.json"
const OLD_PATH := "user://window.json"  # before the settings screen: {"fullscreen": bool}
## Every setting, its default and the values the screen steps through. quality: "high" is Full with Quality.DESK_FULL,
## "full" the web's Full row, "safe" the web's Safe. msaa: Viewport.MSAA_*. view: chunks of land each way (load_r).
const SETTINGS := {
	"quality": ["high", ["high", "full", "safe"]],
	"fullscreen": [false, [false, true]],
	"vsync": [true, [true, false]],
	"msaa": [2, [0, 1, 2]],
	"view": [3, [2, 3]],
	"detail": [100, [100, 80, 60]],  # the 3D picture's size against the window's, in percent (the HUD stays sharp)
	"fps": [0, [0, 30, 60, 120, 144]],
	"outfit": ["", ["", "start"]],  # "start": the starter outfit on offer, worn whatever armour is on
	"look": ["", ["", "a", "b", "c", "classic"]],
	"figures": ["", ["", "kaykit", "heir", "slim", "mj"]],
	"combat": ["", ["", "tick"]],
	"aura": ["", ["", "auto", "99", "99:calm"]],
	"perf": [false, [false, true]],
	"debug": [false, [false, true]],
	"jamsheed": ["", ["", "now", "always", "off"]],
	"start": ["", ["", "act2", "act3", "raid"]],
}
## The settings that are the web page's address options (?outfit=, ?look=, ?figures=, ?combat=, ?aura=, ?perf=, ?debug=): the game
## reads them once at the start, as game arguments, so a change takes effect at the next launch. _enter_tree starts the
## game again with them when this run lacks one (FLAG_MARK stops a loop); an argument given by hand wins.
const FLAGS := ["outfit", "look", "figures", "combat", "aura", "perf", "debug", "jamsheed", "start"]
const FLAG_MARK := "--desk-flags"
## What picking a quality level sets the two finer settings to.
const PRESET := {"high": {"msaa": 2, "view": 3}, "full": {"msaa": 1, "view": 2}, "safe": {"msaa": 1, "view": 2}}

var settings := {}
## What tools/desktop.py wrote into this pack (res://desk_build.json): {"build": N, "name": "...", ...}.
var info := {}
var build := 0
var update: Node
var ui: CanvasLayer
var pad: Node
var _back := DisplayServer.WINDOW_MODE_MAXIMIZED  # the mode F11 returns to: the one the window had before
var _relaunched := false


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the keys work while the game is paused
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://desk_build.json")) if FileAccess.file_exists("res://desk_build.json") else null
	if d is Dictionary:
		info = d
		build = int(d.get("build", 0))
	_load()
	# The saved address options: start again with them as game arguments, then leave.
	if _flags_boot():
		_relaunched = true
		get_tree().quit()
		return
	# A newer pack that an earlier run downloaded: start the game again on it and leave. Nothing else is set up.
	if Update.boot(build):
		_relaunched = true
		get_tree().quit()
		return
	apply(false)


func _ready() -> void:
	if _relaunched:
		return
	_icon()
	ui = (load("res://scripts/desk_ui.gd") as GDScript).new()
	ui.desk = self
	add_child(ui)
	update = Update.new()
	update.desk = self
	add_child(update)
	pad = (load("res://scripts/desk_pad.gd") as GDScript).new()
	pad.desk = self
	add_child(pad)
	print("DESK build=%d quality=%s" % [build, settings.quality])
	if "--settings" in OS.get_cmdline_user_args():
		open_settings.call_deferred()
	# The desktop build's own self-tests (desk_test.gd), loaded only when asked for.
	if ["--padtest", "--skiptest", "--menutest", "--lanterntest", "--keytest"].any(func(a: String) -> bool: return a in OS.get_cmdline_user_args()):
		add_child((load("res://scripts/desk_test.gd") as GDScript).new())


func _load() -> void:
	for k in SETTINGS:
		settings[k] = SETTINGS[k][0]
	var d: Variant = null
	if FileAccess.file_exists(PATH):
		d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	elif FileAccess.file_exists(OLD_PATH):
		d = JSON.parse_string(FileAccess.get_file_as_string(OLD_PATH))
	else:
		# First run: a player who had picked Safe on the old QUALITY button keeps it.
		settings.quality = "safe" if Run.quality_saved() == "safe" else "high"
		for k in PRESET[settings.quality]:
			settings[k] = PRESET[settings.quality][k]
	if d is Dictionary:
		for k in SETTINGS:
			if d.has(k):
				set_value(k, d[k], false)


## The game arguments the saved address options stand for.
func flag_args() -> PackedStringArray:
	var out := PackedStringArray()
	for k in FLAGS:
		var v: Variant = settings[k]
		if v is bool:
			if v:
				out.append("--" + k)
		elif str(v) != "":
			out.append("--%s=%s" % [k, v])
	return out


func _flags_boot() -> bool:
	var user := OS.get_cmdline_user_args()
	# A pack the updater started never leaves before its first frame: boot(), in the run that started it, would read
	# that as "did not start". It has the arguments that run was given.
	if FLAG_MARK in user or Update.on_main_pack() > 0:
		return false
	var add := PackedStringArray()
	for f in flag_args():
		var name_ := f.split("=")[0]
		var given := false
		for a in user:
			if a == name_ or a.begins_with(name_ + "="):
				given = true
		if not given:
			add.append(f)
	if add.is_empty():
		return false
	var args := PackedStringArray()
	for a in OS.get_cmdline_args():
		if a != "--" and not a in user:
			args.append(a)
	args.append("--")
	args.append_array(user)
	args.append_array(add)
	args.append(FLAG_MARK)
	print("DESK starting again with ", " ".join(add))
	return OS.create_process(OS.get_executable_path(), args) > 0


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))


## Sets one setting to `v` if it is one of its values (numbers from the file arrive as floats). Quality also sets
## what it stands for (PRESET).
func set_value(key: String, v: Variant, preset := true) -> void:
	for o in SETTINGS[key][1]:
		if typeof(o) == TYPE_STRING and typeof(v) == TYPE_STRING and o == v or typeof(o) == TYPE_BOOL and typeof(v) == TYPE_BOOL and o == v \
				or typeof(o) == TYPE_INT and typeof(v) in [TYPE_INT, TYPE_FLOAT] and o == int(v):
			settings[key] = o
			if key == "quality" and preset:
				for k in PRESET[o]:
					settings[k] = PRESET[o][k]


## The next value of a setting (`step` -1 for the one before), applied and saved.
func cycle(key: String, step := 1) -> void:
	var opts: Array = SETTINGS[key][1]
	set_value(key, opts[posmod(opts.find(settings[key]) + step, opts.size())])
	apply(true)
	save()


## Puts the settings in force. `live`: the game is running (the level is saved and the scene's lights are done again);
## false at the start, before the first scene, which reads the level itself.
func apply(live: bool) -> void:
	var q: Script = Run.Quality
	q.set_high(settings.quality == "high")
	q.desk_set["msaa"] = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(settings.msaa)]
	q.desk_set["load_r"] = int(settings.view)
	q.desk_set["scale"] = int(settings.detail) / 100.0
	var level := "safe" if settings.quality == "safe" else "full"
	if Run.quality_override == "" and Run.quality_saved() != level and (live or FileAccess.file_exists(PATH)):
		Run.set_quality(level)
		Run.save()
	if live:
		Run.quality_rev += 1
		Run.quality_apply(get_viewport())
	_set_full(bool(settings.fullscreen))
	var vs := DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != vs:
		DisplayServer.window_set_vsync_mode(vs)
	Engine.max_fps = int(settings.fps)


func open_settings() -> void:
	if ui != null:
		ui.open()


## The last node under the root hears a key first. A scene change puts the new scene after this node, so it moves back
## to the end: Alt+Enter is then taken here and never reaches a HUD as Enter.
func _process(_delta: float) -> void:
	var root := get_parent()
	if get_index() != root.get_child_count() - 1:
		root.move_child(self, -1)


func _input(event: InputEvent) -> void:
	if ui != null and ui.banner_input(event):
		get_viewport().set_input_as_handled()
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_F11 or (k.alt_pressed and k.keycode in [KEY_ENTER, KEY_KP_ENTER]):
		get_viewport().set_input_as_handled()
		settings.fullscreen = not _full()
		_set_full(settings.fullscreen)
		save()
		if ui != null:
			ui.refresh()
	elif k.keycode == KEY_F10 and ui != null:
		get_viewport().set_input_as_handled()
		ui.close() if ui.is_open() else ui.open()
	elif k.keycode == KEY_ESCAPE and ui != null and ui.is_open():
		get_viewport().set_input_as_handled()
		ui.close()


func _full() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## Borderless full screen (not exclusive: Alt+Tab and a second monitor behave), or back to the window as it was.
func _set_full(on: bool) -> void:
	if on == _full():
		return
	if on:
		_back = DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else _back)
	print("DESK fullscreen=%d" % int(on))


## The window's icon (the task bar, Alt+Tab): res://desk_icon.png, which tools/desktop.py packs. The .exe file's own
## icon is put in the file by desktop.py.
func _icon() -> void:
	if not FileAccess.file_exists("res://desk_icon.png"):
		return
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://desk_icon.png")) == OK:
		DisplayServer.set_icon(img)

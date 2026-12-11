extends Node
## The desktop build's window keys (Windows, Linux): F11 or Alt+Enter goes to full screen and back. An autoload named
## Desk in the desktop pack only (tools/desktop.py DESKTOP_SETTINGS adds it to that pack's project.godot), so the web
## build never loads this script. The choice is kept in user://window.json and the game starts the same way next time.

const PATH := "user://window.json"
var _back := DisplayServer.WINDOW_MODE_MAXIMIZED  # the mode F11 returns to: the one the window had before


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the keys work while the game is paused
	if FileAccess.file_exists(PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary and bool(d.get("fullscreen", false)):
			_set(true)


## The last node under the root hears a key first. A scene change puts the new scene after this node, so it moves back
## to the end: Alt+Enter is then taken here and never reaches a HUD as Enter.
func _process(_delta: float) -> void:
	var root := get_parent()
	if get_index() != root.get_child_count() - 1:
		root.move_child(self, -1)


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_F11 or (k.alt_pressed and k.keycode in [KEY_ENTER, KEY_KP_ENTER]):
		get_viewport().set_input_as_handled()
		_set(not _full())
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"fullscreen": _full()}))


func _full() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## Borderless full screen (not exclusive: Alt+Tab and a second monitor behave), or back to the window as it was.
func _set(on: bool) -> void:
	if on == _full():
		return
	if on:
		_back = DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else _back)
	print("DESK fullscreen=%d" % int(on))

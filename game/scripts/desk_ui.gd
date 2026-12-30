extends CanvasLayer
## The desktop build's settings screen and the updater's banner (desk.gd adds this; docs/DESKTOP.md).
##
## The settings screen is made of real buttons, one per setting, so the keyboard (arrows, Enter), the mouse and a
## gamepad (the engine's own ui_* actions: d-pad or stick, A, B) all work it. A press steps the setting to its next
## value, left and right step it either way; each change is in force at once and saved. While it is open the scene
## under it is switched off (its HUD reads every tap, wherever it lands); the autoloads (online, music) keep running.
## The banner is small and at the top; desk.gd offers it each tap first (banner_input), so a tap on Skip is not also
## a tap on the game.

const GOLD := Color(1.0, 0.84, 0.55)
const INK := Color(0.07, 0.06, 0.06, 0.96)
const LABELS := {
	"quality": ["QUALITY", {"high": "High", "full": "Full", "safe": "Safe"}],
	"fullscreen": ["FULL SCREEN", {false: "Off", true: "On"}],
	"vsync": ["VSYNC", {true: "On", false: "Off"}],
	"msaa": ["ANTI-ALIASING", {0: "Off", 1: "2x", 2: "4x"}],
	"view": ["VIEW DISTANCE", {2: "Normal", 3: "Far"}],
	"detail": ["3D DETAIL", {100: "Full", 80: "80% (faster)", 60: "60% (fastest)"}],
	"fps": ["FRAME RATE CAP", {0: "None", 30: "30", 60: "60", 120: "120", 144: "144"}],
	"outfit": ["HERO'S CLOTHES *", {"": "As equipped", "start": "New starter outfit"}],
	"look": ["LOOK *", {"": "Ink and cel", "a": "Cinderlight", "b": "Ash Ledger", "c": "Hearth and Hoar", "classic": "Classic"}],
	"figures": ["FIGURES *", {"": "Default", "kaykit": "KayKit", "heir": "Heir", "slim": "Slim", "mj": "Art (test)"}],
	"combat": ["DUEL TIMING *", {"": "Normal", "tick": "Ticks"}],
	"aura": ["HERO AURA *", {"": "Default", "auto": "By sorcery", "99": "Full", "99:calm": "Full, calm"}],
	"perf": ["PERFORMANCE READOUT *", {false: "Off", true: "On"}],
	"debug": ["DEBUG *", {false: "Off", true: "On"}],
	"jamsheed": ["JAMSHEED *", {"": "Rare, from combat 12", "now": "Waiting at the start", "always": "Every visit to his regions", "off": "Never"}],
	"start": ["TEST START *", {"": "Off: your own save", "act2": "Act 2, combat 25 (test save)", "act3": "Act 3, combat 35 (test save)", "raid": "A raid on your camp (test save)"}],
}
## Rows marked * are the web page's address options: they take effect when the game starts again.
const RESTART_NOTE := "* takes effect the next time the game starts"

var desk: Node
var _font: Font
var _panel: PanelContainer
var _rows := {}
var _status: Label
var _check: Button
var _banner: PanelContainer
var _banner_text: Label
var _banner_bar: ProgressBar
var _banner_buttons: HBoxContainer
var _scene: Node
var _scene_mode := Node.PROCESS_MODE_INHERIT
var _tap_guard := 0
var _view0 := 0


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	_view0 = int(desk.settings.view)
	# The engine's own menu actions know the d-pad and the stick, but not A and B: added here.
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.button_index = pair[1]
		InputMap.action_add_event(pair[0], e)
	_build_banner()


func _box(bg: Color, edge: Color, margin := 10.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_content_margin_all(margin)
	return s


func _button(text: String, size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_stylebox_override("normal", _box(Color(0.09, 0.08, 0.08, 0.94), Color(GOLD, 0.45)))
	b.add_theme_stylebox_override("hover", _box(Color(0.16, 0.13, 0.09, 0.96), Color(GOLD, 0.95)))
	b.add_theme_stylebox_override("pressed", _box(Color(0.16, 0.13, 0.09, 0.96), Color(GOLD, 0.95)))
	b.add_theme_stylebox_override("focus", _box(Color(0.16, 0.13, 0.09, 0.0), GOLD))
	b.add_theme_stylebox_override("disabled", _box(Color(0.09, 0.08, 0.08, 0.6), Color(GOLD, 0.2)))
	return b


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	return l


func is_open() -> bool:
	return _panel != null and _panel.visible


func _build_panel() -> void:
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	move_child(shade, 0)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _box(INK, Color(GOLD, 0.7), 26.0))
	center.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	_panel.add_child(col)
	var title := _label("SETTINGS", 34, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	for key in LABELS:
		var b := _button("", 19)
		b.custom_minimum_size = Vector2(470, 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_step.bind(key, 1))
		b.gui_input.connect(_row_input.bind(key))
		var v := _label("", 19, GOLD)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_right = -16
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		grid.add_child(b)
		_rows[key] = [b, v]
	# Left and right change a value, so up and down walk every row in order, across both columns.
	var keys := _rows.keys()
	for i in keys.size():
		var b: Button = _rows[keys[i]][0]
		if i > 0:
			b.focus_neighbor_top = b.get_path_to(_rows[keys[i - 1]][0])
		if i + 1 < keys.size():
			b.focus_neighbor_bottom = b.get_path_to(_rows[keys[i + 1]][0])
	_status = _label("", 16, Color(1, 1, 1, 0.75))
	_status.custom_minimum_size = Vector2(950, 46)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	col.add_child(foot)
	_check = _button("CHECK FOR UPDATES", 18)
	_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_check.custom_minimum_size.y = 46
	_check.pressed.connect(_on_check)
	foot.add_child(_check)
	var done := _button("CLOSE", 18)
	done.name = "Close"
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done.pressed.connect(close)
	foot.add_child(done)
	var hint := _label(RESTART_NOTE + "\nF10 or Select: this screen     F11: full screen     Esc or B: close", 14, Color(1, 1, 1, 0.55))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)


func open() -> void:
	if is_open():
		return
	if _panel == null:
		_build_panel()
	# The scene under the screen stops (it would read every tap); the autoloads keep running.
	_scene = get_tree().current_scene
	if _scene != null:
		_scene_mode = _scene.process_mode
		_scene.process_mode = Node.PROCESS_MODE_DISABLED
		if _scene.get("stick") is Vector2:
			_scene.set("stick", Vector2.ZERO)
	get_node("Shade").visible = true
	_panel.visible = true
	refresh()
	(_rows["quality"][0] as Button).grab_focus()
	print("DESK settings open")


func close() -> void:
	if not is_open():
		return
	get_node("Shade").visible = false
	_panel.visible = false
	if is_instance_valid(_scene):
		_scene.process_mode = _scene_mode
	_scene = null
	print("DESK settings closed")


func _unhandled_input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _row_input(event: InputEvent, key: String) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		(_rows[key][0] as Button).accept_event()
		_step(key, -1 if event.is_action_pressed("ui_left") else 1)


func _step(key: String, step: int) -> void:
	desk.cycle(key, step)
	refresh()
	print("DESK set %s=%s" % [key, str(desk.settings[key])])


func _on_check() -> void:
	desk.update.check(true)
	refresh()


func refresh() -> void:
	if not is_open():
		return
	for key in _rows:
		(_rows[key][0] as Button).text = "  " + str(LABELS[key][0])
		(_rows[key][1] as Label).text = str(LABELS[key][1].get(desk.settings[key], desk.settings[key]))
	var up: Node = desk.update
	var line := str(desk.info.get("name", "Desktop build %d" % up.running()))
	if up.state == "off":
		line += "  (updates are off)"
	elif up.state == "checking":
		line += "  (looking for updates...)"
	elif up.note != "":
		line += "  -  " + up.note
	if Run.quality_level() != ("safe" if desk.settings.quality == "safe" else "full"):
		line += "\nQuality changes fully at the next launch."
	elif int(desk.settings.view) != _view0:
		line += "\nView distance changes when the land is next loaded."
	_status.text = line
	_check.disabled = up.state in ["off", "checking", "downloading"]


# The updater's banner.

func _build_banner() -> void:
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", _box(INK, Color(GOLD, 0.7), 12.0))
	_banner.visible = false
	var top := CenterContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 14
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	top.add_child(_banner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_banner.add_child(row)
	_banner_text = _label("", 18, Color.WHITE)
	row.add_child(_banner_text)
	_banner_bar = ProgressBar.new()
	_banner_bar.custom_minimum_size = Vector2(180, 20)
	_banner_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_banner_bar.max_value = 1.0
	_banner_bar.show_percentage = false
	_banner_bar.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.6), Color(GOLD, 0.4), 0.0))
	_banner_bar.add_theme_stylebox_override("fill", _box(Color(GOLD, 0.9), Color(GOLD, 0.0), 0.0))
	row.add_child(_banner_bar)
	_banner_buttons = HBoxContainer.new()
	_banner_buttons.add_theme_constant_override("separation", 8)
	row.add_child(_banner_buttons)


func _banner_button(text: String, action: Callable) -> void:
	var b := _button(text, 16)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE  # desk.gd takes the tap (banner_input)
	b.set_meta("action", action)
	_banner_buttons.add_child(b)


var _banner_state := ""


func refresh_banner() -> void:
	var up: Node = desk.update
	if up == null:
		return
	var show: bool = up.state in ["downloading", "ready", "engine"] or (up.state == "failed" and up.note != "")
	_banner.visible = show
	if not show:
		_banner_state = ""
		return
	_banner_bar.visible = up.state == "downloading"
	_banner_bar.value = up.progress()
	_banner_text.text = up.note + ("  %d%% of %.0f MB" % [int(up.progress() * 100.0), up.total / 1e6] if up.state == "downloading" else "")
	if _banner_state == up.state:
		return
	_banner_state = up.state
	for c in _banner_buttons.get_children():
		_banner_buttons.remove_child(c)
		c.queue_free()
	match up.state:
		"downloading":
			_banner_button("SKIP", up.skip)
		"ready":
			_banner_button("RESTART NOW", up.restart)
			_banner_button("LATER", _hide_banner)
		"engine":
			_banner_button("OK", _hide_banner)


func _hide_banner() -> void:
	_banner.visible = false


## A tap or click on the banner: true when it was one (desk.gd then keeps it from the game). The mouse press and the
## touch the engine makes of it both arrive; either presses the button, once.
func banner_input(event: InputEvent) -> bool:
	if _banner == null or not _banner.visible or not (event is InputEventMouseButton or event is InputEventScreenTouch):
		return false
	var pos: Vector2 = event.position
	if not _banner.get_global_rect().has_point(pos):
		return false
	if event.pressed and Time.get_ticks_msec() - _tap_guard > 250:
		for b in _banner_buttons.get_children():
			if (b as Control).get_global_rect().has_point(pos):
				_tap_guard = Time.get_ticks_msec()
				(b.get_meta("action") as Callable).call()
				break
	return true

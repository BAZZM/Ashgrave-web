extends CanvasLayer
## CREDITS AND LICENCES of the Steam build (tools/steam.py puts this file in that pack alone; no other build holds it).
## The settings screen opens it (desk_ui.gd, where the update button stands in the other desktop builds). Three pages on
## one hung sheet of paper: who made it and with what (steam_credits.json), the licences of those things
## (steam_notices.txt), and those of the parts inside the engine, which the engine lists itself.

const InkUi := preload("res://scripts/ink_ui.gd")
const PAGES := ["Credits", "Licences", "Engine parts"]
const STEP := 64.0

var page := 0
var _root := Control.new()
var _text := RichTextLabel.new()
var _tabs: Array[Button] = []
var _font: Font


func _ready() -> void:
	layer = 121  # over the settings screen, which stays open under it
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load("res://fonts/cinzel-700.woff2")
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.draw.connect(_draw_sheet)
	_root.resized.connect(_lay)
	add_child(_root)
	for i in PAGES.size() + 1:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for part in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(part, StyleBoxEmpty.new())
		b.pressed.connect(close if i == PAGES.size() else turn.bind(i))
		_root.add_child(b)
		_tabs.append(b)
	_text.focus_mode = Control.FOCUS_NONE
	_text.threaded = true  # the engine's own list is long
	_text.add_theme_color_override("default_color", InkUi.INK)
	_text.add_theme_font_size_override("normal_font_size", 18)
	_text.add_theme_constant_override("line_separation", 3)
	_root.add_child(_text)
	_lay()
	turn(0)
	print("STEAM credits open")


func close() -> void:
	print("STEAM credits closed")
	queue_free()


func _sheet() -> Rect2:
	var s := _root.size
	var w := minf(s.x - 80.0, 1040.0)
	return Rect2(roundf((s.x - w) * 0.5), 40, roundf(w), roundf(s.y - 76.0))


func _lay() -> void:
	var r := _sheet()
	for i in _tabs.size():
		_tabs[i].position = r.position + Vector2(36 + i * 196.0 if i < PAGES.size() else r.size.x - 176.0, 84)
		_tabs[i].size = Vector2(180 if i < PAGES.size() else 140, 44)
	_text.position = r.position + Vector2(44, 146)
	_text.size = r.size - Vector2(72, 196)
	_root.queue_redraw()


func _draw_sheet() -> void:
	var r := _sheet()
	_root.draw_rect(Rect2(Vector2.ZERO, _root.size), Color(0.02, 0.025, 0.05, 0.86))
	InkUi.slip(_root, r, 7)
	InkUi.rod(_root, r.position - Vector2(0, 3), r.size.x)
	InkUi.words(_root, _font, "Credits and licences", Vector2(r.get_center().x, r.position.y + 58), 34, InkUi.INK, -1.0, true)
	for i in _tabs.size():
		var b := Rect2(_tabs[i].position, _tabs[i].size)
		var last := i == PAGES.size()
		InkUi.stroke(_root, b, InkUi.RED if i == page else InkUi.NAVY if not last else InkUi.INK, 3 + i, 0.95)
		InkUi.words(_root, _font, "Back" if last else PAGES[i], b.get_center() + Vector2(0, 7), 19, InkUi.PAPER, b.size.x - 34.0, true)
	InkUi.words(_root, _font, "Left and right: the pages     Up and down: read on     Esc or B: back", Vector2(r.get_center().x, r.end.y - 20), 15, Color(InkUi.INK, 0.7), r.size.x - 80.0, true)


func turn(i: int) -> void:
	page = posmod(i, PAGES.size())
	_text.clear()
	match page:
		0: _people()
		1: _text.add_text(FileAccess.get_file_as_string("res://steam_notices.txt"))
		2: _engine()
	_text.get_v_scroll_bar().value = 0
	_root.queue_redraw()


func _head(text: String, px := 22) -> void:
	_text.push_font(_font)
	_text.push_font_size(px)
	_text.push_color(InkUi.RED)
	_text.add_text(text)
	_text.pop()
	_text.pop()
	_text.pop()
	_text.newline()


## A role with no name yet is left out, so an unfinished list never shows a gap.
func _people() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://steam_credits.json"))
	_head("BONSAI BADMEN 44", 28)
	_text.newline()
	for p: Dictionary in d.people:
		if str(p.name).strip_edges() != "":
			_head(p.role, 18)
			_text.add_text(p.name)
			_text.newline()
			_text.newline()
	_head("Made with")
	for m: Dictionary in d.made_with:
		_text.newline()
		_text.push_font(_font)
		_text.add_text(m.what)
		_text.pop()
		_text.newline()
		_text.add_text("%s.  %s.%s" % [m.who, m.licence, "  " + str(m.link) if m.link != "" else ""])
		_text.newline()
	_text.newline()
	_text.add_text("The game's music and sounds were made for it. The licences are on the next two pages.")


## What the engine's licence asks every game to show: its own text, then each part inside it, then those parts' licences.
func _engine() -> void:
	_head("Godot Engine")
	_text.add_text(Engine.get_license_text())
	_text.newline()
	_head("Parts inside the engine")
	for part: Dictionary in Engine.get_copyright_info():
		_text.newline()
		_text.add_text(part.name)
		for p: Dictionary in part.parts:
			_text.newline()
			_text.add_text("    (c) %s\n    Licence: %s" % ["\n    (c) ".join(PackedStringArray(p.copyright)), p.license])
		_text.newline()
	var texts := Engine.get_license_info()
	for id: String in texts:
		_text.newline()
		_head(id, 18)
		_text.add_text(texts[id])
		_text.newline()


func _input(event: InputEvent) -> void:
	var by := 0.0
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("ui_left"):
		turn(page - 1)
	elif event.is_action_pressed("ui_right"):
		turn(page + 1)
	elif event.is_action_pressed("ui_up", true):
		by = -STEP
	elif event.is_action_pressed("ui_down", true):
		by = STEP
	elif event.is_action_pressed("ui_page_up", true):
		by = -_text.size.y * 0.9
	elif event.is_action_pressed("ui_page_down", true):
		by = _text.size.y * 0.9
	elif not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return  # the mouse goes to the buttons and the text
	_text.get_v_scroll_bar().value += by
	if is_inside_tree():
		get_viewport().set_input_as_handled()

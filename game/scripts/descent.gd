extends Control
## The way down to a dungeon hall (docs/DUNGEONS.md): the wait while the halls' pack comes, then the hall. The halls are not
## in the core pack: the page fetches them the first time one is entered (index.html `__ag.halls`), on every tier, and
## this mounts them. Run.home_scene() sends here whenever the hero belongs in a hall and the pack is not in yet: from an
## entrance, after a page reload, for a test's `--hall=`. If it does not come: try again, or back to the land.

const Brush := preload("res://scripts/brush.gd")
## Longer than this and the player may turn back, or ask again.
const PATIENCE := 20.0

var _t := 0.0
var _failed := false


static func _page(js: String) -> String:
	return str(JavaScriptBridge.eval("(window.__ag && window.__ag.halls) ? window.__ag.halls(%s) : 'no'" % js, true)) if OS.has_feature("web") else "no"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not Run.halls_here():
		_page("true")


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if Run.halls_here():
		_go()
	elif not _failed:
		var s := _page("false")
		if s == "ok":
			ProjectSettings.load_resource_pack("/halls.pck", false)
		if s == "no" or (s == "ok" and not Run.halls_here()) or _t > PATIENCE:
			_failed = true
			print("HALL FAILED the halls' files did not come (%s)" % s)


func _go() -> void:
	set_process(false)
	if Run.hall_arg and Run.args_ask(["--hall="]):
		Run.hall_arg = false
		(load("res://scripts/dungeon_save.gd") as GDScript).call(&"boot")
	Run.hall_arg = false
	Perf.set(&"_scripts", PackedStringArray())  # it lists the scripts whose text it lets go of once: the halls' are new
	get_tree().change_scene_to_file.call_deferred(Run.home_scene())


func _again() -> void:
	_failed = false
	_t = 0.0
	_page("true")


func _back() -> void:
	Run.hall_arg = false
	Run.halls()["here"] = ""
	Run.save()
	set_process(false)
	get_tree().change_scene_to_file.call_deferred(Run.home_scene())


func _button(i: int) -> Rect2:
	return Rect2(size.x * 0.5 - 250 + i * 260, size.y * 0.66, 240, 58)


func _input(ev: InputEvent) -> void:
	if not _failed:
		return
	if ev is InputEventScreenTouch and ev.pressed:
		for i in 2:
			if _button(i).has_point(ev.position):
				[_again, _back][i].call()
				return
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER]:
			_again()
		elif ev.physical_keycode == KEY_ESCAPE:
			_back()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0D0F1A"))
	var c := size * Vector2(0.5, 0.46)
	var gold := Color(1.0, 0.84, 0.55)
	_line(Brush.font(), "THE DOOR HOLDS" if _failed else "DESCENDING", c, 54, gold)
	if _failed:
		var face := ThemeDB.fallback_font
		_line(face, "The hall could not be fetched. Check your connection,", c + Vector2(0, 42), 19, Color(1, 1, 1, 0.8))
		_line(face, "or reload the page: there may be a newer build.", c + Vector2(0, 68), 19, Color(1, 1, 1, 0.8))
		for i in 2:
			draw_rect(_button(i), Color("#2A2E45"))
			draw_rect(_button(i), gold, false, 2.0)
			_line(face, ["TRY AGAIN", "BACK TO THE LAND"][i], _button(i).get_center() + Vector2(0, 7), 20, gold)
		return
	# Steps going down, lit one after another.
	for i in 5:
		draw_rect(Rect2(c + Vector2(i * 34 - 85, 36 + i * 12), Vector2(34, 5)), Color(gold, 0.15 + 0.85 * maxf(0.0, 1.0 - absf(fmod(_t * 4.0, 6.0) - i))))


func _line(face: Font, text: String, at: Vector2, px: int, color: Color) -> void:
	draw_string(face, at - Vector2(face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

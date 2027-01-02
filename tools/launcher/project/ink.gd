extends RefCounted
## The launcher's look, after the game's menu set (ink_ui.gd): paper tells you something, brush ink is an action or a
## name, cloth is what you own. All of it drawn, no textures, no straight boxes.

const INK := Color("#0D0F1A")
const NAVY := Color("#2C3557")
const SLATE := Color("#69768F")
const PAPER := Color("#EFE7D2")
const RED := Color("#D23A2A")
const PINE := Color("#43654C")
const BRASS := Color("#D9A441")

## Inner classes see each other but not the outer functions, so the shared ones live in a class too.
class Pen:
	static var brush: Font


	static func _wob(i: int, seed_: int) -> float:
		return fposmod(sin(i * 12.9898 + seed_ * 78.233) * 43758.5453, 1.0) - 0.5


	## The outline of a torn sheet: the rectangle with its edges a little uneven.
	static func sheet(s: Vector2, seed_: int, rough: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		var step := 26.0
		var k := 0
		var corners := [Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]
		for c in 4:
			var a: Vector2 = corners[c]
			var b: Vector2 = corners[(c + 1) % 4]
			var n := maxi(int(a.distance_to(b) / step), 1)
			var inward := (b - a).normalized().orthogonal() * -1.0
			for i in n:
				k += 1
				out.append(a.lerp(b, (i + (0.0 if i == 0 else _wob(k, seed_ + 9) * 0.5)) / n) + inward * (_wob(k, seed_) + 0.5) * rough)
		return out


	## One stroke of a wide brush: full at its start, dry and ragged at its end.
	static func stroke(s: Vector2, seed_: int) -> PackedVector2Array:
		var top := PackedVector2Array()
		var low := PackedVector2Array()
		var n := maxi(int(s.x / 18.0), 4)
		for i in n + 1:
			var t := float(i) / n
			var thin := 0.16 * pow(absf(t - 0.45) * 2.0, 3.0)
			top.append(Vector2(t * s.x, s.y * (thin + 0.07 * (_wob(i, seed_) + 0.5))))
			low.append(Vector2(t * s.x, s.y * (1.0 - thin - 0.07 * (_wob(i, seed_ + 5) + 0.5))))
		low.reverse()
		return top + low


## The loading picture behind the sheets: its sky above and its town below, without the title painted across its middle.
class Backdrop extends Control:
	var picture: Texture2D

	func _init() -> void:
		set_anchors_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var tint := Color(0.62, 0.66, 0.85)
		var w := picture.get_width()
		var sky := size.x * 236.0 / w
		draw_texture_rect_region(picture, Rect2(0, 0, size.x, sky), Rect2(0, 0, w, 236), tint)
		draw_texture_rect_region(picture, Rect2(0, sky, size.x, size.y - sky), Rect2(0, 420, w, 340), tint)
		for i in 24:  # the seam, lost in the dark
			draw_rect(Rect2(0, sky - 4.0 * (i + 1), size.x, 8.0 * (i + 1)), Color(INK, 0.07))


class Paper extends PanelContainer:
	var tint := PAPER
	var seed_ := 3
	var edge := INK

	func _init(col := PAPER, margin := 24, s := 3) -> void:
		tint = col
		seed_ = s
		var b := StyleBoxEmpty.new()
		b.set_content_margin_all(margin)
		add_theme_stylebox_override("panel", b)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var p := Pen.sheet(size, seed_, 7.0)
		draw_set_transform(Vector2(5, 7))
		draw_colored_polygon(p, Color(INK, 0.45))
		draw_set_transform(Vector2.ZERO)
		draw_colored_polygon(p, tint)
		p.append(p[0])
		draw_polyline(p, edge, 2.5, true)


class Under extends Control:
	func _init() -> void:
		show_behind_parent = true
		mouse_filter = MOUSE_FILTER_IGNORE
		set_anchors_preset(PRESET_FULL_RECT)

	func _draw() -> void:
		(get_parent() as Ink_Button).under(self)


## An action, written on a stroke of ink. `quiet`: only the words, with a line under them when pointed at.
class Ink_Button extends Button:
	var tint := NAVY
	var quiet := false
	var part := -1.0  # 0 to 1: the stroke fills as a download goes on

	func _init(words := "", col := NAVY, px := 20, soft := false) -> void:
		text = words
		tint = col
		quiet = soft
		focus_mode = FOCUS_ALL
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for s: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			var b := StyleBoxEmpty.new()
			b.content_margin_left = 6 if soft else 26
			b.content_margin_right = b.content_margin_left
			b.content_margin_top = 4 if soft else 11
			b.content_margin_bottom = b.content_margin_top
			add_theme_stylebox_override(s, b)
		var on := col if soft else PAPER
		for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			add_theme_color_override(s, on)
		add_theme_color_override("font_disabled_color", Color(on, 0.55))
		add_theme_font_override("font", Pen.brush)
		add_theme_font_size_override("font_size", px)
		add_child(Under.new(), false, INTERNAL_MODE_FRONT)
		for sig: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up, resized, toggled]:
			sig.connect(func(_a: Variant = null) -> void: get_child(0, true).queue_redraw())

	func under(c: Control) -> void:
		var hot := (is_hovered() or has_focus()) and not disabled
		if quiet:
			if hot or (toggle_mode and button_pressed):
				c.draw_line(Vector2(5, size.y - 3), Vector2(size.x - 5, size.y - 4), tint, 2.5, true)
			return
		var p: PackedVector2Array = Pen.stroke(size, text.length() + int(size.x))
		c.draw_colored_polygon(p, Color(tint.lightened(0.12) if hot else tint, 0.4 if disabled and part < 0.0 else 1.0))
		if part >= 0.0:
			var fill := PackedVector2Array([Vector2.ZERO, Vector2(size.x * part, 0), Vector2(size.x * part + 8, size.y), Vector2(0, size.y)])
			for q in Geometry2D.intersect_polygons(p, fill):
				c.draw_colored_polygon(q, PINE)
		if hot:
			p.append(p[0])
			c.draw_polyline(p, INK, 2.0, true)


static func words(text: String, px := 17, col := INK, face: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", px)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if face != null:
		l.add_theme_font_override("font", face)
	return l


## A place to write: a faint wash with one brushed line under it.
static func field(c: Control) -> void:
	for s: String in ["normal", "focus", "read_only"]:
		var b := StyleBoxFlat.new()
		b.bg_color = Color(NAVY, 0.10 if s == "focus" else 0.05)
		b.border_color = Color(INK, 0.9 if s == "focus" else 0.4)
		b.border_width_bottom = 2
		b.set_content_margin_all(7)
		c.add_theme_stylebox_override(s, b)
	c.add_theme_color_override("font_color", INK)
	c.add_theme_color_override("font_placeholder_color", Color(INK, 0.45))
	c.add_theme_color_override("caret_color", RED)
	c.add_theme_font_size_override("font_size", 16)


static func bar(b: ScrollBar) -> void:
	for k: Array in [["scroll", 0.12], ["grabber", 0.55], ["grabber_highlight", 0.8], ["grabber_pressed", 0.9]]:
		var f := StyleBoxFlat.new()
		f.bg_color = Color(INK, k[1])
		f.set_corner_radius_all(3)
		f.content_margin_left = 3
		f.content_margin_right = 3
		b.add_theme_stylebox_override(k[0], f)

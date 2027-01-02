extends Control
## What a hall adds to the world's HUD (world_hud.gd draws the rest): a bar, a row of brush strokes, a line of help, the
## jump button on a touch screen, the floor's map, and the player's hands while a piece holds the input (dungeon.gd
## grab): swipes and presses. Pieces reach it as `dg.ui`; what they show is keyed by the piece's id and drawn until it
## is taken down.
##
##   bar(id, value, opts)      value 0 to 1. opts: "lo" and "hi" (a lit stretch: the good part; "band" its colour), "label", "color",
##                             "mark": true draws a marker at the value instead of filling up to it (a balance bar)
##   strokes(id, letters, done, opts)   a row of strokes ("L", "R", "U", "D"), the first `done` of them cut; "bad": true
##                             draws them red
##   help(id, text)            a line under them, e.g. what to press
##   clear(id)                 all of a piece's things

const Look := preload("res://scripts/look.gd")
const Read := preload("res://scripts/duel_read.gd")  # the brush of the duel's tells
const RunLog := preload("res://scripts/dungeon_log.gd")
const Laws := preload("res://scripts/duel_laws.gd")
const Brush := preload("res://scripts/brush.gd")
const InkUi := preload("res://scripts/ink_ui.gd")  # core, and already loaded by the bag: the paper slip
const GOLD := Color(1.0, 0.84, 0.55)
const JADE := Color(0.45, 0.9, 0.65)

var dg
var _bars := {}
var _strokes := {}
var _help := {}
var _touch := -1
var _from := Vector2.ZERO
var _moved := false
## The finger that holds the RUN button on a beam (touch screens), -1 for none.
var _run_touch := -1
var _clock := 0.0
## When the line with the laws a returning hall keeps came up (again once they are fixed).
var laws_at := 0.0
var _copied := -9.0
var _lesson := ""
var _lesson_kind := ""
## Whose words they are (a dweller's): the name heads the slip.
var _lesson_who := ""
var _lesson_t := 0.0
## Seconds a first-time line stands.
const LESSON := 6.5
## A line shown for less than this before a fight took the screen was not read.
const LESSON_READ := 3.0
const LESSON_WIDE := 468.0


static func attach(dungeon: Node3D) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 2
	dungeon.add_child(layer)
	var ui: Control = (load("res://scripts/dungeon_hud.gd") as GDScript).new()
	ui.dg = dungeon
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return ui


func bar(key: String, value: float, opts := {}) -> void:
	_bars[key] = {"v": clampf(value, 0.0, 1.0), "o": opts}


func strokes(key: String, letters: Variant, done := 0, opts := {}) -> void:
	_strokes[key] = {"l": Array((letters as String).split("")) if letters is String else letters, "n": done, "o": opts}


func help(key: String, text: String) -> void:
	_help[key] = text


## A first-time line, on a paper slip at the head of the screen (dungeon.gd _teach). One at a time: dungeon.gd keeps a
## second until this one is read. `kind`: its row in dungeons.json `lessons`.
## `who`: a line somebody says (dungeon_piece_dweller.gd); it has no `kind`, and no fight waits for it.
func lesson(text: String, kind := "", who := "") -> void:
	_lesson = text
	_lesson_kind = kind
	_lesson_who = who
	_lesson_t = LESSON


## A fight begins: the slip is put away, and does not wait the fight out to be shown in whatever room comes after.
## Returns the kind of a line that had no time to be read (under LESSON_READ seconds), for dungeon.gd to tell again.
func lesson_cut() -> String:
	var unread := _lesson_kind if _lesson_t > LESSON - LESSON_READ else ""
	_lesson_t = 0.0
	return unread


## A line that has not had its LESSON_READ seconds yet: dungeon.gd holds a fight's start for it.
func lesson_fresh() -> bool:
	return _lesson_kind != "" and _lesson_t > LESSON - LESSON_READ


func lesson_on() -> bool:
	return _lesson_t > 0.0


func clear(key: String) -> void:
	_bars.erase(key)
	_strokes.erase(key)
	_help.erase(key)


func _free() -> bool:
	return is_visible_in_tree() and dg.duel == null and dg.started and dg.hud.screen == ""


## Runs before the world HUD's own (it is later in the tree), and keeps from it what a piece took.
func _input(ev: InputEvent) -> void:
	if dg.hud.screen == "map" and ev is InputEventScreenTouch and ev.pressed and RunLog.words_rect(_log_at()).has_point(ev.position):
		_copied = _clock
		RunLog.copy(dg.id)
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventScreenTouch and not ev.pressed and ev.index == _run_touch:
		_run_touch = -1
		get_viewport().set_input_as_handled()
		return
	if not _free():
		_touch = -1
		_run_touch = -1
		return
	if ev is InputEventScreenTouch and ev.pressed and _run_shown() and _run_rect().has_point(ev.position):
		_run_touch = ev.index
		get_viewport().set_input_as_handled()
		return
	if dg.grabbed() == null:
		_touch = -1
		if ev is InputEventScreenTouch and ev.pressed and Look.touch() and _jump_rect().has_point(ev.position):
			dg.try_jump()
			get_viewport().set_input_as_handled()
		return
	var walk: bool = dg._grab_opts.get("walk", false)
	if ev is InputEventScreenTouch:
		if ev.pressed and _touch == -1 and (not walk or ev.position.x > size.x * 0.45):
			_touch = ev.index
			_from = ev.position
			_moved = false
			get_viewport().set_input_as_handled()
		elif not ev.pressed and ev.index == _touch:
			_touch = -1
			if not _moved:
				dg.input_mash()
			get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag and ev.index == _touch:
		var v: Vector2 = ev.position - _from
		if v.length() >= Hud.SWIPE_MIN:
			_moved = true
			_from = ev.position
			dg.input_swipe(Duel.swipe_letter(v))
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var letter: String = {KEY_LEFT: "L", KEY_RIGHT: "R", KEY_UP: "U", KEY_DOWN: "D"}.get(ev.keycode, "")
		if letter == "" and not walk:
			letter = {KEY_A: "L", KEY_D: "R", KEY_W: "U", KEY_S: "D"}.get(ev.keycode, "")
		if letter != "":
			dg.input_swipe(letter)
		elif ev.keycode == KEY_SPACE:
			dg.input_mash()
		elif ev.keycode == KEY_ESCAPE:
			dg.input_cancel()
		else:
			return
		get_viewport().set_input_as_handled()


## COPY RUN LOG on the map screen (dungeon_log.gd): under the map, at the left.
func _log_at() -> Vector2:
	var p: Rect2 = dg.hud._panel()
	return Vector2(p.position.x + 150, p.end.y - 40)


func _jump_rect() -> Rect2:
	return dg.hud._buttons().jump


## RUN, where the land has its DASH: only on a beam, where the feet go carefully until it is held.
func _run_rect() -> Rect2:
	return dg.hud._buttons().dash


func _run_shown() -> bool:
	return Look.touch() and dg.duel == null and (_run_touch != -1 or not dg.beam_under().is_empty())


func run_held() -> bool:
	return _run_touch != -1


func _process(delta: float) -> void:
	_clock += delta
	if _free():
		_lesson_t -= delta
	# Captions (a level gained, a word from the hall) would lie over a piece's bar and help: they wait until it is done.
	var busy: bool = dg.duel == null and (dg.grabbed() != null or not _bars.is_empty() or not _strokes.is_empty())
	if busy and not dg.hud.hush and dg.hud._caption != "":
		Run.captions.push_front(dg.hud._caption)
		dg.hud._caption = ""
	dg.hud.hush = busy
	queue_redraw()


func _draw() -> void:
	if not _free():
		return
	var h: WorldHud = dg.hud
	var s := size
	var y := s.y * 0.68
	var since := _clock - laws_at
	if since < 6.0 and not dg.Save.unsealed(dg.run):
		var kept: Array = dg.Save.terms(dg.id, dg.run)
		if not kept.is_empty():
			_brush_line("THE HALL KEEPS: %s" % ", ".join(PackedStringArray(kept.map(func(l): return str(Laws.LAWS[l][0])))), Vector2(s.x * 0.5, s.y * 0.36), 46, Color(JADE, clampf(minf(since * 2.0, 6.0 - since), 0.0, 1.0)))
	if _lesson_t > 0.0:
		# Paper, as all that tells you something is (ink_ui.gd). In the head strip between the hall's name and the
		# buttons, where no label over a figure is drawn (world_hud_explore.gd) and above the room's title, a piece's
		# strokes and its bar; it slides in from the edge and out again.
		var lines: Array = h._wrap(_lesson, 19, LESSON_WIDE - 44.0)
		var head := 22.0 if _lesson_who != "" else 0.0
		var tall := 26.0 + lines.size() * 25.0 + head
		var slide := clampf(minf((LESSON - _lesson_t) * 4.0, _lesson_t * 4.0), 0.0, 1.0)
		var r := Rect2(roundf(s.x * 0.5 - LESSON_WIDE * 0.5 + 8.0), roundf(lerpf(-tall - 8.0, 14.0, slide)), LESSON_WIDE, tall)
		InkUi.slip(self, r)
		if head > 0.0:
			InkUi.words(self, h._font, _lesson_who, Vector2(s.x * 0.5 + 8.0, r.position.y + 26.0), 16, InkUi.RED, LESSON_WIDE - 36.0, true)
		for i in lines.size():
			InkUi.words(self, h._font, str(lines[i]), Vector2(s.x * 0.5 + 8.0, r.position.y + 31.0 + head + i * 25.0), 19, InkUi.INK, LESSON_WIDE - 36.0, true)
	for key in _bars:
		var b: Dictionary = _bars[key]
		var w := 420.0
		var r := Rect2(s.x * 0.5 - w * 0.5, y, w, 22)
		draw_rect(r.grow(4.0), Color(0.02, 0.015, 0.015, 0.9))
		draw_rect(r, Color(0.3, 0.28, 0.3, 0.9))
		if b.o.has("lo"):
			draw_rect(Rect2(r.position.x + w * float(b.o.lo), y, w * (float(b.o.hi) - float(b.o.lo)), 22), Color(b.o.get("band", JADE), 0.55))
		var col: Color = b.o.get("color", GOLD)
		if b.o.get("mark", false):
			draw_rect(Rect2(r.position.x + w * b.v - 4.0, y - 8.0, 8.0, 38.0), col)
		else:
			draw_rect(Rect2(r.position, Vector2(w * b.v, 22)), col)
		if b.o.has("label"):
			_words(h, str(b.o.label), Vector2(s.x * 0.5, y - 14.0), 20, Color.WHITE)
		y += 62.0
	var top := s.y * 0.3
	for key in _strokes:
		var k: Dictionary = _strokes[key]
		var n: int = (k.l as Array).size()
		var step := minf(110.0, s.x * 0.8 / maxi(n, 1))
		for i in n:
			var c := Vector2(s.x * 0.5 + (i - (n - 1) * 0.5) * step, top)
			var d: Vector2 = {"L": Vector2.LEFT, "R": Vector2.RIGHT, "U": Vector2.UP}.get(k.l[i], Vector2.DOWN)
			var col := Color("#be2130") if k.o.get("bad", false) else (JADE if i < int(k.n) else Color(0.96, 0.92, 0.82))
			Read.brush(self, c - d * step * 0.38, c + d * step * 0.38, 15.0, col)
		top += 120.0
	for key in _help:
		_words(h, str(_help[key]), Vector2(s.x * 0.5, y + 6.0), 20, Color(1, 1, 1, 0.85))
		y += 28.0
	if _run_shown():
		var b := _run_rect()
		draw_circle(b.get_center(), 62.0, Color(GOLD, 0.4) if run_held() else Color(0, 0, 0, 0.4))
		draw_arc(b.get_center(), 62.0, 0, TAU, 40, Color(1, 1, 1, 0.6), 3.0, true)
		_words(h, "RUN", b.get_center() + Vector2(0, 8), 22, Color.WHITE)
	if Look.touch() and dg.grabbed() == null:
		var j := _jump_rect()
		draw_circle(j.get_center(), 62.0, Color(0, 0, 0, 0.4))
		draw_arc(j.get_center(), 62.0, 0, TAU, 40, Color(1, 1, 1, 0.6), 3.0, true)
		_words(h, "JUMP", j.get_center() + Vector2(0, 8), 22, Color.WHITE)


func _brush_line(text: String, at: Vector2, px: int, col: Color) -> void:
	var p := at - Vector2(Brush.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 0)
	draw_string_outline(Brush.font(), p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 9, Color(0.02, 0.015, 0.015, 0.85 * col.a))
	draw_string(Brush.font(), p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## Text on this layer (WorldHud._text draws on its own).
func _words(h: WorldHud, text: String, at: Vector2, px: int, col: Color) -> void:
	var w := h.text_width(text, px)
	draw_string_outline(h._font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, col.a * 0.8))
	draw_string(h._font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## The map screen, drawn on the world HUD: rooms and passages from above, lower floors darker, the rooms entered lit.
func draw_map(h: WorldHud, p: Rect2) -> void:
	h._text("%s, floor %d" % [dg.place_name(), dg.floor_n], p.position + Vector2(28, 60), 34, GOLD, false, 420.0)
	var area := Rect2(p.position.x + 40, p.position.y + 100, p.size.x - 80, p.size.y - 140)
	var all: Array = (dg.plan.surfs as Array).duplicate()
	all.sort_custom(func(a, b): return a.y < b.y)
	var bounds: Rect2 = all[0].rect
	for s: Dictionary in all:
		bounds = bounds.merge(s.rect)
	var k := minf(area.size.x / bounds.size.x, area.size.y / bounds.size.y)
	var off := area.get_center() - bounds.get_center() * k
	for s: Dictionary in all:
		var seen: bool = s.room == "" or dg.has_fact("room:" + s.room)
		var col := Color(0.42, 0.39, 0.38) if seen else Color(0.2, 0.19, 0.2)
		h.draw_rect(Rect2((s.rect as Rect2).position * k + off, (s.rect as Rect2).size * k), col.darkened(clampf(-float(s.y) * 0.1, 0.0, 0.5)))
	for l: Dictionary in dg.plan.links.values():
		if not (l.door as Dictionary).is_empty() and l.door.on:
			h.draw_rect(Rect2((l.door.rect as Rect2).position * k + off, (l.door.rect as Rect2).size * k).grow(1.5), JADE)
	for e: Dictionary in dg.ents:
		if not dg.has_fact("room:" + str(e.get("room", e.piece.room if e.has("piece") else ""))):
			continue
		var c := Vector2(e.pos.x, e.pos.z) * k + off
		match e.type:
			"foe": h._diamond(c, 6.0, Color(1.0, 0.35, 0.25))
			"shrine": h.draw_circle(c, 6.0, JADE)
			"chest": h.draw_rect(Rect2(c - Vector2(6, 5), Vector2(12, 10)), Color(0.9, 0.7, 0.2))
			"stairs", "exit": h.draw_rect(Rect2(c - Vector2(12, 3), Vector2(24, 6)), GOLD)
	# The name of every room entered, along its top edge: a room not yet found (a secret one too) has none.
	for r: Dictionary in dg.plan.rooms.values():
		if not r.data.has("name") or not dg.has_fact("room:" + str(r.id)):
			continue
		var rr := Rect2((r.rect as Rect2).position * k + off, (r.rect as Rect2).size * k)
		# Drawn here, not by h._text: the cel look turns that to ink, which does not read on a room's dark ground.
		# In two lines where one is wider than the room; a room under another has its name along the foot.
		var lines := PackedStringArray([str(r.data.name)])
		var fit := maxf(rr.size.x - 8.0, 40.0)
		var cut := lines[0].find(" ", lines[0].length() / 2 - 1)
		if h._font.get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > fit and cut > 0:
			lines = PackedStringArray([lines[0].substr(0, cut), lines[0].substr(cut + 1)])
		var w := 0.0
		for line in lines:
			w = maxf(w, h._font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
		var z := clampf(fit / w, 0.62, 1.0)
		var col := Color(0.94, 0.91, 0.82, 1.0 if r.id == dg.room else 0.8)
		var top := rr.position.y + 17.0 if float(r.y) >= 0.0 else rr.end.y - 6.0 - 16.0 * z * (lines.size() - 1)
		for i in lines.size():
			var lw: float = h._font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			h.draw_set_transform(Vector2(rr.get_center().x, top + 16.0 * z * i), 0.0, Vector2(z, z))
			h.draw_string_outline(h._font, Vector2(-lw * 0.5, 0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0.08, 0.08, 0.12, col.a))
			h.draw_string(h._font, Vector2(-lw * 0.5, 0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
		h.draw_set_transform(Vector2.ZERO)
	h.draw_circle(Vector2(dg.hero_pos.x, dg.hero_pos.z) * k + off, 7.0 + sin(_clock * 5.0), Color.WHITE)
	RunLog.draw_words(h, _log_at(), "COPIED" if _clock - _copied < 2.0 else RunLog.WORDS)

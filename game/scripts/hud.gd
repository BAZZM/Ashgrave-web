class_name Hud
extends Control

const Look := preload("res://scripts/look.gd")  # debug art-direction looks (--look=a|b|c); off without the argument
const LookUi := preload("res://scripts/look_ui.gd")
const Tune := preload("res://scripts/combat_tune.gd")
const Tick := preload("res://scripts/combat_tick.gd")
const Art := preload("res://scripts/art.gd")  # Midjourney art read at run time; nothing drawn when a file is missing

const SWIPE_MIN := 60.0
const BTN := 160.0
const GOLD := Color(1.0, 0.84, 0.55)
const BLOOD := Color(0.91, 0.16, 0.23)
const BONE := Color(0.97, 0.9, 0.78)
const SOOT := Color(0.06, 0.035, 0.045, 0.95)
const STEEL := Color(0.68, 0.87, 0.98)

var duel: Duel

var _swipe_touch := -1
var _swipe_start := Vector2.ZERO
var _block_touch := -1
var _trail: Array = []
var _banners: Array = []
var _floaters: Array = []
var _streaks: Array = []
var _hurt := 0.0
var _result_shown := false
var _result_win := false
var _result_age := 0.0
var _recap: RefCounted
var _font: Font
var _vignette: GradientTexture2D
var _edge_tex: GradientTexture2D
var _edge := 0.0
var _edge_col := Color.WHITE
var _pulse := 0.0
var _e_hp_lag := 1.0
var _p_hp_lag := 1.0
var _clock := 0.0
var _caption := ""
var _caption_age := 0.0
## The parry window just opened (1 to 0): duel_read.gd tell() flashes.
var _win_flash := 0.0
## Gestures (the default; Run.data.buttons brings the dodge and block buttons back): index -> {"at", "ms", "moved",
## "mode"}. A press that stays still is a tap (dodge to that side of the screen) when it lifts before
## Tune.READ.hold_time, a block while it is held past it; one that moves is a swipe.
var _gest := {}


func _ready() -> void:
	Look.measure_side(get_viewport_rect().size.x)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font
	if ResourceLoader.exists("res://fonts/cinzel-700.woff2"):
		_font = load("res://fonts/cinzel-700.woff2")
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.62))
	g.set_offset(0, 0.45)
	_vignette = GradientTexture2D.new()
	_vignette.gradient = g
	_vignette.fill = GradientTexture2D.FILL_RADIAL
	_vignette.fill_from = Vector2(0.5, 0.5)
	_vignette.fill_to = Vector2(1.0, 1.0)
	_vignette.width = 128
	_vignette.height = 128
	# White at the screen edge and clear in the middle; tinted when drawn (edge flashes).
	var ge := Gradient.new()
	ge.set_color(0, Color(1, 1, 1, 0))
	ge.set_color(1, Color(1, 1, 1, 0.85))
	ge.set_offset(0, 0.5)
	_edge_tex = GradientTexture2D.new()
	_edge_tex.gradient = ge
	_edge_tex.fill = GradientTexture2D.FILL_RADIAL
	_edge_tex.fill_from = Vector2(0.5, 0.5)
	_edge_tex.fill_to = Vector2(1.0, 1.0)
	_edge_tex.width = 64
	_edge_tex.height = 64


func _rects() -> Dictionary:
	var s := size
	var m := 26.0
	var mx := maxf(50.0, Look.side)
	return {
		"dodge_l": Rect2(mx, s.y - BTN - m, BTN, BTN),
		"dodge_r": Rect2(s.x - BTN - mx, s.y - BTN - m, BTN, BTN),
		"block": Rect2(s.x * 0.5 - BTN * 0.55, s.y - BTN * 0.85 - m, BTN * 1.1, BTN * 0.85),
		"super": Rect2(s.x - BTN * 0.8 - mx, s.y - BTN * 1.95 - m * 2.0, BTN * 0.8, BTN * 0.8),
		"pause": Rect2(s.x - 64 - mx, 30, 64, 64),
		"flask": Rect2(mx + BTN * 0.1, s.y - BTN * 1.95 - m * 2.0, BTN * 0.8, BTN * 0.8),
		"spell": Rect2(mx + BTN * 0.1, s.y - BTN * 2.8 - m * 2.6, BTN * 0.8, BTN * 0.8),
		"ranged": Rect2(s.x - BTN * 0.8 - mx, s.y - BTN * 2.8 - m * 2.6, BTN * 0.8, BTN * 0.8),
	}


## Where a press lands: `_rects`, with the discs where they are drawn. On a desktop (`_desk`) they are drawn at half
## size in a cluster at the foot of the screen, and their click areas go with them (a little larger than the disc).
func _hit_rects() -> Dictionary:
	var r := _rects()
	if not _desk():
		if Look.touch():
			r.pause = (r.pause as Rect2).grow(14.0)  # 64 units is about 34 CSS pixels on a phone
		return r
	var off := _desk_origin()
	for key in DESK_KEYS:
		var rr: Rect2 = r[key]
		r[key] = Rect2(off + rr.position * DESK_K, rr.size * DESK_K).grow(6.0)
	return r


func _desk_origin() -> Vector2:
	return Vector2(size.x * 0.5 * (1.0 - DESK_K), size.y * (1.0 - DESK_K) - 34.0)


func _alert_rect(i: int) -> Rect2:
	return _gread().disc_rect(duel, i, size)


func _menu_rects() -> Array:
	var s := size
	var w := 420.0
	var out := []
	for i in 3:
		out.append(Rect2(s.x * 0.5 - w * 0.5, s.y * 0.3 + i * 78.0, w if i == 0 else w * 0.5 - 5.0, 62))
	# Row 4, two halves: the music level and the effects level (music.gd).
	for i in 2:
		out.append(Rect2(s.x * 0.5 - w * 0.5 + i * (w * 0.5 + 5.0), s.y * 0.3 + 3 * 78.0, w * 0.5 - 5.0, 62))
	# Row 2's right half: gestures or buttons. Row 3's right half: reduce flashing.
	out.append(Rect2(s.x * 0.5 + 5.0, s.y * 0.3 + 78.0, w * 0.5 - 5.0, 62))
	out.append(Rect2(s.x * 0.5 + 5.0, s.y * 0.3 + 2 * 78.0, w * 0.5 - 5.0, 62))
	# Beside RESUME: the training panel (duel_train.gd), in fights against the game only.
	out.append(Rect2(s.x * 0.5 + w * 0.5 + 24.0, s.y * 0.3, 230.0, 62))
	return out


## The training panel while it shows (duel_train.gd, loaded at the first press of TRAINING).
var _train: RefCounted
var _train_open := false


## Fight controls: gestures (default) or the old dodge and block buttons.
func _buttons() -> bool:
	return bool(Run.data.get("buttons", false))


## The arrow keys are swipes, as in the halls' puzzles (dungeon_hud.gd): a cut, a parry or the finishing blow that way.
const CUTS := {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}
var _by_keys := false  # the last cut was an arrow key's: the prompts say PRESS, not DRAG
var _turn_to := 0  # which of the others TAB faces next


func _input(event: InputEvent) -> void:
	Look.saw(event)
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_press(event.index, event.position)
		else:
			_on_release(event.index)
	elif event is InputEventScreenDrag:
		if _gest.has(event.index) and (event.position - (_gest[event.index].at as Vector2)).length() >= float(Tune.READ.tap_move):
			_gest[event.index].moved = true
		if event.index == _swipe_touch and not duel.paused:
			_trail.append({"p": event.position, "t": 0.0})
			var v: Vector2 = event.position - _swipe_start
			if v.length() >= SWIPE_MIN:
				_by_keys = false
				duel.input_swipe(v)

				_swipe_start = event.position
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_A: duel.input_dodge(-1)
			KEY_D: duel.input_dodge(1)
			KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
				_by_keys = true
				duel.input_swipe(CUTS[event.keycode] * 120.0)
			KEY_TAB:
				# One swap after another goes round them all.
				if duel.started and not duel.paused and not duel.others.is_empty():
					_turn_to %= duel.others.size()
					duel.switch_target(_turn_to)
					_turn_to += 1
			KEY_SPACE:
				if duel.lock >= 0.0:
					duel.input_lock_push()
				else:
					duel.input_block(true)
			KEY_F: duel.input_super()
			KEY_Q: duel.input_potion()
			KEY_R: duel.input_ranged()
			KEY_C: duel.input_spell()
			KEY_X: duel.input_slip()
			KEY_ESCAPE, KEY_P: duel.set_paused(not duel.paused)
			KEY_ENTER:
				if not duel.started:
					duel.begin()
				elif _result_shown and _result_age > 0.8:
					_leave()
	elif event is InputEventKey and not event.pressed and event.keycode == KEY_SPACE:
		duel.input_block(false)


func _on_press(index: int, pos: Vector2) -> void:
	if not duel.started:
		duel.begin()
		return
	if _result_shown:
		_press_result(pos)
		return
	var r := _hit_rects()
	if duel.paused and _train_open:
		_train_open = _train.press(self, duel, pos)
		return
	if duel.paused:
		var m := _menu_rects()
		if m[0].has_point(pos) or r.pause.has_point(pos):
			duel.set_paused(false)
		elif m[7].has_point(pos) and duel.pvp.is_empty():
			if _train == null:
				_train = load("res://scripts/duel_train.gd").new()
			_train_open = true
		elif m[1].has_point(pos):
			Run.data.assist = not Run.data.assist
			Run.save()
		elif m[2].has_point(pos):
			Run.data.sound = not Run.data.sound
			AudioServer.set_bus_mute(0, not Run.data.sound)
			Run.save()
		elif m[5].has_point(pos):
			Run.data["buttons"] = not _buttons()
			Run.save()
		elif m[6].has_point(pos):
			Run.data["calm"] = not bool(Run.data.get("calm", false))
			Run.save()
		elif m[3].has_point(pos):
			Music.cycle_music()
		elif m[4].has_point(pos):
			Music.cycle_sfx()
		return
	for i in duel.others.size():
		if _alert_rect(i).grow(14).has_point(pos):
			duel.switch_target(i)
			return
	if r.pause.has_point(pos):
		duel.set_paused(true)
	elif duel.slipper() != null and duel.slipper().slip_rect().has_point(pos):
		duel.input_slip()
	elif duel.lock >= 0.0:
		# A clash: every press is a push (no dodge, block or swipe from it).
		duel.input_lock_push()
	elif _buttons() and r.dodge_l.has_point(pos):
		duel.input_dodge(-1)
	elif _buttons() and r.dodge_r.has_point(pos):
		duel.input_dodge(1)
	elif _buttons() and r.block.has_point(pos):
		_block_touch = index
		duel.input_block(true)
	elif r.super.has_point(pos):
		duel.input_super()
	elif r.flask.has_point(pos):
		duel.input_potion()
	elif duel.spell_id != "" and r.spell.has_point(pos):
		duel.input_spell()
	elif duel.ranged_id != "" and r.ranged.has_point(pos):
		duel.input_ranged()
	else:
		if not _buttons():
			_gest[index] = {"at": pos, "ms": Time.get_ticks_msec(), "moved": false, "mode": ""}
		if _swipe_touch == -1:
			_swipe_touch = index
			_swipe_start = pos
			_trail.clear()
			_trail.append({"p": pos, "t": 0.0})


func _press_result(_pos: Vector2) -> void:
	if _result_age >= 0.8:
		_leave()


## Off the result. This key or touch is spent: the land's own HUD wakes within the same event, and took it for a FIGHT with
## whoever stood in reach before the fight (one lost began again at once; one won began with a figure that was gone, and the game crashed).
func _leave() -> void:
	get_viewport().set_input_as_handled()
	duel.proceed("")


func _on_release(index: int) -> void:
	if index == _block_touch:
		_block_touch = -1
		duel.input_block(false)
	if index == _swipe_touch:
		_swipe_touch = -1
	if _gest.has(index):
		var g: Dictionary = _gest[index]
		_gest.erase(index)
		if g.mode == "" and not g.moved and not duel.paused:
			duel.input_dodge(-1 if (g.at as Vector2).x < size.x * 0.5 else 1)


## Gestures: a still press held past Tune.READ.hold_time starts a block (until it lifts).
func _tick_gestures() -> void:
	var now := Time.get_ticks_msec()
	for index in _gest:
		var g: Dictionary = _gest[index]
		if g.mode == "" and not g.moved and duel.lock < 0.0 and now - int(g.ms) >= int(Tick.q(float(Tune.READ.hold_time)) * 1000.0):
			g.mode = "block"
			if _block_touch == -1 and not duel.paused:
				_block_touch = index
				duel.input_block(true)


## duel_read.gd (its static drawing), loaded at the first blow it draws (not at all in a fight without one).
var _read_script: GDScript


func _read() -> GDScript:
	if _read_script == null:
		_read_script = load("res://scripts/duel_read.gd")
	return _read_script


## duel_group_read.gd (the guides of a fight with more than one foe), loaded at the first frame of a group fight; null in any other.
var _gread_script: GDScript


func _gread() -> GDScript:
	if _gread_script == null and duel.group != null:
		_gread_script = load("res://scripts/duel_group_read.gd")
		_gread_script.call(&"begin", duel)
	return _gread_script


## Flanks stand beside the mark: the group's guides are drawn, and take the place of the mark's own word plate.
func _crowd() -> bool:
	return duel.group != null and not duel.others.is_empty()


## The parry window opened (duel_fx.gd window_open).
func window_flash() -> void:
	_win_flash = 1.0


func banner(text: String, color: Color, life := 0.8) -> void:
	_banners.append({"text": text, "color": color, "age": 0.0, "life": life})
	if _banners.size() > 2:
		_banners.pop_front()


func float_text(text: String, world_pos: Vector3, color: Color, big := false) -> void:
	var cam: Camera3D = duel.cam
	if cam.is_position_behind(world_pos):
		return
	_floaters.append({"text": text, "color": color, "pos": cam.unproject_position(world_pos), "age": 0.0, "big": big})


func slash_streak(v: Vector2, heavy := false) -> void:
	var c := size * Vector2(0.5, 0.42) + Vector2(randf_range(-40, 40), randf_range(-40, 40))
	if Look.cel():
		var at := duel.cam.unproject_position(duel.enemy.get_clash_point())
		var execution := duel.open_reason == "posture" or duel.e_state == Duel.EState.FINISHER
		var reach := v.normalized() * minf(size.x, size.y * 1.7) * (0.65 if execution else (0.36 if heavy else 0.19))
		_streaks.append({"a": at - reach, "b": at + reach, "age": 0.0, "color": BLOOD if execution else BONE,
			"w": 44.0 if execution else (27.0 if heavy else 16.0), "ink": true})
		return
	var d := v.normalized() * size.y * (0.6 if heavy else 0.42)
	_streaks.append({"a": c - d, "b": c + d, "age": 0.0,
		"color": Color(1.0, 0.8, 0.4) if heavy else Color.WHITE, "w": 18.0 if heavy else 10.0})


func enemy_streak(dir: int) -> void:
	var c := size * 0.5
	var d: Vector2 = [Vector2(1, 0.25), Vector2(-1, 0.25), Vector2(0.15, 1), Vector2(0.3, 0.3)][dir]
	d = d.normalized() * size.x * 0.45
	_streaks.append({"a": c - d, "b": c + d, "age": 0.0, "color": Color(1.0, 0.2, 0.15), "w": 22.0})


func shot_streak() -> void:
	_streaks.append({"a": size * Vector2(0.2, 0.75), "b": size * Vector2(0.5, 0.42), "age": 0.0, "color": Color(0.9, 0.95, 1.0), "w": 7.0})


func caption(text: String) -> void:
	if text != "":
		_caption = text
		_caption_age = 0.0


func hurt_flash() -> void:
	_hurt = 1.0


## A coloured flash round the screen edge: gold for a perfect parry, blue when the player's posture breaks.
func edge_flash(color: Color) -> void:
	_edge = 1.0
	_edge_col = color


## The foe's posture bar swells for a moment (perfect parry, posture broken).
func posture_pulse() -> void:
	_pulse = 1.0


func show_result(win: bool) -> void:
	_result_shown = true
	_result_win = win
	if duel.reward.has("trophy") or duel.reward.has("new_rank"):
		duel.sfx.play("bell", -11.0, 0.0, 1.12 if duel.reward.has("trophy") else 0.92)
	_result_age = 0.0


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_clock += real
	for t in _trail:
		t.t += real
	_trail = _trail.filter(func(t): return t.t < 0.25)
	for b in _banners:
		b.age += real
	_banners = _banners.filter(func(b): return b.age < b.life)
	for f in _floaters:
		f.age += real
	_floaters = _floaters.filter(func(f): return f.age < 0.8)
	for s in _streaks:
		s.age += real
	_streaks = _streaks.filter(func(s): return s.age < 0.18)
	_hurt = move_toward(_hurt, 0.0, real * 2.5)
	_edge = move_toward(_edge, 0.0, real * 2.8)
	_pulse = move_toward(_pulse, 0.0, real * 2.0)
	_win_flash = move_toward(_win_flash, 0.0, real * 4.0)
	if not _gest.is_empty():
		_tick_gestures()
	_caption_age += real
	if _result_shown:
		_result_age += real
	_e_hp_lag = move_toward(_e_hp_lag, duel.e_hp / duel.def.max_hp, real * 0.35)
	_p_hp_lag = move_toward(_p_hp_lag, duel.p_hp / duel.player_max_hp, real * 0.35)
	queue_redraw()


func _text(text: String, pos: Vector2, font_size: int, color: Color, centered := true, zoom := 1.0) -> void:
	if Look.lean() and Look.cel():
		var px := LookUi.atlas_size(font_size)
		zoom *= float(font_size) / px
		font_size = px
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var p := pos - Vector2(w * 0.5, 0) if centered else pos
	if zoom != 1.0:
		draw_set_transform(pos, 0.0, Vector2(zoom, zoom))
		p -= pos
	if Look.cinder():
		# Small text is in the plain face, as in the menus (docs/ART_BIBLE.md section 7): Cinzel's small capitals do not
		# read at 15 to 24 px, least of all on the half-size desktop discs. Figures too: Cinzel's 1 reads as a capital I.
		var f := _face(text, font_size)
		if f != _font:
			font_size = _body_size(font_size)
			w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			p = (pos if zoom == 1.0 else Vector2.ZERO) - (Vector2(w * 0.5, 0) if centered else Vector2.ZERO)
		draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6 if f == _font else 4, Look.ui_outline(Color(0, 0, 0, color.a * 0.8)))
		draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Look.ui_text(color))
	elif Look.on():
		draw_string_outline(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Look.ui_outline(Color(0, 0, 0, color.a * 0.8)))
		draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Look.ui_text(color))
	else:
		draw_string_outline(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, color.a * 0.8))
		draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	if zoom != 1.0:
		draw_set_transform(Vector2.ZERO)


## The loot's icons (Art), in a row after the centred loot line; nothing when no drop has one. Drops are held by
## their names (Run.on_win), so the material is found by its name.
func _drop_icons(drops: Array, line: String, at: Vector2, a: float) -> void:
	if drops.is_empty():
		return
	var f := _face(line, 26)
	var x := at.x + f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 26 if f == _font else _body_size(26)).x * 0.5 + 14.0
	for d in drops:
		for m in Craft.MATS:
			if Craft.MATS[m].name == d:
				if Art.draw_item(self, m, Rect2(x, at.y - 38.0, 52, 52), a):
					x += 58.0
				break


func _exit_tree() -> void:
	Art.release("icon_")
	Art.release("frame_")


## The face a text is drawn in: Cinzel, or in Cinderlight the plain face for body sizes and for figures.
func _face(text: String, font_size: int) -> Font:
	if not Look.cinder():
		return _font
	return LookUi.body(_font) if text.is_valid_int() else LookUi.font(_font, font_size)


## The plain face is drawn at four sizes only. Every size of a face is its own set of glyph textures, with a second set
## for its outline: the seven sizes the duel HUD asks for cost 1 to 2 MB at Full from the first duel on (the `budget`
## stops after a duel, docs/PERF_BUDGET.md "Build 22"). 13, 15 and 20 are sizes the land HUD has made already.
static func _body_size(font_size: int) -> int:
	if font_size <= 14:
		return 13
	if font_size <= 17:
		return 15
	return 20 if font_size <= 20 else 22


## A row's panel in Cinderlight at alpha `a` (LookUi.box when opaque).
func _row_box(r: Rect2, lit: bool, a: float) -> void:
	if a >= 0.999:
		LookUi.box(self, r, lit)
		return
	# fading in (the result's rows): the same block, by hand, at `a`
	var c := LookUi.SOOT_LIT if lit else LookUi.SOOT
	draw_rect(r, Color(c.r, c.g, c.b, 0.9 * a))
	draw_line(r.position, Vector2(r.end.x, r.position.y), Color(LookUi.IRON.r, LookUi.IRON.g, LookUi.IRON.b, 0.9 * a), 1.0)
	var rule := LookUi.ember() if lit else LookUi.rule()
	draw_line(Vector2(r.position.x, r.end.y - 1.0), Vector2(r.end.x, r.end.y - 1.0), Color(rule.r, rule.g, rule.b, (1.0 if lit else 0.7) * a), 2.0 if lit else 1.0)
	if lit:
		LookUi.coal(self, Vector2(r.end.x - 3.0, r.end.y - 1.0), 3.5, a)


func _bar(r: Rect2, frac: float, lag: float, fill: Color, trim := true) -> void:
	if Look.on():
		_look_bar(r, frac, lag, Look.ui_fill(fill), trim)
		return
	draw_rect(r.grow(3), Color(0, 0, 0, 0.65))
	draw_rect(r, Color(0.1, 0.1, 0.12, 0.9))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(lag, 0, 1), r.size.y)), Color(1, 1, 1, 0.55))
	var fr := Rect2(r.position, Vector2(r.size.x * clampf(frac, 0, 1), r.size.y))
	draw_rect(fr, fill)
	draw_rect(Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.4)), Color(1, 1, 1, 0.16))
	if trim:
		draw_rect(r.grow(3), Color(GOLD.r, GOLD.g, GOLD.b, 0.55), false, 1.5)


## The bars of an art-direction look (debug, --look=): Cinderlight's burning wick, the Ash Ledger's ruled tally, Hearth and Hoar's banked glow.
func _look_bar(r: Rect2, frac: float, lag: float, fill: Color, trim: bool) -> void:
	var f := clampf(frac, 0.0, 1.0)
	var fr := Rect2(r.position, Vector2(r.size.x * f, r.size.y))
	var lr := Rect2(r.position, Vector2(r.size.x * clampf(lag, 0.0, 1.0), r.size.y))
	var frame := Look.ui("frame", Color.WHITE)
	match Look.id():
		"a":
			# A wick: a thin dark line that burns down from the right; the live end is an ember.
			var mid := Rect2(r.position + Vector2(0, r.size.y * 0.25), Vector2(r.size.x, r.size.y * 0.5))
			draw_rect(mid.grow(2), Color(0, 0, 0, 0.7))
			draw_rect(mid, Look.ui("track", Color.WHITE))
			draw_rect(Rect2(mid.position, Vector2(lr.size.x, mid.size.y)), Color(1.0, 0.5, 0.15, 0.5))
			draw_rect(Rect2(mid.position, Vector2(fr.size.x, mid.size.y)), fill)
			if trim:
				draw_line(Vector2(r.position.x - 6, r.end.y + 4), Vector2(r.end.x + 6, r.end.y + 4), Color(frame.r, frame.g, frame.b, 0.9), 1.5)
			if f > 0.0 and f < 1.0:
				var tip := Vector2(fr.end.x, r.position.y + r.size.y * 0.5)
				draw_circle(tip, r.size.y * 0.55, Color(1.0, 0.45, 0.1, 0.35))
				_diamond(tip, r.size.y * 0.42, Color(1.0, 0.8, 0.45))
		"b":
			# A ruled line in the ledger: ink fill on paper, a tally stroke every tenth.
			draw_rect(r, Look.ui("panel", Color.WHITE))
			draw_rect(lr, Color(0.64, 0.15, 0.11, 0.35))
			draw_rect(fr, fill)
			draw_rect(r, frame, false, 2.0)
			if trim:
				for i in range(1, 10):
					var x := r.position.x + r.size.x * i / 10.0
					draw_line(Vector2(x - 2, r.end.y + 2), Vector2(x + 2, r.end.y + 9), frame, 1.5)
		"c":
			# Banked fire: a rounded bar with a soft halo; it dims as it empties.
			var rad := r.size.y * 0.5
			draw_rect(r.grow(5), Color(fill.r, fill.g, fill.b, 0.08 + 0.1 * f))
			draw_circle(Vector2(r.position.x, r.position.y + rad), rad, Look.ui("track", Color.WHITE))
			draw_circle(Vector2(r.end.x, r.position.y + rad), rad, Look.ui("track", Color.WHITE))
			draw_rect(r, Look.ui("track", Color.WHITE))
			draw_rect(lr, Color(1, 1, 1, 0.4))
			draw_rect(fr, fill)
			draw_circle(Vector2(r.position.x, r.position.y + rad), rad, fill)
			if f > 0.0:
				draw_circle(Vector2(fr.end.x, r.position.y + rad), rad, fill.lightened(0.35))


func _diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


func _disc(r: Rect2, active: bool, tint: Color) -> Vector2:
	var c := r.get_center()
	var rad := minf(r.size.x, r.size.y) * 0.5
	if Look.on():
		var panel := Look.ui("panel", Color.WHITE)
		var frame := Look.ui("frame", Color.WHITE)
		draw_circle(c, rad, Color(panel.r, panel.g, panel.b, 0.75 if Look.id() == "b" else 0.45))
		if active:
			draw_circle(c, rad, Color(tint.r, tint.g, tint.b, 0.3))
		draw_arc(c, rad, 0, TAU, 48, frame, 2.0 if Look.id() == "a" else 3.0, true)
		if Look.id() == "a":
			draw_arc(c, rad - 6.0, 0, TAU, 48, Color(frame.r, frame.g, frame.b, 0.4), 1.0, true)
		return c
	draw_circle(c, rad, Color(0, 0, 0, 0.28))
	draw_circle(c, rad, Color(tint.r, tint.g, tint.b, 0.42 if active else 0.14))
	draw_arc(c, rad, 0, TAU, 48, Color(tint.r, tint.g, tint.b, 0.95 if active else 0.55), 3.0, true)
	return c


func _chevrons(c: Vector2, dir: float, col: Color) -> void:
	for i in 2:
		var x := c.x + dir * (i * 22.0 - 16.0)
		draw_polyline(PackedVector2Array([Vector2(x - dir * 14, c.y - 24), Vector2(x + dir * 10, c.y), Vector2(x - dir * 14, c.y + 24)]), col, 6.0, true)


func _arrow(c: Vector2, d: Vector2, col: Color, length := 64.0, width := 8.0) -> void:
	var tip := c + d * length * 0.5
	var tail := c - d * length * 0.5
	var n := Vector2(-d.y, d.x)
	draw_line(tail, tip, col, width, true)
	draw_colored_polygon(PackedVector2Array([tip + d * 18.0, tip + n * 18.0, tip - n * 18.0]), col)


func _draw() -> void:
	var s := size
	draw_texture_rect(_vignette, Rect2(Vector2.ZERO, s), false)
	if _hurt > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0.05, 0.05, _hurt * 0.35))
	if _edge > 0.0:
		draw_texture_rect(_edge_tex, Rect2(Vector2.ZERO, s), false, Color(_edge_col.r, _edge_col.g, _edge_col.b, _edge))
	if duel.panel != null and duel.panel.on and not duel.panel.calm and not _result_shown:
		_read().panel(self, duel, s)
		_draw_banners(s)
		return
	var bars: float = duel.cinematic * s.y * 0.1
	if bars > 0.5:
		draw_rect(Rect2(0, 0, s.x, bars), Color.BLACK)
		draw_rect(Rect2(0, s.y - bars, s.x, bars), Color.BLACK)

	var ui: float = 1.0 - clampf(duel.cinematic * 2.0, 0.0, 1.0)
	var crowd := _crowd()
	# Not under the pause page: its title and help line share the rows of the name panel and the attack's name.
	if ui > 0.01 and not _result_shown and not duel.paused:
		_draw_meters(s)
		if crowd:
			_gread().draw(self, duel, s, _clock)
		_draw_telegraph(s)
		if not duel.grade.is_empty() and (duel.grade.has("pin") or Time.get_ticks_msec() - int(duel.grade.ms) < 1300):
			_read().grade(self, duel, s)
		_draw_tutorial(s)

	for st in _streaks:
		var a: float = 1.0 - st.age / 0.18
		var col: Color = st.color
		col.a = a
		var w := float(st.w) * a + 2.0
		if st.has("ink"):
			var tail: Vector2 = st.a
			var tip: Vector2 = st.b
			# An automated or cancelled cut may have no direction.
			if tail.distance_squared_to(tip) < 1.0:
				continue
			var c := tail.lerp(tip, 0.55)
			var n := (tip - tail).normalized().orthogonal() * w
			draw_colored_polygon(PackedVector2Array([tail, c + n, tip, c - n * 0.55]), Color(SOOT, a))
			draw_colored_polygon(PackedVector2Array([tail, c + n * 0.55, tip, c - n * 0.25]), col)
			draw_line(tail.lerp(tip, 0.37), tip, Color(BONE, a), 3.0, true)
		else:
			draw_line(st.a, st.b, col, w, true)
	if _trail.size() >= 2:
		for i in range(1, _trail.size()):
			var a2: float = 1.0 - _trail[i].t / 0.25
			draw_line(_trail[i - 1].p, _trail[i].p, Color(1.0, 0.92, 0.7, a2 * 0.9), 10.0 * a2 + 1.0, true)

	for f in _floaters:
		var k: float = f.age / 0.8
		var fc: Color = f.color
		fc.a = 1.0 - k * k
		_text(f.text, f.pos + Vector2(0, -70.0 * k), 54 if f.big else 34, fc)

	if ui > 0.01 and duel.slipper() != null and not _result_shown and not duel.paused:
		duel.slipper().draw_slip(self, duel)
	_draw_banners(s)
	if duel.e_state == Duel.EState.INTRO and duel.reward.get("short_intro", false) and not duel.paused:
		# On a wide screen the card sits at the left under the hero's panel, clear of the foe in the middle (it lay
		# on the foe's chest through the opening); a tall screen has no room beside the foe and keeps the middle.
		var width := minf(590.0, s.x * 0.7)
		var rect := Rect2((s.x - width) * 0.5, s.y * 0.39, width, 80)
		if s.x > s.y * 1.3:
			width = minf(430.0, s.x * 0.34)
			rect = Rect2(26, 150, width, 80)
		load("res://scripts/duel_marks.gd").draw_card(self, duel.reward.brief, rect, minf(1.0, duel.e_timer * 4))
	_draw_prompts(s, ui)


func _draw_banners(s: Vector2) -> void:
	var by := maxf(s.y * 0.3, 242.0) if _crowd() else s.y * 0.3  # clear of the beat strip
	for b in _banners:
		var k2: float = b.age / b.life
		var bc: Color = b.color
		bc.a = clampf((1.0 - k2) * 3.0, 0.0, 1.0)
		if Look.cel() and b.text in ["EXECUTION", "POSTURE BROKEN", "GUARD BROKEN", "PERFECT PARRY"]:
			var red: bool = b.text != "PERFECT PARRY"
			var at := Vector2(s.x * 0.5, by)
			_plate(Rect2(at - Vector2(212, 43), Vector2(424, 58)), Color(BLOOD if red else STEEL, bc.a), bc.a)
			_text(b.text, at, 52, Color(BONE, bc.a))
		else:
			_text(b.text, Vector2(s.x * 0.5, by), 52, bc, true, 0.96 + 0.35 * (1.0 - minf(b.age * 8.0, 1.0)))
		by += 62.0


func _draw_prompts(s: Vector2, ui: float) -> void:
	var exec_ready: bool = (duel.e_state == Duel.EState.OPEN and duel.open_reason == "posture" and duel.result == "") \
		or (not duel.pvp.is_empty() and Time.get_ticks_msec() < duel.pvp_exec_until and duel.result == "")
	if exec_ready:
		var xp := 0.65 + 0.35 * sin(_clock * 14.0)
		if Look.cel():
			var at := Vector2(s.x * 0.5, s.y * 0.56)
			var action := "PRESS ANY ARROW KEY" if _desk() and _by_keys else "DRAG ANY DIRECTION" if _desk() else "SWIPE ANY DIRECTION"
			_plate(Rect2(at - Vector2(172, 60), Vector2(344, 96)), BLOOD)
			_text("EXECUTE", at, 60, BONE)
			_text(action, at + Vector2(0, 25), 22, BONE)
			if duel.open_reason == "posture":
				strike_window(Rect2(s.x * 0.5 - 132, 148, 264, 43))
		else:
			_text("SWIPE TO EXECUTE", Vector2(s.x * 0.5, s.y * 0.52), 60, Color(1.0, 0.72, 0.3, xp))
	elif duel.e_state == Duel.EState.FINISHER:
		var pulse := 0.6 + 0.4 * sin(_clock * 12.0)
		_text("PRESS AN ARROW KEY TO FINISH" if _desk() and _by_keys else "DRAG TO FINISH" if _desk() else "SWIPE TO FINISH", Vector2(s.x * 0.5, s.y * 0.52), 60, Color(1, 0.9, 0.6, pulse))
		if duel.can_spare:
			_text("OR HOLD BLOCK TO STAY YOUR HAND" if _buttons() or _desk() else "OR PRESS AND HOLD TO STAY YOUR HAND", Vector2(s.x * 0.5, s.y * 0.62), 28, Color(0.7, 0.85, 1.0, 0.9))
		if duel.def.display_name in ["The Hollow Regent", "The Usurper King"]:
			_text("OR PRESS Y (SURGE) TO TAKE THE THRONE" if Look.pad() else "OR PRESS F (SURGE) TO TAKE THE THRONE" if _desk() else "OR TAP SURGE TO TAKE THE THRONE", Vector2(s.x * 0.5, s.y * 0.7), 26, Color(1.0, 0.6, 0.25, 0.9))
		if duel.can_flood():
			_text("OR PRESS LT (FLASK) TO OPEN THE SLUICE" if Look.pad() else "OR PRESS Q (FLASK) TO OPEN THE SLUICE" if _desk() else "OR TAP THE FLASK TO OPEN THE SLUICE", Vector2(s.x * 0.5, s.y * 0.77), 26, Color(0.55, 0.78, 1.0, 0.9))
	elif _crowd():
		pass  # duel_group_read.gd says STRIKE at the mark: the strip is where the plate would be
	elif duel.e_state == Duel.EState.OPEN and duel.result == "" and duel.tutorial_hint == "" and duel.lock < 0.0:
		if Look.cel() and Run.data.assist and duel.pvp.is_empty() and not duel.tutorial and duel.open_reason == "winded":
			var left := clampf(duel.e_left() / float(duel.reward.get("open_span", 1.0)), 0, 1)
			var r := Rect2(s.x * 0.5 - 132, 148, 264, 43)
			var closing := left <= 0.3
			var cue := Color("#ff986d") if closing else GOLD
			_plate(r, cue)
			_text("STRIKE NOW" if closing else "OPEN   /   STRIKE", r.get_center() + Vector2(0, 8), 22, cue)
			var track := r.position + Vector2(12, 37)
			draw_rect(Rect2(track, Vector2(240, 4)), Color(GOLD, 0.24))
			draw_rect(Rect2(track, Vector2(240 * left, 4)), cue)
			draw_rect(Rect2(track + Vector2(72, -2), Vector2(2, 8)), Color.WHITE)
		else:
			_text("STRIKE!", Vector2(s.x * 0.5, s.y * 0.22), 30, Color(1, 0.95, 0.75, 0.85))

	if _caption != "" and _caption_age < 4.5 and not _result_shown and not duel.paused:
		var ca := clampf(minf(_caption_age * 3.0, (4.5 - _caption_age) * 2.0), 0.0, 1.0)
		var cw := _face(_caption, 22).get_string_size("\"" + _caption + "\"", HORIZONTAL_ALIGNMENT_LEFT, -1, _body_size(22) if Look.cinder() else 22).x + 48.0
		var cy := s.y * (0.86 if duel.e_state == Duel.EState.DEAD else 0.66)  # its last words lie under a foe who has sunk down, not on its face
		draw_rect(Rect2(s.x * 0.5 - cw * 0.5, cy - 30, cw, 44), Color(0, 0, 0, 0.55 * ca))
		_text("\"" + _caption + "\"", Vector2(s.x * 0.5, cy), 22, Color(1, 0.95, 0.85, ca))
	if _result_shown:
		_draw_result(s)
	elif ui > 0.01 or (duel.e_state == Duel.EState.FINISHER and duel.def.kind == "guardian"):
		if duel.paused:
			_draw_pause(s)
		else:
			_draw_buttons()


## The lowest HUD row the foe's name panel covers: the plate and the line under it, and in the cel look the attack's
## name under those at every wind-up (_draw_attack_read). The duel camera keeps the foe's head below it (duel_fit.gd).
static func panel_bottom() -> float:
	return 194.0 if Look.cel() else 124.0


## The beat strip of a group fight (duel_group_read.gd): in the cel look it has the row of the attack's name, else the
## one under the panel. Its foot is what the camera keeps the group's heads below (duel_fit.gd `limit`).
static func strip_rect(s: Vector2) -> Rect2:
	var w := minf(s.x * 0.46, 600.0)
	return Rect2((s.x - w) * 0.5, 146.0 if Look.cel() else 126.0, w, 48.0)


## The stacks the weapon's procs hold (duel_procs.gd), small under the hero's bars: a pip each and the proc's name.
func _draw_stacks() -> void:
	var y := 160.0
	for row: Array in duel.procs.stacks():
		for i in int(row[2]):
			_diamond(Vector2(51 + i * 15.0, y - 5.0), 5.0, row[3] if i < int(row[1]) else Color(BONE, 0.25))
		_text(row[0], Vector2(51 + int(row[2]) * 15.0, y), 16, row[3], false)
		y += 22.0


func _draw_meters(s: Vector2) -> void:
	if duel.procs != null:
		_draw_stacks()
	if Look.cel():
		_draw_cel_meters(s)
		return
	draw_set_transform(Vector2(0, 12))
	var ew := minf(s.x * 0.46, 600.0)
	var ex := (s.x - ew) * 0.5
	_text(duel.def.display_name, Vector2(s.x * 0.5, 42), 26, Color(1.0, 0.86, 0.7))
	# What hurts it and what does not, under the bars: the element shows in its own colour when the blade carries it.
	var wr := duel.def
	if wr.weak != "":
		_text("WEAK: %s" % String(wr.weak).to_upper(), Vector2(ex, 108), 14, Items.ELEMENT_COLORS.get(wr.weak, Color.WHITE) if duel.element == wr.weak else Color(1, 1, 1, 0.6), false)
	if wr.resist != "":
		var rt := "RESISTS: %s" % String(wr.resist).to_upper()
		_text(rt, Vector2(ex + ew - _font.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, 108), 14, Items.ELEMENT_COLORS.get(wr.resist, Color.WHITE) if duel.element == wr.resist else Color(1, 1, 1, 0.6), false)
	_bar(Rect2(ex, 54, ew, 18), duel.e_hp / duel.def.max_hp, _e_hp_lag,
		Color(0.98, 0.35, 0.12) if duel.enraged else Color(0.82, 0.16, 0.16))
	var pr := Rect2(ex + ew * 0.15, 79, ew * 0.7, 8)
	var pfrac: float = duel.e_posture / duel.def.break_max
	var full: bool = pfrac >= 0.999
	if _pulse > 0.0 or full:
		var sw: float = _pulse * 5.0 + (3.0 + 2.0 * sin(_clock * 14.0) if full else 0.0)
		draw_rect(pr.grow(3.0 + sw), Color(1.0, 0.85, 0.3, 0.25 + 0.3 * maxf(_pulse, 1.0 if full else 0.0)))
	_bar(pr, pfrac, 0.0, Color(1.0, 0.95, 0.6) if full else Color(1.0, 0.8, 0.25), false)
	draw_rect(pr.grow(1.0), Color(1.0, 0.8, 0.25, 0.3), false, 1.0)
	_diamond(Vector2(pr.position.x - 14.0, pr.position.y + 4.0), 6.0 + 3.0 * _pulse, Color(1.0, 0.8, 0.25))
	_diamond(Vector2(ex - 16, 63), 9.0, GOLD)
	_diamond(Vector2(ex + ew + 16, 63), 9.0, GOLD)

	draw_set_transform(Vector2(30, 12))
	_text("LV %d" % Run.combat_level(), Vector2(28, 40), 20, GOLD, false)
	_bar(Rect2(92, 24, 250, 16), duel.p_hp / duel.player_max_hp, _p_hp_lag, Color(0.3, 0.8, 0.4))
	var ppost: float = 1.0 - duel.shield / maxf(duel.shield_max, 1.0)
	_bar(Rect2(92, 48, 170, 7), ppost, 0.0, Color(0.45, 0.65, 1.0).lerp(Color(1.0, 0.55, 0.35), clampf((ppost - 0.7) / 0.3, 0.0, 1.0)), false)
	draw_rect(Rect2(92, 48, 170, 7).grow(1.0), Color(0.45, 0.65, 1.0, 0.35), false, 1.0)
	_diamond(Vector2(78, 52), 6.0, Color(0.45, 0.65, 1.0))
	for i in (Run.FLOORS if Run.data.in_tower else 0):
		var here: bool = i + 1 == int(Run.data.floor)
		var done: bool = i + 1 < int(Run.data.floor)
		_diamond(Vector2(100 + i * 24.0, 76), 9.0 if here else 6.0,
			GOLD if here else (Color(0.6, 0.55, 0.45) if done else Color(1, 1, 1, 0.22)))

	draw_set_transform(Vector2.ZERO)
	if duel.hit_combo >= 2:
		_text("%d HITS" % duel.hit_combo, Vector2(s.x - 190, 172.0 if _crowd() else s.y * 0.3), 38, Color(1.0, 0.9, 0.5))


## A fixed notch marks the last 30 percent. No effect on the attack timer.
func strike_window(r: Rect2, at_mark := false) -> void:
	var span := maxf(float(duel.reward.get("open_span", 1.0)), 0.01)
	var left := clampf(duel.e_left() / span, 0.0, 1.0)
	var closing := left <= 0.30
	var cue := Color("#ff986d") if closing else GOLD
	if not at_mark:
		_plate(r, cue)
	var label := "STRIKE NOW" if closing else ("STRIKE" if at_mark else "OPEN   /   STRIKE")
	_text(label, r.get_center() + Vector2(0, 6), 19 if at_mark else 22, cue)
	var track := r.position + Vector2(12, r.size.y - 6)
	var width := r.size.x - 24.0
	draw_rect(Rect2(track, Vector2(width, 4)), Color(GOLD, 0.24))
	draw_rect(Rect2(track, Vector2(width * left, 4)), cue)
	draw_rect(Rect2(track + Vector2(width * 0.3, -2), Vector2(2, 8)), Color.WHITE)


func _plate(r: Rect2, accent: Color, alpha := 1.0) -> void:
	var p := r.position
	var e := r.end
	if Look.lean():
		# Solid quads batch with the meters on phone GPUs.
		draw_rect(r, Color(SOOT, SOOT.a * alpha))
		draw_rect(Rect2(p, Vector2(r.size.x, 3)), accent)
		return
	draw_colored_polygon(PackedVector2Array([p + Vector2(12, 0), Vector2(e.x, p.y), e - Vector2(12, 0), Vector2(p.x, e.y)]), Color(SOOT, SOOT.a * alpha))
	draw_line(p + Vector2(12, 0), Vector2(e.x, p.y), accent, 2.0, true)
	draw_line(p + Vector2(0, r.size.y), e - Vector2(12, 0), accent, 3.0, true)


func _ink_meter(r: Rect2, fraction: float, fill: Color, lag := 0.0) -> void:
	draw_rect(r.grow(2), SOOT)
	draw_rect(r, Color(0.24, 0.19, 0.19))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(lag, 0.0, 1.0), r.size.y)), Color(0.83, 0.49, 0.38))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(fraction, 0.0, 1.0), r.size.y)), fill)


func _draw_cel_meters(s: Vector2) -> void:
	var foe := duel.def
	var w := minf(s.x * 0.42, 570.0)
	var x := (s.x - w) * 0.5
	_plate(Rect2(x - 16, 23, w + 32, 92), BLOOD)
	_text(foe.display_name, Vector2(s.x * 0.5, 53), 26, BONE)
	_ink_meter(Rect2(x, 62, w, 13), duel.e_hp / foe.max_hp, Color(0.99, 0.43, 0.24) if duel.enraged else Color(0.81, 0.43, 0.28), _e_hp_lag)
	var pressure: float = duel.e_posture / foe.break_max
	var r := Rect2(x + 104, 87, w - 116, 12)
	var posture_col := BLOOD.lerp(BONE, 0.35 * _pulse if pressure < 0.999 else 0.55)
	_text("POSTURE", Vector2(x + 19, 99), 17, BONE, false)
	_ink_meter(r, pressure, posture_col)
	for i in range(1, 4):
		draw_line(r.position + Vector2(r.size.x * i * 0.25 + 3, 0), r.position + Vector2(r.size.x * i * 0.25 - 3, r.size.y), SOOT, 3.0, true)
	_diamond(Vector2(r.end.x, r.get_center().y), 8.0 + _pulse * 3.0, posture_col)
	if foe.weak != "":
		_text("WEAK TO " + String(foe.weak).to_upper(), Vector2(x, 135), 14, Items.ELEMENT_COLORS.get(foe.weak, BONE), false)
	if foe.resist != "":
		_text("RESISTS " + String(foe.resist).to_upper(), Vector2(x + w - 68, 135), 14, Items.ELEMENT_COLORS.get(foe.resist, BONE))
	_plate(Rect2(27, 23, 274, 92), STEEL)
	_text("LV %d" % Run.combat_level(), Vector2(47, 52), 20, BONE, false)
	_ink_meter(Rect2(45, 62, 237, 13), duel.p_hp / duel.player_max_hp, BONE, _p_hp_lag)
	var strain := 1.0 - duel.shield / maxf(duel.shield_max, 1.0)
	_text("GUARD", Vector2(45, 99), 17, STEEL, false)
	_ink_meter(Rect2(122, 87, 160, 12), strain, STEEL.lerp(BLOOD, clampf((strain - 0.6) * 2.5, 0, 1)))
	for i in (Run.FLOORS if Run.data.in_tower else 0):
		var floor_now := int(Run.data.floor) - 1
		_diamond(Vector2(51 + i * 24.0, 132), 9.0 if i == floor_now else 6.0,
			BLOOD if i == floor_now else Color(BONE, 0.7 if i < floor_now else 0.25))
	if duel.hit_combo >= 2:
		_text("%d HITS" % duel.hit_combo, Vector2(s.x - 150, 172.0 if _crowd() else s.y * 0.30), 38, BONE)


## Mouse and keyboard (a look, no touch screen): the thumb discs are drawn at half size in a cluster at the foot of the
## screen, each with its key, clear of the fighters. Their click areas move with them (`_hit_rects`).
const DESK_K := 0.5
const DESK_KEYS := {"dodge_l": "A", "dodge_r": "D", "block": "SPACE", "flask": "Q", "super": "F", "ranged": "R", "spell": "C"}
const PAD_KEYS := {"dodge_l": "LB", "dodge_r": "RB", "block": "A", "flask": "LT", "super": "Y", "ranged": "B", "spell": "RT"}


func _desk() -> bool:
	return Look.cinder() and not Look.touch()


func _desk_end(r: Dictionary) -> void:
	draw_set_transform(Vector2.ZERO)
	var body := LookUi.body(_font)
	for key in DESK_KEYS:
		if (key == "spell" and duel.spell_id == "") or (key == "ranged" and duel.ranged_id == "") or (key in ["super", "flask", "spell", "ranged"] and not duel.pvp.is_empty()):
			continue
		var rr: Rect2 = r[key]
		var c := _desk_origin() + Vector2(rr.get_center().x, rr.end.y) * DESK_K + Vector2(0, 4)
		var t: String = PAD_KEYS[key] if Look.pad() else DESK_KEYS[key]
		var w := body.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		# The upper discs stand over the dodge charges: their key goes beside them (outward, under the count), not below.
		if key in ["flask", "spell"]:
			c = _desk_origin() + Vector2(rr.position.x, rr.get_center().y) * DESK_K + Vector2(-w * 0.5 - 8, -8)
		elif key in ["super", "ranged"]:
			c = _desk_origin() + Vector2(rr.end.x, rr.get_center().y) * DESK_K + Vector2(w * 0.5 + 8, -8)
		draw_string_outline(body, c + Vector2(-w * 0.5, 12), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
		draw_string(body, c + Vector2(-w * 0.5, 12), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.ui("text", Color(1, 1, 1, 0.85)))


func _draw_buttons() -> void:
	var r := _rects()
	var desk := _desk()
	if desk:
		draw_set_transform(_desk_origin(), 0.0, Vector2(DESK_K, DESK_K))
	var can_dodge: bool = duel.dodge_charges >= 1.0
	var dcol := Color(0.7, 0.85, 1.0) if can_dodge else Color(0.5, 0.5, 0.55)
	var gest := not _buttons()
	# Gestures: no discs, only faint marks where they were (the charges, and the block state).
	var cl: Vector2 = r.dodge_l.get_center() if gest else _disc(r.dodge_l, duel.p_state == Duel.PState.DODGE and duel.dodge_dir < 0, dcol)
	_chevrons(cl, -1.0, Color(1, 1, 1, (0.4 if gest else 0.85) if can_dodge else 0.2))
	var cr: Vector2 = r.dodge_r.get_center() if gest else _disc(r.dodge_r, duel.p_state == Duel.PState.DODGE and duel.dodge_dir > 0, dcol)
	_chevrons(cr, 1.0, Color(1, 1, 1, (0.4 if gest else 0.85) if can_dodge else 0.2))
	for side in [cl, cr]:
		for i in duel.dodge_max:
			var filled: bool = duel.dodge_charges >= i + 1
			var at: Vector2 = side + Vector2((i - (duel.dodge_max - 1) * 0.5) * 25.0, -BTN * 0.5 - 16.0)
			if Look.cel():
				if Look.lean():
					# The full and empty pips need just one silhouette each.
					_diamond(at, 10.0, BLOOD if filled else Color(0.35, 0.28, 0.25, 0.92))
					var part := clampf(duel.dodge_charges - i, 0.0, 1.0)
					if not filled and part >= 0.125:
						_diamond(at, 9.0 * part, BONE)
					continue
				_diamond(at, 11.0, SOOT)
				_diamond(at, 8.0, Color(BONE, 0.4))
				var refill: float = clampf(duel.dodge_charges - i, 0.0, 1.0)
				_diamond(at, 7.0, SOOT)
				# Subpixel diamonds can round to coincident vertices just after a dodge.
				if refill >= 0.125:
					_diamond(at, 8.0 * refill, BLOOD)
			else:
				_diamond(at, 7.0, Color(0.6, 0.9, 1.0) if filled else Color(1, 1, 1, 0.2))

	var has_shield: bool = duel.shield > 0.0
	var cb: Vector2 = r.block.get_center() if gest else _disc(r.block, duel.blocking, Color(0.5, 0.7, 1.0) if has_shield else Color(0.6, 0.35, 0.3))
	var sc := Color(1, 1, 1, 0.85 if has_shield else 0.35)
	if gest:
		sc = Color(0.6, 0.8, 1.0, 0.9) if duel.blocking else Color(1, 1, 1, 0.3 if has_shield else 0.12)
	draw_polyline(PackedVector2Array([cb + Vector2(-22, -24), cb + Vector2(22, -24), cb + Vector2(22, 4),
		cb + Vector2(0, 28), cb + Vector2(-22, 4), cb + Vector2(-22, -24)]), sc, 5.0, true)

	if not duel.pvp.is_empty():
		if desk:
			_desk_end(r)
		var mine: bool = duel.pvp_turn == "attack"
		var hint := "YOUR ATTACK: SWIPE LEFT, RIGHT, DOWN OR UP" if mine else "DEFEND: PARRY, DODGE OR BLOCK"
		_text(hint, Vector2(size.x * 0.5, 130), 22, Color(1.0, 0.85, 0.5) if mine else Color(0.65, 0.85, 1.0))
		for i in 3:
			_diamond(Vector2(size.x * 0.5 + (i - 1) * 30.0, 158), 9.0, Color(1.0, 0.8, 0.3) if mine and i < duel.pvp_left else Color(1, 1, 1, 0.2))
		var pc2: Vector2 = r.pause.get_center()
		draw_rect(Rect2(pc2 + Vector2(-13, -15), Vector2(8, 30)), Color(1, 1, 1, 0.6))
		draw_rect(Rect2(pc2 + Vector2(5, -15), Vector2(8, 30)), Color(1, 1, 1, 0.6))
		if desk:
			_text("P", pc2 + Vector2(0, 40), 13, Color(1, 1, 1, 0.7))
		return
	var full: bool = duel.super_meter >= 100.0
	var glow := 0.5 + 0.5 * sin(_clock * 8.0) if full else 0.0
	var cs: Vector2 = r.super.get_center()
	var srad: float = r.super.size.x * 0.5
	draw_circle(cs, srad, Color(0, 0, 0, 0.3))
	draw_circle(cs, srad, Color(1.0, 0.55, 0.15, 0.25 + 0.3 * glow if full else 0.1))
	draw_arc(cs, srad, -PI * 0.5, -PI * 0.5 + TAU * duel.super_meter / 100.0, 48, Color(1.0, 0.6, 0.2), 7.0, true)
	_text("SURGE", cs + Vector2(0, 8), 20, Color(1, 1, 1, 1.0 if full else 0.45))

	var flasks := int(Run.data.potions)
	if duel.group != null:
		flasks = mini(flasks, maxi(int(duel.group.num("flasks")) - duel._group_flasks, 0))
	if duel.dry:
		flasks = 0
	var cf := _disc(r.flask, false, Color(0.4, 1.0, 0.55) if flasks > 0 else Color(0.5, 0.5, 0.5))
	draw_polyline(PackedVector2Array([cf + Vector2(-8, -24), cf + Vector2(8, -24), cf + Vector2(8, -10), cf + Vector2(20, 14),
		cf + Vector2(12, 24), cf + Vector2(-12, 24), cf + Vector2(-20, 14), cf + Vector2(-8, -10), cf + Vector2(-8, -24)]),
		Color(1, 1, 1, 0.85 if flasks > 0 else 0.3), 4.0, true)
	_text(str(flasks), cf + Vector2(34, -22), 22, Color(1, 1, 1, 0.9))
	if duel.spell_id != "":
		var ready: bool = duel.mana >= 100.0
		var scol: Color = {"ember_bolt": Items.ELEMENT_COLORS.ember, "frost_bind": Items.ELEMENT_COLORS.frost}.get(duel.spell_id, Color(0.6, 0.75, 1.0))
		var csp: Vector2 = r.spell.get_center()
		var rad: float = r.spell.size.x * 0.5
		draw_circle(csp, rad, Color(0, 0, 0, 0.3))
		draw_circle(csp, rad, Color(scol.r, scol.g, scol.b, 0.3 + 0.2 * sin(_clock * 8.0) if ready else 0.1))
		draw_arc(csp, rad, -PI * 0.5, -PI * 0.5 + TAU * duel.mana / 100.0, 48, scol, 6.0, true)
		_text("SPELL", csp + Vector2(0, 8), 20, Color(1, 1, 1, 1.0 if ready else 0.45))
	if duel.ranged_id != "":
		var has: bool = duel.shots > 0
		var crg := _disc(r.ranged, false, Color(0.9, 0.95, 1.0) if has else Color(0.5, 0.5, 0.5))
		_arrow(crg + Vector2(-4, 4), Vector2(0.7, -0.7), Color(1, 1, 1, 0.85 if has else 0.3), 44.0, 5.0)
		_text(str(duel.shots), crg + Vector2(36, -22), 22, Color(1, 1, 1, 0.9))

	if desk:
		_desk_end(r)
	for i in duel.others.size():
		_gread().disc(self, duel, i, _clock)
	if duel.warded:
		_text("WARDED", Vector2(size.x * 0.5, size.y - 190), 20, Color(0.6, 0.75, 1.0, 0.9))
	var pc: Vector2 = r.pause.get_center()
	draw_rect(Rect2(pc + Vector2(-13, -15), Vector2(8, 30)), Color(1, 1, 1, 0.6))
	draw_rect(Rect2(pc + Vector2(5, -15), Vector2(8, 30)), Color(1, 1, 1, 0.6))
	if desk:
		_text("P", pc + Vector2(0, 40), 13, Color(1, 1, 1, 0.7))


func _draw_telegraph(s: Vector2) -> void:
	if not Run.data.assist and not duel.tutorial:
		return
	if duel.law_stops("tell"): return
	if duel.e_state == Duel.EState.WINDUP or duel.riposte != "" or duel.lock >= 0.0:
		if Look.cel() and duel.e_state == Duel.EState.WINDUP and duel.tutorial_hint == "block":
			var at: Vector2 = _read().anchor(duel, s)
			var col := STEEL if duel.blocking else Color(STEEL, 0.65)
			var shield := PackedVector2Array([at + Vector2(-33, -35), at + Vector2(33, -35), at + Vector2(33, 6), at + Vector2(0, 38), at + Vector2(-33, 6), at + Vector2(-33, -35)])
			draw_polyline(shield, SOOT, 12.0, true)
			draw_polyline(shield, col, 5.0, true)
		elif not _crowd() or not _gread().veiled(duel):
			_read().tell(self, duel, s, _clock, _win_flash)
			if _crowd():
				_gread().over_tell(self, duel, s)
		_read().riposte(self, duel, s, _clock)
		_read().lock_bar(self, duel, s, _clock)
		if Look.cel() and duel.pvp.is_empty() and duel.e_state == Duel.EState.WINDUP and not _crowd():
			_draw_attack_read(s)
	# Once per save, seven seconds of a fight (not in `flags`, which are quest state): after the scripted tutorial, not
	# over its boxes. The keys are those of _input; a mouse drag is a swipe (emulate_touch_from_mouse).
	if duel.tutorial or Run.data.get("gesture_hint", false):
		return
	var since: float = duel.stats.time - duel.gesture_from
	if duel.started and since < 7.0 and not _buttons():
		# Keep the first-fight lesson below the blades and above the input icons.
		var tip := "Right stick  CUT     LB / RB  DODGE     Hold A  BLOCK" if Look.pad() else "Arrows or drag  CUT     A / D  DODGE     Hold Space  BLOCK" if _desk() else "Swipe  CUT     Tap either side  DODGE     Hold still  BLOCK"
		var width := minf(610.0, s.x * 0.58)
		# On a desktop it lies in the gap between the dodge charges and the marks under them, elsewhere clear over the shield.
		var tall := 25.0 if _desk() else 34.0
		var mid: float = _desk_origin().y + (_rects().dodge_l.get_center().y - 56.0) * DESK_K if _desk() else _rects().block.get_center().y - 52.0
		var box := Rect2((s.x - width) * 0.5, mid - tall * 0.5, width, tall)
		draw_rect(box, Color(0.055, 0.039, 0.055, 0.90))
		var text_width := _face(tip, 18).get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_text(tip, box.get_center() + Vector2(0, 6), 18, Color("#f6ecd9"), true, minf(1.0, (width - 26) / maxf(text_width, 1.0)))
	elif since >= 7.0:
		Run.data["gesture_hint"] = true


func _draw_attack_read(s: Vector2) -> void:
	var a := duel.cur_attack
	var need := duel.parry_need()
	var now: bool = duel.e_timer <= duel.window()
	var act: String = ["PARRY LEFT", "PARRY RIGHT", "PARRY UP", "DODGE"][a.dir] if duel.shot() == "" else "DEFLECT UP"
	var accent := BONE if now else Color(BONE, 0.62)
	if a.heavy and need != "":
		act += "  ·  NO BLOCK"
	elif duel.law_stops("slip"):
		act += "  ·  NO DODGE"
	if need == "":
		act = "DODGE NOW" if duel.e_timer <= Tick.q(Duel.DODGE_IFRAME) else ("SLAM INCOMING" if a.slam else "THRUST INCOMING")
		accent = BLOOD
	elif duel.tutorial_hint == "block":
		act = "GUARD UP" if duel.blocking else "BLOCK THIS CUT"
		accent = STEEL
	elif duel._feint_hold > 0.0:
		act = "FEINT  ·  WAIT"
		accent = BLOOD
	# Count only blows in the active chain. Future directions and feints stay hidden.
	var count := duel.combo.size()
	var multi := count > 1 and not duel.tutorial
	var width := 422.0 if multi else 330.0
	var r := Rect2((s.x - width) * 0.5, 148, width, 43)
	_plate(r, accent)
	_text(act, r.get_center() + Vector2(-46 if multi else 0, 8), 22, BONE)
	if multi:
		var x := r.end.x - 94
		draw_line(Vector2(x, 156), Vector2(x - 6, 183), accent, 2)
		_text("%d / %d" % [duel.combo_i + 1, count], Vector2(x + 41, 177), 21, GOLD)
	var progress := clampf(1.0 - duel.e_left() / maxf(duel.windup_total, 0.01), 0.0, 1.0)
	draw_rect(Rect2(r.position + Vector2(12, 43), Vector2((r.size.x - 24.0) * progress, 3)), accent)


func _draw_tutorial(s: Vector2) -> void:
	var hint: String = duel.tutorial_hint
	var msg := ""
	# A one-time hint (Duel.teach) takes the box when the tutorial has nothing in it, for its few real seconds.
	if hint == "" and Time.get_ticks_msec() < duel.teach_until and duel.result == "":
		msg = duel.teach_text
	elif hint == "":
		return
	# Above the flask and surge discs, which on a desktop sit at the foot of the screen either side of the middle.
	var c := Vector2(s.x * 0.5, s.y * 0.67 if Look.cel() else s.y * 0.7)
	var keys: bool = _desk() and _by_keys
	var motion := "PRESS" if keys else "DRAG" if _desk() else "SWIPE"
	match hint:
		"parry":
			if duel.e_state != Duel.EState.WINDUP:
				return
			var word: String = ["LEFT", "RIGHT", "UP"][duel.cur_attack.dir]
			var now: bool = duel.e_timer <= duel.window()
			msg = "%s %s NOW" % [motion, word] if now else "%s %s WHEN THE ARROW LIGHTS UP" % [motion, word]
		"block":
			if duel.e_state != Duel.EState.WINDUP:
				return
			msg = "KEEP HOLDING UNTIL THE HIT" if duel.blocking else ("HOLD A TO BLOCK" if Look.pad() else "HOLD SPACE TO BLOCK" if _desk() else ("HOLD THE SHIELD BUTTON" if _buttons() else "PRESS AND HOLD STILL TO BLOCK"))
		"dodge":
			if duel.e_state != Duel.EState.WINDUP:
				return
			msg = "WAIT FOR THE THRUST" if duel.e_timer > Tick.q(Duel.DODGE_IFRAME) else ("PRESS A OR D NOW" if _desk() else ("TAP EITHER DODGE BUTTON NOW" if _buttons() else "TAP EITHER SIDE NOW"))
		"strike":
			msg = "%s TO CUT WHILE THE FOE IS OPEN" % ("PRESS THE ARROW KEYS" if keys else motion)
		"execute":
			if duel.e_state != Duel.EState.OPEN or duel.open_reason != "posture":
				return
			msg = ("GUARD BROKEN: %s ONCE TO EXECUTE" % ("PRESS AN ARROW KEY" if keys else "DRAG" if _desk() else "SWIPE")) if Look.cel() else "THE GOLD BAR IS FULL: ONE SWIPE EXECUTES"
	var w := _font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 60.0
	if Look.cel():
		var tw := _face(msg, 22).get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 64.0
		_plate(Rect2(c.x - tw * 0.5, c.y - 30, tw, 46), STEEL if hint == "block" else BLOOD)
		_text(msg, c, 22, BONE)
		return
	elif Look.cinder():
		LookUi.box(self, Rect2(c.x - w * 0.5, c.y - 38, w, 56), true)
	else:
		draw_rect(Rect2(c.x - w * 0.5, c.y - 38, w, 56), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(c.x - w * 0.5, c.y - 38, w, 56), Color(GOLD.r, GOLD.g, GOLD.b, 0.7), false, 2.0)
	_text(msg, c, 28, Color.WHITE)


func _draw_pause(s: Vector2) -> void:
	if _train_open and _train != null:
		_train.draw(self, duel, get_process_delta_time())
		return
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.72))
	_text("PAUSED", Vector2(s.x * 0.5, s.y * 0.2), 60, GOLD)
	var labels := ["RESUME", "ARROWS: %s" % ("ON" if Run.data.assist else "OFF"), "SOUND: %s" % ("ON" if Run.data.sound else "OFF"),
		"MUSIC: " + Music.level_name(Music.music_level), "EFFECTS: " + Music.level_name(Music.sfx_level),
		"CONTROLS: " + ("BUTTONS" if _buttons() else "GESTURES"),
		"FLASHING: " + ("REDUCED" if bool(Run.data.get("calm", false)) else "FULL"),
		"TRAINING" if (Run.data.get("train", {}) as Dictionary).is_empty() else "TRAINING: ON"]
	var m := _menu_rects()
	for i in m.size():
		if i == 7 and not duel.pvp.is_empty():
			continue
		var r: Rect2 = m[i]
		if Look.cinder():
			LookUi.box(self, r, i == 0)
		else:
			draw_rect(r, Color(0.12, 0.11, 0.1, 0.9))
			draw_rect(r, Color(GOLD.r, GOLD.g, GOLD.b, 0.7), false, 2.0)
		_text(labels[i], r.get_center() + Vector2(0, 10), 28 if i == 0 else (17 if i in [1, 2, 5, 6] else 22), Color.WHITE)
	var y := s.y * 0.3 + 4 * 78.0 + 40.0
	if _desk():
		_text("START resumes.  Strike and parry by flicking the right stick; LB and RB dodge, A blocks, LT drinks, Y surges." if Look.pad() else "P or ESC resumes.  Drag the mouse or press the arrows to strike and parry; A and D dodge, SPACE blocks, Q drinks, F surges, TAB changes foe.", Vector2(s.x * 0.5, s.y * 0.3 - 26.0), 16, Color(1, 1, 1, 0.6))
	if duel.pvp.is_empty():
		_text(str(Tune.FAMILY_TIPS.get(duel.family, "")), Vector2(s.x * 0.5, y + 119.0), 18, Color(1, 1, 1, 0.8))
		_text(duel._surge_art().tip(duel.family), Vector2(s.x * 0.5, y + 141.0), 18, Color(1.0, 0.75, 0.45))
	if duel.procs != null:
		# The weapon's procs, the set's and the ring's, a line each, over the title.
		var says: Array = duel.procs.lines()
		var at := s.y * 0.2 - 56.0 - 22.0 * mini(says.size() - 1, 3)
		for row: Array in says:
			_text(row[0], Vector2(s.x * 0.5, at), 17, row[1])
			at += 22.0 if says.size() < 5 else 17.0
	_text("COMBOS WHILE THE ENEMY IS OPEN", Vector2(s.x * 0.5, y), 20, Color(1, 1, 1, 0.6))
	var rows := [["FLURRY", [Vector2.LEFT, Vector2.RIGHT, Vector2.LEFT]], ["CLEAVE", [Vector2.LEFT, Vector2.LEFT, Vector2.RIGHT, Vector2.RIGHT]],
		["TEMPEST", [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]]]
	for i in rows.size():
		var cx := s.x * 0.5 + (i - 1) * 330.0
		_text(rows[i][0], Vector2(cx, y + 44.0), 22, GOLD)
		var arr: Array = rows[i][1]
		for j in arr.size():
			# Close together, each on the middle of its place (the head reaches 28 one way, the tail 10 the other), so a combo reads as one.
			_arrow(Vector2(cx + (j - (arr.size() - 1) * 0.5) * 48.0, y + 78.0) - arr[j] * 9.0, arr[j], Color(1, 1, 1, 0.85), 20.0, 4.0)


func _draw_result(s: Vector2) -> void:
	# Preserve the narrative beats and PvP outcomes on their original screens.
	var reward: Dictionary = duel.reward
	if Look.cel() and duel.pvp.is_empty() and not reward.get("heir", false) and not reward.get("cleared", false) and not reward.get("spared", false) and reward.get("ending", "") == "":
		if _recap == null:
			_recap = load("res://scripts/duel_recap.gd").new()
		_recap.draw(self, s, _result_win, _result_age)
		return
	var a := clampf(_result_age * 2.0, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.7 * a))
	var st: Dictionary = duel.stats
	var rw: Dictionary = duel.reward
	var stat_line := "Time %d:%02d     Parries %d (%d perfect)     Best combo %d     Hits taken %d" % [
		int(st.time) / 60, int(st.time) % 60, st.parries, st.perfect, st.best_combo, st.hits_taken]
	if int(st.execs) > 0:
		stat_line += "     Executions %d" % st.execs
	var y := s.y * 0.18
	if not duel.pvp.is_empty():
		var pt := "VICTORY" if _result_win else "DEFEATED"
		_text(pt, Vector2(s.x * 0.5, y), 68, Color(GOLD.r, GOLD.g, GOLD.b, a) if _result_win else Color(0.9, 0.3, 0.25, a))
		var line := "You bested %s." % duel.pvp.name if _result_win else "%s bested you." % duel.pvp.name
		if rw.get("left", false):
			line = "%s left the duel." % duel.pvp.name
		if int(rw.get("gold", 0)) > 0:
			line += "  You take %d garlic." % rw.gold
		if int(rw.get("lost_gold", 0)) > 0:
			line += "  You lose %d garlic." % rw.lost_gold
		_text(line, Vector2(s.x * 0.5, y + 56), 24, Color(1, 1, 1, a * 0.9))
	elif _result_win:
		var title := "THE FIRE GOES OUT" if rw.get("spared", false) else ("THE TOWER FALLS" if rw.get("cleared", false) else "VICTORY")
		if rw.get("ending", "") == "flood":
			title = "THE PYRE DROWNS"
		if rw.get("heir", false):
			_text("Bloodline %d takes up the sword." % Run.data.bloodline, Vector2(s.x * 0.5, y + 128), 20, Color(1, 1, 1, a * 0.8))
		_text(title, Vector2(s.x * 0.5, y), 68, Color(GOLD.r, GOLD.g, GOLD.b, a))
		var loot := "+%d garlic" % rw.get("gold", 0)
		for d in rw.get("drops", []):
			loot += "     %s" % d
		if rw.get("flawless", false):
			loot += "     Flawless"
		_text(loot, Vector2(s.x * 0.5, y + 56), 26, Color(1.0, 0.88, 0.5, a))
		_drop_icons(rw.get("drops", []), loot, Vector2(s.x * 0.5, y + 56), a)
	elif duel.was_in_tower:
		_text("YOU HAVE FALLEN", Vector2(s.x * 0.5, y), 68, Color(0.9, 0.3, 0.25, a))
		_text("Bloodline %d takes up the sword. Your skills and gear endure." % Run.data.bloodline, Vector2(s.x * 0.5, y + 56), 24, Color(1, 1, 1, a * 0.9))
	else:
		_text("DEFEATED", Vector2(s.x * 0.5, y), 68, Color(0.9, 0.3, 0.25, a))
		_text(duel.reward.get("lost_line", "You are carried back to Ballusbag. Nothing is lost."), Vector2(s.x * 0.5, y + 56), 24, Color(1, 1, 1, a * 0.9))
	_text(stat_line, Vector2(s.x * 0.5, y + 100), 18, Color(1, 1, 1, a * 0.6))
	# Preserve the story/mercy ending and show the reward in the gap before XP.
	var unlocks := PackedStringArray()
	if rw.has("trophy"):
		unlocks.append("Hollow Assassin   /   " + str(rw.trophy[1]))
	if rw.has("new_rank"):
		unlocks.append(str(rw.new_rank))
	if not unlocks.is_empty():
		_text("UNLOCKED    " + "   +   ".join(unlocks), Vector2(s.x * 0.5, y + 133), 20, Color(GOLD, a))

	var gains: Array = rw.get("gains", [])
	var gy := y + 160.0
	for i in gains.size():
		var g: Array = gains[i]
		var ga := clampf((_result_age - 0.3 - i * 0.12) * 4.0, 0.0, 1.0)
		var row := Rect2(s.x * 0.5 - 300, gy + i * 50.0, 600, 42)
		if Look.cinder():
			_row_box(row, bool(g[3]), ga)
		else:
			draw_rect(row, Color(0.1, 0.09, 0.08, 0.9 * ga))
			draw_rect(row, Color(GOLD.r, GOLD.g, GOLD.b, (0.9 if g[3] else 0.35) * ga), false, 2.0)
		_text(g[0], row.position + Vector2(18, 29), 22, Color(GOLD.r, GOLD.g, GOLD.b, ga), false)
		_text("+%d XP" % g[1], row.position + Vector2(250, 29), 20, Color(1, 1, 1, ga), false)
		_text(("LEVEL %d!" if g[3] else "Level %d") % g[2], row.position + Vector2(430, 29), 20, Color(0.5, 1.0, 0.6, ga) if g[3] else Color(1, 1, 1, ga * 0.7), false)
	if _result_age > 0.8:
		_text("PRESS A TO CONTINUE" if Look.pad() else "CLICK, OR PRESS ENTER" if _desk() else "TAP TO CONTINUE", Vector2(s.x * 0.5, s.y * 0.92), 30, Color(1, 1, 1, 0.6 + 0.4 * sin(_clock * 4.0)))

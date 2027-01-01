extends Control
## Cutscenes and boss title cards: a full-screen 2D overlay built in code (docs/CONTENT_DATA.md, "Cutscenes").
##
## A cutscene is a sequence of stills from game/data/cutscenes.json: each shot drifts and zooms slowly across its
## picture (Ken Burns), between letterbox bars, with its caption lines drawn in-engine one after another and a short
## sound at the cut. A tap or click moves on (to the next line, then the next shot), SKIP or Esc ends it, and it moves on
## by itself. A boss card is a blood-red brush slash with the boss's name, title and portrait, for about two seconds.
##
## A sequence with an `end` (the four endings) closes on the end card: a slip of paper over its last picture with the game's
## name, THE END and what ended, and that the land is still there to walk (`end_card`; its `names` is the place for credits).
##
## Pictures load only while shown and are let go when the overlay ends: Art.tex (res://art/, the pack) first; a still
## that is not in the pack is fetched from the site root (art/<id>.webp) by the page, only when a cutscene shows it.
##
## Under any test argument (Music.QUIET_ARGS) the game's own hooks never play a cutscene or card, so no bot waits on one;
## `--cutscene=<id>[,<id>...]` plays them anyway (`card:<boss id>` for a card; `--cutscene=card` puts the card in a
## bot's duel too) and prints CUTSCENE lines for tools/check.js.
## No class_name (there is no editor to regenerate the class cache): `const Cutscene := preload("res://scripts/cutscene.gd")`.

const Art := preload("res://scripts/art.gd")
const LookUi := preload("res://scripts/look_ui.gd")
const Look := preload("res://scripts/look.gd")
const MusicScript := preload("res://scripts/music.gd")
const SELF := "res://scripts/cutscene.gd"
## The site-root folder of the stills that are not in the pack, relative to the page.
const STREAM_DIR := "art/"

const INK := Color("#0E0C0B")
const ASH := Color("#8A8580")
const BONE := Color("#E8E0CF")
const BLOOD := Color("#B3121B")
const EMBER := Color("#FF6A1A")
const RED := Color("#D23A2A")
const NAVY := Color("#2C3557")

## Seconds of the fade from and to black, and of the cross-fade between two shots.
const FADE := 0.45
const XFADE := 0.6
## How long a shot waits for its streamed picture before it plays on without it.
const WAIT_MAX := 2.5

## A sequence a game event asked for, played by the land or tower HUD as soon as the hero is free (world_hud.gd).
static var waiting := ""


## What is waiting, for Run.cutscene_waiting() (which cannot read a static variable through the script object).
static func pending() -> String:
	return waiting
static var _font_cache: Font

signal finished

var seq_id := ""
var _card: Dictionary = {}
var _brief: Array = []
var _shots: Array = []
var _page: Dictionary = {}  # the end card's words, when this sequence closes on one
var _on_page := false
var _i := -1
var _line := 0
var _t := 0.0
var _age := 0.0
var _wait := 0.0
var _ending := -1.0
var _done: Callable
var _paused := false
var _log := false
var _skipped := false
var _tex: Texture2D
var _prev_tex: Texture2D
var _prev_shot: Dictionary = {}
var _xf := 1.0
var _portrait: Texture2D
var _slash: Texture2D
var _sfx: Sfx
var _http: HTTPRequest
var _queue: Array = []
var _bytes := {}
var _fetching := ""
var _last_us := 0
var _last_press := -1000
var _tex_before := 0
var _tex_peak := 0


# ---------------------------------------------------------------- the data and the hooks

static func data() -> Dictionary:
	return Content.file("cutscenes")


static func sequence(id: String) -> Dictionary:
	return data().get("sequences", {}).get(id, {})


## True under a test argument: the game's hooks then never start a cutscene or a card.
static func quiet() -> bool:
	return Run.args_ask(MusicScript.QUIET_ARGS)


## The ids of --cutscene=..., or [].
static func asked() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cutscene="):
			return Array(a.trim_prefix("--cutscene=").split(",", false))
	return []


## Cutscenes seen in this save (kept under flags.cuts, so an older build loads the save as it is).
static func seen_list() -> Array:
	var v: Variant = Run.data.get("flags", {}).get("cuts", [])
	return v if v is Array else []


static func seen(id: String) -> bool:
	return seen_list().has(id)


static func _mark_seen(id: String) -> void:
	if seen(id) or not Run.data.has("flags"):
		return
	var l := seen_list().duplicate()
	l.append(id)
	Run.data.flags["cuts"] = l
	Run.save()


## A story event (cutscenes.json `hooks`: new_game, step:<quest>:<n>, beat:<foe>, ending:<how>): queue its sequence
## if it has one that this save has not seen. The standalone ending bot checks the queue without playing it.
static func event(key: String) -> void:
	var id := str(data().get("hooks", {}).get(key, ""))
	if key.begins_with("ending:") and quiet():
		print("CUTSCENE event %s plays=%s shots=%d end=%d" % [key, id, sequence(id).get("shots", []).size(), int(str(sequence(id).get("end", "")) != "")])  # for tools/check.js `endings`
	var ending_test := key.begins_with("ending:") and Run.args_ask(["--ending="]) and Run.args_ask(["--autoplay="])
	if id != "" and not seen(id) and (not quiet() or ending_test) and sequence(id).size() > 0:
		waiting = id


## The sequence to play before a duel with this foe (hook `before:<name>`, matched in either case inside the name), or "".
static func before_duel(foe_name: String) -> String:
	if quiet() or foe_name == "":
		return ""
	var hooks: Dictionary = data().get("hooks", {})
	for k: String in hooks:
		if k.begins_with("before:") and k.trim_prefix("before:").to_lower() in foe_name.to_lower():
			var id := str(hooks[k])
			return id if not seen(id) else ""
	return ""


## The land or tower HUD calls this when the hero is free and a sequence is waiting.
static func play_waiting(host: Node) -> void:
	var id := waiting
	waiting = ""
	if id != "":
		play(host, id)


## Play sequence `id` over `host`. `pause` stops the tree under it (the land and the tower; a duel that has not begun
## needs nothing stopped). `done` is called when it ends. Returns the overlay, or null when there is no such sequence.
static func play(host: Node, id: String, done := Callable(), pause := true) -> Node:
	var sq := sequence(id)
	if sq.is_empty() or host == null:
		if done.is_valid():
			done.call()
		return null
	var c: Node = (load(SELF) as GDScript).new()
	c.seq_id = id
	c._shots = sq.get("shots", [])
	if str(sq.get("end", "")) != "":
		c._page = data().get("end_card", {}).merged({"end": str(sq.end)})
	c._done = done
	c._paused = pause
	_mark_seen(id)
	_attach(host, c)
	if str(sq.get("sting", "")) != "":
		Music.stinger(str(sq.sting))
	return c


## The boss card for a foe (cutscenes.json cards.bosses, by the name the game shows), or null when it has none or under
## a test argument (unless `force`).
static func boss_card(host: Node, foe_name: String, done := Callable(), force := false, brief := []) -> Node:
	var row: Variant = data().get("cards", {}).get("bosses", {}).get(foe_name)
	if row == null or host == null or (quiet() and not force):
		return null
	var c: Node = (load(SELF) as GDScript).new()
	c._card = row
	c._brief = brief
	c.seq_id = "card:" + str(row.id)
	c._done = done
	_attach(host, c)
	return c


## The card's row for a short id (cinder_warden, regent...), as `--cutscene=card:<id>` names it; {} if none.
static func card_row(short_id: String) -> Dictionary:
	var bosses: Dictionary = data().get("cards", {}).get("bosses", {})
	for k in bosses:
		if str(bosses[k].id) == short_id:
			return {"name": k, "row": bosses[k]}
	return {}


## True when --cutscene= asks for the card in a duel (`--cutscene=card`).
static func card_asked() -> bool:
	return asked().has("card")


## Play what --cutscene= asks for, one after another (sequence ids and card:<boss id>), then print CUTSCENE done.
static func play_asked(host: Node) -> void:
	var list := asked().filter(func(x): return x != "card")
	if list.is_empty():
		return
	print("CUTSCENE asked %s" % ",".join(list))
	# A moment for the scene to settle first, so the texture memory before and after compares like with like.
	host.get_tree().create_timer(8.0, true, false, true).timeout.connect(func(): _play_list(host, list))


static func _play_list(host: Node, list: Array) -> void:
	if list.is_empty():
		print("CUTSCENE done cached=%d" % _cut_cached())
		return
	var id: String = list[0]
	var rest := list.slice(1)
	var next := func(): host.get_tree().create_timer(3.5, true, false, true).timeout.connect(func(): _play_list(host, rest))
	var c: Node
	if id.begins_with("card:"):
		var r := card_row(id.trim_prefix("card:"))
		c = boss_card(host, str(r.get("name", "")), next, true)
	else:
		c = play(host, id, next)
	if c == null:
		print("CUTSCENE missing id=%s" % id)
		next.call()


static func _attach(host: Node, c: Node) -> void:
	c._log = not asked().is_empty() or quiet()
	var layer := CanvasLayer.new()
	layer.layer = 90
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(layer)
	layer.add_child(c)


## The face every word of a cutscene or card is set in: the brush face when the game has one (look_ui.gd
## `brush_font()`), else the game's title face. Swap it here, in one line.
## A copy of it, over the same font data: the big letters rasterize into the copy's own glyph textures, which go when
## the overlay lets the copy go (_finish), and the HUD's face keeps only its own.
static func _font() -> Font:
	if _font_cache != null:
		return _font_cache
	var src: Font = (load("res://scripts/brush.gd") as GDScript).call("font")
	if src == null:
		src = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	_font_cache = src
	if src is FontFile and not (src as FontFile).data.is_empty():
		var own := FontFile.new()
		own.data = (src as FontFile).data
		own.antialiasing = (src as FontFile).antialiasing
		own.hinting = (src as FontFile).hinting
		own.subpixel_positioning = (src as FontFile).subpixel_positioning
		own.fallbacks = (src as FontFile).fallbacks
		_font_cache = own
	return _font_cache


# ---------------------------------------------------------------- the overlay

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_us = Time.get_ticks_usec()
	_tex_before = int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	if _paused:
		_paused = not get_tree().paused
		if _paused:
			get_tree().paused = true
	_sfx = Sfx.new()
	_sfx.ambience = false
	add_child(_sfx)
	if not _card.is_empty():
		_slash = Art.tex(str(data().cards.card))
		_portrait = _picture(str(_card.portrait))
		_sfx.play(str(data().cards.get("sound", "slam")), -4.0, 0.0)
		if _log:
			print("CUTSCENE card id=%s slash=%s portrait=%s" % [_card.id, _slash != null, _portrait != null or _fetching != "" or not _queue.is_empty()])
		return
	for sh in _shots:
		if not FileAccess.file_exists(Art.DIR + str(sh.image) + ".webp") and OS.has_feature("web") and not _queue.has(str(sh.image)):
			_queue.append(str(sh.image))
	if _log:
		print("CUTSCENE start id=%s shots=%d streamed=%d" % [seq_id, _shots.size(), _queue.size()])
	_fetch_next()
	_next_shot()


## A picture from the pack, or from the bytes already fetched; null while it is still on its way (or missing).
func _picture(id: String) -> Texture2D:
	var t := Art.tex(id)
	if t != null:
		return t
	if _bytes.has(id):
		var img := Image.new()
		if img.load_webp_from_buffer(_bytes[id]) != OK:
			push_error("Cutscene: cannot decode %s" % id)
			_bytes.erase(id)
			return null
		if Look.lean() and img.get_width() > 960:
			img.resize(960, roundi(img.get_height() * 960.0 / img.get_width()), Image.INTERPOLATE_BILINEAR)
		return ImageTexture.create_from_image(img)
	if OS.has_feature("web") and _fetching != id and not _queue.has(id) and not _bytes.has(id):
		_queue.append(id)
		_fetch_next()
	return null


func _fetch_next() -> void:
	if _fetching != "" or _queue.is_empty():
		return
	_fetching = _queue.pop_front()
	if _http == null:
		_http = HTTPRequest.new()
		add_child(_http)
		_http.request_completed.connect(_fetched)
	var url := str(JavaScriptBridge.eval("new URL(%s, document.baseURI).href" % JSON.stringify(STREAM_DIR + _fetching + ".webp"), true))
	if _http.request(url) != OK:
		_fetched(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _fetched(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var id := _fetching
	_fetching = ""
	if result == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() > 0:
		_bytes[id] = body
	else:
		_bytes[id] = PackedByteArray()  # missing: the shot plays without it
		push_warning("Cutscene: no picture %s (result %d, HTTP %d)" % [id, result, code])
	if _log:
		print("CUTSCENE fetched id=%s bytes=%d" % [id, body.size()])
	_fetch_next()


func _shot() -> Dictionary:
	return _shots[_i] if _i >= 0 and _i < _shots.size() else {}


func _lines() -> Array:
	return _shot().get("lines", [])


func _next_shot() -> void:
	if _tex != null:
		_prev_tex = _tex
		_prev_shot = _shot()
		_xf = 0.0
	_tex = null
	_i += 1
	_line = 0
	_t = 0.0
	_wait = 0.0
	if _i >= _shots.size():
		if _page.is_empty() or _on_page:
			_end()
			return
		_on_page = true
		_sfx.play(str(_page.get("sound", "bell")), -7.0, 0.0)
		if _log:
			print("CUTSCENE page id=%s end=%s" % [seq_id, _page.end])
		return
	_try_picture()
	_sfx.play(str(_shot().get("sound", "whoosh")), -5.0, 0.03)


func _try_picture() -> void:
	var id := str(_shot().image)
	if _bytes.has(id) and (_bytes[id] as PackedByteArray).is_empty():
		return
	_tex = _picture(id)
	if _tex != null:
		_bytes.erase(id)
		if _log:
			print("CUTSCENE shot id=%s n=%d image=%s size=%dx%d" % [seq_id, _i, id, _tex.get_width(), _tex.get_height()])


## Waiting for the picture: a shot whose picture is still on its way holds (up to WAIT_MAX).
func _held() -> bool:
	if _shot().is_empty() or _tex != null:
		return false
	var id := str(_shot().image)
	if _bytes.has(id) and (_bytes[id] as PackedByteArray).is_empty():
		return false
	return _wait < WAIT_MAX and (_fetching == id or _queue.has(id))


func _end(skipped := false) -> void:
	if _ending >= 0.0:
		return
	_skipped = skipped
	_ending = 0.0


func _finish() -> void:
	var tree := get_tree()
	if _paused:
		tree.paused = false
	_tex = null
	_prev_tex = null
	_portrait = null
	_slash = null
	_bytes.clear()
	_queue.clear()
	if _on_page:
		_ink().call(&"release", "bag slip")
		_ink().call(&"release", "bag rule")
	Art.release("cut_")
	Art.release("portrait_")
	Art.release(str(data().get("cards", {}).get("card", "ui_boss_card")))
	# The letters at these sizes (and their outlines) were rasterized into glyph textures of our own copy of the face
	# (_font): several MB, gone with it.
	_font_cache = null
	if _log:
		var tag := seq_id
		var peak := _tex_peak
		var before := _tex_before
		print("CUTSCENE end id=%s skipped=%s shots=%d" % [tag, _skipped, _shots.size()])
		# The textures go when the last reference does; the renderer frees them at the end of a frame.
		var report := func():
			print("CUTSCENE released id=%s tex_before=%d tex_peak=%d tex_after=%d cut_cached=%d" % [tag, before, peak,
				int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)), _cut_cached()])
		tree.create_timer(3.0, true, false, true).timeout.connect(report)
	var done := _done
	finished.emit()
	get_parent().queue_free()
	if done.is_valid():
		done.call()


## The pictures a cutscene or card may have left in Art's cache (the title's backdrop is the title screen's own: it
## holds it until play begins, cutscene or not).
static func _cut_cached() -> int:
	var n := 0
	for key in Art._cache:
		if Art._cache[key] != null and not (key as String).begins_with("ui_title"):
			n += 1
	return n


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last_us) / 1000000.0, 0.25)  # real seconds: the duel bots speed the engine up
	_last_us = now
	_age += dt
	_tex_peak = maxi(_tex_peak, int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)))
	if _ending >= 0.0:
		_ending += dt
		queue_redraw()
		if _ending >= FADE:
			_finish()
		return
	if not _card.is_empty():
		if _portrait == null:
			_portrait = _picture(str(_card.portrait))
		_t += dt
		if _t >= float(data().cards.get("seconds", 2.4)):
			_end()
		queue_redraw()
		return
	if _on_page:
		_t += dt
		if _t >= float(_page.get("seconds", 12.0)):
			_end()
		queue_redraw()
		return
	_xf = minf(_xf + dt / XFADE, 1.0)
	if _xf >= 1.0:
		_prev_tex = null
	if _tex == null and not _shot().is_empty():
		_try_picture()
		if _held():
			_wait += dt
			queue_redraw()
			return
	_t += dt
	var secs := float(_shot().get("seconds", 6.0))
	var n := maxi(_lines().size(), 1)
	_line = mini(int(_t / (secs / n)), n - 1)
	if _t >= secs:
		_next_shot()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var at: Variant = null
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		at = event.position
	if at != null:
		accept_event()
		# A click arrives twice (the project makes touches from the mouse and the mouse from touches): one press only.
		var now := Time.get_ticks_msec()
		if now - _last_press < 180 or _age < 0.35:  # (also the tap that opened it, arriving a second time)
			return
		_last_press = now
		if not _card.is_empty() or _skip_rect().has_point(at):
			_end(true)
		else:
			_advance()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if _age < 0.35:
			return
		match event.keycode:
			KEY_ESCAPE, KEY_BACKSPACE:
				_end(true)
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_RIGHT:
				if not _card.is_empty():
					_end(true)
				else:
					_advance()


## A tap: the next line of this shot, else the next shot.
func _advance() -> void:
	if _on_page:
		if _t > XFADE:  # (not the tap that asked for the words before it)
			_end()
		return
	if _ending >= 0.0 or _shot().is_empty():
		return
	var n := maxi(_lines().size(), 1)
	if _line < n - 1:
		_line += 1
		_t = maxf(_t, float(_shot().get("seconds", 6.0)) / n * _line)
	else:
		_next_shot()


# ---------------------------------------------------------------- drawing

## The picture's window between the letterbox bars.
func _window(s: Vector2) -> Rect2:
	var h := minf(s.y - 2.0 * maxf(s.y * 0.085, 24.0), s.x / 1.9)
	return Rect2(0, (s.y - h) * 0.5, s.x, h)


func _skip_rect() -> Rect2:
	var s := size
	var w := _window(s)
	var bar := w.position.y
	var fs := _fs(0.028, 14, 22)
	return Rect2(s.x - fs * 6.0 - 16.0, maxf(bar * 0.5 - fs, 4.0), fs * 6.0, fs * 2.0)


func _fs(k: float, lo: int, hi: int) -> int:
	return int(clampf(size.y * k, lo, hi))


func _draw() -> void:
	var s := size
	var a := 1.0
	if _ending >= 0.0:
		a = 1.0 - clampf(_ending / FADE, 0.0, 1.0)
	if not _card.is_empty():
		_draw_card(s, a * clampf(_t / 0.2, 0.0, 1.0))
		return
	draw_rect(Rect2(Vector2.ZERO, s), INK)
	var win := _window(s)
	var into := clampf(_age / FADE, 0.0, 1.0)
	if _on_page and _prev_tex != null:
		_draw_still(_prev_tex, _prev_shot, 1.0, win, a * lerpf(1.0, 0.3, clampf(_t / XFADE, 0.0, 1.0)))
	elif _prev_tex != null and _xf < 1.0:
		_draw_still(_prev_tex, _prev_shot, 1.0, win, a * into)
	if _tex != null:
		var secs := float(_shot().get("seconds", 6.0))
		_draw_still(_tex, _shot(), clampf(_t / secs, 0.0, 1.0), win, a * into * (_xf if _prev_tex != null else 1.0))
	draw_rect(Rect2(0, 0, s.x, win.position.y), INK)
	draw_rect(Rect2(0, win.end.y, s.x, s.y - win.end.y), INK)
	if _on_page:
		_draw_page(s)
		if a < 1.0:
			draw_rect(Rect2(Vector2.ZERO, s), Color(INK.r, INK.g, INK.b, 1.0 - a))
	else:
		_draw_caption(s, win, a * into)
	var f := _font()
	var r := _skip_rect()
	var fs := _fs(0.028, 14, 22)
	f.draw_string(get_canvas_item(), Vector2(r.position.x, r.get_center().y + fs * 0.35), "SKIP  >>", HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, fs, Color(ASH.r, ASH.g, ASH.b, 0.8 * a))


## Cover the window with the picture, zoomed and centred on the drift's point at time k (0 to 1, eased).
func _draw_still(t: Texture2D, shot: Dictionary, k: float, win: Rect2, a: float) -> void:
	var dr: Dictionary = shot.get("drift", {})
	var p0: Array = dr.get("from", [0.5, 0.5, 1.0])
	var p1: Array = dr.get("to", p0)
	var e := 0.5 - 0.5 * cos(PI * k)
	var cx := lerpf(float(p0[0]), float(p1[0]), e)
	var cy := lerpf(float(p0[1]), float(p1[1]), e)
	var z := maxf(lerpf(float(p0[2]), float(p1[2]), e), 1.0)
	var ts := Vector2(t.get_width(), t.get_height())
	var sc := maxf(win.size.x / ts.x, win.size.y / ts.y) * z
	var dsz := ts * sc
	var pos := win.get_center() - Vector2(cx * dsz.x, cy * dsz.y)
	pos.x = clampf(pos.x, win.end.x - dsz.x, win.position.x)
	pos.y = clampf(pos.y, win.end.y - dsz.y, win.position.y)
	draw_texture_rect(t, Rect2(pos, dsz), false, Color(1, 1, 1, a))


func _draw_caption(s: Vector2, win: Rect2, a: float) -> void:
	var lines := _lines()
	if lines.is_empty() or _ending >= 0.0 and a <= 0.0:
		return
	var ln: Dictionary = lines[mini(_line, lines.size() - 1)]
	var secs := float(_shot().get("seconds", 6.0))
	var start := secs / lines.size() * _line
	var la := a * clampf((_t - start) / 0.35, 0.0, 1.0)
	if la <= 0.0:
		return
	var f := _font()
	var fs := _fs(0.042, 17, 32)
	var max_w := minf(s.x * 0.84, fs * 34.0)
	var rows := _wrap(f, str(ln.say), fs, max_w)
	var who := str(ln.get("who", ""))
	var wfs := int(fs * 0.62)
	var row_h := fs * 1.22
	var block := rows.size() * row_h + (wfs * 1.4 if who != "" else 0.0)
	var bottom := s.y - maxf((s.y - win.end.y) * 0.5 - block * 0.5, s.y * 0.04)
	var top := bottom - block
	# A soft band of ink behind the words where they lie over the picture.
	if top < win.end.y:
		var y0 := top - fs * 1.4
		var clear := Color(INK.r, INK.g, INK.b, 0.0)
		var dark := Color(INK.r, INK.g, INK.b, la * 0.75)
		draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(s.x, y0), Vector2(s.x, win.end.y), Vector2(0, win.end.y)]),
			PackedColorArray([clear, clear, dark, dark]))
	var ci := get_canvas_item()
	var y := top
	if who != "":
		y += wfs
		var wt := who.to_upper()
		var ww := f.get_string_size(wt, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs).x
		f.draw_string_outline(ci, Vector2((s.x - ww) * 0.5, y), wt, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs, 4, Color(INK.r, INK.g, INK.b, la))
		f.draw_string(ci, Vector2((s.x - ww) * 0.5, y), wt, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs, Color(EMBER.r, EMBER.g, EMBER.b, la))
		y += wfs * 0.4
	for row in rows:
		y += row_h
		var w := f.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := Vector2((s.x - w) * 0.5, y - row_h * 0.22)
		f.draw_string_outline(ci, p, row, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(INK.r, INK.g, INK.b, la))
		f.draw_string(ci, p, row, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(BONE.r, BONE.g, BONE.b, la))


## The paper and brush shapes (ink_ui.gd), loaded only when an end card is drawn: a duel holds this script without them.
static func _ink() -> GDScript:
	return load("res://scripts/ink_ui.gd") as GDScript


## The end card: ink on a slip of paper, every row as large as the slip has room for. It is pushed up into place.
func _draw_page(s: Vector2) -> void:
	var box := Vector2(minf(s.x * 0.86, s.y * 1.12), s.y * 0.66)
	box = Vector2(roundf(box.x), roundf(box.y))
	var at := ((s - box) * 0.5).round()
	var names: Array = _page.get("names", [])
	# [words, share of the slip's height, colour]; "" is a brushed line.
	var rows := [[str(_page.get("title", "")), 0.085, RED], ["", 0.05, INK], ["THE END", 0.2, INK], [str(_page.end), 0.07, INK]]
	for n in names:
		rows.append([str(n), 0.055, NAVY])
	rows.append_array([["", 0.05, INK], [str(_page.get("land", "")), 0.07, INK]])
	var f := _font()
	var room := box.x * 0.86
	var set_: Array = []
	var unit := minf(box.y, box.x * 0.8)
	var tall := INF
	while tall > box.y * 0.84 and unit > 60.0:  # smaller until the rows, folded at the slip's width, have room
		set_.clear()
		tall = 0.0
		for r in rows:
			var fs := maxi(int(unit * float(r[1])), 8)
			for w in (_wrap(f, r[0], fs, room) if r[0] != "" else [""]):
				set_.append([w, fs, r[2]])
				tall += fs * 1.3
		unit *= 0.94
	at.y = roundf(lerpf(s.y + 8.0, at.y, 1.0 - pow(1.0 - clampf((_t - 0.3) / XFADE, 0.0, 1.0), 3.0)))
	var ci := get_canvas_item()
	_ink().call(&"slip", self, Rect2(at, box), 5)
	var y := at.y + (box.y - tall) * 0.5
	for r in set_:
		y += float(r[1]) * 1.3
		if r[0] == "":
			_ink().call(&"rule", self, Vector2(at.x + box.x * 0.2, y - r[1] * 0.45), roundf(box.x * 0.6), 0.55)
			continue
		var w := f.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, r[1]).x
		f.draw_string(ci, Vector2(at.x + (box.x - w) * 0.5, y - r[1] * 0.28), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, r[1], r[2])


static func _wrap(f: Font, text: String, fs: int, width: float) -> Array:
	var out: Array = []
	var cur := ""
	for word in text.split(" ", false):
		var trial := word if cur == "" else cur + " " + word
		if f.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "":
		out.append(cur)
	return out


## The boss card: the screen dimmed, the slash wiped across it, the portrait slid in on the left in a slanted frame, the
## name in big brush letters along the slash and the title under it.
func _draw_card(s: Vector2, a: float) -> void:
	var ci := get_canvas_item()
	draw_rect(Rect2(Vector2.ZERO, s), Color(INK.r, INK.g, INK.b, 0.68 * a))
	var wipe := clampf(_t / 0.28, 0.0, 1.0)
	var slide := 1.0 - pow(1.0 - clampf((_t - 0.08) / 0.35, 0.0, 1.0), 3.0)
	if _slash != null:
		var ts := Vector2(_slash.get_width(), _slash.get_height())
		var sc := maxf(s.x / ts.x, s.y / ts.y)
		var dsz := ts * sc
		var pos := (s - dsz) * 0.5
		draw_texture_rect_region(_slash, Rect2(pos, Vector2(dsz.x * wipe, dsz.y)), Rect2(0, 0, ts.x * wipe, ts.y), Color(1, 1, 1, a))
	else:
		draw_line(Vector2(0, s.y * 0.85), Vector2(s.x * wipe, s.y * (0.85 - 0.7 * wipe)), Color(BLOOD.r, BLOOD.g, BLOOD.b, a), s.y * 0.03)
	# The portrait: a slanted panel at the left, framed in ink.
	var ph := s.y * 0.5
	var pw := ph * 0.82
	var slant := ph * 0.16
	var px := lerpf(-pw - slant, s.x * 0.06, slide)
	var py := s.y * 0.5 - ph * 0.5
	var pts := PackedVector2Array([Vector2(px + slant, py), Vector2(px + pw + slant, py), Vector2(px + pw, py + ph), Vector2(px, py + ph)])
	draw_colored_polygon(_grow(pts, 7.0), Color(INK.r, INK.g, INK.b, a))
	draw_colored_polygon(_grow(pts, 3.0), Color(BLOOD.r, BLOOD.g, BLOOD.b, a))
	if _portrait != null:
		var u0 := (1.0 - pw / ph) * 0.5
		var uvs := PackedVector2Array([Vector2(u0 + slant / ph, 0), Vector2(u0 + (pw + slant) / ph, 0), Vector2(u0 + pw / ph, 1), Vector2(u0, 1)])
		draw_polygon(pts, PackedColorArray([Color(1, 1, 1, a)]), uvs, _portrait)
	else:
		draw_colored_polygon(pts, Color(INK.r, INK.g, INK.b, a))
	# The name and title, right of the portrait, riding the slash.
	var f := _font()
	var left := px + pw + slant + s.x * 0.04
	var room := s.x - left - s.x * 0.04
	var nm := str(_card.name)
	var nfs := int(clampf(s.y * 0.13, 30.0, 120.0))
	while nfs > 20 and f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room:
		nfs -= 2
	var ny := s.y * 0.5 + nfs * 0.2
	var nx := left + (1.0 - slide) * s.x * 0.12
	f.draw_string_outline(ci, Vector2(nx, ny), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, int(maxf(nfs * 0.12, 6.0)), Color(INK.r, INK.g, INK.b, a))
	f.draw_string(ci, Vector2(nx, ny), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(BONE.r, BONE.g, BONE.b, a))
	var tfs := int(clampf(s.y * 0.036, 15.0, 30.0))
	var ta := a * clampf((_t - 0.35) / 0.3, 0.0, 1.0)
	var title := str(_card.get("title", ""))
	for row in _wrap(f, title, tfs, room):
		ny += tfs * 1.5
		f.draw_string_outline(ci, Vector2(nx + nfs * 0.1, ny), row, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, 5, Color(INK.r, INK.g, INK.b, ta))
		f.draw_string(ci, Vector2(nx + nfs * 0.1, ny), row, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color(EMBER.r, EMBER.g, EMBER.b, ta))

	if not _brief.is_empty():
		var ht := minf(88, s.y * 0.115)
		var rect := Rect2(nx, minf(maxf(ny + 16, s.y * 0.69), s.y * 0.93 - ht), room, ht)
		load("res://scripts/duel_marks.gd").draw_card(self, _brief, rect, ta)


static func _grow(pts: PackedVector2Array, by: float) -> PackedVector2Array:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + (p - c).normalized() * by * 1.41)
	return out

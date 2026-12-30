extends RefCounted

## The map on the HUD (world_hud.gd, screen "map"): the land's, a picture (land_map.gd) to drag and look closer at, with
## who and what is about (world_hud_mini.gd) and a key; a tap on a discovered place travels (overworld_travel.gd),
## or the tower's (its tiers and the rooms of this one); on both, the close X at the top right like every full-panel
## screen, and Quality and Unstuck left of it with a clear gap (a missed X must not free the hero).

const Look := preload("res://scripts/look.gd")
const LookUi := preload("res://scripts/look_ui.gd")
const LandMap := preload("res://scripts/land_map.gd")
const Mini := preload("res://scripts/world_hud_mini.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const HallGate := preload("res://scripts/dungeon_gate.gd")
const GOLD := Color(1.0, 0.84, 0.55)
const KEY_W := 226.0  # the key's column, right of the picture
const ZOOM_MAX := 6.0
const TOWER_COLORS := {"guardian": Color(1.0, 0.3, 0.2), "elite": Color(1.0, 0.6, 0.2), "lesser": Color(0.85, 0.8, 0.7)}

var h: WorldHud
var _zoom := 1.0
var _mid := Vector2.INF  # the place in the middle of the picture
var _fingers := {}
var _dragged := 0.0
var _taken: Array[Rect2] = []
var _back: Control
var _cut: Control
var notes: RefCounted  # map_notes.gd, in the east's pack: the mapmaker's drawings


func _init(hud: WorldHud) -> void:
	h = hud


## The gap between Unstuck and the close X (WorldHud._close_rect): taps there close the map, like the X.
const X_GAP := 70.0


## The Unstuck entry: on the map screen, left of the close X with a clear gap, so it is two taps (MAP, then UNSTUCK)
## and never on the main HUD, and a tap meant for the X does not land on it.
func _unstuck_rect() -> Rect2:
	var x := h._close_rect()
	return Rect2(x.position.x - X_GAP - 170, x.position.y, 170, x.size.y)


## The Quality entry: left of Unstuck on the map screen (two taps: MAP, then QUALITY). One tap switches
## between Full, Smooth and Safe (a phone: Full and Safe): Smooth applies at once, safe applies its cheap levers at once (resolution at the next launch), Full waits for the next launch. The button names the level chosen.
func _quality_rect() -> Rect2:
	var u := _unstuck_rect()
	return Rect2(u.position.x - 20 - 230, u.position.y, 230, u.size.y)


## The hint line ("Tap ... to close") between the title and the buttons: its centre and its widest.
func _hint(title_w: float) -> Array:
	var p := h._panel()
	var a := p.position.x + 28 + title_w + 20
	var b := _quality_rect().position.x - 20
	return [Vector2((a + b) * 0.5, p.position.y + 54), b - a]


## Debug readouts on the map (the GPU texture formats) only with --debug or ?debug on the page URL.
static var _debug := -1


static func debug() -> bool:
	if _debug < 0:
		_debug = 1 if "--debug" in OS.get_cmdline_user_args() else 0
		if _debug == 0 and OS.has_feature("web"):
			var q: Variant = JavaScriptBridge.eval("(function(){var v=new URLSearchParams(location.search).get('debug');return v===null||v==='0'?'':'1'})()", true)
			_debug = 1 if q is String and q == "1" else 0
	return _debug == 1


## Said under the map's key when a Windows browser draws on the chip built into the processor: a laptop's second, faster one is
## used only if Windows is told to (no page can ask; docs/PERF_BUDGET.md, "What a desktop frame costs"). `--slow-chip` shows it anywhere.
const CHIP_TIP := ["Running slowly? If this PC has", "a second graphics chip: Windows", "Settings, System, Display,", "Graphics, add your browser and", "pick High performance."]
static var _chip := -1


static func slow_chip() -> bool:
	if _chip < 0:
		_chip = 1 if "--slow-chip" in OS.get_cmdline_user_args() else 0
		if _chip == 0 and OS.has_feature("web") and not Look.handheld():
			var v: Variant = JavaScriptBridge.eval("(function(){try{var g=document.getElementById('canvas').getContext('webgl2'),e=g.getExtension('WEBGL_debug_renderer_info'),r=e?g.getParameter(e.UNMASKED_RENDERER_WEBGL):'';return /Windows/.test(navigator.userAgent)&&/Intel|Radeon(\\(TM\\))? Graphics|Vega \\d+ Graphics/.test(r)&&!/Arc.*[AB]\\d{3}/.test(r)?1:0}catch(x){return 0}})()", true)
			_chip = 1 if (v is int or v is float) and int(v) == 1 else 0
	return _chip == 1


func toggle_quality() -> void:
	# Full, Smooth (Full at a lower 3D resolution, for a slower computer), Safe. A phone goes between Full and Safe.
	var smooth := Run.quality_choice() == "full" and not Run.quality_smooth() and not Look.handheld()
	var next := "full" if smooth or Run.quality_choice() == "safe" else "safe"
	Run.data.settings.smooth = smooth
	Run.set_quality(next)  # saves
	Run.quality_apply(h.get_viewport())
	# In the tower there is no terrain to follow the change: free the ground and water textures here (chunks keep their own references).
	if not Run.quality_allows("textures"):
		preload("res://scripts/tex_kit.gd").clear()
	# Safe applies its cheap levers at once and the lower resolution at the next launch; Full waits for the next launch.
	h._say("Smooth on: the land is drawn softer and faster." if smooth else "Safe quality on. Lower resolution from next launch." if next == "safe" else "Full quality from next launch.")


func _do_unstuck() -> void:
	var world := h.world
	var msg := ""
	if world.is_land:
		var r: Dictionary = world.mover.manual_unstuck()
		msg = String(r.msg)
	elif world.has_method("unstuck"):
		if h._unstuck_wait > 0.0:
			msg = "Unstuck again in %d seconds." % ceili(h._unstuck_wait)
		else:
			h._unstuck_wait = WorldHud.UNSTUCK_WAIT
			Callable(world, &"unstuck").call()
			msg = "You free yourself."
	h._close()
	if msg != "":
		Run.captions.append(msg)


## A tap on the map screen. Returns false when it did nothing here, so the HUD closes the map.
func press(pos: Vector2) -> bool:
	var q := _quality_rect()
	var u := _unstuck_rect()
	if h._close_rect().has_point(pos):
		return false  # the X: the HUD closes the map
	if h._tap(q).has_point(pos):
		if h.desk() != null:
			h.desk().call("open_settings")  # the desktop build: the whole settings screen (desk_ui.gd)
		else:
			toggle_quality()
		return true
	if h._tap(u).has_point(pos):
		_do_unstuck()
		return true
	if Rect2(q.position, Vector2(u.end.x - q.position.x, q.size.y)).has_point(pos):
		return true  # the gap between the two buttons does nothing (a miss elsewhere closes the map)
	return h.world.is_land and _press_land(pos)


## The picture's place on the sheet: left of the key (_key_rect).
func _area() -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 26, p.position.y + 84, p.size.x - 52 - KEY_W, p.size.y - 106)


func _key_rect() -> Rect2:
	var a := _area()
	return Rect2(a.end.x + 16, a.position.y, KEY_W - 16, a.size.y)


## Pixels to a metre when the whole land shows.
func _whole() -> float:
	var a := _area().size / LandMap.bounds().size
	return minf(a.x, a.y)


func _k() -> float:
	return _whole() * _zoom


## Where a place of the land is on the screen.
func _map_point(x: float, z: float) -> Vector2:
	return _area().get_center() + (Vector2(x, z) - _mid) * _k()


func _place_at(pos: Vector2) -> Vector2:
	return (pos - _area().get_center()) / _k() + _mid


## Look at `mid`, `zoom` times closer than the whole land, never past the land's edge.
func look(mid: Vector2, zoom: float) -> void:
	_zoom = clampf(zoom, 1.0, ZOOM_MAX)
	var b := LandMap.bounds()
	var room := ((b.size - _area().size / _k()) * 0.5).max(Vector2.ZERO)
	_mid = mid.clamp(b.get_center() - room, b.get_center() + room)


## Closer or further with the place under `pos` staying where it is.
func _zoom_at(pos: Vector2, times: float) -> void:
	var under := _place_at(pos)
	look(_mid, _zoom * times)
	look(_mid + under - _place_at(pos), _zoom)


## The land map's own input: the wheel, dragging, two fingers, + and -. A tap is told from a drag when it lifts, and then
## goes to WorldHud._press like any other.
func input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_at(event.position, 1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8)
		return true
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
			_zoom_at(_area().get_center(), 0.8 if event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT] else 1.25)
			return true
		if event.keycode == KEY_V and not event.echo:
			Mini.step()
			return true
	if event is InputEventScreenTouch:
		if event.pressed:
			if not _area().has_point(event.position) or _tool(event.position) != "":
				return false
			_fingers[event.index] = event.position
			_dragged = 0.0 if _fingers.size() == 1 else INF
			return true
		if not _fingers.has(event.index):
			return false
		_fingers.erase(event.index)
		if _fingers.is_empty() and _dragged < 12.0:
			h._press(event.index, event.position)
		return true
	if event is InputEventScreenDrag and _fingers.has(event.index):
		var others: Array = _fingers.keys().filter(func(i: int) -> bool: return i != event.index)
		var was: Vector2 = _fingers[event.index]
		_fingers[event.index] = event.position
		_dragged += was.distance_to(event.position)
		if others.is_empty():
			if _dragged >= 12.0:
				look(_mid - (event.position - was) / _k(), _zoom)
		else:
			var o: Vector2 = _fingers[others[0]]
			_zoom_at((event.position + o) * 0.5, event.position.distance_to(o) / maxf(was.distance_to(o), 1.0))
		return true
	return false


## The round buttons under the key: [name, middle].
func _tools() -> Array:
	var r := _key_rect()
	var at := Vector2(r.position.x + 40.0, r.end.y - 78.0)
	return [["in", at], ["out", at + Vector2(62, 0)], ["me", at + Vector2(124, 0)]]


func _tool(pos: Vector2) -> String:
	for t: Array in _tools():
		if pos.distance_to(t[1]) < 27.0:
			return t[0]
	return ""


func _mini_rect() -> Rect2:
	var r := _key_rect()
	return Rect2(r.position.x, r.end.y - 46, r.size.x, 42)


## The middle of everything that can be pressed now, the likeliest first: what a gamepad steps through (desk_pad.gd).
func spots() -> Array:
	var out: Array = []
	if h.world.is_land:
		for m in h.world.travel.markers():
			var at := _map_point(m.pos.x, m.pos.y)
			if _area().has_point(at):
				out.append(at)
		for t: Array in _tools():
			out.append(t[1])
		if Look.cel():
			out.append(_mini_rect().get_center())
	return out + [_quality_rect().get_center(), _unstuck_rect().get_center(), h._close_rect().get_center()]


# A tap on the land map: on a discovered place it starts fast travel (or says why not); on open land it plants the
# player's flag, and on the flag takes it up. Returns false when the tap was off the picture, so the caller closes the map.
func _press_land(pos: Vector2) -> bool:
	match _tool(pos):
		"in", "out":
			_zoom_at(_area().get_center(), 1.5 if _tool(pos) == "in" else 1.0 / 1.5)
			return true
		"me":
			look(Vector2(h.world.hero_pos.x, h.world.hero_pos.z), maxf(_zoom, 2.5))
			return true
	if Look.cel() and h._tap(_mini_rect()).has_point(pos):
		Mini.step()
		return true
	if not _area().has_point(pos):
		return _key_rect().has_point(pos)
	var best := 30.0
	var hit := ""
	for m in h.world.travel.markers():
		var d := pos.distance_to(_map_point(m.pos.x, m.pos.y))
		if d < best:
			best = d
			hit = m.id
	if hit == "":
		if HallGate.tap(h, pos, _map_point) or notes != null and notes.press(pos):
			return true
		var at := _place_at(pos)
		if Mini.pin != Vector2.INF and _map_point(Mini.pin.x, Mini.pin.y).distance_to(pos) < 22.0:
			Mini.pin = Vector2.INF
		elif LandMap.bounds().grow(-6.0).has_point(at):
			Mini.pin = at
		return true
	var why: String = h.world.travel.request(hit)
	h._close()
	if why != "":
		Run.captions.append(why)
	return true


func _draw_unstuck() -> void:
	h._close_button(h._close_rect())
	var r := _unstuck_rect()
	h._box(r)
	h._text("UNSTUCK", r.get_center() + Vector2(0, 8), 22, Color.WHITE)
	var q := _quality_rect()
	h._box(q)
	h._text("SETTINGS" if h.desk() != null else "QUALITY: %s" % ("SMOOTH" if Run.quality_smooth() else Run.quality_choice().to_upper()), q.get_center() + Vector2(0, 7), 20, Color.WHITE)
	# Which compressed texture formats this GPU has (web only; nothing elsewhere), for debugging only (--debug, ?debug).
	var gpu := Run.gpu_textures() if debug() else ""
	if gpu != "":
		# Two 18 px lines, right-aligned under the X (clear of the land map, which ends left of them).
		var pr := h._panel()
		var parts := gpu.split(": ")
		for i in parts.size():
			var line: String = parts[i] + (":" if i < parts.size() - 1 else "")
			var lw: float = h.text_width(line, 18)
			h._text(line, Vector2(pr.end.x - 24.0 - lw, pr.position.y + 118.0 + 24.0 * i), 18, Color(1, 1, 1, 0.85), false)


## The sheet and the picture lie on layers of their own behind the HUD, so that the picture can be cut to its frame
## however close it is looked at; the HUD writes over them.
func _lay(s: Vector2) -> void:
	if _back == null:
		_back = Control.new()
		_back.show_behind_parent = true
		_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cut = Control.new()
		_cut.clip_contents = true
		_cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_back.add_child(_cut)
		_back.draw.connect(_draw_back)
		_cut.draw.connect(_draw_cut)
		h.add_child(_back)
	_back.visible = true
	_back.size = s
	_cut.position = _area().position
	_cut.size = _area().size
	_back.queue_redraw()
	_cut.queue_redraw()


## The screen was closed: the layers go.
func closed() -> void:
	_fingers.clear()
	if notes != null:
		notes.closed()
	if _back != null:
		_back.hide()  # at once: its shapes may be let go before the frame ends
		_back.queue_free()
		_back = null
		_cut = null


func _draw_back() -> void:
	var p := h._panel()
	_back.draw_rect(h._whole(), Color(InkUi.INK, 0.5 if Look.cel() else 0.78))
	if Look.cel():
		InkUi.slip(_back, p)
		InkUi.rod(_back, p.position + Vector2(0, 2), p.size.x)
	else:
		_back.draw_rect(p, Color(0.09, 0.08, 0.08, 0.97))
		_back.draw_rect(_area(), LandMap.PAPER)


func _draw_cut() -> void:
	var w := h.world
	var b := LandMap.bounds()
	var k := _k()
	var o := -_area().position
	var at := func(q: Vector2) -> Vector2: return _map_point(q.x, q.y) + o
	_cut.draw_texture_rect(LandMap.tex, Rect2(at.call(b.position), b.size * k), false)
	if LandMap.done() and ResourceLoader.exists("res://scripts/land_map_ink.gd"):
		var ink: GDScript = load("res://scripts/land_map_ink.gd")
		_cut.draw_mesh(ink.built(), null, Transform2D(0.0, Vector2(k, k), 0.0, at.call(Vector2.ZERO)))
		_cut.draw_mesh(ink.signs(), null, Transform2D(0.0, Vector2(k, k), 0.0, at.call(Vector2.ZERO)))
	if notes != null:
		notes.under(_cut, at)
	if w is Overworld:
		for q: Array in Mini.land(w):
			var r := Rect2(at.call(q[0]), Vector2.ONE * 20.0 * k)
			_cut.draw_rect(r, Color(q[1], 0.45))
			_cut.draw_rect(r, InkUi.INK, false, 1.5)


## A name on the picture, unless one written before it is in the way.
func _word(text: String, at: Vector2, px: int, col := InkUi.INK) -> void:
	var half := h.text_width(text, px) * 0.5
	var a := _area()
	if not a.has_point(at):
		return
	at.x = clampf(at.x, a.position.x + half + 3.0, maxf(a.position.x + half + 3.0, a.end.x - half - 3.0))  # none runs out over the key
	var room := Rect2(at.x - half, at.y - px * 0.8, half * 2.0, px)
	if _taken.any(func(r: Rect2) -> bool: return r.intersects(room)):
		return
	_taken.append(room)
	if h._paper:
		# A breath of bare paper behind the ink, so that a name reads over roads and trees.
		var f := LookUi.font(h._font, px)
		if not Look.lean():
			var wide := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			h.draw_string_outline(f, at - Vector2(wide * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(LandMap.PAPER, 0.75))
		InkUi.words(h, h._font, text, at, px, col, -1.0, true)
	else:
		h._text(text, at, px, Color.WHITE)


func _draw_land(s: Vector2) -> void:
	var w := h.world
	var here := Vector2(w.hero_pos.x, w.hero_pos.z)
	if w is Overworld:
		LandMap.work(here, 14.0, h.get_process_delta_time())
	else:
		LandMap.finish()  # the pin's stand-in world: the same picture every time
	if _mid == Vector2.INF:
		look(LandMap.bounds().get_center(), 1.0)
	else:
		look(_mid, _zoom)
	if notes == null and Look.cel() and w.get("survey") != null:
		notes = load("res://scripts/map_notes.gd").new(self)
	_lay(s)
	h._paper = Look.cel()
	var p := h._panel()
	h._text("THE LAND", p.position + Vector2(28, 60), 38, GOLD, false)
	var hint := _hint(238.0 if h._paper else 200.0)
	h._text(Look.tap("Tap a ringed place to travel, open land to plant a flag"), hint[0], 18, Color(1, 1, 1, 0.6), true, hint[1])
	_draw_unstuck()
	var a := _area()
	var pen: Variant = h._part("mini")
	pen.begin_marks()
	var words: Array = []
	var small: Array = []
	var seen := {"player": 0, "mate": 0, "foe": 0}
	if w is Overworld:
		if _zoom >= 2.0:
			for pl: Dictionary in Land.PLACES:
				if pl.type in ["smith", "store", "station", "task", "board"]:
					_put(pen, "work", pl.pos, Mini.WORK, 0.9)
					if _zoom >= 3.5:
						small.append([pl.label, pl.pos, 20.0, 13, InkUi.INK])
		for q: Array in Mini.land(w):
			if q[2] != "":
				words.append([q[2], q[0] + Vector2(10, 10), 14.0 * _k(), 15, InkUi.INK])
		for m: Array in Mini.about(w, Mini.REACH):
			if seen.has(m[0]):
				seen[m[0]] += 1
			if _zoom >= 2.0 and m[0] != "growth" or m[0] in ["foe", "boss", "player", "mate"]:
				_put(pen, m[0], m[1], m[2], 0.75 + 0.1 * _zoom)
			if m[0] == "mate" or (m[0] == "player" and _zoom >= 2.0):
				words.append([String(m[3]).get_slice("  Lv", 0), m[1], 20.0, 14, InkUi.INK])
	var gate := _map_point(Land.TOWER.x, Land.TOWER.y)
	if a.has_point(gate):
		pen.shape(gate, [Vector2(-7, 9), Vector2(-4, -13), Vector2(0, -19), Vector2(4, -13), Vector2(7, 9)], 1.0, 0.0, InkUi.INK)
	words.append(["The Ashgrave", Land.TOWER, 24.0, 16, Color("#A8341F")])
	for m in w.travel.markers():
		var c := _map_point(m.pos.x, m.pos.y)
		if a.grow(-10.0).has_point(c):
			pen.dot(c, 11.0, InkUi.INK)
			pen.dot(c, 9.0, InkUi.PAPER)
			pen.dot(c, 6.5, InkUi.RED if m.ok else Color("#8C857A"))
		words.append([m.label, m.pos, 25.0, 15, Color("#A8341F") if m.ok else InkUi.INK])
	if w.get("elflamps") != null:
		w.elflamps.marks(pen, a, _map_point)
	if w.get("survey") != null:
		w.survey.marks(pen, a.grow(-8.0), _map_point)
	# A race's marks still to take (nab_race.gd).
	for race_at: Vector2 in w.get_meta("race_marks", []) + w.get_meta("hunt_marks", []):
		var rc := _map_point(race_at.x, race_at.y)
		if a.has_point(rc):
			pen.dot(rc, 9.0, InkUi.INK)
			pen.dot(rc, 7.0, InkUi.RED)
			pen.dot(rc, 2.6, InkUi.PAPER)
	# The ember trail (overworld_guide.gd): dots along the way, and a ring on the spot the story leans toward.
	var gd: Variant = w.get("guide")
	var goal := ""
	if gd != null:
		var pts: PackedVector2Array = gd.map_route()
		var gap := 13.0 / _k()
		var left := gap
		for i in pts.size() - 1:
			var seg := pts[i].distance_to(pts[i + 1])
			while left < seg:
				_put(pen, "trail", pts[i].lerp(pts[i + 1], left / seg), Mini.EMBER, 0.55)
				left += gap
			left -= seg
		if pts.size() > 1:
			goal = str(gd.current().label)
			_put(pen, "trail", pts[-1], Mini.EMBER, 1.3 + 0.15 * sin(h._clock * 3.0))
			words.append([goal, pts[-1], -14.0, 15, Color("#A8341F")])
	if Mini.pin != Vector2.INF and a.grow(-8.0).has_point(_map_point(Mini.pin.x, Mini.pin.y)):
		pen.flag(_map_point(Mini.pin.x, Mini.pin.y), 1.3)
	var me := _map_point(here.x, here.y)
	if a.has_point(me):
		pen.dot(me, 15.0 + 2.0 * sin(h._clock * 4.0), Color(InkUi.RED, 0.28))
		pen.me(me, -float(w.get("hero_yaw") if w.get("hero_yaw") != null else 0.0), 1.15)
	_draw_key(pen, seen, goal)
	pen.end_marks(h)
	if w is Overworld:
		HallGate.draw_marks(h, _map_point)
	_taken.clear()
	var names := LandMap.names()
	for id: String in names:
		var at := _map_point(names[id].x, names[id].y)
		_word(Land.BIOMES[id].name, at, 22)
		var foe: String = Land.BIOMES[id].get("foe", "")
		if foe == "":
			continue
		_word("%s, level %d" % [Land.FOES[foe].name, int(Land.FOES[foe].level)], at + Vector2(0, 17), 14, Color(InkUi.INK, 0.8))
		if w.get("booky") != null and Land.HEAL.has(id):
			var lv := int(Land.booky.get(id, 0))
			_word(Land.BOOKY_NAMES[lv], at + Vector2(0, 33), 13, Color("#A8341F").lerp(Color("#1B6B48"), lv / 3.0))
			if w.booky.slipping(id):
				_word("getting booky again", at + Vector2(0, 48), 13, Color("#A8341F"))
	_word("Saltcote", _map_point(Land.SALT.x, Land.SALT.y - 39.0), 19)
	for q: Array in LandMap.WATERS:
		_word(q[0], _map_point(q[1].x, q[1].y), 16, InkUi.NAVY)
	for q: Array in words + small:
		_word(q[0], _map_point(q[1].x, q[1].y) + Vector2(0, q[2]), q[3], q[4])
	if _zoom >= 2.0 and _zoom < 3.5:
		for d in Land.DISTRICTS:
			_word(d[0], _map_point(d[1], d[2]), 14, Color(InkUi.INK, 0.75))
	if notes != null:
		notes.over(_word)
	for t: Array in _tools():
		if Look.cel():
			InkUi.seal(h, t[1], 23.0, {"in": "plus", "out": "minus", "me": "here"}[t[0]])
		else:
			h.draw_circle(t[1], 23.0, InkUi.INK)
			h._text({"in": "+", "out": "-", "me": "ME"}[t[0]], t[1] + Vector2(0, 7), 20, Color.WHITE)


func _put(pen: Variant, kind: String, p: Vector2, col: Color, k: float) -> void:
	var at := _map_point(p.x, p.y)
	if _area().grow(-8.0).has_point(at):
		pen.mark(kind, at, col, k)


## What the marks mean, with how many are about, beside the picture; and the corner map's button at its foot.
func _draw_key(pen: Variant, seen: Dictionary, goal: String) -> void:
	var r := _key_rect()
	var x := r.position.x + 16.0
	var y := r.position.y + 16.0
	var rows: Array = [["me", "You", Color.WHITE], ["travel", "Travel here", InkUi.RED], ["trail", goal if goal != "" else "The story", Mini.EMBER],
		["flag", "Your flag", InkUi.RED], ["ask", "Has a quest", Mini.FOLK], ["work", "Shop or bench", Mini.WORK],
		["player", "Players near: %d" % seen.player, Mini.PLAYER], ["foe", "Foes near: %d" % seen.foe, Mini.FOE]]
	if h.world.get("raid") != null:
		rows.insert(7, ["mate", "Clan: %d" % seen.mate, Mini.MATE])
	if h.world.get("elflamps") != null and h.world.elflamps.begun():
		rows.append(["trail", "Elflamp, lit", InkUi.JADE])
	if h.world.get("survey") != null:
		rows.append(["post", "Survey posts: %d of %d" % [h.world.survey.count(), h.world.survey.POSTS.size()], InkUi.RED])
	for row: Array in rows:
		var at := Vector2(x, y)
		match row[0]:
			"post": h.world.survey.post_mark(pen, at, false)
			"me": pen.me(at, 0.0)
			"travel":
				pen.dot(at, 10.0, InkUi.INK)
				pen.dot(at, 8.2, InkUi.PAPER)
				pen.dot(at, 6.0, InkUi.RED)
			"flag": pen.flag(at + Vector2(-4, 7), 1.0)
			_: pen.mark(row[0], at, row[2])
		h._text(row[1], at + Vector2(20, 6), 17, Color.WHITE, false, r.size.x - 40.0)
		y += 34.0
	h._text(Look.tap("Drag to move, pinch to look closer") if Look.touch() else "LB and RB look closer" if Look.pad() else "Drag to move, wheel to look closer", Vector2(r.position.x + 6, y + 10), 13, Color(1, 1, 1, 0.6), false, r.size.x - 8)
	if slow_chip() and y + 124.0 < _mini_rect().position.y - 60.0:
		for i in CHIP_TIP.size():
			h._text(CHIP_TIP[i], Vector2(r.position.x + 6, y + 40.0 + 17.0 * i), 13, Color(1, 1, 1, 0.8), false, r.size.x - 8)
	if Look.cel():
		var m := _mini_rect()
		h._box(m)
		h._text("CORNER MAP: %s%s" % [Mini.size_name().to_upper(), "" if Look.touch() or Look.pad() else "  (V)"], m.get_center() + Vector2(-4, 6), 15, Color.WHITE, true, m.size.x - 60)


func draw(s: Vector2) -> void:
	var world := h.world
	if world.is_land:
		_draw_land(s)
		return
	closed()
	if world.has_method("draw_map"):
		world.draw_map(h, h._shade(s))  # a dungeon hall draws its own floor
		_draw_unstuck()
		return
	var p := h._shade(s)
	h._text("THE TOWER", p.position + Vector2(28, 60), 38, GOLD, false)
	var hint := _hint(262.0 if h._paper else 220.0)
	h._text(Look.tap("Tap to close"), hint[0], 18, Color(1, 1, 1, 0.6), true, hint[1])
	_draw_unstuck()

	for t in range(1, Run.FLOORS + 1):
		var r := Rect2(p.position.x + 28, p.end.y - 40 - t * 92.0, 250, 80)
		var open_tier := t <= Quests.top_stair()
		h._box(r, t == world.tier)
		h._text("%d. %s" % [t, Tiers.THEMES[t].name] if open_tier else "Sealed", r.position + Vector2(16, 34), 20, GOLD if open_tier else Color(1, 1, 1, 0.4), false)
		var note := "Opens with the quest A Keeper" if t == Run.FLOORS and not open_tier and int(Run.data.unlocked) >= t else "Guardian slain" if Run.data.slain.has("t%d_guardian" % t) else ("You are here" if t == world.tier else "")
		if Run.data.relics.has(t) or Run.data.relics.has(float(t)):
			note += "   Relic found"
		h._text(note.strip_edges(), r.position + Vector2(16, 62), 14, Color(1, 1, 1, 0.7), false)

	var area := Rect2(p.position.x + 320, p.position.y + 90, p.size.x - 360, p.size.y - 130)
	var bounds: Rect2 = world.rects[0]
	for r2 in world.rects:
		bounds = bounds.merge(r2)
	var k := minf(area.size.x / bounds.size.x, area.size.y / bounds.size.y)
	var off := area.get_center() - bounds.get_center() * k
	for r2 in world.rects:
		h.draw_rect(Rect2((r2 as Rect2).position * k + off, (r2 as Rect2).size * k), Color(0.35, 0.32, 0.3))
	for e in world.ents:
		var c := Vector2(e.pos.x, e.pos.z) * k + off
		match e.type:
			"foe": h._diamond(c, 9.0 if e.kind == "guardian" else 6.0, TOWER_COLORS[e.kind])
			"smith": h.draw_circle(c, 7.0, Color(1.0, 0.8, 0.3))
			"chest": h.draw_rect(Rect2(c - Vector2(6, 5), Vector2(12, 10)), Color(0.9, 0.7, 0.2))
			"relic": h._diamond(c, 6.0, Color(0.6, 0.9, 1.0))
			"brazier": h.draw_circle(c, 5.0, Color(1.0, 0.5, 0.15))
			"exit", "entry": h.draw_rect(Rect2(c - Vector2(12, 3), Vector2(24, 6)), GOLD)
	var hp := Vector2(world.hero_pos.x, world.hero_pos.z) * k + off
	if h._paper:
		h.draw_circle(hp, 11.0, Color("#0D0F1A"))
	h.draw_circle(hp, 7.0 + sin(h._clock * 5.0), Color.WHITE)
	var ly := p.end.y - 26
	h._text("Gold bar: stair or gate    Red: guardian    Orange: elite    Gold box: chest    Gold dot: smith    Blue: relic    White: you", Vector2(area.get_center().x, ly), 15, Color(1, 1, 1, 0.65), true, area.size.x)

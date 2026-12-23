extends Control
## The tell of a hall's wind (dungeon_crossing.gd), drawn as a foe's blow is in the duel (duel_read.gd): a brush stroke in
## the way to answer that fills while the gust gathers, is full, white and pulsing once the window is open, with a blood
## core in its perfect part; after it, a word on the answer. With arrows off (the pause menu) only the word is drawn: the
## paper strips and the ting are the tell, as a foe's body is in a duel.

const Read := preload("res://scripts/duel_read.gd")
const LEN := 210.0
const WIDE := 24.0

var dg
var _t := {}
var _word := ""
var _good := false
var _age := 9.0
var _flash := 0.0
var _clock := 0.0
var _drawn := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## `letter`: the answering swipe, "" for a brace (a ring that closes). `left`, `total`, `win`, `perf` in seconds.
func show_tell(letter: String, left: float, total: float, win: float, perf: float) -> void:
	var was_open: bool = _t.get("open", false)
	_t = {"l": letter, "left": left, "total": total, "win": win, "perf": perf, "open": left <= win}
	if _t.open and not was_open:
		_flash = 1.0


func hide_tell() -> void:
	_t = {}


func say(word: String, good: bool) -> void:
	_word = word
	_good = good
	_age = 0.0


func _process(dt: float) -> void:
	_clock += dt
	_age += dt
	_flash = maxf(_flash - dt * 5.0, 0.0)
	var busy := not _t.is_empty() or _age < 1.1
	if busy or _drawn:
		queue_redraw()  # once more after the last, to wipe it
	_drawn = busy


func _centre() -> Vector2:
	var p: Vector3 = dg.hero_pos + Vector3(0, 2.7, 0)
	if dg.cam.is_position_behind(p):
		return size * Vector2(0.5, 0.35)
	var c: Vector2 = dg.cam.unproject_position(p)
	return Vector2(clampf(c.x, LEN, size.x - LEN), clampf(c.y, 110.0, size.y * 0.5))


func _draw() -> void:
	if dg.duel != null or dg.hud.screen != "":
		return
	var c := _centre()
	if not _t.is_empty() and Run.data.assist:
		var fill := clampf((float(_t.total) - float(_t.left)) / maxf(float(_t.total) - float(_t.win), 0.01), 0.0, 1.0)
		if _t.l == "":
			_ring(c, fill)
		else:
			_stroke(c, fill)
	if _age < 1.1:
		var a := clampf((1.1 - _age) / 0.35, 0.0, 1.0)
		var f: Font = dg.hud._font
		var from := c + Vector2(-f.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x * 0.5, 74)
		draw_string_outline(f, from, _word, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color(0, 0, 0, a * 0.8))
		draw_string(f, from, _word, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(Read.BONE if _good else Color(1.0, 0.55, 0.42), a))


func _stroke(c: Vector2, fill: float) -> void:
	var d: Vector2 = Read.DIRS[_t.l]
	var tail := c - d * LEN * 0.5
	var tip := c + d * LEN * 0.5
	if not _t.open:
		Read.brush(self, tail, tip, WIDE, Color(Read.INK, 0.35), 0.0)
		Read.brush(self, tail, tail.lerp(tip, maxf(fill, 0.08)), WIDE * 0.8, Color(Read.BONE, 0.45 + 0.4 * fill))
		return
	var pulse := 0.5 + 0.5 * sin(_clock * 30.0)
	Read.brush(self, tail - d * 12.0 * _flash, tip + d * 30.0 * _flash, WIDE * (1.15 + 0.25 * _flash), Read.BONE.lerp(Color.WHITE, 0.5 * pulse))
	if float(_t.left) <= float(_t.perf):
		Read.brush(self, tail.lerp(tip, 0.15), tail.lerp(tip, 0.8), WIDE * 0.35, Read.BLOOD, 0.0)
	if _flash > 0.0:
		draw_arc(c, 40.0 + 140.0 * (1.0 - _flash), 0, TAU, 48, Color(Read.BONE, _flash), 4.0, true)


func _ring(c: Vector2, fill: float) -> void:
	var r := lerpf(95.0, 34.0, fill)
	draw_arc(c, r, 0, TAU, 48, Color(Read.INK, 0.8), 11.0, true)
	draw_arc(c, r, 0, TAU, 48, Read.EMBER if _t.open else Color(Read.BONE, 0.5 + 0.4 * fill), 6.0, true)
	draw_arc(c, 34.0, 0, TAU, 48, Color(Read.BONE, 0.7), 2.0, true)

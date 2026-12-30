extends RefCounted

## A conversation on the HUD (world_hud.gd, screen "talk"): the speaker's lines one tap at a time, then the choices.
## The conversation itself is the HUD's `_talk` ({name, lines, choices, i}).

const Look := preload("res://scripts/look.gd")
const GOLD := Color(1.0, 0.84, 0.55)

var h: WorldHud
## The wrapped rows of the line on show (rebuilt when the line or the screen size changes, never per frame).
var _rows: Array = []
var _rows_i := -1
var _rows_size := Vector2.ZERO
const SURE := 0.6  # seconds the answers stand before a key gives one, so a key pressed to read on does not
var _mark := 0  # the answer the keys would give
var _since := 0.0
var _knock := -9.0  # when a key last closed a conversation, or was held off for having come too soon after


func _init(hud: WorldHud) -> void:
	h = hud


## A new conversation, or new lines in this one: lay the rows out again.
func forget() -> void:
	_rows_i = -1
	_mark = 0
	_since = h._clock


## As tall as what is being said wants, so that the two who are talking can be seen; full height for the answers.
func panel() -> Rect2:
	var talk := h._talk
	var tall := 320.0
	if Look.cel() and not talk.is_empty() and not (int(talk.i) >= (talk.lines as Array).size() - 1 and not (talk.choices as Array).is_empty()):
		_lay()
		tall = clampf(116.0 + _rows.size() * 30.0, 176.0, 320.0)
	return Rect2(110, h.size.y - 26 - tall, h.size.x - 220, tall)


func _lay() -> void:
	var talk := h._talk
	if _rows_i != int(talk.i) or _rows_size != h.size:
		_rows_size = h.size
		_rows_i = int(talk.i)
		var answers: bool = _rows_i >= (talk.lines as Array).size() - 1 and not (talk.choices as Array).is_empty()
		_rows = h._wrap(talk.lines[_rows_i], 22, h.size.x - 280.0 - (480.0 if answers else 0.0))


func choice_rect(i: int) -> Rect2:
	var p := panel()
	return Rect2(p.end.x - 470, p.position.y + 62 + i * 84.0, 450, 76)


## Width of the dialogue text: the whole box, or the left part when choices stand on the right.
func text_width(with_choices: bool) -> float:
	return h.size.x - 280.0 - (480.0 if with_choices else 0.0)


## Whether a press of E opens a conversation: not while it is only the end of tapping through the last one, which would open
## the same person's next offer and take it on unread.
func ready() -> bool:
	if h._clock - _knock > SURE:
		return true
	_knock = h._clock
	return false


## Keys: E, Space or Enter go on, or give the marked answer; the arrows, W and S move the mark; 1 to 9 give an answer.
func key(code: Key) -> bool:
	var talk := h._talk
	var n: int = (talk.choices as Array).size() if int(talk.i) >= (talk.lines as Array).size() - 1 else 0
	if code in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		if n == 0:
			_since = h._clock
			_knock = h._clock
			press(panel().get_center())
		elif h._clock - _since > SURE:
			_knock = h._clock
			press(choice_rect(clampi(_mark, 0, n - 1)).get_center())
		else:
			_since = h._clock  # tapping through: no answer is given until the tapping stops
		return true
	if n > 0 and code in [KEY_UP, KEY_W, KEY_DOWN, KEY_S]:
		_mark = posmod(_mark + (1 if code in [KEY_DOWN, KEY_S] else -1), n)
		return true
	if n > 0 and code >= KEY_1 and code < KEY_1 + n:
		press(choice_rect(code - KEY_1).get_center())
		return true
	return false


func press(pos: Vector2) -> void:
	var talk := h._talk
	var last: bool = int(talk.i) >= (talk.lines as Array).size() - 1
	if not last:
		talk.i = int(talk.i) + 1
		return
	var choices: Array = talk.choices
	if choices.is_empty():
		h._close()
		return
	for i in choices.size():
		if choice_rect(i).has_point(pos):
			var action: String = choices[i][1]
			if action.begins_with("pvp:"):
				h._close()
				h.world.pvp_answer(action)
			elif action == "shop":
				h.open("shop")
			elif action.begins_with("stair:"):
				h._close()
				h.world.interaction.climb(int(action.get_slice(":", 1)))
			elif action == "bye":
				h._close()
			else:
				var more: Array = h.world.survey.answer(action) if action.begins_with("survey:") else Quests.act(action)
				if more.is_empty():
					h._close()
				else:
					h._talk = {"name": talk.name, "lines": more, "choices": [], "i": 0}
					forget()
				h.world.refresh_hero()
			return


func draw(s: Vector2) -> void:
	h.explore.draw_near_names()
	var talk := h._talk
	var p := panel()
	if Look.cel():
		h._sheet(p)
	else:
		h._box(p)
	h._text(talk.name, p.position + Vector2(24, 40), 26, GOLD, false)
	var lines: Array = talk.lines
	var last: bool = int(talk.i) >= lines.size() - 1
	var choices: Array = talk.choices if last else []
	_lay()
	var y := p.position.y + 82.0
	for row in _rows:
		h._text(row, Vector2(p.position.x + 24, y), 22, Color(1, 0.96, 0.9), false)
		y += 30.0
	for i in choices.size():
		var cr := choice_rect(i)
		h._box(cr, true)
		if i == _mark and not Look.touch() and not Look.pad():
			h._text("›", Vector2(cr.position.x - 14, cr.get_center().y + 9), 30, GOLD)
		h._text(choices[i][0], cr.get_center() + Vector2(0, 7), 19, Color.WHITE, true, cr.size.x - 24)
	if choices.is_empty():
		var go := "Tap to continue" if not last else "Tap to close"
		h._text(Look.tap(go) if Look.touch() or Look.pad() else "Click or E to continue" if not last else "Click or E to close", Vector2(p.end.x - 125, p.end.y - 16), 17, Color(1, 1, 1, 0.84 + 0.13 * sin(h._clock * 4.0)))

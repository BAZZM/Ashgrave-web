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


func _init(hud: WorldHud) -> void:
	h = hud


## A new conversation, or new lines in this one: lay the rows out again.
func forget() -> void:
	_rows_i = -1


func panel() -> Rect2:
	return Rect2(110, h.size.y - 346, h.size.x - 220, 320)


func choice_rect(i: int) -> Rect2:
	var p := panel()
	return Rect2(p.end.x - 470, p.position.y + 62 + i * 84.0, 450, 76)


## Width of the dialogue text: the whole box, or the left part when choices stand on the right.
func text_width(with_choices: bool) -> float:
	return panel().size.x - 60.0 - (480.0 if with_choices else 0.0)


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
			elif action == "bye":
				h._close()
			else:
				var more := Quests.act(action)
				if more.is_empty():
					h._close()
				else:
					h._talk = {"name": talk.name, "lines": more, "choices": [], "i": 0}
					_rows_i = -1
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
	if _rows_i != int(talk.i) or _rows_size != h.size:
		_rows_size = h.size
		_rows_i = int(talk.i)
		_rows = h._wrap(lines[_rows_i], 22, text_width(not choices.is_empty()))
	var y := p.position.y + 82.0
	for row in _rows:
		h._text(row, Vector2(p.position.x + 24, y), 22, Color(1, 0.96, 0.9), false)
		y += 30.0
	for i in choices.size():
		var cr := choice_rect(i)
		h._box(cr, true)
		h._text(choices[i][0], cr.get_center() + Vector2(0, 7), 19, Color.WHITE, true, cr.size.x - 24)
	if choices.is_empty():
		h._text(Look.tap("Tap to continue" if not last else "Tap to close"), Vector2(p.end.x - 110, p.end.y - 16), 17, Color(1, 1, 1, 0.84 + 0.13 * sin(h._clock * 4.0)))

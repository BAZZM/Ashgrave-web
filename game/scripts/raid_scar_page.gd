extends RefCounted

## The scar map on screen (raid_scar.gd is what it knows): the camp as it stood when the horn blew, north up, with what happened
## numbered on it in order, the same numbers told beside it in a line each, and at the foot the one thing to do about it. Shown before
## the written report of a raid that left a mark (raid.gd), and again from the clan's page.

const Clan := preload("res://scripts/clan.gd")
const Scar := preload("res://scripts/raid_scar.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const Look := preload("res://scripts/look.gd")
const INK := InkUi.INK
const GONE := Color("#A8341F")
const DIM := Color("#5A5348")

## raid.gd holds this, so this only knows of it: two that hold each other are never let go.
var raid: RefCounted:
	get: return _raid.get_ref()
var _raid: WeakRef
var on := false
var _ink: RefCounted  # the map's picture (land/scar_ink.gd)


func _init(owner_raid: RefCounted) -> void:
	_raid = weakref(owner_raid)


func _st() -> Dictionary:
	return raid.ow.clans().state()


func _left(h: Node) -> Rect2:
	var tall := minf(h.size.y - 100.0, 600.0)
	return Rect2((h.size.x - 1010.0) * 0.5, (h.size.y - tall) * 0.5, 600, tall)


func _right(h: Node) -> Rect2:
	var l := _left(h)
	return Rect2(l.end.x + 30, l.position.y, 380, l.size.y - 76)


func _choice(h: Node, i: int) -> Rect2:
	var r := _right(h)
	return Rect2(r.position.x + 18, r.end.y - 142 + i * 62, r.size.x - 36, 54)


func _shut(h: Node) -> Rect2:
	var r := _right(h)
	return Rect2(r.position.x + 20, r.end.y + 16, r.size.x - 40, 58)


## True when the event was the map's own.
func input(h: Node, event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_1, KEY_2]:
			_pick(event.keycode - KEY_1)
			return true
		if event.keycode in [KEY_E, KEY_ESCAPE, KEY_ENTER, KEY_SPACE]:
			_close()
			return true
	if event is InputEventScreenTouch and event.pressed:
		for i in 2:
			if h._tap(_choice(h, i)).has_point(event.position):
				_pick(i)
				return true
		if h._tap(_shut(h)).has_point(event.position):
			_close()
		return true
	return false


func _close() -> void:
	on = false
	Sfx.ui("ui_close")


func _pick(i: int) -> void:
	var all := Scar.choices(raid.scar, _st())
	if i < all.size():
		Scar.pin(raid.scar, all[i])
		raid.keep_scar()
		Sfx.ui("ui_open")


func draw(h: Node) -> void:
	var pen: Variant = h._part("clan")
	var r: Dictionary = raid.scar
	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(INK, 0.35))
	var l := _left(h)
	pen._paper(l)
	pen._title("What they did", l.position + Vector2(34, 62), 36, 330, GONE, false)
	pen._ink("They came from the %s." % r.from, l.position + Vector2(34, 90), 17, DIM, false)
	var story := Scar.story(r, raid.ow.clans().words)
	_draw_map(h, pen, Rect2(l.position + Vector2(30, 106), l.size - Vector2(60, 134)), r, story)
	var o := _right(h)
	InkUi.slip(h, o, 5)
	var y := o.position.y + 40
	for i in story.size():
		var s: Dictionary = story[i]
		_number(h, pen, Vector2(o.position.x + 34, y - 6), i + 1)
		pen._ink(s.head, Vector2(o.position.x + 60, y), 18, GONE, false, o.size.x - 140)
		pen._ink(Scar.clock(s.t), Vector2(o.end.x - 62, y), 16, DIM, false)
		y += 23
		for row: String in h._wrap(s.text, 17, o.size.x - 84):
			pen._ink(row, Vector2(o.position.x + 60, y), 17, INK, false)
			y += 22
		y += 12
	var all := Scar.choices(r, _st())
	pen._ink("PIN ONE" if all.size() > 1 else "PIN IT" if all.size() == 1 else "Nothing here is left to mend or follow.", Vector2(o.position.x + 24, o.end.y - 154), 15, DIM, false)
	for i in all.size():
		var mine: bool = r.pin.get("what", "") == all[i].what
		pen._button(_choice(h, i), ("%s  (pinned)" % all[i].words) if mine else ("%d   %s" % [i + 1, all[i].words] if not Look.touch() else all[i].words), mine, 18)
	pen._button(_shut(h), "THE REPORT" if not raid.report.is_empty() else "CLOSE", true, 22)


func _number(h: Node, pen: Variant, at: Vector2, n: int) -> void:
	h.draw_circle(at, 14.0, INK)
	h.draw_circle(at, 12.0, GONE)
	pen._ink(str(n), at + Vector2(0, 6), 17, InkUi.PAPER)


## The ground and the ink are land/scar_ink.gd's; the words, the numbers and the pin go over them. All it says of the raid is in the record.
func _draw_map(h: Node, pen: Variant, box: Rect2, r: Dictionary, story: Array) -> void:
	if _ink == null:
		_ink = (load("res://land/scar_ink.gd") as GDScript).new()
	if _ink.draw(h, box, r):
		h.queue_redraw()
	var off: Vector2 = _ink.off
	var k: float = _ink.k
	var mid: Vector2 = off + Scar._mid(r) * k
	for key: String in r.plan.walls:
		var line := Scar.line_of(key)
		var c: Vector2 = off + (line[0] + line[1]) * 0.5 * k
		_word(h, pen, "gate", c + (c - mid).normalized() * 24.0 + Vector2(0, 5))
		break  # the gate is the first
	_word(h, pen, "vault", off + Vector2(r.plan.vault[0], r.plan.vault[1]) * k + Vector2(0, 24))
	for s: Dictionary in r.sacks:
		if s.end == "gone" and not s.way.is_empty():
			pen._ink("?", off + Vector2(s.way[-1][0], s.way[-1][1]) * k + Vector2(0, 7), 20, GONE)
	var used: Array = []
	for i in story.size():
		var at := off + Vector2(story[i].x, story[i].z) * k + Vector2(26, -10)
		while used.any(func(u: Vector2) -> bool: return u.distance_to(at) < 28.0):
			at.x += 28.0
		used.append(at)
		_number(h, pen, at, i + 1)
	var n := box.position + Vector2(box.size.x - 24, 30)
	h.draw_circle(n, 17.0, Color(InkUi.PAPER, 0.8))
	InkUi.ring(h, n, 17.0, INK)
	h.draw_colored_polygon(PackedVector2Array([n + Vector2(0, -25), n + Vector2(5, -12), n + Vector2(-5, -12)]), GONE)
	pen._ink("N", n + Vector2(0, 6), 16)
	if not r.pin.is_empty():
		InkUi.ring(h, off + Vector2(r.pin.x, r.pin.z) * k, 18.0, InkUi.JADE)


## A word on the painted ground, with a little paper left bare round it.
func _word(h: Node, pen: Variant, text: String, at: Vector2) -> void:
	for d: Vector2 in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
		pen._ink(text, at + d, 14, InkUi.PAPER)
	pen._ink(text, at, 14, INK)

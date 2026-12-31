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


## Everything on it is in the record, so nothing is drawn that nobody saw.
func _draw_map(h: Node, pen: Variant, box: Rect2, r: Dictionary, story: Array) -> void:
	var land := Rect2()
	for q: Array in r.plan.claims:
		var sq := Rect2(Vector2(q[0], q[1]) * Clan.SQUARE * 100.0, Vector2.ONE * Clan.SQUARE * 100.0)
		land = sq if land.size == Vector2.ZERO else land.merge(sq)
	var all := land.grow(500.0)
	for s: Dictionary in r.sacks:
		for p: Array in s.way:
			all = all.expand(Vector2(p[0], p[1]))
	all = all.grow(300.0)
	var k := minf(box.size.x / all.size.x, box.size.y / all.size.y)
	var off := box.get_center() - all.get_center() * k
	for q: Array in r.plan.claims:
		var sq := Rect2(off + Vector2(q[0], q[1]) * Clan.SQUARE * 100.0 * k, Vector2.ONE * Clan.SQUARE * 100.0 * k)
		h.draw_rect(sq, Color(Clan.CORDS[r.plan.cord], 0.16))
		h.draw_rect(sq, Color(INK, 0.35), false, 1.5)
	# The walls as they stood, and over them what was hit.
	var hit := {}
	for m: Dictionary in r.marks:
		if m.what == "wall":
			hit[m.key] = m.down
	var gate := true
	for key: String in r.plan.walls:
		var w: Array = r.plan.walls[key]
		var line := Scar.line_of(key)
		var a: Vector2 = off + line[0] * k
		var b: Vector2 = off + line[1] * k
		if hit.get(key, false) or int(w[1]) <= 0:
			for f: float in [0.12, 0.37, 0.62, 0.87]:
				h.draw_circle(a.lerp(b, f), 3.2, GONE if hit.has(key) else DIM)
		else:
			h.draw_line(a, b, INK, 9.0)
			h.draw_line(a, b, GONE if hit.has(key) else InkUi.BRASS if gate else pen.WALLS[int(w[0])][1], 5.0)
		if gate and not hit.has(key):
			pen._ink("gate", (a + b) * 0.5 + ((a + b) * 0.5 - (off + Scar._mid(r) * k)).normalized() * 20.0 + Vector2(0, 5), 14, DIM)
		gate = false
	var v := off + Vector2(r.plan.vault[0], r.plan.vault[1]) * k
	h.draw_rect(Rect2(v - Vector2(9, 7), Vector2(18, 14)), INK)
	h.draw_rect(Rect2(v - Vector2(7, 5), Vector2(14, 10)), InkUi.BRASS)
	pen._ink("vault", v + Vector2(0, 24), 14, DIM)
	InkUi.mask(h, off + Scar._mid(r) * k, 17.0, r.plan.mask)
	for s: Dictionary in r.sacks:
		_draw_way(h, pen, s, off, k)
	var used: Array = []
	for i in story.size():
		var at := off + Vector2(story[i].x, story[i].z) * k + Vector2(26, -10)
		while used.any(func(u: Vector2) -> bool: return u.distance_to(at) < 28.0):
			at.x += 28.0
		used.append(at)
		_number(h, pen, at, i + 1)
	var n := box.position + Vector2(box.size.x - 14, 18)
	h.draw_colored_polygon(PackedVector2Array([n + Vector2(0, -18), n + Vector2(7, 0), n + Vector2(-7, 0)]), INK)
	pen._ink("N", n + Vector2(0, 17), 15)
	if not r.pin.is_empty():
		h.draw_arc(off + Vector2(r.pin.x, r.pin.z) * k, 13.0, 0.0, TAU, 28, InkUi.NAVY, 4.0, true)


## A sack's trail, dashed. Where it was lost sight of there is a gap, and at the last place it was seen a mark of doubt.
func _draw_way(h: Node, pen: Variant, s: Dictionary, off: Vector2, k: float) -> void:
	var gone: bool = s.end == "gone"
	var col := GONE if gone else Color(DIM, 0.6)
	for i in range(1, s.way.size()):
		if int(s.way[i][3]) == 0:
			h.draw_dashed_line(off + Vector2(s.way[i - 1][0], s.way[i - 1][1]) * k, off + Vector2(s.way[i][0], s.way[i][1]) * k, col, 3.0, 7.0)
	if s.way.is_empty():
		return
	var end: Vector2 = off + Vector2(s.way[-1][0], s.way[-1][1]) * k
	h.draw_circle(end, 5.0, col)
	pen._ink("?" if gone else "x", end + Vector2(-13, 6), 22 if gone else 16, col)

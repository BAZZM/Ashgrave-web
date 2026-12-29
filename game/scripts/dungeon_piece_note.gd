extends "res://scripts/dungeon_piece_verb.gd"
## Something somebody wrote and left, to be read (READ, as often as one likes), and what lies about it. Data:
##   lines  two or three lines, under 90 characters each
##   look   "stand" (default: a sheet on a small stand), "none" (the props are all there is to see)
##   props  [[[width, height, depth], [dx, dy, dz], colour, turn], ...]: plain boxes in one mesh, from the note's own place.
##          The colour is one of the hall's theme, or "#RRGGBB"; the turn is about y in degrees (0)

const Dress := preload("res://scripts/dungeon_dress.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const WIDE := 620.0

var _open := false
var _age := 0.0


func setup(_dungeon, _data: Dictionary) -> void:
	var l: RefCounted = dg.build._mesher()
	var t: Dictionary = dg.build.theme
	if str(data.get("look", "stand")) == "stand":
		var lean := Basis(Vector3.RIGHT, deg_to_rad(38.0))
		l.box(Vector3(0.1, 0.95, 0.1), Vector3(0, 0.47, 0), t.wood)
		l.box(Vector3(0.55, 0.08, 0.45), Vector3(0, 0.04, 0), t.wood)
		l.box(Vector3(0.8, 0.05, 0.62), Vector3(0, 1.0, 0), Dress.shade(t.wood, 1.3), true, 0.0, lean)
		var up := lean * Vector3.FORWARD
		var at := Vector3(0, 1.035, 0.02)
		l.poly(at, Vector3.RIGHT, up, [Vector2(-0.3, -0.25), Vector2(0.31, -0.26), Vector2(0.3, 0.25), Vector2(-0.31, 0.26)], Dress.PAPER, 0.7)
		for i in 4:
			l.poly(at + Vector3.UP * 0.006, Vector3.RIGHT, up, [Vector2(-0.23, 0.14 - 0.1 * i), Vector2(0.2 - 0.09 * (i % 3), 0.15 - 0.1 * i), Vector2(0.2 - 0.09 * (i % 3), 0.175 - 0.1 * i), Vector2(-0.23, 0.17 - 0.1 * i)], Dress.INK, 0.6)
	for p: Array in data.get("props", []):
		var c := str(p[2])
		var glow := c == "light"
		l.box(Vector3(p[0][0], p[0][1], p[0][2]), Vector3(p[1][0], p[1][1], p[1][2]), Color(c) if c.begins_with("#") else t.get(c, t.wood), true, 1.0 if glow else 0.1, Basis(Vector3.UP, deg_to_rad(float(p[3]) if p.size() > 3 else 0.0)))
	l.commit(self, dg.build._look_mats())


func near_prompt() -> String:
	return "PUT BACK" if _open else "READ"


func reach() -> float:
	return 1.7


func interact() -> void:
	_show_it(not _open)
	# No seal breaks for a piece of paper: the fact alone.
	if not solved():
		print("HALL piece=%s type=note result=read" % id)
		dg.set_fact("piece:" + id)


func _show_it(on: bool) -> void:
	_open = on
	_age = 0.0
	over_on(on)
	dg.sfx.play("paper_tear", -16.0, 0.05, 1.7)


func tick(delta: float) -> void:
	_age += delta
	if _open and dg.hero_pos.distance_to(position) > 2.6:
		_show_it(false)


func draw_over(ci: Control, s: Vector2) -> void:
	var h: WorldHud = dg.hud
	var lines: Array = []
	for t in data.lines:
		lines.append_array(h._wrap(str(t), 22, WIDE - 70.0))
		lines.append("")
	lines.pop_back()
	var tall := 56.0
	for t in lines:
		tall += 29.0 if t != "" else 13.0
	var r := Rect2(roundf(s.x * 0.5 - WIDE * 0.5), roundf(s.y * 0.17 - 20.0 * (1.0 - minf(_age * 5.0, 1.0))), WIDE, tall)
	InkUi.slip(ci, r)
	var y := r.position.y + 48.0
	for t in lines:
		if t == "":
			y += 13.0
			continue
		InkUi.words(ci, h._font, t, Vector2(r.position.x + 36.0, y), 22, InkUi.INK, WIDE - 60.0)
		y += 29.0


func bot_hint() -> Dictionary:
	return {} if solved() else {"do": "use"}

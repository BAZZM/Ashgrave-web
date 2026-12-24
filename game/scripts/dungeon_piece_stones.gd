extends "res://scripts/dungeon_piece.gd"
## The ring of twelve stones round a well shaft, which keeps count: one stone, and the small lantern at its foot, burns jade for
## each fact that is on. Nothing is pressed. Data:
##   facts   the facts, one a stone, from the stone behind the hero's right shoulder round (any number, twelve here)
##   need    how many open the way down (only what is said on the way; the stairs' own `count` opens them)
##   marks   [[stone, stroke], ...], stones counted from 0: once `need` burn, these (lit or not) bear a brush stroke each,
##           with as many dots under it as its place in the list. Together they are the order of a sign lock with the clue "stones"
## What waits for them names the same facts in `opens_on` with "count".

const OUT := 3.5
const JADE := Color("#3FE0B0")

var _on := []
var _lit: Node3D


func setup(_dungeon, _data: Dictionary) -> void:
	var c := Vector2(position.x, position.z)
	for r: Rect2 in [Rect2(-3.9, -2.2, 7.8, 4.4), Rect2(-2.2, -3.9, 4.4, 7.8), Rect2(-3.2, -3.2, 6.4, 6.4)]:
		dg.plan.solids.append({"id": id, "rect": Rect2(r.position + c, r.size), "y": position.y, "h": 3.0, "on": true})
	var l: RefCounted = dg.build._mesher()
	var stone: Color = dg.build.theme.stone
	var moss: Color = dg.build.theme.pine
	# The well: a kerb of stones, and nothing in it.
	for i in 14:
		var a := TAU * i / 14.0
		var turn := Basis(Vector3.UP, -a)
		l.box(Vector3(0.5, 0.62, 1.06), Vector3(cos(a), 0, sin(a)) * 2.3 + Vector3(0, 0.31, 0), stone.darkened(0.1 + 0.08 * (i % 3)), true, 0.0, turn)
	var rim: Array = []
	for i in 14:
		rim.append(Vector2(cos(TAU * i / 14.0), sin(TAU * i / 14.0)) * 2.1)
	l.poly(Vector3(0, 0.03, 0), Vector3.RIGHT, Vector3.FORWARD, rim, Color("#05060C"), 1.0)
	for i in _count():
		var f := _frame(i)
		var tall := _tall(i)
		var lean := f.basis * Basis(Vector3.RIGHT, 0.05 * ((i * 5) % 3 - 1)) * Basis(Vector3.BACK, 0.045 * ((i * 7) % 5 - 2))
		l.box(Vector3(0.92, tall, 0.46), f.origin + Vector3(0, tall * 0.5 - 0.1, 0), stone.darkened(0.06 * (i % 4)), true, 0.0, lean)
		l.box(Vector3(0.7, 0.24, 0.4), f.origin + lean * Vector3(0.06, tall - 0.06, 0), moss.lerp(stone, 0.35), true, 0.0, lean)
		l.box(Vector3(0.96, 0.3, 0.5), f.origin + Vector3(0, 0.12, 0), moss.lerp(stone, 0.5), false, 0.0, f.basis)
		# Its lantern: a foot, an open box, a cap.
		var at := f * Vector3(0.78, 0, 0.1)
		l.box(Vector3(0.3, 0.34, 0.3), at + Vector3(0, 0.17, 0), stone.darkened(0.12), true, 0.0, f.basis)
		l.box(Vector3(0.2, 0.2, 0.2), at + Vector3(0, 0.44, 0), Color("#14151F"), false, 1.0, f.basis)
		l.box(Vector3(0.44, 0.1, 0.44), at + Vector3(0, 0.59, 0), stone.darkened(0.2), true, 0.0, f.basis)
	l.commit(self, dg.build._look_mats())
	_on = _state()
	_paint()


func _count() -> int:
	return (data.facts as Array).size()


## A stone's place, its face (+z) turned out from the well.
func _frame(i: int) -> Transform3D:
	var a := TAU * (i + 0.5) / _count()
	var out := Vector3(cos(a), 0, sin(a))
	return Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), out * OUT)


func _tall(i: int) -> float:
	return 1.75 + 0.32 * ((i * 7) % 5) / 2.0


func _state() -> Array:
	return (data.facts as Array).map(func(f): return dg.has_fact(str(f)))


## The lit ones' strokes and flames, in one mesh.
func _paint() -> void:
	if _lit != null:
		_lit.queue_free()
	_lit = Node3D.new()
	add_child(_lit)
	var l: RefCounted = dg.build._mesher()
	for i in _count():
		if not _on[i] and _mark(i) < 0:
			continue
		var f := _frame(i)
		var y := _tall(i) * 0.55
		var mark := _mark(i)
		if mark >= 0:
			var letter := str(data.marks[mark][1])
			var mi: MeshInstance3D = dg.build.mesh((load("res://scripts/dungeon_piece_verb.gd") as GDScript).stroke_mesh(), _lit, f * Vector3(0, y + 0.1, 0.28), dg.build.mat("seal"))
			# "seal" is drawn on one side, the stroke's back: turned about, with left and right changed over.
			mi.basis = (f.basis * Basis(Vector3.UP, PI) * Basis(Vector3.BACK, {"U": 0.0, "L": -PI * 0.5, "D": PI, "R": PI * 0.5}[letter])).scaled(Vector3.ONE * 0.75)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for k in mark + 1:
				l.box(Vector3(0.07, 0.07, 0.03), f * Vector3((k - mark * 0.5) * 0.13, y - 0.42, 0.27), JADE, false, 1.0, f.basis)
		if not _on[i]:
			continue
		for face: float in ([-1.0, 1.0] if mark < 0 else [-1.0]):
			# A mark of its own on each: three strokes, laid by its number.
			for k in 3:
				var w: float = [0.5, 0.42, 0.34][k]
				var slant := deg_to_rad([8.0, -62.0, 74.0][(k + i) % 3] + 11.0 * (i % 4))
				l.box(Vector3(w, 0.075, 0.03), f * Vector3(0.05 * (k - 1), y + 0.2 * (k - 1), face * 0.27), JADE, false, 1.0, f.basis * Basis(Vector3.BACK, slant))
		l.box(Vector3(0.24, 0.2, 0.24), f * Vector3(0.78, 0.44, 0.1), JADE, false, 1.0, f.basis)
	l.commit(_lit, dg.build._look_mats())
	if _on.count(true) > 0:
		dg.build.pool("stones:" + id, global_position + Vector3(0, 0.6, 0), 3.0 + 0.3 * _on.count(true), JADE)


## The place of stone `i` among the marks, -1 for none (or while too few burn).
func _mark(i: int) -> int:
	if _on.count(true) < int(data.get("need", _count())):
		return -1
	return (data.get("marks", []) as Array).find_custom(func(m): return int(m[0]) == i)


func on_event(event_name: String, _args: Dictionary) -> void:
	if event_name != "fact":
		return
	var now := _state()
	if now == _on:
		return
	_on = now
	_paint()
	var n := _on.count(true)
	var need := int(data.get("need", _count()))
	Sfx.ui("bell")
	print("HALL piece=%s type=stones result=lit lit=%d of=%d" % [id, n, _count()])
	dg.say("All %d stones burn. What they kept shut is open." % n if n == _count() else "%d stones burn. The stair below will let you by." % n if n == need else "A stone wakes above the well: %d of %d." % [n, _count()])

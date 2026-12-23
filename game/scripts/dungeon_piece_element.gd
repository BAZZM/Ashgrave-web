extends "res://scripts/dungeon_piece_verb.gd"
## A side way that only one element on the blade opens (a weapon's own, or an oil's). Each element has one use in a
## hall: frost stills water to walk on, storm wakes a dead iron gate, grave parts a veil of the dead; ember's is the
## lantern line (dungeon_piece_lantern.gd). Never on the main way: anybody can finish a hall. Data:
##   element   "frost", "storm" or "grave"
##   rect      the ground it closes, [centre x, centre z, width, depth] as in the plan (absolute). `pos` is where it is
##             touched from

## element: [the word on the prompt, what it says to another blade]
const USES := {
	"frost": ["STILL", "Black water, and no bottom to it. Only cold would hold it still."],
	"storm": ["WAKE", "An iron gate with no lever. It hums when thunder is near."],
	"grave": ["PART", "A veil. The dead hold the other side of it."],
}

var _solid := {}
var _shape: MeshInstance3D


func setup(_dungeon, _data: Dictionary) -> void:
	var r: Array = data.rect
	var rect := Rect2(float(r[0]) - float(r[2]) * 0.5, float(r[1]) - float(r[3]) * 0.5, float(r[2]), float(r[3]))
	_solid = {"id": id, "rect": rect, "y": position.y, "h": 3.0, "on": not solved()}
	dg.plan.solids.append(_solid)
	var c := rect.get_center()
	var n := node_at(Vector3(c.x, position.y, c.y))
	match str(data.element):
		"frost":
			_shape = dg.build.box(n, Vector3(rect.size.x, 0.06, rect.size.y), Vector3(0, 0.03, 0), "dark")
			_shape.material_override = _own("water", Color("#22304F"))
		"storm":
			var bars: Array = [[Vector3(rect.size.x, 0.14, 0.14), Vector3(0, 2.6, 0)], [Vector3(rect.size.x, 0.1, 0.1), Vector3(0, 0.9, 0)]]
			for i in int(rect.size.x / 0.3):
				bars.append([Vector3(0.08, 2.7, 0.08), Vector3((i + 0.5) * 0.3 - rect.size.x * 0.5, 1.35, 0)])
			boxes(n, bars, _own("iron", Color("#4A4F5E")))
			_shape = null
		"grave":
			_shape = dg.build.box(n, Vector3(rect.size.x, 2.8, 0.05), Vector3(0, 1.4, 0), "seal")
			_shape.transparency = 0.45
	set_meta("n", n)
	_open(true)


func _open(quiet: bool) -> void:
	if not solved():
		return
	_solid.on = false
	var n: Node3D = get_meta("n")
	match str(data.element):
		"frost":
			_shape.material_override = _own("ice", Color("#BFD8E6"))
			if not quiet and Look.cel():
				Fx.frost_bind(dg, n.position, 1.2)
		_:
			if quiet:
				n.visible = false
			else:
				var tw := create_tween()
				tw.tween_property(n, "position:y", n.position.y - 3.0, 0.7).set_trans(Tween.TRANS_QUAD)
				tw.tween_callback(n.hide)


func near_prompt() -> String:
	return "" if solved() else (USES[str(data.element)][0] if element() == str(data.element) else "LOOK")


func interact() -> void:
	if element() != str(data.element):
		dg.say(USES[str(data.element)][1])
		return
	begin_clock()
	dg.hero.play(&"slash", 3, 0.2)
	dg.sfx.play("spell_frost" if data.element == "frost" else ("spell_ward" if data.element == "grave" else "break"), -4.0, 0.04)
	log_line("solved", {"element": data.element})
	solve()
	_open(false)


func bot_hint() -> Dictionary:
	return {"do": "use"} if not solved() and element() == str(data.element) else {}

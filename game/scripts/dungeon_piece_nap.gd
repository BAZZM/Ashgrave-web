extends "res://scripts/dungeon_piece_verb.gd"
## The house cat, asleep on the rice sacks of a staff room, and the note pinned over it. Nothing is solved here and the
## robot leaves it be. Data:
##   note   what the note says (one line)
##   stir   what the hero is told on a second look ("It opens one eye. It closes it.")

var _cat: Node3D
var _looks := 0
var _t := 0.0


func setup(_dungeon, _data: Dictionary) -> void:
	var sack: Material = dg.build.mat("wall_c")
	boxes(self, [[Vector3(1.5, 0.42, 0.9), Vector3(0, 0.21, 0)], [Vector3(1.4, 0.4, 0.86), Vector3(0.1, 0.62, 0.02), 0.0, 8.0], [Vector3(1.3, 0.4, 0.84), Vector3(1.3, 0.2, 0.1), 0.0, -17.0],
		[Vector3(0.5, 0.06, 0.9), Vector3(0.0, 0.43, 0.0)]], sack)
	boxes(self, [[Vector3(0.36, 0.5, 0.01), Vector3(-0.9, 1.9, -0.42)]], dg.build.mat("paper"))
	boxes(self, [[Vector3(0.1, 0.03, 0.02), Vector3(-0.9, 2.12, -0.4)], [Vector3(0.22, 0.02, 0.02), Vector3(-0.9, 2.0, -0.41)], [Vector3(0.18, 0.02, 0.02), Vector3(-0.92, 1.9, -0.41)],
		[Vector3(0.2, 0.02, 0.02), Vector3(-0.88, 1.8, -0.41)]], ink())
	_cat = Node3D.new()
	_cat.position = Vector3(0.1, 0.82, 0.02)
	add_child(_cat)
	# The modelled cat on the desktop tier (game/halls/hall_cat_asleep.glb); the built one where it is not there.
	if not dg.build.models(_cat, [["hall_cat_asleep", Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0.0, 0))]]):
		var fur: Material = dg.build.mat("wood")
		var body := SphereMesh.new()
		body.radius = 0.5
		body.height = 1.0
		body.radial_segments = 10
		body.rings = 5
		var b: MeshInstance3D = dg.build.mesh(body, _cat, Vector3(0, 0.13, 0), fur)
		b.scale = Vector3(0.62, 0.3, 0.42)
		var h: MeshInstance3D = dg.build.mesh(body, _cat, Vector3(0.27, 0.12, 0.13), fur)
		h.scale = Vector3(0.2, 0.17, 0.2)
		boxes(_cat, [[Vector3(0.05, 0.08, 0.03), Vector3(0.3, 0.22, 0.07), 12.0], [Vector3(0.05, 0.08, 0.03), Vector3(0.3, 0.22, 0.19), -12.0],
			[Vector3(0.36, 0.05, 0.06), Vector3(-0.1, 0.05, 0.22), 0.0, 20.0], [Vector3(0.2, 0.05, 0.06), Vector3(0.14, 0.05, 0.24), 0.0, -23.0]], fur)
		boxes(_cat, [[Vector3(0.012, 0.012, 0.06), Vector3(0.365, 0.13, 0.085)], [Vector3(0.012, 0.012, 0.06), Vector3(0.365, 0.13, 0.175)]], ink())
	dg.plan.solids.append({"id": id, "rect": Rect2(position.x - 0.8, position.z - 0.5, 2.8, 1.0), "y": position.y, "h": 1.1, "on": true})


func tick(delta: float) -> void:
	_t += delta
	_cat.scale.y = 1.0 + 0.05 * sin(_t * 1.7)


func near_prompt() -> String:
	return "LOOK"


func reach() -> float:
	return 2.2


func interact() -> void:
	_looks += 1
	if _looks % 2 == 1:
		dg.ui.help(id, str(data.get("note", "STAFF: THE CAT IS NOT ON THE MENU.")))
	else:
		dg.ui.help(id, str(data.get("stir", "IT OPENS ONE EYE. IT CLOSES IT.")))
	if dg.bot == null:
		log_line("looked", {"n": _looks})


func bot_hint() -> Dictionary:
	return {}

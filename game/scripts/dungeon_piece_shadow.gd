extends "res://scripts/dungeon_piece_verb.gd"
## The ink shadow. It listens to every duel of this floor (a silent law, "echo") and lays the law "shadow" on its own
## room: the foe there is painted in ink and fights with the cuts the player last used, in the order they used them
## (a cut down becomes a thrust), and their favourite cut slides off it. Data:
##   foe   the id of the foe that is the shadow

var _moves := ""


func setup(_dungeon, _data: Dictionary) -> void:
	_dark.clear()
	for r: Dictionary in dg.plan.rooms.values():
		r.laws["echo"] = {}
	_lay()


## Ink over every shape of the figure. Asked again and again while the hero is in the room, because a figure's outfit
## may come after it (mj_figure.gd); the law does the same in the duel. An overlay is a second draw: only in this room.
static func ink_over(n: Node, m: Material) -> void:
	if n is MeshInstance3D and _darken(n):
		pass
	elif n is GeometryInstance3D and (n as GeometryInstance3D).material_overlay != m:
		(n as GeometryInstance3D).material_overlay = m
	for c in n.get_children():
		ink_over(c, m)


## A drawn figure's materials (mats.gd MJCEL) are shared by every figure: the shadow wears copies with `grade` near black.
const GRADE := Vector3(0.1, 0.2, 0.18)
static var _dark := {}


static func _darken(mi: MeshInstance3D) -> bool:
	var found := false
	if mi.material_override != null:
		var d: Material = _dark_of(mi.material_override)
		if d != null:
			mi.material_override = d
			found = true
		return found
	for i in mi.get_surface_override_material_count():
		var d: Material = _dark_of(mi.get_surface_override_material(i))
		if d != null:
			mi.set_surface_override_material(i, d)
			found = true
	return found


static func _dark_of(m: Material) -> Material:
	if not (m is ShaderMaterial) or not (m as ShaderMaterial).shader.code.contains("uniform vec3 grade"):
		return null
	if m.has_meta(&"shadow"):
		return m
	if not _dark.has(m):
		var d := m.duplicate() as ShaderMaterial
		d.set_shader_parameter("grade", GRADE)
		d.set_meta(&"shadow", true)
		_dark[m] = d
	return _dark[m]


var _ink_t := 0.0


func tick(delta: float) -> void:
	_ink_t -= delta
	if _ink_t > 0.0 or dg.room != room:
		return
	_ink_t = 0.4
	var e: Dictionary = dg.ent(str(data.foe))
	if not e.is_empty() and e.type == "foe":
		ink_over(e.node, ink())


func _lay() -> void:
	dg.plan.rooms[room].laws["shadow"] = {"moves": _moves, "ink": ink()}


func on_event(event_name: String, args: Dictionary) -> void:
	match event_name:
		"duel":
			dg.set_meta("echo", "")
			if args.foes.has(str(data.foe)):
				begin_clock()
				print("HALL piece=%s type=shadow result=begun moves=%s" % [id, _moves])
		"duel_won", "duel_lost":
			if not args.foes.has(str(data.foe)) and str(dg.get_meta("echo", "")).length() >= 3:
				_moves = str(dg.get_meta("echo")).right(24)
				_lay()
				store()
		"foe_down", "foe_spared":
			if args.id == str(data.foe):
				log_line("solved", {"moves": _moves})
				solve()


func save_state() -> Variant:
	return _moves


func load_state(state: Variant) -> void:
	_moves = str(state)
	_lay()

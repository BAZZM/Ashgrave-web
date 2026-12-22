extends "res://scripts/dungeon_piece_verb.gd"
## The ink shadow. It listens to every duel of this floor (a silent law, "echo") and lays the law "shadow" on its own
## room: the foe there is painted in ink and fights with the cuts the player last used, in the order they used them
## (a cut down becomes a thrust), and their favourite cut slides off it. Data:
##   foe   the id of the foe that is the shadow

var _moves := ""


func setup(_dungeon, _data: Dictionary) -> void:
	for r: Dictionary in dg.plan.rooms.values():
		r.laws["echo"] = {}
	_lay()
	var e: Dictionary = dg.ent(str(data.foe))
	if e.is_empty() or e.type != "foe":
		return
	_ink(e.node)


func _ink(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).material_overlay = ink()
	for c in n.get_children():
		_ink(c)


func _lay() -> void:
	dg.plan.rooms[room].laws["shadow"] = {"moves": _moves}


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

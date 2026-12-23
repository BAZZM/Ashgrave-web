extends "res://scripts/dungeon_piece_verb.gd"
## Bells over a pack: strokes on each say in which order the foes must fall. It lays the law "bell_order" on its room
## (duel_laws.gd): a foe finished before its turn is called back once, with part of its health. Solved when all are down.
## Data:
##   order   ids of the foes, first to fall first (2 or 3; more would not join one duel)
##   rise    the share of health a foe is called back with (0.4)

var _bells := {}


func setup(_dungeon, _data: Dictionary) -> void:
	var law := {"law": "bell_order", "order": data.order}
	if data.has("rise"):
		law.rise = data.rise
	dg.plan.rooms[room].laws["bell_order"] = law
	var cup := CylinderMesh.new()
	cup.top_radius = 0.1
	cup.bottom_radius = 0.24
	cup.height = 0.34
	cup.radial_segments = 10
	cup.rings = 0
	var bell: Mesh = dg.build.shape("hall_bell")
	for i in (data.order as Array).size():
		var e: Dictionary = dg.ent(str(data.order[i]))
		if e.is_empty() or e.type != "foe":
			continue
		# On the foe's own figure, so that it goes with it into the duel (and is seen from in front, where it faces).
		var n := Node3D.new()
		n.position.y = 2.95
		(e.node as Node3D).add_child(n)
		dg.build.mesh(bell if bell != null else cup, n, Vector3.ZERO, dg.build.mat("gold"))
		# The slip hangs before the chest, where neither the head nor the duel's own marks cover it.
		tally(n, i + 1, Vector3(0, -1.6, -0.6), 1.2)
		_bells[e.id] = n


func on_event(event_name: String, args: Dictionary) -> void:
	match event_name:
		"duel":
			if not solved() and args.foes.any(func(f): return (data.order as Array).has(f)):
				begin_clock()
		"duel_rose":
			# The law reports: one of these fell out of turn.
			if (data.order as Array).has(args.get("id", "")):
				wrong()
				log_line("rose", {"foe": args.id, "wanted": args.wanted})
		"foe_down", "foe_spared":
			if not solved() and (data.order as Array).all(func(f): return dg.has_fact("foe:" + str(f))):
				log_line("solved", {"foes": (data.order as Array).size()})
				solve()


## The pack is beaten in a duel, by the duel's own robot: nothing to do here.
func bot_hint() -> Dictionary:
	return {}

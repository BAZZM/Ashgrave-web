extends "res://scripts/dungeon_piece_verb.gd"
## Bells over a pack: strokes on each say in which order the foes must fall. It lays the law "bell_order" on its room
## (duel_laws.gd): a foe finished before its turn is called back once, with part of its health. Solved when all are down.
## Data:
##   order   ids of the foes, first to fall first (2 or 3; more would not join one duel)
##   signs   strokes each of them bears beside its tally, in the same order, e.g. ["LU", "R"]: together, in the order they
##           fall, they are the order of a sign lock with the clue "bells"
##   rise    the share of health a foe is called back with (0.4)

var _bells := {}


## The slips under a bell: the tally's size (times dungeon_piece_verb.gd's own), the strokes' beside it, and how far
## under the bell's crown they hang.
const TAG := 0.72
const SIGN := 0.62
const TAG_Y := -0.42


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
		# The slip hangs from the bell as a wind bell's paper does, over the head: before the chest it covered the foe
		# and crowded the duel's own marks (play-test, 24 Dec 2026). Strokes to cut hang beside it, on the same line.
		var signs := str(data.signs[i]) if data.has("signs") else ""
		var wide := (0.16 + 0.15 * (i + 1)) * TAG
		var sign_wide := (0.46 * signs.length() + 0.08) * SIGN
		tally(n, i + 1, Vector3(-(sign_wide + 0.06) * 0.5 if signs != "" else 0.0, TAG_Y, 0), TAG)
		if signs != "":
			_sign(n, signs, (wide + 0.06) * 0.5)
		_bells[e.id] = n


## A second slip beside the tally, read from in front of the foe (which faces -z).
func _sign(bell: Node3D, letters: String, x: float) -> void:
	var n := Node3D.new()
	n.position = Vector3(x, TAG_Y, -0.01)
	n.rotation.y = PI
	n.scale = Vector3.ONE * SIGN
	bell.add_child(n)
	boxes(n, [[Vector3(0.46 * letters.length() + 0.08, 0.5, 0.02), Vector3.ZERO]], paper())
	var st := SurfaceTool.new()  # one mesh: a stroke is a draw, and there are three foes
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in letters.length():
		var turned := Basis(Vector3.BACK, {"U": 0.0, "L": PI * 0.5, "D": PI, "R": -PI * 0.5}[letters[i]]).scaled(Vector3.ONE * 0.4)
		var at := Transform3D(turned, Vector3((i - (letters.length() - 1) * 0.5) * 0.46, 0, 0.03))
		for v: Vector3 in stroke_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			st.set_normal(Vector3.BACK)
			st.add_vertex(at * v)
	dg.build.mesh(st.commit(), n, Vector3.ZERO, ink()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Its first-time line is about the fight under the bells, so it is told at the room's door, not nine metres from the
## bells where the Bell Hands already stand (the play-test of 24 Dec: the fight began before the line could be read).
func tick(_delta: float) -> void:
	if dg.room == room and not solved() and not (Run.halls().get("taught", {}) as Dictionary).has("bells"):
		dg._teach(self)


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

extends RefCounted
## The halls' entrances on the land (docs/DUNGEONS.md): overworld.gd asks for them once, as the land starts, and
## overworld_interact.gd sends ENTER here. An entrance is data: a hall's `entrance` in dungeons.json, which build.py copies
## with the hall's name, level and kit into hall_gates.json, the only thing about the halls the land reads. `at` [x, z] on
## the land, or `place` (a Land.PLACES id, whose ground is kept clear of trees) and `at` as an offset from it. One with
## `needs_place` stands only when the land has that place; `"test": true` only with the game argument --hall-gates.

## An entrance's meshes are made when the hero first comes this near (it is seen from 80 m: dungeon_gate_look.gd).
const NEAR := 100.0


static func _place(id: String) -> Dictionary:
	for pl: Dictionary in Land.PLACES:
		if pl.id == id:
			return pl
	return {}


static func spot(gate: Dictionary) -> Vector3:
	var at := Vector2.ZERO
	if gate.has("at"):
		at = Vector2(float(gate.at[0]), float(gate.at[1]))
	at += _place(str(gate.get("place", ""))).get("pos", Vector2.ZERO)
	return Vector3(at.x, Land.walk_height(at.x, at.y), at.y)


## Puts each entrance on the land and returns their entries for the land's `ents`.
static func stand(ow: Node3D) -> Array:
	var out: Array = []
	var tests: bool = Run.args_ask(["--hall-gates"])
	var gates := Content.dict("hall_gates", "halls")
	for id in gates:
		var gate: Dictionary = gates[id]
		if (gate.get("test", false) and not tests) or (gate.has("needs_place") and _place(str(gate.needs_place)).is_empty()):
			continue
		var g := Node3D.new()
		g.position = spot(gate)
		g.rotation.y = deg_to_rad(float(gate.get("yaw", 0.0)))
		ow.add_child(g)
		var watch := Timer.new()
		watch.wait_time = 0.5
		watch.autostart = true
		watch.timeout.connect(func() -> void:
			if g.position.distance_to(ow.hero_pos) < NEAR:
				watch.queue_free()
				(load("res://scripts/dungeon_gate_look.gd") as GDScript).call(&"build", g, str(gate.kit)))
		g.add_child(watch)
		out.append({"id": "hall_" + str(id), "type": "hall", "hall": str(id), "pos": g.position, "label": str(gate.name), "height": 2.9, "node": g})
	if tests:
		ow.get_tree().create_timer(4.0).timeout.connect(func() -> void: (load("res://scripts/dungeon_gate_look.gd") as GDScript).call(&"report", ow, out))
	return out


static func enter(ow: Node3D, e: Dictionary) -> void:
	ow._leaving = true
	var level := int(Content.dict("hall_gates", "halls")[e.hall].level)
	if Run.combat_level() < level:
		Run.captions.append("The charms on this door are old and strong. Combat level %d would be safer; yours is %d." % [level, Run.combat_level()])
	var back: Vector3 = ow.mover.free_near(ow.hero_pos)
	Run.data.ow_x = back.x
	Run.data.ow_z = back.z
	ow.mover.reset_motion()
	Run.halls()["here"] = str(e.hall)
	Run.save()
	Sfx.ui("door")
	ow.get_tree().change_scene_to_file.call_deferred(Run.home_scene())

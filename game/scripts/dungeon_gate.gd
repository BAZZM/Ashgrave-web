extends RefCounted
## The halls' entrances on the land (docs/DUNGEONS.md): overworld.gd asks for them once, as the land starts, and
## overworld_interact.gd sends ENTER here. An entrance is data: a hall's `entrance` in dungeons.json, which build.py copies
## with the hall's name, level and kit into hall_gates.json, the only thing about the halls the land reads. `at` [x, z] on
## the land, or `place` (a Land.PLACES id, whose ground is kept clear of trees) and `at` as an offset from it. One with
## `needs_place` stands only when the land has that place; `"test": true` only with the game argument --hall-gates.

## An entrance's meshes are made when the hero first comes this near (it is seen from 55 m: dungeon_gate_look.gd).
const NEAR := 65.0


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


## What the hero still lacks of a hall's `needs` ({skill: level}), in words: ["Agility 3 (you have 1)"]. A hall whose run is
## under way, or that was cleared before, stays open.
static func missing(id: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var h: Variant = Run.data.get("halls")
	if h is Dictionary and ((h.get("runs", {}) as Dictionary).has(id) or (h.get("done", {}) as Dictionary).has(id)):
		return out
	var needs: Dictionary = Content.dict("hall_gates", "halls")[id].get("needs", {})
	for sk: String in needs:
		if Run.skill(sk) < int(needs[sk]):
			out.append("%s %d (you have %d)" % [Craft.SKILLS[sk].name, int(needs[sk]), Run.skill(sk)])
	return out


## What the prompt at the door says: ENTER, or the levels still wanted.
static func prompt(id: String) -> String:
	var lacks := missing(id)
	if lacks.is_empty():
		return "ENTER"
	return "NEEDS " + ", ".join(Array(lacks).map(func(l: String) -> String: return l.get_slice(" (", 0).to_upper()))


static func enter(ow: Node3D, e: Dictionary) -> void:
	var lacks := missing(str(e.hall))
	if not lacks.is_empty():
		# Said at once, over whatever was being said, and once however often E is pressed.
		var line := "The charms on this door hold. %s wants %s." % [e.label, ", ".join(lacks)]
		if ow.hud._caption != line:
			Run.captions.erase(line)
			Run.captions.push_front(line)
			ow.hud._caption = ""
		Sfx.ui("locked")
		return
	ow._leaving = true
	var back: Vector3 = ow.mover.free_near(ow.hero_pos)
	Run.data.ow_x = back.x
	Run.data.ow_z = back.z
	ow.mover.reset_motion()
	Run.halls()["here"] = str(e.hall)
	Run.save()
	Sfx.ui("door")
	ow.get_tree().change_scene_to_file.call_deferred(Run.home_scene())

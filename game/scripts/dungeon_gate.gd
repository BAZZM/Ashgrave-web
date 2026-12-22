extends RefCounted
## The halls' entrances on the land (docs/DUNGEONS.md): overworld.gd asks for them once, as the land starts, and
## overworld_interact.gd sends ENTER here. An entrance is data (dungeons.json, a hall's `entrance`): `at` [x, z] on the
## land, or `place` (a Land.PLACES id, whose ground is kept clear of trees) and `at` as an offset from it. One marked
## `"test": true` stands only with the game argument --hall-gates.

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")


static func spot(gate: Dictionary) -> Vector3:
	var at := Vector2.ZERO
	if gate.has("at"):
		at = Vector2(float(gate.at[0]), float(gate.at[1]))
	for pl in Land.PLACES:
		if pl.id == gate.get("place", ""):
			at += pl.pos
	return Vector3(at.x, Land.walk_height(at.x, at.y), at.y)


## Builds each entrance and returns their entries for the land's `ents`.
static func stand(ow: Node3D) -> Array:
	var out: Array = []
	var halls := Content.dict("dungeons", "halls")
	for id in halls:
		var gate: Dictionary = halls[id].get("entrance", {})
		if gate.is_empty() or (gate.get("test", false) and not Run.args_ask(["--hall-gates"])):
			continue
		var g := Node3D.new()
		g.position = spot(gate)
		g.rotation.y = deg_to_rad(float(gate.get("yaw", 0.0)))
		ow.add_child(g)
		var wood := Kit.mat("wood", Color(0.34, 0.22, 0.12))
		var post := BoxMesh.new()
		post.size = Vector3(0.5, 3.4, 0.5)
		Kit._part(g, post, Vector3(-1.5, 1.7, -1.2), wood)
		Kit._part(g, post, Vector3(1.5, 1.7, -1.2), wood)
		var beam := BoxMesh.new()
		beam.size = Vector3(4.4, 0.4, 0.7)
		Kit._part(g, beam, Vector3(0, 3.5, -1.2), wood)
		var dark := QuadMesh.new()
		dark.size = Vector2(2.6, 3.3)
		Kit._part(g, dark, Vector3(0, 1.65, -1.2), Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": Color(0.05, 0.05, 0.12),
			"cull_mode": BaseMaterial3D.CULL_DISABLED}))
		out.append({"id": "hall_" + str(id), "type": "hall", "hall": str(id), "pos": g.position, "label": str(halls[id].name), "height": 4.2, "node": g})
	return out


static func enter(ow: Node3D, e: Dictionary) -> void:
	ow._leaving = true
	var hall: Dictionary = Content.dict("dungeons", "halls")[e.hall]
	if Run.combat_level() < int(hall.get("level", 1)):
		Run.captions.append("The charms on this door are old and strong. Combat level %d would be safer; yours is %d." % [int(hall.level), Run.combat_level()])
	var back: Vector3 = ow.mover.free_near(ow.hero_pos)
	Run.data.ow_x = back.x
	Run.data.ow_z = back.z
	ow.mover.reset_motion()
	(load("res://scripts/dungeon_save.gd") as GDScript).call(&"enter", str(e.hall))
	Sfx.ui("door")
	ow.get_tree().change_scene_to_file.call_deferred(Run.home_scene())

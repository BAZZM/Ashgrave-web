extends RefCounted
## The halls' entrances on the land (docs/DUNGEONS.md): overworld.gd asks for them once, as the land starts, and
## overworld_interact.gd sends ENTER here. An entrance is data (dungeons.json, a hall's `entrance`): `at` [x, z] on the
## land, or `place` (a Land.PLACES id, whose ground is kept clear of trees) and `at` as an offset from it. One marked
## `"test": true` stands only with the game argument --hall-gates.

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
## Further than this an entrance is not drawn: it is meant to be come upon.
const SEEN := 80.0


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
		_build(g, str(halls[id].get("theme", {}).get("kit", "plain")))
		out.append({"id": "hall_" + str(id), "type": "hall", "hall": str(id), "pos": g.position, "label": str(halls[id].name), "height": 2.9, "node": g})
	# The floor plans are 0.6 MB once read, and the land needs none of them: they are read again when a hall is entered.
	Content._files.erase("dungeons")
	if not out.is_empty() and Run.args_ask(["--hall-gates"]):
		ow.get_tree().create_timer(4.0).timeout.connect(_report.bind(ow, out))
	return out


## What an entrance looks like: a trapdoor in a ring of old stone, and over its far side a gate barely taller than a
## head, with a paper charm on both. Low and weathered, so it is found by walking near it and not from the road; the
## jade in the charms is the one bright thing. One mesh with its colours in the vertices, and one for the jade.
static func _build(g: Node3D, kit: String) -> void:
	var look: Array = {
		"water": [Color("#5B6B70"), Color("#7E3A30"), Color("#43654C")],
		"vault": [Color("#4B5058"), Color("#5A3A2A"), Color("#4C5F3C")],
		"paper": [Color("#8A8577"), Color("#8E4A3C"), Color("#6E6A58")]}.get(kit, [Color("#69768F"), Color("#7E3A30"), Color("#43654C")])
	var stone: Color = look[0]
	var red: Color = look[1]
	var moss: Color = look[2]
	var wood := Color("#4A3527")
	var paper := Color("#EFE7D2")
	var ink := Color("#0D0F1A")
	var rope := Color("#B79A63")
	var rows: Array = []  # [size, middle, colour, turn in degrees]
	for i in 4:
		var a := i * PI * 0.5
		var out := Vector3(sin(a), 0, cos(a))
		var along := Vector3(cos(a), 0, -sin(a))
		for k in 3:
			var c := stone.lightened(0.07 * ((i * 3 + k * 2) % 4)) if (i + k) % 4 != 3 else moss.lerp(stone, 0.4)
			rows.append([Vector3(0.86, 1.22 + 0.06 * ((i + k) % 3), 0.42), out * 1.22 + along * (k - 1) * 0.9 + Vector3(0, -0.27, 0), c, Vector3(0, rad_to_deg(a) + (k - 1) * 3.0, 0)])
	for k in 5:
		rows.append([Vector3(0.4, 0.1, 2.04), Vector3((k - 2) * 0.41, 0.2, 0), wood.lightened(0.05 * (k * 2 % 3)), Vector3.ZERO])
	for z: float in [-0.68, 0.68]:
		rows.append([Vector3(2.04, 0.07, 0.18), Vector3(0, 0.28, z), wood.darkened(0.3), Vector3.ZERO])
	for side: float in [-1.0, 1.0]:
		rows.append([Vector3(0.44, 1.1, 0.44), Vector3(side * 1.12, -0.1, -1.75), stone.darkened(0.15), Vector3.ZERO])
		rows.append([Vector3(0.2, 2.5, 0.2), Vector3(side * 1.06, 1.3, -1.75), red, Vector3(0, 0, side * 3.0)])
		rows.append([Vector3(0.95, 0.16, 0.34), Vector3(side * 1.2, 2.62, -1.75), wood.darkened(0.35), Vector3(0, 0, side * 7.0)])
		rows.append([Vector3(0.05, 0.34, 0.02), Vector3(side * 0.55, 1.72, -1.62), paper, Vector3(0, 0, side * 14.0)])
		rows.append([Vector3(0.05, 0.22, 0.02), Vector3(side * 0.6, 1.5, -1.62), paper, Vector3(0, 0, side * -18.0)])
		rows.append([Vector3(1.02, 0.07, 0.07), Vector3(side * 0.48, 1.9, -1.63), rope, Vector3(0, 0, side * 8.0)])
	rows.append([Vector3(1.7, 0.16, 0.34), Vector3(0, 2.57, -1.75), wood.darkened(0.35), Vector3.ZERO])
	rows.append([Vector3(2.3, 0.14, 0.16), Vector3(0, 2.12, -1.75), red.darkened(0.12), Vector3.ZERO])
	# The charms: paper with a few made-up strokes, not writing.
	rows.append([Vector3(0.42, 0.95, 0.03), Vector3(0, 1.62, -1.6), paper, Vector3(0, 0, 2.0)])
	for st: Array in [[0.24, 0.05, 0, 1.94, -12.0], [0.05, 0.3, -0.04, 1.8, 10.0], [0.2, 0.045, 0.03, 1.72, 18.0], [0.05, 0.16, 0.1, 1.32, -24.0]]:
		rows.append([Vector3(st[0], st[1], 0.01), Vector3(st[2], st[3], -1.578), ink, Vector3(0, 0, st[4])])
	rows.append([Vector3(0.44, 0.02, 1.5), Vector3(0, 0.325, 0.05), paper, Vector3(0, 9, 0)])
	for st: Array in [[0.28, 0.06, -0.42, 14.0], [0.06, 0.34, -0.2, -6.0], [0.24, 0.05, 0.42, -16.0]]:
		rows.append([Vector3(st[0], 0.01, st[1]), Vector3(0, 0.34, st[2]), ink, Vector3(0, st[3], 0)])
	_mesh(g, rows, Kit.baked_mat())
	var jade := Color("#3FE0B0")
	_mesh(g, [[Vector3(0.15, 0.15, 0.012), Vector3(0, 1.52, -1.578), jade, Vector3(0, 0, 45)], [Vector3(0.24, 0.012, 0.24), Vector3(0, 0.342, 0.12), jade, Vector3(0, 45, 0)]],
		Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "vertex_color_use_as_albedo": true}))  # an albedo colour would be greyed by the cel look


## Boxes as one mesh with the colours in its vertices.
static func _mesh(g: Node3D, rows: Array, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Array in rows:
		var half: Vector3 = r[0] * 0.5
		var turn := Basis.from_euler((r[3] as Vector3) * (PI / 180.0))
		for face in 6:
			var n := Vector3.ZERO
			n[face % 3] = 1.0 if face < 3 else -1.0
			var u := Vector3(n.y, n.z, n.x)
			var v := n.cross(u)
			for k: int in [0, 2, 1, 0, 3, 2]:
				var su := 1.0 if k == 1 or k == 2 else -1.0
				var sv := 1.0 if k >= 2 else -1.0
				st.set_color(r[2])
				st.set_normal(turn * n)
				st.add_vertex(r[1] + turn * ((n + u * su + v * sv) * half))
	Kit._part(g, st.commit(), Vector3.ZERO, material).visibility_range_end = SEEN


## With --hall-gates: one line an entrance, what stands and lies round it, for choosing a spot.
static func _report(ow: Node3D, gates: Array) -> void:
	for e: Dictionary in gates:
		var p := Vector2(e.pos.x, e.pos.z)
		var low := INF
		var high := -INF
		for i in 8:
			var h := Land.walk_height(p.x + cos(i * TAU / 8) * 2.5, p.y + sin(i * TAU / 8) * 2.5)
			low = minf(low, h)
			high = maxf(high, h)
		var near := INF
		for k in ow._chunks:
			for o: Vector3 in ow._chunks[k].get("obstacles", []):
				near = minf(near, p.distance_to(Vector2(o.x, o.y)) - o.z)
		var foe := INF
		for o: Dictionary in ow.ents:
			if o.type == "foe" and o.has("home"):
				foe = minf(foe, p.distance_to(Vector2(o.home.x, o.home.z)))
		print("GATES %s at=(%.1f, %.1f) biome=%s road=%.1f water=%.1f level=%.2f..%.2f solid=%s foe=%s" % [e.hall, p.x, p.y, Land.biome(p.x, p.y),
			Land.road_dist(p.x, p.y), Land.water_dist(p.x, p.y), low, high, "%.1f" % near if near < 1e6 else "-", "%.1f" % foe if foe < 1e6 else "-"])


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

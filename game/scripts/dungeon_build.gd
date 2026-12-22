extends RefCounted
## What a hall floor looks like: the air and light, the ground, walls, doors, lamps and the plain things (chest, shrine,
## stairs, exit), built in code from the hall's `theme` and the plan (dungeon_plan.gd). Pieces build their own shapes
## with box(), mesh() and mat(). The first look is the tower's plain kit; the content lane dresses it here.
##
## Draws: every wall of a floor is one batch; each surface, door leaf and lamp is a draw of its own. The renderer lights
## an object with at most 8 lamps, and the tower draws with 7: a floor has at most MAX_LAMPS.

const Look := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")
const MAX_LAMPS := 8
## Spacing at which a surface's edges are sampled for walls, and the longest wall piece on a slope.
const WALL_RES := 0.1
const SLOPE_RUN := 10

## The colours of a hall that names none, and the names a hall's `theme` may set. They are the colours as lit in the cel
## look (the default), which draws a lit face at about 0.6 of its colour; the other looks take the solid ones darker.
const THEME := {"stone": Color("#5E607A"), "floor": Color("#75727E"), "wood": Color("#8A5C3A"), "gold": Color("#C99A45"), "light": Color("#FFA94D"),
	"seal": Color("#58D69A"), "amb": Color(0.36, 0.36, 0.52), "fog": Color("#17172B"), "sky_top": Color("#0B0B18"), "sky_low": Color("#20203C"), "wall": 4.5}

var dg: Node3D
var theme := {}
var _env: Environment
var _mats := {}
var _doors := {}


func _init(dungeon: Node3D) -> void:
	dg = dungeon


func make_theme(from: Dictionary) -> Dictionary:
	theme = THEME.duplicate()
	theme.merge(from, true)
	theme["name"] = dg.place_name()
	theme["special"] = ""
	return theme


## A material of this hall by the name of its colour in the theme: "stone", "floor", "wood", "gold", "seal" and "light"
## (these two glow), "dark" (flat, unlit). One of each, shared by the floor: a piece that changes one takes Mats.copy.
## The cel look turns every colour made in Mats to its greys; a hall keeps its own (indigo, amber, jade).
func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var c: Color = theme.get(key, theme.sky_top if key == "dark" else theme.stone)
	var m: StandardMaterial3D
	if key == "dark":
		m = Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": c, "cull_mode": BaseMaterial3D.CULL_DISABLED})
		m.albedo_color = c
	elif key in ["seal", "light"]:
		m = Mats.fresh({"albedo_color": Color.BLACK, "roughness": 1.0})
		m.emission_enabled = true
		m.emission = c
	else:
		m = Mats.fresh({"albedo_color": c, "roughness": 0.9})
		m.albedo_color = c if Look.cel() else c.darkened(0.45)
	_mats[key] = m
	return m


func mesh(m: Mesh, parent: Node3D, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = material
	parent.add_child(mi)
	return mi


func box(parent: Node3D, size: Vector3, pos: Vector3, material: String) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(b, parent, pos, mat(material))


# ---------------------------------------------------------------- the air

## The tower's (world.gd _build_env), in this hall's colours.
func environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = theme.sky_top
	sky_mat.sky_horizon_color = theme.sky_low
	sky_mat.ground_bottom_color = theme.sky_top
	sky_mat.ground_horizon_color = (theme.sky_low as Color).darkened(0.3)
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	Run.quality_tune_sky(sky)
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = theme.amb
	env.ambient_light_energy = 0.4
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = theme.fog
	env.fog_density = 0.03
	var we := WorldEnvironment.new()
	we.environment = env
	dg.add_child(we)
	_env = env
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, 140, 0)
	moon.light_color = Color(0.7, 0.78, 1.0)
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 24.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	Run.quality_tune_light(moon)
	dg.add_child(moon)


func after_camera() -> void:
	var lantern := OmniLight3D.new()
	lantern.position = Vector3(0, 2.6, 0.6)
	lantern.light_color = Color(1.0, 0.92, 0.8)
	lantern.light_energy = 1.3
	lantern.omni_range = 7.0
	Look.coal(lantern)
	dg.hero.add_child(lantern)
	Look.indoors(dg, dg.cam, _env if Look.on() else null, false)


# ---------------------------------------------------------------- the ground and the walls

func geometry() -> void:
	var plan: RefCounted = dg.plan
	for i in plan.surfs.size():
		_slab(plan.surfs[i], i)
	var xf: Array = []
	for s: Dictionary in plan.surfs:
		var strip: bool = s.beam or (s.room != "" and not bool(plan.rooms[s.room].data.get("floor", true)))
		if not strip:
			_walls(s, xf)
	if not xf.is_empty():
		var unit := BoxMesh.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat("stone")
		dg.add_child(mmi)
	for l: Dictionary in plan.links.values():
		if not (l.door as Dictionary).is_empty():
			_door(l)
	_lamps()


func _slab(s: Dictionary, i: int) -> void:
	var r: Rect2 = s.rect
	var c := r.get_center()
	var look: String = s.look if s.look != "" else ("wood" if s.beam else "floor")
	if s.axis == "":
		box(dg, Vector3(r.size.x, 0.5, r.size.y), Vector3(c.x, s.y - 0.25 - i * 0.003, c.y), look)
		return
	# A slope: the slab tilted about its middle, as long as the slope is.
	var run_ := r.size.x if s.axis == "x" else r.size.y
	var rise: float = s.y2 - s.y
	var length := Vector2(run_, rise).length()
	var tilt := atan2(rise, run_)
	var mi := box(dg, Vector3(length if s.axis == "x" else r.size.x, 0.5, length if s.axis == "z" else r.size.y), Vector3.ZERO, look)
	mi.basis = Basis(Vector3.BACK, tilt) if s.axis == "x" else Basis(Vector3.RIGHT, -tilt)
	mi.position = Vector3(c.x, (s.y + s.y2) * 0.5, c.y) - mi.basis.y * 0.25


func _edge_point(r: Rect2, edge: int, along: float, out: float) -> Vector2:
	match edge:
		0: return Vector2(r.position.x + along, r.position.y - out)
		1: return Vector2(r.position.x + along, r.end.y + out)
		2: return Vector2(r.position.x - out, r.position.y + along)
	return Vector2(r.end.x + out, r.position.y + along)


## The walls of a surface, where the plan stops a body: along an edge with nothing beyond it, a wall of the room's
## height; with only a higher surface beyond, the face of that; with a lower one, nothing (an open ledge).
func _walls(s: Dictionary, xf: Array) -> void:
	var plan: RefCounted = dg.plan
	var tall := float(theme.wall)
	if s.room != "":
		tall = float(plan.rooms[s.room].data.get("wall", tall))
	for edge in 4:
		var r: Rect2 = s.rect
		var length := r.size.x if edge < 2 else r.size.y
		var n := int(ceil(length / WALL_RES))
		var h := length / n
		var start := -1
		var was := 0.0
		for k in n + 1:
			var top := 0.0
			if k < n:
				top = _wall_top(s, _edge_point(r, edge, (k + 0.5) * h, 0.01), plan.height(s, _edge_point(r, edge, (k + 0.5) * h, -0.01)), tall)
			var cut: bool = s.axis != "" and start >= 0 and k - start >= SLOPE_RUN
			if start >= 0 and (absf(top - was) > (0.6 if s.axis != "" else 0.01) or cut):
				_wall_piece(s, edge, start * h, k * h, was, xf)
				start = -1
			if start < 0 and top != 0.0:
				start = k
				was = top


## The height (world y) a wall at `q` rises to, 0 for none. (A wall that would end at exactly 0 is told as 0.001.)
func _wall_top(s: Dictionary, q: Vector2, y: float, tall: float) -> float:
	var plan: RefCounted = dg.plan
	if plan.ground(q, y) != plan.NONE:
		return 0.0
	var above: float = plan.ceiling(q, y)
	var top := y + tall if above == INF else above - 0.26
	return top if absf(top) > 0.001 else 0.001


func _wall_piece(s: Dictionary, edge: int, a0: float, a1: float, top: float, xf: Array) -> void:
	var plan: RefCounted = dg.plan
	var r: Rect2 = s.rect
	var low := minf(plan.height(s, _edge_point(r, edge, a0, 0.0)), plan.height(s, _edge_point(r, edge, a1, 0.0)))
	var thick := 0.7
	for i in range(1, 8):
		for a in [a0 + 0.02, (a0 + a1) * 0.5, a1 - 0.02]:
			for o: Dictionary in plan.surfs:
				if o != s and absf(plan.height(o, (o.rect as Rect2).get_center()) - low) < 3.0 and (o.rect as Rect2).has_point(_edge_point(r, edge, a, i * 0.1)):
					thick = minf(thick, maxf(i * 0.1 - 0.05, 0.05))
	var p0 := _edge_point(r, edge, a0, 0.0)
	var p1 := _edge_point(r, edge, a1, thick)
	var fp := Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), (p1 - p0).abs())
	low -= 0.5
	if top - low < 0.05:
		return
	xf.append(Transform3D(Basis.from_scale(Vector3(fp.size.x, top - low, fp.size.y)), Vector3(fp.get_center().x, (top + low) * 0.5, fp.get_center().y)))


# ---------------------------------------------------------------- doors and lamps

func _door(l: Dictionary) -> void:
	var r: Rect2 = l.door.rect
	var node := Node3D.new()
	node.position = Vector3(r.get_center().x, l.door.y, r.get_center().y)
	dg.add_child(node)
	box(node, Vector3(r.size.x, float(l.door.h), r.size.y), Vector3(0, float(l.door.h) * 0.5, 0), "wood")
	var charm := Vector3(0.34, 0.8, r.size.y + 0.06) if r.size.x > r.size.y else Vector3(r.size.x + 0.06, 0.8, 0.34)
	box(node, charm, Vector3(0, 1.7, 0), "seal")
	_doors[l.id] = node


## A door opens (up, into the lintel) or shuts.
func door_moves(link: String, open: bool, at_once: bool) -> void:
	var node: Node3D = _doors.get(link)
	if node == null:
		return
	var door: Dictionary = dg.plan.links[link].door
	var y := float(door.y) + (float(door.h) + 0.3 if open else 0.0)
	if at_once:
		node.position.y = y
	else:
		dg.create_tween().set_trans(Tween.TRANS_QUAD).tween_property(node, "position:y", y, 0.5)


## Lamps: a room's `lamps` ([dx, dz] each), or one in its corner. The first MAX_LAMPS of the floor are lit.
func _lamps() -> void:
	var post := MeshKit.lathe([[0.12, 0.0], [0.05, 0.1], [0.045, 1.9], [0.16, 2.0], [0.2, 2.15]], 8)
	var orb := SphereMesh.new()
	orb.radius = 0.14
	orb.height = 0.28
	orb.radial_segments = 12
	orb.rings = 6
	var n := 0
	for room: Dictionary in dg.plan.rooms.values():
		var spots: Array = room.data.get("lamps", [])
		if not room.data.has("lamps") and room.data.get("floor", true):
			spots = [[-(room.rect as Rect2).size.x * 0.5 + 0.7, -(room.rect as Rect2).size.y * 0.5 + 0.7]]
		for at: Array in spots:
			if n >= MAX_LAMPS:
				push_warning("Hall %s: more than %d lamps on floor %d" % [dg.id, MAX_LAMPS, dg.floor_n])
				return
			n += 1
			var p: Vector3 = dg.plan.spot(room.id, at)
			mesh(post, dg, p, mat("stone"))
			mesh(orb, dg, p + Vector3(0, 2.25, 0), mat("light"))
			var l := OmniLight3D.new()
			l.position = p + Vector3(0, 2.5, 0)
			l.light_color = theme.light
			l.light_energy = 2.8
			l.omni_range = 8.0
			dg.add_child(l)


# ---------------------------------------------------------------- chest, shrine, stairs, exit

## The figure of an entity that is not a foe; sets its label and height.
func entity(e: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.position = e.pos
	node.rotation.y = deg_to_rad(float(e.data.get("yaw", 0.0)))
	dg.add_child(node)
	var name_ := ""
	match e.type:
		"chest":
			name_ = "Vault" if e.data.get("vault", false) else "Chest"
			e.height = 1.4
			box(node, Vector3(1.1, 0.7, 0.7), Vector3(0, 0.35, 0), "wood")
			box(node, Vector3(0.12, 0.78, 0.76), Vector3(0, 0.39, 0), "gold")
		"shrine":
			name_ = "Shrine"
			e.height = 2.2
			box(node, Vector3(1.1, 0.5, 0.8), Vector3(0, 0.25, 0), "stone")
			box(node, Vector3(0.6, 0.9, 0.5), Vector3(0, 0.95, 0), "wood")
			box(node, Vector3(0.3, 0.4, 0.54), Vector3(0, 0.95, 0), "seal")
			box(node, Vector3(1.0, 0.14, 0.9), Vector3(0, 1.45, 0), "wood")
		"stairs", "exit":
			name_ = "Stairs" if e.type == "stairs" else "Way out"
			e.height = 3.2
			box(node, Vector3(0.4, 3.0, 0.4), Vector3(-1.2, 1.5, 0), "wood")
			box(node, Vector3(0.4, 3.0, 0.4), Vector3(1.2, 1.5, 0), "wood")
			box(node, Vector3(3.4, 0.35, 0.6), Vector3(0, 3.1, 0), "wood")
			box(node, Vector3(2.0, 3.0, 0.05), Vector3(0, 1.5, 0), "dark" if e.type == "stairs" else "light")
	if e.label == "":
		e.label = name_
	return node

extends RefCounted

const Look := preload("res://scripts/look.gd")  # debug art-direction looks (--look=a|b|c); off without the argument

const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there (keys `kit|...`)

static var _meshes := {}

## Art Bible section 3 palette (G1): the colour a material key gets whatever the caller asked for, so
## houses, bridges and chests (built in several files) agree. Keys not listed keep their own colour.
const PALETTE := {
	"plaster": Color("#8A7F68"),  # bible Plaster #736A56, lifted: shaded walls read V 0.24 otherwise
	"thatch": Color("#5E4935"),
	"wood": Color("#4A3A2A"),
	"bark_solo": Color("#3D2E22"),
	"goldtrim": Color("#C9A24B"),
}


static func mat(key: String, color: Color, rough := 0.9, glow := 0.0, tinted := false) -> StandardMaterial3D:
	# One material per key: the colour and the rest are those of the first call for it.
	if not Mats.has("kit|" + key):
		var c: Color = PALETTE.get(key, color) if tinted else Look.kit_tint(key, PALETTE.get(key, color), glow)
		var p := {"albedo_color": c, "roughness": rough, "vertex_color_use_as_albedo": tinted}
		if glow > 0.0:
			p.merge({"emission_enabled": true, "emission": c, "emission_energy_multiplier": glow})
		if key == "tower" and Look.cel():
			p["disable_fog"] = true  # the cel look: the Ashgrave stands black against the sky from anywhere
		if Look.id() in ["b", "c"]:
			# These two looks change the material afterwards (the ink line; frost on the ground): the key's own object.
			var m := Mats.fresh(p)
			Look.kit_finish(key, m)
			Mats.put("kit|" + key, m)
		else:
			Mats.std(p, "kit|" + key)
	return Mats.peek("kit|" + key)


## Material for meshes whose colours are baked into their vertices (`MeshKit.merge`).
static func baked_mat() -> StandardMaterial3D:
	return Mats.std({"albedo_color": Color.WHITE, "roughness": 0.9, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true}, "kit|baked")


const ORE_COLORS := {"copper": Color(0.9, 0.5, 0.25), "iron": Color(0.6, 0.68, 0.8), "ember": Color(1.0, 0.3, 0.08)}


static func ore_mat(node_id: String) -> StandardMaterial3D:
	return mat("ore_" + node_id, ORE_COLORS[node_id], 0.3, 3.0 if node_id == "ember" else 0.6)


static func mesh(key: String) -> Mesh:
	if _meshes.has(key):
		return _meshes[key]
	var keep := MeshKit.keep_arrays
	MeshKit.keep_arrays = true
	var m: Mesh
	match key:
		"trunk": m = MeshKit.lathe([[0.34, 0.0], [0.23, 0.4], [0.18, 2.2], [0.1, 3.0], [0.0, 3.1]], 7)
		# The cel look's own trees and rocks on the desktop tier (overworld_dress.gd): a scattered tree is trunk and crown in one mesh there.
		"oak0", "oak1", "oak2", "pine0", "pine1": m = dress().tree(key, Color(0.46, 0.46, 0.46), Color.WHITE)
		"dead1" when dressed(): m = dress().tree(key, Color.WHITE, Color.WHITE)
		# Drawn in Blender (tools/land_parts.py): pines bent by the wind, and gritstone.
		"dead", "dead2", "rock", "rock1", "rock2" when dressed():
			m = spots().drawn_mesh({"dead": "pine_wind", "dead2": "pine_low", "rock": "rock_grit_1", "rock1": "rock_grit_2", "rock2": "rock_grit_3"}[key], true)
		"wild_rock_1", "wild_rock_2", "wild_rock_3": m = spots().drawn_mesh(key, true)
		"oak": m = MeshKit.lathe([[0.0, 1.8], [1.5, 2.3], [2.0, 3.4], [1.6, 4.6], [0.7, 5.3], [0.0, 5.5]], 8)
		"pine": m = MeshKit.lathe([[0.0, 1.3], [1.6, 1.5], [0.9, 3.0], [1.2, 3.1], [0.55, 4.7], [0.75, 4.8], [0.0, 6.6]], 7)
		"dead": m = MeshKit.lathe([[0.32, 0.0], [0.2, 1.0], [0.15, 3.0], [0.2, 3.3], [0.05, 4.8], [0.0, 4.9]], 6)
		"stump": m = MeshKit.lathe([[0.36, 0.0], [0.3, 0.5], [0.0, 0.52]], 7)
		"rock": m = MeshKit.lathe([[0.0, 0.0], [1.0, 0.05], [0.92, 0.6], [0.5, 1.1], [0.0, 1.25]], 6)
		"ore": m = MeshKit.lathe([[0.1, 0.0], [0.21, 0.09], [0.2, 0.24], [0.11, 0.35], [0.0, 0.38]], 7)  # a round nugget, no diamond
		"reed": m = MeshKit.lathe([[0.05, 0.0], [0.035, 1.3], [0.07, 1.45], [0.0, 1.7]], 4)
		"herb": m = MeshKit.lathe([[0.0, 0.0], [0.05, 0.05], [0.03, 0.34], [0.17, 0.42], [0.0, 0.5]], 6)
		"roof": m = MeshKit.lathe([[5.6, 0.0], [0.0, 2.9]], 4)
		# A roof of four sides over a storey 1 wide, 1 high, its foot at 0 and its eaves past the storey: a clan's keep.
		"hip":
			m = MeshKit.merge([[[MeshKit.lathe([[0.0, -0.06], [0.95, -0.02], [0.96, 0.05], [0.5, 0.34], [0.0, 1.0]], 4), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO), Color.WHITE]]])
		# A gable roof: a closed triangular prism, ridge along z, base at y -0.5 (overworld_places.gd _home).
		"gable":
			m = PrismMesh.new()
		# A nine-sided drum one unit high and, at the foot, one across; the thin one narrows upwards (overworld_canopy.gd).
		"drum", "drum_thin":
			var dr := CylinderMesh.new()
			dr.top_radius = 0.5 if key == "drum" else 0.42
			dr.bottom_radius = 0.5
			dr.height = 1.0
			dr.radial_segments = 9
			dr.rings = 0
			m = dr
		"block":
			var bk := BoxMesh.new()
			bk.size = Vector3.ONE
			m = bk
		"wall":
			var b := BoxMesh.new()
			b.size = Vector3(3.2, 3.0, 0.9)
			m = b
		"house":
			var h := BoxMesh.new()
			h.size = Vector3(7.0, 3.2, 6.0)
			m = h
		"door":
			var d := BoxMesh.new()
			d.size = Vector3(1.1, 2.0, 0.1)
			m = d
		"window":
			var w := BoxMesh.new()
			w.size = Vector3(0.9, 0.8, 0.1)
			m = w
		# A gatherable tree: trunk and crown in one surface with baked colours.
		"node_oak", "node_pine":
			var pine := key == "node_pine"
			if dressed():
				m = dress().tree("pine0" if pine else "oak0", Look.tint(Color(0.3, 0.2, 0.12), "bark"), Look.tint(Color(0.3, 0.5, 0.14), "leaf").lerp(Mats.CEL_LEAF, LEAF_LIFT))
			else:
				m = MeshKit.merge([[
					[mesh("trunk"), Transform3D.IDENTITY, Look.tint(Color(0.3, 0.2, 0.12), "bark")],
					[mesh("pine" if pine else "oak"), Transform3D.IDENTITY, Look.tint(Color(0.1, 0.3, 0.2) if pine else Color(0.3, 0.5, 0.14), "leaf")]]], true)
		# A gatherable rock: the rock (surface 0) and its five ore crystals (surface 1).
		"node_copper", "node_iron", "node_ember":
			var ores: Array = []
			for i in 5:
				var a := TAU * i / 5.0
				var rot := Vector3(deg_to_rad(30.0 * cos(a)), 0, deg_to_rad(30.0 * sin(a)))
				ores.append([mesh("ore"), Transform3D(Basis.from_euler(rot).scaled(Vector3.ONE * 1.3), Vector3(cos(a) * 0.7, 0.5 + (i % 2) * 0.35, sin(a) * 0.7)), Color.WHITE])
			var rock_part := [mesh("rock"), Transform3D(Basis.from_scale(Vector3(1.1, 1.2, 1.1)), Vector3.ZERO), Color.WHITE]
			var rm := MeshKit.merge([[rock_part], ores])
			rm.surface_set_material(0, mat("stone_solo", Color(0.4, 0.38, 0.36)))
			rm.surface_set_material(1, ore_mat(key.trim_prefix("node_")))
			m = rm
		# A herb plant: three sprigs.
		"node_herb":
			var sprigs: Array = []
			for i in 3:
				sprigs.append([mesh("herb"), Transform3D(Basis.from_scale(Vector3.ONE * 1.5), Vector3(cos(i * 2.1) * 0.25, 0, sin(i * 2.1) * 0.25)), Color.WHITE])
			m = MeshKit.merge([sprigs])
		"beast_deer", "beast_boar":
			m = _beast_mesh(key == "beast_deer")
		"ripple":
			var t := TorusMesh.new()
			t.inner_radius = 0.7
			t.outer_radius = 0.85
			t.rings = 24  # a thin ring on the water, seen from across a pool: the stock 64 by 32 held 115 KB of video for it
			t.ring_segments = 6
			m = t
	MeshKit.keep_arrays = keep
	_meshes[key] = m
	return m


## The land is left behind (world.gd, on phones): its shapes and materials go, but for what something still wears. They
## are made again when a chunk next asks.
static func shed() -> void:
	if ResourceLoader.has_cached("res://scripts/mj_figure.gd"):
		(load("res://scripts/mj_figure.gd") as GDScript).call(&"shed_land_outfits")
	_meshes.clear()
	MeshKit._arrays.clear()
	for k in MeshKit._cache.keys():
		var m: Mesh = MeshKit._cache[k]
		if m == null or m.get_reference_count() <= 2:
			MeshKit._cache.erase(k)
	Mats.shed("kit|")


## A deer or boar in one mesh: hide (surface 0) and, for the deer, antlers (surface 1).
static func _beast_mesh(deer: bool) -> ArrayMesh:
	var h := 0.85 if deer else 0.55
	var id := Transform3D.IDENTITY
	var body: Array = [[MeshKit.tube(PackedVector3Array([Vector3(0, h, 0.65), Vector3(0, h + 0.05, 0.35), Vector3(0, h + 0.05, -0.3), Vector3(0, h, -0.6)]),
		PackedFloat32Array([0.1, 0.27, 0.29, 0.15]) if deer else PackedFloat32Array([0.14, 0.32, 0.36, 0.2]), 8), id, Color.WHITE]]
	for sx in [-1.0, 1.0]:
		for sz in [-0.42, 0.45]:
			body.append([MeshKit.lathe([[0.03, 0.0], [0.05, h * 0.5], [0.07, h]], 5), Transform3D(Basis.IDENTITY, Vector3(0.15 * sx, 0, sz)), Color.WHITE])
	var head_at := Vector3(0, h + (0.55 if deer else 0.1), -0.85)
	body.append([MeshKit.tube(PackedVector3Array([Vector3(0, h, -0.5), head_at]), PackedFloat32Array([0.14, 0.09]), 6), id, Color.WHITE])
	body.append([MeshKit.tube(PackedVector3Array([head_at + Vector3(0, 0.02, 0.1), head_at + Vector3(0, 0, -0.1), head_at + Vector3(0, -0.06, -0.32)]),
		PackedFloat32Array([0.09, 0.11, 0.05]), 6), id, Color.WHITE])
	var groups: Array = [body]
	if deer:
		var antlers: Array = []
		for sx in [-1.0, 1.0]:
			antlers.append([MeshKit.horn(Vector3.ZERO, Vector3(0.28 * sx, 0.5, 0.05), Vector3(0.1 * sx, 0, 0.12), 0.025, 5),
				Transform3D(Basis.IDENTITY, head_at + Vector3(0.06 * sx, 0.08, 0.05)), Color.WHITE])
		groups.append(antlers)
	var m := MeshKit.merge(groups)
	var kind := "deer" if deer else "boar"
	m.surface_set_material(0, mat("hide_" + kind, Color(0.5, 0.36, 0.22) if deer else Color(0.24, 0.2, 0.18)))
	if deer:
		m.surface_set_material(1, mat("antler", Color(0.8, 0.75, 0.62)))
	return m


## The cel look's own trees, rocks and street props on the desktop tier are made by overworld_dress.gd, loaded when first
## asked for: the phone tier (which keeps the lathe trees) and a look without them never hold that script.
static var _dress: GDScript
## How far a crown's colour is lifted from the region's shade toward ash there (the shade itself is all but ink).
const LEAF_LIFT := 0.42


static func dressed() -> bool:
	# What draws it is in the two add-ons (tools/build.py DESK_FILES and LAND_DIR).
	return Look.cel() and not Look.lean() and Run.Quality.addon() and Run.Quality.land()


## What a climb's script lays its boxes with: the terrain, or on the desktop the carver, which lays modelled pieces.
static func hand(terrain: Node) -> Object:
	return load("res://land/climb_parts.gd").new(terrain) if dressed() and ResourceLoader.exists("res://land/climb_parts.gd") else terrain


static func dress() -> GDScript:
	if _dress == null:
		_dress = load("res://scripts/overworld_dress.gd")
	return _dress


## The cel look's town drawn on that tier (overworld_cel_town.gd), loaded the same way.
static var _town: GDScript


static func town() -> GDScript:
	if _town == null:
		_town = load("res://scripts/overworld_cel_town.gd")
	return _town


## The marked places' own shapes on that tier (overworld_spots.gd), loaded the same way.
static var _spots: GDScript


static func spots() -> GDScript:
	if _spots == null:
		_spots = load("res://scripts/overworld_spots.gd")
	return _spots


## What BOOOKINESS does to the land (land/heal.gd, in the land add-on), loaded the same way.
static var _heal: GDScript


static func heal() -> GDScript:
	if _heal == null:
		_heal = load("res://land/heal.gd")
	return _heal


## The ink line of one of those trees, or null: any other mesh takes the props' line from Look._ink.
static func tree_hull(m: Mesh) -> Material:
	return _dress.tree_hull(m) if _dress != null else null


static func near_mat(m: Mesh, own: Material) -> Material:
	return _dress.near_mat(m, own) if _dress != null else own


static func _part(parent: Node3D, m: Mesh, pos: Vector3, material: Material, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	mi.material_override = material
	parent.add_child(mi)
	return mi

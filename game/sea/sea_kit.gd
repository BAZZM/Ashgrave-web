extends RefCounted

## The models of the Nowt Sea (parts.bin, made by tools/sea_parts.py; its head tells the file's shape) and the look of its people.

const Kit := preload("res://scripts/overworld_kit.gd")
const Paint := preload("res://scripts/mats.gd")
const FILE := "res://sea/parts.bin"
const GLOWS := ["glow", "boat_glow", "quay_glow", "rival_glow", "whirl_glow", "ring_glow", "rocket_glow", "crown_glow", "barge_glow"]

## The people's rows for rig.json (docs/CONTENT_DATA.md), which is in the full core pack: they join its table when the ship is
## stood up. Their clothes are in models/mod_manifest.json as npc_<id> (tools/tailor_import.py TOWN), like everyone's.
const ROW := {"own_head": true, "face": 0.5, "skin": 1, "fire": "none", "head": 0.82, "bulk": 1.0, "tall": 1.0, "hunch": 2.0, "arm": 1.05, "clash": 1.1}
const FIGURES := {
	"npc_peg": {"base": "rogue", "bulk": 1.05, "tall": 0.95, "hunch": 6.0, "parts": [["WideHat", "helm"], ["RagCape", "cloak"]]},
	"npc_halyard": {"base": "mage", "head": 0.78, "tall": 1.05, "hunch": 0.0, "skin": 2, "parts": [["LA_CoatTails", "cloak"]]},
	"npc_verna": {"base": "rogue", "bulk": 1.08, "skin": 0, "parts": [["Scarf", "helm"], ["Apron", "belt"]]},
	"npc_binh": {"base": "rogue", "tall": 0.96, "parts": [["Scarf", "mantle"], ["Satchel", "belt"]]},
	"npc_hand": {"base": "rogue", "parts": [["OpenHood", "helm"], ["KnifeBelt", "belt"]]},
	"npc_maud": {"base": "rogue", "tall": 1.04, "hunch": 0.0, "parts": [["LA_BanditSword", "weapon"], ["WideHat", "helm"], ["LA_CoatTails", "cloak"]]},
	"npc_nowt": {"base": "mage", "head": 0.86, "bulk": 1.1, "tall": 0.86, "hunch": 0.0, "parts": [["LA_CoatTails", "cloak"]]},
	"npc_wyn": {"base": "rogue", "bulk": 1.08, "tall": 0.92, "hunch": 7.0, "parts": [["Scarf", "mantle"], ["Apron", "belt"]]},
	"npc_spark": {"base": "rogue", "parts": [["KnifeBelt", "belt"]]},
}
const LOOKS := {
	"peg": [0.95, "#4E6E86", "#D23A2A"], "halyard": [1.05, "#27304F", "#D9A441"], "verna": [1.0, "#8A5A34", "#D23A2A"],
	"binh": [0.96, "#B9A57A", "#43654C"], "hand": [0.97, "#2C3557", "#D23A2A"],
	"maud": [1.08, "#D23A2A", "#D9A441"], "spark": [0.96, "#E8B23A", "#D23A2A"],
	"nowt": [0.86, "#7A2438", "#D9A441"], "wyn": [0.92, "#3FA58A", "#E8B23A"],
}

static var _head := {}
static var _data: PackedByteArray
static var _meshes := {}


static func forget() -> void:
	_head = {}
	_data = PackedByteArray()
	_meshes = {}


## A part as a mesh with its colours in its corners; with `ink` the directions its line is pushed in CUSTOM0.
static func mesh(key: String) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	if _head.is_empty():
		_data = FileAccess.get_file_as_bytes(FILE)
		var top := _data.decode_u32(0)
		_head = JSON.parse_string(_data.slice(4, 4 + top).get_string_from_utf8())
		_data = _data.slice(4 + top)
	var h: Dictionary = _head[key]
	var at := int(h.at)
	var n := int(h.verts) * 12
	var cols := PackedColorArray()
	for r: Array in h.runs:
		var one := PackedColorArray()
		one.resize(int(r[1]))
		one.fill(Color(str(r[0])))
		cols.append_array(one)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _data.slice(at, at + n).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = _data.slice(at + n, at + n * 2).to_vector3_array()
	a[Mesh.ARRAY_COLOR] = cols
	at += n * 2
	var flags := 0
	if int(h.ink) == 1:
		if Kit.dressed():
			a[Mesh.ARRAY_CUSTOM0] = _data.slice(at, at + n).to_float32_array()
			flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		at += n
	a[Mesh.ARRAY_INDEX] = _data.slice(at, at + int(h.index) * 4).to_int32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	_meshes[key] = m
	return m


## A part standing in the world: lit by its own colours, or shining by them, with the drawn line on the desktop tier.
static func put(to: Node3D, key: String, at := Vector3.ZERO, line := 0.03) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(key)
	mi.position = at
	if key in GLOWS:
		mi.material_override = Paint.std({"albedo_color": Color.WHITE, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED,
			"vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true}, "sea|glow")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		mi.material_override = Kit.baked_mat()
		if Kit.dressed() and line > 0.0:
			mi.material_overlay = Paint.shaded("celhull", {"width": line, "far_k": 4.0}, "sea|hull|%.3f" % line)
	to.add_child(mi)
	return mi


## White wool dyed: the parts made in white and grey (ball, sleeve) in a colour of their own.
static func dyed(col: String) -> StandardMaterial3D:
	return Paint.std({"albedo_color": Color(col), "roughness": 0.9, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true}, "sea|wool|" + col)


static func person(to: Node3D, id: String) -> Node3D:
	teach()
	var l: Array = LOOKS[id]
	return FighterVisual.add_foe(to, "npc_" + id, {"style": "duelist", "scale": l[0], "body": Color(str(l[1])), "accent": Color(str(l[2])),
		"over": {"plume": false, "half_cape": false, "cape": 0.6}})


static func teach() -> void:
	var rig: Dictionary = Content.file("rig")
	if not (rig.figures as Dictionary).has("npc_maud"):  # the table is read-only: a copy with ours in it takes its place
		var figures: Dictionary = (rig.figures as Dictionary).duplicate()
		for k: String in FIGURES:
			figures[k] = ROW.merged(FIGURES[k], true)
		rig = rig.duplicate()
		rig["figures"] = figures
		Content._files["rig"] = rig

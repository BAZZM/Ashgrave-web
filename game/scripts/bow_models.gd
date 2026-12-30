extends RefCounted
## The hero's bows as models of their own (models/wpn_<bow>.glb, tools/land_blades.py; docs/RANGED.md, "How a bow looks").
## overworld_shots.gd `_hold` puts up a plain bow of tubes and calls `put`: the model takes its place once it has been
## fetched, as the figures' weapons are. Until then, and without it, the plain one is drawn. In the east's pack.

const MJ := preload("res://scripts/mj_figure.gd")
const Looks := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")


## `node`: what holds the plain bow (all its children so far are it), its back toward -Z. `made`: the bow's row of items.json.
static func put(node: Node3D, made: Dictionary) -> void:
	for id: String in Items.RANGED:
		if Items.RANGED[id].name == made.get("name", ""):
			var plain: Array = node.get_children().map(func(n: Node) -> int: return n.get_instance_id())
			MJ._fetch_file("wpn_%s.glb" % id, _arrived.bind(node.get_instance_id(), plain, "wpn_%s.glb" % id))
			return


static func _arrived(at: int, plain: Array, file: String) -> void:
	var node := instance_from_id(at) as Node3D
	var model := MJ._scene(file) if node != null and not node.is_queued_for_deletion() else null
	if model == null:
		return
	for id: int in plain:
		var old := instance_from_id(id) as Node3D
		if old != null:
			old.visible = false
	dress(model)
	model.rotation.y = PI  # kept with the back toward +Z, as every weapon's front is
	node.add_child(model)


## The drawn look on a model as it came from its file.
static func dress(model: Node3D) -> void:
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			m.set_surface_override_material(i, _paint(src.resource_name, src.albedo_color))


static func _paint(what: String, c: Color) -> Material:
	if what == "string":  # at rest; the land draws its own, pulled back
		return Mats.std({"albedo_color": Color(0, 0, 0, 0), "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, "alpha_scissor_threshold": 0.5}, "bow|none")
	if what.begins_with("ember"):
		return Mats.std({"albedo_color": c, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}, "bow|glow|" + c.to_html(false))
	var img := Image.create(1, 1, false, Image.FORMAT_RGB8)
	img.fill(c)
	var mat := Mats.fresh_shaded("mjcel", {"tex": ImageTexture.create_from_image(img)})
	if Mats.cel() and not Looks.lean():
		mat.next_pass = Looks.hull(0.0)
	return mat

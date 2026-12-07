extends RefCounted
## The glow and beam over a drop, coloured by rarity: `loot_beam(parent, pos, rarity)`, called by overworld_loot.gd.
## In the ink-and-cel look it is the effects script's (fx.gd: an inked column of rising streaks and a turning ring at its
## foot, ash grey, bone, blood, ember gold). The other looks keep the soft glow below.
## Common: a grey glow on the ground only. Uncommon, rare, legendary: a beam, taller with the rarity.
## Shared meshes and one material per rarity and part (Mats.put/peek), so a hundred drops cost no new resources.

const Mats := preload("res://scripts/mats.gd")
const Loot := preload("res://scripts/loot.gd")
static var Fx: GDScript = load("res://scripts/fx.gd") if Mats.cel() else null  # the cel look's effects, loaded only in that look (its code costs memory)

const BEAM_H := {"common": 0.0, "uncommon": 1.6, "rare": 2.8, "legendary": 4.4}

static var _disc: QuadMesh
static var _beam: CylinderMesh


static func loot_beam(parent: Node3D, pos: Vector3, rarity: String) -> Node3D:
	if Mats.cel():
		return Fx.loot_beam(parent, pos, rarity)
	if _disc == null:
		_disc = QuadMesh.new()
		_disc.size = Vector2(1.5, 1.5)
		_disc.orientation = PlaneMesh.FACE_Y
		_beam = CylinderMesh.new()
		_beam.top_radius = 0.035
		_beam.bottom_radius = 0.11
		_beam.height = 1.0
		_beam.radial_segments = 6
		_beam.rings = 1
		_beam.cap_top = false
		_beam.cap_bottom = false
	var root := Node3D.new()
	root.name = "LootBeam"
	root.position = pos
	var disc := MeshInstance3D.new()
	disc.mesh = _disc
	disc.position.y = 0.04
	disc.material_override = _mat("disc", rarity)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var ring := MeshInstance3D.new()
	ring.mesh = _disc
	ring.position.y = 0.05
	ring.material_override = _mat("ring", rarity)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	var h: float = BEAM_H.get(rarity, 0.0)
	if h > 0.0:
		var beam := MeshInstance3D.new()
		beam.mesh = _beam
		beam.scale = Vector3(1.0 + 0.25 * Loot.rank(rarity), h, 1.0 + 0.25 * Loot.rank(rarity))
		beam.position.y = h * 0.5
		beam.material_override = _mat("beam", rarity)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(beam)
	parent.add_child(root)
	return root


## One unshaded, see-through material per part and rarity; the colour is set after the look has had its say, so the
## cel look keeps ember gold for legendary (Mats.cel_color would make it ember).
static func _mat(part: String, rarity: String) -> Material:
	var key := "loot_ring" if part == "ring" else "loot_%s_%s" % [part, rarity]
	if not Mats.has(key):
		var g := Gradient.new()
		var tex := GradientTexture2D.new()
		tex.width = 32
		tex.height = 32
		if part == "ring":
			# An ink ring round the glow: the cel look's line, so a grey or bone glow still reads on pale ground.
			tex.fill = GradientTexture2D.FILL_RADIAL
			tex.fill_from = Vector2(0.5, 0.5)
			tex.fill_to = Vector2(1.0, 0.5)
			g.set_color(0, Color(1, 1, 1, 0.0))
			g.set_color(1, Color(1, 1, 1, 0.0))
			g.add_point(0.6, Color(1, 1, 1, 0.0))
			g.add_point(0.66, Color(1, 1, 1, 0.9))
			g.add_point(0.74, Color(1, 1, 1, 0.9))
			g.add_point(0.8, Color(1, 1, 1, 0.0))
		elif part == "disc":
			tex.fill = GradientTexture2D.FILL_RADIAL
			tex.fill_from = Vector2(0.5, 0.5)
			tex.fill_to = Vector2(1.0, 0.5)
			g.set_color(0, Color(1, 1, 1, 0.85))
			g.set_color(1, Color(1, 1, 1, 0.0))
			g.add_point(0.45, Color(1, 1, 1, 0.55))
		else:
			tex.fill_from = Vector2(0.5, 0.0)
			tex.fill_to = Vector2(0.5, 1.0)
			g.set_color(0, Color(1, 1, 1, 0.0))
			g.set_color(1, Color(1, 1, 1, 0.75))
		tex.gradient = g
		var m := Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
			"cull_mode": BaseMaterial3D.CULL_DISABLED, "albedo_texture": tex, "no_depth_test": false, "disable_fog": true})
		m.albedo_color = Mats.CEL_INK if part == "ring" else Loot.color(rarity)
		Mats.put(key, m)
	return Mats.peek(key)

extends RefCounted
## Jamsheed's slam marks: `slam_warning(parent, pos, radius, seconds)` and `slam_impact(parent, pos, radius)`.
## In the ink-and-cel look both are the effects script's (fx.gd: a pooled blood ring that fills and flickers toward the
## blow; a shockwave, dust and thrown stones). The other looks keep the first drawing below:
## slam_warning: a blood-red ring on the ground at `pos`, `radius` wide, filling inward with red until `seconds` have
## passed, then gone. slam_impact: a shockwave ring of ink and ash out past `radius`, a pale flash and flying stones.
## Both are added under `parent` and free themselves (the cel look's are pooled and hide themselves).

const Mats := preload("res://scripts/mats.gd")
const FX := "res://scripts/fx.gd"  # loaded at the first slam, not with Jamsheed (10 Dec, phone tier)
const BLOOD := Color("#B3121B")
const INK := Color("#0E0C0B")
const ASH := Color("#8A8580")
const BONE := Color("#E8E0CF")


static func _flat(c: Color) -> StandardMaterial3D:
	return Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": c,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED})


static func _ring(r: float, width: float, mat: Material) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = maxf(r - width, 0.01)
	t.outer_radius = r
	t.rings = 40
	t.ring_segments = 4
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = mat
	mi.scale = Vector3(1.0, 0.15, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _disc(mat: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 0.02
	c.radial_segments = 32
	c.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func slam_warning(parent: Node, pos: Vector3, radius: float, seconds: float) -> Node3D:
	if Mats.cel():
		return (load(FX) as GDScript).call(&"slam_warning", parent, pos, radius, seconds)
	var root := Node3D.new()
	root.name = "SlamWarning"
	parent.add_child(root)
	root.global_position = pos + Vector3(0, 0.12, 0)
	var ring := _ring(radius, 0.22, _flat(Color(BLOOD.r, BLOOD.g, BLOOD.b, 0.95)))
	root.add_child(ring)
	var ring2 := _ring(radius * 0.55, 0.08, _flat(Color(BLOOD.r, BLOOD.g, BLOOD.b, 0.7)))
	root.add_child(ring2)
	var fill := _disc(_flat(Color(BLOOD.r, BLOOD.g, BLOOD.b, 0.42)))
	fill.scale = Vector3(0.05, 1.0, 0.05)
	root.add_child(fill)
	var tw := root.create_tween()
	tw.tween_property(fill, "scale", Vector3(radius, 1.0, radius), seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ring2, "scale", Vector3(1.8, 0.15, 1.8), seconds)
	tw.tween_callback(root.queue_free)
	return root


static func slam_impact(parent: Node, pos: Vector3, radius: float) -> Node3D:
	if Mats.cel():
		return (load(FX) as GDScript).call(&"slam_impact", parent, pos, radius)
	var root := Node3D.new()
	root.name = "SlamImpact"
	parent.add_child(root)
	root.global_position = pos + Vector3(0, 0.1, 0)
	var wave := _ring(1.0, 0.25, Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": INK,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED}))
	wave.scale = Vector3(radius * 0.4, 1.2, radius * 0.4)
	root.add_child(wave)
	var wave2 := _ring(1.0, 0.12, Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": ASH,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED}))
	wave2.scale = Vector3(radius * 0.3, 2.0, radius * 0.3)
	root.add_child(wave2)
	var flash := _disc(Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": Color(BONE.r, BONE.g, BONE.b, 0.8),
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED}))
	flash.scale = Vector3(radius * 0.9, 1.0, radius * 0.9)
	root.add_child(flash)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(wave, "scale", Vector3(radius * 1.6, 1.2, radius * 1.6), 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(wave.material_override, "albedo_color:a", 0.0, 0.6).set_delay(0.15)
	tw.tween_property(wave2, "scale", Vector3(radius * 2.1, 2.0, radius * 2.1), 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(wave2.material_override, "albedo_color:a", 0.0, 0.7)
	tw.tween_property(flash.material_override, "albedo_color:a", 0.0, 0.25)
	var stone := Mats.std({"albedo_color": ASH.darkened(0.3), "roughness": 1.0})
	var cube := BoxMesh.new()
	cube.size = Vector3(0.22, 0.18, 0.2)
	for k in 10:
		var rock := MeshInstance3D.new()
		rock.mesh = cube
		rock.material_override = stone
		var a := TAU * k / 10.0 + randf() * 0.4
		var out := Vector3(cos(a), 0, sin(a)) * radius * randf_range(0.8, 1.4)
		rock.position = out * 0.3
		rock.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		root.add_child(rock)
		var up := out * 0.65 + Vector3(0, randf_range(1.2, 2.4), 0)
		tw.tween_property(rock, "position", up, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(rock, "position", out + Vector3(0, -0.1, 0), 0.35).set_delay(0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(rock, "rotation", rock.rotation + Vector3(4, 3, 0), 0.65)
	tw.chain().tween_interval(0.25)
	tw.chain().tween_callback(root.queue_free)
	return root

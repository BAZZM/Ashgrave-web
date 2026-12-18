extends RefCounted
## Loot on the ground (owner's brief section 5; docs/CONTENT_DATA.md, "Loot"). A land fight's drops (Run.on_win with
## `ground`, laid by Overworld.lay_loot) lie where the foe fell: the item's icon (Art) on a billboard, or a small shape
## when there is no icon, over a glow and a beam in the rarity's colour (Fx.loot_beam). Walking over one picks it up
## (Loot.grant) with a pop-up of its name. Everything on the ground goes when the hero enters another region, or after
## LIFETIME. Pickups and pop-ups are pooled: a node is hidden and kept, not freed, and dressed again for the next drop.
## Made by Overworld at the first drop, so a land without loot has none of this.

const Mats := preload("res://scripts/mats.gd")
const Art := preload("res://scripts/art.gd")
const Loot := preload("res://scripts/loot.gd")
const Look := preload("res://scripts/look.gd")
## loot_fx.gd draws the glow and beam (the effects script's in the cel look).
const Fx := preload("res://scripts/loot_fx.gd")

const PICK_R := 1.5
const LIFETIME := 300.0
const POP_TIME := 2.4
const ICON_M := 0.55

var ow: Node3D
var root: Node3D
var live: Array = []
var _spare: Array = []
var _pops: Array = []
var _spare_pops: Array = []
static var _shape_mat_mesh: Mesh
static var _shape_gear_mesh: Mesh


func _init(owner_world: Node3D) -> void:
	ow = owner_world
	root = Node3D.new()
	root.name = "GroundLoot"
	ow.add_child(root)


func _say(text: String) -> void:
	if ow.get("bots") != null:
		print(text)


## Lay drops ({"id", "n", "rarity"}) in a small ring around `at`.
func drop(at: Vector3, drops: Array) -> void:
	for i in drops.size():
		var d: Dictionary = drops[i]
		var ang := float(i) * 2.399 + Loot.rng().randf() * 0.6
		var r := 0.55 + 0.3 * float(i)
		var p := at + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		p.y = Land.walk_height(p.x, p.z)
		_spawn(p, d)
		_say("LOOT drop %s x%d %s at=%.1f,%.1f" % [d.id, int(d.n), d.rarity, p.x, p.z])


func _spawn(p: Vector3, d: Dictionary) -> void:
	var k: Dictionary = _spare.pop_back() if not _spare.is_empty() else _make()
	k.d = d
	k.t = 0.0
	k.pos = p
	var node: Node3D = k.node
	node.position = p
	node.visible = true
	if k.rarity != d.rarity:
		if k.beam != null:
			(k.beam as Node).queue_free()
		k.beam = Fx.loot_beam(node, Vector3.ZERO, d.rarity)
		k.rarity = d.rarity
	var tex := Art.icon(d.id)
	var spr: Sprite3D = k.sprite
	var shape: MeshInstance3D = k.shape
	spr.visible = tex != null
	shape.visible = tex == null
	if tex != null:
		spr.texture = tex
		spr.pixel_size = ICON_M / maxf(tex.get_width(), 1.0)
		spr.modulate = Color.WHITE
	else:
		shape.mesh = _shape_gear_mesh if Loot.is_item(d.id) else _shape_mat_mesh
		shape.material_override = _shape_mat(d.rarity)
	live.append(k)


func _make() -> Dictionary:
	if _shape_mat_mesh == null:
		var s := SphereMesh.new()
		s.radius = 0.22
		s.height = 0.34
		s.radial_segments = 6
		s.rings = 3
		_shape_mat_mesh = s
		var b := PrismMesh.new()
		b.size = Vector3(0.22, 0.85, 0.07)
		_shape_gear_mesh = b
	var node := Node3D.new()
	node.name = "Pickup"
	root.add_child(node)
	var spr := Sprite3D.new()
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.shaded = false
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.position.y = 0.6
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(spr)
	var shape := MeshInstance3D.new()
	shape.position.y = 0.5
	if Mats.cel():
		shape.material_overlay = Look.hull_prop()  # too small for the look's own ink pass (Look._inkable): inked here
	node.add_child(shape)
	return {"node": node, "sprite": spr, "shape": shape, "beam": null, "rarity": "", "d": {}, "t": 0.0, "pos": Vector3.ZERO}


## The shape's colour: the rarity's, lit (toon in the cel look), kept as the rarity's colour in every look.
static func _shape_mat(rarity: String) -> Material:
	var key := "loot_shape_" + rarity
	if not Mats.has(key):
		var c := Loot.color(rarity)
		var m := Mats.fresh({"albedo_color": c, "roughness": 0.6})
		m.albedo_color = c
		if Loot.rank(rarity) >= 2:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = 0.6
		Mats.put(key, m)
	return Mats.peek(key)


func tick(delta: float) -> void:
	var hp: Vector3 = ow.get("hero_pos")
	for i in range(live.size() - 1, -1, -1):
		var k: Dictionary = live[i]
		k.t = float(k.t) + delta
		var bob := sin(float(k.t) * 2.6) * 0.08
		(k.shape as Node3D).position.y = 0.5 + bob
		(k.shape as Node3D).rotation.y = float(k.t) * 1.8
		(k.sprite as Node3D).position.y = 0.6 + bob
		var p: Vector3 = k.pos
		if Vector2(p.x - hp.x, p.z - hp.z).length() < PICK_R and absf(p.y - hp.y) < 2.5:
			_collect(i)
		elif float(k.t) > LIFETIME:
			_release(i)
	for i in range(_pops.size() - 1, -1, -1):
		var q: Dictionary = _pops[i]
		q.t = float(q.t) + delta
		var l: Label3D = q.node
		var f := clampf(float(q.t) / POP_TIME, 0.0, 1.0)
		l.position = (q.pos as Vector3) + Vector3(0, 1.4 + 1.1 * (1.0 - pow(1.0 - f, 2.0)), 0)
		var a := 1.0 if f < 0.6 else 1.0 - (f - 0.6) / 0.4
		l.modulate.a = a
		l.outline_modulate.a = a
		if f >= 1.0:
			l.visible = false
			_pops.remove_at(i)
			_spare_pops.append(q)


func _collect(i: int) -> void:
	var k: Dictionary = live[i]
	var d: Dictionary = k.d
	var text := Loot.grant(d)
	Run.save()
	_pop(k.pos, text, d.rarity)
	var sfx: Variant = ow.get("sfx")
	if sfx != null:
		sfx.play("pickup", -4.0)
	_say("LOOT got %s x%d %s mat=%d owned=%s gold=%d" % [d.id, int(d.n), d.rarity, Run.mat(d.id), Run.data.inventory.has(d.id), int(Run.data.gold)])
	_release(i)


func _release(i: int) -> void:
	var k: Dictionary = live[i]
	(k.node as Node3D).visible = false
	live.remove_at(i)
	_spare.append(k)


## The pop-up: the drop's name rising and fading over the spot, in its rarity's colour with an ink outline.
func _pop(at: Vector3, text: String, rarity: String) -> void:
	var q: Dictionary
	if not _spare_pops.is_empty():
		q = _spare_pops.pop_back()
	else:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = false
		l.font_size = 64
		l.outline_size = 18
		l.pixel_size = 0.0055
		l.render_priority = 10
		l.outline_render_priority = 9
		if ResourceLoader.exists("res://fonts/cinzel-700.woff2"):
			l.font = load("res://fonts/cinzel-700.woff2")
		root.add_child(l)
		q = {"node": l}
	var lb: Label3D = q.node
	lb.text = text
	var c := Loot.color(rarity)
	lb.modulate = c if rarity != "common" else Color(0.86, 0.84, 0.8)
	lb.outline_modulate = Color("#0E0C0B")
	lb.visible = true
	q.t = 0.0
	q.pos = at
	lb.position = at + Vector3(0, 1.4, 0)
	_pops.append(q)


## Everything on the ground goes (a region change); the nodes stay for the next drops.
## `grant`: what is still lying there goes into the bag first, so walking on after a fight loses nothing.
func clear(grant := false) -> void:
	if live.is_empty():
		return
	for i in range(live.size() - 1, -1, -1):
		if grant:
			var d: Dictionary = live[i].d
			Loot.grant(d)
			_say("LOOT kept %s x%d" % [d.id, int(d.n)])
		_release(i)
	if grant:
		Run.save()
	_say("LOOT cleared")

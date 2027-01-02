extends RefCounted
## Loot on the ground (owner's brief section 5; docs/CONTENT_DATA.md, "Loot"). A land fight's drops (Run.on_win with
## `ground`, laid by Overworld.lay_loot) lie where the foe fell: the item's icon (Art) on a billboard, or a small shape
## when there is no icon, over a glow and a beam in the rarity's colour (Fx.loot_beam). Walking over one picks it up
## (Loot.grant). A region change packs remaining drops. Unclaimed drops expire after LIFETIME.
## The cel HUD lists recent finds. Other looks retain pooled pop-ups over the pickup position.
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
var _finds: Array = []
const SHOW := 3
const READ_TIME := 4.0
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
		p = _pickup_spot(p)
		_spawn(p, d)
		_say("LOOT drop %s x%d %s at=%.1f,%.1f" % [d.id, int(d.n), d.rarity, p.x, p.z])


## A free endpoint can still be across a wall. Keep the ring if the hero can
## walk straight into pickup range. Otherwise stop on the approach side.
func _pickup_spot(p: Vector3) -> Vector3:
	var hero: Vector3 = ow.hero_pos
	p.y = ow.walk_y(p.x, p.z)
	var free: bool = ow.mover.is_free(p)
	var last := hero
	var distance := Vector2(p.x - hero.x, p.z - hero.z).length()
	var steps := ceili(distance / 0.35)
	for i in steps:
		if free and _in_range(last, p):
			return p
		var q := hero.lerp(p, float(i + 1) / steps)
		if not ow.mover.is_free(q):
			break
		q.y = ow.walk_y(q.x, q.z)
		last = q
	return last


func _in_range(hp: Vector3, p: Vector3) -> bool:
	return Vector2(p.x - hp.x, p.z - hp.z).length() < PICK_R and absf(p.y - hp.y) < 2.5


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
	for i in range(mini(SHOW, _finds.size()) - 1, -1, -1):
		_finds[i].age += delta
		if _finds[i].age >= READ_TIME:
			_finds.remove_at(i)
	var picked := false
	for i in range(live.size() - 1, -1, -1):
		var k: Dictionary = live[i]
		k.t = float(k.t) + delta
		var bob := sin(float(k.t) * 2.6) * 0.08
		(k.shape as Node3D).position.y = 0.5 + bob
		(k.shape as Node3D).rotation.y = float(k.t) * 1.8
		(k.sprite as Node3D).position.y = 0.6 + bob
		var p: Vector3 = k.pos
		if _in_range(hp, p):
			_collect(i)
			picked = true
		elif float(k.t) > LIFETIME:
			_release(i)
	if picked:
		_finish()
		var sfx: Variant = ow.get("sfx")
		if sfx != null:
			sfx.play("pickup", -4.0)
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
	_grant(d, k.pos, false)
	got += 1
	_say("LOOT got %s x%d %s mat=%d owned=%s gold=%d" % [d.id, int(d.n), d.rarity, Run.mat(d.id), Run.data.inventory.has(d.id), int(Run.data.gold)])
	_release(i)


## The same grant handles a pickup and items packed on a region change.
## Use the actual inventory changes to distinguish spares, sales and new gear.
func _grant(d: Dictionary, at: Vector3, packed: bool) -> void:
	var id: String = d.id
	var gold := int(Run.data.gold)
	var owned: bool = Run.data.inventory.has(id)
	var spares := Run.spares(id)
	var text := Loot.grant(d)
	if not Look.cel():
		if not packed:
			_pop(at, text, d.rarity)
		return
	if text.is_empty():
		return
	var note := ""
	if not Craft.MATS.has(id):
		var parts := PackedStringArray()
		if not owned and Run.data.inventory.has(id):
			parts.append("Compare in Bag" if Run.can_use(id) else Items.gate_label(id))
		if Run.spares(id) > spares:
			parts.append("Combine at the smith")
		if int(Run.data.gold) > gold:
			parts.append("Sold for %d garlic" % (int(Run.data.gold) - gold))
		note = "   •   ".join(parts)
	_finds.append({"id": id, "title": Loot.label(d), "rarity": d.rarity, "packed": packed, "note": note, "age": 0.0})


## Read the bag after the entire pile has been collected. A second ingredient
## from the same pile can unlock the recipe suggested by the first.
func _finish() -> void:
	Run.save()
	for row in _finds:
		if Craft.MATS.has(row.id):
			row.note = _use(row.id)


static func _use(id: String) -> String:
	var best := {}
	var score := INF
	for r: Dictionary in Craft.RECIPES:
		if not r["in"].has(id) or Craft.already_has(r):
			continue
		var gap := maxi(0, int(r.level) - Run.skill(r.skill))
		var rank := float(gap * 100 + int(r.level))
		if Craft.blocker(r).is_empty():
			rank -= 1000.0
		if rank < score:
			best = r
			score = rank
	if best.is_empty():
		return "Sell for %d garlic each" % int(Craft.MATS[id].price)
	var skill: String = Craft.SKILLS[best.skill].name
	var recipe := Craft.label(best)
	if Craft.blocker(best).is_empty():
		return "%s   •   Make %s now" % [skill, recipe]
	if Run.skill(best.skill) < int(best.level):
		return "%s   •   %s %d" % [recipe, skill, best.level]
	var missing := Craft.missing_material(best)
	if missing != "":
		return "%s   •   Need %d %s" % [recipe, int(best["in"][missing]) - Run.mat(missing), Craft.MATS[missing].name]
	return "%s   •   %s" % [recipe, Craft.blocker(best)]


## One legible row per find, even when several drops share the same position.
func draw_finds(h, y: float) -> void:
	for i in mini(SHOW, _finds.size()):
		var row: Dictionary = _finds[i]
		var a := clampf((READ_TIME - float(row.age)) * 2.5, 0.0, 1.0)
		var x := 34.0 - 14.0 * pow(1.0 - minf(1.0, float(row.age) * 6.0), 2)
		var color := Loot.color(row.rarity).lightened(0.42)
		h.draw_rect(Rect2(x, y, 366, 68), Color(0.075, 0.055, 0.068, 0.92 * a))
		h.draw_rect(Rect2(x, y, 4, 68), Color(color, a))
		if not Art.draw_item(h, row.id, Rect2(x + 10, y + 9, 50, 50), a):
			h._diamond(Vector2(x + 35, y + 34), 17.0, Color(color, a))
			h._diamond(Vector2(x + 35, y + 34), 11.0, Color(0.15, 0.09, 0.12, a))
		var tag := "PACKED" if row.packed else ("%d HELD" % Run.mat(row.id) if Craft.MATS.has(row.id) else str(row.rarity).to_upper())
		h._text(row.title, Vector2(x + 69, y + 27), 21, Color(1, 0.94, 0.84, a), false, 195)
		h._text(tag, Vector2(x + 316, y + 26), 15, Color(color, a), true, 80)
		h._text(row.note, Vector2(x + 69, y + 52), 17, Color(0.86, 0.83, 0.78, a), false, 286)
		y += 73.0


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


## How many drops `clear(true)` has put into the bag (the loot robot counts them).
var kept := 0
## How many were walked over and picked up (the same).
var got := 0

## Everything on the ground goes (a region change); the nodes stay for the next drops.
## `grant`: what is still lying there goes into the bag first, so walking on after a fight loses nothing.
func clear(grant := false) -> void:
	if live.is_empty():
		return
	for i in range(live.size() - 1, -1, -1):
		if grant:
			var d: Dictionary = live[i].d
			_grant(d, live[i].pos, true)
			_say("LOOT kept %s x%d" % [d.id, int(d.n)])
			kept += 1
		_release(i)
	if grant:
		_finish()
	_say("LOOT cleared")

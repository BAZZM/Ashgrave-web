extends RefCounted

## The Proving Ground in the Pale Acres (23 Dec 2026, the sixth region for height, after overworld_cinder.gd): the training
## yard of a school that is gone, in the land a new hero starts in, so it teaches the moves in order. Four bundles of
## posts, each a step higher, to jump between; a beam to walk; the roof of the school's gate; a plank from its ridge to a deck in
## the great blossom tree; and a nest in its fork at 12.4 with a cache, for the double jump. Nothing here is higher than a
## fall that can be walked away from. One may walk beneath the beam and through the gate. Red bindings mark what is
## climbed. Built by overworld_terrain.gd (STEP_PROVE), all of it with the chunk PROVE is in the middle of. Heights are
## over GROUND, which land.gd levels. No static variables in here: a script that has one stays in memory for good.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")

const PLANK := Color("#6F5A4C")
const TIMBER := Color("#2C3557")
const PLASTER := Color("#C9C3BC")
const TILE := Color("#39406E")
const RED := Color("#D23A2A")
const LANTERN := Color("#F0B24A")
const BLOSSOM := Color("#E7B4C2")
const STRAW := Color("#8A7A5C")

## [x, z from PROVE, width, depth, top, underside (0: down to the ground), what it is, a roof's rise].
const LEDGES := [
	[-16.0, 10.0, 2.8, 2.8, 1.2, 0.0, "posts"],
	[-12.0, 7.5, 2.8, 2.8, 2.0, 0.0, "posts"],
	[-8.0, 10.0, 2.8, 2.8, 2.8, 0.0, "posts"],
	[-4.0, 7.5, 2.8, 2.8, 3.6, 0.0, "posts"],
	[2.4, 7.5, 10.0, 1.1, 3.6, 3.25, "beam"],
	[9.4, 7.5, 4.0, 4.0, 3.6, 3.2, "deck"],
	[9.0, 2.5, 8.0, 5.0, 5.2, 3.0, "gate", 1.8],
	[4.0, -0.5, 2.0, 6.0, 6.9, 6.6, "plank"],
	[2.5, -7.0, 7.0, 7.0, 8.6, 8.2, "deck"],
	[2.5, -12.2, 4.4, 4.4, 12.4, 12.0, "nest"],
]
## Red rope hangs where a climb begins: [x, z, foot, top].
const ROPES := [[-17.6, 10.0, 0.0, 1.2], [9.4, 5.3, 3.6, 5.2], [2.5, -9.8, 8.6, 12.4]]
## Paper lanterns: [x, z, the height they stand on].
const LANTERNS := [[-19.0, 12.5, 0.0], [11.0, 9.1, 3.6], [5.6, -4.0, 8.6], [14.5, 6.0, 0.0]]
## Straw men to practise on, drawn only: [x, z, turn].
const DUMMIES := [[-12.0, 13.0, 0.4], [-5.0, 13.5, -0.3], [1.0, 12.0, 0.2]]
const TREE := Vector2(2.5, -12.2)
const CACHE := Vector3(3.7, 12.4, -13.4)
const CACHE_ID := "prove_cache"
## In the yard, for a drop from above.
## The scroll of the second step, on the deck in the tree: reached with one jump at a time, and the nest above it wants two.
const SCROLL := Vector3(5.3, 8.6, -9.9)
const FOES := [["thrall", 5.0, 12.0], ["thrall", -9.0, 3.0]]


static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var c: Vector2 = Land.PROVE
	var g := Land.PROVE_Y
	var t: Object = Kit.hand(ow.terrain)  # on the desktop, modelled pieces for the boxes
	if rect.has_point(c):
		var timber := Kit.mat("delf_timber", TIMBER, 0.9, 0.0, true)
		var plank := Kit.mat("canopy_plank", PLANK, 0.95, 0.0, true)
		var red := Kit.mat("delf_rope", RED, 0.9, 0.0, true)
		var glow := Kit.mat("canopy_lantern", LANTERN, 0.8, 1.2)
		var block := Kit.mesh("block")
		for i in LEDGES.size():
			var l: Array = LEDGES[i]
			var at := c + Vector2(l[0], l[1])
			chunk.solids.append(Solids.box(at.x, at.y, 0.0, l[2], l[3], g + l[5] if l[5] > 0.0 else -INF, g + l[4], l[7] if l.size() > 7 else 0.0))
			match l[6]:
				"posts": _posts(t, at, l, g, plank, timber, red, i)
				"beam": _beam(t, chunk, at, l, g, block, plank, timber)
				"deck": _deck(t, chunk, at, l, g, block, plank, timber, i)
				"gate": _gate(t, chunk, at, l, g, block, timber)
				"plank": _plank(t, at, l, g, block, plank, timber)
				"nest": _nest(t, at, l, g, block, plank, timber, red)
		_tree(t, chunk, c + TREE, g, timber)
		for r: Array in ROPES:
			var at := c + Vector2(r[0], r[1])
			var h: float = r[3] - r[2]
			t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.14, h, 0.14)), Vector3(at.x, g + r[2] + h * 0.5, at.y)))
			t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.5, 0.3, 0.5)), Vector3(at.x, g + r[2] + 0.4, at.y)))
		for q: Array in LANTERNS:
			var at := c + Vector2(q[0], q[1])
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.16, 2.3, 0.16)), Vector3(at.x, g + q[2] + 1.15, at.y)))
			t._inst(block, glow, Transform3D(Basis.from_scale(Vector3(0.42, 0.6, 0.42)), Vector3(at.x, g + q[2] + 2.35, at.y)))
		for q: Array in DUMMIES:
			_dummy(t, c + Vector2(q[0], q[1]), g, q[2], block, timber, red)
		# The school's banner by the first posts: a pole and a long strip of cloth.
		var flag := c + Vector2(-19.5, 8.0)
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.14, 5.4, 0.14)), Vector3(flag.x, g + 2.7, flag.y)))
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.1, 0.1, 1.0)), Vector3(flag.x, g + 5.3, flag.y + 0.45)))
		if t.has_method(&"flag"):
			t.flag(Vector3(flag.x, g + 5.28, flag.y + 0.08), -PI * 0.5, 0.85, 3.4, red)
		else:
			t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.05, 3.4, 0.8)), Vector3(flag.x, g + 3.55, flag.y + 0.5)))
		_scroll(ow, chunk, Vector3(c.x + SCROLL.x, g + SCROLL.y, c.y + SCROLL.z), block, timber, plaster_of())
	var cache := c + Vector2(CACHE.x, CACHE.z)
	if rect.has_point(cache) and not Run.data.ow_opened.has(CACHE_ID):
		t.add_chest(chunk, CACHE_ID, Vector3(cache.x, g + CACHE.y, cache.y), PI * 0.25, 120, {"copper_ore": 3, "oak_log": 4, "marigold": 2}, 60)
	for i in FOES.size():
		var at: Vector2 = c + Vector2(FOES[i][1], FOES[i][2])
		var id := "prove_foe%d" % i
		if rect.has_point(at) and Run.respawn_due(id):
			var wild: String = FOES[i][0]
			var f: Dictionary = Land.FOES[wild]
			var pos := Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
			chunk.ents.append({"id": id, "type": "foe", "kind": "wild", "wild": wild, "biome": "meadow", "pos": pos, "home": pos,
				"label": "%s  Lv %d" % [f.name, f.level], "height": 2.2 * float(f.scale), "node": null})


static func plaster_of() -> Material:
	return Kit.mat("crown_plaster", PLASTER, 0.95, 0.0, true)


## A tall hanging scroll on a stand. Read, it gives a new hero the second jump (overworld_hero.gd knows_second).
static func _scroll(ow: Node3D, chunk: Dictionary, at: Vector3, block: Mesh, timber: Material, paper: Material) -> void:
	var t: Node = ow.terrain
	var red := Kit.mat("delf_rope", RED, 0.9, 0.0, true)
	for s in [-0.42, 0.42]:
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.08, 1.6, 0.08)), at + Vector3(s, 0.8, 0)))
	t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(1.1, 0.09, 0.1)), at + Vector3(0, 1.55, 0)))
	t._inst(block, paper, Transform3D(Basis.from_scale(Vector3(0.6, 1.1, 0.04)), at + Vector3(0, 0.92, 0)))
	for y in [0.36, 1.47]:
		t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.7, 0.07, 0.07)), at + Vector3(0, y, 0)))
	# Two footprints going up it, one over the other.
	for k in 2:
		t._inst(block, timber, Transform3D(Basis(Vector3.BACK, 0.3 - 0.6 * k) * Basis.from_scale(Vector3(0.11, 0.26, 0.06)), at + Vector3(-0.1 + 0.2 * k, 0.7 + 0.42 * k, 0.0)))
	chunk.ents.append({"id": "second_step", "type": "spot", "verb": "READ", "pos": at, "label": "The Second Step", "height": 1.8, "node": null, "use": func() -> void: _learn(ow)})


static func _learn(ow: Node3D) -> void:
	if ow.mover.knows_second():
		Run.captions.append("\"Step on the air as if it owes you money.\" You know this one.")
		return
	Run.data["feet"] = {"second": 1}
	Run.captions.append("\"Jump. Then, while nobody is looking, jump again. Step on the air as if it owes you money.\"")
	Run.captions.append("You can jump a second time in the air. The nest above you is the exam.")
	Run.train("agility", 60)
	Sfx.ui("ui_open")
	Run.save()


## A bundle of seven posts, one in the middle and six round it, sawn level and bound in red.
static func _posts(t: Object, at: Vector2, l: Array, g: float, plank: Material, timber: Material, red: Material, seed_: int) -> void:
	var drum := Kit.mesh("drum")
	var w: float = l[2]
	var top: float = l[4]
	var r := w * 0.32
	for i in 7:
		var a := i * TAU / 6.0 + seed_ * 0.4
		var o := Vector2.ZERO if i == 6 else Vector2(cos(a), sin(a)) * r
		t._inst(drum, plank if i % 2 == 0 else timber, Transform3D(Basis.from_scale(Vector3(w * 0.36, top + 0.6, w * 0.36)), Vector3(at.x + o.x, g + top * 0.5 - 0.3, at.y + o.y)))
	t._inst(drum, red, Transform3D(Basis.from_scale(Vector3(w * 1.02, 0.18, w * 1.02)), Vector3(at.x, g + top - 0.4, at.y)))
	if top > 2.0:
		t._inst(drum, red, Transform3D(Basis.from_scale(Vector3(w * 1.02, 0.18, w * 1.02)), Vector3(at.x, g + 0.5, at.y)))


## The beam: one squared log along x on two trestles.
static func _beam(t: Object, chunk: Dictionary, at: Vector2, l: Array, g: float, block: Mesh, plank: Material, timber: Material) -> void:
	var w: float = l[2]
	var top: float = l[4]
	t._inst(block, plank, Transform3D(Basis.from_scale(Vector3(w, 0.34, l[3])), Vector3(at.x, g + top - 0.17, at.y)))
	for s in [-0.28, 0.3]:
		var x: float = at.x + s * w
		for k in [-1.0, 1.0]:
			t._inst(block, timber, Transform3D(Basis(Vector3.RIGHT, 0.22 * k) * Basis.from_scale(Vector3(0.24, top + 0.2, 0.24)), Vector3(x, g + top * 0.5 - 0.2, at.y + k * 0.5)))
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.2, 0.2, 1.5)), Vector3(x, g + top * 0.45, at.y)))
		chunk.obstacles.append(Vector3(x, at.y, 0.35))


## A post from the ground up to `top`.
static func _post(t: Object, x: float, z: float, g: float, top: float, thick: float, block: Mesh, timber: Material) -> void:
	t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(thick, top + 0.8, thick)), Vector3(x, g + top * 0.5 - 0.4, z)))


## Boards on two beams on four posts. The posts stop a body at the ground.
static func _deck(t: Object, chunk: Dictionary, at: Vector2, l: Array, g: float, block: Mesh, plank: Material, timber: Material, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8200 + seed_
	var w: float = l[2]
	var d: float = l[3]
	var top: float = l[4]
	var n := int(d / 0.9)
	for i in n:
		t._inst(block, plank, Transform3D(Basis.from_scale(Vector3(w + rng.randf_range(-0.05, 0.3), 0.16, d / n * 0.9)),
			Vector3(at.x + rng.randf_range(-0.06, 0.06), g + top - 0.08, at.y - d * 0.5 + (i + 0.5) * d / n)))
	for sx in [-1.0, 1.0]:
		var x: float = at.x + sx * w * 0.42
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.3, 0.3, d + 0.3)), Vector3(x, g + top - 0.3, at.y)))
		for sz in [-1.0, 1.0]:
			var z: float = at.y + sz * d * 0.42
			_post(t, x, z, g, top - 0.2, 0.36, block, timber)
			chunk.obstacles.append(Vector3(x, z, 0.28))


## A plank along z: short boards across two poles, on a tall trestle at its middle.
static func _plank(t: Object, at: Vector2, l: Array, g: float, block: Mesh, plank: Material, timber: Material) -> void:
	var d: float = l[3]
	var top: float = l[4]
	var n := int(d / 0.7)
	for i in n:
		t._inst(block, plank, Transform3D(Basis(Vector3.UP, 0.08 * sin(i * 2.3)) * Basis.from_scale(Vector3(l[2], 0.12, 0.56)), Vector3(at.x, g + top - 0.06, at.y + ((i + 0.5) / n - 0.5) * d)))
	for s in [-0.36, 0.36]:
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.16, 0.16, d + 0.4)), Vector3(at.x + s * float(l[2]), g + top - 0.2, at.y)))
	for k in [-1.0, 1.0]:
		t._inst(block, timber, Transform3D(Basis(Vector3.BACK, -0.1 * k) * Basis.from_scale(Vector3(0.22, top, 0.22)), Vector3(at.x + k * 0.75, g + top * 0.5 - 0.2, at.y - d * 0.2)))


## The school's gate: a loft of plaster between dark posts over the way through, under a tiled gable whose slope is the
## slope that holds (solids.gd's rise). The ridge runs along x.
static func _gate(t: Object, chunk: Dictionary, at: Vector2, l: Array, g: float, block: Mesh, timber: Material) -> void:
	var plaster := Kit.mat("crown_plaster", PLASTER, 0.95, 0.0, true)
	var tile := Kit.mat("crown_tile", TILE, 0.85, 0.0, true)
	var w: float = l[2]
	var d: float = l[3]
	var top: float = l[4]
	var foot: float = l[5]
	var rise: float = l[7]
	var h := top - foot
	t._inst(block, plaster, Transform3D(Basis.from_scale(Vector3(w - 0.6, h, d - 0.6)), Vector3(at.x, g + foot + h * 0.5, at.y)))
	for y in [foot + 0.15, top - 0.15]:
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(w - 0.2, 0.3, d - 0.2)), Vector3(at.x, g + y, at.y)))
	for sx in [-0.5, 0.5]:
		for sz in [-1.0, 1.0]:
			var x: float = at.x + sx * (w - 0.6)
			var z: float = at.y + sz * (d * 0.5 - 0.3)
			_post(t, x, z, g, top, 0.5, block, timber)
			chunk.obstacles.append(Vector3(x, z, 0.36))
	var tilt := atan2(rise, d * 0.5 + Solids.BODY)
	var long := (d * 0.5 + 1.1) / cos(tilt)
	for s in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, tilt * s)
		t._inst(block, tile, Transform3D(b * Basis.from_scale(Vector3(w + 1.4, 0.3, long)), Vector3(at.x, g + top + rise, at.y) + b * Vector3(0, -0.15, s * long * 0.5)))
		t._inst(Kit.mesh("gable"), plaster, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(d, rise, 0.4)), Vector3(at.x + s * (w * 0.5 - 0.4), g + top + rise * 0.5 - 0.1, at.y)))
	t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(w + 1.8, 0.3, 0.7)), Vector3(at.x, g + top + rise, at.y)))
	# The school's board hangs over the way through, on the side the road is.
	t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(2.4, 0.9, 0.12)), Vector3(at.x, g + foot - 0.55, at.y + d * 0.5 - 0.2)))
	t._inst(block, plaster, Transform3D(Basis.from_scale(Vector3(2.0, 0.6, 0.14)), Vector3(at.x, g + foot - 0.55, at.y + d * 0.5 - 0.19)))


## The nest in the tree's fork: a small deck with a rail of rope on three sides.
static func _nest(t: Object, at: Vector2, l: Array, g: float, block: Mesh, plank: Material, timber: Material, red: Material) -> void:
	var w: float = l[2]
	var top: float = l[4]
	for i in 5:
		t._inst(block, plank, Transform3D(Basis.from_scale(Vector3(w, 0.16, w / 5.0 * 0.92)), Vector3(at.x, g + top - 0.08, at.y + (i - 2) * w / 5.0)))
	for s in [-1.0, 1.0]:
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.26, 0.26, w + 0.3)), Vector3(at.x + s * w * 0.4, g + top - 0.28, at.y)))
		t._inst(block, timber, Transform3D(Basis(Vector3.BACK, 0.6 * s) * Basis.from_scale(Vector3(0.2, 2.6, 0.2)), Vector3(at.x + s * w * 0.28, g + top - 1.3, at.y)))
		t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.08, 0.08, w)), Vector3(at.x + s * w * 0.5, g + top + 0.7, at.y)))
	t._inst(block, red, Transform3D(Basis.from_scale(Vector3(w, 0.08, 0.08)), Vector3(at.x, g + top + 0.7, at.y - w * 0.5)))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.12, 0.8, 0.12)), Vector3(at.x + sx * w * 0.5, g + top + 0.4, at.y + sz * w * 0.5)))


## The great tree: a trunk to the fork under the nest, four limbs on from there and blossom far over a head up there.
static func _tree(t: Object, chunk: Dictionary, at: Vector2, g: float, bark: Material) -> void:
	var blossom := Kit.mat("prove_blossom", BLOSSOM, 0.95, 0.0, true)
	var drum := Kit.mesh("drum_thin")
	var crown := Kit.mesh("oak")
	t._inst(drum, bark, Transform3D(Basis.from_scale(Vector3(2.7, 12.6, 2.7)), Vector3(at.x, g + 5.9, at.y)))
	t._inst(Kit.mesh("drum"), bark, Transform3D(Basis.from_scale(Vector3(3.6, 1.0, 3.6)), Vector3(at.x, g + 0.3, at.y)))
	chunk.obstacles.append(Vector3(at.x, at.y, 1.35))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	for q: Array in [[0.0, -0.5, 10.4], [2.2, 0.42, 9.6], [4.3, 0.46, 10.0], [1.1, 0.12, 10.6]]:
		var b := Basis(Vector3.UP, float(q[0])) * Basis(Vector3.RIGHT, float(q[1]))
		var foot := Vector3(at.x, g + 11.6, at.y)
		t._inst(drum, bark, Transform3D(b * Basis.from_scale(Vector3(0.9, q[2], 0.9)), foot + b * Vector3(0, float(q[2]) * 0.5, 0)))
		var tip: Vector3 = foot + b * Vector3(0, float(q[2]), 0)
		# Blossom in clouds: several small rounds about each limb's end, none lower than the eye of someone in the nest.
		for k in 5:
			var size := rng.randf_range(1.2, 1.8)
			var o := Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(0.6, 3.0), rng.randf_range(-2.6, 2.6)) if k > 0 else Vector3(0, 1.2, 0)
			t._inst(crown, blossom, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(size, size * 0.8, size)), tip + o - Vector3(0, 3.6 * size * 0.8, 0)), false)


## A straw man on a post, with a red band where to strike.
static func _dummy(t: Object, at: Vector2, g: float, turn: float, block: Mesh, timber: Material, red: Material) -> void:
	var straw := Kit.mat("mire_thatch", STRAW, 0.98, 0.0, true)
	var b := Basis(Vector3.UP, turn)
	var o := Vector3(at.x, g, at.y)
	t._inst(block, timber, Transform3D(b * Basis.from_scale(Vector3(0.16, 1.9, 0.16)), o + Vector3(0, 0.9, 0)))
	t._inst(block, straw, Transform3D(b * Basis.from_scale(Vector3(0.62, 0.9, 0.44)), o + Vector3(0, 1.15, 0)))
	t._inst(block, straw, Transform3D(b * Basis.from_scale(Vector3(1.5, 0.2, 0.2)), o + b * Vector3(0, 1.45, 0)))
	t._inst(block, straw, Transform3D(b * Basis.from_scale(Vector3(0.4, 0.4, 0.4)), o + Vector3(0, 1.85, 0)))
	t._inst(block, red, Transform3D(b * Basis.from_scale(Vector3(0.66, 0.14, 0.48)), o + Vector3(0, 1.25, 0)))

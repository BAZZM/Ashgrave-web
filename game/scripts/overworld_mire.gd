extends RefCounted

## The drowned hamlet in Mirefen (23 Dec 2026, the fourth region for height, after overworld_crown.gd): houses and decks on
## piles over black water. An upturned boat, a landing, two broken pile heads to hop, a thatched roof to run along, one plank
## to a drying deck, and a bell loft at 15.2 units with a cache. Everything on piles can be walked under, where a Bog Wight
## and a Mire Hexer wait. Climbs are for the running jump, the last for the double one. Red rope only where a climb begins,
## as in the Delf. Built by overworld_terrain.gd (STEP_MIRE), all of it with the chunk MIRE is in the middle of. Heights are
## over GROUND, which land.gd levels. No static variables in here: a script that has one stays in memory for good.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")

const PLANK := Color("#6F5A4C")
const TIMBER := Color("#2C3557")
const PLASTER := Color("#C9C3BC")
const THATCH := Color("#8A7A5C")
const WATER := Color("#1D2A44")
const RED := Color("#D23A2A")
const LANTERN := Color("#F0B24A")

## [x, z from MIRE, width, depth, top, underside (0: down to the ground), what it is, a roof's rise].
const LEDGES := [
	[22.0, 8.0, 7.0, 3.6, 2.4, 0.0, "boat"],
	[13.0, 8.0, 8.0, 8.0, 4.6, 4.2, "deck"],
	[13.0, 0.2, 2.8, 2.8, 4.9, 0.0, "pile"],
	[10.4, -4.6, 2.8, 2.8, 5.4, 0.0, "pile"],
	[6.0, -13.5, 12.0, 9.0, 7.6, 3.8, "house", 2.6],
	[-3.7, -13.5, 7.8, 1.1, 8.4, 8.1, "plank"],
	[-12.0, -14.0, 9.0, 9.0, 8.4, 8.0, "deck"],
	[-14.0, -2.5, 8.0, 7.0, 11.0, 10.6, "deck"],
	[-21.5, 7.5, 6.0, 6.0, 15.2, 14.8, "loft"],
	[4.0, 10.0, 10.4, 1.8, 4.6, 4.3, "plank"],
	[-6.0, 11.0, 10.0, 8.0, 6.4, 2.8, "house", 2.4],
]
## Red rope hangs where each climb begins: [x, z, foot, top].
const ROPES := [[25.7, 8.0, 0.0, 2.4], [17.2, 5.0, 2.4, 4.6], [10.6, 5.0, 4.6, 5.4], [9.0, -8.8, 5.4, 7.6], [-12.0, -6.2, 8.4, 11.0], [-18.3, 4.8, 11.0, 15.2]]
## Paper lanterns: [x, z, the height they stand on].
const LANTERNS := [[16.6, 11.6, 4.6], [-16.1, -18.1, 8.4], [-10.4, 0.6, 11.0], [27.5, 12.0, 0.0]]
const CACHE := Vector3(-22.9, 15.2, 8.9)
const CACHE_ID := "mire_cache"
## Under the decks, for a drop from above.
const FOES := [["wight", 3.0, 3.0], ["hexer", -5.0, -5.0]]


static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var c: Vector2 = Land.MIRE
	var g := Land.MIRE_Y
	var t: Object = Kit.hand(ow.terrain)  # on the desktop, modelled pieces for the boxes
	if rect.has_point(c):
		var timber := Kit.mat("delf_timber", TIMBER, 0.9, 0.0, true)
		var red := Kit.mat("delf_rope", RED, 0.9, 0.0, true)
		var glow := Kit.mat("canopy_lantern", LANTERN, 0.8, 1.2)
		var block := Kit.mesh("block")
		_water(t, c, g)
		for i in LEDGES.size():
			var l: Array = LEDGES[i]
			var at := c + Vector2(l[0], l[1])
			chunk.solids.append(Solids.box(at.x, at.y, 0.0, l[2], l[3], g + l[5] if l[5] > 0.0 else -INF, g + l[4], l[7] if l.size() > 7 else 0.0))
			match l[6]:
				"boat": _boat(t, at, l, g, block, timber)
				"deck": _deck(t, chunk, at, l, g, block, timber, i)
				"loft":
					_deck(t, chunk, at, l, g, block, timber, i)
					_bell(t, at, l, g, block, timber)
				"pile": _pile(t, at, l, g, block, timber, i)
				"house": _house(t, chunk, at, l, g, block, timber)
				"plank": _plank(t, at, l, g, block, timber)
		for r: Array in ROPES:
			var at := c + Vector2(r[0], r[1])
			var h: float = r[3] - r[2]
			t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.14, h, 0.14)), Vector3(at.x, g + r[2] + h * 0.5, at.y)))
			t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.5, 0.3, 0.5)), Vector3(at.x, g + r[2] + 0.4, at.y)))
		for q: Array in LANTERNS:
			var at := c + Vector2(q[0], q[1])
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.16, 2.3, 0.16)), Vector3(at.x, g + q[2] + 1.15, at.y)))
			t._inst(block, glow, Transform3D(Basis.from_scale(Vector3(0.42, 0.6, 0.42)), Vector3(at.x, g + q[2] + 2.35, at.y)))
	var cache := c + Vector2(CACHE.x, CACHE.z)
	if rect.has_point(cache) and not Run.data.ow_opened.has(CACHE_ID):
		t.add_chest(chunk, CACHE_ID, Vector3(cache.x, g + CACHE.y, cache.y), PI * 0.75, 250, {"bogroot": 4, "ember_ore": 1}, 180)
	for i in FOES.size():
		var at: Vector2 = c + Vector2(FOES[i][1], FOES[i][2])
		var id := "mire_foe%d" % i
		if rect.has_point(at) and Run.respawn_due(id):
			var wild: String = FOES[i][0]
			var f: Dictionary = Land.FOES[wild]
			var pos := Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
			chunk.ents.append({"id": id, "type": "foe", "kind": "wild", "wild": wild, "biome": "marsh", "pos": pos, "home": pos,
				"label": "%s  Lv %d" % [f.name, f.level], "height": 2.2 * float(f.scale), "node": null})


## Black water a hand deep, in overlapping rounds so that its edge wanders. It is only drawn: feet go through it.
static func _water(t: Object, c: Vector2, g: float) -> void:
	var water := Kit.mat("mire_water", WATER, 0.35, 0.0, true)
	var drum := Kit.mesh("drum")
	for q: Array in [[0.0, 0.0, 34.0, 26.0], [-13.0, -8.0, 26.0, 24.0], [12.0, 3.0, 24.0, 22.0], [-14.0, 8.0, 22.0, 16.0], [6.0, -13.0, 22.0, 16.0]]:
		t._inst(drum, water, Transform3D(Basis(Vector3.UP, float(q[0])) * Basis.from_scale(Vector3(q[2], 0.12, q[3])), Vector3(c.x + q[0], g + 0.03, c.y + q[1])), false)


## A pile from the mud up to `top`, leaning a little.
static func _post(t: Object, x: float, z: float, g: float, top: float, thick: float, block: Mesh, timber: Material) -> void:
	var lean := Basis(Vector3.BACK, 0.03 * sin(x * 3.1 + z)) * Basis(Vector3.RIGHT, 0.03 * sin(z * 2.3 - x))
	t._inst(block, timber, Transform3D(lean * Basis.from_scale(Vector3(thick, top + 0.8, thick)), Vector3(x, g + top * 0.5 - 0.4, z)))


## Boards on two beams on four piles, crossed below. The piles stop a body at the ground.
static func _deck(t: Object, chunk: Dictionary, at: Vector2, l: Array, g: float, block: Mesh, timber: Material, seed_: int) -> void:
	var plank := Kit.mat("canopy_plank", PLANK, 0.95, 0.0, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7300 + seed_
	var w: float = l[2]
	var d: float = l[3]
	var top: float = l[4]
	var n := int(d / 0.9)
	for i in n:
		t._inst(block, plank, Transform3D(Basis.from_scale(Vector3(w + rng.randf_range(-0.1, 0.5), 0.16, d / n * 0.9)),
			Vector3(at.x + rng.randf_range(-0.1, 0.1), g + top - 0.08, at.y - d * 0.5 + (i + 0.5) * d / n)))
	for sx in [-1.0, 1.0]:
		var x: float = at.x + sx * w * 0.4
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.34, 0.32, d + 0.4)), Vector3(x, g + top - 0.32, at.y)))
		for sz in [-1.0, 1.0]:
			var z: float = at.y + sz * d * 0.4
			_post(t, x, z, g, top - 0.2, 0.42, block, timber)
			chunk.obstacles.append(Vector3(x, z, 0.3))
		var long := Vector2(d * 0.8, top * 0.45).length()
		t._inst(block, timber, Transform3D(Basis(Vector3.RIGHT, atan2(top * 0.45, d * 0.8) * sx) * Basis.from_scale(Vector3(0.16, 0.2, long)), Vector3(x, g + top * 0.6, at.y)))


## What is left of a landing: a clump of piles, sawn off level, with a cap to stand on.
static func _pile(t: Object, at: Vector2, l: Array, g: float, block: Mesh, timber: Material, seed_: int) -> void:
	var plank := Kit.mat("canopy_plank", PLANK, 0.95, 0.0, true)
	var w: float = l[2]
	var top: float = l[4]
	for sx in [-0.3, 0.3]:
		for sz in [-0.3, 0.3]:
			_post(t, at.x + sx * w, at.y + sz * w, g, top - 0.15, 0.7, block, timber)
	t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(w * 0.95, 0.26, w * 0.95)), Vector3(at.x, g + top * 0.45, at.y)))
	for i in 3:
		t._inst(block, plank, Transform3D(Basis(Vector3.UP, 0.05 * sin(seed_ + i * 2.0)) * Basis.from_scale(Vector3(w, 0.18, w / 3.0 * 0.92)), Vector3(at.x, g + top - 0.09, at.y + (i - 1) * w / 3.0)))


## A gangway along x: short boards across two poles.
static func _plank(t: Object, at: Vector2, l: Array, g: float, block: Mesh, timber: Material) -> void:
	var plank := Kit.mat("canopy_plank", PLANK, 0.95, 0.0, true)
	var w: float = l[2]
	var n := int(w / 0.7)
	for i in n:
		t._inst(block, plank, Transform3D(Basis(Vector3.UP, 0.08 * sin(i * 2.3)) * Basis.from_scale(Vector3(0.56, 0.12, l[3])), Vector3(at.x + ((i + 0.5) / n - 0.5) * w, g + l[4] - 0.06, at.y)))
	for s in [-0.36, 0.36]:
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(w + 0.4, 0.16, 0.16)), Vector3(at.x, g + l[4] - 0.2, at.y + s * float(l[3]))))


## A boat drawn up and turned over: strakes that step in to the keel, both ends rising.
static func _boat(t: Object, at: Vector2, l: Array, g: float, block: Mesh, timber: Material) -> void:
	var plank := Kit.mat("canopy_plank", PLANK, 0.95, 0.0, true)
	var w: float = l[2]
	var d: float = l[3]
	var top: float = l[4]
	if t.has_method(&"put"):
		t.put("boat", Vector3(at.x, g, at.y), plank)
		return
	var rows := 4
	for r in rows:
		var k := float(r) / rows
		var mat: Material = plank if r % 2 == 0 else timber
		var y := g + (r + 0.5) * top / rows - 0.02
		var wide := d * (1.0 - 0.3 * k * k)
		var body := w * 0.5
		t._inst(block, mat, Transform3D(Basis.from_scale(Vector3(body, top / rows * 0.97, wide)), Vector3(at.x, y, at.y)))
		for s in [-1.0, 1.0]:  # a block on its corner makes each end pointed
			t._inst(block, mat, Transform3D(Basis(Vector3.UP, PI * 0.25) * Basis.from_scale(Vector3(wide * 0.7, top / rows * 0.96, wide * 0.7)), Vector3(at.x + s * body * 0.5, y, at.y)))
	for s in [-1.0, 1.0]:  # the stem and the stern
		t._inst(block, timber, Transform3D(Basis(Vector3.BACK, 0.5 * s) * Basis.from_scale(Vector3(0.36, top * 1.1, 0.4)), Vector3(at.x + s * w * 0.49, g + top * 0.45, at.y)))
	t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(w * 0.96, 0.14, 0.34)), Vector3(at.x, g + top + 0.02, at.y)))


## A house on piles: plaster between dark posts and a gable roof of thatch, whose slope is the slope that holds
## (solids.gd's rise). The ridge runs along x.
static func _house(t: Object, chunk: Dictionary, at: Vector2, l: Array, g: float, block: Mesh, timber: Material) -> void:
	var plaster := Kit.mat("crown_plaster", PLASTER, 0.95, 0.0, true)
	var thatch := Kit.mat("mire_thatch", THATCH, 0.98, 0.0, true)
	var w: float = l[2]
	var d: float = l[3]
	var top: float = l[4]
	var foot: float = l[5]
	var rise: float = l[7]
	var h := top - foot
	t._inst(block, plaster, Transform3D(Basis.from_scale(Vector3(w - 0.6, h, d - 0.6)), Vector3(at.x, g + foot + h * 0.5, at.y)))
	for y in [foot + 0.15, foot + h * 0.55, top - 0.15]:
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(w - 0.2, 0.3, d - 0.2)), Vector3(at.x, g + y, at.y)))
	for sx in [-0.5, 0.0, 0.5]:
		for sz in [-1.0, 1.0]:
			var x: float = at.x + sx * (w - 0.5)
			var z: float = at.y + sz * (d * 0.5 - 0.25)
			_post(t, x, z, g, top, 0.4, block, timber)
			chunk.obstacles.append(Vector3(x, z, 0.3))
	var tilt := atan2(rise, d * 0.5 + Solids.BODY)
	var long := (d * 0.5 + 1.1) / cos(tilt)
	for s in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, tilt * s)
		t._inst(block, thatch, Transform3D(b * Basis.from_scale(Vector3(w + 1.4, 0.4, long)), Vector3(at.x, g + top + rise, at.y) + b * Vector3(0, -0.2, s * long * 0.5)))
		t._inst(Kit.mesh("gable"), plaster, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(d, rise, 0.4)), Vector3(at.x + s * (w * 0.5 - 0.4), g + top + rise * 0.5 - 0.1, at.y)))
	t._inst(block, thatch, Transform3D(Basis.from_scale(Vector3(w + 1.8, 0.34, 0.8)), Vector3(at.x, g + top + rise, at.y)))
	for k in [0, 1]:  # crossed poles hold the ridge at its ends; along it they stood in the way of feet and camera
		for s in [-1.0, 1.0]:
			t._inst(block, timber, Transform3D(Basis(Vector3.RIGHT, 0.7 * s) * Basis.from_scale(Vector3(0.24, 2.0, 0.24)), Vector3(at.x + (k - 0.5) * (w + 1.2), g + top + rise + 0.1, at.y)))


## The drowned hamlet's bell under a scrap of roof, on the loft.
static func _bell(t: Object, at: Vector2, l: Array, g: float, block: Mesh, timber: Material) -> void:
	var y: float = g + l[4]
	var z: float = at.y + float(l[3]) * 0.4
	for s in [-1.0, 1.0]:
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.34, 3.6, 0.34)), Vector3(at.x + s * 2.3, y + 1.8, z)))
	t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(6.0, 0.34, 0.34)), Vector3(at.x, y + 3.4, z)))
	if t.has_method(&"put"):
		t.put("bell", Vector3(at.x + 0.9, y + 3.18, z), Kit.mat("canopy_plank", PLANK, 0.95, 0.0, true))
	else:
		t._inst(Kit.mesh("drum_thin"), Kit.mat("canopy_plank", PLANK, 0.95, 0.0, true), Transform3D(Basis.from_scale(Vector3(1.3, 1.5, 1.3)), Vector3(at.x + 0.9, y + 2.4, z)))
	for s in [-1.0, 1.0]:
		t._inst(block, Kit.mat("mire_thatch", THATCH, 0.98, 0.0, true), Transform3D(Basis(Vector3.RIGHT, 0.6 * s) * Basis.from_scale(Vector3(6.6, 0.26, 1.7)), Vector3(at.x, y + 3.75, z + s * 0.65)))

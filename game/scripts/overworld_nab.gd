extends RefCounted

## The Three Nabs (docs/NABS.md): the village of Hawton with the Clocking Inn, a cairn on each of the three hills, the
## viaduct of Batty Arches between them, the bogs and the stakes that mark the round. The land itself (bounds, the hills,
## region, road, places, the round) is land.gd's. In the east's pack (tools/build.py EAST_FILES): loaded by
## overworld_terrain.gd (STEP_NAB) when a chunk of that land is first built, never preloaded. The race is nab_race.gd's,
## a node this script puts in the land once.
## Put together from overworld_toff.gd's shapes: one mesh a chunk with its colours in the vertices.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")

const PEAT := Color("#2E2A26")
const REED := Color("#6E7A3E")
const LIME := Color("#B9B5A8")

## ---- Hawton's houses, [x, z, quarter turns, width, depth, height]: the inn first, then the cottages round the green.
const HOUSES := [[512.0, 297.0, 1, 10.0, 7.0, 5.6], [508.5, 319.5, 1, 6.6, 6.0, 5.0], [536.0, 291.0, 0, 7.0, 6.0, 5.0], [538.0, 311.0, 2, 7.0, 6.0, 5.0]]
## ---- The viaduct: how many arches, how high the deck's underside stands over ARCH_A's ground, the piers' size.
const ARCHES := 5
const DECK := 11.0
const PIER := Vector2(1.8, 2.8)


## Whether scatter may stand at `p`: not in the village, at a cairn, under the arches or in a bog.
static func open(p: Vector2) -> bool:
	if p.x < Land.EDGE_X - 4.0 or p.y < Land.Z_MAX - 10.0:
		return true
	if p.distance_to(Land.HAWTON) < Land.HAWTON_R + 4.0 or p.x > 606.0 and absf(p.y - Land.QUAY.y) < 22.0:
		return false
	for n: Array in Land.NABS:
		if p.distance_to(n[0]) < 4.0:
			return false
	if absf(p.y - Land.ARCH_A.y) < 4.0 and p.x > Land.ARCH_A.x - 3.0 and p.x < Land.ARCH_B.x + 3.0:
		return false
	return not Land.in_bog(p.x, p.y) and not Rect2(477, 257, 36, 27).has_point(p)  # the sheep trial's field (flock.gd FIELD)


static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	(load("res://scripts/sea_gate.gd") as GDScript).come(ow)  # the Nowt Sea, along the whole of the land's east side
	if rect.position.x + rect.size.x < Land.EDGE_X - 4.0 or rect.position.y + rect.size.y < Land.Z_MAX - 10.0:
		return
	if ow.get_node_or_null("NabRace") == null:
		var race: Node3D = (load("res://scripts/nab_race.gd") as GDScript).new()
		race.name = "NabRace"
		race.ow = ow
		ow.add_child(race)
	var o := Toff._new()
	for i in HOUSES.size():
		var h: Array = HOUSES[i]
		if rect.has_point(Vector2(h[0], h[1])):
			Toff._house(ow, chunk, Vector3(h[0], 0, h[1]), PI * 0.5 * float(h[2]), h[3], h[5], h[4], 2.3, 1.5 if i == 0 else 0.0, true, true, 0)
			if i == 0:
				_clock(chunk, o)
	for n: Array in Land.NABS:
		if rect.has_point(n[0]):
			_cairn(chunk, o, n[0])
	var span := (Land.ARCH_B.x - Land.ARCH_A.x) / ARCHES
	var top := Land.height(Land.ARCH_A.x, Land.ARCH_A.y) + DECK
	for i in ARCHES + 1:
		var px := Land.ARCH_A.x + span * i
		if rect.has_point(Vector2(px, Land.ARCH_A.y)):
			_pier(chunk, o, px, top, span, i < ARCHES, i == ARCHES / 2 or i == ARCHES / 2 + 1)
	for b: Array in Land.BOGS:
		if rect.has_point(b[0]):
			_bog(o, b[0], b[1])
	# Stakes with a red band every dozen strides of the round, from the clock and back to it.
	var way: Array = [Land.NAB_CLOCK] + Land.NAB_ROUND + [Land.NAB_CLOCK]
	for i in way.size() - 1:
		var a: Vector2 = way[i]
		var b2: Vector2 = way[i + 1]
		var steps := int(a.distance_to(b2) / 12.0)
		for k in range(1, steps):
			var p := a.lerp(b2, float(k) / steps) + Vector2(1.4, 0.0)
			if rect.has_point(p) and p.distance_to(Land.HAWTON) > 10.0 and not Land.in_bog(p.x, p.y):
				var q := Toff._at(p.x, p.y)
				Toff._box(o, q - Vector3.UP * 0.1, Vector3(0.12, 1.3, 0.12), Toff.INK.lightened(0.2))
				Toff._box(o, q + Vector3.UP * 0.95, Vector3(0.16, 0.2, 0.16), Toff.RED)
	Toff._commit(chunk, o, Kit.baked_mat(), true)
	if Run.Quality.land() and ResourceLoader.exists("res://land/wayside.gd"):
		load("res://land/wayside.gd").chunk(ow, chunk, rect, "nab")  # the wayside oddities (desktop tier)


# ---------------------------------------------------------------- shapes

## The inn's clock on its post by the door, where a runner clocks out and in: a white face, two hands, a red cap.
static func _clock(chunk: Dictionary, o: Array) -> void:
	var c: Vector2 = Land.NAB_CLOCK + Vector2(-1.2, -1.0)
	var q := Toff._at(c.x, c.y)
	var cut := _cut()
	if cut:
		cut.hang("clock", chunk.root, q)
	else:
		Toff._box(o, q - Vector3.UP * 0.2, Vector3(0.5, 0.5, 0.5), Toff.GRIT)
		Toff._box(o, q + Vector3.UP * 0.3, Vector3(0.22, 2.2, 0.22), Toff.INK.lightened(0.15))
		Toff._box(o, q + Vector3.UP * 2.5, Vector3(0.3, 1.1, 1.1), Toff.INK)
		Toff._box(o, q + Vector3(0.17, 2.6, 0.0), Vector3(0.05, 0.9, 0.9), Toff.PAPER)
		Toff._box(o, q + Vector3(0.21, 3.0, 0.0), Vector3(0.04, 0.4, 0.07), Toff.INK)
		Toff._box(o, q + Vector3(0.21, 3.0, 0.14), Vector3(0.04, 0.07, 0.32), Toff.RED)
		Toff._box(o, q + Vector3.UP * 3.6, Vector3(0.5, 0.14, 1.3), Toff.RED)
	chunk.obstacles.append(Vector3(c.x, c.y, 0.35))
	# The Long Round's post: a tall pole on the green with a pennant for each of its seven marks.
	var lp := Toff._at(518.0, 303.0)
	if cut:
		cut.hang("long_post", chunk.root, lp)
	else:
		Toff._box(o, lp - Vector3.UP * 0.2, Vector3(0.6, 0.5, 0.6), Toff.GRIT)
		Toff._box(o, lp + Vector3.UP * 0.3, Vector3(0.2, 4.6, 0.2), Toff.INK.lightened(0.15))
		for k in 7:
			Toff._box(o, lp + Vector3(0.0, 1.5 + 0.44 * k, 0.32), Vector3(0.05, 0.3, 0.46), Toff.RED if k % 2 == 0 else Toff.PAPER)
	chunk.obstacles.append(Vector3(518.0, 303.0, 0.4))
	# The times board (nab_race.gd draws and chalks it): only its footing is here.
	for k in 5:
		chunk.obstacles.append(Vector3(529.1 + 1.2 * k, 300.6, 0.6))
	# The start line: two poles and a cord of red pennants over the road out of the green.
	for side: float in [-1.0, 1.0]:
		var p := Toff._at(Land.NAB_CLOCK.x + 3.0, Land.NAB_CLOCK.y + 2.6 * side - 2.4)
		if cut:
			cut.hang("start_pole", chunk.root, p)
		else:
			Toff._box(o, p - Vector3.UP * 0.1, Vector3(0.16, 3.4, 0.16), Toff.INK.lightened(0.15))
		chunk.obstacles.append(Vector3(p.x, p.z, 0.25))
	var mid := Toff._at(Land.NAB_CLOCK.x + 3.0, Land.NAB_CLOCK.y - 2.4)
	if cut:
		cut.hang("start_cord", chunk.root, mid)
	else:
		Toff._box(o, mid + Vector3.UP * 3.15, Vector3(0.06, 0.06, 5.2), Toff.INK)
		for k in 5:
			Toff._box(o, mid + Vector3(0.0, 2.85, -2.0 + k), Vector3(0.05, 0.36, 0.3), Toff.RED if k % 2 == 0 else Toff.PAPER)


## A summit cairn: courses of pale stone drawn in to a point, a pole and a red pennant.
static func _cairn(chunk: Dictionary, o: Array, at: Vector2) -> void:
	var q := Toff._at(at.x + 1.6, at.y)
	chunk.solids.append(Solids.boulder(at.x + 1.6, at.y, 0.9, q.y, 2.0))
	var cut := _cut()
	if cut:
		cut.hang("cairn", chunk.root, q)
		return
	for k in 5:
		var w := 1.7 - 0.3 * k
		Toff._box(o, q + Vector3.UP * (0.42 * k - 0.15), Vector3(w, 0.46, w * 0.9), LIME.darkened(0.08 * (k % 2)), 0.5 * k)
	Toff._box(o, q + Vector3.UP * 2.0, Vector3(0.08, 1.5, 0.08), Toff.INK)
	Toff._box(o, q + Vector3(0.0, 3.2, 0.3), Vector3(0.05, 0.4, 0.6), Toff.RED)


## The desktop tier's models (land/way_parts.gd; the phone's download has no such file), or null: then the boxes are drawn.
static func _cut() -> GDScript:
	if Run.Quality.land() and ResourceLoader.exists("res://land/way_parts.gd"):
		return load("res://land/way_parts.gd")
	return null


## One pier of the viaduct, the deck to the next one and the stepped stone that turns the gap into an arch. The middle
## arch, the round's gate, carries red pennants.
static func _pier(chunk: Dictionary, o: Array, x: float, top: float, span: float, deck: bool, gate: bool) -> void:
	var z: float = Land.ARCH_A.y
	var g := Land.height(x, z)
	Toff._box(o, Vector3(x, g - 0.6, z), Vector3(PIER.x + 0.5, 1.2, PIER.y + 0.5), Toff.GRIT.darkened(0.1))
	Toff._box(o, Vector3(x, g + 0.4, z), Vector3(PIER.x, top - g - 0.4, PIER.y), Toff.GRIT, 0.0, Toff.GRIT_LIT)
	chunk.solids.append(Solids.box(x, z, 0.0, PIER.x + 0.3, PIER.y + 0.3, -INF, top + 1.4))
	if deck:
		Toff._box(o, Vector3(x + span * 0.5, top, z), Vector3(span + PIER.x, 1.3, PIER.y + 0.5), Toff.GRIT.darkened(0.06), 0.0, Toff.GRIT_LIT)
		Toff._box(o, Vector3(x + span * 0.5, top + 1.3, z - PIER.y * 0.5), Vector3(span + PIER.x, 0.5, 0.3), Toff.GRIT)
		Toff._box(o, Vector3(x + span * 0.5, top + 1.3, z + PIER.y * 0.5), Vector3(span + PIER.x, 0.5, 0.3), Toff.GRIT)
		# The arch's shoulders: three courses stepping in from each pier under the deck.
		for k in 3:
			var reach := 0.8 + 0.9 * k
			var hgt := 0.9
			var y := top - hgt * (3 - k)
			Toff._box(o, Vector3(x + PIER.x * 0.5 + reach * 0.5, y, z), Vector3(reach, hgt, PIER.y), Toff.GRIT.darkened(0.04 * k))
			Toff._box(o, Vector3(x + span - PIER.x * 0.5 - reach * 0.5, y, z), Vector3(reach, hgt, PIER.y), Toff.GRIT.darkened(0.04 * k))
	if gate:
		Toff._box(o, Vector3(x, g + 3.0, z - PIER.y * 0.5 - 0.1), Vector3(0.5, 1.6, 0.06), Toff.RED)
		Toff._box(o, Vector3(x, g + 3.0, z + PIER.y * 0.5 + 0.1), Vector3(0.5, 1.6, 0.06), Toff.RED)


## A bog: black peat water in the hollow, reeds at its rim.
static func _bog(o: Array, at: Vector2, r: float) -> void:
	var g := Land.height(at.x, at.y)
	# Dark peat as a ragged round of overlapping slabs (not one hard-edged slab), pale standing water in it, reeds round it.
	for k in 7:
		var turn := PI * k / 7.0 + r
		Toff._box(o, Vector3(at.x + cos(turn * 2.0) * r * 0.12, g - 0.06 + 0.004 * k, at.y + sin(turn * 2.0) * r * 0.12),
			Vector3(r * (1.75 - 0.07 * k), 0.12, r * (0.85 + 0.06 * k)), PEAT.lightened(0.03 * (k % 3)), turn)
	for k in 4:
		var wa := TAU * k / 4.0 + r * 0.7
		var wp := at + Vector2(cos(wa), sin(wa)) * r * 0.38
		Toff._box(o, Vector3(wp.x, Land.height(wp.x, wp.y) + 0.03, wp.y), Vector3(r * 0.34, 0.06, r * 0.2), Color("#7E93A8"), wa * 1.3)
	for k in 22:
		var a := TAU * k / 22.0 + r
		var p := at + Vector2(cos(a), sin(a)) * r * (0.6 + 0.38 * absf(sin(k * 2.3)))
		var q := Toff._at(p.x, p.y)
		Toff._box(o, q - Vector3.UP * 0.1, Vector3(0.07, 0.9 + 0.3 * sin(k * 1.7), 0.07), REED, a)
		Toff._box(o, q + Vector3(0.12, -0.1, 0.1), Vector3(0.06, 0.7, 0.06), REED.darkened(0.15), a)

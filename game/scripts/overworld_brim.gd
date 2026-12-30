extends RefCounted

## Brimstone Rocks (docs/BRIMSTONE.md): the balancing rock towers, the Crow Road from cap to cap, the hermits' camp at the
## Writing Desk and the brimstone springs. The land itself (bounds, river, heights, region, roads, places) is land.gd's.
## Loaded by overworld_terrain.gd (STEP_BRIM) when a chunk of that land is first built: never preload it.
## Put together from overworld_toff.gd's shapes: one mesh a chunk with its colours in the vertices, one more for water
## and steam. Both tiers get the same shapes and the same solids.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")

const SULPHUR := Color("#D9C441")
const MILK := Color("#E9E6BC")
const STRAW := Color("#D8C88A")
const STEAM := Color("#F4F1DC")
const STONED := Color("#8A8E9C")

## ---- The towers, [name, x, z from Land.BRIM, cap width, cap depth, top over the ground, cap thickness (0: one mass down
## to the ground)]. A tower with a cap stands on a foot and a neck, and a body walks under its cap. The Crow Road is the
## first eight in order: a running jump (2.8 up) to each of the first three, a flat jump to the Cannon, a double jump (4.8)
## to the Bear, the rope bridge to the Eagle, a running jump to the Shoulder and one more onto the Idol.
const TOWERS := [
	["anvil", -23.5, -3.0, 6.0, 6.0, 2.8, 0.0],
	["turtle", -16.0, -4.0, 8.0, 6.0, 5.6, 2.2],
	["crow", -8.0, -2.0, 7.0, 7.0, 8.4, 2.6],
	["cannon", 2.0, 6.0, 6.0, 16.0, 8.4, 2.6],
	["bear", 10.0, 4.0, 7.0, 7.0, 13.2, 3.2],
	["eagle", 27.0, -4.0, 8.0, 12.0, 13.2, 3.4],
	["shoulder", 22.5, -14.0, 5.0, 5.0, 15.8, 0.0],
	["idol", 12.0, -20.5, 16.0, 14.0, 18.0, 3.6],
	# The Eagle's perch, on its back; and the Needle, which only a sprint jump reaches.
	["perch", 29.6, -7.6, 3.2, 3.2, 16.0, 0.0],
	["needle", -14.0, -24.0, 4.0, 4.0, 9.6, 0.0],
	# Others, off the road.
	["", -36.0, -22.0, 7.0, 6.0, 7.0, 2.4],
	["", 36.0, -16.0, 6.0, 7.0, 11.0, 3.0],
	["", 30.0, 22.0, 8.0, 6.0, 9.0, 2.8],
	["", 12.0, 21.0, 6.0, 5.0, 5.6, 2.0],
	["", -6.0, -36.0, 7.0, 5.0, 6.4, 2.2],
	["", -27.0, 26.0, 5.0, 6.0, 4.4, 1.8],
	["", 38.0, 6.0, 5.0, 5.0, 2.8, 0.0],
	["", 24.0, -34.0, 6.0, 5.0, 3.0, 0.0],
]
const CANNON := 3
const IDOL := 7
## The Cannon is a lintel on two legs: the hole through it, along its length from its middle, and how high.
const BORE := [-3.0, 3.0, 5.8]
## The rope bridge from the Bear to the Eagle: [x, z, length (along x), width, top].
const BRIDGE := [18.25, 1.2, 9.5, 1.8, 13.2]
## Red rope hangs down the face where each climb begins: [x, z, foot, top].
const ROPES := [[-26.7, -1.5, 0.0, 2.8], [-20.2, -3.4, 2.8, 5.6], [-11.7, -3.0, 5.6, 8.4], [6.3, 5.0, 8.4, 13.2], [22.5, -11.3, 13.2, 15.8], [20.2, -15.5, 15.8, 18.0], [28.0, -7.6, 13.2, 16.0]]
## [id, x, z, top it stands on, garlic, what else].
const CHESTS := [["brim_eagle_chest", 30.2, -7.6, 16.0, 400, {"iron_ore": 4, "ember_ore": 2}], ["brim_idol_chest", 8.0, -24.5, 18.0, 600, {"ember_ore": 4}],
	["brim_needle_chest", -14.0, -24.6, 9.6, 350, {"iron_ore": 5}]]
## Where the sprint at the Needle begins and where it leaves the ground.
const RUN_FROM := Vector2(-14.0, -46.0)
const RUN_JUMP := Vector2(-14.0, -29.6)
## Crag Rats under the Turtle and the Crow's rock, for a drop from above.
## The first stood by the Anvil and came for whoever lined up the Crow Road's first jump (play-test, 24 Dec): it is past the Crow now.
const FOES := [Vector2(-9.0, -13.0), Vector2(-4.0, -8.5)]
## Loose gritstone and bent pines between the towers: [x, z, size, turn in degrees].
const ROCKS := [[-31.0, -9.0, 1.3, 20], [-20.0, 10.0, 1.6, 80], [-3.0, -14.0, 1.2, 140], [18.0, 12.0, 1.5, 30], [34.0, -2.0, 1.2, 200], [4.0, -34.0, 1.4, 60], [-12.0, 18.0, 1.1, 110],
	[22.0, 30.0, 1.5, 10], [-38.0, 12.0, 1.0, 70], [40.0, -24.0, 1.3, 160], [16.0, -38.0, 1.1, 95]]
const PINES := [[-30.0, 6.0, 1.2, 40], [-10.0, 10.0, 1.0, 200], [20.0, 16.0, 1.3, 120], [34.0, 12.0, 1.1, 300], [-24.0, -14.0, 1.0, 10], [30.0, -26.0, 1.2, 250], [-40.0, -10.0, 1.1, 160], [2.0, 38.0, 1.0, 80]]
## Pines on the caps: [x, z, top, size, turn].
const HIGH_PINES := [[-5.6, -0.2, 8.4, 0.8, 30], [30.0, 0.6, 13.2, 0.9, 210], [17.6, -26.0, 18.0, 1.1, 100], [2.0, 12.4, 8.4, 0.7, 300]]

## ---- The camp at the Writing Desk and the springs, in the land's own numbers.
const DESK := Vector2(500.0, -4.0)
const LEAN := Vector2(495.0, -8.0)
## The pools: [x, z, radius].
const POOLS := [[540.0, 25.0, 3.4], [545.5, 29.5, 2.2], [546.0, 23.5, 1.7]]
const LINE := [Vector2(529.5, 26.0), Vector2(531.5, 33.5)]


## Whether the land's scatter (trees, rocks, foes, nodes) may put something at p: nothing on the level ground the towers
## stand on, which this file strews itself.
static func open(p: Vector2) -> bool:
	return p.distance_squared_to(Land.BRIM) > (Land.BRIM_R + 3.0) * (Land.BRIM_R + 3.0)


## A chunk's share: whatever has its middle in `rect`.
static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var c: Vector2 = Land.BRIM
	if not rect.grow(Land.BRIM_R + 12.0).has_point(c):
		return
	var g := Land.BRIM_Y
	var o := Toff._new()
	var water := Toff._new()
	var hand: Object = Kit.hand(ow.terrain)  # on the desktop, modelled pieces (land/climb_parts.gd)
	var fine := hand.has_method(&"tor")
	if fine:
		hand.into = o  # into the chunk's one mesh
	for i in TOWERS.size():
		var t: Array = TOWERS[i]
		if rect.has_point(c + Vector2(t[1], t[2])):
			_tower(chunk, o, hand, c.x + t[1], c.y + t[2], t, g, i)
	var b := c + Vector2(BRIDGE[0], BRIDGE[1])
	if rect.has_point(b):
		_bridge(chunk, o, hand, b, g)
	for r: Array in ROPES:
		var at := c + Vector2(r[0], r[1])
		if rect.has_point(at) and fine:
			hand.rope(Vector3(at.x, g + r[2], at.y), g + r[3])
		elif rect.has_point(at):
			Toff._box(o, Vector3(at.x, g + r[2] + 0.2, at.y), Vector3(0.14, r[3] - r[2] - 0.1, 0.14), Toff.RED)
			Toff._box(o, Vector3(at.x, g + r[2] + 0.3, at.y), Vector3(0.44, 0.3, 0.44), Toff.RED)
			Toff._box(o, Vector3(at.x + 0.18, g + r[3] - 1.1, at.y), Vector3(0.05, 0.6, 0.3), Toff.PAPER)
	for ch: Array in CHESTS:
		var at := c + Vector2(ch[1], ch[2])
		if rect.has_point(at) and not Run.data.ow_opened.has(ch[0]):
			ow.terrain.add_chest(chunk, ch[0], Vector3(at.x, g + ch[3], at.y), 0.0, ch[4], ch[5])
	for i in FOES.size():
		var at: Vector2 = c + FOES[i]
		var id := "brim_foe%d" % i
		if rect.has_point(at) and Run.respawn_due(id):
			var f: Dictionary = Land.FOES.cragrat
			var pos := Vector3(at.x, g, at.y)
			chunk.ents.append({"id": id, "type": "foe", "kind": "wild", "wild": "cragrat", "biome": "brim", "pos": pos, "home": pos,
				"label": "%s  Lv %d" % [f.name, f.level], "height": 2.2 * float(f.scale), "node": null})
	for i in ROCKS.size():
		var s: Array = ROCKS[i]
		var at := c + Vector2(s[0], s[1])
		if rect.has_point(at):
			var size := Vector3(2.4, 1.3, 1.9) * float(s[2])
			Toff._rock(o, Vector3(at.x, g - 0.1, at.y), size, deg_to_rad(s[3]), Toff.GRIT, 900 + i)
			chunk.solids.append(Solids.boulder(at.x, at.y, size.z * 0.5, g, size.y))
	for s: Array in PINES:
		var at := c + Vector2(s[0], s[1])
		if rect.has_point(at):
			if fine:
				hand.pine(Vector3(at.x, g, at.y), s[2], deg_to_rad(s[3]))
			else:
				Toff._pine(o, Vector3(at.x, g - 0.1, at.y), s[2], deg_to_rad(s[3]))
			chunk.obstacles.append(Vector3(at.x, at.y, 0.45 * float(s[2])))
	for s: Array in HIGH_PINES:
		var at := c + Vector2(s[0], s[1])
		if rect.has_point(at) and fine:
			hand.pine(Vector3(at.x, g + s[2], at.y), s[3], deg_to_rad(s[4]))
		elif rect.has_point(at):
			Toff._pine(o, Vector3(at.x, g + s[2] - 0.1, at.y), s[3], deg_to_rad(s[4]))
	if rect.has_point(DESK):
		_camp(chunk, o, hand)
	if rect.has_point(Vector2(POOLS[0][0], POOLS[0][1])):
		_springs(chunk, o, water, hand)
	Toff._commit(chunk, o, Kit.baked_mat(), true)
	if Run.Quality.land() and ResourceLoader.exists("res://land/wayside.gd"):
		load("res://land/wayside.gd").chunk(ow, chunk, rect, "brim")  # the wayside oddities (desktop tier)
	Toff._commit(chunk, water, Kit.mat("brim_water", Color.WHITE, 0.3, 0.15, true), false)


# ---------------------------------------------------------------- shapes

## The underside of a cap or a lintel: _mass leaves it open.
static func _under(o: Array, x: float, z: float, w: float, d: float, y: float) -> void:
	var hw := w * 0.5 - 0.3
	var hd := d * 0.5 - 0.3
	Toff._quad(o, Vector3(x - hw, y, z - hd), Vector3(x + hw, y, z - hd), Vector3(x + hw, y, z + hd), Vector3(x - hw, y, z + hd), Vector3.DOWN,
		Toff.GRIT.lerp(Toff.INK, 0.45), Vector3(x, y + 1.0, z))


## A mass of rock: modelled on the desktop, else overworld_toff.gd's with the underside a cap needs.
static func _rock(o: Array, hand: Object, kind: String, x: float, z: float, w: float, d: float, y0: float, y1: float, seed_: int) -> void:
	if hand.has_method(&"tor"):
		hand.tor(kind, x, z, w, d, y0, y1, Kit.mat("brim_grit", Toff.GRIT.lerp(Toff.GRIT_LIT, 0.75), 0.95, 0.0, true))
		return
	Toff._mass(o, x, z, w, d, y0, y1, seed_)
	if kind.begins_with("cap"):
		_under(o, x, z, w, d, y0 + 0.02)


## One tower: a single mass, or a foot, a thin neck and a wide cap on it, each a solid of its own.
static func _tower(chunk: Dictionary, o: Array, hand: Object, x: float, z: float, t: Array, g: float, n: int) -> void:
	var w: float = t[3]
	var d: float = t[4]
	var top: float = g + float(t[5])
	if n == CANNON:
		_cannon(chunk, o, hand, x, z, t, g)
		return
	if t[6] == 0.0:
		_rock(o, hand, "mass", x, z, w, d, g - 0.3, top, 40 + n)
		chunk.solids.append(Solids.box(x, z, 0.0, w, d, -INF, top))
		return
	var under: float = top - float(t[6])
	var foot_top := g + (under - g) * 0.36
	var fw := maxf(w * 0.62, 2.6)
	var fd := maxf(d * 0.62, 2.6)
	var nw := maxf(w * 0.3, 1.8)
	var nd := maxf(d * 0.3, 1.8)
	_rock(o, hand, "foot", x, z, fw, fd, g - 0.3, foot_top, 40 + n)
	_rock(o, hand, "neck", x, z, nw, nd, foot_top - 0.2, under + 0.3, 140 + n)
	_rock(o, hand, "cap_b" if maxf(w, d) > 9.0 else "cap_a", x, z, w, d, under, top, 240 + n)
	chunk.solids.append(Solids.box(x, z, 0.0, fw, fd, -INF, foot_top))
	chunk.solids.append(Solids.box(x, z, 0.0, nw, nd, -INF, under))
	chunk.solids.append(Solids.box(x, z, 0.0, w, d, under, top))
	if n == IDOL:
		_holy(o, hand, x, z, nw, nd, (foot_top + under) * 0.5, top)


## The Idol is a god to the Crow Lads: a straw rope with paper streamers round its neck, and a red gate on its top.
static func _holy(o: Array, hand: Object, x: float, z: float, nw: float, nd: float, y: float, top: float) -> void:
	var hw := nw * 0.5 + 0.3
	var hd := nd * 0.5 + 0.3
	var ring := [Vector3(x - hw, y, z - hd), Vector3(x + hw, y, z - hd), Vector3(x + hw, y, z + hd), Vector3(x - hw, y, z + hd)]
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		if hand.has_method(&"tor"):
			hand.cord([a, b], 0.3, Kit.mat("brim_straw", STRAW, 0.95, 0.0, true))
		else:
			Toff._bar(o, a, b, 0.34, STRAW)
		for k in 3:
			var p := a.lerp(b, (k + 0.5) / 3.0)
			var out := (p - Vector3(x, y, z)).normalized() * 0.22
			Toff._box(o, p + out - Vector3.UP * 0.75, Vector3(0.34, 0.6, 0.06) if i % 2 == 0 else Vector3(0.06, 0.6, 0.34), Toff.PAPER)
	var at := Vector3(x + 3.0, top, z + 2.5)
	if hand.has_method(&"tor"):
		hand.put("gate", at, Kit.mat("delf_rope", Toff.RED, 0.9, 0.0, true))
		return
	for s: float in [-1.0, 1.0]:
		Toff._block(o, Transform3D(Basis.IDENTITY, at + Vector3(s * 1.5, 0, 0)), 0.34, 3.5, 0.34, Toff.RED, 0.8)
	Toff._box(o, at + Vector3.UP * 2.7, Vector3(3.4, 0.24, 0.26), Toff.RED)
	Toff._box(o, at + Vector3.UP * 3.4, Vector3(4.4, 0.32, 0.4), Toff.RED, 0.0, Toff.INK)


static func _cannon(chunk: Dictionary, o: Array, hand: Object, x: float, z: float, t: Array, g: float) -> void:
	var w: float = t[3]
	var d: float = t[4]
	var top: float = g + float(t[5])
	var under: float = g + float(BORE[2])
	for leg: Array in [[-d * 0.5, BORE[0]], [BORE[1], d * 0.5]]:
		var mz: float = z + (float(leg[0]) + float(leg[1])) * 0.5
		var ld: float = float(leg[1]) - float(leg[0])
		_rock(o, hand, "mass", x, mz, w - 0.8, ld, g - 0.3, under + 0.3, 60 + int(leg[0]))
		chunk.solids.append(Solids.box(x, mz, 0.0, w - 0.8, ld, -INF, under))
	_rock(o, hand, "cap_b", x, z, w, d, under, top, 77)
	chunk.solids.append(Solids.box(x, z, 0.0, w, d, under, top))


## Planks on two ropes, with rope rails: the solid is the planks alone.
static func _bridge(chunk: Dictionary, o: Array, hand: Object, at: Vector2, g: float) -> void:
	var l: float = BRIDGE[2]
	var w: float = BRIDGE[3]
	var y: float = g + float(BRIDGE[4])
	chunk.solids.append(Solids.box(at.x, at.y, 0.0, l, w, y - 0.4, y))
	var n := int(l / 0.8)
	if hand.has_method(&"tor"):
		var plank := Kit.mat("canopy_plank", Color("#6F5A4C"), 0.95, 0.0, true)
		var timber := Kit.mat("delf_timber", Toff.INDIGO, 0.9, 0.0, true)
		for i in n:
			hand._inst(Kit.mesh("block"), plank, Transform3D(Basis(Vector3.UP, 0.06 * sin(i * 2.7)) * Basis.from_scale(Vector3(0.7, 0.14, w)), Vector3(at.x - l * 0.5 + (i + 0.5) * l / n, y - 0.07, at.y)))
		for s: float in [-1.0, 1.0]:
			var z := at.y + s * w * 0.5
			for h: Array in [[-0.2, 0.14, 0.0, "brim_straw", STRAW], [0.95, 0.09, 0.22, "delf_rope", Toff.RED]]:
				var line := []
				for k in 9:
					line.append(Vector3(at.x + (k / 8.0 - 0.5) * l, y + float(h[0]) - float(h[2]) * absf(sin(k * PI / 4.0)), z))
				hand.cord(line, h[1], Kit.mat(h[3], h[4], 0.95, 0.0, true))
			for e: float in [-0.5, 0.0, 0.5]:
				hand._inst(Kit.mesh("block"), timber, Transform3D(Basis.from_scale(Vector3(0.17, 1.2, 0.17)), Vector3(at.x + e * (l - 0.3), y + 0.45, z)))
		return
	for i in n:
		var x := at.x - l * 0.5 + (i + 0.5) * l / n
		Toff._box(o, Vector3(x, y - 0.14, at.y), Vector3(0.66, 0.14, w), Toff.INDIGO.lightened(0.12), 0.06 * sin(i * 2.7))
	for s: float in [-1.0, 1.0]:
		var z := at.y + s * w * 0.5
		Toff._bar(o, Vector3(at.x - l * 0.5, y - 0.2, z), Vector3(at.x + l * 0.5, y - 0.2, z), 0.12, STRAW)
		Toff._bar(o, Vector3(at.x - l * 0.5, y + 0.95, z), Vector3(at.x + l * 0.5, y + 0.95, z), 0.07, Toff.RED)
		for e: float in [-0.5, 0.0, 0.5]:
			Toff._box(o, Vector3(at.x + e * (l - 0.3), y - 0.1, z), Vector3(0.14, 1.1, 0.14), Toff.INDIGO)


## The hermits' camp: the Writing Desk (a slab on a block, a scroll open on it), a lean-to of cloth, lantern posts.
static func _camp(chunk: Dictionary, o: Array, hand: Object) -> void:
	var g := Land.height(DESK.x, DESK.y)
	_rock(o, hand, "foot", DESK.x, DESK.y + 0.2, 1.4, 1.0, g - 0.2, g + 0.8, 11)
	Toff._block(o, Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(DESK.x, g + 0.78, DESK.y + 0.15)), 2.6, 0.3, 1.7, Toff.GRIT_LIT)
	Toff._block(o, Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(DESK.x - 0.2, g + 1.09, DESK.y + 0.1)), 1.3, 0.03, 0.8, Toff.PAPER)
	Toff._block(o, Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(DESK.x + 0.9, g + 1.09, DESK.y + 0.2)), 0.2, 0.12, 0.2, Toff.INK)
	chunk.solids.append(Solids.box(DESK.x, DESK.y + 0.15, 0.0, 2.6, 1.7, -INF, g + 1.1))
	# The lean-to: four poles, an indigo cloth pitched to the back, a red cord along its front.
	var l := Toff._at(LEAN.x, LEAN.y)
	for p: Array in [[-2.2, 1.5, 2.6], [2.2, 1.5, 2.6], [-2.2, -1.5, 1.3], [2.2, -1.5, 1.3]]:
		if not hand.has_method(&"tor"):
			Toff._box(o, l + Vector3(p[0], -0.1, p[1]), Vector3(0.16, float(p[2]) + 0.1, 0.16), Toff.INK.lightened(0.15))
		chunk.obstacles.append(Vector3(LEAN.x + float(p[0]), LEAN.y + float(p[1]), 0.2))
	var a := l + Vector3(-2.5, 2.6, 1.8)
	var b := l + Vector3(2.5, 2.6, 1.8)
	var c := l + Vector3(2.5, 1.2, -1.8)
	var d := l + Vector3(-2.5, 1.2, -1.8)
	if hand.has_method(&"tor"):
		hand.put("shelter", l, Kit.mat("brim_cloth", Toff.INDIGO.lightened(0.12), 0.95, 0.0, true))
	else:
		Toff._quad(o, a, b, c, d, Vector3.UP, Toff.INDIGO, l)
		Toff._quad(o, a - Vector3.UP * 0.04, b - Vector3.UP * 0.04, c - Vector3.UP * 0.04, d - Vector3.UP * 0.04, Vector3.DOWN, Toff.INDIGO.darkened(0.3), l + Vector3.UP * 4.0)
		Toff._bar(o, a, b, 0.08, Toff.RED)
	Toff._box(o, l + Vector3(0, 0.0, -0.4), Vector3(3.2, 0.12, 1.6), STRAW.darkened(0.2))
	# Lantern posts by the road and the fire, and a rack of brushes.
	for p: Array in [[502.5, 2.5], [493.5, -1.5]]:
		var q := Toff._at(p[0], p[1])
		if hand.has_method(&"tor"):
			hand.lamp(q)
		else:
			Toff._box(o, q, Vector3(0.16, 2.3, 0.16), Toff.INK.lightened(0.15))
			Toff._box(o, q + Vector3(0.3, 2.1, 0), Vector3(0.7, 0.08, 0.08), Toff.INK.lightened(0.15))
			Toff._box(o, q + Vector3(0.55, 1.6, 0), Vector3(0.32, 0.44, 0.32), Color("#FFB347"), 0.0, Toff.INK)
		chunk.obstacles.append(Vector3(p[0], p[1], 0.25))


## The brimstone springs: milky pools with crusted yellow rims, steam over them, and Mam Shipton's line, on which what was
## hung has turned to stone.
static func _springs(chunk: Dictionary, o: Array, water: Array, hand: Object) -> void:
	for i in POOLS.size():
		var p: Array = POOLS[i]
		var at := Toff._at(p[0], p[1]) - Vector3.UP * 0.1
		var r: float = p[2]
		Toff._lathe(o, at, [[r + 0.7, 0.0], [r + 0.5, 0.3], [r + 0.1, 0.38], [r - 0.2, 0.16], [0.0, 0.1]], 12, [SULPHUR.darkened(0.25), SULPHUR, SULPHUR.lightened(0.2), MILK.darkened(0.2)], 0.86)
		Toff._lathe(water, at, [[r - 0.15, 0.24], [0.0, 0.24]], 12, [MILK], 0.86)
		for k in 3:
			var a := 1.3 + TAU * k / 3.0 + i
			var q := at + Vector3(cos(a) * r * 0.4, 0.5 + 0.5 * k, sin(a) * r * 0.35)
			Toff._rock(water, q, Vector3(1.1, 0.7, 1.0) * (0.6 + 0.25 * k) * (r / 3.0), a, STEAM, 500 + i * 3 + k)
		chunk.obstacles.append(Vector3(p[0], p[1], r + 0.4))
	var a := Toff._at(LINE[0].x, LINE[0].y)
	var b := Toff._at(LINE[1].x, LINE[1].y)
	for q: Vector3 in [a, b]:
		if not hand.has_method(&"tor"):
			Toff._box(o, q - Vector3.UP * 0.1, Vector3(0.16, 2.3, 0.16), Toff.INK.lightened(0.15))
		chunk.obstacles.append(Vector3(q.x, q.z, 0.25))
	if hand.has_method(&"tor"):
		hand.put("washing", a, Kit.mat("brim_stoned", STONED.lightened(0.15), 0.95, 0.0, true), -atan2(b.z - a.z, b.x - a.x))
		return
	Toff._bar(o, a + Vector3.UP * 2.1, b + Vector3.UP * 2.1, 0.06, STRAW)
	var hung := [Vector3(0.3, 0.5, 0.2), Vector3(0.22, 0.34, 0.22), Vector3(0.5, 0.26, 0.16), Vector3(0.2, 0.6, 0.2), Vector3(0.34, 0.3, 0.3)]
	for k in hung.size():
		var q := a.lerp(b, (k + 0.7) / (hung.size() + 0.4)) + Vector3.UP * 2.1
		var s: Vector3 = hung[k]
		Toff._box(o, q - Vector3.UP * (s.y + 0.25), s, STONED.lerp(SULPHUR, 0.12 * (k % 3)), 0.5 * k)
		Toff._box(o, q - Vector3.UP * 0.27, Vector3(0.03, 0.27, 0.03), STRAW)

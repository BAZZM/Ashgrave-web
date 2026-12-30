extends RefCounted

## Malhollow (docs/MALHOLLOW.md): the limestone cliff of the Cove and the plateau's whole rim, the ledges of Gordle Scar
## and its waterfall, the stair's gate, Jenny's Foss, the shepherd's fold and the cracked Pavement. The land itself (the
## plateau's height, the cuts in it, roads, places) is land.gd's. Loaded by overworld_terrain.gd (STEP_COVE) when a chunk
## of that corner is first built: never preload it.
## The plateau is real ground. What this file adds along its rim is the face: blocks of limestone CELL square that stop a
## body below and carry it on top, level with the ground behind them. Both tiers get the same shapes and solids.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")

const LIME := Color("#D9D6C8")
const FALL := Color("#E4F0F2")
const POOL := Color("#9CC6CC")
const WOOL := Color("#EFE7D2")

## The face is laid in squares this wide, FACE deep into the plateau from a little outside its rim.
const CELL := 3.0
const FACE := 4.6
## ---- Gordle Scar's ledges, from Land.SCAR: [x, z, width, depth, top over Land.SCAR_Y]. Each is a running jump (2.8) over
## the last, side to side up the gorge; the sixth is a double jump (4.8); the last leaves a step onto the plateau.
const LEDGES := [
	[-3.0, -9.2, 8.0, 5.2, 2.8],
	[3.0, -14.4, 8.0, 5.2, 5.6],
	[-3.0, -19.6, 8.0, 5.2, 8.4],
	[3.0, -24.8, 8.0, 5.2, 11.2],
	[-3.0, -30.0, 8.0, 5.2, 14.0],
	[3.0, -35.2, 8.0, 5.2, 18.8],
	[-3.0, -39.6, 8.0, 4.4, 21.6],
]
## Red rope hangs where each climb begins: [x, z, foot, top] from Land.SCAR over Land.SCAR_Y.
const ROPES := [[-1.6, -6.4, 0.0, 2.8], [0.2, -11.9, 2.8, 5.6], [-0.2, -17.1, 5.6, 8.4], [0.2, -22.3, 8.4, 11.2], [-0.2, -27.5, 11.2, 14.0], [0.2, -32.7, 14.0, 18.8], [-0.2, -37.5, 18.8, 21.6]]
const CHEST := Vector2(560.0, -188.0)
const CHEST_ID := "scar_chest"
## Jenny's Foss: the low crag the water comes over, [x, z, width, depth, top over the ground], and its pool.
const FOSS := [[503.0, -119.4, 9.0, 4.0, 5.2], [497.4, -118.6, 4.0, 3.4, 3.2], [508.4, -120.4, 3.4, 3.0, 3.8]]
const FOSS_POOL := Vector3(503.0, -115.2, 2.2)
## The shepherd's fold: its middle and how wide; and his sheep, [x, z, turn in degrees].
const FOLD := Vector2(437.0, -139.0)
const FOLD_R := 3.6
const SHEEP := [[436.2, -138.4, 30], [438.4, -140.0, 200], [437.4, -137.2, 110], [453.0, -122.6, 60], [441.0, -124.0, 300], [456.4, -150.0, 150]]
## Nothing of the land's scatter within these: [x, z, radius].
const CLEAR := [[444, -134, 12], [505, -114, 11], [557, -128, 8], [452, -190, 15], [560, -188, 5], [396, -194, 7], [450, -166, 7]]


## Whether the land's scatter (trees, rocks, foes, nodes) may put something at p: not in the face, the gorge or the stair.
static func open(p: Vector2) -> bool:
	if p.x < Land.STRID_X:
		return true
	var e := Land.cove_edge(p.x, p.y)
	if e > -4.0 and e < FACE + 3.0 and p.y < Land.COVE_Z + 6.0:
		return false
	if Land.scar_off(p.x, p.y) < 3.0 or Land.stair_off(p.x, p.y) < 3.0:
		return false
	for c in CLEAR:
		if p.distance_squared_to(Vector2(c[0], c[1])) < c[2] * c[2]:
			return false
	return true


## Whether the square with its middle at (x, z) is part of the face.
static func _faced(x: float, z: float) -> bool:
	var e := Land.cove_edge(x, z)
	return e >= -0.6 and e < FACE and absf(x - Land.STAIR_X) > Land.STAIR_HALF - 0.2


## A chunk's share: whatever has its middle in `rect`.
static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	if rect.end.x <= Land.STRID_X or rect.position.y >= Land.EAST_Z:
		return
	var o := Toff._new()
	var rock := Toff._new()
	var water := Toff._new()
	var hand: Object = Kit.hand(ow.terrain)  # on the desktop, modelled pieces (land/climb_parts.gd)
	if hand.has_method(&"tor"):
		hand.into = o  # into the chunk's one mesh
	_face(chunk, rect, rock)
	var s: Vector2 = Land.SCAR
	for i in LEDGES.size():
		var l: Array = LEDGES[i]
		var at := s + Vector2(l[0], l[1])
		if rect.has_point(at):
			Toff._mass(rock, at.x, at.y, l[2], l[3], Land.SCAR_Y - 0.4, Land.SCAR_Y + float(l[4]), 300 + i)
			chunk.solids.append(Solids.box(at.x, at.y, 0.0, l[2], l[3], -INF, Land.SCAR_Y + float(l[4])))
	for r: Array in ROPES:
		var at := s + Vector2(r[0], r[1])
		if rect.has_point(at):
			var y: float = Land.SCAR_Y + float(r[2])
			if hand.has_method(&"tor"):
				hand.rope(Vector3(at.x, y, at.y + 0.32), Land.SCAR_Y + float(r[3]))
				continue
			Toff._box(o, Vector3(at.x, y + 0.2, at.y + 0.32), Vector3(0.14, float(r[3]) - float(r[2]) - 0.1, 0.14), Toff.RED)
			Toff._box(o, Vector3(at.x, y + 0.3, at.y + 0.32), Vector3(0.44, 0.3, 0.44), Toff.RED)
	if rect.has_point(Vector2(s.x, Land.SCAR_END + 1.0)):
		_scar_fall(o, water)
	if rect.has_point(CHEST) and not Run.data.ow_opened.has(CHEST_ID):
		ow.terrain.add_chest(chunk, CHEST_ID, Vector3(CHEST.x, Land.COVE_TOP, CHEST.y), 0.0, 900, {"ember_ore": 6})
	if rect.has_point(Vector2(FOSS[0][0], FOSS[0][1])):
		_foss(chunk, o, rock, water)
	if rect.has_point(FOLD):
		_fold(chunk, o)
	for i in SHEEP.size():
		var sh: Array = SHEEP[i]
		if rect.has_point(Vector2(sh[0], sh[1])):
			_sheep(chunk, o, Toff._at(sh[0], sh[1]), deg_to_rad(sh[2]), i)
	var gate := Vector2(Land.STAIR_X, Land.STAIR_END - 1.5)
	if rect.has_point(gate):
		_gate(chunk, o, hand, Vector3(gate.x, Land.COVE_TOP, gate.y), Land.STAIR_HALF * 2.0 - 1.0)
	_beck(rect, water)
	_pavement(rect, o)
	_whiten(rock)
	Toff._add(o, rock, Transform3D.IDENTITY)
	Toff._commit(chunk, o, Kit.baked_mat(), true)
	if Run.Quality.land() and ResourceLoader.exists("res://land/wayside.gd"):
		load("res://land/wayside.gd").chunk(ow, chunk, rect, "cove")  # the wayside oddities (desktop tier)
	Toff._commit(chunk, water, Kit.mat("cove_water", Color.WHITE, 0.3, 0.12, true), false)


# ---------------------------------------------------------------- shapes

## Gritstone's colours to limestone's: pale, the cracks left dark.
static func _whiten(o: Array) -> void:
	var cols: PackedColorArray = o[2]
	for i in cols.size():
		var c := cols[i]
		if c != Toff.INK:
			cols[i] = c.lerp(LIME, 0.72)
	o[2] = cols


## The rim's face in this chunk: rows of squares, each run of them one mass and one solid.
static func _face(chunk: Dictionary, rect: Rect2, rock: Array) -> void:
	var z := rect.position.y + CELL * 0.5
	var n := 0
	while z < rect.end.y:
		var x := rect.position.x + CELL * 0.5
		var from := INF
		while x < rect.end.x + CELL:
			var on := x < rect.end.x and _faced(x, z)
			if on and from == INF:
				from = x - CELL * 0.5
			elif not on and from != INF:
				var to := x - CELL * 0.5
				var mid := (from + to) * 0.5
				# In lengths of two squares at most: a long mass turns some of its faces inside out.
				var parts := int(ceil((to - from) / (CELL * 2.0)))
				for k in parts:
					var w := (to - from) / parts
					Toff._mass(rock, from + (k + 0.5) * w, z, w, CELL, -0.6, Land.COVE_TOP, 500 + n * 5 + k + int(z) * 7)
				chunk.solids.append(Solids.box(mid, z, 0.0, to - from, CELL, -INF, Land.COVE_TOP))
				from = INF
				n += 1
			x += CELL
		z += CELL


## The fall at the head of the Scar: over the back wall, down beside the last ledge to a pool.
static func _scar_fall(o: Array, water: Array) -> void:
	var x: float = Land.SCAR.x + 3.6
	var z: float = Land.SCAR_END + 0.5
	var top: float = Land.COVE_TOP
	Toff._box(water, Vector3(x, Land.SCAR_Y, z), Vector3(3.2, top - Land.SCAR_Y, 0.3), FALL)
	Toff._box(water, Vector3(x, top + 0.02, z - 2.6), Vector3(3.2, 0.1, 5.0), FALL)
	Toff._lathe(water, Vector3(x, Land.SCAR_Y - 0.05, z + 2.4), [[3.0, 0.14], [0.0, 0.14]], 12, [POOL], 0.8)
	for i in 5:
		var a := PI * (i + 0.5) / 5.0
		Toff._rock(water, Vector3(x + cos(a) * 1.8, Land.SCAR_Y, z + 0.6 + sin(a) * 1.5), Vector3(1.1, 0.6 + 0.2 * (i % 3), 1.0), a, FALL.lightened(0.3), 700 + i)


## Jenny's Foss: a low crag, the water over its middle into a round pool, a dark cave mouth behind the water.
static func _foss(chunk: Dictionary, o: Array, rock: Array, water: Array) -> void:
	for i in FOSS.size():
		var f: Array = FOSS[i]
		var g := Land.height(f[0], f[1])
		Toff._mass(rock, f[0], f[1], f[2], f[3], g - 0.4, g + float(f[4]), 800 + i)
		chunk.solids.append(Solids.box(f[0], f[1], 0.0, f[2], f[3], -INF, g + float(f[4])))
	var f: Array = FOSS[0]
	var g := Land.height(f[0], f[1])
	var face: float = float(f[1]) + float(f[3]) * 0.5
	Toff._box(o, Vector3(f[0], g, face + 0.1), Vector3(2.2, 2.6, 0.1), Toff.INK)
	Toff._box(water, Vector3(f[0], g, face + 0.3), Vector3(2.6, float(f[4]) + 0.05, 0.22), FALL)
	Toff._box(water, Vector3(f[0], g + float(f[4]) + 0.02, face - 1.2), Vector3(2.6, 0.1, 2.8), FALL)
	var p := Vector3(FOSS_POOL.x, Land.height(FOSS_POOL.x, FOSS_POOL.y) - 0.05, FOSS_POOL.y)
	Toff._lathe(o, p, [[FOSS_POOL.z + 0.6, 0.0], [FOSS_POOL.z + 0.3, 0.22], [FOSS_POOL.z, 0.1], [0.0, 0.06]], 12, [LIME.darkened(0.3), LIME.darkened(0.15), POOL.darkened(0.2)], 0.9)
	Toff._lathe(water, p, [[FOSS_POOL.z, 0.16], [0.0, 0.16]], 12, [POOL], 0.9)
	chunk.obstacles.append(Vector3(FOSS_POOL.x, FOSS_POOL.y, FOSS_POOL.z + 0.3))
	# Paper charms on a cord over the pool: the queen's.
	var a := Vector3(f[0] - 3.6, g + 3.0, face + 0.4)
	var b := Vector3(f[0] + 3.6, g + 3.4, face + 0.4)
	Toff._bar(o, a, b, 0.06, Toff.RED)
	for k in 5:
		Toff._box(o, a.lerp(b, (k + 0.5) / 5.0) - Vector3.UP * 0.62, Vector3(0.3, 0.56, 0.05), Toff.PAPER)


## A dry-stone ring with a gap, three sheep in it.
static func _fold(chunk: Dictionary, o: Array) -> void:
	for i in 14:
		if i == 3:
			continue  # the gap, toward the fire
		var a := TAU * i / 14.0
		var p := FOLD + Vector2(cos(a), sin(a)) * FOLD_R
		Toff._rock(o, Toff._at(p.x, p.y) - Vector3.UP * 0.1, Vector3(1.9, 1.0 + 0.2 * (i % 3), 1.1), -a + PI * 0.5, LIME.darkened(0.12), 60 + i)
		chunk.obstacles.append(Vector3(p.x, p.y, 0.7))


## A sheep: a woolly lump, a dark head, four legs. Nobody has taught it to move.
static func _sheep(chunk: Dictionary, o: Array, at: Vector3, yaw: float, n: int) -> void:
	chunk.obstacles.append(Vector3(at.x, at.z, 0.6))
	if Run.Quality.land() and ResourceLoader.exists("res://land/way_parts.gd"):
		load("res://land/way_parts.gd").hang(["sheep_a", "sheep_b", "sheep_c"][n % 3], chunk.root, at, yaw)  # the desktop's model
		return
	var b := Basis(Vector3.UP, yaw)
	# Up on its legs, so it reads as a beast and not a pale boulder: the fleece clear of the ground, a dark face held
	# out in front with two ears, a stub of a tail.
	Toff._rock(o, at + Vector3.UP * 0.5, Vector3(1.15, 0.66, 0.74), yaw, WOOL, 90 + n)
	Toff._block(o, Transform3D(b, at + b * Vector3(0.44, 0.74, 0.0)), 0.3, 0.34, 0.4, WOOL.darkened(0.06))
	Toff._block(o, Transform3D(b, at + b * Vector3(0.78, 0.66, 0.0)), 0.36, 0.3, 0.24, Toff.INK.lightened(0.1))
	for e: float in [-1.0, 1.0]:
		Toff._block(o, Transform3D(b, at + b * Vector3(0.66, 0.9, 0.17 * e)), 0.1, 0.08, 0.16, Toff.INK.lightened(0.1))
	Toff._block(o, Transform3D(b, at + b * Vector3(-0.62, 0.7, 0.0)), 0.14, 0.14, 0.14, WOOL.darkened(0.06))
	for q: Vector3 in [Vector3(0.34, 0, 0.2), Vector3(0.34, 0, -0.2), Vector3(-0.34, 0, 0.2), Vector3(-0.34, 0, -0.2)]:
		Toff._block(o, Transform3D(b, at + b * q), 0.1, 0.56, 0.1, Toff.INK.lightened(0.1))


## The red gate at the stair's head.
static func _gate(chunk: Dictionary, o: Array, hand: Object, at: Vector3, wide: float) -> void:
	for s: float in [-1.0, 1.0]:
		if not hand.has_method(&"tor"):
			Toff._block(o, Transform3D(Basis.IDENTITY, at + Vector3(s * wide * 0.5, -0.1, 0)), 0.4, 4.4, 0.4, Toff.RED, 0.8)
		chunk.obstacles.append(Vector3(at.x + s * wide * 0.5, at.z, 0.3))
	if hand.has_method(&"tor"):
		hand.put("gate", at, Kit.mat("delf_rope", Toff.RED, 0.9, 0.0, true), 0.0, Vector3(wide / 3.0, 1.22, 1.25))
		return
	Toff._box(o, at + Vector3.UP * 3.3, Vector3(wide + 0.8, 0.26, 0.3), Toff.RED)
	Toff._box(o, at + Vector3.UP * 4.1, Vector3(wide + 2.0, 0.36, 0.46), Toff.RED, 0.0, Toff.INK)


## The beck that comes out of the Cove's foot and runs out of its mouth: a ribbon on the ground, nothing to wade.
static func _beck(rect: Rect2, water: Array) -> void:
	var line := [Vector2(452.4, -176.4), Vector2(454.0, -168.0), Vector2(457.0, -158.0), Vector2(455.0, -148.0), Vector2(458.0, -138.0), Vector2(462.0, -128.0), Vector2(470.0, -121.0)]
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		if not rect.has_point((a + b) * 0.5):
			continue
		var side := (b - a).orthogonal().normalized() * (0.5 + 0.12 * i)
		var up := Vector3.UP * 0.06
		Toff._quad(water, Toff._at(a.x - side.x, a.y - side.y) + up, Toff._at(a.x + side.x, a.y + side.y) + up, Toff._at(b.x + side.x, b.y + side.y) + up, Toff._at(b.x - side.x, b.y - side.y) + up, Vector3.UP, POOL,
			Toff._at(a.x, a.y) - Vector3.UP)


## The Pavement: the plateau's top cracked into clints, drawn as dark slots in the ground round the place of that name
## and along the Cove's rim.
static func _pavement(rect: Rect2, o: Array) -> void:
	var rng := RandomNumberGenerator.new()
	var y: float = Land.COVE_TOP + 0.03
	var x0 := snappedf(maxf(rect.position.x, 404.0), 3.0)
	var x := x0
	while x < minf(rect.end.x, 498.0):
		var z := snappedf(maxf(rect.position.y, -203.0), 3.0)
		while z < minf(rect.end.y, Land.COVE_Z):
			rng.seed = int(x * 31.0 + z * 17.0) + 9000
			var e := Land.cove_edge(x, z)
			if e > FACE + 0.5 and e < 26.0 and rng.randf() < 0.62:
				var p := Vector3(x + rng.randf_range(-0.9, 0.9), y, z + rng.randf_range(-0.9, 0.9))
				var long := rng.randf_range(1.6, 3.4)
				var turn := (0.0 if rng.randf() < 0.5 else PI * 0.5) + rng.randf_range(-0.16, 0.16)
				var b := Basis(Vector3.UP, turn)
				var u := b * Vector3(long * 0.5, 0, 0)
				var v := b * Vector3(0, 0, rng.randf_range(0.07, 0.16))
				Toff._quad(o, p - u - v, p + u - v, p + u + v, p - u + v, Vector3.UP, Toff.INK.lerp(LIME, 0.25), p - Vector3.UP)
			z += 3.0
		x += 3.0

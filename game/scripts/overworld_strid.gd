extends RefCounted

## The Strid Woods' buildings and rocks (docs/STRID.md): Boltby Priory, the Strid's rock squeeze and its jumps, Barden
## Tower and the falls. The land itself (bounds, river, heights, region, roads, places) is land.gd's. Loaded by
## overworld_terrain.gd (STEP_STRID) when a chunk of that corner is first built: never preload it.
## Everything is put together from overworld_toff.gd's shapes: one mesh a chunk with its colours in the vertices, one more
## for water and light. Both tiers get the same solids; the desktop tier (Kit.dressed) adds the drawn rocks and pines of
## overworld_spots.gd, curved roofs, masonry courses and the small dressing.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/overworld_toff.gd")

const OLD := Color("#77798A")  # the priory's and the tower's dressed stone
const OLD_LIT := Color("#A3A6B4")
const WHITE_WATER := Color("#E4F6EE")
const JADE_WATER := Color("#8FCDBB")
const BRONZE := Color("#4F7A6C")
const LAMP := Color("#FFB347")
const MOSS := Color("#5F6650")
const STRAW := Color("#C9B27A")
const DEAD := Color("#6F6A74")

## ---- The Strid: gritstone standing in the Wharr, [x, z, width, depth, top (world height)]. The line of jumps is EAST,
## WEST (the stride, 2.5 m of water), FLAT (4 m on), HIGH (4.8 up: a double jump), then down onto the path, back north up
## it, and a sprint south to STACK, which nothing but a sprint jump reaches.
const EAST := [250.8, -92.0, 6.4, 9.0, 0.35]
const WEST := [241.85, -92.0, 6.5, 9.0, 0.35]
const FLAT := [245.2, -102.6, 3.6, 3.4, 1.2]
const HIGH := [250.7, -108.2, 4.2, 5.0, 6.0]
const STACK := [251.4, -77.8, 5.0, 7.4, 9.6]
## The walls that squeeze the river above and below the stride; each stands against its neighbour, with no gap between.
const WALLS := [[240.0, -99.0, 3.6, 5.0, 2.0], [241.2, -84.6, 6.4, 5.8, 1.6], [251.7, -85.75, 5.0, 3.5, 1.0]]
## Where the sprint begins, and where it leaves the ground.
const RUN_FROM := Vector2(256.4, -116.0)
const RUN_JUMP := Vector2(252.67, -88.4)
const CHEST := Vector3(252.4, 9.6, -76.4)
const CHEST_ID := "strid_chest"
## Rope posts along the line: [x, z, foot (world height)].
const POSTS := [[248.2, -88.4, 0.35], [248.2, -95.8, 0.35], [244.5, -88.4, 0.35], [242.4, -95.9, 0.35], [243.9, -103.8, 1.2], [249.5, -106.7, 6.0], [251.9, -109.7, 6.0], [253.0, -80.5, 9.6], [249.8, -80.5, 9.6]]

## ---- Boltby Priory. The nave runs west to east (x) between two walls (z); PIERS stand on the south one, a bay apart.
const NAVE_W := 274.0
const NAVE_E := 296.0
const NAVE_N := -129.5
const NAVE_S := -118.5
const BAY := 4.4
## Each bay of the south side, from the west: the height its arch's wall stands to, 0 where it has fallen (the road down
## to the Strid goes out there); and each pier's own height.
const BAYS := [7.4, 0.0, 8.2, 9.2, 9.2]
const PIERS := [7.4, 5.2, 8.2, 9.2, 9.2]
## The lived-in part, houses of the town kit: [x, z, turn, width, wall height, depth, rise].
const RANGES := [[310.2, -119.0, -PI * 0.5, 12.0, 4.4, 5.4, 2.6], [305.2, -107.6, PI, 9.0, 4.0, 5.0, 2.4]]
const GATE := Vector2(301.2, -98.0)
const GATE_YAW := 0.54
const TORII := Vector2(295.4, -108.0)
const BELL := Vector2(280.5, -111.5)
## [x, z, height, lean in degrees].
const GRAVES := [[270.4, -134.4, 1.1, 5.0], [272.8, -134.0, 1.4, -4.0], [275.2, -134.6, 1.0, 8.0], [277.8, -134.2, 1.3, 2.0], [271.4, -137.6, 1.3, -7.0], [274.2, -137.9, 1.0, 3.0],
	[276.8, -137.4, 1.5, -3.0], [280.6, -136.4, 1.1, 6.0], [283.2, -134.8, 1.3, -5.0], [285.8, -135.6, 1.0, 4.0]]
const TOROS := [[286.4, -115.4, 0], [294.8, -112.6, 0], [291.0, -106.0, 0], [298.6, -109.0, 0], [272.0, -121.4, 90], [272.0, -126.6, 90], [268.2, -103.0, 0], [264.6, -106.6, 0], [306.4, -127.4, 0]]

## ---- Barden Tower: its middle, half its side, how thick its walls are. It is open to the south, where the road ends.
const TOWER := Vector2(262.0, -181.0)
const TOWER_HALF := 4.5
## Its floors that still hold, [x from the middle, z from it, width, depth, top over the ground].
const FLOORS := [[-2.0, -1.75, 3.0, 3.5, 3.0], [2.25, -1.5, 2.5, 4.0, 6.0], [-2.1, 2.3, 2.8, 2.4, 10.0], [1.0, -2.1, 5.0, 2.8, 13.2]]

## ---- The Valley of Desolation: the rock step the falls come over and its sides, [x, z, width, depth, top over FALLS_Y].
const FALLS_Y := 2.7
const CRAG := [[324.0, -179.0, 11.0, 7.0, 10.4], [314.6, -178.0, 8.0, 7.6, 7.6], [333.6, -177.6, 8.4, 8.0, 8.6], [311.0, -170.6, 5.4, 7.4, 5.0], [338.0, -169.4, 5.6, 8.6, 5.6]]
const POOL := Vector2(324.0, -171.6)
const POOL_R := Vector2(4.6, 3.3)

## Pines: [piece on the desktop tier, x, z, turn in degrees, size].
const PINES := [["pine_low", 283.6, -103.4, 30, 1.5], ["pine_tall", 270.6, -114.2, 80, 0.95], ["pine_wind", 314.6, -127.4, 200, 1.0], ["pine_tall", 311.6, -100.6, 140, 1.0], ["pine_wind", 267.8, -130.0, 300, 1.0], ["pine_tall", 288.2, -139.4, 20, 1.05],
	["pine_wind", 236.2, -86.4, 100, 0.95], ["pine_tall", 235.4, -100.4, 30, 1.0], ["pine_low", 259.6, -84.6, 200, 1.5], ["pine_wind", 260.4, -101.0, 280, 1.0],
	["pine_tall", 270.2, -186.4, 70, 1.05], ["pine_wind", 253.4, -186.0, 10, 1.0], ["pine_low", 271.8, -170.4, 250, 1.4],
	["pine_tall", 306.6, -164.0, 0, 1.0], ["pine_wind", 341.4, -161.4, 160, 1.05], ["pine_low", 314.6, -160.4, 60, 1.4]]
## Dead ones: [x, z, turn in degrees, height].
const SNAGS := [[317.2, -168.2, 20, 6.4], [331.2, -168.4, 200, 7.0], [333.4, -160.0, 90, 5.6], [309.4, -157.0, 300, 6.2], [341.6, -173.6, 140, 6.6], [329.2, -152.6, 40, 5.4], [271.4, -178.0, 0, 5.8]]
## Loose gritstone: [piece on the desktop tier, x, z, scale, turn in degrees]. Its size at scale 1 is in ROCK_SIZE.
const ROCKS := [["rock_grit_1", 236.4, -106.6, 1.2, 30], ["rock_grit_3", 236.0, -79.4, 1.2, 110], ["rock_grit_2", 258.2, -87.6, 1.0, 60], ["rock_grit_3", 245.0, -115.0, 1.3, 15], ["rock_grit_2", 245.4, -75.4, 1.3, 80],
	["rock_grit_2", 269.6, -166.0, 1.0, 40], ["rock_grit_1", 254.4, -177.4, 1.0, 200], ["rock_grit_3", 256.0, -188.6, 1.1, 75],
	["rock_grit_1", 318.0, -174.0, 1.2, 0], ["rock_grit_2", 330.4, -173.4, 1.2, 70], ["rock_grit_3", 334.6, -164.4, 1.0, 100], ["rock_grit_1", 313.6, -164.4, 1.0, 45]]
const ROCK_SIZE := {"rock_grit_1": Vector3(2.3, 1.2, 1.7), "rock_grit_2": Vector3(1.75, 0.95, 1.95), "rock_grit_3": Vector3(3.2, 0.9, 2.4)}

## Nothing of the land's scatter within these: [x, z, radius]; nor along the gauntlet and its run-up.
const CLEAR := [[292, -122, 30], [301, -98, 9], [262, -168, 12], [262, -181, 11], [324, -170, 15], [324, -160, 7], [312, -172, 9], [337, -171, 9], [318, -70, 4]]
const GAUNTLET := Rect2(232, -120, 30, 50)


## Whether the land's scatter (trees, rocks, foes, nodes) may put something at p: false where this file builds.
static func open(p: Vector2) -> bool:
	if GAUNTLET.has_point(p):
		return false
	for c in CLEAR:
		if p.distance_squared_to(Vector2(c[0], c[1])) < c[2] * c[2]:
			return false
	for s in PINES + ROCKS:
		if p.distance_squared_to(Vector2(s[1], s[2])) < 9.0:
			return false
	for s in SNAGS:
		if p.distance_squared_to(Vector2(s[0], s[1])) < 9.0:
			return false
	return true


## A chunk's share: whatever has its middle in `rect`.
static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var o := Toff._new()
	var water := Toff._new()
	var lamps := Toff._new()
	_strid(ow, chunk, rect, o, water)
	_nave(chunk, rect, o)
	_cloister(ow, chunk, rect, o, lamps)
	if rect.has_point(TOWER):
		_tower(chunk, o)
	_falls(chunk, rect, o, water)
	for s in ROCKS:
		if rect.has_point(Vector2(s[1], s[2])):
			_boulder(chunk, o, s)
	for s in PINES:
		if rect.has_point(Vector2(s[1], s[2])):
			var at := Toff._at(s[1], s[2]) - Vector3.UP * 0.1
			if Kit.dressed():
				Toff._add(o, _drawn(s[0]), Transform3D(Basis(Vector3.UP, deg_to_rad(s[3])).scaled(Vector3.ONE * float(s[4])), at))
			else:
				Toff._pine(o, at, 1.1, deg_to_rad(s[3]))
			chunk.obstacles.append(Vector3(s[1], s[2], 0.45))
	for s in SNAGS:
		if rect.has_point(Vector2(s[0], s[1])):
			_snag(o, Toff._at(s[0], s[1]), deg_to_rad(s[2]), s[3])
			chunk.obstacles.append(Vector3(s[0], s[1], 0.4))
	if Kit.dressed():
		(load("res://land/gags.gd") as GDScript).call(&"place", chunk, rect)  # what the cities' quests talk about, standing about
	Toff._commit(chunk, o, Kit.baked_mat(), true)
	Toff._commit(chunk, water, Kit.mat("strid_water", Color.WHITE, 0.3, 0.12, true), false)
	Toff._commit(chunk, lamps, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0), false)


# ---------------------------------------------------------------- shapes

static var _pieces := {}


## A piece drawn in Blender (overworld_spots.gd), its stone darkened to this land's; the desktop tier only.
static func _drawn(key: String) -> Array:
	if not _pieces.has(key):
		var p: Array = Kit.spots().piece(key)
		if key.begins_with("rock"):
			var cols: PackedColorArray = p[2]
			for i in cols.size():
				cols[i] = cols[i] * Color(0.8, 0.8, 0.84)
			p = [p[0], p[1], cols, p[3]]
		_pieces[key] = p
	return _pieces[key]


static func _yaw_of(d: Vector2) -> float:
	return atan2(-d.y, d.x)


## A mass of gritstone and its solid; `row` as EAST and the rest. It goes down into the river's bed.
static func _shelf(chunk: Dictionary, rect: Rect2, o: Array, row: Array, foot: float, seed_: int) -> void:
	if rect.has_point(Vector2(row[0], row[1])):
		Toff._mass(o, row[0], row[1], row[2], row[3], foot, row[4], seed_)
		chunk.solids.append(Solids.box(row[0], row[1], 0.0, row[2], row[3], -INF, row[4]))
		if Kit.dressed():
			# Moss in the hollows of its top, and a crack or two.
			for k in 4:
				var x: float = row[0] + row[2] * 0.3 * sin(k * 2.4 + seed_)
				var z: float = row[1] + row[3] * 0.32 * cos(k * 1.9 + seed_ * 1.3)
				if k < 3:
					_foam(o, Vector3(x, row[4] + 0.012 + 0.004 * k, z), 0.4 + 0.25 * absf(sin(seed_ + k)), 0.6 + 0.35 * absf(cos(seed_ + k)), seed_ + k * 1.1, MOSS if k % 2 else MOSS.lerp(Toff.GRIT_LIT, 0.45))
				else:
					Toff._box(o, Vector3(x, row[4] - 0.03, z), Vector3(row[2] * 0.34, 0.045, 0.06), Toff.INK, seed_ * 1.7)


static func _boulder(chunk: Dictionary, o: Array, s: Array) -> void:
	var yaw := deg_to_rad(s[4])
	var size: Vector3 = ROCK_SIZE[s[0]] * float(s[3])
	var at := Toff._at(s[1], s[2])
	at.y = maxf(at.y, Land.WATER_Y - 0.5) - 0.12
	if Kit.dressed():
		Toff._add(o, _drawn(s[0]), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * float(s[3])), at))
	else:
		Toff._rock(o, at, size * Vector3(1.1, 1.0, 1.1), yaw, Toff.GRIT, int(s[1]))
	chunk.solids.append(Solids.box(s[1], s[2], yaw, size.x, size.z, -INF, at.y + size.y))


## Dressed stone standing on `foot` (its frame: x along the wall, z out of it), w by h by d: on the desktop tier in courses of
## stones, each a tone of its own, with a dark joint here and there.
static func _masonry(o: Array, foot: Transform3D, w: float, h: float, d: float, seed_: int) -> void:
	if not Kit.dressed():
		Toff._block(o, foot, w, h, d, OLD, 1.0, OLD_LIT)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + seed_
	var mid := foot * Vector3(0, h * 0.5, 0)
	var rows := maxi(1, int(round(h / 0.8)))
	var rh := h / rows
	for side in 4:
		var along := w if side % 2 == 0 else d
		var out := (d if side % 2 == 0 else w) * 0.5
		var f := foot * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO)
		var n := maxi(1, int(round(along / 1.5)))
		for r in rows:
			var x0 := -along * 0.5
			for i in n + 1:
				var x1 := clampf(-along * 0.5 + along * (i + (0.5 if r % 2 == 0 else 1.0)) / n, -along * 0.5, along * 0.5)
				if x1 - x0 < 0.02:
					continue
				var col := OLD.lerp(Toff.INDIGO, rng.randf_range(0.0, 0.24)).lerp(OLD_LIT, rng.randf_range(0.0, 0.22))
				Toff._quad(o, f * Vector3(x0, r * rh, out), f * Vector3(x1, r * rh, out), f * Vector3(x1, (r + 1) * rh, out), f * Vector3(x0, (r + 1) * rh, out), f.basis.z, col, mid)
				if r > 0 and rng.randf() < 0.3:
					Toff._quad(o, f * Vector3(x0, r * rh, out + 0.015), f * Vector3(x1, r * rh, out + 0.015), f * Vector3(x1, r * rh + 0.07, out + 0.015), f * Vector3(x0, r * rh + 0.07, out + 0.015), f.basis.z, Toff.INK, mid)
				x0 = x1
	var c: Array = []
	for q in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		c.append(foot * Vector3(q.x * w, h, q.y * d))
	Toff._quad(o, c[0], c[1], c[2], c[3], Vector3.UP, OLD_LIT, mid)


## A broken wall from a to b, one length for each of `tops` (heights over `foot`), and its solids.
static func _ruin(chunk: Dictionary, o: Array, a: Vector2, b: Vector2, thick: float, foot: float, tops: Array, seed_: int) -> void:
	var d := (b - a).normalized()
	var w := a.distance_to(b) / tops.size()
	var yaw := _yaw_of(d)
	for i in tops.size():
		var c := a + d * w * (i + 0.5)
		var h: float = tops[i]
		var f := Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, foot - 0.5, c.y))
		_masonry(o, f, w, h + 0.5, thick, seed_ + i)
		if Kit.dressed():
			# What is left of the next course, so that the top is broken and not cut.
			var k := absf(sin((seed_ + i) * 2.3))
			Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3((k - 0.5) * w * 0.4, h + 0.5, 0)), w * (0.3 + 0.3 * k), 0.3 + 0.3 * k, thick * 0.8, OLD, 0.8, OLD_LIT)
			# Moss along the top where rain sits, and a fall of it down one face.
			Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3((0.5 - k) * w * 0.22, h + 0.46, 0)), w * (0.5 + 0.3 * k), 0.12, thick * 1.06, MOSS, 0.9, MOSS.lerp(OLD_LIT, 0.3))
			if (seed_ + i) % 2 == 0:
				var side := 1.0 if (seed_ + i) % 4 == 0 else -1.0
				for q in 3:
					Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3((k - 0.5) * w * 0.5 + 0.34 * (q - 1), h + 0.5 - (0.9 + 0.7 * absf(sin(seed_ + q * 2.1))), side * thick * 0.5)), 0.3, 0.9 + 0.7 * absf(sin(seed_ + q * 2.1)), 0.07, MOSS.darkened(0.1 * q), 0.7)
		chunk.solids.append(Solids.box(c.x, c.y, yaw, w, thick, -INF, foot + h))


## The underside of a pointed arch `w` wide at x from its middle: from `spring` up to `apex`.
static func _point(x: float, w: float, spring: float, apex: float) -> float:
	var u := w * 0.5 + absf(x)
	return spring + (apex - spring) * sqrt(maxf(0.0, w * w - u * u)) / (w * 0.866)


## The wall over a pointed arch, `w` wide between what carries it, up to `top`; f's origin is on the ground under its middle.
## A body goes under it.
static func _arch(chunk: Dictionary, o: Array, f: Transform3D, w: float, spring: float, apex: float, top: float, thick: float) -> void:
	var n := 12 if Kit.dressed() else 6
	var mid := f * Vector3(0, top, 0)
	for i in n:
		var x0 := -w * 0.5 + w * i / n
		var x1 := -w * 0.5 + w * (i + 1) / n
		var y0 := _point(x0, w, spring, apex)
		var y1 := _point(x1, w, spring, apex)
		for s in [-1.0, 1.0]:
			var z: float = s * thick * 0.5
			Toff._quad(o, f * Vector3(x0, y0, z), f * Vector3(x1, y1, z), f * Vector3(x1, top, z), f * Vector3(x0, top, z), f.basis.z * s, OLD, mid)
			# The ring of long stones, a hand proud, and its edge.
			var p : float = z + s * 0.09
			var c := OLD_LIT if i % 2 else OLD_LIT.darkened(0.12)
			Toff._quad(o, f * Vector3(x0, y0 - 0.03, p), f * Vector3(x1, y1 - 0.03, p), f * Vector3(x1 * 1.08, y1 + 0.38, p), f * Vector3(x0 * 1.08, y0 + 0.38, p), f.basis.z * s, c, mid)
			Toff._quad(o, f * Vector3(x0, y0 - 0.03, p), f * Vector3(x1, y1 - 0.03, p), f * Vector3(x1, y1 - 0.03, z), f * Vector3(x0, y0 - 0.03, z), Vector3.DOWN, Toff.SLATE, mid)
			Toff._quad(o, f * Vector3(x0 * 1.08, y0 + 0.38, p), f * Vector3(x1 * 1.08, y1 + 0.38, p), f * Vector3(x1 * 1.08, y1 + 0.38, z), f * Vector3(x0 * 1.08, y0 + 0.38, z), Vector3.UP, OLD_LIT, mid)
		Toff._quad(o, f * Vector3(x0, y0, -thick * 0.5), f * Vector3(x1, y1, -thick * 0.5), f * Vector3(x1, y1, thick * 0.5), f * Vector3(x0, y0, thick * 0.5), f.basis * Vector3(-signf(x0 + x1), -0.5, 0), OLD.darkened(0.3), mid + Vector3.UP * 3.0)
	Toff._quad(o, f * Vector3(-w * 0.5, top, -thick * 0.5), f * Vector3(w * 0.5, top, -thick * 0.5), f * Vector3(w * 0.5, top, thick * 0.5), f * Vector3(-w * 0.5, top, thick * 0.5), Vector3.UP, OLD_LIT, mid - Vector3.UP * 3.0)
	chunk.solids.append(Solids.box(f.origin.x, f.origin.z, f.basis.get_euler().y, w, thick, f.origin.y + spring, f.origin.y + top))


## A pointed arch cut blind into a wall's face: f on the face, its z out of it.
static func _blind(o: Array, f: Transform3D, w: float, sill: float, spring: float, apex: float) -> void:
	var n := 8
	var mid := f * Vector3(0, spring, -1)
	for i in n:
		var x0 := -w * 0.5 + w * i / n
		var x1 := -w * 0.5 + w * (i + 1) / n
		var y0 := _point(x0, w, spring, apex)
		var y1 := _point(x1, w, spring, apex)
		Toff._quad(o, f * Vector3(x0, sill, 0.02), f * Vector3(x1, sill, 0.02), f * Vector3(x1, y1, 0.02), f * Vector3(x0, y0, 0.02), f.basis.z, Toff.INDIGO.darkened(0.25), mid)
		Toff._quad(o, f * Vector3(x0, y0, 0.08), f * Vector3(x1, y1, 0.08), f * Vector3(x1 * 1.25, y1 + 0.24, 0.08), f * Vector3(x0 * 1.25, y0 + 0.24, 0.08), f.basis.z, OLD_LIT, mid)
	for s in [-1.0, 1.0]:
		Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(s * (w * 0.5 + 0.1), sill, 0.02)), 0.22, spring - sill, 0.16, OLD_LIT)
	Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(0, sill - 0.22, 0.05)), w + 0.6, 0.22, 0.26, OLD_LIT)


## A hipped roof of tiles over w by d, its eaves at `at`: curved, its corners up, on the desktop tier.
static func _tiles(o: Array, at: Vector3, w: float, d: float, h: float, ridge: float, yaw: float) -> void:
	if Kit.dressed():
		Kit.spots()._roof(o, at, w, d, h, ridge, Toff.TILE, Color("#5A6896"), rad_to_deg(yaw))
		return
	var f := Transform3D(Basis(Vector3.UP, yaw), at)
	var e := [f * Vector3(-w * 0.5, 0, -d * 0.5), f * Vector3(w * 0.5, 0, -d * 0.5), f * Vector3(w * 0.5, 0, d * 0.5), f * Vector3(-w * 0.5, 0, d * 0.5)]
	var a := f * Vector3(-ridge * 0.5, h, 0)
	var b := f * Vector3(ridge * 0.5, h, 0)
	var mid := f * Vector3(0, h * 0.3, 0)
	Toff._quad(o, e[0], e[1], b, a, f.basis * Vector3(0, 1, -1), Toff.TILE, mid)
	Toff._quad(o, e[2], e[3], a, b, f.basis * Vector3(0, 1, 1), Toff.TILE, mid)
	Toff._tri(o, e[1], e[2], b, f.basis * Vector3(1, 1, 0), Toff.TILE.lightened(0.08), mid)
	Toff._tri(o, e[3], e[0], a, f.basis * Vector3(-1, 1, 0), Toff.TILE.lightened(0.08), mid)
	Toff._quad(o, e[0], e[1], e[2], e[3], Vector3.DOWN, Toff.INK, mid)


## A short vermilion post with a rope round it: the line of a climb.
static func _post(o: Array, at: Vector3) -> void:
	Toff._block(o, Transform3D(Basis.IDENTITY, at - Vector3.UP * 0.2), 0.24, 1.35, 0.24, Toff.RED, 0.85)
	Toff._block(o, Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.15), 0.34, 0.14, 0.34, Toff.INK, 0.8)
	Toff._block(o, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.62), 0.36, 0.2, 0.36, Toff.PAPER.darkened(0.12))


## Red rope down a face from b to a, a knot every metre or so.
static func _rope(o: Array, a: Vector3, b: Vector3) -> void:
	Toff._bar(o, a, b, 0.14, Toff.RED)
	for k in int(a.distance_to(b) / 1.1) + 1:
		Toff._box(o, a.move_toward(b, 0.3 + 1.1 * k), Vector3(0.32, 0.2, 0.32), Toff.RED.darkened(0.2))


## A sacred straw rope from a to b, sagging, with folded paper hanging from it: what marks a place the spirits keep.
static func _shime(o: Array, a: Vector3, b: Vector3, sag: float) -> void:
	var n := 6
	var last := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		Toff._bar(o, last, p, 0.2, STRAW)
		if k < n:
			Toff._box(o, p - Vector3.UP * 0.16, Vector3(0.14, 0.34, 0.14), STRAW.darkened(0.18))
			var m := last.lerp(p, 0.5)
			var yaw := atan2(b.x - a.x, b.z - a.z) + PI * 0.5
			Toff._box(o, m - Vector3.UP * 0.5, Vector3(0.26, 0.4, 0.03), Toff.PAPER, yaw)
			Toff._box(o, m - Vector3.UP * 0.86 + Basis(Vector3.UP, yaw) * Vector3(0.1, 0, 0), Vector3(0.26, 0.4, 0.03), Toff.PAPER, yaw)
		last = p


## A dead pine: a grey trunk that leans, and bare limbs.
static func _snag(o: Array, at: Vector3, turn: float, h: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var p := [at - Vector3.UP * 0.3, at + b * Vector3(0.35, h * 0.4, 0), at + b * Vector3(0.1, h * 0.75, 0.15), at + b * Vector3(0.5, h, 0.1)]
	var limbs := [[0.45, 0.4, 1.7], [0.55, 2.7, 1.9], [0.66, 4.6, 1.5], [0.76, 1.4, 1.3], [0.86, 3.6, 1.1], [0.92, 5.7, 0.8]]
	if Kit.dressed():
		Kit.spots()._bar(o, p, 0.3, 0.06, DEAD, 7)
	else:
		for i in 3:
			Toff._bar(o, p[i], p[i + 1], 0.42 - 0.12 * i, DEAD)
	for l in limbs:
		var y: float = l[0] * h
		var root: Vector3 = p[1].lerp(p[2], clampf((l[0] - 0.4) / 0.35, 0.0, 1.0)) if l[0] < 0.75 else p[2].lerp(p[3], (l[0] - 0.75) / 0.25)
		root.y = at.y + y
		var way := b * Vector3(cos(l[1]), 0.0, sin(l[1])) * float(l[2])
		if Kit.dressed():
			Kit.spots()._bar(o, [root, root + way * 0.6 + Vector3.UP * 0.1, root + way + Vector3.UP * 0.55], 0.1, 0.03, DEAD, 5)
		else:
			Toff._bar(o, root, root + way + Vector3.UP * 0.4, 0.12, DEAD)


# ---------------------------------------------------------------- the Strid

static func _strid(ow: Node3D, chunk: Dictionary, rect: Rect2, o: Array, water: Array) -> void:
	var bed := -2.4
	var i := 40
	for row in [EAST, WEST, FLAT, HIGH, STACK] + WALLS:
		_shelf(chunk, rect, o, row, bed, i)
		i += 1
	for p in POSTS:
		if rect.has_point(Vector2(p[0], p[1])):
			_post(o, Vector3(p[0], p[2], p[1]))
			chunk.obstacles.append(Vector3(p[0], p[1], 0.12))
	if rect.has_point(Vector2(HIGH[0], HIGH[1])):
		_rope(o, Vector3(HIGH[0] - 2.12, FLAT[4] - 0.6, HIGH[1] + 1.6), Vector3(HIGH[0] - 1.98, HIGH[4], HIGH[1] + 1.6))
	if rect.has_point(Vector2(STACK[0], STACK[1])):
		_rope(o, Vector3(STACK[0], 0.4, STACK[1] - 2.72), Vector3(STACK[0], STACK[4], STACK[1] - 2.6))
	# The run-up: a pair of posts where it begins, a pair where it leaves the ground, and flags of stone set in the path between.
	var d := (RUN_JUMP - RUN_FROM).normalized()
	var side := Vector2(-d.y, d.x)
	for q in [RUN_FROM, RUN_JUMP]:
		for s in [-1.0, 1.0]:
			var p: Vector2 = q + side * s * (1.7 if q == RUN_JUMP else 2.0)
			if rect.has_point(p):
				_post(o, Vector3(p.x, maxf(Land.height(p.x, p.y), EAST[4] if p.x < 254.0 and p.y > -97.0 else -INF), p.y))
				chunk.obstacles.append(Vector3(p.x, p.y, 0.12))
	for k in 11:
		var p := RUN_FROM + d * (1.5 + 1.75 * k)
		if rect.has_point(p):
			Toff._box(o, Toff._at(p.x, p.y) - Vector3.UP * 0.16, Vector3(1.5 + 0.2 * (k % 2), 0.2, 0.9), Toff.SLATE, _yaw_of(side) + 0.06 * (k % 3 - 1), Toff.GRIT_LIT)
	if rect.has_point(Vector2(CHEST.x, CHEST.z)) and not Run.data.ow_opened.has(CHEST_ID):
		ow.terrain.add_chest(chunk, CHEST_ID, CHEST, 0.0, 400, {"ember_ore": 4, "iron_ore": 4})
	# White water: long tongues down the squeeze, and round what stands in the river.
	if rect.has_point(Vector2(246.3, -92)):
		var y := Land.WATER_Y + 0.05
		var n := 14 if Kit.dressed() else 6
		for k in n:
			var z := -97.4 + 11.0 * k / n
			var x := 246.36 + 0.7 * sin(k * 2.4)
			_foam(water, Vector3(x, y + 0.012 * (k % 3), z), 0.2 + 0.14 * absf(sin(k * 1.7)), 1.1 + 0.8 * absf(cos(k * 1.3)), 0.1 * sin(k * 3.1), WHITE_WATER if k % 2 else JADE_WATER)
		for q in [[FLAT, 0.0], [HIGH, 0.0], [[251.4, -84.0, 5.0, 0.0], 0.0]]:
			var r: Array = q[0]
			for k in 4:
				_foam(water, Vector3(r[0] - r[2] * 0.5 + r[2] * (k + 0.5) / 4.0, y, r[1] - r[3] * 0.5 - 0.35 - 0.12 * (k % 2)), 0.8, 0.34, 0.12 * (k - 1.5), WHITE_WATER)
			for s in [-1.0, 1.0]:
				_foam(water, Vector3(r[0] + s * (r[2] * 0.5 + 0.35), y, r[1] + 0.8), 0.26, r[3] * 0.5 + 1.2, -s * 0.1, WHITE_WATER)


## A flat streak of foam: a long rounded lozenge, blunt at both ends.
static func _foam(w: Array, at: Vector3, hw: float, hl: float, yaw: float, col: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	for i in 10:
		var a0 := TAU * i / 10.0
		var a1 := TAU * (i + 1) / 10.0
		Toff._tri(w, at, at + b * Vector3(cos(a0) * hw, 0, sin(a0) * hl), at + b * Vector3(cos(a1) * hw, 0, sin(a1) * hl), Vector3.UP, col, at + Vector3.DOWN)


# ---------------------------------------------------------------- Boltby Priory

static func _nave(chunk: Dictionary, rect: Rect2, o: Array) -> void:
	var g := 1.2
	for i in BAYS.size():
		# The south arcade: a pier, and the arch east of it.
		var x := NAVE_W + BAY * i
		if rect.has_point(Vector2(x, NAVE_S)):
			_pier(chunk, o, Vector3(x, g, NAVE_S), PIERS[i])
		if BAYS[i] > 0.0 and rect.has_point(Vector2(x + BAY * 0.5, NAVE_S)):
			_arch(chunk, o, Transform3D(Basis.IDENTITY, Vector3(x + BAY * 0.5, g, NAVE_S)), BAY - 1.0, 3.9, 6.7, BAYS[i], 1.0)
		# The north wall, whole but for its top, with blind arches on both faces.
		var c := Vector2(x + BAY * 0.5, NAVE_N)
		if rect.has_point(c):
			var h: float = [3.4, 5.4, 7.6, 9.2, 9.2][i]
			_ruin(chunk, o, Vector2(x, NAVE_N), Vector2(x + BAY, NAVE_N), 1.0, g, [h, h - (0.0 if i > 2 else 0.9)], 10 + i * 3)
			if i > 1:
				for s in [1.0, -1.0]:
					_blind(o, Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(c.x, g, NAVE_N + 0.5 * s)), 2.0, 1.9, 4.4, 6.0)
			for s in [-1.0, 1.0]:
				if i == 0 and s < 0.0 or not Kit.dressed():
					continue
				Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(x, g - 0.3, NAVE_N + s * 0.6)), 0.6, minf(h, 7.0) * 0.8, 0.5, OLD_LIT.darkened(0.12), 0.8)
	if rect.has_point(Vector2(NAVE_W, -124)):
		# The west front: a door between two broken shoulders.
		_ruin(chunk, o, Vector2(NAVE_W, NAVE_N), Vector2(NAVE_W, -125.7), 1.1, g, [3.4, 5.6], 30)
		_ruin(chunk, o, Vector2(NAVE_W, -122.3), Vector2(NAVE_W, NAVE_S), 1.1, g, [7.0, 7.4], 34)
		_arch(chunk, o, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(NAVE_W, g, -124)), 3.4, 2.8, 5.2, 6.2, 1.1)
		if Kit.dressed():
			_shime(o, Vector3(NAVE_W - 0.62, g + 3.5, -125.6), Vector3(NAVE_W - 0.62, g + 3.5, -122.4), 0.5)
	if rect.has_point(Vector2(NAVE_E, -124)):
		_east(chunk, o, g)
	if not Kit.dressed():
		return
	for i in 26:
		# What is left of the floor, and grass between.
		var p := Vector2(NAVE_W + 2.0 + 1.65 * (i % 13), -124.9 + 1.7 * int(i / 13.0) + 0.08 * (i % 3))
		if rect.has_point(p) and i % 5 != 3:
			Toff._box(o, Vector3(p.x, g - 0.13, p.y), Vector3(1.45, 0.17, 1.5), OLD.lerp(Toff.INDIGO, 0.08 * (i % 4)), 0.03 * (i % 5 - 2), OLD.lerp(OLD_LIT, 0.2 * (i % 4)))


## A clustered pier `h` high at `at`: a round shaft with its base and cap as far as the arch, square over it.
static func _pier(chunk: Dictionary, o: Array, at: Vector3, h: float) -> void:
	var cap := minf(3.9, h - 0.4)
	Toff._lathe(o, at - Vector3.UP * 0.2, [[0.86, 0.0], [0.86, 0.45], [0.7, 0.62], [0.56, 0.72], [0.54, cap - 0.4], [0.62, cap - 0.3], [0.8, cap], [0.8, cap + 0.2], [0.0, cap + 0.2]], 10 if Kit.dressed() else 6,
			[OLD, OLD_LIT, OLD, OLD, OLD_LIT, OLD_LIT, OLD, OLD_LIT])
	if h > cap + 0.5:
		_masonry(o, Transform3D(Basis.IDENTITY, at + Vector3.UP * cap), 1.0, h - cap, 1.0, int(at.x))
	chunk.solids.append(Solids.box(at.x, at.z, 0.0, 1.05, 1.05, -INF, at.y + h))


## The east end: one great window with nothing in it, down to a sill a body steps over.
static func _east(chunk: Dictionary, o: Array, g: float) -> void:
	_ruin(chunk, o, Vector2(NAVE_E, NAVE_N), Vector2(NAVE_E, -127), 1.1, g, [10.6], 50)
	_ruin(chunk, o, Vector2(NAVE_E, -121), Vector2(NAVE_E, NAVE_S), 1.1, g, [11.4], 53)
	var f := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(NAVE_E, g, -124))
	_arch(chunk, o, f, 6.0, 5.4, 10.0, 11.4, 1.0)
	_masonry(o, f * Transform3D(Basis.IDENTITY, Vector3(0, -0.4, 0)), 6.0, 0.7, 1.1, 57)
	chunk.solids.append(Solids.box(NAVE_E, -124, PI * 0.5, 6.0, 1.0, -INF, g + 0.3))
	# The gable over it, its point still up.
	for s in [-1.0, 1.0]:
		var z: float = s * 0.5
		Toff._tri(o, f * Vector3(-3.0, 11.4, z), f * Vector3(3.0, 11.4, z), f * Vector3(0.0, 14.0, z), f.basis.z * s, OLD, f * Vector3(0, 12, 0))
		Toff._quad(o, f * Vector3(s * 3.0, 11.4, -0.5), f * Vector3(s * 3.0, 11.4, 0.5), f * Vector3(0, 14.0, 0.5), f * Vector3(0, 14.0, -0.5), f.basis * Vector3(s, 1, 0), OLD_LIT, f * Vector3(0, 12, 0))
	for z in [-129.9, -118.1]:
		# Buttresses on its corners, in three steps.
		for k in 3:
			Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(NAVE_E + 0.3, g - 0.3 + 3.0 * k, z)), 1.3 - 0.26 * k, 3.05, 1.2 - 0.2 * k, OLD.darkened(0.06 * k), 1.0, OLD_LIT)
		chunk.solids.append(Solids.box(NAVE_E + 0.3, z, 0.0, 1.3, 1.2, -INF, g + 8.7))


static func _cloister(ow: Node3D, chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	for r in RANGES:
		if not rect.has_point(Vector2(r[0], r[1])):
			continue
		Toff._house(ow, chunk, Vector3(r[0], 0, r[1]), r[2], r[3], r[4], r[5], r[6], r[3] * 0.2, true, false, 3)
		# The cloister's walk along its front: a lean-to of tiles on posts, a lantern between each two.
		var f := Transform3D(Basis(Vector3.UP, r[2]), Vector3(r[0], Land.height(r[0], r[1]), r[1]))
		var z: float = r[5] * 0.5
		var hw: float = r[3] * 0.5 - 0.2
		var mid := f * Vector3(0, 2.4, z + 0.8)
		Toff._quad(o, f * Vector3(-hw - 0.2, 3.15, z), f * Vector3(hw + 0.2, 3.15, z), f * Vector3(hw + 0.3, 2.5, z + 1.9), f * Vector3(-hw - 0.3, 2.5, z + 1.9), Vector3.UP, Toff.TILE, mid)
		Toff._quad(o, f * Vector3(-hw - 0.2, 3.03, z), f * Vector3(hw + 0.2, 3.03, z), f * Vector3(hw + 0.3, 2.38, z + 1.9), f * Vector3(-hw - 0.3, 2.38, z + 1.9), Vector3.DOWN, Toff.INK, mid + Vector3.UP)
		Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(0, 2.36, z + 1.9)), hw * 2.0 + 0.7, 0.18, 0.14, Color("#5A6896"))
		var n := int(r[3] / 2.8)
		for i in n + 1:
			var x := lerpf(-hw, hw, float(i) / n)
			Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(x, -0.2, z + 1.6)), 0.2, 2.75, 0.2, Toff.RED if i in [0, n] else Toff.INDIGO)
			var q := f * Vector3(x, 0, z + 1.6)
			chunk.obstacles.append(Vector3(q.x, q.z, 0.12))
			if Kit.dressed():
				Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(x, -0.1, z + 1.6)), 0.4, 0.26, 0.4, OLD_LIT)
				Toff._bar(o, f * Vector3(x, 3.0, z), f * Vector3(x, 2.4, z + 1.8), 0.13, Toff.INDIGO)
				if i < n:
					Toff._bar(o, f * Vector3(x + hw / n, 2.42, z + 1.62), f * Vector3(x + hw / n, 2.2, z + 1.62), 0.03, Toff.INK)
					Toff._lathe(lamps, f * Vector3(x + hw / n, 1.78, z + 1.62), [[0.1, 0.0], [0.19, 0.1], [0.19, 0.32], [0.1, 0.42]], 8, [LAMP])
	if rect.has_point(GATE):
		_gatehouse(chunk, o, lamps)
	if rect.has_point(TORII):
		_torii(chunk, o)
	if rect.has_point(BELL):
		_bell(chunk, o)
	for k in GRAVES.size():
		var s: Array = GRAVES[k]
		if rect.has_point(Vector2(s[0], s[1])):
			# The monks' row: little stone guardians in red bibs, and five-ring towers between them (23 Dec 2026: these were
			# headstones, which is the old ash-and-grave look).
			var at := Toff._at(s[0], s[1]) - Vector3.UP * 0.12
			var u: float = float(s[2]) * 0.92
			var segs := 9 if Kit.dressed() else 5
			if k % 3 == 2:
				Toff._box(o, at - Vector3.UP * 0.1, Vector3(0.84 * u, 0.3, 0.84 * u), Toff.SLATE, 0.5 * k, OLD_LIT)
				Toff._lathe(o, at + Vector3.UP * 0.2, [[0.3 * u, 0.0], [0.33 * u, 0.3 * u], [0.2 * u, 0.36 * u], [0.3 * u, 0.56 * u], [0.3 * u, 0.66 * u], [0.18 * u, 0.82 * u], [0.46 * u, 0.86 * u], [0.12 * u, 1.14 * u], [0.16 * u, 1.24 * u], [0.0, 1.42 * u]], segs,
					[OLD, OLD.darkened(0.15), OLD_LIT, OLD_LIT, OLD, OLD.darkened(0.2), OLD_LIT, OLD, OLD_LIT])
			else:
				Toff._lathe(o, at, [[0.36 * u, 0.0], [0.38 * u, 0.12 * u], [0.3 * u, 0.16 * u], [0.25 * u, 0.5 * u], [0.24 * u, 0.74 * u], [0.13 * u, 0.86 * u], [0.2 * u, 0.9 * u], [0.24 * u, 1.04 * u], [0.2 * u, 1.2 * u], [0.0, 1.28 * u]], segs,
					[Toff.SLATE, Toff.SLATE, OLD, OLD, Toff.RED, OLD_LIT, OLD_LIT, OLD_LIT, OLD_LIT], 0.86)
				if Kit.dressed():
					# The bib's fall down the front, and closed eyes.
					var yaw: float = 0.09 * sin(s[0])
					var b := Basis(Vector3.UP, yaw)
					Toff._block(o, Transform3D(b * Basis(Vector3.RIGHT, 0.12), at + b * Vector3(0, 0.5 * u, 0.2 * u)), 0.3 * u, 0.3 * u, 0.04, Toff.RED)
					for e in [-1.0, 1.0]:
						Toff._box(o, at + b * Vector3(0.075 * u * e, 1.03 * u, 0.2 * u), Vector3(0.07 * u, 0.018, 0.03), Toff.INK, yaw)
			chunk.obstacles.append(Vector3(s[0], s[1], 0.4))
	for s in TOROS:
		if rect.has_point(Vector2(s[0], s[1])):
			if Kit.dressed():
				Toff._add(o, Kit.dress().prop("toro"), Transform3D(Basis(Vector3.UP, deg_to_rad(s[2])), Toff._at(s[0], s[1])))
			else:
				Toff._lathe(o, Toff._at(s[0], s[1]) - Vector3.UP * 0.1, [[0.34, 0.0], [0.16, 0.2], [0.14, 0.95], [0.32, 1.05], [0.26, 1.4], [0.5, 1.45], [0.0, 1.9]], 6, [Toff.SLATE, Toff.SLATE, Toff.SLATE, LAMP, Toff.SLATE, OLD_LIT])
			chunk.obstacles.append(Vector3(s[0], s[1], 0.3))


## The gatehouse: two stone lodges with a timber storey across them, the road going under.
static func _gatehouse(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var g := Land.height(GATE.x, GATE.y)
	var f := Transform3D(Basis(Vector3.UP, GATE_YAW), Vector3(GATE.x, g, GATE.y))
	for s in [-1.0, 1.0]:
		var q := f * Vector3(3.5 * s, 0, 0)
		_masonry(o, f * Transform3D(Basis.IDENTITY, Vector3(3.5 * s, -0.6, 0)), 2.6, 4.2, 3.6, 70 + int(s))
		chunk.solids.append(Solids.box(q.x, q.z, GATE_YAW, 2.6, 3.6, -INF, g + 5.8))
		for e in [-1.0, 1.0]:
			Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(2.0 * s, -0.2, 1.85 * e)), 0.34, 3.8, 0.34, Toff.RED)
			if Kit.dressed():
				Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(2.0 * s, -0.2, 1.85 * e)), 0.5, 0.6, 0.5, Toff.INK)
				Toff._lathe(lamps, f * Vector3(3.5 * s, 2.0, 2.02 * e), [[0.12, 0.0], [0.24, 0.12], [0.24, 0.4], [0.12, 0.54]], 8, [LAMP])
				Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(3.5 * s, 2.54, 1.95 * e)), 0.3, 0.1, 0.44, Toff.INK)
	Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(0, 3.5, 0)), 10.0, 0.3, 4.1, Toff.INDIGO)
	Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(0, 3.8, 0)), 9.4, 1.9, 3.5, Toff.PAPER.darkened(0.1))
	for e in [-1.0, 1.0]:
		for i in 7:
			Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(-4.6 + 9.2 * i / 6.0, 3.8, 1.77 * e)), 0.18, 1.9, 0.1, Toff.INDIGO)
		for i in 3:
			Toff._block(lamps, f * Transform3D(Basis.IDENTITY, Vector3(-3.07 + 3.07 * i, 4.3, 1.76 * e)), 1.0, 0.85, 0.08, Color.WHITE)
			for k in 3:
				Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(-3.07 + 3.07 * i + 0.33 * (k - 1), 4.3, 1.81 * e)), 0.05, 0.85, 0.05, Toff.INDIGO)
		Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(0, 5.45, 1.78 * e)), 9.5, 0.25, 0.12, Toff.INDIGO)
		# The priory's sign over the way in.
		Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(0, 2.75, 2.0 * e)), 1.5, 0.72, 0.1, Toff.PAPER)
		for k in 3:
			Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(-0.45 + 0.45 * k, 2.88, 2.0 * e)), 0.12, 0.46, 0.14, Toff.INK if k != 1 else Toff.RED)
	_tiles(o, f * Vector3(0, 5.65, 0), 11.4, 5.6, 2.3, 6.2, GATE_YAW)
	var m := f.origin
	chunk.solids.append(Solids.box(m.x, m.z, GATE_YAW, 4.4, 3.6, g + 3.5, g + 5.8, 1.8))


static func _torii(chunk: Dictionary, o: Array) -> void:
	var at := Toff._at(TORII.x, TORII.y)
	var yaw := atan2(8.0, 14.0)
	if not Kit.dressed():
		Toff._gate(chunk, o, TORII, yaw, 4.4)
		return
	Toff._add(o, _drawn("gate_torii"), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.35), at))
	for s in [-1.0, 1.0]:
		chunk.obstacles.append(Vector3(at.x + cos(yaw) * 1.7 * 1.35 * s, at.z - sin(yaw) * 1.7 * 1.35 * s, 0.4))


## The bell in its frame, and the beam that strikes it.
static func _bell(chunk: Dictionary, o: Array) -> void:
	var at := Toff._at(BELL.x, BELL.y)
	Toff._box(o, at - Vector3.UP * 0.4, Vector3(3.8, 0.62, 3.4), Toff.SLATE, 0.0, OLD_LIT)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			Toff._bar(o, at + Vector3(1.5 * x, 0.1, 1.25 * z), at + Vector3(1.25 * x, 3.3, 1.05 * z), 0.24, Toff.RED)
			chunk.obstacles.append(Vector3(at.x + 1.5 * x, at.z + 1.25 * z, 0.2))
	for z in [-1.05, 0.0, 1.05]:
		Toff._box(o, at + Vector3(0, 3.15, z), Vector3(3.2, 0.22, 0.2), Toff.INDIGO)
	for x in [-1.25, 1.25]:
		Toff._box(o, at + Vector3(x, 3.0, 0), Vector3(0.2, 0.2, 2.6), Toff.INDIGO)
	_tiles(o, at + Vector3.UP * 3.35, 4.6, 4.2, 1.5, 1.4, 0.0)
	Toff._lathe(o, at + Vector3.UP * 1.15, [[0.74, 0.0], [0.78, 0.12], [0.68, 0.3], [0.62, 1.1], [0.5, 1.45], [0.22, 1.66], [0.12, 1.7], [0.1, 2.0]], 14 if Kit.dressed() else 7, [BRONZE.lightened(0.2), BRONZE, BRONZE, BRONZE.darkened(0.1), BRONZE, BRONZE, Toff.INK])
	Toff._bar(o, at + Vector3(0.95, 1.75, 0), at + Vector3(2.5, 1.75, 0), 0.2, Color("#6B5648"))
	for x in [1.15, 2.2]:
		Toff._bar(o, at + Vector3(x, 1.8, 0), at + Vector3(x, 3.2, 0), 0.04, Toff.PAPER.darkened(0.2))
	chunk.solids.append(Solids.box(at.x, at.z, 0.0, 3.6, 3.2, -INF, at.y + 0.22))
	chunk.obstacles.append(Vector3(at.x, at.z, 0.7))


# ---------------------------------------------------------------- Barden Tower

static func _tower(chunk: Dictionary, o: Array) -> void:
	var g := Land.height(TOWER.x, TOWER.y)
	var h := TOWER_HALF - 0.5
	var c := TOWER
	_ruin(chunk, o, c + Vector2(-h - 0.5, -h), c + Vector2(h + 0.5, -h), 1.0, g, [13.4, 14.4, 14.0], 80)
	_ruin(chunk, o, c + Vector2(-h, -h + 0.5), c + Vector2(-h, h + 0.5), 1.0, g, [12.2, 11.0, 11.8], 84)
	_ruin(chunk, o, c + Vector2(h, -h + 0.5), c + Vector2(h, h + 0.5), 1.0, g, [14.0, 13.0, 9.4], 88)
	# The south wall is down but for its corners.
	_ruin(chunk, o, c + Vector2(-h + 0.5, h), c + Vector2(-h + 1.9, h), 1.0, g, [10.8], 92)
	_ruin(chunk, o, c + Vector2(h - 1.7, h), c + Vector2(h - 0.5, h), 1.0, g, [4.4], 94)
	for s in [-1.0, 1.0]:
		for e in [-1.0, 1.0]:
			# Corner stones, long and short.
			if Kit.dressed():
				var tall: float = {-1.0: {-1.0: 13.0, 1.0: 10.4}, 1.0: {-1.0: 13.6, 1.0: 4.2}}[s][e]
				for k in int(tall / 0.8):
					var long := k % 2 == 0
					Toff._box(o, Vector3(c.x + s * (TOWER_HALF - (0.42 if long else 0.24)), g + 0.8 * k + 0.02, c.y + e * (TOWER_HALF - (0.24 if long else 0.42))), Vector3(0.98 if long else 0.62, 0.7, 0.62 if long else 0.98), OLD.lerp(OLD_LIT, 0.35 + 0.15 * (k % 3)))
	# Lights in the three walls: narrow, pointed.
	for w in [[Vector2(0, -1), 1.5, 7.4], [Vector2(-1, 0), 1.0, 6.6], [Vector2(1, 0), 1.0, 7.4], [Vector2(-1, 0), -1.6, 1.8], [Vector2(1, 0), 1.2, 1.8], [Vector2(0, -1), -1.8, 1.8]]:
		var out: Vector2 = w[0]
		var p: Vector2 = c + out * (TOWER_HALF + 0.02) + Vector2(-out.y, out.x) * float(w[1])
		_blind(o, Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3(p.x, g, p.y)), 0.9, w[2], float(w[2]) + 1.5, float(w[2]) + 2.2)
	# The floors: boards on beams, broken off short; the lookout's are sound.
	for i in FLOORS.size():
		var l: Array = FLOORS[i]
		var at := Vector3(c.x + l[0], g + l[4], c.y + l[1])
		var n := maxi(2, int(l[2] / 0.5)) if Kit.dressed() else 1
		for k in n:
			var bw: float = l[2] / n
			var short: float = 0.22 * absf(sin(k * 2.7 + i)) if n > 1 else 0.0
			var toward: float = -signf(l[1])
			Toff._box(o, at + Vector3(-l[2] * 0.5 + bw * (k + 0.5), -0.2, -toward * short * 0.5), Vector3(bw - 0.03, 0.2, l[3] - short), Color("#6B5648").darkened(0.08 * (k % 3)), 0.0, Color("#8A705E").darkened(0.07 * (k % 3)))
		for s in [-0.3, 0.3]:
			Toff._box(o, at + Vector3(0, -0.45, l[3] * s), Vector3(l[2] - 0.1, 0.26, 0.24), Toff.INDIGO)
		chunk.solids.append(Solids.box(at.x, at.z, 0.0, l[2] - 0.2, l[3] - 0.2, at.y - 0.45, at.y))
	# The rope that shows the way: up to each floor's edge.
	for r in [[Vector2(-0.45, -0.3), 0.0, 3.0], [Vector2(0.95, 0.6), 3.4, 6.0], [Vector2(-0.6, 1.2), 7.0, 10.0], [Vector2(-1.45, -1.0), 10.6, 13.2]]:
		var p: Vector2 = c + r[0]
		_rope(o, Vector3(p.x, g + r[1], p.y), Vector3(p.x, g + r[2], p.y))
	# What fell: a tumble on either side of the way in.
	for s in [[-5.6, 6.6, 1.3], [5.8, 5.6, 1.6], [6.6, 7.6, 1.0], [-6.4, 4.0, 1.0]]:
		var p := c + Vector2(s[0], s[1])
		var r: float = s[2]
		Toff._rock(o, Toff._at(p.x, p.y) - Vector3.UP * 0.2, Vector3(r * 1.4, r * 0.9, r * 1.2), s[0], OLD, int(p.x))
		chunk.solids.append(Solids.boulder(p.x, p.y, r * 0.6, Land.height(p.x, p.y), r * 0.65))


# ---------------------------------------------------------------- the Valley of Desolation

static func _falls(chunk: Dictionary, rect: Rect2, o: Array, water: Array) -> void:
	for i in CRAG.size():
		var l: Array = CRAG[i]
		_shelf(chunk, rect, o, [l[0], l[1], l[2], l[3], FALLS_Y + l[4]], FALLS_Y - 1.6, 60 + i)
	if not rect.has_point(POOL):
		return
	var face: float = CRAG[0][1] + CRAG[0][3] * 0.5  # the front of the step
	var top: float = FALLS_Y + CRAG[0][4]
	if Kit.dressed():
		_shime(o, Vector3(POOL.x - 4.6, top - 1.3, face + 0.25), Vector3(POOL.x + 4.6, top - 1.3, face + 0.25), 0.9)
		# Gritstone heaped at the step's feet and on its corners, so that it is a crag and not a wall.
		for q: Array in [[-6.2, 1.2, 0.0, 2.6, 20, 1], [6.4, 1.0, 0.0, 2.4, 200, 2], [-10.6, 3.2, 0.0, 2.2, 110, 3], [10.8, 3.6, 0.0, 2.3, 300, 1], [-14.4, 9.4, 0.0, 1.9, 60, 2], [15.6, 11.0, 0.0, 2.0, 250, 3],
				[-5.6, -1.2, 10.2, 1.7, 40, 3], [5.8, -1.6, 10.2, 1.6, 160, 1], [-12.2, 1.6, 7.4, 1.5, 280, 2], [12.0, 2.2, 8.4, 1.5, 100, 3], [-16.2, 6.0, 4.8, 1.3, 30, 1], [16.4, 8.0, 5.4, 1.4, 220, 2]]:
			Toff._add(o, _drawn("rock_grit_%d" % q[5]), Transform3D(Basis(Vector3.UP, deg_to_rad(q[4])).scaled(Vector3.ONE * float(q[3])), Vector3(POOL.x + q[0], FALLS_Y + float(q[2]) - 0.3, face + q[1])))
		Toff._add(o, _drawn("pine_wind"), Transform3D(Basis(Vector3.UP, 2.4).scaled(Vector3.ONE * 0.9), Vector3(POOL.x - 9.6, FALLS_Y + 7.5, face - 3.0)))
		Toff._add(o, _drawn("pine_low"), Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 1.1), Vector3(POOL.x + 9.8, FALLS_Y + 8.5, face - 3.4)))
	var y := FALLS_Y + 0.26
	# The lip the water has worn, and the sheet: over it, out, and down, in strands of white and jade.
	var strands := 15 if Kit.dressed() else 4
	var steps := 9 if Kit.dressed() else 4
	var hw := 2.1
	for i in strands:
		for k in steps:
			var pts: Array = []
			for e in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var u := float(e[0]) / strands * 2.0 - 1.0
				var t := float(e[1]) / steps
				var spread := hw * (0.82 + 0.3 * t)
				var bulge := 0.14 * sin(e[0] * 2.2)
				pts.append(Vector3(POOL.x + u * spread, lerpf(top + 0.12, y, t * t * 0.55 + t * 0.45), face - 0.7 + 2.1 * sqrt(t) + bulge * t + 0.35 * t * (1.0 - u * u)))
			var col := WHITE_WATER.lerp(JADE_WATER, [0.0, 0.5, 0.15, 0.85, 0.3][(i * 3) % 5])
			Toff._quad(water, pts[0], pts[1], pts[2], pts[3], Vector3(0, 0.2, 1), col, Vector3(POOL.x, 6, face - 3.0))
	Toff._quad(water, Vector3(POOL.x - hw * 0.82, top + 0.12, face - 0.7), Vector3(POOL.x + hw * 0.82, top + 0.12, face - 0.7), Vector3(POOL.x + 1.3, top + 0.06, face - 5.4), Vector3(POOL.x - 1.3, top + 0.06, face - 5.4), Vector3.UP, JADE_WATER, Vector3(POOL.x, 0, face))
	# The pool, a hand deep over the ground, with a rim of stones; white where the water comes down.
	var n := 20
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		Toff._tri(water, Vector3(POOL.x, y, POOL.y), Vector3(POOL.x + cos(a0) * POOL_R.x, y, POOL.y + sin(a0) * POOL_R.y), Vector3(POOL.x + cos(a1) * POOL_R.x, y, POOL.y + sin(a1) * POOL_R.y), Vector3.UP, JADE_WATER.darkened(0.3), Vector3(POOL.x, 0, POOL.y))
		var p := Vector2(POOL.x + cos(a0) * (POOL_R.x + 0.15), POOL.y + sin(a0) * (POOL_R.y + 0.15))
		var s := 0.95 + 0.45 * absf(sin(i * 2.3))
		Toff._rock(o, Vector3(p.x, FALLS_Y - 0.25, p.y), Vector3(s * 1.25, 0.62 + 0.3 * absf(sin(i * 1.7)), s), a0, Toff.GRIT, 80 + i)
	for q in [[0.0, 1.15, 2.3, 0.55], [-1.3, 1.75, 0.9, 0.3], [1.2, 1.9, 1.0, 0.28], [0.1, 2.6, 0.8, 0.2]]:
		_foam(water, Vector3(POOL.x + q[0], y + 0.04, face + q[1]), q[2], q[3], 0.0, WHITE_WATER)

extends RefCounted

## Saltcote's buildings (docs/SALTCOTE.md): the mill, its yard of workshops, the grid of workers' rows, the weir. The
## land itself (level ground, road, places) is land.gd's. Loaded by overworld_terrain.gd (STEP_SALT) when a chunk near
## the town is first built: never preload it.
## Made as overworld_toff.gd and overworld_strid.gd make theirs, with their shapes: one mesh a chunk with its colours in
## the vertices, one for water, one for lit panes and lanterns. Both tiers get the same solids; the desktop tier
## (Kit.dressed) adds stone courses, curved roofs, the drawn props, the turning wheel and the smoke.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/overworld_toff.gd")
const Strid := preload("res://scripts/overworld_strid.gd")

const PALE := Color("#A9A8AE")  # the mill's stone
const PALE_LIT := Color("#CFCBC6")
const LAMP := Color("#FFB347")
const OAK := Color("#6B5648")
const OAK_LIT := Color("#8A705E")
const G := 1.1  # the town's level ground

## ---- The mill: west, east, north, south. The road goes into it by a passage between IN_W and IN_E, open to the river at
## the other end, where a quay stands; the `mill` place is in the passage's middle.
const W := 392.0
const E := 424.0
const N := -6.6
const S := 4.0
const IN_W := 403.5
const IN_E := 408.5
const IN_TOP := 4.4  # over the ground, as the rest
const EAVE := 9.6
const BAYS := 15
const QUAY := [406.0, 4.2, 4.98, 5.4, 1.12]  # x, z, width, depth, top (world height)
const CHIMNEY := Vector2(429.2, -1.4)
const CHIMNEY_H := 22.0

## ---- The Wharr: the weir's middle and its line across the river; the wheel on the mill's south-west corner.
const WEIR := Vector2(386.2, 12.3)
const WEIR_DIR := Vector2(0.164, 0.986)
const WEIR_L := 16.4
const WEIR_TOP := 0.05
const WHEEL := Vector3(390.6, 1.7, 8.7)
const WHEEL_R := 3.4
const HOUSE := [393.75, 7.8, 3.5, 7.8, 4.4]  # the wheelhouse: x, z, width, depth, top over the ground

## ---- The rows: each is two halves of HOUSES identical houses either side of the lane that carries the road's line on north.
## [front (z), first house of the west half that is built].
const ROWS := [[-35.0, 0], [-42.4, 0], [-49.8, 2]]
const ROW_D := 4.2
const HOUSES := 4
const HOUSE_W := 4.4
const LANE := 4.0
const ROW_H := 4.2
const ROW_RISE := 2.0

## The Tally Shop and the Bobbin workshop: [x, z, width, depth], doors to the street.
const SHOPS := [[399.0, -30.7, 5.6, 4.2], [420.4, -30.7, 5.6, 4.2]]
const FORGE := Vector2(393.6, -12.0)
## Dye vats: [x, z, colour], a body's width and more between any two.
const VATS := [[421.4, -15.0, Toff.INDIGO], [423.4, -10.8, Toff.RED], [427.4, -13.4, Toff.PINE]]
## Washing lines, from post to post.
const LINES := [[Vector2(416.6, -18.8), Vector2(423.0, -18.8)], [Vector2(423.0, -18.8), Vector2(429.4, -18.8)], [Vector2(431.0, -16.6), Vector2(431.0, -10.6)]]
## What lies about the yard on the ground and stops a body: [kind, x, z, turn in degrees].
const CARTS := [[399.6, -16.8, 78], [388.4, -17.0, 96]]
const BALES := [[413.7, -7.35, 3.2, 1.5, 2], [389.0, -7.4, 1.6, 2.4, 1]]  # x, z, width, depth, courses
const LAMPS := [382.0, 388.0, 394.0, 400.0, 412.0, 418.0, 424.0, 430.0]
const PROPS := [["barrel", 396.3, -14.9, 0], ["crate", 391.4, -9.3, 12], ["sack", 412.6, -8.6, 20], ["sack", 401.6, -7.1, 60], ["barrel", 402.3, -7.1, 0], ["crate", 409.9, -7.2, 8],
	["sign_red", 397.4, -28.6, 0, 3.0], ["sign_bone", 418.6, -28.6, 0, 3.0], ["bench", 424.4, -28.0, 0], ["crate", 402.4, -29.2, 5], ["barrel", 402.5, -30.4, 0], ["barrel", 417.0, -29.4, 0], ["crate", 423.9, -29.6, 20],
	["trough", 384.8, -18.8, 4], ["bench", 409.6, -19.4, 180], ["barrel", 419.4, -8.0, 0], ["sack", 425.4, -9.0, 50], ["barrel", 425.6, -15.8, 0],
	# The workers' own business, out of the mill's sight behind the last row: a still under a sheet, and what it makes.
	["barrel", 388.2, -52.0, 0], ["barrel", 389.0, -52.3, 40], ["barrel", 388.5, -51.2, 90], ["sack", 390.0, -52.2, 10], ["crate", 391.0, -51.8, 30], ["bench", 389.6, -50.0, 0]]


## Whether the land's scatter (trees, rocks, foes, nodes) may put something at p: false where this file builds.
static func open(p: Vector2) -> bool:
	if p.distance_squared_to(Land.SALT) < 33.0 * 33.0 or Rect2(381, -20, 54, 29).has_point(p):
		return false
	return p.distance_squared_to(WEIR) > 110.0


## A chunk's share: whatever has its middle in `rect`.
static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var o := Toff._new()
	var water := Toff._new()
	var lamps := Toff._new()
	if rect.has_point(Vector2((W + E) * 0.5, (N + S) * 0.5)):
		_mill(chunk, o, lamps)
	if rect.has_point(CHIMNEY):
		_chimney(chunk, o, lamps)
	if rect.has_point(Vector2(WHEEL.x, WHEEL.z)):
		_wheel(chunk, o, lamps)
	if rect.has_point(WEIR):
		_weir(chunk, o, water)
	_yard(chunk, rect, o, lamps)
	_rows(ow, chunk, rect, o, lamps)
	_street(ow, chunk, rect, o, lamps)
	if Kit.dressed():
		for p in PROPS:
			if rect.has_point(Vector2(p[1], p[2])):
				_prop(o, p[0], p[1], p[2], p[3], p[4] if p.size() > 4 else 0.0)
	Toff._commit(chunk, o, Kit.baked_mat(), true)
	Toff._commit(chunk, water, Kit.mat("strid_water", Color.WHITE, 0.3, 0.12, true), false)
	Toff._commit(chunk, lamps, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0), false)


# ---------------------------------------------------------------- shapes

static func _prop(o: Array, key: String, x: float, z: float, turn: float, up := 0.0) -> void:
	Toff._add(o, Kit.dress().prop(key), Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Toff._at(x, z) + Vector3.UP * up))


## A frame on a wall's face: x along it, y up, z out of it. `side`: 0 south, 1 east, 2 north, 3 west.
static func _on(side: int, x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(x, y, z))


static func _at(f: Transform3D, x: float, y: float, z: float) -> Transform3D:
	return f * Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## Four walls of pale stone from y0 to y1 (world heights), on the desktop tier in long courses with a dark joint here and there.
static func _walls(o: Array, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, seed_: int, sides := [0, 1, 2, 3]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + seed_
	var c := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var fine: bool = Kit.dressed()
	for side: int in sides:
		var w := x1 - x0 if side % 2 == 0 else z1 - z0
		var out := (z1 - z0 if side % 2 == 0 else x1 - x0) * 0.5
		var f := _at(_on(side, c.x, y0, c.z), 0, 0, out)
		var rows := maxi(1, int(round((y1 - y0) / 0.95))) if fine else 1
		var cols := maxi(1, int(round(w / 2.4))) if fine else 1
		var rh := (y1 - y0) / rows
		for r in rows:
			var a := -w * 0.5
			for i in cols + 1:
				var b := clampf(-w * 0.5 + w * (i + (0.5 if r % 2 == 0 and fine else 1.0)) / cols, -w * 0.5, w * 0.5)
				if b - a < 0.02:
					continue
				var col := PALE.lerp(Toff.SLATE, rng.randf_range(0.0, 0.3)).lerp(PALE_LIT, rng.randf_range(0.0, 0.35)) if fine else PALE
				Toff._quad(o, f * Vector3(a, r * rh, 0), f * Vector3(b, r * rh, 0), f * Vector3(b, (r + 1) * rh, 0), f * Vector3(a, (r + 1) * rh, 0), f.basis.z, col, c)
				if fine and r > 0 and rng.randf() < 0.22:
					Toff._quad(o, f * Vector3(a, r * rh, 0.012), f * Vector3(b, r * rh, 0.012), f * Vector3(b, r * rh + 0.06, 0.012), f * Vector3(a, r * rh + 0.06, 0.012), f.basis.z, Toff.SLATE.darkened(0.35), c)
				a = b


## A window on a wall's face, its sill at the frame's foot.
static func _window(o: Array, lamps: Array, f: Transform3D, w: float, h: float, lit: bool) -> void:
	var mid := f * Vector3(0, h * 0.5, -1)
	if not Kit.dressed():
		Toff._quad(lamps if lit else o, f * Vector3(-w * 0.5, 0, 0.04), f * Vector3(w * 0.5, 0, 0.04), f * Vector3(w * 0.5, h, 0.04), f * Vector3(-w * 0.5, h, 0.04), f.basis.z, Toff.INDIGO, mid)
		return
	Toff._block(o, _at(f, 0, -0.08, 0.02), w + 0.26, h + 0.2, 0.12, Toff.INK)
	Toff._quad(lamps if lit else o, f * Vector3(-w * 0.5, 0, 0.095), f * Vector3(w * 0.5, 0, 0.095), f * Vector3(w * 0.5, h, 0.095), f * Vector3(-w * 0.5, h, 0.095), f.basis.z, Toff.INDIGO, mid)
	Toff._block(o, _at(f, 0, 0, 0.1), 0.07, h, 0.05, Toff.INK)
	for k in 2:
		Toff._block(o, _at(f, 0, h * (k + 1) / 3.0 - 0.03, 0.1), w, 0.06, 0.05, Toff.INK)
	Toff._block(o, _at(f, 0, -0.24, 0.1), w + 0.44, 0.17, 0.34, PALE_LIT)
	Toff._block(o, _at(f, 0, h + 0.12, 0.05), w + 0.4, 0.26, 0.2, PALE_LIT)


static func _tiles(o: Array, x: float, y: float, z: float, w: float, d: float, h: float, ridge: float, yaw := 0.0) -> void:
	Strid._tiles(o, Vector3(x, y, z), w, d, h, ridge, yaw)


## Raised lines of tiles down the two long sides of a roof as _tiles makes it (ridge along x), one every `step`.
static func _ribs(o: Array, x: float, y: float, z: float, w: float, d: float, h: float, ridge: float, step: float) -> void:
	var n := int(w * 0.5 / step)
	for i in range(-n, n + 1):
		var px := i * step
		# Where the hip cuts this line off.
		var end := clampf((w * 0.5 - absf(px)) / (w * 0.5 - ridge * 0.5), 0.0, 1.0)
		for s in [-1.0, 1.0]:
			var last := Vector3.ZERO
			for k in 4:
				var t := end * k / 3.0
				var u := px / lerpf(w * 0.5, ridge * 0.5, t)
				var p := Vector3(x + px, y + 0.03 + h * (0.34 * t + 0.66 * t * t) + 0.16 * h * pow(absf(u), 3.0) * (1.0 - t) * (1.0 - t), z + s * d * 0.5 * (1.0 - t))
				if k > 0 and last.distance_to(p) > 0.05:
					Toff._bar(o, last, p, 0.11, Color("#4A5680"))
				last = p


static func _lantern(o: Array, lamps: Array, at: Vector3, r := 0.2) -> void:
	Toff._lathe(lamps, at, [[r * 0.5, 0.0], [r, r * 0.5], [r, r * 1.7], [r * 0.5, r * 2.2]], 8 if Kit.dressed() else 5, [LAMP])
	for y in [-0.05, r * 2.2]:
		Toff._box(o, at + Vector3.UP * y, Vector3(r * 1.1, 0.06, r * 1.1), Toff.INK)


# ---------------------------------------------------------------- the mill

static func _mill(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var x := (W + E) * 0.5
	var z := (N + S) * 0.5
	var d := S - N
	var top := G + EAVE
	_walls(o, W, IN_W, N, S, -1.7, top, 1)
	_walls(o, IN_E, E, N, S, -1.7, top, 2)
	_walls(o, IN_W, IN_E, N, S, G + IN_TOP, top, 3, [0, 2])
	Toff._quad(o, Vector3(IN_W, G + IN_TOP, N), Vector3(IN_E, G + IN_TOP, N), Vector3(IN_E, G + IN_TOP, S), Vector3(IN_W, G + IN_TOP, S), Vector3.DOWN, OAK.darkened(0.35), Vector3(406, 99, z))
	for e in [[W, IN_W], [IN_E, E]]:
		chunk.solids.append(Solids.box((e[0] + e[1]) * 0.5, z, 0.0, e[1] - e[0], d, -INF, top, 2.2))
	chunk.solids.append(Solids.box(406.0, z, 0.0, IN_E - IN_W, d, G + IN_TOP, top, 2.2))
	# Three storeys of windows, the same all along; about one in five is dark.
	var bay := (E - W) / BAYS
	for i in BAYS:
		var wx := W + bay * (i + 0.5)
		for k in 3:
			if k < 2 and wx > IN_W - 1.2 and wx < IN_E + 1.2:
				continue
			for side in [0, 2]:
				if side == 0 and wx < 395.8 and k < 2:
					continue  # behind the wheelhouse
				_window(o, lamps, _on(side, wx, G + [1.4, 4.0, 7.35][k], S if side == 0 else N), 1.05, [1.6, 1.6, 1.45][k], (i * 7 + k * 5 + side) % 5 != 2)
	for i in 4:
		var wz := N + d * (i + 0.5) / 4.0
		for k in 3:
			for side in [1, 3]:
				_window(o, lamps, _on(side, E if side == 1 else W, G + [1.4, 4.0, 7.35][k], wz), 1.05, [1.6, 1.6, 1.45][k], (i * 3 + k * 5 + side) % 5 != 2)
	if fine:
		# Flat piers between the bays, a plinth and a string course.
		for i in BAYS + 1:
			var px := clampf(W + bay * i, W + 0.2, E - 0.2)
			for s in [N, S]:
				if px > IN_W - 0.5 and px < IN_E + 0.5:
					continue
				Toff._box(o, Vector3(px, G - 0.3, s), Vector3(0.42, EAVE + 0.2, 0.36), PALE.lerp(PALE_LIT, 0.5))
				Toff._box(o, Vector3(px, G - 0.3, s), Vector3(0.62, 0.9, 0.56), Toff.SLATE, 0.0, PALE_LIT)
		for e in [[W, IN_W], [IN_E, E]]:
			for s in [N, S]:
				Toff._box(o, Vector3((e[0] + e[1]) * 0.5, G + 3.42, s), Vector3(e[1] - e[0], 0.2, 0.26), PALE_LIT)
	# A skirt of tiles under the top storey, the great roof, a loft along it, and the gate's own tower over all.
	_tiles(o, x, G + 6.15, z, 34.6, d + 2.4, 3.2, 26.0)
	_tiles(o, x, top, z, 35.2, d + 3.0, 3.4, 25.0)
	_walls(o, W + 3.4, E - 3.4, z - 2.5, z + 2.5, top + 0.8, top + 3.3, 4)
	for i in 11:
		for side in [0, 2]:
			var wx := W + 4.6 + 2.28 * i
			if absf(wx - 406.0) > 4.4:
				_window(o, lamps, _on(side, wx, top + 2.05, z + (2.5 if side == 0 else -2.5)), 1.2, 0.8, (i + side) % 4 != 1)
	_tiles(o, x, top + 3.3, z, 27.6, 7.4, 2.0, 21.0)
	_walls(o, 402.4, 409.6, z - 3.6, z + 3.6, top + 0.6, top + 5.4, 5)
	for side in 4:
		for i in 3:
			_window(o, lamps, _at(_on(side, 406.0, top + 3.4, z), 2.1 * (i - 1), 0, 3.6), 1.15, 1.35, true)
	_tiles(o, 406.0, top + 5.4, z, 9.8, 9.4, 2.9, 2.6)
	if fine:
		_ribs(o, x, G + 6.15, z, 34.6, d + 2.4, 3.2, 26.0, 1.4)
		_ribs(o, x, top, z, 35.2, d + 3.0, 3.4, 25.0, 1.1)
		_ribs(o, x, top + 3.3, z, 27.6, 7.4, 2.0, 21.0, 1.1)
		_ribs(o, 406.0, top + 5.4, z, 9.8, 9.4, 2.9, 2.6, 1.0)
	# The way in and the way out to the river: vermilion posts, a black lintel, the mill's sign.
	for side in [0, 2]:
		var f := _on(side, 406.0, G, S if side == 0 else N)
		for s in [-1.0, 1.0]:
			Toff._block(o, _at(f, s * 2.72, -0.4, 0.22), 0.44, IN_TOP + 1.1, 0.44, Toff.RED)
			Toff._block(o, _at(f, s * 2.72, -0.4, 0.22), 0.62, 0.95, 0.6, Toff.INK)
			_lantern(o, lamps, f * Vector3(s * 3.35, 2.75, 0.55), 0.26)
			Toff._block(o, _at(f, s * 3.0, 3.42, 0.55), 1.0, 0.1, 0.1, Toff.INK)
			Toff._bar(o, f * Vector3(0, IN_TOP + 0.75, 0.3), f * Vector3(s * 3.7, IN_TOP + 1.0, 0.3), 0.36, Toff.INK)
		Toff._block(o, _at(f, 0, IN_TOP - 0.25, 0.22), 5.9, 0.3, 0.34, Toff.RED)
		Toff._block(o, _at(f, 0, IN_TOP + 0.02, 0.5), 2.3, 1.0, 0.12, Toff.PAPER)
		# A bobbin wound with thread: the mill's mark.
		for q in [[-0.5, 0.9, 0.16], [0.5, 0.9, 0.16]]:
			Toff._block(o, _at(f, q[0], IN_TOP + 0.52 - q[1] * 0.42, 0.52), q[2], q[1] * 0.84, 0.16, Toff.INK)
		Toff._block(o, _at(f, 0, IN_TOP + 0.28, 0.52), 0.86, 0.48, 0.15, Toff.RED)
	for wz in [-4.2, 0.8]:
		_lantern(o, lamps, Vector3(406.0, G + 3.35, wz), 0.3)
		Toff._bar(o, Vector3(406.0, G + 4.0, wz), Vector3(406.0, G + IN_TOP, wz), 0.05, Toff.INK)
	if fine:
		for i in 6:
			Toff._box(o, Vector3(406.0, G + IN_TOP - 0.3, N + 0.9 + 1.76 * i), Vector3(IN_E - IN_W, 0.3, 0.26), Toff.INDIGO)
		for i in 5:
			for k in 3:
				Toff._box(o, Vector3(404.4 + 1.6 * k, G - 0.25, N - 0.4 + 1.62 * i), Vector3(1.52, 0.28 + 0.012 * ((i + k) % 2), 1.54), Toff.SLATE.lerp(Toff.INDIGO, 0.12 * ((i + k) % 3)), 0.0, Toff.GRIT_LIT.darkened(0.12 * ((i * 2 + k) % 3)))
	# The quay at the river end.
	var q: Array = QUAY
	Toff._box(o, Vector3(q[0], -2.2, q[1]), Vector3(q[2], q[4] + 2.2, q[3]), Toff.SLATE, 0.0, PALE)
	chunk.solids.append(Solids.box(q[0], q[1], 0.0, q[2], q[3], -INF, q[4]))
	for s in [-1.0, 1.0]:
		var p := Vector3(q[0] + s * 2.1, q[4], q[1] + q[3] * 0.5 - 0.35)
		Toff._lathe(o, p, [[0.2, 0.0], [0.17, 0.7], [0.26, 0.76], [0.26, 0.92], [0.0, 0.98]], 8 if fine else 5, [Toff.INDIGO, Toff.INK])


## The chimney: a square tower that narrows as it goes up, three skirts of tiles round it and an open lantern storey on top.
static func _chimney(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var x := CHIMNEY.x
	var z := CHIMNEY.y
	_walls(o, x - 2.3, x + 2.3, z - 2.3, z + 2.3, 0.6, G + 3.4, 20)
	Toff._box(o, Vector3(x, G + 3.4, z), Vector3(5.0, 0.4, 5.0), PALE_LIT)
	var tiers := [[3.8, 5.0, 3.7], [8.8, 4.6, 3.3], [13.4, 4.0, 2.95]]  # foot over the ground, height, width
	for i in 3:
		var y: float = G + tiers[i][0]
		var h: float = tiers[i][1]
		var w: float = tiers[i][2]
		_walls(o, x - w * 0.5, x + w * 0.5, z - w * 0.5, z + w * 0.5, y, y + h, 21 + i)
		for side in 4:
			var f := _at(_on(side, x, y, z), 0, 0, w * 0.5)
			if fine:
				for s in [-1.0, 1.0]:
					Toff._block(o, _at(f, s * (w * 0.5 - 0.16), 0, 0), 0.4, h, 0.22, PALE_LIT)
			# A tall narrow light in each face, pointed like an arrow loop.
			Toff._block(o, _at(f, 0, h * 0.2, 0.0), 0.62, h * 0.55, 0.14, Toff.INK)
			Toff._block(lamps, _at(f, 0, h * 0.24, 0.02), 0.3, h * 0.46, 0.14, Color.WHITE)
		_tiles(o, x, y + h - 0.35, z, w + 2.1, w + 2.1, 1.7, 0.4)
	var y1 := G + 17.6
	var w1 := 2.5
	Toff._box(o, Vector3(x, y1 - 0.4, z), Vector3(w1 + 0.7, 0.6, w1 + 0.7), PALE_LIT)
	Toff._box(o, Vector3(x, y1, z), Vector3(1.0, 2.3, 1.0), Toff.INK)
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			Toff._box(o, Vector3(x + a * w1 * 0.45, y1, z + b * w1 * 0.45), Vector3(0.34, 2.5, 0.34), Toff.RED)
	for side in 4:
		var f := _on(side, x, y1, z)
		Toff._block(o, _at(f, 0, 0.75, w1 * 0.45), w1, 0.14, 0.14, Toff.RED)
		_lantern(o, lamps, f * Vector3(0, 1.45, w1 * 0.45), 0.24)
	_tiles(o, x, y1 + 2.4, z, w1 + 2.5, w1 + 2.5, 2.2, 0.0)
	chunk.solids.append(Solids.box(x, z, 0.0, 4.6, 4.6, -INF, G + CHIMNEY_H))
	if fine:
		_smoke(chunk, Vector3(x + 0.2, G + CHIMNEY_H + 0.6, z))


## A little smoke: round puffs, larger and fainter as they go up and lean with the wind, rocking slowly.
static func _smoke(chunk: Dictionary, at: Vector3) -> void:
	var m := Toff._new()
	for i in 6:
		var r := 0.38 + 0.2 * i
		var p := Vector3(0.12 * i * i + 0.2 * sin(i * 2.1), 0.75 * i + 0.05 * i * i, 0.1 * i)
		Toff._lathe(m, p, [[0.0, -r * 0.8], [r * 0.75, -r * 0.5], [r, 0.0], [r * 0.78, r * 0.5], [0.0, r * 0.8]], 9, [Toff.SLATE, Toff.SLATE.lerp(Toff.PAPER, 0.2 + 0.08 * i), Toff.PAPER.lerp(Toff.SLATE, 0.35), Toff.PAPER.lerp(Toff.SLATE, 0.2)])
	var hold := {"root": Node3D.new()}
	hold.root.position = at
	Toff._commit(hold, m, Kit.baked_mat(), false)
	chunk.root.add_child(hold.root)
	_move(hold.root, func(n: Node3D, t: float) -> void: n.rotation = Vector3(0.05 * sin(t * TAU), 0.0, 0.07 * sin(t * TAU * 2.0)), 9.0)


## Runs `f(node, 0 to 1)` round and round, once every `sec` seconds, for as long as the node is in the world.
static func _move(n: Node3D, f: Callable, sec: float) -> void:
	var go := func() -> void:
		n.create_tween().set_loops().tween_method(func(t: float) -> void: f.call(n, t), 0.0, 1.0, sec)
	if n.is_inside_tree():
		go.call()
	else:
		n.tree_entered.connect(go, CONNECT_ONE_SHOT)


# ---------------------------------------------------------------- the river

static func _wheel(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var h: Array = HOUSE
	var top: float = G + h[4]
	_walls(o, h[0] - h[2] * 0.5, h[0] + h[2] * 0.5, h[1] - h[3] * 0.5, h[1] + h[3] * 0.5, -2.3, top, 30, [0, 1, 3])
	_tiles(o, h[0], top, h[1] + 0.3, h[3] + 1.0, h[2] + 1.5, 1.7, 5.0, PI * 0.5)
	for k in 2:
		_window(o, lamps, _on(1, h[0] + h[2] * 0.5, G + 1.5, h[1] - 0.9 + 2.6 * k), 0.95, 1.5, k == 0)
	_window(o, lamps, _on(0, h[0], G + 1.5, h[1] + h[3] * 0.5), 1.1, 1.5, true)
	chunk.solids.append(Solids.box(h[0], h[1], 0.0, h[2], h[3], -INF, top, 1.5))
	# The outer bearing, on a pier in the river.
	Toff._box(o, Vector3(388.9, -2.3, WHEEL.z), Vector3(0.9, WHEEL.y + 1.95, 2.0), Toff.SLATE, 0.0, PALE_LIT)
	Toff._box(o, Vector3(388.9, WHEEL.y - 0.4, WHEEL.z), Vector3(0.7, 0.8, 0.8), Toff.INDIGO)
	chunk.solids.append(Solids.box(389.35, WHEEL.z, 0.0, 1.8, 2.0, -INF, WHEEL.y + 0.3))
	chunk.solids.append(Solids.box(391.0, WHEEL.z, 0.0, 2.1, WHEEL_R * 2.0, -INF, WHEEL.y + WHEEL_R))
	# The wheel itself, about its own middle: two rims, spokes, and paddles between.
	var m := Toff._new() if fine else o
	var c := Vector3.ZERO if fine else WHEEL
	var n := 16 if fine else 8
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var u := Vector3(0, cos(a), sin(a))
		var v := Vector3(0, cos(b), sin(b))
		for s in [-0.62, 0.62]:
			Toff._bar(m, c + Vector3(s, 0, 0) + u * (WHEEL_R - 0.35), c + Vector3(s, 0, 0) + v * (WHEEL_R - 0.35), 0.24, OAK)
			if i % 2 == 0:
				Toff._bar(m, c + Vector3(s, 0, 0), c + Vector3(s, 0, 0) + u * (WHEEL_R - 0.35), 0.17, OAK.darkened(0.15))
		var f := Transform3D(Basis(Vector3.RIGHT, u, Vector3.RIGHT.cross(u)), c + u * (WHEEL_R - 0.72))
		Toff._block(m, f, 1.2, 0.72, 0.09, OAK_LIT if i % 4 else Toff.RED)
	Toff._bar(m, c - Vector3(1.6, 0, 0), c + Vector3(1.6, 0, 0), 0.42, Toff.INK)
	if fine:
		var hold := {"root": Node3D.new()}
		hold.root.position = WHEEL
		Toff._commit(hold, m, Kit.baked_mat(), true)
		chunk.root.add_child(hold.root)
		_move(hold.root, func(q: Node3D, t: float) -> void: q.rotation.x = t * TAU, 14.0)


## A sill of stone across the river that a body can cross on, the water running off it down a long stone apron.
static func _weir(chunk: Dictionary, o: Array, water: Array) -> void:
	var fine: bool = Kit.dressed()
	var yaw := atan2(WEIR_DIR.x, WEIR_DIR.y)
	var f := Transform3D(Basis(Vector3.UP, yaw), Vector3(WEIR.x, 0, WEIR.y))  # z along the sill, +x downstream
	chunk.solids.append(Solids.box(WEIR.x, WEIR.y, yaw, 1.9, WEIR_L, -INF, WEIR_TOP))
	var n := 11 if fine else 1
	for i in n:
		var l := WEIR_L / n
		Toff._block(o, _at(f, 0, -2.3, -WEIR_L * 0.5 + l * (i + 0.5)), 1.9, WEIR_TOP + 2.3, l - 0.05, PALE.lerp(Toff.SLATE, 0.3 * (i % 3) * 0.5 + 0.2), 1.0, PALE.lerp(PALE_LIT, 0.4 * (i % 2)))
	var y := Land.WATER_Y
	var hl := 6.7  # half of what is over the water
	var mid := f * Vector3(0, -6, 0)
	# The water drawn smooth to the sill and heaped against it, in long streaks.
	for i in (26 if fine else 8):
		var z := -hl + 2.0 * hl * (i + 0.5) / (26 if fine else 8)
		Strid._foam(water, f * Vector3(-1.35 - 0.2 * absf(sin(i * 1.7)), y + 0.05 + 0.004 * (i % 3), z), 0.4 + 0.35 * absf(cos(i * 2.3)), 0.2 + 0.05 * (i % 3), yaw + 0.05 * sin(i * 2.0), Strid.JADE_WATER.darkened(0.12 * (i % 4)))
	# Down the apron in strands of white and jade, each foot a little out of line with the next.
	var strands := 34 if fine else 9
	for i in strands:
		var z0 := lerpf(-hl, hl, float(i) / strands)
		var z1 := lerpf(-hl, hl, float(i + 1) / strands)
		var foot := 3.3 + 0.35 * sin(i * 2.4)
		var col := Strid.WHITE_WATER.lerp(Strid.JADE_WATER, [0.0, 0.55, 0.15, 0.8, 0.3][(i * 3) % 5])
		for k in 3:
			var e := [[0.6, WEIR_TOP + 0.05], [1.05, WEIR_TOP + 0.02], [2.0, y + 0.24], [foot, y + 0.05]]
			Toff._quad(water, f * Vector3(e[k][0], e[k][1], z0), f * Vector3(e[k + 1][0], e[k + 1][1], z0), f * Vector3(e[k + 1][0], e[k + 1][1], z1), f * Vector3(e[k][0], e[k][1], z1), Vector3(0.3, 1, 0), col, mid)
	for i in (34 if fine else 8):
		var z := -hl + 0.4 + (2.0 * hl - 0.8) * fposmod(i * 0.618, 1.0)
		Strid._foam(water, f * Vector3(3.5 + 1.9 * absf(cos(i * 1.9)), y + 0.05 + 0.004 * (i % 4), z), 0.6 + 0.6 * absf(sin(i * 1.3)), 0.1 + 0.07 * absf(cos(i * 2.3)), yaw + 0.12 * sin(i * 3.0), Strid.WHITE_WATER if i % 3 else Strid.JADE_WATER)
	# A pair of posts at each end, roped: this way over.
	for e in [-1.0, 1.0]:
		var p := f * Vector3(-0.0, 0, e * (WEIR_L * 0.5 + 0.2))
		for s in [-1.35, 1.35]:
			var q: Vector3 = p + f.basis.x * s
			Strid._post(o, Vector3(q.x, maxf(Land.height(q.x, q.z), y), q.z))
			chunk.obstacles.append(Vector3(q.x, q.z, 0.12))


# ---------------------------------------------------------------- the yard

static func _yard(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	if rect.has_point(FORGE):
		_forge(chunk, o, lamps)
	for v in VATS:
		if rect.has_point(Vector2(v[0], v[1])):
			var at := Toff._at(v[0], v[1])
			var col: Color = v[2]
			Toff._lathe(o, at - Vector3.UP * 0.15, [[1.12, 0.0], [1.26, 0.55], [1.24, 1.2], [1.08, 1.2], [1.05, 0.98]], 18 if fine else 8, [OAK, OAK, OAK_LIT, OAK.darkened(0.4)])
			Toff._lathe(o, at + Vector3.UP * 0.82, [[1.06, 0.0], [0.0, 0.02]], 18 if fine else 8, [col.lightened(0.14)])
			if fine:
				for y in [0.12, 0.74]:
					Toff._lathe(o, at + Vector3.UP * y, [[1.27, 0.0], [1.31, 0.05], [1.27, 0.12]], 18, [Toff.BRASS.darkened(0.25)])
				for k in 3:
					Strid._foam(o, at + Vector3(0.45 * cos(k * 2.1), 0.85 + 0.004 * k, 0.45 * sin(k * 2.1)), 0.12, 0.34, k * 1.2, col.lightened(0.34))
				Toff._bar(o, at + Vector3(0.3, 0.7, 0.2), at + Vector3(-0.9, 2.1, -0.7), 0.09, OAK_LIT)
				# What dripped down its side and dried.
				for k in 5:
					var a := k * 1.31 + float(v[0])
					var u := Vector3(cos(a), 0, sin(a))
					Toff._box(o, at + u * 1.27 + Vector3.UP * (0.42 + 0.2 * absf(sin(k * 2.0))), Vector3(0.16, 0.55, 0.05), col.lightened(0.08), atan2(u.x, u.z))
			chunk.solids.append(Solids.box(v[0], v[1], 0.0, 2.1, 2.1, -INF, at.y + 1.05))
	for i in LINES.size():
		var a: Vector2 = LINES[i][0]
		var b: Vector2 = LINES[i][1]
		if rect.has_point((a + b) * 0.5):
			_washing(chunk, o, a, b, i)
	for c in CARTS:
		if rect.has_point(Vector2(c[0], c[1])):
			var yaw := deg_to_rad(c[2])
			var f := Transform3D(Basis(Vector3.UP, yaw), Toff._at(c[0], c[1]))
			if fine:
				Toff._add(o, Kit.dress().prop("cart"), f.scaled_local(Vector3.ONE * 1.25))
			else:
				Toff._block(o, _at(f, 0, 0.35, 0), 1.3, 0.75, 2.1, OAK)
			for k in 3:
				_bale(o, _at(f, 0, 0.82 + 0.3 * (k / 2), -0.62 + 0.72 * (k % 2) + 0.36 * (k / 2)), 1.05, 0.44, 0.68, k + int(c[0]))
			chunk.solids.append(Solids.box(c[0], c[1], yaw, 1.4, 2.4, -INF, f.origin.y + 1.2))
	for b in BALES:
		if rect.has_point(Vector2(b[0], b[1])):
			var g := Toff._at(b[0], b[1])
			var across := int(round(b[2] / 1.6))
			var deep := int(round(b[3] / 0.78))
			for k in int(b[4]):
				for i in across:
					for j in deep:
						if k > 0 and i == across - 1:
							continue
						_bale(o, Transform3D(Basis(Vector3.UP, 0.05 * sin(i * 3.0 + j * 2.0 + k)), g + Vector3((i + 0.5) * 1.6 - across * 0.8 + 0.5 * k, 0.72 * k, (j + 0.5) * 0.78 - deep * 0.39)), 1.5, 0.72, 0.74, i + j * 2 + k)
			chunk.solids.append(Solids.box(b[0], b[1], 0.0, b[2], b[3], -INF, g.y + 0.72))
			if int(b[4]) > 1:
				chunk.solids.append(Solids.box(b[0] + 0.5 - 0.8, b[1], 0.0, b[2] - 1.6, b[3], g.y, g.y + 1.44))


## A bale of wool in sacking, two ropes round it.
static func _bale(o: Array, f: Transform3D, w: float, h: float, d: float, seed_: int) -> void:
	Toff._block(o, f, w, h, d, Toff.PAPER.darkened(0.12 + 0.07 * (seed_ % 3)), 0.94, Toff.PAPER.darkened(0.04))
	if Kit.dressed():
		for s in [-0.27, 0.27]:
			Toff._block(o, _at(f, w * s, -0.01, 0), 0.07, h + 0.03, d + 0.03, Toff.INDIGO if seed_ % 2 else Toff.RED, 0.95)


## The Mill Forge's shelter: a stone back, a hearth with its hood, tiles on four posts, open to the yard on three sides.
static func _forge(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var x := FORGE.x
	var z := FORGE.y
	_walls(o, x - 3.9, x - 3.3, z - 3.0, z + 3.0, G - 0.4, G + 3.4, 40)
	chunk.solids.append(Solids.box(x - 3.6, z, 0.0, 0.6, 6.0, -INF, G + 3.4))
	Toff._box(o, Vector3(x - 2.75, G - 0.2, z), Vector3(1.1, 1.15, 2.6), Toff.SLATE, 0.0, Toff.INK)
	chunk.solids.append(Solids.box(x - 2.75, z, 0.0, 1.1, 2.6, -INF, G + 0.95))
	Toff._box(lamps, Vector3(x - 2.7, G + 0.92, z), Vector3(0.7, 0.14, 1.7), Color.WHITE)
	Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(x - 2.85, G + 2.0, z)), 1.2, 1.5, 2.4, Toff.INDIGO, 0.5)
	Toff._box(o, Vector3(x - 2.85, G + 3.4, z), Vector3(0.7, 3.4, 0.9), Toff.SLATE, 0.0, Toff.INK)
	Toff._box(o, Vector3(x - 2.85, G + 6.8, z), Vector3(0.95, 0.2, 1.15), PALE_LIT)
	for s in [-1.0, 1.0]:
		var p := Vector3(x + 3.4, G - 0.2, z + 3.0 * s)
		Toff._box(o, p, Vector3(0.3, 3.7, 0.3), Toff.RED)
		Toff._box(o, p, Vector3(0.5, 0.55, 0.5), Toff.INK)
		chunk.obstacles.append(Vector3(p.x, p.z, 0.2))
		Toff._bar(o, Vector3(x - 3.6, G + 3.3, p.z), Vector3(x + 3.7, G + 3.3, p.z), 0.24, Toff.INDIGO)
		_lantern(o, lamps, Vector3(p.x - 0.1, G + 2.45, p.z - 0.55 * s), 0.18)
	Toff._bar(o, Vector3(x + 3.4, G + 3.3, z - 3.3), Vector3(x + 3.4, G + 3.3, z + 3.3), 0.24, Toff.INDIGO)
	_tiles(o, x - 0.1, G + 3.42, z, 9.0, 8.0, 1.9, 3.4)
	if Kit.dressed():
		_ribs(o, x - 0.1, G + 3.42, z, 9.0, 8.0, 1.9, 3.4, 0.9)
		# Tongs and hammers along the back.
		for k in 5:
			var p := Vector3(x - 3.24, G + 2.5, z + (-2.6 + 0.3 * k if k < 3 else 1.6 + 0.4 * (k - 3)))
			Toff._box(o, p - Vector3.UP * (0.7 + 0.1 * (k % 2)), Vector3(0.05, 0.75 + 0.1 * (k % 2), 0.06), OAK_LIT)
			Toff._box(o, p, Vector3(0.1, 0.16, 0.24), Toff.INK)
	chunk.solids.append(Solids.box(x - 0.1, z, 0.0, 7.6, 6.6, G + 3.3, G + 3.7, 1.0))


## Dyed cloth drying on a line between two posts.
static func _washing(chunk: Dictionary, o: Array, a: Vector2, b: Vector2, seed_: int) -> void:
	var g := maxf(Land.height(a.x, a.y), Land.height(b.x, b.y))
	var up := g + 3.3
	for p: Vector2 in [a, b]:
		if p == b and seed_ == 0:
			continue  # the next line's own
		Toff._box(o, Toff._at(p.x, p.y) - Vector3.UP * 0.2, Vector3(0.18, up - Land.height(p.x, p.y) + 0.3, 0.18), OAK)
		chunk.obstacles.append(Vector3(p.x, p.y, 0.12))
	var from := Vector3(a.x, up, a.y)
	var to := Vector3(b.x, up, b.y)
	var dir := (to - from).normalized()
	var out := dir.cross(Vector3.UP)
	var sag := func(t: float) -> Vector3: return from.lerp(to, t) - Vector3.UP * (1.1 * t * (1.0 - t))
	for i in 6:
		Toff._bar(o, sag.call(i / 6.0), sag.call((i + 1) / 6.0), 0.045, Toff.INK)
	var n := 4
	var cols := [Toff.INDIGO.lightened(0.12), Toff.PAPER, Toff.INDIGO.lightened(0.24), Toff.RED, Toff.INDIGO.lightened(0.05), Toff.PINE]
	for i in n:
		var c: Color = cols[(i + seed_ * 3) % 6]
		var t0 := (i + 0.16) / n
		var t1 := (i + 0.84) / n
		var h := 1.75 + 0.35 * absf(sin(i * 2.0 + seed_))
		var k := 4 if Kit.dressed() else 1
		# In bands from the line down, the foot eased out by the wind; both faces are drawn.
		for j in k:
			var p: Array = []
			for e in [[t0, j], [t1, j], [t1, j + 1], [t0, j + 1]]:
				var v := float(e[1]) / k
				p.append((sag.call(e[0]) as Vector3) - Vector3.UP * h * v + out * (0.3 * v * v + 0.05 * sin(v * 5.0 + i + e[0] * 9.0)))
			for s in [-1.0, 1.0]:
				var off: Vector3 = out * 0.02 * s
				# A paler hem on the dyed ones.
				Toff._quad(o, p[0] + off, p[1] + off, p[2] + off, p[3] + off, out * s, c if j < k - 1 or k == 1 else c.lerp(Toff.PAPER if c != Toff.PAPER else Toff.INDIGO, 0.45), p[0].lerp(p[2], 0.5) - off * 20.0)


# ---------------------------------------------------------------- the rows and the street

static func _rows(ow: Node3D, chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var span := HOUSES * HOUSE_W
	for row in ROWS:
		var front: float = row[0]
		var z := front - ROW_D * 0.5
		for half in 2:
			var x0 := 406.0 - LANE * 0.5 - span if half == 0 else 406.0 + LANE * 0.5
			var first: int = row[1] if half == 0 else 0
			for i in range(first, HOUSES):
				var x := x0 + HOUSE_W * (i + 0.5)
				if not rect.has_point(Vector2(x, z)):
					continue
				# Every one the same, to the inch: only the ground under them differs, and a plinth takes that up.
				var at := Transform3D(Basis.IDENTITY, Vector3(x, G - 0.3, z))
				if fine:
					Kit.town().draw(ow.terrain, "town_row_timber", at * Transform3D(Basis.from_scale(Vector3(HOUSE_W / 4.0, (ROW_H + ROW_RISE) / 7.8, ROW_D / 6.0)), Vector3.ZERO))
				else:
					ow.places._home(at, HOUSE_W + 0.02, ROW_H, ROW_D, ROW_RISE, -HOUSE_W * 0.22, false)
				var low := minf(Land.height(x, front), Land.height(x, front - ROW_D))
				if low < G - 0.25:
					Toff._box(o, Vector3(x, low - 0.4, z), Vector3(HOUSE_W + 0.02, G + 0.1 - low + 0.4, ROW_D + 0.06), Toff.SLATE, 0.0, PALE)
				chunk.solids.append(Solids.box(x, z, 0.0, HOUSE_W, ROW_D, -INF, G - 0.3 + ROW_H, ROW_RISE))
				# One lantern a house, one scrubbed step.
				_lantern(o, lamps, Vector3(x + HOUSE_W * 0.5, G + 2.2, front + 0.42), 0.17)
				Toff._box(o, Vector3(x + HOUSE_W * 0.5, G + 2.68, front + 0.22), Vector3(0.07, 0.07, 0.6), Toff.INK)
	if fine and rect.has_point(Vector2(389.6, -51.4)):
		# The sheet over the still.
		for p in [Vector2(387.4, -53.2), Vector2(390.4, -53.2), Vector2(387.4, -50.8), Vector2(390.4, -50.8)]:
			Toff._box(o, Toff._at(p.x, p.y), Vector3(0.1, 1.9 if p.y < -52.0 else 1.5, 0.1), OAK)
		var g := Land.height(389.0, -52.0)
		for s in [-1.0, 1.0]:
			Toff._quad(o, Vector3(387.2, g + 2.0, -53.4), Vector3(390.6, g + 2.0, -53.4), Vector3(390.6, g + 1.5, -50.6), Vector3(387.2, g + 1.5, -50.6), Vector3(0, s, 0), Toff.INDIGO.lightened(0.1), Vector3(389, g + 1.7 - s, -52))
		Toff._lathe(o, Vector3(389.4, g, -52.9), [[0.4, 0.0], [0.48, 0.4], [0.3, 0.75], [0.1, 0.9], [0.08, 1.3]], 10, [Toff.BRASS.darkened(0.3), Toff.BRASS])


static func _street(ow: Node3D, chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	for s in SHOPS:
		if not rect.has_point(Vector2(s[0], s[1])):
			continue
		var at := Transform3D(Basis.IDENTITY, Vector3(s[0], G - 0.3, s[1]))
		if fine:
			Kit.town().draw(ow.terrain, "town_row_shop", at * Transform3D(Basis.from_scale(Vector3(s[2] / 4.0, 6.8 / 7.8, s[3] / 6.0)), Vector3.ZERO))
		else:
			ow.places._home(at, s[2], 4.6, s[3], 2.2, -s[2] * 0.22, true)
		chunk.solids.append(Solids.box(s[0], s[1], 0.0, s[2], s[3], -INF, G + 4.3, 2.2))
	_paving(rect, o)
	var counter := Vector2(398, -24.8)
	if rect.has_point(counter):
		if fine:
			_prop(o, "store", counter.x, counter.y, 180.0)
		chunk.solids.append(Solids.box(counter.x, counter.y, 0.0, 2.6, 0.9, -INF, G + 1.0))
	if rect.has_point(Vector2(391, -32.6)):
		_canteen(chunk, o, lamps)
	for x: float in LAMPS:
		for z in [-19.4, -24.6]:
			if rect.has_point(Vector2(x, z)):
				if fine:
					_prop(o, "lamp", x, z, 90.0 if z < -22.0 else -90.0)
				else:
					Toff._box(o, Toff._at(x, z), Vector3(0.14, 2.3, 0.14), Toff.INK)
					_lantern(o, lamps, Toff._at(x, z) + Vector3.UP * 2.3, 0.2)
	var gate := Vector2(381.6, -22.0)
	if rect.has_point(gate):
		if fine:
			Toff._add(o, Strid._drawn("gate_torii"), Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 1.5), Toff._at(gate.x, gate.y)))
			for s in [-1.0, 1.0]:
				chunk.obstacles.append(Vector3(gate.x, gate.y + 2.55 * s, 0.4))
		else:
			Toff._gate(chunk, o, gate, PI * 0.5, 5.1)
	if rect.has_point(Vector2(409.4, -25.0)):
		# The owner's notice to his hands: a barrel, struck out.
		var f := Transform3D(Basis.IDENTITY, Toff._at(409.4, -25.0))
		for s in [-0.75, 0.75]:
			Toff._block(o, _at(f, s, 0, 0), 0.14, 2.3, 0.14, Toff.INK)
		Toff._block(o, _at(f, 0, 0.95, 0), 1.7, 1.2, 0.08, Toff.PAPER)
		Toff._block(o, _at(f, 0, 2.2, 0.05), 2.1, 0.12, 0.5, Toff.TILE)
		for s in [-1.0, 1.0]:
			var q := _at(f, 0, 0, 0.05 * s)
			for k in [[0.46, 1.2, 0.18], [0.58, 1.38, 0.34], [0.46, 1.72, 0.18]]:
				Toff._block(o, _at(q, 0, k[1], 0), k[0], k[2], 0.03, Toff.INK)
			Toff._bar(o, q * Vector3(-0.6, 1.12, 0.03 * s), q * Vector3(0.6, 1.98, 0.03 * s), 0.1, Toff.RED)
		chunk.solids.append(Solids.box(409.4, -25.0, 0.0, 1.7, 0.2, -INF, G + 2.2))


## Setts: the main street from the gate, the way down to the mill, the forge's floor and round the vats, some gone to grass.
const EARTH := Color("#4B4A52")


static func _paving(rect: Rect2, o: Array) -> void:
	var fine: bool = Kit.dressed()
	for q in [[383.0, -24.0, 47.0, 4.0], [403.2, -20.0, 5.6, 13.2], [391.6, -14.6, 5.2, 5.2], [417.0, -17.0, 12.0, 9.0]]:
		var r := Rect2(q[0], q[1], q[2], q[3])
		var sx := 1.7 if fine else 5.6
		var sz := 1.3 if fine else 4.4
		var nx := maxi(1, int(round(r.size.x / sx)))
		var nz := maxi(1, int(round(r.size.y / sz)))
		var w := r.size.x / nx
		var d := r.size.y / nz
		for i in nx:
			for k in nz:
				var h := absf(sin(i * 12.9 + k * 78.2 + q[0]) * 43.7)
				h -= floorf(h)
				var edge := i in [0, nx - 1] or k in [0, nz - 1]
				var p := r.position + Vector2(w * (i + (0.5 if k % 2 == 0 or not fine else 0.72)), d * (k + 0.5))
				if not rect.has_point(p):
					continue
				var y := Land.height(p.x, p.y)
				if fine:
					# Trodden earth under the setts and where one is gone, so the street is a street and not stones on a lawn.
					Toff._box(o, Vector3(p.x, y - 0.15, p.y), Vector3(w + 0.5, 0.16, d + 0.5), EARTH, 0.3 * (h - 0.5), EARTH.lerp(Toff.TURF, 0.5 * h if edge else 0.12 * h))
				if fine and h < (0.2 if edge else 0.05):
					continue
				Toff._box(o, Vector3(p.x, y - 0.12, p.y), Vector3(w - 0.09, 0.145 + 0.02 * h, d - 0.08), Toff.SLATE.darkened(0.2), 0.05 * (h - 0.5), Toff.SLATE.lerp(Toff.GRIT_LIT, 0.55 * h))


## The canteen: tiles over the range, leaning on the first row's end, a long table at its side.
static func _canteen(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var x0 := 388.2
	var x1 := 395.0
	var back := -35.0
	var front := -30.0
	var mid := Vector3((x0 + x1) * 0.5, G + 3.0, -32.5)
	var hi := G + 3.9
	var lo := G + 3.0
	Toff._quad(o, Vector3(x0 - 0.3, hi, back), Vector3(x1 + 0.3, hi, back), Vector3(x1 + 0.4, lo, front), Vector3(x0 - 0.4, lo, front), Vector3.UP, Toff.TILE, mid)
	Toff._quad(o, Vector3(x0 - 0.3, hi - 0.14, back), Vector3(x1 + 0.3, hi - 0.14, back), Vector3(x1 + 0.4, lo - 0.14, front), Vector3(x0 - 0.4, lo - 0.14, front), Vector3.DOWN, Toff.INK, mid + Vector3.UP * 2.0)
	Toff._box(o, Vector3((x0 + x1) * 0.5, lo - 0.16, front), Vector3(x1 - x0 + 0.9, 0.2, 0.16), Color("#5A6896"))
	if Kit.dressed():
		for i in 9:
			var x := lerpf(x0 - 0.2, x1 + 0.2, i / 8.0)
			Toff._bar(o, Vector3(x, hi + 0.03, back), Vector3(x, lo + 0.03, front), 0.11, Color("#4A5680"))
	for x in [x0, x1]:
		Toff._box(o, Vector3(x, G - 0.2, front + 0.3), Vector3(0.22, 3.1, 0.22), Toff.RED)
		chunk.obstacles.append(Vector3(x, front + 0.3, 0.15))
	# Short curtains under the eaves, a gap where you go in.
	for i in 8:
		if i not in [3, 4]:
			Toff._box(o, Vector3(x0 + 0.55 + 0.81 * i, lo - 0.85 + 0.06 * (i % 2), front + 0.1), Vector3(0.76, 0.72, 0.05), Toff.INDIGO.lightened(0.08) if i % 2 else Toff.PAPER)
	for x in [x0 + 0.5, x1 - 0.5]:
		_lantern(o, lamps, Vector3(x, G + 2.3, front + 0.55), 0.2)
	chunk.solids.append(Solids.box((x0 + x1) * 0.5, -32.5, 0.0, x1 - x0, 5.0, lo - 0.1, G + 3.5))
	Toff._box(o, Vector3(387.0, G + 0.68, front + 0.3), Vector3(2.2, 0.1, 0.95), OAK, 0.0, OAK_LIT)
	for s in [-0.9, 0.9]:
		Toff._box(o, Vector3(387.0 + s, G - 0.1, front + 0.3), Vector3(0.12, 0.8, 0.7), OAK)
	chunk.solids.append(Solids.box(387.0, front + 0.3, 0.0, 2.2, 0.95, -INF, G + 0.78))
	if Kit.dressed():
		for k in 3:
			Toff._lathe(o, Vector3(386.3 + 0.65 * k, G + 0.78, front + 0.3 + 0.16 * (k % 2)), [[0.1, 0.0], [0.17, 0.1], [0.15, 0.12], [0.0, 0.08]], 8, [Toff.PAPER, Toff.INK, Toff.BRASS])

extends RefCounted
## ---- Saltcote's new quarters: Chapel Rise, Tenter Fields and the Dye Wharf (docs/CITIES.md). In the east's pack; overworld_terrain.gd loads it for chunks near its pads
## (STEP_SCITY) and calls build() once a chunk.
## Made as overworld_salt.gd makes the town, with its shapes: one mesh a chunk with its colours in the vertices, one for lit
## panes and lanterns. Both tiers get the same solids; the desktop tier (Kit.dressed) adds the small dressing. The one red
## thing here is a length of cloth on the tall frame, the one brass thing the shuttle on the chapel's ridge.
## Pictures and walks: scity_bot.gd.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")
const Salt := preload("res://scripts/overworld_salt.gd")

const G := 1.1  # both pads' level ground
const PLASTER := Color("#DDD5C2")
const CHALK := Color("#D8DCE4")
const STRAW := Color("#B9A36C")
const PALE_CLOTH := Color("#B7AF9E")  # undyed cloth: PAPER over a wide stretch glares in the moonlight

## ---- Chapel Rise: a lane north from the mill road, the chapel across its head, rows on its west side, the school on its east.
const LANE_X := 368.0
const CHAPEL := [368.0, -51.2, 11.6, 7.6, 4.5]  # x, z, width, depth, wall height
const CHAPEL_FLOOR := 0.3
const FRAME := Vector2(357.0, -48.4)  # the bell frame
const SCHOOL := [377.6, -42.3, 8.0, 5.0, 3.3]
## The school's yard: its walls [from, to], a gate left open to the lane, and how high they are.
const YARD := [[Vector2(372.4, -41.2), Vector2(372.4, -38.6)], [Vector2(372.4, -34.0), Vector2(372.4, -30.6)], [Vector2(372.4, -30.6), Vector2(382.2, -30.6)],
	[Vector2(382.2, -30.6), Vector2(382.2, -41.2)], [Vector2(372.4, -41.2), Vector2(373.6, -41.2)]]
const YARD_H := 1.15
## The two rows, doors to the east: [front (x), first house's south end (z), [height, rise] a house].
const ROWS := [[363.8, -27.4, [[4.2, 1.9], [4.9, 2.4], [4.4, 2.0]]], [355.0, -29.6, [[4.7, 2.2], [4.2, 1.9], [5.1, 2.5]]]]
const ROW_W := 4.4
const ROW_D := 4.2
## Washing across the lane behind, from one row's wall to the other's: [z, height over the ground].
const LINES := [[-31.8, 3.75], [-36.4, 4.0], [-40.2, 3.7]]

## ---- Tenter Fields: the market square by the crag road, the frames north of it, a tall frame across their far end.
const CROSS := Vector2(449.2, -28.7)
const SQUARE := [448.6, -29.4, 7.2, 5.4]  # middle, half width, half depth of the paving
## [x, z, turn in degrees (the counter looks that way from +z), what it sells, awning].
const STALLS := [[449.8, -24.0, 180.0, 0, 0], [454.2, -27.4, -90.0, 1, 1], [454.6, -32.6, -90.0, 2, 2]]
const BOARD := [Vector2(450.3, -33.9), 0.0]  # the notice board (overworld_board.gd), and which way it reads
## The frames' lines and the lengths of each, two bays long, a way across between them.
const FRAMES := [443.6, 447.2, 451.0, 454.8]
const RUNS := [[-37.8, -43.0], [-47.0, -52.2]]
const FRAME_H := 2.45
const TALL := [444.8, 456.8, -54.4, 6.3, 4]  # from x, to x, z, height, posts
## Dyers' sheds: [x, z, turn in degrees, width, depth, wall height].
const SHEDS := [[430.4, -31.2, 90.0, 5.2, 3.8, 3.1], [430.4, -46.4, 90.0, 6.4, 3.8, 3.5], [460.0, -42.0, -90.0, 6.8, 4.2, 3.4]]
const VATS := [[431.4, -36.2, Toff.INDIGO], [430.8, -39.4, Toff.SLATE], [431.8, -42.0, Toff.INDIGO], [459.4, -36.6, Toff.INDIGO], [460.4, -47.4, Toff.SLATE]]

## The Knocker-Up's spare poles, by the place `knock_rest` (docs/CITIES.md, "The three fights"); he stands clear of it.
const RACK := Vector2(459.2, -61.2)

## ---- The Dye Wharf. All of it stands in the river's own frame (_wharf_frame): x downstream, z out over the water, heights the world's,
## its origin on the Wharr's line; the water begins 6.2 m from that.
const WHARF_MID := Vector2(440, 17.74)
const WHARF_G := 0.8
const QUAY := [-1.0, -7.7, 22.0, 3.4, 0.92]  # x, z, length, depth, top
const MADDER := Color("#67201F")
const WELD := Color("#84722F")
## The three great vats: [x, colour, how far off the river's line its stripe runs, where the stripe gives out].
const GREAT_VATS := [[-1.0, Toff.INDIGO, -1.7, 31.0], [3.9, MADDER, -3.2, 35.0], [8.8, WELD, -4.7, 27.0]]
## The red's second mind: a thinner one that goes the other way, up past the barge towards Toffley's Lido (city_wharf_stripes).
const TURNCOAT := [3.9, MADDER, -1.0, -21.0]
const GREAT_Z := -12.0
const GREAT_R := 2.0
const CRANE := Vector2(-5.7, -7.9)
const BARGE := Vector2(-10.0, -4.35)
const COUNTING := [-12.0, -9.7, 4.8, 4.0, 3.3, 2.5]  # x, z, width, depth, floor (world height), wall height
const RACKS := [5.2, 9.0]  # each a line running away from the river, from RACK_Z
const RACK_Z := [-17.6, -23.2]

## Lantern posts [x, z, turn in degrees], and strings of lanterns between tall posts.
const LAMPS := [[362.4, -42.8, 0], [373.2, -46.0, 180], [445.6, -23.8, -90], [444.6, -34.6, 0], [453.0, -35.8, 180], [433.2, -35.2, 0], [442.6, -41.2, 0], [433.6, -6.4, 90], [442.6, -5.6, -90]]
const STRINGS := [[Vector2(446.0, -24.8), Vector2(452.6, -30.6)], [Vector2(371.7, -46.6), Vector2(364.3, -46.6)], [Vector2(371.9, -27.0), Vector2(364.2, -26.7)]]
const PINES := [["pine_wind", 378.4, -50.8, 1.15, 200.0], ["pine_low", 377.4, -28.0, 1.0, 60.0], ["pine_tall", 351.6, -47.6, 0.9, 20.0], ["pine_low", 360.6, -53.4, 0.9, 140.0], ["pine_wind", 459.0, -52.4, 1.0, 300.0],
	["pine_low", 458.6, -28.6, 1.1, 80.0]]
const GRAVES := [[375.6, -48.6, 0.9], [377.0, -48.2, 0.7], [376.0, -51.2, 1.1], [380.6, -48.8, 0.8], [381.2, -51.0, 1.0]]
const PROPS := [["bench", 380.8, -33.0, 90], ["barrel", 381.0, -38.8, 0], ["bench", 361.2, -44.4, 180], ["barrel", 364.5, -40.9, 0], ["crate", 355.7, -43.0, 14], ["barrel", 355.7, -29.0, 0],
	["sack", 432.7, -28.4, 30], ["barrel", 432.6, -34.3, 0], ["crate", 432.6, -42.7, 20], ["barrel", 433.2, -50.2, 0], ["sack", 433.6, -49.6, 70], ["cart", 442.4, -36.0, 60],
	["crate", 452.6, -23.6, 10], ["barrel", 447.2, -23.7, 0], ["sack", 454.9, -30.0, 40], ["barrel", 457.6, -46.0, 0], ["crate", 457.7, -38.4, 30], ["bench", 447.3, -25.2, 30],
	["cart", 434.6, -1.6, 28], ["barrel", 453.6, 7.0, 0], ["barrel", 454.3, 7.9, 30], ["crate", 452.8, 5.4, 24], ["sack", 440.6, 3.4, 20], ["sack", 441.3, 3.0, 80], ["crate", 446.2, 4.6, 10], ["bench", 437.8, 4.6, 200]]


## Whether scatter may stand at `p` (the pads themselves are kept clear by overworld_terrain.gd).
static func open(_p: Vector2) -> bool:
	return true


static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var o := Toff._new()
	var lamps := Toff._new()
	_paving(rect, o)
	if rect.has_point(Vector2(CHAPEL[0], CHAPEL[1])):
		_chapel(chunk, o, lamps)
	if rect.has_point(FRAME):
		_bell_frame(chunk, o)
	if rect.has_point(Vector2(SCHOOL[0], SCHOOL[1])):
		_school(chunk, o, lamps)
	_yard(chunk, rect, o, lamps)
	_rows(ow, chunk, rect, o, lamps)
	if rect.has_point(CROSS):
		_cross(chunk, o)
	for s in STALLS:
		if rect.has_point(Vector2(s[0], s[1])):
			_stall(chunk, o, lamps, s)
	if rect.has_point(BOARD[0]):
		(load("res://scripts/overworld_board.gd") as GDScript).call(&"put", chunk, o, lamps, BOARD[0], BOARD[1], 1)
	for i in FRAMES.size():
		for k in RUNS.size():
			if rect.has_point(Vector2(FRAMES[i], (RUNS[k][0] + RUNS[k][1]) * 0.5)):
				_tenter(chunk, o, FRAMES[i], RUNS[k][0], RUNS[k][1], i * 2 + k)
	if rect.has_point(Vector2((TALL[0] + TALL[1]) * 0.5, TALL[2])):
		_tall(chunk, o)
	for i in SHEDS.size():
		if rect.has_point(Vector2(SHEDS[i][0], SHEDS[i][1])):
			_shed(chunk, o, lamps, SHEDS[i], i)
	for v in VATS:
		if rect.has_point(Vector2(v[0], v[1])):
			_vat(chunk, o, v)
	if rect.has_point(RACK):
		_pole_rack(chunk, o, lamps, _stand(RACK.x, RACK.y, -45.0))
	_dressing(chunk, rect, o, lamps)
	if rect.grow(40.0).has_point(WHARF_MID):
		_wharf(chunk, rect, o, lamps)
		if ow.get_node_or_null("DyeRush") == null:  # Dolly Mordant's rush of an evening, between the vats
			var rush: Node3D = (load("res://scripts/dye_rush.gd") as GDScript).new()
			rush.name = "DyeRush"
			rush.ow = ow
			rush.city = load("res://scripts/overworld_scity.gd")
			ow.add_child(rush)
	if Kit.dressed():
		(load("res://land/gags.gd") as GDScript).call(&"place", chunk, rect)  # what the cities' quests talk about, standing about
	Toff._commit(chunk, o, Kit.baked_mat(), true)
	Toff._commit(chunk, lamps, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0), false)


# ---------------------------------------------------------------- shapes

static func _at(f: Transform3D, x: float, y: float, z: float) -> Transform3D:
	return f * Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _stand(x: float, z: float, turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Toff._at(x, z))


## A shuttle: a spindle tapering to both ends, `l` long, along `dir`.
static func _shuttle(o: Array, at: Vector3, dir: Vector3, l: float, col: Color) -> void:
	for s in [-1.0, 1.0]:
		var y: Vector3 = dir.normalized() * float(s)
		var x := y.cross(Vector3.UP).normalized()
		Toff._block(o, Transform3D(Basis(x, y, x.cross(y)), at), l * 0.24, l * 0.32, l * 0.26, col, 0.8)
		Toff._block(o, Transform3D(Basis(x, y, x.cross(y)), at + y * l * 0.32), l * 0.192, l * 0.18, l * 0.208, col, 0.08)


## Where a cloth hangs, `u` along its top edge and `v` down it (as _cloth).
static func _hang(a: Vector3, b: Vector3, h: float, out: Vector3, sway: float, slack: float, seed_: float, u: float, v: float) -> Vector3:
	return a.lerp(b, u) - Vector3.UP * h * v + out * (sway * v * v + slack * sin(PI * v) * (0.6 + 0.4 * sin(u * 5.0 + seed_)) + 0.12 * sway * v * sin(u * 9.0 + v * 4.0 + seed_ * 2.0))


## A length of cloth from the line a-b (its top edge) down `h`, both faces: `sway` pushes its foot along `out`, `slack` lets its
## middle belly. The hem and a band near it are paler (darker on paper).
static func _cloth(o: Array, a: Vector3, b: Vector3, h: float, out: Vector3, sway: float, slack: float, col: Color, seed_: float) -> void:
	var fine: bool = Kit.dressed()
	var rows := 6 if fine else 2
	var cols := 3 if fine else 1
	var pale := col.lerp(Toff.PAPER, 0.4) if col.get_luminance() < 0.7 else col.lerp(Toff.INDIGO, 0.45)
	for j in rows:
		for i in cols:
			var p: Array = []
			for e in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				p.append(_hang(a, b, h, out, sway, slack, seed_, float(e[0]) / cols, float(e[1]) / rows))
			var c := pale if j == rows - 1 and fine else col.lightened(0.035 * (rows - 1 - j))
			for s in [-1.0, 1.0]:
				var off: Vector3 = out * 0.018 * s
				Toff._quad(o, p[0] + off, p[1] + off, p[2] + off, p[3] + off, out * s, c, (p[0] as Vector3).lerp(p[2], 0.5) - off * 20.0)
				# Lit as folds that run its whole length, not facet by facet.
				var lit: Vector3 = (out * s + (b - a).normalized() * (0.0 if sway == 0.0 else 0.7 * sin(i * 2.4 + seed_))).normalized()
				for q in range(1, 7):
					o[1][o[1].size() - q] = lit


## Setts over what `mask` lets through (a Callable: Vector2 to how far inside it is, 0 at the edge), ragged at the edge.
static func _setts(rect: Rect2, o: Array, r: Rect2, mask: Callable) -> void:
	var fine: bool = Kit.dressed()
	var sx := 1.5 if fine else 3.2
	var sz := 1.2 if fine else 2.8
	var nx := maxi(1, int(round(r.size.x / sx)))
	var nz := maxi(1, int(round(r.size.y / sz)))
	var w := r.size.x / nx
	var d := r.size.y / nz
	for k in nz:
		for i in nx:
			var h := absf(sin(i * 12.9 + k * 78.2 + r.position.x) * 43.7)
			h -= floorf(h)
			var p := r.position + Vector2(w * (i + (0.5 if k % 2 == 0 or not fine else 0.72)), d * (k + 0.5))
			var in_: float = mask.call(p)
			if in_ < 0.0 or not rect.has_point(p):
				continue
			var y := Land.height(p.x, p.y)
			var edge := in_ < 1.0
			if fine:
				Toff._box(o, Vector3(p.x, y - 0.15, p.y), Vector3(w + 0.5, 0.16, d + 0.5), Salt.EARTH, 0.3 * (h - 0.5), Salt.EARTH.lerp(Toff.TURF, 0.5 * h if edge else 0.12 * h))
				if h < (0.24 if edge else 0.05):
					continue
			Toff._box(o, Vector3(p.x, y - 0.12, p.y), Vector3(w - 0.09, 0.145 + 0.02 * h, d - 0.08), Toff.SLATE.darkened(0.2), 0.06 * (h - 0.5), Toff.SLATE.lerp(Toff.GRIT_LIT, 0.55 * h))


static func _paving(rect: Rect2, o: Array) -> void:
	# The lane, and the forecourt it opens into before the chapel.
	_setts(rect, o, Rect2(LANE_X - 1.6, -43.4, 3.2, 20.2), func(p: Vector2) -> float: return 1.6 - absf(p.x - LANE_X))
	_setts(rect, o, Rect2(LANE_X - 6.0, -47.0, 12.0, 3.6), func(p: Vector2) -> float: return minf(6.4 - absf(p.x - LANE_X), 2.4 - 0.2 * absf(p.x - LANE_X)))
	# Flags down the lane behind, one at a time.
	_setts(rect, o, Rect2(356.7, -45.0, 1.3, 18.4), func(_p: Vector2) -> float: return 0.6)
	# The school's gate.
	_setts(rect, o, Rect2(369.8, -37.6, 5.6, 2.6), func(_p: Vector2) -> float: return 0.6)
	# Duckboards down the middle of the fields: the ground under cloth is always wet.
	for k in (25 if Kit.dressed() else 0):
		var p := Vector2(449.1 + 0.05 * sin(k * 2.3), -36.4 - 0.66 * k)
		if rect.has_point(p):
			Toff._box(o, Vector3(p.x, Land.height(p.x, p.y) - 0.06, p.y), Vector3(1.25, 0.12, 0.5), Salt.OAK, 0.05 * sin(k * 4.1), Salt.OAK_LIT.darkened(0.08 * (k % 3)))
	var q: Array = SQUARE
	# Loose flags up the short road into the square.
	_setts(rect, o, Rect2(436.6, -30.4, 7.4, 6.6), func(p: Vector2) -> float: return 1.5 - p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(437.4, -23.7), Vector2(443.5, -31.0))) if Vector2((p.x - q[0]) / q[2], (p.y - q[1]) / q[3]).length() > 1.0 else -1.0)
	# The market square, round.
	_setts(rect, o, Rect2(q[0] - q[2], q[1] - q[3], q[2] * 2.0, q[3] * 2.0), func(p: Vector2) -> float: return (1.0 - Vector2((p.x - q[0]) / q[2], (p.y - q[1]) / q[3]).length()) * 5.0)


# ---------------------------------------------------------------- Chapel Rise

## A plain hall: a stone foot, white plaster between ink posts, tall narrow windows, and a roof as high again as its walls.
static func _chapel(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var x: float = CHAPEL[0]
	var z: float = CHAPEL[1]
	var w: float = CHAPEL[2]
	var d: float = CHAPEL[3]
	var h: float = CHAPEL[4]
	var y := G + CHAPEL_FLOOR
	var low := minf(Land.height(x - 6.0, z - 5.0), Land.height(x + 6.0, z - 5.0)) - 0.4
	Toff._box(o, Vector3(x, low, z + 0.4), Vector3(w + 1.6, y - low, d + 2.4), Toff.SLATE, 0.0, Toff.GRIT_LIT)
	chunk.solids.append(Solids.box(x, z + 0.4, 0.0, w + 1.0, d + 1.8, -INF, y))
	Toff._box(o, Vector3(x, G - 0.2, z + d * 0.5 + 1.9), Vector3(4.6, 0.36, 0.7), Toff.SLATE, 0.0, Toff.GRIT_LIT)
	chunk.solids.append(Solids.box(x, z, 0.0, w, d, -INF, y + h, 5.0))
	Salt._walls(o, x - w * 0.5, x + w * 0.5, z - d * 0.5, z + d * 0.5, y - 0.1, y + 1.15, 70)
	for side in 4:
		var long := side % 2 == 0
		var l := w if long else d
		var f := _at(Salt._on(side, x, y, z), 0, 0, (d if long else w) * 0.5 - 0.06)
		var mid := f * Vector3(0, h * 0.5, -3)
		Toff._quad(o, f * Vector3(-l * 0.5, 1.15, 0), f * Vector3(l * 0.5, 1.15, 0), f * Vector3(l * 0.5, h, 0), f * Vector3(-l * 0.5, h, 0), f.basis.z, PLASTER, mid)
		var bays := 6 if long else 4
		for i in bays + 1:
			Toff._block(o, _at(f, clampf(-l * 0.5 + l * i / bays, -l * 0.5 + 0.1, l * 0.5 - 0.1), 1.1, 0.02), 0.2, h - 1.1, 0.2, Toff.INK)
		for e in [[1.1, 0.18], [h - 0.75, 0.14], [h - 0.2, 0.26]]:
			Toff._block(o, _at(f, 0, e[0], 0.03), l + 0.1, e[1], 0.2, Toff.INK)
		for i in bays:
			var wx := -l * 0.5 + l * (i + 0.5) / bays
			if side == 0 and i in [2, 3]:
				continue
			Salt._window(o, lamps, _at(f, wx, 1.45, 0.02), 0.72, h - 2.5, (i + side) % 3 != 1)
	# The door under its porch, a cloth across the top of it with the shuttle on.
	var face := z + d * 0.5
	Toff._box(o, Vector3(x, y, face), Vector3(3.0, 3.1, 0.3), Toff.INK)
	for s in [-1.0, 1.0]:
		Toff._box(o, Vector3(x + 0.68 * s, y, face + 0.1), Vector3(1.26, 2.75, 0.2), Salt.OAK)
		for k in 3:
			Toff._box(o, Vector3(x + 0.68 * s, y + 0.35 + 0.95 * k, face + 0.16), Vector3(1.26, 0.12, 0.16), Toff.INK)
		Toff._box(o, Vector3(x + 2.0 * s, G - 0.1, face + 1.35), Vector3(0.24, 3.5, 0.24), Toff.INK)
		Toff._box(o, Vector3(x + 2.0 * s, G - 0.1, face + 1.35), Vector3(0.44, 0.75, 0.44), Toff.SLATE, 0.0, Toff.GRIT_LIT)
		chunk.obstacles.append(Vector3(x + 2.0 * s, face + 1.35, 0.16))
		Toff._bar(o, Vector3(x + 2.0 * s, G + 3.2, face - 0.2), Vector3(x + 2.0 * s, G + 3.2, face + 1.7), 0.2, Toff.INK)
		Salt._lantern(o, lamps, Vector3(x + 2.5 * s, G + 2.2, face + 1.4), 0.2)
	Toff._bar(o, Vector3(x - 2.6, G + 3.2, face + 1.35), Vector3(x + 2.6, G + 3.2, face + 1.35), 0.24, Toff.INK)
	for k in 4:
		var cx := x - 1.35 + 0.9 * k
		_cloth(o, Vector3(cx - 0.42, G + 3.2, face + 1.35), Vector3(cx + 0.42, G + 3.2, face + 1.35), 0.95 + 0.05 * (k % 2), Vector3.BACK, 0.12, 0.03, Toff.INDIGO.lightened(0.08), k)
	_shuttle(o, Vector3(x, G + 2.78, face + 1.46), Vector3.RIGHT, 1.0, Toff.PAPER)
	Salt._tiles(o, x, G + 3.4, face + 0.75, 6.2, 3.6, 1.7, 3.2)
	# The great roof, a lower skirt before it to break its height, and the brass shuttle on the ridge.
	Salt._tiles(o, x, y + h - 0.15, z, w + 3.2, d + 3.4, 5.4, 6.2)
	if fine:
		Salt._ribs(o, x, y + h - 0.15, z, w + 3.2, d + 3.4, 5.4, 6.2, 1.0)
		Salt._ribs(o, x, G + 3.4, face + 0.75, 6.2, 3.6, 1.7, 3.2, 0.8)
		for s in [-1.0, 1.0]:
			# Horns on the ridge's ends.
			Toff._bar(o, Vector3(x + 3.1 * s, y + h + 5.2, z), Vector3(x + 3.75 * s, y + h + 6.15, z), 0.2, Color("#5A6896"))
	var top := Vector3(x, y + h + 5.3, z)
	Toff._box(o, top, Vector3(0.7, 0.5, 0.5), Toff.INK)
	Toff._box(o, top + Vector3.UP * 0.5, Vector3(0.14, 0.45, 0.14), Toff.INK)
	_shuttle(o, top + Vector3.UP * 1.05, Vector3.RIGHT, 1.9, Toff.BRASS)
	# What a chapel says about itself, on paper by the door.
	var b := _stand(363.4, -45.6, 12.0)
	for s in [-0.6, 0.6]:
		Toff._block(o, _at(b, s, -0.1, 0), 0.1, 1.95, 0.1, Toff.INK)
	Toff._block(o, _at(b, 0, 0.75, 0.0), 1.2, 0.95, 0.07, PALE_CLOTH.lightened(0.1))
	Toff._block(o, _at(b, 0, 1.8, 0.03), 1.55, 0.1, 0.4, Toff.TILE)
	for k in 4:
		Toff._block(o, _at(b, -0.06 * (k % 2), 0.88 + 0.19 * k, 0.045), 0.9 - 0.2 * (k % 2), 0.055, 0.02, Toff.INK)
	chunk.solids.append(Solids.box(363.4, -45.6, deg_to_rad(12.0), 1.2, 0.1, -INF, G + 1.8))


## A frame for a bell: four leaning posts on a stone foot, a curled roof, the hook and the striking log. No bell.
static func _bell_frame(chunk: Dictionary, o: Array) -> void:
	var x := FRAME.x
	var z := FRAME.y
	var y := G + 0.35
	Toff._box(o, Vector3(x, 0.4, z), Vector3(5.0, G - 0.4 + 0.17, 5.0), Toff.SLATE, 0.0, Toff.GRIT_LIT)
	Toff._box(o, Vector3(x, 0.4, z), Vector3(4.2, y - 0.4, 4.2), Toff.SLATE, 0.0, Salt.PALE_LIT)
	chunk.solids.append(Solids.box(x, z, 0.0, 3.9, 3.9, -INF, y))
	var h := 4.7
	var foot := 1.7
	var head := 1.2
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			var p := Vector3(x + foot * a, y - 0.1, z + foot * b)
			Toff._bar(o, p, Vector3(x + head * a, y + h, z + head * b), 0.34, Salt.OAK)
			Toff._box(o, p, Vector3(0.62, 0.42, 0.62), Toff.SLATE, 0.0, Toff.GRIT_LIT)
			chunk.obstacles.append(Vector3(p.x, p.z, 0.25))
	for e in [[h - 0.35, 1.75, 0.3], [h - 1.45, 1.85, 0.22]]:
		var r: float = e[1]
		var k := lerpf(foot, head, float(e[0]) / h)
		for s in [-1.0, 1.0]:
			Toff._bar(o, Vector3(x - r, y + e[0], z + k * s), Vector3(x + r, y + e[0], z + k * s), e[2], Toff.INK)
			Toff._bar(o, Vector3(x + k * s, y + e[0] + 0.12, z - r), Vector3(x + k * s, y + e[0] + 0.12, z + r), e[2], Toff.INK)
	# The great beam a bell would hang from, and its hook.
	Toff._bar(o, Vector3(x - 1.6, y + h - 0.7, z), Vector3(x + 1.6, y + h - 0.7, z), 0.42, Salt.OAK_LIT)
	var hook := Vector3(x, y + h - 0.95, z)
	var last := hook
	for k in 7:
		var a := PI * 0.5 - TAU * 0.68 * k / 6.0
		var p := hook + Vector3(cos(a) * 0.26, -0.42 + sin(a) * 0.26, 0)
		Toff._bar(o, last, p, 0.11, Toff.INK)
		last = p
	if not (Kit.dressed() and Quests.cond("quest:city_bell")):  # no bell yet: a tag that says so
		Toff._bar(o, last, last + Vector3(0.0, -0.5, 0), 0.03, Toff.PAPER)
		Toff._box(o, last + Vector3(0, -1.1, 0), Vector3(0.4, 0.6, 0.03), Toff.PAPER, 0.3)
		Toff._box(o, last + Vector3(0, -0.92, 0), Vector3(0.24, 0.06, 0.05), Toff.INK, 0.3)
		Toff._box(o, last + Vector3(0, -0.74, 0), Vector3(0.24, 0.06, 0.05), Toff.INK, 0.3)
	# The log that strikes it, on two ropes, with nothing to strike until city_bell is done (land/gags.gd hangs the bell).
	var log_y := y + 1.75
	for s in [-0.55, 0.55]:
		Toff._bar(o, Vector3(x + 1.55 + s, log_y, z + 0.0), Vector3(x + 1.55 + s * 0.8, y + h - 1.35, z), 0.05, STRAW)
	Toff._bar(o, Vector3(x + 0.7, log_y, z), Vector3(x + 2.65, log_y, z), 0.26, Salt.OAK_LIT)
	Toff._bar(o, Vector3(x + 0.65, log_y, z), Vector3(x + 0.85, log_y, z), 0.3, Toff.INK)
	Salt._tiles(o, x, y + h, z, 6.4, 6.0, 2.5, 1.7)
	if Kit.dressed():
		Salt._ribs(o, x, y + h, z, 6.4, 6.0, 2.5, 1.7, 0.8)
		for k in 3:
			# Somebody has been keeping the stones swept.
			Toff._bar(o, Vector3(x - 2.0, y - 0.1, z + 2.06), Vector3(x - 1.55 + 0.02 * k, y + 1.5, z + 1.75), 0.05, Salt.OAK_LIT)
		Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(x - 2.02, y - 0.3, z + 2.08)), 0.34, 0.42, 0.16, STRAW, 0.4)


static func _school(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var x: float = SCHOOL[0]
	var z: float = SCHOOL[1]
	var w: float = SCHOOL[2]
	var d: float = SCHOOL[3]
	var h: float = SCHOOL[4]
	var face := z + d * 0.5
	Salt._walls(o, x - w * 0.5, x + w * 0.5, z - d * 0.5, face, 0.5, G + h, 80)
	chunk.solids.append(Solids.box(x, z, 0.0, w, d, -INF, G + h, 2.8))
	for i in 3:
		Salt._window(o, lamps, Salt._on(0, x + [-0.5, 1.25, 3.0][i], G + 1.2, face), 1.25, 1.35, i != 1)
		Salt._window(o, lamps, Salt._on(2, x - 2.6 + 2.6 * i, G + 1.2, z - d * 0.5), 1.1, 1.3, i == 1)
	for side in [1, 3]:
		Salt._window(o, lamps, Salt._on(side, x + (w if side == 1 else -w) * 0.5, G + 1.2, z), 1.2, 1.35, side == 3)
	# The door, its step and its hood.
	var dx := x - 2.7
	Toff._box(o, Vector3(dx, G - 0.1, face), Vector3(1.5, 2.6, 0.24), Toff.INK)
	Toff._box(o, Vector3(dx, G, face + 0.08), Vector3(1.14, 2.25, 0.2), Toff.INDIGO.lightened(0.1))
	Toff._box(o, Vector3(dx, G - 0.2, face + 0.5), Vector3(1.9, 0.36, 0.9), Toff.SLATE, 0.0, Toff.GRIT_LIT)
	Salt._tiles(o, dx, G + 2.75, face + 0.45, 2.8, 1.7, 0.7, 1.2)
	Salt._lantern(o, lamps, Vector3(dx + 1.05, G + 2.0, face + 0.45), 0.17)
	Toff._bar(o, Vector3(dx + 1.05, G + 2.55, face), Vector3(dx + 1.05, G + 2.55, face + 0.6), 0.07, Toff.INK)
	Salt._tiles(o, x, G + h - 0.1, z, w + 2.0, d + 2.2, 3.0, 4.4)
	if fine:
		Salt._ribs(o, x, G + h - 0.1, z, w + 2.0, d + 2.2, 3.0, 4.4, 0.9)
	Toff._box(o, Vector3(x + 2.5, G + h + 1.0, z - 0.9), Vector3(0.8, 2.7, 0.7), Toff.SLATE, 0.0, Toff.INK)
	Toff._box(o, Vector3(x + 2.5, G + h + 3.5, z - 0.9), Vector3(1.05, 0.2, 0.95), Salt.PALE_LIT)
	# The slate by the door, on its easel: a sum, set by Miss Pegg and answered by the class.
	var b := Transform3D(Basis(Vector3.UP, -0.12) * Basis(Vector3.RIGHT, -0.14), Vector3(dx - 0.35, G, face + 1.75)) * Transform3D(Basis.IDENTITY, Vector3(-1.05, 0, 0))
	for s in [-0.55, 0.55]:
		Toff._block(o, _at(b, s, -0.1, 0), 0.09, 1.75, 0.09, Salt.OAK)
	Toff._bar(o, b * Vector3(0, 1.4, -0.05), b * Vector3(0, -0.1, -0.85), 0.08, Salt.OAK)
	Toff._block(o, _at(b, 0, 0.55, 0.03), 1.5, 1.05, 0.08, Salt.OAK_LIT)
	Toff._block(o, _at(b, 0, 0.62, 0.06), 1.34, 0.91, 0.07, Color("#262B3A"))
	var chalk := func(a: Vector2, c: Vector2) -> void: Toff._bar(o, b * Vector3(a.x, a.y, 0.105), b * Vector3(c.x, c.y, 0.105), 0.045, CHALK)
	for l in [[-0.52, 0.95, -0.52, 1.3], [-0.38, 1.12, -0.2, 1.12], [-0.29, 1.03, -0.29, 1.21], [-0.06, 0.95, -0.06, 1.3], [0.08, 1.07, 0.24, 1.07], [0.08, 1.17, 0.24, 1.17],
			[0.36, 1.3, 0.54, 1.3], [0.54, 1.3, 0.54, 0.95], [0.38, 1.13, 0.54, 1.13], [0.36, 0.95, 0.54, 0.95], [-0.5, 0.76, 0.1, 0.78]]:
		chalk.call(Vector2(l[0], l[1]), Vector2(l[2], l[3]))
	chunk.obstacles.append(Vector3(dx - 1.4, face + 1.6, 0.35))
	# The falling lesson: a ladder up to the eaves and a heap of straw under them.
	var lx := x + 3.1
	for s in [-0.24, 0.24]:
		Toff._bar(o, Vector3(lx + s, G - 0.1, face + 1.35), Vector3(lx + s, G + h + 0.7, face + 0.85), 0.08, Salt.OAK_LIT)
	for k in 9:
		var t := (k + 0.7) / 9.6
		Toff._bar(o, Vector3(lx - 0.24, G + (h + 0.7) * t, face + 1.35 - 0.5 * t), Vector3(lx + 0.24, G + (h + 0.7) * t, face + 1.35 - 0.5 * t), 0.06, Salt.OAK)
	chunk.obstacles.append(Vector3(lx, face + 1.1, 0.3))
	Toff._lathe(o, Vector3(x + 1.2, G - 0.1, face + 1.75), [[1.15, 0.0], [1.05, 0.35], [0.6, 0.72], [0.0, 0.85]], 10 if fine else 6, [STRAW.darkened(0.15), STRAW, STRAW.lightened(0.12)], 0.8)
	chunk.solids.append(Solids.boulder(x + 1.2, face + 1.75, 0.75, G, 0.7))
	if fine:
		# A small dent in it, the shape of a pupil.
		Toff._box(o, Vector3(x + 1.2, G + 0.7, face + 1.8), Vector3(0.24, 0.06, 0.62), STRAW.darkened(0.4), 0.5)
		Toff._box(o, Vector3(x + 1.2, G + 0.69, face + 1.75), Vector3(0.7, 0.06, 0.18), STRAW.darkened(0.4), 0.5)


## The school's yard: a low wall with tiles on it, gate posts with lanterns, squares chalked on the ground, a straw man.
static func _yard(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	for i in YARD.size():
		var a: Vector2 = YARD[i][0]
		var b: Vector2 = YARD[i][1]
		var n := maxi(1, int(round(a.distance_to(b) / 2.4)))
		var along := (b - a).normalized()
		var yaw := atan2(-along.y, along.x)
		var step := a.distance_to(b) / n
		if i in [1, 2, 3] and rect.has_point(b):
			# A stub post where two lengths meet, over the ends of their caps.
			Toff._box(o, Vector3(b.x, G - 0.5, b.y), Vector3(0.56, YARD_H + 0.72, 0.56), Toff.SLATE)
			Toff._lathe(o, Vector3(b.x, G + YARD_H + 0.2, b.y), [[0.6, 0.0], [0.24, 0.2], [0.0, 0.42]], 6, [Toff.TILE, Color("#5A6896")])
		for k in n:
			var c := a + along * step * (k + 0.5)
			if not rect.has_point(c):
				continue
			var f := Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, G, c.y))
			var tone := Salt.PALE.lerp(Toff.SLATE, 0.25 * ((i + k) % 3))
			Toff._block(o, _at(f, 0, -0.5, 0), step + 0.02, YARD_H + 0.35, 0.4, tone)
			if fine:
				for q in [[-0.26, 0.12, 0.34], [0.2, 0.42, 0.26], [-0.1, 0.7, 0.2]]:
					Toff._block(o, _at(f, step * (q[0] + 0.08 * ((i + k) % 3)), q[1], 0), step * q[2], 0.2, 0.43, tone.darkened(0.1))
			# Its cap: tiles sloping off a ridge either way, a line of them raised every so often.
			Toff._block(o, _at(f, 0, YARD_H - 0.2, 0), step + 0.04, 0.09, 0.8, Toff.TILE.darkened(0.25))
			for s in [-1.0, 1.0]:
				Toff._quad(o, f * Vector3(-step * 0.5, YARD_H - 0.11, 0.4 * s), f * Vector3(step * 0.5, YARD_H - 0.11, 0.4 * s), f * Vector3(step * 0.5, YARD_H + 0.14, 0), f * Vector3(-step * 0.5, YARD_H + 0.14, 0), f.basis * Vector3(0, 1, s), Toff.TILE, f * Vector3(0, YARD_H - 0.4, 0))
				for t in (3 if fine else 0):
					var u := step * ((t + 0.5) / 3.0 - 0.5)
					Toff._bar(o, f * Vector3(u, YARD_H - 0.09, 0.42 * s), f * Vector3(u, YARD_H + 0.15, 0.04 * s), 0.09, Color("#4A5680"))
			Toff._block(o, _at(f, 0, YARD_H + 0.1, 0), step + 0.04, 0.12, 0.24, Color("#5A6896"))
			chunk.solids.append(Solids.box(c.x, c.y, yaw, step, 0.36, -INF, G + YARD_H))
	for p in [Vector2(372.4, -38.6), Vector2(372.4, -34.0)]:
		if rect.has_point(p):
			Toff._box(o, Vector3(p.x, G - 0.3, p.y), Vector3(0.6, 2.2, 0.6), Toff.SLATE, 0.0, Toff.GRIT_LIT)
			Toff._box(o, Vector3(p.x, G + 1.9, p.y), Vector3(0.8, 0.14, 0.8), Salt.PALE_LIT)
			Salt._lantern(o, lamps, Vector3(p.x, G + 2.1, p.y), 0.2)
			Toff._lathe(o, Vector3(p.x, G + 2.55, p.y), [[0.44, 0.0], [0.18, 0.16], [0.0, 0.36]], 6, [Toff.TILE, Color("#5A6896")])
			chunk.obstacles.append(Vector3(p.x, p.y, 0.3))
	if rect.has_point(Vector2(379, -33)):
		# Hopscotch, and the straw man they practise on.
		if fine:
			for q in [[376.4, -32.3, 5.4, 2.3, 0.05], [376.0, -32.0, 3.9, 2.7, -0.12], [374.6, -36.2, 3.4, 3.0, 0.2], [376.8, -37.6, 4.2, 2.2, -0.08]]:
				Toff._box(o, Vector3(q[0], Land.height(q[0], q[1]) - 0.08, q[1]), Vector3(q[2], 0.1 + 0.002 * float(q[2]), q[3]), Salt.EARTH, q[4])
			for q in [[0.0, 0.0], [0.0, 0.72], [-0.37, 1.44], [0.37, 1.44], [0.0, 2.16], [-0.37, 2.88], [0.37, 2.88]]:
				var c := Vector3(375.0 + q[1], G + 0.022, -32.6 + q[0])
				Toff._box(o, c, Vector3(0.68, 0.02, 0.68), CHALK)
				Toff._box(o, c, Vector3(0.56, 0.028, 0.56), Salt.EARTH)
		var m := _stand(380.2, -35.6, -70.0)
		Toff._block(o, _at(m, 0, -0.2, 0), 0.14, 1.9, 0.14, Salt.OAK)
		Toff._block(o, _at(m, 0, 0.7, 0), 0.42, 0.72, 0.32, STRAW, 0.9)
		Toff._bar(o, m * Vector3(-0.75, 1.3, 0), m * Vector3(0.75, 1.3, 0), 0.16, STRAW.darkened(0.12))
		Toff._lathe(o, m * Vector3(0, 1.45, 0), [[0.1, 0.0], [0.2, 0.1], [0.2, 0.28], [0.0, 0.42]], 7, [STRAW.lightened(0.1)])
		Toff._lathe(o, m * Vector3(0, 1.72, 0), [[0.32, 0.0], [0.3, 0.05], [0.2, 0.1], [0.0, 0.16]], 8, [Toff.INDIGO])
		Toff._block(o, _at(m, 0, 0.95, 0.01), 0.46, 0.1, 0.36, Toff.INDIGO)
		chunk.obstacles.append(Vector3(380.2, -35.6, 0.35))


## Two short rows stepping north, each house its own height; washing between them.
static func _rows(ow: Node3D, chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	for row in ROWS:
		var front: float = row[0]
		var x := front - ROW_D * 0.5
		for i in (row[2] as Array).size():
			var z: float = row[1] - ROW_W * (i + 0.5)
			if not rect.has_point(Vector2(x, z)):
				continue
			var k: Array = row[2][i]
			var foot := G - 0.3
			var at := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, foot, z))
			if fine:
				Kit.town().draw(ow.terrain, "town_row_timber", at * Transform3D(Basis.from_scale(Vector3(ROW_W / 4.0, (k[0] + k[1]) / 7.8, ROW_D / 6.0)), Vector3.ZERO))
			else:
				ow.places._home(at, ROW_W + 0.02, k[0], ROW_D, k[1], -ROW_W * 0.22, i == 1)
			var low := INF
			for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
				low = minf(low, Land.height(x + c.x * ROW_D, z + c.y * ROW_W))
			if low < G - 0.2:
				Toff._box(o, Vector3(x, low - 0.4, z), Vector3(ROW_D + 0.06, G + 0.1 - low + 0.4, ROW_W + 0.02), Toff.SLATE, 0.0, Salt.PALE)
			chunk.solids.append(Solids.box(x, z, PI * 0.5, ROW_W, ROW_D, -INF, foot + k[0], k[1]))
			Salt._lantern(o, lamps, Vector3(front + 0.42, G + 2.2, z - ROW_W * 0.5), 0.17)
			Toff._box(o, Vector3(front + 0.22, G + 2.68, z - ROW_W * 0.5), Vector3(0.6, 0.07, 0.07), Toff.INK)
	for i in LINES.size():
		if rect.has_point(Vector2(357.3, LINES[i][0])):
			_washing(o, Vector3(ROWS[1][0], G + LINES[i][1], LINES[i][0]), Vector3(ROWS[0][0] - ROW_D, G + LINES[i][1], LINES[i][0]), i)


## Washing on a line over people's heads: sheets and shirts, nothing red.
static func _washing(o: Array, from: Vector3, to: Vector3, seed_: int) -> void:
	var sag := func(t: float) -> Vector3: return from.lerp(to, t) - Vector3.UP * (0.9 * t * (1.0 - t))
	for i in 6:
		Toff._bar(o, sag.call(i / 6.0), sag.call((i + 1) / 6.0), 0.04, Toff.INK)
	for e in [from, to]:
		Toff._box(o, e - Vector3.UP * 0.12, Vector3(0.24, 0.24, 0.12), Toff.INK)
	var tones := [PALE_CLOTH, Toff.SLATE.lightened(0.1), PALE_CLOTH.darkened(0.08), Toff.INDIGO.lightened(0.18), Toff.PINE]
	for i in 4:
		var t := (i + 0.24) / 4.3
		_cloth(o, sag.call(t), sag.call(t + 0.16), 0.75 + 0.35 * absf(sin(i * 2.3 + seed_)), Vector3.BACK, 0.18, 0.05, tones[(i + seed_ * 2) % 5], i + seed_ * 3.0)


# ---------------------------------------------------------------- Tenter Fields

## The market cross: a carved stone cross on three steps, each a stride up.
static func _cross(chunk: Dictionary, o: Array) -> void:
	var at := Toff._at(CROSS.x, CROSS.y)
	var fine: bool = Kit.dressed()
	for k in 3:
		var r: float = [2.05, 1.55, 1.08][k]
		var y: float = 0.32 * (k + 1)
		Toff._lathe(o, at - Vector3.UP * 0.4, [[r, 0.0], [r, y + 0.3], [r + 0.08, y + 0.32], [r + 0.08, y + 0.4], [0.0, y + 0.4]], 8, [Toff.SLATE.darkened(0.08 * k), Toff.GRIT_LIT, Toff.GRIT_LIT, Salt.PALE_LIT.darkened(0.1 * (2 - k))])
		chunk.solids.append([at.x, at.z, 1.0, 0.0, r + Solids.BODY, 0.0, -INF, at.y + y, 0.0, r + Solids.BODY])
	Toff._cross(o, at + Vector3.UP * 0.96, 4.6)
	chunk.obstacles.append(Vector3(at.x, at.z, 0.55))
	if fine:
		# Flowers left, a dropped bobbin, and a bowl for coppers.
		Toff._lathe(o, at + Vector3(0.75, 0.96, 0.75), [[0.1, 0.0], [0.17, 0.09], [0.14, 0.1], [0.0, 0.05]], 8, [Toff.SLATE, Toff.INK])


## A stall: a counter under a sloped cloth awning on four posts. `what`: 0 bolts of cloth, 1 the baker's, 2 pots.
static func _stall(chunk: Dictionary, o: Array, lamps: Array, s: Array) -> void:
	var fine: bool = Kit.dressed()
	var f := _stand(s[0], s[1], s[2])
	var w := 3.0
	var tones: Array = [[Toff.INDIGO.lightened(0.06), PALE_CLOTH], [Toff.SLATE, PALE_CLOTH.darkened(0.06)], [Toff.INDIGO, Toff.SLATE.lightened(0.12)]][s[4]]
	Toff._block(o, _at(f, 0, -0.2, 0.3), w - 0.3, 1.1, 0.8, Salt.OAK, 1.0, Salt.OAK_LIT)
	Toff._block(o, _at(f, 0, 0.86, 0.3), w, 0.1, 1.0, Salt.OAK_LIT)
	for x in [-1.0, 1.0]:
		for z in [-0.85, 0.85]:
			var high := 2.86 if z < 0.0 else 2.4
			Toff._block(o, _at(f, x * (w * 0.5 + 0.05), -0.2, z), 0.13, high + 0.2, 0.13, Toff.INK)
			var p := f * Vector3(x * (w * 0.5 + 0.05), 0, z)
			chunk.obstacles.append(Vector3(p.x, p.z, 0.1))
	chunk.solids.append(Solids.box(s[0] + f.basis.z.x * 0.3, s[1] + f.basis.z.z * 0.3, deg_to_rad(s[2]), w, 0.9, -INF, f.origin.y + 0.95))
	# The awning in strips, sagging between back and front, with a fringe that hangs.
	var n := 7 if fine else 4
	for i in n:
		var x0 := -w * 0.5 - 0.3 + (w + 0.6) * i / n
		var x1 := x0 + (w + 0.6) / n
		var col: Color = tones[i % 2]
		var pts := [[-1.15, 3.05], [-0.1, 2.68], [1.3, 2.36]]
		for k in 2:
			for up in [-1.0, 1.0]:
				var e := 0.02 * float(up)
				Toff._quad(o, f * Vector3(x0, pts[k][1] + e, pts[k][0]), f * Vector3(x1, pts[k][1] + e, pts[k][0]), f * Vector3(x1, pts[k + 1][1] + e, pts[k + 1][0]), f * Vector3(x0, pts[k + 1][1] + e, pts[k + 1][0]), f.basis * Vector3(0, up, 0.3 * up), col if up > 0.0 else col.darkened(0.25), f * Vector3((x0 + x1) * 0.5, pts[k][1] - up, 0))
		_cloth(o, f * Vector3(x0, 2.36, 1.3), f * Vector3(x1, 2.36, 1.3), 0.34 + 0.05 * (i % 2), f.basis.z, 0.05, 0.0, col, i)
	Salt._lantern(o, lamps, f * Vector3(w * 0.5 - 0.2, 1.75, 1.0), 0.16)
	Toff._bar(o, f * Vector3(w * 0.5 - 0.2, 2.1, 1.0), f * Vector3(w * 0.5 - 0.2, 2.45, 1.0), 0.03, Toff.INK)
	var top := _at(f, 0, 0.96, 0.3)
	match int(s[3]):
		0:
			# Bolts lying in a stack and three stood on end behind.
			for i in 6:
				var c: Color = [Toff.INDIGO.lightened(0.1), Toff.PAPER, Toff.SLATE, Toff.INDIGO.lightened(0.2), Toff.SLATE.lightened(0.15), Toff.INDIGO][i]
				var bx := -1.0 + 0.42 * (i % 4) + 0.2 * (i / 4)
				Toff._bar(o, top * Vector3(bx, 0.17 + 0.3 * (i / 4), -0.35), top * Vector3(bx, 0.17 + 0.3 * (i / 4), 0.42), 0.32, c)
				Toff._bar(o, top * Vector3(bx, 0.17 + 0.3 * (i / 4), -0.4), top * Vector3(bx, 0.17 + 0.3 * (i / 4), 0.47), 0.08, Salt.OAK)
			for i in 3:
				Toff._block(o, _at(top, 0.78 + 0.28 * i, 0, -0.1 + 0.12 * (i % 2)), 0.24, 0.85 + 0.12 * i, 0.24, [Toff.PAPER, Toff.INDIGO.lightened(0.12), Toff.SLATE][i])
		1:
			for i in 9:
				Toff._lathe(o, top * Vector3(-1.1 + 0.36 * (i % 5) + 0.18 * (i / 5), 0.0, -0.15 + 0.38 * (i / 5)), [[0.15, 0.0], [0.19, 0.08], [0.11, 0.17], [0.0, 0.19]], 7, [STRAW.darkened(0.2), STRAW, STRAW.lightened(0.15)])
			Toff._block(o, _at(top, 0.95, 0, 0), 0.62, 0.1, 0.62, Toff.PAPER)
			Toff._lathe(o, top * Vector3(0.95, 0.1, 0), [[0.24, 0.0], [0.26, 0.2], [0.16, 0.34], [0.0, 0.4]], 9, [STRAW.darkened(0.3), STRAW, STRAW.lightened(0.1)])
		_:
			for i in 5:
				var r := 0.15 + 0.05 * (i % 3)
				Toff._lathe(o, top * Vector3(-1.1 + 0.54 * i, 0.0, 0.1 - 0.16 * (i % 2)), [[r * 0.7, 0.0], [r, r], [r * 0.9, r * 2.0], [r * 0.5, r * 2.5], [r * 0.62, r * 2.8], [0.0, r * 2.5]], 8, [[Toff.SLATE, Toff.INDIGO, Toff.PAPER.darkened(0.1)][i % 3]])


## One run of tenter frames along z at `x`: posts, a top and a bottom rail, and the cloth stretched between them on its hooks.
static func _tenter(chunk: Dictionary, o: Array, x: float, z0: float, z1: float, seed_: int) -> void:
	var fine: bool = Kit.dressed()
	var bays := 2
	var step := (z1 - z0) / bays
	var tones := [Toff.INDIGO.lightened(0.1), PALE_CLOTH, Toff.SLATE, Toff.INDIGO.lightened(0.22), PALE_CLOTH.darkened(0.07), Toff.INDIGO.lightened(0.04), Toff.SLATE.lightened(0.14), Toff.INDIGO.lightened(0.14)]
	for i in bays + 1:
		var z := z0 + step * i
		var p := Toff._at(x, z)
		Toff._box(o, p - Vector3.UP * 0.3, Vector3(0.17, FRAME_H + 0.55, 0.17), Salt.OAK)
		Toff._block(o, Transform3D(Basis.IDENTITY, p + Vector3.UP * (FRAME_H + 0.25)), 0.26, 0.1, 0.26, Toff.INK, 0.5)
		if i != 1:
			# A stay to each end post, along the run so that it is in nobody's way.
			var in_ := signf(step) * (1.0 if i == 0 else -1.0)
			Toff._bar(o, p + Vector3(0, 0.35, 0.95 * in_), p + Vector3(0, 1.4, 0.05 * in_), 0.1, Salt.OAK_LIT)
		chunk.obstacles.append(Vector3(x, z, 0.12))
	var g := Toff._at(x, (z0 + z1) * 0.5)
	for y in [0.38, FRAME_H]:
		Toff._bar(o, Vector3(x, g.y + y, z0 - 0.3 * signf(step)), Vector3(x, g.y + y, z1 + 0.3 * signf(step)), 0.12, Salt.OAK_LIT)
	for i in bays:
		var a := Vector3(x, g.y + FRAME_H - 0.12, z0 + step * (i + 0.05))
		var b := Vector3(x, g.y + FRAME_H - 0.12, z0 + step * (i + 0.95))
		var col: Color = tones[(seed_ * 3 + (i if seed_ % 3 == 0 else 0)) % tones.size()]
		if seed_ == 5 and i == 1:
			# One frame stands empty but for a scrap: cloth goes missing off these at night.
			_cloth(o, b, b + Vector3(0, 0, -0.5 * signf(step)), 0.9, Vector3.RIGHT, 0.25, 0.02, col, 2.0)
			continue
		_cloth(o, a, b, FRAME_H - 0.62, Vector3.RIGHT, 0.0, 0.1 * (1.0 if (seed_ + i) % 2 else -1.0), col, seed_ + i * 1.7)
		if fine:
			var pale := col.get_luminance() > 0.3 and col.r > col.b
			if pale or seed_ % 2 == 0:
				_resist(o, a, b, FRAME_H - 0.62, 0.1 * (1.0 if (seed_ + i) % 2 else -1.0), seed_ + i * 1.7, Toff.INDIGO.lightened(0.12) if pale else PALE_CLOTH)
			for k in 2:
				# What dripped off it on the grass.
				var g0 := a.lerp(b, 0.28 + 0.4 * k)
				Toff._lathe(o, Vector3(x + 0.12, Land.height(x, g0.z) + 0.015, g0.z), [[0.3 + 0.12 * k, 0.0], [0.0, 0.006]], 9, [(Toff.SLATE if pale else col).darkened(0.25)], 1.5)
			for k in 8:
				var q := a.lerp(b, (k + 0.5) / 8.0)
				Toff._box(o, q - Vector3.UP * 0.05, Vector3(0.07, 0.2, 0.035), Toff.INK)
				Toff._box(o, q - Vector3.UP * (FRAME_H - 0.5), Vector3(0.07, 0.2, 0.035), Toff.INK)
	chunk.solids.append(Solids.box(x, (z0 + z1) * 0.5, 0.0, 0.1, absf(z1 - z0), -INF, g.y + FRAME_H + 0.05))


## A pattern tied into the cloth before it was dyed: two lines of lozenges (dark ones printed on pale cloth), on both faces.
static func _resist(o: Array, a: Vector3, b: Vector3, h: float, slack: float, seed_: float, tint: Color) -> void:
	for k in 8:
		for line in 2:
			var r := 0.11 - 0.025 * line
			for s in [-1.0, 1.0]:
				var q: Array = []
				for e in [[0.0, -1.3], [1.0, 0.0], [0.0, 1.3], [-1.0, 0.0]]:
					q.append(_hang(a, b, h, Vector3.RIGHT, 0.0, slack, seed_, (k + 0.6 + 0.5 * line) / 9.0 + r * e[0] / a.distance_to(b), 0.3 + 0.24 * line + r * e[1] / h) + Vector3(0.05 * s, 0, 0))
				Toff._quad(o, q[0], q[1], q[2], q[3], Vector3(s, 0, 0), tint, (q[0] as Vector3) - Vector3(s, 0, 0))


## The tall frame across the fields' far end: long lengths hung to drip, taller than a house. One of them is red.
static func _tall(chunk: Dictionary, o: Array) -> void:
	var fine: bool = Kit.dressed()
	var z: float = TALL[2]
	var n: int = TALL[4]
	var h: float = TALL[3]
	var y := G + h
	var step: float = (TALL[1] - TALL[0]) / (n - 1)
	for i in n:
		var x: float = TALL[0] + step * i
		var p := Toff._at(x, z)
		Toff._bar(o, p - Vector3.UP * 0.3, Vector3(x, y + 0.5, z), 0.26, Salt.OAK)
		Toff._block(o, Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.2), 0.6, 0.75, 0.6, Toff.SLATE, 0.8, Toff.GRIT_LIT)
		Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(x, y + 0.5, z)), 0.42, 0.16, 0.42, Toff.INK, 0.6)
		Toff._bar(o, p + Vector3(0, 0.1, -1.3), p + Vector3(0, 2.6, -0.05), 0.14, Salt.OAK_LIT)
		chunk.obstacles.append(Vector3(x, z, 0.28))
		chunk.obstacles.append(Vector3(x, z - 1.2, 0.12))
		if i < n - 1:
			# The top rail in two halves, rising to the posts as a lintel does.
			var mid := Vector3(x + step * 0.5, y - 0.12, z)
			for e in [x, x + step]:
				Toff._bar(o, mid, Vector3(e, y + 0.1, z), 0.17, Toff.INK)
	for e in [[TALL[0], -1.0], [TALL[1], 1.0]]:
		Toff._bar(o, Vector3(e[0], y + 0.1, z), Vector3(e[0] + 0.9 * e[1], y + 0.42, z), 0.17, Toff.INK)
	var tones := [Toff.INDIGO.lightened(0.12), PALE_CLOTH, Toff.SLATE, Toff.INDIGO.lightened(0.04), Toff.RED.darkened(0.22), PALE_CLOTH.darkened(0.05), Toff.SLATE.lightened(0.12), Toff.INDIGO.lightened(0.2), PALE_CLOTH]
	for i in tones.size():
		var x: float = TALL[0] + step * (i / 3) + step * (0.23 + 0.27 * (i % 3))
		var l: float = h - 0.75 - 0.5 * absf(sin(i * 1.9))
		_cloth(o, Vector3(x - 0.44, y - 0.08, z), Vector3(x + 0.44, y - 0.08, z), l, Vector3.BACK, 0.45 + 0.2 * sin(i * 2.2), 0.12, tones[i], i)
		if fine:
			# What dripped off it.
			Toff._lathe(o, Vector3(x, Land.height(x, z + 0.4) + 0.015, z + 0.4), [[0.42 + 0.1 * (i % 2), 0.0], [0.0, 0.006]], 9, [(tones[i] as Color).darkened(0.25)], 0.6)


## A dyer's shed: planks on three sides, open in front under a curled roof with a vent along its ridge; skeins hung to dry.
static func _shed(chunk: Dictionary, o: Array, lamps: Array, s: Array, seed_: int) -> void:
	var fine: bool = Kit.dressed()
	var w: float = s[3]
	var d: float = s[4]
	var h: float = s[5]
	var yaw := deg_to_rad(s[2])
	var low := INF
	var high := -INF
	var f := _stand(s[0], s[1], s[2])
	for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		var q := f * Vector3(c.x * w, 0, c.y * d)
		low = minf(low, Land.height(q.x, q.z))
		high = maxf(high, Land.height(q.x, q.z))
	f.origin.y = high
	var y := f.origin.y
	var tone := Salt.OAK.lerp(Toff.INK, 0.3)
	# Its floor and foot: stone, to the lowest corner of the ground.
	Toff._block(o, _at(f, 0, low - y - 0.4, 0), w + 0.3, y - low + 0.5, d + 0.3, Toff.SLATE, 1.0, Salt.EARTH)
	# Walls of upright planks.
	for side in [[0.0, -d * 0.5, w, 0.0], [-w * 0.5, 0.0, d, PI * 0.5], [w * 0.5, 0.0, d, PI * 0.5]]:
		var g := f * Transform3D(Basis(Vector3.UP, side[3]), Vector3(side[0], 0, side[1]))
		var n := int(round(side[2] / 0.55)) if fine else 1
		for i in n:
			var pw: float = side[2] / n
			Toff._block(o, _at(g, -side[2] * 0.5 + pw * (i + 0.5), 0.0, 0.03 * (i % 2)), pw - 0.03 if fine else pw, h, 0.12, tone.lightened(0.05 * ((i * 2 + seed_) % 3)))
		Toff._block(o, _at(g, 0, h * 0.55, 0), side[2], 0.14, 0.24, Toff.INK)
		var mid: Vector3 = g.origin
		chunk.solids.append(Solids.box(mid.x, mid.z, yaw + side[3], side[2], 0.2, -INF, y + h))
	for x in [-w * 0.5, 0.0, w * 0.5]:
		var p := f * Vector3(x, 0, d * 0.5)
		Toff._block(o, _at(f, x, -0.1, d * 0.5), 0.22, h + 0.1, 0.22, Toff.INK)
		Toff._block(o, _at(f, x, -0.1, d * 0.5), 0.4, 0.45, 0.4, Toff.SLATE)
		chunk.obstacles.append(Vector3(p.x, p.z, 0.15))
	Toff._block(o, _at(f, 0, h - 0.25, d * 0.5), w + 0.5, 0.25, 0.24, Toff.INK)
	Salt._tiles(o, f.origin.x, y + h, f.origin.z, w + 1.6, d + 1.7, 1.7, w - 1.6, yaw)
	if fine:
		var ribs := Toff._new()
		Salt._ribs(ribs, 0, h, 0, w + 1.6, d + 1.7, 1.7, w - 1.6, 0.9)
		Toff._add(o, ribs, f)
	# The vent: a small roof over the big one, steam under it.
	Toff._block(o, _at(f, 0, h + 1.2, 0), w * 0.4, 0.95, 0.9, Toff.INK)
	for k in 5:
		Toff._block(o, _at(f, w * 0.4 * (k - 2) / 5.0, h + 1.5, 0), 0.1, 0.62, 1.0, Salt.OAK_LIT)
	Salt._tiles(o, f.origin.x, y + h + 2.1, f.origin.z, w * 0.4 + 1.1, 2.1, 0.85, w * 0.3, yaw)
	chunk.solids.append(Solids.box(f.origin.x, f.origin.z, yaw, w + 0.6, d + 0.8, y + h - 0.1, y + h + 0.3, 1.4))
	# Skeins and lengths over a pole inside the open front, dripping vat and a shelf at the back.
	Toff._bar(o, f * Vector3(-w * 0.5, h - 0.65, d * 0.5 - 0.5), f * Vector3(w * 0.5, h - 0.65, d * 0.5 - 0.5), 0.08, Salt.OAK_LIT)
	var tones := [Toff.INDIGO.lightened(0.14), Toff.PAPER, Toff.SLATE, Toff.INDIGO.lightened(0.05)]
	var many := int(w / 0.62)
	for i in many:
		if absf(i - (many - 1) * 0.5) < 1.1:
			continue  # the way in
		var x := -w * 0.5 + w * (i + 0.5) / many
		_cloth(o, f * Vector3(x - 0.2, h - 0.65, d * 0.5 - 0.5), f * Vector3(x + 0.2, h - 0.65, d * 0.5 - 0.5), 1.0 + 0.35 * absf(sin(i * 1.7 + seed_)), f.basis.z, 0.05, 0.02, tones[(i + seed_) % 4], i)
	Toff._block(o, _at(f, 0, 0.8, -d * 0.5 + 0.4), w - 0.5, 0.08, 0.5, Salt.OAK_LIT)
	for i in 6:
		Toff._lathe(o, f * Vector3(-w * 0.4 + w * 0.16 * i, 0.88, -d * 0.5 + 0.4), [[0.12, 0.0], [0.17, 0.12], [0.14, 0.3], [0.08, 0.36], [0.0, 0.34]], 7, [tones[(i + seed_) % 4]])
	Salt._lantern(o, lamps, f * Vector3(0.0, h - 0.95, d * 0.5 + 0.35), 0.2)
	Toff._bar(o, f * Vector3(0.0, h - 0.4, d * 0.5), f * Vector3(0.0, h - 0.4, d * 0.5 + 0.45), 0.07, Toff.INK)


## A dye vat: a coopered tub, a pole across it, what it dyes hanging over the edge.
static func _vat(chunk: Dictionary, o: Array, v: Array) -> void:
	var fine: bool = Kit.dressed()
	var at := Toff._at(v[0], v[1])
	var col: Color = v[2]
	Toff._lathe(o, at - Vector3.UP * 0.2, [[0.98, 0.0], [1.1, 0.55], [1.08, 1.2], [0.94, 1.2], [0.9, 1.0]], 16 if fine else 8, [Salt.OAK, Salt.OAK, Salt.OAK_LIT, Salt.OAK.darkened(0.4)])
	Toff._lathe(o, at + Vector3.UP * 0.8, [[0.92, 0.0], [0.0, 0.02]], 16 if fine else 8, [col.lightened(0.14)])
	if fine:
		for y in [0.1, 0.7]:
			Toff._lathe(o, at + Vector3.UP * y, [[1.11, 0.0], [1.15, 0.05], [1.11, 0.12]], 16, [Toff.INK])
		Toff._bar(o, at + Vector3(-1.25, 1.06, 0.2), at + Vector3(1.25, 1.06, -0.1), 0.09, Salt.OAK_LIT)
		_cloth(o, at + Vector3(-0.95, 1.1, 0.2), at + Vector3(-0.35, 1.1, 0.14), 0.32, Vector3.BACK, 0.05, 0.0, col.lightened(0.2), 1.0)
		for k in 5:
			var a := k * 1.31 + float(v[0])
			var u := Vector3(cos(a), 0, sin(a))
			Toff._box(o, at + u * 1.1 + Vector3.UP * (0.36 + 0.2 * absf(sin(k * 2.0))), Vector3(0.15, 0.55, 0.05), col.lightened(0.08), atan2(u.x, u.z))
	chunk.solids.append(Solids.box(v[0], v[1], 0.0, 1.8, 1.8, -INF, at.y + 1.0))


# ---------------------------------------------------------------- lights and small things

static func _dressing(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	for l in LAMPS:
		if rect.has_point(Vector2(l[0], l[1])):
			if fine:
				Salt._prop(o, "lamp", l[0], l[1], l[2])
			else:
				Toff._box(o, Toff._at(l[0], l[1]), Vector3(0.14, 2.3, 0.14), Toff.INK)
				Salt._lantern(o, lamps, Toff._at(l[0], l[1]) + Vector3.UP * 2.3, 0.2)
			chunk.obstacles.append(Vector3(l[0], l[1], 0.15))
	for s in STRINGS:
		if rect.has_point((s[0] + s[1]) * 0.5):
			_string(chunk, o, lamps, s[0], s[1])
	var mo := Toff.models()
	for p in PINES:
		if rect.has_point(Vector2(p[1], p[2])):
			if mo == null:
				Toff._pine(o, Toff._at(p[1], p[2]), p[3], deg_to_rad(p[4]))
			else:
				mo.pine(o, p[0], Toff._at(p[1], p[2]), deg_to_rad(p[4]), p[3])
			chunk.obstacles.append(Vector3(p[1], p[2], 0.45 * p[3]))
	for g in GRAVES:
		if rect.has_point(Vector2(g[0], g[1])):
			var f := _stand(g[0], g[1], 4.0 * sin(g[0] * 7.0))
			Toff._block(o, _at(f, 0, -0.2, 0), 0.75, 0.35, 0.5, Toff.SLATE, 1.0, Toff.GRIT_LIT)
			Toff._block(o, _at(f, 0, 0.1, 0), 0.5, g[2], 0.18, Toff.GRIT, 0.86, Toff.GRIT_LIT)
			if fine:
				_shuttle(o, f * Vector3(0, 0.1 + float(g[2]) * 0.68, 0.09), f.basis.x, 0.34, Toff.INK)
			chunk.solids.append(Solids.box(g[0], g[1], 0.0, 0.5, 0.2, -INF, f.origin.y + 0.1 + float(g[2])))
	if fine:
		for p in PROPS:
			if rect.has_point(Vector2(p[1], p[2])):
				Salt._prop(o, p[0], p[1], p[2], p[3])
				for i in (5 if p[0] == "cart" else 0):
					# Bolts of cloth on their way to the stall.
					var f := _stand(p[1], p[2], p[3])
					var at := Vector3(-0.3 + 0.3 * (i % 3) + 0.15 * (i / 3), 0.8 + 0.25 * (i / 3), -0.05)
					Toff._bar(o, f * (at - Vector3(0, 0, 0.68)), f * (at + Vector3(0, 0, 0.68)), 0.28, [Toff.INDIGO.lightened(0.15), PALE_CLOTH, Toff.SLATE, PALE_CLOTH, Toff.INDIGO.lightened(0.1)][i])


## Paper lanterns on a rope between two tall posts, over people's heads.
static func _string(chunk: Dictionary, o: Array, lamps: Array, a: Vector2, b: Vector2) -> void:
	var from := Toff._at(a.x, a.y) + Vector3.UP * 4.3
	var to := Toff._at(b.x, b.y) + Vector3.UP * 4.3
	for p in [from, to]:
		Toff._box(o, p - Vector3.UP * 4.6, Vector3(0.16, 4.8, 0.16), Toff.INK)
		Toff._box(o, p - Vector3.UP * 4.5, Vector3(0.4, 0.5, 0.4), Toff.SLATE, 0.0, Toff.GRIT_LIT)
		chunk.obstacles.append(Vector3(p.x, p.z, 0.15))
	var sag := func(t: float) -> Vector3: return from.lerp(to, t) - Vector3.UP * (2.6 * t * (1.0 - t))
	for i in 8:
		Toff._bar(o, sag.call(i / 8.0), sag.call((i + 1) / 8.0), 0.04, Toff.INK)
	for i in 5:
		var p: Vector3 = sag.call((i + 1) / 6.0)
		var r := 0.18 + 0.04 * (i % 2)
		Salt._lantern(o, lamps, p - Vector3.UP * (0.1 + r * 2.2), r)


## The Knocker-Up's rack, its front to +z: five long poles with a rag knob each, shortest to longest, the lamp he goes round by, and the
## slate that says when.
static func _pole_rack(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D) -> void:
	for s in [-1.0, 1.0]:
		Toff._block(o, _at(f, s * 1.4, -0.3, 0), 0.16, 2.3, 0.16, Toff.INK, 0.85)
		Toff._bar(o, f * Vector3(s * 1.4, 1.2, 0), f * Vector3(s * 1.4, -0.1, -0.8), 0.1, Toff.INK)
	for y in [0.35, 1.7]:
		Toff._bar(o, f * Vector3(-1.5, y, 0.02), f * Vector3(1.5, y, 0.02), 0.1, Toff.SLATE.darkened(0.3))
	for i in 5:
		var x := -1.05 + 0.5 * i
		var foot := f * Vector3(x, -0.05, 0.5)
		var way := ((f * Vector3(x + 0.03 * (i - 2), 1.72, 0.1)) - foot).normalized()
		var tip := foot + way * (3.0 + 0.55 * i)
		Toff._bar(o, foot, tip, 0.065, STRAW.darkened(0.2 + 0.08 * (i % 2)))
		Toff._bar(o, tip - way * 0.12, tip + way * 0.16, 0.19, Toff.RED if i == 4 else PALE_CLOTH)
		Toff._bar(o, tip - way * 0.2, tip - way * 0.12, 0.1, Toff.INK)
	Toff._bar(o, f * Vector3(1.4, 1.95, 0), f * Vector3(1.95, 2.05, 0), 0.07, Toff.INK)
	Salt._lantern(o, lamps, f * Vector3(1.85, 1.5, 0), 0.2)
	var slate := f * Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(-1.9, 0, 0.75))
	Toff._block(o, slate, 0.7, 0.95, 0.07, Toff.INK)
	for i in 5:  # 3, 3, 3, 3 and 3
		var at := Vector3(-0.21 + 0.21 * (i % 3), 0.62 - 0.36 * (i / 3), 0.045)
		for y in [0.0, 0.1, 0.2]:
			Toff._bar(o, slate * (at + Vector3(-0.05, y, 0)), slate * (at + Vector3(0.05, y, 0)), 0.025, CHALK)
		Toff._bar(o, slate * (at + Vector3(0.05, 0, 0)), slate * (at + Vector3(0.05, 0.2, 0)), 0.025, CHALK)
	chunk.solids.append(Solids.box(f.origin.x, f.origin.z, deg_to_rad(-45.0), 3.2, 0.9, -INF, f.origin.y + 1.9))


# ---------------------------------------------------------------- the Dye Wharf

static func _wharf_frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -atan2(12.0, 62.0)), Vector3(WHARF_MID.x, 0.0, WHARF_MID.y))


## A solid box in the wharf's frame.
static func _wharf_solid(chunk: Dictionary, f: Transform3D, x: float, z: float, w: float, d: float, bottom: float, top: float, rise := 0.0) -> void:
	var p := f * Vector3(x, 0, z)
	chunk.solids.append(Solids.box(p.x, p.z, f.basis.get_euler().y, w, d, bottom, top, rise))


## Each piece goes to the chunk its middle is in.
static func _wharf(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	var f := _wharf_frame()
	var here := func(x: float, z: float) -> bool:
		var p := f * Vector3(x, 0, z)
		return rect.has_point(Vector2(p.x, p.z))
	var inv := f.affine_inverse()
	_setts(rect, o, Rect2(426.0, -4.0, 30.0, 16.0), func(p: Vector2) -> float:
		var q := inv * Vector3(p.x, 0, p.y)
		return minf(minf(10.6 - absf(q.x + 0.4), -9.6 - q.z), q.z + 17.0 + 0.8 * sin(q.x * 0.9)))
	# Loose flags up the last of the road.
	_setts(rect, o, Rect2(434.0, -9.0, 9.0, 9.0), func(p: Vector2) -> float:
		return 1.7 - p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(438, -7), Vector2(440, 0))) if (inv * Vector3(p.x, 0, p.y)).z < -17.2 else -1.0)
	if here.call(QUAY[0], QUAY[1]):
		_quay(chunk, o, f)
	for i in GREAT_VATS.size():
		if here.call(GREAT_VATS[i][0], GREAT_Z):
			_great_vat(chunk, o, f, GREAT_VATS[i], i)
	if here.call(CRANE.x, CRANE.y):
		_crane(chunk, o, lamps, f)
	if here.call(BARGE.x, BARGE.y):
		_barge(chunk, o, lamps, _at(f, BARGE.x, 0, BARGE.y))
	if here.call(COUNTING[0], COUNTING[1]):
		_counting(chunk, o, lamps, f)
	for i in RACKS.size():
		if here.call(RACKS[i], (RACK_Z[0] + RACK_Z[1]) * 0.5):
			_rack(chunk, o, f, RACKS[i], i)
	var dye := Toff._new()
	for i in GREAT_VATS.size():
		_stripe(rect, dye, f, GREAT_VATS[i], i, 0.56)
	_stripe(rect, dye, f, TURNCOAT, 1, 0.3)
	if Kit.dressed():
		_wharf_props(chunk, o, dye, f, here)
	Toff._commit(chunk, dye, Kit.baked_mat(), false)


## The quay: a stone wall at the water's edge, boards along its top, fenders and bollards.
static func _quay(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	var fine: bool = Kit.dressed()
	var top: float = QUAY[4]
	Toff._block(o, _at(f, QUAY[0], -1.9, QUAY[1]), QUAY[2], top + 1.82, QUAY[3], Toff.SLATE, 1.0, Toff.INK)
	_wharf_solid(chunk, f, QUAY[0], QUAY[1], QUAY[2], QUAY[3], -INF, top)
	var n := 30 if fine else 10
	for i in n:
		var w: float = float(QUAY[2]) / n
		Toff._block(o, _at(f, QUAY[0] - QUAY[2] * 0.5 + w * (i + 0.5), top - 0.14, QUAY[1] + 0.04 * sin(i * 2.7)), w - 0.05, 0.14, QUAY[3] + 0.24, Salt.OAK.lerp(Salt.OAK_LIT, 0.5 + 0.5 * sin(i * 4.3)))
	for i in 8:
		var x: float = QUAY[0] - QUAY[2] * 0.5 + 0.5 + 3.0 * i
		Toff._block(o, _at(f, x, -1.6, -5.92), 0.3, 2.75, 0.24, Salt.OAK.darkened(0.25), 0.9)
		if fine and i < 7:
			# Courses of the wall between the fenders, and what the dye has left on them.
			Toff._block(o, _at(f, x + 1.5, -0.35 + 0.3 * (i % 2), -6.0), 1.5, 0.3, 0.1, Toff.GRIT_LIT.darkened(0.1 * (i % 3)))
	for x in [-14.0 + 2.6, -6.2]:
		Toff._lathe(o, f * Vector3(x, top, -6.45), [[0.16, 0.0], [0.14, 0.42], [0.24, 0.5], [0.2, 0.62], [0.0, 0.66]], 8, [Toff.INK])
		_rope(o, f * Vector3(x, top + 0.35, -6.45), f * Vector3(x + (0.9 if x > -8.0 else -1.6), 0.5, -5.1), 0.22)


static func _rope(o: Array, a: Vector3, b: Vector3, sag: float, col := STRAW) -> void:
	for i in 5:
		var t := i / 5.0
		var u := (i + 1) / 5.0
		Toff._bar(o, a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t), a.lerp(b, u) - Vector3.UP * sag * 4.0 * u * (1.0 - u), 0.06, col)


## A vat wider than a cart: staves stained with what is in it, a gallows over it with a length half drawn out, and its gutter to the river.
static func _great_vat(chunk: Dictionary, o: Array, f: Transform3D, v: Array, seed_: int) -> void:
	var fine: bool = Kit.dressed()
	var x: float = v[0]
	var col: Color = v[1]
	var at := f * Vector3(x, WHARF_G, GREAT_Z)
	var segs := 22 if fine else 10
	Toff._lathe(o, at - Vector3.UP * 0.3, [[2.35, 0.0], [2.35, 0.42], [1.9, 0.42]], segs, [Toff.SLATE, Toff.GRIT_LIT])
	Toff._lathe(o, at + Vector3.UP * 0.1, [[1.86, 0.0], [GREAT_R, 0.6], [1.96, 1.2], [1.76, 1.2], [1.7, 0.98]], segs, [Salt.OAK, Salt.OAK, Salt.OAK_LIT, Salt.OAK.darkened(0.45)])
	Toff._lathe(o, at + Vector3.UP * 1.06, [[1.74, 0.0], [1.0, 0.012], [0.0, 0.02]], segs, [col.lightened(0.02), col.lightened(0.1)])
	_wharf_solid(chunk, f, x, GREAT_Z, 3.5, 3.5, -INF, WHARF_G + 1.3)
	if fine:
		for y in [0.24, 0.98]:
			Toff._lathe(o, at + Vector3.UP * y, [[1.96, 0.0], [2.05, 0.04], [2.05, 0.1], [1.96, 0.14]], segs, [Toff.INK])
		for k in 16:
			# Runs of dye down the staves, long and short.
			var a := TAU * (k + 0.3 * sin(k * 5.0 + seed_)) / 16.0
			var u := Vector3(cos(a), 0, sin(a))
			var l := 0.45 + 0.6 * absf(sin(k * 2.3 + seed_))
			Toff._box(o, at + u * 1.95 + Vector3.UP * (1.31 - l), Vector3(0.3, l, 0.13), col.lightened(0.06), atan2(u.x, u.z))
	# The gallows, its beam rising to its ends, and the length on it.
	var y1 := WHARF_G + 4.1
	for s in [-1.0, 1.0]:
		Toff._bar(o, f * Vector3(x + 2.2 * s, WHARF_G - 0.2, GREAT_Z), f * Vector3(x + 1.75 * s, y1, GREAT_Z), 0.2, Salt.OAK)
		Toff._bar(o, f * Vector3(x, y1 - 0.12, GREAT_Z), f * Vector3(x + 2.35 * s, y1 + 0.22, GREAT_Z), 0.2, Toff.INK)
	for s in [-0.62, 0.62]:
		_cloth(o, f * Vector3(x + s - 0.52, y1 - 0.1, GREAT_Z), f * Vector3(x + s + 0.52, y1 - 0.1, GREAT_Z), 2.15 + 0.35 * s * (1 if seed_ % 2 else -1), f.basis.z, 0.18, 0.1, col.lightened(0.06 + 0.04 * s), seed_ * 2.0 + s)
	# The paddle, left standing in it.
	Toff._bar(o, f * Vector3(x + 0.7, WHARF_G + 1.0, GREAT_Z - 0.9), f * Vector3(x + 1.5, WHARF_G + 2.9, GREAT_Z - 1.75), 0.09, STRAW)
	# Its gutter over the boards, and down the wall.
	var top: float = QUAY[4] + 0.015
	Toff._block(o, _at(f, x, top - 0.1, -7.9), 1.0, 0.1, 4.2, Toff.INK)
	Toff._block(o, _at(f, x, top - 0.08, -7.88), 0.74, 0.1, 4.3, col.lightened(0.05))
	Toff._block(o, _at(f, x, -0.9, -5.78), 0.9, top + 0.92, 0.1, col.lightened(0.05), 0.8)


## A point `s` metres down the Wharr from the wharf's middle and `off` metres to the side of its line, following its bend.
static func _down(f: Transform3D, s: float, off: float) -> Vector3:
	var bend := Vector2(462, 22)
	var l := WHARF_MID.distance_to(bend)
	var a := (bend - WHARF_MID) / l
	var b := (Vector2(486, 40) - bend).normalized()
	var p := WHARF_MID + a * s if s < l else bend + b * (s - l)
	var way := a.slerp(b, smoothstep(l - 6.0, l + 6.0, s))
	var q := p + Vector2(-way.y, way.x) * off
	return Vector3(q.x, Land.WATER_Y + 0.035, q.y)


## A vat's spill: out from under its gutter, round into the current and away along the river, fraying as it thins.
static func _stripe(rect: Rect2, o: Array, f: Transform3D, v: Array, seed_: int, wide: float) -> void:
	var step := 0.6 if Kit.dressed() else 1.5
	var dir := signf(float(v[3]) - float(v[0]))
	var n := int(absf(float(v[3]) - float(v[0])) / step)
	var pts: Array = []
	for k in n + 2:
		var d := k * step
		var s: float = v[0] + dir * (d - 2.2 * (1.0 - exp(-d / 2.2)))  # straight out at first, then along
		pts.append(_down(f, s, lerpf(-5.9, v[2], smoothstep(0.0, 4.5, d)) + 0.2 * sin(s * 0.7 + seed_ * 2.0) * smoothstep(3.0, 8.0, d)))
	var l := Vector3.ZERO
	var r := Vector3.ZERO
	for k in n + 1:
		var t := float(k) / n
		var p: Vector3 = pts[k]
		var side := ((pts[k + 1] as Vector3) - (pts[maxi(0, k - 1)] as Vector3)).cross(Vector3.UP).normalized() * (wide + 0.12 * wide * sin(k * 1.1 + seed_)) * (1.0 - t * t)
		var up := Vector3.UP * 0.006 * seed_
		if k > 0 and rect.has_point(Vector2(p.x, p.z)):
			var col: Color = (v[1] as Color).lightened(0.05).lerp(Color("#2A4A5C"), 0.5 * t * t)
			Toff._quad(o, l + up, r + up, p + side + up, p - side + up, Vector3.UP, col, p - Vector3.UP)
			if k % 5 == seed_ and t < 0.85:
				# A paler curl on it, the way the water is drawn.
				up += Vector3.UP * 0.012
				Toff._tri(o, p + side * 0.25 + up, p + side * 0.5 + up, (pts[k] as Vector3).lerp(l.lerp(r, 0.5), 2.4) + side * 0.3 + up, Vector3.UP, col.lightened(0.22), p - Vector3.UP)
		l = p - side
		r = p + side


## The crane: a post on a stone foot, a jib out over the barge, a tread wheel to work it, a bale it has held up for eleven years.
static func _crane(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D) -> void:
	var fine: bool = Kit.dressed()
	var y: float = QUAY[4]
	var x := CRANE.x
	var z := CRANE.y
	Toff._block(o, _at(f, x, y - 0.1, z), 1.7, 0.5, 1.7, Toff.SLATE, 0.9, Toff.GRIT_LIT)
	Toff._block(o, _at(f, x, y, z), 0.5, 5.6, 0.5, Salt.OAK, 0.8)
	Toff._block(o, _at(f, x, y + 5.6, z), 0.62, 0.3, 0.62, Toff.INK, 0.3)
	_wharf_solid(chunk, f, x, z, 1.5, 1.5, -INF, y + 0.9)
	var tip := f * Vector3(x - 4.7, y + 6.3, z + 3.2)
	var root := f * Vector3(x, y + 4.0, z)
	Toff._bar(o, root, tip, 0.3, Salt.OAK_LIT)
	Toff._bar(o, f * Vector3(x, y + 1.9, z), root.lerp(tip, 0.52), 0.2, Salt.OAK)
	Toff._bar(o, f * Vector3(x, y + 5.5, z), root.lerp(tip, 0.9), 0.09, Toff.INK)
	var back := f * Vector3(x + 1.9, y + 3.2, z - 1.3)
	Toff._bar(o, root, back, 0.28, Salt.OAK_LIT)
	Toff._bar(o, f * Vector3(x, y + 5.5, z), back, 0.09, Toff.INK)
	Toff._block(o, Transform3D(f.basis, back - Vector3.UP * 0.75), 0.85, 0.95, 0.85, Toff.SLATE, 0.8, Toff.GRIT_LIT)
	# The one red thing: a pennant at the jib's end.
	Toff._bar(o, tip, tip + Vector3.UP * 1.3, 0.06, Toff.INK)
	_cloth(o, tip + Vector3.UP * 1.25, tip + Vector3.UP * 1.25 - f.basis.x * 1.1, 0.42, f.basis.z, 0.3, 0.1, Toff.RED, 1.0)
	var load_ := Vector3(tip.x, 2.7, tip.z)
	Toff._bar(o, tip, load_ + Vector3.UP * 0.9, 0.06, STRAW)
	Salt._bale(o, Transform3D(f.basis * Basis(Vector3.UP, 0.5), load_), 1.15, 0.8, 0.9, 1)
	# The tread wheel on the landward side: two rims, spokes and treads.
	var hub := _at(f, x, y + 1.95, z - 0.85)
	var segs := 14 if fine else 8
	for k in segs:
		var a := TAU * k / segs
		var b := TAU * (k + 1) / segs
		var p := Vector3(cos(a), sin(a), 0) * 1.55
		var q := Vector3(cos(b), sin(b), 0) * 1.55
		for d in [0.0, -0.8]:
			Toff._bar(o, hub * (p + Vector3(0, 0, d)), hub * (q + Vector3(0, 0, d)), 0.17, Salt.OAK)
			if k % 2 == 0 and fine:
				Toff._bar(o, hub * Vector3(0, 0, d), hub * (p + Vector3(0, 0, d)), 0.09, Salt.OAK_LIT)
		Toff._bar(o, hub * (p * 0.96), hub * (p * 0.96 + Vector3(0, 0, -0.8)), 0.12, Salt.OAK_LIT)
	Toff._bar(o, hub * Vector3(0, 0, 0.9), hub * Vector3(0, 0, -1.0), 0.2, Toff.INK)
	_wharf_solid(chunk, f, x, z - 1.25, 2.9, 0.9, -INF, y + 3.4)
	Salt._lantern(o, lamps, f * Vector3(x + 0.55, y + 2.6, z + 0.35), 0.2)


## The barge, `at` its middle on the water's face (heights the world's): a hull that lifts to both ends, bolts aboard in the three colours, a
## cabin, and the pine that has come up through its deck since it last went anywhere.
static func _barge(chunk: Dictionary, o: Array, lamps: Array, at: Transform3D) -> void:
	var fine: bool = Kit.dressed()
	var n := 12 if fine else 6
	var wide := func(t: float) -> float: return 1.25 * pow(maxf(0.0, 1.0 - pow(absf(t), 3.2)), 0.6)
	var high := func(t: float) -> float: return 0.5 + 1.0 * pow(absf(t), 3.0)
	var mid := at * Vector3(0, -0.4, 0)
	for i in n:
		var a := -1.0 + 2.0 * i / n
		var b := -1.0 + 2.0 * (i + 1) / n
		for s in [-1.0, 1.0]:
			var p := Vector3(a * 4.6, high.call(a), s * (0.05 + wide.call(a)))
			var q := Vector3(b * 4.6, high.call(b), s * (0.05 + wide.call(b)))
			var foot := Vector3(0.9, 0, 0.8)
			var out := at.basis * Vector3((a + b) * 0.4, 0.1, s)
			var drop := Vector3(0, 0.36, 0)
			Toff._quad(o, at * (p - drop), at * (q - drop), at * Vector3(q.x * foot.x, -1.1, q.z * foot.z), at * Vector3(p.x * foot.x, -1.1, p.z * foot.z), out, Salt.OAK.darkened(0.2), mid)
			# The top strake in indigo, both faces, and the rail.
			Toff._quad(o, at * p, at * q, at * (q - drop), at * (p - drop), out, Toff.INDIGO.lightened(0.1), mid)
			Toff._quad(o, at * p, at * q, at * Vector3(q.x, maxf(0.2, q.y - 0.34), q.z * 0.94), at * Vector3(p.x, maxf(0.2, p.y - 0.34), p.z * 0.94), -out, Salt.OAK, at * (p.lerp(q, 0.5) - drop * 0.5))
			Toff._bar(o, at * p, at * q, 0.13, Salt.OAK_LIT)
		Toff._quad(o, at * Vector3(a * 4.6, 0.3, -wide.call(a)), at * Vector3(b * 4.6, 0.3, -wide.call(b)), at * Vector3(b * 4.6, 0.3, wide.call(b)), at * Vector3(a * 4.6, 0.3, wide.call(a)), Vector3.UP, Salt.OAK_LIT.darkened(0.12 * (i % 2)), mid)
	for s in [-1.0, 1.0]:
		Toff._bar(o, at * Vector3(4.5 * s, 0.9, 0), at * Vector3(4.95 * s, 2.0, 0), 0.24, Toff.INK)
	_wharf_solid(chunk, at, 0.0, 0.0, 7.4, 1.9, -INF, 0.3)
	# The plank to it, a stride down from the quay.
	Toff._block(o, _at(at, 2.6, 0.5, -1.35), 0.8, 0.1, 1.5, Salt.OAK_LIT)
	_wharf_solid(chunk, at, 2.6, -1.3, 0.8, 1.2, -INF, 0.6)
	# The bolts, on their sides in a heap: indigo, madder, weld and what never got dyed.
	var tones := [Toff.INDIGO.lightened(0.14), MADDER.lightened(0.08), WELD, PALE_CLOTH, MADDER.lightened(0.02), Toff.INDIGO.lightened(0.24), WELD.lightened(0.1), PALE_CLOTH.darkened(0.08), Toff.INDIGO.lightened(0.1)]
	var k := 0
	for row in 3:
		for i in 4 - row:
			var p := at * Vector3(-0.95 + 0.52 * (i + row * 0.5), 0.56 + 0.43 * row, -0.72)
			var roll := Transform3D(at.basis * Basis(Vector3.RIGHT, PI * 0.5), p)
			var bolt := Toff._new()
			Toff._lathe(bolt, Vector3.ZERO, [[0.0, 0.0], [0.09, 0.0], [0.26, 0.02], [0.26, 1.44], [0.09, 1.46], [0.0, 1.46]], 8 if fine else 6, [Toff.INK, (tones[k] as Color).darkened(0.12), tones[k], (tones[k] as Color).darkened(0.12), Toff.INK])
			Toff._add(o, bolt, roll)
			k += 1
	_wharf_solid(chunk, at, -0.2, 0.0, 1.9, 1.5, -INF, 1.6)
	# The cabin in the stern, under a roof that curls.
	var c := _at(at, -2.75, 0.3, 0)
	Toff._block(o, c, 1.8, 1.55, 1.6, Salt.OAK, 0.96)
	Toff._block(o, _at(c, 0.86, 0.05, 0), 0.12, 1.3, 0.7, Toff.INDIGO.lightened(0.1))
	for s in [0, 2]:
		Salt._window(o, lamps, c * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(0, 0.6, 0.78 if s == 0 else -0.78)), 0.6, 0.55, true)
	Salt._tiles(o, c.origin.x, c.origin.y + 1.5, c.origin.z, 2.9, 2.6, 0.95, 1.1, at.basis.get_euler().y)
	_wharf_solid(chunk, at, -2.75, 0.0, 1.7, 1.5, -INF, 1.9, 0.8)
	Salt._lantern(o, lamps, at * Vector3(4.62, 1.25, 0.3), 0.17)
	# Its pine, and the deck it has lifted; grass along the waterline.
	var root := at * Vector3(1.75, 0.35, 0.15)
	var mo := Toff.models()
	if mo == null:
		Toff._pine(o, root, 0.55, 0.6)
	else:
		mo.pine(o, "pine_wind", root, 2.4, 0.62)
	chunk.obstacles.append(Vector3(root.x, root.z, 0.2))
	for i in (22 if fine else 0):
		var g := at * Vector3(-3.7 + 0.34 * i, -0.6, (1.35 if i % 3 else -1.3) + 0.12 * sin(i * 3.0))
		Toff._bar(o, g, g + Vector3(0.12 * sin(i * 2.0), 0.5 + 0.3 * absf(sin(i * 1.3)), 0.1 * cos(i * 2.0)), 0.05, Toff.PINE if i % 2 else Toff.TURF)


## The counting house: one lit room on ink stilts, half over the quay, a stair up its side to a balcony that watches the barge do nothing.
static func _counting(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D) -> void:
	var fine: bool = Kit.dressed()
	var x: float = COUNTING[0]
	var z: float = COUNTING[1]
	var w: float = COUNTING[2]
	var d: float = COUNTING[3]
	var y: float = COUNTING[4]
	var h: float = COUNTING[5]
	var g := _at(f, x, 0, z)
	for a in [-1.0, 0.0, 1.0]:
		for b in [-1.0, 1.0]:
			var p := g * Vector3(a * (w * 0.5 - 0.2), 0, b * (d * 0.5 - 0.2))
			Toff._bar(o, Vector3(p.x, 0.3, p.z), Vector3(p.x, y, p.z), 0.27, Toff.INK)
			Toff._block(o, Transform3D(f.basis, Vector3(p.x, 0.5, p.z)), 0.6, 0.72, 0.6, Toff.SLATE, 0.8, Toff.GRIT_LIT)
			chunk.obstacles.append(Vector3(p.x, p.z, 0.2))
	for b in [-1.0, 1.0]:
		for s in [-1.0, 1.0]:
			Toff._bar(o, g * Vector3(s * (w * 0.5 - 0.2), 1.3, b * (d * 0.5 - 0.2)), g * Vector3(0, y - 0.1, b * (d * 0.5 - 0.2)), 0.12, Salt.OAK)
	# The floor, out past the walls to the river side and the east for the balcony.
	Toff._block(o, _at(g, 0.7, y - 0.22, 0.5), w + 1.7, 0.22, d + 1.2, Salt.OAK_LIT)
	_wharf_solid(chunk, g, 0.7, 0.5, w + 1.1, d + 0.6, y - 0.22, y)
	_wharf_solid(chunk, g, 0, 0, w, d, y - 0.2, y + h, 1.8)
	Toff._block(o, _at(g, 0, y, 0), w, h, d, PLASTER.darkened(0.16))
	for side in 4:
		var long := side % 2 == 0
		var l := w if long else d
		var q := g * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, y, (d if long else w) * 0.5))
		for i in 4:
			Toff._block(o, _at(q, -l * 0.5 + 0.08 + (l - 0.16) * i / 3.0, 0, 0), 0.17, h, 0.16, Toff.INK)
		for e in [0.0, 0.75, h - 0.2]:
			Toff._block(o, _at(q, 0, e, 0), l, 0.15, 0.14, Toff.INK)
		if side == 1:
			Toff._block(o, _at(q, 0, 0, 0.02), 0.95, 1.95, 0.14, Toff.INDIGO.lightened(0.1))
			Salt._lantern(o, lamps, q * Vector3(0.95, 1.5, 0.3), 0.18)
		else:
			for i in 3:
				if i != 1 or long:
					Salt._window(o, lamps, _at(q, l * (i - 1) / 3.0, 0.95, 0.0), 0.8, 1.05, (i + side) % 3 != 0)
	Salt._tiles(o, g.origin.x, y + h - 0.1, g.origin.z, w + 1.9, d + 1.9, 2.1, 2.2, f.basis.get_euler().y)
	if fine:
		var ribs := Toff._new()
		Salt._ribs(ribs, 0, y + h - 0.1, 0, w + 1.9, d + 1.9, 2.1, 2.2, 0.8)
		Toff._add(o, ribs, g)
	# The balcony's rail, open where the stair comes up; then the stair.
	var ex := w * 0.5 + 1.42
	var sz := d * 0.5 + 0.98
	for r in [[Vector2(-w * 0.5, sz), Vector2(ex, sz)], [Vector2(ex, sz), Vector2(ex, -d * 0.5 + 0.1)]]:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		for e in [0.5, 0.95]:
			Toff._bar(o, g * Vector3(a.x, y + e, a.y), g * Vector3(b.x, y + e, b.y), 0.09, Toff.INK if e > 0.6 else Salt.OAK)
		for i in 6:
			var p := a.lerp(b, i / 5.0)
			Toff._block(o, _at(g, p.x, y, p.y), 0.1, 1.05, 0.1, Toff.INK)
		_wharf_solid(chunk, g, (a.x + b.x) * 0.5, (a.y + b.y) * 0.5, maxf(0.05, absf(a.x - b.x)), maxf(0.05, absf(a.y - b.y)), y - 0.2, y + 1.0)
	for i in 8:
		var top := WHARF_G + (y - WHARF_G) * (i + 1) / 8.0
		var tz := -d * 0.5 - 0.1 - 0.42 * (7 - i)
		Toff._block(o, _at(g, ex - 0.62, top - 0.12, tz), 1.15, 0.12, 0.5, Salt.OAK_LIT)
		_wharf_solid(chunk, g, ex - 0.62, tz, 0.6, 0.42, top - 0.6, top)
	for s in [-0.6, 0.6]:
		Toff._bar(o, g * Vector3(ex - 0.62 + s, WHARF_G - 0.1, -d * 0.5 - 3.3), g * Vector3(ex - 0.62 + s, y - 0.15, -d * 0.5), 0.16, Toff.INK)


## A drying rack: three tall bays down from the bank, a length in each, what drips off them on the ground.
static func _rack(chunk: Dictionary, o: Array, f: Transform3D, x: float, seed_: int) -> void:
	var y := WHARF_G + 3.0
	var step: float = (RACK_Z[1] - RACK_Z[0]) / 3.0
	for i in 4:
		var p := f * Vector3(x, 0, RACK_Z[0] + step * i)
		var ground := Land.height(p.x, p.z)
		Toff._block(o, Transform3D(f.basis, Vector3(p.x, ground - 0.3, p.z)), 0.18, y - ground + 0.45, 0.18, Salt.OAK)
		Toff._block(o, Transform3D(f.basis, Vector3(p.x, y + 0.15, p.z)), 0.32, 0.12, 0.32, Toff.INK, 0.5)
		chunk.obstacles.append(Vector3(p.x, p.z, 0.14))
	Toff._bar(o, f * Vector3(x, y, RACK_Z[0] + 0.5), f * Vector3(x, y, RACK_Z[1] - 0.5), 0.13, Toff.INK)
	for i in 3:
		var col: Color = GREAT_VATS[(i + seed_) % 3][1]
		var a := f * Vector3(x, y - 0.06, RACK_Z[0] + step * (i + 0.09))
		var b := f * Vector3(x, y - 0.06, RACK_Z[0] + step * (i + 0.91))
		_cloth(o, a, b, 1.95 + 0.3 * sin(i * 2.0 + seed_), f.basis.x, 0.3, 0.14, col.lightened(0.07), i * 1.7 + seed_)
		if Kit.dressed():
			for k in 2:
				var g := a.lerp(b, 0.3 + 0.4 * k)
				Toff._lathe(o, Vector3(g.x + 0.25, Land.height(g.x, g.z) + 0.02, g.z), [[0.36 + 0.12 * k, 0.0], [0.0, 0.006]], 9, [col.darkened(0.1)], 1.4)


## ---- What the dyers have left about: the desktop tier only, the solids with it.

## A stand on the wharf's ground, turned `turn` degrees in its frame.
static func _spot(f: Transform3D, x: float, z: float, turn := 0.0) -> Transform3D:
	var p := f * Vector3(x, 0, z)
	return Transform3D(f.basis * Basis(Vector3.UP, deg_to_rad(turn)), Toff._at(p.x, p.z))


## A turned thing in any frame: Toff._lathe about g's upright.
static func _turned(o: Array, g: Transform3D, prof: Array, segs: int, cols: Array, squash := 1.0) -> void:
	var m := Toff._new()
	Toff._lathe(m, Vector3.ZERO, prof, segs, cols, squash)
	Toff._add(o, m, g)


static func _wharf_props(chunk: Dictionary, o: Array, dye: Array, f: Transform3D, here: Callable) -> void:
	var top: float = QUAY[4]
	if here.call(12.8, -16.2):
		_barrels(o, _spot(f, 12.8, -16.2, -90.0))
		_wharf_solid(chunk, f, 12.8, -16.2, 0.8, 1.8, -INF, WHARF_G + 1.4)
	if here.call(0.2, -22.0):
		_bolt_rack(o, _spot(f, 0.2, -22.0, -90.0))
		_wharf_solid(chunk, f, 0.2, -22.0, 0.8, 1.7, -INF, WHARF_G + 1.9)
	if here.call(1.6, -19.4):
		var g := _spot(f, 1.6, -19.4)
		for s in [-1.85, 1.85]:
			var p := g * Vector3(s, 0, 0)
			chunk.obstacles.append(Vector3(p.x, p.z, 0.14))
		_jackets(o, g)
	if here.call(8.6, -15.0):
		_trough(o, _spot(f, 8.6, -15.0))
		_wharf_solid(chunk, f, 8.6, -15.0, 1.3, 0.6, -INF, WHARF_G + 0.6)
	if here.call(9.7, -6.35):
		_heron(o, _at(f, 9.7, top, -6.35))
	if here.call(6.4, -6.45):
		_fish_board(o, _at(f, 6.4, top, -6.45) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		_wharf_solid(chunk, f, 6.4, -6.45, 1.1, 0.15, -INF, top + 1.7)
	if here.call(1.4, -6.4):
		# A bollard, and its rope coiled by it.
		Toff._lathe(o, f * Vector3(1.4, top, -6.4), [[0.16, 0.0], [0.14, 0.42], [0.24, 0.5], [0.2, 0.62], [0.0, 0.66]], 8, [Toff.INK])
		for i in 3:
			Toff._lathe(o, f * Vector3(2.05 + 0.03 * i, top + 0.09 * i, -6.55), [[0.24, 0.0], [0.38 - 0.03 * i, 0.01], [0.38 - 0.03 * i, 0.08], [0.22, 0.1], [0.2, 0.0]], 12, [STRAW.darkened(0.15 + 0.08 * (i % 2))])
		_rope(o, f * Vector3(1.4, top + 0.38, -6.4), f * Vector3(1.75, top + 0.25, -6.5), 0.05)
	# Someone stood in the blue and went home, someone stood in the red and walked off the quay's edge; what was in the yellow has three toes.
	for k in 13:
		_print(dye, f, here, Vector2(-1.9, -8.75), Vector2(-3.9, -9.2), Vector2(-3.75, -16.4), k, Toff.INDIGO, 2)
		_print(dye, f, here, Vector2(2.9, -8.2), Vector2(-2.7, -8.4), Vector2(-3.2, -6.1), k, MADDER, 2)
		if k < 6:
			_print(dye, f, here, Vector2(9.75, -9.2), Vector2(9.5, -8.0), Vector2(9.7, -4.2), k, WELD, 3)


## Footprint k of a trail that bends from a by b to c, paler as the dye wears off: a split-toed sock's, or a bird's three toes.
static func _print(o: Array, f: Transform3D, here: Callable, a: Vector2, b: Vector2, c: Vector2, k: int, col: Color, toes: int) -> void:
	var t := k / 13.0
	var way := ((b - a) * (1.0 - t) + (c - b) * t).normalized()
	var q := a.lerp(b, t).lerp(b.lerp(c, t), t) + Vector2(-way.y, way.x) * (0.14 if k % 2 else -0.14)
	if not here.call(q.x, q.y):
		return
	var g := _spot(f, q.x, q.y, -rad_to_deg(way.angle()))
	var quay: bool = q.y > float(QUAY[1]) - float(QUAY[3]) * 0.5 - 0.1
	g.origin.y = float(QUAY[4]) + 0.02 if quay else g.origin.y + 0.06
	var c1 := col.lightened(0.05).lerp(Salt.OAK_LIT if quay else Toff.SLATE, 0.65 * t)
	if toes == 2:
		_turned(o, _at(g, -0.03, 0, 0), [[0.15, 0.0], [0.0, 0.004]], 8, [c1], 0.42)
	for i in toes:
		var s := i - (toes - 1) * 0.5
		var toe := g * Transform3D(Basis(Vector3.UP, -0.6 * s if toes == 3 else 0.0), Vector3.ZERO)
		_turned(o, _at(toe, 0.1 if toes == 3 else 0.14, 0, 0.0 if toes == 3 else 0.065 * s), [[0.13 if toes == 3 else 0.055, 0.0], [0.0, 0.004]], 6, [c1], 0.24 if toes == 3 else 0.5)


## Six empties in a heap, each end stained with what was in it, and two chocks that are all that hold them.
static func _barrels(o: Array, g: Transform3D) -> void:
	var dyes := [MADDER, WELD, Toff.INDIGO, Toff.INDIGO, MADDER, WELD]
	var k := 0
	for row in 3:
		for i in 3 - row:
			var col: Color = (dyes[k] as Color).lightened(0.08)
			var lie := g * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.6 + 0.6 * i + 0.3 * row, 0.3 + 0.52 * row, -0.42 + 0.05 * sin(k * 2.0)))
			_turned(o, lie, [[0.0, 0.02], [0.23, 0.0], [0.285, 0.2], [0.305, 0.42], [0.285, 0.64], [0.23, 0.84], [0.195, 0.84], [0.19, 0.77], [0.0, 0.76]], 10,
				[Salt.OAK, Salt.OAK, Salt.OAK_LIT, Salt.OAK_LIT.darkened(0.06), col.lerp(Salt.OAK, 0.25), col, col.darkened(0.3), col.lightened(0.06)])
			for y in [0.18, 0.6]:
				_turned(o, _at(lie, 0, y, 0), [[0.28, 0.0], [0.305, 0.0], [0.305, 0.06], [0.28, 0.06]], 10, [Toff.INK])
			k += 1
	for s in [-1.0, 1.0]:
		Toff._bar(o, g * Vector3(0.93 * s, 0.05, -0.3), g * Vector3(0.93 * s, 0.05, 0.3), 0.14, Toff.INK)


## Bolts of finished cloth end out on a rack under its own small roof.
static func _bolt_rack(o: Array, g: Transform3D) -> void:
	for s in [-1.0, 1.0]:
		for z in [-0.32, 0.32]:
			Toff._bar(o, g * Vector3(0.86 * s, -0.1, z * 1.15), g * Vector3(0.78 * s, 1.75, z), 0.09, Toff.INK)
	var dyes := [MADDER, WELD, Toff.INDIGO]
	for row in 3:
		var y := 0.32 + 0.48 * row
		for z in [-0.32, 0.32]:
			Toff._bar(o, g * Vector3(-0.86, y - 0.03, z), g * Vector3(0.86, y - 0.03, z), 0.07, Salt.OAK)
		for i in 4:
			var col: Color = (dyes[(i * 2 + row) % 3] as Color).lightened(0.06 + 0.05 * (i % 2))
			var at := Vector3(-0.57 + 0.38 * i, y + 0.17, -0.45 + 0.05 * sin(i * 3.0 + row))
			_turned(o, g * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at), [[0.0, 0.0], [0.17, 0.01], [0.17, 0.92], [0.11, 0.94], [0.1, 0.94], [0.05, 0.945], [0.0, 0.945]], 9, [col.darkened(0.2), col, col.lightened(0.05), Toff.INK, col.lightened(0.12), PALE_CLOTH])
	Salt._tiles(o, g.origin.x, g.origin.y + 1.75, g.origin.z, 2.3, 1.5, 0.5, 1.4, g.basis.get_euler().y)


## Three ninja jackets on a bamboo, hung to drip. They went in to be done black.
static func _jackets(o: Array, g: Transform3D) -> void:
	for s in [-1.85, 1.85]:
		for z in [-0.3, 0.3]:
			Toff._bar(o, g * Vector3(s, -0.1, z), g * Vector3(s, 2.15, -z * 0.35), 0.08, Salt.OAK)
	Toff._bar(o, g * Vector3(-2.1, 1.95, 0), g * Vector3(2.1, 1.99, 0), 0.07, STRAW.darkened(0.15))
	var dyes := [MADDER.lightened(0.3), WELD.lightened(0.14), Toff.INDIGO.lightened(0.34)]
	for i in 3:
		var col: Color = dyes[i]
		var x := -1.17 + 1.17 * i
		var y := 1.95
		_cloth(o, g * Vector3(x - 0.27, y, 0), g * Vector3(x + 0.27, y, 0), 0.95, g.basis.z, 0.04, 0.03, col, i * 2.0)
		for s in [-1.0, 1.0]:
			# A sleeve, drooping to its cuff; the collar's two sides to the belt; the belt's ends.
			_cloth(o, g * Vector3(x + 0.27 * s, y, 0), g * Vector3(x + 0.55 * s, y - 0.1, 0), 0.4, g.basis.z, 0.03, 0.03, col.darkened(0.05), i + s)
			Toff._bar(o, g * Vector3(x + 0.12 * s, y + 0.04, 0.03), g * Vector3(x + 0.01 * s, y - 0.52, 0.07), 0.05, col.darkened(0.45))
			Toff._bar(o, g * Vector3(x + 0.06, y - 0.54, 0.09), g * Vector3(x + 0.08 + 0.05 * s, y - 0.8 - 0.03 * s, 0.09), 0.035, Toff.INK)
		Toff._block(o, _at(g, x, y - 0.56, 0.02), 0.54, 0.055, 0.1, Toff.INK)
		_turned(o, _at(g, x, 0.02, 0.05), [[0.36 + 0.06 * i, 0.0], [0.0, 0.008]], 9, [col.darkened(0.2)], 0.7)


## A stone trough of mordant against the yellow vat's kerb, the ladle left in it.
static func _trough(o: Array, g: Transform3D) -> void:
	for s in [-0.36, 0.36]:
		Toff._block(o, _at(g, s, -0.1, 0), 0.24, 0.28, 0.5, Toff.SLATE.darkened(0.15), 0.85)
	_turned(o, _at(g, 0, 0.14, 0), [[0.0, 0.0], [0.58, 0.0], [0.7, 0.2], [0.72, 0.44], [0.6, 0.46], [0.56, 0.34], [0.0, 0.35]], 14,
		[Toff.GRIT, Toff.GRIT, Toff.GRIT.lightened(0.08), Toff.GRIT_LIT, Toff.GRIT.darkened(0.3), PALE_CLOTH.lerp(Toff.PINE, 0.35)], 0.46)
	Toff._bar(o, g * Vector3(0.12, 0.5, 0.02), g * Vector3(0.98, 1.02, 0.12), 0.05, STRAW)
	_turned(o, _at(g, 0.06, 0.42, 0.01), [[0.05, 0.0], [0.12, 0.1], [0.1, 0.1], [0.0, 0.05]], 8, [Toff.INK])


## A heron for a weathervane, on one leg on its arrow, with a fish that has been in the red.
static func _heron(o: Array, g: Transform3D) -> void:
	Toff._block(o, g, 0.17, 2.5, 0.17, Salt.OAK, 0.7)
	_turned(o, _at(g, 0, 2.5, 0), [[0.13, 0.0], [0.15, 0.07], [0.04, 0.16], [0.03, 0.42], [0.0, 0.42]], 8, [Toff.INK])
	var v := g * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0, 2.85, 0))
	Toff._bar(o, v * Vector3(-0.62, 0, 0), v * Vector3(0.66, 0, 0), 0.05, Toff.INK)
	for s in [-1.0, 1.0]:
		Toff._bar(o, v * Vector3(0.82, 0, 0), v * Vector3(0.6, 0.12 * s, 0), 0.05, Toff.INK)
		Toff._bar(o, v * Vector3(-0.48, 0, 0), v * Vector3(-0.68, 0.14 * s, 0), 0.05, Toff.INK)
	var grey := Toff.SLATE.lightened(0.12)
	Toff._bar(o, v * Vector3(0, 0, 0), v * Vector3(0.02, 0.5, 0), 0.035, Toff.INK)
	Toff._bar(o, v * Vector3(0.04, 0.5, 0), v * Vector3(0.18, 0.3, 0), 0.035, Toff.INK)
	Toff._bar(o, v * Vector3(0.18, 0.3, 0), v * Vector3(0.03, 0.24, 0), 0.03, Toff.INK)
	_turned(o, v * Transform3D(Basis(Vector3.BACK, -1.1), Vector3(0.02, 0.62, 0)), [[0.0, -0.46], [0.07, -0.3], [0.15, -0.06], [0.14, 0.1], [0.06, 0.26], [0.0, 0.3]], 8, [Toff.INDIGO.lightened(0.1), grey.darkened(0.15), grey, grey, grey], 0.62)
	var neck := [Vector3(0.22, 0.7, 0), Vector3(0.36, 0.86, 0), Vector3(0.26, 1.02, 0), Vector3(0.32, 1.18, 0), Vector3(0.44, 1.2, 0)]
	for i in 4:
		Toff._bar(o, v * (neck[i] as Vector3), v * (neck[i + 1] as Vector3), 0.085 - 0.008 * i, grey.lightened(0.05))
	Toff._bar(o, v * Vector3(0.42, 1.2, 0), v * Vector3(0.74, 1.14, 0), 0.04, STRAW)
	Toff._bar(o, v * Vector3(0.36, 1.23, 0), v * Vector3(0.1, 1.2, 0), 0.03, Toff.INK)
	_shuttle(o, v * Vector3(0.7, 1.07, 0), v.basis * Vector3(0.25, -1.0, 0), 0.26, MADDER.lightened(0.12))


## A board at the water's edge for whoever fishes: a blue one and a red one, not speaking.
static func _fish_board(o: Array, g: Transform3D) -> void:
	for s in [-1.0, 1.0]:
		Toff._bar(o, g * Vector3(0.52 * s, 0, 0), g * Vector3(0.44 * s, 1.55, 0), 0.09, Toff.INK)
		Toff._bar(o, g * Vector3(0, 1.72, 0), g * Vector3(0.74 * s, 1.5, 0), 0.13, Toff.INK)
	for i in 3:
		Toff._block(o, _at(g, 0.02 * sin(i * 2.0), 0.72 + 0.23 * i, 0.03), 1.06 - 0.03 * i, 0.215, 0.06, PALE_CLOTH.darkened(0.12 + 0.05 * (i % 2)), 0.98)
	for s in [-1.0, 1.0]:
		var col: Color = (Toff.INDIGO if s < 0.0 else MADDER).lightened(0.1)
		var c := g * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.23 * s, 1.06 - 0.06 * s, 0.065))
		_turned(o, c, [[0.17, 0.0], [0.15, 0.015], [0.0, 0.025]], 10, [col], 0.5)
		_turned(o, _at(c, -0.09 * s, 0.022, -0.02), [[0.022, 0.0], [0.0, 0.01]], 6, [PALE_CLOTH])
		var tail := c * Vector3(0.13 * s, 0.012, 0)
		Toff._tri(o, tail, c * Vector3(0.25 * s, 0.012, -0.09), c * Vector3(0.25 * s, 0.012, 0.09), c.basis.y, col, tail - c.basis.y)

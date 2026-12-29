extends RefCounted
## ---- The south villages' new quarters: Hawton's Tup Mart and Howarth's Inkpen Yard (docs/CITIES.md, "Round three"). In the east's pack;
## overworld_terrain.gd loads it for chunks near Land.SOUTH_PADS (STEP_HCITY) and calls build() once a chunk.
## Made as overworld_scity.gd makes Saltcote's, with its shapes: one mesh a chunk with its colours in the vertices, one for lit panes and
## lanterns. Both tiers get the same solids, but for BITS; the desktop tier (Kit.dressed) adds the small dressing. Cloth, paper and bunting stop nobody.
## Red is one thing in each (the champion's rosette; the seal on the bill) and so is brass (the tup on the mart's roof; the press's knob).
## Pictures and walks: hcity_bot.gd.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")
const Salt := preload("res://scripts/overworld_salt.gd")
const City := preload("res://scripts/overworld_scity.gd")

const STRAW := Color("#B9A36C")
const WOOL := Color("#E6DDC8")
const FACE := Color("#23242E")
const RIB := Color("#4A5680")
const CANVAS := Color("#3A3B4C")

## ---- The Tup Mart. The ring's middle; its floor's radius; the posts' and the roof's; the arc the benches fill, in degrees from +x
## towards +z (its open side looks to the road and to the pens); how high a bench stands over the one below.
const RING := Vector2(491.5, 299)
const FLOOR_R := 3.3
const POST_R := 6.35
const ROOF_R := 7.8
const ROOF_Y := 3.7
const SIDES := 10
const STANDS := [[72.0, 162.0], [198.0, 288.0]]
const TIERS := 3
const TIER := 0.36
## The pens, west to east: [x from, x to, z back, z front]; the middle one is the champion's.
const PENS := [[493.6, 497.6, 284.8, 288.6], [498.0, 503.0, 284.0, 288.8], [503.4, 507.2, 284.8, 288.6]]
const SHEEP := [[494.7, 286.2, 60.0, 0.95, 0], [496.3, 287.4, 170.0, 0.9, 0], [495.3, 287.7, -80.0, 0.85, 0], [504.6, 286.2, 20.0, 0.95, 0], [505.9, 287.2, 200.0, 0.9, 0], [504.4, 287.7, -60.0, 0.8, 0]]
const CHAMPION := [500.3, 286.9, -58.0, 1.4, 1]
const SCALE := Vector2(505.0, 299.6)
const VAN := [486.8, 288.6, 24.0]
const BALES := Vector2(486.2, 307.6)
## Fleece bunting between [x, z, height over the ground].
const BUNTING := [[[495.4, 308.4, 4.7], [505.2, 306.6, 4.7]], [[505.2, 306.6, 4.7], [506.2, 295.4, 4.7]], [[506.2, 295.4, 4.7], [503.0, 289.2, 3.5]], [[498.7, 296.7, 3.7], [498.0, 289.2, 3.5]], [[506.2, 295.4, 4.7], [499.2, 299.0, 3.8]]]
const POLES := [[495.4, 308.4], [505.2, 306.6], [506.2, 295.4]]

## ---- Inkpen Yard: the press hall [x, z, width, depth, eaves], the press in it, Mrs Inkpen's tall house, Bran's lean-to.
const HALL := [272.0, 285.6, 9.6, 7.2, 3.6]
const PRESS := Vector2(272, 284.8)
const HOUSE := [281.2, 284.4, 4.2, 5.2, 5.6]
const STUDIO := [262.4, 291.8, 6.4, 4.6]  # x, z, width (along z), depth (along x); its open side looks east
const EASEL := Vector2(262.7, 291.6)
## Lines of printed sheets, as BUNTING.
const PAPERS := [[[268.0, 300.2, 3.7], [275.6, 300.6, 3.7]], [[275.6, 300.6, 3.7], [283.8, 291.6, 3.7]], [[283.8, 291.6, 3.7], [276.8, 289.2, 3.4]], [[268.0, 300.2, 3.7], [264.9, 295.0, 3.3]], [[267.2, 289.2, 3.3], [264.9, 288.7, 3.3]]]
const PAPER_POLES := [[268.0, 300.2], [275.6, 300.6], [283.8, 291.6]]
const BILL := [279.6, 300.9, 110.0]

const LAMPS := [[504.4, 303.0, 180], [496.2, 306.4, 0], [509.6, 289.6, 180], [490.4, 290.4, 90], [284.2, 302.8, 90], [285.4, 293.4, 180], [277.6, 281.2, 0], [266.0, 298.4, 0]]
const PINES := [["pine_wind", 483.0, 293.4, 1.05, 200.0], ["pine_low", 482.0, 305.4, 1.1, 60.0], ["pine_tall", 510.2, 283.2, 0.9, 20.0], ["pine_low", 491.0, 282.6, 0.95, 140.0],
	["pine_wind", 258.6, 299.6, 1.1, 300.0], ["pine_tall", 264.6, 279.8, 0.95, 80.0], ["pine_low", 257.8, 286.0, 1.0, 30.0], ["pine_low", 284.4, 279.0, 0.9, 170.0]]
const PROPS := [["crate", 508.0, 291.0, 14], ["sack", 507.2, 291.8, 40], ["barrel", 497.0, 290.0, 0], ["trough", 494.4, 289.6, 0], ["cart", 489.4, 311.4, 70], ["sack", 485.4, 291.4, 10], ["bench", 502.4, 303.2, 90],
	["barrel", 277.9, 286.4, 0], ["barrel", 278.3, 283.4, 0], ["crate", 278.2, 288.4, 20], ["cart", 282.6, 289.8, 80], ["barrel", 266.2, 287.6, 0], ["crate", 259.4, 296.4, 30], ["bench", 270.4, 299.2, 180]]

## Small things that make both places look lived in, [x, z, turn] in the order _bits draws them (desktop tier only, solids and all):
## the mart's crooks, tea and sheep dip; the yard's ink barrel, paper bales, brazier with its stools, and scarecrow.
const BITS := [[508.0, 293.6, -90.0], [504.9, 304.8, -90.0], [492.0, 308.3, 8.0],
	[278.0, 290.0, 60.0], [274.3, 301.0, 172.0], [263.5, 298.0, 40.0], [285.6, 289.2, -54.0]]
## What the cat walked: out of the ink, over the flags, round the cart to the foot of the wall it then went up.
const PAWS := [Vector2(271.0, 288.6), Vector2(271.7, 290.4), Vector2(274.6, 293.3), Vector2(278.6, 291.9), Vector2(280.9, 288.9), Vector2(283.0, 287.35), Vector2(284.0, 286.0)]


## Whether scatter may stand at `p` (the pads themselves are kept clear by overworld_terrain.gd).
static func open(_p: Vector2) -> bool:
	return true


static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var o := Toff._new()
	var lamps := Toff._new()
	_ground(rect, o)
	if rect.has_point(RING):
		_ring(chunk, o, lamps)
	if rect.has_point(Vector2(CHAMPION[0], CHAMPION[1])):
		_pens(chunk, o, lamps)
	if rect.has_point(SCALE):
		_scale(chunk, o)
	if rect.has_point(Vector2(VAN[0], VAN[1])):
		_van(chunk, o, lamps)
	if rect.has_point(BALES):
		_bales(chunk, o)
	if rect.has_point(PRESS):
		_hall(chunk, o, lamps)
		_press(chunk, o)
	if rect.has_point(Vector2(HOUSE[0], HOUSE[1])):
		_house(chunk, o, lamps)
	if rect.has_point(Vector2(STUDIO[0], STUDIO[1])):
		_studio(chunk, o, lamps)
	if rect.has_point(Vector2(BILL[0], BILL[1])):
		_bill(chunk, o)
	for i in BUNTING.size():
		if rect.has_point(Vector2(BUNTING[i][0][0], BUNTING[i][0][1])):
			_fleeces(o, BUNTING[i][0], BUNTING[i][1], i)
	for i in PAPERS.size():
		if rect.has_point(Vector2(PAPERS[i][0][0], PAPERS[i][0][1])):
			_sheets(o, PAPERS[i][0], PAPERS[i][1], i)
	for i in POLES.size() + PAPER_POLES.size():
		var p: Array = POLES[i] if i < POLES.size() else PAPER_POLES[i - POLES.size()]
		if rect.has_point(Vector2(p[0], p[1])):
			_pole(chunk, o, p[0], p[1], 4.9 if i < POLES.size() else 3.9)
	_dressing(chunk, rect, o, lamps)
	if Kit.dressed():
		_bits(chunk, rect, o, lamps)
	Toff._commit(chunk, o, Kit.baked_mat(), true)
	Toff._commit(chunk, lamps, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0), false)


# ---------------------------------------------------------------- shapes

static func _on_ground(p: Array) -> Vector3:
	return Toff._at(p[0], p[1]) + Vector3.UP * float(p[2])


## A round lump, `r` its half sizes along the axes of `f`: a fleece, a head. Lighter on top.
static func _egg(o: Array, f: Transform3D, r: Vector3, col: Color) -> void:
	var n := 8 if Kit.dressed() else 5
	var m := 4 if Kit.dressed() else 3
	var at := func(i: int, j: int) -> Vector3:
		var a := PI * i / m
		var b := TAU * j / n
		return f * Vector3(sin(a) * cos(b) * r.x, cos(a) * r.y, sin(a) * sin(b) * r.z)
	for i in m:
		var c := col.lightened(0.08) if i == 0 else col.darkened(0.09 * (i - 1))
		for j in n:
			var a: Vector3 = at.call(i, j)
			var b: Vector3 = at.call(i, j + 1)
			var d: Vector3 = at.call(i + 1, j)
			var e: Vector3 = at.call(i + 1, j + 1)
			var out: Vector3 = (a + b + d + e) * 0.25 - f.origin
			if i > 0:
				Toff._tri(o, a, b, e, out, c, f.origin)
			if i < m - 1:
				Toff._tri(o, a, e, d, out, c, f.origin)


## A sheep on its legs, looking along its own +x; `kind`: 0 a ewe, 1 a horned tup, 2 one of the Unseen Flock, masked.
static func _sheep(o: Array, at: Vector3, turn: float, size: float, kind: int, legs := true) -> void:
	var fine: bool = Kit.dressed()
	var f := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * size), at)
	var sub := func(p: Vector3) -> Transform3D: return f * Transform3D(Basis.IDENTITY, p)
	_egg(o, sub.call(Vector3(0, 0.82, 0)), Vector3(0.64, 0.4, 0.42), WOOL)
	if fine:
		for k in 9:
			# The fleece's curls.
			var a := k * 2.4
			_egg(o, sub.call(Vector3(-0.42 + 0.11 * k, 0.94 + 0.12 * sin(k * 1.7), 0.27 * cos(a))), Vector3(0.21, 0.19, 0.2), WOOL.darkened(0.04 * (k % 3)))
	_egg(o, sub.call(Vector3(0.56, 1.02, 0)), Vector3(0.24, 0.27, 0.22), WOOL)
	_egg(o, f * Transform3D(Basis(Vector3.BACK, -0.45), Vector3(0.8, 1.06, 0)), Vector3(0.25, 0.16, 0.145), FACE)
	for s: float in [-1.0, 1.0]:
		_egg(o, f * Transform3D(Basis(Vector3.RIGHT, 0.4 * s), Vector3(0.68, 1.16, 0.22 * s)), Vector3(0.07, 0.045, 0.13), FACE)
		if fine:
			Toff._block(o, sub.call(Vector3(0.88, 1.09, 0.115 * s)), 0.05, 0.045, 0.03, Toff.PAPER)
		if kind == 1:
			# A horn, round on itself.
			var last := Vector3(0.62, 1.24, 0.12 * s)
			for k in 7:
				var a := 0.9 - k * 0.8
				var p := Vector3(0.56 + 0.2 * cos(a + 1.4), 1.12 + 0.2 * sin(a + 1.0), (0.2 + 0.035 * k) * s)
				Toff._bar(o, f * last, f * p, (0.13 - 0.012 * k) * size, STRAW.darkened(0.1 + 0.05 * (k % 2)))
				last = p
		if kind == 2:
			Toff._block(o, f * Transform3D(Basis(Vector3.BACK, 0.7 + 0.25 * s), Vector3(0.52, 1.12, 0.05 * s)), 0.09, 0.5, 0.05, Toff.INDIGO.lightened(0.1), 0.4)
	if kind == 2:
		Toff._block(o, f * Transform3D(Basis(Vector3.BACK, -0.45), Vector3(0.76, 1.03, 0)), 0.13, 0.17, 0.33, Toff.INDIGO.lightened(0.1))
	_egg(o, sub.call(Vector3(-0.66, 0.9, 0)), Vector3(0.12, 0.13, 0.1), WOOL.darkened(0.08))
	if legs:
		for q: Vector2 in [Vector2(0.36, 0.19), Vector2(0.36, -0.19), Vector2(-0.36, 0.19), Vector2(-0.36, -0.19)]:
			Toff._block(o, sub.call(Vector3(q.x, -0.04, q.y)), 0.1, 0.62, 0.1, FACE)


## A round roof with a corner to each of its posts: steep at the top, flat at the eaves, every corner turned up. `r1` is how wide it is open
## at the top, `turn` where the first corner is.
static func _round_roof(o: Array, at: Vector3, r: float, r1: float, h: float, n: int, turn: float, lift: float) -> void:
	var fine: bool = Kit.dressed()
	var cuts := 6 if fine else 2
	var bands := 6 if fine else 3
	var spot := func(t: float, a: float) -> Vector3:
		var c := absf(cos(n * (a - turn) * 0.5))
		var k := pow(c, 4.0) * (1.0 - t) * (1.0 - t)
		var rr := lerpf(r * lerpf(cos(PI / n), 1.0, c * c), r1, t) + 0.25 * k
		return at + Vector3(cos(a) * rr, h * (0.3 * t + 0.7 * t * t) + lift * k, sin(a) * rr)
	var mid := at + Vector3.UP * h * 0.2
	for j in n * cuts:
		var a0 := turn + TAU * j / (n * cuts)
		var a1 := turn + TAU * (j + 1) / (n * cuts)
		var out := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		for i in bands:
			var t0 := float(i) / bands
			var t1 := float(i + 1) / bands
			var col := Toff.TILE.lerp(RIB, 0.45 if i % 2 == 0 else 0.0).darkened(0.05 * (j % 2))
			Toff._quad(o, spot.call(t0, a0), spot.call(t0, a1), spot.call(t1, a1), spot.call(t1, a0), out + Vector3.UP * 0.6, col, mid)
		var e0: Vector3 = spot.call(0.0, a0)
		var e1: Vector3 = spot.call(0.0, a1)
		var drop := Vector3.DOWN * 0.18
		Toff._quad(o, e0, e1, e1 + drop, e0 + drop, out, Color("#5A6896"), mid)
		# The underside: boards that keep under the tiles all the way to the crown.
		for i in range(0, bands, 2 if fine else 1):
			var t0 := float(i) / bands
			var t1 := float(mini(i + (2 if fine else 1), bands)) / bands
			Toff._quad(o, spot.call(t0, a0) + drop, spot.call(t0, a1) + drop, spot.call(t1, a1) + drop, spot.call(t1, a0) + drop, Vector3.DOWN - out * 0.3, Salt.OAK.darkened(0.3 + 0.1 * (j % 2)), mid + Vector3.UP * h * 2.0)
	for j in n:
		var a := turn + TAU * j / n
		var last: Vector3 = spot.call(0.0, a)
		for i in range(1, bands + 1):
			var p: Vector3 = spot.call(float(i) / bands, a)
			Toff._bar(o, last, p + Vector3.UP * 0.05, 0.2, Color("#5A6896"))
			last = p + Vector3.UP * 0.05
		if r > 5.0:
			# The rafter under it.
			last = spot.call(0.0, a) + Vector3.DOWN * 0.3
			for i in range(1, bands + 1):
				var p: Vector3 = spot.call(float(i) / bands, a) + Vector3.DOWN * 0.34
				Toff._bar(o, last, p, 0.2, Salt.OAK)
				last = p


## A stiff sheet of paper hung by its top edge from a to b, `h` long, printed on both sides. `kind`: 0 a page, 1 a title, 2 a picture, 3 bare.
static func _page(o: Array, a: Vector3, b: Vector3, h: float, kind: int, seed_: float) -> void:
	var across := (b - a).normalized()
	var out := across.cross(Vector3.UP).normalized()
	# Its own two faces and not City._cloth: paper has no dyed hem, and `mid` close behind each keeps the ink line even all round.
	var rows := 4 if Kit.dressed() else 1
	for j in rows:
		var p: Array = []
		for e: Array in [[a, j], [b, j], [b, j + 1], [a, j + 1]]:
			var v := float(e[1]) / rows
			p.append((e[0] as Vector3) - Vector3.UP * h * v + out * 0.1 * sin(seed_ * 1.9) * v * v)
		for s: float in [-0.015, 0.015]:
			Toff._quad(o, p[0] + out * s, p[1] + out * s, p[2] + out * s, p[3] + out * s, out * s, Toff.PAPER.darkened(0.05 * absf(sin(seed_))), (a + b) * 0.5 - Vector3.UP * h * 0.5 - out * s * 6.0)
	if not Kit.dressed() or kind == 3:
		return
	var w := a.distance_to(b)
	var ink := func(u: float, v: float, wide: float, high: float, col: Color) -> void:
		var p := a + across * w * u - Vector3.UP * h * v + out * 0.1 * sin(seed_ * 1.9) * v * v
		Toff._block(o, Transform3D(Basis(across, Vector3.UP, across.cross(Vector3.UP)), p - Vector3.UP * high * 0.5), wide * w, high, 0.075, col)
	match kind:
		0:
			for k in 7:
				ink.call(0.5 - 0.06 * float(k % 3 == 2), 0.16 + 0.1 * k, 0.72 - 0.12 * float(k % 3 == 2), 0.028, Toff.INK.lightened(0.12))
		1:
			ink.call(0.5, 0.2, 0.7, 0.1, Toff.INK)
			ink.call(0.5, 0.36, 0.5, 0.05, Toff.INK)
			ink.call(0.5, 0.62, 0.3, 0.17, Toff.INDIGO)
		2:
			ink.call(0.5, 0.36, 0.72, 0.3, Toff.INDIGO)
			ink.call(0.42, 0.34, 0.2, 0.16, Toff.PAPER)
			ink.call(0.5, 0.7, 0.6, 0.03, Toff.INK)


static func _sag(a: Vector3, b: Vector3, deep: float, t: float) -> Vector3:
	return a.lerp(b, t) - Vector3.UP * deep * 4.0 * t * (1.0 - t)


static func _sheets(o: Array, from: Array, to: Array, seed_: int) -> void:
	var a := _on_ground(from)
	var b := _on_ground(to)
	var l := a.distance_to(b)
	for i in 6:
		Toff._bar(o, _sag(a, b, 0.07 * l / 2.0, i / 6.0), _sag(a, b, 0.07 * l / 2.0, (i + 1) / 6.0), 0.035, Toff.INK)
	var n := int(l / 0.95)
	for i in n:
		if (i * 5 + seed_) % 7 == 3:
			continue  # one has been taken down
		var t := (i + 0.5) / n
		var w := 0.31 / l
		_page(o, _sag(a, b, 0.07 * l / 2.0, t - w), _sag(a, b, 0.07 * l / 2.0, t + w), 0.82 + 0.08 * sin(i * 2.7), (i * 3 + seed_) % 4, i + seed_ * 2.3)


## Tufts of fleece on a line, dyed one after another.
static func _fleeces(o: Array, from: Array, to: Array, seed_: int) -> void:
	var a := _on_ground(from)
	var b := _on_ground(to)
	var l := a.distance_to(b)
	var deep := 0.05 * l
	for i in 8:
		Toff._bar(o, _sag(a, b, deep, i / 8.0), _sag(a, b, deep, (i + 1) / 8.0), 0.045, STRAW.darkened(0.3))
	var tones := [WOOL, Toff.INDIGO.lightened(0.16), Toff.SLATE.lightened(0.1), WOOL.darkened(0.1), Toff.INDIGO.lightened(0.02), Toff.PINE]
	var n := int(l / 0.62)
	for i in n:
		var p := _sag(a, b, deep, (i + 0.6) / n)
		var c: Color = tones[(i + seed_ * 2) % tones.size()]
		var s := 0.8 + 0.3 * absf(sin(i * 1.7 + seed_))
		var f := Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3.ONE * s), p)
		_egg(o, City._at(f, 0, -0.15, 0), Vector3(0.18, 0.16, 0.15), c)
		if Kit.dressed():
			# A cloud of it, three more lumps.
			for q: Array in [[-0.13, -0.19, 0.12, 0.11], [0.14, -0.16, 0.11, 0.12], [0.02, -0.28, 0.12, 0.12]]:
				_egg(o, City._at(f, q[0], q[1], 0.02), Vector3(q[2], q[3], 0.11), c.darkened(-0.2 * float(q[1])))


static func _pole(chunk: Dictionary, o: Array, x: float, z: float, h: float) -> void:
	var p := Toff._at(x, z)
	Toff._block(o, Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.3), 0.19, h + 0.3, 0.19, Toff.INK, 0.75)
	Toff._block(o, Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.2), 0.5, 0.62, 0.5, Toff.SLATE, 0.8, Toff.GRIT_LIT)
	Toff._block(o, Transform3D(Basis.IDENTITY, p + Vector3.UP * h), 0.3, 0.12, 0.3, Toff.TILE, 0.4)
	chunk.obstacles.append(Vector3(x, z, 0.17))


static func _bottle(o: Array, at: Vector3, r: float, col: Color) -> void:
	Toff._lathe(o, at, [[r, 0.0], [r, r * 2.6], [r * 0.4, r * 3.7], [r * 0.4, r * 5.0], [0.0, r * 5.0]], 6, [col, col.lightened(0.12), col, Salt.OAK_LIT])


## A handful of straw thrown on the ground.
static func _straw(o: Array, x: float, z: float, r: float, seed_: int) -> void:
	for k in (int(r * 22.0) if Kit.dressed() else 0):
		var a := k * 2.399 + seed_
		var d := r * sqrt((k + 0.5) / (r * 22.0))
		var p := Vector2(x + cos(a) * d, z + sin(a) * d)
		# One face looking up and no ink line: a blade is thinner than the line would be.
		var c := Vector3(p.x, Land.height(p.x, p.y) + 0.07, p.y)
		var u := Vector3(cos(a * 3.1), 0, sin(a * 3.1)) * (0.15 + 0.05 * (k % 3))
		var v := u.cross(Vector3.UP).normalized() * 0.022
		Toff._quad(o, c - u, c + u - v, c + u + v, c - u + v, Vector3.UP, STRAW.lightened(0.1 * (k % 3)), c + Vector3.DOWN)


static func _ground(rect: Rect2, o: Array) -> void:
	# From the road's end to the ring, and past it to the pens.
	City._setts(rect, o, Rect2(497.6, 289.6, 5.6, 16.4), func(p: Vector2) -> float: return 1.9 + 0.5 * sin(p.y * 0.7) - absf(p.x - 500.4 + 0.02 * (305.0 - p.y)))
	City._setts(rect, o, Rect2(495.0, 299.6, 4.4, 5.0), func(p: Vector2) -> float: return p.distance_to(RING) - 4.4 - maxf(0.0, p.y - 302.4) * 1.2)
	# Inkpen Yard.
	City._setts(rect, o, Rect2(265.6, 289.6, 16.0, 9.0), func(p: Vector2) -> float: return (1.0 - Vector2((p.x - 273.4) / 8.2, (p.y - 294.0) / 4.5).length()) * 5.0)


# ---------------------------------------------------------------- Hawton: the Tup Mart

static func _polar(a: float, r: float) -> Vector2:
	return RING + Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a))) * r


static func _ring(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var g := Land.MART_Y
	var c := Vector3(RING.x, g, RING.y)
	# Sawdust, trodden darker where they walk them round.
	Toff._lathe(o, c - Vector3.UP * 0.1, [[4.6, 0.0], [4.4, 0.13], [FLOOR_R, 0.14], [2.6, 0.15], [1.5, 0.155], [0.0, 0.16]], 24 if fine else 12,
		[Toff.SLATE, Toff.SLATE.lerp(Toff.GRIT_LIT, 0.3), STRAW.darkened(0.12), STRAW.darkened(0.3), STRAW.darkened(0.08)])
	_straw(o, RING.x, RING.y, 2.6, 3)
	# The benches, a stride up each, and the rail before them.
	for arc in STANDS:
		var n := 8
		var step: float = (arc[1] - arc[0]) / n
		for i in n:
			var a: float = arc[0] + step * (i + 0.5)
			var yaw := PI * 0.5 - deg_to_rad(a)
			for k in TIERS:
				var r := 4.15 + 0.8 * k
				var p := _polar(a, r)
				var w := 2.0 * (r + 0.4) * tan(deg_to_rad(step * 0.5)) + 0.02
				var top := TIER * (k + 1)
				var f := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, g, p.y))
				var tone := Salt.OAK.lerp(Toff.INK, 0.25 + 0.08 * ((i + k) % 3))
				Toff._block(o, City._at(f, 0, -0.2, 0), w, top + 0.12, 0.8, tone)
				# Two planks to sit on.
				for s: float in [-0.19, 0.2]:
					Toff._block(o, City._at(f, 0, top - 0.08, s), w - 0.03, 0.08, 0.36, Salt.OAK_LIT.darkened(0.07 * ((i * 2 + k + int(s > 0.0)) % 3)))
				chunk.solids.append(Solids.box(p.x, p.y, yaw, w - 0.3, 0.66, -INF, g + top))
			var q := _polar(a, FLOOR_R + 0.1)
			var rf := Transform3D(Basis(Vector3.UP, yaw), Vector3(q.x, g, q.y))
			var rw := 2.0 * (FLOOR_R + 0.1) * tan(deg_to_rad(step * 0.5))
			for y: float in [0.45, 0.85]:
				Toff._block(o, City._at(rf, 0, y, 0), rw + 0.05, 0.1, 0.08, Salt.OAK_LIT)
			Toff._block(o, City._at(rf, rw * 0.5, -0.1, 0), 0.13, 1.15, 0.13, Toff.INK)
			chunk.solids.append(Solids.box(q.x, q.y, yaw, rw, 0.08, -INF, g + 0.95))
			# Boards at the backs of the highest.
			var bp := _polar(a, 4.15 + 0.8 * TIERS - 0.32)
			var bf := Transform3D(Basis(Vector3.UP, yaw), Vector3(bp.x, g - 0.2, bp.y))
			var bw := 2.0 * 6.3 * tan(deg_to_rad(step * 0.5))
			for k in (3 if fine else 1):
				var n1 := 3 if fine else 1
				Toff._block(o, City._at(bf, bw * ((k + 0.5) / n1 - 0.5), 0, 0), bw / n1 - 0.02, 1.46 + 0.1 * absf(sin((i * 3 + k) * 2.3)), 0.09, Salt.OAK.darkened(0.12 + 0.09 * ((i + k * 2) % 3)))
			for y: float in [0.5, 1.28]:
				Toff._block(o, City._at(bf, 0, y, 0.06), bw + 0.04, 0.11, 0.07, Toff.INK)
	# The posts, the beam round their heads, the great roof and the lantern on it.
	var heads: Array = []
	for k in SIDES:
		var a := 18.0 + 36.0 * k
		var p := _polar(a, POST_R)
		var at := Vector3(p.x, g, p.y)
		Toff._block(o, Transform3D(Basis(Vector3.UP, -deg_to_rad(a)), at - Vector3.UP * 0.2), 0.3, ROOF_Y + 0.5, 0.3, Toff.INK, 0.85)
		Toff._block(o, Transform3D(Basis(Vector3.UP, -deg_to_rad(a)), at - Vector3.UP * 0.2), 0.62, 0.6, 0.62, Toff.SLATE, 0.8, Toff.GRIT_LIT)
		chunk.obstacles.append(Vector3(p.x, p.y, 0.24))
		heads.append(at + Vector3.UP * (ROOF_Y - 0.1))
		# A bracket out to the eaves.
		var e := _polar(a, ROOF_R - 0.5)
		Toff._bar(o, at + Vector3.UP * (ROOF_Y - 0.9), Vector3(e.x, g + ROOF_Y - 0.12, e.y), 0.14, Salt.OAK)
		if k % 2 == 0:
			var l := _polar(a, POST_R - 0.45)
			Salt._lantern(o, lamps, Vector3(l.x, g + ROOF_Y - 1.15, l.y), 0.21)
			Toff._bar(o, Vector3(l.x, g + ROOF_Y - 0.7, l.y), Vector3(l.x, g + ROOF_Y - 0.05, l.y), 0.03, Toff.INK)
	for k in SIDES:
		Toff._bar(o, heads[k], heads[(k + 1) % SIDES], 0.24, Toff.INK)
	var top := c + Vector3.UP * (ROOF_Y - 0.05)
	_round_roof(o, top, ROOF_R, 1.6, 2.7, SIDES, deg_to_rad(18.0), 0.75)
	chunk.solids.append([RING.x, RING.y, 1.0, 0.0, ROOF_R - 0.4, 0.0, top.y - 0.1, top.y + 0.1, 2.6, ROOF_R - 0.4])
	for k in SIDES:
		# The crown's lattice, lit from inside.
		var a := deg_to_rad(18.0 + 36.0 * k)
		Toff._box(o, top + Vector3(cos(a) * 1.5, 2.45, sin(a) * 1.5), Vector3(0.14, 1.05, 0.14), Toff.INK)
	Toff._lathe(lamps, top + Vector3.UP * 2.6, [[1.36, 0.0], [1.36, 0.8]], SIDES, [Salt.LAMP])
	Toff._lathe(o, top + Vector3.UP * 2.5, [[1.7, 0.0], [1.7, 0.16], [1.3, 0.2]], SIDES, [Toff.INK])
	_round_roof(o, top + Vector3.UP * 3.4, 2.75, 0.18, 1.7, SIDES, deg_to_rad(18.0), 0.4)
	_vane(o, top + Vector3.UP * 5.0)
	_box_seat(chunk, o, lamps, g)
	# Bidders. Two have been here all day and own a third of Hawton.
	var b0 := _polar(222.0, 5.75)
	_sheep(o, Vector3(b0.x, g + TIER * 3.0, b0.y), -222.0 + 180.0, 0.85, 0)
	var b1 := _polar(122.0, 4.95)
	_sheep(o, Vector3(b1.x, g + TIER * 2.0, b1.y), -122.0 + 180.0, 0.8, 0)
	# Along the eaves between the posts, short curtains of indigo and paper; none over the way in.
	for k in SIDES:
		var a := 18.0 + 36.0 * k
		if a < 60.0 or a > 280.0:
			continue
		for i in 5:
			var p0 := _polar(a + 36.0 * (i + 0.14) / 5.0, POST_R - 0.1)
			var p1 := _polar(a + 36.0 * (i + 0.86) / 5.0, POST_R - 0.1)
			var out := _polar(a + 36.0 * (i + 0.5) / 5.0, 1.0) - RING
			City._cloth(o, Vector3(p0.x, g + ROOF_Y - 0.2, p0.y), Vector3(p1.x, g + ROOF_Y - 0.2, p1.y), 0.62 + 0.08 * (i % 2), Vector3(out.x, 0, out.y), 0.1, 0.0,
				Toff.PAPER.darkened(0.06) if (i + k) % 4 == 0 else Toff.INDIGO.lightened(0.05 + 0.05 * (i % 2)), i + k * 1.3)


## The brass tup on the roof: he turns to face the money.
static func _vane(o: Array, at: Vector3) -> void:
	Toff._bar(o, at - Vector3.UP * 0.4, at + Vector3.UP * 0.75, 0.09, Toff.INK)
	var f := Transform3D(Basis(Vector3.UP, 0.5), at + Vector3.UP * 0.6)
	_egg(o, City._at(f, 0, 0.42, 0), Vector3(0.52, 0.3, 0.16), Toff.BRASS)
	_egg(o, City._at(f, 0.56, 0.72, 0), Vector3(0.22, 0.16, 0.12), Toff.BRASS)
	for x: float in [-0.32, -0.16, 0.2, 0.34]:
		Toff._block(o, City._at(f, x, -0.05, 0), 0.07, 0.36, 0.07, Toff.BRASS.darkened(0.12))
	var last := Vector3(0.52, 0.9, 0.1)
	for k in 6:
		var a := 1.2 + k * 0.85
		var p := Vector3(0.42 + 0.2 * cos(a), 0.74 + 0.2 * sin(a), 0.1)
		Toff._bar(o, f * last, f * p, 0.08, Toff.BRASS.darkened(0.2))
		last = p


## Fast Eddie's box: a pulpit with a curled hood, a cloth down its front, the ledger, the gavel, and the lots chalked up behind him.
static func _box_seat(chunk: Dictionary, o: Array, lamps: Array, g: float) -> void:
	var f := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(RING.x - 4.55, g, RING.y))
	Toff._block(o, City._at(f, 0, -0.2, 0), 2.3, 1.2, 1.7, Salt.OAK.darkened(0.3), 1.0, Salt.OAK_LIT)
	Toff._block(o, City._at(f, 0, 0.9, 0.8), 2.4, 0.95, 0.16, Salt.OAK)
	Toff._block(o, City._at(f, 0, 1.8, 0.76), 2.6, 0.1, 0.55, Salt.OAK_LIT)
	for s: float in [-1.0, 1.0]:
		Toff._block(o, City._at(f, 1.12 * s, -0.1, 0.8), 0.18, 3.0, 0.18, Toff.INK)
		Toff._block(o, City._at(f, 1.12 * s, -0.1, -0.8), 0.18, 3.0, 0.18, Toff.INK)
		Toff._block(o, City._at(f, 1.12 * s, 0.9, 0), 0.12, 0.85, 1.6, Salt.OAK)
	chunk.solids.append(Solids.box(RING.x - 4.55, RING.y, PI * 0.5, 2.4, 1.8, -INF, g + 1.85))
	City._cloth(o, f * Vector3(-0.8, 1.78, 0.92), f * Vector3(0.8, 1.78, 0.92), 1.15, f.basis.z, 0.06, 0.02, Toff.INDIGO.lightened(0.06), 2.0)
	# A paper gavel on the cloth.
	Toff._block(o, City._at(f, 0, 1.38, 0.97), 0.5, 0.2, 0.05, Toff.PAPER)
	Toff._block(o, City._at(f, 0, 0.92, 0.985), 0.09, 0.5, 0.05, Toff.PAPER)
	# The ledger, open, and the real gavel.
	for s: float in [-1.0, 1.0]:
		Toff._block(o, f * Transform3D(Basis(Vector3.BACK, 0.14 * s), Vector3(-0.35 + 0.2 * s, 1.92, 0.74)), 0.38, 0.05, 0.44, Toff.PAPER)
	Toff._bar(o, f * Vector3(0.55, 1.97, 0.62), f * Vector3(0.75, 1.97, 0.95), 0.05, Salt.OAK)
	Toff._bar(o, f * Vector3(0.42, 1.98, 0.56), f * Vector3(0.68, 1.98, 0.62), 0.16, Toff.INK)
	Salt._tiles(o, f.origin.x, g + 2.85, f.origin.z, 3.3, 2.6, 0.75, 1.5, PI * 0.5)
	# The board of lots: every one is crossed out but his own hat.
	Toff._block(o, City._at(f, 0, 1.15, -0.86), 2.1, 1.35, 0.08, Color("#262B3A"))
	for k in 5:
		Toff._block(o, City._at(f, -0.25 + 0.1 * (k % 2), 1.32 + 0.22 * k, -0.8), 1.1 - 0.2 * (k % 2), 0.05, 0.03, City.CHALK)
		Toff._block(o, City._at(f, 0.72, 1.3 + 0.22 * k, -0.8), 0.14, 0.09, 0.03, City.CHALK)
	Salt._lantern(o, lamps, f * Vector3(1.45, 2.05, 0.9), 0.19)
	Toff._bar(o, f * Vector3(1.45, 2.47, 0.9), f * Vector3(1.45, 2.85, 0.9), 0.03, Toff.INK)


## A hurdle of ash rails from a to b, on the ground, that stops a body.
static func _hurdle(chunk: Dictionary, o: Array, a: Vector2, b: Vector2) -> void:
	var pa := Toff._at(a.x, a.y)
	var pb := Toff._at(b.x, b.y)
	var n := maxi(1, int(round(a.distance_to(b) / 1.9)))
	for i in n + 1:
		var p := pa.lerp(pb, float(i) / n)
		Toff._block(o, Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.2), 0.15, 1.42 + 0.08 * (i % 2), 0.15, Salt.OAK, 0.85, Toff.PAPER.darkened(0.2))
	for y: float in [0.22, 0.52, 0.82, 1.1]:
		Toff._bar(o, pa + Vector3.UP * y, pb + Vector3.UP * (y + 0.03 * sin(y * 9.0)), 0.085, Salt.OAK_LIT.darkened(0.06 * fposmod(y * 10.0, 3.0)))
	for i in (n if Kit.dressed() else 0):
		Toff._bar(o, pa.lerp(pb, (i + 0.08) / n) + Vector3.UP * 0.2, pa.lerp(pb, (i + 0.92) / n) + Vector3.UP * 1.1, 0.06, Salt.OAK_LIT)
	var mid := (a + b) * 0.5
	chunk.solids.append(Solids.box(mid.x, mid.y, atan2(-(b - a).y, (b - a).x), a.distance_to(b), 0.1, -INF, maxf(pa.y, pb.y) + 1.2))


static func _pens(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	for i in PENS.size():
		var p: Array = PENS[i]
		_hurdle(chunk, o, Vector2(p[0], p[3]), Vector2(p[1], p[3]))
		_hurdle(chunk, o, Vector2(p[0], p[2]), Vector2(p[1], p[2]))
		_hurdle(chunk, o, Vector2(p[0], p[2]), Vector2(p[0], p[3]))
		_hurdle(chunk, o, Vector2(p[1], p[2]), Vector2(p[1], p[3]))
		_straw(o, (p[0] + p[1]) * 0.5, (p[2] + p[3]) * 0.5, 1.9, i)
	for s: Array in SHEEP:
		_sheep(o, Toff._at(s[0], s[1]), s[2], s[3], s[4])
	# A lean-to over the back of each side pen; on one of them, one of Marigold's.
	for i: int in [0, 2]:
		var p: Array = PENS[i]
		var x: float = (p[0] + p[1]) * 0.5
		var g := Land.height(x, p[2])
		for s: float in [-1.0, 1.0]:
			Toff._box(o, Vector3(x + 1.7 * s, g - 0.2, p[2] + 0.1), Vector3(0.16, 2.2, 0.16), Toff.INK)
			Toff._box(o, Vector3(x + 1.7 * s, g - 0.2, p[2] + 1.9), Vector3(0.16, 2.6, 0.16), Toff.INK)
		_lean(o, Transform3D(Basis.IDENTITY, Vector3(x, g, p[2] + 1.0)), 4.3, 2.7, 1.95, 2.55, 0.28)
	var hid := Toff._at(505.2, 285.7)
	_sheep(o, hid + Vector3.UP * 2.3, -118.0, 0.8, 2, false)
	# The champion: a stone step, clean straw, a roof of his own with a cloth behind him, and a rope to keep the envious off.
	var c: Array = PENS[1]
	var x: float = (c[0] + c[1]) * 0.5
	var z: float = (c[2] + c[3]) * 0.5
	var g := Land.height(x, z)
	Toff._box(o, Vector3(x, g - 0.3, z - 0.1), Vector3(4.0, 0.46, 3.6), Toff.SLATE, 0.0, STRAW)
	Toff._box(o, Vector3(x, g - 0.3, z - 0.1), Vector3(4.3, 0.4, 3.9), Toff.SLATE, 0.0, Toff.GRIT_LIT)
	_straw(o, x, z, 1.8, 9)
	for q: Vector2 in [Vector2(c[0], c[2]), Vector2(c[1], c[2]), Vector2(c[0], c[3]), Vector2(c[1], c[3])]:
		var at := Vector3(q.x, g, q.y)
		Toff._box(o, at - Vector3.UP * 0.3, Vector3(0.26, 3.5, 0.26), Toff.INK)
		Toff._box(o, at - Vector3.UP * 0.3, Vector3(0.5, 0.75, 0.5), Toff.SLATE, 0.0, Toff.GRIT_LIT)
		chunk.obstacles.append(Vector3(q.x, q.y, 0.2))
	for zz: float in [c[2], c[3]]:
		Toff._bar(o, Vector3(c[0] - 0.5, g + 3.0, zz), Vector3(c[1] + 0.5, g + 3.0, zz), 0.24, Toff.INK)
	Salt._tiles(o, x, g + 3.15, z, 7.0, 6.6, 2.1, 3.0)
	if fine:
		Salt._ribs(o, x, g + 3.15, z, 7.0, 6.6, 2.1, 3.0, 0.9)
	for i in 5:
		# The cloth behind him: indigo, a paper ring on the middle one.
		var x0: float = c[0] + 0.3 + 0.89 * i
		City._cloth(o, Vector3(x0, g + 2.95, c[2] + 0.12), Vector3(x0 + 0.84, g + 2.95, c[2] + 0.12), 1.75, Vector3.BACK, 0.08, 0.03, Toff.INDIGO.lightened(0.04 + 0.05 * (i % 2)), i)
	for k in 10:
		var a := TAU * k / 10.0
		Toff._bar(o, Vector3(x + cos(a) * 0.36, g + 2.1 + sin(a) * 0.36, c[2] + 0.24), Vector3(x + cos(a + 0.63) * 0.36, g + 2.1 + sin(a + 0.63) * 0.36, c[2] + 0.24), 0.09, Toff.PAPER)
	_sheep(o, Vector3(CHAMPION[0], g + 0.16, CHAMPION[1]), CHAMPION[2], CHAMPION[3], CHAMPION[4])
	for s: float in [-1.0, 1.0]:
		Salt._lantern(o, lamps, Vector3(x + 2.1 * s, g + 2.1, c[3] + 0.3), 0.2)
		Toff._bar(o, Vector3(x + 2.1 * s, g + 2.55, c[3] + 0.3), Vector3(x + 2.1 * s, g + 2.98, c[3] + 0.1), 0.03, Toff.INK)
	# The rosette, on the board over his gate with his name under it: pleats, a paper button, two tails.
	var r := Vector3(x, g + 2.72, c[3] + 0.2)
	Toff._box(o, Vector3(x, g + 2.42, c[3] + 0.04), Vector3(1.9, 0.56, 0.1), Salt.OAK_LIT)
	Toff._box(o, Vector3(x, g + 2.37, c[3] + 0.04), Vector3(2.06, 0.08, 0.14), Toff.INK)
	for s: float in [-0.75, 0.75]:
		Toff._bar(o, Vector3(x + s, g + 2.9, c[3] + 0.05), Vector3(x + s, g + 3.0, c[3] + 0.05), 0.05, Toff.INK)
		for k in 2:
			Toff._box(o, Vector3(x + s * 0.86, g + 2.58 + 0.18 * k, c[3] + 0.1), Vector3(0.36, 0.06, 0.03), Toff.INK)
	for s: float in [-1.0, 1.0]:
		Toff._block(o, Transform3D(Basis(Vector3.BACK, PI + 0.22 * s), r + Vector3(0.05 * s, -0.12, 0)), 0.13, 0.66, 0.035, Toff.RED.darkened(0.1), 1.25)
	for k in 14:
		var a := TAU * k / 14.0
		var b := TAU * (k + 1) / 14.0
		Toff._tri(o, r + Vector3(0, 0, 0.09), r + Vector3(cos(a) * 0.34, sin(a) * 0.34, 0.02 + 0.05 * (k % 2)), r + Vector3(cos(b) * 0.34, sin(b) * 0.34, 0.02 + 0.05 * ((k + 1) % 2)), Vector3.BACK, Toff.RED if k % 2 else Toff.RED.lightened(0.1), r)
	_egg(o, Transform3D(Basis.IDENTITY, r + Vector3(0, 0, 0.08)), Vector3(0.14, 0.14, 0.05), Toff.PAPER)
	var last := Vector3.ZERO
	for k in 4:
		var p := Toff._at(497.9 + 1.75 * k, 290.0)
		Toff._lathe(o, p, [[0.2, 0.0], [0.17, 0.07], [0.05, 0.1], [0.05, 0.92], [0.09, 0.98], [0.0, 1.06]], 7, [Toff.INK])
		chunk.obstacles.append(Vector3(p.x, p.z, 0.08))
		p += Vector3.UP * 0.92
		if k > 0:
			for i in 5:
				Toff._bar(o, _sag(last, p, 0.2, i / 5.0), _sag(last, p, 0.2, (i + 1) / 5.0), 0.07, Toff.PAPER.darkened(0.12) if i % 2 else Toff.INDIGO.lightened(0.12))
		last = p


## A single slope of tiles over w by d about `f` (its low side at -z), hollow in the middle and turned up at the front corners.
static func _lean(o: Array, f: Transform3D, w: float, d: float, low: float, high: float, lift: float) -> void:
	var fine: bool = Kit.dressed()
	var nx := 6 if fine else 2
	var nz := 5 if fine else 2
	var spot := func(i: int, j: int) -> Vector3:
		var u := 2.0 * i / nx - 1.0
		var t := float(j) / nz
		return f * Vector3(u * w * 0.5 * (1.0 + 0.04 * t), lerpf(low, high, t * (0.7 + 0.3 * t)) + lift * u * u * u * u * (0.35 + 0.65 * t), (t - 0.5) * d)
	var up: Vector3 = f.basis * Vector3(0, 1, -0.3)
	var drop := Vector3.DOWN * 0.14
	for i in nx:
		for j in nz:
			var a: Vector3 = spot.call(i, j)
			var b: Vector3 = spot.call(i + 1, j)
			var c: Vector3 = spot.call(i + 1, j + 1)
			var e: Vector3 = spot.call(i, j + 1)
			Toff._quad(o, a, b, c, e, up, Toff.TILE.lerp(RIB, 0.4 * float((i + j) % 2)), (a + c) * 0.5 - up)
			Toff._quad(o, a + drop, b + drop, c + drop, e + drop, -up, Salt.OAK.darkened(0.5), (a + c) * 0.5 + up)
		for j: int in [0, nz]:
			var a: Vector3 = spot.call(i, j)
			var b: Vector3 = spot.call(i + 1, j)
			Toff._quad(o, a, b, b + drop, a + drop, f.basis.z * (1.0 if j > 0 else -1.0), Color("#5A6896"), f.origin)
	for j in nz:
		for i: int in [0, nx]:
			var a: Vector3 = spot.call(i, j)
			var b: Vector3 = spot.call(i, j + 1)
			Toff._quad(o, a, b, b + drop, a + drop, f.basis.x * (1.0 if i > 0 else -1.0), Color("#5A6896"), f.origin)
	for i in (int(w / 0.55) if fine else 0):
		var u := (i + 0.5) / int(w / 0.55) * nx
		var i0 := int(u)
		var last := Vector3.ZERO
		for j in nz + 1:
			var p: Vector3 = (spot.call(i0, j) as Vector3).lerp(spot.call(i0 + 1, j), u - i0) + Vector3.UP * 0.03
			if j > 0:
				Toff._bar(o, last, p, 0.09, RIB)
			last = p


## The weighing gallows: a beam hung in a gate. A sheep in a sling is winning against every stone they have.
static func _scale(chunk: Dictionary, o: Array) -> void:
	var g := Land.height(SCALE.x, SCALE.y)
	var c := Vector3(SCALE.x, g, SCALE.y)
	for s: float in [-1.0, 1.0]:
		Toff._bar(o, c + Vector3(1.0 * s, -0.2, 0), c + Vector3(0.75 * s, 4.1, 0), 0.28, Toff.INK)
		Toff._block(o, Transform3D(Basis.IDENTITY, c + Vector3(1.0 * s, -0.2, 0)), 0.7, 0.62, 0.7, Toff.SLATE, 0.8, Toff.GRIT_LIT)
		Toff._bar(o, c + Vector3(0, 4.12, 0), c + Vector3(1.55 * s, 4.42, 0), 0.3, Toff.INK)
		Toff._bar(o, c + Vector3(1.0 * s, 0.4, 0), c + Vector3(0.96 * s, 0.4, 0.95 * s), 0.12, Salt.OAK)
		chunk.obstacles.append(Vector3(SCALE.x + s, SCALE.y, 0.28))
	Toff._bar(o, c + Vector3(-0.95, 3.45, 0), c + Vector3(0.95, 3.45, 0), 0.2, Salt.OAK)
	# The beam, down at the sheep's end.
	var hub := c + Vector3(0, 2.95, 0)
	Toff._bar(o, hub, hub + Vector3.UP * 0.5, 0.06, Toff.INK)
	var low := hub + Vector3(0, -0.36, 1.75)
	var high := hub + Vector3(0, 0.36, -1.75)
	Toff._bar(o, low + Vector3(0, -0.02, 0.1), high + Vector3(0, 0.02, -0.1), 0.17, Salt.OAK_LIT)
	_egg(o, Transform3D(Basis.IDENTITY, hub), Vector3(0.16, 0.16, 0.16), Toff.INK)
	var hung := low - Vector3.UP * 1.75
	_sheep(o, hung + Vector3(0, -0.05, 0), 194.0, 0.9, 0)
	for s: float in [-1.0, 1.0]:
		Toff._bar(o, low, hung + Vector3(0.28 * s, 1.0, 0.36), 0.04, STRAW)
		Toff._bar(o, low, hung + Vector3(0.28 * s, 1.0, -0.36), 0.04, STRAW)
	City._cloth(o, hung + Vector3(-0.32, 0.86, 0.43), hung + Vector3(0.36, 0.86, 0.35), 0.5, Vector3.BACK, -0.2, 0.05, Toff.INDIGO.lightened(0.1), 1.0)
	City._cloth(o, hung + Vector3(-0.2, 0.86, -0.4), hung + Vector3(0.42, 0.86, -0.46), 0.5, Vector3.FORWARD, -0.2, 0.05, Toff.INDIGO.lightened(0.1), 3.0)
	var pan := high - Vector3.UP * 1.7
	Toff._lathe(o, pan, [[0.0, 0.0], [0.5, 0.02], [0.62, 0.1], [0.56, 0.1], [0.0, 0.05]], 10, [Toff.INK])
	for k in 3:
		Toff._bar(o, high, pan + Vector3(cos(k * 2.09) * 0.58, 0.1, sin(k * 2.09) * 0.58), 0.03, Toff.INK)
	for k in 6:
		Toff._lathe(o, pan + Vector3(0.22 * cos(k * 2.1), 0.06 + 0.24 * (k / 3), 0.22 * sin(k * 2.1)), [[0.2, 0.0], [0.21, 0.14], [0.12, 0.22], [0.0, 0.24]], 7, [Toff.SLATE.lightened(0.06 * (k % 3))])
	# More stones waiting on the ground.
	for k in 4:
		Toff._lathe(o, c + Vector3(0.7 - 0.3 * (k % 2), 0.0, -2.75 - 0.4 * (k / 2)), [[0.2, 0.0], [0.21, 0.14], [0.12, 0.22], [0.0, 0.24]], 7, [Toff.SLATE.lightened(0.05 * k)])
	chunk.obstacles.append(Vector3(low.x, low.z, 0.6))
	chunk.obstacles.append(Vector3(high.x, high.z, 0.5))


## Straw bales by the ring, and somebody behind them who is not there.
static func _bales(chunk: Dictionary, o: Array) -> void:
	var f := City._stand(BALES.x, BALES.y, 32.0)
	for q: Array in [[-0.75, 0.0, 0.0, 0.04], [0.75, 0.0, 0.05, -0.06], [0.0, 0.0, -1.0, 0.1], [-0.1, 0.72, -0.05, 0.16]]:
		var b := f * Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], float(q[1]) - 0.04, q[2]))
		Toff._block(o, b, 1.42, 0.74, 0.86, STRAW.darkened(0.05 + 0.04 * float(q[1] > 0.0)), 0.98, STRAW.lightened(0.12))
		for s: float in [-0.4, 0.4]:
			Toff._block(o, City._at(b, s, -0.01, 0), 0.06, 0.77, 0.89, Salt.OAK)
		for k in (9 if Kit.dressed() else 0):
			Toff._block(o, b * Transform3D(Basis(Vector3.BACK, 0.8 * sin(k * 2.0)), Vector3(-0.6 + 0.15 * k, 0.6 + 0.1 * sin(k * 3.1), 0.41)), 0.03, 0.26, 0.05, STRAW.lightened(0.2))
	_straw(o, BALES.x + 0.6, BALES.y + 1.2, 1.3, 7)
	_sheep(o, f * Vector3(1.0, 0.0, -1.25), 40.0, 0.85, 2)
	chunk.solids.append(Solids.box(BALES.x, BALES.y, deg_to_rad(32.0), 2.9, 0.86, -INF, f.origin.y + 0.7))
	var hid := f * Vector3(1.0, 0.0, -1.25)
	chunk.obstacles.append(Vector3(hid.x, hid.z, 0.5))


## Marigold's van: a shepherd's hut on four wheels under a barrel roof, a step at its door and a lantern over it.
static func _van(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var f := City._stand(VAN[0], VAN[1], VAN[2])
	var w := 4.2
	var d := 2.3
	Toff._block(o, City._at(f, 0, 0.72, 0), w + 0.2, 0.2, d + 0.1, Toff.INK)
	var n := 11 if fine else 1
	for i in n:
		for s: float in [-1.0, 1.0]:
			Toff._block(o, City._at(f, -w * 0.5 + w * (i + 0.5) / n, 0.9, (d * 0.5 - 0.06) * s), w / n - 0.02, 1.62, 0.1, Toff.PINE.darkened(0.12 + 0.06 * (i % 3)))
	for s: float in [-1.0, 1.0]:
		for i in (7 if fine else 1):
			# The ends: boards, a rail across, and a small lit window.
			var bw := (d - 0.1) / (7 if fine else 1)
			Toff._block(o, City._at(f, (w * 0.5 - 0.05) * s, 0.9, -(d - 0.1) * 0.5 + bw * (i + 0.5)), 0.1, 1.6, bw - 0.02, Toff.PINE.darkened(0.14 + 0.07 * (i % 3)))
		for y: float in [0.95, 2.38]:
			Toff._block(o, City._at(f, w * 0.5 * s, y, 0), 0.12, 0.13, d + 0.06, Toff.INK)
		for z: float in [-1.0, 1.0]:
			Toff._block(o, City._at(f, w * 0.5 * s, 0.9, (d * 0.5 - 0.03) * z), 0.16, 1.6, 0.14, Toff.INK)
		Toff._block(lamps, City._at(f, w * 0.5 * s, 1.48, 0), 0.13, 0.55, 0.55, Salt.LAMP)
		for q: Array in [[1.42, 0.09, 0.75], [2.03, 0.09, 0.75], [1.72, 0.06, 0.6]]:
			Toff._block(o, City._at(f, w * 0.5 * s, q[0], 0), 0.17, q[1], q[2], Toff.INK)
		for z: float in [-0.32, 0.0, 0.32]:
			Toff._block(o, City._at(f, w * 0.5 * s, 1.44, z), 0.17, 0.62, 0.07, Toff.INK)
		for x: float in [-1.4, 1.4]:
			var hub := f * Vector3(x, 0.5, (d * 0.5 + 0.08) * s)
			var ax: Vector3 = f.basis.z * 0.06
			for k in (12 if fine else 7):
				var m := 12 if fine else 7
				var a := TAU * k / m
				var b := TAU * (k + 1) / m
				var p := f.basis * Vector3(cos(a), sin(a), 0) * 0.52
				var q := f.basis * Vector3(cos(b), sin(b), 0) * 0.52
				Toff._bar(o, hub + p, hub + q, 0.11, Toff.INK)
				if k % 2 == 0:
					Toff._bar(o, hub, hub + p, 0.06, Salt.OAK_LIT)
			Toff._bar(o, hub - ax, hub + ax * 1.5, 0.16, Salt.OAK)
	# The barrel roof.
	var m := 8 if fine else 4
	for k in m:
		var a0 := PI * k / m
		var a1 := PI * (k + 1) / m
		var p0 := Vector3(0, 2.42 + 0.78 * sin(a0), cos(a0) * (d * 0.5 + 0.28))
		var p1 := Vector3(0, 2.42 + 0.78 * sin(a1), cos(a1) * (d * 0.5 + 0.28))
		var out := f.basis * Vector3(0, sin((a0 + a1) * 0.5), cos((a0 + a1) * 0.5))
		var x := Vector3(w * 0.5 + 0.35, 0, 0)
		Toff._quad(o, f * (p0 - x), f * (p0 + x), f * (p1 + x), f * (p1 - x), out, Toff.TILE.lerp(RIB, 0.5 * (k % 2)), f * Vector3(0, 2.4, 0))
		Toff._quad(o, f * (p0 - x), f * (p0 + x), f * (p1 + x), f * (p1 - x), -out, Salt.OAK.darkened(0.5), f * ((p0 + p1) * 0.5) + out * 3.0)
		for s: float in [-1.0, 1.0]:
			Toff._tri(o, f * (p0 + x * s * 0.88), f * (p1 + x * s * 0.88), f * (Vector3(0, 2.4, 0) + x * s * 0.88), f.basis.x * s, Toff.INDIGO, f * Vector3(0, 2.4, 0))
			Toff._bar(o, f * (p0 + x * s), f * (p1 + x * s), 0.1, Color("#5A6896"))
	# Door and window on the side that looks at the ring.
	Toff._block(o, City._at(f, -0.9, 0.9, d * 0.5), 0.95, 1.6, 0.08, Toff.INK)
	Toff._block(o, City._at(f, -0.9, 0.95, d * 0.5 + 0.04), 0.76, 1.46, 0.06, Toff.INDIGO.lightened(0.12))
	for y: float in [1.1, 1.75, 2.2]:
		Toff._block(o, City._at(f, -0.9, y, d * 0.5 + 0.06), 0.76, 0.07, 0.06, Toff.INK)
	Toff._block(o, City._at(f, -0.62, 1.55, d * 0.5 + 0.1), 0.06, 0.16, 0.08, Toff.PAPER)
	var win := City._at(f, 0.85, 1.35, d * 0.5 - 0.04)
	Salt._window(o, lamps, win, 0.85, 0.75, true)
	for q: Array in [[-0.25, 0.19, 0.36, 0.1], [0.86, 0.28, 0.23, 0.05]]:
		# Oak over the stone sill and head: it is a van.
		Toff._block(o, City._at(win, 0, q[0], q[3]), 1.31, q[1], q[2], Salt.OAK)
	for s: float in [-0.38, 0.38]:
		Toff._bar(o, f * Vector3(-0.9 + s, 0.74, d * 0.5 + 0.06), f * Vector3(-0.9 + s, -0.14, d * 0.5 + 1.08), 0.09, Toff.INK)
	for k in 3:
		Toff._block(o, City._at(f, -0.9, 0.52 - 0.26 * k, d * 0.5 + 0.35 + 0.3 * k), 0.9, 0.07, 0.3, Salt.OAK_LIT)
	Salt._lantern(o, lamps, f * Vector3(-1.75, 1.75, d * 0.5 + 0.3), 0.17)
	Toff._block(o, City._at(f, 1.5, 2.9, -0.4), 0.2, 0.9, 0.2, Toff.INK)
	Toff._block(o, City._at(f, 1.5, 3.8, -0.4), 0.36, 0.1, 0.36, Toff.INK, 0.5)
	Toff._bar(o, f * Vector3(w * 0.5, 0.75, 0), f * Vector3(w * 0.5 + 1.5, 0.12, 0), 0.1, Salt.OAK)
	chunk.solids.append(Solids.box(VAN[0], VAN[1], deg_to_rad(VAN[2]), w + 0.3, d + 0.4, -INF, f.origin.y + 2.6, 0.5))


# ---------------------------------------------------------------- Howarth: Inkpen Yard

static func _hall(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var x: float = HALL[0]
	var z: float = HALL[1]
	var w: float = HALL[2]
	var d: float = HALL[3]
	var h: float = HALL[4]
	var g := Land.INKPEN_Y
	# A floor of flags, worn and inked.
	Toff._box(o, Vector3(x, g - 0.7, z + 0.1), Vector3(w + 0.9, 0.74, d + 0.8), Toff.SLATE.darkened(0.25))
	if fine:
		for i in 9:
			for k in 7:
				var q := Vector3(x - w * 0.5 + (i + 0.5) * w / 9.0, g - 0.1, z - d * 0.5 + (k + 0.5) * d / 7.0 + 0.1)
				Toff._box(o, q, Vector3(w / 9.0 - 0.05, 0.155 + 0.01 * ((i * 3 + k) % 3), d / 7.0 - 0.05), Toff.SLATE.lerp(Toff.GRIT_LIT, 0.4 * absf(sin(i * 5.1 + k * 3.7))).darkened(0.12))
	for p: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(-0.5, -0.5), Vector2(-0.17, -0.5), Vector2(0.17, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.0), Vector2(0.5, 0.0)]:
		var q := Vector3(x + p.x * w, g, z + p.y * d)
		Toff._box(o, q - Vector3.UP * 0.3, Vector3(0.3, h + 0.3, 0.3), Toff.INK)
		Toff._block(o, Transform3D(Basis.IDENTITY, q - Vector3.UP * 0.3), 0.66, 0.75, 0.66, Toff.SLATE, 0.8, Toff.GRIT_LIT)
		chunk.obstacles.append(Vector3(q.x, q.z, 0.22))
		if p.y > 0.4:
			# Knees under the long beam.
			Toff._bar(o, q + Vector3(0, h - 1.2, 0), q + Vector3(-signf(p.x) * 1.2, h - 0.2, 0), 0.18, Salt.OAK)
			Toff._bar(o, q + Vector3(0, h - 0.95, 0), q + Vector3(0, h - 0.2, 0.9), 0.16, Salt.OAK)
	for s: float in [-0.5, 0.5]:
		Toff._bar(o, Vector3(x - w * 0.5 - 0.7, g + h - 0.12, z + d * s), Vector3(x + w * 0.5 + 0.7, g + h - 0.12, z + d * s), 0.32, Toff.INK)
		Toff._bar(o, Vector3(x + w * s, g + h - 0.12, z - d * 0.5 - 0.6), Vector3(x + w * s, g + h - 0.12, z + d * 0.5 + 0.6), 0.26, Toff.INK)
	# The back wall and the west one: planks, with paper windows; the east side only half way up.
	for i in (17 if fine else 1):
		var n := 17 if fine else 1
		Toff._box(o, Vector3(x - w * 0.5 + w * (i + 0.5) / n, g - 0.4, z - d * 0.5), Vector3(w / n - 0.02, h + 0.2, 0.12), Salt.OAK.lerp(Toff.INK, 0.35 + 0.1 * (i % 3)))
	for i in (12 if fine else 1):
		var n := 12 if fine else 1
		Toff._box(o, Vector3(x - w * 0.5, g - 0.4, z - d * 0.5 + (d * 0.72) * (i + 0.5) / n), Vector3(0.12, h + 0.2, d * 0.72 / n - 0.02), Salt.OAK.lerp(Toff.INK, 0.35 + 0.1 * (i % 3)))
		Toff._box(o, Vector3(x + w * 0.5, g - 0.4, z - d * 0.5 + (d * 0.6) * (i + 0.5) / n), Vector3(0.12, 1.55, d * 0.6 / n - 0.02), Salt.OAK.lerp(Toff.INK, 0.3 + 0.1 * (i % 3)))
	Toff._box(o, Vector3(x + w * 0.5, g + 1.12, z - d * 0.2), Vector3(0.26, 0.1, d * 0.6), Salt.OAK_LIT)
	chunk.solids.append(Solids.box(x, z - d * 0.5, 0.0, w, 0.2, -INF, g + h))
	chunk.solids.append(Solids.box(x - w * 0.5, z - d * 0.14, 0.0, 0.2, d * 0.72, -INF, g + h))
	chunk.solids.append(Solids.box(x + w * 0.5, z - d * 0.2, 0.0, 0.2, d * 0.6, -INF, g + 1.2))
	for k: float in [-3.1, 3.1]:
		Salt._window(o, lamps, Salt._on(0, x + k, g + 2.0, z - d * 0.5 + 0.04), 1.7, 0.95, true)
		Salt._window(o, lamps, Salt._on(2, x + k, g + 2.0, z - d * 0.5 - 0.04), 1.7, 0.95, true)
	# The roof, and over the press a second one, for the screw is taller than the hall.
	Salt._tiles(o, x, g + h, z, w + 2.9, d + 2.9, 2.9, 6.2)
	Toff._box(o, Vector3(x, g + h + 1.5, z), Vector3(4.6, 1.75, 2.0), Toff.INK)
	for k in 9:
		Toff._box(o, Vector3(x - 2.0 + 0.5 * k, g + h + 2.35, z), Vector3(0.12, 0.8, 2.12), Salt.OAK_LIT)
	Toff._box(lamps, Vector3(x, g + h + 2.42, z), Vector3(4.2, 0.62, 2.04), Salt.LAMP)
	Salt._tiles(o, x, g + h + 3.2, z, 6.4, 4.0, 1.6, 3.4)
	if fine:
		Salt._ribs(o, x, g + h, z, w + 2.9, d + 2.9, 2.9, 6.2, 0.9)
		Salt._ribs(o, x, g + h + 3.2, z, 6.4, 4.0, 1.6, 3.4, 0.8)
	chunk.solids.append(Solids.box(x, z, 0.0, w + 1.8, d + 1.8, g + h - 0.1, g + h + 0.3, 2.4))
	for px: float in ([-4.0, -3.0, -2.1, 2.1, 3.0, 4.0] if fine else []):
		Toff._bar(o, Vector3(x + px, g + h - 0.24, z - d * 0.5 - 1.1), Vector3(x + px, g + h - 0.24, z + d * 0.5 + 1.1), 0.16, Salt.OAK_LIT)
	for s: float in [-1.0, 1.0]:
		Salt._lantern(o, lamps, Vector3(x + 2.9 * s, g + h - 1.05, z + d * 0.5), 0.22)
		Toff._bar(o, Vector3(x + 2.9 * s, g + h - 0.6, z + d * 0.5), Vector3(x + 2.9 * s, g + h - 0.2, z + d * 0.5), 0.03, Toff.INK)
	# Pages pegged along the front beam and a second line of them behind.
	for i in 9:
		var px := x - 4.0 + 1.0 * i
		if absf(px - x) < 1.4:
			continue
		_page(o, Vector3(px - 0.3, g + h - 0.3, z + d * 0.5 - 0.35), Vector3(px + 0.3, g + h - 0.3, z + d * 0.5 - 0.35), 0.8 + 0.06 * (i % 2), i % 3, i * 1.7)
	for i in 5:
		_page(o, Vector3(x - 3.9 + 0.8 * i - 0.3, g + h - 0.3, z - 1.9), Vector3(x - 3.9 + 0.8 * i + 0.3, g + h - 0.3, z - 1.9), 0.8, (i + 1) % 3, i * 2.3 + 5.0)
	_cases(chunk, o, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x - 3.95, g + 0.05, z + 0.5)))
	_cases(chunk, o, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x - 3.95, g + 0.05, z - 1.35)))
	# Paper by the ream, tied, on a board: two stacks and one begun.
	for k in 3:
		var p := Vector3(x + 3.0 + 0.95 * (k % 2), g + 0.05, z - 2.6 + 1.15 * (k / 2))
		Toff._box(o, p, Vector3(0.9, 0.12, 1.0), Salt.OAK)
		var many: int = [7, 9, 4][k]
		for i in many:
			Toff._box(o, p + Vector3.UP * (0.12 + 0.17 * i), Vector3(0.72, 0.15, 0.86), Toff.PAPER.darkened(0.05 * ((i + k) % 3)), 0.09 * sin(i * 2.3 + k))
			Toff._box(o, p + Vector3.UP * (0.12 + 0.17 * i), Vector3(0.745, 0.158, 0.05), Toff.INDIGO, 0.09 * sin(i * 2.3 + k))
	chunk.solids.append(Solids.box(x + 3.5, z - 2.3, 0.0, 1.9, 1.7, -INF, g + 1.5))
	# The ink slab, its two leather balls and the pot.
	var t := Vector3(x + 3.0, g, z + 0.7)
	var tf := Transform3D(Basis(Vector3.UP, 0.2), t)
	Toff._block(o, City._at(tf, 0, 0.78, 0), 1.3, 0.08, 0.9, Salt.OAK_LIT)
	Toff._block(o, City._at(tf, 0, 0.5, 0), 1.1, 0.28, 0.7, Salt.OAK)
	Toff._block(o, City._at(tf, 0, 0.62, 0.36), 0.26, 0.05, 0.05, Toff.INK)
	for q: Vector2 in [Vector2(-0.5, -0.3), Vector2(0.5, -0.3), Vector2(-0.5, 0.3), Vector2(0.5, 0.3)]:
		Toff._block(o, City._at(tf, q.x, 0, q.y), 0.12, 0.78, 0.12, Toff.INK)
	Toff._box(o, t + Vector3.UP * 0.86, Vector3(0.7, 0.06, 0.55), Toff.INK, 0.2)
	for s: float in [-0.2, 0.18]:
		_egg(o, Transform3D(Basis.IDENTITY, t + Vector3(s, 1.02, 0.08 * s)), Vector3(0.14, 0.12, 0.14), Toff.INK.lightened(0.08))
		Toff._bar(o, t + Vector3(s, 1.08, 0.08 * s), t + Vector3(s * 1.3, 1.36, 0.1 * s), 0.06, Salt.OAK_LIT)
	Toff._lathe(o, t + Vector3(0.46, 0.86, -0.1), [[0.13, 0.0], [0.16, 0.14], [0.12, 0.24], [0.0, 0.2]], 8, [Toff.SLATE, Toff.SLATE, Toff.INK])
	chunk.solids.append(Solids.box(t.x, t.z, 0.2, 1.2, 0.8, -INF, g + 0.9))
	for q: Array in [[1.9, 1.6, 0.5], [-1.6, 3.5, 0.35], [2.6, 3.0, 0.28], [-0.4, 4.6, 0.22]]:
		# What Mrs Inkpen spilled.
		Toff._lathe(o, Vector3(x + q[0], g + 0.05 if q[1] < 3.6 else g + 0.05, z + q[1]), [[q[2], 0.0], [float(q[2]) * 0.8, 0.02], [0.0, 0.022]], 9, [Toff.INK], 0.7)


## A pair of type cases on a stand: two sloped trays of little boxes, one above the other. Its front is its +z.
static func _cases(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	var fine: bool = Kit.dressed()
	for s: float in [-0.72, 0.72]:
		Toff._block(o, City._at(f, s, -0.05, 0.22), 0.1, 0.95, 0.1, Toff.INK)
		Toff._block(o, City._at(f, s, -0.05, -0.3), 0.1, 1.6, 0.1, Toff.INK)
		Toff._bar(o, f * Vector3(s, 0.2, 0.22), f * Vector3(s, 0.2, -0.3), 0.08, Salt.OAK)
	for k in 2:
		var t := f * Transform3D(Basis(Vector3.RIGHT, 0.42 + 0.35 * k), Vector3(0, 0.88 + 0.42 * k, 0.16 - 0.5 * k))
		Toff._block(o, t, 1.62, 0.1, 0.62, Salt.OAK_LIT)
		Toff._block(o, City._at(t, 0, 0.1, 0), 1.5, 0.012, 0.52, Toff.INK.lightened(0.05))
		for i in (8 if fine else 2):
			Toff._block(o, City._at(t, -0.75 + 1.5 * i / (7.0 if fine else 1.0), 0.09, 0), 0.03, 0.07, 0.56, Salt.OAK_LIT)
		for i in (4 if fine else 0):
			Toff._block(o, City._at(t, 0, 0.09, -0.27 + 0.18 * i), 1.5, 0.07, 0.03, Salt.OAK_LIT)
		for i in (12 if fine else 0):
			# Letters in their boxes.
			Toff._block(o, City._at(t, -0.65 + 0.214 * (i % 7), 0.1, -0.18 + 0.18 * ((i * 5) % 3)), 0.1, 0.045, 0.08, Toff.SLATE.lightened(0.2))
	for k in 3:
		Toff._block(o, City._at(f, 0, 0.16 + 0.2 * k, -0.02), 1.4, 0.14, 0.44, Salt.OAK.darkened(0.08 * k))
		Toff._block(o, City._at(f, 0, 0.21 + 0.2 * k, 0.21), 0.2, 0.05, 0.05, Toff.INK)
	chunk.solids.append(Solids.box(f.origin.x, f.origin.z, PI * 0.5, 1.6, 0.8, -INF, f.origin.y + 1.4))


## The great press: two cheeks of oak, a head beam, a wooden screw as thick as a leg, the platen it drives and the bed that runs under it.
static func _press(chunk: Dictionary, o: Array) -> void:
	var fine: bool = Kit.dressed()
	var f := Transform3D(Basis.IDENTITY, Vector3(PRESS.x, Land.INKPEN_Y + 0.05, PRESS.y))
	var oak := Salt.OAK.lightened(0.04)
	for s: float in [-1.0, 1.0]:
		Toff._block(o, City._at(f, 1.12 * s, 0, 0), 0.5, 0.34, 2.5, oak.darkened(0.2))
		Toff._block(o, City._at(f, 1.12 * s, 0.2, 0), 0.42, 3.75, 0.56, oak)
		for y: float in [0.5, 2.35, 3.35]:
			Toff._block(o, City._at(f, 1.12 * s, y, 0), 0.5, 0.12, 0.64, Toff.INK)
		Toff._bar(o, f * Vector3(1.12 * s, 0.3, 1.1), f * Vector3(1.12 * s, 1.35, 0.25), 0.2, oak.darkened(0.12))
		Toff._bar(o, f * Vector3(1.12 * s, 0.3, -1.1), f * Vector3(1.12 * s, 1.35, -0.25), 0.2, oak.darkened(0.12))
		# The cap, turned up at its ends.
		Toff._bar(o, f * Vector3(0, 4.0, 0), f * Vector3(1.75 * s, 4.28, 0), 0.52, oak.darkened(0.1))
		Toff._bar(o, f * Vector3(1.72 * s, 4.25, 0), f * Vector3(2.0 * s, 4.62, 0), 0.3, Toff.INK)
	Toff._block(o, City._at(f, 0, 2.62, 0), 2.1, 0.56, 0.72, oak.lightened(0.04))
	Toff._block(o, City._at(f, 0, 2.55, 0), 0.9, 0.7, 0.8, oak.darkened(0.12))
	# The screw, cut with its thread.
	var prof: Array = []
	var turns := 13 if fine else 1
	for k in turns:
		var y := 1.72 + 1.9 * k / turns
		prof.append([0.17 if fine else 0.21, y])
		prof.append([0.27 if fine else 0.21, y + 1.9 / turns * 0.5])
	prof.append([0.17, 3.62])
	Toff._lathe(o, f.origin, prof, 10 if fine else 6, [STRAW.darkened(0.22), STRAW.darkened(0.4)])
	Toff._lathe(o, f.origin, [[0.3, 1.86], [0.34, 1.96], [0.34, 2.12], [0.3, 2.2]], 10, [Toff.INK])
	# The bar somebody has just let go of, and its brass knob.
	Toff._bar(o, f * Vector3(0.2, 2.04, -0.1), f * Vector3(-1.5, 2.1, 1.35), 0.11, Salt.OAK_LIT)
	_egg(o, Transform3D(Basis.IDENTITY, f * Vector3(-1.56, 2.1, 1.4)), Vector3(0.14, 0.14, 0.14), Toff.BRASS)
	Toff._block(o, City._at(f, 0, 1.5, 0), 0.7, 0.26, 0.6, oak.darkened(0.15))
	Toff._block(o, City._at(f, 0, 1.3, 0), 1.5, 0.22, 1.15, Toff.INK.lightened(0.08))
	for s: float in [-0.5, 0.5]:
		Toff._bar(o, f * Vector3(s, 1.45, 0.3), f * Vector3(s * 0.6, 2.6, 0.3), 0.05, Toff.INK)
	# The bed on its rails, run out: the type inked and locked, a sheet half off it, the frame that folds down thrown up.
	for s: float in [-0.55, 0.55]:
		Toff._block(o, City._at(f, s, 0.72, 0.35), 0.14, 0.14, 3.3, oak.darkened(0.15))
		for z: float in [-1.1, 0.7, 1.85]:
			Toff._block(o, City._at(f, s, 0, z), 0.13, 0.75, 0.13, oak.darkened(0.25))
	Toff._block(o, City._at(f, 0, 0.86, 0.75), 1.3, 0.13, 1.5, oak)
	Toff._block(o, City._at(f, 0, 0.99, 0.75), 1.08, 0.07, 1.2, Toff.SLATE.darkened(0.3))
	for k in (8 if fine else 0):
		Toff._block(o, City._at(f, -0.24, 1.05, 0.28 + 0.13 * k), 0.4 - 0.08 * float(k % 3 == 2), 0.025, 0.06, Toff.SLATE.lightened(0.25))
		Toff._block(o, City._at(f, 0.25, 1.05, 0.28 + 0.13 * k), 0.4 - 0.08 * float(k % 3 == 1), 0.025, 0.06, Toff.SLATE.lightened(0.25))
	var lid := f * Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0, 0.98, 1.52))
	for s: float in [-0.56, 0.56]:
		Toff._block(o, City._at(lid, s, 0, 0), 0.08, 1.2, 0.06, Toff.INK)
	for y: float in [0.0, 1.14]:
		Toff._block(o, City._at(lid, 0, y, 0), 1.2, 0.08, 0.06, Toff.INK)
	Toff._block(o, City._at(lid, 0, 0.06, 0), 1.08, 1.1, 0.03, Toff.PAPER)
	for k in (7 if fine else 0):
		for s: float in [-0.25, 0.25]:
			Toff._block(o, City._at(lid, s, 0.2 + 0.125 * k, 0), 0.38 - 0.1 * float((k + int(s > 0.0)) % 4 == 0), 0.035, 0.05, Toff.INK.lightened(0.1))
	chunk.solids.append(Solids.box(PRESS.x, PRESS.y + 0.35, 0.0, 2.7, 2.9, -INF, f.origin.y + 2.0))


## Mrs Inkpen's house: narrow, three floors to everybody else's two, with a black hand for a sign.
static func _house(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var x: float = HOUSE[0]
	var z: float = HOUSE[1]
	var w: float = HOUSE[2]
	var d: float = HOUSE[3]
	var h: float = HOUSE[4]
	var g := INF
	for c: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		g = minf(g, Land.height(x + c.x * w, z + c.y * d))
	var y := Land.height(x - w * 0.5, z + d * 0.5)
	Salt._walls(o, x - w * 0.5, x + w * 0.5, z - d * 0.5, z + d * 0.5, g - 0.4, y + 2.7, 91)
	# The upper floors jut, timber and plaster.
	var uw := w + 0.5
	var ud := d + 0.5
	Toff._box(o, Vector3(x, y + 2.65, z), Vector3(uw + 0.1, 0.25, ud + 0.1), Toff.INK)
	Toff._box(o, Vector3(x, y + 2.9, z), Vector3(uw, h - 2.9, ud), City.PLASTER.darkened(0.06))
	for side in 4:
		var l := uw if side % 2 == 0 else ud
		var f := City._at(Salt._on(side, x, y, z), 0, 0, (ud if side % 2 == 0 else uw) * 0.5)
		for k in 4:
			Toff._block(o, City._at(f, -l * 0.5 + 0.09 + (l - 0.18) * k / 3.0, 2.9, 0.02), 0.18, h - 2.9, 0.12, Toff.INK)
		Toff._block(o, City._at(f, 0, 3.55, 0.02), l, 0.13, 0.11, Toff.INK)
		Toff._block(o, City._at(f, 0, h - 0.2, 0.02), l + 0.1, 0.22, 0.14, Toff.INK)
		Salt._window(o, lamps, City._at(f, 0, 3.85, 0.0), 1.15, 1.05, side != 2)
	Salt._window(o, lamps, Salt._on(0, x + 0.75, y + 1.0, z + d * 0.5), 1.1, 1.15, true)
	Toff._box(o, Vector3(x - 1.05, y - 0.1, z + d * 0.5), Vector3(1.3, 2.35, 0.24), Toff.INK)
	Toff._box(o, Vector3(x - 1.05, y, z + d * 0.5 + 0.07), Vector3(1.0, 2.1, 0.2), Toff.PINE.darkened(0.15))
	Toff._box(o, Vector3(x - 1.05, y - 0.2, z + d * 0.5 + 0.45), Vector3(1.6, 0.34, 0.8), Toff.SLATE, 0.0, Toff.GRIT_LIT)
	Salt._tiles(o, x, y + h - 0.05, z, d + 2.3, w + 2.3, 3.0, 2.6, PI * 0.5)
	Toff._box(o, Vector3(x + 1.0, y + h + 0.6, z - 1.5), Vector3(0.75, 3.1, 0.75), Toff.SLATE, 0.0, Toff.INK)
	Toff._box(o, Vector3(x + 1.0, y + h + 3.5, z - 1.5), Vector3(1.0, 0.18, 1.0), Salt.PALE_LIT)
	# The sign, hung out to the south: a paper board with an inky hand on it.
	Toff._bar(o, Vector3(x + 1.75, y + 3.35, z + d * 0.5 + 0.2), Vector3(x + 1.75, y + 3.35, z + d * 0.5 + 1.4), 0.08, Toff.INK)
	var s := Vector3(x + 1.75, y + 2.1, z + d * 0.5 + 0.92)
	Toff._box(o, s, Vector3(0.08, 1.1, 0.85), Toff.PAPER)
	for q: Array in [[0.0, 0.2, 0.34, 0.34], [-0.13, 0.5, 0.07, 0.3], [-0.04, 0.5, 0.07, 0.38], [0.05, 0.5, 0.07, 0.36], [0.14, 0.5, 0.07, 0.26], [0.24, 0.32, 0.1, 0.2]]:
		Toff._box(o, s + Vector3(0, q[1], q[0]), Vector3(0.11, q[3], q[2]), Toff.INK)
	chunk.solids.append(Solids.box(x, z, 0.0, w + 0.1, d + 0.1, -INF, y + h, 2.6))


## Bran's studio: a lean-to on an old chimney, open to the yard for the light, he says.
static func _studio(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var x: float = STUDIO[0]
	var z: float = STUDIO[1]
	var w: float = STUDIO[2]
	var d: float = STUDIO[3]
	var g := Land.INKPEN_Y
	var f := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, g, z))  # its +z looks east, its +x north
	var low := minf(Land.height(x - d * 0.5, z - w * 0.5), Land.height(x - d * 0.5, z + w * 0.5)) - g - 0.5
	Toff._block(o, City._at(f, 0, low, 0), w + 0.3, 0.08 - low, d + 0.3, Toff.SLATE, 1.0, Salt.EARTH)
	for k in (9 if fine else 1):
		var n := 9 if fine else 1
		Toff._block(o, City._at(f, -w * 0.5 + w * (k + 0.5) / n, 0.02, 0.05), w / n - 0.04, 0.09, d, Salt.OAK.darkened(0.1 + 0.07 * (k % 3)))
	# Back and south walls of boards, no two alike; a paper window in each.
	for i in (12 if fine else 1):
		var n := 12 if fine else 1
		Toff._block(o, City._at(f, -w * 0.5 + w * (i + 0.5) / n, 0.0, -d * 0.5), w / n - 0.03, 2.65 + 0.06 * (i % 2), 0.1, Salt.OAK.lerp(Toff.INK, 0.2 + 0.12 * ((i * 2) % 3)))
	for i in (7 if fine else 2):
		var n := 7 if fine else 2
		var t := (i + 0.5) / n
		Toff._block(o, City._at(f, -w * 0.5, 0.0, -d * 0.5 + d * t), 0.1, lerpf(2.6, 3.5, t), d / n - 0.03, Salt.OAK.lerp(Toff.INK, 0.2 + 0.12 * ((i * 2) % 3)))
	Salt._window(o, lamps, City._at(f, 1.5, 1.15, -d * 0.5 + 0.06), 1.5, 1.1, true)
	Salt._window(o, lamps, f * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-w * 0.5 + 0.06, 1.2, 0.3)), 1.2, 1.1, true)
	for s: float in [-1.0, 1.0]:
		var p := f * Vector3(s * w * 0.5, 0, d * 0.5)
		Toff._bar(o, p - Vector3.UP * 0.3, p + Vector3(0, 3.6, 0.1 * s), 0.24, Salt.OAK.darkened(0.2))
		Toff._block(o, Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.3), 0.5, 0.7, 0.5, Toff.SLATE, 0.8, Toff.GRIT_LIT)
		chunk.obstacles.append(Vector3(p.x, p.z, 0.2))
	Toff._bar(o, f * Vector3(-w * 0.5 - 0.4, 3.45, d * 0.5), f * Vector3(w * 0.5 + 0.4, 3.45, d * 0.5), 0.24, Toff.INK)
	_lean(o, City._at(f, 0, 0, 0.25), w + 1.7, d + 1.9, 2.5, 3.75, 0.45)
	chunk.solids.append(Solids.box(x - d * 0.5, z, 0.0, 0.2, w, -INF, g + 2.7))
	chunk.solids.append(Solids.box(x, z + w * 0.5, 0.0, d, 0.2, -INF, g + 3.2))
	# The chimney it leans on, all that is left of a better house.
	var c := f * Vector3(w * 0.5 + 0.55, 0, -0.6)
	Salt._walls(o, c.x - 1.5, c.x + 1.5, c.z - 0.75, c.z + 0.75, g + low, g + 3.0, 95)
	Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(c.x, g + 3.0, c.z)), 3.0, 1.0, 1.5, Toff.SLATE.lerp(Salt.PALE, 0.3), 0.48)
	Salt._walls(o, c.x - 0.7, c.x + 0.7, c.z - 0.42, c.z + 0.42, g + 3.95, g + 6.6, 96)
	Toff._box(o, Vector3(c.x, g + 6.6, c.z), Vector3(1.8, 0.2, 1.2), Salt.PALE_LIT)
	Salt._tiles(o, c.x, g + 7.15, c.z, 2.0, 1.5, 0.5, 1.0)
	for s: float in [-0.5, 0.5]:
		Toff._box(o, Vector3(c.x + s, g + 6.75, c.z), Vector3(0.14, 0.45, 0.8), Toff.INK)
	Toff._box(o, Vector3(c.x, g + 0.05, c.z + 0.72), Vector3(1.5, 1.3, 0.12), Toff.INK)
	Toff._box(o, Vector3(c.x, g + 1.35, c.z + 0.8), Vector3(2.2, 0.18, 0.4), Salt.PALE_LIT)
	chunk.solids.append(Solids.box(c.x, c.z, 0.0, 3.0, 1.5, -INF, g + 3.2))
	for k in 5:
		_bottle(o, Vector3(c.x - 0.8 + 0.4 * k, g + 1.53, c.z + 0.84), 0.07 + 0.01 * (k % 2), [Toff.PINE, Toff.SLATE, Toff.PINE.darkened(0.2)][k % 3])
	_easel(chunk, o, g + 0.1)
	# His table: pots, a rag, brushes in a jar. Under it and round it, the rest of the bottles.
	var t := f * Transform3D(Basis(Vector3.UP, 0.25), Vector3(-2.1, 0.1, 0.7))
	Toff._block(o, City._at(t, 0, 0.72, 0), 1.3, 0.08, 0.75, Salt.OAK_LIT)
	for q: Vector2 in [Vector2(-0.55, -0.28), Vector2(0.55, -0.28), Vector2(-0.55, 0.28), Vector2(0.55, 0.28)]:
		Toff._block(o, City._at(t, q.x, 0, q.y), 0.08, 0.74, 0.08, Salt.OAK)
	chunk.solids.append(Solids.box(t.origin.x, t.origin.z, PI * 0.5 + 0.25, 1.2, 0.7, -INF, g + 0.9))
	for k in 6:
		var pc: Color = [Toff.INDIGO.lightened(0.15), Toff.PAPER, STRAW, Toff.SLATE, Toff.PINE.lightened(0.1), Toff.INK][k]
		Toff._lathe(o, t * Vector3(-0.5 + 0.19 * k, 0.8, -0.12 + 0.22 * (k % 2)), [[0.08, 0.0], [0.09, 0.13], [0.07, 0.13], [0.0, 0.11]], 7, [Toff.SLATE.lightened(0.15), pc, pc])
	Toff._lathe(o, t * Vector3(0.5, 0.8, 0.2), [[0.07, 0.0], [0.09, 0.2], [0.0, 0.18]], 7, [Toff.PAPER.darkened(0.15)])
	for k in 4:
		Toff._bar(o, t * Vector3(0.5, 0.9, 0.2), t * Vector3(0.42 + 0.06 * k, 1.25, 0.14 + 0.05 * k), 0.025, Salt.OAK_LIT)
	for k in 13:
		var q := Vector3(-2.9 + 0.17 * (k % 7) + 0.1 * (k / 7), 0.1, 1.75 + 0.2 * (k / 7) + 0.05 * sin(k * 3.0))
		if k == 4 or k == 9:
			Toff._bar(o, f * q + Vector3.UP * 0.07, f * (q + Vector3(0.05, 0.07, 0.32)), 0.13, Toff.PINE)
			Toff._bar(o, f * (q + Vector3(0.05, 0.07, 0.32)), f * (q + Vector3(0.07, 0.07, 0.48)), 0.05, Toff.PINE)
		else:
			_bottle(o, f * q, 0.068 + 0.012 * (k % 3), [Toff.PINE, Toff.PINE.darkened(0.25), Toff.SLATE][k % 3])
	# Canvases against the wall. Each has a pillar in it.
	for k in 3:
		var a := f * Transform3D(Basis(Vector3.RIGHT, -0.2 - 0.05 * k), Vector3(-0.35 - 0.38 * k, 0.1, -d * 0.5 + 0.34 + 0.14 * k))
		var tall := 1.3 - 0.18 * k
		Toff._block(o, a, 1.0, tall, 0.06, STRAW.darkened(0.35))
		Toff._block(o, City._at(a, 0, 0.06, 0.02), 0.88, tall - 0.12, 0.05, CANVAS.lightened(0.08 * k))
		Toff._block(o, City._at(a, 0.12, 0.06, 0.03), 0.2, tall - 0.12, 0.05, STRAW.lightened(0.1))
	# A stool, knocked over, and a hat on the post.
	var st := f * Vector3(1.7, 0.28, 1.0)
	Toff._bar(o, st, st + f.basis * Vector3(0.1, 0.02, 0.07), 0.42, Salt.OAK_LIT)
	for k in 3:
		Toff._bar(o, st, st + f.basis * Vector3(-0.42, -0.1 + 0.16 * k, 0.2 - 0.2 * k), 0.05, Salt.OAK)
	Salt._lantern(o, lamps, f * Vector3(1.9, 2.4, d * 0.5 + 0.2), 0.2)
	Toff._bar(o, f * Vector3(1.9, 2.84, d * 0.5 + 0.2), f * Vector3(1.9, 3.4, d * 0.5 + 0.05), 0.03, Toff.INK)
	# A curtain half drawn across the front, for when the light is wrong, which is mornings.
	for k in 3:
		City._cloth(o, f * Vector3(2.0 + 0.36 * k, 3.35, d * 0.5 - 0.1), f * Vector3(2.35 + 0.36 * k, 3.35, d * 0.5 - 0.1), 2.7 - 0.1 * (k % 2), f.basis.z, 0.12, 0.05, Toff.INDIGO.lightened(0.04 + 0.05 * (k % 2)), k)


## The easel: three sisters, and a pillar where a fourth sitter was.
static func _easel(chunk: Dictionary, o: Array, y: float) -> void:
	var f := Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -0.09), Vector3(EASEL.x, y, EASEL.y))
	for s: float in [-1.0, 1.0]:
		Toff._bar(o, f * Vector3(0.95 * s, 0, 0.05), f * Vector3(0.28 * s, 3.1, -0.05), 0.12, Salt.OAK_LIT)
	Toff._bar(o, f * Vector3(0, 2.9, -0.1), f * Vector3(0, 0.12, -1.15), 0.11, Salt.OAK)
	Toff._block(o, City._at(f, 0, 0.78, 0.12), 2.5, 0.12, 0.3, Salt.OAK_LIT)
	Toff._block(o, City._at(f, 0, 2.62, 0.02), 0.5, 0.14, 0.24, Salt.OAK)
	var c := City._at(f, 0, 0.9, 0.12)
	Toff._block(o, c, 2.3, 1.76, 0.1, STRAW.darkened(0.3))
	Toff._block(o, City._at(c, 0, 0.07, 0.02), 2.16, 1.62, 0.1, CANVAS)
	Toff._block(o, City._at(c, 0, 0.07, 0.025), 2.16, 0.5, 0.1, CANVAS.darkened(0.25))
	# The pillar, painted in a hurry over somebody: he comes through it.
	Toff._block(o, City._at(c, 0.2, 0.07, 0.035), 0.44, 1.62, 0.1, STRAW.darkened(0.06))
	for k in 5:
		Toff._block(o, City._at(c, 0.05 + 0.075 * k, 0.12 + 0.07 * (k % 2), 0.04), 0.045, 1.44 - 0.2 * (k % 3), 0.1, STRAW.lightened(0.12 * (k % 2)).darkened(0.05))
	_egg(o, City._at(c, 0.2, 1.22, 0.085), Vector3(0.13, 0.17, 0.02), STRAW.darkened(0.2))
	for s: float in [-0.05, 0.05]:
		Toff._block(o, City._at(c, 0.2 + s, 1.24, 0.1), 0.035, 0.025, 0.02, CANVAS)
	Toff._block(o, City._at(c, 0.2, 0.5, 0.045), 0.36, 0.54, 0.1, STRAW.darkened(0.2), 0.6)
	# Anne, Emily, and Charlotte on the other side of the pillar.
	for q: Array in [[-0.78, 0.92, Toff.SLATE], [-0.33, 1.06, Toff.INDIGO.lightened(0.22)], [0.76, 0.86, Toff.PINE.lightened(0.05)]]:
		var px: float = q[0]
		var py: float = q[1]
		Toff._block(o, City._at(c, px, 0.1, 0.04), 0.5, py - 0.24, 0.1, q[2], 0.55)
		Toff._block(o, City._at(c, px, py - 0.2, 0.05), 0.24, 0.1, 0.1, Toff.PAPER)
		Toff._block(o, City._at(c, px, py - 0.12, 0.045), 0.08, 0.14, 0.1, Toff.PAPER.darkened(0.12))
		_egg(o, City._at(c, px, py + 0.1, 0.085), Vector3(0.155, 0.19, 0.02), Toff.INK.lightened(0.1))
		_egg(o, City._at(c, px + 0.01, py + 0.07, 0.1), Vector3(0.105, 0.145, 0.02), Toff.PAPER)
		for s: float in [-0.04, 0.04]:
			Toff._block(o, City._at(c, px + s + 0.01, py + 0.085, 0.115), 0.028, 0.022, 0.012, Toff.INK)
	chunk.solids.append(Solids.box(EASEL.x - 0.3, EASEL.y, PI * 0.5, 2.3, 0.9, -INF, y + 2.7))


## The bill at the yard's mouth: a new novel by nobody in particular, sealed in red.
static func _bill(chunk: Dictionary, o: Array) -> void:
	var f := City._stand(BILL[0], BILL[1], BILL[2])
	for s: float in [-0.75, 0.75]:
		Toff._block(o, City._at(f, s, -0.2, 0), 0.13, 2.7, 0.13, Toff.INK)
	Toff._block(o, City._at(f, 0, 0.7, 0), 1.5, 1.7, 0.08, Salt.OAK)
	Toff._block(o, City._at(f, 0, 0.78, 0.03), 1.3, 1.54, 0.06, Toff.PAPER)
	Salt._tiles(o, f.origin.x, f.origin.y + 2.5, f.origin.z, 2.3, 0.9, 0.45, 1.3, deg_to_rad(BILL[2]))
	for q: Array in [[0.0, 2.02, 0.9, 0.14], [0.0, 1.82, 1.06, 0.09], [-0.1, 1.62, 0.66, 0.05], [-0.2, 1.42, 0.7, 0.04], [-0.22, 1.32, 0.66, 0.04], [-0.18, 1.22, 0.74, 0.04], [-0.22, 1.12, 0.66, 0.04], [-0.25, 1.02, 0.6, 0.04]]:
		Toff._block(o, City._at(f, q[0], q[1], 0.05), q[2], q[3], 0.04, Toff.INK)
	Toff._block(o, City._at(f, 0.4, 0.92, 0.05), 0.3, 0.3, 0.045, Toff.RED)
	Toff._block(o, City._at(f, 0.4, 1.0, 0.06), 0.045, 0.14, 0.04, Toff.PAPER)
	for q: Vector2 in [Vector2(0.15, 1.12), Vector2(0.21, 0.98)]:
		Toff._block(o, City._at(f, 0.4, q.y, 0.06), q.x, 0.045, 0.04, Toff.PAPER)
	chunk.solids.append(Solids.box(BILL[0], BILL[1], deg_to_rad(BILL[2]), 1.5, 0.1, -INF, f.origin.y + 2.3))


# ---------------------------------------------------------------- lights and small things

static func _dressing(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	for l: Array in LAMPS:
		if rect.has_point(Vector2(l[0], l[1])):
			if fine:
				Salt._prop(o, "lamp", l[0], l[1], l[2])
			else:
				Toff._box(o, Toff._at(l[0], l[1]), Vector3(0.14, 2.3, 0.14), Toff.INK)
				Salt._lantern(o, lamps, Toff._at(l[0], l[1]) + Vector3.UP * 2.3, 0.2)
			chunk.obstacles.append(Vector3(l[0], l[1], 0.15))
	var mo := Toff.models()
	for p: Array in PINES:
		if rect.has_point(Vector2(p[1], p[2])):
			if mo == null:
				Toff._pine(o, Toff._at(p[1], p[2]), p[3], deg_to_rad(p[4]))
			else:
				mo.pine(o, p[0], Toff._at(p[1], p[2]), deg_to_rad(p[4]), p[3])
			chunk.obstacles.append(Vector3(p[1], p[2], 0.45 * p[3]))
	if fine:
		for p: Array in PROPS:
			if rect.has_point(Vector2(p[1], p[2])):
				Salt._prop(o, p[0], p[1], p[2], p[3])


# ---------------------------------------------------------------- lived in: the desktop tier only (BITS)

static func _bits(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	for i in BITS.size():
		if not rect.has_point(Vector2(BITS[i][0], BITS[i][1])):
			continue
		var f := City._stand(BITS[i][0], BITS[i][1], BITS[i][2])
		match i:
			0: _crooks(chunk, o, f)
			1: _tea(chunk, o, f)
			2: _dip(chunk, o, f)
			3: _ink_barrel(chunk, o, f)
			4: _paper_bales(chunk, o, f)
			5: _brew(chunk, o, lamps, f)
			6: _rival(chunk, o, f)
	if rect.has_point(Vector2(VAN[0], VAN[1])):
		_footwear(o, City._stand(VAN[0], VAN[1], VAN[2]))
	if rect.has_point(RING):
		_tally(o)
	if rect.has_point(Vector2(HOUSE[0], HOUSE[1])):
		_paws(o)


static func _bit_solid(chunk: Dictionary, f: Transform3D, w: float, d: float, top: float) -> void:
	chunk.solids.append(Solids.box(f.origin.x, f.origin.z, f.basis.get_euler().y, w, d, -INF, f.origin.y + top))


## An arc of short bars in the face of `f`, from angle a0 to a1.
static func _arc(o: Array, f: Transform3D, r: float, a0: float, a1: float, n: int, thick: float, col: Color) -> void:
	for k in n:
		var a := Vector2.from_angle(lerpf(a0, a1, float(k) / n)) * r
		var b := Vector2.from_angle(lerpf(a0, a1, (k + 1.04) / n)) * r
		Toff._bar(o, f * Vector3(a.x, a.y, 0), f * Vector3(b.x, b.y, 0), thick, col)


## Marigold's crooks for sale. The dark one is not for sheep: a climbing hook, with a chain and its weight.
static func _crooks(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	for s: float in [-1.0, 1.0]:
		Toff._block(o, City._at(f, 0.86 * s, -0.2, 0), 0.12, 1.45, 0.12, Toff.INK, 0.85)
		Toff._bar(o, f * Vector3(0.86 * s, 0.04, -0.3), f * Vector3(0.86 * s, 0.04, 0.34), 0.11, Toff.INK)
	for y: float in [0.3, 1.08]:
		Toff._bar(o, f * Vector3(-0.95, y, 0), f * Vector3(0.95, y, 0), 0.09, Salt.OAK)
	for i in 5:
		var tall: float = [1.62, 1.8, 1.2, 1.72, 1.95][i]
		var g := f * Transform3D(Basis(Vector3.RIGHT, -0.1) * Basis(Vector3.BACK, 0.05 * sin(i * 2.6)), Vector3(-0.66 + 0.32 * i, 0.02, 0.2))
		Toff._bar(o, g.origin, g * Vector3(0, tall, 0), 0.055, [Salt.OAK_LIT, STRAW.darkened(0.3), Salt.OAK_LIT.lightened(0.08), Salt.OAK, Toff.INK.lightened(0.08)][i])
		var r := 0.21 if i == 4 else 0.13 if tall > 1.4 else 0.09
		_arc(o, City._at(g, r, tall, 0), r, PI, 0.4 if i == 4 else -0.75, 7, 0.06, Toff.GRIT_LIT if i == 4 else STRAW.darkened(0.12 + 0.08 * (i % 2)))
	City._rope(o, f * Vector3(0.62, 1.9, 0.05), f * Vector3(0.9, 1.12, 0.1), 0.22, Toff.GRIT)
	Toff._lathe(o, f * Vector3(0.92, 0.78, 0.12), [[0.0, 0.0], [0.08, 0.07], [0.07, 0.15], [0.02, 0.2], [0.02, 0.34]], 7, [Toff.GRIT])
	_bit_solid(chunk, f, 1.8, 0.4, 1.15)


## Tea for bidders: an iron urn on a trestle, a row of cups, one pot for Eddie, and a pile of oatcakes.
static func _tea(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	for s: float in [-0.58, 0.58]:
		for z: float in [-0.26, 0.26]:
			Toff._bar(o, f * Vector3(s, -0.05, z * 1.25), f * Vector3(s, 0.8, z * 0.4), 0.08, Salt.OAK)
	for k in 3:
		Toff._block(o, City._at(f, 0, 0.78, -0.21 + 0.21 * k), 1.66 - 0.05 * (k % 2), 0.06, 0.2, Salt.OAK_LIT.darkened(0.06 * k))
	var iron := Toff.INK.lightened(0.16)
	Toff._lathe(o, f * Vector3(-0.5, 0.84, -0.06), [[0.13, 0.0], [0.16, 0.05], [0.09, 0.1], [0.2, 0.2], [0.23, 0.36], [0.2, 0.52], [0.21, 0.55], [0.12, 0.64], [0.03, 0.67], [0.055, 0.73], [0.0, 0.77]], 10, [Toff.INK, Toff.INK, iron, iron, iron.lightened(0.06), Toff.INK, iron])
	Toff._bar(o, f * Vector3(-0.5, 1.04, 0.1), f * Vector3(-0.5, 1.02, 0.25), 0.045, Toff.GRIT_LIT)
	for k in 6:
		var c: Color = [Toff.SLATE.lightened(0.1), WOOL.darkened(0.12), Toff.PINE][k % 3]
		Toff._lathe(o, f * Vector3(-0.18 + 0.15 * k, 0.84, 0.18 - 0.02 * (k % 2)), [[0.04, 0.0], [0.055, 0.11], [0.045, 0.11], [0.0, 0.09]], 7, [c, c, Color("#5A3A2A")])
	Toff._lathe(o, f * Vector3(-0.08, 0.84, -0.12), [[0.09, 0.0], [0.1, 0.2], [0.085, 0.2], [0.0, 0.17]], 9, [WOOL.darkened(0.08), WOOL.darkened(0.08), Color("#5A3A2A")])
	for k in 5:
		Toff._lathe(o, f * Vector3(0.42 + 0.02 * sin(k * 2.4), 0.84 + 0.032 * k, -0.1 + 0.02 * cos(k * 3.1)), [[0.13, 0.0], [0.14, 0.015], [0.12, 0.034], [0.0, 0.034]], 9, [STRAW.darkened(0.12 + 0.08 * (k % 2))])
	_bit_solid(chunk, f, 1.6, 0.6, 0.86)


## The sheep dip. She has a folded cloth on her head and no intention of getting out; the duck is on watch.
static func _dip(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	var water := Toff.PINE.lerp(Toff.SLATE, 0.45).lightened(0.12)
	City._turned(o, f, [[0.98, -0.2], [1.06, 0.55], [0.97, 0.55], [0.93, 0.42], [0.0, 0.42]], 16, [Salt.OAK, Salt.OAK_LIT, Salt.OAK.darkened(0.3), water], 0.62)
	for y: float in [0.08, 0.38]:
		City._turned(o, City._at(f, 0, y, 0), [[1.0 + 0.1 * y, 0.0], [1.035 + 0.1 * y, 0.01], [1.035 + 0.1 * y, 0.07], [1.0 + 0.1 * y, 0.08]], 16, [Toff.INK], 0.63)
	_sheep(o, f * Vector3(-0.3, -0.2, 0.0), BITS[2][2], 0.86, 0, false)
	for k in 3:
		Toff._block(o, f * Transform3D(Basis(Vector3.BACK, 0.16) * Basis(Vector3.UP, 0.1), Vector3(0.26, 0.85 + 0.035 * k, 0)), 0.2, 0.035, 0.26 - 0.02 * k, [Toff.INDIGO.lightened(0.2), WOOL.darkened(0.1)][k % 2])
	for k in 11:
		var a := k * 2.4  # suds
		_egg(o, f * Transform3D(Basis.IDENTITY, Vector3(-0.3 + 0.6 * cos(a), 0.44, 0.45 * sin(a))), Vector3(0.1, 0.055, 0.09) * (0.8 + 0.4 * absf(sin(k * 1.9))), WOOL.lerp(Toff.SLATE, 0.18))
	var d := f * Transform3D(Basis(Vector3.UP, -0.7), Vector3(0.62, 0.46, 0.27))
	_egg(o, City._at(d, 0, 0.03, 0), Vector3(0.17, 0.095, 0.115), STRAW)
	Toff._block(o, d * Transform3D(Basis(Vector3.BACK, 0.75), Vector3(-0.12, 0.05, 0)), 0.07, 0.15, 0.1, STRAW.darkened(0.12), 0.35)
	_egg(o, City._at(d, 0.11, 0.18, 0), Vector3(0.085, 0.085, 0.075), STRAW)
	City._turned(o, City._at(d, 0.11, 0.175, 0), [[0.083, 0.0], [0.092, 0.01], [0.092, 0.045], [0.08, 0.055]], 8, [Toff.INDIGO])
	for s: float in [-1.0, 1.0]:
		_egg(o, City._at(d, 0.18, 0.2, 0.035 * s), Vector3(0.018, 0.018, 0.018), Toff.PAPER)
	Toff._block(o, d * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.18, 0.15, 0)), 0.035, 0.1, 0.075, Salt.OAK, 0.6)
	Toff._block(o, f * Transform3D(Basis(Vector3.BACK, 1.02), Vector3(1.75, -0.02, 0)), 0.06, 1.05, 0.42, Salt.OAK_LIT)
	_bit_solid(chunk, f, 2.0, 1.2, 0.6)


## Drying under the van's window: two pairs of split-toed boots and a pair of clogs.
static func _footwear(o: Array, f: Transform3D) -> void:
	for x: float in [-0.12, 2.0]:
		Toff._bar(o, f * Vector3(x, 1.12, 1.1), f * Vector3(x, 1.2, 1.78), 0.06, Salt.OAK_LIT)
	City._rope(o, f * Vector3(-0.12, 1.19, 1.72), f * Vector3(2.0, 1.19, 1.72), 0.07)
	for i in 6:
		var x: float = [0.1, 0.34, 0.76, 1.0, 1.46, 1.68][i]
		var k: float = 0.75 if i > 3 else 1.0
		var g := f * Transform3D(Basis(Vector3.UP, 0.5 + 0.35 * sin(i * 2.2)) * Basis(Vector3.BACK, 0.12 * sin(i * 3.7)).scaled(Vector3.ONE * k), Vector3(x, 1.13, 1.72))
		if i == 2 or i == 3:
			Toff._bar(o, g * Vector3(0, 0.02, 0), g * Vector3(-0.08, -0.22, 0), 0.02, STRAW)
			var c := g * Transform3D(Basis(Vector3.BACK, -0.45), Vector3(0.03, -0.28, 0))
			_egg(o, c, Vector3(0.19, 0.06, 0.08), STRAW.darkened(0.1))
			_egg(o, City._at(c, 0.09, 0.05, 0), Vector3(0.1, 0.065, 0.075), STRAW.darkened(0.1))
			Toff._block(o, City._at(c, -0.08, -0.09, 0), 0.07, 0.06, 0.12, Toff.INK)
			continue
		var cloth := Toff.INDIGO.lightened(0.14) if i < 2 else Toff.SLATE.darkened(0.1)
		Toff._block(o, City._at(g, 0, -0.36, 0), 0.12, 0.38, 0.11, cloth, 1.2)
		_egg(o, City._at(g, 0.02, -0.38, 0), Vector3(0.1, 0.055, 0.065), cloth)
		for s: float in [-1.0, 1.0]:
			_egg(o, City._at(g, 0.13, -0.395, 0.035 * s), Vector3(0.095 if s > 0.0 else 0.11, 0.04, 0.028), cloth.darkened(0.08))


## The tally of the day's sheep, chalked on a board on the back of the benches. The last has got out.
static func _tally(o: Array) -> void:
	var p := _polar(111.375, 6.32)
	var f := Transform3D(Basis(Vector3.UP, PI * 0.5 - deg_to_rad(111.375)), Vector3(p.x, Land.MART_Y + 0.36, p.y))
	Toff._block(o, City._at(f, 0, 0, 0), 1.1, 0.9, 0.06, Color("#262B3A"))
	Toff._block(o, City._at(f, 0, -0.06, -0.02), 1.24, 1.02, 0.06, Salt.OAK_LIT)
	for k in 9:
		var out := float(k == 8)
		var g := f * Transform3D(Basis(Vector3.BACK, 0.35 * out), Vector3(-0.35 + 0.33 * (k % 3) + 0.47 * out, 0.71 - 0.28 * (k / 3) + 0.15 * out, 0.05))
		_egg(o, g, Vector3(0.1, 0.065, 0.012), City.CHALK)
		_egg(o, City._at(g, 0.125, 0.045, 0), Vector3(0.045, 0.035, 0.012), City.CHALK)
		for x: float in [-0.055, 0.05]:
			Toff._bar(o, g * Vector3(x, -0.04, 0), g * Vector3(x * (1.0 + 1.6 * out), -0.125, 0), 0.026, City.CHALK)


## A barrel of ink with the brush that goes with it.
static func _ink_barrel(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	Toff._lathe(o, f.origin, [[0.33, -0.1], [0.42, 0.4], [0.35, 0.86], [0.3, 0.86], [0.29, 0.78], [0.0, 0.78]], 12, [Salt.OAK, Salt.OAK_LIT, Toff.INK, Toff.INK])
	for q: Vector2 in [Vector2(0.385, 0.12), Vector2(0.405, 0.6)]:
		Toff._lathe(o, f * Vector3(0, q.y, 0), [[q.x, 0.0], [q.x + 0.03, 0.01], [q.x + 0.02, 0.08], [q.x, 0.09]], 12, [Toff.INDIGO])
	for k in 5:
		var l := 0.2 + 0.3 * absf(sin(k * 2.1))
		var out := Vector3(cos(0.2 + 0.5 * k), 0, sin(0.2 + 0.5 * k))
		Toff._bar(o, f * (out * 0.35 + Vector3.UP * 0.87), f * (out * lerpf(0.37, 0.45, l * 1.6) + Vector3.UP * (0.87 - l)), 0.05 + 0.02 * (k % 2), Toff.INK)
	City._turned(o, City._at(f, 0.2, 0.03, 0.42), [[0.5, 0.0], [0.42, 0.025], [0.0, 0.028]], 11, [Toff.INK], 0.6)
	var b := f * Transform3D(Basis(Vector3.BACK, 0.2), Vector3(0.12, 0.6, 0))
	Toff._bar(o, b.origin, b * Vector3(0, 1.36, 0), 0.085, STRAW.darkened(0.15))
	City._turned(o, City._at(b, 0, 1.3, 0), [[0.05, 0.0], [0.13, 0.05], [0.12, 0.2], [0.19, 0.34], [0.17, 0.52], [0.08, 0.72], [0.0, 0.88]], 10, [Toff.INDIGO.lightened(0.1), Toff.INDIGO.lightened(0.1), WOOL.darkened(0.2), Toff.INK.lightened(0.08)])
	chunk.obstacles.append(Vector3(f.origin.x, f.origin.z, 0.42))


## One bale of sheets, tied: w by d, h high, standing on g.
static func _bale(o: Array, g: Transform3D, w: float, h: float, d: float, col: Color) -> void:
	for k in 4:
		Toff._block(o, City._at(g, 0.006 * sin(k * 2.3), h * k / 4.0, 0.006 * cos(k * 3.1)), w - 0.012 * (k % 2), h / 4.0 - 0.012, d - 0.012 * (k % 2), col.darkened(0.05 * (k % 2)))
	for s: float in [-0.24, 0.24]:
		Toff._block(o, City._at(g, w * s, -0.005, 0), 0.035, h + 0.02, d + 0.035, STRAW.darkened(0.3))
	Toff._block(o, City._at(g, 0, -0.005, 0), w + 0.035, h + 0.015, 0.035, STRAW.darkened(0.3))


## Paper for the press on a skid, and on it whoever has been in the ink.
static func _paper_bales(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	Toff._block(o, City._at(f, 0, -0.08, 0), 1.6, 0.21, 0.94, Toff.INK, 1.0, Salt.OAK)
	var paper := Toff.PAPER.darkened(0.16)
	_bale(o, f * Transform3D(Basis(Vector3.UP, 0.05), Vector3(-0.38, 0.13, 0)), 0.7, 0.4, 0.84, paper)
	_bale(o, f * Transform3D(Basis(Vector3.UP, -0.04), Vector3(0.38, 0.13, 0.02)), 0.7, 0.4, 0.84, paper.darkened(0.08))
	_bale(o, f * Transform3D(Basis(Vector3.UP, 0.22), Vector3(-0.3, 0.54, 0)), 0.68, 0.34, 0.8, paper.lerp(Toff.INDIGO, 0.55))
	_bit_solid(chunk, f, 1.5, 0.9, 0.85)
	var c := f * Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.3, 0.89, 0.05))
	var fur := Toff.INK.lightened(0.09)
	City._turned(o, c, [[0.16, 0.0], [0.17, 0.08], [0.13, 0.24], [0.075, 0.36]], 9, [fur], 1.1)
	_egg(o, City._at(c, 0, 0.43, 0.04), Vector3(0.12, 0.1, 0.1), fur)
	for s: float in [-1.0, 1.0]:
		Toff._block(o, c * Transform3D(Basis(Vector3.BACK, -0.25 * s), Vector3(0.07 * s, 0.49, 0.03)), 0.075, 0.1, 0.04, fur, 0.1)
		_egg(o, City._at(c, 0.045 * s, 0.445, 0.125), Vector3(0.022, 0.02, 0.012), Toff.PAPER)
		Toff._bar(o, c * Vector3(0.05 * s, 0.22, 0.1), c * Vector3(0.05 * s, 0.01, 0.17), 0.055, fur)
	_arc(o, c * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.02, 0.035, 0.02)), 0.21, PI * 1.35, PI * 2.3, 6, 0.055, fur)


## The compositors' brew: a kettle on a brazier, and three letters of no alphabet, cut from oak, to sit on.
static func _brew(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D) -> void:
	for k in 3:
		var a := TAU * k / 3.0
		Toff._bar(o, f * Vector3(cos(a) * 0.34, -0.05, sin(a) * 0.34), f * Vector3(cos(a) * 0.27, 0.62, sin(a) * 0.27), 0.05, Toff.INK)
	Toff._lathe(o, f * Vector3(0, 0.2, 0), [[0.1, 0.0], [0.24, 0.08], [0.29, 0.26], [0.25, 0.26], [0.2, 0.16], [0.0, 0.14]], 10, [Toff.INK.lightened(0.1), Toff.INK.lightened(0.14), Toff.GRIT, Toff.INK])
	for k in 7:
		_egg(lamps if k % 2 else o, f * Transform3D(Basis.IDENTITY, Vector3(0.13 * cos(k * 2.4), 0.4, 0.13 * sin(k * 2.4))), Vector3(0.065, 0.05, 0.06), Color("#FF9A3C") if k % 2 else Toff.INK)
	Toff._bar(o, f * Vector3(-0.29, 0.6, 0), f * Vector3(0.29, 0.6, 0), 0.04, Toff.INK)
	var iron := Toff.SLATE.darkened(0.25)
	Toff._lathe(o, f * Vector3(0, 0.62, 0), [[0.12, 0.0], [0.18, 0.06], [0.17, 0.15], [0.09, 0.2], [0.09, 0.22], [0.02, 0.24], [0.03, 0.28], [0.0, 0.29]], 10, [iron, iron, iron.lightened(0.08), Toff.INK])
	Toff._bar(o, f * Vector3(0.13, 0.7, 0), f * Vector3(0.28, 0.82, 0), 0.05, iron)
	_arc(o, City._at(f, 0, 0.76, 0), 0.17, 0.25, PI - 0.25, 8, 0.03, Toff.INK)
	chunk.obstacles.append(Vector3(f.origin.x, f.origin.z, 0.3))
	for i in 3:
		var a: float = [0.5, 2.3, 4.1][i]
		var g := f * Transform3D(Basis(Vector3.UP, 0.4 - a), Vector3(cos(a) * 1.12, 0, sin(a) * 1.12))
		g.origin.y = Toff._at(g.origin.x, g.origin.z).y
		Toff._block(o, City._at(g, 0, -0.06, 0), 0.58, 0.52, 0.54, Salt.OAK_LIT.darkened(0.05 * i), 0.93, Salt.OAK_LIT.lightened(0.06))
		for t: Transform3D in [g * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.47, 0)), City._at(g, 0, 0.2, 0.27)]:
			_arc(o, City._at(t, 0.02 * i, 0.03, 0), 0.15, 2.3 + i * 1.4, 5.0 + i * 1.7, 7, 0.07, Toff.INK)
			Toff._bar(o, t * Vector3(-0.13 + 0.05 * i, -0.02, 0), t * Vector3(0.15, 0.13 - 0.07 * i, 0), 0.065, Toff.INK)
		chunk.obstacles.append(Vector3(g.origin.x, g.origin.z, 0.3))


## A scarecrow in the likeness of the editor of the other paper: his hat, his spectacles, and his last review, pinned to him with a kunai.
static func _rival(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	var coat := Toff.PINE.lerp(Salt.OAK, 0.55)
	Toff._bar(o, f * Vector3(0, -0.3, -0.04), f * Vector3(0, 1.9, -0.04), 0.1, Salt.OAK)
	City._turned(o, f, [[0.36, 0.62], [0.3, 0.8], [0.21, 1.1], [0.25, 1.4], [0.2, 1.52], [0.08, 1.58]], 9, [coat.darkened(0.12), coat, coat, coat.lightened(0.05)], 0.72)
	for k in 9:
		var a := TAU * k / 9.0
		Toff._bar(o, f * Vector3(cos(a) * 0.29, 0.68, sin(a) * 0.2), f * Vector3(cos(a) * 0.36, 0.42 + 0.08 * (k % 3), sin(a) * 0.27), 0.05, STRAW.darkened(0.08 * (k % 2)))
	for s: float in [-1.0, 1.0]:
		var w := f * Transform3D(Basis(Vector3.BACK, -PI * 0.5 * s - 0.06), Vector3(0.16 * s, 1.45 - 0.05 * s, -0.02))
		City._turned(o, w, [[0.1, 0.0], [0.105, 0.3], [0.14, 0.52], [0.11, 0.52]], 7, [coat.lightened(0.04), coat, WOOL.darkened(0.2)])
		for k in 4:
			Toff._bar(o, w * Vector3(0, 0.48, 0), w * Vector3(0.09 * cos(k * 1.7), 0.76 - 0.04 * (k % 2), 0.09 * sin(k * 1.7)), 0.035, STRAW)
		Toff._block(o, f * Transform3D(Basis(Vector3.BACK, 0.35 * s) * Basis(Vector3.RIGHT, -0.12), Vector3(0.02 * s, 1.18, 0.19)), 0.16, 0.36, 0.04, coat.lightened(0.12), 0.6)
		Toff._block(o, f * Transform3D(Basis(Vector3.BACK, PI * 0.5 * s), Vector3(0, 1.52, 0.17)), 0.05, 0.13, 0.05, WOOL.darkened(0.08), 2.2)
	var h := f * Transform3D(Basis(Vector3.BACK, 0.14) * Basis(Vector3.RIGHT, 0.08), Vector3(0, 1.78, 0.02))
	_egg(o, h, Vector3(0.19, 0.23, 0.18), STRAW.lerp(WOOL, 0.45))
	for s: float in [-1.0, 1.0]:
		_egg(o, City._at(h, 0.083 * s, 0.045, 0.165), Vector3(0.07, 0.07, 0.015), WOOL)
		_egg(o, City._at(h, 0.07 * s, 0.035, 0.18), Vector3(0.018, 0.022, 0.012), Toff.INK)
		Toff._bar(o, h * Vector3(0.01 * s, -0.055, 0.19), h * Vector3(0.14 * s, -0.09, 0.16), 0.045, Toff.INK.lightened(0.1))
	City._turned(o, h * Transform3D(Basis(Vector3.BACK, -0.2), Vector3(0.02, 0.15, 0)), [[0.18, 0.0], [0.31, 0.0], [0.31, 0.03], [0.18, 0.05], [0.16, 0.26], [0.2, 0.42], [0.0, 0.42]], 11,
		[Toff.INK, Toff.INK.lightened(0.1), Toff.INK.lightened(0.1), Toff.INDIGO.lightened(0.2), Toff.INK.lightened(0.1)])
	var r := f * Transform3D(Basis(Vector3.BACK, -0.1), Vector3(-0.02, 0.86, 0.26))
	Toff._block(o, r, 0.3, 0.38, 0.02, Toff.PAPER.darkened(0.08))
	for k in 5:
		Toff._block(o, City._at(r, -0.02 * (k % 2), 0.05 + 0.05 * k, 0.008), 0.22 - 0.04 * (k % 2), 0.018, 0.015, Toff.INK)
	Toff._block(o, r * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.35), Vector3(0, 0.33, 0.0)), 0.07, 0.13, 0.025, Toff.GRIT_LIT, 0.5)
	Toff._bar(o, r * Vector3(0, 0.37, 0.12), r * Vector3(0, 0.42, 0.25), 0.03, Toff.INDIGO.lightened(0.1))
	chunk.obstacles.append(Vector3(f.origin.x, f.origin.z, 0.22))


## The cat's prints: over the yard from what Mrs Inkpen spilled, then straight up her wall.
static func _paws(o: Array) -> void:
	for k in 32:
		var i := 1 + k / 8
		var q: Vector2 = PAWS[i].cubic_interpolate(PAWS[i + 1], PAWS[i - 1], PAWS[i + 2], (k % 8) / 8.0)
		var way: Vector2 = (PAWS[i].cubic_interpolate(PAWS[i + 1], PAWS[i - 1], PAWS[i + 2], (k % 8) / 8.0 + 0.06) - q).normalized()
		q += way.orthogonal() * (0.09 if k % 2 else -0.09)
		_paw(o, Transform3D(Basis(Vector3(-way.y, 0, way.x), Vector3.UP, Vector3(-way.x, 0, -way.y)), Toff._at(q.x, q.y) + Vector3.UP * 0.06))
	var y := Land.height(HOUSE[0] - HOUSE[2] * 0.5, HOUSE[1] + HOUSE[3] * 0.5)
	for k in 17:
		var h := 0.2 + 0.3 * k
		if (h > 2.45 and h < 3.0) or (h > 3.4 and h < 3.75):
			continue  # it went over the beams in a stride
		var out: float = HOUSE[1] + HOUSE[3] * 0.5 + (0.31 if h > 2.7 else 0.06)
		_paw(o, Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(283.0 - 0.35 * smoothstep(1.0, 4.5, h) + (0.09 if k % 2 else -0.09), y + h, out)))


## A paw's mark in the plane of `f`, going towards its -z: one face, and no ink line of its own.
static func _paw(o: Array, f: Transform3D) -> void:
	for q: Vector3 in [Vector3(0, 0.03, 0.07), Vector3(-0.075, -0.05, 0.034), Vector3(-0.027, -0.085, 0.036), Vector3(0.027, -0.085, 0.036), Vector3(0.075, -0.05, 0.034)]:
		var c := f * Vector3(q.x, 0, q.y)
		for k in 6:
			var a := Vector2.from_angle(TAU * k / 6.0) * q.z
			var b := Vector2.from_angle(TAU * (k + 1) / 6.0) * q.z
			Toff._tri(o, c, c + f.basis * Vector3(a.x, 0, a.y), c + f.basis * Vector3(b.x, 0, b.y), f.basis.y, Toff.INK, c - f.basis.y)

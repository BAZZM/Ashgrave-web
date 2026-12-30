extends RefCounted
## ---- The small things standing about at Hawton's Tup Mart and in Howarth's Inkpen Yard (docs/CITIES.md, "Round eight"): the desktop tier
## only, their solids with them, so a phone never reads this script. In the east's pack; overworld_hcity.gd `_dressing` loads it (never a preload:
## it names that script here) and calls put() once a chunk. Every spot is in SPOTS. No words on anything: letter sheets cost memory.
## Pictures: hcity_bot.gd, views `bits_*`.

const Solids := preload("res://scripts/solids.gd")
const Toff := preload("res://scripts/toff_kit.gd")
const Salt := preload("res://scripts/overworld_salt.gd")
const City := preload("res://scripts/overworld_scity.gd")
const South := preload("res://scripts/overworld_hcity.gd")

const Kit := preload("res://scripts/overworld_kit.gd")
const STRAW := Color("#B9A36C")
const STEEL := Color("#8E9BB4")
const FOAM := Color("#EDEBE4")
const TWEED := Color("#3C463C")
const COAL := Color("#1B1D2A")

## Each: [x, z, turn in degrees (its front, +z, at 0 looks south), what makes it].
const SPOTS := [
	[507.95, 293.45, -90.0, "_crooks"], [506.7, 304.5, 20.0, "_urn"], [489.9, 308.4, 14.0, "_dip"],
	[278.0, 290.4, 20.0, "_inkwell"], [273.4, 301.3, 160.0, "_reams"], [261.9, 297.7, 30.0, "_brazier"], [285.4, 289.2, -50.0, "_rival"]]
## The tally board hangs on the ring's outside at this angle; the last sheep has got off it onto the planks beside.
const TALLY := 111.375
## The cat's way through the ink, bent by its middle point: [from, by, to, steps].
const PAWS := [[Vector2(278.7, 290.9), Vector2(280.2, 289.6), Vector2(282.85, 287.5), 9], [Vector2(277.4, 291.0), Vector2(273.6, 293.6), Vector2(270.6, 290.4), 15]]


static func put(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	for s: Array in SPOTS:
		if rect.has_point(Vector2(s[0], s[1])):
			(load("res://scripts/overworld_hcity_bits.gd") as GDScript).call(s[3], chunk, o, lamps, City._stand(s[0], s[1], s[2]))
	if rect.has_point(South.RING):
		_tally(o)
	if rect.has_point(Vector2(South.VAN[0], South.VAN[1])):
		_boots(o, City._stand(South.VAN[0], South.VAN[1], South.VAN[2]))
	var ink := Toff._new()
	_paws(rect, ink)
	Toff._commit(chunk, ink, Kit.baked_mat(), false)


# ---------------------------------------------------------------- shapes

## A turned thing in any frame: Toff._lathe about f's upright.
static func _turned(o: Array, f: Transform3D, prof: Array, segs: int, cols: Array, squash := 1.0) -> void:
	var m := Toff._new()
	Toff._lathe(m, Vector3.ZERO, prof, segs, cols, squash)
	Toff._add(o, m, f)


static func _solid(chunk: Dictionary, f: Transform3D, w: float, d: float, h: float) -> void:
	chunk.solids.append(Solids.box(f.origin.x, f.origin.z, f.basis.get_euler().y, w, d, -INF, f.origin.y + h))


## A bent stick: bars through `pts` of f.
static func _bent(o: Array, f: Transform3D, pts: Array, thick: float, col: Color) -> void:
	for i in pts.size() - 1:
		Toff._bar(o, f * (pts[i] as Vector3), f * (pts[i + 1] as Vector3).lerp(pts[i], -0.12), thick, col)


## A flat round mark facing f's up, `r` by `r2`, no ink line.
static func _dab(o: Array, f: Transform3D, x: float, y: float, r: float, r2: float, col: Color) -> void:
	var c := f * Vector3(x, 0, y)
	for i in 7:
		var a := TAU * i / 7.0
		var b := TAU * (i + 1) / 7.0
		Toff._tri(o, c, f * Vector3(x + cos(a) * r, 0, y + sin(a) * r2), f * Vector3(x + cos(b) * r, 0, y + sin(b) * r2), f.basis.y, col, c - f.basis.y)


# ---------------------------------------------------------------- Hawton: the Tup Mart

## The shepherds' crooks, left at the inn's wall while their owners are inside. One is a sickle on a chain. Nobody has asked.
static func _crooks(chunk: Dictionary, o: Array, _lamps: Array, f: Transform3D) -> void:
	for s: float in [-1.0, 1.0]:
		Toff._block(o, City._at(f, 1.08 * s, -0.1, 0), 0.12, 1.5, 0.12, Toff.INK, 0.8)
		Toff._block(o, City._at(f, 1.08 * s, -0.05, 0.05), 0.14, 0.16, 0.62, Toff.INK)
	Toff._block(o, City._at(f, 0, 0.32, 0.12), 2.2, 0.09, 0.08, Salt.OAK)
	Toff._block(o, City._at(f, 0, 1.18, 0.0), 2.2, 0.1, 0.09, Salt.OAK)
	# [x, height, how it leans, wood, the crook's size]
	for q: Array in [[-0.84, 1.78, 0.03, Salt.OAK_LIT, 0.17], [-0.5, 1.98, -0.02, STRAW.darkened(0.2), 0.19], [-0.12, 1.2, 0.05, Salt.OAK_LIT.lightened(0.08), 0.12], [0.22, 1.88, -0.03, Salt.OAK, 0.19]]:
		var x: float = q[0]
		var h: float = q[1]
		var r: float = q[4]
		Toff._bar(o, f * Vector3(x, 0.02, 0.3), f * Vector3(x + float(q[2]), h, 0.1), 0.065, q[3])
		var pts: Array = []
		for k in 8:
			var a := PI - k * 0.56
			pts.append(Vector3(x + float(q[2]) + r + cos(a) * r, h + sin(a) * r * 1.1, 0.1))
		_bent(o, f, pts, 0.085, STRAW.darkened(0.12))
	Toff._bar(o, f * Vector3(0.66, 0.02, 0.3), f * Vector3(0.7, 1.86, 0.08), 0.075, Toff.INK.lightened(0.12))
	Toff._bar(o, f * Vector3(0.7, 1.66, 0.08), f * Vector3(0.7, 1.96, 0.08), 0.12, STEEL.darkened(0.35))
	var blade: Array = []
	for k in 7:
		var a := PI * 0.86 - k * 0.42
		blade.append(Vector3(1.02 + cos(a) * 0.36, 1.86 + sin(a) * 0.34, 0.08))
	for k in 6:
		var p: Vector3 = blade[k]
		var q: Vector3 = blade[k + 1]
		Toff._bar(o, f * p, f * q.lerp(p, -0.12), 0.13 - 0.016 * k, STEEL.lightened(0.06 * (k % 2)))
	# Its chain, looped over the rail, and the weight on the end.
	var last := Vector3(0.68, 1.6, 0.16)
	for k in 9:
		var t := (k + 1) / 9.0
		var p := Vector3(0.68 + 0.3 * t, 1.6 - 1.5 * t * (1.0 - t) - 0.62 * t, 0.2)
		Toff._bar(o, f * last, f * p, 0.055 if k % 2 else 0.035, STEEL.darkened(0.1))
		last = p
	_turned(o, City._at(f, last.x, last.y - 0.2, last.z), [[0.0, 0.0], [0.1, 0.06], [0.08, 0.16], [0.03, 0.22]], 7, [STEEL.darkened(0.2)])
	_solid(chunk, f, 2.3, 0.5, 1.3)


## Tea for the bidders. The urn is bigger than some of the lots, and the pie has been guarded.
static func _urn(chunk: Dictionary, o: Array, _lamps: Array, f: Transform3D) -> void:
	for z: float in [-0.21, 0.21]:
		Toff._block(o, City._at(f, 0, 0.74, z), 2.0, 0.07, 0.38, Salt.OAK_LIT.darkened(0.06 * float(z > 0.0)))
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Toff._bar(o, f * Vector3(0.9 * s, -0.1, 0.36 * z), f * Vector3(0.74 * s, 0.76, 0.24 * z), 0.09, Salt.OAK)
		Toff._bar(o, f * Vector3(0.84 * s, 0.3, -0.3), f * Vector3(0.84 * s, 0.3, 0.3), 0.06, Salt.OAK)
	var u := City._at(f, -0.66, 0.81, -0.04)
	_turned(o, u, [[0.24, 0.0], [0.2, 0.06], [0.14, 0.1], [0.27, 0.24], [0.31, 0.5], [0.28, 0.72], [0.32, 0.75], [0.26, 0.82], [0.14, 0.93], [0.05, 0.95], [0.07, 1.02], [0.0, 1.07]], 12,
		[Toff.INK, Toff.INK, COAL.lightened(0.08), COAL.lightened(0.14), COAL.lightened(0.1), STEEL.darkened(0.3), STEEL.darkened(0.45), COAL.lightened(0.14)])
	for s: float in [-1.0, 1.0]:
		_bent(o, u, [Vector3(0.29 * s, 0.62, 0), Vector3(0.42 * s, 0.6, 0), Vector3(0.42 * s, 0.44, 0), Vector3(0.3 * s, 0.4, 0)], 0.045, STEEL.darkened(0.2))
	Toff._bar(o, u * Vector3(0, 0.2, 0.24), u * Vector3(0, 0.17, 0.44), 0.07, STEEL)
	Toff._bar(o, u * Vector3(0, 0.19, 0.4), u * Vector3(0, 0.3, 0.4), 0.04, STEEL.darkened(0.3))
	var mugs := [Toff.SLATE, Toff.PAPER, Toff.PINE, Toff.SLATE.lightened(0.1), Toff.PAPER, Toff.PINE.lightened(0.06)]
	for k in 6:
		var m: Color = mugs[k]
		_turned(o, City._at(f, -0.24 + 0.17 * k, 0.81, 0.24 - 0.05 * (k % 2)), [[0.055, 0.0], [0.065, 0.14], [0.05, 0.14], [0.0, 0.11]], 7, [m, m.lightened(0.1), Color("#5A3A26")])
	_turned(o, City._at(f, -0.1, 0.81, -0.18), [[0.1, 0.0], [0.11, 0.2], [0.09, 0.2], [0.0, 0.18]], 9, [Toff.PAPER, Toff.PAPER, FOAM])
	# The pie, a slice gone, and the throwing star that is keeping the rest.
	_turned(o, City._at(f, 0.5, 0.81, -0.14), [[0.17, 0.0], [0.25, 0.07], [0.24, 0.1], [0.1, 0.16], [0.0, 0.17]], 12, [Toff.SLATE, STRAW.darkened(0.25), STRAW, STRAW.lightened(0.1)])
	for k in 4:
		var a := k * PI * 0.5 + 0.3
		var star := f * Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0.5, 1.03, -0.12))
		Toff._block(o, star * Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO), 0.09, 0.13, 0.025, STEEL, 0.05)
	_solid(chunk, f, 2.0, 0.8, 0.82)


## The sheep dip, which has become a bath. The occupant is in no hurry and has brought ducks.
static func _dip(chunk: Dictionary, o: Array, _lamps: Array, f: Transform3D) -> void:
	_turned(o, City._at(f, 0, -0.1, 0), [[0.94, 0.0], [1.04, 0.62], [0.97, 0.66], [0.93, 0.5], [0.0, 0.5]], 16, [Salt.OAK, Salt.OAK_LIT, Salt.OAK.darkened(0.3), Toff.SLATE.lightened(0.18)], 0.66)
	for y: float in [0.08, 0.42]:
		var r := 0.965 + 0.13 * y
		_turned(o, City._at(f, 0, y, 0), [[r, 0.0], [r + 0.03, 0.0], [r + 0.03, 0.08], [r, 0.08]], 16, [Toff.INK], 0.67)
	for k in 15:
		# Suds, heaped over his back and slopping at the edge.
		var a := k * 2.4
		var d := sqrt((k + 0.5) / 15.0)
		var s := 0.16 + 0.08 * absf(sin(k * 1.9))
		South._egg(o, City._at(f, -0.24 + cos(a) * d * 0.56, 0.48 + 0.26 * (1.0 - d), sin(a) * d * 0.4), Vector3(s * 1.15, s, s), FOAM.darkened(0.05 * (k % 3)))
	South._egg(o, City._at(f, 0.42, 0.62, 0), Vector3(0.24, 0.28, 0.23), FOAM)
	var head := f * Transform3D(Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, 0.12), Vector3(0.6, 0.86, 0.02))
	South._egg(o, head, Vector3(0.24, 0.16, 0.15), COAL.lightened(0.05))
	for s: float in [-1.0, 1.0]:
		South._egg(o, head * Transform3D(Basis(Vector3.RIGHT, 0.45 * s), Vector3(-0.12, 0.06, 0.2 * s)), Vector3(0.07, 0.045, 0.12), COAL.lightened(0.05))
		# Eyes shut: a pale line each.
		Toff._block(o, City._at(head, 0.08, 0.05, 0.125 * s), 0.1, 0.025, 0.03, Toff.PAPER)
	# A folded cloth on his head, as is done in better baths.
	Toff._block(o, City._at(head, -0.06, 0.14, 0), 0.26, 0.07, 0.24, Toff.PAPER)
	Toff._block(o, City._at(head, -0.06, 0.2, 0), 0.24, 0.05, 0.22, Toff.INDIGO.lightened(0.15))
	for q: Array in [[0.72, 0.32, 0.4, 1.0], [0.5, -0.42, -1.2, 0.8], [0.84, -0.12, 2.2, 0.7]]:
		var duck := f * Transform3D(Basis(Vector3.UP, q[2]).scaled(Vector3.ONE * float(q[3])), Vector3(q[0], 0.46, q[1]))
		South._egg(o, duck, Vector3(0.13, 0.08, 0.09), STRAW.lightened(0.12))
		South._egg(o, City._at(duck, 0.09, 0.12, 0), Vector3(0.065, 0.065, 0.06), STRAW.lightened(0.16))
		Toff._block(o, City._at(duck, 0.09, 0.115, 0), 0.14, 0.035, 0.125, Toff.INDIGO)
		Toff._block(o, City._at(duck, 0.165, 0.09, 0), 0.07, 0.025, 0.05, Toff.INK)
	# The plank he came up.
	Toff._bar(o, f * Vector3(1.0, 0.55, 0.1), f * Vector3(1.95, -0.02, 0.24), 0.07, Salt.OAK)
	for s: float in [-0.1, 0.1]:
		Toff._bar(o, f * Vector3(0.98, 0.58, 0.12 + s), f * Vector3(1.95, 0.02, 0.26 + s), 0.13, Salt.OAK_LIT)
	for k in 3:
		var p := Vector3(1.15 + 0.25 * k, 0.55 - 0.147 * k, 0.17 + 0.03 * k)
		Toff._block(o, City._at(f, p.x, p.y, p.z), 0.05, 0.05, 0.36, Salt.OAK)
	_solid(chunk, f, 1.9, 1.2, 0.6)


## A sheep in chalk on f's face, `s` its size.
static func _chalk(o: Array, f: Transform3D, s: float) -> void:
	for q: Array in [[0.0, 0.0, 0.2, 0.12], [-0.08, 0.05, 0.11, 0.08], [0.08, 0.05, 0.11, 0.08]]:
		South._egg(o, City._at(f, float(q[0]) * s, float(q[1]) * s, 0), Vector3(float(q[2]) * s, float(q[3]) * s, 0.02), City.CHALK)
	South._egg(o, City._at(f, 0.23 * s, 0.09 * s, 0), Vector3(0.09 * s, 0.065 * s, 0.022), City.CHALK)
	for x: float in [-0.11, -0.05, 0.06, 0.12]:
		Toff._block(o, City._at(f, x * s, -0.22 * s, 0), 0.035 * s, 0.14 * s, 0.03, City.CHALK)


## How many sheep there are, in chalk. There were nine.
static func _tally(o: Array) -> void:
	var at := func(a: float) -> Transform3D:
		var p: Vector2 = South._polar(a, 6.27)
		return Transform3D(Basis(Vector3.UP, PI * 0.5 - deg_to_rad(a)), Vector3(p.x, Land.MART_Y, p.y))
	var f: Transform3D = at.call(TALLY)
	Toff._block(o, City._at(f, 0, 0.2, 0.05), 1.16, 0.98, 0.07, Salt.OAK_LIT)
	Toff._block(o, City._at(f, 0, 0.26, 0.07), 1.04, 0.86, 0.07, Color("#262B3A"))
	for k in 8:
		_chalk(o, City._at(f, -0.32 + 0.31 * (k % 3), 0.95 - 0.26 * (k / 3), 0.115), 0.56)
	Toff._block(o, City._at(f, 0, 0.14, 0.12), 0.7, 0.05, 0.12, Salt.OAK)
	Toff._block(o, City._at(f, 0.2, 0.19, 0.13), 0.1, 0.035, 0.035, City.CHALK)
	# The ninth, on the planks and going.
	var g: Transform3D = at.call(TALLY - 11.25)
	_chalk(o, City._at(g, -0.42, 0.58, 0.06) * Transform3D(Basis(Vector3.BACK, 0.45), Vector3.ZERO), 0.62)


## Marigold's rail: her boots, her good boots, and two pairs of straw sandals in a size no shepherd takes.
static func _boots(o: Array, f: Transform3D) -> void:
	var z := 1.5
	Toff._bar(o, f * Vector3(-0.35, 1.06, z), f * Vector3(2.0, 1.02, z), 0.065, STRAW.darkened(0.12))
	for x: float in [-0.2, 1.85]:
		Toff._bar(o, f * Vector3(x, 1.0, 1.1), f * Vector3(x, 1.0, z + 0.05), 0.07, Salt.OAK_LIT)
	for q: Array in [[0.0, Toff.INK.lightened(0.14)], [0.2, Toff.INK.lightened(0.14)], [1.42, STEEL.darkened(0.12)], [1.62, STEEL.darkened(0.12)]]:
		var b := f * Transform3D(Basis(Vector3.BACK, 0.05 * sin(float(q[0]) * 20.0)), Vector3(q[0], 0.62, z))
		_turned(o, b, [[0.07, 0.0], [0.075, 0.2], [0.085, 0.38], [0.0, 0.38]], 8, [q[1], (q[1] as Color).lightened(0.05), Toff.INK])
		South._egg(o, City._at(b, 0, 0.01, 0.1), Vector3(0.075, 0.07, 0.17), q[1])
		Toff._block(o, City._at(b, 0, -0.08, 0.07), 0.13, 0.035, 0.33, Toff.INK)
	for x: float in [0.62, 0.86]:
		for s: float in [-0.05, 0.05]:
			Toff._bar(o, f * Vector3(x + s, 1.04, z), f * Vector3(x + s * 0.4, 0.78, z + 0.06), 0.022, STRAW)
		var sole := f * Transform3D(Basis(Vector3.RIGHT, -1.15) * Basis(Vector3.UP, 0.25), Vector3(x, 0.66, z + 0.08))
		_turned(o, sole, [[0.2, 0.0], [0.21, 0.035], [0.0, 0.04]], 10, [STRAW.darkened(0.3), STRAW], 0.45)
		Toff._bar(o, sole * Vector3(-0.05, 0.05, -0.07), sole * Vector3(0.09, 0.07, 0.0), 0.03, Toff.INDIGO.lightened(0.1))
		Toff._bar(o, sole * Vector3(-0.05, 0.05, 0.07), sole * Vector3(0.09, 0.07, 0.0), 0.03, Toff.INDIGO.lightened(0.1))


# ---------------------------------------------------------------- Howarth: Inkpen Yard

## Ink by the barrel, and the brush it takes. It has been knocked over once already today: see the prints.
static func _inkwell(chunk: Dictionary, o: Array, _lamps: Array, f: Transform3D) -> void:
	_turned(o, City._at(f, 0, -0.05, 0), [[0.33, 0.0], [0.4, 0.3], [0.41, 0.5], [0.35, 0.86], [0.3, 0.86], [0.3, 0.76], [0.0, 0.76]], 12, [Salt.OAK_LIT, Salt.OAK_LIT.lightened(0.06), Salt.OAK_LIT, Toff.INK, Toff.INK, Toff.INK.lightened(0.08)])
	for q: Vector2 in [Vector2(0.12, 0.372), Vector2(0.62, 0.392)]:
		_turned(o, City._at(f, 0, q.x, 0), [[q.y, 0.0], [q.y + 0.025, 0.0], [q.y + 0.025, 0.09], [q.y, 0.09]], 12, [Toff.SLATE.darkened(0.3)])
	for k in 5:
		# What ran down the side.
		var a := [0.2, 0.75, 1.5, 2.5, 4.4][k] as float
		Toff._bar(o, f * Vector3(cos(a) * 0.36, 0.8, sin(a) * 0.36), f * Vector3(cos(a) * 0.43, 0.5 - 0.12 * (k % 3), sin(a) * 0.43), 0.07, Toff.INK)
	_turned(o, City._at(f, 0.25, 0.0, 0.3), [[0.62, 0.03], [0.5, 0.045], [0.0, 0.05]], 11, [Toff.INK], 0.7)
	# The brush, taller than Mrs Inkpen, its head up to dry.
	var b := f * Transform3D(Basis(Vector3.BACK, 0.16) * Basis(Vector3.RIGHT, 0.1), Vector3(0.08, 0.55, -0.05))
	_turned(o, b, [[0.06, 0.0], [0.055, 1.35], [0.0, 1.35]], 8, [STRAW.darkened(0.06)])
	_turned(o, City._at(b, 0, 1.28, 0), [[0.08, 0.0], [0.12, 0.08], [0.12, 0.26], [0.0, 0.26]], 9, [Toff.INDIGO.lightened(0.12)])
	_turned(o, City._at(b, 0, 1.52, 0), [[0.12, 0.0], [0.19, 0.2], [0.17, 0.36], [0.07, 0.64], [0.0, 0.84]], 10, [Toff.PAPER.darkened(0.12), Toff.INK.lightened(0.05), Toff.INK, Toff.INK])
	chunk.obstacles.append(Vector3(f.origin.x, f.origin.z, 0.42))


## Paper by the bale on a pallet, and Comma on top of it: Semicolon's understudy (paper_round.gd has Semicolon), who does the nights she is out.
static func _reams(chunk: Dictionary, o: Array, _lamps: Array, f: Transform3D) -> void:
	for z: float in [-0.42, 0.0, 0.42]:
		Toff._block(o, City._at(f, 0, -0.08, z), 1.9, 0.16, 0.12, Toff.INK)
	for k in 6:
		Toff._block(o, City._at(f, -0.79 + 0.316 * k, 0.08, 0), 0.27, 0.06, 1.1, Salt.OAK.darkened(0.06 * (k % 2)))
	for q: Array in [[-0.47, 0.14, 0.0, 0.03, 4, 0.0], [0.47, 0.14, 0.02, -0.05, 4, 0.03], [-0.3, 0.7, 0.0, 0.16, 3, 0.16]]:
		var b := f * Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], q[1], q[2]))
		for i in int(q[4]):
			Toff._block(o, City._at(b, 0.012 * sin(i * 2.0), 0.14 * i, 0.012 * cos(i * 3.0)), 0.84, 0.128, 0.9, Toff.PAPER.darkened(float(q[5]) + 0.045 * (i % 2)))
		var h := 0.14 * int(q[4])
		for s: float in [-0.22, 0.22]:
			Toff._block(o, City._at(b, s, -0.01, 0), 0.06, h + 0.015, 0.93, STRAW.darkened(0.22))
		Toff._block(o, City._at(b, 0, -0.01, 0), 0.87, h + 0.012, 0.06, STRAW.darkened(0.22))
	# The cat: a tall one, sat up, tail round her feet, one paw still wet.
	var c := f * Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.3, 1.12, 0.02))
	var fur := COAL.darkened(0.15)
	_turned(o, c, [[0.17, 0.0], [0.19, 0.1], [0.14, 0.3], [0.09, 0.44], [0.0, 0.48]], 9, [fur])
	South._egg(o, City._at(c, 0, 0.55, 0.03), Vector3(0.13, 0.115, 0.115), fur)
	for s: float in [-1.0, 1.0]:
		Toff._block(o, City._at(c, 0.08 * s, 0.61, 0.02), 0.09, 0.14, 0.05, fur, 0.1)
		Toff._block(o, City._at(c, 0.05 * s, 0.55, 0.125), 0.045, 0.035, 0.03, Toff.PAPER)
		Toff._bar(o, c * Vector3(0.055 * s, 0.02, 0.17), c * Vector3(0.045 * s, 0.32, 0.09), 0.065, fur)
	var tail: Array = []
	for k in 8:
		var a := 2.7 - k * 0.42
		tail.append(Vector3(cos(a) * 0.24, 0.035, sin(a) * 0.22))
	_bent(o, c, tail, 0.06, fur)
	_solid(chunk, f, 1.9, 1.1, 0.72)


## The printers' break: a kettle on a brazier, and three stools that are type: I, N and K, never sat in that order.
static func _brazier(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D) -> void:
	for k in 3:
		var a := k * TAU / 3.0 + 0.5
		Toff._bar(o, f * Vector3(cos(a) * 0.36, -0.05, sin(a) * 0.36), f * Vector3(cos(a) * 0.27, 0.62, sin(a) * 0.27), 0.06, Toff.INK)
	_turned(o, City._at(f, 0, 0.36, 0), [[0.16, 0.0], [0.33, 0.24], [0.36, 0.3], [0.3, 0.3], [0.26, 0.24], [0.0, 0.22]], 10, [COAL.lightened(0.12), STEEL.darkened(0.35), COAL, COAL, COAL])
	for k in 8:
		var a := k * 2.4
		var lit := k % 2 == 0
		Toff._block(lamps if lit else o, f * Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 0.17, 0.58, sin(a) * 0.17)), 0.12, 0.1, 0.1, Salt.LAMP if lit else COAL, 0.7)
	for s: float in [-0.12, 0.12]:
		Toff._bar(o, f * Vector3(-0.35, 0.7, s), f * Vector3(0.35, 0.7, s), 0.035, Toff.INK)
	var t := f * Transform3D(Basis(Vector3.UP, 0.7), Vector3(0, 0.72, 0))
	_turned(o, t, [[0.17, 0.0], [0.21, 0.08], [0.17, 0.21], [0.08, 0.25], [0.03, 0.27], [0.04, 0.32], [0.0, 0.33]], 10, [Toff.SLATE, Toff.SLATE.lightened(0.08), Toff.SLATE, Toff.INK])
	Toff._bar(o, t * Vector3(0.16, 0.09, 0), t * Vector3(0.34, 0.2, 0), 0.06, Toff.SLATE)
	_bent(o, t, [Vector3(-0.17, 0.18, 0), Vector3(-0.15, 0.38, 0), Vector3(0, 0.45, 0), Vector3(0.15, 0.38, 0), Vector3(0.17, 0.18, 0)], 0.035, Toff.INK)
	chunk.obstacles.append(Vector3(f.origin.x, f.origin.z, 0.4))
	# The type, cut backwards as type is: what each block says, as strokes [x, y, x, y] on a face of 1 by 1.
	var cut := [[[-0.2, 0.3, -0.2, -0.3], [0.2, 0.3, -0.2, -0.3], [0.2, -0.3, 0.2, 0.3]], [[0.2, 0.3, 0.2, -0.3], [0.2, 0.0, -0.18, 0.32], [0.2, 0.0, -0.18, -0.32]], [[-0.14, 0.3, 0.14, 0.3], [0.0, 0.3, 0.0, -0.3], [-0.14, -0.3, 0.14, -0.3]]]
	var at := [[-1.05, 0.55, 0.4], [1.0, 0.5, -0.5], [-0.25, -1.1, 0.15]]
	for k in 3:
		var p := f * Vector3(at[k][0], 0, at[k][1])
		var b := Transform3D(f.basis * Basis(Vector3.UP, at[k][2]), Toff._at(p.x, p.z) - Vector3.UP * 0.05)
		var tone := Salt.OAK_LIT.lightened(0.1 - 0.05 * k)
		Toff._block(o, b, 0.56, 0.58, 0.56, tone)
		Toff._block(o, City._at(b, 0, 0.1, 0), 0.575, 0.045, 0.575, tone.darkened(0.35))
		for face in 2:
			# On its side, and on its top where the sitting has not worn it off.
			var g := City._at(b, 0, 0.3, 0.29) if face == 0 else b * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.59, 0))
			for l: Array in cut[k]:
				Toff._bar(o, g * Vector3(float(l[0]) * 0.62, float(l[1]) * 0.62, 0), g * Vector3(float(l[2]) * 0.62, float(l[3]) * 0.62, 0), 0.075, Toff.INK)
		chunk.solids.append(Solids.box(p.x, p.z, b.basis.get_euler().y, 0.5, 0.5, -INF, b.origin.y + 0.58))


## The rival editor, in straw: spectacles, a top hat and a mask, for he prints what he is told and will not say by whom. His last review is pinned to him.
static func _rival(chunk: Dictionary, o: Array, _lamps: Array, f: Transform3D) -> void:
	Toff._block(o, City._at(f, 0, -0.2, 0), 0.13, 2.0, 0.13, Salt.OAK)
	Toff._bar(o, f * Vector3(-0.95, 1.36, 0), f * Vector3(0.95, 1.34, 0), 0.09, Salt.OAK)
	# The coat: a skirt cut away in front, a body, sleeves along the bar.
	Toff._block(o, City._at(f, 0, 0.4, 0), 0.74, 0.6, 0.42, TWEED.darkened(0.12), 0.68)
	Toff._block(o, City._at(f, 0, 0.98, 0), 0.5, 0.52, 0.3, TWEED, 1.16)
	Toff._block(o, City._at(f, 0, 1.16, 0.12), 0.2, 0.33, 0.1, Toff.PAPER, 1.3)
	for s: float in [-1.0, 1.0]:
		Toff._bar(o, f * Vector3(0.2 * s, 1.37, 0), f * Vector3(0.78 * s, 1.35, 0), 0.23, TWEED.lightened(0.04))
		Toff._bar(o, f * Vector3(0.74 * s, 1.35, 0), f * Vector3(0.8 * s, 1.35, 0), 0.25, TWEED.darkened(0.2))
		# The lapels.
		Toff._bar(o, f * Vector3(0.07 * s, 1.08, 0.19), f * Vector3(0.19 * s, 1.47, 0.16), 0.09, TWEED.darkened(0.25))
		for k in 4:
			Toff._bar(o, f * Vector3(0.78 * s, 1.35, 0), f * Vector3(1.04 * s, 1.24 + 0.075 * k, 0.05 - 0.04 * (k % 3)), 0.045, STRAW.lightened(0.06 * (k % 2)))
	for k in 7:
		var x := -0.3 + 0.1 * k
		Toff._bar(o, f * Vector3(x, 0.45, 0.05 * (k % 2)), f * Vector3(x * 1.25, 0.2 - 0.05 * (k % 3), 0.06 * (k % 2)), 0.055, STRAW.darkened(0.08 * (k % 2)))
	var h := f * Transform3D(Basis(Vector3.BACK, 0.07), Vector3(0, 1.74, 0.02))
	South._egg(o, h, Vector3(0.21, 0.24, 0.2), STRAW.lightened(0.08))
	_turned(o, City._at(h, 0, -0.2, 0), [[0.15, 0.0], [0.215, 0.1], [0.218, 0.19], [0.0, 0.19]], 9, [Toff.INK.lightened(0.04)])
	for s: float in [-1.0, 1.0]:
		# Spectacles: a ring, a paper eye, a pupil looking at his own copy.
		var e := h * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.088 * s, 0.065, 0.19))
		_turned(o, e, [[0.085, 0.0], [0.085, 0.03], [0.062, 0.03], [0.0, 0.025]], 10, [Toff.INK, Toff.INK, Toff.PAPER])
		Toff._block(o, City._at(h, 0.075 * s, 0.03, 0.215), 0.035, 0.035, 0.02, Toff.INK)
		Toff._bar(o, h * Vector3(0.03 * s, 0.13, 0.22), h * Vector3(0.16 * s, 0.185, 0.19), 0.035, Toff.INK)
	_turned(o, City._at(h, 0, 0.15, 0), [[0.33, 0.0], [0.34, 0.035], [0.2, 0.05], [0.19, 0.14], [0.19, 0.16], [0.215, 0.5], [0.0, 0.5]], 12, [Toff.INK, Toff.INK, Toff.INK, Toff.INDIGO.lightened(0.1), Toff.INK.lightened(0.06), Toff.INK.lightened(0.1)])
	South._page(o, f * Vector3(-0.19, 1.02, 0.27), f * Vector3(0.19, 1.02, 0.27), 0.5, 0, 0.4)
	Toff._bar(o, f * Vector3(0.0, 0.98, 0.24), f * Vector3(0.04, 1.06, 0.42), 0.05, STEEL)
	chunk.obstacles.append(Vector3(f.origin.x, f.origin.z, 0.3))


## Where one of the cats has walked: a pad and four toes, over the yard, and up the front of the house.
static func _paws(rect: Rect2, o: Array) -> void:
	for w in PAWS.size():
		var p: Array = PAWS[w]
		var n: int = p[3]
		for k in n:
			var t := (k + 0.5) / n
			var a: Vector2 = p[0]
			var b: Vector2 = p[1]
			var c: Vector2 = p[2]
			var way := ((b - a) * (1.0 - t) + (c - b) * t).normalized()
			var q := a.lerp(b, t).lerp(b.lerp(c, t), t) + Vector2(-way.y, way.x) * (0.13 if k % 2 else -0.13)
			if rect.has_point(q):
				var y := Vector3.UP * 0.07
				_paw(o, Transform3D(Basis(Vector3.UP, -way.angle() - PI * 0.5), Toff._at(q.x, q.y) + y), Toff.INK.lerp(Toff.SLATE, 0.5 * t * float(w)))
	var hx: float = South.HOUSE[0]
	var hz: float = South.HOUSE[1] + float(South.HOUSE[3]) * 0.5
	if rect.has_point(Vector2(hx, South.HOUSE[1])):
		var g := Land.height(hx - float(South.HOUSE[2]) * 0.5, hz)
		for k in 11:
			var y := 0.3 + 0.42 * k
			if absf(y - 2.78) < 0.2:
				continue
			_paw(o, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(hx + 1.72 + (0.12 if k % 2 else -0.12), g + y, hz + (0.04 if y < 2.7 else 0.29))), Toff.INK)


## One print on f's ground, walking to f's -z.
static func _paw(o: Array, f: Transform3D, col: Color) -> void:
	_dab(o, f, 0, 0.04, 0.085, 0.07, col)
	for k in 4:
		_dab(o, f, -0.105 + 0.07 * k, -0.075 - 0.035 * float(k == 1 or k == 2), 0.032, 0.042, col)

extends RefCounted

## The menu set of the Medieval Ninja Magic theme, for the cel look: brush strokes, round stamped seals, hung cloth and
## paper slips in place of boxes. The rule for which is which: paper tells you something, brush ink is an action or a
## name, cloth is what you own, an ink ring is strength.
##
## Every shape is one small mesh with its colours in its corners, built once and kept (one draw each, however often the
## HUD is redrawn), with a soft edge a pixel wide. No textures, so the phone tier can afford them all.

const LookUi := preload("res://scripts/look_ui.gd")
const Look := preload("res://scripts/look.gd")

const INK := Color("#0D0F1A")
const NAVY := Color("#2C3557")
const PAPER := Color("#EFE7D2")
const RED := Color("#D23A2A")
const BRASS := Color("#D9A441")
const JADE := Color("#3FE0B0")
const CLOTH := Color("#7C2A2C")
const CLOTH_DARK := Color("#4E1A20")
const COUNT := Color("#FFE94A")

## A seal's sign, as strokes in a square from -30 to 30.
const SIGNS := {
	"bag": [[-14, -9, -21, 4, -20, 17, -10, 24, 0, 25, 10, 24, 20, 17, 21, 4, 14, -9, -14, -9], [-14, -9, -10, -20, 0, -24, 10, -20, 14, -9]],
	"map": [[-25, -17, -8, -24, 8, -17, 25, -24, 25, 16, 8, 23, -8, 16, -25, 23, -25, -17], [-8, -24, -8, 16], [8, -17, 8, 23]],
	"skills": [[0, -27, 7, -7, 27, 0, 7, 7, 0, 27, -7, 7, -27, 0, -7, -7, 0, -27]],
	"quests": [[-18, -24, 15, -24, 21, -19, 21, -12, -9, -12, -9, 18, -14, 24, -20, 19, -20, -20], [21, -12, 21, 24, -14, 24], [-1, -1, 13, -1], [-1, 10, 13, 10]],
	"online": [[-9, -4, -15, -10, -13, -19, -5, -21, 1, -16, 0, -8, -9, -4], [-25, 21, -22, 7, -9, 1, 4, 7, 7, 21], [11, -6, 7, -12, 12, -18, 18, -15, 18, -8, 11, -6], [14, 0, 23, 6, 25, 18]],
	"build": [[-23, 23, 5, -6], [-5, -20, 20, 5, 27, -5, 6, -26, -5, -20]],
	"moves": [[-24, 24, 20, -22], [24, 24, -20, -22], [-22, 8, -8, 22], [22, 8, 8, 22]],
	"clan": [[-16, -26, -16, 26], [-16, -23, 22, -15, 8, -7, 22, 2, -16, 2]],
	"horn": [[-25, 4, -25, -6], [-25, -5, -4, -8, 12, -15, 24, -25], [-25, 3, -4, 8, 12, 12, 24, 20], [24, -25, 28, -2, 24, 20], [-12, 6, -8, 20, 2, 20, 2, 9]],
	"close": [[-15, -15, 15, 15], [15, -15, -15, 15]],
	"plus": [[-15, 0, 15, 0], [0, -15, 0, 15]],
	"minus": [[-15, 0, 15, 0]],
	"here": [[0, -24, 0, -12], [0, 24, 0, 12], [-24, 0, -12, 0], [24, 0, 12, 0], [-4, 0, 4, 0], [0, -4, 0, 4]],
	"prev": [[9, -17, -9, 0, 9, 17]],
	"next": [[-9, -17, 9, 0, -9, 17]],
	"pouch": [[-7, -11, -19, 5, -18, 18, -8, 24, 8, 24, 18, 18, 19, 5, 7, -11], [-10, -11, 10, -11], [-7, -11, -12, -22, 0, -17, 12, -22, 7, -11]],
}

## The clans' masks: filled shapes, [colour, points] or [colour, points, true] for one that is there on both sides.
const MASKS := {
	"fox": [[INK, [-0.95, -1.05, -0.4, -0.55, 0.4, -0.55, 0.95, -1.05, 0.85, 0.1, 0.3, 0.6, 0.0, 1.0, -0.3, 0.6, -0.85, 0.1]],
		[PAPER, [0.15, 0.12, 0.62, -0.22, 0.5, 0.1], true], [RED, [0.78, -0.75, 0.52, -0.42, 0.76, -0.35], true]],
	"helm": [[INK, [-0.75, -0.75, -0.4, -1.0, 0.4, -1.0, 0.75, -0.75, 0.8, 0.55, 0.0, 1.0, -0.8, 0.55]],
		[PAPER, [-0.62, -0.28, 0.62, -0.28, 0.62, -0.1, -0.62, -0.1]], [BRASS, [-0.07, -0.85, 0.07, -0.85, 0.07, 0.8, -0.07, 0.8]]],
	"reed": [[INK, [-0.55, -0.95, 0.55, -0.95, 0.85, 0.85, -0.85, 0.85]], [BRASS, [-0.6, -0.65, 0.6, -0.65, 0.61, -0.59, -0.61, -0.59]],
		[BRASS, [-0.64, -0.34, 0.64, -0.34, 0.65, -0.28, -0.65, -0.28]], [BRASS, [-0.72, 0.3, 0.72, 0.3, 0.73, 0.36, -0.73, 0.36]],
		[BRASS, [-0.76, 0.6, 0.76, 0.6, 0.77, 0.66, -0.77, 0.66]], [PAPER, [-0.45, -0.14, 0.45, -0.14, 0.45, 0.04, -0.45, 0.04]]],
	"crow": [[INK, [-0.7, -0.8, 0.0, -1.05, 0.7, -0.8, 0.78, 0.0, 0.28, 0.35, 0.0, 1.15, -0.28, 0.35, -0.78, 0.0]],
		[PAPER, [0.2, -0.25, 0.27, -0.38, 0.42, -0.42, 0.53, -0.3, 0.52, -0.14, 0.38, -0.07, 0.25, -0.12], true], [BRASS, [-0.13, 0.25, 0.13, 0.25, 0.0, 0.95]]],
}

static var _kept := {}


## A mesh in the making: filled shapes and lines with colours, each with a soft rim.
class Pen:
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()

	func poly(pts: PackedVector2Array, col: Color, soft := 1.2) -> void:
		var tri := Geometry2D.triangulate_polygon(pts)
		if tri.is_empty():
			return
		var base := v.size()
		var n := pts.size()
		var area := 0.0
		for i in n:
			area += pts[i].cross(pts[(i + 1) % n])
		var turn := 1.0 if area > 0.0 else -1.0
		for p in pts:
			v.append(p)
			c.append(col)
		for t in tri:
			ix.append(base + t)
		if soft <= 0.0:
			return
		var clear := Color(col.r, col.g, col.b, 0.0)
		for i in n:
			var along := (pts[(i + 1) % n] - pts[(i + n - 1) % n]).normalized()
			v.append(pts[i] + Vector2(along.y, -along.x) * turn * soft)
			c.append(clear)
		for i in n:
			var j := (i + 1) % n
			ix.append_array([base + i, base + j, base + n + i, base + j, base + n + j, base + n + i])

	func disc(at: Vector2, r: float, inner: Color, outer: Color, parts := 28) -> void:
		var base := v.size()
		v.append(at)
		c.append(inner)
		for i in parts:
			v.append(at + Vector2.from_angle(TAU * i / parts) * r)
			c.append(outer)
			ix.append_array([base, base + 1 + i, base + 1 + (i + 1) % parts])

	func line(pts: PackedVector2Array, w: float, col: Color) -> void:
		for i in pts.size() - 1:
			var side := (pts[i + 1] - pts[i]).normalized().orthogonal() * w * 0.5
			poly(PackedVector2Array([pts[i] + side, pts[i + 1] + side, pts[i + 1] - side, pts[i] - side]), col, 0.9)
		for p in pts:
			var dot := PackedVector2Array()
			for k in 10:
				dot.append(p + Vector2.from_angle(TAU * k / 10.0) * w * 0.5)
			poly(dot, col, 0.9)

	func done() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


## The kept mesh `key`, or a new pen to make it with.
static func _keep(key: String, make: Callable) -> ArrayMesh:
	if not _kept.has(key):
		var pen := Pen.new()
		make.call(pen)
		_kept[key] = pen.done()
	return _kept[key]


## Let go of the shapes whose key starts with `prefix` (the bag's, when it closes).
static func release(prefix: String) -> void:
	for key: String in _kept.keys():
		if key.begins_with(prefix):
			_kept.erase(key)


## A steady wobble between -1 and 1: the same for the same numbers, so a shape never shivers.
static func _wob(i: int, seed_: int) -> float:
	var x := sin(i * 127.1 + seed_ * 311.7) * 43758.5453
	return (x - floorf(x)) * 2.0 - 1.0


static func _blob(r: float, seed_: int, rough := 0.035) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 40:
		var k := i / 40.0 * TAU
		pts.append(Vector2.from_angle(k) * r * (1.0 + rough * (sin(k * 3.0 + seed_) + 0.6 * sin(k * 7.0 + seed_ * 2.0) + 0.35 * _wob(i, seed_))))
	return pts


static func _sign(pen: Pen, id: String, k: float, w: float, col: Color) -> void:
	for flat: Array in SIGNS.get(id, []):
		var pts := PackedVector2Array()
		for i in flat.size() / 2:
			pts.append(Vector2(flat[i * 2], flat[i * 2 + 1]) * k)
		pen.line(pts, w, col)


## A round stamped seal of radius `r` with its sign (one of SIGNS, or "" for none); `lit` puts a jade ring round it.
static func seal(hud: CanvasItem, at: Vector2, r: float, sign_: String, lit := false, tint := NAVY, alpha := 1.0) -> void:
	var m := _keep("seal %s %d %s %s" % [sign_, int(r), lit, tint.to_html()], func(pen: Pen) -> void:
		var s := hash(sign_) % 97
		if lit:
			pen.disc(Vector2.ZERO, r * 1.5, Color(JADE.r, JADE.g, JADE.b, 0.75), Color(JADE.r, JADE.g, JADE.b, 0.0))
		pen.poly(_blob(r, s), INK)
		pen.poly(_blob(r * 0.9, s + 1), tint)
		_sign(pen, sign_, r / 48.0, maxf(2.2, r * 0.085), PAPER))
	hud.draw_mesh(m, null, Transform2D(0.0, at), Color(1, 1, 1, alpha))


## A sign alone, in ink of a colour (a thing with no picture of its own).
static func mark(hud: CanvasItem, at: Vector2, k: float, sign_: String, col: Color) -> void:
	var m := _keep("bag mark %s %.2f %s" % [sign_, k, col.to_html()], func(pen: Pen) -> void:
		_sign(pen, sign_, k, 4.0, INK)
		_sign(pen, sign_, k, 2.4, col))
	hud.draw_mesh(m, null, Transform2D(0.0, at))


## One pull of a loaded brush across `r`: solid where it lands, breaking into bristles where it leaves.
static func stroke(hud: CanvasItem, r: Rect2, col: Color, seed_ := 1, alpha := 1.0, group := "") -> void:
	var m := _keep("%sstroke %dx%d %s %d" % [group, int(r.size.x), int(r.size.y), col.to_html(), seed_], func(pen: Pen) -> void:
		# One outline: along the top, down the right end's bristles, back along the foot, up the left end's.
		var n := maxi(4, int(r.size.y / 7.0))
		var step := r.size.y / n
		var from := PackedVector2Array()
		var to := PackedVector2Array()
		for i in n:
			# A bristle starts and ends where it likes; the middle ones reach furthest.
			var mid := 1.0 - absf((i + 0.5) / n - 0.5) * 2.0
			var x0 := (1.0 - mid) * r.size.y * 0.3 + absf(_wob(i, seed_)) * 7.0
			var x1 := r.size.x - (1.0 - mid) * r.size.y * 0.35 - absf(_wob(i, seed_ + 9)) * minf(r.size.x * 0.1, 34.0)
			var y := step * i
			from.append_array([Vector2(x0, y + step * 0.12), Vector2(x0 + 2.0, y + step * 0.8), Vector2(x0 + 9.0, y + step * 0.96)])
			to.append_array([Vector2(x1 - 12.0, y + step * 0.1), Vector2(x1, y + step * 0.34), Vector2(x1 - 3.0, y + step * 0.72),
				Vector2(x1 - 16.0 - 30.0 * absf(_wob(i, seed_ + 5)), y + step * 0.94)])
		var pts := PackedVector2Array()
		for j in 8:
			var t := j / 8.0
			pts.append(Vector2(lerpf(from[0].x + 6.0, to[0].x - 8.0, t), step * 0.08 - sin(t * PI) * r.size.y * 0.06))
		pts.append_array(to)
		for j in range(1, 8):
			var t := j / 8.0
			pts.append(Vector2(lerpf(to[-1].x - 4.0, from[-1].x + 4.0, t), r.size.y - sin(t * PI) * r.size.y * 0.04))
		from.reverse()
		pts.append_array(from)
		pen.poly(pts, col))
	hud.draw_mesh(m, null, Transform2D(0.0, r.position), Color(1, 1, 1, alpha))


## Cloth hung from a rod along the top of `r`: its edges bow in, and it is sewn all over with small crossed stitches.
static func cloth(hud: CanvasItem, r: Rect2, plain := false) -> void:
	var m := _keep("bag cloth %dx%d %s" % [int(r.size.x), int(r.size.y), plain], func(pen: Pen) -> void:
		pen.poly(_hang(r.size, 0.0), INK, 2.0)
		pen.poly(_hang(r.size, 3.0), CLOTH_DARK)
		pen.poly(_hang(r.size, 13.0), CLOTH)
		var thread := Color(1.0, 0.85, 0.63, 0.13)
		var gap := 52.0 if plain else 34.0
		var row := 0
		var y := 34.0
		while y < r.size.y - 26.0:
			var x := 34.0 + (gap * 0.5 if row % 2 == 1 else 0.0)
			while x < r.size.x - 26.0:
				for d: Vector2 in [Vector2(4, 0), Vector2(0, 4)]:
					var o := d.orthogonal() * 0.22
					var b := pen.v.size()
					for q: Vector2 in [-d + o, d + o, d - o, -d - o]:
						pen.v.append(Vector2(x, y) + q)
						pen.c.append(thread)
					pen.ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
				x += gap
			y += gap * 0.5
			row += 1
		# Two soft folds, where the cloth hangs loose of the rod.
		for f: float in [0.3, 0.71]:
			var b := pen.v.size()
			for k: Array in [[-0.05, 0.0], [0.0, 0.2], [0.035, 0.0]]:
				for e: float in [16.0, r.size.y - 18.0]:
					pen.v.append(Vector2(r.size.x * (f + float(k[0]) + e / r.size.y * 0.02), e))
					pen.c.append(Color(0.05, 0.0, 0.03, k[1]))
			pen.ix.append_array([b, b + 2, b + 3, b, b + 3, b + 1, b + 2, b + 4, b + 5, b + 2, b + 5, b + 3])
		_rod(pen, r.size.x))
	hud.draw_mesh(m, null, Transform2D(0.0, r.position))


## A rod with a cap at each end.
static func _rod(pen: Pen, width: float) -> void:
	pen.line(PackedVector2Array([Vector2(-16, 2), Vector2(width + 16, 2)]), 15.0, INK)
	pen.line(PackedVector2Array([Vector2(-15, 1), Vector2(width + 15, 1)]), 10.0, Color("#6B4A2E"))
	pen.line(PackedVector2Array([Vector2(-14, -1), Vector2(width + 14, -1)]), 2.0, Color("#A67B4C"))
	for x: float in [-18.0, width + 18.0]:
		pen.poly(_circle(Vector2(x, 2), 13.0), INK)
		pen.poly(_circle(Vector2(x, 2), 9.5), BRASS)


static func _circle(at: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(at + Vector2.from_angle(TAU * i / 24.0) * r)
	return pts


static func _hang(s: Vector2, inset: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var a := [Vector2(inset, 0), Vector2(s.x - inset, 0), Vector2(s.x - inset, s.y - inset), Vector2(inset, s.y - inset)]
	var bow := [Vector2.ZERO, Vector2(-9, 0), Vector2(0, -8), Vector2(9, 0)]
	for i in 4:
		var from: Vector2 = a[i]
		var to: Vector2 = a[(i + 1) % 4]
		for j in 14:
			var t := j / 14.0
			pts.append(from.lerp(to, t) + (bow[i] as Vector2) * pow(sin(t * PI), 0.6))
	return pts


## A strip of cloth hanging from the rod, cut to a swallowtail: a tab. The chosen one hangs lower, in vermilion.
static func strip(hud: CanvasItem, r: Rect2, chosen: bool) -> void:
	var m := _keep("bag strip %dx%d %s" % [int(r.size.x), int(r.size.y), chosen], func(pen: Pen) -> void:
		for k: Array in [[0.0, INK], [2.5, RED if chosen else NAVY]]:
			var i: float = k[0]
			pen.poly(PackedVector2Array([Vector2(i, 0), Vector2(r.size.x - i, 0), Vector2(r.size.x - i - 1, r.size.y - i * 1.6),
				Vector2(r.size.x * 0.5, r.size.y - 10.0 - i), Vector2(i + 1, r.size.y - i * 1.6)]), k[1])
		for x: float in [9.0, r.size.x - 9.0]:
			pen.line(PackedVector2Array([Vector2(x, -9), Vector2(x, 7)]), 5.0, INK)
			pen.line(PackedVector2Array([Vector2(x, -9), Vector2(x, 7)]), 2.6, PAPER))
	hud.draw_mesh(m, null, Transform2D(0.0, r.position))


## One dry pull of a thin brush: the line under a row on paper.
static func rule(hud: CanvasItem, from: Vector2, width: float, alpha := 0.3) -> void:
	var m := _keep("bag rule %d" % int(width), func(pen: Pen) -> void:
		pen.poly(PackedVector2Array([Vector2(0, -0.6), Vector2(width * 0.2, -1.6), Vector2(width * 0.7, -1.1), Vector2(width, 0),
			Vector2(width * 0.7, 0.9), Vector2(width * 0.2, 1.5)]), INK))
	hud.draw_mesh(m, null, Transform2D(0.0, from), Color(1, 1, 1, alpha))


## A ring closed as far as `part` (0 to 1): how near the next level is.
static func progress(hud: CanvasItem, at: Vector2, r: float, part: float) -> void:
	var step := clampi(int(part * 32.0), 0, 32)
	var m := _keep("bag progress %d %d" % [int(r), step], func(pen: Pen) -> void:
		for k: Array in [[1.0, Color(INK, 0.16), 5.0], [step / 32.0, RED if step < 32 else BRASS, 6.0]]:
			if float(k[0]) <= 0.0:
				continue
			var out := PackedVector2Array()
			var inn := PackedVector2Array()
			for i in 41:
				var d := Vector2.from_angle(-PI * 0.5 + i / 40.0 * TAU * minf(float(k[0]), 0.995))
				out.append(d * (r + float(k[2]) * 0.5))
				inn.append(d * (r - float(k[2]) * 0.5))
			inn.reverse()
			out.append_array(inn)
			pen.poly(out, k[1]))
	hud.draw_mesh(m, null, Transform2D(0.0, at))


## A rod across the top of a hung sheet of paper.
static func rod(hud: CanvasItem, at: Vector2, width: float) -> void:
	hud.draw_mesh(_keep("bag rod %d" % int(width), func(pen: Pen) -> void: _rod(pen, width)), null, Transform2D(0.0, at))


## A torn slip of paper: something is being told.
static func slip(hud: CanvasItem, r: Rect2, seed_ := 3) -> void:
	var m := _keep("bag slip %dx%d" % [int(r.size.x), int(r.size.y)], func(pen: Pen) -> void:
		for k: Array in [[Vector2(3, 5), Color(0, 0, 0, 0.35)], [Vector2.ZERO, PAPER]]:
			var pts := PackedVector2Array()
			var nx := int(r.size.x / 16.0)
			var ny := int(r.size.y / 13.0)
			for i in nx:
				pts.append(Vector2(r.size.x * i / nx, 1.6 * _wob(i, seed_)))
			for i in ny:
				pts.append(Vector2(r.size.x + 2.6 * _wob(i, seed_ + 1), r.size.y * i / ny))
			for i in nx:
				pts.append(Vector2(r.size.x * (1.0 - float(i) / nx), r.size.y + 1.6 * _wob(i, seed_ + 2)))
			for i in ny:
				pts.append(Vector2(2.6 * _wob(i, seed_ + 3), r.size.y * (1.0 - float(i) / ny)))
			var off := PackedVector2Array()
			for p in pts:
				off.append(p + (k[0] as Vector2))
			pen.poly(off, k[1]))
	hud.draw_mesh(m, null, Transform2D(0.0, r.position))


## A clan's banner hung from a short rod: a cloth in its cord's colour with a forked foot, and its mask on a paper round.
static func banner(hud: CanvasItem, r: Rect2, col: Color, which: String) -> void:
	var s := r.size
	hud.draw_mesh(_keep("bag banner %dx%d %s" % [int(s.x), int(s.y), col.to_html()], func(pen: Pen) -> void:
		for k: Array in [[0.0, INK], [3.5, col.darkened(0.35)], [10.0, col]]:
			var i: float = k[0]
			pen.poly(PackedVector2Array([Vector2(i, 0), Vector2(s.x - i, 0), Vector2(s.x - i - 5, s.y * 0.5), Vector2(s.x - i, s.y - i * 1.8),
				Vector2(s.x * 0.5, s.y * 0.84 - i), Vector2(i, s.y - i * 1.8), Vector2(i + 5, s.y * 0.5)]), k[1])
		var at := Transform2D(0.0, Vector2(s.x * 0.5, s.y * 0.4))
		pen.poly(at * _blob(s.x * 0.37, 5), INK)
		pen.poly(at * _blob(s.x * 0.345, 6), PAPER)
		_rod(pen, s.x)), null, Transform2D(0.0, r.position))
	mask(hud, r.position + Vector2(s.x * 0.5, s.y * 0.4), s.x * 0.24, which)


## A clan's mask in ink (clan.gd MASKS). `r`: about half its height.
static func mask(hud: CanvasItem, at: Vector2, r: float, which: String) -> void:
	hud.draw_mesh(_keep("bag mask %s %d" % [which, int(r)], func(pen: Pen) -> void:
		for part: Array in MASKS.get(which, MASKS.crow):
			for side: float in ([1.0] if part.size() == 2 else [-1.0, 1.0]):
				var pts := PackedVector2Array()
				for i in part[1].size() / 2:
					pts.append(Vector2(part[1][i * 2] * side, part[1][i * 2 + 1]) * r)
				pen.poly(pts, part[0], 0.9)), null, Transform2D(0.0, at))


## The jade light under what is pointed at.
static func glow(hud: CanvasItem, at: Vector2, r: float) -> void:
	hud.draw_mesh(_keep("bag glow %d" % int(r), func(pen: Pen) -> void:
		pen.disc(Vector2.ZERO, r, Color(JADE.r, JADE.g, JADE.b, 0.7), Color(JADE.r, JADE.g, JADE.b, 0.0))), null, Transform2D(0.0, at))


## A ring drawn in one turn of the brush, closed: worn, held, safe.
static func ring(hud: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	hud.draw_mesh(_keep("bag ring %d %s" % [int(r), col.to_html()], func(pen: Pen) -> void:
		for k: Array in [[2.2, INK], [0.0, col]]:
			var out := PackedVector2Array()
			var inn := PackedVector2Array()
			for i in 45:
				var t := i / 44.0
				var w := lerpf(5.0, 1.6, t) * 0.5 + float(k[0]) * 0.5
				var d := Vector2.from_angle(-2.2 + t * TAU * 0.985)
				out.append(d * (r + w))
				inn.append(d * (r - w))
			inn.reverse()
			out.append_array(inn)
			pen.poly(out, k[1])), null, Transform2D(0.0, at))


## Words in ink on paper: no outline. Returns how wide they came out. On the phone tier they are drawn from a size the HUD
## holds already: a size of its own costs 0.7 MB.
static func words(hud: CanvasItem, title: Font, text: String, at: Vector2, px: int, col := INK, max_w := -1.0, centred := false) -> float:
	var f := LookUi.font(title, px)
	var held := LookUi.atlas_size(px) if Look.lean() else px
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, held).x * px / held
	var k := max_w / w if max_w > 0.0 and w > max_w else 1.0
	hud.draw_set_transform(at - Vector2(w * k * 0.5 if centred else 0.0, 0), 0.0, Vector2.ONE * (k * px / held))
	hud.draw_string(f, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, held, col)
	hud.draw_set_transform(Vector2.ZERO)
	return w * k


## How many, as a bank writes it: 1240, 99,999 then 125K and 3M.
static func count(n: int) -> String:
	if n >= 10000000:
		return "%dM" % (n / 1000000)
	if n >= 100000:
		return "%dK" % (n / 1000)
	return str(n)


## A thing's number at its corner, in the yellow of a bank's counts (white once it is written in thousands).
static func tally(hud: CanvasItem, title: Font, n: int, at: Vector2) -> void:
	var f := LookUi.body(title)
	hud.draw_string_outline(f, at, count(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, INK)
	hud.draw_string(f, at, count(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE if n >= 100000 else COUNT)

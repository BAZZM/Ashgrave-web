extends RefCounted

## The marked places of the land in the theme's clean shapes (docs/ART_BIBLE_CEL.md section 10): shrines, the altar, the
## bell, the throne, the standing stones, the watchtower, the work stations and fires, and the pieces a spa village is
## put together from. Loaded with `load()` only on Full in the cel look (overworld_kit.gd `spots`), never preloaded: the
## phone tier keeps the plain shapes in overworld_places.gd.
##
## A piece is made like a street prop (overworld_dress.gd `prop`: triangles, normals, colours, ink directions), so any
## number of them make one mesh with one ink line. Everything here is round, bevelled or curved: no kites, no loose points.
## `add(parent, [[key, Transform3D], ...])` draws a list; SOLID gives each building's boxes for whoever makes it solid.

const Mats := preload("res://scripts/mats.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Dress := preload("res://scripts/overworld_dress.gd")

const STONE := Color("#8593AE")
const STONE_LIT := Color("#B4C0D6")
const STONE_DARK := Color("#5A6684")
const WOOD := Color("#33395A")
const OAK := Color("#6B5648")
const OAK_LIT := Color("#967762")
const DARK := Color("#181C33")
const PAPER := Color("#E3DAC2")
const RED := Color("#D23A2A")
const EMBER := Color("#FFB347")
const BRASS := Color("#D99E55")
const JADE := Color("#3FE0B0")
const ROPE := Color("#C9B27C")
const TILE := Color("#2C3557")
const TILE_LIT := Color("#4A5680")
const BRONZE := Color("#4F7A6C")
const MOSS := Color("#5C8A5E")
const WATER := Color("#4E8FA6")

## The land's own structures and the streets' props that this file draws for overworld_dress.gd `prop`.
const LAND := ["arch", "spire", "standard", "waymark", "hoist", "mire", "wall", "barrel", "crate", "lamp", "toro", "charm", "well"]
const OLD_RED := Color("#9C3A32")

static var _flame: Mesh


# ---------------------------------------------------------------- shapes

static func _tri(o: Array, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color, mid: Vector3) -> void:
	# Faces wind clockwise seen from outside, as Dress._pbox does.
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		var t := b
		b = c
		c = t
		t = nb
		nb = nc
		nc = t
	for e in [[a, na], [b, nb], [c, nc]]:
		o[0].append(e[0])
		o[1].append(e[1])
		o[2].append(col)
		o[3].append((e[0] - mid).normalized())


static func _quad(o: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, mid: Vector3) -> void:
	_tri(o, a, b, c, n, n, n, col, mid)
	_tri(o, a, c, d, n, n, n, col, mid)


## A box with its edges and corners taken off by `r`. `top` colours the upper face.
static func _block(o: Array, at: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO, top := Color(0, 0, 0, 0), r := 0.07) -> void:
	var b := Basis.from_euler(rot * (PI / 180.0))
	var h := size * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.6)
	var lid := top if top.a > 0.0 else col
	for axis in 3:
		var i := (axis + 1) % 3
		var j := (axis + 2) % 3
		for s in [-1.0, 1.0]:
			var face: Array = []
			for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[axis] = s * h[axis]
				p[i] = c[0] * (h[i] - r)
				p[j] = c[1] * (h[j] - r)
				face.append(at + b * p)
			var n := Vector3.ZERO
			n[axis] = s
			_quad(o, face[0], face[1], face[2], face[3], b * n, lid if axis == 1 and s > 0.0 else col, at)
			for t in [-1.0, 1.0]:
				# The bevel between this face and the next axis's.
				var strip: Array = []
				for e in [[-1.0, true], [1.0, true], [1.0, false], [-1.0, false]]:
					var q := Vector3.ZERO
					q[axis] = s * (h[axis] if e[1] else h[axis] - r)
					q[i] = t * (h[i] - r if e[1] else h[i])
					q[j] = e[0] * (h[j] - r)
					strip.append(at + b * q)
				var m := Vector3.ZERO
				m[axis] = s
				m[i] = t
				_quad(o, strip[0], strip[1], strip[2], strip[3], b * m.normalized(), lid if (axis == 1 and s > 0.0) or (i == 1 and t > 0.0) else col, at)
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				var k := Vector3(x, y, z)
				var pts: Array = []
				for a in 3:
					var p := k * (h - Vector3.ONE * r)
					p[a] = k[a] * h[a]
					pts.append(at + b * p)
				var n := b * k.normalized()
				_tri(o, pts[0], pts[1], pts[2], n, n, n, lid if y > 0.0 else col, at)


## A round solid from rings [radius x, radius z, height, lean x, lean z], smooth all over; `wob` makes it a natural stone.
static func _rings(o: Array, at: Vector3, rows: Array, segs: int, cols: Array, rot := Vector3.ZERO, wob := 0.0, seed := 0.0) -> void:
	var b := Basis.from_euler(rot * (PI / 180.0))
	var pts: Array = []
	for r in rows:
		var line: Array = []
		for j in segs:
			var a := TAU * j / segs
			var k := 1.0 + wob * (sin(a * 2.0 + seed) * 0.6 + sin(a * 3.0 + seed * 2.3 + float(r[2])) * 0.4)
			line.append(Vector3((r[3] if r.size() > 3 else 0.0) + cos(a) * r[0] * k, r[2], (r[4] if r.size() > 4 else 0.0) + sin(a) * r[1] * k))
		pts.append(line)
	var mid := Vector3(0, (float(rows[0][2]) + float(rows[-1][2])) * 0.5, 0)
	for i in rows.size() - 1:
		for j in segs:
			var k := (j + 1) % segs
			var q := [pts[i][j], pts[i][k], pts[i + 1][k], pts[i + 1][j]]
			var ns: Array = []
			for e in [[i, j], [i, k], [i + 1, k], [i + 1, j]]:
				var up: Vector3 = pts[mini(e[0] + 1, rows.size() - 1)][e[1]] - pts[maxi(e[0] - 1, 0)][e[1]]
				var round: Vector3 = pts[e[0]][(e[1] + 1) % segs] - pts[e[0]][(e[1] - 1 + segs) % segs]
				var n := round.cross(up)
				if n.length() < 1e-5:
					n = Vector3.UP if e[0] > 0 else Vector3.DOWN
				n = n.normalized()
				var out: Vector3 = pts[e[0]][e[1]] - mid
				ns.append(b * (n if n.dot(out) >= 0.0 else -n))
			var col: Color = cols[mini(i, cols.size() - 1)]
			var w: Array = []
			for p in q:
				w.append(at + b * p)
			var c := at + b * mid
			if q[0].distance_to(q[1]) > 1e-4:
				_tri(o, w[0], w[1], w[2], ns[0], ns[1], ns[2], col, c)
			if q[2].distance_to(q[3]) > 1e-4:
				_tri(o, w[0], w[2], w[3], ns[0], ns[2], ns[3], col, c)


## A smooth boulder standing on `at`.
static func _boulder(o: Array, at: Vector3, r: Vector3, col: Color, seed: float, cap := Color(0, 0, 0, 0)) -> void:
	_rings(o, at, [[r.x * 0.86, r.z * 0.86, -0.15], [r.x, r.z, r.y * 0.3], [r.x * 0.93, r.z * 0.93, r.y * 0.62], [r.x * 0.66, r.z * 0.66, r.y * 0.88], [0.0, 0.0, r.y]],
			9, [col, col, col, cap if cap.a > 0.0 else col.lerp(Color.WHITE, 0.16)], Vector3.ZERO, 0.1, seed)


## A tall standing stone with a round head.
static func _menhir(o: Array, at: Vector3, h: float, w: float, d: float, rot: Vector3, seed: float, col := STONE) -> void:
	_rings(o, at, [[w * 0.96, d, -0.3], [w, d * 1.04, h * 0.25], [w * 0.92, d * 0.95, h * 0.6], [w * 0.74, d * 0.8, h * 0.85], [w * 0.42, d * 0.5, h * 0.97], [0.0, 0.0, h]],
			10, [col.darkened(0.12), col, col, col.lerp(Color.WHITE, 0.14), col.lerp(Color.WHITE, 0.22)], rot, 0.07, seed)


## A flat disc facing +z: a seal, a crest, a carved ring (`hole` > 0).
static func _disc(o: Array, at: Vector3, r: float, thick: float, col: Color, rot := Vector3.ZERO, hole := 0.0) -> void:
	var b := Basis.from_euler(rot * (PI / 180.0))
	var segs := 16
	for j in segs:
		var a := TAU * j / segs
		var c := TAU * (j + 1) / segs
		var d0 := Vector3(cos(a), sin(a), 0)
		var d1 := Vector3(cos(c), sin(c), 0)
		var up := Vector3(0, 0, thick)
		_quad(o, at + b * (d0 * r + up), at + b * (d1 * r + up), at + b * (d1 * hole + up), at + b * (d0 * hole + up), b * Vector3.BACK, col, at - b * up)
		_quad(o, at + b * (d0 * r), at + b * (d1 * r), at + b * (d1 * r + up), at + b * (d0 * r + up), b * (d0 + d1).normalized(), col, at)


## A roof of four curved sides on eaves of w by d, its corners turned up. `ridge` is how long the top line is (along x).
static func _roof(o: Array, at: Vector3, w: float, d: float, h: float, ridge := 0.0, col := TILE, trim := TILE_LIT, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var bands := 5
	var steps := 6
	var mid := at + Vector3(0, h * 0.35, 0)
	var spot := func(side: int, t: float, u: float) -> Vector3:
		# t: eaves 0 to ridge 1; u: along the side -1 to 1. The slope is steep at the top and flattens to the eaves.
		var hx := lerpf(w * 0.5, ridge * 0.5, t)
		var hz := lerpf(d * 0.5, 0.0, t)
		var y := h * (0.34 * t + 0.66 * t * t) + 0.16 * h * pow(absf(u), 3.0) * (1.0 - t) * (1.0 - t)
		var p := Vector3(u * hx, y, hz) if side % 2 == 0 else Vector3(hx, y, -u * hz)
		return Vector3(p.x, p.y, p.z) if side < 2 else Vector3(-p.x, p.y, -p.z)
	for side in 4:
		for i in bands:
			for j in steps:
				var q: Array = []
				for e in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
					q.append(at + b * spot.call(side, float(e[0]) / bands, float(e[1]) / steps * 2.0 - 1.0))
				var n: Vector3 = (q[1] - q[0]).cross(q[3] - q[0])
				if n.length() < 1e-6:
					n = (q[2] - q[1]).cross(q[3] - q[1])
				n = n.normalized()
				n = n if n.y > 0.0 else -n
				_quad(o, q[0], q[1], q[2], q[3], n, col if i % 2 else col.lerp(trim, 0.35), mid)
		for j in steps:
			# The eaves: a thick edge and the dark underside.
			var u0 := float(j) / steps * 2.0 - 1.0
			var u1 := float(j + 1) / steps * 2.0 - 1.0
			var a0: Vector3 = at + b * spot.call(side, 0.0, u0)
			var a1: Vector3 = at + b * spot.call(side, 0.0, u1)
			var drop := Vector3(0, -0.13, 0)
			var out: Vector3 = b * [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
			_quad(o, a0, a1, a1 + drop, a0 + drop, out, trim, mid)
			_tri(o, a0 + drop, a1 + drop, at + drop + Vector3(0, 0.02, 0), Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, DARK, mid)
	if ridge > 0.0:
		_block(o, at + Vector3(0, h + 0.05, 0), Vector3(ridge + 0.3, 0.24, 0.26), trim, Vector3(0, yaw, 0), Color(0, 0, 0, 0), 0.08)
		for s in [-1.0, 1.0]:
			_rings(o, at + b * Vector3(s * (ridge * 0.5 + 0.12), h, 0), [[0.13, 0.13, 0.0], [0.15, 0.15, 0.2], [0.07, 0.07, 0.36], [0.0, 0.0, 0.44]], 8, [trim])
	else:
		_rings(o, at + Vector3(0, h - 0.06, 0), [[0.16, 0.16, 0.0], [0.2, 0.2, 0.14], [0.1, 0.1, 0.26], [0.14, 0.14, 0.38], [0.0, 0.0, 0.62]], 8, [trim, trim, BRASS, BRASS])


## A bent round bar through `pts`: ropes, branches, bows, handles.
static func _bar(o: Array, pts: Array, r0: float, r1: float, col: Color, segs := 6) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var y := (c - a).normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.UP).normalized()
		var z := x.cross(y)
		var ra := lerpf(r0, r1, float(i) / (pts.size() - 1))
		var rc := lerpf(r0, r1, float(i + 1) / (pts.size() - 1))
		for j in segs:
			var d0 := x * cos(TAU * j / segs) + z * sin(TAU * j / segs)
			var d1 := x * cos(TAU * (j + 1) / segs) + z * sin(TAU * (j + 1) / segs)
			for t in [[a + d0 * ra, a + d1 * ra, c + d1 * rc, d0, d1, d1], [a + d0 * ra, c + d1 * rc, c + d0 * rc, d0, d1, d0]]:
				_tri(o, t[0], t[1], t[2], t[3], t[4], t[5], col, (a + c) * 0.5)
		if i == 0:
			_rings(o, a, [[ra, ra, -ra * 0.4], [ra, ra, ra * 0.4], [0.0, 0.0, ra * 0.7]], segs, [col])
		if i == pts.size() - 2:
			_rings(o, c, [[rc, rc, -rc * 0.4], [rc, rc, rc * 0.4], [0.0, 0.0, rc * 0.7]], segs, [col])


## A straw rope hung between two points with paper strips on it.
static func _rope(o: Array, a: Vector3, c: Vector3, sag: float, strips: int, r := 0.06) -> void:
	var pts: Array = []
	for i in 7:
		var t := i / 6.0
		pts.append(a.lerp(c, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
	_bar(o, pts, r, r, ROPE)
	var turn := rad_to_deg(atan2(-(c - a).z, (c - a).x))
	for i in strips:
		var t := (i + 1.0) / (strips + 1.0)
		var p := a.lerp(c, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0)
		for k in 2:
			Dress._pbox(o, p + Vector3(0, -0.2 - 0.2 * k, 0) + Basis(Vector3.UP, deg_to_rad(turn)) * Vector3(0.05 * (1 - 2 * k), 0, 0.02 + r), Vector3(0.15, 0.22, 0.02), PAPER, Vector3(0, turn, 0))


## A rope tied round a stone of half widths rx, rz.
static func _belt(o: Array, at: Vector3, rx: float, rz: float, strips: int, turn := 0.0) -> void:
	var pts: Array = []
	for i in 13:
		var a := TAU * i / 12.0
		pts.append(at + Vector3(cos(a) * rx, 0.05 * sin(a + turn), sin(a) * rz))
	_bar(o, pts, 0.07, 0.07, ROPE)
	for i in strips:
		var a := TAU * (i + 0.5) / strips + turn
		Dress._pbox(o, at + Vector3(cos(a) * (rx + 0.08), -0.24, sin(a) * (rz + 0.08)), Vector3(0.16, 0.36, 0.02), PAPER, Vector3(0, 90.0 - rad_to_deg(a), 0))


## A paper lantern with its light colour, hung under `at`.
static func _lantern(o: Array, at: Vector3, r := 0.2, shade := EMBER) -> void:
	_bar(o, [at, at - Vector3(0, 0.2, 0)], 0.015, 0.015, DARK, 4)
	_rings(o, at - Vector3(0, 0.2 + r * 2.3, 0), [[r * 0.5, r * 0.5, 0.0], [r * 0.95, r * 0.95, r * 0.5], [r, r, r * 1.15], [r * 0.95, r * 0.95, r * 1.8], [r * 0.5, r * 0.5, r * 2.3]], 10,
			[shade, shade.lerp(Color.WHITE, 0.2), shade.lerp(Color.WHITE, 0.2), shade])
	for y in [0.2, 0.2 + r * 2.3]:
		_rings(o, at - Vector3(0, y + 0.03, 0), [[0.0, 0.0, 0.0], [r * 0.56, r * 0.56, 0.0], [r * 0.56, r * 0.56, 0.06], [0.0, 0.0, 0.06]], 8, [DARK])


## Cups and rings pecked into a stone face, filled with spirit light: facing +z before `rot`.
static func _carving(o: Array, at: Vector3, s: float, rot := Vector3.ZERO, col := JADE) -> void:
	var b := Basis.from_euler(rot * (PI / 180.0))
	_disc(o, at, 0.09 * s, 0.035, col, rot)
	_disc(o, at, 0.24 * s, 0.03, col, rot, 0.175 * s)
	_disc(o, at, 0.4 * s, 0.025, col, rot, 0.34 * s)
	for c in [Vector3(0.56, 0.2, 0), Vector3(-0.52, -0.28, 0), Vector3(0.46, -0.4, 0)]:
		_disc(o, at + b * (c * s), 0.07 * s, 0.03, col, rot)


# ---------------------------------------------------------------- pieces

static func piece(key: String) -> Array:
	if drawn().has(key):
		return _baked_piece(key)
	if key == "well":
		return _baked_piece("town_well")
	var o := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector3Array()]
	match key:
		"glass0", "glass1", "glass2":  # melted ground: dark at the foot, the ember still in the lip
			var n := key.unicode_at(5) - 48
			for t in [[0.0, 0.0, 4.6 + n, 0.62, 1.5], [0.75, 0.5, 2.4 + 0.7 * n, 0.44, 1.0], [-0.3, -0.85, 1.7 + 0.4 * n, 0.4, 0.7]]:
				var h: float = t[2]
				var rows: Array = []
				for j in 9:
					var f := j / 8.0
					var r: float = t[3] * (1.0 - 0.8 * f * f) if j < 8 else 0.0
					rows.append([r * 0.62, r * 1.25, h * (f - 0.18 * f * f * f) - 0.3, t[4] * f * f + 0.12 * sin(f * 7.0 + n), 0.16 * sin(f * 5.0 + n * 2.0)])
				_rings(o, Vector3(t[0], 0, t[1]), rows, 10, [Color("#1E2440"), Color("#2C3557"), Color("#3D3F66"), Color("#5D4766"), Color("#8E4F55"), Color("#C76A3E"), EMBER, EMBER])
			_rings(o, Vector3.ZERO, [[1.7, 1.5, -0.1], [1.45, 1.25, 0.1], [0.7, 0.6, 0.2], [0.0, 0.0, 0.22]], 12, [Color("#1E2440"), Color("#2C3557")], Vector3.ZERO, 0.12, n)
		"shrine":
			# A wayside shrine on two round-edged steps: posts, a curved roof, a rope of paper charms, the jade within.
			_block(o, Vector3(0, 0.12, 0), Vector3(2.9, 0.5, 2.5), STONE, Vector3.ZERO, STONE_LIT, 0.12)
			_block(o, Vector3(0, 0.48, -0.1), Vector3(2.2, 0.34, 1.8), STONE, Vector3.ZERO, STONE_LIT, 0.1)
			for x in [-0.75, 0.75]:
				for z in [-0.7, 0.5]:
					_bar(o, [Vector3(x, 0.6, z), Vector3(x, 2.2, z)], 0.1, 0.09, OAK, 8)
			_block(o, Vector3(0, 1.25, -0.72), Vector3(1.5, 1.3, 0.1), WOOD)
			_block(o, Vector3(0, 0.82, -0.2), Vector3(0.9, 0.36, 0.6), OAK, Vector3.ZERO, OAK_LIT)
			_block(o, Vector3(0, 2.18, -0.1), Vector3(1.9, 0.16, 1.6), OAK)
			_roof(o, Vector3(0, 2.32, -0.1), 3.0, 2.6, 1.1, 0.9)
			_rope(o, Vector3(-0.8, 2.05, 0.62), Vector3(0.8, 2.05, 0.62), 0.16, 3)
			_rings(o, Vector3(0, 1.0, -0.2), [[0.0, 0.0, 0.0], [0.17, 0.17, 0.06], [0.24, 0.24, 0.24], [0.17, 0.17, 0.42], [0.0, 0.0, 0.48]], 12, [JADE, JADE, Color("#B8FFE6"), Color("#B8FFE6")])
			for x in [-1.75, 1.75]:
				_toro(o, Vector3(x, 0, 1.0))
		"altar":
			# The broken altar: a round dais, a fire bowl, and a gate behind it with one leg snapped.
			_rings(o, Vector3.ZERO, [[2.1, 2.1, -0.3], [2.1, 2.1, 0.16], [2.0, 2.0, 0.24], [0.0, 0.0, 0.24]], 18, [STONE, STONE_LIT, STONE_LIT])
			_rings(o, Vector3(0, 0.2, 0), [[1.4, 1.4, 0.0], [1.4, 1.4, 0.2], [1.3, 1.3, 0.28], [0.0, 0.0, 0.28]], 16, [STONE, STONE_LIT, STONE_LIT])
			_rings(o, Vector3(0, 0.45, 0), [[0.5, 0.5, 0.0], [0.34, 0.34, 0.2], [0.3, 0.3, 0.62], [0.56, 0.56, 0.86], [0.78, 0.78, 1.1], [0.7, 0.7, 1.14], [0.0, 0.0, 1.0]], 12, [STONE, STONE, STONE, STONE_LIT, STONE_LIT, EMBER])
			_bar(o, [Vector3(-1.9, -0.2, -1.5), Vector3(-1.75, 4.1, -1.5)], 0.24, 0.2, RED, 10)
			_bar(o, [Vector3(1.9, -0.2, -1.5), Vector3(1.82, 1.7, -1.5)], 0.24, 0.22, RED, 10)
			_bar(o, [Vector3(-2.6, 3.3, -1.5), Vector3(0.6, 3.2, -1.5)], 0.13, 0.12, RED, 8)
			_bar(o, [Vector3(-2.9, 4.42, -1.5), Vector3(-1.4, 4.2, -1.5), Vector3(0.5, 4.16, -1.5)], 0.22, 0.17, DARK, 8)
			_bar(o, [Vector3(1.2, 0.2, -2.3), Vector3(3.3, 0.35, -0.6)], 0.2, 0.17, DARK, 8)
			_rope(o, Vector3(-1.8, 3.1, -1.4), Vector3(0.5, 3.05, -1.4), 0.35, 3)
			_boulder(o, Vector3(2.5, 0, -2.2), Vector3(0.6, 0.5, 0.5), STONE, 1.0)
			_boulder(o, Vector3(-2.7, 0, -0.6), Vector3(0.45, 0.38, 0.5), STONE, 2.0)
		"bell":
			# The Drowned Bell: a temple bell as tall as a house, sunk to the shoulder in the fen under its broken frame.
			var tilt := Vector3(14, 30, -13)
			var b := Basis.from_euler(tilt * (PI / 180.0))
			var foot := Vector3(0, -0.9, 0)
			_rings(o, foot, [[1.98, 1.98, 0.0], [2.05, 2.05, 0.14], [1.9, 1.9, 0.34], [1.8, 1.8, 0.8], [1.76, 1.76, 1.1], [1.7, 1.7, 1.24], [1.66, 1.66, 2.3], [1.58, 1.58, 2.44], [1.42, 1.42, 3.1], [1.0, 1.0, 3.55], [0.4, 0.4, 3.75], [0.0, 0.0, 3.78]],
					20, [BRONZE, BRASS, BRONZE, BRONZE, BRASS, BRONZE, BRASS, BRONZE, BRONZE.lerp(Color.WHITE, 0.12), BRONZE.lerp(Color.WHITE, 0.2)], tilt)
			for row in 2:
				for i in 14:
					var a := TAU * i / 14.0
					var at := foot + b * Vector3(cos(a) * (1.52 - 0.1 * row), 2.68 + 0.26 * row, sin(a) * (1.52 - 0.1 * row))
					_rings(o, at, [[0.09, 0.09, -0.06], [0.07, 0.07, 0.05], [0.0, 0.0, 0.09]], 6, [BRASS])
			_disc(o, foot + b * Vector3(0, 1.76, 1.66), 0.42, 0.07, BRASS, tilt)
			_disc(o, foot + b * Vector3(0, 1.76, 1.7), 0.3, 0.07, JADE, tilt, 0.2)
			_bar(o, [foot + b * Vector3(-0.42, 3.6, 0), foot + b * Vector3(-0.3, 4.15, 0), foot + b * Vector3(0.3, 4.15, 0), foot + b * Vector3(0.42, 3.6, 0)], 0.13, 0.13, BRASS, 8)
			_bar(o, [Vector3(-2.7, -0.4, -1.1), Vector3(-2.3, 3.9, -1.0)], 0.2, 0.17, WOOD, 8)
			_bar(o, [Vector3(2.8, -0.4, -1.2), Vector3(3.2, 1.9, -1.4)], 0.2, 0.17, WOOD, 8)
			_bar(o, [Vector3(-2.7, 3.6, -1.0), Vector3(-0.4, 3.9, -1.2), Vector3(1.0, 3.3, -1.4)], 0.17, 0.12, WOOD, 8)
			_rope(o, Vector3(-2.3, 3.4, -0.85), Vector3(-0.1, 3.6, -1.05), 0.4, 3)
		"throne":
			# Crown's Ruin: the old king's seat, tipped back, its round-headed back carrying the broken crest.
			var lean := Vector3(-8, 12, 4)
			var t := Basis.from_euler(lean * (PI / 180.0))
			_block(o, Vector3(0, 0.05, 0.5), Vector3(4.2, 0.5, 3.8), STONE, Vector3(0, 12, 0), STONE_LIT, 0.14)
			_block(o, t * Vector3(0, 0.65, 0), Vector3(2.7, 0.9, 2.2), STONE, lean, STONE_LIT, 0.14)
			_block(o, t * Vector3(0, 2.5, -0.95), Vector3(2.5, 3.4, 0.5), STONE, lean, STONE_LIT, 0.16)
			_disc(o, t * Vector3(0, 4.2, -1.2), 1.25, 0.5, STONE, lean)
			_disc(o, t * Vector3(0, 4.2, -0.72), 0.86, 0.07, RED, lean)
			_disc(o, t * Vector3(0, 4.2, -0.68), 0.62, 0.08, BRASS, lean, 0.44)
			for x in [-1.18, 1.18]:
				_block(o, t * Vector3(x, 1.45, 0.05), Vector3(0.42, 0.85, 1.9), STONE, lean, STONE_LIT, 0.14)
				_rings(o, t * Vector3(x, 1.8, 0.95), [[0.0, 0.0, -0.3], [0.24, 0.24, -0.22], [0.3, 0.3, 0.0], [0.24, 0.24, 0.22], [0.0, 0.0, 0.3]], 10, [STONE_LIT])
				_rings(o, t * Vector3(x, 3.9, -0.95), [[0.2, 0.2, 0.0], [0.22, 0.22, 0.6 + 0.25 * x], [0.3, 0.3, 0.72 + 0.25 * x], [0.0, 0.0, 1.05 + 0.25 * x]], 10, [STONE, STONE_LIT, STONE_LIT])
			# The runner down the seat.
			_block(o, t * Vector3(0, 1.13, 0.08), Vector3(1.2, 0.08, 2.0), RED, lean, Color(0, 0, 0, 0), 0.03)
			_block(o, t * Vector3(0, 0.62, 1.12), Vector3(1.2, 1.0, 0.07), RED, lean, Color(0, 0, 0, 0), 0.03)
			_boulder(o, Vector3(-2.5, 0, 1.4), Vector3(0.7, 0.6, 0.6), STONE, 3.0)
			_boulder(o, Vector3(2.4, 0, -1.2), Vector3(0.9, 0.9, 0.7), STONE, 5.0, MOSS)
		"circle":
			# Nine standing stones, a straw rope from head to head on the far side, and the ringed stone in the middle.
			for i in 9:
				var a := TAU * i / 9.0
				var h := 2.5 + (i % 3) * 0.5
				_menhir(o, Vector3(cos(a) * 5.0, 0, sin(a) * 5.0), h, 0.62, 0.42, Vector3(3.0 * sin(i * 2.1), 90.0 - rad_to_deg(a), 3.0 * cos(i * 1.7)), i * 1.3)
				if i % 3 == 0:
					_belt(o, Vector3(cos(a) * 5.0, h * 0.62, sin(a) * 5.0), 0.66, 0.66, 4, a)
			_boulder(o, Vector3.ZERO, Vector3(1.15, 0.7, 0.95), STONE, 4.0, STONE_LIT)
			_carving(o, Vector3(0, 0.62, 0.1), 1.2, Vector3(-86, 0, 0))
		"watch":
			# The Fallen watchtower: bevelled courses of stone, the top broken off uneven, its tiled hat in the grass beside it.
			var turn := Vector3(0, 12, 0)
			var tb := Basis.from_euler(turn * (PI / 180.0))
			var c := Vector3(0, 0, -3.0)
			for i in 6:
				var w := 4.25 - 0.09 * i
				_block(o, c + Vector3(0, -0.2 + i * 1.14 + 0.57, 0), Vector3(w, 1.16, w), STONE if i % 2 else STONE.lerp(STONE_DARK, 0.3), turn, STONE_LIT, 0.13)
			for e in [[-1.45, -1.45, 1.1], [1.45, -1.45, 0.55], [-1.45, 0.2, 0.6]]:
				_block(o, c + tb * Vector3(e[0], 6.64 + e[2] * 0.5, e[1]), Vector3(0.95, e[2] + 0.2, 0.95), STONE, turn, STONE_LIT, 0.13)
			_block(o, c + tb * Vector3(0, 1.0, 2.13), Vector3(1.3, 2.4, 0.1), DARK, turn)
			_block(o, c + tb * Vector3(0, 2.32, 2.16), Vector3(1.8, 0.3, 0.3), OAK, turn)
			for y in [3.6, 5.4]:
				_block(o, c + tb * Vector3(0.0, y, 2.02), Vector3(0.5, 0.9, 0.1), DARK, turn)
			_block(o, c + tb * Vector3(-1.2, 4.2, 2.1), Vector3(0.7, 2.4, 0.05), RED, turn, Color(0, 0, 0, 0), 0.02)
			_disc(o, c + tb * Vector3(-1.2, 4.6, 2.11), 0.24, 0.04, PAPER, turn)
			_roof(o, Vector3(4.2, -0.35, -0.6), 3.4, 3.2, 1.7, 0.6, TILE, TILE_LIT, 28.0)
			_bar(o, [Vector3(2.4, 0.1, 1.2), Vector3(5.2, 0.5, 1.6)], 0.14, 0.12, OAK, 8)
			_bar(o, [Vector3(1.6, -0.1, -0.4), Vector3(2.6, 2.4, -2.2)], 0.12, 0.1, OAK, 8)
			_boulder(o, Vector3(-2.9, 0, -0.4), Vector3(0.8, 0.7, 0.7), STONE, 1.5, MOSS)
			_boulder(o, Vector3(-1.9, 0, 0.5), Vector3(0.45, 0.4, 0.5), STONE, 2.7)
		"smithing":
			_rings(o, Vector3.ZERO, [[0.52, 0.52, -0.1], [0.46, 0.46, 0.12], [0.44, 0.44, 0.62], [0.4, 0.4, 0.68], [0.0, 0.0, 0.68]], 12, [OAK, OAK, OAK, OAK_LIT])
			for y in [0.2, 0.5]:
				_rings(o, Vector3(0, y, 0), [[0.49, 0.49, 0.0], [0.5, 0.5, 0.08]], 12, [DARK])
			_block(o, Vector3(0, 0.76, 0), Vector3(0.62, 0.18, 0.44), STONE_DARK)
			_block(o, Vector3(0, 0.92, 0), Vector3(0.36, 0.22, 0.28), STONE_DARK)
			_block(o, Vector3(0.05, 1.12, 0), Vector3(1.0, 0.26, 0.4), STONE_DARK, Vector3.ZERO, STONE_LIT, 0.06)
			_rings(o, Vector3(-0.42, 1.13, 0), [[0.13, 0.17, 0.0], [0.1, 0.13, 0.26], [0.0, 0.0, 0.56]], 10, [STONE_DARK], Vector3(0, 0, 82))
			_bar(o, [Vector3(0.1, 1.3, 0.05), Vector3(0.75, 1.42, 0.3)], 0.035, 0.035, OAK)
			_block(o, Vector3(0.1, 1.32, 0.05), Vector3(0.18, 0.18, 0.36), STONE_DARK, Vector3(0, -22, 10), STONE_LIT, 0.05)
			_rings(o, Vector3(0.95, 0, -0.5), [[0.3, 0.3, -0.05], [0.36, 0.36, 0.3], [0.32, 0.32, 0.62], [0.27, 0.27, 0.6], [0.0, 0.0, 0.55]], 12, [OAK, OAK, DARK, WATER])
		"cooking":
			_fire_ring(o, 0.82)
			# A pot on three legs over the flames.
			for i in 3:
				var a := TAU * i / 3.0 + 0.5
				_bar(o, [Vector3(cos(a) * 1.0, 0, sin(a) * 1.0), Vector3(0, 2.05, 0)], 0.05, 0.04, OAK)
			_bar(o, [Vector3(0, 1.95, 0), Vector3(0, 1.5, 0)], 0.02, 0.02, DARK, 4)
			_bar(o, [Vector3(-0.32, 1.22, 0), Vector3(-0.18, 1.5, 0), Vector3(0.18, 1.5, 0), Vector3(0.32, 1.22, 0)], 0.02, 0.02, DARK, 4)
			_rings(o, Vector3(0, 0.82, 0), [[0.0, 0.0, 0.0], [0.24, 0.24, 0.04], [0.37, 0.37, 0.2], [0.33, 0.33, 0.38], [0.38, 0.38, 0.43], [0.31, 0.31, 0.43], [0.0, 0.0, 0.38]], 12, [DARK, DARK, DARK, STONE_DARK, STONE_DARK, EMBER])
			_bar(o, [Vector3(-1.9, 0.2, 0.55), Vector3(-1.5, 0.2, -0.75)], 0.22, 0.2, OAK, 10)
			_rings(o, Vector3(1.5, 0, 0.6), [[0.2, 0.2, 0.0], [0.3, 0.3, 0.14], [0.26, 0.26, 0.4], [0.1, 0.1, 0.54], [0.15, 0.15, 0.64], [0.0, 0.0, 0.62]], 9, [PAPER])
		"brazier":
			# The Hearth: a wide iron bowl on a stone ring, logs across it.
			_rings(o, Vector3.ZERO, [[1.45, 1.45, -0.2], [1.45, 1.45, 0.14], [1.36, 1.36, 0.22], [0.0, 0.0, 0.22]], 18, [STONE, STONE_LIT, STONE_LIT])
			for i in 3:
				var a := TAU * i / 3.0
				_bar(o, [Vector3(cos(a) * 0.95, 0.2, sin(a) * 0.95), Vector3(cos(a) * 0.72, 0.62, sin(a) * 0.72)], 0.09, 0.08, DARK, 8)
			_rings(o, Vector3(0, 0.42, 0), [[0.3, 0.3, 0.0], [0.72, 0.72, 0.12], [0.98, 0.98, 0.4], [1.04, 1.04, 0.46], [0.92, 0.92, 0.48], [0.0, 0.0, 0.34]], 16, [DARK, STONE_DARK, BRASS, BRASS, EMBER])
			for i in 3:
				var a := TAU * i / 3.0 + 0.6
				_bar(o, [Vector3(cos(a) * 0.7, 0.86, sin(a) * 0.7), Vector3(-cos(a) * 0.4, 1.12, -sin(a) * 0.4)], 0.1, 0.09, OAK, 8)
		"alchemy":
			for x in [-0.8, 0.8]:
				for z in [-0.32, 0.32]:
					_bar(o, [Vector3(x, 0, z), Vector3(x * 0.94, 0.86, z)], 0.07, 0.06, OAK, 8)
			_block(o, Vector3(0, 0.88, 0), Vector3(1.95, 0.12, 0.95), OAK, Vector3.ZERO, OAK_LIT, 0.05)
			_block(o, Vector3(0, 0.96, 0), Vector3(0.7, 0.03, 0.97), Color("#2C6A5C"), Vector3.ZERO, Color(0, 0, 0, 0), 0.01)
			var brew := [JADE, Color("#B48CE8"), EMBER]
			for i in 3:
				_flask(o, Vector3(-0.72 + i * 0.3, 0.94, -0.16 + 0.12 * (i % 2)), 0.13 + 0.02 * (i % 2), brew[i])
			_rings(o, Vector3(0.42, 0.94, 0.05), [[0.12, 0.12, 0.0], [0.1, 0.1, 0.05], [0.2, 0.2, 0.22], [0.16, 0.16, 0.22], [0.0, 0.0, 0.12]], 10, [STONE, STONE, STONE_LIT, STONE_DARK])
			_bar(o, [Vector3(0.4, 1.06, 0.05), Vector3(0.58, 1.36, -0.02)], 0.035, 0.05, STONE_LIT)
			for i in 2:
				_block(o, Vector3(0.78, 0.97 + 0.07 * i, -0.18), Vector3(0.32, 0.07, 0.24), [RED, TILE_LIT][i], Vector3(0, 12 * i, 0), Color(0, 0, 0, 0), 0.02)
			for x in [-0.9, 0.9]:
				_bar(o, [Vector3(x, 0.9, -0.42), Vector3(x, 2.0, -0.42)], 0.05, 0.05, OAK)
			_bar(o, [Vector3(-1.05, 1.96, -0.42), Vector3(1.05, 1.96, -0.42)], 0.05, 0.05, OAK)
			for i in 4:
				_rings(o, Vector3(-0.66 + i * 0.3, 1.5, -0.42), [[0.0, 0.0, 0.0], [0.09, 0.09, 0.1], [0.07, 0.07, 0.26], [0.02, 0.02, 0.44]], 7, [MOSS if i % 2 else BRASS, MOSS, ROPE])
			_lantern(o, Vector3(0.66, 1.94, -0.42), 0.14)
		"fletching":
			_block(o, Vector3(0, 0.74, 0), Vector3(2.1, 0.13, 0.8), OAK, Vector3.ZERO, OAK_LIT, 0.05)
			for x in [-0.82, 0.82]:
				_bar(o, [Vector3(x, 0, -0.28), Vector3(x * 0.9, 0.7, 0.05)], 0.06, 0.06, OAK, 8)
				_bar(o, [Vector3(x, 0, 0.28), Vector3(x * 0.9, 0.7, -0.05)], 0.06, 0.06, OAK, 8)
			var bow: Array = []
			for i in 9:
				var u := i / 4.0 - 1.0
				bow.append(Vector3(-0.1 + u * 0.72, 0.86, 0.12 - 0.26 * u * u + 0.05 * pow(absf(u), 4.0)))
			_bar(o, bow, 0.035, 0.03, RED)
			_bar(o, [bow[0], bow[8]], 0.01, 0.01, PAPER, 4)
			_rings(o, Vector3(0.78, 0.8, -0.1), [[0.14, 0.14, 0.0], [0.16, 0.16, 0.3], [0.13, 0.13, 0.3], [0.0, 0.0, 0.22]], 10, [OAK, DARK, DARK])
			for i in 5:
				var a := i * 1.3
				var p := Vector3(0.78 + cos(a) * 0.07, 0.95, -0.1 + sin(a) * 0.07)
				var q := p + Vector3(cos(a) * 0.09, 0.62, sin(a) * 0.09)
				_bar(o, [p, q], 0.012, 0.012, ROPE, 4)
				_block(o, q, Vector3(0.07, 0.16, 0.02), RED if i % 2 else PAPER, Vector3(0, i * 40, 0), Color(0, 0, 0, 0), 0.01)
		"chest":
			# A lacquered travelling chest: round-edged body, a barrel lid, bronze straps and a ring lock, a tied cord.
			_block(o, Vector3(0, 0.3, 0), Vector3(1.16, 0.56, 0.72), OLD_RED, Vector3.ZERO, Color(0, 0, 0, 0), 0.06)
			_rings(o, Vector3(-0.6, 0.54, 0), [[0.0, 0.0, 0.0], [0.3, 0.36, 0.0], [0.32, 0.38, 0.05], [0.32, 0.38, 1.15], [0.3, 0.36, 1.2], [0.0, 0.0, 1.2]], 16, [OLD_RED], Vector3(0, 0, -90))
			for x in [-0.4, 0.4]:
				_rings(o, Vector3(x - 0.05, 0.54, 0), [[0.0, 0.0, 0.0], [0.345, 0.405, 0.0], [0.345, 0.405, 0.1], [0.0, 0.0, 0.1]], 16, [BRASS], Vector3(0, 0, -90))
				_block(o, Vector3(x, 0.27, 0), Vector3(0.1, 0.56, 0.78), BRASS, Vector3.ZERO, BRASS, 0.02)
			_disc(o, Vector3(0, 0.5, 0.36), 0.13, 0.05, BRASS)
			_disc(o, Vector3(0, 0.44, 0.41), 0.09, 0.03, DARK, Vector3.ZERO, 0.055)
			for x in [-0.44, 0.44]:
				for z in [-0.24, 0.24]:
					_rings(o, Vector3(x, -0.04, z), [[0.09, 0.09, 0.0], [0.11, 0.11, 0.08], [0.0, 0.0, 0.1]], 8, [DARK])
		"stall_wood":
			_block(o, Vector3(0, 0.5, 0), Vector3(2.6, 1.0, 0.9), OAK, Vector3.ZERO, OAK_LIT)
		_:
			if key in LAND:
				_land(o, key)
			else:
				_village(o, key)
	return o


static func _toro(o: Array, at: Vector3) -> void:
	_rings(o, at, [[0.36, 0.36, -0.05], [0.34, 0.34, 0.12], [0.16, 0.16, 0.2], [0.13, 0.13, 0.7], [0.3, 0.3, 0.84], [0.3, 0.3, 0.92], [0.0, 0.0, 0.92]], 10, [STONE, STONE_LIT, STONE, STONE, STONE_LIT, STONE_LIT])
	_rings(o, at, [[0.17, 0.17, 0.92], [0.18, 0.18, 1.22]], 10, [EMBER])
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		_bar(o, [at + Vector3(cos(a) * 0.2, 0.92, sin(a) * 0.2), at + Vector3(cos(a) * 0.2, 1.22, sin(a) * 0.2)], 0.035, 0.035, STONE_DARK, 5)
	_rings(o, at, [[0.0, 0.0, 1.2], [0.46, 0.46, 1.22], [0.44, 0.44, 1.28], [0.18, 0.18, 1.42], [0.08, 0.08, 1.46], [0.1, 0.1, 1.54], [0.0, 0.0, 1.64]], 12, [STONE_DARK, STONE, STONE_LIT, STONE_LIT, STONE_LIT])


static func _flask(o: Array, at: Vector3, r: float, brew: Color) -> void:
	_rings(o, at, [[0.0, 0.0, 0.0], [r * 0.8, r * 0.8, 0.01], [r, r, r * 0.8], [r * 0.7, r * 0.7, r * 1.6], [r * 0.32, r * 0.32, r * 2.0], [r * 0.32, r * 0.32, r * 2.7], [0.0, 0.0, r * 2.9]], 10, [brew, brew, brew.lerp(Color.WHITE, 0.25), PAPER, PAPER, OAK])


static func _fire_ring(o: Array, r: float) -> void:
	for i in 9:
		var a := TAU * i / 9.0
		_boulder(o, Vector3(cos(a) * r, 0, sin(a) * r), Vector3(0.27, 0.3 + 0.05 * (i % 2), 0.24), STONE, i * 1.7)
	_rings(o, Vector3.ZERO, [[r, r, 0.0], [r * 0.7, r * 0.7, 0.1], [0.0, 0.0, 0.14]], 12, [DARK, DARK])
	for i in 4:
		var a := TAU * i / 4.0 + 0.3
		_bar(o, [Vector3(cos(a) * r * 0.72, 0.1, sin(a) * r * 0.72), Vector3(-cos(a) * 0.08, 0.5, -sin(a) * 0.08)], 0.085, 0.07, OAK, 8)


# ---------------------------------------------------------------- the land and the streets

static func _land(o: Array, key: String) -> void:
	match key:
		"arch":
			# Kingsrubble: half of a great gate still standing. One round post, the end of its curved beam, moss at the foot.
			_rings(o, Vector3.ZERO, [[0.86, 0.86, -0.3], [0.82, 0.82, 0.5], [0.6, 0.6, 0.62]], 12, [STONE, STONE_LIT], Vector3.ZERO, 0.03)
			_bar(o, [Vector3(0, 0.5, 0), Vector3(0.05, 3.0, 0), Vector3(0.12, 6.4, 0)], 0.5, 0.42, OLD_RED, 12)
			_rings(o, Vector3(0, 0.6, 0), [[0.56, 0.56, 0.0], [0.56, 0.56, 0.5], [0.5, 0.5, 0.6]], 12, [DARK])
			_block(o, Vector3(0.75, 4.9, 0), Vector3(3.5, 0.42, 0.34), OLD_RED, Vector3(0, 0, 1.5))
			for i in 4:  # the beam: thick, turned up at its end, snapped where the other half fell
				_block(o, Vector3(-1.45 + 1.2 * i, 6.62 + [0.3, 0.08, 0.0, -0.03][i], 0), Vector3(1.32, 0.52, 0.72), OLD_RED, Vector3(0, 0, [-15, -7, -1, 0][i]), OLD_RED, 0.09)
				_block(o, Vector3(-1.5 + 1.2 * i, 7.02 + [0.32, 0.08, 0.0, -0.03][i], 0), Vector3(1.36, 0.28, 0.94), TILE, Vector3(0, 0, [-15, -7, -1, 0][i]), TILE_LIT, 0.08)
			_rope(o, Vector3(0.3, 4.6, 0.3), Vector3(2.3, 4.66, 0.2), 0.28, 2, 0.09)
			_boulder(o, Vector3(1.0, 0, 0.3), Vector3(0.6, 0.5, 0.5), STONE, 1.0, MOSS)
			_boulder(o, Vector3(-0.8, 0, -0.5), Vector3(0.45, 0.34, 0.42), STONE, 2.6)
		"spire":
			# A stone pagoda of five small roofs, a little out of true.
			_block(o, Vector3(0, 0.25, 0), Vector3(1.7, 0.9, 1.7), STONE, Vector3.ZERO, STONE_LIT, 0.12)
			for i in 5:
				var y := 0.66 + 1.12 * i
				var k := 1.0 - 0.12 * i
				var off := Vector3(0.03 * i * i * 0.5, y, 0)
				_block(o, off + Vector3(0, 0.36, 0), Vector3(0.86 * k, 0.8, 0.86 * k), STONE, Vector3(0, 4.0 * i, 0), Color(0, 0, 0, 0), 0.06)
				_disc(o, off + Vector3(0, 0.36, 0.43 * k), 0.17 * k, 0.03, JADE if i == 0 else DARK, Vector3(0, 4.0 * i, 0))
				_rings(o, off + Vector3(0, 0.72, 0), [[0.0, 0.0, -0.02], [0.98 * k, 0.98 * k, 0.02], [0.96 * k, 0.96 * k, 0.12], [0.5 * k, 0.5 * k, 0.34], [0.36 * k, 0.36 * k, 0.42]], 12, [STONE_DARK, STONE, STONE_LIT, STONE_LIT])
			_rings(o, Vector3(0.24, 6.2, 0), [[0.16, 0.16, 0.0], [0.09, 0.09, 0.3], [0.17, 0.17, 0.45], [0.08, 0.08, 0.62], [0.13, 0.13, 0.75], [0.0, 0.0, 1.05]], 10, [STONE])
			_boulder(o, Vector3(0.95, 0, 0.7), Vector3(0.42, 0.34, 0.4), STONE, 0.4, MOSS)
		"standard":
			# A war banner on the ash: one long whole cloth on a tall pole and its arm, a ring painted on it.
			_boulder(o, Vector3(0, 0, 0), Vector3(0.6, 0.42, 0.56), STONE_DARK, 0.7)
			_bar(o, [Vector3(0, 0, 0), Vector3(0.04, 6.0, 0)], 0.1, 0.07, DARK, 8)
			_bar(o, [Vector3(-0.12, 5.72, 0), Vector3(1.3, 5.78, 0)], 0.05, 0.045, DARK, 6)
			_rings(o, Vector3(0.04, 5.95, 0), [[0.0, 0.0, 0.0], [0.15, 0.15, 0.12], [0.15, 0.15, 0.24], [0.0, 0.0, 0.4]], 10, [BRASS])
			for i in 9:  # eased by the wind toward its foot
				var a := func(t: float) -> Vector3: return Vector3(0.14, 5.66 - 3.9 * t, 0.1 * sin(t * 5.0))
				var c := func(t: float) -> Vector3: return Vector3(1.2 + 0.16 * t, 5.7 - 3.9 * t, 0.2 * sin(t * 5.0 + 0.5) + 0.12 * t)
				var t0 := i / 9.0
				var t1 := (i + 1) / 9.0
				var tone := DARK if i == 8 else OLD_RED
				var mid := Vector3(0.7, 3.7, 0)
				for s in [-1.0, 1.0]:
					var d := Vector3(0, 0, 0.025 * s)
					_quad(o, a.call(t0) + d, c.call(t0) + d, c.call(t1) + d, a.call(t1) + d, Vector3(0, 0, s), tone, mid - d * 20.0)
			_disc(o, Vector3(0.69, 4.4, 0.2), 0.36, 0.05, PAPER, Vector3.ZERO, 0.2)
			_disc(o, Vector3(0.69, 4.4, -0.06), 0.36, 0.05, PAPER, Vector3(0, 180, 0), 0.2)
		"waymark":
			# A waymark in the wood: a leaning post with a little roof, a rope of paper charms, a lantern at the arm's end.
			_bar(o, [Vector3(0, -0.2, 0), Vector3(0.06, 2.6, 0), Vector3(-0.04, 5.3, 0)], 0.15, 0.11, OAK, 8)
			_bar(o, [Vector3(-0.5, 4.62, 0), Vector3(0.7, 4.72, 0), Vector3(2.0, 4.95, 0)], 0.085, 0.06, OAK, 8)
			_bar(o, [Vector3(0.02, 3.7, 0), Vector3(0.85, 4.7, 0)], 0.06, 0.05, OAK, 6)
			_roof(o, Vector3(-0.04, 5.25, 0), 1.3, 1.2, 0.55)
			_rope(o, Vector3(0.0, 4.5, 0.12), Vector3(1.6, 4.74, 0.1), 0.2, 4, 0.05)
			_lantern(o, Vector3(1.9, 4.86, 0), 0.3)
			_boulder(o, Vector3(0.1, 0, 0.1), Vector3(0.46, 0.4, 0.42), STONE, 3.0, MOSS)
		"hoist":
			# The Delf's lifting frame: two bent timbers, a wheel, a rope and a bound ore basket.
			for s in [-1.0, 1.0]:
				_bar(o, [Vector3(-0.5, -0.2, s * 1.0), Vector3(-0.1, 2.8, s * 0.55), Vector3(0.05, 5.7, s * 0.2)], 0.17, 0.13, OAK, 8)
				_bar(o, [Vector3(1.6, -0.2, s * 0.8), Vector3(0.75, 3.0, s * 0.4), Vector3(0.15, 5.4, s * 0.2)], 0.13, 0.1, OAK, 8)
			_bar(o, [Vector3(-0.35, 1.9, -0.75), Vector3(-0.35, 1.9, 0.75)], 0.08, 0.08, OAK, 6)
			_bar(o, [Vector3(-1.4, 5.35, 0), Vector3(0.6, 5.78, 0), Vector3(3.5, 6.3, 0)], 0.17, 0.12, OAK, 8)
			_disc(o, Vector3(3.3, 6.2, 0.06), 0.42, 0.12, DARK, Vector3.ZERO, 0.24)
			_disc(o, Vector3(3.3, 6.2, -0.06), 0.42, 0.12, DARK, Vector3(0, 180, 0), 0.24)
			_disc(o, Vector3(3.3, 6.2, 0.1), 0.1, 0.12, BRASS)
			_bar(o, [Vector3(3.7, 6.1, 0), Vector3(3.7, 3.7, 0)], 0.035, 0.035, ROPE, 5)
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				_bar(o, [Vector3(3.7, 3.75, 0), Vector3(3.7 + cos(a) * 0.55, 3.1, sin(a) * 0.55)], 0.03, 0.03, ROPE, 4)
			_rings(o, Vector3(3.7, 2.35, 0), [[0.0, 0.0, 0.0], [0.4, 0.4, 0.02], [0.56, 0.56, 0.4], [0.62, 0.62, 0.78], [0.52, 0.52, 0.78], [0.0, 0.0, 0.7]], 12, [OAK, OAK, OAK_LIT, ROPE, DARK])
			for i in 3:
				_boulder(o, Vector3(3.7 + 0.24 * cos(i * 2.1), 3.0, 0.24 * sin(i * 2.1)), Vector3(0.24, 0.3, 0.22), STONE, i * 2.0)
			_bar(o, [Vector3(-1.3, 5.4, 0), Vector3(-1.3, 5.0, 0)], 0.05, 0.05, ROPE, 5)
			_boulder(o, Vector3(-1.3, 4.35, 0), Vector3(0.45, 0.8, 0.45), STONE_DARK, 1.0)
		"mire":
			# Three small stone travellers' guardians in the marsh, red bibs on, up to their knees in moss.
			for i in 3:
				var at := Vector3((i - 1) * 0.78, 0, 0.14 * (i % 2))
				var h := [1.05, 1.35, 0.92][i] as float
				var lean := Vector3(0, 0, [6, -3, -8][i])
				_rings(o, at, [[0.36, 0.34, -0.2], [0.34, 0.32, h * 0.2], [0.29, 0.27, h * 0.55], [0.2, 0.19, h * 0.74], [0.0, 0.0, h * 0.8]], 10, [STONE_DARK, STONE, STONE, STONE], lean, 0.04, i)
				var b := Basis.from_euler(lean * (PI / 180.0))
				_rings(o, at + b * Vector3(0, h * 0.68, 0), [[0.0, 0.0, 0.0], [0.19, 0.19, 0.07], [0.225, 0.22, 0.2], [0.17, 0.17, 0.34], [0.0, 0.0, 0.42]], 10, [STONE, STONE, STONE_LIT, STONE_LIT], lean)
				_rings(o, at + b * Vector3(0, h * 0.42, 0.03), [[0.34, 0.33, 0.0], [0.29, 0.28, h * 0.18], [0.2, 0.19, h * 0.31]], 10, [OLD_RED], lean)
				_boulder(o, at + Vector3(0.2, 0, 0.26), Vector3(0.3, 0.16, 0.24), MOSS, i * 1.9)
		"wall":
			# A low field wall: two courses of round stones under a tiled cap.
			for i in 5:
				_boulder(o, Vector3(-0.98 + 0.49 * i, 0.02, 0.03 * (i % 2)), Vector3(0.31, 0.5, 0.27), STONE if i % 2 else STONE_DARK, i * 1.3)
			for i in 4:
				_boulder(o, Vector3(-0.74 + 0.49 * i, 0.36, 0.0), Vector3(0.3, 0.42, 0.24), STONE, i * 2.1 + 0.6)
			_block(o, Vector3(0, 0.8, 0), Vector3(2.44, 0.14, 0.62), TILE, Vector3.ZERO, TILE_LIT, 0.06)
			_bar(o, [Vector3(-1.2, 0.9, 0), Vector3(1.2, 0.9, 0)], 0.09, 0.09, TILE_LIT, 8)
		"barrel":
			_rings(o, Vector3.ZERO, [[0.28, 0.28, 0.0], [0.34, 0.34, 0.2], [0.365, 0.365, 0.45], [0.34, 0.34, 0.72], [0.3, 0.3, 0.9], [0.26, 0.26, 0.9], [0.0, 0.0, 0.86]], 14, [OAK, OAK, OAK, OAK, DARK, OAK_LIT])
			for r in [[0.34, 0.2], [0.35, 0.68]]:
				_rings(o, Vector3(0, r[1], 0), [[r[0] + 0.005, r[0] + 0.005, -0.045], [r[0] + 0.03, r[0] + 0.03, 0.0], [r[0] + 0.005, r[0] + 0.005, 0.045]], 14, [ROPE])
		"crate":
			_block(o, Vector3(0, 0.4, 0), Vector3(0.82, 0.8, 0.82), OAK, Vector3.ZERO, OAK_LIT, 0.05)
			for y in [0.2, 0.6]:
				_block(o, Vector3(0, y, 0), Vector3(0.88, 0.09, 0.88), WOOD, Vector3.ZERO, WOOD, 0.03)
			_block(o, Vector3(0, 0.41, 0), Vector3(0.12, 0.83, 0.87), ROPE, Vector3.ZERO, ROPE, 0.03)
		"lamp":
			# A street lantern: a bent post on a stone, a small roof over the light.
			_rings(o, Vector3.ZERO, [[0.24, 0.24, -0.05], [0.24, 0.24, 0.16], [0.15, 0.15, 0.24]], 10, [STONE, STONE_LIT])
			_bar(o, [Vector3(0, 0.1, 0), Vector3(-0.03, 1.7, 0), Vector3(0.06, 2.45, 0), Vector3(0.48, 2.72, 0)], 0.075, 0.05, DARK, 8)
			_lantern(o, Vector3(0.46, 2.7, 0), 0.22)
			_rings(o, Vector3(0.46, 2.5, 0), [[0.0, 0.0, 0.0], [0.34, 0.34, 0.0], [0.32, 0.32, 0.05], [0.1, 0.1, 0.2], [0.0, 0.0, 0.27]], 12, [DARK, TILE, TILE_LIT, TILE_LIT])
		"toro":
			_toro(o, Vector3.ZERO)
		"charm":
			# A post of paper charms: a crossbar, a straw rope, strips of paper with a brushed mark each.
			_bar(o, [Vector3(0, -0.1, 0), Vector3(0.03, 0.8, 0), Vector3(0, 1.6, 0)], 0.075, 0.06, OAK, 8)
			_bar(o, [Vector3(-0.52, 1.38, 0), Vector3(0, 1.43, 0), Vector3(0.52, 1.38, 0)], 0.045, 0.045, OAK, 7)
			_belt(o, Vector3(0, 0.55, 0), 0.09, 0.09, 0)
			for c in 4:
				var x: float = [-0.4, -0.18, 0.18, 0.4][c]
				_block(o, Vector3(x, 1.1 - 0.03 * (c % 2), 0.03), Vector3(0.16, 0.48, 0.022), PAPER, Vector3(0, 0, 5 - 3 * c), PAPER, 0.01)
				_bar(o, [Vector3(x, 1.24, 0.045), Vector3(x + 0.01, 1.1, 0.05), Vector3(x - 0.01, 0.94, 0.045)], 0.022, 0.012, OLD_RED if c == 1 else DARK, 5)


# ---------------------------------------------------------------- the spa village

static func _village(_o: Array, _key: String) -> void:
	pass


# ---------------------------------------------------------------- pieces drawn in Blender

## game/land/land_parts.bin, town_parts.bin and gag_parts.bin, packed by tools/land_parts.py (its head has the format) from
## tools/parts: what each piece is, by name, then its bytes, read when it is first wanted.
const PARTS := ["res://land/land_parts.bin", "res://land/town_parts.bin", "res://land/gag_parts.bin", "res://land/region_parts.bin"]
static var _drawn := {}
## The gates', pines' and gritstone's colours by name, where one stands by itself. Every other piece has its own.
const PINE_TINT := {"verdigris": Color("#5B8266"), "cloth_slate": Color("#3C5A4E"), "robe_charcoal": Color("#4D4350")}
const TINT := {"iron_grey": STONE, "iron_dark": STONE_DARK, "verdigris": MOSS, "blood_dark": Color("#B5382C"), "iron_black": TILE,
	"bone_ivory": Color("#A89C90"), "cloth_bone": PAPER, "leather": ROPE}
## The same in the scatter, where each stands for a share of its region's own stone, or of the leaf colour.
const SHARE := {"verdigris": Color.WHITE, "cloth_slate": Color(0.72, 0.76, 0.8), "robe_charcoal": Color(0.46, 0.44, 0.46)}
const ROCK_SHARE := {"iron_grey": Color.WHITE, "iron_dark": Color(0.72, 0.74, 0.8), "verdigris": Color(0.74, 0.92, 0.66)}

## Gates over the roads where one region ends and the next begins: [piece, x, z, turn in degrees, scale].
## The first of them is Ballusbag's: the town's paving (ground_ink.gd TOWN_END) and the two guardians lead out to it, and the fence
## (GATE_FENCE) runs off it to both sides. overworld_places.gd TOWN_BLOCKS has the phone tier's plain one.
const GATES := [["gate_torii", 0, -40, 0, 1.6], ["gate_torii", 0, -126, 0, 1.5], ["gate_torii", 0, -135, 0, 1.5], ["gate_torii", 0, -144, 0, 1.5],
	["gate_torii", -58, 8.4, 78.7, 1.4], ["gate_torii_old", -36, 96.8, -51.3, 1.4], ["gate_torii_old", 127.5, -135, 5.7, 1.5]]
## Tall pines beside them: [x, z, turn, scale].
const GATE_PINES := [[-9.5, -124, 20, 1.1], [10, -129, 200, 1.0], [-10.5, -146, 130, 1.15], [-56, 16.5, 60, 1.0], [-61, 0, 250, 1.1],
	[-43.5, 94, 10, 1.0], [136, -131, 160, 1.0]]
## The old field fence where the Pale Acres begin, in lengths with gaps, in nobody's way like every other fence (no solid): [x, z, turn in degrees].
const GATE_FENCE := [[-4.9, -39.9, 2], [-7.3, -39.8, -3], [-11.6, -39.6, -8], [-14.0, -39.2, -11], [4.9, -39.95, -2], [7.3, -39.8, -5], [11.6, -39.4, 8]]
const GATE_POST := 1.7  # from the middle of the road to a gate's post, at scale 1


## Beside the roads: [piece, x, z, turn in degrees (its front is +z), scale, how much of it blocks walking (radius)].
const WAYSIDE := [["wild_guardian", 4.6, -34, -90, 1.0, 0.5], ["wild_guardian", -4.6, -34, 90, 1.0, 0.5], ["wild_bamboo_1", -6.8, -60, 0, 1.0, 1.0], ["wild_bamboo_2", -9.4, -63, 70, 1.1, 0.9],
	["wild_shrine", 5.2, -78, -90, 1.15, 1.0], ["wild_bamboo_2", 7.4, -93, 20, 1.0, 0.9], ["wild_bamboo_1", 9.6, -96.5, 140, 1.1, 1.0],
	["wild_bamboo_1", -83, 9.6, 30, 1.0, 1.0], ["wild_bamboo_2", -86.5, 10.6, 200, 1.15, 0.9], ["wild_shrine", -121, 1.4, 191, 1.15, 1.0],
	["wild_fallen_tree", -136, -12.9, -11, 1.0, 0.0], ["wild_guardian", -80.8, 126.9, 38, 1.0, 0.5], ["wild_fallen_tree", -58.4, 122.2, 40, 1.0, 0.0],
	["wild_bamboo_1", 84.7, 98.9, 0, 1.0, 1.0], ["wild_guardian", 134.8, -84, -90, 1.0, 0.5]]


static func drawn() -> Dictionary:
	if _drawn.is_empty():
		for path in PARTS:
			var f := FileAccess.open(path, FileAccess.READ)
			var table: Dictionary = JSON.parse_string(f.get_line())
			for key in table:
				table[key].at = int(table[key].at) + f.get_position()
				table[key].path = path
			_drawn.merge(table)
	return _drawn


static func _colour(key: String, run: Array, scatter: bool) -> Color:
	if key.begins_with("pine"):
		return (SHARE if scatter else PINE_TINT)[run[0]]
	if scatter:
		return ROCK_SHARE[run[0]]
	if key.begins_with("rock") or key.begins_with("gate"):
		return TINT[run[0]]
	var own := Color(run[2])
	return own * Color(0.8, 0.79, 0.8) if key.begins_with("town") and run[0] == "cloth_bone" else own  # plaster, dimmed to the moon


## A drawn piece's corners, each once: [vertices, normals, ink directions, triangles (clockwise from outside)]. The layout
## of its bytes is told in tools/land_parts.py.
static func _corners(d: Dictionary) -> Array:
	var f := FileAccess.open(d.path, FileAccess.READ)
	f.seek(d.at)
	var many := int(d.v)
	var b := f.get_buffer(many * 12 + int(d.t) * 6)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ink := PackedVector3Array()
	v.resize(many)
	n.resize(many)
	ink.resize(many)
	var p := Vector3.ZERO
	var step := 0.01 / float(d.get("k", 1))
	for i in many:
		for x in 3:
			var c := x * many + i
			var z := b[c] | b[c + many * 3] << 8
			p[x] += (z >> 1) ^ -(z & 1)
		v[i] = p * step
		var at := many * 6 + i
		n[i] = Vector3(b.decode_s8(at), b.decode_s8(at + many), b.decode_s8(at + many * 2)).normalized()
		at += many * 3
		ink[i] = Vector3(b.decode_s8(at), b.decode_s8(at + many), b.decode_s8(at + many * 2)).normalized()
	var tri := PackedInt32Array()
	var count := int(d.t) * 3
	tri.resize(count)
	var next := 0
	for i in count:
		var c := next - (b[many * 12 + i] | b[many * 12 + count + i] << 8)
		if c == next:
			next += 1
		# glTF winds the other way round: the second and third corner change places.
		tri[i if i % 3 == 0 else i + 1 if i % 3 == 1 else i - 1] = c
	return [v, n, ink, tri]


## A drawn piece as `piece` gives one.
static func _baked_piece(key: String) -> Array:
	var d: Dictionary = drawn()[key]
	var at := _corners(d)
	var o := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector3Array()]
	var k := 0
	for run in d.col:
		var col := _colour(key, run, false)
		for i in int(run[1]) * 3:
			var c: int = at[3][k]
			o[0].append(at[0][c])
			o[1].append(at[1][c])
			o[2].append(col)
			o[3].append(at[2][c])
			k += 1
	return o


static var _meshes := {}


## Town pieces never share a corner across the two materials (tools/town_corners.py).
## Give each corner the centre of a black or white texel. Wall and pane can then
## share a surface, including the contour and the camera's dithered cutaway.
static func _town_mat() -> Material:
	if Mats.has("kit|town_panes"):
		return Mats.peek("kit|town_panes")
	var pane := Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0)
	var m := Mats.copy(Kit.baked_mat()) as StandardMaterial3D
	var mask := Image.create(2, 1, false, Image.FORMAT_RGB8)
	mask.set_pixel(0, 0, Color.BLACK)
	mask.set_pixel(1, 0, Color.WHITE)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.emission_enabled = pane.emission_enabled
	m.emission = pane.emission
	m.emission_energy_multiplier = pane.emission_energy_multiplier
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_texture = ImageTexture.create_from_image(mask)
	return Mats.put("kit|town_panes", m)


## A drawn piece as one mesh for batches (overworld_terrain.gd), with its ink line. `scatter`: in shares of the colour each
## instance is given; else in its own colours, for Kit.baked_mat, and what shines (lit panes, a jade light) is a surface
## of its own in the lamps' material: put it down with a null material.
static func drawn_mesh(key: String, scatter := false) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	var d: Dictionary = drawn()[key]
	var at := _corners(d)
	var col := PackedColorArray()
	col.resize(at[0].size())
	var town := key.begins_with("town_") and not scatter
	var uv := PackedVector2Array()
	uv.resize(col.size())
	var index := [PackedInt32Array(), PackedInt32Array()]
	var k := 0
	for run in d.col:
		var c := _colour(key, run, scatter)
		var shines := int(run[0] == "ember" and not scatter and not key.begins_with("gag"))
		if town and shines == 1:
			# Same cel albedo (black on a lamp) as the former second surface.
			c = Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0).albedo_color
		for i in int(run[1]) * 3:
			var corner: int = at[3][k]
			col[corner] = c
			if town:
				uv[corner] = Vector2(0.75 if shines else 0.25, 0.5)
			index[0 if town else shines].append(corner)
			k += 1
	var m := ArrayMesh.new()
	for s in 2:
		if index[s].is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = at[0]
		arr[Mesh.ARRAY_NORMAL] = at[1]
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = index[s]
		if s == 0:
			MeshKit._arrays[m] = arr.duplicate()
		var format := Mesh.ARRAY_CUSTOM_RGB_FLOAT
		if town:
			arr[Mesh.ARRAY_CUSTOM0] = preload("res://scripts/ink_line.gd").bytes(at[2])
			format = Mesh.ARRAY_CUSTOM_RGBA8_SNORM
		else:
			arr[Mesh.ARRAY_CUSTOM0] = (at[2] as PackedVector3Array).to_byte_array().to_float32_array()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, format << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		if town:
			m.surface_set_material(0, _town_mat())
		elif not scatter:
			m.surface_set_material(m.get_surface_count() - 1, Kit.baked_mat() if s == 0 else (Kit.mat("jade_light", JADE, 0.5, 2.0) if key.begins_with("wild_shrine") else Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0)))
	Kit.dress()  # Kit.tree_hull asks it for the line; a chunk of houses alone has not loaded it yet
	# Stalks no thicker than the line itself take a hair line, or a clump turns black.
	Dress._trees[m] = 0.01 if key.begins_with("wild_bamboo") or key == "wild_reeds" or key.begins_with("gag") and m.get_aabb().get_longest_axis_size() < 1.9 else 0.032
	_meshes[key] = m
	return m


## What stands by the roads in the chunk `job` builds: gates and their pines as one mesh, the small things in the batches of
## `t` (overworld_terrain.gd). Of a gate or a pine only posts and trunk are in the way.
static func wayside(t: Node, job: Dictionary) -> void:
	var box := Rect2(job.origin, Vector2(Land.CHUNK, Land.CHUNK))
	var list: Array = []
	for g in GATES:
		if box.has_point(Vector2(g[1], g[2])):
			_gate(list, job.chunk.obstacles, g[0], Vector2(g[1], g[2]), deg_to_rad(g[3]), g[4])
	for g in GATE_PINES:
		if box.has_point(Vector2(g[0], g[1])):
			Dress._put(list, "pine_tall", Vector2(g[0], g[1]), deg_to_rad(g[2]), g[3])
			job.chunk.obstacles.append(Vector3(g[0], g[1], 0.5 * float(g[3])))
	for f in GATE_FENCE:
		if box.has_point(Vector2(f[0], f[1])):
			Dress._put(list, "fence", Vector2(f[0], f[1]), deg_to_rad(f[2]), 1.0)
	if not list.is_empty():
		add(job.root, list)
	for w in WAYSIDE:
		var p := Vector2(w[1], w[2])
		if not box.has_point(p):
			continue
		var turn := Basis(Vector3.UP, deg_to_rad(w[3]))
		var at := Transform3D(turn.scaled(Vector3.ONE * float(w[4])), Vector3(p.x, Land.height(p.x, p.y), p.y))
		t._inst(drawn_mesh(w[0]), null, at)
		if w[0] == "wild_fallen_tree":
			for x in [-2.4, -0.9, 0.6, 2.0]:
				var o := at * Vector3(x, 0, 0)
				job.chunk.obstacles.append(Vector3(o.x, o.z, 0.6))
		else:
			job.chunk.obstacles.append(Vector3(p.x, p.y, w[5]))


## True where one of them stands: the scatter leaves no tree or rock there (overworld_terrain.gd _place).
static func taken(p: Vector2) -> bool:
	for w in WAYSIDE + GATES:
		if p.distance_squared_to(Vector2(w[1], w[2])) < 16.0:
			return true
	for g in GATE_PINES + GATE_FENCE:
		if p.distance_squared_to(Vector2(g[0], g[1])) < 9.0:
			return true
	return false


static func _gate(list: Array, obstacles: Array, key: String, at: Vector2, yaw: float, s: float) -> void:
	list.append([key, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(at.x, Land.height(at.x, at.y), at.y))])
	for x: float in [-GATE_POST, GATE_POST]:
		var post := at + Vector2(cos(yaw), -sin(yaw)) * x * s
		obstacles.append(Vector3(post.x, post.y, 0.36 * s))


# ---------------------------------------------------------------- drawing

## One mesh of pieces, as Dress.props_mesh makes one of street props (its keys may be mixed in).
static func mesh(list: Array) -> ArrayMesh:
	for it in list:
		if not Dress._props.has(it[0]):
			var o := piece(it[0])
			if not o[0].is_empty():
				Dress._props[it[0]] = o
	return Dress.props_mesh(list)


static func add(parent: Node3D, list: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(list)
	mi.material_override = Mats.std({"albedo_color": Color.WHITE, "roughness": 0.9, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true}, "kit|baked")
	mi.material_overlay = Mats.shaded("celhull", {"width": 0.03, "far_k": 4.0}, "look|hull|props")
	parent.add_child(mi)
	return mi


## Flames: three round tongues leaning together, in the fire's own bright material.
static func fire(parent: Node3D, at: Vector3, s: float) -> void:
	if _flame == null:
		var o := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector3Array()]
		for t in [[0.0, 0.0, 1.0, 0.12], [0.24, 0.1, 0.66, 0.2], [-0.22, 0.12, 0.74, -0.16], [0.02, -0.24, 0.6, 0.1]]:
			var h: float = 1.5 * t[2]
			var r: float = 0.34 * t[2]
			_rings(o, Vector3(t[0], 0, t[1]), [[r * 0.5, r * 0.5, 0.0], [r, r, h * 0.2], [r * 0.86, r * 0.86, h * 0.42, t[3] * 0.4], [r * 0.45, r * 0.45, h * 0.72, t[3]], [0.0, 0.0, h, t[3] * 0.5]], 9, [Color.WHITE])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = o[0]
		arr[Mesh.ARRAY_NORMAL] = o[1]
		_flame = ArrayMesh.new()
		(_flame as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	Kit._part(parent, _flame, at, Kit.mat("fire", Color(1.0, 0.55, 0.15), 0.5, 4.0), Vector3.ZERO, Vector3.ONE * s)


## Draws the marked place `pl` under its node `n`; false when it has no piece here (the caller then draws the plain one).
## `e` is its entry (height of the label), `obstacles` the chunk's.
static func place(n: Node3D, pl: Dictionary, e: Dictionary, obstacles: Array) -> bool:
	var key: String = pl.skill if pl.type == "station" else (pl.id if pl.type == "spot" else pl.type)
	if key not in ["shrine", "altar", "bell", "throne", "circle", "watch", "smithing", "cooking", "alchemy", "fletching", "brazier", "glass"]:
		return false
	var p: Vector2 = pl.pos
	if key == "glass":  # a ring of tongues of melted ground, frozen as they leapt, leaning in on what stood there
		var ring: Array = []
		for i in 9:
			var a := TAU * i / 9.0 + 0.3
			var at := Vector2(cos(a), sin(a)) * (9.5 + 0.9 * sin(i * 2.4))
			ring.append(["glass%d" % (i % 3), Transform3D(Basis(Vector3.UP, PI - a + 0.35 * sin(i * 1.9)).scaled(Vector3.ONE * (0.85 + 0.15 * (i % 4))),
					Vector3(at.x, Land.height(p.x + at.x, p.y + at.y) - n.position.y, at.y))])
			if i % 2 == 0:
				obstacles.append(Vector3(p.x + at.x, p.y + at.y, 0.6))
		add(n, ring)
		return true
	add(n, [[key, Transform3D.IDENTITY]])
	match key:
		"cooking":
			fire(n, Vector3(0, 0.12, 0), 0.62)
		"brazier":
			fire(n, Vector3(0, 0.85, 0), 1.0)
		"shrine", "altar":
			if key == "altar":
				fire(n, Vector3(0, 1.5, 0), 0.7)
			var sl := OmniLight3D.new()
			sl.position = Vector3(0, 2.0, 0.6)
			sl.light_color = Color(0.4, 1.0, 0.7) if key == "shrine" else Color(1.0, 0.5, 0.2)
			sl.light_energy = 2.0
			sl.omni_range = 9.0
			n.add_child(sl)
			e.height = 3.6 if key == "shrine" else 4.8
			if key == "shrine":  # its gate, on the way up from the road, and two pines leaning over it
				var list: Array = []
				_gate(list, obstacles, "gate_torii", p + Vector2(0, 6.5), 0.0, 1.0)
				Dress._put(list, "pine_wind", p + Vector2(-3.4, -2.6), 0.4, 1.0)
				Dress._put(list, "pine_low", p + Vector2(3.6, -1.8), 2.4, 1.0)
				for it in list:
					it[1] = n.transform.affine_inverse() * (it[1] as Transform3D)
				add(n, list)
				for t in [Vector2(-3.4, -2.6), Vector2(3.6, -1.8)]:
					obstacles.append(Vector3(p.x + t.x, p.y + t.y, 0.5))
			obstacles.append(Vector3(p.x, p.y, 1.2))
		"bell":
			e.height = 4.2
			obstacles.append(Vector3(p.x, p.y, 2.0))
		"throne":
			e.height = 5.6
			obstacles.append(Vector3(p.x, p.y, 1.8))
		"circle":
			e.height = 3.8
			obstacles.append(Vector3(p.x, p.y, 0.9))
		"watch":
			e.height = 4.0
	return true

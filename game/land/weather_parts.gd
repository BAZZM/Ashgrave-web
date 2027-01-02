extends RefCounted
## What the land's weathers (play_weather.gd, docs/WEATHER.md) are drawn with: flat shapes in the palette's colours with an
## ink line of their own, read from weather.bin (drawn in tools/weather_shapes.py), and the one shader that moves them all (tools/weather.gdshader).
## Everything is see-through as far as the engine knows, so the whole-screen ink pass does not edge the small things, and
## within a mesh what was drawn later lies on top.

const FILE := "res://land/weather.bin"

static var _made := {}


## tools/weather.gdshader, whose head lists the `kind`s of movement. "weatherfar": for what stands beyond the fog.
static func shader(name: String) -> String:
	var b := FileAccess.get_file_as_bytes(FILE)
	var s := b.slice(0, b.find(0)).get_string_from_ascii()
	return s if name == "weather" else s.replace("unshaded", "unshaded,fog_disabled")


## Triangles as they are drawn. uv: what the shader reads (see the kinds).
class Pen:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()

	func dot(p: Vector3, col: Color, uv: Vector2) -> void:
		v.append(p)
		c.append(col)
		t.append(uv)

	func fill(pts: PackedVector2Array, col: Color, uv: Vector2) -> void:
		for i in Geometry2D.triangulate_polygon(pts):
			dot(Vector3(pts[i].x, pts[i].y, 0), col, uv)

	## A net of `nx` by `ny` cells: f(i, k) is [place, colour, uv] of a corner.
	func net(nx: int, ny: int, f: Callable) -> void:
		for i in nx:
			for k in ny:
				for q: Array in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
					var d: Array = f.call(i + q[0], k + q[1])
					dot(d[0], d[1], d[2])

	func done() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = t
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


## A shape of weather.bin. Its marks: a colour, a width, a limb and points (tools/weather_shapes.py says how they are kept).
static func shape(want: String) -> ArrayMesh:
	if _made.is_empty():
		_read()
	return _made[want]


static func _read() -> void:
	var b := FileAccess.get_file_as_bytes(FILE)
	b = b.slice(b.find(0) + 1)
	var at := b.find(10) + 1
	var cols: int = b[at]
	var limbs: int = at + 4 + cols * 4
	var head: int = limbs + b[at + 1] * 2
	var all: int = b[at + 2] * 256 + b[at + 3]
	var names := b.slice(0, at - 1).get_string_from_ascii().split(" ")
	var row: int = head + names.size() * 2
	var xy := row + all * 5
	for s in names.size():
		var pen := Pen.new()
		var size: float = pow(2.0, b[head + s * 2 + 1] / 12.0) / 127000.0
		var marks: Array = []
		for m in b[head + s * 2]:
			var n: int = b[row + all * 4]
			var pts := PackedVector2Array()
			for i in n:
				pts.append(Vector2(b.decode_s8(xy), b.decode_s8(xy + 1)) * size)
				xy += 2
			var ask := [b[row], b[row + all], b[row + all * 2], b[row + all * 3], pts]
			row += 1
			if ask[0] < 5:
				marks.append(ask)
				continue
			var group := marks.slice(-ask[1])  # the last few again, each time turned on
			for i in range(1, ask[2]):
				var x := Transform2D(TAU * ask[3] * i / 256.0, pts[0]).translated_local(-pts[0])
				for g: Array in group:
					var q: PackedVector2Array = x * (g[4] as PackedVector2Array)
					if g[0] == 4:
						q[1] = g[4][1]
					marks.append([g[0], g[1], g[2], g[3], q])
		for m: Array in marks:
			var c: int = at + 4 + m[1] * 4
			var col := Color8(b[c], b[c + 1], b[c + 2], b[c + 3])
			var uv := Vector2(b.decode_s8(limbs + m[3] * 2), b.decode_s8(limbs + m[3] * 2 + 1)) * 0.1
			var wide := pow(2.0, m[2] / 12.0) / 1000.0
			var p: PackedVector2Array = m[4]
			match m[0]:
				0:
					pen.fill(p, col, uv)
				1:
					pen.fill(Geometry2D.offset_polygon(p, wide, Geometry2D.JOIN_ROUND)[0], col, uv)
				4:  # round; long ones have round ends
					var o := PackedVector2Array()
					var r := minf(p[1].x, p[1].y)
					for i in 16:
						var a := TAU * (i + 0.5) / 16.0
						o.append(p[0] + Vector2(cos(a) * r + signf(cos(a)) * (p[1].x - r), sin(a) * p[1].y))
					pen.fill(o, col, uv)
				_:
					var n := p.size()
					pen.net(n - 1, 1, func(i: int, k: int) -> Array:
						var d := (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized().orthogonal() * (k - 0.5) * wide * (1.0 if m[0] == 3 else 0.15 + 0.85 * sin(PI * (i + 0.35) / (n - 0.3)))
						return [Vector3(p[i].x + d.x, p[i].y + d.y, 0), col, uv])
		_made[names[s]] = pen.done()


## A ribbon or a sheet of `n` by 1 cells for the shader to lay out: wind, cloth, and the lights (220 m by 60).
static func sheet(n: int, col: Color, size := Vector2.ZERO) -> ArrayMesh:
	var p := Pen.new()
	p.net(n, 1, func(i: int, k: int) -> Array: return [Vector3((float(i) / n - 0.5) * size.x, k * size.y, 0), col, Vector2(float(i) / n, k if size.x > 0.0 else k * 2 - 1)])
	return p.done()


## The bow in the sky at a wedding, in the paints that were to hand.
static func bow() -> ArrayMesh:
	var p := Pen.new()
	for c in 5:
		p.net(40, 1, func(i: int, k: int) -> Array: return [Vector3(cos(PI * i / 40.0), sin(PI * i / 40.0), 0) * (75.0 - 2.3 * (c + k)), Color(["#D23A2A", "#FFB347", "#EFE7D2", "#6FA67A", "#4F6FB0"][c], 0.5), Vector2.ZERO])
	return p.done()


## A whirl of dust as brushwork, 7.5 m high: a thin body, short strokes wound up it, each with its ink, and puffs at its foot.
static func funnel(pale: Color, dark: Color) -> ArrayMesh:
	var p := Pen.new()
	var wide := func(h: float) -> float: return 0.28 + 2.2 * pow(h / 7.5, 1.5)
	p.net(12, 8, func(i: int, k: int) -> Array: return [Basis(Vector3.UP, TAU * i / 12.0) * Vector3(wide.call(k * 0.88) * 0.9, k * 0.88, 0), Color(pale.lerp(dark, 0.3), 0.2), Vector2(2, 0)])
	for s in 19:
		for lap in 2:
			var col: Color = dark if lap == 0 else [pale, pale.lerp(dark, 0.3), pale.lightened(0.35)][s % 3]
			p.net(14, 1, func(i: int, k: int) -> Array:
				var u := i / 14.0
				var h := 0.15 + 0.375 * (s + u)
				# Fat behind its head and drawn out to nothing, as a brush leaves the paper.
				var fat: float = (0.08 + 0.02 * h) * (0.45 + 0.9 * fmod(s * 0.37, 1.0)) * sin(PI * pow(u, 0.6)) + 0.035 * (1 - lap)
				return [Basis(Vector3.UP, -s * 2.4 - u * TAU * (0.34 + 0.3 * fmod(s * 0.618, 1.0))) * Vector3(wide.call(h) * (1.0 + 0.16 * sin(s * 1.9)), h + fat * (k * 2 - 1), 0), col, Vector2(7.5 - s * 0.24, 0)])
			if s < 9:
				p.net(9, 1, func(i: int, k: int) -> Array:
					var r := (0.28 + 0.2 * fmod(s * 0.43, 1.0) - 0.04 * lap) * k
					return [Basis(Vector3.UP, TAU * s / 9.0) * Vector3(0.9, 0.12 + 0.2 * fmod(s * 0.7, 1.0) + sin(TAU * i / 9.0) * r, cos(TAU * i / 9.0) * r * 1.4), col, Vector2(3, 0)])
	return p.done()

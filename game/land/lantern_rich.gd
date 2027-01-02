extends Node3D
## The Lantern House as a desktop shows it: what stands round the table (the bar and who keeps it, casks, a folding screen, the sword
## rack, a cat), the light in the air and where the eye sits. In the land's pack, so a phone never fetches it: lantern_room.gd asks
## `extra("lantern_rich")` and draws the plain room when there is none. Everything is one lit mesh, one of flat light and one of ink,
## built once; what moves is a node of its own. It knows nothing of the game.

const Mats := preload("res://scripts/mats.gd")
const Look := preload("res://scripts/look.gd")
const INK := Color("0d0f1a")
const WOOD := Color("5b3226")
const DARK := Color("38201f")
const RED := Color("a5342a")
const PAPER := Color("efe7d2")
const BRASS := Color("c88a42")
const INDIGO := Color("2c3557")
const SLATE := Color("69768f")
const PINE := Color("43654c")
const LIT := Color("ffbd62")
const CLOVE := Color("f3ead6")
const STRAW := Color("c6a868")

var room: Node3D
var t := 0.0
var lamps: Array = []  # [node, phase] what hangs and sways
var halos: Array = []
var paw: Node3D
var cat: Node3D
var tail: Node3D
var steam: Array = []
var motes: MultiMeshInstance3D
var _spots: Array = []
var folk: Array = []
static var _soft := {}


## Solid shapes in one mesh, each with its ink line: the same shape a little larger, seen from inside.
class Pen:
	var st := {}
	var at := Transform3D.IDENTITY
	var line := 0.014  # how thick the ink is; 0 for none
	var count := 0

	func _init() -> void:
		for k in ["lit", "flat", "ink"]:
			st[k] = SurfaceTool.new()
			st[k].begin(Mesh.PRIMITIVE_TRIANGLES)

	## A flat convex face, its corners clockwise as seen.
	func face(pts: Array, col: Color, kind := "lit") -> void:
		var q: Array = pts.map(func(p: Vector3) -> Vector3: return at * p)
		var n: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
		for i in range(1, q.size() - 1):
			for v: Vector3 in [q[0], q[i], q[i + 1]]:
				st[kind].set_normal(n)
				st[kind].set_color(col)
				st[kind].add_vertex(v)
		count += q.size() - 2

	## Rings of `sides` corners, [radius, height] from the foot up. `cols`: one colour, or one for each band.
	func turned(p: Vector3, rings: Array, cols: Variant, sides := 12, kind := "lit", ink := true) -> void:
		_turn(p, rings, cols, sides, kind, 0.0)
		if ink and line > 0.0:
			_turn(p, rings, INK, sides, "ink", line)

	func _turn(p: Vector3, rings: Array, cols: Variant, sides: int, kind: String, g: float) -> void:
		var last := rings.size() - 1
		var ring := func(i: int) -> Array:
			var out: Array = []
			var y: float = rings[i][1] + (-g if i == 0 else g if i == last else 0.0)
			for k in sides:
				var a := TAU * k / sides
				out.append(p + Vector3(sin(a) * (rings[i][0] + g), y, cos(a) * (rings[i][0] + g)))
			return out
		var low: Array = ring.call(0)
		var tint := func(i: int) -> Color: return cols[mini(i, cols.size() - 1)] if cols is Array else cols
		_cap(low, tint.call(0), kind, g > 0.0, false)
		for i in last:
			var up: Array = ring.call(i + 1)
			for k in sides:
				var m := (k + 1) % sides
				var q := [low[k], up[k], up[m], low[m]]
				if g > 0.0:
					q.reverse()
				face(q, tint.call(i), kind)
			low = up
		_cap(low, tint.call(last), kind, g > 0.0, true)

	func _cap(ring: Array, col: Color, kind: String, inside: bool, top: bool) -> void:
		var q := ring.duplicate()
		if top != inside:
			q.reverse()
		face(q, col, kind)

	func box(p: Vector3, s: Vector3, col: Color, kind := "lit", ink := true) -> void:
		_box(p, s * 0.5, col, kind, false)
		if ink and line > 0.0:
			_box(p, s * 0.5 + Vector3.ONE * line, INK, "ink", true)

	func _box(p: Vector3, h: Vector3, col: Color, kind: String, inside: bool) -> void:
		for axis in 3:
			for side in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = side
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				var v := n.cross(u)
				var q := [p + (n + u + v) * h, p + (n + u - v) * h, p + (n - u - v) * h, p + (n - u + v) * h]
				if inside:
					q.reverse()
				face(q, col, kind)

	## A shape painted on a board that faces +z: points as drawn on paper, any way round.
	func paint(pts: Array, z: float, col: Color, kind := "lit") -> void:
		var flat := PackedVector2Array(pts)
		var order := Geometry2D.triangulate_polygon(flat)
		for i in range(0, order.size(), 3):
			var tri: Array = [flat[order[i]], flat[order[i + 1]], flat[order[i + 2]]]
			if (tri[1] - tri[0]).cross(tri[2] - tri[0]) > 0.0:
				tri.reverse()
			face(tri.map(func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, z)), col, kind)

	func dot(c: Vector2, r: float, z: float, col: Color, kind := "lit", n := 16) -> void:
		paint(range(n).map(func(i: int) -> Vector2: return c + Vector2.from_angle(TAU * i / n) * r), z, col, kind)

	## One pull of the brush from a to b, thick at the start.
	func pull(a: Vector2, b: Vector2, w: float, z: float, col: Color) -> void:
		var n := (b - a).orthogonal().normalized() * w * 0.5
		paint([a + n, b + n * 0.35, b - n * 0.35, a - n], z, col)

	func bulb(p: Vector3, r: float) -> void:
		turned(p, [[r * 0.35, -r * 0.85], [r * 0.95, -r * 0.35], [r, r * 0.05], [r * 0.5, r * 0.65], [r * 0.16, r * 1.1], [r * 0.1, r * 1.7]], [CLOVE, CLOVE, CLOVE, Color("d9c7b4"), Color("c9b48a")], 8)

	static var _lit: Material
	static var _flat: Material

	static func skin(lit: bool) -> Material:
		if _lit == null:
			_lit = Mats.fresh({"vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true, "roughness": 1.0})
			_flat = Mats.fresh({"vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED})
		return _lit if lit else _flat

	func done(into: Node3D) -> MeshInstance3D:
		var m := ArrayMesh.new()
		for k in ["lit", "flat", "ink"]:
			var had := m.get_surface_count()
			st[k].commit(m)
			if m.get_surface_count() > had:
				m.surface_set_material(had, skin(k == "lit"))
		var n := MeshInstance3D.new()
		n.mesh = m
		into.add_child(n)
		return n


## Light in the air: a soft round of one colour, added to what is behind it.
static func glow(col: Color, facing := true) -> Material:
	var key := col.to_html() + str(facing)
	if not _soft.has(key):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(0.36, 0.36, 0.36), Color.BLACK])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.width = 64
		tex.height = 64
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.albedo_texture = tex
		m.albedo_color = col
		if facing:
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_soft[key] = m
	return _soft[key]


func _shine(at: Vector3, size_: float, col: Color, floor_ := false, into: Node3D = self) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size_
	var n := MeshInstance3D.new()
	n.mesh = q
	n.material_override = glow(col, not floor_)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at
	if floor_:
		n.rotation.x = -PI / 2
	into.add_child(n)
	return n


## Where a thing stands: `deg` round the room from the far window, clockwise from above, `out` from the middle; it faces the table.
func _stand(deg: float, out: float) -> Transform3D:
	var b := Basis(Vector3.UP, deg_to_rad(-deg))
	return Transform3D(b, b * Vector3(0, 0, -out))


func dress(r: Node3D) -> void:
	room = r
	r.add_child(self)
	for n in r.get_children():
		if n is MeshInstance3D and n.position.is_equal_approx(Vector3(-2.9, 0, -2.8)):
			n.hide()  # the left stone lantern: the bar stands there
	var pen := Pen.new()
	_bar(pen)
	_casks(pen)
	_screen(pen)
	_rack(pen)
	_tanuki(pen)
	_hearth(pen)
	_bundles(pen)
	pen.done(self)
	_lanterns()
	_wheel()
	_cat()
	_lucky()
	_air()
	_folk()


# ---------------------------------------------------------------- what stands there

func _bar(pen: Pen) -> void:
	pen.at = _stand(-38, 3.75)
	pen.box(Vector3(0, 0.45, 0), Vector3(2.7, 0.9, 0.5), WOOD)
	pen.box(Vector3(0, 0.95, 0.04), Vector3(2.95, 0.09, 0.68), Color("8c4b2e"))
	for i in 5:
		pen.box(Vector3(-1.08 + i * 0.54, 0.46, 0.262), Vector3(0.44, 0.62, 0.03), DARK)
	# The cloth over the front, with the house's bulb on it.
	pen.box(Vector3(0, 0.6, 0.3), Vector3(1.2, 0.56, 0.02), INDIGO)
	pen.paint([Vector2(-0.10, 0.44), Vector2(-0.17, 0.56), Vector2(-0.12, 0.69), Vector2(-0.02, 0.77), Vector2(0, 0.85), Vector2(0.02, 0.77), Vector2(0.12, 0.69), Vector2(0.17, 0.56), Vector2(0.10, 0.44)], 0.314, PAPER)
	for x in [-0.05, 0.05]:
		pen.pull(Vector2(x, 0.46), Vector2(x * 0.3, 0.74), 0.014, 0.318, INDIGO)
	# The shelf behind it: jars, flasks, a row of cups.
	pen.at = _stand(-38, 4.45)
	pen.box(Vector3(0, 0.95, 0), Vector3(2.9, 1.9, 0.12), DARK)
	for y in [1.05, 1.5, 1.94]:
		pen.box(Vector3(0, y, 0.14), Vector3(2.9, 0.05, 0.3), WOOD)
	for i in 13:
		var x := -1.3 + i * 0.216
		if i % 4 == 2:
			pen.turned(Vector3(x, 1.53, 0.16), [[0.07, 0], [0.09, 0.1], [0.085, 0.18], [0.05, 0.23], [0.055, 0.26]], [Color("7d3b2c"), Color("7d3b2c"), Color("7d3b2c"), PAPER], 8)
		else:
			pen.turned(Vector3(x, 1.53, 0.16), [[0.045, 0], [0.062, 0.06], [0.05, 0.16], [0.02, 0.22], [0.03, 0.29]], [PAPER, PAPER, SLATE] if i % 3 else [Color("507a63"), Color("507a63"), BRASS], 8)
		if i % 2 == 0:
			pen.bulb(Vector3(x, 1.13, 0.16), 0.065)
	for i in 3:  # on the bar
		pen.at = _stand(-38, 3.75)
		pen.turned(Vector3(0.62 + i * 0.16, 1.0, 0.1 - 0.07 * (i % 2)), [[0.03, 0], [0.045, 0.07]], PAPER, 8)
	pen.turned(Vector3(0.42, 1.0, 0.0), [[0.05, 0], [0.075, 0.08], [0.06, 0.2], [0.025, 0.27], [0.036, 0.34]], [INDIGO, PAPER, INDIGO, PAPER], 10)


func _cask(pen: Pen, p: Vector3, sign_: int) -> void:
	pen.turned(p, [[0.27, 0], [0.3, 0.12], [0.3, 0.42], [0.27, 0.54]], [STRAW, CLOVE, STRAW], 14)
	for y in [0.1, 0.44]:
		pen.turned(p + Vector3(0, y, 0), [[0.305, 0], [0.305, 0.035]], Color("7c5a30"), 14, "lit", false)
	pen.turned(p + Vector3(0, 0.54, 0), [[0.05, 0], [0.05, 0.05]], BRASS, 8)
	if sign_ == 0:
		pen.dot(Vector2(p.x, p.y + 0.27), 0.1, p.z + 0.305, RED)
	elif sign_ == 1:
		for k in 3:
			pen.pull(Vector2(p.x - 0.1, p.y + 0.19 + k * 0.075), Vector2(p.x + 0.1, p.y + 0.205 + k * 0.075), 0.035, p.z + 0.305, INK)
	else:
		pen.pull(Vector2(p.x, p.y + 0.37), Vector2(p.x, p.y + 0.16), 0.05, p.z + 0.305, RED)
		pen.pull(Vector2(p.x - 0.09, p.y + 0.3), Vector2(p.x + 0.09, p.y + 0.3), 0.04, p.z + 0.305, RED)


func _casks(pen: Pen) -> void:
	pen.at = _stand(27, 4.2)
	for i in 3:
		_cask(pen, Vector3(-0.64 + i * 0.64, 0.02, 0), i)
	for i in 2:
		_cask(pen, Vector3(-0.32 + i * 0.64, 0.58, 0), (i + 1) % 3)
	_cask(pen, Vector3(0, 1.14, 0), 0)


## Four leaves of a folding screen: a pine on a crag, the moon, two birds.
func _screen(pen: Pen) -> void:
	var gold := Color("96713c")
	for i in 4:
		pen.at = _stand(58, 3.9) * Transform3D(Basis(Vector3.UP, 0.36 if i % 2 else -0.36), Vector3(-1.05 + i * 0.7, 0, 0))
		pen.box(Vector3(0, 0.92, 0), Vector3(0.74, 1.8, 0.04), DARK)
		pen.box(Vector3(0, 0.92, 0.022), Vector3(0.65, 1.7, 0.01), gold, "lit", false)
		var z := 0.03
		if i == 0:
			pen.paint([Vector2(-0.32, 0.08), Vector2(-0.32, 0.72), Vector2(-0.12, 0.6), Vector2(0.06, 0.36), Vector2(0.32, 0.25), Vector2(0.32, 0.08)], z, SLATE)
		if i == 1:
			pen.pull(Vector2(-0.24, 0.1), Vector2(0.05, 0.75), 0.09, z, DARK)
			pen.pull(Vector2(0.05, 0.75), Vector2(-0.12, 1.3), 0.06, z, DARK)
			pen.pull(Vector2(-0.02, 0.9), Vector2(0.28, 1.12), 0.04, z, DARK)
			for c: Array in [[-0.12, 1.34, 0.2], [0.18, 1.16, 0.15], [-0.18, 1.02, 0.13], [0.08, 1.5, 0.13]]:
				pen.paint(range(12).map(func(k: int) -> Vector2: return Vector2(clampf(c[0] + cos(TAU * k / 12) * c[2] * 1.25, -0.32, 0.32), c[1] + sin(TAU * k / 12) * c[2] * 0.55)), z + 0.004, PINE)
		if i == 2:
			pen.dot(Vector2(0.02, 1.3), 0.2, z, PAPER)
			pen.paint([Vector2(-0.32, 0.08), Vector2(-0.32, 0.25), Vector2(-0.05, 0.34), Vector2(0.32, 0.2), Vector2(0.32, 0.08)], z, SLATE)
		if i == 3:
			for c: Vector2 in [Vector2(-0.1, 1.2), Vector2(0.14, 1.05)]:
				pen.paint([c, c + Vector2(-0.14, 0.09), c + Vector2(-0.03, 0.02)], z, INK)
				pen.paint([c, c + Vector2(0.13, 0.11), c + Vector2(0.03, 0.02)], z, INK)
			pen.paint([Vector2(-0.32, 0.08), Vector2(-0.32, 0.2), Vector2(0.1, 0.42), Vector2(0.32, 0.6), Vector2(0.32, 0.08)], z, SLATE)


## Blades stay at the door: the rack where everybody at the table has left theirs.
func _rack(pen: Pen) -> void:
	pen.at = _stand(-86, 4.05)
	for x in [-0.55, 0.55]:
		pen.box(Vector3(x, 0.55, 0), Vector3(0.09, 1.1, 0.12), RED)
		pen.box(Vector3(x, 0.03, 0), Vector3(0.12, 0.06, 0.5), RED)
	for k in 4:
		var y := 0.28 + k * 0.24
		var col: Color = [INDIGO, Color("7c2820"), INK.lightened(0.14), Color("3f5c48")][k]
		pen.box(Vector3(0.12, y, 0.1), Vector3(1.0, 0.055, 0.05), col)
		pen.box(Vector3(-0.42, y, 0.1), Vector3(0.03, 0.12, 0.1), BRASS)
		pen.box(Vector3(-0.58, y, 0.1), Vector3(0.28, 0.05, 0.045), PAPER if k % 2 else SLATE)


## The house's own tanuki in glazed clay: straw hat, flask, an account book, and no shame at all.
func _tanuki(pen: Pen) -> void:
	pen.at = _stand(5, 4.0).scaled_local(Vector3.ONE * 1.15)
	var fur := Color("7a5138")
	pen.turned(Vector3(0, 0, 0), [[0.3, 0], [0.33, 0.1]], DARK, 12)
	pen.turned(Vector3(0, 0.1, 0), [[0.16, 0], [0.27, 0.1], [0.29, 0.25], [0.2, 0.46], [0.12, 0.52]], fur, 12)
	pen.turned(Vector3(0, 0.12, 0.09), [[0.1, 0], [0.2, 0.09], [0.215, 0.22], [0.12, 0.36]], CLOVE, 12)
	for x in [-0.1, 0.1]:
		pen.turned(Vector3(x, 0.09, 0.22), [[0.05, 0], [0.08, 0.04], [0.05, 0.09]], fur, 8)
		pen.turned(Vector3(x * 1.35, 0.88, 0), [[0.05, 0], [0.055, 0.05], [0.02, 0.1]], fur, 8)
	pen.turned(Vector3(0, 0.56, 0.02), [[0.12, 0], [0.2, 0.08], [0.2, 0.2], [0.12, 0.31]], fur, 12)
	pen.turned(Vector3(0, 0.6, 0.15), [[0.05, 0], [0.085, 0.04], [0.06, 0.1]], CLOVE, 8)
	pen.turned(Vector3(0, 0.68, 0.225), [[0.02, 0], [0.028, 0.025]], INK, 6, "lit", false)
	for x in [-0.085, 0.085]:
		pen.turned(Vector3(x, 0.71, 0.145), [[0.04, 0], [0.055, 0.03], [0.04, 0.07]], DARK, 8, "lit", false)
		pen.turned(Vector3(x, 0.725, 0.18), [[0.018, 0], [0.018, 0.03]], PAPER, 6, "flat", false)
	pen.turned(Vector3(0, 0.84, -0.03), [[0.34, 0], [0.2, 0.09], [0.03, 0.17]], [STRAW, STRAW.darkened(0.15)], 14)
	pen.turned(Vector3(-0.3, 0.22, 0.12), [[0.06, 0], [0.08, 0.08], [0.03, 0.17], [0.04, 0.21]], [INDIGO, PAPER, INDIGO], 8)
	pen.box(Vector3(0.28, 0.3, 0.14), Vector3(0.13, 0.19, 0.04), PAPER)


## A sunk fire in a stone ring with the kettle over it, by the left wall.
func _hearth(pen: Pen) -> void:
	pen.at = _stand(-62, 2.9)
	var p := Vector3.ZERO
	pen.turned(p, [[0.42, 0], [0.42, 0.26], [0.3, 0.28]], [SLATE, SLATE.lightened(0.1)], 10)
	pen.turned(p + Vector3(0, 0.28, 0), [[0.27, 0], [0.27, 0.01]], Color("ff7a33"), 10, "flat", false)
	for i in 5:
		var d := Vector3(sin(i * 1.3), 0, cos(i * 1.3)) * 0.14
		pen.turned(p + Vector3(0, 0.28, 0) + d, [[0.07, 0], [0.05, 0.05]], INK.lightened(0.08), 6, "lit", false)
	pen.turned(p + Vector3(0, 0.34, 0), [[0.11, 0], [0.19, 0.07], [0.19, 0.16], [0.1, 0.24], [0.03, 0.25], [0.035, 0.3]], INK.lightened(0.16), 12)
	pen.box(p + Vector3(0.21, 0.5, 0), Vector3(0.14, 0.045, 0.045), INK.lightened(0.16))
	steam = [_stand(-62, 2.9) * Vector3(0.26, 0.56, 0)]


## Garlic hung to dry: plaits of it down the posts.
func _bundles(pen: Pen) -> void:
	for spot: Array in [[-15, 4.45, 1.0], [14, 4.45, 1.05], [-54, 4.4, 1.25], [44, 4.45, 1.1], [75, 4.4, 1.1]]:
		pen.at = _stand(spot[0], spot[1])
		pen.box(Vector3(0, 1.72, 0), Vector3(0.035, 1.5, 0.035), STRAW.darkened(0.25))
		for k in 7:
			pen.bulb(Vector3(0.075 * (1 if k % 2 else -1), spot[2] + k * 0.155, 0.05), 0.085)


func _lanterns() -> void:
	# [degrees, out, height, size, red?]
	for l: Array in [[-24, 3.1, 1.95, 1.0, false], [20, 3.3, 2.0, 1.1, true], [-58, 3.3, 2.05, 1.15, true], [48, 2.9, 1.9, 0.9, false],
			[2, 3.6, 2.35, 0.8, true], [-84, 3.2, 1.95, 1.0, false], [82, 3.2, 2.0, 1.05, true], [-40, 2.6, 2.5, 0.7, false]]:
		var hang := Node3D.new()
		hang.transform = _stand(l[0], l[1])
		hang.position.y = 4.4  # it sways from the beam
		add_child(hang)
		var pen := Pen.new()
		pen.at = Transform3D(Basis.from_scale(Vector3.ONE * l[3]), Vector3(0, l[2] - 4.4, 0))
		var skin_ := Color("e2583a") if l[4] else LIT
		var ribs: Array = []
		var tints: Array = []
		for k in 9:  # paper over hoops: wider and narrower by turns
			var u := k / 8.0
			ribs.append([0.1 + 0.13 * sin(PI * clampf(u, 0.06, 0.94)) + (0.006 if k % 2 else -0.004), -0.25 + 0.5 * u])
			tints.append(skin_.darkened(0.07) if k % 2 else skin_)
		pen.turned(Vector3.ZERO, ribs, tints, 14, "flat")
		for y in [-0.3, 0.25]:
			pen.turned(Vector3(0, y, 0), [[0.11, 0], [0.11, 0.05]], INK.lightened(0.05), 12, "flat", false)
		pen.turned(Vector3(0, -0.52, 0), [[0.03, 0], [0.014, 0.2]], RED, 6, "flat", false)
		pen.at = Transform3D(Basis.IDENTITY, Vector3(0, l[2] - 4.4, 0))
		pen.box(Vector3(0, (4.4 - l[2]) * 0.5 + 0.28 * l[3], 0), Vector3(0.012, 4.4 - l[2] - 0.5 * l[3], 0.012), INK, "flat", false)
		pen.done(hang).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamps.append([hang, randf() * TAU])
		var warm := Color(0.40, 0.17, 0.05) if l[4] else Color(0.42, 0.25, 0.08)
		halos.append(_shine(Vector3(0, l[2] - 4.4, 0), 1.9 * l[3], warm, false, hang))
		var pool := _stand(l[0], l[1]).origin
		_shine(pool + Vector3(0, 0.012, 0), 2.6 * l[3], warm * 0.62, true)


## The wheel's own paint: a star of eight petals round the hub, the house's bulb on top, ink where its parts meet.
func _wheel() -> void:
	var pen := Pen.new()
	for i in 8:
		var a := TAU * i / 8
		pen.at = Transform3D(Basis(Vector3.UP, a), Vector3(0, 1.1525, 0))
		for leaf: Array in [[0.1, 0.19, 0.0, Color("c9963f")], [0.066, 0.145, 0.002, DARK]]:  # round petals
			pen._cap(range(16).map(func(k: int) -> Vector3: return Vector3(sin(TAU * k / 16) * leaf[0] * (1.0 - 0.3 * cos(TAU * k / 16)), leaf[2], 0.49 + cos(TAU * k / 16) * leaf[1])), leaf[3], "lit", false, true)
	pen.at = Transform3D.IDENTITY
	pen.turned(Vector3(0, 1.32, 0), [[0.13, 0], [0.1, 0.05]], RED, 16)
	pen.bulb(Vector3(0, 1.45, 0), 0.09)
	pen.done(room.rotor)
	pen = Pen.new()
	for r: Array in [[0.71, 1.1515], [0.77, 1.1115], [1.17, 1.085], [0.28, 1.271]]:  # where its parts meet
		for i in 48:
			var q: Array = []
			for c: Vector2 in [Vector2(i, -0.008), Vector2(i + 1, -0.008), Vector2(i + 1, 0.008), Vector2(i, 0.008)]:
				q.append(Vector3(sin(TAU * c.x / 48) * (r[0] + c.y), r[1], cos(TAU * c.x / 48) * (r[0] + c.y)))
			q.reverse()
			pen.face(q, INK, "flat")
	pen._turn(Vector3.ZERO, [[1.25, 0.845], [1.25, 1.1]], INK, 48, "ink", 0.016)
	pen.done(room.wheel)
	for sides: Array in [[1.47, 0.62, 0.81], [2.75, 0.008, 0.033]]:  # and round the table and the mat
		pen = Pen.new()
		pen._turn(Vector3.ZERO, [[sides[0], sides[1]], [sides[0], sides[2]]], INK, 48, "ink", 0.02)
		pen.done(self)


## Asleep on a cushion by the table's foot, in everybody's way.
func _cat() -> void:
	cat = Node3D.new()
	cat.transform = _stand(-118, 2.95)
	cat.scale = Vector3.ONE * 1.25
	add_child(cat)
	var pen := Pen.new()
	pen.turned(Vector3.ZERO, [[0.27, 0], [0.31, 0.05], [0.26, 0.1]], INDIGO.lightened(0.08), 12)
	pen.done(cat)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.1
	cat.add_child(body)
	var fur := Color("e8dcc6")
	var ginger := Color("c9763a")
	pen = Pen.new()
	pen.line = 0.01
	pen.turned(Vector3(-0.02, 0, 0), [[0.15, 0], [0.2, 0.05], [0.16, 0.12], [0.06, 0.155]], [fur, ginger, fur], 12)
	pen.turned(Vector3(0.14, 0.0, 0.1), [[0.05, 0], [0.085, 0.04], [0.075, 0.09], [0.03, 0.12]], [fur, fur, ginger], 10)
	for s in [-1, 1]:
		pen.turned(Vector3(0.14 + s * 0.045, 0.1, 0.09), [[0.024, 0], [0.003, 0.05]], ginger, 5)
	pen.done(body)
	tail = Node3D.new()
	tail.position = Vector3(-0.16, 0.03, 0.08)
	body.add_child(tail)
	pen = Pen.new()
	pen.line = 0.008
	for k in 6:
		var a := k * 0.33
		pen.turned(Vector3(sin(a) * 0.17, 0, cos(a) * 0.1 - 0.1 + 0.06), [[0.026, -0.02], [0.034, 0.01], [0.02, 0.035]], ginger if k % 2 else fur, 7)
	pen.done(tail)


## The beckoning cat on the bar. Its paw keeps time.
func _lucky() -> void:
	var it := Node3D.new()
	it.transform = _stand(-38, 3.7) * Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3(-0.72, 0.995, 0.02))
	add_child(it)
	var pen := Pen.new()
	pen.line = 0.009
	pen.turned(Vector3.ZERO, [[0.09, 0], [0.11, 0.05], [0.08, 0.15], [0.06, 0.17]], PAPER, 12)
	pen.turned(Vector3(0, 0.16, 0), [[0.055, 0], [0.095, 0.05], [0.085, 0.11], [0.04, 0.15]], PAPER, 12)
	pen.turned(Vector3(0, 0.155, 0), [[0.07, 0], [0.07, 0.018]], RED, 12, "lit", false)
	pen.turned(Vector3(0, 0.03, 0.1), [[0.04, 0], [0.045, 0.02], [0.04, 0.06]], BRASS, 8)
	for s in [-1, 1]:
		pen.turned(Vector3(s * 0.055, 0.285, 0), [[0.028, 0], [0.003, 0.05]], RED, 5)
		pen.turned(Vector3(s * 0.035, 0.225, 0.082), [[0.012, 0], [0.012, 0.022]], INK, 6, "flat", false)
	pen.done(it)
	paw = Node3D.new()
	paw.position = Vector3(0.1, 0.13, 0.03)
	it.add_child(paw)
	pen = Pen.new()
	pen.line = 0.008
	pen.turned(Vector3.ZERO, [[0.028, 0], [0.028, 0.12], [0.042, 0.15], [0.03, 0.2]], PAPER, 8)
	pen.done(paw)


## Motes in the lamplight, steam from the kettle, moonlight through the far window.
func _air() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.05
	mm.mesh = q
	mm.instance_count = 46
	motes = MultiMeshInstance3D.new()
	motes.multimesh = mm
	motes.material_override = glow(Color(0.95, 0.7, 0.35))
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.custom_aabb = AABB(Vector3(-5, 0, -5), Vector3(10, 4, 10))
	add_child(motes)
	for i in 46:
		_spots.append(Vector3(randf_range(-3.6, 3.6), randf_range(0.9, 2.5), randf_range(-3.8, 1.6)))
	var puffs: Array = []
	for i in 5:
		puffs.append(_shine(steam[0], 0.3, Color(0.2, 0.22, 0.27)))
	steam.append(puffs)
	_shine(_stand(-62, 2.9) * Vector3(0, 0.34, 0), 1.3, Color(0.5, 0.16, 0.04))


## Who else is in: the keeper behind the bar and two who only watch.
func _folk() -> void:
	for who: Array in [["npc_nell", -38, 4.1, 0.0], ["npc_olive", 76, 3.35, -0.2], ["npc_currer", -13, 3.5, 0.2]]:
		var n := Node3D.new()
		n.transform = _stand(who[1], who[2])
		n.rotate_y(PI + float(who[3]))
		add_child(n)
		var outfit := {"style": "duelist", "scale": 0.92, "body": Color(0.42, 0.42, 0.45), "accent": Color(0.55, 0.3, 0.2), "over": {"plume": false, "half_cape": false}}
		folk.append(FighterVisual.add_foe(n, who[0], Look.npc(outfit, "villager", folk.size())))


## The edges of the picture a shade darker: the light is over the table.
func veil() -> Control:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0.03, 0.03, 0.09, 0.0), Color(0.03, 0.03, 0.09, 0.08), Color(0.03, 0.03, 0.09, 0.72)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.48)
	tex.fill_to = Vector2(0.5, 1.22)
	var v := TextureRect.new()
	v.texture = tex
	v.size = Vector2(1280, 720)
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.show_behind_parent = true
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


# ---------------------------------------------------------------- where the eye is

## The page covers the foot of the picture at a hand, its right side in the lobby and at the wheel. So the eye's middle is drawn in
## the middle of what is left (`frame`, in the page's points): the lens is shifted, as a view camera's is, and nothing leans.
const VIEWS := {  # eye, what it looks at, field of view, frame
	"lobby": [Vector3(2.0, 2.55, 3.95), Vector3(-0.05, 1.0, -0.15), 46.0, Vector2(395, 372)],
	"seat": [Vector3(2.5, 2.75, 3.4), Vector3(-0.05, 1.0, -0.15), 43.0, Vector2(640, 306)],  # the Heir to the left, clear of the board
	"lean": [Vector3(0.0, 2.95, 1.75), Vector3(0.0, 0.86, -0.06), 43.0, Vector2(640, 300)],
	"bets": [Vector3(0.0, 4.9, 2.9), Vector3(0.0, 1.05, 0.0), 36.0, Vector2(318, 338)],
	"spin": [Vector3(-1.7, 3.3, 2.9), Vector3(0.0, 1.1, 0.0), 40.0, Vector2(318, 338)],
}
var page := "lobby"
var still := false  # a tool has the camera (tools/lantern/room_look.gd)
var _now: Array = []


func see(what: String) -> void:
	if page != what:
		if what == "bets" and page != "spin":  # the wheel stands where the cards were: a cut, not a flight
			_now = []
		page = what
	eye(0.0)


func eye(dt: float) -> void:
	if still:
		return
	var want: Array = VIEWS[page].duplicate()
	if page == "seat" or page == "lobby":
		var u := smoothstep(0.0, 1.0, room.near)
		for i in 4:
			want[i] = lerp(want[i], VIEWS.lean[i] if page == "seat" else VIEWS.seat[i], u if page == "seat" else 0.0)
		want[0].y += room.tilt * 2.4 * (1.0 - 0.6 * u)
		want[0] = want[0].rotated(Vector3.UP, room.orbit)
	elif page == "spin" and room.spin_time < room.SPIN * 0.3:  # close on the ball as it drops and lies
		var b: Vector3 = room.ball.position
		want = [Vector3(b.x * 0.5, 3.5, 1.9 + b.z * 0.5), Vector3(b.x * 0.72, 1.1, b.z * 0.72), 36.0, want[3]]
	if _now.is_empty():
		_now = want
	var k := 1.0 - exp(-dt * (2.6 if page == "spin" else 7.0))
	for i in 4:
		_now[i] = lerp(_now[i], want[i], k)
	var cam: Camera3D = room.cam
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.size = 2.0 * cam.near * tan(deg_to_rad(_now[2]) * 0.5)
	cam.frustum_offset = Vector2(640.0 - _now[3].x, _now[3].y - 360.0) / 720.0 * cam.size
	cam.position = _now[0]
	cam.look_at(_now[1])


func _process(dt: float) -> void:
	t += dt
	eye(dt)
	for l: Array in lamps:
		l[0].visible = l[0].get_child(0).global_position.distance_to(room.cam.position + Vector3.UP * 1.6) > 2.6  # never in the eye
		l[0].rotation = Vector3(sin(t * 0.7 + l[1]) * 0.012, 0, sin(t * 0.53 + l[1] * 2.0) * 0.016)
	for i in halos.size():
		halos[i].scale = Vector3.ONE * (1.0 + 0.035 * sin(t * 5.3 + i * 2.1) + 0.02 * sin(t * 11.0 + i))
	paw.rotation.x = -0.25 + 0.5 * maxf(sin(t * 2.4), -0.4)
	var breath := sin(t * 1.3)
	cat.get_node(^"Body").scale = Vector3(1.0 + 0.012 * breath, 1.0 + 0.05 * breath, 1.0 + 0.012 * breath)
	tail.rotation.y = 0.25 * sin(t * 0.9) * float(fposmod(t * 0.09, 1.0) < 0.45)
	for i in _spots.size():
		var p: Vector3 = _spots[i] + Vector3(sin(t * 0.21 + i) * 0.35, sin(t * 0.3 + i * 1.7) * 0.22, cos(t * 0.17 + i * 2.3) * 0.35)
		motes.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.55 + 0.45 * sin(t * 1.1 + i * 2.9))), p))
	for i in 5:
		var u := fposmod(t * 0.22 + i * 0.2, 1.0)
		var puff: MeshInstance3D = steam[1][i]
		puff.position = steam[0] + Vector3(0.05 * sin(u * 5.0 + i), u * 0.75, 0)
		puff.scale = Vector3.ONE * (0.4 + 1.1 * u) * sin(PI * u)

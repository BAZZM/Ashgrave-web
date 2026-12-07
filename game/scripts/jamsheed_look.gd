extends RefCounted
## Jamsheed's own gear, built in code (rig.json figures.jamsheed `dress`; rig_visual.gd calls dress() once the body is
## built): the heavy black fur mantle with a long back, the shaved head's red tally tattoo, the beard and the grin, and the
## trophy belt of snapped hero weapons with a cracked round shield. Silhouette from the turnaround
## (picks/char_jamsheed.png): a hunched mountain of black fur, bare pale arms and chest, a belt bristling with broken steel.
##
## The pieces are drawn in the figure's own body material (the Cinderlight shader, and in the cel look its ink contour), so
## each vertex's UV points into a swatch of the Ashgrave sheet in the shared atlas, exactly as tools/make_gear.py writes
## them: the swatch's material class (its alpha) decides how the shader colours it. Pieces on one bone are one mesh (three
## draws for the lot), built once per run and shared by every Jamsheed.

## Swatch numbers: their order in tools/make_gear.py SWATCHES (the sheet is 8 x 4, in slot (1, 0) of the 2 x 2 atlas).
const SW := {"iron": 0, "iron_edge": 1, "iron_black": 2, "void": 3, "fur": 6, "fur_tip": 7, "cloak": 8, "char": 9, "strap": 10,
	"wood": 11, "rust": 13, "bone": 14, "skin": 16, "hair": 17, "leather": 18, "linen": 19, "cloth_dk": 22}

static var _meshes := {}


## Hang the pieces on `sk`'s bones under `v`, in `mat` (the figure's body material).
static func dress(v: Node3D, sk: Skeleton3D, mat: Material) -> void:
	if _meshes.is_empty():
		_meshes = {"chest": _mesh(_chest()), "hips": _mesh(_hips()), "head": _mesh(_head())}
	for bone in _meshes:
		var att := BoneAttachment3D.new()
		att.name = "Jam_" + bone
		att.bone_name = bone
		sk.add_child(att)
		var mi := MeshInstance3D.new()
		mi.name = "Jam_%s_gear" % bone
		mi.mesh = _meshes[bone]
		mi.material_override = mat
		if bone == "hips":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		att.add_child(mi)


# ---------------------------------------------------------------- the pieces (each bone's own frame: +y up, +z front)

## The mantle: three shaggy tiers over the shoulders, tufts bristling out and down, and a long ragged back of fur.
static func _chest() -> Array:
	var t: Array = []
	# Three shaggy tiers over the shoulders (the heir's mantle, half as big again).
	var tiers := [[1.0, 0.86, 0.02, 0.22, "fur", 0.18], [0.9, 0.7, 0.15, 0.34, "fur_tip", 0.14], [0.76, 0.64, 0.28, 0.44, "fur", 0.1]]
	for i in tiers.size():
		var r: Array = tiers[i]
		_ragged_ring(t, r[0], r[1], r[2], r[3], 0.76, 0.56, String(r[4]), 20, float(r[5]), i, 0.55)
	# Tufts bristling out of the shoulders and the back of the collar.
	for k in 22:
		var a := TAU * k / 22.0
		if cos(a) > 0.3:
			continue  # the chest stays bare
		var base := Vector3(sin(a) * 0.68, 0.3 + 0.06 * (k % 3), cos(a) * 0.5)
		var out := Vector3(sin(a), 0, cos(a)).normalized()
		var tip := base + out * (0.26 + 0.12 * ((k * 7) % 3)) + Vector3(0, 0.16 - 0.26 * ((k * 5) % 2), 0)
		_spike(t, base, tip, 0.1, "fur" if k % 2 == 0 else "fur_tip")
	# The back: a heavy pelt from the shoulders to the thighs, its hem torn into points.
	var cols := 9
	var hem := [-0.55, -0.42, -0.62, -0.4, -0.6, -0.45, -0.66, -0.4, -0.52]
	for c in cols - 1:
		var u0 := float(c) / (cols - 1) * 2.0 - 1.0
		var u1 := float(c + 1) / (cols - 1) * 2.0 - 1.0
		var top0 := Vector3(u0 * 0.56, 0.3, -0.4 - 0.1 * (1.0 - u0 * u0))
		var top1 := Vector3(u1 * 0.56, 0.3, -0.4 - 0.1 * (1.0 - u1 * u1))
		var mid0 := Vector3(u0 * 0.58, -0.1, -0.5 - 0.08 * (1.0 - u0 * u0))
		var mid1 := Vector3(u1 * 0.58, -0.1, -0.5 - 0.08 * (1.0 - u1 * u1))
		var low0 := Vector3(u0 * 0.54, hem[c], -0.52)
		var low1 := Vector3(u1 * 0.54, hem[c + 1], -0.52)
		var tipp := Vector3((u0 + u1) * 0.27, minf(hem[c], hem[c + 1]) - 0.14, -0.51)
		var sw := "fur" if c % 2 == 0 else "fur_tip"
		_quad(t, top0, top1, mid1, mid0, sw, Vector3(0, -0.2, 0.2))
		_quad(t, mid0, mid1, low1, low0, sw, Vector3(0, -0.6, 0.0))
		_tri(t, low0, low1, tipp, sw, Vector3(0, -0.8, 0.0))
	# A strap across the bare chest that holds the mantle on.
	_box(t, Vector3(-0.04, -0.5, 0.0), Vector3(0.04, 0.3, 0.05), "strap", Basis(Vector3(0, 0, 1), 0.6), Vector3(0, 0, 0.38))
	return t


## The trophy belt: a thick strap with a skull buckle, eight snapped hero weapons hung round it, a cracked round shield on
## the left hip, the stump of a staff, and a ragged black loincloth front and back.
static func _hips() -> Array:
	var t: Array = []
	_ragged_ring(t, 1.0, 1.0, 0.04, 0.2, 0.48, 0.4, "strap", 16, 0.0, 0)
	for side: float in [1.0, -1.0]:
		var z := 0.37 * side
		var cols := 5
		var hem := [-0.2, -0.3, -0.24, -0.32, -0.19]
		for c in cols - 1:
			var u0 := float(c) / (cols - 1) * 2.0 - 1.0
			var u1 := float(c + 1) / (cols - 1) * 2.0 - 1.0
			var a0 := Vector3(u0 * 0.3, 0.06, z)
			var a1 := Vector3(u1 * 0.3, 0.06, z)
			var b0 := Vector3(u0 * 0.34, hem[c], z + 0.08 * side)
			var b1 := Vector3(u1 * 0.34, hem[c + 1], z + 0.08 * side)
			_quad(t, a0, a1, b1, b0, "char", Vector3(0, -0.3, 0))
	# Buckle: a bone skull.
	_box(t, Vector3(-0.09, 0.02, 0.38), Vector3(0.09, 0.22, 0.46), "bone", Basis.IDENTITY)
	_box(t, Vector3(-0.065, 0.1, 0.46), Vector3(-0.02, 0.15, 0.48), "void", Basis.IDENTITY)
	_box(t, Vector3(0.02, 0.1, 0.46), Vector3(0.065, 0.15, 0.48), "void", Basis.IDENTITY)
	# Broken blades, hilts up, hanging round the belt and splayed out.
	var spots := [[-2.2, 0.3, 0.35], [-1.65, 0.36, -0.4], [-1.0, 0.28, 0.45], [-0.6, 0.24, -0.3], [0.75, 0.26, 0.35], [2.3, 0.3, -0.45], [2.75, 0.34, 0.3], [3.5, 0.34, -0.2]]
	for i in spots.size():
		var a: float = spots[i][0]
		var length: float = spots[i][1]
		var out := Vector3(sin(a), 0, cos(a))
		var at := Vector3(sin(a) * 0.5, 0.14, cos(a) * 0.42)
		var b := Basis(Vector3.UP, a) * Basis(Vector3(1, 0, 0), 2.45 + absf(float(spots[i][2])) * 0.4) * Basis(Vector3(0, 0, 1), float(spots[i][2]))
		_broken_blade(t, at + out * 0.04, b, length, i)
	# The cracked shield on the left hip, faced out.
	var sb := Basis(Vector3.UP, PI * 0.5 + 0.2) * Basis(Vector3(1, 0, 0), PI * 0.5 + 0.15)
	var sc := Vector3(0.54, 0.02, -0.04)
	_lathe(t, [Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.3, 0.04), Vector2(0.26, 0.07), Vector2(0.0, 0.08)], 12, "wood", sc, sb, -1, 0.0)
	_lathe(t, [Vector2(0.275, -0.01), Vector2(0.31, 0.04), Vector2(0.275, 0.08)], 12, "iron_black", sc, sb, -1, 0.0)
	_lathe(t, [Vector2(0.0, 0.07), Vector2(0.09, 0.08), Vector2(0.0, 0.14)], 6, "iron", sc, sb, -1, 0.0)
	_box(t, Vector3(-0.02, 0.085, -0.27), Vector3(0.02, 0.095, 0.17), "void", Basis(Vector3.UP, 0.4), sc, sb)
	# A snapped staff through the belt at the back.
	_rod(t, Vector3(-0.25, -0.2, -0.44), Vector3(0.36, 0.8, -0.44), 0.04, "wood")
	return t


## The head: the red tally cut into the brow (five strokes), the black beard, the wide grin of bone-white teeth.
static func _head() -> Array:
	# The head bone's frame (measured, barbarian): the head spans x +-0.54, y -0.11 to 0.95, z -0.46 to 0.53 (the face).
	var t: Array = []
	var brow := Basis(Vector3(1, 0, 0), -0.42)
	for k in 4:
		var x := -0.16 + k * 0.08
		_box(t, Vector3(x - 0.022, 0.0, 0.0), Vector3(x + 0.022, 0.22, 0.05), "cloak", brow, Vector3(0, 0.56, 0.47))
	_box(t, Vector3(-0.2, 0.09, 0.0), Vector3(0.2, 0.13, 0.055), "cloak", brow * Basis(Vector3(0, 0, 1), 0.5), Vector3(0, 0.56, 0.48))
	# Beard: spikes off the lower face, thick and long under the chin.
	for k in 11:
		var ang := -1.25 + 2.5 * k / 10.0
		var base := Vector3(sin(ang) * 0.4, 0.2 + 0.06 * absf(ang), cos(ang) * 0.42)
		var tip := Vector3(sin(ang) * 0.3, -0.2 + 0.18 * absf(ang), cos(ang) * 0.44 + 0.1)
		_spike(t, base, tip, 0.1, "hair")
	# Moustache over the grin, and the grin: bone-white teeth, a black line between them.
	_box(t, Vector3(-0.2, 0.33, 0.0), Vector3(0.2, 0.37, 0.05), "hair", Basis(Vector3(0, 0, 1), 0.0), Vector3(0, 0, 0.47))
	_box(t, Vector3(-0.16, 0.25, 0.0), Vector3(0.16, 0.32, 0.04), "bone", Basis.IDENTITY, Vector3(0, 0, 0.47))
	_box(t, Vector3(-0.16, 0.282, 0.0), Vector3(0.16, 0.29, 0.05), "void", Basis.IDENTITY, Vector3(0, 0, 0.47))
	return t


static func _broken_blade(t: Array, at: Vector3, b: Basis, length: float, i: int) -> void:
	# Grip and guard at `at`, the blade running along b.y, snapped off in a jagged edge.
	var up := b.y
	var side := b.x
	var flat := b.z
	_rod(t, at, at - up * 0.16, 0.03, "strap")
	_box(t, Vector3(-0.13, -0.02, -0.03), Vector3(0.13, 0.02, 0.03), "iron_black", b, at - up * 0.17)
	var w := 0.07 + 0.02 * (i % 2)
	var p0 := at - up * 0.18
	var p1 := at - up * (0.18 + length)
	var jag: float = [0.0, 0.12, -0.05, 0.08][i % 4]
	var a0 := p0 - side * w
	var a1 := p0 + side * w
	var b0 := p1 - side * w + up * 0.08
	var b1 := p1 + side * w - up * jag
	var mid := (p0 + p1) * 0.5
	var sw := "iron_edge" if i % 3 != 2 else "rust"
	for s: float in [-1.0, 1.0]:
		var ridge0: Vector3 = p0 + flat * 0.025 * s
		var ridge1: Vector3 = p1 + flat * 0.025 * s + up * 0.02
		_tri(t, a0, ridge0, ridge1, sw, mid + flat * s)
		_tri(t, a0, ridge1, b0, sw, mid + flat * s)
		_tri(t, a1, ridge1, ridge0, sw, mid + flat * s)
		_tri(t, a1, b1, ridge1, sw, mid + flat * s)
		_tri(t, b0, ridge1, (b0 + b1) * 0.5 - up * 0.06, sw, mid + flat * s)


# ---------------------------------------------------------------- a tiny mesh kit (flat faces, swatch per face)

## A ring of fur (or a strap): from radius r0 at y0 to r1 at y1, ellipse sx by sz, its lower hem cut into `cut`-deep tufts.
## `open`: leave out the front where the cosine of the angle is above it (a mantle open on the chest); 1 or more closes it.
static func _ragged_ring(t: Array, r0: float, r1: float, y0: float, y1: float, sx: float, sz: float, sw: String, seg: int, cut: float, phase: int, open := 2.0) -> void:
	for k in seg:
		var a0 := TAU * k / seg + phase * PI / seg
		var a1 := TAU * (k + 1) / seg + phase * PI / seg
		if cos((a0 + a1) * 0.5) > open:
			continue
		var drop := cut * (0.6 + 0.4 * sin(k * 2.3 + phase)) if (k + phase) % 2 == 0 else 0.0
		var q0 := Vector3(sin(a0) * r0 * sx * (1.06 if drop > 0.0 else 1.0), y0 - drop, cos(a0) * r0 * sz)
		var q1 := Vector3(sin(a1) * r0 * sx, y0 - (drop * 0.3), cos(a1) * r0 * sz)
		var q2 := Vector3(sin(a1) * r1 * sx, y1, cos(a1) * r1 * sz)
		var q3 := Vector3(sin(a0) * r1 * sx, y1, cos(a0) * r1 * sz)
		_quad(t, q0, q1, q2, q3, sw, Vector3(0, (y0 + y1) * 0.5, 0))


## A lathe of `prof` (x: radius, y: height) with `seg` sides, placed at `c` turned by `b`. `cap`: unused (-1) or 0.
## `sz`: the z radius as a share of x (an ellipse).
static func _lathe(t: Array, prof: Array, seg: int, sw: String, c: Vector3, b: Basis, _cap: int, sz: float) -> void:
	var k_z := sz if sz > 0.0 else 1.0
	var centre := c + b * Vector3(0, (prof[0].y + prof[prof.size() - 1].y) * 0.5, 0)
	for i in prof.size() - 1:
		var p: Vector2 = prof[i]
		var q: Vector2 = prof[i + 1]
		for k in seg:
			var a0 := TAU * k / seg
			var a1 := TAU * (k + 1) / seg
			var v0 := c + b * Vector3(sin(a0) * p.x, p.y, cos(a0) * p.x * k_z)
			var v1 := c + b * Vector3(sin(a1) * p.x, p.y, cos(a1) * p.x * k_z)
			var v2 := c + b * Vector3(sin(a1) * q.x, q.y, cos(a1) * q.x * k_z)
			var v3 := c + b * Vector3(sin(a0) * q.x, q.y, cos(a0) * q.x * k_z)
			_quad(t, v0, v1, v2, v3, sw, centre)


static func _spike(t: Array, base: Vector3, tip: Vector3, r: float, sw: String, n := 4) -> void:
	var d := (tip - base).normalized()
	var u := d.cross(Vector3(0, 0, 1) if absf(d.z) < 0.9 else Vector3(1, 0, 0)).normalized()
	var w := d.cross(u)
	var ring: Array = []
	for k in n:
		ring.append(base + (u * cos(TAU * k / n) + w * sin(TAU * k / n)) * r)
	for k in n:
		_tri(t, ring[k], ring[(k + 1) % n], tip, sw, base)


static func _rod(t: Array, a: Vector3, b: Vector3, r: float, sw: String) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3(0, 0, 1) if absf(d.z) < 0.9 else Vector3(1, 0, 0)).normalized()
	var w := d.cross(u)
	var n := 5
	for k in n:
		var o0 := (u * cos(TAU * k / n) + w * sin(TAU * k / n)) * r
		var o1 := (u * cos(TAU * (k + 1) / n) + w * sin(TAU * (k + 1) / n)) * r
		_quad(t, a + o0, a + o1, b + o1, b + o0, sw, (a + b) * 0.5)


static func _box(t: Array, lo: Vector3, hi: Vector3, sw: String, b: Basis, at := Vector3.ZERO, outer := Basis.IDENTITY) -> void:
	var c := []
	for i in 8:
		var p := Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z)
		c.append(at + outer * (b * p))
	var centre: Vector3 = (c[0] + c[7]) * 0.5
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		_quad(t, c[f[0]], c[f[1]], c[f[2]], c[f[3]], sw, centre)


static func _quad(t: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, sw: String, inside: Vector3) -> void:
	_tri(t, a, b, c, sw, inside)
	_tri(t, a, c, d, sw, inside)


## One face; `inside` is a point behind it, so its normal is turned away from it.
static func _tri(t: Array, a: Vector3, b: Vector3, c: Vector3, sw: String, inside: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		n = -n
	t.append([a, b, c, n, int(SW[sw])])


## The faces as one mesh: each vertex's UV in its swatch, light at the top of the piece and dark at the bottom, as
## make_gear.py's build() does.
static func _mesh(t: Array) -> ArrayMesh:
	var y0 := INF
	var y1 := -INF
	for f in t:
		for i in 3:
			y0 = minf(y0, (f[i] as Vector3).y)
			y1 = maxf(y1, (f[i] as Vector3).y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in t:
		var s: int = f[4]
		var col := s % 8
		var row := s / 8
		st.set_normal(f[3])
		for i in 3:
			var p: Vector3 = f[i]
			var k := 1.0 - (p.y - y0) / maxf(y1 - y0, 1e-6)
			st.set_uv(Vector2(((col + 0.5) / 8.0 + 1.0) / 2.0, ((row + 0.12 + 0.76 * k) / 4.0) / 2.0))
			st.add_vertex(p)
	return st.commit()

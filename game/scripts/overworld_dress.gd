extends RefCounted
## The cel look's own trees, rocks and street props (docs/ART_BIBLE_CEL.md), the desktop tier only. Loaded by
## overworld_kit.gd `dress()` when a land first asks for one of them, never at the title on the phone tier: keep it so
## (`load()` there, no `preload` of this file anywhere), as docs/PERF_BUDGET.md "Leaner scripts" explains.

const Look := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")

# The same haunted violet clears with BOOOKINESS (look.gd): SMOKE is a booky region's air, DUSK its sky's lights.
const SMOKE := {"meadow": Color("#667AB0"), "forest": Color("#34386B"), "marsh": Color("#3F5C7A"), "quarry": Color("#5E6696"), "ruins": Color("#5A4F8A"), "ashlands": Color("#5B3F8F"), "moor": Color("#5F4A7A")}
const DUSK := {"meadow": Color("#9FB0EC"), "forest": Color("#7E86D8"), "marsh": Color("#7FB0C8"), "quarry": Color("#A6BAEA"), "ruins": Color("#B08FE0"), "moor": Color("#B49AD0")}


## The cel look's trees (docs/ART_BIBLE_CEL.md): limbs are tubes [points, radius at the foot, at the tip]; an oak's crown
## is clumps [centre, radii, shade], each a flat-bottomed lump leaning out from the trunk, so the toon light gives every
## clump a lit top and a dark underside; a pine's is tiers [foot, radius, height, turn in degrees], skirts whose rims droop.
## Nothing is symmetric, so one mesh turned by the scatter looks like several trees.
const TREES := {
	"oak0": {"limbs": [[[Vector3(0, 0, 0), Vector3(0.05, 0.7, 0), Vector3(-0.08, 1.6, 0.05), Vector3(0, 2.3, 0)], 0.38, 0.24],
			[[Vector3(0, 2.3, 0), Vector3(-0.7, 3.0, 0.1), Vector3(-1.5, 3.5, 0.3)], 0.17, 0.08],
			[[Vector3(0, 2.3, 0), Vector3(0.5, 3.1, -0.2), Vector3(1.2, 4.0, -0.3)], 0.18, 0.08],
			[[Vector3(0, 2.3, 0), Vector3(0.2, 3.0, 0.6), Vector3(0.3, 3.6, 1.2)], 0.13, 0.06]],
		"clumps": [[Vector3(-1.5, 3.9, 0.3), Vector3(1.6, 1.05, 1.45), 1.0], [Vector3(1.1, 4.6, -0.4), Vector3(1.75, 1.2, 1.6), 1.0],
			[Vector3(-0.3, 5.1, -0.2), Vector3(1.15, 0.85, 1.1), 1.0], [Vector3(0.4, 3.7, 1.4), Vector3(1.1, 0.75, 1.0), 0.92],
			[Vector3(2.3, 3.6, 0.4), Vector3(0.85, 0.6, 0.8), 0.92], [Vector3(-0.4, 3.8, -1.5), Vector3(1.2, 0.8, 1.1), 0.9],
			[Vector3(-2.6, 3.3, -0.3), Vector3(0.7, 0.5, 0.7), 0.92]]},
	"pine0": {"limbs": [[[Vector3(0, 0, 0), Vector3(0.08, 2.5, 0.03), Vector3(0.34, 7.0, 0.1)], 0.3, 0.04]],
		"tiers": [[Vector3(0.07, 1.5, 0.0), 1.9, 1.9, 0.0], [Vector3(0.1, 2.6, 0.05), 1.5, 1.9, 40.0], [Vector3(0.16, 3.7, 0.0), 1.2, 1.8, 10.0],
			[Vector3(0.22, 4.7, 0.05), 0.85, 1.6, 50.0], [Vector3(0.28, 5.6, 0.1), 0.5, 1.6, 20.0]]},
	"dead": {"limbs": [[[Vector3(0, 0, 0), Vector3(0.06, 0.9, 0), Vector3(-0.12, 1.9, 0.08), Vector3(0.1, 2.7, -0.05)], 0.32, 0.16],
			[[Vector3(0.1, 2.7, -0.05), Vector3(0.7, 3.3, 0.1), Vector3(0.9, 4.2, -0.2), Vector3(1.5, 4.7, -0.1)], 0.13, 0.03],
			[[Vector3(0.1, 2.7, -0.05), Vector3(-0.4, 3.4, -0.3), Vector3(-1.0, 3.7, -0.2), Vector3(-1.2, 4.6, -0.5)], 0.12, 0.03],
			[[Vector3(0.9, 4.2, -0.2), Vector3(0.6, 4.9, 0.1), Vector3(0.75, 5.4, 0.0)], 0.06, 0.02],
			[[Vector3(-1.0, 3.7, -0.2), Vector3(-1.7, 3.8, 0.1), Vector3(-2.0, 4.3, 0.15)], 0.06, 0.02],
			[[Vector3(-0.12, 1.9, 0.08), Vector3(-0.6, 2.2, 0.5), Vector3(-0.7, 2.6, 0.6)], 0.08, 0.02]],
		"pads": [[Vector3(1.3, 4.6, -0.1), Vector3(1.5, 0.5, 1.2)], [Vector3(0.5, 5.4, 0.0), Vector3(1.0, 0.42, 0.9)],
			[Vector3(-1.3, 4.4, -0.4), Vector3(1.3, 0.45, 1.0)], [Vector3(-2.1, 3.9, 0.2), Vector3(0.9, 0.35, 0.8)], [Vector3(-0.8, 2.7, 0.7), Vector3(0.8, 0.32, 0.7)]]},
	"oak1": {"limbs": [[[Vector3(0, 0, 0), Vector3(0.1, 0.9, 0), Vector3(0.35, 1.9, 0.05), Vector3(0.5, 2.8, 0)], 0.34, 0.2],
			[[Vector3(0.5, 2.8, 0), Vector3(1.0, 3.6, 0.2), Vector3(1.9, 4.2, 0.3)], 0.15, 0.07],
			[[Vector3(0.5, 2.8, 0), Vector3(0.4, 3.8, -0.3), Vector3(0.9, 4.9, -0.4)], 0.15, 0.07],
			[[Vector3(0.35, 1.9, 0.05), Vector3(-0.5, 2.5, 0.2), Vector3(-0.9, 3.2, 0.1)], 0.09, 0.02]],
		"clumps": [[Vector3(1.0, 5.5, -0.4), Vector3(1.3, 1.0, 1.2), 1.0], [Vector3(2.2, 4.6, 0.3), Vector3(1.4, 0.9, 1.2), 1.0], [Vector3(3.3, 4.0, 0.0), Vector3(0.8, 0.55, 0.75), 0.92], [Vector3(0.3, 4.5, -0.9), Vector3(1.0, 0.7, 0.9), 0.9], [Vector3(1.3, 4.2, 1.2), Vector3(0.9, 0.6, 0.85), 0.92]]},
	"oak2": {"limbs": [[[Vector3(0, 0, 0), Vector3(-0.05, 0.6, 0), Vector3(0.05, 1.3, 0)], 0.5, 0.34],
			[[Vector3(0.05, 1.3, 0), Vector3(-0.9, 2.0, 0.3), Vector3(-2.0, 2.6, 0.5)], 0.24, 0.1],
			[[Vector3(0.05, 1.3, 0), Vector3(0.8, 2.1, -0.3), Vector3(1.8, 3.0, -0.5)], 0.24, 0.1],
			[[Vector3(0.05, 1.3, 0), Vector3(0.1, 2.3, 0.4), Vector3(-0.2, 3.4, 0.9)], 0.2, 0.08],
			[[Vector3(0.8, 2.1, -0.3), Vector3(1.6, 2.2, 0.6), Vector3(2.3, 2.7, 0.9)], 0.08, 0.02]],
		"clumps": [[Vector3(-2.2, 3.1, 0.5), Vector3(1.5, 0.95, 1.4), 1.0], [Vector3(1.9, 3.6, -0.6), Vector3(1.6, 1.05, 1.5), 1.0], [Vector3(-0.3, 4.1, 0.9), Vector3(1.4, 0.95, 1.3), 1.0], [Vector3(0.2, 3.2, -1.6), Vector3(1.1, 0.7, 1.0), 0.9], [Vector3(-1.2, 3.9, -0.8), Vector3(0.9, 0.65, 0.9), 0.92], [Vector3(3.2, 3.0, 0.2), Vector3(0.7, 0.5, 0.7), 0.92]]},
	"pine1": {"limbs": [[[Vector3(0, 0, 0), Vector3(0.15, 2.5, 0), Vector3(0.5, 5.0, 0.1), Vector3(0.7, 7.4, 0.1)], 0.3, 0.05],
			[[Vector3(0.15, 2.5, 0), Vector3(-0.6, 2.9, 0.2), Vector3(-0.9, 2.8, 0.3)], 0.07, 0.02],
			[[Vector3(0.4, 4.2, 0.08), Vector3(1.1, 4.6, -0.3), Vector3(1.4, 4.5, -0.4)], 0.07, 0.02]],
		"tiers": [[Vector3(0.5, 4.9, 0.1), 1.7, 1.5, 0.0], [Vector3(0.6, 5.8, 0.1), 1.3, 1.4, 36.0], [Vector3(0.68, 6.6, 0.1), 0.8, 1.4, 10.0]]},
	"dead1": {"limbs": [[[Vector3(0, 0, 0), Vector3(-0.08, 1.2, 0), Vector3(0.1, 2.6, 0.1), Vector3(0.05, 3.8, 0), Vector3(0.2, 4.4, 0.05)], 0.3, 0.1],
			[[Vector3(0.1, 2.6, 0.1), Vector3(0.9, 3.0, 0.3), Vector3(1.3, 3.9, 0.2), Vector3(1.2, 4.6, 0.4)], 0.1, 0.02],
			[[Vector3(0.9, 3.0, 0.3), Vector3(1.5, 2.9, 0.6), Vector3(1.9, 3.2, 0.7)], 0.05, 0.02],
			[[Vector3(-0.08, 1.2, 0), Vector3(-0.5, 1.6, -0.2)], 0.07, 0.03]]},
	"dead2": {"limbs": [[[Vector3(0, 0, 0), Vector3(0.1, 0.7, 0.05), Vector3(0, 1.4, 0)], 0.36, 0.22],
			[[Vector3(0, 1.4, 0), Vector3(-0.7, 2.0, 0.2), Vector3(-1.1, 3.0, 0.1), Vector3(-1.9, 3.5, 0.3)], 0.14, 0.03],
			[[Vector3(0, 1.4, 0), Vector3(0.5, 2.3, -0.3), Vector3(0.4, 3.3, -0.5), Vector3(0.9, 4.1, -0.6)], 0.15, 0.03],
			[[Vector3(0, 1.4, 0), Vector3(0.6, 1.8, 0.6), Vector3(1.4, 2.1, 0.9), Vector3(1.8, 2.9, 1.0)], 0.12, 0.03],
			[[Vector3(-1.1, 3.0, 0.1), Vector3(-0.9, 3.8, -0.2)], 0.05, 0.02],
			[[Vector3(0.4, 3.3, -0.5), Vector3(-0.1, 3.9, -0.7)], 0.05, 0.02]],
		"pads": [[Vector3(-1.7, 3.5, 0.2), Vector3(1.4, 0.45, 1.1)], [Vector3(0.7, 4.2, -0.6), Vector3(1.4, 0.5, 1.1)],
			[Vector3(1.6, 2.9, 0.9), Vector3(1.1, 0.38, 0.9)], [Vector3(-0.5, 4.2, -0.4), Vector3(0.8, 0.35, 0.8)]]},
}
## The cel look's rocks: rings of corners from the ground up, [height, lean, radii]; the last ring is the top face.
const ROCKS := {
	"rock": [[0.0, Vector2.ZERO, [1.0, 0.85, 1.05, 0.9, 1.0, 0.8]], [0.5, Vector2(0.05, 0), [0.95, 0.9, 0.78, 1.0, 0.72, 0.9]],
		[0.98, Vector2(0.15, -0.1), [0.5, 0.72, 0.35, 0.6, 0.5, 0.3]], [1.27, Vector2(0.2, -0.15), [0.22, 0.36, 0.14, 0.3, 0.2, 0.12]]],
	"rock1": [[0.0, Vector2.ZERO, [0.8, 0.95, 0.7, 0.9, 0.75]], [0.7, Vector2(-0.1, 0.05), [0.7, 0.85, 0.5, 0.8, 0.6]],
		[1.5, Vector2(-0.3, 0.1), [0.3, 0.55, 0.2, 0.45, 0.25]], [1.9, Vector2(-0.42, 0.12), [0.08, 0.22, 0.05, 0.16, 0.06]]],
}
## The trees' meshes: they take `tree_hull`, not the props' line.
static var _trees := {}


static func tree(key: String, bark: Color, leaf: Color) -> ArrayMesh:
	var spec: Dictionary = TREES[key]
	var parts: Array = []
	for l in spec.limbs:
		var pts := PackedVector3Array(l[0])
		var radii := PackedFloat32Array()
		for i in pts.size():
			radii.append(lerpf(l[1], l[2], float(i) / (pts.size() - 1)))
		parts.append([MeshKit.tube(pts, radii, 6 if l[1] > 0.2 else 5 if l[1] > 0.09 else 4), Transform3D.IDENTITY, bark])
	var i := 0
	for c in spec.get("clumps", []):
		var at: Vector3 = c[0]
		var out := Vector3(at.x, 0, at.z)
		var b := Basis(Vector3.UP.cross(out).normalized(), minf(out.length() * 0.14, 0.4)) if out.length() > 0.05 else Basis.IDENTITY
		parts.append([MeshKit.lathe([[0.04, -0.7], [0.6, -0.56], [0.96, -0.18], [1.0, 0.25], [0.66, 0.78], [0.04, 1.0]], 7, 1.0, 0.9),
			Transform3D(b * Basis(Vector3.UP, i * 2.4) * Basis.from_scale(c[1] * Vector3(1, 1.22, 1)), at), leaf * float(c[2])])
		i += 1
	# A bonsai's pads: flat cushions of needles lying on the limbs' ends (the bare trees of the ash years, grown again).
	for c in spec.get("pads", []):
		parts.append([MeshKit.lathe([[0.04, -0.5], [0.7, -0.42], [1.0, -0.05], [0.8, 0.5], [0.4, 0.95], [0.03, 1.0]], 8, 1.0, 0.9),
			Transform3D(Basis(Vector3.UP, i * 1.7) * Basis.from_scale(c[1]), c[0]), leaf * (0.86 if i % 2 == 0 else 1.0)])
		i += 1
	for t in spec.get("tiers", []):
		var r: float = t[1]
		var tb := Basis(Vector3(1, 0, 0.3).normalized(), 0.13 * (1 if i % 2 == 0 else -1)) * Basis(Vector3.UP, deg_to_rad(t[3]))
		parts.append([MeshKit.lathe([[0.03, 1.0], [0.42, 0.42], [1.0, -0.26], [0.5, 0.06], [0.04, 0.2]], 5),
			Transform3D(tb * Basis.from_scale(Vector3(r, t[2], r * 0.9)), t[0]), leaf * (0.9 if i % 2 == 0 else 1.0)])
		i += 1
	var m := MeshKit.merge([parts], true)
	_trees[m] = true
	return m


## A crag: flat faces between rings of corners (split normals: every face one tone).
static func rock(key: String) -> ArrayMesh:
	var rings: Array = ROCKS[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	st.set_uv(Vector2.ZERO)
	var pts: Array = []
	for j in rings.size():
		var ring: Array = rings[j]
		var n: int = ring[2].size()
		var row := PackedVector3Array()
		for i in n:
			var a := TAU * (i + 0.37 * (j % 2)) / n
			row.append(Vector3(ring[1].x + cos(a) * ring[2][i], ring[0] + (0.12 * cos(a + 1.0) if j == rings.size() - 1 else 0.0), ring[1].y + sin(a) * ring[2][i]))
		pts.append(row)
	for j in pts.size() - 1:
		var lo: PackedVector3Array = pts[j]
		var hi: PackedVector3Array = pts[j + 1]
		for i in lo.size():
			var k := (i + 1) % lo.size()
			for v in [lo[i], lo[k], hi[i], lo[k], hi[k], hi[i]]:
				st.add_vertex(v)
	var top: PackedVector3Array = pts[-1]
	for i in range(1, top.size() - 1):
		for v in [top[0], top[i], top[i + 1]]:
			st.add_vertex(v)
	st.generate_normals()
	st.index()
	var arrays := st.commit_to_arrays()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	MeshKit._arrays[m] = arrays
	return m


## The ink line of a tree of the cel look, or null (any other mesh, look or the phone tier: the caller leaves it to Look._ink).
## Pushed along the normals, which are smooth on tubes and clumps, not from the mesh's origin: that line would sit on the
## top and far side of each clump only, and leave trunks bare.
static func tree_hull(m: Mesh) -> Material:
	if not _trees.has(m) or Look.lean():
		return null
	return Mats.shaded("celhull", {"width": 0.032, "far_k": 2.6}, "look|hull|tree")


# ---------------------------------------------------------------- street and yard props (Ballusbag, the cel look)

## The small things of a street, each a few boxes and lathes with their colours in the vertices, so that every prop of a
## chunk is ONE mesh and one draw under `baked_mat` (overworld_places.gd _add_props). A prop is [vertices, normals,
## colours, ink directions], triangle after triangle, standing on y 0 at its own origin. The ink direction (CUSTOM0, which
## Mats.CELHULL pushes along) points away from each box's or lathe's own middle: the line stays closed round every part.
static var _props := {}
const P_WOOD := Color("#33395A")
const P_DARK := Color("#181C33")
const P_BONE := Color("#E3DAC2")
const P_STONE := Color("#8593AE")
const P_RED := Color("#D23A2A")
const P_EMBER := Color("#FFB347")


static func _pbox(o: Array, at: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO, top := Color(0, 0, 0, 0)) -> void:
	var b := Basis.from_euler(rot * (PI / 180.0))
	for f in 6:
		var n := Vector3.ZERO
		n[f >> 1] = 1.0 if f & 1 else -1.0
		var u := Vector3.ZERO
		u[((f >> 1) + 1) % 3] = 1.0
		var v := n.cross(u)
		for c in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
			var p: Vector3 = n + u * c[0] + v * c[1]
			o[0].append(at + b * (p * size * 0.5))
			o[1].append(b * n)
			o[2].append(top if f == 3 and top.a > 0.0 else col)
			o[3].append(b * p.normalized())


## A lathe about `axis` through `at`: `prof` is [radius, height] from foot to top (end on radius 0 to close it), `cols` one colour a band.
static func _plathe(o: Array, at: Vector3, prof: Array, segs: int, cols: Array, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot * (PI / 180.0))
	var mid: float = (prof[0][1] + prof[-1][1]) * 0.5
	for i in prof.size() - 1:
		var r0: float = prof[i][0]
		var r1: float = prof[i + 1][0]
		var y0: float = prof[i][1]
		var y1: float = prof[i + 1][1]
		for j in segs:
			var d0 := Vector3(cos(TAU * j / segs), 0, sin(TAU * j / segs))
			var d1 := Vector3(cos(TAU * (j + 1) / segs), 0, sin(TAU * (j + 1) / segs))
			var q := [d0 * r0 + Vector3.UP * y0, d1 * r0 + Vector3.UP * y0, d0 * r1 + Vector3.UP * y1, d1 * r1 + Vector3.UP * y1]
			for e in [0, 1, 2, 1, 3, 2]:
				var p: Vector3 = q[e]
				var d: Vector3 = d0 if e % 2 == 0 else d1
				o[0].append(at + b * p)
				o[1].append(b * (d * (y1 - y0) + Vector3.UP * (r0 - r1)).normalized())
				o[2].append(cols[mini(i, cols.size() - 1)])
				o[3].append(b * (p - Vector3.UP * mid).normalized())


## Trade counters face local -Z, as in OverworldPlaces. Put the tall silhouette
## on one end so the trader and their name stay visible from the square.
static func _counter(o: Array, kind: String) -> void:
	var iron := Color("#2B3048")
	var oak := Color("#6B5648")
	var brass := Color("#D99E55")
	var cloth := P_RED if kind == "smith" else (Color("#7C2A2C") if kind == "task" else Color("#2C3557"))
	# Three boards, iron straps and a runner folded down the customer side.
	for i in 3:
		_pbox(o, Vector3(0, 1.035, (i - 1) * 0.34), Vector3(2.83, 0.09, 0.327), oak, Vector3.ZERO, Color("#967762"))
		_pbox(o, Vector3(0, 0.2 + i * 0.308, -0.46), Vector3(2.61, 0.28, 0.04), P_WOOD if i == 1 else oak)
	for x in [-1.17, 1.17]:
		_pbox(o, Vector3(x, 0.52, -0.49), Vector3(0.15, 0.96, 0.07), iron)
		for y in [0.18, 0.86]:
			_pbox(o, Vector3(x, y, -0.54), Vector3(0.065, 0.065, 0.025), brass)
	_pbox(o, Vector3(0, 1.09, 0), Vector3(1.13, 0.028, 1.06), cloth)
	_pbox(o, Vector3(0, 0.73, -0.52), Vector3(1.13, 0.75, 0.03), cloth)
	_pbox(o, Vector3(0, 0.42, -0.545), Vector3(1.13, 0.034, 0.016), brass)
	# A timber bracket, short chain links and a hanging trade sign.
	_pbox(o, Vector3(1.37, 1.69, 0.35), Vector3(0.15, 3.52, 0.17), oak)
	_pbox(o, Vector3(1.86, 3.28, 0.35), Vector3(1.39, 0.15, 0.18), P_WOOD)
	_pbox(o, Vector3(1.55, 3.07, 0.35), Vector3(0.1, 0.55, 0.11), P_WOOD, Vector3(0, 0, -45))
	for x in [1.81, 2.29]:
		_pbox(o, Vector3(x, 3.04, 0.35), Vector3(0.04, 0.4, 0.04), iron)
	_pbox(o, Vector3(2.05, 2.44, 0.35), Vector3(0.99, 1.0, 0.12), P_DARK)
	_pbox(o, Vector3(2.05, 2.44, 0.35), Vector3(0.89, 0.9, 0.155), cloth)
	var mark := func(x: float, y: float, w: float, h: float, a := 0.0, c := P_BONE) -> void:
		_pbox(o, Vector3(2.05 + x, 2.44 + y, 0.35), Vector3(w, h, 0.185), c, Vector3(0, 0, a))
	match kind:
		"smith":
			# Sword mark, steel and a smith's mallet on the bench.
			mark.call(0, -0.067, 0.12, 0.45)
			mark.call(0, -0.29, 0.085, 0.085, 45.0)
			mark.call(0, 0.15, 0.52, 0.065, 0.0, brass)
			mark.call(0, 0.25, 0.07, 0.17)
			for i in 3:
				_pbox(o, Vector3(-0.92, 1.15 + 0.126 * i, 0.0), Vector3(0.44, 0.125, 0.22), iron, Vector3(0, 7 * i, 0), P_STONE)
			_pbox(o, Vector3(0.43, 1.17, 0.0), Vector3(0.99, 0.09, 0.09), oak, Vector3(0, -21, 0))
			_pbox(o, Vector3(0.83, 1.23, 0.15), Vector3(0.25, 0.27, 0.48), iron, Vector3(0, -21, 0), P_STONE)
			_pbox(o, Vector3(-0.32, 1.15, -0.13), Vector3(0.65, 0.08, 0.14), P_EMBER, Vector3(0, -12, 0))
		"task":
			# Four strokes crossed by a fifth. Pinned contracts with wax seals.
			for i in 4:
				mark.call(-0.225 + 0.15 * i, 0, 0.061, 0.56, -4.0)
			mark.call(0, 0, 0.77, 0.07, -27.0, brass)
			for i in 3:
				var x := -0.78 + 0.75 * i
				_pbox(o, Vector3(x, 1.12, 0), Vector3(0.41, 0.055, 0.59), P_BONE, Vector3(0, i * 12 - 9, 0))
				_pbox(o, Vector3(x, 1.165, -0.16), Vector3(0.11, 0.035, 0.11), P_RED, Vector3(0, 32, 0))
				_pbox(o, Vector3(x, 0.72, -0.56), Vector3(0.35, 0.46, 0.026), P_BONE, Vector3(0, 0, 6 - 5 * i))
				for j in 3:
					_pbox(o, Vector3(x, 0.82 - 0.075 * j, -0.581), Vector3(0.21 - 0.03 * j, 0.02, 0.015), P_DARK)
		"store":
			# Balance scales above stacks of coins and stoppered bottles.
			mark.call(0, 0, 0.064, 0.60, 0.0, brass)
			mark.call(0, 0.17, 0.65, 0.06, 0.0, brass)
			mark.call(0, -0.29, 0.32, 0.055, 0.0, brass)
			for side in [-0.24, 0.24]:
				mark.call(side, 0.04, 0.04, 0.24)
				mark.call(side, -0.08, 0.23, 0.066, 0.0, brass)
				mark.call(side, -0.135, 0.14, 0.057, 0.0, brass)
			for i in 4:
				var base := Vector3(-0.97 + (i % 2) * 0.37, 1.08, -0.22 if i < 2 else 0.16)
				_plathe(o, base, [[0.1, 0], [0.14, 0.24], [0.055, 0.32], [0.055, 0.41], [0, 0.41]], 7, [P_WOOD, P_STONE, brass])
			for i in 3:
				var at := Vector3(0.42 + i * 0.24, 1.105, -0.07 + (i % 2) * 0.22)
				var h := 0.08 + 0.09 * i
				_plathe(o, at, [[0.116, 0], [0.116, h], [0, h]], 8, [brass, P_BONE])


## A round paper lantern hanging from `at` + 0.6: dark caps, a bellied shade.
static func _paper(o: Array, at: Vector3, r: float, shade: Color) -> void:
	_plathe(o, at, [[r * 0.5, 0.0], [r, r * 0.6], [r, r * 1.6], [r * 0.5, r * 2.2]], 7, [shade, shade.lerp(Color.WHITE, 0.18), shade])
	for y in [0.0, r * 2.2]:
		_plathe(o, at + Vector3.UP * y, [[0.0, -0.03], [r * 0.56, -0.03], [r * 0.56, 0.04], [0.0, 0.04]], 7, [P_DARK])
	_pbox(o, at + Vector3(0, r * 1.1 + 0.32, 0), Vector3(0.025, 0.64 - r * 0.6, 0.025), P_DARK)


static func prop(key: String) -> Array:
	if _props.has(key):
		return _props[key]
	var o := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector3Array()]
	var w := P_WOOD
	var dk := P_DARK
	match key:
		"smith", "task", "store":
			_counter(o, key)
		"buttress":
			# The dark shaft stays visible from town. Narrow spirit-lit cuts
			# between the ribs carry the colour of the beacon down to the gate.
			var black := Color("#0D0F1A")
			_pbox(o, Vector3(0, 42, 14.6), Vector3(3.1, 90, 4.0), black, Vector3(-2, 0, 0))
			_pbox(o, Vector3(0, 84, 14.1), Vector3(4.2, 4.0, 5.2), black)
			_plathe(o, Vector3(0, 86, 14.1), [[3.5,0.0],[1.9,5.0],[0.0,15.0]], 4, [black, black])
			for y in [18.0, 44.0, 70.0]:
				_pbox(o, Vector3(0, y, 18.2 - y * 0.035), Vector3(0.83, 17.0, 0.16), Color("#12866A"))
				_pbox(o, Vector3(0, y + 6.0, 18.4 - y * 0.035), Vector3(1.4, 1.4, 0.22), Mats.CEL_SPIRIT, Vector3(0,0,45))
				_pbox(o, Vector3(0, y - 10.0, 16.2 - y * 0.035), Vector3(4.1, 1.15, 4.8), black)
			_pbox(o, Vector3(0, 105, 14), Vector3(3.4, 17, 3.4), black, Vector3(14,0,0))
			_plathe(o, Vector3(0, 113, 16), [[2.4,0.0],[0.0,12.0]], 4, [black], Vector3(14,0,0))
		"sedge", "rye", "bracken", "cinders", "shale":
			# A blade is a tapered brush stroke. Root and tip have different
			# wind weights. Broken fans leave the ground marks between them.
			var stalk := key in ["sedge", "rye", "bracken"]
			var high := 1.22 if key == "sedge" else (0.58 if key == "rye" else 0.43)
			var shade := Color("#1F3A3A") if key != "cinders" else Color("#1D1740")
			for i in (19 if stalk else 10):
				var angle := 2.4 * i
				var side := Vector3(cos(angle), 0, sin(angle))
				var base := side * (0.11 + 0.055 * i) + Vector3.DOWN * 0.12
				var h := high * (0.65 + 0.34 * cos(3.8 * i))
				var span := Vector3(-side.z, 0.0, side.x) * (0.085 if stalk else 0.17)
				var tip := base + side * (0.15 if key == "sedge" else 0.34) + Vector3.UP * (h + 0.1)
				var light := Color("#C9C78A") if key == "rye" else Color("#7FA36A") if key == "sedge" else Color("#6F8F7A")
				if key == "cinders":
					light = Color("#3FE0B0") if i == 3 else dk
				var tint := light if i % 4 == 0 else shade if i % 2 else w
				_wedge(o, base - span, base + span, tip, tint, 0.85 if stalk else 0.0)
				if key == "sedge" and i % 4 == 0:
					_wedge(o, tip - span * 0.5, tip + span * 0.5, tip + Vector3.UP * 0.18, Color("#C9BFA2"), 0.9, 0.85)
		"hoist":
			# The Delf. A tilted derrick, pulley, suspended ore skip and ties.
			for s in [-1.0, 1.0]:
				_pbox(o, Vector3(0, 2.75, s * 0.55), Vector3(0.28, 5.75, 0.24), dk, Vector3(s * 10.0, 0, -5))
				_pbox(o, Vector3(0.8, 4.3, s * 0.18), Vector3(0.18, 3.6, 0.15), w, Vector3(0, 0, -37))
			_pbox(o, Vector3(0.82, 5.68, 0), Vector3(5.5, 0.27, 0.4), dk, Vector3(0, 0, 9), P_STONE)
			_pbox(o, Vector3(-1.2, 4.98, 0), Vector3(0.86, 0.72, 0.7), w)
			_plathe(o, Vector3(3.1, 6.12, -0.18), [[0.0, 0], [0.43, 0], [0.43, 0.36], [0.0, 0.36]], 9, [dk, w, dk], Vector3(90,0,0))
			_pbox(o, Vector3(3.4, 4.94, 0), Vector3(0.055, 2.35, 0.055), dk)
			for s in [-1.0, 1.0]:
				_pbox(o, Vector3(3.4 + s * 0.25, 3.54, 0), Vector3(0.05, 0.74, 0.05), dk, Vector3(0, 0, s * 42))
			_plathe(o, Vector3(3.4, 2.68, 0), [[0.0, 0], [0.39, 0], [0.62, 0.47], [0.63, 0.56], [0.0, 0.56]], 6, [dk, w, P_RED, dk])
			for y in [3.0, 3.25, 5.38]:
				_pbox(o, Vector3(0.1, y, 0), Vector3(0.64, 0.14, 0.81), P_BONE)
		"arch", "spire":
			# Kingsrubble. A chipped pier astride the existing wall hitbox.
			var stone := Color("#7C89A3")
			_pbox(o, Vector3(0, 2.5, 0), Vector3(1.39, 5.5, 1.3), stone, Vector3(0, 0, 2))
			for y in [1.4, 4.65, 5.06]:
				_pbox(o, Vector3(-0.08, y, 0), Vector3(1.76, 0.24, 1.6), w, Vector3.ZERO, P_BONE)
			for s in [-1.0, 1.0]:
				_pbox(o, Vector3(-0.04, 3.75, s * 0.67), Vector3(0.13, 1.55, 0.04), dk)
				_pbox(o, Vector3(-0.04, 4.0, s * 0.7), Vector3(0.52, 0.52, 0.07), P_RED, Vector3(0,0,45))
			if key == "arch":
				for i in 5:
					var a := (i + 0.5) * 0.26
					_pbox(o, Vector3(3.6 - 3.7 * cos(a), 5.1 + 3.7 * sin(a), 0), Vector3(1.06, 0.93, 1.1), stone if i % 2 else P_STONE, Vector3(0,0,-rad_to_deg(a)))
			else:
				_plathe(o, Vector3(-0.1, 5.1, 0), [[0.9, 0.0], [0.53, 0.6], [0.22, 2.52], [0.0, 2.6]], 4, [dk, stone, P_BONE])
		"waymark", "standard":
			var burnt := key == "standard"
			var x := 0.66 if not burnt else 0.0
			_pbox(o, Vector3(0, 2.62, 0), Vector3(0.21, 5.9, 0.19), dk, Vector3(0,0,2))
			_pbox(o, Vector3(x, 5.12, 0), Vector3(3.0, 0.2, 0.22), dk, Vector3(0,0,-3))
			if not burnt:
				# A waymark in the wood: a leaning post, a rope of paper charms, a lantern at the arm's end.
				_pbox(o, Vector3(0.46, 4.38, 0), Vector3(0.16, 1.92, 0.16), w, Vector3(0,0,-43))
				_paper(o, Vector3(1.9, 3.8, 0), 0.32, P_EMBER)
				for j in 4:
					_pbox(o, Vector3(0.62 + 0.27 * j, 4.6 - 0.1 * (j % 2), 0.13), Vector3(0.18, 0.8, 0.02), P_BONE, Vector3(0, 0, 4 - 3 * j))
					_pbox(o, Vector3(0.62 + 0.27 * j, 4.62 - 0.1 * (j % 2), 0.13), Vector3(0.05, 0.42, 0.035), P_RED if j == 1 else dk, Vector3(0, 0, 4 - 3 * j))
			else:
				for j in 6:
					var a := Vector3(-1.12 + j * 0.36, 5.1, 0.16)
					var d := Vector3(0.37, 0, 0)
					var fall := Vector3(0.26, -1.4 - fposmod(j * 0.74, 1.3), 0)
					var tone := Color("#8E2A2C") if j % 2 else P_RED
					_wedge(o, a, a + d, a + d + fall, tone, 1.0)
					_wedge(o, a + d + fall, a + fall * 0.81, a, tone, 0.0, 1.0)
				_pbox(o, Vector3(-0.2, 5.75, 0), Vector3(0.48, 0.48, 0.18), P_EMBER, Vector3(0, 0, 45))
		"mire":
			for i in 3:
				var x := float(i - 1) * 0.68
				_pbox(o, Vector3(x, 0.6, 0), Vector3(0.19, 1.72 + 0.43 * sin(i * 3.8), 0.18), dk, Vector3(0,0,6 - 9 * i))
				_pbox(o, Vector3(x, 1.02, 0), Vector3(0.23, 0.12, 0.22), P_BONE)
			_pbox(o, Vector3(0.18, 0.75, 0.1), Vector3(2.6, 0.2, 0.1), w, Vector3(0,0,-16))
			_pbox(o, Vector3(0.78, 1.55, 0), Vector3(0.27, 0.31, 0.24), P_RED)
			_pbox(o, Vector3(0.78, 1.72, 0), Vector3(0.35, 0.09, 0.34), dk)
		"barrel":
			_plathe(o, Vector3.ZERO, [[0.3, 0.0], [0.35, 0.2], [0.36, 0.28], [0.36, 0.62], [0.35, 0.7], [0.3, 0.9], [0.0, 0.9]], 8, [w, dk, w, dk, w, Color("#4A5278")])
		"crate":
			_pbox(o, Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), w, Vector3.ZERO, Color("#4A5278"))
			_pbox(o, Vector3(0, 0.4, 0.41), Vector3(1.0, 0.1, 0.04), dk, Vector3(0, 0, 45))
			_pbox(o, Vector3(0.41, 0.4, 0), Vector3(0.04, 0.1, 1.0), dk, Vector3(45, 0, 0))
		"sack":
			_plathe(o, Vector3.ZERO, [[0.2, 0.0], [0.3, 0.14], [0.27, 0.4], [0.09, 0.55], [0.15, 0.64], [0.0, 0.62]], 6, [P_BONE])
		"bench":
			_pbox(o, Vector3(0, 0.45, 0), Vector3(1.4, 0.08, 0.36), w)
			for sx in [-0.55, 0.55]:
				_pbox(o, Vector3(sx, 0.2, 0), Vector3(0.08, 0.42, 0.32), dk)
		"cart":
			_pbox(o, Vector3(0, 0.6, 0), Vector3(1.0, 0.1, 1.7), w, Vector3.ZERO, Color("#4A5278"))
			_pbox(o, Vector3(0, 0.8, -0.85), Vector3(1.0, 0.3, 0.06), w)
			for sx in [-1.0, 1.0]:
				_pbox(o, Vector3(0.5 * sx, 0.8, 0), Vector3(0.06, 0.3, 1.7), w)
				_pbox(o, Vector3(0.4 * sx, 0.6, 1.3), Vector3(0.06, 0.06, 1.0), dk)
				_pbox(o, Vector3(0.4 * sx, 0.28, 0.75), Vector3(0.06, 0.56, 0.06), dk)
				_plathe(o, Vector3(0.57 * sx - 0.04, 0.42, -0.15), [[0.0, 0.0], [0.42, 0.0], [0.42, 0.08], [0.0, 0.08]], 8, [dk, w, dk], Vector3(0, 0, -90))
		"lamp":
			_pbox(o, Vector3(0, 1.3, 0), Vector3(0.14, 2.6, 0.14), dk)
			_pbox(o, Vector3(0, 0.1, 0), Vector3(0.32, 0.2, 0.32), dk)
			_pbox(o, Vector3(0.25, 2.5, 0), Vector3(0.64, 0.08, 0.08), dk)
			_paper(o, Vector3(0.45, 1.85, 0), 0.21, P_EMBER)
		# A hanging sign: the origin is on the wall where the bracket is fixed, +z out into the street.
		"sign_red", "sign_bone":
			_pbox(o, Vector3(0, 0, 0.45), Vector3(0.06, 0.06, 0.9), dk)
			for z in [0.25, 0.8]:
				_pbox(o, Vector3(0, -0.1, z), Vector3(0.03, 0.2, 0.03), dk)
			_pbox(o, Vector3(0, -0.45, 0.53), Vector3(0.06, 0.52, 0.72), P_RED if key == "sign_red" else P_BONE)
		"fence":
			for i in 3:
				_pbox(o, Vector3(-1.1 + 1.1 * i, 0.5, 0), Vector3(0.1, 1.0 + 0.08 * (i % 2), 0.1), dk, Vector3(0, 0, 4.0 * (i - 1)))
			_pbox(o, Vector3(0, 0.78, 0), Vector3(2.4, 0.07, 0.05), w, Vector3(0, 0, 1.5))
			_pbox(o, Vector3(0, 0.42, 0), Vector3(2.4, 0.07, 0.05), w, Vector3(0, 0, -1.5))
		"wall":
			_pbox(o, Vector3(0, 0.33, 0), Vector3(2.4, 0.66, 0.42), P_STONE)
			for i in 3:
				_pbox(o, Vector3(-0.8 + 0.8 * i, 0.72, 0.02 * (i - 1)), Vector3(0.74 - 0.1 * (i % 2), 0.14 + 0.05 * (i % 2), 0.48), Color("#B4C0D6"), Vector3(0, 3.0 * (i - 1), 0))
		"well":
			_plathe(o, Vector3.ZERO, [[0.85, 0.0], [0.85, 0.7], [0.6, 0.7], [0.6, 0.25], [0.0, 0.25]], 8, [P_STONE, Color("#B4C0D6"), dk, Color("#0D0F1A")])
			for sx in [-0.72, 0.72]:
				_pbox(o, Vector3(sx, 1.0, 0), Vector3(0.1, 2.0, 0.1), dk)
			_pbox(o, Vector3(0, 1.82, 0), Vector3(1.7, 0.1, 0.1), dk)
			for sz in [-1.0, 1.0]:
				_pbox(o, Vector3(0, 2.12, 0.27 * sz), Vector3(1.9, 0.06, 0.7), w, Vector3(32.0 * sz, 0, 0))
			_plathe(o, Vector3(0.3, 0.7, 0.66), [[0.11, 0.0], [0.15, 0.26], [0.11, 0.26]], 6, [w, dk])
		"trough":
			_pbox(o, Vector3(0, 0.22, 0), Vector3(1.6, 0.1, 0.5), w)
			for sz in [-0.25, 0.25]:
				_pbox(o, Vector3(0, 0.42, sz), Vector3(1.7, 0.4, 0.06), w)
			for sx in [-0.8, 0.8]:
				_pbox(o, Vector3(sx, 0.42, 0), Vector3(0.06, 0.4, 0.5), w)
				_pbox(o, Vector3(sx * 0.75, 0.1, 0), Vector3(0.12, 0.2, 0.56), dk)
			_pbox(o, Vector3(0, 0.52, 0), Vector3(1.56, 0.02, 0.44), Color("#0D0F1A"))
		# A washing line 3 m long: the origin is the middle of the rope, the ends on two walls.
		"line":
			for sx in [-1.0, 1.0]:
				_pbox(o, Vector3(0.75 * sx, -0.075, 0), Vector3(1.51, 0.03, 0.03), dk, Vector3(0, 0, 5.7 * sx))
			var cloths := [[-1.05, 0.5, 0.62, P_BONE], [-0.45, 0.42, 0.48, P_RED], [0.25, 0.7, 0.44, P_BONE], [0.98, 0.38, 0.66, P_RED]]
			for c in cloths:
				_pbox(o, Vector3(c[0], -0.17 + absf(c[0]) * 0.1 - c[2] * 0.5, 0), Vector3(c[1], c[2], 0.03), c[3], Vector3(0, 0, -5.7 * signf(c[0])))
		# A stone lantern, lit.
		"toro":
			_pbox(o, Vector3(0, 0.08, 0), Vector3(0.62, 0.16, 0.62), P_STONE)
			_plathe(o, Vector3(0, 0.16, 0), [[0.17, 0.0], [0.12, 0.3], [0.15, 0.62]], 6, [P_STONE])
			_pbox(o, Vector3(0, 0.83, 0), Vector3(0.52, 0.12, 0.52), P_STONE)
			_pbox(o, Vector3(0, 1.04, 0), Vector3(0.3, 0.32, 0.3), P_EMBER)
			for c in 4:
				_pbox(o, Vector3(0.17 * (1 if c % 2 else -1), 1.04, 0.17 * (1 if c > 1 else -1)), Vector3(0.07, 0.32, 0.07), dk)
			_plathe(o, Vector3(0, 1.2, 0), [[0.44, 0.04], [0.3, 0.1], [0.1, 0.3], [0.0, 0.42]], 4, [P_STONE, Color("#B4C0D6")], Vector3(0, 45, 0))
		# A post of paper charms: a rope and four strips, each with a brushed mark.
		"charm":
			_pbox(o, Vector3(0, 0.75, 0), Vector3(0.12, 1.5, 0.12), dk, Vector3(0, 0, -4))
			_pbox(o, Vector3(0.05, 1.42, 0), Vector3(0.9, 0.09, 0.1), dk, Vector3(0, 0, -4))
			for c in 3:
				_pbox(o, Vector3(-0.28 + 0.3 * c, 1.12 - 0.03 * (c % 2), 0.02), Vector3(0.17, 0.5, 0.02), P_BONE, Vector3(0, 0, 5 - 5 * c))
				_pbox(o, Vector3(-0.28 + 0.3 * c, 1.14 - 0.03 * (c % 2), 0.02), Vector3(0.05, 0.26, 0.03), P_RED if c == 1 else dk, Vector3(0, 0, 5 - 5 * c))
		# Paper lanterns on a rope 8 m long between two poles that stand at its ends.
		"lanterns":
			for sx in [-1.0, 1.0]:
				_pbox(o, Vector3(4.0 * sx, 2.1, 0), Vector3(0.14, 4.2, 0.14), dk)
				_pbox(o, Vector3(4.0 * sx, 0.12, 0), Vector3(0.34, 0.24, 0.34), dk)
			for c in 8:
				var x0 := -4.0 + c
				var y0 := 3.5 + 0.035 * x0 * x0
				var y1 := 3.5 + 0.035 * (x0 + 1.0) * (x0 + 1.0)
				_pbox(o, Vector3(x0 + 0.5, (y0 + y1) * 0.5, 0), Vector3(1.03, 0.035, 0.035), dk, Vector3(0, 0, rad_to_deg(atan(y1 - y0))))
			for c in 5:
				var lx := -2.8 + 1.4 * c
				_paper(o, Vector3(lx, 3.5 + 0.035 * lx * lx - 0.62, 0), 0.2 + 0.04 * (c % 2), P_RED if c % 2 else P_EMBER)
		# A mooring post with its coil of rope.
		"post":
			_plathe(o, Vector3.ZERO, [[0.16, 0.0], [0.14, 0.7], [0.2, 0.74], [0.2, 0.86], [0.0, 0.9]], 6, [dk])
			_plathe(o, Vector3(0.36, 0, 0.2), [[0.1, 0.0], [0.3, 0.0], [0.3, 0.1], [0.1, 0.1]], 7, [P_BONE])
	_props[key] = o
	return o


static func _wedge(o: Array, a: Vector3, b: Vector3, c: Vector3, tint: Color, bend: float, root := 0.0) -> void:
	var n := (b - a).cross(c - a).normalized()
	for p in [a, b, c]:
		o[0].append(p)
		o[1].append(n)
		o[2].append(Color(tint, 1.0 - (bend if p == c else root)))
		o[3].append(Vector3.ZERO)


# Ground strokes and silhouettes share a single opaque draw per occupied chunk.
# Vertex alpha stores wind weight only. No transparency, shadow pass or per-frame script.
const VERGE := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 tint;
void vertex() {
	float phase = VERTEX.x * 0.53 + VERTEX.z * 0.32;
	float wave = sin(phase + TIME * 1.9) + 0.42 * sin(phase * 1.71 + TIME * 3.2);
	VERTEX.xz += vec2(0.10, 0.055) * wave * (1.0 - COLOR.a);
	float lit = dot(MODELVIEW_NORMAL_MATRIX * NORMAL, vec3(-0.48, 0.66, 0.56));
	tint = COLOR.rgb * mix(vec3(0.52, 0.53, 0.58), vec3(1.0), step(0.15, lit));
}
void fragment() {
	ALBEDO = tint;
}
"""


static func _put(list: Array, key: String, p: Vector2, spin: float, s: float) -> void:
	list.append([key, Transform3D(Basis(Vector3.UP, spin).scaled(Vector3.ONE * s), Vector3(p.x, Land.height(p.x, p.y), p.y))])


# Piggyback on the land's five rows of screened sites. Never consume the spawn
# RNG. The tall structures share the footprint of rock, stump or wall obstacles.
static func accent(job: Dictionary, b: String, kind: String, p: Vector2, spin: float, s: float) -> void:
	if not job.has("marks"):
		job.marks = []
	var list: Array = job.marks
	var n := int(spin * 1037.0)
	var v := Vector2.from_angle(spin)
	var detail := ""
	match b:
		"meadow", "dale":
			detail = "rye"
			if kind == "rock" or (kind == "tree" and n % 2 == 0):
				_put(list, "fence", p + v * 1.35, -spin, s)
		"forest":
			detail = "bracken"
			if kind == "tree" and n % 7 == 1:
				_put(list, "waymark", p, spin, s)
		"marsh":
			detail = "sedge"
			if kind == "dead":
				_put(list, "mire", p, spin, s)
		"quarry":
			detail = "shale"
			if kind == "rock" and n % 4 == 0:
				_put(list, "hoist", p, spin, s)
		"ruins":
			detail = "shale"
			if kind == "wall":
				_put(list, "arch" if n % 3 else "spire", p, spin, s)
		"moor":
			detail = "shale" if kind == "rock" else "sedge"
		"ashlands":
			detail = "cinders"
			if kind == "rock" and n % 2 == 0:
				_put(list, "standard", p, spin, s)
	if detail == "" or kind in ["herb", "tnode", "rnode", "chest", "foe", "beast"]:
		return
	# Sweeps broken by open passages. Tight to the anchor on road verges.
	var count := 1 + n % 3 if b in ["meadow", "dale", "moor", "marsh", "forest"] else 1
	for i in count:
		var at := p + v.rotated(2.18 * i) * (0.6 + i * 0.52)
		_put(list, detail, at, spin + float(i), s * (1.22 - 0.18 * i))


static func finish(job: Dictionary) -> void:
	var list: Array = job.get("marks", [])
	if list.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = props_mesh(list)
	mi.material_override = Mats.shaded("verge", {}, "kit|verge")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 76.0
	job.root.add_child(mi)
	job.chunk.verge = mi


static func spire(world: Node3D, base: Vector3) -> void:
	var ribs := []
	for i in 8:
		ribs.append(["buttress", Transform3D(Basis(Vector3.UP, i * TAU / 8.0), base)])
	var mi := MeshInstance3D.new()
	mi.mesh = props_mesh(ribs)
	mi.material_override = Mats.std({"vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true,
			"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "disable_fog": true}, "kit|spire")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)


## One mesh of props: `list` is [key, Transform3D] each.
static func props_mesh(list: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var d := PackedVector3Array()
	for it in list:
		var a: Array = prop(it[0])
		var xf: Transform3D = it[1]
		var turn := Transform3D(xf.basis.orthonormalized(), Vector3.ZERO)
		v.append_array(xf * (a[0] as PackedVector3Array))
		n.append_array(turn * (a[1] as PackedVector3Array))
		c.append_array(a[2])
		d.append_array(turn * (a[3] as PackedVector3Array))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_CUSTOM0] = d.to_byte_array().to_float32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


## Ballusbag's street and yard props: [kind, x, z, turn in degrees, height over the ground, scale], the last two optional.
## Kinds are `prop`'s. They stand against walls and behind stalls, clear of the roads, doors, places and the walkers' loops
## (overworld_places.gd WALK_LOOPS), and block nothing (no obstacle). A sign and a washing line hang at their height; a
## mooring post's is the quay's own. The list was laid out and checked against the town's plan offline.
const PROPS := [
	["barrel", 10.55, -6.7, 270], ["barrel", 10.5, -7.45, 310], ["bench", 10.68, -3.85, 270], ["sack", 25.81, 11.58, 198], ["sack", 26.25, 11.34, 268],
	["barrel", 26.89, 11.19, 198], ["crate", 33.92, 8.91, 206], ["crate", 33.94, 8.9, 228, 0.8, 0.62], ["sack", 34.76, 8.73, 198],
	["barrel", 33.05, 22.25, 270], ["barrel", 33, 21.5, 310], ["bench", 33.18, 25.05, 270], ["sack", -29.6, 25.95, 90], ["sack", -29.5, 26.45, 160],
	["barrel", -29.55, 27.1, 90], ["barrel", -31.5, 8.95, 0], ["barrel", -32.25, 9, 40], ["sack", -17.28, 45.29, 60], ["sack", -17.45, 45.77, 130],
	["barrel", -17.82, 46.31, 60], ["barrel", 3.55, 5, 270], ["barrel", 3.5, 4.25, 310], ["bench", 3.68, 8.55, 270], ["sack", 35.6, 32.55, 270],
	["sack", 35.5, 32.05, 340], ["barrel", 35.55, 31.4, 270], ["barrel", -3.55, -17.25, 90], ["sack", 15.38, 46.36, 101], ["sack", 15.58, 46.83, 171],
	["barrel", 15.66, 47.48, 101], ["barrel", 3.55, -17, 270], ["barrel", 3.5, -17.75, 310], ["sack", -10.1, -6.05, 90], ["sack", -10, -5.55, 160],
	["sign_red", 10.98, -4.43, 270, 3.05], ["sign_bone", -10.48, -4.83, 90, 3.05], ["sign_bone", 3.98, 7.47, 270, 3.05],
	["sign_red", 31.56, 10.16, 198, 3.05], ["sign_bone", -3.98, -16.62, 90, 3.05], ["sign_bone", -29.98, 32.39, 90, 3.05],
	["sign_bone", 15.33, 48.04, 101, 3.05], ["barrel", -21.74, 0.12, 52], ["crate", -22.22, 0.83, 64], ["bench", -24.71, 3.77, 52],
	["fence", -20.76, -1.9, 52], ["fence", -20.98, -3.58, 142], ["fence", -22.88, -5.04, 142], ["sack", -22.59, -2.8, 72], ["crate", -23.56, -3.67, 77],
	["sack", 25.28, 2.41, 310], ["sack", 24.88, 2.09, 0], ["bench", 22.04, -1.53, 310], ["barrel", 21.36, -2.14, 310], ["fence", 26.75, 3.53, 310],
	["fence", 28.44, 3.67, 40], ["fence", 30.27, 2.12, 40], ["sack", 28.01, 1.93, 330], ["crate", 29.07, 1.17, 335], ["barrel", 25.94, 31.28, 252],
	["crate", 26.16, 30.46, 264], ["bench", 27.55, 26.86, 252], ["sack", -28.78, 35.7, 124], ["sack", -28.42, 36.06, 174],
	["bench", -26.02, 39.99, 124], ["fence", -24.9, 42.25, 124], ["fence", -25.23, 43.91, 214], ["fence", -27.23, 45.24, 214],
	["sack", -26.78, 43.02, 144], ["crate", -27.81, 43.83, 149], ["barrel", -3.4, 50.48, 178], ["crate", -2.55, 50.45, 190], ["bench", 1.3, 50.75, 178],
	["fence", -5.61, 50.86, 178], ["fence", -6.84, 52.03, 268], ["fence", -6.92, 54.43, 268], ["sack", -5.27, 52.87, 198], ["crate", -5.41, 54.17, 203],
	["bench", 24.69, 48.03, 218], ["barrel", 25.32, 47.37, 218], ["barrel", -30.55, 17.5, 90], ["crate", -30.5, 18.35, 102],
	["bench", -30.68, 22.2, 90], ["sack", 4.48, 56.25, 192], ["sack", 4.95, 56.05, 242], ["bench", 9.49, 55.31, 192], ["fence", 2.79, 57.01, 192],
	["fence", 1.86, 58.42, 282], ["fence", 2.34, 60.77, 282], ["sack", 3.59, 58.88, 212], ["crate", 3.75, 60.18, 217], ["well", 13.6, 1.35, 20],
	["trough", -33.6, 9, 0], ["cart", -9.1, -9.7, 200], ["cart", 23.4, 90.3, 95], ["barrel", -8.45, -2.9, 0], ["crate", -8.5, -1.3, 10],
	["sack", -8.4, -0.6, 0], ["barrel", 8.45, -1.1, 0], ["barrel", 8.5, -1.85, 30], ["crate", 8.5, -10.9, 352], ["sack", 8.4, -9.9, 0],
	["sack", 8.6, -9.3, 60], ["lamp", 3.55, 1.05, 180], ["lamp", -10.05, 0.95, 0], ["lamp", 10.55, -10, 180], ["lamp", 3.6, -16.1, 180],
	["lamp", 2.7, -22.6, 180], ["lamp", 24.9, 11.75, 107], ["lamp", 33.05, 19.1, 180], ["lamp", -29.55, 25.05, 0], ["lamp", 14.55, 45.45, 0],
	["lamp", -16.7, 44.3, 0], ["lamp", 14.6, 89.2, 90], ["lamp", 25.9, 90.9, 90], ["lamp", 38.6, 89, 90], ["toro", 18.6, -9.9, 8],
	["toro", 20.2, -10.2, 354], ["charm", 21.9, -9.7, 12], ["toro", 19.4, -7.9, 350], ["charm", 21.1, -7.6, 4], ["toro", 23, -9, 15],
	["toro", 22.9, -7.2, 356], ["wall", 19, -6.1, 2], ["wall", 21.5, -6.15, 357], ["wall", 24.5, -10.3, 92], ["barrel", 3.6, -17.3, 0],
	["crate", -3.5, -17.2, 5], ["sack", 8.95, 3.2, 0], ["sack", 9, 3.75, 40], ["crate", 9, 8.6, 10], ["barrel", 8.95, 7.8, 0],
	["line", -32.4, 24.5, 90, 2.7, 0.67], ["line", -34.6, 24.5, 90, 2.9, 0.67], ["line", 37.6, 27.5, 90, 2.8], ["barrel", 16.9, 91, 0],
	["barrel", 17.6, 90.85, 20], ["crate", 21.3, 90.9, 5], ["crate", 21.35, 90.9, 40, 0.8, 0.62], ["sack", 22.2, 91, 0], ["sack", 29.3, 91, 30],
	["barrel", 33.4, 90.95, 0], ["crate", 34.3, 90.9, 350], ["sack", 34.2, 90.2, 80], ["post", 15.6, 81.9, 0, 1.1], ["post", 21.6, 81.9, 120, 1.1],
	["post", 28.1, 81.9, 200, 1.1], ["post", 37.4, 81.9, 60, 1.1],
	["lanterns", 0, -9.9, 0], ["lanterns", 0, -20.5, 0], ["lanterns", 0, 2.6, 0], ["lanterns", 26, 90.4, 0],
]


## The props as ONE mesh for the town and one for the wharf (south of z 70), under the baked-colour material: a draw, its
## ink line and its shadow each, however many props. A mesh is built with the chunk `rect` that holds the town's middle
## (the wharf's), which is loaded from anywhere a prop can be made out. The line is thinner than a building's and runs
## along each part's own directions.
static func add_props(root: Node3D, rect: Rect2) -> void:
	for wharf in [false, true]:
		if not rect.has_point(Land.WHARF if wharf else Land.VILLAGE):
			continue
		var list: Array = []
		if not wharf:
			# Fold the three counters into the existing town mesh and ink pass.
			for pl in Land.PLACES:
				if pl.type in ["smith", "task", "store"]:
					var p: Vector2 = pl.pos
					var toward := (Land.VILLAGE - p).normalized()
					var mid := p + toward * 1.2
					var facing := Basis(Vector3.UP, atan2(-toward.x, -toward.y))
					list.append([pl.type, Transform3D(facing, Vector3(mid.x, Land.walk_height(p.x, p.y), mid.y))])
		for p in PROPS:
			var at := Vector2(p[1], p[2])
			if (at.y > 70.0) != wharf:
				continue
			var s: float = p[5] if p.size() > 5 else 1.0
			var y: float = p[4] if p[0] == "post" else Land.height(at.x, at.y) + (float(p[4]) if p.size() > 4 else 0.0)
			var b := Basis(Vector3.UP, deg_to_rad(p[3])) * Basis.from_scale(Vector3(s, 1, 1) if p[0] == "line" else Vector3.ONE * s)
			list.append([p[0], Transform3D(b, Vector3(at.x, y, at.y))])
		var mi := MeshInstance3D.new()
		mi.mesh = props_mesh(list)
		mi.material_override = Mats.std({"albedo_color": Color.WHITE, "roughness": 0.9, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true}, "kit|baked")
		mi.material_overlay = Mats.shaded("celhull", {"width": 0.03, "far_k": 4.0}, "look|hull|props")
		root.add_child(mi)

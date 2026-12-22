extends RefCounted

## What home building (overworld_build.gd) and War's forts (war_fort.gd) share: the 4 m grid, where a piece sits on it,
## the ground rules, the boxes of the common pieces and the batching of boxes into one MultiMesh per material.
## A place is [a, b, c]: a cell (a, b), an edge (c = 0 along x at z = 4b, 1 along z at x = 4a) or a prop's metre.

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const CELL := 4.0


static func centre(kind: String, a: float, b: float, c: int) -> Vector2:
	match kind:
		"prop":
			return Vector2(a, b)
		"edge":
			return Vector2(a * CELL + CELL * 0.5, b * CELL) if c == 0 else Vector2(a * CELL, b * CELL + CELL * 0.5)
	return Vector2((a + 0.5) * CELL, (b + 0.5) * CELL)


## Points under a piece, for the rules and the ground height.
static func foot(kind: String, c: Vector2, turned: bool) -> Array:
	match kind:
		"prop":
			return [c]
		"edge":
			var along := Vector2(0, 1.9) if turned else Vector2(1.9, 0)
			return [c - along, c, c + along]
	return [c, c + Vector2(-1.9, -1.9), c + Vector2(1.9, -1.9), c + Vector2(-1.9, 1.9), c + Vector2(1.9, 1.9)]


## (lowest, highest) ground under the points.
static func heights(pts: Array) -> Vector2:
	var lo := INF
	var hi := -INF
	for o: Vector2 in pts:
		var h := Land.height(o.x, o.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return Vector2(lo, hi)


## "" when the land lets something be built on the point, else why not.
static func ground_why(o: Vector2) -> String:
	if not Land.in_bounds(o.x, o.y) or Land.is_water(o.x, o.y) or Land.on_bridge(o.x, o.y):
		return "Not on water or off the land"
	if o.distance_to(Land.VILLAGE) < Land.WALL_R + 6.0:
		return "Ballusbag's land is not yours to build on"
	if o.distance_to(Land.TOWER) < 40.0:
		return "Too near the Ashgrave"
	if Land.road_dist(o.x, o.y) < 2.5:
		return "Keep the road clear"
	for pl in Land.PLACES:
		if o.distance_to(pl.pos) < float(pl.r) + 3.0:
			return "Too near %s" % pl.label
	return ""


## The grid place [a, b, c] a piece of this kind would take at the spot t in front of a hero turned by yaw.
static func target(kind: String, t: Vector3, yaw: float) -> Array:
	if kind == "prop":
		return [roundi(t.x), roundi(t.z), posmod(roundi(yaw / (PI * 0.5)) + 2, 4)]
	var cx := floori(t.x / CELL)
	var cz := floori(t.z / CELL)
	if kind == "edge":
		var lx := t.x - cx * CELL
		var lz := t.z - cz * CELL
		var best := minf(minf(lz, CELL - lz), minf(lx, CELL - lx))
		if best == lz:
			return [cx, cz, 0]
		elif best == CELL - lz:
			return [cx, cz + 1, 0]
		elif best == lx:
			return [cx, cz, 1]
		return [cx + 1, cz, 1]
	return [cx, cz, 0]


## One box: [material key, Transform3D of the unit block].
static func box(mat: String, at: Vector3, size: Vector3, yaw := 0.0, tilt := 0.0) -> Array:
	return [mat, Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(size), at)]


## A wall along an edge: c its centre, b where it stands, lo the lowest ground under it (it is buried down to there).
static func wall_boxes(mat: String, c: Vector2, b: float, lo: float, thick: float, turned: bool, tall := 3.0) -> Array:
	var bury := b - (lo - 0.3)
	return [box(mat, Vector3(c.x, b - bury + (tall + bury) * 0.5, c.y), Vector3(CELL + 0.3, tall + bury, thick), PI * 0.5 if turned else 0.0)]


## A doorway along an edge: two posts and a lintel.
static func door_boxes(mat: String, c: Vector2, b: float, lo: float, turned: bool) -> Array:
	var out: Array = []
	var bury := b - (lo - 0.3)
	var yaw := PI * 0.5 if turned else 0.0
	for side: float in [-1.0, 1.0]:
		var off := Vector2(0, side * 1.4) if turned else Vector2(side * 1.4, 0)
		out.append(box(mat, Vector3(c.x + off.x, b - bury + (3.0 + bury) * 0.5, c.y + off.y), Vector3(1.5, 3.0 + bury, 0.3), yaw))
	out.append(box(mat, Vector3(c.x, b + 2.7, c.y), Vector3(CELL + 0.3, 0.6, 0.3), yaw))
	return out


## A banner: a pole and its cloth, turned by quarter turns.
static func banner_boxes(cloth: String, c: Vector2, b: float, quarter: int) -> Array:
	return [box("wood", Vector3(c.x, b + 1.8, c.y), Vector3(0.15, 3.6, 0.15)),
		box(cloth, Vector3(c.x, b + 2.7, c.y), Vector3(0.05, 1.5, 0.9), quarter * PI * 0.5)]


## A workbench.
static func bench_boxes(c: Vector2, b: float, quarter: int) -> Array:
	var r := quarter * PI * 0.5
	var out: Array = [box("plank", Vector3(c.x, b + 0.85, c.y), Vector3(2.0, 0.15, 0.9), r)]
	for sx: float in [-0.85, 0.85]:
		var leg := Vector2(sx, 0).rotated(-r)
		out.append(box("wood", Vector3(c.x + leg.x, b + 0.4, c.y + leg.y), Vector3(0.15, 0.8, 0.8), r))
	return out


static func mat(key: String) -> Material:
	match key:
		"plank": return Kit.mat("plank", Color("#6B5236"))
		"wallstone": return Kit.mat("wallstone", Color("#6E6A62"))
		"thatch": return Kit.mat("thatch", Color(0.4, 0.22, 0.14))
		"cloth_red": return Kit.mat("cloth_red", Color("#8E2A22"))
		"fire": return Kit.mat("fire", Color(1.0, 0.55, 0.15), 0.5, 4.0)
		"iron": return Kit.mat("fort_iron", Color(0.27, 0.29, 0.33), 0.5)
		"cloth_own": return Kit.mat("cloth_own", Color("#2F6B4A"))
		"dark": return Kit.mat("fort_dark", Color(0.12, 0.09, 0.07))
	return Kit.mat("wood", Color(0.34, 0.22, 0.12))


## One MultiMesh per material under root, from boxes ([material key, Transform3D] each).
static func batch(root: Node3D, all_boxes: Array) -> void:
	var groups := {}
	for bx: Array in all_boxes:
		if not groups.has(bx[0]):
			groups[bx[0]] = []
		groups[bx[0]].append(bx[1])
	for key: String in groups:
		var xfs: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Kit.mesh("block")
		mm.instance_count = xfs.size()
		for j in xfs.size():
			mm.set_instance_transform(j, xfs[j])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat(key)
		root.add_child(mmi)


## The see-through piece where PLACE would put it: green when it may go there, red when not.
static func ghost(parent: Node, ghost_boxes: Array, ok: bool) -> Node3D:
	var m: Material = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
		"albedo_color": Color(0.5, 1.0, 0.55, 0.45) if ok else Color(1.0, 0.35, 0.3, 0.45)})
	var node := Node3D.new()
	parent.add_child(node)
	for bx: Array in ghost_boxes:
		var mi := MeshInstance3D.new()
		mi.mesh = Kit.mesh("block")
		mi.transform = bx[1]
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	return node

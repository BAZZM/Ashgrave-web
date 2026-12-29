extends RefCounted
## What is drawn over the land's picture (land_map.gd) when the full map is open: what people built, and little brushed
## signs of what grows. Two kept meshes, in metres. In the east's pack and loaded by world_hud_map.gd on first use, so that
## a phone that never opens the map does not pay for it.

const LandMap := preload("res://scripts/land_map.gd")

static var _signs: ArrayMesh
static var _built: ArrayMesh


## Little brushed signs of what grows or stands where: one mesh, in metres.
static func signs() -> ArrayMesh:
	if _signs != null:
		return _signs
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var b := LandMap.bounds().grow(-14.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	var y := b.position.y
	while y < b.end.y:
		var x := b.position.x + rng.randf() * 8.0
		while x < b.end.x:
			var p := Vector2(x + rng.randf_range(-4.0, 4.0), y + rng.randf_range(-4.0, 4.0))
			x += 15.0
			var kind: Array = GROWS.get(Land.biome(p.x, p.y), GROWS.meadow)
			if rng.randf() > float(kind[0]) or not _bare(p):
				continue
			var k := rng.randf_range(0.85, 1.2)
			for line: Array in kind[1 + rng.randi() % (kind.size() - 1)]:
				for i in line.size() / 2 - 1:
					var from := Vector2(line[i * 2], line[i * 2 + 1]) * k + p
					var to := Vector2(line[i * 2 + 2], line[i * 2 + 3]) * k + p
					var side := (to - from).normalized().orthogonal() * 0.42
					for q: Vector2 in [from + side, to + side * 0.5, to - side * 0.5, from + side, to - side * 0.5, from - side]:
						v.append(q)
						c.append(Color(LandMap.INK, 0.5))
		y += 13.0
	_signs = _mesh(v, c)
	return _signs


static func _mesh(v: PackedVector2Array, c: PackedColorArray) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## What people built, with clean edges for a close look: roads, decks, the town wall and roofs. One mesh, in metres.
static func built() -> ArrayMesh:
	if _built != null:
		return _built
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var fan := func(pts: Array, col: Color) -> void:
		for i in range(1, pts.size() - 1):
			v.append_array([pts[0], pts[i], pts[i + 1]])
			c.append_array([col, col, col])
	for coat: Array in [[2.9, LandMap.ROAD.lerp(LandMap.INK, 0.45)], [2.35, LandMap.ROAD]]:
		for road: Array in Land.ROADS:
			for i in road.size():
				var from: Vector2 = road[i]
				var disc: Array = []
				for k in 12:
					disc.append(from + Vector2.from_angle(TAU * k / 12.0) * float(coat[0]))
				fan.call(disc, coat[1])
				if i + 1 < road.size():
					var side: Vector2 = (road[i + 1] - from).normalized().orthogonal() * float(coat[0])
					fan.call([from + side, road[i + 1] + side, road[i + 1] - side, from - side], coat[1])
	for r: Rect2 in Land.BRIDGES:
		for coat: Array in [[0.5, LandMap.INK], [0.0, LandMap.WOOD]]:
			var q := r.grow(coat[0])
			fan.call([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)], coat[1])
	for coat: Array in [[0.7, LandMap.INK], [0.0, LandMap.WOOD]]:  # the jetty at the quay
		var q := Rect2(Land.SHIP.x - 66.0, Land.QUAY.y - 2.2, 24.0, 4.4).grow(coat[0])
		fan.call([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)], coat[1])
	for i in 120:
		var a0 := TAU * i / 120.0
		var gap := Land.GATES.any(func(g: float) -> bool: return absf(angle_difference(a0 + TAU / 240.0, g)) < Land.GATE_HALF)
		if not gap:
			var d0 := Vector2.from_angle(a0)
			var d1 := Vector2.from_angle(a0 + TAU / 120.0)
			var o := Land.VILLAGE
			fan.call([o + d0 * (Land.WALL_R - 1.1), o + d0 * (Land.WALL_R + 1.1), o + d1 * (Land.WALL_R + 1.1), o + d1 * (Land.WALL_R - 1.1)], LandMap.INK)
	for r: Array in LandMap.roofs():
		var ax := Vector2(r[2], -r[3])
		var az := Vector2(r[3], r[2])
		var o := Vector2(r[0], r[1])
		for coat: Array in [[0.6, LandMap.INK, -1.0], [0.0, LandMap.ROOF, -1.0], [0.0, LandMap.ROOF.darkened(0.22), 0.0]]:
			# The last coat is the slope in shade: half the roof, from its ridge.
			var x: Vector2 = ax * (float(r[4]) + float(coat[0]))
			var z: float = float(r[5]) + float(coat[0])
			fan.call([o - x + az * z * float(coat[2]), o + x + az * z * float(coat[2]), o + x + az * z, o - x + az * z], coat[1])
	# The Tarn, and the Cow and Calf: great stones, each a rough ring, the higher ledges paler.
	for coat: Array in [[0.7, LandMap.INK], [0.0, LandMap.WATER]]:
		var pool: Array = []
		for i in 16:
			var d := Vector2(cos(TAU * i / 16.0) * (LandMap.Toff.TARN_L + coat[0]), sin(TAU * i / 16.0) * (LandMap.Toff.TARN_W + coat[0]))
			pool.append(LandMap.Toff.TARN + LandMap.Toff.TARN_DIR * d.x + LandMap.Toff.TARN_DIR.orthogonal() * d.y)
		fan.call(pool, coat[1])
	for r: Array in LandMap.Toff.COW + LandMap.Toff.CALF:
		for coat: Array in [[0.7, LandMap.INK], [0.0, LandMap.ROOF.lerp(LandMap.PAPER, 0.15 + 0.035 * float(r[4]))]]:
			var ring: Array = []
			for i in 9:
				var d := Vector2.from_angle(TAU * i / 9.0 + 0.3) * (1.06 + 0.1 * sin(i * 4.1 + r[0]))
				ring.append(Vector2(r[0], r[1]) + d * (Vector2(r[2], r[3]) * 0.5 + Vector2.ONE * float(coat[0])))
			fan.call(ring, coat[1])
	_built = _mesh(v, c)
	return _built


## By region: how often a sign stands, then the signs, each a list of strokes in metres.
const GROWS := {
	"meadow": [0.22, [[-3, 1, -2, -2], [0, 1, 0, -3], [3, 1, 2, -2]]],
	"village": [0.0, []],
	"forest": [0.85, [[0, 3, 0, -5], [-3, 1, 0, -2.5, 3, 1], [-2.2, -1.5, 0, -5, 2.2, -1.5]], [[0, 3, 0.6, -1], [-3.4, -1.5, -1, -4, 2, -4, 3.8, -1.2, -3.4, -1.5]]],
	"marsh": [0.5, [[-2.4, 2, -2.8, -3], [0, 2, 0.2, -4.4], [2.2, 2, 2.9, -2.6], [-4, 2.4, 4, 2.4]]],
	"quarry": [0.42, [[-4.6, 2.4, -1, -4, 1.2, -1, 2.4, -2.6, 5, 2.4], [-1, -4, 0, 1.4]]],
	"ruins": [0.42, [[-2.4, 3, -2.4, -4], [1.6, 3, 1.6, -1.6], [-3.6, 3, 3.4, 3], [-3.6, -4, -1.2, -4]]],
	"ashlands": [0.42, [[0, 3, -0.2, -1, -2.6, -4], [-0.2, -1, 2.2, -3.6], [1, -2.2, 3.4, -2]]],
	"moor": [0.4, [[-5, 2, -2, -1.6, 0.6, -2.4, 5, 2]], [[-3, 1, -2, -2], [0, 1, 0, -3], [3, 1, 2, -2]]],
	"edge": [0.4, [[-5, 2, -2, -1.6, 0.6, -2.4, 5, 2]], [[-3, 1, -2, -2], [0, 1, 0, -3], [3, 1, 2, -2]]],
	# Three round fells, and a tuft of grass.
	"nab": [0.4, [[-5, 2, -3.8, -0.6, -2.4, -0.6, -1.2, 2], [-1.8, 0, -0.4, -3.2, 1.2, -3.2, 2.6, 0], [1.6, 2, 2.8, -0.2, 4, -0.2, 5, 2]], [[-3, 1, -2, -2], [0, 1, 0, -3], [3, 1, 2, -2]]],
	"strid": [0.85, [[0, 3, 0, -5], [-3, 1, 0, -2.5, 3, 1], [-2.2, -1.5, 0, -5, 2.2, -1.5]], [[0, 3, 0.6, -1], [-3.4, -1.5, -1, -4, 2, -4, 3.8, -1.2, -3.4, -1.5]]],
	"spa": [0.0, []],
	# Balanced rocks: a broad cap on a narrow foot, and a stack of two.
	"brim": [0.45, [[-1.8, 3, -0.7, 0.4, 0.7, 0.4, 1.8, 3], [-3.4, -0.6, -2.4, -3.4, 1.8, -3.8, 3.6, -1.6, 1.2, 0.4, -1.6, 0.4, -3.4, -0.6]],
		[[-3, 3, -2.6, 0.4, 2.2, 0.2, 2.8, 3, -3, 3], [-1.6, 0.3, -2.2, -2.4, 0.4, -3.6, 2, -1.8, 1.2, 0.2]]],
	# The white cliff: a curved lip with its fluted face, and a short fall off a notch in it.
	"cove": [0.45, [[-5, -1.4, -3, -3, 0, -3.6, 3, -3, 5, -1.4], [-3.4, -2.8, -3.4, 1.4], [-1.2, -3.4, -1.2, 0.6], [1.2, -3.4, 1.2, 0.6], [3.4, -2.8, 3.4, 1.4], [-4.8, 2.4, -1.8, 1.2, 1.8, 1.2, 4.8, 2.4]],
		[[-4.6, -2.6, -1, -3.4, -0.6, -2.4], [0.9, -2.4, 1.3, -3.4, 4.6, -2.6], [-0.6, -2.4, -0.6, 1.8], [0.9, -2.4, 0.9, 1.8], [-2.8, 2.8, -0.6, 1.8, 0.2, 2.8, 0.9, 1.8, 3, 2.8]]],
}


## Whether a sign may stand here: clear of water, roads, buildings, places and the regions' names.
static func _bare(p: Vector2) -> bool:
	if Land.road_dist(p.x, p.y) < 8.0 or Land.lake_dist(p.x, p.y) < Land.LAKE_R + 6.0 or Land.is_water(p.x, p.y):
		return false
	for d: Vector2 in [Vector2(7, 0), Vector2(-7, 0), Vector2(0, 6), Vector2(0, -6)]:
		if Land.is_water(p.x + d.x, p.y + d.y):
			return false
	if p.x > Land.EAST_X - 14.0 and p.y < Land.STRID_Z + 14.0:
		return false
	if p.y > Land.Z_MAX - 14.0 and not (Land.in_bounds(p.x - 14.0, p.y + 14.0) and Land.in_bounds(p.x + 14.0, p.y + 14.0)):
		return false
	for pl: Dictionary in Land.PLACES:
		if p.distance_to(pl.pos) < 12.0:
			return false
	for r: Array in LandMap.roofs():
		if LandMap._off(r, p.x, p.y) < 5.0:
			return false
	for q: Vector2 in LandMap.names().values():
		if absf(p.x - q.x) < 42.0 and absf(p.y - q.y - 4.0) < 16.0:
			return false
	return p.distance_to(Land.VILLAGE) > Land.WALL_R + 5.0

extends RefCounted

## The land as a map: washes of colour on paper, inked shores, roads and roofs. One picture for the full map
## (world_hud_map.gd) and the one in the corner (world_hud_mini.gd). It is read off land.gd's own functions, so new land
## shows without being drawn here: a region with no wash in WASH gets one from its ground colour.
##
## Painting every point at once would stall a phone for seconds, so it is painted a small tile at a time (work), from
## where the hero stands outward; `finish` does the rest at once.

const Places := preload("res://scripts/overworld_places.gd")
const Toff := preload("res://scripts/toff_plan.gd")
const Look := preload("res://scripts/look.gd")

const PAPER := Color("#EFE7D2")
const INK := Color("#0D0F1A")
const WATER := Color("#7F93AE")
const ROAD := Color("#F4E9CB")
const ROOF := Color("#69768F")
const WOOD := Color("#9A7650")
const WASH := {"village": Color("#DCC694"), "meadow": Color("#BCC68C"), "forest": Color("#7FA082"), "marsh": Color("#A3AE8E"),
	"quarry": Color("#CDB995"), "ruins": Color("#AAB2C2"), "ashlands": Color("#C09C94"),
	"spa": Color("#DCCBA0"), "dale": Color("#A9C08A"), "moor": Color("#B3A0BC"),
	"strid": Color("#8DAE9A"), "brim": Color("#D4B26A"), "cove": Color("#D5D9D2"), "edge": Color("#A89CB2"), "nab": Color("#9EBE74")}
const CALM := Color("#A9CB7C")
## Where a region's name stands. One that is not here has it in the middle of its ground (_middles).
const NAMES := {"village": Vector2(0, -44), "forest": Vector2(-140, 34), "marsh": Vector2(-70, 172), "quarry": Vector2(158, 28),
	"ruins": Vector2(168, -214), "ashlands": Vector2(-44, -160), "meadow": Vector2(30, 118),
	"spa": Vector2(340, 99), "dale": Vector2(254, 86), "moor": Vector2(292, 164),
	"strid": Vector2(300, -150), "brim": Vector2(540, 40), "cove": Vector2(480, -120), "edge": Vector2(360, 285), "nab": Vector2(562, 272)}
## The waters' names, and where they stand.
const WATERS := [["Lake Aren", Land.LAKE], ["The Wharr", Vector2(392, 13)]]
const TILE := 8

static var tex: ImageTexture
static var _img: Image
static var _todo: Array = []
static var _dirty := false
static var _wait := 0.0
static var _roofs: Array = []
static var _signs: ArrayMesh
static var _built: ArrayMesh
static var _mids := {}


## The land the picture covers.
static func bounds() -> Rect2:
	return Rect2(Land.X_MIN, Land.Z_MIN, Land.SHIP.x + 40.0 - Land.X_MIN, Land.Z_FAR - Land.Z_MIN)


## Metres to a dot of the picture.
static func grain() -> float:
	return 4.0 if Look.lean() else 2.0


static func done() -> bool:
	return tex != null and _todo.is_empty()


## The picture is painted again (a region changed colour); the old one stays up meanwhile.
static func repaint(from := Vector2.ZERO) -> void:
	if tex != null:
		_plan(from)


static func _plan(from: Vector2) -> void:
	var b := bounds()
	var step := grain() * TILE
	_todo = []
	for ty in ceili(b.size.y / step):
		for tx in ceili(b.size.x / step):
			_todo.append([(b.position + Vector2(tx + 0.5, ty + 0.5) * step).distance_squared_to(from), tx, ty])
	_todo.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])


## Up to `ms` of painting, the ground nearest `from` first. Call it once a frame until done().
static func work(from: Vector2, ms: float, delta := 0.016) -> void:
	if tex == null:
		var b := bounds()
		_img = Image.create(ceili(b.size.x / grain()), ceili(b.size.y / grain()), false, Image.FORMAT_RGBA8)
		_img.fill(Color(PAPER, 0.0))
		tex = ImageTexture.create_from_image(_img)
		_plan(from)
	if _todo.is_empty() and not _dirty:
		return
	if _img == null:
		_img = tex.get_image()
	var t := Time.get_ticks_usec()
	while not _todo.is_empty() and Time.get_ticks_usec() - t < ms * 1000.0:
		var job: Array = _todo.pop_back()
		_tile(job[1], job[2])
		_dirty = true
	_wait -= delta
	if _dirty and (_wait <= 0.0 or _todo.is_empty()):
		_wait = 0.25
		_dirty = false
		tex.update(_img)
		if _todo.is_empty():
			_img = null  # the picture is on the graphics side now; work() reads it back for the next painting


static func finish() -> void:
	work(Vector2.ZERO, INF)


## Buildings as [x, z, cos, sin, half width, half depth].
static func roofs() -> Array:
	if _roofs.is_empty():
		_roofs.append([Land.KEEP.x, Land.KEEP.y, 1.0, 0.0, 6.0, 6.0])
		for hh: Vector2 in Land.HOUSES:
			var a := atan2(Land.VILLAGE.x - hh.x, Land.VILLAGE.y - hh.y)
			_roofs.append([hh.x, hh.y, cos(a), sin(a), 3.6, 3.1])
		for row: Array in Land.TERRACES + Toff.ROWS:
			var along: Vector2 = row[1] - row[0]
			var back := Vector2(-along.y, along.x).normalized() * float(row[2])
			var c: Vector2 = row[0] + along * 0.5 + back * 0.5
			var d := along.normalized()
			_roofs.append([c.x, c.y, d.x, -d.y, along.length() * 0.5, absf(float(row[2])) * 0.5])
		for r: Array in Places.TOWN_ROOFS:
			_roofs.append([r[0].x, r[0].y, 1.0, 0.0, float(r[1]) * 0.5, float(r[2]) * 0.5])
		for r: Array in Toff.MANOR:
			_roofs.append([r[0], r[1], 1.0, 0.0, r[2] * 0.5, r[4] * 0.5])
		_roofs.append([Toff.TEAHOUSE.x, Toff.TEAHOUSE.y, 1.0, 0.0, 4.0, 3.0])
		_roofs.append([Toff.BATHS.x, Toff.BATHS.y, 1.0, 0.0, 4.2, 2.8])
	return _roofs


## How far (x, z) is outside a turned box; negative inside.
static func _off(r: Array, x: float, z: float) -> float:
	var dx: float = x - r[0]
	var dz: float = z - r[1]
	return maxf(absf(dx * r[2] - dz * r[3]) - r[4], absf(dx * r[3] + dz * r[2]) - r[5])


static func wash(b: String) -> Color:
	var c: Color = WASH[b] if WASH.has(b) else PAPER.lerp(Color.from_hsv(Land.BIOMES[b].ground.h, 0.42, 0.72), 0.75)
	return c.lerp(CALM, Land.heal(b) * 0.55)


static func _tile(tx: int, ty: int) -> void:
	var b := bounds()
	var g := grain()
	var n := TILE + 2
	var o := b.position + Vector2(tx * TILE - 0.5, ty * TILE - 0.5) * g
	var hs := PackedFloat32Array()
	var bs := PackedStringArray()
	for j in n:
		for i in n:
			var x := o.x + i * g
			var z := o.y + j * g
			var bio := Land.biome(x, z)
			bs.append(bio)
			hs.append(-3.0 if Land.deck(x, z) > -9.0 else Land.height_in(x, z, bio))  # the ship and the jetty are not ground
	var box := Rect2(o, Vector2.ONE * g * n)
	var segs := Land.road_segments_near(box, 5.0)
	var near := roofs().filter(func(r: Array) -> bool: return box.grow(maxf(r[4], r[5]) * 1.5 + 3.0).has_point(Vector2(r[0], r[1])))
	var decks := Land.BRIDGES.filter(func(r: Rect2) -> bool: return r.grow(3.0).intersects(box))
	var level := Land.WATER_Y + 0.15
	for j in range(1, n - 1):
		var py := ty * TILE + j - 1
		if py >= _img.get_height():
			break
		for i in range(1, n - 1):
			var px := tx * TILE + i - 1
			if px >= _img.get_width():
				break
			var k := j * n + i
			var p := Vector2(o.x + i * g, o.y + j * g)
			_img.set_pixel(px, py, _ink(p, k, n, g, hs, bs, segs, near, decks, level, b))


static func _ink(p: Vector2, k: int, n: int, g: float, hs: PackedFloat32Array, bs: PackedStringArray, segs: Array, near: Array,
		decks: Array, level: float, b: Rect2) -> Color:
	var bio := bs[k]
	var c := wash(bio)
	# Where two washes meet they run together, and dry a little darker along the seam.
	var other := 0
	for q: int in [k - 1, k + 1, k - n, k + n]:
		if bs[q] != bio:
			c = c.lerp(wash(bs[q]), 0.2)
			other += 1
	if other > 0:
		c = c.darkened(0.05)
	var gx := (hs[k + 1] - hs[k - 1]) / (2.0 * g)
	var gz := (hs[k + n] - hs[k - n]) / (2.0 * g)
	var slope := sqrt(gx * gx + gz * gz)
	# Pools and thin places in the wash, and the lie of the land lit from the north-west.
	c = c.lerp(PAPER, 0.16 + 0.12 * sin(p.x * 0.11 + 2.0 * sin(p.y * 0.05)) * sin(p.y * 0.09 + p.x * 0.03))
	var lit := clampf((gx + gz) * 0.5, -0.16, 0.16)
	c = c.lightened(lit) if lit > 0.0 else c.darkened(-lit)
	var rd := 99.0
	for seg: Array in segs:
		var d: Vector2 = seg[1] - seg[0]
		rd = minf(rd, p.distance_to(seg[0] + d * clampf((p - seg[0]).dot(d) / d.length_squared(), 0.0, 1.0)))
	var soft := g * 0.75
	c = c.lerp(INK, 0.32 * (1.0 - smoothstep(0.0, soft, absf(rd - 2.9))))
	c = c.lerp(ROAD, 0.9 * (1.0 - smoothstep(2.2, 2.2 + soft, rd)))
	var t := hs[k] - level
	# A dry hollow has no shore: over the water's level, there has to be water just down the slope.
	var down := p - Vector2(gx, gz) / maxf(slope, 0.01) * (t / maxf(slope, 0.12) + g)
	if t < 1.6 and (t > 0.0 and Land.is_water(down.x, down.y) or Land.water_dist(p.x, p.y) <= 10.0 or Land.lake_dist(p.x, p.y) <= Land.LAKE_R + 4.0 or p.x > Land.QUAY.x or Land.is_water(p.x, p.y)):
		var off := t / maxf(slope, 0.12)  # metres from the water's edge
		if off < 0.0:
			c = WATER.lerp(PAPER, 0.35 * exp(off * 0.45))
			if fmod(absf(p.y + 1.6 * sin(p.x * 0.35)), 9.0) < g * 0.5 and off < -3.0:
				c = c.lerp(PAPER, 0.35)
		c = c.lerp(INK, 0.75 * (1.0 - smoothstep(0.0, g * 0.9, absf(off))))
	elif slope > 0.75:
		# Too steep to be a hill: a rock face, in strokes that run down it.
		c = c.lerp(INK, 0.1 + 0.3 * smoothstep(0.0, 0.8, sin((p.x * gz - p.y * gx) / slope * 1.1)))
	for r: Rect2 in decks:
		var e := maxf(absf(p.x - r.get_center().x) - r.size.x * 0.5, absf(p.y - r.get_center().y) - r.size.y * 0.5)
		if e < 1.0:
			c = WOOD if e < -0.6 else INK.lerp(WOOD, 0.35)
	var wall := absf(p.distance_to(Land.VILLAGE) - Land.WALL_R)
	if wall < 1.5 + soft:
		var a := atan2(p.y - Land.VILLAGE.y, p.x - Land.VILLAGE.x)
		if Land.GATES.all(func(q: float) -> bool: return absf(angle_difference(a, q)) >= Land.GATE_HALF):
			c = c.lerp(INK, 0.85 * (1.0 - smoothstep(0.9, 0.9 + soft, wall)))
	for r: Array in near:
		var e := _off(r, p.x, p.y)
		if e < 0.7 + soft:
			c = c.lerp(INK.lerp(ROOF, 1.0 - smoothstep(-1.1, -0.2, e)), 1.0 - smoothstep(0.2, 0.7 + soft, e))
	# The paint stops short of the land's edge, unevenly, and leaves the paper bare.
	var rim := minf(minf(p.x - b.position.x, b.end.x - p.x), minf(p.y - b.position.y, b.end.y - p.y))
	rim = minf(rim, maxf(Land.EAST_X - p.x, p.y - Land.STRID_Z))  # beyond the land there is only scenery
	rim = minf(rim, maxf(Land.Z_MAX - p.y, p.x - Land.EAST_X))  # south of the old edge only Howarth Edge goes on
	rim += 3.0 * sin(p.x * 0.21 + p.y * 0.13) + 2.0 * sin(p.x * 0.47 - p.y * 0.39)
	return Color(c, smoothstep(3.0, 11.0, rim))


## Where each region's name goes: NAMES, or the middle of its ground.
static func names() -> Dictionary:
	if _mids.is_empty():
		_mids = NAMES.duplicate()
		var sum := {}
		var b := bounds()
		for j in int(b.size.y / 12.0):
			for i in int(b.size.x / 12.0):
				var p := b.position + Vector2(i + 0.5, j + 0.5) * 12.0
				var bio := Land.biome(p.x, p.y)
				if not NAMES.has(bio) and not Land.is_water(p.x, p.y):
					var s: Array = sum.get(bio, [Vector2.ZERO, 0])
					sum[bio] = [s[0] + p, s[1] + 1]
		for bio: String in sum:
			_mids[bio] = sum[bio][0] / float(sum[bio][1])
	return _mids


## Little brushed signs of what grows or stands where: one mesh, in metres.
static func signs() -> ArrayMesh:
	if _signs != null:
		return _signs
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var b := bounds().grow(-14.0)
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
						c.append(Color(INK, 0.5))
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
	for coat: Array in [[2.9, ROAD.lerp(INK, 0.45)], [2.35, ROAD]]:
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
		for coat: Array in [[0.5, INK], [0.0, WOOD]]:
			var q := r.grow(coat[0])
			fan.call([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)], coat[1])
	for coat: Array in [[0.7, INK], [0.0, WOOD]]:  # the jetty at the quay
		var q := Rect2(Land.SHIP.x - 66.0, Land.QUAY.y - 2.2, 24.0, 4.4).grow(coat[0])
		fan.call([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)], coat[1])
	for i in 120:
		var a0 := TAU * i / 120.0
		var gap := Land.GATES.any(func(g: float) -> bool: return absf(angle_difference(a0 + TAU / 240.0, g)) < Land.GATE_HALF)
		if not gap:
			var d0 := Vector2.from_angle(a0)
			var d1 := Vector2.from_angle(a0 + TAU / 120.0)
			var o := Land.VILLAGE
			fan.call([o + d0 * (Land.WALL_R - 1.1), o + d0 * (Land.WALL_R + 1.1), o + d1 * (Land.WALL_R + 1.1), o + d1 * (Land.WALL_R - 1.1)], INK)
	for r: Array in roofs():
		var ax := Vector2(r[2], -r[3])
		var az := Vector2(r[3], r[2])
		var o := Vector2(r[0], r[1])
		for coat: Array in [[0.6, INK, -1.0], [0.0, ROOF, -1.0], [0.0, ROOF.darkened(0.22), 0.0]]:
			# The last coat is the slope in shade: half the roof, from its ridge.
			var x: Vector2 = ax * (float(r[4]) + float(coat[0]))
			var z: float = float(r[5]) + float(coat[0])
			fan.call([o - x + az * z * float(coat[2]), o + x + az * z * float(coat[2]), o + x + az * z, o - x + az * z], coat[1])
	# The Tarn, and the Cow and Calf: great stones, each a rough ring, the higher ledges paler.
	for coat: Array in [[0.7, INK], [0.0, WATER]]:
		var pool: Array = []
		for i in 16:
			var d := Vector2(cos(TAU * i / 16.0) * (Toff.TARN_L + coat[0]), sin(TAU * i / 16.0) * (Toff.TARN_W + coat[0]))
			pool.append(Toff.TARN + Toff.TARN_DIR * d.x + Toff.TARN_DIR.orthogonal() * d.y)
		fan.call(pool, coat[1])
	for r: Array in Toff.COW + Toff.CALF:
		for coat: Array in [[0.7, INK], [0.0, ROOF.lerp(PAPER, 0.15 + 0.035 * float(r[4]))]]:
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
	for r: Array in roofs():
		if _off(r, p.x, p.y) < 5.0:
			return false
	for q: Vector2 in names().values():
		if absf(p.x - q.x) < 42.0 and absf(p.y - q.y - 4.0) < 16.0:
			return false
	return p.distance_to(Land.VILLAGE) > Land.WALL_R + 5.0

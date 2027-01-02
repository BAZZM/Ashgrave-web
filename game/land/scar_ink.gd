extends RefCounted
## The scar map's picture (raid_scar_page.gd holds this and lays the numbers and the words over it): the clan's own ground painted as
## the land's map is, washed in from the camp outward in the first second or two, and over it in ink the walls as they were built,
## what was cut in them, and the sacks' way in footprints. All it says of the raid is in the record (raid_scar.gd); the ground is
## the clan's own and everybody's to see.

const Clan := preload("res://scripts/clan.gd")
const Scar := preload("res://scripts/raid_scar.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const LandMap := preload("res://scripts/land_map.gd")
const INK := InkUi.INK
const PAPER := InkUi.PAPER
const GONE := Color("#A8341F")
const DIM := Color("#5A5348")
const TILE := 8
const GRAIN := 4.0  # pixels of the page to a dot of paint
const WORK := 4.0  # milliseconds of painting a frame
const PALE := 0.34  # how much paper shows through, so that the ink on top is read first

var off := Vector2.ZERO  # the page's place for (0, 0) of the land, and how many pixels a centimetre is
var k := 1.0
var _key := ""
var _box := Rect2()
var _img: Image
var _tex: ImageTexture
var _todo: Array = []
var _up := 0
var _line: ArrayMesh


## Lays the map of record `r` in `box`. True while it is still being painted.
func draw(h: CanvasItem, box: Rect2, r: Dictionary) -> bool:
	var key := "%s %s %s %d" % [box, r.at, r.plan.claims, r.marks.size()]
	if key != _key:
		_key = key
		_plan(box, r)
	if not _todo.is_empty():
		_paint()
	h.draw_texture_rect(_tex, _box, false)
	h.draw_mesh(_line, null)
	InkUi.mask(h, off + Scar._mid(r) * k, 15.0, r.plan.mask)
	return not _todo.is_empty()


func _plan(box: Rect2, r: Dictionary) -> void:
	_box = box
	var land := Rect2()
	for q: Array in r.plan.claims:
		var sq := Rect2(Vector2(q[0], q[1]) * Clan.SQUARE * 100.0, Vector2.ONE * Clan.SQUARE * 100.0)
		land = sq if land.size == Vector2.ZERO else land.merge(sq)
	var all := land.grow(500.0)
	for s: Dictionary in r.sacks:
		for p: Array in s.way:
			all = all.expand(Vector2(p[0], p[1]))
	all = all.grow(450.0)
	k = minf(box.size.x / all.size.x, box.size.y / all.size.y)
	off = box.get_center() - all.get_center() * k
	_img = Image.create(ceili(box.size.x / GRAIN), ceili(box.size.y / GRAIN), false, Image.FORMAT_RGBA8)
	_img.fill(Color(PAPER, 0.0))
	_tex = ImageTexture.create_from_image(_img)
	_todo = []
	var from := (off + Scar._mid(r) * k - box.position) / GRAIN
	for ty in ceili(_img.get_height() / float(TILE)):
		for tx in ceili(_img.get_width() / float(TILE)):
			_todo.append([(Vector2(tx + 0.5, ty + 0.5) * TILE).distance_squared_to(from), tx, ty])
	_todo.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var pen := InkUi.Pen.new()
	_land(pen, r)
	_from(pen, r, land)
	for s: Dictionary in r.sacks:
		_way(pen, s)
	_walls(pen, r)
	_line = pen.done()


# ---------------------------------------------------------------- the ground

func _paint() -> void:
	var t := Time.get_ticks_usec()
	while not _todo.is_empty() and Time.get_ticks_usec() - t < WORK * 1000.0:
		var job: Array = _todo.pop_back()
		_tile(job[1], job[2])
	_up += 1
	if _up % 4 == 0 or _todo.is_empty():
		_tex.update(_img)


## One tile of ground, by the land map's own washes (land_map.gd _ink).
func _tile(tx: int, ty: int) -> void:
	var g := GRAIN / k * 0.01  # metres to a dot
	var n := TILE + 2
	var o := (_box.position - off) / k * 0.01 + Vector2(tx * TILE - 0.5, ty * TILE - 0.5) * g
	var hs := PackedFloat32Array()
	var bs := PackedStringArray()
	for j in n:
		for i in n:
			var bio := Land.biome(o.x + i * g, o.y + j * g)
			bs.append(bio)
			hs.append(Land.height_in(o.x + i * g, o.y + j * g, bio))
	var area := Rect2(o, Vector2.ONE * g * n)
	var segs := Land.road_segments_near(area, 5.0)
	var near := LandMap.roofs().filter(func(q: Array) -> bool: return area.grow(maxf(q[4], q[5]) * 1.5 + 3.0).has_point(Vector2(q[0], q[1])))
	var decks := Land.BRIDGES.filter(func(q: Rect2) -> bool: return q.grow(3.0).intersects(area))
	var size := Vector2(_img.get_size())
	for j in range(1, n - 1):
		for i in range(1, n - 1):
			var px := Vector2i(tx * TILE + i - 1, ty * TILE + j - 1)
			if px.x >= _img.get_width() or px.y >= _img.get_height():
				continue
			var p := o + Vector2(i, j) * g
			var c := LandMap._ink(p, j * n + i, n, g, hs, bs, segs, near, decks, Land.WATER_Y + 0.15, LandMap.bounds())
			# The wash stops short of the page's edge, unevenly.
			var rim := minf(minf(px.x, size.x - px.x), minf(px.y, size.y - px.y)) + 2.2 * sin(px.x * 0.31 + px.y * 0.17) + 1.6 * sin(px.x * 0.13 - px.y * 0.43)
			_img.set_pixelv(px, Color(c.lerp(PAPER, PALE), c.a * smoothstep(2.0, 7.0, rim)))


# ---------------------------------------------------------------- the ink

func _at(x: float, z: float) -> Vector2:
	return off + Vector2(x, z) * k


## The clan's squares: a tint of its cord, and round them all a stitched edge.
func _land(pen: InkUi.Pen, r: Dictionary) -> void:
	var col: Color = Clan.CORDS[r.plan.cord]
	var thread := INK if r.plan.cord == "paper" else col.darkened(0.15)
	var s := Clan.SQUARE * 100.0
	var mine: Array = r.plan.claims.map(func(q: Array) -> Vector2i: return Vector2i(int(q[0]), int(q[1])))
	for q: Vector2i in mine:
		pen.poly(PackedVector2Array([_at(q.x * s, q.y * s), _at((q.x + 1) * s, q.y * s), _at((q.x + 1) * s, (q.y + 1) * s), _at(q.x * s, (q.y + 1) * s)]), Color(col, 0.17), 0.0)
		for d: Array in [[Vector2i(0, -1), Vector2(0, 0), Vector2(1, 0)], [Vector2i(1, 0), Vector2(1, 0), Vector2(1, 1)], [Vector2i(0, 1), Vector2(1, 1), Vector2(0, 1)], [Vector2i(-1, 0), Vector2(0, 1), Vector2(0, 0)]]:
			if q + (d[0] as Vector2i) in mine or q == mine[0]:
				continue
			var a := _at((q.x + d[1].x) * s, (q.y + d[1].y) * s)
			var b := _at((q.x + d[2].x) * s, (q.y + d[2].y) * s)
			var n := maxi(int(a.distance_to(b) / 11.0), 1)
			for i in n:
				pen.line(PackedVector2Array([a.lerp(b, (i + 0.2) / n), a.lerp(b, (i + 0.8) / n)]), 2.4, thread)


## Which side the horn told of: one broad pull of the brush toward the land.
func _from(pen: InkUi.Pen, r: Dictionary, land: Rect2) -> void:
	var i := Scar.DIRS.find(r.from)
	if i < 0:
		return
	var way := Vector2.from_angle(i * PI * 0.25)
	var mid := Scar._mid(r)
	var reach := Clan.SQUARE * 50.0
	var tip := off + (mid + way * (reach / maxf(absf(way.x), absf(way.y)) + 260.0)) * k
	tip += way.orthogonal() * (26.0 if absf(way.x) > 0.5 else 0.0)
	var side := way.orthogonal()
	var col := Color(GONE, 0.5)
	var pts := PackedVector2Array([tip, tip + way * 15 + side * 11, tip + way * 14 + side * 4.5])
	for j in 7:
		pts.append(tip + way * (22 + j * 5) + side * (5.0 - j * 0.35 + 0.7 * InkUi._wob(j, 3)))
	for j in range(6, -1, -1):
		pts.append(tip + way * (22 + j * 5 + 3.0 * InkUi._wob(j, 8)) - side * (5.0 - j * 0.35 + 0.7 * InkUi._wob(j, 5)))
	pts.append_array([tip + way * 14 - side * 4.5, tip + way * 15 - side * 11])
	pen.poly(pts, col)


## The walls as they stood, each tier in its own make, and what was done to them.
func _walls(pen: InkUi.Pen, r: Dictionary) -> void:
	var hit := {}
	for m: Dictionary in r.marks:
		if m.what == "wall":
			hit[m.key] = m.down
	var mid := off + Scar._mid(r) * k
	var gate := true
	for key: String in r.plan.walls:
		var w: Array = r.plan.walls[key]
		var line := Scar.line_of(key)
		var a: Vector2 = off + line[0] * k
		var b: Vector2 = off + line[1] * k
		var c := (a + b) * 0.5
		var out := (c - mid)
		out = Vector2(0, signf(out.y)) if absf(a.y - b.y) < 0.1 else Vector2(signf(out.x), 0)
		if bool(hit.get(key, false)) or int(w[1]) <= 0:
			_heap(pen, a, b, int(w[0]), hit.has(key))
		else:
			_wall(pen, a, b, int(w[0]))
			if gate:
				_gate(pen, c)
			if hit.has(key):
				_cut(pen, c, out, a.distance_to(b))
		gate = false
	var v := _at(r.plan.vault[0], r.plan.vault[1])
	var chest := Transform2D(0.0, v)
	pen.poly(chest * PackedVector2Array([Vector2(-11, 8), Vector2(-11, -3), Vector2(-8, -8), Vector2(8, -8), Vector2(11, -3), Vector2(11, 8)]), INK)
	pen.poly(chest * PackedVector2Array([Vector2(-9, -2.5), Vector2(-7, -6), Vector2(7, -6), Vector2(9, -2.5)]), LandMap.WOOD, 0.5)
	pen.poly(chest * PackedVector2Array([Vector2(-9, -0.5), Vector2(9, -0.5), Vector2(9, 6), Vector2(-9, 6)]), LandMap.WOOD.darkened(0.15), 0.5)
	pen.poly(chest * PackedVector2Array([Vector2(-2, -3), Vector2(2, -3), Vector2(2, 2.5), Vector2(-2, 2.5)]), InkUi.BRASS, 0.4)
	pen.poly(Transform2D(0.0, mid) * InkUi._blob(25.0, 4), INK)
	pen.poly(Transform2D(0.0, mid) * InkUi._blob(22.5, 6), Clan.CORDS[r.plan.cord])
	pen.poly(Transform2D(0.0, mid) * InkUi._blob(19.5, 7), PAPER)


const MAKE := [[6.0, Color("#9A7448"), 6.5], [9.0, Color("#6B4A35"), 9.0], [11.0, Color("#8794AC"), 7.0], [13.0, Color("#3A4775"), 10.0]]


func _wall(pen: InkUi.Pen, a: Vector2, b: Vector2, tier: int) -> void:
	var m: Array = MAKE[tier]
	pen.line(PackedVector2Array([a, b]), m[0], INK)
	pen.line(PackedVector2Array([a, b]), float(m[0]) - 3.4, m[1])
	# Palings, studs, courses of stone, or iron bolts.
	var n := maxi(roundi(a.distance_to(b) / float(m[2])), 1)
	var side := (b - a).normalized().orthogonal()
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		match tier:
			0:
				pen.disc(p, 3.6, INK, INK, 8)
				pen.disc(p, 2.0, m[1], m[1], 8)
			1:
				pen.line(PackedVector2Array([p - side * 4.0, p + side * 4.0]), 1.4, INK)
			2:
				pen.line(PackedVector2Array([p - side * 3.6, p + side * 3.6]) if i % 2 == 0 else PackedVector2Array([p - side * 3.6, p]), 1.1, Color(INK, 0.75))
			3:
				pen.disc(p, 1.7, InkUi.BRASS, InkUi.BRASS, 8)


## A gate, as maps have it: two posts and two beams, standing up out of the plan.
func _gate(pen: InkUi.Pen, c: Vector2) -> void:
	for w: Array in [[6.0, INK], [2.8, InkUi.BRASS]]:
		for l: Array in [[-8, 8, -7, -9], [8, 8, 7, -9], [-13, -11, 13, -11], [-9, -4, 9, -4]]:
			pen.line(PackedVector2Array([c + Vector2(l[0], l[1]), c + Vector2(l[2], l[3])]), w[0], w[1])


## A stretch that is down.
func _heap(pen: InkUi.Pen, a: Vector2, b: Vector2, tier: int, fresh: bool) -> void:
	var side := (b - a).normalized().orthogonal()
	if fresh:  # this raid's doing: a red wash under the heap
		pen.poly(Transform2D((b - a).angle(), (a + b) * 0.5) * Transform2D().scaled(Vector2(1.0, 0.95)) * InkUi._blob(a.distance_to(b) * 0.56, 9, 0.12), GONE)
	for i in 6:
		var p := a.lerp(b, (i + 0.5) / 6.0) + side * 4.5 * InkUi._wob(i, 11)
		var s := 3.1 + 1.1 * InkUi._wob(i, 2)
		var lie := Transform2D(InkUi._wob(i, 7) * 1.5, p)
		pen.poly(lie * PackedVector2Array([Vector2(-s - 1.4, -s * 0.5 - 1.4), Vector2(s + 1.4, -s * 0.7 - 1.0), Vector2(s + 1.0, s * 0.6 + 1.4), Vector2(-s - 1.0, s * 0.5 + 1.4)]), INK, 0.6)
		pen.poly(lie * PackedVector2Array([Vector2(-s, -s * 0.5), Vector2(s, -s * 0.7), Vector2(s * 0.9, s * 0.6), Vector2(-s * 0.9, s * 0.5)]), MAKE[tier][1], 0.4)


## Three strokes of red across the wall, thick where they begin: struck from outside.
func _cut(pen: InkUi.Pen, c: Vector2, out: Vector2, wide: float) -> void:
	var along := out.orthogonal()
	for i in 3:
		var o := (i - 1) * wide * 0.27
		var from := c + out * (15.0 - absf(i - 1) * 3.0) + along * (o + 5.0)
		var to := c - out * (12.0 - absf(i - 1) * 3.0) + along * (o - 5.0)
		var side := (to - from).normalized().orthogonal()
		pen.poly(PackedVector2Array([from - side * 1.2, from.lerp(to, 0.25) - side * 2.6, to, from.lerp(to, 0.25) + side * 2.2, from + side * 1.6]), GONE)


## A sack's way, in footprints. Where it was lost sight of there are none, and where it was last seen a ring of doubt.
func _way(pen: InkUi.Pen, s: Dictionary) -> void:
	if s.way.is_empty():
		return
	var gone: bool = s.end == "gone"
	var col := GONE if gone else Color(DIM, 0.75)
	var left := 0.0
	var foot := 1.0
	for i in range(1, s.way.size()):
		if int(s.way[i][3]) != 0:
			left = 0.0
			continue
		var a := _at(s.way[i - 1][0], s.way[i - 1][1])
		var b := _at(s.way[i][0], s.way[i][1])
		var far := a.distance_to(b)
		while far > 0.0 and left <= far:
			var d := (b - a) / far
			var p := a + d * left + d.orthogonal() * 3.0 * foot
			var lie := Transform2D(d.angle() + 0.18 * foot, p)
			var sole := PackedVector2Array()
			for q in 9:
				var v := Vector2.from_angle(TAU * q / 9.0)
				sole.append(Vector2(v.x * 3.9, v.y * (2.1 if v.x > 0.0 else 1.5)))
			pen.poly(lie * sole, col, 0.7)
			foot = -foot
			left += 8.0
		left -= far
	var end := _at(s.way[-1][0], s.way[-1][1])
	if gone:
		var out := PackedVector2Array()
		for i in 27:
			out.append(end + Vector2.from_angle(-1.2 + i / 26.0 * TAU * 0.93) * (13.0 + 0.7 * InkUi._wob(i, 9)))
		pen.line(out, 2.6, GONE)
	else:
		# The sack where its carrier fell.
		pen.poly(Transform2D(0.0, end) * PackedVector2Array([Vector2(-3, -7), Vector2(3, -7), Vector2(2.5, -3), Vector2(8, 3), Vector2(7, 8), Vector2(-7, 8), Vector2(-8, 3), Vector2(-2.5, -3)]), INK)
		pen.poly(Transform2D(0.0, end) * PackedVector2Array([Vector2(-1.5, -2), Vector2(1.5, -2), Vector2(6, 3.4), Vector2(5.4, 6), Vector2(-5.4, 6), Vector2(-6, 3.4)]), LandMap.WOOD.lightened(0.25), 0.4)

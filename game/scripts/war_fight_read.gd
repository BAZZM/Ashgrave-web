extends RefCounted
## The guides of a raid or a camp fight against several at once (war_fight.gd draws them), in the ink of the main game's group
## fights (duel_group_read.gd, whose marks these copy): a brushed 1, 2, 3 by each tell, the order the blows land; a strip on
## which each blow slides to the strike line; and a mark at the edge of the picture for whoever strikes from outside it.
## The guide switch (`Run.data.assist`) takes them away.

const Read := preload("res://scripts/duel_read.gd")
const Look := preload("res://scripts/look.gd")
## Ticks the strip shows before the strike line, and the line's place from the strip's right end.
const SPAN := 20.0
const LINE := 40.0
const DIGITS := [
	[[[-0.4, -0.5], [0.08, -1.0], [0.02, 1.0]]],
	[[[-0.6, -0.55], [-0.25, -1.0], [0.35, -0.9], [0.5, -0.4], [0.0, 0.3], [-0.65, 0.95], [0.7, 0.82]]],
	[[[-0.55, -0.85], [0.25, -1.0], [0.48, -0.55], [-0.05, -0.12], [0.55, 0.3], [0.3, 0.88], [-0.6, 0.8]]],
	[[[-0.1, -1.0], [-0.65, 0.3], [0.7, 0.25]], [[0.25, -0.3], [0.2, 1.0]]],
]


static func tint(kind: String) -> Color:
	return Read.BLOOD if kind == "slam" else Read.EMBER if kind == "heavy" else Read.BONE


## A brushed figure on a blot of ink; the next to land is ink on bone.
static func number(ci: CanvasItem, n: int, c: Vector2, r: float, first: bool) -> void:
	_blot(ci, c, r + 3.0, Color(Read.INK, 0.92))
	if first:
		_blot(ci, c, r, Read.BONE)
	for line: Array in DIGITS[clampi(n, 1, DIGITS.size()) - 1]:
		_line(ci, line, c, r * 0.58, Read.INK if first else Read.BONE, r * 0.26)


static func _blot(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		pts.append(c + Vector2.from_angle(TAU * i / 14.0) * r * (1.0 + 0.09 * sin(i * 2.4) - 0.05 * cos(i * 4.1)))
	ci.draw_colored_polygon(pts, col)


static func _line(ci: CanvasItem, pts: Array, c: Vector2, k: float, col: Color, width: float) -> void:
	var out := PackedVector2Array()
	for p: Array in pts:
		out.append(c + Vector2(p[0], p[1]) * k)
	ci.draw_polyline(out, col, width, true)


## Where the strip lies: under the raid's own strip.
static func rect(s: Vector2) -> Rect2:
	var w := minf(440.0, s.x * 0.5)
	return Rect2((s.x - w) * 0.5, 240.0, w, 44.0)


## threats: war_fight.gd's, soonest first. now: the tick with its part gone by.
static func strip(ci: CanvasItem, s: Vector2, threats: Array, now: float) -> void:
	var r := rect(s)
	ci.draw_colored_polygon(PackedVector2Array([r.position + Vector2(10, 3), r.position + Vector2(r.size.x * 0.4, 0), Vector2(r.end.x - 4, r.position.y + 2),
		Vector2(r.end.x + 9, r.position.y + 9), Vector2(r.end.x - 1, r.get_center().y), Vector2(r.end.x + 5, r.end.y - 6), Vector2(r.end.x - 14, r.end.y),
		r.position + Vector2(r.size.x * 0.5, r.size.y - 2), r.position + Vector2(6, r.size.y), r.position + Vector2(-8, r.size.y - 10),
		r.position + Vector2(2, r.size.y * 0.5), r.position + Vector2(-11, 9)]), Color(Read.INK, 0.6 if threats.is_empty() else 0.86))
	var y := r.get_center().y
	var line := r.end.x - LINE
	var per := (line - r.position.x - 14.0) / SPAN
	ci.draw_line(Vector2(r.position.x + 8.0, y), Vector2(r.end.x - 8.0, y), Color(Read.BONE, 0.22), 2.0)
	if not threats.is_empty() and threats[0].kind != "slam":
		var win := float(threats[0].win) * per
		ci.draw_rect(Rect2(line - win, r.position.y + 6.0, win, r.size.y - 12.0), Color(Read.BONE, 0.42 if float(threats[0].lands) + 1.0 - now <= float(threats[0].win) else 0.2))
	Read.brush(ci, Vector2(line, r.position.y - 5.0), Vector2(line, r.end.y + 7.0), 5.0, Read.BONE, 0.0)
	for i in range(mini(threats.size(), DIGITS.size()) - 1, -1, -1):
		var x := line - maxf(float(threats[i].lands) + 1.0 - now, 0.0) * per
		if x < r.position.x + 12.0:
			continue
		var c := Vector2(x, y)
		_blot(ci, c, 15.0, tint(threats[i].kind))
		number(ci, i + 1, c, 9.0, i == 0)


## Where a tell goes whose striker is behind the camera or outside the picture: the edge on that side.
static func edge(cam: Camera3D, s: Vector2, at: Vector3) -> Vector2:
	var v := cam.global_transform.affine_inverse() * at
	var side := clampf(v.x / maxf(absf(v.z), 1.0), -1.0, 1.0)
	return Vector2(s.x * (0.5 + 0.4 * side), s.y * 0.7) if v.z > 0.0 else Vector2(s.x * (0.1 if side < 0.0 else 0.9), s.y * 0.5)

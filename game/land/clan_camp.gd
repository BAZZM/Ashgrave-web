extends Node3D
## What the desktop adds to a clan's camp and land: tall banners by the gate, a streamer over the clan's own, curtains on the walls,
## pennants on the edge of the outer land, lanterns, a ring of stones and, by the vault, goods in heaps that grow as it fills. All of
## it is drawing: nothing here is solid, nothing changes a rule, and it is read from the clan's own state (clan.gd). Another clan's
## vault gives nothing away: its heaps are never drawn. overworld_clan_land.gd makes it where the land's pack is (never on a phone).
##
## Cloth moves as it does in a drawn film: FRAMES drawings of each piece, held for a moment each. One set a colour and mask, shared.

const Clan := preload("res://scripts/clan.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Pieces := preload("res://scripts/overworld_clan_pieces.gd")
const INK := Color("0d0f1a")
const PAPER := Color("efe7d2")
const WOOD := Color("4a3b2c")
const DARK := Color("2e2528")
const BRASS := Color("d9a441")
const STONE := Color("69768f")
const STRAW := Color("b89a5e")
const LIT := Color("ffbd62")
const FRAMES := 8
const PACE := 0.13  # seconds a drawing is held
const FAR := 130.0  # metres past which none of it is drawn
## The curtain on a stretch of each tier: its top over the wall's foot, its drop and how far out it hangs.
const DRAPE := [[1.98, 0.95, 0.27], [2.62, 1.2, 0.42], [3.86, 1.35, 0.64], [4.7, 1.6, 0.72]]
## The gate's banners stand this far out from the camp's middle and to each side; how tall, tier by tier.
const TALL_OUT := 11.5
const TALL_AT := [5.1, -5.1, 9.0, -9.0]
const TALL := [3.7, 4.3, 5.1, 5.9]
## A curtain is down once its stretch has less than this of its health.
const TORN := 0.7
const HEAPS := 5
const EDGE := 0.04  # how wide the ink along a cloth's edge is

static var _cloth := {}

var land: RefCounted
var _root: Node3D
var _moving: Array = []  # [MultiMeshInstance3D, its drawings' key in _cloth, how many it is ahead]
var _hung: Array = []  # lanterns
var _t := 0.0
var _shown := -1
var _ask := 0.0
var _was := 0


## `l` is overworld_clan_land.gd, which keeps and frees this.
func show_all(l: RefCounted) -> void:
	land = l
	_was = _now()
	_build()


func _process(dt: float) -> void:
	_t += dt
	_ask -= dt
	if _ask <= 0.0:
		_ask = 0.7
		var n := _now()
		if n != _was:
			_was = n
			_build()
	for i in _hung.size():
		(_hung[i] as Node3D).rotation = Vector3(sin(_t * 1.3 + i * 1.7) * 0.05, 0, sin(_t * 1.7 + i) * 0.07)
	var f := int(_t / PACE)
	if f == _shown:
		return
	_shown = f
	var made := false
	for m: Array in _moving:
		var one := (f + int(m[2])) % FRAMES
		if _cloth[m[1]][one] == null:
			if made:
				continue  # one new drawing at a time: it takes some milliseconds, and the last one does until then
			made = true
		(m[0] as MultiMeshInstance3D).multimesh.mesh = drawing(m[1], one)


func _states() -> Array:
	return ([land.c.state()] + land.rivals()).filter(func(s: Dictionary) -> bool: return not s.is_empty() and not s.claims.is_empty())


## What of a camp this draws by, as one number: it is drawn again only when that changes.
func _now() -> int:
	var all: Array = []
	for s: Dictionary in _states():
		all.append([s.cord, s.mask, s.claims])
		if not s.get("band", false):
			all.append([_gate_tier(s), _heaps(s), _post_up(s)])
			for d: Array in _draped(s):
				all.append([Clan.key_of(d[0]), d[1]])
	return hash(all)


func _gate_tier(s: Dictionary) -> int:
	return int(Clan.wall(s, Clan.edge(s)[0])[0])


func _post_up(s: Dictionary) -> bool:
	return int(s.get("harm", {}).get(Clan.POST, ["", 1])[1]) > 0


func _heaps(s: Dictionary) -> int:
	if not is_same(s, land.c.state()):
		return 0
	return clampi(ceili(HEAPS * float(Clan.stored(s)) / maxf(Clan.room(s), 1.0)), 0, HEAPS)


## The stretches that wear a curtain: [piece, tier, side]. Both beside the gate, and the middle one of every other side.
func _draped(s: Dictionary) -> Array:
	var out: Array = []
	for side in 4:
		for i: int in ([1, 3] if side == int(s.gate) else [2]):
			var p: Array = Clan._edge_at(s, side, i)
			var w: Array = Clan.wall(s, Clan.key_of(p))
			if int(w[1]) >= Clan.TIERS[int(w[0])].health * TORN:
				p[0] = Clan.EDGE[int(w[0])][0]
				out.append([p, int(w[0]), side])
	return out


# ---------------------------------------------------------------- putting it up

func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = Node3D.new()
	add_child(_root)
	_moving = []
	_hung = []
	_shown = -1
	var wood := Pen.new()
	for s: Dictionary in _states():
		var col: Color = Clan.CORDS[s.cord]
		var tails: Array = []
		_edge(s, wood, tails)
		_wave(tails, "pennant", s)
		if not s.get("band", false):
			_camp(s, col, wood)
	if wood.count > 0:
		_put(wood.mesh(), Kit.baked_mat(), true)
	Kit.dress().thin_near(_root)


func _camp(s: Dictionary, col: Color, pen: Pen) -> void:
	var b: Variant = land.c.ow.builder()
	var mid := Vector2(s.claims[0][0] + 0.5, s.claims[0][1] + 0.5) * Clan.SQUARE
	var out: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][int(s.gate)]
	var side := out.rotated(PI * 0.5)
	var tier := _gate_tier(s)
	# Tall banners, two at a camp and four once the gate is stone.
	var tall: Array = []
	for i in 2 if tier < 2 else 4:
		var at: Vector2 = mid + out * TALL_OUT + side * TALL_AT[i]
		if not _free(at):
			continue
		var h: float = TALL[tier] - (0.5 if i > 1 else 0.0)
		var foot := Vector3(at.x, Land.height(at.x, at.y), at.y)
		pen.at = Transform3D(_facing(side * signf(TALL_AT[i])), foot)
		pen.turned(Vector3.ZERO, [[0.2, -0.3], [0.2, 0.22], [0.13, 0.34]], STONE, 7)
		pen.turned(Vector3.ZERO, [[0.055, 0.3], [0.045, h]], WOOD, 6)
		pen.turned(Vector3(0, h, 0), [[0.03, 0], [0.09, 0.07], [0.07, 0.16], [0.01, 0.3]], BRASS, 7)
		pen.box(Vector3(0.52, h - 0.12, 0), Vector3(1.16, 0.06, 0.06), DARK)
		tall.append(pen.at * Transform3D(Basis.from_scale(Vector3(1, (h - 0.75) / 3.0, 1)), Vector3(0.06, h - 0.16, 0)))
	_wave(tall, "tall", s)
	# Over the clan's own banner, while it stands.
	if _post_up(s):
		var top := Vector3(mid.x, b._base(["standard", int(mid.x), int(mid.y), int(s.gate)]) + 5.5, mid.y)
		_wave([Transform3D(_facing(out), top), Transform3D(_facing(out).rotated(Vector3.UP, 0.22), top - Vector3(0, 0.24, 0))], "streamer", s)
	for d: Array in _draped(s):
		var c: Vector2 = b.centre(d[0])
		var q: Array = DRAPE[d[1]]
		var way: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][d[2]]
		var at := Transform3D(_facing(way.rotated(-PI * 0.5)), Vector3(c.x, b._base(d[0]) + q[0], c.y)).translated_local(Vector3(0, 0, q[2]))
		_wave([at.scaled_local(Vector3(1, q[1], 1))], "drape", s)
		pen.at = at
		pen.box(Vector3(0, 0.02, -0.02), Vector3(3.3, 0.07, 0.07), DARK)
	_ring(Vector3(mid.x, 0, mid.y), pen)
	_goods(s, mid, pen)
	# Lanterns: two outside the gate, one inside it on each hand.
	for l: Array in [[10.9, 3.0], [10.9, -3.0], [7.0, 3.1], [7.0, -3.1]]:
		var at: Vector2 = mid + out * l[0] + side * l[1]
		if _free(at) and not _built(at, 1.3):
			_lantern(at, side * -signf(l[1]), pen, s)


## Turned so that local +x runs along `way`; local +z is then to its right.
func _facing(way: Vector2) -> Basis:
	return Basis(Vector3.UP, atan2(-way.y, way.x))


func _free(at: Vector2) -> bool:
	return not Land.is_water(at.x, at.y)


## Whether the player has built something within `r` metres.
func _built(at: Vector2, r: float) -> bool:
	var b: Variant = land.c.ow.builder()
	for p: Array in Run.data.builds:
		if b.centre(p).distance_to(at) < r + (1.6 if b.PIECES[p[0]].kind != "prop" else 0.0):
			return true
	return false


## The clan's outer land: a pointed stake every few metres, a tall one with a pennant at the corners and between.
func _edge(s: Dictionary, pen: Pen, tails: Array) -> void:
	var col: Color = Clan.CORDS[s.cord]
	for xf: Transform3D in land.posts(s.claims, [] if s.get("band", false) else s.claims[0])[0]:
		var tall := xf.basis.get_scale().y
		pen.at = Transform3D(Basis.IDENTITY, xf.origin - Vector3(0, tall * 0.5, 0))
		if tall > 2.0:
			pen.turned(Vector3.ZERO, [[0.085, -0.3], [0.06, 2.9]], WOOD, 6)
			pen.turned(Vector3(0, 2.9, 0), [[0.03, 0], [0.08, 0.06], [0.01, 0.2]], BRASS, 6)
			# Along x and z the middle of the land is behind the flag.
			tails.append(Transform3D(_facing(Vector2(1, 0.35)), pen.at.origin + Vector3(0.05, 2.84, 0)))
		else:
			pen.turned(Vector3.ZERO, [[0.1, -0.3], [0.09, 0.66]], WOOD, 6)
			pen.turned(Vector3.ZERO, [[0.115, 0.66], [0.115, 0.86]], col, 6)
			pen.turned(Vector3.ZERO, [[0.085, 0.86], [0.015, 1.12]], WOOD, 6)


func _ring(mid: Vector3, pen: Pen) -> void:
	for i in 11:
		var a := TAU * i / 11.0 + 0.2
		var r := 0.17 + 0.07 * fposmod(i * 0.618, 1.0)
		var p := Vector2(mid.x + cos(a) * 1.25, mid.z + sin(a) * 1.25)
		pen.at = Transform3D(Basis(Vector3.UP, a), Vector3(p.x, Land.height(p.x, p.y), p.y))
		pen.turned(Vector3.ZERO, [[r * 0.9, -0.1], [r, r * 0.45], [r * 0.7, r * 0.95], [r * 0.25, r * 1.1]], STONE.lightened(0.12 * (i % 3)), 7)


## What the vault has no room for in sight: heaps on its two sides, one more for each fifth of it that is full.
func _goods(s: Dictionary, mid: Vector2, pen: Pen) -> void:
	var v := Vector2(s.vault.at[0], s.vault.at[1])
	var n := _heaps(s)
	var put := 0
	for o: Vector2 in [Vector2(1.55, 0), Vector2(-1.55, 0), Vector2(1.5, -1.3), Vector2(-1.5, -1.3), Vector2(0, -1.45), Vector2(2.9, -0.5), Vector2(-2.9, -0.5)]:
		if put >= n:
			return
		var back := (v - mid).normalized() if v != mid else Vector2(0, 1)
		var at := v + back.orthogonal() * o.x - back * o.y
		if absf(at.x - mid.x) > 7.6 or absf(at.y - mid.y) > 7.6 or _built(at, 1.0):
			continue
		pen.at = Transform3D(_facing(back.orthogonal().rotated(0.3 * (put % 3 - 1))), Vector3(at.x, Land.height(at.x, at.y), at.y))
		match put:
			0:
				for q: Vector3 in [Vector3(-0.34, 0, 0), Vector3(0.34, 0, 0.1), Vector3(0, 0.42, 0.04)]:
					_sack(pen, q)
			1:
				pen.box(Vector3(0, 0.3, 0), Vector3(0.8, 0.6, 0.6), WOOD.lightened(0.12))
				pen.box(Vector3(0, 0.3, 0), Vector3(0.84, 0.09, 0.64), DARK, false)
				pen.box(Vector3(0.05, 0.8, 0), Vector3(0.56, 0.4, 0.46), STRAW)
			2, 4:
				_barrel(pen, Vector3(-0.32, 0, 0))
				if put == 4:
					_barrel(pen, Vector3(0.36, 0, 0.1))
				else:
					_sack(pen, Vector3(0.38, 0, 0.1))
			3:
				for q: Vector2 in [Vector2(-0.24, 0.14), Vector2(0.04, 0.14), Vector2(0.32, 0.14), Vector2(-0.1, 0.38), Vector2(0.18, 0.38), Vector2(0.04, 0.62)]:
					pen.box(Vector3(0, q.y, q.x), Vector3(1.3, 0.22, 0.24), WOOD.lightened(0.08 if q.y > 0.3 else 0.0))
		put += 1


func _sack(pen: Pen, p: Vector3) -> void:
	pen.turned(p, [[0.24, 0], [0.31, 0.12], [0.29, 0.3], [0.13, 0.44], [0.08, 0.48]], PAPER.darkened(0.22), 8)
	pen.turned(p, [[0.1, 0.48], [0.14, 0.57]], STRAW, 8)


func _barrel(pen: Pen, p: Vector3) -> void:
	pen.turned(p, [[0.26, 0], [0.32, 0.2], [0.33, 0.38], [0.32, 0.56], [0.27, 0.76]], [WOOD.lightened(0.1), STRAW, WOOD.lightened(0.1), WOOD.lightened(0.05)], 10)


## A post with an arm, and a paper lantern that swings from it with the clan's mask on.
func _lantern(at: Vector2, arm: Vector2, pen: Pen, s: Dictionary) -> void:
	pen.at = Transform3D(_facing(arm), Vector3(at.x, Land.height(at.x, at.y), at.y))
	pen.turned(Vector3.ZERO, [[0.08, -0.3], [0.06, 2.5]], DARK, 6)
	pen.box(Vector3(0.24, 2.38, 0), Vector3(0.72, 0.07, 0.07), DARK)
	var key := "lantern|%s|%s" % [s.cord, s.mask]
	if not _cloth.has(key):
		var p := Pen.new()
		p.turned(Vector3.ZERO, [[0.1, -0.16], [0.14, -0.1]], Clan.CORDS[s.cord], 10)
		p.turned(Vector3.ZERO, [[0.13, -0.1], [0.23, -0.22], [0.25, -0.4], [0.23, -0.58], [0.13, -0.7]], [LIT, LIT.lightened(0.3), LIT.lightened(0.3), LIT], 10)
		p.turned(Vector3.ZERO, [[0.14, -0.7], [0.1, -0.76]], Clan.CORDS[s.cord], 10)
		for z in [1.0, -1.0]:
			for l: Array in Pieces.MASK[s.mask]:
				p.flat(l[1], func(q: Vector2, k: float) -> Vector3: return Vector3(q.x * 0.13 * z, -0.4 - q.y * 0.13, z * (0.252 + k)), Color(String(l[0])), Pieces.MASK[s.mask].find(l) * 0.004 + 0.004)
		_cloth[key] = p.mesh()
	var n := _put(_cloth[key], Mats.std({"albedo_color": Color.WHITE, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}, "kit|clanlamp"), false)
	n.position = pen.at * Vector3(0.52, 2.35, 0)
	_hung.append(n)


func _put(m: Mesh, mat: Material, line: bool) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	if line:
		n.material_overlay = Pieces.line()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if line else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(n)
	return n


# ---------------------------------------------------------------- cloth

func _wave(xfs: Array, kind: String, s: Dictionary) -> void:
	# Two sets, so that neighbours are not in step.
	for half in 2:
		var mine := range(half, xfs.size(), 2)
		if mine.is_empty():
			continue
		var key := "%s|%s|%s" % [kind, s.cord, s.mask]
		if not _cloth.has(key):
			_cloth[key] = []
			_cloth[key].resize(FRAMES)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = drawing(key, 0)
		mm.instance_count = mine.size()
		for i in mine.size():
			mm.set_instance_transform(i, xfs[mine[i]])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = Kit.baked_mat()
		# The look's own line is pushed out from the middle of a thing, so on cloth it would come through the face (look.gd _ink).
		n.material_overlay = Pieces.line()
		n.visibility_range_end = FAR
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "tall" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(n)
		_moving.append([n, key, half * 3 + _moving.size()])


## Drawing `f` of the FRAMES of a piece of cloth, `key` its kind, cord and mask; made the first time it is wanted. Cloth hangs from (0, 0), x along it and y down as it is cut.
static func drawing(key: String, f: int) -> ArrayMesh:
	if _cloth[key][f] != null:
		return _cloth[key][f]
	var col: Color = Clan.CORDS[key.get_slice("|", 1)]
	var mask := key.get_slice("|", 2)
	var band := INK if key.get_slice("|", 1) == "paper" else PAPER
	var t := TAU * f / FRAMES
	var pen := Pen.new()
	match key.get_slice("|", 0):
		"tall":
			# Held by the pole and the arm: the free corner moves most.
			var at := func(q: Vector2, k: float) -> Vector3:
				var loose := clampf(q.x, 0.0, 1.0) * clampf(q.y / 3.0, 0.0, 1.0)
				return Vector3(q.x - 0.07 * loose * (1.0 + sin(t + 1.0)), -q.y, 0.26 * loose * sin(t - q.y * 2.1 - q.x) + k)
			_cloth_on(pen, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 3.0), Vector2(0, 3.0)], at, col)
			pen.both([Vector2(0.04, 0.3), Vector2(0.96, 0.3), Vector2(0.96, 0.42), Vector2(0.04, 0.42)], at, band, 1)
			pen.both([Vector2(0.04, 2.5), Vector2(0.96, 2.5), Vector2(0.96, 2.84), Vector2(0.04, 2.84)], at, band, 1)
			_crest(pen, Vector2(0.5, 1.15), 0.36, at, mask)
		"pennant":
			var at := func(q: Vector2, k: float) -> Vector3:
				return Vector3(q.x * 0.97, -q.y - q.x * q.x * 0.1, 0.2 * q.x * sin(t - q.x * 3.4) + k)
			_cloth_on(pen, [Vector2(0, 0), Vector2(1.25, 0.32), Vector2(1.25, 0.5), Vector2(0, 0.8)], at, col)
			_crest(pen, Vector2(0.36, 0.41), 0.22, at, mask)
		"streamer":
			var at := func(q: Vector2, k: float) -> Vector3:
				return Vector3(q.x * 0.95, -q.y - q.x * q.x * 0.04 + 0.07 * q.x * sin(t - q.x * 2.6), 0.17 * q.x * sin(t * 1.0 - q.x * 2.3 + 1.2) + k)
			_cloth_on(pen, [Vector2(0, 0), Vector2(2.1, 0.06), Vector2(2.1, 0.15), Vector2(0, 0.2)], at, col)
			pen.both([Vector2(0.5, 0.035), Vector2(0.72, 0.04), Vector2(0.72, 0.165), Vector2(0.5, 0.17)], at, band, 1)
		"drape":
			# Tied up in five places along the rail; it only ever swings out from the wall.
			var at := func(q: Vector2, k: float) -> Vector3:
				var sag := 0.07 * absf(sin(q.x / 3.2 * PI * 4.0)) * (1.0 - q.y)
				return Vector3(q.x, -q.y - sag, 0.03 + 0.11 * q.y * (1.0 + sin(t - q.x * 2.4)) + k)
			_cloth_on(pen, [Vector2(-1.6, 0), Vector2(1.6, 0), Vector2(1.6, 1.0), Vector2(-1.6, 1.0)], at, col)
			pen.both([Vector2(-1.57, 0.72), Vector2(1.57, 0.72), Vector2(1.57, 0.84), Vector2(-1.57, 0.84)], at, band, 1)
			_crest(pen, Vector2(0, 0.4), 0.3, at, mask)
	_cloth[key][f] = pen.mesh()
	return _cloth[key][f]


## The cloth itself with an ink line along its edge.
static func _cloth_on(pen: Pen, poly: Array, at: Callable, col: Color) -> void:
	pen.both(poly, at, col, 0)
	var n := poly.size()
	var mid: Vector2 = poly.reduce(func(a: Vector2, b: Vector2) -> Vector2: return a + b) / n
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var inward := (b - a).orthogonal().normalized() * EDGE
		if inward.dot(mid - a) < 0.0:
			inward = -inward
		pen.both([a, b, b + inward, a + inward], at, INK, 1)


static func _crest(pen: Pen, c: Vector2, r: float, at: Callable, mask: String) -> void:
	for l: Array in [[INK, 1.08], [PAPER, 1.0]]:
		pen.both(range(18).map(func(i: int) -> Vector2: return c + Vector2.from_angle(TAU * i / 18.0) * r * l[1]), at, l[0], 2 if l[0] == INK else 3)
	for l: Array in Pieces.MASK[mask]:
		var poly: Array = []
		for i in range(0, l[1].size(), 2):
			poly.append(c + Vector2(l[1][i], l[1][i + 1]) * r * 0.66)
		pen.both(poly, at, Color(String(l[0])), 4 if l == Pieces.MASK[mask][0] else 5)


# ---------------------------------------------------------------- the pen

## Shapes in one mesh, their colours in the vertices. What it turns is smooth, so that the ink round it stays closed.
class Pen:
	const FINE := 0.22  # no side of a triangle on cloth is longer
	const LIFT := 0.008
	var at := Transform3D.IDENTITY
	var count := 0
	var _v := PackedVector3Array()
	var _n := PackedVector3Array()
	var _c := PackedColorArray()

	## A triangle, clockwise as seen.
	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, normals: Array = []) -> void:
		var q := [at * a, at * b, at * c]
		var flat_n: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
		for i in 3:
			_v.append(q[i])
			_n.append((at.basis * (normals[i] as Vector3)).normalized() if not normals.is_empty() else flat_n)
			_c.append(col)
		count += 1

	func box(p: Vector3, s: Vector3, col: Color, _round := true) -> void:
		for axis in 3:
			for side in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = side
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				var w := n.cross(u)
				var h := s * 0.5
				var q: Array = [(n + u + w) * h, (n + u - w) * h, (n - u - w) * h, (n - u + w) * h]
				# Corners' normals point out from the middle: the ink line then has no gap at the edges.
				var k: Array = q.map(func(o: Vector3) -> Vector3: return (n * 2.2 + o.sign()).normalized())
				tri(p + q[0], p + q[1], p + q[2], col, [k[0], k[1], k[2]])
				tri(p + q[0], p + q[2], p + q[3], col, [k[0], k[2], k[3]])

	## Rings of `sides` corners, [radius, height] from the foot up. `cols`: one colour, or one for each band.
	func turned(p: Vector3, rings: Array, cols: Variant, sides := 8) -> void:
		var last := rings.size() - 1
		for i in last:
			var col: Color = cols[mini(i, cols.size() - 1)] if cols is Array else cols
			for k in sides:
				var a := TAU * k / sides
				var b := TAU * (k + 1) / sides
				var q := [_on(rings[i], a), _on(rings[i + 1], a), _on(rings[i + 1], b), _on(rings[i], b)]
				var lean: float = rings[i][0] - rings[i + 1][0]
				var rise: float = maxf(rings[i + 1][1] - rings[i][1], 0.001)
				var na := Vector3(sin(a) * rise, lean, cos(a) * rise).normalized()
				var nb := Vector3(sin(b) * rise, lean, cos(b) * rise).normalized()
				tri(p + q[0], p + q[1], p + q[2], col, [na, na, nb])
				tri(p + q[0], p + q[2], p + q[3], col, [na, nb, nb])
		var top: Color = cols[-1] if cols is Array else cols
		for k in sides:
			var a := TAU * k / sides
			var b := TAU * (k + 1) / sides
			tri(p + Vector3(0, rings[last][1], 0), p + _on(rings[last], b), p + _on(rings[last], a), top)

	static func _on(ring: Array, a: float) -> Vector3:
		return Vector3(sin(a) * ring[0], ring[1], cos(a) * ring[0])

	## A shape on cloth, seen from both sides: points as cut (y down), `to` lays one of them in the air, `up` layers over the cloth.
	func both(poly: Array, to: Callable, col: Color, up: float) -> void:
		for face in [1.0, -1.0]:
			_lay(PackedVector2Array(poly), to, col, face, face * up * LIFT)

	## A shape given as numbers, [x, y, x, y...], on one side only.
	func flat(pts: Array, to: Callable, col: Color, up: float) -> void:
		var poly := PackedVector2Array()
		for i in range(0, pts.size(), 2):
			poly.append(Vector2(pts[i], pts[i + 1]))
		var order := Geometry2D.triangulate_polygon(poly)
		var out: Vector3 = to.call(Vector2.ZERO, 1.0) - to.call(Vector2.ZERO, 0.0)
		for i in range(0, order.size(), 3):
			_out(to.call(poly[order[i]], up), to.call(poly[order[i + 1]], up), to.call(poly[order[i + 2]], up), col, out)

	func _lay(poly: PackedVector2Array, to: Callable, col: Color, face: float, up: float) -> void:
		var todo: Array = []
		var order := Geometry2D.triangulate_polygon(poly)
		for i in range(0, order.size(), 3):
			todo.append([poly[order[i]], poly[order[i + 1]], poly[order[i + 2]]])
		while not todo.is_empty():
			var q: Array = todo.pop_back()
			var far := 0
			for i in 3:
				if q[i].distance_to(q[(i + 1) % 3]) > q[far].distance_to(q[(far + 1) % 3]):
					far = i
			var a: Vector2 = q[far]
			var b: Vector2 = q[(far + 1) % 3]
			var c: Vector2 = q[(far + 2) % 3]
			if a.distance_to(b) > FINE:
				var m := (a + b) * 0.5
				todo.append([a, m, c])
				todo.append([m, b, c])
			else:
				_out(to.call(a, up), to.call(b, up), to.call(c, up), col, Vector3(0, 0, face))

	func _out(a: Vector3, b: Vector3, c: Vector3, col: Color, way: Vector3) -> void:
		if (c - a).cross(b - a).dot(way) < 0.0:
			tri(a, c, b, col)
		else:
			tri(a, b, c, col)

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v
		a[Mesh.ARRAY_NORMAL] = _n
		a[Mesh.ARRAY_COLOR] = _c
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

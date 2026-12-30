extends RefCounted
## ---- Toffley's new quarters: Wells Road, Brook Street and Lido Bank (docs/CITIES.md). In the east's pack; overworld_terrain.gd loads it for chunks near its pads
## (STEP_TCITY) and calls build() once a chunk.
## Made as overworld_salt.gd makes Saltcote, with overworld_toff.gd's shapes: one mesh a chunk with its colours in the
## vertices, one more for lit panes and lanterns. Both tiers get the same solids; the desktop tier (Kit.dressed) adds the
## ribs on the roofs, the lattice in the windows, the small dressing.
## A building is drawn in a frame of its own: its foot's middle, +z out of its front. Colonnade, decks and roofs hold a body.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")

const LAMP := Color("#FFB347")
const OAK := Color("#6B5648")
const OAK_LIT := Color("#8A705E")
const PLASTER := Color("#CFC8B8")
const TILE := Color("#333E66")
const TILE_LIT := Color("#53618E")
const STRAW := Color("#C9B27C")
const EARTH := Color("#4B4A52")
const SPA := Color("#5B86C4")  # the water, which ought not to be blue

## ---- Wells Road. The pagoda's middle; the crescent's, with how far its fronts stand from it; the dojo's hall and yard.
const PAGODA := Vector2(268, 47.8)
const CRES := Vector2(268, 50.4)
const CRES_R := 11.4
## [angle in degrees (270 is north), width, depth, storeys over the ground floor, look].
const CRES_ROW := [[197.0, 4.3, 5.4, 1, 0], [218.6, 4.3, 5.8, 2, 1], [240.2, 4.3, 5.4, 3, 2], [299.8, 4.3, 5.8, 2, 3], [321.4, 4.3, 5.4, 3, 4], [343.0, 4.3, 5.6, 1, 5]]
## The other houses: [x, z, turn in degrees (0: front to the south), width, depth, storeys, look].
const VILLAS := [[285.4, 71.2, 232.0, 5.4, 5.6, 2, 6], [276.4, 76.4, 184.0, 6.2, 5.4, 1, 7]]
const HALL := Vector2(261.5, 77.2)
const YARD := [Vector2(261.5, 63.6), 8.2, 77.0]  # the gate's middle, half the width, where the side walls end
const STRAWS := [[255.6, 66.8], [255.4, 70.2], [257.8, 71.8], [267.2, 71.4]]

## ---- Brook Street, along Land.ROADS' last road. The arcade's shops, [middle x, storeys, look]; their fronts, the posts before them.
const SHOPS := [[375.95, 1, 1], [379.85, 2, 2], [383.75, 2, 5], [387.65, 1, 4], [391.55, 2, 3]]
const SHOP_W := 3.9
const FRONT := 53.6
const POSTS := 57.0
const WALK_TOP := 3.5  # the colonnade's roof, over the ground
const FORGE := Vector2(400.2, 53.6)
const GUILD := Vector2(393.5, 74.2)
const ARCH := [Vector2(374.0, 62.0), -63.4, 8.2]
## Market stalls: [x, z, turn in degrees, cloth].
const STALLS := [[378.6, 67.0, 180.0, 0], [384.7, 67.4, 172.0, 1], [404.6, 65.6, 236.0, 2]]
const BOARD := [Vector2(400.5, 66.2), 180.0]  # the notice board (overworld_board.gd), and which way it reads
const WELL := Vector2(405.6, 60.4)
## Lanterns on ropes over the street: x, from the shops' upper walls to a pole on the south side.
const STRINGS := [380.6, 387.0, 393.4]

## ---- Lido Bank (docs/CITIES.md, "Round five"), in a frame of its own (_bank): u along the river, v away from it, from Land.LIDO.
const LIDO_TURN := -13.5
const POOL_AT := Vector2(-1.5, -0.4)
const POOL_R := Vector2(5.0, 3.1)
const SPOUT := 0.4  # where the trough comes in, along the pool
const STRIPES := [Color("#2B3868"), Color("#94382C"), Color("#A07C35")]  # what Saltcote's three vats put in the river
## The changing huts, the screen's panels and the deckchairs: [u, v, turn in degrees (0: facing away from the river)].
const HUTS := [[-9.6, 4.6, 143.0], [-6.9, 5.9, 160.0], [-4.0, 6.6, 172.0], [-1.1, 6.6, 184.0], [1.8, 6.0, 197.0]]
const SCREENS := [[-5.9, -5.3, 14.0], [-3.6, -5.6, 0.0], [-1.3, -5.6, 0.0], [1.3, -5.6, 0.0], [3.6, -5.2, -16.0]]
const CHAIRS := [[5.3, 2.7, 215.0], [6.5, 1.8, 235.0]]
const WATCH := Vector2(4.8, -3.0)
const STAND_AT := Vector2(9.4, -5.7)
## The Lido's small things: [u, v, turn], in the order _lido draws them. All but the last two stand on phones too, drawn plainly.
const BITS := [[-10.9, -3.2, 45.0], [3.69, 5.84, 197.0], [2.7, -5.0, 0.0], [-7.2, -4.2, 40.0], [9.5, 1.45, 186.0], [-5.9, -5.3, 14.0], [-4.0, 6.6, 172.0]]

## Lantern posts: [x, z, turn in degrees of the arm].
const LAMPS := [[257.6, 52.4, 90], [279.6, 54.4, 90], [287.4, 55.2, 90], [272.6, 62.0, -90], [281.4, 63.2, -90], [290.2, 63.8, -90], [251.6, 60.8, -90],
	[395.8, 65.2, 90], [404.4, 56.4, 180], [274.3, 21.9, 20], [291.6, 27.7, 200], [305.4, 20.8, -90]]
## Pines bent like bonsai: [x, z, size, turn in degrees, model of the desktop tier].
const PINES := [[268.2, 37.6, 1.3, 30, "pine_tall"], [253.4, 50.6, 1.0, 200, "pine_low"], [283.6, 50.6, 1.0, 80, "pine_wind"], [251.0, 66.0, 1.1, 140, "pine_wind"],
	[271.4, 71.4, 0.9, 250, "pine_low"], [289.6, 77.0, 1.2, 320, "pine_low"], [404.8, 69.6, 1.2, 60, "pine_low"], [371.4, 53.8, 1.1, 160, "pine_wind"], [383.0, 76.0, 1.1, 300, "pine_low"],
	[271.5, 24.3, 1.2, 200, "pine_wind"], [289.5, 31.5, 1.0, 40, "pine_low"], [279.0, 14.2, 0.9, 300, "pine_low"]]
## Where two of the cities' fights are (docs/CITIES.md, "The three fights"): the parked bath chair of `chair_rank`, and the platform and the
## ballot box of `mayoring`. The foes stand clear of them.
const CHAIR := Vector2(296.4, 81.0)
const HUSTINGS := Vector2(403.4, 108.6)
const BALLOT := Vector2(408, 104)
## Set stones: [x, z, width, depth] from a corner.
const SETTS := [[261.6, 51.6, 12.8, 2.6], [259.6, 64.3, 3.2, 7.8], [258.6, 61.6, 5.8, 2.6], [273.2, 62.4, 7.8, 6.6], [374.0, 53.7, 19.5, 4.2], [377.0, 58.2, 25.0, 5.6], [396.8, 51.4, 6.8, 5.6], [388.0, 64.2, 7.6, 3.6],
	[266.0, 54.2, 4.0, 1.4], [260.0, 59.1, 3.2, 2.5], [275.0, 60.2, 3.2, 2.2], [377.4, 63.9, 10.4, 1.9], [402.0, 58.6, 2.5, 4.8], [374.0, 45.2, 19.5, 2.1], [374.9, 58.3, 2.1, 2.4], [376.2, 60.7, 0.8, 1.6]]
## Worn paving along a road's line: [from, to, width].
const RUNS := [[Vector2(252.6, 56.2), Vector2(290.4, 59.5), 3.6], [Vector2(367.0, 65.5), Vector2(375.8, 61.1), 4.8],
	[Vector2(319.4, 28.4), Vector2(315.0, 24.0), 3.2], [Vector2(314.8, 23.8), Vector2(291.6, 23.6), 2.6], [Vector2(277.1, 24.0), Vector2(289.0, 26.8), 2.4], [Vector2(291.7, 19.1), Vector2(290.2, 25.7), 2.2]]
## Small things of the desktop tier (overworld_dress.gd `prop`): [kind, x, z, turn in degrees].
const PROPS := [["bench", 274.0, 67.6, 40], ["bench", 280.2, 66.4, 280], ["toro", 263.0, 53.0, 0], ["toro", 273.4, 53.8, 0], ["toro", 258.6, 62.4, 0], ["toro", 264.6, 62.4, 0],
	["barrel", 279.8, 73.4, 0], ["crate", 280.6, 74.4, 20], ["bench", 262.4, 42.4, 60], ["bench", 273.8, 42.6, 300],
	["barrel", 376.6, 54.2, 0], ["crate", 379.0, 54.3, 8], ["sack", 387.0, 54.2, 0], ["sack", 387.7, 54.1, 50], ["barrel", 391.6, 54.2, 0], ["crate", 392.6, 54.4, 15],
	["barrel", 403.0, 52.2, 0], ["crate", 396.9, 52.0, 12], ["sack", 381.0, 68.2, 20], ["crate", 376.6, 68.2, 20], ["crate", 377.3, 69.0, 50], 
	["cart", 383.6, 71.6, 70], ["crate", 401.8, 70.6, 10], ["crate", 402.4, 71.8, 40], ["sack", 402.4, 69.6, 0],
	["barrel", 376.8, 46.9, 0], ["crate", 384.7, 46.8, 10], ["sack", 388.4, 47.0, 0], ["sack", 389.1, 46.8, 60], ["bench", 392.4, 46.7, 180],
	["toro", 277.6, 17.0, 0], ["toro", 293.2, 17.6, 0], ["bench", 278.0, 23.6, 150], ["barrel", 279.0, 27.4, 0], ["crate", 284.7, 29.2, 20]]


## Whether scatter may stand at `p` (the pads themselves are kept clear by overworld_terrain.gd).
static func open(_p: Vector2) -> bool:
	return true


## A chunk's share: whatever has its middle in `rect`.
static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	if rect.has_point(Vector2(303, 11)) and ow.get_node_or_null("Crossing") == null:  # Olive's crossing of the Wharr
		var cross: Node3D = (load("res://scripts/crossing.gd") as GDScript).new()
		cross.name = "Crossing"
		cross.ow = ow
		ow.add_child(cross)
	var o := Toff._new()
	var lamps := Toff._new()
	_wells(chunk, rect, o, lamps)
	_brook(chunk, rect, o, lamps)
	_lido(chunk, rect, o, lamps)
	for l in LAMPS:
		if rect.has_point(Vector2(l[0], l[1])):
			_lamp_post(chunk, o, lamps, _frame(l[0], l[1], l[2]))
	var mo := Toff.models()
	for p in PINES:
		if rect.has_point(Vector2(p[0], p[1])):
			if mo == null:
				Toff._pine(o, Toff._at(p[0], p[1]), p[2], deg_to_rad(p[3]))
			else:
				mo.pine(o, p[4], Toff._at(p[0], p[1]), deg_to_rad(p[3]), p[2])
			chunk.obstacles.append(Vector3(p[0], p[1], 0.45 * float(p[2])))
	if rect.has_point(CHAIR):
		_bath_chair(chunk, o, _frame(CHAIR.x, CHAIR.y, 215.0))
	if rect.has_point(HUSTINGS):
		_hustings(chunk, o, _frame(HUSTINGS.x, HUSTINGS.y, 136.0))
	if rect.has_point(BALLOT):
		_ballot(chunk, o, _frame(BALLOT.x, BALLOT.y, 116.0))
	_setts(rect, o)
	if Kit.dressed():
		for p in PROPS:
			if rect.has_point(Vector2(p[1], p[2])):
				Toff._add(o, Kit.dress().prop(p[0]), _frame(p[1], p[2], p[3]))
	if Kit.dressed():
		(load("res://land/gags.gd") as GDScript).call(&"place", chunk, rect)  # what the cities' quests talk about, standing about
	Toff._commit(chunk, o, Kit.baked_mat(), true)
	Toff._commit(chunk, lamps, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0), false)


# ---------------------------------------------------------------- shapes

static func _frame(x: float, z: float, turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Toff._at(x, z))


static func _at(f: Transform3D, x: float, y: float, z: float) -> Transform3D:
	return f * Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## `f` turned to one of its four sides: 0 front, 1 its +x, 2 back, 3 its -x.
static func _side(f: Transform3D, side: int) -> Transform3D:
	return f * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO)


## A solid in the frame f: its middle, size, bottom and top over the frame's foot.
static func _solid(chunk: Dictionary, f: Transform3D, x: float, z: float, w: float, d: float, low: float, top: float, rise := 0.0) -> void:
	var p := f * Vector3(x, 0, z)
	chunk.solids.append(Solids.box(p.x, p.z, atan2(-f.basis.x.z, f.basis.x.x), w, d, -INF if low == -INF else f.origin.y + low, f.origin.y + top, rise))


static func _post_at(chunk: Dictionary, p: Vector3, r: float) -> void:
	chunk.obstacles.append(Vector3(p.x, p.z, r))


## A roof on its eaves' middle: w by d there, hipped in to a ridge `ridge` long, h up. It is steep at the top and eases out to the eaves,
## whose corners rise by `curl` and end in a horn.
static func _sweep(o: Array, f: Transform3D, w: float, d: float, h: float, ridge: float, curl: float, col := TILE) -> void:
	var fine: bool = Kit.dressed()
	var bands := 4 if fine else 2
	var steps := 6 if fine else 4
	var mid := f * Vector3(0, h * 0.3, 0)
	var spot := func(side: int, t: float, u: float) -> Vector3:
		var k := pow(absf(u), 3.0) * (1.0 - t) * (1.0 - t)
		var hx := lerpf(w * 0.5, ridge * 0.5, t) + 0.3 * curl * k
		var hz := lerpf(d * 0.5, 0.0, t) + 0.3 * curl * k
		var y := h * (0.28 * t + 0.72 * t * t) + curl * k
		var p := Vector3(u * hx, y, hz) if side % 2 == 0 else Vector3(hx, y, -u * hz)
		return f * (p if side < 2 else Vector3(-p.x, p.y, -p.z))
	for side in 4:
		var out: Vector3 = f.basis * [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
		var last: Array = []
		for i in bands + 1:
			var row: Array = []
			for j in steps + 1:
				row.append(spot.call(side, float(i) / bands, float(j) / steps * 2.0 - 1.0))
			if i > 0:
				for j in steps:
					Toff._quad(o, last[j], last[j + 1], row[j + 1], row[j], out + f.basis.y, col if i % 2 else col.lerp(TILE_LIT, 0.3), mid)
			else:
				# The eaves' thick edge and the dark underside.
				var drop := f.basis.y * -0.16
				for j in steps:
					Toff._quad(o, row[j], row[j + 1], row[j + 1] + drop, row[j] + drop, out, TILE_LIT, mid)
					Toff._tri(o, row[j] + drop, row[j + 1] + drop, f * Vector3(0, -0.1, 0), -f.basis.y, Toff.INK.lightened(0.04), mid)
			last = row
		if fine:
			# Lines of round tiles down the slope.
			var span := w if side % 2 == 0 else d
			var top := ridge if side % 2 == 0 else 0.0
			var n := int(span * 0.5 / 0.62)
			for i in range(-n + 1, n):
				var px := i * 0.62
				var end := clampf((span * 0.5 - absf(px)) / maxf(span * 0.5 - top * 0.5, 0.01), 0.0, 1.0)
				var a: Vector3 = spot.call(side, 0.0, px / (span * 0.5))
				for k in [0.5, 1.0]:
					var t: float = end * k
					var b: Vector3 = spot.call(side, t, clampf(px / maxf(lerpf(span * 0.5, top * 0.5, t), 0.01), -1.0, 1.0))
					if a.distance_to(b) > 0.1:
						_rib(o, a, b, f.basis.y, 0.12)
					a = b
	# The four hips, each with its horn, and the ridge.
	for q in [[0, -1.0], [0, 1.0], [2, -1.0], [2, 1.0]]:
		var a: Vector3 = spot.call(q[0], 0.0, q[1])
		var b: Vector3 = spot.call(q[0], 0.28, q[1])
		Toff._bar(o, a, a + (a - b).normalized() * 0.3 + f.basis.y * (0.08 + 0.16 * curl), 0.12, TILE_LIT)
		for t in [0.28, 0.6, 0.98]:
			b = spot.call(q[0], t, q[1])
			Toff._bar(o, a, b, 0.17, TILE_LIT)
			a = b
	if ridge > 0.3:
		Toff._bar(o, f * Vector3(-ridge * 0.5 - 0.2, h + 0.06, 0), f * Vector3(ridge * 0.5 + 0.2, h + 0.06, 0), 0.26, TILE_LIT)
		for s in [-1.0, 1.0]:
			Toff._bar(o, f * Vector3(s * (ridge * 0.5 + 0.1), h, 0), f * Vector3(s * (ridge * 0.5 + 0.34), h + 0.62, 0), 0.2, Toff.INK)


## A line of round tiles down a roof from b to a, as two slopes: `up` is out of the roof, w its width.
static func _rib(o: Array, a: Vector3, b: Vector3, up: Vector3, w: float) -> void:
	var side := (b - a).cross(up).normalized() * w * 0.5
	var lift := up * w * 0.6
	var mid := (a + b) * 0.5 - up * 0.4
	for s in [-1.0, 1.0]:
		Toff._quad(o, a + side * s, b + side * s, b + lift, a + lift, side * s + lift, TILE_LIT.darkened(0.1), mid)


## A finial of brass on a pointed roof.
static func _finial(o: Array, at: Vector3, k: float) -> void:
	Toff._lathe(o, at, [[0.3 * k, -0.1 * k], [0.36 * k, 0.15 * k], [0.12 * k, 0.3 * k], [0.1 * k, 0.6 * k], [0.24 * k, 0.72 * k], [0.09 * k, 0.86 * k], [0.18 * k, 1.05 * k], [0.05 * k, 1.2 * k], [0.0, 1.9 * k]],
		8 if Kit.dressed() else 5, [TILE_LIT, TILE_LIT, Toff.BRASS])


## A lean-to roof along a wall: w wide, from the wall (z 0, `rise` up) out to z `out`, its two ends curled.
static func _pent(o: Array, f: Transform3D, w: float, out: float, rise: float, curl: float) -> void:
	var fine: bool = Kit.dressed()
	var n := maxi(4, int(w / 2.5)) if fine else 4
	var mid := f * Vector3(0, -0.4, out * 0.3)
	var rows: Array = []
	for t in [0.0, 0.5, 1.0]:
		var row: Array = []
		for j in n + 1:
			var u := float(j) / n * 2.0 - 1.0
			row.append(f * Vector3(u * w * 0.5, rise * (1.0 - t) * (1.0 - 0.3 * t) + curl * pow(absf(u), 6.0 if w > 8.0 else 3.0) * t, out * t))
		rows.append(row)
	for i in 2:
		for j in n:
			Toff._quad(o, rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j], f.basis * Vector3(0, 1, 0.4), TILE if i else TILE.lerp(TILE_LIT, 0.3), mid)
			var d := f.basis.y * -0.12
			Toff._quad(o, rows[i][j] + d, rows[i][j + 1] + d, rows[i + 1][j + 1] + d, rows[i + 1][j] + d, f.basis * Vector3(0, -1, 0), Toff.INK.lightened(0.04), mid + f.basis.y * 3.0)
	for j in n:
		Toff._bar(o, rows[2][j] - f.basis.y * 0.06, rows[2][j + 1] - f.basis.y * 0.06, 0.15, TILE_LIT)
	for j in ([0, n] if not fine else range(n + 1)):
		for i in 2:
			Toff._bar(o, rows[i][j] + f.basis.y * 0.02, rows[i + 1][j] + f.basis.y * 0.02, 0.15 if j in [0, n] else 0.1, TILE_LIT)
	if fine:
		var m := int(w / 0.62)
		for j in m:
			var x := (float(j) + 0.5) / m * w - w * 0.5
			_rib(o, f * Vector3(x, rise, 0), f * Vector3(x, rise * 0.425, out * 0.5), f.basis.y, 0.11)


static func _lantern(o: Array, lamps: Array, at: Vector3, r := 0.2, red := false) -> void:
	Toff._lathe(o if red else lamps, at, [[r * 0.5, 0.0], [r, r * 0.5], [r, r * 1.7], [r * 0.5, r * 2.2]], 8 if Kit.dressed() else 5, [Toff.RED if red else LAMP])
	for y in [-0.05, r * 2.2]:
		Toff._box(o, at + Vector3.UP * y, Vector3(r * 1.1, 0.06, r * 1.1), Toff.INK)


## A rope from a to b with n lanterns on it.
static func _string(o: Array, lamps: Array, a: Vector3, b: Vector3, sag: float, n: int) -> void:
	var last := a
	for k in range(1, n + 2):
		var t := float(k) / (n + 1)
		var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		Toff._bar(o, last, p, 0.045, Toff.INK)
		if k <= n:
			_lantern(o, lamps, p - Vector3.UP * 0.62, 0.21, k % 3 == 2)
		last = p


## A post with an arm that curls up and out along f's +x, and its lantern.
static func _lamp_post(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D) -> void:
	Toff._block(o, _at(f, 0, -0.2, 0), 0.42, 0.5, 0.42, Toff.SLATE, 0.9, Toff.GRIT_LIT)
	Toff._block(o, _at(f, 0, 0.2, 0), 0.17, 3.1, 0.17, Toff.INK, 0.8)
	Toff._bar(o, f * Vector3(-0.35, 3.0, 0), f * Vector3(0.45, 3.2, 0), 0.12, Toff.INK)
	Toff._bar(o, f * Vector3(0.45, 3.2, 0), f * Vector3(0.95, 3.6, 0), 0.1, Toff.INK)
	Toff._bar(o, f * Vector3(0.7, 3.4, 0), f * Vector3(0.7, 2.95, 0), 0.04, Toff.INK)
	_lantern(o, lamps, f * Vector3(0.7, 2.42, 0), 0.24)
	_post_at(chunk, f.origin, 0.2)


## A paper window on a wall's face (f: the sill's middle, +z out), lit or dark, in an ink frame.
static func _pane(o: Array, lamps: Array, f: Transform3D, w: float, h: float, lit: bool) -> void:
	var mid := f * Vector3(0, h * 0.5, -1)
	var z := 0.07 if Kit.dressed() else 0.03
	Toff._quad(lamps if lit else o, f * Vector3(-w * 0.5, 0, z), f * Vector3(w * 0.5, 0, z), f * Vector3(w * 0.5, h, z), f * Vector3(-w * 0.5, h, z), f.basis.z, Toff.INDIGO, mid)
	if not Kit.dressed():
		return
	for y in [-0.09, h]:
		Toff._block(o, _at(f, 0, y, 0.04), w + 0.2, 0.09, 0.13, Toff.INK)
	for s in [-1.0, 1.0]:
		Toff._block(o, _at(f, s * (w * 0.5 + 0.05), 0, 0.04), 0.1, h, 0.13, Toff.INK)
	var n := maxi(1, int(round(w / 0.42)) - 1)
	for i in n:
		Toff._block(o, _at(f, w * (float(i + 1) / (n + 1) - 0.5), 0, 0.07), 0.045, h, 0.04, Toff.INK)
	Toff._block(o, _at(f, 0, h * 0.6, 0.07), w, 0.05, 0.04, Toff.INK)
	Toff._block(o, _at(f, 0, -0.2, 0.1), w + 0.36, 0.11, 0.3, Toff.SLATE)


## Cloth in n strips hung from f's middle, w wide in all, h long.
static func _cloth(o: Array, f: Transform3D, w: float, h: float, n: int, cols: Array) -> void:
	var each := w / n
	for i in n:
		var l := h * (1.0 - 0.09 * (i % 2))
		Toff._bar(o, f * Vector3((i + 0.5) * each - w * 0.5, 0, 0), f * Vector3((i + 0.5) * each - w * 0.5, 0.05, 0), each, Toff.INK)
		var g := f * Transform3D(Basis(Vector3.RIGHT, -0.05 + 0.1 * (i % 2)), Vector3((i + 0.5) * each - w * 0.5, 0, 0))
		Toff._block(o, _at(g, 0, -l, 0), each - 0.05, l, 0.04, cols[i % cols.size()])


## A long banner on a bracket out of a wall (f: the bracket's root), with an ink ring on it.
static func _banner(o: Array, f: Transform3D, l: float, col: Color) -> void:
	Toff._bar(o, f * Vector3(0, 0, 0), f * Vector3(0, 0.08, 1.0), 0.08, Toff.INK)
	Toff._block(o, _at(f, 0, -l, 0.56), 0.05, l, 0.62, col)
	for i in 8:
		var a := Vector2.from_angle(TAU * i / 8.0) * 0.2
		var b := Vector2.from_angle(TAU * (i + 1.1) / 8.0) * 0.2
		Toff._bar(o, f * Vector3(0, a.y - l * 0.42, a.x + 0.56), f * Vector3(0, b.y - l * 0.42, b.x + 0.56), 0.075, Toff.PAPER if col != Toff.PAPER else Toff.INK)
	Toff._block(o, _at(f, 0, -l - 0.07, 0.56), 0.07, 0.07, 0.7, Toff.INK)


## ---- A tall house: a gritstone ground floor, storeys of plaster and ink timber over it, each leaning out a hand past the last,
## and a curled roof. `bare`: which of its sides (1: +x, 3: -x) no other house stands against; 5 or 7: only its top storey looks over the neighbour. `shop`: its ground floor is a shop front under the arcade.
static func _house(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D, w: float, d: float, storeys: int, look: int, bare: Array, shop := false) -> void:
	var fine: bool = Kit.dressed()
	var low := 0.0
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p := f * Vector3(c.x * w * 0.5, 0, c.y * d * 0.5)
		low = minf(low, Land.height(p.x, p.z) - f.origin.y)
	var tone: Color = [Toff.GRIT, Toff.GRIT.lerp(Toff.SLATE, 0.6), Toff.GRIT.lerp(Toff.INDIGO, 0.35)][look % 3]
	var wall: Color = PLASTER.lerp([Toff.SLATE, Toff.PAPER, OAK_LIT][look % 3], 0.16 + 0.05 * (look % 4))
	var y := 3.1
	Toff._block(o, _at(f, 0, low - 0.6, 0), w + 0.04, 1.0 - low, d + 0.16, Toff.SLATE.darkened(0.15), 1.0, Toff.GRIT_LIT)
	Toff._block(o, f, w, y, d, tone)
	if fine:
		# Long stones at the corners and here and there in the face.
		for i in 6:
			for s in [-1.0, 1.0]:
				Toff._block(o, _at(f, s * (w * 0.5 - 0.2 - 0.09 * (i % 2)), 0.42 + 0.44 * i, d * 0.5), 0.4 + 0.18 * (i % 2), 0.4, 0.1, tone.lerp(Toff.GRIT_LIT, 0.35 + 0.2 * ((i + look) % 2)))
		for s: int in bare:
			if s > 3:
				continue
			var e := _side(f, s)
			_pane(o, lamps, _at(e, d * 0.2, 1.1, w * 0.5), 1.1, 1.3, look % 2 == 0)
			for i in 6:
				for x in [-1.0, 1.0]:
					Toff._block(o, _at(e, x * (d * 0.5 - 0.2 - 0.09 * (i % 2)), 0.42 + 0.44 * i, w * 0.5), 0.4 + 0.18 * (i % 2), 0.4, 0.1, tone.lerp(Toff.GRIT_LIT, 0.35 + 0.2 * ((i + look) % 2)))
			for i in 7:
				Toff._block(o, _at(e, 0.9 * sin(i * 2.3) * d * 0.36, 0.45 + 0.36 * i, w * 0.5), 0.62, 0.26, 0.06, tone.lerp(Toff.GRIT_LIT, 0.25))
	if fine:
		_pane(o, lamps, _at(_side(f, 2), -w * 0.2, 1.2, d * 0.5 + 0.02), 1.0, 1.1, look % 2 == 1)
		var e := _at(_side(f, 2), w * 0.22, 0.3, d * 0.5 + 0.02)
		Toff._block(o, e, 1.36, 2.24, 0.12, Toff.INK)
		Toff._block(o, _at(e, 0, 0, 0.05), 1.08, 2.08, 0.12, [OAK, Toff.INDIGO, Toff.PINE.darkened(0.3)][look % 3])
		Toff._block(o, _at(e, 0, -0.8, 0.3), 1.6, 0.85, 0.6, Toff.SLATE, 1.0, Toff.GRIT_LIT)
		_pent(o, _at(e, 0, 2.3, 0), 1.7, 0.7, 0.3, 0.12)
		for i in 7:
			Toff._block(o, _at(_side(f, 2), sin(i * 2.3 + look) * w * 0.36, 0.45 + 0.36 * i, d * 0.5), 0.62, 0.26, 0.06, tone.lerp(Toff.GRIT_LIT, 0.25))
	var side := -1.0 if look % 2 else 1.0
	if shop:
		_shop_front(o, lamps, _at(f, 0, 0, d * 0.5), w, look)
	else:
		# The door in its recess, split cloth over it, a step, a lantern; the big window beside it.
		var g := _at(f, side * w * 0.23, 0.4, d * 0.5)
		Toff._block(o, _at(g, 0, 0, 0.0), 1.42, 2.3, 0.14, Toff.INK)
		Toff._block(o, _at(g, 0, 0, 0.03), 1.1, 2.12, 0.14, [Toff.PINE.darkened(0.3), Toff.INDIGO, Toff.RED.darkened(0.25)][look % 3])
		_cloth(o, _at(g, 0, 2.2, 0.26), 1.3, 0.8, 3, [Toff.INDIGO, Toff.PAPER] if look % 2 else [Toff.PAPER, Toff.INDIGO.lightened(0.1)])
		for i in 2:
			Toff._block(o, _at(g, 0, -0.9, 0.3 + 0.34 * i), 1.7 - 0.0 * i, 0.9 - 0.2 * i, 0.42, Toff.SLATE, 1.0, Toff.GRIT_LIT)
		_lantern(o, lamps, g * Vector3(-side * 0.95, 1.5, 0.3), 0.17)
		var b := _at(f, -side * w * 0.24, 0.85, d * 0.5)
		Toff._block(o, _at(b, 0, -0.5, 0.18), 1.7, 0.42, 0.5, Toff.SLATE, 1.0, Toff.GRIT_LIT)
		Toff._block(o, _at(b, 0, -0.08, 0.14), 1.6, 1.66, 0.42, Toff.INK)
		_pane(o, lamps, _at(b, 0, 0.06, 0.35), 1.34, 1.4, true)
		_pent(o, _at(f, 0, y - 0.15, d * 0.5), w + 0.2, 1.15, 0.62, 0.22)
	# The upper storeys.
	var z := 0.0
	for k in storeys:
		var h := 2.6 if k < storeys - 1 or k == 0 else 2.3
		z += 0.1
		var dd := d + z * 2.0
		Toff._block(o, _at(f, 0, y, z * 0.5), w - 0.02, h, dd - z, wall)
		for s in ([0, 2] if fine else [0]):
			var e := _side(f, s)
			var face: float = z * 0.5 + (dd - z) * 0.5 if s == 0 else (dd - z) * 0.5 - z * 0.5
			for yy in [0.0, h - 0.18]:
				Toff._block(o, _at(e, 0, y + yy, face), w + 0.04, 0.18, 0.14, Toff.INK)
			for x in [-w * 0.5 + 0.08, 0.0, w * 0.5 - 0.08]:
				Toff._block(o, _at(e, x, y, face), 0.16, h, 0.13, Toff.INK)
			for x in [-1.0, 1.0]:
				var lit: bool = (k * 3 + look * 5 + int(x) + s) % 4 != 1
				var up := 0.28 if shop and s == 0 and k == 0 else 0.0  # its sill clear of the arcade's roof
				_pane(o, lamps, _at(e, x * w * 0.245, y + 0.8 + up, face), minf(1.2, w * 0.27), h - 1.35 - up, lit)
				if fine and s == 0 and up == 0.0 and (look + k) % 2 == 0:
					Toff._bar(o, e * Vector3(x * (w * 0.5 - 0.1), y + 0.15, face + 0.02), e * Vector3(x * 0.12, y + 0.72, face + 0.02), 0.1, Toff.INK)
		if fine:
			for s in [1, 3]:
				var e := _side(f, s)
				for yy in [0.0, h - 0.18]:
					Toff._block(o, _at(e, 0, y + yy, w * 0.5), d, 0.18, 0.1, Toff.INK)
				Toff._block(o, _at(e, 0, y, w * 0.5), 0.16, h, 0.1, Toff.INK)
				if s in bare or k == storeys - 1 and s + 4 in bare:
					for x in [-1.0, 1.0]:
						_pane(o, lamps, _at(e, x * d * 0.25, y + 0.85, w * 0.5), 0.95, h - 1.4, (k + look + int(x)) % 3 != 0)
						Toff._bar(o, e * Vector3(x * (d * 0.5 - 0.1), y + 0.15, w * 0.5), e * Vector3(x * 0.12, y + 0.72, w * 0.5), 0.1, Toff.INK)
		if k == storeys - 1 and storeys > 1 and look % 2 == 0 or k == 1 and storeys > 2:
			# A balcony with a red rail.
			var face := z * 0.5 + (dd - z) * 0.5
			Toff._block(o, _at(f, 0, y - 0.06, face + 0.42), w - 0.3, 0.14, 0.9, Toff.INK, 1.0, OAK_LIT)
			for yy in [0.42, 0.74]:
				Toff._block(o, _at(f, 0, y + yy, face + 0.8), w - 0.2, 0.07, 0.07, Toff.RED)
			for i in 5:
				Toff._block(o, _at(f, (w - 0.4) * (i / 4.0 - 0.5), y, face + 0.8), 0.09, 0.92, 0.09, Toff.RED if i in [0, 4] else Toff.RED.darkened(0.2))
		elif fine and k > 0:
			_pent(o, _at(f, 0, y - 0.05, z * 0.5 + (dd - z) * 0.5), w + 0.1, 0.6, 0.3, 0.12)
		y += h
	var rise := 1.9 + 0.3 * (look % 3)
	if look % 2 == 0:
		_sweep(o, _at(f, 0, y, z * 0.5), w + 1.3, d + 1.9, rise, w * 0.5, 0.5)
	else:  # its ridge runs back from the street
		_sweep(o, _side(_at(f, 0, y, z * 0.5), 1), d + 1.9, w + 1.3, rise, d * 0.62, 0.5)
	if look % 3 != 1:
		var c := _at(f, -side * (w * 0.5 - 0.5), y - 0.4, -d * 0.2)
		Toff._block(o, c, 0.8, rise + 1.1, 0.8, tone, 0.94)
		Toff._block(o, _at(c, 0, rise + 1.0, 0), 1.0, 0.18, 1.0, Toff.GRIT_LIT)
		for s in [-0.2, 0.2]:
			Toff._block(o, _at(c, s, rise + 1.18, 0), 0.26, 0.5, 0.26, Toff.INK, 0.8)
	if look % 3 == 0 and storeys > 1:
		_banner(o, _at(f, side * (w * 0.5 - 0.35), 3.1 + 2.3, d * 0.5 + 0.1), 2.3, Toff.INDIGO.lightened(0.06))
	_solid(chunk, f, 0, 0, w, d, -INF, y + 0.15, rise * 0.8)


## A shop's front, open under the arcade: a lit back, a counter of goods, a cloth across the head of it.
static func _shop_front(o: Array, lamps: Array, f: Transform3D, w: float, look: int) -> void:
	Toff._block(o, _at(f, 0, 0.0, 0.0), w - 0.5, 2.9, 0.16, Toff.INK)
	_pane(o, lamps, _at(f, 0.62, 1.15, 0.06), w - 2.2, 1.2, true)
	Toff._block(o, _at(f, 0.62, 0, 0.32), w - 1.9, 0.92, 0.6, [Toff.INDIGO, OAK, Toff.PINE.darkened(0.35)][look % 3], 1.0, OAK_LIT)
	Toff._block(o, _at(f, -w * 0.31, 0, 0.05), 0.9, 2.1, 0.14, [OAK, Toff.INDIGO, OAK][look % 3])
	_cloth(o, _at(f, 0, 2.72, 0.42), w - 0.7, 0.62, 5, [[Toff.INDIGO, Toff.INDIGO.lightened(0.1)], [Toff.PAPER, Toff.INDIGO], [Toff.SLATE, Toff.PAPER]][look % 3])
	var n := 4 if Kit.dressed() else 2
	for i in n:
		var at := f * Vector3(0.62 + (w - 2.4) * ((i + 0.5) / n - 0.5), 0.92, 0.34)
		match look % 3:
			0:  # pots
				Toff._lathe(o, at, [[0.1, 0.0], [0.16, 0.14], [0.07, 0.26], [0.1, 0.34], [0.0, 0.34]], 7, [Toff.BRASS if i == 1 else Toff.SLATE, Toff.SLATE, Toff.INK])
			1:  # bolts of cloth
				for k in 2:
					Toff._block(o, Transform3D(f.basis, at + Vector3.UP * 0.15 * k), 0.36, 0.14, 0.44, [Toff.INDIGO, Toff.PAPER, Toff.SLATE, Toff.RED][(i + k) % 4])
			_:  # buns, or hats
				Toff._lathe(o, at, [[0.18, 0.0], [0.2, 0.08], [0.12, 0.18], [0.0, 0.22]], 7, [Toff.PAPER, STRAW, OAK_LIT])


## Set stones on trodden earth: SETTS, and a walk along the crescent's doors.
static func _setts(rect: Rect2, o: Array) -> void:
	var fine: bool = Kit.dressed()
	var lay := func(p: Vector2, w: float, d: float, yaw: float, edge: bool) -> void:
		if not rect.has_point(p):
			return
		var h := absf(sin(p.x * 12.9 + p.y * 78.2) * 43.7)
		h -= floorf(h)
		var up := Vector3(Land.height(p.x - 1.0, p.y) - Land.height(p.x + 1.0, p.y), 2.0, Land.height(p.x, p.y - 1.0) - Land.height(p.x, p.y + 1.0)).normalized()
		var g := Transform3D(Basis(Quaternion(Vector3.UP, up)), Toff._at(p.x, p.y) + Vector3.UP * minf(0.1, (1.0 - up.y) * 20.0))  # it lies to the slope, and over what the ground's triangles make of it
		if fine:
			Toff._block(o, _at(g, 0, -0.15, 0) * Transform3D(Basis(Vector3.UP, yaw + 0.3 * (h - 0.5)), Vector3.ZERO), w + 0.4, 0.16, d + 0.4, EARTH, 1.0, EARTH.lerp(Toff.TURF, 0.5 * h if edge else 0.1 * h))
			if h < (0.2 if edge else 0.04):
				return
		Toff._block(o, _at(g, 0, -0.12, 0) * Transform3D(Basis(Vector3.UP, yaw + 0.05 * (h - 0.5)), Vector3.ZERO), w - 0.09, 0.145 + 0.02 * h, d - 0.08, Toff.SLATE.darkened(0.25), 1.0, Toff.SLATE.lerp(Toff.GRIT_LIT, 0.5 * h))
	for q in SETTS:
		var nx := maxi(1, int(round(float(q[2]) / (1.6 if fine else 5.0))))
		var nz := maxi(1, int(round(float(q[3]) / (1.2 if fine else 3.0))))
		var w := float(q[2]) / nx
		var d := float(q[3]) / nz
		for i in nx:
			for k in nz:
				lay.call(Vector2(q[0] + w * (i + (0.5 if k % 2 == 0 or not fine else 0.72)), q[1] + d * (k + 0.5)), w, d, 0.0, i in [0, nx - 1] or k in [0, nz - 1])
	for q in RUNS:
		var way: Vector2 = q[1] - q[0]
		var nx := int(way.length() / (1.6 if fine else 5.0))
		var nz := int(round(float(q[2]) / (1.2 if fine else 3.0)))
		for i in nx:
			for k in nz:
				var p: Vector2 = q[0] + way * ((i + (0.35 if k % 2 == 0 else 0.65)) / nx) + way.normalized().orthogonal() * float(q[2]) * ((k + 0.5) / nz - 0.5)
				lay.call(p, way.length() / nx, float(q[2]) / nz, atan2(-way.y, way.x), true)
	var n := 26 if fine else 10
	for i in n:
		var a := deg_to_rad(lerpf(187.0, 353.0, (i + 0.5) / n))
		for r in ([CRES_R - 1.9, CRES_R - 0.7] if fine else [CRES_R - 1.3]):
			lay.call(CRES + Vector2.from_angle(a) * float(r), 2.9 * float(r) / n, 1.15 if fine else 2.2, PI * 0.5 - a, r < CRES_R - 1.5)


# ---------------------------------------------------------------- Wells Road

static func _wells(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	if rect.has_point(PAGODA):
		_pagoda(chunk, o, lamps)
	for h in CRES_ROW:
		var a := deg_to_rad(h[0])
		var p := CRES + Vector2.from_angle(a) * (CRES_R + float(h[2]) * 0.5)
		if rect.has_point(p):
			_house(chunk, o, lamps, _frame(p.x, p.y, rad_to_deg(atan2(-cos(a), -sin(a)))), h[1], h[2], h[3], h[4], [[3], [7], [1, 7], [3], [5, 7], [1]][CRES_ROW.find(h)])
	for v in VILLAS:
		if rect.has_point(Vector2(v[0], v[1])):
			_house(chunk, o, lamps, _frame(v[0], v[1], v[2]), v[3], v[4], v[5], v[6], [1, 3])
	if rect.has_point(HALL):
		_dojo(chunk, o, lamps)
	_yard(chunk, rect, o, lamps)


## The Pump Pagoda: an open floor with the pump in the middle, two storeys of paper windows over it, three curled roofs that a body can climb.
static func _pagoda(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var f := _frame(PAGODA.x, PAGODA.y, 0)
	Toff._block(o, _at(f, 0, -0.9, 0), 8.8, 1.08, 8.0, Toff.SLATE, 1.0, Toff.SLATE.lerp(Toff.GRIT_LIT, 0.4))
	Toff._block(o, _at(f, 0, -0.5, 0), 7.6, 0.84, 7.0, Toff.SLATE.darkened(0.2), 1.0, Toff.GRIT_LIT)
	_solid(chunk, f, 0, 0, 8.4, 7.6, -INF, 0.18)
	_solid(chunk, f, 0, 0, 7.2, 6.6, -INF, 0.34)
	for q in [[-3, 3], [-1.35, 3], [1.35, 3], [3, 3], [-3, 0], [3, 0], [-3, -3], [-1.35, -3], [1.35, -3], [3, -3]]:
		var p := _at(f, q[0], 0.34, float(q[1]) * 0.93)
		Toff._block(o, p, 0.52, 0.3, 0.52, Toff.INK)
		Toff._block(o, p, 0.3, 3.2, 0.3, Toff.RED, 0.92)
		if fine:
			Toff._block(o, _at(p, 0, 2.62, 0), 0.9, 0.14, 0.24, Toff.INK)
			Toff._block(o, _at(p, 0, 2.82, 0), 0.3, 0.14, 0.9, Toff.INK)
		_post_at(chunk, p.origin, 0.2)
	for s in 4:
		Toff._block(o, _at(_side(f, s), 0, 3.0, 2.8 if s % 2 == 0 else 3.0), 6.6, 0.3, 0.26, Toff.INK)
	# The pump: a stone basin, a brass barrel with a long handle, and what comes out of it.
	var g := _at(f, 0, 0.34, 0)
	var segs := 14 if fine else 7
	Toff._lathe(o, g.origin, [[1.0, 0.0], [1.0, 0.16], [0.78, 0.24], [1.0, 0.66], [1.08, 0.78], [0.92, 0.8], [0.86, 0.6]], segs, [Toff.SLATE, Toff.SLATE, Toff.GRIT, Toff.GRIT_LIT, Toff.GRIT_LIT, Toff.INK])
	Toff._lathe(o, g.origin + Vector3.UP * 0.66, [[0.9, 0.0], [0.0, 0.02]], segs, [SPA])
	Toff._lathe(o, g.origin + Vector3.UP * 0.6, [[0.3, 0.0], [0.18, 0.12], [0.16, 0.95], [0.25, 1.0], [0.25, 1.12], [0.15, 1.2], [0.13, 1.5], [0.0, 1.66]], 9 if fine else 6, [Toff.BRASS.darkened(0.2), Toff.BRASS])
	Toff._bar(o, g * Vector3(0, 1.45, 0.1), g * Vector3(0, 1.36, 0.6), 0.13, Toff.BRASS)
	Toff._bar(o, g * Vector3(0, 1.4, 0.58), g * Vector3(0, 0.66, 0.64), 0.09, SPA.lightened(0.25))
	Toff._bar(o, g * Vector3(-0.1, 1.95, 0), g * Vector3(1.0, 1.75, -0.1), 0.08, Toff.INK)
	Toff._bar(o, g * Vector3(1.0, 1.78, -0.1), g * Vector3(1.12, 1.2, -0.1), 0.09, Toff.INK)
	_solid(chunk, f, 0, 0, 1.6, 1.6, -INF, 1.14)
	# Roofs and the storeys between: [eaves over the ground, roof's width, its rise, the storey over it: width, foot, height].
	for t in [[3.5, 10.8, 2.3, 5.0, 4.0, 3.0], [7.0, 9.0, 2.1, 3.8, 7.4, 2.8], [10.1, 7.4, 2.8, 0.0, 0.0, 0.0]]:
		var w: float = t[1]
		_sweep(o, _at(f, 0, t[0], 0), w, w * 0.96, t[2], 0.0, 0.85)
		var b: float = t[3]
		_solid(chunk, f, 0, 0, w - 1.0, w * 0.96 - 1.0, float(t[0]) - 0.1, float(t[0]) + 0.35)
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				_lantern(o, lamps, f * Vector3(x * (w * 0.5 - 0.35), float(t[0]) - 0.15, z * (w * 0.48 - 0.35)), 0.2 if t[0] < 4.0 else 0.15)
		if b == 0.0:
			_solid(chunk, f, 0, 0, w * 0.45, w * 0.45, float(t[0]), float(t[0]) + 1.0, 1.2)
			_finial(o, f * Vector3(0, float(t[0]) + float(t[2]), 0), 1.25)
			continue
		var y: float = t[4]
		var h: float = t[5]
		Toff._block(o, _at(f, 0, y, 0), b, h, b, PLASTER)
		_solid(chunk, f, 0, 0, b, b, float(t[0]), y + h)
		var deck := y + 0.42
		Toff._block(o, _at(f, 0, deck, 0), b + 1.3, 0.13, b + 1.3, Toff.INK, 1.0, OAK_LIT)
		_solid(chunk, f, 0, 0, b + 1.0, b + 1.0, float(t[0]), deck + 0.13)
		for s in 4:
			var e := _at(_side(f, s), 0, deck + 0.13, 0)
			for yy in [0.3, 0.6]:
				Toff._block(o, _at(e, 0, yy, b * 0.5 + 0.56), b + 1.3, 0.07, 0.07, Toff.RED)
			for i in 5:
				Toff._block(o, _at(e, (b + 1.12) * (i / 4.0 - 0.5), 0, b * 0.5 + 0.56), 0.09, 0.78, 0.09, Toff.RED.darkened(0.12))
			Toff._block(o, _at(e, b * 0.5, -0.3, b * 0.5), 0.26, h - 0.3, 0.26, Toff.RED)
			Toff._block(o, _at(e, 0, h - 0.95, b * 0.5), b + 0.2, 0.22, 0.2, Toff.INK)
			var n := 3 if b > 4.0 else 2
			for i in n:
				_pane(o, lamps, _at(e, (b - 0.5) * ((i + 0.5) / n - 0.5), 0.2, b * 0.5), (b - 0.5) / n - 0.34, h - 1.35, true)
			if fine:
				for i in 4:  # brackets under the next eaves
					Toff._bar(o, e * Vector3(b * (i / 3.0 - 0.5), h - 0.95, b * 0.5), e * Vector3(b * (i / 3.0 - 0.5) * 1.3, h - 0.5, b * 0.5 + 0.8), 0.13, Toff.INK)
	# The Waters' own sign over the way in.
	var sg := _at(f, 0, 2.28, 3.1)
	Toff._block(o, sg, 1.9, 0.66, 0.1, Toff.PAPER)
	for y in [0.0, 0.62]:
		Toff._block(o, _at(sg, 0, y - 0.04, 0), 2.1, 0.1, 0.16, Toff.INK)
	Toff._lathe(o, sg * Vector3(0, 0.12, 0.08), [[0.0, 0.0], [0.17, 0.12], [0.11, 0.26], [0.0, 0.42]], 7, [SPA.darkened(0.2)])
	for s in [-1.0, 1.0]:
		_cloth(o, _at(f, s * 2.18, 2.98, 2.92), 1.3, 1.0, 3, [Toff.INDIGO, Toff.INDIGO.lightened(0.1)])


## The dojo's hall: a low room on a deck, paper screens behind red posts, a wide roof in two lifts.
static func _dojo(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var f := _frame(HALL.x, HALL.y, 180)
	Toff._block(o, _at(f, 0, -1.8, 0.5), 14.0, 2.0, 8.0, Toff.SLATE, 1.0, Toff.GRIT_LIT)
	Toff._block(o, _at(f, 0, 0.0, 0.6), 13.4, 0.38, 7.4, Toff.INK, 1.0, OAK_LIT)
	_solid(chunk, f, 0, 0.6, 13.2, 7.2, -INF, 0.38)
	Toff._block(o, _at(f, 0, -0.4, 4.6), 3.2, 0.6, 0.7, Toff.SLATE, 1.0, Toff.GRIT_LIT)
	Toff._block(o, _at(f, 0, 0.3, -0.4), 12.0, 3.0, 4.8, PLASTER)
	_solid(chunk, f, 0, -0.4, 12.0, 4.8, -INF, 3.3)
	for i in 6:
		var p := _at(f, 2.4 * i - 6.0, 0.38, 3.7)
		Toff._block(o, p, 0.26, 2.9, 0.26, Toff.RED)
		Toff._block(o, p, 0.44, 0.24, 0.44, Toff.INK)
		_post_at(chunk, p.origin, 0.17)
		Toff._block(o, _at(f, 2.4 * i - 6.0, 0.38, 2.02), 0.2, 2.9, 0.16, Toff.INK)
		if i in [1, 4]:
			_lantern(o, lamps, p * Vector3(1.2, 1.9, 0.05), 0.26)
	Toff._block(o, _at(f, 0, 3.0, 3.7), 12.6, 0.28, 0.24, Toff.INK)
	for i in 5:
		var e := _at(f, 2.4 * i - 4.8, 0.55, 2.0)
		if i == 2:
			Toff._block(o, e, 2.1, 2.3, 0.05, Toff.INK)
			_cloth(o, _at(e, 0, 2.3, 0.14), 2.1, 0.75, 4, [Toff.INDIGO])
		else:
			_pane(o, lamps, e, 2.0, 2.2, true)
	for s in [1, 3]:
		_pane(o, lamps, _at(_side(f, s), 0.4 if s == 1 else -0.4, 1.2, 6.0), 2.4, 1.2, s == 1)
	# The board over the way in: one stroke for each of the Seven Silent Ways.
	var b := _at(f, 0, 2.38, 3.9)
	Toff._block(o, b, 2.8, 0.74, 0.1, Toff.INK)
	for i in 7:
		Toff._block(o, _at(b, -1.05 + 0.35 * i, 0.16, 0.06), 0.1, 0.42 - 0.1 * (i % 2), 0.05, Toff.PAPER if i != 6 else Toff.RED)
	_sweep(o, _at(f, 0, 3.35, 0.5), 16.4, 11.0, 2.9, 8.5, 0.95)
	_solid(chunk, f, 0, 0.5, 15.2, 9.8, 3.2, 3.75, 1.3)
	Toff._block(o, _at(f, 0, 4.4, 0.5), 9.4, 1.8, 3.4, PLASTER)
	for s in [0, 2]:
		for i in 5:
			_pane(o, lamps, _at(_side(_at(f, 0, 0, 0.5), s), 1.8 * i - 3.6, 5.5, 1.7), 1.4, 0.5, true)
	_solid(chunk, f, 0, 0.5, 9.4, 3.4, 3.2, 6.2)
	_sweep(o, _at(f, 0, 6.15, 0.5), 11.6, 5.8, 1.9, 7.6, 0.7)
	_solid(chunk, f, 0, 0.5, 10.6, 4.8, 6.0, 6.5, 1.2)
	if fine:
		for s in [-1.0, 1.0]:
			_banner(o, _at(f, s * 6.0, 2.9, 3.9), 2.0, Toff.PAPER)


## The dojo's yard: a tiled wall round it, the gate to the road, straw posts, a rack of staves.
static func _yard(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var c: Vector2 = YARD[0]
	var hw: float = YARD[1]
	var end: float = YARD[2]
	for w in [[Vector2(c.x - hw, c.y), Vector2(c.x - 2.95, c.y)], [Vector2(c.x + 2.95, c.y), Vector2(c.x + hw, c.y)], [Vector2(c.x - hw, c.y), Vector2(c.x - hw, end)], [Vector2(c.x + hw, c.y), Vector2(c.x + hw, end)]]:
		_wall(chunk, rect, o, w[0], w[1])
	if rect.has_point(c):
		var f := _frame(c.x, c.y, 0)
		for s in [-1.0, 1.0]:
			var p := _at(f, s * 2.6, -0.3, 0)
			Toff._block(o, p, 0.36, 3.7, 0.36, Toff.INK)
			_post_at(chunk, p.origin, 0.3)
			_lantern(o, lamps, f * Vector3(s * 2.6, 2.2, -0.42), 0.2)
		Toff._block(o, _at(f, 0, 2.75, 0), 6.2, 0.24, 0.3, Toff.RED)
		_sweep(o, _at(f, 0, 3.3, 0), 7.4, 2.7, 1.2, 5.0, 0.55)
		Toff._block(o, _at(f, 0, 2.98, 0), 5.4, 0.34, 0.24, PLASTER)
		_solid(chunk, f, 0, 0, 6.6, 1.8, 3.2, 3.7, 0.6)
	for s in STRAWS:
		if rect.has_point(Vector2(s[0], s[1])) and not (fine and s == STRAWS[2]):  # that one is the Professor of Being Hit (land/gags.gd)
			var f := _frame(s[0], s[1], float(s[0]) * 40.0)
			Toff._block(o, _at(f, 0, -0.3, 0), 0.2, 2.2, 0.2, OAK)
			Toff._lathe(o, f.origin, [[0.0, 0.55], [0.2, 0.6], [0.25, 1.0], [0.22, 1.5], [0.15, 1.62]], 8 if fine else 5, [STRAW.darkened(0.2), STRAW, STRAW, STRAW.darkened(0.15)])
			for y in [0.78, 1.28]:
				Toff._block(o, _at(f, 0, y, 0), 0.5, 0.07, 0.5, Toff.RED if y > 1.0 else Toff.INK, 0.96)
			Toff._bar(o, f * Vector3(-0.62, 1.4, 0), f * Vector3(0.62, 1.4, 0), 0.12, OAK_LIT)
			Toff._lathe(o, f.origin, [[0.14, 1.75], [0.2, 1.9], [0.16, 2.12], [0.0, 2.2]], 7 if fine else 5, [STRAW])
			_post_at(chunk, f.origin, 0.25)
	var r := Vector2(c.x + hw - 0.55, 67.6)
	if rect.has_point(r):
		var f := _frame(r.x, r.y, -90)
		for s in [-1.0, 1.0]:
			Toff._block(o, _at(f, s * 1.2, -0.1, 0), 0.14, 1.5, 0.3, Toff.INK)
		for y in [0.5, 1.2]:
			Toff._block(o, _at(f, 0, y, 0), 2.6, 0.09, 0.12, OAK)
		for i in 6:
			Toff._bar(o, f * Vector3(-0.95 + 0.38 * i, 0.0, 0.2), f * Vector3(-0.98 + 0.38 * i, 1.75 + 0.18 * (i % 3), 0.02), 0.06, [OAK_LIT, Toff.RED, OAK_LIT, Toff.INK, STRAW, OAK_LIT][i])
		_solid(chunk, f, 0, 0, 2.6, 0.3, -INF, 1.3)


## A yard wall from a to b: slate foot, plaster, a cap of tiles. In short lengths, each on its own ground.
static func _wall(chunk: Dictionary, rect: Rect2, o: Array, a: Vector2, b: Vector2) -> void:
	var n := maxi(1, int(round(a.distance_to(b) / 3.4)))
	var l := a.distance_to(b) / n
	var turn := rad_to_deg(atan2(-(b.y - a.y), b.x - a.x))
	for i in n:
		var c := a.lerp(b, (i + 0.5) / n)
		if not rect.has_point(c):
			continue
		var f := _frame(c.x, c.y, turn)
		Toff._block(o, _at(f, 0, -0.7, 0), l + 0.02, 1.2, 0.56, Toff.SLATE.darkened(0.1), 1.0, Toff.GRIT_LIT)
		Toff._block(o, _at(f, 0, 0.5, 0), l + 0.02, 1.2, 0.36, PLASTER)
		Toff._block(o, _at(f, l * 0.5, 0.5, 0), 0.2, 1.2, 0.42, Toff.INK)
		var mid := f * Vector3(0, 1.5, 0)
		for s in [-1.0, 1.0]:
			for q in [[0.56, 1.66, 0.3, 1.8], [0.3, 1.8, 0.0, 2.12]]:
				Toff._quad(o, f * Vector3(-l * 0.5, q[1], s * q[0]), f * Vector3(l * 0.5, q[1], s * q[0]), f * Vector3(l * 0.5, q[3], s * q[2]), f * Vector3(-l * 0.5, q[3], s * q[2]), f.basis * Vector3(0, 1, s), TILE, mid)
			Toff._quad(o, f * Vector3(-l * 0.5, 1.64, 0), f * Vector3(l * 0.5, 1.64, 0), f * Vector3(l * 0.5, 1.66, s * 0.56), f * Vector3(-l * 0.5, 1.66, s * 0.56), -f.basis.y, Toff.INK, mid)
			Toff._bar(o, f * Vector3(-l * 0.5, 1.68, s * 0.56), f * Vector3(l * 0.5, 1.68, s * 0.56), 0.09, TILE_LIT)
			for e in [-1.0, 1.0]:
				Toff._tri(o, f * Vector3(e * l * 0.5, 1.66, s * 0.56), f * Vector3(e * l * 0.5, 2.12, 0), f * Vector3(e * l * 0.5, 1.66, 0), f.basis.x * e, TILE.darkened(0.2), mid)
		Toff._bar(o, f * Vector3(-l * 0.5, 2.14, 0), f * Vector3(l * 0.5, 2.14, 0), 0.17, TILE_LIT)
		if Kit.dressed():
			for k in 5:
				var x := l * ((k + 0.5) / 5.0 - 0.5)
				for s in [-1.0, 1.0]:
					_rib(o, f * Vector3(x, 1.67, s * 0.56), f * Vector3(x, 2.1, 0), f.basis.y, 0.1)
		_solid(chunk, f, 0, 0, l, 0.4, -INF, 1.95)


# ---------------------------------------------------------------- Brook Street

static func _brook(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	for s in SHOPS:
		if rect.has_point(Vector2(s[0], FRONT - 3.0)):
			_house(chunk, o, lamps, _frame(s[0], FRONT - 3.0, 0), SHOP_W, 6.0, s[1], s[2], [[3], [7], [5], [], [1, 7]][SHOPS.find(s)], true)
	if rect.has_point(Vector2(SHOPS[2][0], 55.0)):
		_arcade(chunk, o, lamps)
	if rect.has_point(FORGE):
		_forge(chunk, o, lamps)
	if rect.has_point(GUILD):
		_guildhall(chunk, o, lamps)
	if rect.has_point(ARCH[0]):
		_arch(chunk, o, lamps)
	for s in STALLS:
		if rect.has_point(Vector2(s[0], s[1])):
			_stall(chunk, o, lamps, _frame(s[0], s[1], s[2]), s[3])
	if rect.has_point(BOARD[0]):
		(load("res://scripts/overworld_board.gd") as GDScript).call(&"put", chunk, o, lamps, BOARD[0], BOARD[1], 0)
	for x: float in STRINGS:
		if rect.has_point(Vector2(x, 65.0)):
			var p := Toff._at(x, 65.0)
			Toff._box(o, p - Vector3.UP * 0.2, Vector3(0.4, 0.5, 0.4), Toff.SLATE, 0.0, Toff.GRIT_LIT)
			Toff._box(o, p, Vector3(0.18, 5.3, 0.18), Toff.INK)
			_post_at(chunk, p, 0.15)
			_banner(o, Transform3D(Basis(Vector3.UP, PI * 0.5), p + Vector3.UP * 4.5), 1.9, Toff.INDIGO.lightened(0.06) if x != STRINGS[1] else Toff.RED)
			_string(o, lamps, Vector3(x, p.y + 5.6, FRONT + 0.2), p + Vector3.UP * 5.2, 0.75, 5)
	if rect.has_point(WELL):
		var f := _frame(WELL.x, WELL.y, 90)
		Toff._lathe(o, f.origin, [[1.0, -0.4], [0.95, 0.75], [1.05, 0.8], [1.05, 0.95], [0.72, 0.95], [0.7, 0.2], [0.0, 0.2]], 12 if Kit.dressed() else 7, [Toff.GRIT, Toff.GRIT_LIT, Toff.GRIT_LIT, Toff.GRIT_LIT, Toff.INK, SPA.darkened(0.3)])
		for s in [-1.0, 1.0]:
			Toff._block(o, _at(f, s * 1.1, -0.2, 0), 0.2, 2.8, 0.2, Toff.RED)
		Toff._bar(o, f * Vector3(-1.2, 2.0, 0), f * Vector3(1.2, 2.0, 0), 0.16, OAK)
		Toff._bar(o, f * Vector3(0.1, 2.0, 0), f * Vector3(0.1, 1.25, 0), 0.04, STRAW)
		Toff._lathe(o, f * Vector3(0.1, 0.95, 0), [[0.16, 0.0], [0.2, 0.3], [0.0, 0.3]], 7, [OAK_LIT, Toff.INK])
		_sweep(o, _at(f, 0, 2.6, 0), 3.4, 2.5, 1.0, 1.7, 0.45)
		_solid(chunk, f, 0, 0, 2.0, 1.7, -INF, 0.95)


## What joins the shops: the lean-to roof over the walk, its posts and lanterns, and the look-out over the middle shop.
static func _arcade(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var x: float = SHOPS[2][0]
	var f := _frame(x, FRONT, 0)
	var w := SHOP_W * SHOPS.size()
	var out := POSTS - FRONT
	_pent(o, _at(f, 0, WALK_TOP - 0.55, 0.05), w + 1.3, out + 0.36, 0.95, 0.5)
	_solid(chunk, f, 0, out * 0.5 + 0.2, w + 0.8, out + 0.4, WALK_TOP - 0.8, WALK_TOP - 0.1)
	for i in SHOPS.size() + 1:
		var p := _at(f, SHOP_W * i - w * 0.5, 0, out)
		Toff._block(o, _at(p, 0, -0.3, 0), 0.6, 0.62, 0.6, Toff.SLATE, 0.9, Toff.GRIT_LIT)
		Toff._block(o, p, 0.26, WALK_TOP - 0.55, 0.26, Toff.RED if i in [2, 3] else Toff.INK)
		_post_at(chunk, p.origin, 0.2)
		if i < SHOPS.size():
			# A lantern in each bay, a curved brace either side of it, and short cloths on the end bays.
			_lantern(o, lamps, p * Vector3(SHOP_W * 0.5, 2.0, 0.1), 0.27)
			Toff._bar(o, p * Vector3(SHOP_W * 0.5, 2.6, 0.1), p * Vector3(SHOP_W * 0.5, WALK_TOP - 0.75, 0.1), 0.04, Toff.INK)
			for s in [[0.1, 1.0], [SHOP_W - 0.1, SHOP_W - 1.0]]:
				Toff._bar(o, p * Vector3(s[0], 2.05, 0), p * Vector3(s[1], 2.72, 0), 0.12, Toff.INK)
			if i != 2:
				for s in [0.2, 0.8]:
					_cloth(o, _at(p, SHOP_W * s, 2.7, 0.18), 1.0, 0.55, 2, [Toff.INDIGO.lightened(0.05), Toff.PAPER.darkened(0.08)])
	Toff._block(o, _at(f, 0, WALK_TOP - 0.82, out), w + 0.3, 0.26, 0.2, Toff.INK)
	# The Arcade's board, over the middle bay, and its brass scales.
	var b := _at(f, 0, WALK_TOP - 0.35, out + 0.44)
	Toff._block(o, b, 3.2, 0.95, 0.12, Toff.INK)
	Toff._block(o, _at(b, 0, 0.08, 0.03), 3.0, 0.79, 0.12, Toff.PAPER)
	Toff._bar(o, b * Vector3(-0.55, 0.66, 0.12), b * Vector3(0.55, 0.66, 0.12), 0.07, Toff.INK)
	Toff._block(o, _at(b, 0, 0.18, 0.12), 0.08, 0.56, 0.06, Toff.INK)
	for s in [-1.0, 1.0]:
		Toff._bar(o, b * Vector3(s * 0.52, 0.66, 0.12), b * Vector3(s * 0.52, 0.4, 0.12), 0.04, Toff.INK)
		Toff._block(o, _at(b, s * 0.52, 0.26, 0.12), 0.42, 0.13, 0.08, Toff.BRASS)
		Toff._block(o, _at(b, s * 1.12, 0.22, 0.1), 0.3, 0.5, 0.06, Toff.RED)
	# The look-out.
	var t := _at(f, 0, 9.3, -3.0)
	Toff._block(o, t, 2.5, 2.7, 2.5, PLASTER)
	for s in 4:
		var e := _side(t, s)
		Toff._block(o, _at(e, 1.25, 0, 1.25), 0.22, 2.7, 0.22, Toff.RED)
		_pane(o, lamps, _at(e, 0, 1.3, 1.25), 1.7, 1.0, true)
	_sweep(o, _at(t, 0, 2.6, 0), 4.3, 4.3, 2.0, 0.0, 0.6)
	_finial(o, t * Vector3(0, 4.6, 0), 0.8)
	_solid(chunk, f, 0, -3.0, 2.5, 2.5, 8.0, 12.0, 0.8)
	# The keeper's counter, which overworld_places.gd stands across the walk beside the shop's place.
	for pl in Land.PLACES:
		if pl.id == "brook_store":
			var yaw := atan2(pl.pos.x, pl.pos.y)
			chunk.solids.append(Solids.box(pl.pos.x - sin(yaw) * 1.2, pl.pos.y - cos(yaw) * 1.2, yaw, 2.4, 0.8, -INF, f.origin.y + 1.0))


## The Arcade Forge: a hearth and its tall stack against a stone back, a roof on four posts, open to the street.
static func _forge(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var f := _frame(FORGE.x, FORGE.y, 0)
	Toff._block(o, _at(f, 0, -0.8, -2.8), 7.2, 4.1, 0.6, Toff.GRIT, 1.0, Toff.GRIT_LIT)
	_solid(chunk, f, 0, -2.8, 7.2, 0.6, -INF, 3.3)
	if fine:
		for r in 7:
			for i in 5:
				if (r * 3 + i * 5) % 4 != 0:
					Toff._block(o, _at(f, -2.9 + 1.42 * i + 0.4 * (r % 2), 0.1 + 0.45 * r, -2.5), 1.3, 0.4, 0.06, Toff.GRIT.lerp(Toff.GRIT_LIT, 0.12 * ((r + i * 2) % 4)))
	var h := _at(f, 1.5, 0, -1.9)
	Toff._block(o, _at(h, 0, -0.3, 0), 2.6, 1.2, 1.2, Toff.SLATE, 1.0, Toff.INK)
	Toff._block(lamps, _at(h, 0, 0.86, 0.05), 1.7, 0.13, 0.75, Color.WHITE)
	Toff._block(o, _at(h, 0, 1.95, -0.05), 2.4, 1.5, 1.3, Toff.INDIGO, 0.45)
	Toff._block(o, _at(h, 0, 3.4, -0.2), 1.15, 5.2, 1.15, Toff.GRIT, 0.8)
	Toff._block(o, _at(h, 0, 8.5, -0.2), 1.2, 0.25, 1.2, Toff.GRIT_LIT)
	_sweep(o, _at(h, 0, 9.35, -0.2), 1.9, 1.9, 0.9, 0.0, 0.3)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			Toff._block(o, _at(h, x * 0.42, 8.7, z * 0.42 - 0.2), 0.14, 0.7, 0.14, Toff.INK)
	_solid(chunk, f, 1.5, -1.9, 2.6, 1.2, -INF, 0.9)
	for q in [[-3.3, 2.7], [3.3, 2.7], [-3.3, -2.3], [3.3, -2.3]]:
		var p := _at(f, q[0], -0.2, q[1])
		Toff._block(o, p, 0.3, 3.7, 0.3, Toff.RED if q[1] > 0 else Toff.INK)
		Toff._block(o, p, 0.52, 0.55, 0.52, Toff.INK)
		_post_at(chunk, p.origin, 0.2)
	for z in [2.7, -2.3]:
		Toff._block(o, _at(f, 0, 3.1, z), 7.2, 0.26, 0.22, Toff.INK)
	for x in [-3.3, 3.3]:
		Toff._block(o, _at(f, x, 3.1, 0.2), 0.22, 0.26, 5.4, Toff.INK)
		_lantern(o, lamps, f * Vector3(x * 0.88, 2.55, 2.7), 0.22)
	_sweep(o, _at(f, 0, 3.4, 0), 9.2, 7.2, 2.2, 4.0, 0.75)
	_solid(chunk, f, 0, 0, 8.0, 6.6, 3.2, 3.8, 1.0)
	# The hammer on the board, the quench tub, tongs along the back.
	var b := _at(f, -1.9, 2.32, 2.75)
	Toff._block(o, b, 1.8, 0.8, 0.1, Toff.PAPER)
	Toff._bar(o, b * Vector3(-0.45, 0.2, 0.08), b * Vector3(0.35, 0.52, 0.08), 0.09, OAK)
	Toff._bar(o, b * Vector3(0.22, 0.68, 0.09), b * Vector3(0.44, 0.3, 0.09), 0.24, Toff.INK)
	Toff._lathe(o, f * Vector3(-0.6, 0, -1.9), [[0.42, -0.1], [0.5, 0.7], [0.42, 0.7], [0.4, 0.58], [0.0, 0.58]], 10 if fine else 6, [OAK, OAK_LIT, Toff.INK, SPA.darkened(0.35)])
	_solid(chunk, f, -0.6, -1.9, 0.6, 0.6, -INF, 0.7)
	for i in 5:
		Toff._block(o, _at(f, -3.0 + 0.36 * i, 1.35 + 0.12 * (i % 2), -2.44), 0.06, 0.85, 0.06, OAK_LIT)
		Toff._block(o, _at(f, -3.0 + 0.36 * i, 2.2 + 0.12 * (i % 2), -2.44), 0.26 if i % 2 else 0.12, 0.16, 0.12, Toff.INK)


## A market stall: a counter of goods under a cloth on four poles. f's +z is the side one buys from.
static func _stall(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D, kind: int) -> void:
	Toff._block(o, _at(f, 0, -0.1, 0.2), 2.9, 1.0, 1.0, OAK, 1.0, OAK_LIT)
	_cloth(o, _at(f, 0, 0.86, 0.74), 2.9, 0.62, 5, [[Toff.INDIGO, Toff.PAPER], [Toff.PAPER, Toff.SLATE], [Toff.INDIGO, Toff.SLATE]][kind])
	_solid(chunk, f, 0, 0.2, 2.9, 1.0, -INF, 0.9)
	for x in [-1.5, 1.5]:
		for z in [-0.9, 0.95]:
			Toff._block(o, _at(f, x, -0.1, z), 0.11, 2.6 if z > 0.0 else 3.1, 0.11, Toff.INK)
		_post_at(chunk, f * Vector3(x, 0, -0.9), 0.1)
	# The cloth over it: stripes, sagging a little between the poles, its hem hanging.
	var cols: Array = [[Toff.INDIGO, Toff.PAPER.darkened(0.16)], [TILE, Toff.PAPER.darkened(0.2)], [Toff.SLATE.darkened(0.1), Toff.INDIGO]][kind]
	var n := 6
	for i in n:
		var x0 := 3.5 * (float(i) / n - 0.5)
		var x1 := 3.5 * (float(i + 1) / n - 0.5)
		var pts: Array = []
		for q in [[-1.15, 3.12], [0.0, 2.68], [1.3, 2.5], [1.34, 2.12 + 0.07 * (i % 2)]]:
			pts.append([f * Vector3(x0, q[1], q[0]), f * Vector3(x1, q[1], q[0])])
		for k in 3:
			var nn := f.basis * (Vector3(0, 1, 0.3) if k < 2 else Vector3(0, 0, 1))
			for s in [1.0, -1.0]:
				var off: Vector3 = nn.normalized() * 0.015 * s
				Toff._quad(o, pts[k][0] + off, pts[k][1] + off, pts[k + 1][1] + off, pts[k + 1][0] + off, nn * s, cols[i % 2] if s > 0.0 else (cols[i % 2] as Color).darkened(0.3), f * Vector3(0, 2.0 if s > 0.0 else 4.0, 0))
	_lantern(o, lamps, f * Vector3(-1.05, 1.85, 0.8), 0.17)
	for i in 5:
		var at := f * Vector3(-1.1 + 0.55 * i, 0.9, 0.15 + 0.16 * (i % 2))
		match (i + kind) % 3:
			0:
				Toff._lathe(o, at, [[0.17, 0.0], [0.22, 0.16], [0.18, 0.18], [0.0, 0.3]], 7, [OAK_LIT, STRAW, [Toff.PINE, Toff.RED, STRAW][kind]])
			1:
				Toff._lathe(o, at, [[0.1, 0.0], [0.15, 0.16], [0.06, 0.32], [0.08, 0.38], [0.0, 0.38]], 7, [Toff.SLATE, Toff.INDIGO, Toff.BRASS])
			_:
				for k in 3:
					Toff._block(o, Transform3D(f.basis, at + Vector3.UP * 0.11 * k), 0.4 - 0.05 * k, 0.1, 0.46, [Toff.PAPER, Toff.INDIGO, Toff.SLATE][(k + i) % 3])


## The great gate over the street's west end.
static func _arch(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var f := _frame(ARCH[0].x, ARCH[0].y, ARCH[1])
	var hw: float = float(ARCH[2]) * 0.5
	for s in [-1.0, 1.0]:
		var p := _at(f, s * hw, -0.5, 0)
		Toff._block(o, p, 0.52, 6.0, 0.52, Toff.RED, 0.86)
		Toff._block(o, p, 0.86, 1.2, 0.86, Toff.INK, 0.94)
		_post_at(chunk, p.origin, 0.45)
		for z in [-1.0, 1.0]:
			_lantern(o, lamps, f * Vector3(s * (hw - 0.75), 3.45, z * 0.0 + 0.02), 0.32)
		Toff._bar(o, f * Vector3(0, 5.42, 0), f * Vector3(s * (hw + 1.1), 5.62, 0), 0.42, Toff.INK)
	_sweep(o, _at(f, 0, 5.7, 0), float(ARCH[2]) + 3.6, 2.3, 0.95, float(ARCH[2]) + 0.8, 0.75)
	Toff._block(o, _at(f, 0, 4.2, 0), float(ARCH[2]) + 1.5, 0.36, 0.34, Toff.RED)
	Toff._block(o, _at(f, 0, 4.5, 0), 1.5, 1.05, 0.44, Toff.INK)
	Toff._block(o, _at(f, 0, 4.6, 0), 1.26, 0.85, 0.5, Toff.PAPER)
	for z in [-0.26, 0.26]:  # a brook, in three strokes
		for i in 3:
			Toff._bar(o, f * Vector3(-0.4, 4.82 + 0.2 * i, z), f * Vector3(0.0, 4.92 + 0.2 * i, z), 0.08, Toff.INDIGO)
			Toff._bar(o, f * Vector3(0.0, 4.92 + 0.2 * i, z), f * Vector3(0.4, 4.8 + 0.2 * i, z), 0.08, Toff.INDIGO)


## ---- The Guildhall: its west half is up (f's +x), stone below, timber over it, a roof on. The east half is posts and rafters
## on a stone floor, and the scaffold stands before the lot. The floor, the decks and the roof can all be climbed to.
static func _guildhall(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var f := _frame(GUILD.x, GUILD.y, 180)
	var a := _at(f, 3.3, 0, 0)  # the finished half, 7.4 by 7.6
	Toff._block(o, _at(f, 0, -1.8, 0), 14.4, 2.5, 8.0, Toff.SLATE, 1.0, Toff.GRIT_LIT)
	_solid(chunk, f, 0, 0, 14.2, 7.8, -INF, 0.7)
	for i in 2:
		Toff._block(o, _at(a, -0.6, -0.5, 4.2 + 0.4 * i), 2.8 + 0.3 * i, 0.98 - 0.24 * i, 0.5, Toff.SLATE, 1.0, Toff.GRIT_LIT)
	Toff._block(o, _at(a, 0, 0.7, 0), 7.4, 3.3, 7.4, Toff.GRIT)
	if fine:
		for s in 4:
			var e := _side(a, s)
			for r in 7:
				for i in 5:
					if (r * 5 + i * 3 + s) % 4 != 0:
						Toff._block(o, _at(e, -2.9 + 1.44 * i + 0.3 * (r % 2) - 0.15, 0.76 + 0.46 * r, 3.7), 1.34, 0.4, 0.07, Toff.GRIT.lerp(Toff.GRIT_LIT, 0.14 * ((r + i * 2) % 4)))
	# The door between two columns, and a round light over it.
	Toff._block(o, _at(a, -0.6, 0.7, 3.72), 1.9, 2.7, 0.16, Toff.INK)
	Toff._block(o, _at(a, -0.6, 0.7, 3.76), 1.6, 2.5, 0.16, Toff.RED.darkened(0.2))
	Toff._block(o, _at(a, -0.6, 0.7, 3.82), 0.07, 2.5, 0.12, Toff.INK)
	for s in [-1.0, 1.0]:
		Toff._lathe(o, a * Vector3(-0.6 + s * 1.3, 0.6, 3.95), [[0.34, 0.0], [0.24, 0.2], [0.21, 2.6], [0.34, 2.8], [0.34, 3.0], [0.0, 3.0]], 10 if fine else 6, [Toff.GRIT_LIT])
		_lantern(o, lamps, a * Vector3(-0.6 + s * 1.85, 2.3, 4.05), 0.2)
	_pane(o, lamps, _at(a, 2.4, 1.6, 3.72), 1.3, 1.7, true)
	for s in [1, 2]:
		for i in 2:
			_pane(o, lamps, _at(_side(a, s), -1.7 + 3.4 * i, 1.6, 3.7), 1.4, 1.7, i == 0)
	# Its upper storey.
	Toff._block(o, _at(a, 0, 4.0, 0), 7.7, 3.0, 7.7, PLASTER)
	for s in 4:
		var e := _side(a, s)
		for y in [4.0, 6.8]:
			Toff._block(o, _at(e, 0, y, 3.86), 7.9, 0.24, 0.16, Toff.INK)
		for i in 5:
			Toff._block(o, _at(e, 1.9 * i - 3.8, 4.0, 3.86), 0.2, 3.0, 0.16, Toff.INK)
		if s != 3:
			for i in 4:
				if s != 0 or i in [0, 3]:
					_pane(o, lamps, _at(e, 1.9 * i - 2.85, 5.0, 3.86), 1.2, 1.3, (i + s) % 3 != 1)
	_solid(chunk, a, 0, 0, 7.4, 7.4, -INF, 7.1)
	_sweep(o, _at(a, 0, 7.05, 0), 10.0, 10.2, 3.1, 4.6, 0.95)
	_solid(chunk, a, 0, 0, 8.8, 9.0, 6.9, 7.4, 1.6)
	# The bell turret, begun: four posts and no roof, and no bell.
	for x in [-0.8, 0.8]:
		for z in [-0.8, 0.8]:
			Toff._block(o, _at(a, x, 9.0, z), 0.2, 2.7 - 0.5 * float(x > 0.0 and z > 0.0), 0.2, OAK_LIT)
	for s in 4:
		Toff._block(o, _at(_side(a, s), 0, 10.7, 0.8), 1.9, 0.16, 0.16, OAK)
	# The other half: posts, beams, bare rafters.
	for x in [-6.8, -3.9, -1.0]:
		for z in [-3.5, 0.0, 3.5]:
			var p := _at(f, x, 0.7, z)
			if x < -1.5:
				Toff._block(o, p, 0.3, 6.2, 0.3, OAK_LIT if z != 0.0 else OAK)
				_post_at(chunk, p.origin, 0.2)
		for y in [3.7, 6.7]:
			Toff._block(o, _at(f, x, y, 0), 0.26, 0.26, 7.4, OAK)
		for s in [-1.0, 1.0]:
			Toff._bar(o, f * Vector3(x, 6.9, s * 4.4), f * Vector3(x, 10.0, 0), 0.2, OAK_LIT)
	for z in [-3.5, 3.5]:
		for y in [3.7, 6.75]:
			Toff._block(o, _at(f, -4.0, y, z), 6.2, 0.26, 0.24, OAK)
	Toff._block(o, _at(f, -4.0, 9.9, 0), 6.4, 0.24, 0.24, OAK)
	for x in ([-5.4, -2.5] if fine else []):
		for s in [-1.0, 1.0]:
			Toff._bar(o, f * Vector3(x, 6.9, s * 4.4), f * Vector3(x, 10.0, 0), 0.14, OAK_LIT)
	Toff._bar(o, f * Vector3(-6.7, 0.9, -3.5), f * Vector3(-4.0, 3.7, -3.5), 0.16, OAK)
	# Half a wall of plaster someone got bored of.
	for i in 4:
		Toff._block(o, _at(f, -6.8, 0.7, -3.0 + 0.9 * i), 0.24, 2.4 - 0.55 * i, 0.9, PLASTER.darkened(0.06 * i))
	# A sheet over the open side of the roof.
	for i in 4:
		var x := -5.9 + 1.42 * i
		for s in [1.0, -1.0]:
			Toff._quad(o, f * Vector3(x - 0.68, 10.12, 0.0), f * Vector3(x + 0.68, 10.12, 0.0), f * Vector3(x + 0.68, 8.0 + 0.2 * (i % 2), -2.95), f * Vector3(x - 0.68, 8.0 + 0.2 * (i % 2), -2.95), f.basis * Vector3(0, s, -s), [Toff.PAPER, Toff.INDIGO][i % 2].darkened(0.1), f * Vector3(x, 9.0 - 6.0 * s, -1.0))
	# The scaffold: poles, two decks of planks, a ladder, a hoist with a stone on it.
	var z0 := 5.55
	for i in 6:
		var x := -7.6 + 2.35 * i
		for z in [z0 - 1.05, z0]:
			var p := _at(f, x, -0.3, z)
			if i == 5 and z < z0 or i == 4 and z < z0:
				continue  # the steps' and the door's room
			Toff._bar(o, p.origin, p * Vector3(0.04, 7.0 + 0.5 * (i % 2) if i < 5 else 4.1, 0), 0.13, STRAW.darkened(0.25))
			_post_at(chunk, p.origin, 0.1)
		for y in ([2.6, 4.9] if i < 5 else [2.6]):
			Toff._bar(o, f * Vector3(x, y - 0.12, z0 - 1.25), f * Vector3(x, y - 0.12, z0 + 0.25), 0.1, STRAW.darkened(0.25))
			if fine:
				Toff._block(o, _at(f, x, y - 0.22, z0), 0.24, 0.2, 0.24, STRAW)
	for q in [[2.6, -1.72, 11.9], [4.9, -2.9, 9.5]]:
		for k in 3:
			Toff._block(o, _at(f, float(q[1]) + 0.15 * (k - 1), float(q[0]) - 0.05, z0 - 0.93 + 0.4 * k), q[2], 0.07, 0.37, [OAK_LIT, OAK, OAK_LIT.darkened(0.08)][k])
		_solid(chunk, f, q[1], z0 - 0.5, q[2], 1.0, float(q[0]) - 0.1, float(q[0]) + 0.02)
		Toff._bar(o, f * Vector3(float(q[1]) - float(q[2]) * 0.5, float(q[0]) + 0.95, z0 + 0.06), f * Vector3(float(q[1]) + float(q[2]) * 0.5, float(q[0]) + 0.95, z0 + 0.06), 0.08, STRAW.darkened(0.25))
	Toff._bar(o, f * Vector3(-7.6, 0.0, z0 + 0.1), f * Vector3(-5.2, 4.8, z0 + 0.1), 0.09, STRAW.darkened(0.3))
	for s in [-0.22, 0.22]:
		Toff._bar(o, f * Vector3(-4.6 + s, -0.1, z0 + 1.0), f * Vector3(-4.6 + s, 3.4, z0 + 0.2), 0.08, OAK_LIT)
	for i in 8:
		Toff._bar(o, f * Vector3(-4.82, 0.25 + 0.4 * i, z0 + 0.92 - 0.092 * i), f * Vector3(-4.38, 0.25 + 0.4 * i, z0 + 0.92 - 0.092 * i), 0.06, OAK)
	Toff._bar(o, f * Vector3(-7.2, 5.0, z0 - 0.5), f * Vector3(-7.2, 8.4, z0 - 0.5), 0.16, OAK)
	Toff._bar(o, f * Vector3(-6.4, 8.0, z0 - 0.9), f * Vector3(-9.2, 8.5, z0 + 0.4), 0.14, OAK)
	Toff._bar(o, f * Vector3(-9.0, 8.45, z0 + 0.3), f * Vector3(-9.0, 2.85, z0 + 0.3), 0.05, STRAW)
	Toff._block(o, _at(f, -9.0, 2.2, z0 + 0.3), 0.9, 0.7, 0.6, Toff.GRIT, 1.0, Toff.GRIT_LIT)
	# Cloths hung from the upper deck, and the Alderman's sign, which came first.
	_cloth(o, _at(f, -5.4, 4.8, z0 + 0.1), 3.4, 1.5, 4, [Toff.INDIGO.lightened(0.05), Toff.INDIGO])
	_city(o, _at(a, 1.35, 4.35, 4.06), 4.6, 1.4)
	var g := f * Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, -0.2), Vector3(6.4, 0.0, 4.7))
	_city(o, g, 2.6, 0.9)
	_city(o, _at(g, 0.2, 0.0, 0.18), 2.6, 0.9)
	_solid(chunk, f, 6.4, 4.7, 2.6, 0.6, -INF, 0.9)
	# Timber and dressed stone for a wall nobody has started.
	for i in 6:
		Toff._bar(o, f * Vector3(-10.0 + 0.3 * (i % 3), 0.12 + 0.26 * (i / 3), -3.4), f * Vector3(-10.0 + 0.3 * (i % 3), 0.12 + 0.26 * (i / 3), 0.6), 0.26, OAK_LIT if i % 2 else OAK)
	_solid(chunk, f, -9.7, -1.4, 0.8, 4.0, -INF, 0.5)


## A board with CITY on it in ink, w by h; f: its foot's middle, +z the side it reads from.
static func _city(o: Array, f: Transform3D, w: float, h: float) -> void:
	Toff._block(o, f, w, h, 0.1, Toff.INK)
	Toff._block(o, _at(f, 0, 0.08, 0.03), w - 0.16, h - 0.16, 0.1, Toff.PAPER)
	var u := w / 5.2
	var b := h * 0.22
	var t := h * 0.78
	var z := 0.1
	# C, I, T, Y, as strokes from one point to another.
	for l in [[-1.46, t, -2.14, t], [-2.14, t, -2.14, b], [-2.14, b, -1.46, b], [-0.72, t, -0.72, b],
			[0.02, t, 0.88, t], [0.45, t, 0.45, b], [1.42, t, 1.8, h * 0.5], [2.18, t, 1.8, h * 0.5], [1.8, h * 0.5, 1.8, b]]:
		Toff._bar(o, f * Vector3(float(l[0]) * u, l[1], z), f * Vector3(float(l[2]) * u, l[3], z), 0.11 * h + 0.02, Toff.INDIGO.darkened(0.4))


# ---------------------------------------------------------------- the fights' places

## A spoked wheel standing along f's z, its hub at `at`.
static func _wheel(o: Array, f: Transform3D, at: Vector3, r: float) -> void:
	var n := 12 if Kit.dressed() else 6
	for i in n:
		var a := Vector2.from_angle(TAU * i / n) * r
		var b := Vector2.from_angle(TAU * (i + 1) / n) * r
		Toff._bar(o, f * (at + Vector3(0, a.y, a.x)), f * (at + Vector3(0, b.y, b.x)), 0.055, Toff.INK)
		if i % 2 == 0 and Kit.dressed():
			Toff._bar(o, f * at, f * (at + Vector3(0, a.y, a.x)), 0.025, OAK_LIT)
	Toff._block(o, _at(f, at.x, at.y - 0.05, at.z), 0.12, 0.1, 0.1, Toff.BRASS)


## An empty bath chair, its front to +z: two big wheels, a little one on the tiller, a wicker tub with a hood, the blanket left on the seat.
static func _bath_chair(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	for s in [-1.0, 1.0]:
		_wheel(o, f, Vector3(s * 0.47, 0.46, -0.2), 0.46)
		Toff._block(o, _at(f, s * 0.35, 0.5, -0.05), 0.07, 0.46, 0.9, STRAW.darkened(0.25), 1.0, STRAW)
		Toff._bar(o, f * Vector3(s * 0.33, 0.5, 0.35), f * Vector3(s * 0.12, 0.3, 1.0), 0.05, Toff.INK)
	Toff._bar(o, f * Vector3(-0.5, 0.46, -0.2), f * Vector3(0.5, 0.46, -0.2), 0.06, Toff.INK)
	Toff._block(o, _at(f, 0, 0.44, -0.05), 0.72, 0.12, 0.9, STRAW.darkened(0.35))
	Toff._block(o, f * Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, 0.5, -0.46)), 0.74, 0.95, 0.08, STRAW.darkened(0.15))
	# The hood, folded half back: three hoops with cloth between.
	var last: Array = []
	for i in 4:
		var turn := -0.25 + 0.42 * i
		var hoop: Array = []
		for k in 5:
			var u := PI * k / 4.0
			hoop.append(f * (Vector3(0, 1.0, -0.42) + Basis(Vector3.RIGHT, turn) * Vector3(-cos(u) * 0.4, sin(u) * 0.62, 0)))
		if not last.is_empty():
			for k in 4:
				Toff._quad(o, last[k], last[k + 1], hoop[k + 1], hoop[k], hoop[k] - f * Vector3(0, 1.0, -0.42), Toff.INDIGO, f * Vector3(0, 1.0, -0.42))
				Toff._quad(o, last[k], last[k + 1], hoop[k + 1], hoop[k], f * Vector3(0, 1.0, -0.42) - hoop[k], Toff.INK, hoop[k] * 2.0 - f * Vector3(0, 1.0, -0.42))
		last = hoop
	Toff._block(o, f * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.6, 0.12)), 0.6, 0.09, 0.62, Toff.RED)  # the blanket
	Toff._block(o, f * Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, 0.2, 0.48)), 0.58, 0.46, 0.05, Toff.RED.darkened(0.12))
	_wheel(o, f, Vector3(0, 0.2, 1.05), 0.2)
	Toff._block(o, _at(f, 0, 0.28, 0.72), 0.5, 0.05, 0.4, OAK)
	Toff._bar(o, f * Vector3(0, 0.36, 1.05), f * Vector3(0.0, 0.98, 0.5), 0.045, Toff.INK)
	Toff._bar(o, f * Vector3(-0.16, 0.98, 0.5), f * Vector3(0.16, 0.98, 0.5), 0.05, Toff.BRASS)
	var c := f * Vector3(0, 0, 0.1)
	chunk.obstacles.append(Vector3(c.x, c.z, 0.65))


## The strokes of VOTE, each letter in a unit box: [from, to] pairs.
const VOTE := [[[0, 1, 0.5, 0], [0.5, 0, 1, 1]], [[0, 0, 0, 1], [0, 1, 1, 1], [1, 1, 1, 0], [1, 0, 0, 0]], [[0, 1, 1, 1], [0.5, 1, 0.5, 0]], [[0, 0, 0, 1], [0, 1, 1, 1], [0, 0.5, 0.8, 0.5], [0, 0, 1, 0]]]


## Pomfret's own mayor-making, its front to +z: a low platform with a borrowed chair on it, a banner over that, a string of flags to each side.
static func _hustings(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	for i in 6:
		Toff._block(o, _at(f, -1.5 + 0.6 * i, -0.3, 0), 0.56, 0.72, 2.6, OAK if i % 2 else OAK.lerp(OAK_LIT, 0.4), 1.0, OAK_LIT)
	Toff._block(o, _at(f, 0, -0.3, 1.55), 1.6, 0.5, 0.5, OAK)
	_solid(chunk, f, 0, 0, 3.6, 2.6, -INF, 0.42)
	# The chair: high in the back, too big for anybody.
	Toff._block(o, _at(f, 0, 0.42, -0.5), 1.0, 0.55, 0.8, Toff.INK, 1.0, Toff.RED)
	Toff._block(o, _at(f, 0, 0.42, -0.95), 1.1, 2.1, 0.14, Toff.INK, 0.86)
	for s in [-1.0, 1.0]:
		Toff._block(o, _at(f, s * 0.5, 0.9, -0.5), 0.12, 0.36, 0.8, Toff.INK, 1.0, Toff.BRASS)
		Toff._block(o, _at(f, s * 0.46, 2.5, -0.95), 0.16, 0.22, 0.16, Toff.BRASS, 0.3)
	_solid(chunk, f, 0, -0.7, 1.2, 0.8, 0.42, 2.4)
	# The banner and its poles.
	for s in [-1.0, 1.0]:
		Toff._block(o, _at(f, s * 1.95, -0.3, -1.2), 0.15, 4.7, 0.15, Toff.INK, 0.8)
		var foot := f * Vector3(s * 1.95, 0, -1.2)
		_post_at(chunk, foot, 0.15)
	Toff._block(o, _at(f, 0, 2.95, -1.2), 3.7, 1.15, 0.05, Toff.PAPER.darkened(0.08))
	for i in 4:
		for l: Array in VOTE[i]:
			var x := -1.5 + 0.82 * i
			Toff._bar(o, f * Vector3(x + 0.54 * float(l[0]), 3.18 + 0.68 * float(l[1]), -1.16), f * Vector3(x + 0.54 * float(l[2]), 3.18 + 0.68 * float(l[3]), -1.16), 0.11, Toff.INK)
	for s in [-1.0, 1.0]:
		var a := f * Vector3(s * 1.95, 4.2, -1.2)
		var g := f * Vector3(s * 5.6, 0, 0.6)
		g.y = Land.height(g.x, g.z)
		Toff._box(o, g - Vector3.UP * 0.3, Vector3(0.13, 3.3, 0.13), Toff.INK)
		_post_at(chunk, g, 0.13)
		var last := a
		for k in range(1, 9):
			var p := a.lerp(g + Vector3.UP * 2.9, k / 8.0) - Vector3.UP * 0.5 * sin(PI * k / 8.0)
			Toff._bar(o, last, p, 0.035, Toff.INK)
			var side := (p - last) * 0.32
			var m := (p + last) * 0.5
			var col: Color = [Toff.INDIGO, Toff.PAPER, Toff.SLATE][k % 3]
			for way in [-1.0, 1.0]:  # both faces
				Toff._tri(o, m - side, m + side, m - Vector3.UP * 0.42, f.basis.z * way, col, m - f.basis.z * way)
			last = p


## The ballot box on its stand, the slot brass, the one vote hanging out.
static func _ballot(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	for x in [-0.22, 0.22]:
		for z in [-0.16, 0.16]:
			Toff._bar(o, f * Vector3(x * 1.4, -0.2, z * 1.4), f * Vector3(x, 0.72, z), 0.07, OAK)
	Toff._block(o, _at(f, 0, 0.7, 0), 0.8, 0.06, 0.6, OAK_LIT)
	Toff._block(o, _at(f, 0, 0.76, 0), 0.62, 0.5, 0.44, Toff.INK, 1.0, Toff.SLATE)
	Toff._block(o, _at(f, 0, 1.26, 0), 0.36, 0.03, 0.1, Toff.BRASS)
	Toff._block(o, f * Transform3D(Basis(Vector3.BACK, 0.25), Vector3(0.02, 1.2, 0)), 0.2, 0.26, 0.02, Toff.PAPER)
	Toff._block(o, _at(f, 0, 0.88, 0.22), 0.3, 0.24, 0.02, Toff.PAPER)
	Toff._block(o, _at(f, 0, 0.95, 0.235), 0.1, 0.1, 0.02, Toff.RED)
	_post_at(chunk, f.origin, 0.4)


# ---------------------------------------------------------------- Lido Bank

## A frame of Lido Bank: u along the river (it runs down +u), v away from it, on the ground there; `turn` in degrees from facing away from the river.
static func _bank(u: float, v: float, turn := 0.0) -> Transform3D:
	var p := Vector2(u, v).rotated(deg_to_rad(-LIDO_TURN)) + Land.LIDO
	return _frame(p.x, p.y, LIDO_TURN + turn)


static func _lido(chunk: Dictionary, rect: Rect2, o: Array, lamps: Array) -> void:
	var here := func(u: float, v: float) -> bool:
		var p := _bank(u, v).origin
		return rect.has_point(Vector2(p.x, p.z))
	if here.call(POOL_AT.x, POOL_AT.y):
		_pool(chunk, o, lamps)
	for i in HUTS.size():
		var h: Array = HUTS[i]
		if here.call(h[0], h[1]):
			_hut(chunk, o, lamps, _bank(h[0], h[1], h[2]), i)
	if here.call(STAND_AT.x, STAND_AT.y):
		_bandstand(chunk, o, lamps, _bank(STAND_AT.x, STAND_AT.y, -14.0))
	for i in SCREENS.size():
		if here.call(SCREENS[i][0], SCREENS[i][1]):
			_screen(chunk, o, _bank(SCREENS[i][0], SCREENS[i][1], SCREENS[i][2]), i)
	for i in CHAIRS.size():
		if here.call(CHAIRS[i][0], CHAIRS[i][1]):
			_deckchair(chunk, o, _bank(CHAIRS[i][0], CHAIRS[i][1], CHAIRS[i][2]), i)
	if here.call(WATCH.x, WATCH.y):
		_watch(chunk, o, _bank(WATCH.x, WATCH.y, 250.0))
	for i in BITS.size():
		if here.call(BITS[i][0], BITS[i][1]) and (i < 5 or Kit.dressed()):
			var f := _bank(BITS[i][0], BITS[i][1], BITS[i][2])
			match i:
				0: _bit_line(chunk, o, f)
				1: _bit_ice(chunk, o, f)
				2: _bit_kappa(chunk, o, f)
				3: _bit_hat(chunk, o, f)
				4: _bit_rules(chunk, o, f)
				5: _bit_spiders(o, f)
				6: _bit_geta(o)


## The plunge pool: an oval of coping stones one steps over, water to the shins, what the river brings in laid on it in three stripes; the
## trough that feeds it with its wheel in the river, and the torii of the diving stage at the upstream end.
static func _pool(chunk: Dictionary, o: Array, lamps: Array) -> void:
	var fine: bool = Kit.dressed()
	var f := _bank(POOL_AT.x, POOL_AT.y)
	var a := POOL_R.x
	var b := POOL_R.y
	var n := 26 if fine else 14
	for i in n:
		var t := TAU * (i + 0.5) / n
		var way := Vector2(-a * sin(t), b * cos(t))
		var g := f * Transform3D(Basis(Vector3.UP, atan2(-way.y, way.x)), Vector3(a * cos(t), 0, b * sin(t)))
		var l := way.length() * TAU / n
		Toff._block(o, _at(g, 0, -0.5, 0), l + 0.14, 0.9 + 0.03 * (i % 3), 0.72, Toff.SLATE.darkened(0.06 * (i % 2)), 0.96, Toff.GRIT_LIT.lerp(Toff.PAPER, 0.1 * (i % 4)))
		_solid(chunk, g, 0, 0, l, 0.6, -INF, 0.38)
	# The water, ring by ring; the stripes start under the trough's lip, side by side, and trail off down the pool.
	var y := 0.26
	var deep := SPA.lerp(Toff.INDIGO, 0.45)
	var rings := [0.0, 0.5, 0.8, 0.98] if fine else [0.0, 0.98]
	for k in rings.size() - 1:
		for i in n:
			var c := deep.lerp(SPA.lightened(0.12), [0.0, 0.35, 0.8][k] if fine else 0.3)
			var p: Array = []
			for q in [[k, i], [k, i + 1], [k + 1, i + 1], [k + 1, i]]:
				var t := TAU * float(q[1]) / n
				p.append(f * Vector3(a * cos(t) * float(rings[q[0]]), y, b * sin(t) * float(rings[q[0]])))
			Toff._quad(o, p[0], p[1], p[2], p[3], Vector3.UP, c, f * Vector3(0, -3, 0))
	var m := 16 if fine else 8
	for s in 3:
		var last: Array = []
		for i in m + 1:
			var on := func(t: float) -> Vector3:
				return Vector3(SPOUT + 0.34 * (s - 1) + 0.6 * t + (2.6 + 0.5 * s) * t * t, y + 0.012, -b + 0.55 + (3.4 - 0.55 * s) * sin(t * 1.9) + 0.16 * sin(t * 9.0 + s))
			var t := float(i) / m
			var side: Vector3 = ((on.call(t + 0.02) as Vector3) - (on.call(t - 0.02) as Vector3)).cross(Vector3.UP).normalized() * (0.17 + 0.1 * sin(PI * t)) * (1.0 - 0.75 * t * t)
			var row := [f * ((on.call(t) as Vector3) - side), f * ((on.call(t) as Vector3) + side)]
			if i > 0:
				Toff._quad(o, last[0], last[1], row[1], row[0], Vector3.UP, STRIPES[s], f * Vector3(0, -3, 0))
			last = row
	# The trough on its trestles, from the wheel's top to the pool, and what runs in it.
	var w0 := Vector3(SPOUT, 1.75, -b - 4.7)
	var w1 := Vector3(SPOUT, 1.05, -b + 0.35)
	for s in [-1.0, 1.0]:
		Toff._bar(o, f * (w0 + Vector3(s * 0.42, 0.1, 0)), f * (w1 + Vector3(s * 0.42, 0.1, 0)), 0.16, OAK)
	Toff._bar(o, f * (w0 - Vector3.UP * 0.08), f * (w1 - Vector3.UP * 0.08), 0.2, OAK_LIT)
	for s in 3:
		var x := 0.23 * (s - 1)
		Toff._bar(o, f * (w0 + Vector3(x, 0.02, 0)), f * (w1 + Vector3(x, 0.02, 0.1)), 0.22, STRIPES[s])
		var p := w1 + Vector3(x, 0.02, 0.1)
		for q in [Vector3(1.05 * x, -0.12, 0.26), Vector3(1.15 * x, -0.42, 0.45), Vector3(1.3 * x, y - w1.y - 0.12, 0.56)]:  # over the lip
			var to: Vector3 = w1 + q + Vector3(0, 0, 0.1)
			Toff._bar(o, f * p, f * to, 0.2, (STRIPES[s] as Color).lightened(0.14))
			p = to
	for t in [0.12, 0.5, 0.86]:
		var c := w0.lerp(w1, t)
		for s in [-1.0, 1.0]:
			Toff._bar(o, f * Vector3(c.x + s * 0.75, -1.2 if t < 0.2 else -0.3, c.z), f * Vector3(c.x + s * 0.4, c.y + 0.3, c.z), 0.14, Toff.INK)
		Toff._bar(o, f * (c + Vector3(-0.62, -0.18, 0)), f * (c + Vector3(0.62, -0.18, 0)), 0.13, Toff.INK)
	var hub := f * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(SPOUT - 0.2, 0.15, -b - 6.1))
	var spokes := 12 if fine else 8
	for i in spokes:
		var u := Vector2.from_angle(TAU * i / spokes) * 1.75
		var v := Vector2.from_angle(TAU * (i + 1) / spokes) * 1.75
		for x in [-0.4, 0.4]:
			Toff._bar(o, hub * Vector3(x, u.y, u.x), hub * Vector3(x, v.y, v.x), 0.12, Toff.INK)
			Toff._bar(o, hub * Vector3(x, 0, 0), hub * Vector3(x, u.y, u.x), 0.08, OAK)
		Toff._block(o, hub * Transform3D(Basis(Vector3.RIGHT, -TAU * i / spokes), Vector3(0, u.y, u.x)), 0.9, 0.08, 0.5, OAK_LIT if i % 3 else Toff.RED)
	Toff._bar(o, hub * Vector3(-1.0, 0, 0), hub * Vector3(1.0, 0, 0), 0.2, Toff.INK)
	for x in [-0.95, 0.95]:
		for s in [-1.0, 1.0]:
			Toff._bar(o, hub * Vector3(x, -2.2, s * 0.9), hub * Vector3(x, 0.25, 0), 0.17, Toff.INK)
	_stage(chunk, o, lamps, f)


## The diving stage: a deck on red legs with stairs up its back, its board run out through a small torii that stands in the water.
static func _stage(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D) -> void:
	var x := -POOL_R.x + 1.3
	for s in [-1.0, 1.0]:
		var p := _at(f, x, -0.3, s * 1.45)
		Toff._block(o, p, 0.62, 0.95, 0.62, Toff.INK, 0.9)
		Toff._block(o, f * Transform3D(Basis(Vector3.RIGHT, -s * 0.045), Vector3(x, 0.0, s * 1.45)), 0.34, 4.6, 0.34, Toff.RED, 0.86)
		_post_at(chunk, p.origin, 0.25)
		# The lintel in two lifts to each side, so that it curls.
		Toff._bar(o, f * Vector3(x, 4.62, 0), f * Vector3(x, 4.7, s * 1.35), 0.38, Toff.INK)
		Toff._bar(o, f * Vector3(x, 4.7, s * 1.3), f * Vector3(x, 5.05, s * 2.45), 0.34, Toff.INK)
		Toff._bar(o, f * Vector3(x, 4.36, 0), f * Vector3(x, 4.44, s * 2.0), 0.26, Toff.RED)
		_lantern(o, lamps, f * Vector3(x, 3.02, s * 1.02), 0.2)
	Toff._block(o, _at(f, x, 3.72, 0), 0.2, 0.24, 3.7, Toff.RED)
	Toff._block(o, _at(f, x, 3.9, 0), 0.26, 0.56, 0.62, Toff.INK)
	Toff._block(o, _at(f, x, 3.96, 0), 0.32, 0.44, 0.46, Toff.PAPER)
	# The deck and the board, and what of the ground is left for the stairs to climb.
	var top := 2.1
	for i in 5:
		Toff._block(o, _at(f, x - 2.75 + 0.5 * i, top - 0.14, 0), 0.47, 0.14, 2.3, OAK_LIT if i % 2 else OAK_LIT.darkened(0.12))
	_solid(chunk, f, x - 1.75, 0, 2.5, 2.3, top - 0.25, top)
	Toff._block(o, _at(f, x + 0.7, top - 0.06, 0), 3.4, 0.1, 0.72, Toff.PAPER.darkened(0.12))
	Toff._block(o, _at(f, x + 2.3, top - 0.05, 0), 0.24, 0.11, 0.74, Toff.RED)
	_solid(chunk, f, x + 0.7, 0, 3.4, 0.8, top - 0.2, top)
	for u in [x - 2.8, x - 0.75]:
		for s in [-1.0, 1.0]:
			Toff._block(o, _at(f, u, -0.4, s * 1.0), 0.2, top + 0.3, 0.2, Toff.RED)
			_post_at(chunk, f * Vector3(u, 0, s * 1.0), 0.12)
			Toff._block(o, _at(f, u, top, s * 1.08), 0.12, 0.95, 0.12, Toff.INK)
	for s in [-1.0, 1.0]:
		for h in [0.5, 0.88]:
			Toff._bar(o, f * Vector3(x - 2.85, top + h, s * 1.08), f * Vector3(x - 0.7, top + h, s * 1.08), 0.08, Toff.RED)
		Toff._bar(o, f * Vector3(x - 2.8, 0.2, s), f * Vector3(x - 0.75, top - 0.3, s), 0.11, Toff.INK)
	for i in 5:
		var u := x - 3.3 - 0.5 * i
		var h := top - 0.35 * (i + 1)
		Toff._block(o, _at(f, u, h - 0.12, 0), 0.5, 0.12, 1.5, OAK_LIT)
		_solid(chunk, f, u, 0, 0.5, 1.5, -INF, h)
	for s in [-1.0, 1.0]:
		Toff._bar(o, f * Vector3(x - 5.7, 0.15, s * 0.78), f * Vector3(x - 2.9, top - 0.05, s * 0.78), 0.2, Toff.INK)


## A changing hut, its door to +z: striped boards, split cloth, its number in brush strokes, a curled roof. They are not the same height.
static func _hut(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D, i: int) -> void:
	var h := 2.45 + 0.28 * ((i * 2) % 3)
	var w := 1.8
	var tone: Color = [Toff.INDIGO.lightened(0.08), Toff.SLATE, Toff.RED.darkened(0.15), Toff.SLATE, Toff.INDIGO.lightened(0.08)][i]
	Toff._block(o, _at(f, 0, -0.8, 0), w + 0.4, 0.98, w + 0.4, Toff.SLATE.darkened(0.15), 1.0, Toff.GRIT_LIT)
	Toff._block(o, _at(f, 0, 0.18, 0), w, h - 0.18, w, PLASTER, 0.97)
	_solid(chunk, f, 0, 0, w, w, -INF, h, 0.9)
	var n := 5 if Kit.dressed() else 3
	for s in [0, 1, 3]:
		var e := _side(f, s)
		for k in n:
			if k % 2 == 0 and not (s == 0 and k == 2 and n == 5):
				Toff._block(o, _at(e, w * ((k + 0.5) / n - 0.5) * 0.98, 0.18, w * 0.5 - 0.03), w / n - 0.02, h - 0.24, 0.07, tone, 0.98)
	Toff._block(o, _at(f, 0, 0.18, w * 0.5 - 0.02), 1.0, 1.95, 0.1, Toff.INK)
	_cloth(o, _at(f, 0, 2.05, w * 0.5 + 0.12), 0.98, 1.15, 2, [Toff.PAPER, Toff.PAPER.darkened(0.07)] if i != 1 else [Toff.INDIGO, Toff.INDIGO.lightened(0.1)])
	for k in i + 1:  # one to five, as strokes
		Toff._bar(o, f * Vector3(-0.26, 1.72 - 0.15 * k, w * 0.5 + 0.17), f * Vector3(0.26, 1.75 - 0.15 * k, w * 0.5 + 0.17), 0.055, Toff.INK if i != 1 else Toff.PAPER)
	if i % 2 == 0:
		_lantern(o, lamps, f * Vector3(0.72, 1.55, w * 0.5 + 0.2), 0.15)
	_sweep(o, _at(f, 0, h, 0), w + 1.2, w + 1.2, 1.25 + 0.2 * (i % 2), 0.0 if i % 2 else 0.8, 0.5)
	if i % 2:
		_finial(o, f * Vector3(0, h + 1.4, 0), 0.4)


## A panel of the timber screen between the bathers and the river, 2.3 wide: woven laths, or cloth with a wave on it.
static func _screen(chunk: Dictionary, o: Array, f: Transform3D, i: int) -> void:
	for s in [-1.0, 1.0]:
		Toff._block(o, _at(f, s * 1.15, -0.8, 0), 0.17, 3.05, 0.17, Toff.INK)
		Toff._block(o, _at(f, s * 1.15, 2.25, 0), 0.26, 0.2, 0.26, TILE_LIT, 0.2)
	for y in [0.18, 1.95]:
		Toff._block(o, _at(f, 0, y, 0), 2.3, 0.12, 0.12, Toff.INK)
	if i % 2:
		Toff._block(o, _at(f, 0, 0.3, 0), 2.1, 1.65, 0.04, Toff.PAPER.darkened(0.06))
		for s in [-0.035, 0.035]:
			var last := Vector3.ZERO
			for k in 13:  # the river, as one brush stroke
				var p := Vector3(-0.95 + 0.155 * k, 0.78 + 0.2 * sin(k * 0.95) * (1.0 - 0.05 * k) + 0.03 * k, s)
				if k > 0:
					Toff._bar(o, f * last, f * p, 0.17 - 0.011 * k, Toff.INDIGO)
				last = p
			Toff._lathe(o, f * Vector3(0.62, 1.3, s), [[0.0, 0.0], [0.17, 0.1], [0.17, 0.24], [0.0, 0.34]], 8, [Toff.RED], 0.3)
	else:
		var n := 9 if Kit.dressed() else 4
		for k in n:
			Toff._block(o, _at(f, 2.2 * ((k + 0.5) / n - 0.5), 0.3, 0.03 * (k % 2)), 2.2 / n - 0.05, 1.65, 0.05, [OAK, OAK_LIT, STRAW.darkened(0.25)][k % 3])
	_solid(chunk, f, 0, 0, 2.3, 0.14, -INF, 1.9)


## The bandstand: an eight-sided floor, red posts, a pagoda's two roofs. The band has gone; its instruments have not.
static func _bandstand(chunk: Dictionary, o: Array, lamps: Array, f: Transform3D) -> void:
	var fine: bool = Kit.dressed()
	var r := 2.2
	var turn := PI / 8.0  # a side, not a corner, to the front
	Toff._lathe(o, f.origin, [[r + 0.4, -2.4], [r + 0.4, 0.16], [r + 0.1, 0.18], [r + 0.1, 0.36], [0.0, 0.36]], 16 if fine else 8, [Toff.SLATE.darkened(0.12), Toff.GRIT_LIT, Toff.INK, OAK_LIT])
	for k in 4:
		_solid(chunk, f * Transform3D(Basis(Vector3.UP, PI * 0.25 * k), Vector3.ZERO), 0, 0, (r + 0.1) * 2.0, (r + 0.1) * 0.8, -INF, 0.36)
	Toff._block(o, _at(f, 0, -0.6, r + 0.5), 1.7, 0.72, 0.9, Toff.SLATE, 1.0, Toff.GRIT_LIT)  # its step
	_solid(chunk, f, 0, r + 0.5, 1.7, 0.7, -INF, 0.12)
	var on := func(k: int, rad: float, y: float) -> Vector3:
		return f * Vector3(sin(PI * 0.25 * k + turn) * rad, y, cos(PI * 0.25 * k + turn) * rad)
	for k in 8:
		var p: Vector3 = on.call(k, r, 0.36)
		Toff._block(o, Transform3D(f.basis, p), 0.22, 2.6, 0.22, Toff.RED, 0.94)
		Toff._block(o, Transform3D(f.basis, p), 0.36, 0.22, 0.36, Toff.INK)
		_post_at(chunk, p, 0.13)
		Toff._bar(o, on.call(k, r, 2.86), on.call(k + 1, r, 2.86), 0.2, Toff.INK)
		if k != 7:  # the side one goes in by
			for y in [0.72, 1.12]:
				Toff._bar(o, on.call(k, r, y), on.call(k + 1, r, y), 0.08, Toff.RED if y > 1.0 else Toff.INK)
			var mid := ((on.call(k, r, 0) as Vector3) + (on.call(k + 1, r, 0) as Vector3)) * 0.5
			var out := mid - f.origin
			chunk.solids.append(Solids.box(mid.x, mid.z, atan2(out.x, out.z), 1.5, 0.08, -INF, f.origin.y + 1.1))
		if k % 2:
			_lantern(o, lamps, on.call(k, r + 0.45, 2.2), 0.18)
	_eight(o, f, 2.95, 1.7, r + 1.15, 1.0, turn)
	Toff._lathe(o, f.origin, [[1.05, 4.1], [1.05, 4.75], [0.0, 4.75]], 8, [Toff.PAPER, Toff.INK])
	for k in 8:
		Toff._bar(o, on.call(k, 1.06, 4.05), on.call(k, 1.06, 4.8), 0.12, Toff.RED)
	_eight(o, f, 4.7, 1.6, 1.95, 0.0, turn)
	_finial(o, f * Vector3(0, 6.2, 0), 0.7)
	# The big drum on its side, with the band's fish on it; a tuba stood on its bell; stands with the one tune on each.
	var d := f * Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.85, 1.02, -0.9))
	var drum := Toff._new()
	Toff._lathe(drum, Vector3.ZERO, [[0.0, -0.3], [0.62, -0.3], [0.66, -0.24], [0.62, 0.0], [0.66, 0.24], [0.62, 0.3], [0.0, 0.3]], 14 if fine else 8, [Toff.PAPER, Toff.BRASS, Toff.RED, Toff.RED, Toff.BRASS, Toff.PAPER])
	Toff._add(o, drum, d)
	Toff._bar(o, d * Vector3(-0.3, 0.32, 0.0), d * Vector3(0.22, 0.32, 0.0), 0.16, Toff.INK)
	Toff._bar(o, d * Vector3(0.2, 0.32, 0.0), d * Vector3(0.36, 0.32, -0.16), 0.08, Toff.INK)
	Toff._bar(o, d * Vector3(0.2, 0.32, 0.0), d * Vector3(0.36, 0.32, 0.16), 0.08, Toff.INK)
	_post_at(chunk, d.origin, 0.4)
	Toff._lathe(o, f * Vector3(1.0, 0.36, -0.8), [[0.46, 0.0], [0.3, 0.12], [0.15, 0.4], [0.11, 0.8], [0.2, 0.95], [0.2, 1.15], [0.0, 1.2]], 10 if fine else 6, [Toff.BRASS, Toff.BRASS, Toff.BRASS.darkened(0.15)])
	Toff._bar(o, f * Vector3(1.14, 0.9, -0.8), f * Vector3(1.38, 1.0, -0.8), 0.1, Toff.BRASS)
	Toff._bar(o, f * Vector3(1.38, 0.95, -0.8), f * Vector3(1.38, 1.5, -0.8), 0.1, Toff.BRASS)
	Toff._bar(o, f * Vector3(1.38, 1.46, -0.8), f * Vector3(1.05, 1.5, -0.7), 0.08, Toff.BRASS)
	_post_at(chunk, f * Vector3(1.0, 0, -0.8), 0.35)
	for x in [-0.1, 1.45]:
		var g := f * Transform3D(Basis(Vector3.UP, -0.4 * x), Vector3(x, 0.36, 0.35))
		Toff._bar(o, g.origin, g * Vector3(0, 1.0, 0), 0.05, Toff.INK)
		Toff._block(o, g * Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0, 0.95, 0)), 0.46, 0.36, 0.03, Toff.PAPER)


## An eight-sided roof from its eaves (y0, out to r) up to r1, steep at the top, its corners drawn up into horns.
static func _eight(o: Array, f: Transform3D, y0: float, h: float, r: float, r1: float, turn: float) -> void:
	var bands := 4 if Kit.dressed() else 2
	var spot := func(k: float, t: float) -> Vector3:
		var corner := absf(fposmod(k, 1.0) - 0.5) * 2.0  # 1 at a corner, 0 half way along a side
		var a := PI * 0.25 * k + turn
		var lift := 0.42 * pow(corner, 2.0) * (1.0 - t) * (1.0 - t)
		var rad := lerpf(r, r1, t) * (lerpf(0.93, 1.0, corner) + 0.06 * corner * (1.0 - t))
		return f * Vector3(sin(a) * rad, y0 + h * (0.25 * t + 0.75 * t * t) + lift, cos(a) * rad)
	var mid := f * Vector3(0, y0 - 0.5, 0)
	for k in 16:
		var u := k * 0.5
		var out: Vector3 = (spot.call(u + 0.25, 0.0) as Vector3) - f * Vector3(0, y0, 0)
		for i in bands:
			var t := float(i) / bands
			var t1 := float(i + 1) / bands
			Toff._quad(o, spot.call(u, t), spot.call(u + 0.5, t), spot.call(u + 0.5, t1), spot.call(u, t1), out + Vector3.UP * r, TILE if (i + k / 2) % 2 else TILE.lerp(TILE_LIT, 0.35), mid)
			if k % 2 == 0:
				Toff._bar(o, spot.call(u, t), spot.call(u, t1), 0.15, TILE_LIT)
		var a: Vector3 = spot.call(u, 0.0)
		var b: Vector3 = spot.call(u + 0.5, 0.0)
		Toff._quad(o, a, b, b - Vector3.UP * 0.16, a - Vector3.UP * 0.16, out, TILE_LIT, mid)
		Toff._tri(o, a - Vector3.UP * 0.16, b - Vector3.UP * 0.16, f * Vector3(0, y0 + 0.1, 0), Vector3.DOWN, Toff.INK.lightened(0.04), mid + Vector3.UP * 3.0)
		if k % 2 == 0:
			Toff._bar(o, a, a + (a - (spot.call(u, 0.25) as Vector3)).normalized() * 0.34 + Vector3.UP * 0.16, 0.12, TILE_LIT)


## A deckchair, its sitter's feet to +z; striped, as the bathers are.
static func _deckchair(chunk: Dictionary, o: Array, f: Transform3D, i: int) -> void:
	for s in [-0.36, 0.36]:
		Toff._bar(o, f * Vector3(s, 0.0, 0.62), f * Vector3(s, 1.12, -0.58), 0.07, OAK_LIT)
		Toff._bar(o, f * Vector3(s * 0.9, 0.0, -0.55), f * Vector3(s * 0.9, 0.66, 0.5), 0.07, OAK)
	for k in 5:
		var x := 0.13 * (k - 2)
		var c: Color = STRIPES[(k / 2 + i) % 3] if k % 2 == 0 else Toff.PAPER
		var a := f * Vector3(x, 1.06, -0.54)
		var b := f * Vector3(x, 0.32, -0.02)
		for q in [[a, b], [b, f * Vector3(x, 0.6, 0.46)]]:
			for s in [1.0, -1.0]:
				var side := f.basis.x * 0.065
				Toff._quad(o, q[0] - side, q[0] + side, q[1] + side, q[1] - side, f.basis * Vector3(0, 1, 0.4) * s, c, f * Vector3(0, 0.6 - 3.0 * s, 0))
	_post_at(chunk, f.origin, 0.35)


## The lifeguard's high chair, its back to the river's side: a ladder, a parasol of oiled paper, a ring nobody has thrown.
static func _watch(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			Toff._bar(o, f * Vector3(x * 0.62, -0.3, z * 0.62), f * Vector3(x * 0.38, 2.0, z * 0.36), 0.13, Toff.PAPER.darkened(0.1))
	for i in 4:
		Toff._bar(o, f * Vector3(-0.56 + 0.04 * i, 0.35 + 0.42 * i, 0.56 - 0.05 * i), f * Vector3(0.56 - 0.04 * i, 0.35 + 0.42 * i, 0.56 - 0.05 * i), 0.09, Toff.RED)
	Toff._block(o, _at(f, 0, 1.96, 0), 0.95, 0.12, 0.9, Toff.PAPER)
	Toff._block(o, f * Transform3D(Basis(Vector3.RIGHT, -0.14), Vector3(0, 2.05, -0.4)), 0.9, 0.85, 0.09, Toff.RED)
	Toff._bar(o, f * Vector3(0.0, 2.0, -0.5), f * Vector3(0.0, 4.3, -0.42), 0.08, Toff.INK)
	Toff._lathe(o, f * Vector3(0, 3.7, -0.42), [[1.35, 0.0], [0.75, 0.32], [0.0, 0.56]], 12, [Toff.RED, Toff.PAPER])
	Toff._lathe(o, f * Vector3(0, 3.69, -0.42), [[1.35, 0.0], [0.0, 0.5]], 12, [Toff.INK.lightened(0.08)])
	for k in 10:  # the ring, hung on its side
		var a := Vector2.from_angle(TAU * k / 10.0) * 0.36
		var b := Vector2.from_angle(TAU * (k + 1.05) / 10.0) * 0.36
		Toff._bar(o, f * Vector3(0.66, 1.25 + a.y, a.x), f * Vector3(0.66, 1.25 + b.y, b.x), 0.17, Toff.RED if k % 5 < 2 else Toff.PAPER)
	_post_at(chunk, f.origin, 0.65)


## ---- The Lido's small things (BITS), each about its own foot and facing +z.

## A lathe turned to lie in any frame (its axis is f's y).
static func _turned(o: Array, f: Transform3D, prof: Array, segs: int, cols: Array, squash := 1.0) -> void:
	var a := Toff._new()
	Toff._lathe(a, Vector3.ZERO, prof, segs, cols, squash)
	Toff._add(o, a, f)


## A ring stood up in f's face, n pieces round.
static func _hoop(o: Array, f: Transform3D, r: float, thick: float, n: int, cols: Array) -> void:
	for k in n:
		var a := Vector2.from_angle(TAU * k / n) * r
		var b := Vector2.from_angle(TAU * (k + 1.05) / n) * r
		Toff._bar(o, f * Vector3(a.x, a.y, 0), f * Vector3(b.x, b.y, 0), thick, cols[k % cols.size()])


## The drying line: two striped bathing costumes, a ninja's whole suit, and headbands, on a rope between bamboo poles.
static func _bit_line(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	var fine: bool = Kit.dressed()
	for s in [-1.0, 1.0]:
		Toff._bar(o, f * Vector3(s * 1.75, -0.4, 0), f * Vector3(s * 1.6, 2.15, 0), 0.09, STRAW.darkened(0.25))
		_post_at(chunk, f * Vector3(s * 1.7, 0, 0), 0.1)
		if fine:
			Toff._bar(o, f * Vector3(s * 1.45, 2.25, 0), f * Vector3(s * 1.85, 1.85, 0), 0.05, STRAW.darkened(0.35))
			for y in [0.5, 1.1]:
				Toff._bar(o, f * Vector3(s * (1.7 - 0.06 * y), y, 0), f * Vector3(s * (1.7 - 0.06 * y), y + 0.05, 0), 0.12, STRAW.darkened(0.4))
	var hang := func(x: float) -> float:
		return 1.78 + 0.1 * x * x
	for k in 8:
		var x := -1.62 + 0.405 * k
		Toff._bar(o, f * Vector3(x, hang.call(x), 0), f * Vector3(x + 0.405, hang.call(x + 0.405), 0), 0.035, Toff.INK)
	for i in 2:
		var g := _at(f, [-1.15, 0.95][i], hang.call(1.0) - 0.02, 0) * Transform3D(Basis(Vector3.RIGHT, 0.1 - 0.2 * i), Vector3.ZERO)
		for k in 5:
			Toff._block(o, _at(g, 0, -0.29 - 0.15 * k, 0), 0.4 + 0.02 * absf(k - 1.5), 0.15, 0.05, STRIPES[i] if k % 2 == 0 else Toff.PAPER.darkened(0.06))
		for s in [-1.0, 1.0]:
			Toff._block(o, _at(g, s * 0.13, -0.14, 0), 0.09, 0.18, 0.045, STRIPES[i])
			Toff._block(o, _at(g, s * 0.115, -1.05, 0), 0.19, 0.16, 0.05, STRIPES[i])
	var suit := _at(f, -0.12, 1.77, 0)
	var black := Toff.INK.lightened(0.1)
	Toff._block(o, _at(suit, 0, -0.62, 0), 0.36, 0.62, 0.07, black, 1.2)
	Toff._block(o, _at(suit, 0, -0.52, 0), 0.4, 0.09, 0.09, Toff.RED.darkened(0.25))
	for s in [-1.0, 1.0]:
		Toff._bar(o, suit * Vector3(s * 0.18, -0.09, 0), suit * Vector3(s * 0.5, -0.34, 0), 0.14, black)
		Toff._bar(o, suit * Vector3(s * 0.1, -0.58, 0), suit * Vector3(s * 0.13, -1.12, 0), 0.15, black)
	if fine:
		for i in 3:  # the headbands: a strip over the rope, its plate, its two tails
			var g := _at(f, [-0.68, 0.45, 1.36][i], hang.call(0.6) - 0.02, 0)
			var c: Color = [Toff.INDIGO.lightened(0.12), Toff.RED.darkened(0.2), Toff.PINE][i]
			for s in [-1.0, 1.0]:
				Toff._bar(o, g * Vector3(s * 0.02, 0.02, 0), g * Vector3(s * 0.07, -0.55 - 0.07 * s, 0.03 * s), 0.055, c)
			Toff._block(o, _at(g, 0.0, -0.22, 0.03), 0.15, 0.1, 0.05, Toff.GRIT_LIT)


## The shaved-ice handcart: a block, the mill that shaves it, and three bowls in the river's three flavours.
static func _bit_ice(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	var fine: bool = Kit.dressed()
	Toff._block(o, _at(f, 0, 0.4, 0), 1.0, 0.48, 0.56, Toff.INDIGO.lightened(0.1), 1.12)
	Toff._block(o, _at(f, 0, 0.88, 0), 1.26, 0.07, 0.74, OAK_LIT)
	_solid(chunk, f, 0, 0, 1.2, 0.7, -INF, 1.0)
	Toff._block(o, _at(f, -0.36, 0.95, -0.05), 0.36, 0.24, 0.34, SPA.lerp(Toff.PAPER, 0.72), 0.88)
	for s in [-1.0, 1.0]:
		_wheel(o, f, Vector3(s * 0.66, 0.34, -0.02), 0.34)
		Toff._bar(o, f * Vector3(s * 0.46, 0.82, -0.3), f * Vector3(s * 0.46, 0.92, -0.85), 0.06, OAK)
	# The oiled-paper parasol, leaning; its underside is a second, flatter cone.
	var p := f * Transform3D(Basis(Vector3.BACK, 0.1), Vector3(0.0, 0.9, -0.3))
	Toff._bar(o, p.origin, p * Vector3(0, 1.55, 0), 0.055, Toff.INK)
	_turned(o, p, [[0.92, 1.18], [0.66, 1.33], [0.5, 1.4], [0.0, 1.58]], 12 if fine else 8, [Toff.PAPER.darkened(0.12), Toff.RED.darkened(0.12), Toff.PAPER.darkened(0.12)])
	_turned(o, p, [[0.0, 1.5], [0.92, 1.17]], 12 if fine else 8, [OAK])
	if not fine:
		return
	_turned(o, _at(p, 0, 0, 0), [[0.05, 1.56], [0.05, 1.66], [0.0, 1.7]], 6, [Toff.INK])
	for x in [-0.5, -0.22]:
		Toff._bar(o, f * Vector3(x - 0.02, 0.95, -0.27), f * Vector3(x - 0.02, 1.5, -0.2), 0.05, Toff.INK)
	Toff._bar(o, f * Vector3(-0.56, 1.48, -0.18), f * Vector3(-0.18, 1.48, -0.18), 0.07, Toff.INK)
	Toff._lathe(o, f * Vector3(-0.37, 1.2, -0.05), [[0.13, 0.0], [0.13, 0.05], [0.04, 0.08], [0.04, 0.26], [0.09, 0.3], [0.0, 0.36]], 8, [Toff.GRIT, Toff.GRIT, Toff.GRIT, Toff.BRASS.darkened(0.15)])
	Toff._bar(o, f * Vector3(-0.37, 1.53, -0.05), f * Vector3(-0.15, 1.56, 0.06), 0.035, Toff.INK)
	for i in 3:
		Toff._lathe(o, f * Vector3(0.02 + 0.2 * i, 0.95, 0.2), [[0.05, 0.0], [0.09, 0.1], [0.095, 0.11], [0.08, 0.19], [0.0, 0.27]], 8, [Toff.PAPER, Toff.INK, Toff.PAPER.lerp(STRIPES[i], 0.55), STRIPES[i]])
	_cloth(o, _at(f, 0, 0.84, 0.38), 1.1, 0.34, 4, [Toff.PAPER.darkened(0.08), STRIPES[1], Toff.PAPER.darkened(0.08), STRIPES[0]])


## A stone kappa that fills the rinsing basin, for the bathers' feet; the dish on its head is full, so it is polite. A ladle lies ready.
static func _bit_kappa(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	var fine: bool = Kit.dressed()
	var n := 10 if fine else 6
	var stone := Toff.GRIT_LIT.lerp(Toff.PINE, 0.35)
	var wet := SPA.lightened(0.15)
	Toff._lathe(o, f.origin, [[0.44, -0.3], [0.42, 0.2], [0.36, 0.26], [0.0, 0.26]], n, [Toff.SLATE, Toff.GRIT_LIT])
	Toff._lathe(o, f * Vector3(0, 0.24, 0), [[0.28, 0.0], [0.33, 0.16], [0.27, 0.42], [0.15, 0.56]], n, [stone.darkened(0.1), stone, stone])
	_turned(o, f * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.12), Vector3(0, 0.55, -0.17)), [[0.3, 0.0], [0.27, 0.1], [0.12, 0.2], [0.0, 0.22]], 8, [Toff.PINE.darkened(0.25), Toff.PINE.darkened(0.1)], 1.15)
	Toff._lathe(o, f * Vector3(0, 0.78, 0.03), [[0.13, 0.0], [0.24, 0.1], [0.25, 0.22], [0.2, 0.33]], n, [stone])
	Toff._lathe(o, f * Vector3(0, 1.07, 0.03), [[0.29, -0.05], [0.21, 0.06], [0.17, 0.09], [0.14, 0.06], [0.0, 0.06]], n, [Toff.PINE.darkened(0.3), Toff.GRIT_LIT, Toff.GRIT_LIT, wet])
	Toff._block(o, f * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.2), Vector3(0, 0.93, 0.22)), 0.24, 0.2, 0.11, STRAW.darkened(0.2), 0.6)
	var last := Vector3(0, 0.88, 0.4)
	for q in [Vector3(0, 0.84, 0.52), Vector3(0, 0.68, 0.6), Vector3(0, 0.36, 0.64)]:
		Toff._bar(o, f * last, f * q, 0.055, wet)
		last = q
	Toff._lathe(o, f * Vector3(0, 0, 0.68), [[0.26, -0.3], [0.36, 0.3], [0.36, 0.4], [0.28, 0.4], [0.27, 0.34], [0.0, 0.34]], n, [Toff.SLATE, Toff.SLATE, Toff.GRIT_LIT, Toff.SLATE.darkened(0.3), wet])
	_solid(chunk, f, 0, 0.25, 0.75, 1.25, -INF, 1.1)
	if not fine:
		return
	for s in [-1.0, 1.0]:
		_turned(o, f * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 0.12, 0.98, 0.24)), [[0.055, 0.0], [0.04, 0.05], [0.0, 0.055]], 6, [Toff.PAPER, Toff.INK])
		Toff._bar(o, f * Vector3(s * 0.24, 0.68, 0.04), f * Vector3(s * 0.33, 0.48, 0.2), 0.11, stone.darkened(0.05))
		Toff._bar(o, f * Vector3(s * 0.33, 0.5, 0.18), f * Vector3(s * 0.2, 0.44, 0.33), 0.1, stone.darkened(0.05))
		Toff._bar(o, f * Vector3(s * 0.17, 0.33, 0.15), f * Vector3(s * 0.24, 0.31, 0.4), 0.14, stone.darkened(0.12))
	Toff._bar(o, f * Vector3(0.46, 0.45, 0.5), f * Vector3(-0.12, 0.44, 0.82), 0.035, OAK_LIT)
	Toff._lathe(o, f * Vector3(-0.17, 0.4, 0.85), [[0.06, 0.0], [0.075, 0.11], [0.06, 0.11], [0.05, 0.04], [0.0, 0.04]], 8, [OAK_LIT, OAK, OAK, wet])


## The lifebelt post. Its belt is a big straw hat, painted to look the part.
static func _bit_hat(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	var fine: bool = Kit.dressed()
	Toff._block(o, _at(f, 0, -0.4, 0), 0.15, 2.15, 0.15, Toff.PAPER.darkened(0.15), 0.8)
	Toff._block(o, _at(f, 0, 1.72, 0), 0.24, 0.16, 0.24, Toff.RED.darkened(0.1), 0.2)
	_post_at(chunk, f.origin, 0.12)
	var g := f * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.08), Vector3(0, 1.2, 0.1))
	_turned(o, g, [[0.0, 0.0], [0.46, 0.0], [0.46, 0.03], [0.24, 0.13], [0.0, 0.3]], 14 if fine else 8, [STRAW.darkened(0.3), STRAW.darkened(0.3), STRAW, STRAW.darkened(0.1)])
	if not fine:
		return
	for k in 4:
		var a := Vector2.from_angle(PI * 0.5 * k + PI * 0.25)
		var b := a.orthogonal() * 0.09
		var ring := func(q: Vector2, y: float) -> Vector3:
			return g * Vector3(q.x, y, q.y)
		Toff._quad(o, ring.call(a * 0.45 - b, 0.05), ring.call(a * 0.45 + b, 0.05), ring.call(a * 0.25 + b * 0.6, 0.145), ring.call(a * 0.25 - b * 0.6, 0.145), g.basis.y, Toff.RED.darkened(0.12), g * Vector3(0, -1, 0))
	_hoop(o, _at(f, 0, 0.55, 0.11), 0.16, 0.05, 9, [Toff.PAPER.darkened(0.2), Toff.PAPER.darkened(0.3)])
	_hoop(o, _at(f, 0.03, 0.51, 0.15), 0.13, 0.05, 9, [Toff.PAPER.darkened(0.25)])


## The rules, in pictures: no smoke bombs, no throwing stars.
static func _bit_rules(chunk: Dictionary, o: Array, f: Transform3D) -> void:
	for s in [-1.0, 1.0]:
		Toff._block(o, _at(f, s * 0.66, -0.4, 0), 0.11, 2.2, 0.11, Toff.INK, 0.9)
	Toff._block(o, _at(f, 0, 0.8, 0), 1.24, 0.72, 0.06, Toff.PAPER.darkened(0.1))
	for y in [0.74, 1.5]:
		Toff._block(o, _at(f, 0, y, 0), 1.34, 0.07, 0.1, OAK)
	for s in [-1.0, 1.0]:  # a small roof, its ends lifted
		Toff._bar(o, f * Vector3(0, 1.84, 0), f * Vector3(s * 0.55, 1.86, 0), 0.22, TILE)
		Toff._bar(o, f * Vector3(s * 0.52, 1.86, 0), f * Vector3(s * 0.9, 1.98, 0), 0.17, TILE_LIT)
	_solid(chunk, f, 0, 0, 1.4, 0.14, -INF, 1.8)
	if not Kit.dressed():
		return
	for i in 2:
		var g := _at(f, -0.31 + 0.62 * i, 1.15, 0.05)
		if i == 0:
			_turned(o, g * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.03, 0)), [[0.14, 0.0], [0.12, 0.03], [0.0, 0.05]], 10, [Toff.INK])
			Toff._bar(o, g * Vector3(0.07, 0.07, 0.02), g * Vector3(0.12, 0.16, 0.02), 0.035, Toff.INK)
			Toff._bar(o, g * Vector3(0.12, 0.15, 0.02), g * Vector3(0.17, 0.17, 0.02), 0.045, Toff.BRASS)
		else:
			for k in 4:
				Toff._block(o, g * Transform3D(Basis(Vector3.BACK, PI * 0.5 * k + 0.3), Vector3(0, 0, 0.01)), 0.13, 0.19, 0.03, Toff.INK, 0.05)
		_hoop(o, _at(g, 0, 0, 0.05), 0.24, 0.045, 14, [Toff.RED.darkened(0.1)])
		Toff._bar(o, g * Vector3(-0.17, 0.17, 0.07), g * Vector3(0.17, -0.17, 0.07), 0.045, Toff.RED.darkened(0.1))


## On the first screen's laths: a pair of water spiders (the ninja's wooden shoes for walking on water, for hire) and a string of cork floats.
static func _bit_spiders(o: Array, f: Transform3D) -> void:
	for i in 2:
		var g := _at(f, -0.6 + 0.72 * i, 1.42 - 0.06 * i, 0.12)
		_hoop(o, g, 0.27, 0.1, 10, [OAK_LIT.lightened(0.1), OAK_LIT.lightened(0.1), OAK])
		Toff._block(o, _at(g, 0, -0.17, 0), 0.15, 0.34, 0.05, STRAW.darkened(0.2))
		for s in [-1.0, 1.0]:
			Toff._bar(o, g * Vector3(s * 0.05, 0, 0), g * Vector3(s * 0.25, 0.0, 0), 0.035, Toff.INK)
		Toff._bar(o, g * Vector3(-0.08, 0.05, 0.04), g * Vector3(0.08, 0.05, 0.04), 0.05, Toff.RED.darkened(0.15))
		Toff._bar(o, g * Vector3(0, 0.27, 0), g * Vector3(0, 0.42, -0.06), 0.03, Toff.INK)
	var last := Vector3(-0.95, 0.95, 0.1)
	for k in 7:
		var p := Vector3(-0.68 + 0.27 * k, 0.95 - 0.35 * sin(PI * (k + 1) / 8.0), 0.13)
		Toff._bar(o, f * last, f * p, 0.03, Toff.INK)
		if k < 6:
			Toff._lathe(o, f * (p - Vector3.UP * 0.08), [[0.0, 0.0], [0.07, 0.04], [0.07, 0.12], [0.0, 0.16]], 7, [STRIPES[1] if k % 3 == 1 else STRAW.darkened(0.15)])
		last = p


## Wooden geta left at three hut doors: a pair, one far too big, and one that has lost the other.
static func _bit_geta(o: Array) -> void:
	for q in [[0, -0.12, 1.0, 0.1], [0, 0.12, 1.0, -0.05], [2, -0.17, 1.6, 0.05], [2, 0.17, 1.6, -0.12], [3, 0.05, 1.05, 0.7]]:
		var h: Array = HUTS[int(q[0])]
		var k: float = q[2]
		var g := _bank(h[0], h[1], h[2]) * Transform3D(Basis(Vector3.UP, float(q[3])), Vector3(q[1], 0.02, 1.14 + 0.16 * k))
		Toff._block(o, _at(g, 0, 0.07 * k, 0), 0.14 * k, 0.035 * k, 0.3 * k, OAK_LIT.lightened(0.1))
		for s in [-1.0, 1.0]:
			Toff._block(o, _at(g, 0, -0.03, s * 0.07 * k), 0.13 * k, 0.07 * k + 0.03, 0.035 * k, OAK)
			Toff._bar(o, g * Vector3(0, 0.11 * k, 0.08 * k), g * Vector3(s * 0.06 * k, 0.12 * k, -0.05 * k), 0.025 * k, Toff.RED.darkened(0.15))

extends RefCounted

## Howarth Edge (docs/HOWARTH.md): Howarth's one steep street with the parsonage at its head, the stone lanterns across
## the moor and the ruined farm of Top Withens. The land itself (bounds, the fall to the valley, region, road, places, where
## the lanterns stand) is land.gd's. In the east's pack (tools/build.py EAST_FILES): loaded by overworld_terrain.gd
## (STEP_EDGE) when a chunk of that land is first built, never preloaded. What happens there as the hero walks (lanterns
## lit, the mist, Cath walked home) is edge_walk.gd's, a node this script puts in the land once.
## Put together from overworld_toff.gd's shapes: one mesh a chunk with its colours in the vertices.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")

const SOOT := Color("#3E3A44")
const SETT := Color("#4F4A58")
const HEATHER := Color("#6A4E7A")
const AMBER := Color("#FFB347")

## ---- The street's houses, [x, z, 1 if the front looks east and -1 if west]: dark gritstone weavers' cottages stepping
## down the hill, each standing on its own ground.
const HOUSES := [[290.5, 272.0, 1], [290.5, 279.0, 1], [290.5, 286.0, 1], [290.5, 293.0, 1],
	[309.5, 279.0, -1], [309.5, 286.0, -1], [309.5, 293.0, -1], [309.5, 300.0, -1], [309.5, 307.0, -1], [309.5, 314.0, -1]]
const PARSONAGE := Vector2(291.0, 256.0)
const BULL := Vector2(289.0, 318.0)
const CHAPEL := Vector2(313.0, 268.0)
## Lantern posts down the street, lit: the village is out of the mist.
const POSTS := [[296.2, 266.0], [303.8, 276.0], [296.2, 287.0], [303.8, 298.0], [296.2, 309.0], [303.8, 315.0]]
## Top Withens' broken walls, [x, z from Land.WITHENS, width, depth, height].
const RUIN := [[0.0, -5.0, 12.0, 0.8, 2.6], [-6.0, -1.5, 0.8, 7.8, 1.9], [6.0, -3.0, 0.8, 4.8, 3.2], [-2.5, 2.6, 6.0, 0.8, 1.1], [4.6, 2.6, 2.0, 0.8, 0.7]]
const TREES := [[-9.5, -6.5, 1.5, 20], [9.0, 4.5, 1.2, 140]]
## Boulders and gritstone outcrops on the moor, [x, z, size, turn]: something to steer by in the mist.
const ROCKS := [[324.0, 226.0, 1.6, 30], [352.0, 248.0, 1.2, 100], [367.0, 222.0, 2.0, 60], [395.0, 252.0, 1.4, 200], [408.0, 214.0, 1.8, 310],
	[431.0, 226.0, 1.3, 20], [444.0, 262.0, 1.7, 170], [382.0, 268.0, 1.5, 250], [420.0, 262.0, 1.2, 80], [470.0, 232.0, 1.9, 130]]


## Whether scatter may stand at `p`: not in the village, at a lantern, or in the farm's yard.
static func open(p: Vector2) -> bool:
	if p.y < Land.Z_MAX - 10.0:
		return true
	if p.x > 282.0 and p.x < 320.0 and p.y > 246.0 and p.y < 326.0:
		return false
	if p.distance_to(Land.WITHENS) < Land.WITHENS_R + 3.0 or p.distance_to(Land.LAMP_HOME) < 3.0:
		return false
	for l: Vector2 in Land.LAMPS:
		if p.distance_to(l) < 2.5:
			return false
	return not Rect2(477, 257, 36, 27).has_point(p)  # the sheep trial's field (flock.gd FIELD)


static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	if rect.position.y + rect.size.y < Land.Z_MAX - 10.0:
		return
	if ow.get_node_or_null("EdgeWalk") == null:
		var walk: Node3D = (load("res://scripts/edge_walk.gd") as GDScript).new()
		walk.name = "EdgeWalk"
		walk.ow = ow
		ow.add_child(walk)
	var o := Toff._new()
	for h: Array in HOUSES:
		if rect.has_point(Vector2(h[0], h[1])):
			Toff._house(ow, chunk, Vector3(h[0], 0, h[1]), PI * 0.5 * float(h[2]), 6.6, 5.0, 6.0, 2.2, 0.0, int(h[1]) % 2 == 0, true, 0)
	if rect.has_point(PARSONAGE):
		Toff._house(ow, chunk, Vector3(PARSONAGE.x, 0, PARSONAGE.y), 0.0, 10.0, 6.4, 7.0, 2.6, -2.0, true, true, 0)
		_window(o)
	if rect.has_point(BULL):
		Toff._house(ow, chunk, Vector3(BULL.x, 0, BULL.y), PI * 0.5, 9.0, 5.6, 8.0, 2.4, 1.5, true, true, 0)
		_sign(o)
	if rect.has_point(CHAPEL):
		_chapel(chunk, o)
	for p: Array in POSTS:
		if rect.has_point(Vector2(p[0], p[1])):
			_post(chunk, o, p[0], p[1])
	if rect.has_point(Land.LAMP_HOME):
		_lamp(chunk, o, Land.LAMP_HOME, true)
	for l: Vector2 in Land.LAMPS:
		if rect.has_point(l):
			_lamp(chunk, o, l, false)
	if rect.has_point(Land.WITHENS):
		_withens(chunk, o)
	for i in ROCKS.size():
		var s: Array = ROCKS[i]
		if rect.has_point(Vector2(s[0], s[1])):
			var g := Land.height(s[0], s[1])
			var size := Vector3(2.2, 1.5, 1.8) * float(s[2])
			Toff._rock(o, Vector3(s[0], g - 0.15, s[1]), size, deg_to_rad(s[3]), Toff.GRIT, 700 + i)
			chunk.solids.append(Solids.boulder(s[0], s[1], size.z * 0.5, g, size.y))
	Toff._commit(chunk, o, Kit.baked_mat(), true)
	if Run.Quality.land() and ResourceLoader.exists("res://land/wayside.gd"):
		load("res://land/wayside.gd").chunk(ow, chunk, rect, "edge")  # the wayside oddities (desktop tier)


# ---------------------------------------------------------------- shapes

## A stone lantern: a foot, a post, the fire box and a wide cap. The fire itself is edge_walk.gd's, which knows which burn.
static func _lamp(chunk: Dictionary, o: Array, at: Vector2, home: bool) -> void:
	var q := Toff._at(at.x, at.y)
	chunk.obstacles.append(Vector3(at.x, at.y, 0.5))
	if Run.Quality.land() and ResourceLoader.exists("res://land/way_parts.gd"):
		var cut: GDScript = load("res://land/way_parts.gd")  # the desktop's model
		cut.hang("lamp", chunk.root, q)
		if home:
			cut.hang("lamp_cloth", chunk.root, q)
			var fire: MeshInstance3D = cut.hang("lamp_fire", chunk.root, q + Vector3.UP * 1.67)
			fire.material_override = Kit.mat("edge_flame", Color("#FFB347"), 0.9, 2.5)
			fire.material_overlay = null
		return
	Toff._box(o, q - Vector3.UP * 0.2, Vector3(0.9, 0.45, 0.9), Toff.GRIT)
	Toff._box(o, q + Vector3.UP * 0.25, Vector3(0.36, 1.05, 0.36), Toff.GRIT_LIT)
	Toff._box(o, q + Vector3.UP * 1.3, Vector3(0.74, 0.12, 0.74), Toff.GRIT)
	for c: Array in [[-0.3, -0.3], [0.3, -0.3], [-0.3, 0.3], [0.3, 0.3]]:
		Toff._box(o, q + Vector3(c[0], 1.42, c[1]), Vector3(0.1, 0.5, 0.1), Toff.GRIT)
	Toff._box(o, q + Vector3.UP * 1.92, Vector3(1.1, 0.16, 1.1), Toff.GRIT, 0.0, SOOT)
	Toff._box(o, q + Vector3.UP * 2.08, Vector3(0.5, 0.2, 0.5), Toff.GRIT)
	if home:
		Toff._box(o, q + Vector3.UP * 1.47, Vector3(0.44, 0.4, 0.44), AMBER)
		Toff._box(o, q + Vector3(0.0, 2.3, 0.0), Vector3(0.12, 0.3, 0.12), Toff.RED)


## A lit lantern post of the street.
static func _post(chunk: Dictionary, o: Array, x: float, z: float) -> void:
	var q := Toff._at(x, z)
	var side := -1.0 if x < Land.STREET_X else 1.0
	Toff._box(o, q - Vector3.UP * 0.1, Vector3(0.16, 2.6, 0.16), Toff.INK.lightened(0.15))
	Toff._box(o, q + Vector3(-0.3 * side, 2.3, 0), Vector3(0.7, 0.08, 0.08), Toff.INK.lightened(0.15))
	Toff._box(o, q + Vector3(-0.55 * side, 1.8, 0), Vector3(0.32, 0.44, 0.32), AMBER, 0.0, Toff.INK)
	chunk.obstacles.append(Vector3(x, z, 0.25))


## The parsonage's east window, where Cath knocks: a paper screen in a dark frame, a red cord, a sill.
static func _window(o: Array) -> void:
	var g := Land.height(296.1, 254.5)
	Toff._box(o, Vector3(296.12, g + 1.0, 254.5), Vector3(0.12, 1.7, 1.7), Toff.INK)
	Toff._box(o, Vector3(296.2, g + 1.1, 254.5), Vector3(0.06, 1.5, 1.5), Toff.PAPER)
	Toff._box(o, Vector3(296.25, g + 1.1, 254.5), Vector3(0.05, 1.5, 0.07), Toff.INK)
	Toff._box(o, Vector3(296.25, g + 1.8, 254.5), Vector3(0.05, 0.07, 1.5), Toff.INK)
	Toff._box(o, Vector3(296.3, g + 0.9, 254.5), Vector3(0.3, 0.1, 1.9), Toff.GRIT_LIT)
	Toff._box(o, Vector3(296.26, g + 2.65, 254.5), Vector3(0.05, 0.08, 1.9), Toff.RED)


## The Black Bull's sign over the street: a board on a bracket with a red bull's horns.
static func _sign(o: Array) -> void:
	var g := Land.height(293.6, 318.0)
	Toff._box(o, Vector3(294.0, g + 3.3, 318.0), Vector3(1.4, 0.08, 0.08), Toff.INK)
	Toff._box(o, Vector3(294.5, g + 2.5, 318.0), Vector3(0.08, 0.8, 1.0), Toff.INK.lightened(0.1))
	Toff._box(o, Vector3(294.56, g + 2.95, 318.0), Vector3(0.06, 0.14, 0.7), Toff.RED)
	Toff._box(o, Vector3(294.56, g + 3.08, 317.68), Vector3(0.06, 0.2, 0.1), Toff.RED)
	Toff._box(o, Vector3(294.56, g + 3.08, 318.32), Vector3(0.06, 0.2, 0.1), Toff.RED)


## The chapel: a plain stone hall with a square tower and a tiled cap, a bell slot in red.
static func _chapel(chunk: Dictionary, o: Array) -> void:
	var g := Land.height(CHAPEL.x, CHAPEL.y) - 0.4
	Toff._box(o, Vector3(CHAPEL.x, g, CHAPEL.y + 1.0), Vector3(6.4, 5.0, 6.0), Toff.GRIT, 0.0, SOOT)
	Toff._box(o, Vector3(CHAPEL.x, g + 5.0, CHAPEL.y + 1.0), Vector3(7.0, 0.3, 6.6), Toff.TILE.darkened(0.25))
	Toff._box(o, Vector3(CHAPEL.x, g + 5.3, CHAPEL.y + 1.0), Vector3(4.6, 0.6, 6.2), Toff.TILE.darkened(0.25))
	Toff._box(o, Vector3(CHAPEL.x, g, CHAPEL.y - 3.0), Vector3(3.6, 9.4, 3.2), Toff.GRIT_LIT.darkened(0.15), 0.0, SOOT)
	Toff._box(o, Vector3(CHAPEL.x, g + 9.4, CHAPEL.y - 3.0), Vector3(4.6, 0.3, 4.2), Toff.TILE.darkened(0.25))
	Toff._box(o, Vector3(CHAPEL.x, g + 9.7, CHAPEL.y - 3.0), Vector3(2.6, 0.9, 2.4), Toff.TILE.darkened(0.25))
	Toff._box(o, Vector3(CHAPEL.x - 1.82, g + 7.0, CHAPEL.y - 3.0), Vector3(0.06, 1.3, 0.9), Toff.INK)
	Toff._box(o, Vector3(CHAPEL.x - 1.86, g + 7.3, CHAPEL.y - 3.0), Vector3(0.06, 0.4, 0.4), Toff.BRASS)
	Toff._box(o, Vector3(CHAPEL.x - 3.22, g + 0.4, CHAPEL.y + 1.0), Vector3(0.08, 2.4, 1.3), Toff.INK)
	Toff._box(o, Vector3(CHAPEL.x - 3.26, g + 2.9, CHAPEL.y + 1.0), Vector3(0.06, 0.1, 1.7), Toff.RED)
	chunk.solids.append(Solids.box(CHAPEL.x, CHAPEL.y + 1.0, 0.0, 6.4, 6.0, -INF, g + 5.9))
	chunk.solids.append(Solids.box(CHAPEL.x, CHAPEL.y - 3.0, 0.0, 3.6, 3.2, -INF, g + 10.6))


## Top Withens: the farm's broken walls, a fallen lintel, two bent trees, and the hearth stone where Cath waits.
static func _withens(chunk: Dictionary, o: Array) -> void:
	var c: Vector2 = Land.WITHENS
	var g := Land.WITHENS_Y
	for i in RUIN.size():
		var w: Array = RUIN[i]
		var x := c.x + float(w[0])
		var z := c.y + float(w[1])
		# A wall that has been falling for two hundred years: laid in short lengths, each broken off at its own height,
		# the stone darker toward the top where the weather has had it longest. What stops a body is the whole wall.
		var along_x: bool = float(w[2]) > float(w[3])
		var run: float = w[2] if along_x else w[3]
		var n := maxi(int(run / 1.1), 1)
		for k in n:
			var f := (k + 0.5) / n
			var rag := 0.5 + 0.5 * sin(float(i) * 2.3 + float(k) * 1.9) * cos(float(k) * 0.7 + float(i))
			var hh := float(w[4]) * (0.62 + 0.38 * rag)
			if i == 0:
				# The north wall keeps its gable: it climbs to a point over the middle, with the window's gap in it.
				hh = float(w[4]) * 0.8 + 3.0 * maxf(0.0, 1.0 - absf(f - 0.5) * 3.2)
				if absf(f - 0.5) < 0.06:
					hh = 1.1
			var off := (f - 0.5) * run
			var at := Vector3(x + (off if along_x else 0.0), g - 0.3, z + (0.0 if along_x else off))
			var size := Vector3(run / n + 0.04 if along_x else float(w[2]), hh + 0.3, float(w[3]) if along_x else run / n + 0.04)
			Toff._box(o, at, size, Toff.GRIT.darkened(0.06 * (k % 3)), 0.0, SOOT)
		if i == 0:
			# The lintel still spans the window, high in the gable.
			Toff._box(o, Vector3(x, g + float(w[4]) * 0.8 + 1.55, z), Vector3(3.6, 0.45, float(w[3]) + 0.1), Toff.GRIT_LIT, 0.0, SOOT)  # its ends bedded in the jambs
		chunk.solids.append(Solids.box(x, z, 0.0, w[2], w[3], -INF, g + float(w[4])))
	# What came down lies where it fell, inside the walls and out.
	for r: Array in [[-3.2, -2.2, 0.9, 30], [1.2, -3.4, 0.7, 110], [-4.4, 0.8, 0.6, 200], [7.6, -0.4, 0.8, 70], [-7.4, -4.6, 0.7, 250], [2.6, 0.6, 0.5, 320]]:
		var rp := c + Vector2(r[0], r[1])
		Toff._rock(o, Vector3(rp.x, Land.height(rp.x, rp.y) - 0.1, rp.y), Vector3(r[2] * 1.5, r[2] * 0.7, r[2]), deg_to_rad(r[3]), Toff.GRIT.darkened(0.1), int(r[3]))
	Toff._box(o, Vector3(c.x + 1.6, g - 0.05, c.y + 4.2), Vector3(2.6, 0.35, 0.7), Toff.GRIT_LIT, 0.4)
	Toff._box(o, Vector3(c.x + 3.0, g - 0.05, c.y - 3.6), Vector3(1.6, 0.25, 1.1), SOOT)
	for t: Array in TREES:
		var at := c + Vector2(t[0], t[1])
		Toff._pine(o, Vector3(at.x, Land.height(at.x, at.y) - 0.1, at.y), t[2], deg_to_rad(t[3]))
		chunk.obstacles.append(Vector3(at.x, at.y, 0.45 * float(t[2])))

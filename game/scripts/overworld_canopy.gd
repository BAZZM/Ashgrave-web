extends RefCounted

## The treetop lookout in Gibbet Wood (23 Dec 2026, the second region for height, after overworld_delf.gd): five giant
## pines with decks round them at 5.6 and 10.8 units, two rope bridges and a crow's nest at 15.4 with a cache in it, over a
## bandits' fire. The ground, the bridges and the decks can all be walked under. Climbs are for the running jump, the last for
## the double one; a sprint jump from the ground reaches the high decks. Red rope only where a climb begins, as in the Delf.
## Built by overworld_terrain.gd (STEP_CANOPY) when a chunk near it is. Heights are over GROUND, which land.gd levels.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")

const BARK := Color("#3B3350")
const PLANK := Color("#6F5A4C")
const TIMBER := Color("#2C3557")
const NEEDLES := Color("#2F5A52")
const ROPE := Color("#D23A2A")
const LANTERN := Color("#F0B24A")

## [x, z from CENTRE, width, depth, top, underside (0: down to the ground)].
const LEDGES := [
	[-17.0, 19.5, 7.0, 5.0, 2.8, 0.0],  # the log stack the climb begins on
	[-16.0, 10.0, 9.0, 9.0, 5.6, 5.1],
	[8.0, 12.0, 10.0, 10.0, 5.6, 5.1],
	[18.5, 3.5, 6.0, 6.0, 8.2, 7.7],
	[14.0, -9.0, 9.0, 9.0, 10.8, 10.3],
	[-12.0, -14.0, 10.0, 10.0, 10.8, 10.3],
	[-26.0, -11.0, 7.0, 7.0, 15.4, 14.9],
	[-4.25, 11.0, 14.6, 1.8, 5.6, 5.2],
	[1.25, -12.0, 16.6, 1.8, 10.8, 10.4],
]
const STACK := 0
const BRIDGES := [7, 8]
## The giant pines: [x, z, trunk's radius at the foot, height, turn in degrees].
const TREES := [[-16.0, 10.0, 1.5, 24.0, 20.0], [8.0, 12.0, 1.7, 26.0, 130.0], [20.4, 5.4, 1.0, 19.0, 60.0], [14.0, -9.0, 1.6, 27.0, 250.0], [-12.0, -14.0, 1.7, 28.0, 310.0], [-27.4, -12.6, 1.2, 30.0, 95.0]]
## Red rope hangs where each climb begins: [x, z, foot, top].
const ROPES := [[-17.0, 22.2, 0.0, 2.8], [-18.5, 14.7, 2.8, 5.6], [15.3, 5.0, 5.6, 8.2], [16.5, -4.3, 8.2, 10.8], [-22.2, -9.0, 10.8, 15.4]]
## Paper lanterns at the decks' corners: [x, z, the deck's height].
const LANTERNS := [[-20.2, 14.2, 5.6], [12.7, 16.7, 5.6], [18.2, -13.2, 10.8], [-7.3, -18.7, 10.8], [-23.0, -14.0, 15.4]]
const CACHE := Vector3(-27.6, 15.4, -9.2)
const CACHE_ID := "canopy_cache"
const FIRE := Vector2(-2.0, 1.0)
## Bandits round their fire under the bridges, for a drop from above.
const FOES := [["bandit", -3.5, 5.5], ["bandit", 3.0, -5.0]]


## A chunk's share: whatever has its middle in `rect`.
static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var c: Vector2 = Land.CANOPY
	var g := Land.CANOPY_Y
	var t: Node = ow.terrain
	var plank := Kit.mat("canopy_plank", PLANK, 0.95, 0.0, true)
	var timber := Kit.mat("delf_timber", TIMBER, 0.9, 0.0, true)
	var rope := Kit.mat("delf_rope", ROPE, 0.9, 0.0, true)
	var block := Kit.mesh("block")
	for i in LEDGES.size():
		var l: Array = LEDGES[i]
		var at := c + Vector2(l[0], l[1])
		if not rect.has_point(at):
			continue
		chunk.solids.append(Solids.box(at.x, at.y, 0.0, l[2], l[3], g + l[5] if l[5] > 0.0 else -INF, g + l[4]))
		if i == STACK:
			_stack(t, at, l, g, plank, timber, block)
		elif i in BRIDGES:
			_bridge(t, at, l, g, plank, timber, block)
		else:
			_deck(t, at, l, g, plank, timber, block, i)
	for tr: Array in TREES:
		var at := c + Vector2(tr[0], tr[1])
		if rect.has_point(at):
			chunk.solids.append(Solids.box(at.x, at.y, deg_to_rad(tr[4]), float(tr[2]) * 1.6, float(tr[2]) * 1.6, -INF, g + float(tr[3])))
			_tree(t, Vector3(at.x, g, at.y), tr)
	for r: Array in ROPES:
		var at := c + Vector2(r[0], r[1])
		if rect.has_point(at):
			var h: float = r[3] - r[2]
			t._inst(block, rope, Transform3D(Basis.from_scale(Vector3(0.14, h, 0.14)), Vector3(at.x, g + r[2] + h * 0.5, at.y)))
			t._inst(block, rope, Transform3D(Basis.from_scale(Vector3(0.5, 0.3, 0.5)), Vector3(at.x, g + r[2] + 0.4, at.y)))
	var glow := Kit.mat("canopy_lantern", LANTERN, 0.8, 1.2)
	for q: Array in LANTERNS:
		var at := c + Vector2(q[0], q[1])
		if rect.has_point(at):
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.16, 2.3, 0.16)), Vector3(at.x, g + q[2] + 1.15, at.y)))
			t._inst(block, glow, Transform3D(Basis.from_scale(Vector3(0.42, 0.6, 0.42)), Vector3(at.x, g + q[2] + 2.35, at.y)))
	var fire := c + FIRE
	if rect.has_point(fire):
		for k in 3:
			t._inst(block, timber, Transform3D(Basis(Vector3.UP, k * 1.05) * Basis.from_scale(Vector3(1.5, 0.22, 0.22)), Vector3(fire.x, g + 0.12, fire.y)))
		t._inst(Kit.mesh("rock"), glow, Transform3D(Basis.from_scale(Vector3(0.4, 0.7, 0.4)), Vector3(fire.x, g + 0.3, fire.y)))
		chunk.obstacles.append(Vector3(fire.x, fire.y, 0.8))
	var cache := c + Vector2(CACHE.x, CACHE.z)
	if rect.has_point(cache) and not Run.data.ow_opened.has(CACHE_ID):
		t.add_chest(chunk, CACHE_ID, Vector3(cache.x, g + CACHE.y, cache.y), PI * 0.25, 150, {"iron_ore": 3, "pine_log": 2})
	for i in FOES.size():
		var at: Vector2 = c + Vector2(FOES[i][1], FOES[i][2])
		var id := "canopy_foe%d" % i
		if rect.has_point(at) and Run.respawn_due(id):
			var wild: String = FOES[i][0]
			var f: Dictionary = Land.FOES[wild]
			var pos := Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
			chunk.ents.append({"id": id, "type": "foe", "kind": "wild", "wild": wild, "biome": "forest", "pos": pos, "home": pos,
				"label": "%s  Lv %d" % [f.name, f.level], "height": 2.2 * float(f.scale), "node": null})


## Planks across two beams, their ends uneven, with struts down to the trunk.
static func _deck(t: Node, at: Vector2, l: Array, g: float, plank: Material, timber: Material, block: Mesh, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5200 + seed_
	var w: float = l[2]
	var d: float = l[3]
	var top: float = g + l[4]
	var n := int(d / 0.9)
	for i in n:
		var z := at.y - d * 0.5 + (i + 0.5) * d / n
		t._inst(block, plank, Transform3D(Basis.from_scale(Vector3(w + rng.randf_range(-0.1, 0.5), 0.16, d / n * 0.9)), Vector3(at.x + rng.randf_range(-0.1, 0.1), top - 0.08, z)))
	for s in [-1.0, 1.0]:
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.36, 0.34, d + 0.4)), Vector3(at.x + s * w * 0.36, top - 0.33, at.y)))
		for r in [-1.0, 1.0]:
			var a := Vector3(at.x + s * w * 0.38, top - 0.5, at.y + r * d * 0.38)
			var b := Vector3(at.x + s * 0.7, top - 3.4, at.y + r * 0.7)
			t._inst(block, timber, _beam(a, b, 0.24))


## A rope bridge along x: planks that sag a hand's width between posts, a rope at each side. The hero walks level.
static func _bridge(t: Node, at: Vector2, l: Array, g: float, plank: Material, timber: Material, block: Mesh) -> void:
	var w: float = l[2]
	var top: float = g + l[4]
	var n := int(w / 0.85)
	for i in n:
		var u := (i + 0.5) / n
		var sag := 0.16 * sin(u * PI)
		t._inst(block, plank, Transform3D(Basis(Vector3.UP, 0.07 * sin(i * 2.3)) * Basis.from_scale(Vector3(0.68, 0.12, l[3])), Vector3(at.x + (u - 0.5) * w, top - 0.06 - sag, at.y)))
	for side in [-1.0, 1.0]:
		var z: float = at.y + side * float(l[3]) * 0.5
		var last := Vector3(at.x - w * 0.5, top + 1.1, z)
		for k in range(1, 5):
			var u := k / 4.0
			var p := Vector3(at.x + (u - 0.5) * w, top + 1.1 - 0.45 * sin(u * PI), z)
			t._inst(block, timber, _beam(last, p, 0.09))
			if k < 4:
				t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.06, p.y - top + 0.1, 0.06)), Vector3(p.x, (p.y + top) * 0.5 - 0.05, z)))
			last = p
		for e in [-0.5, 0.5]:
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.22, 1.5, 0.22)), Vector3(at.x + e * w, top + 0.55, z)))


## Felled logs stacked between stakes, three high.
static func _stack(t: Node, at: Vector2, l: Array, g: float, plank: Material, timber: Material, block: Mesh) -> void:
	var log_ := _drum(0.5, 0.5)
	var rows := 3
	var h: float = float(l[4]) / rows
	var n := int(l[3] / h)
	var r: float = float(l[3]) / n
	for y in rows:
		for i in n:
			var z: float = at.y - float(l[3]) * 0.5 + (i + 0.5) * r
			var long: float = float(l[2]) + 0.5 * sin(i * 2.1 + y * 1.3)
			t._inst(log_, plank, Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(h * 1.04, long, r * 1.04)), Vector3(at.x, g + (y + 0.5) * h, z)))
	for sx in [-0.38, 0.38]:
		for sz in [-0.5, 0.5]:
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.24, float(l[4]) + 0.5, 0.24)), Vector3(at.x + sx * l[2], g + float(l[4]) * 0.5 - 0.1, at.y + sz * (float(l[3]) + 0.3))))


## A giant pine: a flared foot, a trunk in three lengths that leans a little, bare up to the crown, and flat pads of needles.
static func _tree(t: Node, at: Vector3, tr: Array) -> void:
	var bark := Kit.mat("canopy_bark", BARK, 0.95, 0.0, true)
	var leaf := Kit.mat("canopy_needles", NEEDLES, 0.95, 0.0, true)
	var drum := _drum(0.42, 0.5)
	var r: float = tr[2]
	var h: float = tr[3]
	var turn := Basis(Vector3.UP, deg_to_rad(tr[4]))
	t._inst(drum, bark, Transform3D(turn * Basis.from_scale(Vector3(r * 2.7, 2.0, r * 2.7)), at + Vector3(0, 0.7, 0)))
	t._inst(drum, bark, Transform3D(turn * Basis.from_scale(Vector3(r * 2.0, h * 0.62, r * 2.0)), at + Vector3(0, h * 0.31, 0)))
	t._inst(drum, bark, Transform3D(turn * Basis(Vector3.BACK, 0.1) * Basis.from_scale(Vector3(r * 1.5, h * 0.42, r * 1.5)), at + Vector3(0, h * 0.8, 0)))
	var pad := Kit.mesh("rock")
	for q: Array in [[0.0, 1.02, 0.0, 4.2], [-3.4, 0.9, 1.2, 3.2], [3.2, 0.86, -1.4, 3.4], [0.6, 0.8, 3.6, 2.7], [-1.2, 0.83, -3.4, 2.8]]:
		t._inst(pad, leaf, Transform3D(turn * Basis.from_scale(Vector3(q[3], 1.1, float(q[3]) * 0.85)), at + turn * Vector3(q[0], h * float(q[1]), q[2])))


static func _beam(a: Vector3, b: Vector3, thick: float) -> Transform3D:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.UP).normalized()
	return Transform3D(Basis(x * thick, y * (a.distance_to(b) + thick * 0.5), x.cross(y) * thick), (a + b) * 0.5)


## A nine-sided drum one unit high and, at the foot, one across.
static var _drums := {}
static func _drum(top: float, foot: float) -> CylinderMesh:
	if not _drums.has(top):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = foot
		m.height = 1.0
		m.radial_segments = 9
		m.rings = 0
		_drums[top] = m
	return _drums[top]

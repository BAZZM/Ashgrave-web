extends RefCounted

## The Delf's ledges (docs/DECISIONS.md, 22 Dec 2026, "Rooftops and cliffs"): the test region for height. Stepped slate
## terraces at 3, 6 and 11 units for the running, double and sprint jump, a rope walkway between the two high ones, and a
## lookout at 16 with a cache on it. Looks follow the Medieval Ninja Magic guide: slate, twisted pines, planks and rope, a
## waterfall, and red rope only where a climb begins. Built by overworld_terrain.gd (STEP_DELF) when a chunk near it is.
## Heights are over GROUND, which land.gd levels round CENTRE.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")

const SLATE := Color("#69768F")
const PINE := Color("#43654C")
const TIMBER := Color("#2C3557")
const ROPE := Color("#D23A2A")
const WATER := Color("#CFE0EC")

## [x, z from CENTRE, width, depth, top, underside (0: down to the ground)].
const LEDGES := [
	[-10.0, 8.0, 16.0, 12.0, 2.9, 0.0],
	[-2.0, -8.0, 14.0, 12.0, 6.0, 0.0],
	[12.0, 7.0, 14.0, 14.0, 11.0, 0.0],
	[13.0, -20.0, 10.0, 10.0, 11.0, 0.0],
	[26.0, -4.0, 12.0, 44.0, 16.0, 0.0],
	[13.0, -7.5, 1.8, 15.2, 11.0, 10.6],
	# Broken steps round the feet of the high ones.
	[-20.0, 5.5, 5.0, 6.0, 1.3, 0.0],
	[-6.0, -16.0, 7.0, 5.0, 3.4, 0.0],
	[21.0, 17.0, 6.0, 7.0, 5.0, 0.0],
	[30.0, 20.5, 8.0, 6.0, 8.0, 0.0],
	[22.0, -29.0, 8.0, 7.0, 7.0, 0.0],
]
const WALKWAY := 5
## Twisted pines, [x, z, base height, size, turn in degrees].
const PINES := [[-15.5, 12.0, 2.9, 1.0, 20.0], [-7.0, -12.0, 6.0, 1.2, 140.0], [16.0, 11.5, 11.0, 1.3, 250.0], [15.8, -23.0, 11.0, 0.9, 80.0],
	[25.0, 13.0, 16.0, 1.5, 200.0], [-20.0, -4.0, 0.0, 1.4, 300.0]]
## Red rope hangs down the face where each climb begins: [x, z, foot, top].
const ROPES := [[-18.2, 11.0, 0.0, 2.9], [-9.2, -5.0, 0.0, 6.0], [4.8, 4.0, 2.9, 11.0], [19.8, 5.0, 11.0, 16.0]]
## Ore worth the climb: [node, x, z, height].
const ORE := [["iron", 9.5, 10.5, 11.0], ["ember", 10.5, -22.5, 11.0]]
const CACHE := Vector3(27.0, 16.0, -18.0)
const CACHE_ID := "delf_cache"
## Stone Brutes under the first ledge, for a drop from above.
const FOES := [Vector2(-22.0, 14.0), Vector2(-14.0, -2.0)]


## A chunk's share: whatever has its middle in `rect`.
static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var c: Vector2 = Land.DELF
	var t: Object = Kit.hand(ow.terrain)  # on the desktop, modelled pieces for the boxes
	var slate := Kit.mat("delf_slate", SLATE, 0.95, 0.0, true)
	var lit := Kit.mat("delf_cap", SLATE.lightened(0.22), 0.95, 0.0, true)
	var timber := Kit.mat("delf_timber", TIMBER, 0.9, 0.0, true)
	var leaf := Kit.mat("delf_pine", PINE, 0.95, 0.0, true)
	var rope := Kit.mat("delf_rope", ROPE, 0.9, 0.0, true)
	var block := Kit.mesh("block")
	var g := Land.DELF_Y
	for i in LEDGES.size():
		var l: Array = LEDGES[i]
		var at := c + Vector2(l[0], l[1])
		if not rect.has_point(at):
			continue
		chunk.solids.append(Solids.box(at.x, at.y, 0.0, l[2], l[3], g + l[5] if l[5] > 0.0 else -INF, g + l[4]))
		if i == WALKWAY:
			_walkway(t, at, l, g, timber)
		else:
			_terrace(t, at, l, g, block, slate, lit, i)
	for p: Array in PINES:
		var at := c + Vector2(p[0], p[1])
		if rect.has_point(at):
			_pine(t, Vector3(at.x, g + p[2], at.y), p[3], deg_to_rad(p[4]), block, timber, leaf)
			if p[2] == 0.0:
				chunk.obstacles.append(Vector3(at.x, at.y, 0.5))
	for r: Array in ROPES:
		var at := c + Vector2(r[0], r[1])
		if rect.has_point(at):
			var h: float = r[3] - r[2]
			t._inst(block, rope, Transform3D(Basis.from_scale(Vector3(0.14, h, 0.14)), Vector3(at.x, g + r[2] + h * 0.5, at.y)))
			t._inst(block, rope, Transform3D(Basis.from_scale(Vector3(0.5, 0.3, 0.5)), Vector3(at.x, g + r[2] + 0.4, at.y)))
	var fall := c + Vector2(19.7, -11.0)
	if rect.has_point(fall):
		_fall(chunk, fall, g)
	for o: Array in ORE:
		var at := c + Vector2(o[1], o[2])
		if rect.has_point(at):
			t._add_node(chunk, "delf_" + String(o[0]), o[0], Vector3(at.x, g + o[3], at.y), 1.0)
	var cache := c + Vector2(CACHE.x, CACHE.z)
	if rect.has_point(cache) and not Run.data.ow_opened.has(CACHE_ID):
		t.add_chest(chunk, CACHE_ID, Vector3(cache.x, g + CACHE.y, cache.y), PI * 0.5, 300, {"ember_ore": 3}, 120)
	for i in FOES.size():
		var at: Vector2 = c + FOES[i]
		var id := "delf_foe%d" % i
		if rect.has_point(at) and Run.respawn_due(id):
			var f: Dictionary = Land.FOES.brute
			var pos := Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
			chunk.ents.append({"id": id, "type": "foe", "kind": "wild", "wild": "brute", "biome": "quarry", "pos": pos, "home": pos,
				"label": "%s  Lv %d" % [f.name, f.level], "height": 2.2 * float(f.scale), "node": null})


## A terrace as courses of cut slate, each a little proud of or behind the face, so the ink line draws the joints. The walls stay
## inside the solid's own edge plus a hand's width.
static func _terrace(t: Object, at: Vector2, l: Array, g: float, block: Mesh, slate: Material, lit: Material, seed_: int) -> void:
	var w: float = l[2]
	var d: float = l[3]
	var top: float = l[4]
	t._inst(block, slate, Transform3D(Basis.from_scale(Vector3(w - 0.5, top + 0.9, d - 0.5)), Vector3(at.x, g + (top - 1.3) * 0.5, at.y)))
	t._inst(block, lit, Transform3D(Basis.from_scale(Vector3(w, 0.45, d)), Vector3(at.x, g + top - 0.225, at.y)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + seed_
	var rows := int(ceil((top - 0.45) / 1.6))
	var rh := (top - 0.45) / rows
	for side in 4:
		var along := w if side < 2 else d
		var out := (d if side < 2 else w) * 0.5
		var n := int(along / 3.2)
		for r in rows:
			var x := -along * 0.5
			for k in n:
				var bw := along / n
				x += bw
				if rng.randf() < 0.45 and not t.has_method(&"tree"):  # modelled stone covers the whole face
					continue
				var off := out - 0.25 + rng.randf_range(0.0, 0.22)
				var mid := x - bw * 0.5
				var s := 1.0 if side % 2 == 0 else -1.0
				var p := Vector3(mid, 0, off * s) if side < 2 else Vector3(off * s, 0, mid)
				var size := Vector3(bw * 0.96, rh * 0.94, 0.5) if side < 2 else Vector3(0.5, rh * 0.94, bw * 0.96)
				t._inst(block, lit if rng.randf() < 0.3 else slate, Transform3D(Basis.from_scale(size), Vector3(at.x + p.x, g + (r + 0.5) * rh, at.y + p.z)))


static func _walkway(t: Object, at: Vector2, l: Array, g: float, timber: Material) -> void:
	var block := Kit.mesh("block")
	var n := int(l[3] / 0.8)
	for i in n:
		var z: float = at.y - l[3] * 0.5 + (i + 0.5) * l[3] / n
		var skew := 0.06 * sin(i * 2.7)
		t._inst(block, timber, Transform3D(Basis(Vector3.UP, skew) * Basis.from_scale(Vector3(l[2], 0.14, 0.66)), Vector3(at.x, g + l[4] - 0.07, z)))
	for side in [-1.0, 1.0]:
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.12, 0.12, l[3])), Vector3(at.x + side * l[2] * 0.5, g + l[4] - 0.2, at.y)))
		for z in [-0.5, 0.0, 0.5]:
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.14, 1.1, 0.14)), Vector3(at.x + side * l[2] * 0.5, g + l[4] + 0.5, at.y + z * l[3])))
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.06, 0.06, l[3])), Vector3(at.x + side * l[2] * 0.5, g + l[4] + 0.95, at.y)))


## A pine bent by the wind: three lengths of trunk, each leaning on the last, and flat pads of needles.
static func _pine(t: Object, at: Vector3, size: float, turn: float, block: Mesh, bark: Material, leaf: Material) -> void:
	var b := Basis(Vector3.UP, turn)
	if t.has_method(&"tree"):
		t.tree("bent", Transform3D(b.scaled(Vector3.ONE * size), at), bark, leaf)
		return
	var p := at - Vector3(0, 0.2, 0)
	for s: Array in [[0.55, 1.7, 0.42], [-0.5, 1.5, 0.32], [0.95, 1.6, 0.22]]:
		var tilt := b * Basis(Vector3.BACK, -float(s[0]))
		var up: Vector3 = tilt.y * float(s[1]) * size
		t._inst(block, bark, Transform3D(tilt * Basis.from_scale(Vector3(s[2], float(s[1]) * 1.1, s[2]) * size), p + up * 0.5))
		p += up
	var pad := Kit.mesh("rock")
	for q: Array in [[Vector3(0.2, 0.0, 0.0), 1.9], [Vector3(-1.5, -0.7, 0.6), 1.3], [Vector3(1.6, -0.5, -0.5), 1.2], [Vector3(0.0, 0.7, -0.2), 1.1]]:
		t._inst(pad, leaf, Transform3D(b * Basis.from_scale(Vector3(q[1], 0.55, float(q[1]) * 0.8) * size), p + b * (q[0] as Vector3) * size))


## The waterfall: from the lookout's edge down its face to a round pool, with mist where it lands.
static func _fall(chunk: Dictionary, at: Vector2, g: float) -> void:
	var water := Kit.mat("delf_water", WATER, 0.3, 0.35, true)
	var sheet := BoxMesh.new()
	sheet.size = Vector3(0.3, 16.0, 3.4)
	Kit._part(chunk.root, sheet, Vector3(at.x, g + 8.1, at.y), water)
	var lip := BoxMesh.new()
	lip.size = Vector3(5.0, 0.12, 3.4)
	Kit._part(chunk.root, lip, Vector3(at.x + 2.4, g + 16.02, at.y), water)
	var pool := CylinderMesh.new()
	pool.top_radius = 4.6
	pool.bottom_radius = 4.6
	pool.height = 0.12
	pool.radial_segments = 20
	Kit._part(chunk.root, pool, Vector3(at.x - 3.0, g + 0.06, at.y), water)
	var mist := Kit.mat("delf_mist", WATER.lightened(0.3), 0.9, 0.5, true)
	for i in 6:
		var a := PI * 0.5 + PI * (i + 0.5) / 6.0
		Kit._part(chunk.root, Kit.mesh("rock"), Vector3(at.x - 0.4 + cos(a) * 1.6, g, at.y + sin(a) * 2.2), mist, Vector3(0, 60.0 * i, 0),
			Vector3(0.9, 0.5 + 0.25 * (i % 3), 0.9))

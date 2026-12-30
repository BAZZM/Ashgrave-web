extends RefCounted

## The Cinder Stair in the Ashlands (23 Dec 2026, the fifth region for height, after overworld_mire.gd): a crag of black
## basalt columns that a burnt row of vermilion shrine gates climbs. A stump of columns, a run along the gate tops with a
## burnt gap to hop, two steps of columns, the shrine court at 11.6, a fin of rock out over the drop and a leap west to a
## lone needle at 15.4 with a watch fire and a cache, the tower beyond it. The gates are the red that marks the way, so rope
## hangs only where a climb begins on bare rock. One may walk beneath the gate runs. Climbs are for the running jump, the
## last for the double one. Built by overworld_terrain.gd (STEP_CINDER), all of it with the chunk CINDER is in the middle
## of. Heights are over GROUND, which land.gd levels. No static variables in here: a script that has one stays in memory.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")

const BASALT := Color("#35313F")
const CHAR := Color("#2C3557")
const RED := Color("#D23A2A")
const EMBER := Color("#F0B24A")
const PAPER := Color("#C9C3BC")

## [x, z from CINDER, width, depth, top, underside (0: down to the ground), what it is].
const LEDGES := [
	[-18.0, 12.0, 4.4, 4.4, 2.2, 0.0, "rock"],
	[-8.0, 12.0, 14.0, 2.8, 4.4, 3.9, "gates"],
	[8.0, 12.0, 12.0, 2.8, 5.0, 4.5, "gates"],
	[17.0, 8.0, 5.0, 5.0, 7.2, 0.0, "rock"],
	[17.0, 1.2, 5.0, 5.0, 9.4, 0.0, "rock"],
	[8.0, -8.0, 16.0, 12.0, 11.6, 0.0, "court"],
	[-6.5, -8.0, 12.0, 2.6, 13.8, 0.0, "fin"],
	[-18.7, -8.0, 4.4, 4.4, 15.4, 0.0, "needle"],
]
## Red rope hangs where a climb begins on bare rock: [x, z, foot, top].
const ROPES := [[-20.4, 12.0, 0.0, 2.2], [14.3, 9.6, 5.0, 7.2], [17.0, 3.9, 7.2, 9.4], [15.0, -1.8, 9.4, 11.6], [-0.3, -6.5, 11.6, 13.8]]
## Stone lanterns: [x, z, the height they stand on].
const LANTERNS := [[-22.5, 15.0, 0.0], [21.0, 5.0, 0.0], [-22.5, 9.0, 0.0], [13.0, 15.4, 0.0]]
const CACHE := Vector3(-19.9, 15.4, -9.2)
const CACHE_ID := "cinder_cache"
## Below the fin and by the gates, for a drop from above.
const FOES := [["pyre", -8.0, -1.5], ["tender", -2.0, 5.5]]


static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var c: Vector2 = Land.CINDER
	var g := Land.CINDER_Y
	var t: Object = Kit.hand(ow.terrain)  # on the desktop, modelled pieces for the boxes
	if rect.has_point(c):
		var rock := Kit.mat("cinder_basalt", BASALT, 0.95, 0.0, true)
		var cap := Kit.mat("cinder_cap", BASALT.lightened(0.2), 0.95, 0.0, true)
		var char_ := Kit.mat("delf_timber", CHAR, 0.9, 0.0, true)
		var red := Kit.mat("delf_rope", RED, 0.9, 0.0, true)
		var glow := Kit.mat("canopy_lantern", EMBER, 0.8, 1.2)
		var block := Kit.mesh("block")
		for i in LEDGES.size():
			var l: Array = LEDGES[i]
			var at := c + Vector2(l[0], l[1])
			chunk.solids.append(Solids.box(at.x, at.y, 0.0, l[2], l[3], g + l[5] if l[5] > 0.0 else -INF, g + l[4]))
			match l[6]:
				"gates": _gates(t, chunk, at, l, g, block, red, char_, glow, i)
				_: _columns(t, at, l, g, block, rock, cap, i)
		_burnt_gap(t, c, g, block, char_, glow)
		_court(t, c, g, block, rock, cap, red, char_, glow)
		_fin(t, c, g, block, char_, glow)
		_needle(t, c, g, block, rock, red, glow)
		for r: Array in ROPES:
			var at := c + Vector2(r[0], r[1])
			var h: float = r[3] - r[2]
			t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.14, h, 0.14)), Vector3(at.x, g + r[2] + h * 0.5, at.y)))
			t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.5, 0.3, 0.5)), Vector3(at.x, g + r[2] + 0.4, at.y)))
		for q: Array in LANTERNS:
			_lantern(t, c + Vector2(q[0], q[1]), g + q[2], block, rock, cap, glow)
	var cache := c + Vector2(CACHE.x, CACHE.z)
	if rect.has_point(cache) and not Run.data.ow_opened.has(CACHE_ID):
		t.add_chest(chunk, CACHE_ID, Vector3(cache.x, g + CACHE.y, cache.y), PI * 0.75, 320, {"ember_ore": 2, "ashbloom": 3}, 260)
	for i in FOES.size():
		var at: Vector2 = c + Vector2(FOES[i][1], FOES[i][2])
		var id := "cinder_foe%d" % i
		if rect.has_point(at) and Run.respawn_due(id):
			var wild: String = FOES[i][0]
			var f: Dictionary = Land.FOES[wild]
			var pos := Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
			chunk.ents.append({"id": id, "type": "foe", "kind": "wild", "wild": wild, "biome": "ashlands", "pos": pos, "home": pos,
				"label": "%s  Lv %d" % [f.name, f.level], "height": 2.2 * float(f.scale), "node": null})


## Basalt: columns side by side that fill a ledge's footprint, each turned a little, the middle ones level with the top
## and the rim a hand lower, with a paler head so that a top reads as somewhere to stand.
static func _columns(t: Object, at: Vector2, l: Array, g: float, block: Mesh, rock: Material, cap: Material, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + seed_
	var w: float = l[2]
	var d: float = l[3]
	var top: float = l[4]
	var nx := maxi(2, int(round(w / 1.35)))
	var nz := maxi(2, int(round(d / 1.35)))
	var sx := w / nx
	var sz := d / nz
	for ix in nx:
		for iz in nz:
			var rim := ix == 0 or iz == 0 or ix == nx - 1 or iz == nz - 1
			var low := rng.randf_range(0.0, 0.14) if rim else rng.randf_range(0.0, 0.04)
			var h := top - low + 0.6
			var x := at.x - w * 0.5 + (ix + 0.5) * sx
			var z := at.y - d * 0.5 + (iz + 0.5) * sz
			var b := Basis(Vector3.UP, rng.randf_range(-0.22, 0.22))
			# Round the rim one column in three is paler and stands a little in, so that the face reads as columns.
			var pale := rim and rng.randf() < 0.34
			var inn := Vector3(at.x - x, 0, at.y - z).normalized() * (0.14 if pale else 0.0)
			t._inst(block, cap if pale else rock, Transform3D(b * Basis.from_scale(Vector3(sx * 0.98, h, sz * 0.98)), Vector3(x, g + top - low - h * 0.5, z) + inn))
			t._inst(block, cap, Transform3D(b * Basis.from_scale(Vector3(sx * 0.86, 0.1, sz * 0.86)), Vector3(x, g + top - low - 0.03, z)))
	# Lower columns round the foot, so that the crag stands on something. They are only drawn, and stay inside the
	# width a body is kept away by.
	var n := int((w + d) * 1.6)
	for i in n:
		var k := rng.randf()
		var side := i % 4
		var x := at.x + (k - 0.5) * w if side < 2 else at.x + (w * 0.5 + 0.2) * (1.0 if side == 2 else -1.0)
		var z := at.y + (d * 0.5 + 0.2) * (1.0 if side == 0 else -1.0) if side < 2 else at.y + (k - 0.5) * d
		var h := top * rng.randf_range(0.2, 0.9)
		t._inst(block, cap if i % 3 == 1 else rock, Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, 1.0)) * Basis.from_scale(Vector3(0.9, h + 0.6, 0.9)), Vector3(x, g + h * 0.5 - 0.3, z)))
		t._inst(block, cap, Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, 1.0)) * Basis.from_scale(Vector3(0.78, 0.1, 0.78)), Vector3(x, g + h + 0.02, z)))


## One shrine gate across z at (x, z), standing on `foot`, `h` to the top of its lintel, `wide` between its posts.
static func _gate(t: Object, x: float, z: float, foot: float, h: float, wide: float, block: Mesh, red: Material, char_: Material, lean := 0.0) -> void:
	var tilt := Basis(Vector3.BACK, lean)
	var o := Vector3(x, foot, z)
	for s in [-1.0, 1.0]:
		var b: Basis = tilt * Basis(Vector3.RIGHT, -0.035 * s)
		t._inst(block, red, Transform3D(b * Basis.from_scale(Vector3(0.3, h - 0.3, 0.3)), o + tilt * Vector3(0, (h - 0.3) * 0.5, s * wide * 0.5)))
		t._inst(block, char_, Transform3D(Basis.from_scale(Vector3(0.44, 0.5, 0.44)), o + Vector3(0, 0.25, s * wide * 0.5)))
		# The lintel's ends turn up.
		t._inst(block, char_, Transform3D(tilt * Basis(Vector3.RIGHT, -0.3 * s) * Basis.from_scale(Vector3(0.5, 0.16, 0.9)), o + tilt * Vector3(0, h - 0.02, s * (wide * 0.5 + 0.75))))
	t._inst(block, red, Transform3D(tilt * Basis.from_scale(Vector3(0.36, 0.3, wide + 1.2)), o + tilt * Vector3(0, h - 0.3, 0)))
	t._inst(block, char_, Transform3D(tilt * Basis.from_scale(Vector3(0.5, 0.16, wide + 1.5)), o + tilt * Vector3(0, h - 0.08, 0)))
	t._inst(block, red, Transform3D(tilt * Basis.from_scale(Vector3(0.22, 0.24, wide + 0.5)), o + tilt * Vector3(0, h - 0.95, 0)))


## A run of gates along x, close enough that their lintels carry two rails and the boards between them: the way along
## the top. The posts stop a body at the ground; between them the sides are open.
static func _gates(t: Object, chunk: Dictionary, at: Vector2, l: Array, g: float, block: Mesh, red: Material, char_: Material, glow: Material, seed_: int) -> void:
	var w: float = l[2]
	var d: float = l[3]
	var top: float = l[4]
	var n := int(round(w / 1.75))
	for i in n + 1:
		var x := at.x - w * 0.5 + 0.2 + (w - 0.4) * i / n
		_gate(t, x, at.y, g, top - 0.12, d - 0.5, block, red, char_, 0.02 * sin(i * 1.7 + seed_))
		for s in [-1.0, 1.0]:
			chunk.obstacles.append(Vector3(x, at.y + s * (d - 0.5) * 0.5, 0.28))
	for s in [-1.0, 1.0]:
		t._inst(block, char_, Transform3D(Basis.from_scale(Vector3(w, 0.2, 0.34)), Vector3(at.x, g + top - 0.1, at.y + s * (d * 0.5 - 0.2))))
	var boards := int(w / 0.8)
	for i in boards:
		t._inst(block, red if i % 5 != 2 else char_, Transform3D(Basis(Vector3.UP, 0.04 * sin(i * 2.3)) * Basis.from_scale(Vector3(w / boards * 0.9, 0.1, d - 0.5)),
			Vector3(at.x - w * 0.5 + (i + 0.5) * w / boards, g + top - 0.05, at.y)))
	# Prayer papers hang from the tie beams.
	for i in n:
		t._inst(block, Kit.mat("crown_plaster", PAPER, 0.95, 0.0, true), Transform3D(Basis.from_scale(Vector3(0.04, 0.5, 0.24)),
			Vector3(at.x - w * 0.5 + 0.2 + (w - 0.4) * i / n, g + top - 1.45, at.y + 0.7 * sin(i * 2.9 + seed_))))


## Between the two runs the gates burned: stumps that still glow, and a lintel lying where it fell.
static func _burnt_gap(t: Object, c: Vector2, g: float, block: Mesh, char_: Material, glow: Material) -> void:
	for q: Array in [[0.4, 10.85, 2.1, 0.1], [0.6, 13.15, 1.2, -0.14], [-0.5, 13.2, 2.9, 0.06]]:
		var b := Basis(Vector3.BACK, float(q[3]))
		t._inst(block, char_, Transform3D(b * Basis.from_scale(Vector3(0.3, q[2], 0.3)), Vector3(c.x + q[0], g + float(q[2]) * 0.5, c.y + q[1])))
		t._inst(block, glow, Transform3D(b * Basis.from_scale(Vector3(0.22, 0.12, 0.22)), Vector3(c.x + q[0], g, c.y + q[1]) + b * Vector3(0, float(q[2]) + 0.04, 0)))
	t._inst(block, char_, Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.16) * Basis.from_scale(Vector3(0.36, 0.3, 3.6)), Vector3(c.x + 0.2, g + 0.45, c.y + 15.2)))


## The shrine court on the crag's top: the hall's stone floor, the stumps of its posts and the offering box. Nothing
## tall stands up here, where it would come between the hero and the eye.
static func _court(t: Object, c: Vector2, g: float, block: Mesh, rock: Material, cap: Material, red: Material, char_: Material, glow: Material) -> void:
	var y := g + 11.6
	var hall := c + Vector2(9.5, -9.0)
	t._inst(block, cap, Transform3D(Basis.from_scale(Vector3(7.0, 0.18, 5.0)), Vector3(hall.x, y + 0.07, hall.y)))
	var posts := [[-3.2, -2.2, 1.2], [3.2, -2.2, 0.7], [-3.2, 2.2, 0.5], [3.2, 2.2, 1.0]]
	for q: Array in posts:
		var b := Basis(Vector3.BACK, 0.05 * sin(float(q[2]) * 4.0))
		t._inst(block, char_, Transform3D(b * Basis.from_scale(Vector3(0.32, q[2], 0.32)), Vector3(hall.x + q[0], y + float(q[2]) * 0.5, hall.y + q[1])))
		t._inst(block, glow, Transform3D(b * Basis.from_scale(Vector3(0.24, 0.1, 0.24)), Vector3(hall.x + q[0], y, hall.y + q[1]) + b * Vector3(0, float(q[2]) + 0.03, 0)))
	# The offering box, and the rope of the bell that is gone.
	t._inst(block, char_, Transform3D(Basis.from_scale(Vector3(1.5, 0.7, 0.8)), Vector3(hall.x, y + 0.5, hall.y + 1.4)))
	t._inst(block, red, Transform3D(Basis.from_scale(Vector3(1.6, 0.08, 0.9)), Vector3(hall.x, y + 0.88, hall.y + 1.4)))
	# The one gate the fire left is the first: it stands on the ground before the stump, and says where the way begins.
	_gate(t, c.x - 25.5, c.y + 12.0, g, 4.7, 3.8, block, red, char_)
	t._inst(block, Kit.mat("crown_plaster", PAPER, 0.95, 0.0, true), Transform3D(Basis.from_scale(Vector3(0.05, 0.5, 0.3)), Vector3(c.x - 25.5, g + 3.45, c.y + 12.0)))


## The fin: where the gates once went on, their burnt feet along both edges.
static func _fin(t: Object, c: Vector2, g: float, block: Mesh, char_: Material, glow: Material) -> void:
	var y := g + 13.8
	for i in 5:
		for s in [-1.0, 1.0]:
			var h := 0.35 + 0.3 * absf(sin(i * 2.1 + s))
			var x := c.x - 2.0 - i * 2.3
			t._inst(block, char_, Transform3D(Basis.from_scale(Vector3(0.28, h, 0.28)), Vector3(x, y + h * 0.5, c.y - 8.0 + s * 1.1)))
			if (i + int(s)) % 2 == 0:
				t._inst(block, glow, Transform3D(Basis.from_scale(Vector3(0.2, 0.08, 0.2)), Vector3(x, y + h + 0.03, c.y - 8.0 + s * 1.1)))


## The needle: a sacred rope round its head with paper tails, and the watch fire on top.
static func _needle(t: Object, c: Vector2, g: float, block: Mesh, rock: Material, red: Material, glow: Material) -> void:
	var at := c + Vector2(-18.7, -8.0)
	var y := g + 15.4
	for s in [-1.0, 1.0]:
		t._inst(block, red, Transform3D(Basis.from_scale(Vector3(4.7, 0.2, 0.2)), Vector3(at.x, y - 1.1, at.y + s * 2.3)))
		t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.2, 0.2, 4.7)), Vector3(at.x + s * 2.3, y - 1.1, at.y)))
	var paper := Kit.mat("crown_plaster", PAPER, 0.95, 0.0, true)
	for i in 4:
		t._inst(block, paper, Transform3D(Basis.from_scale(Vector3(0.05, 0.6, 0.3)), Vector3(at.x + 2.36, y - 1.5, at.y - 1.5 + i * 1.0)))
		t._inst(block, paper, Transform3D(Basis.from_scale(Vector3(0.3, 0.6, 0.05)), Vector3(at.x - 1.5 + i * 1.0, y - 1.5, at.y + 2.36)))
	# The watch fire, in an iron bowl on three stones.
	var fire := Vector3(at.x - 1.1, y, at.y + 1.1)
	t._inst(block, rock, Transform3D(Basis(Vector3.UP, 0.5) * Basis.from_scale(Vector3(0.8, 0.5, 0.8)), fire + Vector3(0, 0.25, 0)))
	t._inst(Kit.mesh("drum_thin"), rock, Transform3D(Basis.from_scale(Vector3(1.2, 0.3, 1.2)), fire + Vector3(0, 0.65, 0)))
	t._inst(block, glow, Transform3D(Basis(Vector3.UP, 0.8) * Basis.from_scale(Vector3(0.6, 0.5, 0.6)), fire + Vector3(0, 0.95, 0)))
	t._inst(block, glow, Transform3D(Basis(Vector3.UP, 0.2) * Basis.from_scale(Vector3(0.3, 0.5, 0.3)), fire + Vector3(0.05, 1.35, 0)))


## A stone lantern: foot, shaft, a lit box and a wide cap.
static func _lantern(t: Object, at: Vector2, y: float, block: Mesh, rock: Material, cap: Material, glow: Material) -> void:
	if t.has_method(&"stone_lamp"):
		t.stone_lamp(Vector3(at.x, y, at.y), at.x, glow)
		return
	t._inst(block, rock, Transform3D(Basis.from_scale(Vector3(0.7, 0.3, 0.7)), Vector3(at.x, y + 0.15, at.y)))
	t._inst(block, rock, Transform3D(Basis.from_scale(Vector3(0.3, 1.1, 0.3)), Vector3(at.x, y + 0.85, at.y)))
	t._inst(block, glow, Transform3D(Basis.from_scale(Vector3(0.46, 0.46, 0.46)), Vector3(at.x, y + 1.6, at.y)))
	t._inst(block, cap, Transform3D(Basis(Vector3.UP, PI * 0.25) * Basis.from_scale(Vector3(0.74, 0.16, 0.74)), Vector3(at.x, y + 1.92, at.y)))
	t._inst(block, cap, Transform3D(Basis.from_scale(Vector3(0.9, 0.14, 0.9)), Vector3(at.x, y + 1.9, at.y)))

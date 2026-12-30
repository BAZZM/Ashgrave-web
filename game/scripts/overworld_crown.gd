extends RefCounted

## The King's keep in Kingsrubble (23 Dec 2026, the third region for height, after overworld_delf.gd and
## overworld_canopy.gd): a broken castle to run over. Rubble, the curtain wall and its gap, two corner towers, the great
## hall's tiled roof, the keep's balcony at 13.5 units and its open top floor at 17.5 with a cache, over a yard two of the
## King's keepers still guard. Every climb is for the running jump, the last for the double one. Red rope only where a
## climb begins, as in the Delf. Built by overworld_terrain.gd (STEP_CROWN) when a chunk near it is. Heights are over
## GROUND, which land.gd levels.
## No static variables in here: a script that has one stays in memory for good.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Delf := preload("res://scripts/overworld_delf.gd")

const STONE := Color("#5C6480")
const PLASTER := Color("#C9C3BC")
const TIMBER := Color("#2C3557")
const TILE := Color("#39406E")
const PLANK := Color("#6F5A4C")
const RED := Color("#D23A2A")
const GOLD := Color("#D9A441")

## [x, z from CENTRE, width, depth, top, underside (0: down to the ground), what it is, a roof's rise].
const LEDGES := [
	[-14.0, 22.5, 7.0, 6.0, 2.7, 0.0, "stone"],
	[-14.0, 17.5, 14.0, 3.0, 5.4, 0.0, "stone"],
	[7.5, 17.5, 17.0, 3.0, 5.4, 0.0, "stone"],
	[19.5, 17.0, 7.0, 7.0, 8.1, 0.0, "stone"],
	[20.5, 5.75, 3.0, 15.5, 8.1, 0.0, "stone"],
	[20.0, -6.0, 8.0, 8.0, 8.1, 0.0, "stone"],
	[4.0, -6.0, 18.0, 12.0, 8.1, 0.0, "hall", 3.0],
	[-15.0, -12.0, 14.0, 14.0, 13.5, 0.0, "keep"],
	[-18.0, -15.0, 7.0, 7.0, 17.5, 0.0, "top"],
	[-21.0, 5.0, 3.0, 13.0, 4.0, 0.0, "stone"],
]
## Red rope hangs where each climb begins: [x, z, foot, top].
const ROPES := [[-14.0, 25.8, 0.0, 2.7], [-12.0, 19.2, 2.7, 5.4], [15.8, 17.5, 5.4, 8.1], [-7.8, -6.8, 8.6, 13.5], [-14.3, -12.6, 13.5, 17.5]]
const CACHE := Vector3(-19.6, 17.5, -16.6)
const CACHE_ID := "crown_cache"
## The King's keepers in the yard, for a drop from the wall.
const FOES := [["keeper", 3.0, 11.0], ["keeper", -12.0, 5.0]]
## The King's banners on what still stands: [x, z, foot, height].
const BANNERS := [[14.8, 19.4, 5.4, 5.0], [-20.4, 18.4, 5.4, 4.2], [22.8, -9.0, 8.1, 5.0]]


## All that is drawn and stood on goes to the chunk CROWN is in the middle of, though a little of it reaches over the
## edge: a wall in the next chunk would be drawn on its own. The chest and the keepers go to the chunk they stand in.
static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	var c: Vector2 = Land.CROWN
	var g := Land.CROWN_Y
	var t: Object = Kit.hand(ow.terrain)  # on the desktop, modelled pieces for the boxes
	var stone := Kit.mat("crown_stone", STONE, 0.95, 0.0, true)
	var lit := Kit.mat("crown_cap", STONE.lightened(0.2), 0.95, 0.0, true)
	var timber := Kit.mat("delf_timber", TIMBER, 0.9, 0.0, true)
	var red := Kit.mat("delf_rope", RED, 0.9, 0.0, true)
	var block := Kit.mesh("block")
	var whole := rect.has_point(c)
	for i in (LEDGES.size() if whole else 0):
		var l: Array = LEDGES[i]
		var at := c + Vector2(l[0], l[1])
		chunk.solids.append(Solids.box(at.x, at.y, 0.0, l[2], l[3], -INF, g + l[4], l[7] if l.size() > 7 else 0.0))
		match l[6]:
			"stone":
				Delf._terrace(t, at, l, g, block, stone, lit, 60 + i)
				_teeth(t, at, l, g, block, lit, i)
			"hall":
				_hall(t, at, l, g, block, stone, lit, timber)
			"keep":
				_storey(t, at, l, g, 5.0, block, stone, lit, timber, i)
			"top":
				_storey(t, at, l, g, 13.5, block, stone, lit, timber, i)
	for r: Array in ROPES:
		var at := c + Vector2(r[0], r[1])
		if whole:
			var h: float = r[3] - r[2]
			t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.14, h, 0.14)), Vector3(at.x, g + r[2] + h * 0.5, at.y)))
			t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.5, 0.3, 0.5)), Vector3(at.x, g + r[2] + 0.4, at.y)))
	for b: Array in BANNERS:
		var at := c + Vector2(b[0], b[1])
		if whole:
			var h: float = b[3]
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.16, h, 0.16)), Vector3(at.x, g + b[2] + h * 0.5, at.y)))
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(1.3, 0.1, 0.1)), Vector3(at.x + 0.6, g + b[2] + h - 0.1, at.y)))
			if t.has_method(&"flag"):
				t.flag(Vector3(at.x + 0.1, g + b[2] + h - 0.12, at.y), 0.0, 1.1, h * 0.62, red)
			for k in (0 if t.has_method(&"flag") else 3):  # torn: each strip shorter than the last
				t._inst(block, red, Transform3D(Basis.from_scale(Vector3(0.36, h * (0.62 - 0.13 * k), 0.05)), Vector3(at.x + 0.3 + 0.37 * k, g + b[2] + h - 0.15 - h * (0.31 - 0.065 * k), at.y)))
	var cache := c + Vector2(CACHE.x, CACHE.z)
	if rect.has_point(cache) and not Run.data.ow_opened.has(CACHE_ID):
		t.add_chest(chunk, CACHE_ID, Vector3(cache.x, g + CACHE.y, cache.y), PI * 0.25, 400, {"ember_ore": 2, "ash_log": 3}, 220)
	for i in FOES.size():
		var at: Vector2 = c + Vector2(FOES[i][1], FOES[i][2])
		var id := "crown_foe%d" % i
		if rect.has_point(at) and Run.respawn_due(id):
			var wild: String = FOES[i][0]
			var f: Dictionary = Land.FOES[wild]
			var pos := Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
			chunk.ents.append({"id": id, "type": "foe", "kind": "wild", "wild": wild, "biome": "ruins", "pos": pos, "home": pos,
				"label": "%s  Lv %d" % [f.name, f.level], "height": 2.2 * float(f.scale), "node": null})


## What is left of a wall's parapet: low blocks along its outer edges, some gone. Lower than a step, so nothing trips.
static func _teeth(t: Object, at: Vector2, l: Array, g: float, block: Mesh, lit: Material, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6100 + seed_
	var along_x: bool = l[2] >= l[3]
	var long: float = l[2] if along_x else l[3]
	var wide: float = l[3] if along_x else l[2]
	var n := int(long / 1.5)
	for i in n:
		if rng.randf() < 0.4:
			continue
		var u := (i + 0.5) * long / n - long * 0.5
		var v := (wide * 0.5 - 0.22) * (1.0 if rng.randf() < 0.7 else -1.0)
		var p := Vector2(u, v) if along_x else Vector2(v, u)
		t._inst(block, lit, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)) * Basis.from_scale(Vector3(0.8, 0.34, 0.4) if along_x else Vector3(0.4, 0.34, 0.8)),
			Vector3(at.x + p.x, g + float(l[4]) + 0.15, at.y + p.y)))


## Plaster between dark posts from `from` up to y, on the box l.
static func _walls(t: Object, at: Vector2, l: Array, g: float, from: float, to: float, block: Mesh, timber: Material) -> void:
	var plaster := Kit.mat("crown_plaster", PLASTER, 0.95, 0.0, true)
	var w: float = l[2]
	var d: float = l[3]
	var h := to - from
	t._inst(block, plaster, Transform3D(Basis.from_scale(Vector3(w - 0.5, h, d - 0.5)), Vector3(at.x, g + from + h * 0.5, at.y)))
	for side in 4:
		var along := w if side < 2 else d
		var out := (d if side < 2 else w) * 0.5 - 0.18
		var s := 1.0 if side % 2 == 0 else -1.0
		var n := maxi(2, int(along / 3.4))
		for i in n + 1:
			var u := (along - 0.4) * (float(i) / n - 0.5)
			var p := Vector3(u, 0, out * s) if side < 2 else Vector3(out * s, 0, u)
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.3, h, 0.3)), Vector3(at.x, g + from + h * 0.5, at.y) + p))
		for y in [from + 0.2, from + h * 0.55, to - 0.2]:
			var size := Vector3(along - 0.2, 0.26, 0.24) if side < 2 else Vector3(0.24, 0.26, along - 0.2)
			t._inst(block, timber, Transform3D(Basis.from_scale(size), Vector3(at.x, g + y, at.y) + (Vector3(0, 0, out * s) if side < 2 else Vector3(out * s, 0, 0))))


## A skirt of tiles leaning out all round under the floor at `y`.
static func _eave(t: Object, at: Vector2, w: float, d: float, y: float, block: Mesh) -> void:
	var tile := Kit.mat("crown_tile", TILE, 0.85, 0.0, true)
	var gold := Kit.mat("crown_gold", GOLD, 0.6, 0.2, true)
	const OUT := 1.7
	const TILT := 0.42
	var dressed := Kit.dressed()  # each material is a draw call more, and phones have none to spare here
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var along := (w if side % 2 == 0 else d) + OUT * 1.5
		var half := (d if side % 2 == 0 else w) * 0.5
		t._inst(block, tile, Transform3D(turn * Basis(Vector3.RIGHT, TILT) * Basis.from_scale(Vector3(along, 0.24, OUT)), Vector3(at.x, y - 0.5, at.y) + turn * Vector3(0, 0, half + OUT * 0.36)))
		if not dressed:
			continue
		# The corner turns up, with a gold cap.
		t._inst(block, gold, Transform3D(turn * Basis(Vector3.UP, PI * 0.25) * Basis(Vector3.RIGHT, -0.5) * Basis.from_scale(Vector3(0.3, 0.3, 0.9)),
			Vector3(at.x, y - 0.62, at.y) + turn * Vector3(((w if side % 2 == 0 else d) * 0.5 + OUT * 0.72), 0, half + OUT * 0.72)))


## A storey of the keep: courses of stone up to 5 for the lowest, plaster above, tiles leaning out under a plank floor that
## is the ledge, and what is left of its rail.
static func _storey(t: Object, at: Vector2, l: Array, g: float, from: float, block: Mesh, stone: Material, lit: Material, timber: Material, seed_: int) -> void:
	var plank := Kit.mat("canopy_plank", PLANK, 0.95, 0.0, true) if Kit.dressed() else timber
	var w: float = l[2]
	var d: float = l[3]
	var top: float = l[4]
	if from <= 5.0:
		var foot := l.duplicate()
		foot[4] = from
		Delf._terrace(t, at, foot, g, block, stone, lit, 60 + seed_)
	_walls(t, at, l, g, from, top - 0.3, block, timber)
	if top - from > 6.0:
		_eave(t, at, w, d, g + from + 4.4, block)
	_eave(t, at, w, d, g + top - 0.1, block)
	var n := int(d / 1.0)
	for i in n:
		t._inst(block, plank, Transform3D(Basis.from_scale(Vector3(w, 0.2, d / n * 0.93)), Vector3(at.x, g + top - 0.1, at.y - d * 0.5 + (i + 0.5) * d / n)))
	if top > 15.0:
		# The top floor is open: two posts of four, a beam from one to the other and a sheet of tiles that stayed up.
		for p in [Vector2(-0.44, -0.44), Vector2(0.44, -0.44)]:
			t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(0.36, 3.6, 0.36)), Vector3(at.x + p.x * w, g + top + 1.8, at.y + p.y * d)))
		t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(w + 1.4, 0.36, 0.36)), Vector3(at.x, g + top + 3.6, at.y - d * 0.44)))
		t._inst(block, Kit.mat("crown_tile", TILE, 0.85, 0.0, true), Transform3D(Basis(Vector3.RIGHT, -0.5) * Basis.from_scale(Vector3(w + 2.0, 0.24, 2.6)), Vector3(at.x, g + top + 4.0, at.y - d * 0.44 - 0.7)))


## The great hall: stone to 3, plaster over it, and a gable roof of tiles to run on (solids.gd's rise, so the slope that is
## drawn is the slope that holds).
static func _hall(t: Object, at: Vector2, l: Array, g: float, block: Mesh, stone: Material, lit: Material, timber: Material) -> void:
	var tile := Kit.mat("crown_tile", TILE, 0.85, 0.0, true)
	var gold := Kit.mat("crown_gold", GOLD, 0.6, 0.2, true)
	var w: float = l[2]
	var d: float = l[3]
	var top: float = l[4]
	var rise: float = l[7]
	var foot := l.duplicate()
	foot[4] = 3.0
	Delf._terrace(t, at, foot, g, block, stone, lit, 66)
	_walls(t, at, l, g, 3.0, top, block, timber)
	var tilt := atan2(rise, d * 0.5 + Solids.BODY)
	var long := (d * 0.5 + 1.2) / cos(tilt)
	var roll := Kit.mat("crown_roll", TILE.lightened(0.2), 0.85, 0.0, true)
	for s in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, tilt * s)
		var mid := Vector3(at.x, g + top + rise, at.y) + b * Vector3(0, -0.15, s * long * 0.5)
		t._inst(block, tile, Transform3D(b * Basis.from_scale(Vector3(w + 1.6, 0.3, long)), mid))
		for k in (7 if Kit.dressed() else 0):  # rolls of tile down the slope, lower than a step
			t._inst(block, roll, Transform3D(b * Basis.from_scale(Vector3(0.26, 0.2, long)), mid + Vector3((k / 6.0 - 0.5) * (w + 1.2), 0, 0) + b * Vector3(0, 0.2, 0)))
	t._inst(block, timber, Transform3D(Basis.from_scale(Vector3(w + 2.0, 0.34, 0.5)), Vector3(at.x, g + top + rise + 0.05, at.y)))
	var prism := Kit.mesh("gable")
	for s in [-1.0, 1.0]:
		t._inst(prism, Kit.mat("crown_plaster", PLASTER, 0.95, 0.0, true), Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(d, rise, 0.4)), Vector3(at.x + s * (w * 0.5 - 0.3), g + top + rise * 0.5 - 0.1, at.y)))
		if Kit.dressed():
			t._inst(block, gold, Transform3D(Basis(Vector3.BACK, -0.5 * s) * Basis.from_scale(Vector3(0.4, 1.1, 0.4)), Vector3(at.x + s * (w * 0.5 + 0.9), g + top + rise + 0.5, at.y)))

extends RefCounted
## The six climbs' carver (tools/climb_parts.py packs land/climb.bin; made in Blender). It stands between a climb's script and
## overworld_terrain.gd (overworld_kit.gd `hand`): the scripts lay plain boxes, and each box of stone, basalt, wood, tile, thatch
## or red rope is laid here as a modelled piece of the same size in the same place. The boxes stay for the phone tier, and
## what can be stood on is the scripts' own. The pieces are grey: the box's material colours them.

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Squeezed := preload("res://land/squeezed.gd")

const KINDS := {"delf_slate": "stone", "delf_cap": "stone", "crown_stone": "stone", "crown_cap": "stone", "cinder_basalt": "basalt",
	"cinder_cap": "basalt", "delf_timber": "wood", "canopy_plank": "wood", "delf_rope": "red", "crown_tile": "tile", "crown_roll": "roll",
	"mire_thatch": "thatch", "crown_gold": "gold", "canopy_lantern": "glow"}
## How big the pieces are that stand in for a box: [thickness, length, breadth]. The rest are laid as they are.
const SIZES := {"stone": Vector3(0.5, 3.1, 1.5), "pave": Vector3(0.45, 5, 5), "column": Vector3(1.35, 8, 1.35), "head": Vector3(0.1, 1.2, 1.2),
	"board": Vector3(0.17, 6.1, 0.87), "beam": Vector3(0.26, 3, 0.26), "log": Vector3(0.95, 7.1, 0.95), "giant": Vector3(1.6, 27, 1.6)}

var _t: Node
var _kinds := {}  # a material's id -> which of KINDS it is
var _block: Mesh
var _drums: Array


func _init(terrain: Node) -> void:
	_t = terrain
	_block = Kit.mesh("block")
	_drums = [Kit.mesh("drum"), Kit.mesh("drum_thin")]


static func piece(key: String) -> Mesh:
	return Squeezed.mesh("climb", key)


## `piece` for the unit box that `xf` places.
func _fit(key: String, mat: Material, xf: Transform3D, shadow := true) -> Array:
	return _t._inst(piece(key), mat, xf.scaled_local(Vector3.ONE / (SIZES[key.get_slice("_", 0)] as Vector3)), shadow)


func _add_node(chunk: Dictionary, id: String, node_id: String, pos: Vector3, size: float) -> void:
	_t._add_node(chunk, id, node_id, pos, size)


func add_chest(chunk: Dictionary, id: String, pos: Vector3, yaw: float, gold: int, items: Dictionary, xp: int) -> void:
	_t.add_chest(chunk, id, pos, yaw, gold, items, xp)


func _kind(mat: Material) -> String:
	var id := mat.get_instance_id()
	if not _kinds.has(id):
		_kinds[id] = ""
		for k: String in KINDS:
			if Mats.has("kit|" + k) and Mats.peek("kit|" + k) == mat:
				_kinds[id] = KINDS[k]
	return _kinds[id]


## As overworld_terrain.gd's.
func _inst(m: Mesh, mat: Material, xf: Transform3D, shadow := true, tree_kind := "") -> Array:
	var kind := _kind(mat) if m == _block or m in _drums else ""
	if kind == "":
		return _t._inst(m, mat, xf, shadow, tree_kind)
	var s := xf.basis.get_scale().abs()
	var o := xf.origin
	if m != _block:
		var log_ := kind == "wood" and s.y > s.x * 1.6 and s.x < 2.0
		return _fit("log", mat, xf, shadow) if log_ else _t._inst(m, mat, xf, shadow)
	match kind:
		"stone":
			if s.y < 0.6 and minf(s.x, s.z) > 3.0:
				return _paved(mat, xf, s)
			if minf(s.x, minf(s.y, s.z)) < 1.2:
				return _fit("stone_" + "abd"[_pick(o, 3)], mat, _laid(xf, s), shadow)
		"basalt":
			if s.y > maxf(s.x, s.z):
				return _fit("column_a", mat, xf, shadow)
			if s.y < 0.12:
				return _fit("head", mat, _laid(xf, s), shadow)
			if s.y < 0.6 and minf(s.x, s.z) > 3.0:
				return _paved(mat, xf, s)
			return _fit("stone_" + "abd"[_pick(o, 3)], mat, _laid(xf, s), shadow)
		"wood", "red":
			if kind == "red" and s.y > 0.2 and absf(s.x - 0.14) < 0.01 and absf(s.z - 0.14) < 0.01:
				return _rope(mat, o - Vector3(0, s.y * 0.5, 0), s.y)
			if kind == "red" and s.is_equal_approx(Vector3(0.5, 0.3, 0.5)):
				return _t._inst(piece("rope_foot"), mat, Transform3D(Basis(Vector3.UP, o.x), o - Vector3(0, 0.4, 0)))
			if kind == "wood" and s.is_equal_approx(Vector3(0.16, 2.3, 0.16)):
				return _t._inst(piece("lamp"), mat, Transform3D(Basis.IDENTITY, o - Vector3(0, 1.15, 0)))
			var by := [s.x, s.y, s.z]
			by.sort()
			if by[0] > 0.055 and by[1] < 1.6:
				var key: String = "board_" + "ac"[_pick(o, 2)] if by[1] > by[0] * 1.9 else "beam_a"
				return _fit(key, mat, _laid(xf, s), shadow)
		"glow":
			if s.is_equal_approx(Vector3(0.42, 0.6, 0.42)):
				return _t._inst(piece("lamp_paper"), mat, Transform3D(Basis.IDENTITY, o - Vector3(0, 2.35, 0)))
		"tile", "thatch":
			return _roofed(kind, mat, xf, s)
		"gold":
			if s.is_equal_approx(Vector3(0.4, 1.1, 0.4)):  # the end of a ridge: a demon's face, looking out
				return _t._inst(piece("ridge"), mat, Transform3D(Basis(Vector3.UP, PI * 0.5 * signf(xf.basis.y.x)) * Basis.from_scale(Vector3.ONE * 1.35), o - Vector3(signf(xf.basis.y.x) * 0.1, 0.05, 0)))
		"roll":
			return []  # the tiles have their own
	return _t._inst(m, mat, xf, shadow)


## One of n, always the same one for the same place.
func _pick(o: Vector3, n: int) -> int:
	return absi(hash(Vector3i((o * 10.0).round()))) % n


## Where a piece goes that fills the unit box with its longest side along y and its shortest along x, so as to fill the box
## `xf` of size s. A piece that lies flat has its x up.
func _laid(xf: Transform3D, s: Vector3) -> Transform3D:
	var by := [0, 1, 2]
	by.sort_custom(func(a: int, b: int) -> bool: return s[a] > s[b])
	var x := xf.basis[by[2]]
	var y := xf.basis[by[0]]
	var z := xf.basis[by[1]]
	if x.y < 0.0:
		x = -x
	if _pick(xf.origin, 7) % 2 == 0:
		y = -y
	if x.cross(y).dot(z) < 0.0:
		z = -z
	return Transform3D(Basis(x, y, z), xf.origin)


## A floor of slabs, in squares of about five metres. What is under it, and under the tiles below, casts the shadow.
func _paved(mat: Material, xf: Transform3D, s: Vector3) -> Array:
	var nx := maxi(1, roundi(s.x / 5.0))
	var nz := maxi(1, roundi(s.z / 5.0))
	var out := []
	for i in nx:
		for k in nz:
			var o := xf * Vector3((i + 0.5) / nx - 0.5, 0, (k + 0.5) / nz - 0.5)
			var tile := Transform3D(Basis(xf.basis.x / nx, xf.basis.y, xf.basis.z / nz), o)
			out = _fit("pave_a", mat, _laid(tile, Vector3(s.x / nx, s.y, s.z / nz)), false)
	return out


## Courses of tiles or thatch over a slope that falls along the box's z, on a thinner box.
func _roofed(kind: String, mat: Material, xf: Transform3D, s: Vector3) -> Array:
	var wide := 1.2 if kind == "tile" else 1.5
	var nx := maxi(1, roundi(s.x / wide))
	var nz := maxi(1, roundi(s.z / 0.95))
	var b := xf.basis.orthonormalized()
	if b.z.y > 0.0:
		b = Basis(-b.x, b.y, -b.z)
	var top := xf.origin + b.y * s.y * 0.5
	var one := b * Basis.from_scale(Vector3(s.x / nx / wide, 1.0, s.z / nz))
	for i in nx:
		for k in nz:
			_t._inst(piece(kind), mat, Transform3D(one, top + b.x * ((i + 0.5) / nx - 0.5) * s.x + b.z * ((k + 0.5) / nz - 0.5) * s.z + b.y * 0.02 * (k % 2)), false)
	return _t._inst(_block, mat, xf.translated(-b.y * 0.07))


## A red rope from `foot` up: lengths of it end to end under its great knot. The knot at the foot is the scripts' second box.
func _rope(mat: Material, foot: Vector3, h: float) -> Array:
	var from := 0.7
	var n := maxi(1, roundi((h - from) / 0.56))
	var long := (h - from) / n
	for i in n:
		_t._inst(piece("rope"), mat, Transform3D(Basis(Vector3.UP, i * TAU * 2.0 / 3.0) * Basis.from_scale(Vector3(1, long / 0.56, 1)), foot + Vector3(0, from + (i + 0.5) * long, 0)))
	return _t._inst(piece("rope_head"), mat, Transform3D(Basis(Vector3.UP, foot.z), foot + Vector3(0, h, 0)))


## A tree: the trunk and the crown of `key` in their own materials.
func tree(key: String, xf: Transform3D, bark: Material, leaf: Material) -> void:
	if SIZES.has(key):
		xf = xf.scaled_local(Vector3.ONE / (SIZES[key] as Vector3))
	_t._inst(piece(key), bark, xf)
	_t._inst(piece(key + "_crown"), leaf, xf)


## Howarth Edge's stone lantern (land/way.bin).
func stone_lamp(at: Vector3, yaw: float, glow: Material) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	_t._inst(Squeezed.mesh("way", "lamp"), Kit.mat("way_paint", Color.WHITE, 0.86, 0.0, true), xf)
	_t._inst(Squeezed.mesh("way", "lamp_fire"), glow, xf.translated_local(Vector3(0, 1.67, 0)))


## A piece as it is: the boat, the bell.
func put(key: String, at: Vector3, mat: Material, yaw := 0.0) -> void:
	_t._inst(piece(key), mat, Transform3D(Basis(Vector3.UP, yaw), at))


## A banner `wide` by `long` that hangs from `at`, its pole's side, and goes off along `yaw`.
func flag(at: Vector3, yaw: float, wide: float, long: float, mat: Material) -> void:
	_t._inst(piece("flag"), mat, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(wide / 1.1, long / 3.0, 1)), at))

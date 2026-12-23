extends RefCounted

## The clan camp's modelled pieces (game/data/clan_pieces.bin, made by tools/clan_pieces.py from the Blender GLBs; lighter ones
## for the phone tier in clan_pieces_low.bin) for overworld_build.gd, which draws them in the cel look in place of the boxes.
## A piece less than whole takes its _hurt, _broken or _down model. Loaded when a clan's camp is first drawn. A piece has the edge along x, its outer side to +z, 0 at the piece's base and feet 0.6 under it.

const Mats := preload("res://scripts/mats.gd")
const Look := preload("res://scripts/look.gd")
const FILE := "res://data/clan_pieces.bin"
const FILE_LOW := "res://data/clan_pieces_low.bin"
const FEET := 0.55
## How high the _hurt and _broken models stand, of the whole one: they are stretched to the height the piece's solid has.
const HURT := 0.86
const BROKEN := 0.54
## The builder's pieces that have a model.
const OF := {"pale": "fence", "campgate": "gate", "palisade": "palisade", "timbergate": "timbergate", "rampart": "rampart", "stonegate": "stonegate",
	"bastion": "keep_bastion", "keepgate": "keep_gate", "tenshu": "keep_tower_1", "watch": "watchtower", "standard": "standard", "vault": "vault"}
## The colour in them that is the clan's own.
const CORD := "blood_dark"

static var _head := {}
static var _data := PackedByteArray()
static var _meshes := {}


## What draws piece p as it stands: [[key for the batch, its Transform3D], ...]. Boxes may be among them, under the keys of overworld_build.gd.
## `out` is the way from the camp's middle to the piece, `cord` the clan's colour.
static func parts(b: Variant, p: Array, out: Vector2, cord: Color) -> Array:
	var name: String = OF[p[0]]
	var c: Vector2 = b.centre(p)
	var base: float = b._base(p)
	var yaw := PI - int(p[3]) * PI * 0.5
	var hue := "_" + cord.to_html(false)
	var edge: bool = b.PIECES[p[0]].kind == "edge"
	if edge:
		yaw = (0.0 if out.y > 0.0 else PI) if int(p[3]) == 0 else (PI * 0.5 if out.x > 0.0 else -PI * 0.5)
	elif p[0] == "standard":
		yaw = int(p[3]) * PI * 0.5
	var at := Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, base, c.y))
	var stand: float = b._whole(p)
	var now := at
	if p[0] == "tenshu":
		if stand <= 0.0:
			name = "keep_tower_down"
	elif stand <= 0.0 and p[0] != "vault":
		name += "_down"
	elif stand < 1.0 and not p[0] in ["vault", "standard"]:
		name += "_hurt" if stand >= 0.7 else "_broken"
		now = at.scaled_local(Vector3(1, stand / (HURT if stand >= 0.7 else BROKEN), 1))
	var all := [["piece_" + name + hue, now]]
	if p[0] == "standard" and stand > 0.0:
		all.append(["piece_standard_cloth" + hue, at])
	elif p[0] == "tenshu":
		var grown: int = b._keep()._grown(b, p)
		for i in range(2, grown + 1):
			all.append(["piece_keep_tower_%d" % i + hue, at])
		if grown in [1, 2, 3]:
			all.append(["piece_keep_tower_break_%d" % grown + hue, at])
		if grown == 4:
			all.append(["piece_keep_hanging" + hue, at.translated_local(Vector3(0, 6.45, 2.75))])
	if edge or p[0] == "tenshu":
		all.append_array(_foot(p, base, at))
	return all


## Down a slope the model's own feet end in the air: plain ones reach the ground.
static func _foot(p: Array, base: float, at: Transform3D) -> Array:
	var out: Array = []
	var gate: bool = "gate" in String(p[0]) or p[0] == "tenshu"
	var stone: bool = p[0] in ["rampart", "stonegate", "bastion", "keepgate"]
	var spots: Array = [Vector2(-1.7, 0), Vector2(1.7, 0)] if gate else [Vector2(-1.5, 0), Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(1.5, 0)]
	if p[0] == "tenshu":
		spots = [Vector2(-2.35, -2.35), Vector2(2.35, -2.35), Vector2(-2.35, 2.35), Vector2(2.35, 2.35)]
	for s: Vector2 in spots:
		var q := at * Vector3(s.x, 0, s.y)
		var low := Land.height(q.x, q.z) - 0.3
		if low > base - FEET:
			continue
		var size := Vector3(0.9 if stone else 0.7, base - FEET + 0.1 - low, 1.15 if stone else 0.7) if gate else Vector3(1.0, base - FEET + 0.1 - low, 1.0 if stone else 0.34 if p[0] == "palisade" else 0.14)
		out.append(["wallstone" if stone or gate else "wood", at * Transform3D(Basis.from_scale(size), Vector3(s.x, low + size.y * 0.5 - base, s.y))])
	return out


static func mesh(key: String) -> Mesh:
	if _meshes.has(key):
		return _meshes[key]
	if _head.is_empty():
		_data = FileAccess.get_file_as_bytes(FILE_LOW if Look.lean() else FILE)
		var top := _data.decode_u32(0)
		_head = JSON.parse_string(_data.slice(4, 4 + top).get_string_from_utf8())
		_data = _data.slice(4 + top)
	var cut := key.rfind("_")
	var h: Dictionary = _head[key.substr(6, cut - 6)]
	var at := int(h.at)
	var verts := int(h.verts)
	var n := int(h.index)
	var place := _steps(at, verts * 3, verts)
	var spots := PackedVector3Array()
	var normals := PackedVector3Array()
	spots.resize(verts)
	normals.resize(verts)
	for i in verts:
		spots[i] = Vector3(place[i], place[i + verts], place[i + verts * 2]) / 512.0
		var k := at + verts * 6 + i
		normals[i] = Vector3(_data.decode_s8(k), _data.decode_s8(k + verts), _data.decode_s8(k + verts * 2)).normalized()
	var cols := PackedColorArray()
	for r in h.runs:
		var one := PackedColorArray()
		one.resize(int(r[2]))
		one.fill(Color(key.substr(cut + 1)) if r[0] == CORD else Color(String(r[1])))
		cols.append_array(one)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = spots
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_INDEX] = _steps(at + verts * 9, n, n)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_meshes[key] = m
	return m


## `count` numbers kept as steps from the one before, starting again every `row`; the low bytes come first, then the high ones.
static func _steps(at: int, count: int, row: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(count)
	var v := 0
	for i in count:
		if i % row == 0:
			v = 0
		v += _data[at + i] | (_data.decode_s8(at + count + i) << 8)
		out[i] = v
	return out


## The ink round them, where the props have one.
static func line() -> Material:
	return null if Look.lean() else Mats.shaded("celhull", {"width": 0.03, "far_k": 4.0}, "look|hull|props")

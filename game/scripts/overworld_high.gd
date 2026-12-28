extends Node3D

## Who lives at the top of each climb: a hen, an owl, a gargoyle, a weathercock, a heron and a kettle, one beside
## the chest on the last ledge of the six high places (overworld_prove.gd, _canopy, _delf, _crown, _mire, _cinder).
## Each is a person to talk to (an "npc" in its chunk's ents, so the quests of game/data/quests_high.json run on them
## as on anyone), drawn here from round shapes, with no rigged figure. Two of the quests ask for a feat that only this
## script can see: stepping off Brenda's nest and falling to the grass (`brenda_drop`), and jumping at the weathercock
## three times (`cock_spin`). A feat done is kept in the save's `feats` and told to Quests.step_event("feat", id).
##
## In the east's pack (tools/build.py EAST_FILES): overworld_terrain.gd loads it, on the desktop tier only, when a
## chunk near one of the six is built. One node of this script ("High") is added to the land the first time, and moves
## what moves: heads, steam, a fishing line, the weathercock. No static state.

const Kit := preload("res://scripts/overworld_kit.gd")

## [id, name over the head, the place's centre, its ground height, where from the centre (x, height over the ground, z),
## the middle of the ledge it stands on (x, z; it faces that way), how high its name is written].
const WHO := [
	["brenda", "Sensei Brenda", Land.PROVE, Land.PROVE_Y, Vector3(0.9, 12.4, -10.6), Vector2(2.5, -12.2), 1.25],
	["hoots", "Mr Hoots, Chartered", Land.CANOPY, Land.CANOPY_Y, Vector3(-23.8, 15.4, -13.2), Vector2(-26.0, -11.0), 2.3],
	["gary", "Gary", Land.DELF, Land.DELF_Y, Vector3(30.4, 16.0, -14.0), Vector2(26.0, -14.0), 1.7],
	["cock", "The Royal Weathercock", Land.CROWN, Land.CROWN_Y, Vector3(-15.8, 17.5, -12.8), Vector2(-18.0, -15.0), 2.7],
	["geoff", "Long Geoff", Land.MIRE, Land.MIRE_Y, Vector3(-19.5, 15.2, 5.5), Vector2(-21.5, 7.5), 2.2],
	["whistle", "Mrs Whistle", Land.CINDER, Land.CINDER_Y, Vector3(-17.5, 15.4, -6.8), Vector2(-18.7, -8.0), 1.5],
]
## Brenda's nest: its middle from Land.PROVE, half its width, its top over the ground.
const NEST := Vector3(2.5, 12.4, -12.2)
const NEST_HALF := 2.3
## How near the weathercock a jump counts, how far over his ledge the feet must come, and how many jumps turn him.
const COCK_NEAR := 3.0
const COCK_UP := 0.9
const COCK_TURNS := 3

const BONE := Color("#E9E2D4")
const INK := Color("#1B1C24")
const RED := Color("#D23A2A")
const EMBER := Color("#F0B24A")
const STRAW := Color("#B59A5E")
const OWL := Color("#6B5A48")
const OWL_PALE := Color("#C9B79A")
const STONE := Color("#737A88")
const MOSS := Color("#5C7A4E")
const BRASS := Color("#C9A24A")
const IRON := Color("#2A2D3A")
const HERON := Color("#8C99A8")
const TWEED := Color("#6F5A4C")
const TIMBER := Color("#2C3557")
const STEAM := Color("#F4F1EA")
const WATER := Color("#7FB4D8")

var ow: Node3D
var _t := 0.0
var _live := {}  # id -> {"n": the creature, and the parts of it that move}
var _shapes := {}  # the five shapes (_shape)
var _bag := {}  # while one of them is made: the piece of it (a node) -> its parts, [mesh, where, colour]
var _armed := false  # the hero has stood in the nest and not yet come to rest lower down
var _cock_up := false
var _cock_n := 0
var _cock_to := 0.0  # where the weathercock is turning to (he starts stuck, north-north-west)
var _cock_at := 0.0


## Called by overworld_terrain.gd for a chunk near one of the six places.
static func build(land: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	for w: Array in WHO:
		var c: Vector2 = w[2]
		var off: Vector3 = w[4]
		var at := c + Vector2(off.x, off.z)
		if not rect.has_point(at):
			continue
		var high: Node3D = land.get_node_or_null("High")
		if high == null:
			high = (load("res://scripts/overworld_high.gd") as GDScript).new()
			high.name = "High"
			high.ow = land
			land.add_child(high)
		var n := Node3D.new()
		n.position = Vector3(at.x, float(w[3]) + off.y, at.y)
		var mid: Vector2 = c + (w[5] as Vector2)
		n.rotation.y = atan2(mid.x - at.x, mid.y - at.y) + (PI if w[0] == "geoff" else 0.0)
		chunk.root.add_child(n)
		high.call("_make", str(w[0]), n)
		chunk.ents.append({"id": w[0], "type": "npc", "pos": n.position, "label": w[1], "height": w[6], "node": n, "r": 2.5})


## Where one of them stands (the test robot, and anything that wants to send the hero there).
static func spot(id: String) -> Vector3:
	for w: Array in WHO:
		if w[0] == id:
			var c: Vector2 = w[2]
			var off: Vector3 = w[4]
			return Vector3(c.x + off.x, float(w[3]) + off.y, c.y + off.z)
	return Vector3.ZERO


## A part's paint: a colour, baked into the vertices of its creature's one mesh (`_bake`), or, with a glow, a material
## of its own for a part that is drawn by itself.
func _mat(key: String, color: Color, _rough := 0.9, glow := 0.0) -> Variant:
	if glow <= 0.0:
		return color
	return Kit.mat("high_" + key, color, 0.6, glow, true)


## The five shapes everything here is made of, kept so that MeshKit.merge can join them: a ball, a cone, a block, a
## drum and a drum that narrows, each one unit across and high.
func _shape(key: String) -> Mesh:
	if not _shapes.has(key):
		var keep := MeshKit.keep_arrays
		MeshKit.keep_arrays = true
		match key:
			"ball": _shapes[key] = MeshKit.lathe([[0.0, -0.5], [0.2, -0.46], [0.37, -0.34], [0.47, -0.17], [0.5, 0.0], [0.47, 0.17], [0.37, 0.34], [0.2, 0.46], [0.0, 0.5]], 12)
			"cone": _shapes[key] = MeshKit.lathe([[0.0, 0.0], [0.5, 0.0], [0.42, 0.12], [0.0, 1.0]], 9)
			"block": _shapes[key] = MeshKit.lathe([[0.0, -0.5], [0.7071, -0.5], [0.7071, 0.5], [0.0, 0.5]], 4)
			"drum": _shapes[key] = MeshKit.lathe([[0.0, -0.5], [0.5, -0.5], [0.5, 0.5], [0.0, 0.5]], 9)
			"thin": _shapes[key] = MeshKit.lathe([[0.0, -0.5], [0.5, -0.5], [0.42, 0.5], [0.0, 0.5]], 9)
		MeshKit.keep_arrays = keep
	return _shapes[key]


## One part of `p`: into the bag for its mesh when its paint is a colour, else a node of its own (returned).
func _put(key: String, p: Node3D, at: Vector3, size: Vector3, m: Variant, rot: Vector3) -> MeshInstance3D:
	var turn := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	if m is Color:
		if not _bag.has(p):
			_bag[p] = []
		# The block's four sides are made cornerwise: an eighth of a turn squares it up.
		var own := Basis(Vector3.UP, PI * 0.25) if key == "block" else Basis.IDENTITY
		(_bag[p] as Array).append([_shape(key), Transform3D(turn * Basis.from_scale(size) * own, at), m])
		return null
	return Kit._part(p, _shape(key), at, m, rot, size)


## Every bagged part becomes one mesh per moving piece, under one material that shows the vertices' colours.
func _bake() -> void:
	# Its own roughness, so that it is not the very material the land's trees wear (Mats.std gives one object for the
	# same properties), which fades out from 4.6 m off the lens: these are small and want looking at closely.
	var paint := Kit.mat("high_paint", Color.WHITE, 0.86, 0.0, true)
	for p: Node3D in _bag:
		var mi := MeshInstance3D.new()
		mi.mesh = MeshKit.merge([_bag[p]], true)
		mi.material_override = paint
		p.add_child(mi)
	_bag.clear()


func _b(p: Node3D, at: Vector3, size: Vector3, m: Variant, rot := Vector3.ZERO) -> MeshInstance3D:
	return _put("ball", p, at, size, m, rot)


func _c(p: Node3D, at: Vector3, size: Vector3, m: Variant, rot := Vector3.ZERO) -> MeshInstance3D:
	return _put("cone", p, at, size, m, rot)


func _k(p: Node3D, at: Vector3, size: Vector3, m: Variant, rot := Vector3.ZERO) -> MeshInstance3D:
	return _put("block", p, at, size, m, rot)


func _d(p: Node3D, at: Vector3, size: Vector3, m: Variant, rot := Vector3.ZERO) -> MeshInstance3D:
	return _put("drum", p, at, size, m, rot)


func _sub(p: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	p.add_child(n)
	return n


func _eyes(p: Node3D, at: Vector3, apart: float, size: float, white := 0.0) -> void:
	for s in [-1.0, 1.0]:
		if white > 0.0:
			_b(p, at + Vector3(s * apart, 0, -0.02), Vector3(white, white, white * 0.6), _mat("bone", BONE))
		_b(p, at + Vector3(s * apart, 0, 0.012 if white > 0.0 else 0.0), Vector3(size, size, size * 0.7), _mat("ink", INK, 0.4))


func _make(id: String, n: Node3D) -> void:
	var parts := {"n": n}
	match id:
		"brenda": _brenda(n, parts)
		"hoots": _hoots(n, parts)
		"gary": _gary(n, parts)
		"cock": _weathercock(n, parts)
		"geoff": _geoff(n, parts)
		"whistle": _whistle(n, parts)
	_bake()
	_live[id] = parts


## A white hen on a straw nest, in a black headband with a red knot. She has two eggs and no time for you.
func _brenda(n: Node3D, parts: Dictionary) -> void:
	var white: Variant = _mat("hen", BONE, 0.95)
	var red: Variant = _mat("red", RED, 0.8)
	var straw: Variant = _mat("straw", STRAW, 1.0)
	_d(n, Vector3(0, 0.1, 0), Vector3(1.25, 0.2, 1.25), straw)
	_d(n, Vector3(0, 0.2, 0), Vector3(1.0, 0.12, 1.0), _mat("straw_in", STRAW.darkened(0.25), 1.0))
	for i in 7:
		var a := i * TAU / 7.0
		_k(n, Vector3(sin(a) * 0.6, 0.2, cos(a) * 0.6), Vector3(0.05, 0.05, 0.5), straw, Vector3(18.0 * sin(i * 2.3), rad_to_deg(a) + 70.0, 0))
	_b(n, Vector3(0.42, 0.34, 0.2), Vector3(0.17, 0.22, 0.17), _mat("egg", Color("#D9C7A6"), 0.6))
	_b(n, Vector3(0.36, 0.33, -0.1), Vector3(0.16, 0.21, 0.16), _mat("egg", Color("#D9C7A6"), 0.6), Vector3(30, 0, 20))
	var body := _sub(n, Vector3(-0.05, 0.5, 0))
	_b(body, Vector3.ZERO, Vector3(0.62, 0.52, 0.76), white)
	_b(body, Vector3(0, 0.06, 0.16), Vector3(0.5, 0.5, 0.5), white)
	for s in [-1.0, 1.0]:
		_b(body, Vector3(s * 0.3, 0.02, -0.04), Vector3(0.12, 0.32, 0.5), _mat("hen_wing", BONE.darkened(0.1), 0.95), Vector3(0, 0, s * 8.0))
	for i in 3:
		_c(body, Vector3((i - 1) * 0.07, 0.12, -0.3), Vector3(0.14, 0.5 - absf(i - 1.0) * 0.1, 0.08), white, Vector3(-50.0, (i - 1) * 16.0, 0))
	var head := _sub(body, Vector3(0, 0.36, 0.3))
	_b(head, Vector3.ZERO, Vector3(0.3, 0.3, 0.3), white)
	_c(head, Vector3(0, -0.02, 0.13), Vector3(0.1, 0.16, 0.09), _mat("ember", EMBER, 0.5), Vector3(90, 0, 0))
	for i in 3:
		_b(head, Vector3(0, 0.17 - absf(i - 1.0) * 0.03, 0.07 - i * 0.07), Vector3(0.06, 0.12, 0.1), red)
	_b(head, Vector3(0, -0.13, 0.11), Vector3(0.06, 0.11, 0.06), red)
	_eyes(head, Vector3(0, 0.03, 0.11), 0.11, 0.045)
	_d(head, Vector3(0, 0.07, 0), Vector3(0.315, 0.06, 0.315), _mat("ink", INK, 0.4))
	for s in [-1.0, 1.0]:
		_k(head, Vector3(s * 0.04, -0.02, -0.19), Vector3(0.035, 0.2, 0.02), red, Vector3(-20, 0, s * 18.0))
	parts["body"] = body
	parts["head"] = head


## A horned owl on a perch, in gold-rimmed glasses, beside the ledger of Gibbet Wood.
func _hoots(n: Node3D, parts: Dictionary) -> void:
	var brown: Variant = _mat("owl", OWL, 0.95)
	var pale: Variant = _mat("owl_pale", OWL_PALE, 0.95)
	var timber: Variant = _mat("timber", TIMBER, 0.9)
	var gold: Variant = _mat("brass", BRASS, 0.35)
	_k(n, Vector3(0, 0.5, 0), Vector3(0.1, 1.0, 0.1), timber)
	_k(n, Vector3(0, 1.0, 0), Vector3(0.8, 0.08, 0.08), timber)
	_k(n, Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.5), timber)
	var body := _sub(n, Vector3(0, 1.36, 0))
	_b(body, Vector3.ZERO, Vector3(0.52, 0.7, 0.46), brown)
	_b(body, Vector3(0, -0.04, 0.09), Vector3(0.38, 0.52, 0.34), pale)
	for i in 3:
		_k(body, Vector3(0, 0.08 - i * 0.12, 0.262), Vector3(0.16 - i * 0.03, 0.02, 0.02), brown)
	for s in [-1.0, 1.0]:
		_b(body, Vector3(s * 0.26, -0.03, -0.02), Vector3(0.12, 0.56, 0.36), _mat("owl_wing", OWL.darkened(0.2), 0.95), Vector3(0, 0, s * 6.0))
		_c(body, Vector3(s * 0.1, -0.36, 0.1), Vector3(0.1, 0.1, 0.16), _mat("ember", EMBER, 0.5), Vector3(90, 0, 0))
	_c(body, Vector3(0, -0.2, -0.2), Vector3(0.3, 0.4, 0.1), brown, Vector3(-150, 0, 0))
	var head := _sub(body, Vector3(0, 0.46, 0.02))
	_b(head, Vector3.ZERO, Vector3(0.52, 0.42, 0.46), brown)
	for s in [-1.0, 1.0]:
		_c(head, Vector3(s * 0.18, 0.14, 0), Vector3(0.1, 0.22, 0.08), brown, Vector3(0, 0, -s * 22.0))
		_d(head, Vector3(s * 0.115, 0.02, 0.2), Vector3(0.23, 0.03, 0.23), gold, Vector3(90, 0, 0))
		_d(head, Vector3(s * 0.115, 0.02, 0.212), Vector3(0.19, 0.03, 0.19), _mat("bone", BONE), Vector3(90, 0, 0))
		_b(head, Vector3(s * 0.115, 0.02, 0.225), Vector3(0.09, 0.09, 0.04), _mat("ink", INK, 0.4))
	_k(head, Vector3(0, 0.03, 0.21), Vector3(0.06, 0.02, 0.02), gold)
	_c(head, Vector3(0, -0.03, 0.22), Vector3(0.07, 0.12, 0.07), _mat("ember", EMBER, 0.5), Vector3(160, 0, 0))
	# The ledger on its stand, a red ribbon in it, and the quill.
	_k(n, Vector3(0.75, 0.4, 0.1), Vector3(0.08, 0.8, 0.08), timber)
	_k(n, Vector3(0.75, 0.84, 0.1), Vector3(0.6, 0.05, 0.44), timber, Vector3(18, 0, 0))
	_k(n, Vector3(0.75, 0.89, 0.1), Vector3(0.52, 0.07, 0.38), _mat("bone", BONE), Vector3(18, 0, 0))
	_k(n, Vector3(0.75, 0.93, 0.1), Vector3(0.02, 0.012, 0.39), _mat("ink", INK, 0.4), Vector3(18, 0, 0))
	_k(n, Vector3(0.86, 0.9, 0.27), Vector3(0.04, 0.012, 0.2), _mat("red", RED, 0.8), Vector3(18, 0, 0))
	_c(n, Vector3(0.6, 0.96, 0.02), Vector3(0.05, 0.36, 0.02), _mat("bone", BONE), Vector3(0, 0, 28))
	parts["head"] = head
	parts["body"] = body


## A stone gargoyle sat with his legs over the edge of the Delf, moss on one shoulder. Water still comes out of him.
func _gary(n: Node3D, parts: Dictionary) -> void:
	var stone: Variant = _mat("stone", STONE, 1.0)
	var dark: Variant = _mat("stone_dark", STONE.darkened(0.3), 1.0)
	var moss: Variant = _mat("moss", MOSS, 1.0)
	_b(n, Vector3(0, 0.42, 0), Vector3(0.78, 0.84, 0.66), stone)
	_b(n, Vector3(0, 0.3, 0.16), Vector3(0.6, 0.5, 0.5), stone)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(s * 0.26, 0.16, 0.42), Vector3(0.24, 0.24, 0.6), stone)
		_b(n, Vector3(s * 0.26, 0.08, 0.72), Vector3(0.26, 0.16, 0.3), dark)
		_b(n, Vector3(s * 0.4, 0.5, 0.12), Vector3(0.2, 0.5, 0.24), stone, Vector3(-20, 0, s * 14.0))
		_c(n, Vector3(s * 0.3, 0.5, -0.3), Vector3(0.6, 1.0, 0.09), dark, Vector3(-12, s * 24.0, -s * 16.0))
		_c(n, Vector3(s * 0.52, 0.45, -0.34), Vector3(0.4, 0.7, 0.08), dark, Vector3(-14, s * 30.0, -s * 34.0))
	_b(n, Vector3(0.24, 0.8, 0.0), Vector3(0.36, 0.14, 0.34), moss)
	_b(n, Vector3(-0.1, 0.2, -0.3), Vector3(0.4, 0.2, 0.2), moss)
	var head := _sub(n, Vector3(0, 1.02, 0.14))
	_b(head, Vector3.ZERO, Vector3(0.6, 0.5, 0.56), stone)
	_b(head, Vector3(0, -0.1, 0.28), Vector3(0.4, 0.26, 0.44), stone)
	_b(head, Vector3(0, -0.15, 0.47), Vector3(0.2, 0.13, 0.1), _mat("ink", INK, 0.4))
	_k(head, Vector3(0, 0.1, 0.24), Vector3(0.52, 0.09, 0.12), dark, Vector3(16, 0, 0))
	_b(head, Vector3(0.05, 0.25, -0.05), Vector3(0.34, 0.1, 0.3), moss)
	for s in [-1.0, 1.0]:
		_c(head, Vector3(s * 0.2, 0.17, -0.06), Vector3(0.13, 0.42, 0.13), dark, Vector3(-28, 0, -s * 26.0))
		_c(head, Vector3(s * 0.3, 0.02, -0.02), Vector3(0.2, 0.36, 0.06), stone, Vector3(0, s * 20.0, -s * 62.0))
		_c(head, Vector3(s * 0.1, -0.16, 0.44), Vector3(0.05, 0.12, 0.05), _mat("bone", BONE), Vector3(180, 0, 0))
		_b(head, Vector3(s * 0.14, 0.03, 0.25), Vector3(0.09, 0.06, 0.05), _mat("ember_eye", EMBER, 0.4, 1.1))
	parts["head"] = head
	parts["drip"] = _b(n, Vector3(0, 0.84, 0.62), Vector3(0.05, 0.08, 0.05), _mat("water", WATER, 0.2, 0.3))


## His Majesty's Weather: a brass cockerel in a small crown on an iron vane. He turns on `spin`.
func _weathercock(n: Node3D, parts: Dictionary) -> void:
	var iron: Variant = _mat("iron", IRON, 0.6)
	var brass: Variant = _mat("brass", BRASS, 0.35)
	var red: Variant = _mat("red", RED, 0.8)
	_d(n, Vector3(0, 0.06, 0), Vector3(0.5, 0.12, 0.5), iron)
	_k(n, Vector3(0, 0.85, 0), Vector3(0.07, 1.7, 0.07), iron)
	_b(n, Vector3(0, 1.0, 0), Vector3(0.18, 0.18, 0.18), brass)
	# The four ends: north is the red one. They do not turn with him; -rotation keeps them true to the land.
	var card := _sub(n, Vector3(0, 1.22, 0))
	card.rotation.y = -n.rotation.y
	_k(card, Vector3.ZERO, Vector3(1.0, 0.035, 0.035), iron)
	_k(card, Vector3.ZERO, Vector3(0.035, 0.035, 1.0), iron)
	for i in 4:
		var a := i * PI * 0.5
		_k(card, Vector3(sin(a) * 0.56, 0.0, -cos(a) * 0.56), Vector3(0.12, 0.12, 0.03) if i % 2 == 0 else Vector3(0.03, 0.12, 0.12), red if i == 0 else brass)
	var spin := _sub(n, Vector3(0, 1.72, 0))
	_k(spin, Vector3(0, 0, 0.05), Vector3(0.04, 0.04, 1.2), iron)
	_c(spin, Vector3(0, 0, 0.62), Vector3(0.14, 0.24, 0.05), iron, Vector3(90, 0, 0))
	_k(spin, Vector3(0, 0.02, -0.52), Vector3(0.025, 0.22, 0.2), iron)
	_b(spin, Vector3(0, 0.26, 0.0), Vector3(0.2, 0.36, 0.52), brass)
	_b(spin, Vector3(0, 0.4, 0.2), Vector3(0.15, 0.36, 0.2), brass, Vector3(20, 0, 0))
	_b(spin, Vector3(0, 0.58, 0.27), Vector3(0.17, 0.17, 0.2), brass)
	_c(spin, Vector3(0, 0.57, 0.36), Vector3(0.07, 0.14, 0.06), _mat("ember", EMBER, 0.5), Vector3(90, 0, 0))
	_b(spin, Vector3(0, 0.48, 0.34), Vector3(0.04, 0.1, 0.05), red)
	_eyes(spin, Vector3(0, 0.6, 0.31), 0.075, 0.035)
	for i in 4:
		_c(spin, Vector3(0, 0.3, -0.2), Vector3(0.05, 0.5 - i * 0.05, 0.16), brass, Vector3(-28.0 - i * 24.0, 0, 0))
	_d(spin, Vector3(0, 0.68, 0.26), Vector3(0.15, 0.05, 0.15), _mat("gold", Color("#E8C352"), 0.3))
	for i in 5:
		var a := i * TAU / 5.0
		_c(spin, Vector3(sin(a) * 0.06, 0.7, 0.26 + cos(a) * 0.06), Vector3(0.04, 0.08, 0.04), _mat("gold", Color("#E8C352"), 0.3))
	# Stuck north-north-west until he is knocked round; free and wandering once his quest is done.
	_cock_at = -PI * 0.125 - n.rotation.y
	_cock_to = _cock_at
	spin.rotation.y = _cock_at
	parts["spin"] = spin


## A grey heron in a flat cap on one leg, with a rod out over the edge and a very long line.
func _geoff(n: Node3D, parts: Dictionary) -> void:
	var grey: Variant = _mat("heron", HERON, 0.95)
	var pale: Variant = _mat("bone", BONE)
	var leg: Variant = _mat("ember", EMBER, 0.5)
	var ink: Variant = _mat("ink", INK, 0.4)
	_k(n, Vector3(0.06, 0.4, 0), Vector3(0.035, 0.8, 0.035), leg)
	_k(n, Vector3(0.06, 0.02, 0.07), Vector3(0.16, 0.03, 0.2), leg)
	_k(n, Vector3(-0.08, 0.7, 0.05), Vector3(0.035, 0.3, 0.035), leg, Vector3(40, 0, 0))
	var body := _sub(n, Vector3(0, 0.95, 0))
	_b(body, Vector3.ZERO, Vector3(0.34, 0.42, 0.74), grey, Vector3(-18, 0, 0))
	_b(body, Vector3(0, -0.02, 0.12), Vector3(0.26, 0.36, 0.4), pale, Vector3(-18, 0, 0))
	for s in [-1.0, 1.0]:
		_b(body, Vector3(s * 0.16, 0.02, -0.08), Vector3(0.08, 0.3, 0.66), _mat("heron_wing", HERON.darkened(0.25), 0.95), Vector3(-24, 0, 0))
	_c(body, Vector3(0, -0.02, -0.3), Vector3(0.2, 0.36, 0.06), ink, Vector3(-120, 0, 0))
	var neck := _sub(body, Vector3(0, 0.14, 0.3))
	_put("thin", neck, Vector3(0, 0.2, 0.05), Vector3(0.1, 0.44, 0.1), pale, Vector3(14, 0, 0))
	_put("thin", neck, Vector3(0, 0.52, 0.06), Vector3(0.085, 0.3, 0.085), pale, Vector3(-12, 0, 0))
	var head := _sub(neck, Vector3(0, 0.7, 0.07))
	_b(head, Vector3.ZERO, Vector3(0.16, 0.15, 0.24), pale)
	_c(head, Vector3(0, -0.01, 0.1), Vector3(0.06, 0.42, 0.05), leg, Vector3(96, 0, 0))
	_k(head, Vector3(0, 0.03, -0.02), Vector3(0.165, 0.03, 0.2), ink)
	_c(head, Vector3(0, 0.03, -0.1), Vector3(0.03, 0.3, 0.03), ink, Vector3(-110, 0, 0))
	_eyes(head, Vector3(0, 0.02, 0.07), 0.075, 0.03)
	_d(head, Vector3(0, 0.09, -0.01), Vector3(0.24, 0.05, 0.28), _mat("tweed", TWEED, 1.0))
	_k(head, Vector3(0, 0.075, 0.15), Vector3(0.18, 0.02, 0.12), _mat("tweed", TWEED, 1.0), Vector3(8, 0, 0))
	# The rod goes out past the edge; the line goes down to the water, a long way.
	var rod := _sub(n, Vector3(0.2, 0.95, 0.1))
	rod.rotation_degrees = Vector3(-24, 6, 0)
	_k(rod, Vector3(0, 0, 1.5), Vector3(0.03, 0.03, 3.0), _mat("timber", TIMBER, 0.9))
	_d(rod, Vector3(0.03, 0, 0.3), Vector3(0.1, 0.05, 0.1), _mat("brass", BRASS, 0.35), Vector3(0, 0, 90))
	var line := _sub(rod, Vector3(0, 0, 3.0))
	line.rotation_degrees = Vector3(24, 0, 0)
	_k(line, Vector3(0, -7.4, 0), Vector3(0.014, 14.8, 0.014), pale)
	_b(line, Vector3(0, -14.6, 0), Vector3(0.12, 0.16, 0.12), _mat("red", RED, 0.8))
	parts["neck"] = neck
	parts["head"] = head
	parts["line"] = line


## A cast-iron kettle with a face, on the boil on a low table, with cups set out: six of them once all are asked.
func _whistle(n: Node3D, parts: Dictionary) -> void:
	var iron: Variant = _mat("iron", IRON, 0.6)
	var timber: Variant = _mat("timber", TIMBER, 0.9)
	var bone: Variant = _mat("bone", BONE)
	_k(n, Vector3(0, 0.3, 0), Vector3(1.5, 0.07, 0.95), timber)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_k(n, Vector3(sx * 0.66, 0.14, sz * 0.4), Vector3(0.08, 0.28, 0.08), timber)
	_k(n, Vector3(0, 0.34, 0), Vector3(0.7, 0.02, 0.6), _mat("red", RED, 0.8))
	_d(n, Vector3(0, 0.37, 0), Vector3(0.46, 0.05, 0.46), _mat("glow", EMBER, 0.6, 1.4))
	var pot := _sub(n, Vector3(0, 0.64, 0))
	_b(pot, Vector3.ZERO, Vector3(0.64, 0.52, 0.64), iron)
	_d(pot, Vector3(0, -0.23, 0), Vector3(0.4, 0.06, 0.4), iron)
	_put("thin", pot, Vector3(0.36, 0.06, 0), Vector3(0.12, 0.34, 0.12), iron, Vector3(0, 0, -52))
	for s in [-1.0, 1.0]:
		_k(pot, Vector3(0, 0.36, s * 0.21), Vector3(0.04, 0.32, 0.04), iron, Vector3(-s * 22.0, 0, 0))
		_b(pot, Vector3(s * 0.12, 0.06, 0.27), Vector3(0.11, 0.13, 0.06), bone)
		_b(pot, Vector3(s * 0.12, 0.05, 0.3), Vector3(0.05, 0.06, 0.03), _mat("ink", INK, 0.4))
		_b(pot, Vector3(s * 0.2, -0.05, 0.26), Vector3(0.1, 0.06, 0.04), _mat("cheek", Color("#D98A8A"), 0.9))
	_k(pot, Vector3(0, 0.5, 0), Vector3(0.06, 0.05, 0.34), _mat("straw", STRAW, 1.0))
	_k(pot, Vector3(0, -0.07, 0.31), Vector3(0.12, 0.02, 0.02), _mat("red", RED, 0.8))
	var lid := _sub(pot, Vector3(0, 0.25, 0))
	_d(lid, Vector3.ZERO, Vector3(0.34, 0.05, 0.34), iron)
	_b(lid, Vector3(0, 0.06, 0), Vector3(0.09, 0.09, 0.09), _mat("brass", BRASS, 0.35))
	var cups := 6 if Quests.cond("quest:high_table") else 2
	for i in cups:
		var at := Vector3(-0.6 + (i % 3) * 0.2, 0.37, 0.3 if i < 3 else -0.28)
		_d(n, at, Vector3(0.11, 0.08, 0.11), bone)
		_d(n, at + Vector3(0, 0.035, 0), Vector3(0.085, 0.02, 0.085), _mat("tea", Color("#7A4A2A"), 0.3))
	var steam: Array = []
	for i in 3:
		steam.append(_b(n, Vector3(0.55, 0.9, 0), Vector3.ONE * 0.1, _mat("steam", STEAM, 1.0, 0.4)))
	parts["lid"] = lid
	parts["pot"] = pot
	parts["steam"] = steam


func _process(delta: float) -> void:
	if ow == null or not (ow.get("hero_pos") is Vector3):
		return
	_t += delta
	var hero: Vector3 = ow.hero_pos
	for id: String in _live.keys():
		var p: Dictionary = _live[id]
		var n: Variant = p.n
		if not (n is Node3D and is_instance_valid(n)):
			_live.erase(id)
			continue
		if (n as Node3D).global_position.distance_squared_to(hero) < 70.0 * 70.0:
			_move(id, p, delta)
	var mover: Variant = ow.get("mover")
	if mover != null:
		tick(hero, bool(mover.on_top()))


## What moves on each of them. Small and slow: they have been up here a long time.
func _move(id: String, p: Dictionary, delta: float) -> void:
	match id:
		"brenda":
			var peck := maxf(sin(_t * 1.3), 0.0)
			peck = pow(peck, 12.0) * absf(sin(_t * 11.0))
			(p.head as Node3D).rotation.x = peck * 0.9
			(p.head as Node3D).rotation.y = sin(_t * 0.7) * 0.5
			(p.body as Node3D).scale.y = 1.0 + sin(_t * 2.1) * 0.025
		"hoots":
			# An owl's head goes a long way round, then waits.
			(p.head as Node3D).rotation.y = clampf(sin(_t * 0.45) * 2.6, -1.5, 1.5)
			(p.head as Node3D).rotation.z = sin(_t * 0.31) * 0.12
			(p.body as Node3D).scale.y = 1.0 + sin(_t * 1.6) * 0.02
		"gary":
			(p.head as Node3D).rotation.y = sin(_t * 0.25) * 0.35
			var d: MeshInstance3D = p.drip
			var f := fmod(_t, 2.6) / 2.6
			d.visible = f > 0.55
			d.position.y = 0.84 - maxf(f - 0.7, 0.0) * 9.0
		"cock":
			var spin: Node3D = p.spin
			if Quests.cond("quest:high_cock"):
				_cock_to += delta * (0.5 + sin(_t * 0.37) * 0.9)
			_cock_at = lerpf(_cock_at, _cock_to, clampf(delta * 3.0, 0.0, 1.0))
			# Stuck: he strains at it and gets nowhere.
			spin.rotation.y = _cock_at + (sin(_t * 9.0) * 0.02 if absf(_cock_to - _cock_at) < 0.02 else 0.0)
		"geoff":
			(p.neck as Node3D).rotation.x = sin(_t * 0.5) * 0.06
			(p.head as Node3D).rotation.y = sin(_t * 0.33) * 0.4
			(p.line as Node3D).rotation.z = sin(_t * 0.8) * 0.02
			(p.line as Node3D).position.y = sin(_t * 1.7) * 0.03
		"whistle":
			(p.lid as Node3D).position.y = 0.25 + absf(sin(_t * 13.0)) * 0.018
			(p.lid as Node3D).rotation.z = sin(_t * 17.0) * 0.04
			(p.pot as Node3D).scale.y = 1.0 + sin(_t * 2.4) * 0.02
			var steam: Array = p.steam
			for i in steam.size():
				var f := fmod(_t * 0.5 + i / 3.0, 1.0)
				var s: MeshInstance3D = steam[i]
				s.position = Vector3(0.52 + f * 0.12 + sin((_t + i) * 2.0) * 0.04 * f, 0.92 + f * 0.9, sin((_t + i * 2.0) * 1.3) * 0.06 * f)
				s.scale = Vector3.ONE * (0.07 + f * 0.16) * (1.0 - f * f)


func _waits(quest: String, feat: String) -> bool:
	return Quests.QUESTS.has(quest) and Quests.active(quest) and str(Quests.step(quest).get("feat", "")) == feat


func _done(feat: String) -> void:
	var had: Array = Run.data.get("feats", [])
	if not had.has(feat):
		had.append(feat)
	Run.data["feats"] = had
	Quests.step_event("feat", feat)
	Run.save()


## The two feats, from where the hero's feet are and whether a ledge holds them (called each frame; the robot calls it too).
func tick(hero: Vector3, held: bool) -> void:
	if _waits("high_brenda", "brenda_drop"):
		var nest := Vector3(Land.PROVE.x + NEST.x, Land.PROVE_Y + NEST.y, Land.PROVE.y + NEST.z)
		if absf(hero.x - nest.x) < NEST_HALF and absf(hero.z - nest.z) < NEST_HALF and hero.y > nest.y - 0.4:
			_armed = true
		elif _armed and held and hero.y < nest.y - 1.0:
			_armed = false
			Run.captions.append("Sensei Brenda, from above: \"You stopped for a think. Back up.\"")
		elif _armed and not held and hero.y <= ow.walk_y(hero.x, hero.z) + 0.3:
			_armed = false
			_done("brenda_drop")
	if _waits("high_cock", "cock_spin"):
		var at := spot("cock")
		var near := Vector2(hero.x - at.x, hero.z - at.z).length() < COCK_NEAR
		if near and not _cock_up and hero.y > at.y + COCK_UP:
			_cock_up = true
			_cock_n += 1
			_cock_to += PI * 0.5 + 0.25
			if _cock_n >= COCK_TURNS:
				_cock_n = 0
				_done("cock_spin")
			else:
				Run.captions.append(["The Royal Weathercock: \"East! I had forgotten east.\"", "The Royal Weathercock: \"South. Oh, I do not care for south.\""][_cock_n - 1])
		elif _cock_up and hero.y < at.y + 0.3:
			_cock_up = false

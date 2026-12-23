extends RefCounted
## The Ashgrave's halls drawn as a castle's: timber frames over stone feet, paper screens, crested hangings, board floors,
## paper lanterns. Desktop tier in the cel look only (Kit.dressed); world.gd loads it from the land add-on, which this
## folder is, and draws its plain shapes without it. Only what is seen changes: where the hero can walk is world.gd's.

const Spots := preload("res://scripts/overworld_spots.gd")
const Dress := preload("res://scripts/overworld_dress.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Look := preload("res://scripts/look.gd")

const BAY := 2.3  # about how far apart the wall posts stand
## A floor's own colours: plaster, timber, stone, the boards underfoot, cloth, and what fills its wall bays in turn
## (s paper screen, p plaster, w planks, b hanging cloth).
const TIERS := {
	1: {"wall": Color("#8E93A8"), "wood": Color("#3B3240"), "stone": Color("#66718F"), "floor": Color("#76738A"), "cloth": Color("#A93A33"), "bays": "psbs"},
	2: {"wall": Color("#6E8C8E"), "wood": Color("#27383F"), "stone": Color("#4B6A70"), "floor": Color("#587078"), "cloth": Color("#2F6A6B"), "bays": "pwwb"},
	3: {"wall": Color("#7C6A6C"), "wood": Color("#2B2029"), "stone": Color("#574B58"), "floor": Color("#655B68"), "cloth": Color("#B0762F"), "bays": "wpwb"},
	4: {"wall": Color("#A7AFC8"), "wood": Color("#7F3135"), "stone": Color("#7683A3"), "floor": Color("#8A90AA"), "cloth": Color("#34406B"), "bays": "p"},
	5: {"wall": Color("#6B2F36"), "wood": Color("#1A1723"), "stone": Color("#443E50"), "floor": Color("#5C4F5C"), "cloth": Color("#B8893F"), "post": Color("#8C2F30"), "light": Color("#FFB347"), "bays": "sbpb"},
}


static func _new() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector3Array()]


static func _show(parent: Node3D, o: Array) -> void:
	if (o[0] as PackedVector3Array).is_empty():
		return
	Dress._props["hall"] = o
	Spots.add(parent, [["hall", Transform3D.IDENTITY]])
	Dress._props.erase("hall")


## Adds the shapes of `from`, made along x with the room toward +z, at `at`.
static func _put(o: Array, from: Array, at: Transform3D) -> void:
	var turn := Transform3D(at.basis, Vector3.ZERO)
	o[0].append_array(at * (from[0] as PackedVector3Array))
	o[1].append_array(turn * (from[1] as PackedVector3Array))
	o[2].append_array(from[2])
	o[3].append_array(turn * (from[3] as PackedVector3Array))


## Everything that stands still in world `w`. `spans` are its walls: [room, edge, from, to] as _wall_layout found them.
static func build(w: Node3D, spans: Array) -> void:
	var c: Dictionary = TIERS[int(w.tier)]
	var open: bool = w.theme.special == "open"
	var high: float = w.theme.wall
	for i in w.rects.size():
		var r: Rect2 = w.rects[i]
		_floor(w, r, i, c.floor)
		var o := _new()
		for s in spans:
			if s[0] == r:
				var fp: Rect2 = w._wall_piece(r, s[1], s[2], s[3])
				var at := Vector2.ZERO
				var x := Vector3.RIGHT
				match int(s[1]):  # the end the wall starts from, seen from inside, so that the room is at +z
					0: at = Vector2(fp.position.x, r.position.y)
					1:
						at = Vector2(fp.end.x, r.end.y)
						x = Vector3.LEFT
					2:
						at = Vector2(r.position.x, fp.end.y)
						x = Vector3.FORWARD
					3:
						at = Vector2(r.end.x, fp.position.y)
						x = Vector3.BACK
				var length := fp.size.x if s[1] < 2 else fp.size.y
				var thick := fp.size.y if s[1] < 2 else fp.size.x
				var part := _new()
				if open:
					_rail(part, length, thick, high, c)
				else:
					_wall(part, length, thick, high, c, i)
				_put(o, part, Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3(at.x, 0, at.y)))
		_show(w, o)
	if not open:
		for room in [w.COLUMNS.slice(0, 4), w.COLUMNS.slice(4)]:
			var o := _new()
			for p: Vector3 in room:
				_column(o, p, high, c)
			for k in 2:  # tie beams across the hall, a lantern under each end
				var a: Vector3 = room[k * 2]
				var b: Vector3 = room[k * 2 + 1]
				Spots._block(o, Vector3(0, high - 0.45, a.z), Vector3(b.x - a.x, 0.34, 0.3), c.wood)
				for x: float in [a.x * 0.45, b.x * 0.45]:
					Spots._lantern(o, Vector3(x, high - 0.6, a.z), 0.24)
			_show(w, o)
	if w.theme.special == "throne":
		_throne(w, c)


## Boards laid lengthwise with a dark line between them, over world.gd's own slab.
static func _floor(w: Node3D, r: Rect2, i: int, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var along := 1 if r.size.y > r.size.x else 0  # the boards run the longer way
	var rows := int(ceil(r.size[1 - along] / 0.62))
	var wide := r.size[1 - along] / rows
	for row in rows:
		var from := 0.0
		var k := 0
		while from < r.size[along] - 0.01:
			var to := minf(from + (1.3 + 1.7 * _luck(row, 0, i) if k == 0 else 3.0), r.size[along])
			if r.size[along] - to < 0.5:
				to = r.size[along]
			st.set_color(col * (0.93 + 0.12 * _luck(row, k + 1, i)))
			var a := Vector2.ZERO
			var b := Vector2.ZERO
			a[along] = from + 0.012
			b[along] = to - 0.012
			a[1 - along] = row * wide + 0.012
			b[1 - along] = (row + 1) * wide - 0.012
			a += r.position
			b += r.position
			var y := i * -0.003
			for p in [a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)]:
				st.add_vertex(Vector3(p.x, y, p.y))
			from = to
			k += 1
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Kit.baked_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(mi)


static func _luck(a: int, b: int, c: int) -> float:
	return fposmod(sin(a * 12.99 + b * 78.23 + c * 37.7) * 43758.5, 1.0)


static func _wall(o: Array, length: float, thick: float, high: float, c: Dictionary, room: int) -> void:
	var mid := length * 0.5
	var lit := (c.stone as Color).lerp(Color.WHITE, 0.16)
	Spots._block(o, Vector3(mid, high * 0.5, -thick * 0.5 - 0.02), Vector3(length, high, thick - 0.04), c.wall, Vector3.ZERO, c.wood, 0.01)
	Spots._block(o, Vector3(mid, 0.32, 0.0), Vector3(length, 0.64, 0.16), c.stone, Vector3.ZERO, lit, 0.04)
	for b in [[0.72, 0.16, 0.2], [3.2, 0.2, 0.18], [high - 0.16, 0.32, 0.26]]:
		Spots._block(o, Vector3(mid, b[0], 0.0), Vector3(length, b[1], b[2]), c.wood, Vector3.ZERO, Color(0, 0, 0, 0), 0.03)
	var n := maxi(1, int(round(length / BAY)))
	var wide := length / n
	for i in n + 1:
		var x := clampf(i * wide, 0.13, maxf(length - 0.13, 0.13))
		Spots._block(o, Vector3(x, high * 0.5, 0.02), Vector3(0.26, high, 0.24), c.wood, Vector3.ZERO, Color(0, 0, 0, 0), 0.03)
	if wide < 1.2:
		return
	var in_w := wide - 0.26
	for i in n:
		var x := (i + 0.5) * wide
		match String(c.bays)[(i + room) % String(c.bays).length()]:
			"s":
				# A paper screen lit from behind, in its lattice.
				Spots._block(o, Vector3(x, 1.95, 0.0), Vector3(in_w, 2.3, 0.05), Color("#E2C48E"), Vector3.ZERO, Color(0, 0, 0, 0), 0.01)
				for k in 3:
					Spots._block(o, Vector3(x + in_w * (k - 1) * 0.25, 1.95, 0.035), Vector3(0.045, 2.3, 0.04), c.wood, Vector3.ZERO, Color(0, 0, 0, 0), 0.01)
				for k in 4:
					Spots._block(o, Vector3(x, 1.25 + k * 0.5, 0.035), Vector3(in_w, 0.045, 0.04), c.wood, Vector3.ZERO, Color(0, 0, 0, 0), 0.01)
			"w":
				var tone := (c.wood as Color).lerp(c.wall, 0.45)
				var many := int(round(in_w / 0.42))
				for k in many:
					Spots._block(o, Vector3(x + in_w * ((k + 0.5) / many - 0.5), 1.95, 0.0), Vector3(in_w / many - 0.025, 2.34, 0.07), tone * (0.92 + 0.14 * _luck(k, i, room)), Vector3.ZERO, Color(0, 0, 0, 0), 0.02)
			"b":
				_hanging(o, Vector3(x, 3.02, 0.1), minf(in_w * 0.62, 1.1), 1.95, c.cloth)


## A long cloth on a rod, its foot in two tails, with a plain ring and bar for a crest.
static func _hanging(o: Array, at: Vector3, w: float, h: float, col: Color) -> void:
	Spots._bar(o, [at + Vector3(-w * 0.6, 0, 0.02), at + Vector3(w * 0.6, 0, 0.02)], 0.035, 0.035, Spots.BRASS)
	var steps := 7
	for i in steps:
		var y0 := -h * i / steps
		var y1 := -h * (i + 1) / steps
		var a := at + Vector3(0, y0, 0.03 * sin(i * 1.1))
		var b := at + Vector3(0, y1, 0.03 * sin((i + 1) * 1.1))
		var half := Vector3(w * 0.5, 0, 0)
		Spots._quad(o, a - half, a + half, b + half, b - half, Vector3.BACK, col if i < steps - 1 else col * 0.8, a - Vector3(0, 0, 1))
	Spots._disc(o, at + Vector3(0, -h * 0.4, 0.05), w * 0.3, 0.015, Spots.PAPER, Vector3.ZERO, w * 0.2)
	Spots._block(o, at + Vector3(0, -h * 0.4, 0.06), Vector3(w * 0.66, w * 0.09, 0.02), Spots.PAPER, Vector3.ZERO, Color(0, 0, 0, 0), 0.005)


## The open floor's edge: a stone kerb and a lacquered rail.
static func _rail(o: Array, length: float, thick: float, high: float, c: Dictionary) -> void:
	var mid := length * 0.5
	var z := -minf(thick * 0.5, 0.2)
	Spots._block(o, Vector3(mid, 0.14, -thick * 0.5), Vector3(length, 0.3, thick), c.stone, Vector3.ZERO, (c.stone as Color).lerp(Color.WHITE, 0.2), 0.05)
	var n := maxi(1, int(round(length / 1.6)))
	for i in n + 1:
		var x := clampf(i * length / n, 0.1, maxf(length - 0.1, 0.1))
		Spots._block(o, Vector3(x, high * 0.5 + 0.1, z), Vector3(0.17, high, 0.17), c.wood)
		Spots._rings(o, Vector3(x, high + 0.1, z), [[0.12, 0.12, 0.0], [0.12, 0.12, 0.05], [0.07, 0.07, 0.08], [0.13, 0.13, 0.15], [0.12, 0.12, 0.23], [0.0, 0.0, 0.28]], 8, [Spots.BRASS])
	for y: float in [0.52, high - 0.06]:
		Spots._block(o, Vector3(mid, y, z), Vector3(length, 0.1, 0.11), c.wood, Vector3.ZERO, Color(0, 0, 0, 0), 0.03)


static func _column(o: Array, at: Vector3, high: float, c: Dictionary) -> void:
	var stone: Color = c.stone
	Spots._rings(o, at, [[0.58, 0.58, -0.02], [0.56, 0.56, 0.14], [0.44, 0.44, 0.26], [0.0, 0.0, 0.28]], 14, [stone, stone.lerp(Color.WHITE, 0.2)])
	Spots._rings(o, at, [[0.34, 0.34, 0.26], [0.33, 0.33, high - 0.7]], 14, [c.get("post", (c.wood as Color).lerp(c.cloth, 0.35))])
	for y: float in [0.3, high - 1.0]:
		Spots._rings(o, at, [[0.37, 0.37, y], [0.37, 0.37, y + 0.14]], 14, [Spots.BRASS])
	Spots._belt(o, at + Vector3(0, 2.5, 0), 0.38, 0.38, 4)
	for k in 2:  # the bracket under the beams
		var s := 0.95 + 0.5 * k
		for turn in 2:
			Spots._block(o, at + Vector3(0, high - 0.62 + k * 0.25, 0), Vector3(s if turn == 0 else 0.3, 0.22, 0.3 if turn == 0 else s), c.wood)


## A standing lamp: a paper shade in a wooden frame. world.gd puts the light at its head.
static func lamp(w: Node3D, at: Vector3) -> void:
	var c: Dictionary = TIERS[int(w.tier)]
	var o := _new()
	Spots._block(o, Vector3(0, 0.07, 0), Vector3(0.5, 0.14, 0.5), c.stone)
	Spots._block(o, Vector3(0, 0.75, 0), Vector3(0.12, 1.3, 0.12), c.wood)
	for y: float in [1.42, 2.12]:
		Spots._block(o, Vector3(0, y, 0), Vector3(0.46, 0.07, 0.46), c.wood)
	for x: float in [-0.19, 0.19]:
		for z: float in [-0.19, 0.19]:
			Spots._block(o, Vector3(x, 1.77, z), Vector3(0.05, 0.7, 0.05), c.wood)
	Spots._rings(o, Vector3.ZERO, [[0.0, 0.0, 2.14], [0.46, 0.46, 2.16], [0.45, 0.45, 2.22], [0.2, 0.2, 2.34], [0.06, 0.06, 2.4], [0.0, 0.0, 2.42]], 14, [c.wood])
	var part := _new()
	_put(part, o, Transform3D(Basis.IDENTITY, at))
	_show(w, part)
	var shade := BoxMesh.new()
	shade.size = Vector3(0.34, 0.64, 0.34)
	w._mesh(shade, at + Vector3(0, 1.77, 0), w._glow_mat(c.get("light", w.theme.light), 1.6))


## A doorway under the drawn gate of the roads.
static func gate(w: Node3D, g: Node3D) -> void:
	Spots.add(g, [["gate_torii", Transform3D.IDENTITY]])


## The fire, the chest and the relic's stand; false for a thing drawn as it always was.
static func thing(w: Node3D, kind: String, n: Node3D) -> bool:
	var c: Dictionary = TIERS[int(w.tier)]
	var o := _new()
	match kind:
		"brazier":
			for i in 3:
				var a := TAU * i / 3.0
				Spots._bar(o, [Vector3(cos(a) * 0.5, 0, sin(a) * 0.5), Vector3(cos(a) * 0.24, 0.6, sin(a) * 0.24), Vector3(cos(a) * 0.46, 1.1, sin(a) * 0.46)], 0.05, 0.04, Spots.DARK)
			Spots._rings(o, Vector3.ZERO, [[0.0, 0.0, 0.6], [0.3, 0.3, 0.64], [0.5, 0.5, 0.9], [0.52, 0.52, 1.02], [0.44, 0.44, 1.0], [0.0, 0.0, 0.92]], 14, [Spots.DARK, Spots.DARK, Spots.BRASS, Spots.DARK])
			Spots.fire(n, Vector3(0, 0.95, 0), 0.75)
		"chest":
			Spots._block(o, Vector3(0, 0.32, 0), Vector3(1.1, 0.56, 0.7), Color("#7A2F31"))
			Spots._block(o, Vector3(0, 0.7, 0), Vector3(1.18, 0.24, 0.78), Color("#93393A"), Vector3.ZERO, Color(0, 0, 0, 0), 0.1)
			for x: float in [-0.4, 0.4]:
				Spots._block(o, Vector3(x, 0.44, 0), Vector3(0.1, 0.8, 0.82), Spots.BRASS)
			for z: float in [-0.4, 0.4]:
				Spots._disc(o, Vector3(0, 0.56, z), 0.13, 0.03 * signf(z), Spots.BRASS)
			for x: float in [-0.45, 0.45]:
				Spots._block(o, Vector3(x, 0.04, 0), Vector3(0.14, 0.1, 0.72), Spots.DARK)
		"relic":
			Spots._rings(o, Vector3.ZERO, [[0.5, 0.5, 0.0], [0.48, 0.48, 0.12], [0.26, 0.26, 0.24], [0.24, 0.24, 0.66], [0.42, 0.42, 0.8], [0.42, 0.42, 0.88], [0.0, 0.0, 0.88]], 14, [c.stone])
			Spots._belt(o, Vector3(0, 0.6, 0), 0.3, 0.3, 4)
			var orb := SphereMesh.new()
			orb.radius = 0.2
			orb.height = 0.4
			w._mesh(orb, Vector3(0, 1.12, 0), Kit.mat("jade_light", Spots.JADE, 0.5, 2.0), n)
		_:
			return false
	_show(n, o)
	return true


## The last hall's seat on its dais before a gold screen, and the pyre in an iron bowl.
static func _throne(w: Node3D, c: Dictionary) -> void:
	var o := _new()
	var at := Vector3(4.2, 0, -43.6)
	Spots._block(o, at + Vector3(0, 0.15, 0.1), Vector3(4.2, 0.3, 2.6), c.wood, Vector3.ZERO, Color("#8F8064"))
	Spots._block(o, at + Vector3(0, 0.42, 0.1), Vector3(1.5, 0.26, 1.3), c.cloth, Vector3.ZERO, Color(0, 0, 0, 0), 0.12)
	Spots._block(o, at + Vector3(0, 1.05, -0.45), Vector3(1.5, 1.2, 0.2), Color("#93393A"), Vector3(-6, 0, 0), Color(0, 0, 0, 0), 0.08)
	for x: float in [-0.85, 0.85]:
		Spots._block(o, at + Vector3(x, 0.72, 0.1), Vector3(0.16, 0.86, 1.3), c.wood)
	for i in 4:
		Spots._block(o, at + Vector3(-1.65 + i * 1.1, 1.75, -0.98 + 0.12 * (i % 2)), Vector3(1.12, 2.9, 0.08), Color("#B8893F"), Vector3(0, 12 if i % 2 == 0 else -12, 0), c.wood, 0.02)
	Spots._disc(o, at + Vector3(0, 2.3, -0.82), 0.75, 0.03, Color("#D23A2A"))
	Spots._rings(o, Vector3(-4.2, 0, -43.5), [[0.9, 0.9, 0.0], [0.6, 0.6, 0.3], [1.2, 1.2, 0.75], [1.35, 1.35, 0.95], [1.1, 1.1, 0.9], [0.0, 0.0, 0.8]], 18, [Spots.DARK, Spots.DARK, Spots.DARK, Spots.BRASS, Spots.DARK])
	_show(w, o)
	Spots.fire(w, Vector3(-4.2, 0.8, -43.5), 2.1)
	var light := OmniLight3D.new()
	light.position = Vector3(-4.2, 3.0, -43)
	light.light_color = Color(1.0, 0.5, 0.15)
	light.light_energy = 5.0
	light.omni_range = 16.0
	w.add_child(light)

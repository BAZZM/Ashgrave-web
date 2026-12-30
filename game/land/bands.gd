extends RefCounted
## The named bands of the land (game/land/bands.json; docs/BANDS.md): three foes with a name, a camp under their own
## banner, things to say and a way of fighting together. Desktop tier only (this file is in the land's pack), so it costs
## the phone nothing. A band does not come for the hero: it stands at its camp and the player picks the fight (FIGHT).
##
## `build` stands a camp as its chunk is built (overworld_terrain.gd), `fight` turns the duel the player picked into the
## band's (overworld_duels.gd): the whole band whoever was asked, its names, its laws (any Tune.GROUP name) and its own
## set plays (Duel.laws.plays, duel_roles.gd). `Voice` rides in the duel and speaks; `Camp` dresses the members.
##
## Test aid: `--autoplay=gather --band=<id>` puts the hero at that camp and starts the fight; "BAND ..." lines say how it
## went. `--band-look=<id>` only stands the hero there, `--band-sign=<id>` looks at its board.

const Kit := preload("res://scripts/overworld_kit.gd")
const Brush := preload("res://scripts/brush.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const Mats := preload("res://scripts/mats.gd")

const DATA := "res://land/bands.json"
const WOOD := Color("#4A3524")
const INK := Color("#0D0F1A")
const PAPER := Color("#EFE7D2")
## Where the three stand before their banner (the camp's own axes: +z is its front).
const SEATS := [Vector3(0, 0, 3.0), Vector3(-3.0, 0, 1.7), Vector3(3.0, 0, 1.7)]

static var _data := {}
static var _test := false


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


static func member_id(bid: String, i: int) -> String:
	return "band_%s_%d" % [bid, i]


## The camps whose banner stands in this chunk.
const CLEAR := 22.0  # metres round a camp where no wild foe is put


static func build(ow: Node3D, chunk: Dictionary, rect: Rect2) -> void:
	if not _test:
		_test = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--sworn-at="):  # `--autoplay=gather --sworn-at=x,z,level[,show]`
				ow.add_child(SwornTrial.new(ow, a.get_slice("=", 1).split(",")))
			if a.begins_with("--band=") or a.begins_with("--band-look=") or a.begins_with("--band-sign="):
				var trial := Trial.new(ow, a.get_slice("=", 1), a.begins_with("--band="))
				trial.sign = a.begins_with("--band-sign=")
				ow.add_child(trial)
	var bands: Dictionary = data().bands
	for bid in bands:
		var b: Dictionary = bands[bid]
		var at := Vector2(float(b.at[0]), float(b.at[1]))
		if not rect.has_point(at) or Land.is_water(at.x, at.y):
			continue
		Land.booky["band"] = 3  # the calm of a band's members: they wait to be asked (Land.calm_level)
		var camp := Camp.new()
		camp.ow = ow
		camp.bid = bid
		camp.band = b
		camp.position = Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
		camp.rotation.y = float(b.get("turn", 0.0))
		chunk.root.add_child(camp)
		chunk.obstacles.append(Vector3(at.x, at.y, 0.5))
		# Nobody wild lives on a band's doorstep: a pack that close joined every fight at the camp from behind.
		for j in range((chunk.ents as Array).size() - 1, -1, -1):
			var w: Dictionary = chunk.ents[j]
			if w.get("type") == "foe" and w.get("kind") == "wild" and not w.has("band") and w.get("node") == null \
					and Vector2(w.pos.x - at.x, w.pos.z - at.y).length() < CLEAR:
				chunk.ents.remove_at(j)
		for i in (b.who as Array).size():
			var who: Dictionary = b.who[i]
			var id := member_id(bid, i)
			if not Run.respawn_due(id):
				continue
			var p: Vector3 = camp.position + (SEATS[i] as Vector3).rotated(Vector3.UP, camp.rotation.y)
			p.y = Land.walk_height(p.x, p.z)
			var f: Dictionary = Land.FOES[who.foe]
			var e := {"id": id, "type": "foe", "kind": "wild", "wild": who.foe, "biome": "band", "region": b.region, "band": bid, "seat": i,
				"pos": p, "home": p, "label": "%s  Lv %d" % [who.name, f.level], "height": 2.2 * float(f.scale), "node": null}
			chunk.ents.append(e)
			camp.members.append(e)
		var stash := "band_%s_stash" % bid
		if not Run.data.ow_opened.has(stash):
			var sp: Vector3 = camp.position + Vector3(1.6, 0, -1.4).rotated(Vector3.UP, camp.rotation.y)
			sp.y = Land.walk_height(sp.x, sp.z)
			ow.terrain.add_chest(chunk, stash, sp, camp.rotation.y, int(b.stash))


## The player picked a fight with `e` of a band: the whole band is in it, as itself.
static func fight(ow: Node3D, e: Dictionary, group: Array, foes: Array) -> void:
	var bid: String = e.band
	var b: Dictionary = data().bands[bid]
	var all: Array = ow.ents.filter(func(o): return o.get("band", "") == bid and o.node != null)
	all.sort_custom(func(x, y): return int(x.seat) < int(y.seat))
	group.clear()
	foes.clear()
	for g in all:
		(g.node as FighterVisual).set_walk(0.0)
		var who: Dictionary = b.who[int(g.seat)]
		var def := EnemyDef.make_wild(g.wild)
		def.display_name = who.name
		def.max_hp *= float(b.get("tough", 1.0))
		group.append(g)
		foes.append({"node": g.node, "def": def, "role": who.role, "enc": {"id": g.id, "wild": g.wild, "biome": b.region}})
	var plays: Dictionary = (b.get("plays", {}) as Dictionary).duplicate()
	for key in b.get("also", []):
		plays[key] = Content.dict("groups", "plays")[key]
	var laws: Dictionary = (b.get("laws", {}) as Dictionary).duplicate()
	laws["plays"] = plays
	laws["band"] = bid
	var d: Duel = ow.duel
	d.laws = laws
	var voice := Voice.new()
	voice.d = d
	voice.bid = bid
	voice.band = b
	d.add_child(voice)


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return Kit._part(parent, m, pos, mat, rot)


static func _round(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 10
	m.rings = 1
	return Kit._part(parent, m, pos, mat, rot)


## Every box and round under `root` becomes one mesh on one material, its colours in its corners: a camp is one draw
## and a back flag is one, where each piece was its own (a band fight stood near the desktop's draw limit of 500).
static func fuse(root: Node3D, shadow := true) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var xf := mi.transform
		var up := mi.get_parent() as Node3D
		while up != null and up != root:
			xf = up.transform * xf
			up = up.get_parent() as Node3D
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var paint := (mi.material_override as StandardMaterial3D).albedo_color
		var turn := xf.basis.orthonormalized()
		for i in index:
			st.set_color(paint)
			st.set_normal(turn * normals[i])
			st.add_vertex(xf * verts[i])
		n += 1
		mi.free()
	if n == 0:
		return
	var all := MeshInstance3D.new()
	all.mesh = st.commit()
	all.material_override = Mats.std({"albedo_color": Color.WHITE, "roughness": 0.95, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true}, "band_paint")
	if not shadow:  # (a shadow is a draw in each of the sun's splits)
		all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(all)


static func _cloth(bid: String, b: Dictionary) -> Material:
	return Kit.mat("band_cloth_" + bid, Color(str(b.cloth)))


static func _mon(bid: String, b: Dictionary) -> Material:
	return Kit.mat("band_mon_" + bid, Color(str(b.mon)))


## A band's flag: a cloth `w` by `h` hung from its top middle at `top`, with its crest. The crest stands proud of the
## cloth on both faces.
static func flag(parent: Node3D, bid: String, b: Dictionary, top: Vector3, w: float, h: float) -> Node3D:
	var n := Node3D.new()
	n.position = top
	parent.add_child(n)
	var mon := _mon(bid, b)
	_box(n, Vector3(w, h, 0.02), Vector3(0, -h * 0.5, 0), _cloth(bid, b))
	_box(n, Vector3(w + 0.08, 0.04, 0.04), Vector3.ZERO, Kit.mat("band_wood", WOOD))
	var c := Vector3(0, -h * 0.36, 0)
	var u := w * 0.5
	var deep := 0.034
	match str(b.crest):
		"bars":
			for i in 3:
				_box(n, Vector3(u * 1.3, u * 0.24, deep), c + Vector3(0, (1 - i) * u * 0.5, 0), mon)
		"ring":
			_round(n, u * 0.72, deep, c, mon, Vector3(90, 0, 0))
			_round(n, u * 0.42, deep + 0.008, c, _cloth(bid, b), Vector3(90, 0, 0))
		"book":
			for s in [-1.0, 1.0]:
				_box(n, Vector3(u * 0.7, u * 0.95, deep), c + Vector3(s * u * 0.38, 0, 0), mon, Vector3(0, 0, s * -9.0))
		"fist":
			_box(n, Vector3(u * 0.9, u * 0.8, deep), c + Vector3(0, u * 0.25, 0), mon)
			_box(n, Vector3(u * 0.5, u * 0.8, deep), c + Vector3(0, -u * 0.55, 0), mon)
		"notes":
			for s in [-1.0, 1.0]:
				_round(n, u * 0.26, deep, c + Vector3(s * u * 0.4, -u * 0.4 + s * u * 0.1, 0), mon, Vector3(90, 0, 0))
				_box(n, Vector3(u * 0.1, u * 1.0, deep), c + Vector3(s * u * 0.4 + u * 0.21, u * 0.1 + s * u * 0.1, 0), mon)
			_box(n, Vector3(u * 0.95, u * 0.16, deep), c + Vector3(u * 0.21, u * 0.62, 0), mon, Vector3(0, 0, 14.0))
		"stripes":
			for i in 3:
				_box(n, Vector3(u * 1.7, u * 0.3, deep), c + Vector3(0, (1 - i) * u * 0.62, 0), mon, Vector3(0, 0, 38.0))
	return n


## A sworn party's captain on the land (groups.json `parties.sworn`): the flag on its back says who to go for first.
static func captain(chunk: Dictionary, e: Dictionary, row: Dictionary) -> void:
	var f := BackFlag.new()
	f.e = e
	f.bid = "sworn_" + str(row.region)
	f.row = row
	chunk.root.add_child(f)


class BackFlag extends Node3D:
	var e := {}
	var bid := ""
	var row := {}
	var _seen := false

	func _ready() -> void:
		top_level = true
		visible = false
		var Bands: GDScript = load("res://land/bands.gd")
		var k := float(Land.FOES[e.wild].scale)
		Bands._box(self, Vector3(0.04, 1.9 * k, 0.04), Vector3(0, 2.0 * k, 0.26 * k), Kit.mat("band_wood", Bands.WOOD))
		Bands.flag(self, bid, row, Vector3(0.24 * k, 2.92 * k, 0.26 * k), 0.42 * k, 0.9 * k).rotation.y = 0.5
		Bands.fuse(self, false)

	func _process(_delta: float) -> void:
		var v: Variant = e.get("node")
		if not is_instance_valid(v) or not (v as Node3D).is_inside_tree():
			visible = false
			_seen = false
			return
		if not _seen and Engine.get_process_frames() % 6 == 0:  # (a figure is hidden until it is dressed, as at a camp)
			var body := (v as Node3D).find_child("MJMerged", true, false) as MeshInstance3D
			_seen = (body != null and body.mesh != null and body.visible) or (v as Node3D).find_child("MJ*", true, false) == null
		visible = _seen
		if visible:
			global_transform = Transform3D(Basis(Vector3.UP, (v as Node3D).global_rotation.y), (v as Node3D).global_position)


## A camp: the band's tall banner, its sign and its prop; and, while it stands, the keeping of its members (their back
## flags, their turning to a visitor, the word they hail one with).
class Camp extends Node3D:
	var Bands: GDScript = load("res://land/bands.gd")
	var ow: Node3D
	var bid := ""
	var band := {}
	var members: Array = []
	var _flags := {}
	var _seen := {}
	var _hailed := false

	func _ready() -> void:
		var wood: Material = Kit.mat("band_wood", Bands.WOOD)
		Bands._box(self, Vector3(0.1, 4.6, 0.1), Vector3(0, 2.3, 0), wood)
		Bands.flag(self, bid, band, Vector3(0.48, 4.5, 0), 0.8, 2.9)
		Bands._box(self, Vector3(1.0, 0.07, 0.07), Vector3(0.42, 4.5, 0), wood)
		# The sign: a board on two posts, to the banner's right, turned a little to whoever comes up the front.
		var sign := Node3D.new()
		sign.position = Vector3(-2.6, 0, -0.6)
		sign.rotation.y = 0.35
		add_child(sign)
		for s in [-1.0, 1.0]:
			Bands._box(sign, Vector3(0.09, 1.7, 0.09), Vector3(s * 0.9, 0.85, 0), wood)
		Bands._box(sign, Vector3(2.1, 0.95, 0.06), Vector3(0, 1.35, 0.06), Kit.mat("band_paper", Bands.PAPER))
		var words := Label3D.new()
		words.text = str(band.sign)
		words.font = Brush.font()
		# 64, not 96: a face at 96 takes a 1024 sheet of video memory to itself (2 MB), at 64 a 512 one. Same size on the board.
		words.font_size = 64
		words.pixel_size = 0.00285
		# ...and never wider than the board: the longest line keeps a hand's width of paper each side.
		var widest := 0.0
		for line in words.text.split("\n"):
			widest = maxf(widest, words.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x)
		words.pixel_size = minf(words.pixel_size, 1.8 / maxf(widest, 1.0))
		words.outline_size = 0
		words.modulate = Bands.INK
		words.line_spacing = -5.3
		words.position = Vector3(0, 1.35, 0.1)
		sign.add_child(words)
		_prop(str(band.prop), wood)
		Bands.fuse(self)

	## What the band keeps by its banner.
	func _prop(kind: String, wood: Material) -> void:
		var cloth: Material = Bands._cloth(bid, band)
		var mon: Material = Bands._mon(bid, band)
		match kind:
			"mat":
				Bands._box(self, Vector3(1.7, 0.05, 1.0), Vector3(0, 0.03, 4.4), Kit.mat("band_straw", Color("#B79A5B")))
				Bands._box(self, Vector3(1.4, 0.06, 0.7), Vector3(0, 0.03, 4.4), cloth)
			"stage":
				Bands._box(self, Vector3(5.2, 0.3, 2.2), Vector3(0, 0.15, -1.4), wood)
				for s in [-1.0, 1.0]:
					Bands._box(self, Vector3(0.12, 3.0, 0.12), Vector3(s * 2.5, 1.8, -2.3), wood)
					Bands._box(self, Vector3(0.9, 2.5, 0.08), Vector3(s * 2.0, 1.75, -2.3), cloth)
				Bands._box(self, Vector3(5.2, 0.45, 0.1), Vector3(0, 3.1, -2.3), cloth)
				Bands._box(self, Vector3(5.3, 0.1, 0.14), Vector3(0, 3.35, -2.3), wood)
			"stools":
				for i in 3:
					var a := TAU * i / 3.0 + 0.5
					Bands._round(self, 0.26, 0.42, Vector3(2.9 + cos(a) * 0.9, 0.21, -0.2 + sin(a) * 0.9), wood)
				var tints := [cloth, mon, Kit.mat("band_wine", Color("#7C2A2C")), cloth]
				for i in 4:
					Bands._box(self, Vector3(0.44, 0.09, 0.32), Vector3(2.9, 0.05 + i * 0.09, -0.2), tints[i], Vector3(0, i * 23.0, 0))
			"brazier":
				Bands._round(self, 0.38, 0.8, Vector3(2.6, 0.4, 0.2), Kit.mat("band_iron", Color("#2A2C36"), 0.7))
				Bands._round(self, 0.3, 0.1, Vector3(2.6, 0.82, 0.2), Kit.mat("band_ember", Color("#FF7A2E"), 0.9, 1.6))
				for s in [-1.0, 1.0]:
					Bands._box(self, Vector3(0.07, 1.9, 0.07), Vector3(3.4 + s * 0.5, 0.9, -0.9), wood, Vector3(-14, 0, s * 9.0))
					Bands._box(self, Vector3(0.8, 0.5, 0.05), Vector3(3.4 + s * 0.62, 1.75, -1.1), cloth if s < 0.0 else mon, Vector3(-14, 0, s * 9.0))
			"stands":
				for i in 3:
					var x := 2.2 + i * 0.9
					Bands._box(self, Vector3(0.05, 1.25, 0.05), Vector3(x, 0.62, 0.3), wood)
					Bands._box(self, Vector3(0.5, 0.36, 0.04), Vector3(x, 1.3, 0.34), Kit.mat("band_paper", Bands.PAPER), Vector3(-28, 0, 0))
					Bands._box(self, Vector3(0.4, 0.05, 0.3), Vector3(x, 0.03, 0.3), wood)
			"barrier":
				for i in 4:
					var x := -1.6 + i * 2.3
					for k in 5:
						Bands._box(self, Vector3(0.14, 0.24, 0.14), Vector3(x, 0.12 + k * 0.24, 4.6), cloth if k % 2 == 0 else mon)
					if i < 3:
						Bands._box(self, Vector3(2.3, 0.05, 0.05), Vector3(x + 1.15, 1.0, 4.6), mon)
						Bands._box(self, Vector3(2.3, 0.05, 0.05), Vector3(x + 1.15, 0.6, 4.6), cloth)

	func _process(delta: float) -> void:
		var far: float = Vector2(ow.hero_pos.x - position.x, ow.hero_pos.z - position.z).length()
		var lead := {}
		for e in members:
			var flag: Node3D = _flags.get(e.id)
			if e.node == null or not is_instance_valid(e.node):
				if flag != null:
					flag.visible = false
				continue
			var v := e.node as Node3D
			if not _seen.has(e.id) and Engine.get_process_frames() % 6 == 0:
				# (a figure is hidden until it is dressed: mj_figure.gd; a figure of another kind has no such mesh and shows at once)
				var body := v.find_child("MJMerged", true, false) as MeshInstance3D
				if (body != null and body.mesh != null and body.visible) or v.find_child("MJ*", true, false) == null:
					_seen[e.id] = true
			if lead.is_empty() and _seen.has(e.id):
				lead = e
			if flag == null:
				# The flag on its back (a sashimono). Not a child of the figure, which hides what it did not dress itself:
				# it is the camp's, and goes where the figure goes, into the fight too.
				flag = Node3D.new()
				flag.top_level = true
				add_child(flag)
				_flags[e.id] = flag
				var k := float(Land.FOES[e.wild].scale)
				Bands._box(flag, Vector3(0.04, 1.9 * k, 0.04), Vector3(0, 2.0 * k, 0.26 * k), Kit.mat("band_wood", Bands.WOOD))
				Bands.flag(flag, bid, band, Vector3(0.24 * k, 2.92 * k, 0.26 * k), 0.42 * k, 0.9 * k).rotation.y = 0.5
				Bands.fuse(flag, false)
				v.rotation.y = rotation.y + PI
			flag.visible = _seen.has(e.id) or ow.duel != null
			flag.global_transform = Transform3D(Basis(Vector3.UP, v.global_rotation.y), v.global_position)
			if far < 14.0 and ow.duel == null:
				var to: Vector3 = ow.hero_pos - v.position
				v.rotation.y = lerp_angle(v.rotation.y, atan2(-to.x, -to.z), clampf(delta * 4.0, 0.0, 1.0))
		if far > 26.0:
			_hailed = false
		elif far < 11.0 and not _hailed and not lead.is_empty() and ow.duel == null:
			_hailed = true
			var lines: Array = (band.lines as Dictionary).get("hail", [])
			if not lines.is_empty():
				# On the land's own caption strip, with who says it.
				Run.captions.append("%s:  %s" % [str(band.who[int(lead.seat)].name), str(lines[randi() % lines.size()])])


## The band's voice in its fight: its name as the fight opens, and what its members say to what happens (the lines of
## bands.json), on a paper slip over whoever speaks. Also the band's own rule (`warn`) and what beating it pays.
class Voice extends Node:
	var Bands: GDScript = load("res://land/bands.gd")
	var d: Duel
	var bid := ""
	var band := {}
	var _slip: Slip
	var _opened := false
	var _ended := false
	var _quiet := 0.0
	var _last := ""
	var _play_n := 0
	var _mending := false
	var _broken := 0
	var _resting := false
	var _slain := 0
	var said := 0

	func _ready() -> void:
		d.beat_answered.connect(_answered)

	func _lines(key: String) -> Array:
		var v: Variant = (band.lines as Dictionary).get(key, [])
		return v if v is Array else [v]

	func _alive() -> Array:
		return d.foes.filter(func(f): return is_instance_valid(f.node) and not d.slain.any(func(s): return s.get("node") == f.node))

	func _named(who: String) -> Dictionary:
		for f in _alive():
			if (f.def as EnemyDef).display_name == who:
				return f
		return {}

	## One of `lines` on a slip over `row` (or over the member a line names). `must`: said whatever was said a moment ago.
	func say(lines: Array, row: Dictionary, must := false) -> void:
		if lines.is_empty() or _slip == null or (not must and (_quiet > 0.0 or randf() > 0.55)):
			return
		var pick: Variant = lines[randi() % lines.size()]
		if lines.size() > 1 and str(pick) == _last:
			pick = lines[(lines.find(pick) + 1) % lines.size()]
		_last = str(pick)
		if pick is Dictionary:
			row = _named(str(pick.by))
			pick = pick.say
		if row.is_empty() or not is_instance_valid(row.get("node")):
			var live := _alive()
			if live.is_empty():
				return
			row = live[0]
		_slip.show_line(str(pick), row)
		_quiet = 3.2
		said += 1

	func _answered(b: Dictionary, how: String) -> void:
		if d.result != "":
			return
		var warn: Dictionary = band.get("warn", {})
		if not warn.is_empty() and how == str(warn.on) and d.group != null:
			d.group.ban(str(warn.ban), float(warn.secs))
			d.hud.banner(str(warn.banner), InkUi.RED, 1.6)
			say([warn.say], b.get("row", {}), true)
			return
		match how:
			"parry", "perfect":
				say(_lines("parried"), b.get("row", {}))
			"hit", "crush":
				say(_lines("hit"), b.get("row", {}))

	func _process(delta: float) -> void:
		if d.hud == null:
			return
		if _slip == null:
			_slip = Slip.new()
			_slip.d = d
			_slip.tint = Color(str(band.cloth))
			d.hud.add_child(_slip)
		_quiet -= delta
		if not d.started:
			return
		if not _opened:
			_opened = true
			var again: bool = Run.data.respawn.has("band_" + bid)
			d.hud.banner(str(band.name), Color(str(band.mon)), 2.6)
			say(_lines("again" if again and not _lines("again").is_empty() else "open"), d.foes[0], true)
			print("BAND %s fight members=%d plays=%s" % [bid, d.foes.size(), ",".join((d.laws.plays as Dictionary).keys())])
		if d.result != "":
			if not _ended and d.result != "pending":
				_end()
			return
		if d.slain.size() != _slain:
			_slain = d.slain.size()
			var live := _alive()
			if live.size() == 1:
				say(_lines("last"), live[0], true)
			elif live.size() > 1:
				say(_lines("down"), live[randi() % live.size()], true)
		if d.group == null or d.group.roles == null:
			return
		var r: Object = d.group.roles
		if int(r._play_n) != _play_n and not (r._play as Dictionary).is_empty():
			_play_n = int(r._play_n)
			var by: Dictionary = r._play.steps[0].row if not (r._play.steps as Array).is_empty() else {}
			say(((band.lines as Dictionary).get("play", {}) as Dictionary).get(str(r._play.key), []), by, true)
		var mending: bool = not (r._mend as Dictionary).is_empty()
		if mending and not _mending:
			say(_lines("mend"), _role("healer"))
		if int(r._mends.broken) != _broken:
			_broken = int(r._mends.broken)
			say(_lines("mend_broken"), _role("healer"), true)
		_mending = mending
		var resting: bool = float(d.group._rest) > 0.0
		if resting and not _resting:
			say(_lines("rest"), {})
		_resting = resting

	func _role(role: String) -> Dictionary:
		for f in _alive():
			if str(f.get("role", "")) == role:
				return f
		return {}

	func _end() -> void:
		_ended = true
		if d.result == "win":
			var pay := int(band.bounty)
			Run.data.gold += pay
			var back := int(float(Bands.data().get("respawn_min", 20)) * 60000.0)
			for i in (band.who as Array).size():
				Run.set_respawn(Bands.member_id(bid, i), back)
			Run.data.respawn["band_" + bid] = 1
			Run.save()
			d.hud.banner("%s SEEN OFF   +%d GARLIC" % [str(band.name), pay], InkUi.BRASS, 3.0)
			_slip.show_words(str(band.lines.get("win", "")), str((d.foes[0].def as EnemyDef).display_name))
		elif d.result == "lose":
			say(_lines("lose"), d.foes[0], true)
		print("BAND %s result=%s said=%d plays=%d" % [bid, d.result, said, _play_n])


## The paper slip a line is written on, over the head of whoever says it.
class Slip extends Control:
	var d: Duel
	var tint := Color.WHITE
	var _text := ""
	var _name := ""
	var _node: Node3D
	var _high := 2.4
	var _left := 0.0
	var _life := 1.0

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_line(text: String, row: Dictionary) -> void:
		_node = row.node
		_high = 2.3 * float(((row.def as EnemyDef).look as Dictionary).get("scale", 1.0))
		show_words(text, (row.def as EnemyDef).display_name)

	## A line with nobody left to stand under: in the middle of the screen.
	func show_words(text: String, who: String) -> void:
		if text == "":
			return
		_text = text
		_name = who
		_life = 1.7 + 0.045 * text.length()
		_left = _life
		if who != "" and not is_instance_valid(_node):
			_node = null
		queue_redraw()

	func _process(delta: float) -> void:
		if _left > 0.0:
			_left -= delta / maxf(Engine.time_scale, 0.05)  # by the reader's clock: a slowed blow does not hold a line up, a hurried test does not hide it
			queue_redraw()

	func _draw() -> void:
		if _left <= 0.0 or _text == "":
			return
		var full: Vector2 = (get_parent() as Control).size  # (this control's own size is not kept in step with the HUD's)
		var at := full * Vector2(0.5, 0.3)
		if _node != null and is_instance_valid(_node) and d.cam != null:
			var p := _node.global_position + Vector3(0, _high, 0)
			if not d.cam.is_position_behind(p):
				at = d.cam.unproject_position(p)
		var f := Brush.font()
		var px := 26
		var w := minf(f.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, 520.0) + 44.0
		w = maxf(w, 180.0)
		var r := Rect2(Vector2(clampf(at.x - w * 0.5, 12.0, maxf(full.x - w - 12.0, 12.0)), clampf(at.y - 78.0, 150.0, maxf(full.y - 240.0, 150.0))), Vector2(w, 66.0))
		var a := clampf(_left / 0.25, 0.0, 1.0) * clampf((_life - _left) / 0.12, 0.0, 1.0)
		modulate.a = a
		InkUi.slip(self, r, 3)
		draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(6, r.size.y)), tint)
		InkUi.words(self, f, _name.to_upper(), r.position + Vector2(20, 22), 15, InkUi.RED, w - 36.0)
		InkUi.words(self, f, _text, r.position + Vector2(20, 52), px, InkUi.INK, w - 36.0)


## Test aid (`--band=<id>`, `--band-look=<id>`): the hero stands before the camp; with `--band` the fight starts as soon
## as the band is there.
## Test aid: walks the hero round a spot until a sworn party stands near, then fights it, or with `show` looks at it.
class SwornTrial extends Node:
	var ow: Node3D
	var at := Vector2.ZERO
	var show := false
	var _wait := 0.0
	var _n := 0
	var _cam: Camera3D

	func _init(world: Node3D, spec: PackedStringArray) -> void:
		ow = world
		at = Vector2(float(spec[0]), float(spec[1]))
		show = spec.size() > 3
		for sk in Craft.SKILLS:
			Run.data.skills[sk] = Craft.xp_for(int(spec[2]))

	func _process(delta: float) -> void:
		if ow.duel != null or not ow.started:
			return
		var led: Array = ow.ents.filter(func(e): return e.has("captain") and e.node != null)
		_wait += delta
		if led.is_empty():
			if _wait > 1.0:
				_wait = 0.0
				_n += 1
				var p := at + Vector2.from_angle(_n * 2.4) * sqrt(_n) * 22.0
				_put(Vector3(p.x, 0, p.y))
			return
		var c: Dictionary = led[0]
		_put(c.home + Vector3(0, 0, 9.0))
		if _wait < 3.5:
			return
		_wait = -INF
		var all: Array = ow.ents.filter(func(e): return e.get("party", "") == c.party)
		print("SWORN %s stands: %s" % [c.biome, " | ".join(PackedStringArray(all.map(func(e): return e.label)))])
		if show:
			_cam = Camera3D.new()
			_cam.fov = 45.0
			ow.add_child(_cam)
			_cam.position = c.home + Vector3(3.0, 2.6, 9.0)
			_cam.look_at(c.home + Vector3(2.0, 1.6, 0))
			_cam.make_current()
		else:
			ow.duels._start_duel(all[0])

	func _put(p: Vector3) -> void:
		p.y = Land.walk_height(p.x, p.z)
		ow.hero_pos = p
		ow.hero.position = p


class Trial extends Node:
	var Bands: GDScript = load("res://land/bands.gd")
	var ow: Node3D
	var bid := ""
	var start := false
	var sign := false
	var _done := false
	var _wait := 0.0
	var _cam: Camera3D
	var _n := 0
	var _sum := 0

	func _init(world: Node3D, id: String, fight_too: bool) -> void:
		ow = world
		bid = id
		start = fight_too

	func _process(delta: float) -> void:
		if not Bands.data().bands.has(bid):
			return
		var b: Dictionary = Bands.data().bands[bid]
		if ow.duel != null:
			# What the fight costs to draw, for the budget (docs/PERF_BUDGET.md): a line every 40 frames.
			_n += 1
			_sum += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			if _n == 40:
				print("BANDCOST %s draws=%d objects=%d" % [bid, _sum / _n, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))])
				_n = 0
				_sum = 0
			return
		if _done:
			return
		var at := Vector3(float(b.at[0]), 0, float(b.at[1])) + Vector3(-1.2 if start else (9.0 if sign else -3.4), 0, 6.5 if start else 5.2).rotated(Vector3.UP, float(b.get("turn", 0.0)))
		at.y = Land.walk_height(at.x, at.z)
		ow.hero_pos = at
		ow.hero.position = at
		var lead: Array = ow.ents.filter(func(e): return e.get("band", "") == bid and e.node != null)
		if lead.size() < (b.who as Array).size():
			return
		_wait += delta
		if _wait > 2.5 and start:
			lead.sort_custom(func(x, y): return int(x.seat) < int(y.seat))
			print("BAND %s met" % bid)
			_done = true
			ow.duels._start_duel(lead[0])
		elif _wait > 2.5 and not start:
			if _cam == null:
				print("BAND %s stands" % bid)
				_cam = Camera3D.new()
				_cam.fov = 50.0
				ow.add_child(_cam)
				var turn := float(b.get("turn", 0.0))
				var mid := Vector3(float(b.at[0]), 0, float(b.at[1]))
				mid.y = Land.walk_height(mid.x, mid.z)
				_cam.position = mid + Vector3(4.6, 2.3, 9.6).rotated(Vector3.UP, turn)
				_cam.look_at(mid + Vector3(0, 1.9, 0))
				if sign:  # the board alone, square on from three metres
					var board := mid + Vector3(-2.6, 1.35, -0.6).rotated(Vector3.UP, turn)
					_cam.position = board + Vector3(0, 0.1, 3.0).rotated(Vector3.UP, turn + 0.35)
					_cam.look_at(board)
			_cam.make_current()

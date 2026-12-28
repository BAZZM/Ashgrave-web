extends Node
## The odd things the cities' quests talk about (docs/CITIES.md, quests_city.json), standing where the words put them: the Priory's bell with
## a novice asleep in it, the sheep that is down as the Bishop, Nell's all-blue horse. Drawn in Blender (tools/parts/gags, packed by
## tools/land_parts.py into gag_parts.bin), on the desktop tier only: this script lies in the land pack, and overworld_strid.gd,
## overworld_tcity.gd and overworld_scity.gd ask for it under Kit.dressed(). A phone goes without them.
## Each chunk that has any gets one of these nodes. A row with a condition (Quests.cond, which reads the save alone) comes and goes as
## the quests move; `--gags=all` shows every one. gag_bot.gd takes their pictures.

const Kit := preload("res://scripts/overworld_kit.gd")

const HOOK := 4.62  # the height (world) at which the mended bell's loop sits on overworld_scity.gd's hook
const POOL := Vector2(268, 47.8)  # the pump's basin (overworld_tcity.gd PAGODA)
const SWIM := 0.55  # how far from the pump's barrel the goldfish goes round

## [piece, x, z, height over the ground (its foot), turn in degrees (0: front to the south), when it is there ("": always),
## what of it stops a body: [across, along its front, radius] discs].
const ROWS := [
	["gag_bell_novice", 277.4, -107.8, 0.0, 60.0, "!quest:city_bell", [[0.0, -0.25, 0.95]]],
	["gag_bell_mended", 357.0, -48.4, NAN, 0.0, "quest:city_bell", []],
	["gag_sheep_bishop", 342.9, 36.8, 0.0, -50.0, "", []],
	["gag_sheep", 344.9, 38.6, 0.0, -100.0, "", []],
	["gag_sheep", 337.3, 38.9, 0.0, 130.0, "", []],
	["gag_straw_professor", 257.8, 71.8, 0.0, 135.0, "", [[0.0, 0.0, 0.25]]],
	["gag_horse_blue", 443.2, -24.6, 0.0, 150.0, "quest:city_stage", [[0.0, 0.9, 0.35], [0.0, 0.1, 0.4], [0.0, -0.7, 0.4]]],
	["gag_drain_river", 433.2, -37.8, 0.0, 90.0, "", [[-0.5, -0.05, 0.45], [0.5, -0.05, 0.45]]],
	["gag_goldfish", POOL.x, POOL.y, 1.03, 0.0, "", []],
	["gag_flask_frog", 268.71, 48.51, 1.13, 45.0, "quest:city_home_cove", []],
	["gag_stamp_shortbread", 378.6, 66.48, 0.9, 180.0, "quest:city_market", []],
	["gag_slate_owl", 376.3, -39.2, 0.0, 8.0, "", []],
	["gag_heron", 381.6, 5.7, 0.0, 65.0, "", []],
	["gag_sign_cit", 372.4, 68.4, 0.0, -63.4, "flag:city_charter=torn", [[-0.85, 0.0, 0.2], [0.85, 0.0, 0.2]]],
	["gag_sign_y", 432.2, -26.5, 0.0, -70.0, "flag:city_charter=torn", [[-0.45, 0.0, 0.2], [0.45, 0.0, 0.2]]],
]

var _chunk: Dictionary
var _mine: Array = []  # [row, where it stands, its node or null, its discs in chunk.obstacles]
var _rev := -1
var _fish: MeshInstance3D


## The rows whose middle is in `rect`, for the chunk being built. Two builders may share a chunk: the first call is the one that counts.
static func place(chunk: Dictionary, rect: Rect2) -> void:
	if chunk.has("gags"):
		return
	chunk.gags = true
	var mine := ROWS.filter(func(r: Array) -> bool: return rect.has_point(Vector2(r[1], r[2])))
	if mine.is_empty():
		return
	var me: Node = (load("res://land/gags.gd") as GDScript).new()
	me._chunk = chunk
	for r: Array in mine:
		me._mine.append([r, spot(r), null, []])
	me._refresh()
	chunk.root.add_child(me)


static func spot(r: Array) -> Transform3D:
	var y: float = HOOK if is_nan(r[3]) else Land.height(r[1], r[2]) + float(r[3])
	return Transform3D(Basis(Vector3.UP, deg_to_rad(r[4])), Vector3(r[1], y, r[2]))


static func shown(r: Array) -> bool:
	return r[5] == "" or "--gags=all" in OS.get_cmdline_user_args() or Quests.cond(r[5])


func _refresh() -> void:
	_rev = Quests.rev
	for m: Array in _mine:
		var on := shown(m[0])
		if on == (m[2] != null):
			continue
		if not on:
			(m[2] as Node).queue_free()
			m[2] = null
			for d: Vector3 in m[3]:
				(_chunk.obstacles as Array).erase(d)
			m[3] = []
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = Kit.spots().drawn_mesh(m[0][0])
		mi.transform = m[1]
		mi.material_overlay = Kit.tree_hull(mi.mesh)
		_chunk.root.add_child(mi)
		Kit.dress().thin_near(mi)
		m[2] = mi
		if m[0][0] == "gag_goldfish":
			_fish = mi
		for d: Array in m[0][6]:
			var p: Vector3 = (m[1] as Transform3D) * Vector3(d[0], 0, d[1])
			m[3].append(Vector3(p.x, p.z, d[2]))
		_chunk.obstacles.append_array(m[3])


func _process(_dt: float) -> void:
	if _rev != Quests.rev:
		_refresh()
	if _fish != null:
		# Round the barrel, nose first, with a waggle; it has nowhere to be.
		var a := Time.get_ticks_msec() * 0.00045
		var p := POOL + Vector2(cos(a), sin(a)) * SWIM
		_fish.position = Vector3(p.x, _fish.position.y, p.y)
		_fish.rotation.y = -a + 0.18 * sin(a * 9.0)

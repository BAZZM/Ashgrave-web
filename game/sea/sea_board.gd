extends Node3D

## The board on the Midnight's deck where the round of the nine hoops is chalked up (docs/NINJA_CRUISER.md): the ship's own times,
## the hero's (flag `sea_best`), and other players', which come and go by the relays exactly as the fell races' do (nab_race.gd,
## "The times board"; online.gd `post_times`): one kept message a player, their hoop time in it as `s`. Times heard are kept in
## the save (`nab_race.hoops`). Nothing checks a stranger's time but FLOOR.

const Parts := preload("res://sea/sea_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const AT := Vector2(707.2, 289.0)
const ROWS := 7
const FLOOR := 15.0
const SLOWEST := 600.0
const HEARD := 30
const SHARE_EVERY := 120.0
const PITCH := 0.29
const HOUSE := [["Our Susan", 33.8], ["Verna", 41.5], ["Sir Reginald", 52.0], ["Big Brenda", 64.0], ["The cook", 130.6]]
const FOOT := "The cook was not riding. The cook was being carried."

var sea: Node3D
var solids: Array = []
var _names: Label3D
var _times: Label3D
var _bar: MeshInstance3D
var _rev := -1
var _mine := -1.0
var _shared := 3.0


func _ready() -> void:
	position = Vector3(AT.x, Land.SHIP_DECK, AT.y)
	rotation.y = -PI * 0.5
	var ink := Kit.mat("nab_board_ink", Color("#2A2622"))
	var paper := Kit.mat("nab_board_paper", Color("#D6CAAC"))
	var red := Kit.mat("nab_board_red", Color("#C23A2A"))
	for b: Array in [[Vector3(-1.75, 1.6, 0), Vector3(0.15, 3.2, 0.15), ink], [Vector3(1.75, 1.6, 0), Vector3(0.15, 3.2, 0.15), ink], [Vector3(0, 1.85, 0), Vector3(3.5, 2.75, 0.08), ink],
			[Vector3(0, 1.85, 0.05), Vector3(3.3, 2.55, 0.02), paper], [Vector3(0, 3.35, 0.1), Vector3(4.0, 0.12, 0.6), red], [Vector3(0, 0.88, 0.062), Vector3(3.0, 0.02, 0.01), ink]]:
		_box(b[0], b[1], b[2])
	_bar = _box(Vector3.ZERO, Vector3(3.1, PITCH * 0.86, 0.01), red)
	_text(Vector3(0, 3.04, 0.07), "ROUND THE MIDNIGHT", 0, Color("#C23A2A"), 40)
	_names = _text(Vector3(-1.5, 2.68, 0.075), "", -1, Color("#2A2622"), 36)
	_times = _text(Vector3(1.5, 2.68, 0.075), "", 1, Color("#2A2622"), 36)
	_text(Vector3(0, 0.83, 0.07), FOOT, 0, Color("#2A2622"), 17)
	solids = [Solids.box(AT.x, AT.y, 0.0, 0.5, 3.7, -INF, Land.SHIP_DECK + 3.3)]
	var e: Dictionary = sea._spot("sea_board", AT + Vector2(-1.6, 0), "READ", read)
	e.label = "The hoop board"
	_chalk()


func _box(at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = at
	add_child(m)
	return m


func _text(at: Vector3, words: String, side: int, col: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	l.font_size = size
	l.pixel_size = 0.0058
	l.outline_size = 0
	l.modulate = col
	l.shaded = false
	l.double_sided = false
	l.horizontal_alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][side + 1]
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.line_spacing = PITCH / l.pixel_size - l.font.get_height(size)
	l.position = at
	add_child(l)
	return l


static func best() -> float:
	return float(Run.data.flags.get("sea_best", 0.0))


## Other players' times this save has heard: id -> [name, seconds].
static func heard() -> Dictionary:
	if not (Run.data.get("nab_race") is Dictionary):
		Run.data["nab_race"] = {"best": 0.0, "beat": []}
	if not (Run.data.nab_race.get("hoops") is Dictionary):
		Run.data.nab_race["hoops"] = {}
	return Run.data.nab_race.hoops


## Every time there is, fastest first: rows of [name, seconds, "me", "ship" or a player's id].
func table() -> Array:
	var rows: Array = HOUSE.map(func(h: Array) -> Array: return [h[0], h[1], "ship"])
	if best() > 0.0:
		rows.append([Online.my_name if Online.my_name != "" else "You", best(), "me"])
	var others := heard()
	for id: String in others:
		if id != Online.my_id:
			rows.append([str(others[id][0]), float(others[id][1]), id])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))
	return rows


func _chalk() -> void:
	_rev = Online.times_rev
	_mine = best()
	var kept := heard()
	for id: String in Online.times:
		var d: Dictionary = Online.times[id]
		var s := float(d.get("s", 0.0))
		if id != Online.my_id and s >= FLOOR and s < SLOWEST and str(d.n).strip_edges() != "":
			kept[id] = [str(d.n).strip_edges().left(16), s]
	while kept.size() > HEARD:
		var worst := ""
		for id: String in kept:
			if worst == "" or float(kept[id][1]) > float(kept[worst][1]):
				worst = id
		kept.erase(worst)
	var rows := table()
	var me := -1
	for i in rows.size():
		if rows[i][2] == "me":
			me = i
	var names := ""
	var times := ""
	var shown := 0
	_bar.visible = false
	for i in rows.size():
		if shown >= ROWS or shown == ROWS - 1 and me > i:  # the last line is the hero's, however far down they are
			continue
		names += "%d  %s\n" % [i + 1, str(rows[i][0]).left(13)]
		times += sea.fly._time(rows[i][1]) + "\n"
		if i == me:
			_bar.visible = true
			_bar.position = Vector3(0, 2.68 - PITCH * (shown + 0.5), 0.066)
		shown += 1
	_names.text = names
	_times.text = times


func read() -> void:
	_chalk()
	var rows := table()
	var at := 0
	for i in rows.size():
		if rows[i][2] == "me":
			at = i + 1
	var n := rows.filter(func(r: Array) -> bool: return not r[2] in ["me", "ship"]).size()
	Run.captions.append("Round the Midnight: %s. %s" % [("you stand %d of %d" % [at, rows.size()]) if at > 0 else "no time of yours yet. Ride Derek through all nine hoops", ("%d other flier%s chalked up." % [n, "" if n == 1 else "s"]) if n > 0 else
		("No other flier's time has reached the ship yet." if Online.connected else "Other fliers' times come in when you are online.")])


func tick(dt: float) -> void:
	if _rev != Online.times_rev or _mine != best():
		if _mine != best():
			_shared = 0.0
		_chalk()
	_shared -= dt
	if _shared > 0.0 or best() <= 0.0:
		return
	_shared = 5.0
	var s: Dictionary = Run.data.get("nab_race", {})  # one message holds all of a player's times: the fell races' go along
	if Online.post_times({"a": snappedf(float(s.get("best", 0.0)), 0.1), "b": snappedf(float(s.get("long_best", 0.0)), 0.1), "w": int(s.get("wk", 0)), "wa": snappedf(float(s.get("wk_a", 0.0)), 0.1), "wb": snappedf(float(s.get("wk_b", 0.0)), 0.1)}):
		_shared = SHARE_EVERY

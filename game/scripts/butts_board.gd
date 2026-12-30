extends Node3D
## The best-scores board of the archery ground (butts.gd; docs/RANGED.md): the straw folk's own scores, the hero's (the save's
## `butts.best`) and other players'. Those come and go by the relays as the fell races' times do (nab_race.gd, "The times board"):
## online.gd `post_times` leaves one kept message a player, with their best score in it as `y`. Scores heard are kept in the save
## (`butts.heard`), so the board is not empty offline. Nothing checks a stranger's score but MOST. Its wood is part of butts.gd's mesh.

const Look := preload("res://scripts/look.gd")
const LookUi := preload("res://scripts/look_ui.gd")

const AT := Vector2(-9.6, -2.6)  # across the field, metres past the line
const YAW := 1.05
const ROWS := 6
const MOST := 180         # six arrows in the middle of Aunt Pat: more cannot be had
const HEARD := 30
const SHARE_EVERY := 120.0
const PITCH := 0.29
const INK := Color("#2A2622")
const HOUSE := [["Aunt Pat", 104], ["Uncle Ken", 61], ["Our Kid", 38], ["Our Other Kid", 37], ["A crow", 12]]
const FOOT := "Nigel says 900. Nigel has no arms."

var _names: Label3D
var _scores: Label3D
var _bar: MeshInstance3D
var _rev := -1
var _mine := -1
var _shared := 3.0


func _ready() -> void:
	_bar = MeshInstance3D.new()
	var strip := BoxMesh.new()
	strip.size = Vector3(3.1, PITCH * 0.86, 0.01)
	_bar.mesh = strip
	_bar.material_override = (load("res://scripts/overworld_kit.gd") as GDScript).mat("nab_board_red", Color("#C23A2A"))
	add_child(_bar)
	_text(Vector3(0, 3.02, 0.07), "BEST IN SHOW", HORIZONTAL_ALIGNMENT_CENTER, Color("#C23A2A"), 44)
	_names = _text(Vector3(-1.5, 2.66, 0.075), "", HORIZONTAL_ALIGNMENT_LEFT, INK, 36)
	_scores = _text(Vector3(1.5, 2.66, 0.075), "", HORIZONTAL_ALIGNMENT_RIGHT, INK, 36)
	_text(Vector3(0, 0.84, 0.07), FOOT, HORIZONTAL_ALIGNMENT_CENTER, INK, 25)
	_chalk()


## The ground is taken down when the hero is far from it (butts.gd), but a font keeps every letter it has drawn. On the
## phone tier they are let go with the board (LookUi.forget_glyphs), as when a screen closes.
func _exit_tree() -> void:
	if _names != null:
		LookUi.forget_glyphs(_names.font)


func _text(at: Vector3, words: String, side: HorizontalAlignment, col: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	# A size of letters nobody else draws costs the phone tier a sheet of them in video memory (1.4 MB for this board's
	# three, kept for as long as the land is): there the board is written in the HUD's own sizes, scaled to the same height.
	# The desktop tier: a sheet is 0.5 MB for each size from 33 to 64, so the rows are written at the title's size.
	var px := LookUi.atlas_size(size) if Look.lean() else (44 if size > 32 else size)
	l.font_size = px
	l.pixel_size = 0.0058 * size / px
	l.outline_size = 0
	l.modulate = col
	l.double_sided = false
	l.horizontal_alignment = side
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.line_spacing = PITCH / l.pixel_size - l.font.get_height(px)
	l.position = at
	add_child(l)
	return l


static func best() -> int:
	return int(Run.data.get("butts", {}).get("best", 0))


## Other players' scores this save has heard: id -> [name, score].
static func heard() -> Dictionary:
	var s: Dictionary = Run.data.get("butts", {"best": 0, "paid": 0})
	Run.data["butts"] = s
	if not (s.get("heard") is Dictionary):
		s["heard"] = {}
	return s.heard


## Every score there is, highest first: rows of [name, score, "me", "straw" or a player's id].
func table() -> Array:
	var rows: Array = HOUSE.map(func(h: Array) -> Array: return [h[0], h[1], "straw"])
	if best() > 0:
		rows.append([Online.my_name if Online.my_name != "" else "You", best(), "me"])
	var others := heard()
	for id: String in others:
		if id != Online.my_id:
			rows.append([str(others[id][0]), int(others[id][1]), id])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return rows


func _place(rows: Array) -> int:
	return rows.find_custom(func(r: Array) -> bool: return r[2] == "me")


func _chalk() -> void:
	_rev = Online.times_rev
	_mine = best()
	var kept := heard()
	for id: String in Online.times:
		var d: Dictionary = Online.times[id]
		var score := int(d.get("y", 0))
		var who := str(d.n).strip_edges().left(16)
		if id != Online.my_id and score > 0 and score <= MOST and who != "":
			kept[id] = [who, score]
	while kept.size() > HEARD:
		var worst := ""
		for id: String in kept:
			if worst == "" or int(kept[id][1]) < int(kept[worst][1]):
				worst = id
		kept.erase(worst)
	var rows := table()
	var me := _place(rows)
	var names := ""
	var scores := ""
	var shown := 0
	_bar.visible = false
	for i in rows.size():
		if shown >= ROWS or shown == ROWS - 1 and me > i:  # the last line is the hero's, however far down they are
			continue
		names += "%d  %s\n" % [i + 1, str(rows[i][0]).left(14)]
		scores += "%d\n" % rows[i][1]
		if i == me:
			_bar.visible = true
			_bar.position = Vector3(0, 2.66 - PITCH * (shown + 0.5), 0.066)
		shown += 1
	_names.text = names
	_scores.text = scores


func read() -> void:
	_chalk()
	var rows := table()
	var at := _place(rows) + 1
	var n := rows.filter(func(r: Array) -> bool: return not r[2] in ["me", "straw"]).size()
	Run.captions.append("Best in show: %s. %s" % [("you stand %d of %d" % [at, rows.size()]) if at > 0 else "no score of yours yet. The crow has one",
		("%d other archer%s chalked up." % [n, "" if n == 1 else "s"]) if n > 0 else
		("No other archer's score has reached the field yet." if Online.connected else "Other archers' scores come in when you are online.")])


func tick(dt: float) -> void:
	if _mine != best():
		_shared = 0.0
	if _rev != Online.times_rev or _mine != best():
		_chalk()
	_shared -= dt
	if _shared > 0.0 or best() <= 0:
		return
	_shared = 5.0
	var s: Dictionary = Run.data.get("nab_race", {})  # one message holds all of a player's bests: the fell races' go along
	if Online.post_times({"a": snappedf(float(s.get("best", 0.0)), 0.1), "b": snappedf(float(s.get("long_best", 0.0)), 0.1),
			"w": int(s.get("wk", 0)), "wa": snappedf(float(s.get("wk_a", 0.0)), 0.1), "wb": snappedf(float(s.get("wk_b", 0.0)), 0.1)}):
		_shared = SHARE_EVERY

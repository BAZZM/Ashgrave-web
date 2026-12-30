extends Node3D
## The best-times boards of the south's two small games (docs/CITIES.md, "Whose time is it"): the sheep trial at Hawton (flock.gd)
## and the paper round at Howarth (paper_round.gd), each with one. On it: the locals' times, the hero's (the save's `<game>.best`)
## and other players'. Those come and go by the relays as the archery ground's scores do (butts_board.gd): online.gd `post_times`
## leaves one kept message a player, with these two times in it as `f` and `p`. Times heard are kept in the save (`<game>.heard`),
## so a board is not empty offline. Nothing checks a stranger's time but `least` and `most`. Its wood goes into the game's own mesh.
## In the east's pack.

const Toff := preload("res://scripts/toff_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const Look := preload("res://scripts/look.gd")
const LookUi := preload("res://scripts/look_ui.gd")

const ROWS := 6
const HEARD := 30
const SHARE_EVERY := 120.0
const PITCH := 0.29
const INK := Color("#2A2622")
const RED := Color("#C23A2A")
## Where each stands (x, z), which way it looks, its part of the shared message, and the times that can be true.
const BOARDS := {
	"flock": {"at": Vector2(509.4, 280.6), "yaw": 3.42, "key": "f", "least": 8.0, "most": 120.0, "title": "ALL FIVE IN",
		"house": [["Marigold Tupp", 41.0], ["Her dog, once", 58.5], ["The wind", 77.7], ["Eddie", 96.0], ["A scarecrow", 119.9]],
		"foot": "The flock has seen none of these people.", "of": "shepherd", "none": "no time of yours yet. The scarecrow has one"},
	"paper": {"at": Vector2(288.9, 308.5), "yaw": 2.95, "key": "p", "least": 8.0, "most": 100.0, "title": "THE LATE FINAL",
		"house": [["Mrs Inkpen", 18.5], ["Bran", 38.5], ["The night mail", 52.0], ["A pigeon", 71.0], ["Semicolon", 99.9]],
		"foot": "Semicolon was carried round.", "of": "paper hand", "none": "no time of yours yet. The cat has one"},
}

var game := ""
var row := {}
var _names: Label3D
var _times: Label3D
var _bar: MeshInstance3D
var _rev := -1
var _mine := -1.0
var _shared := 3.0


## The board for a game, stood in its place under `root`.
static func put(root: Node3D, of: String) -> Node3D:
	var b: Node3D = (load("res://scripts/south_board.gd") as GDScript).new()
	b.game = of
	b.row = BOARDS[of]
	b.transform = stand(of)
	root.add_child(b)
	return b


static func stand(of: String) -> Transform3D:
	var at: Vector2 = BOARDS[of].at
	return Transform3D(Basis(Vector3.UP, BOARDS[of].yaw), Toff._at(at.x, at.y))


## Its two posts, the sheet and a little slate roof, into the arrays of the game's own mesh.
static func wood(o: Array, of: String) -> void:
	var s := stand(of)
	for q: Array in [[Vector3(-1.75, -0.4, 0), Vector3(0.16, 3.7, 0.16), Toff.INK], [Vector3(1.75, -0.4, 0), Vector3(0.16, 3.7, 0.16), Toff.INK], [Vector3(0, 0.48, 0), Vector3(3.5, 2.75, 0.08), Toff.INK],
			[Vector3(0, 0.58, 0.05), Vector3(3.3, 2.55, 0.02), Toff.PAPER], [Vector3(0, 3.24, 0.1), Vector3(4.1, 0.14, 0.8), Toff.TILE], [Vector3(0, 3.36, 0.1), Vector3(3.7, 0.12, 0.36), Toff.INK]]:
		Toff._block(o, s * Transform3D(Basis.IDENTITY, q[0]), q[1].x, q[1].y, q[1].z, q[2])


## What stops a body and what is pressed to read it, into the chunk that holds it. `board` is asked for when it is read: the
## chunk outlives the board. True when it was this chunk: the land then has to gather what can be pressed (_collect_ents).
static func solid(c: Dictionary, rect: Rect2, of: String, board: Callable) -> bool:
	var at: Vector2 = BOARDS[of].at
	if not rect.has_point(at):
		return false
	var g := Toff._at(at.x, at.y)
	var yaw: float = BOARDS[of].yaw
	c.solids.append(Solids.box(at.x, at.y, yaw, 3.7, 0.3, -INF, g.y + 3.3))
	c.ents.append({"id": of + "_board", "type": "spot", "pos": g + Vector3(sin(yaw), 0, cos(yaw)) * 1.2, "label": "", "verb": "READ", "height": 1.0, "node": null,
		"use": func() -> void:
			var b: Variant = board.call()
			if is_instance_valid(b):
				b.read()})
	return true


func _ready() -> void:
	_bar = MeshInstance3D.new()
	var strip := BoxMesh.new()
	strip.size = Vector3(3.1, PITCH * 0.86, 0.01)
	_bar.mesh = strip
	_bar.material_override = Kit.mat("nab_board_red", RED)
	add_child(_bar)
	_text(Vector3(0, 3.02, 0.07), row.title, HORIZONTAL_ALIGNMENT_CENTER, RED, 44)
	_names = _text(Vector3(-1.5, 2.66, 0.075), "", HORIZONTAL_ALIGNMENT_LEFT, INK, 36)
	_times = _text(Vector3(1.5, 2.66, 0.075), "", HORIZONTAL_ALIGNMENT_RIGHT, INK, 36)
	_text(Vector3(0, 0.84, 0.07), row.foot, HORIZONTAL_ALIGNMENT_CENTER, INK, 25)
	_chalk()


## As butts_board.gd: on the phone tier the letters drawn are let go with the board.
func _exit_tree() -> void:
	if _names != null:
		LookUi.forget_glyphs(_names.font)


## The sizes are those of butts_board.gd, for the reason given there: a size of its own costs a sheet of video memory.
func _text(at: Vector3, words: String, side: HorizontalAlignment, col: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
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


func _save() -> Dictionary:
	if not (Run.data.get(game) is Dictionary):
		Run.data[game] = {"best": 0.0, "paid": 0}
	return Run.data[game]


func best() -> float:
	return float(_save().get("best", 0.0))


## Other players' times this save has heard: id -> [name, seconds].
func heard() -> Dictionary:
	var s := _save()
	if not (s.get("heard") is Dictionary):
		s["heard"] = {}
	return s.heard


## Every time there is, quickest first: rows of [name, seconds, "me", "local" or a player's id].
func table() -> Array:
	var rows: Array = (row.house as Array).map(func(h: Array) -> Array: return [h[0], h[1], "local"])
	if best() > 0.0:
		rows.append([Online.my_name if Online.my_name != "" else "You", best(), "me"])
	var others := heard()
	for id: String in others:
		if id != Online.my_id:
			rows.append([str(others[id][0]), float(others[id][1]), id])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return rows


func _place(rows: Array) -> int:
	return rows.find_custom(func(r: Array) -> bool: return r[2] == "me")


func _chalk() -> void:
	_rev = Online.times_rev
	_mine = best()
	var kept := heard()
	for id: String in Online.times:
		var d: Dictionary = Online.times[id]
		var secs := float(d.get(row.key, 0.0))
		var who := str(d.n).strip_edges().left(16)
		if id != Online.my_id and secs >= float(row.least) and secs <= float(row.most) and who != "":
			kept[id] = [who, secs]
	while kept.size() > HEARD:
		var worst := ""
		for id: String in kept:
			if worst == "" or float(kept[id][1]) > float(kept[worst][1]):
				worst = id
		kept.erase(worst)
	var rows := table()
	var me := _place(rows)
	var names := ""
	var times := ""
	var shown := 0
	_bar.visible = false
	for i in rows.size():
		if shown >= ROWS or shown == ROWS - 1 and me > i:  # the last line is the hero's, however far down they are
			continue
		names += "%d  %s\n" % [i + 1, str(rows[i][0]).left(14)]
		times += "%d:%04.1f\n" % [int(rows[i][1]) / 60, fmod(rows[i][1], 60.0)]
		if i == me:
			_bar.visible = true
			_bar.position = Vector3(0, 2.66 - PITCH * (shown + 0.5), 0.066)
		shown += 1
	_names.text = names
	_times.text = times


func read() -> void:
	_chalk()
	var rows := table()
	var at := _place(rows) + 1
	var n := rows.filter(func(r: Array) -> bool: return not r[2] in ["me", "local"]).size()
	Run.captions.append("%s: %s. %s" % [str(row.title).capitalize(), ("you stand %d of %d" % [at, rows.size()]) if at > 0 else str(row.none),
		("%d other %s%s chalked up." % [n, row.of, "" if n == 1 else "s"]) if n > 0 else
		("No other %s's time has got here yet." % row.of if Online.connected else "Other players' times come in when you are online.")])


## Called by the game each frame it is near.
func tick(dt: float) -> void:
	if _mine != best():
		_shared = 0.0
	if _rev != Online.times_rev or _mine != best():
		_chalk()
	_shared -= dt
	if _shared > 0.0 or best() <= 0.0:
		return
	_shared = 5.0
	var s: Dictionary = Run.data.get("nab_race", {})  # one message holds all of a player's bests: the fell races' go along
	if Online.post_times({"a": snappedf(float(s.get("best", 0.0)), 0.1), "b": snappedf(float(s.get("long_best", 0.0)), 0.1),
			"w": int(s.get("wk", 0)), "wa": snappedf(float(s.get("wk_a", 0.0)), 0.1), "wb": snappedf(float(s.get("wk_b", 0.0)), 0.1)}):
		_shared = SHARE_EVERY

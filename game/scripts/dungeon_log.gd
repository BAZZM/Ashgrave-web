extends RefCounted
## A hall's balance log, for bots and people alike (docs/DUNGEONS.md, "Balance logs: how to read them"). dungeon.gd makes
## one with every hall and it listens: to the rows the core keeps (time, damage, falls, tries, flasks) it adds
##   duels, lost            fights begun and lost in the room
##   laws                   "beam,oath": the room laws it was played under, "" for none
##   pieces                 {piece id: {"type", "fails", "ok": 0 or 1, "t": seconds in the room when solved (-1: not)}}
## and prints nothing. The robot prints a row as a line (line()), a person copies the run as a table (text(), copy()): the
## same columns, which tools/dungeon_log.js reads. The last KEEP clears of a hall stay in the save, under halls.log, as
## the text itself.

const KEEP := 10
const COLUMNS := "floor room t dmg falls tries flasks duels lost laws pieces"

var dg


func _init(dungeon) -> void:
	dg = dungeon
	dg.event.connect(_on_event)


func _on_event(event_name: String, args: Dictionary) -> void:
	match event_name:
		"room":
			var laws: Dictionary = dg.plan.rooms[args.id].get("laws", {})
			if not laws.is_empty():
				dg.row["laws"] = ",".join(PackedStringArray(laws.keys()))
		"duel":
			dg.row["duels"] = int(dg.row.get("duels", 0)) + 1
		"duel_lost":
			dg.row["lost"] = int(dg.row.get("lost", 0)) + 1
		"piece_failed", "piece_solved":
			var p: Node3D = dg.pieces.get(args.id)
			if p == null:
				return
			# Kept with the piece's own room: a failed one may have thrown the hero out of it.
			var row: Dictionary = dg.row_of(p.room)
			if not (row.get("pieces") is Dictionary):
				row["pieces"] = {}
			if not row.pieces.has(p.id):
				row.pieces[p.id] = {"type": str(p.data.type), "fails": 0, "ok": 0, "t": -1}
			var rec: Dictionary = row.pieces[p.id]
			if int(rec.ok) == 1:
				return
			if event_name == "piece_failed":
				rec.fails = int(rec.fails) + 1
			else:
				rec.ok = 1
				rec.t = int(round(float(row.t)))
		"cleared":
			_keep()
			if dg.bot == null:
				_offer()


# ---------------------------------------------------------------- a row as words

static func _laws(r: Dictionary) -> String:
	var s := str(r.get("laws", ""))
	return s if s != "" else "-"


## "id/type/fails/ok/t", joined with commas; "-" for a room whose pieces were neither failed nor solved.
static func _pieces(r: Dictionary) -> String:
	var out := PackedStringArray()
	var all: Variant = r.get("pieces")
	if all is Dictionary:
		for id in all:
			var p: Dictionary = all[id]
			out.append("%s/%s/%d/%d/%d" % [id, p.type, int(p.fails), int(p.ok), int(p.t)])
	return ",".join(out) if not out.is_empty() else "-"


## The robot's line for a room.
static func line(r: Dictionary, hp: float) -> String:
	return "HALL room=%s t=%.0f dmg=%.0f falls=%d tries=%d flasks=%d floor=%d duels=%d lost=%d laws=%s hp=%.0f pieces=%s" % [r.room, float(r.t), float(r.dmg), int(r.falls), int(r.tries), int(r.flasks), int(r.floor),
		int(r.get("duels", 0)), int(r.get("lost", 0)), _laws(r), hp, _pieces(r)]


## Rows added up, for the robot's HALL SUM lines.
static func sums(rows: Array) -> String:
	var n := {"t": 0.0, "dmg": 0.0, "falls": 0.0, "flasks": 0.0, "duels": 0.0, "lost": 0.0}
	var tries := 0
	for r: Dictionary in rows:
		for k in n:
			n[k] = float(n[k]) + float(r.get(k, 0))
		tries += int(r.tries) - 1
	return "rooms=%d t=%.0f dmg=%.0f falls=%d fails=%d flasks=%d duels=%d lost=%d" % [rows.size(), n.t, n.dmg, int(n.falls), tries, int(n.flasks), int(n.duels), int(n.lost)]


## One run as a text table: a head line, the column names, a line a room.
static func block(rec: Dictionary) -> String:
	var id := str(rec.id)
	var out := PackedStringArray()
	out.append("HALL LOG %s t=%.0f cleared=%d level=%d hp=%.0f build=%d day=%s%s" % [id, float(rec.t), int(bool(rec.cleared)), Run.combat_level(), float(Run.stats().max_hp), Run.BUILD, Time.get_date_string_from_system(), " law=" + str(rec.law) if str(rec.get("law", "")) != "" else ""])
	var rows: Array = [Array(COLUMNS.split(" "))]
	for r: Dictionary in rec.rows:
		rows.append([str(int(r.floor)), str(r.room), "%.0f" % float(r.t), "%.0f" % float(r.dmg), str(int(r.falls)), str(int(r.tries)), str(int(r.flasks)),
			str(int(r.get("duels", 0))), str(int(r.get("lost", 0))), _laws(r), _pieces(r)])
	var wide: Array = []
	for i in (rows[0] as Array).size():
		wide.append(rows.map(func(r): return (r[i] as String).length()).max())
	for r: Array in rows:
		var cells := PackedStringArray()
		for i in r.size():
			cells.append((r[i] as String).rpad(int(wide[i])) if i < r.size() - 1 else str(r[i]))
		out.append(" ".join(cells))
	return "\n".join(out)


# ---------------------------------------------------------------- the last runs, and copying them out

static func _kept(id: String) -> Array:
	var h := Run.halls()
	if not (h.get("log") is Dictionary):
		h["log"] = {}
	if not (h.log.get(id) is Array):
		h.log[id] = []
	return h.log[id]


## The run just cleared goes first among the kept ones.
func _keep() -> void:
	var all := _kept(dg.id)
	all.push_front(block(dg.record()))
	if all.size() > KEEP:
		all.resize(KEEP)


## What COPY RUN LOG copies: the run going on, if there is one, then the last clears, newest first.
static func text(id: String) -> String:
	var out := PackedStringArray()
	var rec: Dictionary = (load("res://scripts/dungeon_save.gd") as GDScript).call(&"record", id)
	if not rec.cleared and not (rec.rows as Array).is_empty():
		out.append(block(rec))
	for t in _kept(id):
		out.append(str(t))
	return "\n\n".join(out) + "\n"


## To the clipboard. In a browser by hand: the async clipboard, else the old copy command (a page without the permission).
## window.__hallLog keeps the text either way.
static func copy(id: String) -> void:
	var t := text(id)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""(function(t){window.__hallLog=t;
			function old(){var a=document.createElement('textarea');a.value=t;a.style.position='fixed';a.style.opacity='0';document.body.appendChild(a);a.focus();a.select();try{document.execCommand('copy')}catch(e){}a.remove();var c=document.querySelector('canvas');if(c)c.focus()}
			try{navigator.clipboard.writeText(t).catch(old)}catch(e){old()}})(%s)""" % JSON.stringify(t), true)
	else:
		DisplayServer.clipboard_set(t)
	print("HALL COPIED %s lines=%d" % [id, t.count("\n")])


## After a clear the hero is out on the land: the words COPY RUN LOG stay on the screen a while there.
func _offer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	var note := Note.new()
	note.hall = dg.id
	note.run_log = get_script()
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(note)
	dg.get_tree().root.add_child.call_deferred(layer)
	note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Brush words that can be pressed, used by the note and by the hall's map (dungeon_hud.gd). `at` is their middle.
const WORDS := "COPY RUN LOG"
const PX := 26


static func words_rect(at: Vector2, words := WORDS) -> Rect2:
	var w := Brush.font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x
	return Rect2(at.x - w * 0.5 - 14, at.y - 26, w + 28, 52)


static func draw_words(on: CanvasItem, at: Vector2, words := WORDS, alpha := 1.0) -> void:
	var r := words_rect(at, words)
	var p := Vector2(r.position.x + 14, at.y + 9)
	on.draw_string_outline(Brush.font(), p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, 7, Color(0.02, 0.015, 0.015, 0.85 * alpha))
	on.draw_string(Brush.font(), p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, Color(1.0, 0.84, 0.55, alpha))


const Brush := preload("res://scripts/brush.gd")


class Note extends Control:
	const STAY := 25.0
	var hall := ""
	var run_log: GDScript  # this file: an inner class does not see the static functions around it
	var left := STAY
	var done := false

	func _at() -> Vector2:
		return Vector2(size.x * 0.5, size.y * 0.2)

	func _process(delta: float) -> void:
		left -= delta / maxf(Engine.time_scale, 0.05)
		if left <= 0.0:
			get_parent().queue_free()
		queue_redraw()

	func _input(ev: InputEvent) -> void:
		if done or not (ev is InputEventScreenTouch and ev.pressed) or not (run_log.call(&"words_rect", _at()) as Rect2).has_point(ev.position):
			return
		get_viewport().set_input_as_handled()
		done = true
		left = 2.0
		run_log.call(&"copy", hall)

	func _draw() -> void:
		run_log.call(&"draw_words", self, _at(), "COPIED" if done else WORDS, clampf(left, 0.0, 1.0))

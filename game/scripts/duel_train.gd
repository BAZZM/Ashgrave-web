extends RefCounted
## The training panel of the fight's pause menu (owner, 23 Dec: "a mob training parameter that means in a fight you can
## alter the attack speed and other stuff live in a pause menu"). Loaded by hud.gd only when TRAINING is pressed.
## Each row is one number kept in the save (`Run.data.train`, only the rows moved off their default), read by
## Duel.train(): it applies at once, to this fight and every later one, never in a fight against a player. COPY puts the
## numbers on the clipboard and the console as one line, to send back as the new defaults (Tune.GROUP, Tune.READ).

## key, label, least, most, step, default, what the value looks like ("x": a percentage; "n": a count, the default AUTO),
## and what it does.
const ROWS := [
	["speed", "FOE ATTACK SPEED", 0.5, 1.5, 0.1, 1.0, "x", "how fast every blow winds up"],
	["gap", "GAP BETWEEN ATTACKERS", 0.5, 3.0, 0.25, 1.0, "x", "least time between two blows landing (groups)"],
	["at_once", "ATTACKING AT ONCE", 0.0, 3.0, 1.0, 0.0, "n", "most foes winding up together (groups)"],
	["side", "SIDE FOES ATTACK", 0.25, 2.0, 0.25, 1.0, "x", "how often the foes beside the main one strike (groups)"],
	["breath", "REST AFTER A FLURRY", 0.5, 3.0, 0.25, 1.0, "x", "the pause after a run of blows (groups)"],
	["window", "PARRY WINDOW", 0.5, 2.0, 0.1, 1.0, "x", "how long before a blow a parry counts"],
	["dmg", "FOE DAMAGE", 0.25, 1.5, 0.25, 1.0, "x", "how hard every blow hits"],
	["flasks", "FLASKS A GROUP FIGHT", 0.0, 5.0, 1.0, 0.0, "n", "flasks you may drink in one group fight"],
]
const BUTTONS := ["RESTART FIGHT", "RESET", "COPY", "BACK"]

var note := ""
var note_age := 9.0


static func table() -> Dictionary:
	var t: Variant = Run.data.get("train", {})
	return t if t is Dictionary else {}


static func value(row: Array) -> float:
	return float(table().get(row[0], row[5]))


static func shown(row: Array) -> String:
	var v := value(row)
	if row[6] == "n":
		return "AUTO" if v <= 0.0 else str(int(v))
	return "%d%%" % roundi(v * 100.0)


## The settings as one line: every row that is off its default.
static func line() -> String:
	var parts := PackedStringArray()
	for row in ROWS:
		if not is_equal_approx(value(row), float(row[5])):
			parts.append("%s=%s" % [row[0], str(snappedf(value(row), 0.01))])
	return "TRAIN " + (" ".join(parts) if not parts.is_empty() else "defaults")


func _rects(s: Vector2) -> Dictionary:
	var w := 760.0
	var x := s.x * 0.5 - w * 0.5
	var top := s.y * 0.15
	var h := 52.0
	var rows := []
	for i in ROWS.size():
		var y := top + i * (h + 6.0)
		rows.append({"row": Rect2(x, y, w, h), "less": Rect2(x + w - 250.0, y, 64.0, h), "more": Rect2(x + w - 64.0, y, 64.0, h)})
	var by := top + ROWS.size() * (h + 6.0) + 44.0
	var buttons := []
	for i in BUTTONS.size():
		buttons.append(Rect2(x + i * (w + 8.0) / BUTTONS.size(), by, (w + 8.0) / BUTTONS.size() - 8.0, 58.0))
	return {"rows": rows, "buttons": buttons, "line": Vector2(s.x * 0.5, by - 14.0), "title": Vector2(s.x * 0.5, top - 46.0)}


func _say(text: String) -> void:
	note = text
	note_age = 0.0


## A press at `pos` while the panel shows. False: BACK was pressed and the panel closes.
func press(hud: Control, duel: Duel, pos: Vector2) -> bool:
	var r := _rects(hud.size)
	for i in ROWS.size():
		var row: Array = ROWS[i]
		var step := 0.0
		if (r.rows[i].less as Rect2).has_point(pos):
			step = -float(row[4])
		elif (r.rows[i].more as Rect2).has_point(pos):
			step = float(row[4])
		if step != 0.0:
			var v := clampf(snappedf(value(row) + step, 0.01), float(row[2]), float(row[3]))
			var t := table().duplicate()
			if is_equal_approx(v, float(row[5])):
				t.erase(row[0])
			else:
				t[row[0]] = v
			Run.data["train"] = t
			Run.save()
			return true
	var b: Array = r.buttons
	if (b[0] as Rect2).has_point(pos):
		duel.train_restart()
		_say("THE FIGHT STARTS AGAIN WHEN YOU RESUME")
	elif (b[1] as Rect2).has_point(pos):
		Run.data["train"] = {}
		Run.save()
		_say("BACK TO THE GAME'S OWN NUMBERS")
	elif (b[2] as Rect2).has_point(pos):
		DisplayServer.clipboard_set(line())
		print(line())
		_say("COPIED: PASTE IT TO CLAUDE")
	elif (b[3] as Rect2).has_point(pos):
		return false
	return true


func draw(hud: Control, duel: Duel, delta: float) -> void:
	note_age += delta
	var s: Vector2 = hud.size
	var r := _rects(s)
	hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.8))
	hud._text("TRAINING: TUNE THE FIGHT", r.title, 40, hud.GOLD)
	for i in ROWS.size():
		var row: Array = ROWS[i]
		var rr: Dictionary = r.rows[i]
		var off := not is_equal_approx(value(row), float(row[5]))
		var groups_only := String(row[7]).ends_with("(groups)") and duel.group == null
		var ink := Color(1, 1, 1, 0.4 if groups_only else 1.0)
		hud.draw_rect(rr.row, Color(0.12, 0.11, 0.1, 0.9))
		hud.draw_rect(rr.row, Color(hud.GOLD.r, hud.GOLD.g, hud.GOLD.b, 0.7 if off else 0.25), false, 2.0)
		var mid := (rr.row as Rect2).get_center().y
		hud._text(row[1], Vector2((rr.row as Rect2).position.x + 16.0, mid - 2.0), 22, ink, false)
		hud._text(row[7], Vector2((rr.row as Rect2).position.x + 16.0, mid + 18.0), 13, Color(1, 1, 1, 0.5), false)
		for key in ["less", "more"]:
			hud.draw_rect(rr[key], Color(0.2, 0.18, 0.15, 0.95))
			hud.draw_rect(rr[key], Color(hud.GOLD.r, hud.GOLD.g, hud.GOLD.b, 0.8), false, 2.0)
			hud._text("-" if key == "less" else "+", (rr[key] as Rect2).get_center() + Vector2(0, 12), 34, Color.WHITE)
		hud._text(shown(row), Vector2(((rr.less as Rect2).end.x + (rr.more as Rect2).position.x) * 0.5, mid + 9.0), 26, hud.GOLD if off else Color.WHITE)
	hud._text(note if note_age < 3.0 else line(), r.line, 18, Color(1, 1, 1, 0.8))
	for i in BUTTONS.size():
		var b: Rect2 = r.buttons[i]
		hud.draw_rect(b, Color(0.12, 0.11, 0.1, 0.9))
		hud.draw_rect(b, Color(hud.GOLD.r, hud.GOLD.g, hud.GOLD.b, 0.7), false, 2.0)
		hud._text(BUTTONS[i], b.get_center() + Vector2(0, 8), 20, Color.WHITE)
	hud._text("Changes apply as soon as you resume, and stay for later fights until RESET.", Vector2(s.x * 0.5, (r.buttons[0] as Rect2).end.y + 30.0), 16, Color(1, 1, 1, 0.6))

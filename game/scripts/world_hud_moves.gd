extends RefCounted

## Open on demand so the reference costs no memory on an unopened phone HUD.
const Look := preload("res://scripts/look.gd")
const Arts := preload("res://scripts/duel_arts.gd")  # the surge of each family (it names no duel)
const BONE := Color("#EFE5D3")
const MARK := Color("#E33B35")
var h: WorldHud


func _init(hud: WorldHud) -> void:
	h = hud


## The switch for the one-time guidance (overworld_hints.gd).
func _hints() -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 215, p.position.y + 24, 170, 46)


## The music's and the effects' levels (music.gd), which only a duel's pause page had.
func _sound(i: int) -> Rect2:
	var r := _hints()
	return Rect2(r.end.x + 10 + i * 200.0, r.position.y, 190, r.size.y)


func press(pos: Vector2) -> bool:
	for i in 2:
		if h._tap(_sound(i)).has_point(pos):
			Music.call([&"cycle_music", &"cycle_sfx"][i])
			h.queue_redraw()
			return true
	if not h._tap(_hints()).has_point(pos):
		return false
	(load("res://scripts/overworld_hints.gd") as GDScript).call(&"flip")
	h.queue_redraw()
	return true


func draw(s: Vector2) -> void:
	var p := h._shade(s)
	var touch := Look.touch()
	var pad := Look.pad()
	var left := [
		["MOVE", "Left stick" if touch else "W A S D", "Hold a straight run to sprint."],
		["LOOK", "Drag on the right" if touch else "Drag the mouse", "Turn to frame a road or a foe."],
		["USE", "Tap the action" if touch else "E  /  Enter", "Talk, gather, fight. In a page: arrows, Enter." if not touch else "Talk, gather, fight or work a station."],
		["CROSS", "Dash  /  Jump" if touch else "Shift  /  Space", "Jump again in the air. A run adds height."],
		["FIND", "Tap the ember line" if touch else "G  /  J  /  M", "Follow the embers, read quests or open the map."],
		["GEAR", "Bag  /  Skills" if touch else "I  /  K", "Blade opens weapons. Guard opens armour."],
		["SHOOT", "Hold the bow, let go" if touch else "Hold R or right mouse  /  F", "A full draw hits hardest. F casts your spell."],
		["CLAN", "Clan  /  Build" if touch else "C  /  B", "Found a clan and claim land, then build on it."]
	]
	var right := [
		["CUT", "Swipe" if touch else "Drag  /  Arrow keys", "Chain cuts while the foe recovers."],
		["PARRY", "Match the arrow", "Wait for white. Swipe up to deflect a shot."],
		["BLOCK", "Hold still or hold shield" if touch else "Hold Space", "Release before you dodge or swing."],
		["DODGE", "Tap a side or its button" if touch else "A  /  D", "Go opposite a side arrow. Sidestep thrusts."],
		["BREAK", "Fill their posture", "Parry to break guard. Swipe when open to execute."],
		["SURVIVE", "Use the flask" if touch else "Q  flask   F  surge   P  pause", "Dodge the red circle. Let the diamonds refill."],
		["ESCAPE", "Tap SLIP AWAY" if touch else "X", "Agility as high as their level. They give chase."],
		["MORE", "Bow, spell, foe's mark" if touch else "R shoot   C spell   TAB foe", "Here F is your surge and C your spell; on the land F casts."]
	]
	if pad:
		left.pop_back()
		right.pop_back()
		for i in 7:
			left[i][1] = ["Left stick", "Right stick", "X", "B  /  A", "L3  /  LB", "Y  /  RB", "Hold RT, let go"][i]
			right[i][1] = ["X or flick right stick", "Match the arrow", "Hold A", "LB  /  RB", "Fill their posture", "LT  flask   Y  surge   Start  pause", "L3"][i]
	h._text("MOVES", p.position + Vector2(32, 61), 40, BONE, false)
	h._text("Tap to return" if touch else "B     RETURN" if pad else "H   /   ESC     RETURN", Vector2(p.end.x - 270, p.position.y + 54), 17, BONE, false, 180)
	h._close_button(h._close_rect())
	h._box(_hints())
	h._text("HINTS: OFF" if Run.data.settings.get("hints_off", false) else "HINTS: ON", _hints().get_center() + Vector2(0, 7), 18, Color.WHITE)
	var w := (p.size.x - 96.0) * 0.5
	var step := (p.size.y - 166.0) / left.size()
	for i in 2:
		h._box(_sound(i))
		h._text(["MUSIC: ", "EFFECTS: "][i] + Music.level_name([Music.music_level, Music.sfx_level][i]), _sound(i).get_center() + Vector2(0, 7), 18, Color.WHITE)
	# The weapon in hand: its family's own rule (Tune.FAMILY_TIPS) and surge, under both columns.
	var fam := str(Items.info(str(Run.data.equipped.get("weapon", ""))).get("family", ""))
	h._text("YOUR " + str(load("res://scripts/combat_tune.gd").FAMILY_TIPS.get(fam, "")), Vector2(p.position.x + 32, p.end.y - 27), 16, Color("#FF8551"), false, p.size.x - 64)
	h._text(Arts.tip(fam), Vector2(p.position.x + 32, p.end.y - 8), 16, Color("#FF8551"), false, p.size.x - 64)
	for col in 2:
		var x := p.position.x + 32 + col * (w + 32)
		var y := p.position.y + 86
		if h._paper:
			h.explore.InkUi.stroke(h, Rect2(x - 6, y - 4, w * 0.6, 42), h.explore.InkUi.NAVY, 3 + col, 1.0, "bag ")
			h._dark.append(Rect2(x, y, w, 34))
		else:
			h.draw_rect(Rect2(x, y, w, 34), Color("#69161F"))
		h._text("ON THE LAND" if col == 0 else "IN A DUEL", Vector2(x + 12, y + 24), 20, BONE, false)
		for i in left.size():
			var row: Array = left[i] if col == 0 else right[i]
			var top := y + 34 + i * step
			h._diamond(Vector2(x + 8, top + 0.34 * step), 5, MARK)
			h._text(row[0], Vector2(x + 24, top + 0.42 * step), 20, BONE, false, w * 0.34)
			h._text(row[1], Vector2(x + w * 0.42, top + 0.42 * step), 19, Color("#FF8551"), false, w * 0.56)
			h._text(row[2], Vector2(x + 24, top + 0.79 * step), 17, Color(1, 1, 1, 0.85), false, w - 32)
			h.draw_line(Vector2(x, top + step), Vector2(x + w, top + step), Color(1, 1, 1, 0.14))

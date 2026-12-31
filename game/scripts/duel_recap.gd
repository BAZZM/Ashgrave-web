extends RefCounted

const Look := preload("res://scripts/look.gd")

## Draw only after combat. No extra process, input handler, game state or viewport.
const BONE := Color("#f6ecd9")
const MUTED := Color("#c7bcb3")
const RED := Color("#ef5143")
const GOLD := Color("#ffc27d")
const BLUE := Color("#a1d4ef")
const INK := Color("#171316")


const LESSONS := {
	"heavy": ["HEAVY CUT", "A heavy swing got through.", "Parry on white or dodge to avoid it."],
	"crush": ["GUARD CRUSHED", "A heavy blow went through your guard.", "Parry the cut or dodge away from it."],
	"guard": ["GUARD BROKEN", "Your guard ran out on the last hit.", "Time a fresh block or parry the next cut."],
	"shot": ["RETURN FIRE", "Swipe up just before the shot lands.", "A perfect deflection sends it back."],
	"slam": ["GROUND SLAM", "Dodge as the red circle fills.", "Cut back as the foe lands."],
	"thrust": ["THRUST", "A thrust cannot be parried.", "Dodge to either side just before impact."],
	"left": ["DODGE LEFT", "A cut came from your right.", "Dodge left to slip past that swing."],
	"right": ["DODGE RIGHT", "A cut came from your left.", "Dodge right to slip past that swing."],
	"feint": ["DELAYED CUT", "The foe paused during the swing.", "Wait for the arrow to turn white."],
}


func _lesson(st: Dictionary, ranged: bool, rw: Dictionary) -> Array:
	if LESSONS.has(rw.get("last_hit", "")):
		return LESSONS[rw.last_hit]
	if st.hits_taken > 0 and ranged and st.perfect == 0:
		return ["DEFLECT THE SHOT", "Swipe up just as the shot reaches you.", "A perfect deflection sends it back."]
	if st.hits_taken > 0 and st.parries == 0:
		return ["READ THE ARROW", "Wait until the arrow turns white.", "Drag in its direction to parry the cut."]
	if st.hits_taken > 0 and st.dodges == 0:
		return ["SAVE A DODGE", "Sidestep a thrust or a red slam circle.", "Watch the diamonds refill before moving again."]
	if st.get("glances", 0) > 0:
		return ["GLANCING BLOWS", "Your armour softened %d incoming hit%s." % [st.glances, "" if st.glances == 1 else "s"], "Time a parry to stop the next cut."]
	if st.execs > 0:
		return ["FINISHING CUT", "You found an opening and executed.", "Parries fill posture for another guard break."]
	if st.parries > 0 and st.perfect == 0:
		return ["PERFECT TIMING", "Your parry stopped the blow. Try waiting", "a little longer, until just before impact."]
	if st.perfect > 0:
		return ["PERFECT PARRY", "You caught the attack at the last instant.", "Cut back while the foe recovers."]
	return ["BREAK THEIR GUARD", "Parry to fill the posture bar.", "Drag to execute when the opening appears."]


func _line(h, value: String, p: Vector2, px: int, col: Color, width: float, fade: float, center := false) -> void:
	var w: float = h._font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	h._text(value, p, px, Color(col, fade), center, minf(1.0, width / maxf(1.0, w)))


func draw(h, s: Vector2, win: bool, age: float) -> void:
	var d: Duel = h.duel
	var rw := d.reward
	var st := d.stats
	var a := clampf(age * 3.5, 0.0, 1.0)
	var w := minf(1040.0, s.x - 76.0)
	var left := (s.x - w) * 0.5
	var top := (s.y - 594.0) * 0.5
	var x := left + 36.0
	var y := top + 72.0
	var accent := GOLD if win else RED
	h.draw_rect(Rect2(Vector2.ZERO, s), Color(0.025, 0.013, 0.021, a * 0.66))
	h.draw_rect(Rect2(left, top, w, 594), Color(INK, a * 0.97))
	h.draw_rect(Rect2(left, top, w, 4), Color(RED, a))
	var title := "VICTORY" if win else ("FALLEN" if d.was_in_tower else "DEFEATED")
	if Look.lean():
		_line(h, title, Vector2(x, y), 60, accent, w * 0.46, a)
	else:
		# Keep the brush title at display size, outside the HUD's small body text cap.
		h.draw_string(h._face(title, 52), Vector2(x, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(accent, a))
	var t := int(st.time)
	var name_: String = d.def.display_name if d.slain.size() < 2 else "%d FOES DEFEATED" % d.slain.size()
	_line(h, name_, Vector2(left + w * 0.76, y - 25), 26, BONE, w * 0.40, a, true)
	var clock := "%d:%02d" % [t / 60, t % 60]
	_line(h, ("FLAWLESS    •    " if rw.get("flawless", false) else "") + clock, Vector2(left + w * 0.76, y + 5), 19, accent, w * 0.4, a, true)
	var labels := ["PARRIES", "PERFECT", "DODGES", "BEST COMBO", "HITS TAKEN", "EXECUTIONS"]
	var counts := [st.parries, st.perfect, st.dodges, st.best_combo, st.hits_taken, st.execs]
	h.draw_rect(Rect2(left, top + 104, w, 98), Color(Color("#302428"), a))
	for i in labels.size():
		var at := Vector2(left + (i + 0.5) * w / 6.0, top + 148)
		_line(h, str(counts[i]), at, 32, GOLD if i == 1 and int(counts[i]) > 0 else BONE, w / 7.0, a, true)
		_line(h, labels[i], at + Vector2(0, 32), 16, MUTED, w / 7.0, a, true)

	var col := w * 0.5 - 68.0
	var right := left + w * 0.5 + 32.0
	y = top + 247
	h.draw_rect(Rect2(left + w * 0.5, y - 22, 1, 277), Color(MUTED, 0.23 * a))
	var heading := "TRAINING"
	if not win and rw.has("new_rank"):
		heading += "   /   " + str(rw.new_rank).to_upper() + " UNLOCKED"
	_line(h, heading, Vector2(x, y), 22, GOLD, col, a)
	var gains: Array = rw.get("gains", [])
	if gains.is_empty():
		_line(h, "No skill gains this time.", Vector2(x, y + 52), 20, MUTED, col, a)
	for i in gains.size():
		var g: Array = gains[i]
		var lvl := int(g[2])
		var bar := Vector2(x, y + 46 + 48 * i)
		var from_xp := Craft.xp_for(lvl)
		var span := Craft.xp_for(lvl + 1) - from_xp
		var progress := clampf(float(Run.skill_xp(g[4]) - from_xp) / span, 0.0, 1.0) if span > 0 else 1.0
		var f := clampf((age - 0.10 - i * 0.065) * 5.0, 0.0, 1.0)
		_line(h, g[0], bar, 20, BONE, col * 0.31, f)
		_line(h, "+%d XP" % g[1], bar + Vector2(col * 0.34, 0), 19, BLUE, col * 0.33, f)
		_line(h, ("UP TO LV %d" if g[3] else "Level %d") % lvl, bar + Vector2(col * 0.7, 0), 18, GOLD if g[3] else MUTED, col * 0.30, f)
		h.draw_rect(Rect2(bar + Vector2(0, 10), Vector2(col, 4)), Color(MUTED, f * 0.2))
		var current := Run.skill_xp(g[4])
		var prior := clampf(float(current - int(g[1]) - from_xp) / span, 0.0, progress) if span > 0 else 1.0
		var edge := lerpf(prior, progress, f)
		h.draw_rect(Rect2(bar + Vector2(0, 10), Vector2(col * prior, 4)), Color(BLUE, f))
		h.draw_rect(Rect2(bar + Vector2(col * prior, 10), Vector2(col * (edge - prior), 4)), Color(GOLD, f))
		var target := "MAX LEVEL" if lvl >= Craft.MAX_LEVEL else "%d XP to level %d" % [maxi(0, from_xp + span - current), lvl + 1]
		_line(h, target, bar + Vector2(0, 27), 14, MUTED, col, f)

	_line(h, "SPOILS" if win else "AFTERMATH", Vector2(right, y), 22, GOLD, col, a)
	if win:
		_line(h, "+%d garlic" % rw.get("gold", 0), Vector2(right, y + 45), 28, BONE, col, a)
		var drops: Array = rw.get("drops", [])
		if not drops.is_empty():
			var ground := d.host != null and d.host.has_method("lay_loot")
			_line(h, "Walk over the drops to collect them." if ground else "Added to your bag", Vector2(right, y + 78), 18, BLUE, col, a)
			var desc := "   •   ".join(PackedStringArray(drops))
			_line(h, desc, Vector2(right, y + 109), 19, BONE, col, a)
	else:
		var reason := "Bloodline %d takes up the sword." % Run.data.bloodline if d.was_in_tower else str(rw.get("lost_line", "You return to Ballusbag."))
		_line(h, reason, Vector2(right, y + 48), 21, BONE, col, a)
		_line(h, "Your skills and gear endure." if d.was_in_tower else "Nothing is lost.", Vector2(right, y + 82), 19, MUTED, col, a)

	var tip := _lesson(st, d.def.ranged, rw)
	var inset := 0.0
	if rw.has("trophy"):
		tip = ["HOLLOW ASSASSIN", str(rw.trophy[1]) + " earned", "Worn automatically   /   Gear > Lineage"]
		inset = 48.0
	if win and rw.has("new_rank"):
		if rw.has("trophy"):
			tip[2] = str(rw.new_rank) + " unlocked   /   Gear > Lineage"
		else:
			tip = ["LINEAGE UNLOCKED", str(rw.new_rank), "Inspect your new look in Gear > Lineage."]
	var fade := clampf((age - 0.30) * 4.0, 0.0, 1.0)
	h.draw_rect(Rect2(right, y + 138, col, 2), Color(RED, fade * 0.8))
	if inset > 0.0:
		var at := Vector2(right + 18, y + 200)
		h.draw_circle(at, 23, Color(RED, fade * 0.22))
		load("res://scripts/duel_marks.gd").seal(h, rw.trophy[0], at, Color(GOLD, fade))
	_line(h, tip[0], Vector2(right + inset, y + 177), 20, GOLD, col - inset, fade)
	for i in 2:
		_line(h, tip[i + 1], Vector2(right + inset, y + 215 + 29 * i), 19, BONE, col - inset, fade)
	if age > 0.8:
		_line(h, "PRESS A TO CONTINUE" if load("res://scripts/look.gd").pad() else "CLICK OR PRESS ENTER TO CONTINUE" if h._desk() else "TAP TO CONTINUE", Vector2(s.x * 0.5, top + 561), 21, BONE, w - 52, 0.88, true)

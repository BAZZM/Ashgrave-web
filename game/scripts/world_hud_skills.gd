extends RefCounted

## Skills and perks on the HUD (world_hud.gd, screens "skills" and "perks"): every skill's level and progress, a page for each
## with what it gives at 10, 20, 30... (skill_marks.gd; `h.pick` is the one open), and the perk trees (one point per four combat levels and per weapon mastery level).

const Look := preload("res://scripts/look.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const GOLD := Color(1.0, 0.84, 0.55)

var h: WorldHud


func _init(hud: WorldHud) -> void:
	h = hud


## The PERKS button on the skills screen.
func perk_button() -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + (222.0 if Look.cel() else 190.0), p.position.y + 18, 230, 56)


## The boons screen opens from a hearth (REST), in the land and in the tower, once the hero holds a cinder or a boon.
func _boon_rect(i: int) -> Rect2:
	var p := h._panel()
	var w := (p.size.x - 60.0) / 4.0 - 12.0
	return Rect2(p.position.x + 24 + (i % 4) * (w + 16.0), p.position.y + 120 + (i / 4) * 230.0, w, 210)


func press_boons(pos: Vector2) -> void:
	var ids: Array = Run.BOONS.keys()
	for i in ids.size():
		if _boon_rect(i).has_point(pos):
			h._say(Run.buy_boon(ids[i]))
			return
	h._close()


func draw_boons(s: Vector2) -> void:
	var p := h._shade(s)
	h._close_button(h._close_rect())
	h._text("BOONS", p.position + Vector2(28, 60), 38, GOLD, false)
	h._text("%d cinders.  The tower pays them; a boon is kept for good." % int(Run.data.cinders), Vector2(p.get_center().x + 80, p.position.y + 54), 17, Color(1, 1, 1, 0.75), true, p.size.x - 320)
	var ids: Array = Run.BOONS.keys()
	for i in ids.size():
		var info: Dictionary = Run.BOONS[ids[i]]
		var r := _boon_rect(i)
		var have := Run.boon(ids[i])
		var full := have >= int(info.max)
		var can := not full and int(Run.data.cinders) >= Run.boon_cost(ids[i])
		h._box(r, have > 0)
		h._text(info.name, Vector2(r.get_center().x, r.position.y + 44), 24, GOLD if have > 0 else Color(1, 1, 1, 0.9))
		h._text(info.desc, Vector2(r.get_center().x, r.position.y + 82), 17, Color(1, 1, 1, 0.8), true, r.size.x - 20)
		h._text("%d of %d" % [have, int(info.max)], Vector2(r.get_center().x, r.position.y + 132), 30, Color.WHITE)
		h._text("FULL" if full else ("%d CINDER%s" % [Run.boon_cost(ids[i]), "" if Run.boon_cost(ids[i]) == 1 else "S"]), Vector2(r.get_center().x, r.position.y + 176), 16, Color(0.5, 1.0, 0.6) if can or full else Color(1, 1, 1, 0.5))
	h._text(h._note if h._note_age < 2.5 else Look.tap("Tap a boon to kindle it.  Tap outside to close"), Vector2(p.get_center().x, p.end.y - 18), 17, Color(1, 1, 1, 0.85))


func _perk_rect(i: int) -> Rect2:
	var p := h._panel()
	var w := (p.size.x - 60.0) / 3.0 - 12.0
	return Rect2(p.position.x + 24 + (i / 3) * (w + 18.0), p.position.y + 150 + (i % 3) * 150.0, w, 132)


func press_perks(pos: Vector2) -> void:
	var ids: Array = Craft.PERKS.keys()
	for i in ids.size():
		if _perk_rect(i).has_point(pos):
			h._say(Run.buy_perk(ids[i]))
			return
	h._close()


static func _unlock(id: String, level: int) -> String:
	if id in ["blade", "guard"]:
		var tier := Items.next_tier(id, level)
		if tier > 0:
			return "Lv %d • Tier %s %s" % [Items.LADDER.levels[tier - 1], Items.LADDER.names[tier - 1], "weapons" if id == "blade" else "armour"]
		return "Master weapons for perks" if id == "blade" else "Build a three-piece set"
	var recipe := Craft.next_recipe(id, level)
	if not recipe.is_empty():
		return "Lv %d • %s" % [recipe.level, Craft.label(recipe)]
	var next_node := {}
	for node: Dictionary in Land.NODES.values():
		if node.skill == id and int(node.level) > level and (next_node.is_empty() or int(node.level) < int(next_node.level)):
			next_node = node
	if not next_node.is_empty():
		return "Lv %d • %s" % [next_node.level, next_node.label]
	return ""


func _cell(i: int) -> Rect2:
	var p := h._panel()
	var w := (p.size.x - 60.0) / 5.0 - 10.0
	return Rect2(p.position.x + 24 + (i % 5) * (w + 12.0), p.position.y + 96 + (i / 5) * 178.0, w, 164)


func _back() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 330, p.position.y + 22, 210, 52)


## What can be pressed (desk_spots.gd).
func spots() -> Array:
	if h.pick != "":
		return [_back().get_center(), h._close_rect().get_center()]
	return range(Craft.SKILLS.size()).map(func(i: int) -> Vector2: return _cell(i).get_center()) + [perk_button().get_center(), h._close_rect().get_center()]


## A tap on a skill opens its page; on that page a tap goes back to them all. False: the tap is for somebody else.
func press_skills(pos: Vector2) -> bool:
	if h.pick != "":
		if h._tap(h._close_rect()).has_point(pos):
			return false
		h.pick = ""
		return true
	for i in Craft.SKILLS.size():
		if _cell(i).has_point(pos):
			h.pick = Craft.SKILLS.keys()[i]
			return true
	return false


## One skill: what each level gives, its seven marks (the reached ones inked, the next one lit with the way to it), what it
## opens next, and for the gathering ones the odd things found so far (finds.gd).
func _draw_marks(s: Vector2, id: String) -> void:
	var p := h._shade(s)
	var lvl := Run.skill(id)
	var x := p.position.x + 36.0
	var xp := Run.skill_xp(id)
	h._text(Craft.SKILLS[id].name.to_upper(), Vector2(x, p.position.y + 62), 38, GOLD, false)
	h._text("Level %d" % lvl, Vector2(x + 330.0, p.position.y + 60), 26, Color.WHITE, false)
	h._box(_back())
	h._text("ALL SKILLS", _back().get_center() + Vector2(0, 7), 18, Color.WHITE)
	h._close_button(h._close_rect())
	h._text(Run.Marks.each(id), Vector2(x, p.position.y + 100), 18, Color(1, 1, 1, 0.8), false, p.size.x - 72.0)
	var at := Run.Marks.levels()
	var all := Run.Marks.of(id)
	var next := at.size()
	for i in at.size():
		if lvl < int(at[i]):
			next = i
			break
	for i in at.size():
		var r := Rect2(x - 8.0, p.position.y + 118 + i * 56.0, p.size.x - 56.0, 52)
		var have := i < next
		var faint := Color(1, 1, 1, 1.0 if have else 0.95 if i == next else 0.45)
		if h._paper:
			if i == next:
				InkUi.stroke(h, r, InkUi.BRASS, 4, 0.34, "bag ")
			InkUi.seal(h, r.position + Vector2(34, 26), 21.0, "", false, InkUi.RED if have else InkUi.NAVY, 1.0 if have else 0.75 if i == next else 0.35)
			InkUi.words(h, h._font, str(int(at[i])), r.position + Vector2(34, 33), 19, InkUi.PAPER, -1.0, true)
			InkUi.rule(h, Vector2(r.position.x + 64.0, r.end.y + 1.0), r.size.x - 72.0)
		else:
			h._box(r, i == next)
			h._text(str(int(at[i])), r.position + Vector2(34, 34), 20, GOLD)
		h._text(str(all[i][0]), r.position + Vector2(74, 33), 22, faint, false, 390.0)
		h._text(Run.Marks.text(all[i]), r.position + Vector2(484, 32), 18, faint, false, r.size.x - 484.0 - (190.0 if i == next else 20.0))
		if i == next:
			h._text("%s XP to go" % InkUi.count(Craft.xp_for(int(at[i])) - xp), Vector2(r.end.x - 96.0, r.position.y + 32), 17, Color(0.5, 1.0, 0.6), true, 170.0)
	var y := p.position.y + 118 + at.size() * 56.0 + 30.0
	var opens := _unlock(id, lvl)
	h._text("Opens next:  %s" % opens if opens != "" else "You have opened all it has.", Vector2(x, y), 18, Color(1, 1, 1, 0.9), false, p.size.x - 72.0)
	if Craft.SKILLS[id].group == "Gathering" and ResourceLoader.exists("res://scripts/finds.gd"):
		var found: Array = (load("res://scripts/finds.gd") as GDScript).call(&"seen", id)
		h._text("Found while at it:  %s" % ",   ".join(found), Vector2(x, y + 30.0), 18, Color(1, 1, 1, 0.9), false, p.size.x - 72.0)


func draw_skills(s: Vector2) -> void:
	if h.pick != "":
		_draw_marks(s, h.pick)
		return
	var p := h._shade(s)
	h._close_button(h._close_rect())
	h._text("SKILLS", p.position + Vector2(28, 60), 38, GOLD, false)
	h._box(perk_button(), Run.perk_points() > 0)
	h._text("PERKS (%d to spend)" % Run.perk_points(), perk_button().get_center() + Vector2(0, 7), 18, Color.WHITE)
	h._text(Look.tap("Combat %d     Total level %d     Tap a skill to read it") % [Run.combat_level(), Run.total_level()], Vector2(p.end.x - 300, p.position.y + 54), 20, Color(1, 1, 1, 0.75))
	var ids: Array = Craft.SKILLS.keys()
	for i in ids.size():
		var id: String = ids[i]
		var r := _cell(i)
		var lvl := Run.skill(id)
		h._box(r, lvl > 1 and not h._paper)
		h._text(Craft.SKILLS[id].name, Vector2(r.get_center().x, r.position.y + 34), 22, GOLD, true, r.size.x - 16)
		h._text(Craft.SKILLS[id].group, Vector2(r.get_center().x, r.position.y + 56), 13, Color(1, 1, 1, 0.5))
		var unlock := _unlock(id, lvl)
		if not h._paper:
			h._text(str(lvl), Vector2(r.get_center().x, r.position.y + 105), 44, Color.WHITE)
			if unlock != "":
				h._text(unlock, Vector2(r.get_center().x, r.position.y + 123), 14, GOLD, true, r.size.x - 16)
		var lo := Craft.xp_for(lvl)
		var hi := Craft.xp_for(lvl + 1)
		var capped := lvl >= Craft.MAX_LEVEL
		var frac := 1.0 if capped else clampf(float(Run.skill_xp(id) - lo) / float(hi - lo), 0.0, 1.0)
		if h._paper:
			# The level in a ring that closes as the next one nears.
			var mid := Vector2(r.get_center().x, r.position.y + 92)
			InkUi.progress(h, mid, 29.0, frac)
			h._text(str(lvl), mid + Vector2(0, 10), 28, Color.WHITE)
			h._text(unlock, Vector2(mid.x, r.position.y + 140), 14, GOLD, true, r.size.x - 16)
			h._text("Mastered" if capped else "%d XP to next" % (hi - Run.skill_xp(id)), Vector2(mid.x, r.end.y - 8), 12, Color(1, 1, 1, 0.6))
			continue
		var bar := Rect2(r.position.x + 14, r.end.y - 30, r.size.x - 28, 8)
		h.draw_rect(bar, Color(0, 0, 0, 0.6))
		h.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color(0.5, 0.9, 0.5))
		h._text("Mastered" if capped else "%d XP to next" % (hi - Run.skill_xp(id)), Vector2(r.get_center().x, r.end.y - 6), 12, Color(1, 1, 1, 0.6))


func draw_perks(s: Vector2) -> void:
	var p := h._shade(s)
	h._close_button(h._close_rect())
	h._text("PERKS", p.position + Vector2(28, 60), 38, GOLD, false)
	h._text("%d to spend.  One point per four combat levels, and one per weapon mastery level." % Run.perk_points(), Vector2(p.get_center().x + 80, p.position.y + 54), 17, Color(1, 1, 1, 0.75), true, p.size.x - 320)
	var ids: Array = Craft.PERKS.keys()
	for i in ids.size():
		var info: Dictionary = Craft.PERKS[ids[i]]
		var r := _perk_rect(i)
		if i % 3 == 0:
			h._text(info.tree.to_upper(), Vector2(r.get_center().x, r.position.y - 16), 20, GOLD)
		var have := Run.perk(ids[i])
		var open_now: bool = info.needs == "" or Run.perk(info.needs)
		h._box(r, have)
		h._text(info.name, Vector2(r.get_center().x, r.position.y + 40), 24, GOLD if have else Color(1, 1, 1, 0.9 if open_now else 0.4))
		h._text(info.desc, Vector2(r.get_center().x, r.position.y + 74), 17, Color(1, 1, 1, 0.8 if open_now else 0.35), true, r.size.x - 20)
		h._text("LEARNED" if have else (Look.tap("TAP TO LEARN") if open_now else "LOCKED"), Vector2(r.get_center().x, r.position.y + 110), 15, Color(0.5, 1.0, 0.6) if have else Color(1, 1, 1, 0.6))
	h._text(h._note if h._note_age < 2.5 else Look.tap("Tap outside a perk to close"), Vector2(p.get_center().x, p.end.y - 18), 17, Color(1, 1, 1, 0.85))

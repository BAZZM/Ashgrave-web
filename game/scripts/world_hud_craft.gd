extends RefCounted

## A crafting station and the trader on the HUD (world_hud.gd, screens "craft" and "store"): the recipes of one skill
## (`craft_skill`), or the materials in the pack to sell, fifteen to a page.

const Look := preload("res://scripts/look.gd")
const Art := preload("res://scripts/art.gd")  # Midjourney art read at run time; null (and the drawn look) when a file is missing
const GOLD := Color(1.0, 0.84, 0.55)

var h: WorldHud


func _init(hud: WorldHud) -> void:
	h = hud


func _rows() -> Array:
	if h.screen == "craft":
		return Craft.recipes_for(h.craft_skill)
	var out: Array = []
	for m in Craft.MATS:
		if Run.mat(m) > 0:
			out.append(m)
	return out


func _row_rect(i: int) -> Rect2:
	var p := h._panel()
	var w := (p.size.x - 60.0) / 3.0 - 10.0
	return Rect2(p.position.x + 24 + (i % 3) * (w + 15.0), p.position.y + 96 + (i / 3) * 100.0, w, 90)


func _page_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 250, p.position.y + 14, 150, 60)


func press(pos: Vector2) -> void:
	if h._tap(h._close_rect()).has_point(pos):
		h._close()
		return
	var rows := _rows()
	var page := h.page
	if rows.size() > 15 and _page_rect().has_point(pos):
		h.page = (page + 1) % int(ceil(rows.size() / 15.0))
		return
	for i in mini(15, rows.size() - page * 15):
		if not _row_rect(i).has_point(pos):
			continue
		var row: Variant = rows[page * 15 + i]
		if h.screen == "craft":
			var why := Craft.blocker(row)
			if why != "":
				h._say(why + ".")
			elif Craft.make(row):
				Sfx.ui("craft")
				h._say("Made: %s." % Craft.label(row))
				if row.out.has("item"):
					Run.equip(row.out.item)
					h.world.refresh_hero()
		else:
			var n := mini(Run.mat(row), 5)
			var gold := n * int(Craft.MATS[row].price)
			Run.add_mat(row, -n)
			Run.data.gold += gold
			Sfx.ui("coin")
			Run.save()
			h._say("Sold %d for %d garlic." % [n, gold])
		return


func draw(s: Vector2) -> void:
	var p := h._shade(s)
	var craft_skill := h.craft_skill
	var page := h.page
	var crafting := h.screen == "craft"
	var title := "%s  (level %d)" % [Craft.SKILLS[craft_skill].name.to_upper(), Run.skill(craft_skill)] if crafting else "TRADER: SELL"
	h._text(title, p.position + Vector2(28, 60), 36, GOLD, false)
	h._close_button(h._close_rect())
	var rows := _rows()
	if rows.size() > 15:
		h._box(_page_rect())
		h._text("MORE", _page_rect().get_center() + Vector2(0, 8), 22, Color.WHITE)
	if rows.is_empty():
		h._text("Your pack is empty. Gather in the land, then sell here.", p.get_center(), 22, Color(1, 1, 1, 0.6))
	for i in mini(15, rows.size() - page * 15):
		var r := _row_rect(i)
		var row: Variant = rows[page * 15 + i]
		if crafting:
			var why := Craft.blocker(row)
			h._box(r, why == "")
			var cx := _row_icon(_made_by(row), r)
			h._text(Craft.label(row), r.position + Vector2(14 + cx, 30), 20, GOLD if why == "" else Color(1, 1, 1, 0.75), false, r.size.x - 110 - cx)
			h._text("Lv %d" % row.level, Vector2(r.end.x - 44, r.position.y + 30), 17, Color(0.5, 1.0, 0.6) if Run.skill(craft_skill) >= int(row.level) else Color(1.0, 0.45, 0.4))
			h._text(Craft.inputs_text(row), r.position + Vector2(14 + cx, 56), 14, Color(1, 1, 1, 0.8), false, r.size.x - 28 - cx)
			h._text("MAKE   +%d XP" % row.xp if why == "" else why, r.position + Vector2(14 + cx, 80), 14, Color(0.5, 1.0, 0.6) if why == "" else Color(1.0, 0.6, 0.5), false, r.size.x - 28 - cx)
		else:
			h._box(r)
			var info: Dictionary = Craft.MATS[row]
			var mx := _row_icon(row, r)
			h._text("%s  x%d" % [info.name, Run.mat(row)], r.position + Vector2(14 + mx, 34), 20, GOLD, false, r.size.x - 28 - mx)
			h._text(Look.tap("Tap to sell up to 5 at %d garlic each") % info.price, r.position + Vector2(14 + mx, 64), 14, Color(1, 1, 1, 0.75), false, r.size.x - 28 - mx)
	var foot := "%d garlic" % Run.data.gold
	if crafting:
		foot = "Tools: %s axe, %s pick.   Arrows %d.   Flasks %d." % [Craft.TOOL_NAMES[int(Run.data.tools.axe)], Craft.TOOL_NAMES[int(Run.data.tools.pick)], Run.mat("arrow"), Run.data.potions]
	if h._note_age < 2.5:
		foot = h._note
	h._text(foot, Vector2(p.get_center().x, p.end.y - 20), 18, Color(1, 1, 1, 0.9), true, p.size.x - 80)


func _row_icon(id: String, r: Rect2) -> float:
	return 66.0 if id != "" and Art.draw_item(h, id, Rect2(r.position + Vector2(6, 13), Vector2(64, 64))) else 0.0


## What a recipe makes, as an art.json key: an item, a material or "flask" ("" for a tool, which has no icon).
static func _made_by(r: Dictionary) -> String:
	var out: Dictionary = r.out
	if out.has("item"):
		return out.item
	if out.has("mat"):
		return out.mat
	if out.has("flask"):
		return "flask"
	return ""

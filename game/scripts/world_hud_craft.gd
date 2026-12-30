extends RefCounted

## A crafting station and the trader on the HUD (world_hud.gd, screens "craft" and "store"): the recipes of one skill
## (`craft_skill`), or the materials in the pack to sell, fifteen to a page.

const Look := preload("res://scripts/look.gd")
const Art := preload("res://scripts/art.gd")  # Midjourney art read at run time; null (and the drawn look) when a file is missing
const GOLD := Color(1.0, 0.84, 0.55)
const SOURCES := {
	"bone": "Field Thralls", "raw_meat": "Gibbet Wood poachers", "hide": "Gibbet Wood poachers and bandits",
	"grave_dust": "Field Thralls and Bog Wights", "rook_feather": "Barrow Knights and tower elites",
	"cinder": "Ruin Keepers", "bogroot": "Bog Wights and Mire Hexers",
	"iron_ore": "Stone Brutes", "ember_ore": "Stone Brutes and floor III lesser foes",
	"copper_nails": "Anvil (Smithing 1)", "iron_rivets": "Anvil (Smithing 6) or Stone Brutes",
	"ember_studs": "Anvil (Smithing 14) or Pyre Guards",
	"gritstone": "Any ore rock, now and then", "red_thread": "Sutra Readers and Kingsrubble's foes",
	"tally_page": "Bandits and poachers", "wolf_fang": "Hounds, rustlers and boggarts", "drowned_rosary": "Bog Wights and Mire Hexers",
	"broken_blade": "Tower elites, Stone Brutes and sohei", "choir_fork": "Kingsrubble's foes, and the Precentor", "lung_pipe": "Pyre Guards and Tenders",
	"cinder_vial": "The halls' masters, and seldom the graves", "ember_glass_blade": "Big Gaz and the Peregrine, seldom the Ashlands' foes"
}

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


static func _source(id: String) -> String:
	var source: String = SOURCES.get(id, "")
	for node: Dictionary in Land.NODES.values():
		if node.mat == id:
			var gather := "%s (%s %d)" % [node.label, Craft.SKILLS[node.skill].name, node.level]
			return gather if source == "" else "%s or %s" % [gather, source]
	return source


static func _result(row: Dictionary) -> String:
	var out: Dictionary = row.out
	if out.has("item"):
		return ("Equip at %s" % Items.gate_label(out.item)) if not Run.can_use(out.item) else Items.describe(out.item)
	if out.has("tool"):
		return "Gather faster and succeed more often"
	if out.has("flask"):
		return "Restores up to %d fight flask%s" % [out.flask, "" if int(out.flask) == 1 else "s"]
	if out.has("oil"):
		return "%s edge for %d fights" % [str(out.oil).capitalize(), out.fights]
	if out.has("whetstone"):
		return "Hones an edge past its second step"
	if Craft.MATS[out.mat].has("does"):
		return Run.making().call(&"words", out.mat)
	if out.mat == "tonic":
		return "Start the next fight with a full surge"
	return "Makes %d  •  +%d XP" % [out.n, int(round(row.xp * Craft.XP_RATE))]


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
				var need := Craft.missing_material(row)
				if need != "" and why != "Already owned":
					h._say("%s ×%d  •  %s" % [Craft.MATS[need].name, int(row["in"][need]) - Run.mat(need), _source(need)])
				else:
					h._say(why + ".")
			elif Craft.make(row):
				Sfx.ui("craft")
				h.made = _made_by(row)
				var note := "Made %s  •  +%d XP" % [Craft.label(row), int(round(row.xp * Craft.XP_RATE))]
				if row.out.has("item"):
					if Run.can_use(row.out.item):
						Run.equip(row.out.item)
						h.world.refresh_hero()
					else:
						note += "  •  In your pack until %s" % Items.gate_label(row.out.item)
				h._say(note)
		else:
			var n := mini(Run.mat(row), 5)
			var gold := n * int(Craft.MATS[row].price)
			Run.add_mat(row, -n)
			Run.sold_add(row, n)
			Run.data.gold += gold
			h.page = mini(h.page, maxi(0, int((_rows().size() - 1) / 15)))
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
		h._text("%d / %d  ›" % [page + 1, int(ceil(rows.size() / 15.0))], _page_rect().get_center() + Vector2(0, 8), 22, Color.WHITE)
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
			var detail := _result(row)
			if why == "Already owned" or why == "Flasks are full":
				detail = why
			elif why == "Missing materials":
				detail = Look.tap("Tap for material sources")
			# Two lines where one would have to shrink to be got in (what a bow does).
			var said: Array = h._wrap(detail, 13, r.size.x - 28 - cx).slice(0, 2)
			for k in said.size():
				h._text(said[k], r.position + Vector2(14 + cx, 80 if said.size() == 1 else 71 + k * 14), 14 if said.size() == 1 else 13, Color(0.5, 1.0, 0.6) if why == "" else Color(1.0, 0.75, 0.55), false, r.size.x - 28 - cx)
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
	if h._paper:
		# On paper the picture stands alone, without its frame.
		var t: Texture2D = Art.icon(id) if id != "" else null
		if t != null:
			h.draw_texture_rect(t, Rect2(r.position + Vector2(6, 13), Vector2(64, 64)), false)
		return 66.0 if t != null else 0.0
	return 66.0 if id != "" and Art.draw_item(h, id, Rect2(r.position + Vector2(6, 13), Vector2(64, 64))) else 0.0


## What a recipe makes, as an art.json key: an item, a material "flask", or a tool with its tier ("axe1").
static func _made_by(r: Dictionary) -> String:
	var out: Dictionary = r.out
	if out.has("item"):
		return out.item
	if out.has("mat"):
		return out.mat
	if out.has("flask"):
		return "flask"
	if out.has("whetstone"):
		return "whetstone"
	if out.has("tool"):
		return "%s%d" % [out.tool[0], int(out.tool[1])]
	if out.has("oil"):
		return "oil_%s" % out.oil
	return ""

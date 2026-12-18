extends RefCounted

## The bag and the smith on the HUD (world_hud.gd, screens "bag" and "shop"): gear by slot as cards, equipping,
## buying, selling (40% of the price), honing the weapon, flasks; the hero's combat figures beside it.

const Look := preload("res://scripts/look.gd")
const Art := preload("res://scripts/art.gd")  # Midjourney art read at run time; null (and the drawn look) when a file is missing
const GOLD := Color(1.0, 0.84, 0.55)
const SLOT_NAMES := {"weapon": "WEAPONS", "helm": "HELMS", "armour": "ARMOUR", "shield": "SHIELDS", "ring": "RINGS", "ranged": "RANGED", "spell": "SPELLS", "supplies": "SUPPLIES"}

var h: WorldHud


func _init(hud: WorldHud) -> void:
	h = hud


func _tabs() -> Array:
	var out: Array = Items.SLOTS.duplicate()
	if h.screen == "shop":
		out.append("supplies")
	return out


func _tab_rect(i: int) -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 16, p.position.y + 88 + i * 54.0, 150, 46)


func _items() -> Array:
	if h.tab == "supplies":
		return ["flask"]
	var out: Array = []
	for id in Items.for_slot(h.tab):
		# Loot-only gear (items.json "loot": true, such as Jamsheed's maul) is never in the smith's stock; the smith's
		# weapon rack still shows it, as the ladder's found-only rungs, so the player sees what to hunt.
		var found_only: bool = Items.info(id).get("loot", false)
		if Run.data.inventory.has(id) or (h.screen == "shop" and (not found_only or h.tab == "weapon")):
			out.append(id)
	if h.tab == "weapon":
		# The ladder, lowest tier first (a stable sort: items.json order within a tier). The smith shows the rung you
		# have just opened and the next one, locked, so the rack fits and says what comes next; owned weapons always show.
		var top := 1
		for t in range(1, (Items.LADDER.levels as Array).size() + 1):
			if Run.skill("blade") >= int((Items.LADDER.levels as Array)[t - 1]):
				top = t
		var by_tier: Array = []
		for t in range(1, (Items.LADDER.levels as Array).size() + 1):
			for id in out:
				if Items.tier(id) == t and ((t >= top and t <= top + 1) or Run.data.inventory.has(id)):
					by_tier.append(id)
		out = by_tier
	return out


func _card_rect(i: int) -> Rect2:
	var p := h._panel()
	var avail := p.size.x - 200.0
	var cols := 2 if avail >= 540.0 else 1
	var w := (avail - 14.0 * (cols - 1)) / cols
	return Rect2(p.position.x + 182 + (i % cols) * (w + 14.0), p.position.y + 88 + (i / cols) * 104.0, w, 96)


func _sell_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 470, p.position.y + 14, 170, 56)


func press(pos: Vector2) -> void:
	if h._tap(h._close_rect()).has_point(pos):
		h._close()
		return
	if h.screen == "shop" and _sell_rect().has_point(pos):
		h.sell_mode = not h.sell_mode
		h._say(Look.tap("Tap gear you own to sell it.") if h.sell_mode else "Buying and equipping.")
		return
	var tabs := _tabs()
	for i in tabs.size():
		if _tab_rect(i).has_point(pos):
			h.tab = tabs[i]
			return
	var items := _items()
	for i in items.size():
		if _card_rect(i).has_point(pos):
			_use(items[i])
			return


func _use(id: String) -> void:
	var tab := h.tab
	if id == "flask":
		if int(Run.data.potions) >= Items.MAX_FLASKS:
			h._say("You can carry no more flasks.")
		elif int(Run.data.gold) < Items.FLASK_PRICE:
			h._say("Not enough garlic.")
		else:
			Run.data.gold -= Items.FLASK_PRICE
			Run.data.potions += 1
			Run.save()
		return
	if not Run.data.inventory.has(id) and Items.info(id).get("loot", false):
		h._say("Found only. Drops from %s." % Items.info(id).get("drops", "the land's foes"))
		return
	if not Run.can_use(id) and not (h.sell_mode and Run.data.inventory.has(id)):
		var sk := Items.gate_skill(id)
		h._say("Tier %s: it needs %s %d (you are %d)." % [Items.tier_name(id), Craft.SKILLS[sk].name, Items.tier_level(id), Run.skill(sk)])
		return
	if not Run.data.inventory.has(id):
		var price := int(Items.info(id).price)
		if int(Run.data.gold) < price:
			h._say("Not enough garlic.")
			return
		Run.data.gold -= price
		Run.add_item(id)
		Run.equip(id)
		Sfx.ui("coin")
		h._say("Bought and equipped.")
		h.world.refresh_hero()
		return
	if Run.data.equipped.get(tab, "") != id:
		if h.sell_mode and h.screen == "shop":
			if Items.STARTING.values().has(id):
				h._say("Nobody wants that old thing.")
				return
			var price := int(int(Items.info(id).price) * 0.4)
			Run.data.inventory.erase(id)
			Run.data.gold += price
			Sfx.ui("coin")
			Run.save()
			h._say("Sold for %d garlic." % price)
			return
		Run.equip(id)
		h._say("Equipped.")
		h.world.refresh_hero()
		return

	if tab == "weapon" and h.screen == "shop":
		var lvl := Run.upgrade_level(id)
		if lvl >= Items.UPGRADE_MAX:
			h._say("This blade can be honed no further.")
			return
		if Run.spares(id) > 0:
			# Combine the spare into it: no garlic, but the smith's hands (Smithing).
			var need := Items.combine_smithing(lvl)
			if Run.skill("smithing") < need:
				h._say("Combining to +%d takes Smithing %d (you have %d)." % [lvl + 1, need, Run.skill("smithing")])
				return
			Run.add_spare(id, -1)
			Run.data.upgrades[id] = lvl + 1
			Run.train("smithing", 40 * (lvl + 1))
			Run.save()
			Sfx.ui("coin")
			h._say("Combined. %s +%d." % [Items.info(id).name, lvl + 1])
			h.world.refresh_hero()
			return
		var cost := Items.upgrade_price(id, lvl)
		if int(Run.data.gold) < cost:
			h._say("Not enough garlic to hone it.")
			return
		Run.data.gold -= cost
		Run.data.upgrades[id] = lvl + 1
		Run.save()
		h._say("Honed. The runes burn brighter.")
		h.world.refresh_hero()
	elif Items.STARTING[tab] == "":
		Run.data.equipped[tab] = ""
		Run.save()
		h._say("Removed.")
		h.world.refresh_hero()


func _compare(id: String) -> Array:
	var out: Array = []
	if Items.slot_of(id) in ["ranged", "spell"]:
		return out
	var now := Run.stats()
	var then := Run.stats_with(id)
	for row in [["damage", "DMG", 1.0], ["max_hp", "HEALTH", 1.0], ["shield_max", "SHIELD", 1.0], ["defence", "DEF", 1.0], ["dodge_max", "DODGE", 1.0],
			["slash_lock", "SPEED", -100.0], ["parry_window", "PARRY", 100.0], ["perfect_block", "BLOCK", 100.0]]:
		var diff: float = (float(then[row[0]]) - float(now[row[0]])) * float(row[2])
		if absf(diff) >= 0.5:
			out.append(["%s%d %s" % ["+" if diff > 0.0 else "", int(round(diff)), row[1]], diff > 0.0])
	return out


func draw(s: Vector2) -> void:
	var screen := h.screen
	var tab := h.tab
	var sell_mode := h.sell_mode
	var p := h._panel()
	h._box(p)
	h._text("THE SMITH" if screen == "shop" else "YOUR GEAR", p.position + Vector2(20, 56), 36, GOLD, false)
	h._garlic(Vector2(p.end.x - 270, p.position.y + 44), 11.0)
	h._text("%d garlic" % Run.data.gold, Vector2(p.end.x - 250, p.position.y + 52), 24, Color(1.0, 0.85, 0.4), false, 160.0)
	h._close_button(h._close_rect())
	if screen == "shop":
		h._box(_sell_rect(), sell_mode)
		h._text("SELLING" if sell_mode else "SELL GEAR", _sell_rect().get_center() + Vector2(0, 7), 17, Color.WHITE)
	var tabs := _tabs()
	for i in tabs.size():
		var tr := _tab_rect(i)
		h._box(tr, tabs[i] == tab)
		h._text(SLOT_NAMES[tabs[i]], tr.get_center() + Vector2(0, 7), 18, Color.WHITE)
		if tabs[i] != "supplies" and Run.data.equipped.get(tabs[i], "") != "":
			h._diamond(Vector2(tr.end.x - 12, tr.position.y + 12), 5.0, GOLD)
	var items := _items()
	if items.is_empty():
		h._text("Nothing here yet. The Smith sells these.", Vector2(p.position.x + 182 + (p.size.x - 200) * 0.5, p.position.y + 150), 20, Color(1, 1, 1, 0.6))
	for i in items.size():
		var r := _card_rect(i)
		var id: String = items[i]
		if id == "flask":
			h._box(r)
			var fx := _card_icon(id, r)
			h._text("Flask", r.position + Vector2(16 + fx, 34), 22, GOLD, false)
			h._text("Heals 45%% in a fight. Held %d of %d" % [Run.data.potions, Items.MAX_FLASKS], r.position + Vector2(16 + fx, 60), 15, Color(1, 1, 1, 0.8), false, r.size.x - 130 - fx)
			h._text("%d GARLIC" % Items.FLASK_PRICE, Vector2(r.end.x - 60, r.position.y + 54), 20, Color(1.0, 0.85, 0.4))
			continue
		var info := Items.info(id)
		var owned: bool = Run.data.inventory.has(id)
		var equipped: bool = Run.data.equipped.get(tab, "") == id
		var lvl := Run.upgrade_level(id)
		h._box(r, equipped)
		# With an icon (Art) the card is laid out again: the icon at the left with the status on a band across its foot,
		# and the name, description and comparison beside it at their own sizes. Without one, as it always was.
		var ix := _card_icon(id, r)
		var mastery := tab == "weapon" and owned and Run.mastery_level(id) > 0
		var name_w := r.size.x - 24 - ix - (72.0 if mastery else 0.0) if ix > 0.0 else r.size.x - 150
		var rung := ("  " + Items.tier_name(id)) if Items.gate_skill(id) != "" else ""
		if tab == "weapon" and Run.spares(id) > 0:
			rung += "  (%d spare)" % Run.spares(id)
		h._text(info.name + (" +%d" % lvl if lvl > 0 else "") + rung, r.position + Vector2(16 + ix, 32), 21, GOLD if owned else Color(1, 1, 1, 0.9), false, name_w)
		var found_only: bool = info.get("loot", false) and not owned
		h._text(("Drops from %s." % info.get("drops", "the land's foes")) if found_only else Items.describe(id), r.position + Vector2(16 + ix, 56), 14, Color(1, 1, 1, 0.75), false, r.size.x - 24 - ix if ix > 0.0 else r.size.x - 140)
		if not equipped:
			var x := r.position.x + 16 + ix
			for tok in _compare(id):
				var tw := h._font.get_string_size(tok[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
				if x + tw > r.end.x - 12:
					break
				h._text(tok[0], Vector2(x, r.position.y + 82), 15, Color(0.45, 1.0, 0.5) if tok[1] else Color(1.0, 0.45, 0.4), false)
				x += tw + 14.0
		if mastery:
			h._text("Mastery %d" % Run.mastery_level(id), Vector2(r.end.x - (44 if ix > 0.0 else 64), r.position.y + (30 if ix > 0.0 else 60)), 13, Color(0.6, 0.9, 1.0))
		var status := "EQUIPPED" if equipped else ("EQUIP" if owned else "%d GARLIC" % info.price)
		var locked := not equipped and not Run.can_use(id)
		if found_only:
			status = "FOUND ONLY"
		elif locked:
			status = "%s %d" % [Items.gate_skill(id).to_upper(), Items.tier_level(id)]
		if sell_mode and screen == "shop" and owned and not equipped:
			status = "SELL %d" % int(int(info.price) * 0.4)
		var sc := GOLD if equipped else (Color.WHITE if owned else (Color(1.0, 0.85, 0.4) if int(Run.data.gold) >= int(info.price) else Color(0.9, 0.35, 0.3)))
		if (found_only or locked) and status != "SELL %d" % int(int(info.price) * 0.4):
			sc = Color(0.7, 0.7, 0.7) if found_only else Color(0.9, 0.35, 0.3)
		if ix > 0.0:
			h.draw_rect(Rect2(r.position + Vector2(8, 70), Vector2(80, 20)), Color(0, 0, 0, 0.72))
			h._text(status, r.position + Vector2(48, 86), 15, sc, true, 76.0)
		else:
			h._text(status, Vector2(r.end.x - 64, r.position.y + 36), 17, sc)
		if equipped and tab == "weapon" and screen == "shop" and lvl < Items.UPGRADE_MAX:
			if Run.spares(id) > 0:
				var need := Items.combine_smithing(lvl)
				h._text("COMBINE  SMITHING %d" % need, Vector2(r.end.x - 90, r.position.y + 82), 15, Color(0.45, 1.0, 0.5) if Run.skill("smithing") >= need else Color(0.9, 0.35, 0.3))
			else:
				var cost := Items.upgrade_price(id, lvl)
				h._text("HONE %d GARLIC" % cost, Vector2(r.end.x - 74, r.position.y + 82), 15, Color(1.0, 0.85, 0.4) if int(Run.data.gold) >= cost else Color(0.9, 0.35, 0.3))

	var foot := ""
	var counts := Run.set_counts()
	for set_id in counts:
		foot += "%s set %d of 3: %s.   " % [Items.SETS[set_id].name, counts[set_id], Items.SETS[set_id].desc]
	if h._note_age < 2.5:
		foot = h._note
	if foot != "":
		h._text(foot, Vector2(p.position.x + 182 + (p.size.x - 200) * 0.5, p.end.y - 20), 17, Color(1, 1, 1, 0.9), true, p.size.x - 220)

	var st := Run.stats()
	var lx := 44.0
	var ly := s.y - 216.0
	h.draw_rect(Rect2(lx - 14, ly - 34, 290, 222), Color(0, 0, 0, 0.5))
	h._text("COMBAT %d" % Run.combat_level(), Vector2(lx, ly), 24, GOLD, false)
	var rows := [["Health", "%d" % st.max_hp], ["Cut damage", "%.1f" % st.damage], ["Cuts a second", "%.1f" % (1.0 / float(st.slash_lock))],
		["Shield", "%d" % st.shield_max], ["Defence", "%d" % st.defence], ["Dodge charges", "%d" % st.dodge_max]]
	for i in rows.size():
		h._text(rows[i][0], Vector2(lx, ly + 32 + i * 26.0), 17, Color(1, 1, 1, 0.75), false)
		h._text(rows[i][1], Vector2(lx + 210, ly + 32 + i * 26.0), 17, Color.WHITE, false)


## An item card's icon (Art): frame and icon at the card's left, and how far its text moves right; 0 and nothing
## drawn when the item has no art, so the card looks as it did.
func _card_icon(id: String, r: Rect2) -> float:
	return 84.0 if Art.draw_item(h, id, Rect2(r.position + Vector2(8, 8), Vector2(80, 80))) else 0.0

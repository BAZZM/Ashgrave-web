extends RefCounted

const Tune := preload("res://scripts/combat_tune.gd")

## The bag and the smith on the HUD (world_hud.gd, screens "bag" and "shop"): gear by slot as cards, equipping,
## buying, selling (40% of the price), honing the weapon, flasks; the hero's combat figures beside it.

const Look := preload("res://scripts/look.gd")
const Art := preload("res://scripts/art.gd")  # Midjourney art read at run time; null (and the drawn look) when a file is missing
const GOLD := Color(1.0, 0.84, 0.55)
const Lineage := preload("res://scripts/heir_lineage.gd")
const SLOT_NAMES := {"lineage": "LINEAGE", "weapon": "WEAPONS", "helm": "HELMS", "armour": "ARMOUR", "shield": "SHIELDS", "ring": "RINGS", "ranged": "RANGED", "spell": "SPELLS", "supplies": "SUPPLIES"}

var h: WorldHud


func _init(hud: WorldHud) -> void:
	h = hud


func _tabs() -> Array:
	var out: Array = Items.SLOTS.duplicate()
	if h.screen == "shop":
		out.append("supplies")
	elif h.fitting != null:
		out.append("lineage")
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
		if not Run.data.inventory.has(id) and Items.info(id).has("forged"):
			continue
		if Run.data.inventory.has(id) or (h.screen == "shop" and (not found_only or h.tab == "weapon" or Items.tier(id) >= 4)):
			out.append(id)
	if h.tab == "weapon" and h.screen == "shop":
		out.append_array(Run.arms().today())
		var next := Items.next_tier("blade", Run.skill("blade"))
		var near := Items.tier_limit("blade") if next == 0 else next - 1
		out.sort_custom(func(a, b): return posmod(Items.tier(a) - near, Items.tier_limit("blade")) < posmod(Items.tier(b) - near, Items.tier_limit("blade")))
	var equipped: String = Run.data.equipped.get(h.tab, "")
	if out.has(equipped):
		out.erase(equipped)
		out.push_front(equipped)
	return out


func _columns() -> int:
	return 2 if h._panel().size.x - 200.0 >= 540.0 else 1


func _page_size() -> int:
	return _columns() * maxi(1, int((h._panel().size.y - 184.0) / 104.0))


func _page_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 16, p.position.y + 88 + _tabs().size() * 54.0, 150, 42)


func _pages(items: Array) -> int:
	return maxi(1, int(ceil(float(items.size()) / _page_size())))


func _card_rect(i: int) -> Rect2:
	var p := h._panel()
	var avail := p.size.x - 200.0
	var cols := _columns()
	var w := (avail - 14.0 * (cols - 1)) / cols
	return Rect2(p.position.x + 182 + (i % cols) * (w + 14.0), p.position.y + 88 + (i / cols) * 104.0, w, 96)


func _sell_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 470, p.position.y + 14, 170, 56)


func _forge_rect(i: int) -> Rect2:
	var p := h._panel()
	var w := (p.size.x - 214.0) * 0.5
	return Rect2(p.position.x + 182 + (w + 10.0) * i, p.end.y - 82, w, 48)


func _show_forge() -> bool:
	return h.screen == "shop" and not h.sell_mode and _smith_works(str(Run.data.equipped.get(h.tab, "")))


## The smith does two things to gear, and they are kept apart (owner, 28 Dec; docs/GEAR_EFFECTS.md, "Rank and edge").
## FUSE raises its RANK with a spare: kept for good. HONE sharpens a weapon's EDGE for garlic and whetstones: a player
## who downs you takes a step of it.
## A weapon, helm, armour or shield with a rank left to gain.
static func _can_grow(id: String) -> bool:
	return id != "" and Items.gate_skill(id) != "" and Run.upgrade_level(id) < Items.rank_max(id) and Run.maker(id) != null


static func _can_hone(id: String) -> bool:
	return Items.WEAPONS.has(id) and Run.edge(id) < int(Tune.HONE.most)


static func _smith_works(id: String) -> bool:
	return _can_grow(id) or _can_hone(id)


## A plain weapon with no spare to hand: the smith forges a second for garlic and folds it in. A dungeon's own gear, and
## armour, take found spares only.
static func _smith_copy(id: String) -> bool:
	return Items.WEAPONS.has(id) and Items.theme(id) == "" and not _forged(id)


## A generated weapon or armour (arms.gd, arms_wear.gd): it takes another of its family or slot, and what that one can do may come with it.
static func _forged(id: String) -> bool:
	return Items.info(id).has("forged")


## Whether the next step of this weapon's edge wants a whetstone as well as garlic.
static func _hone_stone(id: String) -> bool:
	return Run.edge(id) + 1 >= int(Tune.HONE.stone_from)


## What the two buttons say and whether each can be pressed now: [[words, able], [words, able]], hone then fuse.
static func _smith_says(id: String, sure: String) -> Array:
	var lvl := Run.upgrade_level(id)
	var need := Items.combine_smithing(lvl)
	var hone := ["", false]
	if Items.WEAPONS.has(id):
		var cost := Items.hone_price(id, Run.edge(id))
		var stone := _hone_stone(id)
		hone = ["EDGE AT ITS KEENEST", false] if not _can_hone(id) else [("SURE?  %d" if sure == "hone " + id else "HONE  %d") % cost + (" + STONE" if stone else ""), int(Run.data.gold) >= cost and (not stone or Run.whetstones() > 0)]
	var fuse := ["LAST RANK", false]
	if _can_grow(id):
		if _forged(id):
			var n: int = Run.maker(id).feeds(id).size()
			var ready: bool = n > 0 and Run.skill("smithing") >= need
			fuse = [("SURE?" if sure == "copy " + id else "FUSE  %d TO FEED IT" % n) if ready else "FUSE  SMITHING %d" % need if n > 0 else "FUSE  NONE LIKE IT", ready]
		elif Run.fuse_with(id) != "":
			fuse = ["FUSE  %d SPARE" % Run.fuse_count(id) if Run.skill("smithing") >= need else "FUSE  SMITHING %d" % need, Run.skill("smithing") >= need]
		elif _smith_copy(id):
			var price := Items.upgrade_price(id, lvl)
			fuse = [("SURE?  %d" if sure == "copy " + id else "FUSE A COPY  %d") % price, int(Run.data.gold) >= price]
		else:
			fuse = ["FUSE  NO SPARE", false]
	return [hone, fuse]


## A weapon's edge in words, for its slip.
static func _edge_words(id: String) -> String:
	var e := Run.edge(id)
	return "Edge %d of %d%s. A player who downs you takes a step." % [e, int(Tune.HONE.most), "" if e == 0 else ", +%d%% cut" % roundi(e * float(Tune.HONE.gain) * 100.0)]


## What one more rank adds.
static func _gain_words(id: String) -> String:
	var lvl := Run.upgrade_level(id)
	var gain := "+%d%% base cut damage" % roundi((Items.rank_gain(lvl + 1) - Items.rank_gain(lvl)) * 100.0) if Items.WEAPONS.has(id) else "+%d%% to what it gives" % roundi((Items.fuse_gain(lvl + 1) - Items.fuse_gain(lvl)) * 100.0)
	var what := Items.effect_text(id, lvl + 2)
	return gain if what == "" else "%s, %s" % [gain, what.get_slice(":", 0) if _forged(id) else what]


func _job_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 16, p.end.y - 82, 150, 48)


func can_track() -> bool:
	return h.screen == "shop" and h.world.is_land and h.world.get("guide") != null and _job_rect().position.y > _page_rect().end.y


func track() -> void:
	var trail: Variant = h.world.guide
	trail.toggle_job(true)
	h._close()


func press(pos: Vector2) -> void:
	if can_track() and _job_rect().has_point(pos):
		track()
		return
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
			if h.tab == "lineage" and h.fitting != null:
				h.fitting.try_on(0)
			h.tab = tabs[i]
			h.page = 0
			return
	if h.tab == "lineage" and h.fitting != null:
		_lineage_press(pos)
		return
	if _show_forge():
		for i in 2:
			if _forge_rect(i).has_point(pos):
				_forge(Run.data.equipped[h.tab], i == 1)
				return
	var items := _items()
	var pages := _pages(items)
	if pages > 1 and _page_rect().has_point(pos):
		h.page = (h.page + 1) % pages
		return
	var first := mini(h.page, pages - 1) * _page_size()
	for i in mini(items.size() - first, _page_size()):
		if _card_rect(i).has_point(pos):
			_use(items[first + i])
			return


## Garlic leaves the purse only on a second press of the same thing (gear bought, a blade honed): the first press asks.
## With a mouse the thing under the pointer is already the picked one, so a single click used to buy it. BUY_CONFIRM
## false gives the old way back. The bag's own first tap on a touch screen already reads before it acts (_asks).
const BUY_CONFIRM := true
var _sure := ""
func _asks() -> bool:
	return BUY_CONFIRM


## True when `what` was asked about by the last press: go on and spend. False: asked now, say so and wait.
func _agreed(what: String, ask: String) -> bool:
	if not _asks() or _sure == what:
		_sure = ""
		return true
	_sure = what
	h._say(ask)
	return false


func _use(id: String) -> void:
	var tab := h.tab if Items.slot_of(id) == "" else Items.slot_of(id)
	if _sure != id:
		_sure = ""
	if h.screen == "shop" and h.sell_mode:
		if not Run.data.inventory.has(id) or Run.data.equipped.get(tab, "") == id or Items.STARTING.values().has(id):
			h._say("The smith buys spare gear from your pack.")
			return
		var proceeds := Run.sell(id)
		Run.sold_add(id, 1)
		Sfx.ui("coin")
		Run.save()
		h.page = mini(h.page, _pages(_items()) - 1)
		h._say("Sold for %d garlic." % proceeds)
		return
	if id == "flask":
		if int(Run.data.potions) >= Items.MAX_FLASKS:
			h._say("You can carry no more flasks.")
		elif int(Run.data.gold) < Quests.flask():
			h._say("Not enough garlic.")
		else:
			Run.data.gold -= Quests.flask()
			Run.data.potions += 1
			Run.save()
			Sfx.ui("coin")
			h._say("Flask bought.")
		return
	if not Run.data.inventory.has(id) and Items.info(id).get("loot", false):
		h._say(("Found: %s. Wield at %s." % [Items.info(id).get("drops", "the land's foes"), Items.gate_label(id)]).trim_suffix(" Wield at ."))
		return
	if not Run.can_use(id) and Run.data.equipped.get(tab, "") != id:
		h._say("Tier %s opens at %s." % [Items.tier_name(id), Items.gate_label(id)])
		return
	if not Run.data.inventory.has(id):
		var price := int(Items.info(id).price)
		if _forged(id) and Run.maker(id).kept().size() >= Run.maker(id).CAP:
			h._say("You have %d such pieces already. Sell one first." % Run.maker(id).CAP)
			return
		if int(Run.data.gold) < price:
			var recipe := Craft.recipe_for_item(id)
			var other := "" if recipe.is_empty() else " Forge at %s %d." % [Craft.SKILLS[recipe.skill].name, recipe.level]
			h._say("Needs %d more garlic.%s" % [price - int(Run.data.gold), other])
			return
		if not _agreed(id, "%s for %d garlic? Press again to buy." % [Items.info(id).name, price]):
			return
		Run.data.gold -= price
		Run.add_item(id)
		Run.equip(id)
		h.page = 0
		Sfx.ui("coin")
		h._say("Bought and equipped.")
		h.world.refresh_hero()
		return
	if Run.data.equipped.get(tab, "") != id:
		Run.equip(id)
		h.page = 0
		h._say("Equipped.")
		h.world.refresh_hero()
		return

	if h.screen == "shop" and (tab == "weapon" or _can_grow(id)):
		h._say("FUSE raises its rank for good. HONE sharpens its edge, which a player can take." if tab == "weapon" else "FUSE a spare into it to raise its rank." if _can_grow(id) else "It is at its last rank.")
	elif Items.STARTING[tab] == "":
		Run.data.equipped[tab] = ""
		Run.save()
		h._say("Removed.")
		h.world.refresh_hero()


func _forge(id: String, combine: bool) -> void:
	var lvl := Run.upgrade_level(id)
	if _sure != ("copy " if combine else "hone ") + id:
		_sure = ""
	if not combine:
		_hone(id)
		return
	if not _can_grow(id):
		h._say("It is at its last rank. Rank is kept for good.")
		return
	if _forged(id):
		_fuse_arms(id)
		return
	var need := Items.combine_smithing(lvl)
	var feed := Run.fuse_with(id)
	if feed != "":
		if Run.skill("smithing") < need:
			h._say("Fusing a spare into it needs Smithing %d." % need)
			return
		Run.add_spare(feed, -1)
		Run.train("smithing", 40 * (lvl + 1))
	elif not _smith_copy(id):
		h._say("Fusing needs %s." % ("another copy" if Items.theme(id) == "" else "a spare from the same dungeon"))
		return
	else:
		var cost := Items.upgrade_price(id, lvl)
		if not _afford(cost):
			return
		if not _agreed("copy " + id, "No spare: the smith forges a second %s and fuses it in for %d garlic? Press again." % [Items.info(id).name, cost]):
			return
		Run.data.gold -= cost
	Run.data.upgrades[id] = lvl + 1
	var note := "%s +%d, kept for good" % [Items.info(id).name, lvl + 1]
	note += "  •  " + (Items.effect_text(id, lvl + 2) if Items.info(id).has("effect") else "+15% base cut damage" if Items.WEAPONS.has(id) else "+10% to what it gives")
	var excess := Run.spares(id) - (Items.UPGRADE_MAX - lvl - 1) if Items.theme(id) == "" else 0
	if excess > 0:
		var proceeds := excess * int(int(Items.info(id).price) * 0.4)
		Run.add_spare(id, -excess)
		Run.data.gold += proceeds
		note += "  •  Sold surplus for %d garlic" % proceeds
	Run.save()
	Sfx.ui("craft")
	h._say(note)
	h.world.refresh_hero()


## A generated piece wants another of its family or slot. This page feeds it the cheapest, the best way there is; the cloth's page
## (world_hud_bag.gd) lets the player pick both.
func _fuse_arms(id: String) -> void:
	var feed := _may_feed(id)
	if feed != "" and _agreed("copy " + id, "Feed %s into it? It is gone for good. Press again." % Items.info(feed).name):
		_fed(id, feed, 0)


## The cheapest piece to feed it, or "" and why not.
func _may_feed(id: String) -> String:
	var feeds: Array = Run.maker(id).feeds(id)
	var need := Items.combine_smithing(Run.upgrade_level(id))
	if feeds.is_empty():
		h._say("Fusing needs another found %s to feed it." % Items.info(id).get("family", Items.slot_of(id)))
	elif Run.skill("smithing") < need:
		h._say("Fusing it to its next rank needs Smithing %d." % need)
	else:
		return feeds[0]
	return ""


func _fed(id: String, feed: String, choice: int) -> void:
	Run.train("smithing", 40 * (Run.upgrade_level(id) + 1))
	var note: String = Run.maker(id).fuse(id, feed, choice)
	Run.save()
	Sfx.ui("craft")
	h._say(note)
	h.world.refresh_hero()


## Hone a weapon's edge one step: garlic, and a whetstone from Tune.HONE.stone_from on.
func _hone(id: String) -> void:
	if not Items.WEAPONS.has(id):
		h._say("Only a weapon has an edge to hone. Armour grows by fusing.")
		return
	if not _can_hone(id):
		h._say("Its edge is at its keenest.")
		return
	var e := Run.edge(id)
	var cost := Items.hone_price(id, e)
	var stone := _hone_stone(id)
	if stone and Run.whetstones() <= 0:
		h._say("This step needs a whetstone. Dungeon chests, elites and masters leave them, and so does a player you down.")
		return
	if not _afford(cost):
		return
	if not _agreed("hone " + id, "Hone %s to edge %d for %d garlic%s? Press again." % [Items.info(id).name, e + 1, cost, " and a whetstone" if stone else ""]):
		return
	Run.data.gold -= cost
	if stone:
		Run.add_whetstones(-1)
	Run.set_edge(id, e + 1)
	Run.save()
	Sfx.ui("craft")
	h._say("%s  •  Edge %d of %d  •  +%d%% cut damage" % [Items.info(id).name, e + 1, int(Tune.HONE.most), roundi((e + 1) * float(Tune.HONE.gain) * 100.0)])
	h.world.refresh_hero()


## Whether the purse holds `cost`; says where garlic comes from when it does not.
func _afford(cost: int) -> bool:
	if int(Run.data.gold) >= cost:
		return true
	var task: Dictionary = Run.data.task
	var hint := "Take a job at the Tally Post in south Ballusbag."
	if not task.is_empty():
		if int(task.have) >= int(task.need):
			hint = "Claim %d at the Tally Post." % int(task.gold)
		else:
			hint = "Tally Post job  %d/%d  •  Pays %d garlic." % [task.have, task.need, task.gold]
	h._say("Need %d more garlic. %s" % [cost - int(Run.data.gold), hint])
	return false


func _compare(id: String) -> Array:
	var out: Array = []
	if Items.slot_of(id) in ["ranged", "spell"]:
		return out
	var now := Run.stats()
	var then := Run.stats_with(id)
	for pair in [[now, then, false], [then, now, true]]:  # a whole set broken, or made whole
		for s: String in pair[0].worn:
			if Items.SETS.has(s) and not s in pair[1].worn:
				out.append(["%s%s SET" % ["+" if pair[2] else "-", str(Items.SETS[s].name).to_upper()], pair[2]])
	for row in [["damage", "DMG", 1.0], ["max_hp", "HEALTH", 1.0], ["shield_max", "SHIELD", 1.0], ["defence", "DEF", 1.0], ["dodge_max", "DODGE", 1.0],
			["slash_lock", "SPEED", -100.0], ["parry_window", "PARRY", 100.0], ["perfect_block", "BLOCK", 100.0],
			["surge_rate", "SURGE", 100.0], ["leech", "HEAL", 1.0]]:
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
		if can_track():
			var jr := _job_rect()
			h.draw_rect(jr, Color("#752128"))
			h.draw_rect(Rect2(jr.position, Vector2(jr.size.x, 2)), GOLD)
			var action := "FIND WORK" if Run.data.task.is_empty() else "TRACK JOB"
			h._text(action if Look.touch() else "T   " + action, jr.get_center() + Vector2(0, 7), 17, Color.WHITE, true, 136)
		h._text("SELLING" if sell_mode else "SELL GEAR", _sell_rect().get_center() + Vector2(0, 7), 17, Color.WHITE)
	var tabs := _tabs()
	for i in tabs.size():
		var tr := _tab_rect(i)
		h._box(tr, tabs[i] == tab)
		h._text(SLOT_NAMES[tabs[i]], tr.get_center() + Vector2(0, 7), 18, Color.WHITE)
		if tabs[i] != "supplies" and Run.data.equipped.get(tabs[i], "") != "":
			h._diamond(Vector2(tr.end.x - 12, tr.position.y + 12), 5.0, GOLD)
	if tab == "lineage" and h.fitting != null:
		_draw_lineage(s)
		return
	var items := _items()
	var pages := _pages(items)
	var page := mini(h.page, pages - 1)
	if pages > 1:
		var pr := _page_rect()
		h._box(pr)
		h._text("%d / %d  ›" % [page + 1, pages], pr.get_center() + Vector2(0, 6), 17, Color.WHITE)
	if items.is_empty():
		h._text("Nothing in this slot yet.", Vector2(p.position.x + 182 + (p.size.x - 200) * 0.5, p.position.y + 150), 20, Color(1, 1, 1, 0.6))
	var first := page * _page_size()
	for i in mini(items.size() - first, _page_size()):
		var r := _card_rect(i)
		var id: String = items[first + i]
		if id == "flask":
			h._box(r)
			var fx := _card_icon(id, r)
			h._text("Flask", r.position + Vector2(16 + fx, 34), 22, GOLD, false)
			h._text("Heals 45%% in a fight. Held %d of %d" % [Run.data.potions, Items.MAX_FLASKS], r.position + Vector2(16 + fx, 60), 15, Color(1, 1, 1, 0.8), false, r.size.x - 130 - fx)
			h._text("%d GARLIC" % Quests.flask(), Vector2(r.end.x - 60, r.position.y + 54), 20, Color(1.0, 0.85, 0.4))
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
		if Run.spares(id) > 0:
			rung += "  (%d spare)" % Run.spares(id)
		h._text(info.name + (" +%d" % lvl if lvl > 0 else "") + rung, r.position + Vector2(16 + ix, 32), 21, GOLD if owned else Color(1, 1, 1, 0.9), false, name_w)
		var found_only: bool = info.get("loot", false) and not owned
		var detail := Items.describe(id, lvl)
		var recipe := {} if owned else Craft.recipe_for_item(id)
		if found_only:
			detail = str(info.get("drops", "The land's foes"))
		elif not recipe.is_empty():
			detail = "Forge at %s %d  •  %s" % [Craft.SKILLS[recipe.skill].name, recipe.level, detail]
		elif equipped and tab == "weapon":
			detail = "Mastery %d / 5  •  %s" % [Run.mastery_level(id), detail]
		if _forged(id) and info.has("procs"):
			detail = "%s, %d%% damage, %d effects" % [str(info.rarity).capitalize(), roundi(float(info.damage) * 100.0), (info.procs as Array).size()]  # the cloth's slip has the lines
		h._text(detail, r.position + Vector2(16 + ix, 56), 14, Color(1, 1, 1, 0.75), false, r.size.x - 24 - ix)
		if not equipped:
			var x := r.position.x + 16 + ix
			for tok in _compare(id):
				var tw: float = h.text_width(tok[0], 15)
				if x + tw > r.end.x - 12:
					break
				h._text(tok[0], Vector2(x, r.position.y + 82), 15, Color(0.45, 1.0, 0.5) if tok[1] else Color(1.0, 0.45, 0.4), false)
				x += tw + 14.0
		if mastery:
			h._text("Mastery %d" % Run.mastery_level(id), Vector2(r.end.x - (44 if ix > 0.0 else 64), r.position.y + (30 if ix > 0.0 else 60)), 13, Color(0.6, 0.9, 1.0))
		var status := "EQUIPPED" if equipped else ("EQUIP" if owned else "%d GARLIC" % info.price)
		var locked := not equipped and not Run.can_use(id)
		if locked:
			status = Items.gate_label(id).to_upper()
		elif found_only:
			status = "FOUND ONLY"
		if sell_mode and screen == "shop":
			status = "SELL %d" % Items.worth(id) if owned and not equipped and not Items.STARTING.values().has(id) else "—"
		var sc := GOLD if equipped else (Color.WHITE if owned else (Color(1.0, 0.85, 0.4) if int(Run.data.gold) >= int(info.price) else Color(0.9, 0.35, 0.3)))
		if (found_only or locked) and status != "SELL %d" % Items.worth(id):
			sc = Color(0.7, 0.7, 0.7) if found_only else Color(0.9, 0.35, 0.3)
		if ix > 0.0:
			h.draw_rect(Rect2(r.position + Vector2(8, 70), Vector2(80, 20)), Color(0, 0, 0, 0.72))
			h._text(status, r.position + Vector2(48, 86), 15, sc, true, 76.0)
		else:
			h._text(status, Vector2(r.end.x - 64, r.position.y + 36), 17, sc)
	var foot := ""
	var counts := Run.set_counts()
	for set_id in counts:
		foot += "%s set %d of 3: %s.   " % [Items.SETS[set_id].name, counts[set_id], Items.SETS[set_id].desc]
		if int(counts[set_id]) >= 3:
			foot += Items.worn_text(set_id)
	if _show_forge():
		var id: String = Run.data.equipped[tab]
		var level := Run.upgrade_level(id)
		var says := _smith_says(id, _sure)
		for i in 2:
			if says[i][0] == "":
				continue
			var action := _forge_rect(i)
			h._box(action, says[i][1])
			h._text(says[i][0], action.get_center() + Vector2(0, 6), 17, GOLD if says[i][1] else Color(1, 1, 1, 0.52), true, action.size.x - 18)
		foot = _edge_words(id) if Items.WEAPONS.has(id) and not _can_grow(id) else "%s +%d  •  %s" % [Items.info(id).name, level + 1, _gain_words(id)]
	elif tab == "weapon":
		foot = "Mastery earns perk points. Tower clears earn cinders for boons."
	if h._note_age < 2.5:
		foot = h._note
	if foot != "":
		h._text(foot, Vector2(p.position.x + 182 + (p.size.x - 200) * 0.5, p.end.y - 20), 17, Color(1, 1, 1, 0.9), true, p.size.x - 220)

	var st := Run.stats()
	if h.fitting != null:
		_draw_fitting(s, st)
	else:
		_draw_stats(s, st)


func _draw_stats(s: Vector2, st: Dictionary) -> void:
	var lx := 44.0
	var ly := s.y - 216.0
	h.draw_rect(Rect2(lx - 14, ly - 34, 290, 222), Color(0, 0, 0, 0.5))
	h._text("COMBAT %d" % Run.combat_level(), Vector2(lx, ly), 24, GOLD, false)
	var rows := [["Health", "%d" % st.max_hp], ["Cut damage", "%.1f" % st.damage], ["Cuts a second", "%.1f" % (1.0 / float(st.slash_lock))],
		["Shield", "%d" % st.shield_max], ["Defence", "%d" % st.defence], ["Dodge charges", "%d" % st.dodge_max]]
	for i in rows.size():
		h._text(rows[i][0], Vector2(lx, ly + 32 + i * 26.0), 17, Color(1, 1, 1, 0.75), false)
		h._text(rows[i][1], Vector2(lx + 210, ly + 32 + i * 26.0), 17, Color.WHITE, false)


func _draw_fitting(s: Vector2, st: Dictionary) -> void:
	var mid := s.x * 0.19
	var edge := s.x * 0.36 - 20.0
	h._text("DRAG TO TURN   •   TAP TO ZOOM" if Look.touch() else "" if Look.pad() else "DRAG TO TURN   •   CLICK TO ZOOM", Vector2(mid, 58), 17, GOLD, true, edge - 44)
	var y := s.y - 155.0
	_plate(Rect2(22.0, y, edge - 22.0, 131.0))
	var preview := h.tab == "lineage" and h.page not in [0, 10]
	var lv := Lineage.preview_level(h.page) if preview else Run.combat_level()
	var label := ("PREVIEW" if preview else "COMBAT") + " %d   •   %s" % [lv, Lineage.NAMES[Lineage.rank_for(lv)]]
	h._text(label, Vector2(38, y + 29), 19, GOLD, false, edge - 54)
	var names := ["Health", "Damage", "Cuts / sec", "Shield", "Defence", "Dodges"]
	var vals := ["%d" % st.max_hp, "%.1f" % st.damage, "%.1f" % (1.0 / float(st.slash_lock)), "%d" % st.shield_max, "%d" % st.defence, "%d" % st.dodge_max]
	var w := (edge - 22.0) * 0.5
	for i in names.size():
		var pos := Vector2(38 + (i / 3) * w, y + 60 + (i % 3) * 27)
		h._text(names[i], pos, 17, Color("#d9ceba"), false, w - 76.0)
		h._text(vals[i], pos + Vector2(w - 52.0, 0), 17, Color.WHITE)


## What the figures under the heir stand on (the bag of the cel look draws its own: world_hud_bag.gd).
func _plate(r: Rect2) -> void:
	h.draw_rect(r, Color(0.047, 0.037, 0.043, 0.9))
	h.draw_line(r.position, Vector2(r.end.x, r.position.y), Color("#bc3933"), 2)


## An item card's icon (Art): frame and icon at the card's left, and how far its text moves right; 0 and nothing
## drawn when the item has no art, so the card looks as it did.
func _card_icon(id: String, r: Rect2) -> float:
	return 84.0 if Art.draw_item(h, id, Rect2(r.position + Vector2(8, 8), Vector2(80, 80))) else 0.0


func _lineage_button(index: int) -> Rect2:
	var p := h._panel()
	var x := p.position.x + 182.0
	var width := p.size.x - 200.0
	var top := p.position.y + 88.0
	if index < 0:
		var cell := (width - 10.0) * 0.5
		return Rect2(x + (0.0 if index == -2 else cell + 10.0), top, cell, 44)
	var row := (p.size.y - 221.0) / 6.0
	if index < 6:
		return Rect2(x, top + 57 + row * index, width, row - 5)
	var w := (width - 10.0) * 0.5
	return Rect2(x + (0.0 if index == 6 else w + 10), p.end.y - 66, w, 48)


func _lineage_press(pos: Vector2) -> void:
	var next := -1
	for i in range(-2, 8):
		if not _lineage_button(i).has_point(pos):
			continue
		match i:
			-1: next = 10
			-2: next = 0
			6: next = 10 if h.page >= 10 else 0
			7: next = 17 if h.page >= 10 else 6
			_: next = i + (11 if h.page >= 10 else 1)
	if next >= 0:
		h.page = next
		h.fitting.try_on(next if next != 10 else 0)


func _draw_lineage(s: Vector2) -> void:
	var hollow := h.page >= 10
	var rank := Lineage.rank_for(Run.combat_level())
	var bits := Lineage.trophies(Run.data)
	var live := h.page in [0, 10]
	for i in [-2, -1, 6, 7]:
		var rect := _lineage_button(i)
		var label := "COMBAT LEVELS" if i == -2 else "HOLLOW ASSASSIN"
		if i >= 6:
			label = "MY LOOK" if i == 6 else ("TRY ALL TROPHIES" if hollow else "TRY COMBAT 90")
		_lineage_choice(rect, label, (i == -2 and not hollow) or (i == -1 and hollow) or (i == 6 and live) or (i == 7 and h.page in [6, 17]))
	for i in 6:
		var r := _lineage_button(i)
		var selected := h.page == 17 or h.page == (11 if hollow else 1) + i
		var owned := (bits & (1 << i)) != 0 if hollow else i <= rank
		var name_: String = Lineage.TROPHIES[i][0] if hollow else Lineage.NAMES[i]
		var desc: String = Lineage.TROPHIES[i][1] if hollow else Lineage.DETAILS[i]
		var title := name_ if hollow else "%d   %s" % [Lineage.LEVELS[i], name_]
		var status := "EARNED" if owned else "LOCKED"
		if selected:
			status = "PREVIEW"
		elif not hollow and live and i == rank:
			status = "WORN"
		var mid := r.get_center().y
		_lineage_row(r, selected, owned)
		h._text(title, Vector2(r.position.x + 15, mid - 3), 19, GOLD if owned else Color.WHITE, false, r.size.x - 120)
		h._text(status, Vector2(r.end.x - 54, mid - 3), 13, GOLD if selected or owned else Color("#b5aab0"), true, 94)
		h._text(desc, Vector2(r.position.x + 15, mid + 17), 15, Color("#d7c6bc"), false, r.size.x - 26)
	_draw_fitting(s, Run.stats())


func _lineage_choice(r: Rect2, label: String, lit: bool) -> void:
	h._box(r, lit)
	h._text(label, r.get_center() + Vector2(0, 6), 16, GOLD, true, r.size.x - 12)


func _lineage_row(r: Rect2, selected: bool, owned: bool) -> void:
	h.draw_rect(r, Color("#482027") if selected else Color("#21191d"))
	h.draw_rect(Rect2(r.position, Vector2(3, r.size.y)), GOLD if owned else Color("#57444a"))

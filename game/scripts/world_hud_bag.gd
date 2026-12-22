extends "res://scripts/world_hud_gear.gd"

## The bag in the cel look: everything the heir owns laid out on a cloth hung from a rod, a picture and how many of each,
## with cloth strips for tabs and a paper slip that says what the thing under the pointer is (ink_ui.gd draws them). Point
## at a thing to read about it and click to wear it or take it off; on a touch screen the first tap reads, the second acts.
## The smith (screen "shop") is still drawn by world_hud_gear.gd, which also holds the rules for wearing things.

const InkUi := preload("res://scripts/ink_ui.gd")
const GROUPS := [["all", "All"], ["arms", "Arms"], ["worn", "Worn"], ["magic", "Magic"], ["goods", "Goods"]]
const SLOT_GROUP := {"weapon": "arms", "ranged": "arms", "helm": "worn", "armour": "worn", "shield": "worn", "ring": "worn", "spell": "magic"}
const CELL := 78.0
const DIM_INK := Color("#5A5348")
const RARITY := {"common": "#5A5348", "uncommon": "#2B6B4F", "rare": "#2C4E9A", "legendary": "#A8341F"}


## The tab in use. A slot's name (what the smith and the test robots set) means the strip that slot is under.
func _group() -> String:
	return SLOT_GROUP.get(h.tab, h.tab)


func _strips() -> Array:
	return GROUPS + [["lineage", "Lineage"]] if h.fitting != null else GROUPS


func _cloth() -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 12, p.position.y + 14, p.size.x - 30, p.size.y - 22)


func _strip_rect(i: int) -> Rect2:
	var c := _cloth()
	return Rect2(c.position.x + 24 + i * 91.0, c.position.y + 6, 84, 60 if _strips()[i][0] == _group() else 48)


func _close_at() -> Vector2:
	var c := _cloth()
	return Vector2(c.end.x - 36, c.position.y + 42)


func _slip_rect() -> Rect2:
	var c := _cloth()
	return Rect2(c.position.x + 26, c.end.y - 142, c.size.x - 52, 118)


func _act_rect() -> Rect2:
	var r := _slip_rect()
	return Rect2(r.end.x - 176, r.position.y + 32, 160, 54)


func _across() -> int:
	return maxi(1, int((_cloth().size.x - 40.0) / CELL))


func _down() -> int:
	return maxi(1, int((_slip_rect().position.y - _cloth().position.y - 112.0) / CELL))


func _cell(i: int) -> Rect2:
	var c := _cloth()
	var n := _across()
	var x := c.position.x + (c.size.x - n * CELL) * 0.5
	return Rect2(x + (i % n) * CELL, c.position.y + 78 + (i / n) * CELL, CELL, CELL)


## What the strip holds, always in the same order, so a thing stays where it was when it is put on.
func _things() -> Array:
	var g := _group()
	var out: Array = []
	for slot in Items.SLOTS:
		if g == "all" or SLOT_GROUP[slot] == g:
			out.append_array(Items.for_slot(slot).filter(func(id): return Run.data.inventory.has(id)))
	if g in ["all", "goods"]:
		if int(Run.data.potions) > 0:
			out.append("flask")
		out.append_array(Craft.MATS.keys().filter(func(id): return Run.mat(id) > 0))
	return out


func _turn_at(step: int) -> Vector2:
	var c := _cloth()
	return Vector2(c.end.x - 72 + step * 22.0, _slip_rect().position.y - 19)


func _sheets(n: int) -> int:
	return maxi(1, int(ceil(float(n) / (_across() * _down()))))


## The next sheet of the cloth, or the one before (the wheel, and the two arrows).
func turn(step: int) -> void:
	if h.screen != "bag" or _group() == "lineage":
		return
	h.page = clampi(h.page + step, 0, _sheets(_things().size()) - 1)
	h.pick = ""


func _at(pos: Vector2) -> String:
	var things := _things()
	var per := _across() * _down()
	var first := mini(h.page, _sheets(things.size()) - 1) * per
	for i in mini(things.size() - first, per):
		if _cell(i).has_point(pos):
			return things[first + i]
	return ""


## The mouse moved: what is under it is read out. Nothing under it keeps the last thing, so its button can be reached.
func hover(pos: Vector2) -> void:
	if h.screen == "bag" and _group() != "lineage":
		var id := _at(pos)
		if id != "":
			h.pick = id


func press(pos: Vector2) -> void:
	if h.screen != "bag":
		super(pos)
		return
	if pos.distance_to(_close_at()) < (44.0 if Look.touch() else 30.0):
		h._close()
		return
	var strips := _strips()
	for i in strips.size():
		if h._tap(_strip_rect(i)).has_point(pos):
			if _group() == "lineage" and h.fitting != null:
				h.fitting.try_on(0)
			h.tab = strips[i][0]
			h.page = 0
			h.pick = ""
			return
	if _group() == "lineage" and h.fitting != null:
		_lineage_press(pos)
		return
	if _sheets(_things().size()) > 1:
		for step: int in [-1, 1]:
			if pos.distance_to(_turn_at(step)) < 23.0:
				turn(step)
				return
	if h.pick != "" and _act_rect().has_point(pos):
		_act(h.pick)
		return
	var id := _at(pos)
	if id == "":
		return
	if id == h.pick:
		_act(id)
	h.pick = id


func _act(id: String) -> void:
	if Items.slot_of(id) == "":
		return
	var sheet := h.page
	_use(id)
	h.page = sheet


## What the slip's button says, or "" when there is nothing to do with the thing.
func _verb(id: String) -> String:
	var slot := Items.slot_of(id)
	if slot == "":
		return ""
	if Run.data.equipped.get(slot, "") == id:
		return "TAKE OFF" if Items.STARTING[slot] == "" else ""
	return "WEAR" if Run.can_use(id) and SLOT_GROUP[slot] == "worn" else ("TAKE UP" if Run.can_use(id) else "")


func _many(id: String) -> int:
	if id == "flask":
		return int(Run.data.potions)
	return Run.mat(id) if Craft.MATS.has(id) else 1 + Run.spares(id)


func draw(s: Vector2) -> void:
	if h.screen != "bag":
		super(s)
		return
	var c := _cloth()
	InkUi.cloth(h, c, Look.lean())
	var strips := _strips()
	for i in strips.size():
		var sr := _strip_rect(i)
		InkUi.strip(h, sr, strips[i][0] == _group())
		h._text(strips[i][1], Vector2(sr.get_center().x, sr.position.y + 28), 17, Color.WHITE, true, 74)
	h._garlic(Vector2(c.end.x - 158, c.position.y + 44), 11.0)
	h._text(InkUi.count(int(Run.data.gold)), Vector2(c.end.x - 140, c.position.y + 50), 20, Color.WHITE, false, 72)
	InkUi.seal(h, _close_at(), 24.0, "close", false, InkUi.RED)
	if _group() == "lineage" and h.fitting != null:
		_draw_lineage(s)
		return
	var things := _things()
	var per := _across() * _down()
	var sheets := _sheets(things.size())
	var sheet := mini(h.page, sheets - 1)
	for i in mini(things.size() - sheet * per, per):
		_draw_thing(things[sheet * per + i], _cell(i))
	if things.is_empty():
		h._text("Nothing here yet.", Vector2(c.get_center().x, c.position.y + 190), 20, Color(1, 1, 1, 0.7))
	if sheets > 1:
		h._text("%d / %d" % [sheet + 1, sheets], _turn_at(-1) + Vector2(-44, 6), 15, Color.WHITE)
		InkUi.seal(h, _turn_at(-1), 18.0, "prev", false, InkUi.NAVY, 1.0 if sheet > 0 else 0.4)
		InkUi.seal(h, _turn_at(1), 18.0, "next", false, InkUi.NAVY, 1.0 if sheet < sheets - 1 else 0.4)
	_draw_slip(h.pick if things.has(h.pick) else "")
	var st := Run.stats()
	if h.fitting != null:
		_draw_fitting(s, st)
	else:
		_draw_stats(s, st)


func _draw_thing(id: String, r: Rect2) -> void:
	var at := r.get_center()
	var slot := Items.slot_of(id)
	if id == h.pick:
		InkUi.glow(h, at, 43.0)
	var on: bool = slot != "" and Run.data.equipped.get(slot, "") == id
	if on:
		InkUi.ring(h, at, 34.0, InkUi.BRASS)
	var fits: bool = slot == "" or on or Run.can_use(id)
	var t: Texture2D = Art.icon(id)
	if t != null:
		h.draw_texture_rect(t, Rect2(at - Vector2(32, 32), Vector2(64, 64)), false, Color.WHITE if fits else Color(0.55, 0.5, 0.55, 0.75))
	else:
		# No picture yet: a pouch (or crossed blades), and its name on two short lines.
		InkUi.mark(h, at + Vector2(3, -11), 0.62, "pouch" if slot == "" else "moves", InkUi.PAPER)
		var lines := h._wrap(_name(id), 13, CELL - 10.0).slice(-2)
		for i in lines.size():
			h._text(lines[i], at + Vector2(0, 19 + i * 13), 13, Color.WHITE, true, CELL - 6)
	var n := _many(id)
	if n > 1 or slot == "":
		InkUi.tally(h, h._font, n, r.position + Vector2(5, 19))
	var lvl := Run.upgrade_level(id) if slot != "" else 0
	if lvl > 0:
		h._text("+%d" % lvl, r.end - Vector2(30, 8), 17, InkUi.JADE, false)


func _name(id: String) -> String:
	if id == "flask":
		return "Flask"
	return Craft.MATS[id].name if Craft.MATS.has(id) else Items.info(id).name


## The paper slip under the things: the name, what it does, what it would change, and the button.
func _draw_slip(id: String) -> void:
	var r := _slip_rect()
	InkUi.slip(h, r)
	var x := r.position.x + 20
	var y := r.position.y
	var note := h._note if h._note_age < 2.5 else ""
	if id == "":
		InkUi.words(h, h._font, "Your bag", Vector2(x, y + 42), 30)
		InkUi.words(h, h._font, note if note != "" else ("Tap a thing to read about it, and again to put it on." if Look.touch() else "Point at a thing to read about it. Click to put it on."), Vector2(x, y + 70), 17, DIM_INK, r.size.x - 40)
		InkUi.words(h, h._font, _sets(), Vector2(x, y + 98), 15, DIM_INK, r.size.x - 40)
		return
	var verb := _verb(id)
	var room := r.size.x - 40 - (170.0 if verb != "" else 0.0)
	var slot := Items.slot_of(id)
	var lvl := Run.upgrade_level(id) if slot != "" else 0
	var art: Dictionary = Content.dict("art", "icons").get(id, {})
	var rare := str(art.get("rarity", "common"))
	var w := InkUi.words(h, h._font, _name(id) + (" +%d" % lvl if lvl > 0 else ""), Vector2(x, y + 40), 30, InkUi.INK, room * 0.7)
	var beside := rare if slot == "" or Items.gate_skill(id) == "" else "%s  •  %s" % [rare, Items.tier_name(id)]
	InkUi.words(h, h._font, beside, Vector2(x + w + 14, y + 39), 15, Color(RARITY.get(rare, "#5A5348")), room - w - 14)
	InkUi.words(h, h._font, _about(id, slot), Vector2(x, y + 67), 17, InkUi.INK, room)
	if note != "":
		InkUi.words(h, h._font, note, Vector2(x, y + 98), 17, Color("#A8341F"), room)
	elif slot != "" and Run.data.equipped.get(slot, "") == id:
		var worn := "Worn now."
		if slot == "weapon":
			worn = "In hand.  Mastery %d of 5, which earns perk points." % Run.mastery_level(id)
		InkUi.words(h, h._font, worn, Vector2(x, y + 98), 17, DIM_INK, room)
	elif slot != "" and not Run.can_use(id):
		InkUi.words(h, h._font, "Opens at %s." % Items.gate_label(id), Vector2(x, y + 98), 17, Color("#A8341F"), room)
	elif slot != "":
		var tx := x
		for tok in _compare(id):
			if tx > x + room - 70.0:
				break
			tx += InkUi.words(h, h._font, tok[0], Vector2(tx, y + 98), 17, Color("#1B6B48") if tok[1] else Color("#A8341F")) + 16.0
	else:
		InkUi.words(h, h._font, _uses(id), Vector2(x, y + 98), 17, DIM_INK, room)
	if verb != "":
		var a := _act_rect()
		InkUi.stroke(h, a, InkUi.RED, 5, 1.0, "bag ")
		h._text(verb, a.get_center() + Vector2(-6, 7), 22, Color.WHITE, true, 126)


func _about(id: String, slot: String) -> String:
	if slot != "":
		return Items.describe(id)
	if id == "flask":
		return "Heals 45%% in a fight. You can hold %d." % Items.MAX_FLASKS
	var m: Dictionary = Craft.MATS[id]
	if m.has("meal"):
		return "Eaten before the next fight, for +%d health." % m.meal
	if id == "tonic":
		return "Drunk before the next fight, to start it with a full surge."
	return "The trader pays %d garlic each." % m.price


## What a material goes into, as many as fit a line.
func _uses(id: String) -> String:
	var into: Array = []
	for row: Dictionary in Craft.RECIPES:
		if (row["in"] as Dictionary).has(id):
			into.append(Craft.label(row))
	if into.is_empty():
		return ""
	return "Goes into: " + ", ".join(into.slice(0, 4)) + (" and %d more" % (into.size() - 4) if into.size() > 4 else "")


func _sets() -> String:
	var out := ""
	var counts := Run.set_counts()
	for id in counts:
		out += "%s set %d of 3: %s.   " % [Items.SETS[id].name, counts[id], Items.SETS[id].desc]
	return out


## Behind the figures under the heir: a brush stroke, not a box.
func _plate(r: Rect2) -> void:
	if h.screen != "bag":
		super(r)
		return
	InkUi.stroke(h, r.grow_individual(14, 8, 26, 8), InkUi.INK, 11, 0.86, "bag ")


func _lineage_button(index: int) -> Rect2:
	if h.screen != "bag":
		return super(index)
	var c := _cloth()
	var x := c.position.x + 46
	var width := c.size.x - 84
	var top := c.position.y + 80
	var half := (width - 16.0) * 0.5
	if index < 0:
		return Rect2(x + (0.0 if index == -2 else half + 16.0), top, half, 44)
	if index < 6:
		var row := (c.size.y - 80 - 58 - 78) / 6.0
		return Rect2(x, top + 56 + row * index, width, row - 4)
	return Rect2(x + (0.0 if index == 6 else half + 16.0), c.end.y - 72, half, 46)


func _lineage_choice(r: Rect2, label: String, lit: bool) -> void:
	if h.screen != "bag":
		super(r, label, lit)
		return
	InkUi.stroke(h, r, InkUi.RED if lit else InkUi.NAVY, int(r.position.x) % 7, 1.0, "bag ")
	h._text(label, r.get_center() + Vector2(-6, 6), 17, Color.WHITE, true, r.size.x - 60)


func _lineage_row(r: Rect2, selected: bool, owned: bool) -> void:
	if h.screen != "bag":
		super(r, selected, owned)
		return
	var y := r.get_center().y
	if selected:
		InkUi.stroke(h, r, InkUi.INK, 4, 0.55, "bag ")
	if owned:
		InkUi.ring(h, Vector2(r.position.x - 4, y), 9.0, InkUi.BRASS)

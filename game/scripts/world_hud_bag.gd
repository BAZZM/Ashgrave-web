extends "res://scripts/world_hud_gear.gd"

## The bag in the cel look: everything the heir owns laid out on a cloth hung from a rod, a picture and how many of each,
## with cloth strips for tabs and a paper slip that says what the thing under the pointer is (ink_ui.gd draws them). Point
## at a thing to read about it and click to wear it or take it off; on a touch screen the first tap reads, the second acts.
## The smith (screen "shop") lays out the stock the same way, with prices, and a strip for what you could sell; honing the
## blade in hand is on the slip. world_hud_gear.gd holds the rules (wearing, buying, selling, honing) and draws the
## fallback look's screens. The trader (screen "store") is the same cloth with only the goods on it, sold five at a time.
## Both keep what you sold on a strip of its own ("back"), to be bought back for the garlic they paid (Run.sold).

const InkUi := preload("res://scripts/ink_ui.gd")
const GROUPS := [["all", "All"], ["arms", "Arms"], ["worn", "Worn"], ["magic", "Magic"], ["goods", "Goods"]]
const STOCK := [["arms", "Arms"], ["worn", "Worn"], ["magic", "Magic"], ["goods", "Sundries"], ["sell", "Sell"], ["back", "Buy back"]]
const SLOT_GROUP := {"weapon": "arms", "ranged": "arms", "helm": "worn", "armour": "worn", "shield": "worn", "ring": "worn", "spell": "magic"}
const CELL := 78.0
const DIM_INK := Color("#5A5348")
const RARITY := {"common": "#5A5348", "uncommon": "#2B6B4F", "rare": "#2C4E9A", "legendary": "#A8341F", "epic": "#6B3FA8", "legend": "#A8341F"}
## The same for the mark on a generated weapon's picture, on the red cloth.
const MARKS := {"common": "#B9B2A6", "uncommon": "#58C08D", "rare": "#6FA0FF", "epic": "#B98CFF", "legend": "#FFC24A"}


## The tab in use. A slot's name (what the smith and the test robots set) means the strip that slot is under.
func _group() -> String:
	if _bench() or _anvil():
		return SLOT_GROUP[Items.slot_of(_onto())]
	if _till():
		return "back" if h.tab == "back" else "goods"
	if _shop():
		return "sell" if h.sell_mode else ("goods" if h.tab == "supplies" else SLOT_GROUP.get(h.tab, h.tab))
	return SLOT_GROUP.get(h.tab, h.tab)


func _shop() -> bool:
	return h.screen == "shop"


func _till() -> bool:
	return h.screen == "store"


func _back() -> bool:
	return h.tab == "back"


func _strips() -> Array:
	if _till():
		return [["goods", "Goods"], ["back", "Buy back"]]
	if _shop():
		return STOCK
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


## A row of the cloth taller where generated pieces may lie: each of their procs has a line of its own.
func _slip_rect() -> Rect2:
	var c := _cloth()
	var g := _group()
	var tall := CELL if g in ["all", "arms", "worn", "sell"] and (_shop() and g != "sell" or not (Run.data.forged.is_empty() and Run.data.wrought.is_empty())) else 0.0
	return Rect2(c.position.x + 26, c.end.y - 142 - tall, c.size.x - 52, 118 + tall)


## The bench: a generated piece in use is being fused, and the cloth holds what can be fed to it (h.tab "bench", so
## opening the smith anew or taking another strip ends it). `_way`: which of arms.gd `choices` the slip shows.
var _way := 0
var _into := ""


## The piece on the bench.
func _onto() -> String:
	return _into if Run.data.equipped.values().has(_into) else str(Run.data.equipped.weapon)


func _bench() -> bool:
	return _shop() and h.tab == "bench"


## The anvil (h.tab "recast"): the generated piece in use lies there to be forged again (arms.gd, "Re-forging"), and once that is
## paid for the smith's offer beside it, to be read one against the other and one of them taken.
func _anvil() -> bool:
	return _shop() and h.tab == "recast"


func _offer() -> bool:
	return Run.arms().offered(_onto())


func _ways() -> Array:
	return Run.maker(_onto()).choices(_onto(), _shown())


func _fuse_arms(id: String) -> void:
	if _may_feed(id) != "":
		h.tab = "bench"
		_into = id
		h.page = 0
		h.pick = ""
		_way = 0


## The slip's button; the blade in hand has two at the smith (hone, combine), one over the other.
func _act_rect(which := 0) -> Rect2:
	var r := _slip_rect()
	if _pair(_shown()):
		return Rect2(r.end.x - 216, r.position.y + 10 + which * 50.0, 202, 46)
	return Rect2(r.end.x - 176, r.position.y + 32, 160, 54)


## A thing whose slip has its buttons one over the other: the piece at the smith, and a meal in the bag.
func _pair(id: String) -> bool:
	return _hones(id) or _eats(id)


func _eats(id: String) -> bool:
	return not _shop() and not _till() and Craft.MATS.get(id, {}).has("meal") and h.world.get("war") == null


## The buttons on the slip of `id` (desk_spots.gd asks too).
func buttons(id: String) -> Array:
	if _pair(id):
		return range(_says(id).size()).map(_act_rect)
	return [_act_rect()] if id != "" and _verb(id) != "" else []


## The thing the slip is about: what was pointed at, or the blade in hand when the smith's arms are first laid out.
func _shown() -> String:
	if h.pick != "":
		return h.pick
	if _bench() or _anvil():
		return _things()[-1 if _anvil() else 0]
	return str(Run.data.equipped.weapon) if _shop() and _group() == "arms" else ""


func _hones(id: String) -> bool:
	return _bench() or _anvil() or id != "" and _shop() and not h.sell_mode and not _back() and Run.data.equipped.get(Items.slot_of(id), "") == id and (_smith_works(id) or _forged(id) and Run.maker(id) != null)


func _job_rect() -> Rect2:
	return Rect2(_cloth().position.x + 30, _slip_rect().position.y - 38, 190, 34)


func can_track() -> bool:
	return _shop() and h.world.is_land and h.world.get("guide") != null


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
	if _bench():
		return Run.maker(_onto()).feeds(_onto())
	if _anvil():
		return [_onto(), _onto() + "~"] if _offer() else [_onto()]
	if _back():
		return Run.data.sold.map(func(row): return row[0]).filter(func(id): return Craft.MATS.has(id) == _till())
	if _shop():
		return _stock(g)
	for slot in Items.SLOTS:
		if g == "all" or SLOT_GROUP[slot] == g:
			out.append_array(Items.for_slot(slot).filter(func(id): return Run.data.inventory.has(id)))
	if g in ["all", "goods"]:
		if int(Run.data.potions) > 0 and not _till():
			out.append("flask")
		if Run.whetstones() > 0 and not _till():
			out.append("whetstone")
		if not _till():
			out.append_array(_kit())
		out.append_array(Craft.MATS.keys().filter(func(id): return Run.mat(id) > 0 and not (_till() and Craft.MATS[id].get("keep", false))))
	return out


## What is made at a station and is no gear or material: the axe and the pick in use, and the oil on the blade. Ids as
## art.json has them ("axe2"), and "oil_frost". The save keeps them outside the bag, so they are listed here to be seen.
func _kit() -> Array:
	var out: Array = []
	for t: String in ["axe", "pick"]:
		if int(Run.data.tools.get(t, 0)) > 0:
			out.append("%s%d" % [t, int(Run.data.tools[t])])
	if not Run.oil().is_empty():
		out.append("oil_%s" % Run.oil()[0])
	return out


static func _is_kit(id: String) -> bool:
	return id.begins_with("oil_") or id.length() < 6 and (id.begins_with("axe") or id.begins_with("pick"))


## Turn to the sheet that holds `id` and pick it, if it is on this strip.
func find(id: String) -> void:
	var at := _things().find(id)
	if at >= 0:
		h.page = at / (_across() * _down())
		h.pick = id


## The smith's side of it: what is for sale (and, among the weapons, what can only be found), or what could be sold.
func _stock(g: String) -> Array:
	var out: Array = []
	if g == "goods":
		return ["flask", "arrow", "whetstone"]
	if g == "arms":
		out = Run.arms().today() + Run.arms().kept()  # today's three, then the hero's own that can be fused
	elif g == "worn":
		out = (Run.wear().today() if Run.wear() != null else []) + Run.data.wrought.keys()
	for slot in Items.SLOTS:
		for id in Items.for_slot(slot):
			var owned: bool = Run.data.inventory.has(id)
			if g == "sell":
				if owned and Run.data.equipped.get(slot, "") != id and not Items.STARTING.values().has(id):
					out.append(id)
			elif SLOT_GROUP[slot] == g and not _forged(id) and (owned or slot == "weapon" or Items.tier(id) >= 4 or not Items.info(id).get("loot", false)):
				out.append(id)
	return out


func _turn_at(step: int) -> Vector2:
	var c := _cloth()
	return Vector2(c.end.x - 72 + step * 22.0, _slip_rect().position.y - 19)


func _sheets(n: int) -> int:
	return maxi(1, int(ceil(float(n) / (_across() * _down()))))


## The next sheet of the cloth, or the one before (the wheel, and the two arrows).
func turn(step: int) -> void:
	if _group() == "lineage":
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
	if _group() != "lineage":
		var id := _at(pos)
		if id != "":
			if id != h.pick:
				_sure = ""
				_way = 0
			h.pick = id


## A touch screen's first tap only picks and reads, so its second tap is the yes; a mouse's first click asks.
func _asks() -> bool:
	return BUY_CONFIRM and not Look.touch()


func press(pos: Vector2) -> void:
	if pos.distance_to(_close_at()) < (44.0 if Look.touch() else 30.0):
		if _bench() or _anvil():
			h.tab = _group()
			h.pick = ""
			return
		h._close()
		return
	var strips := _strips()
	for i in strips.size():
		if h._tap(_strip_rect(i)).has_point(pos):
			if _group() == "lineage" and h.fitting != null:
				h.fitting.try_on(0)
			h.sell_mode = strips[i][0] == "sell"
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
	if can_track() and _job_rect().has_point(pos):
		track()
		return
	var shown := _shown()
	if _pair(shown):
		for i in _says(shown).size():
			if _act_rect(i).has_point(pos):
				if _eats(shown):
					_eat(shown, i == 1)
				elif _anvil():
					_recast(shown, i)
				elif not _bench():
					if i == 2:
						_into = shown
						h.tab = "recast"
						h.pick = ""
						h.page = 0
						_sure = ""
					else:
						_forge(shown, i == 1)
				elif i == 0:
					_way = (_way + 1) % _ways().size()
					_sure = ""
					h._note_age = 9.0
					h.queue_redraw()  # nothing the still screen watches has changed (world_hud.gd _still_key)
				else:
					_feed(shown)
				return
	elif shown != "" and _verb(shown) != "" and _act_rect().has_point(pos):
		_act(shown)
		return
	var id := _at(pos)
	if id == "":
		return
	if id == h.pick and not _bench() and not _anvil():
		if not (Craft.MATS.get(id, {}).has("rank") or not _till() and Craft.MATS.get(id, {}).has("does")):  # Harry's things are used, and bought, and a meal eaten, by the button alone
			_act(id)
	elif id != h.pick:
		h.pick = id
		_way = 0


## Always asked twice, on a touch screen too: what is fed is gone.
func _feed(id: String) -> void:
	var into := _onto()
	if _sure != "feed " + id:
		_sure = "feed " + id
		h._say("%s is gone for good. Press again to fuse it in." % _name(id))
	else:
		_sure = ""
		_fed(into, id, _way)
		h.tab = _group()
		h.pick = into


## One piece of gear, or up to five of a material: as many as the purse can pay for.
func _back_count(id: String) -> int:
	return clampi(int(Run.data.gold) / _worth(id), 1, mini(Run.sold(id), 5)) if _till() else 1


## Sold by mistake: it comes back for what was paid for it. Gear comes back at the rank it had, not put on; as a spare
## when another has been come by since.
func _buy_back(id: String) -> void:
	var n := _back_count(id)
	var garlic := n * _worth(id)
	if int(Run.data.gold) < garlic:
		h._say("Needs %d more garlic." % (garlic - int(Run.data.gold)))
		return
	Run.data.gold -= garlic
	Run.sold_add(id, -n)
	if _till():
		Run.add_mat(id, n)
	elif Run.data.inventory.has(id):
		Run.add_spare(id)
	else:
		Run.data.inventory.append(id)
	Sfx.ui("coin")
	Run.save()
	h._say("Bought back %d for %d garlic." % [n, garlic] if _till() else "Bought back for %d garlic." % garlic)
	if Run.sold(id) == 0:
		h.pick = ""


func _act(id: String) -> void:
	if _back():
		_buy_back(id)
		return
	if _till():
		var n := mini(Run.mat(id), 5)
		var garlic := n * int(Craft.MATS[id].price)
		Run.add_mat(id, -n)
		Run.sold_add(id, n)
		Run.data.gold += garlic
		Sfx.ui("coin")
		Run.save()
		h._say("Sold %d for %d garlic." % [n, garlic])
		if Run.mat(id) == 0:
			h.pick = ""
		return
	if id == "arrow" and _shop():
		if int(Run.data.gold) < _bundle():
			h._say("Not enough garlic.")
			return
		Run.data.gold -= _bundle()
		Run.add_mat("arrow", BUNDLE)
		Run.save()
		Sfx.ui("coin")
		h._say("%d arrows bought. You have %d." % [BUNDLE, Run.mat("arrow")])
		return
	if id == "whetstone":
		if _shop():
			h._say(Run.making().call(&"buy_stone"))
		return
	if Items.slot_of(id) == "" and not _shop():
		if _verb(id) != "" and Craft.MATS[id].has("charm"):
			_eat(id, false)
		elif _verb(id) != "":
			h.world.tradesman().use(id)
		return
	var sheet := h.page
	_use(id)
	h.page = sheet
	if not _things().has(h.pick):
		h.pick = ""


## The smith sells arrows by the bundle, at twice what the trader gives for them.
const BUNDLE := 10
func _bundle() -> int:
	return BUNDLE * 2 * int(Craft.MATS.arrow.price)


## A meal is eaten or a charm hung on. While another is at work the first press asks. `auto`: the other button of a meal.
func _eat(id: String, auto: bool) -> void:
	var m := Run.making()
	if auto:
		Run.data.settings["auto_meal"] = not m.call(&"auto")
		Run.save()
		h._say("Before a fight the best meal is eaten by itself, for its health only." if m.call(&"auto") else "Nothing is eaten unless you eat it here.")
		return
	var now := Run.meal() if m.call(&"kind", id) == "meal" else Run.charm()
	if not now.is_empty() and _sure != "eat " + id:
		_sure = "eat " + id
		h._say("In place of the %s, %s? Press again." % [str(Craft.MATS[now[0]].name).to_lower(), m.call(&"_left", now)])
		return
	_sure = ""
	h._say(m.call(&"take", id))
	Sfx.ui("ui_open")


## The anvil's buttons: pay for an offer, or take one of the two.
func _recast(id: String, which: int) -> void:
	var piece := _onto()
	if _offer():
		h._say(Run.arms().settle(piece, id != piece))
		_sure = ""
		h.pick = ""
		h.world.refresh_hero()
		return
	var what := "quirk" if which == 0 else "procs"
	if what == "procs" and not _tricks(piece):
		h._say("It has none to change. Fuse one into it first.")
		return
	var cost: int = Run.arms().recast_price(piece)
	if _sure != what:
		_sure = ""
	if not _afford(cost) or not _agreed(what, "%d garlic for another %s. You keep whichever you like. Press again." % [cost, "quirk" if which == 0 else _trick_word(piece)]):
		return
	Run.data.gold -= cost
	Run.arms().offer(piece, what)
	Run.save()
	Sfx.ui("craft")
	h.pick = ""
	h._say("There. Read them both, then take one.")


## Whether a generated piece has procs (a weapon) or an effect (armour) to change.
static func _tricks(id: String) -> bool:
	return Items.info(id).has("effect") if id.begins_with("f_w") else not (Items.info(id).get("procs", []) as Array).is_empty()


static func _trick_word(id: String) -> String:
	return "effect" if id.begins_with("f_w") else "set of tricks"


## What the slip's button says, or "" when there is nothing to do with the thing.
func _verb(id: String) -> String:
	var slot := Items.slot_of(id)
	if _back():
		return "%d FOR %d" % [_back_count(id), _back_count(id) * _worth(id)] if _till() else "BUY  %d" % _worth(id)
	if _till():
		return "SELL %d" % mini(Run.mat(id), 5)
	if _shop() and h.sell_mode:
		return "SELL  %d" % _worth(id)
	if _shop() and id == "arrow":
		return "%d FOR %d" % [BUNDLE, _bundle()]
	if id == "whetstone":
		return "BUY  %d" % Run.making().STONE if _shop() and Run.making().call(&"stone_here") else ""
	if _shop() and (id == "flask" or not Run.data.inventory.has(id)):
		if id == "flask":
			return "BUY  %d" % Items.FLASK_PRICE
		return ("SURE?  %d" if _sure == id else "BUY  %d") % int(Items.info(id).price) if Run.can_use(id) and not Items.info(id).get("loot", false) else ""
	if slot == "":
		if Craft.MATS.get(id, {}).has("does"):
			return ("SURE?" if _sure == "eat " + id else "EAT" if _eats(id) else "HANG IT ON") if h.world.get("war") == null else ""
		var use: String = Craft.MATS.get(id, {}).get("use", "")  # Harry's odd things (harry.gd), on the land
		return use if use != "" and h.world.is_land and h.world.get("war") == null and h.world.tradesman() != null else ""
	if Run.data.equipped.get(slot, "") == id:
		return "TAKE OFF" if Items.STARTING[slot] == "" else ""
	return "WEAR" if Run.can_use(id) and SLOT_GROUP[slot] == "worn" else ("TAKE UP" if Run.can_use(id) else "")


## What the smith pays (items.gd `worth`). The trader pays a material's whole price.
func _worth(id: String) -> int:
	if Craft.MATS.has(id):
		return int(Craft.MATS[id].price)
	return Items.worth(id)


func _many(id: String) -> int:
	if _back():
		return Run.sold(id)
	if id == "flask":
		return int(Run.data.potions)
	if id == "whetstone":
		return Run.whetstones()
	return Run.mat(id) if Craft.MATS.has(id) else 1 + Run.spares(id)


func draw(s: Vector2) -> void:
	var c := _cloth()
	InkUi.cloth(h, c, Look.lean())
	var strips := _strips()
	for i in strips.size():
		var sr := _strip_rect(i)
		InkUi.strip(h, sr, strips[i][0] == _group())
		h._text(strips[i][1], Vector2(sr.get_center().x, sr.position.y + 28), 17, Color.WHITE, true, 74)
	var war: Variant = h.world.get("war")  # War has a purse and goods of its own, apart from the story's
	h._garlic(Vector2(c.end.x - 158, c.position.y + 44), 11.0)
	h._text(InkUi.count(int(Run.data.gold) if war == null else war.purse()), Vector2(c.end.x - 140, c.position.y + 50), 20, Color.WHITE, false, 72)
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
		h._text("Your pack is empty. Gather in the land, then sell here." if _till() and not _back() else "What you sell waits here, to buy back." if _back() else "Nothing to spare. What you wear stays with you." if _group() == "sell" else "Nothing here yet.", Vector2(c.get_center().x, c.position.y + 190), 20, Color(1, 1, 1, 0.7))
	if sheets > 1:
		h._text("%d / %d" % [sheet + 1, sheets], _turn_at(-1) + Vector2(-44, 6), 15, Color.WHITE)
		InkUi.seal(h, _turn_at(-1), 18.0, "prev", false, InkUi.NAVY, 1.0 if sheet > 0 else 0.4)
		InkUi.seal(h, _turn_at(1), 18.0, "next", false, InkUi.NAVY, 1.0 if sheet < sheets - 1 else 0.4)
	if can_track():
		var jr := _job_rect()
		var job := "Find work" if Run.data.task.is_empty() else "Track job"
		InkUi.stroke(h, jr, InkUi.INK, 13, 0.8, "bag ")
		h._text(job if Look.touch() else job + "   T", jr.get_center() + Vector2(-6, 6), 17, Color.WHITE, true, 150)
	_draw_slip(_shown() if things.has(_shown()) else "")
	if _till():
		return
	if not _shop() and h.world.get("war") == null:
		var on: String = Run.making().call(&"status")
		if on != "":
			var sr := Rect2(c.position.x + 30, _slip_rect().position.y - 38, minf(h.text_width(on, 15) + 50.0, c.size.x - 200.0), 34)
			InkUi.stroke(h, sr, InkUi.INK, 13, 0.8, "bag ")
			h._text(on, sr.get_center() + Vector2(-6, 5), 15, InkUi.JADE, true, sr.size.x - 40.0)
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
	var on: bool = slot != "" and not _back() and Run.data.equipped.get(slot, "") == id
	if on:
		InkUi.ring(h, at, 34.0, InkUi.BRASS)
	var fits: bool = slot == "" or on or Run.can_use(id)
	if _shop():
		if slot != "" and not _back() and not Run.data.inventory.has(id) and Items.info(id).get("loot", false):
			fits = false
		_price(id, slot, at)
		at.y -= 7.0
	var t: Texture2D = Art.icon(id.replace("3", "2") if _is_kit(id) else id)  # the ember tools have no picture of their own
	if t != null:
		h.draw_texture_rect(t, Rect2(at - Vector2(32, 32), Vector2(64, 64)) if not _shop() else Rect2(at - Vector2(27, 27), Vector2(54, 54)), false, _tint(id) if fits else Color(0.55, 0.5, 0.55, 0.75))
	else:
		# No picture yet: a pouch (or crossed blades), and its name on two short lines.
		InkUi.mark(h, at + Vector2(3, -11), 0.62, "pouch" if slot == "" else "moves", InkUi.PAPER)
		var lines := h._wrap(_name(id), 13, CELL - 10.0).slice(-2) if not _shop() else []
		for i in lines.size():
			h._text(lines[i], at + Vector2(0, 19 + i * 13), 13, Color.WHITE, true, CELL - 6)
	var n := _many(id)
	if n > 1 or slot == "" and not _shop() and not _is_kit(id):
		InkUi.tally(h, h._font, n, r.position + Vector2(5, 19))
	var lvl := Run.upgrade_level(id) if slot != "" else 0
	if _anvil():
		h._text("offered" if id.ends_with("~") else "yours", Vector2(at.x, r.end.y - 4), 15, InkUi.JADE if id.ends_with("~") else Color.WHITE)
	if _forged(id):
		h._diamond(r.position + Vector2(66, 14), 8.0, InkUi.INK)
		h._diamond(r.position + Vector2(66, 14), 5.5, Color(MARKS[Items.info(id).rarity]))
	if lvl > 0 and not _anvil():
		h._text("+%d" % lvl, r.end - Vector2(30, 8), 17, InkUi.JADE, false)


## A generated thing's picture is its base's, washed in its maker's first colour (arms.gd SCHOOLS), so a school is told in the bag.
func _tint(id: String) -> Color:
	var who: Array = Run.arms().SCHOOLS.get(Items.info(id).get("school", ""), []) if _forged(id) else []
	return Color.WHITE if who.is_empty() else Color.WHITE.lerp(Color(str(who[2]).get_slice(" ", 0)), 0.6)


## What a thing costs at the smith, or fetches, under it: red when the purse is short, nothing for what is already yours.
func _price(id: String, slot: String, at: Vector2) -> void:
	if _anvil():
		return
	if id == "whetstone" and not Run.making().call(&"stone_here"):
		h._text("tomorrow", at + Vector2(0, 35), 15, Color(1, 1, 1, 0.7))
		return
	var n: int = Items.FLASK_PRICE if id == "flask" else Run.making().STONE if id == "whetstone" else _bundle() if id == "arrow" else int(Items.info(id).price)
	if h.sell_mode or _back():
		n = _worth(id)
	elif slot != "" and Run.data.inventory.has(id):
		return
	elif slot != "" and Items.info(id).get("loot", false):
		h._text("find it" if Craft.recipe_for_item(id).is_empty() else "forge it", at + Vector2(0, 35), 15, Color(1, 1, 1, 0.7))
		return
	var short: bool = not h.sell_mode and int(Run.data.gold) < n
	h._text(InkUi.count(n), at + Vector2(0, 35), 15, Color(1.0, 0.62, 0.55) if short else Color.WHITE)


func _name(id: String) -> String:
	if id == "flask":
		return "Flask"
	if id == "whetstone":
		return "Whetstone"
	if id.begins_with("oil_"):
		return "%s oil" % id.substr(4).capitalize()
	if _is_kit(id):
		return "%s %s" % [Craft.TOOL_NAMES[int(id.right(1))].capitalize(), id.left(-1)]
	return Craft.MATS[id].name if Craft.MATS.has(id) else Items.info(id).name


## The paper slip under the things: the name, what it does, what it would change, and the button.
func _draw_slip(id: String) -> void:
	var r := _slip_rect()
	InkUi.slip(h, r)
	var x := r.position.x + 20
	var y := r.position.y
	var note := h._note if h._note_age < 2.5 else ""
	if id == "" and h.world.get("war") != null:
		InkUi.words(h, h._font, "Your bag in War", Vector2(x, y + 42), 30)
		InkUi.words(h, h._font, "Carried: " + h.world.war.held("bag"), Vector2(x, y + 70), 17, DIM_INK, r.size.x - 40)
		InkUi.words(h, h._font, "In the bank: " + h.world.war.held("bank"), Vector2(x, y + 98), 17, DIM_INK, r.size.x - 40)
		return
	if id == "":
		InkUi.words(h, h._font, "The trader" if _till() else "The smith" if _shop() else "Your bag", Vector2(x, y + 42), 30)
		var tip := "Tap a thing to read about it, and again to deal." if Look.touch() else "Point at a thing to read about it. A deals." if Look.pad() else "Point at a thing to read about it. Click to deal."
		InkUi.words(h, h._font, note if note != "" else tip if _shop() or _till() else ("Tap a thing to read about it, and again to put it on." if Look.touch() else "Point at a thing to read about it. A puts it on." if Look.pad() else "Point at a thing to read about it. Click to put it on."), Vector2(x, y + 70), 17, DIM_INK, r.size.x - 40)
		InkUi.words(h, h._font, "" if _till() else _sets(), Vector2(x, y + 98), 15, DIM_INK, r.size.x - 40)
		return
	var verb := _verb(id)
	var hones := _hones(id)
	var room := r.size.x - 40 - (212.0 if _pair(id) else (170.0 if verb != "" else 0.0))
	var slot := Items.slot_of(id)
	var lvl := Run.upgrade_level(id) if slot != "" else 0
	var art: Dictionary = Content.dict("art", "icons").get(id, {})
	var made := _forged(id)
	var rare := str(Items.info(id).rarity if made else Craft.MATS.get(id, {}).get("rank", art.get("rarity", "common")))
	var foot := y + (r.size.y - 13.0 if made else 98.0)
	var w := InkUi.words(h, h._font, _name(id) + (" +%d" % lvl if lvl > 0 else ""), Vector2(x, y + 40), 30, InkUi.INK, room * 0.7)
	var beside := rare if slot == "" or Items.gate_skill(id) == "" else "%s  •  %s" % [rare, Items.tier_name(id)]
	InkUi.words(h, h._font, beside, Vector2(x + w + 14, y + 39), 15, Color(RARITY.get(rare, "#5A5348")), room - w - 14)
	var own := Items.procs_text(id) if slot != "" else ""
	if own != "":  # a named weapon with a proc (Old Sumi's) or a piece of a set: three lines closer together
		InkUi.words(h, h._font, own, Vector2(x, y + 84), 16, Color("#6B3FA8"), room)
		foot = y + 105.0
	InkUi.words(h, h._font, _about(id, slot), Vector2(x, y + (62.0 if own != "" else 67.0)), 17, InkUi.INK, room)
	if made:
		var said: Array = Run.maker(id).lines(Items.info(id)) if Run.maker(id) != null else []
		for i in said.size():
			InkUi.words(h, h._font, said[i], Vector2(x, y + 91 + i * 23), 17, DIM_INK if i == 0 else Color("#6B3FA8"), room)
	if note != "":
		InkUi.words(h, h._font, note, Vector2(x, foot), 17, Color("#A8341F"), room)
	elif _bench():
		InkUi.words(h, h._font, "Fed to %s: %s." % [_name(_onto()), _ways()[_way][0]], Vector2(x, foot), 17, Color("#1B6B48"), room)
	elif _anvil():
		if id.ends_with("~"):
			var ox := x
			for tok in _compare(id):
				if ox > x + room - 70.0:
					break
				ox += InkUi.words(h, h._font, tok[0], Vector2(ox, foot), 17, Color("#1B6B48") if tok[1] else Color("#A8341F")) + 16.0
		else:
			InkUi.words(h, h._font, "As it is now." if _offer() else "Forged again for garlic, dearer each time. You keep whichever you like.", Vector2(x, foot), 17, DIM_INK, room)
	elif _back():
		InkUi.words(h, h._font, "Yours again for what you were paid%s." % (": %d garlic each" % _worth(id) if _till() else ""), Vector2(x, foot), 17, DIM_INK, room)
	elif hones:
		var fuse_say := "Fuse for %s, kept for good." % _gain_words(id) if _can_grow(id) else "Last rank, kept for good."
		InkUi.words(h, h._font, fuse_say if slot != "weapon" else "%s  Whetstones: %d." % [_edge_words(id), Run.whetstones()], Vector2(x, foot), 17, DIM_INK, room)
	elif _shop() and slot != "" and not Run.data.inventory.has(id) and Items.info(id).get("loot", false):
		var how := Craft.recipe_for_item(id)
		var whence := str(Items.info(id).get("drops", "the land's foes"))
		InkUi.words(h, h._font, "Only found: %s." % whence if how.is_empty() else "Forge at Smithing %d, or found: %s." % [how.level, whence], Vector2(x, foot), 17, Color("#A8341F"), room)
	elif slot != "" and Run.data.equipped.get(slot, "") == id:
		var worn := "Worn now."
		if slot == "weapon":
			worn = "In hand.  Mastery %d of 5, which earns perk points." % Run.mastery_level(id)
		InkUi.words(h, h._font, worn, Vector2(x, foot), 17, DIM_INK, room)
	elif slot != "" and not Run.can_use(id):
		InkUi.words(h, h._font, "Opens at %s." % Items.gate_label(id), Vector2(x, foot), 17, Color("#A8341F"), room)
	elif slot != "":
		var tx := x
		for tok in _compare(id):
			if tx > x + room - 70.0:
				break
			tx += InkUi.words(h, h._font, tok[0], Vector2(tx, foot), 17, Color("#1B6B48") if tok[1] else Color("#A8341F")) + 16.0
	else:
		InkUi.words(h, h._font, _uses(id), Vector2(x, foot), 17, DIM_INK, room)
	if _pair(id):
		_draw_hone(id, lvl)
	elif verb != "":
		var a := _act_rect()
		InkUi.stroke(h, a, InkUi.RED, 5, 1.0, "bag ")
		h._text(verb, a.get_center() + Vector2(-6, 7), 22, Color.WHITE, true, 126)


## What the slip's buttons say, one over the other, and whether each can be pressed: [[words, able], ...].
func _says(id: String) -> Array:
	if _eats(id):
		return [[_verb(id), true], ["AUTO MEAL: %s" % ("ON" if Run.making().call(&"auto") else "OFF"), false]]
	if _anvil():
		if _offer():
			return [["TAKE THE NEW ONE" if id.ends_with("~") else "KEEP THE OLD ONE", true]]
		var cost: int = Run.arms().recast_price(id)
		var able := int(Run.data.gold) >= cost
		return [["SURE?  %d" % cost if _sure == "quirk" else "NEW QUIRK  %d" % cost, able],
			["SURE?  %d" % cost if _sure == "procs" else "NEW %s  %d" % ["EFFECT" if id.begins_with("f_w") else "TRICKS", cost], able and _tricks(id)]]
	var says := _smith_says(id, _sure) + ([["FORGE IT AGAIN", true]] if _forged(id) and not _bench() else [])
	if _bench():
		var n := _ways().size()
		says = [["ONE WAY ONLY" if n < 2 else "OTHER WAY  %d / %d" % [_way + 1, n], n > 1], ["SURE?" if _sure == "feed " + id else "FUSE IT IN", true]]
	return says


func _draw_hone(id: String, _lvl: int) -> void:
	var says := _says(id)
	for i in says.size():
		if says[i][0] == "":
			continue
		var a := _act_rect(i)
		InkUi.stroke(h, a, InkUi.RED if says[i][1] else DIM_INK, 5 + i, 1.0, "bag ")
		h._text(says[i][0], a.get_center() + Vector2(-6, 6), 17, Color.WHITE, true, 146)


func _about(id: String, slot: String) -> String:
	if slot != "":
		var recipe := Craft.recipe_for_item(id) if _shop() and not Run.data.inventory.has(id) and not Items.info(id).get("loot", false) else {}
		return Items.describe(id, Run.upgrade_level(id)) + ("" if recipe.is_empty() else ".  Or forge it at %s %d." % [Craft.SKILLS[recipe.skill].name, recipe.level])
	if id == "flask":
		return "Heals 45%% in a fight. You can hold %d." % Items.MAX_FLASKS
	if id == "whetstone":
		return "An edge's last steps want one each, at the smith."
	if id.begins_with("oil_"):
		return "On your blade for %d more fights, in place of its own element." % int(Run.oil()[1])
	if _is_kit(id):
		return "In use whenever you %s. A better one takes its place." % ("fell a tree" if id.begins_with("axe") else "mine a rock")
	var m: Dictionary = Craft.MATS[id]
	if id == "arrow" and _shop():
		return "A bundle of %d. A bow takes one for each shot, and those that miss can be picked up." % BUNDLE
	if m.has("does"):
		return str(Run.making().call(&"words", id)) + "."
	if id == "tonic":
		return "Drunk before the next fight, to start it with a full surge."
	return m.get("about", "The trader pays %d garlic each." % m.price)


## What a material goes into, as many as fit a line.
func _uses(id: String) -> String:
	if id == "whetstone":
		return "He has one a day. Or the anvil: gritstone and iron ore." if _shop() else "You have %d." % Run.whetstones()
	if Craft.MATS.get(id, {}).has("does"):
		return "One meal works at a time." if _eats(id) else "One charm hangs on you at a time."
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
		if int(counts[id]) >= 3:
			out += Items.worn_text(id)
	return out


## Behind the figures under the heir: a brush stroke, not a box.
func _plate(r: Rect2) -> void:
	InkUi.stroke(h, r.grow_individual(14, 8, 26, 8), InkUi.INK, 11, 0.86, "bag ")


func _lineage_button(index: int) -> Rect2:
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
	InkUi.stroke(h, r, InkUi.RED if lit else InkUi.NAVY, int(r.position.x) % 7, 1.0, "bag ")
	h._text(label, r.get_center() + Vector2(-6, 6), 17, Color.WHITE, true, r.size.x - 60)


func _lineage_row(r: Rect2, selected: bool, owned: bool) -> void:
	var y := r.get_center().y
	if selected:
		InkUi.stroke(h, r, InkUi.INK, 4, 0.55, "bag ")
	if owned:
		InkUi.ring(h, Vector2(r.position.x - 4, y), 9.0, InkUi.BRASS)

extends RefCounted

## The other clans of a sealed realm, as far as its host tells of them, what each is to this one, and the last things that befell
## this player there: a page over the realm's scroll (realm_page.gd), as the exchange is (realm_barter.gd).
## An alliance is the host's word and both leaders': one offers, the other takes it. It is asked for with the row that was on the
## page (`token`), so what has changed meanwhile is refused and not taken for something else. A happening is shown with what the
## host said of it and no more: who did harm that nobody saw is not guessed at.

const ROWS := 4
const IS := {"none": "No word between you", "offered": "You have offered. Their leader must take it", "invited": "Their leader offers an alliance", "allied": "Allies"}
const GREEN := Color("#1B6B48")
var _from := 0
var _sure := ""  # the clan whose alliance is about to be ended
var _buttons := {}


func spots(page: RefCounted) -> Array:
	return [page._quit().get_center()] + _buttons.values().map(func(b: Dictionary) -> Vector2: return b.r.get_center())


func _leads(s: RefCounted) -> bool:
	return s.clan().get("members", {}).get(s._me, {}).get("rank", "") == "leader"


func _button(page: RefCounted, row: Dictionary, act: String, at: Vector2, w: float, text: String, red := false) -> void:
	var r := Rect2(page._scroll().position + at, Vector2(w, 36))
	page._button(r, text, red, 14)
	_buttons["%s %s" % [act, row.get("id", "")]] = {"r": r, "act": act, "row": row}


func draw(page: RefCounted, s: RefCounted) -> void:
	_buttons.clear()
	var p: Rect2 = page._scroll()
	var o := p.position
	var rows: Array = s.view.get("pacts", [])
	var order := ["invited", "allied", "offered", "none"]
	rows = rows.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return order.find(a.relation) < order.find(b.relation) if a.relation != b.relation else String(a.id) < String(b.id))
	_from = _from if _from < rows.size() else 0
	var waits: bool = not s.orders.wait.is_empty()
	page._title("Allies and events", o + Vector2(34, 58), 32, p.size.x - 110, page.INK, false)
	page._head("OTHER CLANS", p, 100)
	if rows.is_empty():
		page._lines("Found or join a clan first: an alliance is between two clans." if s.clan().is_empty() else "No other clan is known to you yet. One is once you have met its flag, or while its people are about.", o + Vector2(34, 134), 17, p.size.x - 72)
	for i in mini(rows.size() - _from, ROWS):
		var row: Dictionary = rows[_from + i]
		var at := Vector2(34, 114 + i * 46)
		var acts := _acts(s, row) if not waits else []
		var ink: Color = {"allied": GREEN, "invited": page.RUST}.get(row.relation, page.DIM)
		page._ink(row.name, o + at + Vector2(0, 19), 19, page.INK, false, 196 if acts.size() > 1 else 250)
		page._ink(IS.get(row.relation, ""), o + at + Vector2(0, 36), 13, ink, false, 196 if acts.size() > 1 else 250)
		var x := 416.0
		for a: Array in acts:
			x -= a[2]
			_button(page, row, a[0], Vector2(x, at.y + 3), a[2], a[1], a[3])
			x -= 4.0
	if rows.size() > ROWS:
		_button(page, {}, "more", Vector2(296, 73), 120, "MORE (%d)" % rows.size())
	var tell := "Allies cannot fight, raid or overclaim each other. Land and vaults stay apart."
	if waits:
		tell = "Waiting for the host's receipt."
	elif not rows.is_empty() and not _leads(s):
		tell = "Only your clan's leader can offer, take or end an alliance."
	if page._note() != "":
		tell = page._note()
	page._ink(tell, o + Vector2(225, 314), 14, page.RUST if page._note() != "" else page.DIM, true, 386)
	page._head("WHAT BEFELL YOU HERE, AS THE HOST SAW IT", p, 344)
	var past: Array = s.view.get("history", []).duplicate()
	past.reverse()
	if past.is_empty():
		page._ink("Nothing yet.", o + Vector2(34, 378), 17, page.DIM, false)
	var now := int(Time.get_unix_time_from_system()) + int(s._clock)
	for i in mini(past.size(), 10):
		var e: Dictionary = past[i]
		var y := 374 + i * 23
		page._ink(words(page, s, e), o + Vector2(34, y), 15, page.RUST if e.event in ["robbed", "o_wall", "o_fallen", "o_seized", "o_drop"] else page.INK, false, 300)
		page._ink(ago(now - int(e.at)), o + Vector2(416 - 66, y), 13, page.DIM, false, 68)
	page._button(page._quit(), "BACK", false, 16)


## What can be done about a clan: [order, words, width, red], from the right.
func _acts(s: RefCounted, row: Dictionary) -> Array:
	if not _leads(s):
		return []
	match row.relation:
		"none": return [["offer", "OFFER", 104, false]]
		"offered": return [["end", "WITHDRAW", 124, false]]
		"invited": return [["end", "NO", 72, false], ["accept", "ACCEPT", 104, true]]
		"allied": return [["end", "SURE?" if _sure == row.id else "END IT", 104, _sure == row.id]]
	return []


func press(page: RefCounted, s: RefCounted, pos: Vector2) -> bool:
	if page._quit().has_point(pos):
		return true
	for k: String in _buttons:
		if not _buttons[k].r.has_point(pos):
			continue
		var act: String = _buttons[k].act
		var row: Dictionary = _buttons[k].row
		_buttons.clear()  # a second tap waits for what is drawn next
		if act == "more":
			_from = _from + ROWS if _from + ROWS < s.view.get("pacts", []).size() else 0
			return false
		if act == "end" and row.relation == "allied" and _sure != row.id:
			_sure = row.id
			return false
		_sure = ""
		var no: String = s.pact(row.id, act, row.token if act != "offer" else "")
		page.h._say(no)
		Sfx.ui("ui_close" if no != "" else "quest")
		return false
	_sure = ""
	return false


## "3 oak log, 2 iron ore": goods that came or went, in numbers alone.
static func _goods(page: RefCounted, e: Dictionary) -> String:
	var g: Variant = e.get("goods")
	if not g is Dictionary or g.is_empty():
		return ""
	var out := PackedStringArray()
	for id: String in g:
		out.append("%d %s" % [absi(int(g[id])), "garlic" if id == "garlic" else String(page._label(id)).to_lower()])
	return ", ".join(out)


## One happening in a few words, from the fields it came with.
func words(page: RefCounted, s: RefCounted, e: Dictionary) -> String:
	var goods := _goods(page, e)
	match e.event:
		"exchange":
			var came := {}
			var went := {}
			for id: String in e.get("goods", {}):
				(came if int(e.goods[id]) > 0 else went)[id] = e.goods[id]
			return "Traded %s for %s" % [_goods(page, {"goods": went}), _goods(page, {"goods": came})]
		"house":
			var n := int(e.get("goods", {}).get("garlic", 0))
			return "Staked %d garlic at the table" % -n if n < 0 else "The table paid you %d garlic" % n if e.get("phase") == "settled" else "%d garlic at the table" % n
		"pact":
			var other := "another clan"
			for row: Dictionary in s.view.get("pacts", []):
				if row.id == e.get("other"):
					other = row.name
			return {"offer": "Alliance offered: %s", "accept": "Allied with %s", "end": "No alliance with %s any more"}.get(e.get("action", ""), "Word with %s") % other
		"robbed": return "Your vault was robbed: %s" % goods if goods != "" else "Your vault was robbed"
		"o_took": return "You took %s" % goods
		"o_drop": return "You dropped %s" % goods
		"o_got": return "You picked up %s" % goods
		"o_home": return "You brought home %s" % goods
		"o_wall": return "Your clan's works: one fell" if e.get("down") == true else "Your clan's works were hit, %d left" % int(e.health) if e.has("health") else "Your clan's works were hit"
		"o_fallen": return "Your clan's banner fell"
		"o_seized": return "A square of your clan's land was taken"
		"o_raid": return "A raid ended%s" % (", lost: " + goods if goods != "" else ", nothing lost")
	return String(e.event).trim_prefix("o_").capitalize()


static func ago(secs: int) -> String:
	secs = maxi(secs, 0)
	return "now" if secs < 60 else "%d min" % (secs / 60) if secs < 3600 else "%d h" % (secs / 3600) if secs < 86400 else "%d d" % (secs / 86400)

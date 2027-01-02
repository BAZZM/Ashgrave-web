extends RefCounted

## Private orders on the sealed realm's clan scroll. Keep the chosen ID even
## when somebody leaves. Never infer the other party from a changing index.
const STEPS := [1, 10, 100, 1000]
var _who := ""
var _give := ""
var _want := ""
var _n := 1
var _to := 1
var _step := 0
var _buttons := {}
var _shown := {}
var _review := {}
var _goods: Array


func _init(s: RefCounted) -> void:
	_goods = Content.dict("crafting", "materials").keys()
	_goods.erase("garlic")
	var held := _held(s)
	if not held.is_empty():
		_give = held.front()
	_want = _goods[1] if _give == _goods[0] else _goods[0]
	var peers := _peers(s)
	if not peers.is_empty():
		_who = peers.front()


func _held(s: RefCounted) -> Array:
	var bag: Dictionary = s.view.get("bag", {})
	return _goods.filter(func(id: String) -> bool: return int(bag.get(id, 0)) > 0)


## Include absent correspondents so a maker can still withdraw an offer.
func _peers(s: RefCounted) -> Array:
	var ids := []
	for offer: Dictionary in s.view.get("offers", []):
		ids.append(offer.who if offer.maker == s._me else offer.maker)
	for peer: Dictionary in s.view.get("traders", []):
		if peer.id not in ids:
			ids.append(peer.id)
	return ids


func _name(s: RefCounted) -> String:
	for peer: Dictionary in s.view.get("traders", []):
		if peer.id == _who:
			return peer.name if peer.name != "" else "Unnamed Heir"
	return ""


func _offer(s: RefCounted) -> Dictionary:
	for offer: Dictionary in s.view.get("offers", []):
		if offer.maker == _who or offer.who == _who:
			return offer
	return {}


func _waiting(s: RefCounted) -> bool:
	return s.orders.wait.values().any(func(entry: Dictionary) -> bool: return String(entry.c.do).ends_with("_exchange"))


func _blocked(s: RefCounted, offer: Dictionary) -> String:
	if _waiting(s):
		return "Waiting for the host's receipt."
	if not offer.is_empty() and offer.maker == s._me:
		return ""
	if _who == "":
		return "Choose a trader." if not _peers(s).is_empty() else "No other traders online."
	if _name(s) == "":
		return "Trader offline. Choose another trader."
	var bag: Dictionary = s.view.get("bag", {})
	if not offer.is_empty():
		return "" if int(bag.get(offer.key, 0)) >= offer.to else "You have too little to accept."
	for other: Dictionary in s.view.get("offers", []):
		if other.maker == s._me:
			return "Settle your open offer first."
	if _give == "" or bag.get(_give, 0) < _n:
		return "Gather goods or change what you give."
	return ""


func spots(page: RefCounted) -> Array:
	var out := [page._quit().get_center()]
	for r: Rect2 in _buttons.values():
		out.append(r.get_center())
	return out


func _button(page: RefCounted, id: String, x: int, y: int, w: int, label: String, hot := false) -> void:
	var rect := Rect2(page._scroll().position + Vector2(x, y), Vector2(w, 42))
	# The broad brush on a full button crosses itself below 70 px.
	# A small ink stamp keeps the +/- and paging marks clear.
	if w < 80:
		var at := rect.get_center()
		var shade: Color = page.RUST if id.ends_with("+") else page.INK
		page.h.draw_circle(at, 19.0, shade)
		page.h.draw_arc(at, 16, 0.0, TAU, 24, Color(page.PAPER, 0.5), 1.0)
		page._ink(label, at + Vector2(0, 7), 22, page.PAPER)
	else:
		page._button(rect, label, hot, 16)
	_buttons[id] = rect


func draw(page: RefCounted, s: RefCounted) -> void:
	_buttons.clear()
	var p: Rect2 = page._scroll()
	var o := p.position
	var peers := _peers(s)
	var trader := _name(s)
	var offers: Array = s.view.get("offers", [])
	_shown = _offer(s).duplicate()
	if _review != _shown:
		_review = {}
	var draft := _shown.is_empty()
	var sent: bool = not draft and _shown.maker == s._me
	page._title("Private exchange", o + Vector2(34, 68), 36, p.size.x - 110, page.INK, false)
	page._head("TRADERS    %d ONLINE    /    %d OPEN OFFER%s" % [s.view.get("traders", []).size(), offers.size(), "" if offers.size() == 1 else "S"], p, 100)
	if peers.size() > 1 or not peers.is_empty() and _who not in peers:
		_button(page, "prev", 34, 120, 62, "<")
		_button(page, "next", 354, 120, 62, ">")
	page._ink(trader if trader != "" else "Choose trader" if _who == "" else "Offline", o + Vector2(225, 138), 21, page.INK, true, 245)
	page._ink(_who, o + Vector2(225, 159), 15, page.DIM)
	page._head("NEW OFFER" if draft else ("SENT" if sent else "RECEIVED") + "    /    #%d" % _shown.seq, p, 193)
	_row(page, s, true, 222, _give if draft else _shown.id if sent else _shown.key, _n if draft else _shown.n if sent else _shown.to)
	_row(page, s, false, 309, _want if draft else _shown.key if sent else _shown.id, _to if draft else _shown.to if sent else _shown.n)
	var reason := _blocked(s, _shown)
	if draft:
		_button(page, "step", 34, 406, 146, "STEP   %d" % STEPS[_step])
	# Keep SEND, REVIEW and ACCEPT at distinct places even if a live offer
	# vanishes just before a tap.
	if reason == "":
		if draft:
			_button(page, "send", 276, 406, 140, "SEND OFFER", true)
		elif sent:
			_button(page, "cancel", 34, 406, 210, "CANCEL OFFER")
		elif _review.is_empty():
			_button(page, "review", 154, 406, 116, "REVIEW")
		else:
			_button(page, "accept", 34, 406, 114, "ACCEPT", true)
	# An offer that cannot be met can still be declined. Once the terms are up for review its place is ACCEPT's.
	if not draft and not sent and _review.is_empty() and not _waiting(s):
		_button(page, "decline", 34, 406, 114, "DECLINE")
	var hint := "Goods stay in both bags until acceptance."
	if not draft and not sent:
		hint = "Review this offer before accepting." if _review.is_empty() else "Accept to swap these goods immediately."
	page._ink(reason if reason != "" else hint, o + Vector2(225, 478), 16, page.RUST if reason != "" else page.DIM, true, 382)
	page._ink(page._note(), o + Vector2(225, 503), 15, page.RUST, true, 382)
	page._button(page._quit(), "BACK", false, 16)


func _row(page: RefCounted, s: RefCounted, give: bool, y: int, id: String, amount: int) -> void:
	var o: Vector2 = page._scroll().position + Vector2(0, y)
	page._ink("YOU GIVE" if give else "YOU GET", o + Vector2(34, 4), 15, page.RUST if give else page.INK, false)
	page._ink("In bag    %d" % int(s.view.get("bag", {}).get(id, 0)), o + Vector2(320, 4), 15, page.DIM, true, 180)
	if id != "":
		page._picture(id, o + Vector2(161, -1), 30.0)
	var label: String = page._label(id) if id != "" else "No goods"
	if _shown.is_empty():
		var side := "give" if give else "want"
		_button(page, side + "_prev", 34, y + 13, 56, "<")
		_button(page, side, 92, y + 13, 138, label + "  >")
		_button(page, side + "-", 232, y + 13, 58, "-")
		_button(page, side + "+", 358, y + 13, 58, "+")
	else:
		page._ink(label, o + Vector2(34, 41), 22, page.INK, false, 208)
	page._ink(str(amount), o + Vector2(324, 41), 22, page.INK, true, 60)


func _cycle(ids: Array, current: String, by := 1) -> String:
	if ids.is_empty():
		return ""
	if current not in ids:
		return ids.front() if by > 0 else ids.back()
	return ids[posmod(ids.find(current) + by, ids.size())]


func press(page: RefCounted, s: RefCounted, pos: Vector2) -> bool:
	if page._quit().has_point(pos):
		return true
	for id: String in _buttons:
		if not _buttons[id].has_point(pos):
			continue
		match id:
			"prev", "next":
				_who = _cycle(_peers(s), _who, 1 if id == "next" else -1)
				_review = {}
			"give", "give_prev":
				_give = _cycle(_held(s), _give, -1 if id == "give_prev" else 1)
				if _give == _want:
					_want = _cycle(_goods, _want)
				_n = 1
			"want", "want_prev":
				var by := -1 if id == "want_prev" else 1
				_want = _cycle(_goods, _want, by)
				if _give == _want:
					_want = _cycle(_goods, _want, by)
				_to = 1
			"step": _step = (_step + 1) % STEPS.size()
			"give-", "give+": _n = clampi(_n + (-1 if id == "give-" else 1) * STEPS[_step], 1, 5000)
			"want-", "want+": _to = clampi(_to + (-1 if id == "want-" else 1) * STEPS[_step], 1, 5000)
			"review": _review = _shown
			_:
				var no := _submit(id, s)
				page.h._say(no)
				Sfx.ui("ui_close" if no != "" else "coin")
				_review = {}
		break
	# A second tap must wait for the new selection to be drawn.
	_buttons.clear()
	return false


func _submit(action: String, s: RefCounted) -> String:
	if _shown != _offer(s):
		return "The offer changed. Check the terms again."
	if action == "decline":
		return s.order({"do": "decline_exchange", "who": _shown.maker, "i": _shown.seq})
	var no := _blocked(s, _shown)
	if no != "":
		return no
	if action == "send":
		return s.order({"do": "offer_exchange", "who": _who, "id": _give, "n": _n, "key": _want, "to": _to})
	if action == "cancel":
		return s.order({"do": "cancel_exchange", "i": _shown.seq})
	if action == "accept" and not _review.is_empty() and _shown == _review:
		return s.order({"do": "accept_exchange", "who": _shown.maker, "i": _shown.seq,
			"id": _shown.id, "n": _shown.n, "key": _shown.key, "to": _shown.to})
	return "Check the terms again."

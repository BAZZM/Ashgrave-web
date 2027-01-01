extends RefCounted

## What everybody in a sealed realm owns, and what became of each thing they asked for: the rules alone (docs/p09/clans.md).
## In an open realm (the older shared test) a player's bag is in their own game, and the server takes its word for it. In a sealed
## one there is one bag, here: the server issues what is in it, a clan's vault is filled from it and robbed goods come home to it.
## Nothing a game says it owns is ever put in. war_realm.gd holds this and asks it before and after an order; it never names the realm.
##
## Every order has a number of its own, counted for each player from 1 for as long as the realm stands (not for one run of
## their game), and leaves a receipt under that number. Asked again, on another line or after the server was started again, the
## same number brings the same receipt and does nothing else. Whoever runs the realm says nothing of a receipt until it is on
## disk (war_host.gd): `dirty` is raised while it is not.
##
## book: player id -> {"seq": the last number done, "bag": {id: n}, "issued": bool, "got": {number: receipt}, "impacts": Array}.
## A receipt: {"seq", "h" (a hash of what was asked), "ok", "why", "bag": {id: n that came in or, less than 0, went out}}.

## What a new person is issued, once in their life in this realm. Bound to them until it is in a vault.
const SUPPLIES := {"oak_log": 60, "copper_ore": 12, "iron_ore": 6, "marigold": 4}
## Gathering: how near a spot the realm must know its asker to stand, in centimetres, and the seconds between two of one person's.
const GATHER := {"reach": 300, "every": 2}
## Receipts kept for each. An older number is never done again either: its asker is told that its receipt is gone.
const KEPT := 64
const MOST := 1 << 30

var book := {}
var dirty := false
## The land's gather spots, by id: {x, z, mat, kind, label, holds, back}. What one gives and how often is the realm's own word, from
## the land it was made with (war_realm.gd `seal_off`). `holds` pieces, one an order, and then nothing for `back` seconds.
var spots := {}
var worn := {}  # spot id -> [pieces taken, when it is whole again (the realm's clock) or 0]
var hands := {}  # player id -> when they last gathered
var _offers := {}  # maker -> one live offer. Nothing reserved, nothing carried across a disconnect.


func row(id: String) -> Dictionary:
	if not book.has(id):
		book[id] = {"seq": 0, "bag": {}, "issued": false, "got": {}, "impacts": []}
		dirty = true
	return book[id]


## The starting supplies, once. True when they were given now.
func issue(id: String) -> bool:
	var b := row(id)
	if b.issued:
		return false
	b.issued = true
	give(id, SUPPLIES)
	return true


## Goods the realm itself says are this player's: robbed and brought to town, or a price collected.
func give(id: String, goods: Dictionary, sign := 1) -> void:
	var bag: Dictionary = row(id).bag
	for m: String in goods:
		var n := clampi(int(bag.get(m, 0)) + int(goods[m]) * sign, 0, MOST)
		if n > 0:
			bag[m] = n
		else:
			bag.erase(m)
	dirty = true


func holds(id: String, goods: Dictionary) -> bool:
	return goods.keys().all(func(m: String) -> bool: return int(row(id).bag.get(m, 0)) >= int(goods[m]))


## One thing whatever order its keys came in.
static func mark(order: Dictionary) -> String:
	return JSON.stringify(order, "", true).sha256_text().left(16)


## Do order number seq, unless it was done. `run` does it: func(order) -> [why, goods] with "" for done and what the bag gained
## (or lost, below 0). Returns the receipt. A number that is neither the next nor an old one is not done and leaves no receipt.
func ask(id: String, seq: int, order: Dictionary, run: Callable) -> Dictionary:
	var b := row(id)
	var h := mark(order)
	if seq <= int(b.seq):
		return recall(id, seq, h)
	if seq != int(b.seq) + 1:
		return {"seq": seq, "h": h, "ok": false, "why": "The next number is %d" % (int(b.seq) + 1), "bag": {}, "next": int(b.seq) + 1}
	var out: Array = run.call(order)
	var r := {"seq": seq, "h": h, "ok": out[0] == "", "why": out[0], "bag": out[1] if out[0] == "" else {}}
	give(id, r.bag)
	b.seq = seq
	# A reply is the caller's copy. Packaging it for a connection must not change the saved receipt.
	b.got[seq] = r.duplicate(true)
	for old: int in b.got.keys():
		if old <= seq - KEPT:
			b.got.erase(old)
	dirty = true
	return r


## The receipt of a number done before. h: what the asker says it was for ("" to ask only what became of it).
func recall(id: String, seq: int, h := "") -> Dictionary:
	var b := row(id)
	if seq < 1 or seq > int(b.seq):
		return {"seq": seq, "h": h, "ok": false, "why": "Nothing was done under that number", "bag": {}, "next": int(b.seq) + 1}
	if not b.got.has(seq):
		return {"seq": seq, "h": h, "ok": false, "why": "That was settled long ago: its receipt is gone", "bag": {}, "next": int(b.seq) + 1}
	var r: Dictionary = b.got[seq]
	if h != "" and h != r.h:
		return {"seq": seq, "h": h, "ok": false, "why": "That number was used for something else", "bag": {}, "next": int(b.seq) + 1}
	return r.duplicate(true)


## Consequences witnessed by the realm, never commands. The sequence is per person, separate from orders.
## A receipt describes what happened, not a second claim on goods. Never copy positions or actor IDs.
func record(owners: Array, kind: String, clock: int, details := {}) -> void:
	for id in owners:
		if not book.has(id):
			continue
		var history: Array = book[id].impacts
		var n := 1 if history.is_empty() else int(history.back().n) + 1
		history.append({"n": n, "at": clock, "event": kind}.merged(details.duplicate(true)))
		if history.size() > KEPT:
			history.pop_front()
		dirty = true


func impacts(id: String, after := 0) -> Array:
	var history: Array = book.get(id, {}).get("impacts", [])
	return history.filter(func(e): return int(e.n) > after).duplicate(true)


## Only the two participants see the terms. Copies must not alias a live order.
func offers_for(id: String) -> Array:
	var out := []
	for maker: String in _offers:
		var deal: Dictionary = _offers[maker]
		if maker == id or deal.who == id:
			out.append({"maker": maker, "who": deal.who, "seq": deal.seq}.merged(deal.terms))
	return out


func disconnect_offers(id: String) -> void:
	for maker in _offers.keys():
		if maker == id or _offers[maker].who == id:
			_offers.erase(maker)


## Called only inside ask. The host already admits who, id, n, key, to and i. Both parties quote the same
## terms: maker gives n of id for to of key. The taker names the maker and quotes the maker's order as i.
## The initial receipt records the offer only. Settlement leaves two linked, signed impact receipts.
func exchange(id: String, seq: int, c: Dictionary, clock: int) -> Array:
	if c.do == "cancel_exchange":
		if not _offers.has(id) or _offers[id].seq != c.get("i", 0):
			return ["No such offer", {}]
		_offers.erase(id)
		return ["", {}]
	var other := String(c.get("who", ""))
	if c.do == "decline_exchange":
		# Whoever it was made to says no: it is gone for both, and nothing moves.
		if _offers.get(other, {}).get("who") != id or _offers[other].seq != c.get("i", 0):
			return ["No such offer", {}]
		_offers.erase(other)
		return ["", {}]
	if other == id or not book.has(other) or not book[other].issued or not book[id].issued:
		return ["Choose another trader", {}]
	if c.id == c.key or not c.get("n") is int or not c.get("to") is int or c.n < 1 or c.n > 5000 or c.to < 1 or c.to > 5000:
		return ["Choose two goods and their amounts", {}]
	var terms := {"id": c.id, "n": c.n, "key": c.key, "to": c.to}
	if c.do == "offer_exchange":
		if _offers.has(id) or _offers.get(other, {}).get("who") == id:
			return ["Settle the earlier offer first", {}]
		if not holds(id, {c.id: c.n}):
			return ["You do not carry that much", {}]
		_offers[id] = {"seq": seq, "who": other, "terms": terms}
		return ["", {}]
	var offer: Dictionary = _offers.get(other, {})
	if c.do != "accept_exchange" or offer.is_empty() or offer.who != id or offer.seq != c.get("i", 0) or offer.terms != terms:
		return ["No matching offer", {}]
	if not holds(other, {c.id: c.n}) or not holds(id, {c.key: c.to}):
		return ["Not enough goods to settle", {}]
	if int(book[other].bag.get(c.key, 0)) > MOST - c.to or int(book[id].bag.get(c.id, 0)) > MOST - c.n:
		return ["No room for the goods", {}]
	# All checks precede either transfer. ask applies the taker's delta and saves the numbered receipt
	# in this same synchronous call. The host saves the entire ledger before acknowledging it.
	_offers.erase(other)
	var maker := {c.id: -c.n, c.key: c.to}
	var taker := {c.id: c.n, c.key: -c.to}
	var pair := mark({"maker": other, "seq": offer.seq})
	give(other, maker)
	record([other], "exchange", clock, {"pair": pair, "order": offer.seq, "goods": maker})
	record([id], "exchange", clock, {"pair": pair, "order": seq, "goods": taker})
	return ["", taker]


## {"do": "gather", "id": a spot}, and not a word more, from somebody the realm knows to stand at `at`. Called only inside ask, so
## the same number never gathers twice. Returns [why, goods] as ask wants it.
func gather(id: String, c: Dictionary, at: Vector2i, clock: int) -> Array:
	if c.size() != 2:
		return ["What a spot gives is the realm's to say", {}]
	if not spots.has(c.get("id")):
		return ["There is no such spot here", {}]
	var s: Dictionary = spots[c.id]
	if Vector2(int(s.x) - at.x, int(s.z) - at.y).length() > float(GATHER.reach):
		return ["Too far from the %s" % String(s.label).to_lower(), {}]
	# (A clock that was put back makes nobody wait longer than the rule says.)
	if absi(clock - int(hands.get(id, -int(GATHER.every)))) < int(GATHER.every):
		return ["Your hands are still full: a moment", {}]
	var w: Array = worn.get(c.id, [0, 0])
	if int(w[1]) > 0:
		if int(w[1]) > clock and int(w[1]) - clock <= int(s.back):
			return ["Nothing is left there: back in %d seconds" % (int(w[1]) - clock), {}]
		w = [0, 0]
	w = [int(w[0]) + 1, 0]
	if int(w[0]) >= int(s.holds):
		w[1] = clock + int(s.back)
	worn[c.id] = w
	hands[id] = clock
	dirty = true
	return ["", {s.mat: 1}]


## The spots with nothing left, and when each is back by the realm's clock.
func bare(clock: int) -> Dictionary:
	var out := {}
	for k: String in worn:
		if int(worn[k][1]) > clock and int(worn[k][1]) - clock <= int(spots[k].back):
			out[k] = int(worn[k][1])
	return out


## Kept beside the book, in the same save: a spot and the order that emptied it are on disk together or not at all.
func kept_spots() -> Dictionary:
	return {"worn": worn, "hands": hands}


func take_spots(d: Dictionary) -> void:
	worn = {}
	hands = {}
	for k: String in d.get("worn", {}):
		if spots.has(k):
			worn[k] = [int(d.worn[k][0]), int(d.worn[k][1])]
	for id: String in d.get("hands", {}):
		hands[id] = int(d.hands[id])


func to_dict() -> Dictionary:
	return book


func from_dict(d: Dictionary) -> void:
	book = {}
	_offers.clear()
	for id: String in d:
		var o: Dictionary = d[id]
		var b := {"seq": int(o.seq), "bag": _whole(o.bag), "issued": bool(o.issued), "got": {}, "impacts": []}
		for impact in o.get("impacts", []).slice(-KEPT):
			var e: Dictionary = impact.duplicate(true)
			for field in ["n", "at", "health", "downed", "order"]:
				if e.has(field):
					e[field] = int(e[field])
			if e.has("goods"):
				e.goods = _whole(e.goods)
			b.impacts.append(e)
		for k in o.got:
			var r: Dictionary = o.got[k]
			b.got[int(k)] = {"seq": int(r.seq), "h": String(r.h), "ok": bool(r.ok), "why": String(r.why), "bag": _whole(r.bag)}
		book[id] = b
	dirty = false


static func _whole(goods: Dictionary) -> Dictionary:
	var out := {}
	for m: String in goods:
		out[m] = int(goods[m])
	return out

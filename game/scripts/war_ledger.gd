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
## book: player id -> {"seq": the last number done, "bag": {id: n}, "issued": bool, "got": {number: receipt}}.
## A receipt: {"seq", "h" (a hash of what was asked), "ok", "why", "bag": {id: n that came in or, less than 0, went out}}.

## What a new person is issued, once in their life in this realm. Bound to them until it is in a vault.
const SUPPLIES := {"oak_log": 60, "copper_ore": 12, "iron_ore": 6, "marigold": 4}
## Receipts kept for each. An older number is never done again either: its asker is told that its receipt is gone.
const KEPT := 64
const MOST := 1 << 30

var book := {}
var dirty := false


func row(id: String) -> Dictionary:
	if not book.has(id):
		book[id] = {"seq": 0, "bag": {}, "issued": false, "got": {}}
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
	b.got[seq] = r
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
	return r


func to_dict() -> Dictionary:
	return book


func from_dict(d: Dictionary) -> void:
	book = {}
	for id: String in d:
		var o: Dictionary = d[id]
		var b := {"seq": int(o.seq), "bag": _whole(o.bag), "issued": bool(o.issued), "got": {}}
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

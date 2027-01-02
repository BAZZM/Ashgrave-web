extends RefCounted

## The orders one player has given in one sealed realm, until each has its receipt: the rules alone, with no line, no file and no
## clock (docs/p11/realm.md). The realm's own half is war_ledger.gd. realm_session.gd holds this, keeps it on disk and has the line.
##
## An order gets its number here and is written down before it is first said. One is on its way at a time. After a line was lost, or the
## game was started again, whatever has no receipt is asked about first ("q") and only said ("t") when the realm answers that
## nothing was done under its number. So an order is done once however often the line or either program fails.
##
## An answer that holds "next" is not a receipt: nothing was done under that number for us. A receipt holds "h", a mark of what was
## asked, and one with another mark than ours is somebody else's (the same key in another copy of the game).

## What an order may say, each of its kind, as war_host.gd `_clean` reads it. Anything else is refused here: no goods, prices, gear or
## wealth are ever claimed to a realm, and it would not read them.
const WORDS := ["do", "id", "who", "key", "name", "mask", "cord", "code"]
const NUMBERS := ["n", "to", "gate", "look", "i"]
## Receipts kept to show.
const SHOWN := 12
const SENSELESS := "That makes no sense"

var wait := {}  # number -> {"c": the order, "h": its mark}
var got: Array = []  # the last receipts: {"n", "c", "ok", "why", "bag"}
var last := 0  # the last number this realm has settled for us

var _at := 0  # the number on its way, or 0
var _asks := false  # it was asked about, not said
var _doubt := {}  # numbers that may have been said on an earlier line


## An order as the realm reads it, or {} when it says anything it may not.
static func clean_house(c: Dictionary) -> Dictionary:
	var first: bool = c.get("do") == "open_house"
	if not c.get("key") is String:
		return {}
	var allowed := ["do","key","keys","bets"] if first else ["do","key","id","i","to","bets"]
	for k in c:
		if k not in allowed:
			return {}
	var out := {"do":c.do,"key":c.key}
	if first:
		if c.key not in ["poker","roulette"] or not c.get("keys") is Array or c.keys.size() not in [1,2,3]:
			return {}
		for peer in c.keys:
			if not peer is String or peer.is_empty() or peer.length()>60:
				return {}
		out["keys"] = c.keys.duplicate()
	else:
		if not c.get("id") is String or c.id.length()>60 or not _whole(c.get("i")) or c.i<1:
			return {}
		if c.key not in ["fold","check","call","raise","allin","ready","cancel"]:
			return {}
		if c.has("to"):
			if c.key!="raise" or not _whole(c.to) or c.to<1 or c.to>20:
				return {}
			out["to"] = int(c.to)
		out["id"] = c.id
		out["i"] = int(c.i)
	if c.has("bets"):
		if c.key not in ["roulette","ready"] or not c.bets is Array or c.bets.size()>64:
			return {}
		out["bets"] = []
		for bet in c.bets:
			if not bet is Dictionary or bet.size()!=2 or not _whole(bet.get("index")) or not _whole(bet.get("amount")):
				return {}
			if bet.index<0 or bet.index>255 or bet.amount<=0 or bet.amount>1000:
				return {}
			out.bets.append({"index":int(bet.index),"amount":int(bet.amount)})
	return out


static func clean(c: Dictionary) -> Dictionary:
	if c.get("do") in ["open_house","house"]:
		return clean_house(c)
	var out := {}
	for k: Variant in c:
		var v: Variant = c[k]
		if k in WORDS:
			if not v is String or v.length() > 60:
				return {}
		elif k in NUMBERS:
			if not _whole(v):
				return {}
			v = int(v)
		elif k == "on":
			if not v is bool:
				return {}
		elif k == "keys":
			if not v is Array or v.size() > 40 or v.any(func(x: Variant) -> bool: return not x is String):
				return {}
		elif k in ["square", "vault_at"]:
			if not v is Array or v.size() != 2 or not v.all(_whole):
				return {}
			v = v.map(func(x: Variant) -> int: return int(x))
		elif k == "p":
			v = _piece(v)
			if v.is_empty():
				return {}
		elif k == "pieces":
			if not v is Array or v.size() > 100:
				return {}
			v = v.map(_piece)
			if v.has([]):
				return {}
			if c.get("do") == "drop":
				continue  # the realm knows what is going up
		else:
			return {}
		out[k] = v
	# A private offer quotes just the two goods and quantities. Acceptance must
	# also quote its number. Its maker withdraws it by number alone; whoever it was made to declines it by maker and number.
	match out.get("do"):
		"cancel_exchange":
			if out.size() != 2 or out.get("i", 0) <= 0:
				return {}
		"decline_exchange":
			if out.size() != 3 or out.get("i", 0) <= 0 or String(out.get("who", "")).strip_edges() == "":
				return {}
		"offer_exchange", "accept_exchange":
			var accept: bool = out.do == "accept_exchange"
			if out.size() != (7 if accept else 6) or accept and out.get("i", 0) <= 0:
				return {}
			if String(out.get("who", "")).strip_edges() == "" or out.get("id") == out.get("key"):
				return {}
			var materials := Content.dict("crafting", "materials")
			for id: Variant in [out.get("id"), out.get("key")]:
				if id == "garlic" or not materials.has(id):
					return {}
			for n: int in [out.get("n", 0), out.get("to", 0)]:
				if n < 1 or n > 5000:
					return {}
	return out if out.get("do", "") != "" else {}


static func _whole(v: Variant) -> bool:
	return v is int or v is float and is_finite(v) and v == floorf(v) and absf(v) < 1e9


static func _piece(v: Variant) -> Array:
	if not v is Array or v.size() != 4 or not v[0] is String or v[0].length() > 12 or not v.slice(1).all(func(x: Variant) -> bool: return _whole(x) and absf(x) < 10000.0):
		return []
	return [v[0], int(v[1]), int(v[2]), posmod(int(v[3]), 4)]


## war_ledger.gd `mark`: what its receipt calls this order.
static func mark(c: Dictionary) -> String:
	return JSON.stringify(c, "", true).sha256_text().left(16)


## Number an order. Returns the number, or 0 when it says something it may not. Not to be said before it is on disk.
func add(c: Dictionary) -> int:
	c = clean(c)
	if c.is_empty():
		return 0
	var n: int = maxi(last, wait.keys().max() if not wait.is_empty() else 0) + 1
	wait[n] = {"c": c, "h": mark(c)}
	return n


## It could not be written down, so it was never given.
func forget(n: int) -> void:
	wait.erase(n)


## A line is up, and the realm's last number for us is `done`.
func line_up(done: int) -> void:
	line_down()
	if wait.is_empty():
		last = done


## Whatever was on its way may have been done.
func line_down() -> void:
	_at = 0
	for n: int in wait:
		_doubt[n] = true


## What to say now: {"k", "seq"[, "c"]}, or {} while an answer is awaited or nothing waits.
func next() -> Dictionary:
	if _at != 0 or wait.is_empty():
		return {}
	_at = wait.keys().min()
	_asks = _doubt.has(_at)
	return {"k": "q", "seq": _at} if _asks else {"k": "t", "seq": _at, "c": wait[_at].c}


func on_its_way() -> int:
	return _at


## The realm's answer. Returns what became of an order, {"n", "c", "ok", "why", "bag"}, or {} when that is not known yet.
func hear(r: Dictionary) -> Dictionary:
	if _at == 0 or not _whole(r.get("seq")) or int(r.seq) != _at:
		return {}  # a second answer to what is settled
	var n := _at
	_at = 0
	if not r.has("next"):
		last = n
		if r.get("h") != wait[n].h:
			return _end(n, false, "Not done: that number was used by another copy of your game", {})
		return _end(n, r.get("ok") == true, str(r.get("why", "")), _goods(r.get("bag")))
	var due := int(r.next) if _whole(r.next) else 0
	if due > n:
		last = due - 1
		if _asks:
			return _end(n, false, "Settled long ago: the realm no longer has its receipt", {})
		return _end(n, false, "Not done: that number was used by another copy of your game", {})
	# Nothing was done under this number.
	if not _asks and due == n:
		var out := _end(n, false, str(r.get("why", SENSELESS)), {})  # it was not even taken: the number is free
		_shift(n)
		return out
	_doubt.erase(n)
	if due < n and due > 0:
		_shift(due)  # a host that came back from an older save counts from there
	return {}


## Everything waiting, in its order, numbered from `from` on. Only for orders that were not done.
func _shift(from: int) -> void:
	var old := wait
	var said := _doubt
	var ns := old.keys()
	ns.sort()
	wait = {}
	_doubt = {}
	last = from - 1
	for i in ns.size():
		wait[from + i] = old[ns[i]]
		if said.has(ns[i]):
			_doubt[from + i] = true


func _end(n: int, ok: bool, why: String, bag: Dictionary) -> Dictionary:
	var out := {"n": n, "c": wait[n].c, "ok": ok, "why": why, "bag": bag}
	wait.erase(n)
	_doubt.erase(n)
	got.append(out)
	# Hammering is many small orders: of those the last is enough.
	for i in range(got.size() - 2, -1, -1):
		if got[i].c.do == "work":
			got.remove_at(i)
	got = got.slice(-SHOWN)
	return out


static func _goods(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for m: Variant in v:
			if _whole(v[m]):
				out[str(m)] = int(v[m])
	return out


func to_dict() -> Dictionary:
	var ns := wait.keys()
	ns.sort()
	return {"last": last, "wait": ns.map(func(n: int) -> Array: return [n, wait[n].c]), "got": got}


## As it was kept. Everything that waits may have been said before.
func from_dict(d: Dictionary) -> void:
	last = int(d.get("last", 0))
	wait = {}
	_doubt = {}
	_at = 0
	for w: Variant in d.get("wait", []):
		var c := clean(w[1]) if w is Array and w.size() == 2 and w[1] is Dictionary else {}
		if not c.is_empty():
			wait[int(w[0])] = {"c": c, "h": mark(c)}
			_doubt[int(w[0])] = true
	got = []
	for g: Variant in d.get("got", []):
		if g is Dictionary and g.get("c") is Dictionary and not clean(g.c).is_empty():
			got.append({"n": int(g.get("n", 0)), "c": clean(g.c), "ok": g.get("ok") == true, "why": str(g.get("why", "")), "bag": _goods(g.get("bag"))})

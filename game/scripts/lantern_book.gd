extends RefCounted
## The Lantern House's ledger: what is staked, on which round, and how each round was closed. docs/p09/lantern.md says why it is so.
##
## A file of its own beside the save (localStorage "<save key>_book", user://save_book.json), read afresh and written whole
## at every step, never kept in memory: two open copies of the game work on the same one. It holds one running figure,
## `total`: all the garlic the tables ever moved, in and out. The save holds the `total` its own purse has already heard of
## (Run.data.lantern.sum). sync() moves the purse by the difference. So
##   - a stake leaves the purse and a payment enters it exactly once, whatever step the game was closed at;
##   - a copy of the game that was open all along, or an old save put back, comes with its old `sum` and is set right.
##
## A round's row: {id, kind "P"|"R", mode "solo"|"host"|"guest", state, stake, in, back, pay, how, sid, seen, t, ...}
##   offered  the host has made an invitation's promise; nothing staked yet
##   open     the stake is out of the purse. `sid` is the copy of the game that plays it, `seen` its last sign of life
##   waiting  a guest's hand whose host went quiet: what was not yet bet is `back` in the purse, `in` waits for the host's account
##   closed   paid `pay`; never paid again
## This script is core and must stay so: the save cannot be read right without it. What plays a cut-off hand to its end (holdem.gd,
## lantern_fair.gd) is in the Lantern House's own pack, fetched at the door. Until that is here such a hand stays `open`: its stake
## left the purse when it was dealt, so nothing can be spent twice; only what comes back waits. lantern_gate.gd fetches the pack for it.
## total == base + the sum over rows of (back + pay - stake). audit() checks it.

const GRACE := 8000  # ms without a sign of life after which a row belongs to nobody
const KEEP := 12  # closed rows kept to look at
const LONG := 604800000  # 7 days: how long a waiting guest's bet and a host's account are kept
const BLIND := 1
static var sid := ""
static var skew := 0  # tests move the clock with it
static var away := false  # tests: as if the house's pack were not here
static var _mem := ""  # the book itself where nothing may be, or can be, written
static var _only_mem := false


static func _now() -> int:
	return Run.now() + skew


static func _me() -> String:
	if sid == "":
		sid = Crypto.new().generate_random_bytes(6).hex_encode()
		if sid == "":  # a build without the crypto module
			sid = "%08x%08x" % [randi(), Time.get_ticks_usec()]
	return sid


static func _where() -> String:
	return Run._key() + "_book" if OS.has_feature("web") else Run._path("user://save_book.json")


static func _text() -> String:
	if Run.no_save or _only_mem:
		return _mem
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % _where(), true))
	return FileAccess.get_file_as_string(_where()) if FileAccess.file_exists(_where()) else ""


## Writes `text` if the book still says `was`. "ok", "busy" (another copy wrote in between) or "no" (nothing can be kept here).
static func _put(was: String, text: String) -> String:
	if Run.no_save or _only_mem:
		_mem = text
		return "ok"
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("(function(k,a,b){try{if((localStorage.getItem(k)||'')!==a)return 'busy';localStorage.setItem(k,b);return 'ok'}catch(e){return 'no'}})('%s',%s,%s)"
			% [_where(), JSON.stringify(was), JSON.stringify(text)], true))
	if _text() != was:
		return "busy"
	var tmp := _where() + "." + _me()
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "no"
	var ok := f.store_string(text)
	f.close()
	return "ok" if ok and DirAccess.rename_absolute(tmp, _where()) == OK else "no"


static func _parse(text: String) -> Dictionary:
	if text == "":
		return {}
	var j := JSON.new()
	if j.parse(text) != OK or not j.data is Dictionary or not j.data.get("rows") is Array or not j.data.get("book") is String:
		return {}
	return Run.whole(j.data)


static func read() -> Dictionary:
	return _parse(_text())


## One step of the book: `change` is given it as it stands now and returns whether to write what it made of it.
static func _step(change: Callable) -> bool:
	for go in 6:
		var was := _text()
		var d := _parse(was)
		if d.is_empty() or not change.call(d):
			return false
		_prune(d)
		d.rev = int(d.get("rev", 0)) + 1
		match _put(was, JSON.stringify(d)):
			"ok": return true
			"no": return false
	return false


static func _find(d: Dictionary, id: String) -> Dictionary:
	for r in d.rows:
		if r.id == id:
			return r
	return {}


static func _net(r: Dictionary) -> int:
	return int(r.back) + int(r.pay) - int(r.stake)


static func _prune(d: Dictionary) -> void:
	var closed := 0
	for i in range(d.rows.size() - 1, -1, -1):
		var r: Dictionary = d.rows[i]
		if r.state != "closed":
			continue
		if r.mode == "host" and r.get("owed", false) and _now() - int(r.t) < LONG:
			continue  # the guest has not had this account yet
		closed += 1
		r.erase("secret")
		r.erase("moves")
		if closed > KEEP:
			d.base += _net(r)
			d.rows.remove_at(i)


static func audit(d := read()) -> bool:
	var sum := int(d.get("base", 0))
	for r in d.get("rows", []):
		sum += _net(r)
	return d.is_empty() or sum == int(d.total)


# ---- the purse

## Once as the save is loaded and at every visit: this save and the book know each other, rounds nobody plays any more are
## closed, and the purse has heard of everything. Returns what the player should be told, or "".
static func opened() -> String:
	var mark: Variant = Run.data.get("lantern")
	var d := read()
	if not (mark is Dictionary and mark.get("b") is String and (mark.get("sum") is int or mark.get("sum") is float)):
		# A new hero, or a save last written by a build without the ledger: an older hero's book is not theirs.
		if not d.is_empty() or _text() != "":
			_put(_text(), "")
		Run.data["lantern"] = {"b": "", "sum": 0, "held": 0}
		return ""
	if d.is_empty() and mark.b == "":
		return ""  # never sat down yet
	if d.is_empty() or (mark.b != "" and d.book != mark.b):
		# The save came without its book (copied to another machine). What it says was staked goes back; its purse is taken as it is.
		var held := maxi(int(mark.get("held", 0)), 0)
		_put(_text(), JSON.stringify(_blank(mark.b, int(mark.sum) + held)))
	var said := recover()
	sync()
	return said


static func _blank(book: String, total := 0) -> Dictionary:
	return {"v": 1, "book": book, "rev": 0, "total": total, "base": total, "rows": []}


## Brings the purse up to the book. `won` is the part of what comes in that is a gain (the tally's "garlic earned" counts no returned stake).
static func sync(won := 0) -> void:
	var d := read()
	var mark: Dictionary = Run.data.get("lantern", {})
	if d.is_empty() or not mark.has("sum"):
		return
	if mark.b == "":
		mark.b = d.book
	var held := 0
	for r in d.rows:
		if r.state in ["open", "waiting"]:
			held += int(r.stake) - int(r.back)
	var due := int(d.total) - int(mark.sum)
	if due == 0 and int(mark.get("held", 0)) == held:
		return
	var had := int(Run.data.gold)
	var now := maxi(had + due, 0)  # what the purse cannot cover stays owed: `sum` moves only by what was taken
	Run.data.gold = now
	mark.sum = int(mark.sum) + now - had
	mark.held = held
	if Run._purse >= 0:
		Run._purse = now - clampi(won, 0, maxi(now - had, 0))
	Run.save()


static func owed() -> int:
	var d := read()
	return maxi(int(Run.data.get("lantern", {}).get("sum", 0)) - int(d.get("total", 0)), 0) if not d.is_empty() else 0


# ---- a round

## Takes `stake` out of the purse for round `id`. False when the purse has not got it, the round is known already or
## nothing can be written. `more` goes on the row (what is needed to finish the round without its table).
static func hold(id: String, kind: String, mode: String, stake: int, more := {}) -> bool:
	if read().is_empty():
		if not Run.data.get("lantern") is Dictionary:
			opened()
		var b: String = Run.data.lantern.b
		if b == "":
			b = _me() + str(_now())
		if _put(_text(), JSON.stringify(_blank(b, int(Run.data.lantern.sum)))) == "no":
			_only_mem = true
			_mem = JSON.stringify(_blank(b, int(Run.data.lantern.sum)))
	sync()
	if stake < 0 or int(Run.data.gold) < stake or owed() > 0:
		return false
	var done := _step(func(d: Dictionary) -> bool:
		if int(d.total) != int(Run.data.lantern.sum):
			return false  # another copy of the game moved garlic this instant
		var r := _find(d, id)
		if not r.is_empty() and (r.state != "offered" or r.sid != _me()):
			return false
		if r.is_empty():
			r = {"id": id, "kind": kind, "mode": mode, "stake": 0, "in": 0, "back": 0, "pay": 0, "how": ""}
			d.rows.append(r)
		r.merge(more, true)
		r.merge({"state": "open" if stake else "offered", "stake": stake, "sid": _me(), "seen": _now(), "t": _now()}, true)
		d.total = int(d.total) - stake
		return true)
	sync()
	return done


## Writes `more` on a round this copy of the game is playing, and shows that it is alive. False: it is not this copy's any more.
static func note(id: String, more := {}) -> bool:
	return _step(func(d: Dictionary) -> bool:
		var r := _find(d, id)
		if r.is_empty() or r.state not in ["open", "offered"] or r.sid != _me():
			return false
		r.merge(more, true)
		r.seen = _now()
		return true)


## Pays `pay` and closes the round. -1, and nothing moves, when it was closed before or was never open.
static func close(id: String, pay: int, how := "settled", more := {}) -> int:
	var gain := [0]
	var done := _step(func(d: Dictionary) -> bool:
		var r := _find(d, id)
		if r.is_empty() or r.state == "closed":
			return false
		gain[0] = _shut(d, r, pay, how)
		r.merge(more, true)
		return true)
	sync(gain[0])
	return pay if done else -1


static func _shut(d: Dictionary, r: Dictionary, pay: int, how: String) -> int:
	r.pay = maxi(pay, 0) - int(r.back)
	r.state = "closed"
	r.how = how
	r.t = _now()
	d.total = int(d.total) + int(r.pay)
	return maxi(int(r.back) + int(r.pay) - int(r.stake), 0)


## A guest whose host went quiet: what was never bet comes back now, the bet waits.
static func wait(id: String) -> bool:
	var done := _step(func(d: Dictionary) -> bool:
		var r := _find(d, id)
		if r.is_empty() or r.state != "open":
			return false
		_let_go(d, r)
		return true)
	sync()
	return done


static func _let_go(d: Dictionary, r: Dictionary) -> void:
	r.back = maxi(int(r.stake) - int(r.in), 0)
	r.state = "waiting"
	r.t = _now()
	d.total = int(d.total) + int(r.back)


## The guest has the host's account: it need not be kept for them.
static func heard(id: String) -> void:
	_step(func(d: Dictionary) -> bool:
		var r := _find(d, id)
		if not r.get("owed", false):
			return false
		r.owed = false
		return true)


static func row(id: String) -> Dictionary:
	var d := read()
	return _find(d, id) if not d.is_empty() else {}


static func rows(test: Callable) -> Array:
	return read().get("rows", []).filter(test)


# ---- rounds nobody plays any more

## Whether the rules that finish a hand can be loaded (everywhere but in a browser: always).
static func here() -> bool:
	return not away and ResourceLoader.exists("res://scripts/holdem.gd")


## A hand cut off at this player's own table: only the rules can say what it pays.
static func _needs_rules(r: Dictionary) -> bool:
	return r.state == "open" and r.kind == "P" and r.mode != "guest"


## Hands of ours that nobody plays any more, or that another window plays: true while recover() has something left to wait for.
static func left_open() -> bool:
	return not rows(func(r: Dictionary) -> bool: return _needs_rules(r) and r.sid != _me()).is_empty()


## Closes every open round whose table has gone, each as its own row says, the same way every time.
static func recover() -> String:
	var said := [""]
	var gain := [0]
	_step(func(d: Dictionary) -> bool:
		var any := false
		gain[0] = 0
		for r in d.rows:
			if r.state == "waiting" and absi(_now() - int(r.t)) > LONG:
				_shut(d, r, int(r.back), "never answered")
				any = true
			if r.state not in ["open", "offered"] or r.sid == _me() or absi(_now() - int(r.seen)) <= GRACE:
				continue
			if _needs_rules(r) and not here():
				continue  # it stays as it is, stake and all, until the pack is here
			any = true
			var end := _end(r)
			if end.how == "waiting":
				_let_go(d, r)
				said[0] = "The host has yet to answer for %d garlic. Both visit the Lantern House to settle." % int(r.in)
				continue
			gain[0] += _shut(d, r, end.pay, end.how)
			if r.mode == "host":
				r.owed = true
			if int(r.stake):
				said[0] = "The last round was closed for you: %d staked, %d returned." % [int(r.stake), int(end.pay)]
		return any)
	sync(gain[0])
	return said[0]


## How a round ends without its table: {pay, how}.
static func _end(r: Dictionary) -> Dictionary:
	if r.state == "offered":
		return {"pay": 0, "how": "never dealt"}
	if r.kind == "R":  # the ball had its pocket, or nobody knew it yet
		return {"pay": int(r.will), "how": "settled"} if r.has("will") else {"pay": int(r.stake), "how": "returned"}
	if r.mode == "guest":
		return {"pay": 0, "how": "waiting"}
	var fair: GDScript = load("res://scripts/lantern_fair.gd")
	var g: Variant = null
	if r.get("secret") is String and r.get("start") is Dictionary and r.get("moves") is Array:
		g = (load("res://scripts/holdem.gd") as GDScript).call(&"replay", fair.call(&"dice", r.secret, r.answer), r.start, BLIND, r.moves)
	if g == null:
		return {"pay": int(r.stake), "how": "returned"}
	if g.street != 4:
		g.gone(0)
	r.moves = g.moves
	return {"pay": int(g.stacks[0]), "how": "settled"}

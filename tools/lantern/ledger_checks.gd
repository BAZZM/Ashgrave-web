extends SceneTree
## The ledger against power cuts, second windows and repeated messages: godot --headless --main-pack QA.pck -s res://scripts/ledger_checks.gd
## (tools/lantern/qa.js ledger does both steps). Its own save folder, no network. "CASE PASS|FAIL id | words", as qa_rules.gd.
## A power cut: after N more writes to disk (the save's and the ledger's alike) nothing is written. Then the game starts again.

var Book: GDScript
var Fair: GDScript
var Holdem: GDScript
var R: GDScript
var rng := RandomNumberGenerator.new()
var words := []


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _case(id: String, bad: String, said := "") -> void:
	print("CASE %s %s | %s" % ["FAIL" if bad else "PASS", id, bad if bad else said])


func _run() -> void:
	R = load("res://scripts/run.gd")
	Book = load("res://scripts/lantern_book.gd")
	Fair = load("res://scripts/lantern_fair.gd")
	Holdem = load("res://scripts/holdem.gd")
	R.ensure_loaded()
	if R.args_ask(["--ledger-abandon"]):
		# Leave the writer directory behind exactly as a crash would.
		if not Book._lock(Book._where() + ".lock"):
			quit(1)
			return
		if R.args_ask(["--ledger-owner"]):
			for tick in 1500:
				if FileAccess.file_exists("user://release"):
					break
				OS.delay_msec(10)
		quit()
		return
	if R.args_ask(["--ledger-race"]):
		_race()
		quit()
		return
	# Desktop focused workers each own a separate profile. Keep the other
	# cases together with hands 9-12 (two of those hands go all in early).
	var first := 1
	var last := 12
	if R.args_ask(["--ledger-focused"]):
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--hands-from="):
				first = arg.trim_prefix("--hands-from=").to_int()
				last = first + 3
				if last < 12:
					_no_pack(first, last)
					quit()
					return
	_host_returns()
	if not R.args_ask(["--ledger-focused"]):
		_cuts()
		_random()
	_twice()
	_windows()
	_saves()
	_no_pack(first, last)
	quit()


## Optional desktop stress check. Start several copies on the same empty
## throwaway profile with --ledger-race. Across all logs each id must have
## one winner. Every final disk row must also be there exactly once.
func _race() -> void:
	R.data.gold = 100 - int(R.data.lantern.held)
	for n in 40:
		var id := "shared-%d" % n
		for attempt in 20:
			if Book.hold(id, "R", "solo", 1, {"will": 1}):
				print("WON ", id)
				break
			if not Book.row(id).is_empty():
				break
			OS.delay_msec(2)
		OS.delay_msec(3)
	Book.sync()
	var d: Dictionary = Book.read()
	_case("ledger-race", "" if d.rows.size() == 40 and d.total == -40 and Book.audit() and R.data.gold == 60 else "lost or duplicate stake", "40 shared holds left 60 of 100 garlic")


func _host_returns() -> void:
	var bad := []
	_new(100)
	var secret := "%032x" % 17
	var answer := "%016x" % 23
	var start := {"stacks": [20, 20, 20, 20], "dealer": -1, "bb": -1}
	var offer := {"secret": secret, "key": "k", "owed": true}
	if not Book.hold("host", "P", "host", 0, offer) or Book.hold("host", "P", "host", 0, offer):
		bad.append("offer repeated or failed")
	if Book.hold("host", "R", "solo", 5) or not Book.hold("host", "P", "host", 20, {"start": start, "moves": [], "answer": answer}):
		bad.append("wrong offer accepted or deal failed")
	Book.heard("host")
	_boot(100)
	if Book.close("host", 70) != -1 or Book.wait("host") or not Book.row("host").owed:
		bad.append("another client changed a live hand")
	_boot()
	var receipt: Dictionary = Book.row("host")
	var account: Dictionary = Fair.check_hand({"promise": Fair.promise(secret), "answer": answer, "stake": 20}, receipt, 1)
	if not account.ok or not receipt.owed or int(receipt.pay) != account.stacks[0] or _purse() != 80 + int(receipt.pay):
		bad.append("host recovery did not produce a payable account")
	for n in 14:
		_wheel(n, 1, 1)
	if not Book.row("host").has("secret"):
		bad.append("account pruned before acknowledgement")
	Book.heard("host")
	if Book.row("host").has("secret"):
		bad.append("account retained after acknowledgement")
	_boot()
	if Book.row("host") or Book.hold("host", "P", "host", 0, offer) or Book.hold("w0", "R", "solo", 1):
		bad.append("pruned round reopened after restart")
	if account.ok:
		_new(100)
		Book.hold("guest", "P", "guest", 20, {"in": 2})
		_boot(100)
		if Book.wait("guest") or _purse() != 80:
			bad.append("another client released a live guest stake")
		_boot()
		var pay: int = account.stacks[2]
		if _purse() != 98 or Book.close("guest", pay) != pay or Book.close("guest", pay) != -1:
			bad.append("guest settlement")
		_boot()
		if _purse() != 80 + pay or not Book.audit():
			bad.append("guest balance after restart")
	_case("ledger-host-return", "; ".join(bad), "recovered host account replayed, retained until heard and paid to a waiting guest once")


## A game started now: nothing in memory, the clock past the time a row is thought alive.
func _boot(later := 60000) -> void:
	Engine.remove_meta("qa_cut")
	R.loaded = false
	R.data = {}
	Book.sid = ""
	Book.skew += later
	R.ensure_loaded()


func _new(gold: int) -> void:
	Engine.remove_meta("qa_cut")
	for f in ["user://save.json", "user://save_book.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	_boot(0)
	R.data.gold = gold
	R.save()
	_boot(0)


func _purse() -> int:
	return int(JSON.parse_string(FileAccess.get_file_as_string("user://save.json")).gold)


## One hand of a solo sitting, as lantern_house.gd plays it. Returns [rows' final purse if it is allowed to finish, chips in at each write].
func _hand(n: int, how: String) -> void:
	var secret := "%032x" % n
	var g = Holdem.new(1, 20, 1)
	var start := {"stacks": g.stacks.duplicate(), "dealer": -1, "bb": -1}
	if not Book.hold("h%d" % n, "P", "solo", 20, {"secret": secret, "answer": "solo", "start": start, "moves": []}):
		return
	g.reseed(Fair.dice(secret, "solo"))
	g.new_hand()
	while true:
		if g.street == 4:
			Book.close("h%d" % n, g.stacks[0], "settled", {"moves": g.moves})
			return
		Book.note("h%d" % n, {"moves": g.moves})
		if g.actor:
			g.ai_turn()
		elif not (how == "allin" and g.act("allin")):
			if not g.act("call"):
				g.act("check")


func _wheel(n: int, stake: int, will: int) -> void:
	if Book.hold("w%d" % n, "R", "solo", stake, {"pocket": 1, "will": will}):
		Book.close("w%d" % n, will)


## Every hand and spin cut at every write it makes. After the restart the purse must be what the round's own rules say:
## untouched if the stake was never written, else the end of the hand as far as it was written (a fold, or the all in run out).
func _cuts() -> void:
	var bad := []
	var cuts := 0
	var ends := {}
	for n in range(1, 31):
		var how := "allin" if n % 3 == 0 else "call"
		for cut in 200:
			_new(100)
			Engine.set_meta("qa_cut", cut)
			_hand(n, how)
			var left: int = Engine.get_meta("qa_cut")
			var row: Dictionary = Book.row("h%d" % n)
			var want := 100
			if row:
				if row.state == "closed":
					want = 100 - 20 + int(row.pay)
				else:
					var g = Holdem.replay(Fair.dice("%032x" % n, "solo"), row.start, 1, row.moves)
					g.gone(0)
					want = 100 - 20 + g.stacks[0]
			_boot()
			var got := _purse()
			var again: Dictionary = Book.row("h%d" % n)
			if got != want or int(R.data.gold) != want or not Book.audit() or (again and again.state != "closed"):
				bad.append("hand %d (%s) cut after %d writes: purse %d, wanted %d, row %s" % [n, how, cut, got, want, again.get("state")])
			_boot()
			if _purse() != want:
				bad.append("hand %d cut %d: a second start makes it %d" % [n, cut, _purse()])
			cuts += 1
			ends[want - 100] = true
			if left > 0 or bad.size() > 3:
				break
	_case("ledger-power-cut-hand", "; ".join(bad.slice(0, 3)), "30 hands cut at every write they make, %d cuts: each comes back untouched, folded, run out or settled as written, closed once, and a second start moves nothing (%d different ends)" % [cuts, ends.size()])
	bad = []
	cuts = 0
	for will in [0, 10, 180]:
		for cut in 8:
			_new(100)
			Engine.set_meta("qa_cut", cut)
			_wheel(1, 5, will)
			var known: bool = not Book.row("w1").is_empty()
			_boot()
			var want: int = 95 + will if known else 100
			if _purse() != want or not Book.audit():
				bad.append("paying %d cut after %d: %d, wanted %d" % [will, cut, _purse(), want])
			cuts += 1
	# A friend's wheel: locked, but no pocket known: the stake comes back.
	_new(100)
	Book.hold("w9", "R", "guest", 30)
	var mid := _purse()
	_boot()
	if mid != 70 or _purse() != 100:
		bad.append("a locked friend's wheel: %d, then %d" % [mid, _purse()])
	_case("ledger-power-cut-wheel", "; ".join(bad), "%d cuts of a spin: before the stake is written nothing happened, after it the known pocket is paid; a friend's wheel with no pocket yet gives the stake back" % cuts)


## Many rounds with cuts, restarts and a second window at random; the purse is reckoned by hand from the rows' own numbers.
func _random() -> void:
	rng.seed = 99
	_new(500)
	var bad := ""
	var want := 500
	var rounds := 0
	var bots := 0
	var house := 0
	for n in range(1, 401):
		if want < 40:
			R.data.gold = int(R.data.gold) + 200  # earned on the land
			R.save()
			want += 200
		var spin := rng.randf() < 0.4
		var id := ("w%d" if spin else "h%d") % n
		if rng.randf() < 0.3:
			Engine.set_meta("qa_cut", rng.randi_range(0, 12))
		if spin:
			_wheel(n, rng.randi_range(1, 20), [0, 0, 20, 36][rng.randi_range(0, 3)])
		else:
			_hand(n, "allin" if rng.randf() < 0.3 else "call")
		if Engine.has_meta("qa_cut"):
			_boot()
		var row: Dictionary = Book.row(id)
		if row:
			rounds += 1
			var net: int = int(row.back) + int(row.pay) - int(row.stake)
			want += net
			if spin:
				house -= net
			else:
				bots -= net
		if _purse() != want or not Book.audit():
			bad = "round %d (%s): purse %d, reckoned %d, book whole: %s" % [n, id, _purse(), want, Book.audit()]
			break
	var kept: int = Book.read().rows.size()
	_case("ledger-random-rounds", bad, "%d rounds with 3 in 10 cut: purse equals what it had plus every round's result, to the garlic. Villagers %+d, wheel %+d, player %+d; the book keeps %d rows" % [rounds, bots, house, -bots - house, kept])


func _twice() -> void:
	var bad := []
	_new(100)
	Book.hold("a", "P", "guest", 20, {"in": 2})
	if Book.hold("a", "P", "guest", 20):
		bad.append("one round staked twice")
	if Book.close("a", 35) != 35:
		bad.append("not paid")
	for k in 3:
		if Book.close("a", 35) != -1:
			bad.append("paid again")
	if Book.close("nobody", 50) != -1 or Book.note("a"):
		bad.append("a round that is not open was paid or written on")
	if _purse() != 115:
		bad.append("%d" % _purse())
	if Book.hold("b", "P", "solo", 116) or not Book.hold("c", "P", "solo", 115) or _purse() != 0:
		bad.append("staked more than the purse")
	# A guest whose host is gone: the bet waits, the rest is back; the host's account then pays once, a late one never.
	_new(100)
	Book.hold("g", "P", "guest", 20, {"in": 6, "key": "k"})
	_boot()
	var waits := _purse()
	Book.wait("g")
	_boot()
	var still := _purse()
	Book.close("g", 44)
	var paid := _purse()
	Book.close("g", 0)
	Book.close("g", 80)
	if [waits, still, paid, _purse()] != [94, 94, 124, 124]:
		bad.append("host gone: %s" % [[waits, still, paid, _purse()]])
	_new(100)
	Book.hold("g", "P", "guest", 20, {"in": 6})
	_boot()
	_boot(604800001)
	if _purse() != 94 or Book.row("g").state != "closed":
		bad.append("a host silent for a week: %d %s" % [_purse(), Book.row("g").state])
	_new(100)
	Book.hold("late", "P", "guest", 20, {"in": 6})
	Book.wait("late")
	Book.skew += 604800001
	if Book.close("late", 44) != -1 or _purse() != 94 or Book.row("late").state != "closed":
		bad.append("a late account paid before the next lobby check")
	_case("ledger-once", "; ".join(bad), "a round is staked once and paid once; nothing can be staked that is not there; a guest's bet waits for its host and is settled once, or ends as a fold after 7 days")


## Two copies of the game open on one save. `_other` swaps which of them is running.
func _windows() -> void:
	var bad := []
	_new(100)
	var a: Dictionary = R.data
	var sid_a := "aaaa"
	Book.sid = sid_a
	# B was opened before A ever sat down, and holds 100 in memory.
	var b: Dictionary = a.duplicate(true)
	Book.hold("x", "R", "solo", 50, {"will": 0})
	Book.close("x", 0)
	if _purse() != 50:
		bad.append("A lost 50 and has %d" % _purse())
	R.data = b
	Book.sid = "bbbb"
	R.save()  # B saves of its own accord: 100 is on disk again
	var back := _purse()
	_boot()
	if back != 100 or _purse() != 50:
		bad.append("B wrote %d; at the next start %d, wanted 50" % [back, _purse()])
	# B spends what it no longer has, before it hears of it: the rest is owed, and taken when there is something to take.
	_new(100)
	b = R.data.duplicate(true)
	Book.hold("y", "R", "solo", 60, {"will": 0})
	Book.close("y", 0)
	R.data = b
	R.data.gold = 30
	R.save()
	_boot()
	var owed: int = Book.owed()
	if _purse() != 0 or owed != 30 or Book.hold("z", "R", "solo", 1):
		bad.append("overspent: purse %d, owed %d" % [_purse(), owed])
	R.data.gold = 45
	R.save()
	_boot()
	if _purse() != 15 or Book.owed() != 0:
		bad.append("owed taken later: %d, %d" % [_purse(), Book.owed()])
	# A win in one window is not lost by the other's save either.
	_new(100)
	b = R.data.duplicate(true)
	Book.hold("w", "R", "solo", 10, {"will": 360})
	Book.close("w", 360)
	R.data = b
	R.save()
	_boot()
	if _purse() != 450:
		bad.append("a win undone by the other window: %d" % _purse())
	# A's hand is on the table while B starts: B leaves it alone while it shows life, closes it when it does not, and then A cannot.
	_new(100)
	Book.sid = sid_a
	a = R.data
	var secret := "%032x" % 7
	Book.hold("h", "P", "solo", 20, {"secret": secret, "answer": "solo", "start": {"stacks": [20, 20, 20, 20], "dealer": -1, "bb": -1}, "moves": []})
	_boot(1000)
	if Book.row("h").state != "open" or _purse() != 80:
		bad.append("B closed a hand A was playing")
	if Book.sid == sid_a or Book.note("h", {"moves": [["fold", 0]]}) or Book.row("h").moves:
		bad.append("B wrote moves into A's hand")
	if Book.close("h", 80) != -1 or Book.wait("h") or _purse() != 80:
		bad.append("B paid or released A's hand")
	Book.skew += 60000
	Book.recover()
	var after := _purse()
	R.data = a
	Book.sid = sid_a
	if Book.note("h") or Book.close("h", 80) != -1 or _purse() != after or Book.row("h").state != "closed":
		bad.append("A was paid for a hand B had closed: %d" % _purse())
	_case("ledger-two-windows", "; ".join(bad), "a loss in one window is not undone by the other's save, nor a win; what the other window spent meanwhile is owed; a round is closed by one of them only")


func _saves() -> void:
	var bad := []
	# A new hero does not inherit the old one's ledger, an old save without one starts clean, a copied save keeps its stake.
	_new(100)
	Book.hold("x", "R", "solo", 40, {"will": 0})
	Book.close("x", 0)
	var stale: Dictionary = R.data.duplicate(true)
	R.data = R.defaults()
	R.data.gold = 7
	R.save()
	_boot()
	if _purse() != 7 or int(R.data.gold) != 7:
		bad.append("a new hero with 7 has %d" % int(R.data.gold))
	Book.hold("y", "R", "solo", 7, {"will": 14})
	Book.close("y", 14)
	if _purse() != 14:
		bad.append("the new hero's first spin: %d" % _purse())
	var current: Dictionary = R.data
	R.data = stale
	Book.opened()
	if Book.hold("old", "R", "solo", 1) or Book.read().book != current.lantern.b or _purse() != 14:
		bad.append("a stale hero overwrote a different hero's book")
	R.data = current
	DirAccess.rename_absolute("user://save_book.json", "user://save_book.json.pending")
	_boot()
	if Book.close("y", 14) != -1 or _purse() != 14 or not Book.hold("next", "R", "solo", 1):
		bad.append("interrupted replace lost the pending ledger")
	_new(100)
	Book.hold("z", "P", "guest", 20, {"in": 20})
	DirAccess.remove_absolute("user://save_book.json")
	_boot()
	if _purse() != 100 or not Book.audit():
		bad.append("a save copied without its book, 20 staked: %d" % _purse())
	_new(100)
	Book.hold("z", "R", "solo", 20, {"will": 0})
	Book.close("z", 0)
	var f := FileAccess.open("user://save_book.json", FileAccess.WRITE)
	f.store_string("{\"book\":")
	f.close()
	_boot()
	if _purse() != 80 or not Book.hold("q", "R", "solo", 5):
		bad.append("a broken book: %d" % _purse())
	# An old save put back by hand.
	_new(100)
	var old := FileAccess.get_file_as_string("user://save.json")
	Book.hold("z", "R", "solo", 60, {"will": 0})
	Book.close("z", 0)
	f = FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string(old)
	f.close()
	_boot()
	if int(R.data.gold) not in [40, 100]:
		bad.append("an old save put back: %d" % int(R.data.gold))
	_case("ledger-saves", "; ".join(bad), "new hero, save without a ledger, save without its book and a broken book all start whole; an old save from before the first sitting put back by hand gives %d (40 when it knows the ledger)" % int(R.data.gold))


## The house's pack is not here yet (Book.away): a hand cut at any write waits with its stake out of the purse, whatever is done
## meanwhile, and is paid once when the rules come. A spin and a guest's seat need no rules and end as ever.
func _no_pack(first := 1, last := 12) -> void:
	var bad := []
	var cuts := 0
	var waited := 0
	var split_run := first != 1 or last != 12
	for n in range(first, last + 1):
		var before := cuts
		for cut in 200:
			# stderr is unbuffered even in a release build redirected to a file.
			if split_run and cut % 5 == 0:
				printerr("LEDGER hand %d cut %d" % [n, cut])
			_new(100)
			Engine.set_meta("qa_cut", cut)
			_hand(n, "allin" if n % 3 == 0 else "call")
			var left: int = Engine.get_meta("qa_cut")
			var row: Dictionary = Book.row("h%d" % n)
			var end := 100
			var due := 0
			if row and row.state == "closed":
				end = 80 + int(row.pay)
			elif row:
				var g = Holdem.replay(Fair.dice("%032x" % n, "solo"), row.start, 1, row.moves)
				g.gone(0)
				end = 80
				due = g.stacks[0]
				waited += 1
			Book.away = true
			_boot()
			_boot()
			if _purse() != end or Book.left_open() != (row and row.state == "open") or not Book.audit():
				bad.append("hand %d cut %d without the pack: purse %d, wanted %d" % [n, cut, _purse(), end])
			# The stake cannot be staked again, nor the same round opened again. What is left can be spent on the land.
			if Book.hold("again", "P", "solo", end + 1) or (row and Book.hold("h%d" % n, "P", "solo", 1)):
				bad.append("hand %d cut %d: the waiting stake was staked twice" % [n, cut])
			R.data.gold = int(R.data.gold) - 30
			R.save()
			Book.away = false
			Book.recover()
			var paid := _purse()
			Book.recover()
			_boot()
			if paid != end - 30 + due or _purse() != paid or Book.left_open() or not Book.audit():
				bad.append("hand %d cut %d once the pack is here: %d then %d, wanted %d" % [n, cut, paid, _purse(), end - 30 + due])
			cuts += 1
			if left > 0 or bad.size() > 3:
				break
		if split_run:
			printerr("LEDGER done %d cuts %d" % [n, cuts - before])
	if last < 12:
		_case("ledger-no-pack", "; ".join(bad.slice(0, 3)), "hands %d-%d cut at every write, %d cuts, %d wait for the pack" % [first, last, cuts, waited])
		return
	Book.away = true
	_new(100)
	Book.hold("w", "R", "solo", 10, {"will": 20})
	Book.hold("g", "P", "guest", 20, {"in": 5})
	_boot()
	if _purse() != 105 or Book.row("w").state != "closed" or Book.row("g").state != "waiting" or Book.left_open():
		bad.append("a spin and a guest's seat without the pack: %d" % _purse())
	Book.away = false
	_case("ledger-no-pack", "; ".join(bad.slice(0, 3)), "%d hands cut at every write, %d cuts, the game started twice without the house's pack: %d wait with the stake out of the purse, cannot be staked again, and are paid once when the pack is here; a spin and a guest's seat do not wait" % [last - first + 1, cuts, waited])

extends SceneTree
## Rules-only checks of the Lantern House: godot --headless --main-pack QA.pck -s res://scripts/qa_rules.gd
## (tools/lantern/qa.js rules does both steps). Seeded, no network, no save. One "CASE PASS|FAIL id | words" line each.

const Holdem := preload("res://scripts/holdem.gd")
const ACTS := ["fold", "check", "call", "raise", "allin", "raise", "call", "bogus"]
var rng := RandomNumberGenerator.new()
var net: GDScript
var wheel: GDScript


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _case(id: String, bad: String, words := "") -> void:
	print("CASE %s %s | %s" % ["FAIL" if bad else "PASS", id, bad if bad else words])


func _run() -> void:
	net = load("res://scripts/lantern_net.gd")
	wheel = load("res://scripts/roulette.gd")
	for t in ["holdem_checks", "roulette_test"]:
		var said: String = load("res://scripts/%s.gd" % t).run()
		_case("rules-astra-" + t, "" if said == "OK" else said, "the handover's own check")
	_money()
	_hands()
	_snapshots()
	_wheel()
	_wheel_abuse()
	_wheel_random()
	_economy()
	quit()


## What each seat should be paid, worked out another way than holdem.gd: pots are cut only where someone still in is
## all in, folded chips fall into the pot they reach, and an odd chip goes left of the button.
func _awards(g, paid: Array, folded: Array) -> Array:
	var out := [0, 0, 0, 0]
	paid = paid.duplicate()
	for i in 4:  # an unmatched bet is its owner's
		var rest := paid.duplicate()
		rest.remove_at(i)
		if paid[i] > rest.max():
			out[i] += paid[i] - rest.max()
			paid[i] = rest.max()
	var caps := []
	for i in 4:
		if not folded[i] and not caps.has(paid[i]):
			caps.append(paid[i])
	caps.sort()
	var low := 0
	for n in caps.size():
		var cap: int = caps[n]
		var top: int = 1000000 if n == caps.size() - 1 else cap
		var pot := 0
		var best := -1
		var who := []
		for k in range(1, 5):
			var i: int = (g.dealer + k) % 4
			pot += clampi(paid[i], low, top) - low
			if folded[i] or paid[i] < cap:
				continue
			var s := _best(g.holes[i] + g.board) if g.board.size() == 5 else 0
			if s > best:
				best = s
				who = [i]
			elif s == best:
				who.append(i)
		for j in who.size():
			out[who[j]] += pot / who.size() + int(j < pot % who.size())
		low = cap
	return out


## A second hand ranker: the best of the 21 five-card hands, each read by its sorted counts.
func _best(cards: Array) -> int:
	var best := -1
	for a in 7:
		for b in range(a + 1, 7):
			var five := []
			for i in 7:
				if i != a and i != b:
					five.append(cards[i])
			best = maxi(best, _five(five))
	return best


func _five(c: Array) -> int:
	var n := {}
	var suits := {}
	for x: int in c:
		n[x % 13] = n.get(x % 13, 0) + 1
		suits[x / 13] = true
	var keys := n.keys()
	keys.sort_custom(func(p, q): return n[p] * 100 + p > n[q] * 100 + q)
	var shape := ""
	for k in keys:
		shape += str(n[k])
	var straight := false
	var high: int = keys[0]
	if keys.size() == 5:
		straight = keys[0] - keys[4] == 4
		if keys == [12, 3, 2, 1, 0]:
			straight = true
			keys = [3, 2, 1, 0, -1]
	var flush := suits.size() == 1
	var kind: int = {"11111": 0, "2111": 1, "221": 2, "311": 3, "32": 6, "41": 7}[shape]
	if straight and flush:
		kind = 8
	elif flush:
		kind = 5
	elif straight:
		kind = 4
	var v := kind
	for i in 5:
		v = v * 14 + (int(keys[i]) + 1 if i < keys.size() else 0)
	return v


func _money() -> void:
	rng.seed = 7
	var hands := 0
	var splits := 0
	var sides := 0
	var bad := ""
	var refused := 0
	for s in range(1, 1501):
		var g = Holdem.new(s, 20, 1)
		for i in 4:
			g.stacks[i] = rng.randi_range(0 if i else 1, 40)
		var total: int = g.stacks[0] + g.stacks[1] + g.stacks[2] + g.stacks[3]
		for h in 4:
			if not g.new_hand():
				break
			hands += 1
			for step in 200:
				var sum := 0
				for i in 4:
					sum += g.stacks[i]
					if g.stacks[i] < 0 or g.bets[i] < 0:
						bad = "seed %d: negative chips" % s
				if sum + g.pot() != total:
					bad = "seed %d hand %d: %d on the table, was %d" % [s, h, sum + g.pot(), total]
				if g.actor < 0 or bad:
					break
				var before := [g.stacks.duplicate(), g.actor, g.pot()]
				if not g.act(ACTS[rng.randi_range(0, 7)], rng.randi_range(-5, 60)):
					refused += 1
					if before != [g.stacks, g.actor, g.pot()]:
						bad = "seed %d: a refused action changed the table" % s
					if step > 150:
						g.act("allin")
			if bad:
				break
			if g.street != 4:
				bad = "seed %d hand %d: never settled" % [s, h]
				break
			var want := _awards(g, g.paid, g.folded)
			if want != g.awards:
				bad = "seed %d hand %d: awards %s, the second reckoning says %s (paid %s folded %s)" % [s, h, g.awards, want, g.paid, g.folded]
				break
			splits += int(g.awards.filter(func(a): return a > 0).size() > 1)
			var levels := {}
			for i in 4:
				if not g.folded[i]:
					levels[g.paid[i]] = true
			sides += int(levels.size() > 1)
		if bad:
			break
	_case("money-holdem", bad, "%d seeded hands of random legal and illegal play: stacks+pot constant at every step, awards match a second reckoning; %d side pots, %d with several payees, %d illegal actions refused" % [hands, sides, splits, refused])


func _hands() -> void:
	rng.seed = 11
	var bad := ""
	for n in 3000:
		var deck := range(52)
		for i in range(51, 38, -1):
			var j := rng.randi_range(0, i)
			var c: int = deck[i]
			deck[i] = deck[j]
			deck[j] = c
		var a: Array = deck.slice(43, 50)
		var b: Array = deck.slice(41, 43) + a.slice(2)
		if signi(Holdem.score(a) - Holdem.score(b)) != signi(_best(a) - _best(b)):
			bad = "%s against %s" % [a, b]
			break
	_case("rules-hand-ranks", bad, "3000 seeded pairs of hands on one board rank as a second ranker says")


func _snapshots() -> void:
	var g = Holdem.new(5, 20, 1)
	g.new_hand()
	var bad := ""
	var seen := 0
	rng.seed = 3
	for s in range(1, 301):
		g = Holdem.new(s, 20, 1)
		g.new_hand()
		for step in 100:
			var p: Dictionary = net.snapshot(g, step + 1)
			seen += 1
			for k in p:
				if k not in ["op", "seq", "stacks", "bets", "paid", "board", "holes", "folded", "dealer", "actor", "street", "price", "increment", "acted", "note", "result", "showdown"]:
					bad = "unknown key %s in a snapshot" % k
			for i in 4:
				if i != 2 and p.holes[i].size() and (not g.showdown or g.folded[i]):
					bad = "seed %d: seat %d's cards in a snapshot before showdown" % [s, i]
			var copy = Holdem.new(1, 20, 1)
			if not net.apply(copy, JSON.parse_string(JSON.stringify(p))):
				bad = "seed %d: the guest refuses a true snapshot %s" % [s, p]
			if g.actor < 0 or bad:
				break
			g.act(["call", "check", "allin", "raise", "fold", "call", "check"][rng.randi_range(0, 6)], rng.randi_range(2, 20))
		if bad:
			break
	_case("privacy-snapshot", bad, "%d snapshots of 300 seeded hands: guest's own cards only until showdown, never the deck, a folded hand or a bot's hand" % seen)

	# Every field in turn replaced with every kind of rubbish.
	g = Holdem.new(5, 20, 1)
	g.new_hand()
	var good: Dictionary = net.snapshot(g, 1)
	var junk := [null, true, -1, 81, 1.5, 1e300, INF, NAN, "x", "x".repeat(100000), [], {}, [1, 2], [[], [], [], []], [null, null, null, null], [1e300, 1, 1, 1], [-1, 1, 1, 1], range(5000)]
	var tried := 0
	var let_in := []
	# (acted and board: some of the junk is a legal value by itself; what a board must fit is net-impossible-board.)
	for k in good:
		if k in ["op", "seq"]:
			continue
		for j in junk:
			var p := good.duplicate(true)
			p[k] = j
			tried += 1
			var copy = Holdem.new(1, 20, 1)
			if net.apply(copy, p):
				if not (k in ["note", "result"] and j is String and copy.log[0].length() <= 160 and copy.result.length() <= 160) and not k in ["acted", "board"] and JSON.stringify(p[k]) != JSON.stringify(good[k]):
					let_in.append("%s=%s" % [k, str(j).left(20)])
		var gone := good.duplicate(true)
		gone.erase(k)
		tried += 1
		if net.apply(Holdem.new(1, 20, 1), gone):
			let_in.append("no " + k)
	_case("net-malformed-snapshot", "" if let_in.is_empty() else "accepted: %s" % [let_in], "%d snapshots with one field rubbish, oversized or missing: all refused (long notes are cut to 160)" % tried)

	# Well-formed lies: what a host, or anyone who can write to the relay as the host, can make a guest believe.
	var boards := {"the river with no board": [3, []], "a flop before the flop": [0, [1, 2, 3]], "two cards on the flop": [1, [1, 2]],
		"the guest's own card on the board": [1, [good.holes[2][0], 1, 2]], "one card three times": [1, [7, 7, 7]], "settled with two cards out": [4, [1, 2]]}
	var took := []
	for name in boards:
		var p := good.duplicate(true)
		p.street = boards[name][0]
		p.board = boards[name][1]
		if p.street == 4:
			p.actor = -1
			for i in 4:
				p.stacks[i] += p.paid[i]
		if net.apply(Holdem.new(1, 20, 1), p):
			took.append(name)
	_case("net-impossible-board", "" if took.is_empty() else "the guest accepts: %s" % "; ".join(took), "%d boards that cannot be: all refused" % boards.size())
	_promise()
	_blinds()
	_shows()


## A finished hand is believed only when the promise opens and the hand, played again, ends so.
func _promise() -> void:
	var fair: GDScript = load("res://scripts/lantern_fair.gd")
	var bad := []
	var hands := 0
	rng.seed = 21
	for s in range(1, 301):
		var secret := "%032x" % s
		var g = Holdem.new(fair.dice(secret, "aa"), 20, 1)
		g.new_hand()
		while g.actor >= 0:
			if g.actor in [1, 3]:
				g.ai_turn()
			elif s % 5 == 0 and rng.randf() < 0.2:
				g.gone(g.actor)
			else:
				g.act(["call", "check", "allin", "raise", "fold"][rng.randi_range(0, 4)], g.min_raise_to())
		hands += 1
		var row := {"promise": fair.promise(secret), "answer": "aa", "stake": 20}
		var shown: Dictionary = JSON.parse_string(JSON.stringify({"secret": secret, "moves": g.moves}))
		var end: Dictionary = fair.check_hand(row, shown, 1)
		if not end.ok or end.stacks != g.stacks or not end.fair:
			bad.append("seed %d: a true hand is refused: %s" % [s, end])
			break
		for lie in ["secret", "moves", "answer", "villager"]:
			var m := shown.duplicate(true)
			var r2 := row.duplicate()
			match lie:
				"secret": m.secret = "%032x" % (s + 1)
				"moves": m.moves.pop_back()
				"answer": r2.answer = "ab"
				"villager":
					var k := -1
					for i in m.moves.size():
						if int(m.moves[i][0]) in [1, 3] and m.moves[i][1] == "call":
							k = i
					if k < 0:
						continue
					m.moves[k][1] = "fold"
			var e2: Dictionary = fair.check_hand(r2, m, 1)
			if e2.ok and (e2.fair or lie in ["secret", "moves"]) and not (lie == "answer" and e2.game.holes != g.holes):  # the house compares the cards it was dealt
				bad.append("seed %d: a lie about %s passes" % [s, lie])
	_case("fair-hand-check", "; ".join(bad.slice(0, 3)), "%d hands replayed from the shown secret and moves: all true ones pass to the chip; another secret, a cut account, another answer or a villager made to fold are caught" % hands)
	var key: String = fair.key("code-one")
	var p: Dictionary = fair.seal(key, {"op": "act", "n": 5, "text": "é"})
	var open: Dictionary = fair.unseal(key, JSON.parse_string(JSON.stringify(p)))
	bad = []
	if open.get("op") != "act" or open.get("text") != "é":
		bad.append("a sealed message does not open")
	if fair.unseal(fair.key("code-two"), p):
		bad.append("another key opens it")
	for k in ["x", "b", "m"]:
		var q := p.duplicate()
		q[k] = ("0" if q[k][0] != "0" else "1") + q[k].substr(1)
		if fair.unseal(key, q):
			bad.append("changed %s passes" % k)
	for j in [null, 5, "", [], {}, "x".repeat(30000)]:
		for k in ["x", "b", "m"]:
			var q := p.duplicate()
			q[k] = j
			if fair.unseal(key, q):
				bad.append("rubbish %s passes" % k)
	_case("fair-seal", "; ".join(bad), "opens with its key only; any change to it is seen")
	var hits := {}
	for n in 7400:
		var x: int = fair.pocket(fair.word(), fair.word(8))
		hits[x] = hits.get(x, 0) + 1
	var chi := 0.0
	for n in 37:
		chi += pow(hits.get(n, 0) - 200.0, 2) / 200.0
	_case("fair-pocket", "" if chi < 80 else "chi2 %.0f" % chi, "7400 pockets from fresh secrets: chi2 %.0f for 36 degrees" % chi)


## Nobody pays the big blind twice running or is let off it, whoever goes broke; heads up the button is the small blind and acts first.
func _blinds() -> void:
	var bad := ""
	var changes := 0
	for s in range(1, 401):
		var g = Holdem.new(s, 20, 1)
		var last := -1
		var live := []
		for h in 30:
			var want := -1
			if last >= 0:
				for k in range(1, 5):
					if g.stacks[(last + k) % 4] > 0:
						want = (last + k) % 4
						break
			if not g.new_hand():
				break
			var now := range(4).filter(func(i): return not g.folded[i])
			changes += int(live.size() and live != now)
			live = now
			if want >= 0 and g.bb != want:
				bad = "seed %d hand %d: the big blind is %d, not %d" % [s, h, g.bb, want]
			if now.size() == 2 and (g.dealer != g.sb or (g.actor != g.dealer and g.actor >= 0 and g.stacks[g.dealer] > 0)):
				bad = "seed %d hand %d: heads up, button %d, small blind %d, first to act %d" % [s, h, g.dealer, g.sb, g.actor]
			last = g.bb
			var flop := false
			while g.actor >= 0 and not bad:
				if g.street == 1 and not flop:
					flop = true
					var first := -1
					for k in range(1, 5):
						var i: int = (g.dealer + k) % 4
						if not g.folded[i] and g.stacks[i] > 0:
							first = i
							break
					if g.actor != first:
						bad = "seed %d: %d opens the flop, not %d" % [s, g.actor, first]
				if g.actor == 0:
					if not g.act("call"):
						g.act("check")
				else:
					g.ai_turn()
			if bad:
				break
		if bad:
			break
	_case("rules-blinds", bad, "400 sittings to the end, %d changes of who is left: the big blind goes to the next seat every hand; heads up the button posts the small blind, acts first before the flop and last after" % changes)


func _shows() -> void:
	var bad := []
	# Checked down: left of the button first. A river bet called: the bettor first.
	for bet in [false, true]:
		var g = Holdem.new(5, 20, 1)
		g.new_hand()
		while g.actor >= 0:
			if bet and g.street == 3 and g.actor == 3 and not g._lead == 3:
				g.act("raise", 4)
			elif not g.act("call"):
				g.act("check")
		if g.order != ([3, 0, 1, 2] if bet else [1, 2, 3, 0]):
			bad.append("%s: %s" % ["bet" if bet else "checked", g.order])
	# Somebody's game closes: they fold unless all in, nobody else pays another chip, the board is finished.
	rng.seed = 4
	for s in range(1, 1001):
		var g = Holdem.new(s, 20, 1)
		g.new_hand()
		for k in rng.randi_range(0, 8):
			if g.actor < 0:
				break
			g.act(["call", "check", "allin", "raise"][rng.randi_range(0, 3)], g.min_raise_to())
		if g.actor < 0:
			continue
		var who: int = [0, 2][s % 2]
		var paid: Array = g.paid.duplicate()
		var all_in: bool = g.stacks[who] == 0
		g.gone(who)
		if g.street != 4 or g.paid != paid or g.folded[who] == all_in or g.stacks[0] + g.stacks[1] + g.stacks[2] + g.stacks[3] != 80 or g.awards != _awards(g, g.paid, g.folded):
			bad.append("gone, seed %d: stacks %s paid %s was %s folded %s awards %s wanted %s" % [s, g.stacks, g.paid, paid, g.folded, g.awards, _awards(g, g.paid, g.folded)])
			break
	_case("rules-showdown-leaving", "; ".join(bad), "the last to bet shows first, else left of the button; 1000 hands left in the middle settle at once with nobody paying more")


func _wheel() -> void:
	var red := [1,3,5,7,9,12,14,16,18,19,21,23,25,27,30,32,34,36]
	var t = wheel.new()
	var bad := ""
	var sizes := {}
	var pays := {1: 35, 2: 17, 4: 8, 12: 2, 18: 1}
	for i in t.cells.size():
		var nums: Array = t.cells[i].numbers
		sizes[nums.size()] = sizes.get(nums.size(), 0) + 1
		var uniq := {}
		for n in nums:
			uniq[n] = true
		if uniq.size() != nums.size() or not pays.has(nums.size()):
			bad = "bet %d covers %s" % [i, nums]
			break
		for chip in [1, 5, 10, 25]:
			for n in 37:
				t.set_bank(100)
				t.chip = chip
				t._press(t.cells[i].rect.get_center())
				t._action(3)
				t.result = n
				t.settle()
				var net_win: int = chip * pays[nums.size()] if n in nums else -chip
				if t.balance != 100 + net_win:
					bad = "%s, chip %d, pocket %d: balance %d" % [t._describe(i), chip, n, t.balance]
	var named := {"RED": red, "BLACK": range(1, 37).filter(func(n): return n not in red), "EVEN": range(2, 37, 2), "ODD": range(1, 37, 2), "1 – 18": range(1, 19), "19 – 36": range(19, 37)}
	for c in t.cells:
		if named.has(c.title):
			var a: Array = Array(c.numbers).duplicate()
			a.sort()
			if a != Array(named[c.title]):
				bad = "%s covers %s" % [c.title, a]
			named.erase(c.title)
	if named.size():
		bad = "missing outside bets %s" % [named.keys()]
	if sizes != {4: 22, 2: 60, 1: 37, 12: 6, 18: 6}:
		bad = "bet count by size %s" % sizes
	_case("wheel-payouts", bad, "all %d bets x 4 chips x 37 pockets pay 35, 17, 8, 2 or 1 to 1 and zero beats every outside bet: house edge 1/37 on each (sizes %s)" % [t.cells.size(), sizes])
	t.free()


func _wheel_abuse() -> void:
	var t = wheel.new()
	var red := -1
	for i in t.cells.size():
		if t.cells[i].title == "RED":
			red = i
	var at: Vector2 = t.cells[red].rect.get_center()
	var bad := []
	rng.seed = 5
	# Any order of chips, bets, undo, clear and repeat keeps balance + slips whole, and never goes below nothing.
	t.set_bank(60)
	t.previous.assign([{"index": red, "amount": 25}])
	for n in 4000:
		match rng.randi_range(0, 5):
			0: t._press(t._chip_center(rng.randi_range(0, 3)))
			1: t._action(0)
			2: t._action(1)
			3: t._action(2)
			_: t._press(t.cells[rng.randi_range(0, t.cells.size() - 1)].rect.get_center())
		if t.balance + t._total(t.bets) != 60 or t.balance < 0:
			bad.append("step %d: balance %d with %d on the table" % [n, t.balance, t._total(t.bets)])
			break
	_case("wheel-refunds", "; ".join(bad), "4000 seeded presses of chips, bets, undo, clear and repeat on 60 garlic: balance plus slips always 60, never overdrawn")
	bad = []
	t.set_bank(3)
	t.chip = 5
	t._press(at)
	if t.bets.size() or t.balance != 3:
		bad.append("a 5 chip was laid from 3 garlic")
	t.set_bank(-50)
	t.chip = 1
	t._press(at)
	if t.balance != 0 or t.bets.size():
		bad.append("a bet from a wallet below nothing")
	_case("wheel-overbet", "; ".join(bad), "a chip larger than the wallet, or a wallet below nothing, lays no bet")
	bad = []
	for i in 4000:
		t._press(Vector2(rng.randf_range(0, 620), rng.randf_range(0, 430)))
		if t.chip not in [1, 5, 10, 25] or typeof(t.balance) != TYPE_INT:
			bad.append("chip %s" % t.chip)
	t.set_bank(10)
	for invalid in [-5, 0, 2, 9]:
		t.chip = invalid
		t._press(at)
		if t.balance != 10 or not t.bets.is_empty():
			bad.append("invalid chip %d accepted" % invalid)
	_case("wheel-chip-values", "; ".join(bad), "4000 random presses only ever choose 1, 5, 10 or 25 whole garlic. Negative, zero and undefined chip values are refused.")
	bad = []
	t.set_bank(20)
	t.chip = 5
	t._press(at)
	var spins := [0]
	t.spin_requested.connect(func(_r): spins[0] += 1)
	t._action(3)
	var first: int = t.result
	for k in 5:
		t._action(3)
		t._action(0)
		t._action(2)
		t._press(at)
	if spins[0] != 1 or t.result != first or t._total(t.bets) != 5 or t.balance != 15:
		bad.append("%d spins, result %d then %d, %d on the table" % [spins[0], first, t.result, t._total(t.bets)])
	t.result = 1
	t.settle()
	t.settle()
	t.cancel_spin()
	if t.balance != 25:
		bad.append("settled twice: %d" % t.balance)
	_case("wheel-double-spin", "; ".join(bad), "SPIN six times, with undo, repeat and bets between: one spin, one settlement")
	t.free()


## Is the pocket guessable? Two wheels made one after the other must not land alike, and every pocket must come up.
func _wheel_random() -> void:
	var a = wheel.new()
	var b = wheel.new()
	var same := 0
	var hits := {}
	for n in 7400:
		var x: int = a.rng.randi_range(0, 36)
		same += int(x == b.rng.randi_range(0, 36))
		hits[x] = hits.get(x, 0) + 1
	var chi := 0.0
	for n in 37:
		chi += pow(hits.get(n, 0) - 200.0, 2) / 200.0
	print("WHEELSEED ", a.rng.seed)
	_case("wheel-random", "" if same < 400 and chi < 80.0 else "same %d of 7400, chi2 %.0f" % [same, chi], "two wheels agree on %d of 7400 (200 is chance), chi2 %.0f for 36 degrees" % [same, chi])
	a.free()
	b.free()


## What the villagers give away: garlic a player gains a hand by never thinking. Their chips are made for the hand, so
## every one won is new garlic.
func _economy() -> void:
	var lines := []
	var worst := 0.0
	for policy in ["call", "allin", "tight", "patient"]:
		var won := 0
		var sq := 0.0
		var hands := 6000
		for s in range(1, hands + 1):
			var g = Holdem.new(s, 20, 1)
			g.dealer = s % 4  # the button goes round as it does over a sitting
			g.new_hand()
			while g.actor >= 0:
				if g.actor:
					g.ai_turn()
					continue
				if policy == "patient" and (g.street > 0 or g.to_call() <= 1) and not _good(g.holes[0]):
					# Limps in, then puts it all in with two pair or better and gives up otherwise.
					var two: bool = g.street > 0 and Holdem.score(g.holes[0] + g.board) >= 2 * Holdem.UNIT
					if not (two and g.act("allin")):
						g.act(("call" if two or g.street == 0 else "fold") if g.to_call() else "check")
				elif policy == "call":
					g.act("call" if g.to_call() else "check")
				elif policy == "allin" or _good(g.holes[0]):
					if not g.act("allin"):
						g.act("call" if g.to_call() else "check")
				else:
					g.act("fold" if g.to_call() else "check")
			var d: int = g.stacks[0] - 20
			won += d
			sq += d * d
		var mean := float(won) / hands
		worst = maxf(worst, mean - 2.0 * sqrt(sq / hands) / sqrt(hands))
		lines.append("%s %+.2f (+-%.2f)" % [policy, mean, 2.0 * sqrt(sq / hands) / sqrt(hands)])
	_case("economy-bots", "" if worst < 0.25 else "mindless play is a garlic tap, gain a hand from 20 staked: %s" % ", ".join(lines), "garlic a hand: %s" % ", ".join(lines))


## A pair of sevens or better, any ace with ten up, or king-queen.
func _good(h: Array) -> bool:
	var a: int = maxi(h[0] % 13, h[1] % 13)
	var b: int = mini(h[0] % 13, h[1] % 13)
	return (a == b and a >= 5) or (a == 12 and b >= 8) or (a == 11 and b == 10)

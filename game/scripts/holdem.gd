extends RefCounted
## One independent four-seat table. Card rank is id % 13 (deuce first).
## Suits, in order, are clubs, diamonds, hearts and spades.

var small := 5
var big := 10
const STREETS := ["Preflop", "Flop", "Turn", "River"]
const HANDS := ["High card", "One pair", "Two pair", "Three of a kind",
	"Straight", "Flush", "Full house", "Four of a kind", "Straight flush"]
const UNIT := 759375  # 15^5, one category above every possible kicker

var names := ["You", "Moss", "Pip", "Flint"]
var stacks := [1000, 1000, 1000, 1000]
var dealer := -1
var sb := -1
var bb := -1
var actor := -1
var street := 4
var board := []
var holes := [[], [], [], []]
var bets := [0, 0, 0, 0]
var paid := [0, 0, 0, 0]
var folded := [false, false, false, false]
var awards := [0, 0, 0, 0]
var showdown := false
var log := []
var result := ""

var _rng := RandomNumberGenerator.new()
var _deck := []
var _price := 0
var _increment := 10
# Street price on each player's last action. -1 preserves the big blind's option.
var _acted := [-1, -1, -1, -1]
## Every choice of this hand, [seat, action, to]: with the seed and the opening stacks it is the whole hand (replay()).
var moves := []
## Who shows first at a showdown, then clockwise: the last to bet or raise on the last street, or the first seat left of the button.
var order := []
var _lead := -1


func _init(seed_value: int = 0, buy_in: int = 1000, small_blind: int = 5) -> void:
	stacks.fill(maxi(buy_in, 0))
	small = maxi(small_blind, 1)
	big = small * 2
	if seed_value:
		_rng.seed = seed_value
	else:
		_rng.randomize()


func reseed(seed_value: int) -> void:
	_rng.seed = seed_value


func _next_live(seat: int) -> int:
	for step in range(1, 5):
		var i := (seat + step) % 4
		if not folded[i]:
			return i
	return -1


func new_hand() -> bool:
	if street != 4 or stacks[0] <= 0 or stacks.count(0) >= 3:
		return false
	street = 0
	showdown = false
	result = ""
	log.clear()
	board.clear()
	bets.fill(0)
	paid.fill(0)
	awards.fill(0)
	_acted.fill(-1)
	_price = big
	_increment = big
	for i in 4:
		folded[i] = stacks[i] == 0
		holes[i].clear()
	_seat_blinds()
	moves.clear()
	order.clear()
	_lead = -1
	_deck = range(52)
	for i in range(51, 0, -1):
		var j := _rng.randi_range(0, i)
		var card: int = _deck[i]
		_deck[i] = _deck[j]
		_deck[j] = card
	for round_index in 2:
		for n in range(1, 5):
			var i := (dealer + n) % 4
			if not folded[i]:
				holes[i].append(_deck.pop_back())
	_pay(sb, small)
	_pay(bb, big)
	log.append("%s posts %d, %s posts %d" % [names[sb], bets[sb], names[bb], bets[bb]])
	_advance(bb)
	return true


## The big blind goes to the next seat still in, every hand: when somebody goes broke nobody pays it twice running and
## nobody is let off it (the button may then stay where it was). Heads up the button is the small blind.
func _seat_blinds() -> void:
	if bb < 0:  # the first hand
		dealer = _next_live(dealer)
		sb = dealer if folded.count(false) == 2 else _next_live(dealer)
		bb = _next_live(sb)
		return
	bb = _next_live(bb)
	sb = _last_live(bb)
	dealer = sb if folded.count(false) == 2 else _last_live(sb)


func _last_live(seat: int) -> int:
	for step in range(3, 0, -1):
		if not folded[(seat + step) % 4]:
			return (seat + step) % 4
	return seat


func _pay(i: int, chips: int) -> void:
	var amount := mini(chips, stacks[i])
	bets[i] += amount
	paid[i] += amount
	stacks[i] -= amount


func pot() -> int:
	if street == 4:
		return 0
	return paid[0] + paid[1] + paid[2] + paid[3]


func to_call() -> int:
	return _price - bets[actor] if actor >= 0 else 0


func min_raise_to() -> int:
	return _price + _increment if actor >= 0 else 0


func max_raise_to() -> int:
	return bets[actor] + stacks[actor] if actor >= 0 else 0


func can_raise() -> bool:
	if actor < 0 or max_raise_to() <= _price:
		return false
	# Multiple short all-ins can cumulatively reopen betting.
	if _acted[actor] >= 0 and _price - _acted[actor] < _increment:
		return false
	for i in 4:
		if i != actor and not folded[i] and stacks[i] > 0:
			return true
	return false


func act(action: String, to: int = 0) -> bool:
	var i := actor
	if i < 0:
		return false
	if action == "allin":
		to = max_raise_to()
		# Where a raise is closed (a short all-in did not reopen it) all in means calling, when the call takes everything.
		action = "raise" if to > _price else "call"
	match action:
		"fold":
			folded[i] = true
			log.append("%s folds" % names[i])
		"check":
			if to_call() != 0:
				return false
			log.append("%s checks" % names[i])
		"call":
			var call_size := mini(to_call(), stacks[i])
			if call_size == 0:
				return false
			_pay(i, call_size)
			log.append("%s calls %d" % [names[i], call_size])
		"raise":
			if not can_raise() or to <= _price or to > max_raise_to():
				return false
			if to < min_raise_to() and to != max_raise_to():
				return false
			_increment = maxi(_increment, to - _price)
			_pay(i, to - bets[i])
			log.append("%s %s %d" % [names[i], "bets" if _price == 0 else "raises to", to])
			_price = to
			_lead = i
		_:
			return false
	moves.append([i, action, to if action == "raise" else 0])
	_acted[i] = _price
	_advance(i)
	return true


func _advance(after: int) -> void:
	actor = -1
	if folded.count(false) == 1:
		_settle()
		return
	var able := 0
	var highest := 0
	for i in 4:
		highest = maxi(highest, bets[i])
		if not folded[i] and stacks[i] > 0:
			able += 1
	# A lone player with chips need only match an actual opposing wager.
	if able < 2:
		_price = highest
	for offset in range(1, 5):
		var i := (after + offset) % 4
		if folded[i] or stacks[i] == 0:
			continue
		if bets[i] < _price or (able >= 2 and _acted[i] < 0):
			actor = i
			return
	if street == 3:
		_settle()
		return
	_deal_street()
	_advance(dealer)  # at most three streets on an all-in runout


func _deal_street() -> void:
	street += 1
	_acted.fill(-1)
	bets.fill(0)
	_price = 0
	_increment = big
	_lead = -1
	_deck.pop_back()  # burn
	for k in (3 if street == 1 else 1):
		board.append(_deck.pop_back())
	log.append(STREETS[street])


## The game was closed at `seat` in the middle of the hand. That seat folds, unless it is all in. Nobody else is asked
## anything more: they keep what they have paid in, the board is dealt out and the pots go to the best hands. It always ends the same way.
func gone(seat: int) -> bool:
	if street == 4 or seat < 0 or seat > 3:
		return false
	moves.append([seat, "gone", 0])
	if stacks[seat] > 0:
		folded[seat] = true
	log.append("%s left the table" % names[seat])
	actor = -1
	if folded.count(false) > 1:
		while street < 3:
			_deal_street()
	_settle()
	return true


## A hand played again from its seed and its moves. `start` is {stacks, dealer, bb} as they were before it was dealt. Null
## when a move is not one the rules allow.
static func replay(seed_value: int, start: Dictionary, small_blind: int, list: Array) -> RefCounted:
	var g = (load("res://scripts/holdem.gd") as GDScript).new(seed_value, 1, small_blind)
	g.stacks = start.stacks.map(func(v): return int(v))
	g.dealer = int(start.dealer)
	g.bb = int(start.bb)
	if not g.new_hand():
		return null
	for m in list:
		if not m is Array or m.size() != 3 or not m[1] is String or not (m[0] is int or m[0] is float) or not (m[2] is int or m[2] is float):
			return null
		if m[1] == "gone":
			if not g.gone(int(m[0])):
				return null
		elif int(m[0]) != g.actor or not g.act(m[1], int(m[2])):
			return null
	return g


func _settle() -> void:
	street = 4
	actor = -1
	showdown = folded.count(false) > 1
	order.clear()
	if showdown:
		var first := _lead if _lead >= 0 else dealer + 1
		for n in 4:
			if not folded[(first + n) % 4]:
				order.append((first + n) % 4)
	var scores := [0, 0, 0, 0]
	for i in 4:
		if showdown and not folded[i]:
			scores[i] = score(holes[i] + board)
	# What nobody matched goes back to whoever bet it, even to one who has left since.
	var put := paid.duplicate()
	var top: int = put.max()
	if put.count(top) == 1:
		var i := put.find(top)
		put[i] = 0
		put[i] = put.max()
		awards[i] += top - put[i]
		stacks[i] += top - put[i]
	# A pot ends where somebody still in has no more in it. Chips of those who folded are in whatever pot they reach.
	var caps := []
	for i in 4:
		if not folded[i] and not caps.has(put[i]):
			caps.append(put[i])
	caps.sort()
	var previous := 0
	var winnings := [0, 0, 0, 0]
	for cap in caps:
		var limit: int = put.max() if cap == caps.back() else cap
		var total := 0
		var winners := []
		var best := -1
		# Odd chips go first to the winner left of the button.
		for n in range(1, 5):
			var i := (dealer + n) % 4
			total += clampi(put[i], previous, maxi(limit, previous)) - previous
			if folded[i] or put[i] < cap or scores[i] < best:
				continue
			if scores[i] > best:
				winners.clear()
				best = scores[i]
			winners.append(i)
		previous = cap
		for j in winners.size():
			var i: int = winners[j]
			var share := floori(float(total) / winners.size()) + int(j < total % winners.size())
			awards[i] += share
			stacks[i] += share
			winnings[i] += share
	var lines := PackedStringArray()
	for i in 4:
		if winnings[i] > 0:
			var why := hand_name(holes[i] + board) if showdown else "by folds"
			lines.append("%s +%d (%s)" % [names[i], winnings[i], why])
	result = ", ".join(lines)
	log.append(result)
	bets.fill(0)


## Whether the villagers (every seat but 0 and 2) chose in `list` as ai_turn would with this seed.
static func villagers_true(seed_value: int, start: Dictionary, small_blind: int, list: Array) -> bool:
	var g = replay(seed_value, start, small_blind, [])
	for m in list:
		if g == null or g.actor < 0:
			return g != null and m[1] == "gone"
		if m[1] == "gone":
			g.gone(int(m[0]))
		elif g.actor in [1, 3]:
			g.ai_turn()
			var did: Array = g.moves.back()
			if did[0] != int(m[0]) or did[1] != m[1] or did[2] != int(m[2]):
				return false
		elif not g.act(m[1], int(m[2])):
			return false
	return true


## The villagers. Each has a temper: how easily they pay, how often they bet, how much they bluff. They see their own cards
## and the board, never anyone else's. A hand's worth is what it adds to the board, not what the board gives everybody.
const TEMPER := [[], [0.02, 0.55, 0.06], [-0.02, 0.45, 0.04], [0.0, 0.8, 0.12]]


func ai_turn() -> bool:
	var i := actor
	if i <= 0:
		return false
	var temper: Array = TEMPER[i]
	var worth := _worth(i)
	var cost := mini(to_call(), stacks[i])
	var held: int = stacks[i] + paid[i]
	# What a call risks of all this seat came with, and the price the pot gives.
	var risk := float(paid[i] + cost) / held
	var price := float(cost) / (pot() + cost)
	var dice := _rng.randf()
	var need: float = price + 0.02 + 0.16 * risk + temper[0]
	var strong := worth > maxf(need + 0.08, 0.60)
	if can_raise() and ((strong and dice < temper[1]) or (cost == 0 and dice < temper[2])):
		var target := maxi(min_raise_to(), _price + floori(pot() * _rng.randf_range(0.4, 0.8)))
		if worth > 0.85 and stacks[i] <= pot() * 2:
			target = max_raise_to()
		# A bet that leaves next to nothing behind goes all the way.
		if max_raise_to() - target <= 2:
			target = max_raise_to()
		return act("raise", mini(max_raise_to(), target))
	if cost == 0:
		return act("check")
	return act("call" if worth > need else "fold")


func _worth(i: int) -> float:
	var a: int = maxi(holes[i][0] % 13, holes[i][1] % 13)
	var b: int = mini(holes[i][0] % 13, holes[i][1] % 13)
	var suited := floori(holes[i][0] / 13.0) == floori(holes[i][1] / 13.0)
	if board.is_empty():
		if a == b:
			return 0.50 + a * 0.029
		return 0.30 + a * 0.022 + b * 0.009 + (0.02 if suited else 0.0) + (0.01 if a - b <= 2 else 0.0)
	var mine := score(holes[i] + board)
	var kind := floori(float(mine) / UNIT)
	var shared := floori(float(score(board)) / UNIT)
	var top := 0
	for card in board:
		top = maxi(top, card % 13)
	if kind == shared:
		return 0.20 + a * 0.014 + _draw_worth(i)
	if kind == 1 or (kind == 2 and shared == 1):
		var pair := a if a == b or board.any(func(card): return card % 13 == a) else b
		return (0.80 if pair > top else (0.70 + a * 0.006 if pair == top else 0.50 + pair * 0.01)) + _draw_worth(i) * 0.4 - (0.06 if shared else 0.0)
	return {2: 0.86, 3: 0.90, 4: 0.94, 5: 0.96}.get(kind, 0.98)


## Four to a flush, or four ranks in a row, with a card to come.
func _draw_worth(i: int) -> float:
	if street >= 3:
		return 0.0
	var suits := [0, 0, 0, 0]
	var ranks := {}
	for card in holes[i] + board:
		suits[floori(card / 13.0)] += 1
		ranks[card % 13] = true
	var run := 0
	var best := 0
	for r in 13:
		run = run + 1 if ranks.has(r) else 0
		best = maxi(best, run)
	return (0.20 if suits.max() >= 4 else 0.0) + (0.15 if best >= 4 else 0.0)


static func _straight(ranks: Array) -> int:
	var run := 0
	for i in range(14, 0, -1):
		if ranks.has(14 if i == 1 else i):
			run += 1
			if run == 5:
				return i + 4
		else:
			run = 0
	return 0


static func _pack(category: int, ranks: Array) -> int:
	var value := category
	for i in 5:
		value = value * 15 + (int(ranks[i]) if i < ranks.size() else 0)
	return value


## Best five out of up to seven cards. Larger scores win. Only the kickers inside those five count: a sixth or
## seventh card never breaks a tie.
static func score(cards: Array) -> int:
	var counts := []
	counts.resize(15)
	counts.fill(0)
	var suits := [[], [], [], []]
	for card in cards:
		var rank: int = card % 13 + 2
		counts[rank] += 1
		suits[floori(card / 13.0)].append(rank)
	var ranks := []
	var groups := [[], [], [], [], []]
	for rank in range(14, 1, -1):
		if counts[rank] > 0:
			ranks.append(rank)
			groups[counts[rank]].append(rank)
	var flush := []
	for suit in suits:
		if suit.size() >= 5:
			var high := _straight(suit)
			if high:
				return _pack(8, [high])
			flush = suit
			flush.sort()
			flush.reverse()
	if not groups[4].is_empty():
		ranks.erase(groups[4][0])
		return _pack(7, groups[4] + ranks.slice(0, 1))
	if not groups[3].is_empty():
		if groups[3].size() > 1:
			return _pack(6, groups[3])
		if not groups[2].is_empty():
			return _pack(6, [groups[3][0], groups[2][0]])
	if not flush.is_empty():
		return _pack(5, flush)
	var high := _straight(ranks)
	if high:
		return _pack(4, [high])
	if not groups[3].is_empty():
		return _pack(3, groups[3] + groups[1].slice(0, 2))
	if groups[2].size() >= 2:
		ranks.erase(groups[2][0])
		ranks.erase(groups[2][1])
		return _pack(2, [groups[2][0], groups[2][1]] + ranks.slice(0, 1))
	if groups[2].size() == 1:
		return _pack(1, groups[2] + groups[1].slice(0, 3))
	return _pack(0, ranks)


static func hand_name(cards: Array) -> String:
	return HANDS[floori(float(score(cards)) / UNIT)]

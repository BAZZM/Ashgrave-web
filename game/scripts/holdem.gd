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


func _init(seed_value: int = 0, buy_in: int = 1000, small_blind: int = 5) -> void:
	stacks.fill(maxi(buy_in, 0))
	small = maxi(small_blind, 1)
	big = small * 2
	if seed_value:
		_rng.seed = seed_value
	else:
		_rng.randomize()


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
	dealer = _next_live(dealer)
	sb = dealer if folded.count(false) == 2 else _next_live(dealer)
	bb = _next_live(sb)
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
		_:
			return false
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
	street += 1
	_acted.fill(-1)
	bets.fill(0)
	_price = 0
	_increment = big
	_deck.pop_back()  # burn
	for k in (3 if street == 1 else 1):
		board.append(_deck.pop_back())
	log.append(STREETS[street])
	_advance(dealer)  # at most three streets on an all-in runout


func _settle() -> void:
	street = 4
	actor = -1
	showdown = folded.count(false) > 1
	var scores := [0, 0, 0, 0]
	var levels := []
	for i in 4:
		if showdown and not folded[i]:
			scores[i] = score(holes[i] + board)
		if paid[i] > 0 and not levels.has(paid[i]):
			levels.append(paid[i])
	levels.sort()
	var previous := 0
	var winnings := [0, 0, 0, 0]
	for limit in levels:
		var total := 0
		var contributors := 0
		var winners := []
		var best := -1
		# Odd chips go first to the winner left of the button.
		for n in range(1, 5):
			var i := (dealer + n) % 4
			if paid[i] < limit:
				continue
			total += limit - previous
			contributors += 1
			if folded[i] or scores[i] < best:
				continue
			if scores[i] > best:
				winners.clear()
				best = scores[i]
			winners.append(i)
		previous = limit
		for j in winners.size():
			var i: int = winners[j]
			var share := floori(float(total) / winners.size()) + int(j < total % winners.size())
			awards[i] += share
			stacks[i] += share
			# Uncalled chips return to their owner but aren't winnings.
			if contributors > 1:
				winnings[i] += share
	var lines := PackedStringArray()
	for i in 4:
		if winnings[i] > 0:
			var why := hand_name(holes[i] + board) if showdown else "by folds"
			lines.append("%s +%d (%s)" % [names[i], winnings[i], why])
	result = ", ".join(lines)
	log.append(result)
	bets.fill(0)


func ai_turn() -> bool:
	var i := actor
	if i <= 0:
		return false
	# Three loose/tight and aggression profiles. Only own cards and board.
	var strength: float = [0.0, -0.09, 0.13, 0.04][i]
	var aggression: float = [0.0, 0.18, 0.12, 0.48][i]
	var a: int = holes[i][0] % 13
	var b: int = holes[i][1] % 13
	if board.is_empty():
		strength += 0.12 + (a + b) / 39.0
		if a == b:
			strength += 0.39
		if abs(a - b) <= 2:
			strength += 0.06
		if floori(holes[i][0] / 13.0) == floori(holes[i][1] / 13.0):
			strength += 0.06
	else:
		var category := floori(float(score(holes[i] + board)) / UNIT)
		strength += 0.06 + maxi(a, b) / 60.0 + category * 0.24
	strength += _rng.randf_range(-0.16, 0.16)
	var cost := mini(to_call(), stacks[i])
	var pressure := float(cost) / (pot() + cost)
	if can_raise() and _rng.randf() < aggression and (strength > 0.58 or _rng.randf() < 0.09):
		var target := maxi(min_raise_to(), _price + floori(pot() * _rng.randf_range(0.33, 0.85)))
		return act("raise", mini(max_raise_to(), target))
	if cost == 0:
		return act("check")
	return act("call" if strength > pressure + 0.05 else "fold")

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

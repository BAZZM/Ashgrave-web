extends RefCounted


static func run() -> String:
	var game = load("res://scripts/holdem.gd")
	if game == null:
		return "holdem.gd missing"
	var ordered := [
		[12, 10, 8, 6, 14], [12, 25, 8, 6, 14], [12, 25, 8, 21, 14],
		[12, 25, 38, 6, 14], [12, 0, 1, 2, 16], [0, 1, 2, 16, 4],
		[12, 10, 8, 6, 1], [12, 25, 38, 6, 19, 32, 1],
		[12, 25, 38, 51, 0], [12, 0, 1, 2, 3], [8, 9, 10, 11, 12]
	]
	for i in range(1, ordered.size()):
		if game.score(ordered[i]) <= game.score(ordered[i - 1]):
			return "ranking %d" % i
	var t = game.new(88, 20, 1)
	if not t.new_hand() or t.actor != 3 or t.bets != [0, 1, 2, 0]:
		return "opening blinds"
	if t.act("check") or t.act("raise", 3) or t.act("raise", 21):
		return "accepted illegal bet"
	if not t.act("call") or not t.act("call") or not t.act("call") or not t.act("check"):
		return "big blind option"
	if t.actor != 1 or t.board.size() != 3 or t._deck.size() != 40:
		return "flop order or burn"
	if not t.act("raise", 4) or t.min_raise_to() != 8:
		return "opening bet"
	if not t.act("fold") or not t.act("fold") or not t.act("fold") or t.stacks[1] != 26:
		return "uncontested pot"
	if not t.new_hand() or t.dealer != 1 or t.ai_turn():
		return "dealer rotation or bot acted for human"

	t = game.new(19)
	t.stacks = [25, 30, 1000, 1000]
	t.new_hand()
	if not t.act("raise", 20) or not t.act("allin") or not t.act("allin"):
		return "short raises"
	if not t.act("call") or not t.can_raise() or t.min_raise_to() != 40:
		return "cumulative reopening"
	t = game.new(77)
	t.stacks = [25, 1000, 1000, 1000]
	t.new_hand()
	t.act("raise", 20)
	t.act("allin")
	t.act("call")
	t.act("call")
	if t.can_raise() or t.to_call() != 5:
		return "short raise reopened"
	t = game.new(41)
	t.stacks = [5, 0, 10, 0]
	if not t.new_hand() or not t.showdown or t.board.size() != 5 or t._deck.size() != 40:
		return "blinds all-in runout"
	if t.stacks[0] + t.stacks[2] != 15 or t.awards[2] < 5:
		return "unmatched blind"
	t = game.new(42)
	t.stacks = [0, 0, 0, 0]
	t.paid = [5, 10, 10, 10]
	t.folded[3] = true
	t.holes = [[12, 25], [11, 24], [37, 50], [10, 23]]
	t.board = [0, 15, 30, 45, 8]
	t.dealer = 1
	t._settle()
	if t.awards != [20, 7, 8, 0]:
		return "side pot, folded money or odd chip"
	for seed_value in range(1, 101):
		t = game.new(seed_value, 20, 1)
		for hand in 12:
			if not t.new_hand():
				if t.stacks[0] != 0 and t.stacks[0] != 80:
					return "early bust"
				break
			for step in 160:
				if t.actor == -1:
					break
				if t.actor == 0:
					if not t.act("check" if t.to_call() == 0 else "call"):
						return "human action"
				elif not t.ai_turn():
					return "AI action"
			if t.street != 4 or t.stacks[0] + t.stacks[1] + t.stacks[2] + t.stacks[3] != 80:
				return "stalled or lost chips, seed %d" % seed_value
	return "OK"

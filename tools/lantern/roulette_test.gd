extends RefCounted

static func run() -> String:
	var table = load("res://scripts/roulette.gd").new()
	var answer := _check(table)
	table.free()
	return answer

static func _check(t) -> String:
	if t.balance != 0:
		return "Unexpected opening garlic"
	t.set_bank(100)
	for i in t.cells.size():
		var c = t.cells[i]
		if t._hit(c.rect.get_center()) != i:
			return "Unreachable bet %d" % i
		var sum_paid := 0
		for n in 37:
			t.set_bank(1)
			t._press(c.rect.get_center())
			t._press(c.rect.get_center())
			if t.balance != 0 or t.bets.size() != 1:
				return "Overbet"
			t._action(3)
			t.result = n
			t._action(1)
			t.set_bank(999)
			if not t.spinning or t.balance != 0:
				return "Lock failed"
			t.settle()
			t.settle()
			if n == 0 and c.numbers.size() >= 12 and t.balance != 0:
				return "Outside pays zero"
			sum_paid += t.balance
		if sum_paid != 36:
			return "Bad payout for %d" % i
	t.set_bank(100)
	t._press(t._chip_center(3))
	t._press(Vector2(43,180))
	t._press(Vector2(83,145))
	t._action(0)
	t._action(3)
	t.result = 0
	t.settle()
	if t.balance != 975:
		return "Zero straight or undo failed"
	t._action(2)
	t._action(2)
	if t.balance != 950:
		return "Repeat failed"
	t._action(4)
	if t.balance != 975:
		return "Refund failed"
	return "OK"

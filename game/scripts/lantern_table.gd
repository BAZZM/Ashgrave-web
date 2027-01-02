extends RefCounted
## A single private host owns this file and resolves authenticated identities.
## The caller passes an identity to bind(), never a client-supplied seat.
const Hand := preload("res://scripts/holdem.gd")
const Wheel := preload("res://scripts/roulette.gd")
const Fair := preload("res://scripts/lantern_fair.gd")
const BUY := 20
var path := ""
var data := {}
var connections := {}
var last_error := ""

func _read() -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var v: Variant = f.get_var(false)
	return v if v is Dictionary else {}


# Persist the complete wallet, escrow, replay and receipt before publishing.
func _commit(next: Dictionary) -> bool:
	if (not data.is_empty() and _read() != data) or (data.is_empty() and FileAccess.file_exists(path)):
		last_error = "Another host or damaged journal"
		return false
	next.revision = int(data.get("revision", 0)) + 1
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f != null:
		f.store_var(next)
		f.flush()
		var ok := f.get_error() == OK
		f.close()
		if ok and DirAccess.rename_absolute(path + ".tmp", path) == OK:
			data = next
			last_error = ""
			return true
	last_error = "Could not save table"
	return false


# Once only, from the private host's roster. No client bankrolls or story imports.
func open(file: String, roster: Array = [], funds: Array = []) -> bool:
	if path != "" or not file.begins_with("user://") or file.contains(".."):
		return false
	path = file
	if FileAccess.file_exists(path):
		data = _read()
		if data.get("schema") != 1 or data.get("table", "") == "" or not data.get("wallet") is Array:
			data = {}
			return false
		return true
	if roster.size() < 2 or roster.size() > 4 or funds.size() != roster.size():
		return false
	for i in roster.size():
		if not roster[i] is String or roster[i].is_empty() or roster.find(roster[i]) != i:
			return false
		if not funds[i] is int or funds[i] < 0 or funds[i] > 1000000:
			return false
	return _commit({"schema":1, "table":Fair.word(), "ids":roster.duplicate(), "wallet":funds.duplicate(),
		"button":-1, "kind":"", "round":"", "phase":"idle", "moves":[], "pocket":-1})


func bind(identity: String) -> String:
	if data.is_empty():
		return ""
	var seat: int = data.ids.find(identity)
	if seat < 0:
		return ""
	var ticket := Fair.word()
	connections[seat] = ticket
	return ticket


func view(ticket: String) -> Dictionary:
	var seat = connections.find_key(ticket)
	return {} if seat == null else snapshot(seat)


func start(kind: String) -> bool:
	if data.is_empty() or kind not in ["poker","roulette"] or data.phase not in ["idle","settled"]:
		return false
	var next := data.duplicate(true)
	next.merge({"cancelled":false,"kind":kind,"round":Fair.word(),"phase":"betting","moves":[],"pocket":-1,
		"seed":Fair.dice(Fair.word(),Fair.word()),"holds":[],"paid":[],"slips":[],"serial":[]},true)
	for i in next.ids.size():
		next.holds.append(0)
		next.paid.append(0)
		next.slips.append([])
		next.serial.append(0)
	return _commit(next)


func _hand(d: Dictionary):
	var game = Hand.new(d.seed, BUY, 1)
	for i in range(d.ids.size(), 4):
		game.stacks[i] = 0
	game.dealer = int(d.button) - 1
	if not game.new_hand():
		return null
	for move in d.moves:
		if game.actor != move[0] or not game.act(move[1],move[2]):
			return null
	return game


func snapshot(seat: int) -> Dictionary:
	if data.is_empty() or seat < 0 or seat >= data.ids.size():
		return {}
	var v := {"version":1,"kind":data.kind,"round":data.round,"phase":data.phase,"seat":seat,
		"actor":-1,"seats":[],"board":[],"cards":[],"pot":0,"held":0,"available":data.wallet[seat] if data.has("wallet") else 0,
		"payout":0,"pocket":data.pocket,"pending":false,"reason":"","seq":0,"revision":data.revision}
	if data.phase == "idle":
		return v
	v.seq = data.serial[seat]
	v.held = data.holds[seat]
	v.payout = data.paid[seat]
	var game = _hand(data) if data.kind == "poker" and data.phase != "betting" and data.button >= 0 and not data.get("cancelled",false) else null
	if game != null:
		v.merge({"actor":game.actor,"board":game.board,"cards":game.holes[seat],"pot":game.pot(),
			"dealer":game.dealer,"street":game.street,"call":game.to_call() if game.actor >= 0 else 0,
			"raise_min":game.min_raise_to() if game.actor >= 0 and game.can_raise() else -1},true)
	for i in data.ids.size():
		v.seats.append({"seat":i,"name":"Seat %d" % (i+1),"stack":game.stacks[i] if game != null else 0,
			"committed":game.paid[i] if game != null else data.holds[i]})
	return v


static func _whole(n: Variant, low: int, high: int) -> bool:
	return (n is int or n is float) and n >= low and n <= high and n == int(n)


func command(ticket: String, m: Dictionary) -> bool:
	var seat = connections.find_key(ticket)
	if seat == null or data.phase not in ["betting","playing"] or m.get("round") != data.round:
		return false
	if m.get("seq") != data.serial[seat]+1 or m.get("revision") != data.revision or not m.get("action") is String:
		return false
	var next := data.duplicate(true)
	if data.phase == "betting":
		if m.action != "ready" or data.holds[seat] != 0:
			return false
		var stake := BUY
		if data.kind == "roulette":
			if not m.get("bets") is Array or m.bets.is_empty() or m.bets.size() > 64:
				return false
			var wheel := Wheel.new()
			var last := wheel.cells.size()-1
			wheel.free()
			stake = 0
			for b in m.bets:
				if not b is Dictionary or not _whole(b.get("index"),0,last) or not _whole(b.get("amount"),1,1000):
					return false
				stake += int(b.amount)
				next.slips[seat].append({"index":int(b.index),"amount":int(b.amount)})
		if stake > data.wallet[seat]:
			return false
		next.holds[seat] = stake
		next.wallet[seat] -= stake
		if not next.holds.has(0):
			if data.kind == "roulette":
				_spin(next)
			else:
				next.button = (data.button+1) % data.ids.size()
				next.phase = "playing"
				if _hand(next) == null:
					return false
	else:
		var game = _hand(next)
		if game == null or game.actor != seat or not _whole(m.get("to",0),0,BUY):
			return false
		if m.action not in ["fold","call","check","allin","raise"] or not game.act(m.action,int(m.get("to",0))):
			return false
		next.moves.append([seat,m.action,int(m.get("to",0))])
		if game.street == 4:
			if game.stacks.reduce(func(a,b): return a+b,0) != BUY*data.ids.size():
				return false
			_pay(next,game.stacks)
	next.serial[seat] += 1
	return _commit(next)


func _spin(next: Dictionary) -> void:
	# 222 = exactly six groups of 37. Reject the tail to avoid modulo bias.
	var draw := 255
	while draw >= 222:
		draw = Fair.bytes(1)[0]
	next.pocket = draw % 37
	var wheel := Wheel.new()
	var payouts := []
	for slip in next.slips:
		wheel.bets.assign(slip)
		payouts.append(wheel.payout(next.pocket))
	wheel.free()
	_pay(next,payouts)


func _pay(next: Dictionary, payouts: Array) -> void:
	for i in next.wallet.size():
		next.paid[i] = payouts[i]
		next.wallet[i] += payouts[i]
		next.holds[i] = 0
	next.phase = "settled"


# Host-only closure before any cards are shown. A live hand must resume or fold.
func cancel() -> bool:
	if data.get("phase") != "betting":
		return false
	var next := data.duplicate(true)
	next.cancelled = true
	_pay(next,data.holds)
	return _commit(next)

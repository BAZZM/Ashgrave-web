extends Node
## Two consenting friends, one round per invite. Transport and saves are peer-trusted.
## The host runs the deck, bots and wheel. Never transmit the deck or unrevealed host cards.
signal paired
signal received(packet: Dictionary)
signal lost

var invite := ""
var peer := ""
var seat := 0
var kind := ""
var live := false
var last := 0
var next := 0
var last_packet := {}
var ticket := ""
var gear := {}

func _ready() -> void:
	Online.message.connect(_receive)

func begin(game: String, code: String) -> bool:
	if not Online.enabled or not Online.connected or not invite.is_empty():
		return false
	if code.is_empty():
		invite = Online.my_id + "-" + game + str(randi_range(100000,999999))
	else:
		if code.length()!=16 or code.substr(8,2)!="-"+game or not code.left(8).is_valid_hex_number() or not code.right(6).is_valid_int() or code.left(8)==Online.my_id:
			return false
		invite = code
		peer = code.left(8)
		seat = 2
		ticket = str(randi())
	kind = game
	last = Time.get_ticks_msec()
	return true

func reset() -> void:
	if live:
		send({"op":"bye"},false)
	invite = ""
	peer = ""
	kind = ""
	ticket = ""
	seat = 0
	live = false
	gear = {}
	last_packet = {}
	next = 0

func send(body: Dictionary, remember := true) -> void:
	if peer.is_empty():
		return
	if remember:
		last_packet = body
	var packet := body.duplicate()
	packet.k = "house07"
	packet.code = invite
	packet.ticket = ticket
	if packet.op in ["join","accepted","ready","ping","cards"]:
		packet.gear = Run.data.equipped.duplicate()
	Online.send_to(peer,packet)
	next = Time.get_ticks_msec()+1000

func _process(_dt: float) -> void:
	if invite.is_empty():
		return
	var now := Time.get_ticks_msec()
	if (live or seat==2) and now-last>16000:
		lost.emit()
	elif now>=next and not peer.is_empty():
		if not live:
			send({"op":"join"},false)
		else:
			send(last_packet if last_packet else {"op":"ping"},false)

func _receive(sender: String, p: Dictionary) -> void:
	# Types first: on the engine players have, a number compared with a text answers nothing and the check is passed.
	for key in ["k","code","ticket","op"]:
		if not p.get(key) is String:
			return
	if not invite or p.k!="house07" or p.code!=invite:
		return
	if not sender or sender.length()!=8 or not sender.is_valid_hex_number():
		return
	if seat==0 and not live and p.op=="join" and p.ticket.length()<=12 and p.ticket.is_valid_int():
		peer = sender
		ticket = p.ticket
		gear = p.gear if p.get("gear") is Dictionary else {}
		live = true
		last = Time.get_ticks_msec()
		send({"op":"accepted"},false)
		paired.emit()
		return
	if sender!=peer or p.ticket!=ticket:
		return
	last = Time.get_ticks_msec()
	if p.op=="bye":
		lost.emit()
		return
	if seat==2 and not live and p.op in ["accepted","cards","ready","ping"]:
		live = true
		gear = p.gear if p.get("gear") is Dictionary else {}
		paired.emit()
	if live:
		received.emit(p)

static func snapshot(game, seq: int) -> Dictionary:
	var shown := []
	for i in 4:
		shown.append(game.holes[i] if i==2 or (game.showdown and not game.folded[i]) else [])
	return {"op":"cards","seq":seq,"stacks":game.stacks.duplicate(),"bets":game.bets.duplicate(),
		"paid":game.paid.duplicate(),"board":game.board.duplicate(),"holes":shown,
		"folded":game.folded.duplicate(),"dealer":game.dealer,"actor":game.actor,"street":game.street,
		"price":game._price,"increment":game._increment,"acted":game._acted.duplicate(),
		"note":str(game.log.back()).left(160),"result":game.result.left(160),"showdown":game.showdown}

static func _num(v, low: int, high: int) -> bool:
	return (v is int or v is float) and v>=low and v<=high and int(v)==v

static func _nums(arr, count: int, low: int, high: int) -> bool:
	if not arr is Array or arr.size()!=count:
		return false
	for value in arr:
		if not _num(value,low,high):
			return false
	return true

static func _ints(a: Array) -> Array:
	return a.map(func(x): return int(x))

static func apply(game, p: Dictionary) -> bool:
	for k in ["stacks","bets","paid"]:
		if not _nums(p.get(k),4,0,80):
			return false
	if not _nums(p.get("acted"),4,-1,20) or not _num(p.get("actor"),-1,3) or not _num(p.get("street"),0,4) or not _num(p.get("dealer"),0,3):
		return false
	if not _num(p.get("price"),0,20) or not _num(p.get("increment"),1,20) or not p.get("showdown") is bool:
		return false
	if not p.get("note") is String or not p.get("result") is String or not p.get("board") is Array or p.board.size()>5 or not _nums(p.board,p.board.size(),0,51):
		return false
	if not p.get("holes") is Array or p.holes.size()!=4 or not p.get("folded") is Array or p.folded.size()!=4:
		return false
	var total := 0
	for i in 4:
		if not p.folded[i] is bool or not _nums(p.holes[i],2 if i==2 or (p.showdown and not p.folded[i]) else 0,0,51):
			return false
		total += int(p.stacks[i]) + (0 if p.street==4 else int(p.paid[i]))
	if total!=80 or (p.street==4)!=(p.actor==-1):
		return false
	# The board fits the street and no card is seen twice. (That the stakes and the winner are true is not checked here.)
	if p.board.size() not in ([0,3,4,5] if p.street==4 else [[0,3,4,5][int(p.street)]]):
		return false
	var cards := _ints(p.board)
	for hand in p.holes:
		cards.append_array(_ints(hand))
	for card in cards:
		if cards.count(card)>1:
			return false
	for k in ["stacks","bets","paid","board"]:
		game.set(k,_ints(p[k]))
	for k in ["dealer","actor","street"]:
		game.set(k,int(p[k]))
	game.holes = p.holes.map(func(a): return _ints(a))
	game._acted = _ints(p.acted)
	game.folded = p.folded
	game._price = int(p.price)
	game._increment = int(p.increment)
	game.showdown = p.showdown
	game.log = [p.note.left(160)]
	game.result = p.result.left(160)
	return true

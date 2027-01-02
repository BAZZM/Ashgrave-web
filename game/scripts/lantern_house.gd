extends Control

signal depart
const BUY := 20
const STREETS := ["Before the flop","Flop","Turn","River","Settled"]
const P := preload("res://scripts/lantern_page.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const Look := preload("res://scripts/look.gd")
const Spots := preload("res://scripts/desk_spots.gd")
const WAYS := {KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}
const NET := preload("res://scripts/lantern_net.gd")
const Fair := preload("res://scripts/lantern_fair.gd")
const Book := preload("res://scripts/lantern_book.gd")
const BEAT := 3000  # how often an open round shows in the ledger that it is alive, and the lobby looks for old ones
var room
var feel  # land/lantern_feel.gd, on a desktop
var net := NET.new()
var table
var game
var entry := LineEdit.new()
var mode := "lobby"
var bell
var lock_at := 0
var note := ""
var actions := {}
var hover := ""
var seat := 0
var round_id := ""  # this round's row in the ledger while garlic is on it
var secret := ""
var answer := ""  # the guest's half of the dice (lantern_fair.gd)
var my_cards := []
var beat_at := 0
var seq := 0
var bet := 0
var deadline := 0
var bot_at := 0
var last_spin := ""
var spin_until := 0
var guest_left := false
var locked := false
var other_locked := false
var shared := -1
var confirmed := false
var online_round := false
var waiting := false
var status_at := 0
var ring := Control.new()  # the keyboard's place, drawn over the table too
var ring_page := ""
var opened_at := 0  # when the page on show was put up
var held := false  # the press that put the page up is still down: it must not press the new page too

func screen_state() -> Dictionary:
	var poker := mode == "poker"
	var wheel := mode == "wheel"
	var key := round_id if round_id != "" else (last_spin if wheel else "")
	var row := Book.row(key) if key != "" else {}
	var done: bool = row.get("state") == "closed" and spin_until == 0
	var v := {"version": 1, "kind": "poker" if poker else ("roulette" if wheel else ""),
		"round": key, "phase": "idle", "seat": seat if poker or wheel else -1,
		"actor": -1, "seats": [], "board": [], "cards": [], "pot": 0,
		"held": 0 if done else int(row.get("stake", 0)), "available": int(Run.data.gold),
		"payout": int(row.get("back", 0)) + int(row.get("pay", 0)) if done else 0,
		"pocket": -1, "pending": waiting or spin_until != 0, "reason": note}
	if poker and game != null:
		v.phase = "settled" if done else ("playing" if game.street < 4 else "settling")
		v.actor = -1 if done else game.actor
		v.board = game.board.duplicate()
		v.cards = game.holes[seat].duplicate()
		v.pot = 0 if done else game.pot()
		for i in game.names.size():
			v.seats.append({"seat": i, "name": game.names[i], "stack": game.stacks[i], "committed": game.paid[i]})
	elif wheel:
		v.phase = "settled" if done else ("settling" if spin_until else "betting")
		v.pocket = shared if done else -1
		if spin_until:
			v.available = table.balance
	return v


func _ready() -> void:
	_stage()
	add_child(net)
	net.paired.connect(_paired)
	net.received.connect(_packet)
	net.lost.connect(_lost)
	entry.position = Vector2(798,446)
	entry.size = Vector2(414,44)
	entry.max_length = NET.CODE
	entry.placeholder_text = "Friend’s code"
	entry.add_theme_font_size_override("font_size",20)
	for part in ["normal","focus","read_only"]:  # written on the paper itself: the line under it is the page's
		entry.add_theme_stylebox_override(part,StyleBoxEmpty.new())
	entry.add_theme_color_override("font_color",P.INK)
	entry.add_theme_color_override("caret_color",P.RED)
	entry.add_theme_color_override("font_placeholder_color",P.DIM)
	add_child(entry)
	net.mail.connect(_mail)
	Online.start()
	entry.visible = Online.connected
	note = Book.opened()

## The room behind the page and the keyboard's ring over it: what the shared table (land/lantern_shared.gd) stands in too.
func _stage() -> void:
	size = Vector2(1280,720)
	var matte := ColorRect.new()
	matte.color = Color("09131a")
	matte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	matte.position = -size*2
	matte.size = size*5
	matte.show_behind_parent = true
	add_child(matte)
	var view := SubViewport.new()
	view.size = Vector2i(1280,720)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	room = load("res://scripts/lantern_room.gd").new()
	view.add_child(room)
	room.changed.connect(queue_redraw)
	var picture := TextureRect.new()
	picture.texture = view.get_texture()
	picture.size = size
	picture.show_behind_parent = true
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	feel = room.extra("lantern_feel")
	if feel:
		add_child(room.rich.veil())
		feel.join(self)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.z_index = 1
	ring.hide()
	ring.draw.connect(func():
		ring.draw_arc(Vector2.ZERO,27,0,TAU,40,Color("0d0f1a"),7,true)
		ring.draw_arc(Vector2.ZERO,27,0,TAU,40,Color("3fe0b0"),3.5,true))
	add_child(ring)

func _secret() -> String:
	return Fair.word()

func _answer() -> String:
	return Fair.word(8)

## A round left open behind us: a guest's waits for its host, one never dealt is void.
func _tidy() -> void:
	var row := Book.row(round_id) if round_id else {}
	if row.get("state","")=="offered":
		Book.close(round_id,0,"never dealt",{"owed":true})
	elif row.get("state","")=="open" and row.mode=="guest" and row.kind=="P":
		Book.wait(round_id)

func _lobby(msg := "") -> void:
	_tidy()
	if bell:
		bell.queue_free()
		bell = null
		room.get_viewport().render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if table:
		table.queue_free()
		table = null
	net.reset()
	game = null
	mode = "lobby"
	opened_at = Time.get_ticks_msec()
	held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	online_round = false
	guest_left = false
	waiting = false
	seat = 0
	seq = 0
	locked = false
	other_locked = false
	confirmed = false
	shared = -1
	last_spin = ""
	spin_until = 0
	round_id = ""
	secret = ""
	answer = ""
	my_cards = []
	beat_at = 0
	note = msg
	entry.visible = Online.connected
	entry.text = ""
	room.visitor_seat({})
	room.see(false,true)
	queue_redraw()

func back() -> void:
	queue_redraw()
	if mode=="lobby":
		depart.emit()
	elif mode=="poker" and game and game.street<4:
		note = "Finish this hand to leave. You can fold on your turn."
	elif table and table.spinning:
		note = "The stakes are locked."
	elif online_round and not confirmed and ((mode=="poker" and seq>0) or shared>=0):
		note = "Waiting for the other seat to confirm."
	else:
		_lobby()

func _open(kind: String, online: bool, code := "") -> void:
	if kind=="P" and int(Run.data.gold)<BUY:
		note = "Need 20 garlic. Maren’s first quest pays 30."
	elif kind=="R" and int(Run.data.gold)<1:
		note = "Earn garlic in Ballusbag before sitting down."
	elif online:
		if net.begin(kind,code):
			mode = "invite"
			entry.hide()
			online_round = true
			note = ""
		else:
			note = "Check the code and your connection."
	else:
		_play(kind)
	queue_redraw()

func _paired() -> void:
	seat = net.seat
	room.visitor_seat(net.gear)
	if seat==0:
		secret = _secret()
		var id := Fair.word()
		# The promise is on file before it is made: if this game stops now, the guest still gets an answer.
		if net.kind=="P" and not Book.hold(id,"P","host",0,{"secret":secret,"key":net.key,"peer":net.peer,"owed":true}):
			_lobby("The ledger could not be written. Nothing was staked.")
			return
		net.offer = {"id":id,"promise":Fair.promise(secret)}
		net.send(net.offer.merged({"op":"accepted"}),false)
	else:
		answer = _answer()
	round_id = net.offer.id if net.kind=="P" else ""
	_play(net.kind)

func _play(kind: String) -> void:
	opened_at = Time.get_ticks_msec()
	held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	entry.hide()
	note = ""
	room.see(kind=="R")
	if kind=="P":
		mode = "poker"
		game = load("res://scripts/holdem.gd").new(1,BUY,1)
		if online_round:
			game.names[0] = "Host"
			game.names[2] = "Guest"
			waiting = true
			if seat==2:
				if not Book.hold(round_id,"P","guest",BUY,{"in":2,"key":net.key,"peer":net.peer,"promise":net.offer.promise,"answer":answer}):
					_lobby("You no longer have the 20 garlic for that seat.")
					return
				net.send({"op":"seat","answer":answer})
		else:
			_deal()
	else:
		mode = "wheel"
		table = load("res://scripts/roulette.gd").new()
		table.position = Vector2(636,114)
		if Look.touch():
			# As large as the room beside the wheel lets it be, for a thumb.
			table.scale = Vector2.ONE*1.14
			table.position = Vector2(566,80)
		add_child(table)
		table.set_bank(int(Run.data.gold))
		table.leave_table.connect(back)
		table.spin_requested.connect(_spin_request)
	queue_redraw()

## Stakes this seat's chips and deals. Everything the hand follows from is in the ledger before a card is seen.
func _deal() -> void:
	var stake := int(game.stacks[0])
	if not online_round:
		round_id = Fair.word()
		secret = _secret()
		answer = "solo"
	var start := {"stacks":game.stacks.duplicate(),"dealer":game.dealer,"bb":game.bb}
	if not Book.hold(round_id,"P","host" if online_round else "solo",stake,{"secret":secret,"answer":answer,"start":start,"moves":[],"owed":online_round}):
		if online_round:
			Book.close(round_id,0,"never dealt",{"owed":true})
		_lobby("The garlic for that seat is gone from your purse.")
		return
	game.reseed(Fair.dice(secret,answer))
	game.new_hand()
	_changed()

## The round was closed by another open copy of the game, or by nobody we know: this one has no say in it any more.
func _elsewhere() -> void:
	_lobby("That round was closed in another window. Your purse is up to date.")

func _changed() -> void:
	# The ledger first, then the friend, then the picture.
	if seat==0:
		seq += 1
		var over: bool = game.street==4
		if (Book.close(round_id,int(game.stacks[0]),"settled",{"moves":game.moves})<0) if over else not Book.note(round_id,{"moves":game.moves}):
			_elsewhere()
			return
		if net.live:
			net.send(NET.snapshot(game,seq).merged({"secret":secret,"moves":game.moves} if over else {}))
	elif (Book.close(round_id,int(game.stacks[2]))<0) if game.street==4 else not Book.note(round_id,{"in":int(game.paid[2])}):
		_elsewhere()
		return
	room.play.show_hand(game,seat)
	bet = mini(game.min_raise_to(),game.max_raise_to())
	bot_at = Time.get_ticks_msec()+920
	deadline = Time.get_ticks_msec()+30000
	waiting = false
	note = ""
	queue_redraw()

func _act(action: String) -> void:
	if waiting or game.actor!=seat:
		return
	if seat==2:
		# What this may cost at most is written down before it is said.
		var most: int = game.paid[2]+(game.stacks[2] if action=="allin" else (mini(game.to_call(),game.stacks[2]) if action=="call" else (bet-game.bets[2] if action=="raise" else 0)))
		if not Book.note(round_id,{"in":most}):
			_elsewhere()
			return
		net.send({"op":"act","seq":seq,"action":action,"to":bet})
		waiting = true
	elif game.act(action,bet):
		_changed()

func _spin_request(outcome: int) -> void:
	var stake: int = table._total(table.bets)
	round_id = net.offer.id if net.live else Fair.word()
	var more := {} if net.live else {"pocket":outcome,"will":table.payout(outcome)}
	if not Book.hold(round_id,"R",("host" if seat==0 else "guest") if net.live else "solo",stake,more):
		round_id = ""
		table.cancel_spin()
		table.set_bank(int(Run.data.gold))
		note = "Your purse changed in another window. Place your bets again."
	elif net.live:
		locked = true
		lock_at = Time.get_ticks_msec()
		table.status = "Waiting for your friend to spin…"
		net.send({"op":"ready","answer":answer})
		_try_start()
	else:
		_roll(outcome)
	queue_redraw()

func _try_start() -> void:
	if seat==0 and locked and other_locked and shared<0:
		_roll(Fair.pocket(secret,answer))
		net.send({"op":"land","secret":secret})

func _roll(n: int) -> void:
	shared = n
	table.result = n
	table.status = "No more bets."
	table.queue_redraw()
	# Paid now, once, even if the client closes before the ball lands. The page says so only when it has.
	if Book.close(round_id,table.payout(n))<0:
		_elsewhere()
		return
	last_spin = round_id
	round_id = ""
	room.spin(n)
	queue_redraw()
	spin_until = Time.get_ticks_msec()+int(room.SPIN*1000)+50

## The host's last word on a hand, checked against the promise and the rules. {pay, how, said}
func _judge(row: Dictionary, p: Dictionary) -> Dictionary:
	if p.get("void") is bool and p.void:
		return {"pay":int(row.stake),"how":"returned","said":"The hand was never dealt. Your stake is back."}
	var found: Dictionary = Fair.check_hand(row,p,1)
	if found.ok and my_cards and row.id==round_id and found.game.holes[2]!=my_cards:
		found = {"ok":false,"why":"The cards you were dealt are not the ones promised."}
	if not found.ok:
		return {"pay":int(row.stake),"how":"refused","said":found.why+" Your stake is back."}
	return {"pay":int(found.stacks[2]),"how":"settled","said":"" if found.fair else "Checked: cards and pots. The villagers’ choices could not be.","game":found.game}

## About a hand of an earlier visit: its guest asks how it ended, its host answers.
func _mail(from: Dictionary, p: Dictionary) -> void:
	if not Fair.is_hex(p.get("id"),32):
		return
	var row := Book.row(p.id)
	if row.is_empty() or row.kind!="P" or row.get("key","")!=from.key:
		return
	match p.op:
		"claim":
			if row.mode=="host" and row.state=="closed" and row.has("secret"):
				net.post(from.peer,from.key,{"op":"final","id":row.id,"void":int(row.stake)==0,"secret":row.secret,"moves":row.get("moves",[])})
		"final":
			if row.mode=="guest" and row.state!="closed" and row.id!=round_id:
				var end := _judge(row,p)
				var gave: int = end.pay-int(row.back)
				if Book.close(row.id,end.pay,end.how)>=0 and mode=="lobby":
					note = end.said if end.how!="settled" else "Your friend’s hand is settled: %d staked, %d returned." % [row.stake,end.pay]
			net.post(from.peer,from.key,{"op":"heard","id":row.id})
		"heard":
			if row.mode=="host":
				Book.heard(row.id)
	queue_redraw()

## In the lobby: rounds that nobody plays any more are closed, and old hosts are asked for what they owe.
func _look_back() -> void:
	var said := Book.recover()
	if said:
		note = said
	net.letters = Book.rows(func(r): return r.kind=="P" and r.has("key") and (r.state=="waiting" or (r.mode=="host" and r.get("owed",false))))
	if mode=="lobby" and Online.connected:
		for r in net.letters:
			if r.state=="waiting":
				net.post(r.peer,r.key,{"op":"claim","id":r.id})
	queue_redraw()

func _packet(p: Dictionary) -> void:
	if mode=="poker":
		if seat==0 and seq==0 and p.op=="seat" and Fair.is_hex(p.get("answer"),16):
			answer = p.answer
			_deal()
			return
		if not NET._num(p.get("seq"),1,500):
			return
		if seat==2 and p.op=="cards" and p.seq>seq and (seq==0 or game.street!=4):
			if NET._num(p.get("street"),4,4):
				# Nothing is paid on the host's word alone: the promise is opened and the hand played again.
				var end := _judge(Book.row(round_id).merged({"id":round_id}),p)
				if end.how=="refused" or not NET.apply(game,p) or game.stacks!=end.game.stacks:
					Book.close(round_id,BUY,"refused")
					_lobby(end.said if end.how=="refused" else "The host’s account did not add up. Your stake is back.")
					return
				seq = int(p.seq)
				game.order = end.game.order
				game.awards = end.game.awards
				_changed()
				if mode=="poker":
					note = end.said
					net.send({"op":"done","seq":seq})
					confirmed = true
			elif NET.apply(game,p):
				seq = int(p.seq)
				if my_cards.is_empty():
					my_cards = game.holes[2].duplicate()
				_changed()
		elif seat==0 and p.seq==seq:
			if p.op=="act" and game.actor==2 and p.get("action") in ["fold","check","call","raise","allin"] and NET._num(p.get("to"),0,BUY):
				if game.act(p.action,int(p.to)):
					_changed()
			elif p.op=="done" and game.street==4:
				confirmed = true
				Book.heard(round_id)
	elif mode=="wheel":
		if p.op=="ready" and not other_locked and (seat==2 or Fair.is_hex(p.get("answer"),16)):
			other_locked = true
			if seat==0:
				answer = p.answer
			_try_start()
		elif seat==2 and locked and shared<0 and p.op=="land" and Fair.is_hex(p.get("secret"),32):
			if Fair.promise(p.secret)!=net.offer.promise:
				_lobby_back("The host’s ball was not the one promised. Your stake is back.")
				return
			_roll(Fair.pocket(p.secret,answer))
			net.send({"op":"done"})
			confirmed = true
		elif seat==0 and p.op=="done" and shared>=0:
			confirmed = true
	queue_redraw()

func _lost() -> void:
	if mode=="poker" and seat==0 and seq>0 and game.street<4:
		# An empty chair cannot spend more chips or void everyone else's pot.
		net.reset()
		guest_left = true
		confirmed = true
		game.names[2] = "Away"
		note = "Guest left. Their seat will fold on its next decision."
		queue_redraw()
		return
	if (mode=="poker" and seq>0 and game.street==4) or (mode=="wheel" and shared>=0):
		net.reset()
		confirmed = true
		queue_redraw()
		return
	if mode=="poker" and seat==2:
		var paid: int = Book.row(round_id).get("in",0)
		_lobby("The host went quiet. Your %d in the pot waits until you are both here again." % paid)
	elif mode=="poker":
		_lobby("Seat closed. Nothing was staked.")
	else:
		_lobby_back("Seat closed. Your garlic is back.")

## Leaves the wheel with whatever was locked on it given back.
func _lobby_back(msg: String) -> void:
	if round_id:
		Book.close(round_id,table._total(table.bets),"returned")
	if table and table.spinning:
		table.cancel_spin()
	_lobby(msg)

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		held = false
	if ring.visible and ring_page!=page():
		ring.hide()
	if now>=beat_at:
		beat_at = now+BEAT
		if round_id.is_empty():
			if mode=="lobby":
				_look_back()
		elif not (mode=="poker" and game.street==4) and not Book.note(round_id):
			_elsewhere()
			return
	if mode=="lobby" and entry.visible!=Online.connected:
		entry.visible = Online.connected
		queue_redraw()
	if mode=="wheel" and locked and shared<0 and now-lock_at>60000:
		_lost()
		return
	if mode=="wheel" and spin_until and room.spin_time<=0 and now>=spin_until:
		spin_until = 0
		table.settle()
		note = ""
		if online_round:
			table.mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()
	if mode=="poker" and seat==0 and game.actor>=0:
		if game.actor!=0 and (not net.live or game.actor!=2):
			if now>=bot_at:
				if game.actor==2 and guest_left:
					if game.act("fold"):
						_changed()
				elif game.ai_turn():
					_changed()
		elif net.live and now>=deadline:
			game.act("fold" if game.to_call() else "check")
			_changed()
	if online_round and now>=status_at:
		status_at = now+500
		queue_redraw()

func _click(id: String) -> void:
	actions.clear()
	match id:
		"back": back()
		"bell":
			if mode!="lobby":
				return
			mode = "bell"
			entry.hide()
			ring.hide()
			room.get_viewport().render_target_update_mode = SubViewport.UPDATE_DISABLED
			bell = load("res://scripts/false_bell.gd").new()
			bell.finished.connect(_lobby)
			add_child(bell)
		"solo","wheel","host","hostwheel": _open("P" if id in ["solo","host"] else "R",id.begins_with("host"))
		"join":
			var code := entry.text.strip_edges().to_lower()
			if code.length()==NET.CODE and code[9] in ["p","r"]:
				_open(code[9].to_upper(),true,code.left(9)+code[9].to_upper()+code.substr(10))
			else:
				note = "That code is from an older build. Both need this one." if code.length()==16 else "Enter the %d-character invite code." % NET.CODE
		"again":
			_lobby()
			_open("P",false)
		"copy":
			DisplayServer.clipboard_set(net.invite)
			note = "Code copied."
		"fold","call","check","raise","allin": _act(id)
		"view": room.lean(not room.leaning())
		"half","pot": bet = clampi(game._price+roundi((game.pot()+game.to_call())*(0.5 if id=="half" else 1.0)),game.min_raise_to(),game.max_raise_to())
		"minus": bet = maxi(game.min_raise_to(),bet-1)
		"plus": bet = mini(game.max_raise_to(),bet+1)
		"next":
			if mode=="poker" and game.street==4 and not online_round and game.stacks[0]>0 and game.stacks.count(0)<3:
				_deal()
	queue_redraw()

## What can be pressed now, for the pad (desk_spots.gd) and the arrow keys, in the window's own points. The first is where
## either starts: the game to play, the call, the next hand, the chip in hand. `fine` adds the mat's edges and corners.
func spots(fine := false) -> Array:
	if bell:
		return bell.spots()
	var out: Array = []
	for id in ["solo","copy","next","call","check"]:
		if actions.has(id):
			out.append(actions[id].get_center())
	if table and table.mouse_filter!=Control.MOUSE_FILTER_IGNORE:
		for p: Vector2 in table.spots(fine):
			out.append(table.position+p*table.scale)
	for id in actions:
		var at: Vector2 = actions[id].get_center()
		if id!="back" and not at in out:
			out.append(at)
	if entry.visible:
		out.append(entry.position+entry.size/2)
	if actions.has("back"):
		out.append(actions.back.get_center())
	return out.map(func(p: Vector2) -> Vector2: return get_global_transform()*p)

func page() -> String:
	return mode+("/end" if mode=="poker" and game and game.street==4 else "")

## The keyboard alone: the arrows move the ring (with Shift also to the mat's edges and corners), Enter, E or Space press
## what it is on. A code being typed keeps its letters and the arrows along it.
func key(event: InputEventKey) -> bool:
	if bell:
		return false
	if event.device==Look.PAD_DEVICE:
		return false
	var typing := entry.visible and entry.has_focus()
	if WAYS.has(event.keycode) and not (typing and event.keycode in [KEY_LEFT,KEY_RIGHT]):
		entry.release_focus()
		var all := spots(event.shift_pressed)
		if all.is_empty():
			return true
		var here: Vector2 = get_global_transform()*ring.position
		_ring_to(Spots.next(all,here,WAYS[event.keycode]) if ring.visible and ring_page==page() else all[0])
		return true
	if event.echo or event.keycode not in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
		return false
	if typing:
		if event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			_click("join")
			return true
		return false
	if ring.visible and ring_page==page():
		_at(ring.position)
	return true

func _ring_to(global: Vector2) -> void:
	ring_page = page()
	ring.position = get_global_transform().affine_inverse()*global
	ring.show()
	if table:
		table.point((ring.position-table.position)/table.scale)

func _at(p: Vector2) -> void:
	if table and table.mouse_filter!=Control.MOUSE_FILTER_IGNORE and table.get_rect().has_point(p):
		table._press((p-table.position)/table.scale)
		return
	if entry.visible and entry.get_rect().has_point(p):
		entry.grab_focus()
		return
	for id in actions:
		if actions[id].has_point(p):
			_click(id)
			return

## A tap comes twice, as a touch and as the mouse the engine makes from it. The second must not land on the page the
## first one opened: it laid a chip on the mat that nobody had put there.
## Only the press that opened the page is refused (a quick second click counts); a thumb also gets 0.3 s, its mouse copy comes late.
func _fresh() -> bool:
	return held or (Look.touch() and Time.get_ticks_msec()-opened_at<300)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and ring.visible:
		ring.hide()
	if event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_RIGHT) and mode!="wheel" and not hover:
			room.turn(event.relative)
		var key := ""
		for id in actions:
			if actions[id].has_point(event.position):
				key = id
		if key!=hover:
			hover = key
			queue_redraw()
	if event is InputEventMouseButton and event.pressed and mode!="wheel" and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		room.zoom(-0.12 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.12)
		accept_event()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not _fresh():
		for id in actions:
			if actions[id].has_point(event.position):
				_click(id)
				accept_event()
				break

func _btn(id: String,x,y,w,s: String,primary := false,enabled := true) -> void:
	var r := Rect2(x,y,w,46)
	if enabled:
		actions[id] = r.grow(5 if Look.touch() else 0)
	P.brush(self,r,s,primary,enabled and hover==id,enabled)

## A move at the table. Its square is what is pressed, so a thumb has all of the seal.
func _seal(id: String,at: Vector2,r: float,rows: Array,tint := P.NAVY,enabled := true) -> void:
	if enabled:
		actions[id] = Rect2(at-Vector2(r,r),Vector2(r,r)*2)
	P.seal(self,at,r,rows,tint,enabled and hover==id,enabled)

func _draw() -> void:
	if bell:
		return
	actions.clear()
	InkUi.stroke(self,Rect2(18,10,330,54),P.INK,6,1.0,"house ")
	P.say(self,"Lantern House",Vector2(48,48),30,P.PAPER)
	InkUi.slip(self,Rect2(430,14,420,44),3)
	P.say(self,"No-limit Texas hold’em" if mode=="poker" else ("Single-zero roulette" if mode=="wheel" else "The heir’s seat"),Vector2(640,43),20,P.INK,true)
	InkUi.stroke(self,Rect2(872,12,220,50),P.CLOTH,2,1.0,"house ")
	InkUi.mark(self,Vector2(912,37),0.55,"pouch",P.BRASS)
	P.say(self,"%d garlic" % int(table.balance if table and spin_until else Run.data.gold),Vector2(936,44),22,P.COUNT)
	_btn("back",1112,14,150,"Leave" if mode=="lobby" else "Tables")
	match mode:
		"lobby": _draw_lobby()
		"invite":
			P.sheet(self,Rect2(730,150,510,356))
			P.say(self,"Hold’em, 20 garlic" if net.kind=="P" else "Roulette, from 1 garlic",Vector2(985,212),30,P.INK,true)
			P.say(self,"Joining…" if net.seat else "Share this code with one friend",Vector2(985,256),20,P.INK,true)
			InkUi.stroke(self,Rect2(752,282,466,56),P.INK,3,1.0,"house ")
			P.say(self,net.invite,Vector2(983,319),24,P.COUNT,true,420)
			if not net.seat:
				_btn("copy",837,366,296,"Copy invite",true)
			P.say(self,"One round per invite. Trusted friends only: the host deals.",Vector2(985,449),17,P.DIM,true)
			P.say(self,"Your friend’s game is another build. Both need this one." if net.old_friend else "Whoever has this code can read the table. Send it privately.",Vector2(985,476),17,P.RUST if net.old_friend else P.DIM,true)
		"poker": _draw_poker()
		"wheel":
			var text := "Single zero   •   Select a chip, then a bet"
			if online_round:
				text = "Your friend is ready. Place bets and spin." if other_locked and not locked else "Both players must press SPIN."
			if spin_until:
				text = "No more bets"
			if shared>=0 and not spin_until:
				text = "Landed on %d" % shared + ("   •   Invite again to replay" if online_round else "")
			var wide: float = table.position.x-68 if table else 570.0
			InkUi.slip(self,Rect2(34,612,wide,58))
			P.say(self,text,Vector2(34+wide/2,649),22,P.INK,true,wide-30)
	if note:
		InkUi.slip(self,Rect2(262,63,756,38),9)
		P.say(self,note,Vector2(640,88),18,P.RUST,true,730)

func _draw_lobby() -> void:
	P.sheet(self,Rect2(767,112,476,546))
	P.say(self,"Choose your table",Vector2(798,170),36,P.INK,false,412)
	P.say(self,"Stakes come from your saved garlic.",Vector2(798,202),18,P.DIM)
	_btn("solo",798,222,414,"Hold’em  •  20 garlic  •  blinds 1 and 2",true)
	_btn("wheel",798,280,414,"Roulette  •  from 1 garlic")
	InkUi.rule(self,Vector2(798,348),414,0.6)
	P.say(self,"Play with a friend",Vector2(798,382),22)
	if Online.connected:
		_btn("host",798,394,200,"Host Hold’em")
		_btn("hostwheel",1012,394,200,"Host roulette")
		InkUi.rule(self,Vector2(798,490),414,0.8)  # what the code is written on
		_btn("join",798,502,414,"Join   •   P stakes 20, R from 1",true)
		P.say(self,"One round per code. Send it only to that friend.",Vector2(798,584),17)
		P.say(self,"Trusted friends only: the host deals and could look.",Vector2(798,613),17,P.DIM)
	else:
		P.say(self,"Connecting to relay…" if Online.enabled else "Offline playtest",Vector2(798,430),20)
		P.say(self,"Choose Online in the village to turn it on." if OS.has_feature("web") else "Open Online.cmd to play with a friend.",Vector2(798,466),17,P.DIM)
		P.say(self,"Trusted friends only: the host deals.",Vector2(798,498),17,P.DIM)
	_btn("bell",44,576,380,"The False Bell  •  free raid practice")
	InkUi.slip(self,Rect2(40,646,500,36),5)
	P.say(self,"Drag to look around" if Look.touch() else "Drag to look around, wheel to lean in    •    %s to return" % Look.key("ESC").capitalize(),Vector2(56,670),17,P.INK,false,470)

## How long the one who acts still has, online.
func _clock(at: Vector2) -> void:
	if net.live and game.actor>=0:
		InkUi.progress(self,at,13,clampf((deadline-Time.get_ticks_msec())/30000.0,0,1))

func _dealer(at: Vector2) -> void:
	InkUi.seal(self,at,13,"",false,P.BRASS)
	P.say(self,"D",at+Vector2(0,6),16,P.INK,true)

func _won(at: Vector2) -> void:
	InkUi.seal(self,at,25,"",false,P.RED)
	P.say(self,"won",at+Vector2(0,5),16,P.PAPER,true)

## What a seat is doing, in a line.
func _doing(i: int,done: bool) -> String:
	if game.folded[i]:
		return "Folded"
	if done:
		return "In pot %d" % game.paid[i]
	if game.stacks[i]==0 and i!=game.actor:
		return "All in   •   %d" % game.paid[i]
	return "Bet %d   •   in pot %d" % [game.bets[i],game.paid[i]]

## Where the slip of the one at place j (1 to 3) lies: beside their head.
func slip_at(j: int) -> Vector2:
	if feel:
		return ([Vector2(984,352),Vector2(692,84),Vector2(24,262)] if room.leaning() else [Vector2(984,150),Vector2(840,76),Vector2(56,118)])[j-1]
	return [Vector2(994,207),Vector2(692,108),Vector2(30,207)][j-1]

func _draw_poker() -> void:
	if seq==0:
		InkUi.slip(self,Rect2(480,380,320,52),3)
		P.say(self,"Waiting for deal…",Vector2(640,414),24,P.INK,true)
		return
	var done: bool = game.street==4
	var mine: bool = game.actor==seat and not waiting
	_btn("view",1112,72,150,"Sit back" if room.leaning() else "Lean in")
	for j in [1,2,3]:  # the others: a slip of paper each
		var i: int = (seat+j)%4
		var at := slip_at(j)
		var active: bool = i==game.actor
		InkUi.slip(self,Rect2(at,Vector2(256,66)),j)
		var ink := P.DIM if game.folded[i] else P.INK
		var wide := P.say(self,game.names[i],at+Vector2(16,28),20,ink)
		if game.dealer==i:
			_dealer(at+Vector2(36+wide,22))
		P.say_left_of(self,"%d garlic" % game.stacks[i],at+Vector2(240,28),20,ink)
		if active:  # whose turn: brush ink across the foot, and a word
			InkUi.stroke(self,Rect2(at+Vector2(10,36),Vector2(198 if net.live else 236,26)),P.RED,j,1.0,"house ")
			P.say(self,"Thinking   •   bet %d" % game.bets[i],at+Vector2(22,55),16,P.PAPER)
			_clock(at+Vector2(230,48))
		else:
			P.say(self,_doing(i,done),at+Vector2(16,53),16,P.DIM)
		if done and game.awards[i]>0:
			_won(at+Vector2(254,-10))
		if done and game.showdown and not game.folded[i] and room.play.shown(j):
			for k in 2:
				P.card(self,at+(Vector2(k*43-94,8) if feel and j==2 else Vector2(87+k*43,70)),game.holes[i][k],39)
	# What is this player's own lies on cloth: stack, bet, cards and what they make.
	InkUi.cloth(self,Rect2(40,514,372,192),true)
	var w0 := P.say(self,"You",Vector2(62,560),22,P.PAPER)
	if game.dealer==seat:
		_dealer(Vector2(84+w0,553))
	P.say(self,"%d garlic" % game.stacks[seat],Vector2(62,594),24,P.COUNT)
	P.say(self,_doing(seat,done),Vector2(62,624),17,P.PAPER,false,166)
	if mine:
		InkUi.stroke(self,Rect2(54,638,150,34),P.JADE,2,1.0,"house ")
		P.say(self,"Your turn",Vector2(124,661),18,P.INK,true)
	if done and game.awards[seat]>0:
		_won(Vector2(84,662))
	for i in 2:
		P.card(self,Vector2(238+i*78,540),game.holes[seat][i],72)
	P.say(self,"Folded" if game.folded[seat] else (game.hand_name(game.holes[seat]+game.board) if game.board.size()>=3 else "Your cards"),Vector2(313,674),20,P.PAPER,true,160)
	InkUi.slip(self,Rect2(456,514,344,90),4)
	for i in 5:
		P.card(self,Vector2(466+i*66,520),game.board[i] if i<game.board.size() else -1,58)
	InkUi.slip(self,Rect2(816,514,434,90),6)
	var pot: int = game.paid[0]+game.paid[1]+game.paid[2]+game.paid[3]
	if done:  # what nobody called went back to its owner: it was not won
		var put: Array = game.paid.duplicate()
		put.sort()
		pot -= put[3]-put[2]
	P.say(self,"%s   %d" % ["Paid out" if done else "Pot",pot],Vector2(838,556),30)
	P.say(self,"%s   •   blinds 1 and 2" % STREETS[game.street],Vector2(838,586),16,P.DIM)
	var owe: int = mini(game.to_call(),game.stacks[seat]) if mine else 0
	if mine:
		P.say_left_of(self,"%d to call" % owe if owe else "Nothing to call",Vector2(1186 if net.live else 1230,556),22,P.RUST if owe else P.DEEP)
		_clock(Vector2(1218,549))
	InkUi.slip(self,Rect2(456,608,794,28),8)
	P.say(self,(game.result if done else str(game.log.back()))+("" if done or mine else "   •   waiting for the table"),Vector2(853,628),18,P.INK,true,770)
	if done:
		if not online_round and game.stacks[0]>0 and game.stacks.count(0)<3:
			_btn("next",690,652,326,"Deal next hand",true)
		elif not online_round and int(Run.data.gold)>=BUY:
			_btn("again",690,652,326,"New table   •   20 garlic",true)
		else:
			InkUi.slip(self,Rect2(640,654,426,40),2)
			P.say(self,"Return to Tables to play another round.",Vector2(853,680),18,P.INK,true)
	elif mine:
		var call_size: int = mini(game.stacks[seat],game.to_call())
		_seal("fold",Vector2(506,677),37,["Fold"])
		_seal("call" if call_size else "check",Vector2(606,677),37,(["All in","to call",str(call_size)] if call_size==game.stacks[seat] else ["Call",str(call_size)]) if call_size else ["Check"],P.RED)
		if game.can_raise():
			if game.min_raise_to()<=game.max_raise_to():
				_sign("minus",Vector2(706,677),bet>game.min_raise_to())
				_seal("raise",Vector2(782,677),37,["Raise to" if game._price else "Bet",str(bet)])
				_sign("plus",Vector2(858,677),bet<game.max_raise_to())
				_seal("half",Vector2(944,677),31,["½ pot"])
				_seal("pot",Vector2(1020,677),31,["Pot"])
			_seal("allin",Vector2(1204,677),37,["All in",str(game.stacks[seat])],P.CLOTH)

func _sign(id: String,at: Vector2,enabled: bool) -> void:
	if enabled:
		actions[id] = Rect2(at-Vector2(29,29),Vector2(58,58))
	InkUi.seal(self,at,26,id,enabled and hover==id,P.NAVY,1.0 if enabled else 0.4)

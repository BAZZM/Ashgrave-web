extends Control

signal depart
const HONEY := Color("f5cf82")
const WHITE := Color("fff5dc")
const MINT := Color("82e1cf")
const SOFT := Color("aec3c6")
const PANEL := Color("0c1925ee")
const RIM := Color("957544")
const BUY := 20
const STREETS := ["PREFLOP","FLOP","TURN","RIVER","SETTLED"]
const Look := preload("res://scripts/look.gd")
const Spots := preload("res://scripts/desk_spots.gd")
const WAYS := {KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}
const NET := preload("res://scripts/lantern_net.gd")
var room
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
var reserve := 0
var seq := 0
var bet := 0
var deadline := 0
var bot_at := 0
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

func _ready() -> void:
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
	var picture := TextureRect.new()
	picture.texture = view.get_texture()
	picture.size = size
	picture.show_behind_parent = true
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	add_child(net)
	net.paired.connect(_paired)
	net.received.connect(_packet)
	net.lost.connect(_lost)
	entry.position = Vector2(798,446)
	entry.size = Vector2(414,44)
	entry.max_length = 16
	entry.placeholder_text = "Friend’s code"
	entry.add_theme_font_size_override("font_size",21)
	add_child(entry)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.z_index = 1
	ring.hide()
	ring.draw.connect(func():
		ring.draw_arc(Vector2.ZERO,27,0,TAU,40,Color("0d0f1a"),7,true)
		ring.draw_arc(Vector2.ZERO,27,0,TAU,40,Color("3fe0b0"),3.5,true))
	add_child(ring)
	Online.start()
	entry.visible = Online.connected

func _wallet(amount: int) -> void:
	if int(Run.data.gold)!=amount:
		Run.data.gold = amount
		Run.save()

func _lobby(msg := "") -> void:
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
	spin_until = 0
	note = msg
	entry.visible = Online.connected
	entry.text = ""
	room.visitor_seat({})
	room.see(false)
	queue_redraw()

func back() -> void:
	queue_redraw()
	if mode=="lobby":
		depart.emit()
	elif mode=="poker" and game and game.street<4:
		note = "Finish this hand to leave. You can fold on your turn."
	elif table and table.spinning:
		note = "The stakes are locked."
	elif online_round and not confirmed and (mode=="poker" or shared>=0):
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
	_play(net.kind)

func _play(kind: String) -> void:
	opened_at = Time.get_ticks_msec()
	held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	entry.hide()
	note = ""
	room.see(kind=="R")
	if kind=="P":
		mode = "poker"
		reserve = int(Run.data.gold)-BUY
		game = load("res://scripts/holdem.gd").new(0,BUY,1)
		if online_round:
			game.names[0] = "Host"
			game.names[2] = "Guest"
		if seat==0:
			game.new_hand()
			_changed()
		else:
			waiting = true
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

func _changed() -> void:
	if seat==0:
		seq += 1
		if net.live:
			net.send(NET.snapshot(game,seq))
	_wallet(reserve+int(game.stacks[seat]))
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
		net.send({"op":"act","seq":seq,"action":action,"to":bet})
		waiting = true
	elif game.act(action,bet):
		_changed()

func _spin_request(outcome: int) -> void:
	if net.live:
		locked = true
		lock_at = Time.get_ticks_msec()
		table.status = "Waiting for your friend to spin…"
		net.send({"op":"ready"})
		_try_start()
	else:
		_roll(outcome)
	queue_redraw()

func _try_start() -> void:
	if seat==0 and locked and other_locked and shared<0:
		var n := randi_range(0,36)
		net.send({"op":"land","pocket":n})
		_roll(n)

func _roll(n: int) -> void:
	shared = n
	table.result = n
	table.status = "No more bets."
	table.queue_redraw()
	# Save the final purse once, including wins, even if the client closes
	# before the animation finishes. Conceal the result until the ball lands.
	_wallet(table.balance + table.payout(n))
	room.spin(n)
	queue_redraw()
	spin_until = Time.get_ticks_msec()+3450

func _packet(p: Dictionary) -> void:
	if mode=="poker":
		if not NET._num(p.get("seq"),1,500):
			return
		if seat==2 and p.op=="cards" and p.seq>seq and (seq==0 or game.street!=4) and NET.apply(game,p):
			seq = int(p.seq)
			_changed()
			if game.street==4:
				net.send({"op":"done","seq":seq})
				confirmed = true
		elif seat==0 and p.seq==seq:
			if p.op=="act" and game.actor==2 and p.get("action") in ["fold","check","call","raise","allin"] and NET._num(p.get("to"),0,BUY):
				if game.act(p.action,int(p.to)):
					_changed()
			elif p.op=="done" and game.street==4:
				confirmed = true
	elif mode=="wheel":
		if p.op=="ready":
			other_locked = true
			_try_start()
		elif seat==2 and locked and shared<0 and p.op=="land" and NET._num(p.get("pocket"),0,36):
			_roll(int(p.pocket))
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
	if table and table.spinning:
		table.cancel_spin()
	_lobby("Seat closed. Uncommitted garlic kept.")

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		held = false
	if ring.visible and ring_page!=page():
		ring.hide()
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
			if code.length()==16 and code[9] in ["p","r"]:
				_open(code[9].to_upper(),true,code.left(9)+code[9].to_upper()+code.right(6))
			else:
				note = "Enter the 16-character invite code."
		"copy":
			DisplayServer.clipboard_set(net.invite)
			note = "Code copied."
		"fold","call","check","raise","allin": _act(id)
		"minus": bet = maxi(game.min_raise_to(),bet-1)
		"plus": bet = mini(game.max_raise_to(),bet+1)
		"next":
			if game.new_hand():
				_changed()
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
	if table and table.get_rect().has_point(p):
		if table.mouse_filter!=Control.MOUSE_FILTER_IGNORE:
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
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT and mode!="wheel" and not hover:
			room.orbit = clampf(room.orbit-event.relative.x*0.005,-0.85,0.85)
			room._view()
		var key := ""
		for id in actions:
			if actions[id].has_point(event.position):
				key = id
		if key!=hover:
			hover = key
			queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not _fresh():
		for id in actions:
			if actions[id].has_point(event.position):
				_click(id)
				accept_event()
				break

func _txt(x: float,y: float,s: String,px := 19,col := WHITE,w := 0) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER if w else HORIZONTAL_ALIGNMENT_LEFT,w if w else -1,px,col)

func _panel(x,y,w,h,bg := PANEL,rim := RIM) -> void:
	var r := Rect2(x,y,w,h)
	draw_rect(r,bg)
	draw_rect(r,rim,false,1.5)

func _btn(id: String,x,y,w,s: String,primary := false,enabled := true) -> void:
	if enabled:
		actions[id] = Rect2(x,y,w,44).grow(5 if Look.touch() else 0)
	var hot := enabled and hover==id
	var fill := Color("19605d") if primary else Color("182d3a")
	_panel(x,y,w,44,fill.lightened(0.15) if hot else fill,MINT if primary else RIM)
	_txt(x,y+29,s,18,WHITE if enabled else Color("778888"),w)

func _draw() -> void:
	if bell:
		return
	actions.clear()
	draw_rect(Rect2(0,0,1280,72),PANEL)
	draw_line(Vector2(0,72),Vector2(1280,72),RIM,2)
	_txt(30,32,"L A N T E R N   H O U S E",22,HONEY)
	_txt(30,56,"BALLUSBAG    /    NIGHT TABLES",16,SOFT)
	_txt(350,45,"NO-LIMIT TEXAS HOLD’EM" if mode=="poker" else ("SINGLE ZERO   /   ROULETTE" if mode=="wheel" else "THE HEIR’S SEAT"),20,WHITE,540)
	_txt(932,45,"%d  garlic" % int(table.balance if table and spin_until else Run.data.gold),21,HONEY,167)
	_btn("back",1115,14,142,"Leave" if mode=="lobby" else "Tables")
	match mode:
		"lobby": _draw_lobby()
		"invite":
			_panel(730,160,510,340)
			_txt(730,218,"HOLD’EM   /   20 GARLIC" if net.kind=="P" else "ROULETTE   /   FROM 1 GARLIC",23,HONEY,510)
			_txt(730,269,"Joining…" if net.seat else "Share this code with one friend",20,WHITE,510)
			_txt(730,333,net.invite,35,MINT,510)
			if not net.seat:
				_btn("copy",837,377,296,"Copy invite",true)
			_txt(730,460,"One round per invite   •   Trusted friends only",17,SOFT,510)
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
			_panel(34,610,wide,65)
			_txt(34,650,text,21 if wide>520 else 19,HONEY,wide)
	if note:
		_panel(262,79,756,38)
		_txt(262,105,note,18,HONEY,756)

func _draw_lobby() -> void:
	_panel(767,123,476,526)
	_txt(798,167,"Choose your table",29,HONEY)
	_txt(798,201,"Stakes come from your saved garlic.",18,WHITE)
	_btn("solo",798,225,414,"Hold’em    /    20 garlic    /    1–2 blinds",true)
	_btn("wheel",798,281,414,"Roulette    /    from 1 garlic")
	draw_line(Vector2(798,352),Vector2(1212,352),RIM)
	_txt(798,387,"PLAY WITH A FRIEND",18,MINT)
	if Online.connected:
		_btn("host",798,397,200,"Host Hold’em")
		_btn("hostwheel",1012,397,200,"Host roulette")
		_btn("join",798,501,414,"Join  •  P stakes 20   /   R from 1",true)
		_txt(798,578,"One round per code. Host deals. Traffic is public.",17,WHITE)
		_txt(798,607,"Public relay. Trusted friends only.",17,SOFT)
	else:
		_txt(798,439,"Connecting to relay…" if Online.enabled else "Offline playtest",21,WHITE)
		_txt(798,485,"Choose Online in the village to turn it on." if OS.has_feature("web") else "Open Online.cmd to play with a friend.",17,SOFT)
		_txt(798,526,"The host deals. Use trusted friends only.",17,SOFT)
	_btn("bell",44,574,365,"The False Bell   /   Free raid practice",true)
	_txt(32,681,"Drag to look around" if Look.touch() else "Drag to look around    •    %s to return" % Look.key("ESC").capitalize(),17,WHITE)

func _card(x,y,id: int,w := 58) -> void:
	var h := w*1.33
	if id<0:
		_panel(x,y,w,h,Color("0a1b2499"))
		return
	_panel(x,y,w,h,WHITE,Color("cbab71"))
	var suit := floori(id/13.0)
	var ink := Color("bf243f") if suit in [1,2] else Color("182837")
	_txt(x,y+w*0.55,["2","3","4","5","6","7","8","9","10","J","Q","K","A"][id%13],int(w*0.47),ink,w)
	_suit(suit,Vector2(x+w*0.5,y+w*0.93),w*0.2,ink)

## A suit as a shape: the web build's font has no card signs, and showed boxes of numbers.
func _suit(suit: int,at: Vector2,r: float,ink: Color) -> void:
	match suit:
		0:
			for p in [Vector2(0,-0.55),Vector2(-0.6,0.25),Vector2(0.6,0.25)]:
				draw_circle(at+p*r,r*0.52,ink,true,-1,true)
		1:
			draw_colored_polygon(PackedVector2Array([at+Vector2(0,-1.15)*r,at+Vector2(0.85,0)*r,at+Vector2(0,1.15)*r,at+Vector2(-0.85,0)*r]),ink)
			return
		2,3:
			var up := 1.0 if suit==2 else -1.0
			for side in [-1,1]:
				draw_circle(at+Vector2(0.47*side,-0.38*up)*r,r*0.54,ink,true,-1,true)
			draw_colored_polygon(PackedVector2Array([at+Vector2(-0.95,-0.12*up)*r,at+Vector2(0.95,-0.12*up)*r,at+Vector2(0,1.12*up)*r]),ink)
			if suit==2:
				return
	draw_colored_polygon(PackedVector2Array([at+Vector2(0,0.1)*r,at+Vector2(0.4,1.2)*r,at+Vector2(-0.4,1.2)*r]),ink)

func _draw_poker() -> void:
	if seq==0:
		_txt(0,410,"Waiting for deal…",24,WHITE,1280)
		return
	var done: bool = game.street==4
	for j in 4:
		var i := (seat+j)%4
		var x: int = [29,994,702,30][j]
		var y: int = [532,207,132,207][j]
		var active: bool = i==game.actor
		_panel(x,y,256,66,PANEL,MINT if active else RIM)
		var marker := "  • D" if game.dealer==i else ""
		var nameplate: String = "You" if i==seat else game.names[i]
		_txt(x+13,y+26,"%s%s    %d garlic" % [nameplate,marker,game.stacks[i]],19,MINT if active else WHITE)
		var detail := "Folded" if game.folded[i] else "In pot   %d" % game.paid[i]
		if active:
			detail += "    •    Acting"
			if net.live:
				detail += "  %ds" % maxi(0,ceili((deadline-Time.get_ticks_msec())/1000.0))
		_txt(x+13,y+51,detail,16,SOFT)
		if j and done and game.showdown and not game.folded[i]:
			for k in 2:
				_card(x+87+k*43,y+68,game.holes[i][k],39)
	_panel(465,366,350,144)  # under the chin of whoever sits opposite
	_txt(465,401,"%s     /     POT  %d" % [STREETS[game.street],game.pot()],20,HONEY,350)
	for i in 5:
		_card(481+i*65,415,game.board[i] if i<game.board.size() else -1)
	for i in 2:
		_card(304+i*64,519,game.holes[seat][i])
	if game.board.size()>=3:
		_panel(441,550,264,45)
		_txt(441,580,game.hand_name(game.holes[seat]+game.board),20,HONEY,264)
	draw_rect(Rect2(0,610,1280,110),PANEL)
	_txt(15,639,game.result if done else str(game.log.back()),18,WHITE,1250)
	if done:
		if not online_round and game.stacks[0]>0 and game.stacks.count(0)<3:
			_btn("next",486,656,308,"Deal next hand",true)
		else:
			_txt(0,684,"Return to Tables to play another round.",19,MINT,1280)
	elif game.actor==seat and not waiting:
		var call_size: int = mini(game.stacks[seat],game.to_call())
		_btn("fold",39,656,149,"Fold")
		_btn("call" if call_size else "check",200,656,224,"Call %d" % call_size if call_size else "Check",true)
		if game.can_raise():
			if game.min_raise_to()<=game.max_raise_to():
				_btn("minus",479,656,60,"−",false,bet>game.min_raise_to())
				_btn("raise",549,656,214,"Raise to %d" % bet,true)
				_btn("plus",773,656,60,"+",false,bet<game.max_raise_to())
			_btn("allin",986,656,252,"All in   /   %d" % game.stacks[seat])
	else:
		_txt(0,685,"Waiting for the table…",19,SOFT,1280)

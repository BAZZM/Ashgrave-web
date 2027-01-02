extends SceneTree
const Table := preload("res://scripts/lantern_table.gd")
const FILE := "user://review.table"
var host = Table.new()
var keys := []
var checks := 0

func check(ok,label):
	checks += 1
	if not ok:
		push_error(label + " " + host.last_error)

func message(i,action):
	var v = host.view(keys[i])
	return {"round":v.round,"seq":v.seq+1,"revision":v.revision,"action":action}

func network():
	var server = load("res://scripts/lantern_local.gd").new()
	var port = server.start(host)
	check(port>0 and host.start("poker"),"loopback start")
	var clients = []
	var views = {}
	for id in host.data.ids:
		var socket = StreamPeerTCP.new()
		var peer = PacketPeerStream.new()
		peer.stream_peer = socket
		check(socket.connect_to_host("127.0.0.1",port)==OK,"connect")
		clients.append({"socket":socket,"peer":peer,"token":server.invite(id)})
	var sent := -1
	var loops := 0
	while loops < 700:
		loops += 1
		server.poll()
		for i in clients.size():
			var c = clients[i]
			c.socket.poll()
			if c.socket.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
				continue
			if c.token!="":
				c.peer.put_packet(JSON.stringify({"invite":c.token}).to_utf8_buffer())
				c.token=""
			if c.peer.get_available_packet_count()>0:
				var v = JSON.parse_string(c.peer.get_packet().get_string_from_utf8())
				check(v.seat==i and not v.has("seed") and not v.has("ticket"),"private packet")
				views[i]=v
		if views.size()==4 and views.values().all(func(v):return v.revision==host.data.revision):
			var v = views[0]
			if v.phase=="settled":
				break
			if sent!=v.revision:
				var i = int(v.actor) if v.phase=="playing" else host.data.holds.find(0)
				var m = {"round":v.round,"action":"ready" if v.phase=="betting" else "allin",
					"revision":v.revision,"seq":views[i].seq+1,"seat":(i+1)%4,"payout":999}
				clients[i].peer.put_packet(JSON.stringify(m).to_utf8_buffer())
				sent = int(v.revision)
		await process_frame
	check(views.size()==4 and views.values().all(func(v):return v.phase=="settled" and v.cards.size()==2),"four seats")
	check(host.data.wallet.reduce(func(a,b):return a+b,0)==800,"settled totals")
	server.stop()

func _initialize():
	var test = OS.get_cmdline_user_args()[-1]
	check(host.open(FILE,["A","B","C","D"],[200,200,200,200]),"open")
	for id in ["A","B","C","D"]:
		keys.append(host.bind(id))
	check(host.bind("stranger")=="" and host.view("fake")=={},"stranger")
	match test:
		"deal":
			check(host.start("poker"),"open hand")
			var stale = message(1,"ready")
			for i in 4:
				var m = message(i,"ready")
				check(host.command(keys[i],m),"ready")
				check(not host.command(keys[i],m),"duplicate")
				check(host.view(keys[i]).held==20 and host.view(keys[i]).available==180,"hold")
				if i==0:
					check(not host.command(keys[1],stale),"stale")
			check(not host.cancel(),"cannot void")
			var seen = []
			for i in 4:
				var v = host.view(keys[i])
				check(v.cards.size()==2 and not v.has("seed") and not v.has("ids"),"private")
				for card in v.cards:
					check(card not in seen,"new card")
					seen.append(card)
			var a = host.snapshot(0).actor
			check(not host.command(keys[(a+1)%4],message((a+1)%4,"fold")),"wrong seat")
			check(host.command(keys[a],message(a,"call")),"call")
		"resume":
			check(host.data.moves.size()==1,"resume hand")
			var stale = keys[0]
			keys[0] = host.bind("A")
			check(host.view(stale).is_empty(),"old tab")
			for turn in 24:
				var v = host.snapshot(0)
				if v.phase=="settled":
					break
				var i = v.actor
				var m = message(i,"call" if v.call>0 else "check")
				check(host.command(keys[i],m),"action")
				check(not host.command(keys[i],m),"replay")
			check(host.data.phase=="settled" and host.snapshot(1).board.size()==5,"showdown")
			check(host.data.wallet.reduce(func(a,b): return a+b,0)==800,"pot")
		"wheel":
			check(host.data.phase=="settled" and host.data.wallet.reduce(func(a,b): return a+b,0)==800,"persist")
			var stale = Table.new()
			check(stale.open(FILE),"second reader")
			check(host.start("roulette") and not stale.start("poker"),"stale writer")
			var m = message(0,"ready")
			for bad in [-1,0.25,9999]:
				m.bets = [{"index":0,"amount":bad}]
				check(not host.command(keys[0],m),"invalid")
			for i in 4:
				m = message(i,"ready")
				m.bets = [{"index":i,"amount":2}]
				check(host.command(keys[i],m),"bet")
				check(not host.command(keys[i],m),"rebet")
				if i<3:
					check(host.snapshot(i).pocket==-1,"hidden pocket")
			check(host.data.phase=="settled","one spin")
			var wheel = Table.Wheel.new()
			for i in 4:
				wheel.bets.assign(host.data.slips[i])
				check(host.snapshot(i).payout==wheel.payout(host.data.pocket),"return")
			for i in wheel.cells.size():
				wheel.bets.assign([{"index":i,"amount":1}])
				var gross = 0
				for n in 37:
					gross += wheel.payout(n)
				check(gross==36,"payout "+str(i))
			wheel.free()
		"network":
			await network()
		"refund":
			var prior = host.data.wallet.duplicate()
			check(host.start("poker") and host.command(keys[1],message(1,"ready")),"reserve")
			check(host.cancel() and not host.cancel() and host.data.wallet==prior,"refund once")
		"cancel":
			check(host.data.pocket>=0 and host.data.pocket<=36,"pocket persists")
			var prior = host.data.wallet.duplicate()
			check(host.start("poker") and host.command(keys[1],message(1,"ready")),"reserve")
			check(host.cancel() and not host.cancel() and host.data.wallet==prior,"refund once")
		"pots":
			for count in range(2,5):
				for seed_value in range(1,101):
					var hand = Table.Hand.new(seed_value,20,1)
					for i in 4:
						hand.stacks[i] = (i+1)*6 if i<count else 0
					var total = hand.stacks.reduce(func(a,b):return a+b,0)
					hand.new_hand()
					for t in 4:
						if hand.actor<0:
							break
						if not hand.act("allin"):
							hand.act("call")
					check(hand.street==4 and hand.stacks.reduce(func(a,b):return a+b,0)==total,"side pots")
		_:
			push_error("use deal resume wheel cancel")
	print("PASS05 ",test," ",checks)
	quit()

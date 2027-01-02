extends SceneTree
const Realm := preload("res://scripts/war_realm.gd")
const WORLD := {"bank":{"x":5100,"z":5100,"r":200},"town":{"x":0,"z":0,"r":100},"mats":{"oak_log":1}}
const IDS := ["alice","bob","cy","dee"]
var host
var checks := 0
var orders
var server
var now := 5000

func _initialize():
	call_deferred("go")

func check(ok, label):
	checks += 1
	if not ok:
		push_error(label)

func reload_host(first := false):
	var image = {} if first else JSON.parse_string(JSON.stringify(host.to_dict()))
	host = Realm.new(WORLD,func(_x,_z):return false,123,now)
	if first:
		check(host.seal_off(),"sealed")
		host.rid = "realm-05"
	else:
		check(host.from_dict(image),"resume")
	for id in IDS:
		host.enter(id,id,"unearned","boost",[])
		if first:
			host.ledger.give(id,{"garlic":80})
		check(host.sim.players[id].w!="unearned" and host.sim.players[id].r=="","authoritative gear")

func money(id):
	return int(host.ledger.row(id).bag.get("garlic",0))

func cash():
	var total = 0
	for id in IDS:
		total += money(id)
	return total

func send(id,c,expect := true):
	var wire = JSON.parse_string(JSON.stringify(c))
	var clean = orders.clean(wire)
	check(not clean.is_empty() and clean==server._clean(wire),"same wire")
	var n = int(host.ledger.row(id).seq)+1
	var r = host.deal(id,n,clean)
	check(r.ok==expect,"order %s %s" % [str(c),r.why])
	var before = cash()
	check(host.deal(id,n,clean)==r and cash()==before,"replay")
	return r

func move(action):
	return {"do":"house","key":action,"i":host.house.data.revision,"id":host.house.data.round}

func go():
	server = load("res://scripts/war_host.gd")
	orders = load("res://scripts/realm_orders.gd")
	load("res://scripts/realm_session.gd")
	reload_host(true)
	var invite = {"do":"open_house","key":"poker","keys":["bob","cy","dee"]}
	check(server._clean(invite.merged({"wealth":500})).is_empty(),"client wealth")
	send("alice",invite)
	check(cash()==300 and money("alice")==60 and money("bob")==80,"only initiator held")
	var ready = move("ready")
	send("bob",ready)
	send("cy",ready,false)
	reload_host()
	check(cash()==280,"escrow restored")
	send("cy",move("ready"))
	send("dee",move("ready"))
	check(cash()==240,"all held")
	send("bob",move("cancel"),false)
	var seen = []
	for id in IDS:
		var v = host.house.panel(id,host.ledger,now)
		check(v.held==20 and v.available==60 and v.cards.size()==2,"private")
		seen.append(v.cards)
	check(host.house.panel("stranger",host.ledger,now).is_empty(),"no outsider")
	for turn in 20:
		var v = host.house.panel("alice",host.ledger,now)
		if v.phase=="settled":
			break
		if turn==1:
			reload_host()
			for i in IDS.size():
				check(host.house.panel(IDS[i],host.ledger,now).cards==seen[i],"shuffle preserved")
		send(IDS[v.actor],move("call" if v.call>0 else "check"))
	check(cash()==320 and host.house.data.phase=="settled","conserved")
	var paid = host.house.data.paid.duplicate()
	reload_host()
	check(cash()==320 and host.house.data.paid==paid,"final result")
	var slip = [{"index":0,"amount":3}]
	send("alice",{"do":"open_house","key":"roulette","keys":["bob"],"bets":slip})
	check(cash()==317,"roulette held")
	reload_host()
	send("bob",move("ready").merged({"bets":slip}))
	var won = host.house.data.paid[0]
	check(won in [0,27] and cash()==314+2*won,"roulette paid")
	reload_host()
	var before = cash()
	send("alice",invite)
	now += 91
	host.house.expire(host.ledger,now)
	check(cash()==before and host.house.data.phase=="settled","timeout refund")
	send("bob",{"do":"open_house","key":"poker","keys":["cy"]})
	send("cy",move("ready"))
	now += 91
	host.house.expire(host.ledger,now)
	check(cash()==before and host.house.data.phase=="settled","timeout fold")
	print("PASS05 keeper ",checks)
	quit()

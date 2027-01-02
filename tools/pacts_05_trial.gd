extends SceneTree
const Realm := preload("res://scripts/war_realm.gd")
const WORLD := {"bank":{"x":5100,"z":5100,"r":200},"town":{"x":0,"z":0,"r":100},"mats":{"oak_log":1}}
var host
var checks := 0
var server
var orders

func check(ok,label):
	checks += 1
	if not ok:
		push_error(label)

func make():
	return Realm.new(WORLD,func(_x,_z):return false,11,5000)

func send(id,c,ok := true):
	var n = host.ledger.row(id).seq+1
	var wire = JSON.parse_string(JSON.stringify(c))
	var clean = server._clean(wire)
	check(not clean.is_empty() and clean==orders.clean(wire),"wire")
	var r = host.deal(id,n,clean)
	check(r.ok==ok,"order %s %s" % [str(c),r.why])
	check(host.deal(id,n,clean)==r,"receipt")

func _initialize():
	call_deferred("go")

func go():
	server = load("res://scripts/war_host.gd")
	orders = load("res://scripts/realm_orders.gd")
	load("res://scripts/realm_session.gd")
	host = make()
	check(host.seal_off(),"seal")
	for id in ["a","b","c"]:
		host.enter(id,id,"","",[])
	host.folk.b.x = 9100
	send("a",{"do":"found","name":"Herons","mask":"fox","cord":"pine","square":[2,2],"vault_at":[51,51]})
	send("b",{"do":"found","name":"Crows","mask":"crow","cord":"paper","square":[4,2],"vault_at":[91,51]})
	var a = host.folk.a.clan
	var b = host.folk.b.clan
	send("c",{"do":"join","code":host.clans[a].code})
	send("a",{"do":"put","id":"oak_log","n":5})
	var offer = {"do":"pact","key":"offer","who":b,"id":""}
	send("c",offer,false)
	send("a",offer)
	check(host.sim.hostile("a","b"),"one-sided")
	var link = host.diplomacy("b")[0]
	check(link.relation=="invited","invite")
	var yes = {"do":"pact","key":"accept","who":a,"id":link.token}
	send("a",yes.merged({"who":b},true),false)
	send("b",yes)
	check(not host.sim.hostile("a","b") and not host.sim.hostile("b","c"),"allied")
	send("b",{"do":"pact","key":"end","who":a,"id":link.token},false)
	var image = JSON.parse_string(JSON.stringify(host.to_dict()))
	host = make()
	check(host.from_dict(image),"restore")
	for id in ["a","b","c"]:
		host.enter(id,id,"","",[])
	check(not host.sim.hostile("a","b") and host.holder([2,2])==a and host.holder([4,2])==b,"resume")
	check(host.clans[a].vault.items.oak_log==5 and host.ledger.row("a").bag.oak_log==55,"separate ownership")
	check(host._overclaim("b",host.clans[b],a,[2,2])=="You are allies","no overclaim")
	check(host.ledger.impacts("c").back().event=="pact","history")
	check(host.diplomacy("a")[0].relation=="allied","badge")
	var at = host._vault(host.clans[a])
	var p = host.sim.players.b
	p.x = at.x
	p.z = at.y
	check(host._reaches("b",at) and host._far("b",at)==0,"on target")
	check(host.offer("b") not in ["ROB","PULL DOWN"],"ally cannot raid")
	var events := []
	host.sim.shots.append({"by":"a","p":"b","lands":0,"id":17,"dmg":100,"fly":5,"clan":""})
	var hp = p.hp
	p.safe = 0
	host.sim._shots_tick(events)
	check(p.hp==hp and not events.is_empty() and events[0].e=="shot_end","pending arrow")
	host.works.b = {"what":"rob","of":a,"hp":0,"left":1}
	host._hands_tick()
	check(not host.works.has("b") and host.clans[a].vault.items.oak_log==5,"no theft")
	send("a",{"do":"pact","key":"end","who":b,"id":host.diplomacy("a")[0].token})
	check(host.sim.hostile("a","b"),"ended")
	send("a",offer)
	send("b",yes,false)
	host._end(a)
	check(host.pacts.is_empty() and host.sim.allies.is_empty(),"old claims removed")
	print("PASS05 pacts ",checks)
	quit()

extends SceneTree
const Realm := preload("res://scripts/war_realm.gd")
const WORLD := {"bank":{"x":5100,"z":5100,"r":200},"town":{"x":0,"z":0,"r":100},"mats":{"oak_log":1}}
var checks := 0

func check(ok,label):
	checks+=1
	if not ok:
		push_error(label)

func _initialize():
	call_deferred("go")

func go():
	var server = load("res://scripts/war_host.gd")
	var host = Realm.new(WORLD,func(_x,_z):return false,17,5000)
	check(host.seal_off(),"sealed")
	host.rid = "proof"
	host.enter("one","One","","",[])
	check(host.deal("one",1,{"do":"found","name":"North","mask":"fox","cord":"pine","square":[2,2],"vault_at":[51,51]}).ok,"found")
	var row = host.ledger.row("one")
	var clan = host.clans[host.folk.one.clan]
	var put = {"do":"put","id":"oak_log","n":5}
	var take = {"do":"take","id":"oak_log","n":1}
	check(server._clean(put.merged({"n":1.3},true)).is_empty(),"fractional put")
	check(server._clean(take.merged({"n":"2"},true)).is_empty(),"string take")
	check(host.deal("one",2,server._clean(JSON.parse_string(JSON.stringify(put)))).ok,"integer")
	check(not host.deal("one",3,put.merged({"n":5001},true)).ok,"oversized")
	check(not host.deal("one",4,put.merged({"n":56},true)).ok,"unowned")
	check(not host.deal("one",5,put.merged({"n":-5},true)).ok,"negative")
	check(host.vault_receipt("one",{"realm":"proof","member":"one","seq":1}).is_empty(),"no open bridge")
	check(host.order("one",take)!="","no legacy orders")
	host.leave("one")
	check(not host.deal("one",6,take).ok,"offline")
	check(host.deal("one",2,put).ok and row.bag.oak_log==55 and clan.vault.items.oak_log==5,"recall without reapplication")
	host.enter("one","One","","",[])
	check(row.bag.oak_log==55,"no new supplies")
	row.bag.oak_log=host.ledger.MOST
	check(not host.deal("one",7,take).ok and clan.vault.items.oak_log==5,"full")
	row.bag.oak_log=55
	check(host.deal("one",8,take).ok and row.bag.oak_log==56 and clan.vault.items.oak_log==4,"final")
	print("PASS05 authority ",checks)
	quit()

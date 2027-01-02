extends SceneTree
const Vault := preload("res://scripts/war_vault.gd")
const Realm := preload("res://scripts/war_realm.gd")
const ITEM := "oak_log"
const PLAYER := "reviewer"
const WORLD := {"bank":{"x":5100,"z":5100,"r":200},"town":{"x":0,"z":0,"r":100},"mats":{ITEM:1}}
var host
var client
var checks := 0

func check(ok, label):
	checks += 1
	if not ok:
		push_error(label)

func hello():
	return {"realm":host.rid,"id":PLAYER,"receipt":host.folk[PLAYER].get("transfer",{})}

func keep():
	var f = FileAccess.open("user://host.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(host.to_dict()))
	f.close()

func _initialize():
	load("res://scripts/war_online.gd")
	load("res://scripts/war_host.gd")
	load("res://scripts/overworld_clan.gd")
	var test = OS.get_cmdline_user_args()[-1]
	host = Realm.new(WORLD,func(_x,_z):return false,123,10000)
	client = Vault.new()
	Run.data = Run.defaults()
	if test == "hold":
		host.rid = "test-realm"
		host.enter(PLAYER,"North","","",[])
		var no = host.order(PLAYER,{"do":"found","square":[2,2],"vault_at":[51,51],"name":"Herons","mask":"fox","cord":"pine"})
		check(no == "", "found "+no)
		Run.add_mat(ITEM,10)
		client.resume(hello())
		var row = client.begin(ITEM,6,true)
		check(not row.is_empty() and Run.mat(ITEM)==4,"deposit held before send")
		check(client.begin(ITEM,1,true).is_empty(),"single flight")
		keep()
	else:
		Run.data = JSON.parse_string(FileAccess.get_file_as_string(Run._path(Run.SAVE_PATH)))
		check(host.from_dict(JSON.parse_string(FileAccess.get_file_as_string("user://host.json"))),"realm recovered")
		host.enter(PLAYER,"North","","",[])
		check(host.holder([2,2])==host.folk[PLAYER].clan and host.folk[PLAYER].clan!="","ownership")
		var row = client.resume(hello())
		match test:
			"send":
				check(Run.mat(ITEM)==4 and not row.is_empty(),"recover debit")
				for bad in [{"realm":"other"},{"member":"guest"},{"n":0.5},{"seq":4},{"n":5001}]:
					check(host.vault_receipt(PLAYER,row.merged(bad,true)).is_empty(),"bad order")
				var ack = host.vault_receipt(PLAYER,row)
				check(ack.why=="" and host.vault_receipt(PLAYER,row)==ack,"idempotent put")
				check(host.vault_receipt(PLAYER,row.merged({"n":3},true)).is_empty(),"terms")
				keep()
			"take":
				check(row.is_empty() and client.pending().is_empty() and Run.mat(ITEM)==4,"deposit settled")
				row = client.begin(ITEM,5,false)
				check(Run.mat(ITEM)==4,"no early credit")
				var ack = host.vault_receipt(PLAYER,row)
				check(ack.why=="","withdrawal")
				client.finish(ack.merged({"tx":"wrong"},true))
				check(Run.mat(ITEM)==4,"foreign receipt")
				keep()
			"paid":
				client.finish(hello().receipt)
				check(Run.mat(ITEM)==9 and client.pending().is_empty(),"one payout")
				row = client.begin(ITEM,2,false)
				var refused = host.vault_receipt(PLAYER,row)
				check(refused.why!="","insufficient vault")
				client.finish(refused)
				check(Run.mat(ITEM)==9,"denied take")
				row = client.begin(ITEM,2,true)
				host.folk[PLAYER].x = 90000
				var denied = host.vault_receipt(PLAYER,row)
				check(denied.why!="","distance")
				client.finish(denied)
				client.finish(denied)
				check(Run.mat(ITEM)==9,"refund once")
				keep()
			"again":
				check(Run.mat(ITEM)==9 and client.pending().is_empty(),"restart after credit")
				var clan = host.clans[host.holder([2,2])]
				check(int(clan.vault.items[ITEM])+Run.mat(ITEM)==10,"conservation")
				Run.no_save = true
				check(client.begin(ITEM,2,true).is_empty() and Run.mat(ITEM)==9,"storage failure")
			_:
				push_error("use hold send take paid again")
	print("PASS05 ",test," ",checks)
	quit()

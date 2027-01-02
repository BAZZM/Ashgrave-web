extends SceneTree
## Real War connection and clan controller. No world renderer or HUD.
const KEY := "private-05-disposable"
const ITEM := "oak_log"
const Realm := preload("res://scripts/war_realm.gd")
const WORLD := {"bank":{"x":5100,"z":5100,"r":200},"town":{"x":0,"z":0,"r":100},"mats":{ITEM:1}}
var client
var ow
var stage: String
var sent := false
var login := false
var stopped := false

func _initialize():
	stage = OS.get_cmdline_user_args()[-1]
	call_deferred("run_trial")

func run_trial():
	Run.loaded = true
	Run.data = Run.defaults()
	if stage=="initial":
		var host = Realm.new(WORLD,func(_x,_z):return false,123,int(Time.get_unix_time_from_system()))
		host.rid = "ab1234567890abcd"
		var id := "p"+KEY.sha256_text().left(12)
		host.seals[id] = KEY.sha256_text()
		host.enter(id,"North","","",[])
		var no = host.order(id,{"do":"found","square":[2,2],"vault_at":[51,51],"name":"Herons","mask":"fox","cord":"pine"})
		if no!="":
			push_error(no)
			quit(1)
			return
		Run.data.pid = id
		Run.data.settings.war_key = KEY
		Run.data.clan = host.clans[host.folk[id].clan]
		Run.add_mat(ITEM,40)
		Run.save()
		var f := FileAccess.open(OS.get_cmdline_user_args()[-2],FileAccess.WRITE)
		f.store_string(JSON.stringify(host.to_dict()))
		f.close()
		print("PASS05 initial")
		quit()
		return
	Run.data = JSON.parse_string(FileAccess.get_file_as_string(Run._path(Run.SAVE_PATH)))
	ow = load("res://scripts/overworld.gd").new()
	ow.clan = load("res://scripts/overworld_clan.gd").new(ow)
	client = load("res://quiet.gd").new(ow)
	ow.raid = client
	client._ws = WebSocketPeer.new()
	client._ws.connect_to_url(client._at)

func cut():
	stopped = true
	print("CUT05 ",stage)

func _process(_dt):
	if client == null or stopped:
		return false
	var ws = client._ws
	ws.poll()
	if ws.get_ready_state()!=WebSocketPeer.STATE_OPEN:
		return false
	if not sent:
		client._say({"k":"hi","key":client._key(),"name":"North","run":client._run})
		sent = true
	while ws.get_available_packet_count():
		var m = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if m.k=="in":
			client._told_by(m,Time.get_ticks_msec())
			login = true
			if stage=="withdraw" and ow.clan.move(ITEM,40,false)=="":
				push_error("transfer before clan snapshot")
				return true
		elif m.k=="clans" and login:
			client._told_by(m,Time.get_ticks_msec())
			if stage in ["reserved","withdraw"]:
				var no = ow.clan.move(ITEM,40,stage=="reserved")
				if no!="":
					push_error(no)
					return true
		elif m.k=="vault":
			if stage in ["deposited","withdraw"]:
				cut()
				return false
			client._told_by(m,Time.get_ticks_msec())
		elif m.k=="full":
			push_error(m.why)
			return true
		if m.k=="clans" and login and stage in ["credit","final"]:
			var own = m.c.get(Run.data.clan.id,{})
			if own.is_empty():
				continue
			if Run.mat(ITEM)!=40 or int(own.vault.items.get(ITEM,0))!=0 or not client.vault_line.pending().is_empty():
				push_error("goods after reconnect")
				return true
			if stage=="credit":
				cut()
				return false
			client.let_go()
			ow.free()
			print("PASS05 final")
			return true
	return false

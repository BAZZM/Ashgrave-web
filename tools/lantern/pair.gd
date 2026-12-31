func check07() -> void:
	Run.ensure_loaded()
	var host := "--host7" in OS.get_cmdline_user_args()
	Run.data.pid = "11111111" if host else "22222222"
	Run.data.gold = 50
	Run.data.online = true
	var h = load("res://scripts/lantern_house.gd").new()
	add_child(h)
	var limit := Time.get_ticks_msec()+45000
	while not Online.connected and Time.get_ticks_msec()<limit:
		await get_tree().create_timer(0.1).timeout
	print("QA07 connected ",Online.my_id, " ",Online.connected)
	for kind in ["P","R"]:
		var code: String = "11111111-"+kind+"abcdefghjk"  # told apart beforehand: the test has no other way to pass it on
		if host:
			h._open(kind,true)
			h.net.invite = code
			h.net.key = load("res://scripts/lantern_fair.gd").key(code)
		else:
			await get_tree().create_timer(1.0).timeout
			h.entry.text = code
			h._click("join")
		while h.mode=="invite" and Time.get_ticks_msec()<limit:
			await get_tree().create_timer(0.1).timeout
		print("QA07 paired ",kind," seat ",h.seat," mode ",h.mode)
		if h.mode=="poker":
			while Time.get_ticks_msec()<limit and h.game and (not h.seq or h.game.street!=4 or not h.confirmed):
				if h.game.actor==h.seat and not h.waiting:
					print("QA07 acting ",h.seq," step ",h.game.street," pot ",h.game.pot())
					if not host and not h.game.holes[0].is_empty():
						print("QA07 FAIL exposed host hand")
					h._click("call" if h.game.to_call() else "check")
				await get_tree().create_timer(0.1).timeout
			if h.game:
				print("QA07 result ",h.game.result," wallet ",Run.data.gold," stacks ",h.game.stacks," ack ",h.confirmed)
		elif h.mode=="wheel":
			h.table._press(Vector2(260,320))
			h.table._action(3)
			while Time.get_ticks_msec()<limit and h.table and h.table.spinning:
				await get_tree().create_timer(0.1).timeout
			if h.table:
				print("QA07 wheel ",h.shared," wallet ",Run.data.gold," ",h.table.status," ack ",h.confirmed)
		await get_tree().create_timer(0.4).timeout
		h.back()
		await get_tree().create_timer(0.2).timeout
	get_tree().quit()

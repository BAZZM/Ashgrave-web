extends SceneTree

func _initialize():
	Run.data = Run.defaults()
	var s = load("res://scripts/realm_session.gd").new(null)
	s.state = "in"
	s._want = true
	s._in = true
	s.view = {"clan":{"name":"North","secret":"private","vault":{"items":{"a":4}}},"bag":{"a":3}}
	var v = s.screen_state()
	v.bag.a = 5
	if s.view.bag.a != 3 or v.clan.has("secret") or not v.connected:
		quit(1)
		return
	s._in = false
	if s.screen_state().connected or s.screen_state().bag.a != 3:
		quit(1)
		return
	var h = load("res://scripts/lantern_house.gd").new()
	if h.screen_state().phase != "idle":
		quit(1)
		return
	h.mode = "poker"
	h.game = load("res://scripts/holdem.gd").new(42,20,1)
	h.game.new_hand()
	for i in 4:
		h.seat = i
		v = h.screen_state()
		if v.cards != h.game.holes[i] or v.seats.size() != 4 or str(v).contains("holes"):
			quit(1)
			return
		v.cards.clear()
		if h.game.holes[i].size() != 2:
			quit(1)
			return
	h.net.free()
	h.entry.free()
	h.ring.free()
	h.free()
	print("PASS05 clan isolation, offline view, lobby, four private perspectives")
	quit()

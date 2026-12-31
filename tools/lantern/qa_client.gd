extends SceneTree
## One Lantern House player driven from outside, for tools/lantern/qa.js: godot --headless --main-pack QA.pck
## -s res://scripts/qa_client.gd -- --relay=ws://127.0.0.1:PORT --qa=DIR. It sits in the real house (lantern_house.gd) on the
## save in its own user folder. DIR/N.json is the Nth order; each is answered with a line "QA N {state}".

var dir := ""
var n := 1
var h: Control
var policy := ""
var limit := 0
var plays := []


func _init() -> void:
	process_frame.connect(_start, CONNECT_ONE_SHOT)


func _start() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qa="):
			dir = a.trim_prefix("--qa=")
	_run_class().ensure_loaded()
	h = load("res://scripts/lantern_house.gd").new()
	root.add_child(h)
	process_frame.connect(_tick)


func _run_class() -> GDScript:
	return load("res://scripts/run.gd")


func _tick() -> void:
	_play()
	var at := "%s/%d.json" % [dir, n]
	if not FileAccess.file_exists(at):
		return
	var o: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(at))
	var extra: Variant = null
	match o.do:
		"click":
			if o.has("code"):
				h.entry.text = o.code
			# As a player can: only what the page now offers is pressed (_draw has not run headless, so by its rule).
			h._click(o.id)
		"act":  # a guest's game that ignores its own page and its own turn
			h.net.send({"op": "act", "seq": int(o.get("seq", h.seq)), "action": o.action, "to": int(o.get("to", 0))}, false)
		"deal":
			Engine.set_meta("qa_seed", int(o.seed))
		"pocket":
			Engine.set_meta("qa_pocket", int(o.n))
			for i in range(1, 5000):  # the secret that with the guest's answer in this pack gives this pocket
				if load("res://scripts/lantern_fair.gd").pocket("%032x" % i, "0".repeat(16)) == int(o.n):
					Engine.set_meta("qa_seed", i)
					break
		"policy":
			policy = o.name
			limit = int(o.get("limit", 9999))
			plays.clear()
		"bet":
			for i in h.table.cells.size():
				if h.table.cells[i].title == o.on:
					for k in int(o.get("times", 1)):
						h.table._press(h.table.cells[i].rect.get_center())
		"wheel":
			for k in int(o.get("times", 1)):
				h.table._action(int(o.button))
		"find":
			extra = _find(o)
		"state":
			pass
		"quit":
			quit()
	print("QA %d %s" % [n, JSON.stringify(_state(extra))])
	n += 1


func _state(extra: Variant) -> Dictionary:
	var run := _run_class()
	var online := root.get_node("Online")
	var s := {"mode": h.mode, "gold": int(run.data.gold), "id": online.my_id, "up": online.connected, "invite": h.net.invite, "live": h.net.live, "seat": h.seat,
		"seq": h.seq, "note": h.note, "confirmed": h.confirmed, "waiting": h.waiting, "locked": h.locked, "shared": h.shared, "plays": plays.size(), "extra": extra}
	var book: GDScript = load("res://scripts/lantern_book.gd")
	s.merge({"audit": book.audit(), "rows": book.read().get("rows", []).map(func(r): return {"id": r.id, "state": r.state, "how": r.how, "stake": r.stake, "in": r.in, "back": r.back, "pay": r.pay, "mode": r.mode, "owed": r.get("owed", false)})})
	if h.game:
		s.merge({"stacks": h.game.stacks, "paid": h.game.paid, "folded": h.game.folded, "actor": h.game.actor, "street": h.game.street, "holes": h.game.holes, "result": h.game.result, "pot": h.game.pot()})
	if h.table:
		s.merge({"balance": h.table.balance, "slips": h.table._total(h.table.bets), "spinning": h.table.spinning})
	return s


## call: checks or calls. allin: all in at the first turn. fold, none: never acts. Plays `limit` turns, then sits still.
func _play() -> void:
	if policy in ["", "none"] or h.mode != "poker" or not h.game or h.waiting or h.game.actor != h.seat or plays.size() >= limit:
		return
	if plays.has(h.seq):
		return
	plays.append(h.seq)
	h._click(_choice(policy, h.game))


static func _choice(p: String, g) -> String:
	if p == "fold":
		return "fold"
	if p == "allin" and g.can_raise():
		return "allin"
	return "call" if g.to_call() else "check"


## The first deal from `from` on that, with these two players, ends as asked: winner host, guest or bots; `turns` is the
## fewest turns the guest must get, `free` asks that the first of them has nothing to pay. Bots draw from the deal's own dice, so the same seed plays the same hand online.
func _find(o: Dictionary) -> Variant:
	for s in range(int(o.get("from", 1)), int(o.get("from", 1)) + 5000):
		var g = load("res://scripts/holdem.gd").new(load("res://scripts/lantern_fair.gd").dice("%032x" % s, "solo" if o.get("solo", false) else "0".repeat(16)), 20, 1)
		g.new_hand()
		var turns := 0
		var free := true
		while g.actor >= 0:
			if g.actor in [0, 2]:
				if g.actor == 2 and turns == 0:
					free = g.to_call() == 0
				turns += int(g.actor == 2)
				var p: String = o.host if g.actor == 0 else o.guest
				var a := _choice(p, g)
				if not g.act(a, 0):
					break
			elif not g.ai_turn():
				break
		if g.street != 4 or turns < int(o.get("turns", 1)) or (o.get("free", false) and not free):
			continue
		var top: int = g.stacks.max()
		if g.stacks[{"host": 0, "guest": 2}[o.want]] == top and top > 25 and (not o.get("showdown", false) or g.showdown):
			return {"seed": s, "stacks": g.stacks, "turns": turns}
	return null

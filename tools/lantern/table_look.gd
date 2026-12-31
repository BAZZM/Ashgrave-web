extends Node
## Debug only, packed by tools/lantern/look.py --only=table: the Lantern House as a player sees it, page and all, taken through a
## sitting. Each press of N goes on to the next of STEPS and prints `TABLE <step> ready` when it stands. Works on Playtest 08's house too.

const STEPS := ["lobby", "deal", "turn", "flop", "lean", "end", "wheel", "spin", "landed", "bell", "decoy", "report", "bait", "friend", "invite", "online"]
var at := -1
var gate: Node
var h: Control
var _go := false
var _t := 0.0
var _down := false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Run.ensure_loaded()
	Run.no_save = true
	Run.data = Run.defaults()
	Run.data.gold = 120
	Run.data.online = false
	for id in ["red_margin", "folded_robe"]:
		if "--late" in OS.get_cmdline_user_args():
			Run.data.inventory.append(id)
			Run.equip(id)
	Run.data.ow_x = Land.VILLAGE.x
	Run.data.ow_z = Land.VILLAGE.y
	Run.title_seen = true


func _next() -> void:
	at += 1
	_go = true
	_t = 0.0
	match STEPS[at]:
		"deal": h._click("solo")
		"lean":
			if h.room.has_method("lean"):
				h.room.lean(true)
		"wheel":
			h._lobby()
			h._click("wheel")
			for p in [Vector2(260, 320), Vector2(83, 145), Vector2(143, 190)]:
				h.table._press(p)
		"spin": h.table._action(3)
		"bell":
			h._lobby()
			h._click("bell")
		"decoy": h.bell.choose(1)
		"report": h.bell.choose(0)
		"bait":
			for k in 40:
				if h.bell.get("bait") == null or (h.bell.guard < 0 and h.bell.bait):
					break
				h.bell.choose(4 if h.bell.guard >= 0 else (h.bell.shown + 1) % 3 if h.bell.crew < 0 else h.bell.shown)
		"friend":
			h._lobby()
			Online.connected = true
		"invite":
			h.net.kind = "P"
			h.net.invite = "a1000001-Pabcdefghjk"
			h.mode = "invite"
			h.entry.hide()
			h.queue_redraw()
		"online":  # a hand as online: the clock runs on whoever acts
			h._lobby()
			h._click("solo")
			h.net.live = true


func _process(dt: float) -> void:
	var down := Input.is_key_pressed(KEY_N)  # asked, not heard: a page may keep every key to itself
	if down and not _down and h != null and not _go:
		_next()
	_down = down
	if h == null:
		for n in get_parent().get_children():
			if n.has_method(&"available") and n.available():
				gate = n
				gate.enter()
				h = gate.house
				_t = 0.0
				at = 0
				_go = true
		return
	_t += dt
	if not _go:
		return
	var s: String = STEPS[at]
	var ok := false
	match s:
		"deal": ok = _t > 0.55
		"turn": ok = _play(0) and _t > 1.5
		"flop": ok = _play(1) and _t > 2.0
		"end":
			ok = _play(4) and _t > 4.0
		"lobby":
			var seats: Array = h.room.get_children().filter(func(n: Node) -> bool: return n.get(&"figure") != null)
			ok = _t > 1.0 and seats.all(func(n: Node) -> bool: return n.find_children("*", "", true, false).any(func(c: Node) -> bool: return c.get(&"_msk") != null and c.get(&"_taken") == true))
		"spin": ok = _t > 2.6
		"landed": ok = not h.table.spinning and _t > 1.0
		_: ok = _t > 1.5
	if ok:
		_go = false
		print("TABLE %s ready" % s)


## Calls and checks until it is our turn on street `to` or later. True once it is.
func _play(to: int) -> bool:
	if h.game.street >= to and (h.game.actor == 0 or h.game.street == 4):
		return true
	if h.game.actor == 0:
		h._click("call" if h.game.to_call() else "check")
	_t = 0.0
	return false

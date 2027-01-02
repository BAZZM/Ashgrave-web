extends "res://scripts/lantern_house.gd"
## The Lantern House's table for the people of one sealed realm: two to four friends at hold'em or the wheel, for garlic that the realm's
## host keeps. It stands in the same room (lantern_house.gd `_stage`), opened from the realm's page (realm_page.gd, by lantern_gate.gd
## `share`). In the land's pack: a desktop's alone.
##
## It knows no rules. What is on the table, whose turn it is, what may be raised and what was paid is the host's word
## (realm_session.gd `table_state`), what the player does is an order to it (`open_table`, `table_action`), and nothing is shown as won
## or paid before the host has said "settled". It neither reads nor writes the story's purse or the house's ledger.
## What the host does not tell is not made up: who has folded at a table of three or four, and what the others held.

const SECONDS := 90.0  # what the host gives a seat (war_table.gd TIMEOUT): only how full the clock's ring is
const PLACES := {2: [0, 2], 3: [0, 1, 3], 4: [0, 1, 2, 3]}  # where the seats after one's own sit, clockwise
const WEARS := [["watchers_helm", "wardens_plate"], ["fox_mask", "fox_wraps"], ["heron_kasa", "heron_robe"]]  # so that three strangers can be told apart
const LINES_LEFT := 4  # friends to a page
const KIND := {"poker": "Hold’em", "roulette": "Roulette"}
const PRIVATE := "Private play with people you trust. The host’s machine could show its owner every card. No real money, ever."

## What lantern_play.gd and lantern_feel.gd read of a hand, by place instead of seat.
class Hand:
	var names := ["You", "", "", ""]
	var stacks := [0, 0, 0, 0]
	var paid := [0, 0, 0, 0]
	var bets := [0, 0, 0, 0]
	var awards := [0, 0, 0, 0]
	var folded := [true, true, true, true]  # an empty chair
	var holes := [[], [], [], []]
	var board: Array = []
	var order: Array = []
	var showdown := false
	var dealer := 0
	var actor := -1
	var street := 0

	func pot() -> int:
		return paid[0] + paid[1] + paid[2] + paid[3]


static var _names := {}  # round -> who sits where, where this player asked them
static var _slips: Array[Dictionary] = []  # the chips of the last spin, for REPEAT
static var _done := ""  # a settled round that has been looked at

var s: RefCounted  # realm_session.gd
var hud: Control
var t := {}  # the host's last word on the table; kept while the line is lost
var stage := ""  # friends, mat, asked, wait, hand, spin, off
var laying := ""  # "open" or "ready": what the chips on the mat are for
var chosen: Array = []
var first := 0  # of the friends on the page
var heard := 0
var sure := false
var _said := 0  # the last receipt that was read
var _sent := ""  # round and revision an order was given on, until there is a new one or a refusal
var _asking: Array = []  # who was asked with an order to open, until the host has the round
var _base := [0, 0, 0, 0]  # by place: what was in the pot when this street began
var _on := ""  # the round and street `_base` is of
var _guests := 0
var _settling := 0  # until when new guests are looked at every frame: their clothes come in late, and they stand till then


func _ready() -> void:
	_stage()
	net.free()  # the line to this table is the realm's
	entry.hide()
	add_child(entry)
	online_round = true  # nobody at this table speaks the villagers' lines
	s.hammering = false
	if s.orders != null and not s.orders.got.is_empty():
		_said = int(s.orders.got.back().n)
	var v: Dictionary = s.table_state()
	if v.get("phase") == "settled":
		_done = v.round
	_hear()
	_turn_to(_where())


# ---------------------------------------------------------------- what the host says

func _process(dt: float) -> void:
	if s.walk != null:
		s.walk.frame(dt)  # it has the line, and the hero stands there meanwhile
	else:
		s.frame()
	if hud.screen != "lantern":
		depart.emit()  # sent away from the realm: its page says why
		return
	if held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		held = false
	if ring.visible and ring_page != page():
		ring.hide()
	_receipts()
	_hear()
	_turn_to(_where())
	var now := Time.get_ticks_msec()
	if now < _settling:
		for i in [1, 2, 3]:
			room.people[i].next_scan = 0.0
	if spin_until and room.spin_time <= 0 and now >= spin_until:
		_ball_lies()
	if now >= status_at:
		status_at = now + 250
		queue_redraw()


## An order that was refused: why, and it may be given again.
func _receipts() -> void:
	if s.orders == null:
		return
	for r: Dictionary in s.orders.got:
		if int(r.n) <= _said:
			continue
		_said = int(r.n)
		if r.c.do in ["open_house", "house"] and not r.ok:
			note = r.why if r.why != "" else "The host refused."
			_sent = ""
			_asking = []
			_unlock()


func _unlock() -> void:
	if table and table.spinning and spin_until == 0:
		table.cancel_spin()
		table.set_bank(purse())


func _hear() -> void:
	if not s.inside():
		return  # what was last said stays up, and the page says that the line is lost
	var v: Dictionary = s.table_state()
	v.erase("pending")
	if v.get("server_time") != t.get("server_time") or v.get("revision") != t.get("revision"):
		heard = Time.get_ticks_msec()
	if v == t:
		return
	var was := t
	t = v
	queue_redraw()
	if _tag_of(t) == _tag_of(was):
		return
	sure = false
	note = ""
	_sent = ""
	if t.get("round", "") != was.get("round", ""):
		_on = ""
		room.play._was = {}
		if not _asking.is_empty() and t.get("seat") == 0:
			_names = {t.round: _asking}
			_asking = []
			chosen = []
	if t.get("held", 0) > 0 or t.get("phase") == "settled":
		laying = ""
	if t.get("actor", -1) == t.get("seat", -2) and not was.is_empty():
		Sfx.ui("quest")
	if t.get("kind") == "poker" and not t.get("cards", []).is_empty() and t.phase in ["playing", "settled"] and t.round != _done:
		_turn_to("hand")
		_deal_out()
	bet = clampi(int(t.get("raise_min", 0)), 0, _most())


func _tag_of(v: Dictionary) -> String:
	return "%s %s %s" % [v.get("round", ""), v.get("revision", 0), v.get("phase", "")]


## Which page that makes.
func _where() -> String:
	var phase: String = t.get("phase", "idle")
	if t.is_empty() or phase == "idle" or phase == "settled" and t.round == _done:
		return "mat" if laying == "open" else "friends"
	if phase == "betting":
		if int(t.held) > 0:
			return "wait"
		return "mat" if laying == "ready" and t.kind == "roulette" else "asked"
	if phase == "playing":
		return "hand"
	if _called_off():
		return "off"
	return "hand" if t.kind == "poker" else "spin"


## The host ended the round before a card or a ball: every stake went back.
func _called_off() -> bool:
	return t.get("phase") == "settled" and (t.cards.is_empty() if t.kind == "poker" else int(t.pocket) < 0)


func busy() -> bool:
	return not s.inside() or _sent != "" or not _asking.is_empty() or s.orders == null or not s.orders.wait.is_empty()


func purse() -> int:
	return int(s.view.get("bag", {}).get("garlic", 0)) if t.is_empty() else int(t.get("available", 0))


## Seconds the seat whose turn it is still has, by the host's clock.
func left() -> float:
	return maxf(float(t.get("expires", 0)) - float(t.get("server_time", 0)) - (Time.get_ticks_msec() - heard) * 0.001, 0.0)


func name_of(i: int) -> String:
	if i == int(t.get("seat", -1)):
		return "You"
	var known: Array = _names.get(t.get("round", ""), [])
	return known[i] if i < known.size() else "Seat 1, who asked" if i == 0 else String(t.seats[i].name)


# ---------------------------------------------------------------- the pages

func _turn_to(to: String) -> void:
	if to == stage:
		return
	var was := stage
	stage = to
	sure = false
	opened_at = Time.get_ticks_msec()
	held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var wheel: bool = to in ["mat", "spin"] or to == "wait" and t.kind == "roulette"
	if not wheel and table:
		table.queue_free()
		table = null
		spin_until = 0
	_seat_guests()
	mode = "wheel" if wheel else "poker" if to == "hand" else "lobby"
	if mode != "poker":  # the last hand is put away
		game = null
		room.play._clear()
		room.play._was = {}
		room.play.light.hide()
		for i in 4:
			room.play._fill(room.play.piles[i], 20 if room.people[i].visible and to != "friends" else 0)
			room.play._fill(room.play.bets[i], 0)
		room.play._fill(room.play.pot, 0)
	if wheel and table == null:
		_mat()
		room.see(true)
	elif not wheel and (was == "" or mode != "lobby" or was in ["mat", "spin", "wait", "hand"]):
		room.see(false, mode == "lobby")
	if table:
		table.mouse_filter = Control.MOUSE_FILTER_STOP if to == "mat" else Control.MOUSE_FILTER_IGNORE
	if to == "spin":
		_roll(int(t.pocket))
	elif to == "wait" and table:
		table.queue_redraw()
		table.spinning = true
		table.balance = purse()
		table.status = "Your chips lie. Waiting for the others." if not table.bets.is_empty() else "You have staked %d. The host has your chips." % int(t.held)
	queue_redraw()


func _mat() -> void:
	table = load("res://scripts/roulette.gd").new()
	table.position = Vector2(636, 114)
	add_child(table)
	move_child(ring, -1)
	table.set_bank(purse())
	table.previous.assign(_slips)
	table.leave_table.connect(back)
	table.spin_requested.connect(_spin_request)


## Somebody on each taken chair, nobody on the others.
func _seat_guests() -> void:
	var n: int = t.get("seats", []).size() if stage != "friends" and stage != "mat" else chosen.size() + 1
	n = clampi(n, 1, 4)
	if n == _guests:
		return
	_guests = n
	var taken: Array = PLACES.get(n, [0])
	for i in [1, 2, 3]:
		var old: Node3D = room.people[i]
		if not old.visible and not i in taken:
			continue
		var at := old.position
		old.queue_free()
		var wear: Array = WEARS[i - 1]
		var new: Node3D = load("res://scripts/seated.gd").seat(room, at, Vector3.ZERO, 2, {"helm": wear[0], "armour": wear[1]})
		new.visible = i in taken
		room.people[i] = new
		if i == 2:
			room.opposite = new
	if feel:
		feel.sit()
	_settling = Time.get_ticks_msec() + 2000


func back() -> void:
	queue_redraw()
	if stage == "friends":
		depart.emit()
	elif stage == "mat":
		laying = ""
	elif stage in ["hand", "spin", "off"] and t.get("phase") == "settled":
		if spin_until == 0:
			_done = t.round
	elif sure or int(t.get("held", 0)) == 0:
		depart.emit()
	else:
		sure = true
		note = "The hand goes on: a missed turn folds. Press again to leave." if stage == "hand" else "Your %d garlic stays on the table. Press again to leave." % int(t.held)


func page() -> String:
	return "shared " + stage + ("/end" if stage == "hand" and t.get("phase") == "settled" else "")


# ---------------------------------------------------------------- what the player asks for

func _order(no: String) -> void:
	note = no
	if no == "":
		_sent = _tag_of(t) + " "
		queue_redraw()
	else:
		_asking = []
		_unlock()
	Sfx.ui("ui_close" if no != "" else "coin")


func _ask(kind: String, slips := []) -> void:
	var who := chosen.filter(func(id: String) -> bool: return _friends().any(func(f: Dictionary) -> bool: return f.id == id))
	if who.size() != chosen.size() or who.is_empty():
		chosen = who
		_unlock()
		note = "Somebody has left. Choose again." if stage == "mat" else "Choose one to three friends."
		return
	_asking = ["You"] + who.map(func(id: String) -> String: return _friend(id))
	_order(s.open_table(kind, who, slips))


func _friends() -> Array:
	return s.view.get("traders", []) if s.inside() else []


func _friend(id: String) -> String:
	for f: Dictionary in _friends():
		if f.id == id:
			return f.name if f.name != "" else "Unnamed Heir"
	return "A friend"


## The chips are down. (The number the mat drew for itself is nothing: the host's ball says where it lands.)
func _spin_request(_outcome: int) -> void:
	table.result = -1
	var sums := {}
	for b: Dictionary in table.bets:
		sums[b.index] = int(sums.get(b.index, 0)) + int(b.amount)
	var slips := sums.keys().map(func(i: int) -> Dictionary: return {"index": i, "amount": sums[i]})
	if slips.size() > 64 or sums.values().any(func(n: int) -> bool: return n > 1000):
		note = "The host takes 64 places a round and 1000 garlic on each."
		table.cancel_spin()
		return
	if busy():
		note = "Wait for the host’s last answer."
		table.cancel_spin()
		return
	table.status = "Asking the host…"
	if laying == "open":
		_ask("roulette", slips)
	else:
		_order(s.table_action("ready", 0, slips))


func _roll(n: int) -> void:
	shared = n
	table.spinning = true
	table.result = n
	table.status = "No more bets."
	room.spin(n)
	spin_until = Time.get_ticks_msec() + int(room.SPIN * 1000) + 50


func _ball_lies() -> void:
	spin_until = 0
	table.settle()
	_slips.assign(table.previous)
	table.previous.clear()  # nothing more is laid on this round
	table.balance = purse()
	table.status = "Landed on %d    •    the host paid you %d garlic" % [int(t.pocket), int(t.payout)] if int(t.payout) > 0 else "Landed on %d    •    nothing of yours lay there" % int(t.pocket)
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.queue_redraw()
	queue_redraw()


func _act(action: String) -> void:
	if not busy() and t.get("actor") == t.get("seat"):
		_order(s.table_action(action, bet if action == "raise" else 0))


func _mine() -> Dictionary:
	return t.seats[int(t.seat)]


## The most this seat can raise to: all it has on top of what it put in on this street, as far as that was seen.
func _most() -> int:
	return (game.bets[0] if game else 0) + int(_mine().stack) if not t.get("seats", []).is_empty() else 0


func _deal_out() -> void:
	var g := Hand.new()
	var n: int = t.seats.size()
	var street := "%s %d" % [t.round, int(t.street)]
	var places := range(n).map(func(i: int) -> int: return PLACES[n][posmod(i - int(t.seat), n)])
	var fresh: bool = room.play._was.is_empty()
	for i in n:
		var p: int = places[i]
		g.names[p] = name_of(i)
		g.stacks[p] = int(t.seats[i].stack)
		g.paid[p] = int(t.seats[i].committed)
		g.folded[p] = false
	if _on != street:
		_on = street
		_base = [0, 0, 0, 0] if int(t.street) == 0 else g.paid.duplicate()
	for p in 4:
		g.bets[p] = g.paid[p] - _base[p]
	g.dealer = places[int(t.dealer)]
	g.actor = places[int(t.actor)] if int(t.actor) >= 0 else -1
	g.street = int(t.street)
	g.board = t.board.map(func(c: Variant) -> int: return int(c))
	g.holes[0] = t.cards.map(func(c: Variant) -> int: return int(c))
	if t.phase == "settled":  # a hand is twenty a seat: what is there beyond what was not staked came out of the pot
		for p: int in places:
			g.awards[p] = g.stacks[p] - (BUY - g.paid[p])
	game = g
	room.play.show_hand(g, 0)
	if fresh and g.street in [1, 2, 3]:
		room.play._fill(room.play.pot, g.pot())


func _click(id: String) -> void:
	actions.clear()
	queue_redraw()
	if id.begins_with("friend "):
		var who := id.trim_prefix("friend ")
		if who in chosen:
			chosen.erase(who)
		elif chosen.size() < 3:
			chosen.append(who)
		_seat_guests()
		Sfx.ui("ui_click", -18.0)
		return
	match id:
		"back": back()
		"more": first = first + LINES_LEFT if first + LINES_LEFT < _friends().size() else 0
		"poker": _ask("poker")
		"roulette": laying = "open"
		"sit": _order(s.table_action("ready"))
		"lay": laying = "ready"
		"off": _order(s.table_action("cancel"))
		"tables": back()
		"view": room.lean(not room.leaning())
		"minus": bet = maxi(int(t.raise_min), bet - 1)
		"plus": bet = mini(_most(), bet + 1)
		"half", "pot":
			var price: int = int(t.call) + game.bets[0]
			bet = clampi(price + roundi((int(t.pot) + int(t.call)) * (0.5 if id == "half" else 1.0)), int(t.raise_min), _most())
		"fold", "check", "call", "raise", "allin": _act(id)


# ---------------------------------------------------------------- drawn

func _draw() -> void:
	actions.clear()
	InkUi.stroke(self, Rect2(18, 10, 330, 54), P.INK, 6, 1.0, "house ")
	P.say(self, "Shared table", Vector2(48, 48), 30, P.PAPER)
	InkUi.slip(self, Rect2(430, 14, 420, 44), 3)
	P.say(self, {"friends": "The people of this realm", "off": "Called off"}.get(stage, "Roulette" if mode == "wheel" or t.get("kind") == "roulette" else "No-limit Texas hold’em"), Vector2(640, 43), 20, P.INK, true)
	InkUi.stroke(self, Rect2(872, 12, 220, 50), P.CLOTH, 2, 1.0, "house ")
	InkUi.mark(self, Vector2(912, 37), 0.55, "pouch", P.BRASS)
	P.say(self, "%d garlic here" % (table.balance if table else purse()), Vector2(936, 44), 19, P.COUNT, false, 146)
	_btn("back", 1112, 14, 150, "Clan page" if stage == "friends" else "Tables" if stage in ["mat", "spin", "off"] or t.get("phase") == "settled" else "Leave", false, spin_until == 0)
	InkUi.slip(self, Rect2(30, 70, 700, 30), 7)
	P.say(self, PRIVATE, Vector2(380, 90), 15, P.INK, true, 676)
	match stage:
		"friends": _draw_friends()
		"asked", "wait": _draw_wait()
		"hand": _draw_hand()
		"off": _draw_off()
		"mat": _foot("Lay your bets, then press SPIN. " + ("Your friends are asked with them." if laying == "open" else "The ball runs once all have staked."))
		"spin":
			_foot("No more bets" if spin_until else "Landed on %d   •   press RETURN for another round" % int(t.pocket))
			if spin_until == 0 and table:
				var back_: Rect2 = table._button(4)
				actions["tables"] = Rect2(table.position + back_.position, back_.size)
	var say := note
	if not s.inside():
		say = {"lost": "Line lost. The host keeps the table; trying again…", "asking": "Line lost. The host keeps the table; trying again…", "full": "The host sent you away: " + s.why}.get(s.state, "You are no longer in this realm.")
	elif say == "" and busy():
		say = "The host is being asked…"
	if say != "":
		InkUi.slip(self, Rect2(206 if table else 330, 106, 420, 36), 9)
		P.say(self, say, Vector2(416 if table else 540, 130), 17, P.RUST if say == note or not s.inside() else P.DIM, true, 392)


func _foot(text: String, room_for := 0.0) -> void:
	InkUi.slip(self, Rect2(34, 612, 568, 58))
	P.say(self, text, Vector2(34 + (568 - room_for) * 0.5, 649), 20, P.INK, true, 538 - room_for)


func _draw_friends() -> void:
	var o := Vector2(798, 112)
	P.sheet(self, Rect2(767, 112, 476, 568))
	P.say(self, "Who sits with you?", o + Vector2(0, 58), 36, P.INK, false, 412)
	var all := _friends()
	chosen = chosen.filter(func(id: String) -> bool: return all.any(func(f: Dictionary) -> bool: return f.id == id)) if s.inside() else chosen
	P.say(self, "One to three friends who are in this realm now.", o + Vector2(0, 90), 18, P.DIM, false, 412)
	first = first if first < all.size() else 0
	if all.is_empty():
		P.say(self, "Nobody else is here yet.", o + Vector2(0, 140), 22)
		P.say(self, "A friend looks in on the same host from their clan page", o + Vector2(0, 172), 17, P.DIM, false, 412)
		P.say(self, "and presses COME IN. They are then listed here.", o + Vector2(0, 196), 17, P.DIM, false, 412)
	for i in mini(all.size() - first, LINES_LEFT):
		var f: Dictionary = all[first + i]
		var r := Rect2(o + Vector2(0, 108 + i * 46), Vector2(414, 42))
		var on: bool = f.id in chosen
		if on or chosen.size() < 3:
			actions["friend " + f.id] = r
		if on:
			InkUi.stroke(self, r, P.CLOTH, 2, 1.0, "house ")
		elif hover == "friend " + f.id:
			InkUi.rule(self, r.position + Vector2(40, 38), 360, 0.8)
		InkUi.seal(self, r.position + Vector2(22, 21), 14, "", on, P.JADE if on else P.NAVY)
		P.say(self, _friend(f.id), r.position + Vector2(50, 28), 20, P.PAPER if on else P.INK, false, 250)
		P.say_left_of(self, "sits with you" if on else "here now", r.position + Vector2(366 if on else 398, 28), 16, P.PAPER if on else P.DIM)
	if all.size() > LINES_LEFT:
		_btn("more", 1052, 406, 160, "More (%d)" % all.size())
	InkUi.rule(self, o + Vector2(0, 352), 414, 0.6)
	var can: bool = not chosen.is_empty() and not busy()
	_btn("poker", 798, 478, 414, "Hold’em  •  20 garlic a seat", true, can and purse() >= BUY)
	_btn("roulette", 798, 532, 414, "Roulette  •  lay your own bets first", false, can and purse() >= 1)
	var why := "Your garlic is staked at once; a friend pays only if they sit down."
	var bad := true
	if purse() < 1:
		why = "You hold no garlic in this realm yet. Your story’s purse stays home."
	elif purse() < BUY:
		why = "You have %d garlic here, and hold’em takes 20." % purse()
	else:
		bad = false
	P.say(self, why, o + Vector2(0, 490), 16, P.RUST if bad else P.DIM, false, 414)
	P.say(self, "No answer in 90 seconds: every stake goes back.", o + Vector2(0, 514), 16, P.DIM, false, 414)
	P.say(self, "The host has one table. It may be taken.", o + Vector2(0, 538), 16, P.DIM, false, 414)
	if t.get("phase") == "settled" and not _called_off():
		InkUi.slip(self, Rect2(40, 646, 500, 36), 5)
		P.say(self, "Last round: the host paid you %d garlic." % int(t.payout), Vector2(56, 670), 17, P.INK, false, 470)


## Before the cards or the ball: who has staked, and who is still asked.
func _draw_wait() -> void:
	var paid: bool = stage == "wait"
	var in_: int = t.seats.filter(func(q: Dictionary) -> bool: return int(q.committed) > 0).size()
	if table:
		_foot("%d of %d have staked   •   %d s" % [in_, t.seats.size(), ceili(left())], 210.0)
		_btn("off", 404, 618, 190, "Call it off", false, not busy())
		return
	var o := Vector2(798, 112)
	P.sheet(self, Rect2(767, 112, 476, 568))
	P.say(self, "Waiting for the others" if paid else "Will you sit down?", o + Vector2(0, 58), 34, P.INK, false, 414)
	P.say(self, "%s with %d at the table" % [KIND[t.kind], t.seats.size()], o + Vector2(0, 90), 18, P.DIM)
	InkUi.progress(self, o + Vector2(392, 84), 14, clampf(left() / SECONDS, 0, 1))
	P.say_left_of(self, "%d s" % ceili(left()), o + Vector2(368, 90), 18, P.RUST if left() < 20 else P.DIM)
	for i in t.seats.size():
		var at := o + Vector2(0, 112 + i * 46)
		var staked := int(t.seats[i].committed)
		InkUi.seal(self, at + Vector2(22, 21), 14, "", staked > 0, P.JADE if staked else P.NAVY)
		P.say(self, name_of(i), at + Vector2(50, 28), 20, P.INK, false, 210)
		P.say_left_of(self, "staked %d" % staked if staked else "asked", at + Vector2(398, 28), 17, P.DEEP if staked else P.DIM)
	InkUi.rule(self, o + Vector2(0, 310), 414, 0.6)
	if not paid:
		if t.kind == "poker":
			_btn("sit", 798, 440, 414, "Sit down  •  20 garlic", true, not busy() and purse() >= BUY)
		else:
			_btn("lay", 798, 440, 414, "Lay my bets", true, not busy() and purse() >= 1)
	_btn("off", 798, 494 if not paid else 440, 414, "No, call it off" if not paid else "Call it off", false, not busy())
	var y := 452 if not paid else 398
	var need := BUY if t.kind == "poker" else 1
	P.say(self, "Nothing of yours is staked yet." if not paid and purse() >= need else "You have %d garlic here: too little for this table." % purse() if not paid else "Your %d garlic lies on the table." % int(t.held), o + Vector2(0, y), 17, P.INK if purse() >= need or paid else P.RUST, false, 414)
	P.say(self, "Calling it off sends every stake back to its owner.", o + Vector2(0, y + 26), 16, P.DIM, false, 414)
	P.say(self, "So does the clock, when somebody does not answer.", o + Vector2(0, y + 50), 16, P.DIM, false, 414)


func _draw_off() -> void:
	P.sheet(self, Rect2(767, 112, 476, 300))
	P.say(self, "Called off", Vector2(798, 170), 36)
	P.say(self, "Somebody said no, or the 90 seconds ran out.", Vector2(798, 214), 18, P.DIM, false, 414)
	P.say(self, "The host sent %d garlic back to you." % int(t.payout) if int(t.payout) > 0 else "You had staked nothing.", Vector2(798, 246), 20, P.INK, false, 414)
	_btn("tables", 798, 330, 414, "Back to the tables", true)


func _draw_hand() -> void:
	if game == null:
		return
	var over: bool = t.phase == "settled"
	var mine: bool = not over and int(t.actor) == int(t.seat)
	var n: int = t.seats.size()
	_btn("view", 1112, 72, 150, "Sit back" if room.leaning() else "Lean in")
	for i in n:
		var p: int = PLACES[n][posmod(i - int(t.seat), n)]
		if p == 0:
			continue
		var q: Dictionary = t.seats[i]
		var at := slip_at(p)
		if p == 3:
			at.y = maxf(at.y, 150)
		InkUi.slip(self, Rect2(at, Vector2(256, 66)), p)
		var wide := P.say(self, name_of(i), at + Vector2(16, 28), 19, P.INK, false, 128)
		if int(t.dealer) == i:
			_dealer(at + Vector2(32 + wide, 22))
		P.say_left_of(self, "%d garlic" % int(q.stack), at + Vector2(240, 28), 18, P.INK)
		if int(t.actor) == i:
			InkUi.stroke(self, Rect2(at + Vector2(10, 36), Vector2(198, 26)), P.RED, p, 1.0, "house ")
			P.say(self, "Thinking   •   in pot %d" % int(q.committed), at + Vector2(22, 55), 16, P.PAPER)
			InkUi.progress(self, at + Vector2(230, 48), 13, clampf(left() / SECONDS, 0, 1))
		else:
			P.say(self, ("Put in %d" if over else "In pot %d") % int(q.committed), at + Vector2(16, 53), 16, P.DIM)
		if over and game.awards[p] > 0:
			P.say_left_of(self, "got %d" % game.awards[p], at + Vector2(206, 53), 16, P.DEEP)
			if game.awards[p] > game.paid[p]:
				_won(at + Vector2(254, -10))
	# Your own, on cloth.
	InkUi.cloth(self, Rect2(40, 514, 372, 192), true)
	var w0 := P.say(self, "You", Vector2(62, 560), 22, P.PAPER)
	if int(t.dealer) == int(t.seat):
		_dealer(Vector2(84 + w0, 553))
	P.say(self, "%d garlic" % int(_mine().stack), Vector2(62, 594), 24, P.COUNT)
	P.say(self, ("Put in %d" if over else "In pot %d") % int(_mine().committed), Vector2(62, 624), 17, P.PAPER, false, 166)
	if mine:
		InkUi.stroke(self, Rect2(54, 638, 150, 34), P.JADE, 2, 1.0, "house ")
		P.say(self, "Your turn", Vector2(124, 661), 18, P.INK, true)
	elif over and game.awards[0] > game.paid[0]:
		_won(Vector2(84, 662))
	for i in 2:
		P.card(self, Vector2(238 + i * 78, 540), game.holes[0][i], 72)
	P.say(self, load("res://scripts/holdem.gd").hand_name(game.holes[0] + game.board) if game.board.size() >= 3 else "Your cards", Vector2(313, 674), 20, P.PAPER, true, 160)
	InkUi.slip(self, Rect2(456, 514, 344, 90), 4)
	for i in 5:
		P.card(self, Vector2(466 + i * 66, 520), game.board[i] if i < game.board.size() else -1, 58)
	InkUi.slip(self, Rect2(816, 514, 434, 90), 6)
	P.say(self, "Staked   %d" % game.pot() if over else "Pot   %d" % int(t.pot), Vector2(838, 556), 24 if over else 30)
	P.say(self, "%s   •   blinds 1 and 2" % STREETS[clampi(int(t.street), 0, 4)], Vector2(838, 586), 16, P.DIM)
	if over:
		P.say_left_of(self, "Paid to you   %d" % int(t.payout), Vector2(1230, 556), 22, P.DEEP if int(t.payout) >= BUY else P.RUST)
		InkUi.slip(self, Rect2(456, 608, 794, 28), 8)
		var net_: int = int(t.payout) - BUY
		P.say(self, "You sat down with 20 garlic and the host paid out %d: %s." % [int(t.payout), "%d more" % net_ if net_ > 0 else "%d less" % -net_ if net_ < 0 else "even"], Vector2(853, 628), 18, P.INK, true, 770)
		_btn("tables", 690, 652, 326, "Back to the tables", true)
		return
	var owe := mini(int(t.call), int(_mine().stack)) if mine else 0
	if mine:
		P.say_left_of(self, "%d to call" % owe if owe else "Nothing to call", Vector2(1186, 556), 22, P.RUST if owe else P.DEEP)
	InkUi.progress(self, Vector2(1218, 549), 13, clampf(left() / SECONDS, 0, 1))
	P.say_left_of(self, "%d s" % ceili(left()), Vector2(1230, 586), 16, P.RUST if left() < 20 else P.DIM)
	InkUi.slip(self, Rect2(456, 608, 794, 28), 8)
	P.say(self, "A turn that is missed folds the hand." if mine else "%s to act" % name_of(int(t.actor)) if int(t.actor) >= 0 else "The host is counting", Vector2(853, 628), 18, P.INK, true, 770)
	if not mine:
		return
	var free := not busy()
	_seal("fold", Vector2(506, 677), 37, ["Fold"], P.NAVY, free)
	_seal("call" if owe else "check", Vector2(606, 677), 37, (["All in", "to call", str(owe)] if owe == int(_mine().stack) else ["Call", str(owe)]) if owe else ["Check"], P.RED, free)
	if int(t.raise_min) >= 0:
		if int(t.raise_min) <= _most():
			_sign("minus", Vector2(706, 677), free and bet > int(t.raise_min))
			_seal("raise", Vector2(782, 677), 37, ["Raise to" if int(t.call) + game.bets[0] > 0 else "Bet", str(bet)], P.NAVY, free)
			_sign("plus", Vector2(858, 677), free and bet < _most())
			_seal("half", Vector2(944, 677), 31, ["½ pot"], P.NAVY, free)
			_seal("pot", Vector2(1020, 677), 31, ["Pot"], P.NAVY, free)
		_seal("allin", Vector2(1204, 677), 37, ["All in", str(int(_mine().stack))], P.CLOTH, free)

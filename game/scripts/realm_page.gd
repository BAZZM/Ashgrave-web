extends RefCounted

## A war's server looked in on from the story, on the clan's own page and with its own pieces (world_hud_clan.gd draws them): the clan
## held there, its people and who of them is about, its power, its walls, vault and log, and the flags this player has met. Nothing on
## it can be asked for; the only buttons are for the line itself. What it shows is realm_session.gd's `view`, and it keeps nothing.
##
## A sealed realm can be come into (COME IN). Then the same page says so, shows the goods the server holds for this player beside the
## clan's vault, and the last receipts, and its buttons are orders (realm_session.gd `order`). WALK THERE goes out on that realm's land
## to gather (realm_walk.gd): the page is then opened with C and closed again without leaving.

const Clan := preload("res://scripts/clan.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const Barter := preload("res://scripts/realm_barter.gd")
const Pacts := preload("res://scripts/realm_pacts.gd")

## The clan's page holds this one, so this one only knows of it: two that hold each other are never let go.
var page: RefCounted:
	get: return _page.get_ref()
var h: Node
var _page: WeakRef
var _sure := false
var _barter: RefCounted
var _pacts: RefCounted  # allies, and what has befallen this player there
## How many go at a tap.
const AT_ONCE := 10
const GREEN := Color("#1B6B48")


func _init(owner_page: RefCounted) -> void:
	_page = weakref(owner_page)
	h = owner_page.h


func _s() -> RefCounted:
	return page._clan().session()


## What can be pressed, for the keyboard and the gamepad (desk_spots.gd).
func spots() -> Array:
	var out: Array = [_end().get_center(), page._back()] + ([_again().get_center()] if _second() != "" else [])
	if _s().inside():
		if _sub() != null:
			return [page._back()] + _sub().spots(page)
		for r: Rect2 in [_exchange(), _allies()] + ([_table()] if _seats() else []):
			out.append(r.get_center())
		for id: String in _acts():
			out.append(_acts()[id].get_center())
		for vault: bool in [true, false]:
			for i in _held(vault).size():
				out.append(_thing(vault, i).get_center())
	return out


func _exchange() -> Rect2:
	var power: Rect2 = page._power_slip()
	return Rect2(power.position.x, power.end.y + 16, power.size.x, 46)


func _allies() -> Rect2:
	return Rect2(_exchange().position + Vector2(0, 54), _exchange().size)


func _table() -> Rect2:
	return Rect2(page._people_slip().position.x, _exchange().position.y, page._people_slip().size.x, 46)


## The page that lies over the scroll, or null.
func _sub() -> RefCounted:
	return _barter if _barter != null else _pacts


## The Lantern House's door, which the shared table is behind (lantern_gate.gd). Far from Ballusbag nobody has made it yet.
func _gate() -> Node:
	if h.world.lantern == null and ResourceLoader.exists("res://scripts/lantern_gate.gd"):
		h.world.lantern = (load("res://scripts/lantern_gate.gd") as GDScript).new(h.world)
		h.get_parent().add_child(h.world.lantern)
	return h.world.lantern


func _seats() -> bool:
	return _gate() != null and _gate().shares()


## What the button to the table says: that somebody asks, or whose turn it is.
func _table_says() -> String:
	var t: Dictionary = _s().table_state()
	match t.get("phase", ""):
		"betting": return "TABLE    /    WAITING" if int(t.held) > 0 else "TABLE    /    YOU ARE ASKED"
		"playing": return "TABLE    /    YOUR TURN" if t.actor == t.seat else "TABLE    /    IN PLAY"
	return "SHARED TABLE"


func _end() -> Rect2:
	return Rect2(page._quit().position, Vector2(232, 42))


func _again() -> Rect2:
	return Rect2(_end().position + Vector2(246, 0), Vector2(140, 42))


## The button beside DISCONNECT: what it says, or "".
func _second() -> String:
	return "WALK THERE" if _s().inside() and _s().walk == null else "COME IN" if _s().may_enter() else "TRY AGAIN" if _s().state in ["lost", "stranger", "shut", "full"] else ""


## What can be asked of a sealed realm here and now, each with its button.
func _acts() -> Dictionary:
	var o: Vector2 = page._scroll().position + Vector2(34, 452)
	if _s().clan().is_empty():
		return {"found": Rect2(o, Vector2(230, 42)), "join": Rect2(o + Vector2(242, 0), Vector2(140, 42))}
	var out := {"leave": Rect2(o + Vector2(286, 0), Vector2(104, 42))}
	if int(_s().clan().stage) < Clan.TIERS.size() - 1:
		out["raise"] = Rect2(o, Vector2(168, 42))
	if _s().rising() != "":
		out["work"] = Rect2(o + Vector2(176, 0), Vector2(104, 42))
	elif not _broken().is_empty():
		out["mend"] = Rect2(o + Vector2(176, 0), Vector2(104, 42))
	return out


func _leads() -> bool:
	return _s().clan().get("members", {}).get(_s()._me, {}).get("rank", "") == "leader"


## The stretches not paid up to their strength.
func _broken() -> Array:
	var st: Dictionary = _s().clan()
	return Clan.edge(st).filter(func(k: String) -> bool: return Clan.wall(st, k)[2] < int(Clan.TIERS[Clan.wall(st, k)[0]].health))


## The goods in the clan's vault, or the player's own there: the server's word, both.
func _goods(vault: bool) -> Dictionary:
	return _s().clan().get("vault", {}).get("items", {}) if vault else _s().view.get("bag", {})


func _held(vault: bool) -> Array:
	return _goods(vault).keys().slice(0, 5)


func _thing(vault: bool, i: int) -> Rect2:
	return Rect2(page._scroll().position + Vector2(34 + i * 78, 328 if vault else 400), Vector2(74, 38))


func _act(what: String) -> void:
	var s := _s()
	var st: Dictionary = s.clan()
	var no := ""
	match what:
		"found":
			var land: Array = s.free_land()
			var crest: Dictionary = Run.data.clan  # its sign is a look; its name stays at home
			no = ("No free land is known near where you stand there" if s.walk == null else "No clan can hold the ground you stand on: walk on a way") if land.is_empty() else s.order({"do": "found", "name": page.name.strip_edges(), "gate": 0, "square": land[0], "vault_at": land[1],
				"mask": crest.get("mask", Clan.MASKS[page.mask]), "cord": crest.get("cord", Clan.CORDS.keys()[page.cord])})
		"join":
			page._type_code(func(typed: String) -> void: h._say(s.order({"do": "join", "code": typed.strip_edges().left(8)})))
			return
		"raise":
			var to := int(st.stage) + 1
			no = s.order({"do": "raise", "to": to, "keys": Clan.edge(st).filter(func(k: String) -> bool: return Clan.wall(st, k)[0] < to)})
		"mend": no = s.order({"do": "mend", "keys": _broken()})
		"work": s.hammering = not s.hammering
		"leave":
			if not _sure:
				_sure = true
				return
			no = s.order({"do": "leave" if _leads() else "quit"})
	_sure = false
	h._say(no)
	Sfx.ui("ui_close" if no != "" else "quest")


func press(pos: Vector2) -> void:
	if _sub() != null:
		if not _s().inside() or pos.distance_to(page._back()) < 36.0 or _sub().press(page, _s(), pos):
			_barter = null
			_pacts = null
		return
	if _s().inside():
		if _exchange().has_point(pos):
			_sure = false
			_barter = Barter.new(_s())
			return
		if _allies().has_point(pos):
			_sure = false
			_pacts = Pacts.new()
			return
		if _seats() and _table().has_point(pos):
			_sure = false
			_gate().share(_s())
			return
		for id: String in _acts():
			if h._tap(_acts()[id]).has_point(pos):
				_act(id)
				return
		for vault: bool in [true, false]:
			for i in _held(vault).size() if not _s().clan().is_empty() else 0:
				if _thing(vault, i).has_point(pos):
					var id: String = _held(vault)[i]
					var no: String = _s().order({"do": "take" if vault else "put", "id": id, "n": mini(AT_ONCE, int(_goods(vault)[id]))})
					h._say(no)
					Sfx.ui("ui_close" if no != "" else "coin")
					return
	_sure = false
	if pos.distance_to(page._back()) < 36.0:
		if _s().walk == null:
			_s().hang_up()
		h._close()
	elif h._tap(_end()).has_point(pos):
		_s().hang_up()
		h._say("Back in your own story. Nothing there was changed.")
	elif _second() != "" and h._tap(_again()).has_point(pos):
		if _second() == "COME IN":
			_s().enter()
			return
		if _second() == "WALK THERE":
			h._say(_s().walk_there())
			return
		_s().hang_up()
		_s().look_in()


func draw() -> void:
	var s := _s()
	s.frame()
	page._full = ""
	var st: Dictionary = s.clan()
	var p: Rect2 = page._scroll()
	var o := p.position
	page._paper(p)
	_draw_line(s, st)
	if not s.inside():
		_barter = null
		_pacts = null
	if _sub() != null:
		_sub().draw(page, s)
		if _barter != null:
			_draw_receipts(s, p, 528)
		InkUi.seal(h, page._back(), 22.0, "close", false, page.RED)
		return
	if s.inside():
		_draw_sealed(s, st, p)
		var count: int = s.view.get("offers", []).size()
		page._button(_exchange(), "EXCHANGE    /    %d OPEN" % count if count else "EXCHANGE", count > 0, 17)
		var asked: bool = s.view.get("pacts", []).any(func(r: Dictionary) -> bool: return r.relation == "invited")
		page._button(_allies(), "ALLIES    /    YOU ARE ASKED" if asked else "ALLIES AND EVENTS", asked, 17)
		if _seats():
			var says := _table_says()
			page._button(_table(), says, says.ends_with("ASKED") or says.ends_with("TURN"), 17)
	elif st.is_empty():
		_draw_none(s, p)
	else:
		page._title(st.name, o + Vector2(34, 72), 40, p.size.x - 110, page.INK, false)
		page._draw_stand(o, st)
		page._head("IN ITS VAULT", p, 318)
		var at := o + Vector2(34, 334)
		for id: String in st.vault.items.keys().slice(0, 5):
			page._picture(id, at + Vector2(16, 14), 34.0)
			at.x += 40.0 + page._ink(str(int(st.vault.items[id])), at + Vector2(38, 20), 17, page.INK, false) + 14.0
		if Clan.stored(st) == 0:
			page._ink("Nothing yet.", o + Vector2(34, 354), 17, page.DIM, false)
		_draw_flags(s, p, 394)
		page._head("VAULT LOG", p, 522)
		page._draw_log(st, o + Vector2(34, 552), 2, p.size.x - 68)
		page._draw_power(st, true)
		page._draw_people(st, s.view.get("here", []))
	page._button(_end(), "DISCONNECT", true, 17)
	if _second() != "":
		page._button(_again(), _second(), _second() in ["COME IN", "WALK THERE"], 15)
	InkUi.seal(h, page._back(), 22.0, "close", false, page.RED)


## In a sealed realm: the clan and its walls, the two heaps of goods, what can be asked, and the last receipts.
func _draw_sealed(s: RefCounted, st: Dictionary, p: Rect2) -> void:
	var o := p.position
	if st.is_empty():
		page._title("No clan there", o + Vector2(34, 72), 40, p.size.x - 110, page.INK, false)
		page._lines("Found one on %s, as %s, or join a friend's with their code. What is put in its vault comes from the goods the host gave you, or that you gather when you walk there." % ["the nearest free land" if s.walk == null else "the land you stand on", page.name.strip_edges()], o + Vector2(34, 122), 18, p.size.x - 72)
	else:
		page._title(st.name, o + Vector2(34, 72), 40, p.size.x - 110, page.INK, false)
		page._draw_stand(o, st)
		page._draw_power(st, true)
		page._draw_people(st, s.view.get("here", []))
	for vault: bool in [true, false] if not st.is_empty() else [false]:
		page._head("ITS VAULT: PRESS TO TAKE" if vault else "YOUR GOODS, KEPT BY THE HOST" if st.is_empty() else "YOUR GOODS, KEPT BY THE HOST: PRESS TO PUT IN", p, 318 if vault else 390)
		var held := _held(vault)
		for i in held.size():
			var at := _thing(vault, i)
			page._picture(held[i], at.position + Vector2(17, 19), 34.0)
			page._ink(str(int(_goods(vault)[held[i]])), at.position + Vector2(38, 25), 17, page.INK, false)
		if held.is_empty():
			page._ink("Nothing.", _thing(vault, 0).position + Vector2(0, 25), 17, page.DIM, false)
	var acts := _acts()
	for id: String in acts:
		page._button(acts[id], {"found": "FOUND A CLAN", "join": "JOIN", "raise": "RAISE WALLS", "mend": "MEND", "work": "STOP" if s.hammering else "HAMMER", "leave": "SURE?" if _sure else "LEAVE"}[id], id in ["found", "raise"] or id == "leave" and _sure, 15)
	var waits: int = s.orders.wait.size()
	var tell: String = page._note()
	if tell == "" and s.bound != "":
		tell = "You walk to %s there: %d m" % [s.bound, ceili(s.at_cm.distance_to(s._goal) * 0.01)]
	elif tell == "" and waits > 0 and not s.hammering:
		tell = "%d order%s on the way" % [waits, "" if waits == 1 else "s"]
	page._ink(tell, o + Vector2(34, 510), 14, page.RUST if page._note() != "" else page.DIM, false, p.size.x - 68)
	_draw_receipts(s, p, 528)


func _draw_receipts(s: RefCounted, p: Rect2, y: float) -> void:
	page._head("THE HOST'S RECEIPTS", p, y)
	var got: Array = s.orders.got.filter(func(r: Dictionary) -> bool: return r.c.do != "work")
	if got.is_empty():
		page._ink("None yet.", p.position + Vector2(34, y + 28), 15, page.DIM, false)
	for i in mini(got.size(), 3):
		var r: Dictionary = got[-1 - i]
		page._ink("%d. %s: %s" % [r.n, words(r.c, r.bag if r.ok else {}), "done" if r.ok else r.why], p.position + Vector2(34, y + 28 + i * 20), 15, GREEN if r.ok else page.RUST, false, p.size.x - 68)


## An order in a few words.
func words(c: Dictionary, came := {}) -> String:
	match c.do:
		"gather": return "gathered" if came.is_empty() else "gathered %d %s" % [int(came.values()[0]), page._label(came.keys()[0]).to_lower()]
		"put", "take": return "%s %d %s" % ["put in" if c.do == "put" else "took", int(c.get("n", 0)), page._label(c.get("id", "")).to_lower()]
		"found": return "founded %s" % c.get("name", "a clan")
		"offer_exchange": return "offer %d %s for %d %s" % [c.n, page._label(c.id), c.to, page._label(c.key)]
		"accept_exchange": return "accept #%d for %d %s" % [c.i, c.to, page._label(c.key)]
		"cancel_exchange": return "cancel offer #%d" % c.i
		"decline_exchange": return "decline offer #%d" % c.i
		"pact": return {"offer": "offered an alliance", "accept": "took an alliance"}.get(c.get("key", ""), "ended an alliance or its offer")
		"open_house": return "opened a table of %s" % ("hold’em" if c.get("key") == "poker" else "roulette")
		"house": return "at the table: %s" % {"ready": "sat down", "cancel": "called it off", "raise": "raise to %d" % int(c.get("to", 0)), "allin": "all in"}.get(c.get("key", ""), c.get("key", ""))
	return {"join": "joined a clan", "raise": "raised walls", "mend": "mended walls", "leave": "gave up the land", "quit": "left the clan"}.get(c.do, c.do)


func _draw_flags(s: RefCounted, p: Rect2, y: float) -> void:
	page._head("FLAGS YOU HAVE MET THERE", p, y)
	var flags: Array = s.view.get("flags", [])
	if flags.is_empty():
		page._ink("None yet. A flag is known once you have seen it.", p.position + Vector2(34, y + 36), 16, page.DIM, false, p.size.x - 68)
	for i in mini(flags.size(), 5):
		var f: Dictionary = flags[i]
		var at := p.position + Vector2(36 + i * 78, y + 14)
		InkUi.banner(h, Rect2(at, Vector2(48, 70)), Clan.CORDS[f.cord], f.mask)
		page._ink(f.name, at + Vector2(24, 86), 13, page.INK, true, 76)


## Nothing to show of a clan: why, in plain words.
func _draw_none(s: RefCounted, p: Rect2) -> void:
	var said: Array = {
		"asking": ["Asking...", "The host at %s is being asked what it knows of you." % s.at],
		"lost": ["No answer", "Nobody answers at %s. It is tried again every two seconds. Your own story is as you left it." % s.at],
		"stranger": ["Not known there", "The host at %s has never met you. " % s.at + ("It keeps a sealed realm. COME IN to stand there in your own clothes: everything you own stays in your story." if s.sealed else "Come into the shared war once and it will know you.")],
		"full": ["Sent away", s.why],
		"shut": ["Not from here", "%s is not on this machine. For now a host is only looked in on from the same computer." % s.at],
	}.get(s.state, ["No clan there", "The host knows you, but you are in no clan of its war."])
	page._title(said[0], p.position + Vector2(34, 72), 40, p.size.x - 110, page.INK, false)
	page._lines(said[1], p.position + Vector2(34, 122), 18, p.size.x - 72)
	if s.state == "in":
		_draw_flags(s, p, 240)


## The slip about the realm: whose word this is, how the line is, and who is looking. The Heir is the story's own, as they stand there.
func _draw_line(s: RefCounted, st: Dictionary) -> void:
	var r: Rect2 = page._realm_slip(true)
	var o := r.position
	InkUi.slip(h, r, 5)
	if not st.is_empty():
		InkUi.banner(h, Rect2(o + Vector2(201, 2), Vector2(76, 111)), Clan.CORDS[st.cord], st.mask)
	var bad: bool = s.state != "in"
	page._ink("SEALED REALM" if s.sealed else "HOSTED REALM", o + Vector2(18, 30), 18, InkUi.NAVY, false, 166)
	page._ink({"asking": "Asking", "in": "Friends only, no fair contest" if s.inside() else "Connected, looking only", "lost": "Line lost, trying again", "stranger": "Not known there", "shut": "Not on this machine", "full": "Sent away"}[s.state],
		o + Vector2(18, 52), 15, page.RUST if bad else page.DIM, false, 176)
	var heir := String(Run.data.get("pname", "")).strip_edges()
	page._ink("Heir  %s" % heir if heir != "" else "Unnamed Heir", o + Vector2(18, 81), 18, page.INK, false, 172)
	page._ink("Combat %d, your story's own" % Run.combat_level(), o + Vector2(18, 104), 15, page.DIM, false, 176)
	InkUi.rule(h, o + Vector2(18, 118), 264, 0.5)
	if not s.view.is_empty():
		var there := String(s.view.get("name", ""))
		page._ink("Known there as %s" % there if there != "" else "Known there by no name", o + Vector2(150, 146), 17, page.INK, true, 268)
		page._ink("%d about now" % int(s.view.get("on", 0)), o + Vector2(150, 168), 15, page.DIM, true, 268)
	page._ink("As it was when last heard." if bad and not st.is_empty() else "The host keeps this clan." if not st.is_empty() else "Nothing is known yet." if bad else "No clan of yours there.",
		o + Vector2(150, 194), 16, page.RUST if bad else page.INK, true, 268)
	var left: int = s.orders.wait.size() if s.orders != null and not s.inside() else 0
	if s.sealed:
		page._ink("%d order%s unanswered: come in to settle" % [left, "" if left == 1 else "s"] if left > 0 and s.may_enter() else "All goods here are kept by the host.", o + Vector2(150, 216), 16, page.RUST if left > 0 else page.DIM, true, 268)
		return
	page._ink("Your story waits, untouched.", o + Vector2(150, 216), 16, page.DIM, true, 268)

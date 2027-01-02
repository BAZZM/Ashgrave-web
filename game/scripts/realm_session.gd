extends RefCounted

## Who has the say over the clan on the clan's page (docs/p09/clans.md). One of these stands behind the page (overworld_clan.gd
## `session()`) and answers four things: whose word counts (`authority`), what the clan is (`clan`), what comes of an order (`submit`),
## and, in order, what became of each (`results`, `told`).
##
##   "local"  the clan in the story's save, by clan.gd's rules at once.
##   "live"   the shared war (war_online.gd, `--start=war`), which goes ahead of its server and is told of every order's end.
##   "look"   a war's server looked in on from the story. To read only: every order is refused, nobody is put on that
##            server's land, and what it says is kept here and nowhere else. Run.data is not written, not even to say that it was looked at.
##   "sealed" the same, come into (`enter`), when the server is a sealed realm (war_host.gd `--sealed`), which keeps everybody's goods
##            itself. The player stands there under their own name and in their own clothes, and brings nothing else (docs/UNIFIED_HEIR.md,
##            U1 to U6): no weapon, goods, garlic, clan or skill of the story is said, and Run.data is not written here either. Orders go
##            through `order`, numbered by realm_orders.gd; `submit`, which the story's own camp uses, is refused.
##            `walk_there` puts the hero on that realm's land (realm_walk.gd), where the host lets them gather: it counts what comes of it.
##            Friends and tests only: it is a private line on one machine, not a contest.
##
## What is kept between looks is the reference alone, in a file of its own (REFS): for each realm, by its own name, the key this
## player is known by there. A server never sees a key: it gives a number and gets a proof (war_host.gd `_proved`). Beside it, in a file of
## its own too (ORDERS), lie the orders given in sealed realms that have no receipt yet, and the last receipts.

const Clan := preload("res://scripts/clan.gd")
const Orders := preload("res://scripts/realm_orders.gd")
const PORT := 8044
const REFS := "user://realms.json"
const REFS_WEB := "ashgrave_realms_v1"
const ORDERS := "user://realm_orders.json"
const ORDERS_WEB := "ashgrave_realm_orders_v1"
## Where the shared war's own test save keeps the key it is known by (war_online.gd `_key`): whoever founded a clan there is that same
## person here, on their own machine. Read, never written.
const WAR_SAVE := "user://war_save.json"
const WAR_WEB := "ashgrave_war_online_v1"
## Milliseconds: nothing heard for so long is a lost line, and between two tries.
const QUIET := 8000
const RETRY := 2000
const ONLY := "You are only looking: nothing can be asked of this realm from here"
const APART := "That is your story's own, and this realm takes nothing from it"
## An answer that takes longer than this is asked for again on a new line, in ms. (A host whose disk refuses says nothing.)
const SLOW := 15000
## How fast the player walks there, in centimetres a second: a run on the land.
const PACE := 900.0

var ow: Node
## "" (not looking), "asking", "in", "lost", "stranger", "shut" (an address off this machine) or "full" (sent away: `why`).
var state := ""
## What the server last said (war_realm.gd `glance`), its clan put right by clan.gd. A lost line keeps it, `state` says so.
var view := {}
## [{"n", "do", "ok", "why", "by"}, ...]: how the last orders ended, in the order they did.
var results: Array = []
var told := Callable()  # told of each as it ends
var at := ""

var _n := 0
var _asked := {}  # the live war's order number -> [our number, what]
var _ws: WebSocketPeer
var _sent := false
var _heard := 0
var _retry := 0
var _ping := 0
var _due := 0  # by when the server must have answered what was last asked, or 0
var _keys: Array = []  # still to try on this realm
var _key := ""

## ---- In a sealed realm
var sealed := false  # the server says it is one
var why := ""
## The orders without a receipt and the last receipts, or null before a realm is known.
var orders: RefCounted
## Where the player stands there, in centimetres, and what they are walking to do.
var at_cm := Vector2.ZERO
var bound := ""  # in words, or ""
var hammering := false
var _want := false  # to be in, not only to look
var _in := false
var _step := "look"  # what the next proof is for
var _new := false  # nobody there has our proof yet: it goes along
var _again := false  # the same key once more
var _realm := ""
var _me := ""
var _epoch := 0
var _tick := 0
var _pushed := 0
var _goal := Vector2.INF
var _then: Array = []  # orders to give on getting there
var _walked := 0
var _backs := 0
var _said := 0
var _struck := 0
var _news := {"k": "clans", "all": [], "c": {}, "b": {}}  # all that was told of the clans on this line: the host only tells what changes
var _claims := {}  # clan id -> its squares, as far as the realm tells
var _poor := {}  # squares that were refused
## The land walked about in (realm_walk.gd), or null while it is only the page.
var walk: RefCounted
## Where the realm says things are to be gathered: id -> {x, z, mat, label, kind}; and which are bare, until when by its clock.
var spots := {}
var _bare := {}
var _clock := 0  # the realm's clock less this machine's, in seconds


func _init(owner_world: Node) -> void:
	ow = owner_world
	at = address()


# ---------------------------------------------------------------- whose word counts

func authority() -> String:
	return "sealed" if _want else "look" if state != "" else "live" if ow.raid != null and ow.raid.online else "local"


func looking() -> bool:
	return state != ""


func clan() -> Dictionary:
	return view.get("clan", {}) if looking() else Run.data.clan


## A detached view for presentation, without proofs, clan invitations or transport packets.
func screen_state() -> Dictionary:
	var source := authority()
	var remote := source in ["look", "sealed"]
	var active := state == "in" and (source != "sealed" or inside())
	var busy: bool = not _then.is_empty() or (orders != null and not orders.wait.is_empty())
	if source == "live":
		active = ow.raid.state == "in"
		busy = not ow.raid.vault_ready or not ow.raid._waiting.is_empty() or not ow.raid.vault_line.pending().is_empty()
	var c: Dictionary = view.get("clan", {}) if remote else Run.data.clan
	var public_clan := {}
	if not c.is_empty():
		public_clan = {"name": c.get("name", ""), "claims": c.get("claims", []),
			"vault": {"items": c.get("vault", {}).get("items", {})}}
	return {"version": 1, "authority": source, "state": state, "connected": active,
		"realm": view.get("realm", _realm) if remote else "", "me": _me if remote else Run.data.pid,
		"clan": public_clan, "bag": view.get("bag", {}) if remote else Run.data.mats,
		"traders": view.get("traders", []), "offers": view.get("offers", []),
		"pacts": view.get("pacts",[]) if _in else [], "history": view.get("history",[]) if _in else [],
		"pending": busy, "reason": why}.duplicate(true)


## House packets go through the persistent realm outbox, never a local story purse.
func table_state() -> Dictionary:
	if not _in or not sealed or not view.get("table") is Dictionary:
		return {}
	var v: Dictionary = view.table.duplicate(true)
	if not v.is_empty():
		v["pending"] = orders != null and not orders.wait.is_empty()
	return v


func pact(other: String, action: String, token := "") -> String:
	return order({"do":"pact","who":other,"key":action,"id":token})


func open_table(kind: String, peers: Array, bets := []) -> String:
	var c := {"do":"open_house","key":kind,"keys":peers}
	if not bets.is_empty():
		c["bets"] = bets
	return order(c)


func table_action(action: String, amount := 0, bets := []) -> String:
	var v := table_state()
	if v.is_empty() or v.pending:
		return "Wait for the current table"
	var c := {"do":"house","id":v.round,"i":v.revision,"key":action}
	if action=="raise":
		c["to"] = amount
	if not bets.is_empty():
		c["bets"] = bets
	return order(c)


## A live War result is asynchronous. A local result is final.
func submit(c: Dictionary, t: int) -> String:
	_n += 1
	var n := _n
	var who := authority()
	if who == "look":
		_end(n, c, ONLY, who)
		return ONLY
	if who == "sealed":
		# Whoever calls this moves the story's own goods when it is taken.
		_end(n, c, APART, "story")
		return APART
	if who == "local":
		var why := Clan.act(Run.data.clan, c, t)
		_end(n, c, why, who)
		return why
	if ow.raid.settled != _settled:
		ow.raid.settled = _settled
	var before: int = ow.raid._orders
	var no := Clan.act(Run.data.clan, c, t)
	if no == "" and ow.raid._orders > before:
		_asked[ow.raid._orders] = [n, c]
	else:
		_end(n, c, no, who)
	return no


## The live war's server has done its order i, or refused it.
func _settled(i: int, why: String) -> void:
	if _asked.has(i):
		_end(_asked[i][0], _asked[i][1], why, "live")
		_asked.erase(i)


func _end(n: int, c: Dictionary, no: String, by: String) -> void:
	results.append({"n": n, "do": c.get("do", ""), "ok": no == "", "why": no, "by": by})
	results = results.slice(-40)
	if told.is_valid():
		told.call(results.back())


# ---------------------------------------------------------------- looking in

static func address() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--war-at="):
			return a.trim_prefix("--war-at=").trim_prefix("ws://").trim_prefix("http://").strip_edges().get_slice("/", 0)
	return "127.0.0.1:%d" % PORT


## This machine only, for now: a line to anywhere else would want to be a private one first.
static func near(to: String) -> bool:
	var parts := to.split(":")
	return parts.size() == 2 and parts[0] in ["127.0.0.1", "localhost"] and parts[1].is_valid_int()


## Whether the page offers it: not in the live war, which is a server's already.
func offered() -> bool:
	return authority() == "local" and (not OS.has_feature("web") or Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--war-at=")))


func look_in() -> void:
	if authority() != "local":
		return
	view = {}
	sealed = false
	state = "asking" if near(at) else "shut"
	_retry = 0


## Back to the story's own clan, which nothing here has touched.
func hang_up() -> void:
	if walk != null:
		walk.over()
	if _ws != null:
		_ws.close()
	_ws = null
	state = ""
	view = {}
	_key = ""
	_keys = []
	_want = false
	sealed = false
	orders = null
	_realm = ""
	_out()


## Once a frame while the page is open.
func frame() -> void:
	if not state in ["asking", "in", "lost"]:
		return
	var t := Time.get_ticks_msec()
	if _ws == null:
		if t < _retry:
			return
		_ws = WebSocketPeer.new()
		_ws.inbound_buffer_size = 1 << 20
		_sent = false
		_heard = t
		_step = "look"
		_new = false
		_again = false
		if _ws.connect_to_url("ws://" + at) != OK:
			_drop(t)
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _sent:
				_sent = true
				_keys = []
				_key = ""
				_who(t)
			while _ws != null and _ws.get_available_packet_count() > 0:
				_heard = t
				var m: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
				if m is Dictionary:
					_hear(m)
			if t >= _ping:
				_ping = t + 2000
				_say({"k": "p", "t": t})
		WebSocketPeer.STATE_CLOSED:
			_drop(t)
			return
		_:
			pass
	if _in:
		_live(t)
	if _ws != null and (t - _heard > QUIET or _due > 0 and t > _due):  # (a server older than "who" answers pings and nothing else)
		_drop(t)


func _who(t: int) -> void:
	_due = t + QUIET
	_say({"k": "who"})


func _say(m: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(m))


func _drop(t: int) -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	_due = 0
	_out()
	_retry = t + RETRY
	state = "lost"


func _hear(m: Dictionary) -> void:
	match "stranger" if m.get("k") == "glance" and m.get("known") != true else m.get("k"):
		"realm":
			if not m.get("realm") is String or not m.get("n") is String:
				return
			sealed = m.get("sealed") == true
			if _want and (not sealed or _realm != "" and _realm != m.realm):
				# An open war takes its players' word for their goods: it is played on its own test save. And nobody asked to come into another realm.
				_want = false
				_step = "look"
			if _step == "look" and not _again:
				if _key == "":
					_keys = _known(m.realm)
				_key = _keys.pop_front()
			_again = false
			var seal := _key.sha256_text()
			var id := "p" + seal.left(12)
			if _realm != m.realm or _me != id:
				orders = null  # kept on disk under their own realm and name
			_realm = m.realm
			_me = id
			var say := {"k": _step, "id": id, "v": seal if _new or _step == "look" and _keys.is_empty() and not _refs().has(m.realm) else "",
				"p": Crypto.new().hmac_digest(HashingContext.HASH_SHA256, seal.to_utf8_buffer(), ("%s|%s|%s" % [m.n, m.realm, id]).to_utf8_buffer()).hex_encode()}
			_say(say.merged(heir()) if _step == "hi" else say)
		"stranger":
			if _step == "hi":
				return  # said again before we were in
			if not _keys.is_empty():
				_who(Time.get_ticks_msec())
			elif _want and m.k == "glance":
				_new = true
				_come_in()
			elif _want and not _new:
				# The key was kept and the realm has never heard of it: it goes along this once.
				_new = true
				_again = true
				_who(Time.get_ticks_msec())
			else:
				_want = false
				state = "stranger"
				_ws.close()
				_ws = null
		"glance":
			_due = 0
			m.erase("k")
			m["clan"] = Clan.clean(m.get("clan"))
			m["name"] = str(m.get("name", "")).left(16)
			m["here"] = m.here if m.get("here") is Array else []
			m["flags"] = (m.flags if m.get("flags") is Array else []).filter(func(f: Variant) -> bool:
				return f is Dictionary and f.get("name") is String and f.get("mask") in Clan.MASKS and f.get("cord") in Clan.CORDS)
			m["bag"] = Orders._goods(m.get("bag"))
			_market(m)
			view = m
			if _key != "" and _refs().get(m.get("realm"), "") != _key:
				_keep(String(m.realm), _key)
			if sealed:
				_book()
				_bare = m.bare if m.get("bare") is Dictionary and m.bare.values().all(func(t: Variant) -> bool: return t is float or t is int) else {}
				_clock = int(m.get("at", 0)) - int(Time.get_unix_time_from_system())
			if not _want or _in:
				state = "in"
			elif _step == "look":
				_come_in()
		"in": _entered(m)
		"full":
			why = str(m.get("why", "")).left(120)
			_want = false
			_out()
			state = "full"
			_ws.close()
			_ws = null
		"r":
			if _in and m.get("realm") == _realm:
				_receipt(m)
		"back":
			if _in:
				_epoch = int(m.get("n", 0))
				at_cm = Vector2(float(m.get("x", 0)), float(m.get("z", 0)))
				_backs += 1
				if walk != null:
					walk._told_by(m, Time.get_ticks_msec())
				if _backs > 3 and _goal != Vector2.INF:
					_stop("The way there is shut")
		"clans":
			for cid: String in _claims.keys():
				if not cid in m.get("all", []):
					_claims.erase(cid)
			_news.all = m.get("all", [])
			for cid: String in _news.c.keys():
				if not cid in _news.all:
					_news.c.erase(cid)
					_news.b.erase(cid)
			for cid: String in m.get("c", {}):
				_claims[cid] = m.c[cid].get("claims", [])
				_news.c[cid] = m.c[cid]
			_news.b.merge(m.get("b", {}), true)
			if walk != null and _in:
				walk._told_by(m, Time.get_ticks_msec())
		"s":
			_seen(m)
			if walk != null and _in:
				walk._told_by(m, Time.get_ticks_msec())
		"p":
			if walk != null:
				walk._told_by(m, Time.get_ticks_msec())


# ---------------------------------------------------------------- in a sealed realm

## Whether the page offers to come in.
func may_enter() -> bool:
	return sealed and not _want and state in ["in", "stranger"] and near(at)


## Come in as the story's Heir, in looks alone. `state` says how it went, `inside` when it is done.
func enter() -> void:
	if not may_enter():
		return
	_want = true
	_retry = 0
	var known := state == "in" and _ws != null
	state = "asking"
	if known:
		_come_in()


func inside() -> bool:
	return _in


## All that a realm is told of the story: a name and what is worn, which it draws. Not the weapon, which is no look of its own.
static func heir() -> Dictionary:
	var eq: Dictionary = Run.data.equipped
	return {"name": String(Run.data.get("pname", "")), "w": "", "r": "", "run": "",
		"wear": [Items.stand_in(String(eq.get("helm", ""))), Items.stand_in(String(eq.get("armour", "")))]}


## The line has shown who we are as one who looks; now to stand there. The key is on disk first: lost, it would be somebody else's.
func _come_in() -> void:
	if _refs().get(_realm, "") != _key and not _keep(_realm, _key):
		_want = false
		state = "full"
		why = "This machine could not write down who you are there"
		_ws.close()
		_ws = null
		return
	_step = "hi"
	_who(Time.get_ticks_msec())


func _entered(m: Dictionary) -> void:
	_due = 0
	_in = true
	state = "in"
	_epoch = int(m.get("n", 0))
	_tick = int(m.get("t", 0))
	_pushed = _tick
	at_cm = Vector2(float(m.get("x", 0)), float(m.get("z", 0)))
	_claims = {}
	_news = {"k": "clans", "all": [], "c": {}, "b": {}}
	spots = {}
	for p: Variant in m.get("spots", []):
		if p is Array and p.size() == 6 and p[0] is String and Orders._whole(p[1]) and Orders._whole(p[2]):
			spots[p[0]] = {"x": int(p[1]), "z": int(p[2]), "mat": str(p[3]), "label": str(p[4]).left(24), "kind": str(p[5])}
	view["bag"] = Orders._goods(m.get("bag"))
	_book()
	orders.line_up(int(m.get("seq", 0)))
	_write()
	if walk != null:
		walk.come_in(m)


## Out of it, for now or for good: what was asked and not answered stays written down.
func _out() -> void:
	_in = false
	view.erase("traders")
	view.erase("table")
	view.erase("history")
	view.erase("pacts")
	view.erase("offers")
	hammering = false
	_goal = Vector2.INF
	_then = []
	bound = ""
	if orders != null:
		orders.line_down()
	if walk != null:
		walk.lost()


## ---- Walking about in it

## "" when the land of this realm may be walked from here, else why not.
func walk_why() -> String:
	if not _in:
		return "You are not in this realm"
	if walk != null:
		return "You walk there already"
	if ow.raid != null and ow.raid.on() or ow.duel != null or ow.war != null or ow.get_meta("racing", false):
		return "Finish what you are at in your story first"
	return "" if bound == "" else "You are on your way already"


## The hero stands in the realm where its host says, and the story waits (realm_walk.gd).
func walk_there() -> String:
	var no := walk_why()
	if no != "":
		return no
	walk = (load("res://scripts/realm_walk.gd") as GDScript).new(ow, self)
	walk.come_in({"id": _me, "n": _epoch, "x": at_cm.x, "z": at_cm.y, "t": _tick})
	ow.hud._close()
	walk._told_by(_news.duplicate(true), Time.get_ticks_msec())
	return ""


## Seconds until a spot has something again, 0 when it has.
func bare_for(spot: String) -> int:
	return maxi(int(_bare.get(spot, 0)) - _clock - int(Time.get_unix_time_from_system()), 0)


## One order to the realm. Returns "" when it is numbered and written down, or the player has set out to where it can be given; else
## why not. What became of it comes as a receipt: `told`, `results` and `orders.got`.
func order(c: Dictionary) -> String:
	if not _in:
		return "You are not in this realm"
	c = Orders.clean(c)
	if c.is_empty():
		return Orders.SENSELESS
	# On foot the player goes there, and the realm says so when they have not.
	var to := _place(c) if walk == null else Vector2.INF
	if to == Vector2.INF or to.distance_to(at_cm) < 5.0:
		return _give(c)
	if _goal != Vector2.INF and _goal.distance_to(to) > 5.0:
		return "You are on your way already"
	_goal = to
	_then.append(c)
	_walked = Time.get_ticks_msec()
	_backs = 0
	bound = "the land" if c.do in ["found", "claim", "unclaim"] else "the vault"
	return ""


func _give(c: Dictionary) -> String:
	var n: int = orders.add(c)
	if not _write():
		orders.forget(n)
		return "It could not be written down, so it was not asked"
	return ""


## Where an order has to be given from, or INF for anywhere. The realm's own word on it is final.
func _place(c: Dictionary) -> Vector2:
	var st := clan()
	match c.do:
		"found", "claim", "unclaim":
			return (Vector2(c.square[0], c.square[1]) + Vector2(0.5, 0.5)) * 2000.0 if c.has("square") else Vector2.INF
		"put", "take", "work":
			if st.is_empty():
				return Vector2.INF
			var home := Rect2(Vector2(st.claims[0][0], st.claims[0][1]) * 2000.0, Vector2(2000, 2000)).grow(-200.0)
			return at_cm.clamp(home.position, home.end)
	return Vector2.INF


## Everything of a second in there: the walk, the hammer, and the next order on its way.
func _live(t: int) -> void:
	if _goal != Vector2.INF and t >= _walked + 100:
		var d := _goal - at_cm
		at_cm = (at_cm + d.limit_length(PACE * minf((t - _walked) * 0.001, 0.3))).round()
		_walked = t
		_say({"k": "f", "x": int(at_cm.x), "z": int(at_cm.y), "yaw": 0, "up": 0, "dx": 0, "dz": 0, "n": _epoch, "s": _tick, "b": 0})
		if at_cm.distance_to(_goal) < 5.0:
			var due := _then
			_stop("")
			for c: Dictionary in due:
				_give(c)
	if hammering and orders.wait.is_empty() and _goal == Vector2.INF and t >= _struck + 900:
		_struck = t
		var k := rising()
		if k == "" or order({"do": "work", "key": k, "n": 200}) != "":
			hammering = false
	var m: Dictionary = orders.next()
	if not m.is_empty():
		_said = t
		_say({"realm": _realm}.merged(m))
	elif orders.on_its_way() != 0 and t - _said > SLOW:
		_drop(t)


func _stop(no: String) -> void:
	for c: Dictionary in _then if no != "" else []:
		_end(0, c, no, "sealed")
	_goal = Vector2.INF
	_then = []
	bound = ""


## The first stretch or building that is paid for and not up, or "".
func rising() -> String:
	var st := clan()
	if st.is_empty():
		return ""
	for k: String in Clan.edge(st):
		if Clan.wall(st, k)[1] < Clan.wall(st, k)[2]:
			return k
	for k: String in st.harm:
		if int(st.harm[k][1]) < int(st.harm[k][2]):
			return k
	return ""


func _receipt(m: Dictionary) -> void:
	var r: Dictionary = orders.hear(m)
	_write()
	if r.is_empty():
		return
	# What is in the bag and the vault now is the server's to say, and it does within a second (`glance`).
	if r.c.do == "found" and not r.ok:
		_poor[r.c.square] = true
	if walk != null:
		walk.receipt(r)
	_end(r.n, r.c, "" if r.ok else r.why if r.why != "" else "Refused", "sealed")


## Keep quotes between their participants. Rebuild from the latest host snapshot.
func _market(m: Dictionary) -> void:
	var people: Variant = m.get("traders")
	var quotes: Variant = m.get("offers")
	m["traders"] = []
	m["offers"] = []
	if not sealed or not _in or not people is Array or not quotes is Array:
		return
	var peers := {}
	for p: Variant in people:
		if p is Dictionary and p.get("id") is String and p.get("name") is String and p.id != _me and not peers.has(p.id):
			peers[p.id] = true
			m.traders.append({"id": p.id, "name": p.name.left(16)})
	for q: Variant in quotes:
		if not q is Dictionary or not q.get("maker") is String or not q.get("who") is String:
			continue
		if not (q.maker == _me and peers.has(q.who) or q.who == _me and peers.has(q.maker)):
			continue
		var terms: Dictionary = Orders.clean({"do": "accept_exchange", "who": q.maker, "i": q.get("seq"),
			"id": q.get("id"), "n": q.get("n"), "key": q.get("key"), "to": q.get("to")})
		if not terms.is_empty():
			m.offers.append({"maker": q.maker, "who": q.who, "seq": terms.i, "id": terms.id, "key": terms.key, "n": terms.n, "to": terms.to})


func _seen(m: Dictionary) -> void:
	_tick = int(m.get("t", 0))
	if not _in:
		return
	# What a blow moved the player by, and where they stood up again.
	for h: Variant in m.get("m", []):
		if h is Array and h.size() == 3 and int(h[0]) > _pushed:
			_pushed = int(h[0])
			at_cm += Vector2(float(h[1]), float(h[2]))
	for e: Variant in m.get("e", []):
		if e is Dictionary and e.get("e") == "downed" and e.get("p") == _me and e.has("n"):
			_epoch = int(e.n)
			at_cm = Vector2(float(e.get("tx", 0)), float(e.get("tz", 0)))
			_stop("You were struck down there")


## The nearest land to where the player stands there that a clan could hold, as far as is known: [square, where the vault goes], or [].
func free_land() -> Array:
	if walk != null and not _sound(Clan.square_at(at_cm.x * 0.01, at_cm.y * 0.01)):
		return []
	var held := {}
	for cid: String in _claims:
		for q: Array in _claims[cid]:
			held[[int(q[0]), int(q[1])]] = true
	var mid: Array = Clan.square_at(at_cm.x * 0.01, at_cm.y * 0.01)
	for far in 12 if walk == null else 1:
		for dx in range(-far, far + 1):
			for dz in range(-far, far + 1):
				var q := [int(mid[0]) + dx, int(mid[1]) + dz]
				if maxi(absi(dx), absi(dz)) == far and not held.has(q) and not _poor.has(q) and _sound(q):
					return [q, [q[0] * 20 + 6, q[1] * 20 + 13]]
	return []


## The land's own say on a square, as for a camp of the story (overworld_clan.gd `site_why`), with nothing of the story's asked.
static func _sound(q: Array) -> bool:
	var a := Vector2(q[0], q[1]) * Clan.SQUARE
	if (a + Vector2(10, 10)).distance_to(Land.VILLAGE) < Land.WALL_R + 16.0:
		return false
	for i in 5:
		for j in 5:
			var o := a + Vector2(i, j) * 5.0
			if not Land.in_bounds(o.x, o.y) or Land.is_water(o.x, o.y) or Land.on_bridge(o.x, o.y) or Land.road_dist(o.x, o.y) < 2.5 or o.distance_to(Land.TOWER) < 40.0:
				return false
	return not Land.PLACES.any(func(pl: Dictionary) -> bool: return Rect2(a, Vector2.ONE * Clan.SQUARE).grow(float(pl.r) + 3.0).has_point(pl.pos))


## The orders kept for who we are in this realm. Another key's are another person's.
func _book() -> void:
	if orders != null:
		return
	orders = Orders.new()
	var d: Variant = _read(ORDERS, ORDERS_WEB)
	var mine: Variant = d.realms.get("%s %s" % [_realm, _me]) if d is Dictionary and d.get("realms") is Dictionary else null
	if mine is Dictionary:
		orders.from_dict(mine)


func _write() -> bool:
	var d: Variant = _read(ORDERS, ORDERS_WEB)
	var all: Dictionary = d.realms if d is Dictionary and d.get("realms") is Dictionary else {}
	all["%s %s" % [_realm, _me]] = orders.to_dict()
	return _store(ORDERS, ORDERS_WEB, {"v": 1, "realms": all})


## The keys worth trying in a realm, likeliest first; the last is a new one that is kept only once somebody there knows it.
func _known(realm: String) -> Array:
	var out: Array = []
	if _refs().has(realm):
		return [_refs()[realm]]
	# (The key of the war's test save opens no sealed realm: that game cannot come into one.)
	var war: Variant = _read(WAR_SAVE, WAR_WEB) if not sealed else null
	if war is Dictionary and war.get("settings") is Dictionary and String(war.settings.get("war_key", "")).length() >= 16:
		out.append(String(war.settings.war_key))
	out.append(Crypto.new().generate_random_bytes(16).hex_encode())
	return out


static func _read(file: String, web: String) -> Variant:
	if OS.has_feature("web"):
		return JSON.parse_string(str(JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||'0'}catch(e){return '0'}})()" % web, true)))
	if not FileAccess.file_exists(file):
		file += ".new"  # a stop between the two halves of `_store`
	return JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null


static func _refs() -> Dictionary:
	var d: Variant = _read(REFS, REFS_WEB)
	return d.realms if d is Dictionary and d.get("realms") is Dictionary else {}


static func _keep(realm: String, key: String) -> bool:
	var all := _refs()
	all[realm] = key
	return _store(REFS, REFS_WEB, {"v": 1, "realms": all})


## True when it is there. Written beside the old one first, so that a stop halfway loses neither.
static func _store(file: String, web: String, what: Dictionary) -> bool:
	var text := JSON.stringify(what)
	if OS.has_feature("web"):
		return JavaScriptBridge.eval("(function(){try{localStorage.setItem('%s', %s);return 1}catch(e){return 0}})()" % [web, JSON.stringify(text)], true) == 1
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	if f == null or not f.store_string(text):
		return false
	f.close()
	return DirAccess.rename_absolute(file + ".new", file) == OK

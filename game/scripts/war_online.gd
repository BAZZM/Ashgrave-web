extends "res://scripts/raid.gd"

## The shared war (war_host.gd) as one player's game shows it: on the test save `--start=war` this stands where raid.gd does
## on the raid test's. The rules are the server's. Here is a copy of what it last said, the hero's feet sent to it ten times
## a second, and what the hero does asked of it. `--war-at=ADDRESS` names the server (host:port, or the friends' link); a page
## joins the server it came from.
##
## The copy's clock runs ahead by the way there and back, so that a guard raised on the tick the ink shows arrives on that
## tick. Other people are drawn a moment behind, between two places the server gave for them.

const Ward := preload("res://scripts/ward.gd")
const Fame := preload("res://scripts/war_fame.gd")
const O := Rules.ONLINE
## How far behind the newest word others are drawn, in seconds.
const BEHIND := 0.15
const RETRY := 2000
## Nothing heard for this long is a lost line, in ms.
const QUIET := 8000
const NAMES := 30.0
const RIM := Color("#0D0F1A")

var id := ""
## The way there and back in seconds: the quickest of the last few.
var rtt := 0.1
var state := "joining"  # joining | in | full
var why := ""
## Fight commands and orders the server has refused, for the check.
var refused: Array = []
## The check's ear: called with every event.
var heard := Callable()
## Told (number, "" or why not) as the server is done with each order (realm_session.gd).
var settled := Callable()
var _stoned := {}  # player id: the tick (ms) from which downing them leaves a whetstone again

var _ws: WebSocketPeer
var _at := ""
var _retry := 0
var _heard := 0
var _next_ping := 0
var _trips: Array = []
var _ahead := -INF  # the server's clock less this one's, in seconds
var _epoch := 0
var _pushed := 0  # the last tick whose shove was taken over
var _next_feet := 0
var _trail := {}  # id -> [[server seconds, x, z, up]]
var _worn := {}  # id -> what the figure wears
var _guess := {}  # what the hero has begun that the server has not told of yet
var _guard := {}
var vault_line := preload("res://scripts/war_vault.gd").new()
var vault_ready := false  # refreshed by the first confirmed clan snapshot
var _run := str(Time.get_unix_time_from_system()) + str(randi())  # which run of the game its orders' numbers are of
var _orders := 0
var _waiting := {}  # order number -> the command, until the server has done it
var _looks := {}  # clan id -> how its camp was last drawn
var _cloths := {}
var _known := {}
## The game clan whose raiders are at the hero's camp, or "".
var raiders := ""
var _clan_news := {}  # clan id -> what the server last said of it
var _view := {}
var _nodes := {}  # cannon id -> node
var _kit: Array = []
var _next_kit := 0
var _mine := ""  # the hero's clan
var _greeted := false


func _init(owner_world: Overworld) -> void:
	super(owner_world)
	online = true
	calls = false
	sim = Sim.new()
	sim.setup(_world().merged({"seed": 1, "nodes": []}))
	fight = Fight.new(self, "")
	_at = _address()
	Clan.watch = _ordered
	ow.clan.land.others = []


## Release the global order hook and observers before the world and renderer go away.
func let_go() -> void:
	if Clan.watch == _ordered:
		Clan.watch = Callable()
	heard = Callable()
	settled = Callable()
	if _ws != null:
		_ws.close()
		_ws = null
	super.let_go()


static func _address() -> String:
	var to := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--war-at="):
			to = a.trim_prefix("--war-at=")
	if to == "" and OS.has_feature("web"):
		return str(JavaScriptBridge.eval("(location.protocol=='https:'?'wss://':'ws://')+location.host+'/war'", true))
	to = to.strip_edges().trim_suffix("/")
	if to == "":
		to = "127.0.0.1:%d" % int(O.port)
	if to.begins_with("ws://") or to.begins_with("wss://"):
		return to
	if to.begins_with("https://"):
		return "wss://" + to.trim_prefix("https://").get_slice("/", 0) + "/war"
	return "ws://" + to.trim_prefix("http://").get_slice("/", 0) + "/war"


func on() -> bool:
	return state == "in"


func figure(who: String) -> FighterVisual:
	return ow.hero if who == id else _figs.get(who)


func where(who: String) -> Vector3:
	return ow.hero_pos if who == id else (_figs[who] as Node3D).position if _figs.has(who) else _spot(Vector2i(sim.players[who].x, sim.players[who].z))


## No wild things at all: the danger here is other people.
func guards_land(_home: Vector3) -> bool:
	return true


func mine() -> Dictionary:
	return ow.clan.state()


## How many people are in sight, the hero not counted, and not the game's own guards.
func folk() -> int:
	return sim.players.keys().filter(func(k: String) -> bool: return k != id and k.begins_with("p")).size()


# ---------------------------------------------------------------- the line to the server

func _now() -> float:
	return Time.get_ticks_msec() * 0.001


func _say(m: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(m))


func _key() -> String:
	if String(Run.data.settings.get("war_key", "")).length() < 16:
		Run.data.settings["war_key"] = Crypto.new().generate_random_bytes(16).hex_encode()
		Run.save()
	return Run.data.settings.war_key


func _worn_now() -> Array:
	var eq: Dictionary = Run.data.equipped
	return [Items.stand_in(String(eq.get("weapon", ""))), String(eq.get("ranged", "")), [Items.stand_in(String(eq.get("helm", ""))), Items.stand_in(String(eq.get("armour", "")))], String(Run.data.pname)]


func _line(t: int) -> void:
	if _ws == null:
		if state == "full" or t < _retry:
			return
		_ws = WebSocketPeer.new()
		_ws.inbound_buffer_size = 1 << 20
		_heard = t
		_greeted = false
		if _ws.connect_to_url(_at) != OK:
			_lost(t)
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _greeted:
				_greeted = true
				ow.clan.me()
				_kit = _worn_now()
				_say({"k": "hi", "key": _key(), "name": Run.data.pname, "w": _kit[0], "r": _kit[1], "wear": _kit[2], "run": _run})
				_next_ping = 0
			while _ws != null and _ws.get_available_packet_count() > 0:
				_heard = t
				var m: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
				if m is Dictionary:
					_told_by(m, t)
			if t >= _next_ping:
				_next_ping = t + (400 if _trips.size() < 4 else 2000)
				_say({"k": "p", "t": t})
			if _ws != null and t - _heard > QUIET:
				_lost(t)
		WebSocketPeer.STATE_CLOSED:
			_lost(t)
		_:
			if t - _heard > QUIET * 2:
				_lost(t)


func _lost(t: int) -> void:
	vault_ready = false
	if state == "in":
		_alarm("THE WAR IS OUT OF REACH", "Trying the server again.")
	if state != "full":
		state = "joining"
	if _ws != null:
		_ws.close()
	_ws = null
	_retry = t + RETRY
	_ahead = -INF
	_trips = []
	_clan_news = {}
	_guess = {}
	_guard = {}
	_gone_all()


func _gone_all() -> void:
	for who: String in _figs.keys():
		_off(who)
	sim.players = {}
	sim.shots = []
	for a: int in fight._arrows.keys():
		fight._arrow_gone(a)
	_view = {}
	_trail = {}
	raiders = ""


func _told_by(m: Dictionary, t: int) -> void:
	match String(m.get("k", "")):
		"in":
			state = "in"
			id = m.id
			Run.data.pid = id
			fight.me = id
			_epoch = int(m.n)
			_pushed = 0
			_push = Vector3.ZERO
			sim.tick = 0
			_again(m)
			vault_ready = false
			var retry := vault_line.resume(m)
			if not retry.is_empty():
				_say(retry)
			if vault_line.warn != "":
				Run.captions.append(vault_line.warn)
			_looks = {"": 0}
			var to := _spot(Vector2i(int(m.x), int(m.z)))
			if to.distance_to(ow.hero_pos) > 1.0:
				_put(to)
			_alarm("THE WAR", "You are in. Everyone you meet out here is a real person, or the guard of a camp worth robbing.")
			if not ow.clan.has():
				Run.captions.append("Open the clan page (C): plant a banner on free land, or join a friend with their clan's code.")
			if String(Run.data.pname).begins_with("Wanderer-"):
				Run.captions.append("People know you as %s here. NAME at the top changes that." % Run.data.pname)
		"full":
			state = "full"
			why = String(m.get("why", ""))
			_lost(t)
		"p":
			_trips.append(clampf((t - float(m.get("t", t))) * 0.001, 0.0, 1.0))
			_trips = _trips.slice(-5)
			rtt = _trips.min()
		"back":
			_epoch = int(m.n)
			_push = Vector3.ZERO
			_put(_spot(Vector2i(int(m.x), int(m.z))))
		"no":
			_refused(int(m.i), String(m.why))
		"vault":
			if m.get("realm") == vault_line.realm and m.get("member") == id and m.get("receipt") is Dictionary:
				vault_line.finish(m.receipt)
				if vault_line.warn != "":
					Run.captions.append(vault_line.warn)
		"clans": _clans(m)
		"s": _snapshot(m)


func _refused(i: int, no: String) -> void:
	if not _waiting.has(i):
		return
	var c: Dictionary = _waiting[i]
	_waiting.erase(i)
	refused.append([c.get("do", ""), no])
	if settled.is_valid():
		settled.call(i, no)
	# What moved between the bag and the vault goes back.
	if c.get("do", "") == "put":
		Run.add_mat(c.id, int(c.n))
	elif c.get("do", "") == "take":
		Run.add_mat(c.id, -mini(int(c.n), Run.mat(c.id)))
	for q: String in c.get("paid", {}):
		Run.add_mat(q, maxi(int(c.paid[q]), -Run.mat(q)))
	Run.captions.append(ow.clan.said(no) + ".")
	Sfx.ui("ui_close")


## The line is back: what the server did of the orders under way is settled, the rest is asked again.
func _again(m: Dictionary) -> void:
	for no: Array in m.get("nos", []):
		_refused(int(no[0]), String(no[1]))
	var left: Array = _waiting.keys()
	left.sort()
	for i: int in left:
		if i <= int(m.get("a", 0)):
			_waiting.erase(i)
			if settled.is_valid():
				settled.call(i, "")
		else:
			_send_order(i)


func _put(to: Vector3) -> void:
	ow.hero_pos = to
	ow.terrain._update_chunks(true)
	ow.mover._relocate(to, "war")


# ---------------------------------------------------------------- the clans

## Told of everything clan.gd has done in this game: what was done to the hero's own clan is asked of the server too.
func _ordered(s: Dictionary, c: Dictionary) -> void:
	if state == "full" or not is_same(s, Run.data.clan) or c.get("do", "") in ["rest", "died"] or state != "in" and c.get("do", "") == "work":
		return
	order(c)
	if c.get("do", "") in ["build", "down", "swap"]:
		_looks["own"] = _look_of(mine())  # the builder draws it itself


func order(c: Dictionary) -> void:
	_orders += 1
	c = c.duplicate(true)
	c.erase("by")
	c.erase("by_name")
	c.erase("taken")
	_waiting[_orders] = c
	_send_order(_orders)


## Without a line it waits for the next one.
func _send_order(i: int) -> void:
	if state != "in":
		return
	var c: Dictionary = _waiting[i].duplicate()
	c.erase("paid")
	c.erase("own")
	_say({"k": "o", "i": i, "c": c})


func transfer(item: String, n: int, inward: bool) -> String:
	if state != "in":
		return "Reconnect before moving goods"
	if not vault_ready or not _waiting.is_empty():
		return "Waiting for your clan's current vault"
	var row := vault_line.begin(item, n, inward)
	if not row.is_empty():
		_say(row)
	return vault_line.warn


func join(code: String) -> void:
	if state == "in" and code.strip_edges() != "":
		order({"do": "join", "code": code.strip_edges().left(8)})


## How a camp looks from outside, to draw it again only when that changes.
func _look_of(s: Dictionary) -> int:
	var walls := {}
	for k in s.walls:
		walls[k] = [s.walls[k][0], ow.clan.harm.share(s.walls[k][1], int(Clan.TIERS[s.walls[k][0]].health))]
	var harm := {}
	for k in s.harm:
		harm[k] = ow.clan.harm.share(s.harm[k][1], int(Clan.BUILT[s.harm[k][0]]))
	return hash([s.name, s.mask, s.cord, s.claims, s.gate, s.vault.at, s.stage, walls, harm, s.get("built", []), s.site])


func _clans(m: Dictionary) -> void:
	for i: int in _waiting.keys():
		if i <= int(m.get("a", 0)):
			_waiting.erase(i)
			if settled.is_valid():
				settled.call(i, "")
	for cid: String in _clan_news.keys():
		if not cid in m.all:
			_clan_news.erase(cid)
	for cid: String in m.c:
		m.c[cid]["built"] = _clan_news.get(cid, {}).get("built", [])
		_clan_news[cid] = m.c[cid]
	for cid: String in m.b:
		if _clan_news.has(cid):
			_clan_news[cid]["built"] = m.b[cid]
	var others: Array = []
	var looks := {}
	var own := {}
	for cid: String in _clan_news:
		var news: Dictionary = _clan_news[cid]
		var s: Dictionary = Clan.clean(news)
		if s.is_empty():
			continue
		if s.members.has(id):
			own = s
			continue
		s["seen"] = bool(news.get("seen", false))
		s["goods"] = int(news.get("goods", 0))
		others.append(s)
		looks[cid] = _look_of(s)
		if s.seen and not _known.has(cid):
			if not _known.is_empty():
				_alarm("%s'S CAMP" % String(s.name).to_upper(), "It is on your map now: %s walls, %d things in the vault." % [Clan.TIERS[clampi(int(s.stage), 0, 2)].name, s.goods])
			_known[cid] = true
	_known[""] = true
	if _waiting.is_empty():
		var had: String = _mine
		_mine = String(own.get("id", ""))
		Run.data.clan = own
		vault_ready = true
		Run.data.builds = own.get_or_add("built", []) if not own.is_empty() else []
		if own.is_empty() and had != "":
			ow.clan.cancel()
			if ow.hud.screen in ["clan", "vault"]:
				ow.hud._close()
		elif _mine != "" and had != _mine:
			_old = {"name": own.name, "mask": own.mask, "cord": own.cord}
			if own.members[id].rank != "leader":
				_alarm(String(own.name).to_upper(), "You are of this clan now. Its camp is on your map (M).")
	# The hero's own clan as it stands here: ahead of the server's while orders are on their way.
	if not mine().is_empty():
		looks["own"] = _look_of(mine())
	ow.clan.land.others = others
	if looks == _looks:
		return
	_looks = looks
	_refresh_clan_land(others)


func _refresh_clan_land(others: Array) -> void:
	ow.clan._show()
	_hang(others)
	ow.mover.settle_position("wall")


func _hot() -> bool:
	return raiders != ""


func _hang(others: Array) -> void:
	for k in _cloths:
		if _cloths[k] != null:
			(_cloths[k] as Node).queue_free()
	_cloths = {}
	for s: Dictionary in others + ([mine()] if not mine().is_empty() else []):
		_cloths[s.name] = _hang_cloth(Clan.camp(s), s)


# ---------------------------------------------------------------- what is told each tick

func _snapshot(m: Dictionary) -> void:
	var t := int(m.t)
	_ahead = maxf(t * Sim.TICK - _now(), _ahead - 0.002)
	_view = m
	for who: String in m.p:
		var s: Dictionary = m.p[who]
		if not sim.players.has(who):
			sim._run({"c": "join", "p": who, "name": s.name}, [])
			_trail[who] = []
		var p: Dictionary = sim.players[who]
		for k: String in s:
			p[k] = int(s[k]) if s[k] is float else s[k]
		if who != id:
			var tr: Array = _trail[who]
			var last: Array = tr.back() if not tr.is_empty() else []
			if not last.is_empty() and Vector2(p.x - last[1], p.z - last[2]).length() > 600.0:
				tr.clear()  # stood up somewhere else
			tr.append([t * Sim.TICK, float(p.x), float(p.z), float(p.up)])
			if tr.size() > 12:
				tr.pop_front()
	for who: String in sim.players.keys():
		if not m.p.has(who):
			sim.players.erase(who)
			_trail.erase(who)
			_off(who)
	# The war-forged finish is worn, here and in the story, while the war name is high enough for it.
	var fin := "war_forged" if sim.players.has(id) and maxi(int(sim.players[id].get("fame", 0)), Fame.rank(int(Run.data.get("war_name", {}).get("n", 0)))) >= int(Rules.FAME.finish) else ""
	if sim.players.has(id) and String(Run.data.settings.get("finish", "")) != fin:
		Run.data.settings["finish"] = fin
		ow.refresh_hero()
		if fin != "":
			Run.captions.append("Your name is known: tier IV and V armour you wear is war-forged, red lacquer and brass.")
	# Goods brought to Ballusbag, told of until this game has said it has them.
	var owed: Array = m.get("b", [])
	if not owed.is_empty() and int(owed[0]) > int(Run.data.settings.get("war_got", 0)):
		for g: String in owed[1]:
			if g == "garlic":
				Run.data.gold += int(owed[1][g])
			else:
				Run.add_mat(g, int(owed[1][g]))
		Run.data.settings["war_got"] = int(owed[0])
		Run.save()
	if sim.players.has(id):
		_expect(sim.players[id])
	# What the rules moved the hero by, not yet walked here.
	for h: Array in m.get("m", []):
		if int(h[0]) > _pushed:
			_pushed = int(h[0])
			_push += Vector3(float(h[1]), 0, float(h[2])) * 0.01
	for e: Dictionary in m.get("e", []):
		for k: String in e:
			if e[k] is float:
				e[k] = int(e[k])
		_event(e)


## The hero has begun something the server does not know of yet: it stays begun until it does, or too much time has gone by.
func _expect(p: Dictionary) -> void:
	if not _guess.is_empty():
		if p.act != "":
			_guess = {}
		elif Time.get_ticks_msec() > int(_guess.until):
			_guess = {}
			ow.hero.play(&"idle")
			ow.hero.set_tell(Color.BLACK, 0.1)
		else:
			p.act = _guess.act
			p.tg = _guess.tg
			p.a0 = _guess.a0
			p.a1 = _guess.a1
	if not _guard.is_empty():
		if (int(p.bt) >= 0) == bool(_guard.on) or Time.get_ticks_msec() > int(_guard.until):
			_guard = {}
		else:
			p.bt = int(_guard.t) if _guard.on else -1


func act(c: Dictionary) -> void:
	if not on() or not sim.players.has(id):
		return
	var p: Dictionary = sim.players[id]
	var until := Time.get_ticks_msec() + int(rtt * 1000.0) + 350
	match c.c:
		"dodge":
			if p.act != "" or not auto and not ow.mover.dash_ready():
				return
			if not auto:
				ow.mover._in_dir = Vector3(c.dx, 0, c.dz).normalized()
				ow.mover._amount = 1.0
				if not ow.mover.try_dash():
					return
			p.dt = sim.tick
			fight.event({"t": sim.tick, "e": "dodge", "p": id, "dx": c.dx, "dz": c.dz})
		"swing", "shoot":
			if not sim.can_act(p) or sim.in_town(p):
				return
			var k := String(c.get("k", "shoot"))
			var to: String = sim._target(id, p, c, int(Rules.FIGHT.lock if c.c == "swing" else Rules.SHOT.range))
			if to == "" or c.c == "shoot" and (int(p.quiver) <= 0 or int(sim.gear.get(p.r, {}).get("power", 0)) <= 0):
				return
			c["at"] = to
			sim._begin(id, p, k, to, [])
			_guess = {"act": k, "tg": to, "a0": p.a0, "a1": p.a1, "until": until}
			_guard = {}
			fight.event({"t": sim.tick, "e": "swing" if c.c == "swing" else "aim", "p": id, "at": to, "k": k, "w": int(p.a1) - sim.tick, "lands": p.a1})
		"block":
			if c.on == (int(p.bt) >= 0) or c.on and not sim.can_act(p):
				return
			c["touch"] = true  # one more tick of window, for the road there
			p.bt = sim.tick if c.on else -1
			_guard = {"on": c.on, "t": sim.tick, "until": until}
			fight.event({"t": sim.tick, "e": "block", "p": id, "on": c.on})
		"deflect":
			if not sim.can_act(p):
				return
			c["touch"] = true
			p.cool = sim.tick + sim.secs("whiff")
			fight.event({"t": sim.tick, "e": "deflect", "p": id})
	_say({"k": "c", "c": c})


func pace() -> float:
	var p: Dictionary = sim.players.get(id, {})
	if not on() or p.is_empty():
		return 1.0
	if p.act != "" or (_view.get("w", {}) as Dictionary).has(id):
		return 0.0
	if _pulls() != "":
		return float(Rules.CAMP.gun_pace)
	if int(p.bt) >= 0:
		return float(Rules.FIGHT.guard_pct) * 0.01
	return float(Rules.FIGHT.slow_pct) * 0.01 if sim.tick < int(p.slow) else 1.0


func _pulls() -> String:
	for g: Array in _view.get("g", []):
		if g[4] == id:
			return g[0]
	return ""


# ---------------------------------------------------------------- once a frame, on every screen

func frame(delta: float) -> void:
	_puff_frame(delta)
	if not ow.started:
		return
	var t := Time.get_ticks_msec()
	_line(t)
	if not on() or _ahead == -INF or not sim.players.has(id):
		return
	var clock := _now() + _ahead + rtt
	var n := 0
	while sim.tick < floori(clock / Sim.TICK):
		sim.tick = maxi(sim.tick + 1, floori(clock / Sim.TICK) - 8)
		n += 1
		var me: Dictionary = sim.players[id]
		var here := _cm(ow.hero_pos)
		me.x = here.x
		me.z = here.y
		var moving: bool = ow.mover.speed() > 0.6
		me.dx = roundi(-sin(ow.hero_yaw) * 1000.0) if moving else 0
		me.dz = roundi(-cos(ow.hero_yaw) * 1000.0) if moving else 0
		sim.shots = sim.shots.filter(func(s: Dictionary) -> bool: return sim.tick < int(s.lands) + 2)
		fight.tick()
		fight.after()
	_acc = clampf(clock - sim.tick * Sim.TICK, 0.0, Sim.TICK)
	if t >= _next_feet:
		_next_feet = maxi(_next_feet + 100, t + 50)
		var p: Dictionary = sim.players[id]
		var at := _cm(ow.hero_pos + _push)
		_say({"k": "f", "x": at.x, "z": at.y, "yaw": roundi(wrapf(ow.hero_yaw, -PI, PI) * 1000.0), "up": roundi(ow.mover.lift() * 100.0), "dx": p.dx, "dz": p.dz, "n": _epoch, "s": _pushed, "b": int(Run.data.settings.get("war_got", 0))})
	if t >= _next_kit:
		_next_kit = t + 1000
		var kit := _worn_now()
		if kit != _kit:
			_kit = kit
			_say({"k": "g", "w": kit[0], "r": kit[1], "wear": kit[2], "name": kit[3]})
	if _push != Vector3.ZERO:
		var part := _push * minf(delta / Sim.TICK, 1.0)
		ow.mover._try_move(part)
		ow.mover._end_xz = Vector2(ow.hero_pos.x, ow.hero_pos.z)
		_push -= part
		if _push.length() < 0.02:
			_push = Vector3.ZERO
	_show(delta)
	fight.frame(delta)


func tick() -> void:
	pass


func _show(delta: float) -> void:
	var then := _now() + _ahead - BEHIND
	for who: String in sim.players:
		if who == id or _trail.get(who, []).is_empty():
			continue
		var p: Dictionary = sim.players[who]
		var tr: Array = _trail[who]
		var a: Array = tr[0]
		var b: Array = tr[0]
		for s: Array in tr:
			a = b
			b = s
			if s[0] >= then:
				break
		var k := clampf((then - a[0]) / maxf(b[0] - a[0], 0.001), 0.0, 1.0) if b != a else 1.0
		var x := lerpf(a[1], b[1], k) * 0.01
		var z := lerpf(a[2], b[2], k) * 0.01
		if Vector2(x-ow.hero_pos.x,z-ow.hero_pos.z).length_squared() > HIDE*HIDE:
			_off(who)
			continue
		var pos := Vector3(x, Land.walk_height(x, z) + lerpf(a[3], b[3], k) * 0.01, z)
		var d := pos.distance_to(ow.hero_pos)
		if d > HIDE:
			_off(who)
			continue
		var wear := "%s %s %s" % [p.w, p.get("wear", []), int(p.get("fame", 0)) >= int(Rules.FAME.finish)]
		if _figs.has(who) and _worn[who] != wear:
			_off(who)
		if not _figs.has(who):
			if d > SHOW:
				continue
			_figs[who] = _dress({"w": p.w, "wear": _fits(p.get("wear", [])), "fin": int(p.get("fame", 0)) >= int(Rules.FAME.finish)})
			_worn[who] = wear
		var fig: FighterVisual = _figs[who]
		var v := Vector2(b[1] - a[1], b[2] - a[2])
		fig.position = pos
		if String(fight._face.get(who, "")) == "" and (p.has("yaw") or v.length() > 5.0):
			var yaw: float = p.yaw * 0.001 if p.has("yaw") else atan2(-v.x, -v.y)
			fig.rotation.y = lerp_angle(fig.rotation.y, yaw, minf(delta * 10.0, 1.0))
		fig.set_walk(1.0 if v.length() > 5.0 and k < 1.0 else 0.0)
	_balls_show(tick_part())
	_cannons(delta)
	var lie := {}
	for l: Array in _view.get("l", []):
		var spot := "%d,%d" % [l[0], l[1]]
		lie[spot] = true
		if not _sacks.has(spot):
			_sack(Vector2i(int(l[0]), int(l[1])))
	for spot: String in _sacks.keys():
		if not lie.has(spot):
			(_sacks[spot] as Node).queue_free()
			_sacks.erase(spot)


func _off(who: String) -> void:
	if _figs.has(who):
		(_figs[who] as Node).queue_free()
		_figs.erase(who)
		_worn.erase(who)


## Only things there are, each in its own place: the words came from somebody else's game.
static func _fits(wear: Array) -> Array:
	var out: Array = []
	for i in 2:
		var slot: String = ["helm", "armour"][i]
		var it := String(wear[i]) if wear.size() > i else ""
		out.append(it if Items.exists(it) and Items.slot_of(it) == slot else String(Items.STARTING.get(slot, "")))
	return out


func _cannons(delta: float) -> void:
	var there := {}
	for g: Array in _view.get("g", []):
		there[g[0]] = true
		var to := _spot(Vector2i(int(g[1]), int(g[2])))
		if not _nodes.has(g[0]):
			_nodes[g[0]] = _gun_node(Vector2i(int(g[1]), int(g[2])))
		var node: Node3D = _nodes[g[0]]
		var by: String = g[4]
		if by != "" and (by == id or _figs.has(by)):
			# On its rope it rolls behind whoever pulls, as they are drawn here.
			var from := where(by)
			var rope_ := Vector2(node.position.x - from.x, node.position.z - from.z)
			if rope_.length() > 2.2 and rope_.length() < 9.0:
				rope_ = rope_.normalized() * 2.2
				to = Vector3(from.x + rope_.x, 0, from.z + rope_.y)
				to.y = Land.walk_height(to.x, to.z)
			elif rope_.length() <= 2.2:
				to = node.position
			if rope_.length() > 0.2:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(rope_.x, rope_.y), minf(delta * 5.0, 1.0))
		node.position = node.position.lerp(to, minf(delta * 10.0, 1.0)) if node.position.distance_to(to) < 12.0 else to
	for g: String in _nodes.keys():
		if not there.has(g):
			(_nodes[g] as Node).queue_free()
			_nodes.erase(g)


# ---------------------------------------------------------------- what happened

func _event(e: Dictionary) -> void:
	if heard.is_valid():
		heard.call(e)
	var me: bool = e.get("p", "") == id
	var ours: bool = _mine != "" and e.get("clan", "") == _mine
	# One player downed by another (the realm's `pk`): the blade in hand loses a step of its edge, and the one who did
	# it is left a whetstone (Tune.HONE; docs/GEAR_EFFECTS.md, "Rank and edge").
	if e.e == "downed" and e.get("pk", false):
		if me and Run.blunt():
			Run.captions.append("Downed by a player: your blade has lost a step of its edge.")
		elif e.get("by", "") == id and Time.get_ticks_msec() >= int(_stoned.get(e.p, 0)):
			# One whetstone a player each 20 minutes: this side cannot see whether the downed blade had an edge to lose,
			# so two friends must not be able to mint them by falling to each other in turn.
			_stoned[e.p] = Time.get_ticks_msec() + 1200000
			Run.add_whetstones(1)
			Run.captions.append("You downed a player. A whetstone is left: the smith hones with it.")
	if not (me and e.e in ["swing", "aim", "block", "dodge", "deflect"]):  # those were shown as they were begun
		if e.e == "downed" and not me and _figs.has(e.p):
			fight.event(e)
			_fall(e.p)
			return
		fight.event(e)
	match e.e:
		"shot":
			sim.shots.append({"id": e.id, "p": e.p, "by": e.by, "lands": e.lands, "fly": e.fly})
		"shot_hit", "deflected", "shot_end":
			sim.shots = sim.shots.filter(func(s: Dictionary) -> bool: return s.id != e.id)
		"downed":
			if me:
				_epoch = int(e.n)
				_push = Vector3.ZERO
				_guess = {}
				_guard = {}
				_put(ow.mover.free_near(_spot(Vector2i(e.tx, e.tz))))
		"o_fired":
			_fired(e)
		"o_wall":
			var at := _spot(Vector2i(e.x, e.z)) + Vector3(0, 1.4, 0)
			_puff(at, 2.6)
			_sound("break", at, 0.0)
			if e.get("keep", false):
				if ours and (e.down or int(e.health) == int(Clan.BUILT.tenshu) - int(Rules.RAID.shot[1])):
					_alarm("THE KEEP IS DOWN" if e.down else "THEY FIRE ON YOUR KEEP", "Nothing shuts your vault now." if e.down else "Your vault is safe while it stands.")
					_horn(2)
				elif e.down and not ours:
					_alarm("THE KEEP IS DOWN", "The vault is open. Hold still by it, and get out alive.")
			elif e.get("tower", false):
				if ours:
					_alarm("A WATCHTOWER IS DOWN" if e.down else "THEY FIRE ON YOUR WATCHTOWER")
					_horn(1)
			elif ours:
				_alarm("THE WALL IS DOWN" if e.down else "YOUR WALL IS HIT", "" if not e.down else "They are through a wall you built." if e.built else "Your keep still shuts the vault." if Clan.keep_stands(mine()) else "Your vault is open to them.")
				_horn(2 if e.down else 1)
			elif e.down and not e.built:
				_alarm("THE WALL IS DOWN", "The ward is broken there. Go in, hold still by the vault, and get out alive.")
		"o_rob":
			if ours:
				_alarm("HANDS IN YOUR VAULT")
				_horn(1)
		"o_took":
			_sound("pickup", ow.hero_pos, 0.0)
		"o_got":
			_sound("pickup", ow.hero_pos, 0.0)
			Run.captions.append("Picked up: %s. Get it home." % ow.clan.words(e.goods))
		"o_home":
			_alarm("HOME WITH THE GOODS", "In your %s: %s." % [e.to, ow.clan.words(e.goods)])
		"o_pull":
			if ours:
				_alarm("THEY ARE AT YOUR BANNER", "If it comes down, the land is lost.")
				_horn(3)
		"o_fallen":
			if id in e.who:
				_alarm("YOUR BANNER IS TAKEN", "%s pulled it down. The clan is not lost: its leader can plant again on any free land (C)." % e.by)
				_horn(3)
				if not _old.is_empty():
					var pen: Variant = ow.hud._part("clan")
					pen.name = _old.name
			else:
				Run.captions.append("%s has lost its land. %s pulled the banner down." % [e.name, e.by])
		"o_power":
			if ours:
				_alarm("YOUR LAND LIES OPEN" if e.exposed else "POWER LOST", "Power %s.%s" % [Clan.said_power(e.power), " Others can take the edge of your land." if e.exposed else " It grows back while you play."])
		"o_seized":
			if ours:
				_alarm("LAND LOST", "%s holds a square of yours." % e.by)
				_horn(2)
		"o_raid":
			if id in e.who:
				_raid(e)
		"o_say":
			Run.captions.append(String(e.text))
		"o_named":
			if e.up:
				_alarm("YOU ARE NOW %s" % Fame.title(e.rank).to_upper(), "A war name is what others see over your head. It is earned by raiding, and lost with your banner.")
			else:
				Run.captions.append("Your banner is gone, and some of your name with it: %s." % Fame.title(e.rank))
		"o_price":
			if me:
				_alarm("A PRICE ON YOUR HEAD", "%d garlic to whoever downs you. Everybody can see where you are." % e.price)
			else:
				Run.captions.append("%d garlic on %s's head. They are on your map." % [e.price, e.name])
		"o_paid":
			if me:
				Run.captions.append("The price on your head is %s." % ("paid to %s" % e.by if e.by != "" else "gone"))
			elif e.by == String(sim.players[id].name):
				_alarm("PRICE COLLECTED", "%d garlic for %s's head, in your bag." % [e.price, e.name])
			else:
				Run.captions.append("The price on %s's head is %s." % [e.name, "paid to %s" % e.by if e.by != "" else "gone"])


## Raiders of one of the game's clans at the hero's own camp.
func _raid(e: Dictionary) -> void:
	raiders = "" if e.what in ["leaving", "over"] else String(e.by)
	var line := _tale({"e": "say", "band": e.by, "key": e.what})
	if line != "":
		Run.captions.append(line)
	match e.what:
		"begun":
			_alarm("THE HORN: RAIDERS", "%d of %s come from the %s with a cannon, for your vault." % [e.n, e.by, e.from])
			_horn(3)
		"gun_set": _alarm("THE CANNON IS IN PLACE", "They are loading. Hold still by it, unhurt, to spike it (E), or cut down whoever loads it.")
		"vault":
			_alarm("HANDS IN YOUR VAULT")
			_horn(1)
		"banner":
			_alarm("THEY ARE AT YOUR BANNER", "If it comes down, the land is lost.")
			_horn(3)
		"spiked":
			_alarm("THE CANNON IS SPIKED", "Without it they have no way in. They are leaving.")
			if ow.sfx != null:
				ow.sfx.play("clang", 0.0)
		"over":
			var took: String = ow.clan.words(e.lost)
			if int(e.downed) >= int(e.n):
				_alarm("THE RAID IS BROKEN", "All %d are down.%s" % [e.n, "" if e.get("spiked", false) else " Their cannon stands where they left it: take it."])
			else:
				_alarm("THE RAID IS OVER", "They got away with %s. It is in their vault now: go and fetch it." % took if took != "" else "They got away with nothing.")


# ---------------------------------------------------------------- keys, taps and the screen

func _nearest() -> float:
	var best := INF
	for who: String in sim.players:
		if who != id and sim.hostile(id, who):
			best = minf(best, where(who).distance_to(ow.hero_pos))
	return best


func input(h: WorldHud, event: InputEvent) -> bool:
	if not on() or not sim.players.has(id):
		return false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_X and h.screen == "" and prompt() in ["FIRE", "TAKE ROPE", "TAKE CANNON"]:
		_say({"k": "x"})
		return true
	if _nearest() > 40.0 and not (event is InputEventKey and not event.pressed):
		return event is InputEventKey and event.pressed and event.keycode in [KEY_J, KEY_K]
	if ow.build != null and ow.build.active and not event is InputEventKey:
		return false  # the hand is building: the keys still fight
	return fight.input(h, event)


func prompt() -> String:
	return String(_view.get("o", "")) if on() and not ow.clan.planting else ""


func interact() -> void:
	if not prompt() in ["", "TAKING", "PULLING DOWN", "LOADING", "SPIKING"]:
		_say({"k": "u"})


func carried() -> int:
	var n := 0
	for m in _view.get("c", {}):
		n += int(_view.c[m])
	return n


func draw(h: WorldHud) -> void:
	if not on():
		var words := {"joining": "Joining the war", "full": "You are not in the war"}[state] as String
		_strip(h, words, why if why != "" else "Looking for the server at %s" % _at.get_slice("//", 1).get_slice("/", 0))
		return
	if not sim.players.has(id):
		return
	fight.draw(h)
	var p: Dictionary = sim.players[id]
	var st := mine()
	var near := folk()
	if not ow.clan.planting:
		_strip(h, "%s      %s" % [st.name if not st.is_empty() else "No clan yet (C)", "%s are raiding you" % raiders if raiders != "" else "nobody in sight" if near == 0 else "%d in sight" % near], "Health %d%s%s%s%s" % [p.hp,
			"      Vault %d" % Clan.stored(st) if not st.is_empty() else "", "      Carrying %d" % carried() if carried() > 0 else "", "      Arrows %d (R)" % p.quiver if p.r != "" else "",
			"      %s%s" % [Fame.title(p.get("fame", 0)), ", %d on your head" % p.price if int(p.get("price", 0)) > 0 else ""]])
	for who: String in _figs:
		if not sim.players.has(who) or not who.begins_with("p"):
			continue
		var q: Dictionary = sim.players[who]
		var at := where(who) + Vector3(0, 2.55, 0)
		if at.distance_to(ow.hero_pos) < NAMES and not ow.cam.is_position_behind(at):
			var over := ow.cam.unproject_position(at)
			h._text(q.name, over, 16, PAPER if q.clan != "" and q.clan == p.clan else Color("#F08A70"))
			var deeds := Fame.title(q.get("fame", 0)) if int(q.get("fame", 0)) > 0 else ""
			if int(q.get("price", 0)) > 0:
				deeds += "%s%d garlic on their head" % ["   " if deeds != "" else "", q.price]
			if deeds != "":
				h._text(deeds, over - Vector2(0, 18), 13, InkUi.BRASS)
	if prompt() == "FIRE":
		h._text("E: load and fire     X: take the rope", Vector2(h.size.x * 0.5, 250), 16, Color(1, 1, 1, 0.75))
	for g: Array in _view.g:
		var to := _spot(Vector2i(int(g[1]), int(g[2])))
		if _mine != "" and g[3] == _mine and g[4] == "" and to.distance_to(ow.hero_pos) > 12.0 and to.distance_to(ow.hero_pos) < 140.0:
			_mark(h, to + Vector3(0, 2.4, 0), "YOUR CANNON", PAPER)
		elif raiders != "" and g[5] and to.distance_to(ow.hero_pos) > 12.0:
			_mark(h, to + Vector3(0, 2.4, 0), "THEIR CANNON", RED)
	for f: Array in _view.get("h", []):
		var to := _spot(Vector2i(int(f[1]), int(f[2])))
		if to.distance_to(ow.hero_pos) > NAMES:
			_mark(h, to + Vector3(0, 2.4, 0), "%s: %d GARLIC" % [String(f[0]).to_upper(), f[3]], InkUi.BRASS)
	for l: Array in _view.l:
		_mark(h, _spot(Vector2i(int(l[0]), int(l[1]))) + Vector3(0, 1.4, 0), "DROPPED GOODS", InkUi.BRASS)
	if not st.is_empty():
		var q: Array = st.claims[0]
		var home := _spot(Vector2i(int(q[0]) * 2000 + 1000, int(q[1]) * 2000 + 1000))
		if home.distance_to(ow.hero_pos) > 24.0:
			_mark(h, home + Vector3(0, 6.5, 0), String(st.name).to_upper(), PAPER)
	for who: String in _view.w:
		var job: Array = _view.w[who]
		var full := {"rob": float(Rules.CAMP.rob_every), "banner": float(Rules.RAID.banner), "load": float(Rules.CAMP.load) / Sim.TICK, "spike": float(Rules.RAID.spike), "stake": float(Rules.RAID.stake)}[job[0]] as float
		if who == id or _figs.has(who):
			_ring(h, where(who) + Vector3(0, 2.9, 0), 1.0 - float(job[1]) / full, PAPER if who == id else RED)

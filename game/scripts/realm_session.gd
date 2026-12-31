extends RefCounted

## Who has the say over the clan on the clan's page (docs/p09/clans.md). One of these stands behind the page (overworld_clan.gd
## `session()`) and answers four things: whose word counts (`authority`), what the clan is (`clan`), what comes of an order (`submit`),
## and, in order, what became of each (`results`, `told`).
##
##   "local"  the clan in the story's save, by clan.gd's rules at once.
##   "live"   the shared war (war_online.gd, `--start=war`), which goes ahead of its server and is told of every order's end.
##   "look"   a war's server looked in on from the story. To read only: every order is refused, nobody is put on that
##            server's land, and what it says is kept here and nowhere else. Run.data is not written, not even to say that it was looked at.
##
## What is kept between looks is the reference alone, in a file of its own (REFS): for each realm, by its own name, the key this
## player is known by there. A server never sees a key: it gives a number and gets a proof (war_host.gd `_proved`).

const Clan := preload("res://scripts/clan.gd")
const PORT := 8044
const REFS := "user://realms.json"
const REFS_WEB := "ashgrave_realms_v1"
## Where the shared war's own test save keeps the key it is known by (war_online.gd `_key`): whoever founded a clan there is that same
## person here, on their own machine. Read, never written.
const WAR_SAVE := "user://war_save.json"
const WAR_WEB := "ashgrave_war_online_v1"
## Milliseconds: nothing heard for so long is a lost line, and between two tries.
const QUIET := 8000
const RETRY := 2000
const ONLY := "You are only looking: nothing can be asked of this realm from here"

var ow: Node
## "" (not looking), "asking", "in", "lost", "stranger" or "shut" (an address off this machine).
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


func _init(owner_world: Node) -> void:
	ow = owner_world
	at = address()


# ---------------------------------------------------------------- whose word counts

func authority() -> String:
	return "look" if state != "" else "live" if ow.raid != null and ow.raid.online else "local"


func looking() -> bool:
	return state != ""


func clan() -> Dictionary:
	return view.get("clan", {}) if looking() else Run.data.clan


## One of clan.gd's orders. Returns "" or why not; in the live war "" means asked, and `results` says later what the server made of it.
func submit(c: Dictionary, t: int) -> String:
	_n += 1
	var n := _n
	var who := authority()
	if who == "look":
		_end(n, c, ONLY, who)
		return ONLY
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


func _end(n: int, c: Dictionary, why: String, by: String) -> void:
	results.append({"n": n, "do": c.get("do", ""), "ok": why == "", "why": why, "by": by})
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
	state = "asking" if near(at) else "shut"
	_retry = 0


## Back to the story's own clan, which nothing here has touched.
func hang_up() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	state = ""
	view = {}
	_key = ""
	_keys = []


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
	if t - _heard > QUIET or _due > 0 and t > _due:  # (a server older than "who" answers pings and nothing else)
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
	_retry = t + RETRY
	state = "lost"


func _hear(m: Dictionary) -> void:
	match "stranger" if m.get("k") == "glance" and m.get("known") != true else m.get("k"):
		"realm":
			if not m.get("realm") is String or not m.get("n") is String:
				return
			if _key == "":
				_keys = _known(m.realm)
			_key = _keys.pop_front()
			var seal := _key.sha256_text()
			var id := "p" + seal.left(12)
			_say({"k": "look", "id": id, "v": seal if _keys.is_empty() and not _refs().has(m.realm) else "",
				"p": Crypto.new().hmac_digest(HashingContext.HASH_SHA256, seal.to_utf8_buffer(), ("%s|%s|%s" % [m.n, m.realm, id]).to_utf8_buffer()).hex_encode()})
		"stranger":
			if _keys.is_empty():
				state = "stranger"
				_ws.close()
				_ws = null
			else:
				_who(Time.get_ticks_msec())
		"glance":
			_due = 0
			m.erase("k")
			m["clan"] = Clan.clean(m.get("clan"))
			m["name"] = str(m.get("name", "")).left(16)
			m["here"] = m.here if m.get("here") is Array else []
			m["flags"] = (m.flags if m.get("flags") is Array else []).filter(func(f: Variant) -> bool:
				return f is Dictionary and f.get("name") is String and f.get("mask") in Clan.MASKS and f.get("cord") in Clan.CORDS)
			view = m
			state = "in"
			if _key != "" and _refs().get(m.get("realm"), "") != _key:
				_keep(String(m.realm), _key)


## The keys worth trying in a realm, likeliest first; the last is a new one that is kept only once somebody there knows it.
func _known(realm: String) -> Array:
	var out: Array = []
	if _refs().has(realm):
		return [_refs()[realm]]
	var war: Variant = _read(WAR_SAVE, WAR_WEB)
	if war is Dictionary and war.get("settings") is Dictionary and String(war.settings.get("war_key", "")).length() >= 16:
		out.append(String(war.settings.war_key))
	out.append(Crypto.new().generate_random_bytes(16).hex_encode())
	return out


static func _read(file: String, web: String) -> Variant:
	if OS.has_feature("web"):
		return JSON.parse_string(str(JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||'0'}catch(e){return '0'}})()" % web, true)))
	return JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null


static func _refs() -> Dictionary:
	var d: Variant = _read(REFS, REFS_WEB)
	return d.realms if d is Dictionary and d.get("realms") is Dictionary else {}


static func _keep(realm: String, key: String) -> void:
	var all := _refs()
	all[realm] = key
	var text := JSON.stringify({"v": 1, "realms": all})
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{localStorage.setItem('%s', %s)}catch(e){}" % [REFS_WEB, JSON.stringify(text)], true)
		return
	var f := FileAccess.open(REFS, FileAccess.WRITE)
	if f != null:
		f.store_string(text)

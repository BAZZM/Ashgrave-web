extends Node
## Shared-world presence and player-to-player messages.
##
## Speaks just enough MQTT 3.1.1 over WebSocket to use free public brokers as
## relays. Every relay is joined at once and whatever arrives is merged, so two
## players meet as long as both can reach any one relay in common. (Joining a
## single relay and falling back to the next on failure splits players across
## relays that know nothing of each other.)
##
## Topics:  <WORLD>/p/<id>  a player's state, published a few times a second
##          <WORLD>/c/<id>  messages addressed to one player
##          <WORLD>/t/<id>  a player's best race times, kept by the relay (retained) for whoever comes later

signal message(from_id: String, data: Dictionary)

const WORLD := "ashgrave/w1"
const RELAYS := ["wss://broker.emqx.io:8084/mqtt", "wss://broker.hivemq.com:8884/mqtt", "wss://test.mosquitto.org:8081/mqtt"]
## A player unheard for this long is dropped.
const STALE_MS := 9000
const CONNECT_TIMEOUT_MS := 8000
const RETRY_MIN_MS := 3000
const RETRY_MAX_MS := 20000
const PING_MS := 20000
## How long a direct message's id is remembered, to drop the copies that
## arrive through the other relays.
const SEEN_MS := 30000
## A state this many steps or fewer behind the newest one held is a late copy
## from a slower relay. Further behind than that means the sender restarted.
const LATE_STEPS := 40
## The most players held at once: far more than a relay has ever carried, so that a flood of made-up ids cannot grow
## the list (and a figure for each) without end. An id past it waits until a held one goes stale.
const MAX_PLAYERS := 64
## An id is 8 hex digits.
const ID_MAX := 32

enum { IDLE, OPENING, HELLO, LIVE }

var enabled := true
## True while at least one relay is live.
var connected := false
## The relay shown to the player: a live one, else the first being tried.
var relay := ""
var my_id := ""
var my_name := ""

## id -> last state heard, plus `seen` (local ticks in ms).
var players := {}
## id -> {n, a, b}: best times on the fell races heard from the relays (nab_race.gd reads and cleans them).
var times := {}
var times_rev := 0

var _links: Array[Link] = []
var _override := ""
var _seq := 0
var _sent := 0
var _session := ""
var _seen := {}


class Link:
	var url := ""
	var ws: WebSocketPeer
	var buf := PackedByteArray()
	var state := IDLE
	var retry_at := 0
	var wait := RETRY_MIN_MS
	var opened_at := 0
	var pinged_at := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relay="):
			_override = a.trim_prefix("--relay=")
		elif a == "--offline":
			enabled = false
	if OS.has_feature("web"):
		# ?relay=wss://host:port/mqtt (comma-separated for several) replaces the built-in list.
		var q: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('relay') || ''", true)
		if q is String and q != "":
			_override = q


func start() -> void:
	if my_id != "":
		return
	Run.ensure_loaded()
	if String(Run.data.get("pid", "")) == "":
		Run.data.pid = "%08x" % (randi() & 2147483647)
		Run.data.pname = "Wanderer-%s" % String(Run.data.pid).right(3)
	my_id = Run.data.pid
	my_name = Run.data.pname
	_session = "%08x" % (randi() & 2147483647)
	enabled = enabled and Run.data.get("online", true)
	var urls: Array = RELAYS
	if _override != "":
		urls = Array(_override.split(",", false))
	for url in urls:
		var link := Link.new()
		link.url = String(url).strip_edges()
		_links.append(link)
	relay = _links[0].url


func set_enabled(on: bool) -> void:
	enabled = on
	Run.data.online = on
	Run.save()
	if not on:
		for link in _links:
			_drop(link)
			link.retry_at = 0
			link.wait = RETRY_MIN_MS
		connected = false
		players.clear()


func rename(text: String) -> void:
	text = text.strip_edges().left(16)
	if text == "":
		return
	my_name = text
	Run.data.pname = text
	Run.save()


func publish_state(state: Dictionary) -> void:
	state.n = my_name
	_seq += 1
	state.q = _seq
	_publish(WORLD + "/p/" + my_id, state)


## Leaves this player's race times with the relays. False when no relay is live to take them.
func post_times(data: Dictionary) -> bool:
	data.n = my_name
	data.s = Run.data.flags.get("sea_best", 0.0)  # Derek's nine hoops (game/sea/sea_board.gd)
	data.y = Run.data.get("butts", {}).get("best", 0)  # the archery ground's best score (butts_board.gd)
	for k: String in ["flock", "paper"]:  # the sheep trial's and the paper round's best (south_board.gd)
		data[k[0]] = float((Run.data[k] as Dictionary).get("best", 0.0)) if Run.data.get(k) is Dictionary else 0.0
	return _publish(WORLD + "/t/" + my_id, data, 49)


func send_to(id: String, data: Dictionary) -> void:
	data.from = my_id
	data.n = my_name
	_sent += 1
	data.mid = "%s-%d" % [_session, _sent]
	_publish(WORLD + "/c/" + id, data)


func count() -> int:
	return players.size()


func _process(_delta: float) -> void:
	if not enabled or my_id == "":
		return
	# Wall-clock time throughout: frame delta slows with Engine.time_scale and
	# at very low frame rates, and the relays do not.
	var now := Time.get_ticks_msec()
	var live := ""
	for link in _links:
		_tick(link, now)
		if link.state == LIVE and live == "":
			live = link.url
	connected = live != ""
	relay = live if connected else _links[0].url
	for id in players.keys():
		if now - int(players[id].seen) > STALE_MS:
			players.erase(id)
	for key in _seen.keys():
		if now - int(_seen[key]) > SEEN_MS:
			_seen.erase(key)


func _tick(link: Link, now: int) -> void:
	if link.state == IDLE:
		if now >= link.retry_at:
			_open(link, now)
		return
	link.ws.poll()
	var st := link.ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if link.state == OPENING:
			link.state = HELLO
			_send_connect(link)
		while link.ws.get_available_packet_count() > 0:
			link.buf.append_array(link.ws.get_packet())
		_parse(link, now)
		if link.state == LIVE and now - link.pinged_at > PING_MS:
			link.pinged_at = now
			link.ws.send(PackedByteArray([192, 0]))
	elif st == WebSocketPeer.STATE_CLOSED:
		_fail(link, now)
		return
	if link.state in [OPENING, HELLO] and now - link.opened_at > CONNECT_TIMEOUT_MS:
		_fail(link, now)


func _open(link: Link, now: int) -> void:
	link.ws = WebSocketPeer.new()
	link.ws.supported_protocols = PackedStringArray(["mqtt"])
	link.buf = PackedByteArray()
	link.opened_at = now
	if link.ws.connect_to_url(link.url) != OK:
		_fail(link, now)
		return
	link.state = OPENING


func _drop(link: Link) -> void:
	if link.ws:
		link.ws.close()
	link.ws = null
	link.state = IDLE


## Drop the link and try the same relay again later, backing off each time.
func _fail(link: Link, now: int) -> void:
	_drop(link)
	link.retry_at = now + link.wait
	link.wait = mini(link.wait * 2, RETRY_MAX_MS)


static func _str(text: String) -> PackedByteArray:
	var b := text.to_utf8_buffer()
	var out := PackedByteArray([b.size() >> 8, b.size() & 255])
	out.append_array(b)
	return out


## One MQTT packet: fixed header byte, variable-length size, body.
static func _packet(head: int, body: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray([head])
	var n := body.size()
	while true:
		var digit := n % 128
		n = n / 128
		out.append(digit | (128 if n > 0 else 0))
		if n == 0:
			break
	out.append_array(body)
	return out


func _send_connect(link: Link) -> void:
	var body := _str("MQTT")
	# Protocol level 4, clean session, 30 s keep-alive.
	body.append_array(PackedByteArray([4, 2, 0, 30]))
	body.append_array(_str("ashgrave_" + my_id + "_%d" % (randi() % 10000)))
	link.ws.send(_packet(16, body))


func _subscribe(link: Link, topic: String, pid: int) -> void:
	var body := PackedByteArray([pid >> 8, pid & 255])
	body.append_array(_str(topic))
	body.append(0)
	link.ws.send(_packet(130, body))


func _publish(topic: String, data: Dictionary, head := 48) -> bool:
	var body := _str(topic)
	body.append_array(JSON.stringify(data).to_utf8_buffer())
	var packet := _packet(head, body)
	var out := false
	for link in _links:
		if link.state == LIVE:
			link.ws.send(packet)
			out = true
	return out


func _parse(link: Link, now: int) -> void:
	while link.buf.size() >= 2:
		var kind := link.buf[0] >> 4
		var length := 0
		var mult := 1
		var i := 1
		var complete := false
		while i < link.buf.size() and i < 5:
			length += (link.buf[i] & 127) * mult
			mult *= 128
			i += 1
			if link.buf[i - 1] & 128 == 0:
				complete = true
				break
		if not complete or link.buf.size() < i + length:
			return
		var body := link.buf.slice(i, i + length)
		link.buf = link.buf.slice(i + length)
		match kind:
			2:
				# CONNACK
				if body.size() >= 2 and body[1] == 0:
					link.state = LIVE
					link.wait = RETRY_MIN_MS
					link.pinged_at = now
					_subscribe(link, WORLD + "/p/+", 1)
					_subscribe(link, WORLD + "/c/" + my_id, 2)
					_subscribe(link, WORLD + "/t/+", 3)
				else:
					_fail(link, now)
					return
			3:
				# PUBLISH (QoS 0)
				if body.size() < 2:
					continue
				var tl := (body[0] << 8) | body[1]
				var topic := body.slice(2, 2 + tl).get_string_from_utf8()
				var parsed: Variant = JSON.parse_string(body.slice(2 + tl).get_string_from_utf8())
				if parsed is Dictionary:
					_incoming(topic, parsed, now)


static func _is_num(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v))


## A state as heard from the relay, made safe to read: only the keys the game knows, each of its own type and in a
## sane range. Empty when the state cannot be used (a position that is not two finite numbers, or nothing known in
## it). A key of the wrong type is left out, and the readers fall back on their defaults.
static func clean_state(data: Dictionary) -> Dictionary:
	var out := {}
	if data.has("x") or data.has("z"):
		if not (_is_num(data.get("x")) and _is_num(data.get("z"))):
			return {}
		out["x"] = clampf(float(data.x), -10000.0, 10000.0)
		out["z"] = clampf(float(data.z), -10000.0, 10000.0)
	if _is_num(data.get("yw")):
		out["yw"] = clampf(float(data.yw), -1.0e6, 1.0e6)
	if _is_num(data.get("h")):
		out["h"] = clampf(float(data.h), 0.0, 100.0)
	for k in ["cl", "w", "l", "up", "q", "ke"]:
		if _is_num(data.get(k)):
			out[k] = int(clampf(float(data[k]), 0.0, 1000.0 if k == "up" else 1.0e15))
	if data.get("n") is String:
		out["n"] = str(data.n).left(16)
	for k in ["d", "tw", "zone", "dr"]:
		var b: Variant = data.get(k)
		if typeof(b) == TYPE_BOOL:
			out[k] = bool(b)
		elif _is_num(b):
			out[k] = float(b) != 0.0
	if data.get("eq") is Dictionary:
		var eq := {}
		var worn: Dictionary = data.eq
		for slot in worn:
			var item: Variant = worn[slot]
			if eq.size() < 12 and slot is String and item is String and str(slot).length() <= 24 and str(item).length() <= 48:
				eq[slot] = item
		out["eq"] = eq
	if data.get("sh") is Array:
		out["sh"] = (data.sh as Array).slice(0, 4)  # looked over where it is used (overworld_shots.gd `theirs`)
	return out


func _incoming(topic: String, data: Dictionary, now: int) -> void:
	var parts := topic.split("/")
	if parts.size() < 4:
		return
	if parts[2] == "t":
		if parts[3].length() <= ID_MAX and (times.has(parts[3]) or times.size() < MAX_PLAYERS) and data.get("n") is String:
			var row := {"n": String(data.n).left(16)}
			for k: String in ["a", "b", "w", "wa", "wb", "s", "y", "f", "p"]:
				row[k] = float(data[k]) if _is_num(data.get(k)) else 0.0
			times[parts[3]] = row
			times_rev += 1
	elif parts[2] == "p":
		var id := parts[3]
		if id == my_id or id == "" or id.length() > ID_MAX:
			return
		var state := clean_state(data)
		if state.is_empty():
			return
		if players.has(id) and state.has("q") and players[id].has("q"):
			var behind := int(players[id].q) - int(state.q)
			if behind >= 0 and behind <= LATE_STEPS:
				players[id].seen = now
				return
		if not players.has(id) and players.size() >= MAX_PLAYERS:
			return
		state.seen = now
		players[id] = state
	elif parts[2] == "c" and parts[3] == my_id:
		if not (data.get("from") is String):
			return
		var from: String = data.from
		if from == "" or from == my_id or from.length() > ID_MAX:
			return
		if data.has("mid"):
			var key := from + "/" + str(data.mid)
			if _seen.has(key):
				return
			_seen[key] = now
		message.emit(from, data)

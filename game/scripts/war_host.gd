extends SceneTree

## The shared war's server, on somebody's own machine: `BonsaiBadmen44.exe -s res://scripts/war_host.gd -- --port=8044`
## (tools/desktop/ has the start-up files). It runs war_realm.gd ten times a second, and one port does both jobs: a browser that asks for a
## page gets the game from the `site` folder beside the program, and a game that asks for a WebSocket joins the war. So a friend needs
## one link. With `--tunnel=<cloudflared>` it starts a Cloudflare quick tunnel and shows its address, else only this machine
## (with --lan the home network too) can reach it. The window shows who is in; `--headless` runs without one.
##
## Arguments: --port=N, --site=DIR, --save=FILE, --tunnel=PROGRAM, --seed=N, --lag=MS (a made-up delay each way, for tests),
## --stop-after=SECONDS, --fresh (forget the saved war), --code=CODE (the first clan's, for a check).
##
## Messages are JSON in WebSocket text frames. From a game: {"k": "hi", "key", "name", "w", "r", "wear"}, "f" feet, "c" a blow,
## "o" a clan order {"i", "c"}, "u" use, "x" rope, "g" gear, "p" ping. To it: "in", "s" (a tick), "clans", "no" (an order refused),
## "back" (feet put back), "p", "full". What they hold is written at _said and _tick.

const Realm := preload("res://scripts/war_realm.gd")
const Rules := preload("res://scripts/war_rules.gd")
const O := Rules.ONLINE
const TYPES := {"html": "text/html; charset=utf-8", "js": "text/javascript", "wasm": "application/wasm", "png": "image/png", "webp": "image/webp", "ogg": "audio/ogg",
	"m4a": "audio/mp4", "json": "application/json", "glb": "model/gltf-binary", "css": "text/css", "txt": "text/plain; charset=utf-8"}
const GUID := "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
const HEAD_MAX := 16384
const READ_MAX := 65536
const FRAME_MAX := 16384
const CONNS := 200
## A game unheard of for this long is gone, in ms.
const QUIET := 12000
const SAVE_EVERY := 30000
## As soon as this after something of the clans changed, so a crash costs nobody more than a few seconds of goods.
const SAVE_SOON := 5000


class Conn:
	var tcp: StreamPeerTCP
	var buf := PackedByteArray()
	var out: Array = []  # [when it may go, bytes]
	var sent := 0
	var ws := false
	var id := ""
	var closing := false
	var dead := false  # let go: nothing more it said counts
	var heard := 0
	var late: Array = []  # what came in, held back by --lag
	var part := PackedByteArray()
	var acked := 0
	var rev := -1
	var told := {}  # clan id -> hashes of what they were last told of it
	var next_clans := 0
	var spent := 0.0


var realm: RefCounted
var port := int(O.port)
var site := ""
var save_path := "user://war_realm.json"
var lag := 0
var link := ""
var _server := TCPServer.new()
var _conns: Array[Conn] = []
var _next := 0
var _saved := 0
var _saved_rev := -1
var _stop := 0
var _tunnel := -1
var _tunnel_log := ""
var _tunnel_at := 0
var _label: Label
var _button: Button
var _took := 0.0
var _begun := false


func _initialize() -> void:
	# The game's own classes are ready a frame later.
	pass


func _process(_delta: float) -> bool:
	if not _begun:
		_begun = true
		if not _begin():
			quit(1)
			return false
	var now := Time.get_ticks_msec()
	_accept(now)
	for c: Conn in _conns.duplicate():
		_serve(c, now)
	var n := 0
	while now >= _next and n < 5:
		_next += 100
		n += 1
		_tick(now)
	if now > _next + 1000:
		_next = now  # the machine slept
	if now - _saved > SAVE_EVERY or now - _saved > SAVE_SOON and realm.rev != _saved_rev:
		_save(now)
	if _tunnel >= 0 and link == "" and now >= _tunnel_at:
		_tunnel_at = now + 500
		_read_tunnel()
	if _stop > 0 and now >= _stop:
		quit()
	return false


func _arg(name: String, other := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return other


func _begin() -> bool:
	Engine.max_fps = 60
	port = int(_arg("port", str(port)))
	lag = int(_arg("lag", "0"))
	save_path = _arg("save", save_path)
	site = _arg("site", OS.get_executable_path().get_base_dir().path_join("site"))
	if _arg("stop-after") != "":
		_stop = Time.get_ticks_msec() + int(float(_arg("stop-after")) * 1000.0)
	var World: GDScript = load("res://scripts/war_world.gd")
	var world: Dictionary = World.make(1)
	world["bank"] = {"x": roundi(Land.START.x * 100.0), "z": roundi(Land.START.z * 100.0), "r": 300}
	world["mats"] = Craft.MATS
	realm = Realm.new(world, World.blocked, int(_arg("seed", str(randi() | 1))), _clock())
	if not OS.get_cmdline_user_args().has("--fresh"):
		_load()
	realm.first_code = _arg("code")
	realm.raid_in = int(_arg("raid-in", "-1"))
	realm.settle_bands()
	# Only this machine, which is all the tunnel needs, unless the home network is asked for.
	var e := _server.listen(port, "*" if OS.get_cmdline_user_args().has("--lan") else "127.0.0.1")
	_window()
	if e != OK:
		_show("Port %d is taken. Is the war already running on this machine?" % port)
		print("HOST fail port %d" % port)
		return DisplayServer.get_name() != "headless"
	_next = Time.get_ticks_msec()
	_saved = _next
	print("HOST ready port=%d site=%s clans=%d" % [port, FileAccess.file_exists(site.path_join("index.html")), realm.clans.size()])
	if _arg("tunnel") != "":
		_tunnel_log = ProjectSettings.globalize_path("user://war_tunnel_%d.log" % (Time.get_ticks_usec() % 1000000))
		_tunnel = OS.create_process(_arg("tunnel"), ["tunnel", "--no-autoupdate", "--url", "http://127.0.0.1:%d" % port, "--logfile", _tunnel_log])
	_status()
	return true


static func _clock() -> int:
	return int(Time.get_unix_time_from_system())


func _finalize() -> void:
	if realm != null:
		_save(Time.get_ticks_msec())
	if _tunnel > 0:
		OS.kill(_tunnel)


# ---------------------------------------------------------------- the war kept on disk

func _load() -> void:
	for path: String in [save_path, save_path + ".old"]:
		if not FileAccess.file_exists(path):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary and realm.from_dict(d):
			return


## The last save is kept beside the new one, so a stop halfway loses neither.
func _save(now: int) -> void:
	_saved = now
	_saved_rev = realm.rev
	var f := FileAccess.open(save_path + ".new", FileAccess.WRITE)
	if f == null:
		print("HOST cannot save to %s" % save_path)
		return
	f.store_string(JSON.stringify(realm.to_dict()))
	f.close()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path + ".old")
		DirAccess.rename_absolute(save_path, save_path + ".old")
	DirAccess.rename_absolute(save_path + ".new", save_path)


# ---------------------------------------------------------------- the window

func _window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	root.title = "BONSAI BADMEN 44: war server"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(900, 560)
	root.move_to_center()
	var back := ColorRect.new()
	back.color = Color("#0D0F1A")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	_label = Label.new()
	_label.position = Vector2(48, 40)
	_label.size = Vector2(804, 410)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color("#EFE7D2"))
	root.add_child(_label)
	_button = Button.new()
	_button.text = "COPY THE FRIENDS' LINK"
	_button.position = Vector2(48, 470)
	_button.add_theme_font_size_override("font_size", 24)
	_button.visible = false
	_button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(link)
		_button.text = "COPIED")
	root.add_child(_button)


func _show(text: String) -> void:
	if _label != null:
		_label.text = text


func _status() -> void:
	if _label == null:
		return
	var names: Array = []
	for id in realm.folk:
		if realm.folk[id].on:
			names.append(realm.folk[id].name)
	var out := "THE WAR IS RUNNING. Leave this window open; closing it ends the war and saves it.\n\n"
	if link != "":
		out += "Friends' link (new each time you start this):\n%s\n\n" % link
	elif _tunnel >= 0:
		out += "Getting a link for friends. This can take half a minute.\n\n"
	elif _arg("tunnel") != "":
		out += "The tunnel program did not start, so only this machine can join.\n\n"
	out += "On this machine: http://localhost:%d\n\n" % port
	out += "In the war now: %s\nClans: %s" % [", ".join(names) if not names.is_empty() else "nobody yet", ", ".join(realm.clans.values().map(func(s): return s.name))]
	_label.text = out
	_button.visible = link != ""


## cloudflared writes the address it was given into its log.
func _read_tunnel() -> void:
	if not FileAccess.file_exists(_tunnel_log):
		return
	var re := RegEx.create_from_string("https://[a-z0-9-]+\\.trycloudflare\\.com")
	for m in re.search_all(FileAccess.get_file_as_string(_tunnel_log)):
		if m.get_string() != "https://api.trycloudflare.com":
			link = m.get_string()
			print("HOST link %s" % link)
			_status()
			return


# ---------------------------------------------------------------- connections

func _accept(now: int) -> void:
	while _server.is_connection_available():
		var c := Conn.new()
		c.tcp = _server.take_connection()
		c.heard = now
		if _conns.size() >= CONNS:
			c.tcp.disconnect_from_host()
			continue
		c.tcp.set_no_delay(true)
		_conns.append(c)


func _gone(c: Conn) -> void:
	if c.dead:
		return
	c.dead = true
	_conns.erase(c)
	c.tcp.disconnect_from_host()
	if c.id != "":
		realm.leave(c.id)
		print("HOST left %s" % c.id)
		c.id = ""
		_status()


func _serve(c: Conn, now: int) -> void:
	c.tcp.poll()
	if c.tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED or now - c.heard > QUIET and c.out.is_empty():
		_gone(c)
		return
	var n := c.tcp.get_available_bytes()
	if n > 0:
		c.heard = now
		var got := c.tcp.get_partial_data(mini(n, READ_MAX))
		if got[0] != OK:
			_gone(c)
			return
		c.buf.append_array(got[1])
		if c.ws:
			_frames(c, now)
		else:
			_request(c)
	while not c.dead and not c.late.is_empty() and now >= int(c.late[0][0]):
		var m: Array = c.late.pop_front()
		_said(c, m[1], now)
	if not c.dead:
		_flush(c, now)


func _flush(c: Conn, now: int) -> void:
	while not c.out.is_empty() and now >= int(c.out[0][0]):
		var bytes: PackedByteArray = c.out[0][1]
		var r := c.tcp.put_partial_data(bytes if c.sent == 0 else bytes.slice(c.sent, c.sent + 262144))
		if r[0] != OK:
			_gone(c)
			return
		c.sent += int(r[1])
		if int(r[1]) > 0:
			c.heard = maxi(c.heard, now) if not c.ws else c.heard
		if c.sent < bytes.size():
			return
		c.out.pop_front()
		c.sent = 0
	if c.closing and c.out.is_empty():
		_gone(c)


## A page asked for, or a WebSocket.
func _request(c: Conn) -> void:
	var end := -1
	for i in range(3, c.buf.size()):
		if c.buf[i] == 10 and c.buf[i - 1] == 13 and c.buf[i - 2] == 10:
			end = i
			break
	if end < 0:
		if c.buf.size() > HEAD_MAX:
			_gone(c)
		return
	var lines := c.buf.slice(0, end).get_string_from_utf8().split("\r\n")
	c.buf = c.buf.slice(end + 1)
	if c.closing or not c.out.is_empty():
		return
	var ask := lines[0].split(" ")
	var heads := {}
	for l in lines.slice(1):
		var at := l.find(":")
		if at > 0:
			heads[l.left(at).to_lower()] = l.substr(at + 1).strip_edges()
	if ask.size() < 2 or not ask[0] in ["GET", "HEAD"]:
		_answer(c, "405 Method Not Allowed", "text/plain", "".to_utf8_buffer())
	elif String(heads.get("upgrade", "")).to_lower() == "websocket" and heads.has("sec-websocket-key"):
		var sha := HashingContext.new()
		sha.start(HashingContext.HASH_SHA1)
		sha.update((String(heads["sec-websocket-key"]) + GUID).to_utf8_buffer())
		c.out.append([0, ("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: %s\r\n\r\n" % Marshalls.raw_to_base64(sha.finish())).to_utf8_buffer()])
		c.ws = true
	else:
		_page(c, ask[1].get_slice("?", 0), ask[1].contains("?"), ask[0] == "HEAD", "gzip" in String(heads.get("accept-encoding", "")))


func _page(c: Conn, path: String, asked: bool, head: bool, gz: bool) -> void:
	path = path.uri_decode()
	if path in ["/", "/index.html"] and not asked:
		c.out.append([0, "HTTP/1.1 302 Found\r\nLocation: /?start=war\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".to_utf8_buffer()])
		c.closing = true
		return
	if path == "/":
		path = "/index.html"
	var type := String(TYPES.get(path.get_extension(), ""))
	var file := site.path_join(path.trim_prefix("/"))
	if type == "" or path.contains("..") or path.contains("\\") or path.contains(":") or path.contains("//"):
		_answer(c, "404 Not Found", "text/plain", "Not here".to_utf8_buffer())
		return
	var more := ""
	if gz and FileAccess.file_exists(file + ".gz"):
		file += ".gz"
		more = "Content-Encoding: gzip\r\n"
	if not FileAccess.file_exists(file):
		_answer(c, "404 Not Found", "text/plain", ("Not here" if path != "/index.html" else "The site folder is missing, so join with the desktop game.").to_utf8_buffer())
		return
	# Names that carry a hash or a version never change what they hold.
	more += "Cache-Control: %s\r\n" % ("no-cache" if path == "/index.html" else "public, max-age=86400")
	_answer(c, "200 OK", type, FileAccess.get_file_as_bytes(file), more, head)


func _answer(c: Conn, status: String, type: String, body: PackedByteArray, more := "", head := false) -> void:
	c.out.append([0, ("HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\n%sConnection: close\r\n\r\n" % [status, type, body.size(), more]).to_utf8_buffer()])
	if not head and not body.is_empty():
		c.out.append([0, body])
	c.closing = true


# ---------------------------------------------------------------- WebSocket frames (RFC 6455)

func _frames(c: Conn, now: int) -> void:
	while not c.dead and c.buf.size() >= 2:
		var op := c.buf[0] & 15
		var size := c.buf[1] & 127
		var at := 2
		if size == 126:
			if c.buf.size() < 4:
				return
			size = (c.buf[2] << 8) | c.buf[3]
			at = 4
		elif size == 127:
			size = FRAME_MAX + 1
		if size > FRAME_MAX or c.buf[1] & 128 == 0 or c.part.size() + size > FRAME_MAX:
			_gone(c)
			return
		if c.buf.size() < at + 4 + size:
			return
		var mask := c.buf.slice(at, at + 4)
		var body := c.buf.slice(at + 4, at + 4 + size)
		for i in size:
			body[i] = body[i] ^ mask[i & 3]
		var last := c.buf[0] & 128 != 0
		c.buf = c.buf.slice(at + 4 + size)
		match op:
			0, 1, 2:
				c.part.append_array(body)
				if last:
					var m: Variant = JSON.parse_string(c.part.get_string_from_utf8())
					c.part = PackedByteArray()
					if m is Dictionary:
						if lag > 0:
							c.late.append([now + lag, m])
						else:
							_said(c, m, now)
			8:
				_gone(c)
				return
			9:
				c.spent += 1.0
				c.out.append([0, _frame(10, body)])


static func _frame(op: int, body: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray([128 | op])
	if body.size() < 126:
		out.append(body.size())
	elif body.size() < 65536:
		out.append_array(PackedByteArray([126, body.size() >> 8, body.size() & 255]))
	else:
		out.append_array(PackedByteArray([127, 0, 0, 0, 0, (body.size() >> 24) & 255, (body.size() >> 16) & 255, (body.size() >> 8) & 255, body.size() & 255]))
	out.append_array(body)
	return out


func _send(c: Conn, m: Dictionary) -> void:
	c.out.append([Time.get_ticks_msec() + lag if lag > 0 else 0, _frame(1, JSON.stringify(m).to_utf8_buffer())])


# ---------------------------------------------------------------- what games say

static func _num(m: Dictionary, keys: Array) -> bool:
	return keys.all(func(k): return typeof(m.get(k, 0)) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(m.get(k, 0))))


static func _wear(v: Variant) -> Array:
	return [String(v[0]).left(40), String(v[1]).left(40)] if v is Array and v.size() == 2 and v[0] is String and v[1] is String else ["", ""]


func _said(c: Conn, m: Dictionary, now: int) -> void:
	# Forty things a second is far more than a game says.
	c.spent += 1.0
	if c.spent > 200.0 or c.closing:
		_gone(c)
		return
	var k := String(m.get("k", "")) if m.get("k") is String else ""
	if k == "p":
		_send(c, {"k": "p", "t": m.get("t", 0)})
		return
	if c.id == "":
		if k == "hi":
			_hello(c, m)
		return
	match k:
		"f":
			if _num(m, ["x", "z", "yaw", "up", "dx", "dz", "n", "s", "b"]):
				var back: Dictionary = realm.feet(c.id, m)
				if not back.is_empty():
					_send(c, {"k": "back"}.merged(back))
		"c":
			if m.get("c") is Dictionary and _num(m.c, ["dx", "dz"]) and m.c.get("c") is String:
				realm.fight(c.id, m.c)
		"o":
			if m.get("c") is Dictionary and _num(m, ["i"]) and _num(m.c, ["n", "to", "gate", "look", "i"]):
				var i := int(m.get("i", 0))
				c.rev = -1
				c.next_clans = 0
				if not realm.fresh(c.id, i):
					return
				c.acked = i
				var no := _order(c.id, m.c)
				if no != "" and not (m.c.get("do") is String and m.c.do == "work"):  # a hammer's last blow may come after the wall is whole
					realm.refused(c.id, i, no)
					_send(c, {"k": "no", "i": c.acked, "why": no})
		"u": realm.use(c.id)
		"x": realm.rope(c.id)
		"g":
			if m.get("w") is String and m.get("r") is String:
				realm.arm(c.id, m.w, m.r, _wear(m.get("wear")))
			if m.get("name") is String and String(m.name).strip_edges() != "":
				realm.rename(c.id, String(m.name).strip_edges().left(16))


## A building's piece out of somebody's words, or [].
static func _piece(v: Variant) -> Array:
	if not v is Array or v.size() != 4 or not v[0] is String:
		return []
	for i in [1, 2, 3]:
		if not typeof(v[i]) in [TYPE_INT, TYPE_FLOAT] or not absf(float(v[i])) < 10000.0:
			return []
	return [String(v[0]).left(12), int(v[1]), int(v[2]), posmod(int(v[3]), 4)]


## The clans for one player, only what changed since they were last told: {"all": [ids], "c": {id: state}, "b": {id: what is
## built there}}. The buildings go apart: they are much the larger part and change seldom.
func _news(c: Conn) -> Dictionary:
	var now: Dictionary = realm.clans_for(c.id)
	var out := {"k": "clans", "a": c.acked, "all": now.keys(), "c": {}, "b": {}}
	for cid: String in now:
		var s: Dictionary = (now[cid] as Dictionary).duplicate()
		var built: Array = s.get("built", [])
		s.erase("built")
		var was: Array = c.told.get(cid, [0, 0])
		var is_ := [hash(s), hash(built)]
		if is_[0] != was[0]:
			out.c[cid] = s
		if is_[1] != was[1]:
			out.b[cid] = built
		c.told[cid] = is_
	for cid: String in c.told.keys():
		if not now.has(cid):
			c.told.erase(cid)
	return out


## A clan's order with only the keys the rules read, each of its own kind.
func _order(id: String, m: Dictionary) -> String:
	var c := {}
	for k in ["do", "id", "who", "key", "name", "mask", "cord", "code"]:
		if m.has(k):
			if not m[k] is String or String(m[k]).length() > 60:
				return "That makes no sense"
			c[k] = m[k]
	for k in ["n", "to", "gate", "look", "i"]:
		if m.has(k):
			c[k] = int(m[k])
	if m.has("p"):
		c["p"] = _piece(m.p)
		if c.p.is_empty():
			return "That makes no sense"
	if m.has("pieces") and c.get("do", "") != "drop":
		if not m.pieces is Array or m.pieces.size() > 100:
			return "That makes no sense"
		c["pieces"] = m.pieces.map(_piece)
		if c.pieces.has([]):
			return "That makes no sense"
	if m.has("on"):
		c["on"] = m.on is bool and m.on
	for k in ["square", "vault_at"]:
		if m.has(k):
			if not m[k] is Array or m[k].size() != 2 or not typeof(m[k][0]) in [TYPE_INT, TYPE_FLOAT] or not typeof(m[k][1]) in [TYPE_INT, TYPE_FLOAT]:
				return "That makes no sense"
			c[k] = [int(m[k][0]), int(m[k][1])]
	if m.has("keys"):
		if not m.keys is Array or m.keys.size() > 40 or m.keys.any(func(x): return not x is String):
			return "That makes no sense"
		c["keys"] = m.keys
	if m.has("cost"):
		if not m.cost is Dictionary or m.cost.size() > 8:
			return "That makes no sense"
		c["cost"] = {}
		for x in m.cost:
			if not typeof(m.cost[x]) in [TYPE_INT, TYPE_FLOAT]:
				return "That makes no sense"
			c.cost[x] = int(m.cost[x])
	return realm.order(id, c)


func _hello(c: Conn, m: Dictionary) -> void:
	if not m.get("key") is String or String(m.key).length() < 16 or String(m.key).length() > 80 or not m.get("name") is String:
		return
	# Known by a hash of their key, which nobody else is told.
	var id := "p" + String(m.key).sha256_text().left(12)
	var on := 0
	for o: Conn in _conns.duplicate():
		if o.id == id and o != c:
			_send(o, {"k": "full", "why": "You joined from somewhere else."})
			o.id = ""
			o.closing = true
		elif o.id != "":
			on += 1
	if on >= int(O.seats):
		_send(c, {"k": "full", "why": "The war is full."})
		c.closing = true
		return
	c.id = id
	var called := String(m.name).strip_edges().left(16)
	realm.enter(id, called if called != "" else "Nobody", String(m.get("w", "")) if m.get("w") is String else "", String(m.get("r", "")) if m.get("r") is String else "", _wear(m.get("wear")))
	var f: Dictionary = realm.folk[id]
	# What of their last orders was done, for a game whose line dropped: it sends the rest again.
	var last: Array = realm.run_of(id, String(m.run).left(40) if m.get("run") is String else "")
	c.acked = last[0]
	_send(c, {"k": "in", "id": id, "x": f.x, "z": f.z, "n": f.epoch, "t": realm.sim.tick, "a": last[0], "nos": last[1]})
	print("HOST joined %s %s" % [id, called])
	_status()


# ---------------------------------------------------------------- a tick for everyone

func _tick(now: int) -> void:
	var t0 := Time.get_ticks_usec()
	realm.clock = _clock()
	var ev: Array = realm.step()
	for c: Conn in _conns:
		c.spent = maxf(c.spent - 4.0, 0.0)
		if c.id == "" or not realm.sim.players.has(c.id):
			continue
		if c.out.size() > 100 + lag / 20:
			continue  # it cannot keep up: what it misses is in the next one
		if c.rev != realm.rev and now >= c.next_clans or now >= c.next_clans + 2000:
			c.rev = realm.rev
			c.next_clans = now + 500
			_send(c, _news(c))
		var m: Dictionary = realm.view(c.id)
		m["k"] = "s"
		m["t"] = realm.sim.tick
		var hears: Array = ev.filter(func(e): return realm.hears(c.id, e))
		if not hears.is_empty():
			m["e"] = hears
		_send(c, m)
	_took = maxf(_took, (Time.get_ticks_usec() - t0) / 1000.0)
	if realm.sim.tick % 300 == 0:
		print("HOST tick=%d on=%d worst=%.1fms" % [realm.sim.tick, _conns.filter(func(c): return c.id != "").size(), _took])
		_took = 0.0
		_status()

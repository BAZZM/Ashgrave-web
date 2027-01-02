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
## `--sealed` begins a sealed realm (war_ledger.gd, docs/p09/clans.md), which keeps everybody's goods itself and takes numbered
## orders alone; its save is a file of its own. `--die-at=applied|saved|told --die-seq=N` ends the program as a crash would, for a
## check: when order N of somebody's is done but not on disk, on disk but not answered, or answered.
##
## Messages are JSON in WebSocket text frames. From a game: {"k": "hi", "key", "name", "w", "r", "wear"}, "f" feet, "c" a blow,
## "o" a clan order {"i", "c"}, "u" use, "x" rope, "g" gear, "p" ping. To it: "in", "s" (a tick), "clans", "no" (an order refused),
## "back" (feet put back), "p", "full". A newer game first asks "who" and is told {"k": "realm", "realm", "n" (a number used once), "sealed"}; then
## it says "look" (to be told of its clan, "glance", without coming in) or "hi" with {"id", "p"} in place of its key: _proved. In a
## sealed realm {"k": "t", "seq", "c"} is an order and {"k": "q", "seq"} asks what became of one; both bring {"k": "r"}, a receipt. {"do": "gather", "id"} names a
## spot of those that "in" listed ("spots": [id, x, z, mat, label, kind]) and nothing else; "glance" tells which are bare and until when ("bare", by its clock "at"). What they hold is written at _said and _tick.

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
	var nonce := ""  # what this line has to answer for to prove who it is
	var look := ""  # who only looks in, or ""
	var next_look := 0  # apart from next_clans: who looked in and then came in on one line is told both
	var seen := 0  # hash of what they were last told
	var owed := 0  # the last goods for their bag that are on disk as told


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
var _moved := false  # goods of an open war went between a bag and what is kept here: on disk before anybody is told (_tick)
var _walked := false  # somebody of a sealed realm went somewhere since the last save
var _stop := 0
var _tunnel := -1
var _tunnel_log := ""
var _tunnel_at := 0
var _label: Label
var _button: Button
var _took := 0.0
var _begun := false
var _due: Array = []  # [connection, player id, receipt]: said once they are on disk
var _next_commit := 0
# Optional local supervisor performs an fsync and atomic replacement before
# the host releases receipts. Its nonce also separates abandoned requests.
var _keeper := ""
var _serial := 0
var _stalled := false
var _die_at := ""
var _die_seq := 0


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
	if _stalled:
		quit(1)
		return false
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
	# Sealed walks have a shorter exposure. Ordered changes still commit
	# before their receipts and the ordinary war keeps its original interval.
	var interval := 1000 if realm.ledger != null else SAVE_SOON
	if _due.is_empty() and (now - _saved > SAVE_EVERY or now - _saved > interval and (realm.rev != _saved_rev or realm.ledger != null and (realm.ledger.dirty or _walked))):
		_save(now)
	if _tunnel >= 0 and link == "" and now >= _tunnel_at:
		_tunnel_at = now + 500
		_read_tunnel()
	if _keeper != "" and FileAccess.file_exists(save_path + "." + _keeper + ".stop"):
		quit()
		return false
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
	_keeper = _arg("keeper")
	var sealed: bool = OS.get_cmdline_user_args().has("--sealed")
	save_path = _arg("save", save_path if not sealed else "user://war_sealed.json")
	_die_at = _arg("die-at")
	_die_seq = int(_arg("die-seq", "0"))
	site = _arg("site", OS.get_executable_path().get_base_dir().path_join("site"))
	if _arg("stop-after") != "":
		_stop = Time.get_ticks_msec() + int(float(_arg("stop-after")) * 1000.0)
	var World: GDScript = load("res://scripts/war_world.gd")
	var world: Dictionary = World.make(1)
	world["bank"] = {"x": roundi(Land.START.x * 100.0), "z": roundi(Land.START.z * 100.0), "r": 300}
	world["mats"] = Craft.MATS
	realm = Realm.new(world, World.blocked, int(_arg("seed", str(randi() | 1))), _clock())
	if _keeper != "" and (not sealed or _keeper.length() != 32 or not _keeper.is_valid_hex_number() or OS.get_cmdline_user_args().has("--fresh")):
		print("HOST fail keeper options")
		realm = null
		return false
	if not OS.get_cmdline_user_args().has("--fresh") and not _load():
		print("HOST fail saved realm needs recovery")
		realm = null
		return false
	if sealed and realm.ledger == null and (realm.rid != "" or not realm.folk.is_empty() or not realm.seal_off()):
		# An open war's goods are its players' own word: it is not made into a sealed one.
		print("HOST fail sealed: %s" % ("that save is of an open war: give another --save" if realm.rid != "" or not realm.folk.is_empty() else "this pack has no ledger"))
		realm = null
		return false
	if realm.ledger != null and (OS.get_cmdline_user_args().has("--lan") or _arg("tunnel") != ""):
		print("HOST fail sealed realms are loopback only")
		realm = null
		return false
	if realm.rid == "":
		realm.rid = Crypto.new().generate_random_bytes(8).hex_encode()
		realm.rev += 1
	realm.first_code = _arg("code")
	realm.raid_in = int(_arg("raid-in", "-1"))
	realm.settle_bands()
	# Only this machine, which is all the tunnel needs, unless the home network is asked for.
	var e := _server.listen(port, "*" if OS.get_cmdline_user_args().has("--lan") else "127.0.0.1")
	_window()
	if e != OK:
		realm = null
		_show("Port %d is taken. Is the war already running on this machine?" % port)
		print("HOST fail port %d" % port)
		return DisplayServer.get_name() != "headless"
	_next = Time.get_ticks_msec()
	_saved = _next
	if _keeper != "" and not _save(_next):
		return false
	print("HOST ready port=%d site=%s clans=%d%s" % [port, FileAccess.file_exists(site.path_join("index.html")), realm.clans.size(), " sealed" if realm.ledger != null else ""])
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

func _load() -> bool:
	if _keeper != "" and not FileAccess.file_exists(save_path) and FileAccess.file_exists(save_path + ".old"):
		return false
	for path: String in [save_path, save_path + ".old"]:
		if not FileAccess.file_exists(path):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary and realm.from_dict(d):
			return true
		if _keeper != "":
			return false  # never silently roll back a committed receipt
		# A new war is saved over it before long: what could not be read is kept.
		print("HOST cannot read %s: kept as .bad" % path)
		DirAccess.copy_absolute(path, path + ".bad")
	return true


func _sync() -> bool:
	_serial += 1
	var stem := save_path + "." + _keeper
	var request := FileAccess.open(stem + ".request", FileAccess.WRITE)
	if request == null:
		return false
	request.store_line(str(_serial))
	request.close()
	var until := Time.get_ticks_msec() + 3000
	var ack := stem + ".ok"
	while Time.get_ticks_msec() < until:
		if FileAccess.file_exists(ack) and FileAccess.get_file_as_string(ack).strip_edges() == str(_serial):
			return true
		OS.delay_msec(4)
	return false


## The last save is kept beside the new one, so a stop halfway loses neither. True when all of it is there under its name. (It has
## been handed to the system by then, so it outlives this program; a power cut may still lose the last of it.)
func _save(now: int) -> bool:
	if _stalled:
		return false
	_saved = now
	var rev: int = realm.rev
	var text := JSON.stringify(realm.to_dict())
	var f := FileAccess.open(save_path + ".new", FileAccess.WRITE)
	var ok := f != null and f.store_string(text)
	if f != null:
		f.flush()
		ok = ok and f.get_error() == OK and f.get_length() == text.to_utf8_buffer().size()
		f.close()
	if _keeper != "":
		if not ok or not _sync():
			_stalled = true
			print("HOST fail keeper write was not acknowledged")
			return false
	elif ok and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path + ".old")
		DirAccess.rename_absolute(save_path, save_path + ".old")
	if not ok or (_keeper == "" and DirAccess.rename_absolute(save_path + ".new", save_path) != OK):
		print("HOST cannot save to %s" % save_path)
		return false
	_saved_rev = rev
	_walked = false
	if realm.ledger != null:
		realm.ledger.dirty = false
		if realm.house != null:
			realm.house.changed = false
	return true


## Receipts are said once what they tell of is on disk: a crash before that undoes the order for everybody, and its asker, having heard
## nothing, asks again under the same number. Five saves a second at most.
func _commit(now: int) -> void:
	if _due.is_empty() or now < _next_commit:
		return
	var mine: bool = _due.any(func(d: Array) -> bool: return int(d[2].seq) == _die_seq)
	if mine:
		_die("applied")
	if realm.ledger.dirty:
		_next_commit = now + 200
		if not _save(now):
			_next_commit = now + 1000
			return
	if mine:
		_die("saved")
	for d: Array in _due:
		if not d[0].dead and d[0].id == d[1]:
			_send(d[0], {"k": "r", "realm": realm.rid}.merged(d[2]))
			_flush(d[0], now)
	_due = []
	if mine:
		_die("told")


## End as a crash does, with nothing put in order (`--die-at`).
func _die(at: String) -> void:
	if _die_at == at:
		print("HOST dies %s" % at)
		OS.kill(OS.get_process_id())
		OS.delay_msec(5000)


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
		if realm.ledger != null:
			_answer(c, "403 Forbidden", "text/plain", PackedByteArray())
			return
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
	if _stalled:
		return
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
		match k:
			"hi": _hello(c, m)
			"who":
				c.nonce = Crypto.new().generate_random_bytes(16).hex_encode()
				_send(c, {"k": "realm", "realm": realm.rid, "n": c.nonce, "sealed": realm.ledger != null})
			"look":
				c.look = _proved(c, m)
				c.seen = 0
				if c.look == "":
					_send(c, {"k": "stranger"})
		return
	match k:
		"vault":
			var previous: int = int(realm.folk[c.id].get("transfer", {}).get("seq", 0))
			var result: Dictionary = realm.vault_receipt(c.id, m)
			if result.is_empty():
				return
			if int(result.seq) != previous and not _save(now):
				_stalled = true
				return
			c.rev = -1
			c.next_clans = 0
			_send(c, {"k": "vault", "realm": realm.rid, "member": c.id, "receipt": result})
		"f":
			if _num(m, ["x", "z", "yaw", "up", "dx", "dz", "n", "s", "b"]):
				var was := Vector2i(realm.folk[c.id].x, realm.folk[c.id].z)
				var back: Dictionary = realm.feet(c.id, m)
				# Where a player stands says what they may gather, so a stop loses no more than a few seconds of the way.
				_walked = _walked or realm.ledger != null and was != Vector2i(realm.folk[c.id].x, realm.folk[c.id].z)
				if not back.is_empty():
					_send(c, {"k": "back"}.merged(back))
		"c":
			if m.get("c") is Dictionary and _num(m.c, ["dx", "dz"]) and m.c.get("c") is String:
				realm.fight(c.id, m.c)
		"t", "q":
			if realm.ledger != null and _num(m, ["seq"]) and m.get("seq",0) == int(m.get("seq",0)) and m.get("realm") == realm.rid and _due.size() < 1000:
				var seq := int(m.get("seq", 0))
				if k == "q":
					_due.append([c, c.id, realm.ledger.recall(c.id, seq)])
				elif m.get("c") is Dictionary and _num(m.c, ["n", "to", "gate", "look", "i"]):
					var o := _clean(m.c)
					_due.append([c, c.id, realm.deal(c.id, seq, o) if not o.is_empty() else
						{"seq": seq, "h": "", "ok": false, "why": "That makes no sense", "bag": {}, "next": int(realm.ledger.row(c.id).seq) + 1}])
					c.rev = -1
					c.next_clans = 0
		"o":
			if realm.ledger != null:
				if _num(m, ["i"]):
					_send(c, {"k": "no", "i": int(m.get("i", 0)), "why": "This war keeps its own goods: it wants a newer game"})
			elif m.get("c") is Dictionary and _num(m, ["i"]) and _num(m.c, ["n", "to", "gate", "look", "i"]):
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
				_moved = _moved or no == "" and m.c.do != "work"
		"u":
			if realm.ledger == null:
				realm.use(c.id)
		"x":
			if realm.ledger == null:
				realm.rope(c.id)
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


func _order(id: String, m: Dictionary) -> String:
	var c := _clean(m)
	return realm.order(id, c) if not c.is_empty() else "That makes no sense"


## A clan's order with only the keys the rules read, each of its own kind, or {}.
static func _clean(m: Dictionary) -> Dictionary:
	if m.get("do") in ["open_house","house"]:
		return (load("res://scripts/realm_orders.gd") as GDScript).clean_house(m)
	var c := {}
	if m.get("do") is String and m.do == "gather" and m.size() != 2:
		c["n"] = 0  # it says more than where: the ledger refuses it, whatever that was
	for k in ["do", "id", "who", "key", "name", "mask", "cord", "code"]:
		if m.has(k):
			if not m[k] is String or String(m[k]).length() > 60:
				return {}
			c[k] = m[k]
	for k in ["n", "to", "gate", "look", "i"]:
		if m.has(k):
			if not (m[k] is int or m[k] is float) or not is_finite(float(m[k])) or m[k] != int(m[k]):
				return {}
			c[k] = int(m[k])
	if m.has("p"):
		c["p"] = _piece(m.p)
		if c.p.is_empty():
			return {}
	if m.has("pieces") and c.get("do", "") != "drop":
		if not m.pieces is Array or m.pieces.size() > 100:
			return {}
		c["pieces"] = m.pieces.map(_piece)
		if c.pieces.has([]):
			return {}
	if m.has("on"):
		c["on"] = m.on is bool and m.on
	for k in ["square", "vault_at"]:
		if m.has(k):
			if not m[k] is Array or m[k].size() != 2 or not typeof(m[k][0]) in [TYPE_INT, TYPE_FLOAT] or not typeof(m[k][1]) in [TYPE_INT, TYPE_FLOAT]:
				return {}
			c[k] = [int(m[k][0]), int(m[k][1])]
	if m.has("keys"):
		if not m.keys is Array or m.keys.size() > 40 or m.keys.any(func(x): return not x is String):
			return {}
		c["keys"] = m.keys
	if m.has("cost"):
		if not m.cost is Dictionary or m.cost.size() > 8:
			return {}
		c["cost"] = {}
		for x in m.cost:
			if not typeof(m.cost[x]) in [TYPE_INT, TYPE_FLOAT]:
				return {}
			c.cost[x] = int(m.cost[x])
	return c


## Who this line has shown itself to be, or "". Its game sends no key: {"id", "p"}, p being the HMAC-SHA256 of "<the number it was given>|<this
## realm>|<id>" under the hash of its key, which the server has from the first time ("v", taken only for an id nobody has here). So what
## goes over the line is worth nothing to who hears it, on another line or in another realm.
func _proved(c: Conn, m: Dictionary) -> String:
	if c.nonce == "" or not m.get("id") is String or not m.get("p") is String:
		return ""
	var id := String(m.id)
	var said := "%s|%s|%s" % [c.nonce, realm.rid, id]
	c.nonce = ""
	var seal := String(realm.seals.get(id, ""))
	var new: bool = seal == "" and not realm.folk.has(id) and m.get("v") is String and String(m.v).length() == 64 and String(m.v).is_valid_hex_number() and id == "p" + String(m.v).left(12)
	if new:
		seal = m.v
	var crypto := Crypto.new()
	if seal == "" or not crypto.constant_time_compare(crypto.hmac_digest(HashingContext.HASH_SHA256, seal.to_utf8_buffer(), said.to_utf8_buffer()), String(m.p).hex_decode() if String(m.p).is_valid_hex_number() else PackedByteArray([0])):
		return ""
	if _keeper != "" and m.k == "hi":
		var roster := save_path + ".invited"
		if not FileAccess.file_exists(roster) or not id in FileAccess.get_file_as_string(roster).replace("\r", "").split("\n"):
			_send(c, {"k": "full", "why": "Private realm. Ask the host to admit " + id + ", then retry."})
			print("HOST invite " + id)
			c.closing = true
			return ""
	if new and String(m.get("k", "")) == "hi":
		realm.seals[id] = seal
	return id


func _hello(c: Conn, m: Dictionary) -> void:
	if not m.get("name") is String:
		return
	var id := ""
	if m.has("p"):
		id = _proved(c, m)
		if c.closing:
			return
	elif realm.ledger == null and m.get("key") is String and String(m.key).length() >= 16 and String(m.key).length() <= 80:
		# An older game sends its key. Known by a hash of it, which nobody else is told. The id is only the hash's beginning, so all of
		# the hash has to be the one seen before: another key that begins the same is somebody else's.
		var seal := String(m.key).sha256_text()
		id = "p" + seal.left(12)
		if String(realm.seals.get(id, seal)) != seal:
			id = ""
		else:
			realm.seals[id] = seal
	if id == "":
		_send(c, {"k": "full", "why": "The war could not tell who you are." if m.has("p") or realm.ledger == null else "This war keeps its own goods: it wants a newer game."})
		c.closing = true
		return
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
	if realm.ledger != null:
		c.look = id
		c.seen = 0
	var called := String(m.name).strip_edges().left(16)
	realm.enter(id, called if called != "" else "Nobody", String(m.get("w", "")) if m.get("w") is String else "", String(m.get("r", "")) if m.get("r") is String else "", _wear(m.get("wear")))
	var f: Dictionary = realm.folk[id]
	# What of their last orders was done, for a game whose line dropped: it sends the rest again.
	var last: Array = realm.run_of(id, String(m.run).left(40) if m.get("run") is String else "")
	c.acked = last[0]
	var said := {"k": "in", "id": id, "x": f.x, "z": f.z, "n": f.epoch, "t": realm.sim.tick, "a": last[0], "nos": last[1], "realm": realm.rid}
	if realm.ledger == null:
		said["receipt"] = f.get("transfer", {})
	if realm.ledger != null:
		said.merge({"seq": realm.ledger.row(id).seq, "bag": realm.ledger.row(id).bag, "spots": realm.ledger.spots.keys().map(func(k: String) -> Array:
			var s: Dictionary = realm.ledger.spots[k]
			return [k, s.x, s.z, s.mat, s.label, s.kind])})
	_send(c, said)
	print("HOST joined %s %s" % [id, called])
	_status()


# ---------------------------------------------------------------- a tick for everyone

func _tick(now: int) -> void:
	var t0 := Time.get_ticks_usec()
	realm.clock = _clock()
	_commit(now)
	if _stalled:
		return
	var ev: Array = realm.step()
	# Do not publish cards, stake changes or timeout results ahead of the
	# matching keeper journal, including turns with no new client receipt.
	if realm.house != null and realm.house.changed and not _save(now):
		_stalled = true
		return
	if realm.ledger == null:
		# A game keeps its own bag and forgets an order once told it is done: a crash before the save gave it the goods twice.
		for c: Conn in _conns:
			if c.id != "" and c.owed != int(realm.folk[c.id].get("owe_n", 0)):
				c.owed = int(realm.folk[c.id].get("owe_n", 0))
				_moved = true
		if _moved:
			_moved = false
			if not _save(now):
				_stalled = true
				return
	for c: Conn in _conns:
		c.spent = maxf(c.spent - 4.0, 0.0)
		if _due.is_empty() and c.look != "" and now >= c.next_look and c.out.size() < 100:
			c.next_look = now + 1000
			var g: Dictionary = realm.glance(c.look)
			if c.id == c.look and realm.ledger != null:
				g["pacts"] = realm.diplomacy(c.id)
				g["history"] = realm.ledger.impacts(c.id).slice(-12)
			if c.id == c.look and realm.house != null:
				g["table"] = realm.house.panel(c.id,realm.ledger,realm.clock)
			if hash(g) != c.seen:
				c.seen = hash(g)
				_send(c, {"k": "glance"}.merged({"at": realm.clock} if realm.ledger != null else {}).merged(g))
		if c.id == "" or not realm.sim.players.has(c.id):
			continue
		if c.out.size() > 100 + lag / 20:
			continue  # it cannot keep up: what it misses is in the next one
		if _due.is_empty() and (c.rev != realm.rev and now >= c.next_clans or now >= c.next_clans + 2000):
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

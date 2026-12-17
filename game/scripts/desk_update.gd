extends Node
## The desktop build's self-updater (docs/DESKTOP.md, "The updater"). A tester downloads the game once; after that the
## game fetches each newer pack itself.
##
## What can be replaced is the pack (the game: scripts, data, art, sound), never the engine (the .exe). At launch the
## game reads a small manifest from URL: {"build": N, "pck_url": "...", "size": bytes, "sha256": "...", "engine": "4.5.2"}
## (tools/desktop.py writes it: dist/desktop.json; size and sha256 are the download's, and when pck_url is a .zip
## pck_size and pck_sha256 are the pack's inside it). When N is above the running build the pack is downloaded to
## user://update/game_<N>.pck, its size and SHA-256 are checked, and the game is started again on it: the engine is run
## with `--main-pack <that file>`, so the whole game, with its settings, autoloads and class list, comes from the new
## pack. Loading a pack over a running game cannot do that: scripts already loaded stay as they were.
##
## Every later launch starts on the pack beside the .exe, finds the newer one (boot(), called first thing by desk.gd)
## and starts again on it. It fails safe: with no network, a bad manifest, a broken download or a wrong hash the game
## plays what it has. A downloaded pack that does not start is marked bad and never tried again (boot()). The pack
## before the newest is kept (state "prev") and is what a bad newest falls back to; the pack beside the .exe is never
## touched.
## `--no-update` as a game argument turns all of it off; `--update-url=URL` reads another manifest.

## The manifest. One place to change where updates come from. tools/desktop.py --update-url=... sets another in a
## pack (desk_build.json "update_url"; "" there turns the updater off, as a Steam build must: Steam updates the game).
const URL := "https://github.com/BAZZM/Ashgrave-web/releases/latest/download/desktop.json"
const DIR := "user://update"
const STATE := DIR + "/state.json"
const MAX_TRIES := 2  # launches of a downloaded pack that hung or ended before its first frame, before it is marked bad
const WAIT_S := 25.0  # how long boot() waits for the pack it started to draw a frame
const MAX_SIZE := 2 << 30

var desk: Node
## off, idle, checking, downloading, ready (downloaded: restart to play it), current, failed, engine (needs a new .exe).
var state := "idle"
var note := ""
var new_build := 0
var total := 0
var _http: HTTPRequest
var _manifest := {}
var _part := ""
var _alive := 0.0
var _marked := false
var _note_age := 0.0


static func read_state() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATE)) if FileAccess.file_exists(STATE) else null
	var st: Dictionary = d if d is Dictionary else {}
	if not st.get("bad") is Array:
		st["bad"] = []
	return st


static func write_state(st: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(STATE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(st))


static func _entry_ok(e: Variant) -> bool:
	if not e is Dictionary or not e.get("file") is String or not (e.file as String).is_valid_filename():
		return false
	var path := DIR + "/" + (e.file as String)
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_length() == int(e.get("size", -1))


## The build number boot() started this run on (a downloaded pack, named on the command line), or 0: the pack beside
## the .exe. boot() says so with the game argument MARK, since the engine does not hand `--main-pack` on to scripts.
const MARK := "--on-update="


static func on_main_pack() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(MARK):
			return maxi(int(a.trim_prefix(MARK)), 1)
	return 0


static func off() -> bool:
	return "--no-update" in OS.get_cmdline_user_args() or OS.has_feature("editor")


## The arguments this run was given, for the next one.
static func _args() -> PackedStringArray:
	var out := PackedStringArray()
	var skip := false
	for a in OS.get_cmdline_args():
		if skip or a == "--main-pack":
			skip = a == "--main-pack"
			continue
		if a == "--" or a in OS.get_cmdline_user_args():
			continue
		out.append(a)
	out.append("--")
	for a in OS.get_cmdline_user_args():
		if not a.begins_with(MARK):
			out.append(a)
	return out


## Called first thing at launch (desk.gd). When a downloaded pack newer than this one (`own`) is on disk and has not
## failed, the game is started again on it; true then, and the caller quits. Otherwise false: play this pack.
##
## This run waits (its window shows the loading picture) until the new one has drawn a frame, which it says by
## setting "boot" "tries" to 0 in the state file. If the new one ends before that, this run carries on as the game,
## so a broken update costs the player nothing; that is one try, and no other pack is started in this run (the count
## is the one "boot" entry). If it neither ends nor draws within WAIT_S (a hang, or a very slow start) this run leaves,
## which is a try too. MAX_TRIES tries and the pack is marked bad.
static func boot(own: int) -> bool:
	if off() or on_main_pack() > 0 or not FileAccess.file_exists(STATE):
		return false
	var st := read_state()
	var keep := []
	var started := false
	var early := false
	for key in ["cur", "prev"]:
		var e: Variant = st.get(key)
		if not _entry_ok(e) or int(e.build) <= own or float(e.build) in st.bad:
			continue
		keep.append(e.file)
		if started or early:
			continue
		var b: Dictionary = st.get("boot", {}) if st.get("boot") is Dictionary else {}
		var tries := int(b.get("tries", 0)) if int(b.get("build", 0)) == int(e.build) else 0
		if tries >= MAX_TRIES:
			st.bad.append(float(e.build))
			keep.erase(e.file)
			print("DESK update: build %d did not start %d times; not used again" % [int(e.build), tries])
			continue
		st["boot"] = {"build": int(e.build), "tries": tries + 1}
		write_state(st)
		var args := PackedStringArray(["--main-pack", ProjectSettings.globalize_path(DIR + "/" + (e.file as String))])
		args.append_array(_args())
		args.append(MARK + str(int(e.build)))
		var pid := OS.create_process(OS.get_executable_path(), args)
		if pid <= 0:
			st["boot"] = b
			continue
		print("DESK update: starting build %d" % int(e.build))
		started = true
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < WAIT_S * 1000.0:
			OS.delay_msec(100)
			var now: Variant = read_state().get("boot")
			if now is Dictionary and int(now.get("build", 0)) == int(e.build) and int(now.get("tries", 1)) == 0:
				break  # it drew a frame
			if not OS.is_process_running(pid):
				# It ended before its first frame. That is one try (written above), since the cause need not be the
				# pack: the window closed while loading, a log-off, a scanner holding the new file.
				started = false
				if tries + 1 >= MAX_TRIES:
					st.bad.append(float(e.build))
					keep.erase(e.file)
					print("DESK update: build %d did not start %d times; not used again" % [int(e.build), tries + 1])
				else:
					early = true
					print("DESK update: build %d did not start; it is tried once more at the next launch" % int(e.build))
				break
	if not started:
		write_state(st)
	# Packs no entry names any more (older than this one, bad, or left half-written) are deleted.
	var dir := DirAccess.open(DIR)
	if dir != null:
		for f in dir.get_files():
			if f.begins_with("game_") and not f in keep:
				dir.remove(f)
	return started


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if off() or url() == "":
		state = "off"
		return
	# The test robots play offline and unattended: they do not look for updates unless a manifest is named.
	if _arg("--update-url=") == "":
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--autoplay=") or a.begins_with("--golden=") or a.begins_with("--shot=") or a == "--offline":
				state = "off"
				return
	check.call_deferred()


func _arg(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return ""


func url() -> String:
	var a := _arg("--update-url=")
	if a != "":
		return a
	return str(desk.info.get("update_url", URL)) if desk != null else URL


## The build in play: the pack's own number (a downloaded pack's manifest number, if that is higher, so a manifest
## that overstates a pack does not fetch it again at every launch).
func running() -> int:
	return maxi(desk.build if desk != null else 0, on_main_pack())


func _process(delta: float) -> void:
	_alive += delta
	_note_age += delta
	# The second frame of a downloaded pack: it works. boot(), in the run that started this one, is waiting to read it.
	if not _marked and _alive > 0.0 and Engine.get_process_frames() > 2:
		_marked = true
		if on_main_pack() > 0:
			var st := read_state()
			if st.get("boot") is Dictionary:
				st.boot["tries"] = 0
				write_state(st)
	if state in ["failed", "current"] and note != "" and _note_age > 6.0:
		_say(state, "")
	if state == "downloading":
		desk.ui.refresh_banner()


func _say(s: String, text: String) -> void:
	state = s
	note = text
	_note_age = 0.0
	print("DESK update: %s %s" % [s, text])
	if desk != null and desk.ui != null:
		desk.ui.refresh_banner()
		desk.ui.refresh()


func _request() -> HTTPRequest:
	if _http != null:
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.max_redirects = 8
	add_child(_http)
	return _http


## Reads the manifest. `loud`: asked for from the settings screen, so "up to date" and a failure are said.
func check(loud := false) -> void:
	if state in ["off", "checking", "downloading"]:
		return
	state = "checking"
	var h := _request()
	h.timeout = 12.0
	h.request_completed.connect(_on_manifest.bind(loud))
	if h.request(url()) != OK:
		_say("failed" if loud else "idle", "Could not look for updates." if loud else "")


func _on_manifest(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, loud: bool) -> void:
	var d: Variant = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	if not d is Dictionary:
		print("DESK update: no manifest (result %d, code %d)" % [result, code])
		_say("failed" if loud else "idle", "Could not look for updates." if loud else "")
		return
	var b := int(d.get("build", 0))
	var sha := str(d.get("sha256", "")).to_lower()
	var size := int(d.get("size", 0))
	var st := read_state()
	if b <= running() or float(b) in st.bad:
		# A newer build that did not start here (boot()) is not fetched again, and is not called the newest either.
		var text: String = "This is the newest build." if b <= running() else "Build %d would not start here. Playing build %d." % [b, running()]
		_say("current", text if loud else "")
		return
	if sha.length() != 64 or not sha.is_valid_hex_number() or size <= 0 or size > MAX_SIZE or str(d.get("pck_url", "")) == "":
		print("DESK update: the manifest is not usable")
		_say("failed" if loud else "idle", "Could not look for updates." if loud else "")
		return
	new_build = b
	if str(d.get("engine", desk.info.get("engine", ""))) != str(desk.info.get("engine", "")):
		_say("engine", "A newer build needs a fresh download of the game.")
		return
	var cur: Variant = st.get("cur")
	if _entry_ok(cur) and int(cur.build) == b and str(cur.get("sha256", "")) == sha:
		_say("ready", "Build %d is ready." % b)  # downloaded earlier, not yet started
		return
	_manifest = d
	total = size
	_part = "%s/game_%d.pck.part" % [DIR, b]
	DirAccess.make_dir_recursive_absolute(DIR)
	var pck := str(d.pck_url)
	if not pck.contains("://"):
		pck = url().get_base_dir() + "/" + pck  # beside the manifest
	var h := _request()
	h.timeout = 0.0
	h.use_threads = true
	h.download_file = _part
	h.request_completed.connect(_on_pack)
	if h.request(pck) != OK:
		_fail("The update could not be downloaded.")
		return
	_say("downloading", "Downloading build %d" % b)


## Bytes of the pack downloaded so far, 0 to 1.
func progress() -> float:
	return clampf(float(_http.get_downloaded_bytes()) / maxf(total, 1.0), 0.0, 1.0) if state == "downloading" and _http != null else 0.0


func _fail(text: String) -> void:
	if _http != null:
		_http.cancel_request()
	if _part != "" and FileAccess.file_exists(_part):
		DirAccess.remove_absolute(_part)
	_say("failed", text)


## The Skip button: stop the download; the game goes on as it is and asks again at the next launch.
func skip() -> void:
	if state == "downloading":
		_fail("")
		_say("idle", "")


func _on_pack(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if state != "downloading":
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		print("DESK update: download failed (result %d, code %d)" % [result, code])
		_fail("The update could not be downloaded. Playing build %d." % running())
		return
	if _size(_part) != total or FileAccess.get_sha256(_part) != str(_manifest.sha256).to_lower():
		print("DESK update: the download does not match the manifest (size %d of %d)" % [_size(_part), total])
		_fail("The update did not arrive whole. Playing build %d." % running())
		return
	var file := "game_%d.pck" % new_build
	var pck_size := total
	if str(_manifest.pck_url).get_extension() == "zip":
		# A zipped pack (half the download): the one .pck inside is written out and checked against its own size and hash.
		pck_size = int(_manifest.get("pck_size", 0))
		var zip := ZIPReader.new()
		var data := PackedByteArray()
		if zip.open(_part) == OK:
			for n in zip.get_files():
				if n.get_extension() == "pck":
					data = zip.read_file(n)
					break
			zip.close()
		DirAccess.remove_absolute(_part)
		var out := FileAccess.open(_part, FileAccess.WRITE)
		if out != null:
			out.store_buffer(data)
			out.close()
		data = PackedByteArray()
		if _size(_part) != pck_size or pck_size <= 0 or FileAccess.get_sha256(_part) != str(_manifest.get("pck_sha256", "")).to_lower():
			print("DESK update: the pack in the zip does not match the manifest (size %d of %d)" % [_size(_part), pck_size])
			_fail("The update did not arrive whole. Playing build %d." % running())
			return
	if DirAccess.rename_absolute(_part, DIR + "/" + file) != OK:
		_fail("The update could not be saved.")
		return
	var st := read_state()
	if _entry_ok(st.get("cur")) and int(st.cur.build) != new_build and not float(st.cur.build) in st.bad:
		st["prev"] = st.cur  # the last good pack is kept
	st["cur"] = {"build": new_build, "file": file, "size": pck_size, "sha256": str(_manifest.sha256).to_lower()}
	st.erase("boot")
	write_state(st)
	_say("ready", "Build %d is ready." % new_build)
	# Still on the title, nothing to lose: start again at once.
	var scene := get_tree().current_scene
	if scene != null and scene.get("started") == false and not Run.is_duel(scene) and not "--update-stay" in OS.get_cmdline_user_args():
		restart()


static func _size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f != null else -1


## Starts the game again (on the pack beside the .exe, which finds the new one) and leaves this run.
func restart() -> void:
	if OS.create_process(OS.get_executable_path(), _args()) > 0:
		get_tree().quit()
	else:
		_say("ready", "Close the game and start it again to play build %d." % new_build)

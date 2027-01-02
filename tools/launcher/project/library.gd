extends Node
## Where the versions come from and where they are kept. Reads index.json (tools/launcher_publish.py writes it) from a
## folder named `library` beside the launcher and from the web, and puts a version's pack together from its pieces:
## pieces that another installed version (or a download that was stopped) already holds are copied, the rest are fetched.
##
##   user://versions/<id>.pck    the game, exactly the file that was published (its SHA-256 is checked)
##   user://versions/<id>.json   its row of the index, so it can be played with no network
##   user://versions/<id>.cut    the list of its pieces, for the next download to copy from

signal changed            # the list of versions, or what is installed
signal moved              # a download went forward
signal ended(id: String, error: String)

const DIR := "user://versions"
const CACHE := "user://index.json"
const LANES := 6
const TRIES := 5
const MAX_PACK := 1 << 30
const MAX_PIECE := 64 << 20
const CHANNELS := ["live", "dev", "playtest"]

var engine := ""
var web := ""             # the library's address, with a slash at its end
var folder := ""          # a library beside the launcher, or ""
var versions: Array = []  # rows of the index, newest build first; row._from: "web" or "folder" or "" (installed only)
var notice := ""          # what to say about the list, or ""
var newest_launcher := 0
var launcher_url := ""
var busy := ""            # the version being installed
var got := 0              # bytes fetched so far
var need := 0             # bytes to fetch
var _stop := false
var _id := RegEx.create_from_string("^[a-z0-9][a-z0-9-]{0,40}$")
var _hash := RegEx.create_from_string("^[0-9a-f]{64}$")
var _arg := RegEx.create_from_string("^--[a-z][a-z-]*(=[A-Za-z0-9_.,:-]*)?$")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


## Reads the list again from everywhere.
func refresh() -> void:
	notice = ""
	var rows := {}
	_take(_installed_rows(), "", rows)
	var cached: Variant = _json(FileAccess.get_file_as_string(CACHE)) if FileAccess.file_exists(CACHE) else null
	_take(_rows(cached), "web", rows)
	if folder != "":
		_take(_rows(_json(FileAccess.get_file_as_string(folder + "index.json"))), "folder", rows)
	_list(rows)
	if web == "":
		return
	var r := await _get(web + "index.json", 8 << 20, 1)
	if r.error != "":
		notice = "The online library could not be reached, so this is what the launcher already knows."
		changed.emit()
		return
	var d: Variant = _json((r.body as PackedByteArray).get_string_from_utf8())
	if not d is Dictionary or _rows(d).is_empty():
		notice = "The online library answered with something the launcher cannot read."
		changed.emit()
		return
	var f := FileAccess.open(CACHE, FileAccess.WRITE)
	if f != null:
		f.store_buffer(r.body)
	if d.get("launcher") is Dictionary:
		newest_launcher = int(d.launcher.get("version", 0))
		launcher_url = str(d.launcher.get("url", ""))
	# A version that was taken out of the online library goes from the list, unless it is installed or in the folder.
	rows.clear()
	_take(_installed_rows(), "", rows)
	_take(_rows(d), "web", rows)
	if folder != "":
		_take(_rows(_json(FileAccess.get_file_as_string(folder + "index.json"))), "folder", rows)
	_list(rows)


func _list(rows: Dictionary) -> void:
	versions = rows.values()
	versions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.build) > int(b.build))
	changed.emit()


func _take(rows: Array, from: String, into: Dictionary) -> void:
	for r: Dictionary in rows:
		r["_from"] = from
		# The same id with another pack is not the version that is installed: what is installed is kept.
		if into.has(r.id) and str(into[r.id].sha256) != str(r.sha256) and installed(r.id):
			continue
		into[r.id] = r


static func _json(text: String) -> Variant:
	var j := JSON.new()
	return j.data if j.parse(text) == OK else null


## The rows of an index that can be used; a row that is not right is left out.
func _rows(d: Variant) -> Array:
	var out := []
	if not d is Dictionary or int(d.get("format", 0)) != 1 or not d.get("versions") is Array:
		return out
	for r: Variant in d.versions:
		if _good(r):
			out.append(r)
	return out


func _good(r: Variant) -> bool:
	if not r is Dictionary or not r.get("args") is Array or not r.get("card") is Dictionary:
		return false
	if _id.search(str(r.get("id", ""))) == null or not str(r.get("channel", "")) in CHANNELS or _hash.search(str(r.get("sha256", ""))) == null:
		return false
	for a: Variant in r.args:
		if _arg.search(str(a)) == null:
			return false
	return int(r.get("size", 0)) > 0 and int(r.size) <= MAX_PACK and int(r.get("build", 0)) > 0


func _installed_rows() -> Array:
	var out := []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			var r: Variant = _json(FileAccess.get_file_as_string(DIR + "/" + f))
			if _good(r) and r.id == f.get_basename() and installed(r.id):
				out.append(r)
	return out


func row(id: String) -> Dictionary:
	for r: Dictionary in versions:
		if r.id == id:
			return r
	return {}


func pack_path(id: String) -> String:
	return "%s/%s.pck" % [DIR, id]


func installed(id: String) -> bool:
	return FileAccess.file_exists(pack_path(id)) and FileAccess.file_exists("%s/%s.json" % [DIR, id])


## Takes a version's game file off this computer. Its save is somewhere else and stays.
func remove(id: String) -> void:
	for e in [".json", ".cut", ".pck", ".part"]:
		if FileAccess.file_exists(DIR + "/" + id + e):
			DirAccess.remove_absolute(DIR + "/" + id + e)
	refresh()


func stop() -> void:
	_stop = true


func install(id: String) -> void:
	if busy != "":
		return
	busy = id
	_stop = false
	got = 0
	need = 0
	moved.emit()
	var error := await _install(row(id))
	busy = ""
	if error == "":
		await refresh()
	ended.emit(id, error)
	changed.emit()


func _install(v: Dictionary) -> String:
	if v.is_empty():
		return "That version is not in the library any more."
	if str(v.get("engine", "")) != engine:
		return "This version needs a newer launcher."
	var r := await _fetch(v, "packs/%s.json" % v.sha256, 4 << 20)
	if r.error != "":
		return r.error
	var d: Variant = _json((r.body as PackedByteArray).get_string_from_utf8())
	var pieces := _pieces(d, int(v.size))
	if pieces.is_empty():
		return "The list of this version's pieces is damaged. Nothing was changed."
	var space := DirAccess.open(DIR).get_space_left()
	if space > 0 and space < int(v.size) + (64 << 20):
		return "There is not enough free disk space: %s are needed." % size_text(int(v.size) + (64 << 20))
	var part := "%s/%s.part" % [DIR, v.id]
	var fresh := not FileAccess.file_exists(part)
	var out := FileAccess.open(part, FileAccess.WRITE_READ if fresh else FileAccess.READ_WRITE)
	if out == null:
		return "The launcher cannot write to its folder."
	# What is already on this computer: a stopped download of this version, then the other installed versions.
	var have := {}
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".cut") and installed(f.get_basename()):
			for p: Dictionary in _pieces(_json(FileAccess.get_file_as_string(DIR + "/" + f)), -1):
				have[p.sha] = [pack_path(f.get_basename()), p.at]
	var open := {}
	var todo := []
	var since := Time.get_ticks_msec()
	for p: Dictionary in pieces:
		var done := false
		if not fresh and out.get_length() >= p.at + p.size:
			out.seek(p.at)
			done = _sha(out.get_buffer(p.size)) == p.sha
		if not done and have.has(p.sha):
			var path: String = have[p.sha][0]
			if not open.has(path):
				open[path] = FileAccess.open(path, FileAccess.READ)
			var f: FileAccess = open[path]
			if f != null:
				f.seek(have[p.sha][1])
				var b := f.get_buffer(p.size)
				if _sha(b) == p.sha:
					out.seek(p.at)
					out.store_buffer(b)
					done = true
		if not done:
			todo.append(p)
			need += p.stored
		if Time.get_ticks_msec() - since > 30:
			await get_tree().process_frame
			since = Time.get_ticks_msec()
	open.clear()
	moved.emit()
	var job := {"todo": todo, "out": out, "error": "", "lanes": LANES}
	for i in LANES:
		_lane(v, job)
	while job.lanes > 0:
		await get_tree().process_frame
	var wrote := out.get_error()
	out.close()
	if _stop:
		return "Stopped. What was fetched is kept for next time."
	if job.error != "":
		return job.error
	if wrote != OK and wrote != ERR_FILE_EOF:
		return "The disk refused to take the whole file."
	await get_tree().process_frame
	if FileAccess.get_sha256(part) != v.sha256:
		DirAccess.remove_absolute(part)
		return "The finished file did not match what was published, so it was thrown away. Try again."
	var keep := v.duplicate(true)
	keep.erase("_from")
	for e in [[".cut", JSON.stringify(d)], [".json", JSON.stringify(keep)]]:
		var f := FileAccess.open(DIR + "/" + str(v.id) + e[0], FileAccess.WRITE)
		if f == null or not f.store_string(e[1]):
			return "The launcher cannot write to its folder."
	if FileAccess.file_exists(pack_path(v.id)):
		DirAccess.remove_absolute(pack_path(v.id))
	if DirAccess.rename_absolute(part, pack_path(v.id)) != OK:
		return "The finished file could not be put in its place."
	return ""


func _lane(v: Dictionary, job: Dictionary) -> void:
	while not job.todo.is_empty() and job.error == "" and not _stop:
		var p: Dictionary = job.todo.pop_front()
		var r := await _fetch(v, "pieces/%s/%s" % [p.sha.left(2), p.sha], p.stored)
		if _stop or job.error != "":
			break
		if r.error != "":
			job.error = r.error
			break
		var b: PackedByteArray = (r.body as PackedByteArray).decompress(p.size, FileAccess.COMPRESSION_DEFLATE)
		if b.size() != p.size or _sha(b) != p.sha:
			job.error = "A piece of the download arrived damaged. Try again: the good pieces are kept."
			break
		job.out.seek(p.at)
		job.out.store_buffer(b)
		got += p.stored
		moved.emit()
	job.lanes -= 1


## [{sha, size, stored, at}] of a pack's list, or [] when it is not right. `total` -1: any size.
func _pieces(d: Variant, total: int) -> Array:
	var out := []
	var at := 0
	if not d is Dictionary or not d.get("pieces") is Array:
		return out
	for p: Variant in d.pieces:
		if not p is Array or p.size() != 3 or _hash.search(str(p[0])) == null or int(p[1]) <= 0 or int(p[1]) > MAX_PIECE \
				or int(p[2]) <= 0 or int(p[2]) > MAX_PIECE:
			return []
		out.append({"sha": str(p[0]), "size": int(p[1]), "stored": int(p[2]), "at": at})
		at += int(p[1])
	return out if total < 0 or at == total else []


static func _sha(b: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	if not b.is_empty():
		h.update(b)
	return h.finish().hex_encode()


## A file of the library a version came from: {error, body}.
func _fetch(v: Dictionary, path: String, most: int) -> Dictionary:
	if v._from != "web" and folder != "" and FileAccess.file_exists(folder + path):
		await get_tree().process_frame
		return {"error": "", "body": FileAccess.get_file_as_bytes(folder + path)}
	if web == "":
		return {"error": "This version is not in the library beside the launcher.", "body": PackedByteArray()}
	return await _get(web + path, most, TRIES)


func _get(url: String, most: int, tries: int) -> Dictionary:
	var wait := 1.0
	var code := 0
	for i in tries:
		var h := HTTPRequest.new()
		h.timeout = 20.0 if tries == 1 else 90.0
		h.body_size_limit = most
		h.use_threads = true
		add_child(h)
		if h.request(url) == OK:
			var a: Array = await h.request_completed
			code = a[1]
			if a[0] == HTTPRequest.RESULT_SUCCESS and code == 200:
				h.queue_free()
				return {"error": "", "body": a[3]}
		h.queue_free()
		if _stop or i == tries - 1 or (code >= 400 and code < 500 and code != 429 and code != 408):
			break
		await get_tree().create_timer(wait).timeout
		wait *= 2.5
	var why := "The library does not have this file (error 404)." if code == 404 else \
			"The library is asking for a pause. Try again in a few minutes: what was fetched is kept." if code == 429 else \
			"The download stopped. Check the internet connection and try again: what was fetched is kept."
	return {"error": why, "body": PackedByteArray()}


static func size_text(n: int) -> String:
	return "%.1f MB" % (n / 1e6) if n < 9950000 else "%d MB" % roundi(n / 1e6)

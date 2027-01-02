extends Node
## Starts a version on its own save and watches it. Every version has a whole profile folder of its own, so the game's
## ordinary save is never opened for writing: the game is started with APPDATA (XDG_DATA_HOME on Linux) set to
## user://saves/<id>, the same way the playtest zips' Playtest.cmd does it.

signal finished(id: String)

const DIR := "user://saves"
const GAME := "BONSAI BADMEN 44"
## The desktop game's settings that it can only take as arguments (desk.gd FLAGS). Left alone it would start itself again
## with them, without naming the pack, which would open this launcher instead: so they are given here, with its mark.
const FLAGS := ["outfit", "look", "figures", "combat", "aura", "perf", "debug", "jamsheed", "start"]
const MARK := "--desk-flags"

var running := ""        # the version in play
var engine_args := PackedStringArray()  # the self-test's: --headless and the like
var _pid := 0
var _since := 0.0
var _tick := 0.0


static func profile(id: String) -> String:
	return "%s/%s/%s/app_userdata/%s" % [DIR, id, _godot(), GAME]


static func _godot() -> String:
	return "Godot" if OS.get_name() == "Windows" else "godot"


static func has_save(id: String) -> bool:
	return FileAccess.file_exists(profile(id) + "/save.json")


## The save of the game played without this launcher. Only ever read.
static func own_save() -> String:
	return OS.get_data_dir().path_join(_godot()).path_join("app_userdata").path_join(GAME)


## Copies the save files (the .json files) of another profile into a version's own. Refuses to write over a save.
static func copy_save(from: String, id: String) -> String:
	if has_save(id):
		return "This version already has a save."
	if not FileAccess.file_exists(from.path_join("save.json")):
		return "There is no save there to copy."
	var to := profile(id)
	DirAccess.make_dir_recursive_absolute(to)
	# save.json goes last: until it is there this version counts as having no save, and the copy can be made again.
	var files := Array(DirAccess.get_files_at(from)).filter(func(f: String) -> bool: return f.ends_with(".json") and f != "save.json")
	for f: String in files + ["save.json"]:
		if DirAccess.copy_absolute(from.path_join(f), to.path_join(f)) != OK:
			return "The save could not be copied."
	return ""


## Puts a version's save to one side, so that it starts new. Nothing is deleted.
static func set_aside(id: String) -> String:
	if not DirAccess.dir_exists_absolute(DIR + "/" + id):
		return ""
	var to := "%s/%s.before-%s" % [DIR, id, Time.get_datetime_string_from_system().replace(":", "").replace("T", "-")]
	return "" if DirAccess.rename_absolute(DIR + "/" + id, to) == OK else "The save could not be moved. Is the game still open?"


func _flags(id: String, given: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var j := JSON.new()
	var path := profile(id) + "/settings.json"
	if FileAccess.file_exists(path) and j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Dictionary:
		for k: String in FLAGS:
			var v: Variant = j.data.get(k, "")
			var a := ("--" + k if v else "") if v is bool else ("--%s=%s" % [k, v] if str(v) != "" else "")
			if a != "" and not given.any(func(g: String) -> bool: return g.get_slice("=", 0) == "--" + k):
				out.append(a)
	out.append(MARK)
	return out


func play(v: Dictionary, pack: String, online: bool) -> String:
	if running != "":
		return "A version is already open. Close it first."
	var home := ProjectSettings.globalize_path(DIR + "/" + str(v.id))
	var file := ProjectSettings.globalize_path(pack)
	if DirAccess.make_dir_recursive_absolute(home) != OK:
		return "The launcher cannot write to its folder."
	var given: Array = v.args.filter(func(a: String) -> bool: return a != "--offline" or not online)
	if not "--no-update" in given:
		given.append("--no-update")  # a version stays the version that was picked
	var args := engine_args + PackedStringArray(["--main-pack", file, "--"]) + PackedStringArray(given) + _flags(v.id, given)
	var names := ["APPDATA", "LOCALAPPDATA"] if OS.get_name() == "Windows" else ["XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"]
	var before := {}
	for n: String in names:
		before[n] = OS.get_environment(n) if OS.has_environment(n) else null
		OS.set_environment(n, home)
	var pid := OS.create_process(OS.get_executable_path(), args)
	for n: String in names:
		if before[n] == null:
			OS.unset_environment(n)
		else:
			OS.set_environment(n, before[n])
	if pid <= 0:
		return "Windows would not start the game."
	_pid = pid
	_since = Time.get_unix_time_from_system()
	running = v.id
	return ""


func _process(delta: float) -> void:
	_tick += delta
	if running == "" or _tick < 0.5:
		return
	_tick = 0.0
	if OS.is_process_running(_pid):
		return
	var id := running
	running = ""
	var s := sessions(id)
	s.append({"from": int(_since), "seconds": int(Time.get_unix_time_from_system() - _since), "code": OS.get_process_exit_code(_pid), "errors": errors(id)})
	var f := FileAccess.open("%s/%s/sessions.json" % [DIR, id], FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(s.slice(-50)))
		f.close()
	finished.emit(id)


static func sessions(id: String) -> Array:
	var path := "%s/%s/sessions.json" % [DIR, id]
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return d if d is Array else []


## The error lines of the game's last log, each once, with the user's own folder names taken out.
static func errors(id: String) -> Array:
	var out := []
	var path := profile(id) + "/logs/godot.log"
	if not FileAccess.file_exists(path):
		return out
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if "ERROR:" in line and out.size() < 20:
			var t := clean(line.strip_edges()).left(300)
			if not t in out:
				out.append(t)
	return out


static func clean(text: String) -> String:
	for n: String in ["USERPROFILE", "HOME"]:
		var home := OS.get_environment(n)
		if home.length() > 3:
			text = text.replace(home, "~").replace(home.replace("\\", "/"), "~")
	return text


## What was noted in the game (F8, and runs that did not close; tools/desktop/desk_note.gd), oldest first. Builds from
## before it have none.
static func notes(id: String) -> Array:
	var out := []
	var dir := profile(id) + "/notes"
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json") and f != "open.json":
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + f))
			if d is Dictionary:
				d["file"] = f.get_basename() + ".jpg" if FileAccess.file_exists(dir + "/" + f.get_basename() + ".jpg") else ""
				out.append(d)
	return out

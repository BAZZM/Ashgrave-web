class_name Sfx
extends Node

const Tune := preload("res://scripts/combat_tune.gd")

## The short effects: game/audio/sfx/<name>.ogg, with optional variants <name>_2.ogg, <name>_3.ogg... picked at random
## (tools/audio/CONTRACT.md). Music and ambience beds are not here: they stream in the page (music.gd).
const DIR := "res://audio/sfx/"
## Levels (dB) of the movement sounds, kept well under the blows (Tune.LAYERS). Here, not in combat_tune.gd,
## whose tables the `pin` check compares.
const MOVE_DB := {"step": -17.0, "jump": -15.0, "land": -14.0, "land_heavy": -9.0, "dash": -12.0}
## Shared by every Sfx for the whole run. On the web each new stream object becomes a new sample in
## the page on first play and is never released, so streams must not be reloaded per scene: each file is
## loaded once per run, on the first play of its name.
static var _streams := {}
## name -> the file names of it and its variants, read once from DIR.
static var _files := {}
## The players of ui(): under the Music autoload, so a sound started just before a scene change is not cut.
static var _ui_players: Array[AudioStreamPlayer] = []
static var _ui_next := 0
static var _last_pick := {}
## name -> when ui() last played it (ms). A name is not restarted within UI_GAP_MS: a burst of taps or rewards in one
## moment (or the pin bot's thousands of taps in a frame) would otherwise pile up playbacks faster than the mixer
## frees them, and on the web that ran the memory out.
static var _ui_ms := {}
const UI_GAP_MS := 60
## Levels (dB) of the sounds outside a duel's blows (ui()).
const UI_DB := {"ui_click": -16.0, "ui_open": -14.0, "ui_close": -15.0, "coin": -10.0, "pickup": -10.0, "craft": -8.0,
	"quest": -7.0, "level_up": -6.0, "door": -8.0, "bell": -8.0}
## The effects made since (tools/audio/more_sfx.py), in no pack: files under audio/fx/ at the site root, fetched when first
## wanted, or held by the desktop pack. Each with the older sound that plays until it is there (and always in a test run or
## where the fetch fails), and how many variants it has.
const MORE := {"bow_draw": ["", 1], "bow_loose": ["whoosh", 2], "arrow_hit": ["hit", 1], "arrow_stick": ["step_wood", 1],
	"swing_heavy": ["whoosh", 2], "swing_light": ["whoosh", 2], "swing_pole": ["whoosh", 2], "swing_staff": ["whoosh", 2],
	"swing_chain": ["whoosh", 2], "clang_chain": ["clang", 1], "clang_wood": ["clang", 2], "horn": ["bell", 1], "cannon": ["slam", 1],
	"wall_fall": ["break", 1], "locked": ["block", 1], "knock": ["block", 1], "snore": ["tell", 1], "seal_bark": ["leap", 1],
	"whistle_steam": ["clang", 1], "sung": ["tell", 1], "paper": ["block", 1], "cymbal": ["tell", 1], "tambourine": ["land_heavy", 1],
	"inhale": ["tell", 1], "sneeze": ["leap", 1], "tide": ["slam", 1], "splash_sea": ["step_dirt", 1], "oar": ["land", 1],
	"griffin": ["leap", 1], "kraken": ["slam", 1], "firework": ["slam", 1], "lamp_lit": ["spell_ward", 1],
	"baa": ["", 2], "baa_low": ["", 1]}
## What a weapon family sounds like in place of the sword's (layer() and swing()).
const FAMILY := {"twin": {"whoosh": "swing_light"}, "greatsword": {"whoosh": "swing_heavy"}, "scythe": {"whoosh": "swing_heavy"},
	"polearm": {"whoosh": "swing_pole"}, "chain": {"whoosh": "swing_chain", "clang": "clang_chain"},
	"staff": {"whoosh": "swing_staff", "clang": "clang_wood"}}
## The files of MORE that have been asked for, so that none is asked for twice.
static var _asked := {}
## A row of FAMILY: the weapon in the hero's hand (hold()).
var _own := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0

## True for the Sfx that owns a scene's steady sounds (footsteps, jumps): it gets its own player for them,
## so a step never cuts a blow short. (Until the music build it played the looping ambience bed.)
var ambience := true
var _move: AudioStreamPlayer
var _layer_ms := {}
var _stride := 0.0


func _ready() -> void:
	_read_files()
	if ambience:
		_move = AudioStreamPlayer.new()
		add_child(_move)
	for i in int(Tune.B1.sfx_pool):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


static func _read_files() -> void:
	if _files.is_empty():
		for f in DirAccess.get_files_at(DIR):
			if not f.ends_with(".ogg"):
				continue
			var base := f.get_basename()
			var cut := base.rfind("_")
			if cut > 0 and base.substr(cut + 1).is_valid_int():
				base = base.left(cut)
			if not _files.has(base):
				_files[base] = []
			(_files[base] as Array).append(f)


## The stream for a name (a random variant when it has several), or null. Loads each file once per run.
static func _stream(sound: String) -> AudioStream:
	if MORE.has(sound):
		want([sound])
		if (_streams.get(sound, []) as Array).is_empty():
			return _stream(MORE[sound][0]) if MORE[sound][0] != "" else null
	if not _streams.has(sound):
		var list: Array = []
		for f: String in _files.get(sound, []):
			var s := AudioStreamOggVorbis.load_from_file(DIR + f)
			if s != null:
				list.append(s)
		_streams[sound] = list
	var all: Array = _streams[sound]
	if all.is_empty():
		return null
	var i := randi() % all.size()
	if all.size() > 2 and i == int(_last_pick.get(sound, -1)):
		i = (i + 1) % all.size()
	_last_pick[sound] = i
	return all[i]


## Has these of MORE at hand for later: call it a little before they are to sound.
static func want(names: Array) -> void:
	for sound: String in names:
		for i in int(MORE[sound][1]):
			var file: String = sound if i == 0 else "%s_%d" % [sound, i + 1]
			if _asked.has(file):
				continue
			if not OS.has_feature("web"):
				_asked[file] = true
				var path := "res://audio/fx/%s.ogg" % file
				if FileAccess.file_exists(path):
					_came(sound, FileAccess.get_file_as_bytes(path))
				continue
			var host := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Music")
			if host == null or not host.get("enabled"):
				return
			_asked[file] = true
			var http := HTTPRequest.new()
			host.add_child(http)
			http.request_completed.connect(func(res: int, code: int, _heads: PackedStringArray, body: PackedByteArray) -> void:
				if res == HTTPRequest.RESULT_SUCCESS and code == 200:
					_came(sound, body)
				http.queue_free())
			if http.request(str(JavaScriptBridge.eval("new URL('audio/fx/%s.ogg', document.baseURI).href" % file, true))) != OK:
				http.queue_free()


static func _came(sound: String, bytes: PackedByteArray) -> void:
	var s := AudioStreamOggVorbis.load_from_buffer(bytes)
	if s != null:
		if not _streams.has(sound):
			_streams[sound] = []
		(_streams[sound] as Array).append(s)


## The hero's weapon, by its family: its swings and parries sound like it from here on.
func hold(family: String) -> void:
	_own = FAMILY.get(family, {})
	want(_own.values())


func swing(volume_db := 0.0) -> void:
	play(_own.get("whoosh", "whoosh"), volume_db)


## `pitch` is the base pitch (1.0 = the recording); `pitch_jitter` is added at random.
func play(sound: String, volume_db := 0.0, pitch_jitter := 0.08, pitch := 1.0) -> void:
	var s := _stream(sound)
	if s == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	_start(p, s, volume_db, pitch_jitter, pitch)


## A movement sound (step, jump, landing, dash) on the owner's own player; on the pool if there is none.
func move(sound: String, volume_db := 0.0, pitch_jitter := 0.06) -> void:
	if _move == null:
		play(sound, volume_db, pitch_jitter)
		return
	var s := _stream(sound)
	if s != null:
		_start(_move, s, volume_db, pitch_jitter, 1.0)


## jump, land, land_heavy or dash at its MOVE_DB level.
func act(sound: String) -> void:
	move(sound, float(MOVE_DB.get(sound, -12.0)))


static func _sfx_bus() -> bool:
	return AudioServer.get_bus_index(&"Sfx") >= 0


static func _start(p: AudioStreamPlayer, s: AudioStream, volume_db: float, pitch_jitter: float, pitch: float) -> void:
	p.stream = s
	if _sfx_bus():
		p.bus = &"Sfx"  # the desktop build's effects bus (music_desk.gd); the web has none and plays on the master bus
	p.volume_db = volume_db
	p.pitch_scale = maxf(pitch + randf_range(-pitch_jitter, pitch_jitter), 0.1)
	p.play()


## A sound outside the blows of a duel (menus, gold, crafting, quests, levels, doors, bells) at its UI_DB level,
## from any script: Sfx.ui("coin"). It plays on players kept under the Music autoload, so it carries over a
## scene change. Does nothing before Music is in the tree.
static func ui(sound: String, volume_db := INF) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var host: Node = tree.root.get_node_or_null("Music") if tree != null else null
	if host == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_ui_ms.get(sound, -100000)) < UI_GAP_MS:
		return
	_ui_ms[sound] = now
	if _ui_players.is_empty():
		for i in 3:
			var p := AudioStreamPlayer.new()
			host.add_child(p)
			_ui_players.append(p)
	_read_files()
	var s := _stream(sound)
	if s == null:
		return
	var pl := _ui_players[_ui_next]
	_ui_next = (_ui_next + 1) % _ui_players.size()
	_start(pl, s, float(UI_DB.get(sound, -10.0)) if volume_db == INF else volume_db, 0.04, 1.0)


## Footsteps by distance walked: true once a stride is done. The stride grows with speed (u/s), so the
## steps come faster as the hero runs, but not in proportion.
func stride(dist: float, speed: float) -> bool:
	if speed < 0.6:
		_stride = minf(_stride, 0.5)
		return false
	_stride += dist
	var length := clampf(1.1 + speed * 0.13, 1.4, 2.9)
	if _stride < length:
		return false
	_stride = fmod(_stride, length)
	return true


## One footstep. surface: dirt, grass, stone or wood. A little louder when running.
func step(surface: String, speed: float) -> void:
	move("step_" + surface, float(MOVE_DB.step) + clampf((speed - 5.5) * 0.5, -2.0, 2.0))


## Play a stack of sounds (Tune.LAYERS). `pitch_mult` scales every part's pitch.
## A layer started less than `layer_gap_ms` ago is skipped, so a burst of events
## cannot pile the same crunch on itself.
func layer(layer_name: String, pitch_mult := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_layer_ms.get(layer_name, -1000)) < int(Tune.B1.layer_gap_ms):
		return
	_layer_ms[layer_name] = now
	for part in Tune.LAYERS[layer_name]:
		var pitch: float = part[2] * pitch_mult if Tune.B1.pitch_layers else 1.0
		if float(part[3]) <= 0.0:
			play(_own.get(part[0], part[0]), part[1], part[4], pitch)
		else:
			get_tree().create_timer(part[3], true, false, true).timeout.connect(play.bind(_own.get(part[0], part[0]), part[1], part[4], pitch))

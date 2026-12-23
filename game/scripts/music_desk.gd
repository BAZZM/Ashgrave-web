extends Node
## The desktop build's music player (tools/desktop.py): the same calls the page's player answers on the web (music.gd's
## JS: track, amb, sting, prep, vol), made with AudioStreamPlayers. Loaded by music.gd only when the pack holds the
## beds (res://audio/music/explore.ogg), so the web build never loads it.
##
## Buses, made here: Music (music and stingers) and Sfx (effects and the ambience beds, which follow the effects level as
## on the web). Both feed the master bus, whose mute is the run's SOUND switch.

const BASE := {"music": 0.5, "amb": 0.8, "sting": 0.6}
const FADE_IN := 1.5
const DIRS := {"music": "res://audio/music/", "amb": "res://audio/amb/"}

var _music_level := 1.0
var _amb_level := 1.0
var _muted := false
## name -> AudioStreamOggVorbis, loaded once each.
var _streams := {}
## Per channel ("music", "amb"): two voices to crossfade between, the active one, the name playing.
var _ch := {}
var _stings: Array = []
var _after := Callable()
var _after_left := 0.0


class Voice:
	var p: AudioStreamPlayer
	var kind := ""
	var cur := 0.0
	var tgt := 0.0
	var rate := 1.0


func _init() -> void:
	for bus in [&"Music", &"Sfx"]:
		if AudioServer.get_bus_index(bus) < 0:
			var i := AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, &"Master")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for kind in ["music", "amb"]:
		_ch[kind] = {"v": [_voice(kind), _voice(kind)], "a": 0, "name": ""}
	_stings = [_voice("sting"), _voice("sting")]


func _voice(kind: String) -> Voice:
	var v := Voice.new()
	v.kind = kind
	v.p = AudioStreamPlayer.new()
	v.p.bus = &"Sfx" if kind == "amb" else &"Music"
	v.p.volume_db = -80.0
	add_child(v.p)
	return v


func _stream(path: String, loop: bool) -> AudioStream:
	if not _streams.has(path):
		var s: AudioStreamOggVorbis = null
		if FileAccess.file_exists(path):
			s = AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
		_streams[path] = s
	var st: AudioStreamOggVorbis = _streams[path]
	if st != null:
		st.loop = loop
	return st


func _level(v: Voice) -> float:
	if _muted:
		return 0.0
	return (_amb_level if v.kind == "amb" else _music_level) * float(BASE[v.kind])


func _apply(v: Voice) -> void:
	var g := v.cur * v.cur * _level(v)
	v.p.volume_db = linear_to_db(g) if g > 0.0001 else -80.0


func _fade(v: Voice, to: float, sec: float) -> void:
	v.tgt = to
	v.rate = 1.0 / sec if sec > 0.0 else 1000.0


func _start(v: Voice, path: String, loop: bool) -> bool:
	var s := _stream(path, loop)
	if s == null:
		return false
	v.p.stream = s
	v.cur = 0.0
	_apply(v)
	v.p.play()
	return true


func _play(kind: String, name: String, sec: float) -> void:
	var ch: Dictionary = _ch[kind]
	if ch.name == name:
		return
	ch.name = name
	_fade(ch.v[ch.a], 0.0, sec)
	if name == "":
		return
	ch.a = 1 - int(ch.a)
	var v: Voice = ch.v[ch.a]
	if _start(v, DIRS[kind] + name + ".ogg", true):
		_fade(v, 1.0, sec)


func track(name: String, sec: float) -> void:
	_after = Callable()
	_play("music", name, sec)


func amb(name: String, sec: float) -> void:
	_play("amb", name, sec)


## A short piece: the music fades out, the piece plays once, then `next` comes in (after the piece ends, or `dur`).
func sting(name: String, next: String, dur: float) -> void:
	_play("music", "", 0.6)
	var v: Voice = _stings[0] if _stings[1].p.playing else _stings[1]
	if not _start(v, DIRS.music + name + ".ogg", false):
		if next != "":
			_play("music", next, FADE_IN)
		return
	v.cur = 1.0
	v.tgt = 1.0
	_apply(v)
	_after_left = dur if dur > 0.0 else 8.0
	_after = func() -> void:
		_fade(v, 0.0, 0.3)
		if next != "":
			_play("music", next, FADE_IN)
	if not v.p.finished.is_connected(_run_after):
		v.p.finished.connect(_run_after, CONNECT_ONE_SHOT)


func _run_after() -> void:
	if _after.is_valid():
		var f := _after
		_after = Callable()
		f.call()


## Loads the stingers ahead of a duel's end, so they start on time.
func prep(names: Array) -> void:
	for n in names:
		_stream(DIRS.music + str(n) + ".ogg", false)


func vol(music: float, amb_level: float, mute: bool) -> void:
	_music_level = music
	_amb_level = amb_level
	_muted = mute
	for v in _all():
		_apply(v)


func _all() -> Array:
	return _ch.music.v + _ch.amb.v + _stings


func _process(delta: float) -> void:
	var dt := minf(delta, 0.5)
	if _after.is_valid():
		_after_left -= dt
		if _after_left <= 0.0:
			_run_after()
	for v: Voice in _all():
		if v.cur != v.tgt:
			var d := v.rate * dt
			v.cur = minf(v.tgt, v.cur + d) if v.cur < v.tgt else maxf(v.tgt, v.cur - d)
			_apply(v)
		if v.p.playing and v.cur <= 0.0 and v.tgt <= 0.0:
			v.p.stop()

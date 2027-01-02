extends RefCounted
## Fetches the land's own sounds from audio/fx/, where they weigh on no pack: from the desktop build's files, or from the site, once a
## run and before they are wanted. They then lie in Sfx's keeping under their name. (Sfx.MORE has the rest of that folder.)

const PLAYERS := 3

static var _asked := {}
static var _out: Array[AudioStreamPlayer3D] = []


## Plays it from a place of the land, full strength to a fifth of `far` and not at all past it; nothing if three are sounding already.
static func at(ow: Node, sound: String, place: Vector3, db: float, pitch: float, far: float, full := 0.0, take := 0) -> AudioStreamPlayer3D:
	want(sound)
	var all: Array = Sfx._streams.get(sound, [])
	_out = _out.filter(func(q: Variant) -> bool: return is_instance_valid(q))
	var free := _out.filter(func(q: AudioStreamPlayer3D) -> bool: return not q.playing)
	if all.is_empty() or free.is_empty() and _out.size() >= PLAYERS:
		return null
	var p: AudioStreamPlayer3D
	if free.is_empty():
		p = AudioStreamPlayer3D.new()
		p.attenuation_filter_cutoff_hz = 20500.0
		if Sfx._sfx_bus():
			p.bus = &"Sfx"
		ow.add_child(p)
		_out.append(p)
	else:
		p = free[0]
	p.stream = all[take % all.size()]
	p.position = place
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.unit_size = full if full > 0.0 else far * 0.2
	p.max_distance = far
	p.play()
	return p


## `sound`.ogg, and with `many` also `sound`_2.ogg and on.
static func want(sound: String, many := 1) -> void:
	if _asked.has(sound):
		return
	_asked[sound] = true
	for i in many:
		var file := "audio/fx/%s.ogg" % (sound if i == 0 else "%s_%d" % [sound, i + 1])
		if not OS.has_feature("web"):
			if FileAccess.file_exists("res://" + file):
				Sfx._came(sound, FileAccess.get_file_as_bytes("res://" + file))
			continue
		var http := HTTPRequest.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(http)
		http.request_completed.connect(func(res: int, code: int, _heads: PackedStringArray, body: PackedByteArray) -> void:
			if res == HTTPRequest.RESULT_SUCCESS and code == 200:
				Sfx._came(sound, body)
			http.queue_free())
		if http.request(str(JavaScriptBridge.eval("new URL('%s', document.baseURI).href" % file, true))) != OK:
			http.queue_free()

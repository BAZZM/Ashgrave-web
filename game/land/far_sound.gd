extends RefCounted
## Fetches the land's own sounds from audio/fx/, where they weigh on no pack: from the desktop build's files, or from the site, once a
## run and before they are wanted. They then lie in Sfx's keeping under their name. (Sfx.MORE has the rest of that folder.)

static var _asked := {}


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

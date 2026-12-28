extends RefCounted
## The voices of who lives at the top of the climbs (scripts/overworld_high.gd): one short sound a creature,
## land/voice/high_<id>.ogg, made by tools/audio/high_sfx.py. Heard when the hero comes up to one and when it is spoken
## to. Made known to Sfx under its name once a run (on the web a stream loaded twice is a sample never given back).

const NEAR := 9.0   # the hero comes this near: it speaks
const AWAY := 16.0  # and must go this far before it speaks again
const LOUD := -7.0  # dB beside it; a dB less for each metre off


static func say(id: String, far: float) -> bool:
	var n := "high_" + id
	if not Sfx._streams.has(n):
		var path := "res://land/voice/%s.ogg" % n
		var s: AudioStream = AudioStreamOggVorbis.load_from_file(path) if FileAccess.file_exists(path) else null
		Sfx._streams[n] = [s] if s != null else []
	if (Sfx._streams[n] as Array).is_empty():
		return false
	Sfx.ui(n, LOUD - clampf(far, 0.0, NEAR))
	return true

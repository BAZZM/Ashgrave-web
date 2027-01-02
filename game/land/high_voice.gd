extends RefCounted
## The voices of who lives at the top of the climbs (scripts/overworld_high.gd): one short sound a creature,
## audio/fx/high_<id>.ogg (in no pack), made by tools/audio/high_sfx.py and fetched while the hero is still on the way up (`want`). Heard when the hero comes up to one and when it is spoken
## to. Made known to Sfx under its name once a run (on the web a stream loaded twice is a sample never given back).

const NEAR := 9.0   # the hero comes this near: it speaks
const AWAY := 16.0  # and must go this far before it speaks again
const LOUD := -7.0  # dB beside it; a dB less for each metre off


static func want(id: String) -> void:
	load("res://land/far_sound.gd").want("high_" + id)


static func say(id: String, far: float) -> bool:
	want(id)
	var n := "high_" + id
	if (Sfx._streams.get(n, []) as Array).is_empty():
		return false
	Sfx.ui(n, LOUD - clampf(far, 0.0, NEAR))
	return true

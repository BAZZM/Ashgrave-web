extends "res://scripts/dungeon_piece_verb.gd"
## Foes who are not there until something wakes them: an ambush. Nothing is drawn. Data:
##   foes      ids of foes of this floor, out of sight (and out of the fights) until a fact is on
##   wakes_on  the facts, any of which wakes them: "ambush:<sign lock>", "noise:<gate>", "noise:<room>" (the law quiet)
## They stand up where their data puts them; give them "chase": true to come.

var _hidden: Array = []


func setup(_dungeon, _data: Dictionary) -> void:
	if _called():
		return
	for foe in data.get("foes", []):
		var e: Dictionary = dg.ent(str(foe))
		if not e.is_empty() and e.type == "foe":
			dg.ents.erase(e)
			(e.node as Node3D).visible = false
			_hidden.append(e)


func _called() -> bool:
	for f in data.get("wakes_on", []):
		if dg.has_fact(str(f)):
			return true
	return false


func tick(_delta: float) -> void:
	if _hidden.is_empty() or not _called():
		return
	for e: Dictionary in _hidden:
		(e.node as Node3D).visible = true
		(e.node as FighterVisual).play(&"taunt")
		dg.ents.append(e)
		if Look.cel():
			Fx.land_dust(dg, e.pos, 1.0)
	print("HALL piece=%s type=sleeper result=woken foes=%d by=%s" % [id, _hidden.size(), ",".join(PackedStringArray(data.get("wakes_on", [])))])
	_hidden = []
	dg.sfx.play("break", -8.0, 0.0)
	dg.say("Something heard that.")

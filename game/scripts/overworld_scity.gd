extends RefCounted
## ---- Saltcote's new quarters: Chapel Rise and Tenter Fields (docs/CITIES.md). In the east's pack; overworld_terrain.gd loads it for chunks near its pads
## (STEP_SCITY) and calls build() once a chunk.

const Toff := preload("res://scripts/overworld_toff.gd")


## Whether scatter may stand at `p` (the pads themselves are kept clear by overworld_terrain.gd).
static func open(_p: Vector2) -> bool:
	return true


static func build(_ow: Node3D, _chunk: Dictionary, _rect: Rect2) -> void:
	pass

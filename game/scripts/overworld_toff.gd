extends RefCounted

## The east land's buildings and rocks (docs/TOFFLEY.md): Toffley the spa town, the Wharr's bridge and stepping stones,
## Whitewell Baths, the Cow and Calf, the carved stones and the circle on Baht'at Moor. The land itself (bounds, river,
## heights, regions, roads, places) is land.gd's. Loaded by overworld_terrain.gd (STEP_TOFF) when a chunk of the east
## land is first built: never preload it.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")


## Whether the land's scatter (trees, rocks, foes, nodes) may put something at p: false where this file builds.
static func open(_p: Vector2) -> bool:
	return true


## A chunk's share: whatever has its middle in `rect`.
static func build(_ow: Node3D, _chunk: Dictionary, _rect: Rect2) -> void:
	pass

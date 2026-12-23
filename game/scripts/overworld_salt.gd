extends RefCounted

## Saltcote's buildings (docs/SALTCOTE.md): the mill, its yard of workshops, the grid of workers' rows, the weir. The
## land itself (level ground, road, places) is land.gd's. Loaded by overworld_terrain.gd (STEP_SALT) when a chunk near
## the town is first built: never preload it.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")


## Whether the land's scatter (trees, rocks, foes, nodes) may put something at p: false where this file builds.
static func open(_p: Vector2) -> bool:
	return true


## A chunk's share: whatever has its middle in `rect`.
static func build(_ow: Node3D, _chunk: Dictionary, _rect: Rect2) -> void:
	pass

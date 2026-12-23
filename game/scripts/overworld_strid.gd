extends RefCounted

## The Strid Woods' buildings and rocks (docs/STRID.md): Boltby Priory, the Strid's rock squeeze and its jumps, Barden
## Tower and the falls. The land itself (bounds, river, heights, region, roads, places) is land.gd's. Loaded by
## overworld_terrain.gd (STEP_STRID) when a chunk of that corner is first built: never preload it.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")


## Whether the land's scatter (trees, rocks, foes, nodes) may put something at p: false where this file builds.
static func open(_p: Vector2) -> bool:
	return true


## A chunk's share: whatever has its middle in `rect`.
static func build(_ow: Node3D, _chunk: Dictionary, _rect: Rect2) -> void:
	pass

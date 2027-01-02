extends RefCounted
## Server spot order breaks ties. Keep a small, movement-padded working set
## for prompts, map labels and streaming. Rebuild on a new server manifest.
const CELL := 64.0
const RANGE := 140.0
const PAD := 12.0
var _keys := []
var _cells := {}
var _center := Vector2.INF
var _near := []

func index(spots: Dictionary) -> void:
	_center = Vector2.INF
	_near.clear()
	_cells.clear()
	_keys = spots.keys()
	for i in _keys.size():
		var p: Dictionary = spots[_keys[i]]
		var cell := Vector2i((Vector2(p.x,p.z)*(0.01/CELL)).floor())
		_cells.get_or_add(cell,[]).append(i)


func candidates(at: Vector2, radius: float) -> Array:
	if radius > RANGE:
		return _keys
	if _center.distance_squared_to(at) <= PAD*PAD:
		return _near
	_center = at
	var lo := Vector2i(((at-Vector2.ONE*(RANGE+PAD))/CELL).floor())
	var hi := Vector2i(((at+Vector2.ONE*(RANGE+PAD))/CELL).floor())
	var indices := []
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var cell := Vector2i(x,z)
			if _cells.has(cell):
				indices.append_array(_cells[cell])
	indices.sort()
	_near.clear()
	for i in indices:
		_near.append(_keys[i])
	return _near

extends MeshInstance3D
## A batch of an east chunk's scenery on the phone tier (toff_kit.gd `_commit`): its mesh is in video memory only while
## the camera is within REACH of the box it fills, and is made again from the arrays kept here when the camera comes back.
## The outer ring of loaded chunks is 75 m and more away, where a phone's screen shows little of it; at the land's quarry
## stop three such batches were 0.45 MB of the 20 MB a phone has (docs/PERF_BUDGET.md). The desktop tier does not use this.

const REACH := 64.0
const SLACK := 8.0  # further than REACH by this before it goes again

var arrays: Array = []
var box := AABB()
var _due := 0.0


func _ready() -> void:
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	box = AABB(pts[0], Vector3.ZERO)
	for i in range(0, pts.size(), 7):  # every seventh corner is enough for a box this loose
		box = box.expand(pts[i])
	_look()


func _process(delta: float) -> void:
	_due -= delta
	if _due <= 0.0:
		_due = 0.4
		_look()


func _look() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var p := cam.global_position - global_position  # the box is in this node's frame (a chunk's root is at the origin, a cart is not)
	var near := Vector3(clampf(p.x, box.position.x, box.end.x), p.y, clampf(p.z, box.position.z, box.end.z))
	var d := Vector2(p.x - near.x, p.z - near.z).length()
	if mesh == null and d < REACH:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh = m
		# One copy only: while the mesh is drawn its arrays are let go, and read back off it when it leaves. Holding both
		# was 8 MB in the cities (28 Dec 2026: the phone stops in Toffley and Saltcote read 63 MB for 55).
		arrays = []
	elif mesh != null and d > REACH + SLACK:
		arrays = mesh.surface_get_arrays(0)
		mesh = null

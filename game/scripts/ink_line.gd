extends RefCounted
## Which way each vertex of a figure is pushed to draw its ink line (Mats.FIGHULL draws it, Look.hull is the material).
##
## The line is the figure again, a little fatter, drawn behind it. It stays joined to the body only when every copy of a
## vertex goes the same way, over all of a mesh's surfaces: a push along each surface's own normals tears the copy at
## every change of colour. And an open sheet (a scarf, a hem, a knee pad, a paper charm) has to grow at its rim: pushed
## along its normal the whole sheet just moves, and its line hangs in the air beside it. So: one direction per place, the
## average normal; on an open rim, outward from the sheet and only a little along the normal.

const SNAP := Vector3.ONE * 0.0005


## `surfs`: the arrays of a mesh's surfaces (triangles). One PackedVector3Array of directions for each.
static func dirs(surfs: Array) -> Array:
	var id_of := {}
	var at := PackedVector3Array()
	var sum := PackedVector3Array()
	var ids: Array = []
	for arr in surfs:
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var mine := PackedInt32Array()
		mine.resize(pos.size())
		for i in pos.size():
			var k := pos[i].snapped(SNAP)
			var id: int = id_of.get(k, -1)
			if id < 0:
				id = at.size()
				id_of[k] = id
				at.append(pos[i])
				sum.append(Vector3.ZERO)
			mine[i] = id
			sum[id] += nor[i]
		ids.append(mine)
	# The rims: an edge that belongs to one triangle. Both faces of a sheet modelled twice count as one triangle.
	var seen := {}
	var edge := {}
	for si in surfs.size():
		var mine: PackedInt32Array = ids[si]
		var idx: PackedInt32Array = surfs[si][Mesh.ARRAY_INDEX] if surfs[si][Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(mine.size()))
		for t in range(0, idx.size() - 2, 3):
			var a := mine[idx[t]]
			var b := mine[idx[t + 1]]
			var c := mine[idx[t + 2]]
			if a == b or b == c or c == a:
				continue
			var lo := mini(a, mini(b, c))
			var hi := maxi(a, maxi(b, c))
			var face := Vector3i(lo, a + b + c - lo - hi, hi)
			if seen.has(face):
				continue
			seen[face] = true
			_side(edge, a, b, c)
			_side(edge, b, c, a)
			_side(edge, c, a, b)
	var rim := {}
	for e in edge:
		var third: int = edge[e]
		if third < 0:
			continue
		var p: Vector3 = at[e.x]
		var along: Vector3 = (at[e.y] - p).normalized()
		var inward: Vector3 = at[third] - p
		var out: Vector3 = -(inward - along * inward.dot(along)).normalized()
		rim[e.x] = rim.get(e.x, Vector3.ZERO) + out
		rim[e.y] = rim.get(e.y, Vector3.ZERO) + out
	for id in at.size():
		var n := sum[id].normalized()
		if rim.has(id) and (rim[id] as Vector3).length_squared() > 1e-6:
			n = ((rim[id] as Vector3).normalized() + n * 0.35).normalized()
		sum[id] = n
	var res: Array = []
	for si in surfs.size():
		var mine: PackedInt32Array = ids[si]
		var nor: PackedVector3Array = surfs[si][Mesh.ARRAY_NORMAL]
		var d := PackedVector3Array()
		d.resize(mine.size())
		for i in mine.size():
			d[i] = sum[mine[i]] if sum[mine[i]].length_squared() > 0.25 else nor[i]
		res.append(d)
	return res


static func _side(edge: Dictionary, a: int, b: int, third: int) -> void:
	var k := Vector2i(mini(a, b), maxi(a, b))
	edge[k] = -1 if edge.has(k) else third


## The directions as CUSTOM0's four signed bytes a vertex, for a mesh no skeleton bends (weapons, rigid gear); one that is bent has
## them as the normals of an ink mesh of its own, below.
static func bytes(d: PackedVector3Array) -> PackedByteArray:
	var c0 := PackedByteArray()
	c0.resize(d.size() * 4)
	for i in d.size():
		c0.encode_s8(i * 4, roundi(d[i].x * 127.0))
		c0.encode_s8(i * 4 + 1, roundi(d[i].y * 127.0))
		c0.encode_s8(i * 4 + 2, roundi(d[i].z * 127.0))
		c0.encode_s8(i * 4 + 3, 127)
	return c0


## One more surface of a joined figure for its ink mesh: `out` collects, one vertex for each place and direction.
static func gather(out: Dictionary, arr: Array, d: PackedVector3Array, per: int) -> void:
	if out.is_empty():
		out.merge({"at": {}, "pos": PackedVector3Array(), "dir": PackedVector3Array(), "bones": PackedInt32Array(), "w": PackedFloat32Array(), "idx": PackedInt32Array()})
	var at: Dictionary = out.at
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var o_pos: PackedVector3Array = out.pos
	var o_dir: PackedVector3Array = out.dir
	var o_bones: PackedInt32Array = out.bones
	var o_w: PackedFloat32Array = out.w
	var mine := PackedInt32Array()
	mine.resize(pos.size())
	for i in pos.size():
		var k := [pos[i].snapped(SNAP), d[i].snapped(Vector3.ONE * 0.05)]
		var id: int = at.get(k, -1)
		if id < 0:
			id = at.size()
			at[k] = id
			o_pos.append(pos[i])
			o_dir.append(d[i])
			for j in range(i * per, i * per + per):
				o_bones.append(bones[j])
				o_w.append(w[j])
		mine[i] = id
	var idx: PackedInt32Array = out.idx
	for i in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
		idx.append(mine[i])
	out.pos = o_pos
	out.dir = o_dir
	out.bones = o_bones
	out.w = o_w
	out.idx = idx


static func mesh(out: Dictionary, per: int) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = out.pos
	arr[Mesh.ARRAY_NORMAL] = out.dir
	arr[Mesh.ARRAY_BONES] = out.bones
	arr[Mesh.ARRAY_WEIGHTS] = out.w
	arr[Mesh.ARRAY_INDEX] = out.idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	return m

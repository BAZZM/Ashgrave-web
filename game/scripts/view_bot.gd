extends "res://scripts/jump_bot.gd"
const Mats := preload("res://scripts/mats.gd")
## ---- What the camera sees here (debug; `node tools/check.js --probe "--autoplay=gather --view-test=x0,z0,x1,z1,step"`):
## stands the hero on every open spot of a rectangle of the land, turns the camera to eight sides, and asks the triangles
## that are really drawn (every mesh of the chunks, not the shapes in solids.gd) what lies between the lens and the hero.
## A sixth number stands it on what is highest there under that height instead: decks, ledges and roofs.
## Prints "VIEW hid" (little of the hero can be seen), "VIEW lens" (something close fills the screen) and "VIEW under"
## (the lens is in the ground) with the spot, the heading in degrees and the mesh, at most SHOWN of each, then "VIEW done".

const SHOWN := 40
const CLOSE := 1.3
var _shapes := {}  # mesh -> TriangleMesh
var _bodies: Array = []  # [box in the world, from the world into the mesh, TriangleMesh, name, its material]
var _faces := {}  # TriangleMesh -> its corners
var _built := {}  # chunk -> its bodies


func run() -> void:
	var a := PackedFloat64Array()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view-test="):
			a = arg.trim_prefix("--view-test=").split_floats(",")
	Engine.time_scale = 1.0
	var step := a[4] if a.size() > 4 else 3.0
	var tally := {"views": 0, "hid": 0, "lens": 0, "under": 0, "steep": 0}
	const TILE := 24.0
	var bx := a[0]
	while bx < a[2]:
		var bz := a[1]
		while bz < a[3]:
			var mid := Vector3(minf(bx + TILE * 0.5, a[2]), 0, minf(bz + TILE * 0.5, a[3]))
			bots._ar_put(mid)
			await bots._ar_ready(mid)
			ow.terrain._update_chunks(true)
			await ow.get_tree().process_frame
			_gather()
			var x := bx
			while x < minf(bx + TILE, a[2]):
				var z := bz
				while z < minf(bz + TILE, a[3]):
					var p := Vector3(x, 0, z)
					if a.size() > 5:
						var top: float = ow.terrain.top_under(x, z, a[5])
						ow.mover._on = top > ow.walk_y(x, z) + 1.5 and not ow.terrain._blocked(p, 0.0, top)
						if ow.mover._on:
							ow.mover._feet = top
							p.y = top
							for i in 8:
								_look_from(p, i * PI / 4.0, tally)
					elif not Land.is_water(x, z) and not ow.terrain._blocked(p):
						p.y = ow.walk_y(x, z)
						for i in 8:
							_look_from(p, i * PI / 4.0, tally)
					z += step
				x += step
			bz += TILE
		bx += TILE
	print("VIEW done views=%d hid=%d lens=%d under=%d steep=%d" % [tally.views, tally.hid, tally.lens, tally.under, tally.steep])


## Every drawn mesh of the chunks round the hero but the ground, the water and what walks.
func _gather() -> void:
	_bodies.clear()
	for k in _built.keys():
		if not ow._chunks.has(k):
			_built.erase(k)
	for k in ow._chunks:
		if not _built.has(k):
			var skip: Array = [ow._chunks[k].get("ground"), ow._chunks[k].get("water"), ow._chunks[k].get("verge")]
			for e in ow._chunks[k].ents:
				if e.type in ["foe", "beast", "npc", "node"]:
					skip.append(e.get("node"))
			_built[k] = []
			_walk(ow._chunks[k].root, skip, _built[k])
		_bodies.append_array(_built[k])


func _walk(n: Node, skip: Array, into: Array) -> void:
	if n in skip or (n is Node3D and not (n as Node3D).visible):
		return
	if n is GeometryInstance3D and (n as GeometryInstance3D).material_override is ShaderMaterial and _tag(n).contains("healground"):
		return  # mist, seen through
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		_body((n as MeshInstance3D).mesh, (n as MeshInstance3D).global_transform, _tag(n), _fades(n), into)
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
		var mm := (n as MultiMeshInstance3D).multimesh
		for i in mm.instance_count:
			_body(mm.mesh, (n as Node3D).global_transform * mm.get_instance_transform(i), "many %s at %s" % [_tag(n), mm.get_instance_transform(i).origin.snappedf(0.1)], _fades(n), into)
	for c in n.get_children():
		_walk(c, skip, into)


## What a mesh is drawn with, to tell them apart (nodes made in code have no names).
func _tag(n: Node) -> String:
	var g := n as GeometryInstance3D
	var m := g.material_override
	for key in Mats._mats:
		if Mats._mats[key] == m:
			return str(key)
	for own in load("res://scripts/overworld_dress.gd")._near if Run.Quality.addon() else {}:  # (not in the phone's packs)
		if load("res://scripts/overworld_dress.gd")._near[own] == m:
			for key in Mats._mats:
				if Mats._mats[key] == own:
					return "near " + str(key)
	return "%s %s %s" % [n.name, g.mesh.get_class() if n is MeshInstance3D else "", m]


## How near the lens this is thinned out (overworld_dress.gd thin_near): nearer than that it hides nothing.
func _fades(n: Node) -> StandardMaterial3D:
	var mesh: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else (n as MultiMeshInstance3D).multimesh.mesh
	var own := (n as GeometryInstance3D).material_override
	return (own if own != null else mesh.surface_get_material(0)) as StandardMaterial3D


func _fade_of(m: StandardMaterial3D) -> float:
	return 0.0 if m == null or m.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED else (m.distance_fade_min_distance + m.distance_fade_max_distance) * 0.5


func _body(m: Mesh, at: Transform3D, tag: String, fade: StandardMaterial3D, into: Array) -> void:
	if not _shapes.has(m):
		_shapes[m] = m.generate_triangle_mesh()
	if _shapes[m] != null and absf(at.basis.determinant()) > 1e-8:
		into.append([at * m.get_aabb(), at.affine_inverse(), _shapes[m], tag, fade])


## [how far from a, the mesh's name] of the first drawn thing between a and b, or [].
func _hit(a: Vector3, b: Vector3, round_: Array) -> Array:
	var best := []
	for d in round_:
		if not (d[0] as AABB).has_point(a) and (d[0] as AABB).intersects_segment(a, b) == null:
			continue
		var to: Transform3D = d[1]
		var fade := _fade_of(d[4])
		var from := a + (b - a).normalized() * fade
		var tm: TriangleMesh = d[2]
		if not _faces.has(tm):
			_faces[tm] = tm.get_faces()
		var tris: PackedVector3Array = _faces[tm]
		for go in 8:  # past the triangles seen from behind, which are not drawn
			if a.distance_to(from) >= a.distance_to(b):
				break
			var r: Dictionary = tm.intersect_segment(to * from, to * b)
			if r.is_empty():
				break
			var at: Vector3 = to.affine_inverse() * (r.position as Vector3)
			var i := int(r.face_index) * 3
			var n := (tris[i + 2] - tris[i]).cross(tris[i + 1] - tris[i])
			if n.dot(to.basis * (b - a)) < 0.0:
				var far: float = a.distance_to(at)
				if best.is_empty() or far < best[0]:
					best = [far, d[3]]
				break
			from = at + (b - a).normalized() * 0.01
	return best


func _look_from(p: Vector3, yaw: float, tally: Dictionary) -> void:
	ow.hero_pos = p
	ow.cam_yaw = yaw
	ow.mover._camera(1.0)
	var cam: Transform3D = ow.cam.global_transform
	var eye := cam.origin
	var area := AABB(p, Vector3.ZERO).expand(eye).grow(2.0)
	var built: Array = []
	if ow.build != null and ow.build._root != null:  # homesteads and camps, a rival's too (`--start=raid --raid-camp=N`)
		_walk(ow.build._root, [], built)  # each time: a wall behind the hero may give way to the camera
	var round_: Array = (_bodies + built).filter(func(d: Array) -> bool: return (d[0] as AABB).intersects(area))
	tally.views += 1
	var why := ""
	var what := ""
	var side := cam.basis.x * 0.28
	var covered := 0
	for at in [Vector3(0, 0.5, 0), Vector3(0, 1.0, 0) + side, Vector3(0, 1.0, 0) - side, Vector3(0, 1.35, 0), Vector3(0, 1.7, 0)]:
		var h := _hit(eye, p + at, round_)
		if not h.is_empty():
			covered += 1
			what = h[1]
	if covered >= 4:
		why = "hid"
	var near := 0
	for ix in 5:
		for iy in 5:
			var d := (-cam.basis.z + cam.basis.x * (ix - 2) * 0.42 + cam.basis.y * (iy - 2) * 0.24).normalized()
			var h := _hit(eye, eye + d * CLOSE, round_)
			if not h.is_empty():
				near += 1
				what = h[1]
	if near >= 9:
		why = "lens"
	if eye.y < Land.height(eye.x, eye.z) + 0.15:
		why = "under"
	if (-cam.basis.z).y < -0.82:
		tally.steep += 1
		if tally.steep <= SHOWN:
			print("VIEW steep x=%.1f z=%.1f yaw=%d" % [p.x, p.z, roundi(rad_to_deg(yaw))])
	if why != "":
		tally[why] += 1
		if tally[why] <= SHOWN:
			print("VIEW %s x=%.1f z=%.1f yaw=%d eye=%.1f,%.1f,%.1f covered=%d near=%d mesh=%s" % [why, p.x, p.z, roundi(rad_to_deg(yaw)), eye.x, eye.y, eye.z, covered, near, what])

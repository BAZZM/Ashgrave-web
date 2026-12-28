extends Node

## Debug only: what perf.gd's --perfdump, --worlddump, --worldlive and --terrainbench print. A child of perf.gd, made when one
## of them is given, so that nobody else's phone holds it.

var _seen := {}


## Which part of the scene a mesh node belongs to, for the breakdown.
func _category(n: Node, owned: Dictionary, roots: Dictionary, scene: Node) -> String:
	var up: Node = n
	while up != null and up != scene:
		if owned.has(up):
			return owned[up]
		if roots.has(up.get_parent()):
			if up == n:
				if n is MultiMeshInstance3D:
					return "scatter"
				if (n as MeshInstance3D).mesh is PlaneMesh:
					return "water"
				if (n as MeshInstance3D).mesh is ArrayMesh:
					return "ground"
				return "bridge"
			return "places"
		up = up.get_parent()
	if scene.get("hero") != null and scene.hero.is_ancestor_of(n):
		return "hero"
	return "other"


func breakdown() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.get("ents") == null:
		return
	var owned := {}
	for e in scene.ents:
		if e.get("node") != null and is_instance_valid(e.node):
			owned[e.node] = _ent_category(e.type)
	var roots := {}
	for k in scene._chunks:
		roots[scene._chunks[k].root] = true
	var groups := {}
	var stack: Array = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not (n is MeshInstance3D or n is MultiMeshInstance3D):
			continue
		if not (n as Node3D).is_visible_in_tree():
			continue
		var c := _category(n, owned, roots, scene)
		if not groups.has(c):
			groups[c] = {"nodes": [], "meshes": 0, "inst": 0}
		var g: Dictionary = groups[c]
		g.nodes.append(n)
		if n is MultiMeshInstance3D:
			var mm: MultiMesh = n.multimesh
			g.meshes += 1
			g.inst += mm.instance_count
		else:
			g.meshes += 1
			g.inst += 1
	var base: Array = await _sample()
	print("BREAKDOWN base mean of 6 frames: draw %.0f obj %.0f prim %.0f nodes %.0f (shadow passes included); each row below is what hiding that category removes" % base)
	for c in groups:
		var g: Dictionary = groups[c]
		for n in g.nodes:
			n.visible = false
		var m: Array = await _sample()
		for n in g.nodes:
			if is_instance_valid(n):
				n.visible = true
		# The counts drift as things move, so compare with the visible scene sampled just before and after.
		var after: Array = await _sample()
		var ref: Array = [(base[0] + after[0]) * 0.5, (base[1] + after[1]) * 0.5, (base[2] + after[2]) * 0.5]
		base = after
		print("BREAKDOWN %-10s meshnodes=%4d instances=%6d | draw %5.0f  obj %5.0f  prim %7.0f" % [c, g.meshes, g.inst, ref[0] - m[0], ref[1] - m[1], ref[2] - m[2]])
	var sun: Variant = scene.sky._sun if scene.get("sky") != null else null
	if sun is DirectionalLight3D:
		sun.shadow_enabled = false
		var m2: Array = await _sample()
		sun.shadow_enabled = true
		var after2: Array = await _sample()
		print("BREAKDOWN %-10s (sun shadows off)                     | draw %5.0f  obj %5.0f  prim %7.0f" % ["shadows", (base[0] + after2[0]) * 0.5 - m2[0], (base[1] + after2[1]) * 0.5 - m2[1], (base[2] + after2[2]) * 0.5 - m2[2]])
	print("BREAKDOWN done")


func _ent_category(t: String) -> String:
	match t:
		"foe", "beast", "node", "chest":
			return t
		"npc", "player", "smith", "store", "task":
			return "figures"
	return "places"


## Mean of the monitors over several frames: draw counts wobble from frame to frame.
func _sample() -> Array:
	await _settle()
	var sum := [0, 0, 0, 0]
	for i in 6:
		await get_tree().process_frame
		var m: Array = get_parent()._monitors()
		for j in 4:
			sum[j] += m[j]
	return [sum[0] / 6.0, sum[1] / 6.0, sum[2] / 6.0, sum[3] / 6.0]


func _settle() -> void:
	for i in 4:
		await get_tree().process_frame


## One line describing a chunk's entities and obstacles, for comparing builds.
func _chunk_line(k: Vector2i, chunk: Dictionary) -> String:
	var text := ""
	for e in chunk.ents:
		text += "%s|%s|%.3f,%.3f,%.3f|%s|%s|%s|%s|%s|%s|%s;" % [e.id, e.type, e.pos.x, e.pos.y, e.pos.z, e.get("wild", ""), e.get("node_id", ""), e.get("beast", ""), e.get("gold", ""), e.get("label", ""), e.get("height", ""), e.get("charges", "")]
	var otext := ""
	for o in chunk.obstacles:
		otext += "%.3f,%.3f,%.3f;" % [o.x, o.y, o.z]
	return "%d,%d ents=%d obstacles=%d ents_hash=%d obst_hash=%d" % [k.x, k.y, chunk.ents.size(), chunk.obstacles.size(), text.hash(), otext.hash()]


## --worlddump: build every chunk of the land in turn and print one line per chunk.
## --worldlive: print a line for each chunk the running game loads (walk with a bot).
## Debug only.
func world_dump() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.get("terrain") == null:
		return
	var total := 0
	for kz in range(-7, 5):
		for kx in range(-6, 6):
			var k := Vector2i(kx, kz)
			scene.terrain._build_chunk(k)
			var chunk: Dictionary = scene._chunks[k]
			print("WORLD " + _chunk_line(k, chunk) + " ground_hash=%d" % _ground_hash(scene, k))
			total += chunk.ents.size()
			chunk.root.queue_free()
			scene._chunks.erase(k)
	print("WORLD done ents=%d" % total)


## Hash of the ground heights and colours of a chunk: from the terrain's own function if
## it has one, else computed from Land directly (the reference).
func _ground_hash(scene: Node, k: Vector2i) -> int:
	var origin := Vector2(k.x * Land.CHUNK, k.y * Land.CHUNK)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	if scene.terrain.has_method("_ground_arrays"):
		var a: Array = scene.terrain._ground_arrays(origin)
		verts = a[0]
		cols = a[1]
	else:
		var step := Land.CHUNK / 10
		for iz in 11:
			for ix in 11:
				var x := origin.x + ix * step
				var z := origin.y + iz * step
				cols.append(Land.ground_color(x, z))
				verts.append(Vector3(x, Land.height(x, z), z))
	return hash(verts) * 31 + hash(cols)


func world_live() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.get("_chunks") == null:
		return
	for k in scene._chunks:
		if not _seen.has(k):
			_seen[k] = true
			print("WORLD " + _chunk_line(k, scene._chunks[k]))


## --terrainbench: time building every chunk of the land whole, three passes (the first
## includes one-off costs, the later ones are the typical). Debug only.
func terrain_bench() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.get("terrain") == null:
		return
	for pass_no in 3:
		var times: Array = []
		var worst := ""
		var worst_t := 0
		for kz in range(-7, 5):
			for kx in range(-6, 6):
				var k := Vector2i(kx, kz)
				var t := Time.get_ticks_usec()
				scene.terrain._build_chunk(k)
				var dt := Time.get_ticks_usec() - t
				times.append(dt)
				if dt > worst_t:
					worst_t = dt
					worst = str(k)
				scene._chunks[k].root.queue_free()
				scene._chunks.erase(k)
		var sorted := times.duplicate()
		sorted.sort()
		var sum := 0
		for v in times:
			sum += v
		print("BENCH pass %d chunks=%d mean %.2f ms  median %.2f  p90 %.2f  max %.2f (chunk %s)" % [pass_no, times.size(), sum / 1000.0 / times.size(),
			sorted[sorted.size() / 2] / 1000.0, sorted[int(sorted.size() * 0.9)] / 1000.0, sorted[-1] / 1000.0, worst])
		await get_tree().process_frame
	print("BENCH done")

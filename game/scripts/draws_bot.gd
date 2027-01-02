extends RefCounted
## What draws what: at a stop of the memory survey, how many of the frame's draw calls each source costs, found by leaving it out of the
## frame and counting again. `--soak=survey --survey-only=village --survey-draws` (soak_bot.gd); natively, at the size `budget` reads at:
##   python3 tools/land_native.py shot /tmp/x.png --size=817x645 --on="DRAWS done" --timeout=300 -- --soak=survey --survey-only=village --survey-draws
## A source is the nearest script above a thing (`play_hours.gd`), with the thing's own make for what hangs from the land's chunks.


static func _plain(s: String) -> String:
	var out := ""
	for c in s:
		if not c.is_valid_int() and c != "@":
			out += c
	return out


## Who a drawn thing belongs to: the scripts above it up to the land, outermost last.
static func source(n: Node, land: Node) -> String:
	var who := ""
	var at := n
	var last := n
	while at != null and at != land:
		var s: Script = at.get_script()
		if s != null and who == "":
			who = s.resource_path.get_file()
		if at.has_meta("source"):
			return str(at.get_meta("source"))
		last = at
		at = at.get_parent()
	var what := n.get_class()
	var mesh: Mesh = null
	if n is MultiMeshInstance3D and n.multimesh != null:
		mesh = n.multimesh.mesh
	elif n is MeshInstance3D:
		mesh = n.mesh
	if who == "" and mesh != null:
		what += " " + (mesh.resource_name if mesh.resource_name != "" else str(mesh.get_aabb().size.snappedf(0.1)))
	return "%s < %s < %s" % [who if who != "" else what, _plain(n.get_parent().name), _plain(last.name)]


## The first of a source's things: where it stands, how many of it, its surfaces, whether it has an ink hull and a shadow.
static func _more(n: GeometryInstance3D) -> String:
	var m: Mesh = n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh != null else (n.mesh if n is MeshInstance3D else null)
	var mid := n.global_transform * n.get_aabb().get_center()
	return "  [at %d,%d%s surf %d%s%s to %d]" % [mid.x, mid.z, " x%d" % n.multimesh.instance_count if n is MultiMeshInstance3D and n.multimesh != null else "", m.get_surface_count() if m != null else 0,
		" hull" if n.material_overlay != null else "", " shade" if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else "", n.visibility_range_end]


static func _draws(tree: SceneTree) -> int:
	await tree.process_frame
	var least := 1 << 30
	for i in 2:
		await tree.process_frame
		least = mini(least, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	return least


static func count(land: Node) -> void:
	var tree := land.get_tree()
	var fig := load("res://scripts/mj_figure.gd") as GDScript
	var end := Time.get_ticks_msec() + 120000
	while fig.call(&"busy") and Time.get_ticks_msec() < end:
		await tree.process_frame
	print("DRAWS the figures are %s" % ("still dressing" if fig.call(&"busy") else "dressed"))
	var was := tree.paused
	tree.paused = true
	var by := {}
	var all: Array = []
	for n: GeometryInstance3D in land.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree() or n.layers == 0:
			continue
		(by.get_or_add(source(n, land), []) as Array).append([n, n.layers])
		all.append([n, n.layers])
	var full := await _draws(tree)
	var rows: Array = []
	for k: String in by:
		for r: Array in by[k]:
			r[0].layers = 0
		var d := full - await _draws(tree)
		for r: Array in by[k]:
			r[0].layers = r[1]
		if d != 0:
			rows.append([d, (by[k] as Array).size(), k + _more(by[k][0][0])])
	for r: Array in all:
		r[0].layers = 0
	var bare := await _draws(tree)
	for r: Array in all:
		r[0].layers = r[1]
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("DRAWS all %d, of it the pages and the sky %d" % [full, bare])
	for r: Array in rows:
		print("DRAWS %4d from %3d things: %s" % r)
	tree.paused = was
	print("DRAWS done")

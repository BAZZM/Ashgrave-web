extends Node

const Solids := preload("res://scripts/solids.gd")
const Look := preload("res://scripts/look.gd")  # debug art-direction looks (--look=a|b|c); off without the argument
const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there

const Kit := preload("res://scripts/overworld_kit.gd")
const TexKit := preload("res://scripts/tex_kit.gd")
const LOAD_R := 2
## Script time one frame may spend building terrain while the hero walks. A chunk is
## built in small steps (ground, each row of scatter, each house or place, the batches);
## when this is used up the rest waits for the next frame.
const BUDGET_USEC := 3000
const STEP_GROUND := 0
const STEP_ROW := 1
const STEP_HOUSE := 2
const STEP_PLACE := 3
const STEP_BRIDGE := 4
const STEP_BATCH := 5
const STEP_WATER := 6
const STEP_DELF := 8
const STEP_CANOPY := 20
const STEP_CROWN := 21
const STEP_MIRE := 22
const STEP_CINDER := 24
const STEP_PROVE := 25
const STEP_HIGH := 26
const STEP_TOWN := 7
const STEP_TOFF := 9
## Everything of overworld_toff.gd stands in one of these (Toffley to the moor, and the carved stone west of it): the script is
## not loaded for a chunk or a spot outside them, such as the edge of the Delf.
const TOFF_AT := [Rect2(284, -40, 156, 248), Rect2(254, 146, 40, 20)]
const STEP_STRID := 31
const STEP_SALT := 32
const STEP_TCITY := 33
const STEP_SCITY := 34
const STEP_HCITY := 35
const STEP_BRIM := 41
const STEP_COVE := 42
const STEP_EDGE := 43
const STEP_NAB := 44
## Wild foes with a place of their own, apart from the scatter: [foe, x, z]. The Thrall stands by the north road past the red gate,
## so that the first fight of a new hero who walks north is one they can win.
const STANDING := [["thrall", 5.0, -66.0]]
const TABLES := {
	"meadow": [["tree", 0.07], ["tnode", 0.035], ["rock", 0.02], ["rnode", 0.014], ["herb", 0.05], ["foe", 0.03], ["beast", 0.022]],
	"forest": [["tree", 0.58], ["tnode", 0.1], ["herb", 0.03], ["foe", 0.04], ["rock", 0.02], ["beast", 0.02]],
	"marsh": [["reed", 0.4], ["dead", 0.07], ["herb", 0.09], ["foe", 0.045], ["tnode", 0.02], ["beast", 0.02]],
	"quarry": [["rock", 0.28], ["rnode", 0.13], ["foe", 0.045], ["dead", 0.02]],
	"ruins": [["wall", 0.22], ["rock", 0.08], ["rnode", 0.05], ["herb", 0.04], ["foe", 0.07], ["chest", 0.014], ["dead", 0.05], ["tnode", 0.03]],
	"ashlands": [["dead", 0.14], ["rock", 0.1], ["tnode", 0.05], ["rnode", 0.04], ["herb", 0.035], ["foe", 0.06]],
	"dale": [["tree", 0.3], ["tnode", 0.06], ["herb", 0.06], ["rock", 0.02], ["beast", 0.03]],
	"strid": [["tree", 0.24], ["rock", 0.04], ["tnode", 0.05], ["herb", 0.05], ["foe", 0.03], ["beast", 0.02]],
	"cove": [["rock", 0.1], ["tree", 0.04], ["rnode", 0.04], ["herb", 0.04], ["foe", 0.05], ["beast", 0.02]],
	"brim": [["rock", 0.16], ["tree", 0.05], ["rnode", 0.05], ["herb", 0.03], ["foe", 0.05]],
	"moor": [["rock", 0.12], ["dead", 0.03], ["rnode", 0.03], ["herb", 0.05], ["foe", 0.04], ["beast", 0.015]],
	"nab": [["rock", 0.05], ["herb", 0.06], ["rnode", 0.02], ["foe", 0.03], ["beast", 0.03]],
	"edge": [["rock", 0.07], ["dead", 0.04], ["rnode", 0.03], ["herb", 0.05], ["foe", 0.05]],
}

var ow: Overworld
var _queue: Array = []
## The chunk being built, if any: {k, origin, root, chunk, multi, rng, steps, next, usec}.
## It joins ow._chunks only when whole, so nothing else ever sees half a chunk.
var _job: Dictionary = {}
var _warmed := false
## Textured ground and water (lane G3): on while Run.quality_allows("textures") and the textures exist. A change of quality
## level (Run.quality_rev) re-meshes the loaded chunks one per frame; the textures are released after the last swap to flat.
var _q_rev := -1
var _remesh: Array = []
var _recolour: Array = []
var _tex_state := false
const WATER_N := 32
## Debug: `--flatground` keeps the flat look at Full quality (before pictures; docs/TEXTURE_LOOK.md).
var _flat_debug := "--flatground" in OS.get_cmdline_user_args() or Look.flat_world()
## Debug (lane G4a): `--flattrees` keeps flat trees at Full quality (before pictures). Foliage cutout cards on broadleaf canopies are built
## but OFF in the shipped game (`--cards` turns them on): they cost little (+5 draws, +0.7% primitives in Greywood) but, as isolated sprays,
## they read as detached tufts floating off the canopy (docs/TEXTURE_LOOK.md); their texture (packed/foliage) is not in the release pack.
var _flat_trees := "--flattrees" in OS.get_cmdline_user_args() or Look.flat_world()
var _cards_on := "--cards" in OS.get_cmdline_user_args()


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	_q_rev = Run.quality_rev
	# Safe chosen in the tower (no terrain was there to follow it): do not keep the textures from an earlier land visit.
	if not Run.quality_allows("textures"):
		TexKit.clear()
		FighterVisual.release_rig()


func _chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / Land.CHUNK), floori(p.z / Land.CHUNK))


func _in_range(k: Vector2i, c: Vector2i) -> bool:
	# Safe still builds the whole 5x5 area, including the diagonals. Keep
	# only the nearest blocks of the extra ring for a quick step back.
	if _compact_ring:
		return (k - c).length_squared() <= (_load_r + 1) * (_load_r + 1) + 1
	return absi(k.x - c.x) <= _load_r + 1 and absi(k.y - c.y) <= _load_r + 1


## Chunks built around the hero's (LOAD_R on the desktop tier; the level's `load_r`, quality.gd). Read at each update.
var _load_r := LOAD_R
var _compact_ring := false


## Load the chunks around the hero and drop the far ones. Each frame builds only what
## fits in BUDGET_USEC; with build_all (game start, arriving by fast travel) everything
## in range is built and collected before it returns.
func _update_chunks(build_all := false) -> void:
	var t_all := Time.get_ticks_usec()
	if not _warmed:
		_warm()
	_follow_quality(build_all)
	_load_r = int(Run.Quality.value(Run.quality_level(), "load_r", LOAD_R))
	_compact_ring = Run.quality_level() == "safe"
	var c := _chunk_of(ow.hero_pos)
	if not _job.is_empty() and not _in_range(_job.k, c):
		(_job.root as Node).queue_free()
		_job = {}
	for dx in range(-_load_r, _load_r + 1):
		for dz in range(-_load_r, _load_r + 1):
			var k := c + Vector2i(dx, dz)
			if not ow._chunks.has(k) and not _queue.has(k) and (_job.is_empty() or _job.k != k):
				_queue.append(k)

	if _queue.size() > 1:
		_queue.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())
	var deadline := t_all + BUDGET_USEC
	while not (_job.is_empty() and _queue.is_empty()):
		if _job.is_empty():
			var k2: Vector2i = _queue.pop_front()
			if not _in_range(k2, c):
				continue
			if ((k2.x + 1) * Land.CHUNK > Land.STRID_X - 8.0 or _tops((Vector2(k2) + Vector2(0.5, 0.5)) * Land.CHUNK)) and not east():
				continue  # its builders are still on their way (east()): it is asked for again next frame
			_job = _start_chunk(k2)
		# Obstacles are only known once a chunk is whole, and _blocked looks one chunk
		# around the hero, so those are never left for later.
		var urgent := build_all or maxi(absi(_job.k.x - c.x), absi(_job.k.y - c.y)) <= 1
		if not _run_job(0 if urgent else deadline):
			break
		var job := _job
		_finish_chunk()
		if not build_all and ResourceLoader.has_cached("res://scripts/mj_figure.gd"):  # its foes' clothes, before they come into view
			(load("res://scripts/mj_figure.gd") as GDScript).call(&"ahead", job.root, job.chunk.ents)
		if not build_all and Time.get_ticks_usec() >= deadline:
			break
	var changed := false
	for k3 in ow._chunks.keys():
		if not _in_range(k3, c):
			for e in ow._chunks[k3].ents:
				if e.get("node") != null and e.type == "foe":
					(e.node as Node).queue_free()
			(ow._chunks[k3].root as Node).queue_free()
			ow._chunks.erase(k3)
			changed = true
	if changed or build_all:
		ow._collect_ents()
	var spent := Time.get_ticks_usec() - t_all
	if spent > 500:
		Perf.mark("terrain frame", spent)


## Build one chunk now. Kept for callers that want a single chunk whole.
func _build_chunk(k: Vector2i) -> void:
	if not _job.is_empty():
		_run_job(0)
		_finish_chunk()
	_job = _start_chunk(k)
	_run_job(0)
	_finish_chunk()


## Make the meshes the land uses before the first chunk needs them, so the first forest
## or the first boar does not cost a hitch.
func _warm() -> void:
	_warmed = true
	for key in ["trunk", "oak", "pine", "dead", "stump", "rock", "ore", "reed", "herb", "wall", "node_oak", "node_pine",
			"node_copper", "node_iron", "node_ember", "node_herb", "beast_deer", "beast_boar"]:
		Kit.mesh(key)


const GROUND_N := 10
## Triangle indices of a ground chunk: the same for every chunk, so made once.
static var _ground_index := PackedInt32Array()


## Heights and colours of a chunk's (GROUND_N + 1) squared ground vertices. Each point's
## biome is worked out once, and only the roads near the chunk are looked at.
func _ground_arrays(origin: Vector2) -> Array:
	var n := GROUND_N
	var step := Land.CHUNK / n
	var segs := Land.road_segments_near(Rect2(origin, Vector2(Land.CHUNK, Land.CHUNK)), 3.2)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize((n + 1) * (n + 1))
	cols.resize((n + 1) * (n + 1))
	var i := 0
	for iz in n + 1:
		for ix in n + 1:
			var x := origin.x + ix * step
			var z := origin.y + iz * step
			var b := Land.biome(x, z)
			cols[i] = Land.ground_color_with(x, z, b, segs)
			verts[i] = Vector3(x, Land.height_in(x, z, b), z)
			i += 1
	return [verts, cols]


func _ground_mesh(origin: Vector2, textured := false) -> ArrayMesh:
	if not textured and Look.ground_inked():
		return load("res://scripts/ground_ink.gd").mesh(origin)  # loaded on the desktop tier only
	var n := GROUND_N
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var arrays := _ground_arrays(origin) if not textured else _ground_arrays_tex(origin)
	var verts: PackedVector3Array = arrays[0]
	var cols: PackedColorArray = arrays[1]
	for i in verts.size():
		st.set_color(cols[i])
		if textured:
			st.set_uv(arrays[2][i])
			st.set_uv2(arrays[3][i])
		st.add_vertex(verts[i])
	if _ground_index.is_empty():
		for iz in n:
			for ix in n:
				var a := iz * (n + 1) + ix
				_ground_index.append_array(PackedInt32Array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]))
	for idx in _ground_index:
		st.add_index(idx)
	st.generate_normals()
	return st.commit()


## _ground_arrays for the textured look (TexKit GRAIN): COLOR = the region's ground tint (not the flat colour with the road and
## shore already mixed in), UV = (trail weight, mud weight), UV2 = (forest-floor grain weight, Ashlands weight).
func _ground_arrays_tex(origin: Vector2) -> Array:
	var n := GROUND_N
	var step := Land.CHUNK / n
	var segs := Land.road_segments_near(Rect2(origin, Vector2(Land.CHUNK, Land.CHUNK)), 4.2)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	verts.resize((n + 1) * (n + 1))
	cols.resize((n + 1) * (n + 1))
	uv.resize((n + 1) * (n + 1))
	uv2.resize((n + 1) * (n + 1))
	var i := 0
	for iz in n + 1:
		for ix in n + 1:
			var x := origin.x + ix * step
			var z := origin.y + iz * step
			var b := Land.biome(x, z)
			var base: Color = Look.tint(Land.healed(b, TexKit.TINT_GRAIN.get(b, Land.BIOMES[b].ground)), "ground", false, b)
			cols[i] = base.darkened(0.12 * (0.5 + 0.5 * sin(x * 0.7 + sin(z * 0.9)) * sin(z * 0.6)))
			var p := Vector2(x, z)
			var rd := 9999.0
			for seg in segs:
				var a: Vector2 = seg[0]
				var d: Vector2 = seg[1] - a
				var t := clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0)
				rd = minf(rd, p.distance_to(a + d * t))
			var wd := minf(Land.water_dist(x, z) - 5.0, Land.lake_dist(x, z) - Land.LAKE_R + 3.0)
			uv[i] = Vector2(smoothstep(4.2, 1.4, rd) if rd < 4.2 else 0.0, smoothstep(3.0, 0.0, wd) if wd < 3.0 else 0.0)
			uv2[i] = Vector2(0.0 if b in ["village", "meadow", "spa", "dale"] else 1.0, 1.0 if b == "ashlands" else 0.0)
			verts[i] = Vector3(x, Land.height_in(x, z, b), z)
			i += 1
	return [verts, cols, uv, uv2]


## True when ground and water should be textured now: the quality level allows it and the textures are in the pack.
## Nothing is loaded when the level says no (TexKit.tex asks first).
func _textured() -> bool:
	return Run.quality_allows("textures") and not _flat_debug and TexKit.ground_ready()


## Trees (lane G4a): textured under the same rule as the ground (Full quality and the pack has the grain), and a debug flag for the before pictures.
func _trees_textured() -> bool:
	return Run.quality_allows("textures") and not _flat_trees and TexKit.trees_ready()


func _ground_material(textured: bool, mesh: Mesh) -> Material:
	if not textured and Look.ground_inked():
		return Look.ground_ink(mesh.has_meta(&"earth"))  # the cel look on the desktop tier: the inked ground
	if not textured and Look.high():
		return Look.ground_high()  # the desktop build's High in the cel look: flat bands
	var gm: Material = TexKit.terrain(TexKit.GRAIN, TexKit.world_pal()) if textured else Kit.mat("ground", Color.WHITE, 0.95, 0.0, true)
	if Look.id() == "c":
		gm.next_pass = Look.hoar_cap()  # debug look: frost on the ground outside the lantern's reach
	return gm


## Textured water for the chunk (TexKit GRAIN): the baked shallow factor is 1 at the shore line and falls to 0 within about 1.2 m of water depth; WATER_N cells a side keep that band narrow without many triangles.
func _water_mesh(origin: Vector2) -> ArrayMesh:
	return TexKit.build_water(origin, Land.CHUNK, WATER_N, Land.WATER_Y, func(x: float, z: float) -> float:
		# Cheap answers where the depth is known without the height: in the river's or the lake's deep middle (deep), and away
		# from both (land, which the ground hides anyway).
		var rd := Land.water_dist(x, z)
		var ld := Land.lake_dist(x, z)
		if rd < 2.5 or ld < Land.LAKE_R - 7.0:
			return 0.0
		if rd > 10.0 and ld > Land.LAKE_R + 4.0:
			return 1.0
		return 1.0 - smoothstep(0.0, 1.2, Land.WATER_Y - Land.height(x, z)))


func _flat_water_material() -> Material:
	return Mats.std({"albedo_color": Color(0.12, 0.32, 0.42, 0.72), "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "metallic": 0.5, "roughness": 0.08}, "kit|water")


## Water and ground that lies level throw no shadow that could be seen: they stay out of the sun's passes.
func _shade(m: MeshInstance3D) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if m.mesh.get_aabb().size.y > 2.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _step_water() -> void:
	var origin: Vector2 = _job.origin
	_job.chunk.water = Kit._part(_job.root, _water_mesh(origin), Vector3.ZERO, TexKit.water(TexKit.GRAIN, TexKit.world_pal()))
	_shade(_job.chunk.water)


## BOOOKINESS rose: re-colour the loaded ground and heal what stands on it (land/heal.gd), one chunk a frame through
## _follow_quality, the nearest first. The other trees follow as chunks reload.
func recolour() -> void:
	_recolour = ow._chunks.keys()
	var at := Vector2(ow.hero.position.x, ow.hero.position.z) / Land.CHUNK - Vector2(0.5, 0.5)
	_recolour.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return at.distance_squared_to(a) > at.distance_squared_to(b))


## Put a chunk's ground and water (if any) into the current look.
func _apply_look(chunk: Dictionary, textured: bool) -> void:
	if chunk.has("verge"):
		chunk.verge.visible = Kit.dressed()
	var origin: Vector2 = chunk.origin
	var g: MeshInstance3D = chunk.ground
	chunk.tex = textured
	_apply_trees(chunk, textured and not _flat_trees and TexKit.trees_ready())
	g.mesh = _ground_mesh(origin, textured)
	g.material_override = _ground_material(textured, g.mesh)
	_shade(g)
	var w: Variant = chunk.get("water")
	if w != null:
		var wi: MeshInstance3D = w
		if textured and TexKit.water_ready():
			wi.mesh = _water_mesh(origin)
			wi.position = Vector3.ZERO
			wi.material_override = TexKit.water(TexKit.GRAIN, TexKit.world_pal())
		else:
			var plane := PlaneMesh.new()
			plane.size = Vector2(Land.CHUNK, Land.CHUNK)
			wi.mesh = plane
			wi.position = Vector3(origin.x + Land.CHUNK * 0.5, Land.WATER_Y, origin.y + Land.CHUNK * 0.5)
			wi.material_override = _flat_water_material()


## Put a chunk's trees into the current look: textured materials, or the flat ones (and the foliage cards freed) when not.
func _apply_trees(chunk: Dictionary, want: bool) -> void:
	var keep: Array = []
	for t in chunk.get("trees", []):
		var n: Node = t.node
		if not is_instance_valid(n):
			continue
		if t.kind == "cards":
			if want:
				keep.append(t)
			else:
				n.queue_free()
			continue
		var m: Material = TexKit.tree_mat(t.kind) if want else null
		(n as GeometryInstance3D).material_override = m if m != null else t.flat
		keep.append(t)
	chunk.trees = keep


## Follow a change of quality level: re-mesh the loaded chunks (one per frame, all at once when build_all), then free the
## textures if the level no longer allows them.
func _follow_quality(build_all: bool) -> void:
	if Run.quality_rev != _q_rev:
		_q_rev = Run.quality_rev
		_remesh = ow._chunks.keys()
	var want := _textured()
	if not _recolour.is_empty():
		var kr: Vector2i = _recolour.pop_back()
		if ow._chunks.has(kr) and ow._chunks[kr].has("ground") and is_instance_valid(ow._chunks[kr].ground):
			_apply_look(ow._chunks[kr], bool(ow._chunks[kr].get("tex", false)))
			if ow._chunks[kr].has("heal") and Kit.dressed():
				Kit.heal().show(ow._chunks[kr], ow._chunks[kr].heal.node.get_parent())
	var want_any := want or _trees_textured()  # the textures are held while ground or trees use them (debug flags can split the two)
	if _remesh.is_empty():
		if _tex_state and not want_any:
			_tex_state = false
			TexKit.clear()
			ow.hero_follow_quality()
			FighterVisual.release_rig()
		return
	while not _remesh.is_empty():
		var k: Vector2i = _remesh.pop_back()
		if ow._chunks.has(k):
			_apply_trees(ow._chunks[k], _trees_textured())
		if ow._chunks.has(k) and ow._chunks[k].has("ground") and is_instance_valid(ow._chunks[k].ground):
			# The same mesh under the level's material (High's banded ground comes and goes with the level).
			var gm := _ground_material(bool(ow._chunks[k].get("tex", false)), ow._chunks[k].ground.mesh)
			if (ow._chunks[k].ground as MeshInstance3D).material_override != gm:
				# The inked ground has its own mesh (road data per triangle), so the mesh follows the material.
				_apply_look(ow._chunks[k], bool(ow._chunks[k].get("tex", false)))
		# Only chunks not already in the wanted look (a press that changes nothing re-meshes nothing).
		if ow._chunks.has(k) and ow._chunks[k].has("ground") and is_instance_valid(ow._chunks[k].ground) and bool(ow._chunks[k].get("tex", false)) != want:
			_apply_look(ow._chunks[k], want)
			if not build_all:
				break
	_tex_state = want_any or _tex_state


func _start_chunk(k: Vector2i) -> Dictionary:
	var origin := Vector2(k.x * Land.CHUNK, k.y * Land.CHUNK)
	var root := Node3D.new()
	root.visible = false
	ow.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(k.x * 7919 + 13, k.y * 104729 + 7))
	var job := {"k": k, "origin": origin, "root": root, "chunk": {"root": root, "ents": [], "obstacles": [], "solids": [], "origin": origin, "trees": []}, "multi": {}, "parts": {}, "rng": rng,
		"steps": [[STEP_GROUND]], "next": 0, "usec": 0}
	var centre := origin + Vector2(Land.CHUNK, Land.CHUNK) * 0.5
	if centre.x < Land.X_MIN - 30.0 or centre.x > Land.X_MAX + 30.0:
		job.steps = [[STEP_NAB]] if centre.x > 0.0 else []  # out at sea: only the sea
	return job


## Run steps of the current job until it is done (true) or the deadline passes (false).
## At least one step runs per call. A deadline of 0 means no limit.
func _run_job(deadline: int) -> bool:
	var steps: Array = _job.steps
	while _job.next < steps.size():
		var t := Time.get_ticks_usec()
		_do_step(steps[_job.next])
		_job.next += 1
		var now := Time.get_ticks_usec()
		_job.usec += now - t
		if now - t > 2000:
			Perf.mark("slow step %s" % [steps[_job.next - 1]], now - t)
		if deadline != 0 and now >= deadline and _job.next < steps.size():
			return false
	return true


func _finish_chunk() -> void:
	var job := _job
	_job = {}
	if Kit.dressed():
		for n in job.root.get_children():
			if n != job.chunk.get("ground") and n != job.chunk.get("water") and n != job.chunk.get("verge"):
				Kit.dress().thin_near(n)
	(job.root as Node3D).visible = true
	if Run.Quality.land():  # the named bands' camps (game/land/bands.gd)
		load("res://land/bands.gd").build(ow, job.chunk, Rect2(job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		if ResourceLoader.exists("res://land/byways.gd"):
			load("res://land/byways.gd").chunk(ow, job.chunk, Rect2(job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
	ow._chunks[job.k] = job.chunk
	if bool(job.chunk.get("tex", false)) != _textured():
		_remesh.append(job.k)
	ow._collect_ents()
	Perf.mark("chunk build %d,%d" % [job.k.x, job.k.y], job.usec)


func _do_step(step: Array) -> void:
	var root: Node3D = _job.root
	var chunk: Dictionary = _job.chunk
	match step[0]:
		STEP_GROUND:
			_step_ground()
		STEP_ROW:
			_step_row(int(step[1]))
		STEP_HOUSE:
			ow.places._add_house(chunk, step[1])
		STEP_PLACE:
			ow.places._add_place(chunk, step[1])
		STEP_BRIDGE:
			var br: Rect2 = Land.BRIDGES[int(step[1])]
			if br.position.x > Land.EAST_X:
				return  # the Wharr's stone bridge: overworld_toff.gd
			if Kit.dressed() and br.size.y > br.size.x:
				Kit.town().bridge(self, br)
				return
			var deck := BoxMesh.new()
			deck.size = Vector3(br.size.x, 0.4, br.size.y)
			Kit._part(root, deck, Vector3(br.get_center().x, 0.55, br.get_center().y), Kit.mat("wood", Color(0.34, 0.22, 0.12)))
			var rail := BoxMesh.new()
			var along_x := br.size.x >= br.size.y
			rail.size = Vector3(br.size.x, 0.15, 0.15) if along_x else Vector3(0.15, 0.15, br.size.y)
			for side in [-1.0, 1.0]:
				var off := Vector3(0, 0, side * (br.size.y * 0.5 - 0.1)) if along_x else Vector3(side * (br.size.x * 0.5 - 0.1), 0, 0)
				_inst(rail, Kit.mat("wood", Color.WHITE), Transform3D(Basis.IDENTITY, Vector3(br.get_center().x, 1.6, br.get_center().y) + off))
		STEP_TOWN:
			ow.places._add_town(chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_DELF:
			(load("res://scripts/overworld_delf.gd") as GDScript).build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_CANOPY:
			(load("res://scripts/overworld_canopy.gd") as GDScript).build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_CROWN:
			(load("res://scripts/overworld_crown.gd") as GDScript).build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_COVE:
			if _cove() != null:
				_cove().build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_EDGE:
			if _edge() != null:
				_edge().build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_HIGH:
			if _east == 1 and Run.quality_level() == "full" and Run.Quality.land():
				(load("res://scripts/overworld_high.gd") as GDScript).build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_NAB:
			if _nab() != null:
				_nab().build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_BRIM:
			if _brim() != null:
				_brim().build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_SALT:
			if _salt() != null:
				_salt().build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_TCITY, STEP_SCITY:
			var city := _city(int(step[0]) == STEP_TCITY)
			if city != null:
				city.build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_HCITY:
			if _hcity() != null:
				_hcity().build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_STRID:
			if _strid() != null:
				_strid().build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_MIRE:
			(load("res://scripts/overworld_mire.gd") as GDScript).build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_PROVE:
			(load("res://scripts/overworld_prove.gd") as GDScript).build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_CINDER:
			(load("res://scripts/overworld_cinder.gd") as GDScript).build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_TOFF:
			_toff().build(ow, chunk, Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)))
		STEP_BATCH:
			_step_batch()
		STEP_WATER:
			_step_water()


func _step_ground() -> void:
	var origin: Vector2 = _job.origin
	var root: Node3D = _job.root
	var centre := origin + Vector2(Land.CHUNK, Land.CHUNK) * 0.5
	var textured := _textured()
	_tex_state = _tex_state or textured or _trees_textured()
	_job.chunk.tex = textured
	var ground := _ground_mesh(origin, textured)
	_job.chunk.ground = Kit._part(root, ground, Vector3.ZERO, _ground_material(textured, ground))
	_shade(_job.chunk.ground)
	if Land.river_dist(centre.x, centre.y) < 44.0 or Land.canal_dist(centre.x, centre.y) < 34.0 or Land.lake_dist(centre.x, centre.y) < Land.LAKE_R + 30.0 or Land.wharr_dist(centre.x, minf(centre.y, 41.0)) < 44.0:
		if textured and TexKit.water_ready():
			_job.steps.append([STEP_WATER])  # its own step: about a thousand height lookups, kept off the ground step
		else:
			var plane := PlaneMesh.new()
			plane.size = Vector2(Land.CHUNK, Land.CHUNK)
			_job.chunk.water = Kit._part(root, plane, Vector3(centre.x, Land.WATER_Y, centre.y), _flat_water_material())
			_shade(_job.chunk.water)
	var steps: Array = _job.steps
	for cz in 5:
		steps.append([STEP_ROW, cz])
	var rect := Rect2(origin, Vector2(Land.CHUNK, Land.CHUNK))
	for h in Land.HOUSES:
		if rect.has_point(h):
			steps.append([STEP_HOUSE, h])
	for pl in Land.PLACES:
		if rect.has_point(pl.pos):
			steps.append([STEP_PLACE, pl])
	for bi in Land.BRIDGES.size():
		if rect.has_point((Land.BRIDGES[bi] as Rect2).get_center()):
			steps.append([STEP_BRIDGE, bi])
	if rect.grow(4.0).intersects(Rect2(Land.VILLAGE - Vector2(Land.WALL_R, Land.WALL_R), Vector2(Land.WALL_R, Land.WALL_R) * 2.0)) or rect.has_point(Vector2(Land.LOCK_X, 72)) or rect.has_point(Land.WHARF):
		steps.append([STEP_TOWN])
	if centre.distance_to(Land.DELF) < Land.DELF_R + Land.CHUNK:
		steps.append([STEP_DELF])
	if centre.distance_to(Land.CANOPY) < Land.CANOPY_R + Land.CHUNK:
		steps.append([STEP_CANOPY])
	if centre.distance_to(Land.CROWN) < Land.CROWN_R + Land.CHUNK:
		steps.append([STEP_CROWN])
	if centre.distance_to(Land.MIRE) < Land.MIRE_R + Land.CHUNK:
		steps.append([STEP_MIRE])
	if centre.distance_to(Land.CINDER) < Land.CINDER_R + Land.CHUNK:
		steps.append([STEP_CINDER])
	if centre.distance_to(Land.PROVE) < Land.PROVE_R + Land.CHUNK:
		steps.append([STEP_PROVE])
	if _tops(centre):
		steps.append([STEP_HIGH])
	if TOFF_AT.any(rect.intersects):
		steps.append([STEP_TOFF])
	if rect.grow(Land.SALT_R + 14.0).has_point(Land.SALT):
		steps.append([STEP_SALT])
	for i in Land.PADS.size():
		if rect.grow(float(Land.PADS[i][1]) + 12.0).has_point(Land.PADS[i][0]) and not steps.has([STEP_TCITY if i < 2 or i == 4 else STEP_SCITY]):
			steps.append([STEP_TCITY if i < 2 or i == 4 else STEP_SCITY])
	for pad: Array in Land.SOUTH_PADS:
		if rect.grow(float(pad[1]) + 10.0).has_point(pad[0]) and not steps.has([STEP_HCITY]):
			steps.append([STEP_HCITY])
	if origin.x + Land.CHUNK > Land.EAST_X and origin.y < Land.EAST_Z:
		steps.append([STEP_STRID])
	if origin.x + Land.CHUNK > Land.BRIM_X:
		steps.append([STEP_BRIM])
	if origin.x + Land.CHUNK > Land.EAST_X and origin.y + Land.CHUNK > Land.Z_MAX - 10.0:
		steps.append([STEP_EDGE])
	if origin.x + Land.CHUNK > Land.EDGE_X - 4.0 and origin.y + Land.CHUNK > Land.Z_MAX - 10.0 or centre.x > 560.0:  # the Three Nabs; and the sea all down the east
		steps.append([STEP_NAB])
	if origin.x + Land.CHUNK > Land.STRID_X and origin.y < Land.EAST_Z:
		steps.append([STEP_COVE])
	steps.append([STEP_BATCH])


## The east's far places (the Strid Woods, Saltcote, Brimstone Rocks, Malhollow) are built by scripts in a pack of their own
## (tools/build.py EAST_FILES), which the page fetches as the game starts. True once it is mounted; a chunk that needs it waits
## (_update_chunks). Off the web the files are in the one pack; a run without them (the shared war's server on the core pack)
## builds that land bare.
static var _east := -1
static var _east_ask := 0
static func east() -> bool:
	if _east == 1 or _east == 2:
		return true
	if ResourceLoader.exists("res://scripts/overworld_brim.gd"):
		_east = 1
		return true
	if not OS.has_feature("web"):
		_east = 2
		return true
	var now := Time.get_ticks_msec()
	if now < _east_ask:
		return false
	_east_ask = now + 150
	var said := str(JavaScriptBridge.eval("(window.__ag && window.__ag.east) ? window.__ag.east() : 'none'", true))
	if said == "none":
		_east = 2  # a page that names no such pack
		return true
	if said == "ok":
		if ProjectSettings.load_resource_pack("/east.pck", false) and ResourceLoader.exists("res://scripts/overworld_brim.gd"):
			_east = 1
			Perf.set(&"_scripts", PackedStringArray())  # it lists the scripts whose text it lets go of once: these are new
	return _east == 1


## Whether a far place's builder leaves `p` free for scatter; with no builder (east()) it does.
static func _is_open(s: GDScript, p: Vector2) -> bool:
	return s == null or bool(s.call(&"open", p))


## The east land's buildings and rocks (overworld_toff.gd), loaded when a chunk of that land is first built.
static var _toff_script: GDScript


static var _salt_script: GDScript


## Saltcote's buildings (overworld_salt.gd), loaded when a chunk near the town is first built.
static func _salt() -> GDScript:
	if _salt_script == null and east() and _east == 1:
		_salt_script = load("res://scripts/overworld_salt.gd")
	return _salt_script


## The cities' new quarters (overworld_tcity.gd Toffley's, overworld_scity.gd Saltcote's; docs/CITIES.md).
static var _city_scripts := [null, null]
static func _city(toffley: bool) -> GDScript:
	var i := int(toffley)
	if _city_scripts[i] == null and east() and _east == 1:
		_city_scripts[i] = load("res://scripts/overworld_tcity.gd" if toffley else "res://scripts/overworld_scity.gd")
	return _city_scripts[i]


## Hawton's Tup Mart and Howarth's Inkpen Yard (overworld_hcity.gd), loaded when a chunk near one is first built.
static var _hcity_script: GDScript
static func _hcity() -> GDScript:
	if _hcity_script == null and east() and _east == 1:
		_hcity_script = load("res://scripts/overworld_hcity.gd")
	return _hcity_script


## Which city's quarter `p` is in or beside: 1 Toffley's, 0 Saltcote's, 2 a south village's, -1 none.
static func _pad(p: Vector2) -> int:
	for i in Land.PADS.size():
		if p.distance_to(Land.PADS[i][0]) < float(Land.PADS[i][1]) + 6.0:
			return int(i < 2 or i == 4)
	for pad: Array in Land.SOUTH_PADS:
		if p.distance_to(pad[0]) < float(pad[1]) + 5.0:
			return 2
	return -1


static var _strid_script: GDScript
static var _brim_script: GDScript
static var _cove_script: GDScript


## Malhollow's cliffs, gorge and people (overworld_cove.gd), loaded when a chunk of that corner is first built.
static func _cove() -> GDScript:
	if _cove_script == null and east() and _east == 1:
		_cove_script = load("res://scripts/overworld_cove.gd")
	return _cove_script


## Where the east land's three stand (overworld_high.gd `WHO`: the Cow, Brimstone's Idol, the limestone over Gordle Scar).
const HIGH_EAST := [Vector2(399.2, 152.0), Vector2(555.5, -23.0), Vector2(556.5, -186.0)]
## Whether a chunk with this middle is near one of the six high places or those three, where overworld_high.gd (the
## land's pack) has someone to stand at the top.
static func _tops(centre: Vector2) -> bool:
	for id: String in Land.HEIGHTS:
		if centre.distance_to(Land.HEIGHTS[id][0]) < 31.0 + Land.CHUNK:
			return true
	for at: Vector2 in HIGH_EAST:
		if centre.distance_to(at) < Land.CHUNK:
			return true
	return false


## Hawton, the cairns and Batty Arches (overworld_nab.gd), loaded when a chunk of that land is first built.
static var _nab_script: GDScript
static func _nab() -> GDScript:
	if _nab_script == null and east() and _east == 1:
		_nab_script = load("res://scripts/overworld_nab.gd")
	return _nab_script


## Howarth's street, the moor's lanterns and Top Withens (overworld_edge.gd), loaded when a chunk of that land is first built.
static var _edge_script: GDScript
static func _edge() -> GDScript:
	if _edge_script == null and east() and _east == 1:
		_edge_script = load("res://scripts/overworld_edge.gd")
	return _edge_script


## Brimstone Rocks' towers, camp and springs (overworld_brim.gd), loaded when a chunk of that land is first built.
static func _brim() -> GDScript:
	if _brim_script == null and east() and _east == 1:
		_brim_script = load("res://scripts/overworld_brim.gd")
	return _brim_script


## The Strid Woods' buildings and rocks (overworld_strid.gd), loaded when a chunk of that corner is first built.
static func _strid() -> GDScript:
	if _strid_script == null and east() and _east == 1:
		_strid_script = load("res://scripts/overworld_strid.gd")
	return _strid_script


static func _toff() -> GDScript:
	if _toff_script == null:
		_toff_script = load("res://scripts/overworld_toff.gd")
	return _toff_script


## One row of the five by five grid of scatter cells. Rows must run in order: they share
## one random sequence, which is what makes the land the same on every device.
func _step_row(cz: int) -> void:
	var k: Vector2i = _job.k
	var origin: Vector2 = _job.origin
	var chunk: Dictionary = _job.chunk
	var multi: Dictionary = _job.multi
	var rng: RandomNumberGenerator = _job.rng
	var cells := 5
	var cs := Land.CHUNK / cells
	for cx in cells:
		var p := origin + Vector2((cx + rng.randf_range(0.15, 0.85)) * cs, (cz + rng.randf_range(0.15, 0.85)) * cs)
		var roll := rng.randf()
		var spin := rng.randf() * TAU
		var size := rng.randf_range(0.8, 1.3)
		var eid := "%d_%d_%d" % [k.x, k.y, cz * cells + cx]
		if not Land.in_bounds(p.x, p.y):
			continue
		var b := Land.biome(p.x, p.y)
		if b == "village" or b == "spa" or Land.road_dist(p.x, p.y) < 3.6 or Land.on_bridge(p.x, p.y) or p.distance_to(Land.WHARF) < 13.5:
			continue
		if absf(p.distance_to(Land.VILLAGE) - Land.WALL_R) < 2.5 or absf(p.x - Land.LOCK_X) < 8.0 and absf(p.y - 72.0) < 9.0:
			continue
		if p.distance_to(Land.DELF) < Land.DELF_R or p.distance_to(Land.CANOPY) < Land.CANOPY_R or p.distance_to(Land.CROWN) < Land.CROWN_R or p.distance_to(Land.MIRE) < Land.MIRE_R or p.distance_to(Land.CINDER) < Land.CINDER_R or p.distance_to(Land.PROVE) < Land.PROVE_R or Land.BUTTS.has_point(p):
			continue
		if p.x > Land.EAST_X and not _is_open(_strid() if p.y < Land.EAST_Z else _toff() if TOFF_AT.any(func(r: Rect2) -> bool: return r.has_point(p)) else null, p):
			continue
		if p.distance_to(Land.SALT) < Land.SALT_R + 14.0 and not _is_open(_salt(), p):
			continue
		if p.x > Land.EAST_X and _pad(p) >= 0:
			continue  # a city quarter plants its own
		if p.x > Land.BRIM_X - 8.0 and not _is_open(_brim(), p):
			continue
		if p.x > Land.EAST_X and p.y > Land.Z_MAX - 10.0 and not _is_open(_edge(), p):
			continue
		if p.x > Land.EDGE_X - 4.0 and p.y > Land.Z_MAX - 10.0 and not _is_open(_nab(), p):
			continue
		if p.x > Land.STRID_X - 8.0 and p.y < Land.EAST_Z and not _is_open(_cove(), p):
			continue
		if p.distance_to(Land.TOWER) < 26.0 or p.distance_to(Land.TOWER_GATE) < 12.0:
			continue
		var crowded := false
		for pl in Land.PLACES:
			if p.distance_to(pl.pos) < float(pl.r) + 2.0:
				crowded = true
		if crowded:
			continue

		var bank := minf(Land.water_dist(p.x, p.y) - 5.0, Land.lake_dist(p.x, p.y) - Land.LAKE_R + 3.0)
		if bank < 0.0:
			continue
		if bank < 4.0:
			if roll < 0.3:
				_add_fishing(chunk, eid, p)
			elif roll < 0.6:
				_scatter(multi, "reed", "reed", Color(0.4, 0.5, 0.25), p, spin, size)
			continue
		var acc := 0.0
		var kind := ""
		for row in TABLES[b]:
			acc += float(row[1])
			if roll < acc:
				kind = row[0]
				_place(chunk, multi, row[0], b, eid, p, spin, size, rng)
				break
		if Kit.dressed():
			Kit.dress().accent(_job, b, kind, p, spin, size)


## Turn what the scatter collected into one MultiMesh per kind of thing.
func _step_batch() -> void:
	var root: Node3D = _job.root
	for i in STANDING.size():
		var s: Array = STANDING[i]
		if Rect2(_job.origin, Vector2(Land.CHUNK, Land.CHUNK)).has_point(Vector2(s[1], s[2])) and Run.respawn_due("stand%d" % i):
			var f: Dictionary = Land.FOES[s[0]]
			var pos := Vector3(s[1], Land.walk_height(s[1], s[2]), s[2])
			_job.chunk.ents.append({"id": "stand%d" % i, "type": "foe", "kind": "wild", "wild": s[0], "biome": Land.biome(s[1], s[2]), "pos": pos, "home": pos,
				"label": "%s  Lv %d" % [f.name, f.level], "height": 2.2 * float(f.scale), "node": null})
	if Kit.dressed():
		load("res://land/regions.gd").build(ow, _job)
		Kit.dress().finish(_job)
		Kit.spots().wayside(self, _job)
		Kit.heal().finish(_job)
	var multi: Dictionary = _job.multi
	# The phone tier (quality.gd `clutter_m`): the scatter (trees, rocks, bushes) of a chunk whose centre is further than
	# this from the camera is not drawn; houses, walls and places stay, so the skyline keeps its shape. The batch is placed
	# at the chunk's centre so the distance is measured from there. 0: always drawn (the desktop tier).
	var clutter := float(Run.Quality.value(Run.quality_level(), "clutter_m", 0.0))
	var centre := Vector3(_job.origin.x + Land.CHUNK * 0.5, 0.0, _job.origin.y + Land.CHUNK * 0.5)
	for key in multi:
		var data: Array = multi[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var tk: String = data[3]
		mm.mesh = TexKit.tree_cards_mesh() if tk == "cards" else Kit.mesh(String(key).get_slice("|", 0))
		mm.instance_count = data[0].size()
		var shift := centre if clutter > 0.0 else Vector3.ZERO
		for i in data[0].size():
			mm.set_instance_transform(i, (data[0][i] as Transform3D).translated(-shift))
			mm.set_instance_color(i, data[1][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if clutter > 0.0:
			mmi.position = shift
			mmi.visibility_range_end = clutter
		mmi.material_override = Kit.near_mat(mm.mesh, data[2])
		mmi.material_overlay = Kit.tree_hull(mm.mesh)
		if tk != "":
			var tm: Material = TexKit.tree_cards_mat() if tk == "cards" else TexKit.tree_mat(tk)
			if tm != null:
				mmi.material_override = tm
				if tk == "cards":
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_job.chunk.trees.append({"node": mmi, "kind": tk, "flat": data[2]})
		elif Kit.dressed():
			load("res://land/regions.gd").slight(mmi)
		root.add_child(mmi)
	for gk in _job.parts:
		var g: Dictionary = _job.parts[gk]
		var pm := MultiMesh.new()
		pm.transform_format = MultiMesh.TRANSFORM_3D
		pm.mesh = g.mesh
		pm.instance_count = (g.xf as Array).size()
		g.mm = pm
		_fill(g)
		var pmi := MultiMeshInstance3D.new()
		pmi.multimesh = pm
		pmi.material_override = Kit.near_mat(g.mesh, g.mat)
		pmi.material_overlay = Kit.tree_hull(g.mesh)
		if not g.shadow:
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g.tree != "":
			_job.chunk.trees.append({"node": pmi, "kind": g.tree, "flat": Kit.baked_mat()})
		elif Kit.dressed():
			load("res://land/regions.gd").slight(pmi)
		root.add_child(pmi)


## Lane O1: the meshes of gatherable nodes, fishing spots, houses and the stones of places are not a MeshInstance3D each
## but instances of one MultiMesh per chunk for each mesh, material and shadow setting (made in STEP_BATCH; the scatter's
## own batches are above). `xf` is the world transform a MeshInstance3D would have had. Returns a handle for show_parts (and show_node).
## tree_kind: a gatherable tree's TexKit kind while it wears the textured material (its batch then follows the quality level).
func _inst(m: Mesh, mat: Material, xf: Transform3D, shadow := true, tree_kind := "") -> Array:
	var parts: Dictionary = _job.parts
	var gk := "%d|%d|%d|%s" % [m.get_instance_id(), mat.get_instance_id() if mat != null else 0, int(shadow), tree_kind]
	if not parts.has(gk):
		parts[gk] = {"mesh": m, "mat": mat, "shadow": shadow, "tree": tree_kind, "xf": [], "on": [], "mm": null}
	var g: Dictionary = parts[gk]
	g.xf.append(xf)
	g.on.append(true)
	return [g, g.xf.size() - 1]


## The transform a MeshInstance3D under `parent_xf` gets from Kit._part(parent, m, pos, mat, rot, scl).
static func part_xf(parent_xf: Transform3D, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	var rad := Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))
	return parent_xf * Transform3D(Basis.from_euler(rad) * Basis.from_scale(scl), pos)


## Show or hide instances made by _inst. Shown instances are packed at the front and only they are drawn
## (visible_instance_count), so a hidden one costs nothing, as a hidden MeshInstance3D did.
static func show_parts(handles: Array, on: bool) -> void:
	for h in handles:
		(h[0].on as Array)[h[1]] = on
	for h in handles:
		_fill(h[0])


static func _fill(g: Dictionary) -> void:
	var mm: MultiMesh = g.mm
	if mm == null:
		return
	var xf: Array = g.xf
	var on: Array = g.on
	var at := 0
	for i in xf.size():
		if on[i]:
			mm.set_instance_transform(at, xf[i])
			at += 1
	var shown := at
	for i in xf.size():
		if not on[i]:
			mm.set_instance_transform(at, xf[i])
			at += 1
	mm.visible_instance_count = shown


## A gatherable node full (its plant, tree, rock or ripples) or spent (stump, bare rock, nothing).
static func show_node(e: Dictionary, full: bool) -> void:
	show_parts(e.get("show", []), full)
	show_parts(e.get("spent", []), not full)


## tree_kind (TexKit.TREE_KINDS, or "cards"): the shared textured material this kind of tree takes at Full quality; its own batch then.
func _scatter(multi: Dictionary, mesh_key: String, mat_key: String, tint: Color, p: Vector2, spin: float, size: float, squash := 1.0, tree_kind := "") -> void:
	var tk := tree_kind if (tree_kind != "" and _trees_textured() and (tree_kind != "cards" or TexKit.cards_ready())) else ""
	if tree_kind == "cards" and tk == "":
		return  # cards exist only where the textured trees do (debug --cards at Safe builds none)
	var key := mesh_key + "|" + mat_key + ("|" + tk if tk != "" else "")
	if not multi.has(key):
		multi[key] = [[], [], Kit.mat("mm_" + mat_key, Color.WHITE, 0.9, 0.0, true), tk]
	var basis := Basis(Vector3.UP, spin).scaled(Vector3(size, size * squash, size))
	multi[key][0].append(Transform3D(basis, Vector3(p.x, Land.height(p.x, p.y) - 0.05, p.y)))
	var col := Look.tint(tint, {"bark": "bark", "leaf": "leaf", "reed": "leaf", "stone": "stone"}.get(mat_key, "prop"), false, Land.biome(p.x, p.y)) if Look.on() else tint
	multi[key][1].append(col.lerp(Mats.CEL_LEAF, Kit.LEAF_LIFT) if mat_key == "leaf" and Kit.dressed() else col)


## Which of a kind's `n` shapes stands at `p` in the cel look on the desktop tier (`first`, then "1", "2": overworld_dress.gd
## TREES, ROCKS), picked by place, not by the roll. Each shape is a batch of its own, and its ink line.
func _variant(p: Vector2, n: int, first := "") -> String:
	var i := int(fposmod(sin(p.x * 41.17 + p.y * 17.93) * 9731.7, 1.0) * n) if Kit.dressed() else 0
	return str(i) if i > 0 else first


func _place(chunk: Dictionary, multi: Dictionary, kind: String, b: String, eid: String, p: Vector2, spin: float, size: float, rng: RandomNumberGenerator) -> void:
	var pos := Vector3(p.x, Land.height(p.x, p.y), p.y)
	if kind in ["tree", "dead", "rock"] and Kit.dressed() and Kit.spots().taken(p):
		# The rolls it would have made, so that what the chunk places next is the same on every tier.
		for i in {"tree": 0 if Land.tree_at(p.x, p.y) == "pine" else 1, "dead": 0, "rock": 2}[kind]:
			rng.randf()
		return
	match kind:
		"tree":
			var pine := Land.tree_at(p.x, p.y) == "pine"
			var leaf := Color(0.12, 0.28, 0.16) if pine else Color(0.2, 0.42, 0.16).lerp(Color(0.34, 0.45, 0.14), rng.randf())
			if Kit.dressed():
				# The cel look, desktop tier: trunk and crown are one mesh, so one batch (and one ink line) for each shape of tree.
				var tree := ("pine" if pine else "oak") + _variant(p, 2 if pine else 3, "0")
				if not Kit.heal().takes(chunk, tree, leaf, p, spin, size):
					_scatter(multi, tree, "leaf", leaf, p, spin, size)
				chunk.obstacles.append(Vector3(p.x, p.y, 0.55 * size))
				return
			_scatter(multi, "trunk", "bark", Color(0.3, 0.2, 0.12), p, spin, size, 1.0, "bark_pine" if pine else "bark_dec")
			_scatter(multi, "pine" if pine else "oak", "leaf", leaf, p, spin, size, 1.0, "leaf_pine" if pine else "leaf_broad")
			# Cutout cards on broadleaf trees only (never conifers, dead or burnt trees): the ragged edge.
			if not pine and _cards_on:
				_scatter(multi, "cards", "leaf", leaf, p, spin, size, 1.0, "cards")
			chunk.obstacles.append(Vector3(p.x, p.y, 0.55 * size))
		"dead":
			# BOOOKINESS: a third of the dead trees live again per level (picked by place, not by the roll, so the rest stays put).
			if b in Land.HEAL and fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0) < Land.heal(b):
				if Kit.dressed():
					_scatter(multi, "oak" + _variant(p, 3, "0"), "leaf", Color(0.26, 0.42, 0.16), p, spin, size)
				else:
					_scatter(multi, "trunk", "bark", Color(0.3, 0.2, 0.12), p, spin, size, 1.0, "bark_dec")
					_scatter(multi, "oak", "leaf", Color(0.26, 0.42, 0.16), p, spin, size, 1.0, "leaf_broad")
				chunk.obstacles.append(Vector3(p.x, p.y, 0.5 * size))
				return
			var shape := _variant(p, 3)
			if Kit.dressed() and shape != "1":
				_scatter(multi, "dead" + shape, "leaf", Color(0.2, 0.34, 0.22), p, spin, size)  # two in three are twisted pines there
			else:
				_scatter(multi, "dead" + shape, "bark", Color(0.16, 0.13, 0.12) if b != "marsh" else Color(0.25, 0.24, 0.18), p, spin, size, 1.0, "bark_dec")
			chunk.obstacles.append(Vector3(p.x, p.y, 0.5 * size))
		"rock":
			var tint := Color(0.22, 0.19, 0.19) if b in ["ashlands", "ruins"] else Color(0.45, 0.43, 0.4)
			# Slabs of gritstone in the Delf and its like; round mossy boulders elsewhere.
			var shape := "rock" + _variant(p, 3) if b in ["quarry", "moor"] or not Kit.dressed() else "wild_rock_" + _variant(p, 3, "3")
			tint = tint.darkened(rng.randf() * 0.2)
			var sc := size * (1.0 if shape == "wild_rock_3" else 1.3)
			var squash := rng.randf_range(0.7, 1.6)
			_scatter(multi, shape, "stone", tint, p, spin, sc, squash)
			chunk.solids.append(Solids.boulder(p.x, p.y, (1.8 if shape == "wild_rock_3" else 1.2) * size, pos.y - 0.05, (1.9 if shape == "rock1" else 1.25) * sc * squash))
		"reed" when Kit.dressed():
			_inst(Kit.spots().drawn_mesh("wild_reeds"), null, Transform3D(Basis(Vector3.UP, spin).scaled(Vector3.ONE * size), pos), false)
		"reed":
			for i in 4:
				_scatter(multi, "reed", "reed", Color(0.36, 0.44, 0.22), p + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5)), spin, size)
		"wall":
			_scatter(multi, "wall", "stone", Color(0.38, 0.37, 0.36).darkened(rng.randf() * 0.25), p, spin, 1.0, rng.randf_range(0.5, 1.5))
			chunk.obstacles.append(Vector3(p.x, p.y, 1.5))
		"tnode":
			_add_node(chunk, eid, Land.tree_at(p.x, p.y), pos, size)
		"rnode":
			_add_node(chunk, eid, Land.rock_at(p.x, p.y), pos, size)
		"herb":
			_add_node(chunk, eid, Land.herb_at(p.x, p.y), pos, size)
		"foe":
			if Land.BIOMES[b].foe == "":
				return

			if int(Land.FOES[Land.BIOMES[b].foe].level) >= 4 and rng.randf() < 0.3 and Run.respawn_due(eid + "b"):
				var w2 := Land.foe_for(b, rng.randf())
				var f2: Dictionary = Land.FOES[w2]
				var p2 := pos + Vector3(4.0, 0, 1.5)
				p2.y = Land.walk_height(p2.x, p2.z)
				if not Land.is_water(p2.x, p2.z):
					chunk.ents.append({"id": eid + "b", "type": "foe", "kind": "wild", "wild": w2, "biome": b, "pos": p2, "home": p2,
						"label": "%s  Lv %d" % [f2.name, f2.level], "height": 2.2 * float(f2.scale), "node": null})
			var wild := Land.foe_for(b, rng.randf())
			if not Run.respawn_due(eid):
				return
			var f: Dictionary = Land.FOES[wild]
			chunk.ents.append({"id": eid, "type": "foe", "kind": "wild", "wild": wild, "biome": b, "pos": pos, "home": pos,
				"label": "%s  Lv %d" % [f.name, f.level], "height": 2.2 * float(f.scale), "node": null})
			_add_party(chunk, eid, wild, b, pos)
		"beast":
			if not Run.respawn_due(eid):
				return
			var bkind: String = Land.BIOMES[b].get("beast", "deer")
			var bn := _build_beast(bkind)
			bn.position = pos
			chunk.root.add_child(bn)
			chunk.ents.append({"id": eid, "type": "beast", "beast": bkind, "pos": pos, "home": pos, "label": bkind.capitalize(), "height": 1.9,
				"node": bn, "goal": pos, "wait": rng.randf_range(1.0, 5.0), "flee": 0.0})
		"chest":
			if Run.data.ow_opened.has(eid):
				return
			add_chest(chunk, eid, pos, spin, 60 + rng.randi_range(0, 140))


## A chest at pos. mats: what it holds besides the garlic and the cinder, {id: count}.
## `agility`: Agility XP for reaching it, for a cache on a high place.
func add_chest(chunk: Dictionary, eid: String, pos: Vector3, spin: float, gold: int, mats := {}, agility := 0) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = spin
	chunk.root.add_child(n)
	if Kit.dressed():
		Kit.spots().add(n, [["chest", Transform3D.IDENTITY]])
	else:
		var box := BoxMesh.new()
		box.size = Vector3(1.1, 0.7, 0.7)
		Kit._part(n, box, Vector3(0, 0.35, 0), Kit.mat("wood", Color(0.34, 0.22, 0.12)))
		var band := BoxMesh.new()
		band.size = Vector3(0.14, 0.76, 0.76)
		Kit._part(n, band, Vector3(0, 0.36, 0), Kit.mat("goldtrim", Color(0.9, 0.7, 0.3), 0.3))
	chunk.ents.append({"id": eid, "type": "chest", "pos": pos, "label": "Old chest", "height": 1.5, "node": n, "gold": gold, "mats": mats, "agility": agility})
	chunk.obstacles.append(Vector3(pos.x, pos.z, 0.7))


func _add_node(chunk: Dictionary, eid: String, node_id: String, pos: Vector3, size: float) -> void:
	var def: Dictionary = Land.NODES[node_id]
	var n := Node3D.new()
	n.position = pos
	chunk.root.add_child(n)
	var at := Transform3D(Basis.IDENTITY, pos)
	var full: Array = []
	var empty: Array = []
	var radius := 0.6
	match def.skill:
		"woodcutting":
			var bark := Kit.mat("bark_solo", Color(0.3, 0.2, 0.12))
			if node_id == "ashwood":
				full.append(_inst(Kit.mesh("dead"), Kit.mat("ashbark", Color(0.2, 0.12, 0.1)), part_xf(at, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * size * 1.2)))
				full.append(_inst(Kit.mesh("ore"), Kit.mat("ashglow", Color(1.0, 0.4, 0.1), 0.5, 3.0), part_xf(at, Vector3(0, 2.2 * size, 0), Vector3.ZERO, Vector3(2, 3, 2))))
			else:
				# Trunk and crown are one mesh (one draw instead of two).
				var tk := "node_pine" if node_id == "pine" else "node_oak"
				var tm: Material = TexKit.tree_mat(tk) if _trees_textured() else null
				full.append(_inst(Kit.mesh(tk), tm if tm != null else Kit.baked_mat(), part_xf(at, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * size), true, tk if tm != null else ""))
			empty.append(_inst(Kit.spots().drawn_mesh("wild_stump"), null, at) if Kit.dressed() else _inst(Kit.mesh("stump"), bark, at))
		"mining":
			radius = 1.1
			# Rock and ore crystals are one mesh with two surfaces (two draws instead of six).
			full.append(_inst(Kit.mesh("node_" + node_id), null, at))
			empty.append(_inst(Kit.mesh("rock"), Kit.mat("stone_solo", Color(0.4, 0.38, 0.36)), part_xf(at, Vector3.ZERO, Vector3.ZERO, Vector3(1.1, 1.2, 1.1))))
		"foraging":
			radius = 0.0
			var hc: Color = {"marigold": Color(1.0, 0.8, 0.15), "bogroot": Color(0.6, 0.35, 0.8), "ashbloom": Color(1.0, 0.45, 0.15)} [node_id]
			var hm := Kit.mat("herb_" + node_id, hc, 0.6, 2.5 if node_id == "ashbloom" else 0.4)
			# Three sprigs in one mesh. Too small to cast a shadow anyone would see.
			full.append(_inst(Kit.mesh("node_herb"), hm, at, false))
	var e := {"id": eid, "type": "node", "node_id": node_id, "pos": pos, "label": def.label, "height": 1.2 if def.skill == "foraging" else 3.2,
		"node": n, "show": full, "spent": empty, "charges": int(def.charges), "depleted": false}
	if not Run.respawn_due(eid):
		e.depleted = true
	show_node(e, not e.depleted)
	chunk.ents.append(e)
	if radius > 0.0:
		chunk.obstacles.append(Vector3(pos.x, pos.z, radius))


func _build_beast(kind: String) -> Node3D:
	var n := Node3D.new()
	Kit._part(n, Kit.mesh("beast_" + kind), Vector3.ZERO, null)
	return n


func _add_fishing(chunk: Dictionary, eid: String, p: Vector2) -> void:
	var to_water := Vector2(Land.river_x(p.y) - p.x, 0).normalized()
	var reach := 5.0
	var cd := Land.canal_dist(p.x, p.y)
	if cd * Land.CANAL_K < Land.river_dist(p.x, p.y):
		to_water = (Land.canal_point(p) - p).normalized()
		reach = minf(5.0, cd)
	if Land.lake_dist(p.x, p.y) < Land.LAKE_R + 10.0:
		to_water = (Land.LAKE - p).normalized()
		reach = 5.0
	if Land.wharr_dist(p.x, p.y) < 12.0:
		to_water = (Land.wharr_point(p) - p).normalized()
	var spot := p + to_water * reach
	var n := Node3D.new()
	n.position = Vector3(spot.x, Land.WATER_Y + 0.05, spot.y)
	chunk.root.add_child(n)
	var rm := Kit.mat("ripple", Color(0.75, 0.9, 1.0), 0.3, 1.2)
	var ripples: Array = [_inst(Kit.mesh("ripple"), rm, n.transform), _inst(Kit.mesh("ripple"), rm, part_xf(n.transform, Vector3.ZERO, Vector3.ZERO, Vector3(1.8, 1, 1.8)))]
	var node_id := Land.fish_at(p.x, p.y)
	var pos := Vector3(p.x, Land.walk_height(p.x, p.y), p.y)
	var e := {"id": eid, "type": "node", "node_id": node_id, "pos": pos, "label": Land.NODES[node_id].label, "height": 1.6,
		"node": n, "show": ripples, "spent": [], "charges": int(Land.NODES[node_id].charges), "depleted": false}
	if not Run.respawn_due(eid):
		e.depleted = true
	show_node(e, not e.depleted)
	chunk.ents.append(e)


## What stands less than this over the hero's feet is below the camera's line (it rides 3.3 up).
const CAM_OVER := 2.6
## How far a roof reaches past the walls, and room for the lens.
const EAVES := 0.7


## How far along clear_line last met a wall somebody built, when asked with the eaves.
var camp_wall := 1.0


## How far along the line from the hero to the camera (0 to 1) it runs before a building (an obstacle of 2 m or more:
## houses, terraces, the keep, the church) or the town wall outside its gates: the camera stops in front of it instead of
## inside it. 1 when nothing is in the way. eaves: how far past its walls a roof counts; 0 also leaves out
## what the player built, which gives way to the camera by itself.
func clear_line(from: Vector3, to: Vector3, eaves := EAVES) -> float:
	var d := Vector2(to.x - from.x, to.z - from.z)
	var l2 := d.length_squared()
	var o2 := Vector2(from.x, from.z)
	var best: float = 1.0 if ow.build == null or eaves <= 0.0 else ow.build.sight(o2, Vector2(to.x, to.z), from.y + 2.0)
	var camp := best
	if eaves > 0.0:
		camp_wall = best
	# A clan's camp is small, so its walls may bring the camera nearer than the town's do.
	var least := 0.3 if best >= 1.0 else 0.14
	if l2 < 0.01:
		return 1.0 if best >= 1.0 else maxf(best - 0.06, least)
	# Round obstacles only in the towns and at the wharf: elsewhere they are trees, which thin out before the lens.
	var town: bool = o2.distance_to(Land.VILLAGE) < Land.WALL_R + 12.0 or o2.distance_to(Land.WHARF) < 20.0 or o2.distance_to(Land.SPA) < Land.SPA_R + 8.0
	var span := sqrt(l2) + EAVES
	# The town wall: the camera stays on the hero's side of it.
	var oc := Vector2(from.x, from.z) - Land.VILLAGE
	var inside := oc.length() < Land.WALL_R
	var rr := Land.WALL_R + (-1.3 if inside else 1.3)
	var qb := oc.dot(d)
	var disc := qb * qb - l2 * (oc.length_squared() - rr * rr)
	if disc > 0.0 and Land.height(from.x, from.z) + Land.WALL_TOP > from.y + CAM_OVER:
		var tw := (-qb + (sqrt(disc) if inside else -sqrt(disc))) / l2
		var at := oc + d * tw
		var gate := false
		for g in Land.GATES:
			gate = gate or absf(angle_difference(atan2(at.y, at.x), float(g))) < Land.GATE_HALF * 0.8
		if (oc.length() > rr) == inside and qb * (1.0 if inside else -1.0) > 0.0:
			tw = 0.0  # the hero stands against it, nearer than the camera may come
			at = oc
			least = 0.1
			for g in Land.GATES:
				gate = gate or absf(angle_difference(atan2(at.y, at.x), float(g))) < Land.GATE_HALF * 0.8
		if tw >= 0.0 and tw < best and not gate:
			best = tw
	var c := _chunk_of(from)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var ch: Variant = ow._chunks.get(c + Vector2i(dx, dz))
			if ch == null:
				continue
			for o in ch.obstacles if town else []:
				if float(o.z) < 2.0:
					continue
				var to_o := Vector2(o.x - from.x, o.y - from.z)
				var t := to_o.dot(d) / l2
				var h2: float = float(o.z) * float(o.z) - (to_o - d * t).length_squared()
				if h2 > 0.0:
					var t0 := t - sqrt(h2 / l2)
					if t0 > 0.0 and t0 < best:
						best = t0
			for s in ch.solids:
				if s[7] + s[8] > from.y + CAM_OVER and absf(from.x - s[0]) < s[9] + span and absf(from.z - s[1]) < s[9] + span:
					var wall: float = Solids.enter(s, o2, Vector2(to.x, to.z))
					best = minf(best, wall)
					if wall < 0.3:
						least = minf(least, 0.12)  # the hero's back is to a house: close behind them rather than in it
					if s[8] > 0.0 and eaves > 0.0:
						# A roof reaches past its walls: the camera stopped, or stood beside the house, with its eaves across the view.
						best = minf(best, Solids.enter(s, o2, Vector2(to.x, to.z), eaves))
	# The trade signs over the three counters hang as high as the line runs.
	for at_ in _signs():
		var to_s: Vector2 = at_ - o2
		var ts := to_s.dot(d) / l2
		var hs := 0.6 - (to_s - d * ts).length_squared()
		if hs > 0.0:
			var t1 := ts - sqrt(hs / l2)
			if t1 > 0.0 and t1 < best:
				best = t1
	if best == camp and best < 0.2:
		return maxf(best - 0.025, 0.06)  # the hero's back is to a camp's wall: before it, not in it
	return 1.0 if best >= 1.0 else maxf(best - 0.06, least)


## Where the signs of the smith, the trader and the Tally Post hang (overworld_dress.gd _counter), seen from above.
static var _sign_at: Array = []
static func _signs() -> Array:
	if _sign_at.is_empty():
		for pl in Land.PLACES:
			if pl.type in ["smith", "task", "store"]:
				var toward: Vector2 = (Land.VILLAGE - pl.pos).normalized()
				var hang := Basis(Vector3.UP, atan2(-toward.x, -toward.y)) * Vector3(1.95, 0, 0.35)
				_sign_at.append(pl.pos + toward * 1.2 + Vector2(hang.x, hang.z))
	return _sign_at


## Every solid shape within `far` of p, for a fight's place (duel_stage.gd _clearing).
func solids_round(p: Vector3, far: float) -> Array:
	var out: Array = []
	for k in ow._chunks:
		for s in ow._chunks[k].solids:
			if Vector2(p.x - s[0], p.z - s[1]).length() < far + s[9]:
				out.append(s)
	return out


## Whether one of `solids` or the town wall stands before `to` for a fight's camera at `from` (or holds the camera): what
## rises over a fighter's knees, and is not a roof high over the line.
func hides(solids: Array, from: Vector3, to: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var foot := Land.walk_height(to.x, to.z)
	for s in solids:
		if s[7] + s[8] > foot + 0.9 and s[6] < foot + 2.2 and (Solids.enter(s, a, b, 0.2) <= 1.0 or Solids.top_at(s, a.x, a.y) != -INF):
			return true
	if absf(a.distance_to(Land.VILLAGE) - Land.WALL_R) < 10.0:
		for i in 9:
			var p := a.lerp(b, i / 8.0)
			if Land.wall_hit(p.x, p.y):
				return true
	return false


## The lowest edge of a roof over (x, z), its overhang counted, or INF: the camera beside a house stays below it.
func eave_over(x: float, z: float) -> float:
	var best := INF
	for s in _solids_near(Vector3(x, 0, z)):
		if s[8] > 0.0 and s[7] < best:
			var dx: float = x - s[0]
			var dz: float = z - s[1]
			if absf(dx * s[2] - dz * s[3]) < s[4] + EAVES and absf(dx * s[3] + dz * s[2]) < s[5] + EAVES:
				best = s[7]
	return best


## Whether a body may not be at p. min_r: round obstacles smaller than this radius are ignored (a jump passes over them;
## overworld_hero.gd). feet: how high the body is, for what it stands on or passes over (solids.gd); left out, it stands on
## the ground at p. over_water: water does not stop it (a body in the air).
func _blocked(p: Vector3, min_r := 0.0, feet := NAN, over_water := false) -> bool:
	if not Land.in_bounds(p.x, p.z):
		return true
	# Water stops a body on foot, unless a stone in it is under its feet (the Wharr's stepping stones).
	if not over_water and Land.is_water(p.x, p.z) and (is_nan(feet) or top_under(p.x, p.z, feet) == -INF):
		return true
	if Land.wall_hit(p.x, p.z) and (is_nan(feet) or Land.height(p.x, p.z) + Land.WALL_TOP > feet + Solids.STEP):
		return true
	if Vector2(p.x, p.z).distance_to(Land.TOWER) < 20.0:  # as far as the light in its gate, which only ENTER goes through
		return true
	for s in _solids_near(p):
		if Solids.top_at(s, p.x, p.z) == -INF:
			continue
		if is_nan(feet):
			feet = ow.walk_y(p.x, p.z)
		if Solids.stops(s, p.x, p.z, feet):
			return true
	var c := _chunk_of(p)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var ch: Variant = ow._chunks.get(c + Vector2i(dx, dz))
			if ch == null:
				continue
			for o in ch.obstacles:
				if float(o.z) >= min_r and Vector2(p.x - o.x, p.z - o.y).length() < float(o.z) + 0.35:
					return true
	return false


## The solids that may reach p: those of the chunks round it whose square holds p, and the homestead's.
func _solids_near(p: Vector3) -> Array:
	var out: Array = []
	var c := _chunk_of(p)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var ch: Variant = ow._chunks.get(c + Vector2i(dx, dz))
			if ch == null:
				continue
			for s in ch.solids:
				if absf(p.x - s[0]) <= s[9] and absf(p.z - s[1]) <= s[9]:
					out.append(s)
	if ow.build != null:
		out.append_array(ow.build.solids_near(p.x, p.z))
	if ow.play != null:
		out.append_array(ow.play.solids_near(p.x, p.z))
	return out


## The step v from p slid along the building or rock that stops it (overworld_hero.gd _try_move); zero when none does.
func slide(p: Vector3, v: Vector3, feet: float) -> Vector3:
	for s in _solids_near(p + v):
		if Solids.stops(s, p.x + v.x, p.z + v.z, feet) and not Solids.stops(s, p.x, p.z, feet):
			return Solids.along(s, p.x, p.z, v)
	# Something round (a person, the hearth, a trunk) is slipped round, unless it is met square on.
	var c := _chunk_of(p)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for o: Vector3 in ow._chunks.get(c + Vector2i(dx, dz), {}).get("obstacles", []):
				if Vector2(p.x + v.x - o.x, p.z + v.z - o.y).length() < o.z + 0.35:
					return Solids.along([o.x, o.y, 1.0, 0.0, o.z, 0.0], p.x, p.z, v)
	return Vector3.ZERO


## The highest top at (x, z) that a body with its feet at `feet` stands on, or -INF: the town wall, a roof, a rock.
func top_under(x: float, z: float, feet: float) -> float:
	var best := -INF
	if Land.wall_hit(x, z):
		var w := Land.height(x, z) + Land.WALL_TOP
		if w <= feet + Solids.STEP:
			best = w
	for s in _solids_near(Vector3(x, 0, z)):
		var t: float = Solids.top_at(s, x, z)
		if t > best and t <= feet + Solids.STEP:
			best = t
	return best


## The lowest underside at (x, z) over a head whose feet are at `feet` (a roof seen from inside), or INF.
func ceiling(x: float, z: float, feet: float) -> float:
	var best := INF
	for s in _solids_near(Vector3(x, 0, z)):
		if s[6] >= feet + Solids.HEAD - 0.01 and s[6] < best and Solids.top_at(s, x, z) != -INF:
			best = s[6]
	return best


## Whether nothing stands between two bodies on the ground a few units apart.
func open_line(a: Vector3, b: Vector3) -> bool:
	for k in [0.25, 0.5, 0.75]:
		if _blocked(a.lerp(b, k)):
			return false
	return true


## One step of `dist` for a foe at e.pos toward `goal`, round what is in the way: straight on when that is free, else the
## least turn that is. It keeps to the side it chose (e.side) until the way has been straight for STEER_CLEAR units, or it
## would dither at a wall. Where it already stands in something (a foe can be put down in a tree) it walks straight out.
## Returns the direction it went, or zero when it is shut in.
const STEER := [0.4, 0.8, 1.2, 1.6, 2.0, 2.4]
const STEER_LOOK := 0.9
const STEER_CLEAR := 2.0
func steer(e: Dictionary, goal: Vector3, dist: float) -> Vector3:
	var to := Vector3(goal.x - e.pos.x, 0, goal.z - e.pos.z)
	var look := clampf(to.length(), dist, STEER_LOOK)
	if to.length() < 0.01:
		return Vector3.ZERO
	to = to.normalized()
	if not _blocked(e.pos):
		if _way_free(e.pos, to, dist, look):
			e.straight = float(e.get("straight", 0.0)) + dist
			if e.straight > STEER_CLEAR:
				e.side = 0.0
		else:
			e.straight = 0.0
			to = _turn(e, to, dist, look)
	e.pos += to * dist
	return to


func _way_free(p: Vector3, v: Vector3, dist: float, look: float) -> bool:
	return not _blocked(p + v * dist) and not _blocked(p + v * look)


func _turn(e: Dictionary, to: Vector3, dist: float, look: float) -> Vector3:
	var side: float = e.get("side", 0.0)
	if side == 0.0:
		for a: float in STEER:
			for s: float in [1.0, -1.0]:
				var v := to.rotated(Vector3.UP, a * s)
				if _way_free(e.pos, v, dist, look):
					e.side = s
					return v
		return Vector3.ZERO
	for s: float in [side, -side]:
		for a: float in STEER:
			var v := to.rotated(Vector3.UP, a * s)
			if _way_free(e.pos, v, dist, look):
				e.side = s
				return v
	return Vector3.ZERO


## The rest of a land foe's party (groups.json `parties.land`): they stand behind it, near enough to join its fight
## (overworld_duels.gd). Its own dice, from the foe's id: the chunk's go on as they did, so nothing else in it moves.
func _add_party(chunk: Dictionary, eid: String, lead: String, b: String, pos: Vector3) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("party" + eid)
	# The phone tier has no memory for more standing figures (docs/PERF_BUDGET.md): there a party is the foe's neighbours
	# alone, as before; the desktop tier stands the designed party (healers and all) beside it.
	if Run.quality_level() != "full" or Run._handheld():
		return
	var hero := Run.combat_level()
	var with := Land.party_for(b, lead, hero, dice.randf())
	# A hero of 25 and up may meet a sworn party in its place: a named band under a captain, levels above them.
	var luck := dice.randf()
	var sworn := Land.sworn_for(b, lead, hero, luck if not Run.args_ask(["--sworn-at="]) else 0.0)
	var level := EnemyDef.sworn_level(hero)
	if not sworn.is_empty():
		with = sworn.with
		for e in chunk.ents:
			if e.get("id", "") == eid and e.get("type", "") == "foe":
				e["sworn"] = level
				e["party"] = eid
				e.label = "%s  Lv %d" % [Land.FOES[lead].name, maxi(level, int(Land.FOES[lead].level))]
	for i in with.size():
		var id: String = eid + "cd"[i]
		var p := pos + Vector3(-3.6 if i == 0 else 3.4, 0, -2.6 - 0.8 * i)
		if Land.is_water(p.x, p.z) or not Run.respawn_due(id):
			continue
		p.y = Land.walk_height(p.x, p.z)
		var f: Dictionary = Land.FOES[with[i]]
		chunk.ents.append({"id": id, "type": "foe", "kind": "wild", "wild": with[i], "biome": b, "pos": p, "home": p, "party": eid,
			"label": "%s  Lv %d" % [f.name, f.level], "height": 2.2 * float(f.scale), "node": null})
		if not sworn.is_empty():
			var e: Dictionary = chunk.ents[-1]
			e["sworn"] = level
			e.label = "%s  Lv %d" % [f.name, maxi(level, int(f.level))]
			if i == 0:
				e["captain"] = sworn.captain
				e.label = "%s of %s  Lv %d" % [sworn.captain, sworn.band, maxi(level, int(f.level))]
				load("res://land/bands.gd").captain(chunk, e, sworn)

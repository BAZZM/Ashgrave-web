extends Node
## Stage 0 audit bot (docs/audit/MEMORY.md). NEVER part of the game: tools/audit/site.py copies this file over
## scripts/soak_bot.gd in a SCRATCH pack (outside the repo), because Perf attaches soak_bot.gd for any `--soak=...` arg.
## It reads and prints; it changes no game rule. Where it moves the hero, starts a duel or stops time, that is said below.
##
## Args (user args after `--`): --soak=audit  --audit=MODE[,opt...]
##   census          wait until the scene is up, then print "AUDIT census ..." and "AUDIT shadows ..." once, then idle
##   duel_land       stand the hero 7 m from the nearest wild foe, start the duel as the game does (ow.duels._start_duel),
##                   stop time at the foe's first wind-up (Engine.time_scale = 0, as the Golden Shots do), print census/shadows
##   arena           (with --golden=duel-hud) the standalone arena duel, already held at the wind-up: census and shadows
##   duel_tower      the same in the tower (World._start_duel on the first foe that is not a guardian)
##   stutter=SCEN    see _stutter(): scripted play with a per-frame clock, prints "AUDIT frame" lines
## Prints "AUDIT ready MODE" when the state is reached (the harness waits for it).

const SPEED := 1.0

var mode := ""
var opts: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Run.ensure_loaded()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--audit="):
			var parts := a.trim_prefix("--audit=").split(",")
			mode = parts[0]
			opts = parts.slice(1)
	_main.call_deferred()


func _scene() -> Node:
	return get_tree().current_scene


func _land() -> Overworld:
	var sc := _scene()
	return sc as Overworld if sc is Overworld and (sc as Overworld).hero != null else null


func _tower() -> World:
	var sc := _scene()
	return sc as World if sc is World and (sc as World).hero != null and not (sc as World)._leaving else null


func _in_duel() -> bool:
	var sc := _scene()
	if sc == null:
		return false
	var d: Variant = sc.get("duel")
	return d is Duel and is_instance_valid(d)


func _frames_wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(cond: Callable, real_secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(real_secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _mon(m: int) -> int:
	return int(Performance.get_monitor(m))


func _main() -> void:
	if mode == "":
		return
	match mode:
		"census":
			await _until(func(): return _land() != null or _tower() != null, 120.0)
			await _frames_wait(20)
			await _sleep_real(6.0)
			await _report()
			print("AUDIT ready census")
		"duel_land":
			await _duel_land()
		"duel_tower":
			await _duel_tower()
		"arena":
			# The standalone duel (duel.tscn + arena.tscn) held at the foe's wind-up by --golden=duel-hud (time stopped).
			await _until(func(): return _scene() is Duel and Engine.time_scale == 0.0, 120.0)
			await _frames_wait(20)
			await _sleep_real(6.0)
			await _report()
			print("AUDIT ready arena")
		"stutter":
			await _stutter()
	print("AUDIT done ", mode)


func _sleep_real(secs: float) -> void:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _foe_near(ents: Array, from: Vector3, want_kind := "") -> Dictionary:
	var best := {}
	var bd := 1e9
	for e in ents:
		if e.type == "foe" and (want_kind == "" or e.get("kind", "") != want_kind):
			var dist: float = (e.pos as Vector3).distance_to(from)
			if dist < bd:
				bd = dist
				best = e
	return best


func _put(ow: Overworld, p: Vector3) -> void:
	ow.hero_pos = Vector3(p.x, Land.walk_height(p.x, p.z), p.z)
	ow.hero.position = ow.hero_pos
	ow._last_safe = ow.hero_pos
	ow.terrain._update_chunks(true)
	ow.mover.settle_position("audit")
	ow.mover.reset_motion()


func _windup_ready() -> bool:
	var sc := _scene()
	var d: Variant = sc.get("duel") if sc != null else null
	return d is Duel and is_instance_valid(d) and d.started and d.cinematic <= 0.0 and d.e_state == Duel.EState.WINDUP


func _freeze_at_windup() -> bool:
	# The foe's first wind-up, with the intro over: stop game time there (as the Golden Shots do).
	var ok := await _until(_windup_ready, 90.0)
	if ok:
		Engine.time_scale = 0.0
	return ok


func _duel_land() -> void:
	if not await _until(func(): return _land() != null, 120.0):
		print("AUDIT fail no land")
		return
	await _frames_wait(30)
	var ow := _land()
	var e := _foe_near(ow.ents, ow.hero_pos)
	if e.is_empty():
		print("AUDIT fail no foe near the hero")
		return
	_put(ow, (e.pos as Vector3) + Vector3(7, 0, 0))
	await _until(func(): return _land() == null or e.node != null or _in_duel(), 20.0)
	ow = _land()
	if ow == null:
		print("AUDIT fail land gone")
		return
	if not _in_duel() and e.node != null:
		ow.duels._start_duel(e)
	if not await _freeze_at_windup():
		print("AUDIT fail no windup")
		return
	await _frames_wait(20)
	await _sleep_real(6.0)
	await _report()
	print("AUDIT ready duel_land")


func _duel_tower() -> void:
	if not await _until(func(): return _tower() != null, 120.0):
		print("AUDIT fail no tower")
		return
	await _frames_wait(30)
	var t := _tower()
	var e := _foe_near(t.ents, t.hero_pos, "guardian")
	if e.is_empty() or e.node == null:
		print("AUDIT fail no foe in the tower")
		return
	t._start_duel(e)
	if not await _freeze_at_windup():
		print("AUDIT fail no windup")
		return
	await _frames_wait(20)
	await _sleep_real(6.0)
	await _report()
	print("AUDIT ready duel_tower")


## ---- what is in the scene, and what the shadow pass costs ----

func _sample() -> Array:
	await _frames_wait(4)
	var sum := [0.0, 0.0, 0.0, 0.0]
	for i in 6:
		await get_tree().process_frame
		sum[0] += _mon(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sum[1] += _mon(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		sum[2] += _mon(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		sum[3] += _mon(Performance.OBJECT_NODE_COUNT)
	return [sum[0] / 6.0, sum[1] / 6.0, sum[2] / 6.0, sum[3] / 6.0]


func _report() -> void:
	_census()
	var lights: Array = []
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Light3D and (n as Light3D).shadow_enabled:
			lights.append(n)
	var on1: Array = await _sample()
	for l in lights:
		(l as Light3D).shadow_enabled = false
	var off: Array = await _sample()
	for l in lights:
		(l as Light3D).shadow_enabled = true
	var on2: Array = await _sample()
	print("AUDIT shadows lights=%d draw_on=%.0f draw_off=%.0f obj_on=%.0f obj_off=%.0f prim_on=%.0f prim_off=%.0f (on = mean of the samples before and after)" % [
		lights.size(), (on1[0] + on2[0]) * 0.5, off[0], (on1[1] + on2[1]) * 0.5, off[1], (on1[2] + on2[2]) * 0.5, off[2]])


func _mesh_counts(m: Mesh) -> Array:
	var verts := 0
	var idx := 0
	for i in m.get_surface_count():
		if m is ArrayMesh:
			verts += (m as ArrayMesh).surface_get_array_len(i)
			idx += (m as ArrayMesh).surface_get_array_index_len(i)
		else:
			var a := m.surface_get_arrays(i)
			if a.size() > 0 and a[Mesh.ARRAY_VERTEX] != null:
				verts += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				if a[Mesh.ARRAY_INDEX] != null:
					idx += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	return [verts, idx]


func _census() -> void:
	var counts := {}
	var meshes := {}
	var mats := {}
	var mm_inst := 0
	var mm_nodes := 0
	var mi_nodes := 0
	var shadowcast := 0
	var lights := 0
	var omni := 0
	var stack: Array = [get_tree().root]
	var total := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		total += 1
		var c := n.get_class()
		counts[c] = int(counts.get(c, 0)) + 1
		if n is Light3D:
			lights += 1
			if n is OmniLight3D:
				omni += 1
		if n is GeometryInstance3D:
			var gi := n as GeometryInstance3D
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadowcast += 1
			if gi.material_override != null:
				mats[gi.material_override.get_instance_id()] = gi.material_override.get_class()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			mi_nodes += 1
			var m: Mesh = (n as MeshInstance3D).mesh
			meshes[m] = true
			for i in m.get_surface_count():
				var sm := m.surface_get_material(i)
				if sm != null:
					mats[sm.get_instance_id()] = sm.get_class()
			for i in (n as MeshInstance3D).get_surface_override_material_count():
				var om := (n as MeshInstance3D).get_surface_override_material(i)
				if om != null:
					mats[om.get_instance_id()] = om.get_class()
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			mm_nodes += 1
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			mm_inst += mm.instance_count
			if mm.mesh != null:
				meshes[mm.mesh] = true
				for i in mm.mesh.get_surface_count():
					var sm2 := mm.mesh.surface_get_material(i)
					if sm2 != null:
						mats[sm2.get_instance_id()] = sm2.get_class()
	var verts := 0
	var idx := 0
	for m in meshes:
		var vi := _mesh_counts(m)
		verts += vi[0]
		idx += vi[1]
	var by_class := {}
	for k in mats:
		by_class[mats[k]] = int(by_class.get(mats[k], 0)) + 1
	var keys := counts.keys()
	keys.sort_custom(func(a, b): return counts[a] > counts[b])
	var top: PackedStringArray = []
	for i in mini(10, keys.size()):
		top.append("%s:%d" % [keys[i], counts[keys[i]]])
	print("AUDIT census nodes=%d top=%s meshinst=%d multimesh=%d mm_instances=%d unique_meshes=%d verts=%d indices=%d materials=%d (%s) lights=%d omni=%d shadow_casters=%d resources=%d objects=%d orphans=%d" % [
		total, ",".join(top), mi_nodes, mm_nodes, mm_inst, meshes.size(), verts, idx, mats.size(), str(by_class), lights, omni, shadowcast,
		_mon(Performance.OBJECT_RESOURCE_COUNT), _mon(Performance.OBJECT_COUNT), _mon(Performance.OBJECT_ORPHAN_NODE_COUNT)])


## ---- stutter: scripted play, with the event named in the output ----
## --audit=stutter,SCEN  with SCEN one of run duel screens tower travel micro. Prints "AUDIT ev NAME" at each change of activity and
## "AUDIT slow proc=.. ms" for every frame whose scene-tree process time (Performance.TIME_PROCESS: scripts, deferred calls and the
## free queue, not drawing) was 8 ms or more. The page side (tools/audit/stutter.js) joins those with its own frame clock.
## In `run` the game clock is paced to 1/60 s a frame (Engine.time_scale follows the real frame time), so the terrain code, whose
## budget is per frame, sees what a 60 fps desktop would: software GL here draws only a few frames a second.

var _ev_name := "start"
var _pace_on := false
var _real_last := 0
var _real_avg := 0.1


var _last_chunks := 0
var _last_foes := 0
var _delta_info := ""


## What changed in the frame that just ended: loaded chunks, foe figures spawned (a foe's node appears when the hero comes within 60 m),
## and how much terrain work is still queued. Read at the start of the next frame (this node runs before the scene).
func _track() -> void:
	var ow := _land()
	if ow == null:
		_delta_info = "noland"
		return
	var c: int = ow._chunks.size()
	var f := 0
	for e in ow.ents:
		if e.type == "foe" and e.node != null:
			f += 1
	var q: int = ow.terrain._queue.size() + (0 if ow.terrain._job.is_empty() else 1)
	var hc: Vector2i = ow.terrain._chunk_of(ow.hero_pos)
	_delta_info = "chunks=%d(%+d) foes=%d(%+d) queue=%d hero_chunk=%d,%d" % [c, c - _last_chunks, f, f - _last_foes, q, hc.x, hc.y]
	_last_chunks = c
	_last_foes = f


var _t_proc0 := 0
var _t_pre := 0
var _t_post := 0
var _hooked := false


func _hook() -> void:
	_hooked = true
	RenderingServer.frame_pre_draw.connect(_on_pre)
	RenderingServer.frame_post_draw.connect(_on_post)


func _on_pre() -> void:
	_t_pre = Time.get_ticks_usec()


func _on_post() -> void:
	_t_post = Time.get_ticks_usec()


## Per frame: `script` = from the start of this node's _process (it runs before the scene's) to the engine's frame_pre_draw: every
## _process of the scene, deferred calls and the free queue; `draw` = frame_pre_draw to frame_post_draw: the engine's drawing and
## its GL calls (a blocking shader link lands here). A frame is reported when its script part was 6 ms or more.
func _process(_d: float) -> void:
	if mode != "stutter":
		return
	if not _hooked:
		_hook()
	var now := Time.get_ticks_usec()
	if _real_last > 0:
		var dt := float(now - _real_last) / 1000000.0
		_real_avg = lerpf(_real_avg, clampf(dt, 0.004, 2.0), 0.5)
		_track()
		var script_ms := float(_t_pre - _t_proc0) / 1000.0
		var draw_ms := float(_t_post - _t_pre) / 1000.0
		if script_ms >= 6.0 and _t_pre > _t_proc0:
			print("AUDIT slow script=%.1f draw=%.1f real=%.1f ev=%s %s" % [script_ms, draw_ms, dt * 1000.0, _ev_name, _delta_info])
	_real_last = now
	_t_proc0 = now
	if _pace_on:
		Engine.time_scale = clampf((1.0 / 60.0) / _real_avg, 0.004, 1.0)


func _ev(name: String) -> void:
	_ev_name = name
	print("AUDIT ev ", name)


func _stutter() -> void:
	var scen := opts[0] if opts.size() > 0 else "run"
	if not await _until(func(): return _land() != null, 120.0):
		print("AUDIT fail no land")
		return
	Run.data.visited = ["camp_fire", "scar_anvil", "shrine", "altar", "circle", "watch", "tower"]
	Run.data.tutorial_done = true
	Run.data.skills_seeded = true
	_land().begin()
	await _sleep_real(3.0)
	var ow0 := _land()
	print("AUDIT state started=%s screen='%s' leaving=%s bot='%s' pos=%s" % [ow0.started, ow0.hud.screen, ow0._leaving, ow0._bot, ow0.hero_pos])
	match scen:
		"run":
			await _scen_run()
		"duel":
			await _scen_duel()
		"screens":
			await _scen_screens()
		"tower":
			await _scen_tower()
		"travel":
			await _scen_travel()
		"micro":
			await _scen_micro()
		"cross":
			await _scen_cross()
	_ev("end")
	print("AUDIT ready stutter ", scen)


## Hold the stick toward each point in turn (magnitude mag: 0.5 walk, 0.85 run, 1.0 sprint) until within 5 m, or max_s game seconds.
func _go(pts: Array, mag: float, max_s: float) -> void:
	var frames := 0
	for p in pts:
		while frames < int(max_s * 60.0):
			var ow := _land()
			if ow == null or _in_duel():
				return
			var to: Vector3 = p - ow.hero_pos
			to.y = 0.0
			if to.length() < 5.0:
				break
			var d := to.normalized()
			var f := Vector3(-sin(ow.cam_yaw), 0, -cos(ow.cam_yaw))
			var r := Vector3(cos(ow.cam_yaw), 0, -sin(ow.cam_yaw))
			ow.stick = Vector2(d.dot(r), -d.dot(f)) * mag
			frames += 1
			if frames % 180 == 1:
				print("AUDIT pos %s stick=%s to=%.1f speed_chunks=%d" % [ow.hero_pos, ow.stick, to.length(), ow._chunks.size()])
			await get_tree().process_frame
	var ow2 := _land()
	if ow2 != null:
		ow2.stick = Vector2.ZERO


func _scen_run() -> void:
	var ow := _land()
	_pace_on = true
	_ev("idle")
	await _sleep_real(10.0)
	_ev("walk")
	await _go([Vector3(0, 0, -14)], 0.75, 20.0)
	_ev("run")
	await _go([Vector3(0, 0, -60)], 0.85, 12.0)
	_ev("sprint")
	await _go([Vector3(0, 0, -200)], 1.0, 25.0)
	_ev("sprint_back")
	await _go([Vector3(0, 0, -90), Vector3(0, 0, 10)], 1.0, 30.0)
	_ev("zigzag")
	var pts: Array = []
	for i in 8:
		pts.append(Vector3(30.0 * (1 if i % 2 == 0 else -1), 0, 20.0 - 28.0 * i))
	await _go(pts, 1.0, 40.0)
	ow = _land()
	if ow != null:
		ow.stick = Vector2.ZERO
	_ev("stand")
	await _sleep_real(6.0)
	_pace_on = false
	Engine.time_scale = 1.0


## One sprint along the east-north road (start at 126,-14 with --at, open ground: a straight line out of the village runs into its
## walls) to the north and back: 160 m each way, four chunk boundaries each way. Pace on, so each frame is one 60 Hz step of game
## time whatever it costs here.
func _scen_cross() -> void:
	_pace_on = true
	_land()._bot = "gather"  # foes neither chase nor start a duel (overworld_interact.gd); their figures still spawn within 60 m
	_ev("cross_north")
	await _go([Vector3(132, 0, -90), Vector3(124, 0, -170)], 1.0, 40.0)
	_ev("cross_south")
	await _go([Vector3(132, 0, -90), Vector3(126, 0, -14)], 1.0, 40.0)
	var ow := _land()
	if ow != null:
		ow.stick = Vector2.ZERO
	_ev("stand")
	await _sleep_real(4.0)
	_pace_on = false
	Engine.time_scale = 1.0


func _finish_duel() -> String:
	if not await _until(func(): return _in_duel(), 15.0):
		return "none"
	var d: Duel = _scene().duel
	while _in_duel():
		if d._bot == "":
			d._bot = _want
		await get_tree().process_frame
	return str(d.result) if is_instance_valid(d) else "done"


var _want := "soak"


func _scen_duel() -> void:
	var ow := _land()
	_ev("idle")
	await _sleep_real(6.0)
	var seq := [["duel1", "soak"], ["duel2", "soak"], ["duel3_lose", "idle"]]
	for item in seq:
		ow = _land()
		if ow == null:
			return
		_ev(item[0] + "_teleport")
		var e := _foe_near(ow.ents, ow.hero_pos)
		if e.is_empty():
			print("AUDIT fail no foe")
			return
		_put(ow, (e.pos as Vector3) + Vector3(7, 0, 0))
		await _until(func(): return _land() == null or e.node != null or _in_duel(), 20.0)
		await _sleep_real(3.0)
		ow = _land()
		if ow == null:
			return
		_want = item[1]
		_ev(item[0] + "_start")
		if not _in_duel() and e.node != null:
			ow.duels._start_duel(e)
		_ev(item[0] + "_fight")
		var r := await _finish_duel()
		_ev(item[0] + "_after")
		print("AUDIT duel result=%s" % r)
		await _sleep_real(6.0)


func _scen_screens() -> void:
	var ow := _land()
	_ev("idle")
	await _sleep_real(5.0)
	for pass_no in 2:
		for s in SCREENS:
			_ev("%s_%s" % ["open" if pass_no == 0 else "reopen", s])
			ow.hud.open(s)
			await _sleep_real(1.5)
			_ev("close_" + s)
			ow.hud._close()
			await _sleep_real(1.0)
		_ev("%s_craft" % ("open" if pass_no == 0 else "reopen"))
		ow.hud.open_craft("smithing")
		await _sleep_real(1.5)
		ow.hud._close()
		await _sleep_real(1.0)


const SCREENS := ["bag", "map", "skills", "perks", "quests", "players", "shop"]


func _scen_tower() -> void:
	var ow := _land()
	_ev("idle")
	await _sleep_real(5.0)
	_ev("walk_to_gate")
	_put(ow, Vector3(Land.TOWER_GATE.x, 0, Land.TOWER_GATE.y + 3.0))
	await _sleep_real(3.0)
	ow._collect_ents()
	for e in ow.ents:
		if e.type == "tower":
			ow.near = e
	_ev("enter_tower")
	ow.interaction.interact()
	await _until(func(): return _tower() != null, 60.0)
	_ev("in_tower")
	await _sleep_real(6.0)
	var t := _tower()
	if t == null:
		return
	_ev("leave_tower")
	t._leaving = true
	Run.data.in_tower = false
	get_tree().change_scene_to_file.call_deferred("res://scenes/overworld.tscn")
	await _until(func(): return _land() != null, 60.0)
	_ev("back_in_land")
	await _sleep_real(8.0)


func _scen_travel() -> void:
	var ow := _land()
	_ev("idle")
	await _sleep_real(5.0)
	for dest in ["watch", "shrine", "camp_fire", "circle", "watch"]:
		ow = _land()
		if ow == null:
			return
		var why := ow.travel.request(dest)
		_ev("travel_" + dest + ("" if why == "" else "_refused"))
		if why == "":
			await _until(func(): return _land() == null or (_land().travel._phase == 0 and not _land()._leaving), 60.0)
		_ev("after_travel_" + dest)
		await _sleep_real(6.0)


## Direct timings of single operations, in microseconds, run by the bot itself.
func _us(label: String, c: Callable, times := 1) -> void:
	for i in times:
		var t0 := Time.get_ticks_usec()
		c.call()
		print("AUDIT micro %s #%d %d us" % [label, i + 1, Time.get_ticks_usec() - t0])


var _made: Array = []


func _m_hero() -> void:
	var h := FighterVisual.make_hero()
	FighterVisual.add_hero(_land(), h)
	_made.append(h)


func _m_foe() -> void:
	var d2 := EnemyDef.make_wild("bandit")
	var v := PlaceholderVisual.new()
	_land().add_child(v)
	v.configure(d2.look)
	_made.append(v)


func _scen_micro() -> void:
	var ow := _land()
	_ev("micro")
	await _sleep_real(3.0)
	Run.no_save = false
	_us("Run.save", Run.save, 5)
	Run.no_save = true
	_us("Run.stats", Run.stats, 3)
	print("AUDIT micro save_json_bytes %d" % JSON.stringify(Run.data).length())
	_made = []
	_us("hero figure new+add", _m_hero, 3)
	await get_tree().process_frame
	await get_tree().process_frame
	for h in _made:
		h.queue_free()
	_made = []
	_us("foe figure (make_wild + new + configure + add)", _m_foe, 3)
	await get_tree().process_frame
	await get_tree().process_frame
	for h2 in _made:
		h2.queue_free()
	_us("Overworld.build_map (first call)", Overworld.build_map, 2)
	# One chunk per region, out of the hero's range, built whole (as Perf --terrainbench does) and thrown away, twice.
	for k in [Vector2i(0, 0), Vector2i(-3, 0), Vector2i(-2, 3), Vector2i(5, 0), Vector2i(3, -4), Vector2i(0, -4)]:
		for pass_no in 2:
			var t0 := Time.get_ticks_usec()
			ow.terrain._build_chunk(k)
			var dt := Time.get_ticks_usec() - t0
			var n := (ow._chunks[k].root as Node).get_child_count()
			print("AUDIT micro chunk %d,%d %s pass %d: %d us (%d children, %d ents)" % [k.x, k.y, Land.biome(k.x * 40.0 + 20.0, k.y * 40.0 + 20.0), pass_no + 1, dt, n, ow._chunks[k].ents.size()])
			var t1 := Time.get_ticks_usec()
			ow._chunks[k].root.free()
			ow._chunks.erase(k)
			print("AUDIT micro chunk free %d,%d: %d us" % [k.x, k.y, Time.get_ticks_usec() - t1])
	_us("ow._collect_ents", ow._collect_ents, 5)

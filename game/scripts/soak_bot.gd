extends Node
const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there
## Memory soak bot (tools/check.js scenario `perf-soak`), started by perf.gd for the user arg
## `--soak`. Lives under the Perf autoload, so it survives every scene change, and plays the real
## journey through the game's own functions, in cycles:
##   land: roam five biomes (stick, sprint, dash, chunk streaming), win and lose a wild duel (the
##   loss respawns at the hearth), gather, open and close every HUD screen, fast travel, enter the tower;
##   tower: win on tier 1, a pack duel on tier 2, lose on tier 3 (a death in the tower: back to the land).
## Game time runs four times faster than real time. Once per cycle, idle at the hearth, it prints one
## "SOAK cycle=..." line of memory readings; "SOAK phase=..." lines give the same readings in each
## phase of play, and "SOAKGROW" lines say what the bot was doing whenever the wasm heap grew.
## Debug only: nothing here runs without --soak.

const Kit := preload("res://scripts/overworld_kit.gd")
const SPEED := 4.0
const MIN_CYCLES := 5
const MIN_GAME_S := 12.0 * 60.0
const SCREENS := ["bag", "map", "skills", "perks", "quests", "players", "shop"]

var cycle := 0
var game_s := 0.0
var doing := "boot"
var want_bot := "soak"
var peak_heap := 0
var _last_heap := 0
var _results: Array = []
var _fx: Sfx
var _noeval := "--soak-noeval" in OS.get_cmdline_user_args()
var _hist := "--soak-hist" in OS.get_cmdline_user_args() and not _noeval
var _hist_doing := ""
## Debug (--soak-pin): every material and sky seen during cycle 1 is kept for the rest of the run, so the shaders they
## use are never freed and compiled again; whether that flattens the heap says if per-scene shader rebuilds grow it.
var _pin := "--soak-pin" in OS.get_cmdline_user_args()
## Debug (--soak-strip=OmniLight3D,shadows,...): in the tower scene, nodes of these classes are freed (or, for "shadows",
## every light's shadow turned off) twice a second, to see which removal stops the heap growing.
var _strip: PackedStringArray = []
var _strip_t := 0.0
var _pinned := {}
var _pin_t := 0.0
## Debug, for finding which part of a cycle grows: --soak-only=roam,win,gather,screens,travel,lose,tower plays only those parts.
var _only: PackedStringArray = []
## Debug (--soak-idle-ts=X): the time scale held during the tower idle (-1: not held).
var _idle_ts := -1.0


func _part(name: String) -> bool:
	return _only.is_empty() or name in _only


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Run.ensure_loaded()
	# A fresh profile, set up as a player some hours in: combat skills as the tour bot has them,
	# every travel spot found, three tower tiers open, the tutorial done. Saves stay on.
	Run.data.tutorial_done = true
	Run.data.skills_seeded = true
	for sk in Craft.COMBAT:
		Run.data.skills[sk] = Craft.xp_for(45)
	Run.data.gold = 500
	Run.data.unlocked = 3
	Run.data.visited = ["camp_fire", "scar_anvil", "shrine", "altar", "circle", "watch", "tower"]
	Run.data.in_tower = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--soak-strip="):
			_strip = arg.trim_prefix("--soak-strip=").split(",")
		if arg.begins_with("--soak-only="):
			_only = arg.trim_prefix("--soak-only=").split(",")
	if "--soak-hist" in OS.get_cmdline_user_args() and not _noeval:
		JavaScriptBridge.eval("window.__agmHist=1", true)
	_main.call_deferred()


func _process(delta: float) -> void:
	game_s += delta
	if _pin and cycle <= 1:
		_pin_t += delta
		if _pin_t > 0.5:
			_pin_t = 0.0
			_pin_materials()
	if not _strip.is_empty():
		_strip_t += delta
		if _strip_t > 0.5:
			_strip_t = 0.0
			_strip_tower()
	if _hist and doing != _hist_doing:
		# Debug (--soak-hist): the growing chunk sizes counted at every change of activity, to tie growth to one step.
		print("SOAKG cycle=%d %s -> %s %s" % [cycle, _hist_doing, doing, str(JavaScriptBridge.eval("window.__agmCount ? window.__agmCount([8200,6152,1032]) : ''", true))])
		_hist_doing = doing
	var h := _heap() if not _noeval else 0
	if h > _last_heap:
		if _last_heap > 0:
			print("SOAKGROW %s %d->%d MB (+%d KB) cycle=%d" % [doing, _last_heap >> 20, h >> 20, (h - _last_heap) >> 10, cycle])
		_last_heap = h
		peak_heap = maxi(peak_heap, h)
	var sc := get_tree().current_scene
	if sc == null:
		return
	# Foes shoot at a robot that stands still. Shot down it would wake in Ballusbag, and a stop would be read there.
	var shots: Variant = sc.get("shots")
	if shots != null:
		shots.lost = minf(shots.lost, shots._max * 0.4)
	var d: Variant = sc.get("duel")
	if Run.is_duel(d):
		if d._bot == "":
			d._bot = want_bot
			d._base_time = SPEED
			Engine.time_scale = SPEED
	elif sc.get("is_land") != null and Engine.time_scale != SPEED and _idle_ts < 0.0:
		Engine.time_scale = SPEED


func _strip_tower() -> void:
	var sc := get_tree().current_scene
	if "no3d" in _strip:
		# No 3D rendering at all while in the tower (back on elsewhere).
		get_tree().root.disable_3d = Run.is_tower(sc)
	if "noauto" in _strip:
		# The autoloads (Online, Perf) stop running while in the tower.
		for n in [get_tree().root.get_node_or_null("Online"), get_tree().root.get_node_or_null("Perf")]:
			if n != null:
				n.set_process(not Run.is_tower(sc))
	if not Run.is_tower(sc):
		return
	var stack: Array = [sc]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if "shadows" in _strip and n is Light3D:
			(n as Light3D).shadow_enabled = false
		for cls in _strip:
			if cls.begins_with("noprocess:"):
				# Kept, but its scripts stop running (process, physics, input and drawing of CanvasItems).
				if n.is_class(cls.trim_prefix("noprocess:")):
					n.set_process(false)
					n.set_physics_process(false)
					n.set_process_input(false)
					n.set_process_unhandled_input(false)
					if n is CanvasItem:
						(n as CanvasItem).visible = false
			elif cls != "shadows" and n.is_class(cls) and not n.is_queued_for_deletion():
				n.queue_free()


func _servers_active(which: PackedStringArray, on: bool) -> void:
	var map := {"phys3d": "PhysicsServer3D", "phys2d": "PhysicsServer2D", "nav3d": "NavigationServer3D", "nav2d": "NavigationServer2D"}
	for k in map:
		if k in which:
			var srv: Object = Engine.get_singleton(map[k])
			if srv != null and srv.has_method("set_active"):
				srv.call("set_active", on)
			elif not on:
				print("SOAK no set_active on %s" % map[k])


func _pin_materials() -> void:
	var found := _tree_materials()
	for id in found:
		if not _pinned.has(id):
			_pinned[id] = found[id]


## Every material object something in the tree draws with (id -> material), second passes included.
func _tree_materials() -> Dictionary:
	var found := {}
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mats: Array = []
		if n is GeometryInstance3D:
			mats.append((n as GeometryInstance3D).material_override)
			mats.append((n as GeometryInstance3D).material_overlay)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			for i in mi.get_surface_override_material_count():
				mats.append(mi.get_surface_override_material(i))
			if mi.mesh != null:
				for i in mi.mesh.get_surface_count():
					mats.append(mi.mesh.surface_get_material(i))
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null and (n as MultiMeshInstance3D).multimesh.mesh != null:
			var mm := (n as MultiMeshInstance3D).multimesh.mesh
			for i in mm.get_surface_count():
				mats.append(mm.surface_get_material(i))
		if n is CPUParticles3D and (n as CPUParticles3D).mesh != null:
			var pm := (n as CPUParticles3D).mesh
			for i in pm.get_surface_count():
				mats.append(pm.surface_get_material(i))
		if n is WorldEnvironment and (n as WorldEnvironment).environment != null and (n as WorldEnvironment).environment.sky != null:
			mats.append((n as WorldEnvironment).environment.sky.sky_material)
		if n is CanvasItem:
			mats.append((n as CanvasItem).material)
		for m in mats:
			while m != null and not found.has(m.get_instance_id()):
				found[m.get_instance_id()] = m
				m = (m as Material).next_pass
	return found


func _heap() -> int:
	var v: Variant = JavaScriptBridge.eval("window.__ag ? window.__ag.heap() : -1", true)
	return int(v) if v is float or v is int else -1


func _js_heap() -> int:
	var v: Variant = JavaScriptBridge.eval("(window.gc && window.gc(), (performance.memory && performance.memory.usedJSHeapSize) || -1)", true)
	return int(v) if v is float or v is int else -1


func _mon(m: int) -> int:
	return int(Performance.get_monitor(m))


func readings() -> String:
	var sc := get_tree().current_scene
	var chunks: Variant = sc.get("_chunks") if sc != null else null
	var save_len := JSON.stringify(Run.data).length()
	var win := DisplayServer.window_get_size()
	return "win=%dx%d gt=%d heap=%d peak=%d js=%d oc=%d nc=%d orphan=%d res=%d tex=%d buf=%d vid=%d static=%d dc=%d prim=%d meshkit=%d kit=%d chunks=%s save=%d caps=%d slain=%d" % [
		win.x, win.y, int(game_s), _heap(), peak_heap, _js_heap(), _mon(Performance.OBJECT_COUNT), _mon(Performance.OBJECT_NODE_COUNT),
		_mon(Performance.OBJECT_ORPHAN_NODE_COUNT) - _templates(), _mon(Performance.OBJECT_RESOURCE_COUNT),
		_mon(Performance.RENDER_TEXTURE_MEM_USED), _mon(Performance.RENDER_BUFFER_MEM_USED), _mon(Performance.RENDER_VIDEO_MEM_USED),
		_mon(Performance.MEMORY_STATIC), _mon(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), _mon(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		MeshKit._cache.size(), Kit._meshes.size() + Mats.count("kit|"), str(chunks.size()) if chunks is Dictionary else "-", save_len,
		Run.captions.size(), (Run.data.slain as Array).size()] + _mallinfo()


## The bare bodies rig_visual.gd keeps out of the tree on purpose, one per body type and never more: counted as orphans, the
## first skeleton rogue met in a late cycle read as a leak.
func _templates() -> int:
	if not ResourceLoader.has_cached("res://scripts/rig_visual.gd"):
		return 0
	var n := 0
	for body: Node in (load("res://scripts/rig_visual.gd") as GDScript).get(&"_bare_of").values():
		n += 1 + body.find_children("*", "", true, false).size()
	return n


## dlmalloc's own figures (" mfp=... mused=... mfree=..."), from window.__agm, which tools/check.js adds to the page:
## the 16 MB memory size cannot show growth inside a step. Empty when the page has no reader.
func _mallinfo() -> String:
	if _noeval:
		return ""
	var v: Variant = JavaScriptBridge.eval("window.__agm ? window.__agm() : ''", true)
	return " " + str(v) if v is String and v != "" else ""


func _phase(name: String) -> void:
	if "--soak-mesh" in OS.get_cmdline_user_args():
		_mesh_census()
	# Each phase is printed on every cycle, so its growth can be read too.
	await _frames(3)
	print("SOAK phase=%s cycle=%d %s" % [name, cycle, readings()])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Game seconds (follows Engine.time_scale).
func _wait(secs: float) -> void:
	await get_tree().create_timer(secs, true, false, false).timeout


## Waits until cond() is true, or the real-time limit passes. Returns cond().
func _until(cond: Callable, real_secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(real_secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _scene() -> Node:
	return get_tree().current_scene


func _land() -> Overworld:
	var sc := _scene()
	return sc as Overworld if sc is Overworld and (sc as Overworld).hero != null else null


func _tower() -> Node3D:
	var sc := _scene()
	return sc if Run.is_tower(sc) and sc.hero != null and not sc._leaving else null


func _in_duel() -> bool:
	var sc := _scene()
	if sc == null:
		return false
	var d: Variant = sc.get("duel")
	return Run.is_duel(d)


func _fail(why: String) -> void:
	print("SOAK fail %s cycle=%d doing=%s" % [why, cycle, doing])
	get_tree().quit()


func _main() -> void:
	doing = "title"
	if not await _until(func(): return _land() != null, 120.0):
		_fail("no land")
		return
	# Measuring what a quality setting would save (debug): --soak-variant=nopos|noshadow|scale75|lowshadow
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--soak-variant="):
			var vp := get_viewport()
			match arg.trim_prefix("--soak-variant="):
				"nopos":
					vp.positional_shadow_atlas_size = 0
				"noshadow":
					_land().sky._sun.shadow_enabled = false
					RenderingServer.directional_shadow_atlas_set_size(256, true)
				"lowshadow":
					RenderingServer.directional_shadow_atlas_set_size(512, true)
				"sky64":
					_land().sky._env.sky.radiance_size = Sky.RADIANCE_SIZE_64
				"scale75":
					vp.scaling_3d_scale *= 0.75
			print("SOAK variant %s pos_atlas=%d scale3d=%.3f" % [arg, vp.positional_shadow_atlas_size, vp.scaling_3d_scale])
	await _wait(4.0)
	await _phase("title")
	if "--soak=idle" in OS.get_cmdline_user_args():
		# Debug: stand in the land and read memory every 20 s of real time, for finding growth that comes with
		# time rather than with what the player does.
		_land().begin()
		doing = "idle"
		for i in 13:
			var end := Time.get_ticks_msec() + 20000
			var churn := "--soak-churn=amb" in OS.get_cmdline_user_args() or "--soak-churn=fx" in OS.get_cmdline_user_args()
			while Time.get_ticks_msec() < end:
				if "--soak-churn=scene" in OS.get_cmdline_user_args():
					# Debug: a scene load every 6 s, land and tower in turn.
					var to := "res://scenes/world.tscn" if _scene() is Overworld else "res://scenes/overworld.tscn"
					Run.data.in_tower = to.ends_with("world.tscn")
					get_tree().change_scene_to_file(to)
					var t6 := Time.get_ticks_msec() + 6000
					while Time.get_ticks_msec() < mini(t6, end):
						await get_tree().process_frame
					continue
				if "--soak-churn=play" in OS.get_cmdline_user_args():
					# Debug: three effect plays a frame on one Sfx.
					if _fx == null:
						_fx = Sfx.new()
						_fx.ambience = false
						add_child(_fx)
					_fx.play("hit")
					_fx.play("clang")
					_fx.play("finish")
				if churn:
					# Debug: what a scene load does to the sound: a new Sfx (with ambience or not), a few plays, freed.
					var fx := Sfx.new()
					fx.ambience = "--soak-churn=amb" in OS.get_cmdline_user_args()
					add_child(fx)
					fx.play("hit")
					fx.play("clang")
					await _frames(3)
					fx.queue_free()
				await get_tree().process_frame
			print("SOAK phase=idle cycle=%d %s" % [i, readings()])
		print("SOAK done idle")
		get_tree().quit()
		return
	if "--soak=title" in OS.get_cmdline_user_args():
		print("SOAK done title only")
		get_tree().quit()
		return
	if "--soak=survey" in OS.get_cmdline_user_args():
		await _survey()
		print("SOAK done survey")
		get_tree().quit()
		return
	_land().begin()
	print("SOAK start biomes=%s" % [_waypoints().size()])
	# --soak-cycles=N plays more cycles than the minimum (longer soaks resolve slower growth).
	var min_cycles := MIN_CYCLES
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--soak-cycles="):
			min_cycles = maxi(MIN_CYCLES, int(arg.trim_prefix("--soak-cycles=")))
	while cycle < min_cycles or game_s < MIN_GAME_S:
		cycle += 1
		if not await _land_part():
			return
		if _part("tower") and not await _tower_part():
			return
		# Back in the land after the death in the tower: idle at the hearth, then the cycle line.
		doing = "settle"
		if not await _until(func(): return _land() != null and not _in_duel(), 120.0):
			_fail("no land after tower")
			return
		await _wait(3.0)
		# As in _survey_line: read once the town is dressed. A figure half dressed has pieces out of the tree.
		if ResourceLoader.has_cached("res://scripts/mj_figure.gd"):
			var fig := load("res://scripts/mj_figure.gd") as GDScript
			if not await _until(func() -> bool: return not bool(fig.call(&"busy")), 150.0):
				print("SOAK note cycle %d: figures still dressing after 150 s" % cycle)
			await _frames(30)
		await _frames(3)
		print("SOAK cycle=%d %s results=%s" % [cycle, readings(), ",".join(_results)])
		if _pin:
			print("SOAKPIN cycle=%d pinned=%d" % [cycle, _pinned.size()])
		if "--soak-hist" in OS.get_cmdline_user_args():
			# Debug: in-use heap chunks by size at this reading (window.__agmLast, filled by the reading above).
			print("SOAKHIST cycle=%d %s" % [cycle, str(JavaScriptBridge.eval("JSON.stringify(window.__agmLast||{})", true))])
		_results.clear()
	print("SOAK done cycles=%d gt=%d peak=%d" % [cycle, int(game_s), peak_heap])
	get_tree().quit()


## A walkable spot in each of five biomes, found once.
var _wp: Array = []
func _waypoints() -> Array:
	if not _wp.is_empty():
		return _wp
	var seen := {}
	for b in ["meadow", "forest", "marsh", "quarry", "ruins", "ashlands"]:
		seen[b] = null
	var z := Land.Z_MIN + 20.0
	while z < Land.Z_FAR - 20.0:
		var x := Land.X_MIN + 20.0
		while x < Land.X_MAX - 20.0:
			var b := Land.biome(x, z)
			if seen.has(b) and seen[b] == null and not Land.is_water(x, z) and Land.road_dist(x, z) > 6.0:
				seen[b] = Vector3(x, 0, z)
			x += 37.0
		z += 37.0
	for b in seen:
		if seen[b] != null:
			_wp.append(seen[b])
	return _wp


func _put(ow: Overworld, p: Vector3) -> void:
	ow.hero_pos = Vector3(p.x, Land.walk_height(p.x, p.z), p.z)
	ow.hero.position = ow.hero_pos
	ow._last_safe = ow.hero_pos
	ow.terrain._update_chunks(true)
	ow.mover.settle_position("soak")
	ow.mover.reset_motion()


## Wait out a duel the bot is in (started by us or by a foe catching the hero).
func _finish_duel() -> String:
	if not await _until(func(): return _in_duel(), 10.0):
		return "none"
	doing += " fighting"
	var d: Node = _scene().duel
	await _until(func(): return not _in_duel(), 400.0)
	if _in_duel():
		_fail("duel did not end")
		return "stuck"
	return str(d.result) if is_instance_valid(d) else "done"


## `of`: only a foe of that region's own (a band's members, game/land/bands.gd, are of "band" and all come to the fight).
func _foe_near(ow: Overworld, from: Vector3, of := "") -> Dictionary:
	var best := {}
	var bd := 1e9
	for e in ow.ents:
		if e.type == "foe" and (of == "" or str(e.get("biome", "")) == of):
			var dist: float = (e.pos as Vector3).distance_to(from)
			if dist < bd:
				bd = dist
				best = e
	return best


func _wild_duel(bot: String, tag: String) -> bool:
	var ow := _land()
	if ow == null:
		return true
	want_bot = bot
	doing = "wild " + tag
	var wp: Array = _waypoints()
	var e := _foe_near(ow, wp[0] if bot != "idle" else wp[cycle % wp.size()])
	if e.is_empty():
		_results.append(tag + ":nofoe")
		return true
	var to_foe: Vector3 = e.pos
	_put(ow, to_foe + Vector3(7, 0, 0))
	# The foe's figure appears once the hero is within 60 units (next frame).
	await _until(func(): return _land() == null or e.node != null or _in_duel(), 10.0)
	ow = _land()
	if ow == null:
		return true
	if not _in_duel() and e.node != null:
		ow.duels._start_duel(e)
	var r := await _finish_duel()
	_results.append("%s:%s" % [tag, r])
	want_bot = "soak"
	await _frames(2)
	return r != "stuck"


func _land_part() -> bool:
	var ow := _land()
	if ow == null:
		_fail("cycle start not in land")
		return false
	# Roam: five biomes, three to four game seconds each of running with the stick, a sprint
	# and two dashes; chunks stream in and out on every hop.
	var i := 0
	for p in (_waypoints() if _part("roam") else []):
		doing = "roam %d" % i
		ow = _land()
		if ow == null:
			break
		_put(ow, p)
		var heading := float(i) * 1.7 + cycle
		for s in 8:
			ow = _land()
			if ow == null or _in_duel():
				break
			ow.stick = Vector2(sin(heading + s * 0.4), -cos(heading + s * 0.4))
			if s == 3 or s == 6:
				ow.mover.try_dash()
			await _wait(0.5)
		if _land() != null:
			_land().stick = Vector2.ZERO
		if _in_duel():
			_results.append("caught:" + await _finish_duel())
		i += 1
	await _phase("land")
	if cycle == 1 or cycle == MIN_CYCLES:
		_mesh_census()
	if _part("win") and not await _wild_duel("soak", "win"):
		return false
	# Gather from the nearest node the hero has the level for.
	ow = _land()
	if ow != null and _part("gather"):
		doing = "gather"
		_put(ow, Vector3(Land.START.x, 0, Land.START.z))
		var best := {}
		var bd := 1e9
		for e in ow.ents:
			if e.type == "node" and not e.depleted and Run.skill(Land.NODES[e.node_id].skill) >= int(Land.NODES[e.node_id].level):
				var dist: float = (e.pos as Vector3).distance_to(ow.hero_pos)
				if dist < bd:
					bd = dist
					best = e
		if best.is_empty():
			_results.append("gather:none")
		else:
			_put(ow, best.pos + Vector3(1.6, 0, 0))
			ow.near = best
			ow.interaction.interact()
			var before := JSON.stringify(Run.data.mats)
			await _until(func(): return _land() == null or _land()._gather.is_empty(), 60.0)
			_results.append("gather:%s" % ("ok" if JSON.stringify(Run.data.mats) != before else "nothing"))
	# Every HUD screen, opened and closed.
	ow = _land()
	if ow != null and _part("screens"):
		doing = "screens"
		_put(ow, Vector3(Land.START.x, 0, Land.START.z))
		for s in SCREENS:
			ow.hud.open(s)
			await _frames(2)
			await _wait(0.4)
			ow.hud._close()
		ow.hud.open_craft("smithing")
		await _frames(2)
		ow.hud._close()
		await _phase("screens")
	# Fast travel from the hearth to a spot, alternating.
	ow = _land()
	if ow != null and _part("travel"):
		doing = "travel"
		var dest: String = ["shrine", "camp_fire", "watch", "circle"][cycle % 4]
		var why: String = ow.travel.request(dest)
		if why == "":
			await _until(func(): return _land() == null or (_land().travel._phase == 0 and not _land()._leaving), 60.0)
		_results.append("travel:%s" % ("ok" if why == "" else why.replace(" ", "_")))
	if _part("lose") and not await _wild_duel("idle", "lose"):
		return false
	if not _part("tower"):
		return true
	# Into the tower by its gate.
	ow = _land()
	if ow == null:
		_fail("not in land before the tower")
		return false
	doing = "to tower"
	_put(ow, Vector3(Land.TOWER_GATE.x, 0, Land.TOWER_GATE.y + 3.0))
	ow._collect_ents()
	for e in ow.ents:
		if e.type == "tower":
			ow.near = e
	ow.interaction.climb(1)  # as the first stair is picked at the gate, which asks once a second one is open
	return true


func _tower_duel(t: Node3D, bot: String, pack: bool, tag: String) -> String:
	want_bot = bot
	doing = "tower " + tag
	var first := {}
	var second := {}
	for e in t.ents:
		if e.type == "foe" and e.kind != "guardian" and e.node != null:
			if first.is_empty():
				first = e
			elif second.is_empty():
				second = e
	if first.is_empty():
		return "nofoe"
	if pack and not second.is_empty():
		# Bring a second foe beside the first, so the duel is a pack.
		second.pos = (first.pos as Vector3) + Vector3(2.0, 0, 0)
		(second.node as Node3D).position = second.pos
	t._start_duel(first)
	var r := await _finish_duel()
	doing = "after " + tag
	want_bot = "soak"
	return r


func _tower_part() -> bool:
	doing = "tower load"
	if not await _until(func(): return _tower() != null, 120.0):
		_fail("tower did not load")
		return false
	await _wait(1.0)
	await _phase("tower")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--soak-tower-idle="):
			# Debug: stand in the tower this many game seconds before the first duel (is the growth the scene or the duel?).
			doing = "tower idle"
			if _hist:
				print("SOAKG cycle=%d idle-start %s" % [cycle, str(JavaScriptBridge.eval("window.__agmCount ? window.__agmCount([8200,6152,1032]) : ''", true))])
			# --soak-quiet: the bot's own per-frame work stops during the wait.
			set_process(not ("--soak-quiet" in OS.get_cmdline_user_args()))
			# --soak-idle-ts=X: Engine.time_scale during the idle; --soak-idle-real: the length is real seconds.
			var ts0 := Engine.time_scale
			var idle_real := "--soak-idle-real" in OS.get_cmdline_user_args()
			for a2 in OS.get_cmdline_user_args():
				if a2.begins_with("--soak-idle-ts="):
					_idle_ts = float(a2.trim_prefix("--soak-idle-ts="))
					Engine.time_scale = _idle_ts
			# --soak-idle-steps=N: Engine.max_physics_steps_per_frame during the idle (frames against physics ticks).
			var steps0 := Engine.max_physics_steps_per_frame
			for a2 in OS.get_cmdline_user_args():
				if a2.begins_with("--soak-idle-steps="):
					Engine.max_physics_steps_per_frame = int(a2.trim_prefix("--soak-idle-steps="))
			# --soak-idle-detach: the tower scene is taken out of the tree for the idle (scene or not?).
			var detached: Node = null
			if "--soak-idle-detach" in OS.get_cmdline_user_args():
				detached = get_tree().current_scene
				get_tree().root.remove_child(detached)
			# --soak-idle-off=phys3d,phys2d,nav3d,nav2d: those servers are stopped (set_active false) for the idle.
			var off: PackedStringArray = []
			for a2 in OS.get_cmdline_user_args():
				if a2.begins_with("--soak-idle-off="):
					off = a2.trim_prefix("--soak-idle-off=").split(",")
			_servers_active(off, false)
			var f0 := Engine.get_process_frames()
			var p0 := Engine.get_physics_frames()
			var m0 := Time.get_ticks_msec()
			var len_s := float(arg.trim_prefix("--soak-tower-idle="))
			if idle_real:
				await _wait(len_s * Engine.time_scale)
			else:
				await _wait(len_s)
			var ts1 := Engine.time_scale
			_idle_ts = -1.0
			Engine.time_scale = ts0
			Engine.max_physics_steps_per_frame = steps0
			_servers_active(off, true)
			if detached != null:
				get_tree().root.add_child(detached)
				get_tree().current_scene = detached
			set_process(true)
			if _hist:
				print("SOAKG cycle=%d idle-end %s ts=%.2f real_ms=%d frames=%d phys=%d" % [cycle, str(JavaScriptBridge.eval("window.__agmCount ? window.__agmCount([8200,6152,1032]) : ''", true)), ts1, Time.get_ticks_msec() - m0, Engine.get_process_frames() - f0, Engine.get_physics_frames() - p0])
			doing = "tower idled"
			if _hist:
				print("SOAKPEEK6 %s" % str(JavaScriptBridge.eval("window.__agmPeek ? window.__agmPeek(6152, 24, 4) : ''", true)))
				print("SOAKPEEK8 %s" % str(JavaScriptBridge.eval("window.__agmPeek ? window.__agmPeek(8200, 32, 3) : ''", true)))
	var t := _tower()
	var r := await _tower_duel(t, "soak", false, "t1")
	_results.append("t1:" + r)
	t = _tower()
	if t == null:
		return true  # lost and sent home: the death is had
	doing = "tier 2"
	t._travel(2, "entrance")
	var old := t.get_instance_id()
	if not await _until(func(): return _tower() != null and _tower().get_instance_id() != old, 120.0):
		_fail("tier 2 did not load")
		return false
	await _wait(1.0)
	t = _tower()
	_phase_duel()
	r = await _tower_duel(t, "soak", true, "pack")
	_results.append("pack:" + r)
	t = _tower()
	if t == null:
		return true
	doing = "tier 3"
	t._travel(3, "entrance")
	old = t.get_instance_id()
	if not await _until(func(): return _tower() != null and _tower().get_instance_id() != old, 120.0):
		_fail("tier 3 did not load")
		return false
	await _wait(1.0)
	r = await _tower_duel(_tower(), "idle", false, "t3")
	_results.append("t3:" + r)
	return true


## Reads the phase line in the middle of the next duel (a pack: the most fighters at once).
func _phase_duel() -> void:
	if not await _until(func(): return _in_duel(), 30.0):
		return
	await _wait(6.0)
	if _in_duel():
		await _phase("duel")


## Rough vertex and index memory by kind of thing in the scene (unique meshes counted once), for
## finding what fills RENDER_BUFFER_MEM_USED. Bytes are estimated at 32 per vertex and 4 per index.
func _mesh_census() -> void:
	var sc := _scene()
	var seen := {}
	var cat := {}
	var stack: Array = [sc]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var k := ""
		var bytes := 0
		var up := n
		while up != null and up != sc:
			if up is PlaceholderVisual:
				k = "figures"
				break
			up = up.get_parent()
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			if k == "":
				k = "scatter"
			if not seen.has(mm):
				seen[mm] = true
				bytes += mm.instance_count * (48 + (16 if mm.use_colors else 0) + (16 if mm.use_custom_data else 0))
			if mm.mesh != null and not seen.has(mm.mesh):
				seen[mm.mesh] = true
				bytes += _mesh_bytes(mm.mesh)
		elif n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var m: Mesh = (n as MeshInstance3D).mesh
			if k == "":
				k = "ground" if m is ArrayMesh and n.get_parent() != null and sc.get("_chunks") != null and _is_chunk_root(sc, n.get_parent()) else "other"
			if not seen.has(m):
				seen[m] = true
				bytes += _mesh_bytes(m)
		else:
			continue
		if not cat.has(k):
			cat[k] = [0, 0]
		cat[k][0] += 1
		cat[k][1] += bytes
	var line := "SOAKMESH cycle=%d" % cycle
	for k in cat:
		line += " %s=%dnodes/%dKB" % [k, cat[k][0], cat[k][1] >> 10]
	var cached := 0
	for key in MeshKit._cache:
		cached += _mesh_bytes(MeshKit._cache[key])
	var kit := 0
	for key in Kit._meshes:
		kit += _mesh_bytes(Kit._meshes[key])
	line += " meshkit_cache=%dKB kit_cache=%dKB unique=%d" % [cached >> 10, kit >> 10, seen.size()]
	# Skinned instances: the renderer keeps each one its own copy of the vertices (drawn or hidden), so they are
	# counted per instance: shown and hidden, with their vertices and how many still carry blend shapes.
	var sk := [0, 0, 0, 0, 0]
	for n_ in sc.find_children("*", "MeshInstance3D", true, false):
		var mi := n_ as MeshInstance3D
		if mi.skin == null or not (mi.mesh is ArrayMesh):
			continue
		var verts := 0
		for i in mi.mesh.get_surface_count():
			verts += (mi.mesh as ArrayMesh).surface_get_array_len(i)
		var at := 0 if mi.is_visible_in_tree() else 2
		sk[at] += 1
		sk[at + 1] += verts
		if (mi.mesh as ArrayMesh).get_blend_shape_count() > 0:
			sk[4] += 1
	line += " skinned_shown=%d/%dverts skinned_hidden=%d/%dverts with_shapes=%d" % sk
	print(line)


func _is_chunk_root(sc: Node, n: Node) -> bool:
	for k in sc._chunks:
		if sc._chunks[k].root == n:
			return true
	return false


func _mesh_bytes(m: Mesh) -> int:
	var b := 0
	for i in m.get_surface_count():
		if m is ArrayMesh:
			b += (m as ArrayMesh).surface_get_array_len(i) * 32 + (m as ArrayMesh).surface_get_array_index_len(i) * 4
		else:
			var a := m.surface_get_arrays(i)
			b += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 32 + (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() * 4 if a.size() > 0 else 0
	return b


## Memory survey (debug, --soak=survey; tools/audit/perf_survey.js): one "SURVEY phase=..." line at the title, standing
## in the village and in each of the six land biomes, in the middle of a wild duel, in the tower (tier 2) and in the middle
## of a pack duel there. Each line holds readings() plus render objects, draw calls and primitives averaged over 8 frames;
## then it waits about 2 real seconds so the page can read its own figures (audio, WebGL, Pss).
func _survey() -> void:
	if not "--survey-draws" in OS.get_cmdline_user_args():
		await _survey_line("title")
	_land().begin()
	var spots := {"village": Land.START}
	var cities := {"toffley": Vector3(389, 0, 61), "saltcote": Vector3(443.5, 0, -31),
		"howarth": Vector3(284, 0, 290), "hawton": Vector3(503, 0, 298)}  # Brook Street; Tenter Fields; between Inkpen's yard and the street; between the mart and the green (docs/CITIES.md)
	var z := Land.Z_MIN + 20.0
	while z < Land.Z_FAR - 20.0:
		var x := Land.X_MIN + 20.0
		while x < Land.X_MAX - 20.0:
			var b := Land.biome(x, z)
			if not spots.has(b) and not Land.is_water(x, z) and Land.road_dist(x, z) > 6.0:
				spots[b] = Vector3(x, 0, z)
			x += 37.0
		z += 37.0
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--survey-only="):
			only = arg.trim_prefix("--survey-only=")  # debug: one land stop alone, then done; `duel`: no land stop, the duels and the tower
	spots.merge(cities)
	# The south's two towns on the phone tier alone, which has limits for them: what they leave behind counts in the duel after.
	var south := [] if Run.Quality.land() else ["howarth", "hawton"]
	for b in ["village", "meadow", "forest", "marsh", "quarry", "ruins", "ashlands", "toffley", "saltcote"] + south:
		if only != "" and b != only and not (only == "duels" and b == "meadow"):
			continue
		if not spots.has(b):
			print("SURVEY skip land-%s (no spot)" % b)
			continue
		for attempt in 3:
			doing = "survey " + b
			var ow := _land()
			if ow == null:
				return
			_put(ow, spots[b])
			await _wait(6.0)
			if _in_duel():
				# A foe caught the hero: fight it out and stand there again.
				await _finish_duel()
				await _until(func(): return _land() != null and not _in_duel(), 120.0)
				continue
			await _survey_line("land-" + b)
			break
	# Paired diagnostics take the same Meadows approach with or without the solo fight.
	var skip_solo := only in ["tower", "quarry-clean"]
	if not skip_solo and only not in ["", "duel", "duels", "quarry-duel"]:
		print("SOAK done (survey of %s alone)" % only)
		return
	# A wild duel in the Meadows: the reading is taken 6 game seconds in.
	want_bot = "soak"
	var ow2 := _land()
	_put(ow2, spots.get("meadow", Land.START))
	await _wait(1.0)
	# The sky first: the robot has just jumped here from the Ashlands, whose painting fades into this region's over some
	# seconds (look.gd, SKY_FADE_MS) with both held meanwhile (1.2 MB of video memory), and the fade stands still while
	# a duel is open. A slow machine began the duel mid-fade and a quick one after it (28 Dec 2026).
	var look_ := load("res://scripts/look.gd") as GDScript
	await _until(func() -> bool: return _in_duel() or (str(look_.get("_sky_next_file")) == "" and str(look_.get("_sky_file")) == str(look_.get("_sky_cand"))), 15.0)
	ow2 = _land()
	# One of the Meadows' own foes: the Brothers camp by this spot since the bands, and the three of them made this stop
	# a second duel-pack (450 to 550 draws on desktop against this stop's 500; a band's fight is not measured by any stop).
	var e := _foe_near(ow2, spots.get("meadow", Land.START), "meadow") if ow2 != null and not _in_duel() else {}
	var fought_solo := false
	if skip_solo:
		if _in_duel():
			_fail("unexpected Meadows fight before " + only)
			return
	elif _in_duel() or not e.is_empty():
		if not _in_duel():
			_put(ow2, (e.pos as Vector3) + Vector3(7, 0, 0))
			await _until(func(): return _land() == null or e.node != null or _in_duel(), 10.0)
		if not _in_duel() and e.node != null and _land() != null:
			_land().duels._start_duel(e)
		if await _until(func(): return _in_duel(), 10.0):
			fought_solo = true
			await _wait(6.0)
			if _in_duel():
				await _survey_line("duel-solo")
				# Said, not failed: the wait for the figures can outlast the fight, and the reading is then of the land or of
				# the next fight (up to 5 MB of video apart). Look for this line before blaming a change for the stop.
				if not _in_duel() or _scene().duel.stats.time < 6.0:
					print("SURVEY note duel-solo: the first fight was over before the reading")
		await _finish_duel()
	else:
		print("SURVEY skip duel-solo (no foe)")
	if only in ["quarry-clean", "quarry-duel"]:
		if only == "quarry-duel" and not fought_solo:
			_fail("no confirmed solo foe before quarry")
			return
		await _until(func(): return _land() != null and not _in_duel(), 120.0)
		if _land() == null or not spots.has("quarry"):
			_fail("quarry unavailable")
			return
		# Diagnostic pair only. Keep every quarry foe and its outfit loaded
		# but defer an incidental second duel until both samples are taken.
		var quarry := _land()
		_put(quarry, spots.quarry)
		for foe in quarry.ents:
			if foe.type == "foe":
				foe.rest = quarry._t + 120.0
		await _wait(6.0)
		if _in_duel():
			_fail("unexpected fight at quarry")
			return
		await _survey_line("land-quarry")
		return
	# A named band's fight (game/land/bands.gd): the Brothers at their camp, three figures with their flags under the
	# camp's banner. Desktop tier only: a phone has no camps, and its run has no such stop.
	if Run.Quality.land() and not skip_solo:
		await _until(func(): return _land() != null and not _in_duel(), 120.0)
		await _wait(2.0)
		var ow_b := _land()
		var camp := Vector3(-6, 0, -102)
		_put(ow_b, camp + Vector3(3, 0, 8))
		await _until(func(): return _land() == null or _in_duel() or not _foe_near(_land(), camp, "band").is_empty(), 15.0)
		if _in_duel():
			# Somebody wild caught the hero first: that fight is not the band's (759 draws read as the band's, 28 Dec 2026).
			await _finish_duel()
			await _until(func(): return _land() != null and not _in_duel(), 120.0)
			_put(_land(), camp + Vector3(3, 0, 8))
			await _wait(1.0)
		ow_b = _land()
		var one := _foe_near(ow_b, camp, "band") if ow_b != null and not _in_duel() else {}
		if not one.is_empty():
			# All of the band dressed first: a fight takes those who are (bands.gd `fight`), and the rest then stood by on the
			# land in full view with their flags (697 to 782 draws read on a machine that began with one; 28 Dec 2026).
			var mates := func() -> Array: return _land().ents.filter(func(o): return o.get("band", "") == one.band)
			await _until(func(): return _land() == null or _in_duel() or mates.call().all(func(o): return o.node != null), 20.0)
			if _land() != null and not _in_duel() and mates.call().any(func(o): return o.node == null):
				print("SURVEY note duel-band: not all of the band was dressed when the fight began")
			if not _in_duel() and one.node != null and _land() != null:
				_land().duels._start_duel(one)
			if await _until(func(): return _in_duel(), 10.0):
				await _wait(6.0)
				if _in_duel() and (_scene().duel.laws as Dictionary).has("band"):
					await _survey_line("duel-band")
				else:
					print("SURVEY skip duel-band (the fight is not the band's)")
			await _finish_duel()
		else:
			print("SURVEY skip duel-band (no band at its camp)")
	await _until(func(): return _land() != null and not _in_duel(), 120.0)
	await _wait(2.0)
	# Into the tower by its gate, then tier 2 and a pack duel there.
	var ow3 := _land()
	_put(ow3, Vector3(Land.TOWER_GATE.x, 0, Land.TOWER_GATE.y + 3.0))
	ow3._collect_ents()
	for t0 in ow3.ents:
		if t0.type == "tower":
			ow3.near = t0
	ow3.interaction.climb(1)  # the gate asks which stair once a second one is open
	if not await _until(func(): return _tower() != null, 120.0):
		print("SURVEY skip tower (did not load)")
		return
	await _wait(2.0)
	var t := _tower()
	t._travel(2, "entrance")
	var old := t.get_instance_id()
	if not await _until(func(): return _tower() != null and _tower().get_instance_id() != old, 120.0):
		print("SURVEY skip tower (tier 2 did not load)")
		return
	await _wait(2.0)
	await _survey_line("tower")
	t = _tower()
	var first := {}
	var second := {}
	for f in t.ents:
		if f.type == "foe" and f.kind != "guardian" and f.node != null:
			if first.is_empty():
				first = f
			elif second.is_empty():
				second = f
	if first.is_empty() or second.is_empty():
		print("SURVEY skip duel-pack (no two foes)")
		return
	second.pos = (first.pos as Vector3) + Vector3(2.0, 0, 0)
	(second.node as Node3D).position = second.pos
	t._start_duel(first)
	if await _until(func(): return _in_duel(), 10.0):
		await _wait(6.0)
		if _in_duel():
			await _survey_line("duel-pack")


func _survey_line(name: String) -> void:
	# The default figures stream in and dress over some frames (mj_figure.gd): the stop is read once they have settled,
	# so it does not depend on how fast this machine got to it. What dressing costs at its worst shows in the memory size.
	if ResourceLoader.has_cached("res://scripts/mj_figure.gd"):
		var fig := load("res://scripts/mj_figure.gd") as GDScript
		if not await _until(func() -> bool: return not bool(fig.call(&"busy")), 20.0):
			print("SURVEY note %s: figures still dressing after 20 s" % name)
		await _frames(30)
	await _frames(3)
	var sum := [0, 0, 0]
	for i in 8:
		await get_tree().process_frame
		sum[0] += _mon(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sum[1] += _mon(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		sum[2] += _mon(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var sc := get_tree().current_scene
	var hp: Variant = sc.get("hero_pos") if sc != null else null
	var where := Land.biome(hp.x, hp.z) if hp is Vector3 and sc is Overworld else "-"
	if "--survey-dump" in OS.get_cmdline_user_args() and sc != null:
		_survey_dump(name, sc)
	if "--survey-draws" in OS.get_cmdline_user_args() and sc is Overworld:
		await load("res://scripts/draws_bot.gd").count(sc)
	print("SURVEY phase=%s biome=%s draw8=%d obj8=%d prim8=%d fps=%d %s mats=%d" % [name, where, sum[0] / 8, sum[1] / 8, sum[2] / 8,
		int(Engine.get_frames_per_second()), readings(), _tree_materials().size()])
	# About 2 real seconds while the page reads its own figures (the game runs on).
	var end := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


## `--survey-dump` (debug): at each stop, what the tree's meshes weigh in vertex and index bytes, heaviest first, by mesh
## and by the chunk they stand in; and the hero's place. For finding what fills a stop's video memory.
func _survey_dump(name: String, sc: Node) -> void:
	# The canvases drawn each frame: every one takes a 2D instance buffer of the engine's (docs/PERF_BUDGET.md, "The engine's
	# 2D buffers"), an empty one too.
	var canvases := {get_tree().root.world_2d.canvas: ["root"]}
	for n_ in get_tree().root.find_children("*", "", true, false):
		if n_ is CanvasLayer:
			(canvases.get_or_add((n_ as CanvasLayer).get_canvas(), []) as Array).append("layer %s of %s" % [n_.name, n_.get_parent().name])
		elif n_ is CanvasItem and not n_.get_parent() is CanvasItem:
			(canvases.get_or_add((n_ as CanvasItem).get_canvas(), []) as Array).append("%s%s" % [n_.name, "" if (n_ as CanvasItem).is_visible_in_tree() else " (hidden)"])
	print("SURVEYDUMP %s canvases %d: %s" % [name, canvases.size(), canvases.values()])
	# The fonts' kept letters: each size drawn holds sheets of its own in video memory.
	for f: Variant in [load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else null, ThemeDB.fallback_font]:
		if f is FontFile:
			var sizes: Array = []
			var kb := 0
			for i in (f as FontFile).get_cache_count():
				for sz: Vector2i in (f as FontFile).get_size_cache_list(i):
					var n := (f as FontFile).get_texture_count(i, sz)
					var one := 0
					for t in n:
						var img := (f as FontFile).get_texture_image(i, sz, t)
						if img != null:
							one += img.get_data().size() / 1024
					kb += one
					sizes.append("%dpx+%d:%dx%dKB" % [sz.x, sz.y, n, one])
			print("SURVEYDUMP %s font %s %dKB %s" % [name, (f as FontFile).resource_path.get_file(), kb, " ".join(sizes)])
	var by_mesh := {}
	var by_place := {}
	var seen := {}
	var total := 0
	var multi := 0
	for n_ in sc.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = null
		var extra := 0
		if n_ is MeshInstance3D:
			m = (n_ as MeshInstance3D).mesh
			if (n_ as MeshInstance3D).skin != null and m != null:
				extra = _mesh_bytes(m)  # a skinned instance keeps its own copy
		elif n_ is MultiMeshInstance3D and (n_ as MultiMeshInstance3D).multimesh != null:
			m = (n_ as MultiMeshInstance3D).multimesh.mesh
			extra = (n_ as MultiMeshInstance3D).multimesh.instance_count * 64
			multi += extra
		if m == null:
			continue
		var b := extra
		if not seen.has(m):
			seen[m] = true
			b += _mesh_bytes(m)
		total += b
		var p: Node = n_
		var place := "other"
		var trail := ""
		while p != null and p != sc:
			if _is_chunk_root(sc, p):
				for k in sc._chunks:
					if sc._chunks[k].root == p:
						place = "chunk %s" % [k]
				if _mesh_bytes(m) > 40000:
					print("SURVEYDUMP %s big %s %s %dKB n=%s mat=%s" % [name, place, sc.get_path_to(n_), _mesh_bytes(m) >> 10, (n_ as MultiMeshInstance3D).multimesh.instance_count if n_ is MultiMeshInstance3D else 1, (n_ as GeometryInstance3D).material_override] + " " + m.get_class() + " " + str(m.get_aabb().size) + " at " + str((n_ as Node3D).global_position))
				break
			trail = str(p.name)
			p = p.get_parent()
		if place == "other":
			place = "top " + trail
			if b > 30000:
				print("SURVEYDUMP %s big %s %s %dKB own=%dKB skin=%s vis=%s" % [name, place, str(sc.get_path_to(n_)).right(70), b >> 10, _mesh_bytes(m) >> 10, n_ is MeshInstance3D and (n_ as MeshInstance3D).skin != null, (n_ as Node3D).is_visible_in_tree()] + " " + m.get_class() + " " + str(m.get_aabb().size) + " " + str(n_.get_script()))
		by_place[place] = int(by_place.get(place, 0)) + b
		var key := "%s %s v%d" % [m.get_class(), m.resource_name if m.resource_name != "" else str(n_.name).left(24), _mesh_bytes(m) >> 10]
		by_mesh[key] = int(by_mesh.get(key, 0)) + b
	_survey_kept(name, seen)
	var hp: Variant = sc.get("hero_pos")
	print("SURVEYDUMP %s at=%s meshes=%d total=%dKB multimesh=%dKB tex=%d buf=%d vid=%d" % [name, hp, seen.size(), total >> 10, multi >> 10,
		_mon(Performance.RENDER_TEXTURE_MEM_USED) >> 10, _mon(Performance.RENDER_BUFFER_MEM_USED) >> 10, _mon(Performance.RENDER_VIDEO_MEM_USED) >> 10])
	var figs: Array = []
	if hp is Vector3:
		for e in sc.get("ents") if sc.get("ents") is Array else []:
			if e.get("type", "") in ["foe", "qfoe", "npc", "beast"] and e.get("node") is Node3D and is_instance_valid(e.node):
				figs.append("%s %s %dm" % [e.type, e.get("id", "?"), int((e.pos as Vector3).distance_to(hp))])
	print("SURVEYDUMP %s figures %s" % [name, ", ".join(figs)])
	# What each figure asks to be drawn: its surfaces that can be seen, an overlay counted again.
	for e in sc.get("ents") if sc.get("ents") is Array else []:
		if e.get("node") is Node3D and is_instance_valid(e.node) and (e.pos as Vector3).distance_to(hp) < 70.0:
			print("SURVEYDUMP %s surfaces of %s %s: %s" % [name, e.type, e.get("wild", e.get("id", "?")), _surfaces(e.node)])
	if sc.get("hero") != null:
		print("SURVEYDUMP %s surfaces of the hero: %s" % [name, _surfaces(sc.hero)])
	var vp := get_viewport()
	print("SURVEYDUMP %s draws scene=%d shadows=%d screen=%d, shots in the air %d" % [name, vp.get_render_info(0, 2), vp.get_render_info(1, 2), vp.get_render_info(2, 2), sc.shots.flying.size() if sc.get("shots") != null else 0])
	for d: Array in [["mesh", by_mesh, 22], ["place", by_place, 30]]:
		var keys: Array = (d[1] as Dictionary).keys()
		keys.sort_custom(func(x, y): return int(d[1][x]) > int(d[1][y]))
		for i in mini(keys.size(), int(d[2])):
			print("SURVEYDUMP %s %s %s %dKB" % [name, d[0], keys[i], int(d[1][keys[i]]) >> 10])


## The meshes scripts keep in their static tables that nothing in the tree draws: they stay in video memory all the same.
func _survey_kept(name: String, seen: Dictionary) -> void:
	for dir: String in ["res://scripts/", "res://land/"]:
		# The phone export doesn't mount the optional land pack.
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd") or not ResourceLoader.has_cached(dir + file):
				continue
			var scr := load(dir + file) as Script
			for prop in scr.get_property_list():
				var v: Variant = scr.get(prop.name)
				if not (v is Dictionary or v is Array):
					continue
				var got := {}
				_meshes_in(v, got, 0)
				var idle := 0
				var all := 0
				var n := 0
				for m: Mesh in got:
					all += _mesh_bytes(m)
					if not seen.has(m):
						idle += _mesh_bytes(m)
						n += 1
				if idle > 50000:
					print("SURVEYDUMP %s kept %s.%s %d meshes, idle %dKB of %dKB" % [name, file, prop.name, n, idle >> 10, all >> 10])


func _meshes_in(v: Variant, got: Dictionary, deep: int) -> void:
	if v is Mesh:
		got[v] = true
	elif v is MultiMesh and (v as MultiMesh).mesh != null:
		got[(v as MultiMesh).mesh] = true
	elif deep < 5 and v is Dictionary:
		for k: Variant in v:
			_meshes_in(k, got, deep + 1)
			_meshes_in(v[k], got, deep + 1)
	elif deep < 5 and v is Array:
		for x: Variant in v:
			_meshes_in(x, got, deep + 1)
	elif v is PackedScene and deep < 5:
		var st := (v as PackedScene).get_state()
		for i in st.get_node_count():
			for j in st.get_node_property_count(i):
				_meshes_in(st.get_node_property_value(i, j), got, 5)


func _surfaces(n: Node3D) -> String:
	var out := {}
	var sum := 0
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		if g is MeshInstance3D and (g as MeshInstance3D).mesh != null and g.is_visible_in_tree():
			var k := (g as MeshInstance3D).mesh.get_surface_count() * (2 if g.material_overlay != null else 1)
			for i in (g as MeshInstance3D).mesh.get_surface_count():
				var m := (g as MeshInstance3D).get_active_material(i)
				if m != null and m.next_pass != null:
					k += 1
			sum += k
			out[str(g.get_parent().name) + "/" + str(g.name)] = k
	return "%d %s" % [sum, out]

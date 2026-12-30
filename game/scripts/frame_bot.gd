extends Node
## Debug only: where the game's own time in a frame goes, standing in play on the land. `--frame-parts --at=x,z[,yaw]`, made by perf.gd.
## Prints FRAMEPART lines, in milliseconds a frame: all the scripts together, the drawing of the menus' shapes, the engine's
## own work; then each script with it switched off in turn, and the parts of the land's frame, called by themselves.
##   node tools/check.js --probe "--frame-parts --at=180,-196,0" --timeout=100 --until="FRAMEPART done"

const SETTLE := 14.0
const FRAMES := 14

class Mark extends Node:
	var at := 0
	func _process(_d: float) -> void:
		at = Time.get_ticks_usec()

var _a := Mark.new()
var _z := Mark.new()
var _sum := PackedFloat64Array([0.0, 0.0, 0.0])
var _n := 0
var _pre := 0


func _init() -> void:
	Run.no_save = true
	Run.title_seen = true


func _ready() -> void:
	Run.data = Run.defaults()
	Run.data.skills_seeded = true
	Run.data.tutorial_done = true
	_a.process_priority = -1000000
	_z.process_priority = 1000000
	add_child(_a)
	add_child(_z)
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void:
		_sum[0] += _z.at - _a.at
		_sum[1] += _pre - _z.at
		_sum[2] += Time.get_ticks_usec() - _pre
		_n += 1)
	_go()


func _mean(frames := FRAMES) -> PackedFloat64Array:
	await get_tree().process_frame
	_sum.fill(0.0)
	_n = 0
	for i in frames:
		await get_tree().process_frame
	var m := PackedFloat64Array()
	for v in _sum:
		m.append(v / maxf(_n, 1.0) / 1000.0)
	return m


func _go() -> void:
	await get_tree().create_timer(SETTLE).timeout
	var ow: Node = get_tree().current_scene
	var m := await _mean(40)
	print("FRAMEPART all scripts=%.2f shapes=%.2f engine=%.2f started=%s screen=%s cut=%s" % [m[0], m[1], m[2], ow.started, ow.hud.screen, get_tree().paused])
	for w in [["hud", ow.hud]]:
		var on := await _mean()
		w[1].visible = false
		var off := await _mean()
		w[1].visible = true
		print("FRAMEPART hide %s scripts=%.2f shapes=%.2f engine=%.2f" % [w[0], on[0] - off[0], on[1] - off[1], on[2] - off[2]])
	var d := 0.016
	for c in [["Look.tick", func() -> void: preload("res://scripts/look.gd").tick(ow)], ["publish", func() -> void: ow.remotes._publish(d)], ["hints", func() -> void: ow.hints.tick(d)], ["remotes", func() -> void: ow.remotes._tick_remote(d)], ["chunks", func() -> void: ow.terrain._update_chunks()],
			["light", func() -> void: ow.sky._apply_light(0.01)], ["elflamps", func() -> void: ow.elflamps.frame(d)], ["survey", func() -> void: ow.survey.frame(d)], ["move", func() -> void: ow.mover._move_hero(d)],
			["camera", func() -> void: ow.mover._update_camera(d)], ["shots", func() -> void: ow.shots.tick(d)], ["gather", func() -> void: ow.interaction._tick_gather(d)],
			["surroundings", func() -> void: ow.interaction._check_surroundings(d)], ["loot", func() -> void: ow.loot.tick(d)], ["guide", func() -> void: ow.guide.tick(d)],
			["walkers", func() -> void: ow.places._tick_walkers(d)], ["weather", func() -> void: ow.sky._tick_weather(d)], ["booky", func() -> void: ow.booky.refresh()], ["hud", func() -> void: ow.hud._process(d)]]:
		var name_: String = c[0]
		if name_ in ["elflamps", "survey", "shots", "loot", "guide", "hints"] and ow.get(name_) == null:
			continue
		var t := Time.get_ticks_usec()
		for i in 40:
			(c[1] as Callable).call()
		print("FRAMEPART call %s %.3f" % [name_, (Time.get_ticks_usec() - t) / 40000.0])
	# The drawing of the play screen, piece by piece: only allowed while the HUD draws itself.
	var h: Node = ow.hud
	var b: Dictionary = h._buttons()
	var pieces := [["all", func() -> void: h.explore.draw(h.size)], ["map", func() -> void: h._part("mini").draw()], ["text", func() -> void: h._text("Combat 12     Total level 40", Vector2(58, 80), 18, Color.WHITE, false)],
			["seal", func() -> void: h.explore._seal(b.bag, "bag", "Bag", "I")], ["stroke", func() -> void: h.explore.InkUi.stroke(h, Rect2(24, 14, 372, 48), h.explore.InkUi.NAVY, 3)],
			["dash", func() -> void: h.explore._draw_dash(b.dash)], ["guide line", func() -> void: ow.guide.line()], ["guide cue", func() -> void: ow.guide.cue()], ["hints", func() -> void: if ow.hints != null: ow.hints.draw(h)],
			["shots", func() -> void: if ow.shots != null: ow.shots.draw(h)], ["elflamps", func() -> void: if ow.elflamps != null: ow.elflamps.draw(h)], ["prompt", func() -> void: ow.prompt()], ["clan", func() -> void: h.explore._draw_clan()],
			["map: about", func() -> void: h._part("mini").about(ow, 45.0)], ["map: route", func() -> void: ow.guide.map_route()]]
	h.draw.connect(func() -> void:
		for c: Array in pieces:
			var t := Time.get_ticks_usec()
			for i in 10:
				(c[1] as Callable).call()
			print("FRAMEPART draw %s %.3f" % [c[0], (Time.get_ticks_usec() - t) / 10000.0])
		, CONNECT_ONE_SHOT)
	h.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	for sk: Skeleton3D in get_tree().root.find_children("*", "Skeleton3D", true, false):
		var skins := {}
		var line := ""
		for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
			var ref := mi.get_skin_reference()
			if ref == null: continue
			skins[ref.get_skeleton()] = 1
			var v := 0
			if mi.mesh != null:
				for i in mi.mesh.get_surface_count(): v += mi.mesh.surface_get_array_len(i) if mi.mesh is ArrayMesh else 0
			line += " %s:%s:%d" % [mi.name.left(10), "V" if mi.is_visible_in_tree() else "h", v]
		var cam := get_viewport().get_camera_3d()
		print("FRAMESKEL %s bones=%d d=%.0f vis=%s skins=%d%s" % [sk.get_path().get_concatenated_names().right(46), sk.get_bone_count(), sk.global_position.distance_to(cam.global_position), sk.is_visible_in_tree(), skins.size(), line.left(400)])
	var by := {}
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n == self or n == _a or n == _z or not (n.is_processing() or n is AnimationMixer and (n as AnimationMixer).active):
			continue
		var k: String = n.get_script().resource_path.get_file() if n.get_script() != null else n.get_class()
		if not by.has(k):
			by[k] = []
		by[k].append(n)
	for k: String in by:
		var on := await _mean()
		for n: Node in by[k]:
			if is_instance_valid(n):
				n.set_process(false)
				if n is AnimationMixer:
					(n as AnimationMixer).active = false
		var off := await _mean()
		for n in by[k]:
			if is_instance_valid(n):
				n.set_process(true)
				if n is AnimationMixer:
					(n as AnimationMixer).active = true
		print("FRAMEPART off %s x%d scripts=%.2f shapes=%.2f engine=%.2f" % [k, by[k].size(), on[0] - off[0], on[1] - off[1], on[2] - off[2]])
	# The figures' share, by what they wear: each kind of mesh left out in turn (a bent mesh is bent again every frame it is seen).
	for kind: String in ["MJInk", "InkShade", "MaskLight", "MJMerged"]:
		var worn: Array = get_tree().root.find_children(kind, "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return (m as MeshInstance3D).is_visible_in_tree() and (m as MeshInstance3D).mesh != null)
		var on := await _mean()
		for w: Node in worn:
			if is_instance_valid(w):
				RenderingServer.instance_set_visible((w as MeshInstance3D).get_instance(), false)
		var off := await _mean()
		for w in worn:
			if is_instance_valid(w):
				RenderingServer.instance_set_visible((w as MeshInstance3D).get_instance(), true)
		print("FRAMEPART without %s x%d scripts=%.2f shapes=%.2f engine=%.2f" % [kind, worn.size(), on[0] - off[0], on[1] - off[1], on[2] - off[2]])
	print("FRAMEPART done")

extends Node
## The desktop build's self-tests (desk.gd loads this only when a game argument asks). PADTEST ok or FAIL lines.
## `--padtest`: no gamepad can be plugged into the build machine, so this sends pad 0's events through the engine's
## input (Input.parse_input_event) and checks what the game did with them.

var _fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _btn(i: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = i
	e.pressed = down
	Input.parse_input_event(e)


func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func _tap(i: JoyButton) -> void:
	_btn(i, true)
	await _wait(0.15)
	_btn(i, false)
	await _wait(0.25)


func _say(what: String, ok: bool) -> void:
	_fails += int(not ok)
	print("PADTEST %s %s" % ["ok" if ok else "FAIL", what])


## `--skiptest` (with `--update-url=` naming a slow server): a click on the banner's SKIP stops the download, deletes
## the half-written file and is not also a click on the game (the title stays up).
func _skip() -> void:
	var desk: Node = get_node("/root/Desk")
	var up: Node = desk.update
	for i in 100:
		if up.state == "downloading":
			break
		await _wait(0.1)
	await _wait(1.0)
	_say("downloading (%.0f%%)" % (up.progress() * 100.0), up.state == "downloading" and FileAccess.file_exists(up._part))
	var b: Control = desk.ui._banner_buttons.get_child(0)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = get_tree().root.get_final_transform() * b.get_global_rect().get_center()
		e.global_position = e.position
		Input.parse_input_event(e)
		await _wait(0.2)
	await _wait(0.5)
	_say("SKIP stops the download (state=%s)" % up.state, up.state == "idle" and not FileAccess.file_exists(up._part))
	_say("the banner is gone", not desk.ui._banner.visible)
	_say("the click did not reach the game", get_tree().current_scene.get("started") == false)
	print("PADTEST done fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _run() -> void:
	if "--skiptest" in OS.get_cmdline_user_args():
		_skip()
		return
	var desk: Node = get_node("/root/Desk")
	await _wait(3.0)
	var w := get_tree().current_scene
	print("PADTEST title started=%s" % str(w.get("started")))
	await _tap(JOY_BUTTON_A)
	await _wait(1.0)
	_say("A begins the game", w.get("started") == true)
	# A new game opens on a cutscene: Start (Escape) skips it.
	var hud: Node = w.get("hud")
	await _wait(1.5)
	for i in 3:
		await _tap(JOY_BUTTON_START)
		await _wait(1.0)
	_say("Start skips the opening", hud.is_visible_in_tree())
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(0.4)
	_say("left stick walks (stick=%s)" % str(w.get("stick")), (w.get("stick") as Vector2).y < -0.9)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _wait(0.2)
	_say("letting go stops", w.get("stick") == Vector2.ZERO)
	var yaw := float(w.get("cam_yaw"))
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(0.5)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_say("right stick turns the camera (%.2f)" % (float(w.get("cam_yaw")) - yaw), float(w.get("cam_yaw")) < yaw - 0.5)
	# A stick held at an end from the moment the pad is found (a stuck stick, a wheel or flight stick taken for a pad)
	# does nothing until it has been seen at rest (desk_pad.gd _armed).
	var pad: Node = desk.get("pad")
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	_axis(JOY_AXIS_LEFT_X, -1.0)
	await _wait(0.1)
	if pad != null:
		pad.get("_armed").clear()
	yaw = float(w.get("cam_yaw"))
	await _wait(0.5)
	_say("a stick stuck from the start turns nothing (%.2f)" % (float(w.get("cam_yaw")) - yaw), pad != null and absf(float(w.get("cam_yaw")) - yaw) < 0.01)
	_say("nor walks (stick=%s)" % str(w.get("stick")), (w.get("stick") as Vector2).length() < 0.01)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await _wait(0.2)
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(0.4)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_say("once seen at rest it turns the camera again (%.2f)" % (float(w.get("cam_yaw")) - yaw), float(w.get("cam_yaw")) < yaw - 0.3)
	await _tap(JOY_BUTTON_Y)
	_say("Y opens the bag (screen=%s)" % str(hud.get("screen")), str(hud.get("screen")) == "bag")
	await _tap(JOY_BUTTON_B)
	_say("B closes it", str(hud.get("screen")) == "")
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	_say("LB opens the map", str(hud.get("screen")) == "map")
	# The pointer: the d-pad shows it; A taps where it is. Put on the map's SETTINGS button, A opens the settings.
	await _tap(JOY_BUTTON_DPAD_LEFT)
	_say("the d-pad shows the pointer", desk.pad.pointer)
	desk.pad._ptr = (hud.get("map")._quality_rect() as Rect2).get_center()
	await _tap(JOY_BUTTON_A)
	_say("A clicks at the pointer (settings open)", desk.ui.is_open())
	var q0: String = desk.settings.quality
	await _tap(JOY_BUTTON_A)
	_say("A on a settings row steps it (%s to %s)" % [q0, desk.settings.quality], desk.settings.quality != q0)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	var f0: bool = desk.settings.fullscreen
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_say("down then right steps the next row (full screen)", desk.settings.fullscreen != f0)
	await _tap(JOY_BUTTON_DPAD_LEFT)
	await _tap(JOY_BUTTON_DPAD_UP)
	desk.set_value("quality", q0)
	desk.apply(true)
	desk.save()
	await _tap(JOY_BUTTON_B)
	_say("B closes the settings", not desk.ui.is_open())
	await _tap(JOY_BUTTON_START)
	_say("Start closes the map", str(hud.get("screen")) == "")
	# The build wheel: the right stick pressed in and held opens it, flicked it chooses, let go it is picked; X places.
	Run.data.mats["oak_log"] = 40
	w.hero_pos = Vector3(58, w.walk_y(58, 24), 24)
	await _wait(1.0)
	_btn(JOY_BUTTON_RIGHT_STICK, true)
	await _wait(0.4)
	var bld: Variant = w.get("build")
	_say("the right stick held opens the build wheel", bld != null and bld.wheel.on)
	if bld != null:
		for v in [[JOY_AXIS_RIGHT_Y, -0.6], [JOY_AXIS_RIGHT_X, -0.75], [JOY_AXIS_RIGHT_Y, -0.65]]:
			_axis(v[0], v[1])
			await _wait(0.15)
		var picks: String = str(bld.wheel.choice)
		_btn(JOY_BUTTON_RIGHT_STICK, false)
		await _wait(0.2)
		_axis(JOY_AXIS_RIGHT_X, 0.0)
		_axis(JOY_AXIS_RIGHT_Y, 0.0)
		await _wait(0.4)
		_say("a flick up and left picks a piece (choice %s, %s)" % [picks, bld.pick], bld.active and not bld.wheel.on and bld.pick in ["wall", "door"])
		var had: int = Run.data.builds.size()
		await _tap(JOY_BUTTON_X)
		_say("X places it (%s)" % str(bld.why_not(bld.plan().p)), Run.data.builds.size() == had + 1)
		_btn(JOY_BUTTON_RIGHT_STICK, true)
		await _wait(0.03)
		_btn(JOY_BUTTON_RIGHT_STICK, false)
		await _wait(0.3)
		_say("a tap of the right stick ends building", not bld.active)
	# A duel with the nearest foe on the land: the pad's duel buttons.
	var foe: Variant = null
	for e in w.get("ents"):
		if e.type == "foe" and e.node != null and (foe == null or (e.pos as Vector3).distance_to(w.hero.position) < (foe.pos as Vector3).distance_to(w.hero.position)):
			foe = e
	if foe == null:
		print("PADTEST no foe on the land: the duel buttons were not tried")
	else:
		w.duels._start_duel(foe)
		await _wait(1.0)
		var d: Node = w.get("duel")
		for i in 20:
			if d.started:
				break
			await _tap(JOY_BUTTON_A)
			await _wait(0.5)
		_say("A starts the duel", d.started)
		await _wait(1.5)
		_btn(JOY_BUTTON_A, true)
		await _wait(0.3)
		_say("A held blocks", d._block_wanted)
		_btn(JOY_BUTTON_A, false)
		await _wait(0.3)
		_say("A let go stops blocking", not d._block_wanted)
		await _tap(JOY_BUTTON_START)
		_say("Start pauses", d.paused)
		await _tap(JOY_BUTTON_START)
		_say("Start again goes on", not d.paused)
		# These only have to run without an error: what a swipe or a dodge does depends on the moment in the fight.
		await _tap(JOY_BUTTON_X)
		_axis(JOY_AXIS_RIGHT_Y, -1.0)
		await _wait(0.3)
		_axis(JOY_AXIS_RIGHT_Y, 0.0)
		await _tap(JOY_BUTTON_RIGHT_SHOULDER)
		_axis(JOY_AXIS_LEFT_X, -1.0)
		await _wait(0.3)
		_axis(JOY_AXIS_LEFT_X, 0.0)
		_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		await _wait(0.3)
		_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		await _tap(JOY_BUTTON_Y)
		await _tap(JOY_BUTTON_B)
		_say("swipe, flick, dodge, spell, super and ranged ran", is_instance_valid(d))
	print("PADTEST done fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)

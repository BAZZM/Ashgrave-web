extends Node
## The desktop build's gamepad (desk.gd adds this; docs/DESKTOP.md, "Gamepad"). The HUDs read keys and taps, so the
## pad is turned into those here and nothing in the game's own scripts knows about it:
## - the left stick is the walking stick (the world's `stick`, the one the touch stick writes); the right stick turns
##   the camera; in a duel a flick of the right stick is a swipe (an attack that way), a flick of the left a dodge;
## - the buttons are sent as the keys the HUDs already take (WORLD and DUEL below);
## - the d-pad moves a pointer (the mouse cursor) and A clicks where it is, which works every menu the mouse works.
##   The pointer is put away by the left stick, or by B.
## Nothing here runs while the settings screen is open: its buttons take the pad through the engine's ui_* actions.

const DEAD := 0.25
const FLICK := 0.7
const TURN := 2.6  # radians a second, the right stick held over
const POINTER := 620.0  # pixels a second (of the 720-line screen), the d-pad held
## Button to key, walking about (the land, the tower).
const WORLD := {
	JOY_BUTTON_A: KEY_SPACE, JOY_BUTTON_X: KEY_E, JOY_BUTTON_B: KEY_SHIFT, JOY_BUTTON_Y: KEY_I,
	JOY_BUTTON_LEFT_SHOULDER: KEY_M, JOY_BUTTON_RIGHT_SHOULDER: KEY_K, JOY_BUTTON_LEFT_STICK: KEY_J,
	JOY_BUTTON_RIGHT_STICK: KEY_B, JOY_BUTTON_START: KEY_ESCAPE, JOY_BUTTON_BACK: KEY_F10,
}
## Button to key in a duel. A is the block (held); X swipes (see _button).
const DUEL := {
	JOY_BUTTON_A: KEY_SPACE, JOY_BUTTON_Y: KEY_F, JOY_BUTTON_B: KEY_R,
	JOY_BUTTON_LEFT_SHOULDER: KEY_A, JOY_BUTTON_RIGHT_SHOULDER: KEY_D,
	JOY_BUTTON_DPAD_LEFT: KEY_A, JOY_BUTTON_DPAD_RIGHT: KEY_D,
	JOY_BUTTON_START: KEY_ESCAPE, JOY_BUTTON_BACK: KEY_F10,
}
## The triggers, as keys (a duel only): left the potion, right the spell.
const TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: KEY_Q, JOY_AXIS_TRIGGER_RIGHT: KEY_C}
const DPAD := {
	JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT,
	JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN,
}

var desk: Node
var pointer := false
var _ptr := Vector2(640, 360)
var _held := {}  # key -> true, for the keys this script holds down
var _walking := false
var _flick_r := false
var _flick_l := false
var _trig := {}
var _click := false
var _test := false  # `--padtest`: no pad is plugged in; pad 0's events are made by desk_test.gd
## Axes seen at rest (17 Dec 2026): an axis counts only once it has been read near its centre (the sticks) or let go (the
## triggers). A stick that drifts hard, or a device Windows lists as a joystick whose axes sit at an end (a wheel, a
## flight stick, some headsets), otherwise walked the hero or turned the camera on its own: the owner's camera kept
## swinging round while they held W, so the hero ran across the view. Cleared when a pad comes or goes.
var _armed := {}
var _pad := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_test = "--padtest" in OS.get_cmdline_user_args()
	Input.joy_connection_changed.connect(_on_pad)


func _on_pad(id: int, on: bool) -> void:
	print("DESK pad %d %s%s" % [id, Input.get_joy_name(id) if on else "off", " (known gamepad)" if on and Input.is_joy_known(id) else ""])
	_armed.clear()


## The pad to read: the first one the engine knows as a gamepad, else the first one there is.
func _pick_pad() -> int:
	if _test:
		return 0
	var pads := Input.get_connected_joypads()
	for id in pads:
		if Input.is_joy_known(id):
			return id
	return pads[0]


## An axis as it reads, or 0 until it has been seen at rest (within `rest` of 0).
func _axis(pad: int, axis: JoyAxis, rest := DEAD) -> float:
	var v := Input.get_joy_axis(pad, axis)
	if not _armed.has(axis):
		if absf(v) >= rest:
			return 0.0
		_armed[axis] = true
	return v


## The world scene (the land or the tower), or null.
func _world() -> Node:
	var s := get_tree().current_scene
	return s if s != null and s.get("stick") is Vector2 else null


## The duel in play, or null.
func _duel() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	if Run.is_duel(s):
		return s
	var d: Variant = s.get("duel")
	return d if Run.is_duel(d) else null


## True where the d-pad and A work the pointer in a duel too: before it starts, paused, and on its result.
func _duel_menu(d: Node) -> bool:
	return not bool(d.get("started")) or bool(d.get("paused")) or str(d.get("result")) != ""


func _key(code: Key, down: bool) -> void:
	if down == _held.has(code):
		return
	if down:
		_held[code] = true
	else:
		_held.erase(code)
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _release_all() -> void:
	for code in _held.keys():
		_key(code, false)
	if _click:
		_click = false
		_mouse(false)


func _mouse(pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = get_tree().root.get_final_transform() * _ptr
	e.global_position = e.position
	Input.parse_input_event(e)


func _input(event: InputEvent) -> void:
	if desk.ui.is_open():
		return
	var b := event as InputEventJoypadButton
	if b != null and (_test or b.device == _pad):
		_button(b.button_index, b.pressed)
		get_viewport().set_input_as_handled()


func _button(index: JoyButton, down: bool) -> void:
	var duel := _duel()
	var menu := duel == null or _duel_menu(duel)
	# The pointer: the d-pad shows it (moved in _process), A clicks, B puts it away.
	if menu and DPAD.has(index):
		if down and not pointer:
			pointer = true
			_ptr = get_viewport().get_mouse_position().clamp(Vector2.ZERO, get_viewport().get_visible_rect().size)
		return
	if pointer and menu and index == JOY_BUTTON_A:
		if down != _click:
			_click = down
			_mouse(down)
		return
	if pointer and index == JOY_BUTTON_B and down:
		pointer = false
		_key(KEY_ESCAPE, true)
		_key(KEY_ESCAPE, false)
		return
	if duel != null:
		if index == JOY_BUTTON_A and menu:
			# Enter starts the duel and leaves its result; the HUD takes it for nothing else.
			_key(KEY_ENTER, down)
		elif index == JOY_BUTTON_X:
			if down:
				duel.call("input_swipe", Vector2.RIGHT * 120.0)
		elif DUEL.has(index):
			_key(DUEL[index], down)
	elif WORLD.has(index):
		# With a screen open (the bag, the map...) B closes it, as Escape does.
		var hud: Variant = get_tree().current_scene.get("hud") if get_tree().current_scene != null else null
		var open: bool = hud is Node and str(hud.get("screen")) != ""
		_key(KEY_ESCAPE if open and index == JOY_BUTTON_B else WORLD[index], down)


func _process(delta: float) -> void:
	if Input.get_connected_joypads().is_empty() and not _test:
		# The pad is gone (unplugged, or asleep): nothing it held stays held, and the hero does not walk on.
		if not _held.is_empty() or _click or _walking:
			_release_all()
			_walk(_world(), Vector2.ZERO)
			_walking = false
		_trig.clear()
		_flick_r = false
		_flick_l = false
		return
	if desk.ui.is_open():
		_release_all()
		return
	var pad := _pick_pad()
	if pad != _pad:
		_pad = pad
		_armed.clear()
	var l := Vector2(_axis(pad, JOY_AXIS_LEFT_X), _axis(pad, JOY_AXIS_LEFT_Y))
	var r := Vector2(_axis(pad, JOY_AXIS_RIGHT_X), _axis(pad, JOY_AXIS_RIGHT_Y))
	var duel := _duel()
	var world := _world()
	if l.length() > DEAD and pointer and not _click:
		pointer = false
	if pointer:
		var d := Vector2.ZERO
		for i in DPAD:
			if Input.is_joy_button_pressed(pad, i):
				d += DPAD[i]
		if d != Vector2.ZERO:
			var size := get_viewport().get_visible_rect().size
			_ptr = (_ptr + d * POINTER * delta).clamp(Vector2.ZERO, size - Vector2.ONE)
			get_viewport().warp_mouse(_ptr)
	if duel != null:
		_walk(world, Vector2.ZERO)
		if not _duel_menu(duel):
			# A flick of the right stick is a swipe that way; of the left, a dodge. Each fires once until the stick is let go.
			if r.length() > FLICK and not _flick_r:
				_flick_r = true
				duel.call("input_swipe", r.normalized() * 120.0)
			if absf(l.x) > FLICK and not _flick_l:
				_flick_l = true
				duel.call("input_dodge", -1 if l.x < 0.0 else 1)
			for axis in TRIGGERS:
				var on := _axis(pad, axis, 0.5) > 0.5
				if on != bool(_trig.get(axis, false)):
					_trig[axis] = on
					_key(TRIGGERS[axis], on)
		_flick_r = _flick_r and r.length() > FLICK * 0.6
		_flick_l = _flick_l and absf(l.x) > FLICK * 0.6
	elif world != null:
		_walk(world, l)
		var bld: Variant = world.get("build")
		if bld != null and (l.length() > DEAD or r.length() > DEAD) and bld.get("mouse") != null:
			bld.mouse = false  # the pad builds in front of the hero
		if bld != null and bld.get("wheel") != null and bld.wheel.on:
			bld.wheel.stick(r)
		elif absf(r.x) > DEAD and world.get("cam_yaw") != null:
			world.set("cam_yaw", float(world.get("cam_yaw")) - r.x * TURN * delta)
			world.set("look_cool", 2.5)


## The left stick as the world's walking stick. Zero is written once when it is let go, so the touch stick and the
## keys are not fought over.
func _walk(world: Node, v: Vector2) -> void:
	if world == null:
		return
	if v.length() > DEAD:
		_walking = true
		world.set("stick", v.limit_length(1.0))
	elif _walking:
		_walking = false
		world.set("stick", Vector2.ZERO)

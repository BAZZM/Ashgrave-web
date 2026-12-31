extends Node
## The desktop build's gamepad (desk.gd adds this; docs/DESKTOP.md, "Gamepad"). The HUDs read keys and taps, so the
## pad is turned into those here and nothing in the game's own scripts knows about it:
## - the left stick is the walking stick (the world's `stick`, the one the touch stick writes); the right stick turns
##   the camera; in a duel a flick of the right stick is a swipe (an attack that way), a flick of the left a dodge;
## - the buttons are sent as the keys the HUDs already take (WORLD and DUEL below);
## - on an open screen the d-pad or the left stick jumps a pointer (the mouse cursor, with a jade ring round it) from one
##   thing that can be pressed to the next (desk_spots.gd) and A clicks there; the right stick moves it freely; LB and RB
##   turn pages (or the mouse wheel); B closes. Where nothing is known to be pressable the d-pad moves it freely;
## - walking about, the d-pad is four keys of its own (LAND), Start puts the pointer on the row of seals along the top, and
##   while a raider or a guard is near (war_fight.gd's lock) the buttons are the fight's (FIGHT).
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
	JOY_BUTTON_START: KEY_ESCAPE, JOY_BUTTON_BACK: KEY_F10, JOY_BUTTON_LEFT_STICK: KEY_X,  # slip away
}
## The d-pad walking about: the clan, the moves, the job and a hint put away.
const LAND := {JOY_BUTTON_DPAD_UP: KEY_C, JOY_BUTTON_DPAD_LEFT: KEY_H, JOY_BUTTON_DPAD_RIGHT: KEY_T, JOY_BUTTON_DPAD_DOWN: KEY_N}
## The triggers walking about: left takes a built piece down, or a cannon's rope; right draws the bow. With a wound to mend left
## is the flask, as in a duel; and with a foe near or the bow drawn RB is the spell (`_arms`, overworld_shots.gd `pad_spell`).
const LAND_TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: KEY_X, JOY_AXIS_TRIGGER_RIGHT: KEY_R}
## A fight on the land (raids, War).
const FIGHT := {JOY_BUTTON_RIGHT_SHOULDER: KEY_K, JOY_BUTTON_LEFT_SHOULDER: KEY_F, JOY_BUTTON_Y: KEY_R, JOY_BUTTON_LEFT_STICK: KEY_L}
const FIGHT_TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: KEY_Q, JOY_AXIS_TRIGGER_RIGHT: KEY_J}
const Look := preload("res://scripts/look.gd")
const Spots := preload("res://scripts/desk_spots.gd")
const AIM := 620.0  # the same with the bow drawn, in the mouse's own measure
const FREE := 760.0  # pixels a second, the pointer under the right stick
const AGAIN := 0.32  # seconds a direction is held before it jumps again, then every THEN
const THEN := 0.13
## The triggers, as keys (a duel): left the potion, right the spell.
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
var _down := {}  # button -> the key it was sent as, so letting go sends the same one
var _on_screen := ""
var _new := 0  # frames left in which a screen that has just opened puts the pointer on its first thing
var _way := Vector2.ZERO
var _way_t := 0.0
var _ring: Control
var _test := false  # `--padtest`: no pad is plugged in; pad 0's events are made by desk_test.gd
## Axes seen at rest (17 Dec 2026): an axis counts only once it has been read near its centre (the sticks) or let go (the
## triggers). A stick that drifts hard, or a device Windows lists as a joystick whose axes sit at an end (a wheel, a
## flight stick, some headsets), otherwise walked the hero or turned the camera on its own: the owner's camera kept
## swinging round while they held W, so the hero ran across the view. Cleared when a pad comes or goes.
var _armed := {}
var _pad := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_test = ["--padtest", "--menutest", "--lanterntest"].any(func(a: String) -> bool: return a in OS.get_cmdline_user_args())
	Input.joy_connection_changed.connect(_on_pad)
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(func() -> void:
		_ring.draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 40, Color("#0D0F1A"), 7.0, true)
		_ring.draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 40, Color("#3FE0B0"), 3.5, true))
	layer.add_child(_ring)
	_ring.visible = false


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


## The land's or the tower's HUD while it is the one that takes input, or null.
func _hud() -> Control:
	var s := get_tree().current_scene
	var h: Variant = s.get("hud") if s != null else null
	if get_tree().paused:
		return null  # a cutscene plays over it (cutscene.gd): Start skips that, A goes on
	# In the Lantern House the HUD is hidden with the land, and still says which screen is open.
	return h if h is WorldHud and (h.is_visible_in_tree() or h.screen == "lantern") and _duel() == null else null


## Whether a fight on the land has the hero locked on someone.
func _fighting() -> bool:
	var w := _world()
	for k in ["raid", "war"]:
		var r: Variant = w.get(k) if w != null else null
		if r != null and r.get("fight") != null and str(r.fight.get("lock")) != "":
			return true
	return false


## The bow, spell and flask outside a duel, on the land or under a roof; null when they are put away (a raid, War, building).
func _arms() -> Variant:
	var h := _hud()
	if h == null or h.screen != "" or _fighting() or h.world.get("build") != null and h.world.build.active:
		return null
	var s: Variant = h._shots()
	return null if s == null or s.off() else s


func _aimed() -> bool:
	var s: Variant = _arms()
	return s != null and s.feel != null and s.feel.on()


func _land_triggers() -> Dictionary:
	if _fighting():
		return FIGHT_TRIGGERS
	var s: Variant = _arms()
	return {JOY_AXIS_TRIGGER_LEFT: KEY_Q, JOY_AXIS_TRIGGER_RIGHT: KEY_R} if s != null and s.lost > 0.0 else LAND_TRIGGERS


## The points the pointer may jump between now.
func _spots() -> Array:
	var h := _hud()
	return Spots.of(h) if h != null else []


func _point(to: Vector2) -> void:
	var size := get_viewport().get_visible_rect().size
	var e := InputEventMouseMotion.new()
	e.device = Look.PAD_DEVICE
	e.relative = to - _ptr
	_ptr = to.clamp(Vector2.ZERO, size - Vector2.ONE)
	e.position = get_tree().root.get_final_transform() * _ptr
	e.global_position = e.position
	Look.pad_used()
	Look.pad_to = _ptr
	if DisplayServer.get_name() != "headless":
		get_viewport().warp_mouse(_ptr)
	Input.parse_input_event(e)


func _wheel(step: int) -> void:
	for on in [true, false]:
		var e := InputEventMouseButton.new()
		e.device = Look.PAD_DEVICE
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if step > 0 else MOUSE_BUTTON_WHEEL_UP
		e.pressed = on
		e.position = get_tree().root.get_final_transform() * _ptr
		e.global_position = e.position
		Input.parse_input_event(e)


func _key(code: Key, down: bool) -> void:
	if down == _held.has(code):
		return
	if down:
		_held[code] = true
	else:
		_held.erase(code)
	var e := InputEventKey.new()
	e.device = Look.PAD_DEVICE
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _release_all() -> void:
	_down.clear()
	for code in _held.keys():
		_key(code, false)
	if _click:
		_click = false
		_mouse(false)


func _mouse(pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	Look.pad_used()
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
	var hud := _hud()
	var walking: bool = hud != null and hud.world.started and hud.screen == ""
	if not down and index == JOY_BUTTON_A and _click:
		_click = false  # let go wherever the pointer is by now: the press may have closed the screen
		_mouse(false)
		return
	if not down and _down.has(index):
		_key(_down[index], false)
		_down.erase(index)
		return
	if walking and not pointer and DPAD.has(index) and hud.world.is_land:
		_send(LAND[index], index, down)
		return
	if walking and index == JOY_BUTTON_START:
		var w: Node = hud.world
		var busy: bool = w.get("build") != null and w.build.active or w.get("clan") != null and w.clan.planting
		if not down:
			return
		if pointer:
			pointer = false
		elif busy:
			_send(KEY_ESCAPE, index, down)
		else:
			pointer = true
			_point(Spots.of(hud)[0])
		return
	if walking and _fighting() and FIGHT.has(index):
		_send(FIGHT[index], index, down)
		return
	if walking and down and not pointer and index == JOY_BUTTON_RIGHT_SHOULDER and _arms() != null and _arms().pad_spell():
		_send(KEY_F, index, down)
		return
	if hud != null and hud.screen != "" and index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		var step := -1 if index == JOY_BUTTON_LEFT_SHOULDER else 1
		if down and not Spots.turn(hud, step):
			_wheel(step)
		return
	# The pointer: the d-pad shows it (moved in _process), A clicks, B puts it away.
	if menu and DPAD.has(index):
		if down and not pointer:
			pointer = true
			_ptr = get_viewport().get_mouse_position().clamp(Vector2.ZERO, get_viewport().get_visible_rect().size)
			var spots := _spots()
			if not spots.is_empty():
				_way = Vector2.INF  # this press only shows it
				_point(spots[0])
		return
	if pointer and menu and index == JOY_BUTTON_A:
		if down and not _click:
			_click = true
			_mouse(true)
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
			_send(DUEL[index], index, down)
	elif WORLD.has(index):
		# With a screen open (the bag, the map...) B closes it, as Escape does.
		var open: bool = hud != null and hud.screen != ""
		_send(KEY_ESCAPE if open and index == JOY_BUTTON_B else WORLD[index], index, down)


## A button as a key, remembered until it is let go.
func _send(code: Key, index: JoyButton, down: bool) -> void:
	if down:
		_down[index] = code
	else:
		_down.erase(index)
	_key(code, down)


## The pointer on an open screen: jumps while the d-pad or the left stick is held, free under the right stick.
func _steer(pad: int, l: Vector2, r: Vector2, delta: float) -> void:
	if r.length() > DEAD:
		_point(_ptr + r * FREE * delta)
		return
	var d := Vector2.ZERO
	for i in DPAD:
		if Input.is_joy_button_pressed(pad, i):
			d += DPAD[i]
	var spots := _spots()
	if spots.is_empty():
		if d != Vector2.ZERO:
			_point(_ptr + d.normalized() * POINTER * delta)
		return
	var h := _hud()
	if d == Vector2.ZERO and l.length() > 0.55 and h != null and (h.screen != "" or not h.world.started):
		d = l
	if d != Vector2.ZERO:
		d = Vector2(signf(d.x), 0) if absf(d.x) > absf(d.y) else Vector2(0, signf(d.y))
	if d == Vector2.ZERO:
		_way = d
		return
	if _way == Vector2.INF:
		return
	_way_t -= delta
	if d != _way or _way_t <= 0.0:
		_way_t = THEN if d == _way else AGAIN
		_way = d
		_point(Spots.next(spots, _ptr, d))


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
	if l.length() > DEAD or r.length() > DEAD:
		Look.pad_used()
	var hud := _hud()
	var screen: String = hud.screen if hud != null else ""
	var shown: String = Spots.page(hud) if hud != null else ""
	if shown != _on_screen:
		# A screen opened with the pad starts with the pointer on its first thing; closed, the pointer goes.
		_on_screen = shown
		pointer = screen != "" and Look.pad()
		_way = Vector2.INF  # the press that opened it is not also a jump
		_new = 3
	if _new > 0 and pointer:
		_new -= 1  # a screen may lay itself out as it is first drawn (the map does)
		if not _spots().is_empty():
			_point(_spots()[0])
	if hud != null and screen == "" and hud.world.started and l.length() > DEAD and pointer and not _click:
		pointer = false
	if pointer and not Look.pad():
		pointer = false  # the mouse or the keys took over
	if pointer:
		_steer(pad, l, r, delta)
	_ring.visible = pointer
	_ring.position = _ptr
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
			_triggers(pad, TRIGGERS)
		_flick_r = _flick_r and r.length() > FLICK * 0.6
		_flick_l = _flick_l and absf(l.x) > FLICK * 0.6
	elif world != null:
		_walk(world, l if screen == "" else Vector2.ZERO)
		if screen == "":
			_triggers(pad, _land_triggers())
		var bld: Variant = world.get("build")
		if bld != null and (l.length() > DEAD or r.length() > DEAD) and bld.get("mouse") != null:
			bld.mouse = false  # the pad builds in front of the hero
		if bld != null and bld.get("wheel") != null and bld.wheel.on:
			bld.wheel.stick(r)
		elif _aimed() and not pointer:
			if r.length() > DEAD:
				_arms().feel.look(r * r.length() * AIM * delta)  # the bow's own view, up and down too (bow_feel.gd)
		elif absf(r.x) > DEAD and not pointer and world.get("cam_yaw") != null:
			world.set("cam_yaw", float(world.get("cam_yaw")) - r.x * TURN * delta)
			world.set("look_cool", 2.5)


## The triggers as keys, by one of the tables above; a key pressed under one table is let go under any.
func _triggers(pad: int, keys: Dictionary) -> void:
	for axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		var on := _axis(pad, axis, 0.5) > 0.5
		if on == _trig.has(axis):
			continue
		if on:
			_trig[axis] = keys.get(axis, KEY_NONE)
			if _trig[axis] != KEY_NONE:
				_key(_trig[axis], true)
		else:
			if _trig[axis] != KEY_NONE:
				_key(_trig[axis], false)
			_trig.erase(axis)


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

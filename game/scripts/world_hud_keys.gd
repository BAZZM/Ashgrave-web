extends RefCounted

## A page used with the keyboard alone (world_hud.gd asks this first): the arrows jump a jade ring between the things that
## can be pressed (desk_spots.gd, the gamepad's own list), Enter, Space or E press the one it is on, Page Up and Page Down
## turn pages. It shows from the first arrow and goes with the mouse. A conversation has keys of its own (world_hud_talk.gd).

const Look := preload("res://scripts/look.gd")
const Spots := preload("res://scripts/desk_spots.gd")
const WAYS := {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}

var h: WorldHud
var on := false
var at := Vector2.ZERO
var _screen := ""  # the page the ring was put on


func _init(hud: WorldHud) -> void:
	h = hud


## True when it took the event.
func input(event: InputEvent) -> bool:
	if not event is InputEventKey:
		if on and (event is InputEventMouse or event is InputEventScreenTouch):
			on = false
			h.queue_redraw()
		return false
	if not event.pressed or event.device == Look.PAD_DEVICE or h.screen in ["", "talk"] or h.desk() != null and h.desk().ui.is_open():
		return false
	if WAYS.has(event.keycode):
		var spots: Array = Spots.of(h)
		if spots.is_empty():
			return false
		_go(Spots.next(spots, at, WAYS[event.keycode]) if shown() else spots[0])
		return true
	if event.echo:
		return false
	if event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		var step := -1 if event.keycode == KEY_PAGEUP else 1
		if not Spots.turn(h, step) and h.screen in ["bag", "shop", "store"] and Look.cel():
			h.gear.turn(step)
		h.queue_redraw()
		return true
	# While a clan is being named, E and Space are letters.
	var naming: bool = h.screen == "clan" and not h.world.clans().has()
	if shown() and (event.keycode in [KEY_ENTER, KEY_KP_ENTER] or event.keycode in [KEY_E, KEY_SPACE] and not naming):
		_press()
		return true
	return false


func shown() -> bool:
	return on and h.screen == _screen


func _go(to: Vector2) -> void:
	on = true
	_screen = h.screen
	at = to
	if h.screen in ["bag", "shop", "store"] and Look.cel():
		h.gear.hover(at)
	h.queue_redraw()


func _press() -> void:
	h._press(0, at)
	h.queue_redraw()
	if h.screen in ["", "talk"]:
		on = false
		return
	var spots: Array = Spots.of(h)
	if spots.is_empty():
		on = false
	elif h.screen != _screen:
		_go(spots[0])
	elif not spots.any(func(s: Vector2) -> bool: return s.distance_to(at) < 4.0):
		# What it was on has gone (the last page's NEXT, a thing sold): the nearest one left.
		var near: Vector2 = spots[0]
		for s: Vector2 in spots:
			if s.distance_to(at) < near.distance_to(at):
				near = s
		_go(near)


func draw() -> void:
	if shown():
		h.draw_arc(at, 27.0, 0.0, TAU, 40, Color("#0D0F1A"), 7.0, true)
		h.draw_arc(at, 27.0, 0.0, TAU, 40, Color("#3FE0B0"), 3.5, true)

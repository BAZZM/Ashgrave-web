extends CanvasLayer
## Lazy entry from the village. Keep the loaded world intact behind a separate camera.
const Look := preload("res://scripts/look.gd")
var ow
var house
var button := Button.new()
var prior_mode

func _init(world) -> void:
	ow = world
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	button.text = label()
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size",18)
	button.add_theme_color_override("font_color",Color("ffdc95"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101927ef")
	style.border_color = Color("b99456")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	button.add_theme_stylebox_override("normal",style)
	button.size = Vector2(190,38)
	button.hide()
	add_child(button)
	button.pressed.connect(enter)

## The key is named only while keys are what is used: a thumb taps it, a pad goes along the seals to it (desk_spots.gd).
func label() -> String:
	return "Lantern House" if Look.touch() or Look.pad() else "L   Lantern House"

## Under the minimap whatever its size (V), or where it would be while it is put away.
func place(wide: float) -> Vector2:
	var mini = ow.hud._part("mini")
	var w := button.size.x
	if not mini.shown():
		return Vector2(wide-22-w,118)
	var mid: Vector2 = mini.centre()
	return Vector2(minf(mid.x-w/2,wide-22-w),mid.y*2-118+24)

## The HUD's own point for the pad, or none while the button is away.
func spot() -> Array:
	return [button.position+button.size/2] if available() else []

## A raid's or the shared war's fight has L for its slam, a cutscene and the settings screen have every key.
func _busy() -> bool:
	var desk: Node = ow.hud.desk()
	return get_tree().paused or (ow.raid!=null and ow.raid.on()) or (desk!=null and desk.ui!=null and desk.ui.is_open())

func available() -> bool:
	return not house and ow.started and ow.war==null and ow.duel==null and not ow._leaving and ow.hud.visible and ow.hud.screen=="" and not ow.get_meta("racing",false) and Vector2(ow.hero_pos.x,ow.hero_pos.z).distance_to(Land.VILLAGE)<Land.VILLAGE_R and not _busy()

func _process(_dt: float) -> void:
	var dims := get_viewport().get_visible_rect().size
	if house:
		var factor := minf(dims.x/1280.0,dims.y/720.0)
		house.scale = Vector2.ONE*factor
		house.position = (dims-house.size*factor)/2
	else:
		button.visible = available()
		if button.visible:
			button.text = label()
			button.position = place(dims.x)

func _input(event: InputEvent) -> void:
	if house and event is InputEventKey and event.pressed and event.echo:
		if house.key(event):
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if house and event.keycode==KEY_ESCAPE:
			house.back()
			get_viewport().set_input_as_handled()
		elif house and house.key(event):
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_L and available():
			enter()
			get_viewport().set_input_as_handled()

func enter() -> void:
	if not available():
		return
	house = load("res://scripts/lantern_house.gd").new()
	prior_mode = ow.process_mode
	ow.hud.screen = "lantern"
	# The land hears nothing while it is put away, not even a thumb let go: no walk may be left running.
	ow.hud._stick_touch = -1
	ow.hud._look_touch = -1
	ow.stick = Vector2.ZERO
	ow.process_mode = Node.PROCESS_MODE_DISABLED
	ow.hide()
	ow.hud.hide()
	button.hide()
	house.depart.connect(leave)
	add_child(house)
	_process(0)

func leave() -> void:
	house.queue_free()
	house = null
	ow.hud.screen = ""
	ow.hud.show()
	ow.show()
	ow.process_mode = prior_mode

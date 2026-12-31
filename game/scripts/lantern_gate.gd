extends CanvasLayer
## Lazy entry from the village. Keep the loaded world intact behind a separate camera.
var ow
var house
var button := Button.new()
var prior_mode

func _init(world) -> void:
	ow = world
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	button.text = "L   Lantern House"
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

func available() -> bool:
	return not house and ow.started and ow.war==null and ow.duel==null and not ow._leaving and ow.hud.visible and ow.hud.screen=="" and not ow.get_meta("racing",false) and Vector2(ow.hero_pos.x,ow.hero_pos.z).distance_to(Land.VILLAGE)<Land.VILLAGE_R

func _process(_dt: float) -> void:
	var dims := get_viewport().get_visible_rect().size
	if house:
		var factor := minf(dims.x/1280.0,dims.y/720.0)
		house.scale = Vector2.ONE*factor
		house.position = (dims-house.size*factor)/2
	else:
		button.position = Vector2(dims.x-212,342)
		button.visible = available()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if house and event.keycode==KEY_ESCAPE:
			house.back()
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

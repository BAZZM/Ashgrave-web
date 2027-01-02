extends Node
## Lazy entry from the village. Keep the loaded world intact behind a separate camera.
## The house is a pack of its own (tools/build.py LANTERN_FILES; docs/PERF_BUDGET.md, "The Lantern House's pack"): the page fetches it
## the first time the door is opened (index.html `__ag.lantern`), this waits for it at the Door and mounts it. Off the web it is
## always here. No script of the core may preload anything of the house.
const Look := preload("res://scripts/look.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const HOUSE := "res://scripts/lantern_house.gd"
const SHARED := "res://land/lantern_shared.gd"  # the table of a sealed realm's own people, in the same room (desktop: the land's pack)
const PATIENCE := 20.0  # longer than this and the player may turn back, or ask again
var ow
var house
var button := Button.new()
var prior_mode
var owed := false  # a hand of an earlier visit was cut off and only the house's rules can finish it (lantern_book.gd)
var owed_at := 0.0


## The wait at the door, and what to do when nobody opens. It stands in for the house, so it answers what the house does.
class Door extends Control:
	signal depart
	signal knock
	var failed := false
	var t := 0.0

	func _ready() -> void:
		size = Vector2(1280,720)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(dt: float) -> void:
		t += dt
		queue_redraw()

	func page() -> String:
		return "door" + str(failed)

	func back() -> void:
		depart.emit()

	func _again() -> void:
		failed = false
		t = 0.0
		knock.emit()

	func _choice(i: int) -> Rect2:
		return Rect2(370+i*280,436,260,54)

	func spots() -> Array:
		return [0,1].map(func(i: int) -> Vector2: return get_global_transform()*_choice(i).get_center()) if failed else []

	func key(event: InputEventKey) -> bool:
		if event.device!=Look.PAD_DEVICE and failed and event.keycode in [KEY_E,KEY_ENTER,KEY_SPACE]:
			_again()
			return true
		return false

	func _gui_input(event: InputEvent) -> void:
		if failed and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			for i in 2:
				if _choice(i).grow(6).has_point(event.position):
					[_again,back][i].call()
					return

	func _words(text: String, at: Vector2, px: int, ink := InkUi.INK) -> void:
		InkUi.words(self,ThemeDB.fallback_font,text,at,px,ink,-1.0,true)

	func _draw() -> void:
		draw_rect(Rect2(-size*2,size*5),Color("0d0f1a"))
		InkUi.slip(self,Rect2(340,232,600,280),7)
		InkUi.rod(self,Vector2(340,230),600)
		if failed:
			_words("The door is stuck",Vector2(640,308),36,InkUi.RED)
			_words("The Lantern House could not be fetched. Check your connection,",Vector2(640,356),18)
			_words("or reload the page: there may be a newer build.",Vector2(640,384),18)
			for i in 2:
				InkUi.stroke(self,_choice(i),InkUi.INK if i else InkUi.CLOTH,3+i)
				_words(["Try again","Back to the village"][i],_choice(i).get_center()+Vector2(0,7),18,InkUi.PAPER)
			return
		_words("The house is opening its doors",Vector2(640,330),36)
		for i in 5:  # lanterns lit one after another
			var lit := maxf(0.0,1.0-absf(fmod(t*4.0,6.0)-i))
			draw_circle(Vector2(560+i*40,390),9,Color(InkUi.INK,0.25).lerp(InkUi.BRASS,lit),true,-1,true)
		_words("%s to turn back" % Look.key("ESC").capitalize() if not Look.touch() else "It is fetched once, the first time",Vector2(640,452),18)

func _init(world) -> void:
	ow = world
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	button.text = label()
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size",18)
	button.add_theme_color_override("font_color",Color("ffdc95"))
	for part in ["normal","hover","pressed"]:
		button.add_theme_stylebox_override(part,StyleBoxEmpty.new())
	button.size = Vector2(190,38)
	var ink := Control.new()  # a pull of the brush behind the words, as every action is drawn (ink_ui.gd)
	ink.show_behind_parent = true
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.draw.connect(func(): InkUi.stroke(ink,Rect2(-14,-2,226,42),InkUi.INK,4))
	button.add_child(ink)
	button.hide()
	add_child(button)
	button.pressed.connect(enter)
	owed = Book().left_open()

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

static func Book() -> GDScript:
	return load("res://scripts/lantern_book.gd")

static func _page(js: String) -> String:
	return str(JavaScriptBridge.eval("(window.__ag && window.__ag.lantern) ? window.__ag.lantern(%s) : 'no'" % js,true)) if OS.has_feature("web") else "no"

## Whether the house can be loaded. `ask` has the page fetch it if it has not yet. Mounts it the moment it is there.
func here(ask := false) -> bool:
	if ResourceLoader.exists(HOUSE):
		return true
	if _page(str(ask))!="ok" or not ProjectSettings.load_resource_pack("/lantern.pck",false) or not ResourceLoader.exists(HOUSE):
		return false
	print("LANTERN here the house's pack is in")
	Perf.set(&"_scripts",PackedStringArray())  # it lists once the scripts whose text it lets go of: the house's are new
	return true

## A hand cut off at an earlier visit is finished as soon as its rules are here: the page is asked for them in the background.
func _finish_old() -> void:
	if _page("false")=="no" and OS.has_feature("web"):
		owed_at = 20.0  # the fetch failed: not so soon again
	if here(true):
		var said: String = Book().recover()
		owed = Book().left_open()
		if said:
			Run.captions.append(said)

## A raid's or the shared war's fight has L for its slam, a cutscene and the settings screen have every key. What a raid did is
## shown on pages of its own, over the land with no screen open (raid.gd).
func _busy() -> bool:
	var desk: Node = ow.hud.desk()
	return get_tree().paused or (ow.raid!=null and (ow.raid.on() or ow.raid.paper())) or (desk!=null and desk.ui!=null and desk.ui.is_open())

func available() -> bool:
	return not house and ow.started and ow.war==null and ow.duel==null and not ow._leaving and ow.hud.visible and ow.hud.screen=="" and not ow.get_meta("racing",false) and Vector2(ow.hero_pos.x,ow.hero_pos.z).distance_to(Land.VILLAGE)<Land.VILLAGE_R and not _busy()

func _process(dt: float) -> void:
	if house is Door and not house.failed:
		if here():
			house.queue_free()
			_open()
		elif _page("false")=="no" or house.t>PATIENCE:
			house.failed = true
			print("LANTERN FAILED the house's files did not come (%s)" % _page("false"))
	elif owed and not house and ow.duel==null:
		owed_at -= dt
		if owed_at<=0:
			owed_at = 3.0
			_finish_old()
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
	_put_away()
	if here(true):
		_open()
		return
	house = Door.new()
	house.knock.connect(_page.bind("true"))
	house.depart.connect(leave)
	add_child(house)
	_process(0)

func _put_away() -> void:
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

## Whether the shared table can be opened from the realm's page (realm_page.gd): on a desktop, once the house's pack is in.
func shares() -> bool:
	return ResourceLoader.exists(SHARED) and here(true)

## The realm's own table, from the realm's page and back to it. `s` is its line (realm_session.gd).
func share(s: RefCounted) -> void:
	if house or not shares():
		return
	_put_away()
	house = load(SHARED).new()
	house.s = s
	house.hud = ow.hud
	house.depart.connect(leave.bind("clan"))
	add_child(house)
	_process(0)

func _open() -> void:
	house = load(HOUSE).new()
	house.depart.connect(leave)
	add_child(house)
	_process(0)

func leave(to := "") -> void:
	house.queue_free()
	house = null
	ow.hud.screen = to
	ow.hud.show()
	ow.show()
	ow.process_mode = prior_mode

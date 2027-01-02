class_name WorldHud
extends Control

## The HUD of the open land (Overworld) and of the tower (World): state, input, and the drawing primitives every screen
## uses. Each screen is drawn, and its taps handled, by a part of its own (lane N2, Stage 4):
##   world_hud_explore.gd   the title and the screen while exploring (labels over figures, buttons, stick, dash, tracker)
##   world_hud_talk.gd      a conversation
##   world_hud_gear.gd      the bag and the smith (gear by slot, buying, selling, honing)
##   world_hud_bag.gd       the bag and the smith in the cel look, laid out on a cloth (world_hud_gear.gd draws the fallback look's)
##   world_hud_craft.gd     a crafting station and the trader (lists of recipes or materials)
##   world_hud_skills.gd    skills and perks
##   world_hud_journal.gd   the quest journal
##   world_hud_players.gd   the players online
##   world_hud_clan.gd      founding a clan, its page and its vault
##   overworld_board.gd     a city's notice board (in the east's pack)
##   world_hud_map.gd       the land's map and the tower's (with Unstuck and Quality)
##   world_hud_mini.gd      the map in the corner while exploring
## The parts hold no state of the HUD's own (only caches of what they lay out); everything a robot or a test reads stays
## here, under the names it always had.

const Look := preload("res://scripts/look.gd")  # art-direction looks (--look=a Cinderlight); off without the argument
const LookUi := preload("res://scripts/look_ui.gd")
const Art := preload("res://scripts/art.gd")  # Midjourney art read at run time; null (and the drawn look) when a file is missing
const Brush := preload("res://scripts/brush.gd")  # the title's brush face
const Explore := preload("res://scripts/world_hud_explore.gd")








const GOLD := Color(1.0, 0.84, 0.55)
## Screens that draw nothing that moves by itself: they are drawn again only when what they show changes (_still_key).
const STILL := ["bag", "shop", "craft", "store", "skills", "perks", "boons", "quests", "moves", "board"]

var world: Node3D
var fitting: RefCounted
var screen := "":
	set(value):
		if fitting != null and value != screen:
			fitting.close()
			fitting = null
		if screen == "map" and value != "map" and _parts.has("map"):
			map.closed()
		if value == "" and screen not in ["", "talk"]:
			forget_glyphs()
		screen = value
var craft_skill := "smithing"
var made := ""  # the last thing made at a station: the bag opens on it, once
var page := 0
var tab := "weapon"
var pick := ""  # the thing in the bag that is pointed at (world_hud_bag.gd)
var build := Run.BUILD  # the build number on the title; pin_bot fixes it so a release does not change the pins

## The cel look's screens are sheets of paper (ink_ui.gd): while one is being drawn, words are ink and boxes are brushwork.
var _paper := false
## Where the sheet is covered by something dark (a button's stroke, the map): words there stay pale.
var _dark: Array[Rect2] = []
var _font: Font
var _stick_touch := -1
var _stick_origin := Vector2.ZERO
var _look_touch := -1
var _caption := ""
var _caption_age := 0.0
var _tale_age := 0.0  # how long the first line of the story's slip has been read
## True while something else holds the screen's lower half (a hall's puzzle, dungeon_hud.gd): captions wait their turn.
var hush := false
var _clock := 0.0
var _vignette: GradientTexture2D
var _note := ""
var _note_age := 9.0
var _pops: Array = []
var _talk := {}
var _jr_page := 0
var sell_mode := false
var _banner := ""
var _banner_age := 9.0
## Tower only: seconds until the Unstuck entry may be used again (the land keeps its own in the mover).
var _unstuck_wait := 0.0
const UNSTUCK_WAIT := 10.0
## The screen whose icons are cached (Art): they are released when it closes or changes, the title's art once play begins.
var _art_screen := ""
var _art_title := false
## What a still screen showed when it was last drawn (see STILL).
var _drawn_key: Array = []

var explore: Explore
## The screens other than exploring are compiled on first use, not at the title (10 Dec, phone tier: a compiled script
## costs malloc for as long as the session lasts; docs/PERF_BUDGET.md, "Two tiers"). Read them through these names.
const PARTS := {"talker": "talk", "gear": "gear", "lists": "craft", "skills": "skills", "journal": "journal", "players": "players", "map": "map", "moves": "moves", "clan": "clan", "mini": "mini", "keys": "keys", "board": "", "harry": "harry", "bouts": "bouts", "tally": "hunts"}
var _parts := {}
var talker:
	get: return _part("talker")
var gear:
	get: return _part(tab if screen == "store" and tab in ["harry", "bouts"] else "gear")
var lists:
	get: return _part("lists")
var skills:
	get: return _part("skills")
var journal:
	get: return _part("journal")
var players:
	get: return _part("players")
var map:
	get: return _part("map")


## plain: the plain face's too (names over heads, small print).
func forget_glyphs(plain := false) -> void:
	LookUi.forget_glyphs(_font)
	if plain:
		LookUi.forget_glyphs(ThemeDB.fallback_font)
	_drawn_key = []
	if explore != null:
		explore.stale()
	queue_redraw()


func _part(key: String) -> Variant:
	if key == "board" and screen == "board" and tab == "tally":
		key = "tally"  # the Tally Post's page, on the notice boards' screen
	if not _parts.has(key):
		var file: String = "bag" if key == "gear" and Look.cel() else PARTS[key]
		_parts[key] = (load("res://scripts/world_hud_%s.gd" % file if file != "" else "res://scripts/overworld_board.gd") as GDScript).new(self)
	return _parts[key]


## The HUD for a world (the land or the tower), on a canvas layer of its own over the whole screen.
static func attach(host: Node3D) -> WorldHud:
	var layer := CanvasLayer.new()
	host.add_child(layer)
	var hud := WorldHud.new()
	hud.world = host
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return hud


## The hero's shots: the land's own, or under a roof roof_shots.gd (tower and halls, `_roof`), or null.
var roof: RefCounted
static var pace := 1.0  # half with the bow drawn there


func _shots() -> Variant:
	return world.get("shots") if world.is_land else roof


## In the east's pack, so there from a moment after the page opened.
func _roof(delta: float) -> void:
	if world.is_land or roof == null and not ResourceLoader.exists("res://scripts/roof_shots.gd"):
		return
	if roof == null:
		roof = (load("res://scripts/roof_shots.gd") as GDScript).new(world)
	roof.tick(delta)
	pace = roof.pace()


## The stick `v` with the walking keys held (WASD or the arrows) added, as both worlds read them.
static func move_keys(v: Vector2) -> Vector2:
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1.0
	return v * pace


func _init() -> void:
	explore = Explore.new(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	if ResourceLoader.exists("res://fonts/cinzel-700.woff2"):
		_font = load("res://fonts/cinzel-700.woff2")
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.6))
	g.set_offset(0, 0.5)
	_vignette = GradientTexture2D.new()
	_vignette.gradient = g
	_vignette.fill = GradientTexture2D.FILL_RADIAL
	_vignette.fill_from = Vector2(0.5, 0.5)
	_vignette.fill_to = Vector2(1.0, 1.0)
	_vignette.width = 128
	_vignette.height = 128


func open_craft(skill: String) -> void:
	open("craft")
	craft_skill = skill


func talk(d: Dictionary) -> void:
	if d.lines.is_empty() or world.duel != null:
		return
	_talk = d
	_talk.i = 0
	if _parts.has("talker"):
		talker.forget()
	open("talk")


var _banner_until := 0


## Big words across the top. `keep`: for so many milliseconds nothing else takes their place (going down moves the hero
## to another place, whose name would).
func announce(text: String, keep := 0) -> void:
	if keep == 0 and Time.get_ticks_msec() < _banner_until:
		return
	_banner_until = Time.get_ticks_msec() + keep
	_banner = text
	_banner_age = 0.0


## The quest page and the tally are in the pack that comes in the background (tools/build.py EAST_FILES).
func _scroll_here() -> bool:
	return bool((load("res://scripts/overworld_terrain.gd") as GDScript).call(&"east")) and ResourceLoader.exists("res://scripts/world_hud_journal.gd")


func open(which: String) -> void:
	if which == "quests" and not _scroll_here():
		Run.captions.append("Your scroll is still being unrolled. Try again in a moment.")
		return
	if which != screen and which != "talk":
		Sfx.ui("ui_open")
	screen = which
	page = 0
	_jr_page = 0
	tab = "all" if which == "bag" and Look.cel() else "weapon"
	pick = ""
	if Look.cel():
		sell_mode = false
	if which == "bag" and made != "" and Look.cel():
		gear.find(made)
		made = ""
	world.stick = Vector2.ZERO
	_stick_touch = -1


func _buttons() -> Dictionary:
	var s := size
	if Look.cel():
		# Round seals (ink_ui.gd), each with its name under it.
		var seals := {"act": Rect2(s.x - 230, s.y - 220, 170, 170), "dash": Rect2(s.x - 380, s.y - 180, 130, 130), "jump": Rect2(s.x - 380, s.y - 370, 130, 130)}
		var row := ["bag", "map", "skills", "quests", "online", "build"]
		for i in row.size():
			seals[row[i]] = Rect2(s.x - 114 - i * 86.0, 12, 80, 84)
		return seals
	return {
		"act": Rect2(s.x - 230, s.y - 220, 170, 170),
		"dash": Rect2(s.x - 380, s.y - 180, 130, 130),
		"jump": Rect2(s.x - 380, s.y - 370, 130, 130),
		"bag": Rect2(s.x - 150, 26, 100, 60),
		"map": Rect2(s.x - 262, 26, 100, 60),
		"skills": Rect2(s.x - 394, 26, 120, 60),
		"quests": Rect2(s.x - 536, 26, 130, 60),
		"online": Rect2(s.x - 716, 26, 168, 60),
		"build": Rect2(s.x - 846, 26, 118, 60),
	}


## The Quality button (perf.gd's --quality-toggle debug flag calls it by name).
func _toggle_quality() -> void:
	map.toggle_quality()


func _panel() -> Rect2:
	if screen == "store" and Look.cel():
		return Rect2(size.x * 0.36, 24, size.x * 0.64 - 40, size.y - 48)  # laid out on cloth (world_hud_bag.gd)
	if screen in ["map", "skills", "craft", "store", "quests", "perks", "boons", "players", "moves"]:
		return Rect2(50, 30, size.x - 100, size.y - 60)

	return Rect2(size.x * 0.36, 24, size.x * 0.64 - 40, size.y - 48)


## Where a tap counts for a small button: on a touch screen a little beyond what is drawn (the HUD is 1280x720 shrunk
## to the phone, so a 60-unit button is only about 32 CSS pixels tall there).
func _tap(r: Rect2, pad := 14.0) -> Rect2:
	return r.grow_individual(pad * 0.4, pad * 1.6, pad * 0.4, pad * 1.6) if Look.touch() else r


func _close_rect() -> Rect2:
	var p := _panel()
	return Rect2(p.end.x - 76, p.position.y + 12, 60, 60)


func show_gear(figure: Node3D, camera: Camera3D, yaw: float, time: float) -> void:
	if not Look.cel():
		figure.rotation.y = yaw + PI + sin(time * 0.9) * 0.6
		return
	if fitting == null:
		fitting = load("res://scripts/gear_stage.gd").new(figure, camera, Look.lean())
	fitting.pose(yaw, time, size)


func _exit_tree() -> void:
	pace = 1.0
	if fitting != null:
		fitting.close()
		fitting = null


func _input(event: InputEvent) -> void:
	Look.saw(event)
	# The duel has its own buttons, some where ours are: while it runs, or while this HUD is hidden, ignore taps.
	if not is_visible_in_tree() or world.duel != null:
		if event is InputEventScreenTouch and not event.pressed:
			if event.index == _stick_touch:
				_stick_touch = -1
				world.stick = Vector2.ZERO
			if event.index == _look_touch:
				_look_touch = -1
		return
	# War's fighting (war_fight.gd) has its own keys, and its gestures on the right of the screen while a foe is near.
	if screen == "" and world.started and world.get("war") != null and world.war.input(self, event):
		return
	if screen == "" and world.get("elflamps") != null and world.elflamps.input(event):
		return
	if screen == "" and world.started and world.get("hints") != null and world.hints.input(event):
		return
	if screen == "" and world.started and world.get("raid") != null and world.raid.input(self, event):
		return
	if screen == "" and world.started and _can_build() and _build_input(event):
		return
	if screen == "" and world.started and _shots() != null and _shots().input(self, event):
		return
	if offset_left != 0.0:
		event = make_input_local(event)
	if screen != "" and _part("keys").input(event):
		return
	if screen == "map" and world.is_land and map.input(event):
		return
	if screen == "clan" and event is InputEventKey and event.pressed and _part("clan").key(event):
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if fitting != null and fitting.press(event.index, event.position, size.x):
				return
			_press(event.index, event.position)
		else:
			if fitting != null:
				fitting.release(event.index)
			if event.index == _stick_touch:
				_stick_touch = -1
				world.stick = Vector2.ZERO
			if event.index == _look_touch:
				_look_touch = -1
	elif event is InputEventScreenDrag:
		if fitting != null and fitting.drag(event.index, event.relative.x, size.x):
			return
		if event.index == _stick_touch:
			world.stick = ((event.position - _stick_origin) / 80.0).limit_length(1.0)
		elif event.index == _look_touch:
			world.cam_yaw -= event.relative.x * 0.006
			world.look_cool = 2.5
	elif event is InputEventMouseMotion:
		if screen in ["bag", "shop", "store"] and Look.cel():
			gear.hover(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if screen in ["bag", "shop", "store"] and Look.cel():
			gear.turn(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif event is InputEventKey and event.pressed and not event.echo:
		if screen == "talk" and talker.key(event.keycode):
			return
		match event.keycode:
			KEY_E, KEY_SPACE, KEY_ENTER:
				if not world.started:
					world.begin()
				elif event.keycode == KEY_SPACE and world.is_land and screen == "":
					world.mover.press_jump()  # on the land Space jumps; E and Enter still act
				elif event.keycode == KEY_SPACE and screen == "" and world.has_method("try_jump"):
					world.try_jump()  # and in a dungeon hall (dungeon.gd)
				elif screen == "" and (not _parts.has("talker") or not world.near.get("type", "") in ["npc", "smith"] or talker.ready()):
					if explore.turns():
						turn_tale()
					else:
						world.interact()
			KEY_SHIFT:
				if world.is_land and screen == "" and world.started:
					world.mover.try_dash()
			KEY_I: open("bag") if screen == "" else _close()
			KEY_M: open("map") if screen == "" else _close()
			KEY_K: open("skills") if screen == "" else _close()
			KEY_J: open("quests") if screen == "" else _close()
			KEY_C:
				if screen != "":
					_close()
				elif world.get("clan") != null and world.clan.planting and world.clan.more:
					world.clan.cancel()
				elif world.started and _can_build() and world.get("war") == null:
					open("clan")
			KEY_H:
				if screen == "moves":
					_close()
				elif screen == "" and world.started and world.get("war") == null:
					open("moves")
			KEY_T:
				if screen == "shop" and gear.can_track():
					gear.track()
				elif screen == "" and world.started and world.get("guide") != null and (world.guide.job != "" or not Run.data.task.is_empty()):
					world.guide.toggle_job()
			KEY_V:
				if screen == "" and world.started and Look.cel() and (world is Overworld or Run.is_tower(world)):
					_part("mini").step()
			KEY_G:
				if screen == "" and world.started and world.get("guide") != null:
					world.guide.toggle()
			KEY_ESCAPE:
				if screen == "" and _builder() != null and _builder().active:
					_builder().toggle()
				if screen == "" and world.get("clan") != null:
					world.clan.cancel()
				_close()
			KEY_X:
				if screen == "" and _builder() != null and _builder().active:
					_builder().remove()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
				if screen == "" and _builder() != null and _builder().active:
					var pieces: Array = _builder().order()
					var nth := posmod(event.keycode - KEY_1, 10)  # 0 is the tenth
					if nth < pieces.size():
						_builder().choose(pieces[nth])


## Home building's own input: the wheel (hold B or the right mouse button), the mouse's aim, a run laid by dragging and
## the camera on the middle button. True when it took the event.
func _build_input(event: InputEvent) -> bool:
	var bld: Variant = _builder()
	if world.get("war") != null:
		# War's forts (war_fort.gd) have the plain bar, not the wheel.
		if event is InputEventKey and event.keycode == KEY_B and event.pressed and not event.echo:
			bld.toggle()
			return true
		return false
	if event is InputEventKey and event.keycode == KEY_B:
		if event.pressed and not event.echo:
			bld = world.builder()
			bld.wheel.open(get_viewport().get_mouse_position() if bld.mouse else size * 0.5, size, true)
		elif not event.pressed and bld != null:
			bld.wheel.close()
		return true
	if bld == null:
		return false
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and bld.wheel.on:
		bld.wheel.cancel()
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and (bld.active or bld.wheel.on):
		if event.pressed:
			bld.at = event.position
			bld.mouse = true
			bld.wheel.open(event.position, size, false)
		else:
			bld.wheel.close()
		return true
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if bld.wheel.on:
			bld.wheel.point(event.position)
			return true
		bld.at = event.position
		bld.mouse = true
		if bld.active and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			world.cam_yaw -= event.relative.x * 0.006
			world.look_cool = 2.5
	if bld.wheel.on and event is InputEventScreenTouch:
		return true
	if not (bld._run as Array).is_empty():
		if event is InputEventScreenDrag:
			bld.drag(event.position)
			return true
		if event is InputEventScreenTouch and not event.pressed:
			bld.release()
			return true
	return false


## The land's home building (overworld_build.gd) once loaded, or null (not yet used; the tower; the pin's stand-in world).
func _builder() -> Variant:
	return world.get("build") if world.is_land else null


## In the shared war (war_online.gd), where a page covers the land but does not stop it.
func _at_war() -> bool:
	return world.get("raid") != null and world.raid.online


## Whether this world can build at all (the land; not the pin's stand-in world).
func _can_build() -> bool:
	return world.is_land and world.has_method("builder") and (world.get("war") == null or world.war.fort.can_build())


## The piece bar shown while building: one box per piece, under the top buttons.
func _build_bar() -> Array:
	var n: int = 9 if _builder() == null else _builder().order().size()
	var w := minf(96.0, (size.x - 440.0) / n - 8.0)
	var out: Array = []
	for i in n:
		out.append(Rect2(size.x - 24 - (n - i) * (w + 8.0), 100, w, 52))
	return out


## The title's War button (the land only; the tower and the pin's stand-in world have none).
func war_button() -> Rect2:
	return Rect2(48, size.y - 100, 170, 60)


## The desktop build's Desk autoload (desk.gd: the settings screen), or null: the web build has none.
func desk() -> Node:
	return null if OS.has_feature("web") else get_node_or_null("/root/Desk")


## The title's Settings button, beside War (the desktop build only).
func settings_button() -> Rect2:
	return Rect2(size.x - 224 if Look.cel() else 238, size.y - 100, 190, 60)


func _close() -> void:
	if screen != "" and screen != "talk":
		Sfx.ui("ui_close")
	screen = ""


func _press(index: int, pos: Vector2) -> void:
	if not world.started:
		if world.has_method("war_pick") and _tap(war_button()).has_point(pos):
			world.war_pick()
			return
		if desk() != null and _tap(settings_button()).has_point(pos):
			desk().call("open_settings")
			return
		world.begin()
		return
	if screen == "talk":
		talker.press(pos)
		return
	if screen == "" and world.get("guide") != null and explore.job_rect.has_point(pos):
		world.guide.toggle_job()
		return
	if screen == "" and world.get("guide") != null and explore.guide_rect.has_point(pos):
		world.guide.toggle()
		return
	if screen != "":
		Sfx.ui("ui_click")
	if screen == "skills" and skills.press_skills(pos):
		return
	if screen == "skills" and _tap(skills.perk_button()).has_point(pos):
		open("perks")
		return
	if screen == "perks":
		skills.press_perks(pos)
		return
	if screen == "boons":
		skills.press_boons(pos)
		return
	if screen == "players":
		players.press(pos)
		return
	if screen in ["clan", "vault"]:
		_part("clan").press(pos)
		return
	if screen == "board":
		_part("board").press(pos)
		return
	if screen == "map" and map.press(pos):
		return
	if screen == "quests":
		journal.press(pos)
		return
	if screen == "moves" and _part("moves").press(pos):
		return
	if screen in ["map", "skills", "moves"]:
		_close()
		return
	if screen == "craft" or (screen == "store" and not Look.cel()):
		lists.press(pos)
		return
	if screen != "":
		gear.press(pos)
		return
	explore.press(index, pos)


func _say(text: String) -> void:
	_note = text
	_note_age = 0.0


## The whole screen, for a wash behind a page: this HUD itself is narrower while a page is open (_fit_side).
func _whole() -> Rect2:
	return Rect2(-offset_left, 0.0, size.x + 2.0 * offset_left, size.y)


var _side_due := 0


## A page keeps clear of an iPhone's camera cut-out (Look.side): the whole HUD draws in from both sides while one is open.
## Exploring it stays full width, since its labels stand over things in the world.
func _fit_side() -> void:
	if Time.get_ticks_msec() > _side_due:
		_side_due = Time.get_ticks_msec() + 500
		Look.measure_side(get_viewport_rect().size.x)
	var want := Look.side if screen != "" and screen != "talk" else 0.0
	if want != offset_left:
		offset_left = want
		offset_right = -want


func _process(delta: float) -> void:
	_fit_side()
	explore.tend()
	_clock += delta
	_roof(delta)
	_unstuck_wait = maxf(_unstuck_wait - delta, 0.0)
	_note_age += delta
	_banner_age += delta
	while not Run.xp_log.is_empty():
		_pops.append({"text": Run.xp_log.pop_front(), "age": -0.25 * _pops.size()})
	for p in _pops:
		p.age += delta
	_pops = _pops.filter(func(p): return p.age < 1.6)
	if screen != _art_screen:
		if Art.cached() > 0:
			Art.release("icon_")
			Art.release("frame_")
		if Look.cel():
			explore.InkUi.release("bag ")
		_art_screen = screen
	if _art_title and world.started:
		Art.release("ui_title")
		explore.InkUi.release("title ")
		Brush.release()
		_art_title = false
	if Run.cutscene_waiting() and world.started and screen == "" and world.get("duel") == null and not world.get("_leaving"):
		Run.cutscene().call(&"play_waiting", world)  # a story beat the game reached (cutscene.gd): played once the hero is free
	# (A land duel hides this HUD: what is said as it begins waits for its end, and is not used up unseen.)
	if _caption == "" and not Run.captions.is_empty() and world.started and screen == "" and not hush and visible:
		_caption = Run.next_caption()
		_caption_age = 0.0
	if _caption != "" and visible:
		_caption_age += delta
		var dwell := 3.0 + _caption.length() * 0.05
		if Run.captions.size() >= 3:
			dwell = maxf(2.4, 1.0 + _caption.length() * 0.05)
		var least := Quests.hurry(_caption, dwell)
		if _caption_age > least:
			if least == 2.0 and dwell > 5.0:
				Run.captions.append(_caption)  # a long notice that made way comes back
			_caption = ""
			explore.InkUi.release("say ")
	if not Run.tale.is_empty() and world.started and screen == "" and not hush and visible:
		_tale_age += delta
		if _tale_age > 1.0 + str(Run.tale[0]).length() / 16.0:
			turn_tale()
	if screen in STILL and world.started:
		var key := _still_key()
		if key == _drawn_key:
			return
		_drawn_key = key
	else:
		_drawn_key = []
	queue_redraw()


## The story's lines on the slip now: up to three, as far as its rows hold them. They stay in Run.tale until each has had the time it
## takes to read, so a change of scene or a fight loses none.
func told() -> Array:
	var n := 0
	var long := 0
	while n < mini(3, Run.tale.size()) and (n == 0 or long + str(Run.tale[n]).length() <= (220 if Look.touch() else 330)):
		long += str(Run.tale[n]).length()
		n += 1
	return Run.tale.slice(0, n)


## The first line has been read: by the clock, by E with nothing to act on, or by a tap on the slip.
func turn_tale() -> void:
	Run.tale.pop_front()
	_tale_age = 0.0
	explore.InkUi.release("say ")


## Everything a still screen's drawing reads: the HUD's own state, the save (every figure these screens show comes from
## Run.data and the fixed tables), the quest revision, the input device's wording and the quality level (the faces).
func _still_key() -> Array:
	return [screen, fitting != null, size, tab, page, pick, sell_mode, craft_skill, _jr_page, _note if _note_age < 2.5 else "", Look.touch(), Look.pad(), Run.quality_rev,
		Quests.rev, Run.data.hash(), is_visible_in_tree()]


## What the writing helpers below draw on: the HUD, or for a moment the layer behind it that is only drawn again when what
## it says has changed (world_hud_explore.gd `tend`).
var _on: CanvasItem = self


func _text(text: String, pos: Vector2, font_size: int, color: Color, centered := true, max_w := -1.0) -> void:
	if Look.cinder():
		_text_look(text, pos, font_size, color, centered, max_w)
		return
	var zoom := 1.0
	if Look.cel() and Look.lean():
		var px := LookUi.atlas_size(font_size)
		zoom = float(font_size) / px
		font_size = px
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if max_w > 0.0 and w * zoom > max_w:
		zoom = max_w / w
	var p := Vector2(-w * 0.5, 0) if centered else Vector2.ZERO
	_on.draw_set_transform(pos, 0.0, Vector2(zoom, zoom))
	_on.draw_string_outline(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, color.a * 0.8))
	_on.draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	_on.draw_set_transform(Vector2.ZERO)


## `_text` in Cinderlight: bone and ember-gold for white and gold, the plain face for body sizes.
func _text_look(text: String, pos: Vector2, font_size: int, color: Color, centered: bool, max_w: float) -> void:
	var f := LookUi.font(_font, font_size)
	if text.is_valid_int():
		f = LookUi.body(_font)  # figures: Cinzel's 1 reads as a capital I
	var zoom := 1.0
	if Look.lean():  # three sizes for every text: each size of a face is 0.5 MB of glyph pictures on a phone
		var px := LookUi.atlas_size(font_size)
		zoom = float(font_size) / px
		font_size = px
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if max_w > 0.0 and w * zoom > max_w:
		zoom = max_w / w
	var p := Vector2(-w * 0.5, 0) if centered else Vector2.ZERO
	_on.draw_set_transform(pos, 0.0, Vector2(zoom, zoom))
	if _paper and not _on_dark(pos):
		_on.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _inked(color))
		_on.draw_set_transform(Vector2.ZERO)
		return
	_on.draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6 if f == _font else 4, Color(0, 0, 0, color.a * 0.8))
	_on.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Look.ui_text(color))
	_on.draw_set_transform(Vector2.ZERO)


func _wrapped(text: String, center: Vector2, font_size: int, color: Color, width: float, bottom := INF) -> Rect2:
	var lines := _wrap(text, font_size, width)
	var lh := font_size * 1.35
	var top := center.y - (lines.size() - 1) * lh * 0.5
	var box := Rect2(center.x - width * 0.5 - 24, top - lh, width + 48, lines.size() * lh + lh * 0.7)
	box.position.y -= maxf(0, box.end.y - bottom)
	if Look.cel():
		explore.InkUi.stroke(self, box.grow_individual(22, 0, 34, 4), explore.InkUi.INK, 7, 0.8 * color.a, "say ")
	else:
		draw_rect(box, Color(0, 0, 0, 0.62 * color.a))
	for i in lines.size():
		_text(lines[i], Vector2(center.x, box.position.y + (i + 1) * lh), font_size, color)
	return box


func _box(r: Rect2, lit := false) -> void:
	if _paper:
		_brushed(r, lit)
		return
	if Look.cinder():
		LookUi.box(self, r, lit, 53.0 if screen == "talk" else 78.0)
		return
	draw_rect(r, Color(0.16, 0.13, 0.09, 0.96) if lit else Color(0.09, 0.08, 0.08, 0.94))
	draw_rect(r, Color(GOLD.r, GOLD.g, GOLD.b, 0.95 if lit else 0.45), false, 2.0)


## `_box` on paper. A button is a brush stroke (vermilion when lit); a card is no box at all, only a dry line under it,
## with a wash of brass behind the ones that are lit.
func _brushed(r: Rect2, lit: bool) -> void:
	var ink := explore.InkUi
	if r.size.y <= 62.0 and r.size.x <= 260.0 or screen == "talk":
		ink.stroke(self, r, ink.RED if lit and screen != "talk" else ink.NAVY, int(r.position.x) % 9, 1.0, "bag ")
		_dark.append(r)
		return
	if lit:
		ink.stroke(self, r.grow_individual(4, -2, 10, -4), ink.BRASS, int(r.position.y) % 9, 0.34, "bag ")
	ink.rule(self, Vector2(r.position.x + 6.0, r.end.y + 1.0), r.size.x - 12.0)


## A sheet of paper to write on, over `r`: what is drawn after it, until the frame ends, is ink. `hung`: from a rod.
func _sheet(r: Rect2, hung := false) -> void:
	explore.InkUi.slip(self, r)
	if hung:
		explore.InkUi.rod(self, r.position + Vector2(0, 2), r.size.x)
	_paper = true


## A colour meant for a dark screen, as ink on paper: warnings and gains keep their hue, the rest is ink, fainter if it was.
func _inked(c: Color) -> Color:
	var a := clampf(c.a + 0.12, 0.55, 1.0)
	if c.s < 0.2 or (c.h > 0.07 and c.h < 0.2):
		return Color(explore.InkUi.INK, a)
	if c.h >= 0.2 and c.h < 0.46:
		return Color("#1B6B48")
	return Color(explore.InkUi.NAVY, a) if c.h >= 0.46 and c.h < 0.8 else Color("#A8341F")


func _on_dark(pos: Vector2) -> bool:
	for r in _dark:
		if r.has_point(pos):
			return true
	return false


func _diamond(c: Vector2, r: float, col: Color) -> void:
	if Look.cinder():
		col = Look.ui_text(col)
	_on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


## The currency mark: a garlic bulb `r` across the middle, centred on `c`, in the cel style (ink outline, flat bone with
## an ash shadow on its right, inked clove lines, a stem and a root tuft). Drawn the same in every look.
func _garlic(c: Vector2, r: float) -> void:
	var ink := Color("#0E0C0B")
	var bone := Color("#E8E0CF")
	var ash := Color("#8A8580")
	var o := c + Vector2(0, r * 0.12)
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		var up := cos(a)
		var neck := smoothstep(0.35, 1.0, up)
		pts.append(o + Vector2(sin(a) * r * lerpf(1.0, 0.16, neck), -up * r * (0.92 if up > 0.0 else 0.78) - neck * r * 0.5))
	var shade := pts.slice(0, 15)
	var rim := PackedVector2Array()
	for p in pts:
		rim.append(p + (p - o).normalized() * maxf(1.5, r * 0.16))
	_on.draw_colored_polygon(rim, ink)
	_on.draw_colored_polygon(pts, bone)
	_on.draw_colored_polygon(shade, ash)
	var w := maxf(1.0, r * 0.1)
	for k in [-0.5, 0.12, 0.62]:
		var line := PackedVector2Array()
		for j in 7:
			var t := j / 6.0
			line.append(o + Vector2(k * r * sin(PI * t) * 1.05, lerpf(-r * 1.2, r * 0.7, t)))
		_on.draw_polyline(line, ink, w)
	_on.draw_line(o + Vector2(0, -r * 1.36), o + Vector2(r * 0.12, -r * 1.75), ink, maxf(2.0, r * 0.22))
	for dx in [-0.3, 0.0, 0.3]:
		_on.draw_line(o + Vector2(dx * r, r * 0.8), o + Vector2(dx * r * 1.5, r * 1.08), ink, w)


## The close button (a box with a cross) of the gear and list screens.
func _close_button(cr: Rect2) -> void:
	if Look.cel():
		explore.InkUi.seal(self, cr.get_center(), 26.0, "close", false, explore.InkUi.RED)
		return
	_box(cr)
	draw_line(cr.position + Vector2(18, 18), cr.end - Vector2(18, 18), Color.WHITE, 4.0)
	draw_line(cr.position + Vector2(42, 18), cr.position + Vector2(18, 42), Color.WHITE, 4.0)


## The backdrop and frame of a full-panel screen.
func _shade(s: Vector2) -> Rect2:
	var p := _panel()
	if Look.cel():
		draw_rect(_whole(), Color(explore.InkUi.INK, 0.5))
		_sheet(p, true)
		return p
	draw_rect(_whole(), Color(0, 0, 0, 0.78))
	_box(p)
	return p


func _draw() -> void:
	var s := size
	_paper = false
	_dark.clear()
	if not Look.cinder():  # the look darkens the frame's edge itself (Look._veil)
		draw_texture_rect(_vignette, _whole(), false)
	if not world.started:
		explore.draw_title(s)
		return
	match screen:
		"": explore.draw(s)
		"map": map.draw(s)
		"moves": _part("moves").draw(s)
		"skills": skills.draw_skills(s)
		"quests": journal.draw(s)
		"perks": skills.draw_perks(s)
		"boons": skills.draw_boons(s)
		"players": players.draw(s)
		"clan", "vault": _part("clan").draw(s)
		"talk": talker.draw(s)
		"board": _part("board").draw(s)
		"craft": lists.draw(s)
		"store" when not Look.cel(): lists.draw(s)
		_: gear.draw(s)
	if _parts.has("keys"):
		_part("keys").draw()


## Tracker: up to three open quests, each as "name: step" (see Quests.tracker_ids).
func tracker_lines() -> Array:
	var out: Array = []
	var ids := Quests.tracker_ids()
	if world.get("guide") != null:  # the one the embers follow heads the list
		var led := str(world.guide.call(&"quest"))
		if led in ids:
			ids.erase(led)
			ids.push_front(led)
	for qid in ids:
		out.append(Quests.track_text(qid))
	return out


## Width of the dialogue text: the whole box, or the left part when choices stand on the right.
func talk_width(with_choices: bool) -> float:
	return talker.text_width(with_choices)


## Rows a text takes when wrapped as the HUD wraps it (the quest bot checks lines against its boxes).
func rows_for(text: String, font_size: int, width: float) -> int:
	return _wrap(text, font_size, width).size()


func text_width(text: String, font_size: int) -> float:
	if Look.lean():  # measured at a size it is drawn from: measuring makes glyph pictures too
		var px := LookUi.atlas_size(font_size)
		return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * font_size / px
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func choice_center(i: int) -> Vector2:
	return talker.choice_rect(i).get_center()


## Journal cards whose text would not fit (the quest bot fails on any).
func journal_check() -> Array:
	return journal.check()


func journal_pages() -> int:
	return journal.pages()


func _wrap(text: String, font_size: int, width: float) -> Array:
	var lines: Array = []
	var cur := ""
	for word in text.split(" "):
		var trial := word if cur == "" else cur + " " + word
		if text_width(trial, font_size) > width and cur != "":
			lines.append(cur)
			cur = word
		else:
			cur = trial
	lines.append(cur)
	return lines

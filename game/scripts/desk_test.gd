extends Node
## The desktop build's self-tests (desk.gd loads this only when a game argument asks). PADTEST ok or FAIL lines.
## `--padtest`: no gamepad can be plugged into the build machine, so this sends pad 0's events through the engine's
## input (Input.parse_input_event) and checks what the game did with them. `--menutest`: the same for the menus (below).
## `--keytest` with `--start=act2 --start-fresh`: a group duel fought and won by the keys alone.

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
	if "--menutest" in OS.get_cmdline_user_args():
		_menus()
		return
	if "--keytest" in OS.get_cmdline_user_args():
		await _keys()
		print("PADTEST done fails=%d" % _fails)
		get_tree().quit(1 if _fails > 0 else 0)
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
	# It stops the game under it, and comes when the hero is free, so wait for it. One press must do: left alone it ends by itself in the end.
	for i in 60:
		if get_tree().paused:
			break
		await _wait(0.25)
	var opened := get_tree().paused
	await _wait(0.6)
	await _tap(JOY_BUTTON_START)
	await _wait(1.0)
	_say("Start skips the opening (seen=%s)" % opened, opened and not get_tree().paused and hud.is_visible_in_tree() and hud.screen == "")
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
		for i in 4:  # a slow frame between the two makes a tap a hold, which does nothing: tried again
			if bld.active:
				_btn(JOY_BUTTON_RIGHT_STICK, true)
				_btn(JOY_BUTTON_RIGHT_STICK, false)
				await _wait(0.3)
		_say("a tap of the right stick ends building", not bld.active)
	# The bow, the spell and the flask outside a duel.
	var arms: Variant = w.get("shots")
	if arms != null:
		await _wait(3.0)
		Run.data.equipped["spell"] = "ward"
		Run.data.equipped["ranged"] = "hunters_bow"
		Run.data.mats["arrow"] = 5
		Run.data.potions = 2
		_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		await _wait(0.6)
		var drawn: float = arms.held
		await _tap(JOY_BUTTON_RIGHT_SHOULDER)
		_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		await _wait(0.2)
		_say("RT draws the bow (%.1f), RB with it casts" % drawn, drawn > 0.0 and arms.warded and str(hud.get("screen")) == "")
		arms.lost = arms._max * 0.5
		arms._hurt_t = w._t
		_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
		await _wait(0.2)
		_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
		await _wait(0.2)
		_say("LT drinks a flask when hurt", int(Run.data.potions) == 1 and arms.lost < arms._max * 0.1)
		arms.lost = 0.0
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


## `--menutest` with `--start=act2 --start-fresh --at=72,30,0`: every menu with the pad alone. Opens each screen, checks the
## points the pointer jumps between, then founds a clan and puts a thing in its vault. `--shots=<folder>` saves a picture of each
## screen with its points marked.
func _menus() -> void:
	var spots: GDScript = load("res://scripts/desk_spots.gd")
	var look: GDScript = load("res://scripts/look.gd")
	var desk: Node = get_node("/root/Desk")
	await _wait(4.0)
	var w := get_tree().current_scene
	var hud: Control = w.hud
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_say("title: the pointer shows", desk.pad.pointer)
	await _shot("title", hud, spots)
	await _tap(JOY_BUTTON_B)
	await _tap(JOY_BUTTON_A)
	await _wait(3.0)
	_say("the game began", w.started and hud.screen == "")
	_say("prompts name the pad's buttons (%s, %s)" % [look.key("E"), look.key("I")], look.pad() and look.key("E") == "X" and look.key("I") == "Y")
	if w.raid != null:  # `--start=raid --raid-in=3`: the buttons while a raider is near, then nothing more
		for i in 60:
			if w.raid.fight == null:
				await _wait(0.5)
		if w.raid.fight == null:
			_say("a raid came", false)
			get_tree().quit(1)
			return
		var lock: String = w.raid.fight.lock
		var sent := {}
		for near: String in ["", "someone"]:
			w.raid.fight.lock = near
			for b in [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_Y, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_X]:
				desk.pad._button(b, true)
				sent[near + str(b)] = desk.pad._down.get(b, 0)
				desk.pad._button(b, false)
			w.raid.fight.lock = lock
			await _wait(0.3)
			hud.screen = ""
			await _wait(0.2)
		_say("away from raiders RB is the skills", sent[str(JOY_BUTTON_RIGHT_SHOULDER)] == KEY_K)
		_say("near one: heavy, guard, arrow, slam, use", [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_Y, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_X].map(func(b: int) -> int: return sent["someone" + str(b)]) == [KEY_K, KEY_F, KEY_R, KEY_L, KEY_E])
		print("PADTEST done fails=%d" % _fails)
		get_tree().quit(1 if _fails > 0 else 0)
		return
	for s: String in ["bag", "shop", "store", "craft", "skills", "perks", "boons", "quests", "moves", "players", "map"]:
		if s == "craft":
			hud.open_craft("smithing")
		else:
			hud.open(s)
		await _wait(0.4)
		var all: Array = spots.of(hud)
		var view := Rect2(Vector2.ZERO, hud.size)
		_say("%s: %d points, all on the screen" % [s, all.size()], not all.is_empty() and all.all(func(p: Vector2) -> bool: return view.has_point(p)))
		_say("%s: the pointer starts on the first" % s, desk.pad.pointer and desk.pad._ptr.distance_to(all[0]) < 2.0)
		# Every point can be reached from the first with the four directions.
		var seen := {all[0]: true}
		var todo: Array = [all[0]]
		while not todo.is_empty():
			var at: Vector2 = todo.pop_back()
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var to: Vector2 = spots.next(all, at, d)
				if not seen.has(to):
					seen[to] = true
					todo.append(to)
		var missed := all.filter(func(p: Vector2) -> bool: return not seen.has(p))
		_say("%s: all can be reached %s" % [s, missed], missed.is_empty())
		if all.size() > 1:
			var before: Vector2 = desk.pad._ptr
			for b in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP]:
				if desk.pad._ptr == before:
					await _tap(b)
			_say("%s: the d-pad jumps" % s, desk.pad._ptr != before and all.has(desk.pad._ptr))
		await _shot(s, hud, spots)
		if hud.screen == s:
			await _tap(JOY_BUTTON_B)
		_say("%s: B closes" % s, hud.screen == "" and not desk.pad.pointer)
		hud.screen = ""
	await _tap(JOY_BUTTON_DPAD_LEFT)
	_say("d-pad left opens the moves", hud.screen == "moves")
	await _shot("moves-pad", hud, null)
	await _tap(JOY_BUTTON_B)
	await _tap(JOY_BUTTON_START)
	_say("Start goes to the row of seals", desk.pad.pointer and hud.screen == "")
	await _shot("seals", hud, spots)
	for i in 12:
		if desk.pad._ptr.distance_to(hud._buttons().quests.get_center()) > 45.0:
			await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _tap(JOY_BUTTON_A)
	_say("along it and A opens the quests", hud.screen == "quests")
	var page: int = hud._jr_page
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	_say("RB turns the page (%d of %d)" % [hud._jr_page, hud.journal._pages.size()], hud._jr_page != page or hud.journal._pages.size() < 2)
	await _tap(JOY_BUTTON_B)
	await _tap(JOY_BUTTON_DPAD_UP)
	_say("d-pad up opens the clan", hud.screen == "clan")
	await _shot("found", hud, spots)
	await _tap(JOY_BUTTON_A)
	_say("A goes to plant the banner", w.clan != null and w.clan.planting)
	await _shot("plant", hud, null)
	await _tap(JOY_BUTTON_START)
	_say("Start puts the banner away", not w.clan.planting)
	await _tap(JOY_BUTTON_DPAD_UP)
	await _wait(0.6)
	await _tap(JOY_BUTTON_A)
	await _wait(0.8)
	var free: String = w.clan.why
	_say("planting again (screen=%s)" % hud.screen, w.clan.planting)
	await _tap(JOY_BUTTON_X)
	await _wait(0.8)
	_say("X plants it %s" % free, w.clans().has())
	if not w.clans().has():
		print("PADTEST done fails=%d" % _fails)
		get_tree().quit(1)
		return
	await _tap(JOY_BUTTON_DPAD_UP)
	await _shot("clan", hud, spots)
	await _tap(JOY_BUTTON_B)
	hud.open("vault")
	await _wait(0.4)
	var had: int = w.clans().state().vault.items.size()
	await _tap(JOY_BUTTON_A)
	await _shot("vault", hud, spots)
	_say("A in the vault moves the first thing in", w.clans().state().vault.items.size() == had + 1)
	await _tap(JOY_BUTTON_B)
	_say("B closes the vault", hud.screen == "")
	if w.get("build") != null:
		w.build.toggle()
		await _wait(0.3)
		await _shot("build", hud, null)
		_say("building", w.build.active)
		await _tap(JOY_BUTTON_START)
		_say("Start stops building", not w.build.active)
	# The mouse takes over, and the prompts go back to keys.
	await _wait(0.6)
	var e := InputEventKey.new()
	e.keycode = KEY_F9
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(0.2)
	_say("a real key brings the keys back", look.key("E") == "E")
	# The clan's page by the mouse: walls the vault cannot pay for say so, and claiming more land shows where.
	hud.open("clan")
	await _wait(0.3)
	var sheet: Variant = hud._part("clan")
	await _click(sheet._raise().get_center())
	_say("RAISE WALLS says what is missing (%s)" % sheet._note(), hud.screen == "clan" and sheet._note() != "")
	await _shot("raise", hud, null)
	w.clans().state().members[w.clans().me()].power = 100
	await _click(sheet._more_land().get_center())
	_say("CLAIM LAND without the power says so (%s)" % sheet._full, hud.screen == "clan" and sheet._full != "")
	await _shot("claim-weak", hud, null)
	w.clans().state().members[w.clans().me()].power = 300
	await _click(sheet._more_land().get_center())
	_say("CLAIM LAND marks %d free squares (%s)" % [w.clan.beside.size(), w.clan.status()], hud.screen == "" and w.clan.planting and not w.clan.beside.is_empty() and w.prompt() == "")
	await _wait(6.0)
	await _shot("claim", hud, null)
	if not w.clan.beside.is_empty():
		var q: Array = w.clan.beside[0]
		w.hero_pos = Vector3(q[0] * 20.0 + 10.0, w.walk_y(q[0] * 20.0 + 10.0, q[1] * 20.0 + 10.0), q[1] * 20.0 + 10.0)
		await _wait(1.0)
		_say("in one of them E claims it (%s)" % w.prompt(), w.prompt() == "CLAIM")
		await _shot("claim-there", hud, null)
		await _press(KEY_E)
		_say("and it is the clan's", w.clans().state().claims.size() == 2)
		w.clan.cancel()
	# The page of a finished fort: iron all round, the keep up, then down. (Drawn from the state alone; nothing is built.)
	var fort: Dictionary = w.clans().state()
	var kept: Array = [fort.stage, fort.walls.duplicate(true), fort.harm.duplicate(true)]
	var top: int = w.clan.Clan.TIERS.size() - 1
	fort.stage = top
	for k in w.clan.Clan.edge(fort):
		fort.walls[k] = [top, w.clan.Clan.TIERS[top].health, w.clan.Clan.TIERS[top].health]
	hud.open("clan")
	await _wait(0.5)
	await _shot("clan-iron", hud, null)
	_say("a wall style for every tier of wall", hud._part("clan").WALLS.size() > top)
	fort.harm[w.clan.Clan.KEEP] = ["tenshu", 0, 0]
	hud.queue_redraw()
	await _wait(0.5)
	await _shot("clan-keep-down", hud, null)
	hud._close()
	fort.stage = kept[0]
	fort.walls = kept[1]
	fort.harm = kept[2]
	# Talk by the keys: on, on, then the marked answer.
	hud.talk({"name": "Tester", "lines": ["One.", "Two."], "choices": [["Stay a while", "nothing"], ["Farewell", "bye"]]})
	await _wait(0.2)
	await _press(KEY_SPACE, 0.0)
	var on_two: bool = int(hud._talk.i) == 1 and hud.screen == "talk"
	await _press(KEY_E, 0.0)
	_say("Space reads on, and E straight after answers nothing yet", on_two and hud.screen == "talk")
	await _wait(0.6)
	await _press(KEY_DOWN)
	_say("down marks the second answer", hud.screen == "talk" and hud.talker._mark == 1)
	await _shot("talk", hud, null)
	await _press(KEY_ENTER)
	_say("down and Enter give the second answer", hud.screen == "")
	# Every page by the keys alone: the arrows reach each thing that can be pressed, and Enter on the last closes it.
	var keyed: GDScript = load("res://scripts/desk_spots.gd")
	for leaf: String in ["bag", "shop", "store", "craft", "skills", "perks", "boons", "moves", "players", "quests", "map", "clan", "vault"]:
		hud.open(leaf)
		await _wait(0.3)
		await _press(KEY_DOWN, 0.05)
		var ring: Variant = hud._part("keys")
		var there: Array = keyed.of(hud)
		var seen := {}
		var todo: Array = [ring.at]
		while not todo.is_empty():
			var p: Vector2 = todo.pop_back()
			if seen.has(p):
				continue
			seen[p] = true
			for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				todo.append(keyed.next(there, p, d))
		_say("%s: arrows show the ring and reach %d of %d" % [leaf, seen.size(), there.size()], ring.shown() and there.all(func(s: Vector2) -> bool: return seen.has(s)))
		await _shot("keys-" + leaf, hud, null)
		ring._go(there[-1])
		await _press(KEY_ENTER, 0.1)
		_say("%s: Enter on its cross closes it" % leaf, hud.screen != leaf)
		hud._close()
	# A quest taken by the keys, from the start of the talk to the end.
	var asked := false
	for npc: String in Quests.NPCS:
		var said := Quests.talk(npc)
		var offers: Array = said.choices.filter(func(c: Array) -> bool: return str(c[1]).begins_with("accept:"))
		if offers.is_empty():
			continue
		asked = true
		var quest := str(offers[0][1]).trim_prefix("accept:")
		hud.talk(said)
		await _wait(0.2)
		for i in 30:
			if int(hud._talk.i) >= (hud._talk.lines as Array).size() - 1:
				break
			await _press(KEY_E, 0.0)
		await _wait(0.6)
		await _press(KEY_ENTER)
		_say("%s's quest %s is taken by E and Enter alone" % [npc, quest], Quests.active(quest))
		break
	_say("someone had a quest to give", asked)
	print("PADTEST done fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _shot(name: String, hud: Control, spots: GDScript) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			var marks: Array = spots.of(hud) if spots != null else []
			var over := Control.new()
			over.draw.connect(func() -> void:
				for i in marks.size():
					over.draw_circle(marks[i], 9.0, Color("#E0452F"))
					over.draw_string(ThemeDB.fallback_font, marks[i] + Vector2(-5, 5), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE))
			get_node("/root/Desk").pad.get_child(0).add_child(over)
			await _wait(0.3)
			get_viewport().get_texture().get_image().save_png(a.trim_prefix("--shots=").path_join(name + ".png"))
			over.queue_free()


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = get_tree().root.get_final_transform() * at
		e.global_position = e.position
		Input.parse_input_event(e)
		await _wait(0.1)
	await _wait(0.3)


func _press(code: Key, rest := 0.3) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
	if rest > 0.0:
		await _wait(rest)


## Holds nothing, moves no mouse: the arrows cut, parry and finish, A dodges, TAB faces the next foe.
func _keys() -> void:
	var w: Node = get_tree().current_scene
	for i in 60:
		if w is Overworld:
			break
		await _wait(0.5)
		w = get_tree().current_scene
	w.begin()
	await _wait(3.0)
	# The foe with the most others near it.
	var foes: Array = w.ents.filter(func(e: Dictionary) -> bool: return e.type == "foe" and e.node != null)
	var by := func(e: Dictionary) -> int: return foes.filter(func(o: Dictionary) -> bool: return (o.pos as Vector3).distance_to(e.pos) < 11.0).size()
	foes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return by.call(a) > by.call(b))
	_say("a foe on the land to fight", not foes.is_empty())
	if foes.is_empty():
		return
	w.duels._start_duel(foes[0])
	await _wait(1.0)
	var d: Duel = w.duel
	for i in 20:
		if d.started:
			break
		await _press(KEY_ENTER)
	_say("Enter starts the duel (%d foes)" % (d.others.size() + 1), d.started)
	while d.e_state == Duel.EState.INTRO:
		await get_tree().process_frame
	if not d.others.is_empty():
		var met := {d.enemy: true}
		var all: int = d.others.size() + 1
		for i in all - 1:
			await _press(KEY_TAB, 0.0)
			met[d.enemy] = true
		_say("TAB faces each of the %d in turn" % all, met.size() == all)
	var charges: float = d.dodge_charges
	await _press(KEY_LEFT, 0.0)
	await _wait(0.1)
	_say("left is a swipe, not a dodge", d.dodge_charges >= charges)
	await _press(KEY_P, 0.2)
	_say("P pauses", d.paused)
	await _shot("keys-duel-pause", d.hud, null)
	await _press(KEY_P, 0.2)
	Engine.time_scale = 0.5  # the build machine draws few frames a second
	var way := {"L": KEY_LEFT, "R": KEY_RIGHT, "U": KEY_UP, "D": KEY_DOWN}
	var did := {}
	var turn := 0
	var from := Time.get_ticks_msec()
	while d.result == "" and Time.get_ticks_msec() - from < 150000:
		await get_tree().process_frame
		if not is_instance_valid(d) or d.p_state != Duel.PState.READY:
			continue
		match d.e_state:
			Duel.EState.WINDUP:
				var need := d.parry_need()
				if need != "" and d.e_timer <= d.window() * 0.8:
					did.parry = did.get("parry", 0) + 1
					await _press(way[need], 0.0)
					await _wait(0.15)
				elif need == "" and d.e_timer <= 0.2:
					did.dodge = did.get("dodge", 0) + 1
					await _press(KEY_A, 0.0)
					await _wait(0.15)
			Duel.EState.OPEN, Duel.EState.FINISHER:
				var what := "finish" if d.e_state == Duel.EState.FINISHER else "execute" if d.open_reason == "posture" else "cut"
				if not did.has(what):
					await _shot("keys-duel-" + what, d.hud, null)
				did[what] = did.get(what, 0) + 1
				await _press(way[d.riposte] if d.riposte != "" else way.values()[turn % 4], 0.0)
				turn += 1
				await _wait(0.12)
	Engine.time_scale = 1.0
	_say("the duel is won by the keys alone: %s (%s)" % [d.result, did], d.result == "win" and did.has("parry") and did.has("cut"))
	await _wait(2.5)
	await _press(KEY_ENTER)
	await _wait(1.5)
	_say("Enter leaves the result", w.duel == null)

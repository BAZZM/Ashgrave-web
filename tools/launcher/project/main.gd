extends Control
## The test launcher (docs/LAUNCHER.md): pick Live, Dev or a numbered Playtest, get only what is new of it, play it on a
## save of its own, and mark its test card. library.gd fetches, player.gd plays, ink.gd draws; this is the screen.

const Library := preload("res://library.gd")
const Player := preload("res://player.gd")
const Ink := preload("res://ink.gd")
const CARDS := "user://cards"
const REPORTS := "user://reports"
const GROUPS := [["live", "LIVE", "What everybody plays"], ["dev", "DEV", "Finished work, joined"], ["playtest", "PLAYTESTS", "What needs testing"]]

var info := {}
var lib: Node
var player: Node
var chosen := ""
var said := ""        # the line under the buttons
var bad := false      # that line is a failure
var filed := ""       # what became of the report, said under its button
var online := {}      # id -> bool
var _list: VBoxContainer
var _page: VBoxContainer
var _scroll: ScrollContainer
var _main_button: Ink.Ink_Button
var _notice: Label
var _filed: Label
var _card := {}       # the answers on the page: {"marks": {id: "good"|"bad"}, "notes": {id: text}, "overall": text}


func _ready() -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://config.json"))
	var face := FontFile.new()
	face.data = FileAccess.get_file_as_bytes("res://brush.ttf")
	face.fallbacks = [ThemeDB.fallback_font]
	Ink.Pen.brush = face
	for d: String in [CARDS, REPORTS]:
		DirAccess.make_dir_recursive_absolute(d)
	lib = Library.new()
	lib.engine = info.engine
	lib.web = _arg("--library=", info.library)
	var beside := OS.get_executable_path().get_base_dir().path_join("library/")
	lib.folder = _arg("--folder=", beside if FileAccess.file_exists(beside + "index.json") else "")
	add_child(lib)
	player = Player.new()
	add_child(player)
	if DisplayServer.get_name() != "headless":
		_build()
		lib.changed.connect(_show)
		lib.moved.connect(_moved)
		lib.ended.connect(_ended)
		player.finished.connect(_back)
	if _arg("--selftest=", "") != "":
		add_child((load("res://selftest.gd") as GDScript).new())
		return
	lib.refresh()


func _arg(key: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key):
			return a.trim_prefix(key)
	return other


# --- The screen ---

func _build() -> void:
	get_window().title = "Bonsai Launcher"
	var icon := Image.new()
	if icon.load_png_from_buffer(FileAccess.get_file_as_bytes("res://icon.png")) == OK:
		DisplayServer.set_icon(icon)
	var picture := Image.new()
	picture.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://backdrop.webp"))
	var back := Ink.Backdrop.new()
	back.picture = ImageTexture.create_from_image(picture)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 16)
	margin.add_child(all)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	all.add_child(head)
	for w: Array in [["BONSAI BADMEN", Ink.PAPER, 42], ["44", Ink.RED, 42], ["LAUNCHER", Ink.BRASS, 24]]:
		var l := Ink.words(w[0], w[2], w[1], Ink.Pen.brush)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.size_flags_horizontal = SIZE_FILL
		l.size_flags_vertical = SIZE_SHRINK_END
		l.add_theme_color_override("font_outline_color", Ink.INK)
		l.add_theme_constant_override("outline_size", 12)
		head.add_child(l)
	_notice = Ink.words("", 15, Ink.PAPER)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_notice.size_flags_vertical = SIZE_SHRINK_CENTER
	_notice.add_theme_color_override("font_outline_color", Ink.INK)
	_notice.add_theme_constant_override("outline_size", 8)
	head.add_child(_notice)
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 22)
	all.add_child(body)
	var left := Ink.Paper.new(Ink.PAPER.darkened(0.06), 18, 11)
	left.custom_minimum_size.x = 292
	body.add_child(left)
	var roll := ScrollContainer.new()
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(roll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	roll.add_child(_list)
	var right := Ink.Paper.new(Ink.PAPER, 26, 4)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(right)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	right.add_child(_scroll)
	for bar: ScrollBar in [roll.get_v_scroll_bar(), _scroll.get_v_scroll_bar()]:
		Ink.bar(bar)
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 9)
	_scroll.add_child(_page)


func _clear(box: Container) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _show() -> void:
	if lib.row(chosen).is_empty() and not lib.versions.is_empty():
		# First look: the newest thing to test, else the newest of all.
		var tests: Array = lib.versions.filter(func(v: Dictionary) -> bool: return v.channel == "playtest")
		chosen = (tests if not tests.is_empty() else lib.versions)[0].id
		_card = _read_card(chosen)
	_notice.text = lib.notice
	if lib.newest_launcher > int(info.version):
		_notice.text = "There is a newer launcher. Ask for it, or get it from %s" % lib.launcher_url
	_clear(_list)
	for g: Array in GROUPS:
		var rows: Array = lib.versions.filter(func(v: Dictionary) -> bool: return v.channel == g[0])
		_list.add_child(Ink.words(g[1], 25, Ink.RED, Ink.Pen.brush))
		_list.add_child(Ink.words(g[2] if not rows.is_empty() else "None yet", 14, Ink.SLATE.darkened(0.25)))
		for v: Dictionary in rows:
			var b := Ink.Ink_Button.new(v.title, Ink.NAVY if v.id == chosen else Ink.INK, 18, v.id != chosen)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.tooltip_text = _when(v)
			b.pressed.connect(_choose.bind(v.id))
			_list.add_child(b)
		var gap := Control.new()
		gap.custom_minimum_size.y = 12
		_list.add_child(gap)
	_sheet()


func _choose(id: String) -> void:
	if id == chosen:
		return
	_save_card()
	chosen = id
	said = ""
	filed = ""
	_card = _read_card(id)
	_scroll.scroll_vertical = 0
	_show()


## "2 January 2027, 11:26" from a build number (yymmddHHMM, UTC).
static func _when(v: Dictionary) -> String:
	var n := str(int(v.build))
	if n.length() != 10:
		return "build " + n
	var months := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	return "%d %s 20%s, %s:%s UTC" % [int(n.substr(4, 2)), months[clampi(int(n.substr(2, 2)) - 1, 0, 11)], n.left(2), n.substr(6, 2), n.substr(8, 2)]


func _row(gap := 14) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	_page.add_child(r)
	return r


func _button(to: Container, text: String, col: Color, does: Callable, soft := false, px := 20) -> Ink.Ink_Button:
	var b := Ink.Ink_Button.new(text, col, px, soft)
	b.pressed.connect(does)
	to.add_child(b)
	return b


func _heading(text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	_page.add_child(gap)
	_page.add_child(Ink.words(text, 21, Ink.NAVY, Ink.Pen.brush))


func _sheet() -> void:
	_clear(_page)
	_main_button = null
	var v: Dictionary = lib.row(chosen)
	if v.is_empty():
		_page.add_child(Ink.words("NOTHING TO PLAY YET", 34, Ink.INK, Ink.Pen.brush))
		_page.add_child(Ink.words("The launcher found no library beside it and could not reach the online one.", 18))
		_button(_row(), "LOOK AGAIN", Ink.NAVY, lib.refresh)
		return
	var here: bool = lib.installed(v.id)
	_page.add_child(Ink.words(str(v.title).to_upper(), 36, Ink.INK, Ink.Pen.brush))
	_page.add_child(Ink.words("Desktop %d, made %s%s" % [int(v.build), _when(v), ", code " + str(v.commit) if str(v.get("commit", "")) != "" else ""], 14, Ink.SLATE.darkened(0.25)))
	_page.add_child(Ink.words(str(v.card.get("summary", "")), 19))
	# The one thing to press.
	var r := _row()
	if lib.busy == v.id:
		_main_button = _button(r, "GETTING IT", Ink.SLATE, func() -> void: pass, false, 26)
		_main_button.disabled = true
		_main_button.custom_minimum_size.x = 340
		_button(r, "STOP", Ink.RED, lib.stop, true)
		_moved()
	elif not here:
		var b := _button(r, "GET IT", Ink.RED, _get_it, false, 26)
		b.disabled = lib.busy != ""
	elif player.running == v.id:
		_button(r, "IN PLAY", Ink.PINE, func() -> void: pass, false, 26).disabled = true
	elif Player.has_save(v.id) or player.running != "":
		var b := _button(r, "PLAY", Ink.RED, _play, false, 26)
		b.disabled = player.running != ""
	else:
		_button(r, "PLAY FROM THE START", Ink.RED, _play, false, 26)
	if here and "--offline" in v.args:
		var o := _button(r, "", Ink.NAVY, func() -> void: pass, true, 17)
		o.toggle_mode = true
		o.button_pressed = online.get(v.id, false)
		var name_it := func(on: bool) -> void:
			online[v.id] = on
			o.text = "online (press for offline)" if on else "offline (press for online)"
		name_it.call(o.button_pressed)
		o.toggled.connect(name_it)
	if said != "":
		_page.add_child(Ink.words(said, 16, Ink.RED.darkened(0.15) if bad else Ink.PINE.darkened(0.1)))
	_saves(v, here)
	_test_card(v)


func _saves(v: Dictionary, here: bool) -> void:
	if not here or player.running == v.id or lib.busy == v.id:
		return
	if Player.has_save(v.id):
		_page.add_child(Ink.words("It has a save of its own. No other version, and not your usual game, can touch it.", 15, Ink.SLATE.darkened(0.35)))
	else:
		_page.add_child(Ink.words("No save yet. Play from the start, or begin with a copy of:", 15, Ink.SLATE.darkened(0.35)))
		var from := HFlowContainer.new()
		from.add_theme_constant_override("h_separation", 12)
		_page.add_child(from)
		if FileAccess.file_exists(Player.own_save().path_join("save.json")):
			_button(from, "my usual save", Ink.NAVY, _copy.bind(Player.own_save()), true, 16)
		for o: Dictionary in lib.versions:
			if o.id != v.id and Player.has_save(o.id):
				_button(from, "the save in " + str(o.title), Ink.NAVY, _copy.bind(Player.profile(o.id)), true, 16)
		if from.get_child_count() == 0:
			from.add_child(Ink.words("(there is no other save on this computer)", 15, Ink.SLATE))
	var r := _row()
	if Player.has_save(v.id):
		_button(r, "start again", Ink.NAVY, _again, true, 16).tooltip_text = "Puts this version's save to one side and begins a new one. Nothing is deleted."
	_button(r, "remove this version", Ink.NAVY, _remove, true, 16).tooltip_text = "Frees the disk space. The save stays."
	_button(r, "open its folder", Ink.NAVY, func() -> void:
		DirAccess.make_dir_recursive_absolute(Player.profile(v.id))
		OS.shell_open(ProjectSettings.globalize_path(Player.profile(v.id))), true, 16)


func _test_card(v: Dictionary) -> void:
	var c: Dictionary = v.card
	_heading("WHAT CHANGED")
	for t: Variant in c.get("changed", []):
		_page.add_child(Ink.words("•  " + str(t), 17))
	_heading("WHAT TO TRY" + (", ABOUT %d MINUTES" % int(c.minutes) if c.has("minutes") else ""))
	for t: Variant in c.get("try", []):
		if t is Dictionary:
			_item(str(t.get("id", "")), str(t.get("text", "")))
	_heading("WHAT TO IGNORE")
	for t: Variant in c.get("ignore", []):
		_page.add_child(Ink.words("•  " + str(t), 17))
	_heading("ANYTHING ELSE")
	var e := TextEdit.new()
	e.custom_minimum_size.y = 84
	e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	e.placeholder_text = "Anything you liked, hated or did not understand"
	e.text = str(_card.overall)
	Ink.field(e)
	e.text_changed.connect(func() -> void:
		_card.overall = e.text
		_save_card())
	_page.add_child(e)
	var r := _row()
	_button(r, "SAVE AND COPY THE REPORT", Ink.NAVY, _report)
	if not Player.notes(v.id).is_empty():
		_button(r, "pictures (F8)", Ink.NAVY, func() -> void: OS.shell_open(ProjectSettings.globalize_path(Player.profile(v.id) + "/notes")), true, 16)
	_button(r, "open the reports folder", Ink.NAVY, func() -> void: OS.shell_open(ProjectSettings.globalize_path(REPORTS)), true, 16)
	_filed = Ink.words(filed, 16, Ink.PINE.darkened(0.1))
	_page.add_child(_filed)


func _item(id: String, text: String) -> void:
	var r := _row(10)
	r.add_child(Ink.words(text, 17))
	var pair := []
	for k: Array in [["good", "GOOD", Ink.PINE], ["bad", "BAD", Ink.RED]]:
		var b := Ink.Ink_Button.new(k[1], k[2], 17)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.toggle_mode = true
		b.button_pressed = _card.marks.get(id, "") == k[0]
		b.self_modulate.a = 1.0
		pair.append(b)
		r.add_child(b)
	var tint := func() -> void:
		for i in 2:
			var b: Ink.Ink_Button = pair[i]
			b.quiet = not b.button_pressed
			for s: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
				b.add_theme_color_override(s, b.tint if b.quiet else Ink.PAPER)
			b.get_child(0, true).queue_redraw()
	tint.call()
	for i in 2:
		(pair[i] as Button).toggled.connect(func(on: bool) -> void:
			if on:
				(pair[1 - i] as Button).set_pressed_no_signal(false)
				_card.marks[id] = ["good", "bad"][i]
			elif _card.marks.get(id, "") == ["good", "bad"][i]:
				_card.marks.erase(id)
			tint.call()
			_save_card())
	var n := LineEdit.new()
	n.placeholder_text = "Note"
	n.text = str(_card.notes.get(id, ""))
	Ink.field(n)
	n.text_changed.connect(func(t: String) -> void:
		_card.notes[id] = t
		_save_card())
	_page.add_child(n)


# --- What the buttons do ---

func _say(text: String, failed := false) -> void:
	said = text
	bad = failed
	if _page != null:
		_sheet()


func _get_it() -> void:
	said = ""
	lib.install(chosen)
	_sheet()


func _moved() -> void:
	if _main_button == null or lib.busy != chosen:
		return
	_main_button.part = float(lib.got) / lib.need if lib.need > 0 else 0.0
	_main_button.text = "%s OF %s" % [Library.size_text(lib.got), Library.size_text(lib.need)] if lib.need > 0 else "LOOKING AT WHAT YOU HAVE"
	_main_button.get_child(0, true).queue_redraw()


func _ended(id: String, error: String) -> void:
	if id == chosen:
		_say(error if error != "" else "Ready. %s were downloaded." % Library.size_text(lib.got), error != "")


func _play() -> void:
	_save_card()
	var error: String = player.play(lib.row(chosen), lib.pack_path(chosen), online.get(chosen, false))
	_say(error if error != "" else "The game is opening. Leave this window as it is: the card is waiting when you come back.", error != "")


func _back(id: String) -> void:
	var s: Dictionary = Player.sessions(id).back()
	if id != chosen:
		_choose(id)
	DisplayServer.window_request_attention()
	if int(s.code) != 0:
		_say("The game ended by itself (code %d). Write down what you were doing: the report takes the error lines with it." % int(s.code), true)
	elif int(s.seconds) < 8:
		_say("The game closed after %d seconds. If you did not close it, save the report and send it." % int(s.seconds), true)
	else:
		_say("You played for %s. Mark the card while you remember." % _length(int(s.seconds)))


static func _length(s: int) -> String:
	return "%d seconds" % s if s < 90 else "%d minutes" % roundi(s / 60.0)


func _copy(from: String) -> void:
	var error := Player.copy_save(from, chosen)
	_say(error if error != "" else "Copied. The save it came from is as it was.", error != "")


func _again() -> void:
	var error := Player.set_aside(chosen)
	_say(error if error != "" else "The old save was put to one side, in the saves folder. This version starts new.", error != "")


func _remove() -> void:
	said = "Removed from this computer. Its save is kept."
	bad = false
	lib.remove(chosen)


# --- The card's answers and the report ---

func _read_card(id: String) -> Dictionary:
	var path := "%s/%s.json" % [CARDS, id]
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var c: Dictionary = d if d is Dictionary else {}
	for k: String in ["marks", "notes"]:
		if not c.get(k) is Dictionary:
			c[k] = {}
	c["overall"] = str(c.get("overall", ""))
	return c


func _save_card() -> void:
	if chosen == "" or _card.is_empty() or (_card.marks.is_empty() and _card.notes.is_empty() and _card.overall == "" and not FileAccess.file_exists("%s/%s.json" % [CARDS, chosen])):
		return
	var f := FileAccess.open("%s/%s.json" % [CARDS, chosen], FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_card))


func _report() -> void:
	_save_card()
	var text := report_text(lib.row(chosen), _card)
	var path := "%s/%s_%s.md" % [REPORTS, chosen, Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null or not f.store_string(text):
		filed = "The report could not be saved."
	else:
		f.close()
		DisplayServer.clipboard_set(text)
		filed = "Copied: paste it into the chat. It is also saved as %s." % path.get_file()
	_filed.text = filed


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_card()


static func report_text(v: Dictionary, card: Dictionary) -> String:
	var out := PackedStringArray(["# Test report: %s" % v.title, "",
		"Desktop %d, code %s, pack %s" % [int(v.build), v.get("commit", "") if str(v.get("commit", "")) != "" else "not noted", str(v.sha256).left(12)],
		"%s, %s" % [OS.get_name(), RenderingServer.get_video_adapter_name() if RenderingServer.get_video_adapter_name() != "" else "no graphics card named"]])
	var total := 0
	var errors := []
	var fell := 0
	var played := Player.sessions(v.id)
	for s: Dictionary in played:
		total += int(s.seconds)
		fell += int(int(s.code) != 0)
		for e: Variant in s.errors:
			if not e in errors:
				errors.append(e)
	out.append("Played %d times, %s in all%s" % [played.size(), _length(total), ", ended by itself %d times" % fell if fell > 0 else ""])
	out.append_array(["", "## What was tried", ""])
	for t: Variant in v.card.get("try", []):
		var mark: String = {"good": "GOOD", "bad": "BAD"}.get(card.marks.get(t.id, ""), "not marked")
		out.append("- **%s** %s" % [mark, t.text])
		if str(card.notes.get(t.id, "")).strip_edges() != "":
			out.append("  - Note: " + str(card.notes[t.id]).strip_edges())
	if str(card.overall).strip_edges() != "":
		out.append_array(["", "## Anything else", "", str(card.overall).strip_edges()])
	var noted := Player.notes(v.id)
	if not noted.is_empty():
		out.append_array(["", "## Noted while playing (F8)", ""])
	for n: Dictionary in noted:
		var place := PackedStringArray()
		for k: String in ["scene", "region", "floor", "at", "level", "fighting", "fps", "quests"]:
			if n.has(k):
				place.append("%s %s" % [k, ", ".join(PackedStringArray(n[k])) if n[k] is Array else int(n[k]) if n[k] is float else n[k]])
		out.append("- **%s** %s" % [str(n.get("time", "")).replace("T", " "), str(n.get("text", "")) if str(n.get("text", "")) != "" else "(no words)"])
		out.append("  - %s%s" % ["; ".join(place), "; picture " + str(n.file) if n.file != "" else ""])
		for e: Variant in n.get("errors", []):
			if not e in errors:
				errors.append(e)
	if not errors.is_empty():
		out.append_array(["", "## Error lines from the game", "", "```"])
		out.append_array(PackedStringArray(errors))
		out.append("```")
	return "\n".join(out) + "\n"

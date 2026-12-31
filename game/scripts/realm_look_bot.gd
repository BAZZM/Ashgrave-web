extends RefCounted
## ---- A war's server looked in on from a story save, read only (tools/check.js scenario `war-look`; realm_session.gd):
## `--autoplay=gather --start=raid --war-at=127.0.0.1:PORT --war-bot=l`, in a home where `--war-bot=g` has founded a clan there before.
## A raid of the story's own is under way when the clan's page is opened. The page is pressed as a player presses it; the check
## kills the server and starts it again meanwhile. The story's data, the place the hero stands, the save on disk and the raid
## are compared before and after. Prints "WARO l <name> ok=" per check. With `--look-show` it stays on the page for a picture.

const Clan := preload("res://scripts/clan.gd")

var bot
var ow
var raid
var said: Array = []


func _init(owner_bot) -> void:
	bot = owner_bot
	ow = bot.ow
	raid = ow.raid


func _data() -> String:
	return JSON.stringify(Run.data)


func _disk() -> String:
	return FileAccess.get_file_as_string(Run._path(Run.SAVE_PATH))


func _where() -> Array:
	return [ow.hero_pos, ow.hero_yaw, ow.cam_yaw]


func run() -> void:
	raid.calls = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look-key=") and OS.has_feature("web"):  # a picture is taken in a browser, which was never in that war
			JavaScriptBridge.eval("localStorage.setItem('ashgrave_war_online_v1', '%s')" % JSON.stringify({"settings": {"war_key": a.trim_prefix("--look-key=")}}), true)
	raid.begin(7)
	for i in 40:
		raid.tick()
	Run.no_save = false  # a robot's game keeps nothing; this one is about what is kept
	Run.save()
	var rules: RefCounted = raid.rules
	var crew: Array = rules.crew.keys()
	var tick: int = raid.sim.tick
	ow.hud.open("clan")
	await ow.get_tree().process_frame
	await ow.get_tree().process_frame
	var s: RefCounted = ow.clan.session()
	s.told = func(r: Dictionary) -> void: said.append(r)
	# From here to the end the page is open, and the story stands still.
	var data := _data()
	var disk := _disk()
	var place := _where()
	bot._say("local", s.authority() == "local" and is_same(s.clan(), Run.data.clan) and raid.on() and not crew.is_empty(), "crew=%d" % crew.size())
	var page: RefCounted = ow.hud._part("clan")
	bot._say("offered", page.look_in().has_area(), str(page.look_in()))
	page.press(page.look_in().get_center())
	var got: bool = await bot._wait(func() -> bool: return s.state == "in", 15.0)
	var c: Dictionary = s.clan()
	bot._say("in", got and s.authority() == "look" and c.get("name") == "Slate Wolves" and c.members.size() == 2 and s.view.here.size() == 1 and int(c.vault.items.get("oak_log", 0)) == 9 and Clan.power(c) > 0,
		"state=%s clan=%s members=%s here=%s flags=%s" % [s.state, c.get("name"), c.get("members", {}).size(), s.view.get("here"), s.view.get("flags", []).map(func(f): return f.name)])
	if "--look-show" in OS.get_cmdline_user_args():
		print("WARO l shown")
		await ow.get_tree().create_timer(600.0).timeout
	var no: String = ow.clan.move("oak_log", 1, true)
	bot._say("read_only", no != "" and said.size() == 1 and not said[0].ok and said[0].by == "look" and _data() == data, "why='%s'" % no)
	print("WARO l kill")
	bot._say("lost", await bot._wait(func() -> bool: return s.state == "lost", 30.0) and s.clan().get("name") == "Slate Wolves" and s.looking() and _data() == data)
	print("WARO l start")
	bot._say("again", await bot._wait(func() -> bool: return s.state == "in", 40.0) and s.clan().get("name") == "Slate Wolves" and s.clan().members.size() == 2)
	bot._say("frozen", is_same(raid.rules, rules) and raid.sim.tick == tick and rules.crew.keys() == crew, "tick=%d" % raid.sim.tick)
	page.press(page._realm._end().get_center())
	bot._say("back", s.authority() == "local" and is_same(s.clan(), Run.data.clan) and page.realm() == null)
	bot._say("data", _data() == data, "%d characters" % data.length())
	bot._say("disk", _disk() == disk and disk.length() > 100, "%d characters" % disk.length())
	bot._say("place", _where() == place, str(place))
	# In once more, and the page closed on it: the line goes with the page.
	page.press(page.look_in().get_center())
	await bot._wait(func() -> bool: return s.state == "in", 15.0)
	var code := String(s._key.sha256_text()).left(12)  # who the player is over there
	ow.hud._close()
	bot._say("closed", await bot._wait(func() -> bool: return not s.looking() and s._ws == null, 5.0) and not Run.data.clan.members.has("p" + code) and not _disk().contains(code))
	# An order of the story's own goes to the story's own clan, at once and in order.
	said = []
	Run.add_mat("oak_log", 2)
	var a: String = ow.clan.move("oak_log", 1, true)
	var b: String = ow.clan.move("oak_log", 1, false)
	bot._say("orders", a + b == "" and said.map(func(r): return [r.do, r.ok, r.by]) == [["put", true, "local"], ["take", true, "local"]] and said[1].n == said[0].n + 1, "%s %s %s" % [a, b, said])
	# The same raid goes on to its one end.
	var ends := 0
	for i in 6000:
		if not raid.on():
			break
		raid.tick()
	ends += 1 if not raid.report.is_empty() else 0
	var kept: Array = Run.data.clan.log.duplicate(true)
	raid._close_report()
	for i in 60:
		await ow.get_tree().process_frame
		ends += 1 if not raid.report.is_empty() or raid.on() else 0
	bot._say("one_end", ends == 1 and Run.data.clan.get("log", kept) == kept, "ends=%d" % ends)

extends RefCounted
## ---- The scar map (raid_scar.gd, raid_scar_page.gd; tools/check.js scenario `war-scar`): `--autoplay=gather --start=raid --war-bot=s`.
## First the record on raids made up here, a story raid's events and the shared war's, then three raids of the game's own. Prints
## "WARO s <name> ok=" per check. With `--scar-show` it holds the second raid's map for a picture.

const Clan := preload("res://scripts/clan.gd")
const Scar := preload("res://scripts/raid_scar.gd")

var bot
var ow
var raid


func _init(owner_bot) -> void:
	bot = owner_bot
	ow = bot.ow
	raid = ow.raid


func _words(g: Dictionary) -> String:
	return ow.clans().words(g)


func _key(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	raid.input(ow.hud, e)


## A raider with a sack walks from the vault due east to 100 m. The hero stands at `eye`, or nowhere.
func _made(names: Dictionary, eye: Variant) -> Dictionary:
	var s: RefCounted = Scar.new()
	var st: Dictionary = Run.data.clan
	var v := Vector2i(int(st.vault.at[0]) * 100, int(st.vault.at[1]) * 100)
	var wall: String = Clan.edge(st)[7]
	s.begin(st, "east", 50, 1000, "c1")
	var eyes: Array = [] if eye == null else [eye]
	var m := Scar.mid_of(wall)
	s.hear({"e": names.wall, "t": 60, "clan": "c1", "key": wall, "x": m.x, "z": m.y, "health": 100, "down": false}, eyes)
	s.hear({"e": names.wall, "t": 90, "clan": "c2", "key": Clan.edge(st)[3], "x": 0, "z": 0, "health": 0, "down": true}, eyes)  # another clan's
	s.hear({"e": names.wall, "t": 80, "clan": "c1", "key": wall, "x": m.x, "z": m.y, "health": 0, "down": true}, eyes)
	s.hear({"e": names.rob, "t": 100, "p": "x", "goods": {"oak_log": 12}}, eyes)
	for i in 200:
		s.step(100 + i, {"x": v + Vector2i(i * 50, 0)}, eyes)
	s.hear({"e": "raid_gone", "t": 300, "p": "x"}, eyes)
	return s.rec


func run() -> void:
	raid.calls = false
	Run.no_save = false
	var st: Dictionary = Run.data.clan
	var claims: Array = st.claims.duplicate(true)
	var v := Vector2i(int(st.vault.at[0]) * 100, int(st.vault.at[1]) * 100)
	var edge: int = 0
	for q: Array in claims:
		edge = maxi(edge, int((q[0] + 1) * Clan.SQUARE * 100))
	var story := {"wall": "raid_wall", "rob": "raid_robbed"}

	# Nobody by: the trail ends at the hem of the land.
	var a := _made(story, null)
	var way: Array = a.sacks[0].way
	bot._say("hem", way.size() > 2 and way.all(func(p: Array) -> bool: return p[0] <= edge + Scar.HEM + 1) and way[-1][0] > edge and int(a.sacks[0].left) >= 0, "last=%s edge=%d" % [way[-1], edge])
	# Somebody stands out in the field: it is seen again there, after a gap, and lost for good past their sight.
	var eye := v + Vector2i(6500, 1000)
	var b := _made(story, eye)
	way = b.sacks[0].way
	var gaps: int = way.filter(func(p: Array) -> bool: return p[3] == 1).size()
	bot._say("eye", gaps == 1 and way[-1][0] > edge + 3000 and Vector2(way[-1][0] - eye.x, way[-1][1] - eye.y).length() <= Scar.EYE and way[-1][0] < v.x + 199 * 50 - 500, "last=%s gaps=%d points=%d" % [way[-1], gaps, way.size()])
	# The shared war's events make the same record.
	var c := _made({"wall": "o_wall", "rob": "o_took"}, eye)
	bot._say("realm", JSON.stringify(c) == JSON.stringify(b) and b.marks.size() == 2)
	var back: Dictionary = Scar.clean(JSON.parse_string(JSON.stringify(b)))
	var told: Array = Scar.story(b, _words)
	bot._say("kept", str(Scar.story(back, _words)) == str(told) and told.size() == 2 and told[0].head == "LAST WALL HIT" and "fell" in told[0].text and Scar.clean({"v": 1}).is_empty() and Scar.clean(null).is_empty(), str(told))

	# A raid with nobody home. What the raiders really did is written down beside it.
	bot.bots._ar_put(Land.START, 0.0)
	await bot.bots._ar_ready(Land.START)
	raid.strength = 3
	raid.begin(7)
	var far := 0.0
	while raid.on():
		for id in raid.rules.crew:
			if not raid.rules.crew[id].goods.is_empty() and raid.sim.players.has(id):
				far = maxf(far, Vector2(raid.sim.players[id].x - v.x, raid.sim.players[id].z - v.y).length())
		raid.tick()
		if raid.on() and raid.sim.tick % 60 == 0:
			await ow.get_tree().process_frame
	var hero := Vector2(ow.hero_pos.x, ow.hero_pos.z) * 100.0
	var r: Dictionary = raid.scar
	var seen := 0.0
	var fair := true
	for s: Dictionary in r.get("sacks", []):
		for p: Array in s.way:
			seen = maxf(seen, Vector2(p[0] - v.x, p[1] - v.y).length())
			fair = fair and (Scar.on_land(claims, p[0], p[1], Scar.HEM) or Vector2(p[0], p[1]).distance_to(hero) <= Scar.EYE)
	told = Scar.story(r, _words)
	bot._say("nobody_home", fair and far > seen + 1000.0 and told.size() == 3 and told[0].head == "LAST WALL HIT" and told.any(func(l): return l.head == "YOUR BANNER"), "seen=%d m, they went on to %d m: %s" % [seen / 100, far / 100, told])
	var one: Array = Scar.choices(r, Run.data.clan)
	bot._say("one_choice", one.size() == 1 and one[0].what == "follow", str(one))
	bot._say("first", raid._scar_on() and not raid.report.is_empty())
	_key(KEY_E)
	bot._say("then_report", not raid._scar_on() and not raid.report.is_empty())
	_key(KEY_E)
	bot._say("then_planting", raid.report.is_empty() and ow.clan.planting)
	ow.clan.cancel()

	# A raid that opens the wall, takes one sack and goes; the banner stands.
	(load("res://scripts/test_start.gd") as GDScript)._camp(Run.data)
	ow.clan.load_saved()
	Run.data.clan.vault.items.oak_log = 40
	raid.feud = (load("res://scripts/feud.gd") as GDScript).new(raid)  # the story's own war, so that the map is kept with it
	raid.begin(8)
	while raid.on():
		if raid.rules.phase == "storm" and raid.rules.crew.values().any(func(k): return not k.goods.is_empty()):
			raid.rules._leave()
		raid.tick()
		if raid.on() and raid.sim.tick % 60 == 0:
			await ow.get_tree().process_frame
	r = raid.scar
	var all: Array = Scar.choices(r, Run.data.clan)
	bot._say("two_choices", ow.clan.has() and all.size() == 2 and all[0].what == "mend" and all[1].what == "follow", str(all))
	if "--scar-show" in OS.get_cmdline_user_args():
		print("WARO s shown")
		await ow.get_tree().create_timer(600.0).timeout
	var mats := JSON.stringify([Run.data.mats, Run.data.gold, Run.data.clan.vault])
	_key(KEY_2)
	_key(KEY_1)
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(Run._path(Run.SAVE_PATH)))
	bot._say("pin", r.pin.what == "mend" and kept is Dictionary and kept.feud.scar.pin.what == "mend" and JSON.stringify([Run.data.mats, Run.data.gold, Run.data.clan.vault]) == mats, "pin=%s" % r.pin)
	_key(KEY_E)
	_key(KEY_E)
	# As a game started anew finds it.
	raid.scar = {}
	bot._say("read_back", raid.has_scar() and raid.scar.pin.what == "mend" and str(Scar.choices(raid.scar, Run.data.clan)) == str(all))
	ow.hud.open("clan")
	var page: RefCounted = ow.hud._part("clan")
	await ow.get_tree().process_frame
	page.press(page._scars().get_center())
	var again: bool = raid._scar_on() and ow.hud.screen == ""
	_key(KEY_E)
	bot._say("looked_at_again", again and not raid._scar_on() and raid.report.is_empty())
	Run.data.clan.vault.items = {"oak_log": 60, "copper_ore": 30, "iron_ore": 6}
	bot.bots._ar_put(Vector3(v.x * 0.01, 0, v.y * 0.01 + 3.0), 0.0)
	var no: String = ow.clan.mend_all()
	bot._say("mended", no == "" and await bot._wait(func() -> bool: return raid.scar.pin.is_empty(), 60.0) and Scar.choices(raid.scar, Run.data.clan).size() == 1, "why='%s' left=%s" % [no, raid.scar.pin])
	raid.show_scar()
	_key(KEY_1)
	_key(KEY_E)
	var to: Dictionary = raid.scar.pin
	bot.bots._ar_put(Vector3(float(to.x) * 0.01, 0, float(to.z) * 0.01), 0.0)
	var had := JSON.stringify([Run.data.mats, Run.data.gold])
	Run.captions.clear()
	bot._say("followed", to.what == "follow" and await bot._wait(func() -> bool: return raid.scar.pin.is_empty(), 20.0) and JSON.stringify([Run.data.mats, Run.data.gold]) == had, "%s" % [Run.captions])

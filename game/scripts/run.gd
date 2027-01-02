class_name Run
extends RefCounted

const SAVE_PATH := "user://save.json"
const FLOORS := 5

const BUILD := 32

## Boons are bought with cinders (buy_boon; the BOONS screen of world_hud_skills.gd). An old save's still count.
const BOONS := {
	"edge": {"name": "Keen Edge", "desc": "+15% sword damage", "max": 6},
	"vitality": {"name": "Vitality", "desc": "+20 maximum health", "max": 6},
	"bulwark": {"name": "Bulwark", "desc": "+25 shield strength", "max": 4},
	"ember": {"name": "Ember Heart", "desc": "Surge fills 30% faster", "max": 3},
	"quick": {"name": "Quick Hands", "desc": "Wider parry timing", "max": 3},
	"fleet": {"name": "Fleet Foot", "desc": "+1 dodge charge", "max": 2},
	"leech": {"name": "Blood Oath", "desc": "Each parry heals 6 health", "max": 3},
}


static var data: Dictionary = {}
static var loaded := false
static var title_seen := false
static var no_save := false


static var encounter := {}
static var spawn: Variant = "entrance"
static var captions: Array = []
static var xp_log: Array = []
static var appearance_rev := 0
static var resumed := false


const Quality := preload("res://scripts/quality.gd")
const Loot := preload("res://scripts/loot.gd")
const Tune := preload("res://scripts/combat_tune.gd")
const Rules := preload("res://scripts/combat_rules.gd")
const Marks := preload("res://scripts/skill_marks.gd")
## Set for this session only by ?quality=safe|full on the page address (or --quality=safe as a user arg):
## it wins over the saved level and is never saved.
static var quality_override := ""
static var _q_read := false
## Counts level changes, so later lanes can notice one (gated features still load only with a scene).
static var quality_rev := 0
## Set once the cheap levers have been applied as safe in this session: the level in force then stays safe until the next
## launch even if the player picks Full (allocating full-size buffers on a phone that has been crashing is the wrong moment).
static var _q_held_safe := false


## The cutscene player (cutscene.gd, 690 lines), loaded at first use: a story beat (Quests, a new game), a duel or the
## journal. Until then nothing can be waiting, so the HUD's every-frame question loads nothing (10 Dec, phone tier).
## (The path is written out twice, not a constant: pin-content holds Run's constants.)
static func cutscene() -> GDScript:
	return load("res://scripts/cutscene.gd") as GDScript


static func cutscene_waiting() -> bool:
	return ResourceLoader.has_cached("res://scripts/cutscene.gd") and str(cutscene().call(&"pending")) != ""


## A new duel (duel.gd), loaded by path: naming the class Duel in a script compiles the whole duel (its HUD, foes, effects:
## about 3,000 lines, a few MB of malloc) when that script loads, which for the land means at the title (10 Dec, phone tier).
static func new_duel() -> Node3D:
	return (load("res://scripts/duel.gd") as GDScript).new()


## True for a duel scene (duel.gd), without naming the class (see new_duel).
static func is_duel(n: Variant) -> bool:
	return n is Node and is_instance_valid(n) and (n as Node).get_script() != null and ((n as Node).get_script() as Script).resource_path == "res://scripts/duel.gd"


## True for the tower (world.gd), without naming its class: the land's scripts ask, and the name would load the tower with them.
static func is_tower(n: Variant) -> bool:
	return n is Node and is_instance_valid(n) and (n as Node).get_script() != null and ((n as Node).get_script() as Script).resource_path == "res://scripts/world.gd"


static func apply_web_settings(vp: Viewport) -> void:
	quality_apply(vp)


## One place that applies a quality level to a viewport and to the lights and skies already in the scene.
## Call again after the level changes: nothing needs a reload.
static func quality_apply(vp: Viewport) -> void:
	var level := quality_level()
	if level == "safe":
		_q_held_safe = true
	Quality.smooth = quality_smooth()
	Quality.apply(vp, level)


static func _quality_read_override() -> void:
	if _q_read:
		return
	_q_read = true
	var q := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			q = a.substr(10)
	if q == "" and OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('quality') || ''", true)
		if v is String:
			q = v
	_q_smooth = q == "smooth"
	quality_override = "full" if _q_smooth else q if Quality.valid(q) else ""


## SMOOTH: Full at a lower 3D resolution (Quality.SMOOTH_K), the save's settings.smooth or ?quality=smooth.
static var _q_smooth := false


static func quality_smooth() -> bool:
	_quality_read_override()
	if quality_override != "":
		return _q_smooth
	return quality_saved() == "full" and bool(data.settings.get("smooth", false))


## The level in force: "full" or "safe". Going to Full from safe takes effect at the next launch (see _q_held_safe).
static func quality_level() -> String:
	_quality_read_override()
	if quality_override != "":
		return quality_override
	var q := quality_saved()
	return "safe" if _q_held_safe and q == "full" else q


## The compressed texture formats this device's GL context offers, as a one-line label for the QUALITY screen (lane G4a):
## "GPU textures: ETC2 ASTC", "GPU textures: none", or "" (not the web build, or no context to ask). Read once, from the
## engine's own canvas context (getContext of the same type returns the existing one, so no second context is made).
static var _gpu_line := "?"


static func gpu_textures() -> String:
	if _gpu_line != "?":
		return _gpu_line
	_gpu_line = ""
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("(function(){try{var c=document.getElementById('canvas');var g=c&&c.getContext('webgl2');if(!g)return '';var e=(g.getSupportedExtensions()||[]).map(function(x){return x.replace(/^(WEBKIT_|MOZ_)/,'')});var o=[];[['WEBGL_compressed_texture_s3tc','S3TC'],['WEBGL_compressed_texture_etc','ETC2'],['WEBGL_compressed_texture_astc','ASTC'],['EXT_texture_compression_bptc','BPTC']].forEach(function(p){if(e.indexOf(p[0])>=0)o.push(p[1])});return o.join(' ')||'none'}catch(x){return ''}})()", true)
		if v is String and v != "":
			_gpu_line = "GPU textures: " + v
	return _gpu_line


## What the player chose (the session override, else the save): what the QUALITY button shows.
static func quality_choice() -> String:
	_quality_read_override()
	return quality_override if quality_override != "" else quality_saved()


## A phone or tablet (the same test as Look.handheld(), which run.gd cannot name: Look depends on Run).
## 10 Dec (two tiers): on the web a device that reports 4 GB of memory or less counts too, as index.html does (TIER).
static func _handheld() -> bool:
	if OS.has_feature("web"):
		# The page's own test (index.html PHONE, made before the engine started) when there is one, so both always agree.
		var v: Variant = JavaScriptBridge.eval("(window.__ag && typeof window.__ag.phone === 'boolean') ? (window.__ag.phone ? 1 : 0) : (((navigator.maxTouchPoints > 0 && matchMedia('(pointer: coarse)').matches) || (navigator.deviceMemory > 0 && navigator.deviceMemory <= 4)) ? 1 : 0)", true)
		return (v is int or v is float) and int(v) == 1
	# The desktop build is never one. (DisplayServer.is_touchscreen_available() is true on every desktop here: the project
	# turns mouse clicks into touches, and that is all the engine asks off the web and off a phone.)
	return OS.has_feature("mobile")


## The level in the save (ignores the session override).
static func quality_saved() -> String:
	ensure_loaded()
	# A phone or tablet starts in safe (3 Dec: the phone is the lower-quality mode); the player can still pick Full.
	var q := str(data.settings.get("quality", "safe" if _handheld() else Quality.DEFAULT))
	# A level this build does not know (a later build's) is read as the nearest safe choice, and left stored untouched.
	return q if Quality.valid(q) else "safe"


## A desktop-only asset (res://desk/...), or null on the phone tier: Quality.desk().
static func desk(path: String) -> Resource:
	return Quality.desk(path, quality_level())


## True on the desktop build's High (Quality.DESK_FULL): the desktop build at Full, without `--high=0`. Never on the web.
static func quality_high() -> bool:
	return Quality.high(quality_level())


## Ask before loading or showing anything heavy: Run.quality_allows("textures"), ("models"), ("shadows").
static func quality_allows(feature: String) -> bool:
	return Quality.allows(quality_level(), feature)


## True when the saved level was chosen by the game after repeated memory deaths (not by the player).
static func quality_is_auto() -> bool:
	return quality_saved() != Quality.DEFAULT and bool(data.settings.get("q_auto", false))


static func quality_tune_light(l: Light3D) -> void:
	Quality.tune_light(l, quality_level())


static func quality_tune_sky(sky: Sky) -> void:
	Quality.tune_sky(sky, quality_level())


## The small key the page reads before the engine starts (the pixel-ratio cap): kept in step with the saved level.
static func _quality_store(level: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{localStorage.setItem('ashgrave_quality','%s')}catch(e){}" % level, true)


## Change the saved level. auto=true only from the memory-death rule in perf.gd. A player's choice also
## ends the session override and re-arms the automatic rule (q_auto_done). q_mark: deaths before it are not counted again.
static func set_quality(level: String, auto := false) -> void:
	if not Quality.valid(level):
		return
	ensure_loaded()
	var s: Dictionary = data.settings
	s.quality = level
	quality_rev += 1
	_quality_store(level)
	s.q_auto = auto
	s.q_mark = Time.get_unix_time_from_system() * 1000.0
	if auto:
		s.q_auto_done = true
		s.q_auto_n = int(s.get("q_auto_n", 0)) + 1
	else:
		s.q_auto_done = false
		quality_override = ""
	save()


static func defaults() -> Dictionary:
	return {
		"bloodline": 1, "loop": 0, "floor": 1, "level": 1, "xp": 0,
		"best_floor": 1, "kills": 0, "boons": {},
		"tutorial_done": false, "assist": true, "sound": true, "buttons": false, "gesture_hint": false, "calm": false, "train": {},

		"version": SAVE_VERSION, "gold": 0, "cinders": 0,
		"inventory": Items.STARTING.values().filter(func(x): return x != ""),
		"equipped": Items.STARTING.duplicate(),

		"potions": 1, "unlocked": 1, "relics": [], "slain": [], "opened": [], "met": [],
		"upgrades": {},

		"skills": {}, "mats": {}, "tools": {"axe": 0, "pick": 0},
		"ow_x": Land.START.x, "ow_z": Land.START.z, "in_tower": false,
		"task": {}, "ow_opened": [], "skills_seeded": false, "visited": [],

		"lore": [], "respawn": {}, "tower_slain": [], "stamp": 0, "mastery": {}, "perks": {}, "quests": {}, "flags": {},

		"pid": "", "pname": "", "online": true, "pvp_w": 0, "pvp_l": 0,

		"settings": {},

		"looted": [],

		"spares": {},
		"forged": {}, "wrought": {},
		"edge": {},
		"whetstones": 0,

		"sold": [],

		"builds": [],

		"clan": {},

		"rival": {},

		"hints": {},

		"bk": {},

		"bk_slip": {},

		"tally": {},

		"xpc": 2,
	}

const WEB_KEY := "ashgrave_save_v1"
## An unreadable save is kept here before a new game is saved over it (one copy: the last one found). On the web it
## is the localStorage key WEB_KEY + "_bad".
const BAD_PATH := "user://save.bad.json"
## save() writes here and then renames it over SAVE_PATH, so a save cut short never leaves half a file.
const TMP_PATH := "user://save.json.tmp"
const SAVE_VERSION := 3


static func ensure_loaded() -> void:
	if loaded:
		return
	loaded = true
	data = defaults()
	var text := ""
	var from_file := false

	test_start_read()
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval(
			"(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % _key(), true)
		if v is String:
			text = v
	if text == "" and FileAccess.file_exists(_path(SAVE_PATH)):
		var f := FileAccess.open(_path(SAVE_PATH), FileAccess.READ)
		if f:
			text = f.get_as_text()
			from_file = true
	# The game stopped between save()'s two steps (where a rename first removes the old file): the whole new save is
	# still under its first name.
	if text == "" and not OS.has_feature("web") and not FileAccess.file_exists(_path(SAVE_PATH)) and FileAccess.file_exists(_path(TMP_PATH)):
		var whole := JSON.new()
		var tmp_text := FileAccess.get_file_as_string(_path(TMP_PATH))
		if whole.parse(tmp_text) == OK and whole.data is Dictionary:
			text = tmp_text
	if text != "":
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary:
			if not parsed.has("xpc"):
				data.xpc = 1
			for k in parsed:
				if data.has(k) and typeof(parsed[k]) == typeof(data[k]) or k in INT_KEYS or k in FLOAT_KEYS:
					data[k] = parsed[k]
				elif not data.has(k) and (parsed[k] is Dictionary or parsed[k] is Array):
					data[k] = parsed[k] if k == "halls" else whole(parsed[k])  # what a place keeps of its own (survey, way, nab_race...): not in defaults()
		else:
			_keep_bad(from_file)
	else:
		data["feet"] = {"second": 0}  # a new hero has yet to learn the second jump (overworld_hero.gd knows_second); every older save has it
	# A test start (--start=act2): its own save is kept from one launch to the next, and made anew when there is none,
	# when it was made for another start or level, or when --start-fresh (?fresh=1) asks.
	if test_start != "":
		var made := str(data.settings.get("test_start", ""))
		var want := "%s:%d" % [test_start, test_level]
		if made != want or test_fresh:
			test_seed()
			print("TEST START %s made (combat %d)" % [want, combat_level()])
		else:
			print("TEST START %s resumed (combat %d)" % [want, combat_level()])

	for k in INT_KEYS:
		data[k] = maxi(int(data[k]), 0 if k in ["loop", "xp", "kills", "gold", "cinders", "potions", "stamp", "pvp_w", "pvp_l"] else 1)
	data.floor = clampi(int(data.floor), 1, FLOORS)
	_migrate()
	_quality_store(quality_saved())

	if now() - int(data.stamp) < 240000 and int(data.stamp) > 0:
		title_seen = true
		resumed = true
	Story.backfill_lore()
	_purse = int(data.gold)
	(load("res://scripts/lantern_book.gd") as GDScript).call(&"opened")  # the Lantern House's ledger: open rounds are closed, the purse hears of them
	Quests.sync()


## `v` as it was before it was saved: JSON knows no whole numbers, and [1.0].has(1) is false.
static func whole(v: Variant) -> Variant:
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	if v is Array:
		return v.map(whole)
	if v is Dictionary:
		for k in v:
			v[k] = whole(v[k])
	return v


## The stored save could not be read, and the next save() writes a new game over it: its text is kept first.
static func _keep_bad(from_file: bool) -> void:
	print("SAVE unreadable: a new game starts; the old text is kept (%s)" % (_path(BAD_PATH) if from_file else _key() + "_bad"))
	if from_file:
		DirAccess.copy_absolute(_path(SAVE_PATH), _path(BAD_PATH))
	elif OS.has_feature("web"):
		JavaScriptBridge.eval("try{var t=localStorage.getItem('%s');if(t)localStorage.setItem('%s_bad',t)}catch(e){}" % [_key(), _key()], true)


## ---- Test starts (test_start.gd, docs/TEST_START.md): `--start=act2|act3` as a game argument, `?start=` on the page.
## The game then plays on a save of its own, made at that point of the story: a different localStorage key and
## different files (_key, _path), so the player's own save is never read for play and never written.
## (Their names are written out in the functions, not constants: pin-content holds Run's constants.)
static var test_start := ""
## `--start-level=N` (`?level=N`): the combat level of the made save, 0 for the start's own.
static var test_level := 0
static var test_fresh := false
static var _ts_read := false
static var _scratch := false


static func test_script() -> GDScript:
	return load("res://scripts/test_start.gd") as GDScript


static func test_start_read() -> void:
	if _ts_read:
		return
	_ts_read = true
	var v := ""
	var lv := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--start="):
			v = a.substr(8)
		elif a.begins_with("--start-level="):
			lv = a.substr(14)
		elif a == "--start-fresh":
			test_fresh = true
		elif a == "--padtest" and not OS.has_feature("web"):
			# The gamepad's self-test (desk_test.gd) plays a new game in a file of its own.
			_scratch = true
			for p in [SAVE_PATH, TMP_PATH, BAD_PATH]:
				DirAccess.remove_absolute(_path(p))
	if v == "" and OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("(function(){var p=new URLSearchParams(location.search);return [p.get('start')||'',p.get('level')||'',p.get('fresh')||''].join('|')})()", true)
		if q is String and q.count("|") == 2:
			v = q.get_slice("|", 0)
			lv = q.get_slice("|", 1)
			test_fresh = q.get_slice("|", 2) not in ["", "0"]
	if v == "" or not test_script().call(&"valid", v):
		return
	test_start = v
	test_level = clampi(int(lv), 0, 99)


## The save of the test start, written over `data`. A few of the player's own settings come with it (read, never written).
static func test_seed() -> void:
	var own_text := ""
	if OS.has_feature("web"):
		own_text = str(JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % WEB_KEY, true))
	elif FileAccess.file_exists(SAVE_PATH):
		own_text = FileAccess.get_file_as_string(SAVE_PATH)
	var own: Variant = JSON.parse_string(own_text) if own_text.begins_with("{") else null
	data = defaults()
	if own is Dictionary:
		for k in ["settings", "assist", "sound", "buttons", "gesture_hint", "calm", "train"]:
			if own.has(k) and typeof(own[k]) == typeof(data[k]):
				data[k] = own[k].duplicate(true) if own[k] is Dictionary else own[k]
	test_script().call(&"fill", test_start, test_level)
	data.settings["test_start"] = "%s:%d" % [test_start, test_level]


static func _key() -> String:
	return WEB_KEY if test_start == "" else "ashgrave_war_online_v1" if test_start == "war" else "ashgrave_test_save_v1"


static func _path(p: String) -> String:
	if _scratch:
		return p.replace("user://save", "user://pad_save")
	return p if test_start == "" else p.replace("user://save", "user://war_save" if test_start == "war" else "user://test_save")


static func _migrate() -> void:
	data.version = SAVE_VERSION
	# Saves made before the runic xp curve keep each skill's level and its share of the way to the next.
	if int(data.get("xpc", 2)) < 2:
		for sk in data.skills:
			data.skills[sk] = Craft.xp_moved(int(data.skills[sk]))
		data.xpc = 2

	if not data.skills_seeded:
		data.skills_seeded = true
		var head := Craft.xp_for(maxi(int(data.level), 1))
		for sk in ["blade", "guard", "vitality"]:
			data.skills[sk] = maxi(int(data.skills.get(sk, 0)), head)
	for sk in data.skills:
		data.skills[sk] = int(data.skills[sk])
	for m in data.mats:
		data.mats[m] = int(data.mats[m])
	for t in ["axe", "pick"]:
		data.tools[t] = int(data.tools.get(t, 0))
	data.gold = maxi(int(data.gold), 0)
	data.cinders = maxi(int(data.cinders), 0)
	if not data.forged.is_empty():
		arms().load_save()  # generated weapons are weapons again before the bag is read
	if not data.wrought.is_empty():
		arms().load_worn()
	var inv: Array = []
	for id in data.inventory:
		if id is String and Items.exists(id) and not inv.has(id):
			inv.append(id)
	for slot in Items.SLOTS:
		var id: String = str(data.equipped.get(slot, ""))
		if id != "" and (not Items.exists(id) or Items.slot_of(id) != slot):
			id = ""
		if id == "" and Items.STARTING[slot] != "":
			id = Items.STARTING[slot]
		data.equipped[slot] = id
		if id != "" and not inv.has(id):
			inv.append(id)
	data.inventory = inv
	# What was sold and can be bought back: anything but [a known thing, how many] is dropped.
	var was: Array = data.sold
	data.sold = []
	for i in range(was.size() - 1, -1, -1):
		if was[i] is Array and was[i].size() == 2 and typeof(was[i][1]) in [TYPE_INT, TYPE_FLOAT] and (Items.exists(str(was[i][0])) or Craft.MATS.has(str(was[i][0]))):
			sold_add(str(was[i][0]), int(was[i][1]))
	var lore: Array = []
	for l in data.lore:
		if l is String and not lore.has(l):
			lore.append(l)
	data.lore = lore
	# BOOOKINESS counts per region, [wild kills, hunts handed in]: a save with anything else there starts the region at 0.
	var bk := {}
	if data.get("bk") is Dictionary:
		for r in data.bk:
			var v: Variant = data.bk[r]
			if r is String and v is Array and (v as Array).size() == 2 and typeof(v[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(v[1]) in [TYPE_INT, TYPE_FLOAT]:
				bk[r] = [maxi(int(v[0]), 0), maxi(int(v[1]), 0)]
	data.bk = bk
	# How far a calmed region has slipped (overworld_booky.gd _row): anything else there is dropped, and it has not slipped.
	var slips := {}
	if data.get("bk_slip") is Dictionary:
		for r in data.bk_slip:
			var v: Variant = data.bk_slip[r]
			if r is String and v is Array and (v as Array).size() == 4 and (v as Array).all(func(x: Variant) -> bool: return typeof(x) in [TYPE_INT, TYPE_FLOAT]):
				slips[r] = [clampi(int(v[0]), 0, 2), maxf(float(v[1]), 0.0), int(v[2]), int(v[3])]
	data.bk_slip = slips


static func add_item(id: String) -> void:
	if Items.exists(id) and not data.inventory.has(id):
		if Items.info(id).has("forged"):
			maker(id).take(id)
		else:
			data.inventory.append(id)
		save()


## The generated weapons' rules (arms.gd), loaded once one is found or a save holds one. Save key `forged`: id to row.
static func arms() -> GDScript:
	return load("res://scripts/arms.gd") as GDScript


## The generated armour's (arms_wear.gd), which come in the east's pack: null until it is here. Save key `wrought`.
static func wear() -> GDScript:
	var at := "res://scripts/arms_wear.gd"
	return load(at) as GDScript if (load("res://scripts/overworld_terrain.gd") as GDScript).call(&"east") and ResourceLoader.exists(at) else null


## The rules of the generated piece `id`.
static func maker(id: String) -> GDScript:
	return wear() if id.begins_with("f_w") else arms()


## Out of the bag for good. A generated weapon is forgotten with it: there is no other like it.
static func drop_item(id: String) -> void:
	data.inventory.erase(id)
	if data.forged.erase(id) or data.wrought.erase(id):
		Items.WEAPONS.erase(id)
		Items.ARMOUR.erase(id)
		data.upgrades.erase(id)
		data.edge.erase(id)


## Sold to the smith; what he paid.
static func sell(id: String) -> int:
	var got := Items.worth(id)
	drop_item(id)
	data.gold += got
	return got


## `--forge=SEED:LEVEL[:part=value,...]` (tests): that generated weapon in hand, any of its parts named (arms.gd `forge`).
## `--forge-wear=` is the same for armour, once its pack is here.
static func forge_arg(a: String) -> void:
	var opts := {}
	for kv in a.get_slice(":", 2).split(",", false) if a.count(":") > 1 else []:
		opts[kv.get_slice("=", 0)] = kv.get_slice("=", 1)
	var seed_ := int(a.get_slice("=", 1).get_slice(":", 0))
	if a.begins_with("--forge-wear"):
		while wear() == null:
			await Engine.get_main_loop().process_frame
		wear().forge_arg(seed_, int(a.get_slice(":", 1)), opts)
		return
	var id: String = arms().id_of(seed_)
	arms().register(id, arms().forge(seed_, int(a.get_slice(":", 1)), opts))
	arms().take(id)
	equip(id)
	print("FORGED %s %s" % [id, JSON.stringify(data.forged[id])])


## Spare copies of a weapon you own, waiting to be combined at the smith (Loot.grant puts them here).
static func spares(id: String) -> int:
	return int((data.get("spares", {}) as Dictionary).get(id, 0))


## The spare a piece can be fused with: its own first, else any spare of the same dungeon's gear; "" for none.
static func fuse_with(id: String) -> String:
	if spares(id) > 0:
		return id
	var from := Items.theme(id)
	if from != "" and data.get("spares") is Dictionary:
		for other: String in data.spares:
			if Items.theme(other) == from and spares(other) > 0:
				return other
	return ""


## How many spares that is, of every kind it takes.
static func fuse_count(id: String) -> int:
	var from := Items.theme(id)
	if from == "" or not (data.get("spares") is Dictionary):
		return spares(id)
	var n := 0
	for other: String in data.spares:
		n += spares(other) if Items.theme(other) == from else 0
	return n


static func add_spare(id: String, n := 1) -> void:
	if not data.has("spares") or not (data.spares is Dictionary):
		data["spares"] = {}
	data.spares[id] = maxi(spares(id) + n, 0)
	if int(data.spares[id]) == 0:
		data.spares.erase(id)


## What was sold over a counter and waits there to be bought back for the same garlic: `sold` holds [id, how many],
## the newest first, 24 kinds at most (the oldest is let go).
static func sold(id: String) -> int:
	for row: Array in data.sold:
		if row[0] == id:
			return int(row[1])
	return 0


## `n` more sold, or fewer when bought back (then it keeps its place). The caller saves.
static func sold_add(id: String, n: int) -> void:
	var left := sold(id) + n
	for i in data.sold.size():
		if data.sold[i][0] == id:
			if n < 0 and left > 0:
				data.sold[i][1] = left
				return
			data.sold.remove_at(i)
			break
	if left > 0:
		data.sold.push_front([id, left])
		data.sold.resize(mini(data.sold.size(), 24))


static func equip(id: String) -> bool:
	if not data.inventory.has(id):
		return false
	data.equipped[Items.slot_of(id)] = id
	save()
	return true


static func perk(id: String) -> bool:
	return data.perks.has(id)


static func perk_points() -> int:
	var total := int(combat_level() / 4)
	for id in data.mastery:
		total += mastery_level(id)
	return total - data.perks.size()


static func buy_perk(id: String) -> String:
	var p: Dictionary = Craft.PERKS[id]
	if perk(id):
		return "Already learned."
	if p.needs != "" and not perk(p.needs):
		return "Learn %s first." % Craft.PERKS[p.needs].name
	if perk_points() <= 0:
		return "No perk points. Gain combat levels or master a weapon."
	data.perks[id] = true
	save()
	return "Learned %s." % p.name


## The cinders the next level of a boon costs: one more each level.
static func boon_cost(id: String) -> int:
	return boon(id) + 1


static func buy_boon(id: String) -> String:
	var b: Dictionary = BOONS[id]
	if boon(id) >= int(b.max):
		return "%s is as strong as it gets." % b.name
	var cost := boon_cost(id)
	if int(data.cinders) < cost:
		return "Needs %d cinder%s. Clear the tower for more." % [cost, "" if cost == 1 else "s"]
	data.cinders = int(data.cinders) - cost
	data.boons[id] = boon(id) + 1
	save()
	return "%s kindled: %s." % [b.name, b.desc]


## Honedness (owner, 28 Dec): a weapon's edge, 0 to Tune.HONE.most, kept apart from its rank (`upgrades`, which fusing
## raises and nothing takes away). The smith hones it for garlic, and past the first steps for a whetstone too; it is
## what a player takes from you by downing you (`blunt`). Save keys `edge` (weapon id to steps) and `whetstones`.
static func edge(id: String) -> int:
	var d: Variant = data.get("edge", {})
	return clampi(int((d as Dictionary).get(id.trim_suffix("~"), 0)), 0, int(Tune.HONE.most)) if d is Dictionary else 0


## What the work in the blade in hand adds to an execution's share of a foe's health: times this (Tune.EXEC_MIGHT).
static var exec_might_off := false
static func exec_might() -> float:
	if exec_might_off:
		return 1.0
	var id: String = data.equipped.weapon
	var work := (1.0 + Items.rank_gain(upgrade_level(id))) * (1.0 + float(Tune.HONE.gain) * edge(id)) - 1.0
	for p: Variant in Items.info(id).get("procs", []):
		if p is Dictionary:
			work += float(Tune.EXEC_MIGHT.proc) * clampi(int(p.get("rank", 1)), 1, 3)
	return 1.0 + minf(float(Tune.EXEC_MIGHT.most), float(Tune.EXEC_MIGHT.per) * maxf(work, 0.0))


static func set_edge(id: String, n: int) -> void:
	if not (data.get("edge") is Dictionary):
		data["edge"] = {}
	data.edge[id] = clampi(n, 0, int(Tune.HONE.most))
	if int(data.edge[id]) == 0:
		data.edge.erase(id)


static func whetstones() -> int:
	return maxi(int(data.get("whetstones", 0)), 0)


static func add_whetstones(n: int) -> void:
	data["whetstones"] = maxi(whetstones() + n, 0)


## Downed by a player: the blade in hand loses Tune.HONE.loss of its edge. True when there was an edge to lose (the
## one who downed you is then owed a whetstone). The caller saves.
static func blunt() -> bool:
	var id := str(data.equipped.get("weapon", ""))
	var had := edge(id)
	if had <= 0:
		return false
	set_edge(id, had - int(Tune.HONE.loss))
	return true


## (`~` ends the id of what a re-forging offers, arms.gd: it has the rank and the edge of the piece it would replace.)
static func upgrade_level(id: String) -> int:
	return int(data.upgrades.get(id.trim_suffix("~"), 0))


static func look() -> Dictionary:
	return Items.hero_look(data.equipped, data.upgrades)


static func stats_with(id: String) -> Dictionary:
	var slot := Items.slot_of(id)
	var old: String = data.equipped[slot]
	data.equipped[slot] = id
	var st := stats()
	data.equipped[slot] = old
	return st


## The stacks of a proc that outlive a fight (procs.gd `keep`), by its id: for this session only, not saved.
static var proc_kept := {}


static func set_counts() -> Dictionary:
	var out := {}
	for slot in ["helm", "armour", "shield"]:
		var s: String = Items.info(data.equipped[slot]).get("set", "")
		if s != "":
			out[s] = int(out.get(s, 0)) + 1
	return out


## `versus`: against another player, where what generated armour does together counts for nothing, nor does a ring with `pve`.
## `worn`: the whole sets and the ring, by id, for what they do in a fight (procs.gd WORN).
static func stats(versus := false) -> Dictionary:
	var w: Dictionary = Items.info(data.equipped.weapon)
	var blade := skill("blade")
	var guard := skill("guard")
	var st := {
		"max_hp": 100.0 + 5.0 * (skill("vitality") - 1) + 20.0 * boon("vitality"),
		"damage": 7.0 * (1.0 + 0.035 * (blade - 1) + 0.15 * boon("edge")) * float(w.damage) * (1.0 + Items.rank_gain(upgrade_level(data.equipped.weapon))) * (1.0 + float(Tune.HONE.gain) * edge(data.equipped.weapon)) * (1.0 + 0.03 * mastery_level(data.equipped.weapon)),
		"shield_max": 1.2 * (guard - 1) + 25.0 * boon("bulwark"),
		"surge_rate": 1.0 + 0.3 * boon("ember"),
		"parry_window": 0.3 + minf(0.0012 * (guard - 1), 0.08) + 0.04 * boon("quick") + float(w.window),
		"dodge_max": 3 + boon("fleet"),
		"dodge_regen": 0.6 * (1.0 + 0.006 * (skill("agility") - 1)),
		"leech": 6.0 * boon("leech"),
		"slash_lock": float(w.lock),
		"break_mult": float(w.break_mult),
		"perfect_block": 0.2,
		"family": w.family, "element": w.element, "trait": str(w.get("trait", "")),
		"ranged_mult": 1.0 + 0.03 * (skill("archery") - 1),
		"spell_mult": 1.0 + 0.03 * (skill("sorcery") - 1),
		"mana_rate": 4.5 * (1.0 + 0.01 * (skill("sorcery") - 1)),
		"defence": float(guard),
		"fx": {},
		"procs": [],
		"worn": [],
	}
	if w.has("procs"):
		st.procs = (load("res://scripts/procs.gd") as GDScript).call(&"clean", w.procs)
	if perk("b1"):
		st.damage *= 1.1
	if perk("g1"):
		st.shield_max += 15.0
	if perk("g2"):
		st.dodge_max += 1
	if perk("a2"):
		st.mana_rate *= 1.3
	if perk("a3"):
		st.surge_rate *= 1.25
	st.shield_max += Marks.sum("guard", "shield", guard)
	st.mana_rate *= 1.0 + mark("sorcery", "mana")
	for slot in ["helm", "armour", "shield", "ring"]:
		var a: Dictionary = Items.info(data.equipped[slot])
		if versus and a.get("pve", false):
			continue
		var fused := 1.0 + Items.fuse_gain(upgrade_level(data.equipped[slot]))
		st.max_hp += float(a.get("hp", 0)) * fused
		st.defence += float(a.get("def", 0)) * fused
		st.shield_max += float(a.get("shield", 0)) * fused
		st.parry_window += float(a.get("window", 0.0))
		st.dodge_max += int(a.get("dodge", 0))
		st.dodge_regen *= float(a.get("dodge_regen", 1.0))
		st.surge_rate *= float(a.get("surge", 1.0))
		st.leech += float(a.get("leech", 0))
		st.damage *= float(a.get("damage", 1.0))
		if a.get("dry", false):
			st["dry"] = true
		if a.has("perfect_block"):
			st.perfect_block = float(a.perfect_block)
	# What dungeon gear does (Tune.EFFECTS), each piece at its own rank.
	for slot in ["weapon", "helm", "armour", "shield"]:
		var worn := str(data.equipped[slot])
		var what := str(Items.info(worn).get("effect", ""))
		if what != "":
			st.fx[what] = Rules.effect_sum(what, float(st.fx.get(what, 0.0)), Rules.effect(what, upgrade_level(worn) + int(Items.info(worn).get("rank", 1))))
	# A whole set's own numbers (items.json `sets` `stats`), over the bonus it shares with the set it is `like`.
	var counts := set_counts()
	for id in counts:
		if int(counts[id]) >= 3:
			st.worn.append(id)
			var more: Dictionary = Items.SETS[id].get("stats", {})
			for k in more:
				st[k] += more[k]
	var ring: Dictionary = Items.info(data.equipped.ring)
	if not ring.is_empty() and not (versus and ring.get("pve", false)):
		st.worn.append(str(data.equipped.ring))
		if ring.has("dodge_most"):
			st.dodge_max = mini(int(st.dodge_max), int(ring.dodge_most))
	if not versus and not data.wrought.is_empty() and wear() != null:
		wear().add_to(st)
	return st

const INT_KEYS := ["bloodline", "loop", "floor", "level", "xp", "best_floor", "kills", "gold", "cinders", "version", "potions", "unlocked", "stamp", "pvp_w", "pvp_l", "xpc"]
const FLOAT_KEYS := ["ow_x", "ow_z"]


static func now() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


static func respawn_due(id: String) -> bool:
	return now() >= int(data.respawn.get(id, 0))


static func set_respawn(id: String, msec: int) -> void:
	data.respawn[id] = now() + msec


## Mastery is of a kind of weapon: a generated one shares it with the weapon it is like, so selling one loses none.
const MASTERY_STEP := 1500
const MASTERY_CAP := 5


static func mastery_points(id: String) -> int:
	return int(data.mastery.get(Items.stand_in(id), 0))


static func mastery_level(id: String) -> int:
	return mini(int(mastery_points(id) / MASTERY_STEP), MASTERY_CAP)


static func gain_mastery(sword_damage: int) -> void:
	var id: String = data.equipped.weapon
	var before := mastery_level(id)
	data.mastery[Items.stand_in(id)] = int(data.mastery.get(Items.stand_in(id), 0)) + int(sword_damage * (1.0 + mark("blade", "mastery")))
	if mastery_level(id) > before:
		captions.append("%s mastery %d of 5." % [Items.info(id).name, mastery_level(id)])


## One more for the tally (world_hud_tally.gd): `kind` is foe, clean (a foe beaten with no hit taken), fell (who beat the
## hero), got (gathered), beast, made or did. A kind or an id needs no list anywhere: the page reads what is here.
static func tally(kind: String, id: String, n := 1) -> void:
	if n > 0:
		var t: Dictionary = data.tally.get_or_add(kind, {})
		t[id] = int(t.get(id, 0)) + n


## Who an encounter is against, as the tally and the loot tables name them: a foe's id, or guardian3 for a tower foe.
static func foe_key(enc: Dictionary) -> String:
	var kind := str(enc.get("kind", "guardian"))
	return str(enc.get("wild", kind + str(int(data.floor)) if kind in ["lesser", "elite", "guardian"] else kind))


## What passes through the bag is noted as the game is saved: every thing ever owned, and garlic earned (never spent).
static var _purse := -1
static func _note_bag() -> void:
	if _purse >= 0:
		tally("did", "garlic", int(data.gold) - _purse)
	_purse = int(data.gold)
	var held: Dictionary = data.tally.get_or_add("held", {})
	for id in data.inventory:
		held[id] = 1


static func save() -> void:
	if no_save:
		return
	_note_bag()
	data.stamp = now()
	var t := now()
	for id in data.respawn.keys():
		if int(data.respawn[id]) < t:
			data.respawn.erase(id)
	var text := JSON.stringify(data)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{localStorage.setItem('%s', %s)}catch(e){}" % [_key(), JSON.stringify(text)], true)
		return
	# Written beside the save, then renamed over it: a crash or a power cut mid-write leaves the old save whole.
	var tmp := FileAccess.open(_path(TMP_PATH), FileAccess.WRITE)
	if tmp:
		var ok := tmp.store_string(text)
		tmp.close()
		if ok and DirAccess.rename_absolute(_path(TMP_PATH), _path(SAVE_PATH)) == OK:
			return
	# That way failed (the folder, a lock on the file): the save is written in place, as it always was.
	var f := FileAccess.open(_path(SAVE_PATH), FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()


## True when the game was started with an argument that begins with one of `prefixes`. Only tests pass arguments (the
## page passes none), so this is how a scene decides whether to load its test robots at all.
static func args_ask(prefixes: Array) -> bool:
	for a in OS.get_cmdline_user_args():
		for p: String in prefixes:
			if a.begins_with(p):
				return true
	return false


static func boon(id: String) -> int:
	return int(data.boons.get(id, 0))


static func skill_xp(id: String) -> int:
	return int(data.skills.get(id, 0))


static func skill(id: String) -> int:
	return Craft.level_for(skill_xp(id))


## What the marks a skill has reached give of a kind (skill_marks.gd), a percentage as a share of one.
static func mark(id: String, kind: String) -> float:
	return Marks.sum(id, kind, skill(id)) / 100.0


## The oil on the blade: [element, fights left], or [] when there is none. Kept in `settings` (saved whole, so an
## older save has none), not in `flags`, which are quest state.
static func oil() -> Array:
	var o: Variant = data.settings.get("oil")
	if o is Array and o.size() == 2 and int(o[1]) > 0:
		return o
	return []


## The meal chosen in the bag and the charm that hangs on the hero (making.gd): [material, fights left, the hour a charm of a
## day comes off], or [] for none. Kept as the oil is.
static func meal() -> Array:
	return _worn("meal")


static func charm() -> Array:
	return _worn("charm")


static func _worn(kind: String) -> Array:
	var v: Variant = data.settings.get(kind)
	if v is Array and v.size() == 3 and Craft.MATS.get(str(v[0]), {}).has(kind) and (int(v[1]) > 0 or float(v[2]) > Time.get_unix_time_from_system()):
		return v
	return []


## Does this charm (its row's `charm`: "lucky_cat", "magpie", "fat_purse", "daruma"...) hang on the hero now?
static func charm_is(id: String) -> bool:
	var c := charm()
	return not c.is_empty() and str(Craft.MATS[c[0]].charm) == id


static func making() -> GDScript:
	return load("res://scripts/making.gd") as GDScript


## A fight with the game is over: the oil, the meal and the charm are a fight older.
static func oil_spend() -> void:
	if data.settings.has("meal") or data.settings.has("charm"):
		making().call(&"fight_over")
	var o := oil()
	if o.is_empty():
		return
	o[1] = int(o[1]) - 1
	if int(o[1]) <= 0:
		data.settings.erase("oil")
		captions.append("The oil on your blade has burned off.")


## What Slaying is worth: +1% a level to the garlic and to the blade xp of a kill (a hunt or a quest trains it).
static func slay_mult() -> float:
	return 1.0 + 0.01 * (skill("slaying") - 1)


## Can the hero use this item yet: its tier against Blade (weapons) or Guard (armour).
static func can_use(id: String) -> bool:
	var sk := Items.gate_skill(id)
	return Items.wieldable(id, skill(sk) if sk != "" else 1)


static func combat_level() -> int:
	var total := 0
	for sk in Craft.COMBAT:
		total += skill(sk)
	return maxi(int(round(float(total) / Craft.COMBAT.size())), 1)


static func total_level() -> int:
	var total := 0
	for sk in Craft.SKILLS:
		total += skill(sk)
	return total


## A notice that more than four captions have gone before is old news and is let go: the skills, the gear, the map and the scroll keep what
## it said. What a quest says or pays, and what is unlocked, always waits its turn.
static var _gone_before := {}  # a waiting line -> the captions shown since it came


static func _lasting(line: String) -> bool:
	return Quests._story_pending.has(line) or line == Story.CLEARED or line == Story.TRUTH or line.begins_with("Quest ") or line.contains(" unlocked. ") or line.ends_with(" can be wielded.") or line.ends_with(" can be worn.")


## Show consecutive gains from a fight together. Group only at display time
## so train() can still update a skill already waiting in the queue.
static func next_caption() -> String:
	var waited := {}
	for line: String in captions.duplicate():
		waited[line] = int(_gone_before.get(line, -1)) + 1
		if waited[line] > 4 and not _lasting(line):
			captions.erase(line)
	_gone_before = waited
	if captions.is_empty():
		return ""
	var first: String = captions.pop_front()
	# What is said in one scene is read together, as far as three rows of the box hold it.
	var scene: int = Quests._story_pending.get(first, 0)
	while scene > 0 and not captions.is_empty() and Quests._story_pending.get(captions[0], 0) == scene and first.length() + captions[0].length() < 158:
		first += "  " + captions.pop_front()
		Quests._story_pending[first] = scene
	Quests._shown = first
	if captions.is_empty() or not first.contains(" is now level "):
		return first
	var levels := PackedStringArray()
	for i in mini(3, captions.size() + 1):
		var line: String = first if i == 0 else captions[i - 1]
		var pair := line.trim_suffix(".").split(" is now level ", false, 1)
		if pair.size() != 2 or not pair[1].is_valid_int():
			break
		levels.append("%s %s" % [pair[0], pair[1]])
	if levels.size() < 2:
		return first
	for i in levels.size() - 1:
		captions.pop_front()
	return "Level up   •   " + "   •   ".join(levels)


static func train(id: String, amount: int) -> bool:
	if amount <= 0:
		return false
	amount = int(round(amount * Craft.XP_RATE))
	var before := skill(id)
	var old_combat := combat_level() if id in Craft.COMBAT else 0
	data.skills[id] = skill_xp(id) + amount
	xp_log.append("+%d %s" % [amount, Craft.SKILLS[id].name])
	var after := skill(id)
	if after > before:
		if old_combat and old_combat != combat_level():
			appearance_rev += 1
			var path = load("res://scripts/heir_lineage.gd")
			var step: int = path.rank_for(combat_level())
			if step > path.rank_for(old_combat):
				captions.append("%s unlocked. Open Gear to see your lineage." % path.NAMES[step])
		# Merge pending levels of this same skill. Unlocks and mark descriptions stay.
		var prefix := "%s is now level " % Craft.SKILLS[id].name
		var pending := captions.find_custom(func(line: String) -> bool: return line.begins_with(prefix))
		var update := "%s%d." % [prefix, after]
		if pending >= 0:
			captions[pending] = update
		else:
			captions.append(update)
		captions.append_array(Marks.passed(id, Craft.SKILLS[id].name, before, after))
		if id == "slaying":
			var bonus := "Kills pay %d%% more garlic and blade xp." % (after - 1)
			var old := captions.find_custom(func(line: String) -> bool: return line.begins_with("Kills pay ") and line.ends_with("% more garlic and blade xp."))
			if old == -1:
				captions.append(bonus)
			else:
				captions[old] = bonus
		var opened := Items.tier_opened(before, after, id) if id in ["blade", "guard"] else 0
		if opened > 0:
			captions.append("%s %d: tier %s %s." % [Craft.SKILLS[id].name, after, (Items.LADDER.names as Array)[opened - 1], "weapons can be wielded" if id == "blade" else "armour can be worn"])
		Sfx.ui("level_up")
		return true
	return false


static func mat(id: String) -> int:
	return int(data.mats.get(id, 0))


static func add_mat(id: String, n: int) -> void:
	data.mats[id] = maxi(mat(id) + n, 0)


static func eat_meal() -> int:
	for id in ["meal_cinder", "meal_pike", "meal_kipper", "meal_meat", "meal_trout"]:
		if mat(id) > 0:
			add_mat(id, -1)
			return int(int(Craft.MATS[id].meal) * (1.0 + mark("vitality", "meal")))
	return 0


static func is_slain(id: String) -> bool:
	return data.slain.has(id) or data.tower_slain.has(id)


## Three pieces of a set, counting the later sets that are `like` it (items.json `sets`), so a hero who changes one piece
## at a time for the next tier keeps the bonus.
static func set_bonus(set_id: String) -> bool:
	var n := 0
	var counts := set_counts()
	for id in counts:
		if id == set_id or str(Items.SETS[id].get("like", "")) == set_id:
			n += int(counts[id])
	return n >= 3


## A kill's reward. Its loot is rolled on the foe's table (loot.gd); with `ground` (a land fight, whose host lays the loot
## on the ground for the hero to pick up) it is handed back as `ground` and not yet in the bag, else it is granted here.
## `drops` lists the names either way, for the result screen.
static func on_win(bonus_gold: int, ground := false) -> Dictionary:
	var path = load("res://scripts/heir_lineage.gd")
	var before: int = path.trophies(data)
	encounter["as"] = foe_key(encounter)  # before the win moves the tower's floor on
	tally("foe", encounter["as"])
	var result := _apply_win(bonus_gold, ground)
	var earned: int = path.trophies(data) & ~before
	if earned:
		appearance_rev += 1
		for i in path.TROPHIES.size():
			if earned & (1 << i):
				captions.append("Hollow Assassin  •  %s earned" % path.TROPHIES[i][0])
	return result


static func _apply_win(bonus_gold: int, ground: bool) -> Dictionary:
	if encounter.get("kind", "") == "jamsheed":
		return (load("res://scripts/jamsheed.gd") as GDScript).call(&"reward", bonus_gold)
	if encounter.has("bout"):  # a boss painted by Old Sumi: no quest, flag or first-time drop hears of it
		return (load("res://scripts/bouts.gd") as GDScript).call(&"reward", bonus_gold, ground)
	var out := {"gold": 0, "cleared": false, "kind": "wild", "drops": [], "ground": []}
	if encounter.has("wild"):
		var f: Dictionary = Land.FOES.get(encounter.wild, Content.dict("foes", "quest").get(encounter.wild, {}))
		# Slaying is the hunter's trade: +1% garlic a level. A region made less booky pays +10% a BOOOKINESS level.
		var pay := (6 + int(encounter.get("level", f.get("level", 1))) * 3.3) * slay_mult() * (1.0 + 0.1 * int(Land.booky.get(encounter.get("biome", ""), 0)))
		out.gold = int(pay) + bonus_gold
		_loot(encounter.wild, out, ground)
		set_respawn(encounter.get("id", ""), 150000)
		Quests.on_kill(encounter.wild)
		var bkr: String = encounter.get("biome", "")
		if bkr != "":
			var bk: Array = data.bk.get(bkr, [0, 0])
			data.bk[bkr] = [int(bk[0]) + 1, int(bk[1])]
		if data.task.get("foe", "") == encounter.wild and int(data.task.have) < int(data.task.need):
			data.task.have = int(data.task.have) + 1
			if int(data.task.have) >= int(data.task.need):
				captions.append("Hunt complete. Return to the Tally Post.")
		data.gold += int(out.gold)
		data.kills += 1
		save()
		return out
	var kind: String = encounter.get("kind", "guardian")
	var id: String = encounter.get("id", "")
	var tier := int(data.floor)
	out.kind = kind
	out.gold = int(60 * tier * (1 + int(data.loop)) * {"lesser": 0.5, "elite": 1.0, "guardian": 1.6} [kind]) + bonus_gold
	_loot(Loot.tower_table(kind, tier), out, false)
	data.gold += int(out.gold)
	data.kills += 1
	if kind == "lesser":
		data.tower_slain.append(id)
	elif id != "" and not data.slain.has(id):
		data.slain.append(id)
	if kind == "guardian":
		if tier >= FLOORS:
			out.cleared = true
			data.cinders += 1
			data.loop += 1
			data.floor = 1
			data.unlocked = 1
			data.slain = []
			data.opened = []
			data.tower_slain = []
			spawn = "entrance"
			captions.append(Story.TRUTH if data.relics.size() >= FLOORS else Story.CLEARED)
		else:
			data.unlocked = maxi(int(data.unlocked), tier + 1)
			captions.append_array(["The way up is open."] if int(data.unlocked) == Quests.top_stair() else Quests.shut_says())
	data.best_floor = maxi(int(data.best_floor), int(data.unlocked) + FLOORS * int(data.loop))
	Quests.sync()
	save()
	return out


static func _loot(table: String, out: Dictionary, ground: bool) -> void:
	var l := Loot.roll_kill(table)
	out.gold += int(l.gold)
	if charm_is("fat_purse"):
		out.gold += int(out.gold * 0.25)
	for d: Dictionary in l.drops:
		out.drops.append(Loot.label(d))
		if ground:
			out.ground.append(d)
		else:
			Loot.grant(d)


static func on_lose() -> void:
	Quests.touch()
	if hall() != "":
		captions.append("You wake, sore but whole.")
		save()
		return
	if data.in_tower:
		captions.append(Story.heir_letter(int(data.bloodline)))
		data.bloodline += 1
		data.floor = 1
		data.tower_slain = []
		spawn = "entrance"
	else:
		captions.append("You wake by the hearth in Ballusbag, sore but whole.")
	data.in_tower = false
	data.ow_x = Land.START.x
	data.ow_z = Land.START.z
	save()


## The next of the blood takes up the sword with the last heir still inside the tower and not dead on the stair:
## crowned (duel.gd take_throne), or left holding the sluice (flood). The same turn of the line as a death in
## the tower (on_lose), without the letter: the ending's own captions are already waiting.
static func new_heir() -> void:
	Quests.touch()
	data.bloodline += 1
	data.floor = 1
	data.tower_slain = []
	spawn = "entrance"
	data.in_tower = false
	data.ow_x = Land.START.x
	data.ow_z = Land.START.z
	save()


## The dungeon halls (docs/DUNGEONS.md): everything they save, under one key that is absent until a hall is first entered
## (so a new save is what it was). dungeon_save.gd, loaded with a hall, says what is in it.
static func halls() -> Dictionary:
	if not (data.get("halls") is Dictionary):
		data["halls"] = {}
	return data.halls


## The hall the hero stands in, "" for none.
static func hall() -> String:
	var h: Variant = data.get("halls")
	return str(h.get("here", "")) if h is Dictionary else ""


## A test's `--hall=<id>` not acted on yet (descent.gd clears it).
static var hall_arg := true


## Whether the game goes to a hall now (asked by the land as it starts): the save says so, or, once, `--hall=<id>` does.
static func hall_boot() -> bool:
	return hall() != "" or (hall_arg and args_ask(["--hall="]))


## The halls' scripts, data and scene are a pack of their own (halls_<hash>.wasm). True once it is here; the desktop
## build's one pack always holds it.
static func halls_here() -> bool:
	return FileAccess.file_exists("res://data/dungeons.json")


static func home_scene() -> String:
	if hall_boot():
		return "res://scenes/hall.tscn" if halls_here() and not (hall_arg and args_ask(["--hall="])) else "res://scenes/descent.tscn"
	return "res://scenes/world.tscn" if data.in_tower else "res://scenes/overworld.tscn"


static func travel(to_tier: int, arrive_at: String) -> void:
	data.floor = clampi(to_tier, 1, FLOORS)
	data.tower_slain = []
	spawn = arrive_at
	captions.append(Story.inscription(int(data.floor), int(data.bloodline)))
	Story.read_inscription(int(data.floor), int(data.bloodline))
	save()

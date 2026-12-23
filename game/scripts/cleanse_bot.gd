extends RefCounted
## ---- BOOOKINESS test (tools/check.js scenario `cleanse`): `--autoplay=gather --cleanse-test`. A fresh save is
## WELL BOOKY everywhere; kills, hunts and quests raise a region's level (with a banner); a calmer region has a
## healed ground colour and calmer foes; at FUCKING CHILLINGGGGG foes never start a fight, but a FIGHT the player
## picks still starts one (that foe alone) and its kill still counts. Prints "CLEANSE <name> ok=.. k=v" and "CLEANSE done".

var bots
var ow


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("CLEANSE %s ok=%s %s" % [name, ok, kv])


## A test foe dist m in front of the hero, in Gibbet Wood by its tag; the land's own foes set far aside.
func _foe_test(level: int, dist: float) -> Dictionary:
	Land.booky["forest"] = level
	var o: Vector3 = ow.hero_pos
	var foe: Dictionary = bots._ar_foe(o + Vector3(dist, 0, 0))
	foe.biome = "forest"
	foe.wild = "bandit"
	foe.home = foe.pos
	var start: Vector3 = foe.pos
	ow.ents.append(foe)
	var keep: String = ow._bot
	ow._bot = "cleansetest"
	ow.duels.last_fight_t = -99.0
	for i in 60:
		bots._ar_step(1.0 / 60.0, Vector2.ZERO, true)
		if ow.duel != null:
			break
	var moved: float = (foe.pos as Vector3).distance_to(start)
	var out := {"foe": foe, "moved": moved, "near": ow.near == foe, "prompt": ow.interaction.prompt(), "keep": keep}
	return out


func _foe_done(t: Dictionary) -> void:
	ow.ents.erase(t.foe)
	if is_instance_valid(t.foe.node):
		(t.foe.node as Node).queue_free()
	ow._bot = t.keep


## Left alone, a calmed region slips a level when the player comes back, never below A BIT BOOKY; care wins it back; the
## points, the quests and an old save are untouched.
func _slips(bk) -> void:
	var home: String = ow._biome
	var long: float = bk._slip_s
	var quests := JSON.stringify(Run.data.quests)
	var bits := JSON.stringify(Run.data.bk)
	Run.data.erase("bk_slip")  # a save from before the rule
	ow._biome = "village"
	bk.refresh()
	Run.captions.clear()
	bk.refresh(false, long * 0.9)
	var early: bool = bk.slipping("forest")
	bk.refresh(false, long * 0.2)
	_say("slip_due", not early and bk.slipping("forest") and int(Land.booky.forest) == 3 and str(Run.captions).contains("booky again"), "level=%d captions=%s" % [int(Land.booky.forest), Run.captions])
	var c3 := Land.ground_color(-140, 0)
	ow._biome = "forest"
	Run.captions.clear()
	for i in 4:
		bk.refresh()
	_say("slip", int(Land.booky.forest) == 2 and not bk.slipping("forest") and "GIBBET WOOD: LESS BOOKY AGAIN" in Run.captions and Land.ground_color(-140, 0) != c3, "level=%d captions=%s" % [int(Land.booky.forest), Run.captions])
	for i in 4:  # and again and again: the floor holds
		ow._biome = "village"
		bk.refresh(false, long * 2.0)
		ow._biome = "forest"
		for k in 4:
			bk.refresh()
	_say("slip_floor", int(Land.booky.forest) == 1 and not bk.slipping("forest"), "level=%d row=%s" % [int(Land.booky.forest), Run.data.bk_slip.forest])
	_say("slip_safe", JSON.stringify(Run.data.quests) == quests and JSON.stringify(Run.data.bk) == bits, "quests and points as before")
	var kept: Array = JSON.parse_string(JSON.stringify(Run.data.bk_slip.forest))  # as a save gives it back
	Run.data.bk_slip.forest = kept
	Run.data.bk["forest"] = [205, 9]
	bk.refresh()
	var one := int(Land.booky.forest)
	Run.data.bk["forest"] = [205, 10]
	bk.refresh()
	_say("slip_won_back", one == 2 and int(Land.booky.forest) == 3, "after 5 foes=%d after a hunt=%d" % [one, int(Land.booky.forest)])
	ow._biome = home
	Run.captions.clear()


func run() -> void:
	Engine.time_scale = 1.0
	var bk = ow.booky
	# 1. A fresh save: WELL BOOKY everywhere, today's colours.
	Run.data.bk = {}
	for id in Quests.QUESTS:
		Run.data.quests.erase(id)
	bk.refresh(true)
	var lv: Dictionary = Land.booky
	var all0 := true
	for r in lv:
		all0 = all0 and int(lv[r]) == 0
	var p := Vector2(-140, 0)
	var c0 := Land.ground_color(p.x, p.y)
	_say("fresh", all0 and Land.biome(p.x, p.y) == "forest", "levels=%s" % [lv])
	# 2. Quests touch the regions of their steps.
	var qr: Array = bk.quest_regions(Quests.QUESTS.get("poach", {}))
	var qm: Array = bk.quest_regions(Quests.QUESTS.get("mire", {}))
	_say("quest_regions", "forest" in qr and "marsh" in qm, "poach=%s mire=%s" % [qr, qm])
	# 3. A wild kill counts for its region; a hunt handed in counts for its foe's region.
	Run.encounter = {"id": "cleanse_x", "wild": "bandit", "biome": "forest"}
	Run.on_win(0)
	var k1: Array = Run.data.bk.get("forest", [0, 0])
	Run.data.task = {"foe": "poacher", "need": 3, "have": 3, "gold": 1, "xp": 1}
	ow.interaction._task_talk()
	var k2: Array = Run.data.bk.get("forest", [0, 0])
	_say("credit", int(k1[0]) == 1 and int(k2[1]) == 1, "after_kill=%s after_hunt=%s" % [k1, k2])
	# 4. Points to levels, a banner on the rise, the ground heals.
	Run.data.bk["forest"] = [30, 1]  # 3 + 1 = 4 points: A BIT BOOKY
	Run.captions.clear()
	bk.refresh()
	var banner := "GIBBET WOOD: A BIT BOOKY" in Run.captions
	_say("level1", int(Land.booky.forest) == 1 and banner, "captions=%s" % [Run.captions])
	Run.data.bk["forest"] = [200, 9]  # kills cap at 3 points: 12 = FUCKING CHILLINGGGGG
	Run.captions.clear()
	bk.refresh()
	var c3 := Land.ground_color(p.x, p.y)
	_say("level3", int(Land.booky.forest) == 3 and "GIBBET WOOD: FUCKING CHILLINGGGGG" in Run.captions and c3 != c0 and c3.g > c0.g,
			"c0=%s c3=%s" % [c0.to_html(false), c3.to_html(false)])
	Run.data.bk["ruins"] = [200, 20]
	bk.refresh()
	_say("ruins_cap", int(Land.booky.ruins) == 2, "ruins=%d (story not ended)" % int(Land.booky.ruins))
	_slips(bk)
	# 5. Aggro: a WELL BOOKY foe comes for you, a FUCKING CHILLINGGGGG one does not, but FIGHT still works.
	var t0 := _foe_test(0, 10.0)
	_say("aggro0", t0.moved > 1.0, "moved=%.2f" % t0.moved)
	_foe_done(t0)
	var t3 := _foe_test(3, 2.0)  # inside touch range: still no fight
	var no_duel := ow.duel == null
	_say("aggro3", t3.moved < 0.05 and no_duel and t3.near and t3.prompt == "FIGHT", "moved=%.2f duel=%s near=%s prompt=%s" % [t3.moved, not no_duel, t3.near, t3.prompt])
	ow.interaction.interact()
	var fought := ow.duel != null
	var alone: bool = ow.duels._duel_ents.size() == 1
	_say("fight", fought and alone, "duel=%s foes=%d" % [fought, ow.duels._duel_ents.size()])
	print("CLEANSE done")

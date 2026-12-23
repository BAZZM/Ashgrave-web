extends RefCounted
## Test starts: a save made at a later point of the story, for playing the middle and the end of the game without the
## hours before them (docs/TEST_START.md). Asked for with `--start=act2|act3` (`?start=` on the page; TEST START on the
## desktop settings screen). Run keeps such a save apart from the player's own (Run._key, Run._path) and loads this
## script only then.
##
## A start is the story as the quests' own bookkeeping holds it (done quests, flags, relics, tower tiers), the skills
## a player has about then, and the gear the quests and the foes on the way have handed out. Nothing here is a cheat
## the game reads later: after the save is made the game plays on by its ordinary rules.

## level: the combat level (Blade a little over it, Guard a little under, as a sword-first player has them).
## side: the level of every gathering and making skill; smith: Smithing (it gates combining and the weapon ladder).
const STARTS := {
	"act2": {
		"name": "Act 2", "level": 25, "side": 12, "smith": 10,
		"gold": 600, "cinders": 0, "potions": 3, "tools": 1, "kills": 70,
		"equip": ["wardens_brand", "watchers_helm", "worn_plate", "heater", "throwing_knives"],
		"bag": ["rook_talons", "barrow_cleaver"],
		"mats": {"copper_ore": 12, "iron_ore": 6, "oak_log": 10, "pine_log": 6, "trout": 6, "marigold": 5, "bogroot": 3, "bone": 8, "hide": 4, "meal_trout": 3, "copper_nails": 4},
	},
	"act3": {
		"name": "Act 3", "level": 35, "side": 20, "smith": 16,
		"gold": 2000, "cinders": 3, "potions": 3, "tools": 2, "kills": 180,
		"equip": ["oathkeeper", "watchers_helm", "wardens_plate", "tower_shield", "oath_ring", "hunters_bow", "ward"],
		"bag": ["wardens_brand", "pyre_greatsword", "stormcleaver", "frostbite_pair", "choir_needles", "gravecutter", "duelists_hood", "duelists_leathers", "buckler", "ember_ring", "throwing_knives", "ember_bolt"],
		"mats": {"copper_ore": 20, "iron_ore": 16, "ember_ore": 6, "oak_log": 14, "pine_log": 10, "ash_log": 6, "pike": 6, "cinderfish": 3, "marigold": 6, "bogroot": 6, "ashbloom": 3, "bone": 14, "hide": 8, "meal_pike": 4, "tonic": 2, "arrow": 20, "iron_rivets": 4, "copper_nails": 6},
	},
	# A small timber camp with goods in its vault, for raids on it (raid.gd). Story and skills are Act 2's.
	"raid": {
		"name": "A raid on your camp", "level": 25, "side": 12, "smith": 10,
		"gold": 600, "cinders": 0, "potions": 3, "tools": 1, "kills": 70,
		"equip": ["wardens_brand", "watchers_helm", "worn_plate", "heater", "hunters_bow"],
		"bag": ["rook_talons", "barrow_cleaver", "throwing_knives"],
		"mats": {"copper_ore": 30, "iron_ore": 6, "oak_log": 40, "pine_log": 6, "trout": 6, "marigold": 5, "bone": 8, "hide": 4, "copper_nails": 4},
	},
	# The shared war (war_online.gd, a server's rules): no clan yet, and enough timber for a first wall. Skills and gear are the raid's.
	"war": {
		"name": "Clan war with friends", "level": 25, "side": 12, "smith": 10,
		"gold": 600, "cinders": 0, "potions": 3, "tools": 1, "kills": 70,
		"equip": ["wardens_brand", "watchers_helm", "worn_plate", "heater", "hunters_bow"],
		"bag": ["rook_talons", "barrow_cleaver", "throwing_knives"],
		"mats": {"copper_ore": 30, "iron_ore": 6, "oak_log": 60, "pine_log": 6, "trout": 6, "hide": 4},
	},
}
## The raid start's land: free ground the clan check found, south of Ballusbag's gate road.
const OUTER := [[3, 2], [3, 3]]
const CAMP := {"square": [3, 1], "gate": 0, "vault_at": [74, 33]}
## Act 1 as the kind road ends it (the quest bot's own seed, overworld_bot.gd q2_seed).
const ACT1 := ["forge", "line", "poach", "mire", "oath", "a1_thirty_first", "a1_bone", "a1_tam", "a1_struck", "a1_diggers", "a1_hand", "a1_stair"]
const ACT1_FLAGS := {"oath": "keep", "poach": "tally", "a1_hand": "ask", "a1_stair": "all", "act": "2"}
## Act 2 done with the first set of choices the Act 3 bot plays (overworld_bot.gd Q3_PICKS[0]).
const ACT2_FLAGS := {"a2_ending": "tell", "a2_letter": "read", "side_hexer": "tell", "cast_glowy": "tell", "cast_bells": "light", "cast_beds": "mine", "cast_hush": "vale", "sluice_key": "1"}


static func valid(id: String) -> bool:
	return STARTS.has(id)


static func title(id: String) -> String:
	return str(STARTS[id].name) if STARTS.has(id) else ""


## Fill Run.data (a new game's defaults, set by the caller) with the start `id`. `level` > 0 replaces its combat level.
static func fill(id: String, level := 0) -> void:
	var st: Dictionary = STARTS[id]
	var d: Dictionary = Run.data
	var lv := level if level > 0 else int(st.level)
	d.tutorial_done = true
	d.skills_seeded = true
	d.gesture_hint = true
	for sk in Craft.SKILLS:
		d.skills[sk] = Craft.xp_for(int(st.side))
	d.skills["smithing"] = Craft.xp_for(int(st.smith))
	for sk in ["archery", "sorcery", "slaying"]:
		d.skills[sk] = Craft.xp_for(maxi(lv / 3, 1))
	d.skills["agility"] = Craft.xp_for(maxi(lv * 2 / 3, 1))
	d.skills["blade"] = Craft.xp_for(clampi(lv + 3, 1, Craft.MAX_LEVEL))
	d.skills["guard"] = Craft.xp_for(clampi(lv - 3, 1, Craft.MAX_LEVEL))
	d.skills["vitality"] = Craft.xp_for(clampi(lv, 1, Craft.MAX_LEVEL))
	d.gold = int(st.gold)
	d.cinders = int(st.cinders)
	d.potions = int(st.potions)
	d.kills = int(st.kills)
	d.tools = {"axe": int(st.tools), "pick": int(st.tools)}
	for m in st.mats:
		if Craft.MATS.has(m):
			d.mats[m] = int(st.mats[m])
	for item in (st.bag as Array) + (st.equip as Array):
		if Items.exists(item) and not d.inventory.has(item):
			d.inventory.append(item)
	# Worn only when the skills allow it: a low --start-level keeps the gear in the bag, as the game would.
	for item in st.equip:
		if Items.exists(item) and Run.can_use(item):
			d.equipped[Items.slot_of(item)] = item
	# The story so far.
	d.quests = {}
	d.flags = ACT1_FLAGS.duplicate()
	var done: Array = ACT1.duplicate()
	d.relics = [1]
	d.unlocked = 2
	if id == "act3":
		for q in Quests.ids():
			if q.begins_with("a2_") or q.begins_with("side_") or q.begins_with("cast_"):
				done.append(q)
		for k in ACT2_FLAGS:
			d.flags[k] = ACT2_FLAGS[k]
		d.relics = [1, 2, 3, 4]
		d.unlocked = 5
	d.best_floor = d.unlocked
	if id == "raid":
		_camp(d)
	for q in done:
		if Quests.QUESTS.has(q):
			d.quests[q] = {"step": 0, "count": 0, "done": true}
	# Lore (Story.backfill_lore) and the places known for travel (overworld_travel.gd _infer) follow from these.
	Quests.touch()


## The clan, its timber walls and its vault, by the clan's own rules (clan.gd).
static func _camp(d: Dictionary) -> void:
	var Clan: GDScript = load("res://scripts/clan.gd")
	d.pid = "%08x" % (randi() & 2147483647)
	d.pname = "Wanderer-%s" % String(d.pid).right(3)
	d.clan = {}
	Clan.act(d.clan, {"do": "found", "by": d.pid, "by_name": d.pname, "name": "Night Herons", "mask": "crow", "cord": "vermilion"}.merged(CAMP), int(Time.get_unix_time_from_system()))
	var ring: Array = Clan.edge(d.clan)
	d.clan.vault.items = {"oak_log": 200}
	Clan.act(d.clan, {"do": "raise", "by": d.pid, "keys": ring, "to": 1}, 0)
	for k in ring:
		Clan.act(d.clan, {"do": "work", "by": d.pid, "key": k, "n": 9999}, 0)
	for q in OUTER:
		Clan.act(d.clan, {"do": "claim", "by": d.pid, "square": q}, 0)
	d.clan.gun = [7300, 2700]  # a cannon of their own, to raid the rival's camp with
	d.clan.vault.items = {"oak_log": 90, "copper_ore": 60, "iron_ore": 24, "hide": 18, "trout": 12}
	d.ow_x = 66.0
	d.ow_z = 27.0

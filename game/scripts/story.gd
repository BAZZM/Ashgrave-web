class_name Story
extends RefCounted

## The story tables of the quest files (game/data/quests_*.json, read through Content): each holds `lore`,
## `barks` and `idle` beside its quests. Act 3's file (quests_act3.json) may not be there: it is read where it
## is used, through Quests.opt, and adds `endings` (see ENDINGS).
static var Act1: Dictionary = Content.file("quests_act1")
static var Act2: Dictionary = Content.file("quests_act2")
static var Side: Dictionary = Content.file("quests_side")
static var Cast: Dictionary = Content.file("quests_cast")
static var Toff: Dictionary = Content.file("quests_toff")
static var Strid: Dictionary = Content.file("quests_strid")
static var Salt: Dictionary = Content.file("quests_salt")
static var Brim: Dictionary = Content.file("quests_brim")
static var Cove: Dictionary = Content.file("quests_cove")
static var Edge: Dictionary = Content.file("quests_edge")
static var Nab: Dictionary = Content.file("quests_nab")

const INSCRIPTIONS := {
	1: ["Here the oath was first spoken. Here it is still owed.", "Ash keeps what fire forgets.", "Your father's name is on this gate. So is his father's."],
	2: ["The cisterns were dug to drown the pyre. They failed.", "Still water remembers every face that looked into it."],
	3: ["Every blade that fell in this tower was reforged here.", "The Foundry does not ask whose steel it melts."],
	4: ["The rooks left when the Regent stopped sleeping.", "From here you can see how far your line has climbed, and no farther."],
	5: ["The fire is not his. He only tends it.", "Put it out, and learn what it was keeping warm."],
}

const BARKS := {
	"The Cinder Warden": {"intro": "Another of the blood. Turn back, child.", "again": "You again, in a new face.", "enrage": "I held this stair before your line had a name!", "death": "He will be glad of you. That is the horror of it."},
	"Ashbound Duelist": {"intro": "Show me what they taught you.", "again": "Your grandmother was faster.", "enrage": "Good. Now I am awake.", "death": "Ask him... why the oath has no ending."},
	"Gravemaul": {"intro": "SMALL.", "again": "SMALL. AGAIN.", "enrage": "BREAK.", "death": "...small things... keep coming..."},
	"Keeper of the Grave Gate": {"intro": "I buried every heir who reached me. I kept their swords.", "again": "I know that sword. I buried its last owner.", "enrage": "None have passed!", "death": "Then pass. And forgive us."},
	"The Hollow Regent": {"intro": "You have my eyes. They all do.", "again": "Come. Feed the fire again.", "enrage": "I swore the first oath! I AM the oath!", "death": "It will need a keeper. It always needs a keeper."},
}

const HEIR_LETTERS := [
	"To my heir: the stair is steep, but our cause is just. Finish it.",
	"To my heir: I got further than my mother. Get further than me.",
	"To my heir: the guardians know our name. Ask yourself why.",
	"To my heir: I saw his face under the helm. I will not write what I saw.",
	"To my heir: do not swear the oath as I did. Read it first.",
	"To my heir: if you can stop climbing, stop. I could not.",
]

const RELICS := {
	1: {"name": "The First Vow", "text": "A cracked tablet. The oath is carved in one hand; every heir's name beneath it is carved in the same hand."},
	2: {"name": "Drowned Crown", "text": "A plain iron circlet, child-sized. The Regent was crowned before he could lift a sword."},
	3: {"name": "Unfinished Blade", "text": "A sword left in the forge for an age. The maker's mark is your family's."},
	4: {"name": "Rook's Letter", "text": "'Brother, the fire only burns while one of us tends it. I will go up. Send no one after me.'"},
	5: {"name": "The Pyre Ember", "text": "It is warm, and it knows your name. The Regent was the first of your line. The oath keeps him alive, and you keep the oath."},
}

## The endings of the last duel (duel.gd: spare, take_throne, flood, _finish), keyed by ending; the flood has one
## per hand on the sluice. `say` is the line over the duel as it ends; `after` the captions left for the walk out
## (for `throne` and `flood_self` it is the next heir who reads them, waking by the hearth).
## TODO(W): the writing lane's text goes here, or, with no code change, in quests_act3.json as a table `endings`
## of the same shape ({"flood_self": {"say": "...", "after": ["...", "..."]}}; each value may be an `if` variant
## as quest lines are). An ending named there replaces the one here whole. `finish` is empty on purpose: the
## Regent's death bark and the tower's CLEARED or TRUTH caption already speak for it.
## (A static var, not a constant: pin-content holds this script's constants, and this text will change.)
static var ENDINGS := {
	"finish": {"say": "", "after": []},
	"spare": {"say": "...Then it ends with me. Go down, child. Leave the door open.",
		"after": ["You lowered the sword. The pyre guttered and went dark. For the first time, no one of your blood was owed to it."]},
	"throne": {"say": "Long may you burn.",
		"after": ["You took the crown from his head and the fire leaned toward you. Someone of your blood will climb to end you, in time.",
			"TODO(W) throne: the next heir wakes by the hearth."]},
	"flood_maren": {"say": "TODO(W) flood, Maren's hand: the Regent as the water comes.",
		"after": ["TODO(W) flood, Maren's hand: the sluice opens, the pyre drowns, Maren does not come down."]},
	"flood_self": {"say": "TODO(W) flood, the heir's hand: the Regent as the water comes.",
		"after": ["TODO(W) flood, the heir's hand: the sluice opens, the pyre drowns, the heir stays at the wheel.",
			"TODO(W) flood, the heir's hand: the next heir wakes by a cold hearth."]},
}

const CLEARED := "The tower falls silent. Then, far below, a gate opens for the next of your blood."
const TRUTH := "You hold all five relics. The fire was never his to keep. Next time, you may stay your hand."


static func inscription(tier: int, bloodline: int) -> String:
	var pool: Array = INSCRIPTIONS.get(tier, [""])
	return pool[(bloodline - 1) % pool.size()]


## An ending's lines as {"say": String, "after": Array of String}; an unknown key gives empty ones.
static func ending(key: String) -> Dictionary:
	var e: Dictionary = Quests.opt(Quests.ACT3, "endings").get(key, ENDINGS.get(key, {}))
	var say := Quests.lines(e.get("say", ""))
	return {"say": say[0] if not say.is_empty() else "", "after": Quests.lines(e.get("after", []))}


## A foe's line for a moment of its duel: intro (again, once met), enrage, death, and spare for a foe that can
## be spared (duel.gd _spare_foe). Keyed by display name.
static func bark(enemy_name: String, moment: String, met_before := false) -> String:
	# Jamsheed on the tower road (a3_ledger) has his own lines, kept under the foe key.
	if enemy_name == "Jamsheed" and str(Run.encounter.get("wild", "")) == "jamsheed_last":
		enemy_name = "jamsheed_last"
	var b: Dictionary = BARKS.get(enemy_name, Act1.barks.get(enemy_name, Act2.barks.get(enemy_name, Toff.barks.get(enemy_name, Strid.barks.get(enemy_name, Salt.barks.get(enemy_name, Brim.barks.get(enemy_name, Cove.barks.get(enemy_name, Edge.barks.get(enemy_name, Nab.barks.get(enemy_name, Quests.opt(Quests.ACT3, "barks").get(enemy_name, {})))))))))))
	if b.is_empty():
		# The roaming bosses keep their lines with them (foes.json `roaming`, jamsheed.gd), and a quest foe may.
		for t: String in ["roaming", "quest"]:
			var rows := Content.dict("foes", t)
			for id in rows:
				if b.is_empty() and rows[id].get("name", "") == enemy_name:
					b = rows[id].get("barks", {})
	if moment == "intro" and met_before and b.has("again"):
		return b.again
	var v: Variant = b.get(moment, "")
	if v is Array:
		return v[randi() % v.size()] if not v.is_empty() else ""
	return v


## Lore found so far is kept in Run.data.lore (ids). "insc<tier>_<n>" is a tower inscription, "relic<n>" a
## relic; anything else is a key of the LORE tables of Act 1, Act 2 or the side quests. Returns true if it was new.
static func found(id: String) -> bool:
	if Run.data.lore.has(id):
		return false
	Run.data.lore.append(id)
	Quests.touch()
	return true


static func lore_entry(id: String) -> Dictionary:
	if id.begins_with("insc"):
		var p := id.substr(4).split("_")
		var t := int(p[0])
		var pool: Array = INSCRIPTIONS.get(t, [""])
		var n := int(p[1]) if p.size() > 1 else 0
		return {"name": "Inscription: %s" % Tiers.THEMES.get(t, {}).get("name", "the tower"), "text": pool[n % pool.size()]}
	if id.begins_with("relic"):
		return RELICS.get(int(id.substr(5)), {"name": id, "text": ""})
	for src in [Act1.lore, Act2.lore, Quests.opt(Quests.ACT3, "lore"), Side.lore, Cast.lore, Toff.lore, Strid.lore, Salt.lore, Brim.lore, Cove.lore, Edge.lore, Nab.lore, Quests.opt(Quests.ROAD, "lore"), Quests.opt(Quests.NEIL, "lore")]:
		if src.has(id):
			return src[id]
	return {"name": id, "text": ""}


## Rebuild lore that a save made without the key (an older build) should have: held relics, and the lore of
## finished quests. Only ever adds.
static func backfill_lore() -> void:
	for r in Run.data.relics:
		if RELICS.has(int(r)):
			found("relic%d" % int(r))
	for id in Quests.QUESTS:
		if Quests.state(id).get("done", false):
			for lid in Quests.QUESTS[id].get("reward", {}).get("lore", []):
				found(lid)


## Record a tower inscription as read.
static func read_inscription(tier: int, bloodline: int) -> void:
	var n: int = INSCRIPTIONS.get(tier, [""]).size()
	found("insc%d_%d" % [tier, (bloodline - 1) % n])


static func heir_letter(bloodline: int) -> String:
	return HEIR_LETTERS[mini(bloodline - 1, HEIR_LETTERS.size() - 1)]

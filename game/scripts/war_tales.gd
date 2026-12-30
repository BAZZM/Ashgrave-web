extends RefCounted
## Who the game's own clans are, and a player's war name in the story's raids. Each band has a leader, people with names
## and things they say as a raid goes (on your camp, and in theirs: the keys past `seen`). raid.gd tells `heard` of every
## event; this says a line now and then, counts the hero's deeds toward a war name (war_fame.gd; save key `war_name`:
## {n: renown, home: goods got home}) and, when a band has lost its camp, brings the next one in its place (`next`).
## In the east's pack (tools/build.py EAST_FILES): the core pack has no room, and a raid without it is only quieter.
const Fame := preload("res://scripts/war_fame.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Clan := preload("res://scripts/clan.gd")

## `arms`: what a band's people carry, in the order of war_rules.gd RAID.kits and about as hard-hitting as the weapon there
## (longsword, brand, longsword with a bow, greatsword, ...): a look and a way of moving more than a difference in strength.
## Seconds between two lines, and the chance that an event gets one.
const EVERY := 7.0
const CHANCE := 0.7

const BANDS := {
	"Ashen Kite": {"arms": ["iron_longsword", "heron_blade", "iron_longsword", "weir_breaker", "watch_glaive", "iron_longsword", "wardens_brand"],
		"mask": "fox", "cord": "indigo", "leader": "Auntie Kestrel", "about": "Auditors. A raid is an inspection, and everything taken is itemised.",
		"folk": ["Clerk Hollow Reed", "Two Knots", "Under-Clerk Wren", "Old Bell", "Ash Heron (trainee)"],
		"begun": ["Good evening. This is an audit.", "Auntie Kestrel sends her regards, and a cannon.", "We did write. Three times."],
		"gun": ["Please stand clear of the wall. This is your formal notice.", "Loading. Form nine, in triplicate."],
		"wall": ["That wall was not up to code.", "Noted: one wall, deficient."],
		"vault": ["Receipts will be issued.", "Nobody touch anything until it is on the list. Then touch all of it."],
		"robbed": ["Itemised. Signed. Dispute it at the next raid.", "That is going in the ledger under 'yours, formerly'."],
		"banner": ["The banner is held as surety.", "Sign here to say we took it. No? We will sign for you."],
		"spiked": ["That cannon was on LOAN.", "Auntie counted that cannon this morning. She will count it again tonight."],
		"down": ["Filing this under 'hostile reception'.", "I had a pension."],
		"leaving": ["Same time next quarter.", "Your copy of the paperwork is on the gate."],
		"seen": ["Do you have an appointment?", "Visiting hours are over. They were never on."],
		"awall": ["We have only just had that painted.", "That is criminal damage. We would know."],
		"took": ["That is not how a refund works.", "Put that back. It is itemised."],
		"fallen": ["The office is closed until further notice.", "Auntie will hear of this. She hears of everything."]},
	"Salt Moths": {"arms": ["moth_sickles", "long_snuffer", "reed_cutters", "long_lamp", "moth_sickles", "reed_cutters", "long_snuffer"],
		"mask": "reed", "cord": "brass", "leader": "Dry Bob", "about": "They cannot pass a lantern. They salt everything, for luck, and it has not worked yet.",
		"folk": ["Dusty Meg", "Lamp-Eyed Tam", "Little Flutter", "Brine", "Bob's Cousin"],
		"begun": ["Is that a lantern? Lads. LADS. A lantern.", "Dry Bob says be quiet about it. DRY BOB SAYS BE QUIET ABOUT IT.", "Salt the path. Salt the cannon. Salt Tam."],
		"gun": ["Salt the fuse.", "Aim at the dark bit. No, the other dark bit."],
		"wall": ["It's open! Mind the dust on your wings.", "There's light coming through. Go, go, go."],
		"vault": ["Ooh. Not as shiny as a lamp. Still.", "Fill your sleeves. Leave the candles. No. Take the candles."],
		"robbed": ["Got it. Is it a lamp? It is not a lamp. Got it anyway.", "Heavy. Good heavy."],
		"banner": ["We'll hang it by the big lamp at home.", "It flaps. I like that it flaps."],
		"spiked": ["He's spiked it. Bob loved that cannon like a cousin.", "Who salted the touch-hole? Was it me? It was me."],
		"down": ["Tell my mother I was near a very nice light.", "Too bright. Worth it."],
		"leaving": ["Home before sun-up, or Dry Bob does the singing.", "Everyone hold hands. Nobody look at their torches."],
		"seen": ["Who's there? If you're a lantern, come in.", "Something moved. Was it glowing? It wasn't glowing. Get it."],
		"awall": ["That's our wall! We'd only salted half of it.", "Hole in the wall. Draught'll have the lamps out."],
		"took": ["They're in the vault! Guard the lamp. THEN the vault.", "Oi. We stole that fair and square."],
		"fallen": ["Banner's gone. Lamp's fine. Could be worse.", "Pack the salt. We're moving."]},
	"The Quiet Kettle": {"arms": ["pruning_pole", "bell_staff", "watch_glaive", "bearers_pole", "taper_staff", "charm_staff", "pruning_pole"],
		"mask": "helm", "cord": "pine", "leader": "Brother Simmer", "about": "An order sworn to silence and to tea. They raid for firewood, and whisper while they do it.",
		"folk": ["Brother Steep", "Sister Second Cup", "Novice Dregs", "Brother Lid", "Sister Scald"],
		"begun": ["(whispering) We come in peace. And for your firewood.", "(whispering) The kettle has been cold for nine days. You understand.", "(whispering) Shh."],
		"gun": ["(whispering) Fire the quiet cannon.", "(whispering) Cover your ears. Then cover mine."],
		"wall": ["(whispering) Sorry about the wall.", "(very quietly) Hooray."],
		"vault": ["(whispering) Logs first. Then anything that would look nice near a kettle.", "(whispering) Is there milk? There is never milk."],
		"robbed": ["(whispering) This will boil for a week.", "(whispering) Bless you for this. Truly."],
		"banner": ["(whispering) It will make a lovely tea towel.", "(whispering) Fold it. We are not animals."],
		"spiked": ["(shouting) OH, COME ON. (whispering) Forgive me, brothers.", "(whispering) The cannon is at peace now."],
		"down": ["(whispering) Ow.", "(whispering) Leave me. Save the leaves."],
		"leaving": ["(whispering) Thank you for having us.", "(whispering) You should come for tea. Bring wood."],
		"seen": ["(whispering) Intruder. Somebody ring the small bell. Softly.", "(whispering) Have you come about the milk?"],
		"awall": ["(whispering) That was a load-bearing silence.", "(a sharp breath in)"],
		"took": ["(whispering) Not the good pot. NOT the good pot.", "(whispering) Thief. No offence."],
		"fallen": ["(whispering) The kettle goes with us. All else is cloth.", "(a long sigh, in unison)"]},
	"Crow's Wedding": {"arms": ["hay_reaper", "hook_and_chain", "eel_line", "crow_moon", "censer_chain", "hook_and_chain", "hay_reaper"],
		"mask": "crow", "cord": "paper", "leader": "the Bride", "about": "A wedding party in its eleventh year. Nobody has found the groom. The presents are collected regardless.",
		"folk": ["Best Man Ketch", "The Mother of the Bride", "Uncle Rook", "Flower Girl (aged forty)", "The Second Cousin"],
		"begun": ["You never sent a present. We have come to help you choose.", "The Bride thanks you for coming to us. We know you did not.", "Places, everyone. Eleventh time lucky."],
		"gun": ["A salute for the happy couple!", "Uncle Rook, not while you're holding the cake."],
		"wall": ["The doors are open. How welcoming.", "Lovely venue. Shame about the wall."],
		"vault": ["The gift table is through here.", "One each. The Mother of the Bride gets four."],
		"robbed": ["She'll love it. She'll return it. She'll love it.", "No card? We'll say it's from all of you."],
		"banner": ["Something borrowed.", "It will go with the tablecloths."],
		"spiked": ["That was the wedding cannon! It's HIRED.", "Somebody tell the Bride. Not me. Somebody."],
		"down": ["Save me a slice.", "I only came for the dancing."],
		"leaving": ["Thank you for the gifts. The speeches are on the way out.", "Do come to the next one."],
		"seen": ["Bride's side or groom's? Wrong answer either way.", "You're not on the list. Nobody is. There's no list."],
		"awall": ["The marquee! Eleven years that's stood.", "Somebody will be paying for that out of the honeymoon."],
		"took": ["Those are the PRESENTS.", "Check the gift table. Check it again."],
		"fallen": ["The wedding is postponed. Again.", "Keep the bouquet dry. We go on."]},
}

## What a raid's events are called here.
const KEYS := {"raid_begun": "begun", "raid_gun_set": "gun", "raid_vault": "vault", "raid_robbed": "robbed", "raid_spiked": "spiked", "raid_leaving": "leaving",
	"camp_seen": "seen", "camp_took": "took", "camp_fallen": "fallen"}


static func band(_raid: Object) -> Dictionary:
	return BANDS.get(String((Run.data.get("rival", {}) as Dictionary).get("name", "")), BANDS["Ashen Kite"])


## The band after `name`: who settles next once that one has lost its camp.
static func next(name: String) -> String:
	var all: Array = BANDS.keys()
	return all[(all.find(name) + 1) % all.size()]


## The hero's war name in the story, "" while they have none.
static func title() -> String:
	var r := Fame.rank(int((Run.data.get("war_name", {}) as Dictionary).get("n", 0)))
	return Fame.title(r) if r > 0 else ""


## raid.gd heard `e`. Names the band's people the first time, says a line, and counts the hero's deed if it was one.
static func heard(raid: Object, e: Dictionary) -> void:
	_deed(raid, e)
	var b := band(raid)
	var rules: Object = raid.rules
	if rules == null:
		return
	if not rules.has_meta(&"named"):
		rules.set_meta(&"named", true)
		for id: String in rules.crew:
			if rules.sim.players.has(id):
				rules.sim.players[id].name = b.folk[int(rules.crew[id].i) % b.folk.size()]
				var w: String = b.arms[int(rules.crew[id].i) % b.arms.size()]
				if rules.sim.gear.has(w):  # one this build does not have yet leaves them what they came with
					rules.sim.players[id].w = w
					rules.crew[id].w = w
		raid.said = title()
		if not raid.has_meta(&"met"):
			raid.set_meta(&"met", true)
			Run.captions.append("%s, led by %s. %s" % [(Run.data.get("rival", {}) as Dictionary).get("name", "Ashen Kite"), b.leader, b.about])
	var key := String(KEYS.get(e.e, ""))
	match e.e:
		"raid_wall":
			key = ("awall" if raid.away else "wall") if e.down else ""
		"raid_banner":
			key = "" if raid.away else "banner"
		"downed":
			key = "down" if rules.crew.has(e.p) else ""
	var now := Time.get_ticks_msec() * 0.001
	if key != "" and b.has(key) and now - float(raid.get_meta(&"spoke", -99.0)) > EVERY and (key in ["begun", "fallen", "seen"] or randf() < CHANCE):
		raid.set_meta(&"spoke", now)
		var who := String(e.get("p", ""))
		if not rules.crew.has(who):
			var live: Array = rules.crew.keys().filter(func(id): return rules.sim.players.has(id) and int(rules.sim.players[id].hp) > 0)
			who = live.pick_random() if not live.is_empty() else ""
		var lines: Array = b[key]
		Run.captions.append("%s: %s" % [rules.sim.players[who].name if who != "" and rules.sim.players.has(who) else b.leader, lines.pick_random()])


static func _deed(raid: Object, e: Dictionary) -> void:
	var deed := ""
	var n := 1
	match e.e:
		"downed":
			if e.get("by", "") == "me" and e.p != "me":
				deed = "down"
		"raid_spiked":
			if e.get("p", "") == "me":
				deed = "spike"
		"raid_wall":
			if raid.away and e.down:
				deed = "wall"
		"camp_fallen":
			deed = "banner"
		"raid_fallen":
			deed = "fallen"
		"home":
			deed = "home"
			n = int(e.n)
	if deed == "" or n <= 0:
		return
	if not (Run.data.get("war_name") is Dictionary):
		Run.data["war_name"] = {"n": 0, "home": 0}
	var w: Dictionary = Run.data.war_name
	var was := Fame.rank(int(w.n))
	if deed == "fallen":
		w.n = Fame.fallen(int(w.n))
	else:
		w.n = int(w.n) + Fame.worth(deed, n, int(w.home))
		if deed == "home":
			w.home = int(w.home) + n
	var r := Fame.rank(int(w.n))
	raid.said = title()
	if r > was:
		raid._alarm("YOU ARE NOW %s" % Fame.title(r).to_upper(), "A war name is earned by raiding and lost with your banner. It makes nobody stronger.")
	elif r < was:
		Run.captions.append("Your banner is gone, and some of your name with it: %s." % Fame.title(r))
	var fin := "war_forged" if r >= int(Rules.FAME.finish) else ""
	if String(Run.data.settings.get("finish", "")) != fin:
		Run.data.settings["finish"] = fin
		raid.ow.refresh_hero()
		if fin != "":
			Run.captions.append("Your name is known: tier IV and V armour you wear is war-forged, red lacquer and brass.")


## What raid.gd asks for in words. {e: "say", band, key}: a line of that band's for a raid in the shared war, "" if it has
## none. {e: "moved"}: the band that lost its camp is gone for good; another, with nothing yet, will settle in its place
## (`t`: the clan's clock).
static func told(e: Dictionary, t: int) -> String:
	if e.e == "say":
		var b: Dictionary = BANDS.get(e.band, {})
		var key := String({"gun_set": "gun"}.get(e.key, e.key))
		return "%s: %s" % [(b.folk as Array).pick_random(), (b[key] as Array).pick_random()] if b.has(key) else ""
	var name := next(String(Run.data.rival.name))
	if name == String(Run.data.get("rival2", {}).get("name", "")):  # that one is about already (feud.gd)
		name = next(name)
	var b: Dictionary = Clan.band(name, BANDS[name].mask, BANDS[name].cord, t)
	b.members.band.power = 0
	Run.data.rival = b
	return "They have gone for good. Word is %s are on the road, led by %s. %s" % [name, BANDS[name].leader, BANDS[name].about]

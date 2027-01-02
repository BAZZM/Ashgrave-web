extends Node

const Tune := preload("res://scripts/combat_tune.gd")
const Kit := preload("res://scripts/overworld_kit.gd")

const PROMPTS := {"smith": "TRADE", "store": "SELL", "task": "TALK", "brazier": "REST", "tower": "ENTER",
	"stones": "CROSS", "chest": "OPEN", "npc": "TALK", "spot": "LOOK", "beast": "SHOOT", "foe": "FIGHT", "qfoe": "FIGHT", "clan_vault": "OPEN", "clan_banner": "CLAN", "hall": "ENTER", "board": "READ", "elflamp": "LIGHT", "survey": "READ", "survey_x": "DIG"}

## How fast a foe that has seen the hero comes, units per second: faster than the hero's walk (5.5), slower than the run (9.5),
## so a stroll is caught and a run gets away. Each BOOOKINESS level takes CHASE_CALM off.
const CHASE := 6.5
const CHASE_CALM := 0.5
const TALK := 4.4  # metres
## How far above or below the hero a thing may be and still be used.
const REACH_UP := 2.0

var ow: Overworld
var _reached := ""
var _finds: GDScript
## What a quest foe in reach takes the prompt from.
const YIELDS := ["npc", "brazier", "smith", "station", "spot", "board", "survey"]
var _wide_t := 0.0
## [foe, fall] of a drop attack whose fight begins once the mover's frame is over: begun inside it, the mover then put the hero
## back at the land's coordinates in the duel's frame, far out of the camera's sight.
var _drop: Array = []


func _init(owner_world: Overworld) -> void:
	ow = owner_world


func _check_surroundings(delta: float) -> void:
	if not _drop.is_empty():
		var on: Dictionary = _drop[0]
		var fell: float = _drop[1]
		_drop = []
		if ow.duel == null and is_instance_valid(on.node):
			ow.duels._start_duel(on, fell)
			return
	if ow.bots != null and ow.bots.agreal_hold():
		return
	# A wild patrol can reach the bell while the player is reading HERD, before the trial
	# owns the racing flag. Use the live prompt, never a second copy of the field bounds.
	var at_bell: bool = ow.near.get("id", "") == "flock_bell"
	var racing: bool = ow.get_meta("racing", false)
	ow.near = {}
	var best := 3.0
	var under := ""  # the spot a quest foe has the prompt of: the hero is there all the same, for a quest that sends them
	var calm_foe := {}
	var calm_d := 3.0
	var foe_close := false
	var now := Time.get_ticks_msec()
	var camped: bool = ow.clan != null and ow.clan.home(ow.hero_pos)
	# Howarth Edge: the hounds of the mist will not come for a hero who stands in lantern light (Land.edge_lit). `hid`: the walking mist (play_weather.gd).
	var lamplit: bool = ow.hero_pos.z > Land.Z_MAX and ow.hero_pos.x > Land.EAST_X and Land.edge_lit(Vector2(ow.hero_pos.x, ow.hero_pos.z), Run.data.get("edge_lamps", [])) or ow.elflamps != null and ow.elflamps.safe(ow.hero_pos) or ow.harry != null and ow.harry.hidden() or ow.has_meta("hid")
	# Coming down from a height that makes a drop attack: the last metre does not start the fight, the landing does (drop_attack).
	var plunge: bool = ow.mover._air and ow.mover._vy < 0.0 and ow.mover._from_y - ow.walk_y(ow.hero_pos.x, ow.hero_pos.z) >= float(Tune.DROP.min)
	for e in ow.ents:
		var d: float = Vector2(e.pos.x - ow.hero_pos.x, e.pos.z - ow.hero_pos.z).length()
		if e.type == "foe":
			if e.node == null and d < 60.0:
				var f: Dictionary = Land.FOES[e.wild]
				var v := FighterVisual.add_foe(ow, e.wild, EnemyDef.make_wild(e.wild).look)
				v.position = e.pos
				e.node = v
			elif e.node != null and d > 75.0:
				(e.node as Node).queue_free()
				e.node = null
				e.erase("dressed_for")
			if e.node == null:
				continue
			var v2: FighterVisual = e.node
			var home_d: float = (e.pos as Vector3).distance_to(e.home)
			var walking := 0.0
			var calm := Land.calm_level(e.get("biome", ""))
			if e.get("dressed_for") != calm and Kit.dressed() and Kit.heal().foe(v2, calm):
				e.dressed_for = calm  # its ink shadow and mask say whether it will come for you
			if calm >= 3 and d < calm_d:
				calm_d = d
				calm_foe = e
			var was: Vector3 = e.pos
			# Shooting, or on the hunt (overworld_shots.gd): it moves itself.
			# No sanctuary from a foe deliberately provoked with the bow.
			var trial: bool = racing or (at_bell and float(e.get("hunt", 0.0)) <= ow._t)
			var own: float = ow.shots.foe(e, v2, d, delta, camped or lamplit or trial) if ow.shots != null else -1.0
			if own >= 0.0:
				walking = own
			elif not camped and not lamplit and not trial and d < float(Land.NOTICE[calm]) and home_d < float(Land.LEASH[calm]) and (d < 5.0 or Quests.standing() != "tried") and ow._bot not in ["gather", "pvp_a", "pvp_b"]:
				var to: Vector3 = (ow.hero_pos - e.pos)
				to.y = 0
				var way: Vector3 = ow.terrain.steer(e, ow.hero_pos, (CHASE - CHASE_CALM * calm) * delta)
				if way == Vector3.ZERO:
					way = to
				else:
					walking = 1.0
				v2.rotation.y = lerp_angle(v2.rotation.y, atan2(-way.x, -way.z), clampf(delta * 10.0, 0.0, 1.0))
			elif home_d > 1.0 and (d > 16.0 or camped):
				var back: Vector3 = (e.home - e.pos)
				back.y = 0
				var home_way: Vector3 = ow.terrain.steer(e, e.home, 1.8 * delta)
				if home_way != Vector3.ZERO:
					back = home_way
				v2.rotation.y = lerp_angle(v2.rotation.y, atan2(-back.x, -back.z), clampf(delta * 10.0, 0.0, 1.0))
				walking = 0.5
			if ow.clan != null and ow.clan.home(e.pos):
				e.pos = was
				walking = 0.0
			e.pos.y = Land.walk_height(e.pos.x, e.pos.z)
			v2.position = e.pos
			v2.set_walk(walking)
			v2.set_pace((CHASE if own < 0.0 else 8.8) / 5.5 if walking >= 1.0 else 1.0)
			if d < 8.0:
				foe_close = true
			if d < 2.5 and not camped and not trial and (calm < 3 or own > 0.0) and (ow._t >= float(e.get("rest", 0.0)) or ow._t < float(e.get("reel", 0.0))) and ow._bot not in ["gather", "pvp_a", "pvp_b"] and not ow.mover.dash_iframes() and not ow.mover.aloft() and not plunge \
					and ow.terrain.open_line(e.pos, ow.hero_pos):
				ow.duels._start_duel(e)
				return
		elif e.type == "beast":
			_tick_beast(e, d, delta)
		elif e.type == "node":
			if e.depleted and Run.respawn_due(e.id):
				e.depleted = false
				e.charges = int(Land.NODES[e.node_id].charges)
				ow.terrain.show_node(e, true)
			if not e.depleted and d < best and absf(e.pos.y - ow.hero_pos.y) <= REACH_UP:
				best = d
				ow.near = e
		elif absf(e.pos.y - ow.hero_pos.y) > REACH_UP and e.type != "player":
			pass  # up on a ledge, or down from one
		elif e.type == "npc" and not Quests.npc_seen(e):
			pass  # gone from the world for now (quests.json npc_show): not drawn, not in reach
		elif e.type in YIELDS and ow.near.get("type", "") == "qfoe":
			if e.type == "spot" and d < 3.0:  # nobody, no fire and nothing to read takes the prompt from a quest foe in reach
				under = e.id
		elif d - (1.4 if e.type in ["hall", "tower"] else 0.0) < best or d < 3.0 and e.type == "qfoe" and ow.near.get("type", "") in YIELDS:  # a hall's trapdoor wins over the herb beside it, and the tower's ENTER reaches as far as the light in its gate
			if e.type == "qfoe" and ow.near.get("type", "") == "spot":
				under = ow.near.id
			best = d - (1.4 if e.type in ["hall", "tower"] else 0.0)
			ow.near = e
	# Somebody to talk to is reached from a step further off, when nothing else is in reach.
	if ow.near.is_empty() and calm_foe.is_empty():
		var far := TALK
		for e in ow.ents:
			if e.type in ["npc", "smith"] and absf(e.pos.y - ow.hero_pos.y) <= REACH_UP and (e.type == "smith" or Quests.npc_seen(e)):
				var d := Vector2(e.pos.x - ow.hero_pos.x, e.pos.z - ow.hero_pos.z).length()
				if d < far:
					far = d
					ow.near = e
	# A calm foe takes the prompt (FIGHT) only when nothing else is in reach: E by a tree chops, whoever stands near.
	if ow.near.is_empty() and not calm_foe.is_empty():
		ow.near = calm_foe
	if ow.near.is_empty() and _can_shoot():
		var shot := 17.0
		for e in ow.ents:
			if e.type == "beast":
				var bd: float = (e.pos as Vector3).distance_to(ow.hero_pos)
				if bd < shot:
					shot = bd
					ow.near = e
	if ow.mover.aloft() and not ((ow.near.get("type", "") in ["node", "chest", "npc"] or ow.near.has("use")) and absf(ow.near.pos.y - ow.hero_pos.y) <= REACH_UP):
		ow.near = {}  # up on a roof or a wall: what is down in the street is out of reach
	var here: String = ow.near.get("id", "") if ow.near.get("type", "") in ["spot", "tower", "hall"] else under
	if here != _reached:
		_reached = here
		if here != "":
			Quests.on_reach(here)
	# A place a quest sends the hero to counts from anywhere inside its own radius, not only from where its LOOK prompt
	# shows (a cairn on a hilltop, a ruin behind a low wall). Only on the south land (Howarth Edge, the Three Nabs), which
	# has no climbs: elsewhere a place can stand on a tower's top, out of reach of someone under it. Asked a few times a
	# second: it reads every quest.
	_wide_t -= delta
	if _wide_t <= 0.0:
		_wide_t = 0.3
		for id in Quests.ids():
			if Quests.active(id) and Quests.step(id).do == "reach":
				if str(Quests.step(id).place) == here:
					Quests.on_reach(here)  # the step opened with the hero already on the spot
					break
				for pl: Dictionary in Land.PLACES:
					if pl.id == Quests.step(id).place:
						if float(pl.get("r", 3.0)) > 3.0 and pl.pos.y > Land.Z_MAX and Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(pl.pos) < float(pl.r):
							Quests.on_reach(pl.id)
						break
	if not foe_close and ow.mover.is_free(ow.hero_pos):
		ow._last_safe = ow.hero_pos


## The hero came down `fell` units below where the jump or the fall began. On a foe, that opens the fight with it off balance.
func drop_attack(fell: float) -> void:
	if fell < float(Tune.DROP.min) or ow.duel != null or ow.war != null or ow._bot in ["gather", "pvp_a", "pvp_b"]:
		return
	var best := float(Tune.DROP.reach)
	var on := {}
	for e in ow.ents:
		if e.type in ["foe", "qfoe"] and e.node != null and is_instance_valid(e.node):
			var d := Vector2(e.pos.x - ow.hero_pos.x, e.pos.z - ow.hero_pos.z).length()
			if d < best and absf(e.pos.y - ow.hero_pos.y) <= REACH_UP:
				best = d
				on = e
	if not on.is_empty():
		_drop = [on, fell]


var _smith_rev := -1
var _smith_talks := false


func prompt() -> String:
	if ow.near.is_empty() or not ow._gather.is_empty() or ow.mover.airborne():
		return ""
	if ow.near.has("verb"):
		return ow.near.verb
	if ow.near.type == "node":
		return Land.NODES[ow.near.node_id].verb
	if ow.near.type == "player":
		return "ATTACK" if ow.in_zone() and ow.near.get("zone", false) else "DUEL"
	if ow.near.type == "station":
		return {"smithing": "FORGE", "cooking": "COOK", "alchemy": "BREW", "fletching": "FLETCH"} [ow.near.skill]
	if ow.near.type == "hall":
		return (load("res://scripts/dungeon_gate.gd") as GDScript).prompt(ow.near.hall)
	if ow.near.type == "smith":  # the word is TALK while he has something to say
		if _smith_rev != Quests.rev:
			_smith_rev = Quests.rev
			_smith_talks = Quests.marker("smith") != ""
		if _smith_talks:
			return "TALK"
	return PROMPTS.get(ow.near.type, "")


func interact() -> void:
	if ow.near.is_empty() or ow._leaving or ow.mover.airborne():
		return
	var e := ow.near
	if e.has("use"):  # a far place's own thing (game/sea/): it says what it does
		(e.use as Callable).call()
		return
	match e.type:
		"node":
			var def: Dictionary = Land.NODES[e.node_id]
			if Run.skill(def.skill) < int(def.level):
				Run.captions.append("%s needs %s level %d. Yours is %d." % [def.label, Craft.SKILLS[def.skill].name, def.level, Run.skill(def.skill)])
				return
			ow._gather = {"e": e, "t": 0.0}
			ow.gather_label = def.verb
			var to: Vector3 = e.pos - ow.hero_pos
			if e.node != null and def.skill == "fishing":
				to = (e.node as Node3D).position - ow.hero_pos
			ow.hero_yaw = atan2(-to.x, -to.z)
		"smith":
			var said := Quests.talk("smith")
			if said.lines.is_empty():
				ow.hud.open("shop")
			else:
				# Finishing a story step must not force an unrequested trip to the shop.
				if said.choices.is_empty():
					said.choices.append(["Take my leave.", "bye"])
				said.choices.append(["Show me your wares.", "shop"])
				ow.hud.talk(said)
		"npc":
			var words := Quests.talk(e.id)
			if words.lines.is_empty():
				words.lines = ["Good day to you."]
			ow.hud.talk(words)
		"beast":
			_shoot(e)
		"foe", "qfoe":
			ow.duels._start_duel(e)
		"elflamp":
			ow.elflamps.begin(e)
		"survey", "survey_x":
			ow.survey.begin(e)
		"player":
			ow.duels._challenge(e)
			return
		"spot":
			match e.id:
				"nab_clock", "nab_post", "nab_board":
					var race: Node = ow.get_node_or_null("NabRace")
					if race != null:
						race.call(str(e.id).trim_prefix("nab_"))
				_ when e.has("use"):
					(e.use as Callable).call()
				"circle":
					if int(Run.data.potions) < 2:
						Run.data.potions = 2
					Run.captions.append("The standing stones hum underfoot. You feel rested; your flasks are full.")
				"watch": Run.captions.append("A watchtower, long fallen. From its stump you can see the whole of Gibbet Wood.")
				"shrine": Run.captions.append("A shrine of marsh-stone. A green light burns in it.")
				"altar": Run.captions.append("The broken altar. Thirty names are cut into its side, all in one hand.")
				"bell": Run.captions.append("A chapel bell, sunk to the shoulder in the fen and split down one side. It is wet on the inside.")
				"glass": Run.captions.append("The ground here melted once and set. The shards still hold a little of the fire.")
				"throne": Run.captions.append("A stone throne, tipped back under the rubble. The seat is scorched in the shape of a man.")
				"gate": Run.captions.append("The tower road. Nothing grows on it, and nobody has swept it.")
				"manor": Run.captions.append("Olicana Manor, sat on the banks of a fort the legions left behind. The banks are still smug about it.")
				"crosses": Run.captions.append("Three carved crosses in the shrine yard. Beasts, saints and knotwork. Somebody took ages.")
				"verbeia": Run.captions.append("Verbeia, goddess of the river, with a snake in each fist. The Wharr takes a life now and then. She keeps score.")
				"cowcalf": Run.captions.append("The Cow, and the Calf split off her. Rombald stamped here, running from his Missus. Mind the footprint.")
				"tarn": Run.captions.append("A small round tarn. It's very still, and it's definitely deeper than it has any right to be.")
				"badger": Run.captions.append("The Badger Stone. Cups and rings, cut before anyone wrote owt down. They glow when you look away.")
				"nebstone": Run.captions.append("The Neb Stone, a great stone nose. The rings on it are warm. Don't pick at it.")
				"pancake": Run.captions.append("The Pancake Stone. Flat, carved all over, and no use whatsoever with lemon.")
				"apostles": Run.captions.append("The Twelve Gobshites. Twelve standing stones, all of them talking over each other since before the flood.")
				"skirtful": Run.captions.append("A heap of boulders: one skirtful, dropped by a giant's wife mid-argument. She never picked them up.")
				"priory": Run.captions.append("Boltby Priory. No roof, no glass, plenty of monks. The arches still point up, out of habit.")
				"strid": Run.captions.append("The Strid. It looks a stride wide. Nobody who fell in came out.")
				"barden": Run.captions.append("Barden Tower, a lord's hunting lodge gone to ivy. Hoofprints go in. None of them come out.")
				"mill": Run.captions.append("Saltcote Mill. One chimney, a thousand looms and a sign: NO ALE. Somebody has added 'ha'.")
				"weir": Run.captions.append("The weir. The wheel turns, the Wharr grumbles, and summat down there smells strongly of hops.")
				"desk": Run.captions.append("The Writing Desk. A rock shaped like a scholar's table, inked black on top and sticky.")
				"springs": Run.captions.append("The Brimstone Springs. Yellow, steaming, stinking of eggs. A hat on the line has gone to solid stone.")
				"idol": Run.captions.append("The Idol: a god-sized rock on a neck you could nearly hug. Nobody with sense stands under it.")
				"needle": Run.captions.append("The Needle. One thin finger of gritstone, giving the sky the finger.")
				"cove": Run.captions.append("Malhollow Cove. A white wall as high as the sky's knees, and a beck sneaking out from under it.")
				"parsonage": Run.captions.append("The Parsonage. Three lamps burning, ink on the step, and someone inside swearing in rhyme.")
				"window": Run.captions.append("The parsonage window. Small frosty finger marks on the glass. On the outside.")
				"bull": Run.captions.append("The Black Bull. Sticky floor, warm fire, and a slate with Branwell's name running onto the wall.")
				"withens": Run.captions.append("Top Withens. A roofless farm, a bent thorn, and a wind that sounds like somebody asking.")
				"whern": Run.captions.append("Whern Nab cairn. A pile of stones and one very smug sheep.")
				"pen": Run.captions.append("Pen Nab cairn. Steep side, steeper language. Somebody has carved 'never again', twice.")
				"ingle": Run.captions.append("Ingle Nab cairn. The wind nicks your hat, your breath and most of your will.")
				"arches": Run.captions.append("Batty Arches. Twenty-odd legs of stone, striding over the bog so you don't have to.")
				"foss": Run.captions.append("Jenny's Foss. A little waterfall, a green pool, and a cave behind that smells of royalty and frogs.")
				"scar": Run.captions.append("Gordle Scar. Somebody split the hill with an axe and never said sorry.")
				"pavement": Run.captions.append("The Pavement. Cracked white slabs and deep grykes. Watch thi ankles, and the sky.")
				"chair_rank": Run.captions.append("A bath chair, a red blanket and a tin cup. The wheels have been oiled for speed.")
				"knock_rest": Run.captions.append("A rack of poles, longest at the back. The slate says 3, 3, 3, 3 and 3.")
				"mayoring": Run.captions.append("A ballot box and a throne on a pallet. The banner says VOTE. It doesn't say for whom. It doesn't need to.")
				"wharf_vats": Run.captions.append("Three vats, three gutters, three stripes down the Wharr. The fish have started taking sides.")
				"desolation": Run.captions.append("The Valley of Desolation. A waterfall, dead pines and a hermit who reckons it's quite homely.")
		"station":
			ow.hud.open_craft(e.skill)
		"store":
			ow.hud.open("store")
		"board":
			if ow.terrain.east() and ResourceLoader.exists("res://scripts/overworld_board.gd"):  # in the east's pack
				ow.hud._part("board").show_board(e.label)
		"clan_vault":
			ow.hud.open("vault")
		"clan_banner":
			ow.hud.open("clan")
		"task":
			if ow.hunting() != null:
				ow.hunts.open_post()
			else:
				_task_talk()
		"brazier":
			if int(Run.data.potions) < 2:
				Run.data.potions = 2
				Run.captions.append("You rest at the baths. Bastard cold. Your flasks are refilled." if e.id == "baths" else "You rest by the Cloister Fire. A monk tuts. Your flasks are refilled." if e.id == "cloister" else "You rest at the Mill Yard Fire. The hooter goes off. Your flasks are refilled." if e.id == "salt_fire" else "You rest at the Hermits' Fire. A hermit farts serenely. Your flasks are refilled." if e.id == "brim_fire" else "You rest at the Shepherd's Fire. Shep tops up your brew with summat. Your flasks are refilled." if e.id == "cove_fire" else "You rest at Howarth Hearth. Summat scratches at the door. Your flasks are refilled." if e.id == "edge_fire" else "You rest at Hawton Hearth. Tick times your sit-down. Your flasks are refilled." if e.id == "nab_fire" else "You rest by the hearth. Your flasks are refilled.")
			else:
				Run.captions.append("The plunge pool is bastard cold. You feel no different, and lighter of dignity." if e.id == "baths" else "The Cloister Fire crackles in Latin. Meals cooked on a fire give extra health in your next fight." if e.id == "cloister" else "The Mill Yard Fire is warm, and no doubt docked from someone's wages. Meals give extra health in your next fight." if e.id == "salt_fire" else "The Hermits' Fire smells of eggs and wisdom. Meals cooked on a fire give extra health in your next fight." if e.id == "brim_fire" else "The Shepherd's Fire stews the tea black. Meals cooked on a fire give extra health in your next fight." if e.id == "cove_fire" else "Howarth Hearth spits like a Bell sister. Meals cooked on a fire give extra health in your next fight." if e.id == "edge_fire" else "Hawton Hearth steams with wet socks. Meals cooked on a fire give extra health in your next fight." if e.id == "nab_fire" else "The hearth is warm. Meals cooked on a fire give extra health in your next fight.")
			# Cinders are spent here: the hearth kindles boons (world_hud_skills.gd, the "boons" screen).
			if ow._bot == "" and (int(Run.data.cinders) > 0 or not (Run.data.boons as Dictionary).is_empty()):
				ow.hud.open("boons")
		"chest":
			Run.data.ow_opened.append(e.id)
			var purse := int(int(e.gold) * (1.0 + (Run.mark("agility", "cache") if int(e.get("agility", 0)) > 0 else 0.0)))
			Run.data.gold += purse
			Sfx.ui("coin")
			Run.add_mat("cinder", 1)
			var held := "%d garlic and a cinder shard" % purse
			var mats: Dictionary = e.get("mats", {})
			for m: String in mats:
				Run.add_mat(m, int(mats[m]))
				held = "%d %s, %s" % [mats[m], String(Craft.MATS[m].name).to_lower(), held]
			Run.captions.append("The chest holds %s." % held)
			var arm := Run.Loot.find_arms("chest", Run.combat_level())
			if arm != "":
				Run.captions.append(arm)
			if int(e.get("agility", 0)) > 0:  # a cache on a high place: the climb to it was worth something too
				Run.train("agility", int(e.agility))
				Run.captions.append("The way up taught your feet something.")
			Quests.sync()  # a quest may have been waiting for this chest (step `open`)
			(e.node as Node3D).queue_free()
			for k in ow._chunks:
				ow._chunks[k].ents.erase(e)
			ow._collect_ents()
			ow.near = {}
		"stones":
			if Run.skill("agility") < 10:
				Run.captions.append("The stones are slick. Agility level 10 would see you across. Yours is %d." % Run.skill("agility"))
				return
			var east := ow.hero_pos.x < Land.river_x(Land.STONES_Z)
			ow.hero_pos = Vector3(Land.river_x(Land.STONES_Z) + (9.0 if east else -9.0), 0, Land.STONES_Z)
			ow.mover.settle_position("stones")
			ow.mover.reset_motion()
			Run.train("agility", 60)
		"hall":
			(load("res://scripts/dungeon_gate.gd") as GDScript).call(&"enter", ow, e)
			return
		"tower":
			var top := Quests.top_stair()
			if top > 1 and ow._bot == "":
				# The stairs already won need not be fought up again.
				ow.hud.talk({"name": "The Ashgrave", "lines": (Quests.shut_says() if top < int(Run.data.unlocked) else []) + ["The stairs you have won stand open. Where will you begin?"], "choices": [
					["Stair %d: %s." % [top, Tiers.THEMES[top].name], "stair:%d" % top], ["The first stair: %s." % Tiers.THEMES[1].name, "stair:1"], ["Not now.", "bye"]]})
				return
			climb(1)
			return
	Run.save()


## Into the tower, at the foot of stair `n`.
func climb(n: int) -> void:
	ow._leaving = true
	Run.data.in_tower = true
	Run.data.floor = clampi(n, 1, Quests.top_stair())
	Run.spawn = "entrance"
	Run.data.tower_slain = []
	Run.captions.append(Story.inscription(int(Run.data.floor), int(Run.data.bloodline)))
	Story.read_inscription(int(Run.data.floor), int(Run.data.bloodline))
	if Run.combat_level() < 3:
		Run.captions.append("Everything here is far stronger than the land outside. Leave by the gate behind you if it is too much.")
	var back: Vector3 = ow.mover.free_near(ow.hero_pos + Vector3(0, 0, 6.0))
	Run.data.ow_x = back.x
	Run.data.ow_z = back.z
	ow.mover.reset_motion()
	Run.save()
	Sfx.ui("door")
	ow.get_tree().change_scene_to_file.call_deferred("res://scenes/world.tscn")


func _tick_gather(delta: float) -> void:
	if ow._gather.is_empty():
		ow.gather_progress = -1.0
		return
	var e: Dictionary = ow._gather.e
	var def: Dictionary = Land.NODES[e.node_id]
	var tool_tier := int(Run.data.tools.get(def.tool, 0)) if def.tool != "" else 0
	var period := (0.7 if def.skill == "foraging" else 1.6) / (1.0 + 0.3 * tool_tier) / (1.0 + Run.mark(def.skill, "quick"))
	if ow._gather.t == 0.0:
		ow.hero.play(&"slash", 3 if def.skill != "fishing" else 2, period * 0.5)
	ow._gather.t += delta
	ow.gather_progress = ow._gather.t / period
	if ow._gather.t < period:
		return
	ow._gather.t = 0.0
	var lvl := Run.skill(def.skill)
	# A region made less booky gives more freely: +8% a BOOOKINESS level to a swing's or a cast's chance.
	var pos: Vector3 = e.pos
	var calm := int(Land.booky.get(Land.biome(pos.x, pos.z), 0))
	var chance := clampf(0.5 + 0.02 * (lvl - int(def.level)) + 0.1 * tool_tier + 0.08 * calm, 0.3, 0.97)
	if def.skill != "foraging" and randf() >= chance:
		return
	# What the skill's marks add (skill_marks.gd), and what else turns up (finds.gd, in the east's pack).
	var two: bool = Run.Marks.chance(def.skill, "double", lvl)
	Run.add_mat(def.mat, 2 if two else 1)
	Run.tally("got", def.mat, 2 if two else 1)
	if two:
		Run.xp_log.append("Two at once")
	var found := _find(e.node_id)
	if found != "":
		Run.captions.append(found)
	Sfx.ui("pickup" if found == "" else "quest")
	Run.train(def.skill, int(def.xp))
	if not Run.Marks.chance(def.skill, "spare", lvl):
		e.charges -= 1
	if e.charges <= 0:
		e.depleted = true
		Run.set_respawn(e.id, 45000 if def.skill == "foraging" else 60000)
		ow.terrain.show_node(e, false)
		ow._gather = {}
		ow.gather_progress = -1.0
		ow.hero.play(&"idle")
	# Menus pause the land's autosave clock. Persist each success, including
	# both its item and XP, after any final-charge respawn has been recorded.
	Run.save()


func _find(node_id: String) -> String:
	if not ow.terrain.east() or not ResourceLoader.exists("res://scripts/finds.gd"):
		return ""
	if _finds == null:
		_finds = load("res://scripts/finds.gd")
	return _finds.call(&"roll", node_id)


## The Tally Post: its page of three hunts and the marked (hunts.gd, world_hud_hunts.gd) once the east's pack is here. Without
## it, and for the test robots that call this by name, the Tallyman picks the hunt, as he always did. A finished one is paid here.
func _task_talk() -> void:
	var task: Dictionary = Run.data.task
	if task.is_empty():
		var options: Array = []
		for id in Land.FOES:
			# Not a healer: they come only with a party, too few for a hunt.
			if int(Land.FOES[id].level) <= Run.combat_level() + 4 and Land.FOES[id].get("role", "") != "healer":
				options.append(id)
		options.sort_custom(func(a: String, b: String) -> bool:
			var la := int(Land.FOES[a].level)
			var lb := int(Land.FOES[b].level)
			return la < lb or (la == lb and a < b))
		var pick: String = options[maxi(options.size() - 1 - (randi() % 2), 0)]
		var f: Dictionary = Land.FOES[pick]
		Run.data.task = {"foe": pick, "need": 3, "have": 0, "gold": int(f.level) * 25 + 40, "xp": int(f.level) * 29 + 40}
		var where := Land.region_of(pick)
		Run.captions.append("Tallyman: \"Bring down three of the %ss in %s. There is %d garlic in it.\"" % [f.name, where, Run.data.task.gold])
	elif int(task.have) >= int(task.need):
		Run.data.gold += int(task.gold)
		Run.tally("did", "hunts")
		Sfx.ui("coin")
		Run.train("slaying", int(task.xp))
		var hr: String = ow.booky.foe_region(task.foe)
		if hr != "":
			var bk: Array = Run.data.bk.get(hr, [0, 0])
			Run.data.bk[hr] = [int(bk[0]), int(bk[1]) + 1]
		Run.captions.append("Tallyman: \"Clean work. Here is your %d garlic. Come back for another.\"" % task.gold)
		Run.data.task = {}
		if ow.hunting() != null:
			ow.hunts.paid(task)
	else:
		Run.captions.append("Tallyman: \"%d of %d %ss so far. Keep at it.\"" % [task.have, task.need, Land.FOES[task.foe].name])


func _tick_beast(e: Dictionary, d: float, delta: float) -> void:
	var n: Node3D = e.node
	var speed := 1.3
	if d < 7.0 and float(e.flee) <= 0.0:
		var away: Vector3 = e.pos - ow.hero_pos
		away.y = 0
		e.goal = e.pos + away.normalized() * 22.0
		e.flee = 2.6
	if float(e.flee) > 0.0:
		e.flee = float(e.flee) - delta
		speed = 6.4
	var to: Vector3 = e.goal - e.pos
	to.y = 0
	if to.length() < 0.5:
		e.wait = float(e.wait) - delta
		if float(e.wait) <= 0.0:
			e.wait = randf_range(2.0, 6.0)
			e.goal = e.home + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
		return
	var next: Vector3 = e.pos + to.normalized() * speed * delta
	if ow.terrain._blocked(next) or ow.clan != null and ow.clan.home(next):
		e.goal = e.pos
		return
	e.pos = next
	e.pos.y = Land.walk_height(e.pos.x, e.pos.z) + absf(sin(ow._t * (14.0 if speed > 2.0 else 6.0))) * 0.06
	n.position = e.pos
	n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), clampf(delta * 8.0, 0.0, 1.0))


func _can_shoot() -> bool:
	var r: String = Run.data.equipped.get("ranged", "")
	return r == "throwing_knives" or (Items.is_bow(r) and Run.mat("arrow") > 0)


func _shoot(e: Dictionary) -> void:
	var d: float = (e.pos as Vector3).distance_to(ow.hero_pos)
	var to: Vector3 = e.pos - ow.hero_pos
	ow.hero_yaw = atan2(-to.x, -to.z)
	var chance := clampf(0.5 + 0.02 * Run.skill("archery") - d * 0.012, 0.2, 0.95)
	if ow.shots != null:
		ow.shots.quick(e, chance)
		return
	ow.hero.play(&"slash", 3, 0.15)
	if Items.is_bow(Run.data.equipped.ranged):
		Run.add_mat("arrow", -1)
	if randf() > chance:
		Run.xp_log.append("Missed")
		Run.train("archery", 6)
		e.flee = 0.0
		_tick_beast(e, 0.0, 0.0)
		return
	_bag(e)


## An animal is shot: what it gives.
func _bag(e: Dictionary) -> void:
	Run.train("archery", 34 if e.beast == "deer" else 46)
	Run.add_mat("raw_meat", 1)
	Run.add_mat("hide", 1 + (randi() % 2) + int(Run.Marks.chance("archery", "hide", Run.skill("archery"))))
	Run.tally("beast", e.beast)
	Sfx.ui("pickup")
	Run.xp_log.append("Raw meat and hide")
	Run.set_respawn(e.id, 120000)
	(e.node as Node3D).queue_free()
	for k in ow._chunks:
		ow._chunks[k].ents.erase(e)
	ow._collect_ents()
	ow.near = {}

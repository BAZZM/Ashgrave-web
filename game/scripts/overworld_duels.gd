extends Node

const Tune := preload("res://scripts/combat_tune.gd")
const Kit := preload("res://scripts/overworld_kit.gd")

var ow: Overworld
var _duel_ents: Array = []
var _pvp_pending := ""
var _pending_card := {}
## True when the answer awaited is to my own "attack" (a staked zone duel), not to a challenge for honour.
var _pvp_forced := false
## id -> ticks (ms) when their challenge last opened the accept/decline dialogue here.
var _asked := {}
const ASK_AGAIN_MS := 20000
## Game time (ow._t) when the last duel began or ended; the manual Unstuck keeps away from fights.
var last_fight_t := -99.0


## The quest foes (quest_foes.gd; foes.json `quest`), or null until one is due: the script is loaded by the first row
## whose conditions hold, or by `--questfoe=`, so the title and a game before Act 3 never compile it.
var qfoes: RefCounted
var _q_t := 0.0
## Mac, whom nobody beats (mac.gd, in the east's pack), from the first time the hero comes near him.
var mac: RefCounted
var _mac_t := 0.0
## Old Sumi, who paints beaten bosses to be fought again (bouts.gd, in the east's pack), the same way.
var bouts: Node3D


func _init(owner_world: Overworld) -> void:
	ow = owner_world


## Once a second: is a quest foe due (a row of foes.json `quest` with its `when` met)? From then on quest_foes.gd runs.
func _process(delta: float) -> void:
	if ow.hero == null or ow.duel != null or ow.war != null or not ow.started:
		return
	_mac_t -= delta
	if _mac_t <= 0.0:
		_mac_t = 1.0
		_mac()
		_harry()
		_bouts()
		# The marked foes of the day (hunts.gd). Not in a test run that does not ask; on a phone, only once the Tally Post has been read.
		if ow.hunts != null or Run.data.tutorial_done and (Run.args_ask(["--hunts-bot"]) or not Run.args_ask(Music.QUIET_ARGS)) and (Run.data.has("hunts") or not Kit.Look.lean()):
			if ow.hunting() != null:
				ow.hunts.tick()
	if qfoes != null:
		qfoes.frame(delta)
		return
	_q_t -= delta
	if _q_t > 0.0:
		return
	_q_t = 1.0
	var due := Run.args_ask(["--questfoe="])
	var rows: Dictionary = Content.file("foes").get("quest", {})
	for key in rows:
		due = due or (rows[key].when as Array).all(Quests.cond)
	if due:
		qfoes = (load("res://scripts/quest_foes.gd") as GDScript).new(ow)


## Where he stands is written here too (mac.gd SPOT), so that nobody far from him loads his script. Not in a test run that does not ask.
func _mac() -> void:
	if mac != null:
		mac.tick()
	elif Vector2(ow.hero_pos.x + 57.0, ow.hero_pos.z - 65.0).length() < (55.0 if not Run.args_ask(["--mac-bot="]) else INF) and Run.data.tutorial_done and (not Run.args_ask(Music.QUIET_ARGS) or Run.args_ask(["--mac"])) and ow.terrain.east() and ResourceLoader.exists("res://scripts/mac.gd"):
		mac = (load("res://scripts/mac.gd") as GDScript).new(ow)


## The same for Harry the tradesman's cart (harry.gd SPOT).
func _harry() -> void:
	if ow.harry == null and Run.data.tutorial_done and (Run.args_ask(["--harry-bot="]) or not Run.args_ask(Music.QUIET_ARGS) and Vector2(ow.hero_pos.x - 62.0, ow.hero_pos.z + 8.0).length() < 60.0):
		ow.tradesman()


## The same for Old Sumi's ring (bouts.gd SPOT).
func _bouts() -> void:
	if bouts == null and Run.data.tutorial_done and (Run.args_ask(["--bouts-bot="]) or not Run.args_ask(Music.QUIET_ARGS) and Vector2(ow.hero_pos.x - 54.0, ow.hero_pos.z - 22.0).length() < 66.0) and ow.terrain.east() and ResourceLoader.exists("res://scripts/bouts.gd"):
		bouts = (load("res://scripts/bouts.gd") as GDScript).new(ow)


## drop: how far the hero fell onto e to start it (Duel.drop).
func _start_duel(e: Dictionary, drop := 0.0) -> void:
	if ow.duel != null:
		return
	if ow.hud.screen != "":
		ow.hud._close()
	ow._gather = {}
	ow.gather_progress = -1.0
	ow.stick = Vector2.ZERO
	ow.hero.set_walk(0.0)
	ow.mover.step_down()
	ow.mover.reset_motion()
	last_fight_t = ow._t
	var group: Array = [e]
	# A quest foe (type "qfoe", quest_foes.gd) fights alone, and so does a foe of a FUCKING CHILLINGGGGG region in a
	# fight the player picks. The first fight of a save is one-on-one, so the scripted tutorial (duel.gd `tutorial`) is never skipped.
	var quest: bool = e.type == "qfoe"
	var pool: Array = ow.ents if not quest and not e.has("bout") and Land.calm_level(e.get("biome", "")) < 3 and Run.data.tutorial_done else []
	var near: Array = pool.filter(func(o): return o.type == "foe" and o != e and not o.has("band") and o.node != null and (o.pos as Vector3).distance_to(e.pos) < 11.0)
	# Up to two join: those of its own party (groups.json) first, then the nearest; one healer is enough for any fight.
	var party := str(e.get("party", e.get("id", "")))
	near.sort_custom(func(x, y):
		var mx: bool = str(x.get("party", x.id)) == party
		return mx if mx != (str(y.get("party", y.id)) == party) else (x.pos as Vector3).distance_squared_to(e.pos) < (y.pos as Vector3).distance_squared_to(e.pos))
	for o in near:
		if group.size() < 3 and not (_heals(o) and group.any(_heals)):
			group.append(o)
	var foes: Array = []
	for g in group:
		(g.node as FighterVisual).set_walk(0.0)
		if g.has("dressed_for"):
			Kit.heal().foe(g.node, g.dressed_for, true)
			g.erase("dressed_for")  # dressed again if it lives
		if quest:
			foes.append({"node": g.node, "def": qfoes.make_def(g.quest), "enc": qfoes.encounter(g)})
		elif g.has("bout"):  # a painted boss (bouts.gd) brings its own
			foes.append(g.bout)
		else:
			foes.append({"node": g.node, "def": EnemyDef.make_wild(g.wild), "enc": {"id": g.id, "wild": g.wild, "biome": g.biome}})
			if g.has("sworn"):
				EnemyDef.swear(foes[-1], int(g.sworn), str(g.get("captain", "")))
		if float(g.get("reel", 0.0)) > ow._t:
			foes[-1]["bowled"] = true
		g.erase("reel")
	_duel_ents = group
	Run.data.ow_x = ow._last_safe.x
	Run.data.ow_z = ow._last_safe.z
	Run.save()
	ow.duel = Run.new_duel()
	ow.duel.host = ow
	ow.duel.player = ow.hero
	ow.duel.foes = foes
	ow.duel.drop = drop
	if e.has("band"):  # a named band of the land (game/land/bands.gd, desktop tier): its own party, laws and lines
		load("res://land/bands.gd").fight(ow, e, group, foes)
	ow.hud.visible = false
	ow.hud.forget_glyphs(true)  # the land's letters: the fight writes in sizes of its own
	ow.add_child(ow.duel)
	if quest and qfoes.bot != null:
		qfoes.bot.on_duel(ow.duel, e)
	# Neil the Seal may owe a shift (neil_help.gd, in the east's pack): against a boss, and only once his story says so.
	if quest and e.quest != "mac" and (Quests.cond("quest:neil_foreman") or e.quest == "foreman") and ResourceLoader.exists("res://scripts/neil_help.gd"):
		ow.duel.add_child((load("res://scripts/neil_help.gd") as GDScript).new(ow.duel, e.quest))


## Is this foe of the land a healer (its row's `role`)?
static func _heals(e: Dictionary) -> bool:
	return str(Land.FOES.get(str(e.get("wild", "")), {}).get("role", "")) == "healer"


func duel_done(won: bool, d) -> void:
	ow.duel = null
	ow.hud.visible = true
	ow.cam.make_current()
	Engine.time_scale = 4.0 if ow._bot in ["tour", "gather"] else 1.0
	if not d.pvp.is_empty():
		_pvp_done(won, d)
		return
	# The Thrall can fall before all four tutorial prompts. Return after
	# this encounter even then, leaving the remaining lessons intact.
	if ow.guide != null and ow.guide.job == "blade":
		ow.guide.toggle_job()
	for rec in d.slain:
		if not (rec.get("loot", []) as Array).is_empty() and is_instance_valid(rec.node):
			ow.lay_loot((rec.node as Node3D).global_position, rec.loot)
		for e in _duel_ents:
			if e.node == rec.node:
				for k in ow._chunks:
					ow._chunks[k].ents.erase(e)
				(e.node as Node).queue_free()
				e.node = null
	for e in _duel_ents:
		if e.node != null:
			var v: FighterVisual = e.node
			v.set_tell(Color.BLACK, 0.1)
			v.play(&"idle")
			e.pos = e.home if d.result != "fled" else Vector3(v.global_position.x, Land.walk_height(v.global_position.x, v.global_position.z), v.global_position.z)
			v.position = e.pos
	if qfoes != null:
		qfoes.duel_done(won, _duel_ents)
	var were := _duel_ents
	_duel_ents = []
	ow._collect_ents()
	ow.hero.play(&"idle")
	if won or d.result in ["fled", "spar"]:
		_keep_fight_facing()
		ow.hero_pos = ow.hero.global_position
	else:
		ow.hero_pos = Land.START
		ow.hero_yaw = 0.0  # up the square, with the camera behind: it does not swing round to the way they fell
		ow.cam_yaw = 0.0
	ow.hero.rotation = Vector3(0, ow.hero_yaw, 0)
	ow.hero_pos.y = Land.walk_height(ow.hero_pos.x, ow.hero_pos.z)
	ow.hero.position = ow.hero_pos
	_land_free("duel")
	ow._last_safe = ow.hero_pos
	ow.mover.reset_motion()
	ow.mover._update_camera(1.0)
	last_fight_t = ow._t
	if ow.shots != null:
		ow.shots.duel_done(d, were)
	Run.data.ow_x = ow.hero_pos.x
	Run.data.ow_z = ow.hero_pos.z
	Run.save()
	if ow._bot == "tour" and not won:
		print("TOUR hero fell in the land")
	if ow.jam != null:
		ow.jam.duel_done(won, d)


## The duel's stand point is not checked against the land; make sure the hero is not left in it.
func _land_free(why: String) -> void:
	ow.mover.settle_position(why)


## After a fight won (or left where it was fought), the hero keeps facing the way they fought, with the camera behind
## them as the duel's was. Turning back to the facing from before the fight swung them round by up to 180 degrees
## whenever the foe came from behind (Jamsheed's leap, a foe's charge): "he got turned around" (19 Dec).
func _keep_fight_facing() -> void:
	ow.hero_yaw = ow.hero.global_rotation.y
	ow.cam_yaw = ow.hero_yaw


func _pvp_done(won: bool, d) -> void:
	ow.hero.play(&"idle")
	if won and int(d.reward.get("whetstone", 0)) > 0:
		Run.captions.append("%s's blade lost its edge to you. A whetstone is left: the smith hones with it." % d.pvp.name)
	if won or not d.pvp.zone:
		_keep_fight_facing()
	ow.hero.rotation = Vector3(0, ow.hero_yaw, 0)
	var e: Dictionary = ow._remote.get(d.pvp.id, {})
	if not e.is_empty() and is_instance_valid(e.node):
		(e.node as FighterVisual).play(&"idle")
		(e.node as FighterVisual).rotation = Vector3.ZERO
	if won or not d.pvp.zone:
		ow.hero_pos = ow.hero.global_position
	else:
		ow.hero_pos = Land.START
		ow.hero_yaw = 0.0  # up the square, with the camera behind: it does not swing round to the way they fell
		ow.cam_yaw = 0.0
		ow.hero.rotation = Vector3.ZERO
		Run.captions.append("You wake by the hearth. %s took %d of your garlic%s." % [d.pvp.name, int(d.reward.get("lost_gold", 0)), ", and your blade has lost a step of its edge" if d.reward.get("lost_edge", false) else ""])
	ow.hero_pos.y = Land.walk_height(ow.hero_pos.x, ow.hero_pos.z)
	ow.hero.position = ow.hero_pos
	_land_free("duel")
	ow._last_safe = ow.hero_pos
	ow.mover.reset_motion()
	ow.mover._update_camera(1.0)
	last_fight_t = ow._t
	Run.data.ow_x = ow.hero_pos.x
	Run.data.ow_z = ow.hero_pos.z
	Run.save()
	if ow._bot.begins_with("pvp"):
		print("PVP done won=%s gold=%d record=%d-%d" % [won, Run.data.gold, Run.data.pvp_w, Run.data.pvp_l])
		ow.get_tree().create_timer(1.0).timeout.connect(func(): ow.get_tree().quit())


func _my_card() -> Dictionary:
	var st := Run.stats(true)
	return {"hp": st.max_hp, "cl": Run.combat_level(), "cv": Tune.CV}


func _challenge(e: Dictionary) -> void:
	if e.get("busy", false):
		Run.captions.append("They are already fighting.")
		return
	var forced: bool = ow.in_zone() and e.get("zone", false)
	_pvp_pending = e.id
	_pvp_forced = forced
	Online.send_to(e.id, {"k": "attack" if forced else "challenge", "card": _my_card(), "st": ow.remotes._my_state()})
	Run.captions.append("You fall on them, sword out." if forced else "Challenge sent. Waiting for their answer.")


func _busy() -> bool:
	return ow.duel != null or ow.hud.screen != "" or ow._leaving or not ow.started


func _net_message(from: String, m: Dictionary) -> void:
	if m.get("st") is Dictionary and not Online.players.has(from):
		var st: Dictionary = Online.clean_state(m.st)
		if not st.is_empty() and Online.players.size() < Online.MAX_PLAYERS:
			st.seen = Time.get_ticks_msec()
			st.n = str(m.n).left(16) if m.get("n") is String else "?"
			Online.players[from] = st
	if ow.duel != null and not ow.duel.pvp.is_empty():
		return
	var who := str(m.n).left(16) if m.get("n") is String else "Someone"
	var card: Dictionary = m.card if m.get("card") is Dictionary else {}
	match str(m.get("k", "")):
		"challenge":
			if _busy() and ow._bot == "":
				Online.send_to(from, {"k": "busy"})
			elif ow._bot == "pvp_b":
				pvp_answer("pvp:accept:" + from, card)
			elif Time.get_ticks_msec() - int(_asked.get(from, -ASK_AGAIN_MS)) < ASK_AGAIN_MS:
				# The same player asked a moment ago: no second dialogue yet.
				Online.send_to(from, {"k": "busy"})
			else:
				if _asked.size() >= 64:
					_asked.clear()
				_asked[from] = Time.get_ticks_msec()
				_pending_card = card
				ow.hud.talk({"name": who, "lines": ["%s, combat level %d, challenges you to a duel. Nothing is at stake but honour." % [who, int(_card_num(card, "cl", 1.0))]],
					"choices": [["Accept.", "pvp:accept:" + from], ["Decline.", "pvp:decline:" + from]]})
		"attack":
			if _busy() or not ow.in_zone():
				Online.send_to(from, {"k": "busy"})
			else:
				Online.send_to(from, {"k": "accept", "card": _my_card(), "zone": true})
				ow.hud.announce("%s attacks!" % who)
				_start_pvp(from, who, card, false, true)
		"accept":
			if from == _pvp_pending and ow.duel == null:
				_pvp_pending = ""
				# A stake only when I sent the "attack" myself: the answer alone cannot make one.
				var staked: Variant = m.get("zone", false)
				_start_pvp(from, who, card, true, _pvp_forced and typeof(staked) == TYPE_BOOL and bool(staked))
		"decline":
			if from == _pvp_pending:
				_pvp_pending = ""
				Run.captions.append("%s declines." % who)
		"busy":
			if from == _pvp_pending:
				_pvp_pending = ""
				Run.captions.append("%s cannot fight right now." % who)


## A number from another player's card; `fallback` when it is missing or no finite number.
static func _card_num(card: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = card.get(key, fallback)
	if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)):
		return clampf(float(v), 0.0, 1.0e6)
	return fallback


func pvp_answer(action: String, card := {}) -> void:
	var parts := action.split(":")
	var from := parts[2]
	if card.is_empty():
		card = _pending_card
	if parts[1] != "accept" or ow.duel != null:
		Online.send_to(from, {"k": "decline"})
		return
	Online.send_to(from, {"k": "accept", "card": _my_card(), "zone": false})
	var who := String(Online.players.get(from, {}).get("n", "Challenger"))
	_start_pvp(from, who, card, false, false)


func _start_pvp(id: String, who: String, card: Dictionary, i_go_first: bool, zone: bool) -> void:
	if ow.duel != null:
		return
	if not ow._remote.has(id):
		ow.remotes._tick_remote(0.0)
	if not ow._remote.has(id):
		return
	ow._gather = {}
	ow.gather_progress = -1.0
	ow.stick = Vector2.ZERO
	ow.hero.set_walk(0.0)
	ow.mover.step_down()
	ow.mover.reset_motion()
	last_fight_t = ow._t
	var e: Dictionary = ow._remote[id]
	(e.node as FighterVisual).set_walk(0.0)
	ow.duel = Run.new_duel()
	ow.duel.host = ow
	ow.duel.player = ow.hero
	ow.duel.foes = [{"node": e.node, "def": null, "enc": {}}]
	ow.duel.pvp = {"id": id, "name": who, "first": i_go_first, "zone": zone, "max_hp": maxf(_card_num(card, "hp", 100.0), 1.0),
		"cv": mini(Tune.CV, int(_card_num(card, "cv", 1.0)))}
	ow.hud.screen = ""
	ow.hud.visible = false
	ow.add_child(ow.duel)

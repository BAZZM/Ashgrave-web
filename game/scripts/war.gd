extends RefCounted

## War mode on the land (overworld.gd holds it as `war`): runs the rules (war_sim.gd) on their tick, shows its players
## and nodes with the land's own figures and props, turns the stick and the action button into commands, and keeps
## the War test save, which is apart from the story's. Loaded only when War is picked or by `--autoplay=war`.
##
## Game arguments: `--autoplay=war` (three bots, no save, report after `--war-ticks=N`, 600 by default),
## `--war-bots=N` (bot players beside the hero), `--war-seed=N`, `--war-fort` (the bots are a clan of three that
## builds a fort and a raider, war_fort_bot.gd; with --autoplay=war the report comes when the fort has fallen),
## `--war-day=N` (a war day of N ticks), `--war-speed=N` (N ticks every frame; with --autoplay=war only) and
## `--war-fight` (the bots are hunters who look for a fight: one with a greatsword, one with a bow, one with a
## longsword; with --autoplay=war a bot plays the hero through the hero's own commands and the report comes after
## 2400 ticks). On the web `?war=fight` on the page URL is `--war-fight`. `--war-raid` (the bots are a clan that makes a
## light cannon and raids a fort that stands ready, war_raid_bot.gd; the report comes when its store is looted) and
## `--war-assemble=N` (a cannon takes N ticks in the workshop). `--war-death` (`?war=death`): a griefer, three gatherers
## and a bounty hunter (war_death_bot.gd); with --autoplay=war the report comes when the bounty is paid.
## `--war-arms=ID,ID,...`: the weapons in the hands of the hero, bot 1, bot 2 and so on, for looking at the swings.

const InkUi := preload("res://scripts/ink_ui.gd")
const Look := preload("res://scripts/look.gd")
const Sim := preload("res://scripts/war_sim.gd")
const World := preload("res://scripts/war_world.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Fort := preload("res://scripts/war_fort.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Fight := preload("res://scripts/war_fight.gd")
const Siege := preload("res://scripts/war_siege.gd")
## What the bots of `--war-fight` carry, by turns (ids of game/data/items.json).
const FIGHT_KITS := [{"w": "pyre_greatsword"}, {"r": "hunters_bow"}, {}]

const SAVE_KEY := "ashgrave_war"
const SAVE_PATH := "user://war.json"
## 5: the death zones (phase 5).
## 4: the rules' state has the cannons (phase 4); 3: the fight (phase 2); 2: clans and forts. An older save loads; the
## rules fill in what it lacks.
const SAVE_VERSION := 5
const ME := "me"
## The colours of War's own gather spots, by kind.
const FIND_LOOK := {"pyre": Color(0.95, 0.75, 0.25), "mound": Color(0.62, 0.62, 0.58), "cinders": Color(0.2, 0.17, 0.16), "carcass": Color(0.45, 0.3, 0.22)}
## Figures and node props are built inside SHOW metres of the hero and freed beyond HIDE.
const SHOW := 95.0
const HIDE := 110.0

var ow: Overworld
var sim: RefCounted
var auto := false
var fort: RefCounted
var fight: RefCounted
var fight_mode := false
var siege: RefCounted

var _bots: Array = []
var _acc := 0.0
var _prev := {}
var _sent := Vector2i.ZERO
var _prompt := ""
var _ticks_goal := 600
var _banked := 0
var _reported := false
var _bank_ent := {}
var _fort_mode := false
var _speed := 0
var _save_checked := false
## `--war-raid`: the raid bots' script and what they share.
var _raid: GDScript
var _raid_plan := {}
var _zone_seen := ""
## What the fort scenario counts for its report (`WAR fort`).
var _stats := {"built": {}, "made": 0, "shots": 0, "downed": 0, "paid": 0, "unpaid": 0, "wall_low": 100, "hits": 0, "fell": "", "looted": 0, "arrows_left": -1, "deflected": 0}


func _init(owner_world: Overworld) -> void:
	ow = owner_world


## Make or load the war and return where the hero stands.
func start() -> Vector3:
	var world_seed := 0
	var bots := -1
	var day := 0
	var ticks_given := false
	var raid := false
	var assemble := 0
	var death := false
	var arms: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a == "--autoplay=war":
			auto = true
		elif a.begins_with("--war-seed="):
			world_seed = int(a.trim_prefix("--war-seed="))
		elif a.begins_with("--war-bots="):
			bots = int(a.trim_prefix("--war-bots="))
		elif a.begins_with("--war-ticks="):
			_ticks_goal = int(a.trim_prefix("--war-ticks="))
			ticks_given = true
		elif a == "--war-fight":
			fight_mode = true
		elif a == "--war-fort":
			_fort_mode = true
			_ticks_goal = 20000
		elif a == "--war-death":
			death = true
			_ticks_goal = 12000
		elif a == "--war-raid":
			raid = true
			_ticks_goal = 12000
		elif a.begins_with("--war-assemble="):
			assemble = int(a.trim_prefix("--war-assemble="))
		elif a.begins_with("--war-day="):
			day = int(a.trim_prefix("--war-day="))
		elif a.begins_with("--war-speed="):
			_speed = int(a.trim_prefix("--war-speed="))
		elif a.begins_with("--war-arms="):
			arms = a.trim_prefix("--war-arms=").split(",")
	if not auto and OS.has_feature("web"):
		# `?war=fight` on the page URL is `--war-fight` for a player (three hunters to fight) and `?war=death` is
		# `--war-death`, for playtests.
		var asked := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('war') || ''", true))
		fight_mode = fight_mode or asked == "fight"
		death = death or asked == "death"
	if bots < 0:
		bots = 5 if death else (4 if _fort_mode else (3 if auto or fight_mode or raid else 0))
	if fight_mode and not ticks_given:
		_ticks_goal = 2400
	sim = Sim.new()
	sim.gear = World.gear()
	# War mode stays in the old land: nobody of War walks, or is walked, into the east land.
	sim.blocked = func(x: int, z: int) -> bool: return absi(x) >= int(World.HALF_W * 100.0) or World.blocked(x, z)
	sim.buildable = func(x: int, z: int) -> bool: return World.buildable(x, z)
	sim.zone_at = func(x: int, z: int) -> String: return World.region(x, z)
	var saved := {} if auto else _read()
	var loaded := false
	if saved.get("sim") is Dictionary:
		# A phase 1 save has no registry or town and its nodes are phase 1's, and a save from before the cannons lacks
		# the spots phase 4 added: the world of its seed gives them.
		var old: bool = int(saved.sim.get("v", 0)) < 4
		loaded = sim.from_dict(saved.sim, World.make(int(saved.sim.get("seed", 1))) if old else {})
	if not loaded:
		if world_seed == 0:
			world_seed = 1 if auto else (randi() & 0x7fffffff) | 1
		var world := World.make(world_seed)
		if day > 0:
			world["day_ticks"] = day
		if assemble > 0:
			world["assemble_ticks"] = assemble
		sim.setup(world)
	var at := Vector2i(sim.bank.x + 300, sim.bank.z + 400)
	if sim.players.has(ME):
		at = Vector2i(sim.players[ME].x, sim.players[ME].z)
		# A save made mid-walk holds the direction: the hero stands until the player moves it (_sent starts at zero).
		sim.apply({"c": "stop", "p": ME})
	else:
		if fight_mode and not auto:
			# The fighting test starts where the hunters gather, outside the town gate, with a bow to try as well.
			at = World.muster()
		sim.apply({"c": "join", "p": ME, "name": "You", "x": at.x, "z": at.y}.merged({"r": "hunters_bow"} if fight_mode and not auto else {}).merged({"w": arms[0]} if not arms.is_empty() else {}))
	var ids: Array = sim.players.keys()
	for id: String in ids:
		if id != ME and int(id.trim_prefix("bot")) >= bots:
			sim.apply({"c": "leave", "p": id})
	if bots > 0:
		var brain: GDScript = load("res://scripts/war_death_bot.gd" if death else ("res://scripts/war_raid_bot.gd" if raid else ("res://scripts/war_fort_bot.gd" if _fort_mode else "res://scripts/war_bot.gd")))
		var claims := {}
		if raid or death:
			_raid = brain
			_raid_plan = claims
		for i in bots:
			var id := "bot%d" % i
			if not sim.players.has(id):
				var join := {"c": "join", "p": id, "name": "Bot %d" % (i + 1), "x": sim.bank.x + (i - 1) * 200, "z": sim.bank.z - 200}
				if death:
					join.merge(brain.kit(i))
				elif fight_mode:
					join.merge(FIGHT_KITS[i % FIGHT_KITS.size()])
					if not auto:
						# A person's test: the hunters come from up the road, in sight.
						join.x = World.muster().x + (i - 1) * 500
						join.z = World.muster().y - 2000
				if arms.size() > i + 1:
					join["w"] = arms[i + 1]
				sim.apply(join)
			_bots.append(brain.new(sim, id, claims))
			if fight_mode and not _fort_mode:
				_bots[-1].hunter = true
		if auto and fight_mode and not _fort_mode:
			# The hero, played by a bot through the same way in the keys and gestures use.
			var hand: RefCounted = brain.new(sim, ME, claims)
			hand.hunter = true
			hand.via = act
			hand.keys = func(e: InputEvent) -> bool: return fight.input(ow.hud, e)
			_bots.append(hand)
	if auto:
		Engine.time_scale = 4.0
		print("WAR start seed=%d bots=%d nodes=%d" % [sim.world_seed, bots, sim.nodes.size()])
	else:
		Run.captions.append("War, an early test: gather, found a clan at the registry in Ballusbag, build a fort outside the town, and fight whoever is not of your clan out there. Your story save is not touched.")
	var bank_pos := _spot(Vector2i(sim.bank.x, sim.bank.z))
	var chest := Node3D.new()
	chest.position = bank_pos
	ow.add_child(chest)
	var box := BoxMesh.new()
	box.size = Vector3(1.6, 0.9, 1.0)
	Kit._part(chest, box, Vector3(0, 0.45, 0), Kit.mat("war_bank", Color(0.42, 0.28, 0.14)))
	_bank_ent = {"id": "war_bank", "type": "node", "pos": bank_pos, "label": "Bank", "height": 1.9, "node": chest}
	ow._remote["war_bank"] = _bank_ent
	fort = Fort.new(self, ME)
	ow.build = fort
	fight = Fight.new(self, ME)
	siege = Siege.new(self, ME)
	if sim.zone_of(at.x, at.y) == "safe":
		ow.cam_yaw = -PI * 0.5  # across the square: with the stalls and lanterns at the side, not between the camera and the hero
		ow.hero_yaw = ow.cam_yaw
	return _spot(at)


## Once a frame from the land: run the ticks that are due, then draw between the last two.
func frame(delta: float) -> void:
	_acc += delta
	var n := 0
	if auto and _speed > 0:
		_acc = 0.0
		while n < _speed and not _reported:
			n += 1
			_tick()
	while _acc >= Sim.TICK and n < 20:
		_acc -= Sim.TICK
		n += 1
		_tick()
	if n == 20:
		_acc = 0.0
	_show(delta)
	fight.frame(delta)
	fort.frame(delta)
	siege.frame(delta)
	var b := Land.biome(ow.hero_pos.x, ow.hero_pos.z)
	if b != ow._biome:
		ow._biome = b
		ow.theme.name = ow.place_name()
		Music.set_region(b)
	# The death zone, on the banner with the region's name whenever either changes.
	var z := _zone()
	if b + z != _zone_seen:
		_zone_seen = b + z
		ow.hud.announce("%s: %s" % [ow.theme.name, Rules.ZONE_LABELS[z]])


func _tick() -> void:
	for id in sim.players:
		_prev[id] = Vector2i(sim.players[id].x, sim.players[id].z)
	if not auto:
		_hero_input()
	fight.tick()
	siege.tick()
	for bot in _bots:
		bot.think()
	for e: Dictionary in sim.step():
		_event(e)
	fight.after()
	_prompt = _find_prompt()
	fort.tick()
	if sim.tick % 10 == 0:
		_sync_props()
	if auto and _fort_mode and not _save_checked and _stats.shots > 0:
		# Once, while the fort stands and its tower is shooting: the state must survive a save.
		_save_checked = true
		var problem: String = _bots[0].get_script().save_check(sim)
		print("WAR save %s" % (problem if problem != "" else "ok"))
	if auto:
		if (sim.tick >= _ticks_goal or (_fort_mode and _stats.fell != "" and sim.sacks.is_empty()) or (_raid != null and _raid.done(_raid_plan))) and not _reported:
			_reported = true
			if _raid != null:
				print(_raid.report(_raid_plan, sim))
			if _fort_mode:
				print("WAR fort built=%s made=%d shots=%d arrows_left=%d downed=%d paid=%d unpaid=%d wall_low=%d hits=%d fell=%s looted=%d deflected=%d clans=%d forts=%d" % [
					JSON.stringify(_stats.built), _stats.made, _stats.shots, _stats.arrows_left, _stats.downed, _stats.paid, _stats.unpaid, _stats.wall_low,
					_stats.hits, _stats.fell if _stats.fell != "" else "no", _stats.looted, _stats.deflected, sim.clans.size(), sim.forts.size()])
			if fight_mode:
				var st: Dictionary = fight.stats
				print("WAR fight swings=%d struck=%d blocked=%d parried=%d perfect=%d dodged=%d slams=%d slam_dodged=%d whiffed=%d shots=%d deflected=%d shot_hit=%d downed=%d" % [
					st.swings, st.struck, st.blocked, st.parried, st.perfect, st.dodged, st.slams, st.slam_dodged, st.whiffed, st.shots, st.deflected,
					st.shot_hit, st.downed])
			var banks := {}
			for bot in _bots:
				banks[bot.id] = sim.bank_count(bot.id)
			print("WAR done ticks=%d seed=%d banked=%d banks=%s hash=%s" % [sim.tick, sim.world_seed, _banked, JSON.stringify(banks), sim.digest])
	elif sim.tick % 50 == 0:
		_save()


func _hero_input() -> void:
	var want := Vector2i.ZERO
	var stick := WorldHud.move_keys(ow.stick) if ow.hud.screen == "" else Vector2.ZERO
	if stick.length() > 0.12:
		stick = stick.limit_length(1.0)
		var f := Vector2(-sin(ow.cam_yaw), -cos(ow.cam_yaw))
		var r := Vector2(cos(ow.cam_yaw), -sin(ow.cam_yaw))
		var dir := r * stick.x - f * stick.y
		want = Vector2i(roundi(dir.x * 20.0) * 50, roundi(dir.y * 20.0) * 50)
	if want != _sent:
		_sent = want
		_send({"c": "move", "dx": want.x, "dz": want.y} if want != Vector2i.ZERO else {"c": "stop"})


## The hero's death zone: safe, bag or full.
func _zone() -> String:
	return sim.zone_of(sim.players[ME].x, sim.players[ME].z) if sim.players.has(ME) else "safe"


## A player's name over their head and on the map: Wanted players are marked.
func _name(id: String) -> String:
	return ("WANTED  " if int(sim.players[id].wanted) > 0 else "") + String(sim.players[id].name)


func _send(cmd: Dictionary) -> void:
	cmd["p"] = ME
	cmd["t"] = sim.tick
	sim.apply(cmd)


## A command of the hero's, stamped with the tick it is played in (the fight's keys and gestures, and the bot hand).
func act(cmd: Dictionary) -> void:
	_send(cmd)


## From the HUD: a key or a touch the fight may want. True when it took it.
func input(h: WorldHud, event: InputEvent) -> bool:
	return not auto and sim.players.has(ME) and fight.input(h, event)


## How far into the tick the picture is, 0 to 1.
func tick_part() -> float:
	return clampf(_acc / Sim.TICK, 0.0, 1.0)


func _event(e: Dictionary) -> void:
	fort.event(e)
	fight.event(e)
	siege.event(e)
	if _raid != null:
		_raid.note(_raid_plan, e)
	if _fort_mode:
		_count(e)
	match e.e:
		"gathered":
			if e.p == ME:
				Run.xp_log.append("+%d %s" % [e.count, sim.nodes[e.n].label])
		"banked":
			var count := 0
			for m in e.items:
				count += int(e.items[m])
			_banked += count
			if e.p == ME:
				Run.xp_log.append("Banked %d" % count if count > 0 else "Banked %d garlic" % e.garlic)
				_save()
		"looted":
			# A better weapon out of a grave sack goes straight into the hand.
			if e.p == ME:
				for m: String in e.items:
					var g: Dictionary = sim.gear.get(m, {})
					if int(g.get("dmg", 0)) > int(sim.weapon_of(sim.players[ME]).dmg) or (g.has("power") and sim.players[ME].r == ""):
						_send({"c": "equip", "m": m})
		"equipped":
			if e.p == ME:
				Run.xp_log.append("In hand: %s" % Items.info(e.m).get("name", e.m))
		"wanted", "wanted_end":
			if ow._remote.has(e.p):
				ow._remote[e.p].label = _name(e.p)
			if e.e == "wanted":
				Run.captions.append("You are WANTED for downing far weaker players: everyone sees you on the map, and %d garlic goes to whoever downs you." % e.bounty if e.p == ME
					else "%s is WANTED: %d garlic to whoever downs them. The map shows where." % [sim.players[e.p].name, e.bounty])
			elif e.p == ME:
				Run.captions.append("You are no longer Wanted.")
		"bounty":
			if e.p == ME:
				Run.captions.append("The bounty is yours: %d garlic." % e.garlic)
		"node_out", "node_back":
			_node_look(e.n)


## The fort scenario's counts, from the events alone.
func _count(e: Dictionary) -> void:
	match e.e:
		"built":
			_stats.built[e.k] = int(_stats.built.get(e.k, 0)) + 1
		"made":
			_stats.made += int(e.items.get("arrow", 0))
		"shot":
			_stats.shots += 1
			_stats.arrows_left = int(e.arrows)
		"downed":
			_stats.downed += 1
		"deflected":
			_stats.deflected += 1
		"piece_hit":
			_stats.hits += 1
		"looted":
			for m in e.items:
				_stats.looted += int(e.items[m])
		"fort_fell":
			_stats.fell = "%s" % e.why
		"upkeep":
			_stats["paid" if e.paid else "unpaid"] += 1
			if not e.paid and sim.forts.has(e.clan):
				# The lowest wall after the day's decay, in percent of its full health.
				for slot: String in sim.forts[e.clan].pieces:
					var pc: Dictionary = sim.forts[e.clan].pieces[slot]
					if pc.k == "wall":
						_stats.wall_low = mini(_stats.wall_low, int(pc.hp) * 100 / Sim.hp_max(pc.k, pc.tier))


func _find_prompt() -> String:
	if not sim.players.has(ME) or sim.players[ME].node != "":
		return ""
	var act: String = siege.action()
	if act == "":
		act = fort.action()
	if act != "":
		return act
	if sim.at_bank(ME) and (sim.bag_count(ME) > 0 or int(sim.players[ME].garlic) > 0):
		return "BANK"
	if sim.node_in_reach(ME) != "":
		return "BAG FULL" if sim.bag_count(ME) >= Sim.BAG_MAX else "GATHER"
	return ""


func prompt() -> String:
	return _prompt


func interact() -> void:
	if not sim.players.has(ME):
		return
	if siege.action() != "":
		siege.act(siege.action())
	elif fort.action() != "":
		fort.act(fort.action())
	elif _prompt == "BANK":
		_send({"c": "bank"})
	elif _prompt == "GATHER":
		_send({"c": "gather", "n": sim.node_in_reach(ME)})


func hud_line() -> String:
	if not sim.players.has(ME):
		return "War"
	var p: Dictionary = sim.players[ME]
	var bow := "Arrows %d   " % p.quiver if p.r != "" else ""
	return "War (%s)   Health %d   %sBag %d/%d   Bank %d   Garlic %d" % [Rules.ZONE_LABELS[_zone()], p.hp, bow, sim.bag_count(ME), Sim.BAG_MAX,
		sim.bank_count(ME), int(p.garlic) + int(p.stash)]


## All the hero's garlic, carried and in the bank, as the line at the top says it.
func purse() -> int:
	return int(sim.players[ME].garlic) + int(sim.players[ME].stash) if sim.players.has(ME) else 0


## What the hero has in "bag" or "bank", in words.
func held(where: String) -> String:
	var goods: Dictionary = sim.players[ME][where] if sim.players.has(ME) else {}
	return Sim.cost_text(goods) if not goods.is_empty() else "nothing"


func _leave_rect() -> Rect2:
	return Rect2(56, 94, 150, 42)


## Shown at the registry to a player who is in a clan.
func _quit_rect() -> Rect2:
	return Rect2(216, 94, 150, 42)


func _can_quit() -> bool:
	return sim.players.has(ME) and sim.players[ME].clan != "" and sim.at_registry(ME)


func draw_hud(h: WorldHud) -> void:
	h._box(_leave_rect())
	h._text("LEAVE WAR", _leave_rect().get_center() + Vector2(0, 7), 18, Color.WHITE)
	if _can_quit():
		h._box(_quit_rect())
		h._text("LEAVE CLAN", _quit_rect().get_center() + Vector2(0, 7), 18, Color.WHITE)
	fight.draw(h)
	if Look.cel():
		InkUi.stroke(h, Rect2(34, 139, 600, 30), InkUi.INK, 8, 0.78)
	fort.draw_hud(h, Vector2(58, 160))
	siege.draw_hud(h)
	# Spawn protection, and who is Wanted.
	var y := 182.0
	if sim.players.has(ME) and sim.tick < int(sim.players[ME].prot):
		h._text("Protected for %d s, or until you attack" % ceili((int(sim.players[ME].prot) - sim.tick) * Sim.TICK), Vector2(58, y), 16, Color(0.6, 0.9, 1.0), false)
		y += 22.0
	for id: String in sim.players:
		var p: Dictionary = sim.players[id]
		if int(p.wanted) > 0:
			h._text("WANTED: %s     %d garlic to whoever downs them     %d s" % ["you" if id == ME else p.name, p.bounty, ceili((int(p.wanted) - sim.tick) * Sim.TICK)],
				Vector2(58, y), 16, Color(1.0, 0.45, 0.3), false)
			y += 22.0


## On the land's map (world_hud_map.gd): where the Wanted are. `at` turns metres into a point of the map.
func draw_map(h: WorldHud, at: Callable) -> void:
	for id: String in sim.players:
		var p: Dictionary = sim.players[id]
		if int(p.wanted) > 0:
			var c: Vector2 = at.call(p.x * 0.01, p.z * 0.01)
			h._diamond(c, 8.0, Color(1.0, 0.3, 0.2))
			h._text("WANTED  %s  %d garlic" % [p.name, p.bounty], c + Vector2(0, 24), 14, Color(1.0, 0.45, 0.3))


func press(h: WorldHud, pos: Vector2) -> bool:
	if _can_quit() and h._tap(_quit_rect()).has_point(pos):
		_send({"c": "clan_leave"})
		return true
	if not h._tap(_leave_rect()).has_point(pos):
		return siege.press(h, pos)
	leave()
	return true


## Back to the title and the story save.
func leave() -> void:
	if not auto:
		_save()
	Engine.time_scale = 1.0
	Overworld.war_left = true
	Run.no_save = false
	Run.loaded = false
	Run.title_seen = false
	ow.get_tree().reload_current_scene()


func _spot(cm: Vector2i) -> Vector3:
	return Vector3(cm.x * 0.01, Land.walk_height(cm.x * 0.01, cm.y * 0.01), cm.y * 0.01)


## The hero and the figures near it, eased between the last tick's places and this one's.
func _show(delta: float) -> void:
	var k := clampf(_acc / Sim.TICK, 0.0, 1.0)
	for id: String in sim.players:
		var p: Dictionary = sim.players[id]
		var now := Vector2i(p.x, p.z)
		var was: Vector2i = _prev.get(id, now)
		var at := Vector2(was).lerp(Vector2(now), k)
		var pos := _spot(Vector2i(at.round()))
		var moving := was != now
		var yaw := atan2(-float(now.x - was.x), -float(now.y - was.y))
		FighterVisual.hold(ow.hero if id == ME else (ow._remote[id].node if ow._remote.has(id) else null), p.w)
		if id == ME:
			ow.hero_pos = pos
			if moving:
				ow.hero_yaw = lerp_angle(ow.hero_yaw, yaw, minf(delta * 10.0, 1.0))
				ow.look_cool -= delta
				if ow.look_cool <= 0.0:
					ow.cam_yaw = ow.mover.cam_follow(ow.cam_yaw, ow.hero_yaw, delta)
			ow.hero.position = pos
			ow.hero.rotation.y = ow.hero_yaw
			ow.hero.set_walk(1.0 if moving else 0.0)
			ow.gather_progress = -1.0
			if p.node != "":
				ow.gather_progress = 1.0 - (float(p.left) - k) / Sim.GATHER_TICKS
				ow.gather_label = sim.nodes[p.node].label
		elif ow._remote.has(id):
			var e: Dictionary = ow._remote[id]
			e.pos = pos
			var fig: FighterVisual = e.node
			fig.position = pos
			if moving:
				fig.rotation.y = lerp_angle(fig.rotation.y, yaw, minf(delta * 10.0, 1.0))
			fig.set_walk(1.0 if moving else 0.0)


## Build the figures and node props that came near the hero, free the ones left behind.
func _sync_props() -> void:
	var changed := false
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	for id: String in sim.players:
		if id == ME:
			continue
		var d := here.distance_to(Vector2(sim.players[id].x, sim.players[id].z) * 0.01)
		if d < SHOW and not ow._remote.has(id):
			var fig := FighterVisual.add_player(ow)
			var eq: Dictionary = Items.STARTING.duplicate()
			var cfg := Items.hero_look(eq, {eq.weapon: 0})
			cfg["eq"] = eq
			cfg["lvl"] = 0
			fig.configure(cfg)
			fig.position = _spot(Vector2i(sim.players[id].x, sim.players[id].z))
			ow._remote[id] = {"id": id, "type": "player", "pos": fig.position, "node": fig, "label": _name(id), "height": 2.4}
			changed = true
		elif d > HIDE and ow._remote.has(id):
			changed = _drop(id)
	for id: String in ow._remote.keys():
		if not (id.begins_with("war_") or id.contains(":")) and not sim.players.has(id):
			changed = _drop(id)
	for nid: String in sim.nodes:
		var n: Dictionary = sim.nodes[nid]
		var d := here.distance_to(Vector2(n.x, n.z) * 0.01)
		var key := "n:" + nid
		if d < SHOW and not ow._remote.has(key):
			var pos := Vector3(n.x * 0.01, Land.height(n.x * 0.01, n.z * 0.01), n.z * 0.01)
			var root := Node3D.new()
			root.position = pos
			ow.add_child(root)
			var tree: bool = Land.NODES.has(n.kind) and Land.NODES[n.kind].skill == "woodcutting"
			if FIND_LOOK.has(n.kind):
				# One of War's own spots (Rules.FINDS): a low heap in its colour.
				Kit._part(root, Kit.mesh("rock"), Vector3.ZERO, Kit.mat("war_" + n.kind, FIND_LOOK[n.kind], 0.9, 0.6 if n.kind == "pyre" else 0.0), Vector3.ZERO, Vector3(0.9, 0.7, 0.9))
			elif n.kind == "stone":
				Kit._part(root, Kit.mesh("rock"), Vector3.ZERO, Kit.mat("wallstone", Color("#6E6A62")), Vector3.ZERO, Vector3(1.7, 1.9, 1.7))
			elif n.kind == "ashwood":
				Kit._part(root, Kit.mesh("dead"), Vector3.ZERO, Kit.mat("ashbark", Color(0.2, 0.12, 0.1)), Vector3.ZERO, Vector3.ONE * 1.2)
			else:
				Kit._part(root, Kit.mesh("node_" + n.kind), Vector3.ZERO, Kit.baked_mat() if tree else null)
			if tree:
				Kit._part(root, Kit.mesh("stump"), Vector3.ZERO, Kit.mat("bark_solo", Color(0.3, 0.2, 0.12)))
			else:
				Kit._part(root, Kit.mesh("rock"), Vector3.ZERO, Kit.mat("stone_solo", Color(0.4, 0.38, 0.36)), Vector3.ZERO, Vector3(1.1, 1.2, 1.1))
			ow._remote[key] = {"id": key, "type": "node", "pos": pos, "label": n.label, "height": 3.2 if tree else 2.2, "node": root}
			_node_look(nid)
			changed = true
		elif d > HIDE and ow._remote.has(key):
			changed = _drop(key)
	if changed:
		ow._collect_ents()


func _drop(key: String) -> bool:
	(ow._remote[key].node as Node).queue_free()
	ow._remote.erase(key)
	return true


## A node with nothing left shows its stump or bare rock, and no name.
func _node_look(nid: String) -> void:
	if not ow._remote.has("n:" + nid):
		return
	var e: Dictionary = ow._remote["n:" + nid]
	var full: bool = int(sim.nodes[nid].charges) > 0
	(e.node.get_child(0) as Node3D).visible = full
	(e.node.get_child(1) as Node3D).visible = not full
	e.label = sim.nodes[nid].label if full else ""


func _read() -> Dictionary:
	var text := ""
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % SAVE_KEY, true)
		if v is String:
			text = v
	elif FileAccess.file_exists(SAVE_PATH):
		text = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(text) if text != "" else null
	if parsed is Dictionary and int(parsed.get("v", 0)) >= 1 and int(parsed.get("v", 0)) <= SAVE_VERSION:
		return parsed
	return {}


func _save() -> void:
	var text := JSON.stringify({"v": SAVE_VERSION, "sim": sim.to_dict()})
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{localStorage.setItem('%s', %s)}catch(e){}" % [SAVE_KEY, JSON.stringify(text)], true)
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()

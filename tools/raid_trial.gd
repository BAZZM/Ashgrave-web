extends SceneTree
## A raid measured without the game: how long the walls hold, what is lost with nobody home, and how a bot defender does.
## Needs a Godot 4.5.2 editor binary. Copy raid_sim.gd, camp_sim.gd, clan.gd, war_sim.gd, war_rules.gd, war_bot.gd, combat_tick.gd and
## combat_tune.gd from game/scripts/ into scripts/ of an empty project, with a war_world.gd there that only has
## `static func route(_a, b) -> Array: return [b]` and `static func muster() -> Vector2i: return Vector2i.ZERO`, this file beside it, and run
## `godot --headless --path <project> -s res://raid_trial.gd`. The numbers are bots', not people's.
const Raid := preload("res://scripts/raid_sim.gd")
const Camp := preload("res://scripts/camp_sim.gd")
const Clan := preload("res://scripts/clan.gd")
const Bot := preload("res://scripts/war_bot.gd")
const GEAR := {"iron_longsword": {"dmg": 100, "heavy": false}, "wardens_brand": {"dmg": 115, "heavy": false}, "pyre_greatsword": {"dmg": 160, "heavy": true}, "hunters_bow": {"power": 320}}

func camp(tier: int) -> Dictionary:
	var s := {}
	Clan.act(s, {"do": "found", "by": "a", "by_name": "A", "name": "Low Moon", "mask": "fox", "cord": "pine", "square": [3, 1], "gate": 0, "vault_at": [74, 33]}, 0)
	for k in Clan.edge(s):
		var h: int = Clan.TIERS[tier].health
		s.walls[k] = [tier, h, h]
	s.stage = tier
	s.vault.items = {"oak_log": 120, "copper_ore": 80}
	return s

func raid(tier: int, n: int, defend: String, seed_: int, wall := -1) -> String:
	var s := camp(tier)
	var r = Raid.new(s, {"bank": {"x": 0, "z": 0, "r": 100}, "town": {"x": 0, "z": 0, "r": 3000}, "gear": GEAR}, func(_x, _z): return false, func(): pass, n, seed_, 0)
	var bot: RefCounted
	if defend != "":
		r.join("me", "You", Vector2i(6600, 2700), "iron_longsword", "")
		bot = Bot.new(r.sim, "me", {})
		bot.skill = 65
		bot.way = func(_a, b): return [b]
	var marks := []
	for i in 6000:
		if bot != null and r.sim.players.has("me"):
			var best := ""
			var near := 1 << 30
			for id in r.crew:
				var d: int = r.sim._dist(r.sim.players.me, r.sim.players[id])
				if d < near:
					near = d
					best = id
			bot.prey = best
			if defend == "fight":
				bot.think()
			elif defend == "spike":
				if r.can_spike("me"): r.spike("me")
				elif r.phase in ["march", "siege"]: r.sim.apply({"c": "goto", "p": "me", "x": r.gun.x, "z": r.gun.z})
		for e in r.step():
			if e.e in ["raid_gun_set", "raid_vault", "raid_banner", "raid_fallen", "raid_spiked", "raid_over"] or (e.e == "raid_wall" and e.down) or (e.e == "raid_down") or (e.e == "downed" and e.p == "me"):
				marks.append("%s@%d" % [e.e.trim_prefix("raid_") if e.e != "downed" else "ME", int(e.t) / 10])
		if r.phase == "over":
			break
	return "tier %d n %d %s: %s lost=%s back=%s from=%s downed=%d falls=%d" % [tier, n, defend, " ".join(marks), r.rep.lost, r.rep.back, r.rep.from, r.rep.downed, r.rep.falls]

## A camp with two outer squares, one fall short of the power for them, nobody defending: when the edge goes.
func land(n: int, seed_: int) -> String:
	var s := camp(1)
	for q in [[3, 2], [3, 3]]:
		Clan.act(s, {"do": "claim", "by": "a", "square": q}, 0)
	Clan.act(s, {"do": "died", "by": "a"}, 0)
	var r = Raid.new(s, {"bank": {"x": 0, "z": 0, "r": 100}, "town": {"x": 0, "z": 0, "r": 3000}, "gear": GEAR}, func(_x, _z): return false, func(): pass, n, seed_, 0)
	r.rival = Clan.band("Ashen Kite", "fox", "indigo", 0)
	var marks := []
	for i in 6000:
		for e in r.step():
			if e.e in ["raid_gun_set", "raid_stake", "raid_seized", "raid_vault", "raid_fallen", "raid_over"]:
				marks.append("%s@%d" % [e.e.trim_prefix("raid_"), int(e.t) / 10])
		if r.phase == "over":
			break
	return "land n %d: %s from=%s band=%s" % [n, " ".join(marks), r.rep.from, r.rival.claims]

## The other way round: a hero of the bot's skill walks up to a rival's camp with n guards.
func away(n: int, skill: int, seed_: int) -> String:
	var s := Clan.band("Ashen Kite", "fox", "indigo", 0)
	Clan.settle(s, [3, 1], 0, [74, 33], 1, {"oak_log": 60})
	var r = Camp.new(s, {"bank": {"x": 0, "z": 0, "r": 100}, "town": {"x": 0, "z": 0, "r": 3000}, "gear": GEAR}, func(_x, _z): return false, func(): pass, n, seed_, 0)
	r.join("me", "You", Vector2i(7000, 3000) + Vector2i(Raid.SIDES[0] * 2400.0), "iron_longsword", "")
	var bot: RefCounted = Bot.new(r.sim, "me", {})
	bot.skill = skill
	bot.careful = true
	bot.way = func(_a, b): return [b]
	for i in 3000:
		var best := ""
		var near := 1 << 30
		for id in r.crew:
			var d: int = r.sim._dist(r.sim.players.me, r.sim.players[id])
			if d < near:
				near = d
				best = id
		# It keeps outside the walls and takes whoever comes out.
		# One whose blow was just parried stands open: that one first.
		for id in r.crew:
			if r.sim.players[id].act == "stag" and r.sim._dist(r.sim.players.me, r.sim.players[id]) < 400:
				best = id
		bot.prey = best
		var me: Dictionary = r.sim.players.me
		if near < 700 or me.act != "":
			bot.think()
		elif i % 10 == 0:
			var out := Vector2i(7000, 3000) + Vector2i(Raid.SIDES[0] * 2400.0)
			r.sim.apply({"c": "goto", "p": "me", "x": out.x, "z": out.y})
			if i > 60:
				r.alarm()
		r.step()
		if r.rep.falls > 0 or r.crew.is_empty():
			return "away n %d skill %d: %s after %d s, downed %d, health %d" % [n, skill, "beaten" if r.rep.falls > 0 else "won", i / 10, r.rep.downed, r.sim.players.me.hp]
	return "away n %d skill %d: nobody won, downed %d" % [n, skill, r.rep.downed]

func _init() -> void:
	for n in [1, 2, 3]:
		for skill in [65, 80, 95]:
			for sd in 6:
				print(away(n, skill, 60 + sd))
	for sd in 6:
		print(land(1 + sd % 3, 40 + sd))
	for t in 3:
		print(raid(t, 4, "", 1 + t))
	for sd in 6:
		print(raid(1, 1 + sd % 4, "fight", 10 + sd))
	for sd in 4:
		print(raid(1, 4, "spike", 20 + sd))
	quit()

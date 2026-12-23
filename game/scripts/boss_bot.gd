extends RefCounted
## ---- Quest foe test (tools/check.js scenario `bosses`): `--autoplay=gather --questfoe=KEYS --boss-bot=PLAN`, PLAN a
## list of foes.json `quest` keys in the order to fight them, each with an optional `:spare` (`abbess,raider,gaz:spare`).
## Loaded by quest_foes.gd only with the argument. For each: puts the hero beside the foe's place, waits for the foe to
## stand, steps up to it, reads the prompt and presses it, lets the duel bot win (the foe's health is cut to a third so it
## ends in a test's time; the cut is past half, so the enrage shows), and afterwards checks the foe is gone and what the
## win wrote. With `:spare` it takes Spare at the finisher when the duel offers it. Prints "BOSS ..." lines and, last,
## "BOSS end".

var qf: RefCounted
var ow
var plan: Array = []
var _at := -1
var _state := ""
var _t := 0.0
var _key := ""
var _spare := false
var _ent := {}
var _kills := 0
var _place := Vector3.ZERO
var _away := Vector3.ZERO
var _view := 0.0
var _said := false


func _init(owner_foes: RefCounted, owner_world, p: String) -> void:
	qf = owner_foes
	ow = owner_world
	plan = Array(p.split(",", false))
	# The gather bot's walking is replaced through the slot overworld_bot.gd keeps for a boss test's own driver.
	if ow.bots != null:
		ow.bots.jambot = self
	Engine.time_scale = 1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss-view="):
			_view = float(a.trim_prefix("--boss-view="))


## overworld_bot.gd asks its driver where to walk: nowhere, this bot places the hero itself.
func dir(_delta: float) -> Vector3:
	return Vector3.ZERO


func tick() -> void:
	pass


func _put(p: Vector3) -> void:
	p.y = Land.walk_height(p.x, p.z)
	ow.hero_pos = p
	ow.hero.position = p
	ow._last_safe = p
	ow.mover.reset_motion()
	ow.terrain._update_chunks(true)


func frame(delta: float) -> void:
	_step(delta)


## Called every frame the land runs (quest_foes.gd face()), and by tick() when nothing stands yet.
func _step(delta: float) -> void:
	_t += delta
	match _state:
		"":
			_at += 1
			if _at >= plan.size():
				print("BOSS end fought=%d" % _at)
				_state = "over"
				ow.get_tree().quit()
				return
			var parts: PackedStringArray = String(plan[_at]).split(":")
			_key = parts[0]
			_spare = parts.size() > 1 and parts[1] == "spare"
			_ent = {}
			for pl in Land.PLACES:
				if pl.id == qf.rows()[_key].place:
					_place = Vector3(pl.pos.x, 0, pl.pos.y)
			_put(qf.spot(_key, 0) + Vector3(0, 0, 9.0))
			_state = "wait"
			_t = 0.0
		"wait":
			for e: Dictionary in qf.ents:
				if e.quest == _key and is_instance_valid(e.node):
					_ent = e
			if not _ent.is_empty():
				# On the side away from the place's own landmark, so the foe is the nearest thing in reach.
				var away: Vector3 = _ent.pos - _place
				away.y = 0.0
				away = away.normalized() if away.length() > 0.1 else Vector3(0, 0, 1)
				_away = away
				_put(_ent.pos + (away.rotated(Vector3.UP, 0.5) * 7.5 if _view > 0.0 else away * 2.0))
				ow.hero_yaw = atan2(away.x, away.z)
				ow.cam_yaw = ow.hero_yaw
				_state = "view" if _view > 0.0 else "meet"
				_t = 0.0
				_said = false
			elif _t > 20.0:
				print("BOSS fail %s never stood" % _key)
				_state = ""
		"view":
			# Pictures (`--boss-view=SECONDS`): the foe at its place from seven metres, a little to one side so the landmark
			# behind it shows.
			var from: Vector3 = ow.hero_pos - _ent.pos
			ow.hero_yaw = atan2(from.x, from.z)
			ow.cam_yaw = ow.hero_yaw
			if _t > 2.0 and not _said:
				_said = true
				print("BOSS view %s" % _key)
			if _t > _view:
				_put(_ent.pos + _away * 2.0)
				_state = "meet"
				_t = 0.0
		"meet":
			if _t < 0.6:
				return
			var near_id: String = ow.near.get("id", "")
			var prompt: String = ow.prompt()
			print("BOSS meet %s near=%s prompt=%s label=%s standing=%d" % [_key, near_id, prompt, str(_ent.label).replace(" ", "_"), qf.ents.filter(func(e): return e.quest == _key).size()])
			_kills = int(Run.data.kills)
			_state = "duel"
			_t = 0.0
			ow.interact()
		"duel":
			# The land does not run during the duel: the first frame back is after it.
			if ow.duel != null:
				return
			if _t < 1.0:
				return
			var left: int = qf.ents.filter(func(e): return e.quest == _key).size()
			print("BOSS done %s left=%d kills=%d looted=%s gone=%d flags=%s hud=%s" % [_key, left, int(Run.data.kills) - _kills,
				(Run.data.looted as Array).has(_key), int(qf.gone.get(_key, 0)), JSON.stringify(Run.data.flags).replace(" ", ""), ow.hud.visible])
			_state = ""


## quest_foes.gd, as the duel starts.
func on_duel(d: Duel, e: Dictionary) -> void:
	_t = 0.0
	var hold := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss-hold="):
			hold = float(a.trim_prefix("--boss-hold="))
	var shooter := "cast" if d.def.ranged else "melee"
	var slams := 0
	var heavies := 0
	var longest := 0
	for pool in [d.def.combos, d.def.enraged_combos]:
		for c: Array in pool:
			longest = maxi(longest, c.size())
			for a: AttackDef in c:
				slams += int(a.slam)
				heavies += int(a.heavy)
	print("BOSS duel %s name=%s kind=%s hp=%d kind_shot=%s slams=%d heavies=%d longest=%d enraged=%d spare_flag=%s can_spare=%s scale=%.2f hook=%s" % [e.quest,
		d.def.display_name.replace(" ", "_"), d.def.kind, int(d.def.max_hp), shooter, slams, heavies, longest, d.def.enraged_combos.size(),
		str(Run.encounter.get("spare_flag", "-")), d.can_spare, float(d.def.look.get("scale", 1.0)), d.has_method(&"_spare_foe")])
	_settle(d)
	if hold > 0.0:
		# Pictures (BOSS_SHOTS, `--boss-hold=SECONDS`): time all but stops on the foe for `hold` real seconds, just after the duel's opening.
		d.get_tree().create_timer(0.9, true, false, true).timeout.connect(func():
			var was := Engine.time_scale
			Engine.time_scale = 0.001
			print("BOSS shot %s" % e.quest)
			d.get_tree().create_timer(hold, true, false, true).timeout.connect(func(): Engine.time_scale = was))
	d.e_hp = d.def.max_hp * 0.33
	# A test of the plumbing, not of the balance: the hero is given the health to outlast any of them.
	d.player_max_hp *= 5.0
	d.p_hp = d.player_max_hp
	if _spare:
		var tree: SceneTree = d.get_tree()
		var watch := func() -> void:
			if is_instance_valid(d) and d.e_state == Duel.EState.FINISHER and d.can_spare and d.result == "":
				print("BOSS spare %s" % e.quest)
				d.spare()
		tree.process_frame.connect(watch)
		d.tree_exited.connect(func(): tree.process_frame.disconnect(watch))


## The fight waits until the figures are dressed (the foe's own, and the town's behind it). A headless browser takes
## 300 to 500 ms over a frame in which one dresses, and a slam that lands in such a frame cannot be dodged by anyone:
## the bot met Big Gaz ten seconds after the page opened and lost to three slams it never saw coming.
func _settle(d: Duel) -> void:
	var mj: GDScript = load("res://scripts/mj_figure.gd")
	var end := Time.get_ticks_msec() + 30000
	d._hold_until = end
	var quiet := 0
	while is_instance_valid(d) and Time.get_ticks_msec() < end and quiet < 5:
		await d.get_tree().create_timer(0.2, true, false, true).timeout
		var foe: Variant = d.enemy.get(&"_mj") if is_instance_valid(d) and d.enemy != null else null
		var busy: bool = not (mj.get(&"_jobs") as Array).is_empty() or not (mj.get(&"_jobs_first") as Array).is_empty() \
			or (foe != null and is_instance_valid(foe) and not foe.get(&"_taken"))
		quiet = 0 if busy else quiet + 1
	if is_instance_valid(d):
		d._hold_until = 0


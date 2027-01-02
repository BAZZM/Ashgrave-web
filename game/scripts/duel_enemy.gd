extends Node

const Tune := preload("res://scripts/combat_tune.gd")
const Tick := preload("res://scripts/combat_tick.gd")
const Rules := preload("res://scripts/combat_rules.gd")

var d: Duel
var _feinted := false
## The window-open cue has sounded for this attack.
var _rung := false
var _loosed := false  # this attack's shot is in the air
var _swung := false  # this attack's blade is on its way (duel_fx.gd LEAD)
var _stepped := false


func _init(owner_duel: Duel) -> void:
	d = owner_duel


## The foe steps in and swings just before its blow counts, so that the blade is there when it does. Per frame, by the
## picture's own clock (tick combat's ticks are too coarse for it).
func _process(delta: float) -> void:
	if d.e_state != Duel.EState.WINDUP or _swung or d.paused or d.result != "" or d._feint_hold > 0.0 or d.cur_attack == null:
		return
	if d.cur_attack.slam or (d.cur_attack.feint and not _feinted) or d.shot() != "":
		return
	var left := d.e_left()
	if not _stepped and left <= d.fx.STEP and d.pvp.is_empty():
		_stepped = true
		d.fx.step_in(d.enemy, d.cur_attack.dir, left)
	if left <= d.fx.LEAD + delta * 0.5:
		_swing()


func _swing() -> void:
	_swung = true
	d.enemy.play(&"strike", d.cur_attack.dir, 0.1)
	d.sfx.play("whoosh", -6.0)


## "bow" for a side foe that is an archer, "cast" for a caster, "" for the rest (EnemyDef.ranged, its look's "over").
static func _side_kind(o: Dictionary) -> String:
	var e := o.def as EnemyDef
	if e == null or not e.ranged:
		return ""
	var over: Dictionary = e.look.get("over", {})
	return "bow" if over.get("back_bow", false) else ("cast" if over.has("runes") else "")


func _tick_enemy(delta: float) -> void:
	if not d.pvp.is_empty():
		var was_intro := d.e_state == Duel.EState.INTRO
		d.pvp_net._pvp_tick(delta)
		if was_intro or d.e_state == Duel.EState.IDLE:
			return
	d.chill = maxf(Tick.q(d.chill - delta), 0.0)
	if d.bleed > 0.0 and d.e_state not in [Duel.EState.FINISHER, Duel.EState.DEAD, Duel.EState.INTRO]:
		d.tick_bleed(delta)
	if d.burn > 0.0 and d.e_state not in [Duel.EState.FINISHER, Duel.EState.DEAD, Duel.EState.INTRO]:
		d.burn = Tick.q(d.burn - delta)
		d._burn_tick = Tick.q(d._burn_tick - delta)
		if d._burn_tick <= 0.0:
			d._burn_tick = 0.5
			var mult := Rules.element_mult("ember", d.def.weak, d.def.resist) * float(Tune.PROC.burn) if d.proc_burn else d._element_mult()
			var bd := d.slash_damage * 0.3 * mult * (1.0 + float(d.gear_fx.get("burn", 0.0)))
			d.hud.float_text(str(int(ceil(bd))), d.enemy.get_clash_point() + Vector3(randf_range(-0.3, 0.3), 0.6, 0), Items.ELEMENT_COLORS.ember)
			if d.proc_burn:
				d._side_hit(bd)
			else:
				d._damage_enemy(bd)
			if d.e_state == Duel.EState.FINISHER:
				return
	match d.e_state:
		Duel.EState.INTRO:
			d.e_timer -= delta
			if d.e_timer <= 0.0:
				_to_idle(0.6)
		Duel.EState.IDLE:
			d.e_timer -= delta
			if d.e_timer <= 0.0:
				_pick_combo()
				_begin_attack()
		Duel.EState.WINDUP:
			if d._feint_hold > 0.0:
				d._feint_hold -= delta
				return
			if Tick.on and not d.pvp.is_empty() and d.cur_attack.has_meta("tk"):
				d.e_timer = d.pvp_net.defence_left()
			else:
				d.e_timer -= delta
			if d.cur_attack.feint and not _feinted and d.e_timer <= d.windup_total * 0.45:
				_feinted = true
				d.teach("feint", "A FEINT. WAIT FOR THE REAL SWING.")
				d._feint_hold = 0.42 / d.e_speed
				d.enemy.play(&"feint", 0, d._feint_hold)
				return
			if d.tutorial and d.combo.size() == 1 and not d._tutorial_slowed and d.e_timer <= d.window() * 0.85:
				d._tutorial_slowed = true
				d.fx._slow(0.07, 4.0)
			if not _rung and (d.cur_attack.dir != AttackDef.Dir.THRUST or d.shot() != "") and (_feinted or not d.cur_attack.feint) and d.e_timer <= d.window():
				_rung = true
				d.fx.window_open()
			if not _loosed and d.e_timer <= d.fx.FLIGHT and d.shot() != "" and not d.cur_attack.slam:
				_loosed = true
				d.enemy.play(&"shoot" if d.shot() == "bow" else &"cast", 0, 0.05)
				d.fx.shot_flies(d.enemy.get_clash_point(), d.player.get_clash_point(), d.shot())
			if d.e_timer <= 0.0:
				_resolve_strike()
		Duel.EState.RECOVER:
			d.e_timer -= delta
			if d.e_timer <= 0.0 and not d.pvp.is_empty():
				d.e_state = Duel.EState.IDLE
				d.enemy.play(&"idle")
			elif d.e_timer <= 0.0:
				d.combo_i += 1
				if d.combo_i < d.combo.size():
					_begin_attack()
				else:
					_open(d.def.winded_time / d.e_speed, "winded")
		Duel.EState.OPEN:
			d.e_timer -= delta
			if d.open_reason == "lock":
				if d.e_timer <= 0.0:
					d._lock_end(d.lock >= 0.5)
				else:
					d.lock_tick(delta)
				return
			if d.e_timer <= 0.0:
				if d.open_reason == "posture":
					d.posture.execution_missed()
				d.hit_combo = 0
				_to_idle(d.def.idle_gap / d.e_speed)
		Duel.EState.FINISHER:
			d.fin_left -= delta / maxf(Engine.time_scale, 0.05)
			if d.fin_left <= 0.0:
				d._finish()


func _pick_combo() -> void:
	d.combo_i = 0
	if not d._tutorial_queue.is_empty():
		var dd: int = d._tutorial_queue.pop_front()
		d.combo = [AttackDef.make(dd, 1.5, 10.0)]
		match dd:
			AttackDef.Dir.RIGHT: d.tutorial_hint = "block"
			AttackDef.Dir.THRUST: d.tutorial_hint = "dodge"
			_: d.tutorial_hint = "parry"
		return
	if d.tutorial:
		d.tutorial = false
		d.gesture_from = d.stats.time
		d.tutorial_hint = ""
		Run.data.tutorial_done = true
		Run.save()
	# In a group the conductor has chosen it already, to set the flanks around it.
	d.combo = d.pick(combo_pool()) if d.group == null else d.group.take_combo()


func combo_pool() -> Array:
	var pool: Array = d.def.combos.duplicate()
	if d.enraged:
		pool.append_array(d.def.enraged_combos)
	return pool


func _to_idle(gap: float) -> void:
	d.e_state = Duel.EState.IDLE
	d.e_timer = gap
	d.open_reason = ""
	d.riposte = ""
	d.lock = -1.0
	if d.tutorial_hint == "strike" or d.tutorial_hint == "execute":
		d.tutorial_hint = ""
	d.enemy.play(&"idle")


func _begin_attack() -> void:
	d.cur_attack = d.combo[d.combo_i]
	_loosed = false
	_swung = false
	_stepped = false
	d.e_state = Duel.EState.WINDUP
	if d.shot() != "":
		d.teach("deflect", "A SHOT. PARRY LATE TO SEND IT BACK.")
	elif d.cur_attack.heavy:
		d.teach("heavy", "HEAVY CUTS CRUSH GUARD. PARRY OR DODGE.")
	d.e_timer = d.cur_attack.windup / (d.e_speed * d.train("speed") * (0.8 if d.chill > 0.0 else 1.0))
	if d.group != null:
		d.e_timer = d.group.mark_begins(d.e_timer)
	d.windup_total = d.e_timer
	_feinted = false
	_rung = false
	d._feint_hold = 0.0
	d._tutorial_slowed = false
	if d.cur_attack.slam:
		d.enemy.play(&"leap", 0, d.e_timer)
		_slam_fx().slam_warning(d, _slam_at(), float(Tune.READ.slam_radius), d.e_timer)
	else:
		match d.shot():
			"bow": d.enemy.play(&"aim", 0, d.e_timer)
			"cast": d.enemy.play(&"cast", 1, d.e_timer)
			_: d.enemy.play(&"windup", d.cur_attack.dir, d.e_timer)
	d.enemy.set_tell(d.tell_color(), d.e_timer * 0.6)
	d.law_event("windup")
	# Give the first tell a different pitch by threat, without another voice.
	var pitch := 1.0
	if d.fx.cel and d.pvp.is_empty():
		if d.shot() != "":
			pitch = 1.28
		elif d.cur_attack.slam or d.cur_attack.dir == AttackDef.Dir.THRUST:
			pitch = 0.70
		elif d.cur_attack.heavy:
			pitch = 0.84
	d.sfx.play("tell", -14.0, 0.02, pitch)
	d.tlog("atk dir=%d lands=%d" % [d.cur_attack.dir, d.tick + roundi(d.e_timer / Tick.TICK)])


## jamsheed_fx.gd (the slam's circle and landing), loaded at the first slam: most fights have none.
func _slam_fx() -> GDScript:
	return load("res://scripts/jamsheed_fx.gd")


## Where the slam lands: on the player, drawn a little toward the foe so the circle shows in front of the camera.
func _slam_at() -> Vector3:
	var p := d.player.global_position
	return p.lerp(Vector3(d.enemy.global_position.x, p.y, d.enemy.global_position.z), 0.3)


func _open(duration: float, reason: String) -> void:
	# A foe whose posture is broken stays open for the execution; nothing shortens that.
	if d.e_state == Duel.EState.OPEN and d.open_reason == "posture" and reason != "posture":
		return
	if reason == "winded" and d.gear_fx.has("snare"):  # roots hold it (docs/GEAR_EFFECTS.md)
		duration *= 1.0 + float(d.gear_fx.snare)
		d.stats["snared"] = int(d.stats.get("snared", 0)) + 1
	var was := d.open_reason
	d.e_state = Duel.EState.OPEN
	d.e_timer = duration
	d.open_reason = reason
	d.tlog("open %s %d" % [reason, roundi(d.e_timer / Tick.TICK)])
	d.riposte = ""
	if reason != "lock":
		# Surge or Frost Bind in a blade lock ends it: the camera leaves the lock framing too.
		if d.lock >= 0.0:
			d.fx._cam_release()
		d.lock = -1.0
	d.slash_seq.clear()
	d.enemy.set_tell(Color.BLACK, 0.1)
	d.fx.at_contact(func():
		if d.e_state == Duel.EState.OPEN and d.open_reason == reason and reason != "lock":
			d.enemy.play(&"broken" if reason in ["broken", "posture"] else &"stagger"))
	if d.tutorial and reason != "posture":
		d.tutorial_hint = "strike"
		d.e_timer = maxf(duration, 2.6)
	# The mark can be opened by a parry or a spell as well as by exhaustion.
	# Store this window after tick rounding and tutorial adjustments.
	if d.pvp.is_empty() and d.fx.cel:
		d.reward.open_span = maxf(d.e_timer, 0.01)
	if d.procs != null and reason != "lock":
		d.procs.on("open")
		if reason == "posture" or (reason == "broken" and was != "exec"):
			d.procs.on("break")


func _dodge_avoids(dir: int) -> bool:
	if d.p_state != Duel.PState.DODGE or d.dodge_elapsed > Tick.q(Duel.DODGE_IFRAME) or d.law_stops("slip"):
		return false
	match dir:
		AttackDef.Dir.LEFT: return d.dodge_dir > 0
		AttackDef.Dir.RIGHT: return d.dodge_dir < 0
	return true


## In a group the mark's blows are beats too (duel_group.gd).
func _answered(how: String) -> void:
	if d.group != null:
		d.group.mark_answered(how)
	d.law_event("answer:" + how)


func _resolve_strike() -> void:
	var a := d.cur_attack
	var shooter := d.shot()
	if a.slam:
		_slam_fx().slam_impact(d, _slam_at(), float(Tune.READ.slam_impact))
		d.sfx.play("slam", 0.0, 0.05)
		d._shake = maxf(d._shake, 1.1)
		d.fx._buzz(70)
	elif shooter == "" and not _swung:
		_swing()
	d.e_state = Duel.EState.RECOVER
	d.e_timer = 0.35 / d.e_speed
	if d._tutorial_slowed:
		d.fx._restore_time()
	if not _swung:
		d.sfx.play("whoosh", -6.0)
	if _dodge_avoids(a.dir):
		d.pvp_net._pvp_report("dodged")
		_answered("dodge")
		d.stats.dodges += 1
		d.tlog("dodged%s" % (" perfect" if d.dodge_elapsed <= Tick.q(Duel.PERFECT_DODGE) else ""))
		if d.dodge_elapsed <= Tick.q(Duel.PERFECT_DODGE):
			d._add_surge(10.0)
			d.posture.e_gain(float(Tune.B1.gain_perfect_dodge))
			d.dodge_charges = minf(d.dodge_charges + 1.0, d.dodge_max)
			d.hud.banner("PERFECT DODGE", Color(0.6, 0.9, 1.0), 0.6)
			d.fx._slow(0.35, 0.18)
			if Run.set_bonus("duelist"):
				var rd := d.slash_damage * Rules.riposte_mult("duelist")
				d.hud.float_text("RIPOSTE %d" % int(rd), d.enemy.get_clash_point(), Color(0.4, 0.9, 0.8), true)
				d._side_hit(rd)
		elif d.fx.cel and not a.slam:
			d.hud.banner("DODGED", d.hud.STEEL, 0.6)
		if a.slam:
			d.hud.banner("SLAM DODGED", Color(1.0, 0.85, 0.6), 0.6)
			if d._bot != "":
				print("SLAM dodged")
			_open(float(Tune.READ.slam_open) / d.e_speed, "winded")
		if d.procs != null:
			d.procs.on("dodge", ["perfect"] if d.dodge_elapsed <= Tick.q(Duel.PERFECT_DODGE) else [])
		return
	if d.blocking and d.p_state == Duel.PState.READY:
		d.stats.blocks += 1
		d.tlog("blocked")
		_answered("crush" if a.heavy else "block")
		if d.procs != null and not a.heavy:
			d.procs.on("block")
		d.pvp_net._pvp_report.call_deferred("blocked")
		d._shake = maxf(d._shake, float(Tune.B1.block_shake))
		d.sfx.layer("L6")
		d.fx._burst(d.player.get_clash_point() + Vector3(0, 0, -0.5), 10)
		d.fx._buzz(25)
		if not a.heavy:
			d.fx.hero_struck(a.dir, false, true)
		if a.heavy:
			d.posture.p_block(a.damage)
			d.hud.banner("GUARD CRUSHED", Color(0.8, 0.45, 1.0), 0.8)
			d._hurt(a.damage, a.dir, "crush")
			d.posture.p_check_break()
		elif d.block_fresh():
			d._add_surge(8.0)
			d.posture.e_gain(float(Tune.B1.gain_perfect_block))
			d.hud.banner("PERFECT BLOCK", Color(0.6, 0.8, 1.0), 0.6)
		else:
			d.posture.p_block(a.damage)
			if d.shield <= 0.0:
				d.blocking = false
				d.posture.p_check_break(true)
				d._hurt(a.damage * 0.6, a.dir, "guard")
				d.posture.p_check_break()
			elif d.fx.cel or d.tutorial:
				d.hud.banner("BLOCKED", d.hud.STEEL, 0.6)
		return
	var need := d.parry_need()
	if d.fx.cel and d.p_state == Duel.PState.DODGE and not d.warded:
		var miss := "PARRY THAT ONE" if d.law_stops("slip") else "DODGE LATER" if d.dodge_elapsed > Tick.q(Duel.DODGE_IFRAME) else ("DODGE RIGHT" if a.dir == AttackDef.Dir.LEFT else "DODGE LEFT")
		d.hud.banner(miss, d.hud.STEEL, 0.6)
	elif need != "" and Time.get_ticks_msec() - int(d.grade.get("ms", -9999)) > int(d.windup_total * 1000.0 / maxf(Engine.time_scale, 0.05)):
		# Hit with no swipe at this blow: the ghost of the parry it wanted.
		d._grade("none", Vector2.ZERO, need)
	var cause := ""
	if shooter != "":
		cause = "shot"
	elif a.slam:
		cause = "slam"
	elif a.dir == AttackDef.Dir.THRUST:
		cause = "thrust"
	elif d.p_state == Duel.PState.DODGE and d.dodge_elapsed <= Tick.q(Duel.DODGE_IFRAME):
		cause = "right" if a.dir == AttackDef.Dir.LEFT else "left"
	elif a.feint:
		cause = "feint"
	elif a.heavy:
		cause = "heavy"
	_answered("hit")
	d._hurt(a.damage, a.dir, cause)
	d.pvp_net._pvp_report("hit")

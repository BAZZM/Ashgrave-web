extends Node

const Tune := preload("res://scripts/combat_tune.gd")
const Tick := preload("res://scripts/combat_tick.gd")
const Rules := preload("res://scripts/combat_rules.gd")

var d: Duel
var _pvp_cool := 0.0:
	set(v): _pvp_cool = Tick.q(v)
var _pvp_idle := 0.0
var _pvp_quiet := 0.0
var _pvp_ping := 0.0
var _pvp_turn_due := false
var _pvp_wait := 0.0
## Posture between players (both games at combat version 2 or more).
var _opp_q := -1
var _my_q := 0
var _my_pst_until := 0
var _last_letter := "L"
var _atk_queue: Array = []
## Tick combat (docs/TICK_COMBAT.md): the other player's clock, estimated from the pings (combat_tick.gd, Sync).
var sync := Tick.Sync.new()

## What the other player may claim (the relay is public, so a message is not trusted). The stake is what duel.gd
## takes at most; the hardest honest blow is slash_damage * 2.6, under 300 for a maxed hero with no boons.
const NET_STAKE_MAX := 200.0
const NET_DMG_MAX := 2000.0


func _init(owner_duel: Duel) -> void:
	d = owner_duel


## Send to the other player. Under tick combat every message carries my clock (`tm`, ms) and, once I have heard
## theirs, an echo of it (`tr`) with how long I held it (`th`): extra keys, which a game without ticks ignores.
func _send(m: Dictionary) -> void:
	if Tick.on:
		sync.stamp(m, float(Time.get_ticks_msec()))
	Online.send_to(d.pvp.id, m)


## The tick of the shared clock now, counted on the other player's clock (`theirs`) or on mine.
func net_tick(theirs := false) -> int:
	return sync.tick_now(float(Time.get_ticks_msec()), theirs)


func _pvp_my_turn() -> void:
	d.pvp_turn = "attack"
	d.pvp_left = 3
	_pvp_cool = 0.7
	_pvp_idle = 0.0
	d.hud.banner("YOUR ATTACK", Color(1.0, 0.8, 0.4), 0.9)


func _pvp_their_turn(tell_them := true) -> void:
	d.pvp_turn = "defend"
	d.pvp_left = 0
	_pvp_wait = 0.0
	if tell_them:
		_send({"k": "turn"})
	d.hud.banner("DEFEND", Color(0.6, 0.8, 1.0), 0.9)


func _pvp_tick(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	if d.e_state == Duel.EState.INTRO:
		d.e_timer -= delta
		if d.e_timer <= 0.0:
			d.e_state = Duel.EState.IDLE
			d.enemy.play(&"idle")
			if Tick.on:
				_send({"k": "ping", "hp": d.p_hp})
			if d.pvp.first:
				_pvp_my_turn()
			else:
				_pvp_their_turn(false)
		return
	_pvp_cool -= delta
	if d.e_state == Duel.EState.IDLE and not _atk_queue.is_empty() and d.p_state != Duel.PState.DEAD:
		_begin_defence(_atk_queue.pop_front())
	_pvp_quiet += real
	_pvp_ping += real
	if _pvp_ping > 3.0:
		_pvp_ping = 0.0
		var ping := {"k": "ping", "hp": d.p_hp}
		if d.posture.pvp_new():
			ping["po"] = roundi(d.posture.p_percent())
		_send(ping)
	if _pvp_quiet > 14.0 and d.result == "":
		d.hud.banner("%s has left" % d.pvp.name, Color(1, 1, 1), 1.2)
		d.reward.left = true
		d._end("win")
		return
	if d.pvp_turn == "defend":
		_pvp_wait += real

		if d.e_state == Duel.EState.IDLE and d.p_state != Duel.PState.DEAD and (_pvp_turn_due or _pvp_wait > 9.0):
			_pvp_turn_due = false
			_pvp_my_turn()
	if d.pvp_turn == "attack":
		_pvp_idle += real
		if (d.pvp_left <= 0 and _pvp_cool <= -0.9) or _pvp_idle > 6.0:
			_pvp_their_turn()
	if d._bot == "pvp":
		d._need_bots()._pvp_bot()


func _begin_defence(incoming: AttackDef) -> void:
	d.cur_attack = incoming
	d.combo = [d.cur_attack]
	d.combo_i = 0
	if Tick.on and incoming.has_meta("tk"):
		# The blow lands on the tick both games agreed on (the attacker's start tick plus its windup), so what is left
		# of the windup here is shorter by the message's delay; never so short that it cannot be read.
		var w := int(incoming.get_meta("tw"))
		var lands := Tick.impact_tick(int(incoming.get_meta("tk")), w)
		var left := Tick.shown_ticks(lands, net_tick(true), w)
		incoming.windup = left * Tick.TICK
		d.ai._begin_attack()
		d.e_timer = left * Tick.TICK
		d.windup_total = w * Tick.TICK
		print("PVPTICK def lands=%d left=%d of=%d rtt=%d" % [lands, left, w, int(sync.rtt)])
		return
	d.ai._begin_attack()


func _pvp_attack(letter: String) -> void:
	# While the other player's posture is broken, the next swing is an execution,
	# even out of turn and with no swings left.
	var exec: bool = d.posture.pvp_new() and Time.get_ticks_msec() < d.pvp_exec_until
	if exec:
		if _pvp_cool > 0.0 or d.p_state != Duel.PState.READY:
			return
		d.pvp_left = maxi(d.pvp_left, 1)
		d.pvp_exec_until = 0
	elif d.pvp_turn != "attack" or d.pvp_left <= 0 or _pvp_cool > 0.0 or d.p_state != Duel.PState.READY:
		return
	_last_letter = letter
	d.pvp_left -= 1
	_pvp_cool = 1.25
	_pvp_idle = 0.0

	var dir: int = {"L": AttackDef.Dir.LEFT, "R": AttackDef.Dir.RIGHT, "D": AttackDef.Dir.OVER, "U": AttackDef.Dir.THRUST} [letter]
	var atk := {"k": "atk", "dir": dir, "dmg": Rules.pvp_attack(d.slash_damage, dir == AttackDef.Dir.OVER)}
	if exec:
		atk["x"] = 1
		print("PVP exec sent")
	if Tick.on:
		atk["tk"] = net_tick()
		atk["tw"] = Tick.pvp_windup_ticks()
		print("PVPTICK atk lands=%d" % Tick.impact_tick(int(atk.tk), int(atk.tw)))
	_send(atk)
	d.p_state = Duel.PState.SWING
	d.p_timer = 0.5
	d.player.play(&"slash", {"L": -1, "R": 1, "U": 2, "D": 3} [letter] as int, 0.35)
	d.sfx.play("whoosh", -6.0)


func _pvp_report(outcome: String, riposte := 0.0, perfect := false) -> void:
	if d.pvp.is_empty():
		return
	var res := {"k": "res", "o": outcome, "hp": maxf(d.p_hp, 0.0), "rip": riposte}
	if d.posture.pvp_new():
		res["po"] = roundi(d.posture.p_percent())
		if perfect:
			res["pf"] = 1
	if Tick.on and outcome != "exec" and d.result == "" and d.cur_attack != null and d.cur_attack.has_meta("tk"):
		res["tk"] = net_tick(true)
		print("PVPTICK res %s at=%d lands=%d" % [outcome, int(res.tk), Tick.impact_tick(int(d.cur_attack.get_meta("tk")), int(d.cur_attack.get_meta("tw")))])
	_send(res)


## My posture just filled: the other player's next swing is an execution.
func send_pst() -> void:
	_my_q += 1
	_my_pst_until = Time.get_ticks_msec() + int(float(Tune.B1.pvp_broken_time) * 1000.0)
	_send({"k": "pst", "po": 100, "pb": float(Tune.B1.pvp_broken_time), "q": _my_q})


## An execution lands on me: unavoidable, a share of my own health.
func _exec_hit(dir: int) -> void:
	_my_pst_until = 0
	print("PVP exec taken dir=%d hp=%.0f" % [dir, d.p_hp])
	d.enemy.play(&"strike", dir, 0.1)
	d.hud.banner("EXECUTED", Color(1.0, 0.5, 0.3), 0.8)
	d._hurt(d.player_max_hp * float(Tune.B1.pvp_exec_share), dir)
	_pvp_report("exec")


static func _swipe_vec(letter: String) -> Vector2:
	match letter:
		"L": return Vector2(-1, 0)
		"R": return Vector2(1, 0)
		"U": return Vector2(0, -1)
	return Vector2(0, 1)


static func _net_is_num(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v))


## A number from the other player, held to lo..hi; `fallback` when it is no number at all (or NaN, or infinite).
static func _net_num(v: Variant, fallback: float, lo: float, hi: float) -> float:
	if not _net_is_num(v):
		return fallback
	return clampf(float(v), lo, hi)


func _pvp_message(from: String, m: Dictionary) -> void:
	if from != String(d.pvp.id):
		return
	if d.result != "":
		# The duel is over here, but the attacker still gets one answer per attack.
		if String(m.get("k", "")) == "atk":
			_pvp_report("dodged")
		# Both fell on the same exchange: the other side lost too, so nobody takes my stake. Give it back once.
		elif String(m.get("k", "")) == "dead" and int(d.reward.get("lost_gold", 0)) > 0:
			Run.data.gold += int(d.reward.lost_gold)
			d.reward.lost_gold = 0
		return
	_pvp_quiet = 0.0
	if Tick.on and sync.heard(m, float(Time.get_ticks_msec())):
		# No round trip yet: answer at once so both sides have one before the first blow.
		_send({"k": "ping", "hp": d.p_hp})
	if _net_is_num(m.get("hp")):
		d.e_hp = clampf(float(m.hp), 0.0, d.def.max_hp)
	if _net_is_num(m.get("po")) and d.posture.pvp_new():
		d.e_posture = clampf(float(m.po), 0.0, 100.0) / 100.0 * d.def.break_max
	match String(m.get("k", "")):
		"pst":
			var q := int(_net_num(m.get("q"), 0.0, 0.0, 1.0e9))
			if d.posture.pvp_new() and q > _opp_q:
				_opp_q = q
				print("PVP pst heard q=%d" % q)
				d.e_posture = d.def.break_max
				d.pvp_exec_until = Time.get_ticks_msec() + int(_net_num(m.get("pb", 2.5), 2.5, 0.0, 3.0) * 1000.0)
				d.hud.banner("POSTURE BROKEN", Color(1.0, 0.85, 0.3), 0.9)
				d.fx.posture_broken()
		"atk":
			if not (_net_is_num(m.get("dir")) and _net_is_num(m.get("dmg"))):
				return
			var a_dir := clampi(int(m.dir), 0, 3)
			if int(_net_num(m.get("x"), 0.0, 0.0, 9.0)) == 1 and d.posture.pvp_new() and Time.get_ticks_msec() < _my_pst_until + int(float(Tune.B1.pvp_grace) * 1000.0):
				_exec_hit(a_dir)
				return
			if d.e_state == Duel.EState.INTRO:
				d.e_state = Duel.EState.IDLE
			d.pvp_turn = "defend"
			_pvp_wait = 0.0
			_pvp_turn_due = false
			var incoming := AttackDef.make(a_dir, 0.9, clampf(float(m.dmg), 0.0, NET_DMG_MAX))
			if Tick.on and _net_is_num(m.get("tk")) and _net_is_num(m.get("tw")):
				incoming.set_meta("tk", int(m.tk))
				incoming.set_meta("tw", clampi(int(m.tw), int(Tick.TICKS.pvp_min_windup), 600))
			if d.e_state == Duel.EState.WINDUP:
				# An attack is already being defended (an execution that came too late, say):
				# this one waits its turn, so every attack still gets its own answer.
				_atk_queue.append(incoming)
				return
			_begin_defence(incoming)
		"res":
			var at := d.enemy.get_clash_point() + Vector3(randf_range(-0.3, 0.3), 0.4, 0)
			match str(m.get("o", "")):
				"hit":
					d.enemy.play(&"hit", [-1, 1].pick_random(), 0.12)
					d.enemy.flash(Color(1.0, 0.9, 0.7))
					d.fx.cut_landed(_swipe_vec(_last_letter), _last_letter, false)
					d.hud.float_text("HIT", at, Color(1.0, 0.9, 0.5), true)
					d.stats.sword_dmg += 12.0
				"exec":
					d.enemy.play(&"hit", [-1, 1].pick_random(), 0.12)
					d.enemy.flash(Color.WHITE)
					d.sfx.layer("L7")
					d.fx._burst(d.enemy.get_clash_point(), 28)
					d.fx._burst2(d.enemy.get_clash_point(), 28)
					d.fx._hitstop(float(Tune.B1.fin_freeze))
					d._shake = 1.2
					d.hud.banner("EXECUTION", Color(1.0, 0.75, 0.3), 0.8)
					d.hud.float_text("EXECUTED", at, Color(1.0, 0.55, 0.2), true)
					d.stats.execs += 1
					d.stats.sword_dmg += d.def.max_hp * float(Tune.B1.pvp_exec_share)
				"dodged": d.hud.float_text("DODGED", at, Color(0.7, 0.85, 1.0))
				"blocked":
					d.sfx.layer("L6")
					d.hud.float_text("BLOCKED", at, Color(0.7, 0.8, 1.0))
				"parried":
					var pf := int(_net_num(m.get("pf"), 0.0, 0.0, 9.0)) == 1
					if pf:
						d.sfx.layer("L3")
					else:
						d.sfx.play("clang")
					d.fx._burst(d.player.get_clash_point().lerp(d.enemy.get_clash_point(), 0.5), 24)
					d.hud.banner("PARRIED!", Color(1.0, 0.5, 0.4), 0.7)
					d.pvp_turn = "defend"
					d.pvp_left = 0
					# Being parried costs me posture (the defender's blow, perfect or not, fills my bar).
					if d.posture.pvp_new():
						d.posture.p_gain_pct(float(Tune.B1.pvp_parried_base) * float(Tune.B1.gain_perfect if pf else Tune.B1.gain_parry))
					d._hurt(_net_num(m.get("rip", 10.0), 0.0, 0.0, NET_DMG_MAX), AttackDef.Dir.LEFT)
		"turn":
			_pvp_turn_due = true
		"dead":
			# Garlic changes hands only in a staked (zone) duel, and never more than the loser's game can take.
			var won := 0
			if d.pvp.zone:
				won = int(_net_num(m.get("gold"), 0.0, 0.0, NET_STAKE_MAX))
			Run.data.gold += won
			Run.data.pvp_w += 1
			d.reward.gold = won
			d.e_hp = 0.0
			d.e_state = Duel.EState.DEAD
			d.enemy.play(&"death")
			d.player.play(&"victory")
			d.sfx.layer("L7")
			d.fx._hitstop(float(Tune.B1.fin_freeze))
			d._shake = 1.2
			d._end("win")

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
var _defence_due_ms := 0.0
## My clock when the blow in flight was decided (-1: not yet).
var _landed_ms := -1.0
var _frame_ms := -1.0
var _before_ms := 0.0
## The time scale this frame's time came at: a parry slows the clock in the middle of a tick.
var _scale := 1.0
var _sim_was := -1.0


## Keep the tell on the same clock as its stamp. A later offset sample mustn't move an attack in flight.
## Counted from the moment the tick being played stands for, so a late frame plays the ticks it missed one by one
## and the blow lands on its own. Never climbs: a frame's missed ticks may lie before the tell was seen.
func defence_left() -> float:
	var at := sim_ms()
	var left := maxi(0, ceili((_defence_due_ms - at) / Tick.tick_ms()))
	# Due already by this frame's clock, and this is the frame's last tick: now, not a whole frame later.
	if left == 1 and _defence_due_ms <= _frame_ms and d.clock.acc < Tick.TICK:
		left = 0
	if left == 0 and _landed_ms < 0.0:
		_landed_ms = maxf(at, _defence_due_ms)
	return minf(d.e_timer, left * Tick.TICK)


## My clock (ms) at the tick being played: this frame's, less the time fed to the fight's clock and not yet played.
func sim_ms() -> float:
	return maxf(_frame_ms - d.clock.acc * 1000.0 / _scale, _before_ms - Tick.tick_ms())


## Real seconds this tick (or frame) stands for. Under tick combat read off the clock: a late frame plays several
## ticks, and one of them may change the time scale under the rest.
func _real(delta: float) -> float:
	if not Tick.on:
		return delta / maxf(Engine.time_scale, 0.05)
	var at := sim_ms()
	var out := clampf((at - _sim_was) / 1000.0, 0.0, 2.0) if _sim_was >= 0.0 else delta
	_sim_was = at
	return out


## Runs before the duel's own frame (process_priority): gives the fight's clock the time the engine cut from a long
## frame. Both players share one clock, so neither fight may fall behind it (docs/TICK_COMBAT.md).
func _process(delta: float) -> void:
	if not Tick.on or d.pvp.is_empty():
		return
	var now := float(Time.get_ticks_msec())
	var since := maxf(_frame_ms, float(d._hold_until))
	var first := _frame_ms < 0.0
	_before_ms = now if first else _frame_ms
	_frame_ms = now
	_scale = maxf(Engine.time_scale, 0.05)
	if first or not d.started or d.result != "" or now < d._hold_until:
		return
	d.clock.feed(Tick.lost_time((now - since) / 1000.0, delta, Engine.time_scale))

## The clash (docs/COMBAT_UNIFY.md): a perfect parry of an overhead binds the blades and both players mash. The
## defender decides it (`_cl_decider`) from its own count and the other's latest; the other only shows the bar.
const CLASH_TIME := 3.0
const CLASH_STEP := 0.045
const CLASH_GRACE := 2.0
var clash := false
var _cl_decider := false
var _cl_t := 0.0
var _cl_send := 0.0
var _cl_mine := 0
var _cl_theirs := 0
var _cl_their_dmg := 0.0
var _cl_low := 0.5

## What the other player may claim (the relay is public, so a message is not trusted). The stake is what duel.gd
## takes at most; the hardest honest blow is slash_damage * 2.6, under 300 for a maxed hero with no boons.
const NET_STAKE_MAX := 200.0
const NET_DMG_MAX := 2000.0


func _init(owner_duel: Duel) -> void:
	d = owner_duel
	process_priority = -1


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


## Both games carry the clash (combat version 3 on both cards; older games never see one).
func can_clash() -> bool:
	return int(d.pvp.get("cv", 1)) >= 3


func _clash_blow() -> float:
	return d.slash_damage * Rules.riposte_mult("pvp")


func clash_begin(decider: bool) -> void:
	clash = true
	_cl_decider = decider
	_cl_t = 0.0
	_cl_send = 0.0
	_cl_mine = 0
	_cl_theirs = 0
	_cl_their_dmg = 0.0
	_cl_low = 0.5
	d.lock = 0.5
	d.e_state = Duel.EState.IDLE
	d.pvp_left = 0
	d.enemy.play(&"guard")
	d.player.play(&"block")
	d.hud.banner("CLASH!", Color(1.0, 0.85, 0.6), 0.8)
	d.sfx.layer("L3")
	var look := d.to_local(d.enemy.get_clash_point())
	d.fx._cam_near(d.cam_home().lerp(look, 0.25), look, 0.25, 46.0)
	print("PVP clash begin decider=%s" % decider)
	if decider:
		_send({"k": "res", "o": "clash", "hp": maxf(d.p_hp, 0.0), "dmg": _clash_blow()})


## One press of mine in the clash.
func clash_press() -> void:
	if not clash:
		return
	_cl_mine += 1
	_clash_bar()
	d.sfx.play("clang", -8.0, 0.04, 0.8 + 0.6 * d.lock)
	d.fx._burst(d.player.get_clash_point().lerp(d.enemy.get_clash_point(), 0.6), 6)
	d._shake = maxf(d._shake, 0.3)
	d.fx._buzz(12)


func _clash_bar() -> void:
	d.lock = clampf(0.5 + (_cl_mine - _cl_theirs) * CLASH_STEP, 0.0, 1.0)
	_cl_low = minf(_cl_low, d.lock)


## Each frame of a clash: tell the other my count, and (the decider) end it at either end of the bar or the time.
func _clash_tick(real: float) -> void:
	_cl_t += real
	_cl_send -= real
	if _cl_send <= 0.0:
		_cl_send = 0.2
		_send({"k": "cm", "n": _cl_mine, "dmg": _clash_blow()})
	if _cl_decider:
		if d.lock <= 0.0 or d.lock >= 1.0 or _cl_t >= CLASH_TIME:
			var r := "w" if _cl_mine > _cl_theirs else ("l" if _cl_mine < _cl_theirs else "d")
			_send({"k": "cend", "r": r, "rip": _clash_blow(), "n": _cl_mine})
			_clash_end(r, _cl_their_dmg)
	elif _cl_t >= CLASH_TIME + CLASH_GRACE:
		# The decider's word never came: nobody wins, and I wait for my turn.
		_clash_end("d", 0.0)


## `r`: my result, "w", "l" or "d". `their_dmg`: the blow I take when I lose.
func _clash_end(r: String, their_dmg: float) -> void:
	clash = false
	d.lock = -1.0
	d.fx._cam_release()
	print("PVP clash %s mine=%d theirs=%d" % [{"w": "won", "l": "lost", "d": "drawn"}[r], _cl_mine, _cl_theirs])
	match r:
		"w":
			if _cl_low <= float(Tune.READ.lock_close):
				d.fx._slow(0.3, 0.6)
			d.hud.banner("OVERPOWERED", Color(1.0, 0.75, 0.3), 0.8)
			d.sfx.layer("L4")
			d.fx._burst2(d.enemy.get_clash_point(), 24)
			d.enemy.play(&"stagger")
			_pvp_my_turn()
		"l":
			d.hud.banner("DRIVEN BACK", Color(1.0, 0.35, 0.25), 0.8)
			d.pvp_turn = "defend"
			d.pvp_left = 0
			_pvp_wait = 0.0
			if d.posture.pvp_new():
				d.posture.p_gain_pct(float(Tune.B1.pvp_parried_base) * float(Tune.B1.gain_perfect))
			d._hurt(clampf(their_dmg, 0.0, NET_DMG_MAX), AttackDef.Dir.OVER)
		_:
			d.hud.banner("BLADES PART", Color(1.0, 0.95, 0.8), 0.7)
			if _cl_decider:
				_pvp_my_turn()
			else:
				d.pvp_turn = "defend"
				d.pvp_left = 0
				_pvp_wait = 0.0


func _pvp_tick(delta: float) -> void:
	var real := _real(delta)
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
	if clash:
		_clash_tick(real)
		if d._bot == "pvp":
			d._need_bots()._pvp_bot()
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
		var now := float(Time.get_ticks_msec())
		var floor_ms := mini(int(Tick.TICKS.pvp_min_seen), w) * Tick.tick_ms()
		_defence_due_ms = now + clampf(lands * Tick.tick_ms() - sync.offset - now, floor_ms, left * Tick.tick_ms())
		_landed_ms = -1.0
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
		var windup := Tick.pvp_windup_ticks(sync.recent_trip)
		atk["tw"] = windup
		_pvp_cool += (windup - Tick.pvp_windup_ticks()) * Tick.TICK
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
		# The tick it was decided on. `wall` is the tick it was sent on: later by up to a frame on a slow machine.
		res["tk"] = sync.tick_now(_landed_ms if _landed_ms >= 0.0 else sim_ms(), true)
		print("PVPTICK res %s at=%d lands=%d wall=%d" % [outcome, int(res.tk), Tick.impact_tick(int(d.cur_attack.get_meta("tk")), int(d.cur_attack.get_meta("tw"))), net_tick(true)])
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
				"clash":
					if can_clash() and not clash:
						_cl_their_dmg = _net_num(m.get("dmg"), 0.0, 0.0, NET_DMG_MAX)
						clash_begin(false)
		"cm":
			if clash:
				_cl_theirs = maxi(_cl_theirs, int(_net_num(m.get("n"), 0.0, 0.0, 300.0)))
				_cl_their_dmg = _net_num(m.get("dmg"), _cl_their_dmg, 0.0, NET_DMG_MAX)
				_clash_bar()
		"cend":
			if clash and not _cl_decider:
				_cl_theirs = maxi(_cl_theirs, int(_net_num(m.get("n"), 0.0, 0.0, 300.0)))
				# The decider's result, turned round to mine.
				var theirs := str(m.get("r", "d"))
				var mine: String = {"w": "l", "l": "w"}.get(theirs, "d")
				_clash_end(mine, _net_num(m.get("rip"), _cl_their_dmg, 0.0, NET_DMG_MAX))
		"turn":
			_pvp_turn_due = true
		"dead":
			# Garlic changes hands only in a staked (zone) duel, and never more than the loser's game can take.
			var won := 0
			if d.pvp.zone:
				won = int(_net_num(m.get("gold"), 0.0, 0.0, NET_STAKE_MAX))
			Run.data.gold += won
			if d.pvp.zone and m.get("edge", false) is bool and m.get("edge", false):
				Run.add_whetstones(1)
				d.reward.whetstone = 1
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

extends "res://scripts/boss_acts.gd"
## Mac's fight (docs/MAC.md): five rounds, and nobody wins. Whatever takes the last of his health, a cut, a spell, an
## execution, only ends the round (duel.gd asks `event("fell")` before a foe falls, and `event("foe_down")` before it is
## finished). He gets up whole and quicker. After the fifth he goes home for his tea, and that ends the fight as a loss.
## So a fight with him always ends, and never in a win. Made by boss_acts.gd `for_fight`; words and numbers in data/mac.json.
##
## His health and his blows are measured against the hero who fights him (`hits`: how many plain cuts a round takes; `hurt`:
## the share of the hero's health a plain blow takes), so round one is within reach of a new player and round five is
## not easy for anybody.

const REST := 3.0

var rounds: Array = []
var at := 0
var cleared := 0
var _base_speed := 1.0
var _breath := 0.0  # between two rounds
var _home_t := -1.0  # he is off home
var _chat := 9.0
## SNOT ROCKET (mac_rocket.gd draws it): the special blow, one combo of its own.
var rocket: Node3D
var _load := false  # the next combo is the rocket
var _struck := false


func _ready() -> void:
	super()
	rounds = Content.list("mac", "rounds")
	_base_speed = d.def.speed
	rocket = (load("res://scripts/mac_rocket.gd") as GDScript).new()
	rocket.set(&"d", d)
	d.add_child.call_deferred(rocket)


func event(what: String) -> bool:
	match what:
		"windup":
			super(what)
			if _load and d.combo_i == 0:
				_load = false
				_struck = false
				rocket.call(&"begin")
				_speak(str(Content.dict("mac", "rocket").sneeze))
			return false
		"begin":
			d.gap = 0.0  # his numbers follow the hero already
			_tell_host()
			_round(0)
			return false
		"again":  # TRAINING's RESTART FIGHT: the round he is in, whole
			if _home_t < 0.0:
				_round(at)
		"fell":
			_fell()
			return true
		"foe_down":
			d.cinematic = 0.0
			d.fx._cam_release()
			return true
	if what.begins_with("swipe:"):
		return _home_t >= 0.0  # there is no cutting a man on his way home
	return super(what)


func stops(what: String) -> bool:
	return _home_t >= 0.0 and what == "dodge"


func value(what: String, v: float) -> float:
	if what == "hurt" and rocket.get(&"flying"):
		_struck = true
	return v


func _round(i: int) -> void:
	at = i
	var r: Dictionary = rounds[i]
	rocket.call(&"over", "")
	_load = false
	_pool = []
	due = combos + int(r.rocket[0])
	d.def.max_hp = roundf(float(r.hits) * d.slash_damage)
	d.def.combos = EnemyDef._combos(r.combos, float(r.hurt) * d.player_max_hp)
	d.def.enraged_combos = []
	d.e_hp = d.def.max_hp
	d.e_speed = _base_speed * float(r.speed)
	d.enraged = true  # he has rounds in place of a temper: no ENRAGED at half health, and no change of speed with it
	_chat = randf_range(7.0, 10.0)
	(load("res://scripts/mac_look.gd") as GDScript).call(&"stage", d.enemy, int(r.look))
	if d._bot != "":
		print("MAC round %d hp=%d speed=%.2f" % [i + 1, roundi(d.e_hp), d.e_speed])


## The last of his health is gone, by whatever way.
func _fell() -> void:
	if d.result != "" or _home_t >= 0.0:
		d.e_hp = maxf(d.e_hp, 1.0)
		return
	cleared = maxi(cleared, at + 1)
	_pay(at)
	d.burn = 0.0
	d.bleed = 0.0
	d.chill = 0.0
	d.e_posture = 0.0
	d.lock = -1.0
	d.cinematic = 0.0
	d.fx._cam_release()  # a burn or a spell may have done it in the execution's side view
	d.sfx.play("break", 0.0, 0.0)
	d._shake = 1.0
	d.fx._burst(d.enemy.get_clash_point(), 24)
	if d.fx.cel:
		d.fx.Fx.shockwave(d, d.fx.cel_feet(d.enemy), 2.2)  # and the jacket goes behind it
	if at + 1 >= rounds.size():
		_go_home()
		return
	_round(at + 1)
	d.ai._to_idle(REST)
	_breath = REST
	d.enemy.play(&"taunt")
	d.hud.banner(str(rounds[at].title), GOOD, 1.5)
	_speak(str(rounds[at].line))
	# He would rather have a good fight than a short one.
	if d.p_state != Duel.PState.DEAD:
		d.p_hp = minf(d.p_hp + d.player_max_hp * 0.3, d.player_max_hp)
		d.dodge_charges = d.dodge_max
		d.hud.float_text(str(Content.file("mac").orange), d.player.get_clash_point() + Vector3(0, 0.7, 0), Color(0.5, 1.0, 0.6))


## The first time a round is got through it pays, there and then.
func _pay(i: int) -> void:
	var flags: Dictionary = Run.data.flags
	if i + 1 > int(flags.get("mac_best", 0)):
		flags["mac_best"] = i + 1
		var pay := int(rounds[i].pay)
		Run.data.gold = int(Run.data.gold) + pay
		d.hud.float_text("+%d GARLIC" % pay, d.player.get_clash_point() + Vector3(0, 0.7, 0), GOOD)
	_tell_host()
	if d._bot != "":
		print("MAC cleared %d best=%d" % [i + 1, int(flags.mac_best)])


## mac.gd says something about it afterwards.
func _tell_host() -> void:
	if d.host != null:
		(d.host as Node).set_meta("mac_rounds", cleared)


func _speak(line: String) -> void:
	if line != "":
		said = line
		said_at = Time.get_ticks_msec()


func _go_home() -> void:
	var h: Dictionary = Content.dict("mac", "home")
	d.def.combos = [d.def.combos[0]]
	d.e_hp = d.def.max_hp
	_home_t = 3.2
	d.ai._to_idle(9.0)
	d.enemy.play(&"taunt")
	d.hud.banner(str(h.title), GOOD, 2.0)
	_speak(str(h.line))


func tick(delta: float) -> void:
	if rocket.get(&"flying"):
		_fly()
	if d.result != "" or d.e_state == Duel.EState.INTRO:
		return
	if d.e_state in [Duel.EState.FINISHER, Duel.EState.DEAD] or d.e_hp <= 0.0:
		_fell()  # no way here is known; if there is one, it is a round like any other
		if d.e_state in [Duel.EState.FINISHER, Duel.EState.DEAD]:
			d.fx._restore_time()
			d.ai._to_idle(REST)
	if _home_t >= 0.0:
		d.ai._to_idle(9.0) if d.e_state != Duel.EState.IDLE else d.set(&"e_timer", 9.0)
		var was := _home_t
		_home_t -= delta
		if was > 0.45 and _home_t <= 0.45:
			d.enemy.play(&"strike", AttackDef.Dir.OVER, 0.25)
			d.sfx.play("whoosh", 0.0)
		if _home_t < 0.0:
			_home_t = 0.0
			_good_night()
		return
	if _breath > 0.0:
		_breath -= delta
		return
	if d.e_state == Duel.EState.IDLE and not _load and combos >= due and rocket.call(&"ready_to_fly") and d.pvp.is_empty():
		due = combos + 1 + int(rounds[at].rocket[1])
		_load = true
		_next(Content.dict("mac", "rocket").combo)
	_chat -= delta
	if _chat <= 0.0 and d.e_state == Duel.EState.IDLE:
		_chat = randf_range(12.0, 18.0)
		_speak(str((Content.list("mac", "taunts")[at] as Array).pick_random()))


## The rocket goes by the blow's own clock; how the blow ended says how the flight does.
func _fly() -> void:
	if d.e_state == Duel.EState.WINDUP and d.cur_attack != null and d.cur_attack.slam:
		rocket.call(&"follow")
		return
	var w: Dictionary = Content.dict("mac", "rocket")
	var how := "hit" if _struck else ("miss" if d.e_state in [Duel.EState.RECOVER, Duel.EState.OPEN] and d.e_hp > 0.0 and d.e_timer > 0.0 else "")
	if d.e_state == Duel.EState.OPEN and d.open_reason != "winded":
		how = "down"  # an arrow, frost or a surge: shot out of the sky
	rocket.call(&"over", how)
	if d._bot != "":
		print("MAC rocket %s" % (how if how != "" else "broken off"))
	if how == "miss" and d.e_state == Duel.EState.OPEN:
		d.e_timer = maxf(d.e_timer, float(w.open))
		d.reward.open_span = d.e_timer
	if how != "":
		_speak(str((w[how] as Array).pick_random()))


## One tap on the head with a newspaper. Nothing worn, drunk or set in TRAINING turns it: it is not a blow, it is bedtime.
func _good_night() -> void:
	d.p_hp = 0.0
	d.p_state = Duel.PState.DEAD
	d.blocking = false
	d.player.play(&"death")
	d.enemy.play(&"victory")
	d.sfx.layer("L5")
	d._shake = 1.4
	d.fx._burst(d.player.get_clash_point() + Vector3(0, 0.4, 0), 20)
	d.hud.banner("BONK", GOOD, 1.2)
	d.fx._slow(0.3, 1.0)
	if d._bot != "":
		print("MAC home time")
	d._end("lose")

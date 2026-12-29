extends RefCounted
## Mac's test (tools/check.js `mac`): `--autoplay=gather --mac --mac-bot=ways|play|show`. Loaded by mac.gd only with the argument.
## Walks the hero up to him, presses FIGHT and tries to beat him. `ways`: each round is ended in another way a foe can lose the
## last of its health, and the hero cannot be hurt, so all five rounds go by and the end comes; `play`: the duel robot fights
## him fairly; `rocket`: SNOT ROCKET four times: let through, dodged, shot down and
## broken off by the end of the round; `show`: as `ways`, but each round is held for a picture. Prints "MACBOT ..." lines and, last, "MACBOT end".

const WAYS := ["cut", "execution", "surge", "burn", "bare"]

var mac: RefCounted
var ow: Overworld
var mode := ""
var _state := ""
var _t := 0
var _next := 0
var _last := -1
var _gold := 0


func _init(owner_mac: RefCounted, how: String) -> void:
	mac = owner_mac
	ow = mac.ow
	mode = how
	if ow.bots != null:
		ow.bots.jambot = self
	Engine.time_scale = 1.0


func dir(_delta: float) -> Vector3:
	return Vector3.ZERO


func duel_done(_won: bool, _d: Variant) -> void:
	pass


## Once a second on the land (mac.gd tick).
func tick() -> void:
	_t += 1
	var qf: RefCounted = ow.duels.qfoes
	var him: Array = (qf.ents if qf != null else []).filter(func(e: Dictionary) -> bool: return e.quest == "mac" and is_instance_valid(e.node))
	match _state:
		"":
			_put(Vector3(mac.SPOT.x, 0.0, mac.SPOT.y - 2.0))
			_state = "wait"
		"wait":
			if not him.is_empty() and _t > (6 if mode == "show" else 3) and him[0].node.get("_mj") != null and him[0].node.get("_mj").get("_taken") == true:
				_put(him[0].pos + Vector3(0, 0, -2.0))
				_state = "meet"
			elif _t > 30:
				print("MACBOT fail he never stood")
				_over()
		"meet":
			_state = "view"
			if mode == "show":
				print("MACBOT view")
				await ow.get_tree().create_timer(4.0, true, false, true).timeout
			_gold = int(Run.data.gold)
			print("MACBOT meet near=%s prompt=%s free=%s slate=%s" % [ow.near.get("id", ""), ow.prompt(), ow.mover.is_free(him[0].pos), is_instance_valid(mac._slate)])
			_state = "duel"
			ow.interact()
			if ow.duel == null:
				print("MACBOT fail no duel")
				_over()
				return
			ow.get_tree().process_frame.connect(_frame)
		"duel":
			_state = "after"
		"after":
			print("MACBOT after standing=%d best=%d fell=%d won=%d gold=%d home=%s slate=%s" % [him.size(), mac.best(), int(Run.data.tally.get("fell", {}).get("mac", 0)),
				int(Run.data.tally.get("foe", {}).get("mac", 0)), int(Run.data.gold) - _gold, ow.hero_pos.distance_to(Land.START) < 6.0, mac._chalk.text.replace("\n", "|") if is_instance_valid(mac._chalk) else "away"])
			_over()


func _over() -> void:
	_state = "over"
	print("MACBOT end")
	ow.get_tree().quit()


func _put(p: Vector3) -> void:
	p.y = Land.walk_height(p.x, p.z)
	ow.hero_pos = p
	ow.hero.position = p
	ow._last_safe = p
	ow.hero_yaw = PI
	ow.cam_yaw = PI
	ow.mover.reset_motion()
	ow.terrain._update_chunks(true)


func _frame() -> void:
	var d: Duel = ow.duel
	if d == null or not is_instance_valid(d):
		ow.get_tree().process_frame.disconnect(_frame)
		return
	if mode == "play" or d.law == null or d.result != "" or not d.started or d.e_state == Duel.EState.INTRO:
		return
	if d.law._home_t < 0.0:
		d.p_hp = d.player_max_hp
	if mode in ["rocket", "sky"]:
		_rocket(d)
		return
	var now := Time.get_ticks_msec()
	if d.law.at != _last:
		_last = d.law.at
		_next = now + (7000 if mode == "show" else 1500)
		if mode == "show":
			d.get_tree().create_timer(1.6 if _last else 0.1, true, false, true).timeout.connect(func() -> void: print("MACBOT round %d" % (_last + 1)))
	if now < _next or d.law._home_t >= 0.0:
		return
	_next = now + 60000
	var way: String = WAYS[_last]
	print("MACBOT try %s in round %d" % [way, _last + 1])
	match way:
		"cut":
			d._damage_enemy(d.e_hp + 1.0)
		"execution":
			d._damage_enemy(d.e_hp + 1.0, true)
			d.cinematic = 1.0
			d._finish()
		"surge":
			d.e_hp = 1.0
			d.super_meter = 100.0
			d.p_state = Duel.PState.READY
			d.input_super()
		"burn":
			d.e_hp = 0.5
			d.burn = 3.0
		"bare":
			d.e_hp = 0.0
			d.e_state = Duel.EState.FINISHER


## Nothing but the rocket: let through, dodged, shot down, and cut short by the last of his health. `sky` stops at four places for a picture.
var _flights := 0
var _up := false
var _held := -1
var _left_open := 0.0
func _rocket(d: Duel) -> void:
	var r: Node3D = d.law.rocket
	d.mana = 0.0  # the duel robot has ideas of its own
	d.super_meter = 0.0
	d.shots = 0
	if _flights < 3 or not r.get(&"flying"):
		d.e_hp = d.def.max_hp  # nor may it end the round
	if not r.get(&"flying"):
		Engine.time_scale = 1.0
		if _up:
			_up = false
			_flights += 1
			_left_open = d.e_timer if d.e_state == Duel.EState.OPEN else 0.0
			_held = -1
			_next = Time.get_ticks_msec() + 700
		elif _next > 0 and Time.get_ticks_msec() > _next:
			_next = 0
			print("MACBOT flight %d hits=%d open=%.1f his=%s plane=%s round=%d" % [_flights, int(d.stats.hits_taken), _left_open, d.enemy.visible, r.plane.visible, d.law.at + 1])
			if _flights >= 4:
				print("MACBOT end")
				ow.get_tree().quit()
		d.law.due = 0 if _next == 0 else 999
		return
	_up = true
	d.dodge_charges = 0.0
	Engine.time_scale = 0.12 if _flights == 1 and d.e_timer < 0.8 else 1.0  # a slow machine draws two frames a second: the dodge needs one in time
	var u := 1.0 - d.e_timer / d.windup_total
	if mode == "sky":
		for i in 4:
			if _held < i and u >= [0.31, 0.6, 0.86, 0.95][i]:
				_held = i
				print("MACBOT sky %d" % i)
				d.get_tree().paused = true
				d.get_tree().create_timer(2.5, true, false, true).timeout.connect(func() -> void: d.get_tree().paused = false)
				return
	if _flights == 1 and d.e_timer < 0.14 and d.p_state == Duel.PState.READY:
		d.dodge_charges = d.dodge_max
		d.input_dodge(1)
	elif _flights == 2 and u > 0.6 and d.p_state == Duel.PState.READY:
		d.blocking = false
		d.shots = 1
		d.input_ranged()
	elif _flights == 3 and u > 0.7:
		d._damage_enemy(d.e_hp + 1.0)

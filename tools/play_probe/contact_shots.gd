extends Node
## tools/contact_shots.py's hand (never in the game): plays each cut of the hero's weapon, and two of the foe's, in a real
## duel at a fixed step of 1/120 s, and stops everything at chosen moments of each for a picture: SHOT <blow>-<n>.

const WHEN := [-0.04, 0.0, 0.1, 0.3]  # seconds from the drawn contact; a foe's first picture is its windup, held
var d: Duel
var _held := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	run.call_deferred()


func _process(_delta: float) -> void:
	if _held:
		Engine.time_scale = 0.0


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func hold(name_: String) -> void:
	_held = true
	get_tree().paused = true
	await frames(2)
	print("SHOT ", name_)
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 1500:
		await get_tree().process_frame
	_held = false
	get_tree().paused = false
	Engine.time_scale = 1.0


func film(who: Node, acts: Array, name_: String, first := 0) -> void:
	while StringName(who.get(&"_action")) not in acts:
		await get_tree().process_frame
	var n := first
	var t := float(who.get(&"_since"))
	var at := float((who.get(&"_key") as Dictionary).at)
	while n < WHEN.size():
		if t >= at + float(WHEN[n]) - 0.004:
			await hold("%s-%d" % [name_, n])
			n += 1
		await get_tree().process_frame
		t += get_process_delta_time()


func run() -> void:
	while get_tree().current_scene == null or not get_tree().current_scene is Duel:
		await get_tree().process_frame
	d = get_tree().current_scene as Duel
	while not d.started or d.e_state == Duel.EState.INTRO:
		await get_tree().process_frame
	d._base_time = 1.0
	d.def.max_hp = 100000.0
	d.player_max_hp = 1000.0
	d.def.enraged_combos = []
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only-blows="):
			only = a.trim_prefix("--only-blows=")
	# Long enough for the figures' pieces to arrive.
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 9000 or d.player.find_child("MJWeapon", true, false) == null:
		d.ai._open(5.0, "winded")
		await get_tree().process_frame
	if "stand" in only.split(","):
		await frames(90)
		await hold("stand-1")
	for v: Array in [["L", Vector2.LEFT], ["R", Vector2.RIGHT], ["U", Vector2.UP], ["D", Vector2.DOWN]]:
		if only != "" and v[0] not in only.split(","):
			continue
		_fresh()
		d.ai._open(9.0, "winded")
		await frames(110)
		d.input_swipe(v[1] * 100.0)
		await film(d.player, [&"slash"], "cut" + v[0])
	for dir in 4:
		if only != "" and "f" + "LROT"[dir] not in only.split(","):
			continue
		_fresh()
		d.ai._to_idle(0.05)
		d.def.combos = [[AttackDef.make(dir, 1.0, 5.0, "")]]
		while d.e_state != Duel.EState.WINDUP or d.enemy.get(&"_action") != &"windup" or float(d.enemy.get(&"_since")) < 0.66:
			await get_tree().process_frame
		await hold("foe%s-0" % "LROT"[dir])
		await film(d.enemy, [&"strike"], "foe" + "LROT"[dir], 1)
	print("SHOTSDONE")


func _fresh() -> void:
	d.p_hp = d.player_max_hp
	d.e_hp = d.def.max_hp
	d.e_posture = 0.0
	d.super_meter = 0.0
	d.slash_seq.clear()
	d.hit_combo = 0

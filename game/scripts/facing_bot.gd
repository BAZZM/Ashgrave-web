extends RefCounted
## ---- Facing test (tools/check.js scenario `duel-facing`): `--autoplay=gather --facing-test=WEAPON`. With that
## weapon the hero wins a real land duel with the family's own killing blow, stands, then walks off with the game's own
## movement (_move_hero). Prints how far the drawn figure is turned from the way the hero faces, as
## "FACING <weapon> cut=<deg> stood=<deg> walked=<deg> swept=<deg>": as the duel hands back to the land, after a second
## of standing, after a second of walking, and the most left over when the blow is cut short at any point of it by the
## victory pose and the hero then walks (a sweep on the figure's own clock). "FACING done" at the end, "FACING fail ..." if a case cannot be set up.

const FOES := ["thrall", "bandit"]

var bots
var ow
var id := ""


func _init(owner_bots, owner_world, weapon: String) -> void:
	id = weapon
	bots = owner_bots
	ow = owner_world


## The turn of the figure's root bone from its rest, in degrees: nothing but a spinning cut should ever turn it. The
## largest of the clip skeleton's, the drawn model's and the whole figure's.
func _turned() -> float:
	var most := 0.0
	for s: Skeleton3D in ow.hero.find_children("*", "Skeleton3D", true, false):
		var b := s.find_bone("root")
		if b >= 0:
			most = maxf(most, rad_to_deg(s.get_bone_pose_rotation(b).angle_to(s.get_bone_rest(b).basis.get_rotation_quaternion())))
	# A cut's turn of the whole figure (rig_clips.gd MOVESETS `turn`) must be over too.
	var rig := ow.hero.get(&"_rig") as Node3D
	return most if rig == null else maxf(most, absf(rad_to_deg(angle_difference(rig.rotation.y, PI))))


func _wait(secs: float) -> void:
	await ow.get_tree().create_timer(secs).timeout


func _tick(secs: float) -> void:
	for i in roundi(secs * 60.0):
		ow.hero.tick(1.0 / 60.0)


func _sweep() -> float:
	var most := 0.0
	ow.hero.manual_clock = true
	for i in 24:
		ow.hero.set_walk(0.0)
		ow.hero.play(&"finisher", 1, 0.1)
		_tick(0.05 * (i + 1))
		ow.hero.play(&"victory")
		_tick(0.4)
		ow.hero.play(&"idle")
		ow.hero.set_walk(1.0)
		_tick(0.5)
		most = maxf(most, _turned())
	ow.hero.set_walk(0.0)
	ow.hero.manual_clock = false
	return most


func run() -> void:
	Engine.time_scale = 1.0
	ow._bot = "facingtest"  # no foe starts a fight of its own
	if not Run.data.inventory.has(id):
		Run.data.inventory.append(id)
	Run.equip(id)
	ow.hero.configure(FighterVisual.hero_cfg())
	var guard := 0
	while not ow.hero._ap.has_animation(&"2H_Melee_Attack_Spin") and guard < 900:
		guard += 1
		await bots._ar_frame()
	var foe := {}
	for at: Vector3 in bots._qb_spots(FOES):
		bots._ar_put(at)
		await bots._ar_ready(at)
		await bots._qb_frames(8)
		foe = bots._qb_foe(FOES)
		if not foe.is_empty():
			break
	if foe.is_empty() or guard >= 900:
		print("FACING fail %s foe=%s clips=%s" % [id, not foe.is_empty(), guard < 900])
		return
	bots._ar_put(foe.pos + Vector3(0, 0, 3.0))
	await bots._qb_frames(2)
	ow.duels._start_duel(foe)
	var d: Duel = ow.duel
	await _wait(1.0)
	while is_instance_valid(d) and d.e_state == Duel.EState.INTRO:
		await bots._ar_frame()
	if not is_instance_valid(d):
		print("FACING fail %s the duel ended early" % id)
		return
	d.others.clear()
	# The figure is stepped here, no more than a 60 fps frame at a time: a slow test machine's long frames would run the
	# blow to its end before the victory pose, where a player's machine cuts it short.
	ow.hero.manual_clock = true
	d._finish()
	while ow.duel != null:
		await bots._ar_frame()
		ow.hero.tick(minf(ow.get_process_delta_time(), Engine.time_scale / 60.0 * 4.0))
	ow.hero.manual_clock = false
	var cut := _turned()
	await _wait(1.0)
	var stood := _turned()
	for i in 60:
		bots._ar_step(1.0 / 60.0, Vector2(0, -1))
		await bots._ar_frame()
	var walked := _turned()
	# The duel took the family's moves off the hero with the fight; the sweep is of the same blow.
	ow.hero.moveset = str(Items.info(id).family)
	print("FACING %s family=%s cut=%.0f stood=%.0f walked=%.0f swept=%.0f" % [id, ow.hero.moveset, cut, stood, walked, _sweep()])
	print("FACING done")

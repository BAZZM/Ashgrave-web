extends Node
## tools/contact_probe.py's timekeeper (never in the game): plays one real duel at the clock's own speed and writes down,
## for each blow, when the picture shows contact and when the game does the rest. Contact is the end of the clip's strike
## section (RigVisual `_key.at` seconds after `play`), read off the running figure; the blade's own nearest point is beside
## it. Two clocks: game (stretched by hit-stop and slow motion) and real (what the eye sees).

var gt := 0.0
var d: Duel
var rows: Array = []
var watch: Dictionary = {}
var fam := ""


func _ready() -> void:
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()


func _process(delta: float) -> void:
	gt += delta
	if d == null or not is_instance_valid(d) or watch.is_empty():
		return
	var w := watch
	var rt := Time.get_ticks_usec() / 1e6
	var now := [gt, rt]
	var who: Node = d.enemy if w.foe else d.player
	var act := StringName(who.get(&"_action"))
	var since := float(who.get(&"_since"))
	if act in w.acts and not w.has("begin") and since <= delta + (0.011 if act != &"parry" else 0.08):
		w.begin = now
	if w.has("begin") and not w.has("contact"):
		if act in w.acts:
			if since >= float((who.get(&"_key") as Dictionary).at) - 0.002:
				w.contact = now
		else:
			w.cut_short = now
			w.contact = now
	if w.has("begin"):
		var whom: Node3D = d.player if w.foe else d.enemy
		_shape(w, who, whom)
		var tip := _tip_of(who)
		var g := Vector2(tip.x - whom.global_position.x, tip.z - whom.global_position.z).length()
		if w.has("contact") and not w.has("reach") and tip != Vector3.INF:
			# Where the blade is at contact, as (sideways, up, forward) from the one who swings, in metres.
			var b := (who as Node3D).global_basis.orthonormalized().inverse() * (tip - (who as Node3D).global_position)
			w.reach = [snappedf(b.x, 0.01), snappedf(b.y, 0.01), snappedf(-b.z, 0.01)]
			w.short = snappedf(g, 0.01)
		if tip != Vector3.INF and g < float(w.get("near", 99.0)):
			w.near = g
			w.nearest = now
	if not w.has("score") and (d.p_hp < float(w.php) - 0.01 if w.foe else d.e_hp < float(w.ehp) - 0.01):
		w.score = now
	if not w.has("parry") and int(d.stats.parries) > int(w.par):
		w.parry = now
	if not w.has("freeze") and Engine.time_scale < 0.2:
		w.freeze = now
	var other: Node = d.player if w.foe else d.enemy
	var oa := StringName(other.get(&"_action"))
	if not w.has("react") and oa in [&"hit", &"death", &"stagger", &"guard"] and float(other.get(&"_since")) <= delta + 0.011:
		w.react = now
	if not w.has("sparks") and (d.sparks.emitting or d.sparks2.emitting):
		w.sparks = now
	if Engine.time_scale < 0.2:
		w.stop = float(w.get("stop", 0.0)) + (rt - float(w.get("rt", rt)))
	w.rt = rt


func see(what: String, foe: bool, acts: Array) -> void:
	d.sparks.emitting = false
	d.sparks2.emitting = false
	watch = {"what": what, "foe": foe, "acts": acts, "php": d.p_hp, "ehp": d.e_hp, "par": d.stats.parries, "asked": [gt, Time.get_ticks_usec() / 1e6]}


func keep(more := {}) -> void:
	watch.erase("rt")
	watch.family = fam
	watch.merge(more)
	rows.append(watch)
	print("CONTACT ", JSON.stringify(watch))
	watch = {}


func real(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
	await get_tree().process_frame  # a key press comes before the figures' own frame, and so must this


func fresh() -> void:
	d.fx._restore_time()
	d.p_hp = d.player_max_hp
	d.e_hp = d.def.max_hp
	d.e_posture = 0.0
	d.shield = d.shield_max
	d.enraged = false
	d.super_meter = 0.0
	d.slash_seq.clear()


func blow(dir: int, flags: String, how: String) -> void:
	await real(0.35)
	fresh()
	d.ai._to_idle(0.05)
	d.def.combos = [[AttackDef.make(dir, 1.0, 5.0, flags)]]
	see("%s %s%s" % [how, "LROT"[dir], flags], true, [&"strike", &"leap"])
	while d.e_state != Duel.EState.WINDUP:
		await get_tree().process_frame
	var out := {"window": d.window(), "perfect": d.perfect_window(), "windup": d.windup_total}
	var done := false
	while d.e_state == Duel.EState.WINDUP:
		if how == "perfect" and d.e_timer <= d.perfect_window() * 0.6 and not done:
			done = true
			see("%s %s%s" % [how, "LROT"[dir], flags], false, [&"parry"])
			d.input_swipe([Vector2.LEFT, Vector2.RIGHT, Vector2.UP][dir] * 100.0)
		elif how == "block" and not d.blocking and d.e_timer < 0.5:
			d.input_block(true)
		await get_tree().process_frame
	out.due = [gt, Time.get_ticks_usec() / 1e6]
	await real(0.45)
	if how == "block":
		d.input_block(false)
	keep(out)


func run() -> void:
	while get_tree().current_scene == null or not get_tree().current_scene is Duel:
		await get_tree().process_frame
	d = get_tree().current_scene as Duel
	while not d.started or d.e_state == Duel.EState.INTRO:
		await get_tree().process_frame
	d._base_time = 1.0
	Engine.time_scale = 1.0
	fam = d.family
	d.def.max_hp = 100000.0
	d.player_max_hp = 1000.0
	d.def.enraged_combos = []
	for dir in [0, 1, 2, 3]:
		await blow(dir, "", "hit")
	await blow(2, "h", "hit")
	await blow(3, "hs", "hit")
	await blow(0, "", "block")
	for dir in [0, 1, 2]:
		await blow(dir, "", "perfect")
	# The hero's own cuts on an open foe, one at a time; then a chain ender; then a cut on a guard.
	for v: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		await real(0.4)
		fresh()
		d.ai._open(5.0, "winded")
		d.hit_combo = 0
		await real(0.2)
		see("cut " + Duel.swipe_letter(v), false, [&"slash"])
		d.input_swipe(v * 100.0)
		await real(0.7)
		keep({"lock": d.slash_lock, "swing": float(d._wf().swing)})
	await real(0.3)
	fresh()
	d.ai._open(6.0, "winded")
	for v: Vector2 in Array(Duel.COMBOS[0].seq).map(func(l): return {"L": Vector2.LEFT, "R": Vector2.RIGHT, "U": Vector2.UP, "D": Vector2.DOWN}[l]):
		while d.p_state != Duel.PState.READY:
			await get_tree().process_frame
		see("ender " + str(Duel.COMBOS[0].name), false, [&"slash"])
		d.input_swipe(v * 100.0)
	await real(0.7)
	keep()
	fresh()
	d.ai._to_idle(3.0)
	await real(0.4)
	see("guarded R", false, [&"slash"])
	d.input_swipe(Vector2.RIGHT * 100.0)
	await real(0.6)
	keep()
	# The surge: each of its cuts as a blow of its own (duel_arts.gd `cuts`).
	fresh()
	d.ai._to_idle(3.0)
	await real(0.4)
	d._surge_art()
	d.super_meter = 100.0
	var cuts := 4 if fam == "twin" else 1
	for n in cuts:
		see("surge %d" % (n + 1) if cuts > 1 else "surge", false, [&"finisher", &"slash"])
		if n == 0:
			d.input_super()
		if n == cuts - 1:
			await real(0.7)
		while not watch.has("sparks") or Engine.time_scale < 0.2:
			await get_tree().process_frame
		keep()
	# An execution that does not kill, then the killing blow.
	fresh()
	d.ai._open(5.0, "posture")
	await real(0.4)
	see("execution", false, [&"slash", &"finisher"])
	d.input_swipe(Vector2.RIGHT * 100.0)
	await real(1.4)
	keep()
	fresh()
	d.fx._cam_release()
	d.ai._open(5.0, "winded")
	await real(0.2)
	d.e_hp = 1.0
	d.input_swipe(Vector2.RIGHT * 100.0)
	await real(0.6)
	see("finish", false, [&"finisher", &"slash"])
	watch.ehp = -1.0
	while d.p_state != Duel.PState.READY:
		await get_tree().process_frame
	d.input_swipe(Vector2.RIGHT * 100.0)
	await real(1.4)
	keep()
	print("CONTACTDONE")
	get_tree().quit()


## Where the blade is against the body it is meant for, and in the hands that hold it, each frame of a blow. `gap`: from
## the blade's own line to the middle of the other body at contact, in metres (about 0.4 touches; `best` the nearest it ever came, `best_at` when);
## `off`: the most the second hand leaves the haft (two-handed families), `arm`: the least from the blade to a forearm.
## `line`: the blade's root and tip at contact in the swinger's own frame, its step and aim taken out (rig_clips.gd `hits`).
func _shape(w: Dictionary, who: Node, whom: Node3D) -> void:
	var b := _blade(who)
	if b.is_empty():
		return
	var up := float(whom.global_basis.get_scale().y) * 1.7
	var mid := whom.global_position
	var g := Geometry3D.get_closest_points_between_segments(b[0], b[1], mid + Vector3.UP * 0.25, mid + Vector3.UP * up)
	var gap := g[0].distance_to(g[1])
	if gap < float(w.get("best", 99.0)):
		w.best = snappedf(gap, 0.01)
		w.best_at = gt
	var sk: Skeleton3D = b[3]
	var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.l")).origin
	var held := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.r")).origin
	var haft := Geometry3D.get_closest_point_to_segment(hand, b[2], b[4])
	var path: Array = w.get_or_add("path", [])
	var arm := 99.0
	for side: String in ["l", "r"]:
		var p := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("lowerarm." + side)).origin
		var q := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand." + side)).origin
		var c := Geometry3D.get_closest_points_between_segments(b[0].lerp(b[1], 0.35), b[1], p, q)
		arm = minf(arm, c[0].distance_to(c[1]))
	path.append([snappedf(gt - float(w.begin[0]), 0.001), snappedf(gap, 0.01), snappedf(hand.distance_to(haft), 0.01), snappedf(arm, 0.01), snappedf(b[1].y - (who as Node3D).global_position.y, 0.01),
			snappedf(held.distance_to(Geometry3D.get_closest_point_to_segment(held, b[2], b[4])), 0.01), String(who.get(&"_action"))])
	if w.has("contact") and not w.has("gap"):
		w.gap = snappedf(gap, 0.01)
		w.along = snappedf(b[0].distance_to(g[0]) / maxf(b[0].distance_to(b[1]), 0.01), 0.01)
		var f := (who as Node3D).global_transform.affine_inverse()
		var rig := who.get(&"_rig") as Node3D
		var step := Vector3(rig.position.x, 0.0, rig.position.z)
		var aim := Basis(Vector3.UP, -deg_to_rad(float(who.get(&"_aim"))))
		w.line = [aim * (f * b[0] - step), aim * (f * b[1] - step)].map(func(v: Vector3): return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(-v.z, 0.01)])
		var t := f * mid
		w.target = [snappedf(t.x, 0.01), snappedf(-t.z, 0.01)]
		w.step = snappedf(step.length(), 0.01)
		w.turned = snappedf(rad_to_deg(wrapf(rig.rotation.y - PI, -PI, PI)), 0.1)
		w.size = snappedf((who as Node3D).global_basis.get_scale().x, 0.01)


## [root, tip, butt, skeleton] of the drawn blade in the world, by the weapon's own row (models/weapons.json).
func _blade(who: Node) -> Array:
	var mj := who.get(&"_mj") as Node
	var hold := who.find_child("MJWeapon", true, false) as Node3D
	if mj == null or hold == null or not mj.get(&"_msk") is Skeleton3D:
		return []
	var row: Dictionary = mj.get(&"_wrow")
	var at := func(v: Array) -> Vector3: return Vector3(v[0], v[1], v[2])
	var g: Vector3 = at.call(row.grip)
	var ax: Vector3 = (at.call(row.axis) as Vector3).normalized()
	var root := g
	var tip := g + ax * float(row.tip)
	if row.has("point"):
		root = at.call(row.root)
		tip = at.call(row.point)
	# What hangs on a bone follows it only when the frame ends: the bone itself is asked.
	var sk: Skeleton3D = mj.get(&"_msk")
	var att: Node = hold
	while not att is BoneAttachment3D:
		att = att.get_parent()
	var pose := sk.global_transform * sk.get_bone_global_pose(sk.find_bone((att as BoneAttachment3D).bone_name))
	var at_hand := pose * ((att as Node3D).global_transform.affine_inverse() * hold.global_transform)
	var butt := at_hand * (g - ax * float(row.butt))
	if str(d.family) == "chain" and who == d.player:
		return [butt, at_hand * tip, butt, sk, at_hand * tip]  # it strikes with either end
	return [at_hand * root, at_hand * tip, butt, sk, at_hand * (g + ax * float(row.tip) * 0.6)]


var _blades := {}

## The drawn blade's far end (as probe.gd finds it).
func _tip_of(who: Node) -> Vector3:
	if not is_instance_valid(who):
		return Vector3.INF
	var row: Array = _blades.get(who.get_instance_id(), [])
	if row.is_empty() or not is_instance_valid(row[0]):
		row = []
		var hold := who.find_child("MJWeapon", true, false) as Node3D
		var far := 0.0
		if hold != null:
			for m: MeshInstance3D in hold.find_children("*", "MeshInstance3D", true, false):
				var box := m.mesh.get_aabb()
				for ax in 3:
					for side in [0.0, 1.0]:
						var p := box.get_center()
						p[ax] = box.position[ax] + box.size[ax] * side
						var away := (m.global_transform * p).distance_to(hold.global_position)
						if away > far:
							far = away
							row = [m, p]
		if row.is_empty():
			return Vector3.INF
		_blades[who.get_instance_id()] = row
	return (row[0] as Node3D).global_transform * (row[1] as Vector3)

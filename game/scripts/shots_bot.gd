extends RefCounted
## ---- Shots on the land (tools/check.js scenario `shots`): `--autoplay=gather --shots-test`. The hero looses arrows at the ground,
## a trunk and foes stood for it, is shot at by an archer and a caster, takes a foe's wound into a duel, slips out of it and is
## caught again, all in real frames with overworld_shots.gd's own rules. Prints "SHOTS <name> ok=" and "SHOTS done".
## `--shots-show=NAME` stands one of the pictures instead (draw, hand, bows, foes, cast, slip, others) and holds it.

const WHERE := Vector3(70, 0, 30)

var bots
var ow
var s
var made: Array = []
var _q := 1  # how many messages the other player has sent


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("SHOTS %s ok=%s %s" % [name, ok, kv])


func _frame() -> void:
	await ow.get_tree().process_frame


## Frames until `done` or `secs` of game time.
func _until(done: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if done.call():
			return true
		await _frame()
		t += ow.get_process_delta_time()
	return done.call()


func _put(p: Vector3) -> void:
	bots._ar_put(p)
	await bots._ar_ready(p)
	bots._ar_put(p)


func _foe(wild: String, at: Vector3, biome := "") -> Dictionary:
	at.y = Land.walk_height(at.x, at.z)
	var e := {"type": "foe", "kind": "wild", "id": "shots_%d" % made.size(), "wild": wild, "pos": at, "home": at, "node": null,
		"biome": biome if biome != "" else Land.biome(at.x, at.z), "label": str(Land.FOES[wild].name)}
	made.append(e)
	ow._chunks[ow.terrain._chunk_of(at)].ents.append(e)
	ow._collect_ents()
	return e


## Everything that lives in the land round the hero, away: only what the test stands there is there.
func _clear() -> void:
	for k in ow._chunks:
		for e in ow._chunks[k].ents.duplicate():
			if e.type in ["foe", "beast"]:
				if e.node != null:
					(e.node as Node).queue_free()
					e.node = null
				ow._chunks[k].ents.erase(e)
	ow._collect_ents()
	s.clear()
	s.lost = 0.0


## The nearest spot to `p` with `r` of open flat ground in front of it (toward -Z).
func _open(p: Vector3, r: float) -> Vector3:
	for i in 400:
		var a := i * 2.4
		var q := p + Vector3(cos(a), 0, sin(a)) * sqrt(i) * 1.6
		q.y = Land.walk_height(q.x, q.z)
		if ow.terrain._blocked(q):
			continue
		var t := q + Vector3(0, 0, -r)
		t.y = Land.walk_height(t.x, t.z)
		var side := q + Vector3(5, 0, -r)
		side.y = Land.walk_height(side.x, side.z)
		if not ow.terrain._blocked(t) and absf(t.y - q.y) < 1.0 and s.open(q + Vector3(0, 1.3, 0), t + Vector3(0, 1.3, 0)) and s.open(q + Vector3(0, 1.3, 0), side + Vector3(0, 1.3, 0)):
			return q
	return p


## A shot at a point, drawn for `secs`.
func _shoot(at: Vector3, secs: float) -> void:
	s.begin()
	await _until(func(): return s.held >= secs, secs + 2.0)
	if s.held < 0.0:
		return
	var from: Vector3 = s._hand()
	s.held = -1.0
	var d := at - from
	var t := Vector2(d.x, d.z).length() / float(s._stat("speed"))
	s._fire(from, Vector3(d.x / t, d.y / t + float(s._stat("drop")) * t * 0.5, d.z / t).normalized(), clampf(secs / float(s._stat("draw")), 0.0, 1.0))


## A duel has begun, and its robot stands idle at a player's pace: it would win the fight before the test is done with it.
func _joined() -> void:
	await _until(func(): return ow.duel != null and ow.duel.started, 6.0)
	if ow.duel != null:
		ow.duel._bot = ""
		ow.duel._base_time = 1.0
		Engine.time_scale = 1.0


## Out of the duel, whatever the duel's own robot is in the middle of.
func _slip(d) -> void:
	for i in 10:
		if ow.duel == null:
			return
		d.input_slip()
		await _until(func(): return ow.duel == null, 3.0)


func _landed() -> bool:
	return s.flying.is_empty()


func run() -> void:
	var show := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots-show="):
			show = a.trim_prefix("--shots-show=")
	Engine.time_scale = 1.0
	bots._ar_on = false  # the land runs as it does for a player
	ow._bot = ""
	Run.data.tutorial_done = true
	Run.data.settings["hints_off"] = true
	if not "hunters_bow" in Run.data.inventory:
		Run.data.inventory.append("hunters_bow")
	Run.equip("hunters_bow")
	Run.data.mats["arrow"] = 60
	for sk in ["archery", "agility", "guard", "blade", "vitality"]:
		Run.data.skills[sk] = Craft.xp_for(6)
	await _put(WHERE)
	if not await _until(func(): return ow.shots != null, 10.0):
		_say("loaded", false)
		print("SHOTS done")
		return
	s = ow.shots
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--butts-board="):
			await (load("res://scripts/butts_board_bot.gd") as GDScript).new(self).run(a.trim_prefix("--butts-board="))
			return
	if "--butts" in OS.get_cmdline_user_args():
		await (load("res://scripts/butts_bot.gd") as GDScript).new(self).run()
		return
	_say("loaded", true)
	_clear()
	var here := _open(WHERE, 24.0)
	await _put(here)
	_clear()
	await _until(func(): return false, 1.1)
	if show != "":
		await _show(show, here)
		return
	await _arrows(here)
	await _in_hand(here)
	await _wounds(here)
	await _foes(here)
	await _bows(here)
	await _tricks(here)
	await _slips(here)
	await _others(here)
	print("SHOTS done")


func _arrows(here: Vector3) -> void:
	_say("strength", s.strength(1.0) == 1.0 and s.strength(0.5) < 0.45 and s.strength(0.0) == 0.0, "half=%.2f" % s.strength(0.5))
	var plain: float = s.damage()
	Run.data.upgrades["hunters_bow"] = 2
	var better: float = s.damage()
	Run.data.upgrades.erase("hunters_bow")
	_say("rank", better > plain * 1.25, "damage=%.1f rank2=%.1f" % [plain, better])
	# At the ground far off: it arcs, sticks, and comes back to the bag when walked over.
	var bag := Run.mat("arrow")
	await _shoot(here + Vector3(0, 0, -22), 1.05)
	var top := -INF
	var line := -INF
	var seen := 0
	while not _landed():
		if not s.flying.is_empty():
			var r: Dictionary = s.flying[0]
			seen += 1
			top = maxf(top, r.p.y)
			line = maxf(line, r.from.y)
		await _frame()
	_say("ground", s.last_end == "ground" and s.stuck.size() == 1 and seen > 0 and Run.mat("arrow") == bag - 1, "end=%s stuck=%d frames=%d rise=%.2f" % [s.last_end, s.stuck.size(), seen, top - line])
	if s.stuck.size() == 1:
		await _put(Vector3(s.stuck[0].p.x, 0, s.stuck[0].p.z))
		await _until(func(): return s.stuck.is_empty(), 1.0)
	_say("pickup", s.stuck.is_empty() and Run.mat("arrow") == bag, "arrows=%d" % Run.mat("arrow"))
	# At a trunk or a rock: it stops there.
	await _put(here)
	var best := INF
	var on := Vector3.INF
	for k in ow._chunks:
		for o: Vector3 in ow._chunks[k].obstacles:
			var d := Vector2(o.x - here.x, o.y - here.z).length()
			if d > 4.0 and d < best and o.z > 0.3 and s.open(here + Vector3(0, 1.4, 0), Vector3(o.x, Land.height(o.x, o.y) + 1.0, o.y).move_toward(here + Vector3(0, 1.4, 0), o.z * 1.5 + 0.3)):
				best = d
				on = Vector3(o.x, Land.height(o.x, o.y) + 1.0, o.y)
	await _shoot(on, 1.05)
	await _until(_landed, 4.0)
	_say("trunk", s.last_end == "wall", "end=%s at=%.1f" % [s.last_end, best])
	# A deer or a rabbit, by the SHOOT prompt.
	var b := {"type": "beast", "id": "shots_beast", "beast": "deer", "pos": here + Vector3(2, 0, -9), "home": here + Vector3(2, 0, -9), "goal": here + Vector3(2, 0, -9), "flee": 0.0, "wait": 5.0, "node": Node3D.new(), "label": "Deer"}
	ow.add_child(b.node)
	ow._chunks[ow.terrain._chunk_of(here)].ents.append(b)
	ow._collect_ents()
	var meat := Run.mat("raw_meat")
	s.quick(b, 1.0)
	await _until(_landed, 3.0)
	_say("beast", s.last_end == "beast" and Run.mat("raw_meat") == meat + 1, "end=%s meat=%d" % [s.last_end, Run.mat("raw_meat") - meat])


func _button(on: bool, at: Vector2) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_RIGHT
	b.pressed = on
	b.button_mask = MOUSE_BUTTON_MASK_RIGHT if on else 0
	b.position = ow.get_tree().root.get_final_transform() * at
	b.global_position = b.position
	Input.parse_input_event(b)


func _move(by: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	var to_window: Transform2D = ow.get_tree().root.get_final_transform()
	m.relative = to_window.basis_xform(by)
	m.position = to_window * (ow.hud.size * 0.5)
	m.global_position = m.position
	Input.parse_input_event(m)


## A player's own draw, by the right button and the mouse: the view comes to the shoulder and turns with the mouse, up too; the
## arrow goes where the middle of the screen is; the foe is shoved and keeps the arrow, which lies there once it is dead.
func _in_hand(here: Vector3) -> void:
	_clear()
	await _put(here)
	ow.cam_yaw = 0.0
	ow.hero_yaw = 0.0
	Run.data.equipped["ranged"] = ""
	_button(true, ow.hud.size * 0.5)
	await _until(func(): return s.held > 0.5, 3.0)
	_say("taken_up", s._ranged() == "hunters_bow" and s.held > 0.0, "bow=%s" % s._ranged())
	var far: float = ow.cam.global_position.distance_to(ow.hero_pos + Vector3(0, 1.7, 0))
	_say("shoulder", s.feel != null and s.feel.side > 0.95 and far < 3.8 and s.aim.distance_to(ow.hud.size * 0.5) < 1.0, "far=%.2f" % far)
	var way: Vector3 = -ow.cam.global_basis.z
	_move(Vector2(120, -160))
	await _until(func(): return false, 0.2)
	var now: Vector3 = -ow.cam.global_basis.z
	_say("look", now.y > way.y + 0.3 and now.x > way.x + 0.2 and s.held > 0.0, "up=%.2f right=%.2f" % [now.y - way.y, now.x - way.x])
	_button(false, ow.hud.size * 0.5)
	await _until(func(): return s.held < 0.0, 1.0)
	_say("loosed", s.flying.size() == 1 and (s.flying[0].v as Vector3).normalized().dot(now) > 0.97, "flying=%d" % s.flying.size())
	await _until(_landed, 7.0)
	await _until(func(): return not s.feel.on() and s.feel.side == 0.0, 3.0)
	_say("back", not s._aiming() and ow.cam.global_position.distance_to(ow.hero_pos) > 4.0 and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "far=%.1f" % ow.cam.global_position.distance_to(ow.hero_pos))
	# With a foe under the cursor the view turns to it; the shot goes home with no other aiming.
	_clear()
	var e := _foe("bandit", here + Vector3(4, 0, -15))
	await _until(func(): return e.node != null, 2.0)
	ow.cam_yaw = 0.0
	await _until(func(): return false, 0.5)
	var bag := Run.mat("arrow")
	_button(true, ow.cam.unproject_position(e.pos + Vector3(0, 1.2, 0)))
	await _until(func(): return s.held > 1.05, 3.0)
	var was: float = (e.pos as Vector3).distance_to(ow.hero_pos)
	_button(false, ow.hud.size * 0.5)
	await _until(func(): return s.held < 0.0, 1.0)
	await _until(_landed, 3.0)
	var shoved := false
	var t := 0.0
	while t < 0.3:
		shoved = shoved or (e.pos as Vector3).distance_to(ow.hero_pos) > was + 0.05
		await _frame()
		t += ow.get_process_delta_time()
	_say("home", s.last_end == "foe" and float(e.get("left", 1.0)) < 1.0 and shoved, "end=%s left=%.2f shoved=%s" % [s.last_end, float(e.get("left", 1.0)), shoved])
	_say("lodged", int(e.get("lodged", 0)) == 1 and e.node != null and e.node.find_children("*", "BoneAttachment3D", true, false).any(func(n: Node) -> bool: return n.has_meta("lodged")))
	e.left = 0.01
	if e.node != null:
		await _shoot(e.pos + Vector3(0, 1.1, 0), 1.05)
		await _until(_landed, 3.0)
	_say("spilt", e.node == null and s.stuck.size() >= 2 and Run.mat("arrow") == bag - 2, "stuck=%d" % s.stuck.size())
	for st: Dictionary in s.stuck.duplicate():
		s._unstick(st)
	s.stuck.clear()
	Run.data.mats["arrow"] = 60
	# A save with a bow and no arrows finds its quiver filled, one time.
	Run.data.flags.erase("quiver")
	Run.data.mats["arrow"] = 0
	await _until(func(): return Run.mat("arrow") > 0, 2.0)
	var first := Run.mat("arrow")
	Run.data.mats["arrow"] = 0
	await _until(func(): return false, 0.3)
	_say("quiver", first == 20 and Run.mat("arrow") == 0, "arrows=%d" % first)
	Run.data.mats["arrow"] = 60


func _wounds(here: Vector3) -> void:
	_clear()
	await _put(here)
	# A foe with a blade, far enough not to see the hero: hit, it comes; the wound is in the duel.
	var e := _foe("bandit", here + Vector3(0, 0, -20))
	await _until(func(): return e.node != null, 2.0)
	await _shoot(e.pos + Vector3(0, 1.1, 0), 1.05)
	await _until(_landed, 3.0)
	var left := float(e.get("left", 1.0))
	_say("hit", s.last_end == "foe" and left < 1.0 and s.hunts(e), "end=%s left=%.2f" % [s.last_end, left])
	s.lost = s._max * 0.25
	s._hurt_t = ow._t
	await _until(func(): return ow.duel != null, 9.0)
	await _joined()
	await _until(func(): return false, 0.1)
	var d = ow.duel
	_say("carried", d != null and absf(d.e_hp / d.def.max_hp - left) < 0.02 and absf(d.p_hp / d.player_max_hp - 0.75) < 0.03, "" if d == null else "foe=%.2f hero=%.2f" % [d.e_hp / d.def.max_hp, d.p_hp / d.player_max_hp])
	if d != null:
		# Not quick enough: refused. Then quick enough.
		Run.data.skills["agility"] = Craft.xp_for(1)
		var need: int = s.slip_need(d)
		await _until(func(): return d.e_state != Duel.EState.INTRO and d.p_state == Duel.PState.READY, 8.0)
		d.input_slip()
		await _until(func(): return false, 0.3)
		_say("refused", ow.duel != null and d.result == "" and need == int(Land.FOES.bandit.level), "need=%d" % need)
		Run.data.skills["agility"] = Craft.xp_for(12)
		await _until(func(): return d.result != "" or d.p_state == Duel.PState.READY and d.dodge_charges >= 1.0, 6.0)
		var had: float = d.e_hp / d.def.max_hp
		await _slip(d)
		var gone: bool = ow.duel == null
		var health: float = 1.0 - s.lost / s._max
		_say("slipped", gone and ow.hero_pos.distance_to(Land.START) > 10.0 and absf(float(e.get("left", 1.0)) - had) < 0.05 and s.hunts(e), "left=%.2f hero=%.2f apart=%.1f" % [e.get("left", 1.0), health, ow.hero_pos.distance_to(e.pos)])
		await _until(func(): return ow.duel != null, 0.8)
		var early: bool = ow.duel != null
		await _until(func(): return ow.duel != null, 9.0)
		await _joined()
		await _until(func(): return false, 0.1)
		_say("pursued", not early and ow.duel != null and absf(ow.duel.e_hp / ow.duel.def.max_hp - had) < 0.05, "early=%s" % early)
		if ow.duel != null:
			Run.data.skills["agility"] = Craft.xp_for(12)
			var d2 = ow.duel
			await _until(func(): return d2.result != "" or d2.e_state != Duel.EState.INTRO and d2.p_state == Duel.PState.READY, 8.0)
			await _slip(d2)
	# Killed from afar: paid, and gone.
	_clear()
	await _put(here)
	var k := _foe("bandit", here + Vector3(0, 0, -20))
	await _until(func(): return k.node != null, 2.0)
	var kills := int(Run.data.kills)
	await _shoot(k.pos + Vector3(0, 1.1, 0), 1.05)
	k.left = 0.05
	k.mend = ow._t + 5.0  # (it would be whole again by itself, calm and this far off)
	await _until(_landed, 3.0)
	_say("killed", k.node == null and not k in ow.ents and int(Run.data.kills) == kills + 1 and ow.duel == null, "end=%s kills=%d" % [s.last_end, int(Run.data.kills) - kills])


func _foes(here: Vector3) -> void:
	for row in [["poacher", "arrow"], ["hexer", "bolt"]]:
		_clear()
		await _put(here)
		var e := _foe(row[0], here + Vector3(0, 0, -13))
		var saw := [0, ""]
		await _until(func():
			for r in s.flying:
				if not (r.by as Dictionary).is_empty():
					saw[0] += 1
					saw[1] = r.kind
			return s.lost > 0.0 or ow.duel != null, 9.0)
		_say(row[0], saw[0] > 0 and saw[1] == row[1] and s.lost > 0.0 and ow.duel == null, "frames=%d kind=%s lost=%.1f of %.0f" % [saw[0], saw[1], s.lost, s._max])
		# The ward takes the next one.
		s.lost = 0.0
		s.warded = true
		await _until(func(): return not s.warded, 9.0)
		_say(row[0] + "_ward", not s.warded and s.lost == 0.0, "lost=%.1f" % s.lost)
	# Behind a trunk or a rock there is no line, and no shot. And one who steps aside as it is loosed is missed.
	_clear()
	await _put(here)
	_foe("poacher", here + Vector3(0, 0, -15))
	await _until(func(): return not s.flying.is_empty(), 9.0)
	var p: Vector3 = ow.hero_pos + Vector3(2.2, 0, 0)
	p.y = Land.walk_height(p.x, p.z)
	ow.hero_pos = p
	await _until(_landed, 4.0)
	_say("stepped_aside", s.last_end != "hero" and s.lost == 0.0, "end=%s" % s.last_end)


func _wear(id: String) -> void:
	if not id in Run.data.inventory:
		Run.data.inventory.append(id)
	Run.equip(id)
	Run.data.mats["arrow"] = 60


## The bows that do something of their own at full draw.
func _bows(here: Vector3) -> void:
	# A hero with no bow is left one, and only once.
	_clear()
	await _put(here)
	Run.data.inventory = Run.data.inventory.filter(func(id): return Items.slot_of(id) != "ranged")
	Run.data.equipped["ranged"] = ""
	Run.data.flags.erase("reed_bow")
	Run.data.flags.erase("quiver")
	await _until(func(): return s._ranged() == "reed_bow", 2.0)
	var given: bool = s._ranged() == "reed_bow"
	Run.data.inventory.erase("reed_bow")
	Run.data.equipped["ranged"] = ""
	await _until(func(): return false, 0.3)
	_say("gift", given and s._ranged() == "", "bow=%s" % given)

	_wear("three_crow_bow")
	for old in s.stuck:
		s._unstick(old)
	s.stuck.clear()
	var had := Run.mat("arrow")
	await _shoot(here + Vector3(0, 0, -22), 1.05)
	var three: int = s.flying.size()
	await _until(_landed, 4.0)
	await _shoot(here + Vector3(0, 0, -16), 0.5)
	_say("split", three == 3 and s.flying.size() == 1 and Run.mat("arrow") == had - 2 and s.stuck.size() == 1, "full=%d half=%d stuck=%d" % [three, s.flying.size(), s.stuck.size()])
	await _until(_landed, 4.0)

	_wear("heron_bow")
	_clear()
	await _put(here)
	var a := _foe("bandit", here + Vector3(0, 0, -15))
	var b := _foe("bandit", here + Vector3(0, 0, -17.5))
	await _until(func(): return a.node != null and b.node != null, 2.0)
	a.rest = ow._t + 9.0
	b.rest = ow._t + 9.0
	await _shoot(a.pos + Vector3(0, 1.0, 0), 1.75)
	await _until(_landed, 3.0)
	_say("pierce", float(a.get("left", 1.0)) < 1.0 and float(b.get("left", 1.0)) < 1.0, "first=%.2f second=%.2f" % [a.get("left", 1.0), b.get("left", 1.0)])

	_wear("lantern_bow")
	_clear()
	await _put(here)
	var c := _foe("bandit", here + Vector3(0, 0, -15))
	await _until(func(): return c.node != null, 2.0)
	c.rest = ow._t + 9.0
	await _shoot(c.pos + Vector3(1.6, 0, 0), 1.2)
	await _until(_landed, 3.0)
	var lit := c.has("burn")
	await _until(func(): return not c.has("burn"), 6.0)
	_say("fire", lit and float(c.get("left", 1.0)) < 0.97 and s.marks == 0, "lit=%s left=%.2f end=%s" % [lit, c.get("left", 1.0), s.last_end])

	_wear("bell_bow")
	_clear()
	await _put(here)
	var e := _foe("bandit", here + Vector3(3, 0, -20))
	await _until(func(): return e.node != null, 2.0)
	var bell := here + Vector3(-3, 0, -14)
	var was: float = e.pos.distance_to(bell)
	await _shoot(bell, 0.95)
	await _until(_landed, 3.0)
	var heard := e.has("lure")
	await _until(func(): return ow.duel != null or not e.has("lure") or e.pos.distance_to(e.lure.p) < 1.8, 6.0)
	_say("bell", heard and ow.duel == null and not s.hunts(e) and e.pos.distance_to(bell) < was - 3.0, "heard=%s from=%.1f to=%.1f" % [heard, was, e.pos.distance_to(bell)])

	_wear("changeling_bow")
	_clear()
	await _put(here)
	var g := _foe("bandit", here + Vector3(0, 0, -16))
	await _until(func(): return g.node != null, 2.0)
	var theirs: Vector3 = g.pos
	var mine: Vector3 = ow.hero_pos
	await _shoot(g.pos + Vector3(0, 1.1, 0), 1.15)
	await _until(_landed, 3.0)
	_say("swap", ow.duel == null and Vector2(ow.hero_pos.x - theirs.x, ow.hero_pos.z - theirs.z).length() < 1.5 and Vector2(g.pos.x - mine.x, g.pos.z - mine.z).length() < 1.5 and not s.hunts(g) and float(g.get("left", 1.0)) < 1.0,
		"hero=%.1f foe=%.1f left=%.2f" % [ow.hero_pos.distance_to(theirs), g.pos.distance_to(mine), g.get("left", 1.0)])
	_wear("hunters_bow")


func _slips(here: Vector3) -> void:
	# Shot down: the hearth, whole again.
	_clear()
	await _put(here)
	var e := _foe("poacher", here + Vector3(0, 0, -13))
	await _until(func(): return e.node != null, 2.0)
	s.lost = s._max - 1.0
	s._hurt_t = ow._t
	await _until(func(): return s._down, 9.0)
	var fell: bool = s._down
	await _until(func(): return not s._down, 5.0)
	_say("fell", fell and s.lost == 0.0 and ow.hero_pos.distance_to(Land.START) < 3.0 and not ow._leaving, "at=%s" % ow.hero_pos)


## Each bow's trick in a duel with two foes (duel_bows.gd), all in one frame: what it does to the foe faced and to the other.
func _tricks(here: Vector3) -> void:
	_clear()
	await _put(here)
	Run.data.skills["agility"] = Craft.xp_for(12)
	for x in [-1.5, 1.5]:
		_foe("bandit", here + Vector3(x, 0, -6))
	await _until(func(): return ow.duel != null, 9.0)
	await _joined()
	var d = ow.duel
	if d == null or not await _until(func(): return d.e_state == Duel.EState.IDLE and d.p_state == Duel.PState.READY, 9.0) or d.others.is_empty():
		_say("duel", false, "no duel with two")
		return
	var o: Dictionary = d.others[0]
	var said := ""
	var ok := true
	# bow: harm of a shot of 10 to the foe faced, to the other, and the least time the foe then stands open
	for want in [["hunters_bow", 0.0, 0.0, 0.9], ["three_crow_bow", 4.5, 4.5, 0.9], ["heron_bow", 7.5, 5.625, 0.9], ["lantern_bow", 5.0, 4.0, 0.9],
			["bell_bow", 0.0, 0.0, 1.2], ["changeling_bow", 0.0, 9.0, 0.9]]:
		d.ranged_id = want[0]
		d.e_hp = d.def.max_hp
		o.hp = (o.def as EnemyDef).max_hp
		d.e_state = Duel.EState.WINDUP
		d.ai._open(0.9, "parry")
		d.bow_trick(10.0)
		var got := [d.def.max_hp - d.e_hp, (o.def as EnemyDef).max_hp - float(o.hp), d.e_timer]
		for i in 3:
			ok = ok and absf(float(got[i]) - float(want[i + 1])) < 0.06
		said += "%s=%.1f/%.1f/%.1f " % [want[0], got[0], got[1], got[2]]
	_say("duel", ok and d.burn > 0.0, said)
	# An arrow loosed at a blow in the fight itself is what wakes it.
	d.ranged_id = "changeling_bow"
	d.shots = 1
	var before := int(d.stats.get("tricks", 0))
	await _until(func(): return d.result != "" or d.e_state == Duel.EState.WINDUP and d.p_state == Duel.PState.READY, 9.0)
	d.input_ranged()
	await _until(func(): return d.shots == 0, 0.5)
	_say("duel_shot", d.shots == 0 and int(d.stats.get("tricks", 0)) == before + 1, "tricks=%d" % (int(d.stats.get("tricks", 0)) - before))
	await _until(func(): return d.result != "" or d.p_state == Duel.PState.READY and d.dodge_charges >= 1.0, 6.0)
	await _slip(d)


## The world held still for three seconds, for the photographer (tools/check.js --probe --shots takes one every so often).
## Another player's message, as the relays bring it: `more` on top of what this hero says of itself.
func _heard(at: Vector3, more: Dictionary) -> void:
	var st: Dictionary = JSON.parse_string(JSON.stringify(ow.remotes._my_state()))
	st.erase("sh")
	st.merge(more, true)
	st.merge({"x": at.x, "z": at.z, "n": "Zed", "q": _q}, true)
	_q += 1
	Online._incoming(Online.WORLD + "/p/zed", st, Time.get_ticks_msec())


## What other players see of a bow, and what is seen of theirs (docs/RANGED.md, "Other players").
func _others(here: Vector3) -> void:
	_clear()
	await _put(here)
	_wear("three_crow_bow")
	await _until(s._free, 6.0)
	s.told = []
	await _shoot(here + Vector3(0, 0, -14), 1.3)
	var said: Dictionary = JSON.parse_string(JSON.stringify(ow.remotes._my_state()))
	_say("told", said.get("sh", []).size() == 3 and not ow.remotes._my_state().has("sh"), "shots=%d bytes=%d" % [said.get("sh", []).size(), JSON.stringify(said.get("sh", [])).length()])
	_clear()
	var there := here + Vector3(5, 0, 0)
	_heard(there, {"yw": 0.0, "dr": true})
	var draws: bool = await _until(func(): return ow._remote.has("zed") and s._bows.has(ow._remote.zed.node.get_instance_id()), 3.0)
	var e := _foe("bandit", there + Vector3(0, 0, -6))
	e.pos = there + Vector3(0, 0, -6)
	var bag := Run.mat("arrow")
	var y := Land.height(there.x, there.z) + 1.3
	var fly := ["arrow", there.x, y, there.z, 0.0, 2.0, -30.0, 12.0, ""]
	_heard(there, {"yw": 0.0, "sh": [fly, ["cannon", 0, 0, 0, 0, 0, 0, 0, ""], ["arrow", "x"], 7, fly]})
	await _until(func(): return not s.flying.is_empty(), 2.0)
	var up: int = s.flying.size()
	await _until(_landed, 4.0)
	var fell: Array = s.stuck.filter(func(x): return x.theirs)
	_say("theirs", draws and up == 1 and fell.size() == 1 and float(e.get("left", 1.0)) == 1.0 and not s.hunts(e), "draws=%s up=%d stuck=%d left=%.2f" % [draws, up, fell.size(), e.get("left", 1.0)])
	_clear()
	if not fell.is_empty():
		await _put(fell[0].p)
		await _until(func(): return false, 0.5)
	_say("not_mine", Run.mat("arrow") == bag, "arrows=%d" % (Run.mat("arrow") - bag))


func _pose(what: String) -> void:
	print("SHOTS pose ", what)
	var keep := Engine.time_scale
	Engine.time_scale = 0.0
	await ow.get_tree().create_timer(3.0, true, false, true).timeout
	Engine.time_scale = keep


func _show(what: String, here: Vector3) -> void:
	ow.sky._day = 0.3
	ow.hero_yaw = 0.0
	ow.cam_yaw = 0.0
	Run.data.skills["agility"] = Craft.xp_for(12)
	match what:
		"draw":
			for x in [-3.0, 2.5]:
				_foe("bandit", here + Vector3(x, 0, -26))
			s.aim = ow.hud.size * Vector2(0.62, 0.36)
			await _until(func(): return false, 1.5)
			while true:
				s.begin()
				await _until(func(): return s.held > 1.1, 3.0)
				await _pose("drawn")
				s.loose()
				await _until(func(): return s.flying.is_empty() or (s.flying[0].t as float) > 0.1, 0.5)
				await _pose("flying")
				await _until(func(): return false, 1.2)
		"hand":
			# As a player's own hand has it: drawn on a foe, the hit, and the arrow left in it.
			while true:
				_clear()
				await _put(here)
				ow.cam_yaw = 0.0
				var e := _foe("bandit", here + Vector3(1.5, 0, -11))
				await _until(func(): return e.node != null, 2.0)
				await _until(func(): return false, 0.6)
				_button(true, ow.cam.unproject_position(e.pos + Vector3(0, 1.2, 0)))
				await _until(func(): return s.held > 1.1, 3.0)
				await _pose("drawn")
				_button(false, ow.hud.size * 0.5)
				await _until(func(): return float(e.get("left", 1.0)) < 1.0, 1.5)
				await _until(func(): return false, 0.06)
				await _pose("hit")
				await _until(func(): return false, 1.0)
		"bows":
			# One after another: each bow drawn, and what its arrow does.
			for row in [["reed_bow", 0.1], ["three_crow_bow", 0.12], ["heron_bow", 0.1], ["lantern_bow", 0.6], ["bell_bow", 1.1], ["changeling_bow", 0.5]]:
				_clear()
				await _put(here)
				ow.hero_yaw = 0.0
				ow.cam_yaw = 0.0
				_wear(row[0])
				var e := _foe("bandit", here + Vector3(1.5, 0, -14))
				_foe("bandit", here + Vector3(-1, 0, -17))
				await _until(func(): return e.node != null, 2.0)
				await _until(func(): return false, 0.6)
				s.aim = ow.cam.unproject_position(e.pos + Vector3(0, 1.2, 0)) if row[0] != "bell_bow" else ow.hud.size * Vector2(0.45, 0.55)
				s.begin()
				await _until(func(): return s.held > s._stat("draw") + 0.1, 3.0)
				await _pose(row[0] + " drawn")
				s.loose()
				await _until(func(): return false, row[1])
				await _pose(row[0] + " loosed")
				await _until(_landed, 2.0)
			print("SHOTS done")
		"foes", "cast":
			var a := "poacher" if what == "foes" else "hexer"
			_foe(a, here + Vector3(-2.5, 0, -13))
			_foe(a, here + Vector3(3.5, 0, -15))
			await _until(func(): return ow.ents.any(func(e): return e.has("draw") and e.draw - ow._t < 0.25), 8.0)
			await _pose("aiming")
			while true:
				s.lost = minf(s.lost, s._max * 0.4)
				await _until(func(): return not s.flying.is_empty() and s.flying[0].t > 0.2, 9.0)
				await _pose("flying")
				await _until(_landed, 3.0)
		"others":
			# Another player draws and looses across the view.
			var at := here + Vector3(3.2, 0, -4)
			ow.hero_yaw = 0.0
			ow.cam_yaw = 0.0
			var worn: Dictionary = (Run.data.equipped as Dictionary).duplicate()
			worn.merge({"ranged": "lantern_bow", "weapon": "crow_moon"}, true)
			while true:
				for i in 8:
					_heard(at, {"yw": 1.1, "dr": true, "eq": worn})
					await _until(func(): return false, 0.2)
				await _pose("drawn")
				var hand: Vector3 = at + Vector3(-0.5, Land.height(at.x, at.z) - at.y + 1.45, -0.2)
				_heard(at, {"yw": 1.1, "eq": worn, "sh": [["arrow", hand.x, hand.y, hand.z, -30.0, 5.0, -15.3, 12.0, ""]]})
				await _until(func(): return not s.flying.is_empty() and s.flying[0].t > 0.1, 1.0)
				await _pose("loosed")
				await _until(_landed, 3.0)
		"slip":
			_foe("bandit", here + Vector3(0, 0, -4))
			await _until(func(): return ow.duel != null and ow.duel.started and ow.duel.e_state != Duel.EState.INTRO, 15.0)
			await _pose("duel")

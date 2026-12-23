extends Node
## Debug aid for the guides of a group fight (duel_group_read.gd), loaded only when a game argument asks for it.
##
## `--groupshow=bind,mire,veil,mend`: these seals and the mend are shown as if the roles (duel_roles.gd) had made them.
## Drawing only: nothing is sealed, slowed, hidden or healed.
## `--groupshot=phrase,party,...` (tools/group_shots.js): nobody can die, the fight runs slowly, and at each moment named
## it stands still for HOLD seconds and prints "GROUPSHOT <name>" for the picture. SHOTS says what each one waits for.

const HOLD := 3.0
## Shot: what is faked in it. The moment itself is `_due`.
const SHOTS := {
	"phrase": [],  # as many attackers as may winding up at once, the soonest nearly in its window
	"open": [],  # a flank's window is open
	"party": [],  # nobody winding up: the framing
	"strike": [],  # the mark stands winded
	"exec": [],  # the mark's posture is broken: the execution's side shot
	"hex": [],  # a hex winding up
	"early": [], "wrong": [], "good": [],  # the swipe ghost at a flank
	"bind": ["bind"],  # with a blow from the sealed side
	 "mire": ["mire"], "veil": ["veil"], "mend": ["mend"], "seals": ["bind", "mire", "mend"],
	# The roles' own: a seal that landed, with a blow on its way under it; a chant half told, drawn from what is there.
	"real-bind": [], "real-mire": [], "real-veil": [], "real-mend": [],
	"fallen": [],  # the first flank has just fallen and the rest have settled
	"switch": [],  # the last flank has been made the mark
	"train": [],  # the pause menu's training panel, open
	"pause": [],  # the pause menu
}

var d: Duel
var fakes := PackedStringArray()
var _queue := PackedStringArray()
var _since := 0.0
var _until := 0
var _acted := false
var _t := 0.0


func _init(owner_duel: Duel) -> void:
	d = owner_duel
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--groupshow="):
			fakes = a.trim_prefix("--groupshow=").split(",", false)
		elif a.begins_with("--groupshot="):
			_queue = a.trim_prefix("--groupshot=").split(",", false)
		elif a == "--calm":
			Run.data["calm"] = true
		elif a == "--noguide":
			Run.data["assist"] = false
	if not _queue.is_empty():
		d._base_time = 0.5
		_next()


static func asked() -> bool:
	return Run.args_ask(["--groupshow", "--groupshot"])


func statuses() -> Array:
	if not _queue.is_empty() and _queue[0].begins_with("real-"):
		return d.group.statuses()
	var out: Array = []
	for i in 3:
		var id: String = ["bind", "mire", "veil"][i]
		if id in fakes:
			out.append({"id": id, "total": 6.0, "left": 6.0 - fmod(_t + 1.7 * i, 6.0), "letter": "L"})
	return out


## From the healer (else the last flank) to the mark.
func mend() -> Dictionary:
	if not _queue.is_empty() and _queue[0].begins_with("real-"):
		return d.group.mend()
	if not "mend" in fakes or d.others.is_empty():
		return {}
	var from: Dictionary = d.others[-1]
	for o in d.others:
		if o.role == "healer":
			from = o
	return {"from": from, "to": d.group.mark, "total": 3.0, "left": 3.0 - fmod(_t, 3.0)}


func veiled() -> bool:
	if not _queue.is_empty() and _queue[0].begins_with("real-"):
		return d.group.veiled()
	return "veil" in fakes


func _next() -> void:
	_since = 0.0
	_acted = false
	if not _queue.is_empty():
		fakes = PackedStringArray(SHOTS.get(_queue[0], []))


func _process(delta: float) -> void:
	_t += delta
	d._shot_path = ""  # the land's `--shot=` stands the fight up; the picture is taken by the page
	if _queue.is_empty() or not d.started or d.cinematic > 0.0:
		return
	var now := Time.get_ticks_msec()
	if _until > 0:
		if now >= _until:
			_until = 0
			d._hold_until = 0
			d.fx._restore_time()
			_queue.remove_at(0)
			_next()
			if _queue.is_empty():
				print("GROUPSHOT done")
		return
	_since += delta
	d.p_hp = d.player_max_hp
	d.e_hp = d.def.max_hp * (0.6 if _queue[0] == "real-mend" else 1.0)
	if not _acted:
		d.e_posture = 0.0
	d.slash_damage = 1.0
	for o in d.others:
		o.hp = (o.def as EnemyDef).max_hp * (0.6 if _queue[0] == "real-mend" else 1.0)
	# Until every figure wears its outfit.
	if d.foes.any(func(f): return f.node.get(&"_mj") != null and is_instance_valid(f.node._mj) and not f.node._mj.get(&"_taken")):
		_since = 0.0
		return
	if not _due(_queue[0]):
		return
	d.fx._restore_time()
	d._hold_until = now + 3600000
	Engine.time_scale = 0.0
	_until = now + int(HOLD * 1000.0)
	var view := d.get_viewport().get_visible_rect().size
	for f in d.DuelFit.standing(d):
		var foot := d.cam.unproject_position(d.to_global(f[0]))
		print("GROUPSEAT at=(%.1f, %.1f) height=%.2f x=%d top=%d feet=%d of %dx%d cam_tall=%.2f cam_pan=%.1f" % [f[0].x, f[0].z, f[1], foot.x,
			d.cam.unproject_position(d.to_global(f[0] + Vector3(0, f[1], 0))).y, foot.y, view.x, view.y, d.cam_tall, d.cam_pan])
	var rows: Array = d.DuelFit.blocks(d)
	var at: Vector3 = d.cam_home()
	print("GROUPCAM side=%.1f at=(%.1f, %.1f, %.1f) uprights=%d hidden=%d of %d" % [d.cam_side, at.x, at.y, at.z, rows.size(), d.DuelFit.standing(d).filter(
		func(f): return not d.DuelFit.sees(d, rows, at, f[0] + Vector3(0, float(f[1]) * 0.6, 0))).size(), d.foes.size()])
	for i in 3:
		await RenderingServer.frame_post_draw
	print("GROUPSHOT ", _queue[0])


func _due(shot: String) -> bool:
	var g: Node = d.group
	var beats: Array = g.beats()
	var flanks := beats.filter(func(b): return not b.mark)
	match shot:
		"phrase":
			var want := mini(d.others.size() + 1, 3 if _since < 30.0 else 2)
			return beats.size() >= want and beats[0].lands < beats[0].windup * 0.75 and beats[-1].lands < beats[-1].windup * 0.9
		"open":
			return not flanks.is_empty() and flanks[0].open and beats.size() > 1
		"bind":
			return beats.any(func(b): return b.need == "L" and b.lands < b.windup * 0.6)
		"party", "mire":
			return _since > 1.0 and (beats.is_empty() or _since > 12.0) and d.e_state != Duel.EState.OPEN
		"mend", "seals", "veil":
			return _since > 1.0 and not beats.is_empty() and d.e_state != Duel.EState.OPEN
		"real-bind", "real-mire", "real-veil":
			return g.statuses().any(func(st): return "real-" + str(st.id) == shot and st.total - st.left > 0.8) and not beats.is_empty() \
				and beats[0].lands < beats[0].windup * 0.6 and d.e_state != Duel.EState.OPEN
		"real-mend":
			var m: Dictionary = g.mend()
			return not m.is_empty() and m.left < m.total * 0.45 and d.e_state != Duel.EState.OPEN
		"strike":
			return d.e_state == Duel.EState.OPEN and d.open_reason == "winded"
		"exec":
			if not _acted and d.e_state == Duel.EState.IDLE:
				_acted = true
				_since = 0.0
				d.posture.e_gain(9999.0)
			return _acted and _since > 0.6 and d.e_state == Duel.EState.OPEN
		"hex":
			if not _acted and _since > 1.0:
				_acted = true
				g.set_beat(d.others[-1], {"kind": "hex", "hex": "bind", "wind": 1.4, "damage": 0.0})
			return flanks.any(func(b): return b.kind == "hex" and b.lands < b.windup * 0.6)
		"early", "wrong", "good":
			if _acted:
				if d.grade.has("ms") and is_instance_valid(d.grade.get("from")) and d.grade.from != d.enemy:
					d.grade.pin = true
					return Time.get_ticks_msec() - int(d.grade.ms) > 60
				_acted = _since < 1.0
				return false
			for b in flanks:
				if b.need != "" and b.order == 1 and d.p_state == Duel.PState.READY and not d.blocking and d.e_state != Duel.EState.OPEN:
					var early: bool = b.lands > b.window and b.lands < b.window * 1.6
					if early if shot == "early" else b.open:
						_acted = true
						_since = 0.0
						var v: Vector2 = d.hud._read().DIRS[b.need]
						d.input_swipe((-v if shot == "wrong" else v.rotated(0.25)) * 100.0)
						break
			return false
		"fallen":
			if not _acted:
				_acted = true
				_since = 0.0
				d.grade = {}
				g.hurt(d.others[0], 99999.0)
			return _since > 1.6
		"train", "pause":
			if not _acted and _since > 1.5:
				_acted = true
				_since = 0.0
				d.paused = true
				d.hud._train_open = false
				if shot == "train":
					d.hud._train = load("res://scripts/duel_train.gd").new()
					d.hud._train_open = true
			return _acted
		"switch":
			if not _acted and d.e_state == Duel.EState.IDLE:
				_acted = true
				_since = 0.0
				d.stage.switch_target(d.others.size() - 1)
			return _acted and _since > 1.2
	return true

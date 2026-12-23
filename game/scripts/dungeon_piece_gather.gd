extends "res://scripts/dungeon_crossing.gd"
## A side way opened by a skill (docs/DUNGEONS.md, "Movement pieces"): a cracked wall to mine, a root curtain to cut, a
## key to fish from the sump, two key halves to join at the hall's forge. The land's gathering, with the duel's beat in it:
## the ring fills as on the land (same time, tools and chance), and a press as it closes is a clean stroke, which never
## fails and counts double. ESC or walking off lets go; what is done stays done. Never put one on the only way.
##
## Solving it turns its fact on; a door or chest with `opens_on` waits for that. Data:
##   kind    "mine", "chop", "fish", "forge"
##   level   the skill level it wants (1)
##   work    strokes it takes; a clean one is two (4)
##   link    the link whose door this is: the wall or the roots stand in the doorway in place of the door's own leaf
##   needs   facts that must be on first, e.g. ["chest:half_a", "piece:sump"]; forge's halves
##   xp      for each stroke that counts (the land's, for the best thing of that skill at `level`)

const KINDS := {
	"mine": {"skill": "mining", "tool": "pick", "verb": "MINE", "name": "The wall", "hit": "clang", "pitch": 0.7},
	"chop": {"skill": "woodcutting", "tool": "axe", "verb": "CUT", "name": "The roots", "hit": "block", "pitch": 0.8},
	"fish": {"skill": "fishing", "tool": "", "verb": "FISH", "name": "The sump", "hit": "step_stone", "pitch": 0.6},
	"forge": {"skill": "smithing", "tool": "", "verb": "JOIN", "name": "The forge", "hit": "clang", "pitch": 1.2},
}
## The clean stroke's window: this many seconds before the ring closes, and a little after.
const BEAT := 0.24
const BEAT_AFTER := 0.1

var _kind := {}
var _done := 0
var _t := -1.0
var _pressed := false
var _clean := 0
var _strokes := 0
var _work_t := 0.0
var _key := true
var _parts: Array = []
var _float: Node3D


func setup(_dungeon, _data: Dictionary) -> void:
	_kind = KINDS[str(data.kind)]
	tone("root", Color("#5B4636"))
	tone("water", Color("#2B3E66"))
	match str(data.kind):
		"mine", "chop":
			_curtain()
		"fish":
			var rim: Array = []
			for k in 4:
				rim.append([Vector3(2.3, 0.4, 0.22) if k < 2 else Vector3(0.22, 0.4, 2.3), Vector3(0, 0.2, 1.04 - 2.08 * k) if k < 2 else Vector3(1.04 - 2.08 * (k - 2), 0.2, 0)])
			boxes(rim, "stone")
			boxes([[Vector3(1.9, 0.04, 1.9), Vector3(0, 0.24, 0)]], "water")
			_float = _small(dg.build.box(self, Vector3(0.14, 0.2, 0.14), Vector3(0.2, 0.3, 0.1), "gold"))
		"forge":
			boxes([[Vector3(0.5, 0.55, 0.45), Vector3(0, 0.27, 0)], [Vector3(1.0, 0.22, 0.4), Vector3(0, 0.66, 0)], [Vector3(1.0, 0.9, 0.8), Vector3(-1.5, 0.45, 0)]], "stone")
			boxes([[Vector3(0.7, 0.06, 0.5), Vector3(-1.5, 0.92, 0)]], "light")
			for x in [-0.15, 0.15]:
				_parts.append(_small(dg.build.box(self, Vector3(0.26, 0.05, 0.1), Vector3(x, 0.8, 0), "gold")))
	_show()


## A thing too small for a shadow (each one is drawn again for it).
static func _small(m: MeshInstance3D) -> MeshInstance3D:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## Rubble or roots in the doorway of `link`, or before the piece itself: one batch, a third of it gone with each third
## of the work.
func _curtain() -> void:
	var place := Transform3D(Basis(Vector3.UP, rotation.y), position)
	var wide := 3.0
	var link: Dictionary = dg.plan.links.get(str(data.get("link", "")), {})
	if not link.is_empty() and not (link.door as Dictionary).is_empty():
		var r: Rect2 = link.door.rect
		wide = maxf(r.size.x, r.size.y)
		place = Transform3D(Basis(Vector3.UP, 0.0 if r.size.x > r.size.y else PI * 0.5), Vector3(r.get_center().x, float(link.door.y), r.get_center().y))
		dg.build.door_hide(link.id)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(id)
	var mine: bool = data.kind == "mine"
	var cols := ceili(wide / (0.75 if mine else 0.3))
	var rows := 5 if mine else 2
	var out := batch(_box_mesh(Vector3.ONE), cols * rows, dg.build.mat("stone" if mine else "root"))
	var xf: Array = []
	for i in cols * rows:
		var x := ((i % cols) + 0.5) / cols * wide - wide * 0.5
		var b := Basis(Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1)).normalized(), 0.16) if mine else Basis(Vector3.BACK, dice.randf_range(-0.22, 0.22))
		var size := Vector3(wide / cols * 1.04, 0.68, 0.5) if mine else Vector3(0.13, 3.4, 0.13) * dice.randf_range(0.8, 1.25)
		var p := Vector3(x, 0.32 + 0.64 * (i / cols), 0) if mine else Vector3(x, 1.6, (i / cols) * 0.25 - 0.12)
		xf.append(place * Transform3D(b * Basis.from_scale(size), p))
	_parts = [out, xf]
	if mine:
		var marks := batch(_box_mesh(Vector3(0.07, 0.6, 0.02)), 5, dg.build.mat(tone("ink", INK)))
		for k in 5:
			var z := 0.31 if place.basis.z.dot(position - place.origin) > 0.0 else -0.31
			marks.multimesh.set_instance_transform(k, place * Transform3D(Basis(Vector3.BACK, 0.5 - 1.9 * (k % 2)), Vector3(-0.35 + 0.17 * k, 0.9 + 0.34 * k, z)))
		_parts.append(marks)


func _show() -> void:
	var part := 1.0 if solved() else float(_done) / _work()
	match str(data.kind):
		"mine", "chop":
			var xf: Array = _parts[1]
			for i in xf.size():
				# The top goes first, as a wall comes down.
				var up := float(i) / xf.size() if data.kind == "mine" else fposmod(i * 0.618, 1.0)
				var there := part < 1.0 and up < 1.0 - part * 0.6
				_parts[0].multimesh.set_instance_transform(i, xf[i] if there else Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			if _parts.size() > 2:
				_parts[2].visible = part < 0.2
		"fish":
			_float.visible = part < 1.0
		"forge":
			var have := _have()
			for i in 2:
				_parts[i].visible = have > i or part >= 1.0
				_parts[i].position.x = (0.13 if part >= 1.0 else 0.19) * (1.0 if i == 1 else -1.0)


func _work() -> int:
	return int(data.get("work", 4))


func _have() -> int:
	var n := 0
	for f in data.get("needs", []):
		n += int(dg.has_fact(str(f)))
	return n


func _able() -> bool:
	return Run.skill(_kind.skill) >= int(data.get("level", 1))


func near_prompt() -> String:
	if solved():
		return ""
	var need: Array = data.get("needs", [])
	if _have() < need.size():
		return "HALVES %d OF %d" % [_have(), need.size()] if data.kind == "forge" else "NOT YET"
	if not _able():
		return "%s %d" % [str(Craft.SKILLS[_kind.skill].name).to_upper(), int(data.get("level", 1))]
	return _kind.verb


func interact() -> void:
	if _have() < (data.get("needs", []) as Array).size():
		dg.say("Two halves of a key would join here. You carry %s." % ("one" if _have() == 1 else "none") if data.kind == "forge" else "Something is missing.")
		return
	if not _able():
		dg.say("%s needs %s level %d. Yours is %d." % [_kind.name, Craft.SKILLS[_kind.skill].name, int(data.get("level", 1)), Run.skill(_kind.skill)])
		return
	tries += 1
	_t = 0.0
	_pressed = false
	_key = true
	dg.grab(self)
	dg.gather_label = _kind.verb
	var to := position - (dg.hero_pos as Vector3)
	if _parts.size() > 1 and _parts[1] is Array:
		to = (_parts[1][0] as Transform3D).origin - dg.hero_pos
	if Vector2(to.x, to.z).length() > 0.1:
		dg.hero_yaw = atan2(-to.x, -to.z)
	_swing()


## The land's time for a stroke (overworld_interact.gd _tick_gather).
func _period() -> float:
	return 1.6 / (1.0 + 0.3 * _tool())


func _tool() -> int:
	return int(Run.data.tools.get(_kind.tool, 0)) if _kind.tool != "" else 0


func _swing() -> void:
	dg.hero.play(&"slash", 3 if data.kind != "fish" else 2, _period() * 0.5)


func tick(dt: float) -> void:
	if _float != null and _float.visible:
		var dip := _t >= 0.0 and _t > _period() - BEAT
		_float.position.y = move_toward(_float.position.y, 0.2 if dip else 0.32 + 0.02 * sin(float(dg.run.t) * 2.5), dt * 1.6)
	if _t < 0.0:
		return
	var key := Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_ENTER)  # the hall's HUD passes on SPACE and taps only
	if key and not _key:
		on_mash()
	_key = key
	_work_t += dt
	var was := _t
	_t += dt
	dg.gather_progress = _t / _period()
	dg.ui.help(id, "PRESS AS IT CLOSES")
	if was < _period() - BEAT and _t >= _period() - BEAT:
		dg.sfx.play(str(Tune.READ.ting_sound), -9.0, 0.0, 1.3)
	if dg.bot != null and not _pressed and _t >= _period() - _robot_press():
		on_mash()
	if _t >= _period() + BEAT_AFTER or (_pressed and _t >= _period()):
		_stroke()


## Seconds before the ring closes at which the robot presses (-INF: not at all).
func _robot_press() -> float:
	match robot():
		"hand": return dg.bot.hand(self, 0.1, _strokes)
		"miss": return -INF
		"late": return -0.05
	return 0.1


func on_mash() -> void:
	if _t < 0.0 or _pressed:
		return
	var left := _period() - _t
	if left > _period() * 0.7:
		return  # the press that began it, or the last stroke's
	_pressed = true
	var clean := left <= BEAT
	margins.append("%s:%d" % ["clean" if clean else "early", roundi(left * 1000.0)])
	if clean:
		_clean += 1
		dg.sfx.play(str(_kind.hit), -2.0, 0.05, float(_kind.pitch))
		dg.hero.flash(Color(0.6, 0.45, 0.2))
		_done += 2
		_xp(2)
	else:
		tell().say("%.2fs EARLY" % (left - BEAT), false)


func _stroke() -> void:
	_strokes += 1
	var clean: bool = _pressed and not margins.is_empty() and str(margins[-1]).begins_with("clean")
	if not clean:
		var chance := clampf(0.5 + 0.02 * (Run.skill(_kind.skill) - int(data.get("level", 1))) + 0.1 * _tool(), 0.3, 0.97)
		if not _pressed:
			margins.append("none")
		if randf() < chance:
			_done += 1
			_xp(1)
			dg.sfx.play(str(_kind.hit), -8.0, 0.08, float(_kind.pitch))
	_t = 0.0
	_pressed = false
	if _done >= _work():
		_stop_work()
		won = true
		line("result=solved kind=%s tries=%d first=%d t=%.1f strokes=%d clean=%d margins=%s period_ms=%d beat_ms=%d level=%d skill=%d" % [data.kind, tries, int(tries == 1), _work_t,
			_strokes, _clean, ",".join(PackedStringArray(margins)), roundi(_period() * 1000.0), roundi((BEAT + BEAT_AFTER) * 1000.0), int(data.get("level", 1)), Run.skill(_kind.skill)])
		dg.sfx.layer("L2" if data.kind in ["mine", "chop"] else "L3")
		solve()
	else:
		_swing()
	_show()
	store()


func _xp(strokes: int) -> void:
	var xp := int(data.get("xp", 0))
	if xp == 0:
		xp = 24
		var top := 0
		for n: Dictionary in Land.NODES.values():
			if n.skill == _kind.skill and int(n.level) <= int(data.get("level", 1)) and int(n.level) > top:
				top = int(n.level)
				xp = int(n.xp)
	Run.train(_kind.skill, xp * strokes)


func _stop_work() -> void:
	_t = -1.0
	dg.gather_progress = -1.0
	dg.ui.clear(id)
	dg.release(self)
	dg.hero.play(&"idle")


## ESC, a duel, or a swipe (a wish to walk): the work is let go of.
func on_cancel() -> void:
	if _t >= 0.0:
		_stop_work()


func on_swipe(_letter: String) -> void:
	on_cancel()


func on_event(event_name: String, args: Dictionary) -> void:
	if event_name == "fact" and args.name in data.get("needs", []):
		_show()


func save_state() -> Variant:
	return {"tries": tries, "won": won, "done": _done}


func load_state(state: Variant) -> void:
	super(state)
	if state is Dictionary:
		_done = int(state.get("done", 0))
	_show()


## Nothing for a robot without the level or the halves: it is a side way.
func bot_hint() -> Dictionary:
	if solved() or not _able() or _have() < (data.get("needs", []) as Array).size():
		return {}
	return {"do": "wait"} if _t >= 0.0 else {"do": "use"}

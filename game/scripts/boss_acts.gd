extends Node
## Boss acts: the trick each single boss plays between its blows (docs/BOSS_ACTS.md). duel.gd makes one as a duel's `law` when
## the fight has no room laws, no group and no other player, and data/boss_acts.json has a row under the foe's name; so it
## answers the same calls as duel_laws.gd: stops, value, event, tick (and `has`). It is in the east's pack (tools/build.py
## EAST_FILES): until that is here the boss simply fights as it always did.
##
## Two kinds of act. An *ask* holds the foe between two combos (`ask`, `_hold`) and puts a slip of paper on the screen: the
## hero answers with what they have, a cut, a held guard, a dodge or nothing, and `_done` settles it. A *rule* runs the whole
## fight (the tide, the grave, the ledger) and shows as a gauge. No act ever wounds the hero by itself: a wrong answer
## costs an opening or brings a blow that is told like any other.
##
## To add one: a row in the data, and `_ask_<act>` for an ask or a case in `_rule`, `value` and `stops` for a rule.

const Read := preload("res://scripts/duel_read.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const Rows := "boss_acts"

const GOOD := Color(0.72, 0.9, 0.78)
const BAD := Color(1.0, 0.45, 0.3)

var d: Duel
var row := {}
var act := ""
var over: Control
var bot: RefCounted
## The ask on the slip: title, line, left, total (seconds), and what the act keeps in it.
var ask := {}
## Combos begun so far, and the count at which the next ask comes.
var combos := 0
var due := 0
var asked := 0
## A rule's gauge, 0 to 1 (`tide`) or in steps (`grave`).
var level := 0.0
var _parries := 0
var _perfect := 0
var _hits := 0
var _was_open := false
var _pool: Array = []
var _regen := 0.0
var _home := Vector3.INF
var _cuts := ""
var _known := ""
var _verse := ""
var _verse_hits := -1
var _rock: MeshInstance3D
var _rock_parry := 0
var _throws := 0
var _legged := false
## The last combo that comes with no tell: the hero is dazzled (Flash Maud).
var _dark := -1
var _gentle := false
var _said := {}
## What he says or does about it, on a slip of its own for a few seconds.
var said := ""
var said_at := 0
var _water: Node3D
var _foot := 0.0
var _stature := Vector3.ONE
var _swell: Tween
var _bend := 0.0


static func for_fight(duel: Duel) -> Node:
	if duel._enc.get("wild", "") == "mac":  # his whole fight is a script of its own
		var mac: Node = (load("res://scripts/mac_fight.gd") as GDScript).new()
		mac.set(&"d", duel)
		mac.set(&"row", {"act": "mac", "first": 999999})
		return mac
	var r: Variant = Content.file(Rows).get(duel.def.display_name)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--act="):  # a check: any foe plays this act, for those whose own fight is a long way off
			for x: Variant in Content.file(Rows).values():
				if x is Dictionary and x.act == a.trim_prefix("--act="):
					r = x
	if not (r is Dictionary):
		return null
	var n: Node = (load("res://scripts/boss_acts.gd") as GDScript).new()
	n.set(&"d", duel)
	n.set(&"row", r)
	return n


func _ready() -> void:
	act = str(row.act)
	due = int(row.get("first", 2))
	_regen = d.dodge_regen
	over = Over.new()
	over.set(&"law", self)
	over.show_behind_parent = false
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.hud.add_child(over)
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--acts=") and a != "--acts=none":
			bot = (load("res://scripts/boss_acts_bot.gd") as GDScript).new(self, a.trim_prefix("--acts="))


# ---------------------------------------------------------------- what the duel asks

func has(_law: String) -> bool:
	return false


func stops(what: String) -> bool:
	match what:
		"dodge":
			if act == "tide" and level >= 1.0:
				_no("WAIST DEEP")
				return true
			if act == "grave" and level >= 3.0:
				_no("BURIED")
				return true
		"tell":
			# The verse from memory: once he is roused, the slip is gone and only the sound of the blow is left.
			return ((_verse != "" and d.enraged) or combos <= _dark) and d.e_state == Duel.EState.WINDUP
	return false


func value(what: String, v: float) -> float:
	if what == "cut":
		if act == "ledger":
			if not d.slash_seq.is_empty():
				_cuts += str(d.slash_seq[-1])
			if _known != "" and not d.slash_seq.is_empty() and d.slash_seq[-1] == _known:
				_no("IN THE BOOK")
				return v * float(row.get("share", 0.4))
		if act == "bolts" and level > 0.0:
			_no("BARRED")
			return v * float(row.get("share", 0.55))
	elif what == "hurt":
		_hits += 1
		if act == "grave":
			_bury(1.0)
	return v


func event(what: String) -> bool:
	if what == "windup":
		if d.combo_i == 0:
			combos += 1
			if not _pool.is_empty():
				d.def.combos = _pool[0]
				d.def.enraged_combos = _pool[1]
				_pool = []
		if act == "legged" and _legged:
			_heft()
	elif what.begins_with("swipe:") and not ask.is_empty():
		var letter := what.get_slice(":", 1)
		# The cut is seen, though nobody guards against it.
		d.p_state = Duel.PState.SWING
		d.p_timer = 0.24
		d.player.play(&"slash", {"L": -1, "R": 1, "U": 2, "D": 3}[letter], 0.2)
		d.sfx.play("whoosh", -8.0)
		if has_method("_cut_" + act):
			call("_cut_" + act, letter)
		return true
	return false


func tick(delta: float) -> void:
	if d.e_state in [Duel.EState.INTRO, Duel.EState.FINISHER, Duel.EState.DEAD] or d.tutorial:
		if not ask.is_empty():
			_settle()
		if _water != null:
			_water.queue_free()
			_water = null
		if act == "grave" and level > 0.0:
			_bury(-3.0)
		return
	_rule(delta)
	if bot != null:
		bot.call(&"look")
	if ask.is_empty():
		if d.e_state == Duel.EState.IDLE and _pool.is_empty() and combos >= due and has_method("_ask_" + act) and d.p_state == Duel.PState.READY:
			due = combos + int(row.get("every", 4))
			asked += 1
			call("_ask_" + act)
		return
	if d.e_state != Duel.EState.IDLE:
		# A spell or a shot broke in on it.
		_settle()
		return
	d.e_timer = 5.0  # held, past any slow frame: the next combo waits for the answer
	ask.age = float(ask.age) + delta
	ask.left = float(ask.left) - delta
	if bot != null:
		bot.call(&"answer")
		if ask.is_empty():
			return
	if has_method("_hold_" + act):
		call("_hold_" + act, delta)
	if not ask.is_empty() and float(ask.left) <= 0.0:
		call("_done_" + act, false)


# ---------------------------------------------------------------- the parts every act is made of

func _put(title: String, line: String, seconds: float, more := {}) -> void:
	ask = {"title": title, "line": line, "left": seconds, "total": seconds, "age": 0.0, "guard": d._block_wanted}
	ask.merge(more)
	d.e_timer = 5.0  # held from this very tick
	d.enemy.play(&"taunt")
	d.sfx.play("tell", -10.0, 0.0, 0.6)
	if d._bot != "":
		print("ACT %s ask %d" % [act, asked])


func _settle() -> void:
	ask = {}
	if d.e_state == Duel.EState.IDLE:
		d.e_timer = 0.45
	d.enemy.visible = true
	if act == "bow":
		create_tween().tween_property(d.enemy, "rotation:x", _bend, 0.18)
	if _swell != null:
		_swell.kill()
		_swell = null
		create_tween().tween_property(d.enemy, "scale", _stature, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _home != Vector3.INF:
		d.enemy.position = _home
		_home = Vector3.INF


func _say(key: String) -> void:
	var l: Variant = row.get("say", {}).get(key, "")
	if l is Array:
		l = l[mini(asked, (l as Array).size()) - 1] if asked > 0 else l[0]
	if str(l) != "":
		said = str(l)
		said_at = Time.get_ticks_msec()


## The right answer: the foe stands open.
func _reward(word: String, seconds: float, posture := 0.0) -> void:
	_settle()
	_log("right")
	d.hud.banner(word, GOOD, 0.9)
	d.sfx.play("break", -10.0, 0.0)
	if posture > 0.0 and d.posture.e_gain(d.def.break_max * posture):
		return
	d.ai._open(seconds, "winded")


func _price(word: String, combo: Array) -> void:
	_settle()
	_log("wrong", word)
	d.hud.banner(word, BAD, 0.9)
	if not combo.is_empty():
		_next(combo)
	d.e_timer = 0.45


func _log(how: String, why := "") -> void:
	d.stats["acts_" + how] = int(d.stats.get("acts_" + how, 0)) + 1
	if d._bot != "":
		print("ACT %s %s %s" % [act, how, why])


## The next combo is this one, whatever the pool holds.
func _next(spec: Array) -> void:
	if _pool.is_empty():
		_pool = [d.def.combos, d.def.enraged_combos]
	d.def.combos = [_make(spec)]
	d.def.enraged_combos = []


func _make(spec: Array) -> Array:
	var least := INF
	for c: Array in (_pool[0] if not _pool.is_empty() else d.def.combos):
		for a: AttackDef in c:
			least = minf(least, a.damage)
	return EnemyDef._combos([spec], least)[0]


## Guard held on purpose: pressed after the slip came.
func _kneels() -> bool:
	if ask.guard and not d._block_wanted:
		ask.guard = false
	return d._block_wanted and not ask.guard


func _no(word: String) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_said.get(word, -9999)) > 900:
		_said[word] = now
		d.hud.float_text(word, d.player.get_clash_point() + Vector3(0, 0.6, 0), GOOD)


func _along() -> Vector3:
	var v := d.enemy.position - d.player.position
	return Vector3(v.x, 0, v.z).normalized()


# ---------------------------------------------------------------- the Cinder Warden: the toll

func _toll() -> int:
	return int((row.toll as Array)[mini(asked, (row.toll as Array).size()) - 1])


func _ask_toll() -> void:
	var line := "HOLD BLOCK TO PAY.  CUT TO REFUSE."
	_put("TOLL: %d GARLIC" % _toll(), line, 4.5, {"held": 0.0})
	_say("ask")


func _hold_toll(delta: float) -> void:
	ask.held = float(ask.held) + delta if _kneels() else 0.0
	if float(ask.held) >= 0.35:
		var pay := mini(_toll(), int(Run.data.gold))
		Run.data.gold = int(Run.data.gold) - pay
		_say("paid" if pay > 0 else "poor")
		_reward("PAID" if pay > 0 else "LET OFF", 2.6)


func _cut_toll(_l: String) -> void:
	_say("refused")
	_price("REFUSED", [["O", 1.2, 1.3]])


func _done_toll(_ok: bool) -> void:
	_say("bored")
	_settle()


# ---------------------------------------------------------------- the Ashbound Duelist: the bow

func _ask_bow() -> void:
	_put("SHE BOWS", "KEEP THY BLADE STILL.", 3.4 if d.enraged else 2.3, {"baits": 2 if d.enraged else 0})
	_say("ask")
	_bend = d.enemy.rotation.x
	create_tween().tween_property(d.enemy, "rotation:x", _bend + 0.42, 0.45).set_trans(Tween.TRANS_SINE)


func _hold_bow(_delta: float) -> void:
	# Roused, she tests it: a start of the blade that comes to nothing.
	if int(ask.baits) > 0 and float(ask.age) > 1.1 * (3 - int(ask.baits)):
		ask.baits = int(ask.baits) - 1
		d.enemy.play(&"feint", 0, 0.3)
		d.sfx.play("whoosh", -10.0)


func _cut_bow(_l: String) -> void:
	_say("rude")
	_price("RUDE", [["R", 0.85, 1.0], ["L", 0.6, 1.0], ["R", 0.6, 1.0]])


func _done_bow(_ok: bool) -> void:
	_say("manners")
	_reward("MANNERS", 2.6)


# ---------------------------------------------------------------- Gravemaul: the maul sticks

## No slip: he simply jumps.
func _ask_stuck() -> void:
	_say("ask")
	_next([["T", 1.4, 1.3, "hs"]] if not d.enraged else [["R", 1.0, 1.0], ["T", 1.3, 1.3, "hs"]])
	if d._bot != "":
		print("ACT stuck ask %d" % asked)


func _rule_stuck() -> void:
	var open := d.e_state == Duel.EState.OPEN and d.open_reason == "winded" and d.cur_attack != null and d.cur_attack.slam
	if open and not _was_open:
		d.e_timer *= 1.8
		d.hud.banner("IT'S STUCK", GOOD, 1.2)
		_say("stuck")
		_log("right")
	_was_open = open


# ---------------------------------------------------------------- the Keeper of the Grave Gate: three bolts

func _ask_bolts() -> void:
	var order := ["L", "R", "U"]
	if d.rng == null:
		order.shuffle()
	_put("THREE BOLTS", "DRAW THEM IN ORDER BEFORE HE BARS THE GATE.", 4.2 if d.enraged else 5.4, {"marks": order, "at": 0})
	_say("ask")


func _cut_bolts(l: String) -> void:
	if l != ask.marks[int(ask.at)]:
		ask.at = 0
		d.sfx.play("clang", -6.0)
		_no("IT SLIPS BACK")
		return
	ask.at = int(ask.at) + 1
	d.sfx.play("block", -2.0, 0.0, 0.8 + 0.12 * int(ask.at))
	if int(ask.at) >= 3:
		level = 0.0
		_say("drawn")
		_reward("THE GATE IS OPEN", 2.8, 0.35)


func _done_bolts(_ok: bool) -> void:
	level = float(row.get("barred", 9.0))
	_say("barred")
	_price("BARRED", [])


# ---------------------------------------------------------------- the Hollow Regent: the Regent says

const DECREES := {"kneel": ["KNEEL", "HOLD BLOCK"], "rise": ["RISE", "CUT UP"], "bow": ["BOW", "CUT DOWN"]}


func _ask_says() -> void:
	var n := 4 if d.enraged else 3
	var list := []
	for i in n:
		list.append([["kneel", "rise", "bow"].pick_random(), randf() > 0.4])
	# At least one trap, and never the first: the rule is learnt before it is broken.
	list[0][1] = true
	list[randi_range(1, n - 1)][1] = false
	var who := str(row.get("who", "THE REGENT SAYS"))
	_put("", "", 60.0, {"list": list, "i": -1, "gap": 0.9})
	ask.title = who
	ask.line = "OBEY HIM. BUT ONLY WHEN HE SAYS HE SAYS SO."
	ask.gap = 2.4 if asked == 1 else 1.3
	_say("ask")


func _hold_says(delta: float) -> void:
	ask.gap = float(ask.gap) - delta
	var i := int(ask.i)
	if i >= 0 and not ask.get("met", false):
		var what: String = ask.list[i][0]
		if what == "kneel" and _kneels():
			_obeyed("kneel")
			if ask.is_empty():
				return
	if float(ask.gap) > 0.0:
		return
	if i >= 0 and ask.list[i][1] and not ask.get("met", false):
		_say("deaf")
		_price("DISOBEDIENT", [["L", 0.9, 1.0], ["R", 0.7, 1.0], ["O", 0.85, 1.4]])
		return
	i += 1
	if i >= (ask.list as Array).size():
		_say("heard")
		_reward("OBEDIENT", 3.0, 0.3)
		return
	ask.i = i
	ask.met = false
	ask.guard = d._block_wanted
	ask.gap = 1.35 if d.enraged else 1.7
	ask.span = ask.gap
	var who := str(row.get("who", "THE REGENT SAYS"))
	var word: Array = DECREES[ask.list[i][0]]
	ask.title = (who + ": " if ask.list[i][1] else "") + word[0]
	ask.line = word[1]
	d.sfx.play("tell", -8.0, 0.0, 0.9)


func _obeyed(what: String) -> void:
	var i := int(ask.i)
	if i < 0 or ask.get("met", false):
		return
	if not ask.list[i][1]:
		_say("trap")
		_price("HE DID NOT SAY SO", [["O", 1.0, 1.4], ["L", 0.75, 1.0]])
		return
	if what == ask.list[i][0]:
		ask.met = true
		ask.line = "GOOD."
		d.sfx.play("block", -6.0)


func _cut_says(l: String) -> void:
	_obeyed({"U": "rise", "D": "bow"}.get(l, ""))


func _done_says(_ok: bool) -> void:
	_settle()


# ---------------------------------------------------------------- the Drowned Abbess: the tide

func _rule_tide(delta: float) -> void:
	if combos < int(row.get("first", 2)):
		return
	var was := level
	if _water == null:
		_water = _pool_of_mire()
		_foot = _water.position.y
	_water.position.y = _foot + lerpf(-0.08, 0.85, level) + 0.03 * sin(float(d.stats.time) * 1.7)
	level = clampf(level + delta * float(row.get("rise", 0.035)) * (1.4 if d.enraged else 1.0), 0.0, 1.0)
	if d.stats.parries > _parries:
		level = maxf(level - float(row.get("ebb", 0.16)) * (d.stats.parries - _parries), 0.0)
	_parries = d.stats.parries
	if was < 0.02 and level > 0.0 and not _said.has("tide"):
		_said.tide = 0
		_say("ask")
		d.hud.banner("THE TIDE COMES IN", GOOD, 1.6)
	if was < 1.0 and level >= 1.0:
		_say("deep")
		_log("wrong", "deep")
		d.hud.banner("NO ROOM TO DODGE. PARRY TO TURN IT.", BAD, 1.4)
		d.sfx.play("slam", -8.0, 0.0, 0.7)


## The water over the whole floor, and a bone ring where it meets each of the two.
func _pool_of_mire() -> Node3D:
	var mats: GDScript = load("res://scripts/mats.gd")
	var root := Node3D.new()
	d.add_child(root)
	root.global_position = d.player.global_position.lerp(d.enemy.global_position, 0.5)
	var sheet := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 9.0
	disc.bottom_radius = 9.0
	disc.height = 0.01
	disc.radial_segments = 32
	disc.rings = 0
	sheet.mesh = disc
	sheet.material_override = mats.call(&"std", {"albedo_color": Color(0.11, 0.24, 0.3, 0.66), "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA})
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sheet)
	for who: Node3D in [d.player, d.enemy]:
		for r: float in [0.55, 0.95]:
			var ring := MeshInstance3D.new()
			var t := TorusMesh.new()
			t.inner_radius = r
			t.outer_radius = r + 0.05
			t.rings = 24
			t.ring_segments = 4
			ring.mesh = t
			ring.scale = Vector3(1.0, 0.2, 1.0)
			ring.material_override = mats.call(&"std", {"albedo_color": Color(0.94, 0.91, 0.82, 0.75 if r < 0.9 else 0.35), "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA})
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(ring)
			ring.global_position = Vector3(who.global_position.x, root.global_position.y + 0.02, who.global_position.z)
	return root


# ---------------------------------------------------------------- Big Gaz: the breath

func _ask_breath() -> void:
	_put("BIG GAZ BREATHES IN", "CUT HIM BEFORE HE BREATHES OUT.", 3.6, {"need": 6 if d.enraged else 4, "got": 0})
	_say("ask")
	# He fills like a bellows.
	_stature = d.enemy.scale
	_swell = create_tween()
	_swell.tween_property(d.enemy, "scale", _stature * Vector3(1.32, 1.12, 1.32), 3.6)


func _cut_breath(l: String) -> void:
	ask.got = int(ask.got) + 1
	d.enemy.play(&"hit", -1 if l == "L" else 1, 0.1)
	d.fx._burst(d.enemy.get_clash_point(), 6)
	d.p_timer = 0.16
	if int(ask.got) >= int(ask.need):
		_say("cough")
		_reward("HE'S SWALLOWED IT", 3.0, 0.2)


func _done_breath(_ok: bool) -> void:
	_say("fire")
	d.fx._burst2(d.enemy.get_clash_point(), 28)
	_price("HERE IT COMES", [["T", 1.0, 1.5, "h"]])


# ---------------------------------------------------------------- the Precentor: the verse

func _ask_verse() -> void:
	var n := clampi(2 + asked, 3, 5)
	_verse = ""
	for i in n:
		var l: String = ["L", "R", "U"].pick_random()
		while _verse.ends_with(l + l):
			l = ["L", "R", "U"].pick_random()
		_verse += l
	_put("HE SINGS THE VERSE", "LEARN IT. HE WILL SWING IT." if not d.enraged else "LEARN IT. HE WILL NOT SHOW IT TWICE.", 0.7 * n + 0.9, {"sung": 0})
	_say("ask")


func _hold_verse(_delta: float) -> void:
	var n := mini(int(float(ask.age) / 0.7) + 1, _verse.length())
	if n > int(ask.sung):
		ask.sung = n
		d.sfx.play("tell", -6.0, 0.0, {"L": 0.8, "R": 1.0, "U": 1.25}[_verse[n - 1]])


func _cut_verse(_l: String) -> void:
	_no("HUSH")


func _done_verse(_ok: bool) -> void:
	_settle()
	var spec := []
	for i in _verse.length():
		spec.append([{"L": "L", "R": "R", "U": "O"}[_verse[i]], 1.0 if i == 0 else 0.85, 1.0])
	_verse_hits = _hits
	_next(spec)
	d.e_timer = 0.4


func _rule_verse() -> void:
	# The verse is over when the combo that sang it is, or when a parry in it broke him.
	if _verse == "" or not ask.is_empty() or not _pool.is_empty():
		return
	if d.e_state == Duel.EState.WINDUP or (d.e_state == Duel.EState.RECOVER and d.combo_i < _verse.length() - 1):
		return
	_verse = ""
	if _hits > _verse_hits:
		_log("wrong")
		return
	_log("right")
	_say("lost")
	if d.e_state == Duel.EState.OPEN and d.open_reason != "posture":
		d.hud.banner("HE HAS LOST HIS PLACE", GOOD, 1.0)
		d.e_timer = maxf(d.e_timer, 3.0)


# ---------------------------------------------------------------- the Unburied King: the grave

func _bury(by: float) -> void:
	var was := level
	level = clampf(level + by, 0.0, 3.0)
	d.dodge_regen = _regen * (1.0 - 0.22 * level)
	create_tween().tween_property(d.player, "position:y", d.player_home.y - 0.24 * level, 0.18)
	if d.fx.cel:
		(load("res://scripts/fx.gd") as GDScript).call(&"land_dust", d, d.fx.cel_feet(d.player), 0.7)
	if level > was:
		d.sfx.play("slam", -12.0, 0.0, 1.3)
		if not _said.has("grave"):
			_said.grave = 0
			_say("grave")
		if level >= 3.0:
			d.hud.banner("BURIED. PARRY TO CLIMB OUT.", BAD, 1.4)


func _rule_grave() -> void:
	if d.stats.perfect > _perfect or (level >= 3.0 and d.stats.parries > _parries):
		_bury(-1.0)
	_perfect = d.stats.perfect
	_parries = d.stats.parries
	if d.e_hp <= d.def.max_hp * float(row.get("mistake", 0.4)):
		due = mini(due, combos)


func _ask_grave() -> void:
	# Once: he takes the heir for his own child.
	if d.e_hp > d.def.max_hp * float(row.get("mistake", 0.4)) or _gentle:
		asked -= 1
		return
	_gentle = true
	_put("HE THINKS THEE HIS SON", "STAY THY HAND, OR DO NOT.", 4.5)
	_say("ask")


func _cut_grave(_l: String) -> void:
	_say("struck")
	_price("HE REMEMBERS", [["R", 1.05, 1.2, "h"], ["O", 1.05, 1.5, "h"]])


func _done_grave(_ok: bool) -> void:
	if ask.is_empty():
		return
	_say("spared")
	_bury(-3.0)
	_reward("NAY. THA'S NOT HIM.", 4.0)


# ---------------------------------------------------------------- Jamsheed: the ledger

func _ask_ledger() -> void:
	var best := ""
	var most := 0
	for l in ["L", "R", "U", "D"]:
		var n := _cuts.count(l)
		if n > most:
			most = n
			best = l
	if best == "":
		asked -= 1
		return
	_known = best
	_cuts = ""
	_put("PAGE %d" % asked, {"L": "'CUTS LEFT.'", "R": "'CUTS RIGHT.'", "U": "'CUTS UP.'", "D": "'CUTS DOWN.'"}[best] + "  HE KNOWS THAT ONE NOW. USE ANOTHER.", 2.4)
	_say("ask")


func _cut_ledger(l: String) -> void:
	if l != _known and float(ask.left) > 0.4:
		_say("blot")
		_known = ""
		_reward("HE BLOTS THE PAGE", 1.8)


func _done_ledger(_ok: bool) -> void:
	_settle()


# ---------------------------------------------------------------- Rombald: he legs it

func _ask_legged() -> void:
	if _legged or d.e_hp > d.def.max_hp * 0.55:
		asked -= 1
		due = combos
		return
	_legged = true
	_throws = 0
	_put("HE'S LEGGED IT", "HE WILL THROW FROM THERE. SEND ONE BACK.", 1.9)
	_say("ask")
	_home = d.enemy.position
	d.enemy.set_walk(1.0)
	var tw := create_tween()
	tw.tween_property(d.enemy, "position", _home + _along() * float(row.get("back", 5.0)), 1.1)
	tw.tween_callback(func(): d.enemy.set_walk(0.0))


func _done_legged(_ok: bool) -> void:
	ask = {}  # not `_settle`: he stays where he ran to
	d.def.ranged = true
	_said.look = d.def.look.get("over", {})
	d.def.look["over"] = (_said.look as Dictionary).merged({"back_bow": true}, true)
	_throw()


func _throw() -> void:
	_throws += 1
	_rock_parry = d.stats.parries
	_next([["T", 1.35, 1.1]])
	d.e_timer = 0.5


## A stone over his head, thrown when the blow lands.
func _heft() -> void:
	_rock = MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.55
	m.height = 0.9
	m.radial_segments = 7
	m.rings = 4
	_rock.mesh = m
	_rock.material_override = load("res://scripts/mats.gd").std(Color("#69768F"))
	d.add_child(_rock)
	_rock.global_position = d.enemy.get_clash_point() + Vector3(0, 1.6, 0)


func _rule_legged() -> void:
	if not _legged or _throws == 0:
		return
	if _rock != null and d.e_state != Duel.EState.WINDUP:
		var back: bool = d.stats.parries > _rock_parry
		var rock := _rock
		_rock = null
		var tw := rock.create_tween()
		if not back:
			tw.tween_property(rock, "global_position", d.player.global_position, 0.18)
		else:
			rock.global_position = d.player.get_clash_point()
			tw.tween_property(rock, "global_position", d.enemy.get_clash_point(), 0.25)
		tw.tween_callback(rock.queue_free)
		if back or _throws >= int(row.get("throws", 3)):
			_come_back(back)
		else:
			_said.again = true
	elif _rock == null and _said.has("again") and d.e_state == Duel.EState.IDLE:
		_said.erase("again")
		_throw()


func _come_back(hit: bool) -> void:
	_throws = 0
	d.def.ranged = false
	d.def.look["over"] = _said.look
	_say("foot" if hit else "bored")
	_log("right" if hit else "wrong")
	d.hud.banner("RIGHT ON THE FOOT" if hit else "HE COMES BACK", GOOD if hit else BAD, 1.2)
	if _home != Vector3.INF:
		var tw := create_tween()
		tw.tween_property(d.enemy, "position", _home, 0.7)
		_home = Vector3.INF
	if hit:
		d.ai._open(3.6, "winded")


# ---------------------------------------------------------------- the Dancing Bear: the dance

func _ask_dance() -> void:
	var steps := []
	for i in 4 + mini(asked, 2):
		steps.append("L" if (i + asked) % 2 == 0 else "R")
	if d.enraged:
		steps[steps.size() - 1] = steps[steps.size() - 2]
	_put("HE HOLDS OUT A PAW", "DODGE THE WAY HE STEPS.", 1.4 + 1.5 * steps.size(), {"marks": steps, "at": 0, "was": d.p_state, "el": 0.0})
	_say("ask")


func _hold_dance(_delta: float) -> void:
	d.dodge_charges = maxf(d.dodge_charges, 1.0)  # nobody is winded at a dance
	var now := d.p_state
	var fresh := now == Duel.PState.DODGE and (int(ask.was) != Duel.PState.DODGE or d.dodge_elapsed < float(ask.el))
	ask.el = d.dodge_elapsed
	if fresh:
		if (d.dodge_dir < 0) == (ask.marks[int(ask.at)] == "L"):
			ask.at = int(ask.at) + 1
			d.sfx.play("land_heavy", -8.0, 0.0, 1.1)
			d.enemy.play(&"feint", 0, 0.2)
			if int(ask.at) >= (ask.marks as Array).size():
				_say("danced")
				_reward("HE IS DANCING", 3.4, 0.25)
				return
		else:
			_say("toes")
			_price("HIS TOES", [["L", 1.0, 1.0], ["R", 0.8, 1.0]])
			return
	ask.was = now


func _cut_dance(_l: String) -> void:
	_say("rude")
	_price("NOT THAT SORT OF DANCE", [["R", 1.05, 1.0], ["O", 1.0, 1.4, "h"]])


func _done_dance(_ok: bool) -> void:
	_say("alone")
	_price("HE DANCES ALONE", [])


# ---------------------------------------------------------------- the Peregrine: the stoop

func _ask_stoop() -> void:
	_put("SHE IS GONE UP", "WATCH THE SHADOW. DODGE LATE.", 2.4 if d.enraged else 3.0)
	_say("ask")
	_home = d.enemy.position
	var tw := create_tween()
	tw.tween_property(d.enemy, "position", _home + Vector3(0, 9, 0), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	(load("res://scripts/jamsheed_fx.gd") as GDScript).call(&"slam_warning", d, d.ai._slam_at(), 1.8, float(ask.total) + 1.2)


func _done_stoop(_ok: bool) -> void:
	_settle()
	_said.stoop = true
	_next([["T", 1.15, 1.7, "hs"]])
	d.e_timer = 0.05


func _rule_stoop() -> void:
	if not _said.has("stoop") or d.e_state not in [Duel.EState.OPEN, Duel.EState.IDLE] or not _pool.is_empty():
		return
	_said.erase("stoop")
	if d.e_state == Duel.EState.OPEN and d.open_reason == "winded" and d.cur_attack.slam:
		d.e_timer *= 1.6
		if d.stats.hits_taken == int(_said.get("hits", 0)):
			_say("turf")
			_log("right")
			d.hud.banner("TALONS IN THE TURF", GOOD, 1.0)
	_said.hits = d.stats.hits_taken


# ---------------------------------------------------------------- Neil the Seal: he nods off

const SNORE := 1.7   # seconds from one snore to the next
const LOUD := 0.95   # of it, the part that covers a noise


func _ask_snore() -> void:
	_put("NEIL HAS NODDED OFF", "ONE CUT TO A SNORE. NOT A SOUND IN BETWEEN.", SNORE * (5 if d.enraged else 4) + 0.6, {"need": 4 if d.enraged else 3, "got": 0, "snore": -1, "cut": -1})
	d.enemy.play(&"broken")
	_say("ask")


## Which snore is on, or -1 in the quiet.
func _snoring() -> int:
	var t := float(ask.age) - 0.6
	return int(t / SNORE) if t >= 0.0 and fmod(t, SNORE) < LOUD else -1


func _hold_snore(_delta: float) -> void:
	var n := _snoring()
	if n > int(ask.snore):
		ask.snore = n
		d.sfx.play("slam", -14.0, 0.0, 0.5)


func _cut_snore(l: String) -> void:
	var n := _snoring()
	if n < 0:
		_say("woke")
		_price("HE HEARD THAT", [["O", 1.05, 1.4, "h"], ["R", 0.85, 1.0]])
		return
	if n == int(ask.cut):
		_no("WAIT FOR THE NEXT")
		return
	ask.cut = n
	ask.got = int(ask.got) + 1
	d.fx._burst(d.enemy.get_clash_point(), 5)
	d.sfx.play("block", -10.0, 0.0, 0.8 if l == "L" else 0.9)
	if int(ask.got) >= int(ask.need):
		_say("slept")
		_reward("STILL ASLEEP", 3.2, 0.25)


func _done_snore(_ok: bool) -> void:
	_say("rested")
	_settle()


# ---------------------------------------------------------------- the White Doe: which light is hers

const DOE_SLOTS := ["L", "U", "R"]


func _ask_lights() -> void:
	var n := 5 if d.enraged else 3
	var each := 0.42 if d.enraged else 0.55
	var slot := randi() % 3
	var swaps := []
	var at := slot
	for i in n:
		# Hers moves in two of every three, so that watching it is worth the while.
		var to := (at + 1 + randi() % 2) % 3
		var from := at
		if i % 3 == 1:
			from = (at + 1) % 3
			to = (at + 2) % 3
		swaps.append([from, to])
		if from == at:
			at = to
	_put("FOLLOW HER LIGHT", "THREE LIGHTS IN THE MIST. THE GREEN ONE IS HERS.", 1.5 + n * each + 3.0, {"slot": slot, "swaps": swaps, "each": each, "ends": at, "from": 1.5})
	_say("ask")
	d.enemy.visible = false
	d.fx._burst2(d.enemy.get_clash_point(), 20)


func _hold_lights(_delta: float) -> void:
	if not ask.has("still") and float(ask.age) >= float(ask.from) + float(ask.each) * (ask.swaps as Array).size():
		ask.still = true
		ask.line = "WHICH IS SHE? CUT LEFT, UP OR RIGHT."
		d.sfx.play("tell", -8.0, 0.0, 1.2)


func _cut_lights(l: String) -> void:
	if not ask.has("still"):
		_no("NOT YET")
		return
	if l == DOE_SLOTS[int(ask.ends)]:
		_say("found")
		_reward("FOUND HER", 3.2, 0.25)
	elif l == "D":
		_no("LEFT, UP OR RIGHT")
	else:
		_say("mist")
		_price("ONLY MIST", [["O", 1.0, 1.3, "h"]])


func _done_lights(_ok: bool) -> void:
	_say("mist")
	_price("SHE HAS GONE ROUND", [["O", 1.1, 1.3, "h"]])


## Where each of the three lights stands now, in slots (0 left, 1 up, 2 right), for the drawing: `[place, hers, lift]`;
## one of a pair that changes places goes over and the other under, so that no two are ever on one spot.
func lights() -> Array:
	var where := [0.0, 1.0, 2.0]   # by light
	var holds := [0, 1, 2]         # which light is in a slot
	var lift := [0.0, 0.0, 0.0]
	var hers := int(ask.slot)
	var t := (float(ask.age) - float(ask.from)) / float(ask.each)
	for i in (ask.swaps as Array).size():
		if t <= float(i):
			break
		var a: int = ask.swaps[i][0]
		var b: int = ask.swaps[i][1]
		var k := smoothstep(0.0, 1.0, minf(t - i, 1.0))
		var la: int = holds[a]
		var lb: int = holds[b]
		where[la] = lerpf(a, b, k)
		where[lb] = lerpf(b, a, k)
		lift[la] = sin(PI * k)
		lift[lb] = -sin(PI * k)
		holds[a] = lb
		holds[b] = la
	return [[where[0], hers == 0, lift[0]], [where[1], hers == 1, lift[1]], [where[2], hers == 2, lift[2]]]


# ---------------------------------------------------------------- Captain Flash Maud: the big finish

func _ask_flash() -> void:
	var words := ["FIVE", "SIX", "SEVEN", "EIGHT!"]
	if d.enraged:
		words = ["FIVE", "SIX", "SEVEN", "SEVEN AND A BIT", "EIGHT!"] if asked % 2 == 1 else ["FIVE", "SIX", "SEVEN", "SEVEN AND A HALF", "NEARLY", "EIGHT!"]
	_put("THE BIG FINISH", "SHIELD THY EYES ON EIGHT. HOLD BLOCK, NOT BEFORE.", 60.0, {"words": words, "i": -1, "gap": 1.6 if asked == 1 else 1.0, "again": 0})
	ask.span = ask.gap
	_say("ask")


func _hold_flash(delta: float) -> void:
	var last: int = (ask.words as Array).size() - 1
	if int(ask.i) >= 0 and int(ask.i) < last and _kneels():
		ask.again = int(ask.again) + 1
		if int(ask.again) > 2:
			_dazzle()
			return
		_say("early")
		_no("TOO SOON")
		ask.i = -1
		ask.guard = true
		ask.gap = 0.9
		ask.span = 0.9
		ask.title = "FROM THE TOP"
		return
	ask.gap = float(ask.gap) - delta
	if float(ask.gap) > 0.0:
		return
	if int(ask.i) == last:
		if _kneels():
			_say("lit")
			d.hud.edge_flash(Color(1.0, 0.93, 0.7))
			_reward("SHE HAS DAZZLED HERSELF", 3.2, 0.25)
		else:
			_dazzle()
		return
	ask.i = int(ask.i) + 1
	ask.gap = 0.75
	ask.span = 0.75
	ask.title = ask.words[int(ask.i)]
	if int(ask.i) < last:
		ask.guard = d._block_wanted
	d.sfx.play("tell", -7.0, 0.0, 0.8 + 0.12 * int(ask.i))


func _dazzle() -> void:
	_say("blind")
	d.hud.edge_flash(Color.WHITE)
	_price("DAZZLED: NO TELLS", [["L", 1.05, 1.0], ["R", 0.85, 1.0]])
	_dark = combos + 1


func _cut_flash(_l: String) -> void:
	_no("SHE LIKES THE ATTENTION")


func _done_flash(_ok: bool) -> void:
	_settle()


# ---------------------------------------------------------------- the Night Foreman: three pulls and a rest

const SHIFT := 4  # beats: three pulls, then the rest


func _ask_pulls() -> void:
	_put("THREE PULLS AND A REST", "CUT DOWN ON EACH PULL. ON THE REST, NOT A FINGER.", 60.0, {"beat": -1, "beats": SHIFT * 2, "pulled": true, "gap": 2.0 if asked == 1 else 1.3})
	ask.span = ask.gap
	_say("ask")


func _resting() -> bool:
	return int(ask.beat) % SHIFT == SHIFT - 1


func _hold_pulls(delta: float) -> void:
	ask.gap = float(ask.gap) - delta
	if float(ask.gap) > 0.0:
		return
	if not ask.pulled and not _resting():
		_say("slack")
		_price("SLACKING", [["O", 1.1, 1.2, "h"], ["O", 0.9, 1.2, "h"], ["O", 0.9, 1.4, "h"]])
		return
	ask.beat = int(ask.beat) + 1
	if int(ask.beat) >= int(ask.beats):
		_say("done")
		_reward("CLOCKED OFF", 3.2, 0.25)
		return
	ask.pulled = false
	ask.gap = 0.8 if d.enraged else 1.0
	ask.span = ask.gap
	# Roused, he does not call the second round: it is the same as the first.
	ask.title = "KEEP IT GOING" if d.enraged and int(ask.beat) >= SHIFT else ("REST" if _resting() else "PULL")
	if not _resting():
		d.sfx.play("clang", -9.0, 0.0, 0.55)
		d.enemy.play(&"feint", 0, 0.2)


func _cut_pulls(l: String) -> void:
	if int(ask.beat) < 0:
		_no("WAIT FOR THE BELL")
	elif _resting():
		_say("break")
		_price("THAT WAS THY BREAK", [["L", 1.0, 1.0], ["R", 0.8, 1.0], ["L", 0.8, 1.0]])
	elif l != "D":
		_no("DOWN, ON THE ROPE")
	elif ask.pulled:
		_no("ONE PULL")
	else:
		ask.pulled = true
		d.sfx.play("block", -4.0, 0.0, 0.8)


func _done_pulls(_ok: bool) -> void:
	_settle()


# ---------------------------------------------------------------- Alderman Pomfret: the ballot

## What the papers say: plain ones first, and once he is roused the sort that he wrote himself.
const FOR := [["POMFRET", "MR POMFRET", "MORE POMFRET", "POMFRET AGAIN"], ["NOBODY BUT POMFRET", "NOT AGAINST POMFRET", "NO ONE BUT POMFRET", "YES, NOT NO"]]
const AGAINST := [["NOT POMFRET", "SOMEBODY ELSE", "A TURNIP"], ["ANYBODY BUT POMFRET", "NOT FOR POMFRET", "NO, NOT YES"]]


func _ask_ballot() -> void:
	_put("PAPER 1", "CUT THE PAPER THAT VOTES AGAINST HIM.", 60.0, {"need": 3 if d.enraged else 2, "got": 0})
	_paper()
	ask.gap = float(ask.gap) + (1.2 if asked == 1 else 0.0)
	ask.span = ask.gap
	_say("ask")


func _paper() -> void:
	var hard := 1 if d.enraged else 0
	var yes: Array = (FOR[hard] as Array).duplicate()
	yes.shuffle()
	ask.right = randi() % 3
	ask.papers = [yes[0], yes[1]]
	(ask.papers as Array).insert(int(ask.right), (AGAINST[hard] as Array).pick_random())
	ask.title = "PAPER %d OF %d" % [int(ask.got) + 1, int(ask.need)]
	ask.gap = 3.6
	ask.span = ask.gap


func _hold_ballot(delta: float) -> void:
	ask.gap = float(ask.gap) - delta
	if float(ask.gap) <= 0.0:
		_say("late")
		_price("COUNTED AS A YES", [["O", 1.1, 1.4, "h"]])


func _cut_ballot(l: String) -> void:
	var at := ["L", "U", "R"].find(l)
	if at < 0:
		_no("LEFT, UP OR RIGHT")
		return
	if at != int(ask.right):
		_say("elected")
		_price("POMFRET IS ELECTED", [["L", 1.0, 1.0], ["R", 0.8, 1.0], ["O", 1.0, 1.4, "h"]])
		return
	ask.got = int(ask.got) + 1
	d.sfx.play("block", -4.0, 0.0, 0.9 + 0.12 * int(ask.got))
	if int(ask.got) >= int(ask.need):
		_say("unseated")
		_reward("VOTED OUT", 3.2, 0.25)
		return
	_paper()


func _done_ballot(_ok: bool) -> void:
	_settle()


# ---------------------------------------------------------------- the Knocker-Up: knock back

func _ask_knock() -> void:
	var n := randi_range(3, 5) if d.enraged else randi_range(2, 4)
	var raps := []
	var at := 1.3 if asked == 1 else 0.9
	for i in n:
		raps.append(at)
		# Roused, he stops in the middle, as if that were the lot.
		at += 1.0 if d.enraged and i == n - 2 else 0.42
	_put("HE KNOCKS", "COUNT THEM. THEN KNOCK BACK AS MANY, AND STOP.", at + 4.2, {"raps": raps, "heard": 0, "ends": at + 0.2, "got": 0, "last": 0.0})
	_say("ask")


func _hold_knock(_delta: float) -> void:
	var raps: Array = ask.raps
	if int(ask.heard) < raps.size():
		if float(ask.age) >= float(raps[int(ask.heard)]):
			ask.heard = int(ask.heard) + 1
			ask.rapped = float(ask.age)
			d.sfx.play("block", 0.0, 0.0, 0.7)
			d.enemy.play(&"feint", 0, 0.15)
	elif not ask.has("still"):
		if float(ask.age) >= float(ask.ends):
			ask.still = true
			ask.title = "NOW THEE"
			ask.line = "ANY CUT IS A KNOCK. STOP WHEN IT IS AS MANY AS HIS."
	elif int(ask.got) > 0 and float(ask.age) - float(ask.last) > 1.1:
		if int(ask.got) == raps.size():
			_say("up")
			_reward("THA'RT UP", 3.2, 0.25)
		else:
			_say("wrong")
			_price("HE KNOCKED %d" % raps.size(), [["T", 1.0, 1.1], ["T", 0.8, 1.1]])


func _cut_knock(_l: String) -> void:
	if not ask.has("still"):
		_no("HE IS STILL KNOCKING")
		return
	ask.got = int(ask.got) + 1
	ask.last = float(ask.age)
	ask.left = maxf(float(ask.left), 1.5)  # time to stop in
	d.sfx.play("block", -3.0, 0.0, 1.1)


func _done_knock(_ok: bool) -> void:
	_say("asleep")
	_price("STILL IN BED", [["O", 1.1, 1.4]])


# ----------------------------------------------------------------

func _rule(delta: float) -> void:
	match act:
		"tide": _rule_tide(delta)
		"grave": _rule_grave()
		"stuck": _rule_stuck()
		"verse": _rule_verse()
		"legged": _rule_legged()
		"stoop": _rule_stoop()
		"bolts": level = maxf(level - delta, 0.0)


## The slip, its marks, and a rule's gauge.
class Over extends Control:
	var law
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var d: Duel = law.d
		if d.result != "" or d.e_state in [Duel.EState.INTRO, Duel.EState.FINISHER, Duel.EState.DEAD] or d.paused:
			return
		_gauge(d)
		var since: int = Time.get_ticks_msec() - law.said_at
		if law.said != "" and since < 4600:
			_spoken(d.hud._font, law.said)
		var ask: Dictionary = law.ask
		if ask.is_empty() or ask.title == "":
			return
		var font: Font = d.hud._font
		var w := minf(size.x - 24.0, 620.0)
		var r := Rect2((size.x - w) * 0.5, 146.0, w, 84.0)
		InkUi.slip(self, r)
		InkUi.words(self, font, ask.title, Vector2(size.x * 0.5, r.position.y + 38), 30, InkUi.INK, w - 40.0, true)
		InkUi.words(self, font, ask.line, Vector2(size.x * 0.5, r.position.y + 65), 17, InkUi.INK, w - 40.0, true)
		var left: float = clampf(float(ask.gap) / float(ask.get("span", 2.4)) if ask.has("gap") else float(ask.left) / float(ask.total), 0.0, 1.0)
		draw_rect(Rect2(r.position + Vector2(16, 76), Vector2((w - 32.0) * left, 3)), InkUi.RED)
		var c: Vector2 = Read.anchor(d, size)
		if ask.has("marks"):
			var n: int = ask.marks.size()
			for i in n:
				_mark(Vector2(c.x + (i - (n - 1) * 0.5) * 84.0, c.y), ask.marks[i], Color(Read.BONE, 0.3) if i < int(ask.at) else (Read.BLOOD if i == int(ask.at) else Read.BONE))
		elif law.act == "lights":
			_lights(c)
		elif law.act == "snore":
			_snore(c, font)
		elif law.act == "pulls":
			_pulls(c)
		elif law.act == "ballot":
			_ballot(c, font)
		elif law.act == "knock":
			_knock(c, font)
		elif law.act == "verse":
			var n2: int = law._verse.length()
			for i in int(ask.get("sung", 0)):
				_mark(Vector2(c.x + (i - (n2 - 1) * 0.5) * 84.0, c.y), law._verse[i], Read.BLOOD if i == int(ask.sung) - 1 else Read.BONE)
		elif law.act == "breath":
			_pips(c, int(ask.need), int(ask.got))

	## In steps of width: a slip's shape is kept for good (InkUi `_keep`).
	func _spoken(font: Font, text: String) -> void:
		var wide := minf(ceilf((text.length() * 8.6 + 50.0) / 120.0) * 120.0, size.x - 20.0)
		var r := Rect2((size.x - wide) * 0.5, size.y * 0.69, wide, 36.0)
		InkUi.slip(self, r)
		InkUi.words(self, font, text, Vector2(size.x * 0.5, r.position.y + 24), 17, InkUi.INK, wide - 30.0, true)

	func _mark(at: Vector2, letter: String, col: Color) -> void:
		var v: Vector2 = Read.DIRS[letter] * 30.0
		Read.brush(self, at - v, at + v, 18.0, col)

	## Three wisps in the mist; hers is jade until the first swap, then all are bone.
	func _lights(c: Vector2) -> void:
		var ask: Dictionary = law.ask
		var known: bool = float(ask.age) < float(ask.from) - 0.1
		var i := 0
		for l: Array in law.lights():
			i += 1
			var k: float = float(l[0]) - 1.0
			var at := c + Vector2(k * 190.0, -70.0 + absf(k) * 80.0 - 85.0 * float(l[2]) + 5.0 * sin(t * 3.0 + i * 2.0))
			var col: Color = Color("#3FE0B0") if l[1] and known else Read.BONE
			for r: Array in [[46.0, 0.10], [32.0, 0.22]]:
				draw_circle(at, r[0], Color(col, r[1]))
			var pts := PackedVector2Array()
			for j in 14:
				var a := TAU * j / 14.0
				var up := maxf(-sin(a), 0.0)
				pts.append(at + Vector2(cos(a) * 15.0 * (1.0 - 0.55 * up), sin(a) * 15.0 - up * up * (17.0 + 4.0 * sin(t * 9.0 + i))))
			draw_colored_polygon(pts, col)
			pts.append(pts[0])
			draw_polyline(pts, Read.INK, 4.0, true)
		if ask.has("still"):
			_mark(c + Vector2(-190, 74), "L", Read.BLOOD)
			_mark(c + Vector2(0, 14), "U", Read.BLOOD)
			_mark(c + Vector2(190, 74), "R", Read.BLOOD)

	func _snore(c: Vector2, font: Font) -> void:
		var ask: Dictionary = law.ask
		var on: bool = law._snoring() >= 0
		var used: bool = on and law._snoring() == int(ask.cut)
		var r := Rect2(minf(c.x + 90.0, size.x - 250.0), c.y - 110.0, 240.0, 56.0)  # beside his head, not over it
		InkUi.slip(self, r, 5)
		var shake := Vector2(3.0 * sin(t * 40.0), 2.0 * sin(t * 53.0)) if on else Vector2.ZERO
		InkUi.words(self, font, "HWOOOORRRK" if on else "...", Vector2(r.position.x + 120.0, r.position.y + 39) + shake, 32 if on else 24, InkUi.RED if on and not used else InkUi.INK, 210.0, true)
		_pips(r.position + Vector2(120.0, 78.0), int(ask.need), int(ask.got))

	## The shift, beat by beat: a stroke of the rope for a pull, an empty ring for the rest.
	func _pulls(c: Vector2) -> void:
		var beat: int = law.ask.beat
		var hidden: bool = law.d.enraged and beat >= 4
		for i in 4:
			var at := Vector2(c.x + (i - 1.5) * 84.0, c.y)
			var on: bool = beat >= 0 and beat % 4 == i and not hidden
			if i < 3:
				_mark(at, "D", (Color(Read.BONE, 0.3) if law.ask.pulled else Read.BLOOD) if on else Read.BONE)
			else:
				draw_arc(at, 24.0, 0.0, TAU, 28, Read.INK, 13.0, true)
				draw_arc(at, 24.0, 0.0, TAU, 28, Read.BLOOD if on else Read.BONE, 7.0, true)

	## The three papers, each on the side that a cut takes it from.
	func _ballot(c: Vector2, font: Font) -> void:
		var wide := minf((size.x - 40.0) / 3.0, 236.0)
		for i in 3:
			var mid := Vector2(size.x * 0.5 + (i - 1) * (wide + 8.0), c.y - (150.0 if i == 1 else 60.0))
			InkUi.slip(self, Rect2(mid - Vector2(wide * 0.5, 26.0), Vector2(wide, 52.0)), 5)
			InkUi.words(self, font, law.ask.papers[i], mid + Vector2(0, 7), 20, InkUi.INK, wide - 26.0, true)
			_mark(mid + Vector2(0, 64), ["L", "U", "R"][i], Read.BLOOD)

	func _knock(c: Vector2, font: Font) -> void:
		var ask: Dictionary = law.ask
		if ask.has("still"):
			if int(ask.got) > 0:
				_pips(c, int(ask.got), int(ask.got))
		elif float(ask.age) - float(ask.get("rapped", -9.0)) < 0.24:
			var r := Rect2(minf(c.x + 90.0, size.x - 190.0), c.y - 110.0, 180.0, 56.0)
			InkUi.slip(self, r, 5)
			InkUi.words(self, font, "KNOCK", Vector2(r.position.x + 90.0 + 3.0 * sin(t * 50.0), r.position.y + 39), 32, InkUi.RED, 150.0, true)

	func _pips(c: Vector2, n: int, got: int) -> void:
		for i in n:
			var at := Vector2(c.x + (i - (n - 1) * 0.5) * 34.0, c.y)
			draw_circle(at, 10.0, Read.INK)
			draw_circle(at, 7.0, Read.BLOOD if i < got else Read.BONE)

	func _gauge(d: Duel) -> void:
		var at := Vector2(size.x * 0.5, size.y * 0.81)
		if law.act == "grave" and law.level > 0.0:
			for i in 3:
				draw_circle(at + Vector2((i - 1) * 26.0, 0), 9.0, Read.INK)
				draw_circle(at + Vector2((i - 1) * 26.0, 0), 6.0, Read.BLOOD if i < int(law.level) else Read.BONE)
		elif law.act == "ledger" and law._known != "" and law.ask.is_empty():
			_mark(at, law._known, Color(Read.BONE, 0.5))
			draw_line(at + Vector2(-34, 26), at + Vector2(34, -26), Read.BLOOD, 5.0, true)

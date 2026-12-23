extends Node
## Room laws: a hall's room changes a duel's rules (docs/DUNGEONS.md, "Room laws"). duel.gd loads this only when its host
## set `laws`; the duel asks it through three calls, and a law answers the ones it cares about:
##
##   stops(what)      true: the hero may not. Asked for "dodge" (duel.gd input_dodge) and "flask" (input_potion); and
##                    "tell" (hud.gd _draw_telegraph): the HUD may not draw the tell, the law draws its own.
##   value(what, v)   a number, changed or not: "cut" (a swipe's damage to an open foe, after element and combos), "hurt"
##                    (a blow's damage to the hero, before armour), "gold" (the bonus garlic of a kill).
##   event(what)      something happened. "begin", "windup" (the foe starts a blow: d.cur_attack, its tell just set),
##                    "foe_break" and "hero_break" (a posture bar is full), "foe_down" (duel.gd _finish: the foe in front
##                    is about to die). True from one of these three: the law took it over.
##   tick(delta)      every step of the fight, in game time.
##
## To add a law: a row in LAWS, and its case in the calls it needs. Its numbers come from the room's data ({"law": "wind",
## "rate": 3}), read with num(law, key, default). A law reports to its hall with tell_host(name, args): the hall's bus
## carries it as the event "duel_<name>".
##
## `Duel.laws` is shared with the fights against groups (docs/GROUP_FIGHTS.md: gap_min, party, ban, ...): a key that is not
## asked for by name here is not a law of a room, and is left alone.

const Tune := preload("res://scripts/combat_tune.gd")
const Read := preload("res://scripts/duel_read.gd")

## law: [its name on screen, what it says as the fight begins]
const LAWS := {
	"no_dodge": ["NARROW", "Narrow: there is no room to dodge. Parry, or block a thrust."],
	"oath": ["OATH", "Oath: no flask may be drunk here. The spoils are better for it."],
	"beam": ["ON THE BEAM", "A broken guard is a fall, for either of you."],
	"narrow": ["NARROW", "The walls are at your shoulders. Parry, or block a thrust."],
	"dark": ["DARK", "The lantern is out. Listen for the blade."],
	"wind": ["WIND", "The wind pulls at your guard. Do not let it wait."],
	"sealed": ["SEALED", "Its seal turns every blade but one. Break its guard."],
	"quiet": ["QUIET", "Something sleeps beyond. A blow that lands on you will wake it."],
	"form": ["ONE FORM", "It has only ever learned one form. Mind the order of it."],
	"bell_order": ["THE BELLS", "The strokes they wear say who falls first."],
	"thirds": ["THREE LAWS", "It keeps three laws, one after another. Watch for the turn."],
	"shadow": ["INK SHADOW", "It fights as you fought last. Do what you did not."],
}
## Laws that say nothing: "echo" only listens (the piece `shadow` lays it).

var d: Duel
var _said := {}
var _over: Control
## quiet: the blocks counted and the guard before the last of them.
var _blocks := 0
var _guard := 0.0
## bell_order: who has been called back; the figure lying down until it gets up.
var _risen := {}
## shadow: the cut the hero used most.
var _known := ""
var _ink_t := 0.0
## thirds: which of its `order` holds now.
var _third := 0


func _init(owner_duel: Duel) -> void:
	d = owner_duel
	if d.laws.has("thirds"):
		_third_law(0)


func has(law: String) -> bool:
	return d.laws.has(law) or (law == "no_dodge" and d.laws.has("narrow"))


func num(law: String, key: String, fallback: float) -> float:
	return float((d.laws.get(law, {}) as Dictionary).get(key, fallback))


func word(law: String, key: String, fallback := "") -> String:
	return str((d.laws.get(law, {}) as Dictionary).get(key, fallback))


func tell_host(event_name: String, args := {}) -> void:
	if d.host != null and d.host.has_method("duel_event"):
		d.host.duel_event(event_name, args)


func stops(what: String) -> bool:
	match what:
		"dodge":
			if has("no_dodge") or has("beam"):
				_no("NO ROOM")
				return true
		"flask":
			if has("oath"):
				_no("SWORN")
				return true
		"tell":
			return has("dark") and d.e_state == Duel.EState.WINDUP and not d.tutorial
	return false


func value(what: String, v: float) -> float:
	match what:
		"cut":
			_echo()
			if has("sealed") and d.element != word("sealed", "element"):
				if not _said.has("sealed"):
					_said.sealed = 0
					d.hud.float_text("SEALED", d.enemy.get_clash_point() + Vector3(0, 1.1, 0), Items.ELEMENT_COLORS.get(word("sealed", "element"), Color.WHITE))
				v *= num("sealed", "share", 0.35)
			if has("shadow") and _known != "" and not d.slash_seq.is_empty() and d.slash_seq[-1] == _known:
				_no("KNOWN")
				v *= num("shadow", "share", 0.35)
		"hurt":
			if has("quiet"):
				_noise()
		"gold":
			if has("oath"):
				# On top of the kill's own garlic: a share of what a foe of this level pays.
				return v + num("oath", "gold", 0.5) * (6.0 + d.foe_level() * 3.3)
	return v


func event(what: String) -> bool:
	match what:
		"begin":
			_begin()
		"windup":
			if has("dark"):
				_dark_tell()
		"foe_down":
			return has("bell_order") and _called_back()
		"foe_break":
			if has("beam"):
				_foe_falls()
				return true
		"hero_break":
			if has("beam"):
				# The bar stays full until the duel is gone, so it may ask again: one fall is told.
				if not _said.has("fall"):
					_said.fall = 0
					tell_host("fall", {"who": "hero"})
					d.fall_out.call_deferred()
				return true
	return false


## thirds: the foe's health is in as many parts as `order` has laws (names, or tables as in a room's `laws`), and each part is
## fought under its own. Called with the part; the one before it is taken off.
func _third_law(n: int) -> void:
	var order: Array = d.laws.thirds.order
	for i in order.size():
		var row: Variant = order[i]
		var law := str(row.law) if row is Dictionary else str(row)
		if i == n:
			d.laws[law] = row if row is Dictionary else {}
		else:
			d.laws.erase(law)
	_third = n


func _tick_thirds() -> void:
	var order: Array = d.laws.thirds.order
	var n := clampi(int((1.0 - d.e_hp / d.def.max_hp) * order.size()), 0, order.size() - 1)
	if n <= _third or d.e_state not in [Duel.EState.IDLE, Duel.EState.RECOVER]:
		return
	_third_law(n)
	var law := str(order[n].law) if order[n] is Dictionary else str(order[n])
	d.hud.banner(LAWS[law][0], Color(0.72, 0.9, 0.78), 2.0)
	d.hud.caption(LAWS[law][1])
	Sfx.ui("bell")
	_lay(law)
	tell_host("law", {"law": law, "part": n + 1})


func tick(delta: float) -> void:
	if has("thirds"):
		_tick_thirds()
	if has("wind") and not d.blocking and not d.posture.p_stunned and d.e_state not in [Duel.EState.INTRO, Duel.EState.FINISHER, Duel.EState.DEAD]:
		# The guard's own recovery (Tune.B1.p_drain_rate a second) times `rate` blows away again: recovery is slower, and
		# a guard that does not rest leaks. The wind alone never takes the last `floor` of it.
		var low := d.shield_max * num("wind", "floor", 0.25)
		if d.shield > low:
			d.shield = maxf(d.shield - float(Tune.B1.p_drain_rate) * num("wind", "rate", 0.7) * delta, low)
	if has("shadow"):
		_ink_t -= delta
		if _ink_t <= 0.0:
			_ink_t = 0.4
			(load("res://scripts/dungeon_piece_shadow.gd") as GDScript).call(&"ink_over", d.enemy, d.laws.shadow.get("ink"))
	if has("quiet"):
		# A block costs no guard here (one that broke it stays broken).
		if int(d.stats.blocks) > _blocks and d.shield > 0.0:
			d.shield = maxf(d.shield, _guard)
		_blocks = int(d.stats.blocks)
		_guard = d.shield


func _begin() -> void:
	var lines := PackedStringArray()
	for law in d.laws:
		if LAWS.has(law):
			d.hud.banner(LAWS[law][0], Color(0.72, 0.9, 0.78), 2.0)
			lines.append(LAWS[law][1] if law != "sealed" else "Its seal turns every blade but one of %s. Break its guard." % word("sealed", "element"))
	if not lines.is_empty():
		d.hud.caption(" ".join(lines))
	_guard = d.shield
	for law in d.laws.keys():
		_lay(str(law))
	if has("dark") or has("wind") or has("thirds"):
		_over = Over.new()
		_over.law = self
		_over.show_behind_parent = true
		_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.hud.add_child(_over)
		_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## What a law changes in the foes when it begins.
func _lay(law: String) -> void:
	match law:
		"form":
			_teach_form(word("form", "order"))
		"shadow":
			_be_shadow(word("shadow", "moves"))
		"no_dodge", "narrow", "beam":
			# No blow that only a dodge answers: a slam is a plain thrust here, and a thrust can always be blocked.
			var defs: Array = [d.def]
			for o in d.others:
				defs.append(o.def)
			for e: EnemyDef in defs:
				for combo: Array in e.combos + e.enraged_combos:
					for a: AttackDef in combo:
						a.slam = false
						if a.dir == AttackDef.Dir.THRUST:
							a.heavy = false


## The foe's guard breaks on a beam: a lesser foe falls and is beaten; an elite or a guardian loses an execution's share
## of its health and climbs back.
func _foe_falls() -> void:
	var share := float(Tune.B1.exec_share.get(d.def.kind, 1.0)) if d.def.kind in ["elite", "guardian"] else 1.0
	var dmg := share * d.def.max_hp
	d.e_posture = 0.0
	d.hud.banner("THROWN FROM THE BEAM", Color(1.0, 0.85, 0.3), 0.9)
	tell_host("fall", {"who": "foe"})
	d.stats.sword_dmg += minf(dmg, d.e_hp)
	d._damage_enemy(dmg, true)
	if d.e_state == Duel.EState.FINISHER:
		d._finish()
	else:
		d.ai._open(float(Tune.B1.exec_after_open), "broken")


## Say once a second at most why the press did nothing.
func _no(word: String) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_said.get(word, -9999)) > 1000:
		_said[word] = now
		d.hud.float_text(word, d.player.get_clash_point() + Vector3(0, 0.6, 0), Color(0.72, 0.9, 0.78))


# ---------------------------------------------------------------- dark

## The blow begins: no glow on the blade, and its sound louder than ever, pitched by threat as duel_enemy.gd pitches it
## (a shot high, a thrust low, a heavy blow between). The ting of the parry window sounds as always.
func _dark_tell() -> void:
	d.enemy.set_tell(Color.BLACK, 0.1)
	var a := d.cur_attack
	var pitch := 1.28 if d.shot() != "" else (0.7 if a.slam or a.dir == AttackDef.Dir.THRUST else (0.84 if a.heavy else 1.0))
	d.sfx.play(String(Tune.READ.ting_sound), float(Tune.READ.ting_db), 0.02, pitch)


## Drawn under the duel's HUD: the dark itself and its thin line for a tell; streaks of wind.
class Over extends Control:
	var law
	var t := 0.0
	var k := 0.0

	func _process(delta: float) -> void:
		t += delta
		var d: Duel = law.d
		# The dark lifts for the finish.
		k = move_toward(k, 0.0 if d.e_state in [Duel.EState.FINISHER, Duel.EState.DEAD] or d.result != "" else 1.0, delta * 2.0)
		queue_redraw()

	func _draw() -> void:
		var d: Duel = law.d
		var s := size
		if law.has("wind"):
			for i in 7:
				var x := fposmod(t * (520.0 + 90.0 * i) + i * 371.0, s.x * 1.5) - s.x * 0.25
				var y := s.y * (0.16 + 0.1 * i) + 14.0 * sin(t * 1.7 + i)
				draw_line(Vector2(x, y), Vector2(x + 90.0 + 30.0 * (i % 3), y - 6.0), Color(Read.BONE, 0.16 * k), 2.0 + i % 2, true)
		if not law.has("dark"):
			return
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.01, 0.04, float(law.num("dark", "depth", 0.55)) * k))
		if not law.stops("tell") or d.cur_attack == null or d._feint_hold > 0.0:
			return
		var c: Vector2 = Read.anchor(d, s)
		var need := d.parry_need()
		var a := 0.35 + 0.35 * clampf(1.0 - d.e_left() / maxf(d.windup_total, 0.01), 0.0, 1.0)
		if need == "":
			for side in [-1.0, 1.0]:
				draw_polyline(PackedVector2Array([c + Vector2(side * 70.0, -26.0), c + Vector2(side * 92.0, 0), c + Vector2(side * 70.0, 26.0)]), Color(Read.BLOOD, a), 3.0, true)
			return
		var v: Vector2 = Read.DIRS[need] * Read.LENGTH * 0.42
		draw_line(c - v, c + v, Color(Read.BONE, a), 3.0, true)
		draw_circle(c + v, 5.0, Color(Read.BONE, a))


# ---------------------------------------------------------------- quiet

## The hero cried out: the fact `noise` ("noise:<room>" unless the law names one) is on in the hall.
func _noise() -> void:
	if _said.has("noise") or d.host == null or not d.host.has_method("set_fact"):
		return
	_said.noise = 0
	var fact := word("quiet", "noise", "noise:" + str(d.host.get("room")))
	d.host.set_fact(fact)
	tell_host("noise", {"fact": fact})
	d.hud.banner("IT HEARD YOU", Color(1.0, 0.5, 0.3), 1.0)


# ---------------------------------------------------------------- form and shadow: the foe's blows from a word

## Every combo of `e` becomes one: a blow for each letter (L, R, U; D is a thrust), timed and weighed as the blows of its
## own longest combo.
func _pattern(e: EnemyDef, letters: String) -> void:
	if letters == "" or e.combos.is_empty():
		return
	var own: Array = e.combos[0]
	for combo: Array in e.combos:
		if combo.size() > own.size():
			own = combo
	var out: Array = []
	for i in letters.length():
		var like: AttackDef = own[mini(i, own.size() - 1)]
		out.append(AttackDef.make({"L": AttackDef.Dir.LEFT, "R": AttackDef.Dir.RIGHT, "U": AttackDef.Dir.OVER}.get(letters[i], AttackDef.Dir.THRUST), like.windup, like.damage))
	e.combos = [out]
	e.enraged_combos = []


func _teach_form(order: String) -> void:
	_pattern(d.def, order)
	for o in d.others:
		_pattern(o.def, order)


## The hero's last cuts: the three most often made one after another are its combo, the most used of all slides off it.
func _be_shadow(moves: String) -> void:
	if moves.length() < 3:
		return
	var seen := {}
	for i in moves.length() - 2:
		var three := moves.substr(i, 3)
		seen[three] = int(seen.get(three, 0)) + 1
	var best := ""
	for three in seen:
		if best == "" or int(seen[three]) > int(seen[best]):
			best = three
	_pattern(d.def, best)
	for letter in "LRUD":
		if _known == "" or moves.count(letter) > moves.count(_known):
			_known = letter
	d.hud.caption("Your own shadow. It strikes as you struck, and your cut %s slides off it." % {"L": "to the left", "R": "to the right", "U": "upward", "D": "down"}[_known])


## echo: what the hero cuts, kept with the hall for the piece `shadow`.
func _echo() -> void:
	if not has("echo") or d.host == null:
		return
	# A combo's last cut empties slash_seq before its damage is asked: it is not heard.
	if not d.slash_seq.is_empty():
		d.host.set_meta("echo", (str(d.host.get_meta("echo", "")) + str(d.slash_seq[-1])).right(60))


# ---------------------------------------------------------------- bell_order

## A foe's place in the order (its encounter id is "hall:<hall>:<foe>"), 99 when it has no bell.
func _rank(enc: Dictionary) -> int:
	var order: Array = (d.laws.get("bell_order", {}) as Dictionary).get("order", [])
	var i := order.find(str(enc.get("id", "")).get_slice(":", 2))
	return i if i >= 0 else 99


## A foe has taken its last blow: the one in front, or, where the duel says which (`last_down`, an index in `foes`), that one.
## Before its turn, and not called back yet: it falls, the bell tolls, and it stands up with a part of its health. As it
## lies the duel is in its opening state, which nobody can strike in. A duel that can bring a foe back itself (`revive`)
## does so instead.
func _called_back() -> bool:
	var fallen: Dictionary = d._enc
	var i := int(d.get(&"last_down")) if d.get(&"last_down") != null else -1
	if i >= 0 and i < d.foes.size():
		fallen = d.foes[i].enc
	var mine := _rank(fallen)
	var first := mine
	for enc: Dictionary in [d._enc] + d.others.map(func(o): return o.enc):
		first = mini(first, _rank(enc))
	var who := str(fallen.get("id", "")).get_slice(":", 2)
	if first == mine or _risen.has(who):
		return false
	_risen[who] = true
	if i >= 0 and d.has_method(&"revive"):
		d.call(&"revive", i)
		_toll(who, first)
		return true
	d.fx._restore_time()
	d.player.play(&"finisher", 1, float(d._wf().finish))
	d.enemy.play(&"death")
	d.enemy.set_tell(Color.BLACK, 0.1)
	d.sfx.layer("L7")
	d.e_state = Duel.EState.INTRO
	d.e_timer = 2.0
	d.open_reason = ""
	d.riposte = ""
	d.lock = -1.0
	d.burn = 0.0
	d.bleed = 0.0
	d.chill = 0.0
	d.e_hp = d.def.max_hp * num("bell_order", "rise", 0.4)
	d.e_posture = 0.0
	d.posture.reset_foe()
	d.fx._cam_release()
	d.create_tween().tween_property(d, "cinematic", 0.0, 0.5)
	_toll(who, first)
	var node := d.enemy
	d.get_tree().create_timer(1.1).timeout.connect(func():
		if is_instance_valid(node) and d.result == "" and d.enemy == node and d.e_state == Duel.EState.INTRO:
			node.play(&"taunt"))
	return true


func _toll(who: String, first: int) -> void:
	d.hud.banner("OUT OF TURN", Color(0.45, 0.9, 0.65), 1.2)
	d.hud.caption("The bell calls it back. Another must fall first.")
	Sfx.ui("bell")
	tell_host("rose", {"id": who, "wanted": str(d.laws.bell_order.order[first])})

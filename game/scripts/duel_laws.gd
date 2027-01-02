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
	"stands": ["THREE STANDS", "It will not open at the first broken guard. Each one costs it a stand."],
	"shadow": ["INK SHADOW", "It fights as you fought last. Do what you did not."],
	"regrow": ["REGROWTH", "Left in peace, it mends. Keep at its guard."],
	"tempo": ["THE DRUM", "The drum keeps this fight. Cut on the beat."],
	"brittle": ["BRITTLE", "Brittle: all here is glass. Every blow that lands counts for more, yours and theirs."],
	"steam": ["STEAM", "The pots boil over. When the lid rattles, the steam is coming: listen for the blade."],
}
## Laws that say nothing here: "echo" only listens (the piece `shadow` lays it); "guest" is an uninvited guest's own rule, in dungeon_guest_law.gd.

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
## regrow: seconds since the foe's guard or health last took something, and what they stood at.
var _peace := 0.0
var _seen := Vector2.ZERO
## stands: which of its `order` holds now, the laws that came with it, and what is left of the pause before it.
var _stand := 0
var _laid: Array = []
## tempo: seconds since the drum's last beat; whether the foe's next blow has been set to a beat.
var _beat_t := 0.0
var _snapped := false
## steam: seconds into the pots' round; whether this round's rattle has sounded.
var _steam_t := 0.0
var _rattled := false
## dungeon_guest_law.gd, in such a fight only.
var _guest: Control


func _init(owner_duel: Duel) -> void:
	d = owner_duel
	if d.laws.has("stands"):
		var n := 0
		while d.host != null and d.host.has_method("has_fact") and n < _stands() - 1 and d.host.has_fact(_stand_fact(n + 1)):
			n += 1
		_set_stand(n)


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
			return (has("dark") or steam_on() or word("form", "ink") == "hidden") and d.e_state == Duel.EState.WINDUP and not d.tutorial
	return false


func value(what: String, v: float) -> float:
	if _guest != null:
		v = _guest.value(what, v)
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
			if has("tempo"):
				var on := on_beat()
				v *= num("tempo", "gain", 1.25) if on else num("tempo", "loss", 0.8)
				if on:
					d.hud.float_text("ON THE BEAT", d.enemy.get_clash_point() + Vector3(0, 1.4, 0), Color(0.85, 0.64, 0.25))
			if has("brittle"):
				v *= num("brittle", "cut", 1.4)
			if has("stands") and _stand < _stands() - 1:
				v = clampf(v, 0.0, maxf(d.e_hp - _stand_floor(), 1.0))
		"hurt":
			if has("quiet"):
				_noise()
			if has("brittle"):
				v *= num("brittle", "hurt", 1.4)
		"gold":
			if has("oath"):
				# On top of the kill's own garlic: a share of what a foe of this level pays.
				return v + num("oath", "gold", 0.5) * (6.0 + d.foe_level() * 3.3)
	return v


func event(what: String) -> bool:
	if _guest != null and _guest.event(what):
		return true
	match what:
		"begin":
			_begin()
		"windup":
			if has("dark") or steam_on():
				_dark_tell()
		"foe_down":
			return has("bell_order") and _called_back()
		"foe_break":
			if has("stands"):
				if _stand < _stands() - 1:
					_next_stand("guard")
					return true
				return false  # the last one is a guard broken like any other: it opens for the execution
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


# ---------------------------------------------------------------- stands

## stands: the foe's health is in as many parts as `order` has rows, and each part is a stand fought under its own laws (a
## row is a law's name, a table as in a room's `laws`, a list of either, or "" for none; a table with `unless` is left out
## while that fact is on). A stand ends with the foe's guard broken or that part of its health cut away: it gives ground
## instead of opening. Only the last one ends in an execution. Numbers: `guard` (2: times its own posture bar), `back` (metres it leaps
## away; the hero follows), `rest` (0: seconds; more than none, and the fight itself stops for that long, see dungeon.gd duel_event),
## `say` (a line for each turn). The stand reached is a fact of the hall, "stand:<foe>:<n>", so a hero who fell comes back to it.
func _stands() -> int:
	return (d.laws.stands.order as Array).size()


func _stand_fact(n: int) -> String:
	return "stand:%s:%d" % [_foe_id(), n]


func _foe_id() -> String:
	return str((d.foes[0].enc as Dictionary).get("id", "")).get_slice(":", 2) if not d.foes.is_empty() else ""


## The health this stand is fought down to.
func _stand_floor() -> float:
	return d.def.max_hp * (1.0 - float(_stand + 1) / _stands())


func _set_stand(n: int) -> void:
	for law in _laid:
		d.laws.erase(law)
	_laid = []
	_stand = n
	var rows: Variant = d.laws.stands.order[n]
	for row: Variant in (rows if rows is Array else [rows]):
		var law := str(row.law) if row is Dictionary else str(row)
		if law == "" or (d.laws.has(law) and not _laid.has(law)):
			continue
		if row is Dictionary and row.has("unless") and d.host != null and d.host.has_fact(str(row.unless)):
			continue
		d.laws[law] = row if row is Dictionary else {}
		_laid.append(law)


func _next_stand(why: String) -> void:
	var n := _stand + 1
	var low := _stand_floor()
	var rest := num("stands", "rest", 0.0)
	var back := num("stands", "back", 0.0)
	d.stats.sword_dmg += maxf(d.e_hp - low, 0.0)
	d.e_hp = low
	d.e_posture = 0.0
	d.posture.reset_foe()
	d.fx._restore_time()
	d.fx._recoil_cancel()
	d.fx._cam_release()
	d.lock = -1.0
	d.burn = 0.0
	d.chill = 0.0
	d.open_reason = ""
	d.riposte = ""
	d.e_state = Duel.EState.INTRO
	d.e_timer = 2.6
	d.enemy.set_tell(Color.BLACK, 0.1)
	d.sfx.layer("L7")
	var along := d.enemy.position - d.player.position  # the fighters' own line: they stand askew in the duel's frame
	along = Vector3(along.x, 0, along.z).normalized() * back
	var by := d.global_transform.basis * along
	tell_host("stand", {"id": _foe_id(), "n": n, "of": _stands(), "why": why, "rest": rest, "by": by, "t": snappedf(float(d.stats.time), 0.1), "hp": int(d.p_hp)})
	if rest > 0.0:
		d.fall_out.call_deferred()
		return
	_set_stand(n)
	var say: Array = d.laws.stands.get("say", [])
	d.hud.banner("IT GIVES GROUND", Color(1.0, 0.85, 0.3), 1.4)
	d.hud.caption(str(say[n - 1]) if n <= say.size() else (str(LAWS[_laid[-1]][1]) if not _laid.is_empty() else ""))
	Sfx.ui("bell")
	for law in _laid:
		_lay(law)
	if back > 0.0:
		_give_ground(by, along)
	else:
		d.enemy.play(&"taunt")


## The foe leaps away along the line of the fight, and the hero walks after it: the duel's own frame moves, and with it
## both fighters and the camera.
func _give_ground(by: Vector3, along: Vector3) -> void:
	var foe := d.enemy
	var stand := foe.position
	d.enemy.play(&"dodge", -2, 0.5)
	var tw := d.create_tween()
	tw.tween_property(foe, "position", stand + along * 0.5 + Vector3(0, 0.9, 0), 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(foe, "position", stand + along, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func(): foe.play(&"land"))
	tw.tween_interval(0.35)
	tw.tween_callback(func(): d.player.set_walk(1.0))
	tw.tween_property(d, "global_position", d.global_position + by, along.length() / 3.2)
	tw.parallel().tween_property(foe, "position", stand, along.length() / 3.2)
	tw.tween_callback(func(): d.player.set_walk(0.0))


## The health of a stand can also be cut away.
func _tick_stands() -> void:
	if _stand < _stands() - 1 and d.e_hp <= _stand_floor() + 0.5 and d.e_state in [Duel.EState.IDLE, Duel.EState.RECOVER, Duel.EState.OPEN]:
		_next_stand("cuts")


func tick(delta: float) -> void:
	if _guest != null:
		_guest.tick(delta)
	if has("stands"):
		_tick_stands()
	if has("regrow"):
		_regrow(delta)
	if has("tempo") and d.e_state not in [Duel.EState.INTRO, Duel.EState.FINISHER, Duel.EState.DEAD]:
		_tick_tempo(delta)
	if has("steam") and d.e_state not in [Duel.EState.INTRO, Duel.EState.FINISHER, Duel.EState.DEAD]:
		_tick_steam(delta)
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


## regrow: a foe whose guard and health have taken nothing for `after` seconds (3) mends `rate` of its full health a second
## (0.012), up to what it had when this stand began (all of it, with no stands). A parry, a cut and a chill all count as
## pressure; nothing mends while it lies open.
func _regrow(delta: float) -> void:
	if d.e_state in [Duel.EState.INTRO, Duel.EState.OPEN, Duel.EState.FINISHER, Duel.EState.DEAD] or not d.pvp.is_empty():
		return
	var now := Vector2(d.e_posture, d.e_hp)
	if now.x > _seen.x + 0.01 or now.y < _seen.y - 0.01 or d.chill > 0.0:
		_peace = 0.0
	_peace += delta
	var top := d.def.max_hp * (1.0 - float(_stand) / _stands() if has("stands") else 1.0)
	if _peace >= num("regrow", "after", 3.0) and d.e_hp < top:
		if not _said.has("regrow"):
			_said.regrow = 0
			tell_host("mend", {"hp": roundi(d.e_hp)})
			d.hud.float_text("MENDING", d.enemy.get_clash_point() + Vector3(0, 1.1, 0), Color(0.25, 0.88, 0.69))
		d.e_hp = minf(d.e_hp + d.def.max_hp * num("regrow", "rate", 0.012) * delta, top)
	elif _peace < 0.5:
		_said.erase("regrow")
	_seen = Vector2(d.e_posture, d.e_hp)


## tempo: a drum beats every `beat` seconds (1.0). The foe's blows begin on a beat (the wait before a combo is drawn out to
## the next one, never cut short); a cut that lands within `share` (0.25) of a beat either side of one does `gain` (1.25)
## times its damage, any other `loss` (0.8).
func beat_phase() -> float:
	return clampf(_beat_t / maxf(num("tempo", "beat", 1.0), 0.05), 0.0, 1.0)


func on_beat() -> bool:
	var p := beat_phase()
	return minf(p, 1.0 - p) <= num("tempo", "share", 0.25)


func _tick_tempo(delta: float) -> void:
	var period := maxf(num("tempo", "beat", 1.0), 0.05)
	_beat_t += delta
	if _beat_t >= period:
		_beat_t = fmod(_beat_t, period)
		# The hall's own drum (dungeon_piece_drum.gd `drum_sound`), a heavy landing where the pack has none.
		var drum: bool = load("res://scripts/dungeon_piece_drum.gd").drum_sound()
		d.sfx.play("taiko" if drum else "land_heavy", -8.0 if drum else -9.0, 0.0, 0.8)
	if d.e_state != Duel.EState.IDLE or not d.pvp.is_empty() or d.group != null:
		_snapped = false
	elif not _snapped:
		_snapped = true
		var to_beat := period - _beat_t
		d.e_timer = to_beat + maxf(ceilf((d.e_timer - to_beat) / period), 0.0) * period


## steam: every `every` seconds (9) the pots boil over and for `long` seconds (2.4) steam hides the foe's tell, as the dark
## does: a thin line is left of it and the blade is heard. A lid rattles `warn` seconds (1.0) before, and the word comes up.
func steam_on() -> bool:
	return has("steam") and _steam_t >= num("steam", "every", 9.0) - num("steam", "long", 2.4)


## 0 to 1: how thick the steam hangs now (it comes up fast and thins as the round turns over).
func steam_k() -> float:
	if not has("steam"):
		return 0.0
	var every := num("steam", "every", 9.0)
	var from := every - num("steam", "long", 2.4)
	return clampf((_steam_t - from) / 0.35, 0.0, 1.0) * clampf((every - _steam_t) / 0.5, 0.0, 1.0)


func _tick_steam(delta: float) -> void:
	var every := num("steam", "every", 9.0)
	_steam_t += delta
	if not _rattled and _steam_t >= every - num("steam", "long", 2.4) - num("steam", "warn", 1.0):
		_rattled = true
		_no("BOILING OVER")
		for i in 3:
			d.sfx.play("block", -9.0 - 2.0 * i, 0.04, 1.7 + 0.12 * i)
	if _steam_t >= every:
		_steam_t = 0.0
		_rattled = false


func _begin() -> void:
	var lines := PackedStringArray()
	if has("stands"):
		d.def.break_max *= num("stands", "guard", 2.0)
		if _stand > 0:
			d.e_hp = d.def.max_hp * (1.0 - float(_stand) / _stands())
	for law in d.laws:
		if LAWS.has(law):
			d.hud.banner(LAWS[law][0], Color(0.72, 0.9, 0.78), 2.0)
			lines.append(LAWS[law][1] if law != "sealed" else "Its seal turns every blade but one of %s. Break its guard." % word("sealed", "element"))
	if not lines.is_empty():
		d.hud.caption(" ".join(lines))
	_guard = d.shield
	for law in d.laws.keys():
		_lay(str(law))
	if has("dark") or has("wind") or has("form") or has("stands") or has("tempo") or has("steam"):
		_over = Over.new()
		_over.law = self
		_over.show_behind_parent = true
		_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.hud.add_child(_over)
		_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if d.laws.has("guest"):
		_guest = (load("res://scripts/dungeon_guest_law.gd") as GDScript).new()
		_guest.begin(self)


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
	share = minf(maxf(share, float(Tune.EXEC_MIGHT.guardian if d.def.kind == "guardian" else Tune.EXEC_MIGHT.cap)), share * Run.exec_might())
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
	var pitch := 1.28 if d.shot() != "" else (1.0 if a == null else (0.7 if a.slam or a.dir == AttackDef.Dir.THRUST else (0.84 if a.heavy else 1.0)))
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
		if law.has("form") and law.word("form", "ink") != "" and d.e_state not in [Duel.EState.FINISHER, Duel.EState.DEAD]:
			_strokes(d, s)
		if law.has("tempo") and d.e_state not in [Duel.EState.INTRO, Duel.EState.FINISHER, Duel.EState.DEAD]:
			# The drum: a ring that closes on the beat, its dot red while a cut would be on it.
			var p: float = law.beat_phase()
			var c := s * Vector2(0.5, 0.84)
			draw_arc(c, 12.0 + 34.0 * (1.0 - p), 0, TAU, 32, Color(Read.BONE, (0.2 + 0.5 * p) * k), 3.0, true)
			draw_circle(c, 7.0, Color(Read.BLOOD if law.on_beat() else Read.BONE, 0.85 * k))
		var sk: float = law.steam_k() * k
		if sk > 0.0:
			# Steam: a pale wash and slow rolls of it going up.
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.93, 0.9, 0.84, float(law.num("steam", "depth", 0.5)) * sk))
			for i in 9:
				var x := s.x * fposmod(i * 0.137 + 0.03 * sin(t * 0.6 + i), 1.0)
				var y := s.y * (1.05 - fposmod(t * (0.1 + 0.013 * i) + i * 0.31, 1.2))
				draw_circle(Vector2(x, y), s.y * (0.11 + 0.03 * (i % 3)), Color(0.97, 0.95, 0.9, 0.2 * sk))
		if law.has("dark"):
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.01, 0.04, float(law.num("dark", "depth", 0.55)) * k))
		elif sk <= 0.0:
			return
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
		var thin := Read.BONE if law.has("dark") else Read.INK
		draw_line(c - v, c + v, Color(thin, a), 3.0, true)
		draw_circle(c + v, 5.0, Color(thin, a))


	## form, with "ink": the foe's combo written over its head ("shown": the stroke it is making is red; "hidden": only
	## while it catches its breath before the stand, then the ink dries).
	func _strokes(d: Duel, s: Vector2) -> void:
		if law.word("form", "ink") == "hidden" and d.e_state != Duel.EState.INTRO:
			return
		var letters: String = law.word("form", "order")
		var at := s * Vector2(0.5, 0.2)
		if d.cam != null:
			var w := d.enemy.global_position + Vector3(0, 3.0, 0)
			if not d.cam.is_position_behind(w):
				at = d.cam.unproject_position(w)
		at = Vector2(clampf(at.x, s.x * 0.25, s.x * 0.75), clampf(at.y, 130.0, s.y * 0.3))
		for i in letters.length():
			var c := at + Vector2((i - (letters.length() - 1) * 0.5) * 62.0, 0)
			var v: Vector2 = Read.DIRS.get(letters[i], Vector2.DOWN) * 21.0
			var now: bool = d.e_state == Duel.EState.WINDUP and d.combo_i == i
			Read.brush(self, c - v, c + v, 11.0, Color(Read.BLOOD if now else Read.BONE, 0.95 * k))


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
	d.combo = []
	d.combo_i = 0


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

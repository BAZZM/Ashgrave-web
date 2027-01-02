extends Node
## The conductor of a fight with more than one foe (docs/GROUP_FIGHTS.md, "Core API (lane 1)"). Loaded with load() by
## duel.gd only when a fight starts with flanks (Duel.others): a one-on-one duel and PvP never compile it.
##
## Every blow of the group is a beat. The mark (Duel.enemy) keeps its own state machine (duel_enemy.gd); its combo is
## the spine, read here as a forecast. Each flank holds at most one beat, on its row (`row.beat`): "queued" (it has a
## landing time, not yet shown) then "windup" (its tell is up). Each step queued beats are slotted again around the
## spine and each other, always later, never dropped. The numbers are Tune.GROUP; Duel.laws overrides them.
##
## Times are game seconds counted down, whole ticks under tick combat (Tick.q), as the mark's e_timer is.

const Tune := preload("res://scripts/combat_tune.gd")
const Tick := preload("res://scripts/combat_tick.gd")
const Rules := preload("res://scripts/combat_rules.gd")
const ROLES := "res://scripts/duel_roles.gd"
## How a beat can end (Duel.beat_answered `how`). "broken": its foe was opened, or left, before it landed.
const HOWS := ["parry", "perfect", "dodge", "block", "crush", "hit", "broken"]
const EPS := 0.001

var d: Duel
## duel_roles.gd when it is in the pack (lane 2), else null: plain beats.
var roles: Object
## The mark's row, for its role and whatever a role keeps on it. Its health and posture are the duel's while it is the mark.
var mark := {}
## The fight's progress, 0 to 1 (the mean level of the party over Tune.READ.wild_levels): eases Tune.GROUP.
var progress := 0.0

## Defeats in a row by this very party (Run.data.mercy), each of which wins the hero some room: Tune.GROUP `mercy_gap`.
var mercy := 0.0
var _said := false
## A sworn party (EnemyDef.swear): "" for any other, "led" while its captain stands, "lost" once the captain is down.
var sworn := ""

var _told := false
var _seq := 0
var _mark_beat := {}
var _next_combo: Array = []
var _frozen_last := true
## Beats landed since the group last rested, the breath left, and when the last beat landed (fight time).
var _run := 0
var _rest := 0.0
var _last_land := -99.0
## Flank beats landed in the mark's present opening.
var _covered := 0
## The mark has already been asked to wait in this idle.
var _yielded := false
## Answers forbidden for a time (`ban`): answer -> seconds left.
var _bans := {}
## How often `refused` turned an answer away (the GROUP line).
var refusals := 0

# The GROUP line (bot runs).
var _party := PackedStringArray()
var _kinds := {}
var _faced: Array = []
var _hurt_by := {}
var _hurt_seen := 0.0
var _flank := {"parry": 0, "perfect": 0, "deflect": 0, "cut": 0}
var _flank_beats := 0
var _switches := 0
var _shot_kills := 0
var _min_gap := 99.0
var _max_pend := 0
var _max_run := 0
## Seconds with two foes or more still standing, and the beats that came in them.
var _together := 0.0
var _together_beats := 0


func _init(owner_duel: Duel) -> void:
	d = owner_duel
	mark = d.foes[0]
	var level := 0.0
	for i in d.foes.size():
		var row: Dictionary = d.foes[i]
		row["role"] = role_of(row)
		row["idx"] = i
		level += d.level_of(row.enc) / d.foes.size()
		_party.append("%s:%s" % [row.role, str(row.enc.get("wild", row.enc.get("kind", "?")))])
		_faced.append(0)
		if row.has("sworn") and sworn != "led":  # (a captain shot down on the land before the fight: they have lost heart already)
			sworn = "led" if row.get("captain", false) else "lost"
	var lv: Array = Tune.READ.wild_levels
	progress = clampf(inverse_lerp(float(lv[0]), float(lv[1]), level), 0.0, 1.0)
	mercy = _mercy()
	for i in d.others.size():
		_blank(d.others[i])
		# They open one after another, the first about when the mark does; from the third foe on they hang back at first.
		d.others[i].timer = Tick.q(num("open_after") + 0.9 * i + num("step_in") * i)
	# Test aid (duel-group): `--flankhp=0.2`, the flanks begin at that share of their health.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--flankhp="):
			for o in d.others:
				o.hp = float(o.hp) * float(a.trim_prefix("--flankhp="))
	if ResourceLoader.exists(ROLES):
		roles = (load(ROLES) as GDScript).new(self)


## Who is fought, whatever order they stand in.
func _party_key() -> String:
	var who := Array(_party)
	who.sort()
	return ("sworn " if sworn != "" else "") + ",".join(PackedStringArray(who))


func _mercy() -> float:
	var m: Variant = Run.data.get("mercy", {})
	for a in OS.get_cmdline_user_args():  # test aid: `--mercy=2`, as after two defeats
		if a.begins_with("--mercy="):
			return minf(a.trim_prefix("--mercy=").to_float(), num("mercy_most"))
	return minf(float(m.get("n", 0)), num("mercy_most")) if m is Dictionary and str(m.get("who", "")) == _party_key() else 0.0


## duel.gd, once the fight is decided: a defeat counts one more against this party, a win wipes the count.
func remember(outcome: String) -> void:
	if outcome == "lose":
		Run.data["mercy"] = {"who": _party_key(), "n": mini(int(mercy) + 1, int(num("mercy_most")))}
	elif outcome == "win" and mercy > 0.0:
		Run.data["mercy"] = {}
	if d._bot != "":
		print("MERCY after=%s now=%d next=%d" % [outcome, int(mercy), int((Run.data.get("mercy", {}) as Dictionary).get("n", 0))])


static func role_of(row: Dictionary) -> String:
	if str(row.get("role", "")) != "":
		return str(row.role)
	var e := row.def as EnemyDef
	if e == null:
		return "striker"
	if e.role != "":
		return e.role
	return {"bow": "archer", "cast": "hexer"}.get(_shot_kind(row), "striker")


static func _shot_kind(row: Dictionary) -> String:
	return (load("res://scripts/duel_enemy.gd") as GDScript).call(&"_side_kind", row)


func _blank(row: Dictionary) -> void:
	row["beat"] = {}
	row["tell"] = 0.0


# ---------------------------------------------------------------- numbers and laws

## A number of Tune.GROUP at this fight's progress; Duel.laws has the last word.
func num(key: String) -> float:
	var v: Variant = d.laws[key] if d.laws.has(key) else Tune.GROUP[key]
	var n := lerpf(float(v[0]), float(v[1]), progress) if v is Array else float(v)
	if sworn != "" and not d.laws.has(key):
		match key:
			"flank_most": n = float(Tune.GROUP.sworn_most)
			"play_rest", "play_first": n *= float(Tune.GROUP.captain_rest)
			"flank_dmg": n *= float(Tune.GROUP.captain_lost) if sworn == "lost" else 1.0
	if key in ["gap_min", "breath"]:
		var what := "gap" if key == "gap_min" else "breath"
		if not d.laws.has(key):
			n *= 1.0 + num("crowd_" + what) * maxf(d.others.size() - 1.0, 0.0)
		n *= 1.0 + float(Tune.GROUP["mercy_" + what]) * mercy
	# The training panel (duel_train.gd, Duel.tr) has the last word.
	match key:
		"gap_min": n *= d.train("gap")
		"breath": n *= d.train("breath")
		"wind_blade", "wind_shot", "wind_hex": n /= maxf(d.train("speed"), 0.1)
		"pending_max": n = d.train("at_once", 0.0) if d.train("at_once", 0.0) > 0.0 else n
		"flasks": n = d.train("flasks", 0.0) if d.train("flasks", 0.0) > 0.0 else n
	return n


## The least time between two landings. Under tick combat rounded up to whole ticks, so it is never less than it says.
func gap_min() -> float:
	var g := num("gap_min")
	return ceilf(g / Tick.TICK - 0.01) * Tick.TICK if Tick.on else g


## Is this answer ("L", "R", "U", "D", "block", "dodge") forbidden now, by a law or a seal?
func banned(answer: String) -> bool:
	return _bans.has(answer) or answer in (d.laws.get("ban", []) as Array)


## Forbid an answer for `seconds` of the fight.
func ban(answer: String, seconds: float) -> void:
	_bans[answer] = maxf(float(_bans.get(answer, 0.0)), Tick.q(seconds))
	if answer == "block" and d.blocking:
		d.input_block(false)


## Seconds left of each timed ban (a copy): {"L": 2.4}.
func bans() -> Dictionary:
	return _bans.duplicate()


func refused(answer: String) -> bool:
	if not banned(answer):
		return false
	refusals += 1
	d.hud.banner("SEALED", Color(0.7, 0.5, 1.0), 0.5)
	return true


# ---------------------------------------------------------------- the list, for guides, plays and bots

## The pending beats, the soonest first: those winding up, and with `future` also the flanks' queued beats
## (phase "queued") and the mark's blows still to come (phase "coming"). Copies: changing them changes nothing.
## Keys: id, row, from (the figure), mark, role, kind, need, lands (s, smooth between ticks), windup, window, perfect,
## open (the window is open), heavy, block (a block soaks it), feint (the mark is holding a feint), side, phase, order (1 = soonest).
func beats(future := false) -> Array:
	var out: Array = []
	if d.e_state == Duel.EState.WINDUP and d.cur_attack != null:
		var left := d.e_left() + d._feint_hold
		var need := d.parry_need()
		out.append({"id": int(_mark_beat.get("id", 0)), "row": mark, "from": d.enemy, "mark": true, "role": mark.role, "kind": _kind_of(d.cur_attack), "need": need,
			"lands": left, "windup": d.windup_total, "window": d.window(), "perfect": d.perfect_window(),
			"open": need != "" and d._feint_hold <= 0.0 and d.e_timer <= d.window(), "heavy": d.cur_attack.heavy, "block": not d.cur_attack.heavy,
			"feint": d._feint_hold > 0.0, "side": 0.0, "phase": "windup"})
	for o in d.others:
		var b: Dictionary = o.beat
		if b.is_empty() or (b.phase == "queued" and not future):
			continue
		var win := window_of(b)
		out.append({"id": b.id, "row": o, "from": o.node, "mark": false, "role": o.role, "kind": b.kind, "need": b.need,
			"lands": d.clock.smooth(b.left) if Tick.on else float(b.left), "windup": b.wind, "window": win, "perfect": perfect_of(b),
			"open": b.phase == "windup" and b.need != "" and b.left <= win + EPS, "heavy": b.heavy, "block": b.block,
			"feint": false, "side": float(o.side), "phase": b.phase, "hex": b.get("hex", ""), "letter": b.get("letter", "")})
	_mend_beat(out)
	if future:
		for s in _spine().blows:
			if s.start > 0.0:
				var a: AttackDef = s.attack
				out.append({"id": 0, "row": mark, "from": d.enemy, "mark": true, "role": mark.role, "kind": _kind_of(a), "need": _need_of(a),
					"lands": s.land, "windup": s.land - s.start, "window": 0.0, "perfect": 0.0, "open": false, "heavy": a.heavy,
					"block": not a.heavy, "feint": false, "side": 0.0, "phase": "coming"})
	out.sort_custom(func(x, y): return x.lands < y.lands)
	for i in out.size():
		out[i]["order"] = i + 1
	return out


## The parry window of a flank's beat: the player's own window (duel.gd _tune_reading), as for the mark's blows.
func window_of(b: Dictionary) -> float:
	var share := float(Tune.READ.max_of_windup)
	if Tick.on:
		return Tick.window_ticks(d.parry_window, float(b.wind), share, d._touch) * Tick.TICK
	return minf(d.parry_window, float(b.wind) * share)


func perfect_of(b: Dictionary) -> float:
	if d.art != null and d.art.sure > 0.0:
		return window_of(b)
	if Tick.on:
		return int(Tick.TICKS.perfect) * Tick.TICK
	return minf(d.perfect_parry, window_of(b) * float(Tune.READ.perfect_of_window))


func _kind_of(a: AttackDef) -> String:
	if d.def.ranged:
		var k := _shot_kind({"def": d.def})
		if (k == "bow" and a.dir == AttackDef.Dir.THRUST) or (k == "cast" and a.heavy):
			return "shot"
	return "slam" if a.slam else ("thrust" if a.dir == AttackDef.Dir.THRUST else "blade")


func _need_of(a: AttackDef) -> String:
	var k := _kind_of(a)
	return "U" if k == "shot" else ("" if k in ["thrust", "slam"] else "LRU"[a.dir])


# ---------------------------------------------------------------- the spine

## What the mark is going to do if nothing interrupts it: blows [{start, land, attack}] in seconds from now, the
## opening after the combo (or the one it is in) as [from, to], and how many blows this combo has left.
func _spine() -> Dictionary:
	var out := {"blows": [], "open": [], "left": 0}
	var es := maxf(d.e_speed, 0.05)
	var chill := 0.8 if d.chill > 0.0 else 1.0
	var recover := Tick.q(0.35 / es)
	var t := 0.0
	match d.e_state:
		Duel.EState.WINDUP:
			t = d.e_timer + d._feint_hold
			if d.cur_attack.feint and not d.ai._feinted:
				t += Tick.q(0.42 / es)
			out.blows.append({"start": minf(t - d.windup_total, 0.0), "land": t, "attack": d.cur_attack})
			out.left = d.combo.size() - d.combo_i
			t = _blows(out.blows, d.combo, d.combo_i + 1, t + recover, es, chill)
		Duel.EState.RECOVER:
			out.left = maxi(d.combo.size() - d.combo_i - 1, 0)
			t = _blows(out.blows, d.combo, d.combo_i + 1, d.e_timer, es, chill)
		Duel.EState.IDLE:
			t = _blows(out.blows, next_combo(), 0, maxf(d.e_timer, _rest), es, chill)
		Duel.EState.OPEN:
			out.open = [0.0, d.e_timer]
			_blows(out.blows, next_combo(), 0, d.e_timer + Tick.q(d.def.idle_gap / es), es, chill)
			return out
		_:
			return out
	var winded := Tick.q(d.def.winded_time / es)
	out.open = [t, t + winded]
	if d.e_state != Duel.EState.IDLE:
		_blows(out.blows, next_combo(), 0, t + winded + Tick.q(d.def.idle_gap / es), es, chill)
	return out


## Lays the blows of `combo` from the `from`th on, starting at `t`; returns when the last one's recovery is over.
func _blows(into: Array, combo: Array, from: int, t: float, es: float, chill: float) -> float:
	for i in range(from, combo.size()):
		var a: AttackDef = combo[i]
		var land := t + Tick.q(a.windup / (es * chill)) + (Tick.q(0.42 / es) if a.feint else 0.0)
		into.append({"start": t, "land": land, "attack": a})
		t = land + Tick.q(0.35 / es)
	return t


## The mark's next combo, chosen ahead so that the flanks can be set around it.
func next_combo() -> Array:
	if _next_combo.is_empty():
		_next_combo = d.pick(d.ai.combo_pool())
	return _next_combo


## duel_enemy.gd takes it when the mark starts its combo.
func take_combo() -> Array:
	var c := next_combo()
	_next_combo = []
	return c


# ---------------------------------------------------------------- one step of the fight

## Nothing of the flanks' moves: the opening, a posture-break execution, a blade lock, the finisher and the kill.
## (The red panel's freeze and slow motion stop or slow the fight's own clock.)
func frozen() -> bool:
	return d.e_state in [Duel.EState.INTRO, Duel.EState.FINISHER, Duel.EState.DEAD] \
		or (d.e_state == Duel.EState.OPEN and d.open_reason in ["posture", "lock"])


## Called each step after the mark's own (duel.gd _sim).
func tick(delta: float) -> void:
	_damage_by(mark.role)
	if d.result != "":
		return
	_mark_watch()
	if not d.others.is_empty() and d.e_state != Duel.EState.INTRO:
		_together += delta
	# A seal wears off through an execution too.
	for a in _bans.keys():
		_bans[a] = Tick.q(float(_bans[a]) - delta)
		if float(_bans[a]) <= 0.0:
			_bans.erase(a)
	if roles != null:
		roles.call(&"wear", delta)
	if frozen():
		if not _frozen_last:
			_frozen_last = true
			# An execution, a clash or a kill is a rest too: the count starts again after it.
			_run = 0
			_rest = 0.0
			for o in d.others:
				_recall(o)
		# Their beats stand still, their waiting does not: they are ready when the fight goes on.
		if d.e_state != Duel.EState.INTRO:
			for o in d.others:
				o.timer = Tick.q(maxf(float(o.timer) - delta, 0.0))
		return
	_frozen_last = false
	if mercy > 0.0 and not _said:
		_said = true
		d.hud.banner("THEY GIVE THEE ROOM THIS TIME", Color(0.7, 0.9, 0.8), 1.4)
	if sworn == "led" and not _told:
		_told = true
		var led: Array = d.foes.filter(func(f): return f.get("captain", false))
		if not led.is_empty():
			d.hud.banner("%s LEADS THEM: FELL THE CAPTAIN FIRST" % (led[0].def as EnemyDef).display_name.to_upper(), Color(1.0, 0.85, 0.5), 2.0)
	if roles != null and roles.has_method(&"tick"):
		roles.call(&"tick", delta)
	if d.e_state != Duel.EState.OPEN:
		_covered = 0
	# The beats that land on this step, the soonest first.
	var due: Array = []
	for o in d.others:
		var b: Dictionary = o.beat
		if b.is_empty():
			o.timer = Tick.q(float(o.timer) - delta)
			continue
		b.left = Tick.q(float(b.left) - delta)
		if b.phase == "windup":
			o.tell = maxf(b.left, EPS)
			if b.left <= EPS:
				due.append([b.left, o])
	due.sort_custom(func(x, y): return x[0] < y[0])
	for rec in due:
		if d.result != "" or frozen():
			return
		_strike(rec[1])
	if d.result != "" or frozen():
		return
	_breathe(delta)
	if frozen():
		return
	for o in d.others.duplicate():
		if (o.beat as Dictionary).is_empty() and float(o.timer) <= 0.0:
			_ask(o)
	_yield()
	_slot_all()
	var pend := 1 if d.e_state == Duel.EState.WINDUP else 0
	for o in d.others:
		var b: Dictionary = o.beat
		if b.is_empty() or b.phase != "windup":
			continue
		pend += 1
		if b.kind == "shot" and b.left <= d.fx.FLIGHT and not b.has("loosed"):
			b.loosed = true
			(o.node as FighterVisual).play(&"cast" if b.shot == "cast" else &"shoot", 0, 0.05)
			d.fx.shot_flies((o.node as FighterVisual).get_clash_point(), d.player.get_clash_point(), b.shot)
		elif b.kind != "shot" and b.kind != "mend" and b.kind != "hex":
			# The blade is there when the blow counts (duel_fx.gd LEAD).
			if b.left <= d.fx.STEP and not b.has("stepped"):
				b.stepped = true
				d.fx.step_in(o.node, AttackDef.Dir.THRUST if b.need == "" else AttackDef.Dir.LEFT, b.left)
			if b.left <= d.fx.LEAD + delta * 0.5 and not b.has("swung"):
				b.swung = true
				_swing(o)
		if not b.rung and b.need != "" and b.left <= window_of(b) + EPS:
			b.rung = true
			d.sfx.play(String(Tune.READ.ting_sound), float(Tune.READ.ting_db) - 2.0, 0.02, float(Tune.READ.ting_pitch))
			d.fx._buzz(int(Tune.READ.ting_buzz))
	_max_pend = maxi(_max_pend, pend)


## After `phrase_max` beats in a row the whole group rests `breath` seconds: no flank winds up, and a mark that was
## only waiting stands winded, so the rest is time to cut.
func _breathe(delta: float) -> void:
	var breath := num("breath")
	if _rest > 0.0:
		_rest = maxf(Tick.q(_rest - delta), 0.0)
		if d.e_state == Duel.EState.IDLE:
			d.e_timer = maxf(d.e_timer, _rest)
		return
	if d.stats.time - _last_land >= breath:
		_run = 0
	if _run < roundi(num("phrase_max")) or d.e_state in [Duel.EState.WINDUP, Duel.EState.RECOVER]:
		return
	for o in d.others:
		if (o.beat as Dictionary).get("phase", "") == "windup":
			return
	_run = 0
	_rest = Tick.q(breath)
	d.tlog("group rest %d" % roundi(_rest / Tick.TICK))
	if d.e_state == Duel.EState.IDLE:
		d.ai._open(_rest, "winded")


## The whole group is thrown (a healer's chant was broken): nobody begins a blow for `seconds`, and tells that are not yet
## being answered go down.
func falter(seconds: float) -> void:
	_rest = maxf(_rest, Tick.q(seconds))
	_run = 0
	for o in d.others:
		if not (o.beat as Dictionary).is_empty() and not _locked(o.beat):
			_recall(o)
	if d.e_state == Duel.EState.IDLE:
		d.ai._open(_rest, "winded")


## Everyone attacks: when a flank is waiting and the mark, about to begin a combo, would leave it no room, the mark lets it
## go first (once each time it stands idle, and never by more than `yield_max`).
func _yield() -> void:
	if d.e_state != Duel.EState.IDLE:
		_yielded = false
		return
	if _yielded or _rest > 0.0:
		return
	var wind := 99.0
	for o in d.others:
		var b: Dictionary = o.beat
		if not b.is_empty() and not b.has("play"):
			if b.phase == "windup":
				return
			wind = minf(wind, b.wind)
	var blows: Array = _spine().blows
	if wind > 90.0 or blows.is_empty():
		return
	var short: float = wind + gap_min() - float(blows[0].land)
	if short > 0.0:
		_yielded = true
		d.e_timer += minf(short, num("yield_max"))


func _ask(row: Dictionary) -> void:
	var spec := {}
	if roles != null:
		spec = roles.call(&"next_beat", row, context(row))
		if spec.has("rest"):
			row.timer = Tick.q(maxf(float(spec.rest), Tick.TICK))
			return
	set_beat(row, spec)


## What a role is told when it is asked for its next beat.
func context(row: Dictionary) -> Dictionary:
	var party: Array = [_member(mark)]
	for o in d.others:
		party.append(_member(o))
	return {"party": party, "me": _member(row), "beats": beats(true), "open": _spine().open, "progress": progress, "time": d.stats.time}


func _member(row: Dictionary) -> Dictionary:
	var is_mark := is_same(row, mark)
	return {"row": row, "role": row.role, "mark": is_mark, "side": 0.0 if is_mark else float(row.side), "max_hp": (row.def as EnemyDef).max_hp,
		"hp": d.e_hp if is_mark else float(row.hp), "posture": d.e_posture if is_mark else float(row.pst), "enraged": d.enraged if is_mark else bool(row.enr)}


## Queue a beat for a flank: the plain beat of its body with `spec` over it. It replaces a beat it had not landed.
func set_beat(row: Dictionary, spec := {}) -> void:
	_recall(row)
	var b := _plain(row)
	b.merge(spec, true)
	_seq += 1
	b.merge({"id": _seq, "row": row, "from": row.node, "role": row.role, "mark": false, "phase": "queued", "rung": false, "since": d.stats.time}, true)
	b.wind = maxf(Tick.q(float(b.wind)), Tick.TICK)
	b["left"] = Tick.q(maxf(float(b.get("land", 0.0)), b.wind))
	if not b.has("need"):
		b["need"] = {"shot": "U", "hex": "D", "blade": "L" if float(row.side) < 0.0 else "R"}.get(b.kind, "")
		b["by_side"] = b.kind == "blade"
	if not b.has("block"):
		b["block"] = not b.heavy and b.kind != "hex"
	row.beat = b


## The plain beat of a flank: a shot from an archer or a caster (a hexer's every other one a hex), else a blow like
## one of its own, heavy when that one is.
func _plain(row: Dictionary) -> Dictionary:
	var e := row.def as EnemyDef
	var spd := maxf(float(row.spd), 0.05)
	var kind := "blade"
	var heavy := false
	var shot := _shot_kind(row)
	if shot != "":
		kind = "shot"
		row["n"] = int(row.get("n", 0)) + 1
		if row.role == "hexer" and int(row.n) % 2 == 0:
			kind = "hex"
	elif not e.combos.is_empty():
		var a: AttackDef = d.pick(d.pick(e.combos))
		heavy = a.heavy
	var wind := num("wind_" + kind) * (float(Tune.GROUP.heavy_wind) if heavy else 1.0) / spd
	return {"kind": kind, "wind": wind, "heavy": heavy, "shot": shot if shot != "" else "bow",
		"power": e.side_damage, "damage": e.side_damage * num("flank_dmg") * (float(Tune.GROUP.heavy_dmg) if heavy else 1.0), "on_land": Callable()}


# ---------------------------------------------------------------- slots

## Set every beat in its place: beats whose window is open stay as they are; the others give way, later, to the
## mark's blows and to each other. A tell that would have to wait long goes down and comes up again.
func _slot_all() -> void:
	var spine := _spine()
	var fixed: Array = []
	var loose: Array = []
	var queued: Array = []
	for o in d.others:
		var b: Dictionary = o.beat
		if b.is_empty():
			continue
		if b.phase == "queued":
			queued.append(o)
		elif _locked(b):
			fixed.append(b)
		else:
			loose.append(o)
	# An opening of the mark: only `open_cover` flank beats may land in it; the rest fall back while the player cuts.
	if d.e_state == Duel.EState.OPEN:
		var cover := roundi(num("open_cover")) - _covered
		var winding: Array = d.others.filter(func(o): return (o.beat as Dictionary).get("phase", "") == "windup" and o.beat.left < d.e_timer)
		winding.sort_custom(func(x, y): return x.beat.left < y.beat.left)
		for o in winding:
			cover -= 1
			if cover < 0:
				_recall(o)
				fixed.erase(o.beat)
				loose.erase(o)
				queued.append(o)
	loose.sort_custom(func(x, y): return x.beat.left < y.beat.left)
	for o in loose:
		var b: Dictionary = o.beat
		var t := _clear_of(b.left, spine, fixed)
		if t - b.left > float(Tune.GROUP.push_max):
			_recall(o)
			queued.append(o)
			continue
		b.wind += t - b.left
		b.left = t
		o.tell = t
		fixed.append(b)
	queued.sort_custom(func(x, y): return x.beat.since < y.beat.since)
	for o in queued:
		var b: Dictionary = o.beat
		b.left = Tick.q(_slot(b, maxf(b.left, b.wind), spine, fixed))
		if b.left <= b.wind + EPS:
			if _phrase_full(spine, fixed):
				b.left = b.wind + Tick.TICK
			else:
				_begin(o)
		fixed.append(b)


## Its window is open or about to be: the player is answering it, so it no longer moves.
func _locked(b: Dictionary) -> bool:
	return b.phase == "windup" and b.left <= window_of(b) + 0.15


## The first time from `t` on that keeps gap_min from every landing.
func _clear_of(t: float, spine: Dictionary, fixed: Array) -> float:
	var gap := gap_min()
	var lands: Array = []
	for s in spine.blows:
		lands.append(float(s.land))
	for b in fixed:
		lands.append(float(b.left))
	lands.sort()
	for l in lands:
		if absf(t - l) < gap - EPS:
			t = l + gap
	return t


func _slot(b: Dictionary, t: float, spine: Dictionary, fixed: Array) -> float:
	if _rest > 0.0:
		t = maxf(t, _rest + b.wind)
	var cover := roundi(num("open_cover"))
	var most := maxi(roundi(num("pending_max")), 1)
	for n in 80:
		var was := t
		if not (spine.open as Array).is_empty() and t >= spine.open[0] - EPS and t < spine.open[1]:
			var there := _covered
			for f in fixed:
				if f.left >= spine.open[0] and f.left < spine.open[1]:
					there += 1
			if there >= cover:
				t = spine.open[1] + 0.2
		t = _clear_of(t, spine, fixed)
		if t == was and _crowd(t - b.wind, t, spine, fixed) >= most:
			t += Tick.TICK
		if t == was:
			break
	return t


## The most other beats winding up at one moment between `from` and `to`.
func _crowd(from: float, to: float, spine: Dictionary, fixed: Array) -> int:
	var spans: Array = []
	for s in spine.blows:
		spans.append([s.start, s.land])
	for f in fixed:
		spans.append([f.left - f.wind, f.left])
	var starts: Array = [from]
	for s in spans:
		if s[0] > from and s[0] < to - EPS:
			starts.append(s[0])
	var most := 0
	for p in starts:
		var c := 0
		for s in spans:
			if s[0] <= p + EPS and s[1] > p + EPS:
				c += 1
		most = maxi(most, c)
	return most


func _phrase_full(spine: Dictionary, fixed: Array) -> bool:
	if _rest > 0.0:
		return true
	var n := _run + int(spine.left)
	for b in fixed:
		if b.phase == "windup":
			n += 1
	return n >= roundi(num("phrase_max"))


## The tell comes up.
func _begin(row: Dictionary) -> void:
	var b: Dictionary = row.beat
	var node: FighterVisual = row.node
	b.phase = "windup"
	d.law_event("windup")
	if b.get("by_side", false):
		b.need = "L" if float(row.side) < 0.0 else "R"
	row.tell = b.left
	if b.has("anim"):
		node.play(StringName(b.anim[0]), int(b.anim[1]), b.left)
	else:
		match b.kind:
			"shot": node.play(&"cast" if b.shot == "cast" else &"aim", 1 if b.shot == "cast" else 0, b.left)
			"hex": node.play(&"cast", 1, b.left)
			_: node.play(&"windup", AttackDef.Dir.THRUST if b.need == "" else (AttackDef.Dir.LEFT if float(row.side) < 0.0 else AttackDef.Dir.RIGHT), b.left)
	node.set_tell(b.get("color", _tell_color(b)), b.left * 0.6)
	d.sfx.play("tell", -10.0, 0.02, 1.28 if b.kind == "shot" else (0.7 if b.kind == "hex" else (0.84 if b.heavy else 1.0)))
	d.tlog("beat %d %s %s lands=%d" % [b.id, row.role, b.kind, d.tick + roundi(b.left / Tick.TICK)])


func _tell_color(b: Dictionary) -> Color:
	if b.kind == "hex":
		return Color(0.5, 0.2, 1.0)
	if b.need == "":
		return Color(1.0, 0.15, 0.1)
	return Color(0.75, 0.3, 1.0) if b.heavy else Color(1.0, 0.6, 0.15)


## The tell goes down; the beat waits for another place.
func _recall(row: Dictionary) -> void:
	var b: Dictionary = row.beat
	row.tell = 0.0
	if b.is_empty() or b.phase != "windup":
		return
	b.phase = "queued"
	b.rung = false
	b.left = b.wind
	(row.node as FighterVisual).set_tell(Color.BLACK, 0.1)
	(row.node as FighterVisual).play(&"idle")


# ---------------------------------------------------------------- landing and answers

func _done(row: Dictionary, delay := 0.0) -> void:
	_blank(row)
	var r: Array = Tune.GROUP.rest
	row.timer = Tick.q((d.roll(lerpf(r[0][0], r[1][0], progress), lerpf(r[0][1], r[1][1], progress)) + delay) / maxf(float(row.spd) * d.train("side"), 0.05))


func _stand_up(row: Dictionary, after: float) -> void:
	d.get_tree().create_timer(after).timeout.connect(func():
		if is_instance_valid(row.node) and d.result == "" and _is_flank(row) and float(row.tell) <= 0.0:
			(row.node as FighterVisual).play(&"idle"))


func _is_flank(row: Dictionary) -> bool:
	return d.others.any(func(o): return is_same(o, row))


func _strike(row: Dictionary) -> void:
	# The flank's own level decides armour glances and the level gap for its blow, not the mark's.
	d.face_threat(row.enc, String((row.def as EnemyDef).kind))
	_strike_as(row)
	d.face_threat()


func _swing(row: Dictionary) -> void:
	(row.node as FighterVisual).play(&"strike", AttackDef.Dir.THRUST if row.beat.need == "" else (AttackDef.Dir.LEFT if float(row.side) < 0.0 else AttackDef.Dir.RIGHT), 0.1)


func _strike_as(row: Dictionary) -> void:
	var b: Dictionary = row.beat
	var node: FighterVisual = row.node
	match b.kind:
		"shot":
			pass  # it left just before (_process)
		"hex":
			node.play(&"cast", 0, 0.05)
		_:
			if not b.has("swung"):
				_swing(row)
	node.set_tell(Color.BLACK, 0.2)
	d.sfx.play("whoosh", -6.0)
	_done(row)
	_stand_up(row, 0.45)
	if d.e_state == Duel.EState.OPEN:
		_covered += 1
	if d.p_state == Duel.PState.DODGE and d.dodge_elapsed <= Tick.q(Duel.DODGE_IFRAME):
		d.stats.dodges += 1
		if d.dodge_elapsed <= Tick.q(Duel.PERFECT_DODGE):
			d._add_surge(10.0)
			d.dodge_charges = minf(d.dodge_charges + 1.0, d.dodge_max)
			d.hud.banner("PERFECT DODGE", Color(0.6, 0.9, 1.0), 0.6)
		_answered(b, "dodge")
		if d.procs != null:
			d.procs.on("dodge", ["perfect"] if d.dodge_elapsed <= Tick.q(Duel.PERFECT_DODGE) else [])
		return
	var dir := AttackDef.Dir.RIGHT if float(row.side) > 0.0 else AttackDef.Dir.LEFT
	d.hit_by = row.def
	var dmg := minf(float(b.damage), d.player_max_hp * num("flank_most"))
	if d.warded:
		# The Ward spell takes the whole beat, a seal too.
		_answered(b, "block")
		d._hurt(dmg, dir)
		return
	if d.blocking and d.p_state == Duel.PState.READY and b.kind != "hex":
		d.stats.blocks += 1
		d.sfx.layer("L6")
		d.posture.p_block(dmg)
		_answered(b, "block" if b.block else "crush")
		if d.procs != null and b.block:
			d.procs.on("block")
		if not b.block:
			d.hud.banner("GUARD CRUSHED", Color(0.8, 0.45, 1.0), 0.8)
			d._hurt(dmg, dir, "crush")
			d.posture.p_check_break()
		elif d.shield <= 0.0:
			d.blocking = false
			d.posture.p_check_break(true)
			d._hurt(dmg * 0.6, dir, "guard")
			d.posture.p_check_break()
		_damage_by(row.role)
		d.hit_by = null
		return
	if b.need != "" and Time.get_ticks_msec() - int(d.grade.get("ms", -9999)) > int(float(b.wind) * 1000.0 / maxf(Engine.time_scale, 0.05)):
		_grade("none", Vector2.ZERO, b)
	_answered(b, "hit")
	if (b.on_land as Callable).is_valid():
		(b.on_land as Callable).call(b)
	if dmg > 0.0 and d.result == "":
		d._hurt(dmg, dir, "shot" if b.kind == "shot" else ("heavy" if b.heavy else ""))
	_damage_by(row.role)
	d.hit_by = null


## duel.gd's input_swipe asks here first. True: the swipe was spent on a flank's beat. One swipe answers the soonest
## beat whose window is open; when that is the mark's, or there is none, the swipe is the duel's own.
func swipe(v: Vector2, letter: String, anim_dir: int) -> bool:
	if frozen():
		return false
	var soonest := {}
	for o in d.others:
		var b: Dictionary = o.beat
		if not b.is_empty() and b.phase == "windup" and b.need != "" and (soonest.is_empty() or b.left < soonest.left):
			soonest = b
	if soonest.is_empty() or (d.e_state == Duel.EState.WINDUP and d.e_timer + d._feint_hold <= soonest.left):
		return false
	var win := window_of(soonest)
	var cutting := d.e_state == Duel.EState.OPEN
	if soonest.left > win + EPS:
		# Too early for it. If the swipe was plainly meant for it, say so; else it is a cut, a guarded swing or a whiff.
		if cutting or letter != soonest.need or soonest.left > win * 2.5:
			return false
	elif letter == soonest.need:
		if refused(letter):
			d._whiff(anim_dir)
		else:
			_parry(soonest, v)
		return true
	elif cutting:
		return false  # greedy: the cut lands, and so will the beat
	_grade("swipe", v, soonest)
	d._whiff(anim_dir)
	return true


func _grade(kind: String, v: Vector2, b: Dictionary, hit := false) -> void:
	d.grade = {"kind": kind, "v": v.normalized(), "need": b.need, "hit": hit, "perfect": false, "left": b.left, "win": window_of(b), "perf": perfect_of(b),
		"ms": Time.get_ticks_msec(), "from": b.from}


func _parry(b: Dictionary, v: Vector2) -> void:
	var row: Dictionary = b.row
	var node: FighterVisual = row.node
	var perfect: bool = Tick.is_perfect(Tick.left_ticks(b.left)) if Tick.on else b.left <= perfect_of(b)
	perfect = (d.art != null and d.art.parry()) or perfect
	_grade("swipe", v, b, true)
	d.grade.perfect = perfect
	d.tlog("beat %d parry%s left=%d" % [b.id, " perfect" if perfect else "", roundi(b.left / Tick.TICK)])
	d.stats.parries += 1
	d.stats.perfect += 1 if perfect else 0
	d.p_state = Duel.PState.SWING
	d.p_timer = 0.1
	d.player.play(&"parry", 1 if float(row.side) > 0.0 else -1)
	_parry_fx(perfect, d.player.get_clash_point().lerp(node.get_clash_point(), 0.35))
	d.hud.banner({"shot": "RETURNED" if perfect else "DEFLECTED", "hex": "SEAL CUT"}.get(b.kind, "PERFECT PARRY" if perfect else "PARRY"), Color(1.0, 0.95, 0.75), 0.5)
	d._add_surge(15.0)
	d.mana = minf(d.mana + 10.0, 100.0)
	d.p_hp = minf(d.p_hp + Rules.heal("parry", "", d.leech), d.player_max_hp)
	node.set_tell(Color.BLACK, 0.1)
	node.play(&"stagger")
	_done(row, num("flank_stagger"))
	_stand_up(row, 0.7)
	_answered(b, "perfect" if perfect else "parry")
	_flank["deflect" if b.kind == "shot" else ("cut" if b.kind == "hex" else ("perfect" if perfect else "parry"))] += 1
	if b.kind == "shot":
		# Back at the one who loosed it: the shot's own weight, before the share a flank's beats are cut to.
		var back := float(b.power) * Rules.deflect_mult(perfect, b.shot) * (num("flank_return") if perfect else 1.0)
		d.fx.shot_flies(d.player.get_clash_point(), node.get_clash_point(), b.shot)
		hurt(row, back, "shot")
	if perfect:
		if d.element == "storm":
			hurt(row, d.slash_damage * 2.5 * Rules.element_mult("storm", row.def.weak, row.def.resist), "storm")
		if Run.perk("g3"):
			hurt(row, d.slash_damage * Rules.riposte_mult("perk"), "riposte")
	if d.procs != null:
		d.procs.parried(perfect, b.shot if b.kind == "shot" else "", b.heavy)
	if frozen() or d.result != "":
		return
	var gain := d.def.break_per_parry * float(Tune.B1.gain_perfect if perfect else Tune.B1.gain_parry) * num("flank_posture")
	d.posture.e_gain(gain * (1.0 - float(Tune.GAP.posture) * d.gap))


## A flank's blow parried: the parry's sparks and chime, without the camera punch, the long slow motion and the red
## panel, which belong to the mark (the panel draws only the hero and the mark, and would hide the next beat).
func _parry_fx(perfect: bool, mid: Vector3) -> void:
	d._shake = maxf(d._shake, float(Tune.B1.parry_shake) * 0.6)
	d.fx._buzz(40)
	if d.fx.cel:
		d.fx.Fx.parry(d, mid, perfect)
	d.fx._burst(mid, 20)
	if perfect:
		d.sfx.layer("L3")
		d.fx._burst2(mid, int(Tune.B1.perfect_sparks))
		d.fx._hitstop(float(Tune.B1.perfect_freeze))
		d.hud.posture_pulse()
	else:
		d.sfx.play("clang", 0.0, 0.08)


# ---------------------------------------------------------------- the flanks' health

## Damage to a flank from anything (a returned shot, a spell, a role). It can kill it.
func hurt(row: Dictionary, dmg: float, how := "") -> void:
	if not _is_flank(row) or d.result != "" or float(row.hp) <= 0.0:
		return
	var node: FighterVisual = row.node
	row.hp = maxf(float(row.hp) - dmg, 0.0)
	d.hud.float_text(str(roundi(dmg)), node.get_clash_point() + Vector3(0, 0.6, 0), Color(1.0, 0.95, 0.8), true)
	node.flash(Color(1.0, 0.9, 0.7))
	d.tlog("flank %s hurt %.2f hp=%.2f" % [row.role, dmg, row.hp])
	if roles != null and roles.has_method(&"hurt"):
		roles.call(&"hurt", row, dmg, how)
	if float(row.hp) > 0.0:
		if not row.enr and float(row.hp) <= (row.def as EnemyDef).max_hp * 0.5:
			row.enr = true
			row.spd = float(row.spd) * 1.15
		return
	if how == "shot":
		_shot_kills += 1
	_fall(row)


## A flank dies where it stands, the mark still up: no finisher, the kill is banked as any other.
func _fall(row: Dictionary) -> void:
	var node: FighterVisual = row.node
	_blank(row)
	for i in d.others.size():
		if is_same(d.others[i], row):
			d.others.remove_at(i)
			break
	d.stage.settle()
	node.set_tell(Color.BLACK, 0.1)
	node.play(&"death")
	node.flash(Color.WHITE)
	d.sfx.layer("L2")
	d.fx._burst2(node.get_clash_point(), 24)
	d.fx._buzz(80)
	d._shake = maxf(d._shake, 0.9)
	if d.fx.cel:
		d.get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(node) and is_instance_valid(d):
				d.fx.Fx.death_ash(d, d.fx.cel_feet(node)))
	d.hud.banner("%s FALLS" % (row.def as EnemyDef).display_name.to_upper(), Color(1.0, 0.8, 0.5), 0.9)
	d._bank_kill(row)
	if roles != null and roles.has_method(&"fell"):
		roles.call(&"fell", row)


## A foe is down for good (duel.gd _bank_kill): `flank` its row, {} for the mark. A captain's fall throws the rest.
func downed(flank: Dictionary) -> void:
	if sworn != "led" or not (mark if flank.is_empty() else flank).get("captain", false):
		return
	sworn = "lost"
	if d.others.is_empty() and flank.is_empty():
		return
	falter(num("captain_shock"))
	d.tlog("captain down")
	d.hud.banner("THE CAPTAIN IS DOWN: THEY LOSE HEART", Color(1.0, 0.85, 0.5), 1.4)


# ---------------------------------------------------------------- the mark

## duel_enemy.gd, as the mark begins a blow that would land in `left` seconds: the time it takes instead, longer only
## when a flank's beat the player is already answering would land too near it.
func mark_begins(left: float) -> float:
	_seq += 1
	var a := d.cur_attack
	_mark_beat = {"id": _seq, "row": mark, "from": d.enemy, "mark": true, "role": mark.role, "kind": _kind_of(a), "need": _need_of(a), "heavy": a.heavy, "damage": a.damage}
	var hold := Tick.q(0.42 / maxf(d.e_speed, 0.05)) if a.feint else 0.0
	var locked: Array = []
	for o in d.others:
		if not (o.beat as Dictionary).is_empty() and _locked(o.beat):
			locked.append(o.beat)
	# A beat parried early still counts until the moment it was to land.
	if _last_land > float(d.stats.time):
		locked.append({"left": _last_land - float(d.stats.time)})
	var lands := left + hold
	if not d.others.is_empty() and _last_land > -50.0:
		# Its own blows keep the gap too while others stand: a bowman faced in a group loosed one every 0.6 s, faster than
		# the whole group was allowed to, and dealt most of the early groups' damage.
		lands = maxf(lands, gap_min() - (float(d.stats.time) - _last_land))
	return Tick.q(_clear_of(lands, {"blows": []}, locked) - hold)


## duel.gd and duel_enemy.gd, when the mark's blow is answered or lands (before its damage).
func mark_answered(how: String) -> void:
	if _mark_beat.is_empty():
		return
	var b := _mark_beat
	_mark_beat = {}
	b["left"] = d.e_timer if how in ["parry", "perfect"] else 0.0
	_damage_by(mark.role)
	_answered(b, how)


## The mark's blow went away unanswered: it was opened, or another foe was faced.
func _mark_watch() -> void:
	if not _mark_beat.is_empty() and d.e_state != Duel.EState.WINDUP:
		mark_answered("broken")


## duel_stage.gd, when the player turns to another foe: `row` is the mark now. Its own beat goes; the others' go on.
func faced(row: Dictionary, switched := false) -> void:
	mark_answered("broken")
	_damage_by(mark.role)
	if switched:
		_switches += 1
	mark = row
	_blank(row)
	_next_combo = []


## The mark steps back into the flank (duel_stage.gd switch_target): its row, up to date, ready to strike again soon.
func step_back(side: float) -> Dictionary:
	var row := mark
	row.merge({"node": d.enemy, "def": d.def, "enc": d._enc, "hp": d.e_hp, "pst": d.e_posture, "enr": d.enraged, "spd": d.e_speed, "side": side}, true)
	_blank(row)
	row["timer"] = Tick.q(num("open_after"))
	return row


# ---------------------------------------------------------------- the record

func _answered(b: Dictionary, how: String) -> void:
	if not _kinds.has(b.kind):
		_kinds[b.kind] = {}
	_kinds[b.kind][how] = int(_kinds[b.kind].get(how, 0)) + 1
	_faced[int((b.row as Dictionary).idx)] += 1
	_flank_beats += 0 if b.mark else 1
	_together_beats += 1 if how != "broken" and not d.others.is_empty() else 0
	if how != "broken":
		var at := float(d.stats.time) + maxf(float(b.left), 0.0)
		if _last_land > -50.0 and not d.others.is_empty():
			_min_gap = minf(_min_gap, absf(at - _last_land))
		_last_land = at
		_run += 1
		_max_run = maxi(_max_run, _run)
	d.tlog("answered %s %s %s" % [b.role, b.kind, how])
	if roles != null and roles.has_method(&"answered"):
		roles.call(&"answered", b, how)
	d.beat_answered.emit(b, how)


## Damage the player has taken since the last call was this role's.
func _damage_by(role: String) -> void:
	var now := float(d.stats.dmg_taken)
	if now > _hurt_seen:
		_hurt_by[role] = float(_hurt_by.get(role, 0.0)) + now - _hurt_seen
	_hurt_seen = now


## The GROUP line. Each kind: every beat faced, and how it ended (`parry` and `perfect` apart).
func report(outcome: String) -> String:
	_damage_by(mark.role)
	var s := "GROUP party=%s result=%s time=%.1f progress=%.2f" % [",".join(_party), outcome, d.stats.time, progress]
	for kind in _kinds:
		var total := 0
		var parts := PackedStringArray()
		for how in HOWS:
			var n := int(_kinds[kind].get(how, 0))
			total += n
			parts.append("%s:%d" % [how, n])
		s += " %s=faced:%d,%s" % [kind, total, ",".join(parts)]
	var from := PackedStringArray()
	for i in _faced.size():
		from.append("%s:%d" % [_party[i].replace(":", "/"), _faced[i]])
	s += " from=" + ",".join(from)
	s += " flankbeats=%d together=%.1f,beats:%d" % [_flank_beats, _together, _together_beats]
	s += " flank=parry:%d,perfect:%d,deflect:%d,cut:%d" % [_flank.parry, _flank.perfect, _flank.deflect, _flank.cut]
	var hurt_s := PackedStringArray()
	for role in _hurt_by:
		hurt_s.append("%s:%.1f" % [role, _hurt_by[role]])
	s += " dmg=" + (",".join(hurt_s) if not hurt_s.is_empty() else "none")
	return s + " switches=%d shotkills=%d mingap=%.2f/%.2f maxpend=%d/%d maxrun=%d/%d" % [_switches, _shot_kills, _min_gap, gap_min(),
		_max_pend, roundi(num("pending_max")), _max_run, roundi(num("phrase_max"))] + (" mercy=%d" % int(mercy)) + ("" if sworn == "" else " sworn=" + sworn) + ("" if roles == null else str(roles.call(&"report")))


# ---------------------------------------------------------------- the roles' side (duel_roles.gd, lane 2)

## The seals on the player: [{id: "bind"|"mire"|"veil", left, total, letter}] (`letter`: the parry Bind has sealed).
func statuses() -> Array:
	return roles.call(&"statuses") if roles != null else []


## The healer's chant: {} or {from: row, to: row, left, total}.
func mend() -> Dictionary:
	return roles.call(&"mend") if roles != null else {}


## The share of posture damage the mark takes now: less while a healer chants for it (duel_posture.gd e_gain).
func guard() -> float:
	var m := mend()
	return num("mend_guard") if not m.is_empty() and is_same(m.to, mark) else 1.0


## Veil: the strip, the numbers and the arrows hide; the fighters' own tells stay.
func veiled() -> bool:
	return statuses().any(func(s): return s.id == "veil")


## The chant in the list of beats: kind "mend", no answer, for the guides to draw.
func _mend_beat(out: Array) -> void:
	var m := mend()
	if m.is_empty():
		return
	var on_mark := is_same(m.from, mark)
	out.append({"id": 0, "row": m.from, "from": m.from.node, "mark": on_mark, "role": m.from.role, "kind": "mend", "need": "",
		"lands": d.clock.smooth(m.left) if Tick.on else float(m.left), "windup": m.total, "window": 0.0, "perfect": 0.0, "open": false,
		"heavy": false, "block": false, "feint": false, "side": 0.0 if on_mark else float(m.from.side), "phase": "windup"})


## A flank loses the beat it was winding up (it was hit): the tell goes and it waits `delay` longer for its next.
func drop_beat(row: Dictionary, delay := 0.0) -> void:
	var b: Dictionary = row.beat
	if b.is_empty():
		return
	(row.node as FighterVisual).set_tell(Color.BLACK, 0.1)
	(row.node as FighterVisual).play(&"stagger")
	_done(row, delay)
	_stand_up(row, 0.7)
	if b.phase == "windup":
		_answered(b, "broken")


## duel.gd input_ranged asks here first. True: the shot flew at a chanting healer or a hexer casting a seal.
func sidearm() -> bool:
	var row: Dictionary = roles.call(&"silence_target") if roles != null else {}
	if row.is_empty():
		return false
	var node: FighterVisual = row.node
	d.fx.shot_flies(d.player.get_clash_point(), node.get_clash_point(), "bow")
	d.sfx.play("hit")
	d.hud.banner("INTERRUPTED", Color(0.9, 0.95, 1.0), 0.6)
	var dmg := 7.0 * float(Items.info(d.ranged_id).power) * d.ranged_mult
	hurt(row, dmg, "sidearm")
	d.bow_trick(dmg, row)
	return true


## Stand a fallen foe up again (a room's law, a boss's call): `d.foes[i]` comes back as a flank with `share` of its
## health. False when it has not fallen, the fight is over, or the party is full. Its kill was banked when it first
## fell, so falling again pays nothing (`banked`).
func revive(i: int, share := 0.5) -> bool:
	if d.result != "" or i < 0 or i >= d.foes.size() or d.others.size() + 1 >= d.party_cap() + (1 if d.e_state == Duel.EState.DEAD else 0):
		return false
	var row: Dictionary = d.foes[i]
	var node: FighterVisual = row.node
	if not is_instance_valid(node) or _is_flank(row) or not d.slain.any(func(r): return r.node == node):
		return false
	var e := row.def as EnemyDef
	var left := d.others.filter(func(o): return float(o.side) < 0.0).size()
	row.merge({"paid": true, "hp": maxf(e.max_hp * clampf(share, 0.0, 1.0), 1.0), "pst": 0.0, "enr": false, "spd": e.speed,
		"side": -1.0 if left * 2 <= d.others.size() else 1.0, "timer": Tick.q(num("open_after") + 0.8)}, true)
	_blank(row)
	d.others.append(row)
	d.stage._seat(row, 0.3)
	node.flash(Color(0.7, 1.0, 0.8))
	d.hud.banner("%s RISES" % e.display_name.to_upper(), Color(0.7, 1.0, 0.8), 0.9)
	d.tlog("revive %d hp=%.2f" % [i, row.hp])
	return true


## duel.gd _bank_kill: has this foe's kill been paid already (it was revived)?
func banked(node: Node) -> bool:
	return d.foes.any(func(f): return f.node == node and f.get("paid", false))

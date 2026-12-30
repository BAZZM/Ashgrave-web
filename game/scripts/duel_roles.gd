extends RefCounted
## What each role of a group fight does (docs/GROUP_FIGHTS.md, "Roles" and "Roles API (lane 2)"). Loaded with load() by the
## conductor (duel_group.gd), so only in a fight with more than one foe. The conductor asks `next_beat` when a flank is
## ready and always decides where a beat goes; this script says what it is, runs the healer's chant and the hexer's
## seals, and starts the set plays of game/data/groups.json. The numbers are Tune.GROUP, through `g.num`.
##
## Times are game seconds counted down in whole ticks (Tick.q); an absolute time is the fight's clock (`d.stats.time`).

const Tune := preload("res://scripts/combat_tune.gd")
const Tick := preload("res://scripts/combat_tick.gd")
const EPS := 0.001
const SEALS := ["bind", "mire", "veil"]
const VIOLET := Color(0.72, 0.45, 1.0)
const GREEN := Color(0.55, 1.0, 0.7)

var g: Node
var d: Duel
## The chant running: {from: row, to: row, left, total}, or {}. `seen` is the healer's health when it was last looked at
## as the mark, whose wounds come through the duel and not through the conductor.
var _mend := {}
## The seal on the player: {id, left, total, letter}, or {}.
var _seal := {}
## The next seal may be cast from this time on; which of SEALS it will be.
var _seal_at := 0.0
var _seal_n := 0
var _only := ""
## The player's dodge refill before Mire stopped it.
var _regen := 0.0
var _charges := 0.0
## The party's mean level, for the plays' `level`.
var _level := 0.0
## The set play running (see _start), or {}; seconds until the next may begin; the one before.
var _play := {}
var _play_in := 0.0
## ...and how long one has been due with no moment for it.
var _play_due := 0.0
var _last_play := ""
var _play_n := 0

# The GROUP line.
var _healed := 0.0
var _mends := {"done": 0, "broken": 0, "lost": 0}
var _landed := {"bind": 0, "mire": 0, "veil": 0}
var _cut := {"bind": 0, "mire": 0, "veil": 0}
var _plays := {}
var _mire := {"refill": 0.0, "short": 0.0}


func _init(conductor: Node) -> void:
	g = conductor
	d = g.d
	for f in d.foes:
		_level += d.level_of(f.enc) / d.foes.size()
	_play_in = Tick.q(g.num("play_first"))
	_seal_n = int(d.roll(0.0, 2.99))
	# Test aid (duel-group-hex): `--seal=bind`, only that seal.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seal="):
			_only = a.trim_prefix("--seal=")


# ---------------------------------------------------------------- what the conductor asks

func next_beat(row: Dictionary, ctx: Dictionary) -> Dictionary:
	if _hush():
		return {"rest": 0.2}
	match String(row.role):
		"archer": return _archer(row, ctx)
		"healer": return _healer(row)
		"hexer": return _hexer(row, ctx)
	return {}


## The captain of a sworn party is about to call a play: the others wait for it.
func _hush() -> bool:
	return g.sworn == "led" and d.others.size() > 1 and _play.is_empty() and _play_in <= 0.0 and _play_due < g.num("captain_hush")


## A shot. Every other one is covering fire, set to land just after the mark's guard drops; the rest take the first gap
## in the blades. How many may land in an opening is the conductor's `open_cover`.
func _archer(row: Dictionary, ctx: Dictionary) -> Dictionary:
	var spec := _cast(row, "shot", "bow")
	row["shots"] = int(row.get("shots", 0)) + 1
	var open: Array = ctx.open
	if int(row.shots) % 2 == 0 and not open.is_empty() and float(open[0]) > 0.0 and float(open[0]) < 3.0 and g.num("open_cover") >= 1.0:
		spec["land"] = float(open[0]) + g.num("cover_in")
	return spec


func _healer(row: Dictionary) -> Dictionary:
	if not _mend.is_empty():
		return {"rest": maxf(float(_mend.left), 0.3)}
	var to := _most_hurt(row)
	if not to.is_empty() and d.stats.time >= float(row.get("mend_at", 0.0)):
		_chant(row, to)
		return {"rest": float(_mend.total)}
	if d.roll(0.0, 1.0) > g.num("jab_chance"):
		return {"rest": d.roll(0.8, 1.6)}
	# From the back line its jab is a weak bolt of light: sent back, it wounds the healer.
	return _cast(row, "shot", "cast", g.num("jab_dmg"))


func _hexer(row: Dictionary, ctx: Dictionary) -> Dictionary:
	if _seal_free() and not _saved_for_play():
		for i in SEALS.size():
			var id: String = SEALS[(_seal_n + i) % SEALS.size()]
			var letter := _striker_side(ctx) if id == "bind" else ""
			if _fair(id, letter):
				_seal_n += i + 1
				return _seal_beat(row, id, letter)
	return _cast(row, "shot", "cast")


## The keys of a thrown beat over the plain one, whatever the figure carries (a tower lesser can be an archer).
func _cast(row: Dictionary, kind: String, shot: String, share := 1.0) -> Dictionary:
	var e := row.def as EnemyDef
	return {"kind": kind, "shot": shot, "heavy": false, "wind": g.num("wind_" + kind) / maxf(float(row.spd), 0.05),
		"power": e.side_damage * share, "damage": e.side_damage * g.num("flank_dmg") * share}


func _of(row: Dictionary) -> bool:
	return is_same(row, g.mark) or g._is_flank(row)


# ---------------------------------------------------------------- the healer's Mend

## The ally with the least of its health left, if it has lost enough to be worth a chant; {} when none.
func _most_hurt(healer: Dictionary) -> Dictionary:
	var best := {}
	var least: float = g.num("mend_from")
	for row in [g.mark] + d.others:
		if is_same(row, healer):
			continue
		var hp: float = d.e_hp if is_same(row, g.mark) else float(row.hp)
		var share: float = hp / (row.def as EnemyDef).max_hp
		if hp > 0.0 and share < least:
			least = share
			best = row
	return best


## A healer does not wait its turn to chant: the moment an ally is hurt enough, a jab it has not begun is put away.
func _wake() -> void:
	for o in d.others:
		if o.role != "healer" or d.stats.time < float(o.get("mend_at", 0.0)) or (o.beat as Dictionary).get("phase", "queued") != "queued":
			continue
		var to := _most_hurt(o)
		if not to.is_empty():
			o.beat = {}
			_chant(o, to)
			o.timer = float(_mend.total)
			return


func _chant(row: Dictionary, to: Dictionary) -> void:
	var total := Tick.q(g.num("mend_time"))
	_mend = {"from": row, "to": to, "left": total, "total": total}
	var node: FighterVisual = row.node
	node.play(&"cast", 1, total)
	node.set_tell(GREEN * 0.7, 0.4)
	d.sfx.play("spell_ward", -9.0, 0.03, 1.2)
	d.tlog("mend begins on %s, %d" % [to.role, roundi(total / Tick.TICK)])


func _tick_mend(delta: float) -> void:
	if _mend.is_empty():
		_wake()
		return
	var from: Dictionary = _mend.from
	if _of(from) and not _of(_mend.to):
		# Its ally fell: it chants on for the next one hurt.
		var next := _most_hurt(from)
		if not next.is_empty():
			_mend.to = next
	if not _of(from) or not _of(_mend.to):
		_end_mend("lost")
		return
	_mend.left = Tick.q(float(_mend.left) - delta)
	if is_same(from, g.mark):
		# The player turned on it: it chants on with its guard down, and the first cut ends the chant.
		if d.e_hp < float(_mend.get("seen", d.e_hp)) - EPS or d.e_state == Duel.EState.WINDUP:
			_end_mend("broken")
			return
		_mend["seen"] = d.e_hp
		if d.e_state == Duel.EState.IDLE:
			d.ai._open(maxf(float(_mend.left), 0.6), "winded")
			(from.node as FighterVisual).play(&"cast", 1, float(_mend.left))
	else:
		_mend.erase("seen")
	if float(_mend.left) <= EPS:
		_heal()


func _heal() -> void:
	var to: Dictionary = _mend.to
	var most: float = (to.def as EnemyDef).max_hp
	var on_mark := is_same(to, g.mark)
	var hp: float = d.e_hp if on_mark else float(to.hp)
	var from: Dictionary = _mend.from
	var n := int(from.get("mended", 0))
	from["mended"] = n + 1
	var gain: float = minf(most * g.num("mend_heal") * pow(g.num("mend_fade"), n), most - hp)
	if on_mark:
		d.e_hp += gain
		d.e_posture *= g.num("mend_calm")
	else:
		to.hp = hp + gain
		to.pst = float(to.pst) * g.num("mend_calm")
	_healed += gain
	var node: FighterVisual = to.node
	node.flash(GREEN)
	d.hud.float_text("+%d" % roundi(gain), node.get_clash_point() + Vector3(0, 0.6, 0), GREEN, true)
	d.sfx.play("spell_ward", -4.0, 0.03)
	d.tlog("mend heals %s %.2f" % [to.role, gain])
	_end_mend("done")


## `why`: done, broken (the healer was hurt, or its ally perfectly parried) or lost (one of the two is gone).
func _end_mend(why: String) -> void:
	var from: Dictionary = _mend.from
	var node: FighterVisual = from.node
	_mend = {}
	_mends[why] += 1
	from["mend_at"] = d.stats.time + g.num("mend_rest")
	d.tlog("mend " + why)
	if not _of(from) or not is_instance_valid(node):
		return
	node.set_tell(Color.BLACK, 0.2)
	if why == "broken":
		d.hud.banner("CHANT BROKEN: THEY FALTER", GREEN, 0.9)
		if _of(from) and not is_same(from, g.mark):
			g.falter(g.num("mend_shock"))
		d.sfx.play("break", -6.0, 0.05, 1.2)
		node.play(&"stagger")
	else:
		node.play(&"idle")
	if is_same(from, g.mark):
		# Still open, for a few cuts more.
		if d.e_state == Duel.EState.OPEN and d.open_reason == "winded":
			d.e_timer = minf(d.e_timer, 1.2)
		return
	from.timer = Tick.q(g.num("flank_stagger") if why == "broken" else 0.8)
	g._stand_up(from, 0.7)


# ---------------------------------------------------------------- the hexer's seals

## One at a time: none on the player, none on its way, and the hexers have rested.
func _seal_free() -> bool:
	return _seal.is_empty() and d.stats.time >= _seal_at and not d.others.any(func(o): return (o.beat as Dictionary).get("kind", "") == "hex")


## Every beat stays answerable: Bind leaves a dodge (one must be ready), and neither it nor Mire comes where a room law
## has taken the dodge away.
func _fair(id: String, letter: String) -> bool:
	if _only != "" and id != _only:
		return false
	var no_dodge: bool = g.banned("dodge") or (d.law != null and d.law.call(&"has", "no_dodge") == true)
	match id:
		"bind": return letter != "" and not no_dodge and d.dodge_charges >= 1.0 and not g.banned(letter)
		"mire": return not no_dodge
	return true


## A play that opens with a seal is due: the hexer keeps its hand for it a while, and throws a bolt instead.
func _saved_for_play() -> bool:
	if _play_in > 0.0 or _play_due > g.num("play_save"):
		return false
	var table: Dictionary = d.laws.get("plays", Content.dict("groups", "plays"))  # a named band brings its own (game/land/bands.gd)
	for key in table:
		if table[key].steps[0].do in SEALS and float(table[key].level) <= _level:
			if (table[key].needs as Array).all(func(r): return r == g.mark.role or d.others.any(func(o): return o.role == r)):
				return true
	return false


func _seal_beat(row: Dictionary, id: String, letter: String) -> Dictionary:
	var spec := _cast(row, "hex", "cast", 0.0)
	spec.merge({"hex": id, "letter": letter, "on_land": _land_seal})
	return spec


## The parry a striker is about to ask for: a flank striker's side, else the first cut from a side the mark has coming.
func _striker_side(ctx: Dictionary) -> String:
	for b in ctx.beats:
		if b.kind == "blade" and b.need in ["L", "R"] and float(b.lands) > g.num("wind_hex"):
			return b.need
	for o in d.others:
		if o.role == "striker":
			return "L" if float(o.side) < 0.0 else "R"
	for b in ctx.beats:
		if b.kind == "blade" and b.need in ["L", "R"]:
			return b.need
	return ""


func _land_seal(b: Dictionary) -> void:
	var id := String(b.hex)
	var time := Tick.q(g.num(id + "_time"))
	_seal = {"id": id, "left": time, "total": time, "letter": String(b.letter)}
	_landed[id] += 1
	d.tlog("seal %s %s" % [id, b.letter])
	d.player.flash(VIOLET)
	d.sfx.play("spell_hush", -4.0, 0.04)
	match id:
		"bind":
			g.ban(b.letter, time)
			_press_bound(String(b.letter))
			d.hud.banner("BOUND: DODGE FROM THE %s" % ("LEFT" if b.letter == "L" else "RIGHT"), VIOLET, 1.0)
		"mire":
			_regen = d.dodge_regen
			_charges = d.dodge_charges
			d.dodge_regen = 0.0
			d.dodge_slow = g.num("mire_slow")
			d.hud.banner("MIRED: DODGES DO NOT REFILL", VIOLET, 1.0)
		"veil":
			d.hud.banner("VEILED: WATCH THEIR BODIES", VIOLET, 1.0)
	if d._bot != "" and g.veiled():
		print("VEILED %.1f" % time)


## The mark knows which side is bound: a combo it has not begun becomes one with a cut from there.
func _press_bound(letter: String) -> void:
	if g.mark.role != "striker" or not _play.is_empty() or not d.e_state in [Duel.EState.IDLE, Duel.EState.OPEN]:
		return
	var dir: int = AttackDef.Dir.LEFT if letter == "L" else AttackDef.Dir.RIGHT
	var pool: Array = d.ai.combo_pool().filter(func(c): return c.any(func(a): return a.dir == dir and g._kind_of(a) == "blade"))
	if not pool.is_empty():
		g._next_combo = d.pick(pool)


func _tick_seal(delta: float) -> void:
	if _seal.is_empty():
		return
	if _seal.id == "mire":
		# The record: what came back by itself (a perfect dodge gives a whole one back; time gives slivers).
		if d.dodge_charges > _charges and d.dodge_charges - _charges < 0.5:
			_mire.refill += d.dodge_charges - _charges
		_charges = d.dodge_charges
		_mire.short += delta if d.dodge_charges < float(d.dodge_max) else 0.0
	_seal.left = Tick.q(float(_seal.left) - delta)
	if float(_seal.left) > EPS:
		return
	if _seal.id == "mire":
		d.dodge_regen = _regen
		d.dodge_slow = 1.0
	d.tlog("seal %s ends" % _seal.id)
	_seal = {}
	_seal_at = d.stats.time + g.num("seal_rest")


# ---------------------------------------------------------------- set plays (groups.json `plays`)

func _tick_plays(delta: float) -> void:
	if not _play.is_empty():
		_run_play(delta)
		return
	if g.sworn == "lost":  # nobody left to call them
		return
	_play_in = maxf(Tick.q(_play_in - delta), 0.0)
	_play_due = _play_due + delta if _play_in <= 0.0 else 0.0
	# A play opens on a mark between two combos (idle, or open to the player), and never in the group's rest.
	if _play_in > 0.0 or not d.e_state in [Duel.EState.IDLE, Duel.EState.OPEN] or g._rest > 0.0:
		return
	var table: Dictionary = d.laws.get("plays", Content.dict("groups", "plays"))  # a named band brings its own (game/land/bands.gd)
	var fit: Array = []
	var sum := 0.0
	var hush := _hush()
	for key in table:
		if float(table[key].level) > _level or (table[key].get("captain", false) and g.sworn != "led") or (hush and not table[key].get("captain", false)) or (key == _last_play and table.size() > 1 and d.roll(0.0, 1.0) < 0.5):
			continue
		var cast := _fill(table[key].steps)
		if not cast.is_empty():
			fit.append([key, cast])
			sum += float(table[key].weight)
	if hush and fit.is_empty():
		return
	if fit.is_empty():
		_play_in = Tick.q(1.0)
		return
	var at: float = d.roll(0.0, sum)
	for f in fit:
		at -= float(table[f[0]].weight)
		if at <= 0.0 or is_same(f, fit[-1]):
			_start(f[0], table[f[0]].steps, f[1])
			return


## Who takes each step: a row per step, or [] when the party cannot play it now. A combo is the mark's if the mark has the
## role; blows and shots go to the flanks first, else to the mark (its combo then stands for the blow or shot).
func _fill(steps: Array) -> Array:
	var used: Array = []
	for i in steps.size():
		var s: Dictionary = steps[i]
		var pool: Array = d.others.filter(func(o): return (o.beat as Dictionary).get("phase", "queued") == "queued")
		if s.do == "combo":
			pool.push_front(g.mark)
		elif s.do in ["blow", "shot"]:
			pool.append(g.mark)
		var who := {}
		for row in pool:
			if row.role == s.who and not used.any(func(u): return is_same(u, row)):
				who = row
				break
		if who.is_empty() or (s.get("dir", "") == "sealed" and is_same(who, g.mark) and _sided().is_empty()):
			return []
		match String(s.do):
			"mend":
				if not _mend.is_empty() or d.stats.time < float(who.get("mend_at", 0.0)) or _most_hurt(who).is_empty():
					return []
			"bind", "mire", "veil":
				if not _seal_free() or not _fair(s.do, "L" if s.do == "bind" else ""):
					return []
		used.append(who)
	return used


func _start(key: String, steps: Array, cast: Array) -> void:
	_play_n += 1
	_play_due = 0.0
	_plays[key] = int(_plays.get(key, 0)) + 1
	_play = {"key": key, "id": _play_n, "t0": d.stats.time, "hold": 0.0, "combo": [], "steps": []}
	# The letter a Bind seals is the one the "sealed" blow after it will want.
	var letter := ""
	for i in steps.size():
		var s: Dictionary = steps[i]
		if is_same(cast[i], g.mark):
			_play.combo = _mark_combo(s)
			g._next_combo = _play.combo
		if s.get("dir", "") == "sealed":
			letter = ("LRU"[(_play.combo[0] as AttackDef).dir] if is_same(cast[i], g.mark) else ("L" if float(cast[i].side) < 0.0 else "R"))
	d.tlog("play " + key)
	for i in steps.size():
		var s: Dictionary = steps[i]
		var row: Dictionary = cast[i]
		var spec := {}
		_play.steps.append({"row": row, "do": s.do, "after": s.get("after", "prev"), "gap": float(s.get("gap", 0.0)), "land": d.stats.time, "live": true})
		if is_same(row, g.mark):
			continue
		match String(s.do):
			"mend":
				_chant(row, _most_hurt(row))
				row.timer = float(_mend.total)
				continue
			"bind", "mire", "veil":
				spec = _seal_beat(row, s.do, letter if s.do == "bind" else "")
				_seal_n = SEALS.find(s.do) + 1
			"shot":
				spec = _cast(row, "shot", "cast" if g._shot_kind(row) == "cast" else "bow")
		spec["play"] = _play_n
		g.set_beat(row, spec)
	_run_play(0.0)


## The mark's combos that begin with a cut from a side.
func _sided() -> Array:
	return d.ai.combo_pool().filter(func(c): return (c[0] as AttackDef).dir in [AttackDef.Dir.LEFT, AttackDef.Dir.RIGHT] and g._kind_of(c[0]) == "blade")


## The combo the mark brings to a play: `long` the longest it knows, `dir: sealed` one that begins from a side.
func _mark_combo(s: Dictionary) -> Array:
	var pool: Array = d.ai.combo_pool()
	if s.get("dir", "") == "sealed":
		return d.pick(_sided())
	if s.get("long", false):
		var most := 0
		for c in pool:
			most = maxi(most, c.size())
		pool = pool.filter(func(c): return c.size() == most)
	return d.pick(pool)


## Each step of the fight: set the beats not yet shown against the ones before them (the conductor then finds the place,
## only ever later), and keep an idle mark waiting for its turn, at most `play_hold` in all.
func _run_play(delta: float) -> void:
	var now: float = d.stats.time
	var spine: Dictionary = g._spine()
	var gap: float = g.gap_min()
	var prev := now
	var live := false
	var mark_step := false
	for s in _play.steps:
		var from: float = now if s.after == "start" else prev + maxf(s.gap, gap)
		if is_same(s.row, g.mark) and s.do in ["combo", "blow", "shot"]:
			mark_step = true
			var span := _combo_span(spine)
			if span.is_empty():
				# Its combo is over, or was broken: what is left of the play goes as plain beats.
				if s.live and d.e_state == Duel.EState.OPEN and d.open_reason != "winded":
					_end_play()
					return
				s.live = false
			else:
				s.land = now + span[1]
				live = true
				if d.e_state == Duel.EState.IDLE and not is_same(s, _play.steps[0]) and s.after != "start":
					_hold(from - (now + span[0]))
		elif s.do != "mend":
			var b: Dictionary = s.row.get("beat", {})
			if not _of(s.row) or b.get("play", 0) != _play.id:
				s.live = false
			else:
				live = true
				if b.phase == "queued" and not is_same(s, _play.steps[0]):
					b.left = maxf(Tick.q(from - now), float(b.wind)) + delta
				s.land = now + float(b.left)
		prev = maxf(prev, float(s.land))
	if not live or now - float(_play.t0) > 12.0:
		_end_play()
	elif not mark_step and d.e_state == Duel.EState.IDLE and not (spine.blows as Array).is_empty():
		_hold(prev + gap - (now + float(spine.blows[0].land)))


func _hold(more: float) -> void:
	more = minf(Tick.q(more), Tick.q(g.num("play_hold") - float(_play.hold)))
	if more > EPS:
		_play.hold += more
		d.e_timer += more


## Seconds to the first and the last landing of the play's combo, as the mark stands; [] when it is over or gone.
func _combo_span(spine: Dictionary) -> Array:
	var blows: Array = spine.blows
	if d.e_state in [Duel.EState.IDLE, Duel.EState.OPEN] and is_same(g._next_combo, _play.combo):
		return [blows[0].land, blows[-1].land]
	if is_same(d.combo, _play.combo) and d.e_state in [Duel.EState.WINDUP, Duel.EState.RECOVER] and int(spine.left) > 0:
		return [blows[0].land, blows[int(spine.left) - 1].land]
	return []


func _end_play() -> void:
	for o in d.others:
		(o.beat as Dictionary).erase("play")
	_last_play = _play.key
	_play = {}
	_play_in = Tick.q(g.num("play_rest"))


# ---------------------------------------------------------------- what the conductor tells

## Each step of the fight, an execution or a clash included: the seals wear off.
func wear(delta: float) -> void:
	_tick_seal(delta)


func tick(delta: float) -> void:
	_tick_mend(delta)
	_tick_plays(delta)


func answered(b: Dictionary, how: String) -> void:
	if not _mend.is_empty() and how == "perfect" and is_same(b.row, _mend.to):
		_end_mend("broken")
	if b.get("kind", "") == "hex" and how != "hit":
		if how in ["parry", "perfect"]:
			_cut[b.hex] += 1
		_seal_at = d.stats.time + g.num("seal_rest") * 0.6


func hurt(row: Dictionary, _dmg: float, _how: String) -> void:
	if not _mend.is_empty() and is_same(row, _mend.from):
		_end_mend("broken")
	if (row.beat as Dictionary).get("kind", "") == "hex":
		g.drop_beat(row, g.num("flank_stagger"))
		d.hud.banner("SEAL LOST", VIOLET, 0.6)


func fell(row: Dictionary) -> void:
	# (When its ally falls, _tick_mend finds the next one hurt.)
	if not _mend.is_empty() and is_same(row, _mend.from):
		_end_mend("lost")


# ---------------------------------------------------------------- what the guides read (through the conductor)

func statuses() -> Array:
	return [] if _seal.is_empty() else [_seal.duplicate()]


## The chant, while both stand.
func mend() -> Dictionary:
	if _mend.is_empty() or not _of(_mend.from) or not _of(_mend.to):
		return {}
	return {"from": _mend.from, "to": _mend.to, "left": _mend.left, "total": _mend.total}


## Whom the sidearm flies at instead of the mark: a chanting healer, or a hexer with a seal in hand; {} for the mark.
func silence_target() -> Dictionary:
	var m := mend()
	if not m.is_empty() and not is_same(m.from, g.mark):
		return m.from
	for o in d.others:
		if (o.beat as Dictionary).get("kind", "") == "hex" and o.beat.phase == "windup" and d.e_state != Duel.EState.WINDUP:
			return o
	return {}


## The roles' part of the GROUP line.
func report() -> String:
	var plays := PackedStringArray()
	for key in _plays:
		plays.append("%s:%d" % [key, _plays[key]])
	return " mend=healed:%d,done:%d,broken:%d,lost:%d landed=bind:%d,mire:%d,veil:%d cut=bind:%d,mire:%d,veil:%d refused=%d mire=refill:%.2f,short:%.1f plays=%s" % [
		roundi(_healed), _mends.done, _mends.broken, _mends.lost, _landed.bind, _landed.mire, _landed.veil, _cut.bind, _cut.mire, _cut.veil,
		g.refusals, _mire.refill, _mire.short, ",".join(plays) if not plays.is_empty() else "none"]

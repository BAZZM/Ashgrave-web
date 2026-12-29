extends "res://scripts/dungeon_piece.gd"
## Somebody who lives in the hall (docs/DUNGEONS.md, "Dwellers"): a figure and its few things, who talks, asks one small
## thing, and pays for it once. Never fights, never needed: a hall clears the same with every dweller left alone. Data:
##   label, height   the name over it, and how high
##   figure   a figure of rig.json ("npc_nan", "keeper"); none: only its things stand there. `scale`; `cloth`, `trim`: the plain figure's colours
##   things   what stands about it: "desk", "pipes", "stall", "lamp", "books", "forms", "tours", "stage"; `wings`: true for a moth's
##   board    words on its sign board, a short word or two a line
##   lines    what it says first, a line at a time; `early` after the first of them if the ask was met before it was put
##   ask      {"say", "kind", ...}: "fact" {"facts", "count": how many of them (all)}, where "spared:<foe>" is a foe let live;
##            "unhurt" {"foe"}: its fight won without a scratch, and any fight of the floor once that chance is gone;
##            "quiet" {"room"}: in at one side and out at another, no duel begun and nothing woken
##   wait     while it waits, in turn; `fail` instead, once the ask went wrong; `mercy` when no foe is left to fight unhurt
##   after    the thanks; the reward is given with the last line. `idle` from then on, `again` on a later visit to the hall
##   reward   {"gold", "flask", "mats", "forge"}; `forge` {"seed", "level", "name", "opts"} is one made weapon of its own name (arms.gd).
##            Its fact piece:<id> comes on with it, so a door's `opens_on` can wait for a dweller
## Lines stand on the hall's paper slip (dungeon_hud.gd lesson); a press gives the next. Prints
## HALL dweller=<id> state=<met|asked|done> for the balance log.

const Dress := preload("res://scripts/dungeon_dress.gd")
const Brush := preload("res://scripts/brush.gd")
## Beyond this it stops talking, and goes on when spoken to again.
const HEAR := 4.5

## "new", "met" (it has begun to talk), "asked", "done" (paid).
var _state := "new"
var _queue: Array = []
## What the state becomes with the last line of the queue.
var _then := ""
var _t := 0.0
var _talks := 0
var _ok := false
var _failed := false
var _dmg := 0.0
## The crossing of `ask.room` going on: {"from", "clean"}.
var _in := {}
var _fig: FighterVisual


func setup(_dungeon, _data: Dictionary) -> void:
	if data.has("figure"):
		var kind := str(data.figure)
		var look := {"style": "duelist", "body": Color(str(data.get("cloth", "#5A5048"))), "accent": Color(str(data.get("trim", "#D9A441"))), "over": {"plume": false, "half_cape": false}}
		if not kind.begins_with("npc_"):
			look = EnemyDef.make_wild(kind).look.duplicate(true)
		look.scale = float(data.get("scale", 0.96))
		_fig = FighterVisual.add_foe(self, kind, look)
		_fig.rotation.y = PI
	_things()


func near_prompt() -> String:
	return "TALK" if _queue.is_empty() else "NEXT"


func _ask() -> Dictionary:
	return data.get("ask", {})


func _met() -> bool:
	var a := _ask()
	if str(a.kind) == "fact":
		var on := 0
		for f: String in a.facts:
			# `paid:<id>`: somebody of another hall was helped (the save's halls.paid): an errand between two halls.
			if f.begins_with("paid:"):
				on += int(_paid(f.trim_prefix("paid:")))
			else:
				on += int(dg.run.spared.has(f.trim_prefix("spared:")) if f.begins_with("spared:") else dg.has_fact(f))
		return on >= int(a.get("count", (a.facts as Array).size()))
	return _ok or _spared_it()


func _paid(who: String) -> bool:
	var paid: Variant = Run.halls().get("paid")
	return paid is Dictionary and paid.has(who)


## An unhurt fight can no longer be had: nobody is left. It makes do.
func _spared_it() -> bool:
	return str(_ask().kind) == "unhurt" and _failed and not (dg.ents as Array).any(func(e): return e.type == "foe")


## Met on an earlier visit to the hall, cleared since.
func _again() -> bool:
	var met: Variant = Run.halls().get("met")
	return met is Dictionary and met.has(id) and int(dg.Save.done(dg.id).get("clears", 0)) > int(met[id])


func interact() -> void:
	if not _queue.is_empty():
		_next()
		return
	# `once`: an errand is paid a single time in a save, however often the hall is come back to.
	if data.get("once", false) and _paid(id):
		_state = "done"
	var fresh := _state in ["new", "met"]
	var hello: Array = [data.again] if _again() and data.has("again") else data.lines
	_then = ""
	if _state == "done":
		_queue = [data.get("idle", data.after[-1])]
	elif _met():
		_queue = [hello[0], data.get("early", "")] if fresh else []
		_queue.append_array(data.after if _ok or not _spared_it() else [data.get("mercy", data.after[0]), data.after[-1]])
		_then = "done"
	elif fresh:
		_queue = hello + [data.fail if _failed and data.has("fail") else _ask().say]
		_then = "asked"
	else:
		_queue = [data.fail] if _failed and data.has("fail") else [data.wait[_talks % (data.wait as Array).size()]]
	_queue = _queue.filter(func(q): return str(q) != "")
	_talks += 1
	if _state == "new":
		_become("met")
	if _fig != null:
		_fig.play(&"taunt")
	_next()


func _next() -> void:
	# A first-time line of another piece is read out first.
	if dg.ui.lesson_fresh() and dg.ui._lesson_kind != "dweller":
		_t = 0.2
		return
	var line := str(_queue.pop_front())
	_t = 1.8 + 0.045 * line.length()
	dg.ui.lesson(line, "", str(data.get("label", "")))
	dg.sfx.play("ui_open", -14.0, 0.08, 1.4)
	if _queue.is_empty() and _then != "":
		_become(_then)


func _become(state: String) -> void:
	_state = state
	if state != "met":
		if not (Run.halls().get("met") is Dictionary):
			Run.halls()["met"] = {}
		Run.halls().met[id] = int(dg.Save.done(dg.id).get("clears", 0))
	var gift := _pay() if state == "done" else ""
	if state == "done":
		# Kept for good, for the scroll's page of hall folk: this one was helped.
		if not (Run.halls().get("paid") is Dictionary):
			Run.halls()["paid"] = {}
		Run.halls().paid[id] = 1
	print("HALL dweller=%s state=%s ask=%s talks=%d%s%s" % [id, state, _ask().kind, _talks, " failed=1" if _failed else "", " gift=" + gift if gift != "" else ""])
	store()
	if state == "done":
		solve()


func _pay() -> String:
	var gift: Dictionary = data.get("reward", {})
	var gold := int(gift.get("gold", 0))
	var got := PackedStringArray()
	var flasks := int(gift.get("flask", 0))
	var room_left := maxi(Items.MAX_FLASKS - int(Run.data.potions), 0)
	if flasks > room_left:
		gold += 25 * (flasks - room_left)  # no belt left to hang it on: its price
		flasks = room_left
	if gold > 0:
		Run.data.gold += gold
		got.append("%d garlic" % gold)
	if flasks > 0:
		Run.data.potions = int(Run.data.potions) + flasks
		got.append("a flask" if flasks == 1 else "%d flasks" % flasks)
	for m in gift.get("mats", {}):
		Run.add_mat(m, int(gift.mats[m]))
		got.append(str(Craft.MATS[m].name))
	var f: Dictionary = gift.get("forge", {})
	if not f.is_empty():
		var arms: GDScript = Run.arms()
		var wid: String = arms.id_of(int(f.seed))
		if not Run.data.inventory.has(wid):
			var row: Dictionary = arms.forge(int(f.seed), int(f.level), f.get("opts", {}))
			row.name = str(f.get("name", row.name))
			arms.register(wid, row)
			var told: String = arms.take(wid)
			got.append("the %s" % row.name if Run.data.inventory.has(wid) else told)
	if not got.is_empty():
		Sfx.ui("coin")
		dg.say("%s gives you %s." % [data.get("label", "They"), " and ".join(got)])
	return "+".join(got).replace(" ", "_")


func tick(dt: float) -> void:
	var to: Vector3 = dg.hero_pos - position
	var d := Vector2(to.x, to.z).length()
	if _fig != null:
		# A figure is some fifteen draws: from another room it is drawn only close by.
		_fig.visible = dg.room == room or d < 18.0
		_fig.rotation.y = lerp_angle(_fig.rotation.y, atan2(-to.x, -to.z) - rotation.y if d < 6.0 and absf(to.y) < 1.2 else PI, minf(dt * 4.0, 1.0))
	if _queue.is_empty() or d > HEAR:
		return
	_t -= dt
	if _t <= 0.0:
		_next()


func on_event(event_name: String, args: Dictionary) -> void:
	if _ok or _state == "done":
		return
	var a := _ask()
	match str(a.kind):
		"unhurt":
			if event_name == "duel":
				_dmg = float(dg.row.dmg)
			elif event_name == "duel_won":
				var named: bool = not a.has("foe") or args.foes.has(a.foe)
				if float(dg.row.dmg) - _dmg > 0.5:
					_failed = _failed or named
				else:
					_ok = named or _failed
				store()
		"quiet":
			if event_name == "duel" or event_name == "fact" and args.on and (str(args.name).begins_with("noise:") or str(args.name).begins_with("ambush:")):
				if not _in.is_empty():
					_in.clean = false
			elif event_name == "room" and args.id == a.room:
				_in = {"from": args.from, "clean": true}
			elif event_name == "room" and not _in.is_empty():
				_ok = _in.clean and args.id != _in.from
				_failed = _failed or not _in.clean
				_in = {}
				store()


func save_state() -> Variant:
	return {"state": _state, "talks": _talks, "ok": _ok, "failed": _failed}


func load_state(state: Variant) -> void:
	if state is Dictionary:
		_state = str(state.get("state", "new"))
		_talks = int(state.get("talks", 0))
		_ok = bool(state.get("ok", false))
		_failed = bool(state.get("failed", false))
		if _state != "new":
			print("HALL dweller=%s state=%s from=save" % [id, _state])


## Talk to it, and again once it can be paid for. Never worth a fall, nor a second try once the robot gave up on it.
func bot_hint() -> Dictionary:
	if _queue.is_empty() and (_state == "done" or _state == "asked" and not _met()) or dg.bot != null and dg.bot._gave_up.has("piece " + id):
		return {}
	return {} if dg.room != room and (dg.plan.route(dg.room, room) as Array).is_empty() else {"do": "use"}


# ---------------------------------------------------------------- what stands about it (one mesh; +z is its front)

func _things() -> void:
	var l: RefCounted = dg.build._mesher()
	var d := Dress.new(l, dg.theme, dg.build._lean)
	var wood := Dress.shade(dg.theme.wood, 1.35)
	var rug := Dress.RED.darkened(0.25)
	var solid: Array = [Rect2(-0.35, -0.35, 0.7, 0.7)]
	match str(data.get("things", "")):
		"desk", "forms":
			solid.append(Rect2(-0.75, 0.5, 1.5, 0.6))
			l.box(Vector3(1.5, 0.08, 0.6), Vector3(0, 0.72, 0.8), wood)
			for x: float in [-0.66, 0.66]:
				l.box(Vector3(0.09, 0.7, 0.5), Vector3(x, 0.35, 0.8), Dress.INK)
			l.box(Vector3(0.62, 0.05, 0.42), Vector3(-0.05, 0.79, 0.82), Dress.PAPER, true, 0.1, Basis(Vector3.UP, 0.12))
			l.box(Vector3(0.7, 0.56, 0.03), Vector3(-0.05, 0.42, 1.1), rug)  # the cloth his sign hangs on
			d.glyph(Vector3(-0.05, 0.4, 1.12), Vector3.RIGHT, 0.17, 3.0)
			l.turned(Transform3D(Basis.IDENTITY, Vector3(0.5, 0.76, 0.72)), [[0.06, 0.0], [0.08, 0.08], [0.04, 0.12]], 6, Dress.INK)
			if str(data.things) == "forms":
				for i in 3:  # two hundred years of forms
					for k in 4 + 3 * i:
						l.box(Vector3(0.44, 0.07, 0.32), Vector3(-1.15 + 0.03 * ((k * 7) % 3), 0.04 + 0.075 * k, 0.55 - 0.5 * i), Dress.shade(Dress.PAPER, 0.82 + 0.09 * (k % 3)), k % 3 == 0, 0.05, Basis(Vector3.UP, 0.25 * ((k * 5) % 3 - 1)))
			else:
				l.box(Vector3(0.3, 0.2, 0.24), Vector3(-0.55, 0.86, 0.72), Dress.BRASS)  # the till
		"pipes":
			var iron := Color("#69768F")
			l.turned(Transform3D(Basis.IDENTITY, Vector3(-0.85, 0, 0.45)), [[0.2, 0.0], [0.27, 0.4], [0.24, 0.4], [0.2, 0.32], [0.0, 0.32]], 9, [wood, Dress.INK, wood, Color("#2B4E86")])
			l.limb([Vector3(-1.1, 0.42, 0.45), Vector3(-0.85, 0.66, 0.45), Vector3(-0.6, 0.42, 0.45)], [0.02, 0.02, 0.02], 5, Dress.INK)
			l.limb([Vector3(0.95, 0.0, -0.3), Vector3(0.95, 0.3, -0.3), Vector3(0.95, 0.45, -0.15), Vector3(0.95, 0.45, 0.5)], [0.11, 0.11, 0.11, 0.11], 7, iron)
			for p: Vector3 in [Vector3(0.95, 0.14, -0.3), Vector3(0.95, 0.45, 0.2)]:
				l.box(Vector3(0.3, 0.12, 0.3) if p.y < 0.3 else Vector3(0.3, 0.3, 0.12), p, Dress.BRASS)
			l.box(Vector3(0.09, 1.15, 0.06), Vector3(-0.72, 0.56, -0.25), iron, true, 0.0, Basis(Vector3.BACK, 0.28))  # a spanner as long as his leg
			for x: float in [-0.99, -0.8]:
				l.box(Vector3(0.08, 0.24, 0.07), Vector3(x, 1.2 + 0.06 * (x + 0.9), -0.25), iron, true, 0.0, Basis(Vector3.BACK, 0.28))
		"stall":
			solid.append(Rect2(-0.95, 0.5, 1.9, 0.6))
			l.box(Vector3(1.9, 0.62, 0.55), Vector3(0, 0.31, 0.8), wood)
			l.box(Vector3(2.0, 0.05, 0.66), Vector3(0, 0.65, 0.8), rug)
			for i in 9:
				var tall := 0.16 + 0.2 * Dress.at_random(i, 2.0)
				var at := Vector3(-0.8 + 0.2 * i, 0.67, 0.72 + 0.16 * (i % 2))
				l.turned(Transform3D(Basis.IDENTITY, at), [[0.05, 0.0], [0.045, tall], [0.0, tall + 0.02]], 6, Dress.PAPER, true, 0.12)
				l.box(Vector3(0.012, 0.06, 0.012), at + Vector3(0, tall + 0.04, 0), Dress.INK, false)
		"lamp":
			d.stand(Vector3(0.75, 0, 0.0), 0.62)
			l.turned(Transform3D(Basis.IDENTITY, Vector3.ZERO), [[0.5, 0.0], [0.48, 0.1], [0.0, 0.1]], 8, Dress.shade(dg.theme.stone, 1.1))
		"books":
			for i in 4:
				for k in [9, 5, 7, 4][i]:
					var c: Color = [Color("#2C3557"), Dress.RED.darkened(0.35), Dress.PINE.darkened(0.2), Color("#74644C")][(i * 3 + k * 5) % 4]
					l.box(Vector3(0.42 - 0.03 * (k % 3), 0.085, 0.3), Vector3([-0.85, -1.05, 0.85, -0.62][i] + 0.03 * (k % 2), 0.045 + 0.088 * k, [-0.1, 0.4, 0.42, 0.55][i]), c, true, 0.0, Basis(Vector3.UP, 0.3 * ((k * 7 + i) % 3 - 1)))
		"tours":
			l.box(Vector3(0.05, 2.5, 0.05), Vector3(-0.6, 1.25, 0.05), wood)
			_sheet(l, Vector3(-0.6, 2.0, 0.05), Vector3.LEFT, [Vector2(0, 0), Vector2(0.8, 0.22), Vector2(0, 0.45)], Dress.RED)
		"stage":
			l.box(Vector3(2.5, 0.09, 1.5), Vector3(0, 0.045, 0.1), wood)
			for x: float in [-1.2, 1.2]:
				l.box(Vector3(0.08, 2.6, 0.08), Vector3(x, 1.3, -0.6), Dress.INK)
			l.box(Vector3(2.6, 0.1, 0.12), Vector3(0, 2.6, -0.6), Dress.INK)
			for i in 12:  # the curtain, drawn back a little to each side of the middle
				var x := -1.1 + 0.2 * i
				l.box(Vector3(0.19, 2.45, 0.1), Vector3(x, 1.33, -0.6 - 0.05 * (i % 2)), rug if i % 2 == 0 else Dress.RED.darkened(0.4), i % 3 == 0)
			for x: float in [-0.8, 0.0, 0.8]:
				l.turned(Transform3D(Basis.IDENTITY, Vector3(x, 0.09, 0.78)), [[0.09, 0.0], [0.11, 0.09], [0.0, 0.09]], 6, [Dress.INK, Dress.AMBER], true, 0.6)
	var words := str(data.get("board", ""))
	if words != "":
		var rows := words.count("\n") + 1
		var h := 0.2 + 0.24 * rows
		var long := 0
		for row: String in words.split("\n"):
			long = maxi(long, row.length())
		var wide := maxf(1.0, 0.24 + 0.145 * long)
		var p := Vector3(0.85 + 0.5 * wide, 1.1, 0.1)
		var hook := p.y + 0.5 * h + 0.12
		solid.append(Rect2(p.x - 0.1, 0.0, 0.2, 0.2))
		l.box(Vector3(0.07, hook + 0.53, 0.07), Vector3(p.x, 0.5 * hook + 0.26, p.z - 0.07), Dress.INK)
		l.box(Vector3(wide, h, 0.05), p, Dress.PAPER, true, 0.12)
		l.box(Vector3(0.4, 0.05, 0.05), Vector3(p.x - 0.16, hook + 0.51, p.z - 0.07), Dress.INK)
		d.lantern(Vector3(p.x - 0.32, hook, p.z - 0.07), 0.75, true, 0.18)
		var sign_ := Label3D.new()
		sign_.text = words
		sign_.font = Brush.font()
		sign_.font_size = 48
		sign_.pixel_size = 0.0042
		sign_.outline_size = 0
		sign_.modulate = Dress.INK
		sign_.line_spacing = -8.0
		sign_.double_sided = false
		sign_.position = p + Vector3(0, 0, 0.032)
		add_child(sign_)
	l.commit(self, dg.build._look_mats())
	dg.build.pool(id, to_global(Vector3(0.6, 1.2, 0.6)), 3.6)
	if _fig != null:  # on top of what it stands on
		_fig.position.y += {"lamp": 0.1, "stage": 0.09}.get(str(data.get("things", "")), 0.0)
	if data.get("wings", false) and _fig != null:
		_wings()
	for r: Rect2 in solid:
		var turned := Transform3D(Basis(Vector3.UP, rotation.y), position) * AABB(Vector3(r.position.x, 0, r.position.y), Vector3(r.size.x, 1, r.size.y))
		dg.plan.solids.append({"id": id, "rect": Rect2(turned.position.x, turned.position.z, turned.size.x, turned.size.z), "y": position.y, "h": 1.6, "on": true})


## Paper wings with an eye on each, and two feelers, on the figure itself (its front is -z).
func _wings() -> void:
	var on := Node3D.new()
	_fig.add_child(on)
	var l: RefCounted = dg.build._mesher()
	for s: float in [-1.0, 1.0]:
		var u := Vector3(s * 0.94, 0, 0.34)
		var top := [Vector2(0, 0), Vector2(0.35, 0.62), Vector2(0.98, 0.86), Vector2(1.12, 0.52), Vector2(0.8, 0.05)]
		var low := [Vector2(0, 0.02), Vector2(0.72, 0.03), Vector2(0.78, -0.42), Vector2(0.45, -0.66), Vector2(0.12, -0.4)]
		var eye := func(r: float) -> Array: return range(9).map(func(i): return Vector2(0.75, 0.48) + Vector2.from_angle(TAU * i / 9.0) * r)
		for shape: Array in [[top, Dress.PAPER, 0.006], [low, Dress.BRASS, 0.006], [eye.call(0.15), Dress.INK, 0.013], [eye.call(0.07), Dress.AMBER, 0.02]]:
			_sheet(l, Vector3(s * 0.08, 1.15, 0.26), Vector3(s * 0.94, 0, 0.34), shape[0], shape[1], float(shape[2]))
		l.limb([Vector3(s * 0.06, 1.95, -0.1), Vector3(s * 0.16, 2.2, -0.18), Vector3(s * 0.32, 2.34, -0.3)], [0.022, 0.018, 0.04], 5, Dress.INK)
	l.commit(on, dg.build._look_mats())


## A flat shape seen from both sides.
static func _sheet(l: RefCounted, at: Vector3, u: Vector3, pts: Array, c: Color, thick := 0.006) -> void:
	for f: float in [1.0, -1.0]:
		l.poly(at + (u * f).cross(Vector3.UP).normalized() * thick, u * f, Vector3.UP, pts.map(func(q): return Vector2(q.x * f, q.y)), c, 0.25)

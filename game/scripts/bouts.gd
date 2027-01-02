extends Node3D
## Old Sumi's ring (docs/BOUTS.md): a blind ink painter on the grass near Ballusbag, who paints the shadow of a boss the hero
## has beaten; the ink stands up and fights, for a fee. This puts up him and his ring, says who can be painted and at what
## rank, paints, and pays; world_hud_bouts.gd is his page and data/bouts.json every number and word. In the east's pack
## (tools/build.py EAST_FILES); overworld_duels.gd `_bouts` makes it when the hero comes near, as it does Harry.
##
## A painted boss is the real one's row (foes.json `quest`, by quest_foes.gd `make_def`) with the rank's multipliers on it,
## under its own name, so that its trick (boss_acts.gd) and its lines are its own. It is no part of any story: its encounter
## carries `bout` (the rank), which sends the win to `reward` here and past every quest, flag and first-time drop (run.gd
## `_apply_win`, duel.gd), and never a `spare_flag`.
##
## The save's `bouts`: rank (boss -> the highest rank beaten, 1 to 5), n (visits), said (the seals he has remarked on),
## seen and met (the hero has come by, and been told what he does), spar (code of the bonsai -> most leaves kept).
##
## The last bonsai (bonsai.gd) is his tree: what a beaten boss leaves on it is asked here (`grown`), and `spar` stands up a
## plain swordsman of ink who has only the tells of a code, or of the whole tree. What it remembers and pays: bonsai_grow.gd.

const Kit := preload("res://scripts/overworld_kit.gd")
const Look := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")
const Toff := preload("res://scripts/toff_kit.gd")
const Loot := preload("res://scripts/loot.gd")
const QuestFoes := preload("res://scripts/quest_foes.gd")
const Bonsai := preload("res://scripts/bonsai.gd")
const Grow := preload("res://scripts/bonsai_grow.gd")
const SPOT := Vector2(54.0, 22.0)  # the middle of the ring
const SIDE := PI * 0.5  # which side of it he sits on, as a turn from +z: the east, his face to the town
const RING := 6.4
const AT := 8.3  # how far out he sits
const NEAR := 66.0
const FAR := 82.0
const RANKS := 5
const MOST := [110.0, 0.12]  # the most health a painting has: so much a level of the hero's, and this share more each rank
const RISE := 0.9  # seconds in which the ink stands up
const DRY := 17.0  # metres from the ring at which the painting dries
const GRADE := Vector3(0.17, 0.18, 0.26)  # what is left of a figure's own colours in ink
const DARK := Color("#4A3226")
const WOOD := Color("#8A6440")

var ow: Overworld
var bot: RefCounted
var _here: Node3D
var _corner: Node3D
var _pot: Node3D  # the tree on its stool
var _ent := {}
var _look_t := 0.0
var _asked := false
var _bound := false  # his eyes, once his head has come
## The painting on the grass: {ent, id, rank, t, up (seconds since the figure was dressed, -1 before), paid, pool, accent}.
var _wet := {}
var _twins := {}
static var _doing := {}  # what `reward` was asked for last, for the robot


func _init(world: Overworld) -> void:
	ow = world
	name = "Bouts"
	ow.add_child(self)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bouts-bot="):
			bot = (load("res://scripts/bouts_bot.gd") as GDScript).new(self, a.trim_prefix("--bouts-bot="))


static func book() -> Dictionary:
	if not Run.data.get("bouts") is Dictionary:
		Run.data["bouts"] = {}
	return Run.data.bouts


static func rows() -> Array:
	return Content.list("bouts", "bosses")


static func row(id: String) -> Dictionary:
	for r: Dictionary in rows():
		if r.id == id:
			return r
	return {}


static func rank_row(rank: int) -> Dictionary:
	return Content.list("bouts", "ranks")[clampi(rank, 1, RANKS) - 1]


## The highest rank beaten of a boss, 0 for none.
static func reached(id: String) -> int:
	var won: Variant = book().get("rank")
	return clampi(int(won.get(id, 0)), 0, RANKS) if won is Dictionary else 0


## Every rank ever beaten is a seal.
static func seals() -> int:
	var n := 0
	for r: Dictionary in rows():
		n += reached(r.id)
	return n


## What Sumi calls a hero with so many seals: a row of `seals`, or {}.
static func standing() -> Dictionary:
	var out := {}
	for r: Dictionary in Content.list("bouts", "seals"):
		if seals() >= int(r.n):
			out = r
	return out


## Has the hero had this one down? By the loot it gave, the tally, or, in a save older than both, the quest that asked for it.
static func beaten(id: String) -> bool:
	if (Run.data.looted as Array).has(id) or int((Run.data.tally.get("foe", {}) as Dictionary).get(id, 0)) > 0:
		return true
	var asks: Array = (QuestFoes.rows().get(id, {}) as Dictionary).get("when", [])
	return not asks.is_empty() and asks.all(func(c: String) -> bool: return Quests.cond(c.replace("active:", "quest:")))


## Is this boss's leaf on the tree? However the fight ended: a boss spared was beaten too. A guardian of the tower by its
## spoils, the tally, or a stair past it.
static func grown(id: String) -> bool:
	return beaten(id) or id.begins_with("guardian") and (int(Run.data.best_floor) > id.to_int() or int(Run.data.loop) > 0)


## The letters of the leaves that are on the tree.
static func own() -> Array:
	return Bonsai.leaves().filter(func(l: Dictionary) -> bool: return grown(l.id)).map(func(l: Dictionary) -> String: return l.letter)


## Why these leaves make no spar yet, "" when they do.
static func no_spar(picked: Array) -> String:
	if Bonsai.code(picked) == "":
		return "Three different leaves."
	if Bonsai.code(picked) != Grow.daily(Grow.today()) and not picked.any(func(l: String) -> bool: return own().has(l)):
		return "One of them has to be off your own tree."
	return ""


## Why the whole tree is not asked yet, "" when it is.
static func no_tree() -> String:
	var n := Grow.gold(book()).size()
	return "" if n >= Grow.NEED else str(Grow.words().need) % [Grow.NEED, n]


## Stands the swordsman up for a code, "moon" or "tree". "" when the brush is down, else why not.
func spar(code: String) -> String:
	var no := no_tree() if code == "tree" else no_spar(Bonsai.read(code))
	if code == "moon":
		no = "" if not own().is_empty() else "Earn a boss leaf first. A spared boss counts."
	if no != "":
		return no
	if not _wet.is_empty() or ow.duel != null or _here == null:
		return str(Content.file("bouts").busy)
	ow.hud._close()
	_paint("bonsai", 0, 0, code)
	return ""


static func called(id: String) -> String:
	return "Jamsheed" if id == "jamsheed_last" else str(QuestFoes.rows()[id].name)


static func door(id: String, rank: int) -> int:
	var r := row(id)
	return int(r.at) + int(r.step) * (rank - 1)


static func fee(id: String, rank: int) -> int:
	return roundi(float(row(id).fee) * float(rank_row(rank).fee) / 5.0) * 5


## Why he will not paint it, "" when he will.
static func refusal(id: String, rank: int) -> String:
	if not beaten(id):
		return "He paints only what you have had down."
	if rank > reached(id) + 1:
		return "Beat %s first." % rank_row(rank - 1).name
	var sk := str(row(id).skill)
	if Run.skill(sk) < door(id, rank):
		return "He asks for %s %d. You have %d." % [Craft.SKILLS[sk].name, door(id, rank), Run.skill(sk)]
	if int(Run.data.gold) < fee(id, rank):
		return "Needs %d more garlic." % (fee(id, rank) - int(Run.data.gold))
	return ""


static func make_def(id: String, rank: int) -> EnemyDef:
	var d := QuestFoes.make_def(id)
	var r := row(id)
	var k := rank_row(rank)
	d.max_hp = minf(d.max_hp * float(r.hp) * float(k.hp), float(MOST[0]) * maxi(Run.combat_level(), 20) * (1.0 + float(MOST[1]) * (rank - 1)))
	EnemyDef._scale_damage(d, float(r.dmg) * float(k.dmg))
	return d


## Pays and paints. "" when the brush is down on the grass, else why not.
func fight(id: String, rank: int) -> String:
	var no := refusal(id, rank)
	if no != "":
		return no
	if not _wet.is_empty() or ow.duel != null or _here == null:
		return str(Content.file("bouts").busy)
	var cost := fee(id, rank)
	Run.data.gold -= cost
	Run.save()
	Sfx.ui("coin")
	ow.hud._close()
	_paint(id, rank, cost)
	return ""


# ---------------------------------------------------------------- the prize

## A painted boss is down (run.gd `_apply_win`): the boss's own table without its first-time drops, and Sumi's prizes on top.
## Ink carries no garlic: the fee is what a bout costs. No quest, flag, hunt or region hears of it.
static func reward(bonus: int, ground: bool) -> Dictionary:
	var enc: Dictionary = Run.encounter
	var id: String = enc.wild
	var rank := int(enc.bout)
	enc["as"] = "bout_" + id  # the kill is tallied; the best time and the clean win are the painting's own
	var out := {"gold": bonus, "cleared": false, "kind": "wild", "drops": [], "ground": []}
	var k := rank_row(rank)
	var first := rank > reached(id)
	var level := Loot.level_of(id) + int(k.level)
	var got: Array = Loot.roll(id, false).drops
	for i in int(k.arms):
		got.append_array(Loot.roll_arms("boss", level))
	got.append_array(Loot.roll_wear("boss", level))
	var stones := int(k.stones)
	var own := [Loot.roll_theme("sumi", float(k.sumi))]
	if first:
		var f: Dictionary = k.first
		stones += int(f.get("stones", 0))
		for m: String in f.get("mats", {}):
			Loot._add(got, m, int(f.mats[m]), "rare")
		if f.has("sumi"):
			own.append(Loot.roll_theme("sumi", 1.0))
			if (own[-1] as Dictionary).is_empty():  # nothing of his to give: a vial for it
				Loot._add(got, "cinder_vial", 1, "rare")
		var won: Dictionary = book().get_or_add("rank", {})
		won[id] = rank
	for d: Dictionary in own:
		if not d.is_empty():
			got.append(d)
	Run.add_whetstones(stones)
	out.drops.append("Whetstone" if stones == 1 else "Whetstone x%d" % stones)
	for d: Dictionary in got:
		out.drops.append(Loot.label(d))
		if ground:
			out.ground.append(d)
		else:
			Loot.grant(d)
	Run.data.gold += int(out.gold)
	Run.data.kills += 1
	Run.save()
	_doing = {"id": id, "rank": rank, "first": first, "drops": out.drops}
	return out


## What a rank can pay, for his page.
static func prizes(id: String, rank: int) -> Array:
	var k := rank_row(rank)
	var out := ["Its own spoils, %s, %s" % ["%d forged weapons" % int(k.arms) if int(k.arms) > 1 else "a forged weapon", "%d whetstones" % int(k.stones) if int(k.stones) > 1 else "a whetstone"]]
	if not Items.gear_of("sumi").is_empty():
		out[0] += ", and %d in 100 for a piece of his own" % roundi(float(k.sumi) * 100)
	if rank > reached(id):
		var f: Dictionary = k.first
		var extra: Array = []
		if f.has("sumi"):
			extra.append("a piece of Sumi's own" if not Items.gear_of("sumi").is_empty() else Loot.name_of("cinder_vial"))
		for m: String in f.get("mats", {}):
			extra.append(Loot.label({"id": m, "n": int(f.mats[m])}))
		if f.has("stones"):
			extra.append("%d whetstone%s" % [int(f.stones), "" if int(f.stones) == 1 else "s"])
		out.append("First time: %s, and a seal" % ", ".join(extra))
	return out


# ---------------------------------------------------------------- the ink stands up

## Where it stands: five metres from the hero, turned off the line to Sumi, so that the fight's camera looks past his corner.
func _mark() -> Vector3:
	var hero := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var to := SPOT - hero
	if to.length() < 0.5:
		to = -_out()
	var best := Vector2.INF
	for turn: float in [1.15, -1.15]:
		var p := hero + to.normalized().rotated(turn) * 5.0
		if best == Vector2.INF or p.distance_to(SPOT) < best.distance_to(SPOT) - 0.1:
			best = p
	return Vector3(best.x, Land.walk_height(best.x, best.y), best.y)


static func _out() -> Vector2:
	return Vector2(sin(SIDE), cos(SIDE))


func _paint(id: String, rank: int, paid: int, code := "") -> void:
	var pos := _mark()
	var def := make_def(id, rank) if code == "" else Bonsai.make_def()
	if code in ["moon", "tree"]:
		def.display_name = "Cut the Moon" if code == "moon" else "The Whole Tree"
	var fg: Array = QuestFoes.figure(id) if code == "" else ["hatless", def.look]
	var v := FighterVisual.add_foe(self, fg[0], fg[1])
	v.set_meta(&"boss", true)
	v.position = pos
	var to := ow.hero_pos - pos
	v.rotation.y = atan2(-to.x, -to.z)
	v.visible = false
	var tint: Color = (fg[1] as Dictionary).get("accent", Toff.RED)
	# A dark accent would not show as an edge: it is lifted.
	if tint.get_luminance() < 0.25:
		tint = tint.lightened(0.35)
	var e := {"id": "bout", "type": "bout", "pos": pos, "home": pos, "label": called(id) if code == "" else def.display_name, "height": 2.2 * float((fg[1] as Dictionary).get("scale", 1.0)), "node": v, "biome": "",
		"bout": {"node": v, "def": def, "enc": {"id": "bout", "wild": id, "bout": rank}}}
	if code != "":
		e.bout.enc["spar"] = code
		if code == "tree":
			e.bout.enc["order"] = Grow.whole(own(), Grow.today())
	_wet = {"code": code, "day": Grow.today(), "ms": Time.get_ticks_msec(), "ent": e, "id": id, "rank": rank, "t": 0.0, "up": -1.0, "paid": paid, "accent": tint, "pool": _pool(pos, tint), "began": false, "said": false}
	if code == "":
		Run.captions.append(str(Content.list("bouts", "paint").pick_random()))
	if bot != null:
		bot.painted()


## A splash on the grass under it: a dark blot, drops flung round it, a thin edge of the boss's colour.
func _pool(at: Vector3, tint: Color) -> Node3D:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	for k: Array in [[1.06, tint.darkened(0.15), 0.035], [1.0, Toff.INK, 0.05]]:
		var o := Toff._new()
		var r := RandomNumberGenerator.new()
		r.seed = 9
		var rim: Array = []
		for i in 30:
			var a := TAU * i / 30.0
			var out := 1.25 + 0.16 * sin(a * 3.0) + r.randf_range(-0.12, 0.12) + (r.randf_range(0.3, 0.75) if i % 5 == 2 else 0.0)
			rim.append(_on(at, Vector2.from_angle(a) * out * float(k[0]), float(k[2])))
		for i in 30:
			Toff._tri(o, Vector3(0, float(k[2]) + 0.01, 0), rim[i], rim[(i + 1) % 30], Vector3.UP, k[1], Vector3.DOWN)
		for i in 9:
			var c := Vector2.from_angle(r.randf() * TAU) * r.randf_range(1.7, 2.7)
			_dot(o, at, c, r.randf_range(0.05, 0.17) * float(k[0]) + (0.02 if k[0] > 1.0 else 0.0), k[1], float(k[2]))
		Toff._commit({"root": n}, o, _flat(), false)
	n.scale = Vector3(0.02, 1, 0.02)
	return n


## Flat paint on the ground: no light on it and no shadow.
static func _flat() -> StandardMaterial3D:
	return Mats.std({"albedo_color": Color.WHITE, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true, "roughness": 1.0, "cull_mode": BaseMaterial3D.CULL_DISABLED, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}, "bouts|flat")


## A point `p` metres off `from`, `up` above the ground there, in `from`'s own frame.
static func _on(from: Vector3, p: Vector2, up: float) -> Vector3:
	return Vector3(p.x, Land.walk_height(from.x + p.x, from.z + p.y) - from.y + up, p.y)


static func _dot(o: Array, from: Vector3, c: Vector2, r: float, col: Color, up: float) -> void:
	for i in 8:
		var a := Vector2.from_angle(TAU * i / 8.0) * r * Vector2(1.3, 1.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 8.0) * r * Vector2(1.3, 1.0)
		Toff._tri(o, _on(from, c, up), _on(from, c + a, up), _on(from, c + b, up), Vector3.UP, col, Vector3.DOWN)


## The figure's clothes are painted over as they arrive: its own colours sunk in ink, and the line round it in its accent.
func _ink(root: Node, tint: Color) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.has_meta(&"sumi") and m.get_meta(&"sumi") == m.mesh.get_instance_id():
			continue
		var line := m.name == &"MJInk"
		if line or m.material_override != null:
			var t := _twin(m.material_override, tint, line)
			if t == null:
				continue
			m.material_override = t
		else:
			for si in m.mesh.get_surface_count():
				var t := _twin(m.get_active_material(si), tint, false)
				if t != null:
					m.set_surface_override_material(si, t)
		if m.material_overlay != null:
			var over := _twin(m.material_overlay, tint, true)
			if over != null:
				m.material_overlay = over
		m.set_meta(&"sumi", m.mesh.get_instance_id())


## A material in ink: a copy, kept, so that nobody else who wears it is painted. Null for one to leave as it is.
func _twin(m: Material, tint: Color, line: bool) -> Material:
	if m == null:
		return null
	if m.has_meta(&"sumi_twin"):
		return m
	var key := "%d|%s" % [m.get_instance_id(), line]
	if _twins.has(key):
		return _twins[key]
	var out: Material = null
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		if line and sh in [Mats.shader("fighull"), Mats.shader("celhull")]:
			out = Mats.copy(m)
			(out as ShaderMaterial).set_shader_parameter("ink", tint)
			(out as ShaderMaterial).set_shader_parameter("width", 0.036)
		elif sh == Mats.shader("mjcel") and float(_or((m as ShaderMaterial).get_shader_parameter("glow"), 0.0)) <= 0.0:
			out = Mats.copy(m)
			(out as ShaderMaterial).set_shader_parameter("grade", GRADE)
			var next := _twin(m.next_pass, tint, true) if m.next_pass != null else null
			if next != null:
				out.next_pass = next
		elif sh == Mats.shader("cinder"):
			# The phone's figure owns its materials, and its tells and flashes write to them by name: painted where they are.
			# Everything but cloth, metal and skin is grey there already.
			var c := m as ShaderMaterial
			for k: StringName in [&"cloth", &"metal", &"skin_c"]:
				var was: Color = _or(c.get_shader_parameter(k), Color(0.3, 0.3, 0.3))
				c.set_shader_parameter(k, Color(was.r * GRADE.x, was.g * GRADE.y, was.b * GRADE.z))
			c.set_shader_parameter(&"rim_c", tint)
			c.set_shader_parameter(&"fire", tint)
			var hull := _twin(c.next_pass, tint, true)
			if hull != null:
				c.next_pass = hull
			c.set_meta(&"sumi_twin", true)
			return c
	elif m is StandardMaterial3D and (m as StandardMaterial3D).shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
		out = Mats.copy(m)
		var c := (m as StandardMaterial3D).albedo_color
		(out as StandardMaterial3D).albedo_color = Color(c.r * GRADE.x, c.g * GRADE.y, c.b * GRADE.z, c.a)
		var e := (m as StandardMaterial3D).emission
		(out as StandardMaterial3D).emission = Color(e.r * GRADE.x, e.g * GRADE.y, e.b * GRADE.z)
	if out != null:
		out.set_meta(&"sumi_twin", true)
		_twins[key] = out
	return out


static func _or(v: Variant, other: Variant) -> Variant:
	return other if v == null else v


## Is the figure in its own clothes? They come over the wire the first time; after a few seconds it stands up regardless.
static func _dressed(v: Node) -> bool:
	var fig: Variant = v.get("_mj")
	return fig == null or not is_instance_valid(fig) or fig.get("_taken") == true


func _wetting(delta: float) -> void:
	var v: Variant = _wet.ent.node
	if ow.duel != null:
		if is_instance_valid(v):
			_ink(v, _wet.accent)
		if not _wet.said and _wet.began and ow.duel.started and ow.duel.hud != null:
			_wet.said = true
			_wet.reward = ow.duel.reward
			if _wet.code != "":
				return
			ow.duel.reward.lost_line = str(Content.list("bouts", "lost").pick_random())
			ow.duel.hud.float_text(str(rank_row(_wet.rank).name).to_upper(), ow.duel.enemy.get_clash_point() + Vector3(0, 0.9, 0), _wet.accent, true)
		return
	if _wet.began:
		_after()
		return
	_wet.t += delta
	(_wet.pool as Node3D).scale = Vector3(1, 1, 1) * Vector3(clampf(_wet.t / 0.8, 0.02, 1.0), 1.0, clampf(_wet.t / 0.8, 0.02, 1.0))
	# The hero turns to look, unless they are walking, with the camera a little to one side of them.
	if ow.stick == Vector2.ZERO and ow.hud.screen == "" and _wet.up < RISE:
		var to: Vector3 = _wet.ent.pos - ow.hero_pos
		var yaw := atan2(-to.x, -to.z)
		ow.cam_yaw = lerp_angle(ow.cam_yaw, yaw + 0.3, clampf(delta * 5.0, 0.0, 1.0))
		ow.hero_yaw = lerp_angle(ow.hero_yaw, yaw, clampf(delta * 7.0, 0.0, 1.0))
	if _wet.up < 0.0:
		_ink(v, _wet.accent)
		if _wet.t < 0.7 or not _dressed(v) and Time.get_ticks_msec() - int(_wet.ms) < 9000:
			return
		_wet.up = 0.0
		v.visible = true
		v.play(&"taunt")
		Sfx.ui("ui_open")
	_ink(v, _wet.accent)
	_wet.up += delta
	var k := clampf(_wet.up / RISE, 0.0, 1.0)
	# It comes up out of the blot tall and thin, then settles.
	var tall := (1.0 - pow(1.0 - k, 3.0)) * (1.0 + 0.16 * sin(k * PI))
	v.scale = Vector3(lerpf(0.5, 1.0, k), maxf(tall, 0.02), lerpf(0.5, 1.0, k))
	if k < 1.0 or ow.hud.screen != "":
		return
	v.scale = Vector3.ONE
	if Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(SPOT) > DRY:
		Run.data.gold += int(_wet.paid)
		Run.captions.append(str(Content.file("bouts").away))
		Run.save()
		_wipe()
		return
	if ow.mover._air:
		return
	_wet.began = true
	ow.duels._start_duel(_wet.ent)


## The fight is over, one way or the other: what he says, and the ink runs off the grass.
func _after() -> void:
	if _wet.code != "":
		var got: Dictionary = (_wet.get("reward", {}) as Dictionary).get("spar", {})
		if _wet.code == "moon":
			if not got.is_empty():
				Run.captions.append("Cut the Moon   /   %d of %d clean reads. The shoulder never lies." % [got.kept, got.of])
		elif not got.is_empty():
			Run.captions.append_array(Grow.finish(book(), got, _wet.day, own()))
			Run.save()
			if _corner != null:
				_bonsai()
		if bot != null:
			bot.sparred(got)
		_wipe()
		return
	var won: bool = _wet.ent.node == null  # overworld_duels.gd takes away a foe that fell
	if won:
		var id: String = _wet.id
		var says := [Content.list("bouts", "won").pick_random()]
		if _doing.get("first", false) and _doing.get("id", "") == id:
			says = [str(Content.file("bouts").next) % rank_row(reached(id) + 1).name if reached(id) < RANKS else str(Content.file("bouts").whole)]
		var is_: Dictionary = standing()
		if not is_.is_empty() and int(is_.n) > int(book().get("said", 0)):
			book()["said"] = int(is_.n)
			says.append(is_.line)
		Run.captions.append_array(says)
		Run.save()
	if bot != null:
		bot.fought(won)
	_wipe()


func _wipe() -> void:
	var v: Variant = _wet.ent.node
	if v != null and is_instance_valid(v):
		v.queue_free()
	(_wet.pool as Node).queue_free()
	_wet = {}
	_twins = {}


# ---------------------------------------------------------------- him and his ring

func _process(delta: float) -> void:
	if not _wet.is_empty():
		_wetting(delta)
	if ow.duel != null or ow.war != null or not ow.started:
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.5
		_stand()
		if bot != null:
			bot.tick()
	if _asked and ow.hud.screen == "":
		_asked = false
		open_page()


func _stand() -> void:
	var off := Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(SPOT)
	if _here != null and off > FAR and _wet.is_empty():
		_here.queue_free()
		_here = null
		ow.halls.erase(_ent)
		ow._collect_ents()
	elif _here == null and off < NEAR and _room():
		_build()
	if _here == null:
		return
	if not _bound:
		_bind()
	# What of his stops a body: put in the chunks as they are made.
	for k: Vector2i in ow._chunks:
		var ch: Dictionary = ow._chunks[k]
		if ch.has("bouts"):
			continue
		ch.bouts = true
		var box := Rect2(ch.origin, Vector2(Land.CHUNK, Land.CHUNK))
		for s: Vector3 in _stops():
			if box.has_point(Vector2(s.x, s.y)):
				ch.obstacles.append(s)
	if off < 24.0 and not book().has("seen"):
		book()["seen"] = 1
		Run.captions.append(str(Content.file("bouts").seen))


## His corner's own frame: x along the ring's edge, z away from it, the middle where he stands.
static func _place(x: float, z: float) -> Vector2:
	var out := _out()
	return SPOT + out * (AT + z) + Vector2(out.y, -out.x) * x


static func _stops() -> Array:
	var out: Array = []
	for q: Array in [[0.0, 0.0, 0.45], [-1.45, 0.25, 0.6], [1.45, 0.1, 0.6], [-2.9, 1.9, 0.2], [2.9, 1.9, 0.2], [-2.35, 0.35, 0.35]]:
		var p := _place(q[0], q[1])
		out.append(Vector3(p.x, p.y, q[2]))
	for p in _lamps():
		out.append(Vector3(p.x, p.y, 0.2))
	return out


static func _lamps() -> Array:
	return [0.9, 2.3, PI + 0.84, TAU - 0.9].map(func(a: float) -> Vector2: return SPOT + _out().rotated(a) * (RING + 1.0))


## Not where the player's camp or homestead stands (survey.gd `_stands`).
func _room() -> bool:
	for p: Vector2 in [SPOT, _place(0, 0)]:
		if ow.clan != null and ow.clan.home(Vector3(p.x, 0, p.y)) or ow.build != null and not (ow.build.solids_near(p.x, p.y) as Array).is_empty():
			return false
	return true


func _build() -> void:
	_bound = false
	_here = Node3D.new()
	_here.position = Vector3(SPOT.x, Land.walk_height(SPOT.x, SPOT.y), SPOT.y)
	add_child(_here)
	_ring()
	_corner = Node3D.new()
	var c := _place(0, 0)
	_corner.position = Vector3(c.x, Land.walk_height(c.x, c.y), c.y) - _here.position
	_corner.rotation.y = SIDE
	_here.add_child(_corner)
	var man := FighterVisual.add_foe(_corner, "npc_sumi", {"style": "duelist", "scale": 0.94, "body": Color("#22242E"), "accent": Color("#EFE7D2"), "over": {"plume": false, "half_cape": false, "cape": 0.4}})
	man.rotation.y = 0.0  # a figure looks down -z: into the ring
	_things()
	_ent = {"id": "sumi", "type": "npc", "pos": _here.position + _corner.position, "label": "Old Sumi, ink painter", "height": 2.4, "node": man, "verb": "REMATCH", "use": _greet}
	ow.halls.append(_ent)
	ow._collect_ents()


## A strip of cloth over his eyes, on his head's own bone (mj_figure.gd): it is put there when his head has arrived.
func _bind() -> void:
	var fig: Variant = _ent.node.get("_mj")
	if fig == null or fig.get("_taken") != true or not fig.get("_msk") is Skeleton3D:
		return
	_bound = true
	var sk: Skeleton3D = fig.get("_msk")
	var bone := sk.find_bone("head")
	if bone < 0:
		return
	var at := BoneAttachment3D.new()
	at.bone_name = "head"
	sk.add_child(at)
	var cloth := Node3D.new()
	cloth.transform = sk.get_bone_global_rest(bone).affine_inverse()
	at.add_child(cloth)
	var o := Toff._new()
	Toff._lathe(o, Vector3(0, 1.672, 0), [[0.119, 0.0], [0.126, 0.006], [0.126, 0.072], [0.119, 0.078]], 18, [Toff.INK, Toff.PAPER, Toff.INK], 1.05)
	for s: float in [-1.0, 1.0]:
		Toff._bar(o, Vector3(0, 1.71, -0.13), Vector3(0.09 * s, 1.55 + 0.03 * s, -0.19), 0.035, Toff.PAPER)
	Toff._commit({"root": cloth}, o, Kit.baked_mat(), false)


## One pull of a brush as wide as a man, all the way round and not quite back to where it began.
func _ring() -> void:
	var o := Toff._new()
	var from := _here.position
	var r := RandomNumberGenerator.new()
	r.seed = 44
	var n := 96
	var start := _out().angle() + 0.35
	for hair in 5:
		var off := (hair - 2) * 0.115
		var last: int = n - int([9, 2, 0, 4, 13][hair])
		var a0 := Vector2.ZERO
		var a1 := Vector2.ZERO
		for i in range(int([3, 0, 1, 0, 5][hair]), last + 1):
			var t := float(i) / n
			var dry := smoothstep(0.55, 1.0, t)  # the brush runs out: the hairs part
			var d := Vector2.from_angle(start + t * (TAU - 0.22))
			var w := 0.066 * (1.0 - dry * 0.62) + 0.012 * sin(t * 40.0 + hair) + 0.03 * smoothstep(0.08, 0.0, t)
			var mid := RING + off * (1.0 + dry * 0.5) + 0.14 * sin(t * TAU * 2.0) + r.randf_range(-0.012, 0.012)
			var b0 := d * (mid - w)
			var b1 := d * (mid + w)
			if a0 != Vector2.ZERO:
				Toff._quad(o, _on(from, a0, 0.045), _on(from, a1, 0.045), _on(from, b1, 0.045), _on(from, b0, 0.045), Vector3.UP, Toff.INK, Vector3.DOWN)
			a0 = b0
			a1 = b1
	for i in 16:
		var c := Vector2.from_angle(r.randf() * TAU) * (RING + r.randf_range(-1.3, 0.9))
		_dot(o, from, c, r.randf_range(0.04, 0.13), Toff.INK, 0.045)
	Toff._commit({"root": _here}, o, _flat(), false)


func _things() -> void:
	var o := Toff._new()
	# The easel, its sheet turned half to the ring, and the picture on it.
	var e := Transform3D(Basis(Vector3.UP, 0.5), Vector3(-1.45, 0, 0.25))
	for s: float in [-0.42, 0.42]:
		Toff._bar(o, e * Vector3(s, 0, 0), e * Vector3(s * 0.45, 1.95, 0.2), 0.07, WOOD)
	Toff._bar(o, e * Vector3(0, 0, 0.75), e * Vector3(0, 1.8, 0.2), 0.07, WOOD)
	Toff._bar(o, e * Vector3(-0.55, 0.62, 0.02), e * Vector3(0.55, 0.62, 0.02), 0.08, DARK)
	var sheet := e * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.68, 0.0))
	Toff._block(o, sheet, 0.98, 1.16, 0.04, Toff.PAPER)
	_brushed(o, sheet, -0.03, 0.5, 0.0)
	# A low table: the ink stone, a pot of brushes, sheets rolled up, a cup.
	var t := Vector3(1.45, 0, 0.1)
	Toff._box(o, t + Vector3(0, 0.42, 0), Vector3(1.25, 0.08, 0.66), WOOD, -0.25, WOOD.lightened(0.12))
	for q: Vector2 in [Vector2(-0.5, -0.2), Vector2(0.5, -0.2), Vector2(-0.5, 0.2), Vector2(0.5, 0.2)]:
		var p := t + Vector3(q.x, 0, q.y).rotated(Vector3.UP, -0.25)
		Toff._box(o, p, Vector3(0.08, 0.42, 0.08), DARK, -0.25)
	Toff._box(o, t + Vector3(-0.32, 0.5, 0.02), Vector3(0.3, 0.07, 0.22), Toff.INK, -0.1, Color("#1B2030"))
	Toff._lathe(o, t + Vector3(0.1, 0.5, 0.08), [[0.0, 0.0], [0.09, 0.0], [0.11, 0.2], [0.08, 0.2], [0.0, 0.05]], 8, [Toff.INDIGO, Toff.TILE, Toff.INK])
	for i in 4:
		var a := i * 1.6
		var tip := t + Vector3(0.1 + cos(a) * 0.13, 0.98 + 0.05 * (i % 2), 0.08 + sin(a) * 0.1)
		Toff._bar(o, t + Vector3(0.1, 0.55, 0.08), tip, 0.028, Color("#B98A54"))
		Toff._lathe(o, tip, [[0.02, 0.0], [0.045, 0.05], [0.0, 0.17]], 6, [Toff.INK])
	for i in 3:
		Toff._bar(o, t + Vector3(0.28, 0.55 + (0.1 if i == 2 else 0.0), -0.1 + i * 0.11 - (0.16 if i == 2 else 0.0)), t + Vector3(0.62, 0.55 + (0.1 if i == 2 else 0.0), 0.0 + i * 0.11 - (0.16 if i == 2 else 0.0)), 0.1, Toff.PAPER)
	# The brush the ring was made with: as long as he is, leaning by the table, its hair in a bucket.
	Toff._lathe(o, Vector3(2.35, 0, 0.55), [[0.0, 0.0], [0.24, 0.0], [0.3, 0.42], [0.26, 0.42], [0.0, 0.32]], 10, [DARK, WOOD, DARK, Toff.INK])
	Toff._bar(o, Vector3(2.35, 0.42, 0.55), Vector3(2.75, 2.35, 1.0), 0.09, Color("#B98A54"))
	Toff._lathe(o, Vector3(2.35, 0.26, 0.55), [[0.05, 0.0], [0.16, 0.12], [0.09, 0.36]], 8, [Toff.INK])
	_bonsai()
	# Behind him, a line between two posts with pictures hung to dry.
	for s: float in [-2.9, 2.9]:
		Toff._box(o, Vector3(s, -0.2, 1.9), Vector3(0.12, 2.75, 0.12), DARK)
		Toff._box(o, Vector3(s, 2.5, 1.9), Vector3(0.2, 0.08, 0.2), Toff.BRASS)
	Toff._bar(o, Vector3(-2.9, 2.42, 1.9), Vector3(2.9, 2.42, 1.9), 0.05, Toff.RED)
	for i in 5:
		var x := -2.1 + i * 1.05
		var h: float = [1.35, 1.5, 1.2, 1.5, 1.35][i]
		var sf := Transform3D(Basis(Vector3.RIGHT, 0.03 * (i % 3 - 1)), Vector3(x, 2.36 - h, 1.88))
		Toff._block(o, sf, 0.74, h, 0.025, Toff.PAPER if i % 2 == 0 else Toff.PAPER.darkened(0.06))
		for y: float in [0.0, h]:
			Toff._bar(o, sf * Vector3(-0.42, y, 0), sf * Vector3(0.42, y, 0), 0.055, DARK)
		if i != 2:
			_brushed(o, sf, -0.02, h * 0.5, float(i))
	Toff._commit({"root": _corner}, o, Kit.baked_mat(), true)
	# Lanterns of paper on posts round the ring, and the lights in them.
	var posts := Toff._new()
	var lit := Toff._new()
	for i in _lamps().size():
		var p: Vector2 = _lamps()[i]
		var at := _on(_here.position, p - SPOT, 0.0)
		Toff._box(posts, at - Vector3(0, 0.3, 0), Vector3(0.1, 2.1, 0.1), DARK)
		Toff._bar(posts, at + Vector3(-0.3, 1.75, 0), at + Vector3(0.3, 1.75, 0), 0.07, DARK)
		Toff._lathe(posts, at + Vector3(0.24, 1.12, 0), [[0.0, 0.0], [0.11, 0.0], [0.11, 0.06], [0.0, 0.06]], 8, [Toff.INK])
		Toff._lathe(posts, at + Vector3(0.24, 1.58, 0), [[0.0, 0.0], [0.11, 0.0], [0.09, 0.07], [0.0, 0.08]], 8, [Toff.INK])
		Toff._lathe(lit, at + Vector3(0.24, 1.17, 0), [[0.1, 0.0], [0.19, 0.1], [0.21, 0.21], [0.19, 0.32], [0.1, 0.42]], 10, [Color("#FFD79A")])
	Toff._commit({"root": _here}, posts, Kit.baked_mat(), true)
	Toff._commit({"root": _here}, lit, Kit.mat("sumi_lamp", Color("#FFC878"), 0.6, 1.5), false)
	_words("LIKENESSES\nTAKEN.\nTHEY\nHIT BACK", Vector3(0.0, 1.76, 1.86), 0.0028)


## The last bonsai on its stool: a bough for every boss there is, in leaf where one has been beaten, in gold where the leaf
## is, and in a gold pot for whoever has kept the whole tree. Put up again after a spar.
func _bonsai() -> void:
	if is_instance_valid(_pot):
		_pot.queue_free()
	_pot = Node3D.new()
	_corner.add_child(_pot)
	var o := Toff._new()
	var at := Vector3(-2.35, 0, 0.35)
	var gilt := Grow.gold(book())
	Toff._box(o, at + Vector3(0, 0.5, 0), Vector3(0.62, 0.06, 0.46), WOOD)
	for i in 4:
		Toff._box(o, at + Vector3(0.24 - 0.48 * (i % 2), 0, 0.16 - 0.32 * (i / 2)), Vector3(0.06, 0.5, 0.06), DARK)
	Toff._lathe(o, at + Vector3(0, 0.56, 0), [[0.0, 0.0], [0.17, 0.0], [0.25, 0.14], [0.21, 0.14], [0.0, 0.1]], 10, [DARK, Toff.BRASS if book().has("leaf") else Toff.TILE, DARK])
	var trunk := [Vector3(0, 0.66, 0), Vector3(0.1, 0.86, 0.02), Vector3(-0.05, 1.05, 0.0), Vector3(0.06, 1.26, -0.02), Vector3(0.02, 1.42, 0)]
	for i in 4:
		Toff._bar(o, at + trunk[i], at + trunk[i + 1], 0.1 - i * 0.018, DARK)
	var all := Bonsai.leaves()
	for i in all.size():
		var up := float(i) / (all.size() - 1)
		var from: Vector3 = (trunk[1] as Vector3).lerp(trunk[2], up * 2.0) if up < 0.5 else (trunk[2] as Vector3).lerp(trunk[4], up * 2.0 - 1.0)
		var tip := from + Vector3(cos(i * 2.4), 0.12, sin(i * 2.4)) * lerpf(0.46, 0.14, up)
		Toff._bar(o, at + from, at + tip, 0.022, DARK)
		var c: Color = Toff.BRASS if gilt.has(all[i].letter) else Color("#4B7F45")
		if grown(all[i].id):
			Toff._lathe(o, at + tip - Vector3(0, 0.03, 0), [[0.0, 0.0], [0.13, 0.03], [0.1, 0.09], [0.0, 0.13]], 7, [c.darkened(0.3), c, c.lightened(0.2)])
	Toff._commit({"root": _pot}, o, Kit.baked_mat(), true)


## A few strokes on a sheet standing in frame `xf`, on its -z face: `which` picks the picture.
static func _brushed(o: Array, xf: Transform3D, z: float, mid: float, which: float) -> void:
	var w := int(which)
	var c := Vector3(0, mid, z)
	if w == 0:  # the ring again, small
		for i in 15:
			var a := 0.5 + TAU * i / 17.0
			var b := 0.5 + TAU * (i + 1) / 17.0
			Toff._bar(o, xf * (c + Vector3(cos(a), sin(a), 0) * 0.27), xf * (c + Vector3(cos(b), sin(b), 0) * 0.27), 0.085 - i * 0.004, Toff.INK)
	elif w == 1:  # something with horns
		Toff._bar(o, xf * (c + Vector3(0, -0.4, 0)), xf * (c + Vector3(0, 0.1, 0)), 0.24, Toff.INK)
		for s: float in [-1.0, 1.0]:
			Toff._bar(o, xf * (c + Vector3(0.05 * s, 0.1, 0)), xf * (c + Vector3(0.24 * s, 0.38, 0)), 0.07, Toff.INK)
			Toff._box(o, xf * (c + Vector3(0.05 * s, 0.0, -0.13)), Vector3(0.04, 0.03, 0.03), Toff.RED)
	elif w == 3:  # a bird, stooping
		Toff._bar(o, xf * (c + Vector3(-0.05, 0.35, 0)), xf * (c + Vector3(0.05, -0.4, 0)), 0.11, Toff.INK)
		for s: float in [-1.0, 1.0]:
			Toff._bar(o, xf * (c + Vector3(0, 0.05, 0)), xf * (c + Vector3(0.3 * s, 0.42, 0)), 0.09, Toff.INK)
	else:  # a big lad with a hammer
		Toff._bar(o, xf * (c + Vector3(-0.08, -0.42, 0)), xf * (c + Vector3(-0.02, 0.16, 0)), 0.3, Toff.INK)
		Toff._bar(o, xf * (c + Vector3(-0.2, 0.0, 0)), xf * (c + Vector3(0.24, 0.34, 0)), 0.06, Toff.INK)
		Toff._bar(o, xf * (c + Vector3(0.14, 0.42, 0)), xf * (c + Vector3(0.32, 0.25, 0)), 0.14, Toff.INK)
	Toff._box(o, xf * (c + Vector3(0.22, -mid + 0.09, 0)), Vector3(0.09, 0.09, 0.02), Toff.RED)


func _words(text: String, at: Vector3, size: float) -> void:
	var l := Label3D.new()
	l.font = (load("res://scripts/brush.gd") as GDScript).call(&"font")
	l.font_size = 48
	l.pixel_size = size
	l.line_spacing = -8.0
	l.text = text
	l.modulate = Toff.INK
	l.outline_size = 0
	l.position = at
	l.rotation.y = PI
	l.visibility_range_end = 40.0
	_corner.add_child(l)


func _greet() -> void:
	if not _wet.is_empty():
		return
	if book().has("met"):
		open_page()
		return
	book()["met"] = 1
	_asked = true
	ow.hud.talk({"name": "Old Sumi", "lines": Content.list("bouts", "hello"), "choices": []})


func open_page() -> void:
	if not Look.cel():
		Run.captions.append("Old Sumi: \"The light is wrong. I cannot see it, but I can tell. Try the other look.\"")
		return
	book()["n"] = int(book().get("n", 0)) + 1
	ow.hud.open("store")
	ow.hud.tab = "bouts"
	ow.hud.gear.come_up()

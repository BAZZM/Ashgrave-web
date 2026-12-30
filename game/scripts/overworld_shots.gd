extends RefCounted

## Shots on the land (overworld.gd holds it as `shots`; docs/RANGED.md): the hero's bow and knives, drawn by holding and
## loosed by letting go, arrows that arc through the air and stick where they land, the arrows, stones and spells the
## foes send back, wounds on both sides that go on into the duel, and the hunt after a hero who slips out of one.
## In the east's pack (tools/build.py EAST_FILES): the core pack is full. Nothing here runs in War mode or during a raid,
## whose bows are war_sim.gd's.

const Solids := preload("res://scripts/solids.gd")
const Look := preload("res://scripts/look.gd")
const Rules := preload("res://scripts/combat_rules.gd")
const Tune := preload("res://scripts/combat_tune.gd")
const Mats := preload("res://scripts/mats.gd")

## How a ranged weapon flies when its row of items.json does not say: seconds to a full draw, units a second at full
## draw, and how hard the shot falls. `power` and the Archery level make the damage, as in a duel.
const FLIGHT := {"draw": 1.0, "speed": 48.0, "drop": 12.0}
## Let go sooner than this share of the draw and nothing is loosed.
const LEAST := 0.15
const HEAD := 1.5       # a hit on the head, and one on a foe that has not seen the hero
const AMBUSH := 1.5
const HUNT := 8.8       # a hunting foe's pace: under the hero's run (9.5)
const HUNT_HIT := 14.0  # seconds a foe hunts after a hit...
const HUNT_SLIP := 18.0 # ...and after its mark slips out of a duel
## How much more Agility each foe beyond the first asks of a hero who would slip away.
const SLIP_EACH := 2
const HEAD_START := 1.6 # seconds they take to gather themselves then
const LOSE := 46.0      # further off than this a hunter gives up
## The foes' own shots: [damage as a share of the foe's blow, speed, fall, seconds of warning, seconds between, reach]
const FOE := {
	"bow": [0.55, 27.0, 11.0, 0.95, 2.6, 24.0],
	"cast": [0.7, 13.0, 0.0, 1.25, 3.4, 20.0],
	"stone": [0.35, 19.0, 16.0, 0.9, 2.4, 18.0],
}
const NEAR := 5.0       # nearer than this a shooter comes on with its blade
const BETWEEN := 0.7    # seconds between two foes' shots, however many there are
const REST := 6.0       # seconds without a wound before the hero mends, and how much of their health a second
const MEND := 0.05
const LEAST_LEFT := 0.1 # a duel never begins with less health than this
const STUCK := 60.0     # seconds an arrow stays where it fell, to be picked up
const STUCK_THEIRS := 8.0  # and another player's
const STUCK_MAX := 24
const QUIVER := 20       # what a hero who has a bow and few arrows is given, one time
const KNIVES := 3
const PAD_NEAR := 24.0
const KNIFE_BACK := 2.5
const MANA := 100.0
const RANGE := 80.0
const BONE := Color("#F6ECD9")
const RED := Color("#E33B35")
const GOLD := Color("#FFC27D")
const SPELL := {"ember_bolt": "ember", "frost_bind": "frost"}

var ow: Variant  # the land; the tower or a hall for roof_shots.gd, which is this script under a roof (so no type: that would load the land there)
## Health the hero is short of on the land. It goes into the next duel (`share`) and mends when nothing hunts them.
var lost := 0.0
var flying: Array = []
var stuck: Array = []
## Seconds the bow has been drawn, -1 when it is not. `aim`: where on the screen (the mouse, or the middle).
var held := -1.0
var aim := Vector2.ZERO
var mana := MANA
var warded := false
var knives := KNIVES
var kills := 0
## How many things the bows' tricks have going (fires, bells): overworld_bows.gd counts them, and has a turn while there are any.
var marks := 0
var rings: Array = []
## The last shot to end: what it met ("ground", "wall", "foe", "beast", "hero", "time"), for the checks.
var last_end := ""
## The hero's shots that other players have not been told of yet (`tell`).
var told: Array = []
var loosed := 0

var _max := 100.0
var _st := {}
var _st_t := 0.0
var _hurt_t := -99.0
var _next := 0.0
var _knife_t := 0.0
var _touch := -1
var _said: Array = []
var _flash := 0.0
var _from_dir := Vector3.ZERO
var _mark := Vector3.INF
var _mark_t := 0.0
var _defs := {}
var _down := false
var _duel := 0
var _by_hand := false
var _slip_until := 0.0  # asked for in the middle of a swing: it is done as the swing ends, up to here in the duel's time
var _side := 0.0
var _bows := {}  # a figure's instance id -> the bow it is drawing (_hold)
var _told := {}
## The archery ground (butts.gd), once the hero has been near it: its targets are asked about each of the hero's shots.
var butts: Variant
## The bow in the hand: the view at the shoulder, the kick, what a hit does (bow_feel.gd, core), made at the first draw.
var feel: Variant


func _init(owner_world: Node) -> void:
	ow = owner_world


## The ink effects (fx.gd) and the tricks of the bows that have one (overworld_bows.gd), loaded when the first is wanted.
## For the same reason no function here names the class Duel: this script is loaded with the land, and either name brings
## the whole duel into a phone's memory with it (Run.new_duel explains).
static func fx() -> Variant:
	return load("res://scripts/fx.gd")


static func tricks() -> Variant:
	return load("res://scripts/overworld_bows.gd")


func _hands() -> Variant:
	if feel == null:
		feel = load("res://scripts/bow_feel.gd").new(self)
	return feel


## Whether the view and the aim are the bow's: a player's hand has it drawn, or has just loosed.
func _aiming() -> bool:
	return feel != null and feel.on()


## War and raids have their own bows.
func off() -> bool:
	return ow.war != null or ow.raid != null and (ow.raid.online or ow.raid.on())


func _ranged() -> String:
	return str(Run.data.equipped.get("ranged", ""))


func _stat(key: String) -> float:
	return float(Items.info(_ranged()).get(key, FLIGHT[key]))


func ammo() -> int:
	match _ranged():
		"": return 0
		"throwing_knives": return knives
	return Run.mat("arrow")


## The share of a full shot a draw of `k` (0 to 1) gives: slow to start, as a bow is.
static func strength(k: float) -> float:
	return minf((k * k + 2.0 * k) / 3.0, 1.0)


## What a full shot does before the foe's own weakness: the duel's number (duel.gd input_ranged), times the weapon's rank.
func damage() -> float:
	return 7.0 * float(Items.info(_ranged()).get("power", 1.0)) * float(_st.get("ranged_mult", 1.0)) * (1.0 + 0.15 * Run.upgrade_level(_ranged()))


## The share of the hero's health that is gone.
func share() -> float:
	return clampf(lost / maxf(_max, 1.0), 0.0, 1.0 - LEAST_LEFT)


## The hero walks at half pace with the bow drawn.
func pace() -> float:
	return 0.5 if held >= 0.0 else 1.0


func _free() -> bool:
	return ow.started and not ow._leaving and not _down and ow.duel == null and ow.hud.screen == "" and not off()  \
			and (ow.elflamps == null or ow.elflamps.at.is_empty())


# ---------------------------------------------------------------- the hero's hands

## True when the event was the bow's (world_hud.gd).
func input(h: WorldHud, event: InputEvent) -> bool:
	if off():
		return false
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and not Look.touch() and not Look.pad():
		if _aiming():
			feel.look(event.relative)
			return true
		aim = event.position
		return false
	if _aiming() and not Look.touch() and (event is InputEventScreenDrag or event is InputEventScreenTouch and event.pressed):
		return true  # the left button while the mouse is the aim's
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			begin(true, event.position)
		else:
			loose()
		return true
	if event is InputEventKey and not event.echo:
		if event.keycode == KEY_R:
			if event.pressed:
				begin(true, aim)
			else:
				loose()
			return true
		if event.pressed and event.keycode == KEY_F and str(Run.data.equipped.get("spell", "")) != "":
			cast()
			return true
		if event.pressed and event.keycode == KEY_Q and lost > 0.0:
			drink()
			return true
		if event.pressed and event.keycode == KEY_ESCAPE and held >= 0.0:
			_lower()
			return true
	if Look.touch() and event is InputEventScreenTouch:
		if event.pressed and _touch == -1:
			if _ranged() != "" and _seal(h).has_point(event.position):
				_touch = event.index
				begin(true)
				return true
			if str(Run.data.equipped.get("spell", "")) != "" and _seal(h, 1).has_point(event.position):
				cast()
				return true
			if lost > 0.0 and _bar(h).grow(16.0).has_point(event.position):
				drink()
				return true
		elif not event.pressed and event.index == _touch:
			_touch = -1
			loose()
			return true
	if event is InputEventScreenDrag and event.index == _touch and _touch != -1:
		_hands().look(event.relative * 1.4)
		return true
	return false


## `by_hand`: a player's draw, which has the view and the aim (bow_feel.gd); `cursor` is where the mouse was.
func begin(by_hand := false, cursor := Vector2.ZERO) -> void:
	if held >= 0.0 or not _free():
		return
	if _ranged() == "" and not (by_hand and _take_up()):
		return
	if ammo() <= 0:
		_tell_once("empty", "No arrows. The smith sells them, the bench makes them, and the ones you loosed can be picked up." if _ranged() != "throwing_knives" else "")
		return
	_by_hand = by_hand
	held = 0.0
	_hands()
	if by_hand:
		feel.begin(cursor, not Look.touch() and not Look.pad())
		aim = feel.centre()
	if _ranged() != "throwing_knives":
		_sound("bow_draw", -9.0, clampf(0.9 / _stat("draw"), 0.6, 1.15))
	_drop_work()
	ow.hero.play(&"aim", 0, _stat("draw"))
	Sfx.want(["bow_loose", "arrow_hit", "arrow_stick"])


## No bow in hand but one in the bag: the draw takes up the strongest. False when there is none, and says so.
func _take_up() -> bool:
	var best := ""
	for id: String in Run.data.inventory:
		if Items.is_bow(id) and (best == "" or float(Items.info(id).power) > float(Items.info(best).power)):
			best = id
	if best == "":
		_tell_once("none", "You have no bow yet. The smith has one, and the first fight you win leaves you another.")
		return false
	Run.equip(best)
	return true


## Whatever the hands were gathering is let go.
func _drop_work() -> void:
	ow._gather = {}
	ow.gather_progress = -1.0


func _still() -> bool:
	return ow.mover._spd < 0.2


## Whether a gamepad's RB is the spell (desk_pad.gd): with the bow drawn, or a foe near or hunting. It opens the skills otherwise.
func pad_spell() -> bool:
	return str(Run.data.equipped.get("spell", "")) != "" and _free() and (held >= 0.0 or hunted()
			or ow.ents.any(func(e: Dictionary) -> bool: return e.type == "foe" and e.node != null and (e.pos as Vector3).distance_to(ow.hero_pos) < PAD_NEAR))


## What the bow in hand does at a full draw, "" for nothing.
func _trick() -> String:
	return str(Items.info(_ranged()).get("trick", ""))


func _lower() -> void:
	if held >= 0.0:
		held = -1.0
		ow.hero.play(&"idle")


func loose() -> void:
	if held < 0.0:
		return
	var k := clampf(held / _stat("draw"), 0.0, 1.0)
	if k < LEAST or not _free() or ammo() <= 0:
		_lower()
		return
	var from := _hand()
	var way := (_target() - from).normalized()
	held = -1.0
	ow.hero_yaw = atan2(-way.x, -way.z)
	ow.hero.rotation.y = ow.hero_yaw
	if _by_hand:
		feel.loosed(k)
	_fire(from, way, k)


func _fire(from: Vector3, way: Vector3, k: float, more := {}) -> Dictionary:
	var knife := _ranged() == "throwing_knives"
	if knife:
		knives -= 1
	else:
		Run.add_mat("arrow", -1)
	var s := strength(k)
	ow.hero.play(&"shoot", 1 if knife else 0, 0.04)
	_sound("whoosh" if knife else "bow_loose", -4.0, 1.0 if knife else lerpf(1.15, 0.95, k))
	loosed += 1
	var row := {"kind": "knife" if knife else "arrow", "p": from, "v": way * _stat("speed") * lerpf(0.35, 1.0, s), "g": _stat("drop"),
		"dmg": damage() * s, "k": k, "full": k >= 1.0, "el": "", "by": {}, "from": from}
	row.merge(more, true)
	_launch(row)
	# A bow's own trick asks for a full draw, and an aim of the player's own.
	if k >= 1.0 and more.is_empty() and _trick() != "":
		row.trick = _trick()
		tricks().loosed(self, row)
	return row


## The hero's spell: a bolt that can be seen going, or the ward. It fills again as it does in a duel, a little faster.
func cast() -> void:
	var id := str(Run.data.equipped.get("spell", ""))
	if not _free() or id == "":
		return
	if mana < MANA:
		_say(ow.hero_pos + Vector3(0, 2.4, 0), "NOT YET", Color(0.7, 0.8, 1.0))
		return
	_lower()
	mana = 0.0
	if id == "ward":
		warded = true
		ow.hero.play(&"cast", 1, 0.12)
		_sound("spell_ward", -4.0)
		if Look.cel():
			fx().ward(ow, ow.hero_pos, true)
		return
	var from := _hand()
	if aim == Vector2.ZERO:
		aim = ow.hud.size * Vector2(0.5, 0.42)
	var way := (_target() - from).normalized()
	ow.hero_yaw = atan2(-way.x, -way.z)
	ow.hero.play(&"cast", 0, 0.08)
	var el: String = SPELL[id]
	_sound("spell_fire" if el == "ember" else "spell_frost", -4.0)
	Run.train("sorcery", 40)
	_launch({"kind": "bolt", "p": from, "v": way * 24.0, "g": 0.0, "el": el, "by": {}, "from": from, "full": false,
		"dmg": (42.0 if el == "ember" else 16.0) * float(_st.get("spell_mult", 1.0))})


func drink() -> void:
	if not _free() or lost <= 0.0 or int(Run.data.potions) <= 0:
		return
	Run.data.potions -= 1
	lost = maxf(lost - _max * 0.45, 0.0)
	ow.hero.flash(Color(0.3, 1.0, 0.5))
	_sound("tell", -4.0)
	_say(ow.hero_pos + Vector3(0, 2.4, 0), "FLASK", Color(0.5, 1.0, 0.6))
	Run.save()


## The quick shot of the SHOOT prompt at an animal: aimed for the player, true as often as the Archery level says.
func quick(e: Dictionary, chance: float) -> void:
	_lower()
	var from := _hand()
	var at: Vector3 = e.pos + Vector3(0, 0.7, 0)
	var sure := randf() <= chance
	var flat := Vector2(at.x - from.x, at.z - from.z).length()
	var t := flat / _stat("speed")
	if not sure:
		at += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 1.6
	var way := Vector3((at.x - from.x) / t, (at.y - from.y) / t + _stat("drop") * t * 0.5, (at.z - from.z) / t).normalized()
	ow.hero_yaw = atan2(-way.x, -way.z)
	_fire(from, way, 1.0, {"sure": e} if sure else {"miss": e})


func _hand() -> Vector3:
	var yaw: float = ow.hero.rotation.y
	return ow.hero_pos + Vector3(0, 1.45, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.5


## What the aim is on: the first foe, beast, wall or ground along the line from the camera through it.
func _target() -> Vector3:
	var o: Vector3 = ow.cam.project_ray_origin(aim)
	var n: Vector3 = ow.cam.project_ray_normal(aim)
	var start := maxf((ow.hero_pos + Vector3(0, 1.4, 0) - o).dot(n), 0.0) + 0.5
	var best := RANGE
	var on := Vector3.INF
	# Without a mouse the aim takes hold of what is near it.
	var help := 1.5 if Look.touch() or Look.pad() else 0.0
	for e in ow.ents:
		if not e.type in ["foe", "beast"] or e.node == null:
			continue
		var tall := _tall(e)
		var mid: Vector3 = e.pos + Vector3(0, tall * 0.6, 0)
		var t: float = (mid - o).dot(n)
		if t < start or t > best:
			continue
		var at: Vector3 = o + n * t
		if Vector2(at.x - mid.x, at.z - mid.z).length() < 0.6 + help and absf(at.y - mid.y) < tall * 0.5 + help:
			best = t
			on = mid if help > 0.0 else at
	for a: Array in butts.aims() if butts != null else []:
		var t: float = (a[0] - o).dot(n)
		var at: Vector3 = o + n * t
		if t > start and t < best and at.distance_to(a[0]) < float(a[1]) + help * 0.5:
			best = t
			on = a[0] if help > 0.0 else at
	var d := start
	var near := _along(o + n * start, o + n * best)
	while d < best:
		var p: Vector3 = o + n * d
		if _in(p, near):
			return p
		d += 0.4 if d < 30.0 else 0.8
	return on if on != Vector3.INF else o + n * best


# ---------------------------------------------------------------- the land

## What stands within reach of the upright plane through a and b, so that a long line can be tested many times cheaply:
## [solids, trunks and rocks].
func _along(a: Vector3, b: Vector3) -> Array:
	var from := Vector2(a.x, a.z)
	var to := Vector2(b.x, b.z)
	var solids: Array = []
	var trunks: Array = []
	var box := Rect2(from, Vector2.ZERO).expand(to).grow(4.0)
	for k: Vector2i in ow._chunks:
		if not box.intersects(Rect2(Vector2(k) * Land.CHUNK, Vector2.ONE * Land.CHUNK).grow(6.0)):
			continue
		for s in ow._chunks[k].solids:
			var c := Vector2(s[0], s[1])
			if c.distance_to(Geometry2D.get_closest_point_to_segment(c, from, to)) < s[9]:
				solids.append(s)
		for o: Vector3 in ow._chunks[k].obstacles:
			var c2 := Vector2(o.x, o.y)
			if c2.distance_to(Geometry2D.get_closest_point_to_segment(c2, from, to)) < o.z:
				trunks.append(o)
	if ow.build != null:
		for i in ceili(from.distance_to(to) / 3.0) + 1:
			for s in ow.build.solids_near(from.move_toward(to, i * 3.0).x, from.move_toward(to, i * 3.0).y):
				if not s in solids:
					solids.append(s)
	return [solids, trunks]


func _in(p: Vector3, near: Array) -> bool:
	var ground := Land.height(p.x, p.z)
	if p.y < ground or p.y < ground + Land.WALL_TOP and Land.wall_hit(p.x, p.z):
		return true
	for s in near[0]:
		if s[6] < p.y and Solids.top_at(s, p.x, p.z) > p.y:
			return true
	for o: Vector3 in near[1]:
		if Vector2(p.x - o.x, p.z - o.y).length() < o.z and p.y < Land.height(o.x, o.y) + (4.0 if o.z < 0.95 else 2.2 if o.z < 2.0 else 7.0):
			return true
	return false


## Whether something of the land is at p: the ground, a house, a wall, a rock, a trunk.
func solid(p: Vector3) -> bool:
	return _in(p, _along(p, p + Vector3(0.01, 0, 0)))


## Whether a shot could go straight from a to b.
func open(a: Vector3, b: Vector3) -> bool:
	var near := _along(a, b)
	var n := ceili(a.distance_to(b) / 0.8)
	for i in range(1, n):
		if _in(a.lerp(b, float(i) / n), near):
			return false
	return true


func _tall(e: Dictionary) -> float:
	return 1.2 if e.type == "beast" else 2.0 * float(Land.FOES.get(e.get("wild", ""), {}).get("scale", 1.0))


## What a wild foe is in a fight, made once: health, blow, weakness, level, how it shoots.
func _def(id: String, sworn := 0) -> Dictionary:
	var key := id if sworn == 0 else "%s %d" % [id, sworn]  # (one of a sworn party stands at a level of its own)
	if not _defs.has(key):
		var e := EnemyDef.make_wild(id)
		if sworn > 0:
			EnemyDef.swear({"def": e, "enc": {"wild": id}}, sworn, "")
		var f: Dictionary = Land.FOES[id]
		_defs[key] = {"max": e.max_hp, "dmg": (e.combos[0][0] as AttackDef).damage, "weak": e.weak, "resist": e.resist, "level": maxi(sworn, int(f.level)),
			"shot": {"archer": "bow", "caster": "cast"}.get(f.get("ranged", ""), ""), "el": str(f.get("strikes", "")),
			"color": f.accent if f.get("accent") is Color else Color(0.7, 0.4, 1.0)}
	return _defs[key]


# ---------------------------------------------------------------- what flies

static var _made := {}


static func _baked() -> Material:
	return Mats.std({"albedo_color": Color.WHITE, "roughness": 0.9, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true}, "kit|baked")


static func _glow(key: String, c: Color) -> StandardMaterial3D:
	return Mats.std({"albedo_color": c, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "disable_fog": true,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA if c.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED}, "shot|" + key)


## The model of a shot, its nose along -Z.
static func model(kind: String) -> Mesh:
	if _made.has(kind):
		return _made[kind]
	var keep := MeshKit.keep_arrays
	MeshKit.keep_arrays = true
	var lie := Basis(Vector3.RIGHT, -PI * 0.5)
	var out: Mesh
	match kind:
		"arrow":
			var shaft := MeshKit.lathe([[0.0, 0.0], [0.022, 0.0], [0.022, 0.9], [0.0, 0.9]], 5)
			var tip := MeshKit.lathe([[0.0, 0.86], [0.06, 0.9], [0.0, 1.1]], 4)
			var vane := MeshKit.lathe([[0.0, 0.02], [0.1, 0.0], [0.09, 0.2], [0.0, 0.3]], 4, 1.0, 0.1)
			out = MeshKit.merge([[[shaft, Transform3D(lie, Vector3(0, 0, 0.5)), Color("#B98F5A")], [tip, Transform3D(lie, Vector3(0, 0, 0.5)), Color("#3B4252")],
				[vane, Transform3D(lie, Vector3(0, 0, 0.5)), Color("#C8322B")], [vane, Transform3D(lie * Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, 0.5)), Color("#F2E8D5")]]], true)
		"knife":
			var blade := MeshKit.lathe([[0.0, 0.0], [0.07, 0.06], [0.05, 0.3], [0.0, 0.46]], 4, 1.0, 0.25)
			var grip := MeshKit.lathe([[0.0, -0.2], [0.03, -0.18], [0.03, 0.0], [0.0, 0.02]], 5)
			out = MeshKit.merge([[[blade, Transform3D(lie, Vector3.ZERO), Color("#C9D2DE")], [grip, Transform3D(lie, Vector3.ZERO), Color("#8E1F22")]]], true)
		"stone":
			var rock := MeshKit.lathe([[0.0, -0.16], [0.14, -0.1], [0.18, 0.03], [0.1, 0.14], [0.0, 0.16]], 6)
			out = MeshKit.merge([[[rock, Transform3D.IDENTITY, Color("#6E6A66")]]], true)
		"trail":
			out = MeshKit.lathe([[0.0, 0.0], [0.045, 0.12], [0.0, 1.0]], 5)
		_:
			var ball := SphereMesh.new()
			ball.radius = 0.5
			ball.height = 1.0
			ball.radial_segments = 12
			ball.rings = 6
			out = ball
	MeshKit.keep_arrays = keep
	_made[kind] = out
	return out


## A bow, its back toward -Z and its limbs up and down. `row` is its row of items.json: `wood` its two colours, `limbs` how
## long the upper and the lower one are.
static func _bow_mesh(row := {}) -> Mesh:
	var key := "bow" + str(row.get("name", ""))
	var wood: Array = row.get("wood", ["#7A2A26", "#2B2230"])
	if not _made.has(key):
		var keep := MeshKit.keep_arrays
		MeshKit.keep_arrays = true
		var parts: Array = []
		for side in [1.0, -1.0]:
			for i in 5:
				var a := _limb(i / 5.0, side, row)
				var b := _limb((i + 1) / 5.0, side, row)
				var w := lerpf(0.045, 0.018, i / 5.0)
				var up := (b - a).normalized()
				var x := Vector3.RIGHT
				parts.append([MeshKit.lathe([[0.0, 0.0], [w, 0.0], [w * 0.8, a.distance_to(b)], [0.0, a.distance_to(b)]], 5), Transform3D(Basis(x, up, x.cross(up)), a), Color(str(wood[i % 2]))])
		_made[key] = MeshKit.merge([parts], true)
		MeshKit.keep_arrays = keep
	return _made[key]


## A point of a limb: `t` from the grip to the tip.
static func _limb(t: float, side: float, row := {}) -> Vector3:
	return Vector3(0, side * float(row.get("limbs", [0.82, 0.82])[0 if side > 0.0 else 1]) * t, -0.16 * sin(t * PI * 0.8) + 0.3 * t * t)


## The bow in a figure's leading hand while it draws, the string at the other hand and an arrow on it. Its blade is put away.
func _hold(v: Node3D, at: Vector3, made := {}) -> void:
	var id := v.get_instance_id()
	if not _bows.has(id):
		var node := Node3D.new()
		ow.add_child(node)
		if v == ow.hero:
			made = Items.info(_ranged())
		_part(node, _bow_mesh(made), _baked())
		if made.has("charm"):
			# What hangs from the lower tip: a lantern, a bell.
			var c := Color(str(made.charm))
			var hung := _part(node, model("ball"), _glow(c.to_html(false), c))
			hung.scale = Vector3(0.16, 0.2, 0.16)
			hung.position = _limb(1.0, -1.0, made) - Vector3(0, 0.12, 0)
		(load("res://scripts/bow_models.gd") as GDScript).call(&"put", node, made)  # the bow's own model, once it is here
		var parts := {"node": node, "row": made, "sk": null, "hid": [], "of": v, "look": 0.0, "arrow": _part(node, model("arrow"), _baked())}
		for i in 2:
			parts["string%d" % i] = _part(node, model("trail"), _glow("string", BONE))
		_bows[id] = parts
	var b: Dictionary = _bows[id]
	b.seen = ow._t
	b.at = at
	_place(b)


## Where the hands are now. Whatever else they hold is hidden, looked for again a few times a second: a figure may be dressed
## anew (a level gained, clothes that have just arrived) while it stands and aims.
func _place(b: Dictionary) -> void:
	var v: Node3D = b.of
	var at: Vector3 = b.at
	if ow._t >= float(b.look):
		b.look = ow._t + 0.2
		for a in v.find_children("*", "BoneAttachment3D", true, false):
			if (a as BoneAttachment3D).bone_name in ["handslot.r", "handslot.l"]:
				if a.get_parent() is Skeleton3D:
					b.sk = a.get_parent()
				if (a as Node3D).visible:
					(a as Node3D).visible = false
					b.hid.append(a)
	(b.arrow as Node3D).visible = ow._t - float(b.seen) < 0.03
	var node2: Node3D = b.node
	var way := (at - v.global_position - Vector3(0, 1.4, 0)).normalized()
	var front := v.global_position + Vector3(0, 1.45, 0) + way * 0.6
	var back := front - way * 0.5
	var sk2: Skeleton3D = b.sk if is_instance_valid(b.sk) else null
	if sk2 != null:
		var hands: Array = []
		for n in ["hand.r", "hand.l"]:
			var i := sk2.find_bone(n)
			if i >= 0:
				hands.append(sk2.global_transform * sk2.get_bone_global_pose(i).origin)
		if hands.size() == 2:
			# The left holds the bow, the right draws the string.
			front = hands[1]
			back = hands[0]
	node2.look_at_from_position(front, front + way, Vector3.UP)
	if v == ow.hero and _aiming():
		node2.rotate_object_local(Vector3.FORWARD, 0.55)  # leaned over, as an archer holds it, so that it is seen past the shoulder
	# The string runs from tip to tip through the hand that draws it, never past an arrow's length.
	var pull := node2.to_local(back)
	pull = Vector3(0, 0, clampf(pull.z, 0.3, 0.85))
	for i in 2:
		var tip := _limb(1.0, 1.0 if i == 0 else -1.0, b.row)
		var string: Node3D = b["string%d" % i]
		var up := (pull - tip).normalized()
		string.transform = Transform3D(Basis(Vector3.RIGHT * 0.3, up * tip.distance_to(pull), Vector3.RIGHT.cross(up) * 0.3), tip)
	(b.arrow as Node3D).position = Vector3(0, 0, pull.z - 0.5)


## Bows nobody draws any more are put away, and the blades taken up again.
func _put_away() -> void:
	for id in _bows.keys():
		var b: Dictionary = _bows[id]
		if ow._t - float(b.seen) < 0.45 and ow.duel == null and not _down and is_instance_valid(b.of):
			if ow._t > float(b.seen):
				_place(b)
			continue
		if is_instance_valid(b.node):
			(b.node as Node).queue_free()
		for a in b.hid:
			if is_instance_valid(a):
				(a as Node3D).visible = true
		_bows.erase(id)


static func _part(parent: Node3D, m: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


func _launch(row: Dictionary) -> Dictionary:
	row.t = 0.0
	var node := Node3D.new()
	ow.add_child(node)
	node.position = row.p
	row.node = node
	row.tail = []
	if row.kind == "bolt":
		var c: Color = Items.ELEMENT_COLORS.get(row.el, row.get("color", Color(0.7, 0.4, 1.0)))
		var key := c.to_html(false)
		# Ink round a bright heart, and a tail of beads that thins out behind it.
		# On a phone the ball alone: the stroke over it (_draw_shot) has the tail and the heart, for one draw call and not nine.
		var lean := Look.lean()
		_part(node, model("ball"), _glow(key, c)).scale = Vector3.ONE * 0.46
		if not lean:
			_part(node, model("ball"), _glow(key + "h", Color(c, 0.35))).scale = Vector3.ONE * 0.85
			_part(node, model("ball"), _glow("heart", Color(1, 0.98, 0.9))).scale = Vector3.ONE * 0.22
		for i in 0 if lean else 6:
			var bead := _part(ow, model("ball"), _glow(key, c) if i % 2 == 0 else _glow("ink", Color("#171316")))
			bead.scale = Vector3.ONE * (0.32 - 0.045 * i)
			bead.position = row.p
			row.tail.append(bead)
	else:
		row.body = _part(node, model(row.kind), _baked())
		# A foe's shot leaves a red line, the hero's a pale one.
		var line := _part(node, model("trail"), _glow("foe", Color(RED, 0.75)) if not (row.by as Dictionary).is_empty() else _glow("hero", Color(BONE, 0.6)))
		line.rotation.x = PI * 0.5
		row.line = line
	_turn(row)
	flying.append(row)
	if (row.by as Dictionary).is_empty() and not row.has("theirs") and told.size() < SHOWN:
		told.append([row.kind, snappedf(row.p.x, 0.01), snappedf(row.p.y, 0.01), snappedf(row.p.z, 0.01), snappedf(row.v.x, 0.1), snappedf(row.v.y, 0.1), snappedf(row.v.z, 0.1), row.g, row.el])
	return row


func _turn(row: Dictionary) -> void:
	var node: Node3D = row.node
	node.position = row.p
	var v: Vector3 = row.v
	if v.length_squared() > 0.01:
		node.look_at(row.p + v, Vector3.UP if absf(v.normalized().y) < 0.98 else Vector3.RIGHT)
	if row.has("line"):
		var l := clampf(v.length() * 0.06, 0.4, 2.6) * clampf(row.t * 8.0, 0.0, 1.0)
		(row.line as Node3D).scale = Vector3(1, maxf(l, 0.01), 1)
	if row.kind in ["knife", "stone"]:
		(row.body as Node3D).rotation.x = -row.t * 22.0
	for i in (row.tail as Array).size():
		var bead: Node3D = row.tail[i]
		bead.position = bead.position.lerp(row.p if i == 0 else (row.tail[i - 1] as Node3D).position, 0.42)


func _drop(row: Dictionary) -> void:
	for n in row.tail:
		if is_instance_valid(n):
			(n as Node).queue_free()
	if is_instance_valid(row.node):
		(row.node as Node).queue_free()


func _fly(row: Dictionary, delta: float) -> bool:
	row.t += delta
	var by: Dictionary = row.by
	if row.has("sure"):
		# An animal hit by the SHOOT prompt's roll: the arrow goes where it goes.
		var e: Dictionary = row.sure
		if e.node == null or not is_instance_valid(e.node):
			row.erase("sure")
		else:
			var left := maxf((e.pos + Vector3(0, 0.6, 0) - row.p).length() / _stat("speed"), 0.001)
			var to: Vector3 = (e.pos + Vector3(0, 0.6, 0) - row.p) / left
			row.v = Vector3(to.x, to.y + row.g * left * 0.5, to.z)
	elif not by.is_empty() and row.kind == "bolt" and row.t < 1.1:
		# A spell leans after the hero for a second, then flies straight on.
		var want: Vector3 = (ow.hero_pos + Vector3(0, 1.1, 0) - row.p).normalized()
		row.v = (row.v as Vector3).normalized().slerp(want, clampf(delta * 1.3, 0.0, 1.0)) * (row.v as Vector3).length()
	# The fall of this frame is half in its step, so that a slow device's arrow comes down where a fast one's does.
	var step: Vector3 = row.v * delta - Vector3(0, float(row.g) * delta * delta * 0.5, 0)
	row.v.y -= float(row.g) * delta
	var n := maxi(ceili(step.length() / 0.4), 1)
	for i in n:
		row.p += step / n
		var met := _meets(row)
		if met != "":
			last_end = met
			return false
	if row.t > 6.0 or (row.p as Vector3).distance_to(row.from) > RANGE:
		last_end = "time"
		return false
	_turn(row)
	return true


func _meets(row: Dictionary) -> String:
	var p: Vector3 = row.p
	if row.has("theirs"):
		pass  # another player's shot: only the land stops it
	elif (row.by as Dictionary).is_empty():
		if butts != null:
			var mark: String = butts.meets(row)
			if mark != "":
				return mark
		for e in ow.ents:
			if not e.type in ["foe", "beast"] or e.node == null or e.id in row.get("through", []):
				continue
			var tall := _tall(e)
			var y: float = p.y - e.pos.y
			if y < -0.1 or y > tall + 0.15:
				continue
			if Vector2(p.x - e.pos.x, p.z - e.pos.z).length() < (0.7 if e.type == "beast" else 0.5 * tall * 0.5 + 0.1):
				if e.type == "beast":
					_say(e.pos + Vector3(0, 1.4, 0), "HIT", BONE)
					_sound("arrow_hit" if row.kind == "arrow" else "hit", -4.0)
					ow.interaction._bag(e)
					return "beast"
				_hit(e, row, y > tall * 0.8)
				if row.has("trick") and tricks().hit(self, row, e):
					last_end = "through"
					continue
				if e.node != null:
					_hands().lodge(e, row)
				return "foe"
	else:
		var y2: float = p.y - ow.hero_pos.y
		if y2 > -0.1 and y2 < 1.95 and Vector2(p.x - ow.hero_pos.x, p.z - ow.hero_pos.z).length() < (0.55 if row.kind == "bolt" else 0.42) and not _slips_by():
			wound(float(row.dmg), row.by, row)
			return "hero"
	if (row.by as Dictionary).is_empty() and not row.has("theirs") and not row.has("sure") and _struck(row):
		return "thing"
	if not row.has("sure") and solid(p):
		if row.has("trick"):
			tricks().landed(self, row)
		var ground := p.y < _ground(p) + 0.1
		if butts != null and (row.by as Dictionary).is_empty():
			butts.missed(p)
		if row.kind == "bolt":
			if Look.cel():
				fx()._burst_at(ow, p)
		else:
			_stick(row)
		if row.has("miss"):
			_missed()
		return "ground" if ground else "wall"
	return ""


## The land's pots, lanterns, barrels and balls (land/play.gd, desktop tier; `ow.play` is null until its pack is there, and
## under a roof there is none): whether one of them took the hit. The arrow drops at its foot, to be picked up.
func _struck(row: Dictionary) -> bool:
	var things: Variant = ow.get("play")
	if things == null or not things.struck(row.p, (row.v as Vector3).normalized(), strength(float(row.get("k", 1.0)))):
		return false
	if row.has("trick"):
		tricks().landed(self, row)
	if row.kind == "bolt":
		if Look.cel():
			fx()._burst_at(ow, row.p)
	else:
		row.p.y = _ground(row.p) + 0.1
		_stick(row)
	return true


## The hero is in the part of a dash that nothing hits.
func _slips_by() -> bool:
	return ow.mover.dash_iframes()


func _ground(p: Vector3) -> float:
	return Land.height(p.x, p.z)


## Where an arrow is gone for good.
func _swallows(p: Vector3) -> bool:
	return Land.is_water(p.x, p.z)


func _missed() -> void:
	Run.xp_log.append("Missed")
	Run.train("archery", 6)


## An arrow stays where it struck, and can be picked up again. Stones and knives do not (knives come back by themselves).
func _stick(row: Dictionary) -> void:
	if row.kind != "arrow" or row.has("spare"):
		return
	if _swallows(row.p):
		return
	_turn(row)
	(row.line as Node3D).visible = false
	_sound("arrow_stick", clampf(-8.0 - 0.4 * (row.p as Vector3).distance_to(ow.hero_pos), -26.0, -8.0))
	keep(row.node, row.p, STUCK_THEIRS if row.has("theirs") else STUCK, row.has("theirs"))
	row.node = null


## An arrow lies or stands at p for `secs`.
func keep(node: Node3D, p: Vector3, secs: float, others: bool) -> void:
	stuck.append({"node": node, "p": p, "until": ow._t + secs, "theirs": others})
	while stuck.size() > STUCK_MAX:
		var first := maxi(stuck.find_custom(func(s: Dictionary) -> bool: return s.theirs), 0)
		_unstick(stuck.pop_at(first))


# ---------------------------------------------------------------- the other players

const SHOWN := 4        # shots told in one message, and taken from one
const SHOWN_AIR := 16   # of theirs in the air at once

## What the others may see goes into the hero's state message (overworld_remote.gd): "dr" while the bow is drawn, and in "sh" the
## shots since the last message, [kind, x, y, z, and the same of the speed, fall, element]. Older builds pass over both.
func tell(state: Dictionary) -> void:
	if held >= 0.0 and _ranged() != "throwing_knives":
		state.dr = true
	if not told.is_empty():
		state.sh = told
		told = []


## Another player's bow and shots, for looks only: they hurt nobody, set off no trick, and cannot be picked up. `e` is their
## figure and `p` their last message, whose shots are taken out of it once. All of it came over a public relay.
func theirs(e: Dictionary, p: Dictionary) -> void:
	var v: FighterVisual = e.node
	var bow := str((p.get("eq", {}) as Dictionary).get("ranged", ""))
	var made := Items.info(bow) if Items.is_bow(bow) else {}
	var ahead := Vector3(-sin(v.rotation.y), 0, -cos(v.rotation.y)) * 12.0
	var shots: Array = p.get("sh", [])
	p.erase("sh")
	if off() or ow.duel != null or _down:
		return
	if p.get("dr", false):
		if not e.get("draws", false):
			v.play(&"aim", 0, float(made.get("draw", FLIGHT.draw)))
		_hold(v, e.pos + ahead + Vector3(0, 1.4, 0), made)
	elif e.get("draws", false) and shots.is_empty():
		v.play(&"idle")
	e.draws = p.get("dr", false)
	for s: Variant in shots:
		if not s is Array or s.size() != 9 or not s[0] in ["arrow", "knife", "bolt"] or not s[8] is String \
				or not (s as Array).slice(1, 8).all(func(n: Variant) -> bool: return (n is float or n is int) and is_finite(n)):
			continue
		var from := Vector3(s[1], s[2], s[3])
		if from.distance_to(e.pos) > 12.0 or flying.filter(func(r: Dictionary) -> bool: return r.has("theirs")).size() >= SHOWN_AIR:
			continue
		if s[0] == "bolt":
			v.play(&"cast", 0, 0.08)
		else:
			v.play(&"shoot", 1 if s[0] == "knife" else 0, 0.04)
			if s[0] == "arrow":
				_hold(v, e.pos + ahead + Vector3(0, 1.4, 0), made)
		_launch({"kind": s[0], "p": from, "v": Vector3(s[4], s[5], s[6]).limit_length(90.0), "g": clampf(s[7], 0.0, 40.0), "el": s[8], "by": {},
			"from": from, "full": false, "dmg": 0.0, "theirs": true})


func _unstick(s: Dictionary) -> void:
	if is_instance_valid(s.node):
		(s.node as Node).queue_free()


# ---------------------------------------------------------------- what a shot does

func _hit(e: Dictionary, row: Dictionary, head: bool) -> void:
	var d := _def(e.wild, int(e.get("sworn", 0)))
	var unseen: bool = not hunts(e) and not e.get("seen", false)
	var mult := Rules.element_mult(row.el, d.weak, d.resist) if row.el != "" else 1.0
	if row.el == "":
		mult *= (HEAD if head else 1.0) * (AMBUSH if unseen else 1.0)
	var dmg := float(row.dmg) * mult
	e.left = float(e.get("left", 1.0)) - dmg / float(d.max)
	var word := str(roundi(dmg))
	if row.el == "" and unseen:
		word += "  UNSEEN"
	elif row.el == "" and head:
		word += "  HEAD"
	_say(e.pos + Vector3(0, _tall(e) + 0.5, 0), word, GOLD if mult > 1.0 else BONE)
	_sound("arrow_hit" if row.kind == "arrow" else "hit", -2.0)
	var v: FighterVisual = e.node
	v.flash(Items.ELEMENT_COLORS.get(row.el, Color(1, 1, 0.85)))
	if Look.cel():
		if row.el != "":
			fx()._burst_at(ow, row.p)
		else:
			fx().blood(ow, row.p, (row.v as Vector3).normalized(), 0.6)
	if row.el == "":
		Run.train("archery", 6 + int(dmg * 0.4))
	if e.left <= 0.0:
		if row.kind == "arrow" and not row.has("spare") and row.get("trick", "") != "pierce":
			e.lodged = int(e.get("lodged", 0)) + 1
		_hands().hit(e, row, "kill")
		_slay(e)
		return
	_hands().hit(e, row, "head" if head and row.el == "" else "hit")
	if row.el == "frost":
		e.slow = ow._t + 5.0
	e.erase("draw")
	e.shot_at = ow._t + 0.5
	provoke(e, HUNT_HIT)
	for o in ow.ents:
		if o.type == "foe" and o != e and o.node != null and (o.pos as Vector3).distance_to(e.pos) < 9.0:
			provoke(o, HUNT_HIT * 0.7)


func provoke(e: Dictionary, secs: float) -> void:
	e.hunt = maxf(float(e.get("hunt", 0.0)), ow._t + secs)


func hunts(e: Dictionary) -> bool:
	return float(e.get("hunt", 0.0)) > ow._t


func hunted() -> bool:
	return ow.ents.any(func(e): return e.type == "foe" and hunts(e))


## Killed on the land, with no duel: paid as a duel's kill is, into Archery.
func _slay(e: Dictionary) -> void:
	kills += 1
	var keep: Dictionary = Run.encounter
	Run.encounter = {"id": e.id, "wild": e.wild, "biome": e.get("biome", "")}
	if e.has("sworn"):
		Run.encounter["level"] = int(_def(e.wild, int(e.sworn)).level)
	var r := Run.on_win(0, true)
	Run.encounter = keep
	Run.train("archery", int(17 * int(_def(e.wild, int(e.get("sworn", 0))).level) * Run.slay_mult()))
	ow.lay_loot(e.pos, r.get("ground", []))
	var v: FighterVisual = e.node
	v.set_tell(Color.BLACK, 0.1)
	v.set_walk(0.0)
	v.play(&"death")
	_sound("finish", -4.0)
	if Look.cel():
		fx().death_ash(ow, e.pos, _tall(e))
	_hands().spill(e)
	e.node = null
	for k in ow._chunks:
		ow._chunks[k].ents.erase(e)
	ow._collect_ents()
	ow.get_tree().create_timer(1.6).timeout.connect(func():
		if is_instance_valid(v):
			v.queue_free())
	Run.save()


## A shot reaches the hero.
func wound(dmg: float, e: Dictionary, row := {}) -> void:
	if _down:
		return
	if warded:
		warded = false
		_say(ow.hero_pos + Vector3(0, 2.4, 0), "WARDED", Color(0.6, 0.75, 1.0))
		_sound("clang", -4.0)
		if Look.cel():
			fx().ward(ow, ow.hero_pos, false)
		return
	var lv := float(_def(e.wild, int(e.get("sworn", 0))).level) if e.has("wild") else 1.0
	dmg *= 1.0 + float(Tune.GAP.dmg) * Rules.gap(lv, float(Run.combat_level()))
	dmg *= Rules.ward_mult(str(row.get("el", "")), _st.get("fx", {}))
	var glanced := randf() < Rules.glance_chance(float(_st.get("defence", 0.0)), lv, "wild")
	if glanced:
		dmg *= float(Tune.ARMOUR.glance_cut)
	lost += dmg
	_hurt_t = ow._t
	_flash = 1.0
	_from_dir = (e.pos - ow.hero_pos) if e.has("pos") else Vector3.ZERO
	_drop_work()
	_say(ow.hero_pos + Vector3(0, 2.4, 0), "-%d%s" % [roundi(dmg), "  GLANCE" if glanced else ""], Color(1.0, 0.42, 0.36))
	_sound("clang" if glanced else "hurt", -3.0)
	ow.hero.flash(Color(1, 0.2, 0.15))
	Run.train("vitality", int(dmg * 0.8))
	if lost >= _max:
		_fall()
	elif lost > _max * 0.5:
		_tell_once("flask", "Badly hurt. %s to drink a flask, or get behind something." % ("Tap your health" if Look.touch() else "Press LT" if Look.pad() else "Press Q"))


## Shot down on the land: the same as losing a duel there.
func _fall() -> void:
	_down = true
	_lower()
	clear()
	_put_away()
	ow._leaving = true
	ow.hero.set_walk(0.0)
	ow.hero.play(&"death")
	ow.hud.announce("SHOT DOWN", 1500)
	Music.duel_end(false)
	ow.get_tree().create_timer(1.8).timeout.connect(func():
		_down = false
		lost = 0.0
		ow._leaving = false
		for e in ow.ents:
			if e.type == "foe":
				_forget(e)
				e.erase("left")
		Run.on_lose()
		ow.hero_pos = Land.START
		ow.hero_yaw = 0.0
		ow.cam_yaw = 0.0
		ow.hero.rotation = Vector3.ZERO
		ow.hero.play(&"idle")
		ow.hero_pos.y = Land.walk_height(ow.hero_pos.x, ow.hero_pos.z)
		ow.hero.position = ow.hero_pos
		ow.mover.settle_position("shot")
		ow._last_safe = ow.hero_pos
		ow.mover.reset_motion()
		ow.mover._update_camera(1.0))


# ---------------------------------------------------------------- the foes

func _forget(e: Dictionary) -> void:
	for k in ["hunt", "draw", "seen", "rest", "slow", "lure", "burn"]:
		e.erase(k)


## A foe's turn (overworld_interact.gd, before its own chase). How hard it walks, or -1: nothing of ours, the land's own
## rules move it. `quiet`: it would not come for the hero just now (a camp, lantern light, a race).
func foe(e: Dictionary, v: FighterVisual, d: float, delta: float, quiet: bool) -> float:
	if off() or ow._bot != "" or _down:
		return -1.0
	var hunt := hunts(e)
	if e.has("hunt") and (not hunt or d > LOSE or quiet):
		_forget(e)
		e.mend = ow._t + 10.0
		hunt = false
	if e.has("left") and not hunt and ow._t > float(e.get("mend", 0.0)) and d > 14.0:
		e.erase("left")
	if quiet or not Run.data.tutorial_done:
		e.erase("draw")
		return -1.0
	if ow._t < float(e.get("rest", 0.0)):
		_face(v, ow.hero_pos - e.pos, delta)
		return 0.0
	if e.has("lure"):
		var pull: float = tricks().lured(self, e, v, d, delta, hunt)
		if pull >= 0.0:
			return pull
	var kind: String = _def(e.wild, int(e.get("sworn", 0))).shot
	var calm := Land.calm_level(e.get("biome", ""))
	var home_d: float = (e.pos as Vector3).distance_to(e.home)
	var far: float = float(Land.NOTICE[calm]) * (1.7 if kind != "" else 1.0)
	var sees: bool = hunt or d < far and home_d < float(Land.LEASH[calm])
	e.seen = sees
	if not sees:
		e.erase("draw")
		return -1.0
	var high: bool = ow.mover.aloft() or ow.mover.on_top() and ow.hero_pos.y > e.pos.y + 1.6
	if kind == "":
		# Whoever has only a blade picks up a stone when the hero is where a blade cannot reach.
		if not hunt or not high or d > float(FOE.stone[5]):
			e.erase("draw")
			return _run(e, v, d, delta) if hunt and not high else (0.0 if hunt and d < 7.0 else -1.0)
		kind = "stone"
	var row: Array = FOE[kind]
	if e.has("draw"):
		_face(v, ow.hero_pos - e.pos, delta)
		if kind == "bow":
			_hold(v, ow.hero_pos + Vector3(0, 1.2, 0))
		if ow._t >= float(e.draw):
			e.erase("draw")
			e.shot_at = ow._t + float(row[4]) * randf_range(0.85, 1.25)
			_foe_looses(e, v, kind)
		return 0.0
	if d < NEAR and not high:
		return _run(e, v, d, delta) if hunt else -1.0
	var line: bool = d < float(row[5]) and open(e.pos + Vector3(0, 1.5, 0), ow.hero_pos + Vector3(0, 1.2, 0))
	if line and ow._t >= float(e.get("shot_at", 0.0)) and ow._t >= _next:
		_next = ow._t + BETWEEN
		e.draw = ow._t + float(row[3])
		var c: Color = _def(e.wild, int(e.get("sworn", 0))).color if kind == "cast" else RED
		v.set_walk(0.0)
		v.play(&"cast" if kind == "cast" else &"aim", 1 if kind == "cast" else 0, float(row[3]))
		v.set_tell(c, float(row[3]) * 0.6)
		_sound("tell", -9.0)
		return 0.0
	if line:
		_face(v, ow.hero_pos - e.pos, delta)
		return 0.0
	return _run(e, v, d, delta) if hunt else -1.0


func _face(v: Node3D, to: Vector3, delta: float) -> void:
	v.rotation.y = lerp_angle(v.rotation.y, atan2(-to.x, -to.z), clampf(delta * 10.0, 0.0, 1.0))


func _run(e: Dictionary, v: FighterVisual, d: float, delta: float) -> float:
	if d < 1.6:
		return 0.0
	var way: Vector3 = ow.terrain.steer(e, ow.hero_pos, HUNT * (0.55 if ow._t < float(e.get("slow", 0.0)) else 1.0) * delta)
	if way == Vector3.ZERO:
		return 0.0
	_face(v, way, delta)
	return 1.0


func _foe_looses(e: Dictionary, v: FighterVisual, kind: String) -> void:
	var row: Array = FOE[kind]
	var def := _def(e.wild, int(e.get("sworn", 0)))
	var yaw := v.rotation.y
	var from: Vector3 = e.pos + Vector3(0, _tall(e) * 0.7, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.6
	var at: Vector3 = ow.hero_pos + Vector3(0, 1.1, 0)
	var t := Vector2(at.x - from.x, at.z - from.z).length() / float(row[1])
	# It leads the hero a little: whoever runs straight on may be hit, whoever turns is missed.
	at += Vector3(ow.mover._vel.x, 0, ow.mover._vel.y) * t * 0.6 + Vector3(randf_range(-0.35, 0.35), randf_range(-0.2, 0.2), randf_range(-0.35, 0.35))
	t = maxf(Vector2(at.x - from.x, at.z - from.z).length() / float(row[1]), 0.05)
	var vel := Vector3((at.x - from.x) / t, (at.y - from.y) / t + float(row[2]) * t * 0.5, (at.z - from.z) / t)
	v.play(&"cast" if kind == "cast" else &"shoot", 1 if kind == "stone" else 0, 0.05)
	v.set_tell(Color.BLACK, 0.1)
	_sound("spell_frost" if def.el == "frost" else "spell_fire" if kind == "cast" else "bow_loose" if kind == "bow" else "whoosh", -8.0)
	_launch({"kind": {"bow": "arrow", "cast": "bolt"}.get(kind, "stone"), "p": from, "v": vel, "g": float(row[2]), "dmg": float(def.dmg) * float(row[0]),
		"el": def.el if kind == "cast" else "", "color": def.color, "by": e, "from": from, "full": false})


# ---------------------------------------------------------------- the duel, before and after

## Every frame of a duel (overworld.gd). At its first, the wounds of both sides go into it and the air is cleared.
func in_duel(d: Node) -> void:
	if _duel == d.get_instance_id():
		if _slip_until > d.stats.time and d.p_state == d.PState.READY:
			_slip_until = 0.0
			slip(d)
		return
	_slip_until = 0.0
	_duel = d.get_instance_id()
	_lower()
	clear()
	_put_away()
	if not d.pvp.is_empty():
		return
	d.p_hp = d.player_max_hp * (1.0 - share())
	if warded:
		warded = false
		d.warded = true
	for e in ow.duels._duel_ents:
		var left := clampf(e.get("left", 1.0), 0.01, 1.0)
		if e.node == d.enemy:
			d.e_hp = d.def.max_hp * left
		for o in d.others:
			if o.node == e.node:
				o.hp = o.def.max_hp * left


## The Agility it takes to slip out of this duel: the highest level among those still standing, and two more for each
## beyond the first. -1: no slipping out of this one (the first fight, a quest foe, a boss: only the land's own foes).
func slip_need(d: Node) -> int:
	if off() or d.tutorial or not d._enc.has("wild") or not Land.FOES.has(d._enc.wild) or not d.laws.is_empty():
		return -1
	var most := int(d.foe_level())
	for o in d.others:
		most = maxi(most, int(d.level_of(o.enc)))
	return most + SLIP_EACH * d.others.size()


## Turn and run. It costs a dodge, and a blow that is about to land finds the hero's back.
func slip(d: Node) -> void:
	var need := slip_need(d)
	if need < 0 or d.result != "" or not d.started or d.paused or d.lock >= 0.0 or d.blocking or d.p_state == d.PState.DEAD or d.e_state in [d.EState.INTRO, d.EState.FINISHER, d.EState.DEAD]:
		return
	if Run.skill("agility") < need:
		d.hud.banner("AGILITY %d TO SLIP AWAY" % need, Color(0.7, 0.8, 1.0), 0.9)
		return
	if d.dodge_charges < 1.0:
		d.hud.float_text("WINDED", d.player.get_clash_point() + Vector3(0, 0.6, 0), Color(0.7, 0.8, 1.0))
		return
	if d.p_state != d.PState.READY:
		_slip_until = d.stats.time + 0.6
		return
	d.dodge_charges -= 1.0
	if d.e_state == d.EState.WINDUP and d.e_left() < 0.45:
		d._hurt(d.cur_attack.damage * 0.6, 0, "slip")
		if d.result != "":
			return
	d.player.play(&"dodge", 1 if randf() < 0.5 else -1)
	d.sfx.play("whoosh", -2.0)
	d.hud.banner("SLIPPED AWAY", BONE, 0.5)
	Run.train("agility", 12 + 4 * need)
	if Look.cel():
		fx().land_dust(ow, d.player.global_position, 1.4)
	d._end("fled")


func slip_rect() -> Rect2:
	return Rect2(27, 160, 176, 46)


## The way out, under the hero's plate: bright when the hero is quick enough for these foes.
func draw_slip(h: Control, d: Node) -> void:
	var need := slip_need(d)
	if need < 0:
		return
	var can := Run.skill("agility") >= need
	var r := slip_rect()
	h.draw_rect(r, Color(0.08, 0.07, 0.1, 0.7))
	h.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), RED if can and d.dodge_charges >= 1.0 else Color(1, 1, 1, 0.25))
	var key := "" if Look.touch() else ("L3  " if Look.pad() else "X  ")
	h._text(key + "SLIP AWAY" if can else "SLIP: AGILITY %d" % need, r.position + Vector2(16, 30), 18, BONE if can else Color(1, 1, 1, 0.5), false)


## An arrow crossing a duel, from hand to breast in `secs`.
static func streak(parent: Node3D, from: Vector3, to: Vector3, secs: float) -> void:
	if from.distance_to(to) < 0.1:
		return
	var node := Node3D.new()
	parent.add_child(node)
	_part(node, model("arrow"), _baked()).scale = Vector3.ONE * 1.3
	var line := _part(node, model("trail"), _glow("hero", Color(BONE, 0.6)))
	line.rotation.x = PI * 0.5
	line.scale.y = 1.6
	node.look_at_from_position(from, to, Vector3.UP)
	var tw := node.create_tween()
	tw.tween_property(node, "global_position", to, secs)
	tw.tween_callback(node.queue_free)


func clear() -> void:
	for r in flying:
		_drop(r)
	flying.clear()


## The duel is over (overworld_duels.gd). When the hero slipped away, whoever still stands comes after them with the
## health they had; the hero keeps their wounds too.
func duel_done(d: Node, ents: Array) -> void:
	lost = 0.0
	warded = false
	if d.result != "fled":
		if feel != null:
			feel.returned(ents, d.result == "win")
		for e in ents:
			_forget(e)
			e.erase("left")
		return
	lost = maxf(_max * (1.0 - d.p_hp / maxf(d.player_max_hp, 1.0)), 0.0)
	_hurt_t = ow._t
	var middle := Vector3.ZERO
	var n := 0
	for e in ents:
		if e.node == null:
			continue
		var hp: float = d.e_hp if e.node == d.enemy else -1.0
		for o in d.others:
			if o.node == e.node:
				hp = float(o.hp)
		if hp >= 0.0:
			e.left = clampf(hp / float(_def(e.wild, int(e.get("sworn", 0))).max), 0.01, 1.0)
		e.rest = ow._t + HEAD_START
		e.shot_at = ow._t + HEAD_START + 0.8
		provoke(e, HUNT_SLIP)
		middle += e.pos
		n += 1
	if n == 0:
		return
	# Their back turned, and a few strides gone before anyone moves.
	var away: Vector3 = ow.hero_pos - middle / n
	away = Vector3(away.x, 0, away.z).normalized() if Vector2(away.x, away.z).length() > 0.1 else Vector3(sin(ow.hero_yaw), 0, cos(ow.hero_yaw))
	for i in 12:
		var q: Vector3 = ow.hero_pos + away * 0.4
		if not ow.mover.is_free(q):
			break
		ow.hero_pos = q
	ow.hero_pos.y = Land.walk_height(ow.hero_pos.x, ow.hero_pos.z)
	ow.hero_yaw = atan2(-away.x, -away.z)
	ow.cam_yaw = ow.hero_yaw
	ow.hero.position = ow.hero_pos
	ow.hero.rotation = Vector3(0, ow.hero_yaw, 0)
	ow._last_safe = ow.hero_pos
	ow.mover.reset_motion()
	ow.mover._update_camera(1.0)
	ow.hud.announce("RUN")


# ---------------------------------------------------------------- each frame

func tick(delta: float) -> void:
	if off():
		if held >= 0.0 or not flying.is_empty():
			_lower()
			clear()
		return
	if butts != null:
		butts.frame(delta)
	_st_t -= delta
	if _st_t <= 0.0:
		_st_t = 1.0
		_st = Run.stats()
		_max = float(_st.max_hp)
		if butts == null and ow.is_land and Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(Land.BUTTS.get_center()) < 90.0:
			butts = load("res://scripts/butts.gd").new(self)
	mana = minf(mana + delta * float(_st.get("mana_rate", 4.5)) * 1.8, MANA)
	if knives < KNIVES:
		_knife_t += delta
		if _knife_t >= KNIFE_BACK:
			_knife_t = 0.0
			knives += 1
	if lost > 0.0 and ow._t - _hurt_t > REST and not hunted():
		lost = maxf(lost - _max * MEND * delta, 0.0)
	_flash = maxf(_flash - delta * 2.0, 0.0)
	for s in _said:
		s.t += delta
	_said = _said.filter(func(s): return s.t < 1.1)
	if held >= 0.0:
		_draw_bow(delta)
	if feel != null:
		var was: float = feel.side
		feel.tick(delta)
		if ow.is_land:
			feel.shoves(delta)
		if feel.side > 0.0 or was > 0.0:
			ow.cam.h_offset = lerpf(ow.cam.h_offset, 0.0, feel.side)
			_narrow(feel.narrow(clampf(held / _stat("draw"), 0.0, 1.0)))
	_side = move_toward(_side, 1.0 if held >= 0.0 and not _by_hand else 0.0, delta * 5.0)
	if _side > 0.0:
		var ease_ := smoothstep(0.0, 1.0, _side)
		ow.cam.h_offset = lerpf(ow.cam.h_offset, 1.1, ease_)
		_narrow(1.0 - 0.14 * ease_)
	var up: Array = []
	for r in flying.duplicate():
		if _down or ow.duel != null:
			return
		if _fly(r, delta):
			up.append(r)
		else:
			_drop(r)
	if not _down:
		flying = up
	if marks > 0:
		tricks().tick(self, delta)
	_gift()
	_put_away()
	for s in stuck.duplicate():
		var near: bool = not s.theirs and Vector2(s.p.x - ow.hero_pos.x, s.p.z - ow.hero_pos.z).length() < 1.6 and s.p.y > ow.hero_pos.y - 1.2 and s.p.y < ow.hero_pos.y + 3.2
		if near and _ranged() != "throwing_knives":
			Run.add_mat("arrow", 1)
			Run.xp_log.append("Arrow")
			_sound("pickup", -8.0)
		if near or ow._t > float(s.until):
			_unstick(s)
			stuck.erase(s)


## The view closes in while the bow is drawn (the land's camera sets its angle anew every frame).
func _narrow(k: float) -> void:
	ow.cam.fov *= k


## Everybody has a bow once the first fight is over: a hero who owns none finds this one, one time. One who has a bow and
## few arrows (most saves from before arrows could be seen going) finds a quiver, one time.
func _gift() -> void:
	if ow._bot != "" or not Run.data.tutorial_done or Run.data.flags.has("quiver") or ow.hud.screen != "" or ow._t < 4.0:
		return
	Run.data.flags["quiver"] = true
	if Run.data.flags.has("reed_bow") or Run.data.inventory.any(func(id): return Items.is_bow(id)):
		Run.data.flags.get_or_add("reed_bow", "had")
		if _ranged() == "":
			_take_up()
		if Run.mat("arrow") < QUIVER:
			Run.add_mat("arrow", QUIVER - Run.mat("arrow"))
			Run.captions.append("Someone has filled your quiver to %d. The note says: 'You do know you have a bow?'" % QUIVER)
		Run.save()
		return
	Run.data.flags["reed_bow"] = "given"
	Run.add_item("reed_bow")
	Run.add_mat("arrow", 20)
	if _ranged() == "":
		Run.equip("reed_bow")
	Run.captions.append("Someone has left a reed bow and 20 arrows where you would trip on them. The note says: 'Pointy end first.'")
	Run.save()


func _draw_bow(delta: float) -> void:
	# Let go while a page was open: nothing is loosed.
	if not _free() or _by_hand and _touch == -1 and not Input.is_key_pressed(KEY_R) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_lower()
		return
	held += delta
	ow.look_cool = 1.0
	if _by_hand:
		aim = feel.centre()
	var k := clampf(held / _stat("draw"), 0.0, 1.0)
	var to := _target()
	var yaw := atan2(-(to.x - ow.hero_pos.x), -(to.z - ow.hero_pos.z))
	# The body is turned to the aim, whichever way the feet go (the land turns it to the feet anew each frame).
	feel.yaw = lerp_angle(feel.yaw if _by_hand else ow.hero.rotation.y, yaw, clampf(delta * 18.0, 0.0, 1.0))
	ow.hero.rotation.y = feel.yaw
	if _still():
		ow.hero_yaw = yaw
	if _ranged() != "throwing_knives":
		_hold(ow.hero, to)
	# Where this shot would come down, for those who keep the guides on.
	_mark_t -= delta
	if Run.data.assist and _mark_t <= 0.0:
		_mark_t = 0.05
		_mark = _lands(_hand(), (to - _hand()).normalized() * _stat("speed") * lerpf(0.35, 1.0, strength(k)), _stat("drop"))


func _lands(p: Vector3, v: Vector3, g: float) -> Vector3:
	var near := _along(p, p + v * 1.5)
	for i in 50:
		v.y -= g * 0.03
		p += v * 0.03
		if _in(p, near):
			return p
		for e in ow.ents:
			if e.type in ["foe", "beast"] and e.node != null and absf(p.x - e.pos.x) < 0.7 and absf(p.z - e.pos.z) < 0.7 and p.y > e.pos.y and p.y < e.pos.y + _tall(e):
				return p
	return Vector3.INF


# ---------------------------------------------------------------- the picture

func _sound(what: String, db: float, pitch := 1.0) -> void:
	if ow.sfx != null:
		ow.sfx.play(what, db, 0.08, pitch)


func _say(at: Vector3, text: String, c: Color) -> void:
	_said.append({"p": at, "text": text, "c": c, "t": 0.0})


func _tell_once(id: String, text: String) -> void:
	if text != "" and ow._t - float(_told.get(id, -99.0)) > 25.0:
		_told[id] = ow._t
		Run.captions.append(text)


## The touch buttons: the bow, and the spell under it.
func _seal(h: WorldHud, i := 0) -> Rect2:
	return Rect2(h.size.x - 210 - i * 150, h.size.y - 370 - i * 180, 130, 130)


func _bar(h: WorldHud) -> Rect2:
	return Rect2(h.size.x * 0.5 - 75, h.size.y - 36, 220, 12)  # between the keys' strip and the arrows


func draw(h: WorldHud) -> void:
	if off():
		return
	var s := h.size
	for e in ow.ents:
		if e.type != "foe" or e.node == null or not (e.has("left") or hunts(e)):
			continue
		var wp: Vector3 = e.pos + Vector3(0, _tall(e) + 0.35, 0)
		if wp.distance_to(ow.hero_pos) > 45.0 or ow.cam.is_position_behind(wp):
			continue
		var c: Vector2 = ow.cam.unproject_position(wp)
		_box(Rect2(c.x - 34, c.y + 6, 68, 9), Color(0.08, 0.07, 0.1, 0.85))
		_box(Rect2(c.x - 32, c.y + 8, 64.0 * clampf(e.get("left", 1.0), 0.0, 1.0), 5), RED if hunts(e) else GOLD)
	for r in flying:
		_draw_shot(h, r)
	if _flash > 0.0 and not bool(Run.data.get("calm", false)):
		for i in 4:
			var edge := Color(RED, 0.35 * _flash * (1.0 - i * 0.22))
			var o := Rect2(Vector2.ZERO, s).grow(4.5 - i * 9.0)
			_box(Rect2(o.position, Vector2(o.size.x, 9)), edge)
			_box(Rect2(o.position.x, o.end.y - 9, o.size.x, 9), edge)
			_box(Rect2(o.position.x, o.position.y + 9, 9, o.size.y - 18), edge)
			_box(Rect2(o.end.x - 9, o.position.y + 9, 9, o.size.y - 18), edge)
	if _flash > 0.0 and _from_dir != Vector3.ZERO:
		# Which way it came from.
		var a := angle_difference(ow.cam_yaw, atan2(-_from_dir.x, -_from_dir.z))
		var way := Vector2(-sin(a), -cos(a))
		var c2 := s * 0.5 + way * 150.0
		var side := way.orthogonal() * 20.0
		_fan(PackedVector2Array([c2 + way * 26.0, c2 + side, c2 - side]), Color(RED, 0.85 * _flash))
	if lost > 0.0:
		var b := _bar(h)
		_box(b.grow(4.0), Color(0.08, 0.07, 0.1, 0.85))
		var left := clampf(1.0 - lost / _max, 0.0, 1.0)
		_box(Rect2(b.position, Vector2(b.size.x * left, b.size.y)), RED if left < 0.35 else BONE)
	if Look.touch():
		_draw_seals(h)
	_flush(h)
	if butts != null:
		butts.draw(h)
	if not rings.is_empty():
		tricks().draw(self, h)
	for w in _said:
		if not ow.cam.is_position_behind(w.p):
			h._text(w.text, ow.cam.unproject_position(w.p) - Vector2(0, w.t * 46.0), 26, Color(w.c, clampf(2.2 - w.t * 2.0, 0.0, 1.0)))
	if lost > 0.0 and int(Run.data.potions) > 0:
		var f := _bar(h)
		h._text("TAP: FLASK" if Look.touch() else "LT  FLASK" if Look.pad() else "Q  FLASK", Vector2(f.end.x + 64, f.end.y), 16, BONE)
	_draw_hands(h, s)


## A shot's stroke of colour, over the land's own picture: a region drained of its colour (BOOOKINESS) would grey it, and an
## arrow far off is thinner than a pixel. A foe's flies only where it had a clear line, so little stands before it.
func _draw_shot(h: WorldHud, r: Dictionary) -> void:
	var p: Vector3 = r.p
	var tail: Vector3 = p - (r.v as Vector3).normalized() * minf((r.v as Vector3).length() * 0.075, p.distance_to(r.from))
	if ow.cam.is_position_behind(p) or ow.cam.is_position_behind(tail):
		return
	var a: Vector2 = ow.cam.unproject_position(p)
	var b: Vector2 = ow.cam.unproject_position(tail)
	var size := clampf(h.size.y * 0.9 / maxf(ow.cam.global_position.distance_to(p), 1.0), 6.0, 90.0)
	var foes: bool = not (r.by as Dictionary).is_empty()
	if r.kind == "bolt":
		var c: Color = Items.ELEMENT_COLORS.get(r.el, r.get("color", Color(0.7, 0.4, 1.0)))
		for i in range(5, -1, -1):
			var q: Vector2 = a.lerp(b, i * 0.22)
			var w := size * (0.44 - 0.06 * i)
			_disc(q, w + 3.0, Color("#171316"))
			_disc(q, w, c.lightened(0.0 if i > 0 else 0.1))
		_disc(a, size * 0.2, Color(1, 0.97, 0.9))
	else:
		var n: Vector2 = (a - b).orthogonal().normalized() * size * 0.07
		if a.distance_to(b) > 2.0 and n.length() > 0.1:
			_fan(PackedVector2Array([b, a + n * 1.9, a - n * 1.9]), Color(0.09, 0.07, 0.09, 0.8))
			_fan(PackedVector2Array([b, a + n, a - n]), RED if foes else r.get("tint", BONE))
	if foes:
		_ring(a, minf(size * 0.6 + 9.0, 40.0), 1.0, 2.5, Color(RED, 0.8))


## The seals of the bow and the spell, under a thumb.
func _draw_seals(h: WorldHud) -> void:
	var on := [_ranged() != "", str(Run.data.equipped.get("spell", "")) != ""]
	for i in 2:
		if on[i]:
			var c := _seal(h, i).get_center()
			_disc(c, 60.0, Color(0, 0, 0, 0.4))
			if i == 0:
				_ring(c, 60.0, 1.0, 3.0, GOLD if ammo() > 0 else Color(1, 1, 1, 0.3))
			else:
				_ring(c, 60.0, mana / MANA, 4.0, Color(0.6, 0.75, 1.0))


## The plain shapes above are gathered and drawn in one go: each circle or polygon of a canvas is a draw call of its own, and
## one spell in the air was thirteen of them (the ruins on a phone, docs/PERF_BUDGET.md).
var _pts := PackedVector2Array()
var _cols := PackedColorArray()
var _tris := PackedInt32Array()


func _fan(points: PackedVector2Array, c: Color) -> void:
	var n := _pts.size()
	_pts.append_array(points)
	for i in points.size():
		_cols.append(c)
	for i in range(2, points.size()):
		_tris.append_array([n, n + i - 1, n + i])


func _box(r: Rect2, c: Color) -> void:
	_fan(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), c)


func _disc(at: Vector2, r: float, c: Color) -> void:
	var points := PackedVector2Array()
	for i in 20:
		points.append(at + Vector2.from_angle(TAU * i / 20.0) * r)
	_fan(points, c)


## A ring from the top round, `share` of the whole way.
func _ring(at: Vector2, r: float, share_: float, wide: float, c: Color) -> void:
	var n := maxi(ceili(32 * share_), 1)
	for i in n:
		var a := Vector2.from_angle(-PI * 0.5 + TAU * share_ * i / n)
		var b := Vector2.from_angle(-PI * 0.5 + TAU * share_ * (i + 1) / n)
		_fan(PackedVector2Array([at + a * (r - wide * 0.5), at + a * (r + wide * 0.5), at + b * (r + wide * 0.5), at + b * (r - wide * 0.5)]), c)


func _flush(h: WorldHud) -> void:
	if not _tris.is_empty():
		RenderingServer.canvas_item_add_triangle_array(h.get_canvas_item(), _tris, _pts, _cols)
	_pts.clear()
	_cols.clear()
	_tris.clear()


func _draw_hands(h: WorldHud, s: Vector2) -> void:
	var id := _ranged()
	var spell := str(Run.data.equipped.get("spell", ""))
	if Look.touch():
		if id != "":
			var c := _seal(h).get_center()
			h._text("BOW" if id != "throwing_knives" else "KNIFE", c + Vector2(0, 4), 22, Color.WHITE)
			h._text(str(ammo()), c + Vector2(0, 30), 18, BONE)
		if spell != "":
			var c3 := _seal(h, 1).get_center()
			h._text("SPELL", c3 + Vector2(0, 8), 20, Color(1, 1, 1, 1.0 if mana >= MANA else 0.45))
	else:
		var y := s.y - 26.0
		if id != "":
			h._text("HOLD %s   %s  %d" % ["RT" if Look.pad() else "RIGHT MOUSE", "KNIVES" if id == "throwing_knives" else "BOW", ammo()], Vector2(s.x - 340, y), 17, BONE if ammo() > 0 else Color(1, 0.5, 0.45), false)
			y -= 26.0
		if spell != "" and (not Look.pad() or pad_spell()):
			h._text(("RB   %s" if Look.pad() else "F   %s") % (str(Items.info(spell).name).to_upper() + ("" if mana >= MANA else "  %d%%" % int(mana))), Vector2(s.x - 340, y), 17, BONE if mana >= MANA else Color(1, 1, 1, 0.5), false)
	if feel != null:
		feel.draw(h)
	if held < 0.0:
		return
	var k := clampf(held / _stat("draw"), 0.0, 1.0)
	# The aim: four brush ticks that close as the bow comes to full draw, gold when it is there.
	var col := GOLD if k >= 1.0 else BONE
	var gap := lerpf(30.0, 9.0, k)
	for i in 4:
		var dir := Vector2.RIGHT.rotated(i * PI * 0.5)
		h.draw_line(aim + dir * gap, aim + dir * (gap + 14.0), Color(0, 0, 0, 0.6), 6.0)
		h.draw_line(aim + dir * gap, aim + dir * (gap + 14.0), col, 3.0)
	h.draw_arc(aim, 34.0, -PI * 0.5, -PI * 0.5 + TAU * k, 40, Color(col, 0.8), 3.0, true)
	if Run.data.assist and _mark != Vector3.INF and not ow.cam.is_position_behind(_mark):
		var m: Vector2 = ow.cam.unproject_position(_mark)
		h.draw_circle(m, 6.0, Color(0, 0, 0, 0.55))
		h.draw_circle(m, 4.0, RED)

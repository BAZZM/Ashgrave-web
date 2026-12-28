extends RefCounted
## Elflamps (docs/ELFLAMPS.md): slender trees along the country roads that arch over the path like street lamps and hang
## glass drops from their curls. They stand dark until the hero lights them with magic: stand close, take the prompt and
## draw the road's sign, a few strokes with the walking keys, a swipe or the stick. Every road (WAYS) has one sign, so it
## is learnt once and drawn from memory further on. A lit one stays lit (the save's `elflamps`), pays Sorcery, and no wild
## foe comes for a hero who stands in its light. With the last one of a road lit the light runs along it, once, and pays.
##
## They are jade, the colour kept for magic, and have nothing to do with BOOOKINESS: its lanterns are amber, go out and
## come back with the region (land/heal.gd); these are the player's own work and only ever go from dark to lit.
##
## In the east's pack (tools/build.py EAST_FILES), because the core pack is full; overworld.gd makes one when the land is
## played and calls `frame`. Drawn as one batch each of trees, lights and halos round the hero, and one mesh of pools.
## Test and pictures: elflamp_bot.gd (check `elflamps`); `--elflamps=lit` lights them all for a session, unsaved.

const Kit := preload("res://scripts/overworld_kit.gd")
const Look := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")
const InkUi := preload("res://scripts/ink_ui.gd")

## [key in the save, name, its sign (L R U D), the trees: x, z, turn in degrees (the arm toward the road)]. The places were
## found by elflamp_bot.gd (`--elf-survey`) on the built land, clear of everything that stands there. The save counts them
## by number: add at the end of a row, never in the middle.
const WAYS := [
	["tower", "The tower road", "UUD", [[4, -32, -90], [-4, -61, 90], [4, -86, -90], [-4.5, -119, 90], [4, -167, -90], [-4.5, -196, 90]]],
	["delf", "The Delf road", "LRU", [[56.5, 2.3, -162], [70.1, 1, 180], [103.1, -8.7, 23]]],
	["gibbet", "The Gibbet Wood road", "RUR", [[-51.8, 13.7, 169], [-76.7, 0.6, -11], [-104.7, 3.1, 169], [-123.7, -8.8, -11]]],
	["mire", "The Mirefen road", "DLD", [[-24, 78.6, 90], [-33.1, 89.3, 39], [-50.7, 113.7, -141], [-83.1, 129.3, 39]]],
	["lake", "The lake road", "LLR", [[41, 59.3, 144], [45.9, 84.8, 157], [77.4, 92.8, -52]]],
	["ruins", "The Kingsrubble road", "URDL", [[122.6, -22.3, 85], [133.2, -54.6, -95], [127.4, -82.1, 85], [134.5, -115.1, -84], [121.9, -141, 96], [128.7, -162.8, -84]]],
	["toffley", "The Toffley road", "RLUR", [[133.7, 0.6, 132], [157.7, 15.4, -48], [175.3, 35.9, 154], [203.1, 40.6, -26], [226.5, 54.9, 167], [254.2, 52.3, -5], [280.4, 62.7, 175], [305.9, 56.6, -3], [334.1, 66.5, 174], [369.8, 62.4, -6], [376, 86.4, 126], [392.9, 109.9, -86]]],
	["pilgrim", "The pilgrims' road", "UDUL", [[329.6, -38.7, -77], [315.5, -63.1, 103], [310.7, -89.9, -59], [293.1, -104, 120]]],
	["mill", "The mill road", "DRRU", [[341.2, -21.8, 171], [368.9, -26.8, -4], [395.6, -18, 180], [410, -9.4, -90]]],
	["crag", "The crag road", "LURUD", [[438.8, -17.1, 165], [467, -17.9, -15], [489.8, -0.8, 159]]],
	["drove", "The drove road", "RDLDR", [[441.4, -35.5, -96], [436.5, -63.4, 81], [448.8, -88.7, -99], [442, -116.3, 90], [451.4, -142.8, -96]]],
	["moor", "The moor road", "ULDRU", [[403, 134.5, 169], [427, 144.4, -90], [416.2, 161.6, 28], [396.2, 181.4, -152], [368.7, 187.2, 28]]],
]

## Nora's lamp: a sapling in Ballusbag, once her seed is planted (quests_elf.json, elf_wick; its flag says at which spot).
## A row like those of WAYS, after the last of them; it is lit, saved and drawn the same, and is on no road.
const SEED := 12
const SEED_ROW := ["seed", "Nora's lamp", "UUDDLRLR"]
const SEED_AT := {"gate": [40, 7.5, -157], "hearth": [-5, 15, 35]}
const SEED_SIZE := 0.62

const REACH := 3.4        # how near the trunk its sign can be drawn
const SAFE_R := 9.0       # no foe comes for a hero this near a lit one
const POOL := 4.6         # the light on the ground
const GIRTH := 0.4
const SWIPE := 44.0       # HUD pixels of a finger's stroke
const XP_TREE := 12
const XP_WAY := 60
const PAY_TREE := 15      # garlic for each tree of a road, when its last is lit
const PAY_ALL := 1000
const FLY := 0.4          # seconds the light takes from hand to tree
const RUN := 45.0         # metres a second the light runs along a finished road

const BARK := Color("#A9B4CC")
const BARK_LOW := Color("#69768F")
const LIT := Color(0.42, 1.0, 0.8)
const DARK := Color(0.27, 0.35, 0.42)
## The five drops, where they hang.
const DROPS := [Vector3(0, 5.2, 2.05), Vector3(-1.72, 4.3, 0.2), Vector3(1.58, 5.0, -0.1), Vector3(-0.7, 4.55, -0.15), Vector3(0, 6.05, 0.75)]

var _mesh: ArrayMesh
var _light: ArrayMesh
var _halo: ArrayMesh

var ow: Overworld
var ents: Array = []        # the dark ones near the hero, for interaction (type "elflamp")
var at := {}                # the entry whose sign is being drawn; empty: none
var drawn := 0              # strokes of it done
var _near: Array = []       # [way, number, foot, turn] of those drawn now
var _root: Node3D
var _lights: MultiMesh
var _halos: MultiMesh
var _spot := Vector2.INF    # where the hero was when they were last gathered
var _glow := {}             # "way:number" -> 0 to 1 while one lights up
var _fly := {}              # the light on its way: {node, from, to, t, key}
var _run := {}              # the light running along a finished road: {way, t}
var _finger := -1
var _from := Vector2.ZERO
var _rest := false          # the stick was let go since the last stroke
var _began := 0
var _beat := 0
var _bad := 0.0
var _all := false
var _sown := "?"            # where Nora's seed is planted, as last seen
var _signs := 0             # strokes seen (the robot's count)


func _init(world: Overworld) -> void:
	ow = world
	_all = "--elflamps=lit" in OS.get_cmdline_user_args()
	_root = Node3D.new()
	_root.name = "Elflamps"
	ow.add_child(_root)


# ---------------------------------------------------------------- what is lit

static func way_of(way: int) -> Array:
	if way < SEED:
		return WAYS[way]
	var at_: Variant = SEED_AT.get(str(Run.data.flags.get("elf_wick", "")))
	return SEED_ROW + [[at_] if at_ != null else []]


static func row(way: int) -> Array:
	return (Run.data.get("elflamps", {}) as Dictionary).get(way_of(way)[0], [])


## A saved number comes back from the browser as a float.
static func _has(list: Array, i: int) -> bool:
	return list.has(i) or list.has(float(i))


func lit(way: int, i: int) -> bool:
	return _all or _has(row(way), i)


## Whether a tree stands at all: not where the player's camp or homestead is.
func _stands(p: Vector2) -> bool:
	if ow.clan != null and ow.clan.home(Vector3(p.x, 0, p.y)):
		return false
	return ow.build == null or (ow.build.solids_near(p.x, p.y) as Array).is_empty()


## [lit, standing] of a road.
func count(way: int) -> Array:
	var n := 0
	var of := 0
	for i in (way_of(way)[3] as Array).size():
		var t: Array = way_of(way)[3][i]
		if lit(way, i):
			n += 1
			of += 1
		elif _stands(Vector2(t[0], t[1])):
			of += 1
	return [n, of]


## Whether a spot is in the light of a lit one: foes leave a hero alone there (overworld_interact.gd).
func safe(p: Vector3) -> bool:
	for n: Array in _near:
		if Vector2(n[2].x - p.x, n[2].z - p.z).length() < SAFE_R and lit(n[0], n[1]):
			return true
	return false


# ---------------------------------------------------------------- every frame

func frame(delta: float) -> void:
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var sown := str(Run.data.flags.get("elf_wick", ""))
	if sown != _sown:
		if _sown != "?" and sown != "":  # planted just now: the land about it is built already
			var p := Vector2(SEED_AT[sown][0], SEED_AT[sown][1])
			var ch: Dictionary = ow._chunks.get(ow.terrain._chunk_of(Vector3(p.x, 0, p.y)), {})
			if ch.has("elf"):
				ch.obstacles.append(Vector3(p.x, p.y, GIRTH))
		_sown = sown
		_spot = Vector2.INF
	_solid()
	if here.distance_to(_spot) > 12.0:
		_gather(here)
	if not at.is_empty():
		var now := Time.get_ticks_msec()
		if now - _beat > 2500 and _beat > 0 or ow.hud.screen != "" or here.distance_to(Vector2(at.pos.x, at.pos.z)) > REACH + 1.5:
			stop()  # a fight, a page or a shove came between
		else:
			_beat = now
			var v: Vector2 = ow.stick
			if v.length() < 0.3:
				_rest = true
			elif v.length() > 0.62 and _rest:
				_rest = false
				stroke(_way(v))
	_bad = maxf(0.0, _bad - delta * 2.5)
	if not _fly.is_empty():
		_fly.t += delta / FLY
		var k := minf(_fly.t, 1.0)
		(_fly.node as Node3D).position = (_fly.from as Vector3).lerp(_fly.to, k * k) + Vector3(0, sin(k * PI) * 1.1, 0)
		if k >= 1.0:
			(_fly.node as Node).queue_free()
			_glow[_fly.key] = 0.0
			_fly = {}
			_pools()
	var busy := not _glow.is_empty()
	for key: String in _glow.keys():
		_glow[key] += delta * 1.4
		if _glow[key] >= 1.0:
			_glow.erase(key)
	if not _run.is_empty():
		busy = true
		_run.t += delta
		if _run.t * RUN > 420.0:
			_run = {}
	if busy:
		_paint()


## How far off they are drawn.
static func _far() -> float:
	var m := float(Run.Quality.value(Run.quality_level(), "clutter_m", 0.0))
	return m + 14.0 if m > 0.0 else 130.0


## The trunks stand in the way, like any tree's: told to each chunk once, as it comes.
func _solid() -> void:
	for k: Vector2i in ow._chunks:
		var ch: Dictionary = ow._chunks[k]
		if ch.has("elf"):
			continue
		ch.elf = true
		var box := Rect2(ch.origin, Vector2(Land.CHUNK, Land.CHUNK))
		for w in SEED + 1:
			for t: Array in way_of(w)[3]:
				if box.has_point(Vector2(t[0], t[1])) and _stands(Vector2(t[0], t[1])):
					ch.obstacles.append(Vector3(t[0], t[1], GIRTH))


# ---------------------------------------------------------------- drawing its sign

## The prompt was taken by a dark one (overworld_interact.gd).
func begin(e: Dictionary) -> void:
	at = e
	drawn = 0
	_rest = false
	_finger = -1
	_began = Time.get_ticks_msec()
	_beat = _began
	ow.mover.reset_motion()
	var to: Vector3 = e.pos - ow.hero_pos
	ow.hero_yaw = atan2(-to.x, -to.z)
	Sfx.ui("ui_open")


func stop() -> void:
	at = {}
	drawn = 0
	_finger = -1


static func _way(v: Vector2) -> String:
	if absf(v.x) > absf(v.y):
		return "R" if v.x > 0.0 else "L"
	return "D" if v.y > 0.0 else "U"


## One stroke of the sign. A wrong one begins it again.
func stroke(d: String) -> void:
	if at.is_empty():
		return
	_signs += 1
	var sign_: String = way_of(at.way)[2]
	if d != sign_[drawn]:
		drawn = 0
		_bad = 1.0
		Sfx.ui("spell_hush")
		return
	drawn += 1
	Sfx.ui("whoosh")
	if drawn == sign_.length():
		_cast()


func _cast() -> void:
	var e := at
	stop()
	ow.hero.play(&"cast", 0, 0.05)
	Sfx.ui("spell_ward")
	var way: int = e.way
	if not Run.data.has("elflamps"):
		Run.data["elflamps"] = {}
	var now: Array = row(way).duplicate()
	if not _has(now, e.number):
		now.append(e.number)
	Run.data.elflamps[way_of(way)[0]] = now
	Run.train("sorcery", XP_TREE)
	var key := "%d:%d" % [way, e.number]
	if not _fly.is_empty():
		(_fly.node as Node).queue_free()
	var orb := Kit._part(_root, halo_mesh(), Vector3.ZERO, _halo_mat())
	orb.scale = Vector3.ONE * 0.7
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hand: Vector3 = ow.hero_pos + Vector3(0, 1.5, 0) + Vector3(-sin(ow.hero_yaw), 0, -cos(ow.hero_yaw)) * 0.6
	orb.position = hand
	_fly = {"node": orb, "from": hand, "to": e.pos + Vector3(0, 3.4, 0), "t": 0.0, "key": key}
	_glow[key] = -9.0  # dark until the light has come
	_spot = Vector2.INF  # it is no longer one to light
	var c := count(way)
	print("ELFLAMP lit way=%s n=%d of=%d" % [way_of(way)[0], c[0], c[1]])
	if c[0] < c[1]:
		Run.captions.append("The elflamp wakes. %s: %d of %d lit." % [way_of(way)[1], c[0], c[1]])
	else:
		_finish(way)
	Quests.sync()  # a quest may have been waiting for it (step `elf`)
	Run.save()


## The last of a road: the light runs along it. Paid once, whatever is built or cleared there later.
func _finish(way: int) -> void:
	_run = {"way": way, "t": -FLY - 0.5}
	if way == SEED:  # hers: the light runs out from it through every lamp there is
		ow.hud.announce("Nora's lamp is lit")
		Sfx.ui("quest")
		return
	var paid: Array = Run.data.elflamps.get("paid", [])
	if way_of(way)[0] in paid:
		return
	paid.append(way_of(way)[0])
	Run.data.elflamps["paid"] = paid
	var pay: int = PAY_TREE * (way_of(way)[3] as Array).size()
	Run.data.gold += pay
	Run.train("sorcery", XP_WAY)
	ow.hud.announce("%s is lit" % way_of(way)[1])
	Sfx.ui("quest")
	Run.captions.append("Every elflamp on %s is lit. Folk who walk it leave you %d garlic. %d of %d roads." % [way_of(way)[1], pay, paid.size(), WAYS.size()])
	if paid.size() == WAYS.size():
		Run.data.gold += PAY_ALL
		Run.captions.append("There is not a dark road left in the land. %d garlic, and nobody will ever let you pay for a pint again." % PAY_ALL)


## Every key, finger and drag while a sign is being drawn is the sign's (world_hud.gd). True: taken.
func input(event: InputEvent) -> bool:
	if at.is_empty():
		return false
	if event is InputEventKey:
		if not event.pressed:
			return false
		if not event.echo:
			match event.keycode:
				KEY_W, KEY_UP: stroke("U")
				KEY_S, KEY_DOWN: stroke("D")
				KEY_A, KEY_LEFT: stroke("L")
				KEY_D, KEY_RIGHT: stroke("R")
				KEY_E, KEY_ENTER, KEY_ESCAPE: stop()
		return true
	if event is InputEventScreenTouch:
		if event.pressed:
			_finger = event.index
			_from = event.position
			return true
		if event.index != _finger:
			return false  # one that was down before the sign: the HUD lets go of it
		_finger = -1
		if event.position.distance_to(_from) < 12.0 and _from != Vector2.INF and Time.get_ticks_msec() - _began > 350:
			stop()  # a tap
		return true
	if event is InputEventScreenDrag:
		if event.index == _finger and _from != Vector2.INF and event.position.distance_to(_from) > SWIPE:
			var d := _way(event.position - _from)
			_from = Vector2.INF  # one stroke to a swipe
			stroke(d)
		return true
	return false


## The sign on a slip of paper over the prompt's place (world_hud_explore.gd).
func draw(h: WorldHud) -> void:
	if at.is_empty():
		return
	var sign_: String = way_of(at.way)[2]
	var s := h.size
	var gap := 74.0
	var wide := gap * sign_.length() + 44.0
	var mid := Vector2(s.x * 0.5 + sin(_bad * 34.0) * 9.0 * _bad, s.y * 0.7)
	InkUi.slip(h, Rect2(mid - Vector2(wide * 0.5, 48.0), Vector2(wide, 96.0)))
	h._text(("%s's sign" % way_of(at.way)[1]) if at.way != SEED else "Nora's sign", mid + Vector2(0, -64), 20, Color.WHITE)
	for i in sign_.length():
		var p := mid + Vector2((i - (sign_.length() - 1) * 0.5) * gap, 0)
		if i < drawn:
			InkUi.glow(h, p, 36.0)
		_arrow(h, p, sign_[i], 30.0 if i != drawn else 33.0 + 2.0 * sin(h._clock * 6.0), Color("#1B8F6C") if i < drawn else InkUi.RED if _bad > 0.0 else InkUi.INK if i == drawn else Color(InkUi.INK, 0.42))
	h._text("Swipe the strokes. Tap to leave it." if Look.touch() else Look.keyed("Draw it with the walking keys, or drag. [{E}] to leave it."), mid + Vector2(0, 78), 17, Color(1, 1, 1, 0.85))


## One brush stroke with a head, `r` its half length.
func _arrow(h: WorldHud, p: Vector2, d: String, r: float, col: Color) -> void:
	var turn: float = {"R": 0.0, "D": PI * 0.5, "L": PI, "U": -PI * 0.5}[d]
	for part: Array in [[Vector2(-1.0, -0.09), Vector2(-0.8, -0.2), Vector2(0.2, -0.15), Vector2(0.2, 0.15), Vector2(-0.7, 0.13)],
			[Vector2(0.05, -0.62), Vector2(0.5, -0.32), Vector2(1.0, 0.0), Vector2(0.5, 0.3), Vector2(0.08, 0.6), Vector2(0.22, 0.0)]]:
		var pts := PackedVector2Array()
		for q: Vector2 in part:
			pts.append(p + (q * r).rotated(turn))
		h.draw_colored_polygon(pts, col)


## Whether an open quest wants a road lit: its trees are on the map before the first of them is.
static func _asked(key: String) -> bool:
	return Quests.ids().any(func(id: String) -> bool: return Quests.active(id) and Quests.step(id).get("way", "") == key)


static func _size(n: Array) -> float:
	return SEED_SIZE if n[0] == SEED else 1.0


## Whether any is lit (the map's key).
func begun() -> bool:
	return _all or WAYS.any(func(w: Array) -> bool: return not (Run.data.get("elflamps", {}) as Dictionary).get(w[0], []).is_empty())


## On the land's map: every road's trees near which the hero has lit at least one, lit ones jade and dark ones ink.
func marks(pen: Variant, area: Rect2, to_map: Callable) -> void:
	for w in SEED + 1:
		if not _all and row(w).is_empty() and not _asked(way_of(w)[0]):
			continue
		for i in (way_of(w)[3] as Array).size():
			var p: Vector2 = to_map.call(way_of(w)[3][i][0], way_of(w)[3][i][1])
			if area.has_point(p):
				pen.dot(p, 4.2, InkUi.INK)
				pen.dot(p, 2.8, InkUi.JADE if lit(w, i) else Color("#8C857A"))


# ---------------------------------------------------------------- drawing the trees

## The trees round the hero, drawn anew when they have walked on.
func _gather(here: Vector2) -> void:
	_spot = here
	var far := _far()
	_near = []
	ents = []
	for w in SEED + 1:
		var list: Array = way_of(w)[3]
		for i in list.size():
			var p := Vector2(list[i][0], list[i][1])
			if p.distance_to(here) > far or not _stands(p):
				continue
			var foot := Vector3(p.x, Land.height(p.x, p.y), p.y)
			_near.append([w, i, foot, deg_to_rad(list[i][2])])
			if not lit(w, i):
				ents.append({"id": "elf_%d_%d" % [w, i], "type": "elflamp", "way": w, "number": i, "pos": foot, "label": "Elflamp", "height": 2.6})
	for c in _root.get_children():
		if _fly.is_empty() or c != _fly.node:
			_root.remove_child(c)
			c.queue_free()
	_lights = null
	_halos = null
	if not _near.is_empty():
		var trees := _batch(tree_mesh(), Kit.baked_mat(), _near.size(), false)
		if not Look.lean() and Look.cel():
			trees[0].material_overlay = Mats.shaded("celhull", {"width": 0.03, "far_k": 4.0}, "look|hull|props")
		_lights = _batch(light_mesh(), _light_mat(), _near.size(), true)[1]
		_halos = _batch(halo_mesh(), _halo_mat(), _near.size() * DROPS.size(), true)[1]
		for n in _near.size():
			var xf := Transform3D(Basis(Vector3.UP, _near[n][3]).scaled(Vector3.ONE * _size(_near[n])), _near[n][2] - Vector3(0, 0.12, 0))
			trees[1].set_instance_transform(n, xf)
			_lights.set_instance_transform(n, xf)
			for d in DROPS.size():
				_halos.set_instance_transform(n * DROPS.size() + d, Transform3D(Basis.from_scale(Vector3.ONE * (1.0 if d == 0 else 0.72)), xf * (DROPS[d] - Vector3(0, 0.42, 0))))
		if Kit.dressed():
			Kit.dress().thin_near(trees[0])
		_paint()
		_pools()
	ow._collect_ents()
	if not Run.data.get("elflamps", {}).has("told") and not ents.is_empty():
		for e: Dictionary in ents:
			if Vector2(e.pos.x, e.pos.z).distance_to(here) < 22.0:
				if not Run.data.has("elflamps"):
					Run.data["elflamps"] = {}
				Run.data.elflamps["told"] = 1
				Run.captions.append("That tree by the road is an elflamp, gone dark. Stand under it and draw its sign to wake it.")
				break


func _batch(m: Mesh, mat: Material, n: int, coloured: bool) -> Array:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = coloured
	mm.mesh = m
	mm.instance_count = n
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	if coloured:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(node)
	return [node, mm]


## A booky region is drawn all but grey (overworld_drain.gd), and thin light goes grey with it: it is laid on thicker there.
static func _thick(foot: Vector3) -> float:
	return 1.6 if Land.calm_level(Land.biome(foot.x, foot.z)) < 2 else 1.0


## How bright one is, 0 dark to 1 lit, and over 1 as the light runs past.
func _shine(n: Array) -> float:
	if not lit(n[0], n[1]):
		return 0.0
	var k := clampf(float(_glow.get("%d:%d" % [n[0], n[1]], 1.0)), 0.0, 1.0)
	if not _run.is_empty() and _run.way in [n[0], SEED]:
		var first: Array = way_of(_run.way)[3][0]
		var gone: float = _run.t * RUN - Vector2(first[0], first[1]).distance_to(Vector2(n[2].x, n[2].z))
		k += clampf(1.0 - absf(gone) / 14.0, 0.0, 1.0)
	return k


func _paint() -> void:
	if _lights == null:
		return
	for n in _near.size():
		var k := _shine(_near[n])
		_lights.set_instance_color(n, DARK.lerp(LIT, minf(k, 1.0)).lerp(Color.WHITE, maxf(k - 1.0, 0.0) * 0.7))
		var a := (minf(k, 1.0) * 0.75 + maxf(k - 1.0, 0.0) * 0.25) * _thick(_near[n][2])
		for d in DROPS.size():
			_halos.set_instance_color(n * DROPS.size() + d, Color(1, 1, 1, a))


## The light on the ground under the lit ones: two flat steps, laid over the land's own shape.
func _pools() -> void:
	var old := _root.get_node_or_null("Pools")
	if old != null:
		_root.remove_child(old)
		old.queue_free()
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for n: Array in _near:
		if not lit(n[0], n[1]) or not _fly.is_empty() and _fly.key == "%d:%d" % [n[0], n[1]]:
			continue
		var mid := Vector2(n[2].x, n[2].z) + Vector2(sin(n[3]), cos(n[3])) * 1.7 * _size(n)
		for ring: Array in [[POOL * _size(n), 0.4], [POOL * _size(n) * 0.6, 0.36]]:
			var tint := Color(InkUi.JADE, float(ring[1]) * _thick(n[2]))
			var rim: Array = []
			for part: float in [0.0, 0.5, 1.0]:
				var line: Array = []
				for i in 15:
					var q := mid + Vector2.from_angle(TAU * i / 14.0) * float(ring[0]) * part
					line.append(Vector3(q.x, Land.walk_height(q.x, q.y) + 0.09, q.y))
				rim.append(line)
			for j in 2:
				for i in 14:
					v.append_array([rim[j][i], rim[j + 1][i], rim[j + 1][i + 1], rim[j][i], rim[j + 1][i + 1], rim[j][i + 1]])
			while c.size() < v.size():
				c.append(tint)
	if v.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := Kit._part(_root, m, Vector3.ZERO, Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED}, "kit|elf_pool"))
	mi.name = "Pools"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _light_mat() -> Material:
	return Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true, "cull_mode": BaseMaterial3D.CULL_DISABLED}, "kit|elf_light")


static func _halo_mat() -> Material:
	return Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
		"billboard_mode": BaseMaterial3D.BILLBOARD_ENABLED, "billboard_keep_scale": true, "cull_mode": BaseMaterial3D.CULL_DISABLED}, "kit|elf_halo")


# ---------------------------------------------------------------- its shape

## A smooth line through `pts`, `n` points to a stretch.
func _curve(pts: Array, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in pts.size() - 1:
		for j in n:
			out.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], float(j) / n))
	out.append(pts[-1])
	return out


func _taper(n: int, from: float, to: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n:
		out.append(lerpf(from, to, float(i) / (n - 1)))
	return out


## The limbs: the arm over the road with its curl, one to each side, and a sprig at the top. [points, thick, thin].
const LIMBS := [
	[[Vector3(0, 3.5, 0), Vector3(0, 5.1, -0.3), Vector3(0, 6.35, 0.35), Vector3(0, 6.35, 1.45), Vector3(0, 5.7, 2.15), Vector3(0, 5.2, 2.05), Vector3(0, 5.2, 1.62), Vector3(0, 5.5, 1.55)], 0.13, 0.035],
	[[Vector3(0.04, 3.0, 0), Vector3(-0.5, 4.3, -0.2), Vector3(-1.2, 4.98, -0.12), Vector3(-1.75, 4.75, 0.12), Vector3(-1.72, 4.3, 0.2), Vector3(-1.4, 4.28, 0.18), Vector3(-1.36, 4.5, 0.14)], 0.1, 0.03],
	[[Vector3(-0.04, 3.7, 0), Vector3(0.38, 4.9, -0.12), Vector3(1.0, 5.62, -0.22), Vector3(1.58, 5.45, -0.14), Vector3(1.6, 5.0, -0.1), Vector3(1.28, 4.95, -0.1), Vector3(1.22, 5.15, -0.1)], 0.1, 0.03],
	[[Vector3(0, 4.9, -0.25), Vector3(0.5, 6.0, -0.2), Vector3(0.75, 6.8, 0.15), Vector3(0.55, 7.2, 0.5), Vector3(0.3, 7.1, 0.6)], 0.07, 0.02],
	[[Vector3(-0.15, 3.6, -0.1), Vector3(-0.6, 4.9, -0.7), Vector3(-0.9, 5.8, -0.9), Vector3(-0.75, 6.4, -0.6), Vector3(-0.5, 6.4, -0.4)], 0.08, 0.02],
	[[Vector3(0, 4.6, -0.2), Vector3(-0.12, 5.9, -0.7), Vector3(0.06, 6.9, -0.95), Vector3(0.34, 7.45, -0.7), Vector3(0.24, 7.6, -0.42)], 0.09, 0.02],
]


## Made of round tubes: two stems wound round each other out of spread roots, and the limbs.
func tree_mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = _made(func(segs: int) -> Array:
			var parts: Array = []
			for stem in 2:
				var pts := PackedVector3Array()
				for i in 10:
					var t := i / 9.0
					var a := stem * PI + t * TAU * 0.85
					pts.append(Vector3(cos(a), 0, sin(a)) * lerpf(0.2, 0.07, t) + Vector3(0, 4.3 * t, 0))
				parts.append([MeshKit.tube(pts, _taper(10, 0.2, 0.09), segs), Transform3D.IDENTITY, BARK_LOW.lerp(BARK, 0.35 + 0.5 * stem)])
			for i in 5:
				var d := Vector3(cos(TAU * i / 5.0 + 0.3), 0, sin(TAU * i / 5.0 + 0.3))
				parts.append([MeshKit.tube(_curve([Vector3(0, 0.75, 0) + d * 0.1, d * 0.34 + Vector3(0, 0.26, 0), d * 0.95 + Vector3(0, -0.08, 0)], 2), _taper(5, 0.15, 0.05), segs), Transform3D.IDENTITY, BARK_LOW])
			for l: Array in LIMBS:
				var line := _curve(l[0], 2 if segs < 6 else 3)
				parts.append([MeshKit.tube(line, _taper(line.size(), l[1], l[2]), segs), Transform3D.IDENTITY, BARK])
			return parts)
	return _mesh


## What takes the light: the drops, the leaves along the limbs and three marks cut in the trunk. White is brightest.
func light_mesh() -> ArrayMesh:
	if _light == null:
		_light = _made(func(segs: int) -> Array:
			var parts: Array = []
			var drop := MeshKit.lathe([[0.0, -0.74], [0.13, -0.62], [0.21, -0.44], [0.17, -0.24], [0.05, -0.08], [0.02, 0.02]], segs + 2)
			for d in DROPS.size():
				parts.append([drop, Transform3D(Basis.from_scale(Vector3.ONE * (1.25 if d == 0 else 0.85)), DROPS[d]), Color.WHITE])
			var leaf := MeshKit.lathe([[0.0, 0.0], [0.1, 0.14], [0.11, 0.26], [0.0, 0.56]], 4, 1.0, 0.22)
			for l in LIMBS.size():
				var line := _curve(LIMBS[l][0], 3)
				for i in range(4, line.size() - 3):
					var along := (line[i + 1] - line[i - 1]).normalized()
					for side: float in [-1.0, 1.0]:
						var out := (along.cross(Vector3.RIGHT if l in [0, 5] else Vector3.BACK).normalized() * 0.6 + (Vector3.RIGHT if l in [0, 5] else Vector3.BACK) * side + along * 0.9).normalized()
						var x := out.cross(Vector3.UP).normalized()
						var k := 0.9 + 0.45 * float((i * 7 + l * 3) % 5) / 4.0
						parts.append([leaf, Transform3D(Basis(x, out, x.cross(out)).scaled_local(Vector3.ONE * k), line[i]), Color(0.5, 0.86, 0.86) if i % 2 else Color(0.34, 0.64, 0.68)])
			for i in 3:
				parts.append([MeshKit.lathe([[0.0, -0.16], [0.06, -0.08], [0.06, 0.08], [0.0, 0.16]], 4, 1.0, 0.4), Transform3D(Basis(Vector3.BACK, 0.5 - 0.5 * i), Vector3(0, 1.35 + 0.42 * i, 0.27 - 0.03 * i)), Color(0.8, 1.0, 0.95)])
			return parts)
	return _light


func _made(make: Callable) -> ArrayMesh:
	var keep := MeshKit.keep_arrays
	var had := MeshKit._cache.duplicate()
	MeshKit.keep_arrays = true
	var m := MeshKit.merge([make.call(4 if Look.lean() else 8)], true)
	MeshKit.keep_arrays = keep
	for k in MeshKit._cache.keys():  # its tubes and leaves are of no use to anyone else
		if not had.has(k):
			MeshKit._arrays.erase(MeshKit._cache[k])
			MeshKit._cache.erase(k)
	return m


## Two flat rounds of light, facing the camera.
func halo_mesh() -> ArrayMesh:
	if _halo == null:
		var v := PackedVector3Array()
		var c := PackedColorArray()
		for ring: Array in [[0.9, 0.42, 0.0], [0.58, 0.5, 0.01]]:
			for i in 18:
				v.append_array([Vector3(0, 0, ring[2]), Vector3(cos(TAU * i / 18.0), sin(TAU * i / 18.0), 0) * float(ring[0]) + Vector3(0, 0, ring[2]), Vector3(cos(TAU * (i + 1) / 18.0), sin(TAU * (i + 1) / 18.0), 0) * float(ring[0]) + Vector3(0, 0, ring[2])])
				for j in 3:
					c.append(Color(0.2, 0.92, 0.66, ring[1]))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_COLOR] = c
		_halo = ArrayMesh.new()
		_halo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _halo

extends RefCounted

## One-time guidance on the land (overworld.gd holds it as `hints`): one short line at a time on a slip of paper, at the moment
## it is of use, gone for good once the player has done the thing. A hint that is passed over rests, comes back once and then
## stays away. N (or a tap on the slip) puts one aside; the MOVES page turns them all off, or on again from the start.
## Kept in the save: `hints` {id: how often it was shown, or DONE} and settings.hints_off. Not made for the test robots
## (`--hints` makes it for them too), nor in War mode or the shared war.

## Loaded only when asked for: a hero with no clan never pays for its rules (docs/PERF_BUDGET.md, "The east's pack").
static var Clan: GDScript:
	get:
		return load("res://scripts/clan.gd")
## The places made for climbing: [middle, level ground, overworld_<name>.gd, whose ROPES say where its climbs begin].
const HIGH := [[Land.DELF, Land.DELF_Y, "delf"], [Land.CANOPY, Land.CANOPY_Y, "canopy"], [Land.CROWN, Land.CROWN_Y, "crown"], [Land.MIRE, Land.MIRE_Y, "mire"], [Land.CINDER, Land.CINDER_Y, "cinder"], [Land.PROVE, Land.PROVE_Y, "prove"], [Land.BRIM, Land.BRIM_Y, "brim"], [Land.SCAR, Land.SCAR_Y, "cove"]]
const InkUi := preload("res://scripts/ink_ui.gd")
const Look := preload("res://scripts/look.gd")
const DONE := 99
const SHOWS := 2
## Seconds a hint stays before it rests, and between one and the next.
const STAY := 45.0
const REST := 6.0
## Things in the bag before a clan is worth a word.
const LADEN := 10
const WIDE := 330.0

## [id, sign, words, words on a touch screen]: the first that is of use now is the one shown. What `_wanted` and `_done` say
## of each id is the rest of it.
const HINTS := [
	["horn", "horn", "That horn means raiders. Get back to your camp and stand by the vault.", ""],
	["spike", "horn", "No cannon, no way in. Stand by it and press {E} to spike it.", "No cannon, no way in. Stand by it and tap SPIKE."],
	["storm", "horn", "They are inside. Cut down whoever carries your goods, and win them back.", ""],
	["mend", "clan", "Mend what they broke: press {C}, then MEND.", "Mend what they broke: tap CLAN, then MEND."],
	["hammer", "build", "Stay on your land while the walls go up. They stop when you leave.", ""],
	["vault", "bag", "Put wood and ore in your vault with {E}. It pays for stronger walls.", "Put wood and ore in your vault. It pays for stronger walls."],
	["raise", "clan", "Your vault can pay for a stronger wall: press {C}, then RAISE WALLS.", "Your vault can pay for a stronger wall: tap CLAN, then RAISE WALLS."],
	["build", "build", "There is room to build inside your walls. Press {B}.", "There is room to build inside your walls. Tap BUILD."],
	["drop", "moves", "Drop on a foe from up here and the fight starts with them reeling.", ""],
	["bow", "moves", "Hold {R} to draw your bow, look where you want to hit, and let go. Far shots fall.", "Hold BOW, drag to aim, and let go. Far shots fall."],
	["second", "moves", "A scroll hangs on the high deck in the blossom tree. It teaches a second jump.", ""],
	["twice", "moves", "Jump again in the air to reach the next ledge.", ""],
	["climb", "moves", "Red rope marks a way up. Run at it, then jump with {SPACE}.", "Red rope marks a way up. Run at it, then tap JUMP."],
	["bowl", "moves", "Run at a barrel and it rolls. A foe it hits is dazed: get to them quick and they start the fight reeling.", ""],
	["clan", "clan", "Land out here can be yours. Press {C} to found a clan: it is free.", "Land out here can be yours. Tap CLAN to found one: it is free."],
]
const RAID := ["horn", "spike", "storm"]

var ow: Overworld
## The hint on screen: its row of HINTS, or [].
var on: Array = []
var _age := 0.0
var _rest := 3.0
var _ask := 0.0
var _clock := 0.0
var _rect := Rect2()
## While a new clan's land is being chosen on ground that will not do: the nearest square that will, or [], and the square and
## the place in the search it was looked for from (one square a call: asking about a square is not cheap).
var free: Array = []
var _from: Array = []
var _look := 0
const AROUND := 4


func _init(owner_world: Overworld) -> void:
	ow = owner_world


static func off() -> bool:
	return bool(Run.data.settings.get("hints_off", false))


## The MOVES page's switch. Turned on again they start over.
static func flip() -> void:
	Run.data.settings["hints_off"] = not off()
	if not off():
		Run.data.hints = {}
	Run.save()


func _seen(id: String) -> int:
	return int(Run.data.hints.get(id, 0))


func tick(delta: float) -> void:
	_clock += delta
	_rest -= delta
	_age += delta
	_ask -= delta
	if ow.clan != null and ow.clan.planting and not off():
		_find_land()
	elif not _from.is_empty():
		_from = []
		free = []
	if _ask > 0.0:
		return
	_ask = 0.25
	if off() or ow.raid != null and ow.raid.online:
		on = []
		return
	if not on.is_empty():
		if _done(on[0]):
			_close(DONE)
		elif not _wanted(on[0]):
			_close(_seen(on[0]))
		elif _age > STAY:
			_close(DONE if _seen(on[0]) >= SHOWS else _seen(on[0]))
			_rest = STAY
	var raid := _raid()
	if not on.is_empty() and (not raid or on[0] in RAID):
		return
	var calm: bool = _rest <= 0.0 and ow.hud._caption == "" and ow.gather_progress < 0.0
	for row: Array in HINTS:
		var id: String = row[0]
		if _seen(id) >= DONE or not id in RAID and (raid or not calm):
			continue
		if _done(id):
			Run.data.hints[id] = DONE
		elif _wanted(id):
			on = row
			_age = 0.0
			Run.data.hints[id] = _seen(id) + 1
			Sfx.ui("ui_open")
			return


func _close(count: int) -> void:
	Run.data.hints[on[0]] = count
	on = []
	_rest = REST
	Run.save()


## Put the hint aside for good.
func skip() -> void:
	if not on.is_empty():
		_close(DONE)
		Sfx.ui("ui_close")


func _raid() -> bool:
	return ow.raid != null and ow.raid.on() and not ow.raid.away


func _held() -> bool:
	return ow.clan != null and ow.clan.has()


func _home(margin := 0.0) -> bool:
	return _held() and Clan.holds(ow.clan.state(), ow.hero_pos.x, ow.hero_pos.z, margin)


## Whether the hint is of use here and now.
func _wanted(id: String) -> bool:
	var busy: bool = ow.build != null and ow.build.active or ow.clan != null and ow.clan.planting
	if busy and not id in RAID:
		return false
	match id:
		"horn":
			return _raid() and ow.raid.rules.phase == "march"
		"spike":
			return _raid() and ow.raid.rules.gun.on and ow.raid.rules.phase == "siege"
		"storm":
			return _raid() and ow.raid.rules.phase == "storm" and not ow.raid.rules.clan.is_empty()
		"mend":
			return _held() and ow.raid != null and not _raid() and _home(12.0) and int(ow.clan.mending().left) > 0 and ow.clan.leads()
		"hammer":
			return _home(12.0) and _rising()
		"vault":
			return _home(30.0) and _laden() > 0
		"raise":
			return _home(30.0) and ow.clan.may_take() and _can_raise()
		"build":
			return _home() and ow.builder().afford("wall")
		"climb":
			return _high(42.0) and not ow.mover.on_top()
		"second":
			return not ow.mover.knows_second() and Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(Land.PROVE) < 42.0
		"bowl":
			return _barrel() and _foe_by(16.0)
		"twice":
			return _high(42.0) and ow.mover.on_top() and ow.mover.knows_second()
		"drop":
			return _high(42.0) and ow.mover.on_top() and ow.mover.lift() >= 2.5 and _foe_below()
		"bow":
			return ow.shots != null and ow.shots.ammo() > 0 and Run.data.tutorial_done and ow.shots._free()
		"clan":
			return not _held() and _laden() >= LADEN and Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(Land.VILLAGE) > Land.WALL_R + 12.0 and ow.near.is_empty()
	return false


## Whether the player has done it, told or not (asked of a hint before it is ever shown).
func _done(id: String) -> bool:
	var shown: bool = not on.is_empty() and on[0] == id
	match id:
		"horn":
			return shown and _age > 4.0 and _home()
		"spike":
			return shown and (not _raid() or bool(ow.raid.rules.rep.spiked))
		"mend":
			return shown and int(ow.clan.mending().left) == 0
		"hammer":
			return shown and _age > 10.0
		"vault":
			return _held() and (ow.clan.state().log as Array).any(func(l: Array) -> bool: return l[2] == "put" and l[1] == ow.clan.me())
		"raise":
			return _held() and int(ow.clan.state().stage) > 0 or _held() and (ow.clan.state().walls as Dictionary).values().any(func(w: Array) -> bool: return int(w[0]) > 0)
		"build":
			return not (Run.data.builds as Array).is_empty() or shown and ow.build != null and ow.build.active
		"climb":
			return _high(42.0) and ow.mover.on_top()
		"second":
			return ow.mover.knows_second()
		"bowl":
			return ow.play != null and ow.play.parts.has("loose") and ow.play.parts.loose.bowled > 0
		"twice":
			return ow.mover.air_jump_count > 0
		"drop":
			return shown and not ow.mover.on_top() and not ow.mover.airborne()
		"bow":
			return ow.shots != null and ow.shots.loosed > 0
		"clan":
			return _held() or ow.hud._parts.has("clan")
	return false


## A barrel within a run of the hero (game/land/play_loose.gd, desktop tier).
func _barrel() -> bool:
	return Run.data.tutorial_done and ow.play != null and ow.play.parts.has("loose") and ow.play.parts.loose.things.any(func(a) -> bool:
		return a.kind == "barrel" and a.pos.distance_to(ow.hero_pos) < 12.0)


func _foe_by(far: float) -> bool:
	return ow.ents.any(func(e: Dictionary) -> bool: return e.type == "foe" and e.node != null and (e.pos as Vector3).distance_to(ow.hero_pos) < far)


func _laden() -> int:
	var n := 0
	for id in Run.data.mats:
		n += int(Run.data.mats[id])
	return n


func _rising() -> bool:
	return (ow.clan.state().walls as Dictionary).values().any(func(w: Array) -> bool: return w[1] < w[2])


## Whether the vault can pay for the next material on at least one stretch.
func _can_raise() -> bool:
	var st: Dictionary = ow.clan.state()
	if int(st.stage) >= Clan.TIERS.size() - 1 or Clan.stored(st) == 0:
		return false
	var trial := st.duplicate(true)
	return Clan.edge(st).any(func(k: String) -> bool: return Clan.act(trial, ow.clan._order([k], int(st.stage)), ow.clan.now()) == "")


func _high(reach: float) -> bool:
	var at := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	return HIGH.any(func(h: Array) -> bool: return at.distance_to(h[0]) < reach)


func _foe_below() -> bool:
	return ow.ents.any(func(e: Dictionary) -> bool:
		return e.type == "foe" and Vector2(e.pos.x - ow.hero_pos.x, e.pos.z - ow.hero_pos.z).length() < 16.0)


## The place the hint is about, or null.
func _place() -> Variant:
	match on[0]:
		"vault":
			for e: Dictionary in ow.clan.ents:
				if e.type == "clan_vault":
					return e.pos + Vector3(0, 2.4, 0)
		"climb":
			var best: Variant = null
			for p: Vector3 in _climb_starts():
				if best == null or p.distance_to(ow.hero_pos) < (best as Vector3).distance_to(ow.hero_pos):
					best = p
			return best
	return null


## Where a climb begins, off each place's own ROPES. The places' scripts are read once and let go: a phone has no room to keep them.
var _starts: Array[Vector3] = []
func _climb_starts() -> Array[Vector3]:
	if not _starts.is_empty():
		return _starts
	# The east's far places are in a pack of their own that may still be on its way (overworld_terrain.gd east()): without
	# it the nearer climbs are given, and the list is made again next time; where there is no such pack, they are left out.
	var got: Array[Vector3] = []
	var whole := true
	for h: Array in HIGH:
		var path := "res://scripts/overworld_%s.gd" % h[2]
		if not ResourceLoader.exists(path):
			var here := bool((load("res://scripts/overworld_terrain.gd") as GDScript).call(&"east"))
			if not ResourceLoader.exists(path):
				whole = whole and here
				continue
		for r: Array in load(path).ROPES:
			if r[2] == 0.0:
				got.append(Vector3(h[0].x + r[0], h[1] + r[3] + 0.8, h[0].y + r[1]))
	if whole:
		_starts = got
	return got


## Nearest first round the hero's square, from the start again when the hero has walked into another.
func _find_land() -> void:
	var c: RefCounted = ow.clan
	if c.more or c.why == "" or c.square.is_empty():
		free = []
		_from = []
		return
	if _from != c.square:
		_from = c.square.duplicate()
		_look = 0
	var wide := AROUND * 2 + 1
	if _look >= wide * wide:
		return
	var q := _spiral(_look)
	_look += 1
	if c.site_why([_from[0] + q.x, _from[1] + q.y]) == "":
		free = [_from[0] + q.x, _from[1] + q.y]
		_look = wide * wide
	elif _look == wide * wide:
		free = []


## Square i of a search outward from the middle: ring by ring.
static func _spiral(i: int) -> Vector2i:
	if i == 0:
		return Vector2i.ZERO
	var r := 1
	while i >= (r * 2 + 1) * (r * 2 + 1):
		r += 1
	var k := i - (r * 2 - 1) * (r * 2 - 1)
	var along := k % (r * 2) - r
	return [Vector2i(along, -r), Vector2i(r, along), Vector2i(-along, r), Vector2i(-r, -along)][k / (r * 2)]


## ---- On the HUD


## A key or a tap on the slip. True when it was used.
func input(event: InputEvent) -> bool:
	if on.is_empty():
		return false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_N:
		skip()
		return true
	if event is InputEventScreenTouch and event.pressed and _rect.has_point(event.position):
		skip()
		return true
	return false


func draw(h: WorldHud) -> void:
	_rect = Rect2()
	if not free.is_empty():
		var c: Vector2 = (Vector2(free[0], free[1]) + Vector2(0.5, 0.5)) * Clan.SQUARE
		_mark(h, Vector3(c.x, ow.walk_y(c.x, c.y) + 3.0, c.y), "Free land  ")
	if on.is_empty() or _raid() and h._banner_age < 1.5:
		return
	var touch := Look.touch()
	var lines: Array = h._wrap(on[3] if touch and on[3] != "" else Look.keyed(on[2]), 19, WIDE - 70.0)
	var at0 := Vector2(h.size.x - WIDE - 22.0, 212.0)
	var corner: Variant = h._part("mini")
	if corner.shown():
		# Under the corner map; beside it on a phone, where the buttons begin below.
		var reach: float = corner.SIZES[corner.size_name()][0] + 16.0
		at0 = Vector2(corner.centre().x - reach - WIDE - 22.0, 212.0) if touch else Vector2(at0.x, corner.centre().y + reach)
	var r := Rect2(at0.x, at0.y, WIDE, 46.0 + lines.size() * 25.0)
	_rect = h._tap(r)
	var a := clampf(_age * 4.0, 0.0, 1.0)
	r.position.x += (1.0 - a) * (1.0 - a) * (WIDE + 30.0)  # it is slid in from the edge
	InkUi.slip(h, r)
	InkUi.seal(h, r.position + Vector2(8, 34), 30.0, on[1], false, InkUi.RED if on[0] in RAID else InkUi.NAVY)
	for i in lines.size():
		InkUi.words(h, h._font, lines[i], r.position + Vector2(52, 31 + i * 25), 19)
	InkUi.words(h, h._font, "Tap to put away" if touch else Look.keyed("{N}: put away"), Vector2(r.position.x + 52, r.end.y - 12), 14, Color("#5A5348"))
	var at: Variant = _place()
	if at != null:
		_mark(h, at)
	var key: String = {"clan": "clan", "raise": "clan", "mend": "clan", "build": "build"}.get(on[0], "")
	if key != "":
		var b: Rect2 = h.explore._clan_seal() if key == "clan" else h._buttons().build
		var c := Vector2(b.get_center().x, b.position.y + 32) if Look.cel() else b.get_center()
		InkUi.ring(h, c, 38.0 + 2.0 * roundf(1.0 + sin(_clock * 4.0)), InkUi.JADE)


## A mark over the place, held at the edge of the screen while it is out of sight.
func _mark(h: WorldHud, at: Vector3, words := "") -> void:
	var s := h.size
	var xy: Vector2 = ow.cam.unproject_position(at)
	if ow.cam.is_position_behind(at):
		xy = s * 0.5 - (xy - s * 0.5).normalized() * s.length()
	xy = xy.clamp(Vector2(90, 180), s - Vector2(90, 150)) + Vector2(0, 4.0 * sin(_clock * 4.0))
	h._diamond(xy, 12.0, InkUi.INK)
	h._diamond(xy, 9.0, InkUi.JADE)
	h._text(words + "%d m" % roundi(Vector2(at.x - ow.hero_pos.x, at.z - ow.hero_pos.z).length()), xy + Vector2(0, 30), 17, InkUi.PAPER)

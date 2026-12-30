extends RefCounted
## The clan war in the story's own save (docs/CLAN_WAR_STORY.md): when raiders come for the player's camp, how the band they are of
## settles, builds and grows, what the hero wins from them, and the clan page's slip about it all. raid.gd holds it as `feud`
## and does the raids themselves; overworld.gd makes both (`start`) once the save holds a clan. In the east's pack.
##
## What it remembers is the save's `feud`: {"v": 1, "left": seconds of play until the next raid, "open": a raid was on when
## the game was left, "crew": how many come, "era": bands seen off their land, "told": the first warning was given, "last":
## where the band's last camp was, the counts the quests and the slip ask for (COUNTS), and "prizes":
## [[band, mask, cord], ...], the banners taken, which stand before the camp's gate. A band that takes the clan's own banner takes
## those too (its `prizes`, in the save's `rival`), and they come back with its fall. Looks alone: they make nobody stronger}. A save without one gets it here.
const Clan := preload("res://scripts/clan.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Look := preload("res://scripts/look.gd")
const Hired := preload("res://scripts/hired.gd")
const TALES := "res://scripts/war_tales.gd"

## ---- Tuning. Seconds are of play on the land, no page open and the hero not left standing.
## Before the first raid, and after a banner was lost.
const FIRST := 1200.0
## Between raids: `GAP` less a second for each thing in the vault, but never under `GAP_LEAST`. Wealth draws raiders.
const GAP := 1800.0
const GAP_LEAST := 900.0
## The horn before a raid: time to get home. A raid cut off by leaving the game comes back after as long.
const WARN := 140.0
## While Dunn waits for the first raid (quests_feud.json), it is no further off than this.
const SOON := 240.0
## They do not come for less than this in the vault, nor with less power than a raid takes (each one downed costs them 1).
const WORTH := 30
const NERVE := 100
## This long in one spot and the clock stops.
const IDLE := 60.0
## Raiders: the first raid's, one more after a raid held, one fewer after one lost, at most this and the clan's stage.
const CREW := 2
const CREW_MOST := 3
## A rich vault (or a rival behind stone) brings one more.
const RICH := 300
## The band's camp: seconds between two steps of its growing, what each brings in, how much it hoards, how many stretches
## it mends at once and raises at once, how strong its walls get (stone: a keep would shut its vault for good), and what a
## banner pulled down adds to the next band's goods.
const STEP := 60.0
const INCOME := {"copper_ore": 4, "oak_log": 3, "iron_ore": 2, "hide": 1}
const HOARD := 320
const HANDS := 2
const RAISES := 1
const TOP := 2
const RICHER := {"iron_ore": 25, "ember_ore": 3, "hide": 10}
## Its guards behind timber, and at most: one more behind stone, one more from the third band on.
const GUARDS := 3
const GUARDS_MOST := 5
## What a cannon won is worth in parts, to a clan that has one.
const PARTS := {"iron_ore": 12, "oak_log": 8}
## Where a band may pitch its camp: [square, the gate's side, vault], found by `--feud-survey` (feud_bot.gd): free, level
## enough, off the roads and clear of every place, hall door and oddity. One of the `NEAR` nearest to the player that are `CLEAR` metres off.
const HOMES := [[[1, 7], 0, [26, 153]], [[-1, 8], 0, [-14, 173]], [[4, -4], 2, [86, -67]], [[9, -6], 3, [186, -107]], [[9, 5], 3, [186, 113]],
	[[-9, 2], 1, [-174, 53]], [[-7, 5], 0, [-134, 113]], [[-5, -6], 1, [-94, -107]], [[-5, -9], 2, [-94, -167]], [[-8, -7], 1, [-154, -127]]]
const NEAR := 4
const CLEAR := 70.0

## The prizes' places along the wall, metres from the gate's middle, and their size beside the clan's own banner.
const PRIZES_AT := [3.4, -3.4, 6.8, -6.8]
const PRIZE_SIZE := 0.72

## The second band: comes after this many raids or the first banner taken. Two bands with camps fall out every SPAT seconds of
## play or so: one is through the other's wall, takes up to LOOT things and leaves HURT of its guards in bed.
const SECOND := 3
const SPAT := 780.0
const LOOT := 60
const HURT := 2

const COUNTS := ["clan", "stored", "walls", "raids", "held", "lost", "found", "gun", "wall", "home", "banner"]
const WINDS := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]

var raid: RefCounted
var _was := Vector3.ZERO
var _still := 0.0
var _grow := 0.0
var _look := 0.0
var _stale := false
var _hung: Node3D
## Whether a second band may come (the check switches it off while it looks at one).
var pairs := true
var _as := ""
var _yard := {}  # the hired guards' figures between raids, by which of them it is
var _greet := 0.0


## The land's `raid`, with this behind it.
static func start(ow: Node) -> RefCounted:
	var r: RefCounted = (load("res://scripts/raid.gd") as GDScript).new(ow)
	r.feud = (load("res://scripts/feud.gd") as GDScript).new(r)
	return r


func _init(owner_raid: RefCounted) -> void:
	raid = owner_raid
	var b := book()
	if b.open:
		b.open = false
		b.left = WARN + 1.0
	if raid._wait != raid.FIRST:  # --raid-in=N
		b.left = minf(float(b.left), maxf(raid._wait, 1.0))
	if not b.told:
		b.told = true
		_say("Word of %s is getting about. Sooner or later somebody comes for a vault: raise your walls, and be home when the horn goes." % _clan().get("name", "your clan"))


static func book() -> Dictionary:
	if not Run.data.get("feud") is Dictionary:
		Run.data["feud"] = {}
	var b: Dictionary = Run.data.feud
	if not b.has("v"):
		b.merge({"v": 1, "left": FIRST, "open": false, "crew": CREW, "era": 0, "told": false, "last": []})
		for k in COUNTS:
			b[k] = 0
	if not b.get("prizes") is Array:
		b["prizes"] = []
	Hired.roll(b)
	if not b.has("spat"):
		b.merge({"spat": SPAT, "by": ""})
	return b


func _clan() -> Dictionary:
	return raid.ow.clan.state()


func _rival() -> Dictionary:
	return Run.data.rival


func _say(words: String) -> void:
	Run.captions.append(words)


## Count a thing for the quests and the slip, and tell the quests.
func _count(what: String, n := 1) -> void:
	book()[what] = int(book()[what]) + n
	Quests.sync()


func _reach(what: String, n: int) -> void:
	if n > int(book()[what]):
		_count(what, n - int(book()[what]))


# ---------------------------------------------------------------- the clock

## Once a frame while no raid or visit is on, no report is open and the player has a clan.
func frame(delta: float) -> void:
	var b := book()
	_look += delta
	if _look >= 1.0:
		_look = 0.0
		_reach("clan", 1)
		_reach("stored", Clan.stored(_clan()))
		_reach("walls", int(_clan().stage))
		_second()
		_face()
		_settle()
		if not _other().is_empty():
			swap()
			_settle()
			swap()
		hang()
		_watch()
		if _stale and minf(raid._camp_off(raid.ow.hero_pos), other_off(raid.ow.hero_pos)) < 260.0:
			_stale = false
			raid.ow.clan._show()
	Hired.rest(b, delta)
	_greet -= delta
	var at: Vector3 = raid.ow.hero_pos
	_still = 0.0 if at.distance_squared_to(_was) > 0.0004 else _still + delta
	_was = at
	if _still > IDLE and float(b.left) > WARN:
		return
	_grow += delta
	if _grow >= STEP:
		_grow = 0.0
		for s: Dictionary in [_rival(), _other()]:
			if _camped(s) and _off_camp(s, at) > 70.0 and grow(s):
				_stale = true
	if _camped(_rival()) and _camped(_other()) and due() < 0.0:
		b.spat = float(b.spat) - delta
		if float(b.spat) <= 0.0 and minf(raid._camp_off(at), other_off(at)) > 70.0:
			b.spat = SPAT * randf_range(0.8, 1.4)
			_spat()
	var was := float(b.left)
	if Quests.active("fd_audit") and was > SOON and int(b.raids) == 0:
		was = SOON
	b.left = was - delta
	if float(b.left) <= WARN and was > WARN:
		if not ready():
			b.left = WARN + 1.0
			return
		_who_comes()
		raid._alarm("RAIDERS ON THE ROAD", "They will be at %s in about two minutes. %s" % [_clan().name, whereabouts()])
		raid._horn(2)
	if float(b.left) <= 0.0:
		_begin()


## Whether a raid is worth their while and within their power.
func ready() -> bool:
	return Clan.stored(_clan()) >= WORTH and (_rival().is_empty() or _able(_rival()) or _able(_other()))


## Seconds to the raid once the horn has gone, else -1.
func due() -> float:
	return maxf(float(book().left), 0.0) if float(book().left) <= WARN else -1.0


func crew() -> int:
	var more := 1 if Clan.stored(_clan()) > RICH or int(_rival().get("stage", 0)) >= TOP else 0
	return clampi(int(book().crew) + more, CREW, mini(CREW_MOST + int(_clan().stage), (Rules.RAID.kits as Array).size()))


func _begin() -> void:
	var b := book()
	b.left = GAP
	if b.by != "" and b.by == _other().get("name", ""):  # another camp was visited since the horn
		swap()
	b.by = ""
	raid.strength = crew()
	raid.begin(raid._seed)
	if not raid.on():
		return
	b.open = true
	_off_watch()
	if not Hired.well(b).is_empty():
		raid.rules.hired = Hired.new()
		raid.rules.hired.muster(raid.rules, b)
	if int(b.raids) == 0:
		# The first is a lesson, not the end of a clan: half the vault at most, and neither banner nor land.
		raid.rules.leaves = Clan.stored(_clan()) / 2
	raid.ow._collect_ents()
	Run.save()


# ---------------------------------------------------------------- what raid.gd tells of

func heard(e: Dictionary) -> void:
	match e.e:
		"muster":
			if raid.away and not _rival().get("seen", false):
				_count("found")
		"raid_wall":
			if raid.away and e.down:
				_count("wall")
		"home":
			_count("home", int(e.n))
		"camp_fallen":
			book().era = int(book().era) + 1
			_take_prizes()
			book().last = _rival().claims[0].duplicate()
			_count("banner")


## A raid is over: raid.report is its report, and the rules still stand.
func ended() -> void:
	var b := book()
	var r: Dictionary = raid.report
	var lost: bool = not (r.lost as Dictionary).is_empty() or r.banner or int(r.land) > 0
	b.open = false
	if r.banner and not (b.prizes as Array).is_empty():
		_rival()["prizes"] = b.prizes
		r["prizes"] = (b.prizes as Array).size()
		b.prizes = []
	r["hired"] = (raid.rules.hired if raid.rules.hired != null else Hired.new()).settle(b, r.banner)
	hang()
	b.crew = maxi(int(b.crew) - (2 if r.banner else 1), CREW) if lost else mini(int(b.crew) + 1, 7)
	b.left = FIRST if not raid.ow.clan.has() else clampf(GAP - Clan.stored(_clan()), GAP_LEAST, GAP)
	if raid.rules.gun.on and int(r.raiders) > 0 and int(r.downed) >= int(r.raiders) and raid.ow.clan.has():
		_won_gun(r)
	_count("lost" if lost else "held")
	_count("raids")
	if int(b.raids) == 1 and not r.banner:
		_say("Their cannon left ruts a blind goat could follow. Somewhere at the end of them is a camp, and a vault.")


func _won_gun(r: Dictionary) -> void:
	if _clan().get("gun") is Array:
		Clan.act(_clan(), {"do": "won", "goods": PARTS}, 0)
		r["won"] = "You broke up their cannon for the vault: %s." % raid.ow.clan.words(PARTS)
		return
	_clan()["gun"] = [int(raid.rules.gun.x), int(raid.rules.gun.z)]
	r["won"] = "Nobody was left to take the cannon home. It is yours."
	_count("gun")


# ---------------------------------------------------------------- two bands

## `Run.data.rival` is the band in play: the one that raids or whose camp the hero is at, which is all that raid.gd and its rules
## know of. The other waits in `rival2`, and they change places here, never while a raid or a visit is on.
func _other() -> Dictionary:
	return Run.data.get("rival2", {})


func swap() -> void:
	if raid.on() or _other().is_empty():
		return
	var s := _other()
	Run.data["rival2"] = _rival()
	Run.data.rival = s


static func _camped(s: Dictionary) -> bool:
	return not s.is_empty() and not s.get("band", false) and not s.claims.is_empty()


static func _off_camp(s: Dictionary, at: Vector3) -> float:
	return Vector2(at.x, at.z).distance_to(_mid(s)) if _camped(s) else INF


## How far the band that is not in play has its camp from there.
func other_off(at: Vector3) -> float:
	return _off_camp(_other(), at)


static func _able(s: Dictionary) -> bool:
	return not s.is_empty() and Clan.power(s) >= NERVE


## The band whose camp is the nearer one is in play, well before the hero is at it.
func _face() -> void:
	var at: Vector3 = raid.ow.hero_pos
	if other_off(at) < minf(raid._camp_off(at), 140.0):
		swap()


## Whoever dares comes; when both do, more often the one that did not come last.
func _who_comes() -> void:
	var b := book()
	if _able(_other()) and (not _able(_rival()) or randf() < (0.7 if b.get("came", "") == _rival().name else 0.3)):
		swap()
	b.by = _rival().get("name", "")
	b["came"] = b.by


## A second band hears of the vault. It settles as the first did (`_settle`).
func _second() -> void:
	var b := book()
	if not pairs or not _other().is_empty() or _rival().is_empty() or int(b.raids) < SECOND and int(b.banner) < 1 or due() >= 0.0 or not ResourceLoader.exists(TALES):
		return
	var tales: GDScript = load(TALES)
	var name: String = tales.next(tales.next(String(_rival().name)))
	var who: Dictionary = tales.BANDS[name]
	Run.data["rival2"] = Clan.band(name, who.mask, who.cord, raid.ow.clan.now())
	raid._alarm("A SECOND BAND", "%s have heard about your vault too, led by %s. %s They do not get on with %s." % [name, who.leader, who.about, _rival().name])
	Run.save()


## One band goes for the other. What is taken changes vaults, a stretch of wall lies open until it is mended (`grow`), and some
## of the guards are in bed: a good time to call.
func _spat() -> void:
	var pair := [_rival(), _other()]
	if randf() < 0.5:
		pair.reverse()
	var n := brawl(pair[0], pair[1], raid.ow.clan.now())
	_stale = true
	raid._alarm("SMOKE TO THE %s" % _toward(_mid(pair[1])).to_upper(), "%s have been through the wall of %s and carried off %d things. It stands open until they mend it, and %d of their guards are in bed." % [pair[0].name, pair[1].name, n, HURT])
	Run.save()


static func brawl(by: Dictionary, on: Dictionary, now: int) -> int:
	var n := 0
	for i in 12:
		var most := ""
		for m: String in on.vault.items:
			if most == "" or int(on.vault.items[m]) > int(on.vault.items[most]):
				most = m
		var k := mini(LOOT / 12, int(on.vault.items.get(most, 0)))
		if k < 1:
			break
		Clan.act(on, {"do": "rob", "by": "band", "by_name": by.name, "goods": {most: k}}, now)
		Clan.act(by, {"do": "won", "goods": {most: k}}, now)
		n += k
	var ring: Array = Clan.edge(on)
	Clan.hit(on, ring[1 + randi() % (ring.size() - 1)], 99999)  # (0 is the gate)
	on["down"] = on.get("down", []) + [now, now].slice(0, HURT)
	Clan.act(on, {"do": "died", "by": "band"}, now)
	return n


func _toward(to: Vector2) -> String:
	return wind(Vector2(raid.ow.hero_pos.x, raid.ow.hero_pos.z), to)


# ---------------------------------------------------------------- the band's own camp

func guards(s := _rival()) -> int:
	return mini(GUARDS + (1 if int(s.get("stage", 0)) >= TOP else 0) + (1 if int(book().era) >= 2 else 0), GUARDS_MOST)


## A band that has raided once and has its power back pitches a camp.
func _settle() -> void:
	var s := _rival()
	if int(book().raids) < 1 or s.is_empty() or not s.get("band", false) or Clan.power(s) < NERVE or due() >= 0.0:
		return
	var o := pick()
	if o.is_empty():
		return
	var had: Dictionary = s.vault.items.duplicate()  # what they have stolen comes with them
	raid.settle(0, [o])
	var goods: Dictionary = s.vault.items
	for id in had:
		goods[id] = int(goods.get(id, 0)) + int(had[id])
	for id in RICHER:
		goods[id] = int(goods.get(id, 0)) + int(RICHER[id]) * mini(int(book().era), 4)
	_say("%s have pitched camp, %s of yours by the ruts. Find it and it goes on your map." % [s.name, wind(_mid(_clan()), _mid(s))])
	Run.save()


## One of the nearer free spots, not the one the last band lost: [square, gate, vault] or [].
func pick() -> Array:
	var free: Array = HOMES.filter(func(o: Array) -> bool:
		if o[0] == book().last or raid.ow.clan.land.owner(o[0]) != "":
			return false
		return (_clan().claims as Array).all(func(q: Array) -> bool: return _off(o[0], q) >= CLEAR))
	free.sort_custom(func(a: Array, b: Array) -> bool: return _off(a[0], _clan().claims[0]) < _off(b[0], _clan().claims[0]))
	free = free.slice(0, NEAR)
	return free.pick_random() if not free.is_empty() else []


static func _off(a: Array, b: Array) -> float:
	return Vector2(a[0], a[1]).distance_to(Vector2(b[0], b[1])) * Clan.SQUARE


static func _mid(s: Dictionary) -> Vector2:
	return (Vector2(s.claims[0][0], s.claims[0][1]) + Vector2(0.5, 0.5)) * Clan.SQUARE


## A minute of a settled band's work, all of it paid from its own vault by the clan's rules: goods come in; walls that are
## hurt are mended, or else one goes up in the next material. True when the camp looks different for it.
static func grow(s: Dictionary, _era := 0) -> bool:
	if Clan.stored(s) < HOARD:
		Clan.act(s, {"do": "won", "goods": INCOME}, 0)
	var ring: Array = Clan.edge(s)
	var hurt := ring.filter(func(k: String) -> bool: return Clan.wall(s, k)[1] < int(Clan.TIERS[Clan.wall(s, k)[0]].health)).slice(0, HANDS)
	var done := hurt
	if hurt.is_empty():
		done = ring.filter(func(k: String) -> bool: return Clan.wall(s, k)[0] < TOP).slice(0, RAISES)
	if done.is_empty():
		return false
	var before := str(s.walls)
	Clan.act(s, {"do": "mend", "by": "band", "keys": done} if not hurt.is_empty() else {"do": "raise", "by": "band", "keys": done, "to": TOP}, 0)
	for k in done:
		Clan.act(s, {"do": "work", "by": "band", "key": k, "n": 9999}, 0)
	return str(s.walls) != before


# ---------------------------------------------------------------- prizes

## Their banner is down: it is the clan's now, and so is every one they had taken from it.
func _take_prizes() -> void:
	var b := book()
	var s := _rival()
	var back: Array = s.get("prizes", [])
	for p: Array in back + [[s.name, s.mask, s.cord]]:
		if not (b.prizes as Array).any(func(o: Array) -> bool: return o[0] == p[0]):
			b.prizes.append(p)
	if not back.is_empty():
		_say("The banners they took from you are yours again.")
	_say("The banner of %s goes up by your gate, where the next lot can read it." % s.name)


## The prizes stand in a row outside the gate, two on each side of it. Drawn again only when something about them has changed.
func hang() -> void:
	var st := _clan()
	if not raid.ow.clan.has():
		_off_watch()
	var all: Array = book().prizes if raid.ow.clan.has() and not (st.claims as Array).is_empty() else []
	var as_ := str([st.claims[0], st.gate, all]) if not all.is_empty() else ""
	if as_ == _as:
		return
	_as = as_
	if _hung != null:
		_hung.queue_free()
		_hung = null
	if all.is_empty():
		return
	_hung = Node3D.new()
	raid.ow.add_child(_hung)
	var out: Vector2 = raid.Raid.SIDES[int(st.gate)]
	for i in mini(all.size(), PRIZES_AT.size()):
		var at := _mid(st) + out * 11.4 + out.rotated(PI * 0.5) * float(PRIZES_AT[i])
		var n := _banner(all[i])
		n.position = Vector3(at.x, Land.height(at.x, at.y), at.y)
		n.rotation.y = atan2(out.x, out.y)
		_hung.add_child(n)


## A taken banner: the camp's own model in the band's colour with its mask, or plain blocks outside the cel look.
func _banner(p: Array) -> Node3D:
	var root := Node3D.new()
	var col: Color = Clan.CORDS.get(p[2], Clan.CORDS.paper)
	var kit: GDScript = raid.Kit
	if not Look.cel():
		kit._part(root, kit.mesh("block"), Vector3(0, 2.0, 0), kit.mat("clan_post", Color("#4A3B2C")), Vector3.ZERO, Vector3(0.12, 4.4, 0.12))
		kit._part(root, kit.mesh("block"), Vector3(0.45, 2.9, 0), kit.mat("clan_flag_" + String(p[2]), col), Vector3.ZERO, Vector3(0.8, 2.0, 0.05))
		return root
	var pieces: GDScript = load("res://scripts/overworld_clan_pieces.gd")
	var hue := "_" + col.to_html(false)
	for key: String in ["piece_standard" + hue, "piece_standard_cloth" + hue, "piece_crest_%s_x" % p[1]]:
		var mi := MeshInstance3D.new()
		mi.mesh = pieces.mesh(key)
		mi.material_override = kit.baked_mat()
		mi.material_overlay = pieces.line()
		if key.contains("crest"):
			mi.transform = Transform3D(Basis.from_scale(Vector3(0.6, 0.6, 0.19)), Vector3(0.55, 4.1, 0))
		root.add_child(mi)
	root.scale = Vector3.ONE * PRIZE_SIZE
	return root


# ---------------------------------------------------------------- hired guards (hired.gd)

func hire() -> String:
	return Hired.hire(book(), _clan())


## Between raids two stand at the gate and the bowman inside it, while the hero is near it, and have something to say to who walks up.
func _watch() -> void:
	var hero: Vector3 = raid.ow.hero_pos
	var mid := _mid(_clan())
	if Vector2(hero.x, hero.z).distance_to(mid) > (55.0 if not _yard.is_empty() else 45.0):
		_off_watch()
		return
	var out: Vector2 = raid.Raid.SIDES[int(_clan().gate)]
	var up := {}
	for g: Dictionary in Hired.well(book()):
		var k := int(g.k)
		up[k] = true
		if not _yard.has(k):
			var kit: Dictionary = Hired.FOLK[k]
			var fig: Node3D = raid._dress({"w": kit.w, "wear": kit.wear, "bow": kit.has("r"), "guard": true})
			var at: Vector2 = mid + out * [11.9, 5.6, 11.9][k] + out.rotated(PI * 0.5) * [2.3, -3.2, -2.3][k]
			fig.position = raid.ow.mover.free_near(Vector3(at.x, 0, at.y))
			fig.position.y = Land.walk_height(fig.position.x, fig.position.z)
			fig.rotation.y = atan2(-out.x, -out.y)
			fig.set_walk(0.0)
			_yard[k] = fig
		var off: Vector3 = hero - (_yard[k] as Node3D).position
		if off.length() < 3.0 and _greet <= 0.0:
			_greet = 45.0
			_yard[k].rotation.y = atan2(-off.x, -off.z)
			_say("%s: \"%s\"" % [Hired.FOLK[k].n, (Hired.FOLK[k].hi as Array).pick_random()])
	for k: int in _yard.keys():
		if not up.has(k):
			(_yard[k] as Node).queue_free()
			_yard.erase(k)


func _off_watch() -> void:
	for k: int in _yard:
		(_yard[k] as Node).queue_free()
	_yard = {}


## Their slip runs along the foot of the clan's page: `r` is the slip THE WAR, `x` where the power slip begins.
func hire_slip(r: Rect2, x: float) -> Rect2:
	return Rect2(x, r.end.y + 14.0, r.end.x - x, 96.0)


func hire_at(r: Rect2, x: float) -> Rect2:
	var s := hire_slip(r, x)
	return Rect2(s.end.x - 262.0, s.position.y + 24.0, 238.0, 48.0)


func can_hire() -> bool:
	return Hired.roll(book()).size() < Hired.seats(_clan())


func draw_guards(pen: Object, r: Rect2, x: float) -> void:
	var s := hire_slip(r, x)
	var on: Array = Hired.said(book())
	pen.InkUi.slip(pen.h, s, 5)
	pen._ink("HIRED GUARDS, %d OF %d" % [on.size(), Hired.seats(_clan())], s.position + Vector2(24, 30), 15, pen.DIM, false)
	var wide := s.size.x - 48.0 - (262.0 if can_hire() else 0.0)
	var rows: Array = pen.h._wrap("%s. %d garlic each after a raid." % [". ".join(on), Hired.WAGE] if not on.is_empty() else "They keep the yard when raiders come, with you or without you. %d garlic each after a raid." % Hired.WAGE, 16, wide)
	for i in mini(rows.size(), 3):
		pen._ink(rows[i], s.position + Vector2(24, 52 + i * 19), 16, pen.INK, false)
	if can_hire():
		pen._button(hire_at(r, x), "HIRE, %d GARLIC" % Hired.PRICE, int(Run.data.gold) >= Hired.PRICE, 16)


# ---------------------------------------------------------------- the player's cannon

## Cast one, paid from the vault. It stands outside the gate. "" or why not.
func cast() -> String:
	var out: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][int(_clan().gate)]
	var at := _mid(_clan()) + out * 15.0
	var no: String = Clan.act(_clan(), {"do": "cast", "by": raid.ow.clan.me(), "at": [roundi(at.x * 100.0), roundi(at.y * 100.0)]}, raid.ow.clan.now())
	if no != "":
		return raid.ow.clan.said(no)
	_count("gun")
	Run.save()
	return ""


# ---------------------------------------------------------------- words, and the clan page's slip

static func wind(from: Vector2, to: Vector2) -> String:
	var d := to - from
	return WINDS[posmod(roundi(atan2(d.x, -d.y) / (TAU / 8.0)), 8)]


func _from_here(to: Vector2) -> String:
	var here := Vector2(raid.ow.hero_pos.x, raid.ow.hero_pos.z)
	return "%d m to the %s" % [roundi(here.distance_to(to)), wind(here, to)]


## Where the player's own camp is from here.
func whereabouts() -> String:
	var here: Vector3 = raid.ow.hero_pos
	return "You are home." if Clan.holds(_clan(), here.x, here.z, 6.0) else "Home is %s." % _from_here(_mid(_clan()))


func cast_at(r: Rect2) -> Rect2:
	return Rect2(r.position.x + 24, r.end.y - 72, r.size.x - 50, 48)


## The war as it stands, on a slip of paper beside the clan's page (world_hud_clan.gd is `pen`).
func draw_slip(pen: Object, r: Rect2) -> void:
	var b := book()
	var s := _rival()
	var x := r.position.x + 24.0
	var w := r.size.x - 46.0
	var y := r.position.y + 36.0
	pen.InkUi.slip(pen.h, r, 5)
	pen._ink("THE WAR", Vector2(x, y), 15, pen.DIM, false)
	for i in (b.prizes as Array).size():  # the banners taken, small, in the corner
		pen.h.draw_set_transform(Vector2(r.end.x - 50.0 - i * 40.0, r.position.y + 15.0), 0.0, Vector2.ONE * 0.36)
		pen.InkUi.banner(pen.h, Rect2(0, 0, 76, 122), Clan.CORDS[b.prizes[i][2]], b.prizes[i][1])
	pen.h.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	y += 34.0 if (b.prizes as Array).is_empty() else 48.0  # the band's name clears them
	var rows: Array = []
	if not _other().is_empty():
		_draw_two(pen, Vector2(x, y), w)
	elif int(b.raids) == 0:
		pen._title("Quiet, so far", Vector2(x, y), 26, w, pen.INK, false)
		rows.append("Nobody has come for your vault yet. They will. A full vault brings them sooner.")
	else:
		pen._title(String(s.get("name", "Raiders")), Vector2(x, y), 26, w, pen.INK, false)
		if ResourceLoader.exists(TALES):
			var lead := String((load(TALES) as GDScript).call(&"band", raid).leader)
			rows.append("Led by %s." % lead)
		if not raid._settled():
			rows.append("They have no camp. They are out there somewhere, getting their nerve back.")
		elif not s.get("seen", false):
			rows.append("The ruts of their cannon run %s from your gate. Their camp is at the end of them." % wind(_mid(_clan()), _mid(s)))
		else:
			rows.append("Their camp is %s: %s walls, %d guards, %d in the vault." % [_from_here(_mid(s)), Clan.TIERS[int(s.stage)].name, guards(), Clan.stored(s)])
	if _other().is_empty():
		rows.append(_soon())
	if int(b.raids) > 0 and _other().is_empty():
		rows.append("Raids held %d, lost %d.%s" % [int(b.held), int(b.lost), " Banners pulled down: %d.%s" % [int(b.banner), " They hold %d of yours." % (s.prizes as Array).size() if s.has("prizes") else ""] if int(b.banner) > 0 else ""])
	y += 34.0
	for row: String in rows:
		for line: String in pen.h._wrap(row, 16, w):
			pen._ink(line, Vector2(x, y), 16, pen.INK, false)
			y += 21.0
		y += 7.0
	var c := cast_at(r)
	var gun: Variant = _clan().get("gun")
	pen._ink("YOUR CANNON", Vector2(x, c.position.y - 118.0), 15, pen.DIM, false)
	var text := "It stands %s. Take its rope, and point it at their wall." % _from_here(Vector2(gun[0], gun[1]) * 0.01) if gun is Array \
		else "None. Down every raider and theirs is yours, or cast one: %s." % raid.ow.clan.words(Clan.cut(_clan(), Clan.GUN_COST))
	var at := c.position.y - 94.0
	for line: String in pen.h._wrap(text, 16, w):
		pen._ink(line, Vector2(x, at), 16, pen.INK, false)
		at += 21.0
	if not gun is Array:
		pen._button(c, "CAST A CANNON", int(_clan().stage) >= 1, 18)


## The two bands: each one's name in its colour's place, where its camp is, and what is known of it.
func _draw_two(pen: Object, at: Vector2, w: float) -> void:
	var y := at.y - 4.0
	var two := [_rival(), _other()]
	two.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.name) < String(b.name))  # they change places: not here
	var rows: Array = []
	for s: Dictionary in two:
		rows.append([s.name])
		if not _camped(s):
			rows.append("No camp. Getting their nerve back.")
		elif not s.get("seen", false):
			rows.append("Not found yet. Ruts run %s from your gate." % wind(_mid(_clan()), _mid(s)))
		else:
			rows.append("%s: %s walls, %d in the vault.%s" % [_from_here(_mid(s)), Clan.TIERS[int(s.stage)].name, Clan.stored(s), " A wall is down." if _open(s) else ""])
	rows.append(_soon())
	var held := 0
	for s: Dictionary in two:
		held += (s.get("prizes", []) as Array).size()
	rows.append("Held %d, lost %d, banners taken %d.%s" % [int(book().held), int(book().lost), int(book().banner), " They hold %d of yours." % held if held > 0 else ""])
	for row: Variant in rows:
		if row is Array:
			pen._title(row[0], Vector2(at.x, y + 5.0), 26, w, pen.INK, false)
			y += 27.0
			continue
		for line: String in pen.h._wrap(row, 15, w):
			pen._ink(line, Vector2(at.x, y), 15, pen.INK, false)
			y += 19.0
		y += 7.0


static func _open(s: Dictionary) -> bool:
	return Clan.edge(s).any(func(k: String) -> bool: return int(Clan.wall(s, k)[1]) <= 0)


func _soon() -> String:
	if due() >= 0.0:
		return "They are on the road now."
	if Clan.stored(_clan()) < WORTH:
		return "Your vault is not worth a raid yet."
	if not _rival().is_empty() and not _able(_rival()) and not _able(_other()):
		return "They are too few to raid you for a while."
	return "The next raid is %s." % ("a good while off" if float(book().left) > 900.0 else "a few minutes off" if float(book().left) < 420.0 else "not far off")

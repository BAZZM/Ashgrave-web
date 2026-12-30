extends RefCounted
## The Tally Post (docs/HUNTS.md): three hunts to choose from, new each day and each time one is handed in, and the marked: named
## foes, three of them out each day at spots that are the same for every player, whom only a contract lets the hero fight.
## data/hunts.json has the marked, the prizes and the words; world_hud_hunts.gd is the page. In the east's pack; overworld.gd `hunting()`
## makes it, asked by the Tally Post, and by overworld_duels.gd once a second for the marked.
##
## The hunt in hand is the save's `task`, as it always was (foe, need, have, gold, xp), with two keys more: `tier` (0 easy to 2 hard)
## and `prize`. The save's `hunts`: day and n (hunts handed in that day) that the three `slips` were drawn for, `streak`,
## `contract` ({key, day}: the marked foe to be fought, kept until it is down), `down` (key -> the day it was last beaten).
##
## A marked foe is a quest foe (quest_foes.gd) whose row is put in with foes.json `quest` when this is made, and stands while its `when` holds. Without
## its contract it is a thing to look at (`_gate`). Test: `--hunts-bot`, `--marked=KEY` stands that one before the hero.

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Toff := preload("res://scripts/toff_kit.gd")
const YES := ["flag:marked"]  # a flag nobody sets reads as "", which is what this asks
const NO := ["flag:marked=never"]
const NEAR := 95.0
const FAR := 130.0
const SEEN := 34.0
const TOWN := 58.0  # clear of the houses

var ow: Overworld
var bot: RefCounted
var forced := ""
static var clock := -1  # a test holds the day here
var _rows := {}
var _out := {}  # key -> {day, at, up}: who is out now
var _told := {}


func _init(world: Overworld) -> void:
	ow = world
	_put_in()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--marked="):
			forced = "mk_" + a.trim_prefix("--marked=")
		if a.begins_with("--hunts-bot"):
			bot = (load("res://scripts/hunts_bot.gd") as GDScript).new(self)


static func today() -> int:
	return clock if clock >= 0 else int(Time.get_unix_time_from_system() / 86400.0)


static func book() -> Dictionary:
	if not Run.data.get("hunts") is Dictionary:
		Run.data["hunts"] = {}
	return Run.data.hunts


static func words(key: String) -> String:
	return str(Content.file("hunts")[key])


# ---------------------------------------------------------------- the three slips

## The three hunts on the post. They stay while one of them is in hand.
static func slips() -> Array:
	var b := book()
	if b.get("slips") is Array and (b.slips as Array).size() == 3 and (int(b.get("day", -1)) == today() or not Run.data.task.is_empty()):
		return b.slips
	if int(b.get("day", -1)) != today():
		b["day"] = today()
		b["n"] = 0
	b["slips"] = _draw(int(b.n))
	Run.save()
	return b.slips


## Three foes of the hero's own rung, each of another land than the ones before while there is one: the hard one from the best the hero could
## be sent after, the others from those below.
static func _draw(n: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash("tally %d %d" % [today(), n])
	var me := Run.combat_level()
	var ids: Array = Land.FOES.keys().filter(func(id: String) -> bool:
		return int(Land.FOES[id].level) <= me + 9 and Land.FOES[id].get("role", "") != "healer" and Land.biome_of(id) != "")
	ids.sort_custom(func(a: String, b: String) -> bool:
		var la := int(Land.FOES[a].level)
		var lb := int(Land.FOES[b].level)
		return la > lb or la == lb and a < b)
	var out: Array = []
	var lands: Array = []
	for tier: int in [2, 1, 0]:
		var most: int = me + [2, 4, 9][tier]
		var pool := ids.filter(func(id: String) -> bool: return int(Land.FOES[id].level) <= most)
		if pool.is_empty():
			pool = ids.slice(-1)
		pool = pool.slice(0, 3 if tier == 2 else 4)
		var elsewhere := pool.filter(func(id: String) -> bool: return not Land.biome_of(id) in lands)
		if not elsewhere.is_empty():
			pool = elsewhere
		var foe: String = pool[r.randi() % pool.size()]
		ids.erase(foe)
		lands.append(Land.biome_of(foe))
		var t: Dictionary = Content.list("hunts", "tiers")[tier]
		var lvl := int(Land.FOES[foe].level)
		var k := float(t.pay) * int(t.need) / 3.0
		out.push_front({"tier": tier, "foe": foe, "need": int(t.need), "gold": roundi((lvl * 25 + 40) * k), "xp": roundi((lvl * 29 + 40) * k), "prize": _prize(r, tier, lvl)})
	return out


## What a hunt gives besides garlic: materials, now and then a whetstone, and for the hard one a weapon of its own, which the slip names.
static func _prize(r: RandomNumberGenerator, tier: int, level: int) -> Dictionary:
	if tier == 2:
		return {"arms": r.randi() & 0x7fffffff, "level": maxi(Run.skill("blade"), 1)}
	if tier == 1 and r.randf() < 0.45:
		return {"stones": 1}
	for w: Dictionary in Content.list("hunts", "wants"):
		if level <= int(w.to):
			var ids: Array = w.mats.keys()
			var id: String = ids[r.randi() % ids.size()]
			return {"mats": {id: int(w.mats[id]) + tier}}
	return {}


## A prize's weapon, made but not yet known to the game.
static func weapon(prize: Dictionary, from := "elite") -> Dictionary:
	return Run.arms().call(&"forge", int(prize.arms), int(prize.level), {"from": from})


static func prize_text(prize: Dictionary) -> String:
	if prize.has("arms"):
		var w := weapon(prize)
		return "%s, %s %s" % [w.name, "an" if str(w.rarity)[0] in "aeiou" else "a", "%s %s" % [w.rarity, {"twin": "pair of blades", "chain": "chain weapon"}.get(w.family, w.family)]]
	if prize.has("stones"):
		return "a whetstone"
	for id: String in prize.get("mats", {}):
		return "%s x%d" % [str(Craft.MATS[id].name).to_lower(), int(prize.mats[id])]
	return ""


static func streak() -> int:
	return int(book().get("streak", 0))


## What the streak and the skill's marks add to a hunt's pay, percent.
static func extra() -> int:
	var s: Dictionary = Content.file("hunts").streak
	return mini(streak(), int(s.most)) * int(s.step) + roundi(Run.mark("slaying", "pay") * 100.0)


static func pay(gold: int) -> int:
	return roundi(gold * (1.0 + extra() / 100.0))


func take(i: int) -> void:
	var s: Dictionary = slips()[i]
	Run.data.task = {"foe": str(s.foe), "need": int(s.need), "have": 0, "gold": pay(int(s.gold)), "xp": int(s.xp), "tier": int(s.tier), "prize": (s.prize as Dictionary).duplicate(true)}
	Run.captions.append("Tallyman: \"%d of the %ss in %s. There is %d garlic in it, and %s.\"" % [s.need, Land.FOES[s.foe].name, Land.region_of(s.foe), Run.data.task.gold, prize_text(s.prize)])
	Run.save()
	lead("hunt")


## Handing a hunt back unfinished: the streak is gone.
func drop() -> void:
	Run.data.task = {}
	book()["streak"] = 0
	Run.captions.append(words("dropped"))
	Run.save()


## The Tallyman has paid the garlic for `task` (overworld_interact.gd `_task_talk`): its prize, one more in the streak, three new slips.
func paid(task: Dictionary) -> void:
	var b := book()
	b["streak"] = streak() + 1
	b["n"] = int(b.get("n", 0)) + 1
	b.erase("slips")
	var got := give(task.get("prize", {}))
	if got != "":
		Run.captions.append("And from under the counter: %s." % got)
	if streak() > 1:
		Run.captions.append("%d hunts in a row. The next pays %d%% more." % [streak(), extra()])
	Run.save()


## A prize goes in the bag. What it was.
static func give(prize: Dictionary, from := "elite") -> String:
	var said := prize_text(prize)
	if prize.has("arms"):
		var arms: Variant = Run.arms()
		var row := weapon(prize, from)
		var id: String = arms.id_of(int(prize.arms))
		if Items.exists(id):
			return ""
		arms.register(id, row)
		said = str(Run.Loot.grant({"id": id, "n": 1, "rarity": row.rarity})).trim_prefix("+ ")
	Run.add_whetstones(int(prize.get("stones", 0)))
	for id: String in prize.get("mats", {}):
		Run.add_mat(id, int(prize.mats[id]))
	return said


## The embers lead to the hunt, or to the marked foe (`job`: "hunt" or "marked").
func lead(job: String) -> void:
	var gd: Variant = ow.guide
	if gd == null:
		return
	gd.toggle_job(true)
	if job == "marked":
		gd.job = job


func open_post() -> void:
	slips()
	ow.hud.open("board")
	ow.hud.tab = "tally"
	ow.hud._say((Content.list("hunts", "says")).pick_random())


# ---------------------------------------------------------------- the marked

static func marked() -> Array:
	return Content.list("hunts", "marked")


static func row(key: String) -> Dictionary:
	for r: Dictionary in marked():
		if r.id == key:
			return r
	return {}


## The three that are out on a day, the same for everybody: one from each five of the list, which goes from the mildest to the worst.
## Each five go round in an order of their own, so all fifteen are out within any five days that begin together.
static func out_on(day: int) -> Array:
	var all := marked()
	var out: Array = []
	for five in all.size() / 5:
		var order: Array = [0, 1, 2, 3, 4]
		var r := RandomNumberGenerator.new()
		r.seed = hash("marked %d %d" % [five, day / 5])
		for i in range(4, 0, -1):
			var j := r.randi() % (i + 1)
			var was: int = order[i]
			order[i] = order[j]
			order[j] = was
		out.append(str(all[five * 5 + int(order[day % 5])].id))
	return out


static func land_of(key: String) -> String:
	return Land.biome_of(str(row(key).like))


## Where a marked foe stands on a day: open ground of its own land, from the day and its name alone.
static func spot(key: String, day: int) -> Vector2:
	var b := land_of(key)
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s %d" % [key, day])
	for i in 6000:
		var p := Vector2(r.randf_range(Land.X_MIN + 14.0, Land.X_MAX - 14.0), r.randf_range(Land.Z_MIN + 14.0, Land.Z_FAR - 14.0))
		if Land.biome(p.x, p.y) == b and _fits(p):
			return p
	return ow_anchor(b)


static func ow_anchor(b: String) -> Vector2:
	return (load("res://scripts/overworld_guide.gd") as GDScript).get_script_constant_map().ANCHORS[b]


## Dry and level, away from the landmarks (as neil.gd `fits`).
static func _fits(p: Vector2) -> bool:
	if not Land.in_bounds(p.x, p.y) or Land.water_dist(p.x, p.y) < 9.0 or Land.lake_dist(p.x, p.y) < Land.LAKE_R + 5.0:
		return false
	for town: Vector2 in [Land.VILLAGE, Land.SPA, Land.SALT, Land.HOWARTH, Land.HAWTON, Land.PRIORY]:
		if p.distance_squared_to(town) < TOWN * TOWN:
			return false
	for pl: Dictionary in Land.PLACES:
		if p.distance_squared_to(pl.pos) < 16.0 * 16.0:
			return false
	var low := INF
	var high := -INF
	for i in 8:
		var q := p + Vector2.from_angle(TAU * i / 8.0) * 4.0
		if not Land.in_bounds(q.x, q.y) or Land.is_water(q.x, q.y):
			return false
		var h := Land.walk_height(q.x, q.y)
		low = minf(low, h)
		high = maxf(high, h)
	return high - low < 1.1


## The marked foe whose contract the hero holds, or "".
static func held() -> String:
	var c: Variant = book().get("contract")
	return str(c.key) if c is Dictionary and not row(str(c.get("key", ""))).is_empty() else ""


static func beaten(key: String) -> int:
	return int((Run.data.tally.get("foe", {}) as Dictionary).get(key, 0))


## Beaten on this day already.
static func down(key: String, day: int) -> bool:
	return int((book().get("down", {}) as Dictionary).get(key, -1)) == day


static func bounty(key: String) -> int:
	return pay(int(row(key).bounty) * (2 if beaten(key) == 0 else 1))


## Takes the contract. "" or why not.
func sign_for(key: String) -> String:
	var r := row(key)
	if Run.skill("slaying") < int(r.slay):
		return words("shut") % int(r.slay)
	book()["contract"] = {"key": key, "day": today()}
	Run.captions.append("Tallyman: \"%s. %s, by the lantern. Bring back the lantern.\"" % [r.name, Land.BIOMES[land_of(key)].name])
	Run.save()
	_who()
	lead("marked")
	return ""


func hand_back() -> void:
	book().erase("contract")
	Run.save()
	_who()


## Where the embers lead for the contract in hand (overworld_guide.gd), or {}.
func goal() -> Dictionary:
	var key := held()
	if key == "" or not _out.has(key):
		return {}
	return {"quest": "", "pos": _out[key].at, "label": str(row(key).name), "r": 3.0}


## Every marked foe's row goes in with the quest foes and its table with the loot, in copies (Content's own are read-only).
func _put_in() -> void:
	for r: Dictionary in marked():
		_rows[r.id] = {"like": r.like, "rig": r.like, "name": r.name, "title": r.title, "level": r.level, "hp": r.hp, "dmg": r.dmg, "scale": r.scale, "accent": r.accent,
			"place": "marked", "at": [0.0, 0.0], "land": land_of(r.id), "count": 1, "when": NO, "barks": r.barks}
	var foes := Content.file("foes").duplicate()
	foes.quest = (foes.quest as Dictionary).merged(_rows)
	Content._files["foes"] = foes
	var loot := Content.file("loot").duplicate()
	loot.tables = (loot.tables as Dictionary).duplicate()
	for r: Dictionary in marked():
		var own: Dictionary = loot.tables.get(r.like, {})
		loot.tables[r.id] = {"kind": "elite", "pools": own.get("pools", []), "entries": own.get("entries", [])}
	Content._files["loot"] = loot


## Who is out: the day's three that are still up, and the one whose contract is held, at the spot of the day it was signed.
func _who() -> void:
	var want := {}
	for key: String in out_on(today()):
		if not down(key, today()):
			want[key] = today()
	if held() != "":
		want[held()] = int(book().contract.day)
	if forced != "" and not down(forced, today()):
		want[forced] = today()
	var me := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	for key: String in _out.keys():
		var o: Dictionary = _out[key]
		if want.get(key, -1) != o.day and (not o.up or me.distance_to(o.at) > SEEN or down(key, today())):
			_stand(key, false)
			_out.erase(key)
	for key: String in want:
		if not _out.has(key):
			_out[key] = {"day": want[key], "at": spot(key, want[key]) if key != forced else me + Vector2(0, 9), "up": false, "set": false}
	var marks: Array = []
	if held() != "" and _out.has(held()):
		marks = [_out[held()].at]
	ow.set_meta("hunt_marks", marks)


## Once a second while the land runs and nobody is fighting (overworld_duels.gd).
func tick() -> void:
	if ow.war != null or not ow.started:
		return
	var qf: RefCounted = ow.duels.qfoes
	for key: String in _out.keys():
		if qf != null and _out[key].up and int(qf.gone.get(key, 0)) > 0:
			_won(key)
	_who()
	var me := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	for key: String in _out:
		var o: Dictionary = _out[key]
		var off := me.distance_to(o.at)
		if o.up and off > FAR:
			_stand(key, false)
		elif not o.up and off < NEAR and ow.mover.chunks_ready(Vector3(o.at.x, 0.0, o.at.y)):
			if not o.set:
				o.at = _room(o.at)
				o.set = true
			_stand(key, true)
	if qf != null:
		for e: Dictionary in qf.ents:
			if _rows.has(e.quest) and is_instance_valid(e.node):
				_gate(e)
				_see(e, me)
	if bot != null:
		bot.tick()


## Free ground at the spot or by it.
func _room(at: Vector2) -> Vector2:
	for i in 61:
		var p := at + Vector2.from_angle(i * 2.4) * (sqrt(float(i)) * 1.6)
		var free := true
		for k in 9:
			var q := p + (Vector2.from_angle(TAU * k / 8.0) * 1.8 if k < 8 else Vector2.ZERO)
			var v := Vector3(q.x, 0.0, q.y)
			free = free and ow.mover.is_free(v) and not Land.is_water(q.x, q.y) and not (ow.clan != null and ow.clan.home(v))
		if free:
			return p
	return at


## Lets quest_foes.gd stand it, or takes it away.
func _stand(key: String, up: bool) -> void:
	var r: Dictionary = _rows[key]
	_out[key].up = up
	r.at = [_out[key].at.x, _out[key].at.y]
	r.when = YES if up else NO
	var qf: RefCounted = ow.duels.qfoes
	if qf != null:  # else overworld_duels.gd loads it within the second, now that a row is due
		qf.gone.erase(key)
		qf.tick()


## Its lantern, and whether it can be fought: only with its contract in hand. Without, it is a thing to look at.
func _gate(e: Dictionary) -> void:
	if not e.has("lantern"):
		e.lantern = true
		_lantern(e.node, float(row(e.quest).scale))
		e.height = 3.0 * float(row(e.quest).scale)  # its name stands clear of the lantern
	if held() == e.quest:
		e.type = "qfoe"
		e.erase("use")
		e.erase("verb")
	else:
		e.type = "spot"
		e.verb = "LOOK"
		e.use = _look.bind(str(e.quest))


func _look(key: String) -> void:
	var r := row(key)
	Run.captions.append("%s. %s" % [r.name, r.did])
	Run.captions.append("Contracts are signed at the Tally Post in Ballusbag%s." % (" (Slaying %d)" % int(r.slay) if Run.skill("slaying") < int(r.slay) else ""))


func _see(e: Dictionary, me: Vector2) -> void:
	if not _told.has(e.quest) and me.distance_to(Vector2(e.pos.x, e.pos.z)) < SEEN:
		_told[e.quest] = true
		Run.captions.append("A lantern on a pole, on somebody's back. That is %s." % e.label)


## A pole on its back with a red paper lantern lit at the top and the Tallyman's bill hanging under it: seen across a field, and in the fight too.
static func _lantern(v: Node3D, scale_: float) -> void:
	var rig := Node3D.new()
	rig.name = "MarkedLantern"
	v.add_child(rig)
	var k := maxf(absf(v.scale.y), 0.01)
	rig.scale = Vector3.ONE * scale_ / k
	var o := Toff._new()
	var top := Vector3(0, 2.75, 0.62)
	Toff._bar(o, Vector3(0, 0.75, 0.3), top, 0.06, Toff.INK)
	Toff._bar(o, top, top + Vector3(0.62, 0.05, 0.02), 0.05, Toff.INK)
	Toff._bar(o, top + Vector3(-0.12, -0.02, 0), top + Vector3(-0.12, -1.0, 0), 0.03, Toff.INK)
	# The bill: a strip of paper with strokes on it and a red thumb.
	Toff._block(o, Transform3D(Basis.IDENTITY, top + Vector3(0.0, -1.05, 0.05)), 0.34, 0.98, 0.03, Toff.PAPER)
	for i in 4:
		Toff._block(o, Transform3D(Basis.IDENTITY, top + Vector3(0.0, -0.25 - i * 0.17, 0.05)), 0.22 - 0.05 * (i % 2), 0.05, 0.045, Toff.INK)
	Toff._block(o, Transform3D(Basis.IDENTITY, top + Vector3(0.07, -0.98, 0.05)), 0.12, 0.12, 0.045, Toff.RED)
	var lamp := top + Vector3(0.58, -0.62, 0.02)
	for y: float in [-0.05, 0.5]:
		Toff._box(o, lamp + Vector3(0, y, 0), Vector3(0.24, 0.07, 0.24), Toff.INK)
	Toff._commit({"root": rig}, o, Kit.baked_mat(), true)
	var lit := Toff._new()
	Toff._lathe(lit, lamp, [[0.11, 0.0], [0.25, 0.1], [0.28, 0.25], [0.25, 0.4], [0.11, 0.5]], 10, [Color("#FF5A2A"), Color("#FF7A34"), Color("#FF7A34"), Color("#FF5A2A")])
	Toff._commit({"root": rig}, lit, Mats.std({"albedo_color": Color.WHITE, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}, "hunts|lamp"), false)


## A marked foe is down: the bounty, a weapon for certain, a whetstone, the hunter's XP, and its land the calmer for it.
func _won(key: String) -> void:
	var r := row(key)
	var first := beaten(key) <= 1
	var gold := pay(int(r.bounty) * (2 if first else 1))
	_stand(key, false)
	(book().get_or_add("down", {}) as Dictionary)[key] = today()
	if held() == key:
		book().erase("contract")
	Run.data.gold += gold
	Run.add_whetstones(1)
	Run.tally("did", "marked")
	Sfx.ui("coin")
	Run.captions.append("%s is crossed off. %d garlic%s, and a whetstone." % [r.name, gold, ", double for the first time" if first else ""])
	var got := give({"arms": randi() & 0x7fffffff, "level": maxi(Run.skill("blade"), int(r.level))}, "boss" if int(r.slay) >= 10 else "elite")
	if got != "":
		Run.captions.append("Under the lantern, wrapped in the bill: %s." % got)
	Run.train("slaying", int(r.level) * 20 + 40)
	var b := land_of(key)
	var bk: Array = Run.data.bk.get(b, [0, 0])
	Run.data.bk[b] = [int(bk[0]), int(bk[1]) + 1]
	if first and marked().all(func(m: Dictionary) -> bool: return beaten(m.id) > 0):
		Run.captions.append(words("all_down"))
	Run.save()

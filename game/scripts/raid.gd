extends RefCounted

## Raids on the player's camp, on the story's land (overworld.gd holds it as `raid`). A first test, on its own save only:
## `--start=raid` (`?start=raid` on the page) begins beside a small timber camp with goods in its vault, and raids come one
## after another, each a hand stronger once one was beaten off. raid_sim.gd is the rules; this shows them: the raiders and
## their cannon, the hero's place in the fight, the alarm and the report. The fight's keys, tells and bars are War's
## (war_fight.gd takes this for its `war`). Game arguments: `--raid-in=N` (seconds to the first raid) and `--raid-seed=N`
## (where they come from); `--raid-camp=N` begins outside the rival's camp instead, on spot N of war_rules.gd CAMP, cannon at hand.
## The hero walks, jumps and dashes by the land's own movement and only a blow,
## a shove and a stagger are the rules'.

const Raid := preload("res://scripts/raid_sim.gd")
const Camp := preload("res://scripts/camp_sim.gd")
const Gun := preload("res://scripts/camp_gun.gd")
const Sim := preload("res://scripts/war_sim.gd")
const Rules := preload("res://scripts/war_rules.gd")
const World := preload("res://scripts/war_world.gd")
const Fight := preload("res://scripts/war_fight.gd")
const Clan := preload("res://scripts/clan.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Geo := preload("res://scripts/build_geo.gd")
const Mats := preload("res://scripts/mats.gd")
const Look := preload("res://scripts/look.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const ME := "me"
const HIDE := 110.0
const SHOW := 95.0
const INK := Color("#0D0F1A")
const PAPER := Color("#EFE7D2")
const RED := Color("#D23A2A")
## Seconds before the first raid, and between the end of one report and the next horn.
const FIRST := 40.0
const NEXT := 75.0
## Within this many metres a raider's mask is seen.
const SEEN := 14.0

var ow: Overworld
var rules: RefCounted
var sim: RefCounted
var fight: RefCounted
## What war_fight.gd asks of its `war`: a bot plays the hero (the check does), and War's own log.
var auto := false
var fight_mode := false
## Raids come by themselves; the check turns this off and calls begin().
var calls := true
## The report on screen, or {}.
var report := {}
var strength := int(Rules.RAID.crew)

## This is the shared war (war_online.gd), whose rules are a server's.
var online := false
## The fight is at the rival's camp (camp_sim.gd), not at the player's own.
var away := false
## The player's cannon (camp_gun.gd).
var cannon: RefCounted
## What brings raids into the story's own save (feud.gd, in the east's pack): when they come, how the rival grows, what is won.
## Null on the raid test's save, which has its own quick clock, and in the shared war.
var feud: RefCounted

var _wait := FIRST
var _seed := 0
var _pick := -1
var _acc := 0.0
var _figs := {}
var _prev := {}
var _push := Vector3.ZERO
var _gun: Node3D
var _balls: Array = []
var _puffs: Array = []
var _sacks := {}
var _cloth: Node3D
var _told := ""
var _old := {}  # the clan as it was, to plant again

## What the last raid did, as far as anybody of the clan saw it (raid_scar.gd), {} before one; and the map it is shown on
## (raid_scar_page.gd). Both come with the land's pack: without it there is the written report alone.
const SCAR := "res://scripts/raid_scar.gd"
var scar := {}
var _scar: RefCounted
var _scar_page: RefCounted


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	cannon = Gun.new(self)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--raid-in="):
			_wait = float(a.trim_prefix("--raid-in="))
		elif a.begins_with("--raid-seed="):
			_seed = int(a.trim_prefix("--raid-seed="))
		elif a.begins_with("--raid-camp="):
			_pick = int(a.trim_prefix("--raid-camp="))


## When the hero last went down, in milliseconds.
var _struck_out := -10000


func on() -> bool:
	return rules != null


## The land is being left: what holds each other here is let go of, or it would stay for good.
func let_go() -> void:
	if fight != null:
		fight.war = null
	cannon.raid = null
	if feud != null:
		feud.raid = null
	feud = null
	rules = null
	sim = null
	fight = null


## Seconds until the next raid when it is near enough to say so, else -1.
func due() -> float:
	if on() or not calls or ow.clan == null or not ow.clan.has():
		return -1.0
	if feud != null:
		return feud.due()
	return _wait if _wait < 60.0 and (rival().is_empty() or Clan.power(rival()) >= int(Clan.POWER.square)) else -1.0


## How far round the clan's land wild things stay away: well off while a raid may come over it, else only out of the camp.
func apart() -> float:
	return 90.0 if feud == null or on() and not away else 1.5


func tick_part() -> float:
	return clampf(_acc / Sim.TICK, 0.0, 1.0)


func _spot(cm: Vector2i) -> Vector3:
	return Vector3(cm.x * 0.01, Land.walk_height(cm.x * 0.01, cm.y * 0.01), cm.y * 0.01)


func figure(id: String) -> FighterVisual:
	return ow.hero if id == ME else _figs.get(id)


func where(id: String) -> Vector3:
	return ow.hero_pos if id == ME else _spot(Vector2i(sim.players[id].x, sim.players[id].z)) if not _figs.has(id) else (_figs[id] as Node3D).position


# ---------------------------------------------------------------- a raid begins and ends

func begin(seed_ := 0) -> void:
	if on() or ow.clan == null or not ow.clan.has():
		return
	report = {}
	var st: Dictionary = ow.clan.state()
	_old = {"name": st.name, "mask": st.mask, "cord": st.cord}
	away = false
	rules = Raid.new(st, _world(), _land, ow.clan._show, strength, seed_ if seed_ != 0 else (randi() | 1), int(Time.get_unix_time_from_system()))
	rules.buildings = func() -> Array: return Run.data.builds
	sim = rules.sim
	_tale({"e": "muster"})
	if Run.data.rival.is_empty():
		Run.data.rival = Clan.band(Rules.RAID.band.name, Rules.RAID.band.mask, Rules.RAID.band.cord, rules.rep.began)
	rules.rival = Run.data.rival
	rules.who = {ME: ow.clan.me()}
	if ResourceLoader.exists(SCAR):
		_scar = (load(SCAR) as GDScript).new()
		_scar.begin(st, rules.rep.from, sim.tick, int(rules.rep.began))
		if _scar_page != null:
			_scar_page.on = false
	rules.before_fall = func() -> void: ow.clan.harm.clear_ruins()
	_join()
	Sfx.want(["horn", "cannon", "wall_fall", "bow_loose"])
	Music.battle(true)
	_gun = _gun_node(rules._gun_at())
	_cloth = _hang_cloth(ow.build.camp, ow.clan.state())
	_alarm("A HORN TO THE %s" % String(rules.rep.from).to_upper(), "Strangers gather to the %s of your land, %d of them, with a cannon." % [rules.rep.from, rules.rep.raiders])
	_horn(2)


func _world() -> Dictionary:
	return {"bank": {"x": roundi(Land.START.x * 100.0), "z": roundi(Land.START.z * 100.0), "r": 300}, "gear": World.gear(),
		"town": {"x": roundi(Land.VILLAGE.x * 100.0), "z": roundi(Land.VILLAGE.y * 100.0), "r": roundi(Land.WALL_R * 100.0)}}


## The hero into the fight, with the weapon and bow they wear.
func _join() -> void:
	var weapon := Items.stand_in(String(Run.data.equipped.get("weapon", "")))
	var bow := String(Run.data.equipped.get("ranged", ""))
	rules.join(ME, "You", _cm(ow.hero_pos), weapon if sim.gear.has(weapon) else Rules.KIT.weapon, bow if sim.gear.has(bow) else "")
	fight = Fight.new(self, ME)
	_push = Vector3.ZERO
	_acc = 0.0


# ---------------------------------------------------------------- the rival's own camp

func rival() -> Dictionary:
	return Run.data.rival


func _settled() -> bool:
	return not rival().is_empty() and not rival().band and not rival().claims.is_empty()


func _camp_off(p: Vector3) -> float:
	if not _settled():
		return INF
	var q: Array = rival().claims[0]
	return Vector2(p.x, p.z).distance_to(Vector2((q[0] + 0.5) * Clan.SQUARE, (q[1] + 0.5) * Clan.SQUARE))


## Wild things keep off the rival's camp as well.
func guards_land(home: Vector3) -> bool:
	return _camp_off(home) < 70.0 or feud != null and feud.other_off(home) < 70.0


## The band pitches a camp, on one of the spots known to be good (`spots`, as CAMP.homes has them) that is not the player's land.
func settle(pick := -1, spots: Array = Rules.CAMP.homes) -> void:
	if rival().is_empty():
		Run.data.rival = Clan.band(Rules.RAID.band.name, Rules.RAID.band.mask, Rules.RAID.band.cord, ow.clan.now())
	var homes: Array = spots.filter(func(o): return not o[0] in ow.clan.state().get("claims", []))
	var o: Array = homes[pick if pick >= 0 else randi() % homes.size()]
	Clan.settle(rival(), o[0], o[1], o[2], int(Rules.CAMP.tier), Rules.CAMP.goods)
	rival()["seen"] = false
	rival()["down"] = []
	ow.clan._show()


func _go_there() -> void:
	_pick = -1
	var out: Vector2 = Raid.SIDES[int(rival().gate)]
	var q: Array = rival().claims[0]
	var mid := (Vector2(q[0], q[1]) + Vector2(0.5, 0.5)) * Clan.SQUARE
	var by := mid + out * 34.0
	ow.hero_pos = Vector3(by.x, 0, by.y)
	ow.terrain._update_chunks(true)
	ow.hero_pos = ow.mover.free_near(ow.hero_pos)
	ow.mover._relocate(ow.hero_pos, "raid")
	ow.hero_yaw = atan2(out.x, out.y)
	ow.cam_yaw = ow.hero_yaw
	ow.clan.state()["gun"] = [roundi((ow.hero_pos.x + 2.0) * 100.0), roundi((ow.hero_pos.z + 1.0) * 100.0)]
	_wait = 600.0


## How many guards stand there now: the ones downed lately are not back yet.
func _guards() -> int:
	var t: int = ow.clan.now()
	rival()["down"] = (rival().get("down", []) as Array).filter(func(d): return t - int(d) < int(Rules.CAMP.back))
	return maxi((int(Rules.CAMP.guards) if feud == null else feud.guards()) - rival().down.size(), 0)


func visit(seed_ := 0) -> void:
	if on() or not _settled():
		return
	away = true
	rules = Camp.new(rival(), _world(), _land, ow.clan._show, _guards(), seed_ if seed_ != 0 else (randi() | 1), ow.clan.now())
	sim = rules.sim
	_tale({"e": "muster"})
	_join()
	_cloth = _hang_cloth(Clan.camp(rival()), rival())
	if not rival().get("seen", false):
		rival()["seen"] = true
		_alarm("%s'S CAMP" % String(rival().name).to_upper(), "It is on your map now: %s walls, %d guards, %d things in the vault." % [Clan.TIERS[int(rival().stage)].name, rules.crew.size(), Clan.stored(rival())])
		Run.save()


## The visit is over: what the hero got away with is theirs.
func _home_again() -> void:
	var got: Dictionary = rules.carry
	var n := 0
	for m in got:
		Run.add_mat(m, int(got[m]))
		n += int(got[m])
	if n > 0:
		_alarm("AWAY WITH %d" % n, "In your bag: %s." % ow.clan.words(got))
		_tale({"e": "home", "n": n})
	if rules.rep.banner:
		# Their land is lost and their power broken: no raids until it has grown back, and then a new camp somewhere else.
		var b: Dictionary = Clan.band(rival().name, rival().mask, rival().cord, ow.clan.now())
		b.members.band.power = 0
		Run.data.rival = b
		var word := _tale({"e": "moved"})
		_alarm("THEIR BANNER IS DOWN", word if word != "" else "%s has no camp and no power. They will be back, somewhere else." % b.name)
	_clear()
	away = false
	_wait = maxf(_wait, 30.0)
	ow.clan._show()
	ow.mover.settle_position("camp")
	ow._collect_ents()
	Run.save()


func _end() -> void:
	report = rules.rep
	if _scar != null and _scar.tells(_scar.rec):
		scar = _scar.rec
		keep_scar()
		show_scar()
	_scar = null
	if feud != null:
		feud.ended()
	_clear()
	if (report.lost as Dictionary).is_empty() and not report.banner:
		strength = mini(strength + 1, (Rules.RAID.kits as Array).size())
	_wait = NEXT
	ow._collect_ents()
	Run.save()
	Sfx.ui("quest")


## The last raid's map, kept in the story's save with the rest of the clan war (feud.gd's book).
func keep_scar() -> void:
	if feud != null:
		feud.book()["scar"] = scar
		Run.save()


## Whether there is one to look at.
func has_scar() -> bool:
	if scar.is_empty() and feud != null and Run.data.get("feud") is Dictionary and Run.data.feud.has("scar") and ResourceLoader.exists(SCAR):
		scar = load(SCAR).clean(Run.data.feud.scar)
		if scar.is_empty():
			Run.data.feud.erase("scar")
	return not scar.is_empty()


func show_scar() -> void:
	if _scar_page == null:
		_scar_page = (load("res://scripts/raid_scar_page.gd") as GDScript).new(self)
	_scar_page.on = true


## What the raid did is on screen, as a map or as written: over the land, with no HUD screen open.
func paper() -> bool:
	return _scar_on() or not report.is_empty()


func _scar_on() -> bool:
	return _scar_page != null and _scar_page.on


## What of the raid somebody of the clan can see this tick: the hero and the hired guards on their feet, and the raiders with a sack.
func _scar_tick(happened: Array, down: bool) -> void:
	var eyes: Array = [] if down else [_cm(ow.hero_pos)]
	var folk: Dictionary = rules.folk()
	var sacks := {}
	for id: String in folk:
		if sim.players.has(id):
			var at := Vector2i(sim.players[id].x, sim.players[id].z)
			if folk[id].get("guard", false):
				eyes.append(at)
			elif not (folk[id].goods as Dictionary).is_empty():
				sacks[id] = at
	for e: Dictionary in happened:
		_scar.hear(e, eyes)
	_scar.step(sim.tick, sacks, eyes)


func _clear() -> void:
	Music.battle(false)
	for id in _figs:
		(_figs[id] as Node).queue_free()
	for k in _sacks:
		(_sacks[k] as Node).queue_free()
	for b in _balls:
		(b.node as Node).queue_free()
	for n in [_gun, _cloth]:
		if n != null:
			n.queue_free()
	_figs = {}
	_sacks = {}
	_balls = []
	_gun = null
	_cloth = null
	if fight != null:
		for id: int in fight._arrows.keys():
			fight._arrow_gone(id)
	InkUi.release("raid ")
	rules = null
	sim = null
	fight = null


func _alarm(words: String, more := "") -> void:
	_told = words
	ow.hud.announce(words)
	if more != "":
		Run.captions.append(more)


func _horn(times: int) -> void:
	for i in times:
		ow.get_tree().create_timer(i * 1.3).timeout.connect(func() -> void:
			if ow.sfx != null:
				ow.sfx.play("horn", -3.0, 0.0))


func _land(x: int, z: int) -> bool:
	return ow.terrain._blocked(Vector3(x * 0.01, 0, z * 0.01))


static func _cm(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x * 100.0), roundi(p.z * 100.0))


# ---------------------------------------------------------------- once a frame, after the hero has moved

func frame(delta: float) -> void:
	_puff_frame(delta)
	cannon.frame(delta)
	if not on() and feud != null:
		if calls and report.is_empty() and ow.clan != null and ow.clan.has():
			if _camp_off(ow.hero_pos) < float(Rules.CAMP.near):
				visit(_seed)
			else:
				feud.frame(delta)
		elif not ow.clan.has():
			feud.hang()  # the camp was given up: its prizes come down
		return
	if not on():
		if calls and ow.clan != null and ow.clan.has() and (rival().is_empty() or rival().band and Clan.power(rival()) >= 200):
			settle(_pick)
			if _pick >= 0:
				_go_there()
		if calls and report.is_empty() and _camp_off(ow.hero_pos) < float(Rules.CAMP.near):
			visit(_seed)
			return
		if calls and not rival().is_empty() and Clan.power(rival()) < int(Clan.POWER.square):
			return
		if calls and report.is_empty() and ow.clan != null and ow.clan.has():
			_wait -= delta
			if _wait <= 0.0:
				begin(_seed)
		return
	_acc += delta
	var n := 0
	while _acc >= Sim.TICK and n < 8 and on():
		_acc -= Sim.TICK
		n += 1
		tick()
	if n == 8:
		_acc = 0.0
	if not on():
		return
	if _push != Vector3.ZERO and not auto:
		# What the rules moved the hero by in the last tick, spread over it and stopped by what stops the hero.
		var part := _push * minf(delta / Sim.TICK, 1.0)
		ow.mover._try_move(part)
		ow.mover._end_xz = Vector2(ow.hero_pos.x, ow.hero_pos.z)
		_push -= part
		if _push.length() < 0.02:
			_push = Vector3.ZERO
	_show(delta)
	fight.frame(delta)


## One tick of the rules (the check runs many in a frame).
func tick() -> void:
	var p: Dictionary = sim.players[ME]
	var at := _cm(ow.hero_pos)
	for id: String in sim.players:
		_prev[id] = Vector2i(sim.players[id].x, sim.players[id].z)
	if not auto:
		p.hx = at.x
		p.hz = at.y
		p.up = roundi(ow.mover.lift() * 100.0)
		if p.act != "":
			p.x = at.x
			p.z = at.y
		# Which way the hero walks, for the fight's dodge and for who faces whom.
		var moving: bool = ow.mover.speed() > 0.6
		p.dx = roundi(-sin(ow.hero_yaw) * 1000.0) if moving else 0
		p.dz = roundi(-cos(ow.hero_yaw) * 1000.0) if moving else 0
	fight.tick()
	var down := false
	var happened: Array = rules.step()
	for e: Dictionary in happened:
		down = down or (e.e == "downed" and e.p == ME)
		_event(e)
	if down:
		_struck_out = Time.get_ticks_msec()
	if _scar != null and not away:
		_scar_tick(happened, down)
	if away and rules.phase != "over" and _camp_off(ow.hero_pos) > float(Rules.CAMP.away) and not down:
		for e: Dictionary in rules.leave():
			_event(e)
	if rules.phase == "over":
		if away:
			_home_again()
		else:
			_end()
		return
	fight.after()
	p = sim.players[ME]
	if down:
		_push = Vector3.ZERO
		if auto:
			return
		ow.hero_pos = Land.START
		ow.terrain._update_chunks(true)
		ow.mover._relocate(Land.START, "raid")
		if not away and rules.phase != "over":
			Run.captions.insert(mini(1, Run.captions.size()), "The raid goes on without you. Your camp is on the map (M).")
	elif not auto:
		_push = Vector3(p.x - at.x, 0, p.z - at.y) * 0.01


func act(cmd: Dictionary) -> void:
	if not on():
		return
	if cmd.c == "dodge" and not auto:
		# The land's own dash carries the hero; the rules keep the safe moment in it.
		if sim.players[ME].act != "" or not ow.mover.dash_ready():
			return
		ow.mover._in_dir = Vector3(cmd.dx, 0, cmd.dz).normalized()
		ow.mover._amount = 1.0
		if not ow.mover.try_dash():
			return
	cmd["p"] = ME
	cmd["t"] = sim.tick
	sim.apply(cmd)


## How much of the stick the hero's feet get: none in a blow or a stagger, less behind a guard or after a hit.
func pace() -> float:
	if not on() or not sim.players.has(ME) or auto:
		return cannon.pace()
	var p: Dictionary = sim.players[ME]
	if cannon.pulling and p.act == "":
		return cannon.pace()
	if p.act != "" or rules.works.has(ME):
		return 0.0
	if int(p.bt) >= 0:
		return float(Rules.FIGHT.guard_pct) * 0.01
	return float(Rules.FIGHT.slow_pct) * 0.01 if sim.tick < int(p.slow) else 1.0


# ---------------------------------------------------------------- what happened

## The bands' own voices and the hero's war name (war_tales.gd, in the east's pack: quiet without it).
var said := ""
func _tale(e: Dictionary) -> String:
	if feud != null:
		feud.heard(e)
	if ow.terrain.east() and ResourceLoader.exists("res://scripts/war_tales.gd"):
		var t: GDScript = load("res://scripts/war_tales.gd")
		if e.e in ["moved", "say"]:
			return t.told(e, ow.clan.now())
		t.heard(self, e)
	return ""


func _event(e: Dictionary) -> void:
	fight.event(e)
	_tale(e)
	match e.e:
		"downed":
			if figure(e.p) != null and e.p != ME:
				_fall(e.p)
			if away and e.p == ME and ow.clan.has():
				Clan.act(ow.clan.state(), {"do": "died", "by": ow.clan.me()}, 0)
				_alarm("POWER LOST", "Power %s. It grows back while you play." % Clan.said_power(Clan.power(ow.clan.state())))
		"raid_gun_set":
			_alarm("THE CANNON IS IN PLACE", "They are loading. Spike the cannon, or cut down whoever loads it.")
		"raid_fired":
			_fired(e)
		"raid_wall":
			var at := _spot(rules._mid_of(e.key)) + Vector3(0, 1.4, 0)
			_puff(at, 2.6)
			_sound("wall_fall", at, 0.0)
			if e.key == Clan.KEEP:
				if e.down or rules.clan.harm.get(Clan.KEEP, [0, 0])[1] == Clan.BUILT.tenshu - int(Rules.RAID.shot[1]):
					_alarm("THE KEEP IS DOWN" if e.down else "THEY FIRE ON THE KEEP", "Nothing shuts your vault now." if e.down else "Your vault is safe while it stands.")
					_horn(1)
			elif away:
				if e.down:
					_alarm("THEIR WALL IS DOWN", "Their ward is broken there. Go in, hold still by the vault, and get out alive.")
			elif e.down:
				_alarm("THE WALL IS DOWN", "They are through. Your keep still shuts the vault." if Clan.keep_stands(rules.clan) else "They are through. Your vault is open to them.")
				_horn(1)
			elif rules.rep.shots == 1:
				_alarm("YOUR WALL IS HIT")
			if _cloth != null and e.down and e.key == Clan.edge(rules.clan)[0]:
				_cloth.queue_free()
				_cloth = null
			if not auto:
				ow.mover.settle_position("wall")
			Run.save()
		"camp_seen":
			_alarm("THEY HAVE SEEN YOU")
			Music.battle(true)
			_horn(1)
		"camp_quiet":
			Run.captions.append("They have lost sight of you.")
			Music.battle(false)
		"camp_took":
			_sound("pickup", ow.hero_pos, 0.0)
		"camp_lost":
			Run.captions.append("What you took is back in their vault: %s." % ow.clan.words(e.goods))
		"raid_vault":
			_alarm("HANDS IN YOUR VAULT")
			_horn(1)
		"raid_robbed":
			_carry(e.p)
		"raid_power":
			_alarm("YOUR LAND LIES OPEN" if e.exposed else "POWER LOST", "Power %s, land %d.%s" % [Clan.said_power(e.power), rules.clan.claims.size(), " They can take the edge of it." if e.exposed else ""])
		"raid_stake":
			_alarm("A STAKE IN YOUR LAND", "Cut down whoever drives it, or the square is theirs.")
			_horn(1)
		"raid_seized":
			ow.clan._show()
			_alarm("LAND LOST", "%s holds a square of yours. Take it back when their power is down." % rules.rival.name)
			_horn(2)
			Run.save()
		"raid_banner":
			if away:
				_alarm("YOUR HANDS ON THEIR BANNER")
			else:
				_alarm("THEY ARE AT YOUR BANNER", "If it comes down, the land is lost.")
				_horn(3)
		"raid_fallen":
			_alarm("YOUR BANNER IS TAKEN")
			if _cloth != null:
				_cloth.queue_free()
				_cloth = null
			Run.save()
		"raid_spike":
			if not e.on and e.p == ME and not auto and rules.gun.on:
				Run.captions.append("You let go of the cannon. Hold still by it, unhurt, to spike it.")
		"raid_spiked":
			_alarm("THE CANNON IS SPIKED", "Without it they have no way in. They are leaving.")
			if ow.sfx != null:
				ow.sfx.play("clang", 0.0)
		"raid_down":
			if away:
				rival()["down"] = rival().get("down", []) + [ow.clan.now()]
			if not (e.goods as Dictionary).is_empty():
				_sack(Vector2i(e.x, e.z))
		"raid_won":
			if e.to == "bag":
				for m in e.goods:
					Run.add_mat(m, int(e.goods[m]))
			Run.xp_log.append("Won back: %s" % ow.clan.words(e.goods))
			for k in _sacks.keys():
				var xz: PackedStringArray = k.split(",")
				if not rules.piles.any(func(pl: Dictionary) -> bool: return pl.x == int(xz[0]) and pl.z == int(xz[1])):
					(_sacks[k] as Node).queue_free()
					_sacks.erase(k)
			Run.save()


func _fired(e: Dictionary) -> void:
	var from := _spot(Vector2i(e.x0, e.z0)) + Vector3(0, 1.0, 0)
	var to := _spot(Vector2i(e.x, e.z)) + Vector3(0, 1.2, 0)
	var ball := Kit._part(ow, Kit.mesh("block"), from, Geo.mat("dark"), Vector3.ZERO, Vector3.ONE * 0.3)
	_balls.append({"node": ball, "from": from, "to": to, "t0": sim.tick})
	_puff(from, 1.4)
	_sound("cannon", from, 0.0)


func _sack(at: Vector2i) -> void:
	_sacks["%d,%d" % [at.x, at.y]] = Kit._part(ow, Kit.mesh("rock"), _spot(at) + Vector3(0, 0.1, 0), Kit.mat("raid_sack", Color("#8A6B3F")), Vector3.ZERO, Vector3.ONE * 0.5)


func _sound(name: String, at: Vector3, db: float) -> void:
	var d := at.distance_to(ow.hero_pos)
	if ow.sfx != null and d < 160.0:
		ow.sfx.play(name, db - d * 0.12)


# ---------------------------------------------------------------- the figures

func _show(delta: float) -> void:
	var k := tick_part()
	var folk: Dictionary = rules.folk()
	for id: String in folk:
		if not sim.players.has(id):
			continue
		var p: Dictionary = sim.players[id]
		var now := Vector2i(p.x, p.z)
		var was: Vector2i = _prev.get(id, now)
		var pos := _spot(Vector2i(Vector2(was).lerp(Vector2(now), k).round()))
		var d := pos.distance_to(ow.hero_pos)
		if d > HIDE:
			if _figs.has(id):
				(_figs[id] as Node).queue_free()
				_figs.erase(id)
			continue
		if not _figs.has(id):
			if d > SHOW:
				continue
			_figs[id] = _dress(folk[id])
			(_figs[id] as Node3D).position = pos
			if not (folk[id].goods as Dictionary).is_empty():
				_carry(id)
		if d < SEEN and rules.crew.has(id) and not (rules.rep.seen as Array).has(p.name):
			rules.rep.seen.append(p.name)
		var fig: FighterVisual = _figs[id]
		var moving := was != now
		# Up on a fighting step (camp_sim.gd `_post`): the figure climbs and comes down at a jump's pace.
		var lift := move_toward(float(fig.get_meta("lift", 0.0)), int(p.get("up", 0)) * 0.01, delta * 5.0)
		fig.set_meta("lift", lift)
		pos.y += lift
		fig.position = pos
		if moving:
			fig.rotation.y = lerp_angle(fig.rotation.y, atan2(-float(now.x - was.x), -float(now.y - was.y)), minf(delta * 10.0, 1.0))
		fig.set_walk(1.0 if moving else 0.0)
		if folk[id].get("bow", false):
			_arm(fig, folk[id].bot.prey, p)
	for id: String in _figs.keys():
		if not folk.has(id):
			(_figs[id] as Node).queue_free()
			_figs.erase(id)
	if auto:
		var me: Dictionary = sim.players[ME]
		ow.hero_pos = _spot(Vector2i(Vector2(_prev.get(ME, Vector2i(me.x, me.z))).lerp(Vector2(me.x, me.z), k).round()))
		ow.hero.position = ow.hero_pos
	if _gun != null:
		var to := _spot(rules._gun_at())
		_gun.position = _gun.position.lerp(to, minf(delta * 8.0, 1.0)) if _gun.position.distance_to(to) < 6.0 else to
		var aim: Vector3 = _spot(rules._mid_of(rules.key)) - to
		_gun.rotation.y = lerp_angle(_gun.rotation.y, atan2(-aim.x, -aim.z), minf(delta * 4.0, 1.0))
	_balls_show(k)


func _balls_show(k: float) -> void:
	for b: Dictionary in _balls.duplicate():
		var f: float = (sim.tick + k - float(b.t0)) / float(Rules.RAID.fly)
		(b.node as Node3D).position = (b.from as Vector3).lerp(b.to, clampf(f, 0.0, 1.0)) + Vector3(0, 6.0 * f * (1.0 - f), 0)
		if f >= 1.0:
			(b.node as Node).queue_free()
			_balls.erase(b)


## An archer holds the bow while there are arrows and nobody is at sword's reach, and the sword otherwise. Both are worn
## (`_dress`; the modular figure's MJOffhand and MJWeapon): one of them is out of sight.
func _arm(fig: Node3D, prey: String, p: Dictionary) -> void:
	var o: Dictionary = sim.players.get(prey, {})
	var near: bool = not o.is_empty() and sim._dist(p, o) < 320 and absi(int(o.get("up", 0)) - int(p.get("up", 0))) <= int(Rules.FIGHT.up)
	var bow: bool = int(p.quiver) > 0 and not near
	for hand: Array in [["MJOffhand", bow], ["MJWeapon", not bow]]:
		var held: Node3D = fig.get_meta(hand[0]) if fig.has_meta(hand[0]) else fig.find_child(hand[0], true, false)
		if held != null:
			fig.set_meta(hand[0], held)
			held.visible = hand[1]


func _dress(c: Dictionary) -> FighterVisual:
	var fig := FighterVisual.add_player(ow)
	var eq: Dictionary = Items.STARTING.duplicate()
	eq.weapon = c.w
	eq.helm = "band_" + String((ow.clan.state() if c.get("guard", false) else Run.data.get("rival", {})).get("mask", "fox"))  # its own headgear, by the band's mask (models/mod_wear.json)
	eq.armour = c.wear[1]
	if c.get("bow", false):
		eq.shield = "yumi"  # what the left hand carries (models/mod_wear.json `shields`)
	var cfg := Items.hero_look(eq, {eq.weapon: 0})
	if c.get("fin", false):
		eq.finish = "war_forged"
	cfg["eq"] = eq
	cfg["lvl"] = 0
	fig.configure(cfg)
	return fig


## A raider with goods on them has a sack on the back.
func _carry(id: String) -> void:
	var fig: Node3D = _figs.get(id)
	if fig != null and not fig.has_meta("sack"):
		fig.set_meta("sack", true)
		Kit._part(fig, Kit.mesh("rock"), Vector3(0, 1.15, 0.42), Kit.mat("raid_sack", Color("#8A6B3F")), Vector3.ZERO, Vector3.ONE * 0.42)


## A downed raider lies where they fell for a moment.
func _fall(id: String) -> void:
	var fig: FighterVisual = _figs[id]
	_figs.erase(id)
	fig.set_walk(0.0)
	fig.play(&"death")
	ow.get_tree().create_timer(2.5).timeout.connect(func() -> void:
		if is_instance_valid(fig):
			fig.queue_free())


func _gun_node(at: Vector2i) -> Node3D:
	var root := Node3D.new()
	var block := Kit.mesh("block")
	Kit._part(root, block, Vector3(0, 0.45, 0.1), Geo.mat("wood"), Vector3.ZERO, Vector3(0.7, 0.3, 1.5))
	for side: float in [-1.0, 1.0]:
		Kit._part(root, block, Vector3(side * 0.48, 0.4, 0.0), Geo.mat("dark"), Vector3.ZERO, Vector3(0.14, 0.8, 0.8))
	Kit._part(root, block, Vector3(0, 0.82, -0.35), Geo.mat("iron"), Vector3(6, 0, 0), Vector3(0.3, 0.3, 1.7))
	ow.add_child(root)
	root.position = _spot(at)
	return root


## A clan's cloth hung in its gateway: it stops strangers and lets the clan through.
func _hang_cloth(camp: Array, st: Dictionary) -> Node3D:
	var gate: Array = []
	for p in camp:
		if String(p[0]).ends_with("gate"):
			gate = p
	if gate.is_empty() or int(Clan.wall(st, Clan.edge(st)[0])[1]) <= 0:
		return null
	var c: Vector2 = ow.build.centre(gate)
	var cloth := Node3D.new()
	cloth.position = Vector3(c.x, ow.build._base(gate), c.y)
	cloth.rotation.y = 0.0 if int(gate[3]) == 0 else PI * 0.5
	var col: Color = Clan.CORDS[st.cord]
	var dye := Mats.fresh({"albedo_color": col, "roughness": 0.95})
	for i in 4:
		Kit._part(cloth, Kit.mesh("block"), Vector3(-1.02 + i * 0.68, 1.55, 0), dye, Vector3.ZERO, Vector3(0.62, 1.9, 0.05))
	ow.add_child(cloth)
	return cloth


func _puff(at: Vector3, size: float) -> void:
	if _puffs.size() > 8:
		return
	var mi := Kit._part(ow, Kit.mesh("block"), at, Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
		"albedo_color": Color(0.82, 0.8, 0.76, 0.5)}, "war|puff"), Vector3(20, 30, 0), Vector3.ONE * size * 0.3)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puffs.append([mi, 0.0, size])


func _puff_frame(delta: float) -> void:
	for i in range(_puffs.size() - 1, -1, -1):
		_puffs[i][1] += delta
		var t: float = _puffs[i][1] / 0.7
		(_puffs[i][0] as Node3D).scale = Vector3.ONE * float(_puffs[i][2]) * (0.3 + 0.7 * minf(t, 1.0))
		if t >= 1.0:
			(_puffs[i][0] as Node).queue_free()
			_puffs.remove_at(i)


# ---------------------------------------------------------------- keys, taps and the screen

## How near the nearest raider is, in metres.
func _nearest() -> float:
	var best := INF
	for id: String in rules.crew:
		if sim.players.has(id):
			best = minf(best, where(id).distance_to(ow.hero_pos))
	return best


## From the HUD, before it reads the event itself. The fight has its keys only while raiders are about.
func input(h: WorldHud, event: InputEvent) -> bool:
	if _scar_on() and h.screen == "":
		return _scar_page.input(h, event)
	if not report.is_empty():
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_ESCAPE, KEY_ENTER, KEY_SPACE]:
			_close_report()
			return true
		if event is InputEventScreenTouch and event.pressed:
			_close_report()
			return true
		return false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_X and h.screen == "" and cannon.rope():
		return true
	if Time.get_ticks_msec() - _struck_out < 3000 and event is InputEventKey and event.pressed and event.keycode in [KEY_J, KEY_K]:
		return true  # still hammering the strike keys as the hero goes down: they open no page over the news of it
	if not on() or auto or _nearest() > 40.0 and not (event is InputEventKey and not event.pressed):
		# Too far off to strike: the strike keys still do not open a page in the middle of a raid.
		return on() and not auto and event is InputEventKey and event.pressed and event.keycode in [KEY_J, KEY_K]
	return fight.input(h, event)


func _close_report() -> void:
	var fallen: bool = report.banner
	if _scar_page != null:
		_scar_page.on = false
	if report.has("won") and cannon.has():
		Run.captions.append("The cannon stands where they left it. Take its rope and it rolls behind you.")
	report = {}
	Sfx.ui("ui_close")
	if fallen and ow.clan != null and not ow.clan.has():
		# A clan outlives its banner: the same people may plant another at once, on any free land.
		ow.clan.start(_old.name, _old.mask, _old.cord)
		Run.captions.append("The land is lost, the clan is not. Walk to free land and plant your banner again.")


func prompt() -> String:
	if on() and rules.works.has(ME):
		return {"spike": "SPIKING", "rob": "TAKING", "banner": "PULLING DOWN"}[rules.works[ME].what]
	if on() and not cannon.pulling:
		if away and rules.offer(ME) != "":
			return rules.offer(ME)
		if not away and rules.can_spike(ME):
			return "SPIKE"
	return cannon.prompt()


func interact() -> void:
	if on() and rules.works.has(ME):
		return
	if on() and not cannon.pulling and away and rules.offer(ME) != "":
		rules.use(ME)
	elif on() and not cannon.pulling and not away and rules.can_spike(ME):
		rules.spike(ME)
	else:
		cannon.use()


func draw(h: WorldHud) -> void:
	var s := h.size
	if _scar_on():
		_scar_page.draw(h)
		return
	if not report.is_empty():
		_draw_report(h)
		return
	if cannon.left >= 0.0:
		_ring(h, cannon.node.position + Vector3(0, 2.2, 0), 1.0 - cannon.left / float(Rules.CAMP.load), PAPER)
	if not on():
		if has_scar() and not (scar.pin as Dictionary).is_empty():
			var word: String = load(SCAR).reached(scar, ow.clan.state() if ow.clan != null else {}, ow.hero_pos.x * 100.0, ow.hero_pos.z * 100.0)
			if word != "":
				Run.captions.append(word)
				keep_scar()
			else:
				_mark(h, _spot(Vector2i(int(scar.pin.x), int(scar.pin.z))) + Vector3(0, 2.4, 0), "MEND" if scar.pin.what == "mend" else "LAST SEEN", RED)
		if due() >= 0.0:
			_strip(h, "Raiders come in %d s" % ceili(due()), Look.keyed("Look to your walls and your vault ({C}), and find where you will stand") if feud == null else feud.whereabouts())
		return
	fight.draw(h)
	var p: Dictionary = sim.players[ME]
	var what := ""
	match rules.phase:
		"quiet": what = "on watch      vault %d" % Clan.stored(rules.clan)
		"alarm": what = "after you      vault %d" % Clan.stored(rules.clan)
		"march": what = "gathering to the %s" % rules.rep.from if sim.tick < int(Rules.RAID.gather) else "coming from the %s with a cannon" % rules.rep.from
		"siege": what = "loading the cannon, %d s      %s %d" % [ceili(rules.gun.load * Sim.TICK), "keep" if rules.key == Clan.KEEP else "wall", Clan.keep(rules.clan) if rules.key == Clan.KEEP else Clan.wall(rules.clan, rules.key)[1]]
		"storm": what = "in your camp      vault %d left" % Clan.stored(rules.clan) if not rules.clan.is_empty() else "in your camp"
		"leave": what = "leaving"
	var folk := "%d %s%s" % [rules.crew.size(), "guard" if away else "raider", "" if rules.crew.size() == 1 else "s"]
	if away and rules.crew.is_empty():
		folk = "Nobody"
		what = "on guard      vault %d" % Clan.stored(rules.clan)
	var carried := 0
	for m in (rules.carry if away else {}):
		carried += int(rules.carry[m])
	_strip(h, "%s %s" % [folk, what], "%sHealth %d%s%s" % [said + "      " if said != "" else "", p.hp, "      Carrying %d" % carried if carried > 0 else "", "      Arrows %d (%s)" % [p.quiver, "Y" if Look.pad() else "R"] if p.r != "" else ""])
	if rules.gun.on and rules.phase in ["march", "siege"]:
		_mark(h, _spot(rules._gun_at()) + Vector3(0, 2.4, 0), "CANNON", RED)
	if away:
		if cannon.near() and rules.target(cannon.at()) != "" and not cannon.pulling:
			fight._line(h, Look.keyed("{E}: load and fire     {X}: take the rope"), 290.0)
		if Clan.stored(rules.clan) > 0:
			_mark(h, _spot(rules._vault()) + Vector3(0, 2.6, 0), "THEIR VAULT", PAPER)
	elif not rules.clan.is_empty():
		var m := _spot(rules._mid)
		if m.distance_to(ow.hero_pos) > 24.0:
			_mark(h, m + Vector3(0, 6.5, 0), String(rules.clan.name).to_upper(), PAPER)
	for w in rules.works:
		var job: Dictionary = rules.works[w]
		var full := float(Rules.CAMP.rob_every if job.what == "rob" else Rules.RAID[job.what])
		var at: Vector3 = _spot(rules._gun_at() if job.what == "spike" else Vector2i(job.x, job.z) if job.what == "stake" else rules._vault() if job.what == "rob" else rules._mid) + Vector3(0, 2.9, 0)
		_ring(h, at, 1.0 - job.left / full, PAPER if away or job.what == "spike" else RED)
		if job.what == "stake":
			_mark(h, at, "STAKE", RED)


func _ring(h: WorldHud, at: Vector3, part: float, col: Color) -> void:
	if not ow.cam.is_position_behind(at):
		h.draw_arc(ow.cam.unproject_position(at), 26.0, -PI * 0.5, -PI * 0.5 + TAU * part, 40, col, 7.0, true)


## What they are doing, on a slip of paper under the buttons, stamped with the horn (red once they are at the wall), and how
## the hero stands on a brush stroke under it.
func _strip(h: WorldHud, words: String, under: String) -> void:
	if h._banner_age < 3.0 and h._banner != "":
		return  # the alarm's own words stand there for a moment
	var hot := _hot()
	var w := maxf(ceilf((h.text_width(words, 22) + 124.0) / 40.0) * 40.0, 400.0)  # in steps: each width is a shape kept
	var r := Rect2(maxf((h.size.x - w) * 0.5, 480.0), 104, w, 52)  # clear of the purse and the guide's line
	var mid := r.get_center().x
	InkUi.slip(h, r)
	InkUi.seal(h, r.position + Vector2(12, 26), 32.0, "horn", false, RED if hot else InkUi.NAVY)
	InkUi.words(h, h._font, words, r.get_center() + Vector2(20, 8), 22, Color("#A8341F") if hot else INK, w - 90.0, true)
	var uw := ceilf((h.text_width(under, 18) + 70.0) / 40.0) * 40.0
	InkUi.stroke(h, Rect2(mid - uw * 0.5, 164, uw, 34), INK, 7, 0.72, "raid ")
	InkUi.words(h, h._font, under, Vector2(mid, 187), 18, PAPER, -1.0, true)


## A named mark over a place, held at the screen's edge while it is out of sight.
func _hot() -> bool:
	return on() and rules != null and rules.phase in ["siege", "storm", "alarm"]


func _mark(h: WorldHud, at: Vector3, words: String, col: Color) -> void:
	var s := h.size
	var c := s * 0.5
	var xy: Vector2 = ow.cam.unproject_position(at)
	if ow.cam.is_position_behind(at):
		xy = c - (xy - c).normalized() * s.length()
	var inside := Rect2(Vector2(90, 180), s - Vector2(180, 330))
	xy = xy.clamp(inside.position, inside.end)
	h._diamond(xy, 9.0, INK)
	h._diamond(xy, 6.5, col)
	h._text("%s  %d m" % [words, roundi(Vector2(at.x - ow.hero_pos.x, at.z - ow.hero_pos.z).length())], xy + Vector2(0, 26), 17, PAPER)


## The report, on the clan's own paper.
func lines() -> Array:
	var r := report
	var goods: String = ow.clans().words(r.lost)
	var back: String = ow.clans().words(r.back)
	var out: Array = ["%d came from the %s and stayed %d min %02d s." % [r.raiders, r.from, int(r.secs) / 60, int(r.secs) % 60]]
	if r.spiked:
		out.append("The cannon was spiked.")
	out.append("They broke a stretch of %s wall with %d shot%s." % [r.broke[0], r.shots, "" if r.shots == 1 else "s"] if not (r.broke as Array).is_empty() else "No wall fell.")
	out.append("Taken from the vault: %s." % goods if goods != "" else "Nothing was taken.")
	if back != "":
		out.append("Won back: %s." % back)
	if r.has("won"):
		out.append(r.won)
	if r.land > 0:
		out.append("%s took %d square%s of your land." % [Run.data.rival.get("name", "They"), r.land, "" if r.land == 1 else "s"])
	out.append("Your banner is taken. The land is lost." if r.banner else "Your banner still stands.")
	if r.get("hired", "") != "":
		out.append(r.hired)
	if r.has("prizes"):
		out.append("They took your prizes as well: %d banner%s. Pull theirs down to have them back." % [r.prizes, "" if r.prizes == 1 else "s"])
	out.append("%d of them went down. You %s." % [r.downed, ["never did", "went down once", "went down twice"][r.falls] if r.falls < 3 else "went down %d times" % r.falls])
	out.append("Masks seen: %s." % ", ".join(r.seen) if not (r.seen as Array).is_empty() else "Nobody saw a mask. Their tracks lead %s." % r.from)
	return out


## What happened, on paper; what they took on cloth beside it, thing by thing; and the walls as they stand now.
func _draw_report(h: WorldHud) -> void:
	var pen: Variant = h._part("clan")
	var lost: Array = (report.lost as Dictionary).keys()
	var held: bool = lost.is_empty() and not report.banner and int(report.land) == 0
	var stands: bool = ow.clan != null and ow.clan.has()
	var tall := minf(h.size.y - 100.0, 600.0)
	var top := (h.size.y - tall) * 0.5
	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(INK, 0.35))
	var wide := 470.0
	var side := 330.0
	var x := (h.size.x - wide - side - 56.0) * 0.5
	var r := Rect2(x, top, wide, tall)
	pen._paper(r)
	pen._title("The banner is lost" if report.banner else "You held" if held else "They robbed you", r.position + Vector2(38, 74), 42, r.size.x - 76, Color("#1B6B48") if held else Color("#A8341F"), false)
	var y := r.position.y + 118
	for line: String in lines():
		for row in h._wrap(line, 19, r.size.x - 84):
			pen._ink(row, Vector2(r.position.x + 40, y), 19, Color("#A8341F") if line.begins_with("Your banner is") else INK, false)
			y += 25
		y += 7
	var c := Rect2(r.end.x + 56, top, side, tall - 86.0)
	InkUi.cloth(h, c, Look.lean())
	pen._title("Taken" if not lost.is_empty() else "Nothing taken", c.position + Vector2(28, 56), 32, c.size.x - 56, PAPER, false)
	for i in lost.size():
		var at := c.position + Vector2(24 + (i % 4) * 72 + 34, 112 + (i / 4) * 74)
		pen._picture(lost[i], at, 58.0)
		InkUi.tally(h, h._font, int(report.lost[lost[i]]), at + Vector2(-34, -18))
	if stands and lost.size() <= 8:
		pen._fort(Vector2(c.get_center().x, c.end.y - 126), ow.clan.state(), true)
	pen._button(Rect2(c.position.x + 20, r.end.y - 60, c.size.x - 40, 60), "PLANT AGAIN" if report.banner else "CLOSE", true, 24)

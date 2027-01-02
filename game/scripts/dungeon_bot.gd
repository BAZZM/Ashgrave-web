extends RefCounted
## The hall's test robot (`--autoplay=dungeon --hall=<id>`, with --hall-floor=N to begin there; docs/DUNGEONS.md,
## "Technical contract"). dungeon.gd loads it only for that argument. It wants every foe, chest, shrine and piece it
## can get to, then the stairs or the exit: it walks there room by room by the plan's links (jumping down a "fall" link
## when that is the only way), solves a piece by asking it (Piece.bot_hint), and leaves the fights to the duel's own bot.
## A floor that shows no way on within STALL seconds of the hall's clock, or a hall longer than LIMIT, is failed.
##
## It plays as somebody (`--hall-bot=`, MODELS): `perfect` answers everything at once and right; the others are late,
## miss, guess wrong on a puzzle's first tries, and stop to look about. Their choices come from `--seed=<n>`. In a fight
## the game is slowed until a frame is short beside the parry window (_duel_pace), so a slow machine does not cost the
## hero blows; between fights the hall's clock runs in steps of 0.05 s at `--hall-time=` times real time (4).
##
## It prints, for every room of the record as it leaves the floor (and all of them before a failure):
##   HALL room=<id> t=<s> dmg=<n> falls=<n> tries=<n> flasks=<n> floor=<n> duels=<n> lost=<n> laws=<a,b> hp=<max> pieces=<id/type/fails/ok/t,...>
##   HALL SUM floor=<n> draws=<most>@<room> rooms= t= dmg= falls= fails= flasks= duels= lost=        and the same with hall=<id> at the end
## and at the end HALL DONE <id> t=<s> draws=<the most of any frame outside a fight>, or HALL FAILED <why>, which always
## names the room, the goal, the piece and its last hint; before it HALL TRAIL lines, the last things done. HALL EVENT <name>
## <args> for falls, pieces solved or failed, foes spared and what a room law reports. A piece may print lines of its own
## for tuning: `HALL piece=<id> type=<t> key=value ...`.

const RunLog := preload("res://scripts/dungeon_log.gd")

## How each player plays. Times in seconds of the game.
##   miss     share of a foe's blows not answered (duel_bot.gd's --botmiss)
##   lag      how late an answer comes after its hint, on average; only for a hint without `in`
##   jitter   the spread (standard deviation) of an answer around its moment, early or late
##   err      share of answers not given at all (err and jitter fall by a tenth with each failed try of the piece: _learnt)
##   wrong    chance that the first try of a puzzle holds a wrong answer; each failed try multiplies it by 0.4
##   mash     time between two presses while mashing
##   look     standing still on entering a room for the first time
##   think    standing at a piece before its first use
##   side     takes what is only on the side (chests marked `vault`, pieces marked `side`)
const MODELS := {
	"perfect": {"miss": 0.0, "lag": 0.0, "jitter": 0.0, "err": 0.0, "wrong": 0.0, "mash": 0.0, "look": 0.0, "think": 0.0, "side": true},
	"good": {"miss": 0.12, "lag": 0.06, "jitter": 0.045, "err": 0.03, "wrong": 0.12, "mash": 0.12, "look": 3.0, "think": 3.0, "side": true},
	"average": {"miss": 0.25, "lag": 0.12, "jitter": 0.08, "err": 0.08, "wrong": 0.3, "mash": 0.15, "look": 6.0, "think": 8.0, "side": true},
	"new": {"miss": 0.45, "lag": 0.2, "jitter": 0.13, "err": 0.18, "wrong": 0.55, "mash": 0.2, "look": 10.0, "think": 15.0, "side": false},
}
## A piece failed this often is not going to be solved.
const FAILS := 15
## The longest a frame of a fight may be, in game time (_duel_pace).
const FIGHT_STEP := 0.08
const STALL := 45.0
## Seconds without progress after which it tries another goal, and then the map's UNSTUCK.
const STALL_SKIP := 20.0
const STALL_FREE := 33.0
const LIMIT := 2400.0
const LOSSES := 6

var dg
## The way being walked: points in order, and the room each is on the way to.
var _way: Array = []
var _goal := {}
## The points of the way that a jump leads to (a `nav` point with a third number, see _through).
var _jumps: Array = []
## Where a "go" hint with `nav` led last.
var _nav_to := Vector3.INF
var _t := 0.0
var _stall := 0.0
var _best := INF
var _seen := ""
var _ended := false
var _printed := {}
var _act_t := 0.0
## The most draw calls of a frame outside the fights (the tower's limit is in docs/PERF_BUDGET.md).
static var _draws := 0
var _settled := 0
## The same for this floor, and the room the hero was in.
var _here := 0
var _here_at := ""
static var losses := 0
## The purse at the start: what the hall paid is told at its end.
static var _gold := 0
static var _done_floors := {}

# ---- who is playing (a floor is one scene: what must last the hall is static)
static var _who := ""
static var _m := {}
static var _rng: RandomNumberGenerator
static var _speed := 4.0
static var _seed := 1
static var _looked := {}
static var _thought := {}
static var _fails := {}
static var _gave_up := {}
static var _trail: Array = []
## Standing still and looking, seconds left.
var _wait := 0.0
## The answer decided on and not yet given ({"t": when, "hint"}), and the time before another is thought of.
var _due := {}
var _rest := 0.0
var _mashed := -9.0
## The try at a puzzle going on: {"id", "wrong_at": the answer (counted from 0) that will be wrong, -1 for none, "n"}.
var _try := {}
## The same for every piece that was asked of, by its id.
var _tries := {}
var _sticks: Array = []
var _stick := Vector3.ZERO
var _hint := {}
var _waited := false
## Answers given to pieces that ask for them (hand()).
var _hands := {}
var _skip := {}
var _eased := 0
var _duel_was = null
var _pace := 0.0
var _duels := 0
## The fastest it was seen to go on the ground, m/s (whole hall), and where it was a step ago.
static var _top := 0.0
var _was := Vector3.INF
var _was_dt := 0.0
var _looked_round := false
## `--hall-guest=` (hall_guest_bot.gd), or null.
var guest: RefCounted


func _init(dungeon) -> void:
	dg = dungeon
	dg.event.connect(_on_event)
	if _rng == null:
		_begin()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hall-guest="):
			guest = (load("res://scripts/hall_guest_bot.gd") as GDScript).new(self, a.trim_prefix("--hall-guest="))


func _begin() -> void:
	_who = "perfect"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hall-bot="):
			_who = a.trim_prefix("--hall-bot=")
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--hall-time="):
			_speed = clampf(float(a.trim_prefix("--hall-time=")), 0.25, 8.0)
	_rng = RandomNumberGenerator.new()
	_rng.seed = _seed
	_gold = int(Run.data.gold)
	if not MODELS.has(_who):
		fail("no robot called %s" % _who)
		return
	_m = (MODELS[_who] as Dictionary).duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hall-side="):
			_m.side = a == "--hall-side=1"
		elif a.begins_with("--botmiss="):
			_m.miss = float(a.trim_prefix("--botmiss="))
	print("HALL BOT %s seed=%d level=%d hp=%.0f gear=%s time=%.1f" % [_who, _seed, Run.combat_level(), float(Run.stats().max_hp), ",".join(PackedStringArray(Run.data.equipped.values().filter(func(i): return str(i) != ""))), _speed])


## The skills and the gear of a hero of this level (`--hall-level=`; dungeon_save.gd boot): the skills as the test starts
## have them (test_start.gd fill), and for each part the best on the ladder that has been open for three levels.
static func outfit(lv: int) -> void:
	for sk in Craft.SKILLS:
		Run.data.skills[sk] = Craft.xp_for(maxi(lv / 2, 1))
	for kv in [["archery", lv / 3], ["sorcery", lv / 3], ["slaying", lv / 3], ["agility", lv * 2 / 3], ["blade", lv + 3], ["guard", lv - 3], ["vitality", lv]]:
		Run.data.skills[kv[0]] = Craft.xp_for(clampi(int(kv[1]), 1, Craft.MAX_LEVEL))
	for slot in ["weapon", "helm", "armour", "shield"]:
		var best := str(Run.data.equipped.get(slot, ""))
		for it: String in Items.for_slot(slot):
			var have := Run.skill(Items.gate_skill(it))
			if slot == "weapon" and Items.info(it).get("family", "") != "longsword":
				continue
			# A hall's own gear is not a first visitor's: it is tried on purpose with --equip.
			if Items.info(it).has("theme"):
				continue
			if Items.tier(it) > (Items.tier(best) if best != "" else 0) and Items.wieldable(it, have - 3):
				best = it
		if best != "" and best != str(Run.data.equipped.get(slot, "")):
			Run.data.inventory.append(best)
			Run.equip(best)
	if lv >= 12:
		Run.data.inventory.append("throwing_knives")
		Run.equip("throwing_knives")
	Run.data.potions = 2


## One chance of the player's own dice.
func _roll(p: float) -> bool:
	return p > 0.0 and _rng.randf() < p


func _note(what: String) -> void:
	_trail.append("%.1f %s" % [float(dg.run.t), what])
	if _trail.size() > 10:
		_trail.pop_front()


func _on_event(event_name: String, args: Dictionary) -> void:
	if event_name.begins_with("duel_") and event_name not in ["duel_won", "duel_lost"] or event_name in ["piece_solved", "piece_failed", "foe_spared", "fell"]:
		print("HALL EVENT %s %s" % [event_name, JSON.stringify(args)])
	if event_name != "fact" and not _ended:
		_note("%s %s" % [event_name, JSON.stringify(args)])
	match event_name:
		"fell", "duel_fell":
			_way = []
			_goal = {}
			_due = {}
			_progress()
		"piece_failed":
			_progress()
			_tries.erase(args.id)
			_due = {}
			_fails[args.id] = int(_fails.get(args.id, 0)) + 1
			if int(_fails[args.id]) >= FAILS:
				fail("piece %s failed %d times" % [args.id, FAILS])
		"piece_solved":
			_tries.erase(args.id)
			_due = {}
		"duel_lost":
			losses += 1
			if losses >= LOSSES * (1 if _who == "perfect" else 2):
				fail("lost %d fights, the last to %s in %s" % [losses, args.foes, dg.room])
		"fact", "room", "rest", "piece_step":
			_progress()
			if event_name == "fact":
				_goal = {}


func _progress() -> void:
	_stall = 0.0
	_best = INF
	_eased = 0


## How much of the player's err and jitter is left at a piece it has failed before: a tenth less each time, down to half.
func _learnt(p: Node3D) -> float:
	return maxf(pow(0.9, int(_fails.get(p.id, 0))), 0.5)


## Once a frame, also during a duel.
func frame(delta: float) -> void:
	if _ended:
		return
	if dg.duel != null:
		_settled = 0
		_progress()
		_fight(dg.duel, delta)
		return
	_duel_was = null
	Engine.time_scale = _speed
	if guest != null:
		guest.step()
	if not _looked_round:
		_looked_round = true
		_camera_spots()
	# The count is of the frame before: the first ones of a floor are still of what stood there before it, and of a duel.
	_settled += 1
	var drawn := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)) if _settled > 3 else 0
	if drawn > _here:
		_here = drawn
		_here_at = dg.room
	_draws = maxi(_draws, drawn)
	if dg.hud.screen != "":
		dg.hud._close()
	if float(dg.run.t) > LIMIT:
		fail("longer than %d s" % LIMIT)


## What the camera does at the hard places of a floor, printed for the checks: HALL cam pitch=<degrees down> at=<which> back=<metres
## from the hero> wall=<how much of a wall is cut away>. The hero is put there and back within the frame.
func _camera_spots() -> void:
	var home: Vector3 = dg.hero_pos
	var yaw: float = dg.cam_yaw
	var r: Rect2 = dg.plan.rooms[str(dg.floor_data.start.room)].rect
	var c := r.get_center()
	var spots := [["start", _q(home), yaw], ["back_wall", Vector2(c.x, r.end.y - 0.5), 0.0], ["side_wall", Vector2(r.end.x - 0.5, c.y), PI * 0.5], ["corner", r.end - Vector2(0.5, 0.5), PI * 0.25]]
	for l: Dictionary in dg.plan.links.values():
		if l.kind == "way" and l.way.size() >= 2:
			var m: Vector3 = l.way[0].lerp(l.way[1], 0.5)
			spots.append(["link", _q(m), 0.0])
			spots.append(["link_across", _q(m), PI * 0.5])
			break
	for s: Array in spots:
		var p: Variant = dg.plan.free_near(s[1], home.y)
		if not p is Vector3:
			continue
		dg.place_hero(p)
		dg.cam_yaw = s[2]
		dg._update_camera(1.0)
		print("HALL cam pitch=%.0f at=%s back=%.1f up=%.1f wall=%.1f floor=%d" % [dg.cam_pitch(), s[0], _q(dg.cam.position - p).length(), dg.cam.position.y - p.y, maxf(dg._cuts.x[2], dg._cuts.z[2]), dg.floor_n])
	dg.place_hero(home)
	dg.cam_yaw = yaw
	dg._update_camera(1.0)


## The hero's speed on the ground, by where it was a step ago.
func _clock_speed(dt: float) -> void:
	var by: float = _q(dg.hero_pos - _was).length() if _was != Vector3.INF else 0.0
	if not dg.air and dg.grabbed() == null and _was_dt >= 0.03 and by < 0.6 and dg.gait > 0.5:
		_top = maxf(_top, by / _was_dt)
	_was = dg.hero_pos
	_was_dt = dt


## Running is for floors: not on a beam, not where a piece has the hero's feet, not with a flame to carry.
func _pace_now() -> float:
	if dg.air or dg.grabbed() != null or not dg.beam_under().is_empty():
		return 1.0
	for p in dg.pieces.values():
		if p.data.type == "lantern" and p.burning() and not p.solved():
			return 1.0
	return dg.RUN


## The duel's own bot fights (duel_bot.gd); here it is made this player, and the game slowed to what the machine draws.
func _fight(d, delta: float) -> void:
	if _duel_was != d:
		_duel_was = d
		_duels += 1
		_pace = 0.0
		seed(hash("%d:%s:%s:%d" % [_seed, dg.id, dg.room, int(dg.row.get("duels", 0))]))
		if _who == "perfect":
			d._bot = "perfect"
		if d.bots != null and "_miss" in d.bots:
			d.bots._miss = float(_m.miss)
	_ring(d)
	if guest != null:
		guest.fight(d)
	_duel_pace(d, delta)


## Bells over a pack (dungeon_piece_bells.gd): the foe whose turn it is is taken on first, unless this try is to go wrong.
func _ring(d) -> void:
	if not d.laws.has("bell_order") or d.others.is_empty() or not d.e_state in [Duel.EState.IDLE, Duel.EState.RECOVER]:
		return
	var p: Node3D = null
	for q in dg.pieces.values():
		if q.data.type == "bells" and q.room == dg.room:
			p = q
	if p == null or p.slips > 0 or errs(p):
		return
	for id in d.laws.bell_order.order:
		for i in range(-1, d.others.size()):
			if str((d._enc if i < 0 else d.others[i].enc).get("id", "")).get_slice(":", 2) == str(id):
				if i >= 0:
					d.switch_target(i)
				return


## A fight is played by the frame: at four times real time on a slow machine one frame steps over a whole parry window.
## So its speed follows the frame rate, down to half of real time. Tick combat has its own steps and needs none of it.
## Hit-stop and slow motion are the duel's (duel_fx.gd): they come back to _base_time by themselves.
func _duel_pace(d, delta: float) -> void:
	if (load("res://scripts/combat_tick.gd") as GDScript).get(&"on"):
		return
	var real := delta / maxf(Engine.time_scale, 0.01)
	_pace = real if _pace == 0.0 else lerpf(_pace, real, 0.2)
	var was: float = d._base_time
	d._base_time = clampf(FIGHT_STEP / maxf(_pace, 0.001), 0.5, _speed)
	if is_equal_approx(Engine.time_scale, was):
		Engine.time_scale = d._base_time


## The way to push the stick for this step of the hall's clock.
func dir(dt: float) -> Vector3:
	if _ended:
		return Vector3.ZERO
	_t += dt
	_clock_speed(dt)
	_act_t -= dt
	_rest -= dt
	if _wait > 0.0:
		_wait -= dt
		return Vector3.ZERO
	_stall += dt
	if _stall > STALL:
		fail("no way on")
		return Vector3.ZERO
	if _stall > STALL_SKIP and _eased == 0:
		_eased = 1
		_give_way()
	elif _stall > STALL_FREE and _eased == 1:
		_eased = 2
		print("HALL RETRY unstuck room=%s goal=%s" % [dg.room, _goal.get("name", "none")])
		dg.unstuck()
		_goal = {}
		_way = []
	if _ended:
		return Vector3.ZERO
	if _look_about():
		return Vector3.ZERO
	if dg.air:
		return _to(_way[0], dt, 0.15, func(): pass) if not _way.is_empty() and _jumps.has(_way[0]) else Vector3.ZERO
	if _goal.is_empty():
		_pick()
	if _goal.is_empty():
		return Vector3.ZERO
	if not _way.is_empty():
		if _jumps.has(_way[0]) and _q(_way[0] - dg.hero_pos).length() > 0.9:
			if _roll(float(_m.err) * 0.5):
				_note("jump missed")
				_jumps.erase(_way[0])
				return Vector3.ZERO
			dg.try_jump((_way[0] - dg.hero_pos).normalized() * dg.jump_share(_q(_way[0] - dg.hero_pos).length() + 0.3))
			return Vector3.ZERO
		return _to(_way[0], dt, 0.05 if _way.size() > 1 and _jumps.has(_way[1]) else 0.25, func(): _way.pop_front())
	return _at_goal(dt)


## Twenty seconds without progress: leave this goal for a while and try another. The third time it is given up on.
func _give_way() -> void:
	if _goal.is_empty() or dg.grabbed() != null:
		return
	var what := str(_goal.name)
	_gave_up[what] = int(_gave_up.get(what, 0)) + 1
	print("HALL RETRY goal=%s room=%s times=%d at=%s" % [what, dg.room, _gave_up[what], _pos()])
	if int(_gave_up[what]) >= 3:
		fail("gave up on %s" % what)
		return
	_skip[what] = _t + 40.0
	_goal = {}
	_way = []


## A room seen for the first time is looked at, standing where it is safe to stand.
func _look_about() -> bool:
	var key := "%d:%s" % [dg.floor_n, dg.room]
	if float(_m.look) <= 0.0 or _looked.has(key) or dg.air or dg.grabbed() != null or not dg.beam_under().is_empty():
		return false
	for p in dg.pieces.values():
		if p.steers and p.room == dg.room and not p.solved():
			return false
	_looked[key] = true
	_wait = float(_m.look) * _rng.randf_range(0.6, 1.4)
	return true


func _to(at: Vector3, dt: float, near: float, there: Callable) -> Vector3:
	var to: Vector3 = at - dg.hero_pos
	to.y = 0.0
	var d := to.length()
	if d <= near:
		there.call()
		return Vector3.ZERO
	if d < _best - 0.2:
		_best = d
		_stall = 0.0
	# Never past the point in one step.
	var on := to.normalized()
	for p: Array in dg.plan.posts:  # round a pillar
		var by := _q(p[0] - dg.hero_pos)
		var ahead := by.dot(_q(on))
		var aside := by.dot(_q(on).orthogonal())
		if ahead > 0.0 and ahead < minf(d, 2.4) and absf(aside) < 0.95:
			var out := _q(on) - _q(on).orthogonal() * (signf(aside) if aside != 0.0 else 1.0) * 1.2
			return Vector3(out.x, 0, out.y).normalized()
	return on * minf(d / (dg.SPEED * dg._agi * maxf(dt, 0.001)), _pace_now())


func _at_goal(dt: float) -> Vector3:
	match str(_goal.kind):
		"piece":
			var p: Node3D = _goal.piece
			if not _due.is_empty() and _t >= float(_due.t):
				var given: Dictionary = _due.hint
				_due = {}
				_do(given)
			var hint: Dictionary = p.bot_hint()
			if hint.is_empty():
				if _due.is_empty():
					_goal = {}
				return Vector3.ZERO
			hint = _astray(p, hint)
			_hint = hint
			_waited = hint.do == "wait" or _waited and hint.do in ["swipe", "mash", "jump"]
			match str(hint.do):
				"go":
					# `nav`: over the room's own ways, not straight there (a thing on the far side of a walkway).
					if hint.get("nav", false) and hint.at != _nav_to:
						_nav_to = hint.at
						_way = []
						_jumps = []
						_through(p.room, hint.at)
						_way.pop_back()
						return Vector3.ZERO
					return _to(hint.at, dt, float(hint.get("near", 0.15)), func(): pass)
				"use":
					return _use(p.position, p.ent, dt)
				"stick":
					return _push(hint.dir)
				"swipe", "mash", "jump":
					_answer(p, hint)
			return Vector3.ZERO
		"foe":
			var e: Dictionary = dg.ent(_goal.id)
			if e.is_empty() or e.type != "foe":
				_goal = {}
				return Vector3.ZERO
			return _to(e.pos, dt, 0.5, func(): pass)
		"fall":
			# Straight on over the edge.
			return _to(_goal.at, dt, 0.1, func(): _goal = {})
	var t: Dictionary = dg.ent(_goal.id)
	if t.is_empty():
		_goal = {}
		return Vector3.ZERO
	return _use(t.pos, t, dt)


func _do(hint: Dictionary) -> void:
	match str(hint.do):
		"swipe":
			dg.input_swipe(str(hint.dir))
		"mash":
			dg.input_mash()
		"jump":
			dg.try_jump(hint.dir)


## For a piece that gives the robot's timed answers itself (a gust on a log): how many seconds before the blow this player
## answers, when the best is `best` before it. Below 0 it is late; -INF, no answer. `n` is the blow's
## number in this try: asked again for the same one, the answer is the same.
func hand(p: Node3D, best: float, n := 0) -> float:
	var key := "%s:%d:%d" % [p.id, int(_fails.get(p.id, 0)), n]
	if not _hands.has(key):
		_hands[key] = -INF if _roll(float(_m.err) * _learnt(p)) else _rng.randfn(0.0, float(_m.jitter) * _learnt(p))
	return best + float(_hands[key])


## The same for a piece that chooses the robot's answers itself: whether this try is to hold a wrong one. Asked as often as
## it likes, the answer is one for the whole try (until piece_failed or piece_solved).
func errs(p: Node3D) -> bool:
	_puzzle(p)
	return int(_try.wrong_at) >= 0


## How far a beam's bar runs before this player leans against it.
func slack() -> float:
	return float(_m.lag) * 1.5


## Seconds to the next press of a chain that is mashed: this player's hand, half as quick in a try that is to go wrong.
func mash_time(p: Node3D) -> float:
	var t := maxf(float(_m.mash), 0.125)
	return maxf(t * (2.0 if errs(p) else 1.0) + _rng.randfn(0.0, float(_m.jitter) * 0.25), 0.06)


## An answer is asked for: given now by a perfect player, else decided on now and given at its time, right or not, even
## if the moment is gone by then. A hint with `in` (seconds to the best moment) is answered around that moment, early or
## late; one without is answered `lag` after it was seen.
func _answer(p: Node3D, hint: Dictionary) -> void:
	if _who == "perfect":
		if float(hint.get("in", 0.0)) <= 0.026:
			_do(hint)
		return
	if not _due.is_empty() or _rest > 0.0:
		return
	var given := hint.duplicate()
	var late := float(_m.lag)
	# After a "wait" the piece has kept the robot for the moment: that is a timed answer too, though only late can be played.
	# A hint marked `puzzle` (a stroke of a sign) is remembered and not timed, whatever came before it.
	var timed: bool = hint.has("in") or (_waited and not hint.get("puzzle", false))
	if hint.has("in"):
		late = float(hint["in"])
	elif timed:
		late = 0.0
	elif hint.do == "mash":
		late = float(_m.mash) if _t - _mashed < 1.0 else late
		_mashed = _t
	if (hint.do != "mash" or hint.has("in")) and _roll(float(_m.err) * _learnt(p)):
		_note("no answer to %s" % JSON.stringify(hint))
		_rest = late + 0.6
		return
	if hint.do == "swipe":
		if not timed:
			_puzzle(p)
			if int(_try.n) == int(_try.wrong_at):
				given.dir = ["L", "R", "U", "D"].filter(func(l): return l != str(hint.dir))[_rng.randi() % 3]
				_note("wrong stroke %s for %s" % [given.dir, hint.dir])
			_try.n = int(_try.n) + 1
		elif _roll(float(_m.err) * 0.5):
			given.dir = ["L", "R", "U", "D"].filter(func(l): return l != str(hint.dir))[_rng.randi() % 3]
	_waited = false
	_due = {"t": _t + maxf(late + _rng.randfn(0.0, float(_m.jitter) * _learnt(p) * (1.0 if hint.do != "mash" or hint.has("in") else 0.25)), 0.0), "hint": given}
	_rest = float(_due.t) - _t + (0.0 if hint.do == "mash" and not hint.has("in") else 0.15)


## The try at a puzzle going on, with its wrong answer if this one is to have one.
func _puzzle(p: Node3D) -> void:
	_try = _tries.get(p.id, {})
	if not _try.is_empty():
		return
	var chance := float(_m.wrong) * pow(0.4, int(_fails.get(p.id, 0)))
	_try = {"id": p.id, "n": 0, "wrong_at": _rng.randi() % 3 if _roll(chance) else -1, "since": _t}
	_tries[p.id] = _try


## A hint may carry `wrong`, the hint a wrong guess would follow (the lantern one would light first): taken for as long as
## this try is a wrong one, at most 15 s.
func _astray(p: Node3D, hint: Dictionary) -> Dictionary:
	if not hint.get("wrong") is Dictionary:
		return hint
	_puzzle(p)
	return hint.wrong if int(_try.wrong_at) >= 0 and _t - float(_try.since) < 15.0 else hint


## The stick as this player pushes it: every change of the hint's way comes late by lag and jitter, and some not at all.
func _push(want: Vector3) -> Vector3:
	if _who == "perfect":
		return want
	var last: Vector3 = _sticks[-1][1] if not _sticks.is_empty() else _stick
	if want.distance_to(last) > 0.15:
		var late := maxf(float(_m.lag) + _rng.randfn(0.0, float(_m.jitter)), 0.0) + (0.35 if _roll(float(_m.err)) else 0.0)
		_sticks.append([maxf(_t + late, float(_sticks[-1][0]) if not _sticks.is_empty() else 0.0), want])
	while not _sticks.is_empty() and float(_sticks[0][0]) <= _t:
		_stick = _sticks.pop_front()[1]
	return _stick


func _use(at: Vector3, e: Dictionary, dt: float) -> Vector3:
	if dg.near.get("id", "") == e.id and dg.near.type == e.type:
		if e.type == "piece" and float(_m.think) > 0.0 and not _thought.has(e.id):
			_thought[e.id] = true
			_wait = float(_m.think) * _rng.randf_range(0.6, 1.4)
			return Vector3.ZERO
		if _act_t <= 0.0:
			_act_t = 0.5
			if e.type in ["stairs", "exit"]:
				_rows()
			dg.interact()
			if e.type in ["shrine", "chest"]:
				_goal = {}
		return Vector3.ZERO
	return _to(at, dt, 0.3, func(): pass)


# ---------------------------------------------------------------- what to do next

func _pick() -> void:
	var here: String = dg.room
	var wants: Array = []
	for p in dg.pieces.values():
		if p.data.get("side", false) and not _m.side:
			continue
		if not (p.bot_hint() as Dictionary).is_empty():
			wants.append({"kind": "piece", "piece": p, "name": "piece " + p.id, "room": p.room, "at": p.position, "rank": 1})
	for e: Dictionary in dg.ents:
		match e.type:
			"foe":
				wants.append({"kind": "foe", "id": e.id, "name": "foe " + e.id, "room": e.room, "at": e.pos, "rank": 1})
			"chest":
				if dg.unlocked(e.data) and (_m.side or not e.data.get("vault", false)):
					wants.append({"kind": "use", "id": e.id, "name": "chest " + e.id, "room": e.room, "at": e.pos, "rank": 1})
			"shrine":
				if str(dg.run.at) != e.id and not _printed.has("rest:" + e.id):
					wants.append({"kind": "use", "id": e.id, "name": "shrine " + e.id, "room": e.room, "at": e.pos, "rank": 0})
			"stairs", "exit":
				if dg.unlocked(e.data) and (e.type == "stairs" or e.data.get("clear", true)) and int(e.data.get("to", 99)) > dg.floor_n:
					wants.append({"kind": "use", "id": e.id, "name": e.type, "room": e.room, "at": e.pos, "rank": 3})
	# What it gave way on comes back when nothing else is left (the stairs do not count while something was skipped).
	var kept := wants.filter(func(w): return float(_skip.get(w.name, -1.0)) < _t)
	if not kept.is_empty():
		wants = kept
	# The nearest by rooms, then the rank; a way that needs a fall comes after every way that does not, and before leaving.
	var best := {}
	var cost := INF
	var road: Array = []
	for w: Dictionary in wants:
		# What lies under a fall and nowhere else is the price of falling: only the test halls send the robot down for it.
		for falls in ([false, true] if w.rank == 3 or w.kind == "piece" or dg.hall.get("entrance", {}).get("test", false) else [false]):
			var r: Array = dg.plan.route(here, w.room, falls)
			if w.room != here and r.is_empty():
				continue
			var c := r.size() + float(w.rank) * 100.0 * (1.0 if w.rank == 3 else 0.01) + (50.0 if falls else 0.0) + (w.at as Vector3).distance_to(dg.hero_pos) * 0.001
			if c < cost:
				cost = c
				best = w
				road = r
			break
	if best.is_empty():
		return
	if best.kind == "use" and best.name.begins_with("shrine"):
		_printed["rest:" + best.id] = true
	_way = []
	_jumps = []
	_goal = best
	_best = INF
	_nav_to = Vector3.INF
	_sticks = []
	_stick = Vector3.ZERO
	_note("goal %s" % best.name)
	for step: Array in road:
		var l: Dictionary = dg.plan.links[step[0]]
		if l.kind == "fall":
			# Walk to the edge from inside the room, and over it: what comes after is picked again from below.
			_through(str(step[1]), l.way[0])
			_way.pop_back()
			_goal = {"kind": "fall", "at": l.way[0], "name": "fall " + l.id}
			return
		var pts: Array = (l.way as Array).duplicate()
		if l.a != str(step[1]):
			pts.reverse()
		_through(str(step[1]), pts[0])
		for i in range(1, pts.size()):
			_way.append(pts[i])
	_through(str(best.room), best.at)
	_way.pop_back()


static func _q(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## Across a room to `to`: straight, or along the room's `nav` ([dx, dz] points joined in a line, which may come back through
## a point to make a crossing) where it has one, the shortest way over it. A point written [dx, dz, 1] is parted from the
## one before it by a gap: the robot jumps, that way and back.
func _through(room: String, to: Vector3) -> void:
	var nav: Array = dg.plan.rooms[room].data.get("nav", [])
	for p in dg.pieces.values():
		if p.room == room and p.solved() and p.has_method("over"):
			_way.append_array(p.over(_way[-1] if not _way.is_empty() else dg.hero_pos, to))
	if not nav.is_empty():
		var from: Vector3 = _way[-1] if not _way.is_empty() else dg.hero_pos
		var pts: Array = []
		var next := {}  # point: {the one beside it: whether a jump parts them}
		var was := -1
		for o: Array in nav:
			var p: Vector3 = dg.plan.spot(room, o)
			var k := pts.find_custom(func(q): return _q(q - p).length() < 0.05)
			if k < 0:
				k = pts.size()
				pts.append(p)
				next[k] = {}
			if was >= 0 and was != k:
				next[was][k] = o.size() > 2
				next[k][was] = o.size() > 2
			was = k
		var i := _nearest(pts, from)
		var j := _nearest(pts, to)
		var back := {j: j}
		var queue := [j]
		while not queue.is_empty() and not back.has(i):
			var at: int = queue.pop_front()
			for k: int in next[at]:
				if not back.has(k):
					back[k] = at
					queue.append(k)
		_way.append(pts[i])
		while i != j and back.has(i):
			var to_: int = back[i]
			_way.append(pts[to_])
			if next[i][to_]:
				_jumps.append(pts[to_])
			i = to_
	_way.append(to)


func _nearest(pts: Array, p: Vector3) -> int:
	var best := 0
	for i in pts.size():
		if (pts[i] as Vector3).distance_to(p) < (pts[best] as Vector3).distance_to(p):
			best = i
	return best


# ---------------------------------------------------------------- the report

func _rows() -> void:
	var fresh := false
	for r: Dictionary in dg.run.rows:
		var key := "%d:%s" % [int(r.floor), r.room]
		if _done_floors.has(key):
			continue
		_done_floors[key] = true
		print(RunLog.line(r, float(Run.stats().max_hp)))
		if int(r.floor) == dg.floor_n:
			fresh = true
	if fresh:
		print("HALL SUM floor=%d draws=%d@%s %s" % [dg.floor_n, _here, _here_at, RunLog.sums((dg.run.rows as Array).filter(func(r): return int(r.floor) == dg.floor_n))])


func _pos() -> String:
	return "(%.1f,%.1f,%.1f)" % [dg.hero_pos.x, dg.hero_pos.y, dg.hero_pos.z]


func _sum() -> void:
	var land: Dictionary = (load("res://scripts/overworld_hero.gd") as GDScript).get_script_constant_map()
	print("HALL speed top=%.2f land=%.2f" % [_top, float(land.RUN_SPEED) * dg._agi])
	print("HALL SUM hall=%s %s bot=%s seed=%d level=%d gold=%d" % [dg.id, RunLog.sums(dg.run.rows), _who, _seed, Run.combat_level(), int(Run.data.gold) - _gold])


func cleared(t: float) -> void:
	_ended = true
	_sum()
	print("HALL DONE %s t=%.0f draws=%d" % [dg.id, t, _draws])
	dg.get_tree().quit()


## What is still shut on this floor and the facts it lacks: "door:way(piece:order)".
func _shut() -> String:
	var out := PackedStringArray()
	var lacks := func(d: Dictionary) -> String: return "+".join(PackedStringArray((d.get("opens_on", []) as Array).filter(func(f): return not dg.has_fact(str(f)))))
	for l: Dictionary in dg.plan.links.values():
		if not (l.door as Dictionary).is_empty() and l.door.on:
			out.append("door:%s(%s)" % [l.id, lacks.call(l.data.door)])
	for e: Dictionary in dg.ents:
		if e.type in ["stairs", "exit", "chest"] and not dg.unlocked(e.data):
			out.append("%s:%s(%s)" % [e.type, e.id, lacks.call(e.data)])
	return ",".join(out) if not out.is_empty() else "-"


## Every failure says where: the room, the goal, the piece and its last hint, so that the line alone is enough to go on.
func fail(why: String) -> void:
	if _ended:
		return
	_ended = true
	_rows()
	if not dg.run.is_empty():
		_sum()
	for l: String in _trail:
		print("HALL TRAIL %s" % l)
	var p: Node3D = dg.grabbed() if dg.grabbed() != null else _goal.get("piece")
	print("HALL FAILED %s; floor=%d room=%s goal=%s piece=%s hint=%s at=%s bot=%s seed=%d t=%.0f lost=%d shut=%s" % [why, dg.floor_n, dg.room, str(_goal.get("name", "none")).replace(" ", ":"),
		"%s/%s/%d" % [p.id, p.data.type, int(_fails.get(p.id, 0))] if p != null else "-", JSON.stringify(_hint).replace(" ", ""), _pos(), _who, _seed, float(dg.run.get("t", 0.0)), losses, _shut()])
	dg.get_tree().quit()

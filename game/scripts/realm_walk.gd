extends "res://scripts/war_online.gd"

## A sealed realm walked about in, from a story save (docs/p13/realm.md; realm_session.gd makes it at WALK THERE and has the line). The
## Shared movement and sword controls, with numbered orders for the hands. The host alone
## chooses reach, actions, gear, cargo, death, delivery and the result of each blow.
##
## While it is there it stands in for both `war` and `raid` on the land, so that nothing of the story runs: nobody of it is talked to,
## fought or gathered from. Run.data is a copy to be thrown away and nothing is saved; what the story had, and where its hero stood, is
## put back as it was by `over`. A game killed in here leaves the story's save as it was before.
##
## Gathering: the hero stands by one of the spots the host listed, and holds still as long as its rules ask. Then the host is told which
## spot, and nothing else. Where the hero stands is what the host has let the feet walk to; what comes of it is its receipt.
## It is for friends on one machine and for tests, and no fair contest.

## How near the hero goes before it is offered, in metres (the host reaches 3), and how long the hands take, in seconds.
const NEAR := 2.6
const HANDS := 2.1
const PROPS := 70.0
const WORDS := "A sealed realm, kept by its host. For trusted friends: not a fair contest."


## war_fort.gd's place: nothing is built by hand here.
class NoFort:
	func can_build() -> bool:
		return false


var s: RefCounted
var fort := NoFort.new()
## What the last gathering came to, for the check.
var last := {}
var _story := {}
var _at_work := ""  # the spot the hands are on
var _hands := 0.0
var _from := Vector3.INF
var _props := {}
var _next_props := 0
var _nearby := preload("res://scripts/realm_spots.gd").new()
var _stream := []


func _init(world: Overworld, session: RefCounted) -> void:
	s = session
	_story = {"data": Run.data, "no_save": Run.no_save, "raid": world.raid, "pos": world.hero_pos, "safe": world._last_safe, "yaw": world.hero_yaw, "cam": world.cam_yaw, "biome": world._biome,
		"others": world.clans().land.others, "remote": world._remote, "near": world.near, "watch": Clan.watch, "hidden": []}
	for e: Dictionary in world.ents:
		if e.type in ["foe", "beast", "qfoe", "player"] and e.get("node") is Node3D and e.node.visible:
			e.node.visible = false
			_story.hidden.append(e.node)
	Run.no_save = true
	Run.data = Run.data.duplicate(true)
	Run.data.merge({"clan": {}, "rival": {}, "rival2": {}, "builds": []}, true)
	world._remote = {}
	world.near = {}
	super(world)
	Clan.watch = _story.watch  # the story's rules are not asked anything here
	world.raid = self
	world.war = self
	world.clan._show()


## Back in the story, as it was left. quiet: the land itself is going, so nothing is drawn.
func over(quiet := false) -> void:
	if _story.is_empty():
		return
	var was := _story
	_story = {}
	if not quiet:
		_gone_all()
		for bag: Dictionary in [_nodes, _cloths, _sacks, _props]:
			for k: Variant in bag:
				if bag[k] != null:
					(bag[k] as Node).queue_free()
		for p: Array in _puffs:
			(p[0] as Node).queue_free()
		InkUi.release("raid ")
	Run.data = was.data
	Run.no_save = was.no_save
	ow.raid = was.raid
	ow.war = null
	ow._remote = was.remote
	ow.near = was.near
	s.walk = null
	if fight != null:
		fight.war = null
	cannon.raid = null
	if quiet:
		if ow.raid != null:
			ow.raid.let_go()
			ow.raid = null
		return
	ow.gather_progress = -1.0
	ow.clan.land.others = was.others
	ow.clan._show()
	ow.hero_pos = was.pos
	ow.terrain._update_chunks(true)
	ow.mover._relocate(was.pos, "realm")
	ow.hero_pos = was.pos
	ow.hero.position = was.pos
	ow._last_safe = was.safe
	ow.hero_yaw = was.yaw
	ow.hero.rotation.y = was.yaw
	ow.cam_yaw = was.cam
	ow._biome = was.biome
	ow.theme.name = ow.place_name()
	for n: Variant in was.hidden:
		if is_instance_valid(n):
			n.visible = true
	ow.refresh_hero()
	ow._collect_ents()


func let_go() -> void:
	over(true)


# ---------------------------------------------------------------- the line, which is the session's

func _line(_t: int) -> void:
	pass


func _say(m: Dictionary) -> void:
	if m.k in ["f", "g", "c"] and s.inside():  # feet, appearance and combat input only
		s._say(m)


func act(c: Dictionary) -> void:
	if s.inside() and c.get("c") in ["swing", "block", "deflect", "dodge"]:
		if _at_work != "":
			_stop()
		super(c)


func _worn_now() -> Array:
	var heir: Dictionary = s.heir()
	return [heir.w, heir.r, heir.wear, heir.name]


func _ordered(_state: Dictionary, _c: Dictionary) -> void:
	pass


## The host has let this player in, now or again after a lost line, and says where they stand.
func come_in(m: Dictionary) -> void:
	_nearby.index(s.spots)
	_stream.clear()
	_next_props = 0
	for k in _props:
		(_props[k] as Node).queue_free()
	_props.clear()
	state = "in"
	id = m.id
	Run.data.pid = id
	fight.me = id
	_kit = _worn_now()
	_epoch = int(m.n)
	_pushed = int(m.get("t", 0))
	_push = Vector3.ZERO
	sim.tick = 0
	_looks = {"": 0}
	var to := _spot(Vector2i(int(m.x), int(m.z)))
	if to.distance_to(ow.hero_pos) > 1.0:
		_put(to)


func lost() -> void:
	if state == "in":
		fight._holding = false
		fight._gest.clear()
		_guess = {}
		_guard = {}
		state = "joining"
		_ahead = -INF
		_clan_news = {}
		_stop()
		_gone_all()


func _event(e: Dictionary) -> void:
	e.erase("pk")  # the story's blade and whetstones have no part in this
	if e.get("p") == id and (e.e in ["hurt", "downed", "hit"] or e.e == "o_took") and _at_work != "":
		_stop()
	super(e)


# ---------------------------------------------------------------- once a frame

func frame(delta: float) -> void:
	s.frame()
	if _story.is_empty():
		return
	if not s._want or not s.inside() and not s.state in ["asking", "in", "lost"]:
		# Sent away, or there is no such realm any more: the page says why.
		over()
		ow.hud.open("clan")
		return
	ow.hero.set_walk(0.0)
	if ow._bot == "":
		if ow.hud.screen == "":
			ow.mover._move_hero(delta)
		else:
			ow.mover.reset_motion()
			if fight._holding:
				fight.hold(false)
			fight._gest.clear()
	super(delta)
	s.at_cm = Vector2(_cm(ow.hero_pos))
	var b := Land.biome(ow.hero_pos.x, ow.hero_pos.z)
	if b != ow._biome:
		ow._biome = b
		ow.theme.name = ow.place_name()
		Music.set_region(Music.place(b, ow.hero_pos))
	_work(delta)
	if Time.get_ticks_msec() >= _next_props:
		_next_props = Time.get_ticks_msec() + 400
		_show_props()
	if not _stream.is_empty():
		_stream_props()


func pace() -> float:
	return super() if on() else 0.0


# ---------------------------------------------------------------- gathering

func _off_by(spot: String) -> float:
	var p: Dictionary = s.spots[spot]
	return Vector2(p.x * 0.01 - ow.hero_pos.x, p.z * 0.01 - ow.hero_pos.z).length()


## The nearest spot that has something, within so many metres, or "".
func _near_spots(radius: float) -> Array:
	return _nearby.candidates(Vector2(ow.hero_pos.x,ow.hero_pos.z),radius)


func spot_near(far: float, mat := "") -> String:
	var best := ""
	for k: String in _near_spots(far):
		if (mat == "" or s.spots[k].mat == mat) and _off_by(k) < far and s.bare_for(k) == 0:
			best = k
			far = _off_by(k)
	return best


func prompt() -> String:
	if not on() or _at_work != "" or not s.orders.wait.is_empty():
		return ""
	var action := super()
	if action != "":
		return action
	return "GATHER" if spot_near(NEAR) != "" else ""


func interact() -> void:
	var action := prompt()
	if action == "GATHER":
		_begin(spot_near(NEAR))
	elif action in ["ROB", "PULL DOWN", "SPIKE", "TAKE ROPE", "TAKE CANNON", "LET GO", "FIRE"]:
		var why: String = s.order({"do": "raid_hand", "key": action})
		if why != "":
			Run.captions.append(why)


func _begin(spot: String) -> void:
	_at_work = spot
	_hands = 0.0
	_from = ow.hero_pos
	ow.gather_label = "GATHER"
	ow.gather_progress = 0.0


func _stop() -> void:
	_at_work = ""
	ow.gather_progress = -1.0


func _work(delta: float) -> void:
	if _at_work == "":
		return
	if not on() or ow.hero_pos.distance_to(_from) > 0.4:
		_stop()
		return
	_hands += delta / Engine.time_scale
	ow.gather_progress = minf(_hands / HANDS, 1.0)
	if _hands >= HANDS and s.orders.wait.is_empty():
		var no: String = s.order({"do": "gather", "id": _at_work})
		_stop()
		if no != "":
			Run.captions.append("%s." % no)


## What became of an order, as the session heard it.
func receipt(r: Dictionary) -> void:
	if r.c.do == "raid_hand" and not r.ok:
		Run.captions.append("Interrupted. %s" % r.why)
	if r.c.do != "gather":
		return
	last = r
	if not r.ok:
		Run.captions.append("The host refused it. %s." % r.why)
		Sfx.ui("ui_close")
		return
	for m: String in r.bag:
		ow.hud._pops.append({"text": "+%d %s" % [int(r.bag[m]), ow.clan.words({m: 1}).trim_prefix("1 ")], "age": 0.0})
	_sound("pickup", ow.hero_pos, 0.0)


func _show_props() -> void:
	_stream.clear()
	for k: String in _props.keys():
		if not s.spots.has(k) or _off_by(k) > PROPS + 15.0:
			(_props[k] as Node).queue_free()
			_props.erase(k)
	for k: String in _props:
		_update_prop(k)
	for k: String in _near_spots(PROPS):
		if not _props.has(k):
			var d := _off_by(k)
			if d < PROPS:
				_stream.append([d,k])
	_stream.sort_custom(func(a,b):return a[0]>b[0])


func _stream_props() -> void:
	var until := Time.get_ticks_usec()+1000
	for i in 4:
		if _stream.is_empty():
			return
		var k: String = _stream.pop_back()[1]
		if _off_by(k) < PROPS:
			_props[k] = _prop(s.spots[k])
			_update_prop(k)
		if Time.get_ticks_usec() >= until:
			return


func _update_prop(k: String) -> void:
	var full: bool = s.bare_for(k) == 0
	(_props[k].get_child(0) as Node3D).visible = full
	(_props[k].get_child(1) as Node3D).visible = not full


## A spot and, under it, what is left of it once it is bare, as War mode draws them (war.gd).
func _prop(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(p.x * 0.01, Land.height(p.x * 0.01, p.z * 0.01), p.z * 0.01)
	ow.add_child(root)
	var tree: bool = Land.NODES.has(p.kind) and Land.NODES[p.kind].skill == "woodcutting"
	if p.kind == "ashwood":
		Kit._part(root, Kit.mesh("dead"), Vector3.ZERO, Kit.mat("ashbark", Color(0.2, 0.12, 0.1)), Vector3.ZERO, Vector3.ONE * 1.2)
	elif Land.NODES.has(p.kind):
		Kit._part(root, Kit.mesh("node_" + p.kind), Vector3.ZERO, Kit.baked_mat() if tree else null)
	else:
		Kit._part(root, Kit.mesh("rock"), Vector3.ZERO, Kit.mat("realm_" + p.mat, {"hide": Color("#7A5A3A"), "cinder": Color("#4A3A38"), "grave_dust": Color("#8A877C")}.get(p.mat, Color("#6E6A62"))), Vector3.ZERO, Vector3(0.9, 0.7, 0.9))
	if tree:
		Kit._part(root, Kit.mesh("stump"), Vector3.ZERO, Kit.mat("bark_solo", Color(0.3, 0.2, 0.12)))
	else:
		Kit._part(root, Kit.mesh("rock"), Vector3.ZERO, Kit.mat("stone_solo", Color(0.4, 0.38, 0.36)), Vector3.ZERO, Vector3(0.7, 0.4, 0.7))
	return root


# ---------------------------------------------------------------- keys, taps and the screen

func input(h: WorldHud, event: InputEvent) -> bool:
	# Route releases too. Otherwise a guard can stay held after F is up.
	if event is InputEventKey and event.keycode in [KEY_R, KEY_X]:
		return true  # the host issues a sword, no quiver. Use the action prompt for a rope.
	if super(h, event):
		return true
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	if event.keycode in [KEY_C, KEY_I]:
		h.open("clan")
		return true
	# What the other keys open is the story's.
	return event.keycode in [KEY_J, KEY_K, KEY_H, KEY_B, KEY_T, KEY_G, KEY_V, KEY_L, KEY_X]


func press(h: WorldHud, pos: Vector2) -> bool:
	if h._tap(h._buttons().bag).has_point(pos):
		h.open("clan")
		return true
	return false


func purse() -> int:
	return 0


func held(_what: String) -> String:
	return ""


func hud_line() -> String:
	if carried() > 0:
		return "Cargo at risk    /    Return to your vault or town. A fall drops the sack."
	if on() and sim.players.has(id) and _nearest() < 30.0:
		return "Swipe to strike   /   Hold to guard   /   Swipe up to parry" if Look.touch() else "J  Cut     K  Heavy     F  Guard     Q  Parry     Shift  Dodge"
	return WORDS


func draw_hud(_h: WorldHud) -> void:
	pass


func draw(h: WorldHud) -> void:
	if not on():
		_strip(h, "The realm does not answer", "It is asked again every two seconds. Your story is as you left it.")
		return
	super(h)
	var shown := {}
	for i in 3:
		var best := ""
		for k: String in _near_spots(140.0):
			if not shown.has(s.spots[k].mat) and _off_by(k) < (140.0 if best == "" else _off_by(best)) and s.bare_for(k) == 0:
				best = k
		if best == "":
			break
		shown[s.spots[best].mat] = true
		_mark(h, _spot(Vector2i(s.spots[best].x, s.spots[best].z)) + Vector3(0, 2.6, 0), String(s.spots[best].label).to_upper(), PAPER)
	for k: String in _props:
		var left: int = s.bare_for(k)
		var at: Vector3 = (_props[k] as Node3D).position + Vector3(0, 1.4, 0)
		if left > 0 and _off_by(k) < 12.0 and not ow.cam.is_position_behind(at):
			h._text("Bare: %d s" % left, ow.cam.unproject_position(at), 16, PAPER)

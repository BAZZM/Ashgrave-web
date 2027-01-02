extends "res://land/folk.gd"
## One of the people on the roads (play_travel.gd), what they carry, and what the hero does for them. Stands at the land's zero, so
## that everything in it is in the land's own metres. docs/TRAVEL.md tells each of them.

## id: [name, figure, what is seen of them from afar, what E is, what they ask, and two things they say once helped]
const SAID := {
	"stack": ["Stan, a porter", "joss", "A stack of parcels is coming along the road. It has legs.", "HELP",
		"'Is somebody there?' says the stack. 'I'm Stan. Walk behind me, would you? Some of it gets off.'",
		"'I sent away for a trolley,' says Stan. 'I'm carrying it now. Third one down.'", "'It's a knack,' says the stack. 'You lean till it goes quiet.'"],
	"slow": ["Mrs Ackroyd, and Lightning", "hetty", "A woman is walking a tortoise. From the look of it they set off in the spring.", "WALK WITH",
		"'You may walk with us,' says Mrs Ackroyd. 'BEHIND. If Lightning sees anybody in front he thinks it's a race, and then there's no holding him.'",
		"'We're in for the Long Round next year,' says Mrs Ackroyd. 'We've set off.'", "'He chased a snail once,' says Mrs Ackroyd. 'It was all over so fast.'"],
	"lost": ["Mr Pell, a mapmaker", "titus", "A man in the road is turning a map round and round. Then he tries turning himself round.", "HELP",
		"'Don't TELL me the way,' says Mr Pell, 'I'll not take it in. Just face it, and I'll go where you're looking.'",
		"'I've put you on it,' says Mr Pell. You are a small mountain.", "'They've moved north again,' says Mr Pell. 'Nobody writes to me.'"],
	"hat": ["Miss Garside", "maryjane", "A woman is coming along under a very big hat. The hat would rather be somewhere else.", "HELP",
		"'It does this,' says Miss Garside. 'It smells the woods and it's off. Catch it when it sits down. It can't sit for long.'",
		"'I've sewn a ribbon on,' says Miss Garside. 'Now it's telling people I'm controlling.'", "'It was a lovely hat when it was small,' says Miss Garside."],
	"post": ["Len, express post", "nipper", "Somebody is coming up the road very fast, holding a letter out in front of him.", "RACE",
		"'Can't stop!' says Len, and stops. 'Express! Nobody's ever beaten me to the end of this road. Nobody's ever... GO!'",
		"'I've a new one,' says Len. 'It says SLOW DOWN. I've not had time to open it.'", "'Second class just WALK,' says Len. 'I've seen them do it.'"],
	"night": ["Ossie, night watchman", "silas", "A lantern is coming along the road, not lit. Behind it somebody is humming as loud as he can.", "WALK WITH",
		"'Night watchman,' says Ossie, and takes hold of your sleeve. 'Walk me along a bit? Stay close. And don't RUN. If you run I'll want to know what from.'",
		"'There's a nice bush along there,' says Ossie. 'It said good evening. I said it back. You don't want to start anything.'", "'I asked to go on days,' says Ossie. 'They've a day watchman. He's frightened of people.'"],
}
const WON := {
	"stack": "All of it, and all the way. 'Who's it for?' you ask. Stan looks at a label. It's for Stan.",
	"slow": "You have kept up. 'He likes you,' says Mrs Ackroyd. 'He's turning round to look. Call back about four.'",
	"lost": "'Right every time,' says Mr Pell. 'I drew this map myself, you know. From memory. Somebody else's.'",
	"hat": "'Thank you,' says Miss Garside. The hat doesn't say anything.",
	"post": "You are there first. 'BEATEN,' says Len. 'Well. As you're here.' He gives you the letter. It says HURRY UP LEN.",
	"night": "'That's me round,' says Ossie. 'Nothing to report. I had my eyes shut, but it SOUNDED all right.'",
}
const PARCELS := 3       # how many get off
const EVERY := 9.0       # metres between them
const LEFT := 20.0       # metres he goes on before he misses one
const PACES := 13.0      # seconds behind the tortoise
const ASKS := 3
const HOPS := 4          # before the hat is out of breath
const LEN := 10.2        # metres a second
const ROUND := 38.0      # metres with the watchman
const BRAVE := 8.0
const PAPER := Color("#E3DAC2")
const WOOD := Color("#6E5440")
const SOOT := Color("#2A2733")
const STRAW := Color("#B89C5C")
const GLOW := Color("#FFB347")

var man: RefCounted          # play_travel.gd
var at := Vector2.ZERO
var s := 0.0                 # metres along their road
var way := 1.0
var busy := false
var n := 0                   # how far it has got
var fig: Node3D
var thing: Node3D            # what they carry, or lead
var loose: Node3D            # what has got away from them
var carry: Node3D
var goal: Node3D
var clock := 0.0
var came := 0.0              # metres since the last thing
var speed := 0.0
var to_end := true           # the place Mr Pell wants is the far end of the road
var hops := 0
var _up_at := Vector2.ZERO
var _land := Vector2.ZERO
var _told := false
var _stay := 0.0
var _warned := false


func _process(_delta: float) -> void:
	pass  # play_travel.gd steps it: not in a duel, nor under an open page


func begin(by: RefCounted, id: String, from: float, going: float) -> void:
	man = by
	ow = man.ow
	site = id
	s = from
	way = going
	ow.add_child(self)
	_last = _hero()
	at = man.along(id, s)[0]
	fig = _fig(SAID[id][1], _ground(at), 0.0)
	fig.rotation.y = _yaw(man.along(id, s)[1] * way)
	ent = {"id": "travel_" + id, "type": "spot", "verb": _verb(), "pos": fig.position, "label": SAID[id][0], "height": 2.5, "node": fig, "use": use}
	thing = Node3D.new()
	(self if id == "slow" else fig).add_child(thing)
	_outfit()
	for m in find_children("*", "MeshInstance3D", true, false):
		if not fig.is_ancestor_of(m) or thing.is_ancestor_of(m):
			m.visibility_range_end = 70.0


func _verb() -> String:
	return "TALK" if done() else str(SAID[site][3])


func done() -> bool:
	return int(man.book().get(site, 0)) > 0


static func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, Land.walk_height(p.x, p.y), p.y)


static func _yaw(d: Vector2) -> float:
	return atan2(-d.x, -d.y)


func _flat_hero() -> Vector2:
	return Vector2(_hero().x, _hero().z)


# ---------------------------------------------------------------- what they have with them

func _parcel(k: int, on: Node3D) -> Node3D:
	var b := Node3D.new()
	on.add_child(b)
	var w := 0.62 - 0.05 * (k % 3)
	_bx(Vector3.ZERO, Vector3(w, 0.3, 0.46), [Color("#A98E62"), PAPER, Color("#8C6C4C")][k % 3], b)
	_bx(Vector3(0, -0.005, 0), Vector3(0.07, 0.312, 0.47), Toff.RED, b)
	return b


func _hat(on: Node3D) -> Node3D:
	var h := Node3D.new()
	on.add_child(h)
	_cyl(Vector3.ZERO, 0.78, 0.07, STRAW, h, 0.7, 14)
	_cyl(Vector3(0, 0.07, 0), 0.3, 0.07, Toff.RED, h, 0.29, 10)
	_cyl(Vector3(0, 0.14, 0), 0.29, 0.2, STRAW, h, 0.16, 10)
	return h


func _outfit() -> void:
	match site:
		"stack":
			_bx(Vector3(0, 0.75, 0.42), Vector3(0.6, 0.08, 0.5), WOOD, thing)
			for k in 6:
				_parcel(k, thing).position = Vector3(0.05 * sin(k * 2.0), 0.83 + 0.31 * k, 0.42)
		"slow":
			_ball(Vector3(0, 0.2, 0), 0.3, Color("#5C7A50"), thing, Vector3(1, 0.75, 1.25))
			_cyl(Vector3(0, 0.1, 0), 0.34, 0.06, Color("#8C6C4C"), thing, 0.33, 10)
			_ball(Vector3(0, 0.22, -0.46), 0.1, Color("#8FAE5A"), thing)
			for k in 4:
				_ball(Vector3(0.24 * (1 if k % 2 else -1), 0.06, 0.24 * (1 if k < 2 else -1)), 0.08, Color("#8FAE5A"), thing)
			if done():
				_cyl(Vector3(0, 0.38, 0.1), 0.015, 0.6, WOOD, thing, -1.0, 5)
				_bx(Vector3(0, 0.76, 0.24), Vector3(0.02, 0.2, 0.28), Toff.RED, thing)
			goal = _cyl(Vector3.ZERO, 0.012, 1.0, Toff.RED, null, -1.0, 4)  # the lead
		"lost":
			thing.position = Vector3(0, 1.25, -0.5)
			_bx(Vector3(0, -0.25, 0), Vector3(0.75, 0.5, 0.02), PAPER, thing)
			_bx(Vector3(0.1, 0.05, 0), Vector3(0.3, 0.05, 0.03), Toff.RED, thing).rotation.z = 0.5
		"hat":
			_hat(thing).position = Vector3(0, 1.62, 0)
		"post":
			_bx(Vector3(0.1, 0.75, 0.25), Vector3(0.42, 0.34, 0.16), Toff.RED, thing)
			_bx(Vector3(-0.2, 1.15, -0.55), Vector3(0.24, 0.16, 0.02), PAPER, thing)
			_cyl(Vector3(0.2, 0.9, 0.3), 0.02, 1.3, WOOD, thing, -1.0, 5)
			_bx(Vector3(0.2, 1.85, 0.5), Vector3(0.02, 0.3, 0.42), PAPER, thing)
		"night":
			_cyl(Vector3(-0.46, 0.7, -0.25), 0.025, 1.5, WOOD, thing, -1.0, 5)
			_cyl(Vector3(-0.46, 2.0, -0.6), 0.17, 0.3, Color("#7D735F"), thing, 0.17, 8)
			_cyl(Vector3(-0.46, 2.3, -0.6), 0.2, 0.08, SOOT, thing, 0.05, 8)
			_bx(Vector3(-0.46, 2.16, -0.42), Vector3(0.04, 0.04, 0.4), WOOD, thing)
			goal = _cyl(Vector3(-0.46, 2.01, -0.6), 0.18, 0.28, GLOW, thing, 0.18, 8)
			goal.material_override = Kit.mat("travel_lamp", GLOW, 0.9, 2.0)
			goal.visible = done()


# ---------------------------------------------------------------- walking

## Along their road at `v`, turning round at its ends. Says how far they came.
func _walk(delta: float, v: float) -> float:
	var on: Array = man.along(site, s)
	var d: Vector2 = on[1] * way
	var off := _flat_hero() - at
	if off.length() < 0.95 and off.dot(d) > 0.0:  # somebody is stood in the way
		fig.set_walk(0.0)
		return 0.0
	s += way * v * delta
	var end: float = man.length(site)
	if s < 0.0 or s > end:
		s = clampf(s, 0.0, end)
		way = -way
	at = man.along(site, s)[0]
	fig.position = _ground(at)
	fig.rotation.y = lerp_angle(fig.rotation.y, _yaw(d), minf(delta * 7.0, 1.0))
	fig.set_walk(clampf(v * 0.27, 0.3, 1.0))
	return v * delta


func _stand(delta: float, face := Vector2.INF) -> void:
	fig.set_walk(0.0)
	var to := (_flat_hero() if face == Vector2.INF else face) - at
	if to.length() > 0.2:
		fig.rotation.y = lerp_angle(fig.rotation.y, _yaw(to), minf(delta * 7.0, 1.0))


func step(delta: float) -> void:
	t += delta
	var h := _hero()
	var d := Vector2(h.x - _last.x, h.z - _last.z).length()
	speed = lerpf(speed, d / delta if delta > 0.0 and d < 3.0 else 0.0, 0.3)
	_last = h
	var far := _flat_hero().distance_to(at)
	if not _told and far < 20.0:
		_told = true
		if not done():
			_say(SAID[site][2])
	if carry != null:
		carry.position = h + Vector3(0, 2.2, 0)
		carry.rotation = Vector3(0, ow.hero_yaw, 0)
	if busy:
		call("_%s_step" % site, delta, far)
	elif _stay > 0.0 or far < 3.4:
		_stay -= delta
		_stand(delta)
	else:
		_walk(delta, float(man.WHO[site][1]))
	ent.pos = fig.position
	match site:
		"slow":
			var on: Array = man.along(site, clampf(s + way * 1.7, 0.0, man.length(site)))
			thing.position = _ground(on[0])
			thing.rotation.y = fig.rotation.y
			thing.rotation.z = 0.05 * sin(t * 5.0)
			_line(goal, fig.position + Vector3(0, 0.85, 0), thing.position + Vector3(0, 0.3, 0))
		"stack":
			thing.rotation.z = 0.05 * sin(t * 2.1)
		"lost":
			thing.rotation.z = 0.5 * sin(t * 0.9)


## A thin rod from `a` to `b`.
func _line(rod: Node3D, a: Vector3, b: Vector3) -> void:
	var y := b - a
	if y.length() < 0.1:
		return
	var x := y.cross(Vector3.RIGHT if absf(y.normalized().x) < 0.9 else Vector3.BACK).normalized()
	rod.transform = Transform3D(Basis(x, y, x.cross(y).normalized()), (a + b) * 0.5)


# ---------------------------------------------------------------- what is done for them

func use() -> void:
	fig.play(&"taunt")
	if done():
		_say(SAID[site][5 + _n % 2])
		_n += 1
		return
	if busy:
		if site == "lost":
			_point()
		else:
			_say({"stack": "'Pick it up as it goes by,' says the stack, 'and hand it back up.'", "slow": "'Shh,' says Mrs Ackroyd. 'He's concentrating.'", "hat": "'Wait for it to sit,' says Miss Garside.",
				"post": "'GO!' says Len.", "night": "'What was that?' says Ossie. It was you."}[site])
		return
	busy = true
	n = 0
	clock = 0.0
	came = 0.0
	hops = 0
	_warned = false
	_say(SAID[site][4])
	match site:
		"lost":
			_ask()
		"hat":
			var h: Node3D = thing.get_child(0)
			loose = Node3D.new()
			add_child(loose)
			h.reparent(loose, false)
			h.position = Vector3.ZERO
			_up_at = at
			_hop()
		"post":
			way = 1.0 if s < man.length(site) * 0.5 else -1.0  # the longer way
			goal = Node3D.new()
			add_child(goal)
			goal.position = _ground(_far_end())
			_cyl(Vector3(1.9, 0, 0), 0.06, 2.6, WOOD, goal, -1.0, 6)
			_bx(Vector3(1.9, 1.7, 0.45), Vector3(0.04, 0.8, 0.9), Toff.RED, goal)
			_cyl(Vector3(0, 0.02, 0), 2.2, 0.03, GLOW, goal, -1.0, 16)


func _far_end() -> Vector2:
	return man.along(site, man.length(site) if way > 0.0 else 0.0)[0]


## It went wrong: it may be tried again at once.
func _lose(words: String) -> void:
	_say(words)
	_over()


func _over() -> void:
	busy = false
	_stay = 2.5
	if carry != null:
		if site == "hat":
			carry.queue_free()
		elif site == "stack":
			_back_on(carry)
		carry = null
	if loose != null:
		if site == "stack":
			_back_on(loose)
		else:
			loose.queue_free()
		loose = null
	if site == "hat" and thing.get_child_count() == 0:
		_hat(thing).position = Vector3(0, 1.62, 0)
	if site == "post" and goal != null:
		goal.queue_free()
		goal = null
	if site == "night":
		goal.visible = done()
	ent.verb = _verb()


func _win() -> void:
	var row: Array = man.WHO[site]
	man.book()[site] = 1
	_pay(row[2], row[3], 300)
	Sfx.ui("quest")
	_say(WON[site])
	_say("(+%d garlic.)" % int(row[2]))
	_over()
	if man.WHO.keys().all(func(id: String) -> bool: return int(man.book().get(id, 0)) > 0) and not man.book().has("paid"):
		man.book()["paid"] = 1
		_pay(man.ALL)
		_say("Six people on six roads are all saying the same thing about you. It's 'Who?', but they say it nicely. (+%d garlic.)" % man.ALL)
	Run.save()


# -- the parcels

func _back_on(b: Node3D) -> void:
	b.reparent(thing, false)
	b.position = Vector3(0, 0.83 + 0.31 * (thing.get_child_count() - 2), 0.42)
	b.rotation = Vector3.ZERO


func _stack_step(delta: float, far: float) -> void:
	if loose != null:  # lying in the road, or still on its way down
		loose.position.y = move_toward(loose.position.y, Land.walk_height(loose.position.x, loose.position.z), delta * 6.0)
		if _flat_hero().distance_to(Vector2(loose.position.x, loose.position.z)) < 1.3:
			carry = loose
			loose = null
			Sfx.ui("pickup")
	if carry != null and far < 2.0:
		_back_on(carry)
		carry = null
		came = 0.0
		n += 1
		Sfx.ui("block", -10.0)
		if n == PARCELS:
			_win()
			return
		_say("'%s,' says the stack. 'You're a natural.'" % ["Ta", "Ooh, that's the heavy one"][n - 1])
	came += _walk(delta, 1.9)
	if (loose != null or carry != null) and came > LEFT:
		_lose("Stan stops. 'I feel LIGHT,' he says. He goes back for it himself. 'Closer, next time.'")
	elif loose == null and carry == null and came > EVERY:
		came = 0.0
		loose = thing.get_child(thing.get_child_count() - 1)
		loose.reparent(self)
		loose.rotation = Vector3(0, t, 0)
		Sfx.ui("land", -12.0)


# -- the tortoise

func _slow_step(delta: float, far: float) -> void:
	_walk(delta, 0.75)
	clock += delta
	var d: Vector2 = man.along(site, s)[1] * way
	if (_flat_hero() - at).dot(d) > 1.9 and clock > 2.5:  # (it lets a hero who asked from in front get behind)
		_lose("You are in FRONT. The tortoise has seen. It goes flat out for two feet, and has to have a sit down.")
	elif far > 6.5:
		_lose("'Dropped back,' says Mrs Ackroyd. 'They do. It's the pace.'")
	elif clock > PACES:
		_win()


# -- the map

func _ask() -> void:
	to_end = randf() < 0.5
	_say("'%s %s?'" % ["Now, which way's" if n == 0 else "And", "Howarth" if to_end else "Toffley"])
	ent.verb = "LOOK"
	ent.label = "Which way is %s?" % ("Howarth" if to_end else "Toffley")


func _point() -> void:
	var d: Vector2 = man.along(site, s)[1] * (1.0 if to_end else -1.0)
	var look := Vector2(-sin(ow.hero_yaw), -cos(ow.hero_yaw))
	_land = at + look * 9.0
	if look.dot(d) > 0.6:
		n += 1
		Sfx.ui("coin", -8.0)
		if n == ASKS:
			ent.label = SAID[site][0]
			_win()
			return
		_say("'It IS that way,' says Mr Pell, having leaned over and looked.")
		_ask()
	else:
		ent.label = SAID[site][0]
		_lose("He goes that way a bit. He comes back. 'No,' says Mr Pell. 'There's a cow. She was quite clear about it.'")


func _lost_step(delta: float, far: float) -> void:
	_stand(delta)
	if far > 24.0:
		ent.label = SAID[site][0]
		_lose("Mr Pell has asked a gatepost instead.")


# -- the hat

## Off again: away from whoever is nearest, over ground that a hero can get to.
func _hop() -> void:
	clock = 0.0
	hops += 1
	var away := (_up_at - _flat_hero()).normalized()
	if away == Vector2.ZERO:
		away = Vector2(1, 0)
	_land = _up_at
	for k in [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0, PI]:
		var p: Vector2 = _up_at + away.rotated(k) * 5.5
		if not Land.is_water(p.x, p.y) and ow.mover.is_free(Vector3(p.x, 0, p.y)) and p.distance_to(at) < 32.0:
			_land = p
			break
	Sfx.ui("whoosh", -14.0)


func _hat_step(delta: float, far: float) -> void:
	_stand(delta, Vector2(loose.position.x, loose.position.z) if loose != null else Vector2.INF)
	if carry != null:
		if far < 2.3:
			_win()
		return
	clock += delta
	var f := minf(clock / 0.9, 1.0)
	var p := _up_at.lerp(_land, f)
	loose.position = _ground(p) + Vector3(0, 0.1 + 2.4 * sin(PI * f), 0)
	loose.rotation = Vector3(0.5 * sin(PI * f), t * 3.0 * (1.0 - f), 0)
	if clock > 1.0 and _flat_hero().distance_to(p) < 1.35:
		carry = loose
		loose = null
		Sfx.ui("pickup")
		_say("You have it. It pulls.")
	elif clock > (2.1 if hops < HOPS else 5.5):
		_up_at = _land
		if hops >= HOPS:
			hops = 0
		_hop()
	if far > 45.0:
		_lose("The hat has gone back to her by itself. 'Now it's sulking,' says Miss Garside.")


# -- the post

func _post_step(delta: float, _far: float) -> void:
	clock += delta
	if _flat_hero().distance_to(_far_end()) < 3.0:
		_win()
		return
	if clock < 0.5:
		_stand(delta, _far_end())
		return
	var was := way
	_walk(delta, LEN)
	if way != was:
		way = was
		_lose("Len is there first. 'Letter for you!' he says. It says SECOND. He has a bag of them.")


# -- the night watchman

func _night_step(delta: float, far: float) -> void:
	goal.visible = far < BRAVE
	if speed > 7.5 and far < 14.0:
		_lose("You ran. Ossie ran too, the other way, on the spot. 'What WAS it?' he says, when he can. 'No. Don't say.'")
	elif far < BRAVE:
		clock = 0.0
		_warned = false
		came += _walk(delta, 1.9)
		if came > ROUND:
			_win()
	else:
		clock += delta
		_stand(delta)
		if not _warned:
			_warned = true
			_say("'Hello?' says Ossie. His lantern has gone out again. 'HELLO?'")
		if clock > 7.0:
			_lose("Ossie has sat down in the road and is being a stone. He's quite good at it.")

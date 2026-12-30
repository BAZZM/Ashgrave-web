extends Node3D

## The King of Nowt (docs/NINJA_CRUISER.md, "The king and the tide"): a small monarch on a driftwood throne at the quay's edge who
## tells the sea to go back. In his quest the waves come in three lanes: stand in a wave's way and press as it gets to you, and
## it goes home. Seven must; three that reach the throne make the royal feet wet and it begins again. The seventh leaves a ball
## of wool, whose thread sea_wool.gd draws.

const Parts := preload("res://sea/sea_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const THRONE := Vector2(637.4, 259.2)
const LANES := [256.2, 259.2, 262.2]
const LINE := 643.0            # where one stands to meet them
const FROM := 671.0            # and where they come from
const ORDER := [1, 0, 2, 1, 2, 0, 1, 2, 0, 1, 0, 2]
const NEED := 7
const WET := 3
const NEARS := 4.4             # how close a wave must be to hear you
const WOOL := Vector3(641.6, 1.2, 257.6)
const SENT := ["The first one goes back. It looks round, to see who said that.", "\"BACK,\" says the king, a moment after you. It counts.", "Back it goes. The crab makes a mark on the wall.", "That one argued. That one lost.",
	"\"They are LEARNING,\" says the king.", "Six. The sea is pretending it was going that way anyway."]
const SOAKED := ["Splash. The king lifts one foot and says nothing at all.", "Splash. Both feet. \"I MEANT that one,\" says the king.", "The royal feet are wet, and wet feet cannot rule. From the top."]

var sea: Node3D
var waves: Array = []
var turned := 0
var wet := 0
var sent := 0
var again := 0
var solids: Array = []
var _king: Node3D
var _ent: Dictionary = {}
var _next := 1.5
var _cool := 0.0
var _said := 0.0
var _hop := 0.0
var _t := 0.0
var _marks: Array = []
var _ball: Node3D
var _on := false


func _ready() -> void:
	Parts.put(self, "throne", Vector3(THRONE.x, 1.2, THRONE.y), 0.025)
	var e: Dictionary = sea._stand("nowt", Vector2(640.4, 259.2), -PI * 0.5)
	_king = e.node
	_king.position = Vector3(THRONE.x + 0.1, 2.12, THRONE.y)
	_king.scale = Vector3.ONE * 0.98
	var hat := Parts.put(_king, "king_crown", Vector3(0, 1.66, 0), 0.008)
	hat.rotation.z = 0.1
	var crab := Parts.put(self, "crab", Vector3(639.6, 1.2, 261.6), 0.012)
	crab.rotation.y = -1.2
	var c: Dictionary = sea._spot("sea_crab", Vector2(639.6, 261.9), "LOOK", func() -> void:
		Run.captions.append(["The Lord Privy Crab. He holds the umbrella, the seal, and a grudge.", "The crab bows. It may have been a threat.", "He has a list of every wave that ever obeyed. It is a short list, in crab."][randi() % 3]))
	c.label = "Lord Privy Crab"
	solids = [Solids.box(THRONE.x, THRONE.y, 0.0, 2.2, 2.4, -INF, 4.6)]
	_ent = {"id": "sea_tide", "type": "spot", "pos": Vector3.ZERO, "label": "The sea", "height": 1.4, "verb": "BACK!", "use": back, "node": null}
	for z: float in LANES:
		var m := MeshInstance3D.new()
		m.mesh = Kit.mesh("ripple")
		m.material_override = Kit.mat("sea_lane", Color("#D23A2A"), 0.4, 0.8)
		m.position = Vector3(LINE, 1.24, z)
		m.scale = Vector3(1.5, 1, 1.5)
		m.visible = false
		add_child(m)
		_marks.append(m)
	_ball = Parts.put(self, "ball", WOOL, 0.02)
	_ball.material_override = Parts.dyed("#D23A2A")
	_ball.scale = Vector3.ONE * 0.8
	_ball.visible = false


func tick(dt: float) -> void:
	_t += dt
	_cool -= dt
	_said -= dt
	_hop = maxf(0.0, _hop - dt)
	_king.position.y = 2.12 + 0.25 * absf(sin(_hop * 9.0)) * minf(1.0, _hop * 2.0)
	var at: int = sea.stage("sea_tide")
	_ball.visible = at >= 1
	var hero: Vector3 = sea.ow.hero_pos
	var on: bool = at == 0 and Vector2(hero.x - LINE, hero.z - THRONE.y).length() < 15.0
	if on != _on:
		_on = on
		if on:
			sea.ents.append(_ent)
			Run.captions.append("Stand on a ring, in the wave's way. Press as it reaches you: BACK!")
		else:
			_off()
		sea._relist()
	if on:
		_ent.pos = Vector3(hero.x + 0.2, hero.y, hero.z) if hero.x > 640.8 else Vector3(LINE, 1.2, hero.z)
		if sea.ow.hud.screen == "":
			_send(dt)
		sea.ow.set_meta("race_lines", ["THE KING OF NOWT", "Waves sent back: %d of %d" % [turned, NEED], "Royal feet: %s" % ["dry", "damp", "wet"][mini(wet, 2)]])
	_roll(dt)


func _off() -> void:
	sea.ents.erase(_ent)
	if sea._hung != null:
		sea._hung.ents.erase(_ent)
	sea.ow.remove_meta("race_lines")
	for w: Dictionary in waves:
		w.back = true
	turned = 0
	wet = 0
	sent = 0
	_next = 1.5


func _send(dt: float) -> void:
	_next -= dt
	var coming := waves.filter(func(w: Dictionary) -> bool: return not w.back and not w.over).size()
	if _next > 0.0 or turned + coming >= NEED or coming >= (1 if turned < 3 else 2) or turned == NEED - 1 and coming > 0:
		return
	var last := turned == NEED - 1
	var lane: int = 1 if last else ORDER[sent % ORDER.size()]
	sent += 1
	_next = 2.1 - 0.13 * turned
	var n := Parts.put(self, "wave", Vector3(FROM, -0.55, LANES[lane]), 0.03)
	n.scale = Vector3.ONE * (1.55 if last else 0.95)
	waves.append({"n": n, "lane": lane, "v": 8.0 if last else 7.4 + 0.75 * turned, "back": false, "over": false, "t": 0.0, "last": last, "big": n.scale.x})
	if last:
		var b := Parts.put(n, "ball", Vector3(-0.3, 1.75, 0), 0.02)
		b.material_override = Parts.dyed("#D23A2A")
		b.scale = Vector3.ONE * 0.52
		b.name = "Wool"
		Sfx.ui("bell")
		Run.captions.append("Here comes a big one. There is something red on top of it.")


func _roll(dt: float) -> void:
	for m: Node3D in _marks:
		m.visible = _on
		m.scale = Vector3(1.2, 1, 1.2)
	for i in range(waves.size() - 1, -1, -1):
		var w: Dictionary = waves[i]
		var n: Node3D = w.n
		w.t += dt
		if w.back:
			n.position.x += dt * minf(15.0, 4.0 + w.t * 14.0)
			n.scale = n.scale.lerp(Vector3(-0.8, 0.45, 1.0) * w.big, clampf(dt * 3.0, 0.0, 1.0)) if n.scale.x < 0.0 else Vector3(-0.3, 1.1, 1.0) * w.big
		elif w.over:  # up the throne's step and down again
			n.scale.y = maxf(0.02, n.scale.y - dt * 3.0 * w.big)
			n.position.x -= dt * 2.5
		else:
			n.position.x -= dt * float(w.v)
			n.rotation.z = 0.05 * sin(w.t * 6.0)
			var gap: float = n.position.x - LINE
			_marks[w.lane].scale = Vector3(1, 1, 1) * lerpf(2.6, 1.2, clampf(gap / 24.0, 0.0, 1.0))
			if n.position.x < THRONE.x + 2.6:
				_soak(w)
		n.position.y = lerpf(1.12, -0.35, smoothstep(644.5, 648.5, n.position.x)) + (0.08 * sin(w.t * 5.0) if not w.over else 0.0)
		if n.position.x > FROM or w.over and n.scale.y <= 0.05:
			n.queue_free()
			waves.remove_at(i)


## The hero's hand up: a wave that is near enough, in the lane they stand in, goes home.
func back() -> void:
	if _cool > 0.0 or not _on:
		return
	_cool = 0.5
	var hero: Vector3 = sea.ow.hero_pos
	sea.ow.hero_yaw = -PI * 0.5
	sea.ow.hero.play(&"slash", 3, 0.5)
	Sfx.ui("whoosh", -4.0)
	var best: Dictionary = {}
	var far := false
	for w: Dictionary in waves:
		if w.back or w.over or absf(LANES[w.lane] - hero.z) > (2.4 if w.last else 1.7):
			continue
		var gap: float = w.n.position.x - hero.x
		if gap > -0.9 and gap < NEARS * (1.25 if w.last else 1.0):
			best = w
		elif gap >= NEARS:
			far = true
	if best.is_empty():
		if _said <= 0.0:
			_said = 2.5
			Run.captions.append("Too soon. It cannot hear you from there." if far else "You tell some air to go back. The air goes.")
		return
	best.back = true
	best.t = 0.0
	turned += 1
	_hop = 0.7
	Sfx.ui("tide")
	print("SEA wave back=%d" % turned)
	if turned < NEED:
		Run.captions.append("%s  (%d of %d)" % [SENT[turned - 1], turned, NEED])
		return
	var b: Node3D = best.n.get_node_or_null("Wool")
	if b != null:
		b.queue_free()
	Sfx.ui("quest")
	for w: Dictionary in waves:
		w.back = true
	sea.passed("tide")


func _soak(w: Dictionary) -> void:
	w.over = true
	wet += 1
	_hop = 1.0
	Sfx.ui("splash_sea", -3.0)
	Run.captions.append(SOAKED[mini(wet, WET) - 1])
	if wet >= WET:
		again += 1
		wet = 0
		turned = 0
		sent = 0
		_next = 3.0
		for o: Dictionary in waves:
			o.back = o.back or not o.over
		print("SEA soaked again=%d" % again)


func leave() -> void:
	if _on:
		sea.ow.remove_meta("race_lines")

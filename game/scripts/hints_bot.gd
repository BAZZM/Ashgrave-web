extends RefCounted
## ---- One-time hints test (tools/check.js scenario `hints`): `--autoplay=gather --hints-test`. Puts the hero where each hint of
## overworld_hints.gd is of use, sees it come, does the thing (through the clan's own code and the real movement) and sees it
## go for good. The raid's three are asked with raid.gd's rules held at each phase. Prints "HINT <name> ok=" and "HINT done".

const Clan := preload("res://scripts/clan.gd")

var bots
var ow
var hints


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("HINT %s ok=%s %s" % [name, ok, kv])


func _now() -> String:
	return "" if hints.on.is_empty() else hints.on[0]


## `secs` of the hints' own time, with nothing else on screen.
func _wait(secs: float) -> void:
	var t := 0.0
	while t < secs:
		Run.captions.clear()
		ow.hud._caption = ""
		hints.tick(0.25)
		t += 0.25


func _put(p: Vector3) -> void:
	bots._ar_put(p)
	await bots._ar_ready(p)
	bots._ar_step(1.0 / 60.0, Vector2.ZERO, true)


## The hint comes, `act` is done, and it is gone and kept as done.
func _case(id: String, act: Callable, secs := 1.0) -> void:
	_wait(hints.REST + 1.0)
	var came := _now()
	act.call()
	_wait(secs)
	_say(id, came == id and _now() != id and int(Run.data.hints.get(id, 0)) == hints.DONE, "came=%s kept=%s now=%s" % [came, Run.data.hints.get(id, 0), _now()])


func run() -> void:
	Engine.time_scale = 1.0
	Run.data.clan = {}
	Run.data.builds = []
	Run.data.hints = {}
	Run.data.mats = {}
	hints = (load("res://scripts/overworld_hints.gd") as GDScript).new(ow)
	await _put(Vector3(70, 0, 30))
	_wait(8.0)
	_say("quiet", _now() == "", "now=%s" % _now())  # an empty bag: nothing to say
	Run.data.mats = {"oak_log": 200, "copper_ore": 40}
	_wait(1.0)
	var c: RefCounted = ow.clans()
	# Passed over, it rests, comes once more and then stays away.
	var first := _now()
	_wait(hints.STAY + 1.0)
	var rested := _now()
	_wait(hints.STAY + 1.0)
	var again := _now()
	_wait(hints.STAY * 2.0 + 4.0)
	_say("ignored", first == "clan" and rested == "" and again == "clan" and _now() == "", "%s,%s,%s,%s" % [first, rested, again, _now()])
	# Put aside with N; and the switch.
	Run.data.hints = {}
	hints._rest = 0.0
	_wait(1.0)
	var key := InputEventKey.new()
	key.keycode = KEY_N
	key.pressed = true
	first = _now()
	var used: bool = hints.input(key)
	_wait(hints.STAY + 1.0)
	_say("aside", first == "clan" and used and _now() == "" and not hints.input(key), "first=%s now=%s" % [first, _now()])
	hints.flip()
	Run.data.hints = {}
	_wait(hints.STAY)
	first = _now()
	hints.flip()
	_wait(1.0)
	_say("switch", first == "" and _now() == "clan" and not hints.off(), "off=%s on=%s" % [first, _now()])
	hints._rest = 0.0
	# Beside the town, where nobody may claim: the free square it points to can be claimed.
	await _put(Vector3(50, 0, 30))
	c.start("Low Moon", "fox", "pine")
	var no: String = c.why
	_wait(25.0)
	var q: Array = hints.free.duplicate()
	if not q.is_empty():
		await _put(Vector3((q[0] + 0.5) * Clan.SQUARE, 0, (q[1] + 0.5) * Clan.SQUARE))
		c.tick()
	var why: String = c.why
	c.plant()
	hints._rest = 0.0
	_wait(0.5)
	_say("clan", no != "" and why == "" and c.has() and hints.free.is_empty() and _now() != "clan", "no='%s' free=%s why='%s'" % [no, q, why])
	_case("vault", func() -> void: c.move("oak_log", 150, true))
	_case("raise", func() -> void: c.raise_all())
	_case("hammer", func() -> void: pass, 14.0)
	_case("build", func() -> void: ow.builder().active = true)
	ow.build.active = false
	# The Delf: up on the first ledge, a second jump, and down on a foe.
	await _put(Vector3(Land.DELF.x - 32, 0, Land.DELF.y + 11.5))
	_case("climb", func() -> void: _ledge(Vector2(-10, 8), 2.9))
	_case("drop", func() -> void:
		ow.mover._on = false
		ow.hero_pos.y = Land.DELF_Y)
	_ledge(Vector2(-10, 8), 2.9)
	_case("twice", func() -> void: ow.mover.air_jump_count += 1)
	# A barrel at hand and a foe not far.
	if ow.play != null:
		await _put(Vector3(Land.DELF.x - 16, 0, Land.DELF.y + 19.0))
		ow.play.parts.loose._near()
		_case("bowl", func() -> void: ow.play.parts.loose.bowled += 1)
	# A raid, held at each phase.
	var home: Array = c.state().claims[0]
	await _put(Vector3((home[0] - 1.5) * Clan.SQUARE, 0, (home[1] + 0.5) * Clan.SQUARE))
	ow.raid = (load("res://scripts/raid.gd") as GDScript).new(ow)
	ow.raid.calls = false
	ow.raid.begin(7)
	ow.raid.rules.phase = "march"
	_wait(1.0)
	var came := _now()
	ow.hero_pos = Vector3((home[0] + 0.5) * Clan.SQUARE, 0, (home[1] + 0.5) * Clan.SQUARE)
	_wait(5.0)
	_say("horn", came == "horn" and int(Run.data.hints.get("horn", 0)) == hints.DONE, "came=%s now=%s" % [came, _now()])
	ow.raid.rules.gun.on = true
	ow.raid.rules.phase = "siege"
	_wait(1.0)
	came = _now()
	ow.raid.rules.rep.spiked = true
	_wait(1.0)
	_say("spike", came == "spike" and int(Run.data.hints.get("spike", 0)) == hints.DONE, "came=%s now=%s" % [came, _now()])
	ow.raid.rules.phase = "storm"
	_wait(1.0)
	_say("storm", _now() == "storm", "now=%s" % _now())
	ow.raid._clear()
	ow.raid.report = {}
	c.strike(Vector3(home[0] * Clan.SQUARE + 2.0, ow.walk_y(home[0] * Clan.SQUARE + 2.0, home[1] * Clan.SQUARE) + 1.0, home[1] * Clan.SQUARE), 60)
	_case("mend", func() -> void: c.mend_all())
	print("HINT done")


func _ledge(p: Vector2, top: float) -> void:
	ow.hero_pos = Vector3(Land.DELF.x + p.x, Land.DELF_Y + top, Land.DELF.y + p.y)
	ow.mover._on = true
	ow.mover._feet = Land.DELF_Y + top

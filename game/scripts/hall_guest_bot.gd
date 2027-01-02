extends RefCounted
## The hall robot's way with an uninvited guest (`--hall-guest=`; dungeon_bot.gd loads this only when it is asked): `fight` talks
## to it and fights (`again`: as if it had been beaten once before), `refuse` hears it out and goes on, `only` stands by it at once, fights it once and ends there, for
## measuring. It plays each rule as the robot's player would: one answer in so many is given by habit instead (SLIP).
## Prints HALL GUESTFIGHT won=<0|1> t= hp=<share left> taken=<share> parries= blocks= dodges= hits= breaks=

const SLIP := {"perfect": 0.0, "good": 0.12, "average": 0.3, "new": 0.55}

var bot
var mode := ""
var _shown := false
var _ask_was := ""
var _by_rule := true
var _was := -1
var _stats := {}


func _init(robot, how: String) -> void:
	bot = robot
	mode = how
	if mode == "again" and not (Run.halls().get("guests") is Dictionary):
		Run.halls()["guests"] = {bot.dg.id: 1}
	bot.dg.event.connect(_on_event)


func _on_event(event_name: String, args: Dictionary) -> void:
	if event_name in ["duel_won", "duel_lost"] and args.foes == ["guest"]:
		print("HALL GUESTFIGHT won=%d %s" % [int(event_name == "duel_won"), _stats.get("line", "")])
		if mode == "only":
			print("HALL DONE guest")
			bot._ended = true
			bot.dg.get_tree().quit.call_deferred()


## `only`: to its side, and nobody else in the room.
func step() -> void:
	if mode != "only" or _shown or not bot.dg.pieces.has("guest"):
		return
	_shown = true
	var g: Node3D = bot.dg.pieces.guest
	for e: Dictionary in bot.dg.ents.duplicate():
		if e.type == "foe" and e.room == g.room:
			bot.dg._remove(e)
	bot.dg.place_hero(bot.dg.plan.free_near(Vector2(g.position.x, g.position.z + 1.3), g.position.y))
	bot.dg._enter_room(g.room)


func wants(g: Node3D) -> bool:
	if g._busy():
		return false
	match mode:
		"refuse":
			return g._state == "new"
		"fight", "again", "only":
			return g._state != "won" or not g._queue.is_empty()
	return false


func _slips() -> bool:
	return randf() < float(SLIP.get(bot._who, 0.0))


func fight(d) -> void:
	if d.law == null or d.law._guest == null or d.bots == null:
		return
	_stats.line = "t=%.0f hp=%.2f taken=%.2f parries=%d blocks=%d dodges=%d hits=%d breaks=%d" % [d.stats.time, d.p_hp / d.player_max_hp, d.stats.dmg_taken / d.player_max_hp,
		d.stats.parries, d.stats.blocks, d.stats.dodges, d.stats.hits_taken, d.stats.execs]
	var g = d.law._guest
	var open: bool = d.e_state in [Duel.EState.OPEN, Duel.EState.FINISHER] and d.lock < 0.0 and d.p_state == Duel.PState.READY
	match g.rule:
		"viva":
			if g.ask != _ask_was:
				_ask_was = g.ask
				d.bots._habit = "" if g.ask == "" or _slips() else {"block": "block", "dodge": "dodge"}.get(g.ask, "")
		"written":
			d.bots._pace = 999.0
			if open:
				var letter: String = g.order()[g.at]
				if _slips():
					letter = ["L", "R", "U"][randi() % 3]
				d.input_swipe({"L": Vector2(-1, 0.1), "R": Vector2(1, 0.1), "U": Vector2(0.1, -1)}[letter])
		"quicken":
			d.bots._pace = 999.0
			var n := int(d.stats.time / 0.3)
			if n != _was:
				_was = n
				_by_rule = not _slips()
			if open and (d.law.on_beat() or not _by_rule or d.e_state == Duel.EState.FINISHER):
				d.input_swipe(Vector2(1 if d.hit_combo % 2 == 1 else -1, 0.2))
		"simmer":
			if d.blocking and g.held > 0.0 and d._bot == "idle":
				if g.held >= (1.15 if _by_rule else 2.1) or d.shield < d.shield_max * 0.2:
					d.input_block(false)
					d._bot = bot._who if bot._who == "perfect" else "dungeon"
			elif d.e_state == Duel.EState.IDLE and not d.blocking and d.shield > d.shield_max * 0.6 and d.p_state == Duel.PState.READY:
				_by_rule = not _slips()
				d._bot = "idle"
				d.input_block(true)

extends Node
## A strong foe that notices a habit and answers it (docs/FOE_READS.md). duel.gd makes one as the duel's `law` for a foe alone
## whose row has `reads` (foes.json), when no other law is at work: it answers the same calls as boss_acts.gd.
## Two answers running of one way (three, later on), and its next blow is the one that way does not serve; two openings begun
## with the same cut, and it guards that side until another is used. Either is said before it comes, and getting past it pays.

const TIMES := 3
const QUICK := 2  # the first time in a fight, and of openings begun alike (a fight is four to seven blows)
const MORE := 0.7  # seconds the opening lasts longer for the right answer
const POSTURE := 0.12  # ...and the share of a full bar that goes with it, and with a cut round its guard
const TURNED := 0.4  # of a cut into the guarded side
const SHORTER := 0.3  # ...and the seconds it takes off the opening
const ROUND := 1.5  # of the first cut round it
const PAUSE := 0.9  # the least time between the word and the wind-up
const SIDES := {"L": "GUARDS LEFT", "R": "GUARDS RIGHT", "U": "GUARDS HIGH", "D": "GUARDS LOW"}
const WORDS := {"parry": "WILL FEINT", "dodge": "FOLLOWS A DODGE", "block": "GOES HEAVY"}

var d: Duel
## The way of the last answers (parry, dodge, block) and how many running.
var way := ""
var run := 0
## The habit it answers next, and whether that blow is the one winding up.
var test := ""
var live := false
var _once := false
## The cut that began the last openings, how many running, and the side it guards ("" none).
var first := ""
var opens := 0
var shut := ""
var _pools: Array = []
var _cut := false  # this opening has had its first cut
var _letter := ""
var _told := false  # the cut is the arrow's own (a riposte): no habit of the hero's
var _owed := 0  # 1: posture, for a cut round its guard; 2: a longer opening too, for the right answer
var _word: Label


static func for_fight(duel: Duel) -> Node:
	if duel.def.reads.is_empty() or duel.tutorial or duel._enc.has("bout") or "--noreads" in OS.get_cmdline_user_args():
		return null
	var n: Node = (load("res://scripts/duel_reads.gd") as GDScript).new()
	n.set(&"d", duel)
	return n


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_word = Label.new()
	_word.add_theme_font_override("font", d.hud._font)
	_word.add_theme_font_size_override("font_size", 24)
	_word.add_theme_color_override("font_outline_color", Color.BLACK)
	_word.add_theme_constant_override("outline_size", 10)
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.hud.add_child(_word)
	_word.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_word.offset_top = 196.0


## Said for as long as it holds, under the name of the blow.
func _process(_delta: float) -> void:
	_word.text = WORDS[test] if test != "" else str(SIDES.get(shut, ""))
	_word.visible = not d.paused and d.result == "" and d.e_state not in [Duel.EState.INTRO, Duel.EState.FINISHER, Duel.EState.DEAD] and d.open_reason != "posture"


func has(what: String) -> bool:
	return what == "guards_" + shut


## "slip": a dodge does not get away from this blow.
func stops(what: String) -> bool:
	return what == "slip" and live and test == "dodge"


func value(what: String, v: float) -> float:
	if what != "cut" or (d.art != null and d.art.own()):
		return v
	if not _cut and not _told:
		opens = opens + 1 if _letter == first else 1
		first = _letter
	_cut = true
	if shut == "" or _told:
		return v
	var at := d.enemy.get_clash_point() + Vector3(0, 0.7, 0)
	if _letter == shut:
		d.hud.float_text("KNOWN", at, d.hud.STEEL)
		_log("turned")
		d.e_timer = maxf(d.e_timer - SHORTER, 0.05)
		return v * TURNED
	shut = ""
	opens = 0
	_owed = 1
	d.hud.float_text("ROUND THE GUARD", at, Color(1.0, 0.85, 0.3), true)
	_log("round")
	return v * ROUND


func event(what: String) -> bool:
	if what == "windup":
		if d.hud._caption == d.def.seen:  # its line makes way for the blow's guide
			d.hud._caption_age = maxf(d.hud._caption_age, 4.2)
		if not _pools.is_empty():
			_restore()
			live = true
	elif what.begins_with("swipe:"):
		_letter = what.get_slice(":", 1)
		_told = d.riposte == _letter
	elif what.begins_with("answer:"):
		_answer(what.get_slice(":", 1))
	elif what == "again":
		_restore()
		_forget()
		shut = ""
	return false


func _answer(how: String) -> void:
	if live:
		# Any answer but the one it waited for: the rest of its combo is dropped. Else that comes too, and it is soon ready again.
		var right := how not in ["hit", "crush"]
		_log("right" if right else "wrong", test)
		if right:
			_owed = 2
			d.combo.resize(1)
		way = "" if right else test
		run = 1
		test = ""
		live = false
		return
	if how == "hit":
		return
	if how == "crush":
		how = "block"
	if how == "dodge" and way != "dodge" and d.cur_attack.dir == AttackDef.Dir.THRUST:
		return  # a thrust is always dodged: no habit
	run = run + 1 if how == way else 1
	way = how


func tick(_delta: float) -> void:
	if d.e_state in [Duel.EState.INTRO, Duel.EState.FINISHER, Duel.EState.DEAD]:
		return
	if live and d.e_state != Duel.EState.WINDUP:
		_forget()  # a shot or a spell broke it
	if d.e_state == Duel.EState.OPEN:
		if d.open_reason in ["lock", "posture"]:
			return
		if _owed == 2:
			d.hud.banner("WELL READ", Color(0.72, 0.9, 0.78), 0.9)
			d.e_timer += MORE
			d.reward.open_span = d.e_timer
		if _owed > 0:
			_owed = 0
			d.posture.e_gain(d.def.break_max * POSTURE)
		return
	_cut = false
	if d.e_state != Duel.EState.IDLE:
		return
	_owed = 0
	if test != "":
		return
	if run >= (TIMES if _once else QUICK) and way in d.def.reads:
		_notice(way)
		_once = true
		test = way
		var all: Array = []  # every blow it has: this one does their mean
		for c: Array in d.def.combos:
			all += c
		var sum: float = all.reduce(func(n: float, b: AttackDef) -> float: return n + b.damage, 0.0)
		var a := AttackDef.make(d.pick([AttackDef.Dir.LEFT, AttackDef.Dir.RIGHT]), 1.2, sum / all.size(), "f" if test == "parry" else "")
		if test == "block" or (test == "parry" and d.def.ranged):  # (a caster's heavy blow is its bolt)
			a.dir = AttackDef.Dir.OVER
			a.heavy = true
			a.damage *= 1.2
		_pools = [d.def.combos, d.def.enraged_combos]
		d.def.combos = [[a] + (d.pick(d.ai.combo_pool()) as Array)]
		d.def.enraged_combos = []
	elif opens >= QUICK and shut == "" and "cut" in d.def.reads:
		_notice("cut")
		shut = first


func _notice(what: String) -> void:
	_log("notice", what)
	d.e_timer = maxf(d.e_timer, PAUSE)
	d.enemy.play(&"taunt")
	d.sfx.play("tell", -10.0, 0.0, 0.6)
	d.hud.banner("SEEN THAT", d.hud.STEEL, 1.0)
	d.hud.caption(d.def.seen)
	d.teach("reads", "IT KNOWS YOUR HABIT. ANSWER ANOTHER WAY.")


func _restore() -> void:
	if not _pools.is_empty():
		d.def.combos = _pools[0]
		d.def.enraged_combos = _pools[1]
		_pools = []


func _forget() -> void:
	test = ""
	live = false
	way = ""
	run = 0


func _log(how: String, what := "") -> void:
	if d._bot != "":
		print("READS %s %s" % [how, what])

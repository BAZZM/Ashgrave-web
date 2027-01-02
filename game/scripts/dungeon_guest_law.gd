extends Control
## The rule an uninvited guest brings to its fight (dungeon_piece_guest.gd; docs/DUNGEONS.md, "Uninvited guests"): the law `guest` of
## duel_laws.gd, which loads this for such a fight alone and passes its calls on. One rule a hall, each after what the hall teaches:
##   topple   a broken guard costs its owner a third of their health, and no execution; cuts do little. Nobody dies of the hero's own fall
##   mend     it mends fast when left in peace (with the law `regrow`)
##   spark    the dark, and a parry strikes a light for a few breaths (with the law `dark`)
##   quicken  the drum, faster for every guard of its broken (with the law `tempo`)
##   written  the hero's cuts are written out: in their order they cut deep and a whole line strains its guard, out of it they slide off
##   viva     it names the answer it wants to each blow: given, its guard suffers; another, and it recovers
##   panes    every blow answered unhurt is a pane, and each makes the hero's cuts deeper; one that lands breaks them all
##   simmer   the guard held up comes to the boil: let it go at the line and its guard suffers; too long, and the hero's own does
## And for all of them: beaten, it yields (duel.gd `_spare_foe`) and is left standing.

const Read := preload("res://scripts/duel_read.gd")

## rule: [its name on screen, what it says as the fight begins]
const RULES := {
	"topple": ["LOG RULES", "A broken guard is a ducking, for either of you. Cuts hardly count."],
	"mend": ["WELL FED", "Two breaths of peace and it mends. Give it none."],
	"spark": ["STRIKE A LIGHT", "A parry strikes a light. It does not last."],
	"quicken": ["HIS CEILING", "Cut on the beat. Each guard you break, he bangs faster."],
	"written": ["IN THIS ORDER", "Cut as it is written. Anything else is struck out."],
	"viva": ["THE VIVA", "Each blow is a question, and the answer is named. Give that one."],
	"panes": ["PANES", "Every blow you answer is a pane, and sharpens your cuts. Do not drop them."],
	"simmer": ["ON THE BOIL", "Hold your guard up, and let it go at the line."],
}
const ORDERS := ["LRU", "RRL", "ULR", "LUL"]
const ASKS := {"parry": "HE WANTS A PARRY", "block": "HE WANTS A BLOCK", "dodge": "HE WANTS A DODGE"}

var law: Node
var d: Duel
var rule := ""
## written: the line being cut and how far; viva: the answer asked for; panes: how many; simmer: seconds the guard has been up.
var line := 0
var at := 0
var ask := ""
var panes := 0
var held := 0.0
## spark: seconds of light left.
var light := 0.0
var _letter := ""
## Guard to take from the foe (or give back) at the next step: an answer is told before the duel counts its own.
var _owed := 0.0


func begin(laws: Node) -> void:
	law = laws
	d = laws.d
	rule = str(d.laws.guest.rule)
	d.def.break_max *= law.num("guest", "guard", 1.0)
	d.def.exec_share = 0.28  # an elite's is 0.6 of its health: two would end it before its rule was learnt
	d.hud.banner(RULES[rule][0], Color(0.72, 0.9, 0.78), 2.0)
	d.hud.caption(RULES[rule][1])
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true
	d.hud.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func value(what: String, v: float) -> float:
	if what != "cut":
		return v
	match rule:
		"topple":
			return v * 0.5
		"viva":
			return v * 0.7
		"panes":
			return v * (0.7 + 0.15 * panes)
		"written":
			if _letter == order()[at]:
				at += 1
				if at == order().length():
					at = 0
					line += 1
					_owed += 0.3
					d.hud.banner("AS WRITTEN", Color(1.0, 0.85, 0.3), 0.8)
				return v * 1.5
			law._no("STRUCK OUT")
			return v * 0.4
	return v


func order() -> String:
	return ORDERS[line % ORDERS.size()]


## True: the rule took it over.
func event(what: String) -> bool:
	if what == "foe_down":
		if d.e_state != Duel.EState.FINISHER:
			return false
		d._enc.spare_flag = "hall_spare_guest"
		d.hud.banner("YIELDS", Color(1.0, 0.85, 0.3), 1.2)
		d._spare_foe()
		return true
	if what.begins_with("swipe:"):
		_letter = what.get_slice(":", 1)
	elif what.begins_with("answer:"):
		_answered(what.get_slice(":", 1))
	match [rule, what]:
		["topple", "foe_break"]:
			d.e_posture = 0.0
			d.hud.banner("A DUCKING", Color(1.0, 0.85, 0.3), 0.9)
			d.sfx.play("splash" if Sfx._streams.has("splash") else "land_heavy")
			var dmg := d.def.max_hp * 0.34
			d.stats.sword_dmg += minf(dmg, d.e_hp)
			d._damage_enemy(dmg, true)
			if d.e_state == Duel.EState.FINISHER:
				d._finish()
			else:
				d.ai._open(1.4, "broken")
			return true
		["topple", "hero_break"]:
			var dmg := clampf(d.player_max_hp * 0.3, 0.0, maxf(d.p_hp - 1.0, 0.0))
			d.p_hp -= dmg
			d.stats.dmg_taken += dmg
			d.shield = d.shield_max * 0.6
			d.hud.banner("YOU ARE IN THE WATER", Color(1.0, 0.5, 0.3), 1.0)
			d.sfx.play("splash" if Sfx._streams.has("splash") else "hurt")
			return true
		["quicken", "foe_break"]:
			d.laws.tempo = (d.laws.tempo as Dictionary).merged({"beat": maxf(law.num("tempo", "beat", 1.1) * 0.86, 0.65)}, true)
		["viva", "windup"]:
			_question()
	return false


func _question() -> void:
	var a := d.cur_attack
	var can: Array = ["dodge"]
	if d.parry_need() != "":
		can.append("parry")
	if not a.heavy and not a.slam:
		can.append("block")
	ask = can[int(d.stats.parries + d.stats.blocks + d.stats.dodges + d.stats.hits_taken) * 7 % can.size()]


func _answered(how: String) -> void:
	var well := how not in ["hit", "crush"]
	match rule:
		"viva":
			if ask == "":
				return
			_owed += 0.22 if how == ask else -0.12
			d.hud.banner("CORRECT" if how == ask else "NOT THE ANSWER", Color(0.72, 0.9, 0.78) if how == ask else Color(1.0, 0.5, 0.3), 0.7)
			ask = ""
		"panes":
			if not well and panes > 0:
				d.hud.banner("DROPPED THE LOT", Color(1.0, 0.5, 0.3), 0.8)
				d.sfx.play("parry", 0.0, 0.0, 1.8)
			panes = mini(panes + 1, 6) if well else 0
		"spark":
			if how == "parry":
				light = 5.0
				d.laws.erase("dark")
				d.hud.float_text("LIGHT", d.player.get_clash_point() + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.4))


func tick(delta: float) -> void:
	queue_redraw()
	if _owed != 0.0 and d.e_state not in [Duel.EState.FINISHER, Duel.EState.DEAD]:
		if _owed > 0.0:
			d.posture.e_gain(d.def.break_max * _owed / maxf(d.break_mult, 0.1))
		else:
			d.e_posture = maxf(d.e_posture + d.def.break_max * _owed, 0.0)
		_owed = 0.0
	if light > 0.0:
		light -= delta
		if light <= 0.0:
			d.laws.dark = {}
	if rule == "simmer":
		if d.blocking and d.e_state != Duel.EState.OPEN:
			held += delta
			if held > LINE[1] + 0.35:
				law._no("BURNT")
				d.shield = maxf(d.shield - d.shield_max * 0.25 * delta, 1.0)
		elif held > 0.0:
			if held >= LINE[0] and held <= LINE[1]:
				_owed += 0.28
				d.hud.banner("DONE TO A TURN", Color(1.0, 0.85, 0.3), 0.7)
			held = 0.0


## simmer: seconds of guard between which it is done.
const LINE := [0.9, 1.5]


func _draw() -> void:
	if d == null or d.e_state in [Duel.EState.INTRO, Duel.EState.FINISHER, Duel.EState.DEAD] or d.result != "":
		return
	var c := size * Vector2(0.77, 0.3)  # beside the foe: over it are the duel's own guides
	match rule:
		"written":
			for i in order().length():
				var p := c + Vector2((i - 1) * 74.0, 0)
				var v: Vector2 = Read.DIRS[order()[i]] * 24.0
				Read.brush(self, p - v, p + v, 12.0, Color(Read.BONE, 0.3) if i < at else Read.BLOOD if i == at else Read.BONE)
		"viva":
			if ask != "" and d.e_state == Duel.EState.WINDUP:
				_word(ASKS[ask], c, 34)
		"panes":
			for i in 6:
				var r := Rect2(c.x - 117.0 + 40.0 * i, c.y - 20.0, 32.0, 40.0)
				draw_rect(r, Color(0.55, 0.9, 0.85, 0.75) if i < panes else Color(0.05, 0.05, 0.1, 0.35))
				draw_rect(r, Read.BONE, false, 2.0)
		"simmer":
			var w := 300.0
			var r := Rect2(c.x - w * 0.5, c.y, w, 18.0)
			var full: float = LINE[1] + 0.6
			draw_rect(r.grow(3.0), Color(0.05, 0.05, 0.1, 0.7))
			draw_rect(Rect2(r.position.x + w * LINE[0] / full, r.position.y, w * (LINE[1] - LINE[0]) / full, 18.0), Color(0.85, 0.64, 0.25))
			draw_rect(Rect2(r.position.x + w * minf(held / full, 1.0) - 3.0, r.position.y - 6.0, 6.0, 30.0), Read.BLOOD if held > LINE[1] else Read.BONE)


func _word(text: String, c: Vector2, px: int) -> void:
	var f: Font = load("res://scripts/brush.gd").font()
	var p := c - Vector2(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 0)
	draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 9, Color(0.02, 0.015, 0.015, 0.85))
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1.0, 0.85, 0.3))

extends RefCounted
## Answers a boss's ask for a check (tools/check.js `boss-acts`; `--acts=right` or `--acts=wrong`; `--acts=none`
## leaves every ask unanswered; `--acts=show:SECONDS` answers rightly and stops the fight for a picture when an ask is that
## old, `--acts=show:0:LEVEL` when a rule's gauge stands that high, and prints DUELSHOT act). Loaded by boss_acts.gd only with the argument.

var law: Node
var right := true
var _next := 0.0
var _n := -1
var _show := -1.0
var _gauge := -1.0


func _init(owner_law: Node, how: String) -> void:
	law = owner_law
	right = how != "wrong"
	if how.begins_with("show:"):
		_show = how.get_slice(":", 1).to_float()
		_gauge = how.get_slice(":", 2).to_float() if how.get_slice_count(":") > 2 else -1.0


func look() -> void:
	if _show < 0.0:
		return
	if (_gauge > 0.0 and law.level >= _gauge) or (_gauge < 0.0 and not law.ask.is_empty() and float(law.ask.age) >= _show):
		_show = -1.0
		law.said_at += 60000
		law.d.bots._freeze_for_shot("act")


func _cut(letter: String) -> void:
	law.d.input_swipe({"L": Vector2.LEFT, "R": Vector2.RIGHT, "U": Vector2.UP, "D": Vector2.DOWN}[letter])


func answer() -> void:
	var d: Duel = law.d
	var ask: Dictionary = law.ask
	if _n != law.asked:
		_n = law.asked
		_next = 0.5
		d.input_block(false)
	if right and law.act == "toll" and float(ask.age) > 0.5:
		d._block_wanted = true  # held each tick: the fight's own robot lets go of it
		return
	if law.act == "flash":
		d._block_wanted = right and int(ask.i) == (ask.words as Array).size() - 1
		return
	if law.act == "snore":
		var n: int = law._snoring()
		if d.p_state == Duel.PState.READY and float(ask.age) > 0.3 and ((right and n >= 0 and n != int(ask.cut)) or (not right and n < 0)):
			_cut("L")
		return
	if law.act == "pulls":
		if int(ask.beat) >= 0 and d.p_state == Duel.PState.READY and ((right and not law._resting() and not ask.pulled) or (not right and law._resting())):
			_cut("D")
		elif not right and not law._resting() and not ask.pulled and int(ask.beat) >= 0:
			ask.pulled = true  # the wrong answer to be seen is the cut on the rest
		return
	if law.act == "ballot":
		if d.p_state == Duel.PState.READY and float(ask.gap) < float(ask.span) - 0.4:
			_cut(["L", "U", "R"][int(ask.right) if right else (int(ask.right) + 1) % 3])
		return
	if law.act == "knock":
		if ask.has("still") and d.p_state == Duel.PState.READY and int(ask.got) < (ask.raps as Array).size() + (0 if right else 1):
			_cut("L" if int(ask.got) % 2 == 0 else "R")
		return
	if law.act == "lights":
		if ask.has("still") and d.p_state == Duel.PState.READY:
			_cut(["L", "U", "R"][int(ask.ends) if right else (int(ask.ends) + 1) % 3])
		return
	if law.act == "says" and int(ask.i) >= 0:
		if ask.list[int(ask.i)][0] == "kneel":
			d._block_wanted = not ask.met and ask.list[int(ask.i)][1] == right and float(ask.gap) < 1.0
			return
	if float(ask.age) < _next or d.p_state != Duel.PState.READY:
		return
	_next = float(ask.age) + 0.22
	match law.act:
		"toll":
			_cut("L")
		"bow", "grave":
			if not right:
				_cut("L")
		"bolts":
			if right:
				_cut(ask.marks[int(ask.at)])
		"breath":
			if right:
				_cut("L" if int(ask.got) % 2 == 0 else "R")
		"ledger":
			if right:
				_cut("U" if law._known != "U" else "L")
		"dance":
			d.input_dodge(-1 if (ask.marks[int(ask.at)] == "L") == right else 1)
		"says":
			var i := int(ask.i)
			if i < 0 or ask.met or (ask.list[i][1] != right):
				return
			match ask.list[i][0]:
				"rise": _cut("U")
				"bow": _cut("D")

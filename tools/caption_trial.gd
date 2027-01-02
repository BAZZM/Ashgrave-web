extends SceneTree

## Run from a disposable offline pack with this file at res://caption_trial.gd.
var failures := 0


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
		print(Run.captions)


func _initialize() -> void:
	_trial.call_deferred()


func _trial() -> void:
	Run.no_save = true
	Run.loaded = true
	Run.data = Run.defaults()
	Run._migrate()
	Run.data.tutorial_done = true
	Run.data.sound = false
	_check("Act 3 loaded", Quests.act3(true))
	var id := "a3_ledger"
	var rite := "a3_rite"
	for prior in Quests.MAIN:
		if prior == rite:
			break
		Run.data.quests[prior] = {"done": true}
	Run.data.quests[rite] = {"step": Quests.QUESTS[rite].steps.size() - 1, "count": 0, "done": false}
	var garlic := int(Run.data.gold)
	var backlog := ["Blade level 10.", "Guard level 10.", "Quest complete: test."]
	Run.captions.assign(backlog)
	var conversation := Quests.talk("elder")
	_check("hand-in pays once and keeps Maren's conversation", int(Run.data.gold) == garlic + 400 and conversation.lines.size() == 6)
	var objective := "Paid in Full: %s" % Quests.step(id).text
	_check("Paid in Full is next after hand-in", Run.captions.front() == objective)
	for n in 4:
		Run.captions.assign(backlog.slice(0, n))
		Quests._announce_step(id)
		Quests._announce_step(id)
		_check("single objective leads %d routine lines" % n, Run.captions == [objective] + backlog.slice(0, n))
	_check("what the hand-in said stays out of the notices", Run.tale.is_empty())
	var first := Quests.lines(Quests.step(id).say)
	Quests._go_on(id)
	var duel := "Paid in Full: %s" % Quests.step(id).text
	_check("new objective replaces old, speech goes to its slip", Run.captions == [duel] + backlog and Run.tale == first)
	var second := Quests.lines(Quests.step(id).say)
	Quests._go_on(id)
	_check("rapid advances preserve speech order and retire old objective", not Run.captions.has(duel) and Run.tale == first + second)
	Run.captions.assign(["Blade is now level 9.", "Guard is now level 7.", "Hunt complete.", "Blade is now level 10."])
	_check("combine a burst of levels", Run.next_caption() == "Level up   •   Blade 9   •   Guard 7")
	_check("preserve intervening milestones", Run.next_caption() == "Hunt complete." and Run.next_caption() == "Blade is now level 10.")
	Run.captions.assign(backlog)
	Quests._queue_goal("toff_x", "Side: go there.")
	Quests._queue_goal(rite, "Main: one.")
	Quests._queue_goal(id, "Main: two.")
	_check("the main story's objectives lead, then a side quest's, then notices", Run.captions == ["Main: one.", "Main: two.", "Side: go there."] + backlog)
	_check("a waiting objective hurries a notice, not one being read", Quests.hurry("Blade is now level 9.", 4.0) == 2.0 and is_equal_approx(Quests.hurry("Main: two.", 9.0), 2.4))
	Run.captions.assign(backlog)
	_check("nothing hurries when only notices wait", Quests.hurry("Blade is now level 9.", 4.0) == 4.0)
	# The story's slip, on a HUD of its own.
	var hud: Control = (load("res://scripts/world_hud.gd") as GDScript).new()
	Run.tale.assign(["First line.", "Second line.", "Third line.", "Fourth line."])
	_check("three short lines stand together", hud.told() == Run.tale.slice(0, 3))
	hud.turn_tale()
	_check("one read line leaves and the next joins", hud.told() == ["Second line.", "Third line.", "Fourth line."])
	Run.tale.assign(["x".repeat(171), "y".repeat(171), "z"])
	_check("as many lines as the slip's rows hold", hud.told().size() == 1)
	hud.free()
	Run.tale.clear()
	Run.captions.assign([])
	Run.train("slaying", 100)
	Run.train("slaying", 800)
	var perks := Run.captions.filter(func(s: String) -> bool: return s.begins_with("Kills pay "))
	_check("announce only current bonus", perks == ["Kills pay %d%% more garlic and blade xp." % (Run.skill("slaying") - 1)])
	quit(1 if failures else 0)

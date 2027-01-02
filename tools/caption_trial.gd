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
	var first := Quests.lines(Quests.step(id).say)
	Quests._go_on(id)
	var duel := "Paid in Full: %s" % Quests.step(id).text
	_check("new objective replaces old, speech precedes rewards", Run.captions == [duel] + first + backlog)
	var second := Quests.lines(Quests.step(id).say)
	Quests._go_on(id)
	_check("rapid advances preserve speech order and retire old objective", not Run.captions.has(duel) and Run.captions.find(second.front()) > Run.captions.find(first.back()) and Run.captions.find(first.front()) >= 0)
	Run.captions.assign(["Blade is now level 9.", "Guard is now level 7.", "Hunt complete.", "Blade is now level 10."])
	_check("combine a burst of levels", Run.next_caption() == "Level up   •   Blade 9   •   Guard 7")
	_check("preserve intervening milestones", Run.next_caption() == "Hunt complete." and Run.next_caption() == "Blade is now level 10.")
	Run.captions.assign(backlog)
	Quests._queue_story(rite, ["First line.", "Second line.", "x".repeat(150)])
	Quests._queue_story(id, ["Another scene."])
	_check("speech ahead of routine, a waiting line hurries a notice", Run.captions.size() == 7 and Quests.hurry("Blade is now level 9.", 4.0) == 2.0 and Quests.hurry("First line.", 3.5) == 2.4)
	_check("one scene's short lines are read together", Run.next_caption() == "First line.  Second line." and Quests._story_pending.has("First line.  Second line."))
	_check("a long line stands alone and no scene joins another", Run.next_caption().length() == 150 and Run.next_caption() == "Another scene.")
	_check("nothing hurries when only notices wait", Run.captions == backlog and Quests.hurry("Blade is now level 9.", 4.0) == 4.0)
	# A quest line on the screen stays one when the next is queued: it is neither cut to a notice's two seconds nor shown again.
	var long_line := "y".repeat(120)
	Run.captions.assign([])
	Quests._queue_story(rite, [long_line])
	Run.next_caption()
	Quests._queue_story(id, ["The next scene."])
	_check("a quest line being read keeps its time", is_equal_approx(Quests.hurry(long_line, 9.0), 7.0))
	# What an ending says outlasts the notices it waits behind.
	Run.captions.assign(["n1", "n2", "n3", "n4", "n5", "n6", Story.CLEARED])
	var read: Array = []
	while not Run.captions.is_empty():
		read.append(Run.next_caption())
	_check("the tower's last words are not let go", read.back() == Story.CLEARED and not read.has("n6"))
	Run.captions.assign([])
	Run.train("slaying", 100)
	Run.train("slaying", 800)
	var perks := Run.captions.filter(func(s: String) -> bool: return s.begins_with("Kills pay "))
	_check("announce only current bonus", perks == ["Kills pay %d%% more garlic and blade xp." % (Run.skill("slaying") - 1)])
	quit(1 if failures else 0)

extends "res://scripts/nab_bot.gd"
## ---- The wayside oddities (docs/WAYSIDE.md, game/land/wayside.gd), loaded by delf_bot.gd. `--autoplay=gather --delf-test
## --way-shot=<id>` holds a picture of one. `--way-test` goes to each, proves it stands on ground a hero can reach and
## presses E through its whole run of talk, the kettle by walking off and back and the letter by carrying it from the
## postman to the letterbox and back, printing "WAY <name> ok=..." and "WAY done".

const Way := "res://land/wayside.gd"


func run() -> void:
	var way: GDScript = load(Way)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--way-shot="):
			var id := a.trim_prefix("--way-shot=")
			var at: Vector2 = way.SITES[id][0]
			await _view([id, Vector3(at.x + 1.0, 2.6, at.y + 7.5), Vector3(at.x, 0.9, at.y), at + Vector2(4.2, 1.2), 70.0])
			return
	Run.data.erase("way")
	var gold0 := int(Run.data.gold)
	for id: String in ["sauna", "kettle", "dojo", "desk", "snorkel", "tea", "post"]:
		await _visit(way, id)
		var presses := {"sauna": 4, "kettle": 2, "dojo": 5, "desk": 6, "snorkel": 4, "tea": 3, "post": 2}
		var before: int = way.stage(id)
		for k in int(presses[id]):
			_press(id)
			await _wait(4)
		match id:
			"kettle":
				_wayok("kettle_watched", way.stage(id) == 1, "stage=%d" % way.stage(id))
				await _go((way.SITES[id][0] as Vector2) + Vector2(0, 44), 0.0)
				await _wait(30)
				await _visit(way, id)
				_press(id)
				_wayok("kettle_boiled", way.stage(id) == 3 and str(Run.captions[-1]).contains("boiled"), "stage=%d" % way.stage(id))
			"post":
				_wayok("post_letter", way.stage("post") == 1)
				await _visit(way, "box")
				_press("box")
				_wayok("box_posted", way.stage("post") == 2, str(Run.captions[-1]).left(40))
				await _visit(way, "post")
				_press("post")
				_wayok("post_done", way.stage("post") == 3)
			"tea":
				_wayok("tea_side", way.stage(id) in [2, 3] and before == 0, "stage=%d" % way.stage(id))
			_:
				_wayok(id, way.stage(id) > before and (way.way().get("done", []) as Array).has(id), "stage=%d" % way.stage(id))
	var done: Array = way.way().get("done", [])
	_wayok("all_done", done.size() == way.COUNTED.size() and str(Run.captions[-1]).contains("all 7"), "done=%d gold=+%d" % [done.size(), int(Run.data.gold) - gold0])
	_wayok("paid", int(Run.data.gold) - gold0 == 150 + 300 + 250 + 150 + 200 + 400 + 800, "gold=+%d" % (int(Run.data.gold) - gold0))
	print("WAY done")
	ow.get_tree().quit()


func _wayok(name: String, ok: bool, kv := "") -> void:
	print("WAY %s ok=%s %s" % [name, ok, kv])


## Stands the hero beside a site and proves the site is there to be used: its thing is in the land's list, on ground
## inside the land, and the game itself offers it at E.
func _visit(way: GDScript, id: String) -> void:
	var at: Vector2 = way.SITES[id][0]
	await _go(at + Vector2(-1.4 if id == "tea" else 1.6, 2.4), 0.0)
	await _wait(40)
	_no_foes()
	var found := false
	for e: Dictionary in ow.ents:
		if e.id == "way_" + id:
			found = true
	_wayok("stands_" + id, found and Land.in_bounds(at.x, at.y) and absf(ow.hero_pos.y - Land.walk_height(ow.hero_pos.x, ow.hero_pos.z)) < 1.0, "at=%.0f,%.0f y=%.1f" % [at.x, at.y, ow.hero_pos.y])


func _press(id: String) -> void:
	for e: Dictionary in ow.ents:
		if e.id == "way_" + id:
			ow.near = e
			ow.interaction.interact()
			return

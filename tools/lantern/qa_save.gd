extends SceneTree
## Loads the save in this profile with this build's run.gd and saves it again: "SAVE {before, after}".
## Used by tools/lantern/qa.js saves with this build and with an older build's scripts.

func _init() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)


func _go() -> void:
	var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	var run: GDScript = load("res://scripts/run.gd")
	run.ensure_loaded()
	var gold := int(run.data.gold)
	var worn: Dictionary = run.data.equipped.duplicate()
	run.save()
	var now: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	var lost := []
	for k in was:
		if not now.has(k):
			lost.append(k)
	print("SAVE %s" % JSON.stringify({"was": int(was.gold), "gold": gold, "now": int(now.gold), "lost": lost, "worn": worn == was.equipped and now.equipped == was.equipped,
		"bag": was.inventory.all(func(i): return now.inventory.has(i)), "kept_bad": FileAccess.file_exists("user://save.bad.json")}))
	quit()

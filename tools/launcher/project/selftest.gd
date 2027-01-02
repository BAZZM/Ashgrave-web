extends Node
## The launcher's own check, with no window (tools/launcher_test.py drives it): --selftest=<id>,<id>... gets each version
## in turn, starts it headless on a profile of its own for some frames, and prints one SELFTEST line of JSON for each.

const Player := preload("res://player.gd")


func _ready() -> void:
	var main := get_parent()
	var lib: Node = main.lib
	var player: Node = main.player
	player.engine_args = PackedStringArray(["--headless", "--audio-driver", "Dummy", "--fixed-fps", "60", "--quit-after", main._arg("--frames=", "360")])
	await lib.refresh()
	print("SELFTEST ", JSON.stringify({"versions": lib.versions.map(func(v: Dictionary) -> String: return v.id), "notice": lib.notice}))
	var from: String = main._arg("--save-from=", "")
	for id: String in main._arg("--selftest=", "").split(",", false):
		var out := {"id": id}
		if not lib.installed(id):
			lib.install(id)
			if main._arg("--stop-at=", "") != "":
				while lib.busy != "" and lib.got < int(main._arg("--stop-at=", "")):
					await lib.moved
				lib.stop()
			var e: Array = await lib.ended
			out["install"] = e[1]
			out["fetched"] = lib.got
			out["needed"] = lib.need
		if lib.installed(id):
			out["sha256"] = FileAccess.get_sha256(lib.pack_path(id))
			if from != "" and not Player.has_save(id):
				out["copied"] = Player.copy_save(from, id)
			out["play"] = player.play(lib.row(id), lib.pack_path(id), false)
			if out.play == "":
				await player.finished
				var s: Dictionary = Player.sessions(id).back()
				s.erase("from")
				out["session"] = s
				out["profile"] = Array(DirAccess.get_files_at(Player.profile(id)))
				out["report"] = main.report_text(lib.row(id), {"marks": {}, "notes": {}, "overall": "self-test"}).length()
		print("SELFTEST ", JSON.stringify(out))
	get_tree().quit()

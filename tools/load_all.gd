extends SceneTree
## Loads every script of a desktop pack once and names those that do not compile (exit 1). A desktop-only autoload can
## hide a class of the game, which no web check sees. Run it after changing what tools/desktop.py adds (docs/DESKTOP.md):
##   python3 tools/desktop.py --linux --update-url=   then, with XDG_DATA_HOME set to an empty folder,
##   <the Linux game> --headless --audio-driver Dummy --main-pack dist/desktop/BonsaiBadmen44.pck -s tools/load_all.gd -- --offline --no-update --desk-flags


func _init() -> void:
	await process_frame
	var n := 0
	var bad := 0
	var dirs := ["res://"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for s in DirAccess.get_directories_at(d):
			dirs.append(d.path_join(s))
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				var g := load(d.path_join(f)) as GDScript
				if g == null or not g.can_instantiate():
					bad += 1
					print("BAD ", d.path_join(f))
	print("SCRIPTS %d bad %d" % [n, bad])
	quit(1 if bad > 0 else 0)

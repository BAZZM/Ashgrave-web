extends Node
## Debug only, started by tools/lantern/native_look.py: the Lantern House alone, page and all, on a desktop binary with no GPU.
## --steps=a,b,c (see `_step`)  --out=DIR  --rank=N the heir's level  --tier=safe the phone's drawing. The game runs undrawn between pictures, so it needs --fixed-fps.

var h: Control
var args := {"--steps": "lobby", "--out": "/tmp", "--rank": "0", "--tier": "full"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Run.ensure_loaded()
	Run.no_save = true
	Run.data = Run.defaults()
	Run.quality_override = args["--tier"]
	Run.data.gold = 120
	Run.data.online = false
	if int(args["--rank"]) > 0:
		for sk in Craft.SKILLS:
			Run.data.skills[sk] = Craft.xp_for(int(args["--rank"]))
	h = load("res://scripts/lantern_house.gd").new()
	add_child(h)
	RenderingServer.render_loop_enabled = false
	while not h.room.people.all(_dressed):
		await get_tree().process_frame
	await _wait(1.0)
	for s: String in args["--steps"].split(","):
		await _step(s)
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args["--out"], s])
		print("SHOT %s draws %d tris %d" % [s, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _dressed(p: Node) -> bool:
	return p.find_children("*", "", true, false).any(func(c: Node) -> bool: return c.get(&"_msk") != null and c.get(&"_taken") == true)


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


## Calls and checks until it is our turn on street `to` or later.
func _play(to: int) -> void:
	while not (h.game.street >= to and (h.game.actor == 0 or h.game.street == 4)):
		if h.game.actor == 0:
			h._click("call" if h.game.to_call() else "check")
		await get_tree().process_frame


func _step(s: String) -> void:
	match s:
		"lobby": h._lobby()
		"left", "right":
			h._lobby()
			h.room.orbit = -1.1 if s == "left" else 1.1
		"deal":
			h._lobby()
			h._click("solo")
			await _wait(0.5)
			return
		"turn": await _play(0)
		"flop": await _play(1)
		"river": await _play(3)
		"allin":
			h._click("allin")
			await _wait(0.5)
			return
		"lean": h.room.lean(true)
		"back": h.room.lean(false)
		"end": await _play(4)
		"wheel":
			h._lobby()
			h._click("wheel")
			for p in [Vector2(260, 320), Vector2(83, 145), Vector2(143, 190), Vector2(143, 190)]:
				h.table._press(p)
		"spin":
			h.table._action(3)
			await _wait(1.4)
		"landed":
			while h.table.spinning:
				await get_tree().process_frame
	await _wait(1.2)

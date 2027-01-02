extends "res://scripts/nab_bot.gd"
## ---- Each region's own weather (game/land/play_weather.gd; docs/WEATHER.md), loaded by delf_bot.gd: `--autoplay=gather
## --delf-test --play=weather --live=weather`. Brings on every one by hand, runs it from its first breath to its last, looks
## for what it gives, and prints "PLAY <check> ok=..." and "PLAY done: N".
## `--play-shot=ID[,hour[,through[,turn[,x,z]]]]` photographs one in a region that has it; several, with ; between, one after
## another, each saved as ID.png in the folder of `--album=DIR`; then "PLAY done".

## id -> [where, turn in degrees (0 looks north)]
const SPOTS := {
	"rain": [Vector2(80, 108), 300.0], "petals": [Vector2(70, 150), 20.0], "fox": [Vector2(-120, 20), 20.0], "mist": [Vector2(-90, 130), 30.0],
	"devils": [Vector2(150, -30), 30.0], "charms": [Vector2(140, -165), 20.0], "embers": [Vector2(30, -160), 20.0], "aurora": [Vector2(34, -150), 0.0],
	"bells": [Vector2(340, 150), 30.0], "pages": [Vector2(300, 300), 30.0], "snow": [Vector2(560, 300), 30.0], "hail": [Vector2(420, -170), 20.0],
}

var n := 0
var w: RefCounted


func _ok(name: String, good: bool, kv := "") -> void:
	n += 1
	print("PLAY %s ok=%s %s" % [name, good, kv])


func run() -> void:
	Engine.time_scale = 1.0
	while ow.play == null:
		await bots._ar_frame()
	w = ow.play.parts.weather
	print("WEATHER here")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-shot="):
			for one in a.trim_prefix("--play-shot=").split(";"):
				await _picture(one.split(","))
			print("PLAY done: 0")
			ow.get_tree().quit()
			return
	_clock_checks()
	for id: String in SPOTS:
		if not Run.args_ask(["--play-only="]) or "--play-only=" + id in OS.get_cmdline_user_args():
			await _one(id)
	if not Run.args_ask(["--play-only="]):
		await _rules()
	w.hold("")
	w.clear()
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


## What the clock gives: the same to everybody, something for every region, each with its beginning and its end.
func _clock_checks() -> void:
	var W: GDScript = w.get_script()
	var seen := {}
	var same := true
	var on := 0
	for b: String in Land.BIOMES:
		for s in 400:
			var now: float = 1.8e9 + s * W.SLOT + 30.0
			var d: Dictionary = W.due(b, now, s % 3 == 0)
			same = same and d == W.due(b, now, s % 3 == 0) and (d.id == "" or d.id in W.LANDS[b])
			on += int(d.id != "")
			seen[d.id] = true
	_ok("every_region", Land.BIOMES.keys().all(func(b: String) -> bool: return W.LANDS.has(b)), "%d" % W.LANDS.size())
	_ok("clock", same and seen.size() == W.KINDS.size() + 1, "kinds=%d of %d, on in %d%% of slots" % [seen.size() - 1, W.KINDS.size(), on / 60])
	_ok("night_lights", W.due("ashlands", 1.8e9, true).id in ["", "aurora"] and W.due("ashlands", 1.8e9, false).id in ["", "embers"])


func _frames(k: int) -> void:
	for i in k:
		ow.play.frame(DT)
		w.after()


func _at(id: String) -> void:
	w.hold("rain", 2.0)
	w.clear()
	var s: Array = SPOTS[id]
	await _go(s[0], deg_to_rad(s[1]))
	_no_foes()
	Run.captions.clear()


func _one(id: String) -> void:
	await _at(id)
	var garlic := int(Run.data.gold)
	w.hold(id, 0.03)
	_frames(30)
	var tell: float = w.air
	var early: float = w.much
	w.hold(id, 0.5)
	var t0 := Time.get_ticks_usec()
	_frames(240)
	var us := (Time.get_ticks_usec() - t0) / 240
	var full: float = w.much
	var drawn := 0
	for c in w.root.get_children():
		drawn += 1 + c.get_child_count()
	w.hold(id, 0.9)
	_frames(60)
	var got: bool = not w.gift.is_empty()
	var words := ""
	if got:
		ow.ents.append_array(w.ents)
		bots._ar_put(w.ents[0].pos)
		bots._ar_step(DT, Vector2.ZERO, true)
		words = ow.near.get("label", "nothing") if ow.near.get("id", "") == "weather_gift" else "NOT IN REACH"
		if ow.near.get("id", "") == "weather_gift":
			ow.interact()
		_frames(2)
	w.hold(id, 1.0)
	_frames(200)
	var want: bool = w.GIFTS.has(id)
	var paid := int(Run.data.gold) - garlic
	_ok(id, tell > 0.05 and early < 0.02 and full > 0.95 and w.much < 0.02 and w.air < 0.02 and got == want and paid == (int(w.GIFTS[id][1]) if want else 0) and w.gift.is_empty(),
		"biome=%s tell=%.2f full=%.2f end=%.2f nodes=%d us=%d gift=%s paid=%d" % [Land.biome(SPOTS[id][0].x, SPOTS[id][0].y), tell, full, w.much, drawn, us, words, paid])
	w.hold("rain", 2.0)
	w.clear()
	_frames(1)
	await bots._ar_frame()
	_ok(id + "_gone", w.root.get_child_count() == 0 and w.id == "rain" or w.root.get_child_count() <= 2, "left=%d" % w.root.get_child_count())


func _rules() -> void:
	# The wedding, gone up to: the lamps go out and nothing is left behind.
	await _at("fox")
	w.hold("fox", 0.5)
	_frames(200)
	var was: bool = w.spoilt
	var p: Vector3 = w._walker(6)
	bots._ar_put(p)
	_frames(150)
	w.hold("fox", 0.9)
	_frames(60)
	_ok("fox_shy", not was and w.spoilt and w.gift.is_empty() and float(w._line.out[12]) > 0.95)
	# The mist: a foe that would come from eight metres off does not; out of it, it does.
	await _at("mist")
	w.hold("mist", 0.5)
	_frames(300)
	var hid: bool = ow.has_meta("hid")
	var moved: Array = []
	for lap in 2:
		if lap == 1:
			w.hold("rain", 2.0)
			w.clear()
		var from := Vector3(ow.hero_pos.x + 8.0, 0, ow.hero_pos.z)
		var foe: Dictionary = bots._ar_foe(from)
		foe.home = foe.pos
		foe.biome = "ashlands"
		ow.ents.append(foe)
		var keep: String = ow._bot
		ow._bot = ""
		for i in 30:
			bots._ar_step(DT, Vector2.ZERO, true)
		ow._bot = keep
		moved.append(foe.pos.distance_to(from))
		(foe.node as Node).queue_free()
		ow.ents.erase(foe)
	_ok("mist_hides", hid and not ow.has_meta("hid") and moved[0] < 0.2 and moved[1] > 1.0, "moved %.1f in it, %.1f out of it" % moved)
	# Fish in the rain.
	await _at("rain")
	w.hold("rain", 0.5)
	_frames(300)
	ow._gather = {"e": {"node_id": "trout"}, "t": 0.1}
	_frames(60)
	var t: float = ow._gather.t
	ow._gather = {"e": {"node_id": "oak"}, "t": 0.1}
	_frames(60)
	_ok("fish_bite", absf(t - 0.7) < 0.02 and is_equal_approx(ow._gather.t, 0.1) and ow.sky._rain.emitting, "fish +%.2f s a second" % (t - 0.1))
	ow._gather = {}
	# Not behind a page; not in a fight (the same switch), and the light is the land's own again.
	ow.hud.screen = "map"
	w.after()
	var page: bool = not w.root.visible
	ow.hud.screen = ""
	w.after()
	_ok("hidden_behind_a_page", page and w.root.visible)
	# One from the clock, not held: a region's border thins it out.
	w.hold("")
	w.clear()
	_frames(5)
	var d: Dictionary = w.get_script().due(Land.biome(ow.hero_pos.x, ow.hero_pos.z), Time.get_unix_time_from_system(), false)
	_ok("by_the_clock", w.id == d.id, "now: '%s' %.2f" % [d.id, d.u])
	_ok("first_time_said", (Run.data.weather as Dictionary).size() >= 1, str((Run.data.weather as Dictionary).keys()))


func _picture(a: PackedStringArray) -> void:
	var id := a[0]
	var hour := float(a[1]) if a.size() > 1 else (0.75 if id == "aurora" else 0.25)
	var turn := deg_to_rad(float(a[3]) if a.size() > 3 and a[3] != "" else SPOTS[id][1])
	var at: Vector2 = Vector2(float(a[4]), float(a[5])) if a.size() > 5 else SPOTS[id][0]
	await _go(at, turn)
	_no_foes()
	w.hold("rain", 2.0)
	w.clear()
	w.hold(id, float(a[2]) if a.size() > 2 and a[2] != "" else 0.5)
	ow.hud.visible = false
	var fwd := Vector3(-sin(turn), 0, -cos(turn))
	var side := Vector3(-fwd.z, 0, fwd.x)
	ow.cam_yaw = turn
	var album := ""
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--album="):
			album = x.trim_prefix("--album=")
	for i in 14:
		ow.sky._day = hour
		ow.mover._cam_done = true
		var eye: Vector3 = ow.hero_pos - fwd * 6.2 + side * 1.6
		eye.y = maxf(ow.hero_pos.y, Land.walk_height(eye.x, eye.z)) + 2.3
		ow.cam.position = eye
		ow.cam.look_at(ow.hero_pos + fwd * 12.0 + side * 1.6 + Vector3.UP * (5.5 if id in ["hail", "aurora"] else 2.6))
		ow.cam.fov = 62.0
		for k in (60 if i < 10 else 1):
			ow.play.frame(DT * 3.0 if i < 10 else DT)
		await bots._ar_frame()
	await RenderingServer.frame_post_draw
	ow.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [album, "_".join(a)])
	print("WEATHER picture ", id)

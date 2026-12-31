extends SceneTree
## The False Bell played by robots of several minds, N raids each (default 4000): godot --headless --main-pack QA.pck -s res://scripts/bell_trial.gd -- 4000
## (tools/lantern/qa.js bell does both steps). It plays the page itself, through choose(), and measures; CASE lines say whether
## one habit of play has taken over: no crossing for everything, no order that ignores the lantern, and reading it must pay.

const MINDS := ["random", "round", "bridge", "quiet", "truster", "away", "reader"]
var got := {}


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var n := 4000
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			n = int(a)
	var b: Control = load("res://scripts/false_bell.gd").new()
	root.add_child(b)
	print("BELL mind      cargo  perfect  bells  stopped  crew by crossing")
	for mind: String in MINDS:
		var home := 0
		var whole := 0
		var bells := 0
		var stops := 0
		var use := [0, 0, 0]
		for goal in 2:
			for s in n:
				b.rng.seed = s + 1
				b.restart()
				var k := 0
				while not b.ended():
					if b.guard >= 0:
						b.choose(4)
					if goal and b.stage == 2 and not b.banner and b.hits.size() < 5:
						b.choose(3)
					var o := _order(mind, b, k)
					b.choose(o.x)
					b.choose(o.y)
					k += 1
					if goal == 0:
						use[o.x] += 1
						stops += int(b.guard == b.crew)
				if goal == 0:
					home += int(b.stage == 3)
					bells += b.hits.size()
				else:
					whole += int(b.stage == 3 and b.banner)
		var t: float = use[0] + use[1] + use[2]
		got[mind] = [float(home) / n, float(whole) / n, [use[0] / t, use[1] / t, use[2] / t]]
		print("BELL %-9s %4.0f%%   %4.0f%%   %4.1f   %4.0f%%   %3.0f%% %3.0f%% %3.0f%%" % [mind, 100.0 * home / n, 100.0 * whole / n, float(bells) / n, 100.0 * stops / t, 100 * use[0] / t, 100 * use[1] / t, 100 * use[2] / t])
	var bad := []
	if got.bridge[0] > 0.4 or got.round[0] > 0.65:
		bad.append("one crossing, or taking turns, is enough")
	if got.reader[1] < got.truster[1] + 0.12 or got.reader[1] < got.quiet[1] + 0.2 or got.reader[1] < got.away[1] + 0.12:
		bad.append("reading the shutter hardly pays")
	if got.reader[2].max() > 0.5:
		bad.append("the best play lives on one crossing")
	print("CASE %s bell-minds | %s" % ["FAIL" if bad else "PASS", "; ".join(bad) if bad else "%d raids a mind and aim: always the bridge %.0f%%, taking turns %.0f%%, by habit alone %.0f%%, reading the lantern %.0f%% (perfect %.0f%%, against %.0f%% for believing every lantern)" % [n, 100 * got.bridge[0], 100 * got.round[0], 100 * got.quiet[0], 100 * got.reader[0], 100 * got.reader[1], 100 * got.truster[1]]])
	b.free()
	quit()


func _order(mind: String, b, k: int) -> Vector2i:
	match mind:
		"random":
			var c := randi() % 3
			return Vector2i(c, (c + 1 + randi() % 2) % 3)
		"round": return Vector2i(k % 3, (k + 1) % 3)
		"bridge": return Vector2i(1, b.shown if b.shown != 1 else 0)
		"quiet": return _best(b, -1)
		"truster": return _best(b, b.shown)
		"away": return Vector2i((b.shown + 1) % 3, b.shown)
	return _best(b, b._trap(b.shown) if b.bait else b.shown)


func _best(b, looks: int) -> Vector2i:
	var best := Vector2i(0, 1)
	var top := -1.0
	for c in 3:
		for d in 3:
			if c == d:
				continue
			var mine: float = b._known(c) + (b.LOOK if looks == c else 0.0)
			var other: float = b._known(d) + (b.LOOK if looks == d else 0.0)
			if other / (mine + other + b.ALERT) > top:
				top = other / (mine + other + b.ALERT)
				best = Vector2i(c, d)
	return best

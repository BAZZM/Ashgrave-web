extends RefCounted
## ---- The scroll's check (tools/check.js scenario `tally`): `--autoplay=gather --tally-test`. The counts (Run.tally) from the
## places that make them, a save from before there were any, the page listing all the data holds, and the quest page's order,
## FOLLOW and spots. Prints "TALLY <name> ok=" lines and "TALLY done".

var bots
var ow


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("TALLY %s ok=%s %s" % [name, ok, kv])


func _n(kind: String, id: String) -> int:
	return int((Run.data.tally.get(kind, {}) as Dictionary).get(id, 0))


func _beat(enc: Dictionary) -> void:
	Run.encounter = enc
	Run.on_win(0)
	Run.encounter = {}


func run() -> void:
	var hud: WorldHud = ow.hud
	for i in 600:
		if hud._scroll_here():
			break
		await ow.get_tree().process_frame
	# Counting. The tower's floor moves on with its last guardian: the one beaten is the one counted.
	Run.data.tally = {}
	_beat({"id": "a", "wild": "thrall"})
	_beat({"id": "b", "wild": "thrall"})
	_beat({"id": "c", "wild": "gaz"})
	_beat({"kind": "jamsheed"})
	Run.data.floor = 5
	_beat({"id": "t5_guardian", "kind": "guardian"})
	_say("foes", _n("foe", "thrall") == 2 and _n("foe", "gaz") == 1 and _n("foe", "jamsheed") == 1 and _n("foe", "guardian5") == 1, str(Run.data.tally.foe))
	for m in Craft.MATS:
		Run.data.mats[m] = 99
	for sk in Craft.SKILLS:
		Run.data.skills[sk] = Craft.xp_for(60)
	Craft.make(Craft.RECIPES[0])
	_say("made", _n("made", Craft.RECIPES[0].name) == int(Craft.RECIPES[0].out.n), str(Run.data.tally.get("made")))
	Run._purse = int(Run.data.gold)
	Run.data.gold += 70
	Run._note_bag()
	Run.data.gold -= 50
	Run._note_bag()
	_say("garlic", _n("did", "garlic") == 70, str(Run.data.tally.get("did")))
	_say("held", Run.data.inventory.all(func(id: String) -> bool: return _n("held", id) == 1))
	# Slips: each mark is told of once, and a land's line on the first step into it.
	Run.data.tally = {"foe": {"thrall": 9}, "been": {"forest": 2}}
	var slips: RefCounted = (load("res://scripts/scroll_slips.gd") as GDScript).new(ow)
	Run.captions.clear()
	Run.tally("foe", "thrall")
	Run.tally("foe", "guardian1")
	Run.tally("been", "forest")
	Run.tally("been", "moor")
	slips.look()
	var told := Run.captions.size()
	Run.tally("foe", "thrall")
	slips.look()
	_say("slips", told == 3 and Run.captions.size() == 3, str(Run.captions))
	Run.captions.clear()
	# The page holds a row for all the data has: each foe, each recipe, each thing gathered.
	hud.open("quests")
	var j: RefCounted = hud.journal
	hud.tab = "tally"
	var t: RefCounted = j.page_of("tally")
	var foes: Dictionary = Content.file("foes")
	var listed: int = t.rows("FOES").size() + t.rows("BOSSES").size()
	var want: int = foes.wild.size() + foes.quest.size() + foes.roaming.size() + 3 * Run.FLOORS
	_say("lists", listed == want and t.rows("MADE").size() == Craft.RECIPES.size(), "foes=%d of %d" % [listed, want])
	Run.tally("got", "bone", 3)
	_say("unknown", t.rows("GATHERED").any(func(r: Dictionary) -> bool: return r.id == "bone" and r.n == 3))
	var over := 0
	var out := PackedStringArray()
	for sec: String in t.SECTIONS:
		hud.pick = sec
		for pg in t._pages():
			hud.page = pg
			for at: Vector2 in j.spots():
				if not hud._panel().has_point(at):
					over += 1
			hud.queue_redraw()
			await RenderingServer.frame_post_draw
		out.append("%s:%d" % [sec, t.rows(sec).size()])
	_say("pages", over == 0, " ".join(out))
	hud.pick = "FOES"
	hud.page = 0
	j.press(t._cell(0).get_center())
	_say("points", hud.pick.begins_with("FOES:"), hud.pick)
	# The quest page: what is open comes first, and FOLLOW leads the trail and the tracker, and lets go again.
	hud.tab = ""
	Run.data.settings.erase("follow")
	Run.data.quests = {}
	Run.data.flags = {}
	for id in Quests.ids().slice(0, 12):
		Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	Quests.touch()
	Quests.recent.clear()
	var open: Array = j._open_now()
	for id: String in open.slice(0, 2):
		Quests._begin(id)
	j._refresh()
	_say("order", j._entries[0].get("head", "") == "UNDER WAY" and j._entries[1].has("quest"), "%s pages=%d" % [j._entries[0], j._pages.size()])
	var G: GDScript = load("res://scripts/overworld_guide.gd")
	var trail: String = G.quest()
	var other := ""
	for i in j._pages[0]:
		if j._entries[i].has("quest") and j._entries[i].quest != trail:
			j.press(j._follow_rect(j._card_rect(i)).get_center())
			other = j._entries[i].quest
			break
	var led: bool = G.quest() == other and str(Run.data.settings.follow) == other
	var first: bool = not Quests.active(other) or Quests.tracker_ids()[0] == other
	G.choose(other)
	_say("follow", other != "" and led and first and G.quest() == trail, "from=%s to=%s" % [trail, other])
	Run.data.settings["follow"] = "no_such_quest"
	_say("gone", G.quest() == trail)
	# THE LAND: every land has a leaf that fits, its goals come from the data, and one with nothing left is settled.
	Run.data.settings.erase("follow")
	hud.open("quests")
	hud.tab = "lands"
	var l: RefCounted = j.page_of("lands")
	var bare := PackedStringArray()
	var off := 0
	for b: String in Land.BIOMES:
		hud.pick = b
		if l.land(b).next.is_empty() and not l.land(b).settled and not b in ["village", "spa", "dale"]:
			bare.append(b)
		for at: Vector2 in j.spots():
			if not hud._panel().has_point(at):
				off += 1
		hud.queue_redraw()
		await RenderingServer.frame_post_draw
	_say("lands", bare.is_empty() and off == 0 and l.ids().size() == Land.BIOMES.size(), "%d lands, nothing to do in: %s" % [l.ids().size(), bare])
	var pressed := ""
	for b: String in Land.BIOMES:
		hud.pick = b
		var next: Array = l.land(b).next
		for i in next.size():
			if pressed == "" and next[i].has("quest"):
				j.press(l._button(i).get_center())
				pressed = next[i].quest
	_say("land_follow", pressed != "" and G.quest() == pressed, pressed)
	for id in Quests.ids():
		Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	Quests.touch()
	for f in Land.FOES:
		Run.tally("foe", f, 50)
	for c in Land.HEIGHTS:
		Run.data.ow_opened.append(c)
	for id in Content.dict("hall_gates", "halls"):
		Run.halls().get_or_add("done", {})[id] = {"clears": 1}
	for b: String in Land.BIOMES:
		Land.booky[b] = 3
	var left: Array = Land.BIOMES.keys().filter(func(b: String) -> bool: return not l.land(b).settled)
	_say("settled", left.is_empty(), str(left))
	# FAMOUS: everything on its two pages is on the page, a quest's end stamps its print, and FOLLOW leads to what comes first.
	for k in 900:
		if j._tabs() == 4:
			break
		await ow.get_tree().process_frame
	hud.open("quests")
	hud.tab = "famous"
	var f: RefCounted = j.page_of("famous")
	off = 0
	for sec: String in f.SECTIONS:
		hud.pick = sec
		for pg in f._pages():
			hud.page = pg
			for at: Vector2 in j.spots():
				if not hud._panel().has_point(at):
					off += 1
			hud.queue_redraw()
			await RenderingServer.frame_post_draw
	var arms := 0
	for fam: String in f.families():
		arms += f.rack(fam).size()
	var long: Array = f.things().filter(func(t: Dictionary) -> bool: return maxi(f.lines(t.rumour).size(), f.lines(t.tale).size()) > f.ROWS).map(func(t: Dictionary) -> String: return t.id)
	_say("famous", off == 0 and long.is_empty() and arms == Items.WEAPONS.size() + Items.RANGED.size(), "%d things, %d arms, too long: %s" % [f.things().size(), arms, long])
	Run.data.quests = {}
	Run.data.tally = {}
	hud.pick = "THINGS:neil"
	hud.page = 0
	var none: int = f.seen().size()
	var to: String = f._follow(f.things().filter(func(t: Dictionary) -> bool: return t.id == "neil")[0])
	j.press(f._button().get_center())
	var on: bool = to != "" and str(Run.data.settings.get("follow", "")) == to
	Run.data.tally = {"foe": {"neil": 1}}
	Run.data.way = {"done": ["sauna"]}
	_say("seen", none == 0 and on and f.seen().size() == 2, "before=%d follow=%s after=%d" % [none, to, f.seen().size()])
	# HALL FOLK: nobody is known at first, a name shows once its favour has been asked, and all they say fits the leaf.
	hud.pick = "HALL FOLK"
	var folk: Array = f.folk()
	var hall_save: Variant = Run.data.get("halls")
	Run.data["halls"] = {}
	var strangers: int = folk.filter(func(w: Dictionary) -> bool: return f.known(w) == 0).size()
	Run.data["halls"] = {"met": {}}
	for w: Dictionary in folk:
		Run.data.halls.met[w.id] = 0
	var wide := []
	for paid in 2:
		if paid == 1:
			Run.data.halls["paid"] = Run.data.halls.met.duplicate()
		for w: Dictionary in folk:
			var rows := 0
			for words: String in f.folk_words(w):
				rows += f.lines(words).size()
			if rows > 7:
				wide.append(w.id)
	hud.queue_redraw()
	await RenderingServer.frame_post_draw
	_say("folk", folk.size() >= 8 and strangers == folk.size() and wide.is_empty() and folk.all(func(w: Dictionary) -> bool: return f.known(w) == 2), "%d live in the halls, too long: %s" % [folk.size(), wide])
	Run.data["halls"] = hall_save if hall_save is Dictionary else {}
	print("TALLY done")

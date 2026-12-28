extends RefCounted

## Test aid for what Act 3 added to the quest engine (docs/story/ACT3_PLAN.md section 4, E): conditional choices,
## the `cinders` reward, an owned item reward paid in garlic, `started:`, `to_if`, `npc_show` and the tables read
## from a quests_act3.json that may not be there. It plays two made-up quests through the real talk and act hooks
## on a throwaway save and prints one line: "A3CHECK ok n=<checks>" or "A3CHECK FAIL <what>".
## Loaded only by the duel's `--a3check` game argument (tools/check.js `endings`).

static var _bad: Array = []
static var _n := 0


static func _ok(v: bool, what: String) -> void:
	_n += 1
	if not v:
		_bad.append(what)


static func run() -> void:
	_bad = []
	_n = 0
	var d: Dictionary = Run.data
	var keep_show: Dictionary = Quests.NPC_SHOW
	_guide(d)
	Quests.QUESTS["zz_pick"] = {"name": "Check", "giver": "elder", "order": 1, "offer": "o", "steps": [
		{"do": "choose", "to": "zz_a", "to_if": [["flag:zz_gone=1", "zz_b"]], "text": "t", "say": "s",
			"choices": [["A", "a"], ["B", "b", "flag:zz=1"], ["C", "c", ["flag:zz=1", ["flag:zy=1", "flag:zy=2"]]]],
			"reply": {"a": "ra", "b": "rb", "c": "rc"}}],
		"finish": "f", "reward": {"cinders": 2, "item": "ward", "gold": 5}}
	Quests.QUESTS["zz_item"] = {"name": "Check two", "giver": "elder", "order": 2, "offer": "o", "steps": [
		{"do": "talk", "to": "zz_a", "text": "t", "say": "s"}], "finish": "f", "reward": {"item": "ward"}}
	Quests._sorted = []
	# 1. Conditions: lists, a list inside a list (any one), started:.
	_ok(Quests.all([]) and Quests.all("!flag:zz=1") and not Quests.all(["flag:zz=1"]), "all: plain")
	_ok(not Quests.cond("started:zz_pick"), "started: before")
	Quests.act("accept:zz_pick")
	_ok(Quests.cond("started:zz_pick") and Quests.cond("active:zz_pick"), "started: after")
	# 2. A choice with a third element is offered only while it holds.
	_ok(Quests.talk("zz_a").choices.size() == 1, "choices: one with nothing set, got %d" % Quests.talk("zz_a").choices.size())
	d.flags["zz"] = "1"
	_ok(Quests.talk("zz_a").choices.size() == 2, "choices: two with zz=1")
	d.flags["zy"] = "2"
	var said: Dictionary = Quests.talk("zz_a")
	_ok(said.choices.size() == 3 and said.choices[2][1] == "choose:zz_pick:c", "choices: three with zz=1 and zy=2")
	# 3. to_if and npc_show.
	_ok(Quests.marker("zz_a") == "!" and Quests.marker("zz_b") == "", "marker: zz_a holds the step")
	d.flags["zz_gone"] = "1"
	_ok(Quests.marker("zz_b") == "!" and Quests.talk("zz_b").choices.size() == 3, "to_if: the step moves to zz_b")
	Quests.NPC_SHOW = {"zz_b": ["!flag:zz_gone=1"]}
	_ok(not Quests.npc_shown("zz_b") and Quests.npc_shown("zz_a") and Quests.marker("zz_b") == "", "npc_show: zz_b hidden")
	var fig := Node3D.new()
	var ent := {"id": "zz_b", "type": "npc", "label": "Brannoc", "node": fig}
	_ok(not Quests.npc_seen(ent) and not fig.visible and ent.label == "", "npc_seen: hides the figure and its name")
	d.flags.erase("zz_gone")
	_ok(Quests.npc_seen(ent) and fig.visible and ent.label == "Brannoc", "npc_seen: shows them again")
	fig.free()
	Quests.NPC_SHOW = keep_show
	# 4. The choice writes its flag; cinders are paid; the item is given when not held.
	d.inventory.erase("ward")
	var cinders := int(d.cinders)
	var gold := int(d.gold)
	Run.captions.clear()
	var out: Array = Quests.act("choose:zz_pick:c")
	_ok(str(d.flags.get("zz_pick", "")) == "c" and out.has("rc"), "choose: flag and reply")
	_ok(int(d.cinders) == cinders + 2, "reward: cinders")
	_ok(d.inventory.has("ward") and int(d.gold) == gold + 5, "reward: item given, gold 5")
	_ok(" ".join(Run.captions).contains("2 cinders"), "reward: the caption names the cinders: %s" % str(Run.captions))
	# 5. An item reward already held pays garlic and says so.
	Quests.act("accept:zz_item")
	gold = int(d.gold)
	Run.captions.clear()
	Quests.talk("zz_a")
	_ok(int(d.gold) == gold + Quests.OWNED_PAYS, "reward: owned item pays %d garlic" % Quests.OWNED_PAYS)
	_ok(" ".join(Run.captions).contains("%d garlic (you already hold" % Quests.OWNED_PAYS), "reward: the caption says so: %s" % str(Run.captions))
	Run.captions.clear()
	# 6. Act 3's tables with or without the file; the main line may name quests that are not written yet.
	var there := FileAccess.file_exists(Content.DIR + Quests.ACT3 + ".json")
	_ok(Quests.opt("no_such_file", "quests").is_empty() and Quests.opt("quests", "no_such_table").is_empty(), "opt: empty for what is missing")
	_ok(Quests.MAIN.has("a3_after") and Quests.MAIN.has("a2_bell"), "main: Act 3 appended")
	Quests.tracker_ids()
	Quests.idle_lines("elder")
	Story.lore_entry("kings_dig")
	_ok(Story.bark("Nobody At All", "death") == "", "bark: unknown foe")
	for k in ["finish", "spare", "throne", "flood_maren", "flood_self"]:
		var e := Story.ending(k)
		_ok(e.say is String and e.after is Array and (k == "finish" or not e.after.is_empty()), "ending %s has its lines" % k)
	_ok(Story.ending("nope").after.is_empty(), "ending: unknown key is empty")
	# 7. npc_show as shipped: Kayleigh is away from a3_taken's start to a3_rite's end; Maren after his hand on the sluice.
	_ok(Quests.npc_shown("kayleigh"), "kayleigh: there before a3_taken")
	d.quests["a3_taken"] = {"step": 0, "count": 0, "done": false}
	_ok(Quests.npc_shown("kayleigh") == false, "kayleigh: gone once a3_taken starts")
	d.quests["a3_rite"] = {"step": 9, "count": 0, "done": true}
	_ok(Quests.npc_shown("kayleigh"), "kayleigh: back once a3_rite is done")
	d.quests.erase("a3_taken")
	d.quests.erase("a3_rite")
	_ok(Quests.npc_shown("elder") and not Quests.npc_shown("gaz_npc"), "elder there, gaz_npc not")
	d.flags["flooded"] = "maren"
	_ok(not Quests.npc_shown("elder"), "elder: gone after Maren held the sluice")
	d.flags["flooded"] = "self"
	_ok(Quests.npc_shown("elder"), "elder: there after the heir held it")
	for k in ["zz", "zy", "zz_pick", "flooded"]:
		d.flags.erase(k)
	for k in ["zz_pick", "zz_item"]:
		Quests.QUESTS.erase(k)
		d.quests.erase(k)
	Quests._sorted = []
	Quests.touch()
	print("A3CHECK %s act3_file=%s" % [("ok n=%d" % _n) if _bad.is_empty() else "FAIL " + " | ".join(_bad), str(there)])


## The ember trail (overworld_guide.gd): every step of every main-line quest gives it a spot on the land and a way there
## from the hearth, and before a quest is taken the trail points at its giver.
static func _guide(d: Dictionary) -> void:
	var G: GDScript = load("res://scripts/overworld_guide.gd")
	var g: RefCounted = G.new(Node3D.new())
	var keep: Dictionary = d.quests
	var keep_flags: Dictionary = d.flags
	d.flags = {}
	d.quests = {}
	var first: Dictionary = G.call(&"goal")
	_ok(first.get("label", "") == "Elder Maren", "guide: a new game points at Elder Maren, got %s" % str(first))
	var from := Vector2(Land.START.x, Land.START.z)
	Quests.road(true)
	Quests.act3(true)
	for id in Quests.MAIN:
		if not Quests.QUESTS.has(id):
			continue  # the walked-out, while the east's pack is still on its way (quests.gd road()); `road-quests` walks it
		var steps: Array = Quests.QUESTS[id].steps
		for i in steps.size():
			d.quests = {id: {"step": i, "count": 0, "done": false}}
			var at: Dictionary = G.call(&"goal")
			_ok(at.get("quest", "") == id and at.has("pos"), "guide: %s step %d has a spot" % [id, i])
			if at.has("pos"):
				var path: PackedVector2Array = g.route(from, at.pos)
				_ok(path.size() >= 2 and path[path.size() - 1] == at.pos, "guide: %s step %d has a way" % [id, i])
	_ok(G.call(&"clear", Vector2(0, 30), Vector2(6, 26)) and not G.call(&"clear", Vector2(40, -3), Vector2(120, -40)), "guide: the river blocks a straight walk")
	d.quests = keep
	d.flags = keep_flags
	(g.ow as Node).free()

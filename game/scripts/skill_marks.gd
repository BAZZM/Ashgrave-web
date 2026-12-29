extends RefCounted
## What every skill gives at levels 10, 20, 30, 45, 60, 80 and 99 (data/skills.json `marks`; docs/HUNTS.md). Rules alone, and
## no script of the game's is named here: Run holds this one (`Run.Marks`), and the caller hands over the level and the save.
## A mark is [its name, its kind, how much]; a kind's sum over the marks reached is `sum`, its words are `text`. A mark with
## no kind states a rule that stands elsewhere: its third part is the words.


static func levels() -> Array:
	return Content.dict("skills", "marks").at


static func of(skill: String) -> Array:
	return Content.dict("skills", "marks").skills[skill].at


## What each level of a skill gives by the game's own rules.
static func each(skill: String) -> String:
	return Content.dict("skills", "marks").skills[skill].each


static func text(mark: Array) -> String:
	return str(Content.dict("skills", "marks").say[mark[1]]) % int(mark[2]) if mark[1] != "" else str(mark[2])


## How much of `kind` a skill gives at a level, in its own units (percent for most).
static func sum(skill: String, kind: String, level: int) -> int:
	var n := 0
	var at := levels()
	var all := of(skill)
	for i in at.size():
		if level >= int(at[i]) and all[i][1] == kind:
			n += int(all[i][2])
	return n


static func chance(skill: String, kind: String, level: int, rolled := randf()) -> bool:
	return rolled * 100.0 < sum(skill, kind, level)


## The marks passed between two levels, as captions.
static func passed(skill: String, title: String, before: int, after: int) -> Array:
	var out: Array = []
	var at := levels()
	for i in at.size():
		if before < int(at[i]) and after >= int(at[i]):
			out.append("%s %d: %s. %s." % [title, int(at[i]), of(skill)[i][0], text(of(skill)[i])])
	return out


## Something was made at a station (Craft.make, once what it cost is paid and what it gave is given): what a mark adds.
## Written into the save `data`; what came of it goes on `said` (Run.xp_log). The roll is read off the save, so that the same
## press on the same save always ends the same way (the `pin-hud` check presses every button of the page).
static func made(r: Dictionary, level: int, data: Dictionary, said: Array) -> void:
	var out: Dictionary = r.out
	var more := 0
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([str(r.name), int(data.skills.get(r.skill, 0)), str(data.mats)])
	var many := dice.randf()
	var keeps := dice.randf()
	var which := dice.randi()
	if out.has("mat"):
		more = sum(r.skill, "arrows", level) if out.mat == "arrow" else 0
		if chance(r.skill, "batch", level, many):
			more += 1
		if more > 0:
			data.mats[out.mat] = int(data.mats.get(out.mat, 0)) + more
			said.append("%d extra" % more)
	elif out.has("flask") and int(data.potions) < int(Content.whole("items", "max_flasks")) and chance(r.skill, "batch", level, many):
		data.potions = int(data.potions) + 1
		said.append("An extra flask")
	elif out.has("oil"):
		data.settings.oil[1] = int(data.settings.oil[1]) + sum(r.skill, "oil", level)
	if chance(r.skill, "keep", level, keeps):
		var back: String = (r["in"] as Dictionary).keys()[which % r["in"].size()]
		data.mats[back] = int(data.mats.get(back, 0)) + 1
		said.append("Kept back: %s" % str(Content.dict("crafting", "materials")[back].name).to_lower())

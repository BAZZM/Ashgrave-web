extends RefCounted
## What a RigVisual shows (docs/CHAR_PROOF.md): maps the game's own look data and game/data/rig.json to a KayKit body,
## pieces of Ashgrave's gear, the shader's colours and the proportions. No class_name: loaded by rig_visual.gd and
## fighter_visual.gd, so the classic look never loads this.

const Look := preload("res://scripts/look.gd")
const Loot := preload("res://scripts/loot.gd")
const SHIELD_OF_KIND := {"heater": "heater", "buckler": "buckler", "tower": "tower_shield"}


# ---------------------------------------------------------------- Cinderlight (docs/CHAR_PROOF.md: the proof and the roll-out)
# With the rig flag and `--look=a` every rigged figure wears Ashgrave's own gear (assets/rig/ashgrave.glb, written by
# tools/make_gear.py) on a KayKit body, in the proportions and colours of docs/ART_BIBLE.md sections 2 to 4. Who wears
# what is data: game/data/rig.json (docs/CONTENT_DATA.md). "hero" maps each item to a piece; "figures" has a row for every
# land foe (by its id), every tower foe (guardian1-5, elite1-5, lesser1-5: the kind and the tier) and every person of
# the vale (npc_<id>).

## Where a slot sits: the bone, the piece's place on it, and which of the figure's materials draws it ("body", "weapon":
## it takes the tell glow and the weapon's own fire; "cloak": it sways; "focus": its fire is the spell's colour). Head,
## chest and hip pieces are modelled in the bone's own frame; a weapon takes the place KayKit gives 1H_Sword on
## handslot.r and a shield the place it gives Badge_Shield on handslot.l (read from knight.glb). Pieces on one bone in one
## material are merged into one mesh (RigVisual._merged), so a figure stays within eight draws.
const CINDER_AT := {
	"weapon": ["handslot.r", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.0333, 0)), "weapon"],
	"offhand": ["handslot.l", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.0333, 0)), "offhand"],
	"shield": ["handslot.l", Transform3D(Basis.IDENTITY, Vector3(0, 0.017, 0.156)), "body"],
	"helm": ["head", Transform3D.IDENTITY, "body"],
	"mantle": ["chest", Transform3D.IDENTITY, "body"],
	"back": ["chest", Transform3D.IDENTITY, "body"],
	"cloak": ["chest", Transform3D.IDENTITY, "cloak"],
	"coal": ["hips", Transform3D(Basis.IDENTITY, Vector3(0.43, 0.10, 0.10)), "body"],
	"belt": ["hips", Transform3D.IDENTITY, "body"],
	"focus": ["hips", Transform3D.IDENTITY, "focus"],
}
const SOOT_BONE := Color("#736E64")  # bone in the soot range (S 0.13, V 0.45); the bright bone of the palette is kept for the eyes
const RUST := Color("#4A3E36")
const SHADOW_SKIN := Color(0.115, 0.09, 0.07)  # a fighter's skin: in the dark (the proof drew KayKit's skin at 12%)


static func data() -> Dictionary:
	return Content.file("rig")


## Whether rig.json has a figure under this key.
static func has_figure(key: String) -> bool:
	return (data().get("figures", {}) as Dictionary).has(key) or _mj_extra().has(key)


## Test flag `?figures=mj` only (mj_figure.gd): tower bosses with a Midjourney body but no rig.json row yet get a stand-in
## row here (the Hollow Regent, tier 5), so they are rigs the MJ body can follow. Without the flag: none.
static func _mj_extra() -> Dictionary:
	if not bool((load("res://scripts/rig_visual.gd") as GDScript).call(&"_mj_on")):
		return {}
	var row: Dictionary = (data().figures.guardian1 as Dictionary).duplicate(true)
	row["parts"] = [["G5RegentCleaver", "weapon"]]
	return {"guardian5": row}


## A figure's row with its kits worn under it (docs/CONTENT_DATA.md, "Kits"): rig.json "kits" are named sets of fields,
## `shape` bones and parts that rows share, so a body, an outfit or a faction's gear is written once and a figure (or a
## later skin) is a list of kits plus what is its own. Kits apply in order, then the row: a field is replaced, a shape
## bone is replaced, a part replaces the part of an earlier kit in the same slot.
static func figure(kind: String) -> Dictionary:
	var row: Dictionary = data().figures[kind] if (data().figures as Dictionary).has(kind) else _mj_extra()[kind]
	if not row.has("kits"):
		return row
	var kits: Dictionary = data().get("kits", {})
	var out := {}
	var shape := {}
	var parts: Array = []
	for layer in (row.kits as Array).map(func(k: String) -> Dictionary: return kits[k]) + [row]:
		for k in layer:
			match k:
				"kits":
					pass
				"shape":
					shape.merge(layer.shape, true)
				"parts":
					var slots: Array = (layer.parts as Array).map(func(p: Array) -> String: return p[1])
					parts = parts.filter(func(q: Array) -> bool: return q[1] not in slots)
					parts.append_array(layer.parts)
				_:
					out[k] = layer[k]
	out.shape = shape
	out.parts = parts
	return out


## What RigVisual shows under Cinderlight. `cfg` as map() takes it, plus `rig` (which figure: "hero", or a key of
## rig.json's "figures") and `lvl` (the weapon's upgrade level). Returns the base, whether KayKit's own head is drawn,
## the pieces as [mesh, slot, scale], the shader's colours and the proportions.
static func cinder(cfg: Dictionary, has_shield: bool) -> Dictionary:
	var kind: String = cfg.get("rig", "hero")
	var body: Color = cfg.get("body", Color(0.62, 0.65, 0.72))
	var accent: Color = cfg.get("accent", Color(0.15, 0.3, 0.75))
	var out := {"cinder": true, "bone": SOOT_BONE, "skin": SHADOW_SKIN, "weapon_fire": null}
	if kind != "hero" and has_figure(kind):
		var row: Dictionary = figure(kind)
		for k in ["base", "head", "bulk", "tall", "hunch", "arm", "clash"]:
			out[k] = row[k]
		out.own_head = bool(row.get("own_head", false))
		out.shape = row.get("shape", {})
		out.parts = (row.parts as Array).duplicate()
		out.dress = String(row.get("dress", ""))  # gear built in code on top (rig_visual.gd _build_cinder), e.g. jamsheed_look.gd
		out.metal = Look.tint(body, "body", false).lerp(RUST, float(row.get("rust", 0.0)))
		out.cloth = Look.cloth(accent, false) * 0.62  # lit cloth reads brighter than the soot range allows (V 0.45 at most)
		# The line of light in a helm says what the wearer is: bone-pale for the land's dead ("eye"), the tier's own light
		# for the tower's guards ("accent"); the people of the vale carry none.
		match String(row.get("fire", "eye")):
			"accent":
				out.fire = Color.from_hsv(accent.h, clampf(accent.s, 0.0, 0.9), maxf(accent.v, 0.85))
			"none":
				out.fire = Color.BLACK
			_:
				out.fire = Look.eye(accent, false)
		out.fire_k = float(row.get("fire_k", 1.0))
		if row.has("face"):
			out.skin = Look.CINDER_SKIN[int(row.get("skin", 0)) % Look.CINDER_SKIN.size()] * float(row.face)
		if Look.cel():
			# Blood red marks a foe (its cloth and the rim on its edge); the people of the vale are greys with no rim.
			var vale := kind.begins_with("npc_")
			out.cloth = Look.cel_grey_of(accent, 0.75) if vale else Look.cloth(accent, false)
			out.rim = Color.BLACK if vale else Look.cel_rim(false)
			if String(row.get("fire", "eye")) == "accent":
				out.fire = Look.cel_rim(true)  # the Sworn: ember in the eye-slits, whatever the tier's own colour
		return out
	# The heir: dark iron, a fur mantle, a burnt cloak to the calf, the coal at the left hip, one ember line in the helm.
	var hero: Dictionary = data().hero
	var over: Dictionary = cfg.get("over", {})
	var eq: Dictionary = cfg.get("eq", {})
	out.merge(hero.body)
	out.own_head = false  # every helm of the heir's is closed: black inside, one line of light
	var parts: Array = []
	var wid: String = eq.get("weapon", "")
	var lvl := clampi(int(cfg.get("lvl", 0)), 0, 2)
	var family := "longsword"
	if wid != "" and Items.WEAPONS.has(wid):
		family = Items.WEAPONS[wid].family
	elif over.has("blade"):  # a look without the equipped ids: read the weapon from the blade's length, as map() does
		var len_: float = (over.blade as Array)[0]
		family = "greatsword" if len_ > 1.3 else ("twin" if len_ < 0.95 else "longsword")
		wid = {"longsword": "iron_longsword", "twin": "twin_fangs", "greatsword": "pyre_greatsword"}[family]
	var blade_: Variant = (hero.weapons as Dictionary).get(Items.stand_in(wid), "Longsword")
	# A list is one piece at every level (["TSwornMaul"]), a name a stem with a piece per level ("Brand" is Brand0..Brand2).
	parts.append([str(blade_[0]) if blade_ is Array else "%s%d" % [blade_, lvl], "weapon"])
	if family == "twin":
		parts.append(hero.back_blade)  # the pair's second blade rides on the back: the left hand holds the shield
	var sid := Items.stand_in(eq.get("shield", ""))
	if sid == "":
		sid = SHIELD_OF_KIND.get(over.get("shield_kind", "heater"), "heater")
	if has_shield:
		parts.append([(hero.shields as Dictionary).get(sid, "Heater"), "shield"])
	var hid := Items.stand_in(eq.get("helm", ""))
	if hid == "":
		hid = "watchers_helm" if over.get("helm", "") == "great" else ("duelists_hood" if over.get("half_cape", false) and not over.get("slim", false) else "plain_sallet")
	parts.append([(hero.helms as Dictionary).get(hid, "Sallet"), "helm"])
	var aid := Items.stand_in(eq.get("armour", ""))
	if aid == "":
		aid = "wardens_plate" if over.get("spikes", false) else ("duelists_leathers" if over.get("slim", false) else "worn_plate")
	var worn: Dictionary = (hero.armour as Dictionary).get(aid, hero.armour.worn_plate)
	parts.append([worn.mantle, "mantle"])
	parts.append([worn.cloak, "cloak"])
	parts.append(hero.coal)
	var rid: String = eq.get("ranged", "")
	if rid == "":
		rid = "hunters_bow" if over.get("back_bow", false) else ("throwing_knives" if over.get("knife_belt", false) else "")
	if (hero.ranged as Dictionary).has(rid):
		parts.append(hero.ranged[rid])
	var focus: Color = over.get("focus", Color.BLACK)
	if focus != Color.BLACK:
		parts.append(hero.spell)
		out.focus_fire = focus
	out.parts = parts
	out.bulk = float(out.bulk) * float(over.get("bulk", 1.0))
	out.metal = Look.tint(body, "body", true)
	out.cloth = Look.cloth(accent, true)
	out.fire = Look.EMBER
	out.fire_k = 1.05
	if Look.cel():
		out.rim = Look.cel_rim(true)
	# A tier is shape plus how much fire it holds: a blade's seam burns brighter with each level, in its element's colour
	# (ember unless the weapon is frost or storm).
	out.weapon_fire_k = 0.9 + 0.35 * lvl
	if wid != "" and Items.WEAPONS.has(wid) and String(Items.WEAPONS[wid].element) not in ["", "ember"]:
		out.weapon_fire = Items.ELEMENT_COLORS.get(String(Items.WEAPONS[wid].element), Look.EMBER)
	# The cel look colours a weapon by its rarity (loot.json "weapons", Mats.CINDER_CEL's rar_* uniforms).
	if Look.cel() and wid != "" and Items.WEAPONS.has(wid):
		out.weapon_tier = Items.tier(wid)  # the drawn blade, its tier's lit edge and the smith's tally marks (Mats.CINDER_CEL w_*)
		out.weapon_plus = int(cfg.get("lvl", 0))
	if Look.cel() and wid != "":
		out.weapon_rar = Loot.weapon_look(wid)
		if int(out.weapon_rar.get("rar", 0)) >= 3:
			out.weapon_fire = out.weapon_rar.glow
	return out

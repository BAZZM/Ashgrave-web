extends RefCounted

const Look := preload("res://scripts/look.gd")  # debug art-direction looks (--look=a|b|c); off without the argument
const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there

## Texture kit (lane G2, docs/TEXTURE_LOOK.md): shared, cached materials and shader strings that put the
## owner's textures on the world in one of three colour treatments. The real game uses GRAIN for ground and water
## only (overworld_terrain.gd, lane G3); everything else here is for the debug look-test scene
## (tex_looktest.gd, `--looktest=tex`).
##
##   FLAT    today's look: flat or vertex colour, no texture is loaded (the control).
##   GRAIN   Art Bible 2: a luminance-only grain (channel-packed, res://assets/textures/packed/) recoloured
##           by a two-colour palette ramp, `mix(dark, light, grain)`, light = tint * (1 + d), dark = tint * (1 - d)
##           mixed 10% toward region fog; d + 0.10 where the tint's V < 0.25.
##   SOURCE  the colour textures themselves, graded: desaturate, take the ratio to the texture's own mean colour
##           (raised to a contrast), multiply by the palette tint, and blend that over the raw texture by `k`.
##
## Every texture is loaded through tex(), which asks Run.quality_allows("textures") first and never loads
## when it says no; every material function then returns the flat material (today's look) instead.
## Palette colours are used raw (no colour-space conversion) everywhere, as today's vertex colours are and as
## StandardMaterial3D's albedo_color behaves in the Compatibility renderer (measured: a flat plaster wall and a
## textured one only agree in mean brightness this way), so a textured surface has the mean colour of the flat one.
## Shaders are strings, one per (kind, treatment), cached; materials are cached by kind, treatment and colours.
## Both live in the material library (mats.gd): the shader sources there, the materials under keys that start `tex|`.

const FLAT := 0
const GRAIN := 1
const SOURCE := 2
const NAMES := ["flat", "grain", "source"]
const DIR := "res://assets/textures/"

## World units per texture repeat (Art Bible 2.1: 512 px = 4 m, 128 texels per unit on ground, stone and water).
const TILE_GROUND := 4.0
const TILE_GROUND_2 := 9.2   # the second, larger, rotated sample that breaks repetition
const TILE_WATER := 4.0
const TILE_WATER_2 := 6.5
const TILE_STONE := 4.0
const TILE_PLANKS := 2.0
const TILE_BARK := 2.0
const TILE_LEAF := 1.6
const TILE_ARMOUR := 0.5
## SOURCE grading per texture: [desaturation, k toward the palette tint, contrast on the ratio to the mean colour].
const GRADE := {
	"grass_lush": [0.30, 0.75, 0.55], "forest_floor": [0.25, 0.75, 0.55], "dirt_trail": [0.25, 0.80, 0.55],
	"mud_wetland": [0.25, 0.80, 0.55], "water_deep": [0.30, 0.80, 0.55], "water_shallow": [0.30, 0.80, 0.55],
	"castle_stone": [0.20, 0.80, 0.55], "cobblestone": [0.20, 0.80, 0.55], "planks": [0.20, 0.80, 0.55],
	"bark_deciduous": [0.25, 0.80, 0.55], "bark_pine": [0.25, 0.80, 0.55],
	"leaf_broadleaf": [0.30, 0.80, 0.55], "leaf_evergreen": [0.30, 0.80, 0.55],
	"steel_plate": [0.10, 0.80, 0.55], "chainmail": [0.10, 0.80, 0.55], "gambeson": [0.25, 0.80, 0.55],
	"heraldic_cloth": [0.10, 0.25, 0.60],
}
## Mean colour of each colour texture as stored, not linearised (tools/pack_textures.py prints these): the Compatibility
## renderer hands texels over as stored, like every other colour here.
const TEX_MEAN := {
	"chainmail": Color(0.2931, 0.2623, 0.2285),
	"gambeson": Color(0.4248, 0.3193, 0.2242),
	"steel_plate": Color(0.4024, 0.3879, 0.3781),
	"bark_deciduous": Color(0.4186, 0.3607, 0.2857),
	"bark_pine": Color(0.4676, 0.3297, 0.2601),
	"heraldic_cloth": Color(0.4628, 0.1919, 0.1182),
	"leaf_broadleaf": Color(0.3383, 0.4175, 0.1060),
	"leaf_evergreen": Color(0.2896, 0.3492, 0.1235),
	"cobblestone": Color(0.3632, 0.3271, 0.2655),
	"dirt_trail": Color(0.4561, 0.3924, 0.2151),
	"forest_floor": Color(0.3751, 0.2994, 0.2020),
	"grass_lush": Color(0.3153, 0.3738, 0.0820),
	"grass_meadow": Color(0.3747, 0.3651, 0.1105),
	"mud_wetland": Color(0.3528, 0.2846, 0.1993),
	"castle_stone": Color(0.3773, 0.3662, 0.3244),
	"water_deep": Color(0.0708, 0.2984, 0.3422),
	"water_shallow": Color(0.3740, 0.4871, 0.3664),
	"planks": Color(0.3969, 0.3178, 0.2511),
}
## Grain depth d per grain (Art Bible 2.1 table).
const D_GROUND := 0.18
const D_FOREST := 0.20
const D_MUD := 0.20
const D_PATH := 0.28
const D_PATH_EDGE := 0.18   # the trail's grain depth falls from D_PATH in its middle to this at its edges
const D_ASH := 0.12         # Ashlands ground grain depth, with highlights capped at CAP_ASH (G3 critic fix 4)
const CAP_ASH := 0.62
const D_WATER := 0.15
const D_STONE := 0.28
const D_COBBLE := 0.22
const D_WOOD := 0.25
const D_LEAF := 0.25
const D_HERO := 0.30
const D_ENEMY := 0.20

## The real game's palette for textured ground and water (G3, critic fixes 2 to 5). Raw colours, like every tint here.
const PATH_LIGHT := Color("#6E5238")   # trail: warm dry earth, about 1.2 times the grass's luminance (G3 round 2: the Critic's #6B5A40 mixed into the ground made the trail vanish)
const PATH_ASH := Color("#746A60")     # the Ashlands' trail: pale warm grey-brown, about 1.35 times the ground (whose tint is TINT_GRAIN.ashlands), not gold
const WATER_DEEP := Color("#20343A")
const WATER_SHALLOW := Color("#3E6A68")  # only within about 1 m of the shore
const WORLD_FOG := Color("#6E7470")      # the ramp mixes 10% of this into the dark end; one material serves every region
## Ground tints that differ from Land.BIOMES' flat colours when textured (docs/TEXTURE_LOOK.md, G3).
## forest (Greywood): the flat colour renders a saturated emerald (rendered saturation about 0.39) under the region's green ambient;
## this tint is less saturated (hue near the palette's #2F3F2C) at about the luminance Greywood has today (an earlier lighting review).
## ashlands: lifted so the grain (mean a few percent below the flat colour, highlights capped) lands near today's luminance.
## village and meadow: darker (10% and 18%) so a fighter reads at 1.45 times the ground or more in the real duel (flat today: 1.12;
## measured with tools/g3_measure.py).
const TINT_GRAIN := {"forest": Color("#566253"), "ashlands": Color("#605C5B"), "village": Color("#596635"), "meadow": Color("#4A5831"),
	"spa": Color("#596635"), "dale": Color("#476432"), "moor": Color("#5C4A56"),
	"strid": Color("#3C5640"), "brim": Color("#705C34"), "cove": Color("#6C7C6C"), "edge": Color("#4E4654"), "nab": Color("#56603E")}

static var _tex := {}
static var _card_mesh: ArrayMesh
## What this kit's keys start with in the material library.
const K := "tex|"
## Paths loaded so far (for the memory report).
static var loaded := []


static func parse(name: String) -> int:
	var i := NAMES.find(name.to_lower())
	return i if i >= 0 else FLAT


## A texture under res://assets/textures/, or null when the quality level forbids textures (then nothing is
## loaded at all). Cached.
static func tex(rel: String) -> Texture2D:
	if _tex.has(rel):
		return _tex[rel]
	if not Run.quality_allows("textures"):
		return null
	Run.Quality.addon()
	# The release pack holds only what ground and water sample (tools/build.py); the look test's other textures are
	# absent there, and its materials then fall back to flat.
	if not ResourceLoader.exists(DIR + rel + ".png"):
		_tex[rel] = null
		return null
	var t := load(DIR + rel + ".png") as Texture2D
	_tex[rel] = t
	loaded.append(rel)
	return t


## The textures the real game's ground samples are loaded (false when the level forbids textures or the pack lacks them).
static func ground_ready() -> bool:
	return tex("packed/terrain_a") != null and tex("packed/terrain_b") != null


## Likewise for the water (ripple map and the shared terrain_b grain).
static func water_ready() -> bool:
	return tex("packed/ripple") != null and tex("packed/terrain_b") != null


## The palette dictionary of the real game's ground and water materials (one material of each serves every region).
static func world_pal() -> Dictionary:
	if Look.on():  # debug art-direction looks (--look=)
		return {"path": Look.tint(PATH_LIGHT, "ground"), "path_ash": Look.tint(PATH_ASH, "ground"), "mud": Look.tint(Land.SHORE_COLOR, "ground"),
			"fog": WORLD_FOG, "deep": Look.tint(WATER_DEEP, "prop"), "shallow": Look.tint(WATER_SHALLOW, "prop")}
	return {"path": PATH_LIGHT, "path_ash": PATH_ASH, "mud": Land.SHORE_COLOR, "fog": WORLD_FOG, "deep": WATER_DEEP, "shallow": WATER_SHALLOW}


## Today's flat material: albedo colour, or the mesh's vertex colour when `vertex_colour`.
static func flat_mat(color: Color, vertex_colour := false, rough := 0.9, glow := 0.0) -> StandardMaterial3D:
	var key := "flat|%s|%s|%s" % [color.to_html(), vertex_colour, rough]
	return Mats.std({"albedo_color": color, "roughness": rough, "vertex_color_use_as_albedo": vertex_colour}, K + key)


## Raw colour as a vec3: the terrain's convention (today's vertex colours are used as they are).
static func _vec(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## ---- terrain: world-space, four layers by per-vertex weights --------------------------------------------
## Vertex data (build_ground): COLOR.rgb = the biome tint, UV = (path weight, mud weight), UV2 = (forest weight, Ashlands weight).
## GRAIN reads terrain_a and terrain_b twice (two scales) = 4 reads; SOURCE reads grass, forest floor, trail, mud once = 4.


static func _g(name: String) -> Vector3:
	var g: Array = GRADE[name]
	return Vector3(g[0], g[1], g[2])


static func _m(name: String) -> Vector3:
	return _vec(TEX_MEAN[name])


## pal: {path: Color, mud: Color, fog: Color, path_ash: Color (optional)}. The mesh must come from build_ground().
static func terrain(t: int, pal: Dictionary) -> Material:
	var key := "terrain|%d|%s|%s|%s|%s" % [t, pal.path.to_html(), pal.mud.to_html(), pal.fog.to_html(), pal.get("path_ash", pal.path).to_html()]
	if Mats.has(K + key):
		return Mats.peek(K + key)
	var m: Material
	var a: Texture2D = tex("packed/terrain_a") if t == GRAIN else (tex("ground/grass_lush") if t == SOURCE else null)
	if t == FLAT or a == null:
		m = flat_mat(Color.WHITE, true, 0.95)
	else:
		var sm := Mats.fresh_shaded("terrain%d" % t)
		sm.set_shader_parameter("path_col", _vec(pal.path))
		sm.set_shader_parameter("path_ash", _vec(pal.get("path_ash", pal.path)))
		sm.set_shader_parameter("mud_col", _vec(pal.mud))
		sm.set_shader_parameter("fog_col", _vec(pal.fog))
		sm.set_shader_parameter("tile", TILE_GROUND)
		sm.set_shader_parameter("tile2", TILE_GROUND_2)
		if t == GRAIN:
			sm.set_shader_parameter("tex_a", a)
			sm.set_shader_parameter("tex_b", tex("packed/terrain_b"))
			sm.set_shader_parameter("d_base", D_GROUND)
			sm.set_shader_parameter("d_forest", D_FOREST)
			sm.set_shader_parameter("d_path", D_PATH)
			sm.set_shader_parameter("d_path_edge", D_PATH_EDGE)
			sm.set_shader_parameter("d_mud", D_MUD)
			sm.set_shader_parameter("d_ash", D_ASH)
			sm.set_shader_parameter("cap_ash", CAP_ASH)
		else:
			for pair in [["grass", "grass_lush", "ground/"], ["forest", "forest_floor", "ground/"], ["path", "dirt_trail", "ground/"], ["mud", "mud_wetland", "ground/"]]:
				sm.set_shader_parameter("t_" + pair[0], tex(pair[2] + pair[1]))
				sm.set_shader_parameter("m_" + pair[0], _m(pair[1]))
				sm.set_shader_parameter("g_" + pair[0], _g(pair[1]))
		m = sm
	Mats.put(K + key, m)
	return m


## A ground mesh over [origin, origin + size] with n.x by n.y cells. f(x, z) -> [height, tint Color, w_path, w_mud, w_forest, w_ash (optional)].
static func build_ground(origin: Vector2, size: Vector2, n: Vector2i, f: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var step := Vector2(size.x / n.x, size.y / n.y)
	for iz in n.y + 1:
		for ix in n.x + 1:
			var x := origin.x + ix * step.x
			var z := origin.y + iz * step.y
			var r: Array = f.call(x, z)
			st.set_color(r[1])
			st.set_uv(Vector2(r[2], r[3]))
			st.set_uv2(Vector2(r[4], r[5] if r.size() > 5 else 0.0))
			st.add_vertex(Vector3(x, r[0], z))
	for iz in n.y:
		for ix in n.x:
			var a := iz * (n.x + 1) + ix
			for i in [a, a + 1, a + n.x + 1, a + 1, a + n.x + 2, a + n.x + 1]:
				st.add_index(i)
	st.generate_normals()
	return st.commit()


## ---- water: two scrolling samples, deep to shallow by a baked shore factor -----------------------------
## Vertex data (build_water): UV.x = shallow factor 0 (deep) .. 1 (at the shore). No depth or screen texture.


## pal: {deep: Color, shallow: Color, fog: Color}. FLAT is today's translucent plane.
static func water(t: int, pal: Dictionary) -> Material:
	var key := "water|%d|%s|%s" % [t, pal.deep.to_html(), pal.shallow.to_html()]
	if Mats.has(K + key):
		return Mats.peek(K + key)
	var m: Material
	var a: Texture2D = tex("packed/ripple") if t != FLAT else null
	if t == FLAT or a == null:
		m = Mats.fresh({"albedo_color": Color(0.12, 0.32, 0.42, 0.72), "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "metallic": 0.5, "roughness": 0.08})
	else:
		var sm := Mats.fresh_shaded("water%d" % t)
		sm.set_shader_parameter("ripple", a)
		sm.set_shader_parameter("deep_col", _vec(pal.deep))
		sm.set_shader_parameter("shallow_col", _vec(pal.shallow))
		sm.set_shader_parameter("fog_col", _vec(pal.fog))
		sm.set_shader_parameter("tile", TILE_WATER)
		sm.set_shader_parameter("tile2", TILE_WATER_2)
		if t == GRAIN:
			sm.set_shader_parameter("tex_b", tex("packed/terrain_b"))
			sm.set_shader_parameter("d", D_WATER)
		else:
			sm.set_shader_parameter("t_deep", tex("water/water_deep"))
			sm.set_shader_parameter("t_shallow", tex("water/water_shallow"))
			sm.set_shader_parameter("m_deep", _m("water_deep"))
			sm.set_shader_parameter("m_shallow", _m("water_shallow"))
			sm.set_shader_parameter("g_deep", _g("water_deep"))
			sm.set_shader_parameter("g_shallow", _g("water_shallow"))
		m = sm
	Mats.put(K + key, m)
	return m


## A water surface over [origin, origin + size] at height y. f(x, z) -> shallow factor 0..1.
static func build_water(origin: Vector2, size: float, n: int, y: float, f: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := size / n
	for iz in n + 1:
		for ix in n + 1:
			var x := origin.x + ix * step
			var z := origin.y + iz * step
			st.set_uv(Vector2(f.call(x, z), 0.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, y, z))
	for iz in n:
		for ix in n:
			var a := iz * (n + 1) + ix
			for i in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(i)
	return st.commit()


## ---- triplanar solids: walls, wood, bark, canopy ---------------------------------------------------------
## Object-space triplanar (a rotated house keeps its courses level), texture-up = object up. `hard` picks the
## dominant axis (1 read: right for boxes); otherwise three reads blended by the normal (trunks, lathe canopies).


## kind: stone, cobble, planks, bark_dec, bark_pine, leaf_broad, leaf_pine.
const SOLIDS := {
	"stone": {"pack": "packed/build", "mask": Vector4(1, 0, 0, 0), "src": "walls/castle_stone", "key": "castle_stone", "tile": TILE_STONE, "d": D_STONE, "hard": true},
	"cobble": {"pack": "packed/terrain_b", "mask": Vector4(0, 0, 0, 1), "src": "ground/cobblestone", "key": "cobblestone", "tile": TILE_STONE, "d": D_COBBLE, "hard": true},
	"planks": {"pack": "packed/build", "mask": Vector4(0, 1, 0, 0), "src": "wood/planks", "key": "planks", "tile": TILE_PLANKS, "d": D_WOOD, "hard": true},
	"bark_pine": {"pack": "packed/build", "mask": Vector4(0, 0, 1, 0), "src": "bark/bark_pine", "key": "bark_pine", "tile": TILE_BARK, "d": D_WOOD, "hard": false},
	"bark_dec": {"pack": "packed/build", "mask": Vector4(0, 0, 0, 1), "src": "bark/bark_deciduous", "key": "bark_deciduous", "tile": TILE_BARK, "d": D_WOOD, "hard": false},
	"leaf_broad": {"pack": "packed/foliage", "mask": Vector4(1, 0, 0, 0), "src": "foliage/leaf_broadleaf", "key": "leaf_broadleaf", "tile": TILE_LEAF, "d": D_LEAF, "hard": false},
	"leaf_pine": {"pack": "packed/foliage", "mask": Vector4(0, 1, 0, 0), "src": "foliage/leaf_evergreen", "key": "leaf_evergreen", "tile": TILE_LEAF, "d": D_LEAF, "hard": false},
}


## d_scale: the Art Bible's "half d" for kit buildings is passed as 0.5.
static func solid(kind: String, t: int, tint: Color, fog: Color, d_scale := 1.0) -> Material:
	var key := "solid|%s|%d|%s|%s|%s" % [kind, t, tint.to_html(), fog.to_html(), d_scale]
	if Mats.has(K + key):
		return Mats.peek(K + key)
	var def: Dictionary = SOLIDS[kind]
	var m: Material
	var a: Texture2D = tex(def.pack if t == GRAIN else def.src) if t != FLAT else null
	if t == FLAT or a == null:
		m = flat_mat(tint)
	else:
		var sm := Mats.fresh_shaded("tri%d%s" % [t, "h" if def.hard else "b"])
		sm.set_shader_parameter("tex", a)
		sm.set_shader_parameter("tint", _vec(tint))
		sm.set_shader_parameter("fog_col", _vec(fog))
		sm.set_shader_parameter("tile", def.tile)
		if t == GRAIN:
			sm.set_shader_parameter("mask", def.mask)
			sm.set_shader_parameter("d", def.d * d_scale)
		else:
			sm.set_shader_parameter("mean_c", _m(def.key))
			sm.set_shader_parameter("grd", _g(def.key))
		m = sm
	Mats.put(K + key, m)
	return m


## ---- foliage cutout cards: alpha scissor, no blending ----------------------------------------------------


## kind: leaf_broad or leaf_pine. Use on QuadMesh cards (UV 0..1).
static func cards(kind: String, t: int, tint: Color, fog: Color) -> Material:
	var key := "cards|%s|%d|%s" % [kind, t, tint.to_html()]
	if Mats.has(K + key):
		return Mats.peek(K + key)
	var def: Dictionary = SOLIDS[kind]
	var broad := kind == "leaf_broad"
	var m: Material
	var a: Texture2D = tex(def.pack if t == GRAIN else def.src) if t != FLAT else null
	if t == FLAT or a == null:
		m = null
	else:
		var sm := Mats.fresh_shaded("card%d" % t)
		sm.set_shader_parameter("tex", a)
		sm.set_shader_parameter("tint", _vec(tint))
		sm.set_shader_parameter("fog_col", _vec(fog))
		if t == GRAIN:
			sm.set_shader_parameter("lmask", Vector4(1, 0, 0, 0) if broad else Vector4(0, 1, 0, 0))
			sm.set_shader_parameter("amask", Vector4(0, 0, 1, 0) if broad else Vector4(0, 0, 0, 1))
			sm.set_shader_parameter("d", D_LEAF)
		else:
			sm.set_shader_parameter("mean_c", _m(def.key))
			sm.set_shader_parameter("grd", _g(def.key))
		m = sm
	Mats.put(K + key, m)
	return m


## ---- the real game's trees (lane G4a): GRAIN only, one shared material per kind of tree ------------------------
## The tint is the instance colour (MultiMesh) or the baked vertex colour (gatherable trees), so one material serves every tree
## of its kind. Object-space triplanar like solid(); the trunk and canopy grains sit in packed/trees (256 px, four channels).
const TILE_TREE_LEAF := 0.9   # world units per repeat of the canopy grain: smaller than the look test's 1.6, which read as oversized leaves (G3 Critic)
const CARD_SIZE := 1.3        # cutout cards on broadleaf canopies (the look test used 2.0)
const D_BARK_TREE := 0.25
const D_CANOPY_TREE := 0.25
## kind: [trunk/bark mask, canopy mask, node mode]. node_* kinds are the gatherable trees (trunk and crown in one mesh, told apart by colour).
const TREE_KINDS := {
	"bark_dec": [Vector4(0, 1, 0, 0), Vector4(0, 1, 0, 0), 0.0],
	"bark_pine": [Vector4(1, 0, 0, 0), Vector4(1, 0, 0, 0), 0.0],
	"leaf_broad": [Vector4(0, 0, 1, 0), Vector4(0, 0, 1, 0), 0.0],
	"leaf_pine": [Vector4(0, 0, 0, 1), Vector4(0, 0, 0, 1), 0.0],
	"node_oak": [Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), 1.0],
	"node_pine": [Vector4(1, 0, 0, 0), Vector4(0, 0, 0, 1), 1.0],
}


static func trees_ready() -> bool:
	return tex("packed/trees") != null


static func cards_ready() -> bool:
	return tex("packed/foliage") != null




## The shared GRAIN material of a kind of tree (TREE_KINDS), or null when the level forbids textures or the pack lacks them.
static func tree_mat(kind: String) -> Material:
	var key := "tree|" + kind
	if Mats.has(K + key):
		return Mats.peek(K + key)
	var a: Texture2D = tex("packed/trees")
	if a == null:
		return null
	var def: Array = TREE_KINDS[kind]
	var sm := Mats.fresh_shaded("tree")
	sm.set_shader_parameter("tex", a)
	sm.set_shader_parameter("fog_col", _vec(WORLD_FOG))
	sm.set_shader_parameter("mask_a", def[0])
	sm.set_shader_parameter("mask_b", def[1])
	sm.set_shader_parameter("node", def[2])
	var leaf := kind.begins_with("leaf")
	# Whole-mesh kinds use side a only: the canopy kinds put their scale and depth there.
	sm.set_shader_parameter("tile_a", TILE_TREE_LEAF if leaf else TILE_BARK)
	sm.set_shader_parameter("tile_b", TILE_TREE_LEAF)
	sm.set_shader_parameter("d_a", D_CANOPY_TREE if leaf else D_BARK_TREE)
	sm.set_shader_parameter("d_b", D_CANOPY_TREE)
	Mats.put(K + key, sm)
	return sm


## Cutout-card material for broadleaf canopies: the tint is the instance colour. Sampled from packed/foliage (lum R, alpha B).
static func tree_cards_mat() -> Material:
	if Mats.has(K + "tree|cards"):
		return Mats.peek(K + "tree|cards")
	var a: Texture2D = tex("packed/foliage")
	if a == null:
		return null
	var sm := Mats.fresh_shaded("treecard")
	sm.set_shader_parameter("tex", a)
	sm.set_shader_parameter("fog_col", _vec(WORLD_FOG))
	Mats.put(K + "tree|cards", sm)
	return sm


## One mesh of six cards around a broadleaf canopy (shared by every oak; one instance per tree, scaled and turned with it).
static func tree_cards_mesh() -> ArrayMesh:
	if _card_mesh != null:
		return _card_mesh
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var h := CARD_SIZE * 0.5
	for i in 6:
		var a := TAU * i / 6.0
		var r := 2.3
		var y := 3.0 + (i % 3) * 0.6
		var b := Basis(Vector3.UP, atan2(cos(a), sin(a))) * Basis(Vector3.RIGHT, deg_to_rad(-25.0))
		var c := Vector3(cos(a) * r, y, sin(a) * r)
		var base := vs.size()
		for corner in [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]:
			vs.append(c + b * Vector3(corner.x, corner.y, 0))
			ns.append(b * Vector3(0, 0, 1))
			uvs.append(Vector2(corner.x / CARD_SIZE + 0.5, 0.5 - corner.y / CARD_SIZE))
		idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_card_mesh = m
	return m


## ---- fighter armour: palette colour plus a small tiling detail overlay ----------------------------------
## Object-space (rest pose) coordinates, so the overlay rides with each rigid part and does not swim. Keeps the
## fighters' rim and self-light exactly as placeholder_visual.gd's _metal() sets them.


const ARMOUR := {
	"steel": {"mask": Vector4(1, 0, 0, 0), "src": "armour/steel_plate", "key": "steel_plate"},
	"chain": {"mask": Vector4(0, 1, 0, 0), "src": "armour/chainmail", "key": "chainmail"},
	"gambeson": {"mask": Vector4(0, 0, 1, 0), "src": "armour/gambeson", "key": "gambeson"},
}


## A material that replaces a fighter's armour StandardMaterial3D `old` (same colour, metal, rim, self-light).
## kind: steel, chain or gambeson. d: D_HERO or D_ENEMY. Returns `old` unchanged when FLAT or not allowed.
static func armour(kind: String, t: int, old: StandardMaterial3D, d: float, fog: Color) -> Material:
	if t == FLAT:
		return old
	var def: Dictionary = ARMOUR[kind]
	var a: Texture2D = tex("packed/detail" if t == GRAIN else def.src)
	if a == null:
		return old
	var sm := Mats.fresh_shaded("armour%d" % t)
	sm.set_shader_parameter("tex", a)
	sm.set_shader_parameter("base_col", _vec(old.albedo_color))
	sm.set_shader_parameter("emit_col", _vec(old.emission) * old.emission_energy_multiplier)
	sm.set_shader_parameter("fog_col", _vec(fog))
	sm.set_shader_parameter("tile", TILE_ARMOUR)
	sm.set_shader_parameter("metal", old.metallic)
	sm.set_shader_parameter("rough", old.roughness)
	sm.set_shader_parameter("rim_amt", old.rim)
	sm.set_shader_parameter("rim_tint", old.rim_tint)
	if t == GRAIN:
		sm.set_shader_parameter("mask", def.mask)
		sm.set_shader_parameter("d", d)
	else:
		sm.set_shader_parameter("mean_c", _m(def.key))
		sm.set_shader_parameter("grd", _g(def.key))
	return sm


## ---- banner cloth: used once (UV placed), never tiled; sways like the fighters' cloth ------------------


## dark: the heraldry colour (GRAIN: dark end of the ramp; SOURCE: the colour the cloth is graded toward);
## light: Brass (GRAIN only).
static func banner(t: int, dark: Color, light: Color) -> Material:
	var key := "banner|%d|%s|%s" % [t, dark.to_html(), light.to_html()]
	if Mats.has(K + key):
		return Mats.peek(K + key)
	var m: Material
	var a: Texture2D = tex("packed/detail" if t == GRAIN else "cloth/heraldic_cloth") if t != FLAT else null
	if t == FLAT or a == null:
		m = flat_mat(dark, false, 0.9)
	else:
		var sm := Mats.fresh_shaded("banner%d" % t)
		sm.set_shader_parameter("tex", a)
		sm.set_shader_parameter("dark_col", _vec(dark))
		sm.set_shader_parameter("light_col", _vec(light))
		if t == SOURCE:
			sm.set_shader_parameter("mean_c", _m("heraldic_cloth"))
			sm.set_shader_parameter("grd", _g("heraldic_cloth"))
		m = sm
	Mats.put(K + key, m)
	return m


## Free everything cached (the look test calls this when it ends; textures are released with their last user).
static func clear() -> void:
	Mats.release(K)
	_card_mesh = null
	_tex.clear()
	loaded.clear()

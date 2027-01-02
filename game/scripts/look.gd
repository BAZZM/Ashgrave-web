extends RefCounted

const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there (keys `look|...`)

## The art directions as switchable looks (lane B1, docs/art/DIRECTIONS.md). `--look=a` Cinderlight, the direction the
## owner picked (docs/ART_BIBLE.md; lane G1 took it to the whole game), `--look=b` The Ash Ledger, `--look=c` Hearth and
## Hoar (kept as B1 left them). On the web `?look=b` on the page URL does the same. Since Build 22 Cinderlight is the
## default; `--look=classic` (`?look=classic`) gives the look before it, in which every function here returns its input
## (or does nothing). The classic look is kept for one release as a fallback.
## Since Build 26 the default is `--look=cel` (`?look=cel`; `--look=a` gives plain Cinderlight), the ink-and-cel look of the owner's brief of 6 Dec 2026 (docs/ART_BIBLE_CEL.md): it runs on
## Cinderlight's frame (`id()` is "a", `cinder()` true) with its own palette, light and ink line (`cel()`); the shading
## itself is made in mats.gd (`Mats.cel`), so every material the game makes takes it.
##
## What a look changes: the palette of the ground, trees, props and fighters (`tint`), the sky, fog and lights (`env`),
## a fighter's proportions, edge treatment and gear silhouette (`style`, `dress`), ambient effects (`fx`, `tick`),
## the duel HUD's colours and frames (`ui`, `ui_shape`) and the duel camera's framing in a narrow window (`fov`).
## Nothing here loads a texture or any other imported asset.

const NAMES := {"a": "Cinderlight", "b": "The Ash Ledger", "c": "Hearth and Hoar"}
## `--look=classic` (or `?look=classic`): the game as it looked up to Build 21, kept for one release as a fallback.
const CLASSIC := ["classic", "off", "0"]
const EMBER := Color("#FF6A1E")
const BONE := Color("#CFC6B4")
const SOOT := Color("#161417")
const INK := Color("#1B1819")
const PAPER := Color("#D8D0BF")
const OATH_RED := Color("#A3261C")
const HOAR := Color("#7A88A0")
const AMBER := Color("#FFB45E")
## The carried light: energy and reach in metres.
const LAMP := {"a": [2.2, 6.5], "c": [4.5, 13.0]}
## One spot colour per region for the Ash Ledger (the rest of the page is paper and ink).
const SPOT := {"village": Color("#B9893A"), "meadow": Color("#8C9A4A"), "forest": Color("#4F6B4A"), "marsh": Color("#3F7A78"),
	"quarry": Color("#A0603A"), "ruins": Color("#6A6488"), "ashlands": Color("#C4521E"),
	"spa": Color("#B9893A"), "dale": Color("#7A9A4A"), "moor": Color("#7A5E86"),
	"strid": Color("#43654C"), "brim": Color("#D9A441"), "cove": Color("#8796B0"), "edge": Color("#6E5E7E"), "nab": Color("#6F9A46")}

## Cinderlight, hand-set per region (docs/ART_BIBLE.md section 2). ground: the soot the land is made of; shade: canopies and
## whatever stands against the sky; stone: rock and built stone; accent: the one hue the region is allowed besides ember,
## spent on lit things only; fog: the smoke; sky: the cold light of the closed sky there; lift: how much of that light
## reaches the ground (Hearthvale is the one place the fire keeps bright).
const CINDER := {
	"village": {"ground": Color("#5E5843"), "shade": Color("#2A2620"), "stone": Color("#59544C"), "accent": Color("#FFCC66"), "fog": Color("#3E3428"), "sky": Color("#7A746A"), "lift": 1.5},
	"meadow": {"ground": Color("#484A3D"), "shade": Color("#22211E"), "stone": Color("#4A4945"), "accent": Color("#B8A65A"), "fog": Color("#302D29"), "sky": Color("#4C4E56"), "lift": 1.0},
	"forest": {"ground": Color("#30362F"), "shade": Color("#141614"), "stone": Color("#3A3D3A"), "accent": Color("#FF6A1E"), "fog": Color("#1D211E"), "sky": Color("#3A4240"), "lift": 0.85},
	"marsh": {"ground": Color("#353A38"), "shade": Color("#161A1A"), "stone": Color("#3C4140"), "accent": Color("#4FA89A"), "fog": Color("#222B2A"), "sky": Color("#3C4A4A"), "lift": 0.9},
	"quarry": {"ground": Color("#4A4540"), "shade": Color("#1E1C1B"), "stone": Color("#57514B"), "accent": Color("#E0762A"), "fog": Color("#2F2A26"), "sky": Color("#4E4A48"), "lift": 1.0},
	"ruins": {"ground": Color("#3E3F45"), "shade": Color("#18191D"), "stone": Color("#55565E"), "accent": Color("#CFC6B4"), "fog": Color("#24252C"), "sky": Color("#444858"), "lift": 0.95},
	"ashlands": {"ground": Color("#3A3636"), "shade": Color("#120F10"), "stone": Color("#2C2829"), "accent": Color("#FF6A1E"), "fog": Color("#2C1B16"), "sky": Color("#3A3436"), "lift": 0.8},
	"spa": {"ground": Color("#5E5843"), "shade": Color("#2A2620"), "stone": Color("#59544C"), "accent": Color("#FFCC66"), "fog": Color("#3E3428"), "sky": Color("#7A746A"), "lift": 1.5},
	"dale": {"ground": Color("#475040"), "shade": Color("#1F241D"), "stone": Color("#4A4945"), "accent": Color("#9CBA5A"), "fog": Color("#2F312A"), "sky": Color("#505860"), "lift": 1.1},
	"moor": {"ground": Color("#46404A"), "shade": Color("#1D1A20"), "stone": Color("#4A4C55"), "accent": Color("#A884B4"), "fog": Color("#34303A"), "sky": Color("#4E5064"), "lift": 0.95},
	"strid": {"ground": Color("#303C32"), "shade": Color("#131A18"), "stone": Color("#3E4448"), "accent": Color("#6FBF8E"), "fog": Color("#26322F"), "sky": Color("#46545A"), "lift": 0.95},
	"brim": {"ground": Color("#52472F"), "shade": Color("#211E18"), "stone": Color("#454C5C"), "accent": Color("#E8C24A"), "fog": Color("#383123"), "sky": Color("#5C5860"), "lift": 1.1},
	"cove": {"ground": Color("#575E59"), "shade": Color("#1E2628"), "stone": Color("#74787C"), "accent": Color("#A9C4EA"), "fog": Color("#38414C"), "sky": Color("#697486"), "lift": 1.15},
	"edge": {"ground": Color("#423E49"), "shade": Color("#19181D"), "stone": Color("#3F4047"), "accent": Color("#FFB347"), "fog": Color("#3A3842"), "sky": Color("#525462"), "lift": 0.9},
	"nab": {"ground": Color("#4C5440"), "shade": Color("#202420"), "stone": Color("#6A6E6C"), "accent": Color("#B4C86A"), "fog": Color("#343D3C"), "sky": Color("#647282"), "lift": 1.15},
}
## Cinderlight inside the Ashgrave: each tier is the pyre seen through something. stone, the tier's own light, smoke, and
## the flat light in the air. Tier 4 stands open under the lit cloud.
const CINDER_TIERS := {
	1: {"stone": Color("#2B2829"), "light": Color("#FF6A1E"), "fog": Color("#1C1310"), "amb": Color("#3D3234"), "sky_top": Color("#0B0A0C"), "sky_low": Color("#2A1A14")},
	2: {"stone": Color("#1F2729"), "light": Color("#4FC2B0"), "fog": Color("#0D1718"), "amb": Color("#25383A"), "sky_top": Color("#060A0B"), "sky_low": Color("#10201F")},
	3: {"stone": Color("#2B201C"), "light": Color("#FF4A10"), "fog": Color("#26110A"), "amb": Color("#43281F"), "sky_top": Color("#0C0605"), "sky_low": Color("#3A1408")},
	4: {"stone": Color("#3B3C43"), "light": Color("#B9C4DC"), "fog": Color("#23242C"), "amb": Color("#474C5E"), "sky_top": Color("#121116"), "sky_low": Color("#2B2523")},
	5: {"stone": Color("#1B1718"), "light": Color("#FFC46A"), "fog": Color("#2C150C"), "amb": Color("#4C3026"), "sky_top": Color("#0C0607"), "sky_low": Color("#40180A")},
}

## The ink-and-cel look, per region (docs/ART_BIBLE_CEL.md section 10): moonlit greens and blues. ground: the lit tone of
## the land; shade: canopies; stone; fog: the air and the sky's horizon; top: the sky above the horizon band; cloud: the
## cloud shapes; glow: how strongly the tower's spirit fire lights the cloud there.
const CEL := {
	"village": {"ground": Color("#B9B096"), "shade": Color("#2F5A48"), "stone": Color("#6F7C96"), "fog": Color("#7F95BD"), "top": Color("#2B3A6B"), "cloud": Color("#DDE3EA"), "glow": 0.8},
	"meadow": {"ground": Color("#5F7F52"), "shade": Color("#35664A"), "stone": Color("#6F7C96"), "fog": Color("#8FA6C6"), "top": Color("#34477C"), "cloud": Color("#DDE3EA"), "glow": 0.7},
	"forest": {"ground": Color("#43654C"), "shade": Color("#1F4A44"), "stone": Color("#6C7C99"), "fog": Color("#5C7F95"), "top": Color("#1F2C57"), "cloud": Color("#8FA3C4"), "glow": 0.6},
	"marsh": {"ground": Color("#4F7268"), "shade": Color("#24504C"), "stone": Color("#6C7C99"), "fog": Color("#6B8F9B"), "top": Color("#233560"), "cloud": Color("#9FB4C8"), "glow": 0.6},
	"quarry": {"ground": Color("#76829B"), "shade": Color("#2F5A48"), "stone": Color("#69768F"), "fog": Color("#8B9FC2"), "top": Color("#2B3A6B"), "cloud": Color("#DDE3EA"), "glow": 0.8},
	"ruins": {"ground": Color("#64786F"), "shade": Color("#2A4F48"), "stone": Color("#7C89A3"), "fog": Color("#7F8FB5"), "top": Color("#2A2F62"), "cloud": Color("#C3CBE0"), "glow": 0.8},
	"ashlands": {"ground": Color("#5A5478"), "shade": Color("#231D42"), "stone": Color("#463F6B"), "fog": Color("#5B4C86"), "top": Color("#1D1740"), "cloud": Color("#8C6BC8"), "glow": 1.3},
	"spa": {"ground": Color("#B9B096"), "shade": Color("#2F5A48"), "stone": Color("#6F7C96"), "fog": Color("#7F95BD"), "top": Color("#2B3A6B"), "cloud": Color("#DDE3EA"), "glow": 0.8},
	"dale": {"ground": Color("#5E9156"), "shade": Color("#2F7048"), "stone": Color("#69768F"), "fog": Color("#93B0C2"), "top": Color("#34477C"), "cloud": Color("#EFE7D2"), "glow": 0.6},
	"moor": {"ground": Color("#7A5E86"), "shade": Color("#43654C"), "stone": Color("#69768F"), "fog": Color("#8F8AA8"), "top": Color("#2C3557"), "cloud": Color("#EFE7D2"), "glow": 0.6},
	"strid": {"ground": Color("#43654C"), "shade": Color("#23443E"), "stone": Color("#69768F"), "fog": Color("#849EA0"), "top": Color("#2C3557"), "cloud": Color("#EFE7D2"), "glow": 0.6},
	"brim": {"ground": Color("#9C8146"), "shade": Color("#43654C"), "stone": Color("#69768F"), "fog": Color("#B3A584"), "top": Color("#2C3557"), "cloud": Color("#EFE7D2"), "glow": 0.7},
	"cove": {"ground": Color("#AFC0AC"), "shade": Color("#3D6658"), "stone": Color("#C9CBC2"), "fog": Color("#AEBCCD"), "top": Color("#3A466C"), "cloud": Color("#EFE7D2"), "glow": 0.7},
	"edge": {"ground": Color("#6E5E7E"), "shade": Color("#2E3A46"), "stone": Color("#4C5060"), "fog": Color("#8E8C98"), "top": Color("#2C3048"), "cloud": Color("#C9C8D2"), "glow": 0.6},
	"nab": {"ground": Color("#7C9A4E"), "shade": Color("#356650"), "stone": Color("#BFC2BA"), "fog": Color("#A2B9CC"), "top": Color("#37497A"), "cloud": Color("#EFE7D2"), "glow": 0.6},
}
## Kit keys with a colour of their own in the cel look: paper-pale walls between indigo timber, under indigo tiles.
const CEL_KIT := {"plaster": Color("#DDD3BA"), "wood": Color("#232A47"), "thatch": Color("#3B4A78"), "bark_solo": Color("#2A2F45"),
	"goldtrim": Color("#D9A441")}
## The tower in the cel look: each tier's stone, its own light (lanterns are amber; the Sumps and the top burn with spirit
## fire; the Roost has the moon), the air, the shadow's light and the sky.
const CEL_TIERS := {
	1: {"stone": Color("#69768F"), "light": Color("#FFB347"), "fog": Color("#1E2542"), "amb": Color("#AEB9D0"), "sky_top": Color("#0D0F1A"), "sky_low": Color("#2C3557")},
	2: {"stone": Color("#5B7080"), "light": Color("#3FE0B0"), "fog": Color("#17303C"), "amb": Color("#A2BCC4"), "sky_top": Color("#0D0F1A"), "sky_low": Color("#234250")},
	3: {"stone": Color("#5E6078"), "light": Color("#FFB347"), "fog": Color("#2E2844"), "amb": Color("#B5AEC4"), "sky_top": Color("#0D0F1A"), "sky_low": Color("#4A3558")},
	4: {"stone": Color("#8593AE"), "light": Color("#EFE7D2"), "fog": Color("#7F95BD"), "amb": Color("#B4C0D6"), "sky_top": Color("#2B3A6B"), "sky_low": Color("#8FA6C6")},
	5: {"stone": Color("#4C5272"), "light": Color("#3FE0B0"), "fog": Color("#1C2A48"), "amb": Color("#A4B6CC"), "sky_top": Color("#0D0F1A"), "sky_low": Color("#1F4A58")},
}
## The light of the cel look (section 4): the key, from the upper left of the frame, and the shadow's light; lit tone is
## albedo x (AMB + KEY), shadow tone albedo x AMB, so bone in shadow is about ash grey and ash grey about deep ash.
const CEL_KEY := 0.3
const CEL_AMB := 0.31
## The web renderer lights a directional light without shadows (Safe, where shadows are off) about 3.7 times dimmer than
## the same light with them (measured on the ground, walls and figures, docs/ART_BIBLE_CEL.md section 4): the key is
## raised by that much when it casts none, so Safe has the same two tones as Full.
const CEL_UNSHADOWED := 3.7

static var _read := false
static var _cel := false
static var _id := ""
static var _nodes := {}
static var _a_fog := Color("#302D29")
## The far land under the horizon, where the built ground ends: the region's ground, a little into its air (SKY_CEL).
static var _a_below := Color("#5F7F52")
static var _a_sky := Color("#4C4E56")
static var _a_lift := 1.0
static var _a_first := true
static var _a_mist := 0.0
static var _focus := 0.0
static var _touch := -1
static var _hand := -1
static var _held := {}
static var _touch_at := -100000
static var _focus_set := -1.0


static func id() -> String:
	if not _read:
		_read = true
		var want := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--look="):
				want = a.trim_prefix("--look=")
		if want == "" and OS.has_feature("web"):
			var q: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('look') || ''", true)
			if q is String:
				want = q
		# Build 22: Cinderlight is the game. The look before it stays for one release as a fallback.
		_id = "" if want in CLASSIC else (want if NAMES.has(want) else "a")
		# The ink-and-cel look (docs/ART_BIBLE_CEL.md) is built on Cinderlight's frame (its cameras, villagers, tiers,
		# column and ash) with its own palette, light and line: `cel()` says which.
		_cel = Mats.cel()
		if _cel:
			# Shadows with a hard edge: the shadow is the second tone, not a blur (and the hard filter is the cheapest).
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	return _id


static func on() -> bool:
	return id() != ""


## Cinderlight, the picked direction.
static func cinder() -> bool:
	return id() == "a"


## The ink-and-cel look (the default since Build 26; `--look=cel`, `?look=cel`; docs/ART_BIBLE_CEL.md). `cinder()` is true in it too.
static func cel() -> bool:
	id()
	return _cel


## Safe quality (the phone): the look keeps its colours, lights and sky and drops what costs draws or particles.
static func lean() -> bool:
	return not Run.quality_allows("textures")


## A hand-held device: a touch screen that is the main pointer (a phone, a tablet). Fixed for the session; what a figure
## may cost goes by this (RigVisual's relief finish), not by which controls are showing.
static func handheld() -> bool:
	if _hand < 0:
		# Off the web only a phone build is one (is_touchscreen_available() is true on every desktop: see Run._handheld).
		_hand = 1 if OS.has_feature("mobile") else 0
		if OS.has_feature("web"):
			# A desktop browser can report touch events without a touch screen; ask what the main pointer is.
			var v: Variant = JavaScriptBridge.eval("(navigator.maxTouchPoints > 0 && matchMedia('(pointer: coarse)').matches) ? 1 : 0", true)
			_hand = int(v) if (v is int or v is float) else 0
	return _hand == 1


## Whether to draw thumb controls. A look starts with them on a hand-held device and without them on a desktop (mouse and
## keyboard first), and then follows the hands (saw): a touch-screen laptop or a tablet with a keyboard gets the thumb
## controls at the first touch and the desktop layout back when the mouse or a key is used.
static func touch() -> bool:
	if not on():
		return true
	if _touch < 0:
		_touch = 1 if handheld() else 0
	return _touch == 1


## How far in from each side of the screen (in HUD units) an iPhone's camera cut-out reaches when it is held sideways; 0
## everywhere else. The page measures it (index.html, __ag.side); world_hud.gd asks again twice a second.
static var side := 0.0


static func measure_side(width: float) -> void:
	if OS.has_feature("web") and handheld():
		var v: Variant = JavaScriptBridge.eval("(window.__ag && window.__ag.side) ? window.__ag.side() : 0", true)
		side = width * clampf(float(v), 0.0, 0.12) if v is float or v is int else 0.0


## ---- The gamepad (desk_pad.gd, the desktop build): its buttons reach the HUDs as keys, marked as coming from PAD_DEVICE,
## and while it is the last thing used the prompts name its buttons.
const PAD_DEVICE := 44
const PAD_KEYS := {"E": "X", "SPACE": "A", "SHIFT": "B", "I": "Y", "M": "LB", "K": "RB", "J": "L3", "B": "R3", "X": "LT", "C": "D-pad up", "H": "D-pad left",
	"R": "RT", "T": "D-pad right", "N": "D-pad down", "ESC": "B", "WASD": "Left stick"}
static var _pad := false
static var _pad_at := -10000
static var pad_to := Vector2.INF  # where the pad last put the mouse cursor


static func pad() -> bool:
	return _pad


static func pad_used() -> void:
	_pad = true
	_pad_at = Time.get_ticks_msec()
	if _held.is_empty():
		_touch = 0


## The name of a key, or of the pad's button for it.
static func key(k: String) -> String:
	return PAD_KEYS.get(k, k) if _pad else k


## Words with their keys in braces: "Press {C} to found a clan".
static func keyed(text: String) -> String:
	for k: String in PAD_KEYS:
		text = text.replace("{%s}" % k, key(k))
	return text


## Every input event, from the HUDs' _input (before they act on it, so a first touch already lands on the thumb layout).
## A real touch turns the thumb controls on. A key press or the mouse moving turns them off, but not while a finger is
## down nor in the second after a touch (a browser may follow a touch with mouse events of its own). A mouse button
## changes nothing: the press that follows must land on the layout it was aimed at. Events the engine makes up (a touch
## from the mouse, the mouse from a touch) are told by their device and ignored.
static func saw(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.device == PAD_DEVICE:
		pad_used()
		return
	# The pad moves the mouse cursor too, and the engine reports that as the mouse's own a moment later (after a slow frame,
	# later than any set time): told by its place.
	if _pad and event is InputEventMouseMotion and event.position.distance_to(pad_to) < 3.0:
		return
	if event is InputEventKey or event is InputEventScreenTouch or event is InputEventMouse and Time.get_ticks_msec() - _pad_at > 400:
		_pad = false
	if event is InputEventScreenTouch:
		if event.pressed:
			_held[event.index] = true
		else:
			_held.erase(event.index)
		_touch = 1
		_touch_at = Time.get_ticks_msec()
	elif event is InputEventScreenDrag:
		_touch = 1
		_touch_at = Time.get_ticks_msec()
	elif (event is InputEventKey and event.pressed) or event is InputEventMouseMotion:
		if _held.is_empty() and Time.get_ticks_msec() - _touch_at > 1000:
			_touch = 0


## A prompt's wording for the device: on a desktop (no touch screen) "tap" reads "click". Call it on the game's own
## prompts only, never on a player's or a quest's text.
static func tap(text: String) -> String:
	if touch():
		return text
	if _pad:
		return text.replace("Tap outside to close", "B closes").replace("Tap to close", "B closes").replace("TAP TO", "PRESS A TO").replace("Tap to", "Press A to").replace("Tap", "Pick").replace(" tap ", " pick ")
	return text.replace("TAP", "CLICK").replace("Tap", "Click").replace(" tap ", " click ")


## Textured ground and trees are kept in Cinderlight and Hearth and Hoar; the Ash Ledger is flat colour only.
static func flat_world() -> bool:
	return id() == "b" or cel()


# ---------------------------------------------------------------- palette

## The colour a look gives a surface. `kind`: "ground", "leaf", "bark", "stone", "prop", "glow" (emissive),
## "body" / "accent" (a fighter's armour and identity colour; `hero` tells the heir from everyone else).
static func tint(c: Color, kind: String, hero := false, biome := "") -> Color:
	match id():
		"a":
			if _cel:
				return _tint_cel(c, kind, hero, biome)
			return _tint_a(c, kind, hero, biome)
		"b":
			return _tint_b(c, kind, hero, biome)
		"c":
			return _tint_c(c, kind, hero)
	return c


static func _hsv(c: Color, s_mul: float, v_mul: float) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * s_mul, 0.0, 1.0), clampf(c.v * v_mul, 0.0, 1.0), c.a)


## Cinderlight: a soot-grey world; only fire keeps its colour. With a region, the hand-set palette of CINDER.
static func _tint_a(c: Color, kind: String, hero: bool, biome := "") -> Color:
	var pal: Dictionary = CINDER.get(biome, {})
	match kind:
		"glow":
			return Color.from_hsv(0.055, 0.9, maxf(c.v, 0.9), c.a)
		"ground":
			if pal.is_empty():
				return _hsv(c, 0.28, 0.82).lerp(Color("#2E2B2E"), 0.2)
			# The region's soot, carrying how much lighter or darker today's colour is than the region's own (roads, shores).
			var base: Color = Land.BIOMES[biome].ground
			var g: Color = pal.ground
			var k := clampf(c.get_luminance() / maxf(base.get_luminance(), 0.01), 0.7, 1.45)
			var o := Color(g.r * k, g.g * k, g.b * k, c.a)
			return o.lerp(_hsv(c, 0.3, 0.8), 0.2 if k > 1.08 else 0.0)
		"leaf":
			if pal.is_empty():
				return _hsv(c, 0.3, 0.42).lerp(Color("#1E1C20"), 0.3)
			var sh: Color = pal.shade
			return sh.lerp(_hsv(c, 0.3, 0.42), 0.35).lerp(pal.accent, 0.1 if biome in ["meadow", "marsh"] else 0.0)
		"bark":
			if pal.is_empty():
				return _hsv(c, 0.3, 0.5)
			return (pal.shade as Color).lerp(_hsv(c, 0.3, 0.5), 0.5)
		"stone":
			if pal.is_empty():
				return _hsv(c, 0.25, 0.62)
			var st: Color = pal.stone
			return st.lerp(_hsv(c, 0.2, 0.62), 0.35)
		"body":
			return Color("#45434A") if hero else _hsv(c, 0.25, 0.72)
		"accent":
			return Color("#B8401C") if hero else _hsv(c, 0.35, 0.6).lerp(BONE, 0.25)
	return _hsv(c, 0.25, 0.62)


## BOOOKINESS in the cel look: a region's colour taken `dk` toward `dark` at level 0 and `lk` toward `light` at level 3
## (Land.heal); Ballusbag and anything outside the regions keep their own.
static func _booky(c: Color, b: String, dark: Color, dk: float, light: Color, lk: float) -> Color:
	if not Land.HEAL.has(b):
		return c
	var h := Land.heal(b)
	return c.lerp(dark, dk * (1.0 - h)).lerp(light, lk * h)


## The ink-and-cel look: the region's greys (CEL); props keep only their luminance, a strong red its blood, a light its ember.
static func _tint_cel(c: Color, kind: String, hero: bool, biome := "") -> Color:
	var pal: Dictionary = CEL.get(biome, {})
	match kind:
		"glow":
			return Mats.CEL_EMBER
		"ground":
			if pal.is_empty():
				return Mats.cel_grey(clampf(c.get_luminance() * 1.6, 0.0, 0.88))
			# Roads and shores keep how much lighter or darker they are than the region's own ground.
			var base: Color = Land.healed(biome, Land.BIOMES[biome].ground)
			var g: Color = _booky(pal.ground, biome, Color("#33405C"), 0.2, Color("#A9C27A"), 0.3)
			var k := clampf(c.get_luminance() / maxf(base.get_luminance(), 0.01), 0.7, 1.3)
			# Trodden and wet ground is lighter or darker, and a road turns to pale earth.
			var road := Color(g.r * k, g.g * k, g.b * k)
			return road.lerp(Color("#C9BFA2"), 0.5) if k > 1.04 else road
		"leaf":
			return _booky(pal.get("shade", Color("#2F5A48")), biome, Color("#23305A"), 0.25, Color("#6FA35A"), 0.35)
		"bark":
			return Color("#33364F") if biome != "ashlands" and biome != "forest" else Mats.CEL_INK
		"stone":
			return pal.get("stone", Mats.CEL_ASH)
		"body":
			return Mats.CEL_DEEP if hero else Mats.cel_grey(c.get_luminance())
		"accent":
			return Mats.CEL_EMBER if hero else Mats.CEL_BLOOD
	return Mats.cel_color(c)


## The Ash Ledger: paper, ink and one spot colour.
static func _tint_b(c: Color, kind: String, hero: bool, biome: String) -> Color:
	var spot: Color = SPOT.get(biome, Color.from_hsv(c.h, 0.5, 0.6))
	match kind:
		"glow":
			return Color("#D9481E")
		"ground":
			# Paper carrying a wash of the region's spot colour; roads and shores stay as lighter and darker paper.
			return PAPER.lerp(Color.from_hsv(c.h, clampf(c.s * 0.6, 0.0, 0.35), 0.74), 0.5).lerp(spot, 0.2).darkened(clampf((0.5 - c.v) * 0.5, 0.0, 0.2))
		"leaf":
			return Color.from_hsv(c.h, clampf(c.s * 0.75, 0.0, 0.5), 0.42 + c.v * 0.25)
		"bark":
			return Color("#2B2624")
		"stone":
			return Color.from_hsv(c.h, 0.05, 0.38 + c.v * 0.35)
		"body":
			return Color("#3B3736") if hero else Color.from_hsv(c.h, clampf(c.s * 0.3, 0.0, 0.2), 0.3 + c.v * 0.25)
		"accent":
			return OATH_RED if hero else Color.from_hsv(c.h, clampf(c.s * 0.7, 0.0, 0.6), 0.5 + c.v * 0.2)
	return Color.from_hsv(c.h, clampf(c.s * 0.4, 0.0, 0.3), 0.22 + c.v * 0.6)


## Hearth and Hoar: the world outside the fire's reach is cold and pale; warmth is carried.
static func _tint_c(c: Color, kind: String, hero: bool) -> Color:
	match kind:
		"glow":
			return Color.from_hsv(0.085, 0.75, 1.0, c.a)
		"ground":
			return _hsv(c, 0.5, 0.95).lerp(HOAR * 0.62, 0.42)
		"leaf":
			return _hsv(c, 0.55, 0.8).lerp(Color("#3E4C5E"), 0.35)
		"bark":
			return _hsv(c, 0.5, 0.7).lerp(Color("#2C2F3A"), 0.3)
		"body":
			return Color("#7A6A5A") if hero else _hsv(c, 0.35, 0.85).lerp(Color("#8494AA"), 0.45)
		"accent":
			return Color("#D07A2A") if hero else _hsv(c, 0.5, 0.9).lerp(Color("#9FC0E0"), 0.45)
	return _hsv(c, 0.5, 0.85).lerp(HOAR * 0.8, 0.35)


## The kind of surface behind a material key of `overworld_kit.gd` `mat()`.
static func kit_tint(key: String, c: Color, glow: float) -> Color:
	if not on():
		return c
	if _cel and key in ["pyre", "ashglow"]:
		return Mats.CEL_SPIRIT
	if glow >= 1.0 or key in ["fire", "pyre", "window", "ashglow"]:
		return tint(c, "glow")
	if key == "tower" or key == "ashbark":
		return {"a": Mats.CEL_INK if _cel else Color("#0C0B0D"), "b": INK, "c": Color("#14161C")} [id()]
	if _cel and CEL_KIT.has(key):
		return CEL_KIT[key]
	if key.begins_with("stone") or key == "anvil":
		return tint(c, "stone")
	if key in ["wood", "bark_solo", "thatch"]:
		return tint(c, "bark") if id() != "b" else Color("#4A403A") if key == "thatch" else Color("#352E2A")
	return tint(c, "prop")


## A material from `overworld_kit.gd` `mat()` after it is made: toon bands and an ink line in the Ash Ledger.
static func kit_finish(key: String, m: StandardMaterial3D) -> void:
	if id() != "b":
		return
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	if key != "ground" and not m.emission_enabled:
		m.next_pass = outline(0.05, 10.0)


# ---------------------------------------------------------------- shaders

# The programs' sources are in mats.gd.

## The Ash Ledger's ink line: the mesh again, pushed out along its normals, back faces only. The width grows with
## distance (up to `far_k` times) so the line stays about as thick on screen.
static func outline(width: float, far_k: float) -> ShaderMaterial:
	return Mats.shaded("outline", {"ink": INK, "width": width, "far_k": far_k}, "look|outline|%.3f|%.1f" % [width, far_k])


## Cinderlight's edge: every fighter is edged in ember light on the side that faces the pyre.
static func ember_rim() -> ShaderMaterial:
	return Mats.shaded("rim", {}, "look|rim")


## Hearth and Hoar: hoar frost settles on whatever faces up; warm light melts it (it fades inside the lantern's reach).
static func hoar_cap() -> ShaderMaterial:
	return Mats.shaded("hoar", {}, "look|hoar")


# ---------------------------------------------------------------- sky, fog and light (the land)

## Called at the end of `OverworldSky._apply_light`, which has just set today's values.
static func env(sky: Node) -> void:
	if not on():
		return
	var e: Environment = sky._env
	var sun: DirectionalLight3D = sky._sun
	var ow: Node3D = sky.ow
	var bio: Dictionary = Land.BIOMES[ow._biome if ow._biome != "" else "village"]
	if not _nodes.has("sky") or e.sky.sky_material != _nodes.sky:
		var sm := Mats.fresh_shaded("sky")  # its own: `env` sets it every frame
		e.sky.sky_material = sm
		_nodes["sky"] = sm
		_nodes["sky_sig"] = ""
	var sm2: ShaderMaterial = _nodes.sky
	var hero: Vector3 = ow.hero_pos
	var to_tower := Vector3(Land.TOWER.x - hero.x, 0.0, Land.TOWER.y - hero.z)
	var dist := to_tower.length()
	var tdir := to_tower.normalized() if dist > 1.0 else Vector3(0, 0, -1)
	var near := clampf(1.0 - dist / 420.0, 0.15, 1.0)  # how strongly the pyre is felt here
	var p := {}
	match "cel" if _cel else id():
		"cel":
			p = _env_cel(e, sun, ow, tdir, near)
		"a":
			# The region's smoke and skylight ease in as the heir crosses a border (at once on the first frame).
			var pal: Dictionary = CINDER[ow._biome if CINDER.has(ow._biome) else "village"]
			var kk := 1.0 if _a_first else 0.04
			_a_first = false
			_a_fog = _a_fog.lerp(pal.fog, kk)
			_a_sky = _a_sky.lerp(pal.sky, kk)
			_a_lift = lerpf(_a_lift, float(pal.lift), kk)
			sun.light_color = Color("#A9B4CC").lerp(_a_sky, 0.35)
			sun.light_energy *= 0.62 * _a_lift
			sun.rotation_degrees.x = -62.0
			e.ambient_light_color = _a_sky
			e.ambient_light_energy *= 1.0 * _a_lift
			var fog := _a_fog.lerp(Color("#5A2E1A"), 0.25 * near)
			e.fog_light_color = fog
			e.fog_density = 0.009
			e.fog_sky_affect = 0.12
			p = {"top": Color("#121116"), "horizon": fog, "glow": Color("#FF5A14"), "glow_dir": (tdir + Vector3(0, 0.16, 0)).normalized(),
				"glow_power": 9.0, "glow_amount": 0.2 + 0.85 * pow(near, 1.5), "cloud": Color("#241F23").lerp(_a_sky, 0.25), "cloud_amount": 0.8}
		"b":
			sun.light_color = Color("#FFF7EA")
			sun.light_energy = 0.6
			sun.rotation_degrees.x = -48.0
			e.ambient_light_color = Color("#B9B2A6")
			e.ambient_light_energy = 0.72
			e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			var paper := PAPER.lerp(SPOT.get(ow._biome, PAPER), 0.07)
			e.fog_light_color = paper
			e.fog_density = 0.0055
			e.fog_sky_affect = 0.0
			p = {"top": paper.darkened(0.1), "horizon": paper, "glow": Color("#B8451E"), "glow_dir": (tdir + Vector3(0, 0.1, 0)).normalized(),
				"glow_power": 40.0, "glow_amount": 0.25 * near, "cloud": Color("#8E8880"), "cloud_amount": 0.32}
		"c":
			sun.light_color = Color("#8EA4CE")
			sun.light_energy *= 0.95
			sun.rotation_degrees.x = -38.0
			e.ambient_light_color = Color("#566684")
			e.ambient_light_energy *= 0.85
			var fog_c := Color("#6C7A94").lerp((bio.fog as Color), 0.2) * 0.72
			fog_c.a = 1.0
			e.fog_light_color = fog_c
			e.fog_density = 0.0085
			e.fog_sky_affect = 0.1
			p = {"top": Color("#1E2538"), "horizon": fog_c, "glow": Color("#FFA050"), "glow_dir": (tdir + Vector3(0, 0.3, 0)).normalized(),
				"glow_power": 24.0, "glow_amount": 0.5 + 0.7 * near, "cloud": Color("#3A435A"), "cloud_amount": 0.8}
	if _cel:
		_sky_art(sky, ow._biome, p)
		if Run.Quality.land():  # the hour's light over it all (game/land/hours_light.gd)
			if _hours == null:
				_hours = load("res://land/hours_light.gd")
			_hours.tint(sky, p)
	# The sky is only redrawn when a value changes by a visible amount (each change rebuilds its reflection map).
	# During a painting's fade the steps are 1/40 of the way (about 12 redraws a second at most).
	var sig := "%s|%.2f|%.2f|%.1f|%s|%s|%s|%d|%d|%s|%.2f" % [ow._biome, tdir.x, tdir.z, near * 10.0, (p.horizon as Color).to_html(),
		_sky_file, _sky_next_file, roundi(float(p.get("pano_on", 0.0)) * 40.0), roundi(float(p.get("pano_mix", 0.0)) * 40.0),
		(p.get("grade_hi", Color.WHITE) as Color).to_html(), float(p.get("grade_k", 0.0))]
	if sig != _nodes.sky_sig:
		_nodes.sky_sig = sig
		for k in p:
			sm2.set_shader_parameter(k, p[k])
	var pyre: DirectionalLight3D = _nodes.get("pyre")
	if pyre != null and is_instance_valid(pyre):
		# Light travelling from the tower's crown toward the hero, low over the land.
		pyre.look_at_from_position(Vector3.ZERO, -tdir + Vector3(0, -0.2, 0))
		pyre.light_energy = (0.15 + 1.1 * near * near) if id() == "a" else 0.18 + 0.25 * near
	if Mats.has("look|rim"):
		(Mats.peek("look|rim") as ShaderMaterial).set_shader_parameter("pyre_dir", (tdir + Vector3(0, 0.25, 0)).normalized())


## The cel look's sky, air and light on the land: one key light from the upper left of the frame (it turns with the
## camera, so it is the same light in every shot), a flat shadow light, the region's ash in the air.
static var _land_art: GDScript
static var _hours: GDScript
static func _env_cel(e: Environment, sun: DirectionalLight3D, ow: Node3D, tdir: Vector3, near: float) -> Dictionary:
	var b: String = ow._biome if CEL.has(ow._biome) else "village"
	var pal: Dictionary = CEL[b]
	var kk := 1.0 if _a_first else 0.04
	_a_first = false
	# BOOOKINESS: a booky region's air is dim and violet, as if haunted; a calm one's light and clear.
	var h := Land.heal(b) if Land.HEAL.has(b) else 0.5
	var smoke := Color("#4B4680")
	if not lean() and Run.Quality.addon():
		if _land_art == null:
			_land_art = load("res://scripts/overworld_dress.gd")
		smoke = _land_art.SMOKE.get(b, smoke)
	_a_fog = _a_fog.lerp(_booky(pal.fog, b, smoke, 0.45, Color("#C4D6EC"), 0.4), kk)
	_a_sky = _a_sky.lerp(_booky(pal.top, b, Color("#17123A"), 0.5, Color("#4A6FB0"), 0.35), kk)
	_a_below = _a_below.lerp((pal.ground as Color).lerp(_a_fog, 0.22), kk)
	_a_lift = lerpf(_a_lift, float(pal.glow) * (1.5 - h), kk)
	sun.light_color = Color.WHITE
	_key_at(sun, ow.get_viewport().get_camera_3d())
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = CEL_AMB
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED  # see _indoors_cel
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.fog_light_color = _a_fog
	e.fog_density = lerpf(0.008, 0.0025, h) if Land.HEAL.has(b) else 0.0042
	if b == "moor":
		e.fog_density = maxf(e.fog_density, 0.006)  # the moor stays misty however calm it gets
	if b == "strid":
		e.fog_density = maxf(e.fog_density, 0.006)  # river mist off the Wharr
	if b == "edge" or _a_mist > 0.001:
		# The Wuthering (docs/HOWARTH.md): thick on the moor of Howarth Edge, drawn back where a lantern is lit.
		var deep: bool = b == "edge" and not Land.edge_lit(Vector2(ow.hero_pos.x, ow.hero_pos.z), Run.data.get("edge_lamps", []))
		_a_mist = lerpf(_a_mist, 0.065 if deep else (0.011 if b == "edge" else 0.0), 0.03)
		e.fog_density = maxf(e.fog_density, _a_mist)
	# In the thick of it the sky goes too: nothing to steer by but the lanterns.
	e.fog_sky_affect = clampf((_a_mist - 0.011) * 24.0, 0.0, 0.92)
	return {"top": _a_sky, "horizon": _a_fog, "below": _a_below, "glow": Mats.CEL_SPIRIT, "moon_dir": MOON_DIR, "moon_on": 1.0, "glow_dir": (tdir + Vector3(0, 0.16, 0)).normalized(),
		"glow_power": 10.0, "glow_amount": _a_lift * (0.3 + 0.9 * pow(near, 1.5)), "cloud_amount": 0.85,
		"cloud": _booky(pal.cloud, b, Color("#5B4A8C"), 0.5, Color("#F2F5FA"), 0.6)}


## The cel look's painted skies (docs/ART_BIBLE_CEL.md, section 9): which place painting is wrapped round the horizon
## in each region, the flat sky colour above it (about its top rows' tone) and how high the painting reaches. The files are
## in the site's art/ folder, outside the pack (fetched the first time a region is seen, like the cutscene stills); a file
## that does not arrive and the Safe level (which fetches and holds nothing) keep the drawn sky.
## 13 Dec 2026 (owner): a painting in every region, cross-faded on entering one. All are greys, graded by the region's
## level (`_sky_grade`): haunted violet while booky, moonlit blue when calmed. All are drawn in the theme by
## tools/sky_ninja.py (29 Dec 2026), which prints the tone of a strip's top rows: that is its `top` here.
const SKY_ART := {
	"ashlands": {"file": "sky_ashlands", "top": Color("#545454"), "h": 0.5},
	"village": {"file": "sky_village", "top": Color("#6E6E6D"), "h": 0.5},
	"meadow": {"file": "sky_meadow", "top": Color("#8B8B8B"), "h": 0.5},
	"forest": {"file": "sky_forest", "top": Color("#484746"), "h": 0.5},
	"marsh": {"file": "sky_marsh", "top": Color("#878787"), "h": 0.5},
	"quarry": {"file": "sky_quarry", "top": Color("#828282"), "h": 0.5},
	"ruins": {"file": "sky_ruins", "top": Color("#8C8C8C"), "h": 0.5},
	# The east land borrows, but for the moor; on the desktop tier SKY_DESK below has its own for most of the rest.
	"spa": {"file": "sky_village", "top": Color("#6E6E6D"), "h": 0.5},
	"dale": {"file": "sky_meadow", "top": Color("#8B8B8B"), "h": 0.5},
	"moor": {"file": "sky_moor", "top": Color("#828282"), "h": 0.5},
	"strid": {"file": "sky_ruins", "top": Color("#8C8C8C"), "h": 0.5},
	"brim": {"file": "sky_meadow", "top": Color("#8B8B8B"), "h": 0.5},  # Wharrdale's, next door: no third painting in memory
	"cove": {"file": "sky_meadow", "top": Color("#8B8B8B"), "h": 0.5},  # the same painting as Wharrdale's and Brimstone's
	"edge": {"file": "sky_moor", "top": Color("#828282"), "h": 0.5},  # the moor's own: it runs on south
	"nab": {"file": "sky_meadow", "top": Color("#8B8B8B"), "h": 0.5},  # Brimstone's, next door
}
## Paintings the desktop tier alone has (it is where Run.Quality.land() is true): a phone keeps the borrowed one above,
## which its neighbour has loaded already, so it fetches and decodes nothing more. Neighbours share one here too
## (brim, cove and nab). Three do meet at two corners (strid, dale, cove; moor, dale, brim), as in the old land, but
## `_sky_art` never holds more than two textures (1024 x 384, about 1.5 MB each): a third waits for the fade to end.
const SKY_DESK := {
	"strid": {"file": "sky_strid", "top": Color("#6E6E6D"), "h": 0.5},
	"brim": {"file": "sky_brim", "top": Color("#8E8E8E"), "h": 0.5},
	"cove": {"file": "sky_brim", "top": Color("#8E8E8E"), "h": 0.5},
	"nab": {"file": "sky_brim", "top": Color("#8E8E8E"), "h": 0.5},
}
const SKY_STREAM := "art/"
## Where the moon stands: over the north-west, beside the tower as the road from town sees it.
const MOON_DIR := Vector3(-0.27, 0.26, -0.92)
## At most two paintings are held as textures: the one shown and, while one region's sky fades into the next, the one
## coming (let go when the fade ends). The files' bytes are kept (about 90 KB for all ten) so that coming back to a
## region does not ask the site again. An empty entry is a file that did not arrive.
static var _sky_bytes := {}
static var _sky_tex: Texture2D
static var _sky_file := ""
static var _sky_row := {}
static var _sky_next_tex: Texture2D
static var _sky_next_file := ""
static var _sky_next_row := {}
static var _sky_http: HTTPRequest
static var _sky_wanted := ""
## A new region's painting starts fading in once that region has been the current one for SKY_SETTLE_MS (so walking
## along a border does not flicker between two skies), and takes SKY_FADE_MS to replace the last one. Turning back
## mid-fade runs the fade backwards. The first painting on the land, and the paintings leaving it, fade over the
## drawn sky in SKY_ON_MS.
const SKY_SETTLE_MS := 700
const SKY_FADE_MS := 3200.0
const SKY_ON_MS := 1500.0
static var _sky_cand := ""
static var _sky_cand_at := 0
static var _sky_mix := 0.0
static var _sky_on := 0.0
static var _sky_tick := 0
## The BOOOKINESS grade on the painting (eased like the region's fog and sky colours).
static var _g_lo := Color.BLACK
static var _g_hi := Color.WHITE
static var _g_k := 0.0
static var _g_snap := true


static func _sky_decode(file: String) -> Texture2D:
	var bytes: PackedByteArray = _sky_bytes.get(file, PackedByteArray())
	var img := Image.new()
	if bytes.is_empty() or img.load_webp_from_buffer(bytes) != OK:
		return null
	return ImageTexture.create_from_image(img)


## Put the paintings in the sky parameters `p`: the one shown, the one fading in and how far, and how far the painting
## is drawn over the drawn sky. Asks the site for a region's painting the first time that region is the current one.
static func _sky_art(sky: Node, biome: String, p: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	var dt := clampf(float(now - _sky_tick), 0.0, 100.0) if _sky_tick > 0 else 0.0
	_sky_tick = now
	var row: Dictionary = {} if lean() else SKY_ART.get(biome, {})
	if SKY_DESK.has(biome) and Run.Quality.land():
		row = SKY_DESK[biome]
	var want: String = row.get("file", "")
	if want != _sky_cand:
		_sky_cand = want
		_sky_cand_at = now
	var settled := now - _sky_cand_at >= SKY_SETTLE_MS
	if want != "" and not _sky_bytes.has(want) and (settled or _sky_file == ""):
		_sky_fetch(sky, want)
	if _sky_file == "":
		# Nothing shown yet: the first painting to arrive is shown, fading in over the drawn sky.
		if want != "" and _sky_bytes.has(want):
			_sky_tex = _sky_decode(want)
			_sky_file = want if _sky_tex != null else ""
			_sky_row = row
			_sky_on = 0.0
	elif want == "" or (_sky_tex == null):
		# A place without a painting (or the level lowered to Safe): the painting fades out, then is let go.
		_sky_on = maxf(_sky_on - dt / SKY_ON_MS, 0.0)
		if _sky_on <= 0.0:
			sky_drop()
			return
	else:
		if _sky_next_file == "" and want != _sky_file and settled and _sky_bytes.has(want):
			_sky_next_tex = _sky_decode(want)
			if _sky_next_tex != null:
				_sky_next_file = want
				_sky_next_row = row
				_sky_mix = 0.0
		if _sky_next_file != "":
			# Toward the coming painting while it is wanted (or a third region is wanted and it is more than half in);
			# back toward the shown one otherwise.
			var fwd := want == _sky_next_file or (want != _sky_file and _sky_mix >= 0.5)
			_sky_mix = clampf(_sky_mix + (1.0 if fwd else -1.0) * dt / SKY_FADE_MS, 0.0, 1.0)
			if _sky_mix >= 1.0:
				_sky_tex = _sky_next_tex
				_sky_file = _sky_next_file
				_sky_row = _sky_next_row
				_sky_next_tex = null
				_sky_next_file = ""
				_sky_next_row = {}
				_sky_mix = 0.0
			elif _sky_mix <= 0.0:
				_sky_next_tex = null
				_sky_next_file = ""
				_sky_next_row = {}
		if want == _sky_file or want == _sky_next_file or _sky_bytes.has(want):
			_sky_on = minf(_sky_on + dt / SKY_ON_MS, 1.0)
	if _sky_tex == null:
		p["pano_on"] = 0.0
		p["pano"] = null  # never the last region's painting left bound when this one's did not arrive
		p["pano_b"] = null
		return
	var on := smoothstep(0.0, 1.0, _sky_on)
	p["pano"] = _sky_tex
	p["pano_on"] = on
	p["pano_h"] = _sky_row.h
	p["pano_top"] = _sky_row.top
	p["pano_b"] = _sky_next_tex
	p["pano_mix"] = smoothstep(0.0, 1.0, _sky_mix) if _sky_next_tex != null else 0.0
	p["pano_h_b"] = _sky_next_row.get("h", _sky_row.h)
	p["pano_top_b"] = _sky_next_row.get("top", _sky_row.top)
	p["horizon"] = (p.horizon as Color).lerp((p.horizon as Color).darkened(0.55), on)
	p["cloud_amount"] = float(p.cloud_amount) * (1.0 - on)
	_sky_grade(biome, p)


## The paintings are neutral ink and bone; at night they are read onto a ramp of the region's blue. BOOOKINESS moves it: a
## booky region's sky is a haunted violet and clears to moonlit blue as it calms. The Ashlands' is always violet.
static func _sky_grade(biome: String, p: Dictionary) -> void:
	var lo := Color("#10163A")
	var hi := Color("#C4D6F2")
	var k := 0.95
	if biome == "ashlands":
		lo = Color("#0F0A24")
		hi = Color("#B58CF0")
	elif Land.HEAL.has(biome):
		var h := Land.heal(biome)
		var dusk: Color = _land_art.DUSK.get(biome, Color("#A9A0E0")) if _land_art != null else Color("#A9A0E0")
		lo = Color("#131136").lerp(lo, h)
		hi = dusk.lerp(Color("#B4D0F7"), h)
	var kk := 1.0 if _g_snap else 0.04
	_g_snap = false
	_g_lo = _g_lo.lerp(lo, kk)
	_g_hi = _g_hi.lerp(hi, kk)
	_g_k = lerpf(_g_k, k, kk)
	p["grade_lo"] = _g_lo
	p["grade_hi"] = _g_hi
	p["grade_k"] = _g_k


## Let the paintings go (leaving the land, or the level lowered to Safe): the sky's material is kept between scenes and
## would hold them.
static func sky_drop() -> void:
	_sky_tex = null
	_sky_file = ""
	_sky_row = {}
	_sky_next_tex = null
	_sky_next_file = ""
	_sky_next_row = {}
	_sky_mix = 0.0
	_sky_on = 0.0
	_sky_cand = ""
	_sky_tick = 0
	_g_snap = true
	var sm: ShaderMaterial = _nodes.get("sky")
	if sm != null:
		sm.set_shader_parameter("pano", null)
		sm.set_shader_parameter("pano_b", null)
		sm.set_shader_parameter("pano_on", 0.0)
		sm.set_shader_parameter("pano_mix", 0.0)
		_nodes["sky_sig"] = ""


## Ask the site for a painting. The request node (and the Timer inside it) lives only as long as the fetch.
static func _sky_fetch(sky: Node, file: String) -> void:
	if _sky_wanted != "":
		return
	if not OS.has_feature("web"):
		# Outside the web build the paintings are read from the pack, if the build packed them.
		var path := "res://art/%s.webp" % file
		_sky_bytes[file] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
		return
	_sky_wanted = file
	var http := HTTPRequest.new()
	_sky_http = http
	sky.add_child(http)
	http.request_completed.connect(func(res: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		_sky_bytes[file] = body if res == HTTPRequest.RESULT_SUCCESS and code == 200 else PackedByteArray()
		_sky_wanted = ""
		_sky_http = null
		http.queue_free())
	# The land left mid-fetch: nothing arrived, so the next visit asks again.
	http.tree_exiting.connect(func() -> void:
		if _sky_http == http:
			_sky_wanted = ""
			_sky_http = null)
	var url := str(JavaScriptBridge.eval("new URL(%s, document.baseURI).href" % JSON.stringify(SKY_STREAM + file + ".webp"), true))
	if http.request(url) != OK:
		_sky_wanted = ""
		_sky_http = null
		_sky_bytes[file] = PackedByteArray()
		http.queue_free()


## Turn the key light so it falls from the upper left of what `cam` sees, a little from in front (by the camera's turn
## only, so looking up or down does not move it).
static func _key_at(key: DirectionalLight3D, cam: Camera3D) -> void:
	if not is_instance_valid(key):
		return
	key.light_energy = CEL_KEY * (1.0 if key.shadow_enabled else CEL_UNSHADOWED)
	key.shadow_blur = 0.0
	key.shadow_bias = 0.08
	key.shadow_normal_bias = 3.0
	if cam == null:
		return
	var b := cam.global_transform.basis
	var right := Vector3(b.x.x, 0.0, b.x.z).normalized()
	var back := Vector3(b.z.x, 0.0, b.z.z).normalized()
	var to_light := (-right * 0.62 + Vector3.UP * 0.9 + back * 0.4).normalized()
	key.global_basis = Basis.looking_at(-to_light, Vector3.UP)


## The ink contour on everything built in the cel look, and no lamps: from the moment a land, the tower or an arena is
## built, every solid mesh that enters the tree takes the hull as its overlay (one more draw for each of its surfaces; the
## shared materials are not touched). Not the ground, water, glass, effects or anything unshaded (`_inkable`); figures carry
## their own (`hull`). At Safe only the figures are inked (the props' lines cost a draw each).
static func _ink(parent: Node) -> void:
	var tree := parent.get_tree()
	if tree == null:
		return
	if _nodes.get("ink_tree") != tree:
		_nodes["ink_tree"] = tree
		tree.node_added.connect(func(n: Node) -> void:
			if n is OmniLight3D or n is SpotLight3D:
				(n as Light3D).light_cull_mask = 0
			elif n is GeometryInstance3D and not lean():
				# A builder may set the mesh or the material after adding the node: decide at the end of the frame.
				var nid := n.get_instance_id()
				(func() -> void:
					var g := instance_from_id(nid) as GeometryInstance3D
					if g != null and g.is_inside_tree() and _inkable(g):
						g.material_overlay = hull_prop()).call_deferred())
	# Lamps, fires and torches light nothing in the cel look (their pools would be gradients): the key and the shadow
	# light are the only light, and a fire is its own flat colour. This also spares the renderer a pass per lamp.
	for l in parent.find_children("*", "Light3D", true, false):
		if l is OmniLight3D or l is SpotLight3D:
			(l as Light3D).light_cull_mask = 0
	if lean():
		return
	for n in parent.find_children("*", "GeometryInstance3D", true, false):
		if _inkable(n):
			(n as GeometryInstance3D).material_overlay = hull_prop()
	_ink_pass(parent)


## True where the world takes the desktop build's own cel treatment (docs/DESKTOP.md, "High"): the cel look on High.
static func high() -> bool:
	return _cel and Run.quality_high()


## High only: the ink line over the whole picture (Mats.INKSCREEN), one quad and one draw for a scene. The props keep
## their hulls; this adds the lines a hull cannot give: the land's ridges and shores, things under a metre, corners.
static func _ink_pass(parent: Node) -> void:
	if not high() or parent.has_node("InkPass"):
		return
	var q := MeshInstance3D.new()
	q.name = "InkPass"
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	q.mesh = mesh
	q.material_override = ink_screen()
	q.custom_aabb = AABB(Vector3.ONE * -1.0e5, Vector3.ONE * 2.0e5)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(q)
	_nodes["inkpass"] = q


static func ink_screen() -> ShaderMaterial:
	if not Mats.has("look|inkscreen"):
		var m := Mats.fresh_shaded("inkscreen", {})
		m.render_priority = -100  # before the water, the fires and the ash, which are drawn over the line
		Mats.put("look|inkscreen", m)
	return Mats.peek("look|inkscreen")


## The ground on High in the cel look: flat bands (Mats.CELGROUND).
static func ground_high() -> ShaderMaterial:
	return Mats.shaded("celground", {}, "look|ground|high")


## The cel look's ground on the desktop tier (Full and High): tones, road edges and ink marks drawn by Mats.CELINK.
## The phone tier keeps the flat ground. `--flatground` turns it off (before pictures).
static func ground_inked() -> bool:
	return _cel and Run.quality_allows("textures") and Run.Quality.addon() and not "--flatground" in OS.get_cmdline_user_args()


static func ground_ink(earth := false) -> ShaderMaterial:
	return Mats.shaded("celearth" if earth else "celink", {"plaza": Vector3(0.0, -6.0, 11.0)}, "look|ground|earth" if earth else "look|ground|ink")


static func _inkable(g: GeometryInstance3D) -> bool:
	if g.material_overlay != null or not (g is MeshInstance3D or g is MultiMeshInstance3D):
		return false
	var m: Material = g.material_override
	if m == null:
		var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if (g as MultiMeshInstance3D).multimesh != null else null)
		if mesh == null or mesh.get_surface_count() == 0:
			return false
		m = (g as MeshInstance3D).get_surface_override_material(0) if g is MeshInstance3D else null
		if m == null:
			m = mesh.surface_get_material(0)
	if not (m is StandardMaterial3D):
		return false
	var sm := m as StandardMaterial3D
	if sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.emission_enabled:
		return false
	if Mats.has("kit|ground") and m == Mats.peek("kit|ground"):
		return false
	# The ground and the tower's floors and walls of a whole room: too large to read as a thing with an edge. Under a
	# metre (a cup, a pebble, a tuft) the two tones carry it and the line would cost a draw for a few pixels.
	var ab := g.get_aabb()
	var one := ab if g is MeshInstance3D else (g as MultiMeshInstance3D).multimesh.mesh.get_aabb()  # one of a crowd
	var big := maxf(one.size.x, maxf(one.size.y, one.size.z))
	return ab.size.x < 60.0 and ab.size.z < 60.0 and big >= 1.0


## The props' contour: pushed away from each mesh's origin, so boxes and hard-edged lathes stay closed.
static func hull_prop() -> ShaderMaterial:
	return Mats.shaded("celhull", {"width": 0.037, "far_k": 3.9, "radial": 1.0}, "look|hull|prop")


## The figures' contour (inverted hull) in the cel look: about 2% of a figure's height on screen. `sway` for a cloak.
static func hull(sway := 0.0) -> ShaderMaterial:
	return Mats.shaded("fighull", {"width": 0.022, "far_k": 3.5, "sway": sway}, "look|hull|%.1f" % sway)


# ---------------------------------------------------------------- ambient effects (the land)

## Built once per land scene, after the camera and the hero exist.
static func fx(ow: Node3D) -> void:
	if not on():
		return
	_a_first = true
	_focus = 0.0
	_focus_set = -1.0
	if _cel:
		# No pyre light, no coal and no frame edge: the cel look has one key light and draws its own edges.
		ow.add_child(_beacon())
		ow.add_child(_ash(ow))
		_ink(ow)
		ow.tree_exiting.connect(sky_drop)
		return
	if id() in ["a", "c"]:
		var pyre := DirectionalLight3D.new()
		pyre.light_color = Color("#FF6A22") if id() == "a" else Color("#FFA860")
		pyre.shadow_enabled = false
		pyre.light_specular = 0.0
		ow.add_child(pyre)
		_nodes["pyre"] = pyre
		ow.add_child(_beacon())
	ow.add_child(_ash(ow))
	if id() in ["a", "c"]:
		# The carried fire. Hearth and Hoar: the heir's lantern lights a pool of the cold land warm.
		# Cinderlight: the coal at the hip is a small light that shows a foe's face at sword's length and little else.
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#FFB060") if id() == "c" else Color("#FF8A3A")
		lamp.light_energy = LAMP[id()][0]
		lamp.omni_range = LAMP[id()][1]
		lamp.omni_attenuation = 1.0
		lamp.shadow_enabled = false
		ow.add_child(lamp)
		_nodes["lamp"] = lamp
	ow.add_child(_veil())


## The frame's edge, darkened (multiplied over the scene, under the HUD; it reads nothing from the screen, so no buffer).
static func _veil() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 0
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge_c: Color = {"a": Color("#3A2A24"), "b": Color("#CFC5B2"), "c": Color("#4A5670")} [id()]
	# Its own: `tick` closes it in during a duel.
	var vm := Mats.fresh_shaded("veil", {"edge": edge_c, "reach": 0.95 if id() == "a" else 1.05, "grain": 0.1 if id() == "b" else 0.0})
	veil.material = vm
	layer.add_child(veil)
	_nodes["veil"] = vm
	return layer


## The pyre's column: light standing from the tower's crown into the cloud, seen from anywhere on the land.
static func _beacon() -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(Land.TOWER.x, 0.0, Land.TOWER.y)
	var m := Mats.shaded("beacon", {"col": Color("#12866A") if _cel else Color("#FF5A14") if id() == "a" else Color("#FFA050"), "power": 1.5 if id() == "a" else 0.9})
	var q := QuadMesh.new()
	q.size = Vector2(70.0, 420.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(0, 116.0 + 210.0, 0)
	mi.material_override = m
	mi.extra_cull_margin = 500.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n


## What drifts in the air of the cel look: two leaf or petal colours and, one in eight, a mote of light. "" is indoors.
const AIR := {
	"": ["#EFE7D2", "#8FA3C4", "#3FE0B0"],
	"village": ["#EFE7D2", "#D23A2A", "#FFB347"],
	"meadow": ["#EFE7D2", "#8DB56A", "#EFE7D2"],
	"forest": ["#5F8F5A", "#2F5A48", "#C8F06A"],
	"marsh": ["#5F8F86", "#EFE7D2", "#C8F06A"],
	"quarry": ["#8DB56A", "#EFE7D2", "#EFE7D2"],
	"ruins": ["#EFE7D2", "#8FA3C4", "#3FE0B0"],
	"ashlands": ["#8C6BC8", "#463F6B", "#3FE0B0"],
	"spa": ["#EFE7D2", "#D23A2A", "#FFB347"],
	"dale": ["#EFE7D2", "#8DB56A", "#8DB56A"],
	"moor": ["#7A5E86", "#EFE7D2", "#69768F"],
	"strid": ["#5F8F5A", "#43654C", "#EFE7D2"],
	"brim": ["#D9A441", "#EFE7D2", "#FFB347"],
	"cove": ["#EFE7D2", "#AEBCCD", "#DDE8FF"],
	"edge": ["#7A5E86", "#C9C8D2", "#69768F"],
	"nab": ["#EFE7D2", "#8DB56A", "#DDE8FF"],
}


static func _air(biome: String) -> Gradient:
	var row: Array = AIR.get(biome, AIR[""]).duplicate()
	if Land.HEAL.has(biome):  # BOOOKINESS: flecks of ink where it is booky, blossom where it is calm
		var h := Land.heal(biome)
		row[0] = "#1C1638" if h <= 0.0 else "#E8C4CC" if h > 0.6 else row[0]
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.5, 0.875])
	g.colors = PackedColorArray([Color(row[0]), Color(row[1]), Color(row[2])])
	return g


## A leaf: two bowed sides meeting in a tip and a stalk end.
static func _leaf(m: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		for a: float in [-1.0, i / 8.0, (i + 1) / 8.0]:  # -1: the middle of the fan
			var t := absf(a) * TAU
			st.add_vertex(Vector3.ZERO if a < 0.0 else Vector3(-cos(t) * 0.045, -sin(t) * absf(sin(t * 0.5)) * 0.024, 0))
	st.set_material(m)
	return st.commit()


## Ash in the air, everywhere: dark flakes and sparks (Cinderlight), flecks of ink (Ash Ledger), pale slow ash (Hearth and Hoar).
static func _ash(_ow: Node3D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = {"a": 220, "b": 70, "c": 260} [id()]
	if cinder() and lean():
		p.amount = 90
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18, 7, 18)
	p.direction = Vector3(0.35, -1, 0.5)
	p.spread = 25.0
	p.gravity = Vector3(0.12, -0.18, 0.2)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 1.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035) if id() != "b" else Vector2(0.07, 0.035)
	var mp := {"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "billboard_mode": BaseMaterial3D.BILLBOARD_PARTICLES,
		"albedo_color": {"a": Color("#8A817A"), "b": INK, "c": Color("#DCE4F0")} [id()]}
	if _cel:
		# Leaves, petals and fireflies by region (AIR; `tick` sets the land's). See-through, so the ink line (which reads
		# the depth of what is solid) does not edge them.
		mp["vertex_color_use_as_albedo"] = true
		mp["transparency"] = BaseMaterial3D.TRANSPARENCY_ALPHA
		p.color_initial_ramp = _air("")
		p.amount = 60 if lean() else 130
		mp["albedo_color"] = Color.WHITE
		# None is drawn close to the camera, where one would be a slab across the view.
		mp.merge({"cull_mode": BaseMaterial3D.CULL_DISABLED, "distance_fade_mode": BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA, "distance_fade_min_distance": 3.0, "distance_fade_max_distance": 6.0})
		p.scale_amount_min = 1.0
		p.scale_amount_max = 2.4
		p.angle_max = 360.0
		p.angular_velocity_min = -70.0
		p.angular_velocity_max = 70.0
	elif id() == "a":
		# One flake in six is a live spark.
		mp["vertex_color_use_as_albedo"] = true
		var g := Gradient.new()
		g.set_offset(0, 0.0)
		g.set_color(0, Color(0.55, 0.52, 0.5))
		g.add_point(0.82, Color(0.55, 0.52, 0.5))
		g.add_point(0.84, Color(2.2, 0.7, 0.15))
		g.set_color(g.get_point_count() - 1, Color(2.2, 0.7, 0.15))
		p.color_initial_ramp = g
		mp["albedo_color"] = Color.WHITE
	q.material = Mats.std(mp)
	p.mesh = _leaf(q.material) if _cel else q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nodes["ash"] = p
	return p


## Every frame on the land (after the camera has moved).
static func tick(ow: Node3D) -> void:
	if not on():
		return
	var cam := ow.get_viewport().get_camera_3d()
	var pass_q: MeshInstance3D = _nodes.get("inkpass")
	if pass_q != null and is_instance_valid(pass_q) and pass_q.visible != high():
		pass_q.visible = high()  # the level was changed on the QUALITY screen
	var ash: CPUParticles3D = _nodes.get("ash")
	if ash != null and is_instance_valid(ash) and cam != null:
		var air := "%s%d" % [ow._biome, Land.booky.get(ow._biome, 0)]
		if _cel and ash.get_meta("air", "") != air:
			ash.set_meta("air", air)
			ash.color_initial_ramp = _air(ow._biome)
		cam.far = maxf(cam.far, 520.0)  # the pyre's column is seen from the far end of the land
		var f: Vector3 = -cam.global_transform.basis.z
		ash.global_position = cam.global_position + Vector3(f.x, 0, f.z).normalized() * 12.0 + Vector3(0, 3.0, 0)
	var lamp: OmniLight3D = _nodes.get("lamp")
	if lamp != null and is_instance_valid(lamp) and ow.hero != null:
		var hb: Basis = ow.hero.global_transform.basis
		lamp.global_position = ow.hero.global_position + hb.orthonormalized() * (Vector3(-0.24, 2.6, 0.2) if id() == "c" else Vector3(-0.35, 1.2, -0.3))
		lamp.light_energy = float(LAMP[id()][0]) + sin(Time.get_ticks_msec() * 0.011) * 0.12 + sin(Time.get_ticks_msec() * 0.0237) * 0.08
		if Mats.has("look|hoar"):
			(Mats.peek("look|hoar") as ShaderMaterial).set_shader_parameter("warm_at", ow.hero.global_position)
	if cinder():
		# A duel closes the frame in: the edge darkens and the coal burns up, so the two fighters are the lit thing.
		var want := 1.0 if ow.duel != null else 0.0
		_focus = move_toward(_focus, want, 0.03)
		var vm: ShaderMaterial = _nodes.get("veil")
		if vm != null and _focus != _focus_set:
			_focus_set = _focus
			vm.set_shader_parameter("reach", lerpf(0.95, 0.78, _focus))
		if lamp != null and is_instance_valid(lamp):
			lamp.light_energy *= 1.0 + 0.3 * _focus
			lamp.omni_range = float(LAMP.a[1]) + 2.5 * _focus


# ---------------------------------------------------------------- fighters

## A fighter's build options after the style table and the gear overrides are merged (`PlaceholderVisual._build`).
static func style(st: Dictionary, style_name: String) -> void:
	var hero := style_name == "hero"
	match id():
		"a":
			# Heavy, top-weighted, hunched under ash-laden cloaks.
			st.bulk = float(st.bulk) * 1.1
			st.hunch = float(st.get("hunch", 0.0)) + 4.0
			if hero:
				st.cape = 1.1
				st["fur"] = true
				st["runes"] = true
				st["rune_color"] = Color("#FF6A1E")
				st["rune_power"] = 3.5
		"b":
			# Cut-out heraldic figures: a tabard on everyone, tall crests.
			st["tabard"] = true
			if hero:
				st["plume"] = true
				st["cape"] = 0.0
				st["half_cape"] = true
		"c":
			# Tall and narrow, long cloaks, long blades.
			st.bulk = float(st.bulk) * 0.88
			st.blade = [float(st.blade[0]) * 1.12, float(st.blade[1]) * 0.9]
			if hero or float(st.get("cape", 0.0)) > 0.0:
				st.cape = maxf(float(st.get("cape", 0.0)), 1.0) * 1.25


## Head size against today's (1.0). Cinderlight: small heads on heavy bodies; the Ash Ledger: larger, readable helms;
## Hearth and Hoar: small heads on tall bodies.
static func head_scale() -> float:
	return {"a": 0.86, "b": 1.12, "c": 0.84}.get(id(), 1.0)


## Scale the helm parts added to `torso` from child `from` on, about the neck at height `neck_y`.
static func scale_head(torso: Node3D, from: int, neck_y: float) -> void:
	var k := head_scale()
	if k == 1.0:
		return
	for i in range(from, torso.get_child_count()):
		var n := torso.get_child(i) as Node3D
		n.position = Vector3(n.position.x * k, neck_y + (n.position.y - neck_y) * k, n.position.z * k)
		n.scale *= k


## How tall a figure stands against today's (applied to its body, so the feet stay on the ground).
static func height() -> float:
	return {"a": 0.96, "c": 1.07}.get(id(), 1.0)


## A fighter's material after `_metal` made it.
static func fighter_mat(m: StandardMaterial3D) -> void:
	if _cel:
		# The library made it toon already; no lift and no soft rim, and the ink contour.
		m.rim_enabled = false
		m.emission = Color.BLACK
		m.next_pass = hull()
		return
	match id():
		"a":
			m.metallic = 0.1
			m.roughness = 0.85
			m.rim = 0.25
			m.emission = m.albedo_color * 0.42
			# The ember edge is the engine's own rim term, which only shows where a light falls: the pyre light and the coal
			# are the warm lights, so the edge sits on the side that faces the fire. (Lane B1 drew it as a second pass,
			# `ember_rim`, which doubled every fighter's draw calls; `--look-rim` brings that back for comparison.)
			m.rim_enabled = true
			m.rim = 1.0
			m.rim_tint = 0.75
			if "--look-rim" in OS.get_cmdline_user_args():
				m.next_pass = ember_rim()
		"b":
			m.metallic = 0.0
			m.roughness = 1.0
			m.rim_enabled = false
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			m.emission = m.albedo_color * 0.22
			m.next_pass = outline(0.016, 5.0)
		"c":
			m.metallic = 0.2
			m.roughness = 0.7
			m.rim = 0.5
			m.emission = m.albedo_color * 0.18
			m.next_pass = hoar_cap()


## The eye-slit light. Cinderlight: ember for the heir, bone-pale for the land's foes; the Ash Ledger: none (the
## face is solid ink); Hearth and Hoar: frost-pale for foes, warm for the heir.
static func eye(c: Color, hero: bool) -> Color:
	if _cel:
		return EMBER if hero else Mats.CEL_BONE
	match id():
		"a":
			return EMBER if hero else c.lerp(BONE, 0.55)
		"b":
			return Color.BLACK
		"c":
			return AMBER if hero else Color("#BFE4FF")
	return c


## Gear that belongs to a look, added after the figure is built: the heir's silhouette signature.
static func dress(v: Node3D, torso: Node3D, hero: bool, bulk: float, accent: Color) -> void:
	if not on() or not hero:
		return
	match id():
		"a":
			# A coal carried at the hip in an iron cage: the heir is the only warm thing between the hearth and the pyre.
			var coal := Mats.std({"albedo_color": Color.BLACK, "emission_enabled": true, "emission": EMBER, "emission_energy_multiplier": 4.0})
			var s := SphereMesh.new()
			s.radius = 0.07
			s.height = 0.14
			s.radial_segments = 8
			s.rings = 4
			_part(torso, s, Vector3(-0.27 * bulk, -0.02, -0.1), coal)
			var cage := Mats.std({"albedo_color": Color("#1A181A")})
			_part(torso, MeshKit.lathe([[0.0, -0.11], [0.095, -0.09], [0.1, -0.07], [0.0, -0.07]], 6), Vector3(-0.27 * bulk, -0.02, -0.1), cage)
			_part(torso, MeshKit.lathe([[0.0, 0.1], [0.1, 0.08], [0.095, 0.06], [0.0, 0.06]], 6), Vector3(-0.27 * bulk, -0.02, -0.1), cage)
		"b":
			# The line's banner on a back pole: the names, carried up the stair. It is the one red mark on the page.
			var pole := Mats.std({"albedo_color": Color("#2B2624"), "diffuse_mode": BaseMaterial3D.DIFFUSE_TOON, "next_pass": outline(0.016, 5.0)})
			_part(torso, MeshKit.lathe([[0.022, 0.0], [0.02, 1.75], [0.05, 1.8], [0.0, 1.9]], 6), Vector3(0.12, 0.1, 0.24 * bulk), pole, Vector3(-6, 0, 0))
			var cloth := Mats.shaded("banner", {"tint": OATH_RED})
			var q := QuadMesh.new()
			q.size = Vector2(0.34, 1.0)
			q.subdivide_depth = 8
			_part(torso, q, Vector3(0.12 + 0.19, 1.3, 0.24 * bulk + 0.16), cloth, Vector3(-6, 0, 0))
		"c":
			# The hearth's coal in a lantern on a crook over the shoulder: the light the heir walks in.
			var iron := Mats.std({"albedo_color": Color("#2A2C34"), "roughness": 0.7})
			var crook := MeshKit.tube(PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0, 1.5, 0.04), Vector3(-0.05, 1.78, 0.02), Vector3(-0.22, 1.86, -0.04), Vector3(-0.34, 1.76, -0.08)]),
				PackedFloat32Array([0.022, 0.02, 0.018, 0.016, 0.012]), 6)
			_part(torso, crook, Vector3(0.1, 0.1, 0.25 * bulk), iron)
			var flame := Mats.std({"albedo_color": Color.BLACK, "emission_enabled": true, "emission": AMBER, "emission_energy_multiplier": 2.2})
			var at := Vector3(0.1 - 0.34, 0.1 + 1.6, 0.25 * bulk - 0.08)
			_part(torso, MeshKit.lathe([[0.0, -0.1], [0.06, -0.08], [0.075, 0.0], [0.05, 0.09], [0.0, 0.12]], 6), at, flame)
			_part(torso, MeshKit.lathe([[0.0, 0.11], [0.09, 0.1], [0.03, 0.17], [0.0, 0.2]], 6), at, iron)
			_part(torso, MeshKit.lathe([[0.0, -0.13], [0.07, -0.12], [0.085, -0.1], [0.0, -0.1]], 6), at, iron)


static func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## The cel look's rim on a figure's right edge: moonlight for the heir's line, vermilion for a foe.
static func cel_rim(hero: bool) -> Color:
	return Color("#A9C7FF") if hero else Mats.CEL_BLOOD


## The grey of the palette for a colour's luminance, `k` times lighter or darker (cel look).
static func cel_grey_of(c: Color, k: float) -> Color:
	return Mats.cel_grey(clampf(c.get_luminance() * k, 0.0, 0.88))


## A cloak's or tabard's colour (cloth has its own shader; the look only recolours it).
static func cloth(c: Color, hero: bool) -> Color:
	if _cel:
		return Mats.CEL_DEEP if hero else Mats.CEL_BLOOD
	match id():
		"a":
			return Color("#5A1E12") if hero else _hsv(c, 0.3, 0.5)
		"b":
			return OATH_RED if hero else Color.from_hsv(c.h, clampf(c.s * 0.7, 0.0, 0.55), 0.5)
		"c":
			return Color("#8A3E1C") if hero else _hsv(c, 0.4, 0.8).lerp(Color("#6E7F98"), 0.5)
	return c


# ---------------------------------------------------------------- duel camera and HUD

## The duel camera's vertical field of view for this window. The game frames duels for a 16:9 window and keeps the
## vertical angle, so a narrower window crops the sides and the hero leaves the frame; a look keeps the 16:9 width.
static func fov(base: float, view: Vector2) -> float:
	if not on() or view.y <= 0.0:
		return base
	var aspect := view.x / view.y
	if aspect >= 16.0 / 9.0:
		return base
	return minf(rad_to_deg(2.0 * atan(tan(deg_to_rad(base) * 0.5) * (16.0 / 9.0) / aspect)), 82.0)


## A HUD colour by role: "gold" (rules, names), "text", "hp", "foe_hp", "posture", "guard", "track" (bar background),
## "frame", "panel".
static func ui(role: String, c: Color) -> Color:
	var t := {}
	match id():
		"a":
			t = {"gold": Color("#E8A45A"), "text": BONE, "hp": Color("#D8D0C0"), "foe_hp": Color("#E0521A"), "posture": Color("#FFB040"),
				"guard": Color("#8E96A8"), "track": Color("#0E0D0F"), "frame": Color("#7A3A1C"), "panel": Color("#141214"),
				"lit": Color("#2A1A14"), "ember": EMBER, "dim": Color("#8C857A")}
			if _cel:
				# The ink-and-cel look: names and rules in bright bone, the accent blood red (the art's), ember left to fire.
				t.merge({"gold": Color("#F4EDE0"), "foe_hp": Color("#B3121B"), "frame": Color("#6A1418"), "ember": Color("#C4161F"), "lit": Color("#26151A")}, true)
		"b":
			t = {"gold": INK, "text": INK, "hp": Color("#3B3736"), "foe_hp": OATH_RED, "posture": Color("#B9893A"),
				"guard": Color("#5A6470"), "track": Color("#E6DFCF"), "frame": INK, "panel": PAPER}
		"c":
			t = {"gold": AMBER, "text": Color("#F2ECE0"), "hp": Color("#FFB45E"), "foe_hp": Color("#A9C8EA"), "posture": Color("#FFE0A0"),
				"guard": Color("#8FA6D0"), "track": Color("#1A2030"), "frame": Color("#56607A"), "panel": Color("#1C2232")}
	if t.has(role):
		var o: Color = t[role]
		o.a = c.a
		return o
	return c


## The outline drawn round HUD text (the Ash Ledger prints ink on paper, so its halo is paper).
static func ui_outline(c: Color) -> Color:
	return Color(PAPER.r, PAPER.g, PAPER.b, c.a) if id() == "b" else c


## HUD text: pale text takes the look's text colour, gold its rule colour; coloured warnings keep their hue.
static func ui_text(c: Color) -> Color:
	if c.s < 0.2:
		return ui("text", c)
	if c.h > 0.07 and c.h < 0.17:
		return ui("gold", c)
	return c


## A bar's fill by what it measures, told from today's colour: green is the heir's health, red the foe's, yellow posture, blue guard.
static func ui_fill(c: Color) -> Color:
	if c.g > c.r and c.g > c.b:
		return ui("hp", c)
	if c.b > c.r:
		return ui("guard", c)
	if c.g > 0.6:
		return ui("posture", c)
	return ui("foe_hp", c)


# ---------------------------------------------------------------- Cinderlight beyond the land (lane G1)

## A tower tier's theme (`Tiers.THEMES`) in the look.
static func theme(th: Dictionary, tier: int) -> Dictionary:
	if not cinder() or not CINDER_TIERS.has(tier):
		return th
	var o := th.duplicate()
	o.merge((CEL_TIERS if _cel else CINDER_TIERS)[tier], true)
	return o


## The standalone arena's theme for a duel on the land: the region's soot under the lit cloud.
static func arena_theme(th: Dictionary, biome: String) -> Dictionary:
	if not cinder():
		return th
	if _cel:
		var cp: Dictionary = CEL.get(biome, CEL.meadow)
		var co := th.duplicate()
		co.merge({"sky_top": cp.top, "sky_low": cp.fog, "fog": cp.fog, "amb": Color.WHITE, "stone": cp.ground, "light": Mats.CEL_EMBER, "key": Mats.CEL_BONE}, true)
		return co
	var pal: Dictionary = CINDER.get(biome, CINDER.meadow)
	var o := th.duplicate()
	o.merge({"sky_top": Color("#121116"), "sky_low": pal.fog, "fog": pal.fog, "amb": pal.sky, "stone": pal.ground, "light": EMBER, "key": EMBER}, true)
	return o


## An emissive colour inside the tower: cold blue lights (the relic) go bone-pale; a tier's own light and fire pass.
static func glow(c: Color) -> Color:
	if cinder() and c.s > 0.25 and c.h > 0.5 and c.h < 0.72:
		return BONE
	return c


## Indoors and in the arena, after the camera exists: the frame's edge, ash in the air about the camera, and which way
## the ember edge faces (up the stair, toward the pyre). `open_sky`: the tier stands under the cloud (the Rookery, a land arena).
static func indoors(scene: Node3D, cam: Node3D, env: Environment, open_sky: bool, rising := false, at := Vector3(0, 2.5, -7.0)) -> void:
	if not cinder():
		return
	if _cel:
		_indoors_cel(scene, cam, env, open_sky, rising, at)
		return
	scene.add_child(_veil())
	if Mats.has("look|rim"):
		(Mats.peek("look|rim") as ShaderMaterial).set_shader_parameter("pyre_dir", Vector3(0.0, 0.45, -1.0).normalized())
	var ash := _ash(scene)
	ash.amount = 40 if lean() else 110
	ash.emission_box_extents = Vector3(9, 4, 9)
	ash.position = at
	if rising:
		# Near a fire the air goes up, not down: the flakes are sparks.
		ash.direction = Vector3(0.1, 1, 0.1)
		ash.gravity = Vector3(0.05, 0.22, 0.0)
	cam.add_child(ash)
	_nodes.erase("ash")  # it rides the camera; `tick` is the land's
	if open_sky and env != null and env.sky != null:
		var p := {"top": Color("#121116"), "horizon": env.fog_light_color, "glow": Color("#FF5A14"), "glow_dir": Vector3(0.0, 0.5, -1.0).normalized(),
			"glow_power": 5.0, "glow_amount": 1.0, "cloud": Color("#241F23"), "cloud_amount": 0.8}
		env.sky.sky_material = Mats.shaded("sky", p)


## The cel look indoors and in the arena: the key light from the upper left of the frame, the flat shadow light, lamps
## that light a flat pool with a hard edge (no fall-off), ash or sparks, the ink line.
static func _indoors_cel(scene: Node3D, cam: Node3D, env: Environment, open_sky: bool, rising: bool, at: Vector3) -> void:
	var key: DirectionalLight3D = null
	for n in scene.get_children():
		if n is DirectionalLight3D and key == null:
			key = n
	if env != null:
		env.ambient_light_color = Color.WHITE
		env.ambient_light_energy = CEL_AMB
		# No surface of the look is a metal (Mats._cel_std), and the engine multiplies a toon surface's reflection of the sky by
		# its metal: every pixel read the sky's light map to add nothing, and every change of the sky drew that map again.
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.fog_density = minf(env.fog_density, 0.008)
		if env.sky != null:
			var top: Color = env.sky.sky_material.get("sky_top_color") if env.sky.sky_material is ProceduralSkyMaterial else Mats.CEL_INK
			env.sky.sky_material = Mats.shaded("sky", {"top": top, "horizon": env.fog_light_color, "below": env.fog_light_color, "glow": Mats.CEL_SPIRIT, "moon_on": 0.0,
				"glow_dir": Vector3(0.0, 0.5, -1.0).normalized(), "glow_power": 5.0, "glow_amount": 1.0 if open_sky else 0.4,
				"cloud": Mats.CEL_DEEP, "cloud_amount": 0.8 if open_sky else 0.0})
	if key != null:
		key.light_color = Color.WHITE
		var follow := func() -> void:
			if is_instance_valid(key) and key.is_inside_tree():
				_key_at(key, key.get_viewport().get_camera_3d())
		_key_at(key, scene.get_viewport().get_camera_3d())
		scene.get_tree().process_frame.connect(follow)
		scene.tree_exiting.connect(func() -> void: scene.get_tree().process_frame.disconnect(follow))
	var ash := _ash(scene)
	ash.amount = 40 if lean() else 110
	ash.emission_box_extents = Vector3(9, 4, 9)
	ash.position = at
	if rising:
		ash.direction = Vector3(0.1, 1, 0.1)
		ash.gravity = Vector3(0.05, 0.22, 0.0)
	cam.add_child(ash)
	_nodes.erase("ash")
	_ink(scene)


## The light the heir carries indoors: the coal, not a white lantern.
static func coal(l: OmniLight3D) -> void:
	if not cinder():
		return
	if _cel:
		# The key light shows the heir; a carried pool of light would be a gradient on every wall.
		l.visible = false
		return
	l.light_color = Color("#FF8A3A")
	l.light_energy = 1.9
	l.omni_range = 7.5
	l.position = Vector3(-0.35, 1.3, -0.3)


## The land camera: how far the eye drops and the aim rises, so the sky and the pyre's column are in the walking frame.
static func cam_drop() -> float:
	return 0.5 if cinder() else 0.0


static func cam_lift() -> float:
	return 0.7 if cinder() else 0.0


## The title's camera: behind the heir, looking north to the Ashgrave (today's looks the heir in the face, tower behind the lens).
static func title_yaw(t: float) -> float:
	if cinder():
		return 0.42 + sin(t * 0.2) * 0.12
	return PI + 0.55 + sin(t * 0.25) * 0.35


# ---------------------------------------------------------------- the people of the vale (Cinderlight)

## Villagers are never helmed: a hood, a hat, a scarf or a bare head. Old Oswin keeps his helm (he was a guard of the stair).
const CINDER_NPC := {"elder": "hood", "alchemist": "hood", "fisher": "hat", "ranger": "hood", "nan": "scarf", "villager": "bare",
	"hobb": "bare", "kayleigh": "scarf", "ketch": "bare", "dunn": "hat", "tyler": "hood", "daz": "hat"}
const CINDER_SKIN := [Color("#7A6252"), Color("#6A5548"), Color("#84705E"), Color("#5E4A3E")]
const CINDER_HAIR := [Color("#1E1A18"), Color("#3A3632"), Color("#6E6A64"), Color("#2A201A")]


## An NPC's look (`OverworldPlaces.NPC_LOOKS`) in the look. `n` varies the walkers.
static func npc(look: Dictionary, npc_id: String, n := 0) -> Dictionary:
	if not cinder() or not CINDER_NPC.has(npc_id):
		return look
	var o := look.duplicate(true)
	var over: Dictionary = o.get("over", {})
	over["helm"] = CINDER_NPC[npc_id] if npc_id != "villager" else ["bare", "hat", "scarf"][n % 3]
	over["head_n"] = n + npc_id.length()
	for k in ["plume", "fin", "wings"]:
		over[k] = false
	o["over"] = over
	return o


static func _flat(c: Color) -> StandardMaterial3D:
	return Mats.std({"albedo_color": c, "roughness": 1.0, "metallic": 0.0, "emission_enabled": true, "emission": c * 0.3}, "look|flat|" + c.to_html())


## Builds a villager's head in place of a helm; false when the style asks for a helm (then the caller builds it as before).
static func head(torso: Node3D, st: Dictionary, head_y: float, cloth_c: Color) -> bool:
	var kind: String = st.get("helm", "")
	if not cinder() or kind not in ["hood", "hat", "scarf", "bare"]:
		return false
	var n := int(st.get("head_n", 0))
	var skin := _flat(CINDER_SKIN[n % CINDER_SKIN.size()] * (0.45 if kind == "hood" else 1.0))
	var hair := _flat(CINDER_HAIR[(n / 2) % CINDER_HAIR.size()])
	var wrap := _flat(_hsv(cloth_c, 0.6, 0.55))
	var at := Vector3(0, head_y, 0)
	_part(torso, MeshKit.lathe([[0.0, 0.37], [0.09, 0.35], [0.15, 0.27], [0.16, 0.17], [0.135, 0.06], [0.08, 0.0], [0.0, -0.02]], 12, 0.92, 1.06), at, skin)
	match kind:
		"bare":
			_part(torso, MeshKit.lathe([[0.0, 0.39], [0.1, 0.37], [0.165, 0.28], [0.172, 0.18], [0.16, 0.13]], 12, 0.94, 1.0), at + Vector3(0, 0, 0.03), hair)
		"hood":
			_part(torso, MeshKit.lathe([[0.0, 0.44], [0.11, 0.42], [0.2, 0.31], [0.225, 0.16], [0.21, 0.0], [0.27, -0.08], [0.2, -0.11]], 12, 0.95, 1.0), at + Vector3(0, 0, 0.055), wrap)
		"hat":
			_part(torso, MeshKit.lathe([[0.0, 0.25], [0.37, 0.24], [0.38, 0.26], [0.17, 0.31], [0.15, 0.36], [0.08, 0.45], [0.0, 0.46]], 12), at + Vector3(0, 0.03, 0.0), _flat(Color("#3A332A")))
			_part(torso, MeshKit.lathe([[0.0, 0.3], [0.168, 0.28], [0.172, 0.16], [0.16, 0.12]], 12, 0.94, 1.0), at + Vector3(0, 0, 0.035), hair)
		"scarf":
			_part(torso, MeshKit.lathe([[0.0, 0.4], [0.12, 0.37], [0.18, 0.26], [0.19, 0.12], [0.17, -0.02], [0.2, -0.08]], 12, 0.95, 1.0), at + Vector3(0, 0, 0.045), wrap)
	return true

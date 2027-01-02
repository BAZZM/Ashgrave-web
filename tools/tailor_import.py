#!/usr/bin/env python3
"""Rig the plain parts drawn in Blender (tools/parts/oni/*.glb: one mesh, no bones, flat colours, the body's own T-pose)
and write them as pieces, models/mod_<name>.glb, that move and grow with the body like every other piece.

follow() says for each part, by its name, which existing piece lends its skeleton and how the part follows it:
  bone        rigid on one bone (what is carried on the back)
  tail        from the seat of the hips, swinging on the two cloth chains at the back
  head        rigid on the head; build shapes leave it alone, so the face keeps its look
  limb        rigid on one bone a side; it grows with that limb as one solid (an affine fit to the body's own shapes)
  body        the bones and shapes of the skin nearest to it; small parts named in `solid` stay stiff on one bone
  sleeves     a tube on the upper arm and a bell on the lower one, by where each solid stands
  trousers    one wide tube a leg that bends at the knee, and a seat on the hips
  plates      hanging hip plates: they swing on the lender's cloth chains and ride the thighs
WEAR says who wears what; tools/tailor_cast.py puts both in the manifest. Weapons are copied as they are, with a row in
models/weapons.json. Run this file when a part changes, then tailor_cast.py. Python 3 + NumPy."""
import colorsys
import json
import struct
from pathlib import Path
import numpy as np
import tailor_modular as tm

PARTS = Path(__file__).resolve().parent / "parts" / "oni"
FACE = ["head_top", "face_upper", "face_lower"]
LINING = .05  # metres between a long robe and its lining
ANY = "torso_tg_gravecage"  # lends the plain skeleton; the hip plates need one with cloth chains
HIPS = "skirt_tg_bonetassets"  # hip plates and short skirts
SWINGS = {"skirt_town_shop": "skirt_civ_gown_charcoal", "skirt_town_weaver": "skirt_civ_gown_charcoal",
          "skirt_town_elder": "skirt_civ_gown_charcoal", "skirt_precentor_robe": "skirt_civ_gown_charcoal",
          "skirt_town_haori": "skirt_civ_gown_charcoal", "skirt_town_coat": "skirt_civ_gown_charcoal",
          "skirt_hexer_long": "skirt_civ_gown_charcoal", "skirt_seer_robe": "skirt_civ_gown_charcoal",
          **{"skirt_"+q: "skirt_civ_gown_charcoal" for q in ("stower_robe", "tide_robe", "cantor_robe", "slayer_tails")},
          "skirt_widow_robe": "skirt_tg_widowgown"}  # long ones, on a gown's chains
FRONT = {"spine": (.10, 1.03, 1.27, .155)}  # what is drawn on the front of these stays stiff
STIFF = {"torso_oni_do": FRONT, "torso_furnace_do": FRONT, "torso_regent_do": FRONT}
BARE = {"gaz_band": [], "raider_wrap": [], **{q: ["torso", "neck"] for q in ("hs_cairn", "hs_drum", "hs_glass")}}  # the chest shows above these
HERO = ("ronin", "shogun", "fox", "raven", "neilseal")


def follow(name):
    """(how it follows, lender, slot, hides_regions, hides_slots, solid) for a part, by what its name says it is."""
    kind, _, rest = name.partition("_")
    side = rest[:1]
    if kind == "head":
        if rest in ("town_hachimaki", "town_towel", "heir_menpo", "usurper_crown"):  # tied over the wearer's own hair and face
            return "head", ANY, "mask", [], [], {}
        if rest in HERO or rest.startswith(("town_", "hs_")):  # the wearer's own face shows
            return "head", ANY, "head", ["head_top"], ["hair"], {}
        return "head", ANY, "head", FACE, ["hair", "face"], {}
    if kind == "hair":
        return "head", ANY, "hair", ["head_top"], [], {}
    if name == "torso_healer_cord":  # hangs over the robe
        return "body", ANY, "torso", [], [], {}
    if kind == "torso":
        return "body", ANY, "torso", BARE.get(rest, ["torso", "neck"] if rest.endswith("_do") else ["torso"]), [], STIFF.get(name, {})
    if name in ("belt_bahtat_saya", "belt_slinger_pouch", "belt_mist_lantern"):  # what hangs from it goes with the hips, not the thigh
        return "bone", ANY, "skirt", [], [], {"on": "hips"}
    if name == "belt_thunderhide_drum":  # a drum for a belly: stiff, and it grows with him
        return "bone", ANY, "skirt", [], [], {"on": "spine"}
    if kind == "belt":
        return "body", ANY, "skirt", [], [], {"hips": (.09, .85, 1.03, .185)}
    if name == "back_foxfan_tails":  # a fan that stands up from the seat of the hips
        return "bone", ANY, "cloak", [], [], {"on": "hips"}
    if kind == "back" and rest.endswith("_tail"):
        return "tail", HIPS, "skirt", [], [], {}
    if kind == "back" and rest.endswith("_cape"):
        return "cape", ANY, "cloak", [], [], {}
    if kind == "back":
        return "bone", ANY, "cloak", [], [], {"on": "chest"}
    if kind == "sleeves":
        return "sleeves", ANY, "arms", [], [], {}
    if kind == "skirt" and (rest.endswith("hakama") or rest in ("town_farmer", "town_smith")):
        return "trousers", ANY, "skirt", [], [], {}
    if kind == "skirt":
        return "plates", SWINGS.get(name, HIPS), "skirt", [], [], {}
    if kind == "shoulder":
        return "limb", ANY, f"shoulder_{side}", [], [], {side: f"upperarm.{side}"}
    bone = dict(arms="lowerarm", legs="lowerleg", feet="foot")[kind]
    return "limb", ANY, kind, ["feet"] if kind == "feet" else [], [], {"l": bone+".l", "r": bone+".r"}


KINDS = ("head", "hair", "torso", "belt", "back", "sleeves", "skirt", "shoulder", "arms", "legs", "feet")  # the rest have tools of their own
ONI = {p.stem: follow(p.stem) for p in sorted(PARTS.glob("*.glb")) if p.stem.startswith(tuple(k+"_" for k in KINDS))}
HAKAMA, ROPE, SLEEVES = "skirt_kitsune_hakama", "belt_oni_rope", "sleeves_kitsune_sode"
SOOT = "33343F"  # the plain trousers and shins under a set
SHINS = "legs_shins_soot"
SLEEVE = "arms_civ_sleeves_charcoal"  # shows at the elbow, between the two halves of a wide sleeve


def suit(head, torso, *more, sode="", arms="oni", legs="oni", feet="sabaton_heavy", sleeve="arms_civ_sleeves_charcoal",
         under="legs_civ_trousers_soot", hands="hands_guardian5_gloves", **rest):
    """An outfit from parts: names of the drawn ones, then the plain clothes that show between them."""
    p = ["head_"+head, torso, *more, feet and "feet_"+feet, sleeve, under, hands]
    p += ["arms_civ_sleeves_charcoal"] if any(q.startswith("sleeves_") for q in more) else []  # shows at the elbow, between the two halves
    p += [f"shoulder_{s}_{sode}_sode" for s in "lr"] if sode else []
    p += [f"arms_{arms}_kote"] if arms else []
    p += [f"legs_{legs}_suneate"] if legs else []
    dyes = dict(cloth_bone="8E8A84", cloth_white="6B6870", robe_charcoal="363B4B", cloth_soot="3A3B46", leather="4A3F38")
    dyes.update(pair.split(":") for pair in rest.pop("dyes", "").split())
    return dict(pieces=[q for q in p if q], dyes=dyes, **rest)


def whole(head, part, *more, feet="sabaton_heavy", under="legs_civ_trousers_soot", hands="hands_guardian5_gloves", less=(), **rest):
    """An outfit drawn as one set, in its own colours: every part named after it, and plain dark clothes under them. `less` leaves some
    kinds of part out ("arms", "shoulder"...)."""
    p = ["head_"+head] + [n for n in ONI if n.partition("_")[2].removeprefix("l_").removeprefix("r_").split("_")[0] == part
                          and not n.startswith(("head_", *less))]
    return dict(pieces=p+[q for q in (*more, "feet_"+feet, under, hands) if q],
                dyes=dict(pair.split(":") for pair in rest.pop("dyes", "cloth_soot:"+SOOT).split()), **rest)


def dyed(pairs):
    return dict(pair.split(":") for pair in pairs.split())



# Who wears what. A weapon is a file models/wpn_<name>.glb; `offhand` is another one, or "" for an empty hand.
WEAR = {
    "guardian1": suit("boss_kettle", "torso_furnace_do", "back_boss_toll", "skirt_furnace_kusazuri", sode="furnace", arms="furnace",
                      legs="furnace", weapon="kanabo", scale=1.2, dyes="cloth_bone:9A3A30", default_build=dict(bulk=.8, broad=.8, thick_arms=.6)),
    "guardian2": suit("boss_fox", "torso_kitsune_do", SLEEVES, HAKAMA, "back_foxfan_tails", arms="kitsune", legs="kitsune", sleeve="",
                      under=SHINS, feet="tabi_waraji", hands="hands_guardian2_wraps", weapon="katana", offhand="katana", scale=1.15,
                      dyes="cloth_slate:EFE7D2 cloth_navy:A8322A blood_dark:C23A2C cloth_bone:E3D9C2 cloth_white:DDD5C6 iron_grey:D9A441 cloth_soot:2B2E3E",
                      default_build=dict(lean=.5, narrow_waist=.2)),
    "guardian3": suit("boss_boar", "torso_oni_do", "back_boss_mane", ROPE, "skirt_oni_kusazuri", sode="oni", feet="sabaton_heavy",
                      weapon="gravemaul", scale=1.2, dyes="cloth_white:CFC6B4 leather:4A332E", default_build=dict(bulk=1.2, heavy=1.0, broad=1.2, thick_arms=1.0)),
    "guardian4": whole("boss_gate", "widow", SLEEVE, "back_boss_gate", under=SHINS, feet="tabi_waraji", weapon="twin_kama", offhand="twin_kama",
                       scale=1.18, default_build=dict(lean=.6, narrow_waist=.6), dyes="robe_charcoal:252432 cloth_soot:252432"),
    "guardian5": whole("boss_hollow", "regent", SLEEVE, "back_boss_orders", weapon="nodachi", scale=1.2, default_build=dict(broad=.4, bulk=.3)),
    # The Unburied King: a crown of spades, the hill he came up through for a mantle, and the spade (who/last_foes.py).
    "king": whole("spade_king", "emperor", SLEEVE, "back_king_cape", weapon="king_spade", scale=1.25,
                  dyes="iron_black:24484A verdigris:D9A441 bone_ivory:EDE6D0 iron_grey:D9A441 robe_charcoal:16262C cloth_soot:"+SOOT,
                  default_build=dict(bulk=1.0, heavy=.6, broad=1.1, thick_arms=.8)),
    "abbess": whole("tide_abbess", "tide", SLEEVE, "torso_abbess_robe", under=SHINS, feet="tabi_waraji", weapon="bell_staff", offhand="", scale=1.1,
                    default_build=dict(lean=.6, narrow_waist=.3),
                    dyes="cloth_slate:2F6A68 robe_charcoal:DDE2D6 cloth_navy:1F4049 iron_grey:8FC7B2 cloth_soot:1D3036"),
    "precentor": whole("cantor_cap", "cantor", SLEEVE, "sleeves_precentor_sode", under=SHINS, feet="tabi_waraji", weapon="bell_staff", scale=1.1,
                       default_build=dict(lean=.6, broad=.4), dyes="cloth_slate:8E2638 robe_charcoal:2A2029 iron_grey:D9A441 cloth_soot:1F1A22"),
    "gaz": whole("oni_gaz", "gaz", under="", hands="", weapon="kanabo", scale=1.2, dyes="skin:9A6A52",
                 default_build=dict(bulk=1.5, heavy=1.2, broad=1.4, thick_arms=1.4)),
    "jamsheed": whole("slayer_mane", "slayer", SLEEVE, "arms_jamsheed_cuffs", "legs_jamsheed_wraps", feet="tabi_waraji", under="legs_civ_trousers_soot",
                      hands="", weapon="katana", scale=1.2, dyes="skin:A07E6C cloth_soot:2C2A36 robe_charcoal:A32A26 blood_dark:A32A26",
                      default_build=dict(bulk=.8, broad=1.3, thick_arms=.7, heavy=.2)),
    "brute": whole("komainu_brute", "brute", SLEEVE, scale=1.1,
                   weapon="kusarigama", default_build=dict(bulk=1.4, heavy=1.0, broad=1.3, thick_arms=1.2)),
    "keeper": whole("guard_keeper", "keeper", SLEEVE, scale=1.0, weapon="pole_axe", offhand="shield_keeper_tall", default_build=dict(lean=.2, broad=.4)),
    "seer": whole("moon_seer", "seer", SLEEVE, feet="tabi_waraji", under=SHINS, scale=1.0, weapon="lantern_crook", default_build=dict(lean=.6)),
    "pyre": whole("oni_pyre", "pyre", SLEEVE, weapon="naginata", scale=1.0, default_build=dict(bulk=.3, broad=.4)),
    "raider": whole("oni_raider", "raider", feet="tabi_waraji", under=SHINS, hands="", scale=1.0,
                    weapon="cleaver", offhand="tanto", default_build=dict(lean=.2, broad=.6, thick_arms=.5)),
    "wight": whole("oni_wight", "wight", "back_kappa_dome", less=("back",), feet="tabi_waraji", under="", hands="", scale=1.0, dyes="skin:4F7470",
                   weapon="pickaxe", default_build=dict(lean=.5, broad=.2)),
    "thrall": whole("thrall_kasa", "thrall", feet="tabi_waraji", under="", hands="", scale=1.0,
                    weapon="farm_sickle", offhand="farm_sickle", default_build=dict(lean=.7)),
    "bandit": whole("bandit_brow", "bandit", feet="tabi_waraji", under=SHINS, hands="", scale=1.0,
                    weapon="wakizashi", offhand="shield_bandit_round", default_build=dict(lean=.3, broad=.3)),
    "poacher": whole("poacher_antlers", "poacher", feet="tabi_waraji", under=SHINS, hands="", scale=1.0,
                     weapon="yumi", default_build=dict(lean=.5)),
    "hexer": whole("hexer_eboshi", "hexer", SLEEVE, feet="tabi_waraji", under=SHINS, hands="", scale=1.0,
                   weapon="charm_staff", default_build=dict(lean=.8, narrow_waist=.2)),
    # The moor's own: a stone giant, a hatless swordsman the cold took, and a stone thrower.
    "rombald": whole("rombald", "rombald", feet="tabi_waraji", under=SHINS, hands="", weapon="boulder_club", offhand="",
                     scale=1.2, dyes="skin:7D838C cloth_soot:"+SOOT, default_build=dict(bulk=1.5, heavy=1.0, broad=1.4, thick_arms=1.4)),
    "hatless": whole("bahtat_ronin", "bahtat", SLEEVE, feet="tabi_waraji", under=SHINS, hands="", weapon="katana", offhand="",
                     scale=1.0, dyes="skin:B4BDBD cloth_soot:"+SOOT, default_build=dict(lean=.6)),
    "slinger": whole("slinger_hood", "slinger", "back_stone_creel", "belt_stones_strap", less=("belt",), feet="tabi_waraji", under=SHINS, hands="", weapon="sling", offhand="",
                     scale=1.0, dyes="cloth_slate:9488A8 cloth_navy:5A5470 robe_charcoal:3A3648 cloth_soot:"+SOOT, default_build=dict(lean=.7)),
    # The Strid Woods (docs/STRID.md): monks who broke their vows, in paper-white robes under an indigo cowl, the novice
    # with the bell, and the White Doe of Barden, a spirit in white and jade.
    "sohei": whole("sohei_cowl", "precentor", SLEEVE, less=("back",), feet="tabi_waraji", under=SHINS, hands="", weapon="naginata", offhand="", scale=1.04,
                   dyes="fur_light:B9B4A6 skin:9A7A66 cloth_bone:EFE7D2 cloth_slate:E2DAC5 cloth_navy:2C3557 robe_charcoal:2C3557 cloth_soot:D9D2BE blood_dark:B3342A "
                        "ember:E8E2D0 iron_grey:8C93A0",
                   default_build=dict(broad=.4, lean=.2)),
    "bellman": whole("bellman_basket", "hexer", SLEEVE, "belt_bellman_beads", feet="tabi_waraji", under=SHINS, hands="", weapon="bell_staff", offhand="", scale=.98,
                     dyes="fur:A88A54 fur_light:CDB57C ember:D9A441 iron_grey:D9A441 cloth_bone:CFC4A8 cloth_slate:B9B09A cloth_navy:2C3557 cloth_soot:A79F8B blood_dark:B3342A leather:6B5540",
                     default_build=dict(lean=.8, narrow_waist=.2)),
    "white_doe": whole("white_doe", "widow", SLEEVE, "back_doe_cape", feet="tabi_waraji", under=SHINS, hands="", weapon="charm_staff", offhand="", scale=1.2,
                       dyes="fur:F2EFE4 fur_light:C9CFC8 robe_charcoal:E8E6DC cloth_soot:D4D6CE cloth_bone:F2EFE4 cloth_slate:DCE4DC cloth_navy:D3DDD6 blood_dark:7FB5A2 skin:F2EFE4 "
                            "ember:3FE0B0 iron_grey:C8D4DE leather:D9DEE0 bone_ivory:F2EFE4",
                       default_build=dict(lean=.9, narrow_waist=.6)),
    # Brimstone Rocks (docs/BRIMSTONE.md): a pick-man the colour of the grit, a crow in ink black with a bone beak, and the
    # bear that slipped its chain and still carries it.
    "cragrat": whole("cragrat", "slinger", "belt_cragrat_rope", "back_cragrat_hook", "back_cragrat_tail", "arms_beast_fur", less=("back", "arms", "belt"),
                     feet="tabi_waraji", under=SHINS, hands="", weapon="pickaxe", offhand="", scale=.96,
                     dyes="fur:64564E fur_light:978574 skin:B98A7C cloth_slate:5A4F4A cloth_navy:2F3142 robe_charcoal:43475E leather:B79A62 ember:FFB347 "
                          "iron_grey:85868F cloth_bone:D8CDB4 bone_ivory:E6DCC0 cloth_soot:"+SOOT,
                     default_build=dict(lean=.6, thick_arms=.3)),
    "crowlad": suit("crowlad", "torso_raven", "shoulder_l_raven", "shoulder_r_raven", "skirt_raven", "sleeves_raven_short", "arms_raven",
                    "legs_raven", arms="", legs="", feet="tabi_waraji", hands="", weapon="wakizashi", offhand="", scale=1.0,
                    dyes="cloth_slate:2A2C38 cloth_navy:1E2029 iron_black:3A3D4A blood_dark:B3342A cloth_bone:CFC4A8",
                    default_build=dict(lean=.7, narrow_waist=.3)),
    "dancing_bear": whole("dancing_bear", "gaz", "torso_beast_fur", "arms_beast_fur", "legs_beast_fur", "back_bear_tail", less=("torso", "arms", "legs", "shoulder"),
                          feet="tabi_waraji", under="", hands="", weapon="kusarigama", offhand="", scale=1.15,
                          dyes="fur:4E3A2E fur_light:8A6A4C skin:4E3A2E leather:7C4030 cloth_navy:7A2A22 cloth_slate:A33028 bone_ivory:D8CDB4 verdigris:D9A441 "
                               "iron_grey:85868F blood_dark:A33028 ember:FFB347",
                          default_build=dict(bulk=1.5, heavy=1.3, broad=1.4, thick_arms=1.4)),
    # Malhollow (docs/MALHOLLOW.md): a drummer in limestone plate, a fox-masked lurker pale as the pavement, and the falcon
    # of the cove in storm blue, white and gold.
    "drumlad": whole("drumlad", "rombald", "back_drumlad_drums", less=("back", "belt"), feet="tabi_waraji", under=SHINS, hands="", weapon="gravemaul", offhand="",
                     scale=1.08, dyes="fur:56617A fur_light:39415A skin:CFCBBC cloth_slate:39405C cloth_navy:252A40 leather:5A4032 iron_grey:D9A441 "
                     "blood_dark:B3342A bone_ivory:EFE7D2 cloth_bone:EFE7D2 ember:FFB347 cloth_soot:"+SOOT,
                     default_build=dict(bulk=1.0, heavy=.6, broad=1.0, thick_arms=.9)),
    "gryker": whole("gryker_stone", "bandit", "back_gryker_ferns", less=("shoulder",), feet="tabi_waraji", under=SHINS, hands="", weapon="tanto", offhand="tanto", scale=1.0,
                    dyes="fur:7C7B74 fur_light:A8A597 verdigris:4C7A50 iron_grey:7FA765 ember:9FD8A0 skin:B9B5A8 cloth_navy:8E8C84 cloth_slate:A9A69A iron_dark:5A5C60 blood_dark:4F7470 cloth_soot:6E6C66 robe_charcoal:77756E "
                         "cloth_bone:D8D4C6",
                    default_build=dict(lean=.9, narrow_waist=.3)),
    "peregrine": suit("peregrine", "torso_raven", "back_peregrine_wings", "skirt_raven", "sleeves_raven_short",
                      "arms_raven", "legs_raven", arms="", legs="", feet="tabi_waraji", hands="", weapon="naginata", offhand="", scale=1.25,
                      dyes="skin:C99A3A fur:35405A fur_light:5E6E8A iron_grey:D9A441 cloth_slate:5E6E8A cloth_navy:35405A iron_black:2A3040 blood_dark:E0B040 cloth_bone:E8E2D2 ember:F0C040",
                      default_build=dict(lean=.6, narrow_waist=.4, broad=.3)),
    # Howarth Edge (docs/HOWARTH.md): the moor's black hounds, soot from mask to foot with a lamp's ember for eyes; the
    # Barguest is the big one that drags its chain.
    "gytrash": whole("gytrash", "bandit", "back_gytrash_mane", "back_gytrash_tail", "arms_beast_fur", "legs_beast_fur", less=("arms", "legs", "shoulder"), feet="tabi_waraji",
                     under=SHINS, hands="", weapon="tanto", offhand="tanto", scale=1.14,
                     dyes="fur:2B2D3E fur_light:69739A skin:2B2D3E cloth_navy:2C3049 cloth_slate:3A3F5C robe_charcoal:16151A cloth_soot:1B1B24 "
                          "leather:2A262C iron_dark:2E2C34 bone_ivory:CFC4A8 blood_dark:8A3A2A ember:FFB347 cloth_bone:3A3840",
                     default_build=dict(lean=.3, broad=.8, thick_arms=.5)),
    "barguest": whole("barguest", "brute", SLEEVE, "back_barguest_mane", "back_barguest_tail", "torso_beast_fur", "arms_beast_fur", "legs_beast_fur",
                      less=("torso", "arms", "legs", "shoulder", "sleeves"), weapon="kusarigama", offhand="", scale=1.14, hands="",
                      dyes="fur:272836 fur_light:585C74 skin:272836 robe_charcoal:16151A cloth_soot:101014 iron_dark:34343F iron_grey:85868F "
                           "leather:4A3A34 bone_ivory:CFC4A8 blood_dark:8A2F28 ember:FFB347",
                      default_build=dict(bulk=1.1, heavy=.7, broad=1.1, thick_arms=1.0)),
    # The Three Nabs (docs/NABS.md): a sheep rustler in fell green with a stolen fleece's cream, and the boggart of the
    # peat, moss and bog water from mask to foot.
    "rustler": whole("rustler", "bandit", "back_rustler_fleece", less=("shoulder",), feet="tabi_waraji", under=SHINS, hands="", weapon="wakizashi", offhand="",
                     scale=1.0, dyes="fur:2B2830 fur_light:CFC4AC cloth_navy:3A4632 cloth_slate:56603E robe_charcoal:2E3426 leather:6B5540 cloth_bone:EFE7D2 "
                     "blood_dark:B3342A ember:E8E2D0 cloth_soot:"+SOOT,
                     default_build=dict(lean=.7, narrow_waist=.2)),
    "boggart": whole("boggart", "boggart", "torso_beast_fur", "arms_beast_fur", "legs_beast_fur", "skirt_wight_reeds",
                     weapon="gravemaul", offhand="", scale=1.1, hands="",
                     dyes="fur:465238 fur_light:7E8A4C skin:3B382E cloth_soot:5B5E38 leather:3E3228 iron_grey:8C8A5A iron_dark:4A5440 "
                          "bone_ivory:C9C4A0 blood_dark:6A4A30 ember:9FD8A0 cloth_bone:8C8A5A verdigris:43654C cloth_slate:43654C cloth_navy:2E3A2B",
                     default_build=dict(bulk=1.0, heavy=.9, broad=.9, thick_arms=.8)),
    # The two cities' fights (docs/CITIES.md): the self-made mayor in ink robes hung with brass, the invalid with a sword in
    # his walking stick, and the man with the long pole and the lamp.
    "mayor_both": dict(pieces=["head_civ_face_beard_grey_short__hobb", "head_town_kasa", "torso_town_elder", "sleeves_town_elder", "skirt_town_elder",
                               "shoulder_l_emperor_sode", "shoulder_r_emperor_sode", "belt_oni_rope", "back_mayor_lamps", "feet_tabi_waraji", SLEEVE, SHINS],
                       weapon="mayor_mace", offhand="", scale=1.2, default_build=dict(bulk=1.4, heavy=1.5, broad=1.0, thick_arms=.8),
                       dyes=dyed("cloth_bone:4C5278 cloth_slate:A3342B cloth_navy:20222E cloth_soot:20222E iron_black:5A3438 iron_grey:B08A3E "
                                 "iron_dark:3A3440 robe_charcoal:20222E blood_dark:B3342A leather:B08A3E verdigris:B08A3E bone_ivory:B08A3E")),
    "chair_bandit": dict(pieces=["head_civ_face_beard_white__elder", "head_town_icebag", "torso_town_shop", "sleeves_town_shop",
                                 "skirt_town_shop", "back_chair_basket", "feet_tabi_waraji", SLEEVE, SHINS],
                         weapon="wakizashi", offhand="", scale=.98, default_build=dict(lean=.7),
                         dyes=dyed("cloth_navy:6F7F92 cloth_slate:43506A cloth_bone:B3342A cloth_soot:"+SOOT)),
    "knocker_up": dict(pieces=["head_civ_face_beard_dark__daz", "head_town_nightcap", "torso_town_coat", "sleeves_town_coat",
                               "skirt_town_coat", "back_knocker_clock", "legs_town_wraps", "legs_civ_trousers_soot", "feet_tabi_waraji"],
                       weapon="lantern_crook", offhand="", scale=1.14, default_build=dict(lean=1.0, broad=.3),
                       dyes=dyed("ember:FFB347 cloth_slate:3F4C7C cloth_navy:2C3557 cloth_soot:"+SOOT)),
    # The masters of the dungeon halls (docs/DUNGEONS.md), each with a head and a back of its own (tools/parts/make/who/masters.py).
    # Water: the bird itself, paper white over indigo, with its wings folded behind it.
    "heron": suit("heron", "torso_kitsune_do", SLEEVES, HAKAMA, "back_heron_wings", arms="kitsune", legs="kitsune", feet="tabi_waraji",
                  under=SHINS, hands="", weapon="naginata", offhand="", scale=1.1, default_build=dict(lean=.8, narrow_waist=.4),
                  dyes="cloth_slate:E2DCCB cloth_navy:3F4868 cloth_bone:C8D4DE leather:D9DEE0 iron_grey:8FA3BA blood_dark:3F4868 "
                       "bone_ivory:D9A441 ember:3FE0B0"),
    # Fire: a lit paper lantern under a candle snuffer, and the candles he keeps count of on a rack.
    "wickkeeper": whole("wickkeeper", "seer", SLEEVE, "back_wickkeeper_candles", less=("back_seer_moon",), feet="tabi_waraji", under=SHINS,
                        hands="", weapon="lantern_crook", offhand="", scale=1.12, default_build=dict(lean=.5, narrow_waist=.2),
                        dyes="cloth_slate:A3442B robe_charcoal:5E3A44 cloth_soot:241C24 cloth_bone:E8D9B0 ember:FFB347 iron_grey:D9A441 "
                             "leather:8A4A22"),
    # Paper: a blank mask with one stroke on it, a writing brush for a topknot, blank pages for a collar and a skirt.
    "unwritten": suit("unwritten", "torso_kitsune_do", SLEEVES, HAKAMA, "skirt_unwritten_sheets", "back_unwritten_pages", arms="kitsune",
                      legs="kitsune", feet="tabi_waraji", under=SHINS, hands="", weapon="tanto", offhand="tanto", scale=1.1,
                      default_build=dict(lean=.8, narrow_waist=.5),
                      dyes="cloth_slate:EFE7D2 cloth_navy:20222E cloth_bone:EFE7D2 leather:B8A47A iron_grey:20222E blood_dark:20222E ember:D23A2A"),
    # Stone: the thirteenth of a ring of standing stones, which wears the other twelve.
    "thirteenth": whole("thirteenth", "brute", ROPE, SLEEVE, "back_thirteenth_ring", "shoulder_l_thirteenth_stone", "shoulder_r_thirteenth_stone",
                        less=("shoulder_l_brute_stone", "shoulder_r_brute_stone"), weapon="nodachi", offhand="", scale=1.2,
                        default_build=dict(bulk=.6, broad=.9, heavy=.6, thick_arms=.6),
                        dyes="iron_black:4F565C robe_charcoal:333A44 iron_grey:7C847F iron_dark:5A625F verdigris:56705A bone_ivory:A9AEA6 "
                             "leather:4A5148 cloth_bone:C9BE9E cloth_soot:2A2F38 blood_dark:4F565C ember:3FE0B0"),
    # Wood: an old gardener with a bonsai on his head and roots for a beard, and the shears.
    "shears": whole("shears", "poacher", SLEEVE, "back_shears_mino", less=("back_poacher_mino",), feet="tabi_waraji", under=SHINS, hands="",
                    weapon="shears_giant", offhand="", scale=1.22, default_build=dict(bulk=.9, broad=1.0, thick_arms=.9, heavy=.4),
                    dyes="cloth_slate:4F6B45 cloth_navy:565C4C cloth_bone:A98F55 leather:6B4A2E iron_grey:8FA08A iron_dark:3F4A3A blood_dark:B3342A "
                         "cloth_soot:252C22 verdigris:6E8F5A robe_charcoal:2E3A2B ember:3FE0B0 skin:9A8A6A"),
    # Thunder: a storm of curls, a drum for a belly, seven more at his back and a stick in each hand.
    "thunderhide": whole("thunderhide", "gaz", "belt_thunderhide_drum", "back_thunderhide_drums", less=("shoulder_l_gaz_lid",), under="", hands="",
                         weapon="thunderhide_bachi", offhand="thunderhide_bachi", scale=1.25,
                         default_build=dict(bulk=1.5, heavy=1.2, broad=1.4, thick_arms=1.4),
                         dyes="skin:6F6A8C cloth_slate:8E2A25 cloth_navy:2A2230 cloth_bone:E2D6B8 leather:4A3440 iron_grey:C9A24A iron_dark:8E2A25 "
                              "blood_dark:C9A24A cloth_soot:221C26 verdigris:8A6CC8 robe_charcoal:2A2230 ember:FFB347"),
    # Glass: a craftsman among his armoured servants: smith's apron, soot cloth, cheeks like two fire doors, his work racked
    # behind him and the pipe with its gather in hand, so that he is not one more teal samurai (the play-test of 24 Dec).
    "glassblower": suit("glassblower", "torso_town_smith", "skirt_town_shop", "sleeves_town_smith", "arms_town_smith", "back_glassblower_orbs",
                        "legs_shins_soot", arms="", legs="", feet="tabi_waraji", sleeve="", under="", hands="", weapon="glassblower_pipe",
                        offhand="", scale=1.3, default_build=dict(broad=1.0, thick_arms=.9, bulk=.7),
                        dyes="cloth_slate:51424A cloth_navy:51424A cloth_bone:7A4229 leather:7A4229 iron_grey:BFEFE6 iron_dark:6B2E1E blood_dark:D9A441 bone_ivory:EFE0C0 "
                             "cloth_soot:171416 verdigris:6FB8B0 robe_charcoal:231C20 ember:FF8A3A iron_black:2F2A30 skin:B5533A"),
    # Auntie Dashi, the Broth Master of the Midnight Noodle House: a shopkeeper's robe and apron in the house's indigo, her
    # ladle (a stockpot on a pole, wpn_dashi_ladle.glb), a pot lid on the other arm, and the stock itself on her back.
    "dashi": dict(pieces=["head_dashi", "torso_town_shop", "skirt_town_shop", "sleeves_town_shop", SLEEVE, "back_dashi_stockpot",
                          SHINS, "feet_tabi_waraji"],
                  dyes=dyed("skin:C89A78 cloth_slate:434D72 cloth_navy:434D72 cloth_bone:E8E2D2 cloth_soot:2B2A36 blood_dark:C93A2C "
                            "robe_charcoal:1E2440 leather:8A5A34 iron_grey:D9A441 iron_dark:3A3F4C ember:FF8A3A bone_ivory:EFE7D2 verdigris:B9774F"),
                  weapon="dashi_ladle", offhand="shield_bandit_round", scale=1.3, default_build=dict(bulk=1.3, heavy=1.0, broad=1.0, thick_arms=1.0)),
    # The hero's starting clothes, on offer: only `?outfit=start` wears them (mod_wear.json has what the hero wears).
    "start": whole("heir_face", "start", "hair_heir_locks", feet="tabi_waraji", under=SHINS, hands="", default_build=dict(lean=.3, broad=.2)),
    "lesser1": whole("ashigaru", "thrall", "back_sthrall_wood", feet="tabi_waraji", under="", hands="", scale=1.0,
                     dyes="cloth_slate:9A6236 cloth_navy:3A2C2C cloth_bone:CDB88A leather:A8884E iron_grey:6E5A3A iron_dark:B8682C blood_dark:B8682C",
                     weapon="cleaver", default_build=dict(lean=.6)),
    "lesser2": whole("lesser_lurker", "bandit", "back_slurker_sail", "back_slurker_tail", "arms_slurker_fins", feet="tabi_waraji", under=SHINS, hands="", scale=1.0,
                     dyes="cloth_navy:2C625E cloth_slate:45897F iron_dark:3F7F78 blood_dark:D2452E cloth_soot:1E3C3C verdigris:3F7F78 bone_ivory:E8A05A skin:3F7F78 leather:2A4644",
                     weapon="tanto", offhand="tanto", default_build=dict(lean=.9, narrow_waist=.3)),
    "lesser3": whole("lesser_bucket", "gaz", "back_forge_bellows", under="", hands="", scale=1.0, dyes="skin:7A5A4C leather:8A5A36 iron_grey:D9A441 iron_dark:6C6468",
                     weapon="forge_sledge", offhand="", default_build=dict(broad=.8, thick_arms=.7, bulk=.5)),
    "lesser4": suit("karasu_lesser4", "torso_raven", "back_peregrine_wings", "skirt_raven", "sleeves_raven_short", "arms_raven",
                    "legs_raven", arms="", legs="", feet="tabi_waraji", hands="", weapon="naginata", scale=1.0,
                    dyes="cloth_slate:8E2A32 cloth_navy:2A2638 iron_black:454B66 blood_dark:C23A2C cloth_bone:D9A441 fur:2E3048 fur_light:8E2A32 iron_grey:D9A441",
                    default_build=dict(lean=.5, broad=.2)),
    "lesser5": whole("lesser_brazier", "pyre", SLEEVE, "back_pyreguard_flames", less=("back",), weapon="naginata", scale=.9, dyes="iron_dark:6E2F34 iron_grey:D9A441 cloth_soot:33343F",
                     default_build=dict(bulk=.2, broad=.3)),
    # The Sworn, the tower's guards: each in the colours of its floor's master, with one mass of its own (who/identities.py).
    "elite1": whole("sworn_blade", "sblade", "sleeves_armour_short", "arms_keeper_kote", SLEEVE, feet="tabi_waraji", under=SHINS, weapon="nodachi",
                    dyes="iron_dark:3A3844 cloth_navy:2B2730 cloth_bone:D9A441 iron_grey:C8862E cloth_slate:B8682C robe_charcoal:2B2730 cloth_soot:2B2730",
                    default_build=dict(lean=.7, broad=.5, narrow_waist=.5)),
    "elite2": whole("sworn_mallet", "smaul", SLEEVE, "arms_furnace_kote", "legs_furnace_suneate", weapon="kanabo", offhand="shield_smaul_lid",
                    dyes="iron_dark:B03628 iron_black:B03628 iron_grey:EFE7D2 cloth_navy:2B2E3E cloth_bone:EFE7D2 robe_charcoal:2B2E3E cloth_soot:2B2E3E ember:D9A441",
                    default_build=dict(bulk=1.3, heavy=1.2, broad=1.2, thick_arms=1.2)),
    "elite3": whole("sworn_key", "svault", SLEEVE, "torso_poacher_jacket", "sleeves_poacher_short", "skirt_gaz_hide", "arms_gaz_wraps", "legs_gaz_wraps",
                    weapon="katana", offhand="tanto",
                    dyes="iron_dark:3C3A42 iron_grey:B08A4A cloth_bone:9A3A30 cloth_navy:3A2E2A cloth_slate:7A6242 leather:6E4A2E robe_charcoal:3A2E2A cloth_soot:4A332E",
                    default_build=dict(broad=.8, bulk=.5, thick_arms=.5)),
    "elite4": whole("sworn_roof", "stower", SLEEVE, "arms_keeper_kote", feet="tabi_waraji", under=SHINS, weapon="bell_staff",
                    dyes="iron_dark:9A2E34 iron_grey:D9A441 cloth_bone:D9A441 cloth_navy:252432 cloth_soot:252432 robe_charcoal:252432 ember:FFB347",
                    default_build=dict(lean=.3, broad=.5)),
    "elite5": whole("sworn_moon", "keeper", SLEEVE, "back_smoon_horo", weapon="katana", offhand="wakizashi",
                    dyes="iron_dark:565B68 iron_grey:B08A4A cloth_bone:3B3448 cloth_navy:2C2936 cloth_slate:3B3448 cloth_soot:2C2936 robe_charcoal:2C2936",
                    default_build=dict(lean=.2, broad=.6)),
}
# Weathered (the lead's note of 2 January 2027; the theme is dark feudal, worn leather and dull steel): these kinds' colours are held under a
# ceiling by hue, gold down to old brass. One accent a figure; metal plates are steel. Embers and skin keep theirs.
WEATHERED = {"elite1", "elite2", "elite3", "elite4", "elite5", "lesser1", "lesser2", "lesser3", "lesser4", "lesser5", "abbess", "precentor",
             "jamsheed", "guardian2", "king", "mayor_both", "chair_bandit", "knocker_up"}
GLOWS = ("ember", "skin")


def weathered(name, rgb):
    """One colour (sRGB, 0 to 1) as years of rain leave it. Done twice it stays the same."""
    h, s, v = colorsys.rgb_to_hsv(*rgb)
    h *= 360
    if name.startswith(GLOWS):
        return rgb
    if s < .2:
        most = (1, .80)
    elif h < 18 or h > 335:
        most = (.64, .52)
    elif h < 28:
        most = (.52, .52)
    elif h < 60:
        most = (.46, .60) if s > .4 else (1, .80)
    else:
        most = (.44, .52)
    return colorsys.hsv_to_rgb(h/360, min(s, most[0]), min(v, most[1]))


for kind in WEATHERED:
    WEAR[kind]["dyes"] = {n: "".join(f"{round(c*255):02X}" for c in weathered(n, [int(c[i:i+2], 16)/255 for i in (0, 2, 4)]))
                          for n, c in WEAR[kind]["dyes"].items()}
WORN_OLD = {p for k in WEATHERED for p in WEAR[k]["pieces"]} - {p for k, o in WEAR.items() if k not in WEATHERED for p in o["pieces"]}
WORN_OLD = {p for p in WORN_OLD if "_town_" not in p and "_civ_" not in p}  # the townsfolk wear those


def aged(piece, mat):
    """A material's colour as the piece is saved: weathered where only those kinds wear it."""
    c = mat["pbrMetallicRoughness"]["baseColorFactor"]
    if piece not in WORN_OLD:
        return c
    srgb = [12.92*q if q <= .0031308 else 1.055*q**(1/2.4)-.055 for q in c[:3]]
    new = weathered(mat["name"], srgb)
    return [*((q/12.92 if q <= .04045 else ((q+.055)/1.055)**2.4) for q in new), *c[3:]] if max(abs(a-b) for a, b in zip(new, srgb)) > .002 else c


WEAPONS = sorted(p.stem for q in ("wpn_*.glb", "shield_*.glb") for p in PARTS.glob(q))

BELLS, SHORT = (SLEEVE, SHINS), (SHINS,)
COAT = ("legs_civ_trousers_soot", "legs_town_wraps")  # plain trousers under the winter coat
# Townsfolk keep their own face, hair and build (in the manifest) and take a drawn set: (set, headwear, what is worn
# under it, colours). The main cloth is cloth_slate for the farmer, smith and weaver, cloth_navy for the shopkeeper
# and cloth_bone for the elder.
TOWN = {
    "npc_elder": ("elder", "zukin", BELLS, "cloth_slate:5C4654 cloth_navy:3B3040"),
    "npc_alchemist": ("elder", "zukin", BELLS, "cloth_bone:7C938C cloth_slate:3F6462 cloth_navy:2C4645"),
    "npc_smith": ("smith", "smithcloth", ("legs_town_wraps",), "cloth_slate:744838 cloth_navy:33303A"),
    "npc_store": ("haori", "", BELLS, "cloth_navy:2F4F4E cloth_slate:B5A27E"),
    "npc_fisher": ("farmer", "kasa", SHORT, "cloth_slate:3D5B70"),
    "npc_ranger": ("coat", "zukin", COAT, "cloth_slate:304A46 cloth_navy:22323A cloth_bone:B9AE98 robe_charcoal:3A3F42 scarf:2A3E42"),
    "npc_nan": ("weaver", "kerchief", BELLS, "cloth_slate:6E4C5C cloth_navy:44364A"),
    "npc_task": ("shop", "kerchief", BELLS, "cloth_navy:4C3138 cloth_slate:76504A cloth_bone:B49A6A"),
    "npc_hobb": ("coat", "kasa", COAT, "cloth_slate:66745F cloth_navy:4F3C32 cloth_bone:D9CFB8"),
    "npc_kayleigh": ("weaver", "", BELLS, "cloth_slate:80694F cloth_navy:2F3E4C leather:A5402F"),
    "npc_ketch": ("farmer", "hachimaki", SHORT, "cloth_slate:44605F cloth_navy:32333E cloth_bone:8E3A30"),
    "npc_dunn": ("haori", "", BELLS, "cloth_navy:343F60 cloth_slate:8A8EA0"),
    "npc_tyler": ("elder", "zukin", BELLS, "cloth_bone:7A7080 cloth_slate:463A54 cloth_navy:3C3148"),
    "npc_daz": ("shop", "hachimaki", BELLS, "cloth_navy:425F64 cloth_slate:6C8A88 cloth_bone:A08A62"),
    "npc_villager0": ("farmer", "", SHORT, "cloth_slate:74503F"),
    "npc_villager1": ("shop", "hachimaki", BELLS, "cloth_navy:3B4A55 cloth_slate:5D6E7A"),
    "npc_villager2": ("weaver", "kerchief", BELLS, "cloth_slate:7E6644 cloth_navy:5C3038"),
    # Toffley and the moor (docs/TOFFLEY.md): the tea house's lady, the girl on the green, the man of the baths, the walker
    # at the Cow and Calf, and the giant Rombald's wife, grey as the gritstone.
    "npc_hetty": ("weaver", "kerchief", BELLS, "cloth_slate:B3A07E cloth_navy:8A352C cloth_bone:EFE7D2"),
    "npc_maryjane": ("weaver", "", BELLS, "cloth_slate:3A4675 cloth_navy:262C49 leather:B9A98C blood_dark:D23A2A"),
    "npc_butterfield": ("haori", "", BELLS, "cloth_navy:4E8272 cloth_slate:D8CFB8"),
    "npc_wesley": ("coat", "kasa", COAT, "cloth_slate:43654C cloth_navy:2C4234 cloth_bone:C9BE9C"),
    "npc_missus": ("weaver", "kerchief", (*BELLS, "back_rombald_mino"), "cloth_slate:69768F cloth_navy:7A302A cloth_bone:A9A493"),
    # The Strid Woods: the prior in paper white and indigo, his drill sergeant, the lad at the Strid. Saltcote: the mill's
    # master in sober black and brass, the dyer in her own indigo, the weaver who brews on the quiet.
    "npc_prior": ("elder", "kasa", BELLS, "cloth_bone:E2DAC5 cloth_slate:2C3557 cloth_navy:20263F"),
    "npc_agnes": ("shop", "hachimaki", BELLS, "cloth_navy:2C3557 cloth_slate:D9D2BE cloth_bone:B3342A"),
    "npc_kyle": ("farmer", "", SHORT, "cloth_slate:5F6A4E cloth_navy:3A3436 cloth_bone:B3342A"),
    "npc_titus": ("haori", "", BELLS, "cloth_navy:2A2C38 cloth_slate:B08A3E cloth_bone:D9A441"),
    "npc_nell": ("weaver", "kerchief", BELLS, "cloth_slate:3A4675 cloth_navy:262C49 cloth_bone:B3342A"),
    "npc_baz": ("smith", "smithcloth", ("legs_town_wraps",), "cloth_slate:6A6258 cloth_navy:33303A cloth_bone:CFC4A8"),
    # Brimstone Rocks: the scribe of the Writing Desk in paper and ink, the lad who runs the Crow Road, the wise woman of
    # the springs. Malhollow: the shepherd under his straw cape, the queen of the foss with the moon at her back, the climber.
    "npc_scrawl": ("elder", "zukin", BELLS, "cloth_bone:CFC4A8 cloth_slate:2E3038 cloth_navy:20222E"),
    "npc_nipper": ("coat", "hachimaki", COAT, "cloth_slate:7A5A40 cloth_navy:3A3436 cloth_bone:CFC4A8"),
    "npc_shipton": ("weaver", "kerchief", BELLS, "cloth_slate:4A3A4E cloth_navy:2E2634 cloth_bone:8E8A84"),
    "npc_shep": ("coat", "kasa", COAT, "cloth_slate:5F6A4E cloth_navy:3A3A30 cloth_bone:E8E2D2"),
    "npc_jenny": ("weaver", "", (*BELLS, "back_seer_moon"), "cloth_slate:9FC4C0 cloth_navy:4E8272 cloth_bone:EFE7D2 leather:D9DEE0"),
    "npc_tup": ("smith", "hachimaki", ("legs_town_wraps",), "cloth_slate:7A4A3A cloth_navy:33303A cloth_bone:E8E2D2"),
    # Howarth: the three sisters in parsonage grey with ink-black sashes (the eldest writes, the middle one walks the moor,
    # the youngest keeps the house), their brother in a painter's stained red, and Cath, who is all the colour of mist.
    "npc_currer": ("weaver", "", BELLS, "cloth_slate:5A5C66 cloth_navy:20222E cloth_bone:E2DAC5"),
    "npc_ellis": ("coat", "", COAT, "cloth_slate:4E5668 cloth_navy:262A38 cloth_bone:B4B0A6"),
    "npc_acton": ("weaver", "kerchief", BELLS, "cloth_slate:77808C cloth_navy:3A4150 cloth_bone:EFE7D2"),
    "npc_branwell": ("shop", "", BELLS, "cloth_navy:7A302A cloth_slate:3A3436 cloth_bone:B08A3E"),
    "npc_cath": ("weaver", "", BELLS, "cloth_slate:DCE4EA cloth_navy:B9C8D4 cloth_bone:F2EFE4 leather:D9DEE0"),
    # Hawton: the timekeeper in inn-keeper's brown with a paper-white apron, and the three runners in short kit, each with
    # a headband of their own colour (Dot's red, Bob's indigo, Joss's gold).
    "npc_tick": ("coat", "", COAT, "cloth_slate:6A5A48 cloth_navy:3A3436 cloth_bone:EFE7D2"),
    "npc_dot": ("farmer", "hachimaki", SHORT, "cloth_slate:D9D2BE cloth_navy:5A5348 cloth_bone:B3342A"),
    "npc_bob": ("farmer", "hachimaki", SHORT, "cloth_slate:8C8468 cloth_navy:3A3436 cloth_bone:2C3557"),
    "npc_joss": ("farmer", "hachimaki", SHORT, "cloth_slate:4E5A4C cloth_navy:2A2C38 cloth_bone:E0B040"),
    # The twelve who come to live in Ballusbag once their own land is calm (game/scripts/homecoming.gd), each in its colours:
    # the scarecrow woman under her straw, the big woodsman, the eel seller, the waller, a king's last tax man, a sweep, a
    # ronin who got a hat, a monk with his bell, the woman of the crows, the shepherd lad, a wife out of the mist, a runner.
    "npc_home_meadow": ("weaver", "kasa", (*BELLS, "back_poacher_mino"), "cloth_slate:C2A65A cloth_navy:5F6A3A cloth_bone:B3342A"),
    "npc_home_forest": ("smith", "smithcloth", ("legs_town_wraps", "back_rombald_mino"), "cloth_slate:3F5A40 cloth_navy:2E3A2B cloth_bone:C9B98A"),
    "npc_home_marsh": ("weaver", "kerchief", (*BELLS, "belt_slinger_pouch"), "cloth_slate:4E8272 cloth_navy:2C4645 cloth_bone:C9B98A"),
    "npc_home_quarry": ("smith", "hachimaki", ("legs_town_wraps",), "cloth_slate:8A8478 cloth_navy:4A4A52 cloth_bone:D9A441"),
    "npc_home_ruins": ("haori", "", (*BELLS, "back_pyre_banner"), "cloth_navy:6E2A34 cloth_slate:C9A24A cloth_bone:EFE7D2"),
    "npc_home_ashlands": ("farmer", "zukin", SHORT, "cloth_slate:3A3436 cloth_navy:26222A cloth_bone:FF8A3A robe_charcoal:2A2428"),
    "npc_home_moor": ("elder", "kasa", (*BELLS, "belt_bahtat_saya"), "cloth_bone:5F4A6A cloth_slate:B4BDBD cloth_navy:33283C"),
    "npc_home_strid": ("elder", "zukin", (*BELLS, "back_precentor_bell"), "cloth_bone:E2DAC5 cloth_slate:3F6462 cloth_navy:2C3557"),
    "npc_home_brim": ("weaver", "", (*BELLS, "back_wight_shell"), "cloth_slate:20222E cloth_navy:14151E cloth_bone:D9A441"),
    "npc_home_cove": ("farmer", "kasa", SHORT, "cloth_slate:D9DEE0 cloth_navy:4E6A78 cloth_bone:5F86A8"),
    "npc_home_edge": ("coat", "zukin", COAT, "cloth_slate:8E8C98 cloth_navy:4E4654 cloth_bone:D8D2C6 robe_charcoal:6A6672"),
    "npc_home_nab": ("farmer", "hachimaki", SHORT, "cloth_slate:9EBE74 cloth_navy:3A3436 cloth_bone:A9703A"),
    # The Nowt Sea: the coxswain under straw against the spray, the cruiser's captain in navy and brass, the keeper of her
    # griffins in leather brown with a red band, the Major in a flier's sand and green, and the crew, hooded in indigo.
    "npc_peg": ("coat", "peg", COAT, "cloth_slate:4E6E86 cloth_navy:33303A cloth_bone:D8CFBC"),
    "npc_halyard": ("elder", "halyard", BELLS, "cloth_bone:27304F cloth_slate:D9A441 cloth_navy:1B2140"),
    "npc_verna": ("smith", "verna", ("legs_town_wraps",), "cloth_slate:8A5A34 cloth_navy:33303A cloth_bone:D23A2A"),
    "npc_binh": ("haori", "", BELLS, "cloth_navy:43654C cloth_slate:B9A57A cloth_bone:EFE7D2"),
    "npc_hand": ("farmer", "zukin", SHORT, "cloth_slate:2C3557 cloth_navy:1B2140 cloth_bone:D23A2A"),
    # The Illumination: a captain in every colour the lamps come in, and a crew that cannot hide in what it wears.
    "npc_maud": ("elder", "maud", BELLS, "cloth_bone:D23A2A cloth_slate:E8B23A cloth_navy:1F7A6B"),
    "npc_spark": ("farmer", "hachimaki", SHORT, "cloth_slate:E8B23A cloth_navy:B3342A cloth_bone:EFE7D2"),
    # The two cities (docs/CITIES.md). Toffley: the Keeper of the Waters starched to paper, the old shinobi in his cap and
    # pine, the market's queen in her shawls, the Alderman in claret and brass. Saltcote: the preacher in ink with white
    # bands, the schoolmistress, the master dyer with indigo to the wrists, the mill's daughter dressed for a part.
    "npc_ada": ("weaver", "starch", BELLS, "cloth_slate:B9C0C6 cloth_navy:2C3557 cloth_bone:EFE7D2 leather:B08A3E"),
    "npc_sensei": ("elder", "flatcap", BELLS, "cloth_bone:45544A cloth_slate:2A2C38 cloth_navy:30323C"),
    "npc_winnie": ("weaver", "threehats", (*BELLS, "back_rombald_mino"),
                   "cloth_slate:54404E cloth_navy:2C3557 cloth_bone:8E8A84 leather:4E5A4C iron_grey:69768F"),
    "npc_gideon": ("haori", "alderman", BELLS, "cloth_navy:5A3438 cloth_slate:3A3038 cloth_bone:D9A441"),
    "npc_enoch": ("elder", "preacher", BELLS, "cloth_bone:262730 cloth_slate:D9D2BE cloth_navy:1B1C24"),
    "npc_pegg": ("weaver", "owlbun", BELLS, "cloth_slate:3E5248 cloth_navy:2A2C38 cloth_bone:EFE7D2 blood_dark:B3342A"),
    "npc_silas": ("smith", "dyer", ("legs_town_wraps", "hands_guardian2_wraps"),
                  "cloth_slate:4A5578 cloth_navy:262C49 cloth_bone:A9A493 leather:4A3F38 cloth_white:262E5C"),
    "npc_ottoline": ("weaver", "diva", BELLS, "cloth_slate:E2DAC5 cloth_navy:7A302A cloth_bone:B08A3E blood_dark:9A3A30"),
    # The King of Nowt in a robe as grand as he says, and Wyn, who sells wool and wears the stock.
    "npc_nowt": ("elder", "", BELLS, "cloth_bone:7A2438 cloth_slate:D9A441 cloth_navy:EFE7D2"),
    "npc_wyn": ("farmer", "zukin", SHORT, "cloth_slate:3FA58A cloth_navy:7C4A3A cloth_bone:E8B23A"),
    # Round three: the auctioneer in slate with a brass band, the sheep breeder in moss under a fleece cape with a red
    # headband, the printer in her apron, inked to the elbows, and the painter brother in a paper smock with red hair.
    "npc_eddie": ("haori", "hachimaki", BELLS, "cloth_navy:3A4150 cloth_slate:8F7A50 cloth_bone:D9A441"),
    "npc_tupp": ("farmer", "hachimaki", (*SHORT, "back_poacher_mino"),
                 "cloth_slate:4E5A4C cloth_navy:3A3436 cloth_bone:B3342A"),
    "npc_inkpen": ("shop", "kerchief", (*BELLS, "hands_guardian2_wraps"),
                   "cloth_navy:5A5C66 cloth_slate:2A2C38 cloth_bone:A9A493 cloth_white:20263F"),
    "npc_bran": ("shop", "", (SHINS, "hands_guardian2_wraps"),
                 "cloth_navy:B9B09A cloth_slate:2C3557 cloth_bone:7A302A cloth_white:5C3038"),
    # Round five, Lido Bank: the lifeguard in her red with a paper headband, the bandmaster in band green and brass.
    "npc_olive": ("farmer", "hachimaki", SHORT, "cloth_slate:B3342A cloth_navy:E2DAC5 cloth_bone:EFE7D2 leather:8A5A34"),
    "npc_horace": ("elder", "", BELLS, "cloth_bone:2F4A3C cloth_slate:D9A441 cloth_navy:1E2A24 blood_dark:D9A441"),
    # The Dye Wharf: the master dyer in weld and indigo with madder to the elbows, the bargee under straw in a faded rain cape.
    "npc_mordant": ("weaver", "kerchief", (*BELLS, "hands_guardian2_wraps"),
                    "cloth_slate:2C3557 cloth_navy:262C49 cloth_bone:A08C3C cloth_white:7E2B2A leather:4A3F38"),
    "npc_sumi": ("elder", "hachimaki", BELLS, "cloth_bone:33374A cloth_slate:D9CDB0 cloth_navy:1B2030"),  # Old Sumi (bouts.gd)
    "npc_bywater": ("coat", "kasa", COAT, "cloth_slate:5F6E7A cloth_navy:3A3A40 cloth_bone:C4B79C"),
}
# Builds and what is held, of those who had no outfit before TOWN dressed them. Their faces are in FOLK.
NEW_FACES = {
    "npc_hetty": dict(default_build=dict(heavy=.6, bulk=.4), scale=.94),
    "npc_maryjane": dict(default_build=dict(lean=.5, narrow_waist=.4), scale=.92),
    "npc_butterfield": dict(default_build=dict(heavy=.7, broad=.4)),
    "npc_wesley": dict(default_build=dict(lean=.5), scale=.96),
    "npc_missus": dict(scale=1.0,
                       default_build=dict(bulk=1.3, heavy=1.1, broad=1.1, thick_arms=1.2)),
    "npc_prior": dict(default_build=dict(heavy=.4, broad=.3), scale=1.02),
    "npc_agnes": dict(default_build=dict(broad=.6, thick_arms=.5), scale=1.02),
    "npc_kyle": dict(default_build=dict(lean=.7), scale=.9),
    "npc_titus": dict(default_build=dict(heavy=.8, broad=.5), scale=1.06),
    "npc_nell": dict(default_build=dict(lean=.2), scale=.95),
    "npc_baz": dict(default_build=dict(lean=.5), scale=.98),
    "npc_scrawl": dict(default_build=dict(lean=.7), scale=.97),
    "npc_nipper": dict(default_build=dict(lean=.6), scale=.84),
    "npc_shipton": dict(default_build=dict(heavy=.5, bulk=.3), scale=.9),
    "npc_shep": dict(default_build=dict(broad=.3), scale=.98),
    "npc_jenny": dict(default_build=dict(lean=.6, narrow_waist=.5), scale=1.06),
    "npc_tup": dict(default_build=dict(lean=.4, thick_arms=.5), scale=.98),
    "npc_currer": dict(default_build=dict(lean=.5), scale=.9),
    "npc_ellis": dict(default_build=dict(lean=.6, broad=.2), scale=1.0),
    "npc_acton": dict(default_build=dict(lean=.4, narrow_waist=.3), scale=.93),
    "npc_branwell": dict(default_build=dict(lean=.6), scale=.97),
    "npc_cath": dict(default_build=dict(lean=.8, narrow_waist=.6), scale=.98),
    "npc_tick": dict(default_build=dict(heavy=.6, broad=.3), scale=.98),
    "npc_dot": dict(default_build=dict(lean=.8, narrow_waist=.4), scale=.9),
    "npc_bob": dict(default_build=dict(lean=.7), scale=1.0),
    "npc_joss": dict(default_build=dict(lean=.9, thick_arms=.2), scale=1.04),
    "npc_home_meadow": dict(default_build=dict(heavy=.5, broad=.2), scale=.93, weapon="farm_sickle", offhand=""),
    "npc_home_forest": dict(default_build=dict(bulk=1.2, broad=1.2, thick_arms=1.2), scale=1.22),
    "npc_home_marsh": dict(default_build=dict(heavy=.9, bulk=.4), scale=.9),
    "npc_home_quarry": dict(default_build=dict(broad=.9, thick_arms=.9), scale=1.0, weapon="pickaxe", offhand=""),
    "npc_home_ruins": dict(default_build=dict(heavy=.9, bulk=.5), scale=.96),
    "npc_home_ashlands": dict(default_build=dict(lean=.9), scale=.86),
    "npc_home_moor": dict(default_build=dict(lean=.7), scale=1.05),
    "npc_home_strid": dict(default_build=dict(heavy=.8, bulk=.3), scale=.94),
    "npc_home_brim": dict(default_build=dict(lean=.8), scale=.95),
    "npc_home_cove": dict(default_build=dict(lean=.6), scale=.88),
    "npc_home_edge": dict(default_build=dict(heavy=.4), scale=.92, weapon="lantern_crook", offhand=""),
    "npc_home_nab": dict(default_build=dict(lean=.9), scale=1.0),
    "npc_peg": dict(default_build=dict(broad=.4, thick_arms=.4), scale=.95),
    "npc_halyard": dict(default_build=dict(broad=.5, lean=.2), scale=1.05),
    "npc_verna": dict(default_build=dict(broad=.4, thick_arms=.5), scale=1.0),
    "npc_binh": dict(default_build=dict(lean=.6), scale=.96),
    "npc_hand": dict(default_build=dict(lean=.6, broad=.2), scale=.97),
    "npc_maud": dict(default_build=dict(broad=.5, thick_arms=.4), scale=1.04),
    "npc_spark": dict(default_build=dict(lean=.6), scale=.96),
    "npc_ada": dict(default_build=dict(broad=.3, narrow_waist=.2), scale=.98),
    "npc_sensei": dict(default_build=dict(lean=.6), scale=.9),
    "npc_winnie": dict(default_build=dict(heavy=.8, bulk=.5), scale=.93),
    "npc_gideon": dict(default_build=dict(heavy=1.2, bulk=.8, broad=.5), scale=1.02),
    "npc_enoch": dict(default_build=dict(lean=.9), scale=1.04),
    "npc_pegg": dict(default_build=dict(lean=.6, narrow_waist=.4), scale=.95),
    "npc_silas": dict(default_build=dict(broad=.6, thick_arms=.6), scale=1.0),
    "npc_ottoline": dict(default_build=dict(lean=.4, narrow_waist=.5), scale=.96),
    "npc_nowt": dict(default_build=dict(heavy=.5, bulk=.3), scale=.86),
    "npc_wyn": dict(default_build=dict(heavy=.4, thick_arms=.3), scale=.92),
    "npc_eddie": dict(default_build=dict(lean=1.0), scale=.99),
    "npc_tupp": dict(default_build=dict(broad=1.0, thick_arms=.8, bulk=.4), scale=1.04),
    "npc_inkpen": dict(default_build=dict(heavy=.3, broad=.3), scale=.93),
    "npc_bran": dict(default_build=dict(lean=.9), scale=.97),
    "npc_olive": dict(default_build=dict(broad=.8, thick_arms=.6), scale=1.02),
    "npc_horace": dict(default_build=dict(heavy=1.0, broad=.4), scale=1.0),
    "npc_mordant": dict(default_build=dict(broad=.7, thick_arms=.8), scale=1.0),
    "npc_sumi": dict(default_build=dict(lean=.7), scale=.94),
    "npc_bywater": dict(default_build=dict(heavy=.9, bulk=.4), scale=.96),
}


# Whose face is whose: a face, hair and more of tools/folk_parts.py (`-`: none; two extras are joined with +), the skin, the
# hair's colour, the eyes'. People who stand near one another differ in face, hair or skin. Under a hat that covers the hair
# only its front shows (locks_folk_long or _short, by what the hair is).
FAIR, PEACH, TAN, BROWN, DEEP, PALE = "E8B994", "DDA27C", "C98E66", "A8704C", "8A5A3E", "E9C7A8"
BLACK, DARK, CHESTNUT, AUBURN, GREY, WHITE, SANDY, COPPER = "2A2430", "3E2A22", "6A3E28", "8E4A2A", "8E8A86", "D8D4CA", "A9804E", "A3442B"
HAZEL, OAK, SLATE, MOSS = "7A4C2C", "5C3A24", "5A6E86", "4E6E5A"
FOLK = {
    # Ballusbag
    "npc_elder": ("gaunt", "-", "beard_long", FAIR, WHITE, SLATE), "npc_alchemist": ("dame", "bun", "specs", TAN, DARK, MOSS),
    "npc_smith": ("man", "crop", "beard_full", "BA805B", BLACK, OAK), "npc_store": ("jolly", "topknot", "-", PEACH, DARK, HAZEL),
    "npc_fisher": ("grandad", "crop", "beard_full", "BC8565", GREY, SLATE), "npc_ranger": ("bold", "tail", "scarf", BROWN, BLACK, MOSS),
    "npc_nan": ("nan", "bun", "specs", PALE, WHITE, HAZEL), "npc_oswin": ("gaunt", "crop", "beard_full", TAN, GREY, SLATE),
    "npc_task": ("lass", "tail", "-", FAIR, SANDY, SLATE), "npc_hobb": ("gaffer", "wisps", "beard_tache", PEACH, WHITE, OAK),
    "npc_kayleigh": ("bairn", "plaits", "-", FAIR, AUBURN, MOSS), "npc_ketch": ("rogue", "crop", "-", BROWN, BLACK, OAK),
    "npc_dunn": ("gaunt", "crop", "specs", PALE, CHESTNUT, SLATE), "npc_tyler": ("lad", "crop", "scarf", PEACH, DARK, HAZEL),
    "npc_daz": ("rogue", "topknot", "beard_full", TAN, CHESTNUT, HAZEL), "npc_villager0": ("lad", "curly", "-", DEEP, BLACK, OAK),
    "npc_villager1": ("man", "topknot", "-", PEACH, BLACK, OAK), "npc_villager2": ("bold", "bun", "-", TAN, AUBURN, HAZEL),
    # Toffley and its moor
    "npc_hetty": ("bold", "bun", "-", FAIR, AUBURN, MOSS), "npc_maryjane": ("lass", "tail", "-", PEACH, DARK, HAZEL),
    "npc_butterfield": ("jolly", "wisps", "beard_tache", PALE, WHITE, SLATE), "npc_wesley": ("gaffer", "-", "beard_long", TAN, GREY, OAK),
    "npc_missus": ("dame", "bun", "-", "7D838C", "5A606A", SLATE), "npc_ada": ("dame", "-", "-", BROWN, BLACK, OAK),
    "npc_sensei": ("gaffer", "-", "beard_long", PEACH, WHITE, OAK), "npc_winnie": ("nan", "-", "-", TAN, GREY, HAZEL),
    "npc_gideon": ("jolly", "-", "beard_tache", FAIR, WHITE, SLATE), "npc_mordant": ("dame", "bun", "specs", PEACH, GREY, SLATE),
    "npc_horace": ("man", "wisps", "beard_tache", BROWN, GREY, OAK), "npc_olive": ("lass", "bob", "-", DEEP, BLACK, OAK),
    "npc_sumi": ("grandad", "topknot", "beard_long", TAN, WHITE, SLATE),
    "npc_bywater": ("grandad", "wisps", "beard_full", TAN, WHITE, MOSS), "npc_nipper": ("bairn", "crop", "-", FAIR, SANDY, SLATE),
    "npc_shipton": ("nan", "bun", "-", PALE, GREY, MOSS), "npc_shep": ("gaffer", "wisps", "beard_full", PEACH, GREY, HAZEL),
    "npc_jenny": ("bold", "tail", "-", PALE, "D9DEE0", SLATE), "npc_tup": ("rogue", "curly", "beard_full", TAN, DARK, MOSS),
    # The Strid Woods and Saltcote
    "npc_prior": ("grandad", "-", "beard_long", FAIR, WHITE, SLATE), "npc_agnes": ("dame", "bob", "-", TAN, BLACK, OAK),
    "npc_kyle": ("lad", "curly", "-", FAIR, COPPER, MOSS), "npc_scrawl": ("grandad", "-", "beard_long+specs", PALE, GREY, OAK),
    "npc_titus": ("jolly", "wisps", "beard_full", FAIR, GREY, SLATE), "npc_nell": ("lass", "tail", "-", BROWN, BLACK, HAZEL),
    "npc_baz": ("rogue", "crop", "-", PEACH, SANDY, SLATE), "npc_enoch": ("gaunt", "-", "-", PALE, DARK, SLATE),
    "npc_pegg": ("dame", "-", "specs", FAIR, "2A2226", MOSS), "npc_silas": ("man", "-", "beard_full", DEEP, GREY, OAK),
    "npc_ottoline": ("bold", "-", "-", PEACH, "6A3424", HAZEL),
    # Howarth Edge and the Three Nabs
    "npc_currer": ("dame", "bun", "specs", PALE, "2A2226", MOSS), "npc_ellis": ("bold", "tail", "-", FAIR, "2A2226", SLATE),
    "npc_acton": ("lass", "bun", "-", PALE, CHESTNUT, HAZEL), "npc_branwell": ("rogue", "curly", "beard_tache", FAIR, COPPER, MOSS),
    "npc_cath": ("lass", "tail", "-", "C8D4DE", "E8ECEF", SLATE), "npc_inkpen": ("nan", "bun", "specs", TAN, GREY, OAK),
    "npc_bran": ("lad", "crop", "-", FAIR, COPPER, SLATE), "npc_tick": ("grandad", "wisps", "beard_tache", PEACH, WHITE, HAZEL),
    "npc_dot": ("lass", "plaits", "-", BROWN, BLACK, OAK), "npc_bob": ("lad", "crop", "-", PEACH, CHESTNUT, MOSS),
    "npc_joss": ("gaunt", "topknot", "beard_tache", DEEP, BLACK, OAK), "npc_tupp": ("dame", "plaits", "-", FAIR, GREY, SLATE),
    "npc_eddie": ("rogue", "topknot", "beard_tache", TAN, DARK, HAZEL),
    # Those who come home to Ballusbag
    "npc_home_meadow": ("nan", "tail", "-", TAN, SANDY, HAZEL), "npc_home_forest": ("jolly", "crop", "beard_full", BROWN, DARK, MOSS),
    "npc_home_marsh": ("jolly", "bun", "-", FAIR, CHESTNUT, MOSS), "npc_home_quarry": ("grandad", "crop", "beard_tache", TAN, GREY, SLATE),
    "npc_home_ruins": ("gaunt", "wisps", "beard_tache", PALE, WHITE, SLATE), "npc_home_ashlands": ("bairn", "crop", "-", TAN, BLACK, OAK),
    "npc_home_moor": ("man", "crop", "beard_full", PEACH, BLACK, SLATE), "npc_home_strid": ("jolly", "-", "-", DEEP, BLACK, OAK),
    "npc_home_brim": ("dame", "tail", "-", PALE, "20222E", OAK), "npc_home_cove": ("lad", "crop", "-", FAIR, SANDY, SLATE),
    "npc_home_edge": ("nan", "tail", "-", PALE, WHITE, SLATE), "npc_home_nab": ("lad", "topknot", "-", BROWN, BLACK, OAK),
    # The Nowt Sea
    "npc_peg": ("nan", "tail", "-", BROWN, GREY, MOSS), "npc_halyard": ("man", "-", "beard_full", PEACH, GREY, SLATE),
    "npc_verna": ("lass", "-", "-", TAN, AUBURN, MOSS), "npc_binh": ("man", "crop", "beard_tache", TAN, BLACK, OAK),
    "npc_hand": ("rogue", "crop", "-", DEEP, BLACK, OAK), "npc_maud": ("bold", "-", "-", FAIR, "B8482C", MOSS),
    "npc_spark": ("lad", "curly", "-", BROWN, DARK, HAZEL), "npc_nowt": ("grandad", "wisps", "beard_long", FAIR, WHITE, SLATE),
    "npc_wyn": ("jolly", "tail", "-", PEACH, CHESTNUT, HAZEL),
    # The healers, foes though they are
    "mender": ("nan", "bun", "-", TAN, GREY, HAZEL), "herbalist": ("gaffer", "-", "beard_full", BROWN, GREY, MOSS),
    "chanter": ("dame", "tail", "-", PALE, BLACK, SLATE), "bonesetter": ("man", "-", "beard_full", DEEP, BLACK, OAK),
    "sutra": ("gaunt", "-", "beard_long", PEACH, GREY, OAK), "tender": ("lass", "bun", "-", TAN, DARK, HAZEL),
    # Foes in town clothes, with their own faces showing
    "mayor_both": ("jolly", "-", "beard_tache", FAIR, GREY, SLATE), "chair_bandit": ("grandad", "crop", "beard_long", PEACH, WHITE, SLATE),
    "knocker_up": ("rogue", "crop", "beard_full", TAN, BLACK, OAK), "dashi": ("bold", "bun", "-", TAN, BLACK, OAK),
    "keeper@noodle_house": ("rogue", "topknot", "beard_tache", TAN, BLACK, OAK), "pyre@noodle_house": ("lad", "crop", "-", PEACH, DARK, HAZEL),
    "brute@noodle_house": ("jolly", "crop", "beard_full", BROWN, BLACK, OAK), "seer@noodle_house": ("dame", "bun", "-", TAN, DARK, MOSS),
}
COVERS = ("zukin", "kerchief", "kasa", "smithcloth", "peg", "sedge")  # these show the front of the hair; the other hats have hair of their own
PARTS_OF = dict(beard_long="beard_folk_long", beard_full="beard_folk_full", beard_tache="beard_folk_tache", specs="mask_folk_specs", scarf="mask_folk_scarf")
SLOTS = dict(head="face", hair="hair", locks="locks", beard="beard", mask="mask")
HIDES = dict(head=FACE, hair=["head_top"])
FOLK_PIECES = ["head_face_folk_"+n for n in ("lass", "lad", "dame", "man", "nan", "grandad", "gaffer", "rogue", "bairn", "jolly", "gaunt", "bold")] + \
    ["hair_folk_"+n for n in ("topknot", "bun", "tail", "bob", "crop", "curly", "wisps", "plaits")] + ["locks_folk_long", "locks_folk_short", *PARTS_OF.values()]


def blend(a, b, t):
    """Two colours mixed, in sRGB."""
    return "".join(f"{round(int(a[i:i+2], 16)*(1-t)+int(b[i:i+2], 16)*t):02X}" for i in (0, 2, 4))


def complexion(skin, hair, eyes=HAZEL):
    """The dyes of what folk_parts.py draws on a face, made to suit its skin and hair."""
    return dict(skin=skin, fine_face=skin, fine_blush=blend(skin, "C4553F", .26), fine_crease=blend(skin, "4A2026", .58), fine_lip=blend(skin, "A8403C", .52),
                fine_stubble=blend(skin, hair, .24), fine_iris=eyes, hair=hair, fine_brow=blend(hair, "2A2024", .30), fine_strand=blend(hair, "100C12", .42))


def folk(kind, head):
    """(pieces, dyes) of a person's own face and hair, under the headwear `head`."""
    who, hair, more, skin, colour, eyes = FOLK[kind]
    p = ["head_face_folk_"+who]
    if head in COVERS:
        p += [] if hair in ("-", "wisps") else ["locks_folk_"+("long" if hair in ("bun", "tail", "bob", "plaits") else "short")]
    elif hair != "-" and head in ("", "hachimaki", "towel"):
        p.append("hair_folk_"+hair)
    return p+[PARTS_OF[q] for q in more.split("+") if q != "-"], complexion(skin, colour, eyes)


def reface(outfits):
    """The faces of FOLK for foes in town clothes, in place of the plain one they were written with."""
    for kind in set(outfits) & set(FOLK):
        o = outfits[kind]
        head = next((q[10:] for q in o["pieces"] if q.startswith("head_town_")), "")
        own, face = folk(kind, head)
        o["pieces"] = own+[q for q in o["pieces"] if q != "head_face_base" and not q.startswith("head_civ_face_")]
        o["dyes"] = {**o["dyes"], **face}


reface(WEAR)

# A dungeon hall's own version of the foes met in it: the same clothes in the hall's colours, and the hat it is known by
# (kind@hall; mj_figure.gd `_outfit_name`). Still Water: white straw hats over deep blue, red cords. Lantern Vault: soot and
# lamp amber. The Paper Keep: paper white and ink. The Twelve Below: moor stone.
HALLS = {
    "still_water": (("thrall", "bandit", "poacher", "wight"), {"bandit": "head_poacher_kasa"},
                    "cloth_slate:4A668C cloth_navy:27304F cloth_bone:DCE4EA leather:D3D9DC iron_grey:9DB2C8 iron_dark:4A5B78 "
                    "blood_dark:D23A2A cloth_soot:27304F verdigris:5F86A8 robe_charcoal:2C3557"),
    "lantern_vault": (("poacher", "hexer", "wight", "brute"), {},
                      "cloth_slate:7E3527 cloth_navy:2E2229 cloth_bone:E2BF86 leather:8A5A34 iron_grey:D9A441 iron_dark:4A3A3C "
                      "blood_dark:D23A2A cloth_soot:241C24 verdigris:8A5A34 robe_charcoal:33242B ember:FFB347 skin:7A4A3C"),
    "paper_keep": (("keeper", "hexer", "seer", "brute", "wight"), {},
                   "cloth_slate:E2DAC5 cloth_navy:2A2C38 cloth_bone:EFE7D2 leather:CFC4A8 iron_grey:B9B09A iron_dark:3A3D4A "
                   "blood_dark:B3342A cloth_soot:20222E verdigris:A79F8B robe_charcoal:2A2C38 ember:D23A2A skin:CFC4A8"),
    "twelve": (("keeper", "hexer", "seer"), {},
               "cloth_slate:69768F cloth_navy:39424E cloth_bone:A9AEA6 leather:59604F iron_grey:7C847F iron_dark:4F565C "
               "blood_dark:69768F cloth_soot:2A2F38 verdigris:69768F robe_charcoal:39424E ember:3FE0B0"),
    "root_court": (("wight", "bandit", "thrall", "poacher", "brute"), {},
     "cloth_slate:4F6B45 cloth_navy:2E3A2B cloth_bone:C9B98A leather:6B4A2E iron_grey:8FA08A iron_dark:3F4A3A blood_dark:B3342A cloth_soot:252C22 verdigris:6E8F5A robe_charcoal:2E3A2B ember:9FE870"),
    "hollow_drum": (("brute", "hatless", "hexer", "slinger", "keeper"), {},
     "cloth_slate:8E2A25 cloth_navy:2A2230 cloth_bone:D8C08A leather:7A4A2A iron_grey:C9A24A iron_dark:8E2A25 blood_dark:C9A24A cloth_soot:221C26 verdigris:8A6CC8 robe_charcoal:2A2230 ember:BFA0FF"),
    "glass_kiln": (("pyre", "keeper", "brute", "seer"), {},
     "cloth_slate:7FB8B0 cloth_navy:243338 cloth_bone:DDEBE6 leather:3A4A4C iron_grey:BFE0DA iron_dark:4E7A7A blood_dark:E0662A cloth_soot:1E2A2E verdigris:7FD0C4 robe_charcoal:243338 ember:FF8A3A"),
}


# The staff of the Midnight Noodle House (noodle_house): the land's foes under them, dressed as a kitchen from the town's
# own clothes. A cook in whites and the house's indigo apron with a cleaver and a pot lid; a noodle puller in a straw hat
# with the chain; the pot boy in the smith's apron with a rolling pin of a club; the spice hand in a hood with the order bell.
def _staff(head, set_, weapon, offhand, dyes, scale, **build):
    return dict(pieces=["head_face_base", "head_town_"+head, f"torso_town_{set_}", f"skirt_town_{set_}", f"sleeves_town_{set_}", SLEEVE,
                        "legs_town_wraps", "feet_tabi_waraji"] + (["arms_town_smith"] if set_ == "smith" else []),
                dyes=dict(pair.split(":") for pair in ("cloth_soot:33343F blood_dark:E2402E leather:6B4A2E "+dyes).split()),
                weapon=weapon, offhand=offhand, scale=scale, default_build=build)


NOODLE = {
    "keeper@noodle_house": _staff("hachimaki", "shop", "cleaver", "shield_bandit_round", "skin:C89A78 cloth_slate:E8E2D2 cloth_navy:2C3557 cloth_bone:E8E2D2 "
                                  "robe_charcoal:2C3557 iron_grey:B9B5A8 iron_dark:3A3438", 1.0, lean=.2, broad=.4),
    "pyre@noodle_house": _staff("kasa", "farmer", "kusarigama", "", "skin:B98A66 cloth_slate:D9C27A cloth_navy:2C3557 cloth_bone:F0DFA8 robe_charcoal:2C3557", 1.0,
                                lean=.7, narrow_waist=.3),
    "brute@noodle_house": _staff("smithcloth", "smith", "kanabo", "", "skin:BA805B cloth_slate:744838 cloth_navy:2C3557 cloth_bone:E8E2D2 robe_charcoal:33303A", 1.12,
                                 bulk=1.3, heavy=.9, broad=1.2, thick_arms=1.3),
    "seer@noodle_house": _staff("zukin", "weaver", "bell_staff", "", "skin:C89A78 cloth_slate:B23A2A cloth_navy:2C3557 cloth_bone:E8E2D2 robe_charcoal:2C3557 "
                                "ember:FF8A3A", 1.0, lean=.6),
}


reface(NOODLE)


def halls():
    """The outfits of HALLS and of NOODLE, ready for the manifest."""
    out = dict(NOODLE)
    for hall, (kinds, heads, dyes) in HALLS.items():
        for kind in kinds:
            o = json.loads(json.dumps(WEAR[kind]))
            if kind in heads:
                o["pieces"] = [heads[kind] if p.startswith("head_") else p for p in o["pieces"]]
            o["dyes"] = {**o["dyes"], **dict(pair.split(":") for pair in dyes.split())}
            out[f"{kind}@{hall}"] = o
    return out


# The healers: pale robes and a jade cord, and each a thing on the back that says healer from afar: (headwear, what is carried, colours).
HEALERS = {
    "mender": ("kerchief", "chest", "cloth_bone:E4DAC0 cloth_slate:6FA07A cloth_navy:4A6E56"),
    "herbalist": ("kasa", "herbs", "cloth_bone:D9D9B4 cloth_slate:5F7F3A cloth_navy:4A5A34"),
    "chanter": ("zukin", "censer", "cloth_bone:C9DDD4 cloth_slate:2F6F6C cloth_navy:234F50"),
    "bonesetter": ("smithcloth", "splints", "cloth_bone:D8C9AE cloth_slate:8A5E38 cloth_navy:5A4030"),
    "sutra": ("reader", "scrolls", "cloth_bone:EFE7D2 cloth_slate:39426A cloth_navy:2C3557"),
    "tender": ("", "shrine", "cloth_bone:EBD3B4 cloth_slate:A8482E cloth_navy:5A2E28"),
}


def town(kind, outfit):
    """The drawn clothes for a townsperson or a healer, and their own face and hair (FOLK)."""
    more = []
    if kind == "npc_oswin":  # the captain of the watch: the guard's armour, his own face
        set_, head, under, dyes = "keeper", "hachimaki", (SLEEVE, "legs_civ_trousers_soot", "hands_guardian5_gloves"), \
            "iron_dark:2F405F iron_grey:8C93A0"
    elif kind in HEALERS:
        head, carried, dyes = HEALERS[kind]
        set_, under, more = "elder", BELLS, ["torso_healer_cord", "back_healer_"+carried]
        dyes += " ember:3FE0B0"
    else:
        set_, head, under, dyes = TOWN[kind]
    own, face = folk(kind, head)
    drawn = [n for n in ONI if (n.endswith("town_"+set_) and not n.startswith("head_")) or
             (set_ == "keeper" and "_keeper_" in n and not n.startswith("head_"))]
    drawn += ["legs_town_wraps"] if set_ == "farmer" else []
    outfit["pieces"] = own+drawn+["feet_sabaton_heavy" if set_ == "keeper" else "feet_tabi_waraji", *under, *more]
    outfit["pieces"] += ["head_town_"+head] if head else []
    outfit["dyes"] = {**face, **dict(cloth_soot=SOOT), **dict(p.split(":") for p in dyes.split())}


def rows():
    return [dict(file=SHINS+".glb", slot="legs", hides_regions=["legs"], hides_slots=[])]+[
        dict(file=n+".glb", slot=r[2], hides_regions=r[3], hides_slots=r[4]) for n, r in ONI.items()]+[
        dict(file=n+".glb", slot=SLOTS[n.split("_")[0]], hides_regions=HIDES.get(n.split("_")[0], []), hides_slots=[]) for n in FOLK_PIECES]


def plain(path):
    """[(material, points, normals, triangles)] of a mesh with no bones."""
    b = path.read_bytes()
    n = struct.unpack_from("<I", b, 12)[0]
    g, data = json.loads(b[20:20+n]), b[28+n:]
    assert len(g["nodes"]) == 1 and not set(g["nodes"][0]) & {"translation", "rotation", "scale", "matrix"}, path.name

    def array(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        assert not v.get("byteStride")
        return np.ndarray((a["count"], tm.DIM[a["type"]]), tm.DT[a["componentType"]], data,
                          v.get("byteOffset", 0)+a.get("byteOffset", 0))
    return [(g["materials"][p["material"]], array(p["attributes"]["POSITION"]).astype(float),
             array(p["attributes"]["NORMAL"]).astype(float), array(p["indices"]).astype(int).reshape(-1, 3))
            for p in g["meshes"][0]["primitives"]]


def islands(pos, tris):
    """Which connected solid each point belongs to."""
    _, weld = np.unique(pos.round(4), axis=0, return_inverse=True)
    weld = weld.ravel()
    lab = np.arange(weld.max()+1)
    e = np.concatenate([weld[tris[:, [i, (i+1) % 3]]] for i in range(3)])
    while True:
        low = np.minimum(lab[e[:, 0]], lab[e[:, 1]])
        new = lab.copy()
        np.minimum.at(new, e[:, 0], low)
        np.minimum.at(new, e[:, 1], low)
        new = new[new]
        if (new == lab).all():
            return lab[weld]
        lab = new


class Skin:
    """The body: its points, bones by name and build shapes."""
    def __init__(self):
        p = tm.Part("body")
        self.names = [p.g["nodes"][j]["name"] for j in p.g["skins"][0]["joints"]]
        got = [[p.array(q["attributes"][k]).astype(float) for q in p.parts] for k in ("POSITION", "JOINTS_0", "WEIGHTS_0")]
        self.pos, self.j, self.w = map(np.concatenate, got)
        self.sh = np.concatenate([np.stack([tm.deltas(p, t["POSITION"]) for t in q["targets"]], axis=1) for q in p.parts])
        self.full = np.zeros((len(self.pos), len(self.names)))
        for k in range(4):
            np.add.at(self.full, (np.arange(len(self.pos)), self.j[:, k].astype(int)), self.w[:, k])

    def near(self, pts, k=14, but=()):
        """Bones and shapes of the skin round each point, evenly blended."""
        ok = np.ones(len(self.pos), bool)
        for b in but:
            ok &= self.full[:, self.names.index(b)] < .5
        at, full, sh = self.pos[ok], self.full[ok], self.sh[ok]
        w, s = np.zeros((len(pts), len(self.names))), np.zeros((len(pts), 6, 3))
        for i, p in enumerate(pts):
            d = np.linalg.norm(at-p, axis=1)
            q = np.argpartition(d, k)[:k]
            f = np.exp(-((d[q]-d[q].min())/.025)**2)
            f /= f.sum()
            w[i], s[i] = f @ full[q], np.tensordot(f, sh[q], axes=1)
        return w, s

    def solid(self, bone, pts):
        """Each build shape as one affine move of everything on `bone`, so nothing bends or parts."""
        on = self.full[:, self.names.index(bone)] > .5
        a = np.column_stack([self.pos[on], np.ones(on.sum())])
        return np.stack([np.column_stack([pts, np.ones(len(pts))]) @ np.linalg.lstsq(a, self.sh[on][:, m], rcond=None)[0]
                         for m in range(6)], axis=1)


def rig(name, skin):
    follows, lender, _, _, _, solid = ONI[name]
    part = tm.Part(lender)
    names = [part.g["nodes"][j]["name"] for j in part.g["skins"][0]["joints"]]
    src = plain(PARTS / f"{name}.glb")
    pos = np.concatenate([s[1] for s in src])
    if name.startswith("torso_town_"):  # the jacket's shoulder slopes under its sleeve, or it stands up in points when the arm hangs
        cap = np.interp(np.abs(pos[:, 0]), (.10, .14, .18, .22, .26), (1.62, 1.540, 1.505, 1.470, 1.440))
        round_ = 1.440+np.sqrt(np.clip(.0100-np.clip(pos[:, 2]+.065, None, 0)**2, 0, None))  # and turns down at its back as the sleeve does
        t = np.clip((np.abs(pos[:, 0])-.13)/.05, 0, 1)
        cap = np.minimum(cap, 1.62*(1-t)+round_*t)
        over = np.clip(pos[:, 1]-cap+.03, 0, None)
        pos[:, 1] -= over*.75  # pressed down, not cut off: what lies over the cloth still does
    base = np.cumsum([0]+[len(s[1]) for s in src])
    tris = np.concatenate([s[3]+b for s, b in zip(src, base)])
    w, sh = np.zeros((len(pos), len(names))), np.zeros((len(pos), 6, 3))
    col = names.index

    def carry(rows_, weight):
        for b, n in enumerate(skin.names):
            if weight[:, b].any():
                w[rows_, col(n)] += weight[:, b]
    if follows == "head":
        w[:, col("head")] = 1
    elif follows == "bone":  # stiff on one bone
        w[:, col(solid["on"])] = 1
        sh[:] = skin.solid(solid["on"], pos)
    elif follows == "tail":  # its root on the hips; further along it the back chains take it, half and half
        _, sh[:] = skin.near(pos, k=40)
        sh[:] = sh[np.argmax(pos[:, 1])]  # as one thing, by its root
        along = (pos[:, 1].max()-pos[:, 1])+np.clip(-pos[:, 2]-.14, 0, None)*.5
        down = np.interp(along, (.05, .20, .45, .75), (0, 1, 2, 3))
        for i, share in enumerate((np.clip(1-down, 0, 1), *(np.clip(1-abs(down-q), 0, 1) for q in (1, 2)), np.clip(down-2, 0, 1))):
            if i == 0:
                w[:, col("hips")] = share
            else:
                for n in "lr":
                    w[:, col(f"cloth_tg_kilt_b{n}_{i}")] = share/2
    elif follows == "cape":  # from the shoulders to below the hips: the back holds the top, the thighs push the hem
        _, sh[:] = skin.near(pos, k=40)
        y = pos[:, 1]
        chest = np.clip((y-.92)/.22, 0, 1)
        thigh = np.interp(y, (.66, .90), (.6, 0))*(1-chest)
        left = np.clip(.5+pos[:, 0]/.16, 0, 1)
        w[:, col("chest")], w[:, col("hips")] = chest, 1-chest-thigh
        w[:, col("upperleg.l")], w[:, col("upperleg.r")] = thigh*left, thigh*(1-left)
    elif follows == "sleeves":  # the tube over the shoulder and the bell below the elbow, each one solid
        isle = islands(pos, tris)
        for i in np.unique(isle):
            on = isle == i
            x = pos[on, 0].mean()
            bone = ("upperarm" if abs(x) < .45 else "lowerarm")+(".l" if x > 0 else ".r")
            w[on, col(bone)] = 1
            sh[on] = skin.solid(bone, pos[on])
    elif follows == "trousers":  # wide legs: over the knee they bend softly, at the top they hold to the hips
        isle = islands(pos, tris)
        mid = np.bincount(isle, pos[:, 0], minlength=len(pos))[isle]/np.bincount(isle, minlength=len(pos))[isle]
        _, sh[:] = skin.near(pos, k=40)
        y = pos[:, 1]
        hip = np.where(np.abs(mid) < .03, 1, np.clip((y-.80)/.16, 0, .85))
        low = np.clip((.60-y)/.14, 0, 1)
        side = np.where(np.abs(mid) < .03, 0, np.sign(mid))
        for s_, n in ((1, "l"), (-1, "r")):
            on = side == s_
            w[on, col("upperleg."+n)] = ((1-hip)*(1-low))[on]
            w[on, col("lowerleg."+n)] = ((1-hip)*low)[on]
        w[:, col("hips")] = hip
    elif follows == "limb":
        isle = islands(pos, tris)
        mid = np.bincount(isle, pos[:, 0], minlength=len(pos))[isle]  # which side the whole solid is on: shins cross the middle
        for side, bone in solid.items():
            on = mid > 0 if side == "l" else mid < 0
            w[on, col(bone)] = 1
            sh[on] = skin.solid(bone, pos[on])*(.4 if bone.startswith("upperarm") else 1)  # a shoulder guard only eases out
    else:
        body, sh[:] = skin.near(pos, but=("upperarm.l", "upperarm.r"))
        if follows == "body":
            isle = islands(pos, tris)
            carry(np.arange(len(pos)), body)
            for bone, (x, low, high, front) in solid.items():
                for i in np.unique(isle):
                    on = isle == i
                    p = pos[on]
                    # a small thing that stands wholly in this box in front of the body
                    if abs(p[:, 0]).max() < x and p[:, 1].min() > low and p[:, 1].max() < high and p[:, 2].max() > front:
                        w[on], sh[on] = 0, sh[on].mean(0)
                        w[on, col(bone)] = 1
        else:
            ibm = part.array(part.g["skins"][0]["inverseBindMatrices"])
            rest = {n: np.linalg.inv(ibm[i].reshape(4, 4).T.astype(float))[:3, 3] for i, n in enumerate(names)} \
                if ibm.shape[1] == 16 else None
            chains = sorted({n[:-2] for n in names if n.startswith("cloth_")})
            turn = {c: np.arctan2(rest[c+"_1"][0], rest[c+"_1"][2]) for c in chains}
            # Round the hips, each point hangs between the two chains it stands between, so neighbours never part.
            ring = sorted(chains, key=turn.get)
            at = np.array([turn[c] for c in ring])
            a = np.arctan2(pos[:, 0], pos[:, 2])
            hi = np.searchsorted(at, a) % len(ring)
            lo = (hi-1) % len(ring)
            wide = (at[hi]-at[lo]) % (2*np.pi)
            f = ((a-at[lo]) % (2*np.pi))/wide
            y = pos[:, 1]
            if name in SWINGS:  # the lining, whose faces look inward, stands clear of the robe over it
                face = np.concatenate([q[2] for q in src])
                inner = (face[:, [0, 2]]*pos[:, [0, 2]]).sum(1) < 0
                away = np.hypot(pos[:, 0], pos[:, 2])
                pos[:, [0, 2]] *= np.where(inner, 1-LINING/np.maximum(away, .05), 1)[:, None]
                if name == "skirt_town_shop":  # and its apron stands clear in front
                    apron = np.concatenate([[q[0]["name"] in ("cloth_bone", "leather")]*len(q[1]) for q in src])
                    pos[apron, 2] += .025
            loose = np.clip((y.max()-y-.03)/.12, 0, 1)
            left = np.clip(.5+pos[:, 0]/.12, 0, 1)
            front = np.cos(a)  # by the angle alone, so a lining moves with its robe
            thigh = .45*loose*np.clip(.8+pos[:, 2]*3, .5, 1)
            shin = 0*y
            if name in SWINGS:  # a long robe goes with the knee under it, and hangs free below that
                thigh = loose*np.interp(y, (.30, .52, .80), (.40, .80, .80))*np.clip(.75+.3*front, .45, 1)
                shin = loose*np.interp(y, (.15, .50), (.35, 0))*np.clip(front*2, 0, 1)
            w[:, col("hips")] = 1-loose
            w[:, col("upperleg.l")] = thigh*left
            w[:, col("upperleg.r")] = thigh*(1-left)
            w[:, col("lowerleg.l")] = shin*left
            w[:, col("lowerleg.r")] = shin*(1-left)
            for i, c in enumerate(ring):
                share = np.where(lo == i, 1-f, 0)+np.where(hi == i, f, 0)
                down = np.interp(-y, [-rest[f"{c}_{q}"][1] for q in (1, 2, 3)], (0, 1, 2))
                for q in range(3):
                    w[:, col(f"{c}_{q+1}")] = (loose-thigh-shin)*share*np.clip(1-abs(down-q), 0, 1)
    order = np.argsort(-w, axis=1)[:, :4]
    wt = np.take_along_axis(w, order, axis=1)
    assert (wt.sum(1) > .5).all(), name
    wt /= wt.sum(1)[:, None]
    order[wt == 0] = 0
    part.parts.clear()
    part.mats.clear()
    for (mat, p, n, t), b in zip(src, base):
        s = slice(b, b+len(p))
        part.mats.append(dict(name=mat["name"], doubleSided=True, pbrMetallicRoughness=dict(
            baseColorFactor=aged(name, mat), metallicFactor=0, roughnessFactor=.9)))
        part.parts.append(dict(
            attributes=dict(POSITION=part.push(pos[s].astype(np.float32), 5126, "VEC3", True), NORMAL=part.push(n, 5126, "VEC3"),
                            JOINTS_0=part.push(order[s], 5121, "VEC4"), WEIGHTS_0=part.push(wt[s], 5126, "VEC4")),
            material=len(part.mats)-1, indices=part.push(t, 5123, "SCALAR"), extras={"round": 1},  # smooth as drawn
            targets=[dict(POSITION=part.push(sh[s][:, m], 5126, "VEC3", True)) for m in range(6)]))
    part.save(name)
    return {names[i]: round(v) for i, v in enumerate(w.sum(0)) if v > 1}


def shins():
    """The plain trousers from the knee down, worn under a long robe: nothing above to come through its cloth. They end
    at the top of a boot, so for low shoes the last of them is drawn out to the ankle."""
    part = tm.Part("legs_civ_trousers_soot")
    for p in part.parts:
        pos = part.array(p["attributes"]["POSITION"]).astype(np.float32).copy()
        y = pos[:, 1].copy()
        pos[:, 1] -= np.clip(.34-y, 0, .14)
        p["attributes"]["POSITION"] = part.push(pos, 5126, "VEC3", True)
        t = part.array(p["indices"]).reshape(-1, 3)
        p["indices"] = part.push(t[y[t].max(1) < .50], 5123, "SCALAR")
    part.save(SHINS)


def build():
    shins()
    skin = Skin()
    for name in ONI:
        print(name, rig(name, skin))
    for path, data in tm.outputs.items():
        tm.publish(path, data, False)
    path = tm.ROOT / "weapons.json"
    table = json.loads(path.read_text())
    for n in WEAPONS:
        (tm.ROOT / f"wpn_{n.removeprefix('wpn_')}.glb").write_bytes((PARTS / f"{n}.glb").read_bytes())
        y = np.concatenate([q[1] for q in plain(PARTS / f"{n}.glb")])[:, 1]  # the grip stands at the origin
        table[n.removeprefix("wpn_")] = dict(grip=[0, 0, 0], axis=[0, 1, 0], tip=round(y.max(), 2), butt=round(-y.min(), 2))
    path.write_text(json.dumps(table, indent=1)+"\n")


if __name__ == "__main__":
    build()

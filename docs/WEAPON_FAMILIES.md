# Weapon families

A weapon's `family` (items.json `weapons`, listed in `families`) decides how it fights in solo duels. PvP gives
every family the longsword's feel (`Rules.family_feel(family, fair)`), so nothing here changes a fair fight.

| Family | Word in the menu | Its own rule | Swings | Models |
|---|---|---|---|---|
| `longsword` | Balanced | counters 1.25x, FLURRY 1.2x | one-handed | `wpn_longsword_t1..5` |
| `twin` | Fast cuts | chains build fastest, combo enders 1.5x | dual | `wpn_twin_t1..5` |
| `greatsword` | Heavy cuts | 30% of a cut crushes through a guard, CLEAVE 3x | two-handed | `wpn_greatsword_t1..5` |
| `polearm` (23 Dec) | Long reach: the first cut... | `first`: the first cut of every opening 1.6x ("REACH"); 15% through a guard | two-handed thrusts | naginata, pole_axe |
| `chain` (23 Dec) | Binds: a cut on a guard... | `bind`: a cut on a foe that is not open deals nothing but fills its posture as a landed cut would ("BIND") | thrown on its chain for side cuts | kusarigama |
| `staff` (23 Dec) | Surge fills 2.5x faster | `surge`: every gain of the surge meter 2.5x; low damage, wider parry on the items | two-handed | charm_staff, bell_staff |

The numbers are `Tune.WEAPON` (game/scripts/combat_tune.gd); `first`, `bind` and `surge` are read with `.get`, so a
family without them is unchanged. Swings are `Clips.MOVESETS` and `Clips.FINISHERS` (rig_clips.gd), the step into a
cut is `step_to_cut` (rig_visual.gd). None of this touches fight timing (`Tune.GROUP`, `READ`).

## Adding a weapon to a family

One row in each: items.json `weapons` (tier, family, damage, lock, window, price; `loot: true` and `drops` for a
dropped one), art.json `icons`, rig.json `hero.weapons` (the fallback look's piece), models/mod_wear.json `weapons`
(the model, and `item_dyes` to recolour it), tools/set_icons.py then `python3 tools/set_icons.py <id>`; a dropped
weapon also needs loot.json `weapons` (rarity, colour) and an entry in a foe's table. A hall's weapon adds `theme`
and `effect` (docs/GEAR_EFFECTS.md): effects work on every family. Then `python3 tools/content_lint.py` and
`PIN_UPDATE=1 node tools/check.js pin`.

## The nine weapons of 23 Dec

| Weapon | Family | Tier | Where |
|---|---|---|---|
| Watchman's Glaive | polearm | I | smith, 420 garlic |
| Moon Reaper (storm) | polearm | III | Pyre Guards (who carry one), Sutra Readers, tower elites |
| Pine Splitter (breaks guards) | polearm | IV | Ruin Keepers (who carry one), Bonesetters, tower elites |
| Hook and Chain | chain | II | smith, 700 |
| Kingfisher's Leash (frost) | chain | III | Stone Brutes (who carry one), Mire Chanters, Herbalists |
| Shadow Tether (chains build fast) | chain | V | Pyre Tenders, raiders |
| Charm Staff (ember) | staff | II | smith, 600 |
| Bell Staff (storm) | staff | III | Mire Hexers (staff carriers), Menders, Bell Wraiths |
| Jade Seal Staff (frost, cuts heal) | staff | IV | Choir Cantors, Penitents |

Jamsheed's random weapon can also be a Moon Reaper, Kingfisher's Leash or Bell Staff. The numbers are a first guess and
have only been fought by the robots.

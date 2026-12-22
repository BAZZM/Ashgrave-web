# Act 3 plan and build contract (16 Dec 2026)

The plan three lanes build from: **E** (engine), **B** (bosses), **W** (writing). It replaces the rejected
`ACT3.md` draft reviewed in `REVIEW_S3.md` and follows the owner's lore brief (6 Dec, section 3). The rulings
below are the recommended answers to `OWNER_QUESTIONS.md`, put to the owner on 16 Dec; the build uses them
unless the owner says otherwise.

## 1. Rulings

1. Act 3 follows the lore brief: the Choir takes Kayleigh, the Ashborn raid, the Glass Fields, the rite at
   Crown's Ruin, the Unburied King, Jamsheed on the tower road, the Pyre Court. `a3_banner` and `a3_seam` are cut.
2. The Drowned Abbess closes Act 2: she holds the sluice key (not the tower trader; `a2_key` and `a2_roost` are cut).
3. Four endings: `finish`, `spare`, `throne`, `flood`. The flood needs the sluice key and a hand of the blood on
   the sluice, and that hand stays inside: Maren's if he heard the letter (`a2_letter` = `read` or `give`) and
   the player asks him, else the player's own (the heir dies there; the next heir sees the cold vale).
4. Taking the throne starts a new bloodline: the crowned heir is the Usurper King, the next heir climbs.
5. Kept canon: the Duelist is Maren's daughter and the first heir; the Widow (Keeper of the Grave Gate) is the
   dead king's queen, mother of Ansel and Maren; the Unburied King is their father. (b)1 to (b)22 all stand.
6. No hearth menu. Consequences come from flags already written, read by `requires`, `if` variants and
   conditional choices.
7. Every ending has an epilogue (`a3_after`): a walk round Ballusbag, one last line each, then the loop goes on.
8. (a)1 to (a)11 take their suggested answers. (a)6: an item reward already owned pays 60 garlic instead.
9. Maren may leave the hearth exactly once: to hold the sluice.

## 2. Voice

New characters (Hobb, Ketch, Dunn, Tyler, Kayleigh, Daz, Gaz, the Unburied King, Jamsheed) speak broad northern,
crude, swearing allowed; the brief's lines for them are approved and should be used. The Drowned Abbess speaks
as the brief has her ("thee", formal, drowned calm). The Precentor never speaks: Tyler speaks for him, or a
caption does. Maren, Wren, Brannoc, Oswin, Tam, Isolde, Nan and the guardians keep the dry voice of
`STYLE_SHEET.md`: no contractions, no dashes. Narration (`say` on reach, kill, find, win steps) is plain.
Place names: Ballusbag, Pale Acres, Gibbet Wood, Mirefen, Kingsrubble, the Ashlands, the Ashgrave. Currency: garlic.

## 3. Quest line

Files: `a2_bell` goes in `game/data/quests_act2.json`; the rest in a new `game/data/quests_act3.json` with the
same four keys (`quests`, `lore`, `barks`, `idle`). `act` is 3, `order` 300 to 390.

|id|Name|Starts|Steps|Reads|Writes|
|---|---|---|---|---|---|
|`a2_bell`|The Drowned Bell|Wren, after `a2_flood` (order 245)|reach `bell`; kill `abbess`; talk Wren|`side_hexer`|reward flag `sluice_key=1`|
|`a3_taken`|The Lit Child|itself, after `a2_letter`|talk `hobb`; talk `elder`|`cast_glowy`, `a2_letter`| |
|`a3_raid`|Hold the Square|itself, after `a3_taken`|kill 3 `raider`; talk `hobb`|`cast_bells`, `cast_beds`| |
|`a3_glass`|Cindermouth|Maren, after `a3_raid`|reach `glass`; kill `gaz` (spare in the duel); talk `elder`| |`gaz` = `spare` or `kill` (duel)|
|`a3_rite`|The Last Verse|itself, after `a3_glass`|talk `tyler`; reach `throne`; kill `precentor`; kill `king`; talk `elder`|`cast_hush`, `gaz`, `a2_ending`| |
|`a3_ledger`|Paid in Full|itself, after `a3_rite`|reach `gate`; kill `jamsheed_last` (spare in the duel); talk `hobb`|`cast_page`|`jam` = `spare` or `kill` (duel)|
|`a3_sluice`|A Hand on the Sluice|Wren, after `a3_rite` and `a2_bell`|choose at `elder`: `maren` (only if `a2_letter` is `read` or `give`), `self`, `none`|`a2_letter`, `side_hexer`, `a2_rune`|`a3_sluice`|
|`a3_court`|A Keeper|itself, after `a3_rite`|win tier 5 (the Regent; the ending is taken in the duel)|everything|`ending` (duel)|
|`a3_after`|Who Pays|itself, when `!flag:ending=` and `a3_court` done|talk `elder` (or `hobb` when Maren is gone), `alchemist`, `smith`, `kayleigh`, `hobb`|`ending` and every flag above|reward `cinders`|

Beats the text must land (REVIEW_S3 section 0, problem 3):

- `a3_taken`: Kayleigh is gone the night of the letter. `cast_glowy=tell`: Maren knew she was lit and set no
  watch. `secret`: he learns it now, from the player. Unset: Hobb tells both.
- `a3_raid`: Gaz's raiders take a coal from the hearth. `cast_bells=light`: Ketch's braziers hold the dead off
  the square while you fight; `dark`: the dead come up too and Hobb says so afterwards. `cast_beds`: whose name
  is on the first barrow.
- `a3_glass`: Gaz was born in Ballusbag and thrown out as a lit child. Spared, he walks back in; killed, the
  coal comes back alone. Maren's line differs.
- `a3_rite`: `cast_hush=back`: Tyler spied and knows the hour; `vale`: he ran, and tells it from fear; unset: a
  stranger who cracks. The rite is half done when the Precentor falls; the King rises. The King is Maren's
  father and still wants the ore. `gaz=spare`: Gaz holds the door. `a2_ending=tell`: Maren asks what his father
  said; `keep`: he does not ask.
- `a3_ledger`: Jamsheed has read the ledger. Spared, he goes after the Tallymen. `cast_page` done: he quotes the page.
- `a3_sluice`: the price was set by `side_hexer`. `a2_rune` done: Maren says "one of us may".
- `a3_court` and the duel: see section 5.
- `a3_after`: the warm speak. Every variant of the first step is keyed on `ending`; `flood` shows the cold
  (the hearth is out, Tam's beans, Nan's bread), `spare` the open door, `finish` the count going on, `throne`
  the new heir's first walk past people who knew the last one. `a3_sluice=maren`: Hobb stands at the hearth and
  has dug a bed with nobody for it.

Idle lines per ending for `elder`, `alchemist`, `smith`, `hobb`, `kayleigh`, `tyler`, `ketch`, `oswin`.
Lore entries: `kings_dig`, `sluice_price`, `ledger_hand`. Journal lines for all.

## 4. Lane contracts

Shared names (fixed; do not rename):

- Foe keys: `abbess`, `raider`, `gaz`, `precentor`, `king`, `jamsheed_last`.
- Display names: "The Drowned Abbess", "Ashborn Raider", "Big Gaz Cindermouth", "The Precentor",
  "The Unburied King", "Jamsheed" (barks are keyed by display name).
- Places (type `spot`, in `land.gd` `PLACES`): `bell` (The Drowned Bell, Mirefen), `glass` (The Glass Fields,
  the Ashlands), `throne` (Crown's Ruin, Kingsrubble, near `altar`). `gate` is the tower gate and exists.
- Flags: `sluice_key`, `gaz`, `jam`, `a3_sluice`, `ending`.

### E: engine (owns `quests.gd`, `story.gd`, `duel.gd`, `run.gd`, `game/data/quests.json`, `pin_bot.gd`)

1. Merge `quests_act3` wherever `quests_act2` is merged (`_build`, `idle_lines` with Act 3 first, `Story` lore
   and barks, the pin table). The file may be absent or empty while W writes it: do not crash.
2. Append to `main` in `quests.json`: `a2_bell`, `a3_taken`, `a3_raid`, `a3_glass`, `a3_rite`, `a3_ledger`,
   `a3_sluice`, `a3_court`, `a3_after`.
3. A choice may carry a third element, a condition or list of conditions; it is offered only when they hold.
4. Reward key `cinders` (int). An `item` reward already owned pays 60 garlic and the caption says so.
5. `Run.data.flags.ending` is written by the Regent's and the Usurper's duel: `finish`, `spare`, `throne`,
   `flood`. Old saves have no flag; nothing may need it.
6. The flood: when `flag:a3_sluice` is `maren` or `self`, the Regent's finisher offers "Open the sluice". The
   pyre drowns. With `self` the heir stays at the sluice: the same new-heir path as a death in the tower
   (bloodline + 1), with its own captions. W supplies caption text; use placeholders marked `TODO(W)`.
7. `take_throne` starts a new bloodline (OWNER_QUESTIONS (a)2).
8. A duel started with `Run.encounter.spare_flag = "<flag>"` offers Spare at the finisher and writes
   `Run.data.flags[<flag>]` = `spare` or `kill`. Both count as the kill for quests.
9. NPCs shown or hidden by condition: `quests.json` `npc_show` = `{npc: [conditions]}`; an NPC whose
   conditions fail is not drawn and cannot be talked to. Used for: `kayleigh` (gone between `a3_taken` start
   and `a3_rite` done), `elder` (gone when `a3_sluice=maren` and `ending=flood`), `gaz_npc` (B adds the place
   and look; shown in Ballusbag when `gaz=spare` and `a3_rite` done).
10. Save format stays backward compatible; `quest-save` must pass.

### B: bosses (owns `game/data/foes.json`, `enemy_def.gd`, `overworld_duels.gd`, `land.gd`, `overworld_places.gd`, `game/data/rig.json`, `tools/check.js` scenario `bosses`, a `boss_bot` if needed)

1. Quest foes: a new `quest` group in `foes.json`. Each has the usual foe fields plus `place`, `count`, and
   `when` (quest-engine conditions, checked with `Quests.cond`). While `when` holds the foe stands at its place;
   FIGHT starts its duel; a win calls `Quests.on_kill(key)` (and the loot path) and the foe is gone. A loss
   leaves it standing. `spare_flag` in the foe row is passed as `Run.encounter.spare_flag`.
2. The rows: `abbess` at `bell` when `active:a2_bell`; 3 `raider` by the hearth when `active:a3_raid`; `gaz` at
   `glass` when `active:a3_glass` (`spare_flag: "gaz"`); `precentor` then `king` at `throne` when
   `active:a3_rite` (the King only once the Precentor step is passed); `jamsheed_last` at `gate` when
   `active:a3_ledger` (`spare_flag: "jam"`, Jamsheed's own def and look, no roaming rules).
3. Each boss fights differently, with moves the duel already has: Abbess (level 28): ranged bell tolls to
   deflect, then whips; Gaz (44): brute with the leap and slam; Precentor (42): caster, silent, short hp, long
   combos; King (48): the largest figure in the game, slow heavy blows that bind the blades, enrages at half.
   Raider (36): duelist. Levels are a first guess for the gameplay lead to tune.
4. Looks from the modular kits (`docs/MODULAR_FIGURES.md`, `rig.json`) to the brief's descriptions; no new
   imported assets. Stay inside `docs/PERF_BUDGET.md` (phone figure limits; nothing preloaded at the title).
5. Boss cards through the existing cutscene hook where it costs nothing.
6. `node tools/check.js bosses`: a bot meets and beats each of the six, sparing Gaz once and killing him once.
7. Drops: one signature each from existing items, or new rows in `items.json` if cheap.

### W: writing (owns `docs/story/*`, `game/data/quests_act3.json`, `game/data/quests_act2.json`)

1. `docs/story/ACT3.md` in ACT2.md's layout, and the data files, to section 3 above and REVIEW_S3 sections 1
   and 2 (speaker pass, knowledge pass, bloodline and loop variants, box limits).
2. Barks for the six foes (the brief's duel lines), Usurper barks quoting heir letters, ending captions for
   the duel (`finish`, `spare`, `throne`, `flood` with `maren` and `self`), handed to E as a table in ACT3.md.
3. Update `ACT2.md` (a2_bell, what part two cut) and `OWNER_QUESTIONS.md` (rulings, what is still open).
4. `python3 tools/content_lint.py` passes.

## 5. The Pyre Court

The Regent is Ansel, a boy under the helm. At the finisher the player may finish, spare, take the throne or,
with a hand on the sluice, open it. What each means is in `STORY_BIBLE.md` section 8; the flood drowns the
pyre and the warmth with it. Nothing is asked after the duel: the epilogue shows it.

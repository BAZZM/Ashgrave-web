# The Assizes

Five quests in which the hero is tried for what they really chose. Words: `game/data/quests_high.json` (the land's pack,
desktop tier only, `Quests.high()`). A phone, or a game without that pack, does not know the quests; the save keeps them,
and the ring and the perk go on working there.

## When

`high_summons` begins by itself once Act 2 is over (`quest:a2_letter`), ten quests with a choice in them are done
(`count:cases>=10`) and none of `a3_taken`, `a3_raid`, `a3_glass`, `a3_rite` is under way. In Act 3 that leaves the time
between the raid and the glass, and everything after the rite. Nothing of the endgame is needed.

| Quest | Who | What |
|---|---|---|
| `high_summons` The Summons | Dunn | take the summons to the clerk, 4 hide to bind the charges, Mr Hoots certifies them |
| `high_witness` Good Character | Miss Pegg | two speak for the hero, one against, and the public looks at them |
| `high_hearing` The Hearing | Alderman Proud | four counts, an adjournment, the plea |
| `high_verdict` The Verdict | by itself | what the plea costs, and Dunn writes it down |
| `high_matter` A Small Matter | Mr Hoots (needs `high_hoots`) | the wolf's case, which goes by the hero's standing |

An offer comes after any earlier one the same person still has, as everywhere.

## Verdicts

`flags.high_hearing` is the plea, `flags.high_verdict` the sentence after "guilty". `Quests.standing()` makes one word of them
once `high_verdict` is done; each perk is one line where it is used.

| Standing | How | Cost | For good |
|---|---|---|---|
| `clear` Of Good Character | "Not guilty", offered with six of `record.kind` | walking | garlic from quests x1.1 (`quests.gd` `_complete`) |
| `work` Bound Over | "Guilty", then carry it | 6 oak logs (Baz if he was told on), or 3 trout for Queen Jenny | garlic from foes on the land x1.1 (`run.gd` `_apply_win`) |
| `paid` Paid Up | "Guilty", then pay | 3000 garlic | flasks 48 in place of 60 (`Quests.flask()`) |
| `tried` Not Worth the Bother | trial by combat | My Learned Friend, level 35 | foes start the chase within 5 m only (`overworld_interact.gd`) |

Every verdict gives 500 garlic and the Verdict Ring (surge x1.1, parries heal 2; half of each shop ring). Fifteen people have an idle
line for the standing. None of it reaches fights between players.

## What is read

- `record` in `quests_high.json` counts for `count:NAME>=N`: `cases` (47 quests with a choice), `kind` and `hard` (flags).
- Who speaks: `cast_beds`, `cast_hush`, `cast_glowy`, `poach`, `side_thralls`, `edge_ghost`, `brim_well`, `nab_tea`, `salt_ale`,
  `cove_foss`, `edge_bull`. Pinned to the file: `rd_count`, `elf_wick`.
- The counts: money (`poach`, `salt_ale`, `nab_tea`, `city_haw_lot`, `cove_foss`, `brim_well`, `edge_bull`, `sea_hour`), truth (`toff_cure`,
  `sea_tide`, `toff_skirt`, `city_lido_deep`, `city_wharf_tide`, `a2_letter`), mercy (`edge_ghost`, `strid_doe`, `neil_rope`, `cove_bird`,
  `brim_bear`), and the last (`city_charter`, `cast_hush`, `city_school`, `cast_bells`). Also `city_hall`, `oath`, `high_hoots`.
- The first that holds is said; the ones to regret come first. With none there is a line that needs no flag.

Written: `high_hearing` (`clear`, `bound`, `tried`), `high_verdict` (`work`, `paid`), `high_matter` (`back`, `wood`, `bench`).

## For whoever adds to it

- A step's `alt` (`docs/CONTENT_DATA.md`) is how one step becomes another errand. The talk box holds three choices.
- A new quest with a choice wants a row in `record.cases`, and its answers in `kind` or `hard` when they are plainly either.
  `tools/content_lint.py` refuses a flag nobody can set.
- Check: `node tools/check.js assize` (some ten minutes). One past: `--probe "--autoplay=gather --quality=full --delf-test --start=act3 --assize
  --assize-past=kind"` (`kind`, `ruthless`, `tight`, `rich`, `sparse`); `--assize-shot` holds the Champion for a picture.

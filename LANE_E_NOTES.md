# Lane E (engine) notes, Act 3

Contract: docs/story/ACT3_PLAN.md section 4, "E: engine". Second agent resuming the WIP commit 1a29fea.

## Per item
1. quests_act3 merged (absent file is fine): quests.gd `opt`, `_build`, `idle_lines`; story.gd `bark`, `lore_entry`, `ending`; pin_bot.gd pins it when present. DONE, checked (A3CHECK, file absent).
2. `main` in quests.json has the nine ids. DONE.
3. Conditional choices: `[text, value, conditions]`, quests.gd `talk` + `all`. DONE, checked.
4. `cinders` reward; owned item pays 60 garlic (Quests.OWNED_PAYS) with the caption. DONE, checked.
5. `flags.ending` written by duel.gd `_write_ending`. DONE, probed for all four.
6. Flood: duel.gd `can_flood`, `flood`; hud.gd prompt; Run.new_heir for `self`. DONE, probed.
7. take_throne -> Run.new_heir (bloodline + 1). DONE, probed.
8. `Run.encounter.spare_flag`: duel.gd `_spare_flag`, `_spare_foe`, `_finish`. DONE, probed (spare and kill).
9. npc_show: quests.json `npc_show`, quests.gd `npc_shown`/`npc_seen`, one line in overworld_interact.gd `_check_surroundings`. DONE, self-checked on a stand-in entity.
10. Saves: nothing new is required of an old save. quest-save: see results.

## Debug game arguments (duel.gd `_ready`)
- `--ending=finish|spare|throne|flood` (with a bot): the foe goes to the finisher a second in and that ending is taken.
- `--relics=N`, `--flag=a:b,c:d`, `--spare-flag=<flag>` (after `--wild=`), `--a3check` (runs quest3_bot.gd, prints `A3CHECK ok n=..`).
- Lines printed: `ENDING <ending> bloodline= loop= in_tower= flags= next=`, `SPAREFLAG <flag>=<value> kills=`.

## Hook shapes
See the final report / below (kept current).

## Checks
(filled in as they run)

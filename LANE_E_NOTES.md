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

## Hook shapes (for B and W)
- Conditions: one string or a list (all); a list inside the list is any-of. New: `started:id`. Read by `Quests.all(v)`; B's `when` can use it too.
- Choice: `["label", "value", conditions]` (third optional).
- Step: `"to_if": [[conditions, "npc"], ...]` beside `to` (first that holds wins).
- Reward: `"cinders": N`; owned `item` pays 60 garlic.
- `quests.json` `npc_show`: `{"npc": conditions}`. Shipped: kayleigh `[["!started:a3_taken", "quest:a3_rite"]]`, elder `["!flag:flooded=maren"]`, gaz_npc `["flag:gaz=spare", "quest:a3_rite"]`. `gaz_npc` is in `npcs` ("Big Gaz Cindermouth"). The land calls `Quests.npc_seen(e)` at overworld_interact.gd `_check_surroundings` (the `elif e.type == "npc" and not Quests.npc_seen(e): pass` branch, 2 lines); it hides `e.node` and blanks `e.label`. Anything else that lists NPCs can ask `Quests.npc_shown(id)`.
- Flags: `ending` (finish|spare|throne|flood), `flooded` (maren|self; never unset; use it, not `ending=flood`, for "Maren is gone"), `<spare_flag>` = spare|kill, `throne` = true (as before).
- spare_flag: `Run.encounter.spare_flag = "gaz"` before the duel. Spare = hold block at the finisher (the HUD's existing "stay your hand" prompt). The duel writes the flag, calls Run.on_win as for a kill (so `Quests.on_kill(encounter.wild)` runs for a `wild` encounter), and the record in `duel.slain` has `"spared": true`. The spared foe's line: bark moment `spare` for its display name (`barks: {"Big Gaz Cindermouth": {"intro": .., "death": .., "spare": ..}}`).
- Ending captions: story.gd `ENDINGS` (TODO(W) placeholders), or `endings` in quests_act3.json, same shape, which replaces an entry whole: `{"flood_self": {"say": "...", "after": ["...", "..."]}}`; keys finish, spare, throne, flood_maren, flood_self. Values may be `if` variants.
- Run.new_heir(): bloodline + 1, wakes by the hearth; used by throne and by flood with `a3_sluice=self`.

## Checks (16 Dec)
- smoke: ok. stripcheck: ok. content_lint: ok.
- `--quick endings quest-save`: 15/17; pin-content failed for the expected reason (quests MAIN, NPCS, NPC_SHOW, OWNED_PAYS, story ENDINGS) and was re-made; duel-deflect is flaky under load (base commit fails the same way: 1 of 4 on base, 1 of 4 here, run side by side).
- After: pin-content, duel-deflect, duel-tower PASS. endings PASS (11 runs). quest-save PASS.
- act2, act2-keep, act1-die: see the report.

## Left / notes
- tools/pins/content.json will conflict with B's lane (its foes and loot): re-make it after the merge.
- quests_act3.json absent here; with it present pin-content gains a `quest_data_act3` table (re-make the pin then).

# F4 handover: combat, progression, story (pieces F4-1 to F4-9)

Branch `claude/project-thread-ttkng5`, merged onto the lead's join 10 (`e3f7beaf`). Sources only: no packs, no `index.html`, no pin recorded, no limit
raised. Pictures and raw tables: `/mnt/project-files/phase-04/f4/F4-<n>/`.

## The pieces

| ID | What | Commits | Read |
|---|---|---|---|
| F4-3 | Story lines on a slip, up to three at once, turned with E, click or tap; fairer last stair; Usurper fought | b57194f4, 4c1f9a74 | `talk.md` |
| F4-1 | The surge does something of its own for each of the seven weapon families | 693d1570 | `docs/WEAPON_FAMILIES.md` |
| F4-2 | Thirteen armour sets with a rule of their own, five rings that cost something | f5789fd4, f8228bea | `docs/GEAR_EFFECTS.md` |
| F4-4 | The Assizes: five quests that try the hero for what they really chose, four verdicts | 3f1909b7 | `docs/ASSIZES.md` |
| F4-5 | Strong foes notice a habit, say so and answer it | 6d47c7b8 | `docs/FOE_READS.md` |
| F4-6 | The last bonsai: gold leaves, the day's cutting, the whole tree | 80468501 | `docs/BOUTS.md` |
| F4-7 | Weapon families level: -17..+16% of the mean to -8..+7% | dc0e3604 | `balance.md` |
| F4-8 | A cleared hall offers its laws for pay, and has an uninvited guest | 800aaf40 | `docs/DUNGEONS.md` |
| F4-9 | Rombald's stone is drawn (a script error each throw before); Gritstone Club 1.3 to 1.1; the slip is lower over a prompt | a973858c, 559c24f5, 839f4794 | |

Files outside F4's own list, each a few lines: `hud.gd`, `world.gd`, `world_hud_bag.gd`, `_gear`, `_moves`, `_explore`, `_bouts`, `overworld_interact.gd`, `overworld_loot.gd`
(a counter), robots, `tools/build.py` and `tools/draw_icons.js` (ring icons), `tools/review_checks.py` (Astra's; one row for the new check).

## An older save on load

Nothing is converted and nothing is lost. Every new key is made when it is first written; absent means "never done":
`bouts.gold`, `bouts.cut`, `bouts.whole`, `bouts.leaf`, `bouts.spar` (bonsai); `halls.guests`, `halls.done.<id>.terms`, and in a hall's run `terms`, `sealed`, `asked`;
the Assizes' quests and flags as any other quest's. A hall run half done keeps its one forced `law` to the end (in `hall-terms`).
What changes at once for an old hero: chain and scythe numbers, a whole set's rule, and the Summons comes if Act 2 is over and ten choices are on record.
Generated weapons keep the numbers they were made with. Going back to an older build drops the six new rings from the bag (`run.gd` keeps only ids it knows).

## Two builds in one fight between players

Read from the code; two different builds were not fought against each other. The five `pvp*` checks are same build against same build.

- `online.gd` and `duel_pvp.gd` are unchanged: no new key, no new move id. There is no surge at all against a player, on either build (`duel.gd` `input_super` returns at once),
  so no surge move can reach an older one.
- Set rules, clog, tight, teetotal, eel and lark rings, and foes' reading do not act there. Break numbers are not used there either (`duel_posture.gd` `e_gain` leaves at once).
- The families' numbers do not differ between builds there: every family fights as a longsword does (`combat_rules.gd` `family_feel(..., fair)`).
- Of the Verdict Ring only the healing (2 a parry) can count there, as an older shop ring's does, and is half of one.

## What needs a person

1. **F4-1** each family's surge: does it feel like that weapon, and can one tell what it did? Longsword, staff and chain first.
2. **F4-3** the Regent, first try, for somebody who is not good at it: fair with two flasks? And is a slip of three lines read, or clicked away?
3. **F4-5** a fight won only by dodging: is the warning noticed before the answer comes?
4. **F4-7** chain and scythe, for anybody who uses them.
5. **F4-8** the terms page, and whether guests are too easy (the robot won 120 of 120).

F4-2, F4-4 and F4-6 want a look and a laugh more than a feel. Not tried by anyone: a real phone, a real gamepad, Windows.

**On a phone:** no Assizes (its file is in the land's pack, like the other quests in it) and ring names in place of ring pictures. All else is the same.

## Checks

On 839f4794 (everything above, on join 10), one run each. Pass: `load`, `act1`, `act3`, `surge-arts`, `loot`, `hints`, `tally`, `high`, `assize`, `hall-terms`, `hall-combat`.
Fail and expected: `pin-content`, `pin-hud` (classic), `pin-scenes` (`PINS.md` says why for each). `content_lint` and `--stripcheck` ok.

On a973858c, before the join with F2 and F3, and not run again since: pass `boss-acts`, `bosses`, `endings`, `duel-win`, `duel-loss`, `duel-tick`, `duel-group`, `gear`, `bonsai`, `bouts`,
`arms`, `procs`, `pvp`, `pvp-tick`, `pvp-clash`, `foe-reads`. `duel-lock` passes on the tip, after the last change (`duel_read.gd`: a freed piece under the lock's panel).

`budget` passes. By its own count, in MB of 1,048,576: core 2.740 of 2.75, land 1.493 of 1.50, halls 0.357 of 0.36, east 0.349 of 0.35, the phone's whole download
11.88 of 11.90; memory peak 115 of 116 on the phone page, 166 of 256 on the desktop page.

`makers` and `hunts` pass too. The lead's join (c63725d2) passes smoke, the duel checks, gear, bosses, endings, bonsai and the pvp checks. `pin-figures` fails there, as `PINS.md` explains.
Not run: `hall-log`, the whole run.

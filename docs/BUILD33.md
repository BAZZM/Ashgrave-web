# Build 33 • journey checks

Start at 562fe05c until the release lands. Inspect the new remote refs before each PR. Use the third [handover](HANDOVER_ASTRA.md). Evidence labels follow the implementation brief. “Verified” is scoped to the named evidence.

## Step 0 • release baseline

| Area | State | Evidence or missing proof |
|---|---|---|
| Content inventory | Verified for tracked records | [Comparison](#content-comparison) and four negative controls |
| Join | Observed | [Checks](#join-checks) on 562fe05c |
| Title, first view, village | Observed | [First walk](#first-walk), keyboard input replay |
| Bow, recovery into roll | Observed | [Draw and release](#activities). Still need a rolling landing |
| Pull-up, jump, landing roll | Observed | Owner log, agility-real robot only. Replay ledge and awkward corner |
| Group of three by scenery | Observed | Owner log, duel-group and mercy, local duel-sworn. Need normal inputs and cover |
| Raid and defeat | Observed | Owner log, raid and clan-feud robots. Need first 20 minutes and defeat |
| Paid rematch, reload | Unexamined | Need a qualifying fixture and spend/reload comparison |
| Sheep trial, crossing, dye rush | Observed | [Start, exit, retry](#activities). Full runs outstanding |
| Frame cost and caps | Blocked | [Temporary limits](HANDOVER_ASTRA.md). Require measured village and both duels at old limits |
| Duel, crowd, Toffley, hall, late fight, ending captures | Unexamined | Capture at declared quality and viewport before changing each |
| Save continuity | Observed | Local QA copies only. Build 30 fresh, 32 fresh and first accepted quest. No mid-story or late QA copies found. Windows smoke launched the copied Build 30 save without errors and exited after 350 frames |

## Remaining passes

| Step | State | Next evidence |
|---|---|---|
| 1 tooling | Unexamined | Compare full scenario listing, quick, rule inventory |
| 1A opening | Observed | [First walk](#first-walk). Continue through first reward and next destination, compare native and web |
| 2 costs | Unexamined | Main steps with carried balances, no gifts at both rates. Continue 10× |
| 3 fights | Unexamined | Eight encounters, tells and responses under four conditions |
| 4 routes | Unexamined | Recommendations, tracking, checkpoints, repeated defeat, flags |
| 5 roads | Unexamined | Both directions at 100 m intervals, all lands and halls |
| 5A full route | Unexamined | Continuous run, branches and legacy saves |
| 6 candidate | Blocked | No number change, release or merge. Needs evidence above and owner approval |

## Content comparison

Run `python3 tools/preserve.py` from a checkout with Node, Playwright, and the base commit available. The manifest is rebuilt from Git and the current source, without reading packs or saves. The scenario fixture is the **names** in the actual Build 32 `node tools/check.js --list`, including generated cases. A nonzero exit means inspect each +, - or ~. A changed field needs review, even copy. No baselining by count. The optional `--skip-list` omits scenario checks.

On 562fe05c, 2,522 records matched. All 176 quests had registered givers and referenced quest prerequisites. All 297 step recipients, hall targets and required materials resolved. Main IDs and travel destinations resolved. Includes nested step conditions, dialogue choices, rewards, NPC visibility, 157 place records, 77 NPC labels, 77 weapons, 27 wild foes, skills, drops, purchases, recipes, 162 scenarios, land tables and all hall entries (including tests). The 18 hall definitions include ten test entrances and eight real halls. Inspect the registry in quests.gd for conditional loading, especially desktop high quests. A registered ID does not prove availability in play.

`python3 tools/preserve.py --quests-only --base 0c234970` reports 159 → 176, no removals. The 17 additions are three each in city_flock, city_paper, city_cross and city_dye, plus five fd_ quests. The comparison intentionally exits 1 here. In-memory negative controls caught a same-count rename of iron_longsword, a reward change, an absent elder and a missing nested prerequisite.

Scope limits include computed settings, bindings and locations. The scene declarations, script-level input tokens, settings keys, activity functions and constants supplement the JSON comparison. Procedural encounter staging, links assembled at runtime, save migrations and actual access still need play and robot checks. Art and rig have separate pins.

## First walk

**Input replay** on 562fe05c, local web entry, 1366 × 768 Full, installed Chrome with GPU, fresh profile, disabled relay, no game arguments. Enter at title, skip film, walk north-east using W and D. Overshoot Maren, move back with A, talk with E, advance, take the first option, E, J. The next goal points to Brannoc. Before reaching Maren the trail displayed 0 m while Talk was still unavailable. Reproduced at (9.75, 27) in a separate copy, 4.75 m westward to the elder. No quest progress or input timing from that fixture counts as continuous play. Weather and streaming time may vary. Keep local save copies and captures out of public logs.

## Join checks

**Robot-tested** on 562fe05c. Owner release log at 14:41 UTC confirms act1, act3, gather, hall-find, hall-test, duel-deflect, duel-lock, duel-slam, duel-pack, duel-group, duel-mercy, duel-group-heal and duel-group-hex. An unnamed eight passes were not counted. The initial local quick run passed load before stopping to avoid repetition. Isolated duel-sworn passed in 77 seconds after the release timeout. Local duel-win, duel-loss, gear and tally passed. Pin-content, pin-figures, pin-scenes, pvp, rig and classic passed. Remaining names were selected exactly to avoid running unrelated prefix matches, using installed Chrome with hardware acceleration.


Hardware Chrome differed on pin-hud. SwiftShader passed in 335 seconds on the same source, HUD and classic exact. No pins changed. Quick measures download size only, which passed. Additional full budget failed only on desktop land-meadow (65.4/64 MB). Phone passed. The desktop run of lane/astra-town-cost then measured 63.8 MB on this stop, 446 draws in Ballusbag, solo 63.8 MB and band 61.9 MB. Repeat at release.

## Activities

Local Chrome, 1280 × 720 Full, keyboard, loopback only. **Assisted input replays** on separate copies of the fresh save. Position before boot, Enter, wait, E to start, E to leave, repeat. Neither endurance nor natural discovery is verified.

- Toffley (293, 15). CROSS, timer, GIVE UP, CROSS again, retry. Fresh-save tutorial tips competed with the activity. Recheck on a story save.
- Saltcote (436, 3.15). DYE, six orders, leave, retry. Two DYE start/stop pairs and zero jackets hung.
- Hawton (506, 278.4). Bog Boggart forced a duel at the bell. With lane/astra-trial-bell, two starts and two exits without forced combat. Need an arrival on foot and full completion.
- Ballusbag (0, 34). Supplied hunters_bow and 60 arrows in an isolated copy, held R three seconds, released, pressed Shift then Space. Shoulder view returned to normal and 59 arrows remained. A dash does not demonstrate a landing roll. Still need a moving target and heavy landing within recovery.

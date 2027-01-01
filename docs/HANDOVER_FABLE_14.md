# Playtest 14 · The private realm → Fable 15

**Tested game** `8e91bdd64c4727603cc975909ef11d1d1901283b` on `lane/astra-playtest-14`. Fetch that ref and `lane/astra-join`. Start 15 from the **full published documentation tip containing this file**, verified against row 15 of the [register](https://github.com/BAZZM/Ashgrave-web/blob/lane/astra-join/docs/ROADMAP.md). Use only your assigned review branch. No live hosting or dev/main merges.

[Playtest 13 report](PASSBACK_ASTRA_13.md) · [13 road comparisons](evidence/13/road-sheet.png) · [Decisions](DECISIONS.md) · [Checks](evidence/14/checks.md)

## Try it

For the campaign, extract to a writable location and run **Playtest.cmd**. This gives each extracted copy its own offline profile. The raw executable can use your normal profile. Keep 13 installed separately as a fallback.

For a local private realm, use two copies of 14 on **one Windows PC**. Start **RealmHost.cmd** in just one copy. This optional host needs Python 3.10+ via `py -3`. The game itself needs no Python. The keeper uses a separate PrivateRealm folder. Keep that folder private, including old files. Never share it as part of a ZIP. All guests must be trusted.

1. Each player starts Playtest.cmd, opens Clan with C, looks into the realm and chooses **Come In**. Confirm the requested ID in the game. The operator enters that exact public ID at the host console and the guest retries. Each admitted key can receive one set of starting supplies. Do not approve a second ID for a returning guest. Keep each copy’s saved realm key.
2. Open **Exchange** on the Clan page. Choose a peer, select the materials and amounts, send an offer, then review and accept from the other copy. Goods stay in the bags until acceptance. If either party leaves, live quotes expire. Check balances after reconnecting. Garlic and story items stay out of the exchange.
3. Choose **Walk There**. Gather with the action prompt. Outside town use J or K to attack, F to guard, Q to parry and Shift to dodge. A sword is issued by the realm. Approach an accessible enemy vault, use the prompt and remain in reach. Wounds interrupt the attempt. Loot carried home can be lost on the way. Use the Clan page to leave. Type **stop** in the host window to shut down cleanly.
4. For Old Sumi’s ring or Lantern House use the ordinary game. Online.cmd retains the existing separate network options. No public server was started.

## What is proved

Verified 13 on `claude/project-thread-o3vnvk` at documentation tip `06fe1c2c1880db8c2d9e4f685f5197939f1259a7`. Tested `708a17c42f6a7e8050cf2ed650d19c0c05dc3c97` descends from 12 docs `3d1367d551cd2437bac0d735634a1ecbae24e34b`. Only documents and evidence followed the test. 14 starts on that tested revision and carries the 13 documents in this separate commit.

| ID | State | Tested SHA | Evidence | Gap and next action | Token plan / use, estimated |
| --- | --- | --- | --- | --- | --- |
| W01 W02 W03 | Private | 708a17c4 | Windows rebuild matches 13 PCK. Actual game and host passed war-gather and war-orders including forced process exits, 17 gathering orders, 8 yields and 45 clan orders. Recovered outstanding 44 and 45. Story files unchanged. | No human network test. | 12k / 16k |
| W01 W02 | Playable | 8e91bdd6 | Sealed movement now uses War sword controls and guard releases. Numbered hands for vault, banner, spike and cannon commands. Rechecked target at interaction, walls, owner, position, injury and replenishment. Windows rule pack 149 realm assertions including robbery interruption, replay and restart, plus 52 sealed restart assertions. Two Windows clients swapped 3 oak for 2 iron, locked, guarded and wounded one another. Both story saves matched byte for byte. A muted browser accepted a scripted peer’s quote on a Windows host. See the [review screen](evidence/14/exchange.png). | Test raids with people. Hand placement of buildings remains separate. | 25k / 30k |
| W03 | Local only | 8e91bdd6 | Invite roster on the packaged keeper, synced staging file, previous snapshot and atomic write-through replacement before order acknowledgements. Sealed movement saved about once a second when moving. Host lists only online traders and the parties see their own quotes. Three socket clients verified admission, quote privacy, stale refusal, out-of-reach refusal, restart and replay. The Windows game recovered orders 44 and 45, with 45 receipts total. Gathering passed 17 orders with 8 yields. | Operator admission is per key. No encrypted network transport, account identity, duplicate-human prevention or physical power-cut proof. Direct developer --sealed mode is still an unrestricted local fixture with ordinary file flushing. | 25k / 31k |
| P5A | Regression covered | 8e91bdd6 | Regent victory now requests the ending film even with four relics. The muted endings suite passed in 312 seconds. Choosing Spare at four still queued end_finish. Five relics permit end_spare. | Queue assertions do not verify film playback or credits. No continuous campaign this turn. | 8k / 10k |
| P00 P01 S03 | Partial | 8e91bdd6 | Pack parity, strip check, download check. Core 2.72/2.75 MB, east 0.349/0.350, Lantern 0.0409/0.047. Two 360-frame startup probes passed with new and copied Build 30 data. Lantern passed the three-client lock test, 40 holds and 221 interruptions across 12 hands. | No full budget, quick suite, pin approval, phone or live player testing. Windows focus. | 20k / 24k |

Estimates cover discovery, implementation, helpers and evidence. They are planning figures. Fable's full 13 budget and 21/23 quick are Linux results. Preserve both outstanding pins, the current limits and the 10× rate. See 13 for its exact coverage.

### Risks and retries

The first two-client run traded correctly but narrow brush buttons produced empty meshes. Replaced these with circular ink stamps. One simultaneous-cut run allowed one fighter to interrupt every attack. The check now alternates blows and requires server-reported damage to each fighter. The private host tests use isolated profiles on one PC. The Windows runner uses Godot's recorded crash phase plus actual process exit because its Windows self-kill exits with code 0. No human, live hosting or two-machine claim. The legacy War door remains available until the unified route has comparable coverage.

The first web capture timed out waiting for a second trader when the scripted peer connected before the browser boot. Joining the peer after the player entered the realm produced a readable review screen and a completed trade. Retest a long-idle peer and both arrival orders. The generated ID in the image belongs to a disposable test guest. At 1280 × 760 the terms and buttons are legible. The singular offer label uses plural wording. Narrow phones still need review.

Windows build 2701011902. ZIP SHA-256 `b0262f8be32e0f05e9baf1c20b78adcea646657ccc7d21bae8e1e3bad61cd124`. PCK SHA-256 `7941baef636a4ee6c445ec6632b527ad104d24ed323c89926802ac346879efd1`. The checks file includes both 13 and 14 file hashes. Keep the game base intact and use the register for the 14 docs revision.

## Fable 15 · Start from the published 14 documentation commit

1. **P5A P04 P02** · Run a clean 10× campaign with ordinary controls through the Regent, film, credits and return on one revision. Track quest clarity, actual equipment, travel, difficulty, saves and timing at each act. Include owner feedback if available. Verify the five-relic Spare separately. Preserve the ending rules.
2. **P05 P1A H01** · Inspect the road in both directions across the regions, especially the pale Delf, the phone ember arrow, rank silhouettes, contact at land distance and the early combat curve. Make fixes driven by what you see. Read the pending decisions in 13 first. Do not adjust unapproved tuning, references or limits.
3. **P00 P03 W01 W03 S03** · Verify both budget tiers, quick checks, tick timing, both rings and private recovery on the same final game commit. Retain failures and the reason for every retry. Verify exchanges from ordinary controls and interrupted raids. Real phone, separate computers and human approval stay open until evidenced.

Use bounded parallel assignments where available. One owner integrates shared files and packs. Reserve the final quarter for verification, packaging and evidence. Keep the modular masked Heir, controls, 10× XP, saves and authority boundaries. Never import story wealth or test equipment. Stay in disposable profiles offline or on private loopback. Keep Godot `--headless --audio-driver Dummy` before `--`, browsers headless and muted, Blender in the background with audio disabled. Avoid all visible windows. Do not start a public host or release a build.

Push your tested game to your assigned review branch. Then commit the return and evidence separately under docs only. Start `docs/PASSBACK_ASTRA_15.md` at byte zero with these four lines, replacing angle-bracket fields with the actual values.

~~~text
ASTRA RETURN READY 15
Base <full published 14 documentation tip from register row 15>
Return branch <exact review branch without origin/>
Return commit <full tested 15 code SHA before docs>
~~~

Follow the [shared handover protocol](https://github.com/BAZZM/Ashgrave-web/blob/lane/astra-join/docs/ROADMAP_HANDOFF.md). Keep the branch available for verification. Astra can pick up a valid 15 return for 16 when allowance permits. Build 33 needs owner review.

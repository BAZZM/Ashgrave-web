# Playtest 07 • shared War on Windows

31 Dec 2026. Source 94f3bb25. Extracted desktop 2612310642, Godot 4.5.2. PCK SHA-256 de2304041eb6cccaf2c8bcf1ad9f418630891d7ca10a79e32672933bc4c5a340. Loopback only, 60 ms simulated delay each way, disposable profiles. No tunnel, public host, hosted site, human match or browser participant. New evidence superseding the older "never tried on Windows" note for the native bot paths only.

**Overall result is FAIL.** The gameplay assertion counts below do not imply a clean client exit. On repeat all three human-role bots printed done, then exited with 3221225477 (0xC0000005). This repeated both headless and with the compatibility OpenGL renderer and silent Dummy audio. Logs reported leaked rendering resources on shutdown. The underlying cause has not been isolated. Ordinary story startup on a copied save had a clean result in the earlier release smoke. There is no evidence here of a crash during a human match.

| Scenario | Gameplay assertions observed | What happened |
| --- | --- | --- |
| Clans, A | 11/11 | Founded, used vault, saw friend, built and changed hut, took land, mended, took wall hit, suffered robbery and banner loss |
| Clans, B | 9/9 | Joined by code, could not take without permission, saw hut and foe, parried, was downed, saw banner fall |
| Clans, C | 14/14 | Rival founded, fought, roped and aimed cannon, breached, entered, saw hut, stole and carried 40 logs, reconnected, pulled banner |
| AI raiders, E | 9/9 | Horn, cannon, raiders, spiking, wall, fall and retreat. Failed clean exit check |
| Bad line, F | 5/5 | Drops, forced server termination, restart and accounting. Failed clean exit check |

The first headless sweep saw 48 successful gameplay assertions. Exit codes were explicitly logged on the subsequent three-client repeats. The rendered three-client run recorded 91 engine error lines per client including the leaked MultiMesh report. The rendered E/F follow-up was stopped for the user’s viewing session. It provides no result.

## Reproduce without sound or visible clients

Use the exact extracted pair in a test workspace. From this branch run `py -3 tools/war_windows.py path/to/BonsaiBadmen44.exe clans` in a hidden console. Omit the final argument for all cases. The helper uses --headless and --audio-driver Dummy with isolated profiles and no visible launcher. Require every expected assertion, a done marker, exit zero and clean logs. The helper intentionally returns a failure for this build.

Next compare ordinary clan exit, a connected idle client, bot completion and the same flow without the bot callback. Inspect references held by war_online_bot.gd, raid.heard, the world, timers, transport and rendered structures on exit. Distinguish a retained object from the crash itself. Fix only after reproducing on the returned build. Repeat with process exit and resource checks. A rendered retest requires a truly off-screen environment. Do not focus, resize or maximize windows on the user’s display.

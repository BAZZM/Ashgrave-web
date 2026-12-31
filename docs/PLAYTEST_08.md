# Nightfall • Playtest 08

Windows 2612311255 · 31 December 2026 · source fa696d8f · review build only

The starting point is Fable’s d8536378, recorded in [the return](https://github.com/BAZZM/Ashgrave-web/blob/15f53051/docs/PASSBACK_ASTRA.md). Keep 07 for comparison. The Desktop ZIP is self-contained when extracted. Use **Playtest.cmd** for an offline, isolated profile. **Online.cmd** uses the playtest installation and turns on presence and friend tables. Close one before opening the other. Starting the EXE directly skips the launcher’s profile isolation. No patch URL, release increment, production change or save migration.

## Five minutes in Ballusbag

1. Start a new test game. In daylight, compare the starter's hood and red scarf with the bandit’s tied head wrap and the farmer’s wide brim. The camera, controls and default 10× XP for the journey are unchanged.
2. Press **C**. Read the realm, Heir, power, land and vault. Look for a warning about exposed edges or vault goods if you own a camp. Close with Esc. Reading the panel requires no membership or network.
3. While free to move in Ballusbag, press **L**. Drag around the seats and look for the ink pines in the windows. Select **The False Bell**. No garlic is required.
4. Use **1**, **2** or **3** for the crew, then a different number for the decoy. The watch learns from earlier crossings. A high watch score makes a useful decoy. Enter advances the report. Breach, steal and get home in six bells. **B** offers a banner detour while there is time. Esc returns to the tables.
5. With earned garlic, try roulette from one garlic or sit down for hold’em with 20. Roulette commits a known result once at lock, then reveals it at the end of the spin. If the guest leaves during a live hand, the host continues and the empty chair folds at its next decision. An all-in seat cannot be forced to fold when it has no decision left.

## Art review

Open [the local comparison gallery](evidence/08/index.html) from a checkout, or use the original 1280 × 720 captures below. A headless, muted Web build used the project’s room and figure inspection scenes. Equipment in the line-up is staged for review. These are in-engine views, independent of Windows display testing.

| View | Returned build | Nightfall |
| --- | --- | --- |
| Hood, eyes and lower mask | [Before](evidence/08/before-cast-face-start.png) | [After](evidence/08/after-cast-face-start.png) |
| Starter, duelist and warden at fitting ranks 1, 3 and 6 | [Before](evidence/08/before-cast-heir.png) | [After](evidence/08/after-cast-heir.png) |
| Land camera, iron longsword | [Before](evidence/08/before-cast-land-start.png) | [After](evidence/08/after-cast-land-start.png) |
| Villager, bandit and Gravemaul | [Before](evidence/08/before-cast-others.png) | [After](evidence/08/after-cast-others.png) |
| Lantern House, seat zero | [Before](evidence/08/before-room-start-table.png) | [After](evidence/08/after-room-start-table.png) |

[House entrance](evidence/08/after-ui-lobby.png) · [Choose the crew](evidence/08/after-ui-bell.png) · [See the interception](evidence/08/after-ui-resolved.png) · [Late gear and guest](evidence/08/after-room-late-table.png)

The Ashen Blade starts with a soot hood and ragged red silk. From combat level 25, the asymmetric shoulder broadens the outline. At 70 the Exiled Noble gains a high wine and gold collar. The six existing milestones remain 1, 10, 25, 45, 70 and 90. Equipped helmets, complete specialist outfits and earned Hollow keepsakes still follow the profile. The new art adds no stats. Gravemaul’s swept mane and bound tusks read above the weapon.

The seated camera rises from 2.55 to 2.72 m and pulls back from 4.40 to 4.48 m. The warm key shifts from #fff0d8 to #ffe8c5. One mesh per window draws the mountain layers and birds. Another draws the currents in the felt. Both outfit tests put hands at 0.86–0.87 m over the 0.83 m top. The Heir looks within 2° of centre in starter gear and 4° in the late fitting. Side seats vary up to 18°. The cloak can still hide the stool.

## Verification

- Desktop ZIP SHA-256 `754f81b261b3c46695a404968a1ad2bd296563911d78c8a7392db98cbfc3d4b1`. Extracted PCK SHA-256 `38b6433a26ea3fdf5d799c65244bd5aa8034fcdcf451301359efb728585fd79e`. Rebuild with `python tools/desktop.py --playtest --update-url= --build=2612311255`. Retain checkout bytes. ZIP timestamps may vary.
- Windows Godot 4.5.2 used headless mode, Dummy audio, offline mode, hidden processes and disposable profiles. The extracted EXE completed 360 fixed-rate frames and exited zero with each of an empty profile and a copied Build 30 fixture. No engine errors in either log.
- The original Windows idle client finished 2/2 actions but exited 3221225477 and leaked renderer resources. Clearing the order hook alone was insufficient. Releasing the clan helpers and build wheel before renderer shutdown fixed the same repro, 2/2 with exit zero. [Windows harness](https://github.com/BAZZM/Ashgrave-web/blob/1d885491/tools/war_windows.py) used only loopback.
- The extracted checkpoint passed all 48 War assertions, including three clients (11 + 9 + 14), raiders (9) and forced host restart (5). All five clients exited zero. The harness reported no script or engine errors.
- `python tools/nightfall_check.py PATH_TO_EXE` creates an instrumented pack. Across seeds 1–100 the route policy stopped 22 times, returned with ordinary cargo 49 times and brought the banner back 29 times. The purse stayed at 50. One red win followed by zero paid exactly once each. A guest leaving the host all-in left 53 garlic from 50 after the blinds. The lobby and world HUD returned. This exercises the local game logic with a simulated departure.
- Blender 5.1.1 in silent background mode verified six generated pieces with `tools/nightfall.py -- --check`. The low-detail check verified all 770 pieces. Web build consistency, comment stripping, muted Chromium smoke, keyboard and click navigation into practice and all 14 gallery assets passed.
- The first web run passed 20/23. Isolated reruns passed both HUD references and the two-player duel (12 attacks, 12 answers), for 22/23 across runs. The only remaining failure is simulated phone video memory. Quarry measured 20.6 and 20.5 MB against 20, tower 18.1 MB twice against 17. The unchanged Fable return measured 21.3 and 18.1 MB at those stops. No pins or limits changed. The HUD check initially timed out at 240 seconds. The first PvP run recorded 11 answers for 13 attacks. The rerun used an exact-name filter so only the two failed scenarios ran, serially and with the original assertions and timeouts. Treat this as a timing risk.
- Desktop budget passed. Compressed core 2.73 MB against 2.75. The solo duel measured 63.5 MB of video memory and 413 draws against 64 MB and 500. Phone heap peak 96 MB against 116 in both 08 runs. The Fable comparison also exceeded Howarth video and Saltcote allocation limits. These are headless Chrome runs on Windows, with encounter and streaming variance. They establish that both problem stops could fail before this branch, without identifying the precise cause. Next isolate a quarry interruption and retained resources on tower entry. See [earlier quarry observations](PERF_BUDGET.md#lighter-weapons-on-phones) just before the weapon notes.

## Boundaries and next work

The Clan panel reads the current story or test realm. Online in the Desktop launcher does **not** connect to a War server. There is no online story transfer, public realm, import of boosted test gear or competitive deposit. Follow [the consolidation plan](https://github.com/BAZZM/Ashgrave-web/blob/1d885491/docs/FACTIONS_NEXT.md) to share one Clan page and one earned appearance across local and hosted sessions. Server-issued inventory, identity and durable receipts come before real stakes. Test disconnect and rejoin without a second raid or reward.

The False Bell is solo practice. Next, test whether players can read a feint without sound. Prototype the Scar Map for a returning defender, then The Last Bonsai for boss practice. The [ranked queue](https://github.com/BAZZM/Ashgrave-web/blob/1d885491/docs/AFTER_FABLE.md) also retains Cut the Moon, The Stolen Name, One More Chair, Garlic on the Run, Rooftop Wake, The Sword Has a Shadow, The Wrong Funeral and The Blacksmith’s Signature.

Friend tables are for trusted playtest partners only. The relay can see cards. A forged result, a failed host, two open clients or a stale wallet can still give incorrect balances. A durable round ledger and authoritative settlement remain open. No public matchmaking, hosted service, real two-network test, physical controller, phone, foreground Windows rendering, audio check or full release suite. Keep the existing reference images until reviewed.

# Independent review · Playtest 17

2 January 2027 · [How to play](../../PLAYTEST_17.md) · [Fable's original scope and checks](../../PASSBACK_ASTRA_17.md) · [Review commands](../../REVIEW_TOOLS.md)

## A6 · Identity and startup

- Incoming 16 documentation `dd5228a47bff33a2ebe8b3aadde1831aac6f1d85` is an ancestor of tested game `4a69fd6173ea7f7e42d37cbb4da353f89bd5d98d`. The Claude branch `claude/project-thread-o3vnvk` reached `a156c1153d13a67a44c220f045acc831bf1323e4` with changes only in the decision log and return note after testing.
- Built locally with `py -3 tools/desktop.py --playtest --update-url= --build=2701021126`. Windows Desktop ZIP **BONSAI 44 - Astra Playtest 17.zip** SHA-256 `65b21264b142c26040c3db441ddab122f96343390b64a3a0bf7fcbc51021fd45`. The separate offline shortcut targets the verified Playtest.cmd. Older 15, 16 and 16 Field checkpoints remain in place.
- PCK SHA-256 `4117cf7423da9d969d98adc0baf159ace2ff3a19d5a77f719c185d9b491ca22f` matches the handover. Windows executable matches the cached Godot 4.5.2 release template. Archive CRC checked. ZIP hashes differ between packagings, so compare the PCK for game identity.
- The archived pair started with a fresh profile and a disposable Build 30 fixture on Windows, each with a 360-frame exit limit and no error lines. These are startup checks. The five older-save comparisons in Fable's report were separate tests.
- Review tools at `bb2953851cf7547f9fd2eeec0d2abbdc4c7b74d2` changed no game files or served packs. No ship decision, public traffic or real profiles. Runtime checks used hidden, silent processes, disposable profiles, private loopback and a muted headless browser.

## A1 · Automation

The review build tool ran end to end in separate staging with an empty profile and the copied road7 fixture. Both exited cleanly with zero warnings. The staged ZIP and closed shortcut were verified. [Machine record](automation.json) contains the staging archive hash, which differs from the delivered Desktop ZIP above. The PCKs match.

Five tool tests passed for isolation, fixture preservation, archive rejection, report scope, failed retries and missing results. The [affected-check list](impact.json) compares 16 to 17 using only the three local receipts. All nine targeted Windows scenarios have matching evidence. Web items marked missing have no local receipt in that input set. Consult the Linux handover for earlier scoped results. Unmapped tools require manual review. The runner initially lacked its local WebSocket package in the new worktree. Reusing the project's existing dependency directory resolved setup. No test thresholds were changed.

## A5 · Final browser budget

The previous budget was on 7c2bfb3a. A separate full run on the **final** game 4a69fd61 passed in 1,181 seconds. [Both tiers and all measured stops](budget.json). These are Chromium measurements on Windows. A phone-shaped viewport does not prove device compatibility.

| Measurement | Observed | Existing limit |
| --- | ---: | ---: |
| Desktop Full 817×645 peak WebAssembly | 166 MB | 256 MB |
| Safe 844×390 @2 peak WebAssembly | 115 MB | 116 MB |
| Safe Quarry video | 18.8 MB | 20 MB |
| Safe Tower video | 16.4 MB | 17 MB |
| Safe Saltcote allocated heap | 58.6 MB | 64 MB |
| Core download | 2.72 MB | 2.75 MB |
| East download | 0.349 MB | 0.350 MB |

The survey logged slow dressing at several stops. Check real devices for frame pacing and slow outfits. The close east budget is why the local Field journal experiment remains separate.

## A6 · Private Windows multiplayer

- [Legacy driver](legacy.json) passed clans, raiders, reconnect, look and scar. The open host now saves before acknowledging a transfer. Fable verified 100 units were conserved over host crashes. A waiting order can still duplicate goods on **client** death. Keep open War away from shared competitive stakes.
- [Sealed driver](sealed.json) passed gathering, 45 orders, the swap scenario with 13 and 9 orders, and 23 raid interruptions including five client process kills. All used the extracted executable and pack. No two-household or public-network claim.
- Fable verified the Precentor pickups and repaired the robot's stopping distance. Dialogue delays improved but remain observable. The owner still needs to assess message pace and attack readability. See [the review](../../p16/review.md).

## A2 · Comparative probe

[24 distinct scenarios and repeatability check](duels.md). The initial default-mode timing differed on replay. The fixed-tick fixture matched on repeat. Do not infer player difficulty from a single seed. Keep human observations, campaign outcomes and isolated duel results separate.

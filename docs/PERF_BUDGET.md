# Game performance checks

The executable rules are in [budget.js](../tools/check/budget.js), [soak.js](../tools/check/soak.js) and [pins.js](../tools/check/pins.js). The [measurement history](PERF_HISTORY.md) retains the earlier tables, techniques and reasons. Search that file for old section references.

| Change | Run from the root |
|---|---|
| Each PR | `node tools/check.js --quick` and the scenarios affected, by prefix |
| Art, shaders, startup or retained assets | Add `budget` by name. Quick alone measures downloads only |
| Memory across repeated play | `node tools/check.js perf-soak` |
| A refactor | Keep the content, figures, HUD and scenes pinned. Investigate every difference before any deliberate update |
| Release | `node tools/check.js` with the built files unchanged for the entire run |

Install the relay dependencies with `npm ci` in tools and use Playwright with Chromium. `--list` lists all registered names. Use the local relay. Send output to a log, check the final count and failure lines. Preserve the exit status.

## Limits in force

- Gzip MB by file or set. Core 2.75, engine 9, phone total 11.90, desktop add-on 8, land 1.50, desktop total 20.40, halls 0.36, east 0.35, sea 0.80. Music 7 MB per format and stills 2.4 MB. See budget.js for which files count.
- Desktop Full at 817 × 645. Allow 128 MB of live allocator use, 64 MB of video memory and 500 draws. Quarry video 68 MB and band draws 800. The owner allowed 68 MB for solo and band and 560 draws in the village **only for Build 32**. Return to the original values for the next build. Check the actual branch limits before comparing reports.
- Phone Safe at 844 × 390 and DPR 2. Each stop has its own memory and draw limits in budget.js. Look for missing stops, including title, village and tower. A desktop-only run cannot certify the phone.
- Soak uses at least five journeys. Peak video 57 MB, peak heap 168 MB, phone title 48 MB. Check per-cycle growth and orphans separately. A flat graph can still exceed a peak limit. For a longer run set `SOAK_CYCLES`.
- Pins compare both the look and resource cost. With unchanged art, compare like renderer, viewport, tier and revision. If the change is intentional, record why and inspect the actual differences. Scope `PIN_UPDATE=1` to the affected scenario. Never blanket-refresh pins or raise thresholds to hide regressions.

## Diagnose a failure

Use `BUDGET_ONLY=desktop` or `phone` to isolate a failed tier. `BUDGET_DUMP=1` shows mesh costs, `BUDGET_GL=1` records graphics allocations and `BUDGET_STOPS=duels` narrows a dump to fights. A reduced probe cannot replace the complete affected check. To compare engine readings with play, record frame intervals, slow frames, device, renderer, input, settings and route. Keep native and web measurements separate.

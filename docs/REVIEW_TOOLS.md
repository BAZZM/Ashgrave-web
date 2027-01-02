# Private review tools

Run from a reviewed checkout with Python 3.11+ on Windows. The tools use the repository's existing desktop builder, Godot release template and native input probe. Keep the continuous integration workspace, disposable fixtures and output folders separate from player profiles. Nothing here updates a live build or opens a browser window.

## Package and verify

```powershell
py -3 tools/review_checkpoint.py "../artifacts/Playtest 17" --fixture ../fixtures/build30-fresh.json --build 2701021126 --expected-pck 4117cf7423da9d969d98adc0baf159ace2ff3a19d5a77f719c185d9b491ca22f --links ([Environment]::GetFolderPath('DesktopDirectory'))
```

The example expects a locally supplied disposable save and the Playtest 17 game files. Substitute the assigned build number and PCK hash for later returns. For a new candidate omit both to use the builder's normal revision timestamp. Omit `--links` to leave the ZIP and extracted folder in staging only. Use a new output name. The optional shortcut points to the extracted folder, so keep it in place.

The tool requires a clean checkout to attribute the archive to a commit. It runs the offline playtest builder, checks the ZIP inventory and CRC, compares the extracted executable with the cached Windows template and verifies the PCK and offline launcher. It boots two isolated profiles with Dummy audio and a 360-frame limit, then saves `checkpoint.json` with hashes and results. This checks startup only. Review actual saved inventory and campaign progress separately. Build from trusted local sources. A matching local checksum alone does not establish who authored a file.

## Plan checks and retain results

```powershell
py -3 tools/review_checks.py summary windows ../results/war.log --revision 4a69fd61 --platform windows-4.5.2 --out ../results/war.json
py -3 tools/review_checks.py summary web ../results/budget.log --revision 4a69fd61 --platform windows-4.5.2 --out ../results/budget.json
py -3 tools/review_checks.py plan dd5228a4 ../results/war.json ../results/budget.json --revision 4a69fd61 --platform windows-4.5.2
```

Each log should cover one run. Keep separate records for failures and retries. Supply the actual tested game revision, platform and toolchain yourself. The summary saves a digest and extracted measurements without raw account IDs or save contents. The web format comes from `tools/check.js`. Windows format covers `war_windows.py` and `war_sealed_windows.py`. A budget result with only downloads or one tier never counts as both tiers. Check the runner exit code as well as the summary. A missing footer, traceback, conflicting result or missing survey stop warrants review.

The planner suggests checks for touched systems. It lists unfamiliar files for manual review. A missing result means no matching receipt was provided for that revision, platform, runner and scenario. Consult the handover for manual results and checks on identical code before scheduling work. This is a triage list, not a release gate. Retain prior evidence with its original scope. Use the existing `tools/look_sheet.py` for visual contact sheets and `tools/content_lint.py` for consistency checks.

## Measure late bosses

```powershell
py -3 tools/review_bosses.py --levels 35 40 46 50 --gear fresh average strong --out ../results/late.jsonl
py -3 tools/review_bosses.py --levels 46 --bosses usurper usurper --seed 1 --out ../results/replay.jsonl
```

The default sample is three level 46 fights with mid-tier equipment. Use smaller slices when comparing a single change. Each JSON line records one fight and a defeat is a valid result. Preserve a partial file if a run stops. Select only missing combinations on the next run.

This is an offline simulation. The existing input robot plays against the real duel AI in a temporary pack with a separate profile per fight. It uses the opt-in tick combat mode and a fixed 60 FPS time source for hit-stop and buffered inputs. The Usurper uses the throne flag. The tool validates opponent identity, levels and equipped item IDs. It never adds the probe, levels or items to the shipped game. The presets use tier 1, 3 and 5 longsword sets, equal skill levels, two flasks and no campaign progression. The default intended miss probability is 0.1. Time is combat time. Health lost counts observed damage relative to starting maximum health. Healing sums observed positive HP changes between samples. Opposite changes within one frame may cancel. These trials do not measure travel, story eligibility, human difficulty or default-mode timing.

## Tool checks

Run `py -3 tools/test_review.py` to test archive validation, isolated launch arguments, fixture copying, missing coverage and failure retention without opening the game.

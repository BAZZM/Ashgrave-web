# Ballusbag • retaining the windows inside the old limits

Build 32 submitted each lit building twice, including full vertex buffers for both surfaces. The window pane already has its own corners. A two-texel mask now selects the existing window emission or the baked wall. One shared toon material, one indexed mesh and its existing ink overlay replace the split. The cel window keeps its own albedo and colour. The ink normals use the signed-byte representation already used by figures. Buildings, collisions, shadows, fades, lights, other land pieces, active outfits and the cache size stay intact.

Run `python3 tools/town_corners.py` after changing town geometry. It reads the actual index stream. All 17 pieces and 56,080 triangles passed. If the window faces ever share a corner with a wall, split that corner in the asset before applying the mask.

**Robot-tested** with the desktop web tier (817 × 645 Full, Chrome, hardware acceleration), same survey route and counters on 562fe05c and this branch. One run each. The phone budget passed on the base. This desktop-only code isn't loaded at Safe. The candidate measures the original 500 village draws and 64 MB fight ceilings again. No performance limit went up.

| Stop | Video MB before → after | Draws before → after |
|---|---|---|
| Ballusbag | 57.8 → 56.7 | 484 → 446 |
| Meadow | 65.4 → 63.8 | 385 → 381 |
| Solo | 65.4 → 63.8 | 416 → 416 |
| Band | 63.9 → 61.9 | 456 → 750 |
| Tower | 47.8 → 46.2 | 392 → 392 |

The baseline failed the meadow. The candidate passed the desktop budget, including the 800-draw band cap. The band stop varies considerably as fighters come into view. No claim of a combat draw or frame-time improvement. Meadow and solo have only 0.2 MB headroom in this run. Review those stops again during the release sweep. Keep any failure visible.

Input replay from a copy of the fresh save at (9.75, 27), 1366 × 768 Full, facing north after Enter, isolated local storage and localhost relay disabled. Compare the lit window strip to the left of the central house, the small lit panes to the right, the roof silhouettes and the street. Weather and streaming are unfixed. The trail still says 0 m here because the independent navigation fix is on its own branch.

| Before | After |
|---|---|
| ![Base village](evidence/33-town/before.png) | ![Single surface](evidence/33-town/after.png) |

## Scene references

Updated only the Hearthvale and Greywood scene references. Normalising the former pair of index streams into a single sum yields the same meshes, counts and bounds. Nodes, mesh objects and primitives agree. The new shared light mask adds one material. Draws in these fixed views went from 425 to 353 and 358 to 358. The tower reference stayed untouched. All three scenes then passed on the release fixes from dev.

## Five-cycle return to town

On top of the wall and window change, the web soak still peaked at 58.9 MB against the existing 57 MB ceiling. The peak followed a return to town and cycling through the menus. The desktop outfit cache now starts releasing the oldest unused outfits above 14 entries. A mesh with a live wearer or a resting reference stays, as do the newest entry and the two tracked hero looks. The hard ceiling remains 18. Safe keeps its existing policy.

Installed Chrome, hardware rendering, five-cycle perf-soak passed. The five screens samples were 51.32, 56.37, 56.06, 54.68 and 56.40 MB. Peak heap was 165.6 of 168 MB. The desktop budget rerun passed with 441 village draws, 62.4 MB at the meadow, 61.2 MB solo and 59.5 MB band. This test measures memory, not redress latency on an older device.

This last change is separate from Playtest 03, which includes the wall and window changes only.

# Evidence from the owner's own devices

Phone testing is off (owner, 3 Dec 2026). Desktop screenshots and readouts stand in
for it. Desktop shows how the game looks, runs and how much memory the tab uses; it
cannot show whether an iPhone still reloads, because desktop browsers have no
comparable memory cap.

| File | When | What | Readout (`?perf=1`) |
|---|---|---|---|
| `desktop-01-victory-greywood-night.png` | 3 Dec 2026 | Victory screen after a duel in Greywood at night, Build 20, desktop browser, window 817x645 (nearly square; the game frames for a wide phone) | 60 fps; frame avg 16.7 ms, p95 18.0, worst 29.0; stutter in the last 60 s: 4 frames over 50 ms, 3 over 100 ms; draw calls 299, objects 640, primitives 84,724; nodes 1,308; texture memory 18 MB, video memory 21 MB, wasm heap 95 MB; marks: chunk builds of 18.0, 10.0 and 8.0 ms and one "terrain frame" of 156.0 ms; one logged note, "hidden 40m duel Greywood 115MB" (the tab went away while hidden: not a crash; heap was 115 MB at the time) |
| (image not filed: it reached the chat but was not saved to the build machine) | 3 Dec 2026 | The map screen in the same session: QUALITY: FULL; the desktop's "GPU textures" lines read S3TC BPTC (desktop formats; they say nothing about an iPhone). Two discovered places shown (Hearth, Fallen watchtower); the "Hearthvale" region label and the "Hearth" marker label overlap | 58 fps; frame avg 17.3 ms, p95 19.0, worst 166.0; stutter in the last 60 s: 2 frames over 50 ms, 1 over 100 ms; draw calls 323, objects 920, primitives 78,964; nodes 1,241; texture memory 19 MB, video memory 22 MB, wasm heap 95 MB; same marks and logged note as the first shot |
| `desktop-03-duel-greywood-bandit.webp` | 3 Dec 2026 | A duel against a Greywood Bandit by day, at the "STRIKE!" prompt, same window (817x645). The hero is cropped off the left edge; the touch buttons (dodge, block, surge, ranged, potion) are drawn at phone size over the scene | 56 fps; frame avg 17.7 ms, p95 18.0, worst 276.0; stutter in the last 60 s: 5 frames over 50 ms, 5 over 100 ms; draw calls 334, objects 669, primitives 68,499; nodes 1,438; texture memory 14 MB, video memory 18 MB, wasm heap 79 MB; marks: chunk builds of 16.0 and 10.0 ms and a "terrain frame" of 143.0 ms |

**Desktop is the owner's main way to play from 3 Dec 2026.** All three shots come from a nearly square window.

| File | When | What | Readout (`?perf=1`) |
|---|---|---|---|
| (image not filed: it reached the chat but was not saved to the build machine) | 3 Dec 2026 | The same duel a moment later, as the bandit strikes: large flat translucent orange diamonds cover the middle of the screen. This is the enemy's strike trail (`_update_trail` in `placeholder_visual.gd`): one flat quad stretched between the blade's position on consecutive frames, so a fast swing near the camera, or any dropped frame, makes each quad very large | 41 fps; frame avg 24.3 ms, p95 33.0, worst 45.0; stutter in the last 60 s: 7 frames over 50 ms, 6 over 100 ms; draw calls 343, objects 670, primitives 71,475; texture memory 18 MB, video memory 21 MB, wasm heap 79 MB |

# The first conversation

Real input, installed Chrome at 1366 × 768 Full, modular cast, local server, no public relay. The first visit and the return use different moments in the story. Both are at the hearth. These are observations of play, not a pixel comparison.

| Earlier | Current |
|---|---|
| ![Old prompt](title-before.png) | ![Continue on a played save](title-resume.png) |
| ![Both people look away](maren-before.png) | ![The heir turns to Maren and lowers the blade](maren-during.png) |

1. Start a fresh local profile. Choose Begin Story. Walk to Maren by the hearth. The route and first tip point to the same person.
2. Talk to her and accept The Thirty-First. Reload. Continue leads to the step about Brannoc even at combat level one.
3. Speak to Maren again, then decline her optional offer. The camera returns to the original heading, equipment reappears and the tracked route stays on Brannoc.

![Equipment and objective after dialogue](maren-after.png)

The native combined preview also booted a copied older save. Equivalent native camera shots, other conversations, a physical phone, gamepad, the first fight and the reward still need a walkthrough.

## Reviewing the title reference for Playtest 05

| Earlier title | Updated title |
|---|---|
| ![Title at the old size](title-pin-before.png) | ![Continue and a smaller wordmark](title-pin-after.png) |

The transparent test viewport above uses the same inputs as the default HUD check. Compare it with the walking screenshots above for the backdrop in play.

The title redesign changes the default HUD snapshot file intentionally. To distinguish actual layout changes from small raster differences, I captured each viewport as a lossless PNG directly after the screen check on dev 9c288250 and the opening branch. Both used installed Chrome with SwiftShader, Full, touch and desktop, at 1280 × 720 and 960 × 540. The test-only capture code ran in a separate checkout. The baseline matched the old reference. Four independent captures of the updated output agreed.

Of 136 screen comparisons, 90 matched exactly. Four titles changed visibly. Across the other 42 captures only 92 pixels differed, by one unit at most per 8-bit channel. Twenty-two had one such pixel, ten had two, four had four, two had five and four had six. Inputs, helpers and costs were identical. The test still checks exact hashes. No tolerance was added. No change to the classic reference.

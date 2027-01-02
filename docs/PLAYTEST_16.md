# Playtest 16 · Build 33 candidate for owner review

2 January 2027 · Private Windows build 2701020326 · [Tested code](https://github.com/BAZZM/Ashgrave-web/commit/d2a32bc0ae95a6133139bc098677666004d0167a) · [Checks, retries and remaining risks](evidence/16/checks.md)

## What carried over from Claude Code

Playtest 14 handover `31d92076fdf346ef1b1d0e5cfbe283b03d8877da` is an ancestor of Fable's tested 15 `cf087fc6e1db1906cd9225289a076f98bc655f1d`. Its [published return](https://github.com/BAZZM/Ashgrave-web/blob/809fe557a14ec8d826ecc185562169552e476346/docs/PASSBACK_ASTRA_15.md) added the decision record, the return note and two comparisons. These four files are included here. No game or tool path was deleted between the 14 handover and 15. The keeper, trade, raid recovery and four-relic ending work survived. Fable extended ending selection to the Usurper and the flood, added a return from an interrupted ending and improved sealed realm recovery. This audit covers the shared history. It cannot establish the contents of unpublished experiments.

15 also includes the permanent level 2 north-road Thrall, the approved balance and road changes, improved enemies and names, and the ending card. See [Fable's full list](PASSBACK_ASTRA_15.md). 16 starts at 15's tested game commit. There are no new reference pictures, threshold increases, balance changes, save migrations or control changes in 16. The masked modular Heir and default 10× XP remain.

## Changes in 16

- **Fighting on a slow connection** · Foes have a moving dark silhouette while their outfit arrives. The weapon, attack wind-up and hit flash keep working on the same rig. The full outfit replaces the temporary cloth automatically.
- **Quest guidance** · Conversations and the current objective take priority over routine gains. A newer objective replaces the stale one. Consecutive level messages are grouped and intervening milestones survive. Only the current bonus is announced.
- **Loot** · Drops move to the approach side when a wall blocks the route. The campaign bot collected the Precentor rewards but got stuck trying to reach the exact drop position. Check the throne area by hand.
- **Safe graphics** · Distant hidden scenery is compressed losslessly. Lantern entry shares the HUD canvas and the travel fade is allocated only for the trip on Safe. Full keeps its existing transition. Simulated phone video memory was 18.6/20 MB in the Quarry and 16.1/17 MB at the Tower. Saltcote used 58.0/64 MB of allocated memory. Peak phone WebAssembly memory was still close at 115/116 MB.
- **Private play** · The trade panel distinguishes one open offer from several. The Windows test driver also exercises sealed swaps and interrupted raids. Keep shared play to isolated tests with trusted people.

## Campaign result

A fresh 10× automated run completed all three acts in 48:39, watched the ending through its end card and returned to Old Hobb. It finished at level 49 after further play. The run logged 11 navigation snags. 98 of 378 captions waited more than 20 seconds. The opening and late-game pacing still need a human playthrough.

## Slow-load comparison

Same Safe scene and deliberate outfit delay, different instants in the swing. The last view shows the loaded outfit.

| 15 · opponent missing | 16 · attack visible |
| --- | --- |
| ![15 duel during delay](evidence/16/duel15.png) | ![16 duel during delay](evidence/16/duel16.png) |

![16 after dressing](evidence/16/worn16.png)

## Five-minute comparison

1. Open the **BONSAI 44 - Astra Playtest 16-Candidate** Desktop shortcut. For a separate copy, extract the entire **BONSAI 44 - Astra Playtest 16-Candidate.zip** to a fresh writable folder and run **BonsaiBadmen44/Playtest.cmd**. This starts offline with a profile inside the extracted folder.
2. Speak to Elder Maren and follow the next objective to the smith. Check whether the instruction is clear while rewards appear.
3. Walk north and fight the Field Thrall. Check that you can see when the weapon will land, then try picking up the drops. The placeholder may be too brief to see on Windows.
4. Open and leave the Lantern House twice. Check that the HUD returns. Quit and reopen the same shortcut to confirm your progress.
5. To compare or roll back, close 16 and launch the separate Playtest 15 shortcut. Each folder has its own progress. Keep both folders and avoid copying profiles between them.

### Local archive identity

- 16 ZIP SHA-256 `21d7daa46d7da5569eeb7ef92d24d5e23fa536217b0d7b49548a6ba94ae3dfea`
- 16 PCK SHA-256 `7d3c96a43d18fe4d880dce340fb2c65342c441a4003a3899471072f3603cbac6`
- 15 Windows rollback ZIP SHA-256 `40dda35f6277803d83d01fee51387fcb3b1b537425acdd5d0a8f03ab6453aba1`. It was rebuilt locally. Its PCK matches the Fable return exactly.

## Release decision

The next decision belongs to the owner. No public hosting or release was performed. The legacy open War path can duplicate goods after abrupt host death. Do not use it for a shared economy. Physical phone checks, real-network sessions and human pacing feedback remain outstanding. The credits need names, the flood still borrows the pyre picture, and proposed late-game balance changes await a decision. See the checks for test coverage and known failures.

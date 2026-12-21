# Masked heir

Extract the Windows playtest ZIP into a new writable folder and start
`Playtest.cmd`. The launcher selects the current modular cast and keeps a
separate profile beside the game. Opening the executable directly uses
your normal profile. Keep older playtest folders to retain their progress.

## What to inspect

1. Enter the land and press **I**. Click or tap the character on the left
   to switch between the full outfit and the portrait. Drag horizontally
   in either view. Close the bag and check that the land camera returns.
2. Inspect the mask in profile and from the front. The cool iris contrasts
   with the eye driven by the existing combat-level colour ladder. The
   oxblood scarf tucks under the pauldron. Look at the crest on the back
   of the cloak as the character runs and turns.
3. Equip the Watcher's Helm. Its open brow leaves the eyes visible. The
   separate closed sallet remains available for other outfits.
4. Compare Worn Plate and Warden's Plate at the smith. Try the same
   inspection on Safe, which uses the existing simplified cloth behaviour.

## Rebuilding

Run `python tools/tailor_modular.py` with NumPy installed to regenerate the
five GLBs from the existing modular pieces. Run
`python tools/tailor_modular.py --check` to compare without writing.
The game consumes the checked-in GLBs directly. The new entries use the
source slots and region masks in `models/mod_manifest.json`. The default
hair, face, scarf, cloak and Watcher's Helm selection live in
`models/mod_wear.json`.

The mask and visor follow the head joint. The cloak embroidery uses the
underlying triangles' interpolated skin weights and six morph targets.
The inventory view reuses the equipped rig and camera. No extra viewport,
animation skeleton, inventory ID, save field or network message is required.
The source models and their credits are retained.

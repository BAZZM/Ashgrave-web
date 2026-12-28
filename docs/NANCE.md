# Nance Ord's map

The land's map was drawn by **Nance Ord**, who has never left the snug of the Black Bull in Howarth. She worked from memory,
mostly other people's. Where she was not sure she drew something anyway, and sent a lad round with white posts to mark the
spot. Her name is a joke on the Ordnance Survey, and the posts are its white hilltop pillars.

What the player does:

1. Opens the map and finds silly drawings on it: a dragon asleep in the Delf, soup in Mirefen, three puddings by Hawton. A tap
   on one shows her note. Each has a white post out in the land, marked on both maps.
2. Reads the post. It says what her map says and asks what is really there. There are three answers: the truth, and two worse
   ones. Whichever is written goes on the map for good (a truth strikes her drawing out in red; a lie leaves it standing), and
   she writes back on the same slip. The first answer pays 40 garlic and a little Agility; it can be changed later, unpaid.
3. With all fifteen answered an X appears behind the Black Bull, the one place she ever walked to. A tin is buried there: 1500
   garlic and a letter. The map's banner then says how the hero did by her: put right, argued over, or made a great deal worse.

Neil the Seal, once the hero has met him, is drawn as "A lump, reportedly", up to 26 m from where he really lies.

Where things are: posts, the save and the 3D in `survey.gd`; the words and the drawings' places in `map_notes.gd` `NOTES`; the
pictures in `tools/draw_map.js`. To add a post: a row in `POSTS` (find ground for it with `--autoplay=gather --map-test
--survey-spots`), a row in `NOTES`, a drawing in `CELLS` in both files (the sheet has 25 squares, all taken: make it 6 wide).

The save is `Run.data.survey`, post id to answer number; the tin is the flag `nance_hoard`. An older save has neither.
All names, jokes and numbers here are Claude's and wait on the owner.

# Audio contract (lanes A music, B effects and ambience, C game wiring)

Everything here is made by us, so it is owned outright: music is composed in code and rendered with
the MIT-licensed MuseScore_General / FluidR3 soundfonts (Debian packages `musescore-general-soundfont`,
`fluid-soundfont-gm`, credit lines in CREDITS.md); effects and ambience are synthesised in numpy or
rendered from those soundfonts. No downloaded recordings. Nothing may quote an existing piece of music
(no Herrmann "Twisted Nerve", no "Battle Without Honor or Humanity", no "Ironside" siren, no Morricone).

The asset sites are blocked from this machine and nobody can listen here: check every file by analysis
(peak, loudness, clipping, DC, spectrum, loop seam) and say plainly that it is unheard.

## Files

Music and ambience beds are NOT in the Godot pack. They sit at the site root and the browser streams
them in an HTML `<audio>` element (lane C), so they cost no wasm memory and no start-up download.
Each exists twice: `<name>.ogg` (Vorbis) and `<name>.m4a` (AAC-LC, for Safari).

| Path (repo root) | Owner | What |
|---|---|---|
| `audio/music/title.*` | A | main theme, 60-80 s, loops |
| `audio/music/explore.*` | A | overworld, 90-120 s, calm, loops |
| `audio/music/fight.*` | A | any duel, 60-80 s, driving, loops |
| `audio/music/boss.*` | A | guardian / boss duels, 60-80 s, loops |
| `audio/music/jamsheed.*` | A | Jamsheed the RPG Slayer, rare roaming leap boss, 60-80 s, loops |
| `audio/music/victory.*`, `defeat.*`, `boss_intro.*` | A | stingers, 2-5 s, no loop |
| `audio/music/manifest.json` | A | `{name: {seconds, loop, bpm, key, mood}}` |
| `audio/amb/{village,meadow,forest,marsh,quarry,ruins,ashlands,tower}.*` | B | ambience beds, 20-40 s, seamless loops, mono |
| `audio/amb/manifest.json` | B | `{name: {seconds, loop:true, what}}` |

Short effects ARE in the pack, at `game/audio/sfx/<name>.ogg` (mono Vorbis, 44.1 kHz), loaded with
`AudioStreamOggVorbis.load_from_file`. Optional variants `<name>_2.ogg`, `<name>_3.ogg`... are picked at
random. Total for all of them: at most 300 KB (the pack has about 0.4 MB of room once the old nine go).

- Combat, same names and about the same lengths as today: `whoosh` 0.28 s, `clang` 0.70, `hit` 0.25,
  `block` 0.30, `hurt` 0.40, `break` 0.90, `finish` 1.60, `tell` 0.18.
- Movement: `step_dirt`, `step_grass`, `step_stone`, `step_wood` (3-4 variants each), `jump`, `land`,
  `land_heavy`, `dash`.
- UI and world: `ui_click`, `ui_open`, `ui_close`, `coin`, `pickup`, `craft`, `quest`, `level_up`, `door`.
- Spells and bosses: `spell_fire`, `spell_frost`, `spell_ward`, `spell_hush`, `bell`, `bow_draw`, `bow_loose`, `leap` (Jamsheed's
  rising jump), `slam` (his landing).

## Levels

Music: about -18 LUFS integrated, true peak below -1 dBFS. Ambience: about -26 LUFS. Effects: peak
-1 dBFS, 5 ms fade in/out on cuts, no DC. Loops must be seamless (wrap the reverb tail onto the start).

## Added 29 Dec 2026

- `audio/music/{town,east,sea,hall,raid}.*`: which place plays which is `TRACKS` in `game/scripts/music.gd`; `raid` is
  `Music.battle(true)`. A new land wants a row there and a bed of its own.
- `audio/amb/`: a bed for each of the eight far lands, and `sea`, `hall`, `night` (after dark, for the places in `DARK`). Towns and
  the sea have no biome: `Music.place` finds them by where the hero stands.
- `audio/fx/<name>.ogg` (`tools/audio/more_sfx.py`): effects in no pack, since the core pack is full. The page fetches one when it is
  first wanted, the desktop pack holds them. A new one is a recipe there and a row in `Sfx.MORE` with the older sound that stands in for
  it until it is there (always, in a test run without `--music`). `Sfx.want([...])` fetches ahead.
- `Sfx.FAMILY` gives a weapon family its own swing and parry; a new family wants a row.
- Everything under `audio/` may weigh 7.0 MB in each format (`tools/check.js` `BUDGET.audio`); it stands at 6.8 ogg and 6.5 m4a.
- Does it really play on desktop? Run the Linux build with `--headless -s <script> -- --music` and read
  `AudioServer.get_bus_peak_volume_left_db` of the buses Music and Sfx while going through the places.

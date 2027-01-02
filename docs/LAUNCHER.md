# The test launcher

2 January 2027. The owner asked for "a proper loader that way we dont have to download dev and main builds over and over
and decide for test / dev builds what we're testing". One Windows program, downloaded once: pick Live, Dev or a numbered
Playtest, get only what is new of it, play it on a save of its own, mark its test card, paste the report into the chat.

Nothing of it is in the game and nothing under `game/` changes for it. A version in the launcher is the exact `.pck` that
was built and checked, compared by SHA-256.

## How it works

- **The program** (`tools/launcher.py`, project in `tools/launcher/project/`) is the stock Godot template the desktop
  game already ships with, plus a 0.3 MB pack. It starts a version as `BonsaiLauncher.exe --main-pack <version>.pck`, so
  the engine is downloaded once. Its icon is Godot's: patching the .exe made it fail on Windows (`docs/DESKTOP.md`).
- **The library** (`tools/launcher_publish.py`) is a folder of plain files: `index.json`, a list of pieces for each pack,
  and the pieces. Packs are cut where their files begin and a shared piece is stored once. Measured with Build 32, Dev
  and Playtests 15 and 17: 63 MB for the first, 9 to 16 MB for a jump between far builds, 3.6 MB from Playtest 15 to 17,
  77 MB for all four together. The largest piece is 4 MB, far from GitHub's 100 MB a file.
- **Where it looks**: a folder named `library` beside the program, and the address in `launcher.py` `LIBRARY_URL`.
  Installed versions play with no network.
- **Saves**: each version has a whole profile under `%APPDATA%\BonsaiLauncher\saves\<id>`; the game is started with
  `APPDATA` set to it, as the playtest zips' `Playtest.cmd` does. The usual save is only ever read, and only when "my usual
  save" is pressed to copy it. START AGAIN renames a save and deletes nothing.
- **Going back**: an older version stays in the list with its own save. A published id never changes its pack.
- **Offline or online**: a version whose row has `--offline` starts alone, with a switch beside PLAY. `--no-update` is
  always given, so a version stays the one that was picked.
- **Test cards** (`tools/launcher/cards/*.json`): summary, what changed, up to twelve things to try, what to ignore. The
  report holds the marks and notes, the build, code and pack, time played, the graphics card and the game's error lines
  with the user's folder name taken out. Nothing is sent: it is copied and saved for the tester to paste.

## F8: a note from inside the game

`tools/desktop/desk_note.gd` is an autoload that `tools/desktop.py` puts in the desktop pack only (nothing under `game/`
or in the web packs changes for it, so the phone's memory and the download limits are untouched). Desktop builds made from
now on have it; Playtest 17 and older do not.

- **F8** stops the scene, takes a picture of the screen and asks for a line. Enter keeps it, Esc drops it. Kept in the
  version's `notes` folder: the words, place, region, floor, level, open quests, frame rate and error lines, and the
  picture as a JPEG at most 1600 wide. The newest 40 are kept.
- **A run that did not close the usual way** (a crash, a freeze that was ended, the power) is noted at the next start, with
  the last place (written every 10 s) and the error lines of that run's log.
- Nothing is sent. The launcher's report lists the notes and names their pictures; "pictures (F8)" opens the folder.

## Adding a version

After the build is made and checked (`docs/REVIEW_TOOLS.md`), write its card and:

```bash
python3 tools/launcher_publish.py LIBRARY --channel playtest --id playtest-18 --title "Playtest 18" --commit <sha> \
    --args "--offline --figures=mod" --card tools/launcher/cards/playtest-18.json --check <the desktop zip or .pck>
```

`--channel live` and `dev` name themselves by build number. `--drop ID` takes a version out with the pieces only it used.
Then put the folder where `LIBRARY_URL` points, pieces first and `index.json` last. Publishing anything needs the owner's yes.

## Checks

```bash
python3 tools/launcher.py --linux          # dist/BonsaiLauncher-*.zip; --with=LIBRARY puts a library inside
python3 tools/launcher_test.py <extracted folder> LIBRARY    # about 25 s, Linux or Windows, no window or sound
```

Not covered: the private realm host (`RealmHost.cmd`) still comes only with the playtest zips. A game still open when the
launcher is closed is not watched, so its session is missing from the report.

# Desktop build and self-updater: audit (dev @ e72ec60, Build 29)

Read-only review. Nothing was built or run; every finding is from reading the code path. "Confirmed" means the path
was read end to end; behaviour on a real Windows machine was not observed.
Live state checked through the GitHub REST API: release `desktop-v2` (tag at 5e8af38) is the repository's latest and
carries `desktop.json` (328 bytes), `BonsaiBadmen44.pck.zip`, both zips and the installer. `desktop-v1` has no files.
The desk*.gd scripts at `desktop-v2` are identical to HEAD (only `tools/desktop.py` changed since, for `--single`).

No Critical finding. The updater's file handling is careful: nothing in it can brick an install.

## High

None.

## Medium

### M1. One early exit of the new pack marks that build bad for ever, and the game then says "newest build"
- `game/scripts/desk_update.gd:146-151` (boot), `:255` (_on_manifest).
- The launching run marks a downloaded build bad the moment the child process is gone before its third frame. The
  cause need not be the pack: the player closes the new window while it is still loading, Windows logs off, an
  antivirus holds or kills the first start of a process running a freshly written 49 MB file, a driver crash at start.
  The build goes into `state.json` `bad`, its file is deleted, and line 255 answers "This is the newest build" to every
  later check (CHECK FOR UPDATES included). That tester stays on the old pack until a release with a higher number,
  with nothing on screen saying so. Second effect in the same case: the player closed the game, and the waiting first
  process carries on as the game, so a window comes back.
- Confidence: confirmed by reading. How often it happens on real machines is unknown.
- Fix (SAFE): count an early exit as one try against `MAX_TRIES` (as a hang already is) and mark bad only on the
  second; keep the file until then. Separately give a bad build its own note ("Build N would not start here") rather
  than "newest build". Only new packs carry the change in `_on_manifest`; the boot() change reaches testers only
  through a new installer, since boot() always runs from the pack beside the .exe.

### M2. A new pack that knows a setting flag the installed pack does not will be marked bad and open two games
- `game/scripts/desk.gd:57-60, 122-146` (`_flags_boot`) against `desk_update.gd:134-151`.
- boot() runs in the pack beside the .exe (today: desktop-v2's code, for good). The child it starts runs the new
  pack's `desk.gd`, which calls `_flags_boot()` first. If the new pack has a row in `FLAGS`/`SETTINGS` (or a new value
  of an old row) that the installed pack does not know, and the tester picks it: on the next launch the old code sees
  no flag and adds no `--desk-flags`; the child sees one, starts a third process and quits before any frame. The
  parent reads that as "did not start": build marked bad for ever (M1), the parent plays on as the old game, and the
  third process may be running too.
- Not live today: v2 and HEAD have the same FLAGS. It fires the first time a "*" row or value is added.
- Confidence: confirmed by reading. Whether the third process runs the new or the base pack depends on whether
  `OS.get_cmdline_args()` returns `--main-pack` in a release template, which I could not check here.
- Fix (SAFE, in `desk.gd`): `_flags_boot()` returns false when `Update.on_main_pack() > 0`, so a pack started by
  boot() never leaves before its first frame. Cost: a flag only the new pack knows does not apply on installs with an
  older base. NEEDS-DECISION if that matters: the child can write `boot.tries = 0` to the state file before it starts
  again, and pass its own `--main-pack` path.

### M3. Nothing but the GitHub account stands between a release and code on every tester's machine
- `desk_update.gd:22, 245-285, 315`; `.github/workflows/desktop.yml:9-12, 32-42`.
- The manifest and the pack come from the same place (`releases/latest/download/`), and the SHA-256 that guards the
  pack is in that manifest. It protects against a broken download, not against a wrong publisher. A pack is GDScript,
  which can run programs (`OS.create_process` is already used). Anyone who can push a tag `desktop-v*` or publish a
  release marked latest (any account or token with write access, any session holding one) updates every installed game
  at its next launch, and on the title it restarts into the new pack with no question asked.
- Confidence: confirmed by reading. TLS is the engine's default (certificates checked); no option turns it off.
- Fix (NEEDS-DECISION): (a) cheap: a tag ruleset on `desktop-v*` so only the owner can create them, and a GitHub
  environment with required approval on the release step; (b) full: sign `desktop.json` with a key kept off GitHub and
  check it in the game with `Crypto.verify` against a public key in the pack.

### M4. The download finishing during a pre-duel cutscene restarts the game under the player
- `desk_update.gd:353-355`; `game/scripts/duel.gd:109, 396-406`.
- "Still on the title" is tested as `current_scene.started == false`. A duel scene also has `started`, false while its
  opening cutscene plays (`Cutscene.before_duel`). A first launch downloads 25 MB in the background; a player who goes
  from the title to a first duel inside that time has the game close and reopen mid-cutscene.
- Confidence: confirmed by reading the condition; what progress is lost depends on the save points (not traced).
- Fix (SAFE): add `and not Run.is_duel(scene)` (or test for the title explicitly); the RESTART NOW / LATER banner
  already covers every other case.

### M5. A pad unplugged with a stick or button held leaves the hero walking or a key held down
- `game/scripts/desk_pad.gd:156-157` (early return), `:53-54` (`_on_pad` only prints), `:79-90`, `:203-211`.
- With no pad connected `_process` returns before `_walk(world, ZERO)` and before any release. `world.stick` keeps the
  last stick value and the keys in `_held` (sent with `Input.parse_input_event`, read by `WorldHud.move_keys` through
  `Input.is_key_pressed`) stay down: the hero keeps walking, or block / dodge stays held, until that key is pressed
  and released on the keyboard. Wireless pads going to sleep do exactly this.
- Confidence: confirmed by reading.
- Fix (SAFE): in the early return (or in `_on_pad` on disconnect) call `_release_all()`, and when `_walking`, write
  `Vector2.ZERO` to the world's stick and clear `_walking`, `_trig`, `_flick_*`.

## Low

### L1. Sticks are read from the first device listed, whatever it is
- `desk_pad.gd:161`. Buttons are accepted from any device (`_input`), sticks only from `get_connected_joypads()[0]`.
  Windows and Linux list some keyboards, tablets, pedals and wheels as joypads; when one sits before the real pad the
  sticks do nothing, and a device that rests off-centre walks the hero and turns the camera by itself.
- Confidence: code confirmed; needs such hardware. Fix (SAFE): remember the device of the last pad button event and
  read that one; skip devices where `Input.is_joy_known(id)` is false.

### L2. `desktop.json` can go up before the pack it names
- `desktop.yml:37-39`. One `gh release upload` sends all files together, the 328-byte manifest among 25-59 MB files,
  and `--clobber` deletes before it uploads. In that window a launching game shows "The update could not be
  downloaded" (or "did not arrive whole") for six seconds and tries again next launch. Harmless, but visible on
  release day. Also, when the owner publishes the release first, "latest" has no manifest until the run ends (silent).
- Confidence: confirmed (fail-safe path read). Fix (SAFE): upload everything else first, `desktop.json` in a second
  command.

### L3. The engine template is fetched without a pinned hash and cached under a fixed key
- `tools/desktop.py:54-56, 405-464`; `desktop.yml:18-21`. The .exe every tester runs is read from the Godot release
  over HTTPS and checked only against the zip's own CRC; a cached copy is never checked again.
- Fix (SAFE): pin the SHA-256 of the two template files in `desktop.py` and assert it after download and on every
  cache hit.

### L4. Workflow hardening
- `desktop.yml:11-12`: `contents: write` covers the whole job, build steps and actions included; only the last step
  needs it. Fix (SAFE): `contents: read` on a build job, a second job with `contents: write` for the release.
- `:17, 18, 25`: actions pinned by tag (`@v4`), not by commit. All three are GitHub's own.
- `:23`: `apt-get install` with no `apt-get update` before it; fails now and then on a stale runner image, which
  leaves a published release without files. Fix (SAFE): add the update.
- No untrusted input reaches a shell: triggers are a tag push and a manual run (both need write access), the tag name
  is used only as the quoted environment variable `$GITHUB_REF_NAME`.

### L5. Build numbers follow commit time, so an older commit can never be released as an update
- `tools/desktop.py:127-136`. A release cut from a commit older than the last released one gets a lower number and
  nobody takes it, silently. Rolling back a bad-but-starting release needs a new commit (a revert works); the
  workflow has no way to pass `--build=N`.
- Fix (NEEDS-DECISION): a `build` input on the manual run, or write the rule into docs/DESKTOP.md.

### L6. A second running copy can delete what the first is using
- `desk_update.gd:154-159`. boot() deletes every `game_*` file not named by the state, including another running
  copy's `.part` download (that download then fails its check: safe) and, after two updates in one long session, the
  pack an older running copy is playing from. Two installs of different ages on one account also undo each other's
  downloads. Rare. Fix (SAFE): skip `.part` files younger than a few minutes; leave the rest.

### L7. Smaller points
- `desk_update.gd:278`: the pack download has no timeout; a stalled connection leaves the banner up until SKIP.
- `:251-253, 117, 267`: a manifest or state file that is valid JSON with wrong types (`"build": {}`), or a state entry
  with no `build`, raises a script error; in `_on_manifest` that leaves `state` at "checking" and the CHECK button dead
  for the session. Needs a malformed file from the trusted host or a hand edit. Fix (SAFE): type-check before `int()`.
- `:321`: a zip is recognised by the URL's extension only; a `pck_url` with a query string would be saved as a pack,
  fail to start and be marked bad. Operator error only.
- `desk.gd:183-185`: with a corrupt `settings.json` the defaults (High) are applied and written into the save's
  quality, so a tester who had chosen Safe loses it.
- `desk_pad.gd:112-113` with `desk_ui.gd:165`: the hint says Select closes the settings; with them open the pad's
  Select is not turned into F10. B closes them.
- `desk_ui.gd:176-179`: F10 freezes the scene in a two-player duel as well, while the opponent plays on (not traced
  into `duel_pvp.gd`; speculative).
- Shipped in the desktop pack: every `*_bot.gd`, `desk_test.gd`, all of `models/` (37 MB), and the test arguments
  (`--equip=`, `--skills=`, `--autoplay=` in `overworld.gd`), plus a DEBUG row in the settings. Desktop players share
  the web players' world, so this is a cheating route as easy as editing the web save. NEEDS-DECISION.
- `--single` (.exe with the pack inside) was checked on Linux only (commit e5feecd) and the workflow does not build
  it, so no release carries it.
- If a later pack changes `application/config/name`, `user://` moves: the child cannot reach the state file, saves
  and settings appear lost, and the build is marked bad after two launches. Keep the name, or set a custom user dir
  first.

## Checked and found sound

- Updater integrity: size and SHA-256 of the download are checked before use (`:315`), the pack inside the zip again
  (`:338`); HTTP status other than 200, an HTML page, a cut download, a wrong hash, a missing asset, no network and a
  non-JSON manifest all end in "play what you have" with the part file removed.
- Nothing from the manifest reaches a file path or a command line: the file name is `game_<int>.pck`; state entries
  must pass `is_valid_filename()` and a size match (`:58-65`). No path traversal, nothing executed but the game's own
  .exe.
- No GitHub API call (the `releases/latest/download/` redirect), so no rate limit; up to 8 redirects followed.
- The pack beside the .exe (or inside the one-file .exe) is never written: a read-only install folder is fine, and
  deleting `user://update/` restores the game as installed. `--main-pack` takes priority over an embedded pack.
- Rollback: the previous downloaded pack is kept and tried when the newest is bad; then the installed pack.
- No update loop: the child carries `--on-update=N`, boot() does nothing in it, and `running()` takes the higher of
  the pack's number and N. A corrupt or truncated `state.json` reads as empty and heals (files re-fetched).
- A release for another engine version shows a message and downloads nothing. Tag names (`v10` against `v9`) are never
  compared; drafts and pre-releases are never "latest".
- Web: `game/project.godot` has no `Desk` autoload (Online, Perf, Music only); `desktop_project()` changes the copy in
  the desktop pack alone. Only `desk.gd` loads the other desk scripts; `world_hud.gd:287` and `music.gd:112-123` guard
  with `OS.has_feature("web")`. No `class_name` in any desk script. They are in the web pack as text and never loaded.
- `desk_test.gd` loads only with `--padtest` / `--skiptest`. Online and Music do nothing at start that the short-lived
  first process would leak (no connection, no playback in `_ready`).
- Settings: `user://settings.json`; a missing, empty or malformed file gives defaults; every value is checked against
  its allowed list (`set_value`). Escape, B and F10 always close the screen; `close()` survives a scene that has gone.
- Installer: per user, no elevation, removes only the files it installed and a folder only when empty; saves are left.
- No secrets in `game/`, `tools/desktop/` or the workflow (only the run's own `github.token`).

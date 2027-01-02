"""Build a private Windows playtest, boot disposable profiles and stage verified files.

Run from a reviewed clean checkout. Never opens a launcher. See docs/REVIEW_TOOLS.md.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import sys
import tempfile
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
GAME = "BonsaiBadmen44"
HIDDEN = getattr(sp, "CREATE_NO_WINDOW", 0)


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def run(cmd, *, cwd=ROOT, timeout=60, env=None):
    return sp.run(cmd, cwd=cwd, env=env, creationflags=HIDDEN, timeout=timeout,
                  check=True, stdin=sp.DEVNULL, stdout=sp.PIPE, stderr=sp.STDOUT,
                  encoding="utf8", errors="replace").stdout.strip()


def unpack(archive, directory, expected_pck, expected_exe, launcher):
    """Only accept a local desktop.py playtest, preserving the original ZIP."""
    required = {GAME + ".exe", GAME + ".pck", "Playtest.cmd", "README.txt"}
    allowed = required | {"Online.cmd", "RealmHost.cmd", "realm_keeper.py",
                          "CREDITS.md", "THIRD_PARTY_NOTICES.md", "LICENSE"}
    with ZipFile(archive) as z:
        names = z.namelist()
        if (len(set(names)) != len(names) or not set(names) <= {GAME + "/" + n for n in allowed}
                or not {GAME + "/" + n for n in required} <= set(names)):
            raise ValueError("Unexpected, duplicate or missing ZIP entry")
        if z.read(GAME + "/Playtest.cmd") != launcher or b"--offline" not in launcher:
            raise ValueError("Wrong launcher")
        # Reading all entries to EOF checks their CRC. Never extract path components from a name.
        target = directory / GAME
        target.mkdir()
        for name in names:
            with z.open(name) as source, (target / name.split("/")[1]).open("xb") as out:
                shutil.copyfileobj(source, out)
    exe = target / (GAME + ".exe")
    if digest(exe) != expected_exe or digest(exe.with_suffix(".pck")) != expected_pck:
        raise ValueError("EXE or PCK identity mismatch")
    return exe


def boot(exe, fixture):
    with tempfile.TemporaryDirectory(prefix="ashgrave-boot-") as name:
        profile = Path(name)
        if fixture:
            save = profile / "Godot/app_userdata/BONSAI BADMEN 44/save.json"
            save.parent.mkdir(parents=True)
            shutil.copyfile(fixture, save)
        log = profile / "game.log"
        env = dict(os.environ, HOME=name, APPDATA=name, LOCALAPPDATA=name, XDG_DATA_HOME=name)
        run([str(exe), "--headless", "--audio-driver", "Dummy", "--log-file", str(log),
             "--fixed-fps", "60", "--quit-after", "360", "--", "--offline", "--figures=mod"],
            cwd=profile, env=env, timeout=180)
        lines = log.read_text(encoding="utf8").splitlines()
        errors = [s for s in lines if "ERROR:" in s]
        if errors or not any("Godot Engine" in s for s in lines):
            raise RuntimeError("Boot failed: " + str(errors[:2]))
        return {"fixture_sha256": digest(fixture) if fixture else None,
                "frames_requested": 360, "startup": "PASS",
                "warnings": sum("WARNING:" in s for s in lines)}


def shortcut(target, link):
    # Use environment values so a space or quote in a path cannot change the command.
    script = r"""
$ErrorActionPreference='Stop'
$w=New-Object -ComObject WScript.Shell
$s=$w.CreateShortcut($env:REVIEW_LINK)
$s.TargetPath=$env:REVIEW_TARGET
$s.WorkingDirectory=Split-Path -LiteralPath $env:REVIEW_TARGET
$s.IconLocation=Join-Path $s.WorkingDirectory 'BonsaiBadmen44.exe,0'
$s.Save()
if ($w.CreateShortcut($env:REVIEW_LINK).TargetPath -ne $env:REVIEW_TARGET) {throw 'Shortcut target'}
"""
    run(["powershell.exe", "-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden",
         "-Command", script], env=dict(os.environ, REVIEW_LINK=str(link), REVIEW_TARGET=str(target)))


def stage(folder, fixture, number=None, expected=None, links=None):
    if os.name != "nt":
        raise OSError("Windows required for the verified checkpoint")
    import desktop
    folder = folder.resolve()
    fixture = fixture.resolve(strict=True)
    if not fixture.is_file() or "app_userdata" in (p.lower() for p in fixture.parts):
        raise ValueError("Use a disposable JSON fixture outside real profiles")
    if not isinstance(json.loads(fixture.read_text(encoding="utf-8-sig")), dict):
        raise ValueError("Expected a save object")
    if folder.exists():
        raise FileExistsError(folder)
    if links:
        links = links.resolve(strict=True)
        zip_copy = links / (folder.name + ".zip")
        lnk = links / (folder.name + ".lnk")
        if zip_copy.exists() or lnk.exists():
            raise FileExistsError("Choose a new checkpoint name")
    if run(["git", "status", "--porcelain", "--untracked-files=normal"]):
        raise ValueError("Commit reviewed changes before recording build provenance")
    revision = run(["git", "rev-parse", "HEAD"])
    args = [sys.executable, "tools/desktop.py", "--playtest", "--update-url="]
    if number is not None:
        args.append("--build=" + str(number))
    run(args, timeout=900)
    manifest = json.loads((ROOT / "dist/desktop.json").read_text(encoding="utf8"))
    pck = manifest["pck_sha256"]
    if expected and pck != expected.lower():
        raise ValueError("Incoming game hash differs from rebuilt game")
    archive = ROOT / "dist" / (GAME + "-windows.zip")
    folder.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=folder.parent) as tmp:
        work = Path(tmp) / "verified"
        work.mkdir()
        private = work / archive.name
        shutil.copyfile(archive, private)
        exe_hash = digest(desktop.template("windows"))
        exe = unpack(private, work, pck, exe_hash, desktop.playtest_launcher())
        record = {"revision": revision, "build": manifest["build"], "engine": manifest["engine"],
                  "pck_sha256": pck, "exe_sha256": exe_hash, "zip_sha256": digest(private),
                  "windows": [boot(exe, f) for f in (None, fixture)]}
        if (revision != run(["git", "rev-parse", "HEAD"])
                or run(["git", "status", "--porcelain", "--untracked-files=normal"])):
            raise RuntimeError("Checkout changed while building")
        (work / "checkpoint.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf8")
        work.rename(folder)
    if links:
        with (folder / archive.name).open("rb") as source, zip_copy.open("xb") as dest:
            shutil.copyfileobj(source, dest)
        if digest(zip_copy) != record["zip_sha256"]:
            raise RuntimeError("Desktop copy did not verify")
        shortcut(folder / GAME / "Playtest.cmd", lnk)
    return record


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, help="new folder outside the checkout")
    parser.add_argument("--fixture", type=Path, required=True)
    parser.add_argument("--build", type=int)
    parser.add_argument("--expected-pck")
    parser.add_argument("--links", type=Path, help="optional destination for the ZIP and offline shortcut")
    args = parser.parse_args()
    try:
        print(json.dumps(stage(args.folder, args.fixture, args.build, args.expected_pck, args.links), indent=2))
    except sp.CalledProcessError as error:
        sys.exit("Command failed with exit %d\n%s" % (error.returncode, error.stdout[-900:]))

"""Private Ashgrave realm for local testing. Run beside the extracted Windows game.
Only the operator adds public player IDs to the roster. Keys and story saves stay private.
The child writes a staging file, then waits for a matching acknowledgement before replying.
"""
import argparse
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import sys
import threading
import time


def publish(src, dst):
    """The caller already synced the complete file, both names on one volume."""
    if os.name == "nt":
        import ctypes
        from ctypes import wintypes
        move = ctypes.WinDLL("kernel32", use_last_error=True).MoveFileExW
        move.argtypes = [wintypes.LPCWSTR, wintypes.LPCWSTR, wintypes.DWORD]
        move.restype = wintypes.BOOL
        if not move(str(src), str(dst), 1 | 8):  # replace existing, write through
            raise ctypes.WinError(ctypes.get_last_error())
    else:
        os.replace(src, dst)
        fd = os.open(dst.parent, os.O_RDONLY | os.O_DIRECTORY)
        try:
            os.fsync(fd)
        finally:
            os.close(fd)


def sync_file(path):
    with path.open("r+b") as f:
        os.fsync(f.fileno())


def stage(dst, data):
    tmp = dst.with_name(dst.name + ".tmp")
    with tmp.open("wb") as f:
        f.write(data)
        f.flush()
        os.fsync(f.fileno())
    publish(tmp, dst)


def commit(save, request, ack, serial):
    # The request may have just been opened by the game.
    try:
        if request.read_bytes().strip() != str(serial).encode():
            return False
    except (FileNotFoundError, PermissionError):
        return False  # still held open by the writer, or not started
    new = Path(str(save) + ".new")
    sync_file(new)
    if save.exists():
        old = Path(str(save) + ".old")
        tmp = Path(str(old) + ".tmp")
        shutil.copyfile(save, tmp)
        sync_file(tmp)
        publish(tmp, old)
    publish(new, save)
    request.unlink()
    stage(ack, str(serial).encode())
    return True


def accept_input(stop, roster):
    print("Only this PC can join. Open Playtest.cmd, then Clan > realm > Come in.")
    print("Type a friend's requested ID here, then have them retry. Type stop to close.")
    for line in sys.stdin:
        key = line.strip()
        if key == "stop":
            stop.set()
            return
        if not re.fullmatch("p[0-9a-f]{12}", key):
            print("Expected p followed by twelve lowercase hex digits.")
            continue
        entries = set(roster.read_text("ascii").splitlines()) if roster.exists() else set()
        entries.add(key)
        stage(roster, ("\n".join(sorted(entries)) + "\n").encode())
        print("Admitted", key, flush=True)


def run(exe, root, port=8044, interactive=True):
    root.mkdir(parents=True, exist_ok=True)
    # Do not let a second supervisor overwrite a realm, even on a different port.
    with (root / ".keeper.lock").open("a+b") as lock:
        lock.seek(0)
        try:
            if os.name == "nt":
                import msvcrt
                msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            print("The private realm is already running or the folder is locked.")
            return 1
        return supervise(exe, root, port, interactive)


def supervise(exe, root, port, interactive):
    save = root / "realm.json"
    nonce = secrets.token_hex(16)
    request = root / ("realm.json." + nonce + ".request")
    ack = root / ("realm.json." + nonce + ".ok")
    log = root / ("host-" + nonce + ".log")
    env = dict(os.environ, APPDATA=str(root), LOCALAPPDATA=str(root), HOME=str(root), XDG_DATA_HOME=str(root))
    flags = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0
    child = subprocess.Popen([str(exe), "--headless", "--audio-driver", "Dummy", "--log-file", str(log),
                              "-s", "res://scripts/war_host.gd", "--", "--offline", "--sealed",
                              "--port=" + str(port), "--keeper=" + nonce, "--save=" + str(save)],
                             cwd=root, env=env, creationflags=flags, stdout=subprocess.DEVNULL,
                             stderr=subprocess.STDOUT)
    stop = threading.Event()
    serial = 1
    try:
        if interactive:
            threading.Thread(target=accept_input, args=(stop, root / "realm.json.invited"), daemon=True).start()
        cursor = 0
        while child.poll() is None:
            if request.exists() and commit(save, request, ack, serial):
                serial += 1
            if log.exists() and log.stat().st_size > cursor:
                with log.open("rb") as f:
                    f.seek(cursor)
                    for line in f:
                        if line.startswith((b"HOST ready", b"HOST fail", b"HOST invite")):
                            print(line.decode("utf8", "replace").strip(), flush=True)
                    cursor = f.tell()
            if stop.is_set():
                # Ask for a final save and keep servicing its request.
                (root / ("realm.json." + nonce + ".stop")).touch()
                stop.clear()
            time.sleep(0.006)
        return child.returncode
    finally:
        if child.poll() is None:
            child.kill()
            child.wait()
        for path in (request, ack, root / ("realm.json." + nonce + ".stop")):
            path.unlink(missing_ok=True)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    here = Path(__file__).resolve().parent
    p.add_argument("--exe", type=Path, default=here / "BonsaiBadmen44.exe")
    p.add_argument("--home", type=Path, default=here / "PrivateRealm")
    p.add_argument("--port", type=int, default=8044)
    p.add_argument("--batch", action="store_true")
    args = p.parse_args()
    sys.exit(run(args.exe.resolve(strict=True), args.home.resolve(), args.port, not args.batch))

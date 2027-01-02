"""Run the real keeper commit protocol with 4 players and one observer. Windows, Node 22+."""
import hashlib
import json
import os
from pathlib import Path
import secrets
import socket
import subprocess
import sys
import tempfile
import time

sys.argv = ["test","--update-url="]
import build
import desktop
from realm_keeper import commit


def review(root):
    pack = root / "trial.pck"
    pack.write_bytes(build.pack_files(desktop.desktop_files()))
    exe = desktop.template("windows").resolve()
    save = root / "realm.json"
    ids = ["p"+hashlib.sha256(f"private-review-{n}".encode()).hexdigest()[:12] for n in range(5)]
    accounts = {p: dict(seq=0, issued=True, bag=dict(garlic=100), got={}) for p in ids}
    save.write_text(json.dumps(dict(v=2, realm="0011223344556677", folk={}, clans={}, ledger=accounts)), "utf8")
    (root / "realm.json.invited").write_text("\n".join(ids), "utf8")
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = str(sock.getsockname()[1])
    env = dict(os.environ, APPDATA=str(root), LOCALAPPDATA=str(root), HOME=str(root))
    opts = dict(cwd=root, env=env, creationflags=subprocess.CREATE_NO_WINDOW)
    for stage in ["deal","resume"]:
        nonce = secrets.token_hex(16)
        req = root / ("realm.json."+nonce+".request")
        ack = root / ("realm.json."+nonce+".ok")
        log = root / (stage+".log")
        server = subprocess.Popen([str(exe),"--headless","--audio-driver","Dummy","--main-pack",str(pack),
            "--log-file",str(log),"-s","res://scripts/war_host.gd","--","--offline","--sealed","--port="+port,
            "--keeper="+nonce,"--save="+str(save)], **opts, stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT)
        clients = None
        serial = 1
        try:
            deadline = time.monotonic()+45
            while time.monotonic()<deadline:
                if req.exists() and commit(save,req,ack,serial):
                    serial += 1
                output = log.read_text("utf8",errors="replace") if log.exists() else ""
                if "ERROR:" in output or server.poll() is not None:
                    raise RuntimeError(output[-900:])
                if clients is None and "HOST ready" in output:
                    clients = subprocess.Popen(["node",str(Path(__file__).with_suffix(".js").resolve()),port,stage],**opts)
                if clients and clients.poll() is not None:
                    assert clients.returncode == 0, output[-500:]
                    break
                time.sleep(.015)
            else:
                raise TimeoutError(output[-500:])
        finally:
            for p in (clients,server):
                if p and p.poll() is None:
                    p.kill()
                    p.wait(timeout=10)
        image = json.loads(save.read_text("utf8"))
        assert sum(r["bag"]["garlic"] for r in image["ledger"].values())+sum(image["lantern"]["holds"])==500
        assert image["lantern"]["phase"]==("playing" if stage=="deal" else "settled")
        print("PASS05 authenticated keeper", stage, "revision", image["lantern"]["revision"], "garlic", 500)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        review(Path(tmp))

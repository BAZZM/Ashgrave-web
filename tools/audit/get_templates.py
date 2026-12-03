#!/usr/bin/env python3
"""Fetch one Godot web export template (and optionally the Linux editor) without downloading the whole
export-templates archive (about 1 GB): the .tpz is a zip, so only its directory and the one member are read,
with HTTP range requests.

    python3 tools/audit/get_templates.py 4.5.2 /home/user/scratch-engines
    python3 tools/audit/get_templates.py 4.7.2 /home/user/scratch-engines --editor

Writes DIR/<version>/web_nothreads_release.zip and unpacks it in DIR/<version>/web/ (index.js, index.wasm,
index.audio.worklet.js, ...). --editor also fetches Godot_v<version>-stable_linux.x86_64 (whole file, about 60 MB).
Keep DIR outside the repository: engine binaries are never committed (lane rule).
"""
import io
import os
import ssl
import sys
import urllib.request
import zipfile
from pathlib import Path

BASE = "https://github.com/godotengine/godot/releases/download/%s-stable/%s"


def _ctx():
    ca = "/root/.ccr/ca-bundle.crt"
    return ssl.create_default_context(cafile=ca) if os.path.exists(ca) else ssl.create_default_context()


class HttpFile(io.RawIOBase):
    """A read-only, seekable file over HTTP range requests."""

    def __init__(self, url):
        self.ctx = _ctx()
        req = urllib.request.Request(url, method="HEAD")
        with urllib.request.urlopen(req, context=self.ctx) as r:
            self.url = r.geturl()  # the signed redirect target
            self.size = int(r.headers["Content-Length"])
        self.pos = 0

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, off, whence=0):
        self.pos = off if whence == 0 else self.pos + off if whence == 1 else self.size + off
        return self.pos

    def read(self, n=-1):
        if n is None or n < 0:
            n = self.size - self.pos
        if n == 0 or self.pos >= self.size:
            return b""
        end = min(self.size, self.pos + n) - 1
        req = urllib.request.Request(self.url, headers={"Range": "bytes=%d-%d" % (self.pos, end)})
        with urllib.request.urlopen(req, context=self.ctx) as r:
            data = r.read()
        self.pos += len(data)
        return data

    def readinto(self, b):
        d = self.read(len(b))
        b[: len(d)] = d
        return len(d)


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    ver, out = sys.argv[1], Path(sys.argv[2]) / sys.argv[1]
    out.mkdir(parents=True, exist_ok=True)
    tpl = out / "web_nothreads_release.zip"
    if not tpl.exists():
        f = HttpFile(BASE % (ver, "Godot_v%s-stable_export_templates.tpz" % ver))
        with zipfile.ZipFile(io.BufferedReader(f, buffer_size=1 << 20)) as z:
            names = [n for n in z.namelist() if n.endswith("/web_nothreads_release.zip")]
            print("archive %d bytes; member %s" % (f.size, names))
            tpl.write_bytes(z.read(names[0]))
            (out / "version.txt").write_bytes(z.read([n for n in z.namelist() if n.endswith("/version.txt")][0]))
    with zipfile.ZipFile(tpl) as z:
        z.extractall(out / "web")
    print("template:", tpl, tpl.stat().st_size, "bytes ->", sorted(os.listdir(out / "web")))
    if "--editor" in sys.argv:
        ed = out / ("Godot_v%s-stable_linux.x86_64" % ver)
        if not ed.exists():
            req = urllib.request.Request(BASE % (ver, "Godot_v%s-stable_linux.x86_64.zip" % ver))
            with urllib.request.urlopen(req, context=_ctx()) as r:
                data = r.read()
            with zipfile.ZipFile(io.BytesIO(data)) as z:
                z.extractall(out)
            ed.chmod(0o755)
        print("editor:", ed)
    return 0


if __name__ == "__main__":
    sys.exit(main())

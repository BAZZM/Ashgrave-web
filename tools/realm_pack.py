#!/usr/bin/env python3
"""One pack of the whole game with its test robots, for the checks that run a native Godot (tools/check/war.js, realm_trial.gd):
    python3 tools/realm_pack.py OUT.pck
The same files as the desktop build (tools/desktop.py) without its updater, so nothing is fetched."""
import sys
from pathlib import Path

import build
import desktop

if __name__ == "__main__":
    sys.argv = [sys.argv[0], sys.argv[1], "--update-url="]
    Path(sys.argv[1]).write_bytes(build.pack_files(desktop.desktop_files()))

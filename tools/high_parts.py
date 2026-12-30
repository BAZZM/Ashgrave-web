#!/usr/bin/env python3
"""Who lives at the top of the climbs, modelled for the desktop tier: tools/parts/oni/high_<who>_<piece>.glb (made in Blender by
high_pieces.py in docs/art-to-3d/modular/tools/oni on the art branch) into game/land/high.bin, which game/land/high_parts.gd reads.

  python3 tools/high_parts.py        # needs numpy (squeeze_parts.py); then tools/build.py
"""
from squeeze_parts import pack

if __name__ == "__main__":
    pack("high", 640)

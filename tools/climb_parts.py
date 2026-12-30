#!/usr/bin/env python3
"""What the six climbs are built of, modelled for the desktop tier: tools/parts/oni/climb_<piece>.glb (made in Blender by
climb_pieces.py in docs/art-to-3d/modular/tools/oni on the art branch) into game/land/climb.bin, which game/land/climb_parts.gd reads.

  python3 tools/climb_parts.py        # needs numpy (squeeze_parts.py); then tools/build.py
"""
from squeeze_parts import pack

if __name__ == "__main__":
    pack("climb", 400)

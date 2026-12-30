#!/usr/bin/env python3
"""The wayside oddities, modelled for the desktop tier: tools/parts/oni/way_<piece>.glb (made in Blender by
way_pieces.py in docs/art-to-3d/modular/tools/oni on the art branch) into game/land/way.bin, which game/land/way_parts.gd reads.

  python3 tools/way_parts.py        # needs numpy (squeeze_parts.py); then tools/build.py
"""
from squeeze_parts import pack

if __name__ == "__main__":
    pack("way", 400)

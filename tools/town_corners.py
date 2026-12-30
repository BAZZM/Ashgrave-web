"""Verify the one-surface town lighting assumption in the actual packed geometry."""
import json
from pathlib import Path


def check(source):
    table = json.loads(source.readline())
    start = source.tell()
    faces = 0
    for key, row in table.items():
        corners, count = row['v'], row['t'] * 3
        # Same high/low byte streams and next-corner deltas as Spots._corners.
        source.seek(start + row['at'] + corners * 12)
        indices = source.read(2 * count)
        if len(indices) != 2 * count:
            raise ValueError(f'{key}: incomplete index stream')
        used = {}
        cursor = highest = 0
        for material, triangles, *_ in row['col']:
            light = material == 'ember'
            for _ in range(triangles * 3):
                index = highest - (indices[cursor] | indices[count + cursor] << 8)
                if not 0 <= index < corners or used.setdefault(index, light) != light:
                    raise ValueError(f'{key}: invalid or shared pane corner {index}')
                highest += index == highest
                cursor += 1
        if cursor != count or highest != corners:
            raise ValueError(f'{key}: runs do not cover the geometry')
        faces += count // 3
    if not faces:
        raise ValueError('empty town table')
    print(f'{len(table)} pieces, {faces} triangles, no shared wall and pane corners')


if __name__ == '__main__':
    with (Path(__file__).resolve().parents[1] / 'game/land/town_parts.bin').open('rb') as src:
        check(src)

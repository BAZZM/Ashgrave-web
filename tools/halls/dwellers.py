"""Stands the dwellers of tools/halls/dwellers.json in their halls' floors in game/data/dungeons.json, a row a line after
the floor's last piece. Run after a hall's generator (the generators call it): it puts back what they do not write."""
import json
import re
P = 'game/data/dungeons.json'
cast = json.load(open('tools/halls/dwellers.json'))
ids = {r['id'] for h in cast.values() for f in h.values() for r in f}
lines = [l for l in open(P).read().split('\n') if not any(l.lstrip().startswith('{"id": "%s"' % i) for i in ids)]
txt = '\n'.join(lines)
# a row dropped from the end of a list leaves a comma behind it
txt = re.sub(r',(\n\s*\])', r'\1', txt)
d = json.loads(txt)
lines = txt.split('\n')
for hall, floors in cast.items():
    for n, rows in floors.items():
        last = d['halls'][hall]['floors'][int(n) - 1]['pieces'][-1]['id']
        at = next(i for i, l in enumerate(lines) if l.lstrip().startswith('{"id": "%s"' % last))
        pad = lines[at][:len(lines[at]) - len(lines[at].lstrip())]
        lines[at] = lines[at].rstrip().rstrip(',') + ','
        lines[at + 1:at + 1] = [pad + json.dumps(r, ensure_ascii=False) + (',' if k < len(rows) - 1 else '') for k, r in enumerate(rows)]
out = '\n'.join(lines)
json.loads(out)
open(P, 'w').write(out)

import runpy
runpy.run_path('tools/halls/guests.py')  # and the guests, whose rows a generator does not write either

"""Puts the uninvited guests of tools/halls/guests.json in their halls in game/data/dungeons.json: one line a hall, `guest`, after
its `return`. dwellers.py runs it, so a hall's generator puts it back. Edit guests.json, not the row."""
import json
P = 'game/data/dungeons.json'
cast = json.load(open('tools/halls/guests.json'))
lines = [l for l in open(P).read().split('\n') if not l.startswith('   "guest": ')]
halls = json.loads('\n'.join(lines))['halls']
seen = 0
out = []
hall = ''
for l in lines:
    if l.startswith('  "') and l.rstrip().endswith('{'):
        hall = l.split('"')[1]
    out.append(l)
    if l.startswith('   "return": ') and hall in cast:
        assert l.endswith(','), hall
        for n, room, *_ in cast[hall]['at']:
            assert any(r['id'] == room for r in halls[hall]['floors'][n - 1]['rooms']), (hall, n, room)
        out.append('   "guest": ' + json.dumps(cast[hall], ensure_ascii=False) + ',')
        seen += 1
assert seen == len(cast), 'a hall of guests.json has no `return`'
out = '\n'.join(out)
json.loads(out)
open(P, 'w').write(out)

"""Compare stable game records to a Git tree. No engine, save or pack needed."""
import argparse
import collections
import fnmatch
import json
from pathlib import Path
import re
import subprocess
import tarfile

ROOT = Path(__file__).resolve().parents[1]
BASE = '562fe05c94324737ba09e0dca7a9fe56106c5f21'
PATHS = ['game/data/*.json', 'game/land/*.json', 'game/scripts/*.gd',
         'game/land/*.gd', 'game/scenes/*.tscn']


def sources(ref):
    if ref is None:
        return {p.relative_to(ROOT).as_posix(): p.read_text(encoding='utf-8')
                for glob in PATHS for p in ROOT.glob(glob)}
    # Use the actual tree as the fixture. No second copy of the content to maintain.
    files = subprocess.check_output(['git', 'ls-tree', '-r', '--name-only', ref],
                                    cwd=ROOT, text=True).splitlines()
    wanted = [p for p in files if any(fnmatch.fnmatchcase(p, glob) for glob in PATHS)]
    proc = subprocess.Popen(['git', 'archive', ref, '--', *wanted], cwd=ROOT, stdout=subprocess.PIPE)
    with proc.stdout, tarfile.open(fileobj=proc.stdout, mode='r|') as archive:
        result = {e.name: archive.extractfile(e).read().decode() for e in archive if e.isfile()}
    if proc.wait():
        raise RuntimeError('git archive failed')
    return result


def inventory(files):
    rows, problems = {}, []

    def add(kind, key, record=True):
        name = f'{kind}/{key}'
        if name in rows:
            problems.append('duplicate ' + name)
        rows[name] = record

    for path, text in sorted(files.items()):
        stem = Path(path).stem
        if path.endswith('.json'):
            if stem in ('art', 'rig', 'mod_manifest'):
                continue  # visuals are pinned separately
            for group, values in json.loads(text).items():
                if group.startswith('$'):
                    continue
                kind = group if group in ('quests', 'npcs') else stem + '.' + group
                if isinstance(values, dict):
                    for key, value in values.items():
                        add(kind, key, value)
                elif group == 'recipes':
                    for recipe in values:
                        add(kind, recipe['name'], recipe)
                else:
                    add('table', kind, values)
        elif path.endswith('.tscn'):
            for node in re.findall(r'^\[(?:node|ext_resource) (.+)\]$', text, re.M):
                add('scene.' + stem, node)
        elif not stem.endswith('_bot'):
            for name in set(re.findall(r'\b(?:KEY|JOY_BUTTON|JOY_AXIS)_[A-Z0-9_]+', text)):
                add('input.' + stem, name)
            for name in set(re.findall(r'\bsettings(?:\.get\("|\.has\("|\["|\.)(\w+)', text)):
                if name not in ('get', 'has', 'erase'):
                    add('setting.' + stem, name)
            if stem in ('desk_pad', 'land', 'overworld_travel', 'run', 'war_rules',
                        'flock', 'crossing', 'dye_rush', 'paper_round', 'bouts',
                        'play_loose', 'play_drums', 'play_ropes', 'play_stones', 'feud'):
                for name, body in re.findall(r'^const (\w+) := (.*?)(?=\n\S|\Z)', text, re.M | re.S):
                    if name not in ('BUILD', 'PLACES') and 'preload(' not in body:
                        add('rule.' + stem, name, body.strip())
                add('script', stem, sorted(re.findall(r'^(?:static )?func (\w+)', text, re.M)))

    land = files['game/scripts/land.gd'].split('const PLACES := [', 1)[1].split('\n]', 1)[0]
    for key, record in re.findall(r'^\s*\{"id": "([^"]+)", (.*)', land, re.M):
        add('place', key, record.strip())
    run = files['game/scripts/run.gd'].split('func defaults()', 1)[1].split('\n}', 1)[0]
    for key in set(re.findall(r'"(\w+)":', run.split('\n\t}', 1)[0])):
        add('save', key)
    for key in rows['table/quests.main']:
        if 'quests/' + key not in rows:
            problems.append('missing main step ' + key)
    for key in json.loads(rows['rule.overworld_travel/DESTS'].splitlines()[0]):
        if 'place/' + key not in rows:
            problems.append('missing destination ' + key)
    for name, q in rows.items():
        if not name.startswith('quests/'):
            continue
        if 'npcs/' + q['giver'] not in rows:
            problems.append(name + ' missing giver ' + q['giver'])
        for number, step in enumerate(q['steps'], 1):
            refs = [('npcs', step.get('to')), ('dungeons.halls', step.get('hall'))]
            refs.extend(('crafting.materials', item) for item in step.get('mats', {}))
            for table, target in refs:
                if target and table + '/' + target not in rows:
                    problems.append(f'{name} step {number} missing {table}/{target}')
        for dep in re.findall(r'quest:(\w+)', json.dumps(q.get('requires', []))):
            if 'quests/' + dep not in rows:
                problems.append(name + ' missing prerequisite ' + dep)
    return rows, problems


def scenarios():
    # Generated cases (hall, play, quest sets...) count too. --list never launches a browser.
    text = subprocess.check_output(['node', 'tools/check.js', '--list'], cwd=ROOT, text=True)
    return [line.split()[0] for line in text.splitlines() if line.strip()]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--base', default=BASE)
    parser.add_argument('--quests-only', action='store_true', help='compare historical quest IDs only')
    parser.add_argument('--skip-list', action='store_true', help='no Node installed, omit scenario comparison')
    args = parser.parse_args()
    before, after = sources(args.base), sources(None)
    if args.quests_only:
        def ids(files):
            return {k: True for p, s in files.items() if '/quests_' in p
                    for k in json.loads(s)['quests']}
        old, new, errors = ids(before), ids(after), []
    else:
        old, _ = inventory(before)
        new, errors = inventory(after)
        if not args.skip_list:
            names = scenarios()
            if len(set(names)) != len(names):
                errors.append('duplicate scenario')
            for key in (ROOT / 'tools/scenarios-32.txt').read_text().splitlines():
                old['scenario/' + key] = True
            for key in names:
                new['scenario/' + key] = True
        counts = collections.Counter(k.split('/')[0] for k in new)
        print(' '.join(f'{k}={counts[k]}' for k in
                       ('quests', 'npcs', 'place', 'items.weapons', 'foes.wild', 'scenario')))
    print(f'{len(old)} records -> {len(new)}')
    changes = 0
    for key in sorted(old.keys() | new.keys()):
        if key not in old or key not in new or old[key] != new[key]:
            changes += 1
            print('+' if key not in old else '-' if key not in new else '~', key)
    for error in errors:
        print('!', error)
    print(f'{changes} differences, {len(errors)} link or duplicate errors')
    return int(bool(errors or changes))


if __name__ == '__main__':
    raise SystemExit(main())

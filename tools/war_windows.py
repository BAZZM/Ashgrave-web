"""Exercise a paired Windows desktop EXE and PCK on loopback using disposable profiles.
Usage: py -3 tools/war_windows.py path/to/BonsaiBadmen44.exe [clans raiders reconnect look scar]
Audio uses Dummy for all clients. The checks mirror tools/check/clans.js, look and scar tools/check/war.js. No public site, tunnel or browser client.
"""
import argparse
import os
from pathlib import Path
import re
import socket
import subprocess
import tempfile
import time

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('exe', type=Path)
parser.add_argument('scenarios', nargs='*')
args = parser.parse_args()
exe = args.exe.resolve(strict=True)
exe.with_suffix('.pck').resolve(strict=True)
if os.name != 'nt':
    parser.error('Use the Windows playtest ZIP')

def scenario(test, root):
    procs = {}
    logs = {}
    with socket.socket() as s:
        s.bind(('127.0.0.1', 0))
        port = s.getsockname()[1]

    def lines(label):
        p = logs.get(label)
        return p.read_text(encoding='utf-8', errors='replace') if p and p.is_file() else ''

    def start(label, flags, home_of=None):
        home = root / (home_of or label)
        home.mkdir(exist_ok=home_of is not None)
        logs[label] = log = home / (label + '.log')
        env = dict(os.environ, APPDATA=str(home), LOCALAPPDATA=str(home), HOME=str(home))
        opts = ['--headless', '--audio-driver', 'Dummy', '--log-file', str(log), '--max-fps', '75']
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        proc = subprocess.Popen([str(exe), *opts, *flags], cwd=home, env=env, startupinfo=startup,
                                creationflags=subprocess.CREATE_NO_WINDOW)
        procs[label] = proc
        return proc

    def host(label):
        opts = ['-s', 'res://scripts/war_host.gd', '--', '--offline',
                '--port='+str(port), '--save='+str(root / 'realm.json'), '--lag=60']
        if label == 'host':
            opts.append('--fresh')
        if test in ('clans', 'look'):
            opts.append('--code=AAAAA')
        elif test == 'raiders':
            opts.append('--raid-in=8')
        server = start(label, opts)
        for _ in range(100):
            if 'HOST ready' in lines(label):
                return server
            if server.poll() is not None:
                break
            time.sleep(.1)
        raise RuntimeError('Server not ready. '+lines(label)[-500:])

    try:
        server = host('host') if test != 'scar' else None
        roles = {'look': {'g': 3, 'h': 2, 'l': 14}, 'scar': {'s': 15}, 'clans': {'a': 11, 'b': 9, 'c': 14}, 'raiders': {'e': 9}, 'reconnect': {'f': 5}}[test]
        for role in roles:
            if role in 'ls':
                continue  # a story save, below
            flags = ['--', '--autoplay=gather', '--start=war', '--start-fresh', '--offline',
                     '--war-at=127.0.0.1:'+str(port), '--war-bot='+role]
            if test in ('clans', 'look'):
                flags.append('--war-code=AAAAA')
            start(role, flags)
            if role == 'g':
                for _ in range(900):
                    if 'WARO g code=' in lines('g') or procs['g'].poll() is not None:
                        break
                    time.sleep(.1)
        story = ['--', '--autoplay=gather', '--start=raid', '--offline', '--war-at=127.0.0.1:'+str(port)]
        if test == 'look':
            procs['g'].wait(90)
            start('l', story + ['--war-bot=l'], 'g')  # the same player: the key is in that profile
        elif test == 'scar':
            start('s', story + ['--war-bot=s'])
        end = time.monotonic() + 240
        while time.monotonic() < end and any(procs[r].poll() is None for r in roles):
            if test == 'look' and procs['l'].poll() is not None:
                procs['h'].kill()
                break
            if test in ('reconnect', 'look') and 'host2' not in procs and re.search('WARO [fl] kill', lines('f') + lines('l')):
                server.kill()
                server.wait()
                time.sleep(3)
                server = host('host2')
            if server is not None and server.poll() is not None:
                break
            time.sleep(.2)
        passed = (server is None or server.poll() is None) and (test not in ('reconnect', 'look') or 'host2' in procs)
        for role, expected in roles.items():
            text = lines(role)
            checks = re.findall(r'^WARO \w (\w+) ok=(\w+)', text, re.M)
            ok = sum(value=='true' for _,value in checks)
            print(test, role, f'{ok}/{expected}', 'exit',procs[role].poll(), 'done',f'WARO {role} done' in text, ', '.join(k for k,v in checks if v=='true'))
            passed &= len(checks)==expected and ok==expected
            if role != 'h':  # the friend stays in the war till it is stopped
                passed &= f'WARO {role} done' in text and procs[role].poll()==0
            if ok!=expected:
                print('failed', [k for k,v in checks if v!='true'])
        for label in logs:
            errors = [s for s in lines(label).splitlines() if 'SCRIPT ERROR' in s or 'Parse Error' in s]
            teardown = [s for s in lines(label).splitlines() if 'ERROR:' in s and 'SCRIPT ERROR' not in s]
            if teardown:
                print(label, len(teardown), 'engine error(s), first:', teardown[0][:128])
                passed = False
            if errors:
                print(label, errors[0][:210])
                passed = False
        print(test, 'PASS' if passed else 'FAIL')
        return passed
    finally:
        for proc in procs.values():
            if proc.poll() is None:
                proc.kill()
            proc.wait()

if __name__ == '__main__':
    results = []
    for name in args.scenarios or ['clans','raiders','reconnect','look','scar']:
        if name not in ('clans','raiders','reconnect','look','scar'):
            parser.error('Expected clans, raiders, reconnect, look or scar')
        with tempfile.TemporaryDirectory(prefix='ashgrave-'+name+'-') as d:
            results.append(scenario(name, Path(d)))
    raise SystemExit(0 if all(results) else 1)

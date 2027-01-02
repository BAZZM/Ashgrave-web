"""Run the sealed realm checks on an extracted Windows playtest (Python 3, Node 22+).
py -3 tools/war_sealed_windows.py path/to/BonsaiBadmen44.exe [war-gather war-orders war-swap war-raid-cut]
"""
import argparse
import json
import os
from pathlib import Path
import socket
import subprocess
import tempfile
from threading import Thread


# Keep the original assertions, crash sequence and timeouts. The JS driver sends
# launch/kill requests to Python so every process uses CREATE_NO_WINDOW.
DRIVER = r"""
const fs = require('node:fs'), path = require('node:path'), crypto = require('node:crypto');
const [source, scenarioName, portString] = process.argv.slice(1);
const port = Number(portString), dir = process.cwd();
const nap = ms => new Promise(resolve => setTimeout(resolve, ms));
const same = (a,b) => JSON.stringify(a) === JSON.stringify(b);
const request = message => console.log(JSON.stringify(message));
const report = line => request({line});
const processes = [];
const exits = require('node:readline').createInterface({input:process.stdin});
exits.on('line', line => {
  const {index, code, killed} = JSON.parse(line);
  const p = processes[index];
  p.exit = code;
  // Windows has no POSIX signal status. Require evidence for each simulated
  // SIGKILL: an explicit TerminateProcess or the matching Godot self-kill.
  const marker = p.die && p.text.includes('HOST dies ' + p.die);
  if (killed || marker) p.signalCode = 'SIGKILL';
  report(p.name + ' exit=' + code + (killed ? ' stopped' : marker ? ' dies ' + p.die : ''));
  p.resolve();
});
function run(label, args) {
  const index = processes.length;
  const name = label + index, log = path.join(dir, name + '.log');
  const p = {
    name, exit:null, die:args.find(a => a.startsWith('--die-at='))?.split('=')[1],
    get text() { return fs.existsSync(log) ? fs.readFileSync(log,'utf8').replace(/\r/g,'') : ''; },
    kill() { if (p.exit === null) request({index,kill:true}); },
    async says(re, ms) {
      const end = Date.now() + ms;
      while (p.exit === null && Date.now() < end && !re.test(p.text)) await nap(50);
      if (!re.test(p.text)) throw Error(name + ' missing ' + re + '\n' + p.text.slice(-500));
      const story = p.text.match(/^WARO \w save=(.+)$/m)?.[1];
      if (story && path.dirname(path.relative(path.join(dir,label),story)).startsWith('..'))
        throw Error('Story outside temporary profile');
      return true;
    }
  };
  p.over = new Promise(resolve => p.resolve = resolve);
  processes.push(p);
  request({index,label,log,args});
  return p;
}
async function host(save, more) {
  const p = run('host',['-s','res://scripts/war_host.gd','--','--offline','--port='+port,
                         '--save='+path.join(dir,save),...more]);
  await p.says(/HOST ready .* sealed/,30000);
  return p;
}

// The same disposable player's loopback connection as check/war.js, using
// Node's built-in WebSocket so the extracted game needs no npm install.
async function known(port,key,how,change=m=>m) {
  const ws = new WebSocket('ws://127.0.0.1:'+port);
  const got = [];
  ws.onmessage = e => got.push(JSON.parse(e.data));
  await new Promise((resolve,reject) => { ws.onopen = resolve; ws.onerror = reject; });
  const idSeal = crypto.createHash('sha256').update(key).digest('hex');
  const id = 'p'+idSeal.slice(0,12);
  const l = {id,got, close:()=>ws.close(), say:m=>{if(ws.readyState===1)ws.send(JSON.stringify(m));},
    async hears(test) {
      for (const t=Date.now(); Date.now()-t<8000 && ws.readyState===1;) {
        const found = got.find(test);
        if (found) return found;
        await nap(20);
      }
      return got.find(test);
    }};
  l.say({k:'who'});
  const r = await l.hears(m=>m.k==='realm');
  l.realm = r.realm;
  const p = crypto.createHmac('sha256',idSeal).update([r.n,r.realm,id].join('|')).digest('hex');
  l.say(change({k:how,id,p,v:idSeal,name:'Trial',w:'',r:'',wear:['','']}));
  l.in = await l.hears(m=>['in','full','stranger','glance'].includes(m.k));
  return l;
}

async function native(play) {
  let ok = true;
  const notes = [];
  function need(what,pass,more='') {
    if (!pass) ok = false;
    report((pass?'ok   ':'FAIL ') + what + ' ' + JSON.stringify(more).slice(0,300));
  }
  try {
    await play({dir,port,host,run,need,notes});
    // The cut tests terminate both host and guests themselves and verify their saves.
    if (path.basename(source)==='realm.js') {
      const player = processes.filter(p=>p.name.startsWith('player')).at(-1);
      await Promise.race([player.over,nap(30000)]);
      need('final game closed cleanly',player.exit===0,player.exit);
      const lastHost = processes.filter(p=>p.name.startsWith('host')).at(-1);
      need('final host still running',lastHost.exit===null,lastHost.exit);
    }
    for (const line of notes) report(line.split(';')[0]);
  } finally {
    for (const p of processes) p.kill();
    await Promise.all(processes.map(p=>p.over));
    for (const p of processes) {
      for (const line of p.text.split('\n')) {
        if (/SCRIPT ERROR|Parse Error|ERROR:/.test(line)) need(p.name,false,line);
      }
    }
  }
  return ok;
}
const tests = {};
require(source)({crypto,fs,known,nap,native,path,same,scenario:(name,description,test)=>tests[name]=test});
tests[scenarioName]().then(ok=>process.exit(ok?0:1)).catch(e=>{console.error(e);process.exit(1);});
"""


def hidden(command, home, **kwargs):
    home.mkdir(exist_ok=True)
    env = dict(os.environ, APPDATA=str(home), LOCALAPPDATA=str(home), HOME=str(home),
               USERPROFILE=str(home), TEMP=str(home), TMP=str(home))
    startup = subprocess.STARTUPINFO()
    startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    return subprocess.Popen(command, cwd=home, env=env, startupinfo=startup,
                            creationflags=subprocess.CREATE_NO_WINDOW, **kwargs)


def scenario(exe, name, root):
    module = 'cuts.js' if name in ('war-swap', 'war-raid-cut') else 'realm.js'
    source = Path(__file__).resolve().parent / 'check' / module
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        port = str(sock.getsockname()[1])
    driver = hidden(['node', '-e', DRIVER, str(source), name, port], root, text=True,
                    encoding='utf-8', stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    games, stopped, watchers = {}, set(), []

    def watch(index, game):
        code = game.wait()
        if driver.poll() is None:
            status = dict(index=index, code=code, killed=index in stopped)
            driver.stdin.write(json.dumps(status) + '\n')
            driver.stdin.flush()

    try:
        for line in driver.stdout:
            event = json.loads(line)
            if 'line' in event:
                print(name, event['line'], flush=True)
                continue
            index = event['index']
            if event.get('kill'):
                if games[index].poll() is None:
                    stopped.add(index)
                    games[index].kill()
                continue
            command = [str(exe), '--headless', '--audio-driver', 'Dummy',
                       '--log-file', event['log'], *event['args']]
            game = games[index] = hidden(command, root / event['label'], stdin=subprocess.DEVNULL)
            thread = Thread(target=watch, args=(index, game))
            watchers.append(thread)
            thread.start()
        return driver.wait() == 0
    finally:
        if driver.poll() is None:
            driver.kill()
        driver.wait()
        for game in games.values():
            if game.poll() is None:
                game.kill()
        for thread in watchers:
            thread.join()
        driver.stdin.close()
        driver.stdout.close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('exe', type=Path)
    parser.add_argument('scenarios', nargs='*')
    args = parser.parse_args()
    exe = args.exe.resolve(strict=True)
    exe.with_suffix('.pck').resolve(strict=True)
    names = ['war-gather', 'war-orders']
    if os.name != 'nt' or any(name not in names + ['war-swap', 'war-raid-cut'] for name in args.scenarios):
        parser.error('Expected Windows and war-gather, war-orders, war-swap or war-raid-cut')
    passed = True
    for name in args.scenarios or names:
        with tempfile.TemporaryDirectory(prefix=name+'-') as directory:
            result = scenario(exe, name, Path(directory))
            print(name, 'PASS' if result else 'FAIL', flush=True)
            passed &= result
    raise SystemExit(0 if passed else 1)

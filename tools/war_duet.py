"""Playtest 14. Two real clients, one loopback host and two independent story saves."""
from pathlib import Path
import tempfile,sys,os,time,subprocess,socket,re,json

exe=Path(sys.argv[1]).resolve(strict=True)
flags=subprocess.CREATE_NO_WINDOW if os.name=="nt" else 0
with socket.socket() as sock:
    sock.bind(('127.0.0.1',0))
    port=sock.getsockname()[1]
with tempfile.TemporaryDirectory() as d:
    home=Path(d)
    procs={}
    def start(name,args):
        p=home/name
        p.mkdir()
        options=['--headless','--audio-driver','Dummy','--log-file',str(home/(name+'.log')),'--max-fps','60']
        env=dict(os.environ,HOME=str(p),APPDATA=str(p),LOCALAPPDATA=str(p),XDG_DATA_HOME=str(p))
        procs[name]=subprocess.Popen([str(exe),*options,*args],env=env,cwd=p,creationflags=flags,stdout=subprocess.DEVNULL,stderr=subprocess.STDOUT)
    def lines(name):
        path=home/(name+'.log')
        return path.read_text('utf8',errors='replace') if path.exists() else ''
    try:
        start('host',['-s','res://scripts/war_host.gd','--','--offline','--sealed','--port='+str(port),'--save='+str(home/'world.json')])
        end=time.monotonic()+30
        while 'HOST ready' not in lines('host'):
            if time.monotonic()>end or procs['host'].poll() is not None: raise RuntimeError('host failed')
            time.sleep(.1)
        for name in ('maker','taker'):
            start(name,['--','--offline','--start=raid','--autoplay=gather','--war-bot=w','--war-at=127.0.0.1:'+str(port),'--war-duet='+name])
        end=time.monotonic()+240
        while any(procs[n].poll() is None for n in ('maker','taker')):
            if time.monotonic()>end or any('SCRIPT ERROR' in lines(n) for n in procs):break
            time.sleep(.5)
        for name in ('maker','taker'):
            log=lines(name)
            checks=set(re.findall(r'^WARO w (\w+) ok=true',log,re.M))
            required={'in','peer','settled','lock','guard','contact','story'}|({'send'} if name=='maker' else {'review','accept'})
            assert not required-checks and 'ok=false' not in log and procs[name].poll()==0,(name,required-checks)
        assert not any('ERROR:' in lines(n) for n in procs)
        saved=json.loads((home/'world.json').read_text('utf8'))
        assert sorted((r['bag']['oak_log'],r['bag']['iron_ore']) for r in saved['ledger'].values())==[(57,8),(63,4)]
        print('PASS paired exchange, guard, contact and both story saves')
    finally:
        for n,p in procs.items():
            if p.poll() is None:p.kill()
            p.wait()
            print(n)
            output=lines(n).splitlines()
            for idx, line in enumerate(output):
                if 'ERROR:' in line:
                    print('\n'.join(output[max(0,idx-2):idx+6]))
            print('\n'.join(l for l in lines(n).splitlines() if re.search('WARO w|ERROR|at: GDScript|HOST ready|HOST joined',l))[-2200:])

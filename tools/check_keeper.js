// Local-only test of the packaged keeper. Node 22+ and Python 3.10+.
// A host that shuts down after answering a trade must restore both bags on restart.
const {spawn} = require('node:child_process');
const fs = require('node:fs'), path = require('node:path'), os = require('node:os'), crypto = require('node:crypto');
const assert = require('node:assert/strict');
const {once} = require('node:events');
const {setTimeout:sleep} = require('node:timers/promises');
const root = fs.mkdtempSync(path.join(os.tmpdir(),'keeper-'));
const exe = path.resolve(process.argv[2]);
const keeper = process.argv[3] ? path.resolve(process.argv[3]) : path.join(path.dirname(exe),'realm_keeper.py');
const realm = path.join(root,'realm.json');
const disk = () => JSON.parse(fs.readFileSync(realm,'utf8'));
const key = () => { const v = crypto.randomBytes(32).toString('hex');return {v,id:'p'+v.slice(0,12)}; };
const peers = [key(),key(),key()];
let proc, port, log, exit;
const clients = [];
async function wait(f) {
  for (let i=0;i<400;i++) {const hit=f();if(hit)return hit;await sleep(50);}
  throw Error('timeout '+String(f).slice(0,130)+' '+log.slice(-240));
}
async function start(){
  log='';
  const server = require('node:net').createServer().listen(0,'127.0.0.1');
  await once(server,'listening');port=server.address().port;server.close();
  proc=spawn('py',['-3','-u',keeper,'--exe',exe,'--home',root,'--port',String(port)],{
    cwd:root,windowsHide:true,env:{...process.env,APPDATA:root,LOCALAPPDATA:root,HOME:root}});
  exit=once(proc,'exit');
  for(const pipe of [proc.stdout,proc.stderr])pipe.on('data',chunk=>{log+=chunk});
  await wait(()=>log.includes('HOST ready'));
}
async function join(peer,denied=false){
  const ws = new WebSocket('ws://127.0.0.1:'+port);
  clients.push(ws);
  const replies=[];
  ws.onmessage=e=>{const m=JSON.parse(e.data);if(m.k!=='s')replies.push(m)};
  const take=k=>wait(()=>{const i=replies.findIndex(m=>m.k===k);return i>=0&&replies.splice(i,1)[0]});
  const send=m=>ws.send(JSON.stringify(m));
  await once(ws,'open');
  async function identify(k){
    send({k:'who'});
    const m=await take('realm');
    const p=crypto.createHmac('sha256',peer.v).update([m.n,m.realm,peer.id].join('|')).digest('hex');
    send({k,...peer,p,name:'Visit',w:'nodachi',r:'fake',wear:[]});
    return m.realm;
  }
  await identify('look');await take('glance');
  const rid=await identify('hi');
  if(denied){assert((await take('full')).why.includes(peer.id));return;}
  const me=await take('in');
  return {me,take,replies,send,order:(seq,c)=>{send({k:'t',realm:rid,seq,c});return take('r')}};
}
async function stop(){
  for(const ws of clients.splice(0))ws.close();
  if(proc&&proc.exitCode===null){proc.stdin.write('stop\n');await wait(()=>proc.exitCode!==null);}
  if(proc)assert.equal((await exit)[0],0,log);
  proc=null;
}
async function main(){
  const [a,b,c]=peers;
  await start();
  await join(a,true);
  assert.equal(Object.keys(disk().ledger).length,0);
  proc.stdin.write(peers.map(p=>p.id).join('\n')+'\n');
  await wait(()=>log.includes('Admitted '+c.id));
  const A=await join(a),B=await join(b),C=await join(c);
  const terms={id:'oak_log',n:3,key:'iron_ore',to:2};
  assert.equal(A.me.bag.oak_log,60);
  assert((await A.order(1,{do:'offer_exchange',who:b.id,...terms})).ok);
  await wait(()=>B.replies.find(m=>m.k==='glance'&&m.offers?.some(o=>o.maker===a.id&&o.seq===1)));
  await wait(()=>C.replies.find(m=>m.k==='glance'&&m.traders?.length===2));
  assert(!C.replies.some(m=>m.offers?.length));
  const buy={do:'accept_exchange',who:a.id,...terms,i:1};
  assert(!(await B.order(1,{...buy,n:4})).ok);
  const receipt=await B.order(2,buy);
  assert(receipt.ok);
  assert.deepEqual(await B.order(2,buy),receipt);
  const bags=()=>[a,b].map(p=>{const x=disk().ledger[p.id].bag;return [x.oak_log,x.iron_ore]});
  assert.deepEqual(bags(),[[57,8],[63,4]]);
  assert(!(await B.order(3,{do:'raid_hand',key:'ROB'})).ok);
  assert(!(await A.order(2,{do:'raid_hand',key:'PULL DOWN'})).ok);
  await stop();
  await start();
  const back=await join(b);
  assert.deepEqual(await back.order(2,buy),receipt);
  assert.deepEqual(bags(),[[57,8],[63,4]]);
  await stop();
  assert(fs.existsSync(realm+'.old'));
  console.log('PASS invite gate, three peers, private terms, stale quote, atomic swap, wrong location, restart, replay');
}
main().catch(e=>{console.error(e,log);process.exitCode=1}).finally(async()=>{
  await stop();
  fs.rmSync(root,{recursive:true,force:true});
});

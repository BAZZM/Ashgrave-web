// Five independent local clients. No relay and no real profiles.
const {createHash, createHmac} = require('node:crypto');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const {setTimeout: delay} = require('node:timers/promises');
const [port, stage] = process.argv.slice(2);
const people = [];
const want = async (check, step) => {
  for (let i=0; i<220; ++i) {
    const value = check();
    if (value) return value;
    await delay(40);
  }
  throw new Error(step);
};
async function connect(i) {
  const seal = createHash('sha256').update('private-review-' + i).digest('hex');
  const id = 'p'+seal.slice(0,12);
  const ws = new WebSocket('ws://127.0.0.1:' + port + '/war');
  const send = packet => ws.send(JSON.stringify(packet));
  const client = {id, ws, send, receipts:[]};
  ws.onopen = () => send({k:'who'});
  ws.onmessage = event => {
    const m = JSON.parse(event.data);
    if (m.k==='realm') {
      const p = createHmac('sha256',seal).update([m.n,m.realm,id].join('|')).digest('hex');
      send({k:'hi',name:'Seat'+i,id,v:seal,p,run:'try'+stage,w:'boost',gold:999999});
    }
    if (m.k==='in') {
      client.seq=m.seq;
      client.realm=m.realm;
    }
    if (m.k==='full' && !client.realm) throw new Error(m.why);
    if (m.k==='glance') client.view=m;
    if (m.k==='r') client.receipts.push(m);
  };
  await want(()=>client.realm && client.view, 'login '+i);
  return client;
}
async function order(client,c,replay=false) {
  const m = {k:'t',realm:client.realm,seq:++client.seq,c};
  client.send(m);
  if (replay) client.send(m);
  await want(()=>client.receipts.filter(r=>r.seq===m.seq).length>=(replay?2:1),'receipt '+c.key);
  assert.ok(client.receipts.filter(r=>r.seq===m.seq).every(r=>r.ok));
}
async function allAt(rev) {
  await want(()=>people.slice(0,4).every(p=>p.view?.table?.revision===rev),'revision '+rev);
  assert.ok(!people[4].view.table || !Object.keys(people[4].view.table).length);
  for (let i=0;i<4;i++) {
    const v=people[i].view.table;
    assert.equal(v.seat,i);
    assert.ok(!('seed' in v || 'holes' in v || 'moves' in v || 'ids' in v));
    assert.equal(v.available,people[i].view.bag.garlic);
  }
}
async function play() {
  people.push(...await Promise.all([0,1,2,3,4].map(connect)));
  if (stage==='deal') {
    for (const p of people) assert.equal(p.view.bag.garlic,100);
    await order(people[0],{do:'open_house',key:'poker',keys:people.slice(1,4).map(p=>p.id)},true);
    for (let i=1;i<4;i++) {
      await allAt(i+1);
      const v = people[i].view.table;
      assert.equal(v.held,0);
      await order(people[i],{do:'house',key:'ready',id:v.round,i:v.revision},true);
    }
    await allAt(5);
    const cards=people.slice(0,4).map(p=>p.view.table.cards);
    assert.equal(new Set(cards.flat()).size,8);
    fs.writeFileSync('hands.json',JSON.stringify(cards));
    console.log('PASS05 four seated, eight distinct private cards, duplicate deliveries, outsider isolated');
  } else {
    await allAt(5);
    assert.deepEqual(people.slice(0,4).map(p=>p.view.table.cards),JSON.parse(fs.readFileSync('hands.json')));
    const old = people[1];
    people[1] = await connect(1);
    await want(()=>old.ws.readyState===WebSocket.CLOSED,'old seat revoked');
    assert.deepEqual(people[1].view.table.cards,old.view.table.cards);
    assert.equal(people[1].seq,old.seq);
    for (let rev=5;rev<9;rev++) {
      const v=people[0].view.table;
      await order(people[v.actor],{do:'house',id:v.round,i:rev,key:'allin'},true);
      await allAt(rev+1);
    }
    for (const p of people.slice(0,4)) {
      assert.equal(p.view.table.phase,'settled');
      assert.equal(p.view.table.held,0);
      assert.equal(p.view.table.board.length,5);
    }
    assert.equal(people.reduce((s,p)=>s+p.view.bag.garlic,0),500);
    const last = people.find(p=>p.receipts.length>0);
    const seq = last.seq;
    last.receipts.length=0;
    last.send({k:'q',realm:last.realm,seq});
    const recall = await want(()=>last.receipts.find(r=>r.seq===seq),'durable recall');
    assert.equal(recall.ok,true);
    assert.equal(people[4].view.bag.garlic,100);
    assert.equal(people[4].view.history.length,0);
    console.log('PASS05 host recovery, private hands unchanged, final single payout, 500 garlic');
  }
}
play().then(()=>process.exit(0)).catch(e=>{console.error(e);process.exit(1)});

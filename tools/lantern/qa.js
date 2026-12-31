#!/usr/bin/env node
'use strict';
// The Lantern House under a bad network, bad players and closed windows.
//
//   GODOT_BIN=$(tools/get_godot.sh ~/godot) node tools/lantern/qa.js            everything (about 18 minutes)
//   ... node tools/lantern/qa.js rules | ledger | bell | net | saves | browser               one part
//   ... node tools/lantern/qa.js net-replay wheel-guest                         the cases whose names start so
//   --log=DIR keeps every client's console and the relay's wire log
//
// One line a case, PASS or FAIL; exit 1 when any fails. Each player is the real house (qa_client.gd) in its own headless
// Godot with its own save folder, on a loopback relay this script owns and can make drop, copy, delay or forge messages.
// Money is always read from the save file on disk, never from the client's word. The browser part plays the published pack.
const { spawn, spawnSync, execFileSync } = require('child_process');
const crypto = require('crypto');
const fs = require('fs');
const http = require('http');
const os = require('os');
const path = require('path');

const ROOT = path.resolve(__dirname, '../..');
const args = process.argv.slice(2);
const logDir = (args.find((a) => a.startsWith('--log=')) || '').slice(6);
const names = args.filter((a) => !a.startsWith('--'));
const PARTS = ['rules', 'ledger', 'bell', 'net', 'saves', 'browser'];
const parts = names.filter((n) => PARTS.includes(n));
const wanted = names.filter((n) => !PARTS.includes(n));
const GODOT = process.env.GODOT_BIN || '/home/claude/godot/Godot_v4.5.2-stable_linux.x86_64';
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), 'lantern-qa-'));
const PACK = path.join(TMP, 'qa.pck');
const HOST = 'a1000001';
const GUEST = 'b2000002';
const START = 100;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const live = new Set();
const results = [];

function report(id, bad, words) {
  results.push({ id, ok: !bad });
  console.log(`${bad ? 'FAIL' : 'PASS'}  ${id.padEnd(28)} ${bad ? `${bad}${words ? ` | ${words}` : ''}` : words}`);
}

// ---------------------------------------------------------------- the seal (lantern_fair.gd, written again)

const sha = (t) => crypto.createHash('sha256').update(t, 'utf8').digest();
const hex = (t) => sha(t).toString('hex');
const keyOf = (code) => hex(`lantern key ${code}`);
const tagOf = (k) => hex(`lantern tag ${k}`).slice(0, 16);
const macOf = (k, t) => hex(k + hex(`lantern mac ${k}${t}`)).slice(0, 32);
const ink = (k, x, data) => { const out = Buffer.from(data); for (let i = 0; i < out.length; i += 32) { const pad = sha(`lantern ink ${k} ${x} ${i / 32}`); for (let j = 0; j < 32 && i + j < out.length; j++) out[i + j] ^= pad[j]; } return out; };
function seal(code, body) {
  const k = keyOf(code);
  const x = crypto.randomBytes(8).toString('hex');
  const b = ink(k, x, Buffer.from(JSON.stringify(body))).toString('base64');
  return { k: 'house09', t: tagOf(k), x, b, m: macOf(k, x + b) };
}
function unseal(code, p) {
  const k = keyOf(code);
  if (p.k !== 'house09' || p.t !== tagOf(k) || macOf(k, p.x + p.b) !== p.m) return null;
  return JSON.parse(ink(k, p.x, Buffer.from(p.b, 'base64')).toString());
}

// ---------------------------------------------------------------- the relay

class Relay {
  async open(port = 0) {
    const { Aedes } = await import('aedes');
    const { WebSocketServer, createWebSocketStream } = require('ws');
    this.wire = this.wire || [];
    this.rule = this.rule || null; // (message, toId) => 'drop', or nothing to let it by
    this.mine = this.mine || new Set();
    this.broker = await Aedes.createBroker({
      authorizeForward: (client, packet) => {
        if (!packet.topic.includes('/c/')) return packet;
        const text = packet.payload.toString();
        if (this.mine.has(text) || !this.rule) return packet;
        let m;
        try { m = this.open_(JSON.parse(text), text); } catch (e) { return packet; }
        return this.rule(m, packet.topic.split('/').pop()) === 'drop' ? null : packet;
      },
    });
    this.broker.on('publish', (packet, client) => {
      if (client && packet.topic.startsWith('ashgrave/')) this.wire.push({ t: Date.now(), topic: packet.topic, text: packet.payload.toString() });
    });
    this.server = http.createServer();
    this.wss = new WebSocketServer({ server: this.server, handleProtocols: (p) => (p.has('mqtt') ? 'mqtt' : false) });
    this.wss.on('connection', (ws) => { const s = createWebSocketStream(ws); s.on('error', () => {}); this.broker.handle(s); });
    await new Promise((r) => this.server.listen(port, '127.0.0.1', r));
    this.port = this.server.address().port;
    this.url = `ws://127.0.0.1:${this.port}`;
    return this;
  }
  // What a message says, for who has the round's code (this script does); `raw` is its text on the wire.
  open_(p, raw) {
    const said = this.codes && p.k === 'house09' && this.codes.map((c) => { try { const b = unseal(c, p); return b && { ...b, code: c }; } catch (e) { return null; } }).find(Boolean);
    const m = said ? { ...said, k: 'house09', from: p.from } : p;
    Object.defineProperty(m, 'raw', { value: raw, enumerable: false });
    return m;
  }
  // As if somebody else on the relay had written it. A message as it was heard goes out again byte for byte (with an id of its
  // own, past Online's filter for copies, when `fresh`). Anything else that names a code is sealed with it: the words of a
  // cheating friend, who has the code. A text goes out as it is: all that a stranger can do.
  put(to, m, fresh = true) {
    let text = m;
    if (m && m.raw) text = fresh ? JSON.stringify({ ...JSON.parse(m.raw), mid: `qa-${Math.random()}` }) : m.raw;
    else if (typeof m !== 'string') {
      const { k, from, code, n, ...body } = m;
      const box = this.codes && this.codes.includes(code) ? seal(code, { ...body, me: from, s: body.s && !fresh ? body.s : (this.s = Math.max((this.s || 0) + 1, Date.now())) }) : body;
      text = JSON.stringify({ ...box, k: k === undefined ? 'house09' : k, from, n, mid: `qa-${Math.random()}` });
    }
    this.mine.add(text);
    this.broker.publish({ topic: `ashgrave/w1/c/${to}`, payload: Buffer.from(text), qos: 0, retain: false }, () => {});
  }
  msgs(k = 'house09') {
    return this.wire.filter((w) => w.topic.includes('/c/')).map((w) => { const p = this.open_(JSON.parse(w.text), w.text); const m = { to: w.topic.split('/').pop(), t: w.t, ...p }; Object.defineProperty(m, 'raw', { value: w.text, enumerable: false }); return m; }).filter((m) => m.k === k);
  }
  async close() {
    for (const c of this.wss.clients) c.terminate();
    this.wss.close();
    this.server.close();
    await new Promise((r) => this.broker.close(r));
  }
}

// ---------------------------------------------------------------- the players

class Player {
  constructor(name, id, dir, gold = START) {
    this.name = name;
    this.dir = path.join(dir, name);
    this.id = id;
    this.user = path.join(this.dir, 'data/godot/app_userdata/BONSAI BADMEN 44');
    fs.mkdirSync(this.user, { recursive: true });
    const save = JSON.parse(fs.readFileSync(path.join(ROOT, 'tools/fixtures/old-bare.json')));
    fs.writeFileSync(path.join(this.user, 'save.json'), JSON.stringify({ ...save, pid: id, pname: name, gold }));
    this.runs = 0;
  }
  start(url, engine = this.engine || GODOT) {
    this.engine = engine;
    this.runs++;
    this.n = 0;
    this.orders = path.join(this.dir, `orders${this.runs}`);
    fs.mkdirSync(this.orders);
    this.out = '';
    this.answers = {};
    this.proc = spawn(engine, ['--headless', '--audio-driver', 'Dummy', '--max-fps', '60', '--main-pack', PACK, '-s', 'res://scripts/qa_client.gd', '--', `--relay=${url}`, `--qa=${this.orders}`],
      { cwd: this.dir, env: { ...process.env, XDG_DATA_HOME: path.join(this.dir, 'data') } });
    live.add(this.proc);
    this.proc.on('exit', () => live.delete(this.proc));
    let rest = '';
    const take = (d) => {
      this.out += d;
      rest += d;
      const lines = rest.split('\n');
      rest = lines.pop();
      for (const l of lines) {
        const m = /^QA (\d+) (\{.*)$/.exec(l);
        if (m) this.answers[m[1]] = JSON.parse(m[2]);
      }
    };
    this.proc.stdout.on('data', take);
    this.proc.stderr.on('data', take);
    return this;
  }
  async do(what, more = {}) {
    const n = ++this.n;
    const f = path.join(this.orders, `${n}.json`);
    fs.writeFileSync(`${f}.tmp`, JSON.stringify({ do: what, ...more }));
    fs.renameSync(`${f}.tmp`, f);
    for (let i = 0; i < 2400; i++) {
      if (this.answers[n]) return this.answers[n];
      if (this.proc.exitCode !== null || this.proc.signalCode) break;
      await sleep(25);
    }
    throw new Error(`${this.name} did not answer order ${n} (${what}): ${this.out.slice(-600)}`);
  }
  async until(test, ms, what) {
    const end = Date.now() + ms;
    let s;
    while (Date.now() < end) {
      s = await this.do('state');
      if (test(s)) return s;
      await sleep(100);
    }
    throw new Error(`${this.name}: ${what} did not come in ${ms / 1000} s: ${JSON.stringify(s)}`);
  }
  row() { try { return JSON.parse(fs.readFileSync(path.join(this.user, 'save_book.json'))).rows.pop(); } catch (e) { return null; } }
  held() { try { return JSON.parse(fs.readFileSync(path.join(this.user, 'save_book.json'))).rows.filter((x) => ['open', 'waiting'].includes(x.state)).reduce((a, x) => a + x.stake - x.back, 0); } catch (e) { return 0; } }
  saved() { return JSON.parse(fs.readFileSync(path.join(this.user, 'save.json'))).gold; }
  async kill() {
    if (this.proc.exitCode === null && !this.proc.signalCode) {
      const gone = new Promise((r) => this.proc.on('exit', r));
      this.proc.kill('SIGKILL');
      await gone;
    }
  }
  errors() { return this.out.split('\n').filter((l) => /SCRIPT ERROR|Parse Error|Buffer payload full|^ERROR/.test(l) && !/leaked|still in use|resources? still|ObjectDB|RID alloc/.test(l)); }
}

// A room of two, paired or not. Every case gets new processes and new saves.
async function room(id, { gold = [START, START], engine } = {}) {
  const dir = path.join(TMP, id);
  fs.mkdirSync(dir, { recursive: true });
  const relay = await new Relay().open();
  const host = new Player('host', HOST, dir, gold[0]).start(relay.url, engine);
  const guest = new Player('guest', GUEST, dir, gold[1]).start(relay.url, engine);
  await host.until((s) => s.up, 60000, 'the relay');
  await guest.until((s) => s.up, 60000, 'the relay');
  return { relay, host, guest, dir };
}

async function closeRoom(id, r) {
  await r.host.kill();
  await r.guest.kill();
  await r.relay.close();
  if (logDir) {
    fs.mkdirSync(logDir, { recursive: true });
    fs.writeFileSync(path.join(logDir, `${id}.log`), [...['host', 'guest'].map((k) => `==== ${k}\n${r[k].out}`), '==== wire', ...r.relay.wire.map((w) => `${w.t} ${w.topic} ${w.text}`)].join('\n'));
  }
}

async function pair(r, kind = 'P', seed = 0) {
  if (seed) await r.host.do('deal', { seed });
  const h = await r.host.do('click', { id: kind === 'P' ? 'host' : 'hostwheel' });
  if (h.mode !== 'invite') throw new Error(`no invite: ${JSON.stringify(h)}`);
  r.code = h.invite;
  r.relay.codes = [...(r.relay.codes || []), r.code];
  await r.guest.do('click', { id: 'join', code: r.code });
  const want = kind === 'P' ? 'poker' : 'wheel';
  await r.host.until((s) => s.mode === want, 15000, 'the pairing');
  await r.guest.until((s) => s.mode === want && (kind !== 'P' || s.seq > 0), 15000, 'the pairing');
}

const over = (s) => s.mode === 'poker' && s.seq > 0 && s.street === 4;
async function finish(r, ms = 90000) {
  const h = await r.host.until(over, ms, 'the end of the hand');
  const g = await r.guest.until((s) => over(s) && s.seq === h.seq, 20000, 'the last cards');
  return { h, g };
}
// Both saves say what the table says, and the table is whole.
function square(r, h, g, gold = [START, START]) {
  const bad = [];
  if (JSON.stringify(h.stacks) !== JSON.stringify(g.stacks)) bad.push(`the seats disagree: ${h.stacks} / ${g.stacks}`);
  if (h.stacks.reduce((a, b) => a + b) !== 80) bad.push(`${h.stacks} is not 80`);
  if (r.host.saved() - gold[0] !== h.stacks[0] - 20) bad.push(`host's save ${r.host.saved() - gold[0]}, table ${h.stacks[0] - 20}`);
  if (r.guest.saved() - gold[1] !== h.stacks[2] - 20) bad.push(`guest's save ${r.guest.saved() - gold[1]}, table ${h.stacks[2] - 20}`);
  return bad.join('; ');
}
const delta = (r) => `host ${fmt(r.host.saved() - START)}, guest ${fmt(r.guest.saved() - START)}`;
const fmt = (n) => (n > 0 ? `+${n}` : `${n}`);
const seedFor = async (r, o) => {
  const s = await r.host.do('find', { host: 'call', guest: 'call', ...o });
  if (!s.extra) throw new Error(`no deal for ${JSON.stringify(o)}`);
  return s.extra;
};
const play = async (r, h = 'call', g = 'call', hl = 9999, gl = 9999) => { await r.host.do('policy', { name: h, limit: hl }); await r.guest.do('policy', { name: g, limit: gl }); };

// The wire of one hand: no hidden card may be in it, whoever it was meant for. Returns [bad, words].
// One hand on the wire. For the guest, who has the code: no hidden card before the end. For a listener: no card at all.
function privacy(relay, hostHoles) {
  const cards = relay.msgs().filter((m) => m.op === 'cards');
  const bad = [];
  for (const m of relay.msgs()) for (const k of Object.keys(m)) if (/deck|seed|rng/i.test(k) || (/secret|moves/.test(k) && m.street !== 4)) bad.push(`a message holds ${k}`);
  for (const m of cards) m.holes.forEach((c, i) => { if (i !== 2 && c.length && !(m.street === 4 && m.showdown && !m.folded[i])) bad.push(`seat ${i}'s ${c} at street ${m.street}`); });
  if (hostHoles && cards.filter((m) => m.street !== 4).some((m) => JSON.stringify(m).includes(`[${hostHoles.join(',')}]`))) bad.push('the host\'s hand as text');
  for (const w of relay.wire.filter((x) => x.topic.includes('/c/'))) if (/holes|stacks|board|action|ticket|"code"/.test(w.text) || relay.codes.some((c) => w.text.includes(c.slice(10)))) bad.push(`a listener reads ${w.text.slice(0, 80)}`);
  return [bad.slice(0, 3).join('; '), cards];
}

// ---------------------------------------------------------------- the cases

const CASES = {
  'net-honest': async (r) => {
    const bad = [];
    const hands = [];
    for (const [i, seed] of [[0, 3], [1, 8]]) {
      const was = [r.host.saved(), r.guest.saved()];
      await pair(r, 'P', seed);
      await play(r);
      const { h, g } = await finish(r);
      await r.host.until((s) => s.confirmed, 5000, 'the guest\'s receipt');
      bad.push(square(r, h, g, was));
      hands.push(`${h.stacks}`);
      await r.host.do('click', { id: 'back' });
      await r.guest.do('click', { id: 'back' });
    }
    return [bad.filter(Boolean).join('; '), `two hands under two codes, saves equal the table (${hands.join(' then ')}); ${delta(r)}`];
  },
  'privacy-wire': async (r) => {
    const { seed } = await seedFor(r, { want: 'host', turns: 3, showdown: true });
    await pair(r, 'P', seed);
    const mine = (await r.host.do('state')).holes[0];
    await play(r);
    const { h, g } = await finish(r);
    const [bad, cards] = privacy(r.relay, mine);
    const shown = cards.filter((m) => m.street !== 4 && m.holes[2].length === 2).length;
    return [bad || square(r, h, g), `${r.relay.msgs().length} messages read: no deck, no bot or host card before the showdown. A listener without the code reads nothing of any of them (${shown} hold the guest's cards)`];
  },
  'privacy-fold': async (r) => {
    const { seed } = await seedFor(r, { host: 'fold', want: 'guest', turns: 2 });
    await pair(r, 'P', seed);
    const mine = (await r.host.do('state')).holes[0];
    await play(r, 'fold', 'call');
    const { h, g } = await finish(r);
    const all = r.relay.msgs().filter((m) => m.op === 'cards');
    const leak = all.some((m) => m.holes[0].length) || g.holes[0].length;
    return [leak ? 'a folded hand was shown' : square(r, h, g), `the host folds ${mine}: never on the wire, even at the end`];
  },
  'net-duplicate': async (r) => {
    // Every message twice more: once as another relay's copy (same id), once under a new id, which Online cannot tell.
    r.relay.rule = (m, to) => { setTimeout(() => { r.relay.put(to, m, false); r.relay.put(to, m); }, 30); };
    await pair(r, 'P', 3);
    await play(r);
    const { h, g } = await finish(r);
    return [square(r, h, g), `every message three times: ${h.stacks}, ${delta(r)}`];
  },
  'net-delay-reorder': async (r) => {
    let x = 12345;
    const rnd = () => (x = (x * 1103515245 + 12345) % 2147483648) / 2147483648;
    r.relay.rule = (m, to) => { setTimeout(() => r.relay.put(to, m), rnd() * 2500); return 'drop'; };
    await pair(r, 'P', 8);
    await play(r);
    const { h, g } = await finish(r, 150000);
    return [square(r, h, g), `each message 0 to 2.5 s late, out of order: ${h.stacks}, ${delta(r)}`];
  },
  'net-loss': async (r) => {
    let x = 99;
    const rnd = () => (x = (x * 1103515245 + 12345) % 2147483648) / 2147483648;
    r.relay.rule = () => (rnd() < 0.4 ? 'drop' : '');
    await pair(r, 'P', 3);
    await play(r);
    const { h, g } = await finish(r, 150000);
    return [square(r, h, g), `4 in 10 messages lost: ${h.stacks}, ${delta(r)}`];
  },
  'net-stale-wrong-turn': async (r) => {
    const { seed } = await seedFor(r, { want: 'host', turns: 2 });
    await pair(r, 'P', seed);
    // While the host thinks (turn 0) and while bots do, the guest acts anyway: out of turn, stale, ahead, by another seat.
    const bad = [];
    let acts = 0;
    await r.guest.do('policy', { name: 'call' });
    const s0 = await r.host.until((s) => s.actor === 0, 20000, 'the host\'s turn');
    for (const action of ['fold', 'call', 'raise', 'allin', 'check', 'deal', '', 5, null, ['fold'], { a: 1 }]) for (const seq of [s0.seq, s0.seq - 1, s0.seq + 1, 0, -1, 1e9, 'x', null]) {
      r.relay.put(HOST, { k: 'house09', op: 'act', code: r.code, ticket: ticket(r), from: GUEST, n: 'x', seq, action, to: 20 });
      acts++;
    }
    await sleep(1500);
    let s1 = await r.host.do('state');
    if (s1.seq !== s0.seq || JSON.stringify(s1.stacks) !== JSON.stringify(s0.stacks)) bad.push(`the table moved on the host's turn: ${JSON.stringify(s0)} to ${JSON.stringify(s1)}`);
    // Now the guest's turn: strangers and wrong tickets speak for them.
    await r.guest.do('policy', { name: 'none' });
    await r.host.do('policy', { name: 'call' });
    s1 = await r.host.until((s) => s.actor === 2 || s.street === 4, 40000, 'the guest\'s turn');
    if (s1.actor === 2) {
      const act = { k: 'house09', op: 'act', code: r.code, ticket: ticket(r), from: GUEST, n: 'x', seq: s1.seq, action: 'fold', to: 0 };
      for (const lie of [{ from: 'c3000003' }, { ticket: '1' }, { ticket: null }, { code: `${HOST}-P000000` }, { k: 'house' }, { from: null }, { from: HOST }, { seq: s1.seq - 1 }, { to: -1 }, { to: 21 }, { to: 1.5 }, { op: 'cards' }, { action: 'raise', to: 1 }]) { r.relay.put(HOST, { ...act, ...lie }); acts++; }
      await sleep(1000);
      const s2 = await r.host.do('state');
      if (s2.seq !== s1.seq) bad.push('somebody else acted for the guest');
    } else bad.push('the guest never had the second turn');
    await play(r);
    const { h, g } = await finish(r);
    bad.push(square(r, h, g), r.host.errors().slice(0, 2).join('; '));
    return [bad.filter(Boolean).join('; '), `${acts} acts out of turn, stale, ahead, from a stranger or senseless: none moved the table; ${delta(r)}`];
  },
  'net-malformed-wire': async (r) => {
    const { seed } = await seedFor(r, { want: 'guest', turns: 2 });
    await pair(r, 'P', seed);
    const good = r.relay.msgs().filter((m) => m.op === 'cards').pop();
    const junk = [null, -1, 1e308, 'x', [], {}, [1, 2], 'y'.repeat(20000), Array(4000).fill(1), [[[[[[]]]]]]];
    let n = 0;
    for (const k of ['stacks', 'bets', 'paid', 'board', 'holes', 'folded', 'dealer', 'actor', 'street', 'price', 'increment', 'acted', 'note', 'result', 'showdown', 'seq', 'gear', 'op', 'ticket', 'code'])
      for (const j of junk) { if (k === 'board' && `${j}` === '') continue; if (k === 'note' || k === 'result' || k === 'gear') { if (k !== 'gear' && typeof j === 'string') continue; } if (k === 'gear') { r.relay.put(GUEST, { ...good, gear: j }); } else r.relay.put(GUEST, { ...good, seq: 499, [k]: j }); n++; }
    for (const t of ['', '{', '[]', 'null', '"x"', '{"k":"house09"}', `{"k":"house09","op":{},"ticket":[]}`, '['.repeat(5000)]) { r.relay.put(GUEST, t); r.relay.put(HOST, t); n += 2; }
    await sleep(1500);
    const bad = [];
    await play(r);
    try { const { h, g } = await finish(r); bad.push(square(r, h, g)); } catch (e) { bad.push(String(e.message).slice(0, 300)); }
    bad.push([...r.guest.errors(), ...r.host.errors()].filter((l) => !/Parse JSON/i.test(l)).slice(0, 2).join('; '));
    return [bad.filter(Boolean).join('; '), `${n} malformed messages: the hand goes on and squares; ${delta(r)}`];
  },
  'net-oversized': async (r) => {
    await pair(r, 'P', 3);
    const good = r.relay.msgs().filter((m) => m.op === 'cards').pop();
    // 1 MB in one message: far past the 64 KB a Godot socket takes in.
    r.relay.put(GUEST, { ...good, seq: 499, note: 'z'.repeat(1 << 20) });
    r.relay.put(HOST, { ...good, op: 'act', note: 'z'.repeat(1 << 20) });
    await sleep(1000);
    const up = [(await r.host.do('state')).up, (await r.guest.do('state')).up];
    await play(r);
    const bad = [];
    let how = '';
    try { const { h, g } = await finish(r); bad.push(square(r, h, g)); how = `${h.stacks}`; } catch (e) { bad.push(`the hand is lost: ${String(e.message).slice(0, 200)}; ${delta(r)}`); }
    return [bad.filter(Boolean).join('; '), `a 1 MB message to each (still connected after 1 s: ${up}); the hand ends ${how}; ${delta(r)}`];
  },
  'net-knockout': async (r) => {
    // A stranger who knows only the guest's id (it is on the presence topic) sends 1 MB every 2 s: no code, no ticket.
    await pair(r, 'P', 3);
    await play(r, 'call', 'none');
    const s = await r.host.until((x) => x.actor === 2, 30000, 'the guest\'s turn');
    let h = s;
    let n = 0;
    for (; n < 13 && h.mode !== 'lobby'; n++) { r.relay.put(GUEST, `"${'z'.repeat(1 << 20)}"`); await sleep(2000); h = await r.host.do('state'); }
    return [h.mode === 'lobby' ? `${n} messages of 1 MB from a stranger without the code keep the guest off the relay until the hand is void: ${delta(r)}, both lose what they had put in` : '', 'the hand outlives a stranger\'s 1 MB messages'];
  },
  'net-bad-gear': async (r) => {
    // The guest's clothes are the guest's word.
    const h0 = await r.host.do('click', { id: 'host' });
    r.relay.codes = [h0.invite];
    const deep = {};
    for (let i = 0; i < 400; i++) deep[`slot${i}`] = 'x';
    r.relay.put(HOST, { k: 'house09', op: 'join', code: h0.invite, ticket: 'aaaaaaa7', from: GUEST, n: 'x', gear: { ...deep, weapon: 5, helm: { a: 1 }, body: 'no_such_thing', shield: 'iron_longsword', ranged: 'q'.repeat(4000) } });
    const h = await r.host.until((s) => s.mode === 'poker', 10000, 'the pairing');
    r.relay.put(HOST, { k: 'house09', op: 'seat', code: h0.invite, ticket: 'aaaaaaa7', from: GUEST, answer: '0'.repeat(16) });
    await sleep(1500);
    return [r.host.errors().slice(0, 2).join('; ') || (h.gold > START ? 'gold' : ''), 'numbers, tables, unknown, misplaced and endless clothes in a join: drawn as the starting clothes, no error'];
  },
  'net-forged-host': async (r) => {
    // Somebody who only listens has seen every message go by, and writes to the guest as the host: in the clear, sealed with a guess, and
    // with the host's own messages changed.
    await pair(r, 'P', 3);
    const heard = r.relay.wire.filter((w) => w.topic.endsWith(`/c/${GUEST}`)).map((w) => JSON.parse(w.text));
    const lie = { op: 'cards', seq: 400, street: 4, actor: -1, stacks: [0, 0, 80, 0], showdown: false, result: 'forged', ticket: ticket(r), me: HOST, s: Date.now() + 1000 };
    let n = 0;
    const say = (m) => { r.relay.put(GUEST, JSON.stringify({ ...m, from: HOST, n: 'x', mid: `f${n++}` })); };
    say({ k: 'house07', code: r.code, ...lie });
    say({ k: 'house09', t: heard[0].t, ...lie });
    for (const g of ['a', `${HOST}-Paaaaaaaaaa`, r.code.slice(0, 10)]) say({ ...seal(g, lie), t: heard[0].t });
    for (const h of heard) { say({ ...h, b: Buffer.from(Buffer.from(h.b, 'base64').map((x, i) => (i === 9 ? x ^ 1 : x))).toString('base64') }); say({ ...h, m: 'f'.repeat(32) }); }
    await sleep(1000);
    const s = await r.guest.do('state');
    if (s.street === 4 || r.guest.saved() !== START - 20) return [`a stranger moved the table: ${JSON.stringify(s)}`, ''];
    await play(r);
    const { h, g } = await finish(r);
    return [square(r, h, g), `${n} messages written by a listener as the host: none is heard, the hand goes on and squares`];
  },
  'net-cheating-host': async (r) => {
    // The host is the cheat, and has the code. They say the hand is over and theirs; then with the true secret and moves and other
    // stacks; then with moves the rules do not allow.
    const bad = [];
    const words = [];
    for (const lie of ['no secret', 'other stacks', 'other moves']) {
      const was = r.guest.saved();
      await pair(r, 'P', 3);
      r.relay.rule = (m) => (m.op === 'cards' && m.street === 4 ? 'drop' : '');
      await play(r);
      await r.host.until(over, 90000, 'the end');
      await sleep(300);
      const last = r.relay.msgs().filter((m) => m.op === 'cards' && m.street === 4).pop();
      const m = { ...last };
      if (lie === 'no secret') m.secret = 'f'.repeat(32);
      if (lie === 'other stacks') m.stacks = [20, 20, 20, 20];
      if (lie === 'other moves') m.moves = last.moves.slice(0, -1).concat([[last.moves[last.moves.length - 1][0], 'fold', 0]]);
      r.relay.put(GUEST, { ...m, seq: last.seq });
      const g = await r.guest.until((x) => x.mode === 'lobby', 8000, `the refusal (${lie})`);
      const now = r.guest.saved();
      if (now !== was) bad.push(`${lie}: guest ${was} to ${now}`);
      words.push(`${lie}: "${g.note}"`);
      r.relay.rule = null;
      await r.host.until((x) => x.confirmed || x.mode === 'lobby', 20000, 'the host letting go');
      await r.host.do('click', { id: 'back' });
    }
    return [bad.join('; '), `a false end is refused and the stake comes back; ${words.join('; ')}`];
  },
  'net-forged-bye': async (r) => {
    await pair(r, 'P', 3);
    r.relay.put(GUEST, JSON.stringify({ k: 'house09', op: 'bye', code: r.code, ticket: ticket(r), from: HOST, n: 'x', mid: 'z' }));
    r.relay.put(GUEST, JSON.stringify({ ...seal('guess', { op: 'bye', ticket: ticket(r), me: HOST, s: Date.now() + 9 }), from: HOST, mid: 'y' }));
    await sleep(1000);
    const g = await r.guest.do('state');
    await play(r);
    const { h, g: g2 } = await finish(r);
    return [g.mode === 'lobby' ? 'a stranger ended the hand' : square(r, h, g2), 'a stranger cannot close the table'];
  },
  'net-no-code': async (r) => {
    // A stranger knows the host's id (every player's is on the presence topic) and no code.
    const bad = [];
    const h0 = await r.host.do('click', { id: 'host' });
    const join = { op: 'join', ticket: 'aaaaaaa7', me: 'c3000003', s: Date.now() };
    const tries = [{ k: 'house09', ...join }, { k: 5, t: 5 }, { k: true, t: true }, { k: 'house09', t: null }, { k: 'house09', t: 5, x: 5, b: 5, m: 5 }, { k: 'house09', t: [], x: {}, b: [], m: {} },
      { ...seal(h0.invite.slice(0, 10), join) }, { ...seal(h0.invite, join), m: 5 }, { ...seal(h0.invite, join), m: null }, { ...seal(h0.invite, join), x: 5 }, { ...seal(h0.invite, { ...join, me: 5 }) }, { ...seal(h0.invite, { ...join, me: GUEST }) }];
    for (const [i, lie] of tries.entries()) r.relay.put(HOST, JSON.stringify({ ...lie, from: 'c3000003', mid: `q${i}` }));
    await sleep(1200);
    const h = await r.host.do('state');
    if (h.mode !== 'invite') bad.push(`a stranger is seated: ${h.mode}`);
    return [bad.join('; '), `${tries.length} joins without the code, with rubbish for it, or in another's name do not open the table (shipped engine)`];
  },
  'net-shipped-engine': async (r) => CASES['net-duplicate'](r),
  'net-replay-round': async (r) => {
    await pair(r, 'P', 3);
    await play(r);
    const { h, g } = await finish(r);
    await r.host.until((s) => s.confirmed, 5000, 'the receipt');
    const bad = [square(r, h, g)];
    const all = r.relay.msgs();
    const was = [r.host.saved(), r.guest.saved()];
    const again = async () => { for (const m of all) r.relay.put(m.to, m); await sleep(1500); };
    await again(); // to both at the finished table
    await r.host.do('click', { id: 'back' });
    await r.guest.do('click', { id: 'back' });
    await again(); // to both in the lobby
    // The guest types the used code again; the host has moved on to a new invite.
    const h2 = await r.host.do('click', { id: 'host' });
    await r.guest.do('click', { id: 'join', code: r.code });
    await again();
    const s = [await r.host.do('state'), await r.guest.do('state')];
    if (s[0].mode !== 'invite' || s[1].mode !== 'invite') bad.push(`a used code opened a table: host ${s[0].mode}, guest ${s[1].mode}`);
    const g2 = await r.guest.until((x) => x.mode === 'lobby', 20000, 'the guest giving up');
    if (r.host.saved() !== was[0] || r.guest.saved() !== was[1]) bad.push(`the replay moved garlic: ${was} to ${r.host.saved()},${r.guest.saved()}`);
    return [bad.filter(Boolean).join('; '), `${all.length} messages of a finished round sent again at the table, in the lobby and to a guest re-entering the used code: no garlic moves, the guest gives up after 16 s ("${g2.note}")`];
  },
  'net-timeout': async (r) => {
    // One silent turn with nothing to pay (a check) and one against an all in (a fold).
    const words = [];
    const bad = [];
    for (const [how, want] of [['allin', 'folded'], ['call', 'checked']]) {
      const { seed } = await seedFor(r, { host: how, guest: how === 'allin' ? 'fold' : 'call', want: 'host', turns: 1, free: how === 'call' });
      const was = [r.host.saved(), r.guest.saved()];
      await pair(r, 'P', seed);
      await play(r, how, 'none');
      const s = await r.host.until((x) => x.actor === 2, 20000, 'the guest\'s turn');
      const t = Date.now();
      const after = await r.host.until((x) => x.seq > s.seq, 40000, 'the time running out');
      const secs = (Date.now() - t) / 1000;
      // What the guest sends a moment too late must not count.
      r.relay.put(HOST, { k: 'house09', op: 'act', code: r.code, ticket: ticket(r), from: GUEST, n: 'x', seq: s.seq, action: 'allin', to: 20 });
      await play(r, 'call', 'call');
      const { h, g } = await finish(r, 60000);
      const did = after.folded[2] ? 'folded' : after.paid[2] === s.paid[2] ? 'checked' : 'paid';
      bad.push(square(r, h, g, was), did !== want ? `${did}, wanted ${want}` : '', secs < 28 || secs > 33 ? `after ${secs.toFixed(1)} s` : '');
      words.push(`${did} for them after ${secs.toFixed(1)} s`);
      await r.host.until((x) => x.confirmed, 5000, 'the receipt');
      await r.host.do('click', { id: 'back' });
      await r.guest.do('click', { id: 'back' });
    }
    return [bad.filter(Boolean).join('; '), `a silent guest: ${words.join(', then ')}; a late all-in ignored; ${delta(r)}`];
  },
  'net-host-idle': async (r) => {
    await pair(r, 'P', 8);
    await r.guest.do('policy', { name: 'call' });
    const s = await r.host.until((x) => x.actor === 0, 40000, 'the host\'s turn');
    const t = Date.now();
    await r.guest.until((x) => x.seq > s.seq, 40000, 'the host\'s time running out');
    const secs = (Date.now() - t) / 1000;
    const { h, g } = await finish(r, 150000);
    return [square(r, h, g) || (secs > 33 ? `${secs} s` : ''), `the host sits still: folded or checked after ${secs.toFixed(1)} s; ${delta(r)}`];
  },
  'net-guest-crash': async (r) => {
    await pair(r, 'P', 3);
    await play(r, 'call', 'call', 9999, 1);
    const s = await r.host.until((x) => x.actor === 2 && x.street > 0, 40000, 'the guest\'s turn after the flop');
    await r.guest.kill();
    await r.host.do('policy', { name: 'call' });
    const h = await r.host.until(over, 60000, 'the host playing on');
    const bad = [];
    if (r.host.saved() - START !== h.stacks[0] - 20) bad.push(`host ${r.host.saved()}`);
    const held = [r.guest.saved(), r.guest.held()];
    await r.host.do('click', { id: 'back' });
    await sleep(6000);
    r.guest.start(r.relay.url);
    const g = await r.guest.until((x) => x.up && x.rows.every((q) => q.state === 'closed'), 40000, 'the guest\'s hand being settled');
    if (r.guest.saved() - START !== h.stacks[2] - 20 || !g.audit) bad.push(`guest ${r.guest.saved() - START}, table ${h.stacks[2] - 20}`);
    await sleep(500);
    const row = (await r.host.do('state')).rows.pop();
    if (row.owed) bad.push('the host still keeps the account');
    return [bad.join('; '), `guest killed on the flop with ${s.paid} in (save ${held[0]}, ${held[1]} held): the host plays on to ${h.stacks}; the guest starts again, asks, and is settled from the host's account: ${delta(r)} ("${g.note}")`];
  },
  'net-host-crash': async (r) => {
    await pair(r, 'P', 3);
    await play(r, 'call', 'call', 9999, 1);
    const s = await r.host.until((x) => x.actor === 2 && x.street > 0, 40000, 'the flop');
    await r.guest.until((x) => x.seq === s.seq, 5000, 'the flop');
    await r.host.kill();
    const g = await r.guest.until((x) => x.mode === 'lobby', 40000, 'the guest\'s end');
    const bad = [must(r, -20, -s.paid[2])];
    const mid = `${delta(r)}, ${r.host.held()} and ${r.guest.held()} held`;
    // The guest's game is closed as well, and opened again first: it must not settle by itself.
    await r.guest.kill();
    r.guest.start(r.relay.url);
    await r.guest.until((x) => x.up, 40000, 'the relay');
    await sleep(4000);
    bad.push(must(r, -20, -s.paid[2]));
    r.host.start(r.relay.url);
    const h = await r.host.until((x) => x.up && x.rows.every((q) => q.state === 'closed'), 40000, 'the host\'s hand being closed');
    const g2 = await r.guest.until((x) => x.rows.every((q) => q.state === 'closed'), 20000, 'the guest\'s hand being settled');
    const [hr, gr] = [h.rows.pop(), g2.rows.pop()];
    // Folded host, everybody else as they stood: what the two and the villagers have is still 80.
    const got = [r.host.saved() - START, r.guest.saved() - START];
    if (got[0] !== -s.paid[0]) bad.push(`the host left and should have folded: ${got[0]}, had ${s.paid[0]} in`);
    if (got[0] !== hr.back + hr.pay - 20 || got[1] !== gr.back + gr.pay - 20 || got[1] < -s.paid[2] || got[1] > s.pot - s.paid[2]) bad.push(`rows and purses differ: ${got}`);
    if (!h.audit || !g2.audit) bad.push('a book does not add up');
    return [bad.filter(Boolean).join('; '), `host killed on the flop with ${s.paid} in ("${g.note}"; ${mid}). The guest restarts: still held. The host restarts: their seat is folded, the board run out, both settle once: ${delta(r)}`];
  },
  'net-reload-dodge': async (r) => {
    // The guest is all in and has as good as lost: they reload before the last cards, then ask for the seat again.
    const { seed } = await seedFor(r, { guest: 'allin', want: 'host', turns: 1, showdown: true });
    await pair(r, 'P', seed);
    await play(r, 'call', 'allin', 1);
    const s = await r.guest.until((x) => x.stacks[2] === 0, 30000, 'the all in');
    await r.guest.kill();
    const kept = r.guest.saved();
    r.guest.start(r.relay.url);
    await r.guest.until((x) => x.up, 40000, 'the relay');
    const g = await r.guest.do('click', { id: 'join', code: r.code });
    await sleep(3000);
    const g2 = await r.guest.do('state');
    await r.host.do('policy', { name: 'call' });
    await r.host.until((x) => x.mode === 'lobby' || over(x), 40000, 'the host\'s end').catch(() => {});
    const h = await r.host.do('state');
    const bad = [];
    if (kept !== START - 20) bad.push(`the guest's all in was not in the save: ${kept}`);
    if (g2.mode !== 'invite') bad.push(`the reloaded guest sits at a table again: ${g2.mode}`);
    return [bad.join('; '), `guest all in for ${s.paid[2]}, reloads: the 20 stay lost, the old code does not seat them again (${g.mode}); the host, who was winning, ${over(h) ? 'was paid' : 'is not paid'}: ${delta(r)}`];
  },
  'net-walkout': async (r) => {
    // The host is all in. The guest, with 2 in the pot, does not fold: they close the window.
    const { seed } = await seedFor(r, { host: 'allin', guest: 'fold', want: 'host', turns: 1 });
    await pair(r, 'P', seed);
    await play(r, 'allin', 'none');
    const s = await r.host.until((x) => x.actor === 2 && x.stacks[0] === 0, 30000, 'the guest facing the all in');
    await r.guest.kill();
    const h = await r.host.until((x) => x.mode === 'lobby' || over(x), 40000, 'the host\'s end');
    const [a, b] = [r.host.saved() - START, r.guest.saved() - START];
    return [a < 0 ? `a fold would have given the host at least the pot of ${s.pot}; closing the window instead costs the guest the same ${-b} and the host all ${-a} (documented as "may be lost", but it is a weapon)` : '', `the host is not robbed by a walk-out: ${delta(r)} (${h.mode})`];
  },
  'net-reconnect': async (r) => {
    await pair(r, 'P', 3);
    await play(r, 'call', 'call', 1, 1);
    await r.host.until((x) => x.street > 0, 40000, 'the flop');
    const port = r.relay.port;
    await r.relay.close();
    await sleep(4000);
    await r.relay.open(port);
    await r.guest.until((x) => x.up, 15000, 'the relay again');
    await play(r);
    const { h, g } = await finish(r);
    return [square(r, h, g), `the relay is gone 4 s in the middle of a hand: both come back and it squares; ${delta(r)}`];
  },
  'net-long-drop': async (r) => {
    await pair(r, 'P', 3);
    await play(r, 'call', 'call', 9999, 1);
    const s = await r.host.until((x) => x.actor === 2 && x.street > 0, 40000, 'the flop');
    await r.guest.until((x) => x.seq === s.seq, 5000, 'the flop');
    r.relay.rule = () => 'drop';
    await r.host.do('policy', { name: 'call' });
    const h = await r.host.until(over, 60000, 'the host playing on');
    await r.guest.until((x) => x.mode === 'lobby', 30000, 'the guest\'s end');
    const mid = [r.guest.saved() - START, r.guest.held()];
    await r.host.do('click', { id: 'back' });
    r.relay.rule = null;
    await r.guest.until((x) => x.rows.every((q) => q.state === 'closed'), 20000, 'the guest\'s hand being settled');
    return [must(r, h.stacks[0] - 20, h.stacks[2] - 20), `the line is gone past 16 s: the guest has ${mid[0]} with ${mid[1]} held, the host plays on; the line comes back and the guest is settled: ${delta(r)}, table ${h.stacks}`];
  },
  'net-hidden-tab': async (r) => {
    // A browser stops the game while its tab is hidden: here the guest's process is stopped for 20 s (reading a message).
    await pair(r, 'P', 3);
    await play(r, 'call', 'call', 9999, 1);
    await r.host.until((x) => x.actor === 2 && x.street > 0, 40000, 'the flop');
    r.guest.proc.kill('SIGSTOP');
    await sleep(20000);
    await r.host.do('policy', { name: 'call' });
    const h = await r.host.until(over, 60000, 'the host playing on');
    r.guest.proc.kill('SIGCONT');
    await r.host.do('click', { id: 'back' });
    await r.guest.until((x) => x.mode === 'lobby' && x.rows.every((q) => q.state === 'closed'), 30000, 'the guest\'s hand being settled');
    return [must(r, h.stacks[0] - 20, h.stacks[2] - 20), `guest looks at another tab for 20 s: folded after 16 s, before the 30 s turn is up, and settled when back: ${delta(r)}`];
  },
  'net-lost-win': async (r) => {
    // The guest wins; the host's machine dies as the last cards leave it. It is opened again later.
    const { seed, stacks } = await seedFor(r, { want: 'guest', turns: 2, showdown: true });
    await pair(r, 'P', seed);
    r.relay.rule = (m) => (m.op === 'cards' && m.street === 4 ? 'drop' : '');
    await play(r);
    await r.host.until(over, 90000, 'the end');
    await r.host.kill();
    await r.guest.until((x) => x.mode === 'lobby', 30000, 'the guest\'s end');
    const mid = r.guest.saved() - START;
    r.host.start(r.relay.url);
    await r.guest.until((x) => x.rows.every((q) => q.state === 'closed'), 40000, 'the guest\'s win');
    // The account is asked for once more, and every message of the evening sent again.
    for (const m of r.relay.msgs()) r.relay.put(m.to, m);
    await sleep(1500);
    return [must(r, stacks[0] - 20, stacks[2] - 20), `the last cards are lost with the host: guest ${fmt(mid)} until the host is back, then ${delta(r)}, table ${stacks}; the whole evening's messages sent again move nothing`];
  },
  'net-host-reload-win': async (r) => {
    // The host has won and is paid; can they have it twice by starting again?
    const { seed } = await seedFor(r, { want: 'host', turns: 1 });
    await pair(r, 'P', seed);
    await play(r);
    const { h } = await finish(r);
    const won = r.host.saved();
    await r.host.kill();
    r.host.start(r.relay.url);
    const s = await r.host.until((x) => x.up, 40000, 'the relay');
    for (const m of r.relay.msgs()) r.relay.put(m.to, m);
    await sleep(1500);
    return [r.host.saved() !== won || s.gold !== won ? `${won} became ${r.host.saved()}` : '', `won ${fmt(h.stacks[0] - 20)}, killed, started again with the round's messages replayed: still ${fmt(won - START)}`];
  },
  'net-buy-in': async (r) => {
    // 20 garlic exactly sits down; 19 does not, on either side.
    const h = await r.host.do('click', { id: 'host' });
    const g = await r.guest.do('click', { id: 'join', code: h.invite });
    return [h.mode !== 'invite' || g.mode !== 'lobby' ? `${h.mode} ${g.mode}` : '', `host with 20 may invite, guest with 19 may not join ("${g.note}")`];
  },
  'wheel-shared': async (r) => {
    const bad = [];
    const seen = [];
    for (const n of [32, 26, 0]) { // red, black, zero
      const was = [r.host.saved(), r.guest.saved()];
      await r.host.do('pocket', { n });
      await pair(r, 'R');
      await r.host.do('bet', { on: 'RED', times: 3 });
      await r.guest.do('bet', { on: 'BLACK', times: 5 });
      await r.guest.do('wheel', { button: 3, times: 4 }); // SPIN pressed four times
      const mid = await r.guest.do('state');
      if (mid.shared !== -1 || r.guest.saved() !== was[1] - 5) bad.push('one player alone spun, or the locked slips were not set aside once');
      await r.host.do('wheel', { button: 3, times: 4 });
      await r.host.until((s) => s.shared === n && !s.spinning, 15000, 'the ball');
      const g = await r.guest.until((s) => s.shared === n && !s.spinning, 15000, 'the ball');
      await r.host.until((s) => s.confirmed, 5000, 'the receipt');
      const got = [r.host.saved() - was[0], r.guest.saved() - was[1]];
      const want = [n === 32 ? 3 : -3, n === 26 ? 5 : -5];
      if (`${got}` !== `${want}`) bad.push(`pocket ${n}: ${got}, wanted ${want}`);
      seen.push(`${n}: ${got.map(fmt)}`);
      if (n === 32) { // the ball lands again for both: must not pay again
        for (const m of r.relay.msgs()) r.relay.put(m.to, m);
        await sleep(800);
        if (r.guest.saved() !== was[1] + want[1]) bad.push('a second landing paid again');
      }
      await r.host.do('click', { id: 'back' });
      const s = await r.guest.do('click', { id: 'back' });
      if (s.mode !== 'lobby') await r.guest.until((x) => x.mode === 'lobby', 5000, 'the lobby');
    }
    return [bad.join('; '), `both lock, SPIN pressed four times, 3 on red against 5 on black: ${seen.join('; ')}`];
  },
  'wheel-guest-leaves': async (r) => {
    await r.host.do('pocket', { n: 32 });
    await pair(r, 'R');
    await r.host.do('bet', { on: 'RED', times: 5 });
    await r.host.do('wheel', { button: 3 });
    await r.guest.do('bet', { on: 'BLACK', times: 5 });
    await r.guest.kill();
    const h = await r.host.until((s) => s.mode === 'lobby', 30000, 'the host\'s end');
    return [must(r, 0, 0), `guest killed with the host locked: slips go back, ${delta(r)} ("${h.note}")`];
  },
  'wheel-reload-spin': async (r) => {
    await r.host.do('pocket', { n: 32 });
    await pair(r, 'R');
    await r.host.do('bet', { on: 'RED', times: 5 });
    await r.guest.do('bet', { on: 'RED', times: 5 });
    await r.host.do('wheel', { button: 3 });
    const locked = r.host.saved() - START;
    await r.guest.do('wheel', { button: 3 });
    await r.guest.until((s) => s.shared === 32, 8000, 'the landing');
    await r.guest.kill();
    await r.host.until((s) => !s.spinning && s.shared === 32, 15000, 'the ball');
    return [must(r, 5, 5) || (locked !== -5 ? `locked with ${locked}` : ''), 'the stake leaves the purse at SPIN; the win is paid although the window closed while the ball ran'];
  },
  'wheel-host-crash': async (r) => {
    // Locked with nobody to spin for: each side's stake comes back, once, whichever of them is killed.
    await pair(r, 'R');
    await r.guest.do('bet', { on: 'RED', times: 7 });
    await r.guest.do('wheel', { button: 3 });
    const held = [r.guest.saved(), r.guest.held()];
    await r.host.kill();
    await r.guest.kill();
    await sleep(7000);
    r.guest.start(r.relay.url);
    const g = await r.guest.until((x) => x.up && x.rows.every((q) => q.state === 'closed'), 40000, 'the stake coming back');
    return [must(r, 0, 0) || (`${held}` !== '93,7' ? `held ${held}` : ''), `guest locked with 7, both games killed: ${held[0]} in the save and 7 held; at the next start ${r.guest.saved()} ("${g.note}")`];
  },
  'wheel-promise': async (r) => {
    // A host who sees the slips and names another pocket: the secret does not fit the promise made before the guest's number was known.
    await pair(r, 'R');
    r.relay.rule = (m) => (m.op === 'land' ? 'drop' : '');
    await r.guest.do('bet', { on: 'RED', times: 5 });
    await r.host.do('bet', { on: 'RED', times: 1 });
    await r.guest.do('wheel', { button: 3 });
    r.relay.put(GUEST, { k: 'house09', op: 'land', secret: 'e'.repeat(32), code: r.code, ticket: ticket(r), from: HOST });
    const g = await r.guest.until((s) => s.mode === 'lobby', 8000, 'the refusal');
    return [must(r, 0, 0), `another secret is refused, the stake is back: "${g.note}"`];
  },
  'wheel-lost-landing': async (r) => {
    await r.host.do('pocket', { n: 32 });
    await pair(r, 'R');
    r.relay.rule = (m) => (m.op === 'land' ? 'drop' : '');
    await r.host.do('bet', { on: 'RED', times: 5 });
    await r.guest.do('bet', { on: 'BLACK', times: 5 });
    await r.guest.do('wheel', { button: 3 });
    await r.host.do('wheel', { button: 3 });
    await r.host.until((s) => s.shared === 32 && !s.spinning, 15000, 'the ball');
    await r.host.kill();
    const g = await r.guest.until((s) => s.mode === 'lobby', 90000, 'the guest\'s end');
    return [must(r, 5, 0), `the host's ball lands, the guest never hears it: host ${fmt(r.host.saved() - START)}, guest's slips go back (a guest whose client drops "land" when it loses never loses) ("${g.note}")`];
  },
};
const GOLD = { 'net-buy-in': [20, 19] };
// These play on the engine players have (the export template). It does not stop at a script error as the editor's does:
// a comparison of a number with a text gives nothing, and the script goes on.
const SHIPPED = ['net-no-code', 'net-shipped-engine'];
const shipped = () => { const bin = template(); fs.chmodSync(bin, 0o755); return bin; };
const template = () => execFileSync('python3', ['-c', "import sys; sys.path.insert(0, sys.argv[1]); sys.argv = ['x', '--update-url=']\nimport desktop\nprint(desktop.template('linux'))", path.join(ROOT, 'tools')], { encoding: 'utf8' }).trim().split('\n').pop();

const ticket = (r) => r.relay.msgs().filter((m) => m.ticket).pop().ticket;
const must = (r, h, g) => (r.host.saved() - START !== h || r.guest.saved() - START !== g ? `${delta(r)}, wanted ${fmt(h)} and ${fmt(g)}` : '');

async function net(which) {
  for (const id of which) {
    for (let go = 1; go <= 2; go++) {
      let r;
      let out;
      try {
        r = await room(`${id}-${go}`, { gold: GOLD[id], engine: SHIPPED.includes(id) ? shipped() : undefined });
        out = await CASES[id](r);
        const errs = id === 'net-malformed-wire' ? [] : [...r.host.errors(), ...r.guest.errors()];
        if (!out[0] && errs.length && id !== 'net-oversized') out = [`errors: ${errs.slice(0, 2).join('; ')}`, out[1]];
      } catch (e) { out = [`harness: ${e.message.slice(0, 500)}`, '']; }
      if (r) await closeRoom(id, r);
      if (out[0] && go === 1) continue; // once more before it is believed
      report(id, out[0], out[1]);
      break;
    }
  }
}

// ---------------------------------------------------------------- rules and saves

function godot(pack, script, dir, extra = []) {
  fs.mkdirSync(dir, { recursive: true });
  const p = spawnSync(GODOT, ['--headless', '--audio-driver', 'Dummy', ...pack, '-s', script, '--', '--offline', ...extra], { cwd: dir, env: { ...process.env, XDG_DATA_HOME: path.join(dir, 'data') }, encoding: 'utf8', timeout: 300000 });
  return p.stdout + p.stderr;
}

function rules() {
  const run = () => godot(['--main-pack', PACK], 'res://scripts/qa_rules.gd', path.join(TMP, 'rules'));
  const out = run();
  let n = 0;
  for (const m of out.matchAll(/^CASE (PASS|FAIL) (\S+) \| (.*)$/gm)) { report(m[2], m[1] === 'FAIL' ? m[3] : '', m[1] === 'FAIL' ? '' : m[3]); n++; }
  const errs = out.split('\n').filter((l) => /SCRIPT ERROR|Parse Error/.test(l));
  report('rules-ran', n < 15 || errs.length ? `${n} cases, ${errs.slice(0, 2).join('; ')}` : '', `${n} rules cases, no script error`);
  const seeds = [out, run()].map((o) => (/WHEELSEED (\S+)/.exec(o) || [])[1]);
  report('wheel-seed', seeds[0] === seeds[1] ? 'every start of the game spins the same pockets' : '', 'two starts of the game have two different wheels: the pockets cannot be written down');
}

function robot(part, script, least) {
  const out = godot(['--main-pack', PACK], `res://scripts/${script}.gd`, path.join(TMP, part));
  let n = 0;
  for (const m of out.matchAll(/^BELL .*$/gm)) console.log(`      ${m[0]}`);
  for (const m of out.matchAll(/^CASE (PASS|FAIL) (\S+) \| (.*)$/gm)) { report(m[2], m[1] === 'FAIL' ? m[3] : '', m[1] === 'FAIL' ? '' : m[3]); n++; }
  const errs = out.split('\n').filter((l) => /SCRIPT ERROR|Parse Error/.test(l));
  report(`${part}-ran`, n < least || errs.length ? `${n} cases, ${errs.slice(0, 2).join('; ')}` : '', `${n} ${part} cases, no script error`);
}

function profile(dir, save) {
  const user = path.join(dir, 'data/godot/app_userdata/BONSAI BADMEN 44');
  fs.rmSync(dir, { recursive: true, force: true });
  fs.mkdirSync(user, { recursive: true });
  fs.writeFileSync(path.join(user, 'save.json'), typeof save === 'string' ? save : JSON.stringify(save));
  return path.join(user, 'save.json');
}

async function saves() {
  // Every old save, loaded and saved by this build.
  const bad = [];
  const fx = path.join(ROOT, 'tools/fixtures');
  const list = fs.readdirSync(fx).filter((f) => /^(old|played)-.*\.json$/.test(f));
  for (const f of list) {
    const dir = path.join(TMP, 'fixture');
    profile(dir, fs.readFileSync(path.join(fx, f), 'utf8'));
    const m = /^SAVE (\{.*)$/m.exec(godot(['--main-pack', PACK], 'res://scripts/qa_save.gd', dir));
    const s = m && JSON.parse(m[1]);
    if (!s || s.gold !== s.was || s.now !== s.was || s.lost.length || !s.bag || s.kept_bad) bad.push(`${f}: ${m ? m[1] : 'no answer'}`);
  }
  report('save-old-here', bad.join('; '), `${list.length} old saves of tools/fixtures load here with every key, the bag and the garlic as they were`);

  // A save written by the house, loaded by the build before it.
  const ref = process.env.OLD_REF || 'origin/main';
  const dir = path.join(TMP, 'housesave');
  let r;
  let out = ['', ''];
  try {
    r = await room('house-save');
    await r.host.do('deal', { seed: 3 });
    await r.host.do('click', { id: 'solo' });
    await r.host.do('policy', { name: 'call' });
    const h = await r.host.until(over, 60000, 'the end');
    const text = fs.readFileSync(path.join(r.host.user, 'save.json'), 'utf8');
    if (JSON.parse(text).gold !== START + h.stacks[0] - 20) out[0] = `solo hand: save ${JSON.parse(text).gold}, table ${h.stacks[0] - 20}`;
    const old = path.join(TMP, 'oldbuild');
    fs.mkdirSync(old, { recursive: true });
    execFileSync('bash', ['-c', `git -C "${ROOT}" archive ${ref} game/scripts game/data game/project.godot game/.godot | tar -x -C "${old}"`]);
    if (fs.existsSync(path.join(old, 'game/scripts/lantern_house.gd'))) throw new Error(`${ref} already has the Lantern House: name an older build in OLD_REF`);
    // The question is run.gd's alone: no autoload, so nothing asks for the art the archive left out.
    const project = path.join(old, 'game/project.godot');
    fs.writeFileSync(project, fs.readFileSync(project, 'utf8'));
    fs.copyFileSync(path.join(__dirname, 'qa_save.gd'), path.join(old, 'game/qa_save.gd'));
    profile(dir, text);
    const said = godot(['--path', path.join(old, 'game')], 'res://qa_save.gd', dir);
    const m = /^SAVE (\{.*)$/m.exec(said);
    const s = m && JSON.parse(m[1]);
    if (!s || s.gold !== s.was || s.now !== s.was || !s.worn || !s.bag || s.kept_bad || s.lost.length) out[0] = m ? m[1] : `no answer: ${said.slice(-500)}`;
    out[1] = `a save written by a solo hand (${START} to ${s && s.gold}) loads and saves in ${ref} (no Lantern House) with nothing lost`;
  } catch (e) { out[0] = `harness: ${e.message.slice(0, 500)}`; }
  if (r) await closeRoom('house-save', r);
  report('save-new-in-old', out[0], out[1]);

  // One person, solo: stop the game at the worst moment.
  for (const [id, how] of [['solo-kill-allin', 'allin'], ['solo-kill-call', 'call']]) {
    out = ['', ''];
    try {
      r = await room(id);
      const { seed } = (await r.host.do('find', { host: how, guest: 'call', want: 'guest', turns: 0 })).extra;
      await r.host.do('deal', { seed });
      await r.host.do('click', { id: 'solo' });
      const first = await r.host.until((s) => s.actor === 0, 20000, 'the turn');
      await r.host.do('policy', { name: how, limit: 1 });
      await sleep(100);
      const s = await r.host.until((x) => x.seq > first.seq, 20000, 'the bet');
      const inPot = s.street === 4 ? 20 - s.stacks[0] : s.paid[0];
      await r.host.kill();
      const lost = START - r.host.saved();
      out = [lost < inPot ? `only ${lost} of ${inPot} paid` : '', `${how} for ${inPot} on a losing hand, then the window is closed: ${lost} is gone from the save, as a fold would cost`];
    } catch (e) { out = [`harness: ${e.message.slice(0, 500)}`, '']; }
    if (r) await closeRoom(id, r);
    report(id, out[0], out[1]);
  }

  // The save put back by hand, and a second window that was open all along: both undo a loss.
  out = ['', ''];
  try {
    r = await room('solo-two-windows');
    const twin = new Player('twin', HOST, path.join(TMP, 'solo-two-windows'));
    twin.user = r.host.user;
    fs.rmSync(path.join(twin.dir, 'data'), { recursive: true });
    fs.symlinkSync(path.join(r.host.dir, 'data'), path.join(twin.dir, 'data'));
    twin.start(r.relay.url);
    await twin.until((s) => s.up, 40000, 'the relay');
    await r.host.do('pocket', { n: 0 });
    await r.host.do('click', { id: 'wheel' });
    await r.host.do('bet', { on: 'RED', times: 50 });
    await r.host.do('wheel', { button: 3 });
    await r.host.until((s) => !s.spinning, 15000, 'the ball');
    const lost = r.host.saved();
    await twin.do('pocket', { n: 32 });
    await twin.do('click', { id: 'wheel' });
    await twin.do('bet', { on: 'RED' });
    await twin.do('wheel', { button: 3 });
    await twin.until((s) => !s.spinning, 15000, 'the ball');
    const now = r.host.saved();
    await twin.kill();
    out = [now > lost + 1 ? `one window loses 50 (save ${lost}); the other, opened before, wins 1 and writes ${now}: the loss is undone. The same trick keeps the better of any two results` : '', 'a second window cannot undo a loss'];
  } catch (e) { out = [`harness: ${e.message.slice(0, 500)}`, '']; }
  if (r) await closeRoom('solo-two-windows', r);
  report('solo-two-windows', out[0], out[1]);
}

// ----------------------------------------------------------------

async function main() {
  if (!fs.existsSync(GODOT)) { console.error(`no Godot at ${GODOT}: GODOT_BIN=$(tools/get_godot.sh DIR)`); process.exit(2); }
  execFileSync('python3', [path.join(__dirname, 'qa_pack.py'), PACK], { stdio: 'inherit' });
  const all = !names.length;
  const t = Date.now();
  if (all || parts.includes('rules')) rules();
  if (all || parts.includes('ledger')) robot('ledger', 'ledger_checks', 6);
  if (all || parts.includes('bell')) robot('bell', 'bell_trial', 1);
  const cases = Object.keys(CASES).filter((c) => all || parts.includes('net') || wanted.some((w) => c.startsWith(w)));
  await net(cases);
  if (all || parts.includes('saves')) await saves();
  if (all || parts.includes('browser')) for (const row of await require('./qa_browser.js').run()) report(...row);
  const failed = results.filter((x) => !x.ok);
  console.log(`\n${results.length - failed.length} passed, ${failed.length} failed in ${((Date.now() - t) / 1000).toFixed(0)} s${failed.length ? `: ${failed.map((f) => f.id).join(', ')}` : ''}`);
  return failed.length ? 1 : 0;
}

const clean = () => { for (const p of live) p.kill('SIGKILL'); fs.rmSync(TMP, { recursive: true, force: true }); };
process.on('SIGINT', () => { clean(); process.exit(130); });
main().then((code) => { clean(); process.exit(code); }, (e) => { console.error(e); clean(); process.exit(1); });

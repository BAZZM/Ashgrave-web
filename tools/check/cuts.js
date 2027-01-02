'use strict';

// Two people in a sealed realm, and a raid cut off in the middle (docs/p15/realm.md), with the server and the tools of tools/check/war.js.
// What a real game does here is pressed for it as input events by game/scripts/realm_hand_bot.gd; where only the server's side of it is
// looked at, a player is a bare line that speaks as a game does.
module.exports = function register({ Line, crypto, fs, known, nap, native, path, same, scenario }) {
  const KEY = { C: 67, E: 69 };
  const read = (f) => JSON.parse(fs.readFileSync(f, 'utf8'));
  const over = async (p) => { p.kill('SIGKILL'); await p.over; };
  const until = async (test, ms = 10000) => { for (const t = Date.now(); Date.now() - t < ms; await nap(60)) { const v = await test(); if (v) return v; } return test(); };
  const add = (to, goods, sign = 1) => { for (const k of Object.keys(goods || {})) { to[k] = (to[k] || 0) + goods[k] * sign; if (!to[k]) delete to[k]; } return to; };
  const sorted = (o) => JSON.stringify(Object.fromEntries(Object.entries(o).sort()));

  // Everything there is in a realm's save: in bags, in hands, owed, on the ground and in vaults.
  const everything = (d) => {
    const all = {};
    for (const r of Object.values(d.ledger || {})) add(all, r.bag);
    for (const f of Object.values(d.folk)) { add(all, f.carry); add(all, (f.owe || {}).goods); }
    for (const p of d.piles) add(all, p.goods);
    for (const c of Object.values(d.clans)) add(all, c.vault.items);
    return sorted(all);
  };

  // A real game with somebody's hand on it. The same name again is the same player.
  let launched = 0;
  async function hand({ dir, port, run }, name) {
    const words = path.join(dir, `${name}-${++launched}.words`);
    fs.writeFileSync(words, '');
    const p = run(name, ['--', '--autoplay=gather', '--start=raid', '--offline', `--war-at=127.0.0.1:${port}`, '--war-bot=x', `--war-words=${words}`]);
    let n = 0;
    const g = { p, name };
    g.story = '';
    await p.says(/WARO x save=(.+)/, 90000);
    g.story = ((p.text.match(/^WARO x save=(.+)$/m) || [])[1] || '').trim();
    g.before = g.story ? fs.readFileSync(g.story) : null;
    g.do = async (...w) => {
      const k = ++n;
      fs.appendFileSync(words, `${JSON.stringify(w)}\n`);
      await p.says(new RegExp(`^WARO x did ${k} .*\\n`, 'm'), 100000);
      const m = p.text.match(new RegExp(`^WARO x did ${k} (.*)$`, 'm'));
      return m ? JSON.parse(m[1]) : { ok: false, gone: true, text: p.text.slice(-300) };
    };
    g.see = (test, ms = 15000) => until(async () => { const s = await g.do('state'); return s.gone || test(s) ? s : undefined; }, ms).then(async (s) => s || g.do('state'));
    g.kept = () => g.before && g.before.length > 100 && Buffer.compare(g.before, fs.readFileSync(g.story)) === 0;
    g.comeIn = async (how = 'tap') => {
      await g.do(how, 'look_in');
      await g.do(how, 'COME IN');
      return g.see((s) => s.in && Object.keys(s.bag).length > 0, 30000);
    };
    return g;
  }

  // ---- Exchanges, by the buttons alone
  scenario('war-swap', 'two real games trade in a sealed war by the buttons of the exchange page alone, one with taps and one with the arrows and Enter: an offer is seen on the other side and accepted, and both bags change once by the host\'s arithmetic; declined; more than is owned; both at once; a double tap; the line dropped between offer and accept, on either side; the server killed at three points of an accept and started again; the same numbers said again; each game\'s story save is byte for byte what it was', async () => native(async (kit) => {
    const { dir, port, host, need, notes } = kit;
    const save = path.join(dir, 'sealed.json');
    let h = await host('sealed.json', ['--sealed', '--fresh']);
    const a = await hand(kit, 'maker');
    const b = await hand(kit, 'taker');
    const inA = await a.comeIn('tap');
    const inB = await b.comeIn('keys');
    need('both are in, one by taps and one by the keyboard', inA.in && inB.in && inA.me !== inB.me, [inA.state, inB.state]);
    const [A, B] = [inA.me, inB.me];
    const first = { ...inA.bag };
    const bags = () => { const l = read(save).ledger; return [l[A].bag, l[B].bag]; };
    const want = { [A]: { ...first }, [B]: { ...first } };
    // Both games and the server's disk have what the sum says, and no other.
    const agree = async (what, more = '') => {
      const sa = await a.see((s) => sorted(s.bag) === sorted(want[A]) && s.wait === 0, 8000);
      const sb = await b.see((s) => sorted(s.bag) === sorted(want[B]) && s.wait === 0, 8000);
      const [da, db] = bags();
      if (sa.gone || sb.gone) throw new Error(`a game is gone: ${a.p.text.slice(-300)} ${b.p.text.slice(-300)}`);
      need(what, [sa.bag, da].every((g) => sorted(g) === sorted(want[A])) && [sb.bag, db].every((g) => sorted(g) === sorted(want[B])), `${more} ${JSON.stringify([sa.bag, sb.bag])}`);
    };
    const swap = (give, n, get, to, maker = A, taker = B) => { add(want[maker], { [give]: -n, [get]: to }); add(want[taker], { [give]: n, [get]: -to }); };
    // The draft as the page shows it, set with its own buttons.
    const draft = async (g, how, give, n, get, to) => {
      let s = await g.do('state');
      if (!s.barter) { await g.do(how, 'exchange'); s = await g.see((x) => x.barter && x.buttons.length > 3, 8000); }
      for (let i = 0; i < 120 && !same(s.draft, [give, n, get, to]); i++) {
        const [dg, dn, dw, dt] = s.draft;
        const step = Math.abs(dn - n) >= 10 || Math.abs(dt - to) >= 10 ? 10 : 1;
        if (dg !== give) await g.do(how, 'give');
        else if (dw !== get) await g.do(how, 'want');
        else if (s.step !== step) await g.do(how, 'step');
        else if (Math.abs(dn - n) >= step) await g.do(how, dn < n ? 'give+' : 'give-');
        else await g.do(how, dt < to ? 'want+' : 'want-');
        s = await g.see((x) => x.buttons.length > 3, 4000);
      }
      return s.draft;
    };
    const offer = async (g, how, ...terms) => {
      const d = await draft(g, how, ...terms);
      const sent = await g.do(how, 'send');
      const s = await g.see((x) => x.offers.length === 1 && x.wait === 0, 8000);
      return { ok: same(d, terms) && sent.ok && s.offers.length === 1, d, s };
    };
    const open = async (g, how) => { const s = await g.do('state'); if (!s.barter) await g.do(how, 'exchange'); };
    const none = (g) => g.see((s) => s.offers.length === 0 && s.wait === 0, 8000).then((s) => s.offers.length === 0);

    // 1. Offered, seen, accepted.
    await a.see((s) => s.traders.length === 1);
    let o = await offer(a, 'tap', 'oak_log', 3, 'iron_ore', 2);
    need('an offer is made with taps', o.ok, [o.d, o.s.offers]);
    let s = await b.see((x) => x.offers.length === 1);
    need('the host announces it to the other side', s.offers.length === 1 && sorted(s.offers[0]) === sorted({ maker: A, who: B, seq: 1, id: 'oak_log', key: 'iron_ore', n: 3, to: 2 }), s.offers);
    await agree('nothing has moved by an offer');
    await open(b, 'keys');
    let r = [await b.do('keys', 'review'), await b.do('keys', 'accept')];
    swap('oak_log', 3, 'iron_ore', 2);
    need('reviewed and accepted with the keyboard', r.every((x) => x.ok), r.map((x) => x.buttons));
    await agree('both bags changed once, by the host\'s arithmetic');

    // 2. Declined.
    o = await offer(a, 'tap', 'oak_log', 5, 'copper_ore', 1);
    await b.see((x) => x.offers.length === 1);
    r = await b.do('keys', 'decline');
    need('the other side declines, and it is gone for both', o.ok && r.ok && await none(a) && await none(b), [o.ok, r.ok]);
    await agree('nothing moved by it');
    // ...and withdrawn by its maker.
    o = await offer(a, 'tap', 'oak_log', 5, 'copper_ore', 1);
    r = await a.do('tap', 'cancel');
    need('its maker takes one back', o.ok && r.ok && await none(a) && await none(b));
    await agree('nothing moved by that either');

    // 3. More than is owned.
    const d = await draft(a, 'tap', 'iron_ore', 11, 'oak_log', 1);
    s = await a.see((x) => x.blocked !== '', 4000);
    need('more than is owned cannot be sent from the page', same(d, ['iron_ore', 11, 'oak_log', 1]) && !s.buttons.includes('send') && /^Gather goods/.test(s.blocked), [d, s.blocked]);
    const c = await known(port, crypto.randomBytes(16).toString('hex'), 'hi');
    const beat = setInterval(() => c.say({ k: 'p', t: 1 }), 2000);
    const ask = async (l, seq, order) => { const from = l.got.length; await l.say({ k: 't', realm: l.realm, seq, c: order }); return l.hears((m) => m.k === 'r' && m.seq === seq && l.got.indexOf(m) >= from); };
    const rich = await ask(c, 1, { do: 'offer_exchange', who: B, id: 'oak_log', n: 5000, key: 'iron_ore', to: 1 });
    const far = await ask(c, 2, { do: 'decline_exchange', who: A, i: 1 });
    need('nor past the page: the host refuses it, and a stranger\'s no to somebody else\'s offer', rich && !rich.ok && /do not carry/.test(rich.why) && far && !far.ok, [rich && rich.why, far && far.why]);
    clearInterval(beat);
    c.close();
    o = await offer(a, 'tap', 'iron_ore', 1, 'oak_log', 64);
    s = await b.see((x) => x.offers.length === 1 && x.buttons.length > 0);
    need('one asking more than the other has can be declined and nothing else', o.ok && s.bag.oak_log < 64 && !s.buttons.includes('review') && s.buttons.includes('decline') && /too little/.test(s.blocked), [o.d, s.buttons, s.blocked]);
    r = await b.do('keys', 'decline');
    need('and is', r.ok && await none(a));
    await agree('nothing moved by any of it');

    // 4. Both at once: each offers, the host takes the first; then an accept against a withdrawal; then a double tap.
    await draft(a, 'tap', 'oak_log', 2, 'copper_ore', 1);
    await draft(b, 'tap', 'copper_ore', 2, 'marigold', 1);
    await Promise.all([a.do('tap', 'send'), b.do('tap', 'send')]);
    const both = [await a.see((x) => x.wait === 0 && x.offers.length === 1), await b.see((x) => x.wait === 0 && x.offers.length === 1)];
    const won = both[0].offers[0] || {};
    const ends = both.map((x) => (x.got[x.got.length - 1] || {}).ok);
    need('two offers to each other at once: one stands, one is refused', same(both[0].offers, both[1].offers) && ends.filter((x) => x).length === 1, [ends, won]);
    const [taker, maker] = won.maker === A ? [b, a] : [a, b];
    await taker.do('tap', 'review');
    await Promise.all([taker.do('tap', 'accept'), maker.do('tap', 'cancel')]);
    await Promise.all([none(a), none(b)]);
    const book = read(save).ledger;
    const met = Object.values(book[won.who].got).pop();
    const took = met.ok && met.bag[won.id] === won.n && met.bag[won.key] === -won.to;
    const back = Object.values(book[won.maker].got).pop();
    if (took) swap(won.id, won.n, won.key, won.to, won.maker, won.who);
    need('accepted and withdrawn at once: one of the two is done', took !== (back.ok === true), [took, back]);
    await agree(`both bags say the same (${took ? 'it was accepted' : 'it was withdrawn'})`);
    o = await offer(a, 'tap', 'oak_log', 4, 'marigold', 1);
    await b.see((x) => x.offers.length === 1);
    await b.do('tap', 'review');
    r = await b.do('twice', 'accept');
    swap('oak_log', 4, 'marigold', 1);
    await none(b);
    await agree('a double tap on ACCEPT swaps once', `${o.ok} ${r.ok}`);

    // 5. The line drops between offer and accept, once on each side.
    for (const [who, other, name] of [[b, a, 'whoever it was made to'], [a, b, 'its maker']]) {
      o = await offer(a, 'tap', 'oak_log', 6, 'iron_ore', 1);
      await b.see((x) => x.offers.length === 1);
      await b.do('tap', 'review');
      await b.see((x) => x.buttons.includes('accept'), 4000);
      await who.do('cut', 2);
      const gone = await none(other);
      r = who === a ? await b.do('tap', 'accept') : { ok: false };
      const again = await who.see((x) => x.in, 20000);
      await a.see((x) => x.traders.length === 1);
      await b.see((x) => x.traders.length === 1);
      need(`the line of ${name} drops: the offer is gone on both sides and there is no ACCEPT left`, o.ok && gone && again.in && !r.ok && await none(a) && await none(b), [o.ok, gone, again.in, r.ok]);
      await agree('nothing moved by it');
    }

    // 6. The server dies with an accept done and not saved, saved and not answered, and answered.
    for (const at of ['applied', 'saved', 'told']) {
      let sa = await a.do('state');
      let sb = await b.do('state');
      // The server dies at a number, whosever it is: it must not be one of the maker's.
      while (sa.next <= sb.next) { await offer(a, 'tap', 'oak_log', 1, 'iron_ore', 1); await a.do('tap', 'cancel'); await none(a); sa = await a.do('state'); }
      await over(h);
      h = await host('sealed.json', ['--sealed', `--die-at=${at}`, `--die-seq=${sb.next}`]);
      await a.see((x) => x.in && x.traders.length === 1, 20000);
      await b.see((x) => x.in && x.traders.length === 1, 20000);
      await open(a, 'tap');
      await open(b, 'keys');
      o = await offer(a, 'tap', 'oak_log', 7, 'copper_ore', 2);
      await b.see((x) => x.offers.length === 1);
      r = [await b.do('keys', 'review'), await b.do('keys', 'accept')];
      await Promise.race([h.over, nap(20000)]);
      const kept = read(save).ledger[B];
      need(`the server died at the accept, ${at}`, o.ok && r.every((x) => x.ok) && h.signalCode === 'SIGKILL' && kept.seq === (at === 'applied' ? sb.next - 1 : sb.next), [o.ok, h.signalCode, kept.seq, sb.next]);
      h = await host('sealed.json', ['--sealed']);
      await a.see((x) => x.in, 20000);
      sb = await b.see((x) => x.in && x.wait === 0, 20000);
      if (at !== 'applied') swap('oak_log', 7, 'copper_ore', 2);
      const end = sb.got[sb.got.length - 1] || {};
      need(`${at}: after the restart the accept has one end`, end.c && end.c.do === 'accept_exchange' && end.ok === (at !== 'applied') && await none(a) && await none(b), [end.ok, end.why]);
      await agree(at === 'applied' ? 'it was never done, for either' : 'it was done once, for both');
    }
    const last = (await b.do('state')).got.filter((g) => g.c.do === 'accept_exchange' && g.ok).pop();

    // 7. Home again, and the numbers said once more by somebody who has both keys.
    for (const g of [a, b]) {
      await g.do('tap', 'back');
      await g.do('tap', 'disconnect');
      const st = await g.do('story');
      need(`${g.name}: the story is what it was, in the game and on disk byte for byte`, st.ok && g.kept(), `${g.before.length} bytes ${JSON.stringify(st.story)} ${g.kept()}`);
      await g.do('quit');
      await Promise.race([g.p.over, nap(8000)]);
    }
    const keyOf = (g) => Object.values(read(path.join(path.dirname(g.story), 'realms.json')).realms)[0];
    const la = await known(port, keyOf(a), 'hi');
    const lb = await known(port, keyOf(b), 'hi');
    const was = JSON.stringify(bags());
    const made = Object.values(read(save).ledger[A].got).filter((g) => g.ok).pop();
    const two = [await ask(lb, last.n, last.c), await ask(lb, last.n, last.c)];
    need('the accept\'s number again brings the same receipt and nothing else', two.every((x) => x && x.ok) && same(two[0], two[1]) && JSON.stringify(bags()) === was, two[0]);
    const other = await ask(lb, last.n, { ...last.c, n: 50 });
    const offered = await ask(la, last.c.i, { do: 'offer_exchange', who: B, id: last.c.id, n: last.c.n, key: last.c.key, to: last.c.to });
    await nap(1500);
    const open2 = lb.got.filter((m) => m.k === 'glance').pop();
    need('the same number for other terms is refused; the offer\'s number again makes no new offer', other && !other.ok && offered && offered.ok && made && (!open2 || !(open2.offers || []).length) && JSON.stringify(bags()) === was, [other && other.why, offered && offered.ok]);
    la.close();
    lb.close();
    const rows = Object.values(read(save).ledger);
    const sum = {};
    for (const row of rows) add(sum, row.bag);
    const issued = {};
    for (const row of rows) { void row; add(issued, first); }
    need('all that was issued is there and no more', sorted(sum) === sorted(issued), sum);
    notes.push(`${read(save).ledger[A].seq} and ${read(save).ledger[B].seq} orders`);
  }), true);

  // ---- A raid cut off in the middle
  // A player as a bare line: says who they are, walks at a pace feet have, and asks with their hands.
  class Body {
    constructor(port, key, name, sealed) { Object.assign(this, { port, key, name, sealed, seq: 0, run: crypto.randomBytes(6).toString('hex') }); }

    async in() {
      if (this.sealed) {
        this.l = await known(this.port, this.key, 'hi', (m) => ({ ...m, name: this.name }));
      } else {
        this.l = new Line(this.port);
        await this.l.say({ k: 'hi', key: this.key, name: this.name, w: '', r: '', wear: ['', ''], run: this.run });
        this.l.in = await this.l.hears((m) => m.k === 'in' || m.k === 'full');
      }
      const i = this.l.in || {};
      this.id = i.id;
      this.at = [i.x, i.z];
      this.n = i.n;
      if (this.sealed) this.seq = i.seq;
      clearInterval(this.beat);
      const l = this.l;
      this.beat = setInterval(() => l.say({ k: 'p', t: 1 }), 2000);
      await l.hears((m) => m.k === 's');
      return i.k === 'in';
    }

    out() { clearInterval(this.beat); if (this.l) this.l.close(); }

    tick() { return this.l.got.filter((m) => m.k === 's').pop() || {}; }

    heard(e) { return this.l.got.flatMap((m) => (m.k === 's' && m.e) || []).filter((x) => x.e === e); }

    async order(c) {
      const i = ++this.seq;
      if (this.sealed) {
        await this.l.say({ k: 't', realm: this.l.realm, seq: i, c });
        return this.l.hears((m) => m.k === 'r' && m.seq === i);
      }
      await this.l.say({ k: 'o', i, c });
      const m = await this.l.hears((x) => (x.k === 'no' && x.i === i) || (x.k === 'clans' && x.a >= i));
      return { ok: !!m && m.k === 'clans', why: m && m.why };
    }

    // The action button, when it says what is meant.
    async use(word) {
      const t = await until(() => this.tick().o === word, 6000);
      if (!t) return { ok: false, why: `offered "${this.tick().o}"` };
      if (this.sealed) return this.order({ do: 'raid_hand', key: word });
      await this.l.say({ k: 'u' });
      return { ok: true };
    }

    async go(x, z) {
      for (let i = 0; i < 900 && Math.hypot(x - this.at[0], z - this.at[1]) > 1; i++) {
        const back = this.l.got.filter((m) => m.k === 'back').pop();
        if (back && back.n > this.n) { this.n = back.n; this.at = [back.x, back.z]; this.put = (this.put || 0) + 1; if (this.put > 3) return false; }
        const d = Math.hypot(x - this.at[0], z - this.at[1]);
        const step = Math.min(d, 90);
        this.at = [Math.round(this.at[0] + (x - this.at[0]) / d * step), Math.round(this.at[1] + (z - this.at[1]) / d * step)];
        await this.l.say({ k: 'f', x: this.at[0], z: this.at[1], yaw: 0, up: 0, dx: 0, dz: 0, n: this.n, s: 0, b: 0 });
        await nap(75);
      }
      this.put = 0;
      await nap(250);
      const back = this.l.got.filter((m) => m.k === 'back').pop();
      return !back || back.n <= this.n;
    }
  }

  // The camp raided stands on square [3, 1], its gate to the north, its vault at 66, 33; the raiders' on the first of these that will do.
  const HOME = [7000, 3000];
  const THEIRS = [[6, 1], [0, 1], [6, 3], [6, -1], [3, 4], [7, 2], [3, -2], [5, 4]];
  const YARD = [6750, 3100];

  // Play the raid up to its stages once, and keep the server's save at each: what every cut starts from.
  async function stages(kit, sealed) {
    const { dir, port, host, need } = kit;
    const kind = sealed ? 'sealed' : 'open';
    const more = sealed ? ['--sealed'] : [];
    const file = path.join(dir, `${kind}.json`);
    const keep = async (h, name) => { await nap(sealed ? 1800 : 6500); await over(h); fs.copyFileSync(file, path.join(dir, `${kind}-${name}.json`)); };
    const keys = [0, 1].map(() => crypto.randomBytes(16).toString('hex'));
    let h = await host(`${kind}.json`, [...more, '--fresh']);
    const d = new Body(port, keys[0], 'Defender', sealed);
    const r = new Body(port, keys[1], 'Raider', sealed);
    await d.in();
    await r.in();
    await d.go(...HOME);
    const f = await d.order({ do: 'found', name: 'Night Herons', mask: 'crow', cord: 'vermilion', square: [3, 1], gate: 0, vault_at: [66, 33] });
    const p = await d.order({ do: 'put', id: 'oak_log', n: 40 });
    let g;
    for (const q of THEIRS) {
      await r.go(q[0] * 2000 + 1000, q[1] * 2000 + 1000);
      g = await r.order({ do: 'found', name: 'Low Moon', mask: 'fox', cord: 'indigo', square: q, gate: 0, vault_at: [q[0] * 20 + 6, q[1] * 20 + 13] });
      if (g && g.ok) { r.home = [q[0] * 2000 + 1000, q[1] * 2000 + 1000]; break; }
    }
    const mine = () => (r.tick().g || []).find((x) => x[3] !== '' && x[3] !== (d.cid || '-') && Math.hypot(x[1] - r.home[0], x[2] - r.home[1]) < 1500);
    const gun = await until(mine, 5000);
    await r.go(gun[1], gun[2] - 100);
    const rope = sealed ? await r.order({ do: 'raid_hand', key: 'TAKE ROPE' }) : (await r.l.say({ k: 'x' }), { ok: true });
    await until(() => r.tick().o === 'LET GO', 3000);
    await r.go(r.home[0], r.home[1] - 2200);
    await r.go(7400, 800);
    const let_ = await r.use('LET GO');
    const fire = await until(() => r.tick().o === 'FIRE', 4000);
    need(`${kind}: two clans, 40 logs in the one's vault and the other's cannon before its wall`, f && f.ok && p && p.ok && g && g.ok && rope && rope.ok && let_ && let_.ok && fire, [f && f.why, p && p.why, g && g.why, rope && rope.why, let_ && let_.why, r.tick().o]);
    await keep(h, 'before');
    for (const x of [d, r]) x.out();
    const fix = { kind, more, file, keys, rhome: r.home, dir };
    // The wall down.
    h = await host(`${kind}.json`, more);
    const r2 = new Body(port, keys[1], 'Raider', sealed);
    r2.seq = 1000;
    await r2.in();
    await r2.use('FIRE');
    const wall = await until(() => r2.heard('o_wall').find((e) => e.down), 15000);
    fix.hole = wall ? [wall.x, wall.z] : [7000, 2000];
    fix.edge = wall ? wall.key : '';
    await r2.go(fix.hole[0], 1600);
    need(`${kind}: one stretch of its wall is down`, wall && wall.health === 0, wall);
    await keep(h, 'breached');
    r2.out();
    // The same with the vault empty.
    h = await host(`${kind}.json`, more);
    const d2 = new Body(port, keys[0], 'Defender', sealed);
    d2.seq = 1000;
    await d2.in();
    const t = await d2.order({ do: 'take', id: 'oak_log', n: 40 });
    need(`${kind}: and with its vault empty`, t && t.ok, t && t.why);
    await keep(h, 'empty');
    d2.out();
    return fix;
  }

  // Until all there is stands on disk: a sealed server writes it down each second, an open one five seconds after something of the clans or
  // their people changed (somebody new at the door is that) and else twice a minute.
  async function written(port, sealed) {
    if (sealed) { await nap(1500); return; }
    const w = new Body(port, crypto.randomBytes(16).toString('hex'), 'Witness', false);
    await w.in();
    await nap(6500);
    w.out();
  }

  const camp = (disk) => Object.values(disk.clans).find((c) => c.name === 'Night Herons');
  const folkOf = (disk, name) => Object.values(disk.folk).find((f) => f.name === name) || {};
  const heaps = (disk) => disk.piles.reduce((t, p) => t + (p.goods.oak_log || 0), 0);

  // One raid from a kept stage, cut off once, and what there is afterwards. `sealed` realms have a book of bags to count too.
  async function cut(kit, fix, stage, how) {
    const { port, host, need } = kit;
    const sealed = fix.kind === 'sealed';
    const start = { load: 'before', breach: 'before', rob: 'breached', carry: 'breached', banner: 'empty' }[stage];
    const from = path.join(fix.dir, `${fix.kind}-${start}.json`);
    fs.copyFileSync(from, fix.file);
    fs.rmSync(`${fix.file}.old`, { force: true });
    const all = everything(read(from));
    let h = await host(path.basename(fix.file), fix.more);
    const d = new Body(port, fix.keys[0], 'Defender', sealed);
    const r = new Body(port, fix.keys[1], 'Raider', sealed);
    d.seq = r.seq = 2000;
    await d.in();
    await r.in();
    await d.go(7000, 3700);
    const gap = async (b, z) => b.go(fix.hole[0], z);
    let up = true;
    if (stage === 'load' || stage === 'breach') {
      up = (await r.use('FIRE')).ok && !!await until(() => (r.tick().w || {})[r.id], 4000);
      if (stage === 'breach') up = up && !!await until(() => r.heard('o_wall').some((e) => e.down), 15000);
      else await nap(1500);
    } else if (stage === 'banner') {
      up = await gap(r, 2300) && await r.go(7100, 2850) && (await r.use('PULL DOWN')).ok && !!await until(() => (r.tick().w || {})[r.id], 4000);
      await nap(2000);
    } else {
      up = await gap(r, 2300) && await r.go(...YARD) && (await r.use('ROB')).ok && !!await until(() => ((r.tick().c || {}).oak_log || 0) >= (stage === 'rob' ? 12 : 40), 9000);
      if (stage === 'carry') up = up && await gap(r, 2300) && await gap(r, 1000);
    }
    const stood = [...r.at];
    const name = `${fix.kind}, ${stage}, ${{ raider: 'the raider\'s line', silent: 'the raider\'s line goes dead', defender: 'the defender\'s line', host: 'the server', away: 'the server, and the raider stays away' }[how]}`;
    const facts = {};
    // What holds however it was cut, by the server's own save. Sealed it is never older than a second.
    const settle = async () => { await written(port, sealed); await over(h); return read(fix.file); };
    const again = async () => { h = await host(path.basename(fix.file), fix.more); };
    let disk;
    let ok = up;
    if (!up) { facts.up = [r.tick().o, r.at, r.tick().c]; }
    if (how === 'raider' || how === 'silent') {
      if (how === 'raider') r.out();
      else { clearInterval(r.beat); await nap(14000); }
      disk = await settle();
      const c = camp(disk);
      const took = 40 - ((c.vault.items.oak_log) || 0);
      facts.vault = c.vault.items.oak_log || 0;
      facts.ground = heaps(disk);
      facts.carried = folkOf(disk, 'Raider').carry;
      facts.wall = (c.walls[fix.edge] || [0, 100])[1];
      ok = ok && Object.keys(facts.carried).length === 0 && (stage === 'rob' || stage === 'carry' ? facts.ground === took && took > 0 : facts.ground === 0) && facts.wall === (stage === 'load' ? 100 : 0);
      await again();
      if (stage === 'rob' || stage === 'carry') {
        // It lies where they stood, for anybody: here the one robbed, who has it back in the vault with it.
        const pile = disk.piles[0] || {};
        ok = ok && Math.hypot(pile.x - stood[0], pile.z - stood[1]) < 30;
        await d.in();
        if (stage === 'carry') { await d.go(7000, 2300); await gap(d, 2300); await gap(d, 1000); await d.go(pile.x, pile.z); await until(() => (d.tick().c || {}).oak_log === took, 3000); await gap(d, 2400); } else await d.go(pile.x, pile.z);
        await nap(1500);
        facts.back = Object.values((d.l.got.filter((m) => m.k === 'clans').flatMap((m) => Object.values(m.c)).filter((x) => x.name === 'Night Herons').pop() || { vault: { items: {} } }).vault.items);
        ok = ok && same(facts.back, [40]);
      }
      // They come back with empty hands, outside the walls, and begin again when they ask.
      await r.in();
      facts.returns = [r.at, r.tick().c];
      ok = ok && Object.keys(r.tick().c || {}).length === 0 && !(r.at[0] > 6000 && r.at[0] < 8000 && r.at[1] > 2000 && r.at[1] < 4000);
    } else if (how === 'defender') {
      // Nobody at home stops nothing: the raid goes on by the same rules to its end.
      d.out();
      if (stage === 'load') facts.fell = !!await until(() => r.heard('o_wall').some((e) => e.down), 15000);
      if (stage === 'breach') facts.fell = await gap(r, 2300);
      if (stage === 'rob') facts.fell = !!await until(() => (r.tick().c || {}).oak_log === 40, 8000);
      if (stage === 'carry') { await r.go(fix.rhome[0], 1000); await r.go(fix.rhome[0], fix.rhome[1] - 600); facts.fell = !!await until(() => r.heard('o_home').some((e) => e.goods.oak_log === 40 && e.to === 'vault'), 5000); }
      if (stage === 'banner') facts.fell = !!await until(() => r.heard('o_fallen').length === 1, 12000);
      disk = await settle();
      const c = camp(disk);
      facts.camp = c ? [c.vault.items.oak_log || 0, (c.walls[fix.edge] || [0, 100])[1]] : 'fallen';
      ok = ok && facts.fell && (stage === 'banner' ? !c && Object.values(disk.lost).some((l) => l.name === 'Night Herons') && !folkOf(disk, 'Defender').clan : !!c);
      await again();
      await d.in();
      const told = await until(() => d.l.got.filter((m) => m.k === 'clans').flatMap((m) => Object.values(m.c)).find((x) => x.name === 'Night Herons'), stage === 'banner' ? 1500 : 5000);
      facts.home = told ? [told.vault.items.oak_log || 0, (told.walls[fix.edge] || [0, 100])[1]] : 'fallen';
      ok = ok && same(facts.home, facts.camp);
    } else {
      // The server is killed as a crash would do it, and started again. (A sealed one has the first hands in the vault on disk by then.)
      if (stage === 'rob') await nap(1300);
      await over(h);
      disk = read(fix.file);
      const c = camp(disk);
      facts.disk = [c.vault.items.oak_log || 0, (folkOf(disk, 'Raider').carry || {}).oak_log || 0, heaps(disk), (c.walls[fix.edge] || [0, 100])[1]];
      ok = ok && everything(disk) === all && facts.disk[0] + facts.disk[1] + facts.disk[2] === (stage === 'banner' ? 0 : 40);
      await again();
      for (const b of [d, r]) b.out();
      await d.in();
      await nap(500);
      ok = ok && !(d.tick().w || {})[r.id];
      if (how === 'host') {
        await r.in();
        await nap(3000);
        const inside = r.at[0] > 6000 && r.at[0] < 8000 && r.at[1] > 2000 && r.at[1] < 4000;
        facts.returns = [r.at, r.tick().c, r.tick().w, r.heard('o_rob').length + r.heard('o_pull').length + r.heard('o_fired').length];
        // Nobody is carried out through the walls with the goods by a stop of the server, and nothing goes on that nobody asked for.
        ok = ok && !inside && facts.returns[3] === 0 && Object.keys(r.tick().w || {}).length === 0;
        if (stage === 'rob') ok = ok && Object.keys(r.tick().c || {}).length === 0;
        if (stage === 'carry' && sealed) ok = ok && (r.tick().c || {}).oak_log === 40;
      } else {
        await nap(16500);
      }
      disk = await settle();
      const e = camp(disk);
      facts.after = [e.vault.items.oak_log || 0, (folkOf(disk, 'Raider').carry || {}).oak_log || 0, heaps(disk), (e.walls[fix.edge] || [0, 100])[1]];
      ok = ok && facts.after[3] === facts.disk[3] && facts.after[0] === facts.disk[0];
      // Who does not come back keeps nothing: it lies where they stood.
      if (how === 'away') ok = ok && facts.after[1] === 0 && facts.after[2] === facts.disk[1] + facts.disk[2];
      await again();
    }
    const end = await settle();
    facts.sum = everything(end) === all;
    need(name, ok && facts.sum, facts);
    for (const b of [d, r]) b.out();
    return ok && facts.sum;
  }

  // The game's own raiders, cut off after the horn: they do not outlast a stop of the server, and nobody's leaving stops them.
  async function horn(kit, fix, stage, how) {
    const { port, host, need } = kit;
    const from = path.join(fix.dir, `${fix.kind}-before.json`);
    // A sealed save holds when the next raid is due, which the check's hurry does not change.
    fs.writeFileSync(fix.file, JSON.stringify({ ...read(from), raids: {} }));
    fs.rmSync(`${fix.file}.old`, { force: true });
    let h = await host(path.basename(fix.file), [...fix.more, '--raid-in=2']);
    const d = new Body(port, fix.keys[0], 'Defender', fix.kind === 'sealed');
    d.seq = 2000;
    await d.in();
    // Out of their way, and near enough to hear of it.
    await d.go(7000, 3700);
    const told = (w) => d.heard('o_raid').some((e) => e.what === w);
    let up = !!await until(() => told('begun'), 20000);
    const all = everything(read(from));
    if (stage !== 'horn') up = up && !!await until(() => d.heard('o_wall').some((e) => e.down), 120000);
    if (stage === 'rob') up = up && !!await until(() => told('vault'), 60000) && (await nap(1200), true);
    const facts = { up };
    let ok = up;
    if (how === 'defender') {
      d.out();
      facts.fell = !!await until(() => { try { return !camp(read(fix.file)); } catch (e) { return false; } }, 240000);
      ok = ok && facts.fell;
      await written(port, fix.kind === 'sealed');
      await over(h);
      const disk = read(fix.file);
      const c = camp(disk);
      facts.camp = c ? c.vault.items.oak_log || 0 : 'fallen';
      facts.guns = Object.keys(disk.guns).length;
    } else {
      await nap(1200);
      await over(h);
      const disk = read(fix.file);
      const wall = JSON.stringify(camp(disk).walls);
      facts.vault = camp(disk).vault.items.oak_log || 0;
      facts.bands = Object.values(disk.clans).filter((c) => /^(Ashen Kite|Salt Moths)$/.test(c.name)).map((c) => c.vault.items.oak_log || 0);
      ok = ok && facts.vault === 40 && everything(disk) === all;
      // Without the check's hurry the next raid is as far off as the rules say: this one is not begun again.
      h = await host(path.basename(fix.file), fix.more);
      d.out();
      await d.in();
      await nap(6000);
      facts.again = d.heard('o_raid').length;
      facts.guns = (d.tick().g || []).filter((g) => g[5]).length;
      ok = ok && facts.again === 0 && facts.guns === 0;
      await written(port, fix.kind === 'sealed');
      await over(h);
      ok = ok && JSON.stringify(camp(read(fix.file)).walls) === wall;
    }
    const end = read(fix.file);
    facts.sum = everything(end) === all;
    need(`${fix.kind}, the game's raiders, ${stage}, ${how === 'host' ? 'the server' : 'the defender\'s line'}`, ok && facts.sum, facts.sum ? facts : { ...facts, was: all, is: everything(end) });
    d.out();
  }

  // CUT_ONLY=sealed/rob/host,band/horn runs only the cuts that have all the words of one of these.
  const only = (process.env.CUT_ONLY || '').split(',').filter(Boolean);
  const wanted = (...k) => !only.length || only.some((o) => o.split('/').every((p) => k.includes(p)));
  const lines = async (kit, fix) => {
    for (const stage of ['load', 'breach', 'rob', 'carry', 'banner']) {
      for (const how of ['raider', 'defender', 'host', ...(stage === 'rob' ? ['silent'] : []), ...(stage === 'rob' || stage === 'carry' ? ['away'] : [])]) {
        if (wanted(fix.kind, stage, how)) await cut(kit, fix, stage, how);
      }
    }
  };

  scenario('war-raid-cut', 'a raid on a clan\'s camp in a sealed war, cut off while the cannon is loaded, as the wall falls, with hands in the vault, with the loot on its way home and with the banner coming down, by the raider\'s line, the defender\'s line and the server killed and started again, and by a real game killed at it: no goods are made or lost, whoever is gone leaves the loot where they stood, nothing goes on by itself, walls and banner are what the server last said, and the story\'s save is untouched', async () => native(async (kit) => {
    const fix = await stages(kit, true);
    await lines(kit, fix);
    await games(kit, fix);
  }), true);

  scenario('war-cut-open', 'the same raid cut off the same ways by bare lines in the open war', async () => native(async (kit) => {
    await lines(kit, await stages(kit, false));
  }), true);

  scenario('war-cut-band', 'the game\'s own raiders cut off after their horn, as the wall falls and with hands in the vault, sealed and open: nobody\'s leaving stops them, a stop of the server ends the raid with the goods back in the vault, and it does not begin again', async () => native(async (kit) => {
    for (const sealed of [true, false]) {
      const fix = await stages(kit, sealed);
      for (const stage of ['horn', 'breach', 'rob']) for (const how of ['defender', 'host']) if (wanted(fix.kind, 'band', stage, how)) await horn(kit, fix, stage, how);
    }
  }), true);

  // A real game at it from a story save, by its keys, and killed.
  async function games(kit, fix) {
    const { port, host, need } = kit;
    const put = (g, key) => fs.writeFileSync(path.join(path.dirname(g.story), 'realms.json'), JSON.stringify({ v: 1, realms: { [read(path.join(fix.dir, 'sealed-before.json')).realm]: key } }));
    for (const stage of ['load', 'rob', 'carry', 'banner', 'defender']) {
      if (!wanted('sealed', 'game', stage)) continue;
      const from = path.join(fix.dir, `sealed-${{ load: 'before', banner: 'empty' }[stage] || 'breached'}.json`);
      fs.copyFileSync(from, fix.file);
      fs.rmSync(`${fix.file}.old`, { force: true });
      const all = everything(read(from));
      const h = await host('sealed.json', ['--sealed']);
      const ours = stage === 'defender' ? 0 : 1;
      const other = new Body(port, fix.keys[1 - ours], ours ? 'Defender' : 'Raider', true);
      let g = await hand(kit, ours ? 'raider' : 'defender');
      put(g, fix.keys[ours]);
      let s = await g.comeIn();
      await other.in();
      await g.do('tap', 'WALK THERE');
      s = await g.see((x) => x.walks && x.screen === '');
      let up = s.walks;
      const [gx] = fix.hole;
      const reach = async (word) => { s = await g.see((x) => x.prompt === word, 6000); const p = s.prompt === word; await g.do('key', KEY.E); return p; };
      if (stage === 'load') {
        up = up && await reach('FIRE');
        s = await g.see((x) => x.works, 4000);
        up = up && s.works;
      } else if (stage === 'banner') {
        await g.do('go', gx / 100, 23);
        await g.do('go', 71, 28.5);
        up = up && await reach('PULL DOWN');
        s = await g.see((x) => x.works, 4000);
        up = up && s.works;
      } else if (stage === 'defender') {
        up = up && await other.go(gx, 2300) && await other.go(...YARD) && (await other.use('ROB')).ok && !!await until(() => ((other.tick().c || {}).oak_log || 0) >= 12, 6000);
      } else {
        await g.do('go', gx / 100, 23);
        await g.do('go', YARD[0] / 100, YARD[1] / 100);
        up = up && await reach('ROB');
        s = await g.see((x) => x.carry >= (stage === 'rob' ? 12 : 40), 9000);
        up = up && s.carry >= (stage === 'rob' ? 12 : 40);
        if (stage === 'carry') { await g.do('go', gx / 100, 23); s = await g.do('go', gx / 100, 10); }
      }
      await over(g.p);
      await nap(2500);
      let disk = read(fix.file);
      const facts = { up, story: g.kept(), seen: [s.prompt, s.carry] };
      facts.disk = [camp(disk).vault.items.oak_log || 0, (folkOf(disk, 'Raider').carry || {}).oak_log || 0, heaps(disk), (camp(disk).walls[fix.edge] || [0, 100])[1]];
      let ok = up && g.p.signalCode === 'SIGKILL' && everything(disk) === all && g.kept();
      if (stage === 'rob' || stage === 'carry') ok = ok && facts.disk[1] === 0 && facts.disk[2] === 40 - facts.disk[0] && facts.disk[2] > 0;
      if (stage === 'load') ok = ok && facts.disk[3] === 100;
      if (stage === 'banner') ok = ok && facts.disk[0] === 0;
      if (stage === 'defender') {
        ok = ok && !!await until(() => (other.tick().c || {}).oak_log === 40, 6000);
        disk = read(fix.file);
      }
      // The same game again: its story first, then the realm as the server has it.
      other.out();
      g = await hand(kit, ours ? 'raider' : 'defender');
      s = await g.comeIn();
      facts.back = [s.in, s.wait, s.clan, s.vault];
      ok = ok && s.in && s.wait === 0 && s.clan === (ours ? 'Low Moon' : 'Night Herons');
      await g.do('tap', 'WALK THERE');
      s = await g.see((x) => x.walks && x.screen === '');
      await nap(1500);
      s = await g.do('state');
      facts.hands = [s.carry, s.works, s.at.map(Math.round)];
      ok = ok && !s.works && (stage === 'carry' ? [0, 40].includes(s.carry) : s.carry === 0);
      await g.do('key', KEY.C);
      await g.see((x) => x.screen === 'clan', 4000);
      await g.do('tap', 'disconnect');
      const end = await g.do('story');
      facts.end = [end.ok, g.kept()];
      ok = ok && end.ok && g.kept();
      await g.do('quit');
      await Promise.race([g.p.over, nap(8000)]);
      await nap(1500);
      await over(h);
      facts.sum = everything(read(fix.file)) === all;
      need(`sealed, ${stage === 'defender' ? 'the robbed player\'s own game killed' : `the raider's own game killed, ${stage}`}`, ok && facts.sum, facts);
    }
  }

  return { hand };
};

'use strict';

// The game itself in a sealed realm (docs/p11/realm.md), with the server and the tools of tools/check/war.js.
module.exports = function register({ fs, known, nap, native, path, same, scenario }) {
  scenario('war-orders', 'the game comes into a sealed war from a story save as its Heir in looks alone and orders a clan about from the clan page: founded, filled, its walls raised, hammered, built on; claims of wealth and a story\'s items are refused; the line is dropped and the server killed in the middle of orders, and the game itself with two unanswered; every order has one receipt and was done once, the goods add up, and the story\'s save is byte for byte what it was', async () => native(async ({ dir, port, host, run, need, notes }) => {
    const save = path.join(dir, 'sealed.json');
    const disk = () => JSON.parse(fs.readFileSync(save, 'utf8'));
    const over = async (p) => { p.kill('SIGKILL'); await p.over; };
    const game = (more = []) => run('player', ['--', '--autoplay=gather', '--start=raid', '--offline', `--war-at=127.0.0.1:${port}`, '--war-bot=o', ...more]);
    const rows = (p) => [...p.text.matchAll(/^WARO o (\w+) ok=(\w+)(.*)$/gm)].filter((m) => m[1] !== 'r');
    const tell = (p) => { for (const m of rows(p)) need(m[1], m[2] === 'true', m[3].trim()); };
    const receipts = (p) => [...p.text.matchAll(/^WARO o r n=(\d+) do=(\w+) ok=(\w+)$/gm)].map((m) => ({ n: Number(m[1]), do: m[2], ok: m[3] === 'true' }));

    let h = await host('sealed.json', ['--sealed', '--fresh', '--code=AAAAA']);
    const a = game();
    await a.says(/WARO o save=(.+)/, 90000);
    const story = ((a.text.match(/^WARO o save=(.+)$/m) || [])[1] || '').trim();
    const before = story && fs.existsSync(story) ? fs.readFileSync(story) : null;
    need('the story\'s save is on disk', before && before.length > 100, before && before.length);
    for (const at of ['applied', 'saved', 'told']) {
      const up = await a.says(new RegExp(`WARO o ready at=${at} n=(\\d+)`), 240000);
      if (!up) { need(`the game gets as far as "${at}"`, false, a.text.slice(-500)); break; }
      const n = Number(a.text.match(new RegExp(`WARO o ready at=${at} n=(\\d+)`))[1]);
      await over(h);
      h = await host('sealed.json', ['--sealed', `--die-at=${at}`, `--die-seq=${n}`]);
      await Promise.race([h.over, nap(40000)]);
      const kept = disk().ledger;
      need(`the server died at order ${n}, ${at}`, h.signalCode === 'SIGKILL' && Object.values(kept)[0].seq === (at === 'applied' ? n - 1 : n), [h.signalCode, Object.values(kept)[0].seq]);
      h = await host('sealed.json', ['--sealed']);
    }
    const last = await a.says(/WARO o killme/, 90000);
    await over(a);
    tell(a);
    need('the game was killed with two orders unanswered', last && a.signalCode === 'SIGKILL', last ? '' : a.text.slice(-500));
    need('the story\'s save is byte for byte what it was', before && Buffer.compare(before, fs.readFileSync(story)) === 0);
    const home = path.dirname(story);
    const kept = JSON.parse(fs.readFileSync(path.join(home, 'realm_orders.json'), 'utf8'));
    need('the unanswered orders are kept beside the realm\'s key, not in the story\'s save', Object.values(kept.realms)[0].wait.length === 2 && !/realm_orders|"wait"/.test(before.toString()), Object.values(kept.realms)[0].wait);

    const b = game(['--war-part=2']);
    await b.says(/WARO o done/, 120000);
    tell(b);
    need('every step was taken', rows(a).length === 21 && rows(b).length === 4 && /WARO o done/.test(b.text), `${rows(a).length} and ${rows(b).length}`);
    await nap(500);

    // The server's own book against what the game was told.
    const all = [...receipts(a), ...receipts(b)];
    const [id, row] = Object.entries(disk().ledger)[0];
    need('one player, one order a number, one receipt an order', Object.keys(disk().ledger).length === 1 && all.length === row.seq && new Set(all.map((r) => r.n)).size === row.seq && all.every((r) => r.n >= 1 && r.n <= row.seq), `${all.length} receipts, the server's last number is ${row.seq}${all.filter((r, i) => all.findIndex((q) => q.n === r.n) !== i).map((r) => `, again ${JSON.stringify(r)}`).join('')}`);
    need('the server holds the same ones', Object.values(row.got).length === Math.min(row.seq, 64) && Object.values(row.got).every((g) => all.some((r) => r.n === g.seq && r.ok === g.ok)));
    const clan = Object.values(disk().clans).find((s) => s.members[id]);
    const raised = Object.values(clan.walls).filter((w) => w[0] === 1).length;
    const oak = [row.bag.oak_log, clan.vault.items.oak_log, raised * 3];
    const ore = [row.bag.copper_ore, clan.vault.items.copper_ore];
    need('the goods issued are all there, and no others', oak[0] + oak[1] + oak[2] === 60 && ore[0] === 2 && ore[1] === 10 && row.bag.iron_ore === 6 && row.bag.marigold === 4 && Object.keys(row.bag).length === 4 && Object.keys(clan.vault.items).length === 2, [row.bag, clan.vault.items, raised]);
    const text = fs.readFileSync(save, 'utf8');
    need('nothing of the story is in the server\'s save', !/garlic|4321|stormcleaver/.test(text));

    // The same player's key in hostile hands, past the game's own door.
    const key = Object.values(JSON.parse(fs.readFileSync(path.join(home, 'realms.json'), 'utf8')).realms)[0];
    const l = await known(port, key, 'hi');
    need('the key on disk is this player\'s', l.in && l.in.k === 'in' && l.id === id && l.in.seq === row.seq, l.in && [l.in.k, l.in.seq]);
    const ask = async (seq, c) => { await l.say({ k: 't', realm: l.realm, seq, c }); return l.hears((m) => m.k === 'r' && m.seq === seq); };
    const rich = await ask(row.seq + 1, { do: 'put', id: 'oak_log', n: 61, bag: { oak_log: 5000 }, goods: { oak_log: 5000 }, cost: {}, gear: 'stormcleaver' });
    const item = await ask(row.seq + 2, { do: 'put', id: 'stormcleaver', n: 1 });
    need('an order that claims wealth or brings a story\'s item is refused by the server too', rich && !rich.ok && item && !item.ok && JSON.stringify(disk().ledger[id].bag) === JSON.stringify(row.bag), [rich && rich.why, item && item.why]);
    l.close();
    notes.push(`${row.seq} orders; pack and save under ${path.basename(dir)}`);
  }), true);

  scenario('war-gather', 'the game walks about in a sealed war from a story save and gathers there, by the host\'s count alone: too far off, too fast, for more than one, for a spot nobody knows or one that is bare is refused, each with its receipt; the line is dropped and the server killed in the middle of gatherings; every order has one receipt and was done once, a bare spot stays bare over a restart, the goods are the host\'s arithmetic to the piece, and the story\'s save is byte for byte what it was', async () => native(async ({ dir, port, host, run, need, notes }) => {
    const save = path.join(dir, 'sealed.json');
    const disk = () => JSON.parse(fs.readFileSync(save, 'utf8'));
    const over = async (p) => { p.kill('SIGKILL'); await p.over; };
    let h = await host('sealed.json', ['--sealed', '--fresh', '--code=AAAAA']);
    const a = run('player', ['--', '--autoplay=gather', '--start=raid', '--offline', `--war-at=127.0.0.1:${port}`, '--war-bot=w']);
    await a.says(/WARO w save=(.+)/, 90000);
    const story = ((a.text.match(/^WARO w save=(.+)$/m) || [])[1] || '').trim();
    const before = story && fs.existsSync(story) ? fs.readFileSync(story) : null;
    need('the story\'s save is on disk', before && before.length > 100, before && before.length);
    for (const at of ['applied', 'saved', 'told']) {
      const up = await a.says(new RegExp(`WARO w ready at=${at} n=(\\d+)`), 240000);
      if (!up) { need(`the game gets as far as "${at}"`, false, a.text.slice(-500)); break; }
      const n = Number(a.text.match(new RegExp(`WARO w ready at=${at} n=(\\d+)`))[1]);
      await over(h);
      h = await host('sealed.json', ['--sealed', `--die-at=${at}`, `--die-seq=${n}`]);
      await Promise.race([h.over, nap(60000)]);
      const kept = Object.values(disk().ledger)[0];
      const taken = Object.values(disk().spots.worn).reduce((t, v) => t + v[0], 0);
      const got = Object.values(kept.got).filter((g) => g.ok && g.bag.oak_log === 1).length;
      need(`the server died at gathering ${n}, ${at}, and the spot and the receipt are on disk together`, h.signalCode === 'SIGKILL' && kept.seq === (at === 'applied' ? n - 1 : n) && taken === got, [h.signalCode, kept.seq, taken, got]);
      h = await host('sealed.json', ['--sealed']);
    }
    const bare = await a.says(/WARO w bare spot=(\w+)/, 90000);
    await over(h);
    const spot = (a.text.match(/WARO w bare spot=(\w+)/) || [])[1];
    need('the bare spot is on disk when the server is killed', bare && disk().spots.worn[spot][0] === 4 && disk().spots.worn[spot][1] > Date.now() / 1000, bare && disk().spots.worn[spot]);
    h = await host('sealed.json', ['--sealed']);
    await a.says(/WARO w done/, 120000);
    const rows = [...a.text.matchAll(/^WARO w (\w+) ok=(\w+)(.*)$/gm)].filter((m) => m[1] !== 'r');
    for (const m of rows) need(m[1], m[2] === 'true', m[3].trim());
    need('every step was taken', rows.length === 20 && /WARO w done/.test(a.text), `${rows.length} ${a.text.slice(-300)}`);
    need('the story\'s save is byte for byte what it was', before && Buffer.compare(before, fs.readFileSync(story)) === 0);
    await nap(500);

    const all = [...a.text.matchAll(/^WARO w r n=(\d+) do=(\w+) ok=(\w+) bag=(.*)$/gm)].map((m) => ({ n: Number(m[1]), do: m[2], ok: m[3] === 'true', bag: JSON.parse(m[4]) }));
    const [id, row] = Object.entries(disk().ledger)[0];
    need('one player, one order a number, one receipt an order', Object.keys(disk().ledger).length === 1 && all.length === row.seq && new Set(all.map((r) => r.n)).size === row.seq, `${all.length} receipts, the server's last number is ${row.seq}`);
    need('the server holds the same ones', Object.values(row.got).length === row.seq && Object.values(row.got).every((g) => all.some((r) => r.n === g.seq && r.ok === g.ok && JSON.stringify(r.bag) === JSON.stringify(g.bag))));
    const won = all.filter((r) => r.do === 'gather' && r.ok);
    const clan = Object.values(disk().clans).find((s) => s.members[id]);
    const oak = (row.bag.oak_log || 0) + (clan.vault.items.oak_log || 0);
    const taken = Object.values(disk().spots.worn).reduce((t, v) => t + v[0], 0);
    need('what was gathered is one a receipt, as many as the spots lost, and all of it is there', won.length === 8 && won.every((r) => JSON.stringify(r.bag) === '{"oak_log":1}') && taken === won.length && oak === 60 + won.length
      && row.bag.copper_ore === 12 && row.bag.iron_ore === 6 && row.bag.marigold === 4 && Object.keys(row.bag).length === 3, [won.length, taken, oak, row.bag]);
    need('nothing of the story is in the server\'s save', !/garlic|4321|stormcleaver/.test(fs.readFileSync(save, 'utf8')));

    // The same player's key in hostile hands, past the game's own door.
    const key = Object.values(JSON.parse(fs.readFileSync(path.join(path.dirname(story), 'realms.json'), 'utf8')).realms)[0];
    const l = await known(port, key, 'hi');
    const bag = JSON.stringify(row.bag);
    const ask = async (seq, c) => { const from = l.got.length; await l.say({ k: 't', realm: l.realm, seq, c }); return l.hears((m) => m.k === 'r' && m.seq === seq && l.got.indexOf(m) >= from); };
    const last = won[won.length - 1];
    const again = [await ask(last.n, { do: 'gather', id: spot }), await ask(last.n, { do: 'gather', id: spot })];
    need('the same number brings the same receipt and nothing else', again.every((r) => r && r.ok && r.bag.oak_log === 1) && same(again[0], again[1]) && JSON.stringify(disk().ledger[id].bag) === bag, again[0]);
    const here = l.in.spots.map((s) => [s, Math.hypot(s[1] - l.in.x, s[2] - l.in.z)]).sort((p, q) => p[1] - q[1])[0];
    const rich = await ask(row.seq + 1, { do: 'gather', id: here[0][0], amount: 50, goods: { oak_log: 50 } });
    const where = await ask(row.seq + 2, { do: 'gather', id: here[0][0], x: here[0][1], z: here[0][2] });
    const far = await ask(row.seq + 3, { do: 'gather', id: here[0][0] });
    need('a claim of an amount, or of a place, or from too far is refused by the server too', [rich, where, far].every((r) => r && !r.ok && Object.keys(r.bag).length === 0) && /realm's to say/.test(rich.why) && /realm's to say/.test(where.why) && /^Too far/.test(far.why) && JSON.stringify(disk().ledger[id].bag) === bag, [rich && rich.why, where && where.why, far && far.why, Math.round(here[1])]);
    // Feet that jump there are put back, and the spot stays too far.
    await l.say({ k: 'f', x: here[0][1], z: here[0][2], yaw: 0, up: 0, dx: 0, dz: 0, n: l.in.n, s: 0, b: 0 });
    const back = await l.hears((m) => m.k === 'back');
    const still = await ask(row.seq + 4, { do: 'gather', id: here[0][0] });
    need('feet that jump there are put back', back && back.x === l.in.x && back.z === l.in.z && still && /^Too far/.test(still.why), [back, still && still.why]);
    l.close();
    notes.push(`${row.seq} orders, ${won.length} gathered; pack and save under ${path.basename(dir)}`);
  }), true);
};

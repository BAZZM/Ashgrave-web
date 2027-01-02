'use strict';

// The table that the people of a sealed realm share, and alliances, from the game's own pages (game/land/lantern_shared.gd,
// game/scripts/realm_pacts.gd), with the server of tools/check/war.js and the hands of tools/check/cuts.js.
module.exports = function register({ fs, hand, nap, native, path, scenario }) {
  const read = (f) => JSON.parse(fs.readFileSync(f, 'utf8'));
  const over = async (p) => { p.kill('SIGKILL'); await p.over; };

  scenario('war-table', 'two real games sit at a sealed war\'s table by the buttons of its pages alone, one with the mouse and one with the arrows and Enter: asked, called off and paid back; a hand of hold\'em played to its end over a dropped line and a killed server with the same cards; a spin with both their bets; no garlic made or lost at cards; an alliance offered, taken and ended; each game\'s story save is byte for byte what it was', async () => native(async (kit) => {
    const { dir, host, need, notes } = kit;
    const save = path.join(dir, 'sealed.json');
    let h = await host('sealed.json', ['--sealed', '--fresh']);
    const [a, b] = await Promise.all([hand(kit, 'mouse'), hand(kit, 'keys')]);
    const hows = new Map([[a, 'tap'], [b, 'keys']]);
    const press = async (g, ...names) => { let s; for (const n of names) { s = await g.do(hows.get(g), n); if (!s.ok) { need(`${g.name} can press ${n}`, false, [s.stage, s.can, s.says, s.screen]); break; } } return s; };
    const inA = await a.comeIn('tap');
    const inB = await b.comeIn('keys');
    need('both are in', inA.in && inB.in, [inA.state, inB.state]);
    const [A, B] = [inA.me, inB.me];
    // Nobody is issued garlic in a realm: the save is given some while its server is down.
    for (let i = 0; i < 60 && ![A, B].every((id) => fs.existsSync(save) && (read(save).ledger[id] || {}).issued); i++) await nap(100);
    await over(h);
    const rich = read(save);
    for (const id of [A, B]) rich.ledger[id].bag.garlic = 100;
    fs.writeFileSync(save, JSON.stringify(rich));
    h = await host('sealed.json', ['--sealed']);
    const back = (s) => s.in && s.bag.garlic === 100 && s.traders.length === 1;
    need('both come back to a hundred garlic each', back(await a.see(back, 30000)) && back(await b.see(back, 30000)));
    const disk = () => { const d = read(save); return { a: d.ledger[A].bag.garlic || 0, b: d.ledger[B].bag.garlic || 0, held: ((d.lantern || {}).holds || []).reduce((x, y) => x + y, 0), d }; };
    const table = (g, test, ms) => g.see((s) => s.in && test(s.table, s), ms).then((s) => s);

    // 1. Asked, and called off.
    await press(a, 'table', 'friend', 'poker');
    let s = await table(b, (t) => t.phase === 'betting');
    need('the other is asked, and nothing of theirs is staked by that', s.table.held === 0 && s.table.available === 100 && s.table.seats[0].committed === 20, s.table);
    await press(b, 'table', 'off');
    let [x, y] = [await table(a, (t) => t.phase === 'settled'), await table(b, (t) => t.phase === 'settled')];
    need('called off: both pages say so and all is paid back', x.stage === 'off' && y.stage === 'off' && x.table.available === 100 && y.table.available === 100 && disk().held === 0, [x.stage, y.stage, x.table]);
    await press(a, 'tables'); await press(b, 'tables');

    // 2. A hand, over a dropped line and a killed server.
    await press(a, 'friend', 'poker');
    await table(b, (t) => t.phase === 'betting');
    await press(b, 'sit');
    [x, y] = [await table(a, (t) => t.phase === 'playing'), await table(b, (t) => t.phase === 'playing')];
    need('the cards are dealt, two each and none of the other\'s', x.stage === 'hand' && y.stage === 'hand' && x.table.cards.length === 2 && y.table.cards.length === 2 && !x.table.cards.some((c) => y.table.cards.includes(c)), [x.stage, y.stage]);
    const cards = JSON.stringify([x.table.cards, y.table.cards]);
    await a.do('cut', 1);
    await over(h);
    await a.see((q) => !q.in, 9000);
    await nap(400);  // the page is drawn anew four times a second
    s = await a.do('state');
    need('with the line lost the page stays up and asks for nothing', s.stage === 'hand' && !s.can.some((c) => ['fold', 'call', 'check', 'allin', 'raise'].includes(c)), [s.stage, s.can]);
    h = await host('sealed.json', ['--sealed']);
    [x, y] = [await table(a, (t) => t.phase === 'playing', 30000), await table(b, (t) => t.phase === 'playing', 30000)];
    need('both are back at the same cards', JSON.stringify([x.table.cards, y.table.cards]) === cards, cards);
    let turns = 0;
    let end;
    for (; turns < 24; turns++) {
      s = await table(a, (t, q) => t.phase === 'settled' || t.actor === t.seat && q.can.some((c) => c === 'check' || c === 'call'), 4000);
      if (s.table.phase === 'settled') { end = s; break; }
      if (s.table.actor === s.table.seat) { await press(a, turns === 1 ? 'raise' : s.can.includes('check') ? 'check' : 'call'); continue; }
      s = await table(b, (t, q) => t.phase === 'settled' || t.actor === t.seat && q.can.some((c) => c === 'check' || c === 'call'), 4000);
      if (s.table.actor === s.table.seat && s.table.phase === 'playing') await press(b, s.can.includes('check') ? 'check' : 'call');
    }
    y = await table(b, (t) => t.phase === 'settled');
    need('the hand is played to its end on both pages', end && y.table.phase === 'settled' && end.table.board.length === 5 && end.stage === 'hand' && y.stage === 'hand', [turns, end && end.table]);
    let d = disk();
    need('no garlic was made or lost', end && d.a + d.b === 200 && d.held === 0 && d.a === 80 + end.table.payout && d.b === 80 + y.table.payout && end.table.payout + y.table.payout === 40, [d.a, d.b, end && end.table.payout, y.table.payout]);
    const [wasA, wasB] = [d.a, d.b];
    notes.push(`a hand of ${turns} looks, paid ${end && end.table.payout} and ${y.table.payout}`);

    // 3. The wheel, each with their own bets.
    await press(a, 'tables', 'friend', 'roulette', 'chip 5', 'cell 60', 'cell 60', 'SPIN');
    s = await table(b, (t) => t.phase === 'betting' && t.kind === 'roulette');
    need('the first has staked ten, the other is asked', s.table.seats[0].committed === 10 && s.table.held === 0, s.table);
    await press(b, 'lay', 'chip 1', 'cell 127', 'SPIN');
    [x, y] = [await table(a, (t, q) => t.phase === 'settled' && q.can.includes('tables'), 20000), await table(b, (t, q) => t.phase === 'settled' && q.can.includes('tables'), 20000)];
    d = disk();
    need('one ball for both, and the purses are the host\'s', x.table.pocket === y.table.pocket && x.table.pocket >= 0 && x.stage === 'spin' && y.stage === 'spin' && d.a === wasA - 10 + x.table.payout && d.b === wasB - 1 + y.table.payout, [x.table, y.table, d.a, d.b]);
    await press(a, 'tables', 'back'); await press(b, 'tables', 'back');
    s = await a.do('state');
    need('and back to the clan\'s page', s.screen === 'clan' && s.in, [s.screen, s.in]);

    // 4. An alliance.
    await press(a, 'found'); await a.see((q) => q.clan !== '', 90000);
    await press(b, 'found'); await b.see((q) => q.clan !== '', 90000);
    s = await a.see((q) => q.pacts.length === 1);
    need('each has a clan, and sees the other\'s', s.pacts.length === 1, [s.clan, s.pacts, s.says, s.receipt]);
    await press(a, 'allies', 'offer');
    s = await b.see((q) => q.pacts.some((r) => r.relation === 'invited'));
    need('an alliance is offered', s.pacts.length === 1 && (s.pacts[0] || {}).relation === 'invited', s.pacts);
    await press(b, 'allies', 'accept');
    [x, y] = [await a.see((q) => q.pacts.some((r) => r.relation === 'allied')), await b.see((q) => q.pacts.some((r) => r.relation === 'allied'))];
    need('and taken: both are told', (x.pacts[0] || {}).relation === 'allied' && (y.pacts[0] || {}).relation === 'allied' && read(save).pacts.length === 1, [x.pacts, y.pacts]);
    await press(a, 'end');
    s = await a.do('state');
    need('ending it is asked twice', (s.pacts[0] || {}).relation === 'allied' && s.wait === 0);
    await press(a, 'end');
    s = await b.see((q) => q.pacts.some((r) => r.relation === 'none'));
    need('and then it is ended for both', (s.pacts[0] || {}).relation === 'none' && read(save).pacts.length === 0, s.pacts);
    need('each has their own happenings of it', s.history.filter((e) => e.event === 'pact').length === 3 && s.history.some((e) => e.event === 'house'), s.history.map((e) => e.event));

    for (const g of [a, b]) {
      s = await g.do('story');
      need(`${g.name}: the story's save is byte for byte what it was`, s.ok && g.kept(), s.story);
      await g.do('quit');
    }
  }));
};

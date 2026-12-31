'use strict';

module.exports = function register({ errorNotes, scenario, waitUntil }) {
  scenario('shots', 'shots on the land: strength grows with the draw and the weapon, arrows stick and are picked up, a trunk stops them; by hand the view comes to the shoulder and turns with the mouse, the arrow goes where the middle of the screen is, a foe is shoved and keeps the arrow until it falls; a wound goes into the duel; slipping out needs the Agility, and they come after; archers and casters shoot back, a ward or a step aside answers; the starter bow is given once, and each bow with a trick does it, on the land and in a duel; another player\'s arrows are seen, hurt nobody and cannot be picked up', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^SHOTS done/;
    await c.start(ctx.base, ['--autoplay=gather', '--shots-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^SHOTS done/), 240);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no SHOTS done within 240s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^SHOTS \w+ ok=/.test(l));
    notes.push(...rows);
    return { ok: rows.length === 39 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('butts', 'the archery ground: its people and its line are there and nothing grows on it, each ring pays what it should, a round lends six arrows and takes them back however it ends, prizes are paid once, the aim takes hold of a moving target, and Gerald\'s four quests can be done', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^BUTTS done/;
    await c.start(ctx.base, ['--autoplay=gather', '--shots-test', '--butts'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^BUTTS done/), 300);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no BUTTS done within 300s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^BUTTS \w+ ok=/.test(l));
    notes.push(...rows);
    return { ok: rows.length === 13 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('flock', 'Marigold Tupp\'s sheep trial by Hawton\'s Tup Mart: the bell starts it and gives it up, walking off or travelling away ends it clean, standing still loses, Gladys moves only from behind, Mildred vanishes but never into the pen, a flock herded on foot wins, each prize is paid once, and its three quests can be done', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^FLOCKBOT done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--hcity-flock'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^FLOCKBOT done/), 420);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no FLOCKBOT done within 420s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^FLOCKBOT \w+ ok=/.test(l));
    notes.push(...rows);
    return { ok: rows.length === 16 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('crossing', 'Olive Plunkett\'s floats over the Wharr: the gong starts it and gives it up, a float goes under when stood on too long and comes up again, a fall goes back to the bank or the bath with nothing lost, land does not count, giving up in midstream, walking off, travelling away and running out of time end it clean, haste gets wet, a newcomer with Agility 1 can finish on foot and jump alone, each prize is paid once, the tuba must stay dry, and the three quests can be done; then the same crossing on the phone tier', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const tier of ['full', 'safe']) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(tier);
      c.stopRe = /^CROSSBOT done/;
      await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--crossing-test', `--quality=${tier}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(/^CROSSBOT done/), 300);
      notes.push(...errorNotes([c]));
      if (r !== 'ok') notes.push(`${tier}: no CROSSBOT done within 300s (${r})`);
      const rows = c.lines.filter((l) => /^CROSSBOT \w+ ok=/.test(l));
      notes.push(...rows.map((l) => `${tier}: ${l}`));
      ok = ok && r === 'ok' && rows.length === 18 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0;
      await c.close();
    }
    return { ok, notes };
  });

  scenario('paper', 'the paper round of Howarth\'s street, played with the stick and the use button: a miss is picked up again, handing back, walking off and a duel leave nothing behind, a window swallows a paper, too few papers or too late is lost, the cat bats a paper back and can be run off, a newcomer\'s round and two at a run win with each prize paid once, number ten joins when asked, and Mrs Inkpen\'s three quests can be done', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^PAPER done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--paper-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^PAPER done/), 300);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no PAPER done within 300s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^PAPER \w+ ok=/.test(l));
    notes.push(...rows);
    return { ok: rows.length === 17 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('dye-rush', 'Dolly Mordant\'s dye rush on Saltcote\'s wharf, played with the stick and the use button on both tiers: a jacket pulled too soon is pale and one left in is ruined, a wrong colour goes in the river, the crow is run off or takes one, giving up, walking off, a duel and nightfall leave nothing behind, a newcomer and a quick hand both fill the line with each prize paid once, and her three quests can be done', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const quality of ['safe', 'full']) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(`bot-${quality}`);
      c.quality = quality;
      c.stopRe = /^DYE done/;
      await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--dye-test'], [relay.url]);
      const r = await waitUntil([c], () => c.find(/^DYE done/), 900);
      notes.push(...errorNotes([c]));
      if (r !== 'ok') notes.push(`${quality}: no DYE done within 900s (${r})`);
      const rows = c.lines.filter((l) => /^DYE \w+ ok=/.test(l));
      notes.push(...rows.map((l) => `${quality}: ${l}`));
      ok = ok && r === 'ok' && rows.length === 17 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0;
      await c.close();
    }
    return { ok, notes };
  });

  scenario('butts-board', 'the archery ground\'s best-scores board: one player leaves a score with the relay and goes, a second arrives later and finds it in its place beside their own and the straw folk\'s, a score no one could shoot is left off, and the race times travel along', async (ctx) => {
    const relay = await ctx.newRelay();
    const notes = [];
    const rows = [];
    for (const who of ['a', 'b']) {
      const c = await ctx.client(who);
      c.stopRe = /^BOARD done/;
      await c.start(ctx.base, ['--autoplay=gather', '--shots-test', `--butts-board=${who}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 150);
      notes.push(...errorNotes([c]));
      const got = c.lines.filter((l) => /^BOARD \w+ ok=/.test(l));
      rows.push(...got);
      notes.push(...(r === 'ok' ? got : [`${who}: no BOARD done within 150s (${r})`]));
      if (c.errors.length) rows.push('error');
      await c.close();
    }
    return { ok: rows.length === 7 && rows.every((l) => / ok=true/.test(l)), notes };
  });

  scenario('south-board', 'the best-times boards of the sheep trial and the paper round: one player leaves both times with the relay and goes, a second arrives later and finds them in their place beside their own and the locals\', times nobody could have are left off, and the archery score travels along', async (ctx) => {
    const relay = await ctx.newRelay();
    const notes = [];
    const rows = [];
    for (const who of ['a', 'b']) {
      const c = await ctx.client(who);
      c.stopRe = /^SBOARD done/;
      await c.start(ctx.base, ['--autoplay=gather', '--delf-test', `--hcity-board=${who}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 150);
      notes.push(...errorNotes([c]));
      const got = c.lines.filter((l) => /^SBOARD \w+ ok=/.test(l));
      rows.push(...got);
      notes.push(...(r === 'ok' ? got : [`${who}: no SBOARD done within 150s (${r})`]));
      if (c.errors.length) rows.push('error');
      await c.close();
    }
    return { ok: rows.length === 10 && rows.every((l) => / ok=true/.test(l)), notes };
  });

  scenario('roof', 'shots in the tower and the halls: an arrow wounds and never kills, a guardian shrugs it off, a foe that is hit comes and the wounds go into the duel; in a hall no piece, door or count changes whatever is shot at', async (ctx) => {
    const run = async (name, args, want) => {
      const relay = await ctx.newRelay();
      const c = await ctx.client(name);
      c.stopRe = /^ROOF done/;
      await c.start(ctx.base, ['--roof-test', ...args], [relay.url]);
      const r = await waitUntil([c], () => c.find(/^ROOF done/), 150);
      const notes = errorNotes([c]);
      const rows = c.lines.filter((l) => /^ROOF \w+ ok=/.test(l));
      if (r !== 'ok') notes.push(`${name}: no ROOF done within 150s (${r})`);
      notes.push(...rows.map((l) => `${name}: ${l}`));
      return { ok: r === 'ok' && rows.length === want && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
    };
    const all = [await run('tower', [], 9), await run('hall', ['--hall=still_water', '--hall-floor=2'], 5)];
    return { ok: all.every((r) => r.ok), notes: all.flatMap((r) => r.notes) };
  });

  scenario('ward', 'a clan ward: a stranger cannot run or jump over a standing wall, a breach lets them in, going out is free, members pass, and it falls with its post', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^WARD (done|fail)/;
    await c.start(ctx.base, ['--autoplay=gather', '--ward-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^WARD (done|fail)/), 120);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no WARD done within 120s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^WARD \w+ ok=/.test(l));
    notes.push(...rows, ...c.lines.filter((l) => /^WARD fail/.test(l)));
    return { ok: rows.length === 12 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('cleanse', 'BOOOKINESS: kills, hunts and quests raise a region from WELL BOOKY to FUCKING CHILLINGGGGG (banner, healed ground, Kingsrubble capped); calm foes do not start fights, a FIGHT the player picks still does', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^CLEANSE (done|fail)/;
    await c.start(ctx.base, ['--autoplay=gather', '--cleanse-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^CLEANSE (done|fail)/), 300);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no CLEANSE done within 300s (${r})`); return { ok: false, notes }; }
    let ok = !notes.length;
    for (const l of c.lines) {
      if (!/^CLEANSE \w+ ok=/.test(l)) continue;
      notes.push(l);
      if (/ ok=false/.test(l)) ok = false;
    }
    return { ok, notes };
  });

  scenario('jump', 'world jump: height grows with the run-up, a double jump doubles it, a sprint clears the tallest tree (8.6 u) and the river, the lake puts the hero back on its shore, roofs hold them, foes go round houses, and the rules hold', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^JUMP (done|fail)/;
    await c.start(ctx.base, ['--autoplay=gather', '--jump-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^JUMP (done|fail)/), 420);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no JUMP done within 420s (${r})`); return { ok: false, notes }; }
    if (c.find(/^JUMP fail/)) return { ok: false, notes: [...notes, c.find(/^JUMP fail/)] };
    const a = {};
    for (const l of c.lines) {
      const m = /^JUMP (\w+) (.*)$/.exec(l);
      if (!m) continue;
      const kv = {};
      for (const part of m[2].split(' ')) { const e = part.indexOf('='); if (e > 0) kv[part.slice(0, e)] = part.slice(e + 1); }
      (a[m[1]] = a[m[1]] || []).push(kv);
    }
    const rows = [];
    const row = (label, spec, got, good) => rows.push([label, spec, String(got), !!good]);
    const n = Number;
    for (const kind of ['stand', 'run', 'sprint']) {
      const [lo, hi] = { stand: [1.0, 1.35], run: [2.7, 3.2], sprint: [10.5, 11.3] }[kind];
      for (const j of a[kind] || []) {
        row(`${kind} jump at ${j.fps} fps: peak (u above the ground)`, `${lo} to ${hi}`, j.peak, j.ok === 'true' && n(j.peak) >= lo && n(j.peak) <= hi);
        row(`  ... landed on free ground at ground height`, 'true', `landed=${j.landed} blocked=${j.blocked} y_ok=${j.y_ok}`, j.landed === 'true' && j.blocked === 'false' && j.y_ok === 'true');
      }
      row(`${kind} rows present`, '2', (a[kind] || []).length, (a[kind] || []).length === 2);
    }
    // The double jump: a second jump at the top of the first rises the first's height again, so the peak is
    // about twice the single jump's; a third jump in the air does not start.
    for (const j of a.double || []) {
      const fp = n(j.first), pk = n(j.peak);
      row(`double ${j.kind} jump at ${j.fps} fps: peak / first peak`, '1.85 to 2.1, third refused', `${pk}/${fp} ok2=${j.ok2} ok3=${j.ok3}`,
        j.ok === 'true' && j.ok2 === 'true' && j.ok3 === 'false' && fp > 0.9 && pk / fp >= 1.85 && pk / fp <= 2.1);
      row(`  ... landed on free ground at ground height`, 'true', `landed=${j.landed} blocked=${j.blocked} y_ok=${j.y_ok}`, j.landed === 'true' && j.blocked === 'false' && j.y_ok === 'true');
    }
    row('double rows present', '6', (a.double || []).length, (a.double || []).length === 6);
    const t = (a.tree || [])[0] || {};
    if (t.missing) row('jump over a tree', 'a tree with a clear run-up exists', 'missing', false);
    else {
      row('sprint jump over a tree: feet above the ground over the trunk (u)', '>= 8.6 (tallest tree)', t.over, n(t.over) >= 8.6);
      row('  ... passed the tree and landed free', 'past > 4, landed, not blocked', `past=${t.past} landed=${t.landed} blocked=${t.blocked}`, n(t.past) > 4 && t.landed === 'true' && t.blocked === 'false' && t.blocked_in_air === 'false');
      const g = (a.tree_ground || [])[0] || {};
      row('the same run without a jump still stops at the trunk', 'stopped', g.stopped_short, g.stopped_short === 'true');
    }
    const w = (a.water || [])[0] || {};
    if (w.missing) row('sprint jump at the lake', 'a shore with a clear run-up exists', 'missing', false);
    else row('sprint jump at the lake: into the water once, then back on the shore', 'in_water=true, dunks=1, landed, not blocked', `in_water=${w.in_water} dunks=${w.dunks} landed=${w.landed} blocked=${w.blocked}`, w.in_water === 'true' && w.dunks === '1' && w.landed === 'true' && w.blocked === 'false');
    const rv = (a.river || [])[0] || {};
    row('sprint jump at the river: across it, dry', 'across=true, dunks=0, landed, not blocked', `across=${rv.across} over_water=${rv.over_water} dunks=${rv.dunks} landed=${rv.landed} blocked=${rv.blocked}`, rv.across === 'true' && rv.over_water === 'true' && rv.dunks === '0' && rv.landed === 'true' && rv.blocked === 'false');
    const rf = (a.roof || [])[0] || {};
    row('a running double jump lands on a house roof, stays there, and walks off it to free ground', 'on, 3 to 6 u up, stays, off, not blocked', `on=${rf.on} up=${rf.up} stays=${rf.stays} off=${rf.off} blocked=${rf.blocked}`, rf.on === 'true' && n(rf.up) >= 3 && n(rf.up) <= 6 && rf.stays === 'true' && rf.off === 'true' && rf.blocked === 'false');
    const ch = (a.chase || [])[0] || {};
    row('a foe behind a house comes round it, not through it', 'through=0, gap under 2.7, went further than the straight line', `through=${ch.through} gap=${ch.gap} went=${ch.went} t=${ch.t}`, ch.through === '0' && n(ch.gap) < 2.7 && n(ch.went) > 8.5);
    const f = (a.foe || [])[0] || {};
    row('sprint jump over a foe: no duel', 'duel=false, high over it', `duel=${f.duel} over=${f.over}`, f.duel === 'false' && n(f.over) >= 2);
    const an = (a.anim || [])[0] || {};
    row('the hero figure takes the air pose on a jump', 'jump', an.action_in_air, an.action_in_air === 'jump');
    const ru = (a.rules || [])[0] || {};
    row('no jump in a dash, one double jump and no third in the air, no dash or prompt in the air', 'dash=true, double=true, others false/empty', `dash=${ru.dash} jump_in_dash=${ru.jump_in_dash} double_in_air=${ru.double_in_air} jump_in_air=${ru.jump_in_air} dash_in_air=${ru.dash_in_air} prompt="${ru.prompt_in_air}"`,
      ru.dash === 'true' && ru.jump_in_dash === 'false' && ru.double_in_air === 'true' && ru.jump_in_air === 'false' && ru.dash_in_air === 'false' && ru.prompt_in_air === '');
    let ok = true;
    for (const [label, spec, got, good] of rows) {
      if (!good) ok = false;
      notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
    }
    return { ok: ok && c.errors.length === 0, notes };
  }, true);
};

'use strict';

module.exports = function register({ ROOT, errorNotes, fs, lineOf, opts, path, scenario, sleep, solo, waitUntil }) {
  // ---- 4e2. the dungeon halls (docs/DUNGEONS.md, "Technical contract"; game/scripts/dungeon_bot.gd)

  // The steepest a hall's camera may look, degrees below level.
  const MAX_PITCH = 55;

  // One hall from its first floor to its clear by the hall robot. `rooms` must all be in its record, and `lines` printed; `also` is given everything it printed.
  function hallRun(ctx, id, { args = [], rooms = [], lines = [], seconds = 420, draws = 200, also = null }) {
    return solo(ctx, {
      args: ['--autoplay=dungeon', `--hall=${id}`, ...args], finish: /^HALL (DONE|FAILED)/, fail: /^HALL FAILED/, seconds,
      verify: (all) => {
        if (also) also(all);
        for (const r of rooms) if (!lineOf(all, new RegExp(`^HALL room=${r} `))) return `no record of room ${r}`;
        for (const re of lines) if (!lineOf(all, re)) return `no line matching ${re}`;
        const stuck = lineOf(all, /^UNSTUCK/);
        if (stuck) return `the hero was in a wall: ${stuck}`;
        // Indoors the hero runs as fast as on the land, and the camera never looks down from the ceiling (docs/DUNGEONS.md, "Movement").
        const [, top, land] = /top=([\d.]+) land=([\d.]+)/.exec(lineOf(all, /^HALL speed /)) || [];
        if (!(Math.abs(top - land) <= 0.1)) return `the hero's top speed in the hall was ${top} m/s, on the land it is ${land}`;
        const cams = all.map((l) => /^HALL cam pitch=(-?\d+) at=(\w+)/.exec(l)).filter(Boolean);
        if (!cams.some((m) => m[2] === 'back_wall')) return 'no camera sample at the start room\'s back wall';
        const steep = cams.find((m) => Number(m[1]) > MAX_PITCH);
        if (steep) return `the camera looks ${steep[1]} degrees down at ${steep[2]}, more than ${MAX_PITCH}`;
        const d = Number((/draws=(\d+)/.exec(lineOf(all, /^HALL DONE/)) || [])[1]);
        return d > draws ? `${d} draw calls in a frame, more than ${draws}` : '';
      },
    });
  }

  scenario('hall-test', 'the test hall, both floors: lever door, a duel on a beam, the fall and the way back, plate door, a duel with no dodging and no flask, the exit; and a reload goes back to the shrine rested at', async (ctx) => {
    const r = await hallRun(ctx, 'test_hall', {
      args: ['--skills=8'], rooms: ['yard', 'gallery', 'pit', 'landing', 'cell', 'narrow'], seconds: 240,
      lines: [/^HALL room=gallery .*falls=1 /, /^HALL EVENT duel_fall .*foe/, /^HALL IN test_hall floor=2 /, /^HALL CLEAR test_hall .*first=true seals=.*vaults/],
    });
    if (!r.ok) return r;
    // By hand, saving on: floor 2's shrine is rested at with E, then the page is loaded again without arguments.
    const relay = await ctx.newRelay();
    const c = await ctx.client('hall-reload');
    await c.start(ctx.base, ['--hall=test_hall', '--hall-floor=2'], [relay.url]);
    const until = async (re, s) => (await waitUntil([c], () => c.find(re), s)) === 'ok';
    const saved = () => c.page.evaluate(() => ((JSON.parse(localStorage.getItem('ashgrave_save_v1') || '{}').halls || {}).runs || {}).test_hall || {});
    const notes = [];
    if (!(await until(/^HALL IN test_hall floor=2 .*shrine=- /, 60))) notes.push('--hall --hall-floor=2 did not enter the hall');
    else {
      await sleep(1500);
      for (let i = 0; i < 12 && (await saved()).at !== 'shrine'; i++) {
        await c.page.keyboard.press('e');
        await sleep(700);
      }
      if ((await saved()).at !== 'shrine') notes.push('the shrine was not rested at (it is in reach from the start of the floor)');
      else {
        c.lines.length = 0;
        await c.page.goto(`${ctx.base}/index.html?relay=${encodeURIComponent(relay.url)}`);
        if (!(await until(/^HALL IN test_hall floor=2 .*shrine=shrine /, 60))) notes.push('a reload did not go back to the hall at its shrine');
      }
    }
    notes.push(...errorNotes([c]));
    await c.close();
    return { ok: notes.length === 0, notes: [...r.notes, ...notes, 'a reload goes back to the shrine: ' + (notes.length ? 'NO' : 'yes')] };
  });

  // The halls' own pack (docs/PERF_BUDGET.md, "The halls' pack"; game/scripts/descent.gd), as a player meets it: from an entrance on the land,
  // with the first fetch refused.
  scenario('hall-pack', 'the halls\' pack: the land fetches nothing of it; E at an entrance fetches it and enters the hall; a fetch that fails says so, E tries again and ESC goes back to the land', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('hall-pack');
    c.quality = 'safe';
    c.seed = JSON.stringify({ tutorial_done: true, version: 1, xpc: 1, ow_x: 72, ow_z: 16.5, skills: { blade: 5000, guard: 5000, agility: 5000 } });  // enough for the door
    const notes = [];
    const asked = [];
    let refuse = true;
    const goto = c.start.bind(c);
    const launch = goto(ctx.base, [], [relay.url]);
    while (!c.page) await sleep(50);
    c.page.on('request', (r) => { if (/halls_/.test(r.url())) asked.push(Date.now()); });
    await c.page.route(/halls_[0-9a-f]+\.wasm/, (route) => (refuse ? route.fulfill({ status: 404, body: '' }) : route.continue()));
    await launch;
    const mode = () => c.page.evaluate(() => { for (const k of Object.keys(localStorage)) { try { const o = JSON.parse(localStorage.getItem(k)); if (o && o.mode && o.run) return o.mode; } catch (e) {} } return ''; }).catch(() => '');
    const until = async (done, s, key) => { const end = Date.now() + s * 1000; while (Date.now() < end) { if (await done()) return true; if (key) await c.page.keyboard.press(key); await sleep(700); } return false; };
    const failed = () => c.lines.filter((l) => /^HALL FAILED the halls' files/.test(l)).length;
    if (!(await until(async () => (await mode()) === 'title', 60))) notes.push('the title did not come');
    if (asked.length) notes.push('the pack was fetched at the title');
    await c.page.keyboard.press('Enter');
    if (!(await until(async () => (await mode()) === 'land', 40))) notes.push('the land did not start');
    await sleep(2000);
    if (asked.length) notes.push('the pack was fetched on the land');
    if (!(await until(() => failed() === 1, 40, 'e'))) notes.push('a refused fetch was not told');
    if (opts.shots) await c.page.screenshot({ path: path.join(opts.shots, 'hall-pack-failed.png') });
    await sleep(500);
    await c.page.keyboard.press('Escape');
    if (!(await until(async () => (await mode()) === 'land', 40))) notes.push('ESC did not go back to the land');
    await sleep(1500);
    if (!(await until(() => failed() === 2, 40, 'e'))) notes.push('a second refused fetch was not told');
    refuse = false;
    await sleep(500);
    await c.page.keyboard.press('e');
    if (!(await until(() => c.find(/^HALL IN still_water floor=1 /), 60))) notes.push('E did not fetch it again and enter the hall');
    if (asked.length !== 3) notes.push(`${asked.length} fetches, want 3`);
    notes.push(...errorNotes([{ label: c.label, errors: c.errors.filter((e) => !/404/.test(e)) }]));
    await c.close();
    return { ok: notes.length === 0, notes: notes.length ? notes : ['nothing fetched on the land; refused twice and told; back to the land; then the hall'] };
  });

  scenario('lantern-pack', 'the Lantern House\'s pack: Ballusbag fetches nothing of it; L fetches it and opens the house; a fetch that fails says so, ESC goes back and E tries again; a hand cut off earlier waits for it with its stake out of the purse and is paid once', async (ctx) => {
    const relay = await ctx.newRelay();
    const notes = [];
    const until = async (done, s) => { const end = Date.now() + s * 1000; while (Date.now() < end) { if (await done()) return true; await sleep(500); } return false; };
    const row = { id: 'aa', kind: 'P', mode: 'solo', state: 'open', stake: 20, in: 0, back: 0, pay: 0, how: '', secret: '7'.padStart(32, '0'), answer: 'solo', start: { stacks: [20, 20, 20, 20], dealer: -1, bb: -1 }, moves: [], sid: 'gone', seen: 1, t: 1 };
    for (const old of [false, true]) {
      const c = await ctx.client(old ? 'lantern-old-hand' : 'lantern-pack');
      c.quality = 'safe';
      c.seed = JSON.stringify({ tutorial_done: true, version: 1, xpc: 1, ow_x: 3.4, ow_z: 28.2, gold: old ? 80 : 100, ...(old ? { lantern: { b: 'b1', sum: -20, held: 20 } } : {}) });
      if (old) c.book = JSON.stringify({ v: 1, book: 'b1', rev: 1, total: -20, base: 0, rows: [row] });
      let asked = 0;
      let refuse = true;
      const launch = c.start(ctx.base, [], [relay.url]);
      while (!c.page) await sleep(50);
      c.page.on('request', (r) => { if (/lantern_[0-9a-f]+\.wasm/.test(r.url())) asked++; });
      await c.page.route(/lantern_[0-9a-f]+\.wasm/, (route) => (refuse ? route.fulfill({ status: 404, body: '' }) : route.continue()));
      await launch;
      const mode = () => c.page.evaluate(() => { for (const k of Object.keys(localStorage)) { try { const o = JSON.parse(localStorage.getItem(k)); if (o && o.mode && o.run) return o.mode; } catch (e) {} } return ''; }).catch(() => '');
      const gold = () => c.page.evaluate(() => JSON.parse(localStorage.getItem('ashgrave_save_v1')).gold);
      const count = (re) => c.lines.filter((l) => re.test(l)).length;
      const shot = async (n) => { if (opts.shots) await c.page.screenshot({ path: path.join(opts.shots, `lantern-pack-${n}.png`) }); };
      if (!(await until(async () => (await mode()) === 'title', 60))) notes.push('the title did not come');
      if (old && (await gold()) !== 80) notes.push(`the purse at the title is ${await gold()}, want 80`);
      await c.page.keyboard.press('Enter');
      if (!(await until(async () => (await mode()) === 'land', 40))) notes.push('the land did not start');
      if (!old) {
        await sleep(4000);
        if (asked) notes.push('the pack was fetched before the door was opened');
        for (let n = 1; n < 3; n++) {
          if (!(await until(async () => { if (count(/^LANTERN FAILED/) === n) return true; await c.page.keyboard.press('l'); await sleep(1500); return count(/^LANTERN FAILED/) === n; }, 40))) notes.push(`refused fetch ${n} was not told`);
          await shot(`failed-${n}`);
          if (n === 1) { await c.page.keyboard.press('Escape'); await sleep(1500); await shot('back'); }
        }
        refuse = false;
        await c.page.keyboard.press('e');
        if (!(await until(() => count(/^LANTERN here/) === 1, 30))) notes.push('E did not fetch it again');
        await sleep(6000);
        await shot('house');
        if (asked !== 3) notes.push(`${asked} fetches, want 3`);
      } else {
        if (!(await until(() => asked > 0, 30))) notes.push('the pack was not asked for by the cut-off hand');
        await sleep(3000);
        if ((await gold()) !== 80) notes.push(`without the pack the purse is ${await gold()}, want 80`);
        refuse = false;
        if (!(await until(async () => (await gold()) !== 80, 60))) notes.push('the hand was not paid');
        await sleep(4000);
        const book = await c.page.evaluate(() => JSON.parse(localStorage.getItem('ashgrave_save_v1_book')));
        const r = book.rows[0] || { state: 'gone' };
        if (r.state !== 'closed' || (await gold()) !== 80 + r.pay || book.total !== r.pay - 20) notes.push(`purse ${await gold()}, row ${r.state} paid ${r.pay}, book ${book.total}`);
      }
      notes.push(...errorNotes([{ label: c.label, errors: c.errors.filter((e) => !/404/.test(e)) }]));
      await c.close();
    }
    return { ok: notes.length === 0, notes: notes.length ? notes : ['nothing fetched in the village; refused twice and told; then the house. A cut-off hand waits at 80, then is paid once'] };
  });

  scenario('hall-find', 'a new hero is told of the first hall by Old Hobb, finds its mark on the map, follows the embers to it on foot, is refused at the door for want of skill, and goes down once it has the levels', (ctx) => solo(ctx, {
    args: ['--autoplay=gather', '--find-bot'], finish: /^(HALL IN still_water|FIND FAILED|HALL FAILED)/, fail: /FAILED/, seconds: 240,
    verify: (all) => {
      for (const re of [/^FIND start known=false mark=! done=false/, /^FIND told quest=Find the red gate .* known=true /, /^FIND refused prompt=NEEDS BLADE 4, AGILITY 3$/, /^FIND door prompt=ENTER label=Hall of Still Water .*level 4.* step=Clear .* map=true/]) {
        if (!lineOf(all, re)) return `no line matching ${re}`;
      }
      return '';
    },
  }));

  // The movement pieces (docs/DUNGEONS.md, "Movement pieces"). Each crossing is failed on its first try and crossed on its second
  // (--answer=miss,perfect), so both ends of every piece are played: the fall, the climb back, and the crossing.
  scenario('hall-move', 'the hall of movement pieces, four floors: logs, a swinging weight, paper floors and wind, each fallen from once and then crossed, the skill side ways solved, no level-90 wall opened', async (ctx) => {
    const all = ['log_easy', 'log_hard', 'paper_easy', 'paper_hard', 'wind_easy', 'wind_hard'];
    return hallRun(ctx, 'test_move', {
      args: ['--skills=8', '--answer=miss,perfect'], rooms: ['log', 'broken', 'low1a', 'low1b', 'paper', 'torn', 'low2a', 'low2b', 'gale', 'storm', 'low3a', 'low3b', 'end3'], seconds: 300,
      lines: [...all.map((p) => new RegExp(`^HALL piece=${p} .*result=fell tries=1 `)), ...all.map((p) => new RegExp(`^HALL piece=${p} .*result=crossed tries=2 `)),
        ...['roots', 'sump', 'wall', 'forge'].map((p) => new RegExp(`^HALL piece=${p} .*result=solved`)), /src=weight/, /^HALL CLEAR test_move .*vaults/],
    });
  });

  scenario('hall-combat', 'the combat pieces and room laws (docs/DUNGEONS.md): every piece solved, every law fought under; then again with wrong answers first, so that each fail path is played and got past', async (ctx) => {
    const solved = ['sign_shown', 'sign_lan', 'sign_stat', 'sign_foe', 'shot_one', 'shot_two', 'line_one', 'line_two', 'gate_one', 'gate_two', 'bells_one', 'bells_two', 'shade']
      .map((id) => new RegExp(`^HALL piece=${id} .*result=solved `));
    const rooms = ['s_yard', 's_lan', 's_stat', 's_guard', 'd_one', 'd_two', 'l_one', 'l_two', 'g_one', 'g_two', 'b_one', 'b_two', 'w_dark', 'w_wind', 'w_seal', 'w_quiet', 'w_near', 'w_ink'];
    const clean = await hallRun(ctx, 'test_combat', { args: ['--skills=12'], rooms, lines: solved, seconds: 420 });
    if (!clean.ok) return clean;
    const missed = await hallRun(ctx, 'test_combat', {
      args: ['--skills=20', '--hallmiss=3'], rooms, seconds: 480,
      lines: [...solved, /^HALL piece=bells_two .*result=rose /, /^HALL piece=sign_lan .*result=ambush /, /^HALL piece=wake_a .*result=woken /, /^HALL piece=shot_two .*result=reset .*why=order/,
        /^HALL piece=shot_one .*missed=1 /, /^HALL piece=line_two .*result=out .*why=order/, /^HALL piece=gate_one .*result=dropped /, /^HALL piece=wake_g .*result=woken /],
    });
    return { ok: missed.ok, notes: [...clean.notes, ...missed.notes] };
  });

  scenario('hall-pine', 'the root knot and the law regrow (docs/DUNGEONS.md, "Court of the Old Pine"): a knot, a pair, a kept one and a loud one cut; a foe that mends; then with wrong cuts first, so that a loud root wakes its sleeper', async (ctx) => {
    const rooms = ['tp_a', 'tp_b', 'tp_c', 'tp_d'];
    const solved = ['tp_one', 'tp_left', 'tp_right', 'tp_kept', 'tp_loud'].map((p) => new RegExp(`^HALL EVENT piece_solved .*"${p}"`));
    const clean = await hallRun(ctx, 'test_pine', { args: ['--skills=10'], rooms, lines: [...solved, /^HALL EVENT duel_mend /, /^HALL CLEAR test_pine /], seconds: 300 });
    if (!clean.ok) return clean;
    const missed = await hallRun(ctx, 'test_pine', { args: ['--skills=12', '--hallmiss=3'], rooms, seconds: 420,
      lines: [...solved, /^HALL piece=tp_loud type=knot result=ambush /, /^HALL CLEAR test_pine /] });
    return { ok: missed.ok, notes: [...clean.notes, ...missed.notes.map((n) => 'with wrong cuts first: ' + n)] };
  });

  scenario('hall-wheel', 'the prayer wheels: a slow one and a quick one that turns about, struck slat by slat, a painted door run through and a note read; then again with wrong throws first: a dart is turned, a sleeper hears the bell', async (ctx) => {
    const solved = ['tl_one', 'tl_two'].map((id) => new RegExp(`^HALL piece=${id} type=wheel result=solved `));
    const rooms = ['tl_easy', 'tl_hard', 'tl_back'];
    const clean = await hallRun(ctx, 'test_wheel', { args: ['--skills=14'], rooms, lines: [...solved, /^HALL piece=tl_one .*veil=true/, /^HALL piece=tl_two .* first=true /, /^HALL piece=tl_paint type=secret result=solved /, /^HALL CLEAR test_wheel /], seconds: 300 });
    if (!clean.ok) return clean;
    const missed = await hallRun(ctx, 'test_wheel', { args: ['--skills=20', '--hallmiss=3'], rooms, seconds: 360,
      lines: [...solved, /^HALL piece=tl_one .*result=miss .*why=plain/, /^HALL piece=tl_two .*result=miss tries=3 /, /^HALL piece=tl_heard .*result=woken /, /^HALL CLEAR test_wheel /] });
    return { ok: missed.ok, notes: [...clean.notes, 'with wrong throws first:', ...missed.notes] };
  });

  // The war drums and the law of the kept beat (docs/DUNGEONS.md, "The Hollow Drum"; dungeon_piece_drum.gd, duel_laws.gd `tempo`).
  scenario('hall-drum', 'the drum test hall: plain drums, quickening drums and call-and-answer drums met beat for beat, a duel under the drum\'s beat; then again with wrong answers first (early, late, wrong side), and the misses wake what was listening', async (ctx) => {
    const solved = ['td_one', 'td_two', 'td_three'].map((id) => new RegExp(`^HALL piece=${id} type=drum result=solved `));
    const rooms = ['td_plain', 'td_echo', 'td_law'];
    const clean = await hallRun(ctx, 'test_drum', { args: ['--skills=14'], rooms, lines: [...solved, /^HALL room=td_law .*laws=tempo /, /^HALL CLEAR test_drum /], seconds: 300 });
    if (!clean.ok) return clean;
    const missed = await hallRun(ctx, 'test_drum', {
      args: ['--skills=20', '--hallmiss=3'], rooms, seconds: 360,
      lines: [...solved, /^HALL piece=td_one .*result=reset .*why=wrong/, /^HALL piece=td_two .*result=reset .*why=early/, /^HALL piece=td_three .*result=reset .*why=late/, /^HALL piece=td_heard .*result=woken /],
    });
    return { ok: missed.ok, notes: [...clean.notes, ...missed.notes] };
  });

  // The Glass Kiln's own piece and law (docs/DUNGEONS.md, "The Glass Kiln"), in the small hall test_glass.
  scenario('hall-glass', 'the shard gallery and the law brittle: the gallery crossed by dodging through its sheets and a duel fought under the law; then with the first two sheets let through, so that the hero is cut, set back and crosses on a later try', async (ctx) => {
    const rooms = ['tg_yard', 'tg_pipes', 'tg_end'];
    const clean = await hallRun(ctx, 'test_glass', { args: ['--skills=24'], rooms, seconds: 300,
      lines: [/^HALL piece=tg_shards type=shards result=crossed tries=1 first=1 /, /^HALL piece=tg_shards .*grade=(perfect|ok) /, /^HALL room=tg_end .*laws=brittle /, /^HALL CLEAR test_glass /] });
    if (!clean.ok) return clean;
    const missed = await hallRun(ctx, 'test_glass', { args: ['--skills=24', '--hallmiss=2'], rooms, seconds: 300,
      lines: [/^HALL piece=tg_shards .*grade=hit /, /^HALL piece=tg_shards type=shards result=hit /, /^HALL piece=tg_shards type=shards result=crossed tries=3 /, /^HALL CLEAR test_glass /] });
    return { ok: missed.ok, notes: [...clean.notes, ...missed.notes] };
  });

  // The Midnight Noodle House's own piece and law (docs/DUNGEONS.md, "The Midnight Noodle House"), in the small hall test_noodle.
  scenario('hall-noodle', 'the pour and the law steam: a sliding row, a blind bowl and a plain row ladled to their lines and a duel fought under the steam; then with the first pour of each run over, so that the hero is scalded and pours again', async (ctx) => {
    const rooms = ['tn_yard', 'tn_pass', 'tn_end'];
    const solved = (id, more) => new RegExp(`^HALL piece=${id} type=pour result=solved tries=${more}`);
    const clean = await hallRun(ctx, 'test_noodle', { args: ['--skills=28'], rooms, seconds: 300,
      lines: [solved('tn_slide', '0 first=true .*slide=0\\.5 '), solved('tn_blind', '0 first=true .*blind=true '), solved('tn_plain', '0 first=true '), /^HALL room=tn_end .*laws=steam /, /^HALL CLEAR test_noodle /] });
    if (!clean.ok) return clean;
    const missed = await hallRun(ctx, 'test_noodle', { args: ['--skills=28', '--hallmiss=1'], rooms, seconds: 300,
      lines: [/^HALL piece=tn_plain type=pour result=spilt tries=1 .*why=over /, solved('tn_slide', '1 '), solved('tn_blind', '1 '), solved('tn_plain', '1 '), /^HALL room=tn_pass .*dmg=[1-9]/, /^HALL CLEAR test_noodle /] });
    return { ok: missed.ok, notes: [...clean.notes, ...missed.notes] };
  });
  // Those who live in the halls (docs/DUNGEONS.md, "Dwellers"; dungeon_piece_dweller.gd), one of each kind of ask, in the small hall test_dweller.
  scenario('hall-dweller', 'three dwellers of a test hall: each is talked to, its ask (a fact, a fight won unhurt, a quiet crossing) met and paid for, and one opens a side vault; the hall clears the same with all of them left alone; and by hand, one who has asked still knows it after a reload', async (ctx) => {
    const rooms = ['te_yard', 'te_ring', 'te_hush', 'te_end'];
    const asks = { te_fact: 'fact', te_knight: 'unhurt', te_quiet: 'quiet', te_errand: 'fact' };  // te_errand: an errand, met by te_fact's being paid (`paid:`)
    const talked = Object.entries(asks).flatMap(([id, ask]) => [new RegExp(`^HALL dweller=${id} state=met ask=${ask} `), new RegExp(`^HALL dweller=${id} state=done ask=${ask} .*gift=`)]);
    const clean = await hallRun(ctx, 'test_dweller', { args: ['--skills=12'], rooms: [...rooms, 'te_vault'], seconds: 240,
      lines: [...talked, /^HALL dweller=te_errand state=done .*gift=.*the_Test_Pair/, /^HALL dweller=te_fact state=asked /, /^HALL dweller=te_knight state=asked /, /^HALL CLEAR test_dweller .*vaults/] });
    if (!clean.ok) return clean;
    let spoke = '';
    const alone = await hallRun(ctx, 'test_dweller', { args: ['--skills=12', '--hall-side=0'], rooms, lines: [/^HALL CLEAR test_dweller /], seconds: 240, also: (all) => { spoke = lineOf(all, /^HALL dweller=/); } });
    if (!alone.ok) return alone;
    const notes = spoke ? [`a robot that takes nothing on the side talked to one: ${spoke}`] : [];
    // By hand, saving on: E until the asker at the start has asked, then the page is loaded again without arguments.
    const relay = await ctx.newRelay();
    const c = await ctx.client('hall-dweller-reload');
    await c.start(ctx.base, ['--hall=test_dweller'], [relay.url]);
    const until = async (re, s) => (await waitUntil([c], () => c.find(re), s)) === 'ok';
    if (!(await until(/^HALL IN test_dweller /, 60))) notes.push('--hall=test_dweller did not enter the hall');
    else {
      await sleep(1500);
      for (let i = 0; i < 25 && !c.find(/^HALL dweller=te_fact state=asked /); i++) {
        await c.page.keyboard.press('e');
        await sleep(700);
      }
      if (!c.find(/^HALL dweller=te_fact state=asked /)) notes.push('E by hand did not talk to the asker (it is in reach from the start)');
      else {
        c.lines.length = 0;
        await c.page.goto(`${ctx.base}/index.html?relay=${encodeURIComponent(relay.url)}`);
        if (!(await until(/^HALL dweller=te_fact state=asked from=save/, 60))) notes.push('after a reload the asker had forgotten');
      }
    }
    notes.push(...errorNotes([c]));
    await c.close();
    return { ok: notes.length === 0, notes: [...clean.notes, ...alone.notes, ...notes, 'a reload keeps what was asked: ' + (notes.length ? 'NO' : 'yes')] };
  });

  // A hall cleared before (docs/DUNGEONS.md, "A hall cleared before"): the terms (dungeon_piece_terms.gd) and the uninvited guest (dungeon_piece_guest.gd), in test_dweller.
  scenario('hall-terms', 'a hall cleared before: with no terms and with all three it clears under what was taken and no more; its guest is met and refused, fought and beaten, and beaten again for less; a first visit has neither; by hand with the keys the terms are ticked, kept by a reload with the guest in its place, and fixed once the first room is left; a run begun before there were terms keeps its one law', async (ctx) => {
    const H = 'test_dweller';
    const notes = [];
    const ran = [];
    const run = async (what, args, lines, never) => {
      let bad = '';
      const r = await hallRun(ctx, H, { args: ['--skills=12', '--hall-side=0', ...args], lines, seconds: 240, also: (all) => { bad = never ? lineOf(all, never) : ''; } });
      ran.push(...r.notes);
      if (!r.ok) notes.push(`${what}: failed`);
      else if (bad) notes.push(`${what}: ${bad}`);
      return r.ok;
    };
    if (!(await run('a first visit', [], [/^HALL CLEAR .*first=true/], /^HALL (terms|guest)=|^HALL CLEAR .*law=|^HALL room=.*laws=\S*(wind|oath)/))) return { ok: false, notes: [...ran, ...notes] };
    await run('no terms, guest refused', ['--hall-return=1', '--hall-terms=none', '--hall-guest=refuse'], [/^HALL terms=none sealed=1/, /^HALL guest=\S+ state=asked times=0/, /^HALL guest=\S+ state=refused times=0/, /^HALL CLEAR .*first=false/],
      /^HALL GUESTFIGHT|^HALL CLEAR .*law=|^HALL room=.*laws=\S*(wind|oath)/);
    await run('all terms, guest beaten', ['--hall-return=1', '--hall-terms=all', '--hall-guest=fight'], [/^HALL terms=wind\+no_dodge\+oath sealed=1/, /^HALL GUESTFIGHT won=1/, /^HALL guest=\S+ state=won times=1/, /^HALL guest=\S+ gift=.*The_Test_Oar/,
      /^HALL room=te_ring .*laws=wind,no_dodge,oath/, /^HALL CLEAR .*law=wind\+no_dodge\+oath$/]);
    await run('guest beaten again', ['--hall-return=2', '--hall-terms=wind', '--hall-guest=again'], [/^HALL guest=\S+ at=te_ring/, /^HALL guest=\S+ state=won times=2/, /^HALL guest=\S+ gift=3_garlic$/, /^HALL CLEAR .*law=wind$/]);
    // By hand, saving on, with the keys alone. The paper opens by itself; the first arrow puts the ring on the first law.
    const relay = await ctx.newRelay();
    const c = await ctx.client('hall-terms-hand');
    const until = async (re, s) => (await waitUntil([c], () => c.find(re), s)) === 'ok';
    const load = async () => { c.lines.length = 0; await c.page.goto(`${ctx.base}/index.html?relay=${encodeURIComponent(relay.url)}`); };
    const saved = () => c.page.evaluate((h) => ((JSON.parse(localStorage.getItem('ashgrave_save_v1') || '{}').halls || {}).runs || {})[h] || {}, H);
    const key = async (k, ms = 0) => { await c.page.keyboard.press(k, { delay: ms }); await sleep(450); };
    await c.start(ctx.base, [`--hall=${H}`, '--hall-return=1'], [relay.url]);
    const hand = async () => {
      if (!(await until(/^HALL terms=none sealed=0/, 60))) return 'the terms were not open';
      if (!(await until(/^HALL guest=\S+ at=te_yard/, 5))) return 'no guest in its first place';
      for (let i = 0; i < 40 && !(await saved()).asked; i++) await sleep(300);
      if (!(await saved()).asked) return 'the paper did not open by itself';
      await sleep(600);
      for (const k of ['ArrowDown', 'Enter', 'ArrowDown', 'Enter', 'ArrowDown', 'Enter', 'Enter']) await key(k);  // three on, the last off again
      const two = JSON.stringify((await saved()).terms);
      if (two !== '["wind","no_dodge"]') return `the keys took ${two}, not the first two laws`;
      await load();
      if (!(await until(/^HALL terms=wind\+no_dodge sealed=0/, 60))) return 'a reload lost the terms';
      if (!(await until(/^HALL guest=\S+ at=te_yard/, 5))) return 'a reload moved the guest';
      await sleep(1500);
      const r = await saved();
      if (r.sealed) return 'the terms were fixed before the first room was left';
      // The lever by the door is out of a key's easy reach: the run is moved on as the robot's would be, past the first room.
      await c.page.evaluate((h) => { const k = 'ashgrave_save_v1'; const s = JSON.parse(localStorage.getItem(k)); const t = s.halls.runs[h]; t.sealed = true; t.pieces.guest = { state: 'asked' }; localStorage.setItem(k, JSON.stringify(s)); }, H);
      await load();
      if (!(await until(/^HALL terms=wind\+no_dodge sealed=1/, 60))) return 'fixed terms came back open';
      if (!(await until(/^HALL guest=\S+ state=refused from=save/, 5))) return 'the guest had forgotten it was asked';
      // A run begun before there were terms: one law, no `terms`.
      await c.page.evaluate((h) => { const k = 'ashgrave_save_v1'; const s = JSON.parse(localStorage.getItem(k)); const t = s.halls.runs[h]; delete t.terms; delete t.sealed; delete t.asked; t.law = 'oath'; localStorage.setItem(k, JSON.stringify(s)); }, H);
      await load();
      if (!(await until(/^HALL terms=oath sealed=1/, 60))) return 'a run with one law from before lost it';
      return '';
    };
    const why = await hand();
    if (why) notes.push(`by hand: ${why}`);
    notes.push(...errorNotes([c]));
    await c.close();
    return { ok: notes.length === 0, notes: [...ran, ...notes, 'terms and guest by hand, and after reloads: ' + (notes.length ? 'NO' : 'yes')] };
  });

  // The halls for players, each from its door to its clear by the perfect robot at the hall's own level. Every hall of the data
  // whose entrance is not a test one, and the first three by name, so that one not built yet says so. Long: full run only.
  const HALLS_DATA = JSON.parse(fs.readFileSync(path.join(ROOT, 'game', 'data', 'dungeons.json'), 'utf8')).halls;
  const PLAYER_HALLS = [...new Set(['still_water', 'lantern_vault', 'paper_keep', ...Object.keys(HALLS_DATA).filter((h) => !(HALLS_DATA[h].entrance || {}).test)])];
  for (const id of PLAYER_HALLS) {
    scenario(`hall-${id}`, `the hall ${id}, every floor, played to its clear by the perfect robot at the hall's level`, async (ctx) => {
      const hall = HALLS_DATA[id];
      if (!hall) return { ok: true, skipped: true, notes: [`no hall ${id} in game/data/dungeons.json yet: nothing to play`] };
      let seen = [];
      const r = await hallRun(ctx, id, {
        args: ['--hall-level=own', '--seed=1'], seconds: 2400,
        lines: [new RegExp(`^HALL CLEAR ${id} `), ...hall.floors.map((f, n) => new RegExp(`^HALL SUM floor=${n + 1} `))],
        also: (lines) => { seen = lines; },
      });
      // Under-floors and side rooms need not be entered: a room missed is told, not failed.
      const missed = hall.floors.flatMap((f, n) => f.rooms.filter((q) => !lineOf(seen, new RegExp(`^HALL room=${q.id} .*floor=${n + 1} `))).map((q) => `${n + 1}:${q.id}`));
      if (missed.length) r.notes.push(`rooms not entered: ${missed.join(', ')}`);
      r.notes.push(...seen.filter((l) => /^HALL (SUM|RETRY)/.test(l)));
      // One hall, its last floor, as if cleared once before: it keeps the first law of its data's `return`.
      if (r.ok && id === 'still_water') {
        const law = hall.return[0];
        const again = await hallRun(ctx, id, { args: ['--hall-level=own', '--seed=1', '--hall-floor=3', '--hall-return=1'], seconds: 900,
          lines: [new RegExp(`^HALL CLEAR ${id} .*first=false .*law=${law}$`), new RegExp(`^HALL room=.* laws=\\S*${law}`)] });
        return { ok: again.ok, notes: [...r.notes, 'again, with its law of return:', ...again.notes] };
      }
      return r;
    }, true);
  }

  // The balance log (tools/dungeon_log.js, dungeon_log.gd): a table comes out of a robot's run, jitter and wrong tries reach it,
  // and a person can copy a run: from the map of a hall, and from the words shown on the land after a clear.
  scenario('hall-log', 'the balance log: tools/dungeon_log.js makes its tables of the test halls; a person copies the run log from the hall\'s map and after a clear, the last ten are kept, and the copied text goes through the same table', async (ctx) => {
    const notes = [];
    const bad = (t) => notes.push(`FAIL: ${t}`);
    const out = fs.mkdtempSync(path.join(require('os').tmpdir(), 'hall-log-'));
    const tool = (args) => new Promise((resolve) => require('child_process').execFile(process.execPath, [path.join(ROOT, 'tools', 'dungeon_log.js'), ...args], { maxBuffer: 1 << 26 }, (e, text, err) => resolve({ code: e ? e.code || 1 : 0, text, err })));
    for (const [hall, model, wants] of [
      ['test_hall', 'perfect', [/\| perfect \| 1\/1 \|/, /^\| 1 gallery \| perfect \|.*\| beam \|/m, /^\| lever \| lever \| free \| perfect \| 1 \| 100% \|/m]],
      ['test_log', 'new', [/^\| 1 bench \| new \|/m, /^\| swing \| logfake_swing \| taught \| new \| 1 \| \d+% \|.*margin -?\d+/m, /^\| order \| logfake_order \|/m]]]) {
      const r = await tool(['--hall', hall, '--models', model, '--seeds', '1', '--out', out, '--copy', 'none', '--timeout', '300']);
      if (r.code !== 0) bad(`dungeon_log.js on ${hall} ended with ${r.code}: ${r.err.slice(-300)}`);
      for (const re of wants) if (!re.test(r.text)) bad(`${hall}: no table line like ${re}`);
      if (!fs.readdirSync(out).some((f) => f.endsWith(`-${hall}.json`))) bad(`${hall}: no raw file`);
      notes.push(...r.err.split('\n').filter((l) => /seed 1:/.test(l)));
    }
    // By hand: a save in front of the exit of test_log's last floor, with ten clears kept already.
    const relay = await ctx.newRelay();
    const c = await ctx.client('hall-copy', { width: 1280, height: 720, dpr: 1 });
    const row = (floor, room, more) => ({ floor, room, at: 0, t: 40, dmg: 12, falls: 1, tries: 2, flasks: 1, ...more });
    c.seed = JSON.stringify({ tutorial_done: true, version: 1, xpc: 1, halls: { here: 'test_log', done: {}, log: { test_log: Array.from({ length: 10 }, (_, i) => `HALL LOG test_log t=${100 + i} cleared=1 level=5 hp=130 build=1 day=2026-01-01\nfloor room t dmg falls tries flasks duels lost laws pieces\n1 bench 40 0 0 1 0 0 0 - -`) },
      runs: { test_log: { floor: 2, at: '', t: 95, facts: { 'piece:swing2': true, 'room:last': true }, gone: [], spared: [], pieces: {}, rows: [row(1, 'bench', { duels: 1, lost: 1, laws: 'beam,oath', pieces: { swing: { type: 'logfake_swing', fails: 2, ok: 1, t: 33 } } }), row(1, 'ring')] } } } });
    await c.start(ctx.base, [], [relay.url]);
    const until = async (re, s) => (await waitUntil([c], () => c.find(re), s)) === 'ok';
    const copied = () => c.page.evaluate(() => window.__hallLog || '');
    if (!(await until(/^HALL IN test_log floor=2 /, 90))) bad('the seeded save did not wake in the hall');
    else {
      // Past the title, open the map and press the words (dungeon_hud.gd _log_at).
      for (let i = 0; i < 12 && !(await copied()); i++) {
        await sleep(1500);
        if (i < 2) await c.page.mouse.click(640, 430);
        else {
          await c.page.keyboard.press('m');
          await sleep(1200);
          if (process.env.HALL_SHOTS) await c.page.screenshot({ path: path.join(process.env.HALL_SHOTS, 'hall-log-map.png') });
          await c.page.mouse.click(200, 650);
          await sleep(800);
          if (!(await copied())) await c.page.keyboard.press('Escape');
        }
      }
      const first = await copied();
      if (!/^HALL LOG test_log t=9\d+ cleared=0 /.test(first)) bad(`the map did not copy the run going on: "${first.slice(0, 80)}"`);
      if ((first.match(/^HALL LOG /gm) || []).length !== 11) bad(`the copy from the map holds ${(first.match(/^HALL LOG /gm) || []).length} runs, wanted this one and ten`);
      if (!/^1 +bench +40 +12 +1 +2 +1 +1 +1 +beam,oath +swing\/logfake_swing\/2\/1\/33$/m.test(first)) bad('the copied row is not the row of the save');
      // Out by the exit, which is in reach, and the words on the land.
      await c.page.evaluate(() => { window.__hallLog = ''; });
      await c.page.keyboard.press('m');
      for (let i = 0; i < 12 && !c.find(/^HALL CLEAR /); i++) { await sleep(900); if (i % 2) await c.page.keyboard.press('Escape'); await c.page.keyboard.press('e'); }
      if (!c.find(/^HALL CLEAR test_log /)) bad('E at the exit did not clear the hall');
      await sleep(6000);
      if (process.env.HALL_SHOTS) await c.page.screenshot({ path: path.join(process.env.HALL_SHOTS, 'hall-log-land.png') });
      for (let i = 0; i < 6 && !(await copied()); i++) { await c.page.mouse.click(640, 144); await sleep(900); }
      const text = await copied();
      // Writing is the page's own right after a press; reading it back is only this check's.
      await c.page.context().grantPermissions(['clipboard-read'], { origin: ctx.base });
      const board = await c.page.evaluate(() => navigator.clipboard.readText().catch((e) => String(e)));
      if (board.trim() !== text.trim()) bad(`the clipboard does not hold the log: "${board.slice(0, 80)}"`);
      if (!/^HALL LOG test_log t=\d+ cleared=1 /.test(text)) bad(`the words after the clear did not copy it: "${text.slice(0, 80)}"`);
      if ((text.match(/^HALL LOG /gm) || []).length !== 10) bad('more or fewer than ten clears are kept');
      const file = path.join(out, 'human.txt');
      fs.writeFileSync(file, text || first);
      const raw = fs.readdirSync(out).find((f) => f.endsWith('-test_log.json'));
      const both = await tool(['--paste', file, '--raw', path.join(out, raw || 'none')]);
      if (!/^\| human \| 10\/10 \|/m.test(both.text) || !/^\| new \| [01]\/1 \|/m.test(both.text)) bad(`the pasted log is not beside the robot's: ${both.err.slice(-200)}`);
    }
    notes.push(...errorNotes([c]));
    await c.close();
    fs.rmSync(out, { recursive: true, force: true });
    return { ok: !notes.some((n) => /^FAIL|script error/.test(n)), notes };
  }, true);
};

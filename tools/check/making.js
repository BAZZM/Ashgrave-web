'use strict';

module.exports = function register({ errorNotes, fs, path, scenario, sleep, waitUntil }) {
  // ---- 4b8. Old Sumi's rematches (bouts.gd, world_hud_bouts.gd, data/bouts.json; bouts_bot.gd; docs/BOUTS.md): his page is
  // pressed as a pointer presses it, a painted boss is fought and beaten and one lost to, and the story is read before and
  // after. BOUTS_SHOTS=DIR takes pictures (BOUTS_PAINT=gaz,king names the bosses to paint for them).
  scenario('bouts', 'Old Sumi\'s ring: it lies on clear ground, a boss not beaten is a bare sheet, a door too high and a thin purse are refused, the fee is taken, the ink stands up as the boss with its own trick, a win pays and opens the next rank, a loss keeps the rank, and no quest, flag or first-time drop changes', async (ctx) => {
    const shots = process.env.BOUTS_SHOTS || '';
    const relay = await ctx.newRelay();
    const c = await ctx.client('bouts', shots ? { width: 1280, height: 760, dpr: 1 } : undefined);
    c.look = 'cel';
    c.stopRe = /^BOUTSBOT end/;
    const args = ['--start=act3', '--autoplay=gather', `--bouts-bot=${shots ? 'show' : 'ways'}`];
    if (shots && process.env.BOUTS_PAINT) args.push(`--bouts-paint=${process.env.BOUTS_PAINT}`);
    await c.start(ctx.base, args, [relay.url]);
    let taken = 0;
    const end = Date.now() + 400 * 1000;
    while (Date.now() < end && !c.find(/^BOUTSBOT end/) && !c.errors.length) {
      await sleep(100);
      const due = shots ? c.lines.filter((l) => /^BOUTSBOT view/.test(l)) : [];
      if (taken < due.length) {
        fs.mkdirSync(shots, { recursive: true });
        await c.page.screenshot({ path: path.join(shots, `bouts-${due[taken++].split(' ')[2]}.png`) }).catch(() => {});
      }
    }
    const notes = errorNotes([c]);
    const want = shots ? [] : ['ground', 'near', 'hello', 'page', 'bare', 'door', 'purse', 'one_rank', 'fee', 'stands_up', 'ink', 'won', 'prize', 'story', 'next_rank', 'harder', 'lost', 'all'];
    let good = notes.length === 0;
    for (const w of want) {
      const line = c.find(new RegExp(`^BOUTSBOT ${w} `)) || 'no line';
      const ok = / ok=true/.test(line);
      good = good && ok;
      notes.push(`${ok ? 'ok ' : 'BAD'} ${line === 'no line' ? w + ': no line' : line.replace('BOUTSBOT ', '')}`);
    }
    for (const l of c.lines.filter((x) => /^(BOUTS |BOUTSBOT (was|now)|DUELEND)/.test(x))) notes.push(l);
    await c.close();
    return { ok: good, notes };
  }, true);

  // ---- 4b8. The last bonsai by Old Sumi's ring (bonsai.gd, bonsai_law.gd, data/bonsai.json; docs/BOUTS.md).
  // BOUTS_SHOTS=DIR takes pictures as it goes, BOUTS_SIZE=WxH of that size (BOUTS_ARGS: more game arguments).
  scenario('bonsai', 'the last bonsai: only a true code is read, one code gives everybody one order, a beaten boss is a leaf however it ended, three leaves make a spar of twelve, nothing in the save moves but his own page; a day has one cutting and pays once, a leaf kept every time turns gold, and eight of those open the whole tree', (ctx) => ringTrial(ctx, 'bonsai'), true);
  scenario('moon', 'Cut the Moon: one earned leaf, a false reflection, an adaptive retry and no farmable rewards', (ctx) => ringTrial(ctx, 'moon'), true);

  async function ringTrial(ctx, mode) {
    const shots = process.env.BOUTS_SHOTS || '';
    const [width, height] = (process.env.BOUTS_SIZE || '1280x760').split('x').map(Number);
    const relay = await ctx.newRelay();
    const c = await ctx.client(mode, shots ? { width, height, dpr: 1 } : undefined);
    c.look = 'cel';
    c.stopRe = /^BOUTSBOT end/;
    await c.start(ctx.base, ['--start=act3', '--autoplay=gather', `--bouts-bot=${mode}`, ...(shots && mode === "moon" ? ["--moon-view"] : []), ...(process.env.BOUTS_ARGS || '').split(' ').filter(Boolean)], [relay.url]);
    let taken = 0;
    const end = Date.now() + 400 * 1000;
    while (Date.now() < end && !c.find(/^BOUTSBOT end/) && !c.errors.length) {
      await sleep(100);
      const due = shots ? c.lines.filter((l) => /^BOUTSBOT view/.test(l)) : [];
      if (taken < due.length) {
        fs.mkdirSync(shots, { recursive: true });
        await c.page.screenshot({ path: path.join(shots, `${due[taken++].split(' ')[2]}.png`) }).catch(() => {});
      }
    }
    const notes = errorNotes([c]);
    let good = notes.length === 0;
    const checks = mode === 'moon' ? ['moon_locked', 'moon_button', 'moon_up', 'moon_lie', 'moon_teach', 'moon_free'] : ['code', 'orders', 'none', 'grown', 'tree', 'picked', 'stands_up', 'over', 'untouched', 'daily', 'paid', 'gilt', 'whole', 'title', 'today', 'keys', 'locked', 'tree_up', 'tree_over', 'stays'];
    for (const w of checks) {
      const line = c.find(new RegExp(`^BOUTSBOT ${w} `)) || 'no line';
      const ok = / ok=true/.test(line);
      good = good && ok;
      notes.push(`${ok ? 'ok ' : 'BAD'} ${line === 'no line' ? w + ': no line' : line.replace('BOUTSBOT ', '')}`);
    }
    for (const l of c.lines.filter((x) => /^(BOUTS |SPAR |BOUTSBOT moved)/.test(x))) notes.push(l);
    if (mode === 'moon') {
      const reads = c.lines.filter(l => /^SPAR \d+ moon /.test(l));
      if (!c.find(/^BOUTSBOT end/) || reads.length !== 6 || !c.find(/^BOUTS spar moon kept=0 of=6 /)) {
        good = false;
        notes.push('expected six unanswered cuts, zero kept, and a clean return');
      }
    }
    await c.close();
    return { ok: good, notes };
  }

  // ---- 4b8. What is made (making.gd, arms.gd "Re-forging"; makers_bot.gd; docs/MAKING.md). MAKERS_SHOTS=DIR takes its pictures.
  scenario('makers', 'meals eaten in the bag work for a few fights, one at a time; nine paper charms are made and do what they say; a whetstone is made and one a day bought; a weapon and a helm are forged again and either is kept; a daruma saves the hero once; a reward already owned is a spare', async (ctx) => {
    const shots = process.env.MAKERS_SHOTS || '';
    const relay = await ctx.newRelay();
    const c = await ctx.client('makers', shots ? { width: 1100, height: 760 } : undefined);
    c.look = 'cel';
    c.stopRe = /^MAKERS end/;
    await c.start(ctx.base, ['--start=act2', '--autoplay=gather', `--makers-bot=${shots ? 'show' : 'ways'}`], [relay.url]);
    let taken = 0;
    const end = Date.now() + 240 * 1000;
    while (Date.now() < end && !c.find(/^MAKERS end/) && !c.errors.length) {
      await sleep(100);
      const due = shots ? c.lines.filter((l) => /^MAKERS view/.test(l)) : [];
      if (taken < due.length) {
        fs.mkdirSync(shots, { recursive: true });
        await c.page.screenshot({ path: path.join(shots, `makers-${due[taken++].split(' ')[2]}.png`) }).catch(() => {});
      }
    }
    const notes = errorNotes([c]);
    const want = ['cooked', 'eaten', 'asks_first', 'in_its_place', 'auto_off', 'auto_on', 'charms_made', 'magpie', 'lucky_cat', 'fat_purse', 'a_day', 'stone_made', 'stone_bought', 'one_a_day', 'anvil', 'asked',
      'offered', 'dearer', 'kept_in_the_save', 'old_kept', 'tricks', 'bounded', 'helm', 'helm_quirk', 'rewards', 'no_doubles', 'fight', 'daruma', 'once', 'worn_off'];
    let good = notes.length === 0;
    for (const w of want) {
      const line = c.find(new RegExp(`^MAKERS ${w} `)) || 'no line';
      const ok = / ok=true/.test(line);
      good = good && ok;
      notes.push(`${ok ? 'ok ' : 'BAD'} ${line === 'no line' ? w + ': no line' : line.replace('MAKERS ', '')}`);
    }
    await c.close();
    return { ok: good, notes };
  }, true);

  // ---- 4b8. The Tally Post, the marked, what turns up while gathering, and the skills' marks (hunts.gd, world_hud_hunts.gd,
  // finds.gd, skill_marks.gd; hunts_bot.gd; docs/HUNTS.md). HUNTS_SHOTS=DIR takes the pictures.
  scenario('hunts', 'the Tally Post: three slips to choose from, a streak, a hunt paid with its prize, an old save\'s hunt; a marked foe with its lantern that only a contract lets you fight, its bounty; finds while gathering; every skill\'s seven marks', async (ctx) => {
    const shots = process.env.HUNTS_SHOTS || '';
    const relay = await ctx.newRelay();
    const c = await ctx.client('hunts', shots ? { width: 1280, height: 720, dpr: Number(process.env.HUNTS_DPR || 1) } : undefined);
    c.look = 'cel';
    c.stopRe = /^HUNTSBOT end/;
    await c.start(ctx.base, ['--start=act2', '--autoplay=gather', `--hunts-bot${shots ? '=show' : ''}`], [relay.url]);
    let taken = 0;
    const end = Date.now() + 300 * 1000;
    while (Date.now() < end && !c.find(/^HUNTSBOT end/) && !c.errors.length) {
      await sleep(100);
      const due = shots ? c.lines.filter((l) => /^HUNTSBOT view/.test(l)) : [];
      if (taken < due.length) {
        fs.mkdirSync(shots, { recursive: true });
        await c.page.screenshot({ path: path.join(shots, `hunts-${due[taken++].split(' ')[2]}.png`) }).catch(() => {});
      }
    }
    const notes = errorNotes([c]);
    const want = ['days', 'page', 'slips', 'take', 'kept', 'paid', 'streak', 'drop', 'old_save', 'refused', 'stands', 'not_without', 'signed', 'duel', 'won', 'midnight', 'luck', 'finds', 'marks', 'reached', 'cooking', 'guard', 'skill_page', 'skill_back', 'gather'];
    let good = notes.length === 0;
    for (const w of want) {
      const line = c.find(new RegExp(`^HUNTSBOT ${w} `)) || 'no line';
      const ok = / ok=true/.test(line);
      good = good && ok;
      notes.push(`${ok ? 'ok ' : 'BAD'} ${line === 'no line' ? w + ': no line' : line.replace('HUNTSBOT ', '')}`);
    }
    await c.close();
    return { ok: good, notes };
  }, true);

  scenario('mac-rocket', 'SNOT ROCKET, Mac\'s special: he becomes the plane, it bursts on a hero who stands still, goes by one who dodges and leaves him open, an arrow brings it down, and the end of a round breaks it off; each time he is back on his feet and the plane is gone', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('mac-rocket');
    c.stopRe = /^MACBOT end/;
    await c.start(ctx.base, ['--start=act3', '--autoplay=gather', '--mac', '--mac-bot=rocket'], [relay.url]);
    await waitUntil([c], () => c.find(/^MACBOT end/), 240);
    const how = c.lines.filter((l) => /^MAC rocket /.test(l)).map((l) => l.slice(11)).join(', ');
    const ends = c.lines.filter((l) => /^MACBOT flight/.test(l));
    const rows = [
      ['hit, miss, shot down, broken off', 'hit, miss, down', how, /^hit, miss, down/.test(how)],
      ['he stands again and the plane is gone, four times', '4 of 4', `${ends.filter((l) => /his=true plane=false/.test(l)).length} of ${ends.length}`, ends.length === 4 && ends.every((l) => /his=true plane=false/.test(l))],
      ['only the first one hurt', 'hits=1', ends[3] || 'no line', /hits=1 /.test(ends[3] || '')],
      ['a dodge leaves him open for two seconds and more', 'open=2.0 to 2.4', ends[1] || 'no line', /open=2\.[0-4]/.test(ends[1] || '')],
    ];
    const notes = errorNotes([c]);
    await c.close();
    const ok = notes.length === 0 && rows.every((r) => r[3]);
    for (const [label, spec, got, good] of rows) notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
    return { ok, notes };
  }, true);
};

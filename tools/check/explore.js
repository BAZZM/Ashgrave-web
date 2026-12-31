'use strict';

module.exports = function register({ errorNotes, scenario, waitUntil }) {
  scenario('view', 'the land camera against what is really drawn: at the Cow and Calf, Toffley\'s gate, Ballusbag and a rival clan\'s camp nothing close fills the screen, and the hero is hidden in under 2% of views', async (ctx) => {
    const spots = { crag: '374,134,398,158,3', gate: '286,48,310,72,3', town: '-48,-6,48,42,4', camp: '17,137,43,165,2.5' };
    const notes = [];
    let ok = true;
    await Promise.all(Object.entries(spots).map(async ([name, at]) => {
      const relay = await ctx.newRelay();
      const c = await ctx.client(name);
      c.stopRe = /^VIEW done/;
      await c.start(ctx.base, ['--autoplay=gather', `--view-test=${at}`, ...(name === 'camp' ? ['--start=raid', '--raid-camp=0'] : [])], [relay.url]);
      const r = await waitUntil([c], () => c.find(/^VIEW done/), 150);
      notes.push(...errorNotes([c]));
      const m = /views=(\d+) hid=(\d+) lens=(\d+) under=(\d+) steep=(\d+)/.exec(c.find(/^VIEW done/) || '');
      const good = r === 'ok' && !!m && +m[1] > 200 && +m[2] <= m[1] * 0.02 && +m[3] === 0 && +m[4] === 0 && +m[5] === 0 && c.errors.length === 0;
      notes.push(`${good ? 'ok ' : 'BAD'} ${name}: ${m ? m[0] : `no VIEW done (${r})`}`);
      if (!good) notes.push(...c.lines.filter((l) => /^VIEW (hid|lens|under|steep)/.test(l)).slice(0, 12));
      ok = ok && good;
    }));
    return { ok, notes };
  });

  scenario('map', 'the maps: the picture agrees with the land, strangers and foes show only near, a hidden camp stays hidden, and the flag, zoom, drag and corner map sizes work', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^MAP done/;
    await c.start(ctx.base, ['--autoplay=gather', '--map-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^MAP done/), 120);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no MAP done within 120s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^MAP \w+ ok=/.test(l));
    notes.push(...rows);
    return { ok: rows.length === 12 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('survey', "Nance's posts: each of the fifteen can be stood at and read, what is written is saved, shown on the map, paid once and can be changed, her drawings open their slip, and the last one brings the X and the tin", async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^SURVEY done/;
    await c.start(ctx.base, ['--autoplay=gather', '--map-test', '--survey-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^SURVEY done/), 150);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no SURVEY done within 150s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^SURVEY \w+ ok=/.test(l));
    notes.push(...rows);
    return { ok: rows.length === 7 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('hints', 'one-time hints on the land: each comes when it is of use and goes for good once the thing is done; free land is pointed out; one put aside stays away, one ignored comes twice, and the switch turns all off and starts them over', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^HINT done/;
    await c.start(ctx.base, ['--autoplay=gather', '--hints-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^HINT done/), 120);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no HINT done within 120s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^HINT \w+ ok=/.test(l));
    notes.push(...rows);
    return { ok: rows.length === 17 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('tally', 'the scroll: kills, makes and garlic are counted where they happen, every foe and recipe in the data has its row, every page draws, and the quest page puts open quests first and FOLLOW leads the trail and lets it go; the page of lands has a leaf and goals for each, and a finished land is settled; FAMOUS draws every thing and every weapon, stamps what is seen and leads to what comes first; HALL FOLK shows who has been met', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^TALLY done/;
    await c.start(ctx.base, ['--autoplay=gather', '--tally-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^TALLY done/), 120);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no TALLY done within 120s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^TALLY \w+ ok=/.test(l));
    notes.push(...rows);
    return { ok: rows.length === 18 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('home', 'who comes to live in Ballusbag: nobody in a fresh land, somebody once their land is LESS BOOKY and its banner at the top, each told of once, on free ground and out of the way of the lamps; a talk is their own, another the next time, and gives a gift once', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^HOME done/;
    await c.start(ctx.base, ['--autoplay=gather', '--home-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^HOME done/), 120);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no HOME done within 120s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^HOME \w+ ok=/.test(l));
    notes.push(...rows);
    return { ok: rows.length === 8 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });
};

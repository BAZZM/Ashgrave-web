'use strict';

module.exports = function register({ errorNotes, path, scenario, sleep, waitUntil }) {
  // ---- cutscenes (game/scripts/cutscene.gd, docs/CONTENT_DATA.md "Cutscenes")

  // One client plays the prologue's two stills (fetched from art/ at the site root) and a boss card under --cutscene=, and
  // each must end on its own and let its pictures go: no cutscene picture cached after, the texture memory back within
  // 1.5 MB of where it was after the sequence, and within 4 MB after a card (the last card's letters stay in the text
  // server until another card or cutscene draws; measured 1.4-3.7 MB, never adding up), and a second play of the same card
  // adds no more than 0.5 MB. A second client is a bot's guardian duel with --cutscene=card: the card shows, ends, and the
  // duel still runs to a result. CUT_SHOTS=DIR saves screenshots of both (two stills with captions, a card), at 1280x720.
  scenario('cutscene', 'a cutscene sequence and a boss card play under the bot, end by themselves and release their pictures; a guardian duel with its card runs to a result', async (ctx) => {
    const notes = [];
    let ok = true;
    const shots = process.env.CUT_SHOTS;
    const view = shots ? { width: 1280, height: 720, dpr: 1 } : null;
    const relay = await ctx.newRelay();
    const a = await ctx.client('cut', view);
    if (shots) a.look = 'cel';
    a.stopRe = /^CUTSCENE done /;
    await a.start(ctx.base, ['--cutscene=wake,card:regent,card:regent'], [relay.url]);
    const snap = async (c, re, wait, name) => {
      if (!shots) return;
      if (await waitUntil([c], () => c.find(re), 120) !== 'ok') return;
      await sleep(wait);
      await c.page.screenshot({ path: path.join(shots, name) }).catch(() => {});
    };
    await snap(a, /^CUTSCENE shot id=wake n=0 /, 4500, 'cut-wake-1.png');
    await snap(a, /^CUTSCENE shot id=wake n=1 /, 2500, 'cut-wake-2.png');
    await snap(a, /^CUTSCENE card id=regent/, 900, 'card-regent.png');
    const r = await waitUntil([a], () => a.find(/^CUTSCENE done /), 180);
    notes.push(...errorNotes([a]));
    if (r !== 'ok' || a.errors.length) { ok = false; notes.push(`cut: no CUTSCENE done line (${r})`); }
    for (const re of [/^CUTSCENE start id=wake shots=2 /, /^CUTSCENE shot id=wake n=0 image=cut_wake_1 size=1280x717/,
      /^CUTSCENE shot id=wake n=1 image=cut_wake_2 size=1280x717/, /^CUTSCENE end id=wake skipped=false/,
      /^CUTSCENE card id=regent slash=true portrait=true/, /^CUTSCENE end id=card:regent skipped=false/, /^CUTSCENE done cached=0$/]) {
      if (!a.find(re)) { ok = false; notes.push(`cut: no line matching ${re}`); }
    }
    const rel = a.lines.filter((x) => /^CUTSCENE released /.test(x));
    rel.forEach((l, i) => {
      const kv = Object.fromEntries(l.split(' ').slice(2).map((p) => p.split('=')));
      const grew = (Number(kv.tex_after) - Number(kv.tex_before)) / 1048576;
      const limit = i === 0 ? 1.5 : (i === 1 ? 4.0 : 0.5);
      const good = grew <= limit && Number(kv.cut_cached) === 0;
      if (!good) ok = false;
      notes.push(`${good ? 'ok ' : 'BAD'} ${kv.id}: textures ${(Number(kv.tex_before) / 1048576).toFixed(1)} MB before, ${(Number(kv.tex_peak) / 1048576).toFixed(1)} at peak, ${(Number(kv.tex_after) / 1048576).toFixed(1)} after (limit +${limit}); ${kv.cut_cached} pictures cached`);
    });
    if (rel.length !== 3) { ok = false; notes.push(`cut: wanted three CUTSCENE released lines, saw ${rel.length}`); }
    await a.close();
    const b = await ctx.client('card-duel', view);
    if (shots) b.look = 'cel';
    b.stopRe = /^RESULT /;
    await b.start(ctx.base, ['--autoplay=x', '--kind=guardian', '--floor=1', '--cutscene=card'], [relay.url]);
    await snap(b, /^CUTSCENE card id=cinder_warden/, 1200, 'card-duel-warden.png');
    const r2 = await waitUntil([b], () => b.find(/^RESULT /), 180);
    notes.push(...errorNotes([b]));
    for (const re of [/^CUTSCENE card id=cinder_warden slash=true portrait=true/, /^CUTSCENE end id=card:cinder_warden /, /^RESULT /]) {
      if (!b.find(re)) { ok = false; notes.push(`card-duel: no line matching ${re} (${r2})`); }
    }
    if (b.errors.length) ok = false;
    notes.push(...b.lines.filter((l) => /^(CUTSCENE (card|end)|RESULT)/.test(l)).map((l) => `saw: ${l.slice(0, 150)}`));
    await b.close();
    return { ok, notes };
  });
};

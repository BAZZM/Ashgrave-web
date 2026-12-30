'use strict';

module.exports = function register({ ROOT, VH, VW, errorNotes, fs, path, scenario, sleep }) {
  // ---- test starts (docs/TEST_START.md): --start=act2|act3 plays on a save of its own, made at that point of the story.
  scenario('test-start', 'a test start (--start=act2, then act3) makes its own mid-game save, resumes it on a reload with all that the places of the land keep in it (race times, lamps, posts, oddities...), and leaves the player\'s own save byte for byte as it was', async (ctx) => {
    const notes = [];
    const own = fs.readFileSync(path.join(ROOT, 'tools', 'fixtures', fs.readdirSync(path.join(ROOT, 'tools', 'fixtures')).filter((n) => /^(old|played)-.*\.json$/.test(n)).sort()[0]), 'utf8');
    const relay = await ctx.newRelay();
    const c = await ctx.client('test');
    c.seed = own;
    await c.start(ctx.base, ['--start=act2'], [relay.url]);
    const read = () => c.page.evaluate(() => [localStorage.getItem('ashgrave_save_v1'), localStorage.getItem('ashgrave_test_save_v1')]);
    const count = (re) => c.lines.filter((l) => re.test(l)).length;
    const play = async () => {
      await sleep(14000);
      for (let i = 0; i < 2; i++) { await c.page.mouse.click(VW / 2, VH * 0.6); await sleep(3000); }
      await sleep(7000);  // past the land's periodic save
    };
    const stage = async (label, start, how, level, questDone, questOpen) => {
      await play();
      const [mine, test] = await read();
      if (mine !== own) notes.push(`${label}: the player's own save changed`);
      if (!c.find(new RegExp(`^TEST START ${start}:0 ${how} \\(combat ${level}\\)`))) notes.push(`${label}: no "TEST START ${start}:0 ${how} (combat ${level})" line (saw ${c.lines.filter((l) => /^TEST START/.test(l)).join(' / ')})`);
      let t = null;
      try { t = JSON.parse(test); } catch (e) { /* reported below */ }
      if (!t) { notes.push(`${label}: no test save was written`); return; }
      if (t.settings.test_start !== `${start}:0`) notes.push(`${label}: the test save is marked ${t.settings.test_start}`);
      if (!(t.quests[questDone] && t.quests[questDone].done)) notes.push(`${label}: ${questDone} is not done in the test save`);
      if (questOpen && !(t.quests[questOpen] && !t.quests[questOpen].done)) notes.push(`${label}: ${questOpen} has not started in the test save`);
    };
    await stage('act2', 'act2', 'made', 25, 'a1_stair', null);
    // What the places of the land keep of their own is in no table of run.gd's: every such key must come back from a reload
    // and be saved again (28 Dec 2026: eight of them were dropped on every load).
    const kept = { way: { done: ['sauna'], kettle: 2 }, survey: { teeth: 1 }, nab_race: { best: 61.5, beat: ['dot'] }, edge_lamps: [0, 3], feats: ['brenda'],
      elflamps: { tower: [0, 1], told: 1 }, butts: { best: 74, paid: 1 }, war_name: { n: 16, home: 2 } };
    const old = (await read())[1];
    await c.page.addInitScript(([k, was]) => { if (!sessionStorage.kept) { sessionStorage.kept = 1; localStorage.setItem('ashgrave_test_save_v1', JSON.stringify({ ...JSON.parse(was), ...k })); } }, [kept, old]);
    await c.page.reload();
    await stage('act2 again', 'act2', 'resumed', 25, 'a1_stair', null);
    const again = JSON.parse((await read())[1]);
    if (again.stamp === JSON.parse(old).stamp) notes.push('act2 again: nothing was saved after the reload');
    const same = (a, b) => (a && b && typeof a === 'object' ? Object.keys(a).every((k) => same(a[k], b[k])) : a === b);
    for (const k of Object.keys(kept)) if (!same(kept[k], again[k])) notes.push(`act2 again: the save's ${k} is lost by a reload: ${JSON.stringify(again[k])}`);
    if (count(/^TEST START act2:0 made/) !== 1) notes.push('act2 again: the test save was made a second time');
    await c.page.goto(c.page.url().replace('--start%3Dact2', '--start%3Dact3'));
    await stage('act3', 'act3', 'made', 35, 'a2_letter', 'a3_taken');
    notes.push(...errorNotes([c]));
    await c.close();
    return { ok: notes.length === 0, notes };
  }, true);
};

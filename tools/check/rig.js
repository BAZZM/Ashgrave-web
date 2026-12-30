'use strict';

module.exports = function register({ errorNotes, lineOf, scenario, solo, waitUntil }) {
  // ---- 7. RigVisual contract (docs/RIG_PLAN.md R1, docs/CHAR_PROOF.md): since Build 22 the rig is every figure of the
  // default look, so this runs on the release pack. The look test runs the check on its own 240 Hz clock (not frames),
  // so the timings below do not depend on how slowly software WebGL draws.
  scenario('rig', 'RigVisual, the figures of the default look: every contract action lands its key pose on time (section play, blends, reverse), contact 0.05 s after strike, windup tips on their sides, gear follows the hand, the five bodies agree, caches load once and nothing leaks, walking after an action, texture budget', async (ctx) => {
    let seen = [];
    const res = await solo(ctx, {
      args: ['--looktest=rig-check'], finish: /^LOOKTEST rig-check ok=/, seconds: 180,
      verify: (lines) => {
        seen = lines;
        const rc = lines.filter((l) => /^RIGCHECK /.test(l));
        const actions = rc.filter((l) => /^RIGCHECK action /.test(l));
        const bad = actions.filter((l) => !/ ok$/.test(l));
        if (actions.length < 34) return `only ${actions.length} action lines (want 32 sequence actions + reparent + tween)`;
        if (bad.length) return `late or missed key poses: ${bad.slice(0, 3).join(' | ')}`;
        const fails = rc.filter((l) => /^RIGCHECK FAIL/.test(l));
        if (fails.length) return fails.slice(0, 3).join(' | ');
        if (!lines.some((l) => /^RIGCHECK /.test(l))) return 'no RIGCHECK lines: does this pack hold the rig?';
        const contacts = rc.filter((l) => /^RIGCHECK contact /.test(l));
        if (contacts.length < 4 || contacts.some((l) => !/ ok$/.test(l))) return `strike contact: ${contacts.join(' | ')}`;
        for (const want of [/^RIGCHECK windup_distinct /, /^RIGCHECK windup_side screen LEFT=true .*RIGHT=true .*OVER=true .*THRUST=true/, /^RIGCHECK clash_point /,
          /^RIGCHECK unknown_action ignored=true/, /^RIGCHECK own_blade attached=true/, /^RIGCHECK thrall_blade attached=true/, /^RIGCHECK bases_agree /,
          /^RIGCHECK caches /, /^RIGCHECK budget /, /^RIGCHECK leak_after_rebuilds /, /^RIGCHECK leak_after_release /, /^RIGCHECK natural /, /^RIGCHECK done ok=true/, /^LOOKTEST rig-check ok=true/]) {
          if (!lineOf(lines, want)) return `missing ${want}`;
        }
        const wd = /min_hand_pair=([\d.]+)/.exec(lineOf(lines, /^RIGCHECK windup_distinct /));
        if (!wd || Number(wd[1]) < 0.25) return `windup hand positions too close: ${lineOf(lines, /^RIGCHECK windup_distinct /)}`;
        const wa = rc.filter((l) => /^RIGCHECK walk_after /.test(l));
        if (wa.length < 3 || wa.some((l) => !/ ok$/.test(l))) return `walking after an action: ${wa.join(' | ')}`;
        return null;
      },
    });
    // The figures the plan asked for, so a pass also shows them.
    const shown = [];
    for (const re of [/^LOOKTEST rig-check /, /^RIGCHECK windup_side /, /^RIGCHECK windup_distinct /, /^RIGCHECK own_blade /, /^RIGCHECK thrall_blade /,
      /^RIGCHECK bases_agree /, /^RIGCHECK clash_point /, /^RIGCHECK caches/, /^RIGCHECK budget /, /^RIGCHECK leak_/, /^RIGCHECK natural /, /^RIGCHECK gait speed/, /^RIGCHECK walk_after /, /^RIGCHECK done /]) shown.push(...seen.filter((l) => re.test(l)));
    return { ok: res.ok, notes: [...res.notes, ...shown.map((l) => `saw: ${l.slice(0, 150)}`)] };
  });

  // ---- 8. The rig in the world: the hero is a RigVisual at Full and at Safe quality (the phone gets the new characters
  // too); entering and leaving the land and the tower leaks nothing; and the classic look never loads the rig.
  scenario('rig-cycle', 'the hero is the rig at Full and at Safe quality and the primitive one in the classic look (which loads no rig script); eight scene changes between land and tower leak nothing', async (ctx) => {
    const notes = [];
    const run = async (label, args, quality, look) => {
      const relay = await ctx.newRelay();
      const c = await ctx.client(label);
      if (quality) c.quality = quality;
      if (look) c.look = look;
      c.stopRe = /^RIGCYCLE done/;
      await c.start(ctx.base, args, [relay.url]);
      const r = await waitUntil([c], () => c.find(/^RIGCYCLE done/), 360);
      const rows = c.lines.filter((l) => /^RIGCYCLE \d/.test(l)).map((l) => {
        const o = { scene: /^RIGCYCLE \d+ (\w+)/.exec(l)[1], hero: /hero=(\w+)/.exec(l)[1], loaded: /rig_loaded=(\w+)/.exec(l)[1] === 'true' };
        for (const k of ['objects', 'resources', 'nodes', 'orphans', 'tex', 'vid', 'draws']) o[k] = Number(new RegExp(`${k}=(\\d+)`).exec(l)[1]);
        return o;
      });
      const errs = errorNotes([c]);
      await c.close();
      if (r !== 'ok') notes.push(`${label}: no RIGCYCLE done (${r})`);
      notes.push(...errs);
      return rows;
    };
    const on = await run('full', ['--rigcycle=4'], 'full');
    const safe = await run('safe', ['--rigcycle=4'], 'safe');
    const off = await run('classic', ['--rigcycle=2'], 'full', 'classic');
    let ok = notes.length === 0;
    const bad = (m) => { ok = false; notes.push(m); };
    if (off.length !== 4 || on.length !== 8 || safe.length !== 8) bad(`rows: classic ${off.length}, full ${on.length}, safe ${safe.length}`);
    else {
      if (off.some((r) => r.hero !== 'primitive' || r.loaded)) bad('in the classic look the hero is not primitive or the rig script was loaded');
      if (on.some((r) => r.hero !== 'rig' || !r.loaded)) bad('at Full the hero is not the rig in land and tower');
      if (safe.some((r) => r.hero !== 'rig' || !r.loaded)) bad('at Safe the hero is not the rig in land and tower');
      // Video memory flips between two values from visit to visit (43.20 and 43.33 MB in the land), so like is compared with like, two
      // visits apart: land arrivals 3 and 7, tower arrivals 4 and 8, against the first visit that settled (the very first visit makes a few lazy
      // resources): nothing grows, at either level.
      for (const [n, rows] of [['full', on], ['safe', safe]]) for (const [a, b] of [[2, 6], [3, 7]]) {
        const x = rows[a], y = rows[b];
        if (y.resources > x.resources || y.tex > x.tex || y.orphans > x.orphans || y.nodes > x.nodes + 5 || y.objects > x.objects + 40 || y.vid > x.vid + 65536) bad(`${n} run grows between arrival ${a + 1} and ${b + 1}: ${JSON.stringify(x)} -> ${JSON.stringify(y)}`);
      }
    }
    for (const [n, rows] of [['classic', off], ['full', on], ['safe', safe]]) for (const r of rows.slice(0, 2)) notes.push(`saw: ${n} ${r.scene} hero=${r.hero} rig_loaded=${r.loaded} objects=${r.objects} resources=${r.resources} nodes=${r.nodes} tex=${r.tex} vid=${r.vid} draws=${r.draws}`);
    return { ok, notes };
  }, true);

  // ---- 9. The fallback: `?look=classic` is the game as it looked up to Build 21 (kept for one release). It must load, show
  // the primitive hero and fight a duel to a result.
  scenario('classic', 'the fallback look (?look=classic, kept for one release): the land loads with the primitive hero and a bot wins a duel in it', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const [label, args, finish, want] of [
      ['land', ['--autoplay=pvp_a'], /^LAND /, / hero=primitive\b/],
      ['duel', ['--autoplay=x', '--wild=thrall'], /^RESULT /, /^RESULT win Field Thrall /]]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(label);
      c.look = 'classic';
      c.stopRe = finish;
      await c.start(ctx.base, args, [relay.url]);
      const r = await waitUntil([c], () => c.find(finish), 150);
      const line = c.find(finish);
      notes.push(...errorNotes([c]));
      if (r !== 'ok' || !line) { ok = false; notes.push(`${label}: no line matching ${finish} (${r})`); }
      else if (!want.test(line)) { ok = false; notes.push(`${label}: wanted ${want}, saw: ${line}`); }
      else notes.push(`saw: ${line.slice(0, 150)}`);
      if (c.errors.length) ok = false;
      await c.close();
    }
    return { ok, notes };
  }, true);
};

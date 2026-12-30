'use strict';

module.exports = function register({ errorNotes, scenario, waitUntil }) {
  // ---- 4b'. the desktop add-on (desk_<hash>.wasm; docs/PERF_BUDGET.md, "Two tiers"): on the desktop tier in a look that
  // draws grain (look a), the page fetches it and the land holds the ground and tree grain from it (at least 3 textures);
  // on the phone tier in the same look the page does not fetch it and nothing is held. Catches an add-on that stops mounting.
  scenario('addon', 'desktop add-on: Full in look a fetches it and the land holds its textures; Safe neither fetches nor holds them', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const level of ['full', 'safe']) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(`addon ${level}`);
      c.quality = level;
      c.look = 'a';
      c.stopRe = /^GATHER /;
      await c.start(ctx.base, ['--autoplay=gather', '--perflog'], [relay.url]);
      const r = await waitUntil([c], () => c.find(/^GATHER /) || perfRows(c.lines).filter((x) => x.draw > 0).length >= 4, 150);
      const fetched = await c.page.evaluate(() => performance.getEntriesByType('resource').map((e) => e.name.split('/').pop()).filter((n) => /^desk_[0-9a-f]+\.wasm/.test(n))).catch(() => []);
      notes.push(...errorNotes([c]));
      const rows = perfRows(c.lines).filter((x) => x.draw > 0);
      const held = rows.length ? Math.max(...rows.map((x) => x.texheld || 0)) : -1;
      const want = level === 'full';
      const good = r === 'ok' && c.errors.length === 0 && (want ? fetched.length > 0 && held >= 3 : fetched.length === 0 && held === 0);
      if (!good) ok = false;
      notes.push(`${good ? 'ok ' : 'BAD'} ${level}: add-on fetched ${fetched.length ? fetched.join(',') : 'no'}, textures held at most ${held} (want ${want ? 'fetched, at least 3' : 'not fetched, 0'})${r === 'ok' ? '' : ` (${r})`}`);
      await c.close();
    }
    return { ok, notes };
  });

  // ---- 4c. quality levels (game/scripts/quality.gd)

  // Plays the land, a tower duel and a standalone duel (and, in safe, the tower itself) at each level with --perflog, which
  // prints the levers read back from the engine (q, scale3d, shadowed lights, sky radiance) next to draw calls and
  // memory. Safe must run clean with the levers in force; full is the reference for the side-by-side table.
  const QUALITY_RUNS = [
    ['land', ['--autoplay=gather'], /^GATHER /, 150],
    ['tower duel', ['--autoplay=x', '--kind=guardian', '--floor=1'], /^RESULT /, 200],
    ['duel', ['--autoplay=x', '--wild=thrall'], /^RESULT /, 150],
    ['tower', ['--autoplay=tour'], /^WORLD tier=2 /, 300],
  ];
  function perfRows(lines) {
    const rows = [];
    for (const l of lines) {
      if (!l.startsWith('PERFLOG ')) continue;
      const kv = {};
      for (const part of l.slice(8).split(' ')) {
        const e = part.indexOf('=');
        if (e > 0) kv[part.slice(0, e)] = isNaN(Number(part.slice(e + 1))) ? part.slice(e + 1) : Number(part.slice(e + 1));
      }
      if ('q' in kv) rows.push(kv);
    }
    return rows;
  }
  scenario('quality', 'safe mode: land, tower duel, duel and tower play clean with the levers in force; full and safe side by side', async (ctx) => {
    const notes = [];
    let ok = true;
    const table = {};
    for (const level of ['safe', 'full']) {
      for (const [what, args, finish, secs] of QUALITY_RUNS) {
        if (level === 'full' && what === 'tower') continue;
        const relay = await ctx.newRelay();
        const c = await ctx.client(`${level} ${what}`);
        c.quality = level;
        c.stopRe = finish;
        await c.start(ctx.base, [...args, '--perflog'], [relay.url]);
        const r = await waitUntil([c], () => c.find(finish), secs);
        notes.push(...errorNotes([c]));
        if (r !== 'ok') { ok = false; notes.push(`FAIL: ${level} ${what}: no ${finish} within ${secs}s (${r})`); }
        const rows = perfRows(c.lines).filter((x) => x.draw > 0);
        const rest = rows.slice(Math.min(2, rows.length - 1));
        if (!rest.length) { ok = false; notes.push(`FAIL: ${level} ${what}: no PERFLOG lines`); await c.close(); continue; }
        const wrong = rest.filter((x) => x.q !== level || x.textures !== (level === 'full' ? 1 : 0) || x.models !== (level === 'full' ? 1 : 0) || (level === 'safe' && x.texheld !== 0));
        // Full on land holds the ground grain (2 maps) and the tree grain (lane G4a) at least; Safe holds nothing (checked above).
        // The ink-and-cel look (the default since Build 26) draws ground and trees flat, with no grain: only other looks hold them.
        const celLook = ['', 'cel'].includes(process.env.AG_LOOK || '');
        const heldLow = level === 'full' && what === 'land' && !celLook ? rest.filter((x) => x.texheld < 3) : [];
        const scene = rest.filter((x) => x.dirlights > 0);
        const want = 1.0; // safe keeps the full render scale and sky radiance (see docs/PERF_BUDGET.md); its levers are the cap and shadows
        const badScale = rest.filter((x) => Math.abs(x.scale3d - want) > 0.011);
        const badShadow = scene.filter((x) => (level === 'safe' ? x.shadowed !== 0 : x.shadowed < 1));
        const badRad = scene.filter((x) => String(x.radiance).split(',').some((v) => Number(v) !== 3));
        const problems = [];
        if (wrong.length) problems.push(`level or gates wrong in ${wrong.length} lines (${wrong[0].q})`);
        if (heldLow.length) problems.push(`full land holds ${heldLow[0].texheld} textures, wanted at least 3 (ground and trees)`);
        if (badScale.length) problems.push(`3D scale ${badScale[0].scale3d}, wanted ${want}`);
        if (!scene.length) problems.push('no directional light seen');
        if (badShadow.length) problems.push(`shadowed lights ${badShadow[0].shadowed} at ${level}`);
        if (badRad.length) problems.push(`sky radiance ${badRad[0].radiance} at ${level}`);
        if (problems.length) { ok = false; notes.push(`FAIL: ${level} ${what}: ${problems.join('; ')}`); }
        const mean = (k) => rest.reduce((a, x) => a + x[k], 0) / rest.length;
        const mx = (k) => Math.max(...rest.map((x) => x[k]));
        table[`${what}|${level}`] = { draw: mean('draw'), prim: mean('prim'), tex: mx('tex'), vid: mx('vid'), heap: mx('heap'), n: rest.length, scale: rest[0].scale3d, shadowed: mx('shadowed'), radiance: rest[0].radiance };
        await c.close();
      }
    }
    const mb = (b) => (b / 1048576).toFixed(1);
    notes.push('phase        level  draws   prims   tex_MB  vid_MB  heap_MB  scale3d  shadowed  radiance  samples');
    for (const [key, t] of Object.entries(table).sort()) {
      const [what, level] = key.split('|');
      notes.push(`${what.padEnd(12)} ${level.padEnd(5)}  ${t.draw.toFixed(0).padStart(5)}  ${t.prim.toFixed(0).padStart(6)}  ${mb(t.tex).padStart(6)}  ${mb(t.vid).padStart(6)}  ${mb(t.heap).padStart(7)}  ${t.scale.toFixed(2).padStart(7)}  ${String(t.shadowed).padStart(8)}  ${String(t.radiance).padStart(8)}  ${t.n}`);
    }
    return { ok, notes };
  }, true);
};

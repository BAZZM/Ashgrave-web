'use strict';

module.exports = function register({ VH, VW, errorNotes, fs, opts, scenario, waitUntil }) {
  // ---- 4d. memory soak (soak_bot.gd): `--soak` plays the real journey in cycles (roam five biomes with
  // sprint and dash, wild duels won and lost, gathering, every HUD screen, fast travel, the tower: tier 1,
  // a pack duel on tier 2, a death on tier 3) for at least 5 cycles and 12 minutes of game time, and prints
  // one SOAK cycle line of memory readings per cycle at the same spot (idle at the hearth). Cycle 1 is the
  // warm-up; growth is measured from cycle 2 to the last. Thresholds are in docs/PERF_BUDGET.md.
  const SOAK_LIMITS = {
    // per cycle, after the warm-up
    heap: 2 * 1048576, mused: 2 * 1048576, mfp: 2 * 1048576, nc: 25, orphan: 0, tex: 256 * 1024, oc: 150, res: 2,
    // JS heap after gc, and the Chromium renderer process (Pss; includes the JS heap and compiled wasm)
    // (with sound running, a playback copy of a sound may be alive at a reading: single readings jump by ~5-18 MB)
    js: 10 * 1048576, pss_renderer: 20 * 1048576,
    // absolute ceilings over the whole run (wasm heap; Godot video memory at the check's 320x180 viewport)
    // 16 Dec 2026: video 30 -> 27.5 by the rule (25.4 read + 2, rounded up to 0.5) once figures share one mesh an outfit.
    // 23 Dec 2026, the owner's choice: video 27.5 -> 57 and heap 128 -> 168 for the town, land and cast redrawn in Blender (54.4 and
    // 165.6 read; flat over 20 standing rounds, so not a leak). The growth limits above are as they were.
    peakHeap: 168 * 1048576, peakVid: 57 * 1048576,
    // the title on an iPhone-shaped page (844x390 CSS pixels at devicePixelRatio 3): Godot video memory
    phoneVid: 48 * 1048576,
  };
  function parseSoak(lines) {
    const rows = [];
    for (const l of lines) {
      const m = /^SOAK (cycle|phase)=(\S+)(?: cycle=(\d+))? (.*)$/.exec(l);
      if (!m) continue;
      const kv = { kind: m[1], name: m[2] };
      for (const part of m[4].split(' ')) {
        const e = part.indexOf('=');
        if (e > 0) kv[part.slice(0, e)] = isNaN(Number(part.slice(e + 1))) ? part.slice(e + 1) : Number(part.slice(e + 1));
      }
      kv.cycle = m[1] === 'cycle' ? Number(m[2]) : Number(m[3]);
      rows.push(kv);
    }
    return rows;
  }
  function soakVerdict(lines) {
    const rows = parseSoak(lines);
    const cyc = rows.filter((r) => r.kind === 'cycle');
    const notes = [];
    const mb = (b) => (b / 1048576).toFixed(1);
    const mbm = (b) => (typeof b === 'number' ? mb(b) : '-');
    notes.push('cycle  game_s  heap_MB  mfp_MB  mused_MB  mfree_MB  js_MB  rend_MB  gpu_MB  objects  nodes  orphans  resources  tex_MB  buf_MB  vid_MB  draws  prims  meshkit  results');
    for (const r of cyc) notes.push(`${String(r.cycle).padStart(5)}  ${String(r.gt).padStart(6)}  ${mb(r.heap).padStart(7)}  ${mbm(r.mfp).padStart(6)}  ${mbm(r.mused).padStart(8)}  ${mbm(r.mfree).padStart(8)}  ${mb(r.js).padStart(5)}  ${mb(r.pss_renderer || 0).padStart(7)}  ${mb(r.pss_gpu || 0).padStart(6)}  ${String(r.oc).padStart(7)}  ${String(r.nc).padStart(5)}  ${String(r.orphan).padStart(7)}  ${String(r.res).padStart(9)}  ${mb(r.tex).padStart(6)}  ${mb(r.buf).padStart(6)}  ${mb(r.vid).padStart(6)}  ${String(r.dc).padStart(5)}  ${String(r.prim).padStart(6)}  ${String(r.meshkit).padStart(7)}  ${r.results || ''}`);
    for (const ph of ['title', 'land', 'screens', 'tower', 'duel']) {
      const p = rows.filter((r) => r.kind === 'phase' && r.name === ph);
      if (p.length) notes.push(`phase ${ph.padEnd(7)} heap ${p.map((r) => mb(r.heap)).join(' ')} | mused ${p.map((r) => mbm(r.mused)).join(' ')} | mfp ${p.map((r) => mbm(r.mfp)).join(' ')} | nodes ${p.map((r) => r.nc).join(' ')} | tex ${p.map((r) => mb(r.tex)).join(' ')} | vid ${p.map((r) => mb(r.vid)).join(' ')} | draws ${p.map((r) => r.dc).join(' ')}`);
    }
    const grows = lines.filter((l) => /^SOAKGROW /.test(l));
    notes.push(`heap grew ${grows.length} time(s): ${grows.map((l) => l.slice(9)).join('; ')}`);
    const bad = [];
    if (cyc.length < 5) bad.push(`only ${cyc.length} cycle lines (want 5)`);
    const last = cyc[cyc.length - 1];
    if (last && last.gt < 720) bad.push(`only ${last.gt} s of game time (want 720)`);
    if (cyc.length >= 3) {
      const a = cyc[1];
      const n = cyc.length - 2;
      // The wasm heap gate: bytes in live allocations (mused, read from dlmalloc) when the page can read them. The memory
      // size (heap) only moves in 16 MB steps, so over 5 cycles one step reads as 4-5.3 MB a cycle whatever the real rate
      // (a step lands wherever the in-use figure crosses a boundary); it is then reported, not gated. Without the finer
      // reading (another engine build) the memory size is gated as before. mfp (malloc's top) also counts free space
      // inside the heap (fragmentation), so it is reported only. See docs/PERF_BUDGET.md.
      const fine = 'mused' in a && 'mused' in last;
      for (const k of ['heap', 'mused', 'mfp', 'js', 'pss_renderer', 'nc', 'orphan', 'tex', 'oc', 'res']) {
        if (!(k in a) || !(k in last)) continue;
        const per = (last[k] - a[k]) / n;
        const gated = k === 'mfp' ? false : k === 'heap' ? !fine : true;
        const ok = per <= SOAK_LIMITS[k];
        const bytes = ['heap', 'mused', 'mfp', 'tex', 'js', 'pss_renderer'].includes(k);
        const tag = !gated ? 'info' : ok ? 'ok ' : 'BAD';
        const why = k === 'heap' && !gated ? ', 16 MB steps: not gated, mused is' : k === 'mfp' ? ', includes free space: not gated' : '';
        notes.push(`${tag} growth per cycle ${k}: ${bytes ? mb(per) + ' MB' : per.toFixed(1)} (limit ${bytes ? mb(SOAK_LIMITS[k]) + ' MB' : SOAK_LIMITS[k]}${why})`);
        if (gated && !ok) bad.push(`${k} grows ${per.toFixed(0)} per cycle`);
      }
    }
    const peakHeap = Math.max(...rows.map((r) => r.peak || 0));
    const peakVid = Math.max(...rows.map((r) => r.vid || 0));
    notes.push(`${peakHeap <= SOAK_LIMITS.peakHeap ? 'ok ' : 'BAD'} peak wasm heap ${mb(peakHeap)} MB (ceiling ${mb(SOAK_LIMITS.peakHeap)})`);
    notes.push(`${peakVid <= SOAK_LIMITS.peakVid ? 'ok ' : 'BAD'} peak video memory ${mb(peakVid)} MB (ceiling ${mb(SOAK_LIMITS.peakVid)})`);
    if (peakHeap > SOAK_LIMITS.peakHeap) bad.push('heap over ceiling');
    if (peakVid > SOAK_LIMITS.peakVid) bad.push('video memory over ceiling');
    return { bad, notes };
  }

  // Playwright has the browser keep the body of every file a page fetches, in the page's own process, up to about 200 MB
  // (measured 23 Dec 2026: 1,000 fetches of 300 KB, 257 MB with Playwright and level, 90 MB in the same browser without it).
  // No player has that. Filled to its limit before the first reading, it stands still, and pss_renderer shows the game's own growth.
  // True once it is filled; false fails the scenario, so that it can never pass by silently again.
  async function fillNetworkLog(page) {
    const isPack = "performance.getEntriesByType('resource').map((e) => e.name).find((n) => /\\/game_[0-9a-f]+\\.wasm/.test(n))";
    const pack = await page.waitForFunction(isPack, null, { timeout: 60000 }).then((h) => h.jsonValue()).catch(() => null);
    if (!pack) return false;
    return page.evaluate(async (url) => {
      let got = 0;
      for (let i = 0; i < 70; i++) got += (await (await fetch(url, { cache: 'no-store' })).arrayBuffer()).byteLength;
      return got > 250e6;
    }, pack).catch(() => false);
  }

  scenario('perf-soak', 'memory soak: 5+ cycles of the real journey; growth per cycle and peaks under the limits in docs/PERF_BUDGET.md', async (ctx) => {
    const relay = await ctx.newRelay();
    // First the title on a phone-shaped page at devicePixelRatio 3: the canvas and full-size buffers.
    const ph = await ctx.client('phone', { width: 844, height: 390, dpr: 3, audio: true });
    ph.stopRe = /^SOAK done/;
    await ph.start(ctx.base, ['--soak=title'], [relay.url]);
    await waitUntil([ph], () => ph.find(/^SOAK done/), 300);
    const phRow = parseSoak(ph.lines).find((r) => r.name === 'title');
    const phoneNotes = errorNotes([ph]);
    let phoneOk = !!phRow && ph.errors.length === 0;
    if (phRow) {
      phoneOk = phoneOk && phRow.vid <= SOAK_LIMITS.phoneVid;
      phoneNotes.push(`${phRow.vid <= SOAK_LIMITS.phoneVid ? 'ok ' : 'BAD'} phone title (844x390 at dpr 3): video ${(phRow.vid / 1048576).toFixed(1)} MB (ceiling ${(SOAK_LIMITS.phoneVid / 1048576).toFixed(0)}), textures ${(phRow.tex / 1048576).toFixed(1)} MB, buffers ${(phRow.buf / 1048576).toFixed(1)} MB, heap ${(phRow.heap / 1048576).toFixed(1)} MB, renderer ${((phRow.pss_renderer || 0) / 1048576).toFixed(0)} MB, gpu process ${((phRow.pss_gpu || 0) / 1048576).toFixed(0)} MB`);
    } else phoneNotes.push('FAIL: no title reading from the phone-shaped page');
    await ph.close();
    const c = await ctx.client('bot', { width: VW, height: VH, dpr: opts.dpr, audio: true });
    c.stopRe = /^SOAK (done|fail)/;
    // SOAK_CYCLES=N plays N cycles (at least 5) for a longer soak; the time limit grows with it.
    const cycles = Math.max(5, Number(process.env.SOAK_CYCLES) || 5);
    const limitS = 3600 * Math.ceil(cycles / 5);
    await c.start(ctx.base, ['--soak', `--soak-cycles=${cycles}`], [relay.url]);
    const filled = await fillNetworkLog(c.page);
    const r = await waitUntil([c], () => c.find(/^SOAK (done|fail)/), limitS);
    const notes = errorNotes([c]);
    if (!filled) notes.push('FAIL: the browser\'s store of fetched files was not filled first (fillNetworkLog)');
    if (r !== 'ok') notes.push(`no SOAK done within ${limitS}s (${r})`);
    if (c.find(/^SOAK fail/)) notes.push(c.find(/^SOAK fail/));
    const v = soakVerdict(c.lines);
    if (process.env.SOAK_LOG) fs.writeFileSync(process.env.SOAK_LOG, c.lines.join('\n'));
    return { ok: phoneOk && filled && r === 'ok' && !c.find(/^SOAK fail/) && v.bad.length === 0 && c.errors.length === 0, notes: [...phoneNotes, ...notes, ...v.notes, ...v.bad.map((b) => `FAIL: ${b}`)] };
  }, true);
};

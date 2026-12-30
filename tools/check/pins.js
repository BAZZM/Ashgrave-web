'use strict';

module.exports = function register({ ROOT, errorNotes, fs, path, scenario, waitUntil }) {
  // ---- 4f. behaviour pins for the Stage 4 refactors (game/scripts/pin_bot.gd, `--pin=`; pinned texts in tools/pins/)

  // Each pin is a text the game writes about itself, in two parts. `look` must match the pinned file letter for letter (the
  // content tables and every enemy the game can build; every figure's nodes, meshes, materials and poses; a scene's drawn
  // surfaces by mesh and material). `cost` (separate material and mesh objects, nodes, draw calls) may fall and must not
  // rise. A refactor that is meant to change nothing leaves `look` alone; one that shares materials or meshes lowers `cost`.
  //   PIN_UPDATE=1 node tools/check.js pin     rewrite tools/pins/*.json from this build (after reading the differences:
  //                                            a changed `look` is a changed game, and belongs in the lane report)
  // On a mismatch the new text is left in the system temp folder (ashgrave-pins/NAME.json) to diff against the pinned one.
  const PIN_DIR = path.join(ROOT, 'tools', 'pins');
  // Share by which a cost may read higher without failing: the per-frame counts move a little with what is in view.
  const PIN_COST_SLACK = { draw_calls: 0.05, objects_drawn: 0.05, primitives: 0.05 };

  function pinCompose(look, cost) { return `{"cost": ${JSON.stringify(JSON.parse(cost))},\n"look": ${look}\n}\n`; }
  function pinSplit(text) {
    const nl = text.indexOf('\n');
    return { cost: JSON.parse(text.slice('{"cost": '.length, nl - 1)), look: text.slice(nl + 1 + '"look": '.length, text.length - 3) };
  }
  // Up to `max` places where two parsed texts differ, as "path: old -> new".
  function pinDiff(a, b, max = 8) {
    const out = [];
    const show = (v) => (v === undefined ? '(absent)' : JSON.stringify(v).slice(0, 90));
    const walk = (x, y, at) => {
      if (out.length >= max) return;
      if (x && y && typeof x === 'object' && typeof y === 'object' && Array.isArray(x) === Array.isArray(y)) {
        for (const k of [...new Set([...Object.keys(x), ...Object.keys(y)])]) walk(x[k], y[k], at ? `${at}.${k}` : k);
      } else if (JSON.stringify(x) !== JSON.stringify(y)) out.push(`${at}: ${show(x)} -> ${show(y)}`);
    };
    walk(a, b, '');
    return out;
  }
  function pinCheck(name, got, notes) {
    if (!got || typeof got.look !== 'string') { notes.push(`FAIL: ${name}: the game wrote no pin text`); return false; }
    const file = path.join(PIN_DIR, `${name}.json`);
    const text = pinCompose(got.look, got.cost);
    if (process.env.PIN_UPDATE) {
      fs.mkdirSync(PIN_DIR, { recursive: true });
      const same = fs.existsSync(file) && fs.readFileSync(file, 'utf8') === text;
      if (!same) fs.writeFileSync(file, text);
      notes.push(`${name}: ${same ? 'unchanged' : 'written to tools/pins/' + name + '.json'} (${text.length} bytes)`);
      return true;
    }
    if (!fs.existsSync(file)) { notes.push(`FAIL: ${name}: no pinned file tools/pins/${name}.json (PIN_UPDATE=1 writes it)`); return false; }
    const old = pinSplit(fs.readFileSync(file, 'utf8'));
    const cost = JSON.parse(got.cost);
    let ok = true;
    if (old.look !== got.look) {
      ok = false;
      const dir = path.join(require('os').tmpdir(), 'ashgrave-pins');
      fs.mkdirSync(dir, { recursive: true });
      fs.writeFileSync(path.join(dir, `${name}.json`), text);
      let diffs = [];
      try { diffs = pinDiff(JSON.parse(old.look), JSON.parse(got.look)); } catch (e) { diffs = [`not JSON: ${e.message}`]; }
      if (!diffs.length) {
        // Same values to JSON: a whole number became a fraction or the other way (3 against 3.0), which the text keeps apart.
        const a = old.look.split('\n'), b = got.look.split('\n');
        const i = a.findIndex((l, k) => l !== b[k]);
        diffs = [`number type or layout only, first at line ${i + 1}: ${String(a[i]).trim().slice(0, 80)} -> ${String(b[i]).trim().slice(0, 80)}`];
      }
      notes.push(`FAIL: ${name}: look differs from tools/pins/${name}.json (new text: ${path.join(dir, name + '.json')})`, ...diffs.map((d) => `      ${d}`));
    } else notes.push(`ok  ${name}: look identical (${got.look.length} bytes)`);
    for (const [k, was] of Object.entries(old.cost)) {
      const now = cost[k];
      const lim = was * (1 + (PIN_COST_SLACK[k] || 0));
      if (!(now <= lim)) { ok = false; notes.push(`FAIL: ${name}: cost ${k} rose: ${was} -> ${now}`); }
      else if (now < was * (1 - (PIN_COST_SLACK[k] || 0))) notes.push(`note ${name}: cost ${k} fell: ${was} -> ${now} (PIN_UPDATE=1 keeps the gain)`);
      else notes.push(`ok  ${name}: cost ${k} ${now} (pinned ${was})`);
    }
    return ok;
  }
  // One page with the pin bot; returns what it wrote, by pin name.
  async function pinRun(ctx, args, seconds, notes, look) {
    const relay = await ctx.newRelay();
    const c = await ctx.client('pin');
    c.quality = 'full';
    if (look) c.look = look;
    await c.start(ctx.base, args, [relay.url]);
    const r = await waitUntil([c], () => c.find(/^PIN finished/), seconds);
    notes.push(...errorNotes([c]));
    if (r !== 'ok') notes.push(`FAIL: no "PIN finished" within ${seconds}s (${r}) for ${args.join(' ')}`);
    const got = r === 'ok' ? await c.page.evaluate(() => window.__pin || {}).catch(() => ({})) : {};
    const clean = r === 'ok' && c.errors.length === 0;
    await c.close();
    return { got, clean };
  }

  scenario('pin-content', 'content tables (items, quests, skills, recipes, shop, land, tower, tuning) and every enemy the game builds match tools/pins/content.json', async (ctx) => {
    const notes = [];
    const { got, clean } = await pinRun(ctx, ['--pin=content'], 180, notes);
    const ok = pinCheck('content', got.content, notes);
    return { ok: ok && clean, notes };
  });

  // Since Build 22 the game's figures are rigs; PlaceholderVisual, which this pin describes, draws only the fallback look
  // (?look=classic, kept for one release). The pin runs in that look, so figures.json is the file Build 21 had: it proves
  // the fallback's figures are the ones players knew. The rigs are covered by `rig` (the contract) and by `pin-scenes`
  // (every drawn surface of three views, villagers and the heir among them).
  scenario('pin-figures', 'the fallback look\'s character builder (?look=classic): every figure\'s nodes, meshes, materials and poses match tools/pins/figures.json; material and mesh objects do not rise', async (ctx) => {
    const notes = [];
    const { got, clean } = await pinRun(ctx, ['--pin=figures'], 300, notes, 'classic');
    const ok = pinCheck('figures', got.figures, notes);
    return { ok: ok && clean, notes };
  });

  // The land's and the tower's HUD (world_hud.gd, lane N2): every screen drawn on a stand-in world, as a hash of its pixels,
  // and what taps, keys and the thumb stick do on each, in the default look (hud.json) and in the fallback (hud-classic.json).
  scenario('pin-hud', 'the land and tower HUD (world_hud.gd) on a stand-in world: every screen\'s pixels at two sizes, and what taps, keys and the stick do, match tools/pins/hud*.json in both looks', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const [name, look] of [['hud', null], ['hud-classic', 'classic']]) {
      const { got, clean } = await pinRun(ctx, ['--pin=hud'], 240, notes, look);
      ok = pinCheck(name, got.hud, notes) && clean && ok;
    }
    return { ok, notes };
  });

  const PIN_SCENES = ['g3-hearthvale', 'g3-greywood', 'tower-hall'];
  scenario('pin-scenes', 'Hearthvale, Greywood and the tower hall at Full in the default look (the cel look since Build 26, rigs): drawn surfaces by mesh and material match tools/pins/scene-*.json; objects and draw calls do not rise', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const g of PIN_SCENES) {
      const { got, clean } = await pinRun(ctx, [`--golden=${g}`, '--pin=scene', '--figures=kaykit'], 240, notes)  // the modular figures stream in when they arrive: the pin holds the scene with the figures in the pack;
      ok = pinCheck(`scene-${g}`, got[`scene-${g}`], notes) && clean && ok;
    }
    return { ok, notes };
  });
};

'use strict';

module.exports = function register({ lineOf, scenario, solo }) {
  // ---- 2b. tower walls (world_bot.gd): the tower opens directly (--shot-when=towermap
  // with no --shot only routes the land to the tower) and the bot works in logic steps.

  const towerDone = (lines) => lineOf(lines, /^TOWERBOT DONE /) || '';
  const towerNum = (l, k) => { const m = new RegExp(`\\b${k}=(\\d+)`).exec(l); return m ? Number(m[1]) : NaN; };

  scenario('tower-walls', 'wall bot: walls drawn where blocked, duels stand fighters on floor, stress walks never inside or stuck', (ctx) => solo(ctx, {
    args: ['--shot-when=towermap', '--towerbot=walls'], finish: /^TOWERBOT DONE /, seconds: 900,
    verify: (lines) => {
      const l = towerDone(lines);
      const bad = ['inside', 'stuck', 'clip', 'spawn_bad', 'wall_mismatch', 'duel_inside', 'duel_stuck', 'thin_cross',
        'real_duel_stuck', 'real_mismatch', 'frame_inside', 'frame_stuck', 'frame_unstuck'].filter((k) => towerNum(l, k) !== 0);
      if (bad.length) return `nonzero ${bad.join(', ')}: ${l}`;
      if (!/ real=ok\b/.test(l)) return `the real duel did not run: ${l}`;
      if (!lines.some((x) => /^TOWERBOT frames /.test(x))) return 'the per-frame pass did not run';
      if (lines.some((x) => /^UNSTUCK /.test(x))) return `the safety net fired during the sweep: ${lineOf(lines, /^UNSTUCK /)}`;
      return null;
    },
  }));

  scenario('tower-unstuck', 'hero put inside walls is freed within 1s (UNSTUCK line), and unstuck() steps back', (ctx) => solo(ctx, {
    args: ['--shot-when=towermap', '--towerbot=net'], finish: /^TOWERBOT DONE /, seconds: 300,
    verify: (lines) => {
      const l = towerDone(lines);
      if (towerNum(l, 'net_bad') !== 0 || !(towerNum(l, 'net_ok') >= 4) || !/ manual=ok\b/.test(l)) return `safety net failed: ${l}`;
      const n = lines.filter((x) => /^UNSTUCK tier=\d+ from=.* why=inside/.test(x)).length;
      return n >= 4 ? null : `expected 4 UNSTUCK lines, saw ${n}`;
    },
  }));

  // ---- 3. world tour

  // On the road north the bot is sometimes caught by a strong foe and loses,
  // depending on frame timing; it happens with unchanged code. That says nothing
  // about the build, so only that outcome is retried. A script error, a timeout
  // or a wrong result still fails on the first attempt.
  const TOUR_ATTEMPTS = 3;
  scenario('tour', 'tour bot walks to the tower, wins tier 1 and enters tier 2', async (ctx) => {
    const earlier = [];
    for (let attempt = 1; ; attempt++) {
      const res = await solo(ctx, {
        args: ['--autoplay=tour'], finish: /^WORLD tier=2 /, fail: /^TOUR hero fell/, seconds: 240, heroIsRig: true,
        verify: (lines) => {
          if (!lines.some((l) => /^LAND /.test(l)) || !lines.some((l) => /^WORLD tier=1 /.test(l))) return 'did not pass through the land and tier 1';
          const wins = lines.filter((l) => /^RESULT win /.test(l)).length;
          return wins >= 2 ? null : `only ${wins} duel win(s) before tier 2`;
        },
      });
      const fell = !res.ok && res.notes.some((n) => /^saw: TOUR hero fell/.test(n)) && !res.notes.some((n) => /script error/.test(n));
      if (!fell || attempt === TOUR_ATTEMPTS) return { ok: res.ok, notes: [...earlier, ...res.notes] };
      earlier.push(`attempt ${attempt}: the bot lost a fight on the road; retrying`);
    }
  }, true);

  // ---- 4. gather

  scenario('gather', 'gather bot mines, crafts and takes the task', (ctx) => solo(ctx, {
    args: ['--autoplay=gather'], finish: /^GATHER /, seconds: 120, heroIsRig: true,
    verify: (lines) => {
      const l = lineOf(lines, /^GATHER /);
      if (/mats=\{\s*\}/.test(l)) return `nothing gathered: ${l}`;
      if (!/mats=\{[^}]*: [1-9]/.test(l)) return `no material count above zero: ${l}`;
      if (!/made=\["/.test(l)) return `nothing made: ${l}`;
      if (!/task=\w+/.test(l)) return `no task taken: ${l}`;
      return null;
    },
  }));
};

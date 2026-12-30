'use strict';

module.exports = function register({ VH, VW, errorNotes, scenario, sleep, solo }) {
  // ---- 1. load

  scenario('load', 'title screen loads and the world builds (bot idles in it), no script errors', async (ctx) => {
    const relay = await ctx.newRelay();
    const notes = [];
    // Plain page, as a player gets it: boot, tap past the title, picture must not be blank.
    const plain = await ctx.client('plain');
    await plain.start(ctx.base, [], [relay.url]);
    await sleep(16000);
    for (let i = 0; i < 2; i++) {
      await plain.page.mouse.click(VW / 2, VH * 0.6);
      await sleep(3000);
    }
    const shot = await plain.page.screenshot();
    notes.push(...errorNotes([plain]));
    if (plain.errors.length === 0 && shot.length < 3000) notes.push(`screen looks blank (${shot.length} byte screenshot)`);
    await plain.close();
    if (notes.length) return { ok: false, notes };
    // Same page, but the pvp_a bot: the world builds without a title and says so.
    return solo(ctx, { args: ['--autoplay=pvp_a'], finish: /^LAND /, seconds: 60, heroIsRig: true });
  });
};

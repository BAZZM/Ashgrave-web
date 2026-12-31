'use strict';
// The browser part of qa.js: the published pack in headless Chromium, on a save of its own in a throwaway profile.
// What a reload, and a second tab of the same browser, do to the garlic in localStorage. Solo play: no relay is met.
const fs = require('fs');
const os = require('os');
const path = require('path');

const KEY = 'ashgrave_save_v1';
const W = 640;
const H = 360;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function run() {
  return [...await go(false), ...await go(true)];
}

// two: a second tab is open from the start. Without it, the plain reload.
async function go(two) {
  const { chromium } = require('playwright');
  const { startStatic, ROOT } = require('../check.js');
  const site = await startStatic();
  const rows = [];
  const save = JSON.parse(fs.readFileSync(path.join(ROOT, 'tools/fixtures/old-bare.json')));
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'lantern-tab-'));
  const ctx = await chromium.launchPersistentContext(profile, { viewport: { width: W, height: H }, args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const errors = [];
  // The save's stamp is now: the game then opens on the land, by the hearth in Ballusbag, with no title.
  await ctx.addInitScript(([k, text]) => { try {
    Object.defineProperty(Navigator.prototype, 'deviceMemory', { configurable: true, get: () => 8 });
    if (!localStorage.getItem(k)) localStorage.setItem(k, JSON.stringify({ ...JSON.parse(text), gold: 100, stamp: Date.now() }));
  } catch (e) { /* about:blank */ } }, [KEY, JSON.stringify(save)]);
  const gold = (p) => p.evaluate((k) => JSON.parse(localStorage.getItem(k)).gold, KEY);
  const tap = (p, x, y) => p.mouse.click(x * W / 1280, y * H / 720);
  const open = async (p) => {
    await p.goto(`${site.url}/index.html?relay=${site.url.replace('http', 'ws')}&quality=safe`);
    await ready(p);
  };
  // Up when the game has written its first save (it puts a pid's worth of new keys in).
  const ready = async (p) => {
    const was = await p.evaluate((k) => JSON.parse(localStorage.getItem(k)).stamp, KEY);
    for (let i = 0; i < 240; i++) {
      await sleep(500);
      if (await p.evaluate(() => !!document.querySelector('canvas') && window.__qaFrames > 40)) break;
    }
    await sleep(6000);
    return was;
  };
  await ctx.addInitScript(() => { window.__qaFrames = 0; const f = window.requestAnimationFrame; window.requestAnimationFrame = (c) => f.call(window, (t) => { window.__qaFrames++; c(t); }); });
  const shot = async (p, n) => { if (process.env.QA_SHOTS) await p.screenshot({ path: path.join(process.env.QA_SHOTS, `${n}.png`) }); };
  const watch = (p) => p.on('console', (m) => { if (/SCRIPT ERROR|Parse Error/.test(m.text())) errors.push(m.text().slice(0, 300)); });
  try {
    const old = two ? await ctx.newPage() : null;
    if (two) {
      watch(old);
      await open(old);
    }
    const p = await ctx.newPage();
    watch(p);
    await open(p);
    await shot(p, 'land');
    await p.keyboard.press('l');
    await sleep(3000);
    await shot(p, 'house');
    await tap(p, 1005, 247); // Hold'em
    let paid = 0;
    for (let i = 0; i < 60 && !paid; i++) { // all in, as soon as it is offered
      await tap(p, 1204, 677);
      for (let k = 0; k < 6 && !paid; k++) { await sleep(60); paid = 100 - await gold(p); }
    }
    await shot(p, 'allin');
    await p.reload();
    const after = await gold(p);
    await ready(p);
    await shot(p, 'again');
    const settled = await gold(p);
    // Back in Ballusbag the door fetches the house's rules by itself for a hand like this (lantern_gate.gd), so it may be over by now: then the purse has its end, once.
    const kept = JSON.parse(await p.evaluate((k) => localStorage.getItem(k), KEY + '_book'));
    const now = 100 + kept.rows.reduce((t, r) => t + r.back + r.pay - r.stake, 0);
    if (!two) rows.push(['browser-reload', paid !== 20 || after !== 80 || kept.rows.length !== 1 || Math.abs(settled - now) > 0 && settled !== 80 ? `all in for ${paid}, after the reload ${after}, after the game is up ${settled}, book ${now}` : '', `all in for 20, tab reloaded before the cards: 80 in localStorage before and after, the bet cannot be taken back; the hand is ${kept.rows[0].state} (${settled}) once the game is up`]);
    if (!two) throw 0;
    // The tab that was open all along still holds 100. Whatever makes it save writes that: here a 1 garlic bet of its own.
    await old.bringToFront();
    const was = await gold(old);
    for (let i = 0; i < 12 && await gold(old) === was; i++) { // a slow frame may miss a press
      await old.keyboard.press('l');
      await sleep(2500);
      await tap(old, 1005, 303); // Roulette
      await sleep(1500);
      await tap(old, 899, 438); // 1 on red
      await sleep(700);
      await tap(old, 1059, 576); // SPIN
      await sleep(1500);
    }
    await sleep(6000);
    await shot(old, 'old');
    // The all-in was cut off by the reload: whoever is in the house first after it finishes the hand from the book, so it may
    // have won. The purse must be the 100 it had and every round's result, each once, and both tabs must say so.
    // The save itself is whichever tab wrote last, with the point in the book that its garlic had reached; the next start levels them.
    await p.close();
    const left = await gold(old);
    await old.reload();
    await ready(old);
    const back = await gold(old);
    const book = JSON.parse(await old.evaluate((k) => localStorage.getItem(k), KEY + '_book'));
    const net = (r) => r.back + r.pay - r.stake;
    const sum = book.base + book.rows.reduce((t, r) => t + net(r), 0);
    const told = book.rows.map((r) => `${r.kind} ${r.stake} staked, ${r.how || r.state} ${net(r)}`).join('; ');
    rows.push(['browser-two-tabs', back === was && was === 80 && book.rows.length < 2 ? 'harness: the older tab never bet'
      : back !== 100 + sum || sum !== book.total || !book.rows.some((r) => r.kind === 'P' && r.stake === 20) || !book.rows.some((r) => r.kind === 'R')
        ? `purse ${left} then ${back}, book ${sum} (${book.total}): ${told}` : '', `an older tab that still held 100 bets 1: purse ${left} on disk, ${back} after the next start = 100 and the book's rounds (${told})`]);
  } catch (e) { if (e) rows.push(['browser', `harness: ${String(e.stack).slice(0, 500)}`, '']); }
  if (two || errors.length) rows.push(['browser-errors', errors.slice(0, 2).join('; '), 'no script error in any tab']);
  await ctx.close().catch(() => {});
  site.close();
  fs.rmSync(profile, { recursive: true, force: true });
  return rows;
}

module.exports = { run };

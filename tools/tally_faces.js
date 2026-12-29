#!/usr/bin/env node
// Runs `--looktest=proof-faces` for the names given (comma-separated) and prints its FACE lines. For tools/tally_faces.py.
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const ROOT = path.resolve(__dirname, '..');
const figs = process.argv[2];
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm' };
const args = ['--', '--looktest=proof-faces', `--proof-figs=${figs}`, '--rig'];

const server = http.createServer((req, res) => {
  const file = path.join(ROOT, path.normalize(decodeURIComponent(req.url.split('?')[0])));
  if (!file.startsWith(ROOT) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404).end(); return; }
  res.writeHead(200, { 'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream' });
  if (path.basename(file) === 'index.html') res.end(fs.readFileSync(file, 'utf8').replace('"args":[]', `"args":${JSON.stringify(args)}`));
  else fs.createReadStream(file).pipe(res);
});

server.listen(0, '127.0.0.1', async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const page = await browser.newPage({ viewport: { width: 900, height: 800 }, deviceScaleFactor: 1 });
  let done = false;
  page.on('console', (m) => {
    const t = m.text();
    if (t.startsWith('FACE ') || /SCRIPT ERROR|Parse Error/.test(t)) console.log(t);
    if (t.startsWith('FACES done')) done = true;
  });
  const until = Date.now() + 40000 + 12000 * figs.split(',').length;
  await page.goto(`http://127.0.0.1:${server.address().port}/index.html?relay=ws://127.0.0.1:9`);
  while (!done && Date.now() < until) await page.waitForTimeout(200);
  await browser.close();
  server.close();
  process.exit(done ? 0 : 1);
});

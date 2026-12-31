// node tools/audio/offline_audio.cjs with Playwright and Chromium, or set CHROME_PATH.
const { chromium } = require('playwright');
const { readFileSync } = require('node:fs');
const { resolve } = require('node:path');
const http = require('node:http');
const assert = require('node:assert/strict');
const files = new Map(['engine452.audio.position.worklet.js', 'engine452.audio.worklet.js']
  .map(name => ['/' + name, readFileSync(resolve(__dirname, '../..', name))]));
const serve = http.createServer((req, res) => {
  if (files.has(req.url)) {
    res.writeHead(200, {'Content-Type': 'text/javascript'}).end(files.get(req.url));
  } else if (req.url === '/') {
    res.writeHead(200, {'Content-Type':'text/html'}).end('<!doctype html><title>Offline</title>');
  } else res.writeHead(404).end();
});

(async () => {
  await new Promise(resolve => serve.listen(0, '127.0.0.1', resolve));
  const origin = 'http://127.0.0.1:' + serve.address().port;
  const browser = await chromium.launch({
    headless: true, executablePath: process.env.CHROME_PATH || undefined,
    args: ['--mute-audio', '--disable-notifications', '--disable-background-networking'],
  });
  try {
    console.log('Headless Chrome', browser.version());
    const page = await browser.newPage();
    await page.route('**/*', route => route.request().url().startsWith(origin + '/') ? route.continue() : route.abort());
    await page.goto(origin);
    for (const rate of [48000, 44100]) {
      const schedule = [[0, 1], [2, 1], [4, 0.5], [6, 0.5], [8, 1], [10, 0], [12, 1]];
      const observed = await page.evaluate(async ({rate, schedule}) => {
        const frames = 16 * 128;
        const ctx = new OfflineAudioContext(2, frames, rate);
        await ctx.audioWorklet.addModule('/engine452.audio.position.worklet.js');
        await ctx.audioWorklet.addModule('/engine452.audio.worklet.js');
        const pos = new AudioWorkletNode(ctx, 'godot-position-reporting-processor');
        const mix = new AudioWorkletNode(ctx, 'godot-processor', {outputChannelCount: [2]});
        const errors = [], counts = [], reads = [];
        pos.onprocessorerror = () => errors.push('position');
        mix.onprocessorerror = () => errors.push('mixer');
        pos.port.onmessage = ({data}) => data.type === 'position' ? counts.push(data.data) : errors.push('unexpected position');
        mix.port.onmessage = ({data}) => data.cmd === 'read' ? reads.push(data.data) : errors.push('unexpected mixer');
        const reset = pos.parameters.get('reset');
        for (const [q, v] of schedule) reset.setValueAtTime(v, q * 128 / rate);
        const constant = ctx.createConstantSource();
        constant.offset.value = 0.125;
        constant.connect(pos).connect(ctx.destination);
        constant.start(0);
        // Three complete stereo quanta followed by an underrun. No output device.
        const pair = new Float32Array(3 * 128 * 2);
        for (let i = 0; i < pair.length; i += 2) {
          pair[i] = 0.25;
          pair[i + 1] = -0.5;
        }
        mix.port.postMessage({cmd: 'start_nothreads', data: [pair, 0]});
        mix.connect(ctx.destination);
        const rendered = await ctx.startRendering();
        const deadline = performance.now() + 1500;
        while ((counts.length < 16 || reads.length < 3) && performance.now() < deadline)
          await new Promise(done => setTimeout(done, 10));
        const channels = [0,1].map(c => {
          const buf = rendered.getChannelData(c);
          return Array.from({length:16}, (_, q) => {
            const values = buf.subarray(q * 128, (q + 1) * 128);
            return values.every(x => x === values[0]) ? values[0] : 'mixed';
          });
        });
        return { rate, errors, automation: reset.automationRate, counts, reads, channels };
      }, {rate, schedule});
      console.log(JSON.stringify(observed));
      assert.deepEqual(observed.errors, []);
      assert.equal(observed.automation, 'k-rate');
      assert.deepEqual(observed.counts, [128,256,384,512,128,256,384,512,128,256,384,512,128,256,384,512]);
      assert.deepEqual(observed.reads, [256,256,256]);
      assert.deepEqual(observed.channels, [0.25,-0.5].map(x => [x,x,x,...Array(13).fill(0)]));
    }
    console.log('PASS offline reset, stereo, underrun');
  } finally { await browser.close(); }
})().catch(error => {console.error(error); process.exitCode = 1;}).finally(() => serve.close());

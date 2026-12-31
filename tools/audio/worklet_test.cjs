// node tools/audio/worklet_test.cjs — synthetic buffers only, no audio device.
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { resolve } = require('node:path');
const { test } = require('node:test');
const vm = require('node:vm');

const source = name => readFileSync(resolve(__dirname, '../..', name), 'utf8');
const processors = {};
const context = vm.createContext({
	AudioWorkletProcessor: class {
		constructor() {
			this.sent = [];
			this.port = { postMessage: msg => this.sent.push({ ...msg }) };
		}
	},
	registerProcessor(name, ctor) { processors[name] = ctor; },
});
for (const name of ['engine452.audio.worklet.js', 'engine452.audio.position.worklet.js']) {
	vm.runInContext(source(name), context, { filename: name });
}
const Mixer = processors['godot-processor'];
const Position = processors['godot-position-reporting-processor'];
const samples = (...values) => Float32Array.from(values);
function send(node, cmd, data) {
	node.port.onmessage({ data: { cmd, data } });
}
function render(node, frames = 2) {
	const output = [new Float32Array(frames), new Float32Array(frames)];
	assert.equal(node.process([], [output], {}), true);
	return output.map(ch => Array.from(ch));
}

test('stereo queue wraps both cursors, one read per complete quantum', () => {
	const node = new Mixer();
	send(node, 'start_nothreads', [samples(1, 2, 3, 4, 5, 6), 0]);
	assert.deepEqual(render(node), [[1, 3], [2, 4]]);
	send(node, 'chunk', samples(7, 8, 9, 10));
	assert.deepEqual(render(node), [[5, 7], [6, 8]]);
	send(node, 'chunk', samples(11, 12, 13, 14));
	assert.deepEqual(render(node), [[9, 11], [10, 12]]);
	assert.deepEqual(render(node, 1), [[13], [14]]);
	assert.deepEqual(node.sent, [4, 4, 4, 2].map(data => ({ cmd: 'read', data })));
});

test('underrun leaves silence and keeps the partial quantum for refill', () => {
	const node = new Mixer();
	send(node, 'start_nothreads', [samples(1, 2, 3, 4, 5, 6), 0]);
	render(node);
	assert.deepEqual(render(node), [[0, 0], [0, 0]]);
	assert.equal(node.sent.length, 1);
	send(node, 'chunk', samples(7, 8, 9, 10));
	assert.deepEqual(render(node), [[5, 7], [6, 8]]);
});

test('oversized refills cannot overwrite queued samples or advance cursors', () => {
	const node = new Mixer();
	send(node, 'start_nothreads', [samples(1, 2, 3, 4, 5, 6), 0]);
	render(node);
	send(node, 'chunk', new Float32Array(6));
	send(node, 'chunk', new Float32Array(20));
	assert.equal(node.output.data_left(), 2);
	send(node, 'chunk', samples(7, 8, 9, 10));
	assert.deepEqual(render(node), [[5, 7], [6, 8]]);
});

test('ignore refills before start and after terminal stop', () => {
	const node = new Mixer();
	send(node, 'chunk', samples(1, 2));
	send(node, 'start_nothreads', [samples(1, 2), 0]);
	render(node, 1);
	send(node, 'stop');
	send(node, 'chunk', samples(3, 4));
	assert.equal(node.output, null);
	assert.equal(node.process([], [], {}), false);
	assert.equal(node.sent.length, 1);
});

test('shared buffers retain atomic sample counts and ignore message refills', () => {
	const node = new Mixer();
	const state = new Int32Array(new SharedArrayBuffer(16));
	state[3] = 4;
	send(node, 'start', [state, new Float32Array(4), samples(1, 2, 3, 4)]);
	assert.deepEqual(render(node), [[1, 3], [2, 4]]);
	send(node, 'chunk', samples(5, 6));
	assert.deepEqual(Array.from(state), [0, 1, 0, 0]);
	assert.equal(node.sent.length, 0);
});

function count(node, level, frames = 128) {
	const input = frames ? [[new Float32Array(frames)]] : [];
	assert.equal(node.process(input, [], { reset: samples(level) }), true);
	return node.sent.at(-1);
}

test('k-rate reset counts the first block, advances while held, rearms at zero', () => {
	const [param] = Position.parameterDescriptors;
	assert.equal(param.name, 'reset');
	assert.equal(param.automationRate, 'k-rate');
	assert.deepEqual([param.minValue, param.defaultValue, param.maxValue], [0, 0, 1]);
	const node = new Position();
	assert.deepEqual(count(node, 1), { type: 'position', data: 128 });
	assert.equal(count(node, 1).data, 256);
	assert.equal(count(node, 0).data, 384);
	count(node, 1, 0);
	assert.equal(node.sent.length, 3);
	assert.equal(count(node, 1, 64).data, 64);
});

test('actual engine checkout cancels old automation and resets on immediate reuse', () => {
	const js = source('engine452.js');
	const start = js.indexOf('getPositionWorklet(){');
	const end = js.indexOf('clear(){', start);
	assert.ok(start >= 0 && end > start);
	const events = [];
	const reset = {
		cancelScheduledValues(time) {
			while (events.length && events.at(-1).time >= time) events.pop();
		},
		setValueAtTime(value, time) { events.push({ value, time }); },
	};
	const pooled = { port: {}, parameters: new Map([['reset', reset]]) };
	const GodotAudio = { ctx: { currentTime: 0 }, audioPositionWorkletNodes: [] };
	const checkout = vm.runInNewContext('({' + js.slice(start, end) + '}).getPositionWorklet', { GodotAudio });
	const node = new Position();
	for (const time of [0, 0.01, 0.02]) {
		GodotAudio.ctx.currentTime = time;
		GodotAudio.audioPositionWorkletNodes.push(pooled);
		assert.equal(checkout.call({ offset: 0 }), pooled);
		const pending = events.filter(e => e.time >= time);
		assert.equal(pending.length, 2);
		const level = pending[0].value;
		assert.ok(level > 0 && level <= 1);
		assert.equal(pending[0].time, time);
		assert.deepEqual(pending[1], { value: 0, time: time + 1 });
		assert.equal(count(node, level).data, 128);
		assert.equal(count(node, level).data, 256);
	}
});

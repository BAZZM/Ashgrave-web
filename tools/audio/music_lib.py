"""Engine for tools/audio/music.py: a small score DSL, MIDI writing, fluidsynth stem rendering,
numpy mixing (reverb, bus compression, loudness, true-peak limiting), seamless loop folding,
encoding and analysis. Everything is deterministic: seeds are fixed, fluidsynth renders float
output without dither, and the encoders run with bitexact flags."""

import math
import os
import random
import subprocess
import zlib

import mido
import numpy as np
import pyloudnorm as pyln
import soundfile as sf
from scipy import signal
from scipy.ndimage import minimum_filter1d, uniform_filter1d

SR = 44100
TPB = 480
SF_MAIN = '/usr/share/sounds/sf3/MuseScore_General_Full.sf3'
SF_FALLBACK = '/usr/share/sounds/sf2/FluidR3_GM.sf2'

# ---------------------------------------------------------------- pitch and chords

_BASE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def pn(x):
    """'Bb4' -> 70, 'C#5' -> 73, ints pass through."""
    if isinstance(x, (int, np.integer)):
        return int(x)
    i, acc = 1, 0
    while x[i] in '#b':
        acc += 1 if x[i] == '#' else -1
        i += 1
    return 12 * (int(x[i:]) + 1) + _BASE[x[0]] + acc


KINDS = {
    '': [0, 4, 7], 'm': [0, 3, 7], '7': [0, 4, 7, 10], 'm7': [0, 3, 7, 10], 'maj7': [0, 4, 7, 11],
    'sus4': [0, 5, 7], 'sus2': [0, 2, 7], '5': [0, 7], 'm9': [0, 3, 7, 10, 14], 'add9': [0, 4, 7, 14],
    'madd9': [0, 3, 7, 14], '7#9': [0, 4, 7, 10, 15], 'dim': [0, 3, 6],
}


def chord_root(sym):
    r = sym[0]
    if len(sym) > 1 and sym[1] in '#b':
        r += sym[1]
    return r, sym[len(r):]


def chord(sym, octave=3):
    r, kind = chord_root(sym)
    root = pn(r + str(octave))
    return [root + i for i in KINDS[kind]]


def root_of(sym, octave=2):
    return pn(chord_root(sym)[0] + str(octave))


def voice(sym, low=52, n=4):
    """Close-ish voicing of the chord at or above `low`, n notes, root doubled at the top."""
    r, kind = chord_root(sym)
    pcs = [(pn(r + '0') + i) % 12 for i in KINDS[kind]]
    out, p = [], low
    while len(out) < n:
        if p % 12 in pcs:
            out.append(p)
        p += 1
    return out


# ---------------------------------------------------------------- score

def _seed(*parts):
    return zlib.crc32('/'.join(str(p) for p in parts).encode())


class Part:
    def __init__(self, song, name, prog=0, drums=False, level=0.0, pan=0.0, rev=0.2,
                 swing=0.0, hv=7.0, ht=0.006, synth=None, legato=1.0, sf=None):
        self.song, self.name, self.prog, self.drums = song, name, prog, drums
        self.level, self.pan, self.rev, self.swing = level, pan, rev, swing
        self.hv, self.ht, self.synth, self.legato, self.sf = hv, ht, synth, legato, sf
        self.notes = []  # [beat, pitch, dur_beats, vel]

    def n(self, beat, pitch, dur, vel=90):
        if dur > 0 and vel > 0:
            self.notes.append([float(beat), pn(pitch), float(dur), float(vel)])
        return self

    def chord(self, beat, pitches, dur, vel=80, strum=0.0):
        for i, p in enumerate(pitches):
            self.n(beat + i * strum, p, dur - i * strum, vel)
        return self


class Song:
    def __init__(self, name, bpm, bars, loop=True, beats=4, key='', mood='', tail=4.5, stop=None, rt60=2.2):
        self.name, self.bpm, self.bars, self.loop, self.beats, self.rt60 = name, bpm, bars, loop, beats, rt60
        self.key, self.mood, self.tail, self.stop = key, mood, tail, stop
        self.parts = []

    def part(self, name, **kw):
        p = Part(self, name, **kw)
        self.parts.append(p)
        return p

    @property
    def seconds(self):
        return self.bars * self.beats * 60.0 / self.bpm

    def bar(self, b):
        return b * self.beats

    def sec(self, beat):
        return beat * 60.0 / self.bpm

    # timing with swing and humanisation, in seconds
    def note_times(self, part):
        rng = random.Random(_seed(self.name, part.name))
        out = []
        for beat, pitch, dur, vel in sorted(part.notes, key=lambda x: (x[0], x[1])):
            b = beat
            if part.swing:
                q = beat * 4
                qi = round(q)
                if abs(q - qi) < 1e-6 and qi % 2 == 1:
                    b += part.swing * 0.25
            t0 = self.sec(b) + rng.gauss(0, part.ht)
            t0 = max(0.0, t0)
            t1 = self.sec(beat + dur * part.legato) + (t0 - self.sec(b))
            v = vel + rng.gauss(0, part.hv)
            out.append((t0, max(t0 + 0.02, t1), pitch, int(min(127, max(1, round(v))))))
        return out


# ---------------------------------------------------------------- MIDI + rendering

def write_midi(song, part, path):
    mid = mido.MidiFile(type=0, ticks_per_beat=TPB)
    tr = mido.MidiTrack()
    mid.tracks.append(tr)
    tps = song.bpm / 60.0 * TPB
    ch = 9 if part.drums else 0
    ev = [(0, 0, mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(song.bpm)))]
    head = [('control_change', dict(control=0, value=0)),
            ('program_change', dict(program=part.prog)),
            ('control_change', dict(control=7, value=110)),
            ('control_change', dict(control=11, value=127)),
            ('control_change', dict(control=10, value=int(round(64 + part.pan * 63)))),
            ('control_change', dict(control=91, value=0)),
            ('control_change', dict(control=93, value=0))]
    for t, kw in head:
        if part.drums and kw.get('control') == 0:
            continue  # the drum channel keeps the percussion bank
        ev.append((0, 1, mido.Message(t, channel=ch, **kw)))
    notes = song.note_times(part)
    # trim overlaps on the same pitch so a note-off never cuts a newer note
    byp = {}
    for i, (t0, t1, p, v) in enumerate(notes):
        byp.setdefault(p, []).append(i)
    notes = [list(x) for x in notes]
    for p, idx in byp.items():
        idx.sort(key=lambda i: notes[i][0])
        for a, b in zip(idx, idx[1:]):
            if notes[a][1] > notes[b][0] - 0.004:
                notes[a][1] = max(notes[a][0] + 0.01, notes[b][0] - 0.004)
    for t0, t1, p, v in notes:
        ev.append((int(round(t0 * tps)), 3, mido.Message('note_on', channel=ch, note=p, velocity=v)))
        ev.append((int(round(t1 * tps)), 2, mido.Message('note_off', channel=ch, note=p, velocity=0)))
    end = int(round((song.seconds + song.tail) * tps))
    ev.append((end, 4, mido.Message('control_change', channel=ch, control=110, value=0)))
    ev.sort(key=lambda e: (e[0], e[1]))
    last = 0
    for tick, _, msg in ev:
        tr.append(msg.copy(time=tick - last))
        last = tick
    tr.append(mido.MetaMessage('end_of_track', time=0))
    mid.save(path)


def soundfont():
    return SF_MAIN if os.path.exists(SF_MAIN) else SF_FALLBACK


def fs_render(mid_path, wav_path, sfont):
    subprocess.run(['fluidsynth', '-ni', '-q', '-R', '0', '-C', '0', '-g', '0.5', '-r', str(SR),
                    '-o', 'synth.polyphony=512', '-O', 'float', '-T', 'wav', '-F', wav_path,
                    sfont, mid_path], check=True, capture_output=True)


def render_sub(song, part, n):
    """Own-synthesised sub bass: sine plus a little 2nd harmonic, gentle saturation."""
    out = np.zeros(n)
    for t0, t1, p, v in song.note_times(part):
        f = 440.0 * 2 ** ((p - 69) / 12.0)
        a = int(t0 * SR)
        rel = 0.09
        m = int((t1 - t0 + rel) * SR)
        m = min(m, n - a)
        if m <= 0:
            continue
        t = np.arange(m) / SR
        env = np.minimum(1.0, t / 0.012)
        dur = t1 - t0
        env *= np.where(t < dur, 1.0, np.clip(1 - (t - dur) / rel, 0, 1))
        env *= np.exp(-t * 0.35)
        y = np.sin(2 * np.pi * f * t) + 0.22 * np.sin(4 * np.pi * f * t + 0.3)
        y = np.tanh(1.4 * y) / np.tanh(1.4)
        out[a:a + m] += y * env * (v / 127.0) ** 1.3
    return np.stack([out, out], axis=1) * 0.5


def stem_jobs(song, workdir):
    jobs = []
    for part in song.parts:
        if part.synth:
            continue
        mid = os.path.join(workdir, f'{song.name}__{part.name}.mid')
        wav = os.path.join(workdir, f'{song.name}__{part.name}.wav')
        write_midi(song, part, mid)
        jobs.append((part, mid, wav))
    return jobs


def load_stem(wav, n):
    x, sr = sf.read(wav, dtype='float64', always_2d=True)
    assert sr == SR
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    if len(x) < n:
        x = np.vstack([x, np.zeros((n - len(x), 2))])
    return x[:n]


# ---------------------------------------------------------------- DSP

_METER = pyln.Meter(SR)


def lufs(x):
    if len(x) < SR // 2:
        x = np.vstack([x, np.zeros((SR // 2 - len(x), 2))])
    with np.errstate(divide='ignore'):
        return _METER.integrated_loudness(x)


def make_ir(rt60=2.3, seconds=3.0, predelay=0.022, seed=11):
    rng = np.random.default_rng(seed)
    m = int(seconds * SR)
    t = np.arange(m) / SR
    noise = rng.standard_normal((m, 2))
    b, a = signal.butter(2, 1800 / (SR / 2))
    lo = signal.lfilter(b, a, noise, axis=0)
    hi = noise - lo
    ir = lo * np.exp(-6.9 * t / rt60)[:, None] + hi * np.exp(-6.9 * t / (rt60 * 0.42))[:, None]
    ir *= np.minimum(1, t / 0.008)[:, None]
    # a few early reflections
    for d, g, s in [(0.011, 0.5, 0), (0.017, 0.4, 1), (0.029, 0.33, 0), (0.037, 0.3, 1), (0.053, 0.22, 0)]:
        ir[int(d * SR), s] += g * 6
    b, a = signal.butter(2, [160 / (SR / 2), 9000 / (SR / 2)], btype='band')
    ir = signal.lfilter(b, a, ir, axis=0)
    ir = np.vstack([np.zeros((int(predelay * SR), 2)), ir])
    ir /= np.sqrt((ir ** 2).sum(axis=0).mean())
    return ir


def fold(x, L):
    out = np.zeros((L, x.shape[1]))
    for k in range(0, len(x), L):
        c = x[k:k + L]
        out[:len(c)] += c
    return out


def compress(x, ratio=2.0, att=0.02, rel=0.30, pct=80, loop=False):
    """Gentle RMS bus compressor; on loops it runs over two copies and keeps the second
    so the envelope at the start already carries the end's state."""
    y = np.vstack([x, x]) if loop else x
    blk = 256
    nb = len(y) // blk + 1
    pad = np.vstack([y, np.zeros((nb * blk - len(y), 2))])
    rms = np.sqrt((pad.reshape(nb, blk, 2) ** 2).mean(axis=(1, 2)) + 1e-12)
    db = 20 * np.log10(rms)
    ca = math.exp(-blk / (att * SR))
    cr = math.exp(-blk / (rel * SR))
    env = np.empty(nb)
    e = db[0]
    for i in range(nb):
        c = ca if db[i] > e else cr
        e = c * e + (1 - c) * db[i]
        env[i] = e
    active = env[env > env.max() - 40]
    thr = np.percentile(active, pct)
    gdb = np.minimum(0.0, (thr - env) * (1 - 1 / ratio))
    centers = np.arange(nb) * blk + blk / 2
    g = 10 ** (np.interp(np.arange(len(y)), centers, gdb) / 20)
    y = y * g[:, None]
    return y[len(x):] if loop else y


def true_peak_curve(x):
    up = signal.resample_poly(x, 4, 1, axis=0)
    pk = np.abs(up).max(axis=1)
    pk = pk[:len(x) * 4].reshape(len(x), 4).max(axis=1)
    return np.maximum(pk, np.abs(x).max(axis=1))


def true_peak_db(x):
    return 20 * np.log10(true_peak_curve(x).max() + 1e-12)


def limit(x, ceil_db=-1.5, loop=False):
    c = 10 ** (ceil_db / 20)
    pad = 8192
    xx = np.vstack([x[-pad:], x, x[:pad]]) if loop else x
    need = np.minimum(1.0, c / np.maximum(true_peak_curve(xx), 1e-9))
    if need.min() >= 1.0:
        return x
    w = int(0.008 * SR)
    g = minimum_filter1d(need, 2 * w + 1)
    g = uniform_filter1d(g, w + 1)
    g = np.minimum(g, need)
    y = xx * g[:, None]
    return y[pad:-pad] if loop else y


def finish(x, loop, target=-18.0, ceil_db=-2.2):
    for _ in range(4):
        x = x * 10 ** ((target - lufs(x)) / 20)
        x = limit(x, ceil_db, loop)
        if abs(lufs(x) - target) < 0.1 and true_peak_db(x) <= ceil_db + 0.05:
            break
    return x


def mix(song, stems, ir):
    """stems: list of (part, stereo array). Each stem is levelled to -20 LUFS, then offset by
    part.level dB; part.rev is its send into the shared convolution reverb."""
    n = len(stems[0][1])
    dry = np.zeros((n, 2))
    send = np.zeros((n, 2))
    report = []
    for part, x in stems:
        L = lufs(x)
        rms = 20 * np.log10(np.sqrt((x ** 2).mean()) + 1e-12)
        report.append((part.name, part.prog if not part.synth else part.synth, L, rms))
        if not np.isfinite(L) or L < -70:
            continue
        g = 10 ** ((-20 - L + part.level) / 20)
        dry += x * g
        send += x * g * part.rev
    wet = np.column_stack([signal.oaconvolve(send[:, c], ir[:, c])[:n + len(ir)] for c in range(2)])
    total = np.zeros((n + len(ir), 2))
    total[:n] += dry
    total[:len(wet)] += wet * 0.55
    # gentle low cut under 28 Hz and DC removal
    b, a = signal.butter(2, 28 / (SR / 2), btype='high')
    total = signal.lfilter(b, a, total, axis=0)
    return total, report


# ---------------------------------------------------------------- encode + analyse

def encode(wav, ogg, m4a, vq, aac_kbps):
    common = ['ffmpeg', '-y', '-v', 'error', '-i', wav, '-map_metadata', '-1',
              '-fflags', '+bitexact', '-flags:a', '+bitexact', '-ar', str(SR), '-ac', '2']
    subprocess.run(common + ['-c:a', 'libvorbis', '-q:a', str(vq), ogg], check=True)
    subprocess.run(common + ['-c:a', 'aac', '-b:a', f'{aac_kbps}k', '-movflags', '+faststart', m4a],
                   check=True)


def decode(path):
    r = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-'],
                       check=True, capture_output=True)
    return np.frombuffer(r.stdout, dtype=np.float32).reshape(-1, 2).astype(np.float64)


BANDS = [(20, 60, 'sub'), (60, 250, 'low'), (250, 2000, 'mid'), (2000, 6000, 'pres'), (6000, 20000, 'air')]


def spectrum(x):
    f, p = signal.welch(x.mean(axis=1), SR, nperseg=8192)
    tot = p[(f >= 20)].sum() + 1e-20
    return {name: round(10 * np.log10(p[(f >= a) & (f < b)].sum() / tot + 1e-20), 1) for a, b, name in BANDS}


def seam(x, bar=None):
    """Loop seam: the step from the last sample to the first against the music's own sample
    steps; a high-passed click check across the wrap; 20 ms RMS continuity across the wrap,
    compared with the same jump measured at every bar line inside the loop (downbeats jump too)."""
    d = np.abs(np.diff(x, axis=0)).max(axis=1)
    step = np.abs(x[0] - x[-1]).max()
    w = int(0.02 * SR)

    def jump(i):
        a = np.sqrt((x[i - w:i] ** 2).mean()) if i else np.sqrt((x[-w:] ** 2).mean())
        b = np.sqrt((x[i:i + w] ** 2).mean())
        return 20 * np.log10((b + 1e-9) / (a + 1e-9))
    bb, ab = signal.butter(4, 6000 / (SR / 2), btype='high')
    wrap = np.vstack([x[-4096:], x[:4096]])
    hp = np.abs(signal.lfilter(bb, ab, wrap, axis=0)).max(axis=1)
    hp_all = np.abs(signal.lfilter(bb, ab, x, axis=0)).max(axis=1)
    out = {'step': round(float(step), 4), 'p99_step': round(float(np.percentile(d, 99)), 4),
           'hf_click_ratio': round(float(hp[4096 - 64:4096 + 64].max() / (np.percentile(hp_all, 99.9) + 1e-12)), 2),
           'rms_jump_db': round(float(jump(0)), 2)}
    if bar:
        js = [jump(int(round(k * bar))) for k in range(1, int(len(x) / bar + .01))]
        out['barline_jump_db_median_max'] = [round(float(np.median(js)), 2), round(float(np.max(js)), 2)]
    return out


def analyse(x, loop, bar=None):
    a = {
        'seconds': round(len(x) / SR, 3),
        'lufs': round(float(lufs(x)), 2),
        'peak_db': round(float(20 * np.log10(np.abs(x).max() + 1e-12)), 2),
        'true_peak_db': round(float(true_peak_db(x)), 2),
        'clipped': int((np.abs(x) >= 0.999).sum()),
        'dc': round(float(np.abs(x.mean(axis=0)).max()), 5),
        'bands_db': spectrum(x),
    }
    if loop:
        a['seam'] = seam(x, bar)
    return a

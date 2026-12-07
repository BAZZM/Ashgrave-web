"""Small DSP kit for tools/audio/sfx.py (lane B: effects and ambience).

Everything is synthesised here in numpy/scipy, or rendered from the MIT
soundfonts with fluidsynth (`render_notes`). No recordings are read.
Every random choice takes an explicit numpy Generator, so a run is repeatable.
"""
import os
import struct
import subprocess
import tempfile

import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
SF_MUSESCORE = "/usr/share/sounds/sf3/MuseScore_General_Full.sf3"
SF_FLUID = "/usr/share/sounds/sf2/FluidR3_GM.sf2"


def tax(dur, sr=SR):
    return np.arange(int(round(dur * sr))) / sr


def n_of(dur, sr=SR):
    return int(round(dur * sr))


def osc(freq, sr=SR, phase=0.0):
    """Sine whose instantaneous frequency follows the array `freq`."""
    return np.sin(phase + 2 * np.pi * np.cumsum(freq) / sr)


def ar_env(t, attack, tau, curve=1.0):
    """Raised-sine attack to 1 at `attack`, then exponential decay with time constant tau."""
    e = np.exp(-np.maximum(t - attack, 0) / tau)
    if attack > 0:
        a = np.clip(t / attack, 0, 1)
        e = e * np.sin(0.5 * np.pi * a) ** curve
    return e


def win_env(n, attack_frac=0.3, power=2.0):
    """Asymmetric smooth bump over n samples (rises to attack_frac, then falls)."""
    x = np.linspace(0, 1, n)
    up = np.sin(0.5 * np.pi * np.clip(x / attack_frac, 0, 1))
    down = np.cos(0.5 * np.pi * np.clip((x - attack_frac) / (1 - attack_frac), 0, 1))
    return (up * down) ** power


def modal(t, partials, rng, drop=0.0, drop_tau=0.05, detune_hz=0.0, onset=0.0, sr=SR):
    """Modal synthesis: partials = [(freq, amp, tau)], each a decaying sine.

    drop: fractional pitch fall at the strike that relaxes with drop_tau (metal
    under stress). detune_hz: each partial gets a twin this far off (beating).
    """
    out = np.zeros_like(t)
    tt = np.maximum(t - onset, 0)
    live = t >= onset
    bend = 1.0 + drop * np.exp(-tt / drop_tau)
    for f, a, tau in partials:
        ph = rng.uniform(0, 2 * np.pi)
        fcurve = f * bend
        s = osc(fcurve, sr, ph) * a * np.exp(-tt / tau)
        if detune_hz:
            d = detune_hz * rng.uniform(0.5, 1.5) * rng.choice([-1, 1])
            s = 0.6 * s + 0.4 * osc(fcurve + d, sr, ph + 1.3) * a * np.exp(-tt / (tau * 0.9))
        out += s * live
    return out


def sos_filter(x, kind, freq, sr=SR, order=2):
    sos = signal.butter(order, freq, btype=kind, fs=sr, output="sos")
    return signal.sosfilt(sos, x)


def lp(x, f, sr=SR, order=2):
    return sos_filter(x, "lowpass", min(f, sr * 0.45), sr, order)


def hp(x, f, sr=SR, order=2):
    return sos_filter(x, "highpass", f, sr, order)


def bp(x, lo, hi, sr=SR, order=2):
    return sos_filter(x, "bandpass", [lo, min(hi, sr * 0.45)], sr, order)


def shaped_noise(n, rng, mask_fn, sr=SR, nperseg=512):
    """White noise shaped in the STFT domain by mask_fn(f[:, None], t[None, :])."""
    x = rng.standard_normal(n + nperseg)
    f, tt, z = signal.stft(x, fs=sr, nperseg=nperseg, noverlap=nperseg * 3 // 4)
    tt = tt - (nperseg / 2) / sr
    m = mask_fn(np.maximum(f[:, None], 1.0), tt[None, :])
    _, y = signal.istft(z * m, fs=sr, nperseg=nperseg, noverlap=nperseg * 3 // 4)
    return y[nperseg // 2: nperseg // 2 + n]


def band_mask(f, fc, oct_width):
    """Gaussian band in log-frequency around fc (arrays broadcast)."""
    return np.exp(-0.5 * (np.log2(f / fc) / oct_width) ** 2)


def interp_curve(t, pts):
    """Piecewise-linear curve through [(time, value), ...]."""
    xs, ys = zip(*pts)
    return np.interp(t, xs, ys)


def reverb_ir(rng, rt60, sr=SR, predelay=0.01, damp=4000.0, early=6):
    """Exponentially decaying noise IR, darker as it decays, with a few early taps."""
    n = n_of(rt60 * 1.1 + predelay, sr)
    t = np.arange(n) / sr
    noise = rng.standard_normal(n)
    bright = noise * np.exp(-t * 6.9 / (rt60 * 0.45))
    dark = lp(noise, damp * 0.35, sr) * np.exp(-t * 6.9 / rt60)
    ir = lp(bright, damp, sr) * 0.6 + dark * 1.4
    ir[: n_of(predelay, sr)] = 0
    for _ in range(early):
        k = n_of(predelay + rng.uniform(0.002, 0.04), sr)
        if k < n:
            ir[k] += rng.uniform(0.3, 0.8) * rng.choice([-1, 1]) * 4
    return ir / np.sqrt(np.sum(ir ** 2))


def convolve(x, ir, n=None):
    y = signal.fftconvolve(x, ir)
    return y[: (len(x) if n is None else n)]


def circular_convolve(x, ir):
    """Convolution that wraps the tail onto the start: for loops."""
    n = len(x)
    h = np.zeros(n)
    m = min(len(ir), n)
    h[:m] = ir[:m]
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(h), n)


def place(buf, ev, at, gain=1.0, circular=False):
    """Mix ev into buf at sample index `at` (wrapping round the end when circular)."""
    n = len(buf)
    at = int(at)
    if circular:
        idx = (at + np.arange(len(ev))) % n
        np.add.at(buf, idx, ev * gain)
    else:
        end = min(n, at + len(ev))
        if end > at:
            buf[at:end] += ev[: end - at] * gain
    return buf


def fit(x, n):
    if len(x) >= n:
        return x[:n].copy()
    return np.concatenate([x, np.zeros(n - len(x))])


def fades(x, sr=SR, ms_in=5.0, ms_out=5.0):
    y = x.copy()
    a = max(1, int(sr * ms_in / 1000))
    b = max(1, int(sr * ms_out / 1000))
    y[:a] *= np.sin(0.5 * np.pi * np.arange(a) / a) ** 2
    y[-b:] *= np.cos(0.5 * np.pi * np.arange(b) / b) ** 2
    return y


def softclip(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


def norm_peak(x, db=-1.0):
    p = np.max(np.abs(x))
    return x if p == 0 else x * (10 ** (db / 20) / p)


def periodic_mod(t, period, rng, comps=((1, 1.0),)):
    """Smooth modulator that repeats exactly every `period` seconds.

    comps: [(cycles_per_period, weight)]. Returns values in about 0..1.
    """
    y = np.zeros_like(t)
    for cyc, w in comps:
        y += w * np.sin(2 * np.pi * cyc * t / period + rng.uniform(0, 2 * np.pi))
    y -= y.min()
    return y / max(y.max(), 1e-9)


def loop_xfade(x, n, xf):
    """Take a buffer of n + xf samples and fold its end onto its start (equal power)."""
    assert len(x) >= n + xf
    y = x[:n].copy()
    k = np.arange(xf) / xf
    y[:xf] = x[:xf] * np.sin(0.5 * np.pi * k) + x[n:n + xf] * np.cos(0.5 * np.pi * k)
    return y


# --- fluidsynth ------------------------------------------------------------

def _vlq(v):
    out = [v & 0x7F]
    v >>= 7
    while v:
        out.append((v & 0x7F) | 0x80)
        v >>= 7
    return bytes(reversed(out))


def _midi(notes):
    """notes: [(start_s, dur_s, program, key, vel[, chan])] -> SMF type 0 bytes.

    480 ticks per beat at 120 bpm: 960 ticks a second.
    """
    ev = []
    progs = {}
    for nt in notes:
        st, du, prog, key, vel = nt[:5]
        ch = nt[5] if len(nt) > 5 else 0
        progs.setdefault(ch, prog)
        ev.append((int(st * 960), 1, bytes([0x90 | ch, key, vel])))
        ev.append((int((st + du) * 960), 0, bytes([0x80 | ch, key, 0])))
    head = []
    for ch, prog in progs.items():
        head.append((0, -1, bytes([0xC0 | ch, prog])))
        head.append((0, -1, bytes([0xB0 | ch, 91, 0])))  # no reverb send
        head.append((0, -1, bytes([0xB0 | ch, 93, 0])))  # no chorus send
    ev = sorted(head + ev, key=lambda e: (e[0], e[1]))
    trk = bytearray(b"\x00\xFF\x51\x03\x07\xA1\x20")
    last = 0
    for tick, _, data in ev:
        trk += _vlq(tick - last) + data
        last = tick
    trk += b"\x00\xFF\x2F\x00"
    return b"MThd" + struct.pack(">IHHH", 6, 0, 1, 480) + b"MTrk" + struct.pack(">I", len(trk)) + bytes(trk)


def render_notes(notes, dur, font=SF_MUSESCORE, gain=0.5):
    """Render notes with fluidsynth (reverb and chorus off), mono, SR, length dur."""
    with tempfile.TemporaryDirectory() as d:
        mid = os.path.join(d, "n.mid")
        wav = os.path.join(d, "n.wav")
        with open(mid, "wb") as fh:
            fh.write(_midi(notes))
        subprocess.run(["fluidsynth", "-ni", "-q", "-R", "0", "-C", "0", "-g", str(gain),
                        "-r", str(SR), "-T", "wav", "-O", "float", "-F", wav, font, mid],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        x, sr = sf.read(wav, dtype="float64")
    assert sr == SR
    if x.ndim == 2:
        x = x.mean(axis=1)
    return fit(x, n_of(dur))

#!/usr/bin/env python3
"""The dungeon halls' own effects: game/halls/sfx/<name>.ogg, in the halls' pack (docs/DUNGEONS.md, "Sound").

    python3 tools/audio/hall_sfx.py

Six short sounds the duel's own effects do not have; everything else a hall plays is from game/audio/sfx/. Same form as
those (tools/audio/CONTRACT.md: mono Vorbis, 44.1 kHz, no import needed), made from numpy alone and ffmpeg. The noise is
seeded by the name, so a re-run gives the same samples.
"""
import subprocess
import zlib
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent.parent / "game" / "halls" / "sfx"


def ring(x, f, q):
    """A two-pole resonator at `f` Hz."""
    r = np.exp(-np.pi * f / q / SR)
    a, b = 2 * r * np.cos(2 * np.pi * f / SR), -r * r
    y = np.zeros(len(x) + 2)
    for i, v in enumerate(x):
        y[i + 2] = v + a * y[i + 1] + b * y[i]
    y = y[2:]
    return y / (np.max(np.abs(y)) + 1e-9)


def band(x, lo, hi):
    s = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    s *= 1 / (1 + (lo / np.maximum(f, 1)) ** 6) / (1 + (f / hi) ** 6)
    return np.fft.irfft(s, len(x))


def span(sec):
    return np.arange(int(sec * SR)) / SR


def log_creak(rng):
    """Wood under a foot: the grain catches and slips, slower as it gives."""
    t = span(0.55)
    x = np.zeros(len(t))
    at = 0.01
    while at < 0.48:
        x[int(at * SR)] = rng.uniform(0.5, 1.0) * np.sin(np.pi * at / 0.5)
        at += (1 / 95 + at * 0.028) * rng.uniform(0.8, 1.25)
    return ring(x, 310, 9) + 0.6 * ring(x, 690, 12) + 0.3 * ring(x, 1480, 14)


def paper_tear(rng):
    t = span(0.34)
    grain = np.repeat(rng.random(len(t) // 180 + 1) ** 3, 180)[:len(t)]
    n = band(rng.standard_normal(len(t)), 1800, 9500)
    return n * (0.25 + grain) * np.minimum(t / 0.015, 1) * np.exp(-t * 7)


def seal_break(rng):
    """Wax and jade: a crack, then a small high chord that dies away."""
    t = span(0.95)
    x = band(rng.standard_normal(len(t)), 700, 6000) * np.exp(-t * 70) * 0.9
    for f, a, d in [(1174, 0.5, 5), (1764, 0.34, 6), (2637, 0.24, 8), (3730, 0.12, 11)]:
        x += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t * d) * np.minimum(t / 0.004, 1)
    return x


def splash(rng):
    t = span(0.9)
    n = rng.standard_normal(len(t))
    x = band(n, 90, 700) * np.exp(-t * 11) * 2.2 + band(n, 900, 5200) * np.exp(-t * 5.5) * np.minimum(t / 0.05, 1)
    for _ in range(9):
        a = rng.uniform(0.12, 0.6)
        k = t > a
        s = t[k] - a
        x[k] += 0.25 * np.sin(2 * np.pi * (rng.uniform(420, 900) * s + 900 * s * s)) * np.exp(-s * 34)
    return x


def taiko(rng):
    """A war drum: the skin's slap, then a deep body whose pitch falls as it rings, and the shell's low hum under it."""
    t = span(0.9)
    f = 80 + 70 * np.exp(-t * 26)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 6.5)
    over = 0.32 * np.sin(2 * np.pi * np.cumsum(f * 1.59) / SR + 0.6) * np.exp(-t * 13)
    over += 0.16 * np.sin(2 * np.pi * np.cumsum(f * 2.14) / SR + 1.9) * np.exp(-t * 19)
    slap = band(rng.standard_normal(len(t)), 500, 4200) * np.exp(-t * 85) * 0.55
    thud = band(rng.standard_normal(len(t)), 60, 260) * np.exp(-t * 30) * 0.5
    x = (body + over + slap + thud) * np.minimum(t / 0.0015, 1)
    return np.tanh(x * 1.6)


def drum_rim(rng):
    """The stick on the drum's wooden rim: a dry knock, for a beat that was not met."""
    t = span(0.22)
    x = band(rng.standard_normal(len(t)), 900, 7000) * np.exp(-t * 160) * 0.8
    for f, a, d in [(820, 0.8, 55), (1330, 0.5, 70), (2260, 0.25, 90)]:
        x += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t * d)
    return x * np.minimum(t / 0.001, 1)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for make, peak in ((log_creak, 0.55), (paper_tear, 0.5), (seal_break, 0.5), (splash, 0.6), (taiko, 0.8), (drum_rim, 0.5)):
        name = make.__name__
        x = make(np.random.default_rng(zlib.crc32(name.encode())))
        x = x / np.max(np.abs(x)) * peak
        x[-600:] *= np.linspace(1, 0, 600)
        out = OUT / (name + ".ogg")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "pipe:0", "-map_metadata", "-1", "-fflags", "+bitexact",
                        "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "1", str(out)], input=x.astype("<f4").tobytes(), check=True)
        print("  %-15s %.2f s %5.1f KB" % (out.name, len(x) / SR, out.stat().st_size / 1024))


if __name__ == "__main__":
    main()

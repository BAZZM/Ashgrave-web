#!/usr/bin/env python3
"""The voices of who lives at the top of the climbs: game/land/voice/high_<id>.ogg, in the land's pack (desktop tier).

    python3 tools/audio/high_sfx.py

Nine short sounds, one a creature (scripts/overworld_high.gd `_voice`): a hen, an owl, a gargoyle, a weathercock, a
heron, a kettle, a cow, a goat and a snail. Same form as the other effects (tools/audio/CONTRACT.md: mono Vorbis,
44.1 kHz, no import needed), made from numpy alone and ffmpeg. The noise is seeded by the name, so a re-run gives the
same samples. Nobody can listen on the machine that made them: each is checked by its numbers (peak, length, DC), and
they are unheard until someone plays the game.
"""
import subprocess
import zlib
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent.parent / "game" / "land" / "voice"


def span(sec):
    return np.arange(int(sec * SR)) / SR


def band(x, lo, hi, steep=6):
    s = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    s *= 1 / (1 + (lo / np.maximum(f, 1)) ** steep) / (1 + (f / hi) ** steep)
    return np.fft.irfft(s, len(x))


def peaks(x, formants):
    """A throat: the spectrum lifted round each (Hz, width in Hz, gain)."""
    s = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = np.full(len(f), 0.12)
    for fc, w, k in formants:
        g += k * np.exp(-0.5 * ((f - fc) / w) ** 2)
    return np.fft.irfft(s * g, len(x))


def buzz(freq, rich=12):
    """A reedy tone whose pitch follows `freq` (Hz a sample): harmonics falling off."""
    ph = 2 * np.pi * np.cumsum(freq) / SR
    x = np.zeros(len(freq))
    for h in range(1, rich + 1):
        x += np.sin(h * ph) / h ** 1.1 * (np.max(freq) * h < SR * 0.45)
    return x


def swell(t, up, down, hold=None):
    """Rises in `up` seconds, and falls away over the last `down`."""
    end = t[-1] if hold is None else hold
    return np.clip(t / up, 0, 1) * np.clip((end - t) / down, 0, 1)


def put(buf, x, at):
    i = int(at * SR)
    n = min(len(x), len(buf) - i)
    buf[i:i + n] += x[:n]


def hen(rng):
    """Buk, buk, buk-b'GAWK."""
    out = np.zeros(int(1.05 * SR))
    for at, dur, f0, f1, gain in [(0.0, 0.07, 520, 610, 0.6), (0.17, 0.07, 540, 640, 0.7), (0.33, 0.06, 560, 660, 0.7), (0.46, 0.05, 600, 700, 0.8), (0.55, 0.36, 720, 980, 1.0)]:
        t = span(dur)
        f = f0 + (f1 - f0) * np.sin(np.pi * t / dur) ** (0.6 if dur > 0.2 else 1.0)
        if dur > 0.2:
            f = np.where(t > dur * 0.55, f * (1 - 0.35 * (t - dur * 0.55) / (dur * 0.45)), f)
        v = peaks(buzz(f * rng.uniform(0.98, 1.02)), [(1100, 260, 1.0), (2600, 500, 0.7)])
        put(out, gain * v / np.max(np.abs(v)) * swell(t, 0.008, dur * 0.5), at)
    return out


def owl(rng):
    """Hoo. Hoo-hooo."""
    out = np.zeros(int(1.5 * SR))
    for at, dur, f0 in [(0.0, 0.26, 372), (0.5, 0.2, 360), (0.76, 0.62, 344)]:
        t = span(dur)
        f = f0 * (1 + 0.03 * np.sin(np.pi * t / dur)) * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * t))
        ph = 2 * np.pi * np.cumsum(f) / SR
        v = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.05 * np.sin(3 * ph)
        v += 0.12 * band(rng.standard_normal(len(t)), 300, 900)
        put(out, v * swell(t, 0.05, dur * 0.55) ** 1.3, at)
    return out


def gargoyle(rng):
    """Stone clearing its throat: a low grumble with grit in it."""
    t = span(1.0)
    f = 78 + 14 * np.sin(np.pi * t / 1.0) - 10 * t
    v = peaks(buzz(f, 30), [(240, 90, 1.0), (620, 160, 0.5)])
    rattle = 0.55 + 0.45 * np.sign(np.sin(2 * np.pi * np.cumsum(23 + 6 * np.sin(7 * t)) / SR))
    grit = band(rng.standard_normal(len(t)), 500, 2600) * np.repeat(rng.random(len(t) // 400 + 1) ** 4, 400)[:len(t)]
    return (v / np.max(np.abs(v)) * rattle + 0.5 * grit) * swell(t, 0.09, 0.4)


def weathercock(rng):
    """Rust turning: a squeal that catches twice, and the vane ringing after."""
    t = span(1.1)
    f = 980 + 520 * np.clip(t / 0.5, 0, 1) ** 2 + 60 * np.sin(2 * np.pi * 9 * t)
    catch = (np.sin(2 * np.pi * np.cumsum(46 - 22 * t) / SR) > -0.2).astype(float)
    sq = peaks(buzz(f, 6), [(1500, 500, 1.0), (3300, 700, 0.8)])
    sq = sq / np.max(np.abs(sq)) * catch * swell(t, 0.03, 0.2, 0.62) * (t < 0.62)
    ring = sum(np.sin(2 * np.pi * p * t + rng.uniform(0, 6)) * np.exp(-(t - 0.6).clip(0) * d) * (t > 0.6) for p, d in [(1240, 7), (2010, 10), (3170, 14)])
    return sq + 0.35 * ring


def heron(rng):
    """Fraaank: one harsh croak."""
    t = span(0.62)
    f = 230 - 50 * t / 0.62
    rasp = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(44 - 10 * t) / SR) ** 2
    v = peaks(buzz(f, 26) + 0.5 * band(rng.standard_normal(len(t)), 700, 4000), [(900, 300, 0.9), (1900, 500, 1.0), (3200, 600, 0.5)])
    return v / np.max(np.abs(v)) * rasp * swell(t, 0.03, 0.22)


def kettle(rng):
    """Coming to the boil: breath, then the whistle climbing and wobbling."""
    t = span(1.4)
    f = 1650 + 900 * np.clip((t - 0.15) / 0.7, 0, 1) ** 0.7 + 22 * np.sin(2 * np.pi * 13 * t) * np.clip(t - 0.5, 0, 1)
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = (np.sin(ph) + 0.25 * np.sin(2 * ph)) * np.clip((t - 0.12) / 0.35, 0, 1) ** 2
    breath = band(rng.standard_normal(len(t)), 1500, 7000) * (0.5 * np.exp(-t * 2.5) + 0.12)
    return (tone + breath) * swell(t, 0.04, 0.3)


def cow(rng):
    """Mooo."""
    t = span(1.35)
    f = 104 + 46 * np.clip(t / 0.4, 0, 1) - 30 * np.clip((t - 0.8) / 0.55, 0, 1) + 1.5 * np.sin(2 * np.pi * 6 * t)
    mouth = np.clip(t / 0.3, 0, 1)  # mm to oo: the mouth opens
    shut = peaks(buzz(f, 34), [(260, 70, 1.0)])
    wide = peaks(buzz(f, 34), [(330, 90, 1.0), (760, 150, 0.8), (2300, 400, 0.15)])
    v = shut / np.max(np.abs(shut)) * (1 - mouth) + wide / np.max(np.abs(wide)) * mouth
    return v * swell(t, 0.12, 0.45) + 0.02 * band(rng.standard_normal(len(t)), 200, 1500) * swell(t, 0.1, 0.5)


def goat(rng):
    """Me-e-e-eh, and worried about it."""
    t = span(0.72)
    f = 410 + 40 * np.sin(np.pi * t / 0.72) - 60 * np.clip((t - 0.5) / 0.22, 0, 1)
    shake = 1 - 0.5 * (0.5 + 0.5 * np.sin(2 * np.pi * 17 * t)) * np.clip(t / 0.1, 0, 1)
    v = peaks(buzz(f * (1 + 0.02 * np.sin(2 * np.pi * 17 * t)), 16), [(820, 200, 0.8), (1750, 300, 1.0), (2900, 450, 0.6)])
    return v / np.max(np.abs(v)) * shake * swell(t, 0.03, 0.2)


def snail(rng):
    """A racing start, at his pace: a small wet slide and one bubble."""
    t = span(0.9)
    slide = band(rng.standard_normal(len(t)), 250, 1400) * np.repeat(rng.random(len(t) // 260 + 1) ** 2, 260)[:len(t)]
    slide *= np.sin(np.pi * np.clip(t / 0.6, 0, 1)) ** 2 * 0.6
    out = slide
    for at, f0 in [(0.62, 420), (0.74, 610)]:
        b = span(0.09)
        put(out, np.sin(2 * np.pi * np.cumsum(f0 * (1 + 2.2 * b / 0.09)) / SR) * np.sin(np.pi * b / 0.09) ** 2 * 0.9, at)
    return out


VOICES = {"brenda": hen, "hoots": owl, "gary": gargoyle, "cock": weathercock, "geoff": heron, "whistle": kettle,
          "daisy": cow, "billy": goat, "reg": snail}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    total = 0
    for name, make in VOICES.items():
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        x = np.asarray(make(rng), dtype=np.float64)
        x -= np.mean(x)
        fade = int(0.006 * SR)
        x[:fade] *= np.linspace(0, 1, fade)
        x[-fade:] *= np.linspace(1, 0, fade)
        x *= 10 ** (-3 / 20) / np.max(np.abs(x))
        path = OUT / ("high_%s.ogg" % name)
        pcm = (x * 32767).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "0", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(path)],
                       input=pcm, check=True)
        rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)))
        total += path.stat().st_size
        print("%-8s %.2f s  peak -3.0 dB  rms %.1f dB  %d bytes" % (name, len(x) / SR, rms, path.stat().st_size))
        assert np.isfinite(x).all() and 0.3 < len(x) / SR < 1.6 and -30 < rms < -6, name
    print("total %d bytes" % total)


if __name__ == "__main__":
    main()

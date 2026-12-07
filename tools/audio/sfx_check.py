#!/usr/bin/env python3
"""Check lane B's output by analysis (nobody can listen here).

    python3 tools/audio/sfx_check.py [--png /tmp/laneB_spectra.png]

Decodes every game/audio/sfx/*.ogg and audio/amb/*.{ogg,m4a} and prints
length, peak, clipping, DC, spectral centroid and low/mid/high balance; for
beds also integrated loudness and a loop-seam test (the jump and the level
step across end->start, ranked against every other point of the file).
Exit 1 on a failure. With --png, draws a contact sheet of spectrograms
(needs matplotlib; only this checker uses it).
"""
import json
import os
import sys

import numpy as np
import pyloudnorm
from scipy import signal

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sfx import AMB_DIR, FX_DIR, SFX_BUDGET, decode  # noqa: E402


def probe_rate(path):
    import subprocess
    r = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries",
                        "stream=sample_rate,channels,codec_name", "-of", "json", path],
                       capture_output=True, check=True)
    s = json.loads(r.stdout)["streams"][0]
    return int(s["sample_rate"]), int(s["channels"]), s["codec_name"]


def spectral(x, sr):
    f, p = signal.welch(x, sr, nperseg=2048)
    tot = p.sum() + 1e-20
    cen = (f * p).sum() / tot
    lo = p[f < 250].sum() / tot
    hi = p[f >= 2000].sum() / tot
    return cen, lo, 1 - lo - hi, hi


def seam(x, sr):
    """Rank the end->start join against all other joins in the file (0..1; 1 = worst in file)."""
    d = np.abs(np.diff(x))
    jump = abs(x[0] - x[-1])
    jump_rank = np.mean(d < jump)
    w = int(0.05 * sr)
    k = len(x) // w
    r = np.sqrt(np.mean(x[: k * w].reshape(k, w) ** 2, axis=1)) + 1e-9
    steps = np.abs(np.diff(20 * np.log10(r)))
    last = np.sqrt(np.mean(x[-w:] ** 2)) + 1e-9
    first = np.sqrt(np.mean(x[:w] ** 2)) + 1e-9
    step = abs(20 * np.log10(first / last))
    step_rank = np.mean(steps < step)
    return jump, jump_rank, step, step_rank


def main(argv):
    png = argv[argv.index("--png") + 1] if "--png" in argv else None
    bad = []
    sheet = []
    print(f"{'effect':20s} {'len s':>6s} {'KB':>5s} {'peak':>6s} {'rms':>6s} {'clip':>4s} {'DC':>8s} {'centroid':>8s}  lo/mid/hi %")
    total = 0
    for fn in sorted(os.listdir(FX_DIR)):
        path = os.path.join(FX_DIR, fn)
        total += os.path.getsize(path)
        sr, ch, codec = probe_rate(path)
        x = decode(path)
        if (sr, ch, codec) != (44100, 1, "vorbis"):
            bad.append(f"{fn}: {sr} Hz {ch} ch {codec}")
        pk = 20 * np.log10(np.max(np.abs(x)))
        act = x[np.abs(x) > 10 ** (-40 / 20) * np.max(np.abs(x))]
        rms = 20 * np.log10(np.sqrt(np.mean(act ** 2)))
        clip = int(np.sum(np.abs(x) >= 0.999))
        dc = np.mean(x)
        cen, lo, mid, hi = spectral(x, sr)
        head = np.max(np.abs(x[:int(0.005 * sr)])) / np.max(np.abs(x))
        tail = np.max(np.abs(x[-int(0.002 * sr):])) / np.max(np.abs(x))
        print(f"{fn:20s} {len(x) / sr:6.2f} {os.path.getsize(path) / 1024:5.1f} {pk:6.1f} {rms:6.1f} {clip:4d} {dc:8.5f} {cen:8.0f}  "
              f"{lo * 100:3.0f}/{mid * 100:3.0f}/{hi * 100:3.0f}")
        if pk > -0.99 or clip or abs(dc) > 0.005 or tail > 0.05:
            bad.append(f"{fn}: peak {pk:.2f} clip {clip} dc {dc:.4f} tail {tail:.3f}")
        sheet.append((fn[:-4], x, sr))
    print(f"sfx total {total / 1024:.1f} KB (budget {SFX_BUDGET / 1024:.0f} KB)")
    if total > SFX_BUDGET:
        bad.append("sfx over budget")

    man = json.load(open(os.path.join(AMB_DIR, "manifest.json")))
    print(f"\n{'bed':9s} {'fmt':3s} {'len s':>6s} {'KB':>6s} {'LUFS':>6s} {'peak':>6s} {'DC':>8s} {'centroid':>8s} lo/mid/hi %   seam: jump (rank) step dB (rank)")
    for name in sorted(man):
        for ext in ("ogg", "m4a"):
            path = os.path.join(AMB_DIR, f"{name}.{ext}")
            sr, ch, codec = probe_rate(path)
            x = decode(path)
            meter = pyloudnorm.Meter(sr)
            lufs = meter.integrated_loudness(np.tile(x, 2))
            pk = 20 * np.log10(np.max(np.abs(x)))
            cen, lo, mid, hi = spectral(x, sr)
            j, jr, s, sr_ = seam(x, sr)
            secs = len(x) / sr
            print(f"{name:9s} {ext:3s} {secs:6.2f} {os.path.getsize(path) / 1024:6.1f} {lufs:6.1f} {pk:6.1f} {np.mean(x):8.5f} {cen:8.0f} "
                  f"{lo * 100:3.0f}/{mid * 100:3.0f}/{hi * 100:3.0f}   {j:.4f} ({jr:.2f})  {s:4.2f} ({sr_:.2f})")
            if ch != 1 or sr != 22050:
                bad.append(f"{name}.{ext}: {sr} Hz {ch} ch")
            if not 20 <= secs <= 40 or abs(secs - man[name]["seconds"]) > 0.05:
                bad.append(f"{name}.{ext}: length {secs:.3f} vs manifest {man[name]['seconds']}")
            if abs(lufs + 26) > 1.0 or pk > -1.0:
                bad.append(f"{name}.{ext}: {lufs:.1f} LUFS, peak {pk:.1f}")
            if ext == "ogg" and (jr > 0.995 or sr_ > 0.995):
                bad.append(f"{name}: loop seam stands out (jump rank {jr:.3f}, step rank {sr_:.3f})")
            if ext == "ogg":
                sheet.append(("amb " + name, x, sr))
    if png:
        draw(sheet, png)
    if bad:
        print("\nFAILED:\n  " + "\n  ".join(bad))
        return 1
    print("\nall checks passed")
    return 0


def draw(sheet, png):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fx = [s for s in sheet if not s[0].startswith("amb ")]
    amb = [s for s in sheet if s[0].startswith("amb ")]
    cols = 7
    rows_fx = -(-len(fx) // cols)
    rows_amb = -(-len(amb) // 2)
    fig = plt.figure(figsize=(cols * 2.6, rows_fx * 1.9 + rows_amb * 2.3))
    gs = fig.add_gridspec(rows_fx + rows_amb, cols, hspace=0.6, wspace=0.25)
    for i, (name, x, sr) in enumerate(fx):
        ax = fig.add_subplot(gs[i // cols, i % cols])
        f, t, s = signal.spectrogram(x, sr, nperseg=256, noverlap=224)
        ax.pcolormesh(t, f / 1000, 10 * np.log10(s + 1e-12), vmin=-120, vmax=-30, shading="auto", cmap="magma")
        env = np.abs(x)
        ax2 = ax.twinx()
        ax2.plot(np.arange(len(x)) / sr, x, color="cyan", lw=0.3, alpha=0.5)
        ax2.set_ylim(-1, 1)
        ax2.set_yticks([])
        ax.set_title(name, fontsize=8)
        ax.set_ylim(0, 16)
        ax.tick_params(labelsize=6)
    half = cols // 2
    for i, (name, x, sr) in enumerate(amb):
        r = rows_fx + i // 2
        c0 = 0 if i % 2 == 0 else half + 1
        ax = fig.add_subplot(gs[r, c0:c0 + half + (0 if i % 2 == 0 else 0)])
        # show it rolled by half, so the loop seam sits in the middle (dashed line)
        y = np.roll(x, len(x) // 2)
        f, t, s = signal.spectrogram(y, sr, nperseg=1024, noverlap=512)
        ax.pcolormesh(t, f / 1000, 10 * np.log10(s + 1e-12), vmin=-130, vmax=-50, shading="auto", cmap="magma")
        ax.axvline(len(x) // 2 / sr, color="white", ls="--", lw=0.8)
        ax.set_title(name + " (rolled: seam at dashed line)", fontsize=8)
        ax.tick_params(labelsize=6)
    fig.savefig(png, dpi=90)
    print(f"spectrograms: {png}")


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

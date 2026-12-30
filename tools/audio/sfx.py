#!/usr/bin/env python3
"""Lane B: every sound effect and ambience bed in tools/audio/CONTRACT.md.

    python3 tools/audio/sfx.py            # all effects and beds
    python3 tools/audio/sfx.py fx         # effects only
    python3 tools/audio/sfx.py beds       # beds only
    python3 tools/audio/sfx.py fx clang   # just the effects named

Writes game/audio/sfx/<name>[_N].ogg (mono 44.1 kHz Vorbis, peak -1 dBFS,
5 ms fades, no DC) and audio/amb/<name>.ogg + .m4a (mono 22.05 kHz loops at
about -26 LUFS) with audio/amb/manifest.json.

All of it is synthesised in numpy/scipy (recipes in sfx_fx.py, sfx_beds.py)
or rendered from the MIT MuseScore_General / FluidR3 soundfonts with
fluidsynth (taiko, timpani and tubular bell bodies). No recordings. Seeds
come from each file's name, so a re-run gives the same samples; ffmpeg runs
bit-exact so the encoded files repeat too.

Check the result with tools/audio/sfx_check.py.
"""
import io
import json
import os
import subprocess
import sys
import zlib

import numpy as np
import pyloudnorm
import soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import sfx_beds as beds  # noqa: E402
import sfx_fx as fx  # noqa: E402
from sfx_dsp import SR, fades, hp, norm_peak  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
FX_DIR = os.path.join(ROOT, "game", "audio", "sfx")
AMB_DIR = os.path.join(ROOT, "audio", "amb")

FX_VORBIS_Q = "0"     # whole sfx folder must stay under 300 KB
AMB_VORBIS_Q = "1"
AMB_AAC_RATE = "32k"  # was 48k until 29 Dec 2026: mono 22 kHz, and the 19 beds share the 7 MB a format's streamed files may weigh
FX_PEAK_DB = -1.0
AMB_LUFS = -26.0
SFX_BUDGET = 300 * 1024

# name: (recipe, variants, extra keyword arguments)
EFFECTS = {
    "whoosh": (fx.whoosh, 3, {}),
    "clang": (fx.clang, 3, {}),
    "hit": (fx.hit, 3, {}),
    "block": (fx.block, 3, {}),
    "hurt": (fx.hurt, 2, {}),
    "break": (fx.posture_break, 1, {}),
    "finish": (fx.finish, 1, {}),
    "tell": (fx.tell, 1, {}),
    "step_dirt": (fx.step, 3, {"surface": "dirt"}),
    "step_grass": (fx.step, 3, {"surface": "grass"}),
    "step_stone": (fx.step, 3, {"surface": "stone"}),
    "step_wood": (fx.step, 3, {"surface": "wood"}),
    "jump": (fx.jump, 1, {}),
    "land": (fx.land, 1, {}),
    "land_heavy": (fx.land, 1, {"heavy": True, "dur": 0.6}),
    "dash": (fx.dash, 1, {}),
    "ui_click": (fx.ui_click, 1, {}),
    "ui_open": (fx.ui_open, 1, {}),
    "ui_close": (fx.ui_close, 1, {}),
    "coin": (fx.coin, 1, {}),
    "pickup": (fx.pickup, 1, {}),
    "craft": (fx.craft, 1, {}),
    "quest": (fx.quest, 1, {}),
    "level_up": (fx.level_up, 1, {}),
    "door": (fx.door, 1, {}),
    "spell_fire": (fx.spell_fire, 1, {}),
    "spell_frost": (fx.spell_frost, 1, {}),
    "spell_ward": (fx.spell_ward, 1, {}),
    "spell_hush": (fx.spell_hush, 1, {}),
    "bell": (fx.bell, 1, {}),
    "leap": (fx.leap, 1, {}),
    "slam": (fx.slam, 1, {}),
    "bow_draw": (fx.bow_draw, 1, {}),
    "bow_loose": (fx.bow_loose, 1, {}),
}


def seed_of(name):
    return zlib.crc32(name.encode()) & 0x7FFFFFFF


def file_name(name, v):
    return name if v == 0 else f"{name}_{v + 1}"


def wav_bytes(x, sr):
    b = io.BytesIO()
    sf.write(b, x.astype(np.float32), sr, format="WAV", subtype="FLOAT")
    return b.getvalue()


def ffmpeg(x, sr, out, codec_args):
    cmd = ["ffmpeg", "-v", "error", "-y", "-f", "wav", "-i", "pipe:0", "-ac", "1", "-ar", str(sr),
           *codec_args, "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", out]
    subprocess.run(cmd, input=wav_bytes(x, sr), check=True)


def decode(path):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "pipe:1"],
                       check=True, capture_output=True)
    return np.frombuffer(r.stdout, np.float32).astype(np.float64)


def make_effect(name, v):
    recipe, _, kw = EFFECTS[name]
    rng = np.random.default_rng(seed_of(file_name(name, v)))
    x = recipe(rng, v, **kw)
    x = hp(x, 25, order=2)   # no DC, no sub-audible rumble
    # 5 ms fade in; the fade out is at least 5 ms and up to 12 % of the sound,
    # so whatever still rings at the cut dies away instead of stopping
    x = fades(x, ms_out=max(5.0, 120.0 * len(x) / SR))
    # zero mean without touching the ends: take it out under a smooth window
    w = np.hanning(len(x))
    x = x - w * (np.mean(x) / np.mean(w))
    return norm_peak(x, FX_PEAK_DB - 0.3)


def build_effects(only=None):
    os.makedirs(FX_DIR, exist_ok=True)
    total = 0
    for name, (_, variants, _) in EFFECTS.items():
        if only and name not in only:
            continue
        for v in range(variants):
            fname = file_name(name, v)
            x = make_effect(name, v)
            out = os.path.join(FX_DIR, fname + ".ogg")
            ffmpeg(x, SR, out, ["-c:a", "libvorbis", "-q:a", FX_VORBIS_Q])
            # Vorbis can overshoot a little; pull it back under -1 dBFS if so
            for _ in range(3):
                pk = 20 * np.log10(np.max(np.abs(decode(out))))
                if pk <= FX_PEAK_DB:
                    break
                x = x * 10 ** ((FX_PEAK_DB - 0.05 - pk) / 20)
                ffmpeg(x, SR, out, ["-c:a", "libvorbis", "-q:a", FX_VORBIS_Q])
            size = os.path.getsize(out)
            total += size
            print(f"  {fname + '.ogg':22s} {len(x) / SR:5.2f} s {size / 1024:6.1f} KB")
    all_size = sum(os.path.getsize(os.path.join(FX_DIR, f)) for f in os.listdir(FX_DIR))
    print(f"sfx total {all_size / 1024:.1f} KB of {SFX_BUDGET / 1024:.0f} KB")
    if all_size > SFX_BUDGET:
        sys.exit("game/audio/sfx/ is over budget")


def build_beds(only=None):
    os.makedirs(AMB_DIR, exist_ok=True)
    meter = pyloudnorm.Meter(beds.SRB)
    man_path = os.path.join(AMB_DIR, "manifest.json")
    manifest = json.load(open(man_path)) if os.path.exists(man_path) else {}
    for name, (secs, recipe, what) in beds.BEDS.items():
        if only and name not in only:
            continue
        rng = np.random.default_rng(seed_of("amb_" + name))
        # a whole number of 1024-sample AAC frames, so the .m4a needs no end padding
        secs = round(secs * beds.SRB / 1024) * 1024 / beds.SRB
        x = recipe(rng, secs)
        x = x - np.mean(x)   # a mean shift keeps the loop seamless; a filter would not
        ogg = os.path.join(AMB_DIR, name + ".ogg")
        m4a = os.path.join(AMB_DIR, name + ".m4a")
        for out, args in ((ogg, ["-c:a", "libvorbis", "-q:a", AMB_VORBIS_Q]),
                          (m4a, ["-c:a", "aac", "-b:a", AMB_AAC_RATE, "-movflags", "+faststart"])):
            # loudness is measured on the loop played twice, so the gate sees it as the game does;
            # then once more on the decoded file, since the codec moves it a little
            y = x * 10 ** ((AMB_LUFS - meter.integrated_loudness(np.tile(x, 2))) / 20)
            for _ in range(2):
                ffmpeg(y, beds.SRB, out, args)
                got = meter.integrated_loudness(np.tile(decode(out)[: len(y)], 2))
                y = y * 10 ** ((AMB_LUFS - got) / 20)
            pk = np.max(np.abs(y))
            if pk > 10 ** (-2 / 20):
                sys.exit(f"{name}: peak {20 * np.log10(pk):.1f} dBFS at -26 LUFS; tame the loudest layer")
            ffmpeg(y, beds.SRB, out, args)
        x = y
        manifest[name] = {"seconds": round(len(x) / beds.SRB, 3), "loop": True, "what": what}
        print(f"  {name:9s} {len(x) / beds.SRB:5.1f} s  ogg {os.path.getsize(ogg) / 1024:6.1f} KB"
              f"  m4a {os.path.getsize(m4a) / 1024:6.1f} KB  peak {20 * np.log10(pk):5.1f} dBFS")
    with open(man_path, "w") as fh:
        json.dump({k: manifest[k] for k in sorted(manifest)}, fh, indent=2)
        fh.write("\n")


def main(argv):
    what = argv[0] if argv else "all"
    only = set(argv[1:]) or None
    if what in ("all", "fx"):
        print("effects:")
        build_effects(only)
    if what in ("all", "beds"):
        print("ambience beds:")
        build_beds(only)


if __name__ == "__main__":
    main(sys.argv[1:])

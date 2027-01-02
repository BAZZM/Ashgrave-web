#!/usr/bin/env python3
"""What the land sounds like from afar (game/land/play_calls.gd): bells, knockers, and somebody humming behind a wall. The birds and frogs are in
the ambience beds (music.py).

    python3 tools/audio/land_sfx.py             # all of them, into audio/fx/
    python3 tools/audio/land_sfx.py hum sozu    # these only

Streamed files in no pack, as more_sfx.py's are, and written by its `main`. Made from numpy alone. Unheard: checked by numbers only.
"""
import sys

import numpy as np

import more_sfx as more
import sfx_fx as fx
from sfx_dsp import SR, ar_env, band_mask, interp_curve, lp, modal, osc, place, shaped_noise, tax, win_env

room, unit = more.room, more.unit


def bell_far(rng, v, dur=3.6):
    """A temple's bronze bell struck with a log, half a mile off: a low hum that beats."""
    t = tax(dur)
    y = modal(t, [(86, 1.0, 1.7), (172, 0.7, 1.1), (258, 0.45, 0.7), (351, 0.25, 0.45), (472, 0.14, 0.3)], rng, detune_hz=0.9, onset=0.012)
    return room(rng, unit(lp(y, 900)) + 0.25 * unit(fx.body_thud(rng, dur, 110, 70, 0.07)), 2.2, 0.5, 1400)


def sozu(rng, v, dur=1.1):
    """The bamboo that fills with water, tips, and knocks on its stone."""
    t = tax(dur)
    y = np.zeros(len(t))
    n = int(SR * 0.45)
    pour = shaped_noise(n, rng, lambda f, tt: band_mask(f, 1900, 0.7)) * win_env(n, 0.3)
    place(y, unit(pour) * 0.12, 0)
    k = tax(0.5)
    tock = modal(k, [(560, 1, 0.05), (1130, 0.5, 0.028), (1720, 0.22, 0.016)], rng, drop=0.06)
    place(y, unit(tock), int(SR * 0.46))
    return room(rng, y, 0.7, 0.22, 3500)


def furin(rng, v, dur=1.9):
    """A glass wind bell, touched two or three times."""
    y = np.zeros(len(tax(dur)))
    for at, g in ((0.0, 0.8), (0.21 + 0.05 * v, 1.0), (0.62, 0.45)):
        t = tax(dur - at)
        y[int(at * SR):][: len(t)] += unit(modal(t, [(2637, 1, 0.5), (5310, 0.35, 0.22), (7020, 0.14, 0.12)], rng, detune_hz=3.0))[: len(y) - int(at * SR)] * g
    return room(rng, y, 0.9, 0.15, 7000)


def chop(rng, v, dur=0.6):
    """An axe going into a log, over there."""
    t = tax(dur)
    y = modal(t, [(310, 1, 0.045), (640, 0.6, 0.03), (1180, 0.3, 0.015)], rng, drop=0.1)
    return room(rng, unit(y) + 0.4 * unit(fx.crackle(rng, dur, 90, 900, 5000, 0.001, env=ar_env(t, 0.001, 0.05))), 1.0, 0.35, 2600)


def creak_wheel(rng, v, dur=1.6):
    """A mill's wheel: the axle complains, and a paddle slaps."""
    t = tax(dur)
    y = unit(fx.creak(rng, dur, [(0, 9), (0.7, 21), (dur, 8)], f_res=(240, 560, 1250), amp_pts=[(0, 0), (0.25, 0.8), (0.9, 0.5), (dur, 0)])) * 0.55
    wash = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 900, 1.0)) * win_env(len(t), 0.65)
    return room(rng, y[: len(t)] + unit(wash) * 0.45, 0.5, 0.12)


def moan(rng, v, dur=3.2):
    """The wind across a blade as tall as a tree."""
    t = tax(dur)
    y = np.zeros(len(t))
    for k, (f0, g) in enumerate(((148, 1.0), (222, 0.55), (371, 0.25))):
        fc = f0 * (1 + 0.05 * np.sin(2 * np.pi * 0.35 * t + k))
        y += unit(osc(fc + 2.5 * lp(rng.standard_normal(len(t)), 6) * 30)) * g
    air = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 330, 0.5))
    return room(rng, (unit(y) * 0.6 + unit(air) * 0.5) * win_env(len(t), 0.45), 2.0, 0.4, 1500)


def hum(rng, v, dur=2.6):
    """Somebody who is being very quiet, except that they are humming. Through a wall."""
    y = np.zeros(len(tax(dur)))
    at = 0.0
    for note, d in (((0, 0.5), (3, 0.5), (5, 0.35), (3, 0.9)) if v == 0 else ((5, 0.35), (3, 0.35), (0, 0.5), (-2, 0.5), (0, 0.7))):
        f = 147 * 2 ** (note / 12)
        n = fx.vocal(rng, d, [(0, f * 0.97), (0.07, f), (d, f * 0.99)], [(0, (270, 900, 2200)), (d, (280, 880, 2200))], [(0, 0), (0.06, 1), (d * 0.8, 0.8), (d, 0)], breath=0.05, jitter=0.008)
        place(y, unit(n), int(at * SR))
        at += d
    return room(rng, lp(y, 620, order=4), 0.4, 0.2, 900)


def flap(rng, v, dur=0.8):
    """Heavy cloth on a pole."""
    t = tax(dur)
    y = np.zeros(len(t))
    for at, g in ((0.03, 0.7), (0.2, 1.0), (0.42, 0.55)):
        n = int(SR * 0.2)
        place(y, unit(shaped_noise(n, rng, lambda f, tt: band_mask(f, 420, 0.9))) * win_env(n, 0.15) * g, int(at * SR))
    return y


more.MORE = {"land_bell": (bell_far, 1), "land_sozu": (sozu, 1), "land_furin": (furin, 1), "land_chop": (chop, 1), "land_wheel": (creak_wheel, 1),
             "land_moan": (moan, 1), "land_hum": (hum, 2), "land_flap": (flap, 1)}

if __name__ == "__main__":
    more.main(["land_" + n if not n.startswith("land_") else n for n in sys.argv[1:]])

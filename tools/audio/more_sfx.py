#!/usr/bin/env python3
"""The effects of what came after 7 Dec: bows, weapon families, cannon and horn, boss tricks, the sea, Neil.

    python3 tools/audio/more_sfx.py              # all of them, into audio/fx/
    python3 tools/audio/more_sfx.py horn cannon  # these only

They are streamed files, not part of any pack (the core pack is full): the page fetches one the first time it is asked
for, and the desktop build holds them all (tools/desktop.py STREAMED). `Sfx.MORE` (game/scripts/sfx.gd) names each and the
older effect that plays until it is there. Same form as the rest (tools/audio/CONTRACT.md): mono Vorbis, 44.1 kHz, made
here from numpy and the MIT soundfonts, seeded by name. Unheard: checked by numbers only.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import sfx  # noqa: E402
import sfx_fx as fx  # noqa: E402
from sfx_dsp import (SR, ar_env, band_mask, bp, convolve, fades, hp, interp_curve, lp, modal, n_of, norm_peak,  # noqa: E402
                     osc, place, render_notes, reverb_ir, shaped_noise, softclip, tax, win_env)

OUT = os.path.join(sfx.ROOT, "audio", "fx")


def unit(x):
    return x / (np.max(np.abs(x)) + 1e-9)


def room(rng, y, rt, wet, damp=3000):
    return y + convolve(y, reverb_ir(rng, rt, damp=damp)) * wet


# --- bows ---------------------------------------------------------------------------------------

def bow_draw(rng, v, dur=0.75):
    t = tax(dur)
    wood = fx.creak(rng, dur, [(0, 14), (0.3, 34), (dur, 60)], f_res=(520, 1150, 2300), amp_pts=[(0, 0), (0.08, 0.7), (0.6, 1), (dur, 0)])
    cord = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 900 + 900 * tt / dur, 0.4) * np.clip(tt / 0.2, 0, 1) * np.clip((dur - tt) / 0.15, 0, 1))
    return unit(wood) * 0.7 + unit(cord) * 0.3


def bow_loose(rng, v, dur=0.45):
    t = tax(dur)
    f = [148, 164][v] * (1 + 0.25 * np.exp(-t / 0.015))
    cord = sum(osc(f * k, phase=k) / k ** 1.1 * ar_env(t, 0.001, 0.09 / k ** 0.5) for k in range(1, 9))
    slap = fx.noise_burst(rng, dur, 700, 5000, 0.006)
    wood = modal(t, [(330, 1, 0.03), (790, 0.5, 0.02)], rng)
    y = unit(cord) * 0.8 + unit(slap) * 0.6 + unit(wood) * 0.4
    place(y, unit(fx.whoosh(rng, 0, 0.3, 1400, 4200, peak=0.2, width=0.4, tone=0.0)) * 0.35, n_of(0.03))
    return y


def arrow_hit(rng, v, dur=0.32):
    t = tax(dur)
    thud = fx.body_thud(rng, dur, 170, 80, 0.05)
    return unit(thud) + unit(fx.noise_burst(rng, dur, 500, 3500, 0.012)) * 0.8 + osc(np.full(len(t), 210.0)) * np.sin(2 * np.pi * 27 * t) * ar_env(t, 0.004, 0.07) * 0.35


def arrow_stick(rng, v, dur=0.5):
    """Into wood or turf, and the shaft hums."""
    t = tax(dur)
    knock = modal(t, [(260, 1, 0.03), (640, 0.6, 0.02), (1500, 0.3, 0.01)], rng)
    hum = osc(118 + 10 * np.exp(-t / 0.1)) * (0.6 + 0.4 * np.sin(2 * np.pi * 31 * t)) * ar_env(t, 0.004, 0.12)
    return unit(knock) + unit(fx.noise_burst(rng, dur, 900, 5000, 0.005)) * 0.5 + hum * 0.35


# --- weapon families ------------------------------------------------------------------------------

def swing_heavy(rng, v, dur=0.42):
    low = fx.whoosh(rng, v, dur, 160, 850, peak=0.55, width=0.9, tone=0.25)
    return unit(low) + unit(fx.whoosh(rng, v, dur, 500, 1800, peak=0.6, width=0.6, tone=0)) * 0.35


def swing_light(rng, v, dur=0.24):
    y = np.zeros(n_of(dur))
    place(y, unit(fx.whoosh(rng, v, 0.15, 1100, 4200, peak=0.45, width=0.5, tone=0.1)), 0)
    place(y, unit(fx.whoosh(rng, v, 0.14, 1400, 5200, peak=0.45, width=0.5, tone=0.1)), n_of(0.085), 0.7)
    return y


def swing_pole(rng, v, dur=0.38):
    y = unit(fx.whoosh(rng, v, dur, 300, 1500, peak=0.5, width=0.55, tone=0.2))
    t = tax(dur)
    return y * (0.75 + 0.25 * np.sin(2 * np.pi * 13 * t))


def swing_staff(rng, v, dur=0.45):
    """A staff with paper charms on it: air, a flutter, and a ring off the bronze cap."""
    t = tax(dur)
    y = unit(fx.whoosh(rng, v, dur, 260, 1200, peak=0.45, width=0.6, tone=0.3)) * 0.8
    paper = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 3800, 0.7)) * np.clip(np.sin(2 * np.pi * 34 * t), 0, 1) * win_env(len(t), 0.4, 1.5)
    rings = np.zeros(len(t))
    for i in range(4):
        d = dur - 0.05 * i - 0.05
        place(rings, modal(tax(d), [(2350 * rng.uniform(0.94, 1.08), 1, 0.07), (5100, 0.3, 0.03)], rng), n_of(0.05 * i + 0.05), rng.uniform(0.4, 1))
    return y + unit(paper) * 0.35 + unit(rings) * 0.3


def links(rng, dur, count, spread, f=(2600, 5200)):
    y = np.zeros(n_of(dur))
    for _ in range(count):
        at = rng.uniform(0, spread)
        d = min(0.09, dur - at)
        f0 = rng.uniform(*f)
        place(y, modal(tax(d), [(f0, 1, 0.014), (f0 * 1.71, 0.5, 0.01)], rng), n_of(at), rng.uniform(0.2, 1))
    return unit(y)


def swing_chain(rng, v, dur=0.45):
    return unit(fx.whoosh(rng, v, dur, 400, 2200, peak=0.55, width=0.6, tone=0.05)) * 0.75 + links(rng, dur, 26, 0.32) * 0.6


def clang_chain(rng, v, dur=0.6):
    return unit(fx.clang(rng, v, dur, f0=820, ring=0.35)) * 0.8 + links(rng, dur, 30, 0.28) * 0.6


def clang_wood(rng, v, dur=0.4):
    t = tax(dur)
    f = [410, 365][v]
    y = modal(t, [(f, 1, 0.07), (f * 2.62, 0.7, 0.045), (f * 4.9, 0.35, 0.02)], rng, drop=0.02, drop_tau=0.01)
    return unit(y) + unit(fx.noise_burst(rng, dur, 900, 5000, 0.004)) * 0.6 + fx.body_thud(rng, dur, 150, 95, 0.03) * 0.4


# --- raids ------------------------------------------------------------------------------------------

def horn(rng, v, dur=1.9):
    """A conch: it leans up into its note and sags off it."""
    t = tax(dur)
    f = interp_curve(t, [(0, 150), (0.18, 193), (0.5, 196), (1.3, 197), (1.75, 180), (dur, 165)]) * (1 + 0.006 * np.sin(2 * np.pi * 5 * t))
    amp = interp_curve(t, [(0, 0), (0.12, 0.6), (0.5, 1), (1.3, 0.95), (1.7, 0.3), (dur, 0)])
    y = np.zeros(len(t))
    for k in range(1, 22):
        y += osc(f * k, phase=0.3 * k) / k ** 1.15 * np.exp(-((k * 196 - 620) / 900.0) ** 2 * 0.5) * amp ** (1 + 0.09 * k)
    breath = shaped_noise(len(t), rng, lambda ff, tt: band_mask(ff, 700, 0.8)) * amp
    return room(rng, unit(y) + unit(breath) * 0.09, 1.6, 0.35, 2500)


def cannon(rng, v, dur=1.7):
    t = tax(dur)
    boom = fx.body_thud(rng, dur, 95, 26, 0.38, drop_tau=0.08)
    blast = lp(rng.standard_normal(len(t)), 1500) * ar_env(t, 0.001, 0.09)
    crack = fx.noise_burst(rng, dur, 900, 8000, 0.01)
    roll = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 110, 0.9)) * ar_env(t, 0.12, 0.45)
    return softclip(room(rng, unit(boom) * 1.1 + unit(blast) * 0.9 + unit(crack) * 0.6 + unit(roll) * 0.45, 1.8, 0.4, 1800), 1.3)


def wall_fall(rng, v, dur=1.5):
    t = tax(dur)
    y = unit(fx.land(rng, 0, dur, heavy=True))
    stones = np.zeros(len(t))
    for _ in range(26):
        at = min(rng.exponential(0.32), dur - 0.15)
        d = min(0.14, dur - at)
        f = rng.uniform(170, 900)
        place(stones, modal(tax(d), [(f, 1, 0.02), (f * 2.3, 0.6, 0.012)], rng) + fx.noise_burst(rng, d, 400, 4000, 0.006), n_of(at), rng.uniform(0.2, 1) * np.exp(-at / 0.7))
    timber = np.zeros(len(t))
    place(timber, fx.creak(rng, 0.6, [(0, 30), (0.6, 90)], amp_pts=[(0, 1), (0.6, 0)]), n_of(0.05))
    grit = fx.crackle(rng, dur, 400, 700, 6000, 0.002, env=np.exp(-t / 0.5))
    return y + unit(stones) * 0.9 + unit(timber) * 0.35 + unit(grit) * 0.35


# --- doors, tricks and odd folk ---------------------------------------------------------------------

def locked(rng, v, dur=0.7):
    """The door gives a finger's width, and a chain says no."""
    y = np.zeros(n_of(dur))
    for at, a in ((0, 1), (0.17, 0.75)):
        d = dur - at
        place(y, unit(modal(tax(d), [(140, 1, 0.05), (330, 0.6, 0.03)], rng) + fx.noise_burst(rng, d, 300, 2500, 0.008)), n_of(at), a)
        place(y, links(rng, 0.25, 9, 0.12, (1500, 3400)), n_of(at + 0.02), a * 0.5)
    return room(rng, y, 0.7, 0.2)


def knock(rng, v, dur=0.3):
    t = tax(dur)
    y = modal(t, [(185, 1, 0.045), (420, 0.7, 0.03), (980, 0.3, 0.012)], rng, drop=0.02, drop_tau=0.01)
    return room(rng, unit(y) + unit(fx.noise_burst(rng, dur, 400, 3000, 0.005)) * 0.5, 0.5, 0.2)


def snore(rng, v, dur=1.1):
    """In like a saw, out like a kettle."""
    t = tax(dur)
    rate = interp_curve(t, [(0, 24), (0.5, 38), (0.62, 30), (dur, 26)])
    pulse = np.clip(np.sin(2 * np.pi * np.cumsum(rate) / SR), 0, 1) ** 3
    nose = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 260, 0.45) + 0.5 * band_mask(f, 900, 0.35)) * (0.15 + pulse)
    whistle = osc(interp_curve(t, [(0, 900), (0.68, 1050), (dur, 700)])) * interp_curve(t, [(0, 0), (0.7, 0), (0.8, 0.2), (dur, 0)])
    return unit(nose) * interp_curve(t, [(0, 0), (0.35, 1), (0.55, 0.9), (0.64, 0.1), (0.8, 0.25), (dur, 0)]) + whistle


def seal_bark(rng, v, dur=0.75):
    y = np.zeros(n_of(dur))
    for at, a in ((0, 1.0), (0.3, 0.85)):
        d = 0.27
        bark = fx.vocal(rng, d, [(0, 210), (0.06, 330), (d, 190)], [(0, (450, 900, 2300)), (0.08, (800, 1250, 2500)), (d, (500, 950, 2300))],
                        [(0, 0), (0.02, 1), (0.17, 0.8), (d, 0)], breath=0.5, fry=0.9, jitter=0.08)
        place(y, softclip(unit(bark) * 2, 1.5), n_of(at), a)
    return room(rng, y, 0.6, 0.15)


def whistle_steam(rng, v, dur=0.9):
    t = tax(dur)
    f = interp_curve(t, [(0, 480), (0.1, 700), (0.7, 710), (dur, 560)])
    e = interp_curve(t, [(0, 0), (0.06, 1), (0.65, 0.9), (dur, 0)])
    tone = sum(osc(f * r, phase=r) * a for r, a in ((1, 1), (1.26, 0.8), (1.5, 0.7), (2.01, 0.3)))
    steam = shaped_noise(len(t), rng, lambda ff, tt: band_mask(ff, 4500, 0.9))
    return (unit(tone) * 0.8 + unit(steam) * 0.35) * e


def sung(rng, v, dur=0.8):
    """One note of the choir, all men and a cold church. The game sets its pitch."""
    y = np.zeros(n_of(dur))
    for f, a in ((146.8, 1.0), (147.9, 0.8), (220.0, 0.6)):
        y += unit(fx.vocal(rng, dur, [(0, f * 0.97), (0.1, f), (dur, f)], [(0, (430, 850, 2400)), (dur, (450, 820, 2500))],
                           [(0, 0), (0.07, 1), (0.5, 0.8), (dur, 0)], breath=0.12, jitter=0.01)) * a
    return room(rng, y, 1.8, 0.6, 3500)


def paper(rng, v, dur=0.35):
    t = tax(dur)
    y = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 3400, 0.9))
    flick = interp_curve(t, [(0, 0), (0.02, 1), (0.07, 0.25), (0.15, 0.7), (0.2, 0.2), (dur, 0)])
    return unit(y) * flick + unit(fx.crackle(rng, dur, 260, 1500, 9000, 0.0008, env=flick)) * 0.5


def cymbal(rng, v, dur=0.9):
    t = tax(dur)
    y = shaped_noise(len(t), rng, lambda f, tt: (band_mask(f, 7000, 0.8) + 0.5 * band_mask(f, 3300, 0.3)))
    metal = modal(t, [(f, 1, 0.25) for f in (2310, 3170, 3890, 4730, 5570, 6890)], rng)
    return (unit(y) * 0.8 + unit(metal) * 0.4) * ar_env(t, 0.001, 0.22)


def tambourine(rng, v, dur=0.4):
    return unit(fx.body_thud(rng, dur, 210, 150, 0.04)) * 0.6 + links(rng, dur, 40, 0.16, (6000, 9800)) * 0.8


def inhale(rng, v, dur=1.3):
    """Big Gaz filling up."""
    t = tax(dur)
    y = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 350 + 900 * (tt / dur) ** 2, 0.5) + 0.3 * band_mask(f, 2600, 0.6))
    rumble = osc(interp_curve(t, [(0, 45), (dur, 85)])) * np.clip(t / dur, 0, 1) ** 2
    return unit(y) * interp_curve(t, [(0, 0), (0.9, 1), (1.2, 0.9), (dur, 0)]) + rumble * 0.4 * np.clip((dur - t) / 0.08, 0, 1)


def sneeze(rng, v, dur=0.95):
    """Ah. Ah. TCHOO: Mac's rocket going up."""
    t = tax(dur)
    ah = fx.vocal(rng, dur, [(0, 150), (0.42, 215), (dur, 215)], [(0, (700, 1150, 2500)), (dur, (700, 1150, 2500))],
                  [(0, 0), (0.05, 0.4), (0.16, 0.05), (0.24, 0.5), (0.42, 0.3), (0.46, 0), (dur, 0)], breath=0.6)
    blow = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 3600 * np.exp(-np.maximum(tt - 0.46, 0) / 0.3) + 500, 1.0) * (tt > 0.46) * np.exp(-np.maximum(tt - 0.46, 0) / 0.13))
    oo = fx.vocal(rng, dur, [(0, 300), (0.48, 300), (0.8, 150), (dur, 140)], [(0, (400, 900, 2300)), (dur, (380, 800, 2300))],
                  [(0, 0), (0.48, 0), (0.52, 1), (0.8, 0.2), (dur, 0)], breath=0.3)
    return unit(ah) * 0.55 + unit(blow) + unit(oo) * 0.6


def tide(rng, v, dur=1.1):
    t = tax(dur)
    y = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 300 + 700 * tt / dur, 0.9) + 0.25 * band_mask(f, 2800, 0.8))
    y = unit(y) * win_env(len(t), 0.45, 1.2)
    for _ in range(9):
        d = rng.uniform(0.05, 0.12)
        at = rng.uniform(0.1, dur - 0.15)
        tt = tax(d)
        place(y, osc(rng.uniform(260, 700) * (1 + tt / d)) * win_env(len(tt), 0.2, 1), n_of(at), rng.uniform(0.15, 0.5))
    return y


# --- the sea ----------------------------------------------------------------------------------------

def splash(rng, v, dur=0.7):
    t = tax(dur)
    y = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 2600 * np.exp(-tt / 0.3) + 500, 1.0) * np.clip(tt / 0.015, 0, 1) * np.exp(-tt / 0.16))
    y = unit(y) + fx.body_thud(rng, dur, 150, 70, 0.05) * 0.6
    for _ in range(12):
        d = rng.uniform(0.02, 0.05)
        tt = tax(d)
        place(y, osc(rng.uniform(700, 2000) * (1 + 0.8 * tt / d)) * win_env(len(tt), 0.2, 1), n_of(rng.uniform(0.12, dur - 0.06)), rng.uniform(0.05, 0.25))
    return y


def oar(rng, v, dur=0.95):
    t = tax(dur)
    y = np.zeros(len(t))
    place(y, unit(fx.creak(rng, 0.4, [(0, 16), (0.4, 40)], f_res=(300, 700, 1500), amp_pts=[(0, 0), (0.1, 1), (0.4, 0)])) * 0.5, 0)
    pull = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 700, 0.9)) * win_env(len(t), 0.5, 2)
    return y + unit(pull) * 0.8


def griffin(rng, v, dur=1.1):
    """An eagle with a lion behind it."""
    t = tax(dur)
    f = interp_curve(t, [(0, 1500), (0.12, 2350), (0.5, 2150), (dur, 1250)]) * (1 + 0.02 * np.sin(2 * np.pi * 31 * t))
    e = interp_curve(t, [(0, 0), (0.05, 1), (0.5, 0.8), (0.95, 0.1), (dur, 0)])
    cry = (osc(f) + 0.5 * osc(f * 2.01, phase=1) + 0.3 * osc(f * 0.5, phase=2)) * (0.75 + 0.25 * np.sin(2 * np.pi * 58 * t))
    rasp = shaped_noise(len(t), rng, lambda ff, tt: band_mask(ff, 2600, 0.4))
    growl = fx.vocal(rng, dur, [(0, 75), (dur, 58)], [(0, (380, 850, 2100)), (dur, (300, 700, 2000))], [(0, 0), (0.15, 0.8), (0.7, 0.6), (dur, 0)], breath=0.5, fry=1.0)
    return room(rng, unit(cry) * e * 0.8 + unit(rasp) * e * 0.25 + unit(growl) * 0.45, 1.2, 0.25, 4000)


def kraken(rng, v, dur=2.0):
    t = tax(dur)
    f = interp_curve(t, [(0, 48), (0.5, 82), (1.2, 66), (dur, 38)]) * (1 + 0.03 * np.sin(2 * np.pi * 7 * t))
    y = sum(osc(f * k, phase=k * 0.7) / k ** 0.8 for k in range(1, 18))
    y = bp(y, 60, 900) * interp_curve(t, [(0, 0), (0.3, 1), (1.3, 0.8), (dur, 0)])
    return softclip(room(rng, unit(y) + unit(tide(rng, 0, dur)) * 0.35, 2.0, 0.5, 1500), 1.4)


def firework(rng, v, dur=1.2):
    t = tax(dur)
    y = unit(fx.body_thud(rng, dur, 120, 40, 0.14)) + unit(fx.noise_burst(rng, dur, 300, 5000, 0.03)) * 0.8
    y += unit(fx.crackle(rng, dur, 170, 2500, 10000, 0.0015, env=np.clip(t / 0.15, 0, 1) * np.exp(-t / 0.3))) * 0.5
    return room(rng, y, 1.4, 0.3, 3500)


# --- magic of the road ------------------------------------------------------------------------------

def lamp_lit(rng, v, dur=1.6):
    """An elflamp taking: three notes of glass, going up, over a warm breath."""
    y = np.zeros(n_of(dur))
    for i, f in enumerate((587.3, 880.0, 1174.7)):
        at = 0.13 * i
        place(y, fx.fm_bell(rng, f, dur - at, 0.5, 0.8, 2.0), n_of(at), 0.8 - 0.12 * i)
    t = tax(dur)
    breath = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 1200 + 2500 * tt / dur, 0.7)) * win_env(len(t), 0.3, 1.5)
    return room(rng, y + unit(breath) * 0.12, 1.6, 0.35, 6000)


# --- Hawton's sheep trial ---------------------------------------------------------------------------

def baa(rng, v, dur=0.85, f0=(330, 285), form=1.0):
    """A bleat: a nasal hum that opens into a flat vowel, shaken seven times a second."""
    f = f0[v % len(f0)]
    t = tax(dur)
    pts = [(0, f * 0.92), (0.12, f * 1.06), (0.5, f), (dur, f * 0.86)]
    mouth = [(0, tuple(k * form for k in (330, 1000, 2300))), (0.1, tuple(k * form for k in (720, 1650, 2650))), (dur, tuple(k * form for k in (600, 1500, 2500)))]
    y = fx.vocal(rng, dur, pts, mouth, [(0, 0), (0.05, 0.6), (0.16, 1), (0.6, 0.75), (dur, 0)], breath=0.2, fry=0.35, jitter=0.03)
    shake = 0.5 + 0.5 * np.sin(2 * np.pi * (7.5 + v) * t)
    y = y[: len(t)] * (1 - 0.62 * shake * np.clip((t - 0.08) / 0.12, 0, 1))
    return room(rng, unit(y), 0.5, 0.08)


def baa_low(rng, v):
    """Gladys."""
    return baa(rng, 0, 1.15, (168,), 0.8)


MORE = {"bow_draw": (bow_draw, 1), "bow_loose": (bow_loose, 2), "arrow_hit": (arrow_hit, 1), "arrow_stick": (arrow_stick, 1),
        "swing_heavy": (swing_heavy, 2), "swing_light": (swing_light, 2), "swing_pole": (swing_pole, 2), "swing_staff": (swing_staff, 2),
        "swing_chain": (swing_chain, 2), "clang_chain": (clang_chain, 1), "clang_wood": (clang_wood, 2),
        "horn": (horn, 1), "cannon": (cannon, 1), "wall_fall": (wall_fall, 1), "locked": (locked, 1), "knock": (knock, 1),
        "snore": (snore, 1), "seal_bark": (seal_bark, 1), "whistle_steam": (whistle_steam, 1), "sung": (sung, 1), "paper": (paper, 1),
        "cymbal": (cymbal, 1), "tambourine": (tambourine, 1), "inhale": (inhale, 1), "sneeze": (sneeze, 1), "tide": (tide, 1),
        "splash_sea": (splash, 1), "oar": (oar, 1), "griffin": (griffin, 1), "kraken": (kraken, 1), "firework": (firework, 1), "lamp_lit": (lamp_lit, 1),
        "baa": (baa, 2), "baa_low": (baa_low, 1)}


def main(only):
    os.makedirs(OUT, exist_ok=True)
    total, bad = 0, []
    for name, (make, variants) in MORE.items():
        for v in range(variants):
            fname = sfx.file_name(name, v)
            path = os.path.join(OUT, fname + ".ogg")
            if not only or name in only:
                rng = np.random.default_rng(sfx.seed_of("more_" + fname))
                x = hp(np.asarray(make(rng, v), dtype=np.float64), 25)
                x = fades(x, ms_out=max(5.0, 120.0 * len(x) / SR))
                x = norm_peak(x - np.mean(x) * np.hanning(len(x)) * 2, sfx.FX_PEAK_DB - 0.6)
                sfx.ffmpeg(x, SR, path, ["-c:a", "libvorbis", "-q:a", "0"])
                y = sfx.decode(path)
                over = 20 * np.log10(np.max(np.abs(y))) - sfx.FX_PEAK_DB
                if over > 0:  # Vorbis overshot
                    sfx.ffmpeg(x * 10 ** (-(over + 0.4) / 20), SR, path, ["-c:a", "libvorbis", "-q:a", "0"])
                    y = sfx.decode(path)
                pk, rms = 20 * np.log10(np.max(np.abs(y))), 20 * np.log10(np.sqrt(np.mean(y ** 2)))
                spec = np.abs(np.fft.rfft(y)) ** 2
                cen = float((spec * np.fft.rfftfreq(len(y), 1 / SR)).sum() / spec.sum())
                ok = np.isfinite(y).all() and -4 < pk <= -0.8 and -34 < rms < -6 and abs(np.mean(y)) < 0.005
                print("%-15s %.2f s  peak %5.1f  rms %6.1f  centre %5d Hz  %6d bytes %s" % (fname, len(y) / SR, pk, rms, cen, os.path.getsize(path), "" if ok else "BAD"))
                if not ok:
                    bad.append(fname)
            total += os.path.getsize(path)
    print("total %d bytes" % total)
    assert not bad, bad


if __name__ == "__main__":
    main(sys.argv[1:])

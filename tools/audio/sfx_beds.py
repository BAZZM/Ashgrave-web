"""Ambience beds for tools/audio/sfx.py: seamless mono loops at 22.05 kHz.

Two ways a layer is made loop-safe:
- continuous layers (wind, leaves, water, drone) are drawn longer than the
  loop and their end is crossfaded onto their start (loop_xfade); their slow
  modulators repeat exactly every loop, so both sides of the crossfade agree;
- events (birds, drips, creaks, croaks) are placed on a circle: anything that
  runs past the end wraps onto the start, and reverb is a circular convolution.
"""
import numpy as np
from scipy import signal

import sfx_fx as fx
from sfx_dsp import (tax, n_of, osc, ar_env, win_env, modal, lp, hp, bp, shaped_noise, band_mask,
                     interp_curve, reverb_ir, circular_convolve, place, periodic_mod, loop_xfade)

SRB = 22050
XF = 2.0  # crossfade seconds for continuous layers


def down(x):
    """44.1 kHz effect -> 22.05 kHz."""
    return signal.resample_poly(x, 1, 2)


def rms(x):
    return np.sqrt(np.mean(x ** 2)) + 1e-12


def at_db(x, db):
    """Scale a layer to an RMS of db dBFS (layers are mixed by these numbers)."""
    return x * (10 ** (db / 20) / rms(x))


def times(rng, secs, mean_gap, min_gap=0.0):
    """Event times on [0, secs): a jittered Poisson process."""
    out, t = [], rng.uniform(0, mean_gap)
    while t < secs:
        out.append(t)
        t += max(min_gap, rng.exponential(mean_gap))
    return out


# --- continuous layers ------------------------------------------------------

def gusts(rng, secs, t, comps=None):
    comps = comps or ((1, 0.5), (2, 0.8), (3, 0.6), (5, 0.4), (8, 0.25), (13, 0.15))
    return periodic_mod(t, secs, rng, comps)


def wind(rng, secs, base=300, spread=450, width=1.1, rumble=0.3, hiss=0.15, whistle=None, comps=None):
    n, xf = n_of(secs, SRB), n_of(XF, SRB)
    t = np.arange(n + xf) / SRB
    g = gusts(rng, secs, t, comps)

    def mask(f, tt):
        gt = np.interp(tt, t, g)
        m = (0.2 + gt ** 1.6) * band_mask(f, base + spread * gt, width)
        m = m + rumble * (0.4 + 0.6 * gt) * band_mask(f, 70, 0.8)
        m = m + hiss * gt ** 2.5 * band_mask(f, 4000, 0.9)
        if whistle:
            for fw, w in whistle:
                # hollow openings sing only in the strong gusts, the note sliding a little
                m = m + w * np.clip(gt - 0.45, 0, None) ** 1.5 * band_mask(f, fw * (0.94 + 0.12 * gt), 0.035)
        return m

    y = shaped_noise(n + xf, rng, mask, sr=SRB, nperseg=2048)
    return loop_xfade(y, n, xf), g[:n]


def leaves(rng, secs, g):
    n, xf = n_of(secs, SRB), n_of(XF, SRB)
    t = np.arange(n + xf) / SRB
    gg = np.concatenate([g, g[:xf]])
    flut = lp(rng.standard_normal(n + xf), 14, SRB)
    flut = np.clip(1 + 2.5 * flut / np.std(flut), 0.1, None)
    y = shaped_noise(n + xf, rng, lambda f, tt: band_mask(f, 4500, 0.8) * np.ones_like(tt), sr=SRB, nperseg=1024)
    y = y * flut * (0.1 + gg ** 2)
    return loop_xfade(y, n, xf)


def drone(rng, secs, freqs=(41.2, 55.0, 82.4, 110.3, 164.8)):
    n = n_of(secs, SRB)
    t = np.arange(n) / SRB
    y = np.zeros(n)
    for i, f in enumerate(freqs):
        # whole numbers of cycles per loop, so the tone itself is periodic
        fi = round(f * secs) / secs
        am = 0.6 + 0.4 * periodic_mod(t, secs, rng, ((1 + i, 1.0), (2 + 2 * i, 0.5)))
        y += np.sin(2 * np.pi * fi * t + rng.uniform(0, 6)) * am / (1 + 0.4 * i)
    room = noise_loop(rng, secs, lambda f, tt: band_mask(f, 160, 0.7) + 0.5 * band_mask(f, 330, 0.25) + 0.3 * band_mask(f, 620, 0.2))
    return y / rms(y) * 0.6 + room / rms(room) * 0.8


def noise_loop(rng, secs, mask_fn, nperseg=2048):
    n, xf = n_of(secs, SRB), n_of(XF, SRB)
    y = shaped_noise(n + xf, rng, mask_fn, sr=SRB, nperseg=nperseg)
    return loop_xfade(y, n, xf)


def water(rng, secs):
    """Lapping: low slosh shaped by irregular wave envelopes, plus bubbles after laps."""
    n = n_of(secs, SRB)
    env = np.zeros(n)
    laps = times(rng, secs, 2.2, 1.0)
    for tl in laps:
        d = rng.uniform(0.8, 1.4)
        e = win_env(n_of(d, SRB), rng.uniform(0.25, 0.4), 1.5) * rng.uniform(0.5, 1.0)
        place(env, e, n_of(tl, SRB), circular=True)
    base = noise_loop(rng, secs, lambda f, tt: band_mask(f, 260, 1.0) + 0.3 * band_mask(f, 1400, 0.8))
    slosh = noise_loop(rng, secs, lambda f, tt: band_mask(f, 1800, 0.7))
    y = base * (0.25 + env) + slosh * np.abs(np.gradient(env)) * SRB * 0.08
    bub = np.zeros(n)
    for tl in laps:
        for _ in range(rng.integers(1, 5)):
            d = rng.uniform(0.02, 0.05)
            tt = tax(d, SRB)
            f0 = rng.uniform(500, 1400)
            b = osc(f0 * (1 + 0.8 * tt / d), SRB) * ar_env(tt, 0.002, d / 3)
            place(bub, b, n_of(tl + rng.uniform(0.3, 1.2), SRB), rng.uniform(0.2, 1), circular=True)
    return y / rms(y) + bub / rms(bub) * 0.25


# --- event layers -----------------------------------------------------------

def bird_note(rng, d, f_pts, fm_rate=0.0, fm_dev=0.0, harm=0.12, att=0.3):
    t = tax(d, SRB)
    f = interp_curve(t / d, f_pts) + fm_dev * np.sin(2 * np.pi * fm_rate * t)
    y = osc(f, SRB)
    if harm and np.max(f) * 2 < SRB * 0.45:
        y += harm * osc(2 * f, SRB, 0.7)
    return y * win_env(len(t), att, 1.4)


def seq(parts):
    """parts: [(gap_before_s, note_array)] -> one phrase."""
    out = np.zeros(0)
    for gap, nt in parts:
        out = np.concatenate([out, np.zeros(n_of(gap, SRB)), nt])
    return out


def sp_robin(rng):
    parts = []
    for _ in range(rng.integers(4, 9)):
        f = rng.uniform(2000, 4300)
        shape = rng.integers(0, 3)
        pts = [[(0, f), (1, f * 0.75)], [(0, f * 0.8), (0.5, f * 1.15), (1, f * 0.9)], [(0, f), (1, f * 1.2)]][shape]
        parts.append((rng.uniform(0.03, 0.09), bird_note(rng, rng.uniform(0.06, 0.16), pts, rng.uniform(0, 60), rng.uniform(0, 250))))
    return seq(parts)


def sp_tit(rng):
    a, b = rng.uniform(4800, 5600), rng.uniform(2900, 3400)
    parts = []
    for _ in range(rng.integers(3, 5)):
        parts.append((0.06, bird_note(rng, 0.08, [(0, a), (1, a * 0.85)])))
        parts.append((0.03, bird_note(rng, 0.07, [(0, b), (1, b * 0.95)])))
    return seq(parts)


def sp_lark(rng):
    parts = []
    base = rng.uniform(3200, 4200)
    for _ in range(rng.integers(18, 34)):
        f = base * rng.uniform(0.8, 1.35)
        parts.append((rng.uniform(0.005, 0.03), bird_note(rng, rng.uniform(0.03, 0.06), [(0, f), (1, f * rng.uniform(0.85, 1.2))], 90, rng.uniform(0, 300), att=0.2)))
    return seq(parts)


def sp_dove(rng):
    f = rng.uniform(480, 600)
    parts = []
    for i, d in enumerate((0.25, 0.4, 0.22, 0.22)[: rng.integers(3, 5)]):
        parts.append((0.08 if i else 0, bird_note(rng, d, [(0, f * 0.9), (0.35, f * 1.05), (1, f * 0.85)], 0, 0, harm=0.35, att=0.35)))
    return seq(parts)


def sp_cuckoo(rng):
    f = rng.uniform(680, 740)
    return seq([(0, bird_note(rng, 0.17, [(0, f), (1, f * 0.98)], harm=0.08, att=0.15)),
                (0.1, bird_note(rng, 0.26, [(0, f * 0.83), (1, f * 0.8)], harm=0.08, att=0.15))])


def sp_warbler(rng):
    parts = []
    for _ in range(rng.integers(5, 12)):
        f = rng.uniform(2300, 3900)
        parts.append((rng.uniform(0.02, 0.07), bird_note(rng, rng.uniform(0.05, 0.12), [(0, f), (1, f * rng.uniform(0.9, 1.1))],
                                                          rng.uniform(60, 140), rng.uniform(300, 900), harm=0.25)))
    return seq(parts)


def sp_wren(rng):
    parts = []
    f = rng.uniform(5500, 7000)
    for i in range(rng.integers(12, 22)):
        parts.append((0.012, bird_note(rng, 0.035, [(0, f), (1, f * 0.8)], att=0.2)))
        f *= 0.985
    return seq(parts)


def caw(rng, d=0.28):
    t = tax(d, SRB)
    f0 = rng.uniform(560, 760) * (1 - 0.15 * t / d) + 35 * np.sin(2 * np.pi * 31 * t)
    ph = np.cumsum(f0) / SRB * 2 * np.pi
    y = sum(np.sin(k * ph) / k ** 0.7 for k in range(1, 12) if k * 760 < 9500)
    y = bp(y, 600, 3500, SRB) + bp(rng.standard_normal(len(t)), 900, 3000, SRB) * 0.4
    return y * win_env(len(t), 0.15, 1.0)


def sp_crow(rng):
    parts = []
    for i in range(rng.integers(2, 5)):
        parts.append((rng.uniform(0.18, 0.35) if i else 0, caw(rng, rng.uniform(0.22, 0.34))))
    return seq(parts)


def sp_hawk(rng):
    d = rng.uniform(0.6, 0.9)
    y = bird_note(rng, d, [(0, 2600), (0.15, 3100), (1, 2100)], 0, 0, harm=0.4, att=0.12)
    return y + bp(np.random.default_rng(rng.integers(1 << 30)).standard_normal(len(y)), 2000, 3500, SRB) * win_env(len(y), 0.12, 1) * 0.2


def sp_woodpecker(rng):
    knocks = rng.integers(12, 22)
    rate = rng.uniform(14, 20)
    out = np.zeros(n_of(knocks / rate + 0.1, SRB))
    f = rng.uniform(700, 1100)
    for k in range(knocks):
        tt = tax(0.04, SRB)
        kn = modal(tt, [(f, 1, 0.008), (f * 2.3, 0.5, 0.005)], rng, sr=SRB)
        place(out, kn, n_of(k / rate, SRB), 1 - 0.6 * k / knocks)
    return out


SPECIES = dict(robin=sp_robin, tit=sp_tit, lark=sp_lark, dove=sp_dove, cuckoo=sp_cuckoo, warbler=sp_warbler,
               wren=sp_wren, crow=sp_crow, hawk=sp_hawk, woodpecker=sp_woodpecker)


def birds(rng, secs, species, mean_gap, near=(0.3, 1.0), room=0.8):
    """species: {name: weight}. Phrases at random times and distances."""
    n = n_of(secs, SRB)
    buf = np.zeros(n)
    names = list(species)
    w = np.array([species[k] for k in names], float)
    for tb in times(rng, secs, mean_gap, 0.6):
        name = names[rng.choice(len(names), p=w / w.sum())]
        ph = SPECIES[name](rng)
        dist = rng.uniform(*near)
        ph = lp(ph, 3000 + 7000 * dist, SRB)  # farther birds lose their top
        place(buf, ph, n_of(tb, SRB), dist ** 1.5 / (rms(ph) * 10), circular=True)
    if room:
        buf = buf + circular_convolve(buf, reverb_ir(rng, room, SRB, damp=5000)) * 0.35
    return buf


def crickets(rng, secs, count=3):
    n = n_of(secs, SRB)
    buf = np.zeros(n)
    for _ in range(count):
        f = rng.uniform(4200, 4900)
        period = rng.uniform(0.55, 0.95)
        pulses = rng.integers(3, 5)
        amp = rng.uniform(0.3, 1.0)
        tp = tax(0.014, SRB)
        pulse = osc(np.full(len(tp), f), SRB) * win_env(len(tp), 0.3, 1)
        chirp = np.zeros(n_of(pulses * 0.026, SRB))
        for k in range(pulses):
            place(chirp, pulse, n_of(k * 0.026, SRB))
        tc = rng.uniform(0, period)
        while tc < secs:
            place(buf, chirp, n_of(tc, SRB), amp * rng.uniform(0.8, 1.0), circular=True)
            tc += period * rng.uniform(0.95, 1.05)
            if rng.random() < 0.04:  # pauses now and then
                tc += rng.uniform(1, 3)
    grass = noise_loop(rng, secs, lambda f, tt: band_mask(f, 6000, 0.5), 1024)
    return buf + grass / rms(grass) * rms(buf) * 0.25


def frogs(rng, secs, mean_gap=1.6):
    n = n_of(secs, SRB)
    buf = np.zeros(n)
    voices = [(rng.uniform(280, 420), rng.uniform(25, 45), rng.uniform(900, 1300), rng.uniform(0.4, 1.0)) for _ in range(4)]
    for tf in times(rng, secs, mean_gap, 0.25):
        f1, rate, f2, a = voices[rng.integers(len(voices))]
        d = rng.uniform(0.15, 0.4)
        croak = np.zeros(n_of(d + 0.03, SRB))
        tp = tax(0.03, SRB)
        ring = np.sin(2 * np.pi * f1 * tp) * np.exp(-tp / 0.006) + 0.5 * np.sin(2 * np.pi * f2 * tp) * np.exp(-tp / 0.003)
        k = 0
        while k / rate < d:
            place(croak, ring, n_of(k / rate, SRB), win_env(100, 0.3, 1)[int(99 * k / rate / d)] + 0.1)
            k += 1
        place(buf, croak, n_of(tf, SRB), a, circular=True)
        if rng.random() < 0.3:  # a peeper answers
            tq = tax(0.12, SRB)
            pe = osc(2600 + 700 * tq / 0.12, SRB) * win_env(len(tq), 0.6, 1)
            place(buf, pe, n_of(tf + 0.4, SRB), 0.15, circular=True)
    return buf + circular_convolve(buf, reverb_ir(rng, 0.7, SRB, damp=3000)) * 0.3


def fire(rng, secs, rate=18.0):
    n = n_of(secs, SRB)
    t = np.arange(n) / SRB
    dens = 0.3 + periodic_mod(t, secs, rng, ((3, 1), (7, 0.7), (17, 0.5))) ** 2
    buf = np.zeros(n)
    k = int(rate * secs)
    for _ in range(k):
        at = rng.integers(0, n)
        if rng.random() > dens[at] / 1.3:
            continue
        tau = rng.uniform(0.0006, 0.002)
        g = rng.standard_normal(n_of(tau * 6, SRB)) * np.exp(-tax(tau * 6, SRB) / tau)
        place(buf, g, at, rng.uniform(0.1, 1) ** 2, circular=True)
    for _ in range(int(secs / 6)):  # pops
        g = rng.standard_normal(n_of(0.02, SRB)) * np.exp(-tax(0.02, SRB) / 0.004)
        place(buf, g, rng.integers(0, n), 2.5, circular=True)
    crack = bp(buf, 900, 7000, SRB)
    roar = noise_loop(rng, secs, lambda f, tt: band_mask(f, 180, 0.9))
    flick = 0.5 + periodic_mod(t, secs, rng, ((5, 1), (11, 0.8), (23, 0.6), (41, 0.4)))
    return crack / rms(crack) + roar * flick / rms(roar) * 0.35


def one_shots(rng, secs, make, mean_gap, min_gap=0.5, room=None, gain=(0.4, 1.0)):
    """Generic sparse events (44.1 kHz maker, downsampled), placed on the circle."""
    n = n_of(secs, SRB)
    buf = np.zeros(n)
    for te in times(rng, secs, mean_gap, min_gap):
        ev = down(make(rng))
        place(buf, ev / (rms(ev) + 1e-12), n_of(te, SRB), rng.uniform(*gain), circular=True)
    if room:
        rt, wet, damp = room
        buf = buf + circular_convolve(buf, reverb_ir(rng, rt, SRB, predelay=0.02, damp=damp)) * wet
    return buf


def drip(rng):
    d = rng.uniform(0.03, 0.05)
    t = fx.tax(0.12)
    f0 = rng.uniform(1100, 2600)
    f = f0 * (1 + 0.9 * np.clip(t / d, 0, 1))
    return osc(f) * ar_env(t, 0.001, d / 2.5) + fx.noise_burst(rng, 0.12, 2000, 8000, 0.001) * 0.3


def distant_creak(rng):
    d = rng.uniform(0.6, 1.3)
    r0, r1 = rng.uniform(12, 25), rng.uniform(35, 70)
    y = fx.creak(rng, d, [(0, r0), (d * 0.4, r1), (d, r0 * 1.3)], f_res=(rng.uniform(250, 400), rng.uniform(700, 900), 1500),
                 amp_pts=[(0, 0), (0.1, 1), (d * 0.8, 0.7), (d, 0)])
    return lp(y, 2500)


def pebbles(rng):
    d = rng.uniform(0.4, 1.0)
    t = fx.tax(d)
    return fx.crackle(rng, d, 60 * d, 1500, 7000, 0.002, env=np.exp(-t / (d / 3)))


def clink(rng):
    """A far pick or hammer on stone: a short run of metal tinks."""
    out = np.zeros(fx.n_of(4.0))
    k = rng.integers(2, 6)
    f0 = rng.uniform(1800, 2600)
    gap = rng.uniform(0.6, 1.0)
    for i in range(k):
        t = fx.tax(0.4)
        tk = modal(t, [(f0, 1, 0.08), (f0 * 2.4, 0.4, 0.04), (f0 * 3.9, 0.2, 0.02)], rng)
        tk += fx.noise_burst(rng, 0.4, 1000, 6000, 0.004) * 0.6
        place(out, tk, fx.n_of(i * gap * rng.uniform(0.9, 1.1)))
    out = lp(out, 4500)
    # the quarry wall answers a beat later
    echo = np.zeros_like(out)
    place(echo, out, fx.n_of(0.32))
    return out + lp(echo, 2500) * 0.35


def rumble(rng):
    d = rng.uniform(2.0, 3.5)
    t = fx.tax(d)
    y = fx.body_thud(rng, d, 48, 30, d / 3, drop_tau=0.5) * ar_env(t, 0.4, d / 3)
    y += lp(rng.standard_normal(len(t)), 150) * ar_env(t, 0.5, d / 3) * 20
    return y



def ember(rng):
    d = rng.uniform(0.3, 0.8)
    t = fx.tax(d)
    return fx.crackle(rng, d, 80, 800, 6000, 0.001, env=np.exp(-t / (d / 2)))


# --- the beds ---------------------------------------------------------------

def mix(layers):
    """layers: [(array, db)] or [(array, db, "peak")] -> sum.

    A layer is set to an RMS of db dBFS, or for sparse clicky layers (crackle,
    pebbles), whose RMS says little about how loud they seem, to a peak of db.
    """
    out = 0
    for x, db, *how in layers:
        out = out + (x * 10 ** (db / 20) / np.max(np.abs(x)) if how == ["peak"] else at_db(x, db))
    return out


def bed_village(rng, secs):
    w, g = wind(rng, secs, base=280, spread=300, rumble=0.2, hiss=0.05)
    return mix([(w, -30), (fire(rng, secs), -13, "peak"), (birds(rng, secs, dict(robin=3, tit=2, dove=2), 4.0), -33),
                (one_shots(rng, secs, clink, 12.0, 6.0, room=(1.0, 0.4, 3000), gain=(0.4, 0.7)), -42)])


def bed_meadow(rng, secs):
    w, g = wind(rng, secs, base=420, spread=500, rumble=0.15, hiss=0.12)
    return mix([(w, -29), (leaves(rng, secs, g), -38), (crickets(rng, secs, 4), -32),
                (birds(rng, secs, dict(lark=4, dove=1, hawk=0.4), 4.5, near=(0.25, 0.8)), -32)])


def bed_forest(rng, secs):
    w, g = wind(rng, secs, base=260, spread=380, rumble=0.25, hiss=0.05)
    return mix([(w, -31), (leaves(rng, secs, g), -34),
                (birds(rng, secs, dict(robin=4, tit=3, cuckoo=1, woodpecker=0.8), 1.9, room=1.2), -30)])


def bed_marsh(rng, secs):
    w, g = wind(rng, secs, base=300, spread=250, rumble=0.2, hiss=0.04)
    return mix([(w, -34), (water(rng, secs), -31), (frogs(rng, secs), -31.5),
                (birds(rng, secs, dict(warbler=3), 5.0, near=(0.3, 0.8)), -35), (crickets(rng, secs, 2), -40)])


def bed_quarry(rng, secs):
    w, g = wind(rng, secs, base=450, spread=600, rumble=0.25, hiss=0.2)
    return mix([(w, -28), (one_shots(rng, secs, clink, 7.0, 3.5, room=(1.4, 0.5, 3500)), -36),
                (one_shots(rng, secs, pebbles, 6.0, 2.0, room=(0.8, 0.3, 4000)), -17, "peak"),
                (birds(rng, secs, dict(wren=2, crow=1), 7.0, near=(0.3, 0.8)), -36)])


def bed_ruins(rng, secs):
    w, g = wind(rng, secs, base=330, spread=420, rumble=0.35, hiss=0.08, whistle=((520, 3.0), (780, 1.8), (1170, 0.8)))
    return mix([(w, -27), (one_shots(rng, secs, distant_creak, 6.5, 3.0, room=(1.8, 0.6, 2500)), -37),
                (one_shots(rng, secs, pebbles, 9.0, 3.0, room=(1.2, 0.4, 3000), gain=(0.3, 0.7)), -21, "peak"),
                (birds(rng, secs, dict(crow=2, wren=1), 10.0, near=(0.2, 0.6), room=1.5), -38)])


def bed_ashlands(rng, secs):
    w, g = wind(rng, secs, base=200, spread=350, width=1.3, rumble=0.6, hiss=0.25,
                comps=((1, 0.8), (2, 0.6), (3, 0.6), (4, 0.5), (7, 0.3)))
    return mix([(w, -27), (one_shots(rng, secs, rumble, 12.0, 8.0), -34),
                (one_shots(rng, secs, ember, 2.5, 0.8, gain=(0.2, 1.0)), -16, "peak"),
                (birds(rng, secs, dict(crow=3, hawk=1), 14.0, near=(0.2, 0.5), room=1.5), -38)])


def bed_tower(rng, secs):
    hollow, g = wind(rng, secs, base=180, spread=160, width=0.6, rumble=0.4, hiss=0.0, whistle=((240, 1.5), (365, 0.8)),
                     comps=((1, 1.0), (2, 0.5), (3, 0.3)))
    drips = one_shots(rng, secs, drip, 2.2, 0.7, room=(2.8, 1.6, 2500), gain=(0.3, 1.0))
    # one leak that drips steadily from the same place
    leak = np.zeros(n_of(secs, SRB))
    tl, period, f = 0.37, secs / round(secs / 2.9), rng.uniform(1500, 1700)
    sub = np.random.default_rng(rng.integers(1 << 30))
    while tl < secs:
        ev = down(drip(np.random.default_rng(7)))
        place(leak, ev, n_of(tl + sub.uniform(-0.05, 0.05), SRB), sub.uniform(0.8, 1.0), circular=True)
        tl += period
    leak = leak + circular_convolve(leak, reverb_ir(rng, 2.8, SRB, predelay=0.03, damp=2500)) * 1.6
    dr = drone(rng, secs)
    dr = dr + circular_convolve(dr, reverb_ir(rng, 2.5, SRB, damp=1500)) * 0.4
    return mix([(dr, -31), (hollow, -32), (drips, -35), (leak, -37)])


BEDS = {
    "village": (32.0, bed_village, "gentle wind, soft fire crackle, a few birds, a far smith"),
    "meadow": (30.0, bed_meadow, "open wind in grass, crickets, larks, a dove, a rare hawk"),
    "forest": (34.0, bed_forest, "wind in leaves, many birds, a cuckoo, a woodpecker"),
    "marsh": (30.0, bed_marsh, "water lapping and bubbles, croaking frogs, reed warblers, low wind"),
    "quarry": (28.0, bed_quarry, "bright open wind, far pick clinks with a wall echo, pebble trickles, wrens, a crow"),
    "ruins": (32.0, bed_ruins, "hollow singing wind, distant creaks, settling stones, a crow"),
    "ashlands": (30.0, bed_ashlands, "dry hot wind, deep far rumbles, ember crackle, a lone crow and hawk"),
    "tower": (36.0, bed_tower, "hollow low drone and room tone, echoing drips, a steady leak"),
}


# --- the lands of 23 Dec and after (each had borrowed one of the eight above) ----------------

def bubbling(rng):
    """One plop of a wet place: a short rising tone."""
    d = rng.uniform(0.05, 0.12)
    t = fx.tax(0.2)
    return osc(rng.uniform(220, 520) * (1 + 1.1 * np.clip(t / d, 0, 1))) * ar_env(t, 0.004, d / 2)


def gull(rng):
    """Two to five falling cries, each a harsh one."""
    parts = []
    for _ in range(rng.integers(2, 6)):
        f = rng.uniform(1250, 1500)
        n = bird_note(rng, rng.uniform(0.2, 0.34), [(0, f * 0.8), (0.2, f * 1.25), (1, f * 0.75)], 45, 60, harm=0.8, att=0.12)
        parts.append((rng.uniform(0.06, 0.16), n))
    return seq(parts)


def curlew(rng):
    """The moor's own bird: slow rising whistles that run into a bubbling trill."""
    parts = []
    f = rng.uniform(1300, 1500)
    for i in range(rng.integers(2, 4)):
        parts.append((0.12, bird_note(rng, 0.42, [(0, f), (0.6, f * 1.15), (1, f * 1.6)], harm=0.2, att=0.4)))
    for i in range(rng.integers(6, 12)):
        parts.append((0.015, bird_note(rng, 0.085, [(0, f * 1.35), (0.5, f * 1.75), (1, f * 1.4)], harm=0.15)))
    return seq(parts)


def grouse(rng):
    """Go-back, go-back, go-back-back-back."""
    parts = []
    gap = 0.14
    for i in range(rng.integers(6, 11)):
        parts.append((gap, caw(rng, 0.09) * 0.7))
        gap *= 0.88
    return lp(seq(parts), 1800, SRB)


def sheep(rng):
    d = rng.uniform(0.5, 0.9)
    t = tax(d, SRB)
    f = rng.uniform(210, 330) * (1 + 0.05 * np.sin(2 * np.pi * 8.5 * t) - 0.12 * t / d)
    ph = 2 * np.pi * np.cumsum(f) / SRB
    y = sum(np.sin(k * ph) / k ** 0.6 for k in range(1, 16))
    return (bp(y, 500, 1100, SRB) + 0.6 * bp(y, 1500, 2400, SRB)) * (0.7 + 0.3 * np.sin(2 * np.pi * 8.5 * t)) * win_env(len(t), 0.2, 0.8)


def tawny(rng):
    """An owl: hoo, a wait, then hu-hooo."""
    f = rng.uniform(340, 400)
    return seq([(0, bird_note(rng, 0.45, [(0, f), (1, f * 0.95)], harm=0.1)),
                (0.8, bird_note(rng, 0.12, [(0, f), (1, f)], harm=0.1)),
                (0.08, bird_note(rng, 0.8, [(0, f * 1.02), (1, f * 0.92)], 11, 8, harm=0.1, att=0.2))])


SPECIES.update(gull=gull, curlew=curlew, grouse=grouse, sheep=sheep, tawny=tawny)


def beck(rng, secs, centre=900):
    """Running water: a bright steady rush, never still, with small bubbles all through it."""
    n = n_of(secs, SRB)
    t = np.arange(n) / SRB
    rush = noise_loop(rng, secs, lambda f, tt: band_mask(f, centre, 0.9) + 0.4 * band_mask(f, centre * 3.2, 0.6), 1024)
    rush = rush * (0.75 + 0.25 * periodic_mod(t, secs, rng, ((5, 1), (9, 0.8), (17, 0.6), (31, 0.5))))
    bub = np.zeros(n)
    for _ in range(int(secs * 14)):
        d = rng.uniform(0.015, 0.045)
        tt = tax(d, SRB)
        b = osc(rng.uniform(600, 2200) * (1 + 0.6 * tt / d), SRB) * win_env(len(tt), 0.2, 1)
        place(bub, b, rng.integers(0, n), rng.uniform(0.1, 1) ** 2, circular=True)
    return rush / rms(rush) + bub / rms(bub) * 0.45


def swell(rng, secs, waves=4):
    """The sea against a hull or a quay: whole slow waves to the loop, each drawing back with a hiss."""
    n = n_of(secs, SRB)
    env, hiss = np.zeros(n), np.zeros(n)
    for i in range(waves):
        at = (i + rng.uniform(-0.12, 0.12)) * secs / waves
        place(env, win_env(n_of(secs / waves * 1.3, SRB), 0.45, 1.3) * rng.uniform(0.7, 1), n_of(at % secs, SRB), circular=True)
        place(hiss, win_env(n_of(secs / waves * 0.8, SRB), 0.2, 1.6), n_of((at + secs / waves * 0.6) % secs, SRB), circular=True)
    low = noise_loop(rng, secs, lambda f, tt: band_mask(f, 210, 1.1))
    top = noise_loop(rng, secs, lambda f, tt: band_mask(f, 3000, 0.9), 1024)
    y = low / rms(low) * (0.25 + env) + top / rms(top) * (0.03 + 0.3 * hiss)
    return y


def chimes(rng):
    """A paper-and-bronze wind chime: a few small notes of one scale."""
    out = np.zeros(fx.n_of(3.0))
    at = 0.0
    for _ in range(rng.integers(2, 6)):
        f = 880 * 2 ** (rng.choice([0, 3, 5, 7, 10, 12]) / 12)
        t = fx.tax(1.6)
        place(out, modal(t, [(f, 1, 0.5), (f * 2.76, 0.3, 0.2), (f * 5.4, 0.1, 0.08)], rng, detune_hz=1.5), fx.n_of(at), rng.uniform(0.3, 1))
        at += rng.uniform(0.08, 0.35)
    return out


def far_bell(rng):
    return lp(fx.bell(rng, 0, 2.4), 1600)


def far_gong(rng):
    t = fx.tax(4.0)
    y = modal(t, [(92, 1, 1.6), (138, 0.6, 1.2), (221, 0.4, 0.9), (347, 0.2, 0.6)], rng, detune_hz=0.8)
    return y * np.clip(t / 0.03, 0, 1)


def loom(rng):
    """A mill at work behind a wall: clack-clack, clack-clack."""
    out = np.zeros(fx.n_of(3.2))
    for i in range(8):
        for off, a in ((0, 1.0), (0.13, 0.6)):
            t = fx.tax(0.1)
            place(out, modal(t, [(310, 1, 0.02), (820, 0.5, 0.012)], rng), fx.n_of(i * 0.4 + off), a)
    return lp(out, 1800)


def singing_stone(rng):
    """Wind across a hole in the rock: one low hollow note that swells and goes."""
    d = rng.uniform(1.8, 3.2)
    n = fx.n_of(d)
    f = rng.choice([196.0, 233.1, 293.7])
    y = shaped_noise(n, rng, lambda ff, tt: band_mask(ff, f, 0.03) + 0.4 * band_mask(ff, f * 2.02, 0.03), nperseg=4096)
    return y * win_env(n, 0.45, 1.3)


def bed_spa(rng, secs):
    w, g = wind(rng, secs, base=260, spread=250, rumble=0.12, hiss=0.04)
    return mix([(w, -34), (beck(rng, secs, 1100), -33), (one_shots(rng, secs, chimes, 5.0, 2.0, room=(1.2, 0.3, 5000)), -36),
                (birds(rng, secs, dict(robin=3, tit=2, dove=2), 4.0), -34), (one_shots(rng, secs, far_bell, 22.0, 14.0), -40)])


def bed_dale(rng, secs):
    w, g = wind(rng, secs, base=380, spread=420, rumble=0.15, hiss=0.08)
    return mix([(w, -31), (beck(rng, secs, 800), -36), (birds(rng, secs, dict(lark=3, sheep=3, curlew=1), 3.4, near=(0.2, 0.7)), -31),
                (leaves(rng, secs, g), -41)])


def bed_moor(rng, secs):
    w, g = wind(rng, secs, base=340, spread=620, width=1.2, rumble=0.4, hiss=0.22, comps=((1, 1.0), (2, 0.6), (3, 0.6), (5, 0.4)))
    return mix([(w, -27), (birds(rng, secs, dict(curlew=3, grouse=2), 5.5, near=(0.2, 0.7), room=1.4), -33)])


def bed_strid(rng, secs):
    w, g = wind(rng, secs, base=240, spread=300, rumble=0.25, hiss=0.03)
    roar = noise_loop(rng, secs, lambda f, tt: band_mask(f, 170, 0.9) + 0.35 * band_mask(f, 480, 0.7))
    return mix([(roar, -30), (beck(rng, secs, 700), -31), (leaves(rng, secs, g), -39),
                (birds(rng, secs, dict(wren=2, robin=2, woodpecker=0.6), 4.0, room=1.4), -34),
                (one_shots(rng, secs, far_bell, 20.0, 12.0, room=(2.0, 0.5, 2500)), -39)])


def bed_brim(rng, secs):
    w, g = wind(rng, secs, base=420, spread=700, rumble=0.35, hiss=0.15, whistle=((392, 2.0), (587, 1.4)))
    return mix([(w, -28), (one_shots(rng, secs, singing_stone, 5.5, 2.5, room=(1.8, 0.6, 3000)), -33),
                (one_shots(rng, secs, pebbles, 8.0, 3.0, room=(1.6, 0.5, 3500)), -20, "peak"),
                (birds(rng, secs, dict(hawk=2, crow=1), 9.0, near=(0.2, 0.6), room=1.8), -36)])


def bed_cove(rng, secs):
    w, g = wind(rng, secs, base=300, spread=350, rumble=0.25, hiss=0.06, whistle=((330, 1.0),))
    return mix([(w, -32), (beck(rng, secs, 1300), -35), (one_shots(rng, secs, drip, 1.8, 0.4, room=(2.2, 1.2, 3500)), -36),
                (birds(rng, secs, dict(wren=2, crow=1, dove=1), 6.0, near=(0.2, 0.7), room=2.0), -34)])


def bed_edge(rng, secs):
    w, g = wind(rng, secs, base=230, spread=280, width=0.9, rumble=0.45, hiss=0.05, whistle=((294, 1.6), (440, 0.9)),
                comps=((1, 1.0), (2, 0.6), (3, 0.4)))
    return mix([(w, -28), (one_shots(rng, secs, distant_creak, 8.0, 4.0, room=(1.6, 0.6, 2200)), -38),
                (one_shots(rng, secs, far_bell, 17.0, 11.0, room=(2.5, 0.6, 2000)), -37),
                (birds(rng, secs, dict(crow=3, tawny=1), 8.0, near=(0.15, 0.5), room=1.8), -35)])


def bed_nab(rng, secs):
    w, g = wind(rng, secs, base=520, spread=650, rumble=0.2, hiss=0.25, comps=((1, 0.6), (2, 0.8), (3, 0.7), (5, 0.6), (8, 0.3)))
    return mix([(w, -28), (birds(rng, secs, dict(sheep=5, lark=2, crow=0.6), 3.0, near=(0.15, 0.7)), -32)])


def bed_sea(rng, secs):
    w, g = wind(rng, secs, base=480, spread=500, rumble=0.2, hiss=0.15)
    return mix([(swell(rng, secs), -28), (w, -33), (birds(rng, secs, dict(gull=1), 5.0, near=(0.2, 0.8)), -34),
                (one_shots(rng, secs, distant_creak, 6.0, 3.0, gain=(0.5, 1.0)), -37)])


def bed_hall(rng, secs):
    hollow, g = wind(rng, secs, base=150, spread=120, width=0.6, rumble=0.4, hiss=0.0, comps=((1, 1.0), (2, 0.5)))
    dr = drone(rng, secs, (49.0, 73.4, 98.0, 146.8))
    return mix([(dr, -34), (hollow, -34), (one_shots(rng, secs, drip, 3.4, 1.2, room=(2.6, 1.4, 2800)), -37),
                (one_shots(rng, secs, far_gong, 13.0, 9.0, room=(3.0, 0.8, 2000)), -36),
                (one_shots(rng, secs, chimes, 9.0, 5.0, room=(2.8, 1.5, 3500), gain=(0.3, 0.6)), -41),
                (one_shots(rng, secs, distant_creak, 9.0, 5.0, room=(2.4, 0.9, 2000)), -39)])


def bed_night(rng, secs):
    w, g = wind(rng, secs, base=220, spread=220, rumble=0.2, hiss=0.03)
    return mix([(w, -33), (crickets(rng, secs, 5), -32), (birds(rng, secs, dict(tawny=1), 9.0, near=(0.25, 0.8), room=1.8), -31)])


BEDS.update({
    "spa": (24.0, bed_spa, "a beck through the streets, bronze wind chimes, garden birds, a far bell"),
    "dale": (24.0, bed_dale, "river valley wind, a beck, larks, sheep, now and then a curlew"),
    "moor": (24.0, bed_moor, "big open wind, curlews, grouse saying go back"),
    "strid": (24.0, bed_strid, "the river's roar in its cleft, woodland birds, the priory bell far off"),
    "brim": (24.0, bed_brim, "wind singing through holes in the rock towers, falling grit, a hawk"),
    "cove": (24.0, bed_cove, "echoing drips and a stream under a tall limestone wall, wrens"),
    "edge": (24.0, bed_edge, "low moaning wind, a creaking sign, a far bell, crows and one owl"),
    "nab": (24.0, bed_nab, "high bright wind, a great many sheep, larks"),
    "sea": (24.0, bed_sea, "slow waves drawing back, gulls, ship's timber"),
    "hall": (24.0, bed_hall, "a low hum under the hill, drips, a far gong, chimes, timber"),
    "night": (22.0, bed_night, "crickets, an owl, hardly any wind"),
})

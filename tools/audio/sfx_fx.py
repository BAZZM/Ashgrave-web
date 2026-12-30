"""Effect recipes for tools/audio/sfx.py. Each takes a numpy Generator (and a
variant number) and returns a mono float array at 44.1 kHz, unnormalised.
"""
import numpy as np

from sfx_dsp import (SR, tax, n_of, osc, ar_env, win_env, modal, lp, hp, bp,
                     shaped_noise, band_mask, interp_curve, reverb_ir, convolve,
                     place, fit, softclip, render_notes)


def noise_burst(rng, dur, lo, hi, tau, attack=0.0005):
    t = tax(dur)
    return bp(rng.standard_normal(len(t)), lo, hi) * ar_env(t, attack, tau)


def crackle(rng, dur, rate, lo=800, hi=6000, grain_tau=0.0015, amp_jitter=1.0, env=None):
    """Poisson clicks: grit, crunch, debris."""
    n = n_of(dur)
    buf = np.zeros(n)
    k = int(rate * dur)
    for _ in range(k):
        at = rng.integers(0, n)
        g = rng.standard_normal(n_of(grain_tau * 6)) * np.exp(-tax(grain_tau * 6) / grain_tau)
        a = rng.uniform(1 - amp_jitter * 0.9, 1)
        if env is not None:
            a *= env[at]
        place(buf, g, at, a)
    return bp(buf, lo, hi)


def body_thud(rng, dur, f0, f1, tau, drop_tau=0.04, onset=0.0):
    t = tax(dur)
    tt = np.maximum(t - onset, 0)
    f = f1 + (f0 - f1) * np.exp(-tt / drop_tau)
    return osc(f) * ar_env(tt, 0.002, tau) * (t >= onset)


def blade_partials(rng, f0, scale_tau=1.0, bright=1.0):
    """Inharmonic partials of a struck blade (free-bar ratios plus plate-like extras)."""
    ratios = [1.0, 2.756, 5.404, 8.933, 13.34]
    extra = rng.uniform(1.4, 1.9), rng.uniform(3.3, 4.1), rng.uniform(6.2, 7.4)
    out = []
    for i, r in enumerate(ratios):
        f = f0 * r * rng.uniform(0.985, 1.015)
        if f > 15000:
            continue
        out.append((f, (0.9 ** i) * (1.0 if i < 2 else bright), scale_tau * 0.55 / (1 + 0.9 * i)))
    for r in extra:
        out.append((f0 * r, 0.35 * bright, scale_tau * 0.18))
    return out


# --- combat ----------------------------------------------------------------

def whoosh(rng, v, dur=0.28, f_lo=500, f_hi=2400, peak=0.5, width=0.7, tone=0.12):
    n = n_of(dur)
    pk = peak + rng.uniform(-0.08, 0.08)
    f_lo *= rng.uniform(0.85, 1.2)
    f_hi *= rng.uniform(0.8, 1.25)

    def fc(t):
        x = np.clip(t / dur, 0, 1)
        # rises to the pass, then drops past it: a doppler-like centre curve
        up = f_lo + (f_hi - f_lo) * np.sin(0.5 * np.pi * np.clip(x / pk, 0, 1)) ** 2
        down = f_hi - (f_hi - f_lo * 0.7) * np.clip((x - pk) / (1 - pk), 0, 1) ** 0.7
        return np.where(x < pk, up, down)

    def amp(t):
        x = np.clip(t / dur, 0, 1)
        a = np.where(x < pk, (x / pk) ** 2.2, np.exp(-((x - pk) / (1 - pk)) * 3.5))
        return a * (t >= 0) * (t <= dur)

    y = shaped_noise(n, rng, lambda f, t: amp(t) * (band_mask(f, fc(t), width) + 0.15 * band_mask(f, fc(t) * 2.2, 0.5)))
    t = tax(dur)
    whistle = osc(fc(t) * 0.5) * amp(t) ** 1.5 * tone
    return y / (np.max(np.abs(y)) + 1e-9) + whistle


def clang(rng, v, dur=0.70, f0=None, ring=1.0, bright=1.0):
    t = tax(dur)
    f0 = f0 or [560, 640, 505, 700][v % 4] * rng.uniform(0.97, 1.03)
    parts = blade_partials(rng, f0, ring, bright)
    # a second, quieter blade answers (two swords meet)
    parts2 = blade_partials(rng, f0 * rng.uniform(1.22, 1.4), ring * 0.6, bright)
    y = modal(t, parts, rng, drop=0.012, drop_tau=0.04, detune_hz=2.2)
    y += 0.5 * modal(t, parts2, rng, drop=0.01, drop_tau=0.03, detune_hz=1.5, onset=0.003)
    y = y / np.max(np.abs(y))
    hit = hp(noise_burst(rng, dur, 2000, 12000, 0.004), 1500) * 1.2
    scrape = noise_burst(rng, dur, 3000, 9000, 0.05) * 0.12 * ar_env(t, 0.01, 0.06)
    thud = body_thud(rng, dur, 260, 160, 0.03) * 0.35
    return y * ar_env(t, 0.0008, 10.0) + hit + scrape + thud


def hit(rng, v, dur=0.25):
    t = tax(dur)
    f0 = [130, 115, 145, 122][v % 4] * rng.uniform(0.95, 1.05)
    thud = body_thud(rng, dur, f0, f0 * 0.42, 0.085, drop_tau=0.035)
    flesh = noise_burst(rng, dur, 180, 900, 0.045) * 0.9
    crack = noise_burst(rng, dur, 1200, 4500, 0.012) * 0.75
    slap = hp(noise_burst(rng, dur, 3000, 10000, 0.004), 2500) * 0.35
    y = thud * 1.0 + flesh + crack + slap
    return softclip(y * 1.6, 1.4)


def block(rng, v, dur=0.30):
    t = tax(dur)
    f = [190, 225, 170, 210][v % 4] * rng.uniform(0.95, 1.05)
    parts = [(f, 1.0, 0.035), (f * 2.31, 0.6, 0.022), (f * 3.7, 0.4, 0.015), (f * 5.2, 0.2, 0.01)]
    body = modal(t, parts, rng, drop=0.03, drop_tau=0.02)
    thump = body_thud(rng, dur, 110, 70, 0.05) * 0.8
    knock = lp(noise_burst(rng, dur, 150, 2200, 0.018), 1800) * 1.1
    grit = noise_burst(rng, dur, 1500, 4000, 0.006) * 0.25
    y = body * 0.8 + thump + knock + grit
    return lp(y, 2600, order=2)


def vocal(rng, dur, f0_pts, vowel_pts, amp_pts, breath=0.25, fry=0.0, jitter=0.02):
    """Additive formant voice: harmonics weighted by a time-varying formant envelope.

    vowel_pts: [(time, (F1, F2, F3))]. Returns a dry voice.
    """
    t = tax(dur)
    f0 = interp_curve(t, f0_pts)
    j = lp(rng.standard_normal(len(t)), 25) * 6
    f0 = f0 * (1 + jitter * j / max(1e-9, np.std(j)) * 0.3)
    fm = np.array([interp_curve(t, [(p[0], p[1][i]) for p in vowel_pts]) for i in range(3)])
    bws = (90, 120, 180)
    gains = (1.0, 0.55, 0.25)
    out = np.zeros_like(t)
    ph = np.cumsum(f0) / SR * 2 * np.pi
    for k in range(1, 40):
        fk = k * f0
        if np.min(fk) > 6000:
            break
        envk = np.zeros_like(t)
        for i in range(3):
            envk += gains[i] / (1 + ((fk - fm[i]) / bws[i]) ** 2)
        envk *= (1.0 / k) ** 0.6
        out += np.sin(k * ph + rng.uniform(0, 6.28)) * envk * (fk < 7000)
    if fry:
        # irregular glottal pulses at the start: vocal fry / strain
        # every other glottal pulse weaker: a strained, creaky edge, kept smooth
        out *= 1 + fry * 0.5 * np.sin(ph * 0.5) ** 3
    a = interp_curve(t, amp_pts)
    noise = shaped_noise(len(t), rng, lambda f, tt: sum(
        g * band_mask(f, np.interp(tt, t, fm[i]), 0.35) for i, g in enumerate(gains)))
    out = out / (np.max(np.abs(out)) + 1e-9) + breath * noise / (np.max(np.abs(noise)) + 1e-9)
    return out * a


def hurt(rng, v, dur=0.40):
    if v == 0:  # "hnh-ugh": a short catch then a falling open grunt
        f0 = [(0, 150), (0.05, 165), (0.18, 128), (0.4, 92)]
        vw = [(0, (420, 1000, 2400)), (0.07, (560, 1050, 2450)), (0.2, (700, 1150, 2500)), (0.4, (620, 1050, 2450))]
        am = [(0, 0), (0.015, 0.7), (0.05, 0.45), (0.08, 1.0), (0.22, 0.7), (0.38, 0.0), (0.4, 0)]
    else:  # sharp "agh", higher and shorter
        f0 = [(0, 190), (0.04, 205), (0.14, 170), (0.4, 115)]
        vw = [(0, (650, 1250, 2500)), (0.12, (760, 1250, 2550)), (0.4, (600, 1100, 2450))]
        am = [(0, 0), (0.012, 1.0), (0.12, 0.8), (0.3, 0.2), (0.36, 0.0), (0.4, 0)]
    voice = vocal(rng, dur, f0, vw, am, breath=0.35, fry=0.6, jitter=0.04)
    t = tax(dur)
    chest = body_thud(rng, dur, 95, 60, 0.05) * 0.25
    return softclip(voice * 1.3, 1.2) + chest * (t < 0.2)


def tell(rng, v, dur=0.18):
    t = tax(dur)
    glide = 1 + 0.06 * (1 - np.exp(-t / 0.03))
    y = (osc(3150 * glide) * 1.0 + osc(4730 * glide, phase=1) * 0.6 + osc(6620 * glide, phase=2) * 0.35
         + osc(3165 * glide, phase=0.5) * 0.5) * ar_env(t, 0.004, 0.05)
    sparkle = hp(noise_burst(rng, dur, 5000, 14000, 0.012), 4500) * 0.3 * ar_env(t, 0.006, 0.03)
    return y + sparkle


def taiko(dur, key=45, vel=120, prog=116, at=0.0, font=None):
    from sfx_dsp import SF_MUSESCORE
    return render_notes([(at, min(dur, 1.0), prog, key, vel)], dur, font=font or SF_MUSESCORE)


def impact(rng, dur, sub=(70, 28, 0.35), crunch=0.7, metal=0.5, metal_f0=320, metal_ring=2.0, taiko_key=41, taiko_gain=1.0, room=0.25):
    """Heavy layered impact: sub drop, crunch, metal tail, taiko body, small room."""
    t = tax(dur)
    s = body_thud(rng, dur, sub[0], sub[1], sub[2], drop_tau=0.12)
    cr_env = ar_env(t, 0.001, 0.06)
    cr = crackle(rng, dur, 900, 400, 5000, 0.002, env=cr_env) * crunch
    cr = softclip(cr / (np.max(np.abs(cr)) + 1e-9) * 2.5, 2.0) * crunch * cr_env
    crack = noise_burst(rng, dur, 600, 6000, 0.02) * 0.8
    m = modal(t, blade_partials(rng, metal_f0, metal_ring, 0.6), rng, drop=0.02, drop_tau=0.06, detune_hz=1.8)
    m = lp(m / (np.max(np.abs(m)) + 1e-9), 6000) * metal
    tk = taiko(dur, key=taiko_key)
    tk = tk / (np.max(np.abs(tk)) + 1e-9) * taiko_gain
    dry = s * 1.1 + cr + crack + m + tk * 0.9
    wet = convolve(dry, reverb_ir(rng, 1.2, predelay=0.012, damp=3000))
    return dry + wet * room


def posture_break(rng, v, dur=0.90):
    y = impact(rng, dur, sub=(85, 32, 0.32), crunch=0.8, metal=0.55, metal_f0=430, metal_ring=1.4, taiko_key=45)
    # the guard shattering: a short bright clang on top
    y += clang(rng, 0, dur, f0=780, ring=0.5) * 0.25
    return y


def finish(rng, v, dur=1.60):
    t = tax(dur)
    pre = whoosh(rng, 0, 0.22, 300, 1500, peak=0.85) * 0.5
    body = np.zeros(len(t))
    place(body, pre, 0)
    at = n_of(0.18)
    imp = impact(rng, dur - 0.18, sub=(70, 26, 0.55), crunch=1.0, metal=0.6, metal_f0=290, metal_ring=3.0,
                 taiko_key=38, taiko_gain=1.2, room=0.4)
    place(body, imp, at)
    timp = render_notes([(0.18, 1.2, 47, 38, 127)], dur)
    body += timp / (np.max(np.abs(timp)) + 1e-9) * 0.5
    return body


# --- movement ---------------------------------------------------------------

def step(rng, v, surface, dur=0.16):
    t = tax(dur)
    # heel then toe, a few ms apart; each variant shifts weight and timing
    gap = rng.uniform(0.018, 0.045)
    heel_a, toe_a = rng.uniform(0.7, 1.0), rng.uniform(0.35, 0.7)
    y = np.zeros(len(t))
    for when, a in ((0.0, heel_a), (gap, toe_a)):
        e = np.zeros(len(t))
        tt = np.maximum(t - when, 0)
        live = t >= when
        if surface == "dirt":
            grit = crackle(rng, dur, 1400, 500, 4000, 0.0012, env=ar_env(tt, 0.004, 0.03) * live)
            e = grit / (np.max(np.abs(grit)) + 1e-9) * 1.0 + body_thud(rng, dur, 90, 60, 0.025, onset=when) * 0.45
            e += lp(noise_burst(rng, dur, 200, 1500, 0.025), 1400) * live * 0.4
        elif surface == "grass":
            fc = 3800 * rng.uniform(0.8, 1.2)
            sw = shaped_noise(len(t), rng, lambda f, tq: band_mask(f, fc, 0.9) * np.ones_like(tq))
            flutter = 1 + 0.6 * np.sin(2 * np.pi * rng.uniform(40, 70) * t + rng.uniform(0, 6))
            sw = sw / (np.max(np.abs(sw)) + 1e-9) * ar_env(tt, 0.012, 0.045) * live * flutter
            e = sw * 0.8 + body_thud(rng, dur, 80, 55, 0.025, onset=when) * 0.4
        elif surface == "stone":
            click = hp(noise_burst(rng, dur, 2500, 12000, 0.0025), 2000) * live
            click = np.roll(click, n_of(when)) if when else click
            ring = modal(t, [(rng.uniform(1700, 2100), 0.5, 0.012), (rng.uniform(2800, 3300), 0.35, 0.009),
                             (rng.uniform(4000, 4600), 0.25, 0.006)], rng, onset=when)
            e = click * 1.6 + ring * 0.9 + body_thud(rng, dur, 140, 90, 0.012, onset=when) * 0.2
            e += crackle(rng, dur, 300, 2000, 8000, 0.0008, env=ar_env(tt, 0.002, 0.02) * live) * 0.6
        elif surface == "wood":
            f = rng.uniform(190, 240)
            e = modal(t, [(f, 1.0, 0.05), (f * 2.45, 0.55, 0.03), (f * 4.1, 0.3, 0.018), (f * 6.3, 0.15, 0.01)],
                      rng, drop=0.02, drop_tau=0.01, onset=when)
            knock = noise_burst(rng, dur, 300, 3000, 0.006)
            e += (np.roll(knock, n_of(when)) if when else knock) * 0.6
        y += e * a
    return y


def jump(rng, v, dur=0.30):
    scuff = crackle(rng, dur, 600, 400, 4000, 0.0012, env=ar_env(tax(dur), 0.004, 0.03))
    air = whoosh(rng, 0, dur, 350, 1300, peak=0.35, width=0.9, tone=0.0) * 0.5
    cloth = shaped_noise(n_of(dur), rng, lambda f, t: band_mask(f, 1800, 1.2) * np.exp(-((t - 0.08) / 0.05) ** 2))
    return scuff * 0.8 + air + cloth / (np.max(np.abs(cloth)) + 1e-9) * 0.4 + body_thud(rng, dur, 90, 60, 0.03) * 0.5


def land(rng, v, dur=0.30, heavy=False):
    t = tax(dur)
    th = body_thud(rng, dur, 110 if not heavy else 90, 45 if not heavy else 30, 0.07 if not heavy else 0.16)
    grit = crackle(rng, dur, 1500 if heavy else 900, 300, 5000, 0.0015, env=ar_env(t, 0.003, 0.06 if heavy else 0.035))
    grit = grit / (np.max(np.abs(grit)) + 1e-9)
    dust = lp(noise_burst(rng, dur, 150, 2000, 0.08 if heavy else 0.04), 1500)
    y = th * 1.2 + grit * 0.5 + dust * 0.6
    if heavy:
        tk = taiko(dur, key=41, vel=110)
        y += tk / (np.max(np.abs(tk)) + 1e-9) * 0.7
        y += crackle(rng, dur, 120, 1500, 6000, 0.002, env=np.clip((t - 0.05) / 0.05, 0, 1) * np.exp(-t / 0.2)) * 0.6
    return y


def dash(rng, v, dur=0.35):
    w = whoosh(rng, 0, dur, 700, 3400, peak=0.3, width=0.55, tone=0.05)
    cloth = shaped_noise(n_of(dur), rng, lambda f, t: band_mask(f, 2200, 1.0)
                         * (1 + np.sin(2 * np.pi * 28 * t)) * np.exp(-((t - 0.1) / 0.08) ** 2))
    return w + cloth / (np.max(np.abs(cloth)) + 1e-9) * 0.35 + jump(rng, 0, dur) * 0.25


# --- UI and world -----------------------------------------------------------

def pluck(rng, f, dur, tau=0.12, bright=0.4):
    t = tax(dur)
    parts = [(f * k * (1 + 0.0007 * k * k), (1 / k) ** (1.2 - bright), tau / (1 + 0.5 * (k - 1))) for k in range(1, 7)]
    return modal(t, parts, rng) * ar_env(t, 0.002, 10)


def fm_bell(rng, f, dur, tau=0.6, index=2.0, ratio=1.4):
    t = tax(dur)
    e = ar_env(t, 0.002, tau)
    mod = np.sin(2 * np.pi * f * ratio * t) * index * np.exp(-t / (tau * 0.5))
    return np.sin(2 * np.pi * f * t + mod) * e


def ui_click(rng, v, dur=0.06):
    t = tax(dur)
    y = osc(np.full(len(t), 2100.0)) * ar_env(t, 0.0005, 0.008) + osc(np.full(len(t), 3400.0)) * 0.4 * ar_env(t, 0.0005, 0.004)
    return y + hp(noise_burst(rng, dur, 2000, 9000, 0.002), 1500) * 0.4 + body_thud(rng, dur, 300, 200, 0.01) * 0.3


def ui_open(rng, v, dur=0.25, up=True):
    notes = (392.0, 587.3) if up else (587.3, 392.0)
    y = np.zeros(n_of(dur))
    place(y, pluck(rng, notes[0], dur, 0.08), 0)
    place(y, pluck(rng, notes[1], dur - 0.06, 0.1), n_of(0.06))
    rustle = shaped_noise(n_of(dur), rng, lambda f, t: band_mask(f, 3500, 1.0) * np.exp(-((t - 0.05) / 0.04) ** 2))
    return y + rustle / (np.max(np.abs(rustle)) + 1e-9) * 0.15


def ui_close(rng, v, dur=0.20):
    return ui_open(rng, v, dur, up=False)


def coin(rng, v, dur=0.45):
    y = np.zeros(n_of(dur))
    for at, f in ((0.0, 2350.0), (0.07, 3130.0)):
        t = tax(dur - at)
        parts = [(f, 1.0, 0.16), (f * 1.53, 0.5, 0.1), (f * 2.27, 0.35, 0.07), (f * 2.9, 0.2, 0.05)]
        place(y, modal(t, parts, rng, detune_hz=3), n_of(at))
    return y + hp(noise_burst(rng, dur, 4000, 12000, 0.003), 3000) * 0.3


def pickup(rng, v, dur=0.30):
    t = tax(dur)
    f = 520 * (1 + 0.5 * (1 - np.exp(-t / 0.05)))
    y = osc(f) * ar_env(t, 0.004, 0.08) + osc(f * 2.01, phase=1) * 0.3 * ar_env(t, 0.004, 0.05)
    rustle = shaped_noise(len(t), rng, lambda ff, tt: band_mask(ff, 2500, 1.1) * np.exp(-((tt - 0.03) / 0.03) ** 2))
    return y + rustle / (np.max(np.abs(rustle)) + 1e-9) * 0.35


def craft(rng, v, dur=0.65):
    y = np.zeros(n_of(dur))
    for at, a in ((0.0, 1.0), (0.3, 0.75)):
        d = dur - at
        t = tax(d)
        f0 = 980 * rng.uniform(0.98, 1.02)
        parts = [(f0, 1.0, 0.25), (f0 * 2.41, 0.6, 0.15), (f0 * 3.88, 0.4, 0.08), (f0 * 5.1, 0.25, 0.05)]
        s = modal(t, parts, rng, drop=0.008, drop_tau=0.02, detune_hz=2) * 0.7
        s += hp(noise_burst(rng, d, 2000, 10000, 0.003), 1500) + body_thud(rng, d, 180, 110, 0.03) * 0.6
        place(y, s, n_of(at), a)
    return y


def quest(rng, v, dur=1.10):
    y = np.zeros(n_of(dur))
    for i, f in enumerate((440.0, 554.4, 659.3, 880.0)):
        at = i * 0.09
        place(y, fm_bell(rng, f, dur - at, tau=0.45, index=1.6, ratio=3.5), n_of(at), 0.8 - 0.1 * i)
    return y + convolve(y, reverb_ir(rng, 1.0, damp=5000)) * 0.25


def level_up(rng, v, dur=1.30):
    y = np.zeros(n_of(dur))
    seq = (293.7, 370.0, 440.0, 587.3, 740.0, 880.0)
    for i, f in enumerate(seq):
        at = i * 0.07
        place(y, fm_bell(rng, f, dur - at, tau=0.5, index=1.2, ratio=2.0), n_of(at), 0.7)
    t = tax(dur)
    shimmer = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 6000, 0.6) * np.clip(tt / 0.4, 0, 1) * np.exp(-np.maximum(tt - 0.4, 0) / 0.3))
    y += shimmer / (np.max(np.abs(shimmer)) + 1e-9) * 0.12
    y += osc(np.full(len(t), 146.8)) * ar_env(t, 0.05, 0.4) * 0.35
    return y + convolve(y, reverb_ir(rng, 1.0, damp=5000)) * 0.25


def creak(rng, dur, rate_pts, f_res=(420, 980, 1900), amp_pts=None):
    """Stick-slip creak: an irregular pulse train ringing a few wood resonances."""
    t = tax(dur)
    rate = interp_curve(t, rate_pts)
    ph = np.cumsum(rate) / SR
    pulses = np.zeros(len(t))
    idx = np.nonzero(np.diff(np.floor(ph)) > 0)[0]
    pulses[idx] = rng.uniform(0.5, 1.0, len(idx))
    ir_t = tax(0.03)
    ir = sum(np.sin(2 * np.pi * f * ir_t) * np.exp(-ir_t / (0.012 / (1 + i))) for i, f in enumerate(f_res))
    y = convolve(pulses, ir)
    if amp_pts:
        y *= interp_curve(t, amp_pts)
    return y


def door(rng, v, dur=1.00):
    y = creak(rng, 0.7, [(0, 18), (0.2, 45), (0.45, 30), (0.7, 60)], amp_pts=[(0, 0), (0.05, 1), (0.55, 0.8), (0.7, 0)])
    out = np.zeros(n_of(dur))
    place(out, y / (np.max(np.abs(y)) + 1e-9) * 0.5, 0)
    d = dur - 0.68
    t = tax(d)
    f = 150
    slam = modal(t, [(f, 1.0, 0.09), (f * 2.3, 0.5, 0.05), (f * 3.9, 0.3, 0.03)], rng, drop=0.02, drop_tau=0.01)
    slam += body_thud(rng, d, 90, 50, 0.08) + noise_burst(rng, d, 300, 3000, 0.01) * 0.8
    latch = modal(t, [(2600, 0.4, 0.04), (3900, 0.25, 0.03)], rng, onset=0.04)
    place(out, slam + latch, n_of(0.68))
    return out + convolve(out, reverb_ir(rng, 0.6, damp=3000)) * 0.2


# --- spells and bosses ------------------------------------------------------

def spell_fire(rng, v, dur=0.90):
    t = tax(dur)
    roar = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 200 + 1600 * np.clip(tt / 0.15, 0, 1) * np.exp(-tt / 0.5), 1.4)
                        * np.clip(tt / 0.05, 0, 1) * np.exp(-tt / 0.35))
    roar = roar / (np.max(np.abs(roar)) + 1e-9)
    flick = 1 + 0.5 * lp(rng.standard_normal(len(t)), 18) / 0.05
    roar *= np.clip(flick, 0.3, 2)
    cr = crackle(rng, dur, 260, 1200, 8000, 0.001, env=np.exp(-t / 0.4))
    ign = noise_burst(rng, dur, 300, 3000, 0.04)
    return roar * 0.9 + cr / (np.max(np.abs(cr)) + 1e-9) * 0.35 + ign * 0.5 + body_thud(rng, dur, 80, 40, 0.15) * 0.5


def spell_frost(rng, v, dur=0.90):
    t = tax(dur)
    y = np.zeros(len(t))
    for _ in range(18):
        at = rng.uniform(0, 0.45) ** 1.5
        f = rng.uniform(2200, 7000)
        d = dur - at
        place(y, modal(tax(d), [(f, 1, rng.uniform(0.05, 0.2)), (f * 2.71, 0.3, 0.04)], rng), n_of(at), rng.uniform(0.2, 0.6))
    hiss = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 7000, 0.7) * np.clip(tt / 0.05, 0, 1) * np.exp(-tt / 0.3))
    crack = crackle(rng, dur, 180, 3000, 10000, 0.0008, env=np.exp(-t / 0.15))
    y = y / (np.max(np.abs(y)) + 1e-9) + hiss / (np.max(np.abs(hiss)) + 1e-9) * 0.4 + crack / (np.max(np.abs(crack)) + 1e-9) * 0.4
    return y + convolve(y, reverb_ir(rng, 0.8, damp=8000)) * 0.15


def spell_ward(rng, v, dur=1.00):
    t = tax(dur)
    e = np.clip(t / 0.25, 0, 1) ** 1.5 * np.exp(-np.maximum(t - 0.35, 0) / 0.25)
    y = np.zeros(len(t))
    for f in (220.0, 330.0, 440.0, 554.4, 660.0):
        for d in (-1.2, 1.2):
            y += osc(np.full(len(t), f + d), phase=rng.uniform(0, 6)) / (f / 220.0)
    hum = osc(np.full(len(t), 110.0)) * 0.6
    shimmer = shaped_noise(len(t), rng, lambda f, tt: band_mask(f, 5000, 0.5))
    y = y / np.max(np.abs(y)) + hum + shimmer / (np.max(np.abs(shimmer)) + 1e-9) * 0.15
    return y * e + fm_bell(rng, 880, dur, 0.3, 1.0, 1.0) * 0.25


def spell_hush(rng, v, dur=0.90):
    t = tax(dur)
    # a breathy "shhh" that swells and is sucked away, over a low swell
    sh = shaped_noise(len(t), rng, lambda f, tt: (band_mask(f, 3200, 0.6) + 0.5 * band_mask(f, 6500, 0.5))
                      * np.clip(tt / 0.55, 0, 1) ** 2.5 * (tt < 0.62))
    sh = sh / (np.max(np.abs(sh)) + 1e-9)
    tail = np.exp(-np.maximum(t - 0.62, 0) / 0.01)
    sub = osc(interp_curve(t, [(0, 50), (0.6, 70), (0.9, 40)])) * np.clip(t / 0.55, 0, 1) ** 2 * np.exp(-np.maximum(t - 0.6, 0) / 0.08)
    pop = body_thud(rng, dur, 160, 50, 0.06, onset=0.62) * 0.6
    return sh * tail * 0.9 + sub * 0.6 + pop


def bell(rng, v, dur=2.40):
    t = tax(dur)
    # a cast church bell: hum, prime, tierce (minor third), quint, nominal and up
    f = 146.8
    ratios = [(0.5, 0.6, 2.2), (1.0, 0.8, 1.4), (1.19, 0.55, 1.0), (1.5, 0.35, 0.8), (2.0, 0.6, 0.7),
              (2.51, 0.25, 0.45), (3.0, 0.2, 0.35), (4.07, 0.12, 0.25)]
    toll = modal(t, [(f * r, a, tau) for r, a, tau in ratios], rng, detune_hz=0.7)
    strike = noise_burst(rng, dur, 800, 6000, 0.008) * 0.4
    tub = render_notes([(0, 2.0, 14, 50, 115)], dur)
    tub = tub / (np.max(np.abs(tub)) + 1e-9)
    y = toll / np.max(np.abs(toll)) + tub * 0.6 + strike
    return y + convolve(y, reverb_ir(rng, 2.0, damp=3000)) * 0.3


def leap(rng, v, dur=0.70):
    t = tax(dur)
    push = land(rng, 0, 0.3) * 0.8
    air = whoosh(rng, 0, dur, 200, 900, peak=0.6, width=0.9, tone=0.2)
    rise = osc(interp_curve(t, [(0, 60), (0.6, 140), (0.7, 150)])) * np.clip(t / 0.5, 0, 1) * np.exp(-np.maximum(t - 0.5, 0) / 0.06) * 0.4
    y = air + rise
    place(y, push, 0)
    return y


def slam(rng, v, dur=1.20):
    y = impact(rng, dur, sub=(60, 24, 0.6), crunch=1.1, metal=0.15, metal_f0=200, metal_ring=1.0,
               taiko_key=36, taiko_gain=1.3, room=0.45)
    t = tax(dur)
    debris = crackle(rng, dur, 220, 600, 6000, 0.003, env=np.clip((t - 0.08) / 0.1, 0, 1) * np.exp(-t / 0.35))
    return y + debris / (np.max(np.abs(debris)) + 1e-9) * 0.35


# --- the bow ----------------------------------------------------------------
def bow_draw(rng, v, dur=0.48):
    """Wood and string taking the load: a creak that tightens, under the hiss of the arrow along the grip."""
    y = creak(rng, dur, [(0, 26), (0.2, 48), (0.48, 95)], f_res=(310, 760, 1500), amp_pts=[(0, 0), (0.05, 0.7), (0.36, 1.0), (0.48, 0)])
    slide = noise_burst(rng, dur, 1800, 5200, 0.5, attack=0.12) * 0.12
    return y / (np.max(np.abs(y)) + 1e-9) * 0.8 + slide


def bow_loose(rng, v, dur=0.32):
    """The string slaps home, hums a moment, and the arrow is gone."""
    t = tax(dur)
    hum = pluck(rng, 118 * rng.uniform(0.96, 1.04), dur, tau=0.11, bright=0.55)
    snap = noise_burst(rng, dur, 900, 5200, 0.012) * 0.9 + body_thud(rng, dur, 190, 90, 0.035) * 0.7
    gone = whoosh(rng, v, dur=dur, f_lo=900, f_hi=3400, peak=0.28, tone=0.05) * 0.45
    return softclip(hum / (np.max(np.abs(hum)) + 1e-9) * 0.75 + snap + fit(gone, len(t)), 1.2)

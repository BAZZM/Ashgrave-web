#!/usr/bin/env python3
"""Ashgrave music, composed in code.

    python3 tools/audio/music.py            # render everything into audio/music/
    python3 tools/audio/music.py fight boss # only these tracks (manifest keeps the others)

Writes MIDI per instrument, renders each with fluidsynth and the MIT MuseScore_General soundfont
(FluidR3 as fallback), mixes in numpy (own convolution reverb, own sine sub bass, gentle bus
compression), folds the reverb tail of loops back onto the start, normalises to -18 LUFS with a
true-peak ceiling, and encodes Vorbis (.ogg) and AAC-LC (.m4a). Every melody and progression here
is original. Seeds are fixed, so a re-run gives the same files. Nothing here has been listened to:
the script prints its own analysis (loudness, peaks, spectrum, loop seam, stems) instead.

Engine: tools/audio/music_lib.py. Contract: tools/audio/CONTRACT.md.
"""

import json
import os
import random
import shutil
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

import numpy as np
import soundfile as sf

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from music_lib import (SR, Song, analyse, chord_root, compress, decode, encode, finish, fold,  # noqa: E402
                       fs_render, load_stem, lufs, make_ir, mix, pn, render_sub, root_of, seam, soundfont,
                       stem_jobs, voice)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'audio', 'music')
VORBIS_Q = 0
AAC_KBPS = 60
AAC_BY_SONG = dict.fromkeys(('town', 'east', 'sea', 'hall', 'raid'), 48)  # the later five, to keep the m4a set small
CEIL_BY_SONG = {'town': -3.8}  # its woodblocks overshoot in the AAC

# ------------------------------------------------------------------ the Ashgrave motif (in D)
# Call: rises a fourth, sighs down through the flat sixth, sinks through the phrygian E-flat.
MOTIF = [(0, 'A4', 1.5), (1.5, 'D5', .5), (2, 'C5', 1), (3, 'A4', .5), (3.5, 'Bb4', .5),
         (4, 'A4', 2), (6, 'G4', .5), (6.5, 'F4', .5), (7, 'G4', 1),
         (8, 'Eb4', 1.5), (9.5, 'F4', .5), (10, 'G4', 1), (11, 'A4', 1),
         (12, 'D4', 3)]
# Response: climbs to the high F, falls back by step to the low D.
ANSWER = [(0, 'D5', 1.5), (1.5, 'F5', .5), (2, 'E5', 1), (3, 'D5', .5), (3.5, 'C5', .5),
          (4, 'A4', 2), (6, 'C5', .5), (6.5, 'Bb4', .5), (7, 'A4', 1),
          (8, 'G4', 1), (9, 'Bb4', 1), (10, 'A4', .5), (10.5, 'G4', .5), (11, 'F4', .5), (11.5, 'Eb4', .5),
          (12, 'D4', 3.5)]
MOTIF_HARM = ['Dm', 'Bb', 'Cm', 'Dm']
ANSWER_HARM = ['Gm', 'F', 'Gm', 'Dm']
# Second theme of the title (the mythic part, choir and strings).
THEME_B = [(0, 'F5', 2), (2, 'D5', 1), (3, 'Bb4', 1),
           (4, 'C5', 1.5), (5.5, 'D5', .5), (6, 'E5', 2),
           (8, 'F5', 1.5), (9.5, 'E5', .5), (10, 'D5', 1), (11, 'A4', 1),
           (12, 'D5', 4),
           (16, 'G5', 2), (18, 'F5', 1), (19, 'D5', 1),
           (20, 'Eb5', 1.5), (21.5, 'D5', .5), (22, 'Bb4', 2),
           (24, 'A4', 1), (25, 'D5', 1), (26, 'C#5', 2),
           (28, 'D5', 4)]
# Jamsheed's own hook: a strutting minor-blues line with a blue fifth.
HOOK = [(0, 'A4', .75), (.75, 'C5', .25), (1, 'D5', .5), (1.5, 'Eb5', .25), (1.75, 'E5', .75),
        (2.5, 'G5', .5), (3, 'E5', .5), (3.5, 'D5', .5),
        (4, 'C5', .5), (4.5, 'A4', .5), (5.5, 'G4', .5), (6, 'A4', 1.5),
        (8, 'A4', .75), (8.75, 'C5', .25), (9, 'D5', .5), (9.5, 'Eb5', .25), (9.75, 'E5', .75),
        (10.5, 'A5', .5), (11, 'G5', .25), (11.25, 'E5', .25), (11.5, 'D5', .5),
        (12, 'E5', 1), (13, 'D5', .5), (13.5, 'C5', .5), (14, 'A4', 1.75)]

KICK, STICK, SNARE, CLAP, FLOOR, HH, PHH, TOML, OHH, TOMM, TOMH, CRASH, RIDE, CHINA, BELL, TAMB, \
    COWB = 36, 37, 38, 39, 43, 42, 44, 45, 46, 47, 50, 49, 51, 52, 53, 54, 56
VEL = {'X': 118, 'x': 96, 'o': 66, 'g': 42}


# ------------------------------------------------------------------ helpers

def phrase(part, notes, at, tr=0, vel=88, aug=1.0, legato=1.0, start=0, end=1e9, shift=0):
    """Play notes (beat, pitch, dur) whose beat is in [start, end), placed at beat `at`."""
    for b, p, d in notes:
        if start <= b < end:
            v = vel + (5 if abs(b % 1) < 1e-6 else -4)
            part.n(at + (b - start + shift) * aug, pn(p) + tr, d * aug * legato, v)


def mirror(notes, axis):
    a = pn(axis)
    return [(b, 2 * a - pn(p), d) for b, p, d in notes]


def tremolo(part, notes, at, tr=0, vel=72, rate=.25, aug=1.0):
    """Surf-style tremolo picking: each note becomes repeated fast picks."""
    for b, p, d in notes:
        t, k = 0.0, 0
        while t < d * aug - 1e-6:
            part.n(at + b * aug + t, pn(p) + tr, rate * .9, vel - (0 if k % 2 == 0 else 14) - k * .6)
            t += rate
            k += 1


def pat(part, at, note, s, beats=4, scale=1.0):
    step = beats / len(s)
    for i, c in enumerate(s):
        if c in VEL:
            part.n(at + i * step, note, max(step * .9, .1), VEL[c] * scale)


def split(sym):
    """'Asus4/A' -> [('Asus4', 0, 2), ('A', 2, 2)]."""
    syms = sym.split('/')
    w = 4 / len(syms)
    return [(s, i * w, w) for i, s in enumerate(syms)]


def pads(part, song, harm, first_bar, vel=60, low=50, n=4, overlap=.08):
    for i, sym in enumerate(harm):
        for s, off, w in split(sym):
            for p in voice(s, low, n):
                part.n(song.bar(first_bar + i) + off, p, w + overlap, vel)


def sub_pitch(sym):
    r = root_of(sym.split('/')[0], 1)
    return r + 12 if r < 28 else r


def bass_line(bass, sub, song, harm, first_bar, rhythm, vel=92, sub_rhythm=((0, 3.8),), oct_=2, subvel=100):
    for i, sym in enumerate(harm):
        at = song.bar(first_bar + i)
        for s, off, w in split(sym):
            r = root_of(s, oct_)
            for b, semi, d in rhythm:
                if off <= b < off + w:
                    bass.n(at + b, r + semi, d, vel + (6 if b == 0 else 0))
            if sub is not None:
                for b, d in sub_rhythm:
                    if off <= b < off + w:
                        sub.n(at + b, sub_pitch(s), d, subvel)


def arp(part, song, harm, first_bar, pattern, vel=70, low=57, dur=1.5):
    for i, sym in enumerate(harm):
        for s, off, w in split(sym):
            tones = voice(s, low, 6)
            for b, k in pattern:
                if off <= b < off + w:
                    part.n(song.bar(first_bar + i) + b, tones[k], dur, vel - (0 if b % 1 == 0 else 8))


# ------------------------------------------------------------------ title

def title():
    s = Song('title', 84, 24, key='D minor, phrygian colour', rt60=2.6,
             mood='main theme: lone shakuhachi over a slow trip-hop swing, choir and strings in the middle')
    B = s.bar
    koto = s.part('koto', prog=107, pan=-.35, rev=.35, level=-6)
    shaku = s.part('shakuhachi', prog=77, pan=.08, rev=.5, level=-1, hv=5)
    whistle = s.part('whistle', prog=78, pan=.12, rev=.55, level=-3, hv=5)
    choir = s.part('choir', prog=52, rev=.55, level=-8, hv=3)
    strings = s.part('strings', prog=49, pan=-.1, rev=.45, level=-5, hv=4)
    gtr = s.part('guitar', prog=27, pan=.4, rev=.4, level=-8)
    taiko = s.part('taiko', prog=116, rev=.3, level=-6, hv=4)
    kit = s.part('kit', prog=8, drums=True, rev=.12, level=-5, swing=.32, ht=.004)
    bass = s.part('bass', prog=33, rev=.04, level=-9, swing=.32)
    sub = s.part('sub', synth='sub', rev=0, level=-10)

    harm = (['Dm', 'Ebmaj7', 'Dm', 'Ebmaj7'] + MOTIF_HARM + ANSWER_HARM +
            ['Bb', 'C', 'Dm', 'Dm', 'Gm', 'Eb', 'Asus4/A', 'A'] + ['Dm', 'Bb', 'Cm', 'Ebmaj7'])
    # intro: koto plucks over a choir haze, taiko from far away
    arp(koto, s, harm[0:4], 0, [(0, 0), (1.5, 2), (2.5, 1), (3, 3)], vel=74)
    pads(choir, s, harm[0:4], 0, vel=46, low=50)
    for i in range(4):
        sub.n(B(i), sub_pitch(harm[i]), 3.9, 80)
    taiko.n(B(0), 'A2', 2, 112).n(B(2), 'A2', 2, 98).n(B(3) + 3, 'D3', .5, 76).n(B(3) + 3.5, 'D3', .5, 92)
    phrase(shaku, [(0, 'A4', 3), (3, 'Bb4', .5), (3.5, 'A4', 4)], B(1) + 2, vel=70)
    # A: the motif on shakuhachi, trip-hop swing under it
    phrase(shaku, MOTIF, B(4), vel=92)
    phrase(shaku, ANSWER, B(8), vel=96)
    arp(koto, s, harm[4:12], 4, [(0, 0), (.75, 2), (1.5, 1), (2, 3), (2.75, 2), (3.5, 4)], vel=60)
    pads(strings, s, harm[4:12], 4, vel=50, low=50)
    rh = [(0, 0, 1.4), (1.75, 0, .2), (2.5, 0, .9), (3.5, 7, .4)]
    bass_line(bass, sub, s, harm[4:24], 4, rh)
    for b in range(4, 24):
        at = B(b)
        sec_b = 12 <= b < 20
        hats = 'x.o.x.o.x.o.x.ox' if not sec_b else 'x.o.x.o.x.o.x...'
        if b in (22, 23):
            hats = ''
        pat(kit, at, KICK, 'X.....x...x.....' if b % 2 == 0 else 'X.....x...x...o.')
        pat(kit, at, SNARE, '....X.......X...')
        pat(kit, at, SNARE, '......g........g', scale=.9)
        if hats:
            pat(kit, at, HH, hats)
        if sec_b:
            pat(kit, at, OHH, '..............o.')
            taiko.n(at, 'A2', 1.5, 100).n(at + 2.5, 'D3', 1, 84)
    kit.n(B(12), CRASH, 2, 100).n(B(16), CRASH, 2, 92).n(B(20), CRASH, 2, 80)
    pat(kit, B(11), TOMM, '............x.o.')
    pat(kit, B(11), TOML, '..............x.')
    taiko.n(B(4), 'A2', 2, 108).n(B(8), 'A2', 2, 100)
    # B: the mythic second theme on strings, choir chords, surf-twang guitar answers
    phrase(strings, THEME_B, B(12), vel=84, tr=0)
    pads(choir, s, harm[12:20], 12, vel=70, low=50)
    for b in (13, 15, 17, 19):
        top = voice(harm[b].split('/')[-1], 62, 3)
        tremolo(gtr, [(2, top[-1], 1), (3, top[-2], 1)], B(b), vel=74)
    for b in (12, 14, 16, 18):
        gtr.n(B(b), root_of(harm[b].split('/')[0], 3), 1.5, 92)
    # A': whistle restates the call an octave up, the beat thins, a taiko fill leads home
    phrase(whistle, MOTIF, B(20), tr=12, vel=84, end=15)
    arp(koto, s, harm[20:24], 20, [(0, 0), (1.5, 2), (2.5, 1), (3, 3)], vel=62)
    pads(strings, s, harm[20:24], 20, vel=46, low=50)
    pads(choir, s, harm[20:24], 20, vel=44, low=50)
    for i, v in enumerate([40, 46, 52, 58, 66, 74, 82, 92]):
        taiko.n(B(23) + 2 + i * .25, 'D3' if i % 2 else 'A2', .25, v)
    return s


# ------------------------------------------------------------------ explore

def explore():
    s = Song('explore', 72, 28, key='A minor (aeolian, pentatonic koto)', rt60=3.0,
             mood='calm, sparse overworld: generative koto, slow strings, the motif far off on shakuhachi')
    B = s.bar
    harm = ['Am', 'Am', 'Fmaj7', 'Fmaj7', 'Dm7', 'Dm7', 'Em7', 'Esus4',
            'Am', 'Am', 'F', 'F', 'Gm', 'Gm', 'Am', 'Esus4',
            'Dm7', 'Cadd9', 'Am', 'Am', 'Dm7', 'Am', 'Bbmaj7', 'Esus4',
            'Am', 'Fmaj7', 'Esus4', 'Em']
    koto = s.part('koto', prog=107, pan=-.25, rev=.5, level=-4, hv=6, ht=.01)
    strings = s.part('strings', prog=49, pan=.1, rev=.55, level=-8, hv=3)
    oohs = s.part('oohs', prog=53, rev=.6, level=-12, hv=3)
    shaku = s.part('shakuhachi', prog=77, pan=.1, rev=.6, level=-3, hv=4)
    whistle = s.part('whistle', prog=78, pan=.2, rev=.7, level=-9, hv=4)
    gtr = s.part('guitar', prog=27, pan=.35, rev=.65, level=-7, hv=5)
    fretless = s.part('fretless', prog=35, rev=.1, level=-11)
    taiko = s.part('taiko', prog=116, rev=.5, level=-12, hv=3)
    sub = s.part('sub', synth='sub', level=-12)

    for i in range(0, 28, 2):
        sym = harm[i]
        pads(strings, s, [harm[i]], i, vel=44 if i < 24 else 40, low=48)
        pads(strings, s, [harm[i + 1]], i + 1, vel=42, low=48)
        fretless.n(B(i), root_of(sym, 2), 7.6, 64)
        sub.n(B(i), sub_pitch(sym), 7.5, 70)
    pads(oohs, s, harm[16:24], 16, vel=46, low=55, n=3)
    for b, v in [(0, 54), (8, 50), (16, 54), (24, 46)]:
        taiko.n(B(b), 'A2', 2, v)
        taiko.n(B(b) + 1.5, 'A2', 1, v - 16)

    # generative koto: a slow pentatonic walk, fixed seed
    rng = random.Random(4412)
    scale = [pn(x) for x in ['A3', 'C4', 'D4', 'E4', 'G4', 'A4', 'C5', 'D5', 'E5', 'G5']]
    idx = 5
    slots = [0, .5, 1, 1.5, 2, 2.5, 3, 3.5]
    weights = [5, 1, 2, 4, 2, 4, 3, 2]
    for b in range(28):
        quiet = 8 <= b < 16 or 16 <= b < 18 or 20 <= b < 22
        if b % 2 == 0:
            koto.n(B(b), root_of(harm[b], 3), 3, 58)
        k = rng.choice([1, 1, 2] if quiet else [2, 3, 3, 4])
        picks = sorted(set(rng.choices(slots, weights, k=k)))
        for t in picks:
            if b % 2 == 0 and t == 0:
                continue
            idx = max(0, min(len(scale) - 1, idx + rng.choice([-2, -1, -1, 1, 1, 2, 0])))
            if quiet:
                idx = min(idx, 4)
            if rng.random() < .15 and idx + 1 < len(scale):
                koto.n(B(b) + t - .125, scale[idx + 1], .2, 44)
            koto.n(B(b) + t, scale[idx], 2, rng.randint(50, 72))
    # the motif, slowed to half speed, on shakuhachi (8 bars from bar 8)
    phrase(shaku, MOTIF, B(8), tr=7, vel=76, aug=2.0)
    # clean guitar answers in the third part
    phrase(gtr, ANSWER, B(16), tr=-5, vel=78, end=8)
    phrase(gtr, ANSWER, B(20), tr=-5, vel=74, start=8)
    # whistle, very far off, in the last part
    phrase(whistle, [(0, 'A4', 1.5), (1.5, 'D5', .5), (2, 'C5', 1), (3, 'A4', 3)], B(24) + 2, tr=7, vel=62)
    return s


# ------------------------------------------------------------------ fight

RIFF = [(0, 'E4', .5), (.75, 'E4', .25), (1, 'G4', .5), (1.5, 'E4', .25), (2, 'F4', .5), (2.5, 'E4', .5),
        (3, 'D4', .5), (3.5, 'E4', .5),
        (4, 'E4', .5), (4.75, 'E4', .25), (5, 'B4', .5), (5.5, 'A4', .25), (6, 'G4', .5), (6.5, 'F4', .5),
        (7, 'E4', .25), (7.25, 'D4', .25), (7.5, 'B3', .5)]
COUNTER = [(0, 'B4', 2), (2, 'C5', 2), (4, 'B4', 1.5), (5.5, 'G4', .5), (6, 'A4', 2),
           (8, 'C5', 2), (10, 'A4', 1), (11, 'F4', 1), (12, 'G4', 2), (14, 'E4', 2),
           (16, 'B4', 2), (18, 'D5', 2), (20, 'E5', 1.5), (21.5, 'D5', .5), (22, 'B4', 2),
           (24, 'D5', 2), (26, 'B4', 1), (27, 'G4', 1), (28, 'A4', 2), (30, 'C5', 2)]


def fight():
    s = Song('fight', 132, 40, key='E minor / E phrygian', rt60=1.8,
             mood='driving duel: breakbeat and taiko, shamisen riff, staccato strings, the motif in rhythm')
    B = s.bar
    kit = s.part('kit', prog=0, drums=True, rev=.1, level=-2, swing=.16, ht=.003)
    taiko = s.part('taiko', prog=116, rev=.25, level=-7, hv=5)
    stac = s.part('strings_stac', prog=48, pan=-.2, rev=.25, level=-7, legato=.35, swing=.16)
    trem = s.part('strings_trem', prog=44, pan=.15, rev=.35, level=-10, hv=3)
    sham = s.part('shamisen', prog=106, pan=-.3, rev=.2, level=-4, swing=.16)
    koto = s.part('koto', prog=107, pan=.3, rev=.3, level=-5, swing=.16)
    shaku = s.part('shakuhachi', prog=77, pan=.05, rev=.35, level=-2, hv=5)
    gtr = s.part('guitar', prog=27, pan=.35, rev=.3, level=-6)
    bass = s.part('bass', prog=38, rev=.03, level=-8, legato=.8, swing=.16)
    sub = s.part('sub', synth='sub', level=-11, swing=.16)

    A = ['Em', 'Em', 'F', 'Em', 'Em', 'Em', 'G', 'F']
    harm = (['Em', 'Em', 'Em', 'F'] + A + ['Em', 'C', 'Dm', 'Em', 'Am', 'G', 'Am', 'Em'] +
            ['Em', 'F', 'Em', 'F'] + A + ['C', 'D', 'C', 'B'] + ['Em', 'F', 'Em', 'F'])
    groove_k = 'X.....x.X.....x.'
    groove_s = '....X..o.o..X..o'
    hats = 'x.ox.ox.x.ox.oxo'
    brh = [(0, 0, .5), (.75, 0, .25), (1.5, 0, .5), (2, 12, .25), (2.5, 0, .5), (3, 0, .25), (3.5, 7, .5)]
    for b in range(40):
        at, sym = B(b), harm[b]
        r = root_of(sym, 3)
        sec = ('intro' if b < 4 else 'A' if b < 12 else 'B' if b < 20 else 'brk' if b < 24
               else 'A2' if b < 32 else 'C' if b < 36 else 'out')
        # staccato string ostinato, 3+3+2 accents
        if sec in ('intro', 'A', 'A2', 'out', 'C'):
            for i, t in enumerate([0, .5, 1, 1.5, 2, 2.5, 3, 3.5]):
                acc = t in (0, 1.5, 3)
                p = [r, r + 12, r + 7, r, r + 12, r + 7, r + 12, r + 10][i]
                stac.n(at + t, p, .5, 104 if acc else 70)
                if acc:
                    stac.n(at + t, r - 12 if r - 12 >= 40 else r + 7, .5, 92)
        # drums
        if sec in ('A', 'A2', 'out', 'intro'):
            pat(kit, at, KICK, groove_k if b % 4 != 3 else 'X.....x.X.x...x.')
            pat(kit, at, SNARE, groove_s)
            pat(kit, at, HH, hats if sec != 'intro' or b >= 2 else 'x.x.x.x.x.x.x.x.')
            if sec == 'A2':
                pat(kit, at, RIDE, 'x...x...x...x...', scale=.8)
            pat(taiko, at, 'A2', 'X.......x.......' if b % 2 == 0 else 'X.....x.....x...')
        elif sec == 'B':
            pat(kit, at, KICK, 'X.......X.x.....')
            pat(kit, at, SNARE, '....X.......X...')
            pat(kit, at, RIDE, 'x.o.x.o.x.o.x.o.')
            taiko.n(at, 'A2', 1, 110)
        elif sec == 'brk':
            pat(kit, at, HH, 'o.o.o.o.o.o.o.o.')
        elif sec == 'C':
            pat(kit, at, KICK, 'X...X...X...X...')
            pat(kit, at, SNARE, ['....X.......X...', '..x.X...x.x.X.x.', 'x.x.x.x.x.x.x.x.',
                                 'xxxxxxxxxxxxXXXX'][b - 32], scale=.7 + .1 * (b - 32))
            pat(taiko, at, 'A2', 'X...X...X...X...')
        # bass
        if sec != 'brk' and not (sec == 'intro' and b < 2):
            bass_line(bass, sub, s, [sym], b, brh, vel=96, sub_rhythm=((0, 1.4), (2.5, 1.3)))
    for b in (4, 12, 24, 36):
        kit.n(B(b), CRASH, 2, 112)
    kit.n(B(0), CRASH, 2, 100)
    pat(kit, B(39), TOMH, '........x.x.....')
    pat(kit, B(39), TOMM, '............x.x.')
    pat(kit, B(39), FLOOR, '..............xX')
    # shamisen riff
    for b in (4, 6, 8, 10, 24, 26, 28, 30, 36, 38):
        phrase(sham, RIFF, B(b), vel=96)
    # B: motif in rhythm on shakuhachi, answer doubled by surf-tremolo guitar
    phrase(shaku, MOTIF, B(12), tr=2, vel=98)
    phrase(shaku, ANSWER, B(16), tr=2, vel=100)
    tremolo(gtr, ANSWER, B(16), tr=2 - 12, vel=80)
    pads(trem, s, harm[12:20], 12, vel=70, low=52)
    # break: taiko calls, koto answers
    for i, b in enumerate(range(20, 24)):
        at = B(b)
        if b < 23:
            pat(taiko, at, 'A2', ['X..X..X.........', 'X.X.X.X.........', 'X..X..X.........'][i])
            phrase(koto, [(0, 'E5', .5), (.5, 'D5', .5), (1, 'B4', .5), (1.5, 'G4', .25), (1.75, 'F4', .25)]
                   if i != 1 else [(0, 'B4', .5), (.5, 'C5', .5), (1, 'E5', 1)], at + 2, vel=96)
            sub.n(at, 'E1', 3.9, 70)
        else:
            pat(taiko, at, 'D3', 'x.x.x.x.xxxxXXXX', scale=.9)
    # A': surf-tremolo countermelody over the riff
    tremolo(gtr, COUNTER, B(24), vel=78)
    # C: the motif's head climbs
    for b, tr in zip(range(32, 36), (2, 4, 2, 6)):
        phrase(shaku, MOTIF, B(b), tr=tr, vel=96 + (b - 32) * 4, end=4)
        phrase(stac, MOTIF, B(b), tr=tr - 12, vel=96, end=4)
    pads(trem, s, harm[32:36], 32, vel=78, low=52)
    return s


# ------------------------------------------------------------------ boss

BOSS_RIFF = [(0, 'G4', .5), (.5, 'G4', .25), (.75, 'Bb4', .25), (1, 'A4', .5), (1.5, 'G4', .5),
             (2, 'D5', .5), (2.5, 'Eb5', .5), (3, 'D5', .25), (3.25, 'Bb4', .25), (3.5, 'A4', .5)]


def boss():
    s = Song('boss', 112, 32, key='D phrygian', rt60=3.2,
             mood='heavy guardian duel: taiko ensemble, choir, low brass and tremolo strings')
    B = s.bar
    choir = s.part('choir', prog=52, rev=.5, level=-4, hv=3)
    chant = s.part('chant', prog=52, pan=.1, rev=.4, level=-6, legato=.6)
    trem = s.part('strings_trem', prog=44, pan=-.15, rev=.35, level=-7, hv=3)
    cb = s.part('contrabass', prog=43, rev=.2, level=-9)
    bone = s.part('trombone', prog=57, pan=.1, rev=.35, level=-3, hv=4)
    horns = s.part('horns', prog=60, pan=-.2, rev=.45, level=-6, hv=4)
    whistle = s.part('whistle', prog=78, pan=.1, rev=.5, level=-3, hv=4)
    sham = s.part('shamisen', prog=106, pan=-.35, rev=.25, level=-6)
    taiko = s.part('taiko', prog=116, rev=.3, level=-3, hv=5)
    timp = s.part('timpani', prog=47, rev=.35, level=-8, hv=3)
    kit = s.part('kit', prog=16, drums=True, rev=.15, level=-5, ht=.003)
    sub = s.part('sub', synth='sub', level=-10)

    harm = (['Dm', 'Eb', 'Dm', 'Eb'] + ['Dm', 'Dm', 'Bb', 'Bb', 'Cm', 'Cm', 'Dm', 'Dm'] +
            ['Gm', 'Eb', 'Gm', 'Eb', 'Cm', 'Ab', 'Asus4/A', 'A'] + MOTIF_HARM + ANSWER_HARM +
            ['Dm', 'Eb', 'Dm', 'Eb'])
    tk = ['X..x..X.x.X.X...', 'X..x..X...X.x.xx']
    for b in range(32):
        at, sym = B(b), harm[b]
        sec = 'intro' if b < 4 else 'A' if b < 12 else 'B' if b < 20 else 'C' if b < 28 else 'out'
        pat(taiko, at, 'A2', tk[b % 2])
        pat(taiko, at, 'D3', '....x.......x...' if sec in ('intro', 'out') else '....x..x....x..x', scale=.8)
        if sec == 'A':
            pat(kit, at, KICK, 'X.........x.....')
            pat(kit, at, SNARE, '........X.......')
            pat(kit, at, HH, 'x.x.x.x.x.x.x.x.', scale=.7)
        elif sec == 'B':
            pat(kit, at, KICK, 'X.....X...x.....')
            pat(kit, at, SNARE, '........X.......')
            pat(kit, at, RIDE, 'x...x...x...x...', scale=.8)
        elif sec == 'C':
            pat(kit, at, KICK, 'X.....x.X.x.....')
            pat(kit, at, SNARE, '....X.......X..o')
            pat(kit, at, HH, 'x.xxx.xxx.xxx.xx', scale=.75)
        sub.n(at, sub_pitch(sym), 3.9, 96 if sec != 'intro' else 84)
        cb.n(at, root_of(sym.split('/')[0], 2), 4, 84)
        if sec in ('A', 'B', 'C'):
            bone.n(at, root_of(sym.split('/')[0], 2) + 12, 1.5, 88).n(at + 2.5, root_of(sym.split('/')[0], 2) + 12, 1, 80)
    for b in (4, 12, 20, 28):
        kit.n(B(b), CRASH, 3, 115)
        kit.n(B(b), CHINA, 2, 90)
    # choir: sustained in intro, A, C, outro; chanted stabs in B
    for lo, hi in ((0, 12), (20, 32)):
        pads(choir, s, harm[lo:hi], lo, vel=62 if lo < 20 else 76, low=50)
    for b in range(12, 20):
        for ss, off, w in split(harm[b]):
            for t in (0, 1.5, 3):
                if off <= t < off + w:
                    for p in voice(ss, 55, 4):
                        chant.n(B(b) + t, p, .6, 108 if t == 0 else 94)
    pads(trem, s, harm[4:28], 4, vel=72, low=43, n=4)
    # A: the motif at half speed, low trombone + horns
    phrase(bone, MOTIF, B(4), tr=-12, vel=100, aug=2.0)
    phrase(horns, MOTIF, B(4), tr=-12, vel=74, aug=2.0, legato=.95)
    # B: shamisen riff over the chant
    for b in (12, 13, 14, 15):
        phrase(sham, BOSS_RIFF, B(b), vel=98)
    for b in (16, 17):
        phrase(sham, BOSS_RIFF, B(b), tr=-7, vel=98)
    # C: the whole motif in full on whistle with horns an octave down
    phrase(whistle, MOTIF + [(b + 16, p, d) for b, p, d in ANSWER], B(20), vel=100)
    phrase(horns, MOTIF + [(b + 16, p, d) for b, p, d in ANSWER], B(20), tr=-12, vel=88)
    # timpani rolls into each section and back to the loop start
    for b in (3, 11, 19, 31):
        for i in range(32):
            timp.n(B(b) + i * .125, 'D2' if b != 19 else 'A1', .125, 40 + i * 2.4)
    return s


# ------------------------------------------------------------------ jamsheed

def jamsheed():
    s = Song('jamsheed', 148, 40, key='A minor blues (blue fifth)', rt60=1.6,
             mood='Jamsheed the RPG Slayer: fast, swaggering; his own whistle+guitar hook and the motif twisted')
    B = s.bar
    sw = .22
    kit = s.part('kit', prog=0, drums=True, rev=.1, level=-2, swing=sw, ht=.003)
    taiko = s.part('taiko', prog=116, rev=.25, level=-6, swing=sw)
    whistle = s.part('whistle', prog=78, pan=.15, rev=.3, level=-1, swing=sw, hv=5)
    gtr = s.part('guitar', prog=27, pan=-.3, rev=.25, level=-4, swing=sw)
    sham = s.part('shamisen', prog=106, pan=.3, rev=.2, level=-4, swing=sw)
    brass = s.part('brass', prog=61, pan=.05, rev=.3, level=-7, swing=sw, legato=.8)
    stac = s.part('strings_stac', prog=48, pan=-.1, rev=.25, level=-9, legato=.3, swing=sw)
    bass = s.part('slap_bass', prog=36, rev=.03, level=-6, swing=sw, legato=.85)
    sub = s.part('sub', synth='sub', level=-11, swing=sw)

    unit = ['Am7', 'Am7', 'Dm7', 'E7#9']
    harm = (['Am7', 'Am7', 'Am7', 'E7#9'] + unit * 2 + ['Am7', 'Am7', 'Dm7', 'Dm7', 'Dm7', 'Dm7', 'E7#9', 'E7#9'] +
            ['Am7'] * 4 + unit * 2 + ['Dm7', 'Dm7', 'E7#9', 'E7#9'] + unit)
    brh = [(0, 0, .5), (.75, 12, .25), (1, 0, .25), (1.5, 3, .5), (2, 5, .5), (2.5, 6, .25), (2.75, 7, .75),
           (3.5, 10, .5)]
    for b in range(40):
        at, sym = B(b), harm[b]
        sec = ('intro' if b < 4 else 'A' if b < 12 else 'B' if b < 20 else 'brk' if b < 24
               else 'A2' if b < 32 else 'C' if b < 36 else 'out')
        if sec != 'brk':
            pat(kit, at, KICK, 'X..x..X...X..x..' if b % 2 == 0 else 'X..x..X...X.x..x')
            pat(kit, at, SNARE, '....X..o.o..X..o')
            pat(kit, at, HH, 'xoxoxoxoxoxoxoxo' if sec != 'C' else 'x.x.x.x.x.x.x.x.')
            if sec in ('A2', 'out'):
                pat(kit, at, COWB, 'x...x...x...x...', scale=.6)
            if sec == 'C':
                pat(kit, at, RIDE, 'x.xxx.xxx.xxx.xx', scale=.8)
                pat(kit, at, SNARE, 'g.g.g.g.g.g.g.g.' if b < 35 else 'xxxxxxxxXXXXXXXX', scale=.7 + .08 * (b - 32))
            bass_line(bass, sub, s, [sym], b, brh, vel=100, sub_rhythm=((0, 1.4), (2.75, 1.1)), subvel=92)
            for t in (1.5, 3.5) if b % 2 else (1.5,):
                for p in voice(sym, 57, 3):
                    stac.n(at + t, p, .5, 90)
        else:
            i = b - 20
            pat(taiko, at, 'A2', ['X.XX......X.....', 'X.XX......X.X.X.', 'X.XX......X.....', 'X.X.X.X.XXXXXXXX'][i])
            pat(kit, at, SNARE, ['....X..X....X...', '....X..X....xxXX', '....X..X....X...', ''][i] or '................')
            pat(kit, at, KICK, 'X.........X.....')
            sub.n(at, 'A1', 3.8, 80)
    for b in (4, 12, 24, 32, 36):
        kit.n(B(b), CRASH, 2, 115)
    kit.n(B(0), CRASH, 2, 100)
    pat(kit, B(3), TOMH, '........x.x.....')
    pat(kit, B(3), TOMM, '............x.x.')
    pat(kit, B(3), FLOOR, '..............xX')
    pat(taiko, B(0), 'A2', 'X...........X...')
    pat(taiko, B(2), 'A2', 'X...........X.X.')
    # the hook: whistle and guitar in octaves
    for at, v in ((4, 100), (8, 104), (24, 104), (28, 108)):
        phrase(whistle, HOOK, B(at), vel=v)
        phrase(gtr, HOOK, B(at), tr=-12, vel=v - 6)
    for b in range(24, 32):
        for t in (1.5, 3):
            for p in voice(harm[b], 60, 4):
                brass.n(B(b) + t, p, .4, 104)
    # B: the motif twisted: double speed, then mirrored, then a fourth up with octave leaps
    phrase(sham, MOTIF, B(12), tr=7, aug=.5, vel=100)
    phrase(whistle, MOTIF, B(12), tr=7, aug=.5, vel=86)
    phrase(sham, mirror(MOTIF, 'A4'), B(14), tr=0, aug=.5, vel=100)
    twisted = [(b, pn(p) + (12 if i % 3 == 2 else 0), d) for i, (b, p, d) in enumerate(MOTIF)]
    phrase(sham, twisted, B(16), tr=0, aug=.5, vel=100)
    phrase(gtr, twisted, B(16), tr=-12, aug=.5, vel=94)
    phrase(whistle, HOOK, B(18), end=2)
    phrase(gtr, HOOK, B(18) + 2, tr=-12, end=2)
    phrase(whistle, HOOK, B(19), start=8, end=10)
    phrase(gtr, HOOK, B(19) + 2, tr=-12, start=8, end=10)
    # break: his cry on the whistle
    for i, p in enumerate(['A4', 'C5', 'D5', 'E5', 'G5']):
        whistle.n(B(21) + 2 + i * .125, p, .125, 90 + i * 4)
    whistle.n(B(21) + 2.625, 'A5', 1.3, 116)
    phrase(whistle, HOOK, B(23), end=2, vel=104)
    # C: surf-tremolo guitar solo climbs
    tremolo(gtr, [(0, 'D5', 4), (4, 'F5', 2), (6, 'E5', 2), (8, 'G5', 2), (10, 'G#5', 2), (12, 'B5', 4)], B(32), tr=-12, vel=92)
    tremolo(sham, [(0, 'A4', 4), (4, 'C5', 4), (8, 'D5', 4), (12, 'E5', 4)], B(32), vel=70, rate=.5)
    # outro: hook once more, guitar answers
    phrase(whistle, HOOK, B(36), end=8, vel=104)
    phrase(gtr, HOOK, B(38), tr=-12, end=8, vel=100)
    return s


# ------------------------------------------------------------------ town

# The motif with its flat notes raised: the same shape on a good day.
MOTIF_MAJ = [(0, 'A4', 1.5), (1.5, 'D5', .5), (2, 'C#5', 1), (3, 'A4', .5), (3.5, 'B4', .5),
             (4, 'A4', 2), (6, 'G4', .5), (6.5, 'F#4', .5), (7, 'G4', 1),
             (8, 'E4', 1.5), (9.5, 'F#4', .5), (10, 'G4', 1), (11, 'A4', 1),
             (12, 'D4', 3)]
TOWN_TUNE = [(0, 'D5', .5), (.5, 'F#5', .5), (1, 'A5', 1), (2, 'F#5', .5), (2.5, 'E5', .5), (3, 'D5', 1),
             (4, 'E5', .5), (4.5, 'F#5', .5), (5, 'E5', .5), (5.5, 'D5', .5), (6, 'B4', 1.5),
             (8, 'A4', .5), (8.5, 'B4', .5), (9, 'D5', 1), (10, 'E5', .5), (10.5, 'F#5', .5), (11, 'D5', 1),
             (12, 'E5', 2.5),
             (16, 'D5', .5), (16.5, 'F#5', .5), (17, 'A5', 1), (18, 'F#5', .5), (18.5, 'E5', .5), (19, 'D5', 1),
             (20, 'B5', 1), (21, 'A5', .5), (21.5, 'F#5', .5), (22, 'E5', 1.5),
             (24, 'G5', .5), (24.5, 'F#5', .5), (25, 'E5', .5), (25.5, 'D5', .5), (26, 'C#5', .5), (26.5, 'B4', .5),
             (27, 'A4', .5), (27.5, 'C#5', .5),
             (28, 'D5', 1), (29.5, 'A4', .5), (30, 'D5', 1)]
# The bassoon's remarks, one after each line of the band.
REMARK_1 = [(0, 'D3', .5), (.5, 'F#3', .5), (1, 'A3', .5), (1.5, 'G#3', .5), (2, 'A3', 1)]
REMARK_2 = [(0, 'A3', .5), (.5, 'G3', .5), (1, 'E3', .5), (1.5, 'C#3', .5), (2, 'D3', 1)]


def town():
    s = Song('town', 104, 24, key='D major with a raised eyebrow', rt60=1.6,
             mood='market town: shamisen tune over pizzicato and tuba, a small brass band plays the motif in the major')
    B = s.bar
    sham = s.part('shamisen', prog=106, pan=-.2, rev=.25, level=-4, swing=.2)
    koto = s.part('koto', prog=107, pan=.35, rev=.35, level=-7, swing=.2)
    pizz = s.part('pizzicato', prog=45, pan=.1, rev=.3, level=-6, swing=.2)
    tuba = s.part('tuba', prog=58, rev=.2, level=-7, legato=.7)
    horns = s.part('band_horns', prog=60, pan=-.15, rev=.35, level=-6, hv=4)
    cornet = s.part('cornet', prog=56, pan=.12, rev=.4, level=-6, hv=4)
    bassoon = s.part('bassoon', prog=70, pan=.25, rev=.25, level=-4, legato=.7)
    flute = s.part('shakuhachi', prog=77, pan=0, rev=.4, level=-4, hv=4)
    strings = s.part('strings', prog=49, rev=.4, level=-13, hv=3)
    kit = s.part('kit', prog=40, drums=True, rev=.15, level=-14, swing=.2, ht=.004)

    A = ['D', 'G', 'D', 'A7', 'D', 'G/A', 'Em/A7', 'D']
    harm = ['D', 'D', 'G', 'A7'] + A + ['D', 'A7', 'Em', 'D'] + ['G', 'D', 'Em', 'A7'] + ['D', 'G/A', 'Em/A7', 'D/A7']
    for b in range(24):
        at = B(b)
        for ss, off, w in split(harm[b]):
            r = root_of(ss, 2)
            tones = voice(ss, 57, 3)
            for t in (0, 2):
                if off <= t < off + w:
                    tuba.n(at + t, r if t == 0 or w < 4 else (r + 7 if r < 41 else r - 5), .8, 92 if t == 0 else 80)
            for t in (1, 3) if b % 4 != 3 else (1, 2.5, 3):
                if off <= t < off + w:
                    for p in tones:
                        pizz.n(at + t, p, .4, 78)
        pat(kit, at, 77, '....x.......x...' if b % 2 == 0 else '....x...o...x.o.')
        pat(kit, at, TAMB, '..o...o...o...o.')
        pat(kit, at, KICK, 'x.......o.......', scale=.8)
    pads(strings, s, harm[4:], 4, vel=46, low=54, n=3)
    # intro: the bassoon walks in, the koto sets out its stall
    arp(koto, s, harm[0:4], 0, [(0, 0), (.5, 2), (1, 3), (1.5, 4), (2.5, 3), (3, 2)], vel=78, low=62)
    phrase(bassoon, REMARK_1, B(0), vel=88)
    phrase(bassoon, REMARK_2, B(2) + 1, vel=86, end=1)
    phrase(bassoon, [(0, 'A2', .5), (.5, 'C#3', .5), (1, 'E3', .5), (1.5, 'G3', .5)], B(3) + 2, vel=88)
    # A: the tune
    phrase(sham, TOWN_TUNE, B(4), vel=94)
    arp(koto, s, harm[4:12], 4, [(.5, 1), (1.5, 2), (2.5, 3), (3.5, 2)], vel=62, low=62)
    phrase(bassoon, REMARK_2, B(7) + 1, vel=84, end=2)
    # B: the band has a go at the motif, and means every note of it
    phrase(cornet, MOTIF_MAJ, B(12), vel=88)
    for i, sym in enumerate(harm[12:16]):
        for p in voice(sym, 52, 3):
            horns.n(B(12 + i), p, 1.6, 78).n(B(12 + i) + 2, p, 1.4, 70)
    phrase(bassoon, REMARK_1, B(15) + 1, vel=92)
    # C: a quieter street, the flute with the koto under it
    phrase(flute, [(0, 'B4', 1), (1, 'D5', 1), (2, 'G5', 1.5), (3.5, 'E5', .5), (4, 'F#5', 2), (6, 'D5', 1.5),
                   (8, 'E5', 1), (9, 'G5', .5), (9.5, 'F#5', .5), (10, 'E5', 1), (11, 'B4', 1), (12, 'C#5', 1.5),
                   (13.5, 'E5', .5), (14, 'A4', 1.5)], B(16), vel=86)
    arp(koto, s, harm[16:20], 16, [(0, 0), (.5, 2), (1, 3), (1.5, 2), (2, 4), (2.5, 2), (3, 3), (3.5, 1)], vel=70, low=57)
    # A': second half of the tune, band and shamisen together, home
    phrase(sham, TOWN_TUNE, B(20), vel=96, start=16)
    phrase(cornet, TOWN_TUNE, B(20), tr=-12, vel=74, start=16, end=28)
    for p in voice('D', 52, 3):
        horns.n(B(20), p, 1, 80).n(B(23), p, .8, 84)
    kit.n(B(12), CRASH, 2, 60).n(B(20), CRASH, 2, 56)
    phrase(bassoon, [(0, 'A2', .5), (.5, 'B2', .5), (1, 'C#3', .5)], B(23) + 2.5, vel=90)
    return s


# ------------------------------------------------------------------ east

EAST_AIR = [(0, 'D5', 1.5), (1.5, 'E5', .5), (2, 'F5', 1), (3, 'E5', .5), (3.5, 'C5', .5),
            (4, 'D5', 1), (5, 'B4', 1), (6, 'G4', 2),
            (8, 'A4', 1), (9, 'C5', 1), (10, 'E5', 1.5), (11.5, 'D5', .5), (12, 'D5', 3)]


def east():
    s = Song('east', 68, 16, key='D dorian, phrygian in the middle', rt60=3.4,
             mood='moor and dale: shakuhachi over harp and low strings, the motif called out and answered by far horns')
    B = s.bar
    harp = s.part('harp', prog=46, pan=-.25, rev=.45, level=-2, hv=5, ht=.01)
    koto = s.part('koto', prog=107, pan=.35, rev=.5, level=-6, hv=5)
    shaku = s.part('shakuhachi', prog=77, pan=.05, rev=.55, level=-2, hv=4)
    horns = s.part('horns', prog=60, pan=.3, rev=.85, level=-6, hv=3)
    low = s.part('low_strings', prog=48, pan=-.05, rev=.4, level=-7, hv=3)
    cello = s.part('cello', prog=42, pan=-.15, rev=.4, level=-8, hv=4)
    taiko = s.part('taiko', prog=116, rev=.55, level=-13, hv=3)
    sub = s.part('sub', synth='sub', level=-14)
    harm = ['Dm', 'C', 'G', 'Dm'] + MOTIF_HARM + ANSWER_HARM + ['Dm', 'G', 'Am', 'Dm']
    pads(low, s, harm, 0, vel=56, low=43, n=4)
    for i, sym in enumerate(harm):
        cello.n(B(i), root_of(sym, 2), 3.9, 74)
        sub.n(B(i), sub_pitch(sym), 3.8, 74)
    arp(harp, s, harm, 0, [(0, 0), (.5, 2), (1, 3), (1.5, 4), (2, 5), (2.5, 4), (3, 3), (3.5, 2)], vel=72, low=50, dur=2)
    for b in (0, 4, 8, 12):
        taiko.n(B(b), 'A2', 2, 72).n(B(b) + 2.5, 'A2', 1, 48).n(B(b + 2), 'A2', 2, 58)
    # a held note over the edge, and the horns a hill away
    phrase(shaku, [(0, 'A4', 3), (3, 'G4', .5), (3.5, 'A4', 3.5)], B(1), vel=74)
    phrase(horns, [(0, 'A3', 1), (1, 'D4', 2.8)], B(3), vel=66)
    phrase(shaku, MOTIF, B(4), vel=92)
    phrase(horns, ANSWER, B(8), tr=-12, vel=84)
    phrase(koto, [(1, 'D5', .5), (1.5, 'C5', .5), (2, 'A4', 1), (5, 'C5', .5), (5.5, 'A4', .5), (6, 'F4', 1),
                  (9, 'D5', .5), (9.5, 'Bb4', .5), (10, 'G4', 1), (13, 'A4', .5), (13.5, 'C5', .5), (14, 'D5', 2)],
           B(8), vel=74)
    phrase(shaku, EAST_AIR, B(12), vel=86)
    phrase(horns, [(0, 'D4', 2), (2, 'A3', 1.6)], B(15), vel=58)
    return s


# ------------------------------------------------------------------ sea (6/8: a beat here is an eighth note)

SHANTY = [(0, 'D5', 2), (2, 'E5', 1), (3, 'F5', 2), (5, 'D5', 1),
          (6, 'A4', 3), (9, 'C5', 2), (11, 'A4', 1),
          (12, 'Bb4', 2), (14, 'D5', 1), (15, 'G5', 2), (17, 'F5', 1),
          (18, 'E5', 3), (21, 'C5', 2), (23, 'E5', 1),
          (24, 'F5', 2), (26, 'E5', 1), (27, 'D5', 2), (29, 'F5', 1),
          (30, 'A5', 2), (32, 'G5', 1), (33, 'F5', 1), (34, 'E5', 1), (35, 'C5', 1),
          (36, 'D5', 1), (37, 'C5', 1), (38, 'Bb4', 1), (39, 'A4', 2), (41, 'C#5', 1),
          (42, 'D5', 4.5)]
SHANTY_HARM = ['Dm', 'F', 'Gm', 'C', 'Dm', 'F', 'Bb/A', 'Dm']
HAUL = [(0, 'A4', 1), (1, 'A4', 1), (2, 'D5', 1), (3, 'D5', 2.5),
        (6, 'C5', 2), (8, 'D5', 1), (9, 'Eb5', 2.5),
        (12, 'D5', 2), (14, 'Bb4', 1), (15, 'G4', 2), (17, 'Bb4', 1), (18, 'A4', 4.5),
        (24, 'A4', 1), (25, 'A4', 1), (26, 'D5', 1), (27, 'D5', 2.5),
        (30, 'F5', 2), (32, 'E5', 1), (33, 'D5', 2), (35, 'C5', 1),
        (36, 'Bb4', 1), (37, 'A4', 1), (38, 'G4', 1), (39, 'A4', 2), (41, 'C#5', 1), (42, 'D5', 4)]
HAUL_HARM = ['Dm', 'Cm', 'Gm', 'A', 'Dm', 'Bb', 'Gm/A', 'Dm']
MOTIF_6 = [(0, 'A4', 2), (2, 'D5', 1), (3, 'C5', 2), (5, 'Bb4', 1), (6, 'A4', 3), (9, 'G4', 1), (10, 'F4', 1),
           (11, 'G4', 1), (12, 'Eb4', 2), (14, 'F4', 1), (15, 'G4', 2), (17, 'A4', 1), (18, 'D4', 5)]
ANSWER_6 = [(0, 'D5', 2), (2, 'F5', 1), (3, 'E5', 2), (5, 'C5', 1), (6, 'A4', 3), (9, 'C5', 1), (10, 'Bb4', 1),
            (11, 'A4', 1), (12, 'G4', 2), (14, 'Bb4', 1), (15, 'A4', 1), (16, 'G4', 1), (17, 'Eb4', 1), (18, 'D4', 5)]


def sea():
    s = Song('sea', 198, 32, beats=6, key='D minor, 6/8 (bpm counts eighths)', rt60=2.0,
             mood='ninja shanty: fiddle and accordion over taiko oars, a crew that hauls together, the motif on a whistle')
    B = s.bar
    fiddle = s.part('fiddle', prog=110, pan=-.2, rev=.3, level=-4, hv=5)
    acc = s.part('accordion', prog=21, pan=.25, rev=.25, level=-8, hv=5)
    lead = s.part('squeezebox', prog=21, pan=.1, rev=.3, level=-6, hv=5)
    crew = s.part('crew', prog=52, rev=.35, level=-7, legato=.85)
    whistle = s.part('whistle', prog=78, pan=.1, rev=.45, level=-4, hv=4)
    koto = s.part('koto', prog=107, pan=-.35, rev=.35, level=-7)
    bass = s.part('bass', prog=32, rev=.08, level=-7)
    taiko = s.part('oars', prog=116, rev=.3, level=-5, hv=5)
    kit = s.part('kit', prog=0, drums=True, rev=.15, level=-12, ht=.004)
    sub = s.part('sub', synth='sub', level=-17)
    harm = ['Dm', 'Dm', 'Cm', 'A'] + SHANTY_HARM + HAUL_HARM + MOTIF_HARM + ANSWER_HARM + HAUL_HARM[4:]
    for b in range(32):
        at, sec = B(b), 'intro' if b < 4 else 'A' if b < 12 else 'B' if b < 20 else 'C' if b < 28 else 'out'
        syms = harm[b].split('/')
        for i in (0, 1):  # two pulses of three to a bar
            sym = syms[min(i, len(syms) - 1)]
            r = root_of(sym, 2)
            bass.n(at + 3 * i, r if i == 0 or len(syms) > 1 else (r + 7 if r < 41 else r - 5), 2.2, 96 if i == 0 else 82)
            sub.n(at + 3 * i, sub_pitch(sym), 2.4, 84 if i == 0 else 66)
            tones = voice(sym, 57, 3)
            if sec != 'C':
                for t in (1, 2) if sec != 'intro' else (0,):
                    for p in tones:
                        acc.n(at + 3 * i + t, p, .7 if sec != 'intro' else 2.8, 74 if t == 1 else 66)
            else:
                for t, k in ((0, 0), (1, 1), (2, 2)):
                    koto.n(at + 3 * i + t, voice(sym, 62, 4)[k + i], 2, 76 if t == 0 else 64)
        # the oars: pull, and the long wash back
        taiko.n(at, 'A2', 2, 112 if b % 2 == 0 else 96).n(at + 3, 'D3', 1.5, 74)
        if b % 4 == 3:
            taiko.n(at + 4, 'D3', 1, 72).n(at + 5, 'A2', 1, 88)
        if sec != 'intro':
            pat(kit, at, TAMB, 'o.gx.g', beats=6)
        if sec in ('B', 'out'):
            pat(kit, at, KICK, 'x..o..', beats=6)
            pat(kit, at, STICK, '...x..', beats=6)
    phrase(fiddle, [(0, 'D5', 5), (6, 'D5', 2), (8, 'E5', 1), (9, 'F5', 3), (12, 'Eb5', 5), (18, 'C#5', 3), (21, 'A4', 2.5)],
           B(0), vel=80)
    phrase(fiddle, SHANTY, B(4), vel=96)
    phrase(lead, HAUL, B(12), vel=92)
    phrase(fiddle, HAUL, B(12), tr=-12, vel=78)
    for start, hs in ((12, HAUL_HARM), (28, HAUL_HARM[4:])):
        for i, h in enumerate(hs):
            for j, sym in enumerate((h.split('/') * 2)[:2]):
                for p in voice(sym, 45, 3):
                    crew.n(B(start + i) + 3 * j, p, 2 if j else 2.6, 100 if j == 0 else 84)
    phrase(whistle, MOTIF_6, B(20), vel=94)
    phrase(whistle, ANSWER_6, B(24), vel=98)
    phrase(fiddle, [(0, 'F4', 6), (6, 'D4', 6), (12, 'Eb4', 6), (18, 'F4', 6), (24, 'Bb4', 6), (30, 'A4', 6),
                    (36, 'Bb4', 6), (42, 'A4', 5)], B(20), vel=66)
    phrase(lead, HAUL, B(28), vel=94, start=24)
    phrase(fiddle, HAUL, B(28), vel=88, start=24)
    return s


# ------------------------------------------------------------------ hall

def hall():
    s = Song('hall', 60, 14, key='D phrygian', rt60=4.2,
             mood='under-halls: low bells, koto harmonics and a choir haze, the motif at half speed with an echo in the stone')
    B = s.bar
    bells = s.part('bells', prog=14, pan=-.1, rev=.6, level=-6, hv=3)
    motif = s.part('vibraphone', prog=11, pan=.1, rev=.65, level=-3, hv=4)
    harmon = s.part('koto_harmonics', prog=107, pan=.35, rev=.7, level=-7, hv=5, ht=.012)
    echo = s.part('echo', prog=107, pan=-.45, rev=.9, level=-12, hv=4, ht=.012)
    choir = s.part('choir', prog=52, rev=.7, level=-9, hv=3)
    haze = s.part('haze', prog=91, rev=.6, level=-13, hv=2)
    shaku = s.part('shakuhachi', prog=77, pan=.15, rev=.75, level=-7, hv=4)
    cb = s.part('contrabass', prog=43, rev=.35, level=-10, hv=3)
    taiko = s.part('taiko', prog=116, rev=.6, level=-9, hv=3)
    sub = s.part('sub', synth='sub', level=-13)
    harm = ['Dm', 'Dm', 'Eb', 'Dm', 'Dm', 'Bb', 'Bb', 'Cm', 'Cm', 'Dm', 'Dm', 'Eb', 'Gm', 'Asus4']
    for b, sym in enumerate(harm):
        at = B(b)
        for p in voice(sym, 50, 3):
            choir.n(at, p, 4.2, 52)
        for p in voice(sym, 57, 3):
            haze.n(at, p, 4.2, 50)
        cb.n(at, root_of(sym, 2), 3.9, 66)
        sub.n(at, sub_pitch(sym), 3.8, 72)
        # a heart under the floor
        taiko.n(at, 'A2', 1.5, 74).n(at + .75, 'A2', 1, 50)
        if b % 4 == 3:
            taiko.n(at + 2.5, 'D3', 1, 46).n(at + 3.25, 'D3', 1, 56)
    for b, p, v in ((0, 'D3', 92), (2, 'Eb3', 84), (3, 'D3', 78), (5, 'Bb2', 82), (7, 'C3', 82), (9, 'D3', 86),
                    (11, 'Eb3', 90), (12, 'G3', 78), (13, 'A3', 82)):
        bells.n(B(b), p, 4, v)
        bells.n(B(b) + 2, pn(p) + 12, 2, v - 26)
    rng = random.Random(909)
    for b, sym in enumerate(harm):
        tones = [p + 12 for p in voice(sym, 64, 4)]
        for t in sorted(rng.sample([.5, 1, 1.5, 2.5, 3, 3.5], 2 if 2 <= b < 10 else 3)):
            p, v = rng.choice(tones), rng.randint(50, 68)
            harmon.n(B(b) + t, p, 2, v)
            if b < 13 or t < 3:
                echo.n(B(b) + t + .75, p, 1.5, v - 8)
    phrase(motif, MOTIF, B(2), aug=2.0, vel=82)
    phrase(shaku, [(0, 'A4', 2.5), (2.5, 'Bb4', .5), (3, 'A4', 1), (4, 'G4', 1.5), (5.5, 'F4', .5), (6, 'Eb4', 2),
                   (8, 'D4', 3)], B(10), vel=70)
    return s


# ------------------------------------------------------------------ raid

RAID_RIFF = [(0, 'G4', .25), (.25, 'G4', .25), (.5, 'Bb4', .5), (1, 'G4', .5), (1.5, 'Ab4', .5), (2, 'G4', .25),
             (2.25, 'G4', .25), (2.5, 'D5', .5), (3, 'C5', .5), (3.5, 'Bb4', .5),
             (4, 'G4', .25), (4.25, 'G4', .25), (4.5, 'Bb4', .5), (5, 'C5', .5), (5.5, 'Db5', .5), (6, 'C5', .5),
             (6.5, 'Bb4', .5), (7, 'Ab4', .5), (7.5, 'F4', .5)]
WAR_CALL = [(0, 'G3', .75), (.75, 'D4', .25), (1, 'D4', 2.6), (4, 'G3', .75), (4.75, 'D4', .25), (5, 'Eb4', 1),
            (6, 'D4', 1.6)]


def raid():
    s = Song('raid', 138, 32, key='G phrygian', rt60=2.2,
             mood='siege: a wall of war taiko, horn calls across the field, shamisen riff, the motif on massed brass')
    B = s.bar
    odaiko = s.part('odaiko', prog=116, rev=.3, level=-2, hv=5)
    shime = s.part('shime', prog=116, pan=.3, rev=.2, level=-8, hv=6)
    kit = s.part('kit', prog=16, drums=True, rev=.15, level=-6, ht=.003)
    sham = s.part('shamisen', prog=106, pan=-.3, rev=.2, level=-2)
    horns = s.part('horns', prog=60, pan=.2, rev=.45, level=-3, hv=4)
    bone = s.part('trombone', prog=57, pan=-.1, rev=.35, level=-5, hv=4)
    stac = s.part('strings_stac', prog=48, pan=.15, rev=.25, level=-8, legato=.35)
    shout = s.part('shout', prog=52, rev=.35, level=-7, legato=.6)
    bass = s.part('bass', prog=38, rev=.03, level=-9, legato=.8)
    sub = s.part('sub', synth='sub', level=-15)
    A = ['Gm', 'Gm', 'Gm', 'Ab', 'Gm', 'Gm', 'Cm', 'Ab']
    M = ['Gm', 'Eb', 'Fm', 'Gm', 'Cm', 'Bb', 'Cm', 'Gm']
    harm = ['Gm', 'Gm', 'Gm', 'Ab'] + A + M + ['Gm', 'Ab', 'Gm', 'Ab'] + ['Eb', 'F', 'Gm', 'Gm', 'Eb', 'F', 'Ab', 'Ab']
    od = ['X..X..X.X..X..X.', 'X..X..X.X.X.XXXX']
    for b in range(32):
        at, sym = B(b), harm[b]
        sec = 'intro' if b < 4 else 'A' if b < 12 else 'M' if b < 20 else 'brk' if b < 24 else 'C'
        r = root_of(sym, 3)
        pat(odaiko, at, 'A2', od[b % 2] if sec != 'M' else 'X.....X.X.....X.')
        pat(shime, at, 'A3', 'x.oox.oox.oox.oo' if b % 4 != 3 else 'x.oox.ooxxxxXXXX')
        if sec in ('A', 'M', 'C'):
            pat(kit, at, KICK, 'X...x...X...x...' if sec == 'A' else 'X.x...x.X.x...x.')
            pat(kit, at, SNARE, '....X.......X..o')
            pat(kit, at, HH if sec == 'A' else RIDE, 'x.x.x.x.x.x.x.x.', scale=.75)
            for i in range(8):
                acc = i in (0, 3, 6)
                stac.n(at + i * .5, (r if r < 56 else r - 12) + (0, 7, 12, 0, 7, 12, 0, 13 if sym == 'Gm' else 12)[i], .5,
                       104 if acc else 72)
            bass_line(bass, sub, s, [sym], b, [(0, 0, .5), (.5, 0, .5), (1.5, 0, .5), (2, 0, .5), (3, 0, .5), (3.5, 7, .5)],
                      vel=94, sub_rhythm=((0, 1.4), (2, 1.6)))
        else:
            sub.n(at, sub_pitch(sym), 3.6, 84)
    for b in (0, 4, 12, 24):
        kit.n(B(b), CRASH, 3, 112)
    kit.n(B(20), CHINA, 2, 96).n(B(28), CRASH, 2, 96)
    phrase(horns, WAR_CALL, B(0), vel=94)
    phrase(horns, WAR_CALL, B(2), vel=98, end=4)
    phrase(bone, [(0, 'Ab2', 1), (1, 'C3', 1), (2, 'Eb3', 1.8)], B(3), vel=92)
    for b in (4, 6, 8, 10):
        phrase(sham, RAID_RIFF, B(b), vel=100)
    for b in (7, 11):
        phrase(horns, [(0, 'Ab3', .5), (.5, 'C4', .5), (1, 'Eb4', 2)], B(b), vel=88)
    # the motif, massed: horns, trombones an octave down
    whole = MOTIF + [(b + 16, p, d) for b, p, d in ANSWER]
    phrase(horns, whole, B(12), tr=-7, vel=100)
    phrase(bone, whole, B(12), tr=-19, vel=92)
    for b in range(12, 20, 2):
        phrase(sham, RAID_RIFF, B(b + 1), start=0, end=2, vel=78)
    # break: the clan shouts, the drums answer
    for b in range(20, 24):
        for t in (0, .75, 1.5):
            for p in voice(harm[b], 50, 4):
                shout.n(B(b) + t, p, .6, 116 - 8 * (t > 0))
        phrase(sham, [(0, 'G5', .25), (.25, 'F5', .25), (.5, 'Db5', .25), (.75, 'C5', .25), (1, 'Bb4', .25),
                      (1.25, 'Ab4', .25), (1.5, 'G4', .5)], B(b) + 2, vel=96)
    # C: riff and a climbing call together, over the wall
    for b in (24, 26, 28):
        phrase(sham, RAID_RIFF, B(b), vel=102)
    phrase(horns, [(0, 'G4', 3), (3, 'F4', 1), (4, 'A4', 2), (6, 'C5', 2), (8, 'Bb4', 3), (11, 'A4', .5), (11.5, 'F4', .5),
                   (12, 'G4', 3.6), (16, 'Bb4', 3), (19, 'G4', 1), (20, 'C5', 2), (22, 'A4', 2), (24, 'C5', 4),
                   (28, 'Eb5', 1.5), (29.5, 'C5', .5), (30, 'Ab4', 1.8)], B(24), vel=100)
    pads(bone, s, harm[24:32], 24, vel=84, low=43, n=2)
    phrase(sham, [(i * .25, ['Ab4', 'C5', 'Eb5', 'C5'][i % 4], .25) for i in range(32)], B(30), vel=92)
    return s


# ------------------------------------------------------------------ stingers

def victory():
    s = Song('victory', 100, 2, loop=False, tail=2.0, stop=4.6, key='D major (picardy end)', rt60=2.2,
             mood='stinger: duel won, the motif head turned to major')
    whistle = s.part('whistle', prog=78, rev=.45, level=-1)
    koto = s.part('koto', prog=107, pan=-.3, rev=.4, level=-5)
    choir = s.part('choir', prog=52, rev=.5, level=-6)
    strings = s.part('strings', prog=49, rev=.4, level=-7)
    taiko = s.part('taiko', prog=116, rev=.3, level=-4)
    sub = s.part('sub', synth='sub', level=-9)
    phrase(whistle, [(0, 'A4', .75), (.75, 'D5', .25), (1, 'C5', .5), (1.5, 'D5', .5), (2, 'E5', .5),
                     (2.5, 'F#5', 3)], 0, vel=100)
    koto.chord(0, [pn(x) for x in ('D4', 'F4', 'A4', 'D5')], 1.5, 92, strum=.04)
    koto.chord(2.5, [pn(x) for x in ('D4', 'F#4', 'A4', 'D5', 'F#5')], 3, 96, strum=.035)
    choir.chord(2.5, voice('D', 50, 4), 3.2, 84)
    strings.chord(0, voice('Bb', 50, 4), 2.5, 64).chord(2.5, voice('D', 50, 4), 3.2, 76)
    taiko.n(0, 'A2', 1, 116).n(2.5, 'A2', 2, 120).n(2.25, 'D3', .25, 84)
    sub.n(2.5, 'D2', 3, 100)
    return s


def defeat():
    s = Song('defeat', 60, 2, loop=False, tail=1.5, stop=5.0, key='D phrygian', rt60=3.0,
             mood='stinger: fallen, a phrygian fall to the low D')
    shaku = s.part('shakuhachi', prog=77, rev=.6, level=-1)
    choir = s.part('choir', prog=52, rev=.6, level=-7)
    strings = s.part('strings', prog=49, rev=.5, level=-8)
    taiko = s.part('taiko', prog=116, rev=.4, level=-6)
    sub = s.part('sub', synth='sub', level=-9)
    phrase(shaku, [(0, 'A4', 1), (1, 'G4', .5), (1.5, 'F4', .5), (2, 'Eb4', 1), (3, 'D4', 1.5)], 0, vel=86)
    choir.chord(0, voice('Dm', 50, 3), 4.6, 58)
    strings.chord(0, voice('Gm', 43, 4), 2, 54).chord(2, voice('Eb', 43, 4), 1, 56).chord(3, voice('Dm', 43, 4), 1.8, 50)
    taiko.n(0, 'A2', 2, 96).n(3, 'A2', 2, 70)
    sub.n(3, 'D2', 1.8, 80)
    return s


def boss_intro():
    s = Song('boss_intro', 90, 2, loop=False, tail=2.0, stop=4.4, key='D phrygian', rt60=3.0,
             mood='stinger: a guardian rises, taiko roll into a choir and brass hit')
    taiko = s.part('taiko', prog=116, rev=.35, level=-3)
    timp = s.part('timpani', prog=47, rev=.35, level=-7)
    choir = s.part('choir', prog=52, rev=.5, level=-4)
    brass = s.part('brass', prog=61, rev=.4, level=-5)
    trem = s.part('strings_trem', prog=44, rev=.4, level=-8)
    kit = s.part('kit', prog=48, drums=True, rev=.3, level=-6)
    sub = s.part('sub', synth='sub', level=-6)
    for i in range(12):
        taiko.n(i * .25, 'A2' if i % 2 == 0 else 'D3', .25, 40 + i * 7)
    for i in range(24):
        timp.n(i * .125, 'D2', .125, 36 + i * 3.4)
    trem.chord(0, voice('Eb', 43, 4), 3, 70)
    choir.chord(3, voice('Dm', 50, 4) + [pn('D3')], 2.6, 118)
    brass.chord(3, [pn(x) for x in ('D3', 'A3', 'D4', 'F4')], 2.4, 116)
    trem.chord(3, voice('Dm', 43, 4), 2.6, 96)
    taiko.n(3, 'A2', 2, 124)
    kit.n(3, CRASH, 3, 110).n(3, 57, 3, 100).n(3, KICK, 1, 120)
    sub.n(3, 'D2', 2.6, 110)
    return s


SONGS = [title, explore, fight, boss, jamsheed, victory, defeat, boss_intro, town, east, sea, hall, raid]


# ------------------------------------------------------------------ build

def build(song, workdir, sfont, pool):
    n = int(round((song.seconds + song.tail) * SR))
    jobs = stem_jobs(song, workdir)
    list(pool.map(lambda j: fs_render(j[1], j[2], sfont), jobs))
    stems = []
    rendered = {j[0].name: j[2] for j in jobs}
    for part in song.parts:
        x = render_sub(song, part, n) if part.synth else load_stem(rendered[part.name], n)
        stems.append((part, x))
    ir = make_ir(rt60=song.rt60)
    total, report = mix(song, stems, ir)
    if song.loop:
        L = int(round(song.seconds * SR))
        x = fold(total, L)
    else:
        m = int(song.stop * SR)
        x = total[:m].copy()
        f = int(.4 * SR)
        x[-f:] *= np.linspace(1, 0, f)[:, None] ** 2
        x[:64] *= np.linspace(0, 1, 64)[:, None]
    x = compress(x, loop=song.loop)
    x = finish(x, song.loop, ceil_db=CEIL_BY_SONG.get(song.name, -2.2))
    return x, report


def main(argv):
    want = set(argv[1:])
    os.makedirs(OUT, exist_ok=True)
    sfont = soundfont()
    print(f'soundfont: {sfont}')
    workdir = tempfile.mkdtemp(prefix='ashgrave_music_')
    man_path = os.path.join(OUT, 'manifest.json')
    manifest = json.load(open(man_path)) if (want and os.path.exists(man_path)) else {}
    problems = []
    try:
        with ThreadPoolExecutor(max_workers=os.cpu_count() or 4) as pool:
            for fn in SONGS:
                song = fn()
                if want and song.name not in want:
                    continue
                x, report = build(song, workdir, sfont, pool)
                print(f'\n== {song.name}: {song.bpm} bpm, {song.bars} bars, {len(x) / SR:.3f} s, key {song.key}')
                for name, prog, L, rms in report:
                    flag = '' if np.isfinite(L) and rms > -60 else '   <-- SILENT'
                    if flag:
                        problems.append(f'{song.name}/{name} silent')
                    print(f'   stem {name:13s} prog {str(prog):4s} {L:7.1f} LUFS  rms {rms:6.1f} dBFS{flag}')
                bar = SR * 60.0 / song.bpm * song.beats
                if song.loop:
                    print(f'   master seam: {seam(x, bar)}')
                    four = int(round(bar * 4))
                    print('   LUFS by 4 bars: ' + ' '.join(f'{lufs(x[i:i + four]):.1f}' for i in range(0, len(x) - four // 4, four)))
                wav = os.path.join(workdir, song.name + '.wav')
                sf.write(wav, x.astype(np.float32), SR, subtype='FLOAT')
                ogg = os.path.join(OUT, song.name + '.ogg')
                m4a = os.path.join(OUT, song.name + '.m4a')
                encode(wav, ogg, m4a, VORBIS_Q, AAC_BY_SONG.get(song.name, AAC_KBPS))
                for path in (ogg, m4a):
                    y = decode(path)
                    a = analyse(y[:len(x)] if path.endswith('.m4a') else y, song.loop, bar)
                    a['kb'] = round(os.path.getsize(path) / 1024, 1)
                    print(f'   {os.path.basename(path):15s} {json.dumps(a)}')
                    if a['true_peak_db'] > -1.0 or a['clipped'] or abs(a['lufs'] + 18) > 1.0:
                        problems.append(f'{os.path.basename(path)} levels {a["lufs"]} LUFS tp {a["true_peak_db"]}')
                    if song.loop and path.endswith('.ogg') and (a['seam']['step'] > a['seam']['p99_step']
                                                                or a['seam']['hf_click_ratio'] > 1):
                        problems.append(f'{song.name}.ogg seam step {a["seam"]}')
                manifest[song.name] = {
                    'seconds': round(len(x) / SR, 3), 'loop': song.loop, 'bpm': song.bpm, 'key': song.key,
                    'mood': song.mood, 'bars': song.bars,
                }
                if song.loop:
                    manifest[song.name]['m4a_loop'] = (
                        'm4a start is sample-aligned (priming trimmed by the edit list) but the decoded '
                        'file runs ~20 ms of encoder padding past `seconds`: wrap at `seconds` rather '
                        'than at the media end, or crossfade ~30 ms; the ogg loops sample-exact')
    finally:
        shutil.rmtree(workdir, ignore_errors=True)
    order = [f().name for f in SONGS]
    manifest = {k: manifest[k] for k in order if k in manifest}
    with open(man_path, 'w') as f:
        json.dump(manifest, f, indent=2)
        f.write('\n')
    tot = {ext: sum(os.path.getsize(os.path.join(OUT, n + ext)) for n in manifest
                    if os.path.exists(os.path.join(OUT, n + ext))) for ext in ('.ogg', '.m4a')}
    print(f'\ntotals: ogg {tot[".ogg"] / 1e6:.2f} MB, m4a {tot[".m4a"] / 1e6:.2f} MB')
    if problems:
        print('PROBLEMS:\n  ' + '\n  '.join(problems))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
